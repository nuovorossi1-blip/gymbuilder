import Toybox.Lang;

//! Esito di un passo del promemoria serie.
enum EsitoPromemoria {
    PROMEMORIA_NIENTE,
    PROMEMORIA_AVVISA,
    PROMEMORIA_CONTA
}

//! Logica pura "Serie finita?": avvisa dopo 90 s di serie a ripetizioni e, se non si preme nulla,
//! dopo altri 30 s chiede di contare la serie (mai sull'ultima di tutto l'allenamento o senza recupero).
class PromemoriaSerie {
    public static const AVVISO_MS = 90000l;
    public static const ATTESA_MS = 30000l;
    public static const GRAZIA_MS = 5000l; // tocchi ignorati dopo il conto automatico

    private var _accumulatoMs as Long = 0l;
    private var _avvisatoA as Long = -1l; // accumulato al momento dell'avviso, -1 = non avvisato
    private var _contato as Boolean = false;
    private var _indice as Number = -1; // chiave (indice, serie)
    private var _serie as Number = -1;
    private var _contoMs as Long = -1l; // ora dell'ultimo conto automatico, -1 = nessuno (azzera() non lo tocca)

    public function initialize() {
    }

    public function azzera() as Void {
        _accumulatoMs = 0l;
        _avvisatoA = -1l;
        _contato = false;
        _indice = -1;
        _serie = -1;
    }

    public function segnaConto(oraMs as Long) as Void {
        _contoMs = oraMs;
    }

    //! true per GRAZIA_MS dopo il conto automatico: un tocco in ritardo salterebbe il recupero o il riposo.
    public function ignoraTocco(oraMs as Long) as Boolean {
        return _contoMs >= 0l && oraMs - _contoMs >= 0l && oraMs - _contoMs < GRAZIA_MS;
    }

    public function annullaGrazia() as Void {
        _contoMs = -1l;
    }

    public function passo(
        attivo as Boolean,
        inSerie as Boolean,
        indice as Number,
        serie as Number,
        soloAvviso as Boolean,
        dtMs as Long
    ) as EsitoPromemoria {
        if (!inSerie) {
            azzera();
            return PROMEMORIA_NIENTE;
        }
        if (indice != _indice || serie != _serie) {
            azzera();
            _indice = indice;
            _serie = serie;
            return PROMEMORIA_NIENTE;
        }
        // Pausa o cartello: tutto congelato.
        if (!attivo) {
            return PROMEMORIA_NIENTE;
        }
        if (dtMs > 0l) {
            _accumulatoMs += dtMs;
        }
        if (_avvisatoA < 0l) {
            if (_accumulatoMs >= AVVISO_MS) {
                _avvisatoA = _accumulatoMs;
                return PROMEMORIA_AVVISA;
            }
        } else if (!soloAvviso && !_contato && _accumulatoMs - _avvisatoA >= ATTESA_MS) {
            _contato = true;
            return PROMEMORIA_CONTA;
        }
        return PROMEMORIA_NIENTE;
    }
}
