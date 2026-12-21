#!/usr/bin/env python3
"""Genera i font bitmap (BMFont testo) e le icone per i dispositivi MIP di GymBuilder.

Uso: python garmin/tools/genera_caratteri_mip.py   (richiede Pillow e fontTools)
Scrive in garmin/resources-mip-260 e garmin/resources-mip-218: fonts/*.fnt, fonts/*.png, fonts/fonts.xml,
drawables/*.png, drawables/drawables.xml. Ripetibile: rigenera tutto ogni volta.
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont
from fontTools.ttLib import TTFont  # noqa: F401  (verifica che fontTools sia disponibile)

GARMIN = Path(__file__).resolve().parent.parent
TTF = GARMIN / "tools" / "font" / "rajdhani" / "Rajdhani-Medium.ttf"
FOTO_CUORE = Path(r"C:\Users\Administrator\AppData\Local\Temp\claude\s\572320668909\scratchpad\mail\image_11bf45c5.jpg")
FIAMMA = GARMIN / "resources" / "drawables" / "v_fiamma_40.png"

# nome, sostituisce, vecchia, nuova, h, asc
TABELLE = {
    260: [
        ("mip_xtiny", "FONT_XTINY", 11, 10, 19, 15),
        ("mip_tiny", "FONT_TINY", 17, 17, 29, 23),
        ("mip_small", "FONT_SMALL", 19, 19, 32, 25),
        ("mip_medium", "FONT_MEDIUM", 22, 22, 37, 30),
        ("mip_large", "FONT_LARGE", 24, 24, 40, 32),
        ("mip_num_mild", "FONT_NUMBER_MILD", 27, 27, 45, 36),
        ("mip_num_medium", "FONT_NUMBER_MEDIUM", 32, 31, 53, 42),
        ("mip_num_hot", "FONT_NUMBER_HOT", 49, 42, 89, 71),
        ("mip_num_thai", "FONT_NUMBER_THAI_HOT", 56, 44, 102, 81),
    ],
    218: [
        ("mip_xtiny", "FONT_XTINY", 11, 9, 19, 15),
        ("mip_tiny", "FONT_TINY", 14, 14, 23, 18),
        ("mip_small", "FONT_SMALL", 16, 16, 26, 21),
        ("mip_medium", "FONT_MEDIUM", 19, 19, 32, 25),
        ("mip_large", "FONT_LARGE", 19, 19, 32, 25),
        ("mip_num_mild", "FONT_NUMBER_MILD", 24, 24, 40, 32),
        ("mip_num_medium", "FONT_NUMBER_MEDIUM", 32, 26, 53, 42),
        ("mip_num_hot", "FONT_NUMBER_HOT", 40, 35, 74, 59),
        ("mip_num_thai", "FONT_NUMBER_THAI_HOT", 47, 36, 86, 69),
    ],
}
ALTEZZA_ICONA = {260: 20, 218: 17}

LIVELLI = [("_l1", 1.40), ("_l3", 1.20), ("", 1.00), ("_l5", 0.85), ("_l6", 0.75)]  # indice 0..4; "" = livello 4 (pagina principale)


def sc(v, f):
    return int(v * f + 0.5)

CARATTERI_NUM = "0123456789:/.,-+%' x"
CARATTERI_TESTO = "".join(chr(c) for c in range(32, 127)) + "àèéìòùÀÈÉÌÒÙ°·…’"


def soglia(maschera: Image.Image) -> Image.Image:
    """Copertura 0-255 -> alfa a 2 livelli (255 se >= 128, altrimenti 0)."""
    return maschera.point(lambda v: 255 if v >= 128 else 0)


def glifo(font: ImageFont.FreeTypeFont, ch: str):
    """Ritorna (maschera 2 livelli, bbox rispetto alla linea di base con ancora 'ls')."""
    bbox = font.getbbox(ch, anchor="ls")
    w, h = bbox[2] - bbox[0], bbox[3] - bbox[1]
    if w <= 0 or h <= 0:
        return None, bbox
    img = Image.new("L", (w, h), 0)
    ImageDraw.Draw(img).text((-bbox[0], -bbox[1]), ch, font=font, fill=255, anchor="ls")
    return soglia(img), bbox


def altezza_zero(s: int) -> int:
    font = ImageFont.truetype(str(TTF), s)
    maschera, _ = glifo(font, "0")
    if maschera is None:
        return 0
    box = maschera.getbbox()
    return 0 if box is None else box[3] - box[1]


def scegli_dimensione(nuova: int) -> int:
    migliore, diff_migliore = 6, 10 ** 9
    for s in range(6, 121):
        d = abs(altezza_zero(s) - nuova)
        if d < diff_migliore:
            migliore, diff_migliore = s, d
    return migliore


def genera_font(cartella: Path, nome: str, vecchia: int, nuova: int, h: int, asc: int):
    s = scegli_dimensione(nuova)
    font = ImageFont.truetype(str(TTF), s)
    caratteri = CARATTERI_NUM if nome.startswith("mip_num_") else CARATTERI_TESTO
    base = asc - (vecchia - nuova) // 2

    voci = []  # (codice, maschera|None, bbox, avanzamento)
    for ch in caratteri:
        maschera, bbox = glifo(font, ch)
        voci.append((ord(ch), maschera, bbox, int(round(font.getlength(ch)))))

    # Impaginazione a righe ("shelf"), 1 px di spazio tra i glifi.
    larghezza_pagina = 256
    x = y = riga_h = 1
    pos = {}
    for codice, maschera, _bbox, _adv in voci:
        if maschera is None:
            continue
        w, hh = maschera.size
        if x + w + 1 > larghezza_pagina:
            x = 1
            y += riga_h + 1
            riga_h = 0
        pos[codice] = (x, y)
        x += w + 1
        riga_h = max(riga_h, hh)
    altezza_pagina = y + riga_h + 1
    pagina = Image.new("RGBA", (larghezza_pagina, altezza_pagina), (255, 255, 255, 0))
    for codice, maschera, _bbox, _adv in voci:
        if maschera is None:
            continue
        pagina.paste(Image.merge("RGBA", [Image.new("L", maschera.size, 255)] * 3 + [maschera]), pos[codice])
    pagina.save(cartella / f"{nome}.png")

    righe = [
        f'info face="Rajdhani-Medium" size={s} bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=1 padding=0,0,0,0 spacing=1,1',
        f"common lineHeight={h} base={base} scaleW={larghezza_pagina} scaleH={altezza_pagina} pages=1 packed=0",
        f'page id=0 file="{nome}.png"',
        f"chars count={len(voci)}",
    ]
    for codice, maschera, bbox, adv in voci:
        if maschera is None:
            righe.append(f"char id={codice} x=0 y=0 width=0 height=0 xoffset=0 yoffset=0 xadvance={adv} page=0 chnl=15")
        else:
            px, py = pos[codice]
            w, hh = maschera.size
            righe.append(
                f"char id={codice} x={px} y={py} width={w} height={hh} xoffset={bbox[0]} yoffset={base + bbox[1]} xadvance={adv} page=0 chnl=15"
            )
    (cartella / f"{nome}.fnt").write_text("\n".join(righe) + "\n", encoding="utf-8", newline="\n")

    zero = altezza_zero(s)
    larg_0000 = sum(int(round(font.getlength(c))) for c in "00:00")
    return s, zero, larg_0000


def genera_icone(ris: int, cartella: Path):
    cartella.mkdir(parents=True, exist_ok=True)
    alt = ALTEZZA_ICONA[ris]

    # Cuore: ritaglio dalla foto
    foto = Image.open(FOTO_CUORE).convert("RGB")
    zona = foto.crop((360, 720, 430, 790))
    maschera = Image.new("L", zona.size, 0)
    for yy in range(zona.size[1]):
        for xx in range(zona.size[0]):
            r, g, b = zona.getpixel((xx, yy))
            if r > 180 and g < 90 and b < 90:
                maschera.putpixel((xx, yy), 255)
    box = maschera.getbbox()
    maschera = maschera.crop(box)
    larg = max(1, round(maschera.size[0] * alt / maschera.size[1]))
    maschera = soglia(maschera.resize((larg, alt), Image.LANCZOS))
    cuore = Image.new("RGBA", maschera.size, (255, 0, 0, 0))
    cuore.putalpha(maschera)
    pieno = Image.new("RGBA", maschera.size, (255, 0, 0, 255))
    pieno.putalpha(maschera)
    pieno.save(cartella / "mip_cuore.png")

    # Fiamme: dal png originale
    orig = Image.open(FIAMMA).convert("RGBA")
    alfa = orig.getchannel("A")
    larg = max(1, round(orig.size[0] * alt / orig.size[1]))
    alfa = soglia(alfa.resize((larg, alt), Image.LANCZOS))
    for nome, colore in (("mip_fiamma", (255, 255, 0)), ("mip_fiamma_tot", (255, 170, 0))):
        img = Image.new("RGBA", alfa.size, colore + (255,))
        img.putalpha(alfa)
        img.save(cartella / f"{nome}.png")

    xml = (
        '<drawables xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
        'xsi:noNamespaceSchemaLocation="https://developer.garmin.com/downloads/connect-iq/resources.xsd">\n'
        '    <bitmap id="mip_cuore" filename="mip_cuore.png" dithering="none" />\n'
        '    <bitmap id="mip_fiamma" filename="mip_fiamma.png" dithering="none" />\n'
        '    <bitmap id="mip_fiamma_tot" filename="mip_fiamma_tot.png" dithering="none" />\n'
        "</drawables>\n"
    )
    (cartella / "drawables.xml").write_text(xml, encoding="utf-8", newline="\n")


def genera_tabelle_mc():
    def formatta_matrice(ris: int, campo_idx: int) -> str:
        righe_mat = []
        for _suff, f in LIVELLI:
            valori = [str(sc(riga[campo_idx], f)) for riga in TABELLE[ris]]
            righe_mat.append("[" + ", ".join(valori) + "]")
        return "[" + ", ".join(righe_mat) + "]"

    righe = [
        "import Toybox.Lang;",
        "import Toybox.WatchUi;",
        "",
        "//! GENERATO da tools/genera_caratteri_mip.py: non modificare a mano.",
        "module CaratteriTabelle {",
        "    // [livello 0..4][slot 0..8]; slot: 0 XTINY,1 TINY,2 SMALL,3 MEDIUM,4 LARGE,5 NUMBER_MILD,6 NUMBER_MEDIUM,7 NUMBER_HOT,8 NUMBER_THAI_HOT",
        f"    const ASC_260 = {formatta_matrice(260, 5)};",
        f"    const H_260 = {formatta_matrice(260, 4)};",
        f"    const CIFRE_260 = {formatta_matrice(260, 3)};   // sc(nuova, f)",
        f"    const ASC_218 = {formatta_matrice(218, 5)};",
        f"    const H_218 = {formatta_matrice(218, 4)};",
        f"    const CIFRE_218 = {formatta_matrice(218, 3)};",
        "",
    ]
    righe.append("    function id(livello as Number, slot as Number) as Lang.ResourceId {")
    righe.append("        var p = livello * 9 + slot;")
    for liv_idx, (suffisso, _f) in enumerate(LIVELLI):
        for slot_idx, (nome, *_rest) in enumerate(TABELLE[260]):
            p = liv_idx * 9 + slot_idx
            nome_ris = nome + suffisso
            righe.append(f"        if (p == {p}) {{ return Rez.Fonts.{nome_ris}; }}")
    righe.extend([
        "        return Rez.Fonts.mip_xtiny;",
        "    }",
        "}",
    ])
    (GARMIN / "source-mip" / "CaratteriTabelle.mc").write_text("\n".join(righe) + "\n", encoding="utf-8", newline="\n")


def main():
    for ris, tabella in TABELLE.items():
        radice = GARMIN / f"resources-mip-{ris}"
        cart_font = radice / "fonts"
        cart_font.mkdir(parents=True, exist_ok=True)
        print(f"== {ris} px ==")
        print(f"{'font':20}{'s':>4}{'h(0)':>6}{'w(00:00)':>10}")
        righe = ["<fonts>"]
        for suffisso, f in LIVELLI:
            for nome, _sost, vecchia, nuova, h, asc in tabella:
                nome_font = nome + suffisso
                s, zero, larg = genera_font(cart_font, nome_font, sc(vecchia, f), sc(nuova, f), sc(h, f), sc(asc, f))
                print(f"{nome_font:20}{s:>4}{zero:>6}{larg:>10}")
                righe.append(f'    <font id="{nome_font}" filename="{nome_font}.fnt" antialias="false" />')
        righe.append("</fonts>")
        (cart_font / "fonts.xml").write_text("\n".join(righe) + "\n", encoding="utf-8", newline="\n")
        genera_icone(ris, radice / "drawables")
        print(f"icone: altezza {ALTEZZA_ICONA[ris]} px")
    genera_tabelle_mc()


if __name__ == "__main__":
    main()
