# Pacchetti per Google Play (SOLO test interno, regola dell'utente: vedi REPLICA.md "Google Play").
# Crea dist-play\gymbuilder-telefono-<n>.aab e dist-play\gymbuilder-orologio-<n+1>.aab firmati con la chiave di caricamento.
# Chiave: %LOCALAPPDATA%\gymbuilder-firma\upload.jks; password nella variabile utente GYMBUILDER_UPLOAD_PASS (mai stampata).
param(
  [int]$VersionCode = 0,
  [switch]$AlzaMinima
)
$ErrorActionPreference = 'Stop'
$radice = Join-Path $PSScriptRoot '..'
Set-Location $radice
$jks = Join-Path $env:LOCALAPPDATA 'gymbuilder-firma\upload.jks'
if (-not (Test-Path $jks)) { throw "Manca la chiave $jks (vedi REPLICA.md, sezione Google Play)" }
$pw = [Environment]::GetEnvironmentVariable('GYMBUILDER_UPLOAD_PASS', 'User')
if (-not $pw) { throw 'Manca la variabile GYMBUILDER_UPLOAD_PASS' }
# Numero sempre crescente: minuti dal 1970 x 2 (telefono pari, orologio dispari = +1).
if ($VersionCode -le 0) { $VersionCode = [int]([DateTimeOffset]::UtcNow.ToUnixTimeSeconds() / 60) * 2 }

# 1) pagina web con le impostazioni giuste e copia nell'app Android
& (Join-Path $PSScriptRoot 'build-locale.ps1')
npx cap sync android
if ($LASTEXITCODE -ne 0) { throw 'cap sync fallito' }

# 2) pacchetti firmati (le variabili valgono solo per questo processo)
$env:GYMBUILDER_STORE_FILE = $jks
$env:GYMBUILDER_STORE_PASSWORD = $pw
$env:GYMBUILDER_KEY_ALIAS = 'upload'
$env:GYMBUILDER_KEY_PASSWORD = $pw
if (-not $env:ANDROID_HOME) { $env:ANDROID_HOME = Join-Path $env:LOCALAPPDATA 'Android\Sdk' }
Push-Location android
try {
  .\gradlew.bat :app:bundleRelease :wear:bundleRelease "-PplayVersionCode=$VersionCode" -q
  if ($LASTEXITCODE -ne 0) { throw "gradle fallito ($LASTEXITCODE)" }
} finally { Pop-Location; Remove-Item env:GYMBUILDER_STORE_PASSWORD, env:GYMBUILDER_KEY_PASSWORD -ErrorAction SilentlyContinue }

$out = Join-Path $radice 'dist-play'
New-Item -ItemType Directory -Force $out | Out-Null
Copy-Item android\app\build\outputs\bundle\release\app-release.aab (Join-Path $out "gymbuilder-telefono-$VersionCode.aab") -Force
Copy-Item android\wear\build\outputs\bundle\release\wear-release.aab (Join-Path $out "gymbuilder-orologio-$($VersionCode + 1).aab") -Force
Write-Host "Pacchetti pronti in dist-play: telefono $VersionCode, orologio $($VersionCode + 1)"

if ($AlzaMinima) {
  $fileMinima = Join-Path $radice 'api\_versione-minima.json'
  $garmin = 0
  if (Test-Path $fileMinima) {
    try {
      $corrente = Get-Content -Raw -Path $fileMinima | ConvertFrom-Json
      if ($null -ne $corrente.garmin) { $garmin = [int]$corrente.garmin }
    } catch { $garmin = 0 }
  }
  $nuova = [ordered]@{
    telefono = $VersionCode
    orologio = ($VersionCode + 1)
    garmin = $garmin
  } | ConvertTo-Json
  [System.IO.File]::WriteAllText($fileMinima, "$nuova`n", [System.Text.UTF8Encoding]::new($false))
  Write-Host "Versione minima aggiornata in api\_versione-minima.json: telefono $VersionCode, orologio $($VersionCode + 1)"
}
