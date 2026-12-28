import Toybox.Application.Storage;
import Toybox.Lang;
import Toybox.Time;
import Toybox.Time.Gregorian;

//! Calorie TOTALI degli allenamenti di oggi (somma delle sedute, riparte da 0 a mezzanotte)
//! e metadati dell'ultimo allenamento salvato sull'orologio.
module KcalOggi {
    public const KEY_TEL = "gb_kcal_tel";
    public const KEY_LOC = "gb_kcal_loc";
    public const KEY_ULTIMA = "gb_ultima";

    const MAX_VOCI = 20;

    //! Data locale "AAAA-MM-GG" per il timestamp epoch in secondi.
    public function giorno(sec as Number) as String {
        var info = Gregorian.info(new Time.Moment(sec), Time.FORMAT_SHORT);
        var m = (info.month instanceof Number) ? (info.month as Number) : 1;
        return info.year.format("%04d") + "-" + pad2(m) + "-" + pad2(info.day);
    }

    function pad2(n as Number) as String {
        return (n < 10) ? ("0" + n.toString()) : n.toString();
    }

    function voceValida(v as Object?) as Boolean {
        if (!(v instanceof Dictionary)) {
            return false;
        }
        var d = v as Dictionary;
        var vid = d["id"];
        var vf = d["f"];
        var vk = d["k"];
        if (!(vid instanceof String) || !(vf instanceof Number) || !(vk instanceof Number)) {
            return false;
        }
        return (vid as String).length() > 0;
    }

    //! Somma pura: conta ogni id una sola volta.
    //! Elenco tel: solo k > 0 e giorno(f) == oggi.
    //! Elenco loc: solo k > 0, giorno(f) == oggi, id non gia' contato e
    //! (oraTel == 0 oppure giorno(oraTel) != oggi oppure f > oraTel).
    public function somma(oggi as String, tel as Object?, oraTel as Number, loc as Object?) as Number {
        var contati = {} as Dictionary<String, Boolean>;
        var tot = 0;

        if (tel instanceof Array) {
            var arrTel = tel as Array;
            for (var i = 0; i < arrTel.size(); i++) {
                var v = arrTel[i];
                if (!voceValida(v as Object?)) {
                    continue;
                }
                var d = v as Dictionary;
                var id = d["id"] as String;
                var f = d["f"] as Number;
                var k = d["k"] as Number;
                if (k > 0 && giorno(f).equals(oggi) && !contati.hasKey(id)) {
                    contati[id] = true;
                    tot += k;
                }
            }
        }

        var telOggi = (oraTel != 0) && giorno(oraTel).equals(oggi);
        if (loc instanceof Array) {
            var arrLoc = loc as Array;
            for (var j = 0; j < arrLoc.size(); j++) {
                var v2 = arrLoc[j];
                if (!voceValida(v2 as Object?)) {
                    continue;
                }
                var d2 = v2 as Dictionary;
                var id2 = d2["id"] as String;
                var f2 = d2["f"] as Number;
                var k2 = d2["k"] as Number;
                if (k2 > 0 && giorno(f2).equals(oggi) && !contati.hasKey(id2) && (!telOggi || f2 > oraTel)) {
                    contati[id2] = true;
                    tot += k2;
                }
            }
        }

        return tot;
    }

    //! Totale delle kcal di oggi dai dati salvati in Storage.
    public function totale() as Number {
        var rawTel = Storage.getValue(KEY_TEL);
        var oraTel = 0;
        var telArr = null as Object?;
        if (rawTel instanceof Dictionary) {
            var dt = rawTel as Dictionary;
            var o = dt["o"];
            if (o instanceof Number) {
                oraTel = o as Number;
            }
            telArr = dt["l"];
        }
        var locArr = Storage.getValue(KEY_LOC);
        var oggi = giorno(Time.now().value());
        return somma(oggi, telArr as Object?, oraTel, locArr as Object?);
    }

    //! Salva sempre l'ultima seduta in "gb_ultima"; aggiunge a "gb_kcal_loc" solo se id non vuoto e kcalTot > 0,
    //! senza doppioni, tenendo solo le voci dello stesso giorno di fineSec e al massimo 20.
    public function aggiungiSeduta(
        id as String,
        titolo as String,
        fineSec as Number,
        durataSec as Number,
        kcalTot as Number?,
        kcalAtt as Number?
    ) as Void {
        var ult = {} as Dictionary<Storage.KeyType, Storage.ValueType>;
        ult["t"] = titolo;
        ult["f"] = fineSec;
        ult["d"] = durataSec;
        ult["k"] = kcalTot;
        ult["a"] = kcalAtt;
        Storage.setValue(KEY_ULTIMA, ult as Storage.ValueType);

        if (id.length() == 0 || kcalTot == null || kcalTot <= 0) {
            return;
        }

        var oggi = giorno(fineSec);
        var raw = Storage.getValue(KEY_LOC);
        var nuova = new Array<Storage.ValueType>[0];
        if (raw instanceof Array) {
            var arr = raw as Array;
            for (var i = 0; i < arr.size(); i++) {
                var v = arr[i];
                if (voceValida(v as Object?)) {
                    var d = v as Dictionary;
                    var vid = d["id"] as String;
                    var vf = d["f"] as Number;
                    var vk = d["k"] as Number;
                    if (vk > 0 && giorno(vf).equals(oggi) && !vid.equals(id)) {
                        var copia = {} as Dictionary<Storage.KeyType, Storage.ValueType>;
                        copia["id"] = vid;
                        copia["f"] = vf;
                        copia["k"] = vk;
                        nuova.add(copia as Storage.ValueType);
                    }
                }
            }
        }

        var voce = {} as Dictionary<Storage.KeyType, Storage.ValueType>;
        voce["id"] = id;
        voce["f"] = fineSec;
        voce["k"] = kcalTot;
        nuova.add(voce as Storage.ValueType);

        while (nuova.size() > MAX_VOCI) {
            nuova = nuova.slice(1, nuova.size());
        }
        Storage.setValue(KEY_LOC, nuova as Storage.ValueType);
    }

    //! Salva l'elenco ricevuto dal server in "gb_kcal_tel" se raw e' un Array nel formato atteso
    //! e oraSec non e' minore di quello gia' salvato.
    public function ricevutoDalServer(raw as Object?, oraSec as Number) as Void {
        if (!(raw instanceof Array)) {
            return;
        }
        var prev = Storage.getValue(KEY_TEL);
        if (prev instanceof Dictionary) {
            var prevO = (prev as Dictionary)["o"];
            if (prevO instanceof Number && oraSec < (prevO as Number)) {
                return;
            }
        }

        var arr = raw as Array;
        var valide = new Array<Storage.ValueType>[0];
        for (var i = 0; i < arr.size() && valide.size() < MAX_VOCI; i++) {
            var v = arr[i];
            if (voceValida(v as Object?)) {
                var d = v as Dictionary;
                var pulita = {} as Dictionary<Storage.KeyType, Storage.ValueType>;
                pulita["id"] = d["id"] as String;
                pulita["f"] = d["f"] as Number;
                pulita["k"] = d["k"] as Number;
                valide.add(pulita as Storage.ValueType);
            }
        }

        var out = {} as Dictionary<Storage.KeyType, Storage.ValueType>;
        out["o"] = oraSec;
        out["l"] = valide as Storage.ValueType;
        Storage.setValue(KEY_TEL, out as Storage.ValueType);
    }

    //! Ultima seduta salvata sull'orologio, oppure null se assente o priva di "t" String e "f" Number.
    public function ultima() as Dictionary? {
        var raw = Storage.getValue(KEY_ULTIMA);
        if (!(raw instanceof Dictionary)) {
            return null;
        }
        var d = raw as Dictionary;
        var t = d["t"];
        var f = d["f"];
        if (!(t instanceof String) || !(f instanceof Number)) {
            return null;
        }
        return d;
    }
}
