package app.gymbuilder.wear

import java.util.Locale
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.FilterQuality
import androidx.compose.ui.graphics.asImageBitmap

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.util.Log
import android.content.Intent
import android.view.KeyEvent
import androidx.activity.ComponentActivity
import androidx.activity.OnBackPressedCallback
import androidx.activity.compose.setContent
import androidx.wear.compose.material.Switch
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.scrollBy
import androidx.compose.foundation.rememberScrollState
import androidx.compose.ui.input.pointer.pointerInput
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.VerticalPager
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.basicMarquee
import androidx.compose.foundation.clickable
import androidx.compose.foundation.focusable
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.input.rotary.onRotaryScrollEvent
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.ContextCompat
import androidx.lifecycle.lifecycleScope
import androidx.wear.ambient.AmbientLifecycleObserver
import androidx.compose.runtime.produceState
import androidx.wear.compose.foundation.lazy.AutoCenteringParams
import androidx.wear.compose.foundation.lazy.ScalingLazyColumn
import androidx.wear.compose.foundation.lazy.rememberScalingLazyListState
import androidx.wear.compose.material.MaterialTheme
import androidx.wear.compose.material.PositionIndicator
import androidx.wear.compose.material.Scaffold
import androidx.wear.compose.material.Text
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch
import kotlinx.coroutines.withTimeoutOrNull

class MainActivity : ComponentActivity() {
    private lateinit var archivio: Archivio
    private lateinit var osservatoreAmbiente: AmbientLifecycleObserver
    private var inSecondoPiano = false
    private val permessi = registerForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { risultati ->
        if (risultati.values.any { it }) {
            Sessione.riprovaSensori()
            CalorieGiorno.assicuraRegistrazioneAsincrona(this, "permessi")
            if (lifecycle.currentState.isAtLeast(androidx.lifecycle.Lifecycle.State.STARTED) &&
                Sessione.stato.value == null && haPermessoSensori()
            ) {
                Preparazione.accendi(this)
            }
        }
    }

    /** Schermo sempre acceso: abbassando il polso l'app resta sui dati, attenuata (F1, 11/12). */
    private val ambiente = object : AmbientLifecycleObserver.AmbientLifecycleCallback {
        override fun onEnterAmbient(ambientDetails: AmbientLifecycleObserver.AmbientDetails) {
            // Batteria (11/12): senza allenamento in corso non resta sullo schermo attenuato,
            // torna al quadrante come le altre app.
            if (Sessione.stato.value == null) { Sessione.annullaConto(); moveTaskToBack(true); return }
            Ambiente.protezioneSchermo.value = ambientDetails.burnInProtectionRequired
            Ambiente.attivo.value = true
        }
        override fun onExitAmbient() { Ambiente.attivo.value = false }
        override fun onUpdateAmbient() { Ambiente.battito.value = Ambiente.battito.value + 1 }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        archivio = Archivio(this)
        osservatoreAmbiente = AmbientLifecycleObserver(this, ambiente)
        lifecycle.addObserver(osservatoreAmbiente)
        sincronizzaAmbiente()
        Sessione.allenamentoRicevuto.value = archivio.allenamento()
        Sessione.arrivati.value = archivio.arrivati()
        Sessione.pagine.value = archivio.pagine
        Sessione.schede.value = archivio.schede()
        Versione.inizializza(this)
        if (savedInstanceState == null) Versione.aperture.value += 1
        lifecycleScope.launch { Versione.controllaServer(this@MainActivity) }
        chiediPermessi()
        // 16/12: ascolto passivo CALORIES_DAILY rimesso come prima (spegnerlo all'avvio rallentava l'aggancio del battito).
        CalorieGiorno.assicuraRegistrazioneAsincrona(this, "avvio")
        avviaDaIntent(intent)
        // API 36 consegna BACK tramite OnBackInvoked, non dispatchKeyEvent.
        // Registrato prima di Compose: i menu mantengono la loro precedenza fuori allenamento.
        val indietroAllenamento = object : OnBackPressedCallback(false) {
            override fun handleOnBackPressed() {
                eseguiTastoAllenamento()
            }
        }
        onBackPressedDispatcher.addCallback(this, indietroAllenamento)
        lifecycleScope.launch {
            combine(Sessione.stato, Sessione.riepilogo) { s, riepilogo ->
                tastoAllenamentoAbilitato(s, riepilogo != null)
            }.collect { indietroAllenamento.isEnabled = it }
        }
        lifecycleScope.launch {
            // Allenamento arrivato mentre l'app era chiusa, e risultati rimasti in coda.
            Telefono.leggiAllenamento(this@MainActivity)?.let { json ->
                if (json != archivio.allenamentoJson && runCatching { Allenamento.daJson(json) }.isSuccess) {
                    archivio.allenamentoJson = json
                    Sessione.allenamentoRicevuto.value = Allenamento.daJson(json)
                }
            }
            Telefono.leggi(this@MainActivity, Schede.PERCORSO)?.let { json ->
                if (json != archivio.schedeJson) { archivio.schedeJson = json; Sessione.schede.value = Schede.daJson(json) }
            }
            Telefono.consegna(this@MainActivity)
            Versione.controlla(this@MainActivity)
        }
        setContent {
            MaterialTheme {
                App(archivio) {
                    if (!inSecondoPiano && Sessione.stato.value == null && haPermessoSensori()) {
                        Preparazione.accendi(this)
                    }
                }
            }
        }
    }

    override fun onStart() {
        super.onStart()
        inSecondoPiano = false
        sincronizzaAmbiente()
        // 12/12: annulla eventuale grazia 8 s e mantiene o accende il pre-aggancio del battito.
        Preparazione.suActivityAvviata(this, haPermessoSensori())
    }

    override fun onStop() {
        inSecondoPiano = true
        if (!isChangingConfigurations) Sessione.annullaConto()
        // 12/12: in secondo piano (polso abbassato / Home) spegne dopo 8 s di grazia; su finish subito.
        Preparazione.suActivityFermata(uscita = isFinishing && !isChangingConfigurations)
        super.onStop()
    }

    override fun onResume() {
        super.onResume()
        sincronizzaAmbiente()
        lifecycleScope.launch { Versione.controlla(this@MainActivity) }
        if (Sessione.stato.value != null && haPermessoSensori()) Sessione.riprovaSensori()
    }

    override fun onDestroy() {
        if (!isChangingConfigurations) {
            Ambiente.attivo.value = false
        }
        super.onDestroy()
    }

    /** Riallinea il singleton Ambiente allo stato reale dell'Activity (evita blocco in ambient dopo ricreazione). */
    private fun sincronizzaAmbiente() {
        val inAmbient = ::osservatoreAmbiente.isInitialized && osservatoreAmbiente.isAmbient
        if (Ambiente.attivo.value != inAmbient) {
            Ambiente.attivo.value = inAmbient
        }
    }

    private fun haPermessoSensori(): Boolean = Preparazione.haPermessoSensori(this)

    private fun chiediPermessi() {
        val voluti = buildList {
            add(Manifest.permission.BODY_SENSORS)
            add(Manifest.permission.ACTIVITY_RECOGNITION)
            if (Build.VERSION.SDK_INT >= 33) add(Manifest.permission.POST_NOTIFICATIONS)
            if (Build.VERSION.SDK_INT >= 36) add("android.permission.health.READ_HEART_RATE")
        }.filter { ContextCompat.checkSelfPermission(this, it) != PackageManager.PERMISSION_GRANTED }
        if (voluti.isNotEmpty()) permessi.launch(voluti.toTypedArray())
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (intent.action == Intent.ACTION_MAIN) {
            Versione.aperture.value += 1
            lifecycleScope.launch { Versione.controllaServer(this@MainActivity) }
        }
        sincronizzaAmbiente()
        avviaDaIntent(intent)
    }

    /**
     * Il telefono ha premuto "Avvia sull'orologio": apre l'app con gymbuilder://avvia/<id>. La scheda arriva
     * col Data Layer (a volte un attimo dopo): si aspetta fino a 8 s, poi si avvia dal primo piano (cosi'
     * Android permette il servizio dei sensori). Se un allenamento e' gia' in corso si mostra quello.
     */
    private fun avviaDaIntent(i: Intent?) {
        val uri = i?.data ?: return
        if (uri.scheme == "gymbuilder" && uri.host == "oggi") {
            i.data = null
            if (Sessione.stato.value == null) Sessione.oggiAperto.value = true
            return
        }
        if (uri.scheme != "gymbuilder" || uri.host != "avvia") return
        val id = uri.lastPathSegment ?: return
        i.data = null
        if (Sessione.stato.value != null || Sessione.contoAvvio.value != null) return
        if (Versione.isIndietro(this)) return
        lifecycleScope.launch {
            Versione.controlla(this@MainActivity)
            if (!Versione.puoAvviare(
                    protocolloTelefono = Versione.telefonoSalvato(this@MainActivity),
                    allenamentoInCorso = Sessione.stato.value != null,
                ) || Versione.daAggiornare.value
            ) {
                return@launch
            }
            repeat(32) {
                if (Versione.daAggiornare.value) return@launch
                val json = archivio.allenamentoJson?.takeIf { j -> runCatching { Allenamento.daJson(j).id }.getOrNull() == id }
                    ?: Telefono.leggiAllenamento(this@MainActivity)?.takeIf { j -> runCatching { Allenamento.daJson(j).id }.getOrNull() == id }
                if (json != null) {
                    archivio.allenamentoJson = json
                    val a = Allenamento.daJson(json)
                    Sessione.allenamentoRicevuto.value = a
                    if (!inSecondoPiano && !isFinishing && !isDestroyed && Sessione.stato.value == null && !Versione.daAggiornare.value) {
                        Sessione.chiediAvvio(a, json)
                    }
                    return@launch
                }
                delay(250)
            }
            Log.w("GymBuilderWear", "Avvio dal telefono: scheda $id non arrivata")
        }
    }

    /**
     * Tasti fisici (richiesta utente 11/12: mani bagnate, touch che non va): durante l'allenamento
     * il tasto laterale (Indietro del Galaxy Watch, o i tasti STEM di altri orologi) = "Serie fatta";
     * nel recupero = salta il recupero; in pausa = riprendi. Fuori dall'allenamento fa il suo lavoro normale.
     */
    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        val k = event.keyCode
        // BACK passa esclusivamente dal dispatcher: una pressione, un solo comando.
        val tasto = k == KeyEvent.KEYCODE_STEM_1 || k == KeyEvent.KEYCODE_STEM_2 || k == KeyEvent.KEYCODE_STEM_3
        if (tasto && tastoAllenamentoAbilitato(Sessione.stato.value, Sessione.riepilogo.value != null)) {
            if (event.action == KeyEvent.ACTION_UP && event.repeatCount == 0) {
                eseguiTastoAllenamento()
            }
            return true
        }
        return super.dispatchKeyEvent(event)
    }

    private fun eseguiTastoAllenamento() {
        val s = Sessione.stato.value ?: return
        if (!tastoAllenamentoAbilitato(s, Sessione.riepilogo.value != null)) return
        val torna = Sessione.indietro
        if (torna != null) torna() else Sessione.comando(azioneRapida(s))
    }
}

internal fun tastoAllenamentoAbilitato(s: Stato?, haRiepilogo: Boolean): Boolean =
    s != null && !haRiepilogo && s.fase in setOf(Fase.ESERCIZIO, Fase.RECUPERO, Fase.RISCALDAMENTO, Fase.RIPOSO)

/** Doppio tocco / tasto laterale: in pausa riprende, nel recupero lo salta, altrimenti "Serie fatta". */
fun azioneRapida(s: Stato): Comando = when {
    s.inPausa -> Comando.Riprendi
    s.fase == Fase.RECUPERO -> Comando.SaltaRecupero
    else -> Comando.SerieFatta
}

@Composable
private fun App(archivio: Archivio, onPronto: () -> Unit = {}) {
    var avvio by remember { mutableStateOf(true) }
    // Schermata d'avvio solo se non c'e' gia' un allenamento in corso.
    LaunchedEffect(Unit) {
        if (Sessione.stato.value != null) avvio = false else {
            delay(1200)
            withTimeoutOrNull(4500) { Versione.controllato.first { it } }
            avvio = false
        }
    }
    val stato by Sessione.stato.collectAsState()
    val conto by Sessione.contoAvvio.collectAsState()
    val riepilogo by Sessione.riepilogo.collectAsState()
    val oggiAperto by Sessione.oggiAperto.collectAsState()
    val daAggiornare by Versione.daAggiornare.collectAsState()
    LaunchedEffect(daAggiornare, stato) {
        if (daAggiornare && stato == null && Sessione.contoAvvio.value != null) {
            Sessione.annullaConto()
        }
    }
    LaunchedEffect(stato == null, conto != null, daAggiornare) {
        if (stato == null && !daAggiornare) onPronto()
    }
    val attenuato by Ambiente.attivo.collectAsState()
    val tick by Ambiente.battito.collectAsState()
    // In modalita' attenuata lo stato si ridisegna di rado (vedi Ambiente.daAggiornare).
    val lento by produceState<Stato?>(null, attenuato) {
        var quando = 0L
        Sessione.stato.collect { n ->
            val ora = System.currentTimeMillis()
            if (n == null) { value = null; return@collect }
            if (Ambiente.daAggiornare(value, n, ora - quando)) { value = n; quando = ora }
        }
    }
    Box(Modifier.fillMaxSize().background(G.grafite)) {
        when {
            attenuato && stato != null && lento != null -> {
                val sposta = if (Ambiente.protezioneSchermo.value) (((tick % 5) - 2) * 2).toInt() else 0
                SchermoAmbiente(lento!!, sposta)
            }
            attenuato && stato == null -> Box(Modifier.fillMaxSize().background(androidx.compose.ui.graphics.Color.Black)) {
                Text("GYMBUILDER", style = G.numero(spFisso(22f), androidx.compose.ui.graphics.Color(0xFF7A7A7A)), modifier = Modifier.align(Alignment.Center))
            }
            stato != null -> Allenando(stato!!, archivio)
            riepilogo != null -> SchermataRiepilogo(riepilogo!!, archivio) { Sessione.riepilogo.value = null }
            oggiAperto -> SchermataOggi(archivio) { Sessione.oggiAperto.value = false }
            daAggiornare -> SchermataAggiornamento()
            avvio && conto == null -> Avvio()
            else -> Inizio(archivio)
        }
        val c = conto
        if (!attenuato && stato == null && !daAggiornare && c != null) {
            val ctx = androidx.compose.ui.platform.LocalContext.current
            SchermataContoAvvio(
                conto = c,
                archivio = archivio,
                onAnnulla = { Sessione.annullaConto() },
                onParti = { Sessione.completaConto(ctx, archivio, it.idRichiesta) },
            )
        }
    }
}

@Composable
private fun Avvio() {
    BoxWithConstraints(Modifier.fillMaxSize()) {
        val W = maxWidth.value
        Column(
            Modifier.fillMaxSize().padding(horizontal = (W * 0.10f).dp),
            verticalArrangement = Arrangement.Center,
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            ScrittaGymBuilder(G.numero(spFisso((W * 0.13f).coerceIn(22f, 30f))))
            Text("sull'orologio", style = G.etichetta(spFisso((W * 0.055f).coerceIn(10f, 12.5f))), maxLines = 1)
        }
    }
}

/**
 * Aggiornamento obbligatorio sull'orologio (13/12/2026): sostituisce la home quando il telefono
 * ha una versione piu' nuova. Adattata a schermi tondi 384 px e 454 px con testi interi.
 */
@Composable
private fun SchermataAggiornamento() {
    val ctx = androidx.compose.ui.platform.LocalContext.current
    val aperture by Versione.aperture.collectAsState()
    val ciclo = androidx.lifecycle.compose.LocalLifecycleOwner.current
    LaunchedEffect(aperture) {
        delay(1200)
        Versione.apriPlayUnaVolta(ctx, ciclo.lifecycle.currentState.isAtLeast(androidx.lifecycle.Lifecycle.State.RESUMED))
    }
    BoxWithConstraints(Modifier.fillMaxSize().background(G.grafite)) {
        val W = maxWidth.value
        Column(
            Modifier
                .fillMaxSize()
                .padding(horizontal = (W * 0.12f).dp, vertical = (W * 0.12f).dp),
            verticalArrangement = Arrangement.spacedBy((W * 0.045f).dp, Alignment.CenterVertically),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            ScrittaGymBuilder(G.etichetta(spFisso((W * 0.055f).coerceIn(10f, 12.5f))))
            Text(
                "AGGIORNAMENTO",
                style = G.numero(spFisso((W * 0.105f).coerceIn(19f, 25f)), G.oro),
                textAlign = TextAlign.Center,
                maxLines = 1,
            )
            Text(
                "Aggiorna dal Play Store per continuare",
                style = G.etichetta(spFisso((W * 0.060f).coerceIn(11f, 13f)), G.testo),
                textAlign = TextAlign.Center,
                lineHeight = spFisso((W * 0.075f).coerceIn(13.5f, 16f)),
                maxLines = 3,
            )
            PulsanteOro(
                testo = "Aggiorna",
                modifier = Modifier.widthIn(min = (W * 0.60f).dp).heightIn(min = 44.dp),
                dimensioneTesto = (W * 0.085f).coerceIn(15f, 18f),
            ) { Versione.apriPlay(ctx) }
        }
    }
}

/**
 * Schermata iniziale (richiesta utente 11/12): a destra l'elenco delle schede mandate dal telefono
 * (Push, Pull, Gambe...): si tocca una scheda, si vede cosa contiene e si avvia. Scorrendo da sinistra
 * a destra: le impostazioni (vibrazione e suono). Le schede si creano e si cambiano solo sul telefono.
 */
@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun Inizio(archivio: Archivio) {
    val orizzontale = rememberPagerState(initialPage = 1) { 3 }
    HorizontalPager(state = orizzontale, modifier = Modifier.fillMaxSize()) { p ->
        when (p) {
            0 -> Impostazioni(archivio)
            1 -> ElencoSchede(archivio)
            else -> PaginaMusica(attiva = orizzontale.currentPage == 2)
        }
    }
}

/** Voce di lista che si adatta al testo e a font_scale senza tagliarlo (a differenza del Chip fisso a 52 dp). */
@Composable
private fun VoceLista(
    titolo: String,
    sottotitolo: String,
    fondo: Color,
    onClick: () -> Unit,
) {
    Column(
        Modifier
            .fillMaxWidth()
            .heightIn(min = 50.dp)
            .clip(RoundedCornerShape(22.dp))
            .background(fondo)
            .clickable(onClick = onClick)
            .padding(horizontal = 14.dp, vertical = 9.dp),
        verticalArrangement = Arrangement.Center,
    ) {
        Text(titolo.uppercase(Locale.ITALIAN), style = G.etichetta(spLimitato(14f, 1.15f), G.testo), maxLines = 2, overflow = TextOverflow.Ellipsis)
        if (sottotitolo.isNotBlank()) {
            Text(sottotitolo, style = G.etichetta(spLimitato(11f, 1.15f)), maxLines = 2, overflow = TextOverflow.Ellipsis)
        }
    }
}

/** Voce con interruttore che lascia andare a capo la descrizione anche a font_scale 1.3. */
@Composable
private fun VoceInterruttore(
    titolo: String,
    sottotitolo: String,
    acceso: Boolean,
    abilitato: Boolean = true,
    onCambia: (Boolean) -> Unit,
) {
    val fondo = if (acceso) G.riquadro2 else G.riquadro
    Row(
        Modifier
            .fillMaxWidth()
            .heightIn(min = 50.dp)
            .clip(RoundedCornerShape(22.dp))
            .background(fondo)
            .clickable(enabled = abilitato) { onCambia(!acceso) }
            .padding(horizontal = 14.dp, vertical = 9.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        Column(Modifier.weight(1f)) {
            Text(
                titolo,
                style = G.etichetta(spLimitato(14f, 1.15f), if (abilitato) G.testo else G.testoTenue),
                maxLines = 2, overflow = TextOverflow.Ellipsis,
            )
            Text(
                sottotitolo,
                style = G.etichetta(spLimitato(11f, 1.15f)),
                maxLines = 2, overflow = TextOverflow.Ellipsis,
            )
        }
        Switch(checked = acceso, enabled = abilitato, colors = coloriInterruttore())
    }
}

@Composable
private fun ElencoSchede(archivio: Archivio) {
    var scelta by remember { mutableStateOf<Scheda?>(null) }
    val sc = scelta
    val schede by Sessione.schede.collectAsState()
    val ricevuto by Sessione.allenamentoRicevuto.collectAsState()
    val arrivatiOra by Sessione.arrivati.collectAsState()
    val libero by archivio.liberoFlusso.collectAsState()
    val conf = androidx.compose.ui.platform.LocalConfiguration.current
    val scala = androidx.compose.ui.platform.LocalDensity.current.fontScale.coerceAtLeast(1f)
    val stretto = (conf.screenWidthDp / scala).toInt() < ConfigLibero.SOGLIA_STRETTO_DP
    val coda = remember(arrivatiOra) { archivio.daConsegnare().size }
    // L'ultimo allenamento mandato con "Manda all'orologio" compare in cima se non e' gia' tra le schede.
    val tutte = remember(schede, ricevuto) { Schede.elenco(ricevuto, archivio.allenamentoJson, schede) }
    var pagina by remember { mutableStateOf("") }
    val profilo = tutte.firstOrNull()?.allenamento?.profilo ?: ricevuto?.profilo ?: Profilo()
    if (sc != null) { DettaglioScheda(sc, archivio) { scelta = null }; return }
    if (pagina == "Personalizzato") { ImpostaLibero(archivio, profilo) { pagina = "" }; return }
    if (pagina == "Tabata") { ImpostaStandard(archivio, pagina, profilo) { pagina = "" }; return }
    if (pagina in Crossfit.nomi) { ImpostaMinuti(archivio, pagina, profilo) { pagina = "" }; return }
    if (pagina in ConfigCardio.nomi) { ImpostaCardio(archivio, pagina, profilo) { pagina = "" }; return }
    if (pagina == "schede") androidx.activity.compose.BackHandler { pagina = "" }
    val listaStato = rememberScalingLazyListState(initialCenterItemIndex = 1)
    Scaffold(if (pagina == "schede") Modifier.scorriIndietro { pagina = "" } else Modifier, positionIndicator = { PositionIndicator(scalingLazyListState = listaStato) }) {
        ScalingLazyColumn(
            Modifier.fillMaxSize(),
            contentPadding = margineLista(),
            state = listaStato,
            autoCentering = AutoCenteringParams(itemIndex = 1),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            item { ScrittaGymBuilder(G.numero(spLimitato(20f, 1.12f))) }
            if (pagina == "schede") {
                item { Text("LA MIA SCHEDA", style = G.etichetta(12.sp, G.oro)) }
                items(tutte.size) { i ->
                    val a = tutte[i].allenamento
                    VoceLista(a.titolo, "${a.esercizi.size} es. \u00b7 ${a.esercizi.sumOf { it.serie }} serie", G.riquadro) { scelta = tutte[i] }
                }
                if (tutte.isEmpty()) item { Text("Sul telefono: Orologio \u2192 Manda la settimana", style = G.etichetta(12.sp), textAlign = TextAlign.Center) }
                item { PulsanteScuro("Indietro", modifier = Modifier.fillMaxWidth().height(48.dp)) { pagina = "" } }
            } else {
                item { VoceLista("LA MIA SCHEDA", if (tutte.isEmpty()) "Nessuna: sul telefono Orologio \u2192 Manda la settimana" else if (tutte.size == 1) "1 scheda" else "${tutte.size} schede", G.riquadro) { pagina = "schede" } }
                item { VoceLista("Libero", "Serie al tuo ritmo", G.riquadro2) {
                    val a = ConfigStandard.libero(profilo)
                    Sessione.chiediAvvio(a, a.aJson())
                } }
                item { VoceLista("Personalizzato", libero.riassunto(stretto), G.riquadro2) { pagina = "Personalizzato" } }
                item { VoceLista("Tabata", archivio.standard("Tabata").sottotitolo(), G.riquadro2) { pagina = "Tabata" } }
                Crossfit.nomi.forEach { nome ->
                    item { VoceLista(nome, Crossfit.sottotitolo(nome, archivio.minutiCrossfit(nome)), G.riquadro2) { pagina = nome } }
                }
                ConfigCardio.nomi.forEach { (id, nome) ->
                    item { VoceLista(nome, "Tempo, calorie, distanza, intervalli", G.riquadro2) { pagina = id } }
                }
            }
            item { Text("‹ impostazioni · musica ›", style = G.etichetta(spLimitato(10f, 1.15f)), maxLines = 1) }
            if (coda > 0) item {
                val etCoda = if (coda == 1) "1 risultato in attesa del telefono" else "$coda risultati in attesa del telefono"
                Text(etCoda, style = G.etichetta(spLimitato(10f, 1.15f), G.oro), textAlign = TextAlign.Center, modifier = Modifier.padding(horizontal = 10.dp))
            }
        }
    }
}

@Composable
private fun DettaglioScheda(sc: Scheda, archivio: Archivio, onIndietro: () -> Unit) {
    val ctx = androidx.compose.ui.platform.LocalContext.current
    val a = sc.allenamento
    androidx.activity.compose.BackHandler(onBack = onIndietro)
    val listaStato = rememberScalingLazyListState(initialCenterItemIndex = 1)
    Scaffold(Modifier.scorriIndietro(onIndietro), positionIndicator = { PositionIndicator(scalingLazyListState = listaStato) }) {
        ScalingLazyColumn(
            Modifier.fillMaxSize(),
            contentPadding = margineLista(),
            state = listaStato,
            autoCentering = AutoCenteringParams(itemIndex = 1),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            item { Text(a.titolo.uppercase(), style = G.numero(spLimitato(20f, 1.12f), G.oro), textAlign = TextAlign.Center, maxLines = 2, overflow = TextOverflow.Ellipsis, modifier = Modifier.padding(horizontal = 8.dp)) }
            item { BattitoPrima() }
            item { PulsanteOro("Avvia") { Sessione.chiediAvvio(a, sc.json, salvaArchivio = true) } }
            items(a.esercizi.size) { i ->
                val e = a.esercizi[i]
                Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp)).background(G.riquadro).padding(horizontal = 12.dp, vertical = 6.dp)) {
                    Text(e.nome, style = G.etichetta(spLimitato(13f, 1.15f), G.testo), maxLines = 2, overflow = TextOverflow.Ellipsis)
                    Text(
                        if (e.lavoroSec > 0) {
                            listOf("${e.serie} giri", "${e.lavoroSec}s/${e.recuperoSec}s", e.carico).filter { it.isNotBlank() }.joinToString(" · ")
                        } else {
                            listOf("${e.serie} serie", e.ripetizioni, e.carico).filter { it.isNotBlank() }.joinToString(" · ")
                        },
                        style = G.etichetta(spLimitato(11f, 1.15f)), maxLines = 2, overflow = TextOverflow.Ellipsis,
                    )
                }
            }
            item { PulsanteScuro("Indietro", piccolo = true) { onIndietro() } }
        }
    }
}

@Composable
private fun coloriInterruttore() = androidx.wear.compose.material.SwitchDefaults.colors(
    checkedThumbColor = G.oro, checkedTrackColor = G.oro.copy(alpha = 0.45f),
    uncheckedThumbColor = G.testoTenue, uncheckedTrackColor = G.riquadro2,
)

/** Riga "nome  −  valore  +" per le impostazioni. */
@Composable
private fun Regola(nome: String, valore: String, meno: () -> Unit, piu: () -> Unit) {
    val stretto = androidx.compose.ui.platform.LocalConfiguration.current.screenWidthDp < ConfigLibero.SOGLIA_STRETTO_DP
    val lato = if (stretto) 34.dp else 38.dp
    Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(16.dp)).background(G.riquadro).padding(horizontal = 6.dp, vertical = 4.dp),
        verticalAlignment = Alignment.CenterVertically) {
        Box(Modifier.size(lato).clip(CircleShape).background(G.riquadro2).clickable(onClick = meno), contentAlignment = Alignment.Center) {
            Text("−", style = G.numero(spFisso(20f), G.oro))
        }
        Column(Modifier.weight(1f).padding(horizontal = 4.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            Text(nome, style = G.etichetta(spLimitato(10.5f, 1.12f)), maxLines = 2, overflow = TextOverflow.Ellipsis, textAlign = TextAlign.Center)
            Text(valore, style = G.numero(spLimitato(20f, 1.12f)), maxLines = 1)
        }
        Box(Modifier.size(lato).clip(CircleShape).background(G.riquadro2).clickable(onClick = piu), contentAlignment = Alignment.Center) {
            Text("+", style = G.numero(spFisso(20f), G.oro))
        }
    }
}

/** Impostazioni dell'allenamento libero (richiesta utente 11/12). */
@Composable
private fun ImpostaLibero(archivio: Archivio, profilo: Profilo? = null, onFatto: () -> Unit) {
    val c by archivio.liberoFlusso.collectAsState()
    val liberiSalvati by archivio.liberiSalvatiFlusso.collectAsState()
    var salvato by remember { mutableStateOf(false) }
    fun cambia(n: ConfigLibero) { archivio.libero = n; salvato = false }
    androidx.activity.compose.BackHandler(onBack = onFatto)
    val listaStato = rememberScalingLazyListState(initialCenterItemIndex = 1)
    Scaffold(Modifier.scorriIndietro(onFatto), positionIndicator = { PositionIndicator(scalingLazyListState = listaStato) }) {
        ScalingLazyColumn(
            Modifier.fillMaxSize(),
            contentPadding = margineLista(),
            state = listaStato,
            autoCentering = AutoCenteringParams(itemIndex = 1),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            item { Text("IMPOSTA PERSONALIZZATO", style = G.numero(spLimitato(18f, 1.12f), G.oro), textAlign = TextAlign.Center, maxLines = 2) }
            if (profilo != null) item { PulsanteOro("VIA", modifier = Modifier.fillMaxWidth().height(56.dp), dimensioneTesto = 22f) {
                val a = c.allenamento(profilo)
                Sessione.chiediAvvio(a, a.aJson())
            } }
            item { Regola("Lavoro", if (c.lavoroSec == 0) "\u2014" else "${c.lavoroSec}s",
                { cambia(c.conLavoro(c.lavoroSec - 5)) }, { cambia(c.conLavoro(c.lavoroSec + 5)) }) }
            item { Regola("Esercizi", "${c.serie.size}", { cambia(c.conEsercizi(c.serie.size - 1)) }, { cambia(c.conEsercizi(c.serie.size + 1)) }) }
            item {
                val tutte = c.serie.distinct().singleOrNull()
                Regola("Serie (tutti)", tutte?.toString() ?: "varie",
                    { cambia(c.conSerieTutti((tutte ?: c.serie.max()) - 1)) }, { cambia(c.conSerieTutti((tutte ?: c.serie.min()) + 1)) })
            }
            item {
                Regola("Recupero", ConfigLibero.tempo(c.recuperoSec),
                    { cambia(c.conRecupero(c.recuperoSec - ConfigLibero.PASSO_RECUPERO)) }, { cambia(c.conRecupero(c.recuperoSec + ConfigLibero.PASSO_RECUPERO)) })
            }
            items(c.serie.size) { i ->
                Regola("Es. ${i + 1} · serie", "${c.serie[i]}", { cambia(c.conSerie(i, c.serie[i] - 1)) }, { cambia(c.conSerie(i, c.serie[i] + 1)) })
            }
            item {
                Text("Tra un esercizio e l'altro: riposo col tempo che scorre. Doppio tocco o tasto per il prossimo.",
                    style = G.etichetta(spLimitato(11f, 1.15f)), textAlign = TextAlign.Center, modifier = Modifier.padding(horizontal = 8.dp))
            }
            item {
                PulsanteScuro(if (salvato) "✓ Salvato" else "Salva come nuovo", piccolo = true) {
                    archivio.liberiSalvati = liberiSalvati + c.copy(nome = "Libero ${liberiSalvati.size + 1}")
                    salvato = true
                }
            }
            items(liberiSalvati.size) { i ->
                val salvata = liberiSalvati[i]
                VoceLista(salvata.nome, salvata.riassunto(), G.riquadro2) { cambia(salvata) }
            }
            if (liberiSalvati.isNotEmpty()) item {
                Text("Toglie l'ultimo salvato", style = G.etichetta(spLimitato(11f, 1.15f), G.errore),
                    modifier = Modifier.clip(CircleShape).clickable { archivio.liberiSalvati = liberiSalvati.dropLast(1); salvato = false }.padding(8.dp))
            }
            item { PulsanteOro("Fatto", modifier = Modifier.fillMaxWidth().height(48.dp), piccolo = true) { onFatto() } }
        }
    }
}

@Composable
private fun ImpostaStandard(archivio: Archivio, nome: String, profilo: Profilo, onIndietro: () -> Unit) {
    var c by remember(nome) { mutableStateOf(archivio.standard(nome)) }
    fun cambia(n: ConfigStandard) { c = n.normalizzata(); archivio.salvaStandard(nome, c) }
    androidx.activity.compose.BackHandler(onBack = onIndietro)
    val lista = rememberScalingLazyListState(initialCenterItemIndex = 1)
    Scaffold(Modifier.scorriIndietro(onIndietro), positionIndicator = { PositionIndicator(scalingLazyListState = lista) }) {
        ScalingLazyColumn(Modifier.fillMaxSize(), state = lista, contentPadding = margineLista(), autoCentering = AutoCenteringParams(itemIndex = 1)) {
            item { Text("IMPOSTA ${nome.uppercase()}", style = G.numero(spLimitato(20f, 1.12f), G.oro)) }
            item { Regola("Lavoro", "${c.lavoroSec}s", { cambia(c.copy(lavoroSec = c.lavoroSec - 5)) }, { cambia(c.copy(lavoroSec = c.lavoroSec + 5)) }) }
            item { Regola("Recupero", "${c.recuperoSec}s", { cambia(c.copy(recuperoSec = c.recuperoSec - 5)) }, { cambia(c.copy(recuperoSec = c.recuperoSec + 5)) }) }
            item { Regola("Giri", "${c.giri}", { cambia(c.copy(giri = c.giri - 1)) }, { cambia(c.copy(giri = c.giri + 1)) }) }
            item { PulsanteOro("VIA", modifier = Modifier.fillMaxWidth().height(56.dp), dimensioneTesto = 22f) { val a = c.allenamento(nome, profilo); Sessione.chiediAvvio(a, a.aJson()) } }
            item { PulsanteScuro("Indietro", modifier = Modifier.fillMaxWidth().height(48.dp), piccolo = true, onClick = onIndietro) }
        }
    }
}

@Composable
private fun ImpostaMinuti(archivio: Archivio, nome: String, profilo: Profilo, onIndietro: () -> Unit) {
    var m by remember(nome) { mutableStateOf(archivio.minutiCrossfit(nome)) }
    fun cambia(n: Int) { m = Crossfit.normalizza(n); archivio.salvaMinutiCrossfit(nome, m) }
    androidx.activity.compose.BackHandler(onBack = onIndietro)
    val lista = rememberScalingLazyListState(initialCenterItemIndex = 1)
    Scaffold(Modifier.scorriIndietro(onIndietro), positionIndicator = { PositionIndicator(scalingLazyListState = lista) }) {
        ScalingLazyColumn(Modifier.fillMaxSize(), state = lista, contentPadding = margineLista(), autoCentering = AutoCenteringParams(itemIndex = 1)) {
            item { Text("IMPOSTA ${nome.uppercase()}", style = G.numero(spLimitato(20f, 1.12f), G.oro)) }
            item { Regola("Minuti", "$m", { cambia(m - 1) }, { cambia(m + 1) }) }
            item { PulsanteOro("VIA", modifier = Modifier.fillMaxWidth().height(56.dp), dimensioneTesto = 22f) { val a = Crossfit.allenamento(nome, m, profilo); Sessione.chiediAvvio(a, a.aJson()) } }
            item { PulsanteScuro("Indietro", modifier = Modifier.fillMaxWidth().height(48.dp), piccolo = true, onClick = onIndietro) }
        }
    }
}

@Composable
private fun Impostazioni(archivio: Archivio) {
    var vib by remember { mutableStateOf(archivio.vibrazione) }
    var suono by remember { mutableStateOf(archivio.suono) }
    var conto by remember { mutableStateOf(archivio.contoAllaRovescia) }
    var avvisoSerie by remember { mutableStateOf(archivio.avvisoSerie) }
    val listaStato = rememberScalingLazyListState(initialCenterItemIndex = 1)
    Scaffold(positionIndicator = { PositionIndicator(scalingLazyListState = listaStato) }) {
        ScalingLazyColumn(
            Modifier.fillMaxSize(),
            contentPadding = margineLista(),
            state = listaStato,
            autoCentering = AutoCenteringParams(itemIndex = 1),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            item { Text("IMPOSTAZIONI", style = G.numero(spLimitato(20f, 1.12f), G.oro), maxLines = 1) }
            item {
                VoceInterruttore(
                    titolo = "Vibrazione",
                    sottotitolo = if (vib) "accesa" else "spenta",
                    acceso = vib,
                    onCambia = { vib = it; archivio.vibrazione = it },
                )
            }
            item {
                VoceInterruttore(
                    titolo = "Suono",
                    sottotitolo = if (suono) "acceso" else "spento",
                    acceso = suono,
                    onCambia = { suono = it; archivio.suono = it },
                )
            }
            item {
                VoceInterruttore(
                    titolo = "Avviso 3-2-1",
                    sottotitolo = "ultimi secondi del recupero",
                    acceso = conto && vib,
                    abilitato = vib,
                    onCambia = { conto = it; archivio.contoAllaRovescia = it },
                )
            }
            item {
                VoceInterruttore(
                    titolo = "Avviso serie",
                    sottotitolo = "se dimentichi il recupero",
                    acceso = avvisoSerie,
                    onCambia = { avvisoSerie = it; archivio.avvisoSerie = it },
                )
            }
            item {
                Text(
                    "Pagine, riquadri e schede si cambiano nell'app GymBuilder del telefono.",
                    style = G.etichetta(spLimitato(11f, 1.15f)), textAlign = TextAlign.Center, modifier = Modifier.padding(horizontal = 8.dp),
                )
            }
        }
    }
}

/**
 * Durante l'allenamento (richiesta utente 11/12): in orizzontale [comandi | dati | musica];
 * i dati (e il recupero/riposo, R1 12/12) sono pagine che si scorrono in verticale (anche con la ghiera).
 * Sull'orologio non si modificano: pagine e campi si scelgono nell'app del telefono.
 */
@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun Allenando(s: Stato, archivio: Archivio) {
    val pagine by Sessione.pagine.collectAsState()
    val orizzontale = rememberPagerState(initialPage = Sessione.pagineSeduta.orizzontale.coerceIn(0, 2)) { 3 }
    val elencoRecupero = remember(pagine, s.daProgramma) { LogicaFineRecupero.pagineRecupero(pagine, s.daProgramma) }
    val verticaleRecupero = rememberPagerState(
        initialPage = Sessione.pagineSeduta.verticaleRecupero.coerceIn(0, (elencoRecupero.size - 1).coerceAtLeast(0)),
    ) { elencoRecupero.size }
    LaunchedEffect(orizzontale.currentPage) { Sessione.pagineSeduta.orizzontale = orizzontale.currentPage }
    LaunchedEffect(verticaleRecupero.currentPage) { Sessione.pagineSeduta.verticaleRecupero = verticaleRecupero.currentPage }
    val scope = rememberCoroutineScope()
    var fasePrec by remember { mutableStateOf<Fase?>(null) }
    var pausaPrec by remember { mutableStateOf(false) }
    var mostraToccaATe by remember { mutableStateOf(false) }
    var nonSeiQui by remember { mutableStateOf(false) }

    // Fine recupero/riposo (R2, 12/12): torna alla pagina centrale dell'esercizio + avviso 2 s se l'utente
    // guardava un'altra pagina verticale o comandi/musica. Mai durante la pausa.
    LaunchedEffect(s.fase, s.inPausa) {
        val esito = LogicaFineRecupero.valuta(
            fasePrima = fasePrec,
            inPausaPrima = pausaPrec,
            faseDopo = s.fase,
            inPausaDopo = s.inPausa,
            paginaOrizzontale = orizzontale.currentPage,
            paginaVerticaleRecupero = verticaleRecupero.currentPage,
            aTempo = s.aTempo,
        )
        val avevaFasePrec = fasePrec != null
        val eraRecuperoAttivo = (fasePrec == Fase.RECUPERO || fasePrec == Fase.RIPOSO) && !pausaPrec
        val oraRecuperoAttivo = (s.fase == Fase.RECUPERO || s.fase == Fase.RIPOSO) && !s.inPausa
        fasePrec = s.fase
        pausaPrec = s.inPausa

        if (avevaFasePrec && oraRecuperoAttivo && !eraRecuperoAttivo && verticaleRecupero.currentPage != 0) {
            verticaleRecupero.scrollToPage(0)
        }
        if (s.inPausa || s.fase != Fase.ESERCIZIO) {
            mostraToccaATe = false
        }
        if (esito.tornaAlCentro) {
            scope.launch { orizzontale.animateScrollToPage(1) }
        }
        if (esito.mostraAvviso) {
            mostraToccaATe = true
        }
    }
    LaunchedEffect(mostraToccaATe) {
        if (mostraToccaATe) {
            delay(LogicaFineRecupero.DURATA_AVVISO_MS)
            mostraToccaATe = false
        }
    }

    // "Non sei qui?" (17/12): elenco esercizi -> serie, dal menu della pausa.
    if (nonSeiQui) {
        SideEffect { Sessione.indietro = { nonSeiQui = false } }
        SceltaPosizione(s, onChiudi = { nonSeiQui = false }) { i, n ->
            nonSeiQui = false
            scope.launch { orizzontale.scrollToPage(1) }
            Sessione.comando(Comando.VaiA(i, n))
        }
        return
    }

    val suDati = orizzontale.currentPage == 1
    SideEffect { Sessione.indietro = if (suDati) null else ({ scope.launch { orizzontale.animateScrollToPage(1) } }) }
    DisposableEffect(Unit) { onDispose { Sessione.indietro = null } }
    Box(Modifier.fillMaxSize()) {
        HorizontalPager(state = orizzontale, modifier = Modifier.fillMaxSize()) { p ->
            when (p) {
                0 -> PaginaComandi(s, onNonSeiQui = { nonSeiQui = true })
                2 -> PaginaMusica(attiva = orizzontale.currentPage == 2)
                else -> if ((s.fase == Fase.RIPOSO || s.fase == Fase.RECUPERO) && !s.inPausa) {
                    PagineRecupero(s, elencoRecupero, verticaleRecupero, attiva = orizzontale.currentPage == 1)
                } else {
                    PagineDati(s, pagine, attiva = orizzontale.currentPage == 1)
                }
            }
        }
        if (s.cartello && !s.inPausa && s.fase == Fase.ESERCIZIO) {
            CartelloEsercizio(s) { Sessione.comando(Comando.ChiudiCartello) }
        } else if (mostraToccaATe && !s.inPausa && s.fase == Fase.ESERCIZIO && !s.aTempo) {
            AvvisoFineRecupero(s) { mostraToccaATe = false }
        }
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
internal fun PagineDati(s: Stato, pagine: List<Pagina>, attiva: Boolean = true) {
    val conRiscaldamento = s.fase == Fase.RISCALDAMENTO
    // Esercizio a tempo (es. Tabata): pagina 0 = anello lavoro oro; a seguire pagine dati e "Dove sono".
    val conLavoro = s.fase == Fase.ESERCIZIO && s.aTempo
    val conCardio = s.cardio != null && s.cardio.obiettivo != "intervalli"
    val offsetPagine = if (conLavoro || conCardio) 1 else 0
    val conDoveSono = s.daProgramma
    val totalePagine = offsetPagine + pagine.size + (if (conDoveSono) 1 else 0)
    val indiceDoveSono = if (conDoveSono) offsetPagine + pagine.size else -1
    val verticale = rememberPagerState(
        initialPage = Sessione.pagineSeduta.verticaleDati.coerceIn(0, (totalePagine - 1).coerceAtLeast(0)),
    ) { totalePagine }
    LaunchedEffect(verticale.currentPage) { Sessione.pagineSeduta.verticaleDati = verticale.currentPage }
    val doveSonoScroll = rememberScrollState()
    val scope = androidx.compose.runtime.rememberCoroutineScope()
    val fuoco = remember { FocusRequester() }
    var riscPrec by remember { mutableStateOf(conRiscaldamento) }
    var lavoroPrec by remember { mutableStateOf(Triple(conLavoro, s.indiceEsercizio, s.fase)) }
    // Il fuoco serve alla ghiera: si richiede ogni volta che la pagina dati torna visibile.
    LaunchedEffect(attiva, s.fase, s.inPausa) { if (attiva) runCatching { fuoco.requestFocus() } }
    LaunchedEffect(conRiscaldamento) {
        // Solo al cambio effettivo (es. uscita dal riscaldamento), non alla ricreazione di MainActivity.
        if (riscPrec != conRiscaldamento) {
            riscPrec = conRiscaldamento
            if (verticale.currentPage != 0) verticale.scrollToPage(0)
        }
    }
    LaunchedEffect(conLavoro, s.indiceEsercizio, s.fase) {
        val statoLavoro = Triple(conLavoro, s.indiceEsercizio, s.fase)
        if (lavoroPrec != statoLavoro) {
            lavoroPrec = statoLavoro
            if (conLavoro && verticale.currentPage != 0) verticale.scrollToPage(0)
        }
    }
    LaunchedEffect(verticale.currentPage, s.indiceEsercizio, s.fase) {
        // Auto-centratura gestita da PaginaDoveSono all'apertura della pagina.
    }
    var accumulo by remember { mutableStateOf(0f) }
    val testa = when {
        s.avviso != null -> s.avviso
        s.inPausa -> "IN PAUSA"
        s.fase == Fase.RISCALDAMENTO -> "RISCALDAMENTO"
        else -> null
    }
    Box(Modifier.fillMaxSize()) {
        // Pagine a tutto schermo (Neon giro 5): gli archi vanno a filo del bordo; la scritta di stato
        // (pausa, riscaldamento, avviso) prende il posto dell'ora in alto, dentro PaginaDati.
        Column(Modifier.fillMaxSize(), horizontalAlignment = Alignment.CenterHorizontally) {
            VerticalPager(
                state = verticale,
                modifier = Modifier.weight(1f).fillMaxWidth()
                    // Ghiera / lunetta: su "Dove sono" scorre prima l'elenco lungo, poi cambia pagina.
                    .onRotaryScrollEvent { e ->
                        val delta = e.verticalScrollPixels
                        if (indiceDoveSono >= 0 && verticale.currentPage == indiceDoveSono && !verticale.isScrollInProgress &&
                            ((delta > 0f && doveSonoScroll.canScrollForward) || (delta < 0f && doveSonoScroll.canScrollBackward))
                        ) {
                            accumulo = 0f
                            scope.launch { doveSonoScroll.scrollBy(delta) }
                            return@onRotaryScrollEvent true
                        }
                        accumulo += delta
                        if (kotlin.math.abs(accumulo) > 60f && !verticale.isScrollInProgress) {
                            val dir = if (accumulo > 0) 1 else -1
                            accumulo = 0f
                            scope.launch { verticale.animateScrollToPage((verticale.currentPage + dir).coerceIn(0, totalePagine - 1)) }
                        }
                        true
                    }
                    .focusRequester(fuoco).focusable(),
            ) { p ->
                Box(Modifier.fillMaxSize().pointerInput(conRiscaldamento) {
                    detectTapGestures(
                        onTap = if (conRiscaldamento && p == 0) ({ Sessione.comando(azioneRapida(Sessione.stato.value ?: s)) }) else null,
                        onDoubleTap = { Sessione.comando(azioneRapida(Sessione.stato.value ?: s)) },
                    )
                }) {
                    when {
                        conRiscaldamento && p == 0 -> SchermataRiscaldamento(s)
                        conCardio && p == 0 -> SchermataCardio(s)
                        conLavoro && p == 0 -> SchermataLavoro(s)
                        p == indiceDoveSono -> PaginaDoveSono(s, scrollState = doveSonoScroll, visibile = verticale.currentPage == indiceDoveSono, testa = testa)
                        s.fase == Fase.ESERCIZIO && !s.aTempo && s.cardio == null && !s.esercizio.isNullOrBlank() &&
                            pagine.getOrNull(p - offsetPagine) == Pagine.predefinite[0] ->
                            SchermataSerie(s, testa = testa)
                        else -> PaginaDati(pagine.getOrElse(p - offsetPagine) { pagine.first() }, s, testa = testa) { Sessione.comando(azioneRapida(Sessione.stato.value ?: s)) }
                    }
                }
            }
            // Niente pulsante "Serie fatta" (richiesta utente 11/12): doppio tocco o tasto laterale.
        }
        if (s.inPausa) PulsanteOro("Riprendi", compatto = true, modifier = Modifier.align(Alignment.BottomCenter).padding(bottom = 12.dp)) { Sessione.comando(Comando.Riprendi) }
        PalliniPagine(totalePagine, verticale.currentPage, conAnello = (conLavoro || conCardio) && verticale.currentPage == 0)
        ContoFinale(s)
    }
}

/** Scorrendo da sinistra a destra: ora attuale, tempo di allenamento e comandi in colonna stile Garmin. */
@Composable
private fun PaginaComandi(s: Stato, onNonSeiQui: () -> Unit = {}) {
    var conferma by remember { mutableStateOf(false) }
    var annulla by remember { mutableStateOf(false) }
    var oraAttuale by remember { mutableStateOf(oraCorrente()) }
    LaunchedEffect(Unit) {
        while (true) {
            oraAttuale = oraCorrente()
            val msAlMinuto = 60_000L - (System.currentTimeMillis() % 60_000L)
            delay(msAlMinuto.coerceAtLeast(1000L))
        }
    }
    val tondo = androidx.compose.ui.platform.LocalConfiguration.current.isScreenRound
    BoxWithConstraints(Modifier.fillMaxSize()) {
        val W = maxWidth.value
        val H = maxHeight.value
        val stretto = W < 205f
        val conPiu15 = s.fase == Fase.RECUPERO && !s.inPausa
        // In pausa: Riprendi / Non sei qui? / Termina e salva / Annulla (richiesta utente 17/12), solo con una scheda.
        val conNonSeiQui = TestiNonSeiQui.mostraInPausa(s)
        val nTasti = if (conPiu15 || conNonSeiQui) 4 else 3
        val gap = if (conPiu15 || conNonSeiQui) 3f else 4f
        val padTop = if (tondo) W * 0.065f else 6f
        val padBot = if (tondo) W * 0.085f else 6f
        val padLat = if (tondo) W * 0.115f else 8f
        val padLatEstremo = if (tondo) W * 0.185f else 8f
        val hTestata = if (stretto) 34f else 40f
        val hDisponibile = (H - padTop - padBot - hTestata - (nTasti * gap)).coerceAtLeast(90f)
        val hTasto = (hDisponibile / nTasti).coerceIn(25f, 39f).dp
        val testoTasto = spFisso((if (conPiu15 || conNonSeiQui) (if (stretto) 12.2f else 13.5f) else (if (stretto) 13.5f else 15f)))
        val testoEstremo = spFisso(if (stretto) 10.8f else 12.2f)

        @Composable
        fun tastoColonna(
            etichetta: String,
            sfondo: Color? = G.riquadro2,
            oro: Boolean = false,
            rossoTenue: Boolean = false,
            estremo: Boolean = false,
            onClick: () -> Unit,
        ) {
            val forma = RoundedCornerShape(10.dp)
            val base = Modifier
                .fillMaxWidth()
                .padding(horizontal = if (estremo) (padLatEstremo - padLat).coerceAtLeast(0f).dp else 0.dp)
                .height(hTasto)
                .clip(forma)
            val stilizzato = when {
                oro -> base.background(G.gradiente)
                rossoTenue -> base.background(Color(0x33FF6B6B)).border(1.dp, Color(0x88FF6B6B), forma)
                else -> base.background(sfondo ?: G.riquadro2)
            }
            val coloreTesto = when {
                oro -> G.grafite
                rossoTenue -> G.errore
                else -> G.oro
            }
            Box(
                stilizzato.clickable(onClick = onClick).padding(horizontal = 5.dp),
                contentAlignment = Alignment.Center,
            ) {
                Text(
                    etichetta.uppercase(),
                    style = G.numero(if (estremo) testoEstremo else testoTasto, coloreTesto),
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
            }
        }

        Column(
            Modifier.fillMaxSize().padding(
                start = padLat.dp,
                end = padLat.dp,
                top = padTop.dp,
                bottom = padBot.dp,
            ),
            verticalArrangement = Arrangement.spacedBy(gap.dp, Alignment.CenterVertically),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                Text(
                    oraAttuale,
                    style = G.etichetta(spFisso(if (stretto) 11f else 12.5f), G.testoTenue),
                    maxLines = 1,
                )
                Text(
                    durata(s.trascorsoSec),
                    style = G.numero(spFisso(if (stretto) 18.5f else 22f), G.testo),
                    maxLines = 1,
                )
            }
            if (annulla) {
                Text("Annullare? Non si salva niente", style = G.etichetta(spFisso(if (stretto) 11.5f else 12.5f), G.testo), textAlign = TextAlign.Center, modifier = Modifier.padding(horizontal = 6.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    PulsanteScuro("No", compatto = true) { annulla = false }
                    Box(
                        Modifier.heightIn(min = 36.dp).clip(RoundedCornerShape(10.dp)).background(G.errore)
                            .clickable { Sessione.comando(Comando.Annulla) }
                            .padding(horizontal = 12.dp, vertical = 5.dp),
                        contentAlignment = Alignment.Center,
                    ) { Text("SÌ, ANNULLA", style = G.numero(spFisso(if (stretto) 13.5f else 15f), G.grafite), maxLines = 1) }
                }
            } else if (conferma) {
                Text("Terminare e salvare?", style = G.etichetta(spFisso(if (stretto) 11.5f else 12.5f), G.testo), textAlign = TextAlign.Center)
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    PulsanteScuro("No", compatto = true) { conferma = false }
                    Box(
                        Modifier.heightIn(min = 36.dp).clip(RoundedCornerShape(10.dp)).background(G.errore)
                            .clickable { Sessione.comando(Comando.Termina) }
                            .padding(horizontal = 12.dp, vertical = 5.dp),
                        contentAlignment = Alignment.Center,
                    ) { Text("SÌ, TERMINA", style = G.numero(spFisso(if (stretto) 13.5f else 15f), G.grafite), maxLines = 1) }
                }
            } else {
                // Stile Garmin (scelta utente 11/12 + 12/12): pulsanti in colonna, non tondi, sempre tutti visibili.
                if (s.inPausa) tastoColonna("▶  Riprendi", oro = true) { Sessione.comando(Comando.Riprendi) }
                else tastoColonna("❚❚  Pausa", oro = true) { Sessione.comando(Comando.Pausa) }
                if (conPiu15) tastoColonna("+15 secondi") { Sessione.comando(Comando.Piu15) }
                if (conNonSeiQui) tastoColonna("Non sei qui?") { onNonSeiQui() }
                tastoColonna("■  Termina e salva") { conferma = true }
                tastoColonna("Annulla allenamento", rossoTenue = true, estremo = true) { annulla = true }
            }
        }
    }
}

private fun oraCorrente(): String =
    java.text.SimpleDateFormat("HH:mm", java.util.Locale.getDefault()).format(java.util.Date())


/**
 * Scorrendo da destra a sinistra: comandi della musica stile Spotify su Wear OS (M1, 12/12).
 * Titolo bianco grassetto (1 riga), artista azzurrino (1 riga), copertina sfocata e scurita a tutto schermo
 * (grafite senza copertina), play/pausa grande dentro anello VERDE di avanzamento, indietro/avanti bianchi ai lati,
 * volume con la ghiera e arco sottile sul bordo per 2 s quando cambia (tastini -/+ solo se manca la ghiera).
 */
@Composable
private fun PaginaMusica(attiva: Boolean = true) {
    val ctx = androidx.compose.ui.platform.LocalContext.current
    val m by Musica.stato.collectAsState()
    val cop by Musica.copertina.collectAsState()
    var ora by remember { mutableStateOf(System.currentTimeMillis()) }
    // Chiede lo stato ogni 3 s SOLO con la pagina visibile e lo schermo acceso (app in primo piano):
    // a schermo spento o app in sottofondo si ferma, per non consumare batteria (11/12).
    val ciclo = androidx.lifecycle.compose.LocalLifecycleOwner.current.lifecycle
    val vivo by ciclo.currentStateFlow.collectAsState()
    val inVista = attiva && vivo.isAtLeast(androidx.lifecycle.Lifecycle.State.RESUMED)
    LaunchedEffect(inVista) { while (inVista) { if (Musica.deveSondare()) Musica.comando(ctx, "stato"); kotlinx.coroutines.delay(3000) } }
    LaunchedEffect(m.suona, inVista) { while (m.suona == true && inVista) { ora = System.currentTimeMillis(); kotlinx.coroutines.delay(1000) } }
    val fuoco = remember { androidx.compose.ui.focus.FocusRequester() }
    LaunchedEffect(attiva) { if (attiva) runCatching { fuoco.requestFocus() } }
    var giro by remember { mutableStateOf(0f) }
    var ultimoVol by remember { mutableStateOf<Int?>(null) }
    var volTick by remember { mutableStateOf(0) }
    var mostraArcoVol by remember { mutableStateOf(false) }
    LaunchedEffect(m.volume) {
        val v = m.volume
        if (v != null && ultimoVol != null && v != ultimoVol) volTick++
        if (v != null) ultimoVol = v
    }
    LaunchedEffect(volTick) {
        if (volTick > 0) {
            mostraArcoVol = true
            delay(2000L)
            mostraArcoVol = false
        }
    }
    val alphaArcoVol by animateFloatAsState(
        targetValue = if (mostraArcoVol) 1f else 0f,
        animationSpec = tween(durationMillis = 220),
        label = "arcoVol",
    )
    val volFrazione by animateFloatAsState(
        targetValue = ((m.volume ?: 0).coerceIn(0, 100)) / 100f,
        animationSpec = tween(durationMillis = 140),
        label = "volFrazione",
    )
    val haCopertina = m.errore == null && cop != null
    Box(
        Modifier.fillMaxSize().background(G.grafite)
            .onRotaryScrollEvent { e ->
                giro += e.verticalScrollPixels
                if (kotlin.math.abs(giro) > 60f) {
                    Musica.comando(ctx, if (giro > 0) "vol+" else "vol-")
                    volTick++
                    giro = 0f
                }
                true
            }
            .focusRequester(fuoco).focusable(),
    ) {
        if (haCopertina) {
            androidx.compose.foundation.Image(
                cop!!.asImageBitmap(),
                contentDescription = null,
                modifier = Modifier.fillMaxSize(),
                contentScale = androidx.compose.ui.layout.ContentScale.Crop,
                filterQuality = FilterQuality.High,
                alpha = 0.55f,
            )
            Box(
                Modifier.fillMaxSize().background(
                    androidx.compose.ui.graphics.Brush.verticalGradient(
                        listOf(Color(0xB80E121B), Color(0x780E121B), Color(0xCC0D0D10)),
                    ),
                ),
            )
        }
        // Arco sottile del volume lungo il bordo destro per 2 s quando cambia.
        if (alphaArcoVol > 0.01f) {
            androidx.compose.foundation.Canvas(Modifier.fillMaxSize().padding(3.dp)) {
                val sp = 3.5.dp.toPx()
                val inset = sp / 2f
                val dim = androidx.compose.ui.geometry.Size(size.width - sp, size.height - sp)
                val tl = androidx.compose.ui.geometry.Offset(inset, inset)
                val tratto = androidx.compose.ui.graphics.drawscope.Stroke(width = sp, cap = androidx.compose.ui.graphics.StrokeCap.Round)
                drawArc(Color.White.copy(alpha = 0.22f * alphaArcoVol), -35f, 70f, false, tl, dim, style = tratto)
                drawArc(VERDE_MUSICA.copy(alpha = alphaArcoVol), 35f, -70f * volFrazione, false, tl, dim, style = tratto)
            }
        }
        BoxWithConstraints(Modifier.fillMaxSize()) {
            val w = maxWidth
            val W = maxWidth.value
            val tondo = androidx.compose.ui.platform.LocalConfiguration.current.isScreenRound
            val play = (w * 0.34f).coerceIn(60.dp, 80.dp)
            val salto = (w * 0.22f).coerceIn(42.dp, 52.dp)
            val volBtn = (w * 0.145f).coerceIn(28.dp, 34.dp)
            val padApp = if (tondo) (W * 0.20f).dp else 8.dp
            val padTitolo = if (tondo) (W * 0.14f).dp else 8.dp
            val padArtista = if (tondo) (W * 0.11f).dp else 8.dp
            Column(
                Modifier.fillMaxSize().padding(
                    top = if (tondo) (W * 0.065f).dp else 6.dp,
                    bottom = if (tondo) (W * 0.075f).dp else 8.dp,
                ),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                Text(
                    "MUSICA",
                    style = G.etichetta(spFisso((W * 0.044f).coerceIn(8.5f, 10.5f)), G.oro),
                    maxLines = 1,
                    textAlign = TextAlign.Center,
                )
                if (m.errore != null) {
                    // Senza telefono: su una riga intera leggibile sia a 454 px sia a 384 px (niente tagli).
                    Text(
                        m.errore!!,
                        style = G.etichetta(spFisso((W * 0.051f).coerceIn(9.5f, 11.8f)), G.errore)
                            .copy(fontWeight = androidx.compose.ui.text.font.FontWeight.Bold),
                        maxLines = 1,
                        softWrap = false,
                        overflow = TextOverflow.Ellipsis,
                        textAlign = TextAlign.Center,
                        modifier = Modifier.fillMaxWidth().padding(horizontal = padTitolo).padding(top = 2.dp),
                    )
                } else {
                    if (m.app.isNotBlank()) {
                        Text(
                            m.app,
                            style = G.etichetta(spFisso((W * 0.047f).coerceIn(9f, 11f)), G.testoTenue),
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                            textAlign = TextAlign.Center,
                            modifier = Modifier.fillMaxWidth().padding(horizontal = padApp),
                        )
                    }
                    val titolo = m.titolo.ifBlank {
                        if (m.suona == true) "In riproduzione"
                        else if (m.permesso == false) "Musica"
                        else "Niente in riproduzione"
                    }
                    Text(
                        titolo,
                        style = G.etichetta(spFisso((W * 0.062f).coerceIn(11.5f, 14.5f)), Color.White)
                            .copy(fontWeight = androidx.compose.ui.text.font.FontWeight.Bold),
                        maxLines = 1,
                        softWrap = false,
                        overflow = if (inVista) TextOverflow.Clip else TextOverflow.Ellipsis,
                        textAlign = TextAlign.Center,
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = padTitolo)
                            .padding(top = 1.dp)
                            .then(if (inVista) Modifier.basicMarquee(iterations = Int.MAX_VALUE) else Modifier),
                    )
                    if (m.artista.isNotBlank()) {
                        Text(
                            m.artista,
                            style = G.etichetta(spFisso((W * 0.050f).coerceIn(9.5f, 11.5f)), AZZURRO_MUSICA),
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                            textAlign = TextAlign.Center,
                            modifier = Modifier.fillMaxWidth().padding(horizontal = padArtista).padding(top = 1.dp),
                        )
                    }
                }
                Row(
                    Modifier.weight(1f).fillMaxWidth().padding(horizontal = if (tondo) (W * 0.045f).dp else 4.dp),
                    horizontalArrangement = Arrangement.SpaceEvenly,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    TastoMusica(IconaMusica.INDIETRO, salto, Color.Transparent, Color.White, 0.60f) { Musica.comando(ctx, "indietro") }
                    Box(
                        Modifier.size(play).clip(CircleShape).background(Color(0x59000000)).clickable { Musica.comando(ctx, "play") },
                        contentAlignment = Alignment.Center,
                    ) {
                        val frazione = m.frazione(ora)
                        androidx.compose.foundation.Canvas(Modifier.fillMaxSize().padding(3.dp)) {
                            val sp = (W * 0.022f).coerceIn(4f, 5.2f).dp.toPx()
                            val inset = sp / 2f
                            val dim = androidx.compose.ui.geometry.Size(size.width - sp, size.height - sp)
                            val tl = androidx.compose.ui.geometry.Offset(inset, inset)
                            val tratto = androidx.compose.ui.graphics.drawscope.Stroke(width = sp, cap = androidx.compose.ui.graphics.StrokeCap.Round)
                            if (frazione != null) {
                                drawArc(Color(0x3DFFFFFF), 0f, 360f, false, tl, dim, style = tratto)
                                drawArc(VERDE_MUSICA, -90f, 360f * frazione, false, tl, dim, style = tratto)
                            } else {
                                drawArc(VERDE_MUSICA.copy(alpha = 0.35f), 0f, 360f, false, tl, dim, style = tratto)
                            }
                        }
                        SimboloMusica(if (m.suona == true) IconaMusica.PAUSA else IconaMusica.PLAY, play * 0.42f, Color.White)
                    }
                    TastoMusica(IconaMusica.AVANTI, salto, Color.Transparent, Color.White, 0.60f) { Musica.comando(ctx, "avanti") }
                }
                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                        TastoMusica(IconaMusica.MENO, volBtn, Color(0x2BFFFFFF), Color.White, 0.42f) { Musica.comando(ctx, "vol-"); volTick++ }
                        Row(horizontalArrangement = Arrangement.spacedBy(3.dp), verticalAlignment = Alignment.CenterVertically) {
                            IconaVolume(13.dp, AZZURRO_MUSICA.copy(alpha = 0.85f))
                            m.volume?.let {
                                Text("$it%", style = G.etichetta(spFisso(10f), AZZURRO_MUSICA.copy(alpha = 0.85f)), maxLines = 1)
                            }
                        }
                        TastoMusica(IconaMusica.PIU, volBtn, Color(0x2BFFFFFF), Color.White, 0.42f) { Musica.comando(ctx, "vol+"); volTick++ }
                    }
            }
        }
    }
}

/** Pagina "Oggi" (tocco sulla fiammella, 16/12/2026): kcal totali degli allenamenti di oggi + ultimo allenamento. */
@Composable
private fun SchermataOggi(archivio: Archivio, onChiudi: () -> Unit) {
    val ctx = androidx.compose.ui.platform.LocalContext.current
    val chiudi = { onChiudi(); (ctx as? android.app.Activity)?.finish(); Unit }
    androidx.activity.compose.BackHandler(onBack = chiudi)
    val totale = remember { KcalOggi.totale(ctx) }
    val ultima = remember { KcalOggi.ultimaSeduta(archivio.ultimoRiepilogo) }
    val listaStato = rememberScalingLazyListState(initialCenterItemIndex = 1)
    Scaffold(Modifier.scorriIndietro(chiudi), positionIndicator = { PositionIndicator(scalingLazyListState = listaStato) }) {
        ScalingLazyColumn(
            Modifier.fillMaxSize(),
            contentPadding = margineLista(),
            state = listaStato,
            autoCentering = AutoCenteringParams(itemIndex = 1),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            item { Text("OGGI", style = G.numero(spLimitato(22f, 1.1f), G.oro), maxLines = 1) }
            item { Dato("Kcal allenamenti", totale.toString(), conFiamma = true, grande = true, coloreFiamma = G.calorieTotali) }
            if (ultima != null) {
                item { Text("ULTIMO ALLENAMENTO", style = G.etichetta(spFisso(9f), G.oro), maxLines = 1) }
                item {
                    val quando = java.time.Instant.ofEpochMilli(ultima.fineMs).atZone(java.time.ZoneId.systemDefault())
                    val oggi = KcalOggi.dataLocale(ultima.fineMs) == KcalOggi.dataLocale(System.currentTimeMillis())
                    val ora = String.format(java.util.Locale.ITALY, "%02d:%02d", quando.hour, quando.minute)
                    Text(
                        ultima.titolo + "  ·  " + (if (oggi) ora else String.format(java.util.Locale.ITALY, "%d/%d %s", quando.dayOfMonth, quando.monthValue, ora)),
                        style = G.etichetta(spLimitato(11.5f, 1.1f), G.testo), textAlign = TextAlign.Center, maxLines = 2, overflow = TextOverflow.Ellipsis,
                    )
                }
                item {
                    Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
                        Dato("Durata", durata(ultima.durataSec))
                        Dato("Kcal tot.", ultima.kcalTotali?.toString() ?: "—", conFiamma = true, coloreFiamma = G.calorieTotali)
                    }
                }
                item { Dato("Kcal attive", ultima.kcalAttive?.toString() ?: "—", conFiamma = true) }
            } else {
                item { Text("Nessun allenamento salvato sull'orologio", style = G.etichetta(spFisso(11f), G.testo), textAlign = TextAlign.Center) }
            }
        }
    }
}

@Composable
private fun SchermataRiepilogo(r: Riepilogo, archivio: Archivio, onChiudi: () -> Unit) {
    val ctx = androidx.compose.ui.platform.LocalContext.current
    val arrivati by Sessione.arrivati.collectAsState()
    val arrivato = r.id in arrivati
    val ciclo = androidx.lifecycle.compose.LocalLifecycleOwner.current.lifecycle
    val vivo by ciclo.currentStateFlow.collectAsState()
    val inPrimoPiano = vivo.isAtLeast(androidx.lifecycle.Lifecycle.State.RESUMED)
    // Riprova la consegna ogni 15 s solo con l'app in primo piano finche' il telefono non conferma.
    LaunchedEffect(r.id, inPrimoPiano) {
        while (inPrimoPiano && r.id !in Sessione.arrivati.value) { Telefono.consegna(ctx); delay(15_000) }
    }
    val totZone = r.secondiPerZona.sum().coerceAtLeast(1)
    val listaStato = rememberScalingLazyListState(initialCenterItemIndex = 1)
    BoxWithConstraints(Modifier.fillMaxSize()) {
        val W = maxWidth.value
        val barraW = (W * 0.16f).coerceIn(24f, 36f)
        val tempoW = (W * 0.17f).coerceIn(28f, 36f)
        val zonaText = spFisso((W * 0.044f).coerceIn(8.5f, 10.5f))
        Scaffold(Modifier.scorriIndietro(onChiudi), positionIndicator = { PositionIndicator(scalingLazyListState = listaStato) }) {
            ScalingLazyColumn(
                Modifier.fillMaxSize(),
                contentPadding = margineLista(),
                state = listaStato,
                autoCentering = AutoCenteringParams(itemIndex = 1),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                item { Text("FATTO!", style = G.numero(spLimitato(22f, 1.1f), G.oro), maxLines = 1) }
                item { Text(r.titolo, style = G.etichetta(spLimitato(11.5f, 1.1f), G.testo), textAlign = TextAlign.Center, maxLines = 2, overflow = TextOverflow.Ellipsis) }
                item { Dato("Kcal attive", r.calorieAttive?.toString() ?: "—", conFiamma = true, grande = true) }
                item {
                    Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
                        Dato("Durata", durata(r.durataSec))
                        Dato(Crossfit.nomeSerie(r.titolo.lowercase()), if (r.titolo == "AMRAP") "${r.serieFatte}" else "${r.serieFatte}/${r.serieTotali}")
                    }
                }
                item { Dato("Kcal totali", r.calorieTotali?.toString() ?: "—", conFiamma = true, coloreFiamma = G.calorieTotali) }
                item { Dato("Battito med / max", "${r.battitoMedio ?: "—"} / ${r.battitoMax ?: "—"}", G.testo) }
                item {
                    Column(Modifier.fillMaxWidth().padding(horizontal = 2.dp)) {
                        Text("TEMPO NELLE ZONE", style = G.etichetta(zonaText, G.oro), maxLines = 1)
                        r.secondiPerZona.forEachIndexed { i, sec ->
                            Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth().padding(vertical = 1.dp)) {
                                Text(Fisiologia.nomiZone[i], style = G.etichetta(zonaText, G.zone[i]), modifier = Modifier.weight(1f), maxLines = 1, overflow = TextOverflow.Ellipsis)
                                Box(Modifier.width(barraW.dp).height(6.dp).clip(RoundedCornerShape(3.dp)).background(G.riquadro)) {
                                    Box(Modifier.height(6.dp).width((barraW * sec / totZone).coerceAtLeast(if (sec > 0) 2f else 0f).dp).clip(RoundedCornerShape(3.dp)).background(G.zone[i]))
                                }
                                Text(durata(sec), style = G.etichetta(zonaText, G.testo), textAlign = TextAlign.End, maxLines = 1, modifier = Modifier.width(tempoW.dp))
                            }
                        }
                    }
                }
                item {
                    Text(
                        if (arrivato) "✓ Arrivato su GymBuilder" else "Salvato sull'orologio: arriva su GymBuilder quando il telefono è collegato",
                        style = G.etichetta(spLimitato(9.5f, 1.1f), if (arrivato) G.ok else G.oro), textAlign = TextAlign.Center,
                        modifier = Modifier.padding(horizontal = 6.dp),
                    )
                }
                item { PulsanteOro("Chiudi", onClick = onChiudi) }
            }
        }
    }
}

@Composable
private fun Dato(etichetta: String, valore: String, colore: androidx.compose.ui.graphics.Color = G.testo, conFiamma: Boolean = false, grande: Boolean = false, coloreFiamma: androidx.compose.ui.graphics.Color = G.calorie) {
    Column(horizontalAlignment = Alignment.CenterHorizontally) {
        Text(etichetta.uppercase(), style = G.etichetta(spFisso(9f)), maxLines = 1)
        val size = spFisso(if (grande) 28f else 20f)
        if (conFiamma) TestoCalorie(valore, size, coloreFiamma = coloreFiamma)
        else Text(valore, style = G.numero(size, colore), maxLines = 1)
    }
}


private val VERDE_MUSICA = Color(0xFF1ED760)
private val AZZURRO_MUSICA = Color(0xFFA8C7FA)

private enum class IconaMusica { PLAY, PAUSA, AVANTI, INDIETRO, PIU, MENO }

/** true se l'orologio espone una ghiera/corona rotante (SOURCE_ROTARY_ENCODER). */
internal fun haGhieraRotante(): Boolean = runCatching {
    android.view.InputDevice.getDeviceIds().any { id ->
        val dev = android.view.InputDevice.getDevice(id) ?: return@any false
        val haSource = (dev.sources and android.view.InputDevice.SOURCE_ROTARY_ENCODER) == android.view.InputDevice.SOURCE_ROTARY_ENCODER
        haSource || dev.getMotionRange(android.view.MotionEvent.AXIS_SCROLL, android.view.InputDevice.SOURCE_ROTARY_ENCODER) != null
    }
}.getOrDefault(false)

/** Simbolo vettoriale musica senza area cliccabile propria (per play/pausa dentro l'anello). */
@Composable
private fun SimboloMusica(icona: IconaMusica, lato: androidx.compose.ui.unit.Dp, colore: Color) {
    androidx.compose.foundation.Canvas(Modifier.size(lato)) {
        val w = size.width; val h = size.height
        fun triangolo(x0: Float, x1: Float) = androidx.compose.ui.graphics.Path().apply {
            moveTo(x0, 0f); lineTo(x1, h / 2); lineTo(x0, h); close()
        }
        fun triangoloSx(x0: Float, x1: Float) = androidx.compose.ui.graphics.Path().apply {
            moveTo(x1, 0f); lineTo(x0, h / 2); lineTo(x1, h); close()
        }
        val barra = w * 0.16f
        when (icona) {
            IconaMusica.PLAY -> drawPath(triangolo(w * 0.14f, w), colore)
            IconaMusica.PAUSA -> {
                val r = androidx.compose.ui.geometry.CornerRadius(w * 0.08f, w * 0.08f)
                drawRoundRect(colore, androidx.compose.ui.geometry.Offset(w * 0.14f, 0f), androidx.compose.ui.geometry.Size(w * 0.26f, h), r)
                drawRoundRect(colore, androidx.compose.ui.geometry.Offset(w * 0.60f, 0f), androidx.compose.ui.geometry.Size(w * 0.26f, h), r)
            }
            IconaMusica.AVANTI -> {
                drawPath(triangolo(0f, w - barra), colore)
                drawRect(colore, androidx.compose.ui.geometry.Offset(w - barra, 0f), androidx.compose.ui.geometry.Size(barra, h))
            }
            IconaMusica.INDIETRO -> {
                drawRect(colore, androidx.compose.ui.geometry.Offset(0f, 0f), androidx.compose.ui.geometry.Size(barra, h))
                drawPath(triangoloSx(barra, w), colore)
            }
            IconaMusica.PIU -> {
                drawRect(colore, androidx.compose.ui.geometry.Offset(0f, h * 0.42f), androidx.compose.ui.geometry.Size(w, h * 0.16f))
                drawRect(colore, androidx.compose.ui.geometry.Offset(w * 0.42f, 0f), androidx.compose.ui.geometry.Size(w * 0.16f, h))
            }
            IconaMusica.MENO -> drawRect(colore, androidx.compose.ui.geometry.Offset(0f, h * 0.42f), androidx.compose.ui.geometry.Size(w, h * 0.16f))
        }
    }
}

/** Piccola icona altoparlante disegnata su Canvas. */
@Composable
private fun IconaVolume(lato: androidx.compose.ui.unit.Dp, colore: Color) {
    androidx.compose.foundation.Canvas(Modifier.size(lato)) {
        val w = size.width; val h = size.height
        val cassa = androidx.compose.ui.graphics.Path().apply {
            moveTo(w * 0.08f, h * 0.35f)
            lineTo(w * 0.30f, h * 0.35f)
            lineTo(w * 0.56f, h * 0.14f)
            lineTo(w * 0.56f, h * 0.86f)
            lineTo(w * 0.30f, h * 0.65f)
            lineTo(w * 0.08f, h * 0.65f)
            close()
        }
        drawPath(cassa, colore)
        val stroke = androidx.compose.ui.graphics.drawscope.Stroke(width = (w * 0.10f).coerceAtLeast(1.2f), cap = androidx.compose.ui.graphics.StrokeCap.Round)
        drawArc(colore, -45f, 90f, false, androidx.compose.ui.geometry.Offset(w * 0.46f, h * 0.28f), androidx.compose.ui.geometry.Size(w * 0.30f, h * 0.44f), style = stroke)
        drawArc(colore, -45f, 90f, false, androidx.compose.ui.geometry.Offset(w * 0.52f, h * 0.14f), androidx.compose.ui.geometry.Size(w * 0.42f, h * 0.72f), style = stroke)
    }
}

/** Tasto tondo con il simbolo disegnato (piu' nitido e grande dei caratteri ⏮ ▶). */
@Composable
private fun TastoMusica(icona: IconaMusica, lato: androidx.compose.ui.unit.Dp, fondo: Color, colore: Color, proporzione: Float = 0.42f, onClick: () -> Unit) {
    Box(
        Modifier.size(lato).clip(CircleShape).background(fondo).clickable(onClick = onClick),
        contentAlignment = Alignment.Center,
    ) {
        SimboloMusica(icona, lato * proporzione, colore)
    }
}


/** Margini delle liste per schermo tondo: tengono i riquadri dentro la curva anche a font_scale 1.3. */
@Composable
private fun margineLista(): androidx.compose.foundation.layout.PaddingValues {
    val conf = androidx.compose.ui.platform.LocalConfiguration.current
    val lato = conf.screenWidthDp.dp
    // Con autoCentering(itemIndex = 1) il margine superiore e' gia' calcolato da ScalingLazyColumn:
    // sommare un top grande spinge il primo riquadro verso il bordo basso.
    return if (conf.isScreenRound) androidx.compose.foundation.layout.PaddingValues(
        start = lato * 0.11f, end = lato * 0.11f, top = 4.dp, bottom = lato * 0.18f,
    )
    else androidx.compose.foundation.layout.PaddingValues(horizontal = 8.dp, vertical = 10.dp)
}

/** Battito prima del via (12/12): reale dal warm-up, provvisorio dal passivo (<= 2 min), o in aggancio. */
@Composable
private fun BattitoPrima() {
    val attiva by Preparazione.attiva.collectAsState()
    val b by Preparazione.battito.collectAsState()
    val prov by Preparazione.battitoProvvisorio.collectAsState()
    if (!attiva && b == null && prov == null) return
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(3.dp)) {
        Cuore(12.dp)
        Text(
            when {
                b != null -> "$b"
                prov != null -> "$prov · ultimo"
                else -> "Aggancio battito…"
            },
            style = if (b != null) G.numero(spLimitato(18f, 1.12f), G.testo)
                else G.etichetta(spLimitato(11f, 1.15f), G.testo),
            maxLines = 1, textAlign = TextAlign.Center,
        )
    }
}


@Composable
private fun ImpostaCardio(archivio: Archivio, attivita: String, profilo: Profilo, onIndietro: () -> Unit) {
    var c by remember(attivita) { mutableStateOf(archivio.cardio(attivita)) }
    val ctx = androidx.compose.ui.platform.LocalContext.current
    var distanzaSupportata by remember(attivita, c.alChiuso) { mutableStateOf(!c.alChiuso) }
    var capacitaVerificate by remember(attivita, c.alChiuso) { mutableStateOf(false) }
    fun cambia(n: ConfigCardio) { c = n.normalizzata(); archivio.salvaCardio(c) }
    fun avvia() { val a = c.allenamento(profilo); Sessione.chiediAvvio(a, a.aJson()) }
    val posizione = androidx.activity.compose.rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { avvia() }
    LaunchedEffect(attivita, c.alChiuso) {
        Preparazione.selezionaSport(ctx, attivita, c.alChiuso)
        val cap = runCatching { Preparazione.caricaCapacita(androidx.health.services.client.HealthServices.getClient(ctx).exerciseClient, attivita, c.alChiuso) }.getOrNull()
        distanzaSupportata = if (c.alChiuso) cap?.voluti?.contains(androidx.health.services.client.data.DataType.DISTANCE_TOTAL) == true else true
        if (!distanzaSupportata && c.obiettivo == "distanza") cambia(c.copy(obiettivo = "tempo"))
        capacitaVerificate = true
    }
    DisposableEffect(attivita) {
        onDispose { if (Sessione.contoAvvio.value == null && Sessione.stato.value == null) Preparazione.selezionaSport(ctx) }
    }
    androidx.activity.compose.BackHandler(onBack = onIndietro)
    val lista = rememberScalingLazyListState(initialCenterItemIndex = 1)
    Scaffold(Modifier.scorriIndietro(onIndietro), positionIndicator = { PositionIndicator(scalingLazyListState = lista) }) {
        ScalingLazyColumn(Modifier.fillMaxSize(), state = lista, contentPadding = margineLista(), autoCentering = AutoCenteringParams(itemIndex = 1)) {
            item { Text("IMPOSTA ${c.nome.uppercase()}", style = G.numero(spLimitato(20f, 1.12f), G.oro)) }
            item { Regola("Dove", if (c.alChiuso) "Al chiuso" else "All'aperto",
                { cambia(c.copy(alChiuso = !c.alChiuso)) }, { cambia(c.copy(alChiuso = !c.alChiuso)) }) }
            item { Regola("Obiettivo", c.obiettivo.replaceFirstChar { it.uppercase() },
                { cambia(c.cambiaObiettivo(-1, distanzaSupportata)) }, { cambia(c.cambiaObiettivo(1, distanzaSupportata)) }) }
            when (c.obiettivo) {
                "tempo" -> item { Regola("Minuti", "${c.minuti}", { cambia(c.copy(minuti = c.minuti - 5)) }, { cambia(c.copy(minuti = c.minuti + 5)) }) }
                "calorie" -> item { Regola("Kcal attive", "${c.kcal}", { cambia(c.copy(kcal = c.kcal - 25)) }, { cambia(c.copy(kcal = c.kcal + 25)) }) }
                "distanza" -> item { Regola("Km", distanzaTesto(c.km * 1000), { cambia(c.copy(km = c.km - 0.5)) }, { cambia(c.copy(km = c.km + 0.5)) }) }
                "intervalli" -> {
                    item { Regola("Lavoro", "${c.intervalli.lavoroSec}s", { cambia(c.copy(intervalli = c.intervalli.copy(lavoroSec = c.intervalli.lavoroSec - 5))) }, { cambia(c.copy(intervalli = c.intervalli.copy(lavoroSec = c.intervalli.lavoroSec + 5))) }) }
                    item { Regola("Recupero", "${c.intervalli.recuperoSec}s", { cambia(c.copy(intervalli = c.intervalli.copy(recuperoSec = c.intervalli.recuperoSec - 5))) }, { cambia(c.copy(intervalli = c.intervalli.copy(recuperoSec = c.intervalli.recuperoSec + 5))) }) }
                    item { Regola("Giri", "${c.intervalli.giri}", { cambia(c.copy(intervalli = c.intervalli.copy(giri = c.intervalli.giri - 1))) }, { cambia(c.copy(intervalli = c.intervalli.copy(giri = c.intervalli.giri + 1))) }) }
                }
            }
            item { PulsanteOro("VIA", modifier = Modifier.fillMaxWidth().height(56.dp), dimensioneTesto = 22f) {
                if (!capacitaVerificate && c.alChiuso && c.obiettivo == "distanza") return@PulsanteOro
                if (!c.alChiuso && ContextCompat.checkSelfPermission(ctx, Manifest.permission.ACCESS_FINE_LOCATION) != PackageManager.PERMISSION_GRANTED)
                    posizione.launch(arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION))
                else avvia()
            } }
            item { PulsanteScuro("Indietro", modifier = Modifier.fillMaxWidth().height(48.dp), piccolo = true, onClick = onIndietro) }
        }
    }
}
