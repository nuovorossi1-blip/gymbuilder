#!/usr/bin/env python3
"""Genera i caratteri bitmap (4 livelli, antialias) e le icone della tela MIP (260 e 218 px).

Uso: python tools/genera_tela_mip.py   (richiede Pillow)
Scrive resources-mip-260 e resources-mip-218 (prefisso tela_, accodando fonts.xml e drawables.xml)
e source-mip/FontMipTabelle.mc. Ripetibile: rigenera tutto ogni volta.
"""
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

GARMIN = Path(__file__).resolve().parent.parent
TTF_RAJDHANI = GARMIN / "tools" / "font" / "rajdhani" / "Rajdhani-Medium.ttf"
TTF_ROBOTO = GARMIN / "tools" / "font" / "roboto_regular.ttf"
TTF_BARLOW = GARMIN / "tools" / "font" / "barlow_condensed_extrabold.ttf"
FIAMMA_SRC = GARMIN / "tools" / "fiamma-spettro.png"

RISOLUZIONI = (260, 218)

CAP_NUM = [84, 72, 66, 62, 53, 48, 45, 41, 36, 34, 28]
CAP_TESTO = [40, 30, 28, 26, 24, 22, 20, 17, 15]
CAP_ETIC = [20, 19, 17, 15, 13]
CAP_CART = [50, 44, 38, 32]
CAP_CONTO = 325

CARATTERI_NUM = "0123456789:/-.,%×+ "
CARATTERI_TESTO = (
    " ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789ÀÁÂÄÈÉÊËÌÍÎÏÒÓÔÖÙÚÛÜÇÑ"
    "×·/-.,()'&+%…:!?’°\"*=#_"
)
CARATTERI_ETIC = CARATTERI_TESTO + "abcdefghijklmnopqrstuvwxyz"

CUORE_CAPS = [33, 27, 22, 16]
FIAMMA_CAPS = [35, 31]

# Punti del cuore di TelaVenu.puntiCuore() nel quadrato unitario.
CURVE_CUORE = [
    (0.5, 0.94, 0.35, 0.75, 0.0, 0.53, 0.0, 0.28),
    (0.0, 0.28, 0.0, -0.01, 0.35, -0.06, 0.5, 0.2),
    (0.5, 0.2, 0.65, -0.06, 1.0, -0.01, 1.0, 0.28),
    (1.0, 0.28, 1.0, 0.53, 0.65, 0.75, 0.5, 0.94),
]

LIVELLI_4 = (0, 85, 170, 255)


def quantizza_canale(v: int) -> int:
    """Porta un canale 0..255 ai 4 livelli MIP (0, 85, 170, 255)."""
    if v < 43:
        return 0
    if v < 128:
        return 85
    if v < 213:
        return 170
    return 255


def scala_px(val: int, larghezza: int, minimo: int = 1) -> int:
    return max(minimo, int(round(val * larghezza / 454.0)))


def render_glifo(ttf: Path, s: float, ch: str, scala_ss: int = 1):
    """Restituisce (maschera_L_4livelli|None, xoffset, yoffset_da_base, avanzamento)."""
    s_eff = round(s * scala_ss) if scala_ss > 1 else s
    font = ImageFont.truetype(str(ttf), s_eff)
    adv = int(round(font.getlength(ch) / scala_ss))
    box = font.getbbox(ch, anchor="ls")
    if box[2] <= box[0] or box[3] <= box[1]:
        return None, 0, 0, adv
    if scala_ss == 1:
        w, h = box[2] - box[0], box[3] - box[1]
        img = Image.new("L", (w, h), 0)
        ImageDraw.Draw(img).text((-box[0], -box[1]), ch, font=font, fill=255, anchor="ls")
        q = img.point(quantizza_canale)
        bb = q.getbbox()
        if bb is None:
            return None, 0, 0, adv
        return q.crop(bb), box[0] + bb[0], box[1] + bb[1], adv
    x0 = math.floor(box[0] / scala_ss) - 1
    y0 = math.floor(box[1] / scala_ss) - 1
    x1 = math.ceil(box[2] / scala_ss) + 1
    y1 = math.ceil(box[3] / scala_ss) + 1
    img = Image.new("L", ((x1 - x0) * scala_ss, (y1 - y0) * scala_ss), 0)
    ImageDraw.Draw(img).text((-x0 * scala_ss, -y0 * scala_ss), ch, font=font, fill=255, anchor="ls")
    small = img.resize((x1 - x0, y1 - y0), Image.LANCZOS).point(quantizza_canale)
    bb = small.getbbox()
    if bb is None:
        return None, 0, 0, adv
    return small.crop(bb), x0 + bb[0], y0 + bb[1], adv


def cerca_corpo(ttf: Path, px_target: int, campione: str):
    """Cerca il corpo (passi di 0,25) che produce l'altezza esatta della maiuscola.

    Usa FreeType diretto finche' raggiunge diff == 0; ripiega su supersampling 8x per le misure
    intermedie saltate dall'hinting di FreeType.
    """
    max_step = max(240, int(px_target * 8) + 80)
    for scala_ss in (1, 8):
        for step in range(24, max_step):
            s = step * 0.25
            maschera, _xo, _yo, _adv = render_glifo(ttf, s, campione, scala_ss)
            if maschera is None:
                continue
            alt = maschera.height
            if alt == px_target:
                return s, scala_ss, alt
            if alt > px_target + 3:
                break
    raise RuntimeError(f"Impossibile ottenere cap={px_target} px per {ttf.name} ('{campione}')")


def lati_numeri():
    """Spazi vuoti [sinistra, destra] in millesimi di cap per centrare il disegno vero dei numeri."""
    s = 1000
    font = ImageFont.truetype(str(TTF_RAJDHANI), s)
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


def genera_font(uscita: Path, ttf: Path, faccia: str, nome: str, px_target: int,
                caratteri: str, campione: str, sopra_fisso: int | None, solo_disegno: bool):
    s, scala_ss, px_ottenuto = cerca_corpo(ttf, px_target, campione)
    assert px_ottenuto == px_target, f"{nome}: chiesto {px_target}, ottenuto {px_ottenuto}"

    voci = []
    min_yo = 0
    max_bot = 0
    for ch in caratteri:
        maschera, xo, yo, adv = render_glifo(ttf, s, ch, scala_ss)
        if solo_disegno and maschera is not None:
            xo = 0
            adv = maschera.width
        assert adv <= 255 and (maschera is None or maschera.width <= 255), (
            f"{nome} glifo '{ch}' oltre 255 px (w={maschera.width if maschera else 0}, adv={adv})"
        )
        if maschera is not None:
            min_yo = min(min_yo, yo)
            max_bot = max(max_bot, yo + maschera.height)
        voci.append((ord(ch), maschera, xo, yo, adv))

    sopra = sopra_fisso if sopra_fisso is not None else (int(px_target * 0.40) + 1)
    if px_target + sopra + min_yo < 0:
        sopra = -min_yo - px_target
    sotto = max(int(px_target * 0.30) + 2, max_bot)
    base = px_target + sopra
    line_h = base + sotto

    larghezza_pagina = 512 if px_target > 40 else 256
    x = y = 1
    riga = 0
    pos = {}
    for codice, maschera, _xo, _yo, _adv in voci:
        if maschera is None:
            continue
        w, h = maschera.size
        if x + w + 1 > larghezza_pagina:
            x, y, riga = 1, y + riga + 1, 0
        pos[codice] = (x, y)
        x += w + 1
        riga = max(riga, h)
    alta = y + riga + 1
    pagina = Image.new("L", (larghezza_pagina, alta), 0)
    for codice, maschera, _xo, _yo, _adv in voci:
        if maschera is not None:
            pagina.paste(maschera, pos[codice])
    pagina.save(uscita / f"{nome}.png", optimize=True)

    righe = [
        f'info face="{faccia}" size={int(round(s))} bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing=1,1',
        f"common lineHeight={line_h} base={base} scaleW={larghezza_pagina} scaleH={alta} pages=1 packed=0",
        f'page id=0 file="{nome}.png"',
        f"chars count={len(voci)}",
    ]
    for codice, maschera, xo, yo, adv in voci:
        if maschera is None:
            righe.append(f"char id={codice} x=0 y=0 width=0 height=0 xoffset=0 yoffset=0 xadvance={adv} page=0 chnl=15")
        else:
            px, py = pos[codice]
            w, h = maschera.size
            yoff = base + yo
            assert 0 <= yoff and yoff + h <= line_h, f"{nome} char {codice} fuori lineHeight"
            righe.append(
                f"char id={codice} x={px} y={py} width={w} height={h} xoffset={xo} "
                f"yoffset={yoff} xadvance={adv} page=0 chnl=15"
            )
    (uscita / f"{nome}.fnt").write_text("\n".join(righe) + "\n", encoding="utf-8", newline="\n")
    diff = abs(px_ottenuto - px_target)
    print(f"  {nome:15} chiesto={px_target:3} ottenuto={px_ottenuto:3} diff={diff} (s={s:g}, ss={scala_ss}x, base={base:3})")
    return px_ottenuto, base


def accoda_xml(percorso: Path, tag_radice: str, prefisso_id: str, nuove_righe: list[str]):
    """Aggiorna in coda [percorso] sostituendo eventuali vecchie voci [prefisso_id]* senza toccare il resto."""
    testo = percorso.read_text(encoding="utf-8")
    tag_chiusura = f"</{tag_radice}>"
    righe_esistenti = [
        r for r in testo.splitlines()
        if tag_chiusura not in r and f'id="{prefisso_id}' not in r
    ]
    righe_out = righe_esistenti + nuove_righe + [tag_chiusura]
    percorso.write_text("\n".join(righe_out) + "\n", encoding="utf-8", newline="\n")


def punti_cuore() -> list[tuple[float, float]]:
    out = []
    for c in CURVE_CUORE:
        for k in range(8):
            t = k / 8.0
            u = 1.0 - t
            a = u * u * u
            b = 3.0 * u * u * t
            d = 3.0 * u * t * t
            e = t * t * t
            out.append((
                a * c[0] + b * c[2] + d * c[4] + e * c[6],
                a * c[1] + b * c[3] + d * c[5] + e * c[7],
            ))
    return out


def quantizza_rgb_su_nero(rgba: Image.Image) -> Image.Image:
    """Fonde su nero e porta ogni canale RGB ai 4 livelli (0, 85, 170, 255), senza trasparenza."""
    sfondo = Image.new("RGBA", rgba.size, (0, 0, 0, 255))
    comp = Image.alpha_composite(sfondo, rgba).convert("RGB")
    r, g, b = comp.split()
    return Image.merge("RGB", (r.point(quantizza_canale), g.point(quantizza_canale), b.point(quantizza_canale)))


def genera_titolo(ris: int, cartella: Path) -> None:
    """Genera tela_titolo.png: GYM bianco, BUILDER #FFAA00 pieno su nero (4 livelli per canale)."""
    cartella.mkdir(parents=True, exist_ok=True)
    cap_px = 15 if ris >= 240 else 13
    s, scala_ss, px_ott = cerca_corpo(TTF_BARLOW, cap_px, "H")
    assert px_ott == cap_px, f"tela_titolo: chiesto {cap_px}, ottenuto {px_ott}"
    s_eff = round(s * scala_ss) if scala_ss > 1 else s
    font = ImageFont.truetype(str(TTF_BARLOW), s_eff)

    b_tot = font.getbbox("GYMBUILDER", anchor="ls")
    x_builder = font.getlength("GYM")
    x0 = math.floor(b_tot[0] / scala_ss) - 1
    y0 = math.floor(b_tot[1] / scala_ss) - 1
    x1 = math.ceil(b_tot[2] / scala_ss) + 1
    y1 = math.ceil(b_tot[3] / scala_ss) + 1
    w_hi = (x1 - x0) * scala_ss
    h_hi = (y1 - y0) * scala_ss

    m_gym = Image.new("L", (w_hi, h_hi), 0)
    ImageDraw.Draw(m_gym).text((-x0 * scala_ss, -y0 * scala_ss), "GYM", font=font, fill=255, anchor="ls")
    m_bld = Image.new("L", (w_hi, h_hi), 0)
    ImageDraw.Draw(m_bld).text((-x0 * scala_ss + x_builder, -y0 * scala_ss), "BUILDER", font=font, fill=255, anchor="ls")

    if scala_ss > 1:
        m_gym = m_gym.resize((x1 - x0, y1 - y0), Image.LANCZOS)
        m_bld = m_bld.resize((x1 - x0, y1 - y0), Image.LANCZOS)

    sfondo = Image.new("RGBA", m_gym.size, (0, 0, 0, 255))
    lay_gym = Image.new("RGBA", m_gym.size, (0xFF, 0xFF, 0xFF, 0))
    lay_gym.putalpha(m_gym)
    lay_bld = Image.new("RGBA", m_bld.size, (0xFF, 0xAA, 0x00, 0))
    lay_bld.putalpha(m_bld)
    comp = Image.alpha_composite(Image.alpha_composite(sfondo, lay_gym), lay_bld).convert("RGB")
    r, g, b = comp.split()
    out = Image.merge("RGB", (r.point(quantizza_canale), g.point(quantizza_canale), b.point(quantizza_canale)))
    bb = out.getbbox()
    if bb is not None:
        out = out.crop(bb)
    out.save(cartella / "tela_titolo.png", optimize=True)
    print(f"  {'tela_titolo':15} {out.width}x{out.height} (cap={px_ott})")


def genera_icone(ris: int, cartella: Path):
    cartella.mkdir(parents=True, exist_ok=True)
    voci_xml = []

    # Cuore: poligono di TelaVenu.puntiCuore colorato #FF5555 su fondo nero
    lato_hi = 512
    pts = [(x * lato_hi, y * lato_hi) for x, y in punti_cuore()]
    maschera_hi = Image.new("L", (lato_hi, lato_hi), 0)
    ImageDraw.Draw(maschera_hi).polygon(pts, fill=255)
    bb_c = maschera_hi.getbbox()
    maschera_crop = maschera_hi.crop(bb_c)
    cuore_hi = Image.new("RGBA", maschera_crop.size, (0xFF, 0x55, 0x55, 0))
    cuore_hi.putalpha(maschera_crop)

    px_cuori = []
    for cap in CUORE_CAPS:
        alt = scala_px(cap, ris)
        larg = max(1, int(round(cuore_hi.width * alt / cuore_hi.height)))
        out = quantizza_rgb_su_nero(cuore_hi.resize((larg, alt), Image.LANCZOS))
        nome = f"tela_cuore_{cap}"
        out.save(cartella / f"{nome}.png", optimize=True)
        voci_xml.append(f'    <bitmap id="{nome}" filename="{nome}.png" dithering="none" />')
        px_cuori.append(alt)
        print(f"  {nome:15} {larg}x{alt}")

    # Fiamma: ritagliata da tools/fiamma-spettro.png
    fiamma = Image.open(FIAMMA_SRC).convert("RGBA")
    bb_f = fiamma.getchannel("A").getbbox()
    if bb_f is not None:
        fiamma = fiamma.crop(bb_f)

    px_fiamme = []
    for cap in FIAMMA_CAPS:
        alt = scala_px(cap, ris)
        larg = max(1, int(round(fiamma.width * alt / fiamma.height)))
        # Un solo colore pieno (#FFAA00) dove la copertura e' almeno il 50%, nero altrove.
        maschera = fiamma.resize((larg, alt), Image.LANCZOS).getchannel("A").point(lambda a: 255 if a >= 128 else 0)
        out = Image.new("RGB", (larg, alt), (0, 0, 0))
        out.paste((0xFF, 0xAA, 0x00), mask=maschera)
        nome = f"tela_fiamma_{cap}"
        out.save(cartella / f"{nome}.png", optimize=True)
        voci_xml.append(f'    <bitmap id="{nome}" filename="{nome}.png" dithering="none" />')
        px_fiamme.append(alt)
        print(f"  {nome:15} {larg}x{alt}")

    genera_titolo(ris, cartella)
    voci_xml.append('    <bitmap id="tela_titolo" filename="tela_titolo.png" dithering="none" />')

    accoda_xml(cartella / "drawables.xml", "drawables", "tela_", voci_xml)
    return px_cuori, px_fiamme


def genera_tabelle_mc(dati_ris: dict, lati: dict):
    voci_lati = []
    for ch, (sx, dx) in lati.items():
        chiave = ch.replace("\\", "\\\\").replace('"', '\\"')
        voci_lati.append(f'"{chiave}" => [{sx}, {dx}]')

    def arr(vals):
        return "[" + ", ".join(str(v) for v in vals) + "]"

    mc = [
        "import Toybox.Lang;",
        "import Toybox.WatchUi;",
        "",
        "//! GENERATO da tools/genera_tela_mip.py: non modificare a mano.",
        "module FontMipTabelle {",
        f"    const CAP_NUM = {arr(CAP_NUM)};",
        f"    const CAP_TESTO = {arr(CAP_TESTO)};",
        f"    const CAP_ETIC = {arr(CAP_ETIC)};",
        f"    const CAP_CART = {arr(CAP_CART)};",
        f"    const CAP_CONTO = {CAP_CONTO};",
        f"    const CAP_CUORI = {arr(CUORE_CAPS)};",
        f"    const CAP_FIAMME = {arr(FIAMMA_CAPS)};",
        "",
    ]
    for ris in RISOLUZIONI:
        d = dati_ris[ris]
        mc += [
            f"    const PX_NUM_{ris} = {arr(d['num_px'])};",
            f"    const BASE_NUM_{ris} = {arr(d['num_base'])};",
            f"    const PX_TESTO_{ris} = {arr(d['txt_px'])};",
            f"    const BASE_TESTO_{ris} = {arr(d['txt_base'])};",
            f"    const PX_ETIC_{ris} = {arr(d['etic_px'])};",
            f"    const BASE_ETIC_{ris} = {arr(d['etic_base'])};",
            f"    const PX_CART_{ris} = {arr(d['cart_px'])};",
            f"    const BASE_CART_{ris} = {arr(d['cart_base'])};",
            f"    const PX_CONTO_{ris} = {d['conto_px']};",
            f"    const BASE_CONTO_{ris} = {d['conto_base']};",
            f"    const PX_CUORI_{ris} = {arr(d['cuori_px'])};",
            f"    const PX_FIAMME_{ris} = {arr(d['fiamme_px'])};",
            "",
        ]
    mc.append(f"    const LATI = {{{', '.join(voci_lati)}}};")
    mc.append("")

    for nome_fn, prefisso, caps in (
        ("idNum", "tela_num", CAP_NUM),
        ("idTesto", "tela_txt", CAP_TESTO),
        ("idEtic", "tela_etic", CAP_ETIC),
        ("idCart", "tela_cart", CAP_CART),
    ):
        mc.append(f"    function {nome_fn}(i as Number) as Lang.ResourceId {{")
        for idx, cap in enumerate(caps):
            mc.append(f"        if (i == {idx}) {{ return Rez.Fonts.{prefisso}_{cap}; }}")
        mc.append(f"        return Rez.Fonts.{prefisso}_{caps[-1]};")
        mc.append("    }")
        mc.append("")

    mc.append("    function idCuore(i as Number) as Lang.ResourceId {")
    for idx, cap in enumerate(CUORE_CAPS):
        mc.append(f"        if (i == {idx}) {{ return Rez.Drawables.tela_cuore_{cap}; }}")
    mc.append(f"        return Rez.Drawables.tela_cuore_{CUORE_CAPS[-1]};")
    mc.append("    }")
    mc.append("")
    mc.append("    function idFiamma(i as Number) as Lang.ResourceId {")
    for idx, cap in enumerate(FIAMMA_CAPS):
        mc.append(f"        if (i == {idx}) {{ return Rez.Drawables.tela_fiamma_{cap}; }}")
    mc.append(f"        return Rez.Drawables.tela_fiamma_{FIAMMA_CAPS[-1]};")
    mc.append("    }")
    mc.append("}")

    (GARMIN / "source-mip" / "FontMipTabelle.mc").write_text("\n".join(mc) + "\n", encoding="utf-8", newline="\n")


def main():
    dati_ris = {}
    diff_max = 0
    for ris in RISOLUZIONI:
        print(f"== {ris} px (k={ris / 454.0:.5f}) ==")
        radice = GARMIN / f"resources-mip-{ris}"
        cart_font = radice / "fonts"
        cart_font.mkdir(parents=True, exist_ok=True)
        voci_xml = []
        d = {
            "num_px": [], "num_base": [],
            "txt_px": [], "txt_base": [],
            "etic_px": [], "etic_base": [],
            "cart_px": [], "cart_base": [],
        }

        famiglie = (
            ("num", TTF_RAJDHANI, "Rajdhani-Medium", "tela_num", CAP_NUM, CARATTERI_NUM, "0", 3, 1, False),
            ("txt", TTF_RAJDHANI, "Rajdhani-Medium", "tela_txt", CAP_TESTO, CARATTERI_TESTO, "H", None, 1, False),
            ("etic", TTF_ROBOTO, "Roboto-Regular", "tela_etic", CAP_ETIC, CARATTERI_ETIC, "H", None, 9, False),
            ("cart", TTF_BARLOW, "BarlowCondensed-ExtraBold", "tela_cart", CAP_CART, CARATTERI_TESTO, "H", None, 1, False),
        )
        for chiave, ttf, faccia, prefisso, caps, caratteri, campione, sopra_fisso, minimo, solo_disegno in famiglie:
            for cap in caps:
                px_chiesto = scala_px(cap, ris, minimo)
                nome = f"{prefisso}_{cap}"
                px_ott, base = genera_font(cart_font, ttf, faccia, nome, px_chiesto, caratteri, campione, sopra_fisso, solo_disegno)
                diff_max = max(diff_max, abs(px_ott - px_chiesto))
                d[f"{chiave}_px"].append(px_ott)
                d[f"{chiave}_base"].append(base)
                voci_xml.append(f'    <font id="{nome}" filename="{nome}.fnt" antialias="true" />')

        px_conto = scala_px(CAP_CONTO, ris)
        conto_ott, conto_base = genera_font(
            cart_font, TTF_RAJDHANI, "Rajdhani-Medium", "tela_conto", px_conto, "123", "1", 3, True
        )
        diff_max = max(diff_max, abs(conto_ott - px_conto))
        d["conto_px"] = conto_ott
        d["conto_base"] = conto_base
        voci_xml.append('    <font id="tela_conto" filename="tela_conto.fnt" antialias="true" />')

        accoda_xml(cart_font / "fonts.xml", "fonts", "tela_", voci_xml)
        cuori_px, fiamme_px = genera_icone(ris, radice / "drawables")
        d["cuori_px"] = cuori_px
        d["fiamme_px"] = fiamme_px
        dati_ris[ris] = d

    lati = lati_numeri()
    genera_tabelle_mc(dati_ris, lati)
    print(f"Fatto. Differenza massima: {diff_max} px.")
    assert diff_max == 0, f"Differenza massima non nulla: {diff_max} px"


if __name__ == "__main__":
    main()
