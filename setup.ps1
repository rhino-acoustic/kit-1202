# setup.ps1 - download the kit (about 870 MB) next to this file into .\kit and check it. Run once.
# usage: powershell -ExecutionPolicy Bypass -File setup.ps1
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$url  = 'https://github.com/rhino-acoustic/kit-1202/releases/download/r1/b13_1202.zip'
$sha  = '3c092f512e9ea0d7b4301c9ed23aa3eb3b4b92070d409d4f68677cfff2f8b77f'
$zip  = Join-Path $here 'b13_1202.zip'
$kit  = Join-Path $here 'kit'
if (Test-Path (Join-Path $kit 'run.cmd')) { Write-Output "kit already here: $kit"; exit 0 }
if (-not (Test-Path $zip)) {
  Write-Output "downloading $url"
  $ProgressPreference = 'SilentlyContinue'
  [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
  Invoke-WebRequest -Uri $url -OutFile $zip -UseBasicParsing
}
$h = (Get-FileHash $zip -Algorithm SHA256).Hash.ToLower()
if ($h -ne $sha) { throw "sha256 mismatch: $h (expected $sha). Delete $zip and run again." }
New-Item -ItemType Directory -Force $kit | Out-Null
$tar = Join-Path $env:SystemRoot 'System32\tar.exe'          # Windows tar reads zip; a Git/MSYS tar on PATH does not
if (Test-Path $tar) { & $tar -xf $zip -C $kit } else { Expand-Archive -Path $zip -DestinationPath $kit -Force }
if (-not (Test-Path (Join-Path $kit 'run.cmd'))) { throw "unpack failed: $kit\run.cmd missing" }
Write-Output "ok: $kit"
