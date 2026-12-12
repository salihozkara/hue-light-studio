# Install a trusted release in a dedicated directory. Keep previous bundles intact.
[CmdletBinding(DefaultParameterSetName='Install')]
param(
    [Parameter(Mandatory)][string]$Destination,
    [Parameter(Mandatory,ParameterSetName='Install')][string]$Package,
    [Parameter(Mandatory,ParameterSetName='Restore')][ValidatePattern('^previous-[a-f0-9]{32}$')][string]$Restore
)
$ErrorActionPreference = 'Stop'
$null = [IO.Directory]::CreateDirectory($Destination)
$base = (Resolve-Path -LiteralPath $Destination).ProviderPath
if ((Get-Item -LiteralPath $base).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Use a local installation directory.' }
function Get-BundlePath([string]$Name) {
    if ($Name -notmatch '^(current|(previous|stage|failed)-[a-f0-9]{32})$') { throw 'Unexpected bundle name.' }
    $path = [IO.Path]::GetFullPath((Join-Path $base $Name))
    if ([IO.Path]::GetDirectoryName($path) -ne $base) { throw 'Invalid installation directory.' }
    if (Test-Path -LiteralPath $path) {
        $dir = Get-Item -LiteralPath $path -Force
        if (!$dir.PSIsContainer -or ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
            (Resolve-Path -LiteralPath $path).ProviderPath -ne $path) { throw 'Unexpected installation path.' }
    }
    return $path
}
function Assert-Managed([string]$Folder) {
    $marker=Join-Path $Folder '.studio-managed'
    if (!(Test-Path -LiteralPath $marker -PathType Leaf) -or
        (Get-Content -LiteralPath $marker -Raw).Trim() -ne 'Hue Light Studio') {throw 'This directory is not managed by the installer.'}
}
function Test-Bundle([string]$Folder) {
    foreach ($name in @('Hue Light Studio.exe','lumen-engine.exe')) {
        if (!(Test-Path -LiteralPath (Join-Path $Folder $name) -PathType Leaf)) {throw "Missing $name"}
    }
    $check = Start-Process -FilePath (Join-Path $Folder 'Hue Light Studio.exe') -WorkingDirectory $Folder -ArgumentList '--smoke-test' -PassThru -WindowStyle Hidden
    if (!$check.WaitForExit(30000)) { $check.Kill(); throw 'Startup check timed out.' }
    if ($check.ExitCode -ne 0) { throw 'Startup check failed.' }
}

$current = Get-BundlePath 'current'
$installed = Test-Path -LiteralPath $current
if ($installed) { Assert-Managed $current }
$key = [guid]::NewGuid().ToString('N')
$backup = Get-BundlePath "previous-$key"
if ($Restore) {
    $candidate = Get-BundlePath $Restore
    Assert-Managed $candidate
} else {
    $candidate = Get-BundlePath "stage-$key"
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [IO.Compression.ZipFile]::ExtractToDirectory((Resolve-Path -LiteralPath $Package).ProviderPath,$candidate)
    Set-Content -LiteralPath (Join-Path $candidate '.studio-managed') -Value 'Hue Light Studio' -Encoding Ascii
}
Test-Bundle $candidate
if ($installed) { Move-Item -LiteralPath $current -Destination $backup }
try {
    Move-Item -LiteralPath $candidate -Destination $current
    Test-Bundle $current
} catch {
    if (Test-Path -LiteralPath $current) { Move-Item -LiteralPath $current -Destination (Get-BundlePath "failed-$key") }
    if ($installed) { Move-Item -LiteralPath $backup -Destination $current }
    throw
}
[pscustomobject]@{Application=(Join-Path $current 'Hue Light Studio.exe'); Previous=if($installed){"previous-$key"}}
