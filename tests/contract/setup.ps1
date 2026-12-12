# This test writes a Start menu shortcut and a per-user uninstall entry on a disposable runner.
param([Parameter(Mandatory)][string]$Package)
$ErrorActionPreference = 'Stop'
if ($env:GITHUB_ACTIONS -ne 'true' -or $env:RUNNER_ENVIRONMENT -ne 'github-hosted') {
    throw 'Run this test on a GitHub-hosted Windows runner.'
}
$target = Join-Path $env:RUNNER_TEMP ('Studio setup ' + [guid]::NewGuid().ToString('N'))
$shortcut = Join-Path ([Environment]::GetFolderPath('Programs')) 'Hue Light Studio.lnk'
$registration = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\HueLightStudio'
if ((Test-Path -LiteralPath $shortcut) -or (Test-Path -LiteralPath $registration)) {
    throw 'This test requires a clean account.'
}

function Invoke-SetupCheck([string]$Program, [string]$Arguments) {
    $process = Start-Process -FilePath $Program -ArgumentList $Arguments -WindowStyle Hidden -PassThru
    if (!$process.WaitForExit(90000)) { $process.Kill(); throw "Timed out running $Program" }
    if ($process.ExitCode -ne 0) { throw "$Program exited with code $($process.ExitCode)" }
}

Invoke-SetupCheck (Resolve-Path -LiteralPath $Package).Path "/S /D=$target"
if (!(Test-Path -LiteralPath $shortcut) -or
    (Get-ItemPropertyValue -LiteralPath $registration -Name InstallLocation) -ne $target) {
    throw 'Setup did not register the installed application.'
}
$sentinel = Join-Path $target 'user-file.txt'
Set-Content -LiteralPath $sentinel -Value 'keep'
$env:QT_PLUGIN_PATH = $null
$env:QML_IMPORT_PATH = $null
$env:QML2_IMPORT_PATH = $null
$env:QT_QPA_PLATFORM = 'windows'
$env:QT_QUICK_BACKEND = 'software'
$env:PATH = "$env:SystemRoot\System32;$env:SystemRoot"
Invoke-SetupCheck (Join-Path $target 'Hue Light Studio.exe') '--smoke-test'
Invoke-SetupCheck (Join-Path $target 'Uninstall.exe') "/S _?=$target"
if ((Test-Path -LiteralPath $shortcut) -or (Test-Path -LiteralPath $registration) -or
    (Test-Path -LiteralPath (Join-Path $target 'Hue Light Studio.exe')) -or
    (Test-Path -LiteralPath (Join-Path $target 'lumen-engine.exe')) -or
    !(Test-Path -LiteralPath $sentinel)) {
    throw 'Unexpected files or registration after uninstall.'
}
Write-Output 'Setup, installed startup and scoped removal succeeded.'
