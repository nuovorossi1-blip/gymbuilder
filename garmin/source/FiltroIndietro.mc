import Toybox.Lang;

//! Distingue il BACK fisico dal KEY_ESC sintetico generato da uno swipe destro.
//! Deterministico: solo tempi forniti, nessuna API di sistema.
class FiltroIndietro {
    private var _dragMs as Long = -1l;
    private var _pressioneMs as Long = -1l;
    private var _ultimoIntervallo as Long = -1l;
    private var _ditoNoto as Boolean = false;
    private var _ditoX as Number = 0;
    private var _ditoY as Number = 0;

    public function initialize() {}

    //! Il dito si e' mosso sullo schermo (onDrag o onSwipe).
    public function trascinamento(oraMs as Long) as Void {
        _dragMs = oraMs;
        _pressioneMs = -1l;
    }

    //! DRAG_TYPE_START: ricorda dove si e' posato il dito, senza contare come trascinamento.
    public function iniziaDito(x as Number, y as Number) as Void {
        _ditoNoto = true;
        _ditoX = x;
        _ditoY = y;
    }

    //! Altri onDrag: e' un trascinamento solo oltre 20 px dall'inizio (un tocco fermo non blocca il tasto).
    public function muoviDito(oraMs as Long, x as Number, y as Number) as Void {
        if (!_ditoNoto) {
            iniziaDito(x, y);
            return;
        }
        var dx = x - _ditoX;
        var dy = y - _ditoY;
        if (dx * dx + dy * dy > 400) { trascinamento(oraMs); }
    }

    //! onKeyPressed(KEY_ESC): conta come pressione fisica solo se non c'e' un trascinamento recente.
    public function pressioneFisica(oraMs as Long) as Void {
        if (dragRecente(oraMs)) { return; }
        _pressioneMs = oraMs;
    }

    public function azzeraPressione() as Void { _pressioneMs = -1l; }

    //! onKey(KEY_ESC). richiediPressione=true sugli schermi rettangolari (serve onKeyPressed prima).
    public function escValido(oraMs as Long, richiediPressione as Boolean) as Boolean {
        var intervallo = oraMs - _pressioneMs;
        var premuto = _pressioneMs >= 0l && intervallo >= 0l && intervallo < 1500l;
        // Venu: lo swipe destro manda la pressione e onBack in 6-9 ms, il trascinamento arriva solo dopo.
        _ultimoIntervallo = (_pressioneMs >= 0l) ? intervallo : -1l;
        _pressioneMs = -1l;
        if (dragRecente(oraMs)) { return false; }
        return premuto || !richiediPressione;
    }

    //! Vero se l'ultimo ESC e' arrivato subito dopo la pressione (< 60 ms): forse e' uno swipe destro.
    public function sospetto() as Boolean {
        return _ultimoIntervallo >= 0l && _ultimoIntervallo < 60l;
    }

    //! Vero se il dito si e' mosso da meno di 1 s (per filtrare tasti sintetici dopo un gesto).
    public function trascinamentoRecente(oraMs as Long) as Boolean { return dragRecente(oraMs); }

    private function dragRecente(oraMs as Long) as Boolean {
        var dt = oraMs - _dragMs;
        return _dragMs >= 0l && dt >= 0l && dt <= 1000l;
    }
}
