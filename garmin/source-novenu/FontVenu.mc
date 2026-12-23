import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

//! Sostituto vuoto di FontVenu per i modelli tondi: le risorse dei caratteri Venu non ci sono.
module FontVenu {
    public function bitmap(numeri as Boolean, cap as Number) as [Graphics.FontType, Number, Number]? {
        return null;
    }

    public function cartello(i as Number) as [Graphics.FontType, Number, Number]? {
        return null;
    }

    public function conto() as [Graphics.FontType, Number, Number]? {
        return null;
    }

    public function fiamma(grande as Boolean) as WatchUi.BitmapResource? {
        return null;
    }

    public function lati(ch as String) as Array<Number>? {
        return null;
    }

    public function precaricaUno() as Boolean {
        return false;
    }

    public function etichetta(dim as Number) as Graphics.FontType {
        return Graphics.FONT_XTINY;
    }
}
