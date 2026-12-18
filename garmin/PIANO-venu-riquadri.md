# PIANO - Pagine allenamento Venu X1 "stile Garmin" (18/12/2026, ok utente "Procedi con tutto")
Problema (foto utente 19:39): riquadri pieni, etichette lunghe che escono ("BATTITO MEDIO"), numeri di grandezze
diverse, cuore/fiamma disegnati a punti (sgranati, fiamma come goccia). Modello voluto: pagina dati nativa Garmin
(foto utente: fondo nero, nessun riquadro pieno, righe sottili sfumate ai lati come divisori, etichetta piccola
azzurrina sopra, valore grande bianco tutti della stessa altezza, cuore come icona accanto al numero).
Cosa si cambia: solo `garmin/source/VenuX1.mc` funzioni `campo`, `campi`, `calorie` + nuove icone bitmap per Venu.
Cosa NON si cambia: Forerunner/tondi, recupero, zone, Dove sono, riepilogo, motore, tasti; colori con significato.
Prova: build venux1 + fr255m (build=0, test-build=0), foto simulatore delle pagine campi e calorie.
Controlli: nessun automatismo nuovo; si torna indietro con git.
Stato 18/12 19:58: contratto 3 (Sonnet) verificato dal capo; build venux1/fr255m ok, test fr255m 47/47, venux1 40/47 (7 errori gia' presenti prima). Foto in consegne/2026-12-18-gymbuilder-protocollo/foto-venu-*.png.
Stato 18/12 20:50: contratto 4 (tutte le pagine Venu senza riquadri, icone bitmap, recupero con intestazione interna) verificato dal capo con foto-c4-*. Test venux1 39/47 (8 errori gia' presenti, verificato con stash).
