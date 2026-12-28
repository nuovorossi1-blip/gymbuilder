# PIANO - GymBuilder sull'orologio Wear OS (11/12/2026)

## Mappa 28/12/2026 - Pagine centrate e scritte mai tagliate (OK UTENTE 28/12, C1-C3 FATTE, C4 PUBBLICATA 28/12 (Galaxy 59948905 nel Test interno, 255 Music copiato e riletto), prova al polso OK dall'utente 28/12: FINITO; scelte finali: Zone non ristretta, righe da 138 passo 52)
**Richiesta utente 28/12:** "tutte le pagine non sono centrate, il recupero lo vedo tagliato; parti dal centro dell'orologio con la forma che ha". Orologi dell'utente: Galaxy Watch 8 44 mm (480x480) e Garmin 255 Music (non 255S).
**Gia' fatto (ok utente):** tolta la barra battito/massimo dalla pagina Battito, al suo posto una linea; Galaxy, Venu X1, Forerunner.
**Causa:** testata a cy 20-24, dove il cerchio e' piu' stretto di "RECUPERO 00:19"; contenuto ancorato in alto.
**Si fa:** 12 pagine Galaxy con le coordinate di `Remoto/consegne/2026-12-28-barra-battito/parere-neon.md` (sezione B); testata a 38-42, 50-58 con anello, 46 in Zone, 32 in Prossimo; larghezza massima presa dalla corda del cerchio con 8 unita' di margine; numeri della stessa grandezza. Zone: blocco un po' piu' stretto.
**Correzioni del capo al parere:** (1) Inserisci in pausa tiene le posizioni di oggi: il peso deve restare modificabile, Neon lo nascondeva. (2) `source-mip/SchermiMip.mc` (255 Music) USA le stesse coordinate 454: va corretto anche lui, Neon diceva di no.
**Non si fa:** calcoli, tasti, ordine pagine, colori; Venu X1 (rettangolare) resta com'e'.
**File:** Campi.kt, Recupero.kt, Riscaldamento.kt, DoveSono.kt, NonSeiQui.kt, Tela.kt e test; poi SchermiMip.mc/TelaMip.mc e test.
**Fasi e prova di fine:** C1 Galaxy: test nuovo (ogni riga dentro il cerchio, casi lunghi, pausa) e foto di tutte le pagine a 480x480 e 454. C2 255 Music: 156 test piu' il nuovo, foto nel simulatore. C3 rilettura Neon. C4 con ok utente: test interno Play per il Galaxy, cavo per il 255, prova al polso.
**Chi:** capo Opus, scrive Hydrogen (scelta utente), rilegge Neon.
**Controlli:** 1. nessun automatismo nuovo sull'orologio. 2. verificano il test, le foto e l'utente al polso. 3. una scritta fuori dal cerchio fa fallire il test. 4. si torna indietro con le copie in consegne e con git. 5. Galaxy e 255 uguali: regola scritta. 6. pausa, nomi lunghi, 1:12:48, schermi piccoli: nel test. Le Garmin da finire in sospeso (24 file) restano intatte.

## Aggiornamento 28/12/2026 - Garmin senza pagina Musica (OK UTENTE)
M4 annullata: GIU o START tenuti premuti aprono il lettore Garmin anche dentro GymBuilder. Via la pagina Musica dai Garmin e il codice Garmin dall'app telefono. Galaxy invariato. Prova di fine: 156 test per orologio, poi copia sul 255.

## Mappa 27/12/2026 - Forerunner 255 = stessa app del Galaxy Watch 8 (OK UTENTE 27/12 18:29, musica compresa; M1 IN CORSO)
**Richiesta utente 27/12:** l'app sul 255 deve essere identica a quella del Galaxy Watch 8. "Sul 255 non fare le sfumature, non serve": colori pieni. Supera "FR255 escluso" della mappa 22/12 notte 3.
**Si aggiunge al 255:** EMOM e AMRAP nel menu; Bicicletta, Corsa, Camminata (al chiuso/all'aperto; obiettivo nessuno, tempo, calorie, distanza, intervalli); interruttore "Avviso 3-2-1"; pagina "Oggi" (kcal di oggi e ultimo allenamento); pagina Musica.
**Menu nello stesso ordine del Galaxy:** La mia scheda, Libero, Personalizzato, Tabata, EMOM, AMRAP, Bicicletta, Corsa, Camminata; in fondo Collega e Impostazioni (sul 255 non si scorre di lato).
**Si toglie:** la sfumatura da scritta GYMBUILDER (GYM bianco, BUILDER oro pieno) e dalle due fiamme `tela_fiamma_31/35`.
**Differenze obbligate:** tasti al posto del tocco; 64 colori; niente copertina dell'album; "Collega" serve solo ai Garmin.
**Architettura:** logica cardio pura `Cardio.mc` copiata da `Cardio.kt` (limiti e passi uguali), schermate MIP in `source-mip`; registrazione Garmin con lo sport giusto e GPS solo all'aperto (permesso Positioning); risultato al server con attivita', distanza e obiettivo (`api/garmin.js`).
Musica: il 255 non puo' comandare il telefono da solo; serve il collegamento Connect IQ dentro l'app GymBuilder del telefono (riusa `MusicaListener`), quindi una NUOVA versione dell'app telefono. Fattibilita' da provare per prima in M4.
**Cosa NON si fa:** nessun cambio a calcoli, tasti di allenamento, Galaxy, Venu X1; niente Vercel.
**Fasi e prova di fine:** M0 tabella schermata per schermata Galaxy/255 con foto affiancate (emulatore e simulatore): ogni differenza trovata entra qui. M1 menu, EMOM, AMRAP, Avviso 3-2-1, colori pieni: test fr255m/fr255s/venux1 e foto.
M2 cardio: test di `CardioTest` riportati in Monkey C, seduta simulata con GPS, memoria. M3 "Oggi" e risultato cardio nello storico: test server, riavvio 3001 con ok utente. M4 musica: prova del collegamento, poi pagina e APK del telefono.
M5 copia sul 255 col cavo (impronta riletta), prova al polso, GitHub.
**Chi:** capo Opus, scrive Sonnet, rilegge Neon. Compilazioni Garmin una alla volta; il simulatore e' condiviso con `quadranti-255`.
**Rischi:** GPS e batteria; 255S con meno memoria (508 kB); distanza al chiuso stimata da Garmin; se il telefono chiude GymBuilder la musica non risponde.
**Controlli:** 1. tutto parte dal menu. 2. verificano test, foto affiancate e l'utente al polso. 3. senza GPS o telefono si vede "--", mai numeri inventati. 4. si spegne uscendo dalla pagina; il GPS si spegne a fine seduta. 5. Galaxy e 255 uguali: tabella e regola scritta, nessun controllo automatico. 6. seduta interrotta, telefono lontano, memoria piena: da provare in M2.

## Mappa 25/12/2026 - F9 vibrazione START breve; F10 "Avviso serie"
**F9 (FATTA):** a 3, 2 e 1 tre colpi uguali da 600 ms, poi un impulso solo da 250 ms, per lavoro e recupero e nel conto iniziale. Supera i colpi crescenti e il colpo finale da 1500 ms del 24/12. Galaxy 59940375 nel Test interno Play, 255 Music copiato (impronta identica); Venu X1 da copiare col cavo.
**F10 - Obiettivo:** se l'utente dimentica di segnare la serie, l'orologio lo avvisa e poi la segna da solo. Parole dell'utente: RECUPERO tra le serie, RIPOSO tra gli esercizi.
**Decisioni utente 25/12:** a 1:30 dall'inizio della serie due vibrazioni rapide da 250 ms; se entro 30 secondi non preme, la serie viene contata e parte il recupero. Attivabile e disattivabile nelle impostazioni, per vibrazione e suono insieme.
**Come:** logica pura `PromemoriaSerie` (Kotlin e Monkey C uguali) alimentata a ogni passo. Vale nelle serie a ripetizioni di schede e Libero; mai in esercizi a tempo, EMOM, AMRAP, cardio, recupero, riposo, pausa, cartello. Interruttore "Avviso serie", acceso di base; spento = ne' avviso ne' recupero automatico. Vibrazione e Suono generali restano rispettati.
**Scelta del capo, da dire all'utente:** sull'ULTIMA serie dell'intero allenamento solo l'avviso, mai il conto automatico: chiuderebbe e salverebbe l'allenamento da solo.
**Correzioni del capo:** per 5 secondi dopo il conto automatico il tocco in ritardo viene ignorato (saltava il recupero); esercizi senza recupero: solo avviso.
**Stato 25/12 16:30:** codice finito. Prove: Galaxy 257/257, Garmin 133/133 su venux1, fr255m, fr255s; serie dimenticata provata dal vivo su emulatore Galaxy e simulatore 255 Music. Copiato sul 255 Music. MANCANO: Galaxy nel Test interno (ok utente), Venu X1 col cavo, prova al polso.
**Nota prove:** compilare i test Garmin UNO ALLA VOLTA nella stessa cartella bin (due insieme si rovinano le risorse e resta il .prg vecchio: controllare 'build=0' e il numero di prove). La prova 'Durata/FIT passo 18' nel simulatore a volte fallisce, anche con la versione del 24/12.
**Cosa NON si fa:** telefono, server, Vercel, riavvio server 3001.
**Fasi:** 1 codice e test (Galaxy, Garmin); 2 controllo del capo, prove, foto delle impostazioni; 3 caricamento (Galaxy Test interno con ok utente, Garmin col cavo); 4 prova al polso.
**Rischi:** serie oltre 2 minuti contate in anticipo (si spegne l'avviso o si torna indietro con "Non sei qui").
**Controlli:** 1. parte dal motore a ogni passo della seduta. 2. test nei due linguaggi; la forza la sente solo l'utente. 3. un avviso mancato resta muto. 4. si spegne con "Avviso serie". 5. Galaxy e Garmin uguali solo per regola scritta. 6. orologio addormentato: prima sempre l'avviso, poi almeno 30 secondi; a Garmin fuori dall'app arriva una notifica.

## Mappa 24/12/2026 - F8: vibrazione 3-2-1 marcata, 3 minuti tra gli esercizi nella stima, tempo che scala
**Obiettivo:** sentire la fine del recupero al polso e avere un tempo obiettivo realistico per ogni scheda. Cartella: `Remoto/consegne/2026-12-24-gymbuilder-sfida-vibrazione`.
**Decisioni utente 24/12:** vibrazione marcata a 3, 2 e 1, ognuna piu' lunga, nel recupero e nel lavoro Tabata; stima della scheda + 3 minuti tra un esercizio e l'altro (attrezzo occupato, da montare o cercare); il MIGLIOR TEMPO vero continua a sostituire la stima; la prova Legs da 2:14 cancellata (copia nella cartella).
**A (via libera utente):** Garmin e Galaxy: 3 = 100% 400 ms, 2 = 100% 550 ms, 1 = 100% 700 ms, zero = 100% 1500 ms (prima il 3 non vibrava). Suoni invariati (solo Tabata a fine lavoro). `stimaDurataSec` in `src/lib/orologio.ts` e `api/garmin.js`: +180 s fra due esercizi consecutivi non a tempo.
**Stato 24/12 16:30:** A scritta e controllata dal capo (diff, telefono e server 556/556, Galaxy 242/242); non caricata su nessun orologio, server non riavviato, nessun commit. B: immagine `scala1.png` mandata, si aspetta la scelta A o B.
**Scelta utente 24/12 sera:** ne' A ne' B: resta grande il tempo trascorso, poi la barra e, in piccolo sotto o di fianco, il tempo che manca per chiudere. Vibrazione accesa sul Venu sia nell'app sia nell'orologio (confermato). Disegno `scala2.png` mandato. **DECISIONE FINALE utente 24/12: "va bene come oggi": la grafica della pagina Durata NON cambia, niente tempo che scala.** B annullata per intero: anche il calcolo della barra resta quello di oggi (numero di serie). Soglia di meta' stima per il miglior tempo: senza risposta, NON si fa.
**Stato 24/12 19:05:** Venu X1 (268364 byte) e 255 Music (456668 byte) COPIATI col cavo, impronta identica, un solo file per orologio; telefono e server 556/556; codice su GitHub. MANCANO, con ok utente: Galaxy nel Test interno Play e riavvio server 3001 (senza, i 3 minuti non arrivano agli orologi). Poi prova al polso.
**B (ANNULLATA dall'utente):** pagina Durata con il tempo che scala; barra e avanti/indietro pesati sul tempo di ogni serie, non sul numero di serie.
**C (dopo B):** prove, foto, copia sui Garmin, Galaxy nel test interno, riavvio server 3001, GitHub. Niente Vercel.
**Rischi:** se la vibrazione e' spenta sul Venu (app o sistema) non si sentira' neanche quella nuova; i minuti scritti nella scheda sul telefono usano un'altra formula (1 minuto a esercizio) e restano diversi.
**Controlli:** 1. parte dal motore della seduta e dal server alla sincronizzazione. 2. test nei tre linguaggi; la forza la sente solo l'utente. 3. una vibrazione mancata resta muta. 4. si spegne con Vibrazione e Avviso 3-2-1. 5. server e telefono uguali: lo controlla `garmin.test.ts`; Garmin e Galaxy uguali: solo regola scritta. 6. APERTO: una prova breve chiusa con tutte le serie puo' ridiventare miglior tempo; proposta da confermare: scartare i tempi sotto meta' della stima.

## Mappa 23/12/2026 sera - F7: pausa senza pulsanti, 4 pagine standard, freccetta tenue (OK UTENTE 23/12 "Piu' tenua e carica tutto")
**Obiettivo:** meno doppioni sulle schermate degli orologi. Disegni: `Remoto/consegne/2026-12-22-gymbuilder-grafica-neon/f7-pagine`; contratti `contratto-F7-*.md`; copia di prima `prima-F7`.
**Decisioni utente:** via +15 e SALTA dalla pausa (Galaxy, Venu), peso e battito piu' grandi; via la pagina ESERCIZIO/SERIE/RIPETIZIONI/PESO (pagine standard da 5 a 4, su telefono, server e orologi; chi aveva le 5 standard passa alle 4, le personalizzate restano); freccetta FISSA, senza INIZIA/FATTA, oro a meta' luminosita' con alone leggero (255: piena, senza alone); nomi su due righe piu' distanziati in "Dove sei"; sul Galaxy "+15 secondi" nella pagina comandi al posto di "Salta recupero" (si salta col doppio tocco o col tasto).
**Non si fa:** Vercel; calcoli, tasti e avvisi restano uguali.
**Stato 23/12 sera:** A, B e C FATTE. Prove: Galaxy 242/242, Garmin 124/124 su venux1, fr255m, fr255s, telefono e server 555/555; foto viste su tutti e quattro gli schermi, anche con nomi lunghi. Galaxy 59935053 nel Test interno Play; Venu X1 e 255 Music copiati col cavo, impronta identica (sul 255 il file vecchio va prima tolto: la copia non lo sovrascrive). Manca D, prova al polso.
**Chiusura del Venu nel simulatore ("Symbol Not Found"):** capita al primo avvio dopo che nel simulatore ha girato un altro orologio, anche con la versione vecchia (3 volte su 3 dopo un cambio, 0 su 6 senza). Sull'orologio vero non e' mai stata osservata.
**Fasi:** A codice + test; B foto accanto ai disegni; C Play Test interno, copia Garmin, server 3001, GitHub; D prova al polso.
**Controlli:** 1. le pagine migrano alla prima lettura; 2. lo verificano i test nei tre linguaggi; 3. se la migrazione fallisse resterebbe la pagina doppione, visibile a occhio; 4. si torna indietro con `prima-F7` o git; 5. che i tre elenchi restino uguali lo controlla `orologio.test.ts`; 6. telefono vecchio + orologio nuovo: migra l'orologio.

## Mappa 23/12/2026 - Schermate orologi: cartello, 3-2-1, punta, scritte centrate, sfida, 255 come il Galaxy (OK UTENTE 23/12 "fai tutto e carica quando hai finito"; F1-F5 FATTE; F6: Galaxy 59934533 nel Test interno 15:31 e Venu copiato 23/12 15:22; mancano 255 col cavo, riavvio server, prova al polso)
**Obiettivo:** portare su Galaxy Watch 8, Venu X1 e Forerunner 255 i disegni approvati, senza cambiare calcoli di calorie, battito, recuperi e tasti.
**Disegni e misure:** `Remoto/consegne/2026-12-22-gymbuilder-grafica-neon`: `anteprime21.py` (255), `22` (sfida), `23` (3-2-1), `26` (cartello MEDIA), `28` (Durata e Riscaldamento), `35` (triangolo), `38` (3-2-1 senza parole, sostituisce 23 e 36), `37` (sfida, recupero, battito, zone, nomi lunghi), `40` (elenco: versione B1).
**Decisioni utente:** Barlow ExtraBold SOLO sul nome nel cartello di inizio esercizio (eccezione a "mai grassetto"), misura MEDIA, 3 secondi; 3-2-1 a tutto schermo (carattere sottile, corona sul bordo che fa un giro al secondo) negli ultimi 3 s di recupero (si svuota: 3 giallo, 2 arancione, 1 rosso) e di lavoro Tabata (si riempie: sfumatura fino al blu; 255 tinte piene), SENZA parole INIZIA/PAUSA: solo numero e corona (scelta utente 23/12), mai al cambio esercizio dove il tempo sale; indicatore = triangolo INCLINATO verso il tasto, MOLTO PICCOLO (14 px, 255: 9), oro sfumato su AMOLED e pieno su MIP, parola piccola accanto (scartati freccia e verde); fiamma di Spettro; ATT e TOT; ora e scritte piccole piu' grandi, etichetta e numero centrati nel riquadro, su tutte le schermate; sfida: verde avanti, rosso indietro, tacca bianca = sfidante; ELENCO = percorso B1 a cinque tappe (scelta utente 23/12, `percorso40.png`): fatti con spunta, in corso oro con la serie, da fare vuoti; scorre con l'esercizio in corso visibile, nomi grandi e chiari.
**Intuitiva (richiesta utente 23/12):** un tasto solo manda sempre avanti (e' gia' cosi' nel codice); il triangolo sta sempre nello stesso posto e la parola accanto dice cosa fa (INIZIA, FATTA); percorso in `percorso30.png`, con triangolo del 35.
**Sfida:** obiettivo = durata stimata della scheda (recuperi compresi) la prima volta; poi il miglior tempo della stessa scheda con TUTTE le serie fatte. Lo calcola il telefono e lo manda con la scheda; lo sfidante avanza col tempo, l'utente con le serie. Pausa = fermi tutti e due. Senza obiettivo (allenamento libero, EMOM, AMRAP, cardio): barra di oggi.
**Non si fa ora:** pagine modificate dal telefono (perdono la grafica nuova), Vercel, altri Forerunner AMOLED.
**File:** Galaxy `NonSeiQui.kt`, `Campi.kt`, `Recupero.kt`, `Riscaldamento.kt`, `Tela.kt`, `Grafica.kt`, `Modello.kt`; Garmin `AllenamentoView.mc`, `VenuX1.mc`, `TelaVenu.mc`, `SessioneAllenamento.mc`, `Modello.mc`, `RiepilogoView.mc`, risorse `mip-260` e `mip-218`; server `api/garmin.js`; telefono `src/features/orologio`.
**Stato 23/12 14:45:** F1-F5 fatte su Galaxy, Venu X1, 255/255M/955 (260 px) e 255S (218 px). Prove: Galaxy 241/241; Garmin 124/124 su venux1, fr255m, fr255s; telefono e server 554/554. Memoria 255S 211 kB su 508. Codice MIP: `source-mip/TelaMip.mc`, `SchermiMip.mc`, `FontMip*.mc`; caratteri e icone da `tools/genera_tela_mip.py` e `genera_caratteri_venu.py`.
**Decisioni utente aggiunte 23/12:** scritta GYMBUILDER (GYM bianco, BUILDER oro sfumato, pieno sul MIP); voci del menu in maiuscolo, sottotitolo normale; tacca del battito: la zona si gonfia sotto la tacca e segue il battito (niente pallino); etichette dei dati grigie; parola BATTITO tolta dove c'e' il cuore (serie e battito) e spazio ridistribuito; RECUPERO azzurro al posto dell'ora nella pausa tra le serie; ogni modifica su TUTTI gli orologi, adattata a schermo e misura.
**Pausa tra le serie, 23/12 15:35:** misure riviste su richiesta utente (alto meno schiacciato, peso e battito sotto SERIE e RIPETIZIONI), controllate da Neon su foto vere: Venu, Galaxy e 255 "va bene"; 255S corretto dopo il suo secondo parere (cuore 307,360). Prove rifatte: Galaxy 241/241, Garmin 124/124 su venux1, fr255m, fr255s.
**Aperto:** chiusura del Venu all'avvio nel simulatore ("Symbol Not Found", 3 volte su circa 25 avvii, causa non trovata); fr255m, prima prova subito dopo il Venu: a volte il simulatore rifiuta l'avvio della registrazione (l'app ritenta a ogni tick).
**Fasi:** F1 disegni mancanti (Venu sfida; serie, recupero, battito, zone, elenco centrati; nomi lunghi) -> ok utente. F2 Galaxy: grafica + test + foto emulatore. F3 Venu: idem nel simulatore. F4 255/255M/955 (260 px) e 255S (218 px): grafica nuova, idem. F5 sfida: telefono, server, tre orologi, test. F6 copia col cavo, Galaxy nel test interno Play e riavvio server SOLO con ok utente; prova al polso; commit.
**Rischi:** memoria del 255 con caratteri e cifre grandi (si misura in F4 prima di tutto il resto); nomi lunghi nel cartello; il 3-2-1 non deve coprire tasti ne' ritardare le vibrazioni; molte modifiche precedenti non ancora in un commit: copia di prima per ogni fase.
**Controlli:** 1. cartello e 3-2-1 partono dal motore della seduta. 2. verificano test, foto affiancate ai disegni e poi l'utente al polso. 3. se l'obiettivo non arriva, barra di oggi e nessun avviso (da scrivere nel registro). 4. il 3-2-1 si spegne con l'interruttore Avviso 3-2-1; la sfida non ha interruttore. 5. due codici diversi (Galaxy e Garmin): che restino uguali lo garantisce solo una regola scritta. 6. riavvio in allenamento: obiettivo salvato con la seduta.


## Mappa 23/12/2026 08:59 - Galaxy: aggiornamento obbligatorio all'apertura (richiesta utente 23/12; OK UTENTE 23/12, anche a pubblicare nel test interno; F1-F3 FATTE: 214/214, emulatore ok, pubblicata 59933771; poi richiesta utente: Play Store aperto da solo appena si apre l'app (contratto 136, 217/217, 59933819 pubblicata 23/12 09:37; blocco di riserva dal giorno dopo, via principale = aggiornamento automatico del Play Store); restano F4 installazione dell'utente e F5 minima da alzare, prova al polso, commit)
**Obiettivo:** se sul Galaxy Watch 8 c'e' una versione vecchia, all'apertura compare solo "AGGIORNAMENTO" col pulsante che apre il Play Store; l'app non si usa finche' non e' aggiornata.
**Oggi:** la schermata esiste (`MainActivity.SchermataAggiornamento`) ma scatta solo se cambia il PROTOCOLLO col telefono (scelta 18/12). `/api/versione-minima` risponde (locale e Funnel) ma vale 0 e l'orologio non lo legge.
**Cosa si fa:** all'apertura e a ogni ritorno in primo piano l'orologio legge `orologio` da `/api/versione-minima` (via diretta, non dal telefono) e lo confronta col proprio versionCode. Confronto orologio-orologio: telefono e orologio con numeri diversi NON bloccano (la regola del 18/12 resta).
**Non si fa:** installazione senza tocco (Android non la permette); aggiornamento dentro l'app di Google (documentato solo per telefoni, tablet, ChromeOS); telefono, Garmin, grafica della schermata; push, Vercel, riavvio server.
**File:** `android/wear`: `AndroidManifest.xml` (permesso INTERNET), `Versione.kt`, `MainActivity.kt` (avvio dal telefono), `VersioneTest.kt`; indirizzo server in una sola costante (domani Vercel); `api/_versione-minima.json`; `REPLICA.md`.
**Regole:** mai durante un allenamento; senza rete o senza risposta (attesa max 4 s, in sottofondo) si parte; numero assente, 0 o non valido = nessun blocco.
**Fasi:** F1 codice + test (Sonnet su contratto, controllo del capo). F2 emulatore: minima alta = blocco, uguale = parte, senza rete = parte, allenamento in corso = continua. F3 pacchetto unico con le correzioni del 23/12 (sostituisce 59933021) nel test interno Play. F4 l'utente installa a mano quest'ultima volta; versione letta o confermata. F5 minima alzata, prova al polso, commit.
**Rischio:** minima alzata prima che il Play dell'orologio offra la versione = app bloccata senza aggiornamento. Quindi `-AlzaMinima` NON va usato alla compilazione: si alza dopo aver visto la versione disponibile.
**Controlli:** 1. parte all'apertura e al rientro. 2. verificano test ed emulatore; al polso l'utente. 3. server spento = nessun blocco e nessun avviso (muto, scritto nel registro dell'app). 4. si spegne mettendo `orologio` a 0, senza riavviare il server; resta il blocco per protocollo. 5. alzare la minima a ogni pubblicazione e' una regola scritta, non automatica. 6. PC spento = nessun blocco; modalita' aereo lo aggira.

## Mappa 22/12/2026 notte 3 - Venu X1 = stessa app del Galaxy (richiesta utente; OK UTENTE 22/12; F0 FATTA 23/12 (Galaxy 59932665 installato); F1: +15/SALTA e avviso 3-2-1 fatti, correzione e scorrimento in corso; F3b EMOM/AMRAP FATTO nel codice su Galaxy e Venu (23/12), scorrimento Venu FATTO nel simulatore; manca prova al polso)
**Obiettivo:** Venu X1 e Galaxy Watch 8 con le stesse schermate, funzioni, font e colori; cambia solo la misura. Modello = Galaxy. FR255 (MIP) escluso: non deve cambiare.
**Mancano sul Venu:** pulsanti +15/SALTA nel recupero; tocco sui numeri per correggere l'ultima serie (schermata ripetizioni/peso); attivita' cardio nel menu iniziale (HIIT NO: utente 22/12, doppione di Tabata; proposta: togliere HIIT dal Galaxy, resta Tabata);
interruttore Avviso 3-2-1; Impostazioni e comandi (pausa) come pagine laterali con scorrimento; conferma prima di Termina/Annulla da confrontare; menu e regolazioni con grafica Galaxy;
campi personalizzati, "Nuovo esercizio", riepilogo finale nello stile nuovo; scorrimento che segue il dito.
**Non replicabile da qui:** pagina Musica (Toybox.Media solo per app "Audio Content Provider"): resta il comando musica di Garmin. "Collega" resta solo sul Venu.
**Fasi:** F0 Galaxy, pagina tra esercizi a tutto schermo (cambio18-galaxy.png). F1 Venu allenamento: +15/SALTA (recupero18-venu.png), correzione serie, avviso 3-2-1, prova ViewLoop. F2 immagini di menu, impostazioni, pausa,
regolazioni, campi, cartello, riepilogo accanto al Galaxy -> ok utente -> codice. F3 cardio sul Venu; via HIIT dal Galaxy (in F0). F3b EMOM e AMRAP su Galaxy e Venu (richiesta utente 22/12; immagini emom19.png, amrap19.png in attesa di ok). F4 copia col cavo, prova al polso, commit e push. Ogni fase: test venux1 + fr255m + Galaxy e foto affiancate.
**Rischi:** tocchi singoli sul Venu gia' causa di serie segnate per sbaglio (solo aree precise, mai swipe); memoria; ViewLoop forse non segue il dito: si giudica al polso.
**Controlli:** due codici in due linguaggi: una correzione non passa da sola dall'uno all'altro. Lo garantisce solo una regola scritta + tabella di confronto + foto affiancate, nessun controllo automatico.

## Mappa 22/12/2026 notte 2 - avvisi di fine recupero forti (richiesta utente 22/12; F1-F2 FATTE, 255 copiato; Venu e Galaxy da installare)
**Obiettivo:** ultimi 3 secondi (scelta utente, non 5) con colpi sempre piu' forti; allo 0 vibrazione massima e lunga + suono forte, anche a schermo spento o con altro aperto. Garmin e Galaxy.
Contratti `consegne/2026-12-22-gymbuilder-grafica-neon/contratto-19-*.md`; copia di prima `prima-19`.
**Fasi:** F1 codice + test; F2 prova in emulatore/simulatore; F3 copia 255 e Venu, Galaxy su Play solo con ok utente; F4 prova al polso, commit.
**Controlli:** parte dal motore a ogni tick; si spegne con Vibrazione (e Suono su Garmin); Garmin fuori dall'app nega vibrazione e suono diretti: solo notifiche ripetute, la cui forza la decide l'orologio;
se il Garmin sospende l'app resta muto; Forerunner: forza fissa, cresce la durata; Galaxy: volume sveglia alzato per ~2 s e ripristinato.

## Mappa 22/12/2026 notte - RECUPERO azzurro e timer di pausa tra esercizi (OK UTENTE 22/12; F1-F2 FATTE, F3 Galaxy su Play 59932329, 255 copiato, Venu da copiare; F4 aperta)
**Obiettivo:** RECUPERO in azzurro, grande come il nome esercizio; tra due esercizi il tempo di pausa che SALE dall'ultima serie (annulla la scelta "senza timer").
Venu X1, Galaxy, tondi Garmin. Disegni: `consegne/2026-12-22-gymbuilder-grafica-neon/pausa17-*.png`; contratti `contratto-18-*.md`; copia di prima `prima-18`.
**Fasi:** F1 codice + test; F2 foto accanto ai disegni; F3 Galaxy nel test interno Play (ok utente), Venu col cavo insieme al contratto 121; F4 prova al polso, commit.
**Controlli:** il tempo lo misura il motore gia' esistente (si ferma in pausa); non vibra e non avvia nulla; se si blocca lo vede solo l'utente.

## Mappa 22/12/2026 sera - Venu X1: blocco temporaneo, recupero fuori dall'app, errori di stato (richiesta utente: "analizza con Neon e correggeteli"; F1 e F2 FATTE 22/12 20:46: test 76/76 venux1 e fr255m; simulatore: notifiche fuori app, rientro e chiusura ok; mancano F3 copia sul Venu + prova al polso, F4 commit)
**Obiettivo:** niente blocchi in allenamento; avviso di fine recupero anche guardando altro; nessuna seduta persa.
**Cause:** registro di prova del 21/12 che scrive su file a ogni movimento del dito (sospetto principale, da confermare al polso); caratteri
caricati durante il disegno; app inattiva = vibrazioni negate da Garmin (documentazione AppBase/Core Topics); altri errori di stato.
**Contratto e file:** `consegne/2026-12-11-swarm-orologio-gymbuilder-prova-grafica-neon-71948392/contratto-121-blocco-venu.md` (copia di prima: `prima-blocco-venu`).
**Fasi:** F1 codice + test venux1 e fr255m; F2 prova nel simulatore (uscita/rientro, menu a fine giro); F3 copia sul Venu e prova al polso; F4 commit.
**Non si fa:** calcoli di zone e calorie, grafica, scritta RECUPERO (attende ok utente).
**Controlli:** 1. gli avvisi li avvia il timer della seduta. 2. li verificano test e simulatore; la vibrazione della notifica solo l'utente al polso.
3. se il Venu sospende il timer fuori dall'app l'avviso NON parte e resta muto. 4. si spegne con Vibrazione: No. 5. scrive Sonnet, controlla Opus
(regola scritta). 6. chiusura dal sistema: la seduta si salva; spegnimento improvviso: si perde.

## Mappa 22/12/2026 - Nuovo stile delle schermate di allenamento (OK UTENTE 22/12 sera; F1, F2 e F3 FATTE; F4: Venu copiato, Galaxy PUBBLICATO 22/12 19:30 nel Test interno Play con ok utente (orologio 59932135, telefono 59932134); manca la prova al polso, poi F5)
**Obiettivo:** portare su Galaxy Watch 8 (`android/wear`) e Venu X1 (`garmin`) le schermate disegnate in
`Remoto/consegne/2026-12-22-gymbuilder-grafica-neon` (decisioni in `CAPO.md`, misure nei `contratto-anteprime-*.md`).
Stile e mappa approvati dall'utente il 22/12 sera.
**Disegni validi (i piu' recenti vincono):** serie e pausa `nome-*.png`; prossimo esercizio `nome13A-due.png`; zone
`zone-percento.png`; battito e totali `finale-*.png`; riscaldamento, elenco, a tempo `ultime-*.png`.
**Decisioni gia' prese:** Rajdhani Medium (mai grassetto); fondo nero; nome esercizio importante, peso secondario;
anello SOLO nel recupero tra due serie e nel lavoro a tempo, mai al cambio esercizio; % in ogni zona; prossimo
esercizio col solo nome arancione; freccia INIZIA verso il tasto; vibrazioni 5-4-3-2-1 e poi partenza; vibrazione
diversa, una volta, quando finisce l'esercizio.
**Cosa NON si fa:** calcoli (calorie, battito, zone), durata dei recuperi, storico, funzioni dei tasti, telefono,
Forerunner 255/955 (grafica e vibrazioni restano come ora), Play Store, Vercel.
**File previsti**
- Galaxy: `res/font/rajdhani_medium.ttf` + licenza; `Grafica.kt`, `Campi.kt`, `Recupero.kt`, `Riscaldamento.kt`, `DoveSono.kt`,
  `MainActivity.kt` (solo aspetto); `AllenamentoService.kt` (vibrazioni).
- Venu: `resources-venux1/fonts` (Rajdhani in bitmap, generato da script) e riga in `monkey.jungle`; `VenuX1.mc`;
  `Avvisi.mc`, `SessioneAllenamento.mc`, `MotoreSequenza.mc` (vibrazioni, solo Venu).
**Fasi e prova di fine**
- F1 Vibrazioni: test nuovi (5-4-3-2-1 una volta ciascuna; cambio esercizio una volta; recupero o lavoro di 5 s o meno).
- F2 Galaxy, tutte le schermate: test gradle + build + foto emulatore 454 e 384 px accanto ai disegni.
- F3 Venu, tutte le schermate: build venux1 e fr255m, test Monkey C, memoria entro il limite, foto simulatore accanto ai disegni.
- F4 Copia sui due orologi (Galaxy via Wi-Fi/adb, Venu via cavo): versione letta dall'orologio, poi prova al polso dell'utente.
- F5 Commit e push dopo le prove.
**Rischi:** memoria dei caratteri sul Venu; nomi lunghi; i test venux1 che fallivano gia' prima (8 su 65) vanno
confrontati prima/dopo; posizione della freccia Galaxy stimata, da provare al polso.
**Deciso 22/12:** Galaxy al polso sinistro con i tasti verso il gomito: freccia in alto a sinistra.
**Controlli**
1. Chi parte: le vibrazioni le avvia il timer dell'allenamento gia' esistente. 2. Chi verifica: test e foto; l'intensita' al polso la
sente solo l'utente. 3. Se fallisce: una vibrazione mancata resta muta, nessun avviso automatico. 4. Si spegne: impostazioni
Vibrazione (tutte) e, sul Galaxy, Conto alla rovescia (solo i tic). 5. Scrive Sonnet su contratto, controlla Opus: regola scritta, non
automatica. 6. Casi scomodi: pausa durante il conto, recupero saltato o allungato, schermo spento, nome lungo, battito assente.

## Mappa 17/12/2026 - "Non sei qui?" nella pausa, riposo tra esercizi che scorre, cartello, ora in alto, diretta completa (OK UTENTE 17/12 13:50)
Richiesta utente 17/12 (chat 41713619 + ripresa). Vale per Galaxy (Wear OS, `android/wear`), Garmin FR255 (`garmin/`) e
pagina diretta del telefono (`src/pages/OrologioDiretta.tsx`).
**Cause verificate nel codice**
1. Nessun "vai a esercizio/serie" sugli orologi: Galaxy `Sequenza.kt` sa solo avanzare; "Dove sono" (`DoveSono.kt`) si legge
   e basta. Garmin `MotoreSequenza.mc` ha solo "salta esercizio". Il telefono ha "Non sei qui?" (`Runner.tsx` ~749).
2. Tra un esercizio e l'altro in una scheda la fase e' RECUPERO a conto alla rovescia come tra due serie.
3. Nessun cartello all'inizio di un esercizio nuovo (solo "TOCCA A TE" 2 s a ogni serie).
4. Diretta del telefono: una sola schermata fissa, senza statistiche ne' "Non sei qui?".
**Decisioni dell'utente (17/12)**
- A. "Non sei qui?" SOLO nel menu della PAUSA sull'orologio: Riprendi / Non sei qui? / Termina e salva / Annulla (Galaxy
  tocco; Garmin menu di START coi tasti). Elenco esercizi (spunta sui finiti) -> serie (spunta sulle fatte) -> si riparte da
  li' togliendo la pausa. Serie registrate restano; saltate restano da fare.
- B. Riposo TRA ESERCIZI (dopo l'ultima serie di un esercizio, scheda normale): tempo che SALE dalla fine dell'ultima serie,
  NIENTE conto alla rovescia, niente fine automatica, niente vibrazioni 3-2-1. Doppio tocco / tasto = esercizio dopo.
  Schermata (esempio 3 approvato, dall'alto): ora piccola grigia; "RIPOSO TRA ESERCIZI" piccolo grigio; tempo che sale
  (numero grande bianco); "PROSSIMO" piccolo grigio; NOME in oro maiuscolo Barlow (poco piu' grande del testo normale);
  "Serie 1 di 4 · 80 kg"; "durata · kcal ATTIVE" (kcal arancioni); battito rosso in fondo. Scorrendo: le pagine dati di
  sempre (battito medio/max, kcal totali, zone...).
- Recupero tra due serie dello stesso esercizio: invariato (conto alla rovescia, +15 s, Salta).
- C. Cartello del nuovo esercizio: 3 s "ESERCIZIO N DI M" + nome, poi parte la serie 1; un tocco lo chiude SENZA segnare
  una serie. Non compare tra serie dello stesso esercizio.
- E. Ora piccola in alto su tutte le schermate dell'allenamento (serie, recupero, riposo).
- D. Telefono, diretta (solo Galaxy): in alto la fase (con lo stesso riposo tra esercizi e link "Non sei qui?" che manda
  "vai a esercizio X serie Y"); sotto statistiche: durata, battito attuale/medio/max + zone, kcal attive e totali, esercizi
  e serie mancanti; in fondo i comandi.
- F. Prova al polso: 5 min a schermo spento, registro senza buchi di battito/kcal.
- RIMANDATO: schermo sempre acceso a luminosita' bassa (se ne parla dopo).
**Cosa NON si fa:** niente cambi a calcoli (calorie, battito, zone), tempi del recupero tra serie, storico. Garmin non va in
diretta col telefono (decisione 13/12).
**File previsti**
- Galaxy: `Sequenza.kt` (vaiA, riposo tra esercizi che sale), `AllenamentoService.kt` (comando VaiA anche dal telefono),
  `MainActivity.kt`/menu pausa (scelta), `Recupero.kt` (schermata riposo), cartello, ora in alto; test in `src/test`.
- Garmin: `MotoreSequenza.mc` (+ test), `AllenamentoView.mc`/`ConfigViews.mc` (menu, cartello), `Pagine.mc`.
- Telefono: `OrologioDiretta.tsx`, `OrologioPlugin.java` (comando con 2 numeri), test vitest.
**Fasi e prova di fine**
- F1 Galaxy A+B+C+E: gradle test + build; foto emulatore 454 e 384 px; poi Watch 8 vero (+ prova F).
- F2 Garmin A+B+C+E: build fr255m + test Monkey C; foto simulatore; copia sul 255 via cavo.
- F3 Telefono D: vitest + tsc + build; prova adb telefono+Watch 8 ("Non sei qui?" dal telefono entro ~2 s).
- F4 Pubblicazione: Play test interno (solo "Io") dopo ok utente; commit e push.
**Stato (17/12 ore 15:00):**
- F1 Galaxy FATTO su emulatore: `Sequenza.kt` (riposoScheda, serie segnate, prossima da fare, vaiA), `AllenamentoService.kt`
  (Comando.VaiA/ChiudiCartello, LogicaCartello, giro a tempo fermo durante il cartello, stato con serieSegnate/cartello),
  `NonSeiQui.kt` (scelta e cartello), `MainActivity.kt` (voce nel menu pausa), `Recupero.kt` (riposo come esempio 3, ora),
  `Campi.kt`/`Riscaldamento.kt`/`Grafica.kt` (ora in alto). Prove: gradle 180 test 0 falliti (nuovo `NonSeiQuiTest`),
  assembleDebug ok, foto emulatore 454 px di riscaldamento, cartello, recupero, riposo, menu pausa, elenco, serie, salto.
  DA FARE: foto 384 px e prova sul Watch 8 vero (+ prova F schermo spento).
- F2 Garmin FATTO su simulatore fr255m: `MotoreSequenza.mc` (stessa logica; "Salta esercizio" segna le serie come chiuse),
  `SessioneAllenamento.mc` (cartello 3 s, vaiA), `AllenamentoView.mc` (pagina riposo, cartello, menu Non sei qui? ->
  esercizi -> serie). Prove: build + test-build 0 errori, 47 test Monkey C PASS (2 nuovi), foto simulatore di cartello,
  riposo, menu pausa, elenco esercizi, serie, salto. Script: `garmin/bin/c17-build.sh`, `c17-test.sh`, `c17-sim.sh`.
  L'ora in alto c'era gia' su tutte le pagine. DA FARE: copia sul 255 vero via cavo. Venu X1 FATTO 17/12 ore 14:46 in
  `VenuX1.mc` (cartello() e riposoTraEsercizi(), testoCon) e `AllenamentoView.testoSerieCarico` pubblico; riposo tondo
  ora mostra le kcal ATTIVE (decisione utente). Prove: build venux1 e fr255m 0 errori, test fr255m 47/47, test venux1
  40 PASS + 7 ERROR gia' noti (test di geometria per schermi tondi eseguiti col font del Venu, non toccano le parti nuove),
  foto simulatore venux1: cartello, riposo, esercizio 2. Script c17-* ora accettano DEV=<modello>.
- F3 Telefono FATTO nel codice: `OrologioDiretta.tsx` (riposo, link Non sei qui? con elenco, media/max, zone, mancanti,
  "ESERCIZIO N DI M"), `features/orologio/mancanti.ts` (+ test), `native/orologio.ts`, `OrologioPlugin.java` (indice/serie),
  `Diretta.kt` (statistiche, esercizi, VAI_A). Prove: vitest 542 ok, build ok, eslint ok, :app:assembleDebug ok, foto 412 px
  con dati di prova. DA FARE: prova vera telefono + Watch 8 ("Non sei qui?" dal telefono entro ~2 s).
- F4 Play (ok utente 17/12 "1 e 2 procedi"): PUBBLICATO nel Test interno (solo "Io") alle 14:07-14:09: telefono 59917084
  (track 4700172281835272458), orologio 59917085 (track Solo Wear OS 4698475402204381998). Avvisi soliti (deoffuscamento),
  nessun errore. Commit/push: dopo la prova sui dispositivi veri. Garmin: copia via cavo quando l'utente lo collega.
**Rischi:** 32 file modificati da sessioni precedenti non salvati su git: non si toccano senza leggerli, si salvano insieme
dopo le prove; telefono vecchio + orologio nuovo: comando nuovo ignorato senza rompere; Garmin con poca memoria.
**Controlli (avvocato del diavolo):** chi parte: l'utente (tocco/tasto/menu) o il passaggio a un esercizio nuovo; chi
verifica: test automatici sul motore + foto + prova al polso; comando dal telefono non arrivato: errore sul telefono,
orologio fermo dov'e'; riposo che sale senza fine: se l'utente lo dimentica il tempo continua (voluto), l'allenamento resta
aperto come oggi; tocco sul cartello non segna serie; niente attivita' automatiche nuove; vale per tutti gli LLM solo come codice.

## Mappa 11/12/2026 ore 21:30: settimana del coach sull'orologio + versione Google Play privata (OK UTENTE 21:30: tutto; doppioni in Libreria NON si toccano, li cancella lui)
Richiesta utente: sul telefono e sull'orologio devono esserci gli allenamenti veri della settimana del coach (Push A lun,
Pull A mar, Legs mer, Push B gio, Pull B ven), avviabili da tutti e due; via le prove. Chiave di firma + pacchetto Play
per telefono e orologio; prove sul telefono e sull'orologio veri; Neon aiuta su grafica e bug.
Decisione utente (vincolante): GymBuilder su Google Play SOLO in "Test interno", elenco tester "Io" (solo i 2 Gmail
dell'utente). MAI produzione, test aperto/chiuso o altri tester senza richiesta esplicita. Account Play Console:
smaugdrago (ID 8206365068470662625), app GymBuilder id 4974142269897639036, pacchetto app.gymbuilder.mobile, gratuita.
Stato dati (letto 11/12): piano coach ATTIVO 04/11 (coach_plans, rotazione Push A -> Pull A -> Legs -> Push B -> Pull B,
next_index 2 = Legs). In Libreria 17+ schede: le 5 preferite (Push A, Pull A, Legs Mia, Push B 24/09 18:27, Pull B) +
doppioni (3 Push B non preferite, vecchie "Lunedi' - Spinta/Tirata..."). Oggi "Manda all'orologio" manda TUTTA la Libreria.
Le prove ("Gambe (prova)", liberi di prova) stanno solo nella memoria dell'orologio.
Fasi (ognuna con la sua prova):
- S1 Schede giuste: "Manda all'orologio" manda le 5 sedute del piano coach attivo, nell'ordine della rotazione, con
  la prossima in evidenza; invio automatico quando il piano cambia o all'apertura dell'app. L'orologio sostituisce
  l'elenco (via le prove), tiene i liberi salvati dall'utente. Prova: vitest + elenco sull'orologio vero = 5 sedute.
- S2 Avvio da tutti e due: dal telefono "Avvia sull'orologio" sulla prossima seduta; dall'orologio tocco sulla seduta.
  Il risultato va nello storico una volta sola e fa avanzare la rotazione (next_index). Prova: seduta breve vera.
- S3 Pulizia Libreria (SOLO con ok utente): cancellare i doppioni non preferiti. Senza ok: non si cancella nulla.
- K1 Chiave di caricamento: keytool (JDK 21) -> %LOCALAPPDATA%\gymbuilder-firma\upload.jks (fuori da git), password
  nella variabile utente GYMBUILDER_UPLOAD_PASS; Play App Signing (Google tiene la chiave dell'app; la chiave di
  caricamento persa si sostituisce dalla Console). Prova: keytool -list.
- K2 Versione Play: build "play" senza aggiornamento da GitHub; AAB telefono + AAB orologio (stesso pacchetto, versionCode
  diversi). Prova: bundletool/jarsigner verify + build CI ancora verde.
- K3 Caricamento nel Test interno (profilo Edge dedicato %LOCALAPPDATA%\play-console-edge, porta 9360) + Wear OS nei
  formati. CHIEDERE OK prima di "Avvia release". Prova: link di adesione funziona col Gmail dell'utente.
- T1 Prove sui dispositivi veri (telefono OPPO + Watch 8, debug acceso dall'utente) e foto di tutte le schermate;
  N1 Neon (swarm.cmd) rilegge foto e codice; si correggono solo i difetti che l'utente approva.
Rischi: passaggio alla versione Play = disinstallare l'app attuale (firma diversa), dati online restano; prima approvazione
Google della release interna puo' richiedere ore; debug wireless consuma batteria (spegnerlo a fine prove).
Controlli: chi lancia l'invio schede = apertura app/cambio piano (codice); chi verifica = test + conferma dell'orologio
(numero schede ricevute mostrato sul telefono); se fallisce = messaggio sul telefono, niente silenzio. La regola "mai
pubblico" e' scritta (qui, REPLICA.md, memoria Claude): nessun blocco automatico, un LLM la rispetta per regola.
- N1 FATTO 21:50 (Neon giro 4, risposta: consegne/2026-12-11-swarm-orologio-gymbuilder-prova-grafica-neon-71948392/incarichi/4-neon/
  risposta.md; foto in g4/). Verificati dal capo nel codice: servizio che si chiude senza startForeground (crash possibile),
  tasto laterale = "Serie fatta" anche su musica/conferme, notifica id 7 doppia. Visti nelle foto: musica che esce dal
  bordo a 384 px, riga "Riposo" delle zone tagliata dal cerchio, testi della home morsi dalla curva.
- F-WEAR (dopo ok utente): grafica che si adatta allo schermo (tondo 384-480 px e quadrato: misure in proporzione, margini
  per lo schermo tondo, tasti >= 48 dp) + correzioni di logica sopra + battito che scade senza contatto, ticker fermo in
  pausa. Prova: foto su emulatore 384, 454 e quadrato + Watch 8 vero; test verdi; Neon riguarda le foto finali.
- G-STILE (richiesta utente 21:35, vincolante): grafica dell'allenamento sull'orologio "molto vicina" alle 3 foto dello
  schermo allenamento di Samsung Health sul Watch 8 (foto in consegne/2026-12-11-swarm-orologio-gymbuilder-prova-grafica-neon-71948392/g5/rif-*.jpg):
  (1) pagina dati: arco sottile lungo il bordo sinistro/destro, ora in alto, numero grande in alto (durata), sotto due
  riquadri affiancati con bordo arrotondato (etichetta + numero), in basso cuore + battito con l'arco delle 5 zone colorate
  a segmenti lungo il bordo inferiore; (2) pagina battito: arco delle zone a segmenti sul bordo sinistro, battito enorme al
  centro, riquadri a destra (FC media, FC max); (3) comandi: 4 pulsanti tondi grandi in griglia 2x2 con etichetta sotto
  (Nuovo/+ , Pausa, Impostaz., Fine rosso), ora in alto. COLORI: restano quelli di GymBuilder. Testi nostri; le scritte si
  rimpiccioliscono/allargano coi riquadri. Si rifa' a modo nostro la disposizione, nessuna risorsa grafica copiata.
  Prova: foto a 384 e 454 px + Watch 8, confronto affiancato con le foto di riferimento, Neon riguarda.
- AVANZAMENTO 21:50: S1 FATTO e provato (telefono vero: impronta bd3e4729..:8:2:5 = 5 sedute mandate, Legs prima;
  src/features/orologio/settimana.ts + test, Home invia da sola, pagina Orologio "Manda la settimana"). K1 FATTO (upload.jks,
  alias upload, variabile GYMBUILDER_UPLOAD_PASS). F-WEAR codice fatto (musica/zone/liste proporzionali, tasti 48 dp,
  chiudiSubito nel servizio, tasto laterale solo sui dati, battito scade dopo 15 s, ticker 1 Hz in pausa, notifica 8).
  G-STILE prima versione (pagine dati con riquadri, ora in alto, archi sul bordo e zone a segmenti; comandi 2x2 tondi).
  K2 in corso: scripts/play-bundle.ps1 (versionCode = minuti*2, orologio +1); updater GitHub spento se installer = Play.
  Incidente 21:25: npm run build senza VITE_ -> app vuota ~4 min; corretto con scripts/build-locale.ps1.
- AVANZAMENTO 22:00: G-STILE giro 2 con le misure di Neon (giro 5: incarichi/5-neon/risposta.md) + numeri del battito
  BIANCHI e cuore rosso (richiesta utente 21:55); foto finali in g11/ (454 e 384 px, nulla tagliato). K2 FATTO:
  dist-play/gymbuilder-telefono-59900738.aab e -orologio-59900739.aab (firma CN=GymBuilder verificata). K3: in Play Console
  bozze salvate nel Test interno (telefono: track 4700172281835272458; "Solo Wear OS": track 4698475402204381998, fattore di
  forma Wear OS aggiunto, tester "Io" su entrambi). Anteprima orologio: solo 2 avvisi (niente file di deoffuscamento /
  simboli nativi), nessun errore. MANCA: ok utente per "Salva e pubblica" (solo tester "Io"), poi disinstallare le versioni
  attuali e installare da Play; prova sul Watch 8 vero della nuova grafica.
- 22:10 DECISIONE UTENTE: G-STILE "tondo" (riquadri arrotondati, comandi 2x2 tondi, arco grigio, ora in alto) BOCCIATO:
  "era piu' bella prima, stile Garmin". Rimessi: divisione a linee sottili, numeri uguali nella pagina, comandi in colonna.
  Tenuti: scritte che non si tagliano (margini proporzionali, spazio etichette), zone del battito AD ARCO in basso,
  numeri del battito bianchi + cuore rosso. Foto: g13/. Le bozze Play (59900738/39) hanno la grafica bocciata:
  vanno RICARICATE con un nuovo play-bundle prima di pubblicare.
- 22:40 PUBBLICATO nel Test interno (solo tester "Io"): orologio 59900783 (track Solo Wear OS 4698475402204381998),
  telefono 59900828 (track 4700172281835272458). Da ora codice scritto da Neon (contratti 6-8): correzioni sensori/annulla/
  omonimi/schermi piccoli; minSdk 23->24 e target/compile 35->36 (richiesti da Play); Indietro con OnBackPressedCallback.
  Link iscrizione: https://play.google.com/apps/internaltest/4700172281835272458. Versioni di debug disinstallate da
  telefono e Watch 8. DA FARE: iscrizione+installazione da Play, login, prova Indietro (target 36) e allenamento sul Watch 8.
  NOTA: ogni pacchetto nuovo deve avere numero di versione > dell'ultimo pubblicato (play-bundle lo calcola dall'ora).
- 12/12 01:01 GIRO 9 (Neon, contratto-neon-9): avvio dal telefono senza blocco di 15 s (esecutori separati), musica dal
  polso con aggiornamento immediato e nodo ricordato, home e pagine dell'orologio dentro lo schermo tondo anche a testo 1.3
  (causa del "dopo il doppio tocco torna normale": riga di riscaldamento dentro la colonna dati). Verifica del capo: build,
  38/38 test :wear, tsc 0 errori, 472/472 test pagina, foto g15 controllate. PUBBLICATO nel Test interno (solo "Io"):
  orologio 59901115, telefono 59901114. DA FARE: aggiornare da Play su telefono e Watch 8 e provare velocita' e grafica.
  Solo segnalati da Neon: ingrandimento accessibilita' del Watch 8, VerticalPager oltre l'ultima pagina, Archivio per istanza.
Traccia per altri LLM: REPLICA.md sezione "Google Play" (come firmare, caricare, dove sta il profilo Edge, cosa chiedere).

## Aggiornamento 11/12 sera: prova sui dispositivi veri e nuove richieste (OK utente 19:00, IN CORSO)
Avanzamento 19:20: G1 registro battito `files/sensori.csv` + scarto letture inaffidabili; 2 min fermo = 62-82 bpm
(tutte ACCURACY_HIGH, uguali alla misura di confronto); letture 120-137 anch'esse ACCURACY_HIGH mentre l'utente usava
il telefono (ipotesi: polso in movimento) -> prova con Samsung Health in corso. Corretto: allenamento rimasto aperto
nei sensori (calorie da 37 dopo 4 s). G2 fatto (comandi | dati verticali + ghiera | musica, niente swipe-dismiss).
G3 parziale (scala unica, Manrope peso 600, consigli Neon giro 1) -> Neon giro 2 in corso. G4 scritto: tasti
multimediali dal telefono, stato ok; manca prova con brano. G5 da fare.
19:35: battito VERIFICATO (19:11-19:14 fermo = 57-72 bpm; 118-136 solo mentre l'utente scriveva al telefono).
Calorie: il Samsung in modalita' pesi conta ~6 kcal/min anche a 71 bpm (consumo fisso per attivita') e parte da un
totale vecchio -> ora: punto zero al primo valore + calorie DAL BATTITO (Keytel 2005, con VO2 max se c'e', raccordo
verso il riposo sotto 90 bpm) quando il profilo ha eta'/peso/sesso; valore dell'orologio tenuto per confronto
(`calorieOrologio`, `calorieFonte` nel risultato). 23 test verdi. Grafica giro 2 Neon applicata e fotografata.
19:45 (richiesta utente): comandi = Pausa/Riprendi, Termina e salva, Annulla (non salva nulla); pagina RIEPILOGO
(durata, serie, battito medio, kcal tot/att). Pagine predefinite: [tempo,serie,recupero,battito] [scheda,kcal tot,
kcal att,battito] [serie: rip/peso] [zone] [riepilogo]. Musica "come Spotify": manca titolo/artista (serve il permesso
"accesso alle notifiche" a GymBuilder sul telefono) -> in G4/G5. Lavoro swarm:
consegne/2026-12-11-swarm-orologio-gymbuilder-prova-grafica-neon-71948392.
Prova del 11/12 18:53 con Galaxy Watch 8 (SM-L330) + OPPO Find X9 Pro:
- FUNZIONA: invio telefono->orologio (conferma in 253 ms); risultato orologio->telefono arrivato nella casella
  del telefono e confermato all'orologio (coda vuota, id in "arrivati"). Timer e vibrazioni ok.
- NON VA: battito irreale (seduto: 69 -> 129 bpm in 76 s, salita continua; a riposo ~60).
- Sul telefono non si vede nulla: giusto, la pagina web (F3) non e' ancora fatta.
Richieste utente (vincolanti):
R1 Scritte di grandezza uniforme e leggibili; grafica dell'orologio migliorata.
R2 Pagine dati: si cambia pagina scorrendo IN VERTICALE (alto/basso).
R3 Pagine predefinite a 4 campi; ogni pagina da 1 a 6 campi e il dato di ogni campo si scelgono
   NELL'APP DEL TELEFONO (l'orologio mostra soltanto; via il menu di modifica sull'orologio).
R4 Scorrendo da sinistra a destra: pagina comandi (avvia, pausa/riprendi, termina).
R5 Scorrendo da destra a sinistra: pagina musica per comandare la musica.
R6 Restano: dati obbligatori (timer, serie, recupero, battito, kcal totali e attive, barra zone); ripetizioni
   e peso facoltativi.
Fasi nuove (ognuna con la sua prova):
G1 Battito: scartare le letture che l'orologio segna come inaffidabili/senza contatto (accuratezza di
   Health Services) e salvare un registro di prova. Prova: 2 min seduti con l'allenamento attivo, battito
   confrontato con Samsung Health nello stesso momento (scarto entro ~10 bpm).
G2 Navigazione: orizzontale [comandi | dati | musica], i dati in verticale; via lo "scorri per uscire" di
   sistema dentro l'app (si esce col tasto Indietro/Home). Prova: foto e prova a mano sull'orologio.
G3 Grafica: scala fissa di caratteri (stesse etichette ovunque, numeri della stessa grandezza nella stessa
   pagina), predefinite a 4 campi. Prova: foto sull'orologio vero, ogni disposizione da 1 a 6.
G4 Musica: l'orologio manda al telefono play/pausa, avanti, indietro, volume; il telefono li passa al
   lettore in uso (Spotify, YouTube Music...) come i tasti delle cuffie. Titolo del brano: solo se si da'
   all'app il permesso "accesso alle notifiche" (facoltativo). Prova: comando della musica dall'orologio.
G5 (= F3) App del telefono: pagina "Orologio" con: tasto Manda all'orologio, scelta di pagine/campi/dati
   (con avviso se manca un dato obbligatorio), risultati nello storico. Prova: test + foto 412 px + prova vera.
Rischi: il battito potrebbe dipendere anche da come e' allacciato l'orologio; i tasti multimediali
funzionano con quasi tutti i lettori ma non tutti mostrano il titolo.

Capo e scrittore: Claude Opus 5.5 (scelta utente 11/12: "scrivilo tu").
Stato 11/12 sera: **F0 e F1 FATTE, F2 scritta e provata a meta'** (manca la prova telefono+orologio veri:
l'utente ha un Samsung Galaxy Watch 8 da usare subito). Orologio di prova: Galaxy Watch 8 (Wear OS 6).
Solo sul PC, nessun commit/push (progetto in costruzione).

### Avanzamento
- F0 FATTA: emulatore Wear OS 6 (API 36, AVD `GymWear`), modulo `android/wear` (Kotlin + Compose for Wear),
  stessa firma `app/debug.keystore`, APK `wear/build/outputs/apk/debug/wear-debug.apk`.
- F1 (prove sull'emulatore con sensori finti): allenamento di prova completo; battito e calorie totali
  dai sensori; pagine a campi (3 predefinite: timer/serie/recupero/battito, esercizio/calorie, zone);
  menu con pressione lunga (cambia campo, disposizione 1-4 campi, aggiungi/togli pagina, pausa, termina);
  schermata di recupero con cerchio che si consuma, numero grande al centro, prossima serie/esercizio,
  battito, kcal attive, +15/Salta; vibrazioni 3-2-1 e lunga a fine recupero ANCHE A SCHERMO SPENTO
  (verificato 16:28 con dumpsys vibrator_manager); secondo pulsante laterale = Serie fatta/Salta
  (provato con KEYCODE_STEM_1); riepilogo finale. 10 test unitari verdi (`gradlew :wear:testDebugUnitTest`).
- F1 ambient FATTO (11/12): abbassando il polso l'app resta sui dati, attenuata: fondo nero, nessuna
  superficie piena, aggiornamento ogni 10 s (ogni 1 s nel recupero), spostamento anti-segni se l'orologio lo
  chiede. Provato sull'emulatore (recupero che scorre, ritorno alla schermata normale). Test `AmbienteTest`.
- Colori (richiesta utente 11/12): battito ROSSO, calorie ARANCIONI, timer e recupero BIANCHI (rosso negli
  ultimi 3 s); barre delle zone invariate. In tutte le schermate e nel riepilogo.
- F2 scritta (11/12): telefono `OrologioPlugin.java` (stato, invia con conferma "ricevuto" entro 20 s,
  risultati, salvato) + `OrologioListener.java` (riceve risultati anche ad app chiusa, li tiene in una casella
  max 50, cancella il DataItem = conferma all'orologio). Orologio: capacita' `gymbuilder_orologio`, risponde
  "ricevuto", il risultato esce dalla coda solo quando il telefono lo conferma; riepilogo "Arrivato su
  GymBuilder" o "Salvato sull'orologio". Stessa firma verificata (SHA-256 8e09a1...). Provato sull'emulatore
  telefono: app parte, plugin registrato, senza orologio risponde con errore chiaro senza bloccarsi.
  NON provato: abbinamento vero (gli emulatori richiedono l'app Wear OS con login Google) -> si prova col
  Galaxy Watch 8. Script `android/wear/installa-orologio.ps1` (abbina/installa via Debug wireless, provato
  sugli emulatori; per il telefono usa lo stesso numero di versione dell'ultima uscita GitHub, cosi'
  l'aggiornamento automatico non la sostituisce).
- Pagina 1 FISSA (richiesta utente 11/12, dati obbligatori): timer, serie, recupero, kcal totali, kcal attive,
  battito con barra delle zone e nome della zona (es. BRUCIA GRASSI). Non si modifica ne' si toglie; le altre
  pagine restano personalizzabili. Il recupero mostra anche tempo totale, kcal tot/att e la barra delle zone.
- Ripetizioni e peso FACOLTATIVI (richiesta utente 11/12): pagina "Serie" (2a) con -/+; vuoti finche' non li
  tocchi, il primo tocco prende il valore della scheda, peso a passi di 2,5 kg; stesso esercizio = si tengono
  gli ultimi valori. Durante il recupero si corregge la serie appena fatta (riquadro in alto). Finiscono nel
  risultato (`"serie":[{esercizio, serie, ripetizioni, pesoKg}]`, null se non inseriti). Provato sull'emulatore.
  18 test verdi.
- CI: `build-apk.yml` ora compila solo `:app:assembleDebug` (senza, compilerebbe anche l'orologio).
- Samsung: i tasti laterali sono Home e Indietro (riservati): "Serie fatta" si tocca sullo schermo.
- Richiesta utente "premere la ghiera = serie fatta": NON possibile, Wear OS riserva la pressione della
  ghiera al sistema (torna alla home). Usato il secondo pulsante: da verificare sul OnePlus vero (F4).
- Calorie attive: Health Services da' solo le totali; attive = totali - metabolismo a riposo
  (Mifflin-St Jeor, da peso/altezza/eta'/sesso mandati da GymBuilder). Senza profilo mostrano "—".
- Correzione onesta: il riepilogo diceva "Inviato a GymBuilder" anche senza telefono; ora dice
  "Salvato: arriva quando il telefono e' collegato". La conferma vera di ricezione si fa in F2.
Decisione utente 11/12: prima l'app per l'orologio, poi la musica su Alexa (strada B).
Orologio scelto: OnePlus Watch 4 (Wear OS 6), non ancora arrivato.

## Obiettivo
Prepari l'allenamento in GymBuilder sul telefono e premi "Manda all'orologio". L'orologio ti guida:
esercizio, serie e ripetizioni, carico, timer di recupero con vibrazione. Intanto misura il battito
(sotto sforzo e a riposo) e le calorie. Alla fine i dati tornano in GymBuilder e li vedi nello storico.

## Cosa si costruisce / cosa NO
SI:
- App per l'orologio (Kotlin + Compose for Wear OS + Health Services di Google per l'allenamento).
- Pezzo nativo nell'app del telefono (plugin Capacitor) che manda l'allenamento e riceve i risultati.
- Tasto "Manda all'orologio" e risultati (battito medio, massimo, calorie, durata) nello storico.
- Script per installare l'app sull'orologio dal PC.
NO:
- iPhone, Garmin, orologi non Wear OS o con Wear OS 2.
- Pubblicazione sul Play Store (si installa dal PC; si valuta dopo).
- Creare o modificare allenamenti dall'orologio; corsa con GPS; quadranti e riquadri (tile).
- Pubblicazione su Vercel (solo PC, gym.redapp.dev).

## Richieste dell'utente sulle schermate (11/12/2026, vincolanti)
- Dati SOLO dai sensori dell'orologio (Health Services): battito in tempo reale, calorie TOTALI e calorie ATTIVE
  (due valori distinti, sempre tutti e due).
- Schermate "a campi" stile orologio sportivo (ispirazione, non copia): in alto un campo rettangolare grande
  (di base il timer), sotto lo schermo diviso in 2-3 campi.
- Una o piu' pagine di dati, si passa con lo scorrimento. Per ogni pagina l'utente sceglie quanti campi e
  quale dato in ogni campo (pressione lunga sul campo -> elenco dei dati). Scelte salvate sull'orologio.
- Dati sceglibili: timer allenamento, esercizio, serie (es. 3/4), ripetizioni e carico, recupero con conto
  alla rovescia, battito, calorie totali, calorie attive, zona cardiaca.
- Recupero: conto alla rovescia grande, vibrazione forte allo scadere (anche a schermo spento).
- Battito: barre colorate delle 5 zone cardiache con sopra il numero dei battiti in quel momento e un segno
  sulla zona attuale. Colori delle zone fissi per significato (grigio, blu, verde, arancio, rosso);
  il resto con la grafica standard grafite/oro. Zone calcolate dal battito massimo (eta' del profilo
  GymBuilder o valore impostato a mano).
- Rischio da verificare in F1: se l'orologio non fornisce le calorie attive come dato a parte, si calcolano
  come totali meno metabolismo a riposo e l'app lo dice ("stima").

## Architettura
- `android/wear/` nuovo modulo Gradle nello stesso progetto Android. Stesso `applicationId`
  (`app.gymbuilder.mobile`) e STESSA chiave di firma del telefono: Google lo richiede perche' telefono
  e orologio si parlino (Wearable Data Layer).
- Telefono: `OrologioPlugin.java` (invia l'allenamento in JSON, dice se l'orologio c'e' e ha l'app)
  + servizio che riceve i risultati anche ad app chiusa e li tiene in coda finche' la pagina li salva.
- Orologio: Elenco -> pagine dati a campi (vedi sopra; recupero con +15 s e salta) -> Riepilogo con
  durata, battito medio/max, tempo per zona, calorie totali e attive.
  Allenamento in corso anche a schermo spento ("Ongoing Activity" + servizio in primo piano).
  Permessi battito e attivita' fisica chiesti al primo avvio.
- Pagina web: tasto in WorkoutPreview/Runner; i risultati vanno in `completed_workouts`. Il tipo
  `WorkoutSession` ha gia' `average_heart_rate` e `estimated_calories`: da verificare se la tabella
  ha le colonne; se mancano, una colonna in piu' (migrazione piccola, con ok utente).
- Il telefono si aggiorna da solo (nuovo APK). L'orologio NO: si reinstalla dal PC con lo script.

## Fasi (ognuna finisce solo con la sua prova)
F0 Ambiente: scarico l'immagine Wear OS per l'emulatore (~1-2 GB), modulo `wear` vuoto che compila.
   Prova: l'emulatore orologio apre "GymBuilder" con la grafica grafite/oro.
F1 App orologio da sola, con un allenamento di prova: guida, timer, vibrazione, battito e calorie
   (l'emulatore genera battiti finti). Prova: test della sequenza serie/recuperi + allenamento completo
   sull'emulatore con riepilogo battito/calorie + schermo spento e riacceso senza perdere il timer.
F2 Collegamento telefono-orologio: plugin e servizio di ricezione. Prova: emulatore telefono +
   emulatore orologio abbinati, allenamento inviato e risultati ricevuti (se l'abbinamento fra
   emulatori non va, la prova si sposta in F4 sui dispositivi veri e lo dico).
F3 Pagina web: tasto, stato orologio, salvataggio risultati nello storico. Prova: test vitest + seduta
   nello storico con battito e calorie, foto a 412 px.
F4 Prova vera con il OnePlus Watch 4 (quando arriva): installazione dal PC via Wi-Fi, un allenamento
   reale, batteria consumata in un'ora. Poi AIOS_STATE, REPLICA.md, commit (solo locale finche' non
   dici di pubblicare).

## Rischi
- Firma: se l'APK del telefono e quello dell'orologio hanno chiavi diverse non si parlano.
- Abbinamento fra emulatori spesso fragile: la prova completa e' sicura solo con l'orologio vero.
- Wear OS 6 / Android 16 cambia il permesso del battito (`health.READ_HEART_RATE` al posto di
  `BODY_SENSORS`): si gestiscono tutti e due.
- Calorie: le stima l'orologio con peso/eta' impostati nell'app OnePlus; se sono sbagliati, calorie sbagliate.
- Batteria: battito continuo + schermo; da misurare in F4.

## Controlli (avvocato del diavolo)
1. Chi fa partire: l'utente col tasto "Manda all'orologio" e col tasto Avvia sull'orologio.
2. Chi verifica: il telefono riceve una conferma dall'orologio; se non arriva entro pochi secondi lo dice.
3. Se fallisce: invio fallito -> messaggio sul telefono; risultati non consegnati -> restano salvati
   sull'orologio e si rimandano alla connessione successiva (mai persi in silenzio).
4. Come si spegne: si disinstalla l'app dall'orologio; il tasto sul telefono sparisce se l'orologio non c'e'.
   Nessun servizio resta acceso fuori dall'allenamento.
5. Altri LLM: regole nel codice, non solo scritte.
6. Casi scomodi: schermo spento, orologio che si scollega a meta', riavvio dell'orologio durante
   l'allenamento (si riprende o si salva quello fatto), batteria scarica, due invii di fila (vince l'ultimo).

## Da decidere con l'utente
- Chi scrive il codice: io direttamente (piu' veloce) oppure squadra come il 07/12 (scrittore Codex o
  DeepSeek gratis, io controllo e faccio le prove).

---

# PIANO - GymBuilder: coach che rispetta i rifiuti + app semplice (07/12/2026)

Capo: Claude Opus 5.5. Analisi: Astra (Codex gpt-6-astra) e Argon (agy; Argon non piu' offerto, girato su
Gemini 4 Neon medium). Pareri in `Remoto/consegne/2026-12-07-gymbuilder-analisi/` (parere-astra.md, parere-argon.md).
Stato: **COMPLETATO 07/12 17:10**: F1-F5 fatte, push su main, copia del PC (gym.redapp.dev) aggiornata e verificata. Lavori in `Remoto/consegne/2026-12-07-gymbuilder-lavori/`.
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

### Orologio, 11/12 ore 19:40 (richieste utente)
- Pagine standard: 1 Allenamento [timer con nome esercizio | serie, kcal attive | battito+zone]; 2 Calorie [attive | totali];
  3 Battito e zone (OBBLIGATORIA, posizione libera); 4 Esercizio [esercizio | serie, ripetizioni | peso] (tocco = inserisci).
- Obbligatori: timer in almeno una pagina + pagina zone. Tutto il resto si sceglie SOLO dal telefono (G5).
- Grandezze uguali ovunque: numeri 30 sp, scritte 11 sp (come la pagina Esercizio, scelta dell'utente); recupero uguale,
  solo il conto alla rovescia piu' grande (52 sp). Comandi: Pausa/Riprendi, Termina e salva, Annulla. Foto sul Watch 8: ok.

### Orologio, 11/12 ore 19:55 (richieste utente)
- "Serie fatta" sull'orologio: NESSUN pulsante ne' scritta. Doppio tocco sullo schermo o tasto laterale (Indietro del
  Galaxy Watch / STEM): esercizio -> serie fatta; recupero -> salta; pausa -> riprendi. Vibrazione di conferma.
- Grandezze per numero di riquadri: 1=62, 2=46, 3=38, 4=30, 5=27, 6=24 sp (scritte 14..10); uguali nella stessa pagina.
- Recupero: solo kcal ATTIVE. Pagina Calorie in 3: attive | totali | sotto il battito.

### G6 - Allenamento in diretta anche sul telefono (DA FARE, dopo G5)
- Obiettivo: allenamento avviato sull'orologio visibile e comandabile dal telefono (serie fatta, pausa, riprendi,
  salta recupero, termina) e viceversa; sul telefono il pulsante "Serie fatta" c'e'.
- Come: orologio -> telefono un messaggio `/gymbuilder/diretta` (stato compatto JSON) a ogni cambio di fase e ogni 5 s
  (ogni 1 s se l'app del telefono e' aperta sulla pagina); telefono -> orologio `/gymbuilder/comando` (testo del comando).
  Lato telefono: OrologioListener -> evento del plugin "diretta"; pagina web "Allenamento in corso (orologio)".
- Prova di fine: sul Watch 8 vero, avvio dall'orologio, la pagina del telefono mostra timer/serie/battito; "Serie fatta"
  dal telefono fa partire il recupero sull'orologio entro 2 s; pausa idem.
- Rischi: batteria (messaggi solo se il telefono e' collegato), telefono lontano (l'orologio continua da solo).

### G5+G6 - telefono e orologio insieme (piano 11/12 20:50, dopo confronto con Neon; ok utente "procedi" 20:10)
Obiettivo: scelgo la scheda sul telefono (o sull'orologio), "Avvia sull'orologio" -> parte sull'orologio; il telefono
la vede in diretta e la comanda; a fine il riepilogo va nello storico del telefono; pagine dell'orologio solo dal telefono.
Fasi e prova di fine:
- W1 orologio: elenco schede + impostazioni (vibrazione, 3-2-1) [fatto, da fotografare]; fase RISCALDAMENTO; id esercizio;
  apertura da intent gymbuilder://avvia/<id>; diretta /gymbuilder/stato 1 Hz su richiesta (/gymbuilder/diretta);
  comandi /gymbuilder/comando con cmdId; DataItem /gymbuilder/attivo; "gia' attivo". Prova: test + Watch 8.
- P1 telefono nativo (OrologioPlugin): avviaSuOrologio (DataItem + RemoteActivityHelper), inviaSchede, diretta on/off,
  comando, evento "stato"/"attivo". Prova: CDP sul telefono vero.
- P2 web: src/lib/orologio.ts (scheda -> JSON orologio, risultato -> completed_workouts), sincronizzatore risultati,
  pagine /orologio (stato, pagine 1-6 riquadri con menu a tendina, profilo + VO2 max) e /orologio/diretta (pulsante
  Serie fatta, pausa, riprendi, salta, termina), "Avvia sull'orologio" in Home/Anteprima, banner diretta. vitest + foto 412 px.
- Prova finale sul vero: scelgo "gambe" sul telefono -> parte sull'orologio -> serie fatta dal telefono e dall'orologio ->
  termina -> compare nello storico una volta sola.
Decisione da chiedere: colonne DB watch_metrics jsonb + watch_result_id (unico) su completed_workouts, vo2max su profiles.
Senza ok: si salva comunque (blocks + note), senza statistiche orologio e senza blocco doppioni nel database.
- P3 (richiesta utente 20:55): nello STORICO del telefono si apre un allenamento e si correggono peso e ripetizioni di
  ogni serie (es. 65 -> 60 kg), "Salva" -> aggiorna completed_workouts.blocks (logged_weights_kg/logged_reps e
  logged_weight_kg = max). Progressi e peso proposto la volta dopo usano il valore corretto. Prova: vitest + foto 412 px.

### Richieste utente 11/12 ore 20:20
- L1 (ORA) Allenamento libero configurabile sull'orologio (Impostazioni): numero esercizi (standard 5, +/-), serie per
  esercizio (standard 4, anche diverse per esercizio), recupero tra le serie scelto (1:00, 1:30, 2:00...). Tra un
  esercizio e l'altro fase RIPOSO: niente conto alla rovescia, tempo che scorre; doppio tocco / tasto = esercizio dopo.
  Battito e calorie come sempre (peso ed esercizio non servono). Si puo' salvare come "libero personalizzato".
- L2 (DOPO l'orologio) Fascia cardio Bluetooth abbinata al telefono: battito, zone, calorie nell'allenamento avviato
  dal telefono (profilo + Keytel come sull'orologio).
- L3 (DA DECIDERE) Samsung Health: profilo (peso, altezza, eta') e allenamenti sincronizzati. Strada proposta: Health
  Connect (Samsung Health ci si sincronizza; API pubblica, permessi per ogni dato); il Samsung Health Data SDK diretto
  richiede approvazione di Samsung per la pubblicazione.
- Definizione utente delle calorie: ATTIVE = solo quelle dell'allenamento (salgono col battito); TOTALI = consumo della
  giornata (mezzanotte-mezzanotte: metabolismo a riposo + attive). Oggi l'orologio chiama "totali" quelle della sola
  seduta (riposo + attive durante l'allenamento): da allineare (proposta: "totali" = giornata, da Health Services/Health
  Connect, e nella seduta mostrare attive).
- 20:40 FATTO e provato sul vero: W1, P1, P2 (pagine), P3 (correzione storico), L1 (libero con RIPOSO, editor, "Salva come
  nuovo"). Manca: prova completa con il telefono in primo piano (diretta visibile, fine -> storico una volta sola),
  musica con Spotify. Attenzione: la build pubblica subito su gym.redapp.dev (il server serve dist/): usare SEMPRE scripts\build-locale.ps1 (11/12 21:25 npm run build senza VITE_ = app vuota per ~4 min).
- 21:00 FATTO musica: pagina Musica anche dalla home dell'orologio (scorri a sinistra), titolo/artista/volume dal telefono
  (MusicaListener + permesso accesso notifiche, pulsante "Consenti" in Orologio). Provato con Spotify sul Watch 8.
- 21:30 FATTO musica stile comandi Wear OS (foto utente): anello verde avanzamento, copertina, ghiera = volume.
- DA DECIDERE Play Store: test interno (solo l'utente), aggiornamenti automatici telefono+orologio; serve account
  sviluppatore (25 $, lo crea l'utente), chiave di firma, AAB con modulo Wear, togliere l'aggiornamento da GitHub
  nella versione Play. Primo passaggio: disinstallare la versione attuale (firma diversa).

## Mappa 12/12/2026 01:15 - Zone cardio personali, lancetta sulle zone, calorie bianche con fiammella (ATTESA OK UTENTE)
Richiesta: l'utente non conosce VO2 max ne' zone: l'app le calcola da eta', peso, altezza, sesso e battito a riposo;
sull'arco delle zone una lancetta segue il battito e si illumina la zona attuale; calorie in bianco con fiammella arancione.
Cosa si costruisce:
- Battito massimo: quello inserito a mano, altrimenti 208 - 0,7 x eta' (Tanaka, gia' cosi').
- Battito a riposo: misurato dall'orologio (lettura affidabile piu' bassa a inizio allenamento e da fermo, media mobile
  salvata sull'orologio e mandata al telefono); finche' non c'e', 60 bpm (o valore a mano).
- VO2 max stimato se non inserito: media di Uth (15,3 x FCmax/FCriposo, solo con riposo misurato) e Jackson 1990
  senza test (eta', sesso, BMI da peso/altezza, livello di attivita' dai giorni di allenamento della scheda, se no 5/7).
  Usato anche nelle calorie (Keytel con VO2 max). Sempre "stima".
- Zone col metodo Karvonen (riserva cardiaca = max - riposo): Z1 50-60%, Z2 60-70%, Z3 70-80%, Z4 80-90%, Z5 90-100%.
  Cambiano quando cambiano eta', peso, riposo misurato o VO2 max. Sotto il 50% = Z1.
- Telefono, pagina Orologio: riquadro "Le tue zone" con bpm di ogni zona, FC max, FC riposo, VO2 max (stimato/inserito).
- Orologio: lancetta (triangolino bianco) sull'arco delle zone nella posizione del battito, si muove con lui; zona
  attuale piena e piu' spessa, le altre spente (trasparenza forte). Calorie: numero bianco + fiammella arancione a lato.
Cosa NON cambia: stile Garmin, colori delle zone, calcolo delle calorie (solo il VO2 max in ingresso), logica allenamento.
File: wear Fisiologia.kt, AllenamentoService.kt, Campi.kt, Ambiente.kt, Grafica.kt (fiammella), Telefono/scambio dati;
telefono src/lib/orologio.ts, src/pages/Orologio.tsx (+ test).
Fasi e prova: F1 calcoli + test unitari (Karvonen, Uth, Jackson, casi senza dati); F2 grafica orologio + foto g16 a 454/384
px e testo 1.0/1.3; F3 pagina telefono + tsc/npm test; F4 build, Play test interno (dopo ok).
Rischi: riposo misurato falso (orologio allentato) -> si accettano solo letture affidabili 40-100 bpm; stima VO2 imprecisa
(+-15-20%): detto chiaramente nell'app; valori a mano vincono sempre.
Chi: codice Neon (contratto-neon-10), controllo e prove Claude.

## Mappa 12/12/2026 01:30 - Ogni avvio dal telefono parte sull'orologio + riepilogo finale "come Garmin" (ATTESA OK UTENTE)
Stato attuale (letto nel codice): solo "Avvia sull'orologio" (Home seduta di oggi, pagina Allenamento) manda all'orologio;
"Inizia"/"Avvia" normali (Home, Allenamento, Salvati, Ultimi, schede del Coach via /allenamento, Density 3-6-9) aprono solo
il cronometro del telefono. A fine allenamento dall'orologio lo storico riceve esercizi/serie e una riga di note con battito e
kcal: nessuna pagina di statistiche.
Cosa si costruisce:
- Un solo pulsante "Inizia" ovunque: se l'orologio con GymBuilder e' raggiungibile l'allenamento parte SULL'OROLOGIO
  (che misura battito e calorie e comanda il tempo) e il telefono apre la diretta sincronizzata (stesso esercizio, serie,
  recupero, battito, kcal; comandi Serie fatta/Salta/Pausa/Termina dal telefono). Vale per scheda personalizzata,
  allenamento singolo, scheda del Coach, salvati, ripeti dallo storico. Density 3-6-9: sull'orologio se il formato regge,
  altrimenti solo telefono con avviso. Orologio non raggiungibile: parte sul telefono come oggi, con avviso chiaro.
- Mai due cronometri diversi: con l'orologio attivo il cronometro del telefono non parte (il telefono mostra quello dell'orologio).
- Riepilogo finale (telefono, quando l'allenamento si salva, e riapribile dallo storico): durata, kcal attive, kcal totali,
  metabolismo basale giornaliero (Mifflin-St Jeor) e la sua quota nel tempo dell'allenamento, battito medio/max, tempo in
  ogni zona (barre colorate), VO2 max stimato, FC riposo, esercizi con serie x ripetizioni x kg e volume totale (kg sollevati).
  Sull'orologio la pagina riepilogo mostra gli stessi numeri principali.
- Dati salvati in forma strutturata nel record dello storico senza migrazione del database (campo gia' esistente), cosi'
  il riepilogo si riapre; restano anche nella riga di note.
Cosa NON cambia: logica dell'allenamento sul telefono senza orologio, stile Garmin dell'orologio, grafica standard app.
Dipende dal giro 10 (zone personali, VO2 stimato): si fa DOPO che il giro 10 e' controllato.
Fasi e prova: F1 avvio unico + diretta (prova: emulatore telefono+orologio accoppiati o simulazione, foto); F2 riepilogo
telefono e orologio (foto 412 px e 454/384 px); F3 test (tsc, npm test, gradle test); F4 Play test interno; prova reale utente.
Rischi: orologio raggiungibile ma app chiusa -> si apre con RemoteActivityHelper o notifica (gia' cosi'); risultato
arrivato quando l'app telefono e' chiusa -> gia' ripescato al riavvio; doppio salvataggio -> marcatore [orologio:id].
Chi: codice Neon (contratto-neon-11), controllo e prove Claude.
- 12/12 01:30 GIRO 10 CONTROLLATO (42/42 wear, 475/475 npm, tsc 0, foto g16). 01:45 aggiunte al giro 11 (ok utente): segnalazioni foto (permesso musica facoltativo, Indietro che copre il titolo,
  pagina comandi orologio con ora attuale e tutti i comandi visibili) e aggiornamento automatico dentro l'app telefono
  (Play In-App Updates FLEXIBLE, installazione mai durante l'allenamento). Orologio: aggiornamento solo dal Play dell'orologio.

## Mappa 12/12/2026 02:00 - Orologio che resta indietro con la versione (ok utente "Si falla tu")
Obiettivo: quando il telefono si aggiorna, l'orologio se ne accorge e porta l'utente al Play Store dell'orologio con un tocco.
Android non permette l'installazione silenziosa da un'app: resta un tocco su "Aggiorna" (Play Store dell'orologio).
- Telefono (`OrologioPlugin.load`): scrive il DataItem `/gymbuilder/versione` (`telefono` = versionCode). Se la versione
  dell'orologio (DataItem `/gymbuilder/versione-orologio`) e' piu' vecchia di telefono+1, nessun allenamento in corso e
  installato da Play: apre una volta per versione la pagina Play di GymBuilder sull'orologio (RemoteActivityHelper).
- Orologio (`Versione.kt`): all'avvio e quando arriva `/gymbuilder/versione` scrive la propria versione; se e' indietro
  e non c'e' un allenamento: notifica "Aggiornamento disponibile: tocca" (apre Play) e riga "Aggiorna" in cima all'elenco schede.
- Regola numeri: orologio = telefono + 1 (play-bundle.ps1; debug 1/2). Test: `VersioneTest.kt` sul confronto.
Prova di fine: build + test verdi, foto della riga sull'emulatore, pubblicazione nel test interno.
Rischi: Play Store dell'orologio che non apre `market://` (riserva: `https://play.google.com/store/apps/details?id=`).
Stato 12/12 02:08: FATTO. Versione.kt + VersioneTest.kt (orologio), VersioneOrologio.java + aggancio in OrologioPlugin.load e
OrologioListener (telefono). Build OK, test wear 46/46, tsc 0 errori, foto riga a 454 px font 1.0/1.3, market:// risolto dal
Play Store dell'emulatore. Play test interno: orologio 59901251 (02:06), telefono 59901250 (02:08).
Controlli: parte all'apertura dell'app del telefono e quando l'orologio scrive la sua versione; se l'apertura remota fallisce
si riprova alla prossima apertura (nessun avviso all'utente, solo log); non parte durante un allenamento; solo installazione Play.

## Mappa 12/12/2026 - Battito lento all'avvio + aggiornamenti automatici (DA APPROVARE)
Segnalazioni utente: (1) all'avvio dell'allenamento sull'orologio il battito non compare subito e le calorie non partono;
(2) l'app deve aggiornarsi da sola su telefono e orologio.
Causa (1), dal codice: `AllenamentoService.avviaSensori` chiama `startExerciseAsync` a freddo, senza `prepareExerciseAsync`
(il "riscaldamento" del sensore previsto da Health Services). Il sensore si accende solo al via e scarta le prime letture
(NO_CONTACT/UNRELIABLE). Le calorie dal battito (Keytel) si contano solo con un battito valido, quindi partono in ritardo.
- F1 Pre-aggancio: quando si apre la scheda (pagina con "Avvia") o l'allenamento libero, `prepareExerciseAsync` con battito;
  il battito si vede gia' sulla pagina d'avvio ("Aggancio battito..." -> numero). Al via `startExercise` trova il sensore caldo.
  Se l'utente esce senza avviare: dopo 3 min (o all'uscita) si spegne (batteria). Mai durante un allenamento gia' attivo.
- F2 Calorie da subito: dal secondo 0 si mostra 0 kcal (non "—") e si contano dal primo battito valido; se il battito
  manca per piu' di 20 s all'inizio si usano le calorie dell'orologio come riserva (gia' presenti nel codice).
- F3 Test unitari (gradle :wear:testDebugUnitTest) + prova sull'emulatore con battito simulato; foto della pagina d'avvio.
- F4 Play test interno (orologio + telefono), dopo ok.
Punto (2), cosa e' possibile: nessuna app puo' installarsi da sola su Android. L'unico modo senza tocchi e' l'aggiornamento
automatico del Play Store, da accendere una volta su telefono e orologio (lo fa l'utente; arriva in genere entro 24 ore,
con Wi-Fi/carica). Gia' presenti: avviso in-app sul telefono (giro 11) e invito al Play dell'orologio (mappa 02:00).
Rischi: prepareExercise non supportato su qualche orologio -> si ignora e si parte come oggi; batteria se l'utente lascia la
pagina aperta -> spegnimento a 3 min.
- 12/12 03:00 VERIFICA via adb (Watch 8 SM-L330, Wear OS 6/API 37): sull'orologio c'e' ancora 59900783 (Play, installata
  02:35 dopo la reinstallazione); telefono 59901250. Console: canale "Solo Wear OS" = "Non attivo", ultima 59901251
  disponibile, cronologia 59900783 -> 59901115 -> 59901221 -> 59901251. Il Play dell'orologio serve una versione vecchia.
  Batteria (batterystats, 8h12m): 172 mAh, schermo acceso 1h40m (375 accensioni, 308 polso alzato), Wi-Fi attivo 3h51m,
  debug adb (shell) 13,9 mAh, GymBuilder vecchia 24,7 mAh (41 min in primo piano, allenamento).
- 12/12 03:06 FATTO battito subito (ok utente "Si"): Preparazione.kt (MeasureClient acceso con app aperta e nessun
  allenamento; spento all'avvio dell'esercizio, in secondo piano o dopo 3 min), seme del primo battito (<=10 s),
  calorie 0 dal via se il profilo basta (usaBattito), riga "♥ battito / Aggancio battito…" sulla pagina della scheda.
  PreparazioneTest (5). Gradle: 51/51 test wear, build OK. Emulatore (battito sintetico): battito sulla pagina scheda,
  al via 00:01 battito presente (hr-seme 75 nel diario), kcal 0. Play: orologio 59901349 (prima release uscita SENZA
  pacchetto perche' pubblicata mentre il file era in elaborazione: rifatta con "Aggiungi dalla raccolta"), telefono 59901348.
  Watch 8: dati Play Store svuotati (pm clear) -> scaricata e installata 59901349 alle 03:05. Telefono: da aggiornare.
- 12/12 03:20 FATTO (segnalazioni utente): "Legs" due volte -> Schede.elenco confronta id OPPURE titolo+esercizi;
  swipe sinistra->destra = Indietro nelle pagine interne (Gesti.kt scorriIndietro: scheda, impostazioni libero, riepilogo,
  ripetizioni/peso; il gesto di sistema resta spento per i comandi in allenamento). Log "aggancio +ms" in Preparazione per
  misurare il tempo del battito sul Watch 8 (utente: 9-11 s). Test 56/56, prova swipe su emulatore. Play: orologio
  59901385, telefono 59901384; Watch 8 aggiornato alle 03:17 (Aggiorna toccato via adb).

## Mappa 12/12/2026 15:10 - Battito subito, calorie dal secondo 0, attive/totali corrette (DA APPROVARE, confronto Neon 12-neon)
Obiettivo: battito sullo schermo appena parte l'allenamento; calorie che contano dal secondo 0; attive solo dal battito
(piu' bpm = piu' kcal, zero a riposo), totali = attive + base personale nel tempo dell'allenamento.
F1 Aggancio: Preparazione con ExerciseClient.prepareExerciseAsync (non MeasureClient, che contende il sensore), acceso
   all'apertura dell'app; capacita' in memoria; startExercise sullo stesso client; spento se esci senza avviare (3 min).
   Valore iniziale: ultimo battito noto dell'orologio (PassiveMonitoring) mostrato grigio "ultimo" finche' arriva il vero.
   Prova a parte: Samsung Health Sensor SDK in modalita' sviluppatore (solo se F1 resta sopra 3 s).
F2 Calorie: attive col modello %riserva cardiaca = %VO2 riserva (Swain 1997/ACSM): 0 a FC riposo, crescono col battito,
   usano peso, eta' (FCmax), sesso/altezza (VO2 stimato e riposo), VO2 max. Base = impostazione "consumo giornaliero
   fuori allenamento" /1440 al minuto (predefinito: metabolismo a riposo). Base corre dal secondo 0; attive dei primi
   secondi riempite col primo battito valido; buco <=5 s ultimo battito, poi attive ferme (mai sottratte). Pausa: scelta utente.
   Corretti: paDaGiorni(null)=5, campioni in pausa nella media, media pesata sul tempo, punto zero calorie orologio.
F3 Prove: test unitari (monotonia, zero a riposo, totali=attive+base, buchi, pausa), diario sensori dal Watch 8 con tempi
   di aggancio (5 avvii), ricalcolo vecchio/nuovo sugli stessi dati, confronto con Samsung Health su sedute simili.
F4 Play test interno (orologio + telefono) dopo ok; prova reale utente.
Chi: codice Neon, controllo e prove Claude. Rischi: stima imprecisa sui pesi (battito alto non tutto metabolico);
prepareExercise non disponibile -> si parte come oggi; batteria (spegnimento a 3 min).
- 15:25 Chiarimenti utente: base = consumo da fermo (Mifflin; utente 179 cm, 85 kg, 35 anni = 1799 kcal/g = 75 kcal/h,
  coincide col suo "1800"): nessuna impostazione nuova obbligatoria, Mifflin resta il predefinito (valore a mano opzionale).
  Totali = attive + 1,25 kcal/min x durata. VO2 max stimato: eta', sesso, BMI e livello di attivita' calcolato dagli
  allenamenti VERI degli ultimi 10 giorni (portati a settimana), non dai giorni della scheda; con FC riposo reale media con Uth.

## Mappa 12/12/2026 15:30 - Grafica orologio: musica come Spotify + pagine dati durante il recupero (DA APPROVARE)
Dopo il giro 13 (battito/calorie), perche' tocca gli stessi file (MainActivity.kt).
M1 Musica (riferimento: consegne/...-71948392/g5/rif-4-musica-spotify.jpg, Spotify sul Watch 8): in alto titolo
   (grassetto bianco) e artista (azzurrino) su 2 righe; sfondo = copertina sfocata e scurita a tutto schermo; al centro
   play/pausa grande con anello VERDE di avanzamento del brano; indietro/avanti grandi ai lati, bianchi; sotto icona
   piccola "volume" (ghiera = volume, come oggi) e livello del volume sull'arco. Niente piu' tasti -/+ grossi (restano
   piccoli se la ghiera manca). Senza telefono: scritta chiara "Telefono non collegato" su una riga intera.
R1 Recupero scorrevole: durante il recupero la pagina centrale diventa una pila verticale (ghiera o dito):
   1) timer del recupero (come oggi), 2) durata allenamento + kcal attive + kcal totali, 3) battito attuale, medio e
   massimo, 4) zone cardio con il tempo passato in ognuna (barre colorate, la zona dove sei stato di piu' evidenziata).
   Puntini a destra come nelle pagine dati.
R2 Fine recupero: vibrazione come oggi; se sei sulla pagina 1 si passa da soli alla pagina dell'esercizio; se stai
   guardando un'altra pagina (o musica/comandi) si torna da soli all'esercizio con un avviso grande per 2 s
   "TOCCA A TE - inizia la serie" (oro). Vale anche per il riposo tra esercizi.
Cosa NON cambia: calcoli, comandi, gesti, colori delle zone, tasto laterale.
Prove: test (gradle), foto emulatore 454/384 px con testo 1.0/1.3 (musica con copertina finta, recupero pagine 1-4,
avviso fine recupero), prova sul Watch 8 con Spotify. Chi: codice Neon, controllo Claude.
- 12/12 15:49 FATTO giro 13 (Play orologio 59902839, telefono 59902838): sul Watch 8 battito a +0,6 s dall'apertura della scheda (prima >11 s). Calorie: base dal secondo 0, attive Swain.

## Mappa 12/12/2026 16:20 - Pagina "Dove sono" sull'orologio (ok utente 16:20)
Esercizio N di M, esercizio attuale e serie X di Y con pallini, elenco degli esercizi che mancano (serie x ripetizioni),
"Mancano N esercizi · S serie". Seconda pagina del recupero e pagina in piu' durante l'esercizio. Codice Neon (contratto 17,
dopo il 16), controllo e foto Claude, poi Play test interno insieme ai giri 15-16.
- 12/12 16:20 FATTO giri 15-17 (musica tipo Spotify, recupero scorrevole, avviso TOCCA A TE, pagina Dove sono): Play orologio 59902959 (telefono invariato 59902838). Da fare: prova reale utente con Spotify.
- 12/12 16:40 FATTO giro 18 conto 3-2-1-VIA prima di ogni avvio sull'orologio: Play orologio 59903011. Da provare sul Watch 8 (vibrazione, battito pronto al VIA).

## Mappa 12/12/2026 18:30 - Battito subito anche dopo STOP (DA APPROVARE; pareri Neon 19 e Carbon 20 concordi)
Segnalazione utente (Watch 8, 59903011): battito dopo ~20 s all'apertura e altri ~20 s dopo STOP. Misure adb: 17:17 +20,0 s,
18:11 +10,9 s (dopo STOP). Il sensore a freddo ci mette 10-20 s (limite dell'orologio); 0,6 s alle 15:49 = sensore gia' caldo.
Cause verificate nel codice:
- STOP: `AllenamentoService.fine()` spegne il sensore (endExerciseAsync) e sul Riepilogo nessuno lo riaccende
  (`MainActivity.kt:238-240`, accende solo con riepilogo == null): si riparte freddi dopo "Chiudi".
- Polso abbassato senza allenamento: ambient -> `moveTaskToBack` (`MainActivity.kt:96`) -> onStop -> `Preparazione.spegni()`:
  il pre-aggancio muore ogni volta che lo schermo si attenua.
- `Preparazione.accendi` fa prima PassiveMonitoring (capacita', registrazione, flush) e solo dopo prepareExercise, tutto in coda.
Cosa si fa:
F1 Dopo STOP il sensore resta caldo: a fine allenamento si riaccende subito il pre-aggancio (anche sul Riepilogo, app in
   primo piano), e l'ultimo battito della seduta si mostra come "ultimo" finche' arriva il vero.
F2 Niente spegnimento immediato: con app in secondo piano / schermo attenuato il pre-aggancio si spegne dopo 8 s (se si
   torna prima, resta acceso); tetto 3 min invariato. Controllo sotto lock per non spegnere un aggancio piu' recente.
F3 prepareExercise per primo; PassiveMonitoring dopo, senza bloccarlo.
F4 Durante il 3-2-1-VIA il pre-aggancio continua a ricevere battiti (non si interrompe al tocco su Avvia).
F5 Log: tempi veri in DiarioSensori/logcat (prep-avvio, flush, fine).
Cosa NON cambia: calcoli calorie/zone, grafica, conto 3-2-1, comandi. Mai ExerciseClient acceso fuori dall'app oltre 8 s.
Prove: test gradle; sul Watch 8 via adb: (1) STOP -> Riepilogo -> Chiudi -> Avvia: battito al via <= 2 s;
(2) apri scheda, abbasso il polso 5 s, rialzo: battito gia' presente; (3) Home: dopo 8 s sensore spento (nessun esercizio attivo).
Limite: alla prima apertura a sensore freddo restano 10-20 s (hardware); con Samsung Health "misura continua" scende.
Rischi: batteria (pochi secondi in piu', tetto 3 min); Samsung Health bloccato se siamo in PREPARING (si salta se un'altra
app e' in allenamento). Chi: codice Neon (contratto 21), rilettura Carbon, controllo e prove sul Watch Claude.

## Mappa 12/12/2026 20:00 - Orologio: righe delle pagine dati in proporzione al contenuto (DA APPROVARE)
Richiesta utente: troppo spazio vuoto in alcune pagine. Esempio giusto: pagina [ESERCIZIO][SERIE RIP][PESO].
Esempio sbagliato: pagina [KCAL ATT KCAL TOT][BATTITO]: il battito prende troppo spazio. Vale per 1..6 campi.
Causa (Campi.kt 124-146): altezza delle righe a pesi fissi (1 per le righe normali, 1,3 per la riga del battito), non
in base a quello che contengono. Con 3 campi la riga del battito riceve meta' schermo anche se il numero e' uguale.
Cosa si fa:
1. Funzione pura `Disposizione.altezze(...)`: ogni riga chiede l'altezza che le serve (etichetta + numero della pagina
   + interlinea; la riga del nome esercizio = scritta piccola con il nome PIU' LUNGO, max 2 righe). Il numero della
   pagina e' il piu' grande che sta in TUTTE le righe insieme (altezza e larghezza, curva dello schermo tonda).
   Lo spazio che avanza si divide in parti uguali tra le righe (niente riga che si mangia tutto).
2. Il battito resta della stessa grandezza degli altri numeri della pagina (non si rimpicciolisce: si toglie solo lo
   spazio vuoto). Archi delle zone in basso invariati.
3. Prova con la scritta piu' lunga: nome esercizio lungo (es. "Alzate laterali con manubri"), calorie a 4 cifre,
   timer 1:00:00, battito 3 cifre, peso "122.5".
Cosa NON cambia: quali campi ci sono, ordine, colori, comandi/tocchi, pagina zone, pagina "Dove sono", calcoli.
File: Campi.kt (Disposizione + PaginaDati), test LogicaTest.kt o nuovo DisposizioneTest.kt.
Prova di fine: test JVM sulle altezze (1..6 campi, con/senza battito: nessuna riga oltre il necessario + quota
uguale; somma = spazio); foto emulatore 454 e 384 px, carattere 1.0 e 1.3, per 1..6 campi + le 4 pagine di
base, confronto prima/dopo; gradle test + build verdi. Poi Play test interno (solo orologio) e foto dal Watch 8.
Rischi: numeri che si tagliano sul bordo tondo (righe alta/bassa piu' strette) -> gia' gestito dai margini; testi
lunghi con carattere grande 1.3 -> si accorcia con "..." solo il nome esercizio, mai i numeri.
Chi: codice Neon (contratto-neon-24), controllo e foto il capo (Claude).

## Mappa 12/12/2026 21:00 - Orologio: pagina musica come il lettore SoundCloud (DA APPROVARE)
Richiesta utente: foto del lettore SoundCloud sul Watch 8, "questo per SoundCloud e Spotify".
Oggi: comandi play/avanti/indietro/volume mandati al telefono, che li passa al lettore attivo (MediaSession: vale gia' per
Spotify, SoundCloud e qualsiasi app). Pagina con 3 tasti, riga titolo, volume.
Cosa si fa (stesso schema della foto, colori GymBuilder):
1. In alto titolo del brano che scorre se lungo; sotto l'artista.
2. Centro: Play/Pausa con anello di avanzamento del brano (posizione/durata gia' inviate dal telefono); ai lati indietro/avanti.
3. Sotto: volume (tocco = muto, ghiera = su/giu') e "Mi piace" (cuore) SOLO se il lettore lo offre (azione personalizzata
   della MediaSession: Spotify e SoundCloud la espongono di solito; se manca il cuore non compare).
4. In fondo: icona/nome dell'app che suona (Spotify, SoundCloud...).
Cosa NON cambia: musica che suona sul telefono, comandi gia' esistenti, pagine dati, recupero.
File: Musica.kt (orologio), MusicaListener.java + OrologioListener.java (telefono: artista, app, azione "mi piace").
Prova: foto emulatore 454/384 con titolo lungo; prova reale con Spotify e SoundCloud sul telefono (play, avanti, cuore).
Rischi: "mi piace" non esposto da un'app -> cuore nascosto; tocca anche l'app del telefono -> serve aggiornare anche il
telefono su Play (test interno).

## Mappa 12/12/2026 21:50 - Tabata sull'orologio: giri veri con 20"/10" automatici (ok utente "fai tu i test")
Segnalazione utente: Tabata avviato dal telefono sull'orologio "non va bene": le serie devono essere i giri, l'elemento
e' l'esercizio (es. corda). Causa: `src/lib/orologio.ts` schedaPerOrologio trasforma ogni blocco metcon in UN esercizio
da 1 serie col titolo del blocco; giri e tempi solo come testo, movimenti nella nota.
Cosa si fa (solo formato 'tabata'; EMOM/Intervalli dopo, se l'utente lo chiede):
1. Telefono: ogni movimento del blocco tabata -> esercizio orologio con nome = movimento, serie = giri (rounds, def. 8),
   lavoroSec = interval_sec (def. 20), recuperoSec = rest_sec (def. 10), posizione "blocco:esercizio", ripetizioni "max".
2. Orologio: campo nuovo `lavoroSec` (0 = come oggi). Con lavoroSec > 0 la fase ESERCIZIO e' un conto alla rovescia:
   a zero vibra, conta la serie (giro) e parte da solo il recupero; finito il recupero riparte da solo il lavoro.
   Tasto "fatto" anticipa la fine del giro. Pausa ferma anche il lavoro. Dopo l'ultimo giro: esercizio dopo / fine.
3. Grafica: in lavoro, cerchio/tempo che scende come il recupero (colore oro), "GIRO n di 8".
Cosa NON cambia: schede pesi, altri metcon, libero, calcoli calorie/zone, storico (giri = serie del movimento).
File: src/lib/orologio.ts (+ test), wear Modello.kt, Sequenza.kt, AllenamentoService.kt, schermata esercizio
(MainActivity/Campi/Recupero), test LogicaTest.kt.
Prova di fine: vitest + gradle verdi; test JVM della sequenza tabata (8 giri, 20/10, pausa, tasto); foto emulatore;
prova reale sul Watch 8 via adb dopo Play test interno (telefono + orologio).
Rischi: sessione vecchia senza lavoroSec -> 0 (come oggi); schermo spento/ambient durante il lavoro -> il tempo lo tiene
il servizio, non lo schermo. Chi: codice Neon (contratto-neon-27), controllo e prove il capo (Claude).

## Mappa 12/12/2026 21:40 - Menu dell'orologio: "La mia scheda" + allenamenti standard sempre presenti; volume +/- (DA APPROVARE)
Richieste utente 21:35 (Watch 8, versione 59903537):
A. Volume musica: non si regola. Causa: `haGhieraRotante()` sul Watch 8 vede la ghiera (anche touch) e NASCONDE i tasti -/+;
   il volume resta solo sulla ghiera. Rimedio: tasti - e + SEMPRE visibili, ghiera in piu'.
B. Menu iniziale (oggi: elenco piatto schede del telefono + libero). Diventa:
   1. "LA MIA SCHEDA" (cartella): dentro le schede mandate dal telefono (Push, Pull, Legs, Lunedi'...) e l'ultima ricevuta.
   2. Standard, SEMPRE presenti anche senza telefono:
      - Allenamento libero: si parte e si segnano le serie quando si vuole, senza numeri fissati.
      - Personalizzato: n. esercizi, serie per esercizio (anche diverse), recupero (e' l'attuale "libero" configurabile,
        con i salvati con nome).
      - Tabata: 20" lavoro / 10" recupero x 8 giri (modificabili), lavoro/recupero automatici (motore del giro 27).
      - HIIT: 40" lavoro / 20" recupero x 10 giri (modificabili), stesso motore.
      - Bicicletta, Corsa, Camminata: cronometro, battito, zone, calorie (tipo attivita' giusto per l'orologio);
        distanza/velocita' col GPS SOLO se l'utente lo chiede (consuma batteria, permesso posizione).
C. Telefono: rimanda le schede anche dopo un aggiornamento dell'app (impronta con numero di formato), cosi' l'orologio non
   resta con schede vecchie (es. Tabata da 1 serie).
Cosa NON cambia: pagine dati, recupero, musica (a parte i tasti volume), storico, calcoli.
File previsti: MainActivity.kt (menu, cartella, pagina musica), Libero.kt (+ modelli standard), nuovo Standard.kt,
Preparazione.kt/AllenamentoService.kt (tipo attivita' cardio), settimana.ts (impronta), test JVM e vitest.
Prova di fine: test + build; foto emulatore 454/384 del menu, cartella, Tabata/HIIT, musica coi tasti; prova reale sul
Watch 8 via adb dopo Play test interno (avvio Tabata dal polso, volume +/-).
Rischi: cardio con tipo attivita' sbagliato -> calorie diverse; menu lungo -> cartella in alto e standard sotto.
Chi: codice Neon (contratti 28 e seguenti), controllo e prove il capo (Claude).
### Decisioni utente 21:45 (mappa 21:40 approvata e ampliata)
- Modulari (facoltativo, con valori di partenza): Personalizzato, Tabata, HIIT, Bicicletta, Corsa, Camminata. Si regolano
  sull'orologio: secondi di lavoro, secondi di recupero, numero di giri. NON modulari: Libero e La mia scheda.
- Cardio (bici/corsa/camminata) con obiettivo a scelta: tempo (es. 20', 30', 1 h, timer che scende), calorie (es. 300 kcal),
  distanza (es. 3 km -> serve GPS), oppure a intervalli (es. 20" lavoro / 10" recupero x N giri), oppure senza obiettivo.
- Interpretazione del capo (da confermare con le foto): GPS acceso solo per bici/corsa/camminata, permesso posizione al primo uso.
  HIIT di partenza 40"/20" x 10 (l'utente non ha obiettato).
Divisione: contratto-neon-28 = volume +/-, impronta telefono, menu (cartella La mia scheda + standard), editor modulare
per Personalizzato/Tabata/HIIT. contratto-neon-29 = cardio con obiettivi tempo/kcal/km/intervalli + GPS.
- 21:58 utente: bici/corsa/camminata ognuna con scelta "All'aperto" (GPS acceso: km, velocita') o "Al chiuso"
  (tapis roulant, cyclette: GPS spento). Al chiuso: obiettivo km solo se l'orologio sa stimarli (passi su tapis
  roulant); cyclette senza km -> obiettivi tempo, calorie, intervalli. Va nel contratto 29.

### Contratto 28 — Codex — IN CORSO 12/12/2026
Menu e impostazioni standard, volume sempre visibile, formato settimana 2; riuso motore giro 27. Cardio escluso. Prove: vitest, tsc, JVM/APK, foto emulatori. Registro Desktop letto; scritture limitate al progetto per contratto. Nessun commit/push.

Stato contratto 28: PARZIALE. Codice menu/cartella/editor, volume e formato f2 scritto; 24 test web verdi
con configurazione minima incarichi/28-neon/vitest.config.mjs (native loader, pool threads, nessun .env).
TypeScript senza errori. Comando vitest standard: spawn EPERM; runner alternativo: require non definito.
Gradle test/APK bloccato da Accesso negato al lock nella cache utente .gradle (fuori cartella autorizzata).
Foto non prodotte: nessun emulatore attivo, APK nuovo non compilato. AVD GymWear disponibile.
#### Controlli contratto 28
- Invio settimana: parte dal relativo hook del telefono con impronta diversa; conferma n>0 prima di salvarla;
  errore registrato e nuovo tentativo alla prossima apertura. Non forza invii mentre l'app e' chiusa.
- Standard: solo tocco VIA (Libero direttamente); conto e servizio esistenti, Stop esistente interrompe la seduta.
  SharedPreferences conserva configurazioni; JSON vecchio senza lavoro resta a ripetizioni, standard corrotto usa default.
- Nessun nuovo processo, sensore o ciclo; crash/riavvio sessione e uso doppio restano al motore esistente, non riverificati.
- Controlli manuali per questo contratto, non imposti automaticamente agli altri LLM; nessun segreto trattato.
- Limite Libero: 20x20 e riposo tra esercizi come autorizzato; il motore passa al prossimo solo al tetto serie.
  Le pagine dati/Dove sono esistenti possono mostrare i totali: nasconderli richiede intervento fuori dai file UI consentiti.
- Prossimo: capo esegue Gradle e foto 454/384, verifica navigazione/ghiera e decide come nascondere i tetti del Libero.

### Contratto 29 — Codex — IN CORSO 12/12/2026
Autorizzato dal contratto: cardio aperto/chiuso e obiettivi, riuso giri 27–28, tre ritocchi menu/Libero.
Fasi: modello/configurazione JSON e test; sensori e permesso GPS; UI e risultati telefono; verifiche JVM/APK, vitest, tsc.
File: wear Cardio.kt/CardioSchermata.kt, Modello/Standard/Archivio, Preparazione/AllenamentoService,
MainActivity/Campi/Pagine/DoveSono/Recupero/Riepilogo, manifest; orologio.ts e test.
Rischi: metriche/tipi non supportati (fallback e trattino), permesso negato (avvio senza km), cache Gradle bloccata.
Nessun dispositivo, commit, push, riavvio, modifica calorie/zone o Musica. Registro Desktop letto, non modificabile fuori ambito.

#### Controlli contratto 29 (Codex, 12/12/2026)
- VIA salva le configurazioni e passa dal conto esistente; GPS chiesto solo all'aperto, negato -> avvio senza km con avviso.
- Health Services: tipo selezionato e fallback per capacita'; WALKING_TREADMILL assente nell'SDK corrente -> WALKING/RUNNING/WORKOUT.
- Il servizio controlla obiettivi ogni passo, esclude la pausa e vibra una sola volta; raggiungimento non ferma la seduta.
- Stop/Annulla chiudono i sensori della seduta con il codice esistente; il pre-aggancio puo' restare acceso entro i limiti gia' previsti.
- Impostazioni in SharedPreferences per sport; JSON vecchio resta forza, campi facoltativi null; dati assenti mostrati come trattino.
- Distanza indoor selezionabile solo dopo capacita' positive, mai cyclette. Velocita' vecchia oltre 10 s nascosta.
- Libero: nascosti totali/pallini/successivi, anche in riepilogo live e ambient; restano i tetti interni 20x20 richiesti.
- Coda risultati Archivio/Telefono trasporta gia' il JSON intero: nessuna nuova coda o procedura di consegna.
- Crash/riavvio: sessione volatile come prima, nessun recupero automatico aggiunto. Permessi e schermo tondo da provare su emulatore.
- Nessun controllo automatico impone queste regole agli altri LLM; esecuzioni test manuali, non un nuovo servizio.
- Errori strumenti: PowerShell iniziale con parentesi graffe non valido; Git status senza safe.directory respinto (usato override solo lettura).
- Gradle bloccato dal lock .gradle esterno; compilatore locale inizialmente senza annotations (corretto classpath), runner JUnit cercava classe LogicaTest inesistente (corretta enumerazione).
- Vitest: configurazione dedicata envDir:false, pool threads, loader native per non leggere .env; 25 test verdi. tsc senza errori.
- Compilazione Kotlin separata con SDK/cache locali: passa; non equivale ad assembleDebug. Build APK e foto restano al capo.
Stato contratto 29: implementazione completata; verifica PARZIALE. Kotlin completo e 123 test JVM verdi col runner locale; 25 test web e tsc verdi. Gradle/APK e foto da rifare al capo. Rapporto: incarichi/29-codex/rapporto.md. Pulizia artefatti locali rifiutata dal controllo automatico (blocked by policy); restano nella cartella incarico.

## Mappa 13/12/2026 - Orologio: musica con app e titolo che scorre; via il doppione "Personalizzato"; "Invia a La mia scheda" (DA APPROVARE)
Richiesta utente 13/12 (chat c271ffd4 e seguito).
**Obiettivo**
1. Pagina musica dell'orologio: in alto la scritta MUSICA, sotto il nome dell'app che suona sul telefono (es. Spotify, SoundCloud), poi il titolo del brano che scorre se e' lungo (artista sotto). Restano copertina, comandi e volume.
2. Impostazioni dell'orologio: tolta la voce "Personalizzato" (doppione). Resta solo "Personalizzato" nel menu, che ha gia' serie, ripetizioni, recupero e lavoro.
3. Telefono: tasto "Invia a La mia scheda orologio" su ogni allenamento (creato, personalizzato, in corso o appena finito). L'orologio lo tiene in "La mia scheda" finche' l'utente non lo toglie.
4. Sincronizzazione telefono-orologio: DA DECIDERE con l'utente (solo risultato o in diretta). Fuori da questo giro finche' non risponde.
**Cosa NON si fa:** niente cambi ai calcoli (calorie, battito, zone) ne' ai timer.
**File previsti**
- Telefono `android/app/.../OrologioListener.java`: il messaggio di stato aggiunge in fondo il nome dell'app (`PackageManager.getApplicationLabel` dal `MediaController.getPackageName()`). Le versioni vecchie dell'orologio ignorano il campo in piu'.
- Orologio `Musica.kt` (lettura campo 8 `app`), `MainActivity.kt` (PaginaMusica: intestazione + titolo con `basicMarquee`; Impostazioni: via la voce Personalizzato).
- Punto 3: `src/features/orologio/azioni.ts` + pagine allenamento del telefono (`Workout`/`Runner`/Libreria) e `Archivio.kt` (le schede "mie" non vengono cancellate quando arriva la settimana del Coach).
**Fasi e prova di fine**
- F1 (punti 1-2): gradle test + build; foto dall'emulatore della pagina musica (titolo lungo che scorre) e delle Impostazioni senza la voce. Poi Play test interno (telefono + orologio) solo dopo l'ok dell'utente.
- F2 (punto 3): vitest + tsc + gradle; prova con adb: invio dal telefono, la scheda compare nell'orologio e resta dopo la settimana del Coach.
**Rischi:** il nome dell'app arriva solo col telefono aggiornato (si mostra "Musica" senza nome finche' manca); titolo che scorre = schermo che si ridisegna: scorre solo con la pagina visibile.
**Controlli (avvocato del diavolo):** chi parte: l'utente apre la pagina musica, il telefono risponde; chi verifica: le foto + la prova vera al polso; se il nome dell'app manca la pagina non si rompe (campo vuoto); niente da spegnere (nessuna attivita' automatica nuova).

## Mappa 13/12/2026 16:05 - Diretta telefono<->orologio: avvio senza attesa e secondi regolari (DA APPROVARE)
Prova reale utente 13/12 15:46: orologio partito subito, telefono a lungo su "Collego l'orologio..."; poi secondi a scatti (58-57-58-59).
Analisi: capo (Opus) + Neon 33 (incarichi/33-neon/risposta.md), verificata sul codice.
**Cause**
1. Scatti: `OrologioDiretta.tsx` all'arrivo di un pacchetto aggiorna `arrivo` ma non `ora` (aggiornata ogni 250 ms) -> `floor((ora-arrivo)/1000) = -1` per un attimo -> il numero torna indietro. In piu' l'orologio manda secondi interi troncati e il telefono non scarta pacchetti vecchi (`t`).
2. Attesa: le richieste veloci del telefono (0 / 1,2 / 3 s) cadono durante il 3-2-1 (servizio non ancora partito, risposta "non attivo"); poi solo ogni 10 s. Gli errori di invio sono ignorati; la ricezione passa solo dal WearableListenerService (su OnePlus puo' arrivare in ritardo).
**Cosa si fa**
- Telefono `OrologioDiretta.tsx`: orologio locale che non va mai indietro, ancorato ai millisecondi dell'orologio, riallineato solo a cambio fase/pausa/comando o scarto > 350 ms; recupero con arrotondamento come sull'orologio; scarta pacchetti con `t` piu' vecchio; finche' non arriva il primo stato chiede ogni 1,5 s; attesa massima di avvio 20 s; 2 s di grazia prima di "Fuori portata" al ritorno dallo schermo spento.
- Orologio `Diretta.kt` + `AllenamentoService.kt`: manda anche `trascorsoMs`, `recuperoMs`, `riposoMs`, battito provvisorio, lavoro Tabata/HIIT e dati cardio (distanza, velocita'); invio subito al primo stato del servizio.
- Telefono plugin `OrologioPlugin.java`: con l'app aperta ascolta i messaggi dell'orologio direttamente (non solo dal servizio di sistema), senza doppioni; all'avvio su orologio manda subito la richiesta di diretta.
**Cosa NON si fa:** niente cambi a calcoli (calorie, zone), timer dell'orologio, batteria (sempre 1 invio al secondo solo con la pagina aperta).
**Prova di fine:** vitest + tsc, gradle test + build; poi prova reale via adb: Inizia dal telefono -> diretta visibile entro ~2 s dopo il 3-2-1; video/foto in sequenza del telefono: secondi mai all'indietro per 2 minuti, recupero allineato all'orologio (+-1 s).
**Controlli:** chi parte: la pagina diretta aperta; chi verifica: test sul calcolo del tempo + prova adb; se l'orologio e' lontano: "Fuori portata" dopo la grazia, nessun blocco; si spegne chiudendo la pagina (la diretta sull'orologio scade da sola dopo 30 s).

## Mappa 13/12/2026 17:00 - GymBuilder per Garmin Forerunner 255 Music, prima versione (OK UTENTE 17:05, con Tabata e Personalizzato)
Richiesta utente 13/12: orologio Garmin FR255 Music (in prestito, NON touch, 5 tasti), allenamento coi tasti a mani bagnate.
Pareri: capo (Opus, CAPO.md 16:50) + Neon 36 (`consegne/...neon-71948392/incarichi/36-neon/risposta.md`): d'accordo sull'architettura.
**Obiettivo v1:** l'orologio riceve le sedute del Coach e ha anche TABATA e PERSONALIZZATO (serie, ripetizioni, recupero, tempo di lavoro regolabili coi tasti; richiesta utente 13/12 17:05), guida serie/recupero coi tasti, misura battito/zone/calorie, salva il
risultato in GymBuilder (storico) e anche in Garmin Connect. Funziona offline in palestra; sincronizza quando c'e' il telefono.
**Cosa NON si fa nella v1:** diretta e comandi dal telefono (su Garmin sarebbe lenta, 3-8 s: si valuta dopo), inserire
ripetizioni/peso coi tasti (si correggono nello storico), cardio GPS/Tabata avanzati, musica, pagine personalizzate.
**Architettura**
- App Connect IQ (linguaggio Monkey C) in `garmin/` dentro questo repository; prove su simulatore SDK modello fr255m.
- Collegamento: l'orologio usa Internet del telefono tramite l'app Garmin Connect (`makeWebRequest`) verso endpoint HTTPS di
  GymBuilder (`api/garmin-*.js`, validi sia su server-locale sia su Vercel). Niente SDK Garmin nell'APK Android.
- Abbinamento senza password: l'orologio mostra un codice di 6 cifre, l'utente lo scrive in GymBuilder (pagina Orologio ->
  "Collega Garmin"), il server da' all'orologio un gettone revocabile (tabella `garmin_devices` con solo l'impronta del gettone).
- Tasti (come la forza nativa Garmin): BACK/LAP = serie fatta / salta recupero / inizia; START = pausa e menu (Riprendi, +15 s,
  Termina e salva, Annulla); SU/GIU' = pagine; SU lungo = menu rapido. LIGHT e GIU' lungo restano di Garmin.
- Battito e calorie: sessione di allenamento Garmin (forza) -> battito, calorie e file FIT; zone come oggi (`orologio.ts`).
- Memoria piccola (~128 KB): solo le sedute del Coach, una alla volta in memoria; grafica ad alto contrasto 64 colori.
**Fasi e prova di fine**
- F0: SDK Garmin installato sul PC + scheletro: sul simulatore fr255m timer 1 s, tasti, vibrazione/bip. (serve l'account Garmin dell'utente per scaricare l'SDK)
- F1: motore serie/recupero con 1 scheda di prova, 3 pagine. Prova: simulatore, poi sul FR255 vero via cavo USB: 3 serie con
  bip e attivita' visibile in Garmin Connect.
- F2: abbinamento + sedute dal Coach + risultato nello storico senza doppioni. Prova: seduta scaricata, fatta, nello storico.
- F3 (facoltativa): beta privata sullo store Garmin per aggiornare senza cavo (chiedere ok prima di pubblicare).
**Da verificare prima del codice:** memoria esatta del fr255m, certificato HTTPS del server accettato da Garmin Connect,
tasto BACK davvero intercettabile sul 255 vero, calorie totali vs attive.
**Rischi:** orologio in prestito (niente modifiche al suo sistema: si installa solo un'app, si toglie quando si vuole);
server di casa (Funnel) spento = niente sincronizzazione (l'allenamento resta in coda sull'orologio).
**Controlli:** sincronizzazione parte all'apertura dell'app e a fine allenamento; chi verifica: risposta del server + storico;
se fallisce: risultato resta in coda e l'orologio lo dice; si spegne togliendo l'app e revocando il gettone in GymBuilder.
**Aggiunta 13/12 17:15 (richiesta utente):** Tabata, Personalizzato e il resto si configurano anche dal TELEFONO, e "Avvia" sul
telefono fa partire l'allenamento sull'orologio, per Garmin e per gli altri sistemi futuri (Amazfit...). Su Garmin:
- configurazione dal telefono -> salvata sul server -> l'orologio la scarica alla sincronizzazione (anche in Personalizzato/Tabata);
- avvio dal telefono: via Connect IQ Mobile SDK nell'app Android (`openApplication` + messaggio "avvia <id>"): sull'orologio
  compare la richiesta di apertura e l'allenamento parte. E' la parte a rischio su Android/OnePlus (Neon 36): fase F4 dedicata
  con prova reale; se non affidabile, ripiego: l'allenamento avviato dal telefono e' gia' pronto in cima all'app Garmin.
- F4: avvio dal telefono + configurazione dal telefono. Prova: premo Avvia sul telefono -> parte sul FR255 entro pochi secondi.

## Mappa 13/12/2026 17:25 - Aggiornamento OBBLIGATORIO su telefono, orologio Wear OS, Garmin e futuri (DA APPROVARE)
Richiesta utente: se c'e' una versione nuova compare "Aggiornamento" e va fatto per forza: senza, l'app non parte.
Oggi: telefono = aggiornamento Play FLESSIBILE (facoltativo, `ApkUpdaterPlugin.java`); orologio = avviso se e' piu' vecchio del
telefono (`Versione.kt`), ma si puo' ignorare.
**Cosa si fa**
- Telefono (Play): aggiornamento IMMEDIATO di Google Play (schermata piena che non si puo' saltare); se Play non lo propone ma
  il server dice che c'e' una versione minima piu' alta, schermata "Aggiorna" che apre il Play Store e blocca l'app.
- Orologio Wear OS: se il telefono ha una versione piu' nuova (regola gia' esistente orologio = telefono + 1) o il server indica
  una minima piu' alta: schermata "AGGIORNAMENTO" con un tasto che apre il Play Store dell'orologio; l'app non avvia allenamenti.
- Garmin e futuri: l'orologio legge la versione minima dal server alla sincronizzazione; se e' indietro mostra "Aggiorna da
  Garmin Connect" e non avvia (gli aggiornamenti Garmin arrivano dallo store Garmin/beta).
- Un solo posto per la "versione minima": file sul server (`/api/versione-minima`, per piattaforma), aggiornato dallo script
  `play-bundle.ps1` al rilascio.
**Eccezioni di sicurezza:** mai bloccare durante un allenamento in corso (si blocca al successivo avvio, il risultato in corso
si salva comunque); senza Internet/server: non si blocca (si controlla alla volta dopo), per non lasciarti senza app in palestra.
**Prova di fine:** telefono e orologio con versione vecchia -> schermata obbligatoria; dopo l'aggiornamento parte normale;
allenamento in corso non interrotto; senza rete parte.
**Controlli:** chi parte: apertura dell'app; chi verifica: test + prova con versione minima alzata a mano sul server;
se il server sbaglia numero si blocca tutto: lo script lo alza solo dopo che Play ha accettato la release.
**Correzione tasti 13/12 17:25 (utente, sostituisce quella delle 17:20):** "serie fatta" con BACK/LAP **e con LIGHT**
(in alto a sinistra), NON con SU. SU/GIU' restano per le pagine. LIGHT: di norma Garmin lo tiene per la luce e non lo passa
alle app -> da verificare su simulatore e 255 vero; se non arriva all'app si dice all'utente.
**Prova sul FR255 vero 13/12 18:15 (utente):** LIGHT NON arriva all app (lo tiene Garmin per la luce); il resto dei tasti funziona. Serie fatta = solo BACK/LAP. Il ramo KEY_LIGHT resta nel codice (innocuo).
**Aggiunte utente 13/12 18:35 (Garmin):**
- Niente "Serie 1" all'avvio: registrare come allenamento generico (SUB_SPORT_GENERIC), non Forza. OK utente.
- "La mia scheda" sul 255 = TUTTA la scheda settimanale scelta sul telefono (es. Gambe, Pull A, Push A, Pull B, Push B), copiata
  sull'orologio e usabile SENZA telefono e senza rete: scelgo la sessione sull'orologio e parte.
- A fine allenamento il risultato va nello storico di GymBuilder (Storico -> Allenamenti, con giorno e ora): esercizi, serie,
  ripetizioni/tempo, durata, battito medio/max, calorie. Si vede solo sul telefono. Se offline, parte appena c'e' rete.
**Aggiunte utente 13/12 18:45 (Garmin, pagine in allenamento):** stesso schema delle pagine Wear OS, adattato a 260 px e tasti:
esercizio (nome, serie x di y, quante mancano, ripetizioni/tempo di esecuzione, tempo trascorso), recupero, battito (attuale,
minimo, medio, massimo), zone con nome (riposo, brucia grassi, aerobica, anaerobica, massimo), ora reale piccola in alto.
Musica: Connect IQ NON permette a un'app di comandare la musica del telefono (manca l'API); si prova il controllo musica di
sistema del 255 (tasto GIU' tenuto premuto) mentre GymBuilder e' aperto. Se il firmware non lo apre sopra l'app, lo si dice.
**Riscaldamento (utente 13/12 21:25), Wear OS e Garmin:** resta una fase che finisce quando lo dice l'utente (tasto o tocco), durata
libera (10-15 min...). Pagina dedicata: scritta grande RISCALDAMENTO, timer che conta in avanti, calorie, battito; in basso
"Tasto: inizia" (Wear) / "LAP: inizia" (Garmin). Poi la prima pressione successiva e' la prima serie.
**Prova utente 13/12 sera (Garmin) - correzioni:** pagine: Allenamento (esercizio che diventa recupero, niente pagina recupero
separata), Battito (cuore rosso, numero bianco, min/med/max, kcal attive e totali arancioni), Zone (con intervallo di battiti per
zona e tempo), Dove sono (esercizio e serie x/y). Riscaldamento sempre prima pagina per le sedute di scheda/Coach (Garmin e Wear OS).
Con Suono no nessun beep (anche l'avviso giro del firmware).
**Colori battito e calorie (utente 13/12 sera, Garmin e Galaxy Watch):** cuore ROSSO con numero BIANCO; kcal con FIAMMA GIALLA e numero/scritta BIANCHI. Ovunque compaiano (riscaldamento, pagina calorie/battito, recupero).

## Mappa 15/12/2026 23:30 - Orologio: la fiammella mostra le kcal TOTALI degli allenamenti GymBuilder di oggi (OK UTENTE 23:35)
**Obiettivo (decisione utente 15/12 sera):** sul quadrante, nel riquadro della fiammella, la somma delle **calorie totali** degli
allenamenti GymBuilder di oggi (es. gambe = 492). Due allenamenti nello stesso giorno si sommano. A mezzanotte riparte da 0.
Il movimento del resto della giornata NON interessa: niente piu' stime della giornata, niente dati di Samsung nel riquadro.
Lo stesso numero anche nell'app del telefono. Samsung Health resta solo per vedere gli allenamenti (arrivano da Health Connect).
**Non si fa:** cambio di app salute (Google Fit in dismissione, app Oppo non va col Galaxy Watch); calorie attive nel riquadro.
**Architettura:**
- Fonte unica = storico di GymBuilder (Supabase `completed_workouts`, kcal totali in `[dati-orologio]` delle note).
- Telefono: calcola "kcal totali di oggi" dallo storico e lo manda all'orologio (DataItem `/kcal-oggi`: data + somma + elenco id).
- Orologio: a fine allenamento aggiunge subito il proprio risultato (stesso id, senza doppioni), poi si allinea al telefono.
- `CalorieComplicazione.kt`: testo corto = somma totali (es. "492"); lungo = "Allenamenti oggi 492 kcal"; nessun allenamento = "0".
  Si tolgono la stima di `Fisiologia.stimaCalorieAttivitaGiorno` e l'ascolto passivo CALORIES_DAILY (`CalorieGiorno.kt`).
- App: riga "Oggi: 492 kcal" (Home/Storico), stessa somma.
- Allenamenti senza battito (solo telefono, nessuna fascia): NON contano, le calorie non si calcolano (decisione utente 23:35).
**File previsti:** wear `CalorieComplicazione.kt`, `CalorieGiorno.kt` (semplificato), `Telefono.kt`/listener; mobile `OrologioListener.java` o
plugin Orologio (invio `/kcal-oggi`), `src/features/orologio/` (somma di oggi), pagina Home o Storico; test JVM del formato.
**Fasi e prova di fine:**
1. Somma di oggi nell'app -> test unitario (2 allenamenti, mezzanotte, nessuno) + riga visibile nell'app (foto a 412 px).
2. Riquadro orologio -> test JVM formato + emulatore GymWear: dopo un allenamento di prova il riquadro cambia.
3. Rilascio Play telefono+orologio (versioni abbinate, stavolta ENTRAMBE subito) -> sull'orologio vero il riquadro mostra 492 per oggi.
4. (Facoltativa) reinvio a Health Connect dell'allenamento "Legs" del 15/12 e cancellazione della registrazione manuale Samsung da 856 kcal.
**Rischi:** quadrante che aggiorna il riquadro in ritardo (limite di sistema ~5 min); data a cavallo di mezzanotte; orologio senza
telefono vicino (vale la somma locale); albero di lavoro gia' con modifiche non committate di prima: verificarle prima di partire.
**Controlli:** parte a fine allenamento e all'apertura/sincronizzazione dell'app; verifica = test + prova sull'orologio vero;
se l'invio al telefono fallisce resta la somma locale dell'orologio (nessun avviso: da dire all'utente); si spegne
togliendo il riquadro dal quadrante.
**Stato 15/12 23:55:** F1 fatta (`src/features/orologio/kcalOggi.ts` + test 3/3, riga in Home; vitest 538/538, tsc ok).
F2 fatta (`wear/KcalOggi.kt`, `CalorieComplicazione.kt` riscritto, test JVM `KcalOggiTest` 9/9; ascolto passivo CALORIES_DAILY
spento con `CalorieGiorno.spegniPassivo`). Plugin `Orologio.inviaKcalOggi` (DataItem `/gymbuilder/kcal-oggi`), inviato all'apertura,
al ritorno in primo piano e dopo ogni seduta salvata. Pacchetti 59912490 (telefono) e 59912491 (orologio). F3: pubblicati su Play test interno alle 23:48 (telefono e orologio, "Disponibile per i tester interni"); manca la prova sull orologio vero.
F4 NON fatta: per riscrivere "Legs" in Health Connect con 492 kcal serve un reinvio dallo storico (non ancora scritto); la
registrazione manuale Samsung da 856 kcal resta finche' non c'e'.

## Mappa 16/12/2026 00:30 - Battito a riposo dalla notte (Health Connect) al posto di quello "imparato" in allenamento (OK UTENTE 00:35)
**Problema:** calorie attive a 0 camminando. Causa: attive = %riserva cardiaca sopra il battito a riposo; il riposo "misurato"
dall'orologio (minimo stabile DURANTE gli allenamenti, media 70/30) e' salito a 81, mentre di notte Samsung misura 63-77
(Health Connect, notte del 15/12: minimi orari 77, 75, 67, 72, 63). Decisione utente 16/12 00:25: strada 2 (dalla notte).
**Verificato:** Samsung Health scrive in Health Connect la frequenza cardiaca circa ogni 10 minuti, anche di notte (se l'orologio
e' al polso). Il battito a riposo come dato a se' NON c'e' in Health Connect.
**Cosa si fa:**
- Telefono (`SaluteConnect.kt`): permesso di LETTURA `READ_HEART_RATE` (si aggiunge alla richiesta esistente, si accetta una volta);
  funzione che legge i campioni delle notti degli ultimi 7 giorni (00:00-07:00 locali): per ogni notte con almeno 6 campioni il 10o
  percentile; risultato = mediana delle notti, limitata 40-100. Nessuna notte valida = nessun valore (si resta come prima).
- Plugin `Orologio.saluteRiposoNotte()` -> { bpm, notti }; la pagina lo chiede all'apertura (max 1 volta ogni 6 ore) e lo salva nel
  profilo orologio come `fcRiposoNotte`; parte con il profilo verso l'orologio (allenamenti e schede).
- Priorita' ovunque (telefono `fcRiposoProfilo`, orologio `Fisiologia.fcRiposoReale`, Garmin escluso perche' usa il suo):
  inserito a mano > notte > imparato in allenamento > 60. Con il valore della notte l'orologio NON aggiorna piu' quello imparato.
- Riepilogo: fonte "notte" mostrata come "dalla notte".
**Non si fa:** lettura in sottofondo (serve un permesso in piu'), sonno preciso dalle sessioni di Samsung (finestra fissa 00-07).
**Fasi e prova:** 1) calcolo puro + test (notti finte, artefatti, nessuna notte); 2) permesso + lettura vera sul telefono: valore
nel registro (atteso ~65); 3) orologio: test JVM priorita'; 4) Play telefono+orologio insieme; prova: Libero camminando -> attive > 0.
**Rischi:** l'utente non accetta il permesso (si resta come prima, nessun errore); notti senza orologio (valore delle altre notti);
Health Connect legge solo con l'app aperta (va bene: si aggiorna all'apertura).
**Controlli:** parte all'apertura dell'app; verifica = registro + riepilogo che dice "dalla notte"; se fallisce resta il valore
vecchio (muto, scritto nel registro errori dell'app); si spegne togliendo il permesso di lettura in Health Connect.
**Stato 16/12 00:40:** fatto lettura `READ_HEART_RATE` (`SaluteConnect.calcolaRiposo` + `riposoNotte`, test JVM `RiposoNotteTest` 5/5),
plugin `saluteRiposoNotte`, JS `riposoNotte.ts` (max ogni 6 ore, test), priorita' inserito > notte > misurato su telefono e orologio
(`Fisiologia.fcRiposoReale`), riepilogo "dalla notte". vitest 540/540, tsc ok, test Android app+wear tutti verdi (eslint: 3 errori
gia' presenti prima, non toccati). Pubblicati su Play test interno 59912584 (telefono) e 59912585 (orologio). Da provare: permesso accettato, valore ~65, attive > 0 camminando.
**16/12 00:55 correzioni dopo la prova sull'orologio:**
- Il Libero e le schede avviate dall'orologio usavano il profilo arrivato con le schede, rimandate solo se cambiava il programma:
  il battito della notte non arrivava. Ora l'impronta delle schede include `fcRiposoNotte` e l'evento `gymbuilder:profilo-orologio`
  le rimanda (web, gia' attivo da gym.redapp.dev). Anche: senza valore della notte si riprova a ogni apertura (non dopo 6 ore).
- Battito lento ad agganciarsi (segnalato dall'utente): ipotesi = `spegniPassivo` (clear del servizio passivo CALORIES_DAILY a ogni
  avvio) in concorrenza con la callback passiva HEART_RATE_BPM della Preparazione. Ripristinata la registrazione di prima
  (MainActivity avvio/permessi + ricevitore boot/aggiornamento); `spegniPassivo` tolta. NON ancora provato sull'orologio vero.
- Pagine del Libero: verificate con foto (00:46): pagina 2 = durata + kcal attive + kcal totali; nessun difetto di visualizzazione.
- Pubblicati 59912620 (telefono) / 59912621 (orologio) su Play test interno.

## Mappa 16/12/2026 01:15 - Tocco sulla fiammella del quadrante -> calorie di oggi (OK UTENTE 01:20)
Oggi il tocco apre il menu di GymBuilder. Si apre invece una pagina "Oggi": kcal totali di oggi (stessa somma della fiammella)
e l'ultimo allenamento con durata e kcal (da `Archivio.ultimoRiepilogo`); tasto Indietro torna al quadrante.
File: `CalorieComplicazione.kt` (extra nell'intent), `MainActivity.kt` (apre la pagina), test JVM del testo. Serve una versione
orologio+telefono su Play. Prova: tocco sulla fiammella dall'orologio vero, foto.
- Pubblicati 59912652/59912653 (pagina Oggi) su Play test interno.

## Mappa 16/12/2026 16:15 - GymBuilder Garmin: calorie e zone dal Garmin (OK UTENTE 16:15, vale per tutti i Garmin)
**Obiettivo:** sull'app Connect IQ (`garmin/`, tutti i modelli del manifest, 255 compreso) i numeri coincidono con Garmin Connect.
1. **Calorie attive** = calorie della seduta calcolate dal Garmin (`Activity.getActivityInfo().calories`, Firstbeat/VO2max)
   meno il consumo a riposo (BMR) dei minuti della seduta: oggi questo e' solo il ripiego (`ZoneCardio.getCalorieAttive`),
   diventa la prima scelta; la stima GymBuilder dal battito resta ripiego se il Garmin non da' calorie. Mai sotto 0, mai sopra il totale.
2. **Zone Z1-Z5** dalle zone impostate nell'orologio (`UserProfile.getHeartRateZones(UserProfile.HR_ZONE_SPORT_GENERIC)`,
   6 soglie); se assenti/non valide, formula attuale (% del massimo). Tempi in zona e storico usano le stesse soglie.
3. **Tipo attivita'** salvata: `SUB_SPORT_STRENGTH_TRAINING` (Allenamento della forza) invece di generico.
**Cosa NON si fa:** nessun cambio a Wear OS/telefono/sito; nessuna scrittura di calorie nel Garmin (non possibile).
**File:** `garmin/source/ZoneCardio.mc`, `SessioneAllenamento.mc`, eventuale lettura zone; test in `MotoreSequenzaTest.mc`.
**Prova:** build `-w -l 3` su tutti i modelli del manifest, test monkeydo verdi su fr255m e venux1; poi seduta vera sul Garmin:
attivita' "Allenamento della forza" in Garmin Connect, kcal attive GymBuilder = kcal attivita' Garmin - BMR del tempo, zone uguali.
**Rischi:** dispositivi vecchi senza `getHeartRateZones` (si usa `has`); calorie Garmin 0 nei primi minuti (ripiego).
**Controlli:** parte a ogni seduta; verifica = test + confronto con Garmin Connect fatto dall'utente; se fallisce restano i valori
di prima (ripiego), nessun crash; si torna indietro ricopiando il .prg precedente.

## Controlli 23/12/2026 - swipe destro e correzione sul polso
GymBuilder: via la schermata ripetizioni/peso aperta col tocco (Galaxy e Venu; si corregge dal telefono, scelta utente 23/12) e swipe destro che segnava la serie sul Venu. Causa dai registri: KEY_ESC finto 6-9 ms dopo la pressione e prima di onDrag; ora se l'intervallo e' < 60 ms si aspettano 250 ms e un trascinamento annulla. Prove: Galaxy 211/211 + tocco singolo e doppio nell'emulatore; Garmin 111/111 su venux1 e fr255m, tempi dello swipe presi dai registri. NON ancora provato al polso. File in consegne/2026-12-11-swarm...71948392/pronto-133 (Venu 462268 byte, FR255 573372). Restano: copia col cavo, ok utente per pubblicare il Galaxy, prova al polso, riavvio server 3001, commit.
- Chi lo fa partire: il gesto dell utente sul Venu. Chi verifica: test IndietroVenuTest e prova al polso (da fare). Se fallisce: una serie segnata in piu, visibile a schermo; si rimedia con Non sei qui.
- Caso scomodo: tasto vero premuto in meno di 60 ms e subito un tocco strisciato entro 250 ms: la serie non viene segnata, si ripreme.
