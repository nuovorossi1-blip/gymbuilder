# PIANO — Numeri, scritte e icone stile "foto di Ale" sugli orologi MIP (21/12/2026)

## Obiettivo
Sugli orologi MIP (Forerunner 255, 255S, 255 Music, 255S Music, 955) cambiare SOLO:
1. il font dei numeri (timer, battito, kcal, serie...) -> stile Roboto Condensed Regular come in
   `image_11bf45c5.jpg` (mail di Ale del 21/12/2026 15:00);
2. il font delle scritte (titoli come RISCALDAMENTO, "Prossimo:", "LAP: inizia", bpm, menu) -> stesso stile,
   Roboto Condensed, come le etichette TEMPO / SERIE / KCAL della foto;
3. le icone accanto ai numeri (cuore, fiamma) -> disegnate come nella foto (cuore rosso pieno e tondo).
Impaginazione, colori, parole, logica e tasti restano come oggi (scelta utente: "mi piacciono").

## Cosa NON si fa
- Niente modifiche a Venu X1, FR265/965/970/570 (AMOLED), al telefono o al sito.
- Niente cambi di posizioni, colori o parole: cambia solo il carattere con cui sono scritte.

## Architettura
- Font bitmap Connect IQ (`.fnt` + `.png`) generati da Roboto Condensed Regular (licenza Apache 2.0,
  file messo nel repo con la licenza), per i numeri solo cifre e `: / . -`; per le scritte lettere, accenti e simboli usati, in 3-4 altezze uguali a quelle dei
  FONT_NUMBER di sistema usati oggi su 260 px (FR255/955) e 218 px (FR255S).
- Script ripetibile `garmin/tools/genera_font_numeri.py` che crea i font.
- `Grafica.mc`: una funzione sceglie il font personalizzato al posto di FONT_NUMBER_* solo sui MIP;
  `estensioneVerticale` misura anche i nuovi font.
- Icone: bitmap piccole (cuore, fiamma gialla, fiamma arancione) per 260 e 218 px al posto dei poligoni.

## Fasi e prova di fine
1. Generatore font + font nel repo -> i file si compilano (build FR255 e FR255S senza errori).
2. Numeri col nuovo font -> foto simulatore FR255 e FR255S: riscaldamento, serie, recupero; cifre non tagliate,
   centrate come oggi.
3. Icone -> foto delle stesse pagine; confronto con la foto di Ale.
4. Test esistenti (`c17-test.sh`) passano; memoria usata ancora lontana dal limite (oggi ~120/763 kB).

## Rischi
- Font troppo largo: "00:00" deve stare nella stessa larghezza di oggi, altrimenti si riduce l'altezza.
- MIP ha pochi colori: niente sfumature nelle icone.
- Modifiche di stamattina (lavoro "tocco-venu") ancora non salvate su git negli stessi file: si salvano
  prima, separatamente, dopo averle verificate.

## Decisioni dell'utente
- 21/12/2026: cambiare solo icone, font dei numeri e font delle scritte; stile Roboto Condensed / Garmin.

- 21/12/2026: misure come nella foto di Ale (schermo della foto 664 px -> 260 px): etichette 10 px, numeri medi 31 px,
  battito 42 px, timer grande 44 px (255S: 9/26/35/36). Gli altri testi senza modello nella foto restano alti come oggi,
  ma con tratto Regular. Tabella completa: `consegne\2026-12-21-gymbuilder-font-mip\contratto.md`.
- I menu di sistema (La mia scheda, Pausa, Non sei qui?, Menu rapido) usano il carattere di Garmin e non cambiano in questa fase.

## Stato
- 21/12/2026: ok utente. Prima corretto e salvato (commit 0666640) il lavoro Venu di stamattina: BACK/LAP sui tondi
  non segnava piu' la serie (onBack consumato). Fase 1-3 affidate a Sonnet (contratto 1).

## Aggiunte 21/12/2026 (utente)
- Pagina principale (campi TIMER, SERIE, CALORIE_ATTIVE, BATTITO) ridisegnata come la foto `consegne/2026-12-21-gymbuilder-font-mip/modello-principale.jpg`:
  TEMPO, SERIE | KCAL ATT., barra zone su linee DRITTE, cuore + battito grande. Contratto 2 (Sonnet).
- Kcal scritte (`KCAL ATT.`, `KCAL TOT`) al posto delle fiammelle su tutte le pagine MIP.
- Dopo: tutte le altre pagine nello stesso stile della principale (contratto 3, da scrivere dopo la foto della principale).
- 21/12/2026: etichette calorie solo `ATT.` e `TOT` (non KCAL ATT./KCAL TOT).
- 21/12/2026 (utente, approvata): misure delle scritte in base al numero di riquadri della pagina, uguali fra pagine con lo
  stesso numero. 255 (260 px): 1-2 riquadri etichette 14 / numeri 43 / grandi 62; 3: 12/37/53; 4 (principale): 10/31/44 (battito 42);
  5: 9/26/37; 6: 8/23/33. 255S in proporzione (x 218/260). Eccezione: un testo lungo (nome esercizio) che non sta nel suo
  riquadro scende di misura e va su 2 righe, intero, mai puntini; il resto della pagina non cambia. Contratto 4 dopo il 3.
- 22/12/2026 (utente, foto dal polso: scritte Rajdhani troppo sottili): scritte col carattere di Garmin, solo i numeri restano Rajdhani (source-mip/Caratteri.mc, slot 0-4 -> sistema). Test 65/65 fr255m e fr255sm, foto in consegne/2026-12-21-gymbuilder-font-mip/foto4. Sul 255S la pagina zone mostra Z5..Z1 senza nomi (non ci stanno).
- 22/12/2026 (utente): pagina a 3 riquadri con DURATA in alto: il numero a tutta larghezza ha la sua misura (fino a FONT_NUMBER_HOT), grande come il timer di TEMPO/RISCALDAMENTO; non piu' legato all'altezza comune. Test 65/65 fr255m e fr255sm, foto durata-grande.png.
