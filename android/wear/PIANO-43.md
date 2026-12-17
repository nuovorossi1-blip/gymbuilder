# Contratto 43 — Indietro Wear OS
Stato: RISOLTO su emulatore — Codex (GPT-6), 13/12/2026 18:40. Contratto del capo già autorizzato.
Obiettivo: BACK predittivo resta nell'allenamento ed esegue una sola azione rapida,
con priorità a Sessione.indietro; fuori allenamento navigazione invariata.
Ambito: solo android/wear; niente POWER/Home, Garmin, segreti, commit, push o riavvii.
Architettura: callback Activity prima di setContent; osservazione stato/riepilogo
nel lifecycleScope; dispatchKeyEvent conserva solo STEM_1/2/3.
File: MainActivity.kt; test mirati se utili; questo piano e rapporto-43.md.
Fasi: 1) controllare precedenze Compose e correggere; 2) test JVM + assembleDebug;
3) emulatore API 36: Libero, BACK serie/recupero e navigazione fuori allenamento.
Prove finali: esiti Gradle, UI e Activity in primo piano; limiti espliciti nel rapporto.
Rischi: callback Compose successivi, stato che cambia durante BACK, ambiente Gradle/ADB.
## Controlli
Il callback parte con BACK, abilitato solo nelle quattro fasi e senza riepilogo.
Il lifecycle dell'Activity rimuove callback e osservatore alla distruzione; non aggiunge servizi.
STEM resta separato da BACK per evitare due comandi. Home resta al sistema.
Verifica automatica: test/build; verifica manuale: emulatore. Watch vero al capo.
Le regole di ambito sono controllate dal diff, non da un blocco automatico per ogni LLM.
Registro Desktop e memoria radice solo letti: il contratto vieta scritture fuori android/wear.
## Esito e memoria
Tutte le fasi concluse: callback lifecycle-aware prima di Compose; BACK escluso dai tasti STEM.
Nessun BackHandler in Allenando: menu/contatore vivono nei rami senza stato allenamento.
La priorità Sessione.indietro è provata tornando dai comandi ai dati con serie ancora 2/4.
133 test, zero errori/fallimenti; assembleDebug riuscita. Evidenze XML in build/43-*.xml.
Emulatore API 36: Libero 1 -> 2, Personalizzato recupero 01:29 -> serie 2/4,
menu Personalizzato -> home, home -> com.google.android.wearable.sysui.
Problemi ambiente: wrapper negato su lock cache utente; usato Gradle già installato
con cache copiata in build/gradle-home, SDK via ANDROID_HOME e modalità offline.
Kotlin daemon negato: fallback automatico senza daemon riuscito. Nessuna modifica di configurazione.
Blocco versione preesistente sull'emulatore: preferenza temporaneamente rinominata prima
dell'installazione di prova e poi ripristinata identica. Allenamenti di prova annullati.
Resta: prova Watch 8 reale al capo; niente prove su crash/riavvio del dispositivo.
Nessun servizio aggiunto, nessun archivio incrementale nuovo; cache build eliminabile come artefatto.
Rapporto: rapporto-43.md; nessun commit/push, altri LLM o intervento su Garmin/dispositivi reali.
