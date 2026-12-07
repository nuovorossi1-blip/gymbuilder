# PIANO - GymBuilder: coach che rispetta i rifiuti + app semplice (07/12/2026)

Capo: Claude Opus 5.5. Analisi: Astra (Codex gpt-6-astra) e Argon (agy; Argon non piu' offerto, girato su
Gemini 4 Neon medium). Pareri in `Remoto/consegne/2026-12-07-gymbuilder-analisi/` (parere-astra.md, parere-argon.md).
Stato: **OK DELL'UTENTE 07/12 14:40 - IN ESECUZIONE**. Fase in corso: CHIUSURA (F1-F5 fatte e committate; push e verifiche finali). Lavori in `Remoto/consegne/2026-12-07-gymbuilder-lavori/`.
Squadra (richiesta utente): scrittore Astra (Codex gpt-6-astra), rilettura agy Gemini 4 Neon high (Argon non e' piu'
offerto da agy: solo come 'Orchestrator'), verifica e prove del capo.

## Obiettivo
1. Il coach rispetta SEMPRE cio' che il cliente rifiuta (attrezzi ed esercizi), subito e nelle chat successive,
   e non promette azioni che l'app non sa fare.
2. App semplice: all'apertura la MIA scheda e la prossima seduta con esercizi e tasto Inizia; salvati da
   scorrere e aprire; storico completo con carichi e progressione per esercizio.
3. Grafica uniforme allo standard AI-OS (grafite/oro, Manrope + Barlow Condensed), verificata a 412 px.

## Cause verificate dal capo nel codice
- `Coach.tsx:357-359`: in chat si rimandano al coach solo gli esercizi sconosciuti; attrezzi esclusi e vietati no.
- `Coach.tsx:178` e `:313`: il piano e' controllato con la cartella VECCHIA (il rifiuto appena detto non conta).
- `plan.ts:180` `controllaPiano`: non controlla `attrezzi_esclusi`.
- `cartella.ts:30` `abbinaEsercizio`: niente `english_name`, sinonimi, varianti ("V push up" -> nessun abbinamento;
  in catalogo e' `pike_push_up` "Piegamenti a V" + `pike_push_up_facile`).
- Nessun campo per "non mi piace" (gusto): finisce in `esercizi_perdita_tensione` = solo -60 punti (`scheletro.ts:335`).
- `Create.tsx`, `WorkoutPreview.tsx`, `EditScheda.tsx` ignorano gli attrezzi esclusi.
- `Coach.tsx:296`: salvataggio cartella fallito ignorato in silenzio.
- `prompt.ts:54` "chat libera, QUALSIASI cosa" senza elenco di cosa l'app NON sa fare -> funzioni inventate.
- `useCoach.ts:33`: carica i PRIMI 600 messaggi, non gli ultimi.
- `History.tsx:87`: `slice(0, 1)` -> lo storico mostra 1 sola seduta; nessuna pagina carichi/progressione.
- `EditScheda.tsx:203` regex `/D/g` (dovrebbe essere `/\D/g`); `server-locale/server.mjs:133` `(d*)` invece di `(\d*)`.
- `WorkoutPreview.tsx:444` barra Salva/Annulla `bottom-4 z-40` sopra la barra di navigazione.

## Cosa si costruisce / cosa NO
SI: correzioni coach e filtri, prompt con azioni chiuse, storico+progressi, nuova navigazione, pulizia grafica.
NO: motori di generazione (Bodybuilding, Forza, CrossFit...) restano uguali; database Supabase: solo ~10 esercizi correttivi aggiunti
(salvo campo JSON nella cartella, che e' gia' un JSON libero); non si cancella `Create.tsx` ne' l'Archivio;
niente pubblicazione su Vercel senza ok esplicito; niente cambio di fornitore LLM.

## Fasi (ognuna: scrittore Codex, rilettura agy Gemini, verifica del capo)
F1 - Rifiuti rispettati (priorita' massima)
  - Campo `esercizi_esclusi` nella cartella (gusto, tassativo come i vietati); il prompt lo usa per "non mi piace".
  - `abbinaEsercizio`: id, nome, `english_name`, sinonimi brevi (es. "v push up", "pike") e varianti sorelle.
  - Un solo filtro centrale (attrezzi + esercizi esclusi + vietati) usato da Coach, controllaPiano, Create,
    WorkoutPreview (sostituzioni) ed EditScheda.
  - In chat: violazioni dei rifiuti = errore bloccante, rimandato al coach con cartella aggiornata; se resta,
    il tasto Accetta e' bloccato e l'app dice quale esercizio viola.
  - Errore visibile se la cartella non si salva; caricare gli ULTIMI 600 messaggi; regex Serie e Range APK.
  - Cartella: mostra e permette di togliere attrezzi/esercizi esclusi.
  - Prova: test vitest (V push up, elastici, varianti, piano bloccato, cartella aggiornata nello stesso turno);
    prova reale col coach: "non voglio elastici e V push up" -> spariscono subito e al messaggio successivo.
  - LIMITE ESERCIZI (richiesta utente 07/12, regola dell'app, non solo del prompt): 5-6 esercizi per seduta,
    massimo assoluto 7. Esclusi dal conteggio: riscaldamento (esercizi semplici e rapidi, 10-15 min max) e
    defaticamento finale facoltativo (5-10 min). Oggi il numero lo decide lo scheletro senza tetto: si aggiunge
    il tetto in `scheletro.ts`/`controllaPiano` (piano con 8+ esercizi = bloccato e rimandato al coach).
F2 - Coach che valuta come un professionista + coach onesto
  - Colloquio guidato sul fastidio: dove esattamente, quale movimento e in che punto fa male, da quanto, a riposo o
    di notte, cosa lo migliora. Poi il coach spiega in parole semplici l'ipotesi (mai diagnosi) e agisce su 3 livelli:
    1) correzione dell'esecuzione (presa, gomiti, ampiezza, angolo, carico); 2) sostituzione dell'esercizio;
    3) esercizi di rinforzo/correttivi mirati (es. spalla -> extrarotazioni per la cuffia dei rotatori, face pull;
       ginocchio -> leg extension parziale, terminal knee extension), dentro il tetto dei 7.
  - Segnali d'allarme (dolore forte, a riposo o di notte, formicolii, gonfiore, trauma, peggiora da settimane):
    stop sull'esercizio e invito a medico/fisioterapista. Il fastidio resta nella cartella e si ricontrolla a ogni chat.
  - Ricerca web: Google Modalita' AI con Edge reale come Jupiter (`Jupiter/src/tipster-google.mjs`,
    `scripts/tipster_google.py`), con domanda specifica (fastidio + movimento + stile di allenamento); ripiego
    SearXNG e poi Tavily (gia' in `api/ricerca.js`). La risposta del coach cita le fonti. Google via Edge funziona
    solo con l'app sul PC: su Vercel restera' il ripiego.
  - Catalogo: oggi mancano esercizi correttivi (niente extrarotazioni per la cuffia, Y-T-W, terminal knee
    extension...). Si aggiungono ~10 esercizi con istruzioni (unica modifica ai dati Supabase: righe nuove, nessuna
    tolta o cambiata).
  - Coach onesto: elenco chiuso di cosa puo' fare (i campi JSON reali) e cosa NO (promemoria, notifiche, avviare
    allenamenti, protocolli non eseguiti dal Runner); "proposto" diverso da "salvato" (salvato solo dopo Accetta).
  - Prova: test sul prompt; 3 casi reali con l'account di prova (spalla che fa male alle alzate laterali, ginocchio
    allo squat, richiesta di promemoria): domande giuste, correzione + correttivo nella scheda, fonti, nessuna
    promessa falsa, massimo 7 esercizi.
  - **Esito 07/12 15:45 (capo)**: 427/427 test, tsc ok. Prove reali sulla copia 3011: spalla (domande giuste, Google
    con fonti ISSalute, correzione nella nota, alzate al cavo/macchina), ginocchio alla leg extension (isometria come
    correttivo + slot coperto, 7 esercizi, nessun errore), promemoria ("l'app non lo fa, segnalo nel calendario").
    Cambi rispetto al piano: Google si apre vuoto e la domanda si scrive nel riquadro (con l'indirizzo scattava il
    "non sono un robot"); dopo un captcha Google resta in pausa 15 min; SearXNG filtrato (dava pagine estranee);
    l'app rimanda al coach una volta il piano se promette un rinforzo che non c'e' o se il correttivo ruba uno slot.
F2b - Metodo 6-7-6 come programma dell'utente (richiesta utente 07/12 15:05, schema completo incollato in chat,
      copia in `Remoto/consegne/2026-12-07-gymbuilder-lavori/metodo-676.md`)
  - Settimana: G1 Spinta A, G2 Tirata A, G3 Gambe, G4 riposo, G5 Spinta B, G6 Tirata B, G7 riposo.
  - Spinta A/B 6 esercizi (2 spalle, 2 petto, 1 bicipiti, 1 tricipiti; sequenza Spalle-Petto-Bicipiti-Petto-Spalle-
    Tricipiti); Tirata A/B 7 (2 spalle post., 3 dorso, 1 tricipiti, 1 bicipiti; Spalle P.-Dorso-Tricipiti-Dorso-
    Spalle P.-Dorso-Bicipiti); Gambe 6 (quad multi, fem multi, quad isol, fem isol, polpacci, core/adduttori).
    Le B hanno gli stessi conteggi delle A, cambiano solo angoli/attrezzi. 3 serie per esercizio.
  - Regole: alternanza intercalata, inversione braccia, zero carico assiale (niente esercizi che caricano la
    colonna: il filtro dell'app li esclude in questo metodo).
  - Progressione doppia: range (es. 10-12); chiuse tutte le serie al massimo -> +2,5-5% e si riparte dal minimo.
    Scarico ogni 5-6 settimane: 3 -> 2 serie, stessi pesi, per una settimana. Spalle: se affaticate, 2 serie sul
    secondo esercizio di spalle (24 -> 20 serie dirette).
  - Come: scheletro "676" scelto per l'utente (sostituisce lo scheletro automatico solo se il metodo e' attivo); il
    coach sceglie gli esercizi per ogni posto con i rifiuti e i fastidi; esercizi dell'utente come prima scelta.
  - Catalogo: quasi tutti presenti; mancano/da verificare nel catalogo reale: pulldown a braccia tese, adductor
    machine, peck deck petto, lento avanti manubri, curl EZ (si aggiungono con i correttivi di F2).
  - Prova: test sullo scheletro 676 (conteggi e sequenze), programma generato per l'account di prova uguale allo schema.
  - **Esito 07/12 16:10 (capo)**: `metodo676.ts` + campo cartella `metodo` + selettore "Programma" in Cartella. Il
    riempimento automatico da' esattamente i 32 esercizi dello schema (test). Chat reale: "attivalo" -> metodo salvato;
    proposta con le 5 sedute dello schema adattata ai fastidi del cliente di prova; 440 test. Scarico e spalle
    affaticate: li applica il coach su richiesta (serie_cliente), non c'e' un conto automatico delle settimane.
F3 - Storico e progressi
  - Pagina Progressi: tutte le sedute (con pesi per esercizio) + tab per esercizio (ultimi carichi, differenza,
    mini-grafico), riusando `prestazioni.ts`/`weightHistory.ts`; peso precompilato distinto da quello confermato.
  - Il programma avanza alla seduta successiva solo a seduta completata, non all'apertura dell'anteprima.
  - Prova: test + 2 sedute di prova -> lista completa e progressione corretta.
  - **Esito 07/12 16:55 (capo)**: pagina `/progressi` (Esercizi con mini-grafico e differenza, Sedute apribili),
    peso "ripreso" distinto, programma che avanza solo a seduta registrata (anche da Salvati), Ripeti senza dati
    vecchi. 451 test; foto 412 px con 2 sedute finte; aprire una seduta lascia next_index fermo. Rilettura agy
    corretta (7 punti). Manca la voce nel menu: arriva con F4.
F4 - Navigazione semplice
  - Barra: Oggi - Schede - Progressi - Coach; Profilo in alto a destra.
  - Oggi: prossima seduta con elenco esercizi e un solo tasto Inizia, cambio rapido seduta A/B/C, salvati in riga
    da scorrere; strumenti secondari (Analizza, Peso, Cartella, Rapido) raccolti in fondo.
  - Schede: programma attivo + schede salvate (Archivio in fondo solo se non vuoto); apri -> esercizi -> Inizia.
  - Pagine come in Jupiter: tocchi una voce e si apre una pagina semplice e completa. Tocchi un esercizio -> come si
    fa (istruzioni + nota del coach), serie, ripetizioni, recupero, peso indicato e ultimo peso usato.
  - Prova: foto 412 e 1366 px; da apertura a "Inizia" in 1 tocco; nessun pulsante sotto la barra di sistema.
  - **Esito 07/12 17:30 (capo)**: barra Oggi/Schede/Progressi/Coach con icone disegnate; Oggi con Inizia visibile
    all'apertura (avvia subito, il programma avanza a fine seduta), chip delle sedute, esercizi toccabili ->
    `/esercizio/:id`; Schede con "Rapido" e Archivio solo se pieno. 453 test, foto 412/1366, rilettura agy corretta
    (swipe di pagina che rubava lo scorrimento delle righe, tab orfana, indice fuori range, catalogo senza Riprova).
F5 - Grafica
  - BottomNav vetro standard e icone pulite al posto delle emoji; via gradienti verdi/viola (un solo pulsante oro
    per schermata); `font-sans` -> Manrope; Coach piu' leggero; tabella Analizza senza scorrimento orizzontale.
  - Prova: foto 412/1366 di ogni pagina, controllo `visivo`, build e test verdi.
  - **Esito 07/12 (capo)**: emoji -> icone `Icona.tsx`; gradienti verdi/viola tolti; secondari `.btn-sec` e
    `.chip-on` a contorno oro; Analizza a schede per slot; Coach in Manrope. Test statico `components/grafica.test.ts`
    (emoji, gradienti, aria-label). 456 test; foto 412/1366 di 13 pagine + anteprima, Runner, cassetto Coach;
    nessuna pagina piu' larga dello schermo. Rilettura agy DA CORREGGERE -> 8 punti corretti.

## Rischi
- Il coach e' un LLM: i filtri dell'app sono il vero blocco, il prompt da solo e' "regola scritta".
- Per le foto e la prova reale serve un account di prova (decisione utente).
- Push su `main` = build APK automatica e pubblicazione Vercel (decisione utente, vedi sotto).

## Decisioni dell'utente
- 07/12: account di prova separato in Supabase (dati finti). Pubblicazione a lavoro verificato: PC + commit/push GitHub (APK automatico, parte anche Vercel).
- 07/12 14:40: OK alla mappa. "Deve essere semplice, molto intuitiva". Lavoro con Astra + agy (Argon o altro Gemini).
- 07/12 14:40: allenamento Rapido = fuori programma: NON fa avanzare il programma, ma i suoi carichi vanno nello storico
  (Progressi). Si apre dal fondo di Oggi; salvato finisce in Schede -> Schede salvate con etichetta "Rapido".
- 07/12 15:05: il programma dell'utente e' il Metodo 6-7-6 (fase F2b), schema completo fornito dall'utente.
- 07/12: coach che valuta come un medico (domande precise, correzione, correttivi), ricerca Google come Jupiter;
  5-6 esercizi, max 7, esclusi riscaldamento (10-15 min) e defaticamento (5-10 min); grafica semplice come Jupiter.

## Controlli (da completare a fine lavoro)
- Chi fa partire i filtri: ogni risposta del coach, ogni Accetta, ogni sostituzione/generazione. Chi controlla:
  test vitest + verifica capo. Se fallisce: messaggio visibile, Accetta bloccato. Spegnimento: nessuno (sono regole
  dell'app). Vale per qualunque modello LLM scelto nell'app perche' il controllo e' nel codice, non nel prompt.
