param([string]$Build = 'build', [string]$Output = 'dist')
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$stage = Join-Path ([IO.Path]::GetTempPath()) ('hue-light-studio-' + [guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $stage
Copy-Item -LiteralPath (Join-Path $Build 'Hue Light Studio.exe'),(Join-Path $Build 'lumen-engine.exe') -Destination $stage
Copy-Item -LiteralPath (Join-Path $root 'licenses') -Destination $stage -Recurse
Copy-Item -LiteralPath (Join-Path $root 'README.md') -Destination $stage
$exe = Join-Path $stage 'Hue Light Studio.exe'
$languages = @('en') + @(Get-ChildItem -LiteralPath (Join-Path $root 'desktop/i18n') -Filter 'studio_*.ts' -File | ForEach-Object { $_.BaseName.Substring('studio_'.Length) })
windeployqt --release --compiler-runtime --qmldir (Join-Path $root 'desktop/ui') --translations ($languages -join ",") $exe
if ($LASTEXITCODE) { throw 'Qt deployment failed' }
$null = New-Item -ItemType Directory -Force -Path $Output
$archive = Join-Path (Resolve-Path $Output) 'Hue-Light-Studio-Windows-x64.zip'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$temp = $archive + '.' + [guid]::NewGuid().ToString('N')
[IO.Compression.ZipFile]::CreateFromDirectory($stage,$temp)
Move-Item -Force -LiteralPath $temp -Destination $archive
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'install-windows.ps1') -Destination $Output -Force
Write-Output $archive
