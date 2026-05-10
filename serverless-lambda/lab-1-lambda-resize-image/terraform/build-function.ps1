$ErrorActionPreference = "Stop"

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$LabDir = Split-Path -Parent $ScriptDir
$BuildDir = Join-Path $ScriptDir "build"
$FunctionRoot = Join-Path $BuildDir "function"
$SourceFile = Join-Path $LabDir "resize-image-lambda.py"
$HandlerFile = Join-Path $FunctionRoot "lambda_function.py"
$ZipPath = Join-Path $BuildDir "function.zip"

if (-not (Test-Path -LiteralPath $SourceFile)) {
    throw "Cannot find source file: $SourceFile"
}

if (Test-Path -LiteralPath $FunctionRoot) {
    Remove-Item -LiteralPath $FunctionRoot -Recurse -Force
}

New-Item -ItemType Directory -Force -Path $FunctionRoot | Out-Null
Copy-Item -LiteralPath $SourceFile -Destination $HandlerFile

if (Test-Path -LiteralPath $ZipPath) {
    Remove-Item -LiteralPath $ZipPath -Force
}

Compress-Archive -Path (Join-Path $FunctionRoot "*") -DestinationPath $ZipPath -Force
Write-Host "Created $ZipPath"
