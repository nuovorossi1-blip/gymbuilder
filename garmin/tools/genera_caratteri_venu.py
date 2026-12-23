#!/usr/bin/env python3
"""Genera i caratteri bitmap Rajdhani Medium (bordi sfumati, 256 livelli) per il Venu X1 di GymBuilder.

Uso: python garmin/tools/genera_caratteri_venu.py   (richiede Pillow)
Scrive garmin/resources-venux1/fonts (*.fnt, *.png, fonts.xml) e garmin/source-venux1/FontVenuTabelle.mc.
Ripetibile: rigenera tutto ogni volta.
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

GARMIN = Path(__file__).resolve().parent.parent
TTF = GARMIN / "tools" / "font" / "rajdhani" / "Rajdhani-Medium.ttf"
TTF_CARTELLO = GARMIN / "tools" / "font" / "barlow_condensed_extrabold.ttf"
FIAMMA_SRC = GARMIN / "tools" / "fiamma-spettro.png"
USCITA = GARMIN / "resources-venux1" / "fonts"
USCITA_DRAWABLES = GARMIN / "resources-venux1" / "drawables"

# Dal piu' grande al piu' piccolo (altezza in pixel di "0" per i numeri, di "H" per i testi).
CAP_NUMERI = [100, 90, 77, 68, 58, 52, 46, 38, 34]
CAP_TESTO = [43, 37, 32, 28, 26, 24, 20, 18]
CAP_CARTELLO = [52, 46, 40, 34]
CAP_CONTO = 356
CARATTERI_NUM = "0123456789:/-.,%×+ "
CARATTERI_TESTO = (" ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789ÀÁÂÄÈÉÊËÌÍÎÏÒÓÔÖÙÚÛÜÇÑ"
                   "×·/-.,()'&+%…:!?’°\"*=#_")
LARGHEZZA_PAGINA = 512


def glifo(font, ch):
    box = font.getbbox(ch, anchor="ls")
    w, h = box[2] - box[0], box[3] - box[1]
    if w <= 0 or h <= 0:
        return None, box
    img = Image.new("L", (w, h), 0)
    ImageDraw.Draw(img).text((-box[0], -box[1]), ch, font=font, fill=255, anchor="ls")
    return img, box


def dimensione(ttf, cap, campione):
    migliore, diff = 8, 10 ** 9
    for s in range(8, 1000):
        maschera = glifo(ImageFont.truetype(str(ttf), s), campione)[0]
        if maschera is None:
            continue
        riquadro = maschera.point(lambda v: 255 if v >= 128 else 0).getbbox()
        if riquadro is None:
            continue
        alt = riquadro[3] - riquadro[1]
        d = abs(alt - cap)
        if d < diff:
            migliore, diff = s, d
        if alt > cap + 10:
            break
    return migliore


def lati_numeri():
    s = 1000
    font = ImageFont.truetype(str(TTF), s)
    x0 = s // 2
    img0 = Image.new("L", (s * 2, s * 2), 0)
    ImageDraw.Draw(img0).text((x0, s), "0", font=font, fill=255, anchor="ls")
    bb0 = img0.point(lambda v: 255 if v >= 128 else 0).getbbox()
    cap = bb0[3] - bb0[1]
    lati = {}
    for ch in CARATTERI_NUM:
        adv = font.getlength(ch)
        img = Image.new("L", (s * 2, s * 2), 0)
        ImageDraw.Draw(img).text((x0, s), ch, font=font, fill=255, anchor="ls")
        bb = img.point(lambda v: 255 if v >= 128 else 0).getbbox()
        if bb is None:
            lati[ch] = [0, 0]
        else:
            sx = int(round((bb[0] - x0) * 1000 / cap))
            dx = int(round(((x0 + adv) - bb[2]) * 1000 / cap))
            lati[ch] = [sx, dx]
    return lati


def genera(ttf, faccia, nome, cap, caratteri, campione, sopra, sotto):
    s = dimensione(ttf, cap, campione)
    font = ImageFont.truetype(str(ttf), s)
    base = cap + sopra
    voci = []
    for ch in caratteri:
        maschera, box = glifo(font, ch)
        avanza = int(round(font.getlength(ch)))
        if nome == "venu_conto":                 # Garmin: larghezza e avanzamento massimi 255 px; cella = disegno vero
            q = maschera.getbbox()
            maschera = maschera.crop((q[0], 0, q[2], maschera.height))
            box, avanza = (0, box[1], maschera.width, box[3]), maschera.width
        assert avanza <= 255 and (maschera is None or max(maschera.width, 0) <= 255), f"glifo {ch} oltre 255 px"
        voci.append((ord(ch), maschera, box, avanza))
    x = y = 1
    riga = 0
    pos = {}
    for codice, maschera, _box, _adv in voci:
        if maschera is None:
            continue
        w, h = maschera.size
        if x + w + 1 > LARGHEZZA_PAGINA:
            x, y, riga = 1, y + riga + 1, 0
        pos[codice] = (x, y)
        x += w + 1
        riga = max(riga, h)
    alta = y + riga + 1
    pagina = Image.new("L", (LARGHEZZA_PAGINA, alta), 0)
    for codice, maschera, _box, _adv in voci:
        if maschera is not None:
            pagina.paste(maschera, pos[codice])
    pagina.save(USCITA / f"{nome}.png", optimize=True)
    righe = [
        f'info face="{faccia}" size={s} bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing=1,1',
        f"common lineHeight={base + sotto} base={base} scaleW={LARGHEZZA_PAGINA} scaleH={alta} pages=1 packed=0",
        f'page id=0 file="{nome}.png"',
        f"chars count={len(voci)}",
    ]
    for codice, maschera, box, adv in voci:
        if maschera is None:
            righe.append(f"char id={codice} x=0 y=0 width=0 height=0 xoffset=0 yoffset=0 xadvance={adv} page=0 chnl=15")
        else:
            px, py = pos[codice]
            w, h = maschera.size
            righe.append(f"char id={codice} x={px} y={py} width={w} height={h} xoffset={box[0]} "
                         f"yoffset={base + box[1]} xadvance={adv} page=0 chnl=15")
    (USCITA / f"{nome}.fnt").write_text("\n".join(righe) + "\n", encoding="utf-8", newline="\n")
    print(f"{nome:14} size {s:3} base {base:3} pagina {LARGHEZZA_PAGINA}x{alta}")
    return base


def colore_gradiente_titolo(u):
    stop = ((0xFF, 0xC1, 0x5E), (0xF5, 0xA6, 0x23), (0xFF, 0x6B, 0x6B))
    if u <= 0.5:
        a, b, f = stop[0], stop[1], u * 2.0
    else:
        a, b, f = stop[1], stop[2], (u - 0.5) * 2.0
    return (
        int(round(a[0] + (b[0] - a[0]) * f)),
        int(round(a[1] + (b[1] - a[1]) * f)),
        int(round(a[2] + (b[2] - a[2]) * f)),
    )


def genera_titolo():
    s = dimensione(TTF_CARTELLO, 41 * 4, "H")
    font = ImageFont.truetype(str(TTF_CARTELLO), s)
    w_gym = font.getlength("GYM")
    box = font.getbbox("GYMBUILDER", anchor="ls")
    w4 = max(4, ((box[2] - box[0] + 3) // 4) * 4)
    h4 = max(4, ((box[3] - box[1] + 3) // 4) * 4)
    x0, y0 = -box[0], -box[1]

    m_gym = Image.new("L", (w4, h4), 0)
    ImageDraw.Draw(m_gym).text((x0, y0), "GYM", font=font, fill=255, anchor="ls")
    m_bld = Image.new("L", (w4, h4), 0)
    ImageDraw.Draw(m_bld).text((x0 + w_gym, y0), "BUILDER", font=font, fill=255, anchor="ls")

    bb_bld = m_bld.getbbox()
    bx0 = bb_bld[0] if bb_bld is not None else int(round(x0 + w_gym))
    bx1 = bb_bld[2] if bb_bld is not None else w4
    span = max(1, bx1 - 1 - bx0)

    grad = Image.new("RGB", (w4, h4), (0, 0, 0))
    gdraw = ImageDraw.Draw(grad)
    for x in range(bx0, bx1):
        u = max(0.0, min(1.0, (x - bx0) / span))
        gdraw.line([(x, 0), (x, h4 - 1)], fill=colore_gradiente_titolo(u))

    canvas = Image.new("RGB", (w4, h4), (0, 0, 0))
    canvas.paste((255, 255, 255), (0, 0), m_gym)
    canvas.paste(grad, (0, 0), m_bld)
    out = canvas.resize((w4 // 4, h4 // 4), Image.LANCZOS)
    nome = "titolo_venu.png"
    out.save(USCITA_DRAWABLES / nome)
    print(f"{nome:14} {out.width}x{out.height} (4x size {s})")
    return nome


def genera_drawables():
    USCITA_DRAWABLES.mkdir(parents=True, exist_ok=True)
    img = Image.open(FIAMMA_SRC).convert("RGBA")
    riquadro = img.getchannel("A").getbbox()
    if riquadro is not None:
        img = img.crop(riquadro)
    xml = ["<drawables>"]
    for alt in (33, 26):
        larg = max(1, int(round(img.width * alt / img.height)))
        out = img.resize((larg, alt), Image.LANCZOS)
        nome = f"fiamma_{alt}.png"
        out.save(USCITA_DRAWABLES / nome)
        xml.append(f'    <bitmap id="v_spettro_{alt}" filename="{nome}" />')
        print(f"{nome:14} {larg}x{alt}")
    titolo_nome = genera_titolo()
    xml.append(f'    <bitmap id="v_titolo" filename="{titolo_nome}" />')
    xml.append("</drawables>")
    (USCITA_DRAWABLES / "drawables.xml").write_text("\n".join(xml) + "\n", encoding="utf-8", newline="\n")


def main():
    USCITA.mkdir(parents=True, exist_ok=True)
    xml = ["<fonts>"]
    basi = {}
    famiglie = (
        (TTF, "Rajdhani-Medium", "venu_num", CAP_NUMERI, CARATTERI_NUM, "0"),
        (TTF, "Rajdhani-Medium", "venu_txt", CAP_TESTO, CARATTERI_TESTO, "H"),
        (TTF_CARTELLO, "BarlowCondensed-ExtraBold", "venu_cart", CAP_CARTELLO, CARATTERI_TESTO, "H"),
    )
    for ttf, faccia, prefisso, caps, caratteri, campione in famiglie:
        for cap in caps:
            nome = f"{prefisso}_{cap}"
            numeri = campione == "0"
            sopra = 3 if numeri else int(cap * 0.40) + 1          # spazio per gli accenti
            sotto = int(cap * 0.30) + 2
            basi[nome] = genera(ttf, faccia, nome, cap, caratteri, campione, sopra, sotto)
            xml.append(f'    <font id="{nome}" filename="{nome}.fnt" antialias="true" />')

    base_conto = genera(TTF, "Rajdhani-Medium", "venu_conto", CAP_CONTO, "123", "1", 3, int(CAP_CONTO * 0.30) + 2)
    xml.append('    <font id="venu_conto" filename="venu_conto.fnt" antialias="true" />')
    xml.append("</fonts>")
    (USCITA / "fonts.xml").write_text("\n".join(xml) + "\n", encoding="utf-8", newline="\n")

    lati = lati_numeri()
    voci_lati = []
    for ch, (sx, dx) in lati.items():
        chiave = ch.replace("\\", "\\\\").replace('"', '\\"')
        voci_lati.append(f'"{chiave}" => [{sx}, {dx}]')

    mc = ["import Toybox.Lang;", "import Toybox.WatchUi;", "",
          "//! GENERATO da tools/genera_caratteri_venu.py: non modificare a mano.",
          "module FontVenuTabelle {",
          f"    const CAP_NUMERI = [{', '.join(map(str, CAP_NUMERI))}];",
          f"    const CAP_TESTO = [{', '.join(map(str, CAP_TESTO))}];",
          f"    const CAP_CARTELLO = [{', '.join(map(str, CAP_CARTELLO))}];",
          f"    const CAP_CONTO = {CAP_CONTO};",
          f"    const BASE_NUMERI = [{', '.join(str(basi[f'venu_num_{c}']) for c in CAP_NUMERI)}];",
          f"    const BASE_TESTO = [{', '.join(str(basi[f'venu_txt_{c}']) for c in CAP_TESTO)}];",
          f"    const BASE_CARTELLO = [{', '.join(str(basi[f'venu_cart_{c}']) for c in CAP_CARTELLO)}];",
          f"    const BASE_CONTO = {base_conto};",
          f"    const LATI = {{{', '.join(voci_lati)}}};", "",
          "    function id(numeri as Boolean, i as Number) as Lang.ResourceId {"]
    for numeri, prefisso, caps in ((True, "venu_num", CAP_NUMERI), (False, "venu_txt", CAP_TESTO)):
        for i, cap in enumerate(caps):
            mc.append(f"        if ({'numeri' if numeri else '!numeri'} && i == {i}) {{ return Rez.Fonts.{prefisso}_{cap}; }}")
    mc += [f"        return Rez.Fonts.venu_txt_{CAP_TESTO[-1]};", "    }", "",
           "    function idCartello(i as Number) as Lang.ResourceId {"]
    for i, cap in enumerate(CAP_CARTELLO):
        mc.append(f"        if (i == {i}) {{ return Rez.Fonts.venu_cart_{cap}; }}")
    mc += [f"        return Rez.Fonts.venu_cart_{CAP_CARTELLO[-1]};", "    }", "}"]
    (GARMIN / "source-venux1" / "FontVenuTabelle.mc").write_text("\n".join(mc) + "\n", encoding="utf-8", newline="\n")
    genera_drawables()


if __name__ == "__main__":
    main()
