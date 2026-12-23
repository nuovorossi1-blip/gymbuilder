import Toybox.Lang;

//! Registro puro di ripetizioni e peso per ogni serie (allineato a Wear OS Registro.kt).
//! I pesi sono sempre in decimi di kg (Number intero: 62,5 kg = 625) per evitare imprecisioni Float.
class RegistroSerie {
    public static const PASSO_PESO_DECIMI = 25;
    public static const MAX_RIPETIZIONI = 200;
    public static const MAX_PESO_DECIMI = 5000;

    // Per ogni esercizio: array lungo quanto le serie; ogni cella e' null o [rip Number?, pesoDecimi Number?].
    private var _celle as Array<Array<Array<Number?>?> >;
    private var _correnteRip as Number?;
    private var _correntePesoDecimi as Number?;
    private var _ultimoIndice as Number;
    private var _ultimaSerie as Number;
    private var _ultimoEsercizio as Esercizio?;
    // false dopo il cambio di esercizio: le correzioni restano sulla serie fatta e non passano al nuovo.
    private var _stessoEsercizio as Boolean = false;

    public function initialize(esercizi as Array<Esercizio>) {
        var tot = esercizi.size();
        _celle = new Array<Array<Array<Number?>?> >[tot];
        for (var i = 0; i < tot; i++) {
            var n = (esercizi[i].serie > 0) ? esercizi[i].serie : 1;
            var riga = new Array<Array<Number?>?>[n];
            for (var k = 0; k < n; k++) {
                riga[k] = null;
            }
            _celle[i] = riga;
        }
        _correnteRip = null;
        _correntePesoDecimi = null;
        _ultimoIndice = -1;
        _ultimaSerie = -1;
        _ultimoEsercizio = null;
    }

    //! Memorizza la serie appena fatta (indice 0-based, serie 1-based) come ultima, con i valori correnti.
    //! Se la stessa serie viene rifatta, sovrascrive. Nessun effetto se fuori intervallo o esercizio null.
    public function segna(indice as Number, serie as Number, esercizio as Esercizio?) as Void {
        if (esercizio == null || indice < 0 || indice >= _celle.size()) {
            return;
        }
        var riga = _celle[indice];
        if (serie < 1 || serie > riga.size()) {
            return;
        }
        riga[serie - 1] = [_correnteRip, _correntePesoDecimi] as Array<Number?>;
        _ultimoIndice = indice;
        _ultimaSerie = serie;
        _ultimoEsercizio = esercizio;
        _stessoEsercizio = true;
    }

    //! Azzera i valori correnti al cambio di esercizio.
    public function cambiaEsercizio() as Void {
        _stessoEsercizio = false;
        _correnteRip = null;
        _correntePesoDecimi = null;
    }

    //! Valori correnti [rip?, pesoDecimi?] della serie in corso.
    public function corrente() as Array<Number?> {
        return [_correnteRip, _correntePesoDecimi] as Array<Number?>;
    }

    //! Imposta/modifica solo le ripetizioni correnti (usate poi da segna), senza toccare ultima().
    public function inserisciRip(delta as Number, esercizio as Esercizio?) as Void {
        if (esercizio == null) {
            return;
        }
        var partenza = ripetizioniDa(esercizio.ripetizioni);
        _correnteRip = cambiaRipetizioni(_correnteRip, delta, partenza);
    }

    //! Imposta/modifica solo il peso corrente in decimi (usato poi da segna), senza toccare ultima().
    public function inserisciPeso(verso as Number, esercizio as Esercizio?) as Void {
        if (esercizio == null) {
            return;
        }
        var partenza = pesoDecimiDa(esercizio.carico);
        _correntePesoDecimi = cambiaPesoDecimi(_correntePesoDecimi, verso, partenza);
    }

    //! Corregge le ripetizioni dell'ultima serie fatta e aggiorna il valore corrente.
    public function correggiRip(delta as Number) as Void {
        var cella = cellaUltima();
        if (cella == null) {
            return;
        }
        var partenza = (_ultimoEsercizio != null) ? ripetizioniDa((_ultimoEsercizio as Esercizio).ripetizioni) : 0;
        var nuovo = cambiaRipetizioni(cella[0], delta, partenza);
        salvaUltima(nuovo, cella[1]);
        if (_stessoEsercizio) { _correnteRip = nuovo; }
    }

    //! Corregge il peso (verso > 0 sale, verso <= 0 scende) dell'ultima serie fatta e aggiorna il corrente.
    public function correggiPeso(verso as Number) as Void {
        var cella = cellaUltima();
        if (cella == null) {
            return;
        }
        var partenza = (_ultimoEsercizio != null) ? pesoDecimiDa((_ultimoEsercizio as Esercizio).carico) : 0;
        var nuovo = cambiaPesoDecimi(cella[1], verso, partenza);
        salvaUltima(cella[0], nuovo);
        if (_stessoEsercizio) { _correntePesoDecimi = nuovo; }
    }

    private function salvaUltima(rip as Number?, pesoDecimi as Number?) as Void {
        var riga = _celle[_ultimoIndice];
        riga[_ultimaSerie - 1] = [rip, pesoDecimi] as Array<Number?>;
    }

    //! Restituisce [indice, serie, rip?, pesoDecimi?] dell'ultima serie fatta, o null se nessuna.
    public function ultima() as Array<Number?>? {
        var cella = cellaUltima();
        if (cella == null) {
            return null;
        }
        return [_ultimoIndice, _ultimaSerie, cella[0], cella[1]] as Array<Number?>;
    }

    //! Array delle ripetizioni per l'esercizio [indice] lungo al massimo [fatte] (e quanto le serie),
    //! con null dove manca, oppure null se non c'e' nessun valore inserito.
    public function reps(indice as Number, fatte as Number) as Array<Number?>? {
        return estraiColonna(indice, fatte, 0);
    }

    //! Array dei pesi in decimi per l'esercizio [indice] lungo al massimo [fatte] (e quanto le serie),
    //! con null dove manca, oppure null se non c'e' nessun valore inserito.
    public function pesi(indice as Number, fatte as Number) as Array<Number?>? {
        return estraiColonna(indice, fatte, 1);
    }

    private function cellaUltima() as Array<Number?>? {
        if (_ultimoIndice < 0 || _ultimoIndice >= _celle.size()) {
            return null;
        }
        var riga = _celle[_ultimoIndice];
        if (_ultimaSerie < 1 || _ultimaSerie > riga.size()) {
            return null;
        }
        return riga[_ultimaSerie - 1];
    }

    private function estraiColonna(indice as Number, fatte as Number, col as Number) as Array<Number?>? {
        if (indice < 0 || indice >= _celle.size() || fatte <= 0) {
            return null;
        }
        var riga = _celle[indice];
        var limite = (fatte < riga.size()) ? fatte : riga.size();
        if (limite <= 0) {
            return null;
        }
        var out = new Array<Number?>[0];
        var haValore = false;
        for (var k = 0; k < riga.size() && out.size() < limite; k++) {
            var cella = riga[k];
            if (cella != null) {
                var v = cella[col];
                if (v != null) {
                    haValore = true;
                }
                out.add(v);
            }
        }
        return haValore ? out : null;
    }

    // ---------- Logica pura di partenza, limiti e passo (come Wear OS Registro.kt) ----------

    //! Ripetizioni di partenza dalla scheda: "8-10" -> 8, "12" -> 12, "40 s" o vuoto -> 0.
    public static function ripetizioniDa(testo as String) as Number {
        if (contieneTempo(testo)) {
            return 0;
        }
        var chars = testo.toCharArray();
        var len = chars.size();
        var i = 0;
        while (i < len && !isCifra(chars[i])) {
            i += 1;
        }
        if (i >= len) {
            return 0;
        }
        var val = 0;
        while (i < len && isCifra(chars[i])) {
            val = val * 10 + (chars[i].toNumber() - 48);
            if (val > MAX_RIPETIZIONI) {
                return MAX_RIPETIZIONI;
            }
            i += 1;
        }
        return clampNum(val, 0, MAX_RIPETIZIONI);
    }

    //! Peso di partenza in decimi dalla scheda: "60 kg" -> 600, "22,5kg" -> 225, "corpo libero" -> 0.
    public static function pesoDecimiDa(testo as String) as Number {
        var chars = testo.toCharArray();
        var len = chars.size();
        var i = 0;
        while (i < len && !isCifra(chars[i])) {
            i += 1;
        }
        if (i >= len) {
            return 0;
        }
        var intero = 0;
        while (i < len && isCifra(chars[i])) {
            intero = intero * 10 + (chars[i].toNumber() - 48);
            if (intero * 10 >= MAX_PESO_DECIMI) {
                return MAX_PESO_DECIMI;
            }
            i += 1;
        }
        var dec = 0;
        if (i + 1 < len && (chars[i] == '.' || chars[i] == ',') && isCifra(chars[i + 1])) {
            dec = chars[i + 1].toNumber() - 48;
        }
        return clampNum(intero * 10 + dec, 0, MAX_PESO_DECIMI);
    }

    //! Primo tocco su vuoto: usa [partenza] se > 0, altrimenti delta positivo o 0.
    public static function cambiaRipetizioni(r as Number?, delta as Number, partenza as Number) as Number {
        if (r == null) {
            var v = (partenza > 0) ? partenza : ((delta > 0) ? delta : 0);
            return clampNum(v, 0, MAX_RIPETIZIONI);
        }
        return clampNum((r as Number) + delta, 0, MAX_RIPETIZIONI);
    }

    //! Primo tocco su vuoto: usa [partenzaDecimi] se > 0, altrimenti 25 se verso > 0 o 0.
    public static function cambiaPesoDecimi(p as Number?, verso as Number, partenzaDecimi as Number) as Number {
        if (p == null) {
            if (partenzaDecimi > 0) {
                return clampNum(partenzaDecimi, 0, MAX_PESO_DECIMI);
            }
            return (verso > 0) ? PASSO_PESO_DECIMI : 0;
        }
        return passoPesoDecimi(p as Number, verso);
    }

    //! Passo di 25 decimi (2,5 kg); se non multiplo (es. 610) va al multiplo piu' vicino nel verso scelto.
    public static function passoPesoDecimi(p as Number, verso as Number) as Number {
        if (verso > 0) {
            var su = (p < 0) ? 0 : ((p / PASSO_PESO_DECIMI) + 1) * PASSO_PESO_DECIMI;
            return clampNum(su, 0, MAX_PESO_DECIMI);
        }
        if (p <= 0) {
            return 0;
        }
        var giu = ((p - 1) / PASSO_PESO_DECIMI) * PASSO_PESO_DECIMI;
        return clampNum(giu, 0, MAX_PESO_DECIMI);
    }

    private static function contieneTempo(testo as String) as Boolean {
        var chars = testo.toCharArray();
        var len = chars.size();
        for (var i = 0; i < len; i++) {
            if (!isCifra(chars[i])) {
                continue;
            }
            while (i < len && isCifra(chars[i])) {
                i += 1;
            }
            while (i < len && chars[i] == ' ') {
                i += 1;
            }
            if (i >= len) {
                break;
            }
            var c0 = toLowerAscii(chars[i]);
            if (c0 == '"') {
                return true;
            }
            if (c0 == 's') {
                // "s" o "sec"
                if (i + 1 >= len || !isLettera(chars[i + 1])) {
                    return true;
                }
                if (i + 2 < len && toLowerAscii(chars[i + 1]) == 'e' && toLowerAscii(chars[i + 2]) == 'c') {
                    if (i + 3 >= len || !isLettera(chars[i + 3])) {
                        return true;
                    }
                }
            } else if (c0 == 'm' && i + 2 < len && toLowerAscii(chars[i + 1]) == 'i' && toLowerAscii(chars[i + 2]) == 'n') {
                if (i + 3 >= len || !isLettera(chars[i + 3])) {
                    return true;
                }
            }
        }
        return false;
    }

    private static function isCifra(c as Char) as Boolean {
        var code = c.toNumber();
        return code >= 48 && code <= 57;
    }

    private static function isLettera(c as Char) as Boolean {
        var code = c.toNumber();
        return (code >= 65 && code <= 90) || (code >= 97 && code <= 122);
    }

    private static function toLowerAscii(c as Char) as Char {
        var code = c.toNumber();
        if (code >= 65 && code <= 90) {
            return (code + 32).toChar();
        }
        return c;
    }

    private static function clampNum(v as Number, lo as Number, hi as Number) as Number {
        if (v < lo) {
            return lo;
        }
        if (v > hi) {
            return hi;
        }
        return v;
    }
}
