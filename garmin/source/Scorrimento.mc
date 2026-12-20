import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

//! Scorrimento verticale col dito con inerzia (solo schermi rettangolari touch, Venu X1).
//! La vista disegna le voci a y0 = yLista + i * altVoce - posizione.
class Scorrimento {
    public static const SOGLIA_TOCCO = 10;
    public static const ATTRITO = 0.92f;
    public static const PASSO_MS = 50;
    public static const VEL_MIN = 0.5f;

    public var posizione as Float = 0.0f;
    public var massimo as Float = 0.0f;
    private var _vel as Float = 0.0f;
    private var _yInizio as Number = 0;
    private var _yPrec as Number = 0;
    private var _tPrec as Number = 0;
    private var _mosso as Boolean = false;
    private var _tUltimo as Number = 0;
    private var _timer as Timer.Timer? = null;

    public function initialize() {
    }

    public function impostaLimiti(altContenuto as Number, altFinestra as Number) as Void {
        var m = altContenuto - altFinestra;
        massimo = (m > 0) ? m.toFloat() : 0.0f;
        posizione = limita(posizione, massimo);
    }

    public function trascina(e as WatchUi.DragEvent) as Void {
        var y = e.getCoordinates()[1];
        var ora = System.getTimer();
        var tipo = e.getType();
        _tUltimo = ora;
        if (tipo == WatchUi.DRAG_TYPE_START) {
            ferma();
            _yInizio = y;
            _yPrec = y;
            _tPrec = ora;
            _mosso = false;
            _vel = 0.0f;
        } else if (tipo == WatchUi.DRAG_TYPE_CONTINUE) {
            var dy = y - _yPrec;
            posizione = limita(posizione - dy, massimo);
            var dt = ora - _tPrec;
            if (dt < 1) { dt = 1; }
            _vel = -dy.toFloat() * PASSO_MS / dt;
            var spost = y - _yInizio;
            if (spost < 0) { spost = -spost; }
            if (spost > SOGLIA_TOCCO) { _mosso = true; }
            _yPrec = y;
            _tPrec = ora;
            WatchUi.requestUpdate();
        } else if (tipo == WatchUi.DRAG_TYPE_STOP) {
            var v = (_vel < 0) ? -_vel : _vel;
            if (_mosso && v > 1) {
                if (_timer == null) { _timer = new Timer.Timer(); }
                (_timer as Timer.Timer).start(method(:passo), PASSO_MS, true);
            }
        }
    }

    public function passo() as Void {
        posizione = limita(posizione + _vel, massimo);
        _vel = velocitaDopo(_vel);
        var v = (_vel < 0) ? -_vel : _vel;
        if (v < VEL_MIN || posizione <= 0.0f || posizione >= massimo) {
            ferma();
        }
        WatchUi.requestUpdate();
    }

    public function ferma() as Void {
        if (_timer != null) {
            (_timer as Timer.Timer).stop();
        }
        _timer = null;
        _vel = 0.0f;
    }

    public function eraTrascinamento() as Boolean {
        return _mosso && (System.getTimer() - _tUltimo) < 400;
    }

    //! Porta la voce `indice` dentro la finestra spostando la posizione il minimo necessario.
    public function portaInVista(indice as Number, altVoce as Number, altFinestra as Number) as Void {
        var cima = (indice * altVoce).toFloat();
        var fondo = cima + altVoce;
        if (cima < posizione) {
            posizione = cima;
        } else if (fondo > posizione + altFinestra) {
            posizione = fondo - altFinestra;
        }
        posizione = limita(posizione, massimo);
    }

    public static function limita(v as Float, max as Float) as Float {
        if (v < 0.0f) { return 0.0f; }
        if (v > max) { return max; }
        return v;
    }

    public static function velocitaDopo(v as Float) as Float {
        return v * ATTRITO;
    }

    public static function indiceVoce(yTocco as Number, yInizioLista as Number, altVoce as Number, posizione as Float, n as Number) as Number {
        if (yTocco < yInizioLista || altVoce <= 0) { return -1; }
        var i = Math.floor((yTocco - yInizioLista + posizione) / altVoce).toNumber();
        if (i < 0 || i >= n) { return -1; }
        return i;
    }
}
