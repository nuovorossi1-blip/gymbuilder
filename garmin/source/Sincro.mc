import Toybox.Communications;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;

//! Sincronizzazione HTTPS con GymBuilder (via Garmin Connect sul telefono).
//! Senza rete o non collegato: nessun blocco, l'app resta 100% offline.
module Sincro {
    //! Unica costante dell'indirizzo del server (oggi Tailscale Funnel, domani Vercel).
    public const SERVER_URL = "https://pc-claude.tailcad625.ts.net:10000";

    var _istanza as SincroClient?;

    public function client() as SincroClient {
        if (_istanza == null) {
            _istanza = new SincroClient();
        }
        return _istanza as SincroClient;
    }

    public function reteDisponibile() as Boolean {
        var ds = System.getDeviceSettings();
        return (ds != null && ds.phoneConnected);
    }

    public function sincronizzaTutto() as Void {
        client().sincronizzaTutto();
    }

    public function sincronizzaSeServe() as Void {
        client().sincronizzaSeServe();
    }

    public function isInCorso() as Boolean {
        return client().isInCorso();
    }

    public function statoBreve() as String {
        return client().statoBreve();
    }
}

class SincroClient {
    private static const INTERVALLO_AUTO_SYNC_SEC = 60;

    private var _inCorso as Boolean;
    private var _stato as String;
    private var _idInInvio as String?;
    private var _ultimoSyncOkSec as Number;

    public function initialize() {
        _inCorso = false;
        _stato = "";
        _idInInvio = null;
        _ultimoSyncOkSec = 0;
    }

    public function isInCorso() as Boolean {
        return _inCorso;
    }

    public function statoBreve() as String {
        return _stato;
    }

    //! Sincronizza in background se c'e' coda, mancano sedute o sono passati >= 60 s dall'ultimo sync.
    public function sincronizzaSeServe() as Void {
        if (!Archivio.isCollegato() || !Sincro.reteDisponibile()) {
            return;
        }
        var oraSec = Time.now().value();
        var scaduto = (_ultimoSyncOkSec == 0) || ((oraSec - _ultimoSyncOkSec) >= INTERVALLO_AUTO_SYNC_SEC);
        if (Archivio.contaCodaRisultati() > 0 || !Archivio.haSeduteScaricate() || scaduto) {
            sincronizzaTutto();
        }
    }

    //! Avvia la sincronizzazione in background: prima svuota la coda risultati (solo dopo 200 ok),
    //! poi scarica le sedute aggiornate dal Coach e da La mia scheda.
    public function sincronizzaTutto() as Void {
        if (_inCorso) {
            return;
        }
        if (!Archivio.isCollegato()) {
            _stato = "";
            return;
        }
        if (!Sincro.reteDisponibile()) {
            _stato = "Offline";
            return;
        }
        _inCorso = true;
        _stato = "Sincro...";
        WatchUi.requestUpdate();
        inviaProssimoRisultato();
    }

    private function inviaProssimoRisultato() as Void {
        var tok = Archivio.leggiToken();
        if (tok == null || !Sincro.reteDisponibile()) {
            terminaStato((tok == null) ? "Scollegato" : "Offline");
            return;
        }
        var prox = Archivio.prossimoRisultatoInCoda();
        if (prox == null) {
            scaricaSedute(tok);
            return;
        }
        var id = Archivio.leggiStringa(prox, "id", "");
        if (id.length() == 0) {
            terminaStato("Offline");
            return;
        }
        _idInInvio = id;
        var url = Sincro.SERVER_URL + "/api/garmin?azione=risultato";
        var opts = {
            :method => Communications.HTTP_REQUEST_METHOD_POST,
            :headers => {
                "Content-Type" => Communications.REQUEST_CONTENT_TYPE_JSON,
                "Authorization" => "Bearer " + tok
            },
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        };
        Communications.makeWebRequest(url, prox as Dictionary<Object, Object>, opts, method(:onRispostaRisultato));
    }

    public function onRispostaRisultato(responseCode as Number, data as Dictionary or String or Null) as Void {
        var id = _idInInvio;
        _idInInvio = null;
        if (responseCode == 200 && (data instanceof Dictionary)) {
            var d = data as Dictionary;
            if (Archivio.leggiBool(d, "ok", false) && id != null) {
                Archivio.rimuoviRisultatoPerId(id);
                WatchUi.requestUpdate();
                inviaProssimoRisultato();
                return;
            }
        }
        if (responseCode == 401) {
            // Gettone revocato: si mantiene intatta la coda risultati finche' l'utente non ricollega.
            Archivio.cancellaToken();
            terminaStato("Scollegato");
            return;
        }
        // Errore rete/server: il risultato resta in coda per il prossimo tentativo.
        terminaStato("Offline");
    }

    private function scaricaSedute(tok as String) as Void {
        var url = Sincro.SERVER_URL + "/api/garmin";
        var params = { "azione" => "sedute" };
        var opts = {
            :method => Communications.HTTP_REQUEST_METHOD_GET,
            :headers => {
                "Authorization" => "Bearer " + tok
            },
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        };
        Communications.makeWebRequest(url, params, opts, method(:onRispostaSedute));
    }

    public function onRispostaSedute(responseCode as Number, data as Dictionary or String or Null) as Void {
        if (responseCode == 401) {
            Archivio.cancellaToken();
            terminaStato("Scollegato");
            return;
        }
        // Allenamento in corso: non si salva nulla, si riscarica al prossimo sync.
        if (getApp().haSessioneAttiva()) {
            terminaStato("Rinviato");
            return;
        }
        if (responseCode == 200 && (data instanceof Dictionary)) {
            var d = data as Dictionary;
            var lista = Archivio.parsaRispostaSedute(d);
            if (lista.size() > 0) {
                Archivio.salvaSeduteScaricate(lista);
            }
            var pag = d["pagine"];
            if (pag instanceof Array) {
                Archivio.salvaPagine(pag as Object?);
            }
            var prof = d["profilo"];
            if (prof instanceof Dictionary) {
                Archivio.salvaProfiloSync(prof as Object?);
            }
            // Kcal di oggi: un server vecchio non le manda e non cambia nulla.
            var oraSec = d["oraSec"];
            if (oraSec instanceof Number) {
                KcalOggi.ricevutoDalServer(d["kcalOggi"] as Object?, oraSec as Number);
            }
            _ultimoSyncOkSec = Time.now().value();
            terminaStato("Aggiornato");
            return;
        }
        terminaStato("Offline");
    }

    private function terminaStato(stato as String) as Void {
        _inCorso = false;
        _stato = stato;
        WatchUi.requestUpdate();
    }

    // ---------- Abbinamento (chiamato da CollegaView) ----------

    public function avviaAbbinamento(
        cb as Method(responseCode as Number, data as Dictionary or String or Null) as Void
    ) as Void {
        var url = Sincro.SERVER_URL + "/api/garmin?azione=inizia";
        var body = { "nome" => "Garmin FR255" };
        var opts = {
            :method => Communications.HTTP_REQUEST_METHOD_POST,
            :headers => {
                "Content-Type" => Communications.REQUEST_CONTENT_TYPE_JSON
            },
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        };
        Communications.makeWebRequest(url, body, opts, cb);
    }

    public function richiediGettone(
        codice as String,
        segreto as String,
        cb as Method(responseCode as Number, data as Dictionary or String or Null) as Void
    ) as Void {
        var url = Sincro.SERVER_URL + "/api/garmin?azione=gettone";
        var body = {
            "codice" => codice,
            "segreto" => segreto,
            "nome" => "Garmin FR255"
        };
        var opts = {
            :method => Communications.HTTP_REQUEST_METHOD_POST,
            :headers => {
                "Content-Type" => Communications.REQUEST_CONTENT_TYPE_JSON
            },
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        };
        Communications.makeWebRequest(url, body, opts, cb);
    }
}
