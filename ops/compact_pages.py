"""Convert verified scans to WebP. Preserve text resolution and use continuous tones for illustrations."""
from concurrent.futures import ProcessPoolExecutor
from io import BytesIO
from pathlib import Path
import json
import sys
import numpy as np
from PIL import Image, ImageFilter
from offline_scans import INVENTORY, digest


def encode(image):
    image = image.convert('RGB')
    image.thumbnail((1400, 1400), Image.Resampling.LANCZOS)
    gray = image.convert('L')
    y = np.asarray(gray)
    local = np.asarray(gray.filter(ImageFilter.BoxBlur(8))).astype('int16')
    ink = y < np.clip(local - 22, 125, 190)
    r, g, b = [np.asarray(ch).astype('int16') for ch in image.split()]
    red = (r > g+44) & (r > b+25)
    blue = (b > r+36) & (b > g+20)
    green = (g > r+26) & (g > b+16)
    yellow = (r > b+55) & (g > b+55) & (g > 140)
    color = red | green | blue | yellow
    # Avoid flattening photographs, grey backgrounds and coloured diagrams.
    photo = (np.mean((y < 210) & (y > 110)) > .155 or np.mean(color) > .04
             or np.mean(ink) > .23 or np.mean(ink) < .003)
    if photo:
        image.thumbnail((1040, 1040), Image.Resampling.LANCZOS)
    else:
        palette = np.array([[255,255,255],[15,22,32],[192,28,40],[20,65,166],
                            [0,110,66],[255,229,83],[144,150,156]], dtype=np.uint8)
        text = np.where(red, 2, np.where(blue, 3, np.where(green, 4, 1)))
        indices = np.where(ink | (color & (y < 205)), text,
                           np.where(yellow, 5, np.where(y < 204, 6, 0)))
        image = Image.fromarray(palette[indices])
    data = BytesIO()
    image.save(data, format='WEBP', lossless=not photo, quality=24 if photo else 50, method=3)
    return data.getvalue(), bool(photo)


def convert(item):
    src, dest, name, sha = item
    data = (src/name).read_bytes()
    if digest(data) != sha:
        raise ValueError(name)
    name = name.replace('.jpg', '.webp')
    file = dest/name
    photo = False
    if name.endswith('.webp'):
        with Image.open(BytesIO(data)) as image:
            data, photo = encode(image)
        with Image.open(BytesIO(data)) as result:
            result.load()
            if result.format != 'WEBP':
                raise ValueError(name)
    file.parent.mkdir(exist_ok=True, parents=True)
    file.write_bytes(data)
    return name, digest(data), len(data), photo


def build(src, dest):
    files = json.loads(INVENTORY.read_bytes())
    output = {}
    size = photos = 0
    with ProcessPoolExecutor(4) as pool:
        jobs = ((src, dest, name, sha) for name, sha in files.items())
        for name, sha, length, photo in pool.map(convert, jobs, chunksize=8):
            output[name] = sha
            size += length
            photos += photo
            if len(output) % 500 == 0:
                print(len(output), size, photos, flush=True)
    print('Total', len(output), size, photos, flush=True)
    (dest/'inventory.json').write_text(json.dumps(output))


if __name__ == '__main__':
    build(*map(Path, sys.argv[1:]))
