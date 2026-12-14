#requires -Version 7.0
param(
    [ValidateSet('Full','Targeted','Release')][string]$Mode = 'Full',
    [string[]]$Tests
)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/workflow_common.ps1"
Push-Location "$PSScriptRoot/.."
$ctx = $null
try {
    if (($Mode -eq 'Targeted') -ne ($Tests.Count -gt 0)) { throw '仅定向测试必须提供 -Tests 路径' }
    foreach ($path in $Tests) {
        if ($path -notmatch '^(\.[/\\])?test[/\\]' -or $path -match '\.\.' -or !(Test-Path -LiteralPath $path)) {
            throw "测试路径必须位于 test 目录下：$path"
        }
    }
    $ctx = New-HatuBuildContext $PWD.Path -RequireSdk
    $dir = Join-Path $ctx.Output "verification/$($ctx.Id)"
    Invoke-HatuChecks -Mode $Mode -Tests $Tests -ReportDir $dir -Context $ctx
} finally {
    Restore-HatuBuildEnvironment $ctx
    Pop-Location
}
