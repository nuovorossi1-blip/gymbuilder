import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

//! Disegna la scritta GYMBUILDER bitmap per gli schermi MIP (260 e 218 px).
module Titolo {
    var _bmp as WatchUi.BitmapResource? = null;

    public function disegna(dc as Dc, cx as Number, cy as Number) as Void {
        var b = _bmp;
        if (b == null) {
            b = WatchUi.loadResource(Rez.Drawables.tela_titolo) as WatchUi.BitmapResource;
            _bmp = b;
        }
        var res = b as WatchUi.BitmapResource;
        dc.drawBitmap(cx - res.getWidth() / 2, cy - res.getHeight() / 2, res);
    }
}
