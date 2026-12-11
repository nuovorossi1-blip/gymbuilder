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
1. `npm ci`, poi `npm run build` (con le `VITE_` giuste: finiscono dentro `dist`).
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
