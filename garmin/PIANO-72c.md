# Contratto 72c — Garmin — Codex GPT-6 — 14/12/2026 — IN CORSO
Mappa esecutiva autorizzata dal contratto del capo: doppio tocco e cinque correzioni Garmin.
Ambito: source/AllenamentoView.mc, VenuX1.mc; nuovi DoppioTocco.mc e DoppioToccoTest.mc; rapporto ../rapporto-72c.md richiesto esplicitamente.
Esclusi compilazione, tasti, motore, manifest, Wear OS, server, segreti, commit/push e riavvii.
Fasi: 1) riconoscitore deterministico e test (:test); 2) cornice rettangolare residua, font numerici e testi senza duplicati; 3) revisione diff e verifiche statiche, rapporto al capo.
Prove: casi doppio/lento/lontano/triplo/reset/limiti; controllo geometrico del percorso e confinamento; compilazione e foto riservate al capo.
Rischi: metriche reali font e curvatura vetro richiedono simulatore/dispositivo; nessuna promessa di verifica visiva.
Decisioni: singolo sempre consumato, doppio entro 500 ms e raggio 60 px; swipe e pausa azzerano; grafica rotonda invariata salvo duplicati e righe Dove sono.
## Controlli
Gli eventi touch chiamano il riconoscitore; nessun timer o processo nuovo. Il reset svuota solo il tocco pendente, non il motore.
Verifica locale statica, test Monkey C da eseguire dal capo: nessun controllo automatico universale o sentinella.
Crash/riavvio eliminano lo stato touch volatile; rete, persistenza e segreti invariati; uso doppio segue le regole del motore esistente.
Registro PC letto soltanto: fuori dalla cartella autorizzata. AIOS_STATE/TODO radice da integrare dal capo, non autorizzati dal contratto.

## Esito 14/12/2026 — Codex GPT-6 — codice pronto, verifica SDK/visiva PARZIALE
- Fasi 1-3 eseguite senza compilare. Modificati AllenamentoView.mc e VenuX1.mc; aggiunti DoppioTocco.mc e DoppioToccoTest.mc (8 test :test NON eseguiti).
- Doppio tocco deterministico, 500 ms e distanza euclidea 60 px inclusivi; secondo lento/lontano nuovo primo, coppia consumata, reset swipe/pausa. Collegato ad azioneLap esistente, comandi dei tasti conservati.
- Venu: cornice residua esterna a nove tratti continui con angoli arrotondati; blu recupero, rosso ultimi 3 secondi, arancio lavoro. Rimosse barra e duplicazione serie nel nome.
- Venu: numeri scalabili misurati in entrambe le dimensioni, MED/MAX in riquadri separati; fallback font statici. La scalatura :font/:scale (API 5.1+) e' limitata al layout rettangolare; tondi invariati.
- Venu e tondi: quando RIPETIZIONI e' presente, SERIE non ripete il range; nel Dove sono nome/prescrizione separati se la riga intera non entra, nome con ellissi misurata. Sui tondi lo spazio disponibile determina quanti esercizi mostrare, con conteggio degli altri.
- Controlli finali PASS: quattro sorgenti con delimitatori bilanciati, nessun tipo sulle nuove variabili locali; percorso cornice verificato su 909 punti e 1001 frazioni; 40004 campioni di arrotondamento archi senza cerchi accidentali.
- Errori corretti: trasporto PowerShell/Python sostituiva i caratteri Unicode nuovi (ripristinati con escape Python); prima asserzione statica confondeva campi della classe con locali (corretto il controllo). Nessuna compilazione tentata.
- Rischio trovato nella revisione: drawArc con gradi uguali dopo troncamento produce cerchio completo; aggiunta guardia dopo conversione a Number e angoli positivi.
- Limiti: foto del capo non lette (percorso non fornito); curve fisiche del vetro, metriche font, memoria/runtime e touch reale NON verificati. Il capo deve compilare su tutti i prodotti, eseguire gli otto test e quelli esistenti, fotografare recupero/ESERCIZIO/calorie/Dove sono Venu e rotondi, provare swipe/pausa/triplo.
- Nessun nuovo processo, automazione, rete o dato persistente: gli eventi firmware avviano i gesti; reset e crash cancellano soltanto lo stato touch volatile. Nessuna sentinella universale: verifica del capo esplicita, non automatica.
- Memoria radice AIOS_STATE/TODO e registro Desktop non modificati per il perimetro del contratto. Nessun altro LLM, commit/push, riavvio o accesso a segreti.
- git non offre un diff Garmin contro HEAD: sorgenti Garmin non tracciati al momento del controllo; confronto positivo da fare con la copia del capo g72c-prima-garmin. Nessuna modifica alle altre lavorazioni presenti.
- Riferimenti API ufficiali verificati: https://developer.garmin.com/connect-iq/api-docs/Toybox/WatchUi/ClickEvent.html ; https://developer.garmin.com/connect-iq/api-docs/Toybox/Graphics/Dc.html ; https://developer.garmin.com/connect-iq/api-docs/Toybox/Graphics.html (getVectorFont).
