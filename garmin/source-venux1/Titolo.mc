import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

//! Titolo GYMBUILDER bitmap (Barlow Condensed ExtraBold) per Venu X1.
module Titolo {
    var _bmp as WatchUi.BitmapResource?;

    public function disegna(dc as Dc, cx as Number, cy as Number) as Void {
        var b = _bmp;
        if (b == null) {
            b = WatchUi.loadResource(Rez.Drawables.v_titolo) as WatchUi.BitmapResource;
            _bmp = b;
        }
        if (b != null) {
            dc.drawBitmap(cx - b.getWidth() / 2, cy - b.getHeight() / 2, b);
        }
    }
}
