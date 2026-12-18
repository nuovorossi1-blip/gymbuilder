# PIANO - Orologio bloccato solo se cambia il "protocollo" (18/12/2026, ok utente)

Problema: l'app Wear si blocca su "AGGIORNAMENTO" se versionCode orologio < telefono + 1. Ogni versione del telefono
su Play blocca l'orologio finche' Google non approva anche la versione Wear (18/12: telefono 59920352, orologio
59917085 -> ciclo "Aggiorna/Apri").
Cosa si fa: numero PROTOCOLLO (oggi 1) uguale in `wear/.../Versione.kt` e `app/.../VersioneOrologio.java`, scritto
da entrambi nel Data Layer (chiave long "protocollo"). L'orologio si blocca solo se il protocollo del telefono e'
piu' alto del suo (o se la minima del server lo chiede, come prima). Il telefono apre il Play dell'orologio solo se il
protocollo dell'orologio e' piu' basso del suo (0 = orologio vecchio che non lo dice -> come prima, una volta per versione).
Cosa NON si fa: niente modifiche a grafica, allenamento, server.
Regola per il futuro: alzare PROTOCOLLO (in tutti e due i file) SOLO quando cambia il formato dei dati scambiati.
Fasi: 1) Sonnet scrive (contratto 1). 2) capo: diff, `gradlew :wear:testDebugUnitTest :wear:assembleDebug :app:assembleDebug`.
3) pacchetti Play nuovi (`scripts/play-bundle.ps1`), l'utente carica telefono+orologio su Play (test interno).
Limite noto: l'orologio oggi installato (59917085) ha la regola vecchia: resta bloccato finche' non riceve la versione nuova.
Controlli: il blocco lo decide l'app all'avvio e a ogni messaggio del telefono; se il Data Layer non risponde vale
l'ultimo protocollo salvato (all'inizio 0 = non blocca). Si spegne riportando la regola com'era (git).
Stato 18/12 19:20: contratto 1 (Sonnet) verificato dal capo: diff conforme, gradle wear test+assemble e app assemble ok,
180 test, 0 falliti (VersioneTest 9). Pacchetti Play: dist-play/gymbuilder-telefono-59920598.aab e -orologio-59920599.aab.
Da fare (utente): caricarli su Play Console (test interno), telefono e Wear OS; poi aggiornare l'orologio dal Play.
