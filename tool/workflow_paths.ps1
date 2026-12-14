#requires -Version 5.1
# 双击打包入口仍使用 Windows PowerShell。此文件须保留 UTF-8 BOM。
function Get-HatuBuildRoot([string]$Repo,[ref]$Explicit) {
    $configured = $env:HATU_BUILD_ROOT
    if (!$configured -and (Test-Path -LiteralPath (Join-Path $Repo '.git')) -and (Get-Command git -ErrorAction SilentlyContinue)) {
        $configured = git -C $Repo config --local --get hatu.buildRoot
        if ($LASTEXITCODE -notin @(0,1)) { throw '无法读取项目构建目录' }
    }
    if ($Explicit) { $Explicit.Value = [bool]$configured }
    if (!$configured) {
        $base = if ($env:LOCALAPPDATA) { $env:LOCALAPPDATA } else { [IO.Path]::GetTempPath() }
        $configured = Join-Path $base 'HatuBuild'
    }
    if ($configured -notmatch '^(?:[a-z]:[\\/]|/(?!/))' -or $configured -match '[^a-zA-Z0-9._ :/\\-]') {
        throw '请将 HATU_BUILD_ROOT 指向简短的英文绝对路径'
    }
    $root = [IO.Path]::GetFullPath($configured).TrimEnd('\','/')
    $repoPath = [IO.Path]::GetFullPath($Repo).TrimEnd('\','/')
    $prefix = $repoPath + [IO.Path]::DirectorySeparatorChar
    if (!$root -or $root.Length -gt 90 -or $root -eq [IO.Path]::GetPathRoot($root).TrimEnd('\','/') -or
        $root -eq $repoPath -or $root.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase) -or
        (Test-Path -LiteralPath (Join-Path $root '.git'))) {
        throw '构建目录必须位于仓库外，不能是盘符根目录，长度不得超过 90 个字符'
    }
    return $root
}

function Restore-HatuBuildEnvironment($Context) {
    if (!$Context) { return }
    foreach ($key in $Context.Previous.Keys) {
        $value = $Context.Previous[$key]
        if ($null -eq $value) { [Environment]::SetEnvironmentVariable($key,[NullString]::Value,'Process') }
        else { [Environment]::SetEnvironmentVariable($key,$value,'Process') }
    }
}

function Invoke-HatuTestSigning($Context,[string]$SourceDir,[scriptblock]$Action) {
    # 只允许本次验收快照或一键构建刚创建的独立克隆使用测试签名。
    $snapshotDir = Get-Item -LiteralPath $SourceDir -Force
    $work = [IO.Path]::GetFullPath((Join-Path $Context.Root "w/$($Context.Id)"))
    if ($snapshotDir.FullName -ne $work -and !($snapshotDir.Parent.FullName -eq $work -and $snapshotDir.Name -match '^src-[0-9]+$')) {
        throw '仅允许在本次构建快照使用调试签名'
    }
    $android = Get-Item -LiteralPath (Join-Path $snapshotDir.FullName 'android') -Force
    foreach ($dir in @((Get-Item -LiteralPath $work -Force),$snapshotDir,$android)) {
        if ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw '签名目录不得使用链接' }
    }
    if (Test-Path -LiteralPath (Join-Path $android.FullName 'key.properties')) {
        throw '本地验证禁止读取正式签名配置'
    }
    $previous = $env:ORG_GRADLE_PROJECT_allowDebugReleaseSigning
    $gradleOpts = $env:GRADLE_OPTS
    try {
        Write-Host '本地 Release 使用调试签名，仅供测试，禁止正式分发。'
        $env:ORG_GRADLE_PROJECT_allowDebugReleaseSigning = 'true'
        # Windows 的 Dart 子进程会将环境变量名大写，同时用 Gradle 系统属性保留项目属性的大小写。
        $env:GRADLE_OPTS = "$gradleOpts -Dorg.gradle.project.allowDebugReleaseSigning=true".Trim()
        & $Action
    } finally {
        $env:ORG_GRADLE_PROJECT_allowDebugReleaseSigning = $previous
        $env:GRADLE_OPTS = $gradleOpts
    }
}

function New-HatuBuildContext([string]$Repo, [switch]$RequireSdk) {
    # 清除 git -c 传给子进程的配置，再读取本机真正的安全目录。不能继承注入的代理与凭证助手。
    $saved = @{}
    try {
        foreach ($key in [Environment]::GetEnvironmentVariables('Process').Keys) {
            if ($key -match '^GIT_CONFIG(?:_|$)|^GIT_ASKPASS$') {
                $saved[$key] = [Environment]::GetEnvironmentVariable($key,'Process')
                [Environment]::SetEnvironmentVariable($key,[NullString]::Value,'Process')
            }
        }
        $context = Initialize-HatuBuildContext $Repo -RequireSdk:$RequireSdk
        foreach ($key in $saved.Keys) { $context.Previous[$key] = $saved[$key] }
        return $context
    } catch {
        Restore-HatuBuildEnvironment @{ Previous = $saved }
        throw
    }
}

function Initialize-HatuBuildContext([string]$Repo, [switch]$RequireSdk) {
    $explicit = $false
    $root = Get-HatuBuildRoot $Repo ([ref]$explicit)
    $sdk = Join-Path $root 'sdk'
    $private = Test-Path -LiteralPath $sdk
    $id = [guid]::NewGuid().ToString('N').Substring(0,12)
    $ctx = [pscustomobject]@{
        Root = $root; Id = $id; Work = Join-Path $root "w/$id"
        Output = Join-Path $root 'output'; Previous = @{}; PrivateSdk = $private
    }
    $settings = @{
        HATU_BUILD_ROOT = '.'; GRADLE_USER_HOME = '.gradle'; PUB_CACHE = '.pub-cache'
        ANDROID_SDK_HOME = '.'; ANDROID_USER_HOME = '.android'; ANDROID_EMULATOR_HOME = '.android'
        ANDROID_AVD_HOME = '.android/avd'; XDG_CACHE_HOME = '.cache'; UV_CACHE_DIR = '.cache/uv'
        npm_config_cache = '.npm-cache'
        PNPM_STORE_DIR = '.pnpm-store'; pnpm_config_store_dir = '.pnpm-store'
        TEMP = 'tmp'; TMP = 'tmp'; TMPDIR = 'tmp'
        HOME = 'home'; USERPROFILE = 'home'; APPDATA = 'home/AppData/Roaming'
        LOCALAPPDATA = 'home/AppData/Local'; XDG_CONFIG_HOME = 'home/.config'
        XDG_DATA_HOME = 'home/.local/share'; XDG_STATE_HOME = 'home/.local/state'
        FLUTTER_CONFIG_DIR = 'home/.config/flutter'; PNPM_HOME = 'home/pnpm'
        NUGET_PACKAGES = '.cache/nuget'; DOTNET_CLI_HOME = 'home'; KOTLIN_USER_HOME = 'home/.kotlin'
    }
    $extra = @{}
    if ($private) {
        foreach ($item in 'flutter/bin/flutter.bat','flutter/bin/dart.bat','android/platform-tools/adb.exe','jdk/bin/java.exe') {
            if (!(Test-Path -LiteralPath (Join-Path $sdk $item) -PathType Leaf)) { throw "项目 SDK 不完整：$item" }
        }
        $extra.FLUTTER_ROOT = Join-Path $sdk 'flutter'
        $extra.ANDROID_HOME = $extra.ANDROID_SDK_ROOT = Join-Path $sdk 'android'
        $extra.JAVA_HOME = Join-Path $sdk 'jdk'
        $extra.PATH = "$sdk\flutter\bin;$sdk\jdk\bin;$sdk\android\platform-tools;$env:PATH"
        $packageConfig = Join-Path $sdk 'flutter/packages/flutter_tools/.dart_tool/package_config.json'
        if (Test-Path -LiteralPath $packageConfig) {
            foreach ($package in (Get-Content -LiteralPath $packageConfig -Encoding UTF8 -Raw | ConvertFrom-Json).packages) {
                $uri = [Uri]::new([Uri]::new($packageConfig),$package.rootUri)
                if (!$uri.IsFile -or !$uri.LocalPath.StartsWith("$root\",[StringComparison]::OrdinalIgnoreCase)) {
                    throw "Flutter 工具包指向构建根外，请重建项目 SDK 副本的依赖：$($package.name)"
                }
            }
        }
    } elseif ($RequireSdk -and $explicit) {
        throw '专用构建目录缺少 sdk/flutter、sdk/android 或 sdk/jdk，请先准备副本'
    }
    # 仅继承已信任的 Git 安全目录，不能把用户的凭证配置复制给快照。
    if (Get-Command git -ErrorAction SilentlyContinue) {
        $count = 0
        foreach ($safe in @(git config --global --get-all safe.directory)) {
            $extra["GIT_CONFIG_KEY_$count"] = 'safe.directory'
            $extra["GIT_CONFIG_VALUE_$count"] = $safe
            $count++
        }
        $extra.GIT_CONFIG_COUNT = "$count"
    }
    $extra.GIT_CONFIG_GLOBAL = Join-Path $root 'home/.gitconfig'
    $extra.GIT_CONFIG_NOSYSTEM = '1'
    $extra.HOMEDRIVE = [IO.Path]::GetPathRoot($root).TrimEnd('\')
    $extra.HOMEPATH = (Join-Path $root 'home').Substring($extra.HOMEDRIVE.Length)
    $extra.JAVA_TOOL_OPTIONS = '-Duser.home="{0}" -Djava.io.tmpdir="{1}"' -f (Join-Path $root 'home'),(Join-Path $root 'tmp')
    $extra.FLUTTER_SUPPRESS_ANALYTICS = 'true'
    $extra.DART_SUPPRESS_ANALYTICS = 'true'
    $extra.npm_config_userconfig = Join-Path $root 'home/.npmrc'
    # 拒绝指向其他磁盘或源码的重解析点。不遍历缓存内容，也不删除既有运行目录。
    foreach ($leaf in @('','w','output','output/verification','output/integration','output/export','output/public',
        'sdk/flutter/bin/cache','sdk/android','sdk/jdk','output/env','output/dist','output/logs','output/emergency') + @($settings.Values)) {
        $path = [IO.DirectoryInfo]::new((Join-Path $root $leaf))
        while ($path) {
            if ($path.Exists -and ($path.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
                throw "构建目录含链接，拒绝写入：$($path.Name)"
            }
            $path = $path.Parent
        }
    }
    New-Item -ItemType Directory -Path $ctx.Work -ErrorAction Stop | Out-Null
    try {
        foreach ($key in $settings.Keys) {
            $ctx.Previous[$key] = [Environment]::GetEnvironmentVariable($key,'Process')
            $dir = [IO.Directory]::CreateDirectory((Join-Path $root $settings[$key])).FullName
            [Environment]::SetEnvironmentVariable($key,$dir,'Process')
        }
        foreach ($key in $extra.Keys) {
            $ctx.Previous[$key] = [Environment]::GetEnvironmentVariable($key,'Process')
            [Environment]::SetEnvironmentVariable($key,$extra[$key],'Process')
        }
        return $ctx
    } catch {
        Restore-HatuBuildEnvironment $ctx
        throw
    }
}
