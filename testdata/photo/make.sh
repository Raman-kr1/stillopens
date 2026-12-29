#!/bin/sh
# Makes the photos for photo_tests.blood from a drawn picture, always the same bytes. From this folder:
#   docker run --rm --network none -v "$PWD":/w -w /w stillopens-ref sh make.sh
# The image has cjpeg from libjpeg-turbo 2.1.5 and python3 with Pillow 11.1.0. That cjpeg can't write 12 bits,
# so deep.jpg was made with cjpeg 3.2.1:
#   sh make.sh deep
set -e
work=$(mktemp -d)

# A sky, a hill, a sun and some noise. 61 and 45 aren't multiples of 8, so the last blocks are only partly used.
awk 'BEGIN {
    w = 61; h = 45; print "P3", w, h, 255
    for (y = 0; y < h; y++) for (x = 0; x < w; x++) {
        n = (n * 1103 + 12345) % 65536; r = 90 + y; g = 140 + y; b = 230 - y
        if ((x - 44) * (x - 44) + (y - 12) * (y - 12) < 60) { r = 255; g = 240; b = 90 }
        if (y > 30 - x / 5) { r = 40 + n % 50; g = 110 + n % 60; b = 30 + x }
        print r, g, b
    }
}' > "$work/photo.ppm"

if [ "$1" = deep ]; then
    cjpeg -precision 12 -quality 10 -outfile deep.jpg "$work/photo.ppm"
    exit
fi

cjpeg -quality 75 -outfile plain.jpg "$work/photo.ppm"
cjpeg -quality 75 -progressive -outfile layers.jpg "$work/photo.ppm"
cjpeg -quality 75 -progressive -restart 3B -outfile layers_parts.jpg "$work/photo.ppm"
cjpeg -quality 60 -optimize -sample 2x1 -restart 2B -outfile parts.jpg "$work/photo.ppm"
cjpeg -quality 60 -grayscale -optimize -outfile grey.jpg "$work/photo.ppm"

# Each colour in a scan of its own.
printf '0;\n1;\n2;\n' > "$work/scans"
cjpeg -quality 60 -sample 4x1 -scans "$work/scans" -outfile separate.jpg "$work/photo.ppm"

# As small as a picture can be.
printf 'P3 1 1 255 200 100 50\n' > "$work/dot.ppm"
cjpeg -optimize -outfile dot.jpg "$work/dot.ppm"

# For printing, and with everything a camera adds, full of bytes that look like the marks between the parts.
python3 -I - "$work/photo.ppm" <<'P'
import sys
from PIL import Image
picture = Image.open(sys.argv[1])
marks = b'\xff\xd8\xff\xd9\xff\xda\xff\xff\x00' * 9
picture.convert('CMYK').save('print.jpg', quality=60, optimize=True)
picture.crop((20, 0, 50, 30)).save('camera.jpg', quality=98, subsampling=0, exif=b'Exif\0\0II*\0\x08\0\0\0\0\0' + marks, icc_profile=marks, comment=marks)
P
