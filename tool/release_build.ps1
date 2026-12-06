#requires -version 5.1
<#
湖应通 · 一键 Release 构建脚本
============================================================
用途：开发者或用户双击仓库根目录的「build_release.bat」即可完成：
      拉取最新源码 → 自检并补齐本机缺失环境 → 质量门禁 → 打出 Release APK。

铁律：
  1. 无视当前本地仓库：每次在 output\source 下全新浅克隆指定分支。
  2. 不写入系统/用户环境变量、不写注册表、不装全局工具：
     所有环境变量只在本次进程内生效；缺失的工具链落到 output\env 内。
  3. 先测后用：所有网络源先探测连通性与延迟，再选最快可用的源下载。
  4. 每个节点自带校验：版本、文件、产物结构、签名与版本号逐项断言。
  5. 同一时间全局只允许一个构建任务；结束（含失败）必停 Gradle daemon。
  6. 不改动 android/gradle.properties 的 -Xmx2g 内存红线。

参数：
  -Branch <名称>   构建分支，默认 main
  -RepoUrl <地址>  源码仓库，默认本项目 GitHub 仓库
  -SkipTests       跳过 dart format / flutter analyze / flutter test 门禁（应急用）
  -SkipBuild       只跑到质量门禁为止，不执行 APK 构建（自检模式）
  -NoMirror        禁用第三方加速代理，只用官方源与官方镜像
  -ForceMavenMirror 即使官方 Maven 探测可用也强制走镜像兜底（国内网络下载卡死时用）
  -KeepSource      保留上一次的源码克隆目录（默认每次全新克隆）
  -NoPause         结束后不等待按键（由 build_release.bat 使用）

维护须知：本文件必须保存为「UTF-8 带 BOM」。Windows PowerShell 5.1
          会按 ANSI 解析无 BOM 的脚本，中文注释可能吃掉后续字节并导致语法错误。
#>
[CmdletBinding()]
param(
    [string]$Branch = 'main',
    [string]$RepoUrl = 'https://github.com/fireflymeow/hatu-campus-hub-Flutter.git',
    [switch]$SkipTests,
    [switch]$SkipBuild,
    [switch]$NoMirror,
    [switch]$ForceMavenMirror,
    [switch]$KeepSource,
    [switch]$NoPause
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

# ---------------------------------------------------------------------------
# 0. 基础环境：UTF-8 控制台、路径常量、日志
# ---------------------------------------------------------------------------

try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch { }
try { $OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch { }
try { chcp.com 65001 | Out-Null } catch { }

$script:Utf8Lenient = New-Object System.Text.UTF8Encoding($false, $false)

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RootDir = Split-Path -Parent $ScriptDir
$OutDir = Join-Path $RootDir 'output'
$LogRootDir = Join-Path $OutDir 'logs'
$EnvDir = Join-Path $OutDir 'env'
$SrcParentDir = Join-Path $OutDir 'source'
$DistRootDir = Join-Path $OutDir 'dist'
$DownloadDir = Join-Path $OutDir 'downloads'

$script:RunStamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$script:RunLogDir = Join-Path $LogRootDir ("run-$($script:RunStamp)")
$script:BuildLogFile = Join-Path $script:RunLogDir 'build.log'
$script:StepTotal = 8
$script:StepIndex = 0
$script:ProbeCache = @{}
$script:CurlExe = $null
$script:GitExe = $null
$script:State = @{}
$script:GradleStopped = $false
$script:BuildLockStream = $null

# 任何 git 交互式凭据提示都直接失败，避免双击运行时窗口卡死
$env:GIT_TERMINAL_PROMPT = '0'
$env:GCM_INTERACTIVE = 'never'

# ---------------------------------------------------------------------------
# 1. 输出与日志
# ---------------------------------------------------------------------------

function Write-LogLine {
    param(
        [AllowEmptyString()][string]$Text = '',
        [System.ConsoleColor]$Color = [System.ConsoleColor]::Gray
    )
    try { Write-Host $Text -ForegroundColor $Color } catch { Write-Output $Text }
    if ($script:BuildLogFile) {
        try {
            [System.IO.File]::AppendAllText($script:BuildLogFile, $Text + "`r`n", $script:Utf8Lenient)
        } catch { }
    }
}

function Write-Ok { param([string]$Text) Write-LogLine ("  [OK]   " + $Text) Green }
function Write-Info { param([string]$Text) Write-LogLine ("  [..]   " + $Text) Gray }
function Write-Detail { param([string]$Text) Write-LogLine ("         " + $Text) DarkGray }
function Write-Warn { param([string]$Text) Write-LogLine ("  [WARN] " + $Text) Yellow }
function Write-Err { param([string]$Text) Write-LogLine ("  [FAIL] " + $Text) Red }

function Write-Step {
    param([string]$Title)
    $script:StepIndex++
    $bar = '=' * 74
    Write-LogLine ''
    Write-LogLine $bar DarkCyan
    Write-LogLine ("  [{0}/{1}] {2}" -f $script:StepIndex, $script:StepTotal, $Title) Cyan
    Write-LogLine $bar DarkCyan
}

function Assert-True {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) { throw $Message }
}

function Test-Exists {
    param([string]$Path)
    if (-not $Path) { return $false }
    try { return (Test-Path -LiteralPath $Path -ErrorAction Stop) } catch { return $false }
}

function Join-PathSafe {
    param([string]$Base, [string]$Child)
    if (-not $Base) { return $null }
    try { return (Join-Path $Base $Child) } catch { return $null }
}

function Remove-DirectoryForce {
    param([Parameter(Mandatory)][string]$Path)
    if (-not (Test-Exists $Path)) { return $true }
    for ($i = 1; $i -le 3; $i++) {
        try { Remove-Item -LiteralPath $Path -Recurse -Force -ErrorAction Stop } catch { }
        if (-not (Test-Exists $Path)) { return $true }
        try { Invoke-Process -Exe 'cmd.exe' -ArgList @('/c', 'rmdir', '/s', '/q', $Path) -TimeoutSec 180 | Out-Null } catch { }
        if (-not (Test-Exists $Path)) { return $true }
        Start-Sleep -Seconds 2
    }
    return (-not (Test-Exists $Path))
}

function Get-ExistingDrives {
    $drives = @()
    try {
        $drives = Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue | ForEach-Object { $_.Root }
    } catch { }
    return $drives
}

function Get-LogTail {
    param([string]$Text, [int]$Lines = 40)
    if (-not $Text) { return '' }
    $all = $Text -split "`r?`n"
    $start = [Math]::Max(0, $all.Count - $Lines)
    return (($all[$start..($all.Count - 1)]) -join "`n").Trim()
}

# ---------------------------------------------------------------------------
# 2. 进程执行（带超时、日志落盘、实时回显、退出码断言）
# ---------------------------------------------------------------------------

function ConvertTo-ArgToken {
    param([AllowEmptyString()][string]$Value)
    if ($null -eq $Value) { return '""' }
    if ($Value -eq '') { return '""' }
    if ($Value -notmatch '[\s"]') { return $Value }
    $escaped = $Value -replace '"', '\"'
    return '"' + $escaped + '"'
}

function Invoke-Process {
    param(
        [Parameter(Mandatory)][string]$Exe,
        [string[]]$ArgList = @(),
        [string]$WorkingDirectory = '',
        [int]$TimeoutSec = 0,
        [switch]$Live
    )
    if (-not $WorkingDirectory) { $WorkingDirectory = (Get-Location).Path }
    $token = [guid]::NewGuid().ToString('N')
    $argStr = (@($ArgList) | ForEach-Object { ConvertTo-ArgToken $_ }) -join ' '
    $label = (Split-Path -Leaf $Exe)
    if ($ArgList.Count -gt 0) { $label = $label + ' ' + $ArgList[0] }

    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $Exe
    $psi.Arguments = $argStr
    $psi.WorkingDirectory = $WorkingDirectory
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.StandardOutputEncoding = $script:Utf8Lenient
    $psi.StandardErrorEncoding = $script:Utf8Lenient

    $proc = New-Object System.Diagnostics.Process
    $proc.StartInfo = $psi
    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    if (-not $proc.Start()) { throw ("无法启动进程：{0}" -f $Exe) }
    $outTask = $proc.StandardOutput.ReadToEndAsync()
    $errTask = $proc.StandardError.ReadToEndAsync()

    $timedOut = $false
    $lastBeat = 0
    while ($true) {
        $exited = $false
        try { $exited = $proc.HasExited } catch { $exited = $true }
        if ($exited) { break }
        $elapsed = [int]$watch.Elapsed.TotalSeconds
        if ($TimeoutSec -gt 0 -and $elapsed -gt $TimeoutSec) {
            $timedOut = $true
            try { & taskkill.exe /T /F /PID $proc.Id 2>&1 | Out-Null } catch { }
            try { $proc.Kill() } catch { }
            break
        }
        if ($Live -and ($elapsed - $lastBeat) -ge 15) {
            $lastBeat = $elapsed
            Write-LogLine ("         · {0} 执行中，已 {1} 秒……" -f $label, $elapsed) DarkGray
        }
        Start-Sleep -Milliseconds 200
    }
    try { $proc.WaitForExit(10000) | Out-Null } catch { }
    $watch.Stop()

    $stdout = ''
    $stderr = ''
    try { if ($outTask.Wait(10000)) { $stdout = $outTask.Result } } catch { $stdout = '' }
    try { if ($errTask.Wait(10000)) { $stderr = $errTask.Result } } catch { $stderr = '' }

    $combined = (@($stdout, $stderr) | Where-Object { $_ }) -join "`n"
    $logFile = Join-Path $script:RunLogDir ("proc-{0}.log" -f $token)
    if ($combined) {
        try { [System.IO.File]::WriteAllText($logFile, $combined, $script:Utf8Lenient) } catch { }
    }

    $exitCode = -1
    try { $exitCode = $proc.ExitCode } catch { $exitCode = -1 }
    if ($timedOut) { $exitCode = -2 }
    $proc.Dispose()

    return [pscustomobject]@{
        ExitCode = $exitCode
        TimedOut = $timedOut
        Output   = $combined
        Tail     = Get-LogTail -Text $combined -Lines 40
        Seconds  = [Math]::Round($watch.Elapsed.TotalSeconds, 1)
        LogFile  = $logFile
    }
}


function Invoke-Checked {
    param(
        [Parameter(Mandatory)][string]$Label,
        [Parameter(Mandatory)][string]$Exe,
        [string[]]$ArgList = @(),
        [string]$WorkingDirectory = '',
        [int]$TimeoutSec = 0,
        [switch]$Live
    )
    $result = Invoke-Process -Exe $Exe -ArgList $ArgList -WorkingDirectory $WorkingDirectory `
        -TimeoutSec $TimeoutSec -Live:$Live
    if ($result.TimedOut) {
        throw ("{0} 超时（>{1} 秒）" -f $Label, $TimeoutSec)
    }
    if ($result.ExitCode -ne 0) {
        throw ("{0} 失败（退出码 {1}，耗时 {2}s）`n{3}" -f $Label, $result.ExitCode, $result.Seconds, $result.Tail)
    }
    return $result
}

function Invoke-WithRetry {
    param(
        [Parameter(Mandatory)][string]$Label,
        [int]$Attempts = 3,
        [int]$DelaySec = 3,
        [Parameter(Mandatory)][scriptblock]$Action
    )
    for ($i = 1; $i -le $Attempts; $i++) {
        try {
            return (& $Action)
        } catch {
            $message = $_.Exception.Message
            if ($i -ge $Attempts) { throw }
            $wait = [Math]::Min(30, $DelaySec * [Math]::Pow(2, $i - 1))
            Write-Warn ("{0} 第 {1}/{2} 次尝试失败：{3}" -f $Label, $i, $Attempts, $message)
            Write-Detail ("{0} 秒后重试……" -f $wait)
            Start-Sleep -Seconds $wait
        }
    }
}

# ---------------------------------------------------------------------------
# 3. 网络源探测（先测后用）
# ---------------------------------------------------------------------------

function Test-HttpSource {
    param(
        [Parameter(Mandatory)][string]$Url,
        [int]$TimeoutSec = 12
    )
    if ($script:ProbeCache.ContainsKey($Url)) { return $script:ProbeCache[$Url] }

    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    $code = ''
    $kbps = 0
    if ($script:CurlExe) {
        # 取 512 KB 实测吞吐，比单纯测延迟更能反映下载体验
        $result = Invoke-Process -Exe $script:CurlExe -TimeoutSec ($TimeoutSec + 15) -ArgList @(
            '-sS', '-L', '--max-time', "$TimeoutSec", '-o', 'NUL', '-r', '0-524287', '-w', '%{http_code} %{speed_download}', $Url
        )
        $match = [regex]::Match($result.Output, '(\d{3})\s+([\d.]+)')
        if ($match.Success) {
            $code = $match.Groups[1].Value
            $speed = 0.0
            if ([double]::TryParse($match.Groups[2].Value, [ref]$speed)) { $kbps = [int]($speed / 1024) }
        } else {
            $codeMatch = [regex]::Match($result.Output, '\b(\d{3})\b')
            if ($codeMatch.Success) { $code = $codeMatch.Groups[1].Value }
        }
    } else {
        try {
            $response = Invoke-WebRequest -Uri $Url -Method Head -TimeoutSec $TimeoutSec -UseBasicParsing -MaximumRedirection 5
            $code = [string][int]$response.StatusCode
        } catch {
            try { $code = [string][int]$_.Exception.Response.StatusCode } catch { $code = '' }
        }
    }
    $watch.Stop()
    $ok = ($code -match '^(2|3)\d{2}$')
    $probe = [pscustomobject]@{
        Url  = $Url
        Ok   = $ok
        Code = $code
        Ms   = [int]$watch.ElapsedMilliseconds
        Kbps = $kbps
    }
    $script:ProbeCache[$Url] = $probe
    return $probe
}

function Test-GitSource {
    param(
        [Parameter(Mandatory)][string]$Url,
        [string]$RefPattern = 'HEAD',
        [int]$TimeoutSec = 30
    )
    $cacheKey = 'git|' + $Url + '|' + $RefPattern
    if ($script:ProbeCache.ContainsKey($cacheKey)) { return $script:ProbeCache[$cacheKey] }

    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    $result = Invoke-Process -Exe $script:GitExe -TimeoutSec $TimeoutSec -ArgList @(
        'ls-remote', $Url, $RefPattern
    )
    $watch.Stop()
    $ok = ($result.ExitCode -eq 0 -and $result.Output -match '\w{40}')
    $probe = [pscustomobject]@{
        Url  = $Url
        Ok   = $ok
        Code = if ($result.ExitCode -eq 0) { 'ok' } else { "exit $($result.ExitCode)" }
        Ms   = [int]$watch.ElapsedMilliseconds
        Kbps = 0
    }
    $script:ProbeCache[$cacheKey] = $probe
    return $probe
}

function Show-ProbeTable {
    param([string]$Title, [object[]]$Probes)
    Write-Info ("{0}：探测 {1} 个候选源" -f $Title, $Probes.Count)
    foreach ($probe in $Probes) {
        $flag = if ($probe.Ok) { '可用' } else { '不可用' }
        $color = if ($probe.Ok) { [System.ConsoleColor]::DarkGray } else { [System.ConsoleColor]::DarkYellow }
        $speedText = ''
        if ($probe.PSObject.Properties.Name -contains 'Kbps' -and $probe.Kbps -gt 0) { $speedText = ("{0,6} KB/s" -f $probe.Kbps) }
        Write-LogLine ("         - {0,-6} {1,6}ms {2,12}  {3}" -f $flag, $probe.Ms, $speedText, $probe.Url) $color
    }
}

function Select-FastestSource {
    param(
        [Parameter(Mandatory)][string]$Title,
        [Parameter(Mandatory)][object[]]$Probes,
        [int]$PreferOfficialMs = 0
    )
    $usable = @($Probes | Where-Object { $_.Ok })
    if ($usable.Count -eq 0) { return $null }
    $usable = @($usable | Sort-Object -Property @{ Expression = { if ($_.Kbps -gt 0) { $_.Kbps } else { 0 } }; Descending = $true }, Ms)
    $best = $usable[0]

    $official = $Probes[0]
    if ($official.Ok -and $official -ne $best) {
        $officialSpeed = if ($official.Kbps -gt 0) { $official.Kbps } else { 0 }
        $bestSpeed = if ($best.Kbps -gt 0) { $best.Kbps } else { 0 }
        if ($officialSpeed -gt 0 -and $officialSpeed -ge ($bestSpeed * 0.7)) {
            Write-Ok ("{0}：选用官方源（{1} KB/s）" -f $Title, $officialSpeed)
            return $official
        }
    }
    $bestSpeedText = if ($best.Kbps -gt 0) { "$($best.Kbps) KB/s" } else { "$($best.Ms)ms" }
    Write-Ok ("{0}：选用 {1}（{2}）" -f $Title, $best.Url, $bestSpeedText)
    return $best
}

function Get-GitHubMirrorUrls {
    param([Parameter(Mandatory)][string]$GitUrl)
    $urls = @($GitUrl)
    if ($NoMirror) { return $urls }
    $path = $GitUrl -replace '^https?://github\.com/', ''
    $urls += "https://ghfast.top/https://github.com/$path"
    $urls += "https://gh-proxy.com/https://github.com/$path"
    $urls += "https://ghproxy.net/https://github.com/$path"
    $urls += "https://kkgithub.com/$path"
    return $urls
}

function Get-GitEndpointOrder {
    param([Parameter(Mandatory)][string]$GitUrl)
    $order = @($GitUrl)
    if (-not $NoMirror) {
        foreach ($url in (Get-GitHubMirrorUrls -GitUrl $GitUrl)) {
            if ($order -notcontains $url) { $order += $url }
        }
    }
    return $order
}

function Get-RemoteFile {
    param(
        [Parameter(Mandatory)][string]$Title,
        [Parameter(Mandatory)][string[]]$Urls,
        [Parameter(Mandatory)][string]$Destination,
        [long]$MinBytes = 1MB
    )
    $probes = @()
    foreach ($url in $Urls) {
        $probe = Test-HttpSource -Url $url -TimeoutSec 15
        $probes += $probe
        if ($probe.Ok -and $probe.Ms -le 8000) { break }
    }
    Show-ProbeTable -Title $Title -Probes $probes
    $ordered = @($probes | Where-Object { $_.Ok } | Sort-Object -Property @{ Expression = { if ($_.Kbps -gt 0) { $_.Kbps } else { 0 } }; Descending = $true }, Ms)
    if ($ordered.Count -eq 0) { throw ("{0} 全部下载源均不可用" -f $Title) }

    $lastError = ''
    foreach ($probe in $ordered) {
        for ($attempt = 1; $attempt -le 2; $attempt++) {
            try {
                Write-Info ("下载 {0} ← {1}（第 {2}/2 次）" -f $Title, $probe.Url, $attempt)
                if (Test-Exists $Destination) { Remove-Item -LiteralPath $Destination -Force -ErrorAction SilentlyContinue }
                if ($script:CurlExe) {
                    $download = Invoke-Process -Exe $script:CurlExe -ArgList @(
                        '-sS', '-fL', '--retry', '2', '--retry-delay', '2', '--connect-timeout', '25',
                        '--speed-time', '90', '--speed-limit', '10240', '-o', $Destination, $probe.Url
                    )
                    if ($download.ExitCode -ne 0) { throw ("curl 退出码 {0}：{1}" -f $download.ExitCode, (Get-LogTail $download.Output 5)) }
                } else {
                    Invoke-WebRequest -Uri $probe.Url -OutFile $Destination -UseBasicParsing -TimeoutSec 600
                }
                if (-not (Test-Exists $Destination)) { throw '下载后文件不存在' }
                $size = (Get-Item -LiteralPath $Destination).Length
                if ($size -lt $MinBytes) { throw ("文件过小（{0} 字节 < 期望 {1} 字节）" -f $size, $MinBytes) }
                Write-Ok ("下载完成：{0}（{1:N1} MB）" -f (Split-Path -Leaf $Destination), ($size / 1MB))
                return $Destination
            } catch {
                $lastError = $_.Exception.Message
                Write-Warn ("下载失败：{0}" -f $lastError)
                Start-Sleep -Seconds (2 * $attempt)
            }
        }
    }
    throw ("{0} 下载失败：{1}" -f $Title, $lastError)
}

# ---------------------------------------------------------------------------
# 4. 预检
# ---------------------------------------------------------------------------

function Initialize-Directories {
    foreach ($dir in @($OutDir, $LogRootDir, $script:RunLogDir, $EnvDir, $SrcParentDir, $DistRootDir, $DownloadDir)) {
        if (-not (Test-Exists $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    }
    $script:BuildLogFile = Join-Path $script:RunLogDir 'build.log'
}

function Get-FreeSpaceGB {
    param([Parameter(Mandatory)][string]$Path)
    $full = [System.IO.Path]::GetFullPath($Path)
    $root = [System.IO.Path]::GetPathRoot($full)
    $drive = New-Object System.IO.DriveInfo($root)
    return [Math]::Round($drive.AvailableFreeSpace / 1GB, 1)
}

function Enter-BuildLock {
    $lockPath = Join-Path $OutDir '.build.lock'
    try {
        $script:BuildLockStream = [System.IO.File]::Open($lockPath, [System.IO.FileMode]::OpenOrCreate, [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::None)
        $script:BuildLockStream.SetLength(0)
        $bytes = $script:Utf8Lenient.GetBytes("pid=$PID start=$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')")
        $script:BuildLockStream.Write($bytes, 0, $bytes.Length)
        $script:BuildLockStream.Flush()
    } catch {
        throw "另一个构建任务正在运行（锁文件：output\.build.lock）。请等待其结束后重试。"
    }
}

function Exit-BuildLock {
    if ($script:BuildLockStream) {
        try { $script:BuildLockStream.Dispose() } catch { }
        $script:BuildLockStream = $null
        Remove-Item -LiteralPath (Join-Path $OutDir '.build.lock') -Force -ErrorAction SilentlyContinue
    }
}

function Invoke-Preflight {
    Write-Step '预检：系统、磁盘、路径与工具可用性'

    $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction SilentlyContinue
    if ($os) {
        Write-Ok ("系统：{0}（{1}）" -f $os.Caption, $os.OSArchitecture)
        Assert-True ($env:PROCESSOR_ARCHITECTURE -match 'AMD64|ARM64') '仅支持 64 位 Windows'
    }
    Write-Ok ("PowerShell {0}" -f $PSVersionTable.PSVersion)

    $free = Get-FreeSpaceGB -Path $OutDir
    Write-Info ("脚本所在磁盘剩余空间：{0} GB" -f $free)
    Assert-True ($free -ge 12) ("磁盘剩余空间不足（{0} GB），至少需要 12 GB 用于工具链与构建缓存" -f $free)

    if ($RootDir -match '[^\x00-\x7F]') {
        Write-Warn '脚本所在路径包含非 ASCII 字符（中文等），Android NDK / Gradle 偶发失败。'
        Write-Warn '建议把仓库放到纯英文路径下再运行，例如 D:\build\hatu-campus-hub-Flutter。'
    }

    $probeFile = Join-Path $OutDir '.write-probe'
    try {
        Set-Content -LiteralPath $probeFile -Value 'ok' -Encoding ASCII -ErrorAction Stop
        Remove-Item -LiteralPath $probeFile -Force
        Write-Ok '输出目录可写：output\'
    } catch {
        throw "output 目录不可写：$($_.Exception.Message)"
    }

    if (Get-Command curl.exe -ErrorAction SilentlyContinue) {
        $script:CurlExe = (Get-Command curl.exe).Source
        Write-Ok 'curl.exe 可用（用于下载与探测）'
    } else {
        Write-Warn 'curl.exe 不可用，改用 Invoke-WebRequest 下载'
    }
    if (Get-Command tar.exe -ErrorAction SilentlyContinue) {
        Write-Ok 'tar.exe 可用'
    }
}

# ---------------------------------------------------------------------------
# 5. 工具链解析与补齐（全部落在 output\env，不写系统环境变量）
# ---------------------------------------------------------------------------

function Test-GitAvailable {
    param([string]$GitPath)
    if (-not $GitPath) { return $false }
    if (-not (Test-Exists $GitPath)) { return $false }
    $probe = Invoke-Process -Exe $GitPath -ArgList @('--version') -TimeoutSec 30
    return ($probe.ExitCode -eq 0)
}

function Resolve-Git {
    $candidates = @()
    $cmd = Get-Command git.exe -ErrorAction SilentlyContinue
    if ($cmd) { $candidates += $cmd.Source }
    if ($env:ProgramFiles) { $candidates += (Join-Path $env:ProgramFiles 'Git\cmd\git.exe') }
    if (${env:ProgramFiles(x86)}) { $candidates += (Join-Path ${env:ProgramFiles(x86)} 'Git\cmd\git.exe') }
    if ($env:LOCALAPPDATA) { $candidates += (Join-Path $env:LOCALAPPDATA 'Programs\Git\cmd\git.exe') }
    $candidates += (Join-Path $EnvDir 'git\cmd\git.exe')

    foreach ($candidate in $candidates) {
        if (Test-GitAvailable -GitPath $candidate) {
            $version = (Invoke-Process -Exe $candidate -ArgList @('--version') -TimeoutSec 30).Output.Trim()
            Write-Ok ("Git：{0}（{1}）" -f $candidate, $version)
            return $candidate
        }
    }

    Write-Warn '未找到可用的 Git，正在下载便携版 Git 到 output\env\git（约 60 MB）……'
    $archive = Join-Path $DownloadDir 'PortableGit.7z.exe'
    $urls = @(
        'https://github.com/git-for-windows/git/releases/download/v2.51.0.windows.1/PortableGit-2.51.0-64-bit.7z.exe'
        'https://github.com/git-for-windows/git/releases/download/v2.50.1.windows.1/PortableGit-2.50.1-64-bit.7z.exe'
    )
    if (-not $NoMirror) {
        $urls += @(
            'https://ghfast.top/https://github.com/git-for-windows/git/releases/download/v2.51.0.windows.1/PortableGit-2.51.0-64-bit.7z.exe'
            'https://gh-proxy.com/https://github.com/git-for-windows/git/releases/download/v2.51.0.windows.1/PortableGit-2.51.0-64-bit.7z.exe'
        )
    }
    Get-RemoteFile -Title '便携版 Git' -Urls $urls -Destination $archive -MinBytes 20MB | Out-Null
    $gitDir = Join-Path $EnvDir 'git'
    if (Test-Exists $gitDir) { Assert-True (Remove-DirectoryForce -Path $gitDir) '无法清理 output\env\git' }
    New-Item -ItemType Directory -Path $gitDir -Force | Out-Null
    Invoke-Checked -Label '解压便携版 Git' -Exe $archive -ArgList @("-o$gitDir", '-y') -TimeoutSec 600 | Out-Null
    $gitExe = Join-Path $gitDir 'cmd\git.exe'
    Assert-True (Test-GitAvailable -GitPath $gitExe) '便携版 Git 解压后仍不可用'
    $env:PATH = (Join-Path $gitDir 'cmd') + ';' + (Join-Path $gitDir 'bin') + ';' + $env:PATH
    Write-Ok ("Git：{0}（便携版，仅本进程可见）" -f $gitExe)
    return $gitExe
}

function Get-FlutterVersionFromSdk {
    param([Parameter(Mandatory)][string]$FlutterRoot)
    $versionFile = Join-Path $FlutterRoot 'version'
    if (Test-Exists $versionFile) {
        $raw = (Get-Content -LiteralPath $versionFile -Raw -Encoding UTF8).Trim()
        if ($raw) { return $raw }
    }
    $flutterBat = Join-Path $FlutterRoot 'bin\flutter.bat'
    if (Test-Exists $flutterBat) {
        $result = Invoke-Process -Exe $flutterBat -ArgList @('--version', '--machine') -TimeoutSec 300
        if ($result.ExitCode -eq 0) {
            try { return (ConvertFrom-Json $result.Output).frameworkVersion } catch { }
        }
    }
    return ''
}

function Get-GitHead {
    param([Parameter(Mandatory)][string]$RepoDir)
    if (-not (Test-Exists (Join-Path $RepoDir '.git'))) { return '' }
    $result = Invoke-Process -Exe $script:GitExe -ArgList @('-C', $RepoDir, 'rev-parse', 'HEAD') -TimeoutSec 60
    if ($result.ExitCode -ne 0) { return '' }
    return $result.Output.Trim()
}

function Test-FlutterSdk {
    param(
        [Parameter(Mandatory)][string]$FlutterRoot,
        [Parameter(Mandatory)][string]$ExpectedVersion,
        [string]$ExpectedCommit = ''
    )
    $flutterBat = Join-Path $FlutterRoot 'bin\flutter.bat'
    if (-not (Test-Exists $flutterBat)) { return $false }
    $version = Get-FlutterVersionFromSdk -FlutterRoot $FlutterRoot
    if ($version -ne $ExpectedVersion) { return $false }
    if ($ExpectedCommit) {
        $head = Get-GitHead -RepoDir $FlutterRoot
        if ($head -and -not $head.StartsWith($ExpectedCommit)) { return $false }
    }
    return $true
}

function Resolve-Flutter {
    $expectedVersion = '3.50.1'
    $expectedCommit = 'ae9b586f34'

    $candidates = @()
    $cmd = Get-Command flutter.bat -ErrorAction SilentlyContinue
    if ($cmd) { $candidates += (Split-Path -Parent (Split-Path -Parent $cmd.Source)) }
    if ($env:FLUTTER_ROOT) { $candidates += $env:FLUTTER_ROOT }
    $bases = @($env:USERPROFILE, $env:LOCALAPPDATA) + (Get-ExistingDrives)
    foreach ($base in $bases) {
        if (-not $base) { continue }
        $candidates += (Join-PathSafe $base 'flutter')
        $candidates += (Join-PathSafe $base 'dev\flutter')
        $candidates += (Join-PathSafe $base 'src\flutter')
        $candidates += (Join-PathSafe $base 'tools\flutter')
        $candidates += (Join-PathSafe $base 'flutter\flutter')
    }
    $candidates += (Join-PathSafe $EnvDir 'flutter')
    $candidates = $candidates | Where-Object { $_ } | Select-Object -Unique

    foreach ($candidate in $candidates) {
        if (-not (Test-Exists (Join-PathSafe $candidate 'bin\flutter.bat'))) { continue }
        $version = Get-FlutterVersionFromSdk -FlutterRoot $candidate
        if ($version -eq $expectedVersion) {
            if (Test-FlutterSdk -FlutterRoot $candidate -ExpectedVersion $expectedVersion -ExpectedCommit $expectedCommit) {
                Write-Ok ("Flutter：{0}（版本 {1}，复用本机安装）" -f $candidate, $version)
                return [pscustomobject]@{ Root = $candidate; Version = $version; Source = '本机已有'; Commit = (Get-GitHead -RepoDir $candidate) }
            }
            Write-Warn ("Flutter：{0} 版本为 {1} 但提交校验未通过，跳过" -f $candidate, $version)
        } elseif ($version) {
            Write-Detail ("跳过 {0}：版本 {1} ≠ {2}" -f $candidate, $version, $expectedVersion)
        }
    }

    Write-Warn ("本机缺少 Flutter {0}，正在安装到 output\env\flutter（约 400 MB）……" -f $expectedVersion)
    $target = Join-Path $EnvDir 'flutter'
    $flutterEndpoints = Get-GitEndpointOrder -GitUrl 'https://github.com/flutter/flutter.git'
    if (Test-Exists $target) { Remove-Item -LiteralPath $target -Recurse -Force -ErrorAction SilentlyContinue }

    $cloned = $false
    for ($attempt = 1; $attempt -le [Math]::Min(3, $flutterEndpoints.Count); $attempt++) {
        $gitUrl = $flutterEndpoints[$attempt - 1]
        try {
            Write-Info ("克隆 Flutter SDK ← {0}（第 {1} 次）" -f $gitUrl, $attempt)
            Assert-True (Remove-DirectoryForce -Path $target) '无法清理 Flutter SDK 目录'
            Invoke-Checked -Label '克隆 Flutter SDK' -Exe $script:GitExe -WorkingDirectory $EnvDir -TimeoutSec 3600 -Live -ArgList @(
                '-c', 'http.lowSpeedLimit=1000', '-c', 'http.lowSpeedTime=120',
                'clone', '--depth', '1', '--branch', $expectedVersion, '--single-branch', $gitUrl, $target
            ) | Out-Null
            $cloned = $true
            break
        } catch {
            Write-Warn ("Flutter SDK 克隆失败：{0}" -f $_.Exception.Message.Split("`n")[0])
        }
    }
    Assert-True $cloned 'Flutter SDK 全部候选源克隆失败'

    $commit = Get-GitHead -RepoDir $target
    Assert-True ($commit.StartsWith($expectedCommit)) ("Flutter SDK 提交不符：{0}（期望以 {1} 开头）" -f $commit, $expectedCommit)
    $version = Get-FlutterVersionFromSdk -FlutterRoot $target
    Assert-True ($version -eq $expectedVersion) ("Flutter SDK 版本不符：{0}（期望 {1}）" -f $version, $expectedVersion)
    Write-Ok ("Flutter：{0}（版本 {1}，提交 {2}，已装到 output\env）" -f $target, $version, $commit.Substring(0, 10))
    return [pscustomobject]@{ Root = $target; Version = $version; Source = 'output\env'; Commit = $commit }
}

function Get-JavaMajorVersion {
    param([Parameter(Mandatory)][string]$JavaExe)
    if (-not (Test-Exists $JavaExe)) { return 0 }
    $result = Invoke-Process -Exe $JavaExe -ArgList @('-version') -TimeoutSec 60
    $text = $result.Output
    $match = [regex]::Match($text, 'version "(\d+)(\.(\d+))?')
    if (-not $match.Success) { return 0 }
    $major = [int]$match.Groups[1].Value
    if ($major -eq 1 -and $match.Groups[3].Success) { $major = [int]$match.Groups[3].Value }
    return $major
}

function Resolve-Jdk {
    $requiredMajor = 21
    $candidates = @()
    if ($env:JAVA_HOME) { $candidates += $env:JAVA_HOME }
    if ($env:USERPROFILE) {
        $jdks = Join-PathSafe $env:USERPROFILE '.jdks'
        if (Test-Exists $jdks) {
            $candidates += (Get-ChildItem -LiteralPath $jdks -Directory -ErrorAction SilentlyContinue |
                Sort-Object Name -Descending | ForEach-Object { $_.FullName })
        }
    }
    foreach ($base in @($env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:LOCALAPPDATA)) {
        if (-not $base) { continue }
        foreach ($vendor in @('Java', 'Eclipse Adoptium', 'Microsoft', 'Zulu', 'Amazon Corretto', 'BellSoft', 'Android\Android Studio\jbr', 'JetBrains\Toolbox\apps')) {
            $path = Join-PathSafe $base $vendor
            if (Test-Exists $path) {
                $candidates += (Get-ChildItem -LiteralPath $path -Directory -ErrorAction SilentlyContinue |
                    Sort-Object Name -Descending | ForEach-Object { $_.FullName })
            }
        }
    }
    if ($env:ANDROID_HOME) {
        $studioJbr = Join-Path $env:ANDROID_HOME '..\Android Studio\jbr'
        if (Test-Exists $studioJbr) { $candidates += $studioJbr }
    }
    $candidates += (Join-Path $EnvDir 'jdk')

    foreach ($candidate in ($candidates | Where-Object { $_ } | Select-Object -Unique)) {
        $javaExe = Join-Path $candidate 'bin\java.exe'
        if (-not (Test-Exists $javaExe)) { continue }
        $major = Get-JavaMajorVersion -JavaExe $javaExe
        if ($major -eq $requiredMajor) {
            Write-Ok ("JDK：{0}（Java {1}，复用本机安装）" -f $candidate, $major)
            return [pscustomobject]@{ Home = $candidate; Major = $major; Source = '本机已有' }
        }
        if ($major -gt 0) { Write-Detail ("跳过 {0}：Java {1} ≠ {2}" -f $candidate, $major, $requiredMajor) }
    }

    Write-Warn ("本机缺少 JDK {0}，正在安装到 output\env\jdk（约 200 MB）……" -f $requiredMajor)
    $archive = Join-Path $DownloadDir 'jdk21.zip'
    $urls = @(
        'https://api.adoptium.net/v3/binary/latest/21/ga/windows/x64/jdk/hotspot/normal/eclipse'
        'https://aka.ms/download-jdk/microsoft-jdk-21-windows-x64.zip'
    )
    Get-RemoteFile -Title 'JDK 21' -Urls $urls -Destination $archive -MinBytes 50MB | Out-Null
    $jdkRoot = Join-Path $EnvDir 'jdk'
    if (Test-Exists $jdkRoot) { Assert-True (Remove-DirectoryForce -Path $jdkRoot) '无法清理 output\env\jdk' }
    New-Item -ItemType Directory -Path $jdkRoot -Force | Out-Null
    Expand-Archive -LiteralPath $archive -DestinationPath $jdkRoot -Force
    $javaExe = Get-ChildItem -LiteralPath $jdkRoot -Recurse -Filter 'java.exe' -ErrorAction SilentlyContinue |
        Where-Object { $_.FullName -match '\\bin\\java\.exe$' } | Select-Object -First 1
    Assert-True ($null -ne $javaExe) 'JDK 解压后未找到 bin\java.exe'
    $home = Split-Path -Parent (Split-Path -Parent $javaExe.FullName)
    $major = Get-JavaMajorVersion -JavaExe $javaExe.FullName
    Assert-True ($major -eq $requiredMajor) ("便携 JDK 版本不符：Java {0}（期望 {1}）" -f $major, $requiredMajor)
    Write-Ok ("JDK：{0}（Java {1}，已装到 output\env）" -f $home, $major)
    return [pscustomobject]@{ Home = $home; Major = $major; Source = 'output\env' }
}

function Get-BuildToolsDir {
    param([Parameter(Mandatory)][string]$SdkRoot)
    $btRoot = Join-Path $SdkRoot 'build-tools'
    if (-not (Test-Exists $btRoot)) { return $null }
    $candidates = Get-ChildItem -LiteralPath $btRoot -Directory -ErrorAction SilentlyContinue |
        Where-Object { Test-Exists (Join-Path $_.FullName 'aapt2.exe') } |
        Sort-Object { try { [version]($_.Name -replace '[^\d.]', '') } catch { [version]'0.0' } } -Descending
    if (-not $candidates) { return $null }
    return $candidates[0].FullName
}

function Test-AndroidSdk {
    param(
        [Parameter(Mandatory)][string]$SdkRoot,
        [int]$CompileSdk = 36,
        [string]$NdkVersion = '28.2.13676358'
    )
    if (-not (Test-Exists $SdkRoot)) { return $false }
    $required = @(
        (Join-Path $SdkRoot 'platform-tools\adb.exe'),
        (Join-Path $SdkRoot "platforms\android-$CompileSdk\android.jar")
    )
    foreach ($item in $required) { if (-not (Test-Exists $item)) { return $false } }
    if (-not (Get-BuildToolsDir -SdkRoot $SdkRoot)) { return $false }
    if ($NdkVersion -and -not (Test-Exists (Join-Path $SdkRoot "ndk\$NdkVersion"))) { return $false }
    return $true
}

function Get-SdkManagerPath {
    param([Parameter(Mandatory)][string]$SdkRoot)
    foreach ($relative in @('cmdline-tools\latest\bin\sdkmanager.bat', 'tools\bin\sdkmanager.bat')) {
        $path = Join-Path $SdkRoot $relative
        if (Test-Exists $path) { return $path }
    }
    return $null
}

function Write-AndroidLicenses {
    param([Parameter(Mandatory)][string]$SdkRoot)
    $licenseDir = Join-Path $SdkRoot 'licenses'
    if (-not (Test-Exists $licenseDir)) { New-Item -ItemType Directory -Path $licenseDir -Force | Out-Null }
    $hashes = @(
        '24333f8a63b6825ea9c5514f83c2829b004d1fee'
        '8933bad161af4178b1185d1a37fbf41ea5269c55'
        'd56f5187479451eabf01fb78af6dfcb131a6481e'
    ) -join "`n"
    [System.IO.File]::WriteAllText((Join-Path $licenseDir 'android-sdk-license'), $hashes + "`n", $script:Utf8Lenient)
}

function Install-LocalAndroidSdk {
    param(
        [Parameter(Mandatory)][int]$CompileSdk,
        [Parameter(Mandatory)][string]$NdkVersion
    )
    $sdkRoot = Join-Path $EnvDir 'android-sdk'
    Write-Warn ("正在安装 Android SDK 到 output\env\android-sdk（约 900 MB）……")
    $archive = Join-Path $DownloadDir 'commandlinetools-win.zip'
    $urls = @(
        'https://dl.google.com/android/repository/commandlinetools-win-13114758_latest.zip'
        'https://dl.google.com/android/repository/commandlinetools-win-11076708_latest.zip'
    )
    Get-RemoteFile -Title 'Android cmdline-tools' -Urls $urls -Destination $archive -MinBytes 50MB | Out-Null
    $cmdlineDir = Join-Path $sdkRoot 'cmdline-tools'
    if (Test-Exists $cmdlineDir) { Assert-True (Remove-DirectoryForce -Path $cmdlineDir) '无法清理 output\env\android-sdk\cmdline-tools' }
    New-Item -ItemType Directory -Path $cmdlineDir -Force | Out-Null
    $extractTmp = Join-Path $DownloadDir 'cmdline-tools-extract'
    if (Test-Exists $extractTmp) { Remove-Item -LiteralPath $extractTmp -Recurse -Force }
    Expand-Archive -LiteralPath $archive -DestinationPath $extractTmp -Force
    $inner = Join-Path $extractTmp 'cmdline-tools'
    Assert-True (Test-Exists $inner) 'cmdline-tools 压缩包结构异常'
    Move-Item -LiteralPath $inner -Destination (Join-Path $cmdlineDir 'latest')
    Remove-Item -LiteralPath $extractTmp -Recurse -Force -ErrorAction SilentlyContinue
    Write-AndroidLicenses -SdkRoot $sdkRoot

    $sdkManager = Get-SdkManagerPath -SdkRoot $sdkRoot
    Assert-True ($null -ne $sdkManager) '未找到 sdkmanager.bat'
    $buildToolsVersion = "$CompileSdk.0.0"
    $packages = @('platform-tools', "platforms;android-$CompileSdk", "build-tools;$buildToolsVersion", "ndk;$NdkVersion")

    Invoke-WithRetry -Label '安装 Android SDK 组件' -Attempts 3 -Action {
        Invoke-Checked -Label '安装 Android SDK 组件' -Exe $sdkManager -Live -TimeoutSec 3600 -ArgList (@('--sdk_root=' + $sdkRoot) + $packages) | Out-Null
    } | Out-Null

    if (-not (Test-Exists (Join-Path $sdkRoot "build-tools\$buildToolsVersion"))) {
        Write-Warn ("build-tools $buildToolsVersion 未安装成功，改为安装任意可用版本")
        $latest = '36.0.0'
        Invoke-WithRetry -Label '安装 build-tools' -Attempts 2 -Action {
            Invoke-Checked -Label '安装 build-tools' -Exe $sdkManager -TimeoutSec 1800 -ArgList @('--sdk_root=' + $sdkRoot, "build-tools;$latest") | Out-Null
        } | Out-Null
    }
    Assert-True (Test-AndroidSdk -SdkRoot $sdkRoot -CompileSdk $CompileSdk -NdkVersion $NdkVersion) '本地 Android SDK 安装后校验未通过'
    Write-Ok ("Android SDK：{0}（已装到 output\env）" -f $sdkRoot)
    return $sdkRoot
}

function Resolve-AndroidSdk {
    param(
        [Parameter(Mandatory)][int]$CompileSdk,
        [Parameter(Mandatory)][string]$NdkVersion
    )
    $candidates = @()
    if ($env:ANDROID_HOME) { $candidates += $env:ANDROID_HOME }
    if ($env:ANDROID_SDK_ROOT) { $candidates += $env:ANDROID_SDK_ROOT }
    if ($env:LOCALAPPDATA) { $candidates += (Join-PathSafe $env:LOCALAPPDATA 'Android\Sdk') }
    $candidates += (Join-Path $EnvDir 'android-sdk')

    foreach ($candidate in ($candidates | Where-Object { $_ } | Select-Object -Unique)) {
        if (Test-AndroidSdk -SdkRoot $candidate -CompileSdk $CompileSdk -NdkVersion $NdkVersion) {
            Write-Ok ("Android SDK：{0}（compileSdk {1} / NDK {2}，复用本机安装）" -f $candidate, $CompileSdk, $NdkVersion)
            return [pscustomobject]@{ Root = $candidate; Source = '本机已有' }
        }
        if (Test-Exists $candidate) {
            Write-Detail ("跳过 {0}：缺少 platforms;android-{1} / build-tools / ndk;{2} 之一" -f $candidate, $CompileSdk, $NdkVersion)
        }
    }

    $root = Install-LocalAndroidSdk -CompileSdk $CompileSdk -NdkVersion $NdkVersion
    return [pscustomobject]@{ Root = $root; Source = 'output\env' }
}

function Get-FlutterGradleDefaults {
    param([Parameter(Mandatory)][string]$FlutterRoot)
    $defaults = @{ CompileSdk = 36; NdkVersion = '28.2.13676358' }
    $extensionFile = Join-Path $FlutterRoot 'packages\flutter_tools\gradle\src\main\kotlin\FlutterExtension.kt'
    if (Test-Exists $extensionFile) {
        $text = Get-Content -LiteralPath $extensionFile -Raw -Encoding UTF8
        $compileMatch = [regex]::Match($text, 'val compileSdkVersion:\s*Int\s*=\s*(\d+)')
        if ($compileMatch.Success) { $defaults.CompileSdk = [int]$compileMatch.Groups[1].Value }
        $ndkMatch = [regex]::Match($text, 'val ndkVersion:\s*String\s*=\s*"([^"]+)"')
        if ($ndkMatch.Success) { $defaults.NdkVersion = $ndkMatch.Groups[1].Value }
    }
    return $defaults
}

# ---------------------------------------------------------------------------
# 6. 源码拉取（无视本地仓库）
# ---------------------------------------------------------------------------

function Invoke-SourceClone {
    Write-Step ("源码：从 {0} 拉取最新 {1} 分支（全新克隆，无视本地仓库）" -f $RepoUrl, $Branch)

    # 每次构建使用独立目录，避免上一轮遗留的文件锁阻塞本次构建
    $reuseDir = $null
    if ($KeepSource) {
        $reuseDir = Get-ChildItem -LiteralPath $SrcParentDir -Directory -Filter 'src-*' -ErrorAction SilentlyContinue |
            Sort-Object Name -Descending | Select-Object -First 1
    }
    if ($reuseDir) {
        $target = $reuseDir.FullName
        Write-Info ("保留上次克隆目录（-KeepSource）：{0}" -f $target)
        Invoke-Process -Exe $script:GitExe -ArgList @('-C', $target, 'fetch', '--depth', '1', 'origin', $Branch) -TimeoutSec 1800 | Out-Null
        Invoke-Process -Exe $script:GitExe -ArgList @('-C', $target, 'reset', '--hard', "origin/$Branch") -TimeoutSec 300 | Out-Null
    } else {
        $target = Join-Path $SrcParentDir ("src-" + $script:RunStamp)
        foreach ($old in (Get-ChildItem -LiteralPath $SrcParentDir -Directory -Filter 'src-*' -ErrorAction SilentlyContinue)) {
            if ($old.FullName -eq $target) { continue }
            if (-not (Remove-DirectoryForce -Path $old.FullName)) {
                Write-Detail ("旧克隆目录暂时无法删除，已跳过：{0}" -f $old.FullName)
            }
        }
        if (Test-Exists $target) {
            Assert-True (Remove-DirectoryForce -Path $target) ("无法清理克隆目录：{0}" -f $target)
        }
    }

    $endpoints = Get-GitEndpointOrder -GitUrl $RepoUrl
    Write-Info ("候选源顺序：{0}" -f (($endpoints | ForEach-Object { $_ }) -join ' → '))

    try {
        $cloneAttempts = [Math]::Min(4, [Math]::Max(2, $endpoints.Count))
        for ($attempt = 1; $attempt -le $cloneAttempts; $attempt++) {
            $url = $endpoints[[Math]::Min($attempt - 1, $endpoints.Count - 1)]
            try {
                Write-Info ("克隆源码 ← {0}（第 {1}/{2} 次）" -f $url, $attempt, $cloneAttempts)
                Assert-True (Remove-DirectoryForce -Path $target) ("无法清理克隆目录：{0}（可能被其他程序占用）" -f $target)
                Invoke-Checked -Label '克隆源码' -Exe $script:GitExe -WorkingDirectory $SrcParentDir -TimeoutSec 3600 -Live -ArgList @(
                    '-c', 'http.lowSpeedLimit=1000', '-c', 'http.lowSpeedTime=120',
                    'clone', '--depth', '1', '--branch', $Branch, '--single-branch', $url, $target
                ) | Out-Null
                break
            } catch {
                if ($attempt -ge $cloneAttempts) { throw }
                Write-Warn ("克隆失败：{0}" -f $_.Exception.Message.Split("`n")[0])
                Write-Detail '10 秒后重试……'
                Start-Sleep -Seconds 10
            }
        }
    } catch {
        $message = $_.Exception.Message
        if ($message -match 'could not read Username|Authentication failed|Repository not found|403|401') {
            throw @"
仓库需要授权，当前本机没有可用的 GitHub 凭据。
  仓库：$RepoUrl
  处理：1) 在命令行执行 gh auth login 完成 GitHub 登录后重试；
        2) 或请仓库管理员把仓库设为公开；
        3) 或把源码放到无需授权的地址后用 -RepoUrl 指定。
原始错误：$message
"@
        }
        throw
    }

    Assert-True (Test-Exists (Join-Path $target 'pubspec.yaml')) '克隆结果缺少 pubspec.yaml，仓库结构异常'
    Assert-True (Test-Exists (Join-Path $target 'android\app\build.gradle.kts')) '克隆结果缺少 android/app/build.gradle.kts'

    $commit = Get-GitHead -RepoDir $target
    Assert-True ($commit -match '^[0-9a-f]{40}$') '无法读取克隆提交号'
    $commitTime = (Invoke-Process -Exe $script:GitExe -ArgList @('-C', $target, 'log', '-1', '--format=%cI')).Output.Trim()
    $subject = (Invoke-Process -Exe $script:GitExe -ArgList @('-C', $target, 'log', '-1', '--format=%s')).Output.Trim()

    $pubspec = Get-Content -LiteralPath (Join-Path $target 'pubspec.yaml') -Raw -Encoding UTF8
    $versionMatch = [regex]::Match($pubspec, '(?m)^version:\s*([0-9]+\.[0-9]+\.[0-9]+)(?:\+(\d+))?')
    Assert-True ($versionMatch.Success) 'pubspec.yaml 中未找到 version 字段'
    $versionName = $versionMatch.Groups[1].Value
    $versionCode = if ($versionMatch.Groups[2].Success) { $versionMatch.Groups[2].Value } else { '0' }

    Write-Ok ("源码就绪：{0}" -f $target)
    Write-Detail ("提交 {0}（{1}）" -f $commit, $commitTime)
    Write-Detail ("提交信息：{0}" -f $subject)
    Write-Detail ("应用版本：{0}+{1}" -f $versionName, $versionCode)

    return [pscustomobject]@{
        Dir         = $target
        Commit      = $commit
        CommitTime  = $commitTime
        Subject     = $subject
        VersionName = $versionName
        VersionCode = $versionCode
        Endpoint    = $endpoint
    }
}

# ---------------------------------------------------------------------------
# 7. 依赖与质量门禁
# ---------------------------------------------------------------------------

function Set-BuildEnvironment {
    param(
        [Parameter(Mandatory)]$Flutter,
        [Parameter(Mandatory)]$Jdk,
        [Parameter(Mandatory)]$AndroidSdk
    )
    $pubCache = Join-Path $EnvDir 'pub-cache'
    $gradleHome = Join-Path $EnvDir 'gradle-home'
    foreach ($dir in @($pubCache, $gradleHome)) {
        if (-not (Test-Exists $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    }

    $gradleProps = Join-Path $gradleHome 'gradle.properties'
    $gradlePropsContent = @(
        '# 湖应通一键构建：仅对本目录（GRADLE_USER_HOME）生效，不修改仓库与系统配置',
        '# 网络卡住时快速失败并重试，避免构建无限期挂起',
        'org.gradle.internal.http.connectionTimeout=30000',
        'org.gradle.internal.http.socketTimeout=120000',
        'org.gradle.internal.repository.max.retries=5',
        'org.gradle.internal.repository.initial.backoff=1000'
    ) -join "`r`n"
    [System.IO.File]::WriteAllText($gradleProps, $gradlePropsContent + "`r`n", $script:Utf8Lenient)
    Write-Detail '已写入本地 Gradle 网络超时配置（30s 连接 / 120s 读超时，5 次重试）'

    $env:JAVA_HOME = $Jdk.Home
    $env:ANDROID_HOME = $AndroidSdk.Root
    $env:ANDROID_SDK_ROOT = $AndroidSdk.Root
    $env:PUB_CACHE = $pubCache
    $env:GRADLE_USER_HOME = $gradleHome
    $env:GIT_TERMINAL_PROMPT = '0'
    $env:PATH = (Join-Path $Flutter.Root 'bin') + ';' + (Join-Path $Jdk.Home 'bin') + ';' + $env:PATH

    Write-Detail ("JAVA_HOME={0}" -f $env:JAVA_HOME)
    Write-Detail ("ANDROID_HOME={0}" -f $env:ANDROID_HOME)
    Write-Detail ("PUB_CACHE={0}" -f $env:PUB_CACHE)
    Write-Detail ("GRADLE_USER_HOME={0}" -f $env:GRADLE_USER_HOME)
    Write-Ok '环境变量只在本次进程内生效，未写入系统或用户环境变量'

    # pub 源必须与 pubspec.lock 记录保持一致（否则锁定校验必然失败），
    # 因此延后到源码拉取之后由 Set-PubSource 决定。
    $storageCandidates = @('https://storage.googleapis.com', 'https://storage.flutter-io.cn')
    if ($NoMirror) { $storageCandidates = @('https://storage.googleapis.com') }
    $storageProbes = @()
    foreach ($url in $storageCandidates) {
        $probe = Test-HttpSource -Url "$url/flutter_infra_release/releases/releases_windows.json" -TimeoutSec 12
        $storageProbes += [pscustomobject]@{ Url = $probe.Url; Ok = $probe.Ok; Code = $probe.Code; Ms = $probe.Ms; Kbps = $probe.Kbps; Base = $url }
    }
    Show-ProbeTable -Title 'Flutter 引擎/产物源' -Probes $storageProbes
    $storageChosen = Select-FastestSource -Title 'Flutter 引擎/产物源' -Probes $storageProbes -PreferOfficialMs 2500
    if ($storageChosen) {
        $env:FLUTTER_STORAGE_BASE_URL = $storageChosen.Base
        Write-Detail ("FLUTTER_STORAGE_BASE_URL={0}" -f $storageChosen.Base)
    }
}

function Invoke-FlutterWarmup {
    param([Parameter(Mandatory)]$Flutter)
    $flutterBat = Join-Path $Flutter.Root 'bin\flutter.bat'
    Write-Info '首次运行 Flutter 需要下载 Dart SDK 与引擎产物，可能耗时数分钟……'
    $result = Invoke-WithRetry -Label 'Flutter 自检' -Attempts 3 -DelaySec 5 -Action {
        Invoke-Process -Exe $flutterBat -ArgList @('--suppress-analytics', '--version') -TimeoutSec 1800
    }
    Assert-True ($result.ExitCode -eq 0) ("flutter --version 失败：{0}" -f $result.Tail)
    $versionText = $result.Output
    Assert-True ($versionText -match '3\.50\.1') ("Flutter 版本输出不含 3.50.1：{0}" -f (Get-LogTail $versionText 5))
    Write-Ok 'Flutter 工具链自检通过（版本 3.50.1）'
    return $versionText.Trim()
}

function Get-PubHostFromLock {
    param([Parameter(Mandatory)][string]$SourceDir)
    $lockPath = Join-Path $SourceDir 'pubspec.lock'
    if (-not (Test-Exists $lockPath)) { return '' }
    $lockText = Get-Content -LiteralPath $lockPath -Raw -Encoding UTF8
    $match = [regex]::Match($lockText, '(?m)^\s+url:\s*"?(https?://[^"\r\n]+)"?')
    if ($match.Success) { return $match.Groups[1].Value.TrimEnd('/') }
    return ''
}

function Set-PubSource {
    param([Parameter(Mandatory)][string]$SourceDir)
    $lockHost = Get-PubHostFromLock -SourceDir $SourceDir
    if ($lockHost) { Write-Detail ("pubspec.lock 记录的依赖源：{0}" -f $lockHost) }

    $candidates = @()
    if ($lockHost) { $candidates += $lockHost }
    if (-not $NoMirror) {
        foreach ($url in @('https://pub.flutter-io.cn', 'https://pub.dev')) {
            if ($candidates -notcontains $url) { $candidates += $url }
        }
    } elseif ($candidates.Count -eq 0) {
        $candidates += 'https://pub.dev'
    }

    $probes = @()
    foreach ($url in $candidates) {
        $probe = Test-HttpSource -Url "$url/api/packages/dio" -TimeoutSec 12
        $probes += [pscustomobject]@{ Url = $probe.Url; Ok = $probe.Ok; Code = $probe.Code; Ms = $probe.Ms; Kbps = $probe.Kbps; Base = $url }
        if ($probe.Ok) { break }
    }
    Show-ProbeTable -Title 'pub 依赖源' -Probes $probes
    $chosen = Select-FastestSource -Title 'pub 依赖源' -Probes $probes
    if (-not $chosen) {
        Write-Warn 'pub 源探测全部失败，仍尝试 pubspec.lock 记录的源'
        $env:PUB_HOSTED_URL = if ($lockHost) { $lockHost } else { 'https://pub.dev' }
        return
    }
    $env:PUB_HOSTED_URL = $chosen.Base
    Write-Detail ("PUB_HOSTED_URL={0}" -f $chosen.Base)
    if ($lockHost -and $chosen.Base -ne $lockHost) {
        Write-Warn ("pubspec.lock 记录的源不可用，已切到 {0}；本次锁定校验会自动放宽" -f $chosen.Base)
    }
}

function Invoke-PubGet {
    param([Parameter(Mandatory)][string]$SourceDir, [Parameter(Mandatory)]$Flutter)
    Write-Step '依赖：按 pubspec.lock 锁定拉取（--enforce-lockfile）'
    Set-PubSource -SourceDir $SourceDir
    $flutterBat = Join-Path $Flutter.Root 'bin\flutter.bat'
    $enforced = $true
    try {
        Invoke-WithRetry -Label 'flutter pub get' -Attempts 3 -DelaySec 5 -Action {
            Invoke-Checked -Label 'flutter pub get' -Exe $flutterBat -WorkingDirectory $SourceDir -TimeoutSec 2400 -Live -ArgList @(
                '--suppress-analytics', 'pub', 'get', '--enforce-lockfile'
            ) | Out-Null
        } | Out-Null
    } catch {
        $message = $_.Exception.Message
        if ($message -notmatch 'Unable to satisfy|enforce-lockfile|pubspec\.lock') { throw }
        $enforced = $false
        Write-Warn '按 pubspec.lock 锁定解析失败：锁定结果与 pubspec.yaml 或依赖源不一致'
        Write-Warn '回退为普通 flutter pub get（会刷新 pubspec.lock，结果与 CI 锁定结果可能有差异）'
        Invoke-WithRetry -Label 'flutter pub get（放宽锁定）' -Attempts 3 -DelaySec 5 -Action {
            Invoke-Checked -Label 'flutter pub get' -Exe $flutterBat -WorkingDirectory $SourceDir -TimeoutSec 2400 -Live -ArgList @(
                '--suppress-analytics', 'pub', 'get'
            ) | Out-Null
        } | Out-Null
    }

    $packageConfig = Join-Path $SourceDir '.dart_tool\package_config.json'
    Assert-True (Test-Exists $packageConfig) 'pub get 后缺少 .dart_tool/package_config.json'
    $lockDiff = Invoke-Process -Exe $script:GitExe -ArgList @('-C', $SourceDir, 'status', '--porcelain', '--', 'pubspec.lock')
    $lockChanged = ($lockDiff.Output.Trim() -ne '')
    if ($enforced) {
        Assert-True (-not $lockChanged) ("pubspec.lock 被改动，锁定结果不一致：{0}" -f $lockDiff.Output.Trim())
    } elseif ($lockChanged) {
        Write-Warn 'pubspec.lock 已在本轮临时克隆中被刷新（不影响你的仓库）'
    }
    $packages = @()
    try { $packages = (ConvertFrom-Json (Get-Content -LiteralPath $packageConfig -Raw -Encoding UTF8)).packages } catch { }
    Write-Ok ("依赖就绪：{0} 个包，锁定校验：{1}" -f $packages.Count, $(if ($enforced) { '通过' } else { '已放宽' }))
    return [pscustomobject]@{ Enforced = $enforced; LockChanged = $lockChanged; PackageCount = $packages.Count }
}

function Invoke-QualityGates {
    param([Parameter(Mandatory)][string]$SourceDir, [Parameter(Mandatory)]$Flutter)

    Write-Step '质量门禁：格式 / 静态分析 / 全量测试'

    if ($SkipTests) {
        Write-Warn '已指定 -SkipTests，跳过格式、静态分析与测试门禁（产物不具备可交付性）'
        return @{ Format = 'skipped'; Analyze = 'skipped'; Test = 'skipped' }
    }

    $flutterBat = Join-Path $Flutter.Root 'bin\flutter.bat'
    $dartBat = Join-Path $Flutter.Root 'bin\dart.bat'
    Assert-True (Test-Exists $dartBat) 'Flutter SDK 中缺少 bin\dart.bat'

    Write-Info 'dart format --output=none --set-exit-if-changed lib test'
    $formatResult = Invoke-Checked -Label 'dart format' -Exe $dartBat -WorkingDirectory $SourceDir -TimeoutSec 900 -ArgList @(
        'format', '--output=none', '--set-exit-if-changed', 'lib', 'test'
    )
    Write-Ok ("dart format 通过（{0}s）" -f $formatResult.Seconds)

    Write-Info 'flutter analyze'
    $analyzeResult = Invoke-Checked -Label 'flutter analyze' -Exe $flutterBat -WorkingDirectory $SourceDir -TimeoutSec 1800 -Live -ArgList @(
        '--suppress-analytics', 'analyze'
    )
    $analyzeText = $analyzeResult.Output
    Assert-True ($analyzeText -notmatch '(?m)^\s*(error|warning)\s+•') 'flutter analyze 输出包含 error/warning'
    Write-Ok ("flutter analyze 通过：0 error / 0 warning（{0}s）" -f $analyzeResult.Seconds)

    Write-Info 'flutter test（含 test/lint 自动化守卫，耗时较长）'
    $testResult = Invoke-Checked -Label 'flutter test' -Exe $flutterBat -WorkingDirectory $SourceDir -TimeoutSec 3600 -Live -ArgList @(
        '--suppress-analytics', 'test'
    )
    $testText = $testResult.Output
    $allPassed = [regex]::Match($testText, 'All tests passed!')
    $countMatches = [regex]::Matches($testText, '\+(\d+)')
    $countMatch = if ($countMatches.Count -gt 0) { $countMatches[$countMatches.Count - 1] } else { [regex]::Match('', 'x') }
    Assert-True ($allPassed.Success) ("flutter test 未报告 All tests passed：{0}" -f (Get-LogTail $testText 20))
    $passedCount = if ($countMatch.Success) { $countMatch.Groups[1].Value } else { '?' }
    Write-Ok ("flutter test 通过：{0} 项（{1}s）" -f $passedCount, $testResult.Seconds)

    return @{ Format = 'passed'; Analyze = 'passed'; Test = "passed ($passedCount)" }
}

# ---------------------------------------------------------------------------
# 8. Android 构建（Gradle 源探测 + 内存红线 + 单构建约束）
# ---------------------------------------------------------------------------

function Get-ProjectGradleVersions {
    param([Parameter(Mandatory)][string]$SourceDir)
    $settingsPath = Join-Path $SourceDir 'android\settings.gradle.kts'
    $text = Get-Content -LiteralPath $settingsPath -Raw -Encoding UTF8
    $agp = [regex]::Match($text, 'id\("com\.android\.application"\)\s*version\s*"([^"]+)"')
    $kotlin = [regex]::Match($text, 'id\("org\.jetbrains\.kotlin\.android"\)\s*version\s*"([^"]+)"')
    return [pscustomobject]@{
        Agp    = if ($agp.Success) { $agp.Groups[1].Value } else { '' }
        Kotlin = if ($kotlin.Success) { $kotlin.Groups[1].Value } else { '' }
    }
}

function Set-GradleWrapperDistribution {
    param([Parameter(Mandatory)][string]$SourceDir)
    $wrapperPath = Join-Path $SourceDir 'android\gradle\wrapper\gradle-wrapper.properties'
    Assert-True (Test-Exists $wrapperPath) '缺少 gradle-wrapper.properties'
    $text = Get-Content -LiteralPath $wrapperPath -Raw -Encoding UTF8
    $match = [regex]::Match($text, 'distributionUrl=(.+)')
    Assert-True ($match.Success) 'gradle-wrapper.properties 中未找到 distributionUrl'
    $officialUrl = $match.Groups[1].Value.Trim() -replace '\\:', ':'
    $fileName = Split-Path -Leaf $officialUrl

    $candidates = @($officialUrl)
    if (-not $NoMirror) {
        $candidates += "https://mirrors.cloud.tencent.com/gradle/$fileName"
        $candidates += "https://mirrors.aliyun.com/macports/distfiles/gradle/$fileName"
    }

    $probes = @()
    foreach ($url in $candidates) { $probes += Test-HttpSource -Url $url -TimeoutSec 15 }
    Show-ProbeTable -Title 'Gradle 发行包' -Probes $probes
    $chosen = Select-FastestSource -Title 'Gradle 发行包' -Probes $probes -PreferOfficialMs 2500
    Assert-True ($null -ne $chosen) 'Gradle 发行包全部候选源不可用'

    if ($chosen.Url -ne $officialUrl) {
        $replacement = $chosen.Url -replace ':', '\:'
        $text = $text -replace [regex]::Escape($match.Groups[1].Value.Trim()), $replacement
        [System.IO.File]::WriteAllText($wrapperPath, $text, $script:Utf8Lenient)
        Write-Ok ("Gradle 发行包已切换到镜像：{0}" -f $chosen.Url)
        Write-Detail '仅改动本次临时克隆中的 wrapper 配置，不涉及仓库本身'
    } else {
        Write-Ok 'Gradle 发行包使用官方源'
    }
}

function Set-GradleMavenMirrors {
    param([Parameter(Mandatory)][string]$SourceDir, [Parameter(Mandatory)][string]$GradleHome)

    $versions = Get-ProjectGradleVersions -SourceDir $SourceDir
    Write-Detail ("AGP {0} / Kotlin {1}" -f $versions.Agp, $versions.Kotlin)

    $googleOfficial = if ($versions.Agp) {
        "https://dl.google.com/dl/android/maven2/com/android/tools/build/gradle/$($versions.Agp)/gradle-$($versions.Agp).pom"
    } else { 'https://dl.google.com/dl/android/maven2/com/android/tools/build/gradle/maven-metadata.xml' }
    $centralOfficial = 'https://repo.maven.apache.org/maven2/org/jetbrains/kotlin/kotlin-stdlib/maven-metadata.xml'

    $googleProbes = @(
        Test-HttpSource -Url $googleOfficial -TimeoutSec 15
        Test-HttpSource -Url 'https://maven.aliyun.com/repository/google/com/android/tools/build/gradle/maven-metadata.xml' -TimeoutSec 15
    )
    $centralProbes = @(
        Test-HttpSource -Url $centralOfficial -TimeoutSec 15
        Test-HttpSource -Url 'https://maven.aliyun.com/repository/public/org/jetbrains/kotlin/kotlin-stdlib/maven-metadata.xml' -TimeoutSec 15
    )
    Show-ProbeTable -Title 'Maven Google 仓库' -Probes $googleProbes
    Show-ProbeTable -Title 'Maven Central 仓库' -Probes $centralProbes

    $googleOk = $googleProbes[0].Ok
    $centralOk = $centralProbes[0].Ok
    if ($NoMirror) {
        Write-Ok '已指定 -NoMirror，Maven 仓库保持官方源'
        return $false
    }
    if ($ForceMavenMirror) {
        Write-Warn '已指定 -ForceMavenMirror，强制使用 Maven 镜像兜底'
    } elseif ($googleOk -and $centralOk) {
        Write-Ok 'Maven 官方仓库可用，保持原配置'
        return $false
    }

    if ($ForceMavenMirror) {
        Write-Warn '按 -ForceMavenMirror 写入本次构建专用的镜像 init 脚本（不改仓库文件）'
    } else {
        Write-Warn 'Maven 官方仓库不可用，写入本次构建专用的镜像 init 脚本（不改仓库文件）'
    }
    $initDir = Join-Path $GradleHome 'init.d'
    if (-not (Test-Exists $initDir)) { New-Item -ItemType Directory -Path $initDir -Force | Out-Null }
    $flutterStorage = $env:FLUTTER_STORAGE_BASE_URL
    if (-not $flutterStorage) { $flutterStorage = 'https://storage.googleapis.com' }
    $initContent = @"
// 湖应通一键构建：Maven 镜像兜底（仅本次构建的 GRADLE_USER_HOME 生效）
// 仅在官方 Maven 仓库探测不可用时由 tool\release_build.ps1 写入。
// 注意：Flutter 的引擎产物仓库（download.flutter.io）由 Flutter Gradle 插件注入，
//       清理仓库列表后必须补回，否则会报 Could not find io.flutter:flutter_embedding_release。
def flutterEmbeddingRepo = '$flutterStorage/download.flutter.io'
def applyMirrors = { repos ->
    try {
        repos.clear()
        repos.maven { url flutterEmbeddingRepo }
        repos.maven { url 'https://maven.aliyun.com/repository/google' }
        repos.maven { url 'https://maven.aliyun.com/repository/public' }
        repos.maven { url 'https://maven.aliyun.com/repository/gradle-plugin' }
        repos.google()
        repos.mavenCentral()
    } catch (Throwable ignored) {
        // 任何仓库操作异常都不应阻断构建
    }
}
settingsEvaluated { settings ->
    applyMirrors(settings.pluginManagement.repositories)
    applyMirrors(settings.buildscript.repositories)
}
gradle.allprojects { project ->
    project.afterEvaluate {
        applyMirrors(project.buildscript.repositories)
        applyMirrors(project.repositories)
    }
}
"@
    [System.IO.File]::WriteAllText((Join-Path $initDir 'hatu-maven-mirrors.gradle'), $initContent, $script:Utf8Lenient)
    Write-Ok 'Maven 镜像 init 脚本已写入 output\env\gradle-home\init.d'
    return $true
}

function Assert-GradleMemoryRedLine {
    param([Parameter(Mandatory)][string]$SourceDir)
    $propsPath = Join-Path $SourceDir 'android\gradle.properties'
    Assert-True (Test-Exists $propsPath) '缺少 android/gradle.properties'
    $text = Get-Content -LiteralPath $propsPath -Raw -Encoding UTF8
    if ($text -notmatch '-Xmx2g') {
        Write-Warn 'android/gradle.properties 未保持 -Xmx2g 内存红线，多设备构建可能 OOM'
    } else {
        Write-Ok '内存红线保持 -Xmx2g（未改动）'
    }
}

function Restore-HookSharedCache {
    param([Parameter(Mandatory)][string]$SourceDir)
    $cache = Join-Path $EnvDir 'dart-hooks-shared'
    if (-not (Test-Exists $cache)) { return }
    $target = Join-Path $SourceDir '.dart_tool\hooks_runner\shared'
    if (-not (Test-Exists (Split-Path -Parent $target))) { return }
    try {
        if (-not (Test-Exists $target)) { New-Item -ItemType Directory -Path $target -Force | Out-Null }
        Copy-Item -Path (Join-Path $cache '*') -Destination $target -Recurse -Force -ErrorAction Stop
        Write-Ok '已复用本地缓存的构建钩子产物（sqlite3 等预编译库无需重新下载）'
    } catch {
        Write-Detail ("构建钩子缓存复用失败（可忽略）：{0}" -f $_.Exception.Message)
    }
}

function Save-HookSharedCache {
    param([Parameter(Mandatory)][string]$SourceDir)
    $source = Join-Path $SourceDir '.dart_tool\hooks_runner\shared'
    if (-not (Test-Exists $source)) { return }
    $cache = Join-Path $EnvDir 'dart-hooks-shared'
    try {
        if (-not (Test-Exists $cache)) { New-Item -ItemType Directory -Path $cache -Force | Out-Null }
        Copy-Item -Path (Join-Path $source '*') -Destination $cache -Recurse -Force -ErrorAction Stop
        Write-Detail '已把构建钩子产物缓存到 output\env\dart-hooks-shared（下次构建免下载）'
    } catch { }
}

function Invoke-ReleaseBuild {
    param(
        [Parameter(Mandatory)][string]$SourceDir,
        [Parameter(Mandatory)]$Flutter,
        [Parameter(Mandatory)]$Jdk,
        [Parameter(Mandatory)]$AndroidSdk
    )

    Write-Step '构建：flutter build apk --release（仅 arm64-v8a）'

    Set-GradleWrapperDistribution -SourceDir $SourceDir
    $mirrorsUsed = Set-GradleMavenMirrors -SourceDir $SourceDir -GradleHome $env:GRADLE_USER_HOME
    Assert-GradleMemoryRedLine -SourceDir $SourceDir

    $gradlew = Join-Path $SourceDir 'android\gradlew.bat'
    if (Test-Exists $gradlew) {
        Write-Detail 'android/gradlew.bat 已存在'
    } else {
        Write-Info '仓库未跟踪 gradlew，由 Flutter 在构建时自动注入'
    }

    $flutterBat = Join-Path $Flutter.Root 'bin\flutter.bat'
    Restore-HookSharedCache -SourceDir $SourceDir

    $networkPatterns = 'CouldNotDownload|HttpException|SocketException|timed out|Connection (timed out|reset|closed)|信号灯超时|下载失败|Temporary failure|Failed host lookup'
    $attempts = 3
    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    $build = $null
    for ($attempt = 1; $attempt -le $attempts; $attempt++) {
        if ($attempt -gt 1) { Write-Info ("重新执行构建（第 {0}/{1} 次）" -f $attempt, $attempts) }
        $build = Invoke-Process -Exe $flutterBat -WorkingDirectory $SourceDir -TimeoutSec 5400 -Live -ArgList @(
            '--suppress-analytics', 'build', 'apk', '--release', '--target-platform', 'android-arm64', '--no-pub'
        )
        if ($build.ExitCode -eq 0) { break }
        if ($build.Output -notmatch $networkPatterns) { break }
        if ($attempt -ge $attempts) { break }
        Write-Warn ("构建因网络下载失败而中断，15 秒后重试：{0}" -f (Get-LogTail $build.Output 3))
        Start-Sleep -Seconds 15
    }
    $watch.Stop()

    Stop-GradleDaemon -SourceDir $SourceDir -GradlewPath $gradlew

    if ($build.ExitCode -ne 0) {
        throw ("flutter build apk --release 失败（退出码 {0}）`n{1}" -f $build.ExitCode, $build.Tail)
    }
    Save-HookSharedCache -SourceDir $SourceDir
    Write-Ok ("Release 构建完成（{0}s）" -f [Math]::Round($watch.Elapsed.TotalSeconds, 1))
    return [pscustomobject]@{
        Seconds     = [Math]::Round($watch.Elapsed.TotalSeconds, 1)
        MirrorsUsed = $mirrorsUsed
        Log         = $build.Output
    }
}

function Stop-GradleDaemon {
    param([Parameter(Mandatory)][string]$SourceDir, [string]$GradlewPath = '')
    if (-not $GradlewPath) { $GradlewPath = Join-Path $SourceDir 'android\gradlew.bat' }
    if (-not (Test-Exists $GradlewPath)) { return }
    if ($script:GradleStopped) { return }
    $script:GradleStopped = $true
    Write-Info '释放 Gradle daemon 内存……'
    $result = Invoke-Process -Exe $GradlewPath -WorkingDirectory (Split-Path -Parent $GradlewPath) -ArgList @('--stop') -TimeoutSec 180
    if ($result.ExitCode -eq 0) { Write-Ok 'Gradle daemon 已停止' }
    else { Write-Warn ("gradlew --stop 返回 {0}（可忽略）" -f $result.ExitCode) }
}

# ---------------------------------------------------------------------------
# 9. 产物校验与归档
# ---------------------------------------------------------------------------

function Test-ApkArtifact {
    param(
        [Parameter(Mandatory)][string]$ApkPath,
        [Parameter(Mandatory)]$Source,
        [Parameter(Mandatory)]$AndroidSdk
    )
    Write-Step '产物：结构、版本号、签名与哈希校验'

    Assert-True (Test-Exists $ApkPath) ("未找到构建产物：{0}" -f $ApkPath)
    $apk = Get-Item -LiteralPath $ApkPath
    $sizeMB = [Math]::Round($apk.Length / 1MB, 2)
    Write-Info ("APK 体积：{0} MB" -f $sizeMB)
    Assert-True ($apk.Length -gt 10MB) ("APK 体积异常偏小（{0} MB），构建可能不完整" -f $sizeMB)
    Assert-True ($apk.Length -lt 300MB) ("APK 体积异常偏大（{0} MB）" -f $sizeMB)

    Add-Type -AssemblyName System.IO.Compression.FileSystem | Out-Null
    $zip = [System.IO.Compression.ZipFile]::OpenRead($ApkPath)
    try {
        $names = $zip.Entries | ForEach-Object { $_.FullName }
    } finally { $zip.Dispose() }
    foreach ($required in @('AndroidManifest.xml', 'classes.dex', 'lib/arm64-v8a/libflutter.so')) {
        Assert-True ($names -contains $required) ("APK 缺少必要条目：{0}" -f $required)
    }
    $abiEntries = @($names | Where-Object { $_ -match '^lib/[^/]+/' } | ForEach-Object { ($_ -split '/')[1] } | Select-Object -Unique)
    Assert-True ($abiEntries -contains 'arm64-v8a') ("APK 未包含 arm64-v8a 原生库（实际：{0}）" -f ($abiEntries -join ', '))
    if ($abiEntries.Count -gt 1) {
        Write-Warn ("APK 内含多个 ABI：{0}（仓库未配置 abiFilters 时属正常，安装包会更大）" -f ($abiEntries -join ', '))
    } else {
        Write-Ok ("APK 仅含单一 ABI：{0}" -f $abiEntries[0])
    }
    Write-Ok 'APK 结构校验通过（AndroidManifest / classes.dex / lib/arm64-v8a/libflutter.so）'

    $buildTools = Get-BuildToolsDir -SdkRoot $AndroidSdk.Root
    Assert-True ($null -ne $buildTools) '未找到 build-tools，无法校验版本号与签名'

    $aapt2 = Join-Path $buildTools 'aapt2.exe'
    if (Test-Exists $aapt2) {
        $badging = Invoke-Process -Exe $aapt2 -ArgList @('dump', 'badging', $ApkPath) -TimeoutSec 300
        Assert-True ($badging.ExitCode -eq 0) 'aapt2 dump badging 执行失败'
        $versionName = [regex]::Match($badging.Output, "versionName='([^']*)'").Groups[1].Value
        $versionCode = [regex]::Match($badging.Output, "versionCode='([^']*)'").Groups[1].Value
        $packageName = [regex]::Match($badging.Output, "package: name='([^']*)'").Groups[1].Value
        Write-Info ("APK 元信息：{0} versionName={1} versionCode={2}" -f $packageName, $versionName, $versionCode)
        Assert-True ($versionName -eq $Source.VersionName) ("versionName 不符：{0}（期望 {1}）" -f $versionName, $Source.VersionName)
        Assert-True ($versionCode -eq $Source.VersionCode) ("versionCode 不符：{0}（期望 {1}）" -f $versionCode, $Source.VersionCode)
        Assert-True ($packageName -eq 'com.fireflyneko.hatucampushub') ("applicationId 不符：{0}" -f $packageName)
        Write-Ok 'APK 版本号与应用包名与源码一致'
    }

    $apksigner = Join-Path $buildTools 'apksigner.bat'
    if (Test-Exists $apksigner) {
        $verify = Invoke-Process -Exe $apksigner -ArgList @('verify', '--print-certs', $ApkPath) -TimeoutSec 300
        if ($verify.ExitCode -eq 0) {
            $scheme = if ($verify.Output -match 'v3|Verified using v3') { 'v3' } elseif ($verify.Output -match 'v2|Verified using v2') { 'v2' } else { 'v1' }
            Write-Ok ("APK 签名校验通过（{0} 签名方案）" -f $scheme)
        } else {
            Write-Warn ("apksigner 校验未通过（退出码 {0}）：{1}" -f $verify.ExitCode, (Get-LogTail $verify.Output 5))
            throw 'APK 签名校验失败，产物不可安装'
        }
    } else {
        Write-Warn '未找到 apksigner，跳过签名校验'
    }

    $hash = (Get-FileHash -LiteralPath $ApkPath -Algorithm SHA256).Hash
    Write-Ok ("SHA-256：{0}" -f $hash)
    return [pscustomobject]@{ SizeMB = $sizeMB; Bytes = $apk.Length; Sha256 = $hash }
}

function Publish-Artifacts {
    param(
        [Parameter(Mandatory)][string]$ApkPath,
        [Parameter(Mandatory)]$Source,
        [Parameter(Mandatory)]$Artifact,
        [Parameter(Mandatory)]$Flutter,
        [Parameter(Mandatory)]$Jdk,
        [Parameter(Mandatory)]$AndroidSdk,
        [hashtable]$Gates = @{},
        [string]$FlutterVersionText = '',
        $BuildResult = $null,
        $PubResult = $null
    )
    Write-Step '归档：产物目录、校验清单与构建说明'

    $stamp = Get-Date -Format 'yyyyMMdd-HHmm'
    $folderName = "湖应通-$Branch-$($Source.VersionName)+$($Source.VersionCode)-$stamp"
    $targetDir = Join-Path $DistRootDir $folderName
    if (-not (Test-Exists $targetDir)) { New-Item -ItemType Directory -Path $targetDir -Force | Out-Null }

    $apkName = "$folderName.apk"
    $apkTarget = Join-Path $targetDir $apkName
    Copy-Item -LiteralPath $ApkPath -Destination $apkTarget -Force
    $copiedHash = (Get-FileHash -LiteralPath $apkTarget -Algorithm SHA256).Hash
    Assert-True ($copiedHash -eq $Artifact.Sha256) '归档后 APK 哈希与构建产物不一致'

    $sumsPath = Join-Path $targetDir 'SHA256SUMS.txt'
    [System.IO.File]::WriteAllText($sumsPath, ("{0}  {1}`n" -f $copiedHash, $apkName), $script:Utf8Lenient)

    $info = @()
    $info += '湖应通 Release 构建说明'
    $info += '=' * 40
    $info += "构建时间：$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
    $info += "源码仓库：$RepoUrl"
    $info += "构建分支：$Branch"
    $info += "源码提交：$($Source.Commit)"
    $info += "提交时间：$($Source.CommitTime)"
    $info += "提交信息：$($Source.Subject)"
    $info += "应用版本：$($Source.VersionName)+$($Source.VersionCode)"
    $info += "APK 体积：$($Artifact.SizeMB) MB（$($Artifact.Bytes) 字节）"
    $info += "SHA-256：$($Artifact.Sha256)"
    $info += ''
    $info += '工具链（均在本机或 output\env 内，未写全局环境变量）'
    $info += "  Flutter：$($Flutter.Version)（$($Flutter.Root)，$($Flutter.Source)）"
    $info += "  JDK：Java $($Jdk.Major)（$($Jdk.Home)，$($Jdk.Source)）"
    $info += "  Android SDK：$($AndroidSdk.Root)（$($AndroidSdk.Source)）"
    if ($FlutterVersionText) { $info += '  flutter --version：' + (($FlutterVersionText -split "`r?`n") -join ' / ') }
    if ($PubResult) {
        $info += ''
        $info += '依赖解析'
        $info += "  pubspec.lock 锁定校验：$(if ($PubResult.Enforced) { '通过（--enforce-lockfile）' } else { '已放宽（锁定结果与 pubspec.yaml 不一致，回退为普通 pub get）' })"
        $info += "  pubspec.lock 是否被刷新：$(if ($PubResult.LockChanged) { '是' } else { '否' })"
        $info += "  依赖包数量：$($PubResult.PackageCount)"
    }
    $info += ''
    $info += '质量门禁'
    $info += "  dart format：$($Gates.Format)"
    $info += "  flutter analyze：$($Gates.Analyze)"
    $info += "  flutter test：$($Gates.Test)"
    if ($BuildResult) {
        $info += "  构建耗时：$($BuildResult.Seconds) 秒"
        $info += "  Maven 镜像兜底：$(if ($BuildResult.MirrorsUsed) { '已启用' } else { '未启用' })"
    }
    $info += ''
    $info += '说明：Release 构建沿用调试签名，仅用于本地安装验证，不得对外分发。'
    [System.IO.File]::WriteAllText((Join-Path $targetDir 'BUILD_INFO.txt'), ($info -join "`r`n") + "`r`n", $script:Utf8Lenient)

    Write-Ok ("产物目录：{0}" -f $targetDir)
    Write-Detail ("APK：{0}" -f $apkName)
    Write-Detail '校验文件：SHA256SUMS.txt / BUILD_INFO.txt'
    Write-Detail ("构建日志：{0}" -f $script:RunLogDir)
    return [pscustomobject]@{ Dir = $targetDir; ApkName = $apkName; ApkPath = $apkTarget }
}

# ---------------------------------------------------------------------------
# 10. 主流程
# ---------------------------------------------------------------------------

function Invoke-Main {
    Initialize-Directories
    $banner = @(
        '',
        '  湖应通 · 一键 Release 构建',
        '  ============================================================',
        '  流程：预检 → 源探测 → 环境补齐 → 全新拉取源码 → 依赖',
        '        → 质量门禁 → Release 构建 → 产物校验 → 归档',
        '  原则：无视本地仓库；不写全局环境变量；先测后用；每步自检',
        ''
    )
    foreach ($line in $banner) { Write-LogLine $line Cyan }
    Write-Detail ("仓库：{0}" -f $RepoUrl)
    Write-Detail ("分支：{0}" -f $Branch)
    Write-Detail ("日志：{0}" -f $script:RunLogDir)
    if ($SkipTests) { Write-Warn '已启用 -SkipTests：质量门禁跳过，产物仅作应急验证' }
    if ($SkipBuild) { Write-Warn '已启用 -SkipBuild：只跑到质量门禁，不产出 APK' }

    Enter-BuildLock

    $source = $null
    $gates = @{ Format = '未执行'; Analyze = '未执行'; Test = '未执行' }
    $buildResult = $null
    $artifact = $null
    $published = $null
    $pubResult = $null

    try {
        Invoke-Preflight

        Write-Step '环境：探测本机工具链，缺失项补齐到 output\env（不写全局）'
        $script:GitExe = Resolve-Git
        $flutter = Resolve-Flutter
        $jdk = Resolve-Jdk
        $gradleDefaults = Get-FlutterGradleDefaults -FlutterRoot $flutter.Root
        Write-Info ("Flutter 声明：compileSdk {0} / NDK {1}" -f $gradleDefaults.CompileSdk, $gradleDefaults.NdkVersion)
        $androidSdk = Resolve-AndroidSdk -CompileSdk $gradleDefaults.CompileSdk -NdkVersion $gradleDefaults.NdkVersion

        Set-BuildEnvironment -Flutter $flutter -Jdk $jdk -AndroidSdk $androidSdk
        $flutterVersionText = Invoke-FlutterWarmup -Flutter $flutter

        $source = Invoke-SourceClone
        $pubResult = Invoke-PubGet -SourceDir $source.Dir -Flutter $flutter
        $gates = Invoke-QualityGates -SourceDir $source.Dir -Flutter $flutter

        if ($SkipBuild) {
            Write-Step '跳过构建（-SkipBuild）'
            Write-Ok '环境、源码、依赖与质量门禁全部通过；未生成 APK'
            return 0
        }

        $buildResult = Invoke-ReleaseBuild -SourceDir $source.Dir -Flutter $flutter -Jdk $jdk -AndroidSdk $androidSdk

        $apkPath = Join-Path $source.Dir 'build\app\outputs\flutter-apk\app-release.apk'
        $artifact = Test-ApkArtifact -ApkPath $apkPath -Source $source -AndroidSdk $androidSdk
        $published = Publish-Artifacts -ApkPath $apkPath -Source $source -Artifact $artifact `
            -Flutter $flutter -Jdk $jdk -AndroidSdk $androidSdk -Gates $gates `
            -FlutterVersionText $flutterVersionText -BuildResult $buildResult -PubResult $pubResult

        Write-LogLine ''
        Write-LogLine ('=' * 74) Green
        Write-LogLine '  构建成功' Green
        Write-LogLine ('=' * 74) Green
        Write-LogLine ("  APK    ：{0}" -f $published.ApkPath) Green
        Write-LogLine ("  体积   ：{0} MB" -f $artifact.SizeMB) Green
        Write-LogLine ("  SHA256 ：{0}" -f $artifact.Sha256) Green
        Write-LogLine ("  提交   ：{0}（{1}）" -f $source.Commit, $Branch) Green
        Write-LogLine ''
        Write-Detail 'Release 构建沿用调试签名，仅用于本地安装验证，不得对外分发。'

        try { Invoke-Item -LiteralPath $published.Dir } catch { }
        return 0
    } catch {
        Write-LogLine ''
        Write-LogLine ('=' * 74) Red
        Write-LogLine '  构建失败' Red
        Write-LogLine ('=' * 74) Red
        Write-Err $_.Exception.Message
        if ($_.ScriptStackTrace) { Write-Detail $_.ScriptStackTrace }
        Write-Detail ("完整日志：{0}" -f $script:RunLogDir)
        Write-Detail '排查建议：'
        Write-Detail '  1. 网络类失败：重试本脚本；国内网络可保持默认（自动切镜像），或加 -NoMirror 走官方源。'
        Write-Detail '  2. 环境类失败：删除 output\env 下对应子目录后重试，脚本会重新补齐。'
        Write-Detail '  3. 门禁类失败：先在本机执行 flutter analyze / flutter test 定位问题。'
        return 1
    } finally {
        if ($source -and (Test-Exists $source.Dir)) {
            Stop-GradleDaemon -SourceDir $source.Dir
        }
        Exit-BuildLock
    }
}

$exitCode = 1
try {
    $exitCode = Invoke-Main
} catch {
    Write-Err ("脚本异常终止：{0}" -f $_.Exception.Message)
    $exitCode = 1
} finally {
    Exit-BuildLock
}
exit $exitCode
