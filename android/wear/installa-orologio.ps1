# Installa GymBuilder sull'orologio Wear OS (e, se chiesto, la versione del telefono col collegamento)
# via "Debug wireless" dal PC. Telefono, orologio e PC sulla stessa rete Wi-Fi.
#
# Prima volta (abbinamento, una volta per dispositivo): sul dispositivo "Debug wireless" ->
# "Associa nuovo dispositivo" mostra codice + indirizzo:porta.
#   .\installa-orologio.ps1 -Abbina 192.168.1.50:41234 -Codice 123456
# Installazione (indirizzo:porta della schermata principale di "Debug wireless"):
#   .\installa-orologio.ps1 -Orologio 192.168.1.50:37000
#   .\installa-orologio.ps1 -Orologio 192.168.1.50:37000 -Telefono 192.168.1.60:40000
# -SenzaBuild usa gli APK gia' compilati.
param(
    [string]$Abbina, [string]$Codice,
    [string]$Orologio, [string]$Telefono,
    [switch]$SenzaBuild
)
$ErrorActionPreference = 'Stop'
$android = Split-Path $PSScriptRoot -Parent
$sdk = if ($env:ANDROID_HOME) { $env:ANDROID_HOME } else { "$env:LOCALAPPDATA\Android\Sdk" }
$env:ANDROID_HOME = $sdk
$adb = Join-Path $sdk 'platform-tools\adb.exe'
if (-not (Test-Path $adb)) { throw "adb non trovato in $sdk (installa Android SDK platform-tools)" }

function Invoke-Adb { param([string[]]$Argomenti)
    # adb scrive gli errori su stderr: non deve fermare lo script prima del messaggio chiaro.
    $vecchio = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    $out = & $adb @Argomenti 2>&1 | Out-String
    $ErrorActionPreference = $vecchio
    Write-Host $out.Trim()
    if ($LASTEXITCODE -ne 0) { throw "adb $($Argomenti -join ' ') fallito" }
    return $out
}

if ($Abbina) {
    if (-not $Codice) { throw 'Con -Abbina serve anche -Codice (6 cifre mostrate sul dispositivo)' }
    $o = try { Invoke-Adb @('pair', $Abbina, $Codice) } catch { '' }
    if ($o -notmatch 'Successfully paired') { throw 'Abbinamento non riuscito: ricontrolla codice e porta (cambiano ogni volta)' }
    Write-Host 'ABBINATO. Ora lancia lo script con -Orologio (o -Telefono) e l indirizzo della schermata principale.'
    if (-not $Orologio -and -not $Telefono) { exit 0 }
}
if (-not $Orologio -and -not $Telefono) { throw 'Indica -Orologio e/o -Telefono (indirizzo:porta)' }

$apkWear = Join-Path $android 'wear\build\outputs\apk\debug\wear-debug.apk'
$apkApp = Join-Path $android 'app\build\outputs\apk\debug\app-debug.apk'

if (-not $SenzaBuild) {
    Push-Location $android
    $gradle = Join-Path $android 'app\build.gradle'
    $originale = [IO.File]::ReadAllText($gradle)
    try {
        $compiti = @(':wear:assembleDebug')
        if ($Telefono) {
            # Pagine web dell'app (React) dentro l'APK del telefono.
            Push-Location (Split-Path $android -Parent)
            try {
                npm run build
                if ($LASTEXITCODE -ne 0) { throw 'Build web fallita' }
                npx cap copy android
                if ($LASTEXITCODE -ne 0) { throw 'cap copy fallito' }
            } finally { Pop-Location }
            # Stesso numero di versione dell'ultima uscita su GitHub: cosi' l'aggiornamento automatico
            # non la sostituisce con la versione senza orologio; la prossima uscita (piu' alta) si.
            $ultima = (gh release list -R nuovorossi1-blip/gymbuilder -L 1 --json tagName --jq '.[0].tagName') -replace '^apk-v1\.0\.', ''
            if ($ultima -notmatch '^\d+$') { throw "Versione dell'ultima uscita non letta ($ultima)" }
            $nuovo = $originale -replace 'versionCode \d+', "versionCode $ultima" -replace 'versionName "[^"]*"', "versionName `"1.0.$ultima-orologio`""
            [IO.File]::WriteAllText($gradle, $nuovo)
            $compiti += ':app:assembleDebug'
        }
        & .\gradlew.bat @compiti --console=plain -q
        if ($LASTEXITCODE -ne 0) { throw 'Compilazione fallita' }
    } finally {
        [IO.File]::WriteAllText($gradle, $originale)
        Pop-Location
    }
}

foreach ($d in @(@{ nome = 'orologio'; ind = $Orologio; apk = $apkWear }, @{ nome = 'telefono'; ind = $Telefono; apk = $apkApp })) {
    if (-not $d.ind) { continue }
    $o = Invoke-Adb @('connect', $d.ind)
    if ($o -notmatch 'connected') { throw "Non collegato al $($d.nome): Debug wireless acceso? Stessa rete Wi-Fi? Porta giusta?" }
    # -r aggiorna senza perdere i dati, -d accetta lo stesso numero di versione gia' installato.
    $o = Invoke-Adb @('-s', $d.ind, 'install', '-r', '-d', $d.apk)
    if ($o -notmatch 'Success') { throw "Installazione sul $($d.nome) non riuscita" }
    Write-Host "OK: GymBuilder installato: $($d.nome) ($($d.ind))"
}
