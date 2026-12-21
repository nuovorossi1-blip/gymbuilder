import Toybox.Lang;

//! Riconoscitore deterministico: solo tempo/coordinate forniti, nessuna API di sistema.
//! Doppioni sotto 80 ms (stesso tocco mandato due volte dal firmware) ignorati.
class DoppioTocco {
    private var _ora as Long = -1l;
    private var _x as Number = 0;
    private var _y as Number = 0;

    public function initialize() {}

    public function azzera() as Void { _ora = -1l; }

    //! Il dito si e' spostato (onDrag): se si e' allontanato oltre 60 px dal primo tocco, la coppia si annulla.
    public function movimento(x as Number, y as Number) as Void {
        if (_ora < 0l) { return; }
        var dx = x - _x;
        var dy = y - _y;
        if (dx * dx + dy * dy > 3600) { azzera(); }
    }

    public static const MIN_DT_MS = 80l;

    public function tocco(oraMs as Long, x as Number, y as Number) as Boolean {
        var dt = oraMs - _ora;
        var dx = x - _x;
        var dy = y - _y;
        if (_ora >= 0l && dt >= 0l && dt < MIN_DT_MS && dx * dx + dy * dy <= 3600) {
            return false;
        }
        if (_ora >= 0l && dt >= MIN_DT_MS && dt <= 500l && dx * dx + dy * dy <= 3600) {
            azzera();
            return true;
        }
        // Un secondo tocco tardivo/lontano diventa il primo della nuova coppia.
        _ora = oraMs;
        _x = x;
        _y = y;
        return false;
    }
}
