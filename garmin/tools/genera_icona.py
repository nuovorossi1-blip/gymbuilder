from pathlib import Path
from PIL import Image

RADICE = Path(__file__).resolve().parent.parent.parent
SORGENTE = RADICE / "public" / "icona-app-512.png"
USCITE = {
    "garmin/resources/drawables/launcher_icon.png": 40,
    "garmin/resources-launcher-54/drawables/launcher_icon.png": 54,
    "garmin/resources-launcher-60/drawables/launcher_icon.png": 60,
    "garmin/resources-launcher-65/drawables/launcher_icon.png": 65,
}

img = Image.open(SORGENTE).convert("RGBA")
for rel, n in USCITE.items():
    out = RADICE / rel
    out.parent.mkdir(parents=True, exist_ok=True)
    img.resize((n, n), Image.LANCZOS).save(out)
    print(out, n)
