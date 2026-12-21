import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

//! Caratteri: versione MIP (Forerunner 255/955). I nomi logici Graphics.FONT_* diventano font bitmap
//! Rajdhani Medium (risorse mip_*); le icone sono bitmap. Risorse caricate una volta sola.
module Caratteri {

    var _livello as Number = 2;
    var _font as Array<WatchUi.FontResource or Null> = [null, null, null, null, null, null, null, null, null] as Array<WatchUi.FontResource or Null>;

    var _bmpCuore as WatchUi.BitmapResource or Null = null;
    var _bmpFiamma as WatchUi.BitmapResource or Null = null;
    var _bmpFiammaTot as WatchUi.BitmapResource or Null = null;

    function slot(font as Graphics.FontType) as Number {
        if (font == Graphics.FONT_XTINY) { return 0; }
        if (font == Graphics.FONT_TINY) { return 1; }
        if (font == Graphics.FONT_SMALL) { return 2; }
        if (font == Graphics.FONT_MEDIUM) { return 3; }
        if (font == Graphics.FONT_LARGE) { return 4; }
        if (font == Graphics.FONT_NUMBER_MILD) { return 5; }
        if (font == Graphics.FONT_NUMBER_MEDIUM) { return 6; }
        if (font == Graphics.FONT_NUMBER_HOT) { return 7; }
        if (font == Graphics.FONT_NUMBER_THAI_HOT) { return 8; }
        return -1;
    }

    //! Misura delle scritte in base ai riquadri della pagina (scelta utente 21/12/2026): 1-2, 3, 4, 5, 6 o piu'.
    public function impostaRiquadri(n as Number) as Void {
        var l = (n <= 2) ? 0 : ((n == 3) ? 1 : ((n == 4) ? 2 : ((n == 5) ? 3 : 4)));
        if (l == _livello) { return; }
        _livello = l;
        for (var i = 0; i < 9; i++) { _font[i] = null; }
        for (var i = 0; i < 9; i++) { _font[i] = WatchUi.loadResource(CaratteriTabelle.id(_livello, i)) as WatchUi.FontResource; }
    }

    //! Font vero (bitmap) per il nome logico; qualunque altro font resta quello di sistema.
    function vero(font as Graphics.FontType) as Graphics.FontType {
        var s = slot(font);
        if (s < 0) { return font; }
        if (_font[s] == null) { _font[s] = WatchUi.loadResource(CaratteriTabelle.id(_livello, s)) as WatchUi.FontResource; }
        return _font[s] as WatchUi.FontResource;
    }

    public function testo(dc as Dc, x as Numeric, y as Numeric, font as Graphics.FontType, s as String or Number or Float, j as Number) as Void {
        dc.drawText(x, y, vero(font), s, j);
    }

    public function larghezza(dc as Dc, s as String, font as Graphics.FontType) as Number {
        return dc.getTextWidthInPixels(s, vero(font));
    }

    public function dimensioni(dc as Dc, s as String, font as Graphics.FontType) as [Number, Number] {
        return dc.getTextDimensions(s, vero(font));
    }

    public function altezza(dc as Dc, font as Graphics.FontType) as Number {
        return dc.getFontHeight(vero(font));
    }

    //! true se lo schermo e' a 260 px (altrimenti 218 px).
    function e260() as Boolean {
        return System.getDeviceSettings().screenWidth >= 240;
    }

    //! Ascent (asc) della tabella della risoluzione attuale; -1 se il font non e' uno dei 9 sostituiti.
    function ascTabella(font as Graphics.FontType) as Number {
        var s = slot(font);
        if (s < 0) { return -1; }
        return (e260() ? CaratteriTabelle.ASC_260 : CaratteriTabelle.ASC_218)[_livello][s] as Number;
    }

    //! Altezza riga h della tabella della risoluzione attuale; -1 se il font non e' uno dei 9 sostituiti.
    function hTabella(font as Graphics.FontType) as Number {
        var s = slot(font);
        if (s < 0) { return -1; }
        return (e260() ? CaratteriTabelle.H_260 : CaratteriTabelle.H_218)[_livello][s] as Number;
    }

    public function ascent(font as Graphics.FontType) as Number {
        var a = ascTabella(font);
        return (a < 0) ? Graphics.getFontAscent(font) : a;
    }

    public function descent(font as Graphics.FontType) as Number {
        var a = ascTabella(font);
        return (a < 0) ? Graphics.getFontDescent(font) : (hTabella(font) - a);
    }

    //! Parte visibile delle cifre [su, giu] dei font numerici Rajdhani Medium (altezza "nuova" della tabella + 3 px di margine).
    public function estensioneCifre(font as Graphics.FontType) as Array<Number>? {
        var s = slot(font);
        if (s < 5 || s > 8) { return null; }
        var n = (e260() ? CaratteriTabelle.CIFRE_260 : CaratteriTabelle.CIFRE_218)[_livello][s] as Number;
        return [n / 2 + 3, n / 2 + 3] as Array<Number>;
    }

    //! Disegna l'icona bitmap centrata su (cx, cy); false se l'icona non e' una di quelle gestite.
    public function icona(dc as Dc, icona as Number, cx as Number, cy as Number) as Boolean {
        var bmp = null;
        if (icona == Grafica.ICONA_CUORE) {
            if (_bmpCuore == null) { _bmpCuore = WatchUi.loadResource(Rez.Drawables.mip_cuore) as WatchUi.BitmapResource; }
            bmp = _bmpCuore;
        } else if (icona == Grafica.ICONA_FIAMMA) {
            if (_bmpFiamma == null) { _bmpFiamma = WatchUi.loadResource(Rez.Drawables.mip_fiamma) as WatchUi.BitmapResource; }
            bmp = _bmpFiamma;
        } else if (icona == Grafica.ICONA_FIAMMA_TOTALI) {
            if (_bmpFiammaTot == null) { _bmpFiammaTot = WatchUi.loadResource(Rez.Drawables.mip_fiamma_tot) as WatchUi.BitmapResource; }
            bmp = _bmpFiammaTot;
        }
        if (bmp == null) {
            return false;
        }
        var b = bmp as WatchUi.BitmapResource;
        dc.drawBitmap(cx - b.getWidth() / 2, cy - b.getHeight() / 2, b);
        return true;
    }
}
