# Piano - Venu X1: liste come "La mia scheda" (menu Garmin a schede blu) - 20/12/2026, OK UTENTE 20/12

## Obiettivo
Sul Venu X1 tutte le liste di scelta (menu iniziale, Impostazioni, Personalizzato, Tabata) devono essere uguali
a "La mia scheda": lista di sistema Garmin (WatchUi.Menu2) a schede blu, scorrimento e tocco gestiti dall'orologio.
Le schermate d'allenamento NON cambiano. Il Forerunner 255 NON cambia (resta il menu tondo a tasti).

## Cosa si costruisce
- `source/MenuVenu.mc` (nuovo): costruisce i Menu2 del Venu e i loro delegati.
  - Home: titolo "GymBuilder", 6 voci (titolo + sottotitolo, come oggi), id = indice voce.
  - Impostazioni: "Suono" / "Vibrazione", sottotitolo "Si'" / "No", il tocco alterna e aggiorna subito.
  - Personalizzato / Tabata: una voce per regolazione (sottotitolo = valore) + ultima voce "Avvia".
    Tocco su una regolazione -> si apre la schermata attuale con i cerchi - e + (ConfigView in modo "solo modifica");
    OK o Indietro -> torna alla lista con il valore aggiornato. "Avvia" -> parte l'allenamento come oggi.
- `GymBuilderApp.getInitialView`: sul rettangolare apre il Menu2 Home; sul tondo resta HomeMenuView.
- I sottotitoli della Home si aggiornano quando si torna da Impostazioni, Personalizzato, Tabata, Collega.

## Cosa NON si fa
- Nessun cambio a allenamento, Collega (schermata), Forerunner, dati salvati.
- La lista a scorrimento fatta a mano (Scorrimento.mc e i disegni lista Venu) resta nel codice ma non e' piu' usata
  dalle liste del Venu: da togliere in un secondo passo, dopo la prova al polso.

## Fasi e prove
- M1 (Sonnet, contratto `consegne/2026-12-20-gymbuilder-menu-venu/contratto.md`): codice. Prova: build venux1 e fr255m
  0 errori, test fr255m tutti PASSED, test venux1 senza nuovi errori rispetto a prima (53/60, 7 gia' presenti).
- M2 (capo): foto simulatore Venu di Home, Impostazioni, Personalizzato, Tabata, modifica valore. Confronto con la foto
  utente di "La mia scheda".
- M3 (capo): GymBuilder tolto e ricopiato sul Venu (anche per l'icona nuova), prova al polso dell'utente; commit e push.

## Rischi
- Menu2 non ha onShow: i sottotitoli si aggiornano con chiamate esplicite (MenuVenu.aggiornaHome/aggiornaConfig).
- Il simulatore non riproduce bene il tocco: prova vera al polso.

## Controlli
1. Parte quando l'utente apre GymBuilder sul Venu. 2. Verifica: capo con foto simulatore, utente al polso.
3. Se fallisce si vede subito (lista sbagliata o crash, registro CIQ_LOG). 4. Si torna indietro con git (file nuovo +
   poche righe in GymBuilderApp/ConfigViews). 5. Nessun automatismo nuovo. 6. Dati salvati invariati (stesso Archivio).
