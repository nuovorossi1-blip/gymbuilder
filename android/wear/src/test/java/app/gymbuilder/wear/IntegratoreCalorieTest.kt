package app.gymbuilder.wear

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import kotlin.math.abs

/** Test completi sul modello calorie (%HRR = %VO2R), base continua, pausa, buchi 60 s, batching, NO_CONTACT e PA da 10 giorni. */
class IntegratoreCalorieTest {

    // Profilo utente del contratto precedente: 179 cm, 85 kg, 35 anni, M, FCriposo 60, FCmax 184, VO2 43,6
    private val utente = Profilo(
        eta = 35,
        pesoKg = 85.0,
        altezzaCm = 179.0,
        sesso = "M",
        fcMax = 184,
        fcRiposo = 60,
        vo2max = 43.6,
    )

    // Profilo reale utente contratto 89: 87 kg, 179 cm, 35 anni, maschio
    private val utente89 = Profilo(
        eta = 35,
        pesoKg = 87.0,
        altezzaCm = 179.0,
        sesso = "M",
    )

    @Test fun costanteBucoAttive60Secondi() {
        assertEquals(60_000L, IntegratoreCalorie.BUCO_ATTIVE_MS)
        assertEquals(15_000L, IntegratoreCalorie.SCADENZA_BATTITO_MS)
    }

    @Test fun esempioUtenteBaseEAttive() {
        // BMR Mifflin-St Jeor: 10*85 + 6.25*179 - 5*35 + 5 = 1798.75 kcal/g (~1799 kcal/g = 1,25 kcal/min)
        assertEquals(1798.75, Fisiologia.metabolismoRiposo(utente)!!, 0.01)
        assertEquals(1.25, Fisiologia.kcalBaseMinuto(utente)!!, 0.01)

        // HR 115 -> ~7,7 kcal/min; HR 130 -> ~9,8 kcal/min
        assertEquals(7.66, Fisiologia.kcalAttiveMinuto(115, utente)!!, 0.05)
        assertEquals(9.76, Fisiologia.kcalAttiveMinuto(130, utente)!!, 0.05)

        // Valore a mano facoltativo di base giornaliera vince su Mifflin
        val manuale = utente.copy(kcalBaseGiorno = 2000.0)
        assertEquals(2000.0 / 1440.0, Fisiologia.kcalBaseMinuto(manuale)!!, 0.0001)
    }

    @Test fun zeroARiposoEMonotoniaCrescente() {
        assertEquals(0.0, Fisiologia.kcalAttiveMinuto(45, utente)!!, 0.0001)
        assertEquals(0.0, Fisiologia.kcalAttiveMinuto(60, utente)!!, 0.0001)
        var prec = 0.0
        for (hr in 61..184) {
            val k = Fisiologia.kcalAttiveMinuto(hr, utente)!!
            assertTrue("Non crescente a HR=$hr: $k <= $prec", k > prec)
            prec = k
        }
        // Oltre FC max resta clampato a 100% HRR (monotono non decrescente)
        assertEquals(prec, Fisiologia.kcalAttiveMinuto(200, utente)!!, 0.0001)
    }

    @Test fun totaliCoerentiConAttivePiuBase() {
        val ic = IntegratoreCalorie(utente)
        // Al secondo 0: 0 attive, 0 base, 0 totali
        assertEquals(0, ic.calorieAttiveInt)
        assertEquals(0, ic.calorieBaseInt)
        assertEquals(0, ic.calorieTotaliInt)

        ic.registraBattito(115, oraMs = 0L)
        for (s in 1..600) { // 10 minuti esatti a 115 bpm
            if (s % 2 == 0) ic.registraBattito(115, oraMs = s * 1000L)
            ic.passo(oraMs = s * 1000L, dtMs = 1000L, inPausa = false)
            // Ad ogni singolo secondo: totali - attive == base arrotondata (nessun doppio arrotondamento)
            assertEquals(ic.calorieBaseInt!!, ic.calorieTotaliInt!! - ic.calorieAttiveInt!!)
        }
        // 10 min a 115 bpm: attive ~76,65 -> 77, base ~12,49 -> 12, totali = 89
        assertEquals(77, ic.calorieAttiveInt)
        assertEquals(12, ic.calorieBaseInt)
        assertEquals(89, ic.calorieTotaliInt)
    }

    @Test fun baseCorreInPausaESenzaBattitoAttiveFerme() {
        val ic = IntegratoreCalorie(utente)
        // 10 minuti senza alcun battito: base corre (~12,49 -> 12 kcal), attive restano 0
        for (s in 1..600) ic.passo(oraMs = s * 1000L, dtMs = 1000L, inPausa = false)
        assertEquals(0, ic.calorieAttiveInt)
        assertEquals(12, ic.calorieBaseInt)
        assertEquals(12, ic.calorieTotaliInt)

        // Altri 10 minuti in pausa: base continua a correre (+12,49 -> tot ~24,98 -> 25 kcal), attive ferme a 0
        for (s in 601..1200) ic.passo(oraMs = s * 1000L, dtMs = 1000L, inPausa = true)
        assertEquals(0, ic.calorieAttiveInt)
        assertEquals(25, ic.calorieBaseInt)
        assertEquals(25, ic.calorieTotaliInt)
    }

    @Test fun riempimentoInizialeUnaVoltaSola() {
        val ic = IntegratoreCalorie(utente)
        // Primi 10 secondi senza battito (fuori pausa)
        for (s in 1..10) ic.passo(oraMs = s * 1000L, dtMs = 1000L, inPausa = false)
        assertEquals(0.0, ic.kcalAttive, 0.0001)

        // A t=10 s arriva il primo battito valido (115 bpm): riempie i primi 10 s una sola volta
        val atteso10s = Fisiologia.kcalAttiveMinuto(115, utente)!! * (10.0 / 60.0)
        ic.registraBattito(115, oraMs = 10_000L, inPausa = false)
        assertEquals(atteso10s, ic.kcalAttive, 0.001)

        // Un secondo battito subito dopo NON rifa' mai il riempimento iniziale
        ic.registraBattito(150, oraMs = 10_000L, inPausa = false)
        assertEquals(atteso10s, ic.kcalAttive, 0.001)
    }

    @Test fun buco90sIntegraFinoA60sPoiFermaAttiveMediaEZone() {
        val ic = IntegratoreCalorie(utente)
        ic.registraBattito(130, oraMs = 0L)
        // Primi 15 s: battito mostrato ancora valido, attive salgono con 130 bpm
        for (s in 1..15) ic.passo(oraMs = s * 1000L, dtMs = 1000L)
        assertEquals(130, ic.battitoCorrente)

        // A 16 s (> 15 s): battito mostrato diventa null, ma attive e zone continuano fino a 60 s
        ic.passo(oraMs = 16_000L, dtMs = 1000L)
        assertNull(ic.battitoCorrente)

        for (s in 17..60) ic.passo(oraMs = s * 1000L, dtMs = 1000L)
        val attiveA60s = ic.kcalAttive
        val atteso60s = Fisiologia.kcalAttiveMinuto(130, utente)!! * 1.0
        assertEquals(atteso60s, attiveA60s, 0.001)
        assertEquals(60L, ic.secondiPerZona.sum())

        // Da 61 s a 90 s (buco totale 90 s): attive, media e zone FERME; base continua a salire
        val baseA60 = ic.kcalBase
        for (s in 61..90) ic.passo(oraMs = s * 1000L, dtMs = 1000L)
        assertNull(ic.battitoCorrente)
        assertEquals(attiveA60s, ic.kcalAttive, 0.0001)
        assertEquals(60L, ic.secondiPerZona.sum())
        assertEquals(130, ic.battitoMedio)
        assertEquals(baseA60 + Fisiologia.kcalBaseMinuto(utente)!! * 0.5, ic.kcalBase, 0.001)

        // A 90 s torna il battito (115 bpm): NON riempie i 30 s persi [60, 90], riprende da 90 s
        ic.registraBattito(115, oraMs = 90_000L)
        assertEquals(115, ic.battitoCorrente)
        assertEquals(attiveA60s, ic.kcalAttive, 0.0001)
        ic.passo(oraMs = 91_000L, dtMs = 1000L)
        val attesoDopo = attiveA60s + Fisiologia.kcalAttiveMinuto(115, utente)!! * (1.0 / 60.0)
        assertEquals(attesoDopo, ic.kcalAttive, 0.001)
        assertEquals(61L, ic.secondiPerZona.sum())
    }

    @Test fun esempio87kg35anni112bpm10MinIndipendenteDaFrequenza() {
        val atteso10Min = Fisiologia.kcalAttiveMinuto(112, utente89)!! * 10.0

        // 1) Battito ogni 1 s
        val ic1s = IntegratoreCalorie(utente89)
        ic1s.registraBattito(112, oraMs = 0L)
        for (s in 1..600) {
            ic1s.registraBattito(112, oraMs = s * 1000L)
            ic1s.passo(oraMs = s * 1000L, dtMs = 1000L)
        }

        // 2) Battito ogni 20 s
        val ic20s = IntegratoreCalorie(utente89)
        ic20s.registraBattito(112, oraMs = 0L)
        for (s in 1..600) {
            if (s % 20 == 0) ic20s.registraBattito(112, oraMs = s * 1000L)
            ic20s.passo(oraMs = s * 1000L, dtMs = 1000L)
        }

        // 3) Gruppi da 30 campioni (1/s) consegnati in ritardo ogni 30 s col timestamp reale del campione
        val icBatch = IntegratoreCalorie(utente89)
        icBatch.registraBattito(112, oraMs = 0L)
        for (s in 1..600) {
            icBatch.passo(oraMs = s * 1000L, dtMs = 1000L)
            if (s % 30 == 0) {
                for (k in (s - 29)..s) {
                    icBatch.registraBattito(112, oraMs = k * 1000L)
                }
            }
        }

        // Tutte e tre le modalita' devono dare le stesse calorie attive (+-5%), media 112 e 600 s in zona 2
        for ((nome, ic) in listOf("1s" to ic1s, "20s" to ic20s, "batch30" to icBatch)) {
            val scarto = abs(ic.kcalAttive - atteso10Min) / atteso10Min
            assertTrue("$nome: scarto=$scarto attive=${ic.kcalAttive} atteso=$atteso10Min", scarto <= 0.05)
            assertEquals("$nome: media", 112, ic.battitoMedio)
            assertEquals("$nome: tempo zone", 600L, ic.secondiPerZona.sum())
            assertEquals("$nome: zona 2", 600L, ic.secondiPerZona[1])
        }
        assertEquals(ic1s.kcalAttive, ic20s.kcalAttive, 0.001)
        assertEquals(ic1s.kcalAttive, icBatch.kcalAttive, 0.001)
    }

    @Test fun batchConsegnatoInRitardoIntegraIntervalliVeriSenzaDoppiConteggi() {
        val ic = IntegratoreCalorie(utente89)
        // t=0: battito iniziale 90 bpm; poi schermo spento per 30 s
        ic.registraBattito(90, oraMs = 0L)
        for (s in 1..30) ic.passo(oraMs = s * 1000L, dtMs = 1000L)

        // A t=30 s arriva un gruppo da 30 campioni: 1..15 s a 120 bpm, 16..30 s a 160 bpm
        for (k in 1..15) ic.registraBattito(120, oraMs = k * 1000L)
        for (k in 16..30) ic.registraBattito(160, oraMs = k * 1000L)

        // Duplicati consegnati di nuovo non devono mai essere ricontati
        for (k in 1..30) ic.registraBattito(160, oraMs = k * 1000L)

        // Intervalli reali: [0,1]=1s@90, [1,16]=15s@120, [16,30]=14s@160 -> tot 30 s
        val attesoAttive =
            Fisiologia.kcalAttiveMinuto(90, utente89)!! * (1.0 / 60.0) +
                Fisiologia.kcalAttiveMinuto(120, utente89)!! * (15.0 / 60.0) +
                Fisiologia.kcalAttiveMinuto(160, utente89)!! * (14.0 / 60.0)
        assertEquals(attesoAttive, ic.kcalAttive, 0.001)
        assertEquals(138, ic.battitoMedio)
        assertEquals(30L, ic.secondiPerZona.sum())
        assertEquals(160, ic.battitoMax)
    }

    @Test fun sensoreNoContactEUnreliableFermaSubitoAttiveMediaEZone() {
        val ic = IntegratoreCalorie(utente89)
        ic.registraLettura(140.0, "ACCURACY_HIGH", oraMs = 0L)
        for (s in 1..20) {
            ic.registraLettura(140.0, "ACCURACY_HIGH", oraMs = s * 1000L)
            ic.passo(oraMs = s * 1000L, dtMs = 1000L)
        }
        val attiveA20 = ic.kcalAttive
        val zoneA20 = ic.secondiPerZona

        // A t=20 s sensore NO_CONTACT: attive, media, zone e battito mostrato si fermano subito
        ic.registraLettura(140.0, "NO_CONTACT", oraMs = 20_000L)
        assertNull(ic.battitoCorrente)
        for (s in 21..50) {
            if (s == 35) ic.registraLettura(140.0, "UNRELIABLE", oraMs = s * 1000L)
            ic.passo(oraMs = s * 1000L, dtMs = 1000L)
        }
        assertEquals(attiveA20, ic.kcalAttive, 0.0001)
        assertEquals(zoneA20, ic.secondiPerZona)
        assertEquals(140, ic.battitoMedio)
        assertNull(ic.battitoCorrente)

        // Riprende quando torna valido a t=50 s
        ic.registraLettura(120.0, "ACCURACY_MEDIUM", oraMs = 50_000L)
        assertEquals(120, ic.battitoCorrente)
        for (s in 51..60) ic.passo(oraMs = s * 1000L, dtMs = 1000L)
        val attesoDopo = attiveA20 + Fisiologia.kcalAttiveMinuto(120, utente89)!! * (10.0 / 60.0)
        assertEquals(attesoDopo, ic.kcalAttive, 0.001)
        assertEquals(30L, ic.secondiPerZona.sum())
    }

    @Test fun campioniInPausaEsclusiDaMediaMaxZoneEAttive() {
        val ic = IntegratoreCalorie(utente)
        ic.registraBattito(115, oraMs = 0L, inPausa = false)
        for (s in 1..30) {
            if (s % 3 == 0) ic.registraBattito(115, oraMs = s * 1000L, inPausa = false)
            ic.passo(oraMs = s * 1000L, dtMs = 1000L, inPausa = false)
        }
        val attivePrimaPausa = ic.kcalAttive
        val zonePrimaPausa = ic.secondiPerZona
        val basePrimaPausa = ic.kcalBase

        // 60 s di pausa con campioni a 175 bpm: ignorati per media, max, zone e attive; la base corre
        for (s in 31..90) {
            ic.registraBattito(175, oraMs = s * 1000L, inPausa = true)
            ic.passo(oraMs = s * 1000L, dtMs = 1000L, inPausa = true)
        }
        assertEquals(115, ic.battitoMedio)
        assertEquals(115, ic.battitoMax)
        assertEquals(zonePrimaPausa, ic.secondiPerZona)
        assertEquals(attivePrimaPausa, ic.kcalAttive, 0.0001)
        assertEquals(basePrimaPausa + Fisiologia.kcalBaseMinuto(utente)!!, ic.kcalBase, 0.01)
    }

    @Test fun batchInRitardoACavalloDellaPausaEscludeSoloLaPausa() {
        val ic = IntegratoreCalorie(utente89)
        ic.registraBattito(110, oraMs = 0L)
        for (s in 1..30) ic.passo(oraMs = s * 1000L, dtMs = 1000L, inPausa = false)
        ic.impostaPausa(true, 30_000L)
        for (s in 31..90) ic.passo(oraMs = s * 1000L, dtMs = 1000L, inPausa = true)
        ic.impostaPausa(false, 90_000L)
        for (s in 91..100) ic.passo(oraMs = s * 1000L, dtMs = 1000L, inPausa = false)

        // Arriva un batch con campioni prima, durante (175 bpm!) e dopo la pausa
        ic.registraBattito(120, oraMs = 20_000L)
        ic.registraBattito(175, oraMs = 45_000L) // dentro pausa [30,90]: ignorato!
        ic.registraBattito(175, oraMs = 75_000L) // dentro pausa [30,90]: ignorato!
        ic.registraBattito(130, oraMs = 95_000L)

        // [0,20]=20s@110, [20,30]=10s@120, pausa [30,90]=0s, [90,95]=0s (oltre 60s da t=20s), [95,100]=5s@130 -> 35 s
        assertEquals(130, ic.battitoMax)
        assertEquals(35L, ic.secondiPerZona.sum())
        val atteso =
            Fisiologia.kcalAttiveMinuto(110, utente89)!! * (20.0 / 60.0) +
                Fisiologia.kcalAttiveMinuto(120, utente89)!! * (10.0 / 60.0) +
                Fisiologia.kcalAttiveMinuto(130, utente89)!! * (5.0 / 60.0)
        assertEquals(atteso, ic.kcalAttive, 0.001)
    }

    @Test fun mediaBattitoPesataSulTempo() {
        val ic = IntegratoreCalorie(utente)
        // 60 s a 100 bpm (campione ogni 4 s = 15 campioni)
        for (s in 0..59) {
            if (s % 4 == 0) ic.registraBattito(100, oraMs = s * 1000L)
            ic.passo(oraMs = (s + 1) * 1000L, dtMs = 1000L)
        }
        // 20 s a 160 bpm (campione ogni 1 s = 20 campioni -> media non pesata sarebbe 134, pesata sul tempo e' 115)
        for (s in 60..79) {
            ic.registraBattito(160, oraMs = s * 1000L)
            ic.passo(oraMs = (s + 1) * 1000L, dtMs = 1000L)
        }
        assertEquals(115, ic.battitoMedio)
        assertEquals(160, ic.battitoMax)
    }

    @Test fun paDa10GiorniESenzaStoricoIgnoraScheda() {
        val base = Profilo(eta = 35, pesoKg = 85.0, altezzaCm = 179.0, sesso = "M")
        // Senza storico: PA = 3 (anche se giorniSettimana della scheda fosse 6!)
        assertEquals(3, Fisiologia.paDaSessioni10Giorni(null))
        assertEquals(3, Fisiologia.paDaSessioni10Giorni(0))
        val vo2SenzaStorico = Fisiologia.vo2Jackson(base.copy(giorniSettimana = 6, sessioni10Giorni = null))!!
        val vo2ZeroStorico = Fisiologia.vo2Jackson(base.copy(giorniSettimana = 6, sessioni10Giorni = 0))!!
        assertEquals(vo2SenzaStorico, vo2ZeroStorico, 0.0001)

        // 5 allenamenti reali in 10 giorni -> 5/10*7 = 3,5/sett -> PA = 5 -> VO2 ~43,6
        assertEquals(5, Fisiologia.paDaSessioni10Giorni(5))
        val vo2Con5 = Fisiologia.vo2Jackson(base.copy(sessioni10Giorni = 5))!!
        assertEquals(43.6, vo2Con5, 0.05)
        assertTrue(vo2Con5 > vo2SenzaStorico)

        // Conteggio finestra 10 giorni
        val ora = 20L * 24 * 60 * 60 * 1000
        val giorno = 24L * 60 * 60 * 1000
        val tempi = listOf(ora - 12 * giorno, ora - 10 * giorno, ora - 3 * giorno, ora - 1 * giorno, ora + 1000)
        assertEquals(3, Fisiologia.sessioniUltimi10Giorni(tempi, ora))
    }

    @Test fun puntoZeroCalorieOrologioNonMangiaAvvioPulitoMaFiltraResiduo() {
        assertEquals(0.0, Fisiologia.puntoZeroOrologio(totaleGrezzo = 2.0, trascorsoSec = 10), 0.0001)
        assertEquals(37.0, Fisiologia.puntoZeroOrologio(totaleGrezzo = 37.0, trascorsoSec = 4), 0.0001)
    }
}
