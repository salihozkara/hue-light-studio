param([string]$Build = 'build', [string]$Output = 'dist', [switch]$Installer)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$work = Join-Path ([IO.Path]::GetTempPath()) ('hue-light-studio-' + [guid]::NewGuid().ToString('N'))
$stage = Join-Path $work 'bin'
$null = New-Item -ItemType Directory -Path $stage
Copy-Item -LiteralPath (Join-Path $Build 'Hue Light Studio.exe'),(Join-Path $Build 'lumen-engine.exe') -Destination $stage
Copy-Item -LiteralPath (Join-Path $root 'licenses') -Destination $stage -Recurse
Copy-Item -LiteralPath (Join-Path $root 'docs') -Destination $stage -Recurse
foreach ($file in 'LICENSE', 'README.md', 'README.tr.md', 'CONTRIBUTING.md', 'CONTRIBUTING.tr.md') {
    Copy-Item -LiteralPath (Join-Path $root $file) -Destination $stage
}
$exe = Join-Path $stage 'Hue Light Studio.exe'
$languages = @('en') + @(Get-ChildItem -LiteralPath (Join-Path $root 'desktop/i18n') -Filter 'studio_*.ts' -File | ForEach-Object { $_.BaseName.Substring('studio_'.Length) })
$runtime = '--compiler-runtime'
if ($Installer) {
    # Ship the redistributable CRT beside the program without a system-wide install.
    cmake --install $Build --prefix $work --component StudioRuntime
    if ($LASTEXITCODE) { throw 'MSVC runtime deployment failed.' }
    foreach ($dll in 'msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll') {
        if (!(Test-Path -LiteralPath (Join-Path $stage $dll))) { throw "Missing MSVC runtime file $dll" }
    }
    $runtime = '--no-compiler-runtime'
}
windeployqt --release $runtime --qmldir (Join-Path $root 'desktop/ui') --translations ($languages -join ",") $exe
if ($LASTEXITCODE) { throw 'Qt deployment failed' }
$null = New-Item -ItemType Directory -Force -Path $Output
$archive = Join-Path (Resolve-Path $Output) 'Hue-Light-Studio-Windows-x64.zip'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$temp = $archive + '.' + [guid]::NewGuid().ToString('N')
[IO.Compression.ZipFile]::CreateFromDirectory($stage,$temp)
Move-Item -Force -LiteralPath $temp -Destination $archive
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'install-windows.ps1') -Destination $Output -Force
Write-Output $archive

if ($Installer) {
    $version = (Get-Content -LiteralPath (Join-Path $Build 'version.txt') -Raw).Trim()
    if ($version -notmatch '^\d+\.\d+\.\d+$') { throw 'Unexpected version.' }
    $compiler = Join-Path ${env:ProgramFiles(x86)} 'NSIS\makensis.exe'
    if (!(Test-Path -LiteralPath $compiler)) { $compiler = (Get-Command makensis.exe).Source }

    # Limit uninstall to shipped files and empty package directories.
    $manifest = Join-Path $work 'uninstall.nsh'
    $commands = Get-ChildItem -LiteralPath $stage -Recurse -Force |
        Sort-Object FullName -Descending | ForEach-Object {
            $relative = $_.FullName.Substring($stage.Length + 1).Replace('$', '$$')
            $command = if ($_.PSIsContainer) { 'RMDir' } else { 'Delete' }
            $command + ' "$INSTDIR\' + $relative + '"'
        }
    [IO.File]::WriteAllLines($manifest, [string[]]$commands, [Text.UTF8Encoding]::new($true))
    $outputPath = (Resolve-Path -LiteralPath $Output).Path
    & $compiler '/V2' "/DSTUDIO_VERSION=$version" "/DPAYLOAD=$stage" "/DREMOVE_LIST=$manifest" `
        "/DPACKAGE_DIR=$outputPath" (Join-Path $PSScriptRoot 'windows.nsi')
    if ($LASTEXITCODE) { throw 'Windows installer build failed.' }
}
