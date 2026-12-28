#!/bin/sh
# Makes every file in this folder from made-up sound. Needs Python and flac, for example:
#   docker run --rm -v "$PWD:/out" IMAGE sh /out/make.sh
set -e
cd "$(dirname "$0")"
python3 - <<'END'
import math, random, struct, wave, zlib

random.seed(1)

def sound(name, samples, rate, channels, width):
    top = 1 << (8 * width - 1)
    out = b''
    for i in range(samples):
        for channel in range(channels):
            v = int((math.sin(i * 0.06 + channel) * 0.5 + random.uniform(-0.01, 0.01)) * top)
            out += bytes([v + 128]) if width == 1 else v.to_bytes(width, 'little', signed=True)
    with wave.open(f'/tmp/{name}.wav', 'wb') as w:
        w.setnchannels(channels)
        w.setsampwidth(width)
        w.setframerate(rate)
        w.writeframes(out)

sound('mono', 500, 8000, 1, 1)
sound('stereo', 300, 44100, 2, 2)
sound('fine', 100, 96000, 2, 3)

# Very quiet: every second number is -8, which looks like the start of a FLAC block.
with wave.open('/tmp/quiet.wav', 'wb') as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(44100)
    w.writeframes(b''.join(struct.pack('<hh', -8, random.randint(-9, 9)) for i in range(100)))

def part(name, body):
    return struct.pack('>I', len(body)) + name + body + struct.pack('>I', zlib.crc32(name + body))

open('/tmp/cover.png', 'wb').write(b'\x89PNG\r\n\x1a\n' + part(b'IHDR', struct.pack('>IIBBBBB', 2, 2, 8, 0, 0, 0, 0))
    + part(b'IDAT', zlib.compress(b'\0\1\2\0\3\4')) + part(b'IEND', b''))
END
flac -s -f -b 192 --no-padding /tmp/mono.wav -o mono.flac
flac -s -f -8 -b 128 -S 3x --padding=9 /tmp/stereo.wav -o stereo.flac
flac -s -f -0 -b 48 --no-padding /tmp/fine.wav -o fine.flac
flac -s -f -b 128 --no-padding -T 'TITLE=made up' --picture=/tmp/cover.png /tmp/stereo.wav -o tags.flac
flac -s -f -l 0 -b 80 --no-padding --disable-fixed-subframes --disable-constant-subframes /tmp/quiet.wav -o unpacked.flac
# To a pipe: the length and the MD5 stay unknown.
tail -c 1200 /tmp/stereo.wav | flac -s -c -b 128 --no-padding --force-raw-format --endian=little --sign=signed --channels=2 --bps=16 --sample-rate=44100 - > pipe.flac
# Old programs put MP3 tags in front of the sound and behind it.
python3 - <<'END'
title = b'TIT2\0\0\0\x08\0\0\0made up'
open('id3.flac', 'wb').write(b'ID3\x03\0\0\0\0\0' + bytes([len(title) + 20]) + title + bytes(20)
    + open('mono.flac', 'rb').read() + b'TAG' + b'made up'.ljust(125, b'\0'))
END
