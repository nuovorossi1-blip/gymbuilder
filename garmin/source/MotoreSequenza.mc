import Toybox.Lang;

//! Fasi dell'allenamento (allineate a Wear OS Sequenza.kt + conto 3-2-1 iniziale).
enum FaseAllenamento {
    FASE_CONTO,
    FASE_RISCALDAMENTO,
    FASE_ESERCIZIO,
    FASE_RECUPERO,
    FASE_RIPOSO,
    FASE_FINE,
    FASE_LIBERO
}

//! Eventi di transizione automatica restituiti da aggiornaEvento().
enum EventoMotore {
    EVENTO_NESSUNO,
    EVENTO_VIA,
    EVENTO_FINE_RECUPERO,
    EVENTO_FINE_LAVORO
}

//! Motore puro di allenamento (nessuna dipendenza da UI/sensori):
//! gestisce conto 3-2-1, riscaldamento, serie a ripetizioni o a tempo,
//! recupero tra serie, riposo tra esercizi, +15 s, salta e pausa/riprendi.
class MotoreSequenza {
    public static const DURATA_CONTO_MS = 3000l;

    private var _esercizi as Array<Esercizio>;
    private var _conRiscaldamento as Boolean;
    private var _riposoTraEsercizi as Boolean;

    private var _indice as Number;
    private var _serie as Number; // 1-based
    private var _fase as FaseAllenamento;

    private var _fineContoMs as Long;
    private var _fineRecuperoMs as Long;
    private var _durataRecuperoMs as Long;
    private var _fineLavoroMs as Long;
    private var _durataLavoroMs as Long;
    private var _inizioRiposoMs as Long;

    private var _iniziato as Boolean;
    private var _inizioAllenamentoMs as Long;
    private var _fineAllenamentoMs as Long;
    private var _haFineAllenamento as Boolean;
    private var _inPausa as Boolean;
    private var _inizioPausaMs as Long;
    private var _pausaTotaleMs as Long;

    private var _serieFatte as Number;
    private var _totaleSerie as Number;
    private var _fattePerEsercizio as Array<Number>;

    // Evita doppi avvisi 3-2-1 sullo stesso secondo della stessa fase
    private var _ultimoSecAvviso as Number;
    // Allenamento Libero: si mostra solo la serie in corso, senza totali
    private var _senzaTotali as Boolean = false;
    // Schede (17/12): tra un esercizio e l'altro RIPOSO col tempo che sale (non per esercizi a tempo).
    private var _riposoScheda as Boolean = false;
    // Da quanti secondi parte il conto a fine recupero (3 di base, 5 sul Venu).
    private var _secAvvisoRecupero as Number;
    // Serie gia' fatte (o saltate con "Salta esercizio") per ciascun esercizio: per "Non sei qui?".
    private var _segnate as Array<Array<Boolean> >;
    // Solo le serie fatte davvero (non le saltate): evita di contare due volte una serie rifatta.
    private var _compiute as Array<Array<Boolean> >;
    private var _giri as Number = 0;

    public function initialize(
        esercizi as Array<Esercizio>,
        conRiscaldamento as Boolean,
        riposoTraEsercizi as Boolean,
        conConto as Boolean,
        oraMs as Long
    ) {
        _esercizi = esercizi;
        _conRiscaldamento = conRiscaldamento;
        _riposoTraEsercizi = riposoTraEsercizi;

        _indice = 0;
        _serie = 1;
        _fineContoMs = 0l;
        _fineRecuperoMs = 0l;
        _durataRecuperoMs = 0l;
        _fineLavoroMs = 0l;
        _durataLavoroMs = 0l;
        _inizioRiposoMs = 0l;

        _iniziato = false;
        _inizioAllenamentoMs = 0l;
        _fineAllenamentoMs = 0l;
        _haFineAllenamento = false;
        _inPausa = false;
        _inizioPausaMs = 0l;
        _pausaTotaleMs = 0l;

        _serieFatte = 0;
        _totaleSerie = 0;
        _fattePerEsercizio = new Array<Number>[esercizi.size()];
        _segnate = new Array<Array<Boolean> >[esercizi.size()];
        _compiute = new Array<Array<Boolean> >[esercizi.size()];
        for (var i = 0; i < esercizi.size(); i++) {
            _fattePerEsercizio[i] = 0;
            _totaleSerie += esercizi[i].serie;
            var n = (esercizi[i].serie > 0) ? esercizi[i].serie : 1;
            var a = new Array<Boolean>[n];
            var b = new Array<Boolean>[n];
            for (var k = 0; k < n; k++) { a[k] = false; b[k] = false; }
            _segnate[i] = a;
            _compiute[i] = b;
        }
        _ultimoSecAvviso = -1;
        _secAvvisoRecupero = 3;

        if (conConto) {
            _fase = FASE_CONTO;
            _fineContoMs = oraMs + DURATA_CONTO_MS;
        } else {
            _fase = FASE_CONTO;
            avviaDopoConto(oraMs);
        }
    }

    // ---------- Lettura stato ----------

    public function getFase() as FaseAllenamento {
        return _fase;
    }

    public function getIndice() as Number {
        return _indice;
    }

    public function getSerie() as Number {
        return _serie;
    }

    public function getSerieFatte() as Number {
        return _serieFatte;
    }

    public function getTotaleSerie() as Number {
        return _totaleSerie;
    }

    public function getTotaleEsercizi() as Number {
        return _esercizi.size();
    }

    public function isInPausa() as Boolean {
        return _inPausa;
    }

    public function isSenzaTotali() as Boolean {
        return _senzaTotali;
    }

    public function impostaSenzaTotali(v as Boolean) as Void {
        _senzaTotali = v;
    }

    public function impostaRiposoScheda(v as Boolean) as Void {
        _riposoScheda = v;
    }

    public function impostaSecAvvisoRecupero(n as Number) as Void {
        _secAvvisoRecupero = n;
    }

    //! true se la serie [n] (1-based) dell'esercizio [i] e' fatta (o saltata col menu).
    public function serieSegnata(i as Number, n as Number) as Boolean {
        if (i < 0 || i >= _segnate.size()) { return false; }
        var a = _segnate[i];
        return (n >= 1 && n <= a.size()) ? a[n - 1] : false;
    }

    //! Quante serie segnate ha l'esercizio [i].
    public function contaSegnate(i as Number) as Number {
        if (i < 0 || i >= _segnate.size()) { return 0; }
        var c = 0;
        var a = _segnate[i];
        for (var k = 0; k < a.size(); k++) { if (a[k]) { c += 1; } }
        return c;
    }

    public function isIniziato() as Boolean {
        return _iniziato;
    }

    public function haRiscaldamento() as Boolean {
        return _conRiscaldamento;
    }

    public function getEsercizio() as Esercizio? {
        if (_indice >= 0 && _indice < _esercizi.size()) {
            return _esercizi[_indice];
        }
        return null;
    }

    public function getEsercizi() as Array<Esercizio> {
        return _esercizi;
    }

    public function isATempo() as Boolean {
        var e = getEsercizio();
        return (e != null) && (e.lavoroSec > 0);
    }

    public function isEmom() as Boolean {
        var e = getEsercizio();
        return (e != null) && e.formato.equals("emom");
    }

    public function isAmrap() as Boolean {
        var e = getEsercizio();
        return (e != null) && e.formato.equals("amrap");
    }

    public function getGiri() as Number {
        return _giri;
    }

    public function giro() as Boolean {
        if (_inPausa || _fase != FASE_ESERCIZIO || !isAmrap()) {
            return false;
        }
        _giri += 1;
        return true;
    }

    public function getFatteEsercizio(i as Number) as Number {
        if (i >= 0 && i < _fattePerEsercizio.size()) {
            return _fattePerEsercizio[i];
        }
        return 0;
    }

    //! Prossima descrizione utile in recupero/riposo.
    public function testoProssimo() as String {
        var e = getEsercizio();
        if (e == null) {
            return "";
        }
        if (_senzaTotali) {
            return e.nome + " · serie " + _serie.toString();
        }
        return e.nome + " · " + _serie.toString() + "/" + e.serie.toString();
    }

    // ---------- Tempo e frazioni ----------

    private function tempoEffettivo(oraMs as Long) as Long {
        if (_inPausa) {
            return _inizioPausaMs;
        }
        return oraMs;
    }

    public static function ceilSec(ms as Long) as Number {
        if (ms <= 0l) {
            return 0;
        }
        return ((ms + 999l) / 1000l).toNumber();
    }

    public function durataAttivaSec(oraMs as Long) as Number {
        if (!_iniziato) {
            return 0;
        }
        var t = tempoEffettivo(oraMs);
        if (_fase == FASE_FINE && _haFineAllenamento) {
            t = _fineAllenamentoMs;
        }
        var diff = t - _inizioAllenamentoMs - _pausaTotaleMs;
        if (diff <= 0l) {
            return 0;
        }
        return (diff / 1000l).toNumber();
    }

    public function restanteContoSec(oraMs as Long) as Number {
        if (_fase != FASE_CONTO) {
            return 0;
        }
        var diff = _fineContoMs - tempoEffettivo(oraMs);
        return ceilSec(diff);
    }

    public function frazioneConto(oraMs as Long) as Float {
        if (_fase != FASE_CONTO) {
            return 0.0f;
        }
        return clamp01((_fineContoMs - tempoEffettivo(oraMs)).toFloat() / DURATA_CONTO_MS.toFloat());
    }

    public function restanteRecuperoSec(oraMs as Long) as Number {
        if (_fase != FASE_RECUPERO) {
            return 0;
        }
        return ceilSec(_fineRecuperoMs - tempoEffettivo(oraMs));
    }

    public function restanteRecuperoMs(oraMs as Long) as Long {
        if (_fase != FASE_RECUPERO) {
            return 0l;
        }
        var diff = _fineRecuperoMs - tempoEffettivo(oraMs);
        return (diff > 0l) ? diff : 0l;
    }

    public function frazioneRecupero(oraMs as Long) as Float {
        if (_fase != FASE_RECUPERO || _durataRecuperoMs <= 0l) {
            return 0.0f;
        }
        return clamp01((_fineRecuperoMs - tempoEffettivo(oraMs)).toFloat() / _durataRecuperoMs.toFloat());
    }

    public function restanteLavoroSec(oraMs as Long) as Number {
        var e = getEsercizio();
        if (_fase != FASE_ESERCIZIO || e == null || e.lavoroSec <= 0) {
            return 0;
        }
        if (_durataLavoroMs <= 0l) {
            return e.lavoroSec;
        }
        return ceilSec(_fineLavoroMs - tempoEffettivo(oraMs));
    }

    public function restanteLavoroMs(oraMs as Long) as Long {
        var e = getEsercizio();
        if (_fase != FASE_ESERCIZIO || e == null || e.lavoroSec <= 0) {
            return 0l;
        }
        if (_durataLavoroMs <= 0l) {
            return e.lavoroSec.toLong() * 1000l;
        }
        var diff = _fineLavoroMs - tempoEffettivo(oraMs);
        return (diff > 0l) ? diff : 0l;
    }

    public function frazioneLavoro(oraMs as Long) as Float {
        var e = getEsercizio();
        if (_fase != FASE_ESERCIZIO || e == null || e.lavoroSec <= 0) {
            return 0.0f;
        }
        if (_durataLavoroMs <= 0l) {
            return 1.0f;
        }
        return clamp01((_fineLavoroMs - tempoEffettivo(oraMs)).toFloat() / _durataLavoroMs.toFloat());
    }

    public function riposoSec(oraMs as Long) as Number {
        if (_fase != FASE_RIPOSO) {
            return 0;
        }
        var diff = tempoEffettivo(oraMs) - _inizioRiposoMs;
        if (diff <= 0l) {
            return 0;
        }
        return (diff / 1000l).toNumber();
    }

    // ---------- Avvisi 3-2-1 ----------

    //! Restituisce il secondo (3, 2, 1) una sola volta quando un conto alla rovescia (3-2-1 iniziale,
    //! recupero o lavoro a tempo) entra in quel secondo; 0 altrimenti. Nel recupero il conto parte da
    //! _secAvvisoRecupero (es. 5): oltre 3 non suona nell'istante in cui il recupero parte.
    public function controllaAvviso321(oraMs as Long) as Number {
        if (_inPausa) {
            return 0;
        }
        var rem = 0;
        var limite = 3;
        if (_fase == FASE_CONTO) {
            rem = restanteContoSec(oraMs);
        } else if (_fase == FASE_RECUPERO) {
            rem = restanteRecuperoSec(oraMs);
            limite = _secAvvisoRecupero;
        } else if (_fase == FASE_ESERCIZIO && isATempo() && _durataLavoroMs > 0l) {
            rem = restanteLavoroSec(oraMs);
            limite = (_secAvvisoRecupero < 3) ? _secAvvisoRecupero : 3;
        } else {
            return 0;
        }
        if (limite > 3 && rem > limite) {
            _ultimoSecAvviso = -1;
            return 0;
        }
        if (rem >= 1 && rem <= limite && (limite <= 3 || rem < _durataRecuperoMs / 1000) && rem != _ultimoSecAvviso) {
            _ultimoSecAvviso = rem;
            return rem;
        }
        return 0;
    }

    // ---------- Azioni e transizioni ----------

    private function avviaDopoConto(oraMs as Long) as Void {
        _iniziato = true;
        _inizioAllenamentoMs = oraMs;
        _fineContoMs = 0l;
        resetAvviso321();
        if (_conRiscaldamento) {
            // Riscaldamento sempre per primo, anche nell'allenamento libero (richiesta utente 13/12 sera).
            _fase = FASE_RISCALDAMENTO;
        } else if (_esercizi.size() == 0) {
            _fase = FASE_LIBERO;
        } else {
            _fase = FASE_ESERCIZIO;
            avviaLavoro(oraMs);
        }
    }

    public function avviaLavoro(oraMs as Long) as Void {
        var e = getEsercizio();
        if (_fase == FASE_ESERCIZIO && e != null && e.lavoroSec > 0) {
            _durataLavoroMs = e.lavoroSec.toLong() * 1000l;
            _fineLavoroMs = oraMs + _durataLavoroMs;
        } else {
            _durataLavoroMs = 0l;
            _fineLavoroMs = 0l;
        }
    }

    private function azzeraLavoro() as Void {
        _durataLavoroMs = 0l;
        _fineLavoroMs = 0l;
    }

    private function resetAvviso321() as Void {
        _ultimoSecAvviso = -1;
    }

    //! Da chiamare periodicamente (es. 250-500 ms). Gestisce scadenze automatiche.
    public function aggiornaEvento(oraMs as Long) as EventoMotore {
        if (_inPausa || _fase == FASE_FINE) {
            return EVENTO_NESSUNO;
        }
        if (_fase == FASE_CONTO && oraMs >= _fineContoMs) {
            avviaDopoConto(oraMs);
            return EVENTO_VIA;
        }
        if (_fase == FASE_RECUPERO && oraMs >= _fineRecuperoMs) {
            _fase = FASE_ESERCIZIO;
            resetAvviso321();
            avviaLavoro(oraMs);
            return EVENTO_FINE_RECUPERO;
        }
        if (_fase == FASE_ESERCIZIO && isATempo()) {
            if (_durataLavoroMs <= 0l) {
                avviaLavoro(oraMs);
            } else if (oraMs >= _fineLavoroMs) {
                serieFatta(oraMs);
                return EVENTO_FINE_LAVORO;
            }
        }
        return EVENTO_NESSUNO;
    }

    //! Utente completa la serie corrente (o inizia da riscaldamento/riposo/conto).
    //! Restituisce true se e' stata effettivamente completata una serie (per addLap).
    public function serieFatta(oraMs as Long) as Boolean {
        if (_inPausa) {
            return false;
        }
        if (_fase == FASE_CONTO) {
            avviaDopoConto(oraMs);
            return false;
        }
        if (_fase == FASE_RISCALDAMENTO) {
            _fase = (_esercizi.size() == 0) ? FASE_LIBERO : FASE_ESERCIZIO;
            resetAvviso321();
            avviaLavoro(oraMs);
            return false;
        }
        if (_fase == FASE_RIPOSO) {
            _fase = FASE_ESERCIZIO;
            resetAvviso321();
            avviaLavoro(oraMs);
            return false;
        }
        if (_fase != FASE_ESERCIZIO) {
            return false;
        }
        var e = _esercizi[_indice];
        // Serie rifatta con "Non sei qui?": non si conta due volte.
        var fatte = _compiute[_indice];
        var pos = _serie - 1;
        var gia = pos >= 0 && pos < fatte.size() && fatte[pos];
        if (!gia) {
            _serieFatte += 1;
            _fattePerEsercizio[_indice] = _fattePerEsercizio[_indice] + 1;
            if (pos >= 0 && pos < fatte.size()) { fatte[pos] = true; }
        }
        segna(_indice, _serie);
        azzeraLavoro();
        resetAvviso321();

        // Prossima serie da fare: stesso esercizio, poi i successivi, poi quelli saltati prima.
        // Senza "Non sei qui?" e' esattamente l'ordine della scheda.
        var prossima = prossimaDaFare(_indice, _serie);
        if (prossima == null) {
            _fase = FASE_FINE;
            _fineAllenamentoMs = oraMs;
            _haFineAllenamento = true;
            return true;
        }
        var cambia = prossima[0] != _indice;
        var succ = _esercizi[prossima[0]];
        _indice = prossima[0];
        _serie = prossima[1];

        if (cambia && (_riposoTraEsercizi || (_riposoScheda && e.lavoroSec <= 0 && succ.lavoroSec <= 0))) {
            _fase = FASE_RIPOSO;
            _inizioRiposoMs = oraMs;
            return true;
        }

        if (e.recuperoSec <= 0) {
            _fase = FASE_ESERCIZIO;
            avviaLavoro(oraMs);
        } else {
            _fase = FASE_RECUPERO;
            _durataRecuperoMs = e.recuperoSec.toLong() * 1000l;
            _fineRecuperoMs = oraMs + _durataRecuperoMs;
        }
        return true;
    }

    private function segna(i as Number, n as Number) as Void {
        if (i < 0 || i >= _segnate.size()) { return; }
        var a = _segnate[i];
        if (n >= 1 && n <= a.size()) { a[n - 1] = true; }
    }

    //! [indice, serie] della prossima serie non fatta dopo (i, n); null se sono tutte fatte.
    private function prossimaDaFare(i as Number, n as Number) as Array<Number>? {
        var a = _segnate[i];
        for (var k = n; k < a.size(); k++) { if (!a[k]) { return [i, k + 1]; } }
        for (var k = 0; k < n - 1 && k < a.size(); k++) { if (!a[k]) { return [i, k + 1]; } }
        var tot = _esercizi.size();
        for (var d = 1; d < tot; d++) {
            var j = (i + d) % tot;
            var b = _segnate[j];
            for (var k = 0; k < b.size(); k++) { if (!b[k]) { return [j, k + 1]; } }
        }
        return null;
    }

    //! true se la serie in corso e' l'ultima ancora da fare di tutto l'allenamento.
    public function isUltimaSerie() as Boolean {
        return _fase == FASE_ESERCIZIO && prossimaDaFare(_indice, _serie) == null;
    }

    //! "Non sei qui?" (17/12): va all'esercizio [indice] (0-based), serie [serie] (1-based), togliendo la pausa.
    //! Le serie fatte restano; quelle saltate restano da fare. false se la posizione non esiste.
    public function vaiA(indice as Number, serie as Number, oraMs as Long) as Boolean {
        if (_fase == FASE_FINE || _fase == FASE_LIBERO || _fase == FASE_CONTO) { return false; }
        if (isEmom() || isAmrap()) { return false; }
        if (indice < 0 || indice >= _esercizi.size()) { return false; }
        if (serie < 1 || serie > _esercizi[indice].serie) { return false; }
        if (_inPausa) { riprendi(oraMs); }
        _indice = indice;
        _serie = serie;
        _fase = FASE_ESERCIZIO;
        _fineRecuperoMs = 0l;
        _durataRecuperoMs = 0l;
        resetAvviso321();
        avviaLavoro(oraMs);
        return true;
    }

    //! Aggiunge secondi al recupero in corso (o al lavoro a tempo). Funziona anche in pausa.
    public function aggiungiSec(sec as Number) as Boolean {
        if (sec <= 0) {
            return false;
        }
        var delta = sec.toLong() * 1000l;
        if (_fase == FASE_RECUPERO) {
            _fineRecuperoMs += delta;
            _durataRecuperoMs += delta;
            resetAvviso321();
            return true;
        }
        if (_fase == FASE_ESERCIZIO && _durataLavoroMs > 0l) {
            _fineLavoroMs += delta;
            _durataLavoroMs += delta;
            resetAvviso321();
            return true;
        }
        return false;
    }

    //! Salta il recupero in corso e passa subito all'esercizio.
    public function saltaRecupero(oraMs as Long) as Boolean {
        if (_inPausa || _fase != FASE_RECUPERO) {
            return false;
        }
        _fase = FASE_ESERCIZIO;
        resetAvviso321();
        avviaLavoro(oraMs);
        return true;
    }

    //! Salta all'esercizio successivo (da menu rapido).
    public function saltaEsercizio(oraMs as Long) as Boolean {
        if (_inPausa) {
            riprendi(oraMs);
        }
        if (_fase == FASE_RISCALDAMENTO) {
            _fase = (_esercizi.size() == 0) ? FASE_LIBERO : FASE_ESERCIZIO;
            resetAvviso321();
            avviaLavoro(oraMs);
            return true;
        }
        if (_fase == FASE_ESERCIZIO || _fase == FASE_RECUPERO || _fase == FASE_RIPOSO) {
            azzeraLavoro();
            resetAvviso321();
            // Esercizio saltato col menu: le sue serie non si ripropongono piu'.
            var sk = _segnate[_indice];
            for (var k = 0; k < sk.size(); k++) { sk[k] = true; }
            var dest = prossimaDaFare(_indice, _serie);
            if (dest != null) {
                _indice = dest[0];
                _serie = dest[1];
                _fase = FASE_ESERCIZIO;
                avviaLavoro(oraMs);
            } else {
                _fase = FASE_FINE;
                _fineAllenamentoMs = oraMs;
                _haFineAllenamento = true;
            }
            return true;
        }
        return false;
    }

    //! Mette in pausa congelando tutti i timer.
    public function pausa(oraMs as Long) as Void {
        if (_inPausa || _fase == FASE_FINE) {
            return;
        }
        _inPausa = true;
        _inizioPausaMs = oraMs;
    }

    //! Riprende dalla pausa spostando avanti tutte le scadenze.
    public function riprendi(oraMs as Long) as Void {
        if (!_inPausa) {
            return;
        }
        var delta = oraMs - _inizioPausaMs;
        if (delta > 0l) {
            sposta(delta);
        }
        _inPausa = false;
    }

    public function sposta(ms as Long) as Void {
        if (ms <= 0l) {
            return;
        }
        if (_fase == FASE_CONTO) {
            _fineContoMs += ms;
        }
        if (_fase == FASE_RECUPERO) {
            _fineRecuperoMs += ms;
        }
        if (_fase == FASE_RIPOSO) {
            _inizioRiposoMs += ms;
        }
        if (_fase == FASE_ESERCIZIO && _durataLavoroMs > 0l) {
            _fineLavoroMs += ms;
        }
        if (_iniziato) {
            _pausaTotaleMs += ms;
        }
    }

    //! Termina l'allenamento manualmente.
    public function termina(oraMs as Long) as Void {
        if (_inPausa) {
            riprendi(oraMs);
        }
        _fase = FASE_FINE;
        _fineAllenamentoMs = oraMs;
        _haFineAllenamento = true;
        azzeraLavoro();
    }

    private static function clamp01(v as Float) as Float {
        if (v < 0.0f) {
            return 0.0f;
        }
        if (v > 1.0f) {
            return 1.0f;
        }
        return v;
    }
}
