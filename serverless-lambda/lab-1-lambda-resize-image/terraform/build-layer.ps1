$ErrorActionPreference = "Stop"

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$BuildDir = Join-Path $ScriptDir "build"
$LayerRoot = Join-Path $BuildDir "layer"
$PythonDir = Join-Path $LayerRoot "python"
$ZipPath = Join-Path $BuildDir "pillow-layer.zip"

if (Test-Path -LiteralPath $LayerRoot) {
    Remove-Item -LiteralPath $LayerRoot -Recurse -Force
}

New-Item -ItemType Directory -Force -Path $PythonDir | Out-Null

python -m pip install Pillow `
    --platform manylinux2014_x86_64 `
    --target $PythonDir `
    --implementation cp `
    --python-version 3.12 `
    --only-binary=:all: `
    --no-deps `
    --upgrade

if (Test-Path -LiteralPath $ZipPath) {
    Remove-Item -LiteralPath $ZipPath -Force
}

Compress-Archive -Path (Join-Path $LayerRoot "python") -DestinationPath $ZipPath -Force
Write-Host "Created $ZipPath"
