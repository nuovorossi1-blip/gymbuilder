# STATO DEL PROGETTO — GYMBUILDER

> File di memoria AI-OS. Chi apre questo progetto con `/handoff gymbuilder` legge
> da qui. Va **aggiornato** a ogni sessione, non accodato all'infinito.
> L'identità del progetto e il percorso di AI-OS stanno in `AIOS_PROJECT.json`.

**Ultimo aggiornamento:** 2026-12-28 (orologi: pagine centrate, provate al polso) - Claude (Opus 5.6)


> **Diario delle sessioni:** le voci per data (dal 18/09 al 04/11 e gli "Aggiornamento stato"
> dell'agosto-novembre) sono state spostate il 15/11/2026 in [`DIARIO.md`](./DIARIO.md), senza
> cancellare nulla. Qui restano solo stato, piano e regole. Le voci nuove del diario vanno in cima a
> `DIARIO.md`; qui si aggiornano le sezioni 1-12.

**Ultimi lavori (dettagli in DIARIO.md):**
- 2026-12-28 — Orologi, pagine centrate e scritte mai tagliate: Galaxy 59948905 nel Test interno Play, 255 Music copiato col cavo (impronta identica). Installate su entrambi e confermate dall'utente ("funziona tutto correttamente"). Con lo stesso commit va su GitHub anche il lavoro 27/12 sul 255 (EMOM, AMRAP, bici, corsa, camminata, Oggi). Aperto: test 255 a volte falliti perché la registrazione non parte nel simulatore (causa non trovata) - Claude (Opus 5.6)
- 2026-12-11 — App per orologio Wear OS (`android/wear`, Kotlin): mappa in cima a `PIANO.md`; F0 fatta, F1 quasi (emulatore); F2 telefono-orologio da fare; solo sul PC - Claude (Opus 5.5)
- 2026-12-07 — Piano `PIANO.md` (F1-F5 + F2b Metodo 6-7-6): F1 fatta e verificata, F2 in corso
- 2026-11-04 — Serie chieste dal cliente e download dell'APK
- 2026-11-02 — Grafica standard AI-OS (solo aspetto)
- 2026-10-06 — Vercel in pausa: l'app gira sul PC di casa (server-locale/)

---

## REGOLA PERMANENTE — vale per qualsiasi LLM che lavora su questo progetto

Prima di rispondere all'utente su qualsiasi lavoro fatto (anche piccolo), aggiorna questo file
con tutti e cinque questi punti, non una selezione:

1. **Problemi rilevati** — cosa non andava, e la causa vera (non il sintomo). Se un problema
   segnalato dall'utente non è ancora risolto, resta in "6. Problemi aperti" finché non lo è
   davvero, non finché sembra sistemato.
2. **Cosa è stato fatto** — la modifica reale, non l'intenzione. Scrivilo solo dopo aver
   verificato che funziona (test, build, lettura del codice vero), mai prima.
3. **Cosa c'è ancora da fare** — sia il seguito immediato di questo lavoro, sia le voci più
   vecchie non toccate oggi: non cancellarle solo perché non erano il focus della sessione.
4. **Dove dobbiamo arrivare** — non basta dire cosa è cambiato: rileggi "1. Obiettivo finale"
   e collega il lavoro di oggi a quello, così chi legge non deve indovinare perché è stato fatto.
5. **Cosa aspettarsi** — cosa deve controllare l'utente per verificare che il lavoro sia
   davvero fatto (link da aprire, scenario da provare, dato da guardare), e cosa NON è ancora
   vero (es. "in una PR draft, non ancora in produzione") — mai lasciar credere che qualcosa sia
   live se non lo è.

Questo non sostituisce le regole già scritte più sotto (SALVATAGGIO AUTOMATICO, tabella
"Problemi risolti" da non cancellare mai): le rende esplicite così che nessun LLM le salti per
fretta o per convinzione che "questa volta non serve".

---

## 1. Obiettivo finale

Un'applicazione che genera allenamenti su misura. L'utente non sceglie una scheda
predefinita: dichiara le proprie caratteristiche, gli obiettivi, il tempo che ha
oggi e il tipo di allenamento che vuole fare, e l'app costruisce una sessione
coerente — esercizi, ordine, serie, ripetizioni, recuperi, timer, durata stimata.

Cinque modalità pubbliche: Bodybuilding, Forza, CrossFit Standard, CrossFit
Hybrid e Tabata. Condizionamento resta una categoria/motore tecnico interno e
non è più selezionabile dalla home.

**Vincolo architetturale non negoziabile** (specifica sez. 37): il motore di
generazione è **deterministico e guidato dai dati**, non un LLM. Un LLM potrà in
futuro aggiungere coaching, spiegazioni e varianti, ma l'app deve poter generare
e validare un allenamento anche senza AI.

---

## 2. Dove siamo adesso

**Ristrutturazione master implementata localmente e in verifica infrastrutturale.**
Il flusso è ora Genera → configura → anteprima → Salva/Inizia; il Profilo è
separato dalle preferenze della sessione. I nuovi servizi centrali vivono in
  `src/engine`, la configurazione tipizzata in `WorkoutGenerationConfig`.
La home distingue ora nettamente la sessione attiva dalla creazione: ogni
ingresso `fresh=1` azzera scheda, configurazione, programma e rifiuti precedenti;
la voce inferiore `Ultimo` mostra solo l'ultima sessione completata, mentre
`Salvati` resta l'archivio delle schede salvate.
Il Genera ora supporta più discipline contemporaneamente tramite un Weekly
Program Engine: genera 3-7 giorni, mostra e modifica la settimana, quindi passa
un solo giorno al generatore specifico. Configurazione globale e settimana
restano in `sessionStorage`. Il Weekly Engine usa recovery profile e scoring
esaustivo dei candidati; il replacement integra sei motivazioni e memoria
adattiva locale. Suite aggiornata a 166 test verdi.
L'app ha autenticazione, profilo, un database di 118 esercizi in Supabase (con
istruzioni testuali per ciascuno) e sei motori di generazione:

- **Bodybuilding** (13 split, corretto in profondità in una sessione precedente)
- **Forza** (6 split)
- **CrossFit Standard** (Riscaldamento → Forza/Skill → Metcon AMRAP, niente split)
- **CrossFit Hybrid** (blocco Bodybuilding + Metcon AMRAP/EMOM/For Time/
  Intervals con cardio e isolamenti bodybuilding leggeri)
- **Condizionamento** (nuovo, fase 8: solo Metcon, formato scelto
  dall'utente — AMRAP, EMOM, For Time, Rounds, Circuit, Intervals)
- **Tabata** (nuovo, fase 9: protocollo fisso 20″ lavoro/10″ riposo × 8,
  motore separato perché la prescrizione non è una vera scelta di formato)

Tutti e sei condividono un'infrastruttura comune (`shared.ts`,
`weakPoints.ts`, `calories.ts`) invece di duplicare la logica. In
particolare i quattro motori "da Metcon" (CrossFit Standard, Hybrid,
Condizionamento, Tabata) condividono in `shared.ts` la scelta dei movimenti
(`poolMetcon`, `costruisciCircuito`, `CATEGORIA_PATTERN`, `repsMetcon`):
quello che li distingue è solo come prescrivono tempo/round sul circuito
scelto, non come lo scelgono (vedi sez. 8).

Non restano modalità "in arrivo": `MODES_IN_ARRIVO` in `types/index.ts` è
ora vuoto (sez. 84 della correzione: si mostrava solo finché davvero
mancavano dei motori).

**Sito online:** `gymbuilder-lemon.vercel.app` — **[FACT]**, verificato in
una sessione precedente. Il collegamento automatico GitHub→Vercel **è attivo**
(la nota precedente che lo dava per assente era sbagliata/superata — vedi
problema risolto in sez. 7): ogni push su `main` pubblica da solo in un minuto.
Il commit `e3a824c` è stato pubblicato su `main` e il relativo deployment Vercel
di produzione è `Ready`; il dominio pubblico risponde HTTP 200 e mostra il form
di accesso. Le variabili `VITE_SUPABASE_URL` e `VITE_SUPABASE_ANON_KEY` sono
presenti negli ambienti Preview e Production (valori mantenuti nascosti).

---

## 3. Cosa funziona

- [FACT] Registrazione e accesso con email e password (Supabase Auth)
- [FACT] Alla registrazione un trigger crea automaticamente profilo e impostazioni
  di default: l'utente non trova mai schermate vuote
- [FACT] Pagina Profilo: nome, esperienza, obiettivo, durata abituale, frequenza
  settimanale, attrezzatura, muscoli prioritari, **esercizi preferiti** (nuovo).
  Ogni modifica si salva subito su Supabase con conferma a schermo
- [FACT] Navigazione inferiore a 4 voci (Oggi, Ultimo, Salvati, Profilo)
- [FACT] Minimi inderogabili sugli esercizi allenanti, riscaldamento escluso:
  6 per Bodybuilding/CrossFit/Hybrid, 5 per Forza; Tabata non viene modificato.
  Il vincolo è verificato anche sui workout restituiti da DeepSeek.
- [FACT] Nelle sessioni singole i muscoli scelti/carenze diventano target
  primari rigidi per Bodybuilding, Forza, CrossFit Custom e Hybrid: gli altri
  gruppi possono intervenire come secondari ma non occupano slot principali.
  Validatore e DeepSeek rifiutano risultati fuori target.
- [FACT] Target della giornata e carenze sono dati distinti: una sessione BB
  custom da sei gruppi mantiene uno slot per ciascun gruppo, mentre `weak_points`
  decide quali slot sono prioritari. Nel programma con almeno due sedute BB,
  ogni carenza riceve almeno una seduta principale e un richiamo settimanale
  compatibile, distribuendo il volume senza duplicare due sedute pesanti.
- [FACT] Le tre porzioni del deltoide non vengono più collassate in una sola
  priorità: se anteriore, laterale e posteriore sono tutte carenti ricevono
  ciascuna uno slot. Un Push specializzato da sei esercizi usa petto compound,
  deltoide anteriore compound, laterale, posteriore, bicipiti e tricipiti.
- [FACT] CrossFit espone `WOD personalizzato`, Cindy, Fran, Grace e Helen.
  I benchmark risolvono i movimenti dal catalogo; una variante viene dichiarata
  `adattata`, mentre un benchmark non risolvibile torna a Custom con warning.
- [FACT] L'APK Android include `WorkoutTimerService`: foreground service
  `specialUse`, notifica persistente con cronometro, task `singleTask`, tap che
  riapre la sessione corrente e vibrazione lunga alla scadenza. Il fallback web
  resta basato su service worker/Notification API e non può garantire un overlay
  sopra altre app come un servizio nativo.
- [FACT] RLS attiva su tutte le tabelle (`profiles`, `user_settings`, `exercises`,
  `saved_workouts`, `completed_workouts`): ogni utente legge e scrive solo le
  proprie righe. Verificato con l'advisor di sicurezza Supabase: zero avvisi
  critici (un solo WARN non bloccante, leaked-password-protection disattivata
  nel pannello Auth — non è una regressione di questa sessione)
- [FACT] Interfaccia mobile-first, dark, con focus da tastiera visibile e
  `prefers-reduced-motion` rispettato
- [FACT] Database esercizi: 118 voci attive in Supabase con metadati completi (muscoli
  primari/secondari, attrezzo, movement pattern, ruoli, esperienza minima,
  complessità tecnica, fatica sistemica/locale/di presa, domanda cardio,
  stabilità, carico assiale e unilateralità). Questi ultimi dati restano interni
  al motore e guidano ordine e sostituzioni, senza comparire nella scheda.
- [FACT] Motore Bodybuilding (`src/generators/bodybuilding.ts`), **riscritto in
  questa sessione** — vedi sez. 7 per i motivi. Copre 13 split: Push/Pull/Legs,
  Upper/Lower, Full Body, Bro Split (Petto/Dorso/Spalle/Braccia/Gambe),
  Front/Back. Architettura "struttura-prima": la sessione ha sempre 5-6 slot
  decisi prima di scegliere gli esercizi, non il contrario
- [FACT] Richiami settimanali sui muscoli carenti (`src/generators/weakPoints.ts`):
  legge gli ultimi 7 giorni di `completed_workouts`, stima il volume diretto e
  indiretto per muscolo, e aggiunge un richiamo nella sessione solo se quel
  muscolo è davvero indietro sul target settimanale — non ad ogni sessione
- [FACT] Esercizi preferiti: impostabili in Profilo, letti dal motore, scelti
  con priorità reale (non un vantaggio statistico blando) quando compatibili
  con lo slot in corso
- [FACT] Riscaldamento contestuale: costruito dopo aver scelto gli esercizi
  principali, in base ai movement pattern e ai muscoli che la sessione userà
  davvero, non da una tabella fissa per split
- [FACT] Anteprima, salvataggio, avvio, runner con timer di recupero, storico
- [FACT] Motore Forza (`src/generators/strength.ts`, nuovo): 6 split
  (Push/Pull/Legs, Upper/Lower, Full Body — niente Bro Split o Front/Back,
  convenzioni da ipertrofia). Struttura sempre 3 alzate pesanti + fino a 2
  accessori secondo il tempo, ripetizioni 3-8, recupero mai sotto i 90
  secondi. Riusa richiami settimanali ed esercizi preferiti dello stesso
  modulo di Bodybuilding, con un solo richiamo per sessione invece di due
- [FACT] Campo **Intensità** (Bassa/Media/Alta), scelto per sessione o di
  default in Profilo: sposta ripetizioni e recupero dentro l'intervallo
  dell'obiettivo, non lo cambia. Un principiante non arriva alle ripetizioni
  più basse nemmeno chiedendo "Alta" (sez. 16 del master prompt)
- [FACT] **Istruzioni testuali** per tutti i 118 esercizi (colonna
  `instructions` in Supabase), mostrate in anteprima e nel runner
- [FACT] **Stima calorie attive** (`src/generators/calories.ts`), formula MET
  standard, sempre etichettata come stima. Con peso utente non impostato usa
  una media adulta dichiarata (75 kg), mai spacciata per un dato preciso
  (sez. 60, regola 15 del master prompt)
- [FACT] Placeholder frequenza cardiaca ("FC non disponibile") nel runner:
  nessuna connessione hardware finta, come richiesto dalla sez. 84 — l'unico
  altro generatore reale della specifica (Base44) fa la stessa cosa
- [FACT] Motore **CrossFit Standard** (`src/generators/crossfit.ts`, nuovo,
  fase 6): struttura fissa Riscaldamento → Forza/Skill (1-2 alzate, riusa il
  tag `roles: 'strength'` del catalogo, scende a un compound non-conditioning
  equivalente se manca il bilanciere) → Metcon AMRAP (3-4 movimenti
  bodyweight/kettlebell/manubri/cardio, uno per categoria: monostrutturale,
  gambe, spinta/tirata, core). `GeneratedWorkout.split` è `null` per questa
  modalità: non ha uno split per gruppo muscolare
- [FACT] 8 nuovi esercizi in Supabase per il Metcon (87 totali): burpee,
  mountain climber, swing/thruster con kettlebell, thruster con manubri,
  step-up su rialzo, vogatore, sit-up — tutti taggati `conditioning` o
  `cardio`, mai sovrapposti al catalogo `strength`/`hypertrophy` esistente
- [FACT] Runner esteso per il Metcon: dopo la parte Forza/Skill, uno stopwatch
  a conto alla rovescia (il tempo dell'AMRAP) con un contatore di giri
  completati, invece del ciclo serie+recupero usato da Bodybuilding/Forza
- [FACT] Motore **CrossFit Hybrid** (`src/generators/hybrid.ts`): tre blocchi
  distinti, warm-up → Bodybuilding → Metcon. Il Metcon alterna cardio e
  isolamenti bodybuilding a carico controllato e supporta AMRAP, EMOM,
  For Time e Intervals. Nei programmi misti le sessioni A/B usano AMRAP/EMOM.
- [FACT] Motore **Condizionamento** (`src/generators/conditioning.ts`, nuovo,
  fase 8): solo Riscaldamento + Metcon, formato scelto dall'utente fra
  AMRAP, EMOM, For Time, Rounds, Circuit, Intervals — la vera "scelta di
  formato" della specifica, che CrossFit Standard non offre di proposito.
  Riusa lo stesso pool di movimenti di CrossFit Standard; cambia solo come
  li prescrive (tempo/round/intervalli) in base al formato
- [FACT] Motore **Tabata** (`src/generators/tabata.ts`, nuovo, fase 9):
  protocollo fisso 20″ lavoro/10″ riposo × 8 round, 1-4 movimenti in
  sequenza (mai round-robin fra movimenti come EMOM/Intervals: tutti gli 8
  round di un movimento, poi il successivo). Reps sempre `"max"`, non un
  numero fisso: è così che funziona davvero il protocollo
- [FACT] `shared.ts` guadagna le utilità comuni ai quattro motori "da
  Metcon" (`poolMetcon`, `costruisciCircuito`, `CATEGORIA_PATTERN`,
  `repsMetcon`, `scegliCandidato`): CrossFit Standard è stato rifattorizzato
  per usarle invece di duplicarle, prima di scrivere Hybrid/Condizionamento/
  Tabata sopra la stessa base
- [FACT] `GeneratedWorkout.split` è `Split | null`; `WorkoutBlock` guadagna
  `rounds` e `interval_sec` oltre a `format`/`time_cap_min` già esistenti,
  per rappresentare EMOM/Rounds/Circuit/Intervals/Tabata oltre ad AMRAP
- [FACT] Runner esteso con due nuove famiglie di UI per il Metcon, oltre
  all'AMRAP già esistente: uno stopwatch "a giri" che conta in avanti (For
  Time/Rounds/Circuit, con contatore giri) e un timer "a intervalli" che
  alterna lavoro/riposo da solo, round dopo round (EMOM/Intervals/Tabata,
  con l'indicizzazione del movimento round-robin per EMOM/Intervals ma
  sequenziale-per-movimento per Tabata, sez. 8)
- [FACT] 94 test automatici (`npm test`): 23 su Bodybuilding, 13 su Forza, 16
  su CrossFit Standard, 12 su CrossFit Hybrid, 19 su Condizionamento, 11 su
  Tabata, eseguiti contro il catalogo reale di 87 esercizi (fixture copiata
  da Supabase, non dati inventati)
- [FACT] Phase 2 riallineata al master prompt: `Exercise` distingue ora categoria,
  tipi dell'esercizio e ruoli nel workout; include nome inglese, sicurezza Metcon,
  rilevanza per il warm-up, descrizione e sostituzioni. I record legacy vengono
  completati da `src/data/exercises/normalize.ts`, così il frontend resta
  compatibile prima dell'applicazione della migrazione remota.
- [FACT] Migrazione versionata
  `supabase/migrations/20260806101337_exercise_catalog_v2.sql`: aggiunge e popola
  i metadati, impone vincoli, abilita RLS, concede solo la lettura necessaria agli
  utenti autenticati e aggiunge l'indice parziale del catalogo attivo.
- [FACT] 97 test automatici totali; build TypeScript/Vite verde.
- [FACT] Phase 3 verificata contro il master prompt: tutte le strutture
  Bodybuilding, compreso il Pull critico, sono già coperte dai test e non hanno
  richiesto una riscrittura.
- [FACT] Phase 4: il Weak Point Engine registra ora anche l'ultimo allenamento
  diretto o indiretto per muscolo e impedisce richiami aggiuntivi nelle 48 ore
  successive. Il volume considera tutti i blocchi non-warm-up, incluso il
  Metcon, e non soltanto il primo blocco `main`.
- [FACT] 100 test automatici totali; build TypeScript/Vite verde.
- [FACT] Phase 5: Equipment Engine granulare con 15 voci (pesi, macchine,
  cavi, cardio e accessori specifici). Tutti i generatori usano lo stesso
  controllo centralizzato; Profilo e impostazioni di oggi consentono di
  modificare l'inventario. I record legacy ricevono requisiti specifici per
  Row Erg, tapis roulant, cyclette, corda, sbarra, parallele, box ed elastici.
- [FACT] Migrazione `advanced_equipment` pronta: aggiunge
  `exercises.required_equipment` e `user_settings.available_equipment`.
- [FACT] 103 test automatici totali; build TypeScript/Vite verde.
- [FACT] Phase 6 riallineata: CrossFit Standard supporta AMRAP, For Time,
  EMOM, Rounds For Time, Chipper, Ladder e Intervals. La scelta è disponibile
  nella schermata Crea; Strength/Skill resta un blocco distinto dal Metcon e
  Rigenera conserva il formato. Chipper/Ladder riusano il runner a giri,
  EMOM/Intervals il runner a intervalli.
- [FACT] 111 test automatici totali; build TypeScript/Vite verde.
- [FACT] Phase 7 riallineata: CrossFit Hybrid ha ora tre blocchi distinti
  (warm-up, Strength/Bodybuilding, Hybrid AMRAP). Nel Metcon movimenti cardio
  e isolamenti si alternano; gli isolamenti sono ammessi solo con complessità
  tecnica 1, fatica sistemica 1 e presa al massimo 2.
- [FACT] 112 test automatici totali; build TypeScript/Vite verde.

## 4. Cosa è in lavorazione

Riallineamento sequenziale al master prompt richiesto dall'utente. Le Phase 2-7
sono completate; la Phase 8 è stata verificata contro i requisiti conservati in
questo repository senza richiedere modifiche. Il master prompt originale di 100
sezioni non è presente nel workspace, quindi un confronto testuale ulteriore
richiede che venga nuovamente fornito. Le migrazioni Phase 2/5, dati fisici,
configurazione dei workout salvati e contratto/RLS del profilo sono applicate
al database remoto. Tutte le 14 versioni risultano allineate fra locale e remoto.

## 5. Cosa manca

Validatore come modulo separato per le modalità Metcon (per Bodybuilding e
Forza la validazione è già integrata nella generazione, vedi sez. 8; i
quattro motori Metcon seguono lo stesso schema — struttura garantita a
priori, non scoperta dopo). Frequenza cardiaca reale (Bluetooth/HealthKit/
Health Connect): solo il placeholder onesto esiste, non l'architettura
`HealthDataProvider` della sez. 56. Integrazioni wearable, notifiche (tutto
rimandato a V1.2/V2 nella roadmap originale). Modifica di un workout salvato
esercizio per esercizio (sez. 45 della specifica): oggi si può solo
rigenerare o eliminare, non editare i singoli esercizi. Packaging mobile con
Capacitor (fase 14): implementato ma non ancora completato end-to-end; il nuovo
workflow APK richiede la correzione documentata nella sez. 10.

---

## 6. Problemi aperti

| # | Problema | Da quando | Cosa si è già provato |
|---|---|---|---|
| 4 | Verifica end-to-end autenticata incompleta: pagina pubblica e configurazione sono verificate, ma login→generazione→salvataggio richiede un account di test | 06/08 | Deployment, HTTP 200, rendering browser e presenza delle variabili verificati; non è stato creato un utente persistente fittizio |

## 7. Problemi risolti

> Non cancellare mai questa sezione: impedisce di rifare lo stesso errore.

| Problema | Causa vera | Soluzione |
|---|---|---|
| Spalle e braccia carenti venivano forzate anche in sedute biomeccanicamente estranee come Legs | Il generatore riceveva l'intero elenco globale delle carenze per ogni giorno e cercava di soddisfarlo localmente, senza sapere quale sistema settimanale fosse stato scelto | Il Weekly Engine assegna a ogni sessione solo le priorità compatibili con PPL, Upper/Lower, Front/Back o Bro Split. I richiami fuori split scendono a due serie e la seduta non supera sei esercizi |
| Legs poteva iniziare con Affondo bulgaro e il gluteo finiva dopo gli isolamenti | Il selettore ordinava i compound quasi solo per fatica sistemica e poi pescava fra i primi tre, senza distinguere pattern bilaterali stabili da affondi unilaterali; gli extra erano accodati senza un ordine esecutivo | Separata la scelta della variante dall'ordine esecutivo: squat/pressa prima degli affondi, catena posteriore seconda, glutei terzi, poi isolamenti e polpacci. Push riceve un ordinamento analogo fatigue-aware |
| I bip finali erano poco percepibili e mancava la vibrazione | Il warning Web Audio durava 70 ms con gain basso e oscillatore sinusoidale; non esisteva uso della Vibration API | Beep 3–2–1 più netto con oscillatore square e gain maggiore, vibrazione configurabile per warning/transizioni/fine dove il browser la supporta |
| Il salvataggio del Profilo restituiva HTTP 400 su `profiles?on_conflict=user_id` | La tabella conservava `id` come PK obbligatoria, mentre il client inviava soltanto `user_id`; inoltre il trigger di registrazione valorizzava soltanto la chiave legacy | Il client invia entrambe le chiavi, il trigger crea `id=user_id`, i record esistenti sono riallineati e `user_id` è NOT NULL. Rimosse le policy legacy duplicate basate su `id` |
| Le cinque migrazioni locali avanzate non erano applicabili al Supabase remoto | Un `SUPABASE_ACCESS_TOKEN` obsoleto del Codespace prevaleva sulle credenziali CLI; inoltre nove migrazioni già applicate al remoto mancavano dalla cartella locale | Escluso il token obsoleto, autenticata la CLI via browser, importate in sicurezza le nove migrazioni storiche e applicate le cinque pendenti. Verificati storico 14/14, colonne, 87 esercizi completi, policy profilo e advisor sicurezza |
| L'advisor Supabase segnalava `handle_new_user` come funzione `SECURITY DEFINER` richiamabile via API da chiunque | Le funzioni nello schema `public` sono esposte come endpoint RPC anche quando servono solo a un trigger | `revoke execute` su `anon`, `authenticated` e `public` per entrambe le funzioni di trigger. Migrazione `blinda_funzione_trigger` |
| Bodybuilding Push generava a volte solo 3-4 esercizi nonostante il minimo dichiarato di 5, e il messaggio all'utente era scoperto solo *dopo* la generazione | Il motore selezionava gli esercizi slot per slot e, se uno slot non trovava candidati, lo saltava semplicemente (`continue`); un ciclo di "riempimento" separato provava a rimediare ma si fermava appena finiva il budget di tempo. La struttura della sessione non era mai garantita a priori | Riscritto il motore con architettura "struttura-prima" (sez. 8 sotto): 5 slot base sempre presenti, 6°-7° decisi da richiami/extra, e un adattamento al tempo che riduce prima recuperi poi serie *prima* di togliere uno slot — mai sotto 5 se non per assenza reale di attrezzatura compatibile |
| I muscoli carenti venivano ridistribuiti nella sessione ma potevano far collassare un altro muscolo target: con carenze `biceps`+`rear_delts` su uno split Pull, il dorso scendeva da 3 slot a 1 | `ridistribuisci()` toglieva uno slot al muscolo più rappresentato per OGNI muscolo prioritario, anche quando quel muscolo prioritario aveva già un suo slot naturale: due priorità in sequenza "spolpavano" lo stesso donatore (`back`) due volte | La funzione ora salta i muscoli prioritari già rappresentati nello split: la redistribuzione serve solo a colmare un vuoto, non a gonfiare un muscolo già coperto. Trovato e verificato con un test sullo scenario critico della correzione (sez. 28 del prompt di correzione) |
| Gli esercizi preferiti aumentavano la probabilità di essere scelti solo da ~1/3 a ~1/3 (nessun effetto reale) | Il preferito veniva messo in cima all'ordinamento ma poi la scelta finale pescava comunque a caso fra i primi 3 candidati, preferito incluso: l'ordinamento non cambiava le probabilità | Quando esiste almeno un candidato preferito compatibile con lo slot, il pool di scelta si restringe ai soli preferiti (con varietà se l'utente ne ha più di uno per lo stesso muscolo), invece di un pool misto pescato a caso |
| Con carenze dichiarate su muscoli non pertinenti (es. bicipiti/tricipiti/deltoidi anteriori su uno split Gambe), quei muscoli comparivano comunque come "richiamo" nella sessione Gambe | Il calcolo dei richiami settimanali (`decidiRichiami`) operava su tutti i `priority_muscles` dell'utente senza filtrarli per split: bastava un volume settimanale basso (es. 0 per un utente nuovo) perché finissero in sessione, contro la regola esplicita "non aggiungere mai braccia o spalle nelle gambe" | Aggiunta una mappa `RICHIAMO_POOL` per split: le gambe possono richiamare solo quadricipiti/femorali/glutei/polpacci/core; Push e Pull hanno l'eccezione anatomica classica (Push può richiamare bicipiti, Pull può richiamare tricipiti), tutti gli altri split restano dentro il proprio pool naturale |
| Il tetto ai "compound pesanti" (max 2 a sessione, sez. 24/77 della correzione) non scattava mai nei test | La soglia era tarata su una scala di fatica 1-10 ("systemic_fatigue >= 7"), ma il catalogo reale usa una scala 1-3. Nessun esercizio raggiungeva mai la soglia | Soglia corretta a 3 (il valore massimo reale nel catalogo). Lezione: quando si tara una soglia su un campo numerico, controllare il range effettivo dei dati prima di scegliere il numero, non assumerlo dalla specifica in astratto |
| `AIOS_PROJECT.json`/`AIOS_STATE.md` dicevano che il collegamento automatico GitHub→Vercel non era attivo | La nota risale alla Fase 1 e non è mai stata riverificata nelle sessioni successive: è rimasta come vera per inerzia. In realtà il progetto Vercel *era* collegato a GitHub (dominio `gymbuilder-git-main-...` generato automaticamente, deployment innescato da solo dopo un push su `main`) | Verificato guardando l'elenco dei deployment su Vercel dopo un push reale: il nuovo commit compare come "Latest"/"Current" entro un minuto. Nota corretta in questo file. Lezione: una nota "problema aperto" scritta in una sessione va riverificata prima di darla per scontata nelle successive, non solo copiata avanti |
| Con intensità "Alta" e poco tempo a disposizione, il recupero finiva identico a quello di intensità "Bassa" nello stesso scenario — il campo Intensità sembrava non avere alcun effetto | Non è un bug: quando il tempo è troppo poco per il recupero lungo richiesto da "Alta", l'adattamento al tempo lo comprime verso il minimo, esattamente come farebbe con qualunque altra intensità nello stesso vincolo. È l'effetto atteso di "adatta il tempo, non tagliare esercizi", solo che in quel caso specifico appiattisce la differenza fra intensità | Non è stato cambiato il motore: cambiato il test, che ora verifica l'effetto dell'intensità con un budget di tempo sufficiente a non farla comprimere. Da tenere a mente: l'intensità è un'indicazione, non una garanzia, quando il tempo è troppo poco |
| Il dip di Push tornava a essere scelto a caso fra `dip_parallele` (corretto: allena anche petto/deltoide anteriore) e `dip_panca` (che non lo fa), nonostante il fix del 19/08 mattina | Il fix del 19/08 aveva ammesso `horizontal_push` a livello di intero muscolo tricipiti, non del singolo slot: entrambi gli esercizi passavano il filtro e la scelta finale restava un sorteggio fra i primi candidati | Aggiunto `preferredPatterns: ['horizontal_push']` sullo slot 4 di `BASE_SLOTS.push`: nel catalogo solo `dip_parallele` ha quel pattern esatto, quindi lo slot ora sceglie sempre e solo lui. Aggiunto anche `maxSets: 3` sullo stesso slot (prima 4) |
| Salvando una giornata dentro un programma settimanale multi-giorno, non c'era modo di tornare alla settimana in corso | Il modal "Allenamento Salvato!" aveva solo due uscite (Libreria, Home), nessuna verso `weeklyProgram` | Aggiunto un pulsante "Torna alla Settimana" (in cima alla pagina e nel modal), visibile solo quando `weeklyProgram.config.program_kind === 'program'` e `week.length > 1` |
| Il tasto/gesto Indietro nativo di Android, tornando da un giorno generato (es. Push) verso la settimana per vederne un altro (es. Pull), cancellava l'intero programma settimanale e riportava alla Home | `Create.tsx` leggeva `fresh=1` dall'URL ad ogni render per decidere se azzerare tutto: quel parametro restava scritto nella voce di cronologia di `/crea` anche dopo il primo uso, perché nessun codice lo rimuoveva. Il tasto Indietro nativo (diverso da un pulsante interno: riapre la stessa voce di cronologia) tornava su quell'URL con `fresh=1` ancora presente, e la pagina si ricomportava come un ingresso fresco dalla Home | `freshEntry`/`skipKindStep` ora catturati una sola volta al mount (non riletti da `searchParams` ad ogni render); l'URL viene ripulito da `fresh=1` (via `setSearchParams` con `replace`) subito dopo il primo uso, così una voce di cronologia raggiunta di nuovo con Indietro non lo trova più |
| In Condizionamento, i movimenti monostrutturali (es. "1 min" al vogatore) diventavano "5" ripetizioni nei formati EMOM/For Time dopo la riduzione/aumento delle reps | `reduxReps()` usava `parseInt("1 min")`, che in JavaScript non restituisce `NaN` ma `1` (legge le cifre iniziali e ignora il resto): la stringa veniva trattata come un numero valido e riscalata a un valore senza senso | Aggiunta una guardia esplicita `/^\d+$/.test(reps)` prima di qualunque trasformazione numerica: le reps a tempo restano intatte. Trovato eseguendo davvero il motore su tutti e 6 i formati prima di scrivere i test (non solo `tsc`/build), esattamente la lezione già in sez. 9 |
| In Condizionamento, la `duration_min` finale dei formati "Rounds"/"Circuit"/"Intervals" era platealmente troppo corta (es. 5 minuti per 4 movimenti × 5 giri) | Il calcolo trattava ogni round come se durasse sempre 60 secondi (`rounds × 1 min`), formula presa in prestito da EMOM dove è vera per costruzione (`interval_sec` sempre 60) ma falsa per formati senza un `interval_sec` esplicito, dove un giro dura quanto il circuito reale richiede | `costruisciBlocco()` ora calcola e restituisce i minuti reali per formato (stima ~45s di lavoro a movimento + il recupero effettivo fra un esercizio e l'altro), invece di dedurli a ritroso da `rounds`/`interval_sec` al chiamante. Stessa lezione di sopra: il bug non sarebbe mai emerso da `tsc`/build, solo eseguendo il motore e leggendo i numeri prodotti |
| L'app poteva ancora chiudersi durante l'allenamento (schermo spento, dopo un cambio di fase come lavoro→riposo) nonostante il fix precedente del 17/08 (`a125bd8`, try/catch su `onStartCommand`) | Quel fix intercetta solo le `RuntimeException` sincrone dentro `onStartCommand()`. Il ramo `deadline <= now` chiamava `stopTimer()` senza mai chiamare `startForeground()` — ma il servizio è avviato con `startForegroundService()`, che impone `startForeground()` entro pochi secondi *da ogni esito*. Se non arriva, Android lancia `ForegroundServiceDidNotStartInTimeException` *dopo* che `onStartCommand()` è già tornato: un crash a livello di sistema che nessun try/catch Java/JS può intercettare. Un deadline già scaduto arriva quando il tick React che lo calcola gira in ritardo (throttling in background/schermo spento) | Aggiunta `promoteToForegroundThenStop()`: il ramo del deadline scaduto ora chiama comunque `startForeground()` (con una notifica "a zero secondi") prima di fermare il servizio, rispettando il contratto Android in ogni ramo. Non riproducibile in questo Codespace (niente Android SDK): individuato per lettura del contratto `startForegroundService`, non da un log di crash reale — da confermare su un telefono vero |

---

## 8. Decisioni prese

- **Il motore di generazione sarà deterministico, non un LLM** — motivo: è un
  requisito esplicito della specifica (sez. 37); un generatore che dipende da un
  modello non è verificabile né riproducibile — 05/08
- **Due file di memoria invece dei 17 documenti chiesti dalla specifica
  (sez. 63-74)** — motivo: coprono la stessa esigenza; diciassette file separati
  si contraddicono dopo poche sessioni e nessuno li aggiorna tutti. Le sezioni
  63-74 della specifica sono da considerarsi sostituite dal protocollo AI-OS — 05/08
- **La fase 1 unisce i punti 1, 2, 3 e 5 della sez. 96** (fondamenta, Supabase,
  schema, impostazioni utente) — motivo: prese singolarmente non sono verificabili
  aprendo un link; insieme producono qualcosa che l'utente può davvero usare — 05/08
- **Etichette dell'interfaccia in italiano, raccolte in `src/types/index.ts`** —
  motivo: l'utente è italiano, e tenerle fuori dai componenti rispetta la sez. 87
  (nessuna logica di dominio dentro la UI) — 05/08
- **Le schermate non ancora costruite dichiarano quale fase le porterà**, invece
  di mostrare pulsanti inerti — motivo: regola del protocollo AI-OS — 05/08
- **Il motore Bodybuilding decide la struttura della sessione (5-7 slot) PRIMA
  di scegliere gli esercizi**, non il contrario — motivo: era la causa vera dei
  workout troppo corti; il validatore deve essere una rete di sicurezza finale
  che corregge, non il punto in cui si scopre il problema (richiesta esplicita
  del prompt di correzione, sez. 2) — 05/08
- **I richiami sui muscoli carenti si basano sul volume settimanale stimato
  dagli allenamenti COMPLETATI negli ultimi 7 giorni**, non su una regola fissa
  "aggiungi sempre un esercizio per ogni carenza" — motivo: la specifica lo
  richiede esplicitamente (sez. 6-10 della correzione); è una periodizzazione
  volutamente semplificata (contatore mobile, non vera programmazione
  multi-settimana) e va trattata come tale in futuro — 05/08
- **Volume indiretto = metà del volume diretto** (`weakPoints.ts`) — motivo:
  euristica dichiarata, non letteratura scientifica; è un compromesso
  ragionevole per non ignorare del tutto lo stimolo secondario di un esercizio
  compound, va rivista se in futuro si aggiunge dato reale sull'efficacia — 05/08
- **13 split invece di 6**: aggiunti Bro Split (Petto/Dorso/Spalle/Braccia/
  Gambe) e Front/Back, richiesti esplicitamente dalla correzione (sez. 12-14).
  "Front"/"Back" sono etichettati in italiano come "Anteriore"/"Posteriore" per
  coerenza con il resto dell'interfaccia (sez. 8 del master prompt: tutta
  l'app in italiano) — 05/08
- **Non creati i 20 file di documentazione richiesti dal prompt di correzione
  (README/PROJECT_OVERVIEW/AI_CONTEXT/ARCHITECTURE/WORKOUT_ENGINE/...)** —
  motivo: è la stessa richiesta della specifica originale sez. 63-74, già
  sostituita dal protocollo AI-OS il 05/08 (vedi decisione sopra). Questo
  aggiornamento di `AIOS_STATE.md` copre gli stessi contenuti (regole del
  motore, decisioni, problemi trovati/risolti, prossimi passi) in un posto
  solo — 05/08
- **Test automatici (vitest) aggiunti solo per i motori di generazione**, non
  per l'intera app — motivo: sono l'unica parte con logica di dominio complessa
  abbastanza da rompersi silenziosamente (i bug trovati in questa e nella
  sessione precedente erano tutti invisibili leggendo il codice, emersi solo
  eseguendo i test contro il catalogo reale); UI e pagine restano verificate
  a mano com'era finora — 05/08
- **Forza è un motore proprio (`strength.ts`), non Bodybuilding con l'obiettivo
  "forza" e meno serie** — motivo: struttura diversa (3 alzate pesanti fisse
  contro 5 slot variabili), niente Bro Split/Front-Back, recupero minimo più
  alto (90s contro 45s), un solo richiamo settimanale invece di due. Condivide
  però `shared.ts`/`weakPoints.ts`/`calories.ts` con Bodybuilding: la parte
  davvero identica (timer, riscaldamento contestuale, dedup, richiami) non va
  duplicata, solo le regole di programmazione restano separate per motore — 05/08
- **Le modalità non ancora costruite (CrossFit Standard/Hybrid, Tabata,
  Condizionamento) compaiono nella UI come riquadri disattivati con
  "in arrivo"**, non nascoste e non cliccabili come se funzionassero —
  motivo: regola esplicita sez. 84, "non fingere che una funzionalità esista" — 05/08
- **L'intensità (Bassa/Media/Alta) sposta l'intervallo di ripetizioni/recupero
  dentro l'obiettivo già scelto, non lo sostituisce** — motivo: nella UI di
  riferimento (Base44) è un campo distinto da Obiettivo; trattarlo come un
  moltiplicatore del recupero (0.75×/1×/1.25× in Bodybuilding, un intervallo
  di reps dedicato in Forza) lo rende utile senza reinventare la prescrizione — 05/08
- **Le istruzioni per esercizio sono una riga sola, non un paragrafo** —
  motivo: coerenza con l'esempio di riferimento (Base44) e con l'uso reale:
  vanno lette in pochi secondi durante l'allenamento, non studiate prima — 05/08
- **La stima calorie usa un peso di default (75 kg) se l'utente non lo imposta**,
  invece di nascondere del tutto la stima — motivo: mostrare comunque un numero
  onestamente etichettato come stima è più utile di non mostrare nulla, purché
  non si dica mai che è un valore preciso (sez. 82, regola 15 del master prompt).
  Il peso in Profilo resta facoltativo — 05/08
- **CrossFit Standard usa solo il formato AMRAP per il Metcon**, non tutti
  quelli citati dalla specifica (EMOM/For Time/Rounds/Circuit/Intervals) —
  motivo: quei formati sono la differenza esplicita del futuro motore
  Condizionamento (fase 8); anticiparli qui avrebbe reso le due modalità
  indistinguibili quando arriverà. AMRAP è il più classico di una classe
  standard e il più semplice da eseguire con un solo timer — 06/08
- **Il Forza/Skill di CrossFit Standard non usa la programmazione settimanale
  sui muscoli carenti** (`weakPoints.ts`) come Bodybuilding/Forza — motivo:
  con solo 1-2 alzate per sessione non è un contesto in cui il volume
  settimanale ha senso; `priority_muscles` resta usato ma solo come
  spareggio nella scelta del pattern (squat/hinge vs push/pull), non come
  richiamo aggiuntivo — 06/08
- **La sessione CrossFit Standard ha un tetto reale (~47 minuti: 9 di
  riscaldamento, fino a 18 di Forza/Skill, fino a 20 di Metcon) anche
  scegliendo 90 minuti**, con un avviso esplicito quando succede — motivo:
  una classe CrossFit non si allunga solo perché l'utente ha più tempo
  libero, è la durata tipica del formato (sez. 82, mai un dato taciuto
  silenziosamente) — 06/08
- **Il Metcon pesca solo movimenti bodyweight/kettlebell/manubri/cardio
  (mai bilanciere, macchine o cavi)**, presi dal catalogo con tag
  `conditioning`/`cardio` — motivo: tiene la parte Metcon nettamente
  separata dalla parte Forza/Skill (nessuna sovrapposizione di esercizi fra
  i due blocchi) e replica la reale distinzione CrossFit fra alzate pesanti
  e movimenti funzionali ad alta ripetizione. Aggiunti 8 esercizi al
  catalogo per coprire la categoria (burpee, mountain climber, kettlebell
  swing/thruster, dumbbell thruster, box step-up, vogatore, sit-up), perché
  il catalogo esistente (pensato per Bodybuilding/Forza) non ne aveva
  a sufficienza — 06/08
- **Il Forza/Skill scende a un compound non-conditioning equivalente se
  l'attrezzatura non consente bilanciere** (es. goblet squat, piegamenti),
  invece di lasciare il blocco vuoto — motivo: stessa regola sez. 84, non un
  buco silenzioso quando l'utente ha solo manubri o corpo libero — 06/08
- **[SUPERATO] CrossFit Hybrid era un unico blocco `kind: 'main'` con esercizi alternati
  compound/metcon, non un blocco Metcon separato** — motivo: la sequenza
  ordinata sets/reps/rest che Bodybuilding/Forza già usano rappresenta
  perfettamente "un'alzata, poi una scarica cardio" senza inventare niente
  di nuovo nel modello dati; il Runner esistente la esegue già così com'è,
  zero modifiche — decisione del 06/08, superata dal riallineamento successivo
- **Hybrid non usa la programmazione settimanale sui muscoli carenti**
  (`weakPoints.ts`), a differenza di Bodybuilding/Forza — motivo: la
  rotazione tocca già tutto il corpo ad ogni sessione per costruzione, a
  differenza di uno split che lascia scoperti dei muscoli in certi giorni;
  `priority_muscles` resta usato solo per ordinare le coppie — 06/08
- **Condizionamento è l'unico motore dove il formato del Metcon è una vera
  scelta dell'utente** (AMRAP/EMOM/For Time/Rounds/Circuit/Intervals) —
  motivo: è la sua differenza esplicita dalla specifica rispetto a CrossFit
  Standard (AMRAP fisso) e Tabata (protocollo fisso), altrimenti le tre
  modalità si sovrapporrebbero senza motivo — 06/08
- **Tabata ha un motore proprio invece di essere "solo un altro formato" di
  Condizionamento** — motivo: la prescrizione è rigida (20″/10″×8, sempre),
  non è mai stata una vera scelta come gli altri sei formati; trattarla come
  settima opzione in `FORMATI_CONDIZIONAMENTO` avrebbe reso disponibile una
  scelta che in realtà non esiste — 06/08
- **In Tabata i movimenti multipli sono sequenziali (tutti gli 8 round del
  primo, poi il secondo), mai round-robin come EMOM/Intervals** — motivo: è
  così che funziona davvero il protocollo classico; interlacciare i
  movimenti round per round avrebbe dato a ciascuno solo una frazione degli
  8 round richiesti, tradendo il nome "Tabata". Il Runner distingue i due
  comportamenti con un solo branch esplicito su `format === 'tabata'`,
  condividendo il resto della UI a intervalli con EMOM/Intervals — 06/08
- **La scelta dei movimenti da Metcon (`poolMetcon`/`costruisciCircuito` in
  `shared.ts`) è condivisa da tutti e quattro i motori Metcon**, CrossFit
  Standard rifattorizzato per usarla prima di scrivere gli altri tre sopra
  la stessa base — motivo: la logica "bodyweight/kettlebell/manubri/cardio,
  una categoria alla volta, completa da quel che resta se una categoria è
  vuota" è identica in tutti e quattro; solo la prescrizione (tempo, round,
  reps) cambia motore per motore — 06/08
- **Ogni motore Metcon ha un tetto di durata realistico, non proporzionale
  al tempo scelto dall'utente**, con un avviso esplicito quando la sessione
  resta più corta del richiesto — motivo: stessa filosofia già applicata a
  CrossFit Standard (sez. precedente), estesa a Hybrid/Condizionamento/
  Tabata: un formato Metcon non diventa più lungo solo perché c'è più tempo
  libero, è la natura del formato, non un limite tecnico — 06/08

---

## 9. Trappole di questo progetto

- La chiave `VITE_SUPABASE_ANON_KEY` **non è un segreto**: è progettata per stare
  nel codice del browser e finisce comunque nel bundle. Ciò che protegge i dati
  sono le regole RLS, non la segretezza della chiave. Non allarmarsi vedendola nel
  bundle; allarmarsi invece se una tabella nuova nasce senza RLS
- **Ogni tabella nuova va creata con RLS attiva e le sue policy nella stessa
  migrazione.** Una tabella senza RLS in Supabase è leggibile da chiunque abbia la
  chiave pubblica, cioè da chiunque apra il sito
- **Ogni funzione nuova nello schema `public` è esposta come endpoint RPC.** Se
  serve solo a un trigger, va revocato l'`execute` (vedi problemi risolti)
- **Compilare non basta.** `tsc` e `vite build` non intercettano un errore che
  esplode solo a runtime. Dopo ogni modifica importante, aprire davvero il link
  pubblicato e provare il flusso, non fermarsi al "build riuscita"
- **Compilare non basta nemmeno per la logica del motore.** I tre bug corretti
  in questa sessione (sez. 7) type-checkavano tutti perfettamente: erano errori
  di logica, non di tipi. `npm test` esegue `src/generators/__tests__/` contro
  il catalogo reale — va lanciato dopo ogni modifica al motore, non solo la build
- **Le scale numeriche del catalogo esercizi (`technical_complexity`,
  `systemic_fatigue`, `local_fatigue`, `grip_fatigue`, `cardio_demand`) vanno
  da 1 a 3, non 1 a 10.** È facile assumere una scala più larga leggendo la
  specifica astratta (che parla di "fatica" senza numeri) invece di controllare
  i dati reali — è già successo una volta (soglia compound pesanti tarata a 7,
  mai raggiungibile). Controllare sempre `min`/`max` reali prima di tarare una soglia
- **`parseInt()` su una stringa tipo `"1 min"` non restituisce `NaN`, restituisce
  `1`.** Qualunque funzione che trasforma numericamente il campo `reps` (una
  stringa libera, non sempre un numero: può essere `"12-15"`, `"1 min"`,
  `"30-60 sec"`) deve controllare esplicitamente il formato prima di fare
  aritmetica, non fidarsi di un controllo `Number.isNaN` a valle — non lo
  intercetta. Bug reale trovato in Condizionamento (sez. 7), non ipotetico
- **Un motore che genera struttura corretta può comunque avere una `duration_min`
  completamente sbagliata** se il calcolo della durata è una formula generica
  scritta prima di sapere davvero quanto dura un formato, invece di essere
  derivata dai numeri che il motore ha appena costruito. Eseguire sempre il
  motore e leggere i numeri prodotti (non solo `tsc`/build/test strutturali)
  prima di considerarlo finito — stessa lezione della voce sopra, due bug
  diversi nello stesso motore nella stessa sessione
- **`package-lock.json` non è committato di proposito.** `npm install` lo
  rigenera in un attimo da `package.json`, e un lockfile di ~90KB nel diff
  costerebbe caro da spingere su GitHub tramite gli strumenti MCP disponibili
  in questo ambiente (niente `git push` diretto autenticato qui, solo API).
  Se in futuro serve pin esatto delle versioni, va aggiunto consapevolmente,
  non come effetto collaterale di un altro commit

---

## 10. Dove si è fermato l'ultimo lavoro

### Handoff corrente — piano del 07/12/2026 (leggere `PIANO.md`)
- [FACT] Mappa approvata dall'utente il 07/12 14:40: `PIANO.md` (F1 rifiuti, F2 coach "medico" + ricerca Google,
  F2b Metodo 6-7-6, F3 Progressi, F4 navigazione Oggi/Schede/Progressi/Coach, F5 grafica). Lavori, contratti,
  stato dei sottoposti: `Remoto/consegne/2026-12-07-gymbuilder-lavori/CAPO.md`.
- [FACT] F1 FATTA (07/12): filtro unico `src/features/cartella/esclusioni.ts` (attrezzi esclusi + `esercizi_esclusi`
  + vietati, varianti solo di difficolta'), tetto 7 esercizi distinti per seduta, cartella aggiornata nello stesso
  turno, Accetta bloccato con motivo, ultimi 600 messaggi. 422 test, tsc ok. Prova reale col cliente di prova
  (copia su 3011): "niente elastici e V push up" -> salvati in cartella, piano senza elastico/pike, sedute <= 7.
- [FACT] F2 FATTA (07/12, Claude Opus 5.5): coach "da professionista" in `prompt.ts` (segnali d'allarme, colloquio
  clinico, tre livelli: correzione nella nota / sostituzione / rinforzo col campo `correttivo`, che si aggiunge agli
  slot e conta nel tetto 7) + sezione COSA PUOI FARE DAVVERO (niente promemoria/notifiche/PDF; "proposta" non "ho
  cambiato"). Ricerca: Google Modalita' AI via `scripts/coach_google.py` (Edge nascosto, profilo
  `%LOCALAPPDATA%\gymbuilder-coach-google`, porta 9371, una ricerca alla volta, pausa 15 min dopo un captcha, mai su
  Vercel), poi SearXNG filtrato, poi Tavily. 13 esercizi nuovi nel DB (migrazione `20261207150000`, 10 correttivi
  `roles corrective`): i generatori automatici e lo scambio non li scelgono mai. L'app rimanda al coach una volta il
  piano se: promette un rinforzo che non c'e', il correttivo ruba uno slot, il JSON del piano non si legge
  (`riparaJson` + `_piano_illeggibile`). 434 test; prove reali spalla/ginocchio/gomito/promemoria; rilettura agy
  (9 punti, tutti corretti). Prossimo: F2b Metodo 6-7-6.
- [FACT] F2b FATTA (07/12): Metodo 6-7-6 dell'utente in `src/features/coach/metodo676.ts` (scheletro fisso Spinta A 6,
  Tirata A 7, Gambe 6, Spinta B 6, Tirata B 7, esercizio suggerito per slot, zero carico assiale). Si attiva dalla
  Cartella (voce "Programma") o chiedendolo al coach (`aggiorna_cartella {"metodo":"676"}`). L'utente vero NON ha
  ancora il metodo attivo: lo sceglie lui. Scarico/spalle affaticate: solo su richiesta, via `serie_cliente`.
- [FACT] F3 FATTA (07/12): pagina `/progressi` (`src/pages/Progressi.tsx`, logica `src/engine/progressi.ts`);
  `peso_precompilato` = peso ripreso dall'ultima volta e mai toccato; il programma del coach avanza solo in
  `Runner.concludi` -> `avanzaProgramma` (campo `seduta_programma` messo da `sedutaDelProgramma`), non piu'
  all'apertura. `impostaProssima` rimossa. Cliente di prova: 2 sedute finte (note "DATI FINTI") e un piano attivo.
- [FACT] F4 FATTA (07/12): `BottomNav` Oggi/Schede/Progressi/Coach (icone `components/Icona.tsx`), Profilo in alto
  in Oggi; `HomeDashboard` = Oggi (helper `features/coach/oggi.ts`); pagina `EsercizioDettaglio` su
  `/esercizio/:id`; Oggi senza swipe di pagina (rubava lo scorrimento orizzontale).
- [FACT] F5 FATTA (07/12): grafica senza emoji ne' gradienti verdi/viola, un solo `.btn` oro pieno per schermata
  (secondari `.btn-sec`); il test `src/components/grafica.test.ts` fallisce se tornano emoji, gradienti o pulsanti
  solo-icona senza aria-label.
- [FACT] PUBBLICAZIONE (07/12 17:03): l'app vera e' `dist/` servita da `server-locale/server.mjs` (3001,
  gym.redapp.dev, Funnel :10000). Si aggiorna SOLO ricostruendo `dist` (vite build con le VITE_ di server-locale/.env)
  e, se cambia `api/`, riavviando il server (Node tiene in memoria i moduli). Prima del 07/12 era ferma al 04/11.
  Copia vecchia: Remoto/consegne/2026-12-07-gymbuilder-lavori/dist-vecchio-2026-11-04.
- [FACT] Il push NON crea l'APK se non cambia `android/**` (workflow limitato ai percorsi del guscio): il CLAUDE.md
  del progetto su questo punto e' superato. Vercel invece pubblica da solo a ogni push.
- [FACT] Cliente di prova: `prova.gymbuilder@example.com` (id 5d181fe0-...), password nella variabile Windows
  `LOGIN_GYMBUILDER_PROVA_GYMBUILDER_EXAMPLE_COM`; usa una copia della chiave DeepSeek dell'utente. Copia di prova
  dell'app: `vite build --outDir _revisione/dist` + server-locale con `PORTA=3011 GYM_DIST=...` (dist/ vero intatto).
- [FACT] Pubblicazione decisa dall'utente: commit locale per fase, push (APK + Vercel) a lavoro verificato.
- [FACT] 07/12 17:35 (Claude Opus 5.5): il pulsante di riserva "Scheda automatica dell'app (senza il coach)"
  compariva in ogni chat dopo 2 messaggi, anche dopo una semplice spiegazione, e confondeva l'utente. Ora in fondo
  alla chat compare solo se l'ultimo messaggio e' una scheda del coach trovata sbagliata (`propostaSbagliata` in
  `Coach.tsx`); nel menu Conversazioni resta sempre. Nuovo nome: "Fammi la scheda dall'app (senza coach)".
  456 test ok, dist ricostruito e servito da gym.redapp.dev (index-bvFMs7N-.js).
- [FACT] 07/12 18:15 (Claude Opus 5.5): BUG RISOLTO "la tastiera copre la casella del Coach" (APK, Android 15+).
  Causa: con targetSdk 35 l'app e' edge-to-edge, Android non accorcia piu' la finestra per la tastiera e il
  listener di Capacitor (`adjustMarginsForEdgeToEdge 'auto'`) lascia spazio solo alle barre, non alla tastiera.
  Rimedio: `MainActivity.lasciaSpazioAllaTastiera()` rifa' quel listener con margine in basso = max(barre, tastiera);
  manifest `adjustResize` (Android < 15); viewport `interactive-widget=resizes-content` (browser); `useTastieraAperta`
  in `BottomNav.tsx` nasconde la barra in basso mentre si scrive e segna `html[data-tastiera]`, cosi' il Coach usa
  tutta l'altezza. Prova: emulatore API 37, campo toccato -> WebView da [63..2337] a [63..1200], pagina sopra la
  tastiera. 456 test ok, dist ricostruito (index-MWVLuGvl.js). Serve l'APK nuovo (lo crea la CI col push).
  APK 1.0.61 pubblicato dalla CI come release GitHub apk-v1.0.61 (non piu' in public/).
- [FACT] 07/12 18:30 (Claude Opus 5.5): Progressi > Esercizi, su richiesta dell'utente, non mostra piu' il
  mini-grafico seduta per seduta ma tre caselle: PARTENZA (primo carico confermato), ATTUALE (ultimo confermato),
  PROGRESSIONE (+kg e %; verde su, rosso giu', "stabile", "dalla prossima" se fatto una volta). Senza carico usa la
  serie migliore in ripetizioni. Funzione `partenzaAttuale` in `engine/progressi.ts` (test). Il dettaglio delle
  sedute resta toccando la scheda. Foto a 412 px con l'account di prova ok; 457 test ok; dist ricostruito (index-oTsWWK6A.js).
  Interpretato "progressione probabile" come la crescita da partenza ad attuale: una previsione del prossimo carico
  NON c'e' (da fare solo se l'utente la chiede).
- [FACT] 07/12 18:40 (Claude Opus 5.5): sotto le tre caselle c'e' la riga "Ultimo aumento: +X kg (da A a B) · data"
  (`ultimoAumento` in `partenzaAttuale`, ultimo salto in su fra carichi confermati), cosi' ogni incremento si vede
  anche quando dopo il peso resta uguale. 458 test ok, foto 412 px ok, dist ricostruito (index-D4cpGzON.js).
- [FACT] 07/12 18:35 (Claude Opus 5.5): Runner, recupero. (1) Casella "Peso usato" (e ripetizioni se
  `prestazione`) anche nella schermata del recupero. (2) "← Serie fatta" (e Indietro del telefono) mostra la
  serie appena fatta con un riquadro oro del recupero che continua a scorrere; "Torna al recupero" (o un altro
  Indietro) riporta al conto alla rovescia. Stato `guardaSerie` in Runner.tsx, si azzera quando finisce il
  recupero. Prova Playwright con l'account di prova: peso 17,5 salvato, timer 0:58 -> 0:54 dopo l'andata e
  ritorno, sessione poi fermata con Stop. 458 test ok, dist ricostruito (index-DgX--8tV.js).
- [FACT] 07/12 18:50 (Claude Opus 5.5): suono e vibrazione del timer. Problemi trovati: (a) nell'APK la WebView
  ignora navigator.vibrate, quindi con l'app aperta non vibrava (solo il servizio nativo a fine timer); (b) due
  interruttori della vibrazione scollegati (Profilo -> servizio nativo, schermata allenamento -> pagina); (c) dopo
  schermo spento l'AudioContext restava sospeso e il ding non suonava. Rimedi: plugin `WorkoutTimer.vibra({ms})` +
  `Vibra.java` (usage ALARM da Android 13, usato anche dal servizio), `impostaVibratore` in `engine/audio.ts`
  registrato da `native/workoutTimer.ts`; `timerSettings.ts` ora legge/scrive la vibrazione delle impostazioni
  audio (un solo interruttore); `TimerAudio` riaccende l'audio sospeso e suona. Test `engine/vibrazione.test.ts`,
  461 test ok; emulatore API 37: vibra() registrata da app.gymbuilder.mobile con usage ALARM. Serve l'APK 1.0.62.
  L'orologio (smartwatch) e' rimandato per scelta dell'utente.

### Handoff corrente — build APK automatica

- [FACT] La build APK automatica è completata end-to-end. Il workflow
  `.github/workflows/build-apk.yml` parte sui push a `main`, ignora
  `public/gymbuilder.apk`, usa Node 24 e Java 21, riceve le variabili pubbliche
  Vite/Supabase, sincronizza Capacitor, compila l'APK debug, lo rinomina
  `public/gymbuilder.apk`, lo salva con `[skip ci]` e pubblica esplicitamente su
  Vercel tramite il secret GitHub `VERCEL_TOKEN`.
- [FACT] La prima esecuzione GitHub Actions (`32037095948`) ha superato checkout,
  installazione strumenti, `npm ci` e sincronizzazione Capacitor, ma la build si
  è fermata con exit code 126: `./gradlew: Permission denied`.
- [FACT] L'errore iniziale è stato risolto invocando `bash gradlew
  assembleDebug`. L'esecuzione definitiva `32037676638` è verde in 2m18s,
  inclusi Gradle, commit del bot e deploy Vercel. Commit workflow `65457ce`;
  commit APK del bot `5ec68a0`.
- [FACT] Il criterio di arrivo è verificato: nessun loop Actions e
  `https://gymbuilder-lemon.vercel.app/gymbuilder.apk` restituisce HTTP 200,
  `Content-Type: application/vnd.android.package-archive`, filename
  `gymbuilder.apk` e 8.190.529 byte.
- **Prossimo passo prodotto:** la build corrente è un APK debug. Per distribuire
  aggiornamenti Android affidabili agli utenti resta da firmare le release con
  la keystore definitiva e mantenere la stessa chiave per tutte le versioni.
- [FACT] Il file non tracciato `BB.txt` appartiene all'utente e deve restare
  intatto e fuori dai commit.

**Modello:** Claude (Sonnet 5) · **Data:** 2026-08-06 (sessione 2)

Costruite le fasi 7-9 in sequenza nella stessa sessione: **CrossFit Hybrid**
(`hybrid.ts`, forza+cardio alternati in un unico blocco `main`, nessuna UI
nuova necessaria), **Condizionamento** (`conditioning.ts`, solo Metcon con
formato scelto dall'utente fra sei) e **Tabata** (`tabata.ts`, protocollo
fisso). Prima di scriverli, `shared.ts` è stato esteso con le utilità comuni
ai motori Metcon (`poolMetcon`, `costruisciCircuito`, `CATEGORIA_PATTERN`,
`repsMetcon`) e CrossFit Standard rifattorizzato per usarle, per non
duplicare la stessa logica quattro volte. Il Runner è stato esteso con due
nuove famiglie di UI per il Metcon (stopwatch "a giri", timer "a
intervalli") oltre all'AMRAP già esistente. Trovati e corretti due bug reali
eseguendo davvero i motori (non solo build/tsc): reps a tempo corrotte da
`parseInt`, durata sballata per i formati senza `interval_sec` esplicito
(sez. 7, 9).

**Le sei modalità della specifica esistono tutte.** Il punto esatto in cui
riprendere è una delle fasi 10-14 rimaste aperte (sez. 11): modifica di un
salvato esercizio per esercizio, frequenza cardiaca reale, packaging
mobile.

**Pubblicato.** Il 06/08 l'ambiente disponeva di un token GitHub funzionante:
i commit locali e la configurazione ESLint sono stati inviati a `main`. Vercel
ha completato automaticamente il deployment di produzione; build, 112 test e
lint (zero errori, quattro avvisi non bloccanti) sono stati verificati prima del
push. Il blocco di pubblicazione delle sessioni precedenti è quindi risolto.

---

## 11. Prossimi passi

Le fasi seguono l'ordine della sez. 96 della specifica dell'utente, accorpate dove
prese singolarmente non sarebbero verificabili.

| Fase | Cosa | Stato |
|---|---|---|
| **2** | Database esercizi (87 voci) e modello completo/versionabile | ✅ Fatto nel repository; migrazione remota da applicare |
| **3** | Motore Bodybuilding: 13 split, fatica, muscoli prioritari | ✅ Verificato nella sessione 3 |
| **4** | Weak Point settimanali: volume diretto/indiretto, frequenza e recupero | ✅ Completato nella sessione 3 |
| **5** | Equipment Engine e attrezzatura avanzata | ✅ Completato nella sessione 3 |
| **6** | CrossFit Standard: Forza/Skill + 7 formati Metcon | ✅ Completato nella sessione 3 |
| **7** | CrossFit Hybrid: Strength separato + Metcon cardio/isolamento | ✅ Riallineato nella sessione 3 |
| **8** | Condizionamento: AMRAP, EMOM, For Time, Rounds, Circuit, Intervals | ✅ Fatto in questa sessione |
| **9** | Tabata, motore separato | ✅ Fatto in questa sessione |
| **10** | Workout Runner e timer | ✅ Fatto per tutte e sei le modalità: ciclo serie/recupero (Bodybuilding/Forza/CrossFit Standard Forza-Skill/Hybrid), stopwatch a giri (For Time/Rounds/Circuit), timer a intervalli (AMRAP/EMOM/Intervals/Tabata) |
| **11** | Salvataggio, preferiti, ripeti identico, rigenera variante | ✅ Salvataggio/rigenerazione fatti per tutte e sei le modalità. Modifica esercizio-per-esercizio di un salvato: non ancora |
| **12** | Storico e valutazione post-allenamento | ✅ Fatto (valutazione soggettiva + note; niente HR/calorie, rimandato a V1.2) |
| **13** | Test sulle parti critiche | 🟡 94 test su tutti e sei i motori di generazione (`npm test`). Da estendere se arrivano nuove regole |
| **14** | Preparazione all'impacchettamento mobile con Capacitor | 🟡 APK debug automatico online; resta la release firmata con keystore stabile (handoff sez. 10) |

---

## 12. Storico delle sessioni

| Data | Modello | Cosa è stato fatto |
|---|---|---|
| 2026-08-05 | Claude Opus 4.5 | Progetto creato da zero con AI-OS. Fase 1: fondamenta React+Vite+TS+Tailwind, Supabase con RLS, autenticazione, profilo e impostazioni persistenti, navigazione, pubblicazione su Vercel |
| 2026-08-05 | Claude Opus 4.5 | Fasi 2-3: database di 79 esercizi, motore Bodybuilding deterministico (6 split), anteprima, salvataggio, runner con timer di recupero, storico |
| 2026-08-05 | Claude (Sonnet 5) | Handoff: ricostruito lo stato reale del progetto (questo file era rimasto indietro di una sessione), verificata la build |
| 2026-08-05 | Claude (Sonnet 5) | Correzione del motore Bodybuilding su richiesta esplicita dell'utente: architettura riscritta da "genera poi valida" a "struttura prima, poi seleziona, poi adatta al tempo, poi valida come rete di sicurezza". Aggiunti richiami settimanali sui muscoli carenti (`weakPoints.ts`), esercizi preferiti realmente pesati, riscaldamento contestuale, 7 nuovi split (Bro Split ×5, Front/Back). Trovati e corretti 3 bug reali tramite 23 test automatici (vitest) eseguiti contro il catalogo reale di 79 esercizi: richiami che finivano su split sbagliati, redistribuzione che faceva collassare un muscolo target, preferiti senza effetto reale sulla probabilità di scelta. Pubblicato su GitHub tramite Codespaces (push diretto bloccato in questo ambiente) e verificato live su Vercel |
| 2026-08-05 | Claude (Sonnet 5) | Dopo un confronto con l'app di riferimento costruita con Base44, tre aggiunte UI (intensità, istruzioni per esercizio nel database, stima calorie attive con placeholder FC onesto) e costruzione del motore Forza (`strength.ts`, fase 5), che riusa `shared.ts`/`weakPoints.ts`/`calories.ts` invece di duplicare Bodybuilding. Aggiunte colonne `instructions` su `exercises` e `weight_kg`/`default_intensity` su `user_settings`. 13 nuovi test (36 totali). Corretta la nota obsoleta sul collegamento GitHub→Vercel, che in realtà funziona |
| 2026-08-06 | Claude (Sonnet 5) | Fase 6: motore CrossFit Standard (`crossfit.ts`) — Riscaldamento → Forza/Skill (riusa il tag `roles: 'strength'`, scende a un compound equivalente senza bilanciere) → Metcon AMRAP (3-4 movimenti bodyweight/kettlebell/manubri/cardio, uno per categoria). Solo formato AMRAP di proposito: EMOM/For Time/Rounds/Circuit/Intervals restano la differenza del futuro motore Condizionamento (fase 8). Aggiunti 8 esercizi al catalogo Supabase (87 totali: burpee, mountain climber, kettlebell swing/thruster, dumbbell thruster, box step-up, vogatore, sit-up). `GeneratedWorkout.split` diventato `Split \| null` (lo schema DB lo prevedeva già). Runner esteso con uno stopwatch AMRAP e un contatore di giri. 16 nuovi test (52 totali) |
| 2026-08-06 | Claude (Sonnet 5) | Fasi 7-9 in sequenza, su richiesta esplicita dell'utente di completare tutte e sei le modalità: **CrossFit Hybrid** (`hybrid.ts`, forza+cardio alternati in coppie dentro un unico blocco `main`, nessuna modalità nuova richiesta al Runner), **Condizionamento** (`conditioning.ts`, solo Metcon, formato scelto dall'utente fra AMRAP/EMOM/For Time/Rounds/Circuit/Intervals), **Tabata** (`tabata.ts`, protocollo fisso 20″/10″×8, sequenziale per movimento non round-robin). `shared.ts` esteso con le utilità comuni ai motori Metcon (`poolMetcon`, `costruisciCircuito`, `CATEGORIA_PATTERN`, `repsMetcon`) e CrossFit Standard rifattorizzato per usarle prima di scrivere gli altri tre. Runner esteso con due nuove famiglie di UI (stopwatch a giri, timer a intervalli) oltre all'AMRAP. Trovati e corretti 2 bug reali eseguendo i motori (non solo build): reps a tempo corrotte da `parseInt`, durata sballata nei formati senza `interval_sec`. 42 nuovi test (94 totali). **Non pubblicato**: il push resta bloccato da questo ambiente anche via API GitHub (non solo `git push`), consegnata una patch da applicare manualmente |
| 2026-08-06 | Codex | Ripreso il master prompt dalla Phase 2 mantenendo `AIOS_STATE.md`/`AIOS_PROJECT.json` come unica memoria ufficiale su decisione dell'utente. Esteso il modello Exercise con metadati canonici e separazione fra tipo e ruolo nel workout; aggiunta normalizzazione retrocompatibile; creata con Supabase CLI la migrazione `exercise_catalog_v2` con backfill, vincoli, RLS, grant esplicito e indice parziale. Aggiunti 3 test (97 totali), build verde. Migrazione remota ancora da applicare. |
| 2026-08-06 | Codex | Phase 3 verificata senza riscritture; Phase 4 completata. `analizzaSettimana` calcola volume diretto/indiretto su tutti i blocchi allenanti e ultima esposizione per muscolo; `decidiRichiami` applica 48 ore minime di recupero agli slot aggiuntivi. Flusso Create/Rigenera aggiornato. 100 test totali, build verde. |
| 2026-08-06 | Codex | Phase 5 completata: inventario granulare di 15 attrezzi, mapping retrocompatibile dai record Exercise legacy, filtro centralizzato usato da tutti i generatori, personalizzazione persistente nel Profilo e override per la sessione corrente. Migrazione `advanced_equipment`, 3 nuovi test, 103 totali, build verde. |
| 2026-08-06 | Codex | Phase 6 completata: CrossFit Standard esteso da AMRAP fisso a sette formati selezionabili (AMRAP, For Time, EMOM, Rounds For Time, Chipper, Ladder, Intervals), conservando il blocco Strength/Skill separato. UI, rigenerazione, modello e Runner riallineati; 111 test totali, build verde. |
| 2026-08-06 | Codex | Phase 7 riallineata: CrossFit Hybrid passa dal singolo blocco compound/cardio alternato a warm-up + Strength/Bodybuilding + Hybrid AMRAP. Il circuito alterna cardio e isolamenti filtrati per sicurezza sotto fatica. Aggiornati i test strutturali e di sicurezza; 112 test totali, build verde. |
| 2026-08-06 | Codex | Weekly Program Engine multi-modalità, recovery scoring esaustivo ed Exercise Feedback Engine pubblicati su `main` fino al commit `8344953`. 137 test verdi, build verde, Vercel produzione Ready; homepage HTTP 200 e bundle aggiornato verificato. Verifica autenticata completa ancora da eseguire con account di test. |
| 2026-08-06 | Codex | Correzione PPL con vincoli movement pattern, Profile contract `user_id` + migration RLS e Timer/Audio Engine unificato a timestamp. 149 test e build verdi; commit `64112ac` pubblicato e asset Vercel verificati HTTP 200. Migration remota e test audio mobile/autenticato restano da completare. |
| 2026-08-06 | Codex | Carenze Bodybuilding rese obbligatorie per seduta: un requisito spalle, uno bicipiti e uno tricipiti prima degli extra, con replacement semanticamente coerente anche fuori split. 153 test verdi; commit `e9bcc38` e produzione Vercel verificati HTTP 200. |
| 2026-08-07 | Codex | Aggiunti PWA/Service Worker, mini-timer globale, notifiche persistenti con deep-link al Runner e accesso all'allenamento locale durante errori rete/auth. Runner completato con Indietro, Pausa/Riprendi e Stop; eliminazione schede salvate resa esplicita e confermata. |
| 2026-08-07 | Codex | Livelli pubblici ridotti a Principiante/Avanzato; catalogo CrossFit remoto portato a 142 esercizi. Standard resta funzionale senza isolamenti, Hybrid apre con compound bilaterali, Forza usa 3 fondamentali + 2 complementari e le combinazioni BB+Forza/CrossFit+Forza hanno semantica distinta. |
| 2026-08-07 | Codex | Resa universale l'apertura compound: Bodybuilding, Forza e Hybrid spostano il primo multiarticolare davanti a isolamenti, richiami e carenze senza alterare l'ordine relativo degli slot successivi. |
| 2026-08-07 | Codex | Separato il completamento del countdown dagli avvisi 3–2–1: tre beep brevi seguiti da un segnale lungo configurabile (beep, ding, ring o sola vibrazione). |
| 2026-08-07 | Codex | Separata la priorità globale dalla prescrizione del singolo giorno: PPL resta sempre Bodybuilding/ipertrofia; Forza, CrossFit e Hybrid non vengono più presentati come varianti PPL miste o conditioning. |
| 2026-08-07 | Codex | Catalogo remoto curato a 141 esercizi attivi con zero cue generici/mancanti, nomi italiani dove naturali e termini tecnici preservati. Disattivata Leg Extension unilaterale duplicata; le schede salvate vengono idratate col catalogo corrente all'apertura. |
| 2026-08-07 | Codex | Separati definitivamente Programma e Sessione singola. BB+HY PPL 5 giorni conserva il blocco P/P/L-rest-HY specializzazione/HY functional-rest; le carenze sono distribuite su Push/Pull/HY A e non su Legs/HY B. Single session sceglie direttamente lo split e Bro Petto usa 2 compound + 3 isolamenti. |
| 2026-08-07 | Codex | Imposto il limite definitivo di due discipline per programma e una per sessione singola. Aggiunte metodiche dedicate Forza/CrossFit/Hybrid; Forza + CrossFit su sei giorni alterna tre sedute per disciplina e ogni CrossFit evita i gruppi affaticati dalla Forza precedente. 175 test verdi. |
| 2026-08-07 | Codex | Corretto il selettore grafico delle discipline: default solo Bodybuilding, griglia separata, riepilogo 1/2–2/2 e sostituzione automatica della seconda modalità. BB + Hybrid può diventare BB + CrossFit con un solo tocco e i pannelli metodologici seguono la selezione reale. 176 test verdi. |
| 2026-08-07 | Codex | Semplificato il configuratore alle sole scelte comprensibili dell’utente. Priorità, intensità e metodiche non sono più controlli pubblici: il motore le deduce da discipline, livello, durata, split, carenze e recupero. UI riorganizzata in schede; 177 test verdi. |
| 2026-08-07 | Codex | Reintrodotta la scelta metodologica esclusivamente nella sessione singola: Forza 5×5/3×5/massimale/complementari, sette formati CrossFit e focus/formato Hybrid. Il motore preserva la scelta manuale; i programmi restano automatici. 178 test verdi. |
| 2026-08-07 | Codex | Corretti test CrossFit: warning ripetuti aggregati, formati diversi assegnati alle giornate e istruzioni operative per tutti i WOD. Corda riclassificata monostrutturale: Single Under principiante e Double Under avanzato anche in Hybrid; catalogo remoto aggiornato. 188 test verdi. |
| 2026-08-12 | Antigravity | Completa la riprogettazione UI/UX Dark Glassmorphic (Fasi 1-5): Dashboard Home "Oggi", Navbar inferiore a 4 tab neon, Wizard "Crea" a 3 step con gesti swipe, Modal gratificante di salvataggio e Libreria Salvati con azioni 1-tap. 192 test verdi, 0 errori ESLint, build OK, pubblicato su Vercel. |
| 2026-08-12 | Codex | Corretto il resume del Runner durante background/riapertura: la sessione attiva salva e ripristina stato completo, countdown, deadline reali e avanzamento Tabata/Metcon senza ripartire da capo al ritorno su `/avvia`. Rimossa inoltre la devDependency Linux-only `@rolldown/binding-linux-x64-gnu`, che bloccava `npm install` su Windows. Verifica completata: 193 test verdi e build produzione riuscita. |
| 2026-08-12 | Codex | Introdotta una sessione attiva globale persistente nel `WorkoutContext`: Home, anteprima, salvati, `/avvia` e banner timer riaprono la stessa sessione invece di crearne una nuova. `public/sw.js` ora rifocalizza la finestra corretta e invia `RESUME_ACTIVE_SESSION`; la sincronizzazione fra istanze browser usa anche l'evento `storage`. Integrata la base Android con Capacitor (`android/`, `capacitor.config.ts`, script dedicati) configurata per caricare `https://gymbuilder-lemon.vercel.app`, cos? i deploy frontend aggiornano automaticamente l'app installata. Verifiche: test verdi, build verde, `cap:sync` riuscito; `assembleDebug` bloccato solo da Android SDK locale mancante (`ANDROID_HOME` / `sdk.dir`). |
| 2026-08-13 | Codex | Allineata la UX di creazione con un ingresso `fresh` che evita di riaprire una vecchia settimana quando l'utente vuole una nuova scheda. Corrette le sessioni singole Bodybuilding custom: 5-6 esercizi stabili, niente petto se non selezionato, muscoli carenti anticipati senza far sparire bicipiti/tricipiti. Ripristinati i pulsanti `Indietro` e `Stop/Elimina` nel Runner con conferma immediata. CrossFit Standard reso piu denso e distinto dal Bodybuilding con 4-5 movimenti Metcon e seconda alzata anticipata quando il tempo lo consente. Verifiche: 195 test verdi e build produzione OK. |
| 2026-08-13 | Codex | Aggiunta la possibilita di riaprire il wizard con `Modifica parametri` mantenendo la configurazione corrente come base reale di editing. Rafforzata la semantica dei muscoli carenti: nelle sessioni custom Bodybuilding i target non fanno piu fallback su muscoli non richiesti; in CrossFit Standard una carenza coerente viene richiamata nella parte Forza/Skill con carico ridotto; in Hybrid le carenze pesano meglio sia nei compound sia negli isolamenti/cardio del Metcon. Verifiche: 198 test verdi e build produzione OK. |
| 2026-08-13 | Codex | Verificato sul motore che `CrossFit Standard` genera gia un Metcon multi-movimento coerente con un WOD reale; il caso osservato con un solo esercizio e quindi da ricondurre al flusso app/dati e non al generatore puro. Riallineato `Hybrid` per evitare Metcon troppo poveri nelle sessioni brevi: ora a 30 minuti ha almeno 3 movimenti e da 45 minuti in su 4 movimenti, sempre in alternanza cardio/isolamento. Verifiche: 199 test verdi e build produzione OK. |
| 2026-08-13 | Codex | Corretto il filtro preferenze per i motori metabolici: `corpo libero = solo finisher` non filtra piu in anticipo i movimenti del WOD in `CrossFit`, `Hybrid` e `Tabata`, evitando Metcon impoveriti o quasi vuoti. Aggiunto anche il fallback sicuro per i record legacy senza `required_equipment`. Riprodotto il caso reale dell'utente su `CrossFit Standard` 60 minuti palestra completa: dopo il fix il blocco Metcon resta multi-movimento (5 esercizi). Verifiche: 201 test verdi e build produzione OK. |
| 2026-08-13 | Codex | Esteso il fallback del pool `Metcon`: quando mancano rower o kettlebell, i motori metabolici possono completare il WOD usando alternative monostrutturali/cardio valide dal warm-up pool come cyclette o tapis roulant. Riprodotto un caso senza `row_erg`, `kb_swing` e `kb_thruster`: `CrossFit Standard` mantiene comunque 5 movimenti nel Metcon. Verifiche: 202 test verdi e build produzione OK. |


### 12/12/2026 ? Codex, sottoposto contratto 28 ? PARZIALE
Menu La mia scheda/Libero/Personalizzato/Tabata/HIIT; editor persistenti con lavoro facoltativo;
volume -/+ sempre presente; impronta settimana f2 per reinvio. Riutilizzato integralmente motore giro 27.
Nuovo Standard.kt, esteso ConfigLibero e Archivio, JSON Allenamento ammette 50 serie per gli standard.
Test aggiunti StandardTest e formato settimana; adeguato vecchio test recupero minimo da 15 a 0.
Prove: tsc OK; 24 test web OK con config minima in incarichi/28-neon (comando originale EPERM,
configLoader runner fallisce su require; native loader + pool threads risolve senza modificare dipendenze).
Gradle bloccato: accesso negato al lock cache utente esterna al progetto. APK/JVM/foto NON verificati.
Libero: tetto 20 esercizi x 20 serie, recupero zero, riposo tra esercizi; numeri ancora esposti dalle pagine
esistenti (vietato modificarle nel contratto), passaggio dopo 20 serie. Da risolvere col capo.
Nessun commit/push, riavvio, dispositivo reale o scrittura fuori progetto. Registro Desktop solo letto.
Prossimo: verifiche Gradle e foto emulatori 454/384; completare limite grafico Libero. Vedi PIANO.md Controlli contratto 28.


### 12/12/2026 ? Codex (GPT-6) ? Contratto 29: cardio e menu orologio
Implementati Bicicletta/Corsa/Camminata aperto/chiuso, configurazioni per sport, obiettivi tempo/kcal/km/nessuno/intervalli.
Riuso motore 27 e conto 3-2-1; Health Services sceglie tipo e metriche supportate, permesso GPS al VIA aperto con fallback esplicito.
Pagina cardio con anello e obiettivo rimanente, avviso raggiunto e vibrazione unica dal servizio; niente arresto automatico.
Risultato JSON con attivita/distanzaM; nota telefono con km e due nuovi campi dati selezionabili, pagine base invariate.
Ritocchi: 1 scheda, sottotitoli Tabata/HIIT salvati, senzaTotali per Libero (anche ambient/riepilogo live).
Problemi risolti durante il lavoro: avvio a esercizi vuoti perdeva metadati cardio; mantenuto JSON completo nel servizio.
Controlli e limiti in PIANO.md e incarichi/29-codex/rapporto.md. 25 test web e tsc verdi; Kotlin/JVM verificati anche con runner locale.
Gradle test/APK bloccato da accesso negato al lock cache utente; niente foto, dispositivo reale, commit, push o riavvio (contratto).
Prossimo passo: capo rif? Gradle/APK e verifica UI tonda, permesso negato/concesso e obiettivo raggiunto su emulatore.
Esito finale runner locale contratto 29: compilazione Kotlin/Compose completa riuscita, 123 test JVM verdi; vedi incarichi/29-codex/junit-check.log. Artefatti locali di compilazione rimasti nella cartella incarico: pulizia rifiutata dal controllo automatico.

### 14/12/2026 ? Codex (GPT-6), sottoposto ? Contratto 74
- Anelli Garmin/Wear a svuotamento orario dalle ore 12: recupero blu, lavoro arancione anche nel numero, avviso rosso negli ultimi 3 secondi. Timer e countdown iniziale conservati; pausa manuale congela la frazione (Wear senza coda animata).
- File e piano: `garmin/PIANO-74.md`; aggiunti test in MotoreSequenzaTest.mc e TabataTest.kt. Controllo geometrico/statico indipendente superato su 184 campioni; Garmin richiede ridisegno ogni 500 ms nel codice, Wear emette stato ogni 250 ms.
- Errori/limiti: primo script test fermo per cartella errata prima di scrivere, corretto; build/test Garmin bloccati da WSL E_ACCESSDENIED, Gradle bloccato su cache utente .zip.lck (Accesso negato). Verifica PARZIALE: niente compilazione riuscita, test nativi o foto/dispositivi.
- Controlli: nessuna nuova automazione o persistenza; chiusura sessione ferma il relativo timer, servizi invariati; crash/offline/doppio uso conservano le regole del motore. Controlli degli altri LLM solo per regola scritta, nessuna sentinella nuova. Registro PC esterno letto, non modificato perch? fuori dalla cartella autorizzata.
- Prossimo passo: capo compila tutti i prodotti manifest con -w -l 3, esegue test Garmin e :wear:testDebugUnitTest :wear:assembleDebug, verifica colori/svuotamento/pausa su display. Nessun commit, push o riavvio per divieto esplicito del contratto.
