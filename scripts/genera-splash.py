import argparse, glob, os
from PIL import Image


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--res", required=True)
    ap.add_argument("--logo", required=True)
    ap.add_argument("--sfondo", default="17181A")
    a = ap.parse_args()
    h = a.sfondo
    col = (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)
    logo = Image.open(a.logo).convert("RGBA")
    for path in sorted(glob.glob(os.path.join(a.res, "drawable*", "splash.png"))):
        w, hh = Image.open(path).size
        lw = round(min(w, hh) * 0.4)
        lh = max(1, round(logo.height * lw / logo.width))
        r = logo.resize((lw, lh), Image.LANCZOS)
        t = Image.new("RGBA", (w, hh), col)
        t.alpha_composite(r, ((w - lw) // 2, (hh - lh) // 2))
        t.convert("RGB").save(path)
        print(path, "%dx%d" % (w, hh))


main()
