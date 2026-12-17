import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

//! Menu iniziale GymBuilder: La mia scheda, Libero, Personalizzato, Tabata, Collega, Impostazioni.
//! Finestra scorrevole a 3 righe (voce attiva sempre al centro dello schermo tondo).
class HomeMenuView extends WatchUi.View {
    public static const VOCE_SCHEDA = 0;
    public static const VOCE_LIBERO = 1;
    public static const VOCE_PERSONALIZZATO = 2;
    public static const VOCE_TABATA = 3;
    public static const VOCE_COLLEGA = 4;
    public static const VOCE_IMPOSTAZIONI = 5;
    private static const NUM_VOCI = 6;
    private static const SUB_LIBERO = "Serie al tuo ritmo";

    public static function titoloVoce(i as Number) as String {
        var titoli = ["La mia scheda", "Libero", "Personalizzato", "Tabata", "Collega", "Impostazioni"] as Array<String>;
        return (i >= 0 && i < titoli.size()) ? titoli[i] : "";
    }

    private var _sel as Number;
    private var _subScheda as String;
    private var _subPers as String;
    private var _subTabata as String;
    private var _subCollega as String;
    private var _subImpostazioni as String;
    private var _codaCount as Number;

    public function initialize() {
        View.initialize();
        _sel = 0;
        _subScheda = "Forza Prova · 3 es";
        _subPers = "4 es · 3x10";
        _subTabata = "20s/10s · 8 giri";
        _subCollega = "Abbina telefono";
        _subImpostazioni = "Suono si' · Vibr si'";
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

        _codaCount = Archivio.contaCodaRisultati();
    }

    public function getSelezione() as Number {
        return _sel;
    }

    public function sposta(delta as Number) as Void {
        _sel = (_sel + delta + NUM_VOCI) % NUM_VOCI;
        WatchUi.requestUpdate();
    }

    public function onUpdate(dc as Dc) as Void {
        if (Grafica.oscuraInRiposo(dc)) { return; }
        aggiornaSottotitoli();
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        // Intestazione
        dc.setColor(ZoneCardio.COLORE_ORO, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 12) / 100, Graphics.FONT_XTINY, "GYMBUILDER", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawLine((w * 26) / 100, (h * 19) / 100, (w * 74) / 100, (h * 19) / 100);

        var sub = [_subScheda, SUB_LIBERO, _subPers, _subTabata, _subCollega, _subImpostazioni] as Array<String>;
        var slots = [
            (_sel + NUM_VOCI - 1) % NUM_VOCI,
            _sel,
            (_sel + 1) % NUM_VOCI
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

            var fontTit = attivo ? Graphics.FONT_SMALL : Graphics.FONT_TINY;
            var testoTitolo = Grafica.troncaTesto(dc, HomeMenuView.titoloVoce(i), fontTit, maxW - 14);
            var testoSub = Grafica.troncaTesto(dc, sub[i], Graphics.FONT_XTINY, maxW - 14);

            dc.setColor(attivo ? Graphics.COLOR_WHITE : Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, y - (rowH * 21) / 100, fontTit, testoTitolo, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

            var colSub = attivo ? ZoneCardio.COLORE_ORO : Graphics.COLOR_DK_GRAY;
            if (i == VOCE_COLLEGA && Archivio.isCollegato() && attivo) {
                colSub = ZoneCardio.COLORE_Z3;
            }
            dc.setColor(colSub, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, y + (rowH * 24) / 100, Graphics.FONT_XTINY, testoSub, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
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
        dc.drawText(cx, (h * 90) / 100, Graphics.FONT_XTINY, footer, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

//! Gestione tasti del menu iniziale: SU/GIU naviga, START sceglie, BACK esce dall'app.
class HomeMenuDelegate extends WatchUi.BehaviorDelegate {
    private var _view as HomeMenuView;

    public function initialize(view as HomeMenuView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    public function onPreviousPage() as Boolean {
        _view.sposta(-1);
        return true;
    }

    public function onNextPage() as Boolean {
        _view.sposta(1);
        return true;
    }

    public function onSelect() as Boolean {
        var sel = _view.getSelezione();
        if (sel == HomeMenuView.VOCE_SCHEDA) {
            apriLaMiaScheda();
        } else if (sel == HomeMenuView.VOCE_LIBERO) {
            // Come Galaxy Watch: parte subito (3-2-1, riscaldamento, poi serie al proprio ritmo)
            avviaScheda(Scheda.libero());
        } else if (sel == HomeMenuView.VOCE_PERSONALIZZATO) {
            var cfgView = new ConfigView(CONFIG_PERSONALIZZATO);
            WatchUi.pushView(cfgView, new ConfigDelegate(cfgView), WatchUi.SLIDE_LEFT);
        } else if (sel == HomeMenuView.VOCE_TABATA) {
            var tabView = new ConfigView(CONFIG_TABATA);
            WatchUi.pushView(tabView, new ConfigDelegate(tabView), WatchUi.SLIDE_LEFT);
        } else if (sel == HomeMenuView.VOCE_COLLEGA) {
            var colView = new CollegaView();
            WatchUi.pushView(colView, new CollegaDelegate(colView), WatchUi.SLIDE_LEFT);
        } else {
            var impView = new ImpostazioniView();
            WatchUi.pushView(impView, new ImpostazioniDelegate(impView), WatchUi.SLIDE_LEFT);
        }
        return true;
    }

    private function apriLaMiaScheda() as Void {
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
