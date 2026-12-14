#requires -Version 7.0
. "$PSScriptRoot/workflow_lock.ps1"
. "$PSScriptRoot/workflow_paths.ps1"

function Invoke-HatuGit {
    $result = & git -c core.quotepath=false @args
    if ($LASTEXITCODE -ne 0) { throw "Git 操作失败：git $args" }
    return $result
}

function Get-HatuWorktrees {
    foreach ($line in Invoke-HatuGit worktree list --porcelain) {
        if ($line -like 'worktree *') { $path = $line.Substring(9) }
        if ($line -like 'HEAD *') { $sha = $line.Substring(5) }
        if ($line -like 'branch *' -or $line -eq 'detached') {
            $branch = if ($line -eq 'detached') { '(detached)' } else { $line.Substring(18) }
            [pscustomobject]@{ path = $path; branch = $branch; sha = $sha }
        }
    }
}

function Get-HatuFingerprint([string[]]$Files) {
    $hash = [Security.Cryptography.IncrementalHash]::CreateHash('SHA256')
    try {
        # Git 对未跟踪文件和已暂存文件的枚举顺序不同，内容相同时指纹应保持不变。
        foreach ($file in ($Files | Sort-Object -CaseSensitive -Unique)) {
            if (-not [IO.File]::Exists((Join-Path $PWD $file))) { continue }
            $digest = [Security.Cryptography.SHA256]::HashData([IO.File]::ReadAllBytes((Join-Path $PWD $file)))
            $hash.AppendData([Text.Encoding]::UTF8.GetBytes($file))
            $hash.AppendData($digest)
        }
        return [Convert]::ToHexString($hash.GetHashAndReset())
    } finally { $hash.Dispose() }
}

function Assert-HatuSourceFile([string]$File) {
    if ($File -match '(^|/)(\.git|\.env(?:\..*)?|key\.properties|local\.properties|builtin_ai_vault\.local\.dart)$|\.(jks|keystore|p12|pfx|pem|key)$' -or
        $File -match '(^|/)\.\.(/|$)|[:\\"]' -or [IO.Path]::IsPathRooted($File)) {
        throw "禁止将本机配置、凭证或非普通路径复制进验收快照：$File"
    }
}

function Copy-HatuWorkingFiles([string[]]$Files, [string]$Destination) {
    $checked = @{}
    foreach ($file in $Files) {
        Assert-HatuSourceFile $file
        $source = Join-Path $PWD $file
        if (![IO.File]::Exists($source)) { continue }
        $entry = [IO.FileInfo]::new($source)
        while ($entry.FullName -ne $PWD.Path -and !$checked[$entry.FullName]) {
            if ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "不复制链接：$file" }
            $checked[$entry.FullName] = $true
            $entry = if ($entry -is [IO.FileInfo]) { $entry.Directory } else { $entry.Parent }
        }
        $target = Join-Path $Destination $file
        [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target)) | Out-Null
        [IO.File]::Copy($source,$target,$false)
    }
}

function Invoke-HatuChecks {
    param([string]$Mode, [string[]]$Tests, [string]$ReportDir, [string]$SnapshotSha, $Context)
    $ErrorActionPreference = 'Stop'
    $report = [ordered]@{
        mode = $Mode; started = [DateTime]::UtcNow; passed = $false; steps = @()
        snapshot = "w/$($Context.Id)"
    }
    function Invoke-HatuStep($Name, $Exe, [string[]]$Arguments) {
        $log = "$Name.log"
        $step = [ordered]@{ command = "$Exe $Arguments"; log = $log; exitCode = $null }
        $report.steps += $step
        Write-Host "执行 $($step.command)"
        $timer = [Diagnostics.Stopwatch]::StartNew()
        try {
            & $Exe @Arguments *> (Join-Path $ReportDir $log)
            $step.exitCode = $LASTEXITCODE
            if ($step.exitCode -ne 0) {
                Get-Content (Join-Path $ReportDir $log) -Tail 12 | Out-Host
                throw "$Name 失败，退出码 $($step.exitCode)"
            }
        } finally { $step.elapsedMs = $timer.ElapsedMilliseconds }
    }

    $lock = Enter-HatuWorkflowLock
    $pushed = $false
    try {
        New-Item -ItemType Directory -Path $ReportDir | Out-Null
        if ($SnapshotSha) {
            $report.sourceCommit = $SnapshotSha
            $files = @(Get-ChildItem -File -Recurse -Force -Name)
        } else {
            $report.head = Invoke-HatuGit rev-parse HEAD
            $report.changes = @(Invoke-HatuGit status --porcelain --untracked-files=all)
            $files = @(Invoke-HatuGit ls-files -co --exclude-standard)
            Invoke-HatuGit diff --check HEAD | Out-Host
            Copy-HatuWorkingFiles $files $Context.Work
            $report.fingerprint = Get-HatuFingerprint $files
            Push-Location -LiteralPath $Context.Work
            $pushed = $true
        }
        $snapshotHash = Get-HatuFingerprint $files
        if ($SnapshotSha) { $report.fingerprint = $snapshotHash }
        if ($snapshotHash -ne $report.fingerprint) { throw '工作区与验收快照不一致' }
        Invoke-HatuStep dependencies flutter @('pub','get','--enforce-lockfile')
        if ($Mode -ne 'Targeted') {
            Invoke-HatuStep format dart @('format','--output=none','--set-exit-if-changed','lib','test')
            Invoke-HatuStep analyze flutter @('analyze','--no-pub')
        }
        Invoke-HatuStep test flutter (@('test','--no-pub','--reporter','expanded') + $Tests)
        $report.testSummary = Get-Content (Join-Path $ReportDir 'test.log') -Tail 1
        if ($Mode -eq 'Release') {
            $report.signing = '调试签名，仅供测试'
            Invoke-HatuTestSigning $Context $PWD.Path {
                try {
                    Invoke-HatuStep build flutter @('build','apk','--release','--no-pub')
                } finally {
                    Invoke-HatuStep stop './android/gradlew.bat' @('--stop')
                }
            }
            $apk = Get-Item build/app/outputs/flutter-apk/app-release.apk
            $report.apk = @{ bytes = $apk.Length; sha256 = (Get-FileHash $apk.FullName).Hash }
        }
        if ((Get-HatuFingerprint $files) -ne $report.fingerprint) { throw '验收快照内的源码已变化，请重新验证' }
        if (-not $SnapshotSha) {
            Pop-Location
            $pushed = $false
            if ((Invoke-HatuGit rev-parse HEAD) -ne $report.head) { throw '验证期间提交已变化' }
            $files = @(Invoke-HatuGit ls-files -co --exclude-standard)
            if ((Get-HatuFingerprint $files) -ne $report.fingerprint) { throw '验证期间工作区已变化，请重新验证' }
        }
        $report.passed = $true
    } finally {
        if ($pushed) { Pop-Location }
        $lock.ReleaseMutex()
        $lock.Dispose()
        $report.finished = [DateTime]::UtcNow
        $report | ConvertTo-Json -Depth 6 | Set-Content (Join-Path $ReportDir 'summary.json')
        Write-Host "验收报告 $ReportDir/summary.json"
    }
}
