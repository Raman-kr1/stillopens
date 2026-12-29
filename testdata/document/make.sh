#!/bin/sh
# Makes the PDF files for document_tests.blood from made-up content, always the same bytes. From this folder:
#   docker run --rm --network none -v "$PWD":/w -w /w stillopens-ref sh make.sh
# The image has python3 with Pillow 11.1.0 and qpdf 12.2.0.
set -e
python3 -I - <<'P'
# A PDF written by hand: three pages of text, one tiny picture, a title and a description.
words = 'seven small wizards mix a quick potion while the brown fox sleeps under an old lazy bridge'.split()
def page(p):
    rows = [' '.join(words[(p * 5 + r * 3 + i * (r + 1)) % len(words)] for i in range(7)) for r in range(8)]
    return 'BT /F1 12 Tf 40 250 Td 16 TL\n' + ''.join(f'({r} \\({n}\\)) Tj T*\n' for n, r in enumerate(rows)) + 'ET\nq 60 0 0 60 40 40 cm /I1 Do Q\n'
def stream(d, data): return f'<< {d} /Length {len(data)} >>\nstream\n'.encode() + data + b'\nendstream'
picture = bytes((x * 13 * (c + 1) + y * 7) % 256 for y in range(16) for x in range(16) for c in range(3))
about = '''<?xpacket begin="" id="W5M0MpCehiHzreSzNTczkc9d"?>
<x:xmpmeta xmlns:x="adobe:ns:meta/"><rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
<rdf:Description rdf:about="" xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:title>Three made-up pages</dc:title></rdf:Description>
</rdf:RDF></x:xmpmeta>
<?xpacket end="w"?>'''
objects = [b'<< /Type /Catalog /Pages 2 0 R /Metadata 9 0 R >>', b'<< /Type /Pages /Count 3 /Kids [3 0 R 4 0 R 5 0 R] >>']
objects += [f'<< /Type /Page /Parent 2 0 R /MediaBox [0 0 400 300] /Contents {6 + p} 0 R /Resources << /Font << /F1 11 0 R >> /XObject << /I1 10 0 R >> >> >>'.encode() for p in range(3)]
objects += [stream('', page(p).encode()) for p in range(3)]
objects += [stream('/Type /Metadata /Subtype /XML', about.encode())]
objects += [stream('/Type /XObject /Subtype /Image /Width 16 /Height 16 /BitsPerComponent 8 /ColorSpace /DeviceRGB', picture)]
objects += [b'<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>', b'<< /Title (Three made-up pages \\(second draft\\)) /Author (Nobody) >>']
out, places = b'%PDF-1.7\n%\xe2\xe3\xcf\xd3\n', []
for n, o in enumerate(objects): places.append(len(out)); out += f'{n + 1} 0 obj\n'.encode() + o + b'\nendobj\n'
table = len(out)
out += f'xref\n0 {len(objects) + 1}\n0000000000 65535 f \n'.encode() + b''.join(b'%010d 00000 n \n' % p for p in places)
out += f'trailer\n<< /Size {len(objects) + 1} /Root 1 0 R /Info 12 0 R >>\nstartxref\n{table}\n%%EOF\n'.encode()
open('/tmp/source.pdf', 'wb').write(out)
P
qpdf --deterministic-id --object-streams=disable /tmp/source.pdf plain.pdf
qpdf --deterministic-id --object-streams=generate /tmp/source.pdf packed.pdf
qpdf --deterministic-id --object-streams=generate --linearize /tmp/source.pdf web.pdf
qpdf --static-id --static-aes-iv --encrypt "" boss 128 --use-aes=y -- /tmp/source.pdf locked.pdf
python3 -I - <<'P'
# Two JPEG pictures; the second one was added later, behind the first end of the file.
import time
from PIL import Image
def picture(s):
    im = Image.new('RGB', (48, 32))
    im.putdata([((x * 5 + s) % 256, (y * 7 + x) % 256, (x * y + s) % 256) for y in range(32) for x in range(48)])
    return im
day = time.gmtime(0)
picture(0).save('photos.pdf', quality=50, title='First', creationDate=day, modDate=day)
picture(90).save('photos.pdf', quality=50, append=True)
P
for f in *.pdf; do qpdf --check "$f" > /dev/null; mutool info "$f" > /dev/null; done
