#!/bin/sh
# Makes every file in this folder from made-up content. Needs Python with Pillow, and cwebp and img2webp, for example:
#   docker run --rm -v "$PWD:/out" IMAGE sh /out/make.sh
set -e
cd "$(dirname "$0")"
python3 - <<'END'
import random, struct, zlib
from PIL import Image, ImageDraw, ImageFilter

random.seed(1)

def drawing(width, height, step):
    im = Image.new('RGB', (width, height), (20 * step, 90, 140))
    draw = ImageDraw.Draw(im)
    for i in range(5):
        x, y = (i * width // 6 + 3 * step) % width, i * height // 7
        draw.ellipse((x, y, x + width // 3, y + height // 2), fill=(50 * i, 255 - 40 * i, 60 * step % 255))
    return im

def grainy(width, height):
    grain = Image.frombytes('RGB', (width, height), random.randbytes(width * height * 3)).filter(ImageFilter.GaussianBlur(1))
    return Image.blend(drawing(width, height, 2), grain, 0.5)

def part(name, body):
    return struct.pack('>I', len(body)) + name + body + struct.pack('>I', zlib.crc32(name + body))

# Pillow writes ordinary PNG and GIF files.
steps = [drawing(20, 16, step) for step in range(3)]
grainy(24, 16).save('plain.png')
steps[0].save('animation.png', save_all=True, append_images=steps[1:], duration=80)
colors = [step.quantize(16) for step in steps]
colors[0].save('plain.gif')
colors[0].save('animation.gif', save_all=True, append_images=colors[1:], duration=80, loop=0)

# A PNG with a color table and every common kind of extra information.
rows = b''.join(b'\0' + bytes((x * y) % 8 for x in range(20)) for y in range(15))
open('extras.png', 'wb').write(
    b'\x89PNG\r\n\x1a\n' + part(b'IHDR', struct.pack('>IIBBBBB', 20, 15, 8, 3, 0, 0, 0))
    + part(b'gAMA', struct.pack('>I', 45455)) + part(b'iCCP', b'made up\0\0' + zlib.compress(b'a color profile'))
    + part(b'PLTE', random.randbytes(24)) + part(b'tRNS', b'\x80') + part(b'pHYs', struct.pack('>IIB', 2835, 2835, 1))
    + part(b'IDAT', zlib.compress(rows)) + part(b'tEXt', b'Title\0made up')
    + part(b'iTXt', b'Comment\0\1\0\0\0' + zlib.compress(b'made up, too')) + part(b'IEND', b''))

# The variant that Apple's tools put into apps: a part of its own in front, and packed data without
# header and checksum.
rows = b''.join(b'\1' + random.randbytes(4 * 12) for y in range(10))
pack = zlib.compressobj(9, zlib.DEFLATED, -15)
open('apple.png', 'wb').write(
    b'\x89PNG\r\n\x1a\n' + part(b'CgBI', b'\x50\x00\x20\x02') + part(b'IHDR', struct.pack('>IIBBBBB', 12, 10, 8, 6, 0, 0, 0))
    + part(b'IDAT', pack.compress(rows) + pack.flush()) + part(b'IEND', b''))

# Pictures for the WebP tools.
grainy(36, 28).save('/tmp/grainy.png')
steps[1].save('/tmp/drawing.png')
shade = Image.new('L', (20, 16), 255)
ImageDraw.Draw(shade).ellipse((4, 3, 15, 12), fill=90)
steps[1].putalpha(shade)
steps[1].save('/tmp/shaded.png')
for i, step in enumerate(steps):
    step.convert('RGB').save(f'/tmp/step{i}.png')
END
cwebp -quiet -q 80 /tmp/grainy.png -o lossy.webp
cwebp -quiet -lossless /tmp/drawing.png -o lossless.webp
cwebp -quiet -q 60 /tmp/shaded.png -o shaded.webp
img2webp -loop 0 -lossy -q 60 -d 80 /tmp/step0.png -lossless -d 80 /tmp/step1.png -lossy -q 60 -d 80 /tmp/step2.png -o animation.webp > /dev/null 2>&1
