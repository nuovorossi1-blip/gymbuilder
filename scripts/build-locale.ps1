# Compila la pagina web per il server del PC (gym.redapp.dev) con le VITE_ di server-locale\.env.
# Senza queste variabili l'app si apre VUOTA (errore "Configurazione mancante"): mai lanciare npm run build da solo.
# I valori passano solo al processo di vite, non vengono stampati.
$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')
Get-Content server-locale\.env | Where-Object { $_ -match '^VITE_[A-Z_]+=' } | ForEach-Object {
  $k, $v = $_.Split('=', 2); Set-Item -Path "env:$k" -Value $v.Trim().Trim('"')
}
if (-not $env:VITE_SUPABASE_URL -or -not $env:VITE_SUPABASE_ANON_KEY) { throw 'Mancano VITE_SUPABASE_URL / VITE_SUPABASE_ANON_KEY in server-locale\.env' }
npm run build
if ($LASTEXITCODE -ne 0) { throw "build fallita ($LASTEXITCODE)" }
$js = Get-ChildItem dist\assets\index-*.js | Select-Object -First 1
if (-not (Select-String -Path $js.FullName -Pattern '\.supabase\.co' -Quiet)) { throw 'dist senza indirizzo Supabase: NON servire questa build' }
Write-Host 'Build pronta in dist (servita subito da gym.redapp.dev).'
