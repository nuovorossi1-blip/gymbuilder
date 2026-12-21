import Toybox.Graphics;
import Toybox.Lang;

//! Caratteri: versione di SISTEMA (tutti i dispositivi tranne i MIP). Passa tutto ai font del dispositivo.
module Caratteri {

    public function impostaRiquadri(n as Number) as Void {}

    public function testo(dc as Dc, x as Numeric, y as Numeric, font as Graphics.FontType, s as String or Number or Float, j as Number) as Void {
        dc.drawText(x, y, font, s, j);
    }

    public function larghezza(dc as Dc, s as String, font as Graphics.FontType) as Number {
        return dc.getTextWidthInPixels(s, font);
    }

    public function dimensioni(dc as Dc, s as String, font as Graphics.FontType) as [Number, Number] {
        return dc.getTextDimensions(s, font);
    }

    public function altezza(dc as Dc, font as Graphics.FontType) as Number {
        return dc.getFontHeight(font);
    }

    public function ascent(font as Graphics.FontType) as Number {
        return Graphics.getFontAscent(font);
    }

    public function descent(font as Graphics.FontType) as Number {
        return Graphics.getFontDescent(font);
    }

    //! Parte visibile delle cifre [su, giu] per i font numerici personalizzati; null = usa la stima di Grafica.
    public function estensioneCifre(font as Graphics.FontType) as Array<Number>? {
        return null;
    }

    //! Sui dispositivi di sistema le icone restano quelle disegnate da Grafica.
    public function icona(dc as Dc, icona as Number, cx as Number, cy as Number) as Boolean {
        return false;
    }
}
