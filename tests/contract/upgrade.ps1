param([Parameter(Mandatory)][string]$Package)
$ErrorActionPreference = 'Stop'
$installer = Join-Path $PSScriptRoot '../../packaging/install-windows.ps1'
$target = Join-Path ([IO.Path]::GetTempPath()) ('studio-install-test-' + [guid]::NewGuid().ToString('N'))
$first = & $installer -Package $Package -Destination $target
$sentinel = Join-Path $target 'current/first'
Set-Content -LiteralPath $sentinel -Value 'test'
$upgrade = & $installer -Package $Package -Destination $target
if ($upgrade.Application -ne $first.Application -or !$upgrade.Previous -or (Test-Path -LiteralPath $sentinel)) {throw 'Unexpected upgrade state.'}
$back = & $installer -Restore $upgrade.Previous -Destination $target
if ($back.Application -ne $first.Application -or !(Test-Path -LiteralPath $sentinel)) {throw 'Restore did not recover original.'}
Write-Output 'Install, upgrade and restore succeeded.'
