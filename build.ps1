# Builds bin\Chico.exe with the 64-bit command-line compiler (dcc64 must be on PATH).
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
New-Item -ItemType Directory -Force bin, dcu | Out-Null
# The strings unit holds Turkish text and must stay UTF-8 with a byte order mark.
$strings = Join-Path $PSScriptRoot 'src\Chico.App.Strings.pas'
$bytes = [IO.File]::ReadAllBytes($strings)
if (-not ($bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)) {
  [IO.File]::WriteAllBytes($strings, [byte[]](0xEF, 0xBB, 0xBF) + $bytes)
}
# The command-line compiler does not build .rc files named in {$R}; the IDE does.
brcc32 '-fores\Chico.Manifest.res' 'res\Chico.Manifest.rc' | Out-Null
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
# The application's icon; res\Chico.ico is made by tools\make-icon.ps1.
brcc32 '-fores\Chico.Icon.res' 'res\Chico.Icon.rc' | Out-Null
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
dcc64 -B -Q -Ebin -NUdcu Chico.dpr
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
