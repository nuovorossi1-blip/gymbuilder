import Toybox.Activity;
import Toybox.ActivityRecording;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Position;
import Toybox.System;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;

//! Controller della seduta attiva: collega MotoreSequenza, ActivityRecording (FIT),
//! sensori battito/calorie, avvisi e navigazione fra le pagine scelte sul telefono (come Wear OS)
//! + "Dove sono" in fondo.
class SessioneAllenamento {
    private static const TICK_MS = 500;
    private static const WRAP_32_MS = 4294967296l;

    private static var _ultimoRawTimerMs as Long = -1l;
    private static var _offsetWrapTimerMs as Long = 0l;
    // Giri FIT chiesti al firmware (per i test: con "Suono: no" deve restare 0).
    private static var _lapFitChiesti as Number = 0;
    // Registrazione che Garmin non ha lasciato chiudere fuori dall'app: si salva al rientro.
    private static var _fitSospesa as ActivityRecording.Session? = null;

    private var _scheda as Scheda;
    private var _motore as MotoreSequenza;
    private var _venu as Boolean; // schermo rettangolare (Venu X1)
    private var _session as ActivityRecording.Session?;
    private var _timer as Timer.Timer;
    private var _attiva as Boolean;

    private var _pagina as Number; // indice nelle pagine scelte; l'ultima e' "Dove sono"
    private var _pagine as Array<Array<String> >;
    private var _distanzaM as Float?;
    private var _velocitaMs as Float?;
    private var _inizioEpochSec as Number;
    private var _inizioEpochFissato as Boolean;
    private var _ultimoTickMs as Long;

    // Cartello "ESERCIZIO N DI M" per 3 s all'inizio di un esercizio nuovo (17/12).
    private var _indiceAnnunciato as Number = -1;
    private var _fineCartelloMs as Long = 0l;
    // Fuori dall'app (onInactive): niente avvio FIT ne' ridisegno, gli avvisi diventano notifiche.
    private var _primoPiano as Boolean = true;
    private var _avvisoRecuperoFuori as Boolean = false;
    private var _menuRapido as Boolean = false;
    // Ripetizioni dell'avviso di fine recupero: attive finche' _ripetizioniFine < 2.
    private var _fineRecuperoMs as Long = 0l;
    private var _ripetizioniFine as Number = 2;
    private var _faseRipetizione as FaseAllenamento = FASE_ESERCIZIO;
    private var _precaricaFinita as Boolean = false;
    private var _statHr as StatisticheBattito;
    private var _stimaCalorie as StimaCalorie;
    private var _registro as RegistroSerie;
    private var _sfoglio as SfoglioVenu;
    private var _promemoria as PromemoriaSerie = new PromemoriaSerie();
    // Cresce a ogni cambio di stato: invalida le azioni rimandate (KEY_ESC sospetto sul Venu).
    private var _attesaGen as Number = 0;
    // Accensioni GPS chieste (per i test: solo il cardio all'aperto).
    private static var _gpsChiesti as Number = 0;
    // Cardio: GPS, obiettivo e misure (lette solo per le schede cardio). Niente coordinate salvate.
    private var _gpsAcceso as Boolean = false;
    private var _obiettivoRaggiunto as Boolean = false;
    private var _cardioDistanzaM as Float? = null;
    private var _cardioVelMs as Float? = null;
    private var _velOraMs as Long = 0l;

    public function initialize(scheda as Scheda) {
        // Richiesta utente 13/12 sera: dopo il 3-2-1 parte SEMPRE il riscaldamento, per qualsiasi
        // allenamento (scheda, Coach, Personalizzato, Tabata, Libero).
        scheda.conRiscaldamento = true;
        _scheda = scheda;
        var oraMs = oraCorrenteMs();
        _motore = new MotoreSequenza(
            scheda.esercizi,
            true,
            scheda.riposoTraEsercizi,
            true,
            oraMs
        );
        _motore.impostaSecAvvisoRecupero(3); // quattro tocchi: 3, 2, 1 e quello lungo allo zero
        var ds = System.getDeviceSettings();
        _venu = Grafica.rettangolare(ds.screenWidth, ds.screenHeight);
        _motore.impostaSenzaTotali(scheda.senzaTotali);
        _motore.impostaRiposoScheda(true);
        _session = null;
        _timer = new Timer.Timer();
        _attiva = false;
        _pagina = 0;
        _pagine = Archivio.leggiPagine();
        _distanzaM = null;
        _velocitaMs = null;
        _inizioEpochSec = Time.now().value();
        _inizioEpochFissato = false;
        _ultimoTickMs = oraMs;

        var prof = ZoneCardio.leggiProfiloFisiologia();
        _statHr = new StatisticheBattito(prof.fcMax, prof.fcRiposo);
        _statHr.impostaZoneGarmin(ZoneCardio.leggiZoneGarmin());
        _stimaCalorie = new StimaCalorie(prof);
        _registro = new RegistroSerie(scheda.esercizi);
        _sfoglio = new SfoglioVenu();
    }

    //! Normalizza System.getTimer() (intero 32-bit con segno: negativo oltre 24,8 giorni)
    //! in millisecondi sempre >= 0 e strettamente monotoni anche sul wraparound 32-bit.
    public static function normalizzaTimerMs(rawTimer as Number) as Long {
        var u = rawTimer.toLong();
        if (u < 0l) {
            u += WRAP_32_MS;
        }
        return u;
    }

    public static function oraCorrenteMs() as Long {
        var u = normalizzaTimerMs(System.getTimer());
        if (_ultimoRawTimerMs >= 0l && u < _ultimoRawTimerMs) {
            _offsetWrapTimerMs += WRAP_32_MS;
        }
        _ultimoRawTimerMs = u;
        return _offsetWrapTimerMs + u;
    }

    // ---------- Ciclo di vita ----------

    public function avvia() as Void {
        if (_attiva) {
            return;
        }
        _attiva = true;
        _ultimoTickMs = oraCorrenteMs();
        creaSessioneFit();
        var cardio = _scheda.cardio;
        if (cardio != null && !cardio.alChiuso) {
            accendiGps();
        }
        // Primo avviso sul 3 del conto iniziale
        if (_motore.controllaAvviso321(_ultimoTickMs) > 0) {
            Avvisi.conto321();
        }
        _timer.start(method(:onTick), TICK_MS, true);
    }

    public function arrestaTimerSicuro() as Void {
        if (_attiva) {
            _timer.stop();
            _attiva = false;
        }
    }

    //! Opzioni FIT: allenamento della forza, coerente con Garmin Connect.
    public static function opzioniSessioneFit(titolo as String) as {
        :name as String,
        :sport as Activity.Sport,
        :subSport as Activity.SubSport
    } {
        return {
            :name => titolo,
            :sport => Activity.SPORT_TRAINING,
            :subSport => Activity.SUB_SPORT_STRENGTH_TRAINING
        };
    }

    //! Sport FIT della scheda: cardio per sport e luogo, tutto il resto forza.
    public static function opzioniFitScheda(scheda as Scheda) as {
        :name as String,
        :sport as Activity.Sport,
        :subSport as Activity.SubSport
    } {
        var opzioni = opzioniSessioneFit(scheda.titolo);
        var c = scheda.cardio;
        if (c == null) {
            return opzioni;
        }
        if (c.attivita.equals("bici")) {
            opzioni[:sport] = Activity.SPORT_CYCLING;
            opzioni[:subSport] = c.alChiuso ? Activity.SUB_SPORT_INDOOR_CYCLING : Activity.SUB_SPORT_GENERIC;
        } else if (c.attivita.equals("corsa")) {
            opzioni[:sport] = Activity.SPORT_RUNNING;
            opzioni[:subSport] = c.alChiuso ? Activity.SUB_SPORT_TREADMILL : Activity.SUB_SPORT_GENERIC;
        } else {
            opzioni[:sport] = Activity.SPORT_WALKING;
            opzioni[:subSport] = c.alChiuso ? Activity.SUB_SPORT_INDOOR_WALKING : Activity.SUB_SPORT_GENERIC;
        }
        return opzioni;
    }

    // ---------- GPS (solo cardio all'aperto) ----------

    public static function getGpsChiesti() as Number {
        return _gpsChiesti;
    }

    public static function azzeraGpsChiesti() as Void {
        _gpsChiesti = 0;
    }

    public function isGpsAcceso() as Boolean {
        return _gpsAcceso;
    }

    private function accendiGps() as Void {
        _gpsChiesti += 1;
        _gpsAcceso = true;
        try {
            Position.enableLocationEvents(Position.LOCATION_CONTINUOUS, method(:onPosizione));
        } catch (e) {
        }
    }

    private function spegniGps() as Void {
        if (!_gpsAcceso) {
            return;
        }
        _gpsAcceso = false;
        try {
            Position.enableLocationEvents(Position.LOCATION_DISABLE, method(:onPosizione));
        } catch (e) {
        }
    }

    //! Le coordinate non servono a GymBuilder: distanza e velocita' arrivano da Activity.Info.
    public function onPosizione(info as Position.Info) as Void {
    }

    // ---------- Obiettivo cardio ----------

    //! Misure del cardio; la distanza mancante non cancella l'ultima letta.
    public function registraMisureCardio(distanzaM as Float?, velocitaMs as Float?, oraMs as Long) as Void {
        if (distanzaM != null) {
            _cardioDistanzaM = distanzaM;
        }
        if (velocitaMs != null && !_motore.isInPausa()) {
            _cardioVelMs = velocitaMs;
            _velOraMs = oraMs;
        }
    }

    public function getDistanzaCardioM() as Float? {
        return _cardioDistanzaM;
    }

    //! null in pausa o se l'ultima lettura ha piu' di 10 s.
    public function getVelocitaCardio(oraMs as Long) as Float? {
        if (_motore.isInPausa() || oraMs - _velOraMs > 10000l) {
            return null;
        }
        return _cardioVelMs;
    }

    //! Una sola vibrazione al raggiungimento; poi si continua a contare.
    public function controllaObiettivo(oraMs as Long) as Void {
        var c = _scheda.cardio;
        if (c == null || _obiettivoRaggiunto || _motore.isInPausa() || !_motore.isIniziato()
                || c.obiettivo.equals("nessuno") || c.obiettivo.equals("intervalli")) {
            return;
        }
        var a = Cardio.avanzamento(c, _motore.durataAttivaSec(oraMs), getCalorieAttive(), _cardioDistanzaM);
        if (!a[2]) {
            return;
        }
        _obiettivoRaggiunto = true;
        if (_primoPiano) {
            Avvisi.obiettivoRaggiunto();
        } else {
            Avvisi.avvisoFuori("OBIETTIVO RAGGIUNTO", _scheda.titolo);
        }
    }

    public function isObiettivoRaggiunto() as Boolean {
        return _obiettivoRaggiunto;
    }

    //! Schermata cardio: [etichetta, valore grande, frazione, raggiunto].
    public function vistaCardio(oraMs as Long) as [String, String, Float, Boolean] {
        var c = _scheda.cardio as ConfigCardio;
        var sec = _motore.durataAttivaSec(oraMs);
        var a = Cardio.avanzamento(c, sec, getCalorieAttive(), _cardioDistanzaM);
        var resta = a[1];
        var etichetta = "DURATA";
        var valore = null as String?;
        if (c.obiettivo.equals("tempo")) {
            etichetta = "TEMPO RIMASTO";
            if (resta != null) { valore = Grafica.formattaTempo(Math.ceil(resta).toNumber()); }
        } else if (c.obiettivo.equals("calorie")) {
            etichetta = "KCAL MANCANTI";
            valore = (resta != null) ? Math.ceil(resta).toNumber().toString() : "--";
        } else if (c.obiettivo.equals("distanza")) {
            etichetta = "KM MANCANTI";
            valore = Cardio.distanzaTesto(resta);
        }
        if (valore == null) {
            valore = Grafica.formattaTempo(sec);
        }
        var raggiunto = _obiettivoRaggiunto || a[2];
        if (raggiunto) { etichetta = "OBIETTIVO RAGGIUNTO"; }
        return [etichetta, valore as String, a[0], raggiunto];
    }

    //! Costruisce l'elenco compatto degli esercizi svolti (serie fatte > 0) per lo storico GymBuilder.
    public static function costruisciEserciziRisultato(
        scheda as Scheda,
        motore as MotoreSequenza,
        registro as RegistroSerie?
    ) as Array<Dictionary> {
        var out = new Array<Dictionary>[0];
        var lista = scheda.esercizi;
        for (var i = 0; i < lista.size(); i++) {
            var e = lista[i];
            var isAmrap = e.formato.equals("amrap");
            var fatte = isAmrap ? motore.getGiri() : motore.getFatteEsercizio(i);
            if (fatte > 0) {
                var d = {
                    "id" => e.id,
                    "nome" => e.nome,
                    "serieFatte" => fatte,
                    // Libero e AMRAP: nessun totale prefissato, lo storico mostra le serie/giri fatti
                    "serieTotali" => (scheda.senzaTotali || isAmrap) ? fatte : e.serie,
                    "ripetizioni" => e.ripetizioni,
                    "carico" => e.carico,
                    "lavoroSec" => e.lavoroSec,
                    "recuperoSec" => e.recuperoSec
                } as Dictionary;
                if (e.formato.length() > 0) {
                    d["formato"] = e.formato;
                }
                if (registro != null) {
                    var r = registro.reps(i, fatte);
                    if (r != null) {
                        d["loggedReps"] = r;
                    }
                    var p = registro.pesi(i, fatte);
                    if (p != null) {
                        var kg = new Array<Float?>[p.size()];
                        for (var k = 0; k < p.size(); k++) {
                            var dec = p[k];
                            kg[k] = (dec != null) ? (dec.toFloat() / 10.0f) : null;
                        }
                        d["loggedWeightsKg"] = kg;
                    }
                }
                out.add(d);
            }
        }
        return out;
    }

    //! Chiude e salva la registrazione rimasta aperta; se Garmin rifiuta ancora, si riprova la volta dopo.
    public static function chiudiFitSospesa() as Void {
        var f = _fitSospesa;
        if (f == null) {
            return;
        }
        try {
            if (f.isRecording()) {
                f.stop();
            }
            f.save();
            _fitSospesa = null;
        } catch (e) {
        }
    }

    private function creaSessioneFit() as Void {
        chiudiFitSospesa();
        if ((Toybox has :ActivityRecording) && (_session == null)) {
            _session = ActivityRecording.createSession(opzioniFitScheda(_scheda));
        }
    }

    private function avviaRegistrazioneFit() as Void {
        creaSessioneFit();
        if (_primoPiano && _session != null && !_session.isRecording()) {
            _session.start();
        }
    }

    private function fissaInizioSessione() as Void {
        if (!_inizioEpochFissato) {
            _inizioEpochSec = Time.now().value();
            _inizioEpochFissato = true;
        }
        avviaRegistrazioneFit();
    }

    private function fermaRegistrazioneFit() as Void {
        if (_session != null && _session.isRecording()) {
            _session.stop();
        }
    }

    //! Con "Suono: no" niente giro FIT: Session.addLap() fa partire l'avviso giro del firmware (beep
    //! sentito dall'utente premendo BACK/LAP in recupero) e l'SDK non offre un modo per silenziarlo.
    public static function deveAggiungereLap(suonoAttivo as Boolean) as Boolean {
        return suonoAttivo;
    }

    public static function getLapFitChiesti() as Number {
        return _lapFitChiesti;
    }

    public static function azzeraLapFitChiesti() as Void {
        _lapFitChiesti = 0;
    }

    private function aggiungiLapFit() as Void {
        if (!deveAggiungereLap(Archivio.leggiSuonoAttivo())) {
            return;
        }
        _lapFitChiesti += 1;
        if (_session != null && _session.isRecording()) {
            try {
                _session.addLap();
            } catch (e) {
            }
        }
    }

    // ---------- Tick periodico ----------

    public function onTick() as Void {
        if (!_attiva) {
            return;
        }
        var oraMs = oraCorrenteMs();
        var dtMs = oraMs - _ultimoTickMs;
        if (dtMs < 0l) {
            dtMs = 0l;
        }
        _ultimoTickMs = oraMs;

        leggiSensori(dtMs);

        // Venu: durante il riscaldamento si carica un carattere per tick, finche' ce ne sono.
        if (_venu && !_precaricaFinita && _motore.getFase() == FASE_RISCALDAMENTO) {
            _precaricaFinita = !FontVenu.precaricaUno();
        }

        var sfoglioAttivo = _sfoglio.attivo();
        var fasePrima = _motore.getFase();
        var indicePrima = _motore.getIndice();
        var seriePrima = _motore.getSerie();
        var cartelloPrima = (_fineCartelloMs > oraMs);
        var exPrima = _motore.getEsercizio();
        var ev = _motore.aggiornaEvento(oraMs);
        var sec321 = 0;
        if (ev == EVENTO_VIA) {
            fissaInizioSessione();
            Avvisi.via();
            _pagina = 0;
        } else if (ev == EVENTO_FINE_RECUPERO) {
            Avvisi.fineRecuperoForte();
            avviaRipetizioniFine(oraMs);
            _pagina = paginaAllenamento();
        } else if (ev == EVENTO_FINE_LAVORO) {
            if (exPrima == null || !exPrima.formato.equals("amrap")) {
                _registro.segna(indicePrima, seriePrima, exPrima);
            }
            if (_motore.getIndice() != indicePrima) {
                _registro.cambiaEsercizio();
            }
            aggiungiLapFit();
            if (_motore.getFase() == FASE_FINE) {
                completaNaturalmente(oraMs);
                return;
            }
            avvisoFineLavoro();
            _pagina = paginaAllenamento();
        } else {
            sec321 = _motore.controllaAvviso321(oraMs);
            if (sec321 > 0) {
                avvisoConto(sec321);
            }
        }

        if (ev == EVENTO_NESSUNO) {
            controllaPromemoria(oraMs, dtMs);
        }
        ripetizioniFine(oraMs);
        avvisiFuori(ev, sec321);
        controllaCartello(oraMs);
        controllaObiettivo(oraMs);
        if (_motore.getFase() != fasePrima || _motore.getIndice() != indicePrima
                || _motore.getSerie() != seriePrima || (_fineCartelloMs > oraMs) != cartelloPrima) {
            _attesaGen += 1;
            if (sfoglioAttivo) {
                _sfoglio.annulla();
            }
        }
        if (_primoPiano) {
            WatchUi.requestUpdate();
        }
    }

    //! "Serie finita?": avvisa dopo 90 s di serie a ripetizioni, dopo altri 30 la conta da sola.
    private function controllaPromemoria(oraMs as Long, dtMs as Long) as Void {
        if (_scheda.cardio != null) {
            _promemoria.azzera();
            return;
        }
        var inSerie = _motore.getFase() == FASE_ESERCIZIO
            && !_motore.isATempo() && !_motore.isEmom() && !_motore.isAmrap();
        if (inSerie && !Archivio.leggiAvvisoSerie()) {
            _promemoria.azzera();
            return;
        }
        // Ultima serie o esercizio senza recupero: solo avviso, mai conto automatico.
        var ex = _motore.getEsercizio();
        var soloAvviso = _motore.isUltimaSerie() || (ex != null && ex.recuperoSec <= 0);
        var esito = _promemoria.passo(
            !_motore.isInPausa() && !isCartello(),
            inSerie,
            _motore.getIndice(),
            _motore.getSerie(),
            soloAvviso,
            dtMs
        );
        if (esito == PROMEMORIA_AVVISA) {
            if (_primoPiano) {
                Avvisi.avvisoSerie();
            } else {
                Avvisi.avvisoFuori("SERIE FINITA?", "Premi per il recupero");
            }
        } else if (esito == PROMEMORIA_CONTA) {
            annullaRipetizioniFine();
            if (completaSerie(oraMs)) {
                _promemoria.segnaConto(oraMs);
                if (_motore.getFase() == FASE_RECUPERO) {
                    if (_primoPiano) {
                        Avvisi.recuperoAutomatico();
                    } else {
                        Avvisi.avvisoFuori("RECUPERO", "Serie contata");
                    }
                }
            }
        }
    }

    //! Segna la serie in corso (tasto o conto automatico): registro, giro FIT, fine o pagina Allenamento.
    //! true se una serie e' stata completata davvero.
    private function completaSerie(oraMs as Long) as Boolean {
        var indicePrima = _motore.getIndice();
        var seriePrima = _motore.getSerie();
        var exPrima = _motore.getEsercizio();
        if (!_motore.serieFatta(oraMs)) {
            return false;
        }
        _registro.segna(indicePrima, seriePrima, exPrima);
        if (_motore.getIndice() != indicePrima) {
            _registro.cambiaEsercizio();
        }
        aggiungiLapFit();
        if (_motore.getFase() == FASE_FINE) {
            completaNaturalmente(oraMs);
        } else {
            // La pagina Allenamento diventa il recupero (niente pagina recupero separata).
            _pagina = paginaAllenamento();
        }
        return true;
    }

    //! Fine lavoro a tempo: suona solo in Tabata, vibra sempre.
    public function avvisoFineLavoro() as Void {
        Avvisi.fineLavoro(_scheda.suoniTabata());
    }

    //! Tick 3-2-1: nel recupero e nel lavoro a tempo solo se l'avviso e' attivo nelle impostazioni.
    public function avvisoConto(sec321 as Number) as Void {
        if (_motore.getFase() == FASE_CONTO) {
            Avvisi.conto321();
        } else if (Archivio.avviso321Effettivo()) {
            var conSuono = (_motore.getFase() == FASE_RECUPERO) || _scheda.suoniTabata();
            Avvisi.contoRecupero(sec321, conSuono);
        }
    }

    // ---------- Ripetizione della fine recupero ----------

    public static function ripetiFine(trascorsoMs as Long, fatte as Number) as Boolean {
        return (fatte == 0 && trascorsoMs >= 1500l) || (fatte == 1 && trascorsoMs >= 3000l);
    }

    //! Il recupero e' scaduto da solo (non saltato a mano): parte il conto delle ripetizioni.
    public function avviaRipetizioniFine(oraMs as Long) as Void {
        _fineRecuperoMs = oraMs;
        _ripetizioniFine = 0;
        _faseRipetizione = _motore.getFase();
    }

    private function annullaRipetizioniFine() as Void {
        _ripetizioniFine = 2;
    }

    //! Chiamata a ogni tick: al massimo 2 ripetizioni.
    public function ripetizioniFine(oraMs as Long) as Void {
        if (_ripetizioniFine >= 2) {
            return;
        }
        if (_motore.isInPausa() || _motore.getFase() != _faseRipetizione) {
            annullaRipetizioniFine();
            return;
        }
        if (!ripetiFine(oraMs - _fineRecuperoMs, _ripetizioniFine)) {
            return;
        }
        // Fuori dall'app niente ripetizioni: basta la notifica della fine (ogni notifica vibra).
        if (_primoPiano) { Avvisi.ripetiSuonoFine(); }
        _ripetizioniFine += 1;
    }

    // ---------- Fuori dall'app ----------

    public function impostaPrimoPiano(v as Boolean) as Void {
        _primoPiano = v;
        if (v) {
            WatchUi.requestUpdate();
        } else {
            _attesaGen += 1;
            _sfoglio.annulla();
        }
    }

    public function impostaMenuRapido(v as Boolean) as Void {
        _menuRapido = v;
    }

    //! Quale notifica mandare fuori dall'app: 0 nessuna, 1 recupero in scadenza, 2 tocca a te, 3 giro finito.
    public static function sceltaAvvisoFuori(
        ev as EventoMotore,
        fase as FaseAllenamento,
        sec321 as Number,
        giaPartito as Boolean
    ) as Number {
        if (ev == EVENTO_FINE_RECUPERO) {
            return 2;
        }
        if (ev == EVENTO_FINE_LAVORO) {
            return (fase == FASE_FINE) ? 0 : 3;
        }
        if (fase == FASE_RECUPERO && sec321 > 0 && !giaPartito) {
            return 1;
        }
        return 0;
    }

    //! Chiamata a ogni tick dopo il motore; in primo piano aggiorna solo il segno "gia' partito".
    public function avvisiFuori(ev as EventoMotore, sec321 as Number) as Void {
        var fase = _motore.getFase();
        if (fase != FASE_RECUPERO || ev == EVENTO_FINE_RECUPERO) {
            _avvisoRecuperoFuori = false;
        }
        if (_primoPiano) {
            return;
        }
        var conto = (fase == FASE_RECUPERO && !Archivio.avviso321Effettivo()) ? 0 : sec321;
        var scelta = sceltaAvvisoFuori(ev, fase, conto, _avvisoRecuperoFuori);
        var e = _motore.getEsercizio();
        var nome = (e != null) ? e.nome : "";
        if (scelta == 1) {
            _avvisoRecuperoFuori = true;
            Avvisi.avvisoFuori("RECUPERO", (sec321 == 1) ? "Manca 1 secondo" : ("Mancano " + sec321.toString() + " secondi"));
        } else if (scelta == 2) {
            Avvisi.avvisoFuori("TOCCA A TE", (nome.length() > 0) ? nome : "Inizia la serie");
        } else if (scelta == 3) {
            Avvisi.avvisoFuori("GIRO FINITO", nome);
        }
    }

    //! Apre il cartello quando si entra in un esercizio diverso dall'ultimo annunciato (schede con piu' esercizi).
    //! Durante il cartello un esercizio a tempo non parte: il giro inizia alla sua chiusura.
    private function controllaCartello(oraMs as Long) as Void {
        var fase = _motore.getFase();
        if (_motore.isInPausa() || fase != FASE_ESERCIZIO) {
            _fineCartelloMs = 0l;
            return;
        }
        if (_motore.getTotaleEsercizi() > 1 && !_motore.isSenzaTotali() && _motore.getIndice() != _indiceAnnunciato) {
            _indiceAnnunciato = _motore.getIndice();
            _fineCartelloMs = oraMs + 3000l;
        }
        if (_fineCartelloMs > oraMs && _motore.isATempo()) {
            _motore.avviaLavoro(oraMs);
        }
    }

    public function isCartello() as Boolean {
        return _fineCartelloMs > oraCorrenteMs();
    }

    //! "Non sei qui?" dal menu della pausa: si sposta e riprende.
    public function vaiA(indice as Number, serie as Number) as Void {
        _attesaGen += 1;
        _sfoglio.annulla();
        _promemoria.azzera();
        var oraMs = oraCorrenteMs();
        var eraPausa = _motore.isInPausa();
        annullaRipetizioniFine();
        var indicePrima = _motore.getIndice();
        if (_motore.vaiA(indice, serie, oraMs)) {
            _promemoria.annullaGrazia();
            if (_motore.getIndice() != indicePrima) {
                _registro.cambiaEsercizio();
            }
            if (eraPausa && _motore.isIniziato()) {
                _ultimoTickMs = oraMs;
                avviaRegistrazioneFit();
            }
            Avvisi.serieFatta();
            _pagina = paginaAllenamento();
            controllaCartello(oraMs);
        } else if (eraPausa) {
            riprendi();
        }
        WatchUi.requestUpdate();
    }

    private function leggiSensori(dtMs as Long) as Void {
        var attiva = !_motore.isInPausa() && _motore.isIniziato() && (_motore.getFase() != FASE_FINE);
        if (attiva && _primoPiano && _session != null && !_session.isRecording()) {
            _session.start();
        }
        var info = Activity.getActivityInfo();
        _statHr.aggiorna(info.currentHeartRate, info.averageHeartRate, info.maxHeartRate, dtMs, attiva);
        _stimaCalorie.aggiorna(info.currentHeartRate, info.calories, dtMs, attiva);
        var dist = info.elapsedDistance;
        _distanzaM = (dist != null) ? dist.toFloat() : null;
        var vel = info.currentSpeed;
        _velocitaMs = (vel != null) ? vel.toFloat() : null;
        if (_scheda.cardio != null) {
            registraMisureCardio(_distanzaM, _velocitaMs, oraCorrenteMs());
        }
    }

    // ---------- Azioni utente (tasti) ----------

    //! Tasto BACK/LAP: serie fatta / salta recupero / inizia.
    public function azioneLap() as Void {
        _attesaGen += 1;
        _sfoglio.annulla();
        annullaRipetizioniFine();
        if (_motore.isInPausa()) {
            return;
        }
        var oraMs = oraCorrenteMs();
        // Subito dopo il conto automatico il tocco era per la serie appena contata: si ignora.
        if (_promemoria.ignoraTocco(oraMs)) {
            return;
        }
        _promemoria.azzera();
        // Tasto o doppio tocco sul cartello: lo chiude e basta (nessuna serie segnata).
        if (_fineCartelloMs > oraMs) {
            _fineCartelloMs = 0l;
            if (_motore.isATempo()) { _motore.avviaLavoro(oraMs); }
            WatchUi.requestUpdate();
            return;
        }
        var fasePrima = _motore.getFase();
        // Cardio senza intervalli: BACK/LAP non segna nulla (nel riscaldamento lo chiude).
        if (_scheda.isCardioLibero() && fasePrima != FASE_CONTO && fasePrima != FASE_RISCALDAMENTO) {
            return;
        }

        if (fasePrima == FASE_CONTO) {
            _motore.serieFatta(oraMs);
            fissaInizioSessione();
            Avvisi.via();
            _pagina = 0;
            WatchUi.requestUpdate();
            return;
        }

        if (fasePrima == FASE_RECUPERO) {
            if (_motore.saltaRecupero(oraMs)) {
                Avvisi.serieFatta();
                _pagina = paginaAllenamento();
            }
            WatchUi.requestUpdate();
            return;
        }

        if (fasePrima == FASE_ESERCIZIO) {
            if (_motore.isEmom()) {
                return;
            }
            if (_motore.isAmrap()) {
                _motore.giro();
                Avvisi.serieFatta();
                WatchUi.requestUpdate();
                return;
            }
        }

        if (completaSerie(oraMs)) {
            if (_motore.getFase() == FASE_FINE) {
                return;
            }
            // Riposo tra due esercizi: nessuna vibrazione ne' suono (scelta utente 22/12/2026).
            if (_motore.getFase() != FASE_RIPOSO) { Avvisi.serieFatta(); }
        } else if (fasePrima == FASE_RISCALDAMENTO || fasePrima == FASE_RIPOSO) {
            if (fasePrima == FASE_RISCALDAMENTO) { Avvisi.via(); }
            _pagina = 0;
        }
        WatchUi.requestUpdate();
    }

    public function mettiInPausa() as Void {
        _attesaGen += 1;
        _sfoglio.annulla();
        var oraMs = oraCorrenteMs();
        _motore.pausa(oraMs);
        annullaRipetizioniFine();
        fermaRegistrazioneFit();
        WatchUi.requestUpdate();
    }

    public function riprendi() as Void {
        var oraMs = oraCorrenteMs();
        _motore.riprendi(oraMs);
        _ultimoTickMs = oraMs;
        if (_motore.isIniziato()) {
            avviaRegistrazioneFit();
        }
        WatchUi.requestUpdate();
    }

    public function aggiungi15Sec() as Void {
        annullaRipetizioniFine();
        if (_motore.aggiungiSec(15)) {
            _avvisoRecuperoFuori = false;
            Avvisi.serieFatta();
        }
        WatchUi.requestUpdate();
    }

    public function saltaEsercizio() as Void {
        _attesaGen += 1;
        _sfoglio.annulla();
        _promemoria.azzera();
        annullaRipetizioniFine();
        var oraMs = oraCorrenteMs();
        var indicePrima = _motore.getIndice();
        if (_motore.saltaEsercizio(oraMs)) {
            if (_motore.getIndice() != indicePrima) {
                _registro.cambiaEsercizio();
            }
            if (_motore.getFase() == FASE_FINE) {
                completaNaturalmente(oraMs);
                return;
            }
            Avvisi.serieFatta();
            _pagina = paginaAllenamento();
        }
        WatchUi.requestUpdate();
    }

    public function spostaPagina(delta as Number) as Void {
        _attesaGen += 1;
        var n = numeroPagine();
        _pagina = (_pagina + delta + n) % n;
    }

    public function paginaPrecedente() as Void {
        spostaPagina(-1);
        WatchUi.requestUpdate();
    }

    public function paginaSuccessiva() as Void {
        spostaPagina(1);
        WatchUi.requestUpdate();
    }

    //! Disegna una pagina diversa su [dc] senza aggiornare lo schermo ne' lasciare _pagina cambiato.
    public function disegnaPagina(dc as Dc, pagina as Number, ora as Long) as Void {
        var precedente = _pagina;
        _pagina = pagina;
        try {
            VenuX1.disegna(dc, self, ora);
        } finally {
            _pagina = precedente;
        }
    }

    //! Pagine scelte sul telefono + "Dove sono" solo se la scheda arriva da un programma.
    public function numeroPagine() as Number {
        return offsetCardio() + PagineOrologio.numeroPagine(_pagine, _scheda.daProgramma());
    }

    public function paginaAllenamento() as Number {
        return _scheda.isCardioLibero() ? 0 : PagineOrologio.indiceAllenamento(_pagine);
    }

    //! Cardio non a intervalli: la schermata cardio precede le pagine scelte, come sul Galaxy.
    private function offsetCardio() as Number {
        return _scheda.isCardioLibero() ? 1 : 0;
    }

    //! Indice della pagina attuale dentro le pagine scelte.
    public function getPaginaScelta() as Number {
        var i = _pagina - offsetCardio();
        return (i >= 0 && i < _pagine.size()) ? i : 0;
    }

    public function getPagine() as Array<Array<String> > {
        return _pagine;
    }

    //! Usata dai test per provare una configurazione diversa da quella salvata.
    public function impostaPagine(pagine as Array<Array<String> >) as Void {
        _pagine = pagine;
        if (_pagina >= numeroPagine()) {
            _pagina = 0;
        }
    }

    //! Cosa disegna la pagina attuale nella fase attuale.
    public function tipoPaginaAttuale() as TipoPagina {
        var fase = _motore.getFase();
        var p = _pagina;
        if (_scheda.isCardioLibero()) {
            if (p == 0) {
                return (fase == FASE_RISCALDAMENTO) ? TIPO_RISCALDAMENTO : TIPO_CARDIO;
            }
            p -= 1;
            if (fase == FASE_RISCALDAMENTO) { fase = FASE_LIBERO; }
        }
        return PagineOrologio.tipoPagina(_pagine, p, fase, _motore.isATempo());
    }

    private function completaNaturalmente(oraMs as Long) as Void {
        Avvisi.fineAllenamento();
        if (!_primoPiano) { Avvisi.avvisoFuori("ALLENAMENTO FINITO", _scheda.titolo); }
        var ris = finalizzaESalva(oraMs, true);
        getApp().setSessioneAttiva(null);
        if (_menuRapido) {
            // Sopra la vista c'e' solo il menu rapido: va chiuso, altrimenti sotto resta la vista morta.
            _menuRapido = false;
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        }
        WatchUi.switchToView(
            new RiepilogoView(ris, Archivio.contaCodaRisultati()),
            new RiepilogoDelegate(),
            WatchUi.SLIDE_LEFT
        );
    }

    //! Termina e salva (FIT + coda Storage) e restituisce il riepilogo.
    public function terminaESalva() as RisultatoSeduta {
        return finalizzaESalva(oraCorrenteMs(), true);
    }

    //! Il sistema sta chiudendo l'app (onStop): salva senza sincronizzare; se non c'e' quasi nulla scarta.
    public function chiusuraDalSistema() as Void {
        spegniGps();
        var oraMs = oraCorrenteMs();
        if (_motore.isIniziato() && (_motore.getSerieFatte() > 0 || _motore.getGiri() > 0 || _motore.durataAttivaSec(oraMs) >= 60)) {
            finalizzaESalva(oraMs, false);
        } else {
            annulla();
        }
    }

    private function finalizzaESalva(oraMs as Long, conSincro as Boolean) as RisultatoSeduta {
        spegniGps();
        _attesaGen += 1;
        _sfoglio.annulla();
        arrestaTimerSicuro();
        annullaRipetizioniFine();
        leggiSensori(0l);
        if (_motore.getFase() != FASE_FINE) {
            _motore.termina(oraMs);
        }
        if (_session != null) {
            // Fuori dall'app Garmin puo' rifiutare: il risultato GymBuilder va salvato comunque.
            try {
                if (_session.isRecording()) {
                    _session.stop();
                }
                _session.save();
            } catch (e) {
                _fitSospesa = _session;
            }
            _session = null;
        }

        var fineSec = Time.now().value();
        var durataSec = _motore.durataAttivaSec(oraMs);
        var inizioSec = _inizioEpochSec;
        if (!_inizioEpochFissato || inizioSec <= 0 || inizioSec > fineSec) {
            inizioSec = fineSec - durataSec;
        }
        var avgHr = _statHr.getMedio();
        var maxHr = _statHr.getMax();
        var secZone = _statHr.getSecondiPerZona();
        var calorie = _stimaCalorie.getCalorie();

        var eserciziSvolti = costruisciEserciziRisultato(_scheda, _motore, _registro);
        var isAmrap = _motore.isAmrap();
        var ris = new RisultatoSeduta(
            "garmin-" + fineSec.toString(),
            _scheda.id,
            _scheda.titolo,
            inizioSec,
            fineSec,
            durataSec,
            isAmrap ? _motore.getGiri() : _motore.getSerieFatte(),
            isAmrap ? _motore.getGiri() : (_scheda.senzaTotali ? _motore.getSerieFatte() : _motore.getTotaleSerie()),
            avgHr,
            maxHr,
            calorie,
            secZone,
            eserciziSvolti
        );
        ris.calorieFonte = _stimaCalorie.isStimaBattito() ? "battito" : "orologio";
        var cardio = _scheda.cardio;
        if (cardio != null) {
            ris.attivita = cardio.attivita;
            ris.distanzaM = _cardioDistanzaM;
        }
        Archivio.aggiungiRisultato(ris);
        try {
            KcalOggi.aggiungiSeduta(ris.id, ris.titolo, fineSec, durataSec, calorie, getCalorieAttive());
        } catch (e) {
        }
        if (conSincro) {
            Sincro.sincronizzaTutto();
        }
        return ris;
    }

    //! Annulla seduta: scarta sessione FIT senza salvare in coda.
    public function annulla() as Void {
        spegniGps();
        _attesaGen += 1;
        _sfoglio.annulla();
        arrestaTimerSicuro();
        annullaRipetizioniFine();
        if (_session != null) {
            if (_session.isRecording()) {
                _session.stop();
            }
            _session.discard();
            _session = null;
        }
    }

    // ---------- Getter per le Views ----------

    public function getScheda() as Scheda { return _scheda; }
    public function getMotore() as MotoreSequenza { return _motore; }
    //! Usata dai test per simulare un conto automatico senza aspettare.
    public function getPromemoria() as PromemoriaSerie { return _promemoria; }
    public function getRegistro() as RegistroSerie { return _registro; }
    public function getSfoglio() as SfoglioVenu { return _sfoglio; }

    public function getAttesaGen() as Number { return _attesaGen; }

    public function invalidaAttese() as Void { _attesaGen += 1; }

    public function correggiRip(delta as Number) as Void {
        _registro.correggiRip(delta);
        WatchUi.requestUpdate();
    }

    public function correggiPeso(verso as Number) as Void {
        _registro.correggiPeso(verso);
        WatchUi.requestUpdate();
    }

    public function getPagina() as Number { return _pagina; }
    public function getBattitoAttuale() as Number? { return _statHr.getAttuale(); }
    public function getBattitoMin() as Number? { return _statHr.getMin(); }
    public function getBattitoMedio() as Number? { return _statHr.getMedio(); }
    public function getBattitoMax() as Number? { return _statHr.getMax(); }
    public function getCalorie() as Number? { return _stimaCalorie.getCalorie(); }
    public function getCalorieAttive() as Number? { return _stimaCalorie.getCalorieAttive(); }
    public function getFcMax() as Number { return _statHr.getFcMax(); }
    public function getFcRiposo() as Number { return _statHr.getFcRiposo(); }
    public function getDistanzaM() as Float? { return _distanzaM; }
    public function getVelocitaMs() as Float? { return _velocitaMs; }
    public function getInizioEpochSec() as Number { return _inizioEpochSec; }
    public function isRegistrazioneFitAttiva() as Boolean { return (_session != null) && _session.isRecording(); }
    public function getIntervalloZona(zona as Number) as String { return _statHr.getIntervalloZona(zona); }
    public function getZonaAttuale() as Number { return _statHr.getZonaAttuale(); }
    public function getSecondiZona(zona as Number) as Number { return _statHr.getSecondiZona(zona); }
    public function getSecondiPerZona() as Array<Number> { return _statHr.getSecondiPerZona(); }
    public function getTotaleSecondiZone() as Number { return _statHr.getTotaleSecondiZone(); }
}
