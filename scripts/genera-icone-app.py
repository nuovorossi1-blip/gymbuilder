import argparse, os
from PIL import Image, ImageDraw

BOX = (186, 186, 838, 838)
D = 652


def crea_cerchio(src):
    img = Image.open(src).convert("RGBA").crop(BOX)
    m = Image.new("L", (D * 4, D * 4), 0)
    ImageDraw.Draw(m).ellipse((0, 0, D * 4 - 1, D * 4 - 1), fill=255)
    m = m.resize((D, D), Image.LANCZOS)
    img.putalpha(m)
    return img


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
    a = ap.parse_args()
    cer = crea_cerchio(a.sorgente)
    out = []

    def salva(img, path):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        img.save(path)
        out.append((path, img.size))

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
