import Toybox.Lang;

//! Logica pura del percorso nella pagina "Dove sono" (unita' 454 del Galaxy, come LogicaPercorso).
module Percorso {
    //! Normalizza gli spazi multipli in un singolo spazio e mette in maiuscolo.
    function pulisciMaiuscolo(nome as String) as String {
        var t = Grafica.trimSpazi(nome);
        var out = "";
        var spazioPrima = false;
        for (var i = 0; i < t.length(); i++) {
            var ch = t.substring(i, i + 1);
            if (ch == null) { break; }
            var eSpazio = ch.equals(" ") || ch.equals("\t") || ch.equals("\n") || ch.equals("\r");
            if (eSpazio) {
                if (!spazioPrima) {
                    out += " ";
                    spazioPrima = true;
                }
            } else {
                out += ch;
                spazioPrima = false;
            }
        }
        return TelaVenu.maiuscolo(out);
    }

    //! Righe del nome (1 o 2): limiti 14 caratteri (in corso) e 17 (altri).
    public function righe(nome as String, inCorso as Boolean) as Array<String> {
        var t = pulisciMaiuscolo(nome);
        var limite = inCorso ? 14 : 17;
        if (t.length() <= limite) {
            return [t] as Array<String>;
        }
        return TelaVenu.dividiNome(t);
    }

    //! Posizioni [cima, centro, alto, righe] per ciascuna voce dell'elenco.
    public function posti(voci as Array<VoceDoveSono>) as Array<[Float, Float, Float, Array<String>]> {
        var out = [] as Array<[Float, Float, Float, Array<String>]>;
        var cima = 0.0f;
        for (var i = 0; i < voci.size(); i++) {
            var v = voci[i];
            var inCorso = (v.stato == VOCE_IN_CORSO);
            var r = righe(v.nome, inCorso);
            var due = (r.size() >= 2);
            var dett = v.dettaglio;
            var conDettaglio = (dett != null && Grafica.trimSpazi(dett).length() > 0);
            var centroRel = 27.0f;
            var alto = 54.0f;
            if (inCorso && due) {
                centroRel = 49.0f;
                alto = conDettaglio ? 133.0f : 98.0f;
            } else if (inCorso) {
                centroRel = 43.0f;
                alto = conDettaglio ? 110.0f : 86.0f;
            } else if (due) {
                centroRel = 40.0f;
                alto = 80.0f;
            }
            out.add([cima, cima + centroRel, alto, r]);
            cima += alto;
        }
        return out;
    }

    //! Scorrimento verticale in unita' 454 per centrare la voce [indice].
    public function scorri(posti as Array<[Float, Float, Float, Array<String>]>, indice as Number) as Float {
        if (indice < 0 || indice >= posti.size()) {
            return 0.0f;
        }
        var s = posti[indice][1] - 150.0f;
        return (s > 0.0f) ? s : 0.0f;
    }
}
