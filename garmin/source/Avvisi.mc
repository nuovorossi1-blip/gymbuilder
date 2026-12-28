import Toybox.Attention;
import Toybox.Lang;
import Toybox.Notifications;

//! Gestione sicura di vibrazioni e segnali acustici (con verifica has :playTone / :vibrate)
//! nel rispetto delle impostazioni utente Suono e Vibrazione (Archivio / Connect).
module Avvisi {
    var _suoniEmessi as Number = 0;
    var _vibrazioniEmesse as Number = 0;
    var _avvisiFuori as Number = 0;

    public function getSuoniEmessi() as Number {
        return _suoniEmessi;
    }

    public function getVibrazioniEmesse() as Number {
        return _vibrazioniEmesse;
    }

    public function getAvvisiFuori() as Number {
        return _avvisiFuori;
    }

    public function resetContatori() as Void {
        _suoniEmessi = 0;
        _vibrazioniEmesse = 0;
        _avvisiFuori = 0;
    }

    function vibra(profili as Array<Attention.VibeProfile>) as Void {
        if (!Archivio.leggiVibrazioneAttiva()) {
            return;
        }
        _vibrazioniEmesse += 1;
        if ((Toybox has :Attention) && (Attention has :vibrate)) {
            try {
                Attention.vibrate(profili);
            } catch (e) {
            }
        }
    }

    function suona(tono as Attention.Tone) as Void {
        if (!Archivio.leggiSuonoAttivo()) {
            return;
        }
        _suoniEmessi += 1;
        if ((Toybox has :Attention) && (Attention has :playTone)) {
            try {
                Attention.playTone(tono);
            } catch (e) {
            }
        }
    }

    //! Notifica di sistema per quando l'app non e' in primo piano (li' Attention e' negato).
    function avvisoFuori(titolo as String, testo as String) as Void {
        if (!Archivio.leggiVibrazioneAttiva()) {
            return;
        }
        _avvisiFuori += 1;
        if ((Toybox has :Notifications) && (Notifications has :showNotification)) {
            try {
                Notifications.showNotification(titolo, testo, {:dismissPrevious => true});
            } catch (e) {
            }
        }
    }

    //! Tick 3-2-1 (prima del via, fine recupero, fine lavoro).
    public function conto321() as Void {
        vibra([new Attention.VibeProfile(100, 600)]);
        suona(Attention.TONE_KEY);
    }

    //! Via dopo il 3-2-1.
    public function via() as Void {
        vibra([new Attention.VibeProfile(100, 250)]);
        suona(Attention.TONE_START);
    }

    //! Conferma serie completata o recupero saltato.
    public function serieFatta() as Void {
        vibra([new Attention.VibeProfile(70, 160)]);
        suona(Attention.TONE_LAP);
    }

    //! Conto di fine recupero: tre colpi lunghi uguali a 3, 2 e 1, poi un impulso secco allo START (scelta utente 25/12/2026). [forza, ms].
    public function contoRecuperoProfilo(sec as Number) as [Number, Number] {
        return [100, 600];
    }

    public function contoRecupero(sec as Number, conSuono as Boolean) as Void {
        var p = contoRecuperoProfilo(sec);
        vibra([new Attention.VibeProfile(p[0], p[1])]);
        if (conSuono) {
            suona(Attention.TONE_KEY);
        }
    }

    //! [forza, ms] della fine recupero: un solo impulso secco alla massima forza.
    public function fineRecuperoProfilo() as Array<[Number, Number]> {
        return [[100, 250]];
    }

    public function fineRecuperoForte() as Void {
        vibraFine();
        suona(Attention.TONE_ALARM);
    }

    //! Obiettivo cardio raggiunto: una sola vibrazione di fine recupero, nessun suono.
    public function obiettivoRaggiunto() as Void {
        vibraFine();
    }

    function vibraFine() as Void {
        var passi = fineRecuperoProfilo();
        var profili = [] as Array<Attention.VibeProfile>;
        for (var i = 0; i < passi.size(); i++) {
            profili.add(new Attention.VibeProfile(passi[i][0], passi[i][1]));
        }
        vibra(profili);
    }

    //! Ripetizione del suono di fine recupero, con l'app in primo piano.
    public function ripetiSuonoFine() as Void {
        suona(Attention.TONE_ALARM);
    }

    //! Fine intervallo di lavoro (Tabata / a tempo): stessa vibrazione della fine recupero (scelta utente 23/12/2026).
    public function fineLavoro(conSuono as Boolean) as Void {
        vibraFine();
        if (conSuono) {
            suona(Attention.TONE_ALERT_HI);
        }
    }

    //! "Serie finita?": due colpi e un tono.
    public function avvisoSerie() as Void {
        vibra([
            new Attention.VibeProfile(100, 250),
            new Attention.VibeProfile(0, 150),
            new Attention.VibeProfile(100, 250)
        ]);
        suona(Attention.TONE_ALERT_LO);
    }

    //! Serie contata da sola: un colpo, nessun suono.
    public function recuperoAutomatico() as Void {
        vibra([new Attention.VibeProfile(100, 250)]);
    }

    //! Fine allenamento.
    public function fineAllenamento() as Void {
        vibra([
            new Attention.VibeProfile(100, 220),
            new Attention.VibeProfile(0, 90),
            new Attention.VibeProfile(100, 220),
            new Attention.VibeProfile(0, 90),
            new Attention.VibeProfile(100, 450)
        ]);
        suona(Attention.TONE_SUCCESS);
    }
}
