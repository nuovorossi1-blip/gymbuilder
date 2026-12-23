import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;
import Toybox.System;

//! Caratteri bitmap (4 livelli, antialias) e icone per gli schermi MIP (260 e 218 px).
//! Ogni risorsa e' caricata al primo uso una volta sola; CART e CONTO si liberano con libera().
module FontMip {
    var _num as Array<WatchUi.FontResource or Null> = [null, null, null, null, null, null, null, null, null, null, null] as Array<WatchUi.FontResource or Null>;
    var _testo as Array<WatchUi.FontResource or Null> = [null, null, null, null, null, null, null, null, null] as Array<WatchUi.FontResource or Null>;
    var _etic as Array<WatchUi.FontResource or Null> = [null, null, null, null, null] as Array<WatchUi.FontResource or Null>;
    var _cart as Array<WatchUi.FontResource or Null> = [null, null, null, null] as Array<WatchUi.FontResource or Null>;
    var _conto as WatchUi.FontResource? = null;
    var _cuori as Array<WatchUi.BitmapResource or Null> = [null, null, null, null] as Array<WatchUi.BitmapResource or Null>;
    var _fiamme as Array<WatchUi.BitmapResource or Null> = [null, null] as Array<WatchUi.BitmapResource or Null>;

    function e260() as Boolean {
        return System.getDeviceSettings().screenWidth >= 240;
    }

    //! Indice del cap uguale o subito piu' piccolo (altrimenti il piu' piccolo in coda).
    function indicePerCap(caps as Array<Number>, cap as Number) as Number {
        var i = 0;
        while (i < caps.size() - 1 && caps[i] > cap) { i++; }
        return i;
    }

    function caricaFont(cache as Array<WatchUi.FontResource or Null>, i as Number, idRes as Lang.ResourceId) as Graphics.FontType {
        var f = cache[i];
        if (f == null) {
            f = WatchUi.loadResource(idRes) as WatchUi.FontResource;
            cache[i] = f;
        }
        return f as Graphics.FontType;
    }

    function indiceVicino(pxs as Array<Number>, target as Number) as Number {
        var best = 0;
        var diff = pxs[0] - target;
        if (diff < 0) { diff = -diff; }
        for (var i = 1; i < pxs.size(); i++) {
            var d = pxs[i] - target;
            if (d < 0) { d = -d; }
            if (d < diff) {
                diff = d;
                best = i;
            }
        }
        return best;
    }

    //! Carattere numerico Rajdhani Medium: [carattere, cap in px, base in px].
    public function num(cap as Number) as [Graphics.FontType, Number, Number] {
        var i = indicePerCap(FontMipTabelle.CAP_NUM as Array<Number>, cap);
        var pxs = (e260() ? FontMipTabelle.PX_NUM_260 : FontMipTabelle.PX_NUM_218) as Array<Number>;
        var basi = (e260() ? FontMipTabelle.BASE_NUM_260 : FontMipTabelle.BASE_NUM_218) as Array<Number>;
        return [caricaFont(_num, i, FontMipTabelle.idNum(i)), pxs[i], basi[i]];
    }

    //! Carattere dei testi Rajdhani Medium: [carattere, cap in px, base in px].
    public function testo(cap as Number) as [Graphics.FontType, Number, Number] {
        var i = indicePerCap(FontMipTabelle.CAP_TESTO as Array<Number>, cap);
        var pxs = (e260() ? FontMipTabelle.PX_TESTO_260 : FontMipTabelle.PX_TESTO_218) as Array<Number>;
        var basi = (e260() ? FontMipTabelle.BASE_TESTO_260 : FontMipTabelle.BASE_TESTO_218) as Array<Number>;
        return [caricaFont(_testo, i, FontMipTabelle.idTesto(i)), pxs[i], basi[i]];
    }

    //! Carattere delle etichette Roboto Regular: [carattere, cap in px, base in px].
    public function etic(cap as Number) as [Graphics.FontType, Number, Number] {
        var i = indicePerCap(FontMipTabelle.CAP_ETIC as Array<Number>, cap);
        var pxs = (e260() ? FontMipTabelle.PX_ETIC_260 : FontMipTabelle.PX_ETIC_218) as Array<Number>;
        var basi = (e260() ? FontMipTabelle.BASE_ETIC_260 : FontMipTabelle.BASE_ETIC_218) as Array<Number>;
        // Sul 218 px i tagli piu' piccoli condividono 9 px: riusa un solo font in RAM.
        while (i > 0 && pxs[i - 1] == pxs[i]) { i--; }
        return [caricaFont(_etic, i, FontMipTabelle.idEtic(i)), pxs[i], basi[i]];
    }

    //! Carattere del cartello (Barlow ExtraBold) all'indice [i]: [carattere, cap in px, base in px].
    public function cart(i as Number) as [Graphics.FontType, Number, Number]? {
        var caps = FontMipTabelle.CAP_CART as Array<Number>;
        if (i < 0 || i >= caps.size()) { return null; }
        var pxs = (e260() ? FontMipTabelle.PX_CART_260 : FontMipTabelle.PX_CART_218) as Array<Number>;
        var basi = (e260() ? FontMipTabelle.BASE_CART_260 : FontMipTabelle.BASE_CART_218) as Array<Number>;
        return [caricaFont(_cart, i, FontMipTabelle.idCart(i)), pxs[i], basi[i]];
    }

    //! Carattere del conto 3-2-1: [carattere, cap in px, base in px].
    public function conto() as [Graphics.FontType, Number, Number] {
        var f = _conto;
        if (f == null) {
            f = WatchUi.loadResource(Rez.Fonts.tela_conto) as WatchUi.FontResource;
            _conto = f;
        }
        var px = e260() ? FontMipTabelle.PX_CONTO_260 : FontMipTabelle.PX_CONTO_218;
        var base = e260() ? FontMipTabelle.BASE_CONTO_260 : FontMipTabelle.BASE_CONTO_218;
        return [f as Graphics.FontType, px, base];
    }

    //! Svuota dalla cache i caratteri temporanei (CART e CONTO).
    public function libera() as Void {
        for (var i = 0; i < _cart.size(); i++) { _cart[i] = null; }
        _conto = null;
    }

    //! Spazi vuoti [sinistra, destra] in millesimi di cap per il carattere numerico [ch].
    public function lati(ch as String) as Array<Number>? {
        return (FontMipTabelle.LATI as Dictionary).get(ch) as Array<Number>?;
    }

    //! Icona cuore piu' vicina a [hPx] pixel di altezza.
    public function cuore(hPx as Number) as WatchUi.BitmapResource {
        var pxs = (e260() ? FontMipTabelle.PX_CUORI_260 : FontMipTabelle.PX_CUORI_218) as Array<Number>;
        var i = indiceVicino(pxs, hPx);
        var b = _cuori[i];
        if (b == null) {
            b = WatchUi.loadResource(FontMipTabelle.idCuore(i)) as WatchUi.BitmapResource;
            _cuori[i] = b;
        }
        return b as WatchUi.BitmapResource;
    }

    //! Icona fiamma piu' vicina a [hPx] pixel di altezza.
    public function fiamma(hPx as Number) as WatchUi.BitmapResource {
        var pxs = (e260() ? FontMipTabelle.PX_FIAMME_260 : FontMipTabelle.PX_FIAMME_218) as Array<Number>;
        var i = indiceVicino(pxs, hPx);
        var b = _fiamme[i];
        if (b == null) {
            b = WatchUi.loadResource(FontMipTabelle.idFiamma(i)) as WatchUi.BitmapResource;
            _fiamme[i] = b;
        }
        return b as WatchUi.BitmapResource;
    }
}
