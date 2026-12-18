import argparse, os
from PIL import Image, ImageDraw
import numpy as np

BOX = (186, 186, 838, 838)
D = 652


def crea_cerchio(src):
    img = Image.open(src).convert("RGBA").crop(BOX)
    m = Image.new("L", (D * 4, D * 4), 0)
    ImageDraw.Draw(m).ellipse((0, 0, D * 4 - 1, D * 4 - 1), fill=255)
    m = m.resize((D, D), Image.LANCZOS)
    img.putalpha(m)
    return img


def crea_simbolo(src, box, bg_hex=None):
    x0, y0, x1, y1 = box
    im = Image.open(src).convert("RGB").crop((x0 - 12, y0 - 12, x1 + 12, y1 + 12))
    px = np.asarray(im, dtype=np.float64)
    bg = np.array([23, 24, 26], dtype=np.float64)
    d = np.abs(px - bg).sum(axis=2)
    a = np.clip((d - 24) / 70, 0, 1)
    c = np.clip((px - bg * (1 - a)[..., None]) / np.maximum(a, 0.004)[..., None], 0, 255)
    out = np.dstack([c, a * 255]).round().astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def adatta(simbolo, tela, lato, fondo):
    t = Image.new("RGBA", (tela, tela), fondo)
    w, h = simbolo.size
    k = lato / max(w, h)
    r = simbolo.resize((max(1, round(w * k)), max(1, round(h * k))), Image.LANCZOS)
    t.alpha_composite(r, ((tela - r.width) // 2, (tela - r.height) // 2))
    return t


def disco(simbolo, diam, colore):
    m = Image.new("RGBA", (diam * 4, diam * 4), (0, 0, 0, 0))
    ImageDraw.Draw(m).ellipse((0, 0, diam * 4 - 1, diam * 4 - 1), fill=colore)
    m = m.resize((diam, diam), Image.LANCZOS)
    w, h = simbolo.size
    k = round(diam * 0.66) / max(w, h)
    r = simbolo.resize((max(1, round(w * k)), max(1, round(h * k))), Image.LANCZOS)
    m.alpha_composite(r, ((diam - r.width) // 2, (diam - r.height) // 2))
    return m


def componi(cerchio, tela, diam, nero):
    bg = (0, 0, 0, 255) if nero else (0, 0, 0, 0)
    c = Image.new("RGBA", (tela, tela), bg)
    r = cerchio.resize((diam, diam), Image.LANCZOS)
    o = (tela - diam) // 2
    c.alpha_composite(r, (o, o))
    return c


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--sorgente", required=True)
    ap.add_argument("--res", required=True)
    ap.add_argument("--public", required=True)
    ap.add_argument("--prefisso", required=True)
    ap.add_argument("--simbolo")
    ap.add_argument("--sfondo")
    a = ap.parse_args()
    cer = None if a.simbolo else crea_cerchio(a.sorgente)
    out = []

    def salva(img, path):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        img.save(path)
        out.append((path, img.size))

    if a.simbolo:
        box = tuple(int(v) for v in a.simbolo.split(","))
        h = a.sfondo or "17181A"
        col = (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)
        sim = crea_simbolo(a.sorgente, box)
        tr = (0, 0, 0, 0)
        for d, f in [("mdpi", 1), ("hdpi", 1.5), ("xhdpi", 2), ("xxhdpi", 3), ("xxxhdpi", 4)]:
            base = os.path.join(a.res, "mipmap-" + d)
            salva(adatta(sim, round(108 * f), round(58 * f), tr), os.path.join(base, "ic_launcher_foreground.png"))
            salva(disco(sim, round(48 * f), col), os.path.join(base, "ic_launcher_round.png"))
            t = round(48 * f)
            salva(adatta(sim, t, round(t * 0.66), col), os.path.join(base, "ic_launcher.png"))
        p = a.prefisso
        salva(disco(sim, 192, col), os.path.join(a.public, p + "-192.png"))
        salva(disco(sim, 512, col), os.path.join(a.public, p + "-512.png"))
        salva(adatta(sim, 512, 330, col), os.path.join(a.public, p + "-maskable-512.png"))
        salva(adatta(sim, 180, 118, col), os.path.join(a.public, p + "-apple-180.png"))
        _k = 480 / max(sim.size)
        salva(sim.resize((max(1, round(sim.width * _k)), max(1, round(sim.height * _k))), Image.LANCZOS), os.path.join(a.public, "logo-app.png"))
        for path, s in out:
            print(path, "%dx%d" % s)
        return
    for d, f in [("mdpi", 1), ("hdpi", 1.5), ("xhdpi", 2), ("xxhdpi", 3), ("xxxhdpi", 4)]:
        base = os.path.join(a.res, "mipmap-" + d)
        salva(componi(cer, round(108 * f), round(66 * f), False), os.path.join(base, "ic_launcher_foreground.png"))
        salva(componi(cer, round(48 * f), round(48 * f), False), os.path.join(base, "ic_launcher_round.png"))
        salva(componi(cer, round(48 * f), round(44 * f), True), os.path.join(base, "ic_launcher.png"))
    p = a.prefisso
    salva(componi(cer, 192, 192, False), os.path.join(a.public, p + "-192.png"))
    salva(componi(cer, 512, 512, False), os.path.join(a.public, p + "-512.png"))
    salva(componi(cer, 512, 410, True), os.path.join(a.public, p + "-maskable-512.png"))
    salva(componi(cer, 180, 172, True), os.path.join(a.public, p + "-apple-180.png"))
    for path, s in out:
        print(path, "%dx%d" % s)


main()
