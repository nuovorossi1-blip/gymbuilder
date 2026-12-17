import Toybox.Lang;
import Toybox.Math;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.UserProfile;

//! Zone cardiache (% FCmax) e colori adattati alla palette 64 colori MIP del FR255,
//! allineati a src/lib/orologio.ts (NOMI_ZONE / COLORI_ZONE).
module ZoneCardio {
    public const FC_MAX_DEFAULT = 190;
    public const FC_RIPOSO_DEFAULT = 60;
    public const VO2_MIN = 20.0f;
    public const VO2_MAX = 80.0f;
    public const PA_DEFAULT = 3.0f;

    // Colori MIP 64 colori (canali 00/55/AA/FF) ad alto contrasto su fondo nero:
    // Z1 Grigio chiaro, Z2 Blu, Z3 Verde, Z4 Arancio, Z5 Rosso
    public const COLORE_Z1 = 0xAAAAAA;
    public const COLORE_Z2 = 0x00AAFF;
    public const COLORE_Z3 = 0x00FF00;
    public const COLORE_Z4 = 0xFF5500;
    public const COLORE_Z5 = 0xFF0000;

    // Accenti grafici GymBuilder (oro/arancio)
    public const COLORE_ORO = 0xFFAA00;
    public const COLORE_ARANCIO = 0xFF5500;

    public function nomeZona(zona as Number) as String {
        if (zona == 1) { return "Riposo"; }
        if (zona == 2) { return "Brucia grassi"; }
        if (zona == 3) { return "Aerobico"; }
        if (zona == 4) { return "Anaerobico"; }
        if (zona == 5) { return "Massimo"; }
        return "--";
    }

    public function coloreZona(zona as Number) as Number {
        if (zona == 1) { return COLORE_Z1; }
        if (zona == 2) { return COLORE_Z2; }
        if (zona == 3) { return COLORE_Z3; }
        if (zona == 4) { return COLORE_Z4; }
        if (zona == 5) { return COLORE_Z5; }
        return 0xAAAAAA;
    }

    //! Battito massimo da eta': 220 - eta' (come src/lib/orologio.ts e Wear OS Fisiologia.kt), altrimenti 190.
    public function fcMaxDaEta(eta as Number?) as Number {
        if (eta != null && eta > 10 && eta < 110) {
            return 220 - eta;
        }
        return FC_MAX_DEFAULT;
    }

    //! Battito massimo: inserito nel profilo se presente, altrimenti 220 - eta', altrimenti 190.
    public function fcMaxProfilo(fcMaxInserita as Number?, eta as Number?) as Number {
        if (fcMaxInserita != null && fcMaxInserita > 0) {
            return fcMaxInserita;
        }
        return fcMaxDaEta(eta);
    }

    //! Soglia arrotondata (half-up) a pct% del battito massimo: round(pct/100 * maxEff).
    function sogliaPercentuale(maxEff as Number, pct as Number) as Number {
        return (maxEff * pct + 50) / 100;
    }

    //! Calcola zona 1..5 in % del battito massimo (identico a src/lib/orologio.ts); 0 se battito assente.
    //! Il parametro fcRiposo e' mantenuto per compatibilita' di firma ma ignorato.
    public function calcolaZona(bpm as Number?, fcMax as Number, fcRiposo as Number) as Number {
        if (bpm == null || bpm <= 0 || fcMax <= 0) {
            return 0;
        }
        var maxEff = (fcMax < 100) ? 100 : fcMax;
        var s60 = sogliaPercentuale(maxEff, 60);
        var s70 = sogliaPercentuale(maxEff, 70);
        var s80 = sogliaPercentuale(maxEff, 80);
        var s90 = sogliaPercentuale(maxEff, 90);

        if (bpm < s60) { return 1; }
        if (bpm < s70) { return 2; }
        if (bpm < s80) { return 3; }
        if (bpm < s90) { return 4; }
        return 5;
    }

    //! Limiti [min, max] in bpm della zona 1-5 (% FCmax 50/60/70/80/90%, identico a Wear OS Fisiologia.limitiZone).
    //! Il parametro fcRiposo e' mantenuto per compatibilita' di firma ma ignorato.
    public function limitiZona(zona as Number, fcMax as Number, fcRiposo as Number) as Array<Number> {
        var maxEff = (fcMax < 100) ? 100 : fcMax;
        var z = (zona < 1) ? 1 : ((zona > 5) ? 5 : zona);
        var pctLo = 40 + 10 * z; // Z1 50%, Z2 60%, Z3 70%, Z4 80%, Z5 90%
        var lo = sogliaPercentuale(maxEff, pctLo);
        var hi = (z == 5) ? maxEff : sogliaPercentuale(maxEff, pctLo + 10);
        return [lo, hi] as Array<Number>;
    }

    //! Intervallo "min-max" della zona come Wear OS LimitiZona.intervalloBpm (soglia alta esclusa tranne Z5).
    public function intervalloBpm(zona as Number, fcMax as Number, fcRiposo as Number) as String {
        var l = limitiZona(zona, fcMax, fcRiposo);
        var hi = (zona < 5) ? (l[1] - 1) : l[1];
        return l[0].toString() + "-" + hi.toString();
    }

    //! Le sei soglie Garmin sono min Z1 e massimi inclusivi Z1..Z5.
    public function soglieGarminValide(soglie as Array<Number>?) as Boolean {
        if (soglie == null || soglie.size() != 6) { return false; }
        for (var i = 0; i < 6; i++) {
            if (soglie[i] < 40 || soglie[i] > 240) { return false; }
            if (i > 0 && soglie[i] <= soglie[i - 1]) { return false; }
        }
        return true;
    }

    public function leggiZoneGarmin() as Array<Number>? {
        if ((Toybox has :UserProfile) && (UserProfile has :getHeartRateZones)
            && (UserProfile has :HR_ZONE_SPORT_GENERIC)) {
            try {
                var soglie = UserProfile.getHeartRateZones(UserProfile.HR_ZONE_SPORT_GENERIC);
                if (soglieGarminValide(soglie)) { return soglie; }
            } catch (e) {
                // Profilo non disponibile: resta la formula precedente.
            }
        }
        return null;
    }

    public function zonaConSoglie(bpm as Number?, fcMax as Number, fcRiposo as Number,
        soglie as Array<Number>?) as Number {
        if (soglie == null || !soglieGarminValide(soglie)) {
            return calcolaZona(bpm, fcMax, fcRiposo);
        }
        if (bpm == null || bpm <= 0) { return 0; }
        for (var z = 1; z < 5; z++) {
            if (bpm <= soglie[z]) { return z; }
        }
        return 5;
    }

    public function intervalloConSoglie(zona as Number, fcMax as Number, fcRiposo as Number,
        soglie as Array<Number>?) as String {
        if (soglie == null || !soglieGarminValide(soglie)) {
            return intervalloBpm(zona, fcMax, fcRiposo);
        }
        var z = (zona < 1) ? 1 : ((zona > 5) ? 5 : zona);
        var lo = (z == 1) ? soglie[0] : soglie[z - 1] + 1;
        return lo.toString() + "-" + soglie[z].toString();
    }

    //! Normalizza stringa sesso ("M"/"maschio"/"male" -> "male", "F"/"femmina"/"female" -> "female").
    public function normalizzaSesso(raw as String?) as String? {
        if (raw == null || raw.length() == 0) {
            return null;
        }
        var c = raw.substring(0, 1);
        if (c == null) {
            return null;
        }
        var lo = c.toLower();
        if (lo.equals("m")) { return "male"; }
        if (lo.equals("f")) { return "female"; }
        return null;
    }

    //! Metabolismo basale giornaliero (Mifflin-St Jeor, identico a Wear OS Fisiologia.kt), kcal/giorno.
    public function metabolismoRiposo(p as ProfiloFisiologia) as Float? {
        var peso = p.pesoKg;
        var alt = p.altezzaCm;
        var eta = p.eta;
        if (peso == null || peso <= 0.0f || alt == null || alt <= 0.0f || eta == null || eta <= 0) {
            return null;
        }
        var offset = -78.0f;
        var s = p.sesso;
        if (s != null) {
            if (s.equals("male")) {
                offset = 5.0f;
            } else if (s.equals("female")) {
                offset = -161.0f;
            }
        }
        return 10.0f * peso + 6.25f * alt - 5.0f * eta.toFloat() + offset;
    }

    //! Consumo giornaliero di base (Mifflin-St Jeor o fallback peso*24 senza altezza/eta').
    public function baseGiorno(p as ProfiloFisiologia) as Float? {
        var bmr = metabolismoRiposo(p);
        if (bmr != null) {
            return bmr;
        }
        var peso = p.pesoKg;
        if (peso != null && peso > 0.0f) {
            return peso * 24.0f;
        }
        return null;
    }

    //! Consumo di base al minuto (kcal/min).
    public function kcalBaseMinuto(p as ProfiloFisiologia) as Float? {
        var bg = baseGiorno(p);
        return (bg != null) ? (bg / 1440.0f) : null;
    }

    //! VO2 a riposo (mL/kg/min): BMR / (1440 * 0.005 * peso).
    public function vo2Riposo(p as ProfiloFisiologia) as Float? {
        var peso = p.pesoKg;
        var bg = baseGiorno(p);
        if (peso == null || peso <= 0.0f || bg == null) {
            return null;
        }
        return bg / (1440.0f * 0.005f * peso);
    }

    //! VO2 max senza test (Jackson et al. 1990, come Wear OS Fisiologia.kt, PA=3 predefinito).
    public function vo2Jackson(p as ProfiloFisiologia) as Float? {
        var eta = p.eta;
        var peso = p.pesoKg;
        var alt = p.altezzaCm;
        var s = p.sesso;
        if (eta == null || eta <= 0 || peso == null || peso <= 0.0f || alt == null || alt <= 0.0f || s == null) {
            return null;
        }
        var m = alt / 100.0f;
        var bmi = peso / (m * m);
        var sVal = s.equals("male") ? 1.0f : 0.0f;
        return 56.363f + 1.921f * PA_DEFAULT - 0.381f * eta.toFloat() - 0.754f * bmi + 10.987f * sVal;
    }

    //! VO2 max da rapporto FCmax / FCriposo (Uth et al. 2004, come Wear OS Fisiologia.kt).
    public function vo2Uth(fcMax as Number, fcRiposo as Number) as Float? {
        if (fcMax <= 0 || fcRiposo <= 0) {
            return null;
        }
        return 15.3f * fcMax.toFloat() / fcRiposo.toFloat();
    }

    //! VO2 max effettivo: valore misurato/manuale > media Jackson+Uth (con FC riposo reale) > Jackson > Uth.
    public function vo2Effettivo(p as ProfiloFisiologia) as Float? {
        var man = p.vo2MaxManuale;
        if (man != null && man > 0.0f) {
            return clampFloat(man, VO2_MIN, VO2_MAX);
        }
        var jackson = vo2Jackson(p);
        var grezzo = null as Float?;
        if (jackson != null) {
            if (p.fcRiposoReale) {
                var uth = vo2Uth(p.fcMax, p.fcRiposo);
                grezzo = (uth != null) ? ((jackson + uth) / 2.0f) : jackson;
            } else {
                grezzo = jackson;
            }
        } else if (p.fcRiposoReale) {
            grezzo = vo2Uth(p.fcMax, p.fcRiposo);
        }
        if (grezzo == null) {
            return null;
        }
        return clampFloat(grezzo, VO2_MIN, VO2_MAX);
    }

    //! Calorie ATTIVE al minuto dal battito (%HRR = %VO2R, Swain & Leutholtz 1997, k=1.0),
    //! identico a android/wear/.../Fisiologia.kt kcalAttiveMinuto().
    public function kcalAttiveMinuto(bpm as Number, p as ProfiloFisiologia) as Float? {
        var peso = p.pesoKg;
        if (bpm <= 0 || peso == null || peso <= 0.0f) {
            return null;
        }
        var vo2Max = vo2Effettivo(p);
        var vo2Rest = vo2Riposo(p);
        if (vo2Max == null || vo2Rest == null) {
            return null;
        }
        var riserva = p.fcMax - p.fcRiposo;
        if (riserva <= 0) {
            return 0.0f;
        }
        var pctHrr = clampFloat((bpm - p.fcRiposo).toFloat() / riserva.toFloat(), 0.0f, 1.0f);
        var vo2R = vo2Max - vo2Rest;
        if (vo2R < 0.0f) {
            vo2R = 0.0f;
        }
        return pctHrr * vo2R * peso / 1000.0f * 5.0f;
    }

    function clampFloat(v as Float, lo as Float, hi as Float) as Float {
        if (v < lo) { return lo; }
        if (v > hi) { return hi; }
        return v;
    }

    //! Legge profilo fisiologico da UserProfile Garmin, con fallback dal profilo GymBuilder sincronizzato.
    public function leggiProfiloFisiologia() as ProfiloFisiologia {
        var eta = null as Number?;
        var pesoKg = null as Float?;
        var altezzaCm = null as Float?;
        var sesso = null as String?;
        var fcRip = FC_RIPOSO_DEFAULT;
        var fcRipReale = false;
        var vo2Man = null as Float?;

        if (Toybox has :UserProfile) {
            var prof = UserProfile.getProfile();
            if (prof != null) {
                var by = prof.birthYear;
                if (by != null && by > 1910) {
                    var info = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
                    var eCalc = info.year - by;
                    if (eCalc > 10 && eCalc < 110) {
                        eta = eCalc;
                    }
                }
                var w = prof.weight;
                if (w != null && w > 20000 && w < 300000) {
                    pesoKg = w.toFloat() / 1000.0f;
                }
                var h = prof.height;
                if (h != null && h > 80 && h < 250) {
                    altezzaCm = h.toFloat();
                }
                var g = prof.gender;
                if (g == UserProfile.GENDER_MALE) {
                    sesso = "male";
                } else if (g == UserProfile.GENDER_FEMALE) {
                    sesso = "female";
                }
                var rhr = prof.restingHeartRate;
                if (rhr != null && rhr >= 30 && rhr <= 120) {
                    fcRip = rhr;
                    fcRipReale = true;
                } else if (prof has :averageRestingHeartRate) {
                    var arhr = prof.averageRestingHeartRate;
                    if (arhr != null && arhr >= 30 && arhr <= 120) {
                        fcRip = arhr;
                        fcRipReale = true;
                    }
                }
                if (prof has :vo2maxRunning) {
                    var vr = prof.vo2maxRunning;
                    if (vr != null && vr >= 20 && vr <= 80) {
                        vo2Man = vr.toFloat();
                    }
                }
                if (vo2Man == null && (prof has :vo2maxCycling)) {
                    var vc = prof.vo2maxCycling;
                    if (vc != null && vc >= 20 && vc <= 80) {
                        vo2Man = vc.toFloat();
                    }
                }
            }
        }

        // Fallback dal profilo GymBuilder sincronizzato (per campi mancanti sul profilo Garmin)
        var sync = Archivio.leggiProfiloSync();
        var syncFcMax = null as Number?;
        if (sync != null) {
            var fm = Archivio.leggiNumero(sync, "fcMax", 0);
            if (fm >= 110 && fm <= 230) {
                syncFcMax = fm;
            }
            if (eta == null) {
                var se = Archivio.leggiNumero(sync, "eta", 0);
                if (se > 10 && se < 110) {
                    eta = se;
                }
            }
            if (pesoKg == null) {
                var sp = Archivio.leggiFloat(sync, "pesoKg");
                if (sp != null && sp > 20.0f && sp < 300.0f) {
                    pesoKg = sp;
                }
            }
            if (altezzaCm == null) {
                var sa = Archivio.leggiNumero(sync, "altezzaCm", 0);
                if (sa > 80 && sa < 250) {
                    altezzaCm = sa.toFloat();
                }
            }
            if (sesso == null) {
                sesso = normalizzaSesso(Archivio.leggiStringa(sync, "sesso", ""));
            }
        }

        var fcMax = fcMaxProfilo(syncFcMax, eta);

        return new ProfiloFisiologia(eta, pesoKg, altezzaCm, sesso, fcMax, fcRip, fcRipReale, vo2Man);
    }

    //! Legge fcMax e fcRiposo dal profilo utente Garmin, con fallback dal server e default sicuri.
    public function leggiLimitiProfilo() as Array<Number> {
        var p = leggiProfiloFisiologia();
        return [p.fcMax, p.fcRiposo] as Array<Number>;
    }
}

//! Parametri fisiologici utente per zone % FCmax e stima calorie %HRR = %VO2R (formula Wear OS Fisiologia.kt).
class ProfiloFisiologia {
    public var eta as Number?;
    public var pesoKg as Float?;
    public var altezzaCm as Float?;
    public var sesso as String?;
    public var fcMax as Number;
    public var fcRiposo as Number;
    public var fcRiposoReale as Boolean;
    public var vo2MaxManuale as Float?;

    public function initialize(
        eta as Number?,
        pesoKg as Float?,
        altezzaCm as Float?,
        sesso as String?,
        fcMax as Number,
        fcRiposo as Number,
        fcRiposoReale as Boolean,
        vo2MaxManuale as Float?
    ) {
        self.eta = eta;
        self.pesoKg = pesoKg;
        self.altezzaCm = altezzaCm;
        self.sesso = sesso;
        self.fcMax = fcMax;
        self.fcRiposo = fcRiposo;
        self.fcRiposoReale = fcRiposoReale;
        self.vo2MaxManuale = vo2MaxManuale;
    }
}

//! Accumulatore calorie: usa Activity.Info.calories quando Garmin restituisce > 0;
//! finche' Garmin restituisce null o 0 nei primi minuti, stima dalle frequenze cardiache
//! con la formula Wear OS Fisiologia.kt (%HRR = %VO2R + Mifflin-St Jeor).
//! Restituisce null (mostrato come "--") finche' non esiste ne' un dato Garmin > 0 ne' una stima HR valida.
class StimaCalorie {
    private var _profilo as ProfiloFisiologia;
    private var _baseMin as Float?;
    private var _haProfiloAttive as Boolean;
    private var _kcalBase as Float;
    private var _kcalBaseSeduta as Float;
    private var _kcalAttive as Float;
    private var _haCampioneHr as Boolean;
    private var _calorieGarmin as Number?;

    public function initialize(profilo as ProfiloFisiologia) {
        _profilo = profilo;
        _baseMin = ZoneCardio.kcalBaseMinuto(profilo);
        _haProfiloAttive = (ZoneCardio.kcalAttiveMinuto(profilo.fcMax, profilo) != null) && (_baseMin != null);
        _kcalBase = 0.0f;
        _kcalBaseSeduta = 0.0f;
        _kcalAttive = 0.0f;
        _haCampioneHr = false;
        _calorieGarmin = null;
    }

    public function aggiorna(
        hr as Number?,
        calGarmin as Number?,
        dtMs as Long,
        attiva as Boolean
    ) as Void {
        if (calGarmin != null && calGarmin > 0) {
            _calorieGarmin = calGarmin;
        }
        // Per sottrarre il riposo dal totale Garmin conta tutta la seduta attiva,
        // anche i secondi senza campioni HR. La stima HR sotto resta invariata.
        if (attiva && dtMs > 0l && _baseMin != null) {
            _kcalBaseSeduta += _baseMin * dtMs.toFloat() / 60000.0f;
        }
        // Contratto 53: senza battito (orologio non al polso) nessuna stima in quei secondi,
        // ne' attive ne' di base; resta valido solo il dato calorie del firmware Garmin.
        if (attiva && dtMs > 0l && hr != null && hr > 0) {
            var dtMin = dtMs.toFloat() / 60000.0f;
            if (_baseMin != null) {
                _kcalBase += _baseMin * dtMin;
            }
            _haCampioneHr = true;
            var attMin = ZoneCardio.kcalAttiveMinuto(hr, _profilo);
            if (attMin != null) {
                _kcalAttive += attMin * dtMin;
            }
        }
    }

    public function getCalorie() as Number? {
        if (_calorieGarmin != null && _calorieGarmin > 0) {
            return _calorieGarmin;
        }
        if (_haCampioneHr && _haProfiloAttive) {
            return Math.round(_kcalAttive).toNumber() + Math.round(_kcalBase).toNumber();
        }
        return null;
    }

    //! Prima Garmin meno BMR della seduta; stima HR solo senza totale Garmin.
    public function getCalorieAttive() as Number? {
        var tot = getCalorie();
        var att = null as Number?;
        var calG = _calorieGarmin;
        if (calG != null && calG > 0 && _baseMin != null) {
            att = calG - Math.round(_kcalBaseSeduta).toNumber();
        } else if (_haCampioneHr && _haProfiloAttive) {
            att = Math.round(_kcalAttive).toNumber();
        }
        if (att != null) {
            if (att < 0) { att = 0; }
            if (tot != null && att > tot) { att = tot; }
        }
        return att;
    }

    public function isStimaBattito() as Boolean {
        return (_calorieGarmin == null || _calorieGarmin <= 0) && _haCampioneHr && _haProfiloAttive;
    }

    public function getKcalAttiveStimate() as Float {
        return _kcalAttive;
    }

    public function getKcalBaseStimate() as Float {
        return _kcalBase;
    }
}

//! Accumulatore puro per statistiche battito (attuale, min, medio, max) e tempo per zona
//! durante la seduta. Ignora letture null/<=0 (il minimo non scende mai a 0) e non sporca
//! media/min/max/zone durante la pausa.
class StatisticheBattito {
    private var _soglieGarmin as Array<Number>?;
    private var _fcMax as Number;
    private var _fcRiposo as Number;

    private var _attuale as Number?;
    private var _min as Number?;
    private var _avgInfo as Number?;
    private var _maxInfo as Number?;
    private var _somma as Long;
    private var _conteggio as Number;
    private var _maxLocale as Number?;
    private var _zonaAttuale as Number;
    private var _msPerZona as Array<Long>;

    public function initialize(fcMax as Number, fcRiposo as Number) {
        _soglieGarmin = null;
        _fcMax = fcMax;
        _fcRiposo = fcRiposo;
        _attuale = null;
        _min = null;
        _avgInfo = null;
        _maxInfo = null;
        _somma = 0l;
        _conteggio = 0;
        _maxLocale = null;
        _zonaAttuale = 0;
        _msPerZona = [0l, 0l, 0l, 0l, 0l];
    }

    public function impostaZoneGarmin(soglie as Array<Number>?) as Void {
        _soglieGarmin = ZoneCardio.soglieGarminValide(soglie) ? soglie : null;
    }

    public function getIntervalloZona(zona as Number) as String {
        return ZoneCardio.intervalloConSoglie(zona, _fcMax, _fcRiposo, _soglieGarmin);
    }

    //! Aggiorna con i dati di Activity.getActivityInfo() (o sensore).
    //! [attiva] = true solo quando l'allenamento e' avviato, non in pausa e non concluso.
    public function aggiorna(
        hr as Number?,
        avgInfo as Number?,
        maxInfo as Number?,
        dtMs as Long,
        attiva as Boolean
    ) as Void {
        // Contratto 53: orologio non al polso (hr null/<=0) -> "--" su tutte le pagine (niente ultimo
        // valore vecchio) e nessun tempo contato nelle zone in quei secondi.
        _attuale = null;
        _zonaAttuale = 0;
        if (hr != null && hr > 0) {
            _attuale = hr;
            _zonaAttuale = ZoneCardio.zonaConSoglie(hr, _fcMax, _fcRiposo, _soglieGarmin);
            if (attiva) {
                _somma += hr.toLong();
                _conteggio += 1;
                var minCorr = _min;
                if (minCorr == null || hr < minCorr) {
                    _min = hr;
                }
                var maxLoc = _maxLocale;
                if (maxLoc == null || hr > maxLoc) {
                    _maxLocale = hr;
                }
                if (_zonaAttuale >= 1 && _zonaAttuale <= 5 && dtMs > 0l) {
                    _msPerZona[_zonaAttuale - 1] = _msPerZona[_zonaAttuale - 1] + dtMs;
                }
            }
        }
        if (avgInfo != null && avgInfo > 0) {
            _avgInfo = avgInfo;
        }
        if (maxInfo != null && maxInfo > 0) {
            _maxInfo = maxInfo;
        }
    }

    public function getAttuale() as Number? {
        return _attuale;
    }

    public function getFcMax() as Number {
        return _fcMax;
    }

    public function getFcRiposo() as Number {
        return _fcRiposo;
    }

    public function getMin() as Number? {
        return _min;
    }

    public function getMedio() as Number? {
        if (_avgInfo != null) {
            return _avgInfo;
        }
        if (_conteggio > 0) {
            return ((_somma + (_conteggio / 2).toLong()) / _conteggio.toLong()).toNumber();
        }
        return null;
    }

    public function getMax() as Number? {
        var mi = _maxInfo;
        var ml = _maxLocale;
        if (mi != null && ml != null) {
            return (mi > ml) ? mi : ml;
        }
        if (mi != null) {
            return mi;
        }
        return ml;
    }

    public function getZonaAttuale() as Number {
        return _zonaAttuale;
    }

    public function getNomeZonaAttuale() as String {
        return ZoneCardio.nomeZona(_zonaAttuale);
    }

    public function getSecondiZona(zona as Number) as Number {
        if (zona < 1 || zona > 5) {
            return 0;
        }
        return (_msPerZona[zona - 1] / 1000l).toNumber();
    }

    public function getSecondiPerZona() as Array<Number> {
        var out = new Array<Number>[5];
        for (var i = 0; i < 5; i++) {
            out[i] = (_msPerZona[i] / 1000l).toNumber();
        }
        return out;
    }

    public function getTotaleSecondiZone() as Number {
        var tot = 0;
        for (var i = 0; i < 5; i++) {
            tot += (_msPerZona[i] / 1000l).toNumber();
        }
        return tot;
    }
}
