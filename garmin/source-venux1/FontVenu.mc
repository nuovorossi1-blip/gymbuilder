import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

//! Caratteri del Venu X1: Rajdhani Medium bitmap (numeri e testi) e Roboto vettoriale del dispositivo (etichette).
//! Ogni carattere e' caricato una volta sola e tenuto qui.
module FontVenu {
    var _numeri as Array<WatchUi.FontResource or Null> = [null, null, null, null, null, null, null, null, null] as Array<WatchUi.FontResource or Null>;
    var _testi as Array<WatchUi.FontResource or Null> = [null, null, null, null, null, null, null, null] as Array<WatchUi.FontResource or Null>;
    var _cartelli as Array<WatchUi.FontResource or Null> = [null, null, null, null] as Array<WatchUi.FontResource or Null>;
    var _conto as WatchUi.FontResource? = null;
    var _fiamme as Array<WatchUi.BitmapResource or Null> = [null, null] as Array<WatchUi.BitmapResource or Null>;
    var _etichette as Dictionary = {};

    //! [carattere, altezza maiuscola, linea di base]: quello con altezza uguale o subito piu' piccola di [cap],
    //! altrimenti il piu' piccolo.
    public function bitmap(numeri as Boolean, cap as Number) as [Graphics.FontType, Number, Number]? {
        var caps = (numeri ? FontVenuTabelle.CAP_NUMERI : FontVenuTabelle.CAP_TESTO) as Array<Number>;
        var basi = (numeri ? FontVenuTabelle.BASE_NUMERI : FontVenuTabelle.BASE_TESTO) as Array<Number>;
        var i = 0;
        while (i < caps.size() - 1 && caps[i] > cap) { i++; }
        var cache = numeri ? _numeri : _testi;
        var f = cache[i];
        if (f == null) {
            f = WatchUi.loadResource(FontVenuTabelle.id(numeri, i)) as WatchUi.FontResource;
            cache[i] = f;
        }
        return [f as Graphics.FontType, caps[i], basi[i]];
    }

    //! Carattere del cartello (Barlow Condensed ExtraBold) all'indice [i], caricato al primo uso.
    public function cartello(i as Number) as [Graphics.FontType, Number, Number]? {
        var caps = FontVenuTabelle.CAP_CARTELLO as Array<Number>;
        var basi = FontVenuTabelle.BASE_CARTELLO as Array<Number>;
        if (i < 0 || i >= caps.size()) { return null; }
        var f = _cartelli[i];
        if (f == null) {
            f = WatchUi.loadResource(FontVenuTabelle.idCartello(i)) as WatchUi.FontResource;
            _cartelli[i] = f;
        }
        return [f as Graphics.FontType, caps[i], basi[i]];
    }

    //! Carattere del conto alla rovescia iniziale (356 px), caricato al primo uso.
    public function conto() as [Graphics.FontType, Number, Number]? {
        var f = _conto;
        if (f == null) {
            f = WatchUi.loadResource(Rez.Fonts.venu_conto) as WatchUi.FontResource;
            _conto = f;
        }
        return [f as Graphics.FontType, FontVenuTabelle.CAP_CONTO, FontVenuTabelle.BASE_CONTO];
    }

    //! Icona fiamma a colori (33 px se [grande], altrimenti 26 px), caricata al primo uso.
    public function fiamma(grande as Boolean) as WatchUi.BitmapResource? {
        var idx = grande ? 0 : 1;
        var b = _fiamme[idx];
        if (b == null) {
            b = WatchUi.loadResource(grande ? Rez.Drawables.v_spettro_33 : Rez.Drawables.v_spettro_26) as WatchUi.BitmapResource;
            _fiamme[idx] = b;
        }
        return b;
    }

    //! Spazi vuoti [sinistra, destra] in millesimi di cap per il carattere numerico [ch].
    public function lati(ch as String) as Array<Number>? {
        return (FontVenuTabelle.LATI as Dictionary).get(ch) as Array<Number>?;
    }

    //! Carica un solo carattere bitmap non ancora pronto (prima i numeri, poi i testi); false se sono tutti pronti.
    public function precaricaUno() as Boolean {
        for (var i = 0; i < _numeri.size(); i++) {
            if (_numeri[i] == null) {
                _numeri[i] = WatchUi.loadResource(FontVenuTabelle.id(true, i)) as WatchUi.FontResource;
                return true;
            }
        }
        for (var i = 0; i < _testi.size(); i++) {
            if (_testi[i] == null) {
                _testi[i] = WatchUi.loadResource(FontVenuTabelle.id(false, i)) as WatchUi.FontResource;
                return true;
            }
        }
        return false;
    }

    //! [dim] e' il corpo (em) delle anteprime; ":size" di getVectorFont e' l'altezza della riga (1,172 em in Roboto).
    public function etichetta(dim as Number) as Graphics.FontType {
        var f = _etichette.get(dim);
        if (f == null) {
            if (Graphics has :getVectorFont) {
                f = Graphics.getVectorFont({:face => "RobotoRegular", :size => (dim * 1172 + 500) / 1000});
            }
            if (f == null) { f = Graphics.FONT_XTINY; }
            _etichette.put(dim, f);
        }
        return f as Graphics.FontType;
    }
}
