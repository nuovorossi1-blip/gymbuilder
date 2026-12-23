import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

//! Sfoglio verticale delle pagine sul Venu X1: la pagina corrente segue il dito e scorre con animazione.
class SfoglioVenu extends WatchUi.Drawable {
    private var _sessione as SessioneAllenamento?;
    private var _refCorrente as Graphics.BufferedBitmapReference?;
    private var _refVicina as Graphics.BufferedBitmapReference?;
    private var _bmpCorrente as Graphics.BufferedBitmap?;
    private var _bmpVicina as Graphics.BufferedBitmap?;
    private var _verso as Number = 1; // +1 = successiva da sotto, -1 = precedente da sopra
    private var _alt as Number = 0;
    private var _attivo as Boolean = false;
    private var _animando as Boolean = false;
    private var _cambia as Boolean = false;

    public function initialize() {
        Drawable.initialize({});
        locY = 0;
    }

    public function attivo() as Boolean {
        return _attivo;
    }

    public function animando() as Boolean {
        return _animando;
    }

    public function verso() as Number {
        return _verso;
    }

    //! Alloca le due bitmap a schermo intero e vi disegna la pagina corrente e quella vicina.
    public function avvia(sessione as SessioneAllenamento, verso as Number, alt as Number, larg as Number) as Boolean {
        annulla();
        if ((verso != 1 && verso != -1) || alt <= 0 || larg <= 0) {
            return false;
        }
        if (!(Graphics has :createBufferedBitmap)) {
            return false;
        }
        var n = sessione.numeroPagine();
        if (n <= 0) {
            return false;
        }
        try {
            _refCorrente = Graphics.createBufferedBitmap({:width => larg, :height => alt});
            _refVicina = Graphics.createBufferedBitmap({:width => larg, :height => alt});
            var b1 = (_refCorrente != null) ? _refCorrente.get() : null;
            var b2 = (_refVicina != null) ? _refVicina.get() : null;
            if (b1 == null || b2 == null
                    || !(b1 instanceof Graphics.BufferedBitmap)
                    || !(b2 instanceof Graphics.BufferedBitmap)) {
                rilascia();
                return false;
            }
            _bmpCorrente = b1 as Graphics.BufferedBitmap;
            _bmpVicina = b2 as Graphics.BufferedBitmap;

            var ora = SessioneAllenamento.oraCorrenteMs();
            var dc1 = (_bmpCorrente as Graphics.BufferedBitmap).getDc();
            dc1.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
            dc1.clear();
            VenuX1.disegna(dc1, sessione, ora);

            var cur = sessione.getPagina();
            var vicina = (verso > 0) ? ((cur + 1) % n) : ((cur + n - 1) % n);
            var dc2 = (_bmpVicina as Graphics.BufferedBitmap).getDc();
            dc2.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
            dc2.clear();
            sessione.disegnaPagina(dc2, vicina, ora);

            _sessione = sessione;
            _verso = verso;
            _alt = alt;
            locY = 0;
            _cambia = false;
            _animando = false;
            _attivo = true;
            return true;
        } catch (e) {
            rilascia();
            return false;
        }
    }

    public function muovi(dy as Number) as Void {
        if (!_attivo || _animando) {
            return;
        }
        locY = limita(dy, _verso, _alt);
        WatchUi.requestUpdate();
    }

    public function lascia(velocita as Number) as Void {
        if (!_attivo || _animando) {
            return;
        }
        var cur = Math.round(locY).toNumber();
        var dest = arrivo(cur, _alt, velocita);
        _cambia = (dest != 0);
        avviaAnimazione(cur, dest);
    }

    public function completa() as Void {
        if (!_attivo) {
            return;
        }
        var dest = -_verso * _alt;
        if (_animando) {
            if (_cambia) {
                return;
            }
            // Spento durante la cancellazione: un eventuale fineAnimazione non deve chiudere lo sfoglio.
            _attivo = false;
            WatchUi.cancelAllAnimations();
            _attivo = true;
            _animando = false;
        }
        _cambia = true;
        avviaAnimazione(Math.round(locY).toNumber(), dest);
    }

    private function avviaAnimazione(inizio as Number, dest as Number) as Void {
        if (inizio == dest) {
            fineAnimazione();
            return;
        }
        _animando = true;
        WatchUi.animate(self, :locY, WatchUi.ANIM_TYPE_EASE_OUT, inizio, dest, 0.20f, method(:fineAnimazione));
    }

    public function fineAnimazione() as Void {
        if (!_attivo) {
            return;
        }
        var cambia = _cambia;
        var verso = _verso;
        var sess = _sessione;
        _cambia = false;
        _animando = false;
        _attivo = false;
        if (cambia && sess != null) {
            if (verso > 0) {
                sess.paginaSuccessiva();
            } else {
                sess.paginaPrecedente();
            }
        }
        rilascia();
        locY = 0;
        WatchUi.requestUpdate();
    }

    public function annulla() as Void {
        var eraAnimato = _animando;
        _cambia = false;
        _animando = false;
        _attivo = false;
        if (eraAnimato) { WatchUi.cancelAllAnimations(); }
        rilascia();
        locY = 0;
    }

    public function disegna(dc as Dc) as Void {
        if (!_attivo) {
            return;
        }
        var c = _bmpCorrente;
        var v = _bmpVicina;
        if (c == null && _refCorrente != null) {
            c = _refCorrente.get() as Graphics.BufferedBitmap?;
        }
        if (v == null && _refVicina != null) {
            v = _refVicina.get() as Graphics.BufferedBitmap?;
        }
        if (c == null || v == null) {
            annulla();
            return;
        }
        var y = Math.round(locY).toNumber();
        dc.drawBitmap(0, y, c);
        dc.drawBitmap(0, y + _verso * _alt, v);
    }

    private function rilascia() as Void {
        _bmpCorrente = null;
        _bmpVicina = null;
        _refCorrente = null;
        _refVicina = null;
        _sessione = null;
    }

    public static function limita(dy as Number, verso as Number, alt as Number) as Number {
        if (alt <= 0) {
            return 0;
        }
        if (verso > 0) {
            if (dy > 0) { return 0; }
            if (dy < -alt) { return -alt; }
            return dy;
        }
        if (dy < 0) { return 0; }
        if (dy > alt) { return alt; }
        return dy;
    }

    public static function arrivo(locY as Number, alt as Number, velocita as Number) as Number {
        if (alt <= 0) {
            return 0;
        }
        var soglia = alt / 4;
        if (locY < 0) {
            if (-locY >= soglia || velocita <= -500) {
                return -alt;
            }
            return 0;
        }
        if (locY > 0) {
            if (locY >= soglia || velocita >= 500) {
                return alt;
            }
            return 0;
        }
        return 0;
    }
}
