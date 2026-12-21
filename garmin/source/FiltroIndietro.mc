import Toybox.Lang;

//! Distingue il BACK fisico dal KEY_ESC sintetico generato da uno swipe destro.
//! Deterministico: solo tempi forniti, nessuna API di sistema.
class FiltroIndietro {
    private var _dragMs as Long = -1l;
    private var _pressioneMs as Long = -1l;

    public function initialize() {}

    //! Il dito si e' mosso sullo schermo (onDrag o onSwipe).
    public function trascinamento(oraMs as Long) as Void {
        _dragMs = oraMs;
        _pressioneMs = -1l;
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
        _pressioneMs = -1l;
        if (dragRecente(oraMs)) { return false; }
        return premuto || !richiediPressione;
    }

    //! Vero se il dito si e' mosso da meno di 1 s (per filtrare tasti sintetici dopo un gesto).
    public function trascinamentoRecente(oraMs as Long) as Boolean { return dragRecente(oraMs); }

    private function dragRecente(oraMs as Long) as Boolean {
        var dt = oraMs - _dragMs;
        return _dragMs >= 0l && dt >= 0l && dt <= 1000l;
    }
}
