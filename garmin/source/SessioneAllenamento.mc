import Toybox.Activity;
import Toybox.ActivityRecording;
import Toybox.Lang;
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

    private var _scheda as Scheda;
    private var _motore as MotoreSequenza;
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
    private var _statHr as StatisticheBattito;
    private var _stimaCalorie as StimaCalorie;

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

    //! Costruisce l'elenco compatto degli esercizi svolti (serie fatte > 0) per lo storico GymBuilder.
    public static function costruisciEserciziRisultato(
        scheda as Scheda,
        motore as MotoreSequenza
    ) as Array<Dictionary> {
        var out = new Array<Dictionary>[0];
        var lista = scheda.esercizi;
        for (var i = 0; i < lista.size(); i++) {
            var fatte = motore.getFatteEsercizio(i);
            if (fatte > 0) {
                var e = lista[i];
                out.add({
                    "id" => e.id,
                    "nome" => e.nome,
                    "serieFatte" => fatte,
                    // Libero: nessun totale prefissato, lo storico mostra le serie fatte
                    "serieTotali" => scheda.senzaTotali ? fatte : e.serie,
                    "ripetizioni" => e.ripetizioni,
                    "carico" => e.carico,
                    "lavoroSec" => e.lavoroSec,
                    "recuperoSec" => e.recuperoSec
                } as Dictionary);
            }
        }
        return out;
    }

    private function creaSessioneFit() as Void {
        if ((Toybox has :ActivityRecording) && (_session == null)) {
            _session = ActivityRecording.createSession(opzioniSessioneFit(_scheda.titolo));
        }
    }

    private function avviaRegistrazioneFit() as Void {
        creaSessioneFit();
        if (_session != null && !_session.isRecording()) {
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
            _session.addLap();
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

        var ev = _motore.aggiornaEvento(oraMs);
        if (ev == EVENTO_VIA) {
            fissaInizioSessione();
            Avvisi.via();
            _pagina = 0;
        } else if (ev == EVENTO_FINE_RECUPERO) {
            Avvisi.fineRecupero();
            _pagina = paginaAllenamento();
        } else if (ev == EVENTO_FINE_LAVORO) {
            aggiungiLapFit();
            if (_motore.getFase() == FASE_FINE) {
                completaNaturalmente(oraMs);
                return;
            }
            Avvisi.fineLavoro();
            _pagina = paginaAllenamento();
        } else {
            var sec321 = _motore.controllaAvviso321(oraMs);
            if (sec321 > 0) {
                Avvisi.conto321();
            }
        }

        controllaCartello(oraMs);
        WatchUi.requestUpdate();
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
        var oraMs = oraCorrenteMs();
        var eraPausa = _motore.isInPausa();
        if (_motore.vaiA(indice, serie, oraMs)) {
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
        if (attiva && _session != null && !_session.isRecording()) {
            _session.start();
        }
        var info = Activity.getActivityInfo();
        _statHr.aggiorna(info.currentHeartRate, info.averageHeartRate, info.maxHeartRate, dtMs, attiva);
        _stimaCalorie.aggiorna(info.currentHeartRate, info.calories, dtMs, attiva);
        var dist = info.elapsedDistance;
        _distanzaM = (dist != null) ? dist.toFloat() : null;
        var vel = info.currentSpeed;
        _velocitaMs = (vel != null) ? vel.toFloat() : null;
    }

    // ---------- Azioni utente (tasti) ----------

    //! Tasto BACK/LAP: serie fatta / salta recupero / inizia.
    public function azioneLap() as Void {
        if (_motore.isInPausa()) {
            return;
        }
        var oraMs = oraCorrenteMs();
        // Tasto o doppio tocco sul cartello: lo chiude e basta (nessuna serie segnata).
        if (_fineCartelloMs > oraMs) {
            _fineCartelloMs = 0l;
            if (_motore.isATempo()) { _motore.avviaLavoro(oraMs); }
            WatchUi.requestUpdate();
            return;
        }
        var fasePrima = _motore.getFase();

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

        var completata = _motore.serieFatta(oraMs);
        if (completata) {
            aggiungiLapFit();
            if (_motore.getFase() == FASE_FINE) {
                completaNaturalmente(oraMs);
                return;
            }
            Avvisi.serieFatta();
            // La pagina Allenamento diventa il recupero (niente pagina recupero separata).
            _pagina = paginaAllenamento();
        } else if (fasePrima == FASE_RISCALDAMENTO || fasePrima == FASE_RIPOSO) {
            Avvisi.via();
            _pagina = 0;
        }
        WatchUi.requestUpdate();
    }

    public function mettiInPausa() as Void {
        var oraMs = oraCorrenteMs();
        _motore.pausa(oraMs);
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
        if (_motore.aggiungiSec(15)) {
            Avvisi.serieFatta();
        }
        WatchUi.requestUpdate();
    }

    public function saltaEsercizio() as Void {
        var oraMs = oraCorrenteMs();
        if (_motore.saltaEsercizio(oraMs)) {
            if (_motore.getFase() == FASE_FINE) {
                completaNaturalmente(oraMs);
                return;
            }
            Avvisi.serieFatta();
            _pagina = paginaAllenamento();
        }
        WatchUi.requestUpdate();
    }

    public function paginaPrecedente() as Void {
        var n = numeroPagine();
        _pagina = (_pagina + n - 1) % n;
        WatchUi.requestUpdate();
    }

    public function paginaSuccessiva() as Void {
        var n = numeroPagine();
        _pagina = (_pagina + 1) % n;
        WatchUi.requestUpdate();
    }

    //! Pagine scelte sul telefono + "Dove sono" solo se la scheda arriva da un programma.
    public function numeroPagine() as Number {
        return PagineOrologio.numeroPagine(_pagine, _scheda.daProgramma());
    }

    public function paginaAllenamento() as Number {
        return PagineOrologio.indiceAllenamento(_pagine);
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
        return PagineOrologio.tipoPagina(_pagine, _pagina, _motore.getFase(), _motore.isATempo());
    }

    private function completaNaturalmente(oraMs as Long) as Void {
        Avvisi.fineAllenamento();
        var ris = finalizzaESalva(oraMs);
        getApp().setSessioneAttiva(null);
        WatchUi.switchToView(
            new RiepilogoView(ris, Archivio.contaCodaRisultati()),
            new RiepilogoDelegate(),
            WatchUi.SLIDE_LEFT
        );
    }

    //! Termina e salva (FIT + coda Storage) e restituisce il riepilogo.
    public function terminaESalva() as RisultatoSeduta {
        return finalizzaESalva(oraCorrenteMs());
    }

    private function finalizzaESalva(oraMs as Long) as RisultatoSeduta {
        arrestaTimerSicuro();
        leggiSensori(0l);
        if (_motore.getFase() != FASE_FINE) {
            _motore.termina(oraMs);
        }
        if (_session != null) {
            if (_session.isRecording()) {
                _session.stop();
            }
            _session.save();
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

        var eserciziSvolti = costruisciEserciziRisultato(_scheda, _motore);
        var ris = new RisultatoSeduta(
            "garmin-" + fineSec.toString(),
            _scheda.id,
            _scheda.titolo,
            inizioSec,
            fineSec,
            durataSec,
            _motore.getSerieFatte(),
            _scheda.senzaTotali ? _motore.getSerieFatte() : _motore.getTotaleSerie(),
            avgHr,
            maxHr,
            calorie,
            secZone,
            eserciziSvolti
        );
        ris.calorieFonte = _stimaCalorie.isStimaBattito() ? "battito" : "orologio";
        Archivio.aggiungiRisultato(ris);
        Sincro.sincronizzaTutto();
        return ris;
    }

    //! Annulla seduta: scarta sessione FIT senza salvare in coda.
    public function annulla() as Void {
        arrestaTimerSicuro();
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
