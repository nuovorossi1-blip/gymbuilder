# Contratto 51 — 13/12/2026 — Codex GPT-6
Obiettivo autorizzato: riscaldamento prima di ogni allenamento Wear, chiuso dal primo tasto/tocco; intervalli bpm per tutte le zone.
Ambito: solo android/wear e rapporto-51.md richiesto in radice. Nessun servizio, segreto, commit o push.
Architettura: avvio comune del servizio tramite factory Sequenza; uscita dal riscaldamento verso ESERCIZIO o LIBERO; UI usa Fisiologia.limitiZone.
Fasi: 1) sequenza e tocco, prova Kotlin con modalità locali/telefono e Tabata; 2) nomi/intervalli su due righe, prova soglie; 3) test Gradle e rapporto.
Rischi: conto Tabata anticipato, serie conteggiata dal primo comando, testo stretto sui bordi tondi. Nessuna modifica ai calcoli fisiologici.
Stato: codice e test completati; prove Gradle BLOCCATE prima della compilazione (Accesso negato al lock wrapper in C:\Users\Administrator\.gradle). Registro Desktop letto; non aggiornabile perché fuori dall'ambito di scrittura assegnato. Memoria globale affidata al capo.
## Controlli
Avvio comune dal telefono/polso: coperto da test della factory scritti ma NON eseguiti; nessun avvio automatico aggiunto. Il primo comando termina soltanto il riscaldamento.
Timer Tabata attivo solo dopo l'uscita; pausa e arresto restano quelli del servizio. Crash/riavvio seguono il ripristino esistente.
Intervalli derivati dai medesimi limiti del classificatore; evidenziazione invariata. Prova fisica 384–480 px da eseguire dal capo se ambiente non disponibile.
Nessun controllo automatico delle regole sugli LLM; isolamento di scrittura rispettato manualmente.
## Esito e prossimo passo
Modificati Sequenza, AllenamentoService, MainActivity, Riscaldamento, Fisiologia, Campi e SchedeTest; aggiunto Contratto51Test.
Trovato e corretto anche il blocco del comando di uscita dal riscaldamento per cardio non a intervalli. Nessun errore di compilazione osservato: il compilatore non è partito.
Intervalli senza sovrapposizioni (limite superiore esclusivo nelle prime quattro zone); nomi e bpm su due righe, nome misurato e ridotto solo se serve.
Prossimo: capo esegue :wear:testDebugUnitTest e prova foto 384–480 px; integra memoria generale/registro nel proprio ambito. Nessun commit/push/riavvio.
