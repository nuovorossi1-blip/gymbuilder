"""GymBuilder: ricerca del Coach con Google Modalita' AI (07/12/2026, PIANO.md F2; stesso metodo di Jupiter).

Fa sul PC quello che l'utente farebbe a mano:
1. apre un Edge tutto suo, nascosto fuori dallo schermo (profilo e porta dedicati, mai l'Edge dell'utente);
2. apre Google Modalita' AI con la domanda del coach (udm=50);
3. aspetta la fine della risposta, la legge con le fonti e chiude SOLO quell'Edge.

Uso: python coach_google.py < {"domanda":"..."}
Uscita (ultima riga di stdout, JSON): {"ok":true,"testo":...,"fonti":[...],"secondi":n} oppure {"ok":false,"errore":...,"codice":...}.
A Google arriva SOLO la domanda del coach (fastidio, movimento, stile di allenamento): niente nomi, email o segreti.
Funziona solo con l'app sul PC: su Vercel non c'e' Edge e api/ricerca.js passa a SearXNG/Tavily.
"""
import sys, os, json, time, socket, subprocess, pathlib, shutil

PROFILO = pathlib.Path(os.environ.get('LOCALAPPDATA') or pathlib.Path.home()) / 'gymbuilder-coach-google'
PORTA = 9371
FINE_RISPOSTA = "Le risposte dell'AI potrebbero contenere errori"
FINE_RISPOSTA_EN = 'AI responses may include mistakes'
MAX_S = 90


def esci(d):
    try: sys.stdout.reconfigure(encoding='utf-8')
    except Exception: pass
    print(json.dumps(d, ensure_ascii=False), flush=True)
    sys.exit(0)


def edge():
    for p in (r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe', r'C:\Program Files\Microsoft\Edge\Application\msedge.exe'):
        if pathlib.Path(p).exists(): return p
    return shutil.which('msedge') or 'msedge'


def chiudi_edge():
    """Chiude SOLO l'Edge con il profilo del coach (mai quello dell'utente o di Jupiter)."""
    ps = ("Get-CimInstance Win32_Process -Filter \"Name='msedge.exe'\" | Where-Object { $_.CommandLine -like '*gymbuilder-coach-google*' } "
          "| ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }")
    try: subprocess.run(['powershell', '-NoProfile', '-Command', ps], timeout=30, creationflags=0x08000000, capture_output=True)
    except Exception: pass


def attendi_porta(sec=25):
    fine = time.time() + sec
    while time.time() < fine:
        try:
            with socket.create_connection(('127.0.0.1', PORTA), 0.5): return True
        except OSError: time.sleep(0.3)
    return False


def risolvi(rimandi):
    """Indirizzo vero delle fonti: Google risponde 302 con Location; non si segue il rimando."""
    import urllib.request, urllib.error, concurrent.futures

    class Fermo(urllib.request.HTTPRedirectHandler):
        def redirect_request(self, *a, **k): return None

    apri = urllib.request.build_opener(Fermo)

    def uno(u):
        if not u.startswith('https://www.google.'): return u if u.startswith('http') else None
        try: apri.open(urllib.request.Request(u, headers={'User-Agent': 'Mozilla/5.0'}), timeout=6)
        except urllib.error.HTTPError as e:
            loc = e.headers.get('Location') or ''
            return loc if loc.startswith(('http://', 'https://')) and 'google.' not in loc.split('/')[2] else None
        except Exception: return None
        return None

    with concurrent.futures.ThreadPoolExecutor(6) as ex:
        out = []
        for x in ex.map(uno, rimandi):
            if x and x not in out: out.append(x)
    return out[:8]


def main():
    try: richiesta = json.loads(sys.stdin.buffer.read().decode('utf-8', 'replace') or '{}')
    except ValueError: esci({'ok': False, 'errore': 'Richiesta non leggibile', 'codice': 'richiesta'})
    domanda = str(richiesta.get('domanda') or '').strip()[:1500]
    if len(domanda) < 3: esci({'ok': False, 'errore': 'Domanda vuota', 'codice': 'richiesta'})

    from playwright.sync_api import sync_playwright
    chiudi_edge()
    flags = 0x00000008 | 0x00000200     # DETACHED_PROCESS | CREATE_NEW_PROCESS_GROUP
    subprocess.Popen([edge(), f'--remote-debugging-port={PORTA}', f'--user-data-dir={PROFILO}', '--no-first-run',
                      '--no-default-browser-check', '--disk-cache-size=52428800', '--window-position=-32000,-32000', '--window-size=1280,900', 'about:blank'],
                     creationflags=flags, close_fds=True)
    t0 = time.time()
    try:
        if not attendi_porta(): esci({'ok': False, 'errore': 'Edge per Google non si e\' aperto', 'codice': 'edge'})
        with sync_playwright() as p:
            b = p.chromium.connect_over_cdp(f'http://127.0.0.1:{PORTA}')
            ctx = b.contexts[0]
            pg = ctx.pages[0] if ctx.pages else ctx.new_page()
            # Come una persona: apre la Modalita' AI vuota e scrive la domanda nel riquadro (l'indirizzo con
            # la domanda dentro fa scattare piu' spesso il "non sono un robot").
            url = 'https://www.google.com/search?udm=50&hl=it'
            pg.goto(url, wait_until='domcontentloaded', timeout=45000)
            pg.wait_for_timeout(2500)
            rif = pg.get_by_role('button', name='Rifiuta tutto')
            if rif.count():
                rif.first.click(); pg.wait_for_timeout(2500)
                if 'udm=50' not in pg.url: pg.goto(url, wait_until='domcontentloaded', timeout=45000)

            def bloccato():
                t = (pg.evaluate('document.body.innerText') or '').lower()
                return '/sorry/' in pg.url or 'non sono un robot' in t or 'unusual traffic' in t or 'traffico insolito' in t

            if bloccato(): esci({'ok': False, 'errore': 'Google ha chiesto la verifica "non sono un robot"', 'codice': 'captcha'})
            box = pg.locator('textarea:visible').last
            box.wait_for(timeout=20000)
            box.click(); pg.wait_for_timeout(400)
            box.fill(domanda); pg.wait_for_timeout(600)
            pg.keyboard.press('Enter')
            pg.wait_for_timeout(2000)

            fine = time.time() + MAX_S
            ultimo, da = '', time.time()
            testo = None
            while time.time() < fine:
                pg.wait_for_timeout(1500)
                if bloccato(): esci({'ok': False, 'errore': 'Google ha chiesto la verifica "non sono un robot"', 'codice': 'captcha'})
                t = pg.evaluate('document.body.innerText') or ''
                if t != ultimo: ultimo, da = t, time.time(); continue
                if (FINE_RISPOSTA in t or FINE_RISPOSTA_EN in t) and time.time() - da >= 4: testo = t; break
            if testo is None: esci({'ok': False, 'errore': 'Google non ha finito di rispondere in tempo', 'codice': 'tempo'})
            # Solo la risposta: dalla domanda ripetuta da Google all'avviso finale.
            j = testo.find(FINE_RISPOSTA) if FINE_RISPOSTA in testo else testo.find(FINE_RISPOSTA_EN)
            corpo = testo[:j]
            coda = domanda[-40:]
            i = corpo.rfind(coda)
            if i >= 0: corpo = corpo[i + len(coda):]
            else:
                i = corpo.rfind(domanda[:60])
                if i >= 0: corpo = corpo[i + len(domanda[:60]):]
            rimandi = pg.evaluate("""() => { const v=new Set();
              for (const a of document.querySelectorAll('a[href*="/goto?url="], a[href^="http"]')) {
                const h = new URL(a.getAttribute('href'), location.origin).href;
                if (h.includes('/goto?url=') || (!h.includes('google.') && !h.includes('gstatic.'))) v.add(h);
              }
              return [...v].slice(0, 25); }""")
            fonti = risolvi(rimandi)
            if not fonti:
                # Senza i cookie della pagina Google a volte non rimanda: si chiede con la sessione di Edge.
                for u in rimandi[:12]:
                    try:
                        r = ctx.request.get(u, max_redirects=0, timeout=8000)
                        loc = r.headers.get('location') or ''
                        if loc.startswith('http') and 'google.' not in loc.split('/')[2] and loc not in fonti: fonti.append(loc)
                    except Exception: pass
                    if len(fonti) >= 8: break
            try: b.close()
            except Exception: pass
            corpo = corpo.replace('[Inizio del testo evidenziato]', '').replace('[Fine del testo evidenziato]', '')
            esci({'ok': True, 'testo': corpo.strip()[:6000], 'fonti': fonti, 'secondi': round(time.time() - t0)})
    except SystemExit: raise
    except Exception as e:
        esci({'ok': False, 'errore': ('Google non disponibile: ' + str(e).splitlines()[0])[:200], 'codice': 'errore'})
    finally:
        chiudi_edge()


if __name__ == '__main__':
    main()
