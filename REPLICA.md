# REPLICA - istruzioni per l'LLM che attiva "GymBuilder" su un PC nuovo

Sei un assistente (Claude, Codex, agy...) e l'utente ti ha chiesto di rendere attivo questo
progetto su una postazione nuova. Segui i passi in ordine. Dove c'è **CHIEDI**, fermati e chiedi
all'utente; non inventare valori. Rispondi in italiano, passo passo, in parole semplici.

Regole:
- Mai leggere, stampare o scrivere nei file valori di chiavi o token: controlla solo se una variabile
  esiste (`[string]::IsNullOrEmpty([Environment]::GetEnvironmentVariable("NOME","User"))`).
- Non chiedere mai di incollare una chiave in chat: l'utente la salva come variabile utente di Windows
  (icona "Collega account" se c'è, altrimenti `[Environment]::SetEnvironmentVariable("NOME","valore","User")`
  scritto da lui in PowerShell).
- Prima di costi o cambi su servizi esterni chiedi conferma.
- Codice: `gh auth login -h github.com --web` se serve (il codice si conferma su
  https://github.com/login/device, anche dal telefono), poi
  `git clone https://github.com/nuovorossi1-blip/gymbuilder` dentro `C:\Users\<utente>\Remoto\progetti`.

## Pubblicazione: attenzione
Questo repository è legato a **Vercel**: un push su `main` può pubblicare online da solo e consuma i limiti
del piano gratuito (già esauriti in passato). **Mai fare push o deploy senza l'ok esplicito dell'utente.**

## Cosa fa e come gira oggi
App React + Vite + Supabase (auth, RLS) per generare ed eseguire allenamenti. Produzione prevista su Vercel;
dal 06/10/2026 gira **temporaneamente sul PC**: server locale `server-locale/server.mjs` su `127.0.0.1:3001`,
pubblicato con Tailscale Funnel `:10000`. APK Android con aggiornamento automatico (`android-apk-auto-update.md`).

## 1. Cosa chiedere subito all'utente
**CHIEDI**:
1. Vuoi GymBuilder **acceso** su questo PC (server locale + Funnel) o solo pronto per lavorarci?
2. Accesso a Supabase e Vercel del progetto (per copiare le variabili).
3. Chiavi per le funzioni AI (DeepSeek, Tavily) e il percorso di Python/SearXNG, se usate.

## 2. Programmi
Node.js 22, Git, GitHub CLI; Tailscale se serve l'accesso da fuori; JDK 21 e Android SDK solo per l'APK.

## 3. Chiavi
- `.env` nella radice (per `npm run dev`/build): `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY`
  (Supabase → Project Settings → API). Modello: `.env.example`.
- `server-locale/.env` (variabili copiate da Vercel; mai su GitHub, non leggerlo né stamparlo). Nomi usati:
  `SUPABASE_URL`, `SUPABASE_ANON_KEY`/`SUPABASE_PUBLISHABLE_KEY`, `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY`,
  `DEEPSEEK_API_KEY`, `TAVILY_API_KEY`, `SEARXNG_URL`, `CRON_SECRET`, `LLM_FALLBACK_USER_ID`; facoltative
  `PORTA`, `GYM_DIST`, `GYM_GOOGLE`, `GYM_PYTHON`.
**CHIEDI** all'utente di creare i due file (da Vercel o dal PC vecchio).

## 4. Installazione (solo se l'utente lo vuole acceso)
1. `npm ci`, poi `powershell -File scripts\build-locale.ps1` (prende le `VITE_` da `server-locale\.env`; con `npm run build` da solo l'app si apre VUOTA).
2. `powershell -ExecutionPolicy Bypass -File server-locale\installa.ps1`: attività
   **"GymBuilder - Server locale"** (all'accesso, nascosta) e `tailscale funnel --bg --https=10000 http://127.0.0.1:3001`.

### Tailscale Funnel (accesso da fuori, configurazione temporanea)
Sul PC originale le app sono raggiungibili da fuori con **Tailscale Funnel** sul nome
`pc-claude.tailcad625.ts.net`: Guacamole HTTPS 443 → `127.0.0.1:8080`, PronoBlast 8443 → `127.0.0.1:3000`,
GymBuilder 10000 → `127.0.0.1:3001`, Gestionale palestra 443 `/palestra` → `127.0.0.1:3080/palestra`.
Sul PC nuovo: installa Tailscale (`winget install Tailscale.Tailscale`), **CHIEDI** all'utente di fare l'accesso
al suo account Tailscale, poi il comando `tailscale funnel` indicato sotto. Il nome del PC cambia l'indirizzo:
**CHIEDI** se va bene un indirizzo nuovo (va aggiornato dove è scritto: app, APK, bot).
Prima di cambiare una pubblicazione Funnel controlla che le altre (Guacamole e le altre app) restino attive.

## 5. Prove
1. `npm test` (vitest) e `npm run lint`.
2. `http://127.0.0.1:3001` apre l'app; da fuori l'indirizzo Funnel `:10000`; login con un account di prova.
3. APK: vedi `android-apk-auto-update.md` (l'URL del server dentro l'APK dipende dall'indirizzo pubblico).

## Google Play (privata, solo Test interno) - traccia per chi riprende (11/12/2026)
- REGOLA DELL'UTENTE: l'app su Google Play la usa SOLO lui. Solo canale "Test interno", elenco tester "Io" con i suoi
  due Gmail. MAI produzione, test aperto o chiuso, mai altri tester o link condiviso senza sua richiesta esplicita.
  Prima di premere "Avvia release" chiedere sempre l'ok.
- Play Console: account sviluppatore personale "smaugdrago" (lo ha creato e pagato l'utente), app "GymBuilder",
  pacchetto `app.gymbuilder.mobile`, gratuita. Telefono e orologio = stesso pacchetto, due pacchetti AAB.
- Accesso dal PC: profilo Edge dedicato `%LOCALAPPDATA%\play-console-edge`, aperto nascosto con
  `--remote-debugging-port=9360`; l'accesso Google lo fa l'utente una volta (finestra visibile, senza porta di debug),
  poi lo si comanda con Playwright `connectOverCDP`. Su un PC nuovo: CHIEDERE all'utente di rifare l'accesso.
- Firma: Play App Signing (la chiave dell'app la tiene Google). Chiave di caricamento `upload.jks` fuori da git
  (`%LOCALAPPDATA%\gymbuilder-firma\`), password nella variabile utente `GYMBUILDER_UPLOAD_PASS`. Se manca su un PC
  nuovo: chiedere all'utente la copia; se persa, si chiede a Google di sostituirla (Play Console -> Integrita' app).
- Aggiornamento obbligatorio dell'orologio Wear OS (23/12/2026): all'apertura l'orologio legge `orologio` da
  `/api/versione-minima` (indirizzo in `android/wear/.../Versione.kt`, `SERVER_URL`: cambiarlo se cambia il server) e, se la sua
  versione e' minore, mostra solo "AGGIORNAMENTO". DOPO ogni pubblicazione, e solo quando il Play Store dell'orologio offre
  davvero la versione nuova, scrivere il suo numero in `api/_versione-minima.json` (campo `orologio`, niente riavvio).
  NON usare `play-bundle.ps1 -AlzaMinima` per l'orologio: alza il numero prima della pubblicazione e blocca l'app. 0 = spento.
- Dettagli e fasi: PIANO.md, "Mappa 11/12/2026 ore 21:30".

## Garmin: caratteri, prove e copia (23/12/2026)
- Caratteri e icone bitmap si rigenerano con Python 3 + Pillow: `python garmin/tools/genera_caratteri_venu.py` (Venu X1) e `python garmin/tools/genera_tela_mip.py` (255/955). Font in `garmin/tools/font` (Rajdhani e Barlow: licenza OFL). Un glifo Garmin non puo' superare 255 px di larghezza.
- `monkey.jungle`: Venu usa `source-venux1`, i MIP `source-mip`, gli altri AMOLED `source-novenu` + `source-titolo`. `monkey-beta.jungle` + `manifest-beta.xml` = beta privata, solo Venu X1.
- Compilare al massimo 2 modelli insieme: WSL ha 6 GB e ospita altri servizi (5 insieme lo hanno bloccato). La chiave di firma sviluppatore sta fuori da git: su un PC nuovo CHIEDERLA all'utente.
- Prove: `monkeyc ... -t` e `monkeydo <prg> <modello> -t` nel simulatore, su venux1, fr255m, fr255s.
- Copia col cavo: file `GYMBUILD.PRG` in `GARMIN/Apps` dell'orologio; Windows chiede di confermare "Copia e sostituisci"; poi rileggere il file e confrontare l'impronta.
- La sfida (obiettivo di durata) sui Garmin arriva da `api/garmin.js`: dopo una modifica il server va riavviato, con ok dell'utente.
