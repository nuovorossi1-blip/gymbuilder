# Contratto 44 — pagina riscaldamento Wear OS
Decisione già approvata: PIANO.md, Riscaldamento 13/12 ore 21:25.
Obiettivo: rendere evidente la fase libera e il comando che avvia il primo esercizio.
Ambito: solo android/wear; nessuna modifica a sequenza, sensori, diretta o comandi.
Architettura: prima pagina dati sostituita durante RISCALDAMENTO da SchermataRiscaldamento;
timer da Stato.trascorsoSec (elapsedRealtime del servizio), calorie attive e battito dallo stesso stato.
File: MainActivity.kt, Riscaldamento.kt, questo piano, foto e rapporto in android/wear.
Fasi: 1) composizione adattiva tonda; 2) test e APK debug; 3) emulatore, foto e BACK -> esercizio.
Prove di fine: testDebugUnitTest + assembleDebug verdi; foto leggibile e primo esercizio dopo BACK.
Rischi: titolo lungo sul tondo, nomi esercizio lunghi, battito assente, pausa e pagine alternative.
Controlli: parte dopo il 3-2-1 solo in RISCALDAMENTO; verifica manuale del sottoposto e test Gradle.
La durata resta libera, nessuna scadenza automatica; tasto/doppio tocco usano i comandi esistenti.
Si spegne uscendo dalla fase; servizio e diretta continuano come prima. Nessun processo nuovo.
Regola di ambito verificata dal diff, non da un blocco comune a tutti gli LLM.
Stato iniziale: IN CORSO, Codex, 13/12/2026. Registro Desktop e memoria radice solo letti:
il contratto vieta scritture fuori android/wear; il capo dovrà aggiornare il registro e AIOS_STATE.

## Avanzamento e controlli
- Pagina implementata con gli stessi dati del servizio; nessuna modifica a Diretta/Sequenza.
- Prima build: 133 test verdi. Wrapper: lock cache utente negato; usato Gradle 8.11.1 già presente,
  cache e project-cache in wear/build, ANDROID_HOME impostato nel solo processo, offline/no-daemon.
- Kotlin daemon non accessibile: prima build con fallback riuscito; successive in-process.
- Un tentativo con proprietà -P non quotata è fallito (PowerShell): corretta quotatura, build verde.
- Prima foto 454px: titolo/timer leggibili; nome in basso troncato in altezza e cuore emoji rosso.
  Correzione: maggior margine verticale utile, numeri ridotti, cuore Canvas nel colore della zona.
- Primo BACK provato: RISCALDAMENTO -> SQUAT, SERIE 1/3; nessuna serie conteggiata dal riscaldamento.
- Dato di prova caricato solo sull'emulatore, preferenze originarie conservate sul dispositivo.
- Verifica finale foto e dimensioni IN CORSO. Crash, riavvio e Watch vero non rientrano nella prova.

## Consegna finale — Codex GPT-6, 13/12/2026
- RISOLTO su emulatore: build-44-verifica2.log, BUILD SUCCESSFUL; 133 test, zero errori/fallimenti.
- Screenshot finale foto-44.png a 454px; prove layout con wm size 384 e 480 in build/foto-44-*.png.
  Gli override cambiano il viewport; la maschera fisica dell'emulatore resta quella del dispositivo 454px.
- Cuore Canvas: rispetta la zona (blu nella foto 384); titolo, timer, dati e istruzioni leggibili.
  Nome breve visibile intero; nomi troppo larghi omessi tramite misura preventiva del testo.
- Timer osservato in avanti; BACK finale -> SQUAT, SERIE 1/3 (build/44-finale-dopo.xml).
- Annullato l'allenamento di prova dall'interfaccia, nessun AllenamentoService residuo.
  Viewport ripristinato a 454px; preferenze originali ripristinate e confrontate byte per byte sul device.
  Primo comando cmp mal quotato fallito; verifica ripetuta correttamente e riuscita.
- Nessuna modifica a calcoli, tempo del servizio, diretta, sequenza o gestione dei comandi.
- Doppio tocco resta gestito dal contenitore esistente; non introduce single-tap né automatismi nuovi.
- Nessun commit/push o riavvio server, nessun altro LLM, nessun accesso a segreti o Garmin.
- Resta al capo: aggiornare memoria/registro fuori ambito e prova sul Watch reale; controlli interruzione,
  riavvio, uso doppio non eseguiti. Nessun nuovo salvataggio persistente o crescita log a runtime.
