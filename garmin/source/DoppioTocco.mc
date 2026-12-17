import Toybox.Lang;

//! Riconoscitore deterministico: solo tempo/coordinate forniti, nessuna API di sistema.
class DoppioTocco {
    private var _ora as Long = -1l;
    private var _x as Number = 0;
    private var _y as Number = 0;

    public function initialize() {}

    public function azzera() as Void { _ora = -1l; }

    public function tocco(oraMs as Long, x as Number, y as Number) as Boolean {
        var dt = oraMs - _ora;
        var dx = x - _x;
        var dy = y - _y;
        if (_ora >= 0l && dt >= 0l && dt <= 500l && dx * dx + dy * dy <= 3600) {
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
