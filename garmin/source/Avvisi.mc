import Toybox.Attention;
import Toybox.Lang;

//! Gestione sicura di vibrazioni e segnali acustici (con verifica has :playTone / :vibrate)
//! nel rispetto delle impostazioni utente Suono e Vibrazione (Archivio / Connect).
module Avvisi {
    var _suoniEmessi as Number = 0;
    var _vibrazioniEmesse as Number = 0;

    public function getSuoniEmessi() as Number {
        return _suoniEmessi;
    }

    public function getVibrazioniEmesse() as Number {
        return _vibrazioniEmesse;
    }

    public function resetContatori() as Void {
        _suoniEmessi = 0;
        _vibrazioniEmesse = 0;
    }

    function vibra(profili as Array<Attention.VibeProfile>) as Void {
        if (!Archivio.leggiVibrazioneAttiva()) {
            return;
        }
        _vibrazioniEmesse += 1;
        if ((Toybox has :Attention) && (Attention has :vibrate)) {
            Attention.vibrate(profili);
        }
    }

    function suona(tono as Attention.Tone) as Void {
        if (!Archivio.leggiSuonoAttivo()) {
            return;
        }
        _suoniEmessi += 1;
        if ((Toybox has :Attention) && (Attention has :playTone)) {
            Attention.playTone(tono);
        }
    }

    //! Tick 3-2-1 (prima del via, fine recupero, fine lavoro).
    public function conto321() as Void {
        vibra([new Attention.VibeProfile(50, 110)]);
        suona(Attention.TONE_KEY);
    }

    //! Via dopo il 3-2-1.
    public function via() as Void {
        vibra([new Attention.VibeProfile(100, 320)]);
        suona(Attention.TONE_START);
    }

    //! Conferma serie completata o recupero saltato.
    public function serieFatta() as Void {
        vibra([new Attention.VibeProfile(70, 160)]);
        suona(Attention.TONE_LAP);
    }

    //! Fine recupero: doppia vibrazione decisa + tono intervallo.
    public function fineRecupero() as Void {
        vibra([
            new Attention.VibeProfile(100, 280),
            new Attention.VibeProfile(0, 110),
            new Attention.VibeProfile(100, 280)
        ]);
        suona(Attention.TONE_INTERVAL_ALERT);
    }

    //! Fine intervallo di lavoro (Tabata / a tempo).
    public function fineLavoro() as Void {
        vibra([
            new Attention.VibeProfile(100, 240),
            new Attention.VibeProfile(0, 90),
            new Attention.VibeProfile(80, 240)
        ]);
        suona(Attention.TONE_ALERT_HI);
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
