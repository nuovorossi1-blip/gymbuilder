import Toybox.Graphics;
import Toybox.Lang;

//! Titolo GYMBUILDER per gli schermi AMOLED tondi di sistema.
module Titolo {
    public function disegna(dc as Dc, cx as Number, cy as Number) as Void {
        var f = Graphics.FONT_XTINY;
        var wGym = dc.getTextWidthInPixels("GYM", f);
        var wBuilder = dc.getTextWidthInPixels("BUILDER", f);
        var x = cx - (wGym + wBuilder) / 2;
        var j = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, cy, f, "GYM", j);
        dc.setColor(0xF5A623, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x + wGym, cy, f, "BUILDER", j);
    }
}
