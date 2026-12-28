import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

//! Menu iniziale GymBuilder: sui tondi le voci seguono ORDINE_TONDO (come sul Galaxy Watch).
//! Finestra scorrevole a 3 righe (voce attiva sempre al centro dello schermo tondo).
class HomeMenuView extends WatchUi.View {
    public static const VOCE_SCHEDA = 0;
    public static const VOCE_LIBERO = 1;
    public static const VOCE_PERSONALIZZATO = 2;
    public static const VOCE_TABATA = 3;
    public static const VOCE_COLLEGA = 4;
    public static const VOCE_IMPOSTAZIONI = 5;
    public static const VOCE_EMOM = 6;
    public static const VOCE_AMRAP = 7;
    public static const VOCE_BICI = 8;
    public static const VOCE_CORSA = 9;
    public static const VOCE_CAMMINATA = 10;
    public static const VOCE_OGGI = 11;
    //! Ordine delle voci sugli schermi tondi (come sul Galaxy Watch).
    public static const ORDINE_TONDO = [
        VOCE_SCHEDA,
        VOCE_LIBERO,
        VOCE_PERSONALIZZATO,
        VOCE_TABATA,
        VOCE_EMOM,
        VOCE_AMRAP,
        VOCE_BICI,
        VOCE_CORSA,
        VOCE_CAMMINATA,
        VOCE_OGGI,
        VOCE_COLLEGA,
        VOCE_IMPOSTAZIONI
    ] as Array<Number>;
    //! Voci della lista Venu (disegnaVenu, voceA, voceAlCentro).
    private static const NUM_VOCI = 6;
    private static const SUB_LIBERO = "Serie al tuo ritmo";
    private static const SUB_CARDIO = "Tempo, calorie, distanza, intervalli";

    public static function titoloVoce(i as Number) as String {
        var titoli = ["La mia scheda", "Libero", "Personalizzato", "Tabata", "Collega", "Impostazioni", "EMOM", "AMRAP",
            "Bicicletta", "Corsa", "Camminata", "Oggi"] as Array<String>;
        return (i >= 0 && i < titoli.size()) ? titoli[i] : "";
    }

    private var _sel as Number; // posizione in ORDINE_TONDO
    private var _subScheda as String;
    private var _subPers as String;
    private var _subTabata as String;
    private var _subCollega as String;
    private var _subImpostazioni as String;
    private var _subEmom as String;
    private var _subAmrap as String;
    private var _codaCount as Number;
    private var _scorri as Scorrimento = new Scorrimento();

    public function initialize() {
        View.initialize();
        _sel = 0;
        _subScheda = "Forza Prova · 3 es";
        _subPers = "4 es · 3x10";
        _subTabata = "20s/10s · 8 giri";
        _subCollega = "Abbina telefono";
        _subImpostazioni = "Suono si' · Vibr si'";
        _subEmom = "10 minuti";
        _subAmrap = "12 minuti";
        _codaCount = 0;
        aggiornaSottotitoli();
    }

    public function onShow() as Void {
        aggiornaSottotitoli();
        // Se collegato e c'e' rete, invia coda e aggiorna la scheda settimanale (senza bloccare offline).
        Sincro.sincronizzaSeServe();
    }

    public function aggiornaSottotitoli() as Void {
        var idx = Archivio.leggiIndiceSedute();
        if (idx.size() > 0) {
            var prima = idx[0];
            var tit = Archivio.leggiStringa(prima, "titolo", "Seduta");
            if (idx.size() > 1) {
                _subScheda = tit + " · " + idx.size().toString() + " sessioni";
            } else {
                var nEs = Archivio.leggiNumero(prima, "nEs", 0);
                _subScheda = tit + " · " + nEs.toString() + " es";
            }
        } else {
            var sch = Archivio.caricaSchedaProva();
            _subScheda = sch.titolo + " · " + sch.esercizi.size().toString() + " es";
        }

        var pers = Archivio.caricaPersonalizzato();
        if (pers.lavoroSec > 0) {
            _subPers = pers.esercizi.toString() + " es · " + pers.serie.toString() + "x" + Grafica.formattaSecondiBreve(pers.lavoroSec);
        } else {
            _subPers = pers.esercizi.toString() + " es · " + pers.serie.toString() + "x" + pers.testoRipetizioni();
        }

        var tab = Archivio.caricaTabata();
        _subTabata = tab.lavoroSec.toString() + "/" + tab.recuperoSec.toString() + "s · " + tab.giri.toString() + " giri";
        if (tab.movimenti > 1) {
            _subTabata += " x" + tab.movimenti.toString();
        }

        if (Archivio.isCollegato()) {
            _subCollega = Sincro.isInCorso() ? "Sincro..." : "Collegato";
        } else {
            _subCollega = "Abbina telefono";
        }

        _subImpostazioni = ImpostazioniView.sottotitoloMenu(
            Archivio.leggiSuonoAttivo(),
            Archivio.leggiVibrazioneAttiva()
        );
        _subEmom = Archivio.caricaMinuti("EMOM").toString() + " minuti";
        _subAmrap = Archivio.caricaMinuti("AMRAP").toString() + " minuti";

        _codaCount = Archivio.contaCodaRisultati();
    }

    public function onHide() as Void {
        _scorri.ferma();
    }

    public function scorrimento() as Scorrimento {
        return _scorri;
    }

    //! Venu: voce sotto la coordinata y dello schermo (-1 se nessuna).
    public function voceA(y as Number) as Number {
        var h = System.getDeviceSettings().screenHeight;
        if (y >= h * 88 / 100) { return -1; }
        return Scorrimento.indiceVoce(y, h * 14 / 100, h * 17 / 100, _scorri.posizione, NUM_VOCI);
    }

    //! Venu: voce sotto il centro dell'area lista (per il tasto START).
    public function voceAlCentro() as Number {
        var h = System.getDeviceSettings().screenHeight;
        var yLista = h * 14 / 100;
        var yFine = h * 88 / 100;
        var i = voceA((yLista + yFine) / 2);
        if (i < 0) {
            i = (_scorri.posizione > 0.0f) ? (NUM_VOCI - 1) : 0;
        }
        return i;
    }

    //! Adatta il nome voce in maiuscolo scendendo di font (SMALL -> TINY -> XTINY) prima di troncare.
    private function adattaTitoloVoce(dc as Dc, testo as String, fontPartenza as Graphics.FontType, maxW as Number) as [Graphics.FontType, String] {
        var fonts = [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>;
        var inizio = 0;
        if (fontPartenza == Graphics.FONT_TINY) {
            inizio = 1;
        } else if (fontPartenza == Graphics.FONT_XTINY) {
            inizio = 2;
        }
        for (var i = inizio; i < fonts.size(); i++) {
            var f = fonts[i];
            if (Caratteri.larghezza(dc, testo, f) <= maxW) {
                return [f, testo];
            }
        }
        var fMin = Graphics.FONT_XTINY;
        return [fMin, Grafica.troncaTesto(dc, testo, fMin, maxW)];
    }

    //! Disegno Venu: lista scorrevole a 6 voci con intestazione e piede fissi.
    private function disegnaVenu(dc as Dc) as Void {
        var w = dc.getWidth();
        var cx = w / 2;
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        dc.setColor(ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
        Caratteri.testo(dc, cx, VenuX1.py(dc, 7), Graphics.FONT_XTINY, "GYMBUILDER", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        VenuX1.lineaOro(dc, VenuX1.px(dc, 6), VenuX1.py(dc, 12), VenuX1.px(dc, 88));

        var yLista = VenuX1.py(dc, 14);
        var yFine = VenuX1.py(dc, 88);
        var altVoce = VenuX1.py(dc, 17);
        var maxW = VenuX1.px(dc, 88);
        _scorri.impostaLimiti(NUM_VOCI * altVoce, yFine - yLista);
        var pos = _scorri.posizione.toNumber();

        dc.setClip(0, yLista, w, yFine - yLista);
        for (var i = 0; i < NUM_VOCI; i++) {
            var y0 = yLista + i * altVoce - pos;
            if (y0 + altVoce < yLista || y0 > yFine) { continue; }
            var titAd = adattaTitoloVoce(dc, TelaVenu.maiuscolo(HomeMenuView.titoloVoce(i)), Graphics.FONT_SMALL, maxW);
            var fontTit = titAd[0];
            var tit = titAd[1];
            var tsub = Grafica.troncaTesto(dc, sottotitolo(i), Graphics.FONT_XTINY, maxW);
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            Caratteri.testo(dc, cx, y0 + altVoce * 32 / 100, fontTit, tit, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            var colSub = ZoneCardio.COLORE_ORO;
            if (i == VOCE_COLLEGA && Archivio.isCollegato()) {
                colSub = ZoneCardio.COLORE_Z3;
            }
            dc.setColor(colSub, Graphics.COLOR_TRANSPARENT);
            Caratteri.testo(dc, cx, y0 + altVoce * 78 / 100, Graphics.FONT_XTINY, tsub, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            if (i < NUM_VOCI - 1) {
                VenuX1.lineaOro(dc, VenuX1.px(dc, 6), y0 + altVoce, VenuX1.px(dc, 88));
            }
        }
        dc.clearClip();

        var footer = "";
        if (Sincro.isInCorso()) {
            footer = "Sincronizzo...";
        } else if (_codaCount > 0) {
            footer = "Coda: " + _codaCount.toString() + " da inviare";
        }
        if (footer.length() > 0) {
            dc.setColor(ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
            Caratteri.testo(dc, cx, VenuX1.py(dc, 94), Graphics.FONT_XTINY, footer, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    public function sottotitolo(i as Number) as String {
        var sub = [_subScheda, SUB_LIBERO, _subPers, _subTabata, _subCollega, _subImpostazioni, _subEmom, _subAmrap,
            SUB_CARDIO, SUB_CARDIO, SUB_CARDIO, KcalOggi.totale().toString() + " kcal"] as Array<String>;
        return (i >= 0 && i < sub.size()) ? sub[i] : "";
    }

    public function getSelezione() as Number {
        return ORDINE_TONDO[_sel];
    }

    public function sposta(delta as Number) as Void {
        var n = ORDINE_TONDO.size();
        _sel = (_sel + delta + n) % n;
        WatchUi.requestUpdate();
    }

    public function onUpdate(dc as Dc) as Void {
        if (Grafica.oscuraInRiposo(dc)) { return; }
        aggiornaSottotitoli();
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;

        if (Grafica.rettangolare(w, h)) {
            disegnaVenu(dc);
            return;
        }

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        // Intestazione
        Titolo.disegna(dc, cx, (h * 12) / 100);
        dc.setColor(ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
        dc.drawLine((w * 26) / 100, (h * 19) / 100, (w * 74) / 100, (h * 19) / 100);

        var n = ORDINE_TONDO.size();
        var slots = [
            ORDINE_TONDO[(_sel + n - 1) % n],
            ORDINE_TONDO[_sel],
            ORDINE_TONDO[(_sel + 1) % n]
        ] as Array<Number>;
        var ys = [(h * 32) / 100, (h * 53) / 100, (h * 74) / 100];
        var rowH = (h * 20) / 100;

        for (var s = 0; s < 3; s++) {
            var i = slots[s];
            var y = ys[s];
            var maxW = Grafica.larghezzaCorda(w, h, y, 20);
            var attivo = (s == 1);

            if (attivo) {
                var boxX = cx - maxW / 2;
                var boxY = y - rowH / 2;
                dc.setColor(0x222222, Graphics.COLOR_TRANSPARENT);
                dc.fillRoundedRectangle(boxX, boxY, maxW, rowH, 8);
                dc.setColor(ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(2);
                dc.drawRoundedRectangle(boxX, boxY, maxW, rowH, 8);
                dc.setPenWidth(1);
            }

            var fontBase = attivo ? Graphics.FONT_SMALL : Graphics.FONT_TINY;
            var titAd = adattaTitoloVoce(dc, TelaVenu.maiuscolo(HomeMenuView.titoloVoce(i)), fontBase, maxW - 14);
            var fontTit = titAd[0];
            var testoTitolo = titAd[1];
            var testoSub = Grafica.troncaTesto(dc, sottotitolo(i), Graphics.FONT_XTINY, maxW - 14);

            dc.setColor(attivo ? Graphics.COLOR_WHITE : Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            Caratteri.testo(dc, cx, y - (rowH * 21) / 100, fontTit, testoTitolo, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

            var colSub = attivo ? ZoneCardio.COLORE_ORO : Graphics.COLOR_DK_GRAY;
            if (i == VOCE_COLLEGA && Archivio.isCollegato() && attivo) {
                colSub = ZoneCardio.COLORE_Z3;
            }
            dc.setColor(colSub, Graphics.COLOR_TRANSPARENT);
            Caratteri.testo(dc, cx, y + (rowH * 24) / 100, Graphics.FONT_XTINY, testoSub, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }

        // Pie' di pagina
        var footer = "START scegli";
        var colFooter = Graphics.COLOR_LT_GRAY;
        if (Sincro.isInCorso()) {
            footer = "Sincronizzo...";
            colFooter = ZoneCardio.COLORE_ORO;
        } else if (_codaCount > 0) {
            footer = "Coda: " + _codaCount.toString() + " da inviare";
            colFooter = ZoneCardio.COLORE_ORO;
        }
        dc.setColor(colFooter, Graphics.COLOR_TRANSPARENT);
        Caratteri.testo(dc, cx, (h * 90) / 100, Graphics.FONT_XTINY, footer, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

//! Gestione tasti del menu iniziale: SU/GIU naviga, START sceglie, BACK esce dall'app.
//! Sul Venu X1 (rettangolare) la lista scorre col dito e il tocco apre la voce.
class HomeMenuDelegate extends WatchUi.BehaviorDelegate {
    private var _view as HomeMenuView;
    private var _rett as Boolean;

    public function initialize(view as HomeMenuView) {
        BehaviorDelegate.initialize();
        _view = view;
        var ds = System.getDeviceSettings();
        _rett = Grafica.rettangolare(ds.screenWidth, ds.screenHeight);
    }

    public function onDrag(e as WatchUi.DragEvent) as Boolean {
        if (!_rett) { return BehaviorDelegate.onDrag(e); }
        _view.scorrimento().trascina(e);
        return true;
    }

    public function onTap(e as WatchUi.ClickEvent) as Boolean {
        if (!_rett) { return BehaviorDelegate.onTap(e); }
        if (_view.scorrimento().eraTrascinamento()) { return true; }
        var i = _view.voceA(e.getCoordinates()[1]);
        if (i >= 0) { apriVoce(i); }
        return true;
    }

    public function onSwipe(e as WatchUi.SwipeEvent) as Boolean {
        if (!_rett) { return BehaviorDelegate.onSwipe(e); }
        var dir = e.getDirection();
        if (dir == WatchUi.SWIPE_RIGHT) { return false; }
        return true;
    }

    public function onPreviousPage() as Boolean {
        if (_rett) { return true; }
        _view.sposta(-1);
        return true;
    }

    public function onNextPage() as Boolean {
        if (_rett) { return true; }
        _view.sposta(1);
        return true;
    }

    //! Venu: il tocco arriva prima come onSelect (poi onTap se non gestito); START fisico = KEY_ENTER in onKey.
    public function onKey(e as WatchUi.KeyEvent) as Boolean {
        if (_rett && e.getKey() == WatchUi.KEY_ENTER) {
            premiStart();
            return true;
        }
        return false;
    }

    private function premiStart() as Void {
        apriVoce(_view.voceAlCentro());
    }

    public function onSelect() as Boolean {
        if (_rett) { return false; }
        apriVoce(_view.getSelezione());
        return true;
    }

    public static function apriVoce(sel as Number) as Void {
        var ds = System.getDeviceSettings();
        var rett = Grafica.rettangolare(ds.screenWidth, ds.screenHeight);
        if (sel == HomeMenuView.VOCE_SCHEDA) {
            apriLaMiaScheda();
        } else if (sel == HomeMenuView.VOCE_LIBERO) {
            // Come Galaxy Watch: parte subito (3-2-1, riscaldamento, poi serie al proprio ritmo)
            avviaScheda(Scheda.libero());
        } else if (sel == HomeMenuView.VOCE_PERSONALIZZATO) {
            if (rett) {
                WatchUi.pushView(MenuVenu.config(CONFIG_PERSONALIZZATO), new ConfigMenu2Delegate(CONFIG_PERSONALIZZATO), WatchUi.SLIDE_LEFT);
                return;
            }
            var cfgView = new ConfigView(CONFIG_PERSONALIZZATO);
            WatchUi.pushView(cfgView, new ConfigDelegate(cfgView), WatchUi.SLIDE_LEFT);
        } else if (sel == HomeMenuView.VOCE_TABATA) {
            if (rett) {
                WatchUi.pushView(MenuVenu.config(CONFIG_TABATA), new ConfigMenu2Delegate(CONFIG_TABATA), WatchUi.SLIDE_LEFT);
                return;
            }
            var tabView = new ConfigView(CONFIG_TABATA);
            WatchUi.pushView(tabView, new ConfigDelegate(tabView), WatchUi.SLIDE_LEFT);
        } else if (sel == HomeMenuView.VOCE_EMOM) {
            if (rett) {
                WatchUi.pushView(MenuVenu.config(CONFIG_EMOM), new ConfigMenu2Delegate(CONFIG_EMOM), WatchUi.SLIDE_LEFT);
                return;
            }
            var emomView = new ConfigView(CONFIG_EMOM);
            WatchUi.pushView(emomView, new ConfigDelegate(emomView), WatchUi.SLIDE_LEFT);
        } else if (sel == HomeMenuView.VOCE_AMRAP) {
            if (rett) {
                WatchUi.pushView(MenuVenu.config(CONFIG_AMRAP), new ConfigMenu2Delegate(CONFIG_AMRAP), WatchUi.SLIDE_LEFT);
                return;
            }
            var amrapView = new ConfigView(CONFIG_AMRAP);
            WatchUi.pushView(amrapView, new ConfigDelegate(amrapView), WatchUi.SLIDE_LEFT);
        } else if (sel == HomeMenuView.VOCE_BICI || sel == HomeMenuView.VOCE_CORSA || sel == HomeMenuView.VOCE_CAMMINATA) {
            // Solo nel menu tondo: il Venu non ha queste voci.
            var tipoCardio = (sel == HomeMenuView.VOCE_BICI) ? CONFIG_BICI
                : ((sel == HomeMenuView.VOCE_CORSA) ? CONFIG_CORSA : CONFIG_CAMMINATA);
            var cardioView = new ConfigView(tipoCardio);
            WatchUi.pushView(cardioView, new ConfigDelegate(cardioView), WatchUi.SLIDE_LEFT);
        } else if (sel == HomeMenuView.VOCE_OGGI) {
            WatchUi.pushView(new OggiView(), new OggiDelegate(), WatchUi.SLIDE_LEFT);
        } else if (sel == HomeMenuView.VOCE_COLLEGA) {
            var colView = new CollegaView();
            WatchUi.pushView(colView, new CollegaDelegate(colView), WatchUi.SLIDE_LEFT);
        } else {
            if (rett) {
                WatchUi.pushView(MenuVenu.impostazioni(), new ImpostazioniMenu2Delegate(), WatchUi.SLIDE_LEFT);
                return;
            }
            var impView = new ImpostazioniView();
            WatchUi.pushView(impView, new ImpostazioniDelegate(impView), WatchUi.SLIDE_LEFT);
        }

    }

    private static function apriLaMiaScheda() as Void {
        var idx = Archivio.leggiIndiceSedute();
        if (idx.size() > 0) {
            var menu = new WatchUi.Menu2({:title => "La mia scheda"});
            for (var i = 0; i < idx.size(); i++) {
                var meta = idx[i];
                var tit = Archivio.leggiStringa(meta, "titolo", "Seduta " + (i + 1).toString());
                var sub = Archivio.costruisciEtichettaSessione(meta, i);
                menu.addItem(new WatchUi.MenuItem(tit, sub, i, null));
            }
            WatchUi.pushView(menu, new SeduteMenuDelegate(), WatchUi.SLIDE_LEFT);
            return;
        }
        var scheda = Archivio.caricaSchedaProva();
        avviaScheda(scheda);
    }

    public static function avviaScheda(scheda as Scheda) as Void {
        var sessione = new SessioneAllenamento(scheda);
        getApp().setSessioneAttiva(sessione);
        sessione.avvia();
        WatchUi.pushView(
            new AllenamentoView(sessione),
            new AllenamentoDelegate(sessione),
            WatchUi.SLIDE_LEFT
        );
    }

    public function onBack() as Boolean {
        // Dal menu iniziale BACK chiude l'app (comportamento standard Garmin).
        return false;
    }
}

//! Elenco sedute scaricate dal Coach e da La mia scheda.
class SeduteMenuDelegate extends WatchUi.Menu2InputDelegate {
    public function initialize() {
        Menu2InputDelegate.initialize();
    }

    public function onSelect(item as WatchUi.MenuItem) as Void {
        var rawId = item.getId();
        var idx = (rawId instanceof Number) ? (rawId as Number) : 0;
        var scheda = Archivio.caricaSedutaSalvata(idx);
        if (scheda == null) {
            scheda = Archivio.caricaSchedaProva();
        }
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        HomeMenuDelegate.avviaScheda(scheda);
    }

    public function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}
