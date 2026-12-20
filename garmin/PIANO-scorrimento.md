# PIANO - Venu X1: liste fluide col dito "come Galaxy Watch 8" (20/12/2026, Claude capo) - APPROVATO 20/12 ("Si procedi")

## Obiettivo
Sul Venu X1 (touch, 2 tasti) tutte le liste dell'app scorrono seguendo il dito, con la spinta (inerzia) che
rallenta da sola, come le liste del Galaxy Watch 8 (ScalingLazyColumn). Un tocco su una voce la apre.
Sul Galaxy le pagine dell'allenamento si sfogliano una per volta: sul Venu restano così (swipe su/giù = pagina).

## Cosa si cambia (solo Venu X1, cioè `Grafica.rettangolare(...)`)
1. Menu iniziale (`HomeMenuView`): da "3 righe con la voce al centro" a lista verticale di 6 voci (titolo + sottotitolo),
   scorrimento continuo, tocco = apre la voce.
2. Impostazioni (`ImpostazioniView`): stessa lista; tocco = cambia Suono/Vibrazione.
3. Personalizzato e Tabata (`ConfigView`): lista delle regolazioni; tocco su una voce = la apre in modifica,
   in modifica si regola con swipe su/giù o con i pulsanti − / + sullo schermo; voce "Avvia" in fondo.
4. Riepilogo finale (`RiepilogoView`): scorre col dito se i dati non stanno in una pagina.
5. Liste native (`Menu2`: La mia scheda, menu pausa, esercizi, serie, menu rapido, Collega): sul Venu sono già
   liste di sistema col dito; si verifica solo nel simulatore che scorrano. Se no, si portano sulla lista nuova.
- Pezzo nuovo comune: `source/Scorrimento.mc` (posizione in px, trascinamento da `onDrag`, inerzia con un Timer
  che si ferma da solo, bordi senza sforare, voce toccata da `onTap`) + test `ScorrimentoTest.mc` sui calcoli.
- I tasti fisici continuano a funzionare (START sceglie, BACK torna).

## Cosa NON si cambia
- Forerunner 255/265/955/965/970/570: restano a tasti come oggi (anche quelli touch; si possono aggiungere dopo).
- Pagine dati dell'allenamento, motore, sincronizzazione, colori con significato, grafica già approvata delle pagine.

## Fasi e prova di fine
- S1 `Scorrimento.mc` + test dei calcoli: test PASS.
- S2 Menu iniziale + Impostazioni: build venux1 e fr255m senza errori; foto simulatore Venu a inizio, metà e fine lista.
- S3 Config (Personalizzato/Tabata) + Riepilogo + verifica Menu2: build, test, foto.
- S4 Prova al polso sul Venu X1 (cavo): l'utente prova a scorrere e toccare, foto.
Scrive Sonnet su contratto; il capo controlla il diff, rifà build e test, guarda le foto.

## Rischi
- Il simulatore Garmin non riproduce bene la spinta del dito: la fluidità vera si giudica solo al polso (S4).
- Il Venu X1 ridisegna a ~30 fotogrammi al secondo: fluido, ma non quanto il Galaxy.
- Tocco e trascinamento vanno distinti (un piccolo movimento non deve aprire la voce sbagliata).
- Test venux1 già con errori vecchi (8 su 47 al 18/12): si confronta con quelli, non si peggiora.

## Controlli
- Inerzia: parte dal rilascio del dito, il Timer si spegne da solo a velocità ~0 o all'uscita dalla schermata (onHide);
  se resta acceso consuma batteria: controllo nel codice + prova nel simulatore.
- Nessun automatismo nuovo fuori dall'app; si torna indietro con git.

## Decisioni dell'utente
- 20/12: "deve essere come il Galaxy Watch 8, fluido, in tutta l'applicazione, non solo nelle impostazioni".

## Stato
- 20/12: contratto-1 (S1+S2+S3) a Sonnet: consegne/2026-12-20-gymbuilder-scorrimento/contratto-1.md. Riepilogo NON scorre (sta in una pagina).
  Venu: START apre la voce al centro della lista. IN CORSO.

## Stato 20/12/2026 sera (capo)
- S1-S3 FATTE (Sonnet, contratto-1 + rapporto-1 in `Remoto\consegne\2026-12-20-gymbuilder-scorrimento`). Deviazione accettata:
  sul Venu `onSelect` ritorna false (il tocco va a `onTap`), START fisico gestito in `onKey(KEY_ENTER)` come in `AllenamentoDelegate`.
- Correzioni del capo: titolo/sottotitolo menu a 32%/78% (si toccavano), `PASSO_MS` 50 (33 era sotto il minimo del timer),
  tocco sotto la lista (y >= 88%) non apre voci nascoste. Build venux1/fr255m 0; test fr255m 60/60 (una corsa instabile con 2 errori, poi 60/60 due volte);
  venux1 53/60 con gli stessi 7 errori di HEAD.
- MANCA S4: prova al polso (scorrimento, inerzia, tocco, tasto START fisico). Nessun commit finché l'utente non conferma.

## Controlli
1. Chi fa partire lo scorrimento: il dito (onDrag); l'inerzia è un Timer che si ferma da solo (velocità < 0,5, bordo) e in `onHide`.
2. Chi verifica: test sui calcoli + foto simulatore; il comportamento reale lo verifica solo la prova al polso (S4, non ancora fatta).
3. Se fallisce: il timer al massimo continua finché la vista è aperta; `ferma()` alla chiusura. Errore visibile solo all'uso.
4. Spegnere: il ramo è solo dentro `Grafica.rettangolare`; tornare indietro = `git checkout` dei 3 file e togliere Scorrimento*.mc.
5. Tondi: codice non toccato (test fr255m PASS), ma non confrontato pixel per pixel con prima.
6. Casi scomodi: tocco subito dopo un trascinamento ignorato per 400 ms; START fisico non provato nel simulatore.
