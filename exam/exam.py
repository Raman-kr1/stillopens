#!/usr/bin/env python3
"""Tests the program on sample files that other projects collected:   exam.py PROGRAM FOLDER

Prints what the program says about the untouched samples, and how much it finds after healthy ones were
damaged the way disks and copies do it. The result has to stay as it is in expected.txt:

    python3 exam/exam.py ./stillopens /tmp/samples | diff exam/expected.txt -

FOLDER gets the samples, about 500 MB."""
import collections, json, os, random, shutil, subprocess, sys

SAMPLES = {
    'Pillow': ('python-pillow/Pillow', 'bce609f0a3b5c53be113b285872d870ecdc92b4a', '/Tests/images/'),
    'commons-compress': ('apache/commons-compress', '2336ed171aad62d9ee93993b62149813912f9f84', '/src/test/resources/'),
    'exif-samples': ('ianare/exif-samples', '5332a9cf0220e9c6c93f88a187daa90808051e10', '/jpg/'),
    'flac-test-files': ('ietf-wg-cellar/flac-test-files', 'aa7b0c6cf32994c106ae517a08134c28a96ff5b2', '/*'),
    'libwebp-test-data': ('webmproject/libwebp-test-data', '06ddd96e276c2c638a72d39d3c0f340afd61978c', '/*'),
    'pdf.js': ('mozilla/pdf.js', '7d3ced35021fb72cc6838b9e1629fcd2e76fefdf', '/test/pdfs/*.pdf'),
}
# TAR is left out: it has no checksum for the files inside.
KINDS = {'jpg': 'JPEG', 'jpeg': 'JPEG', 'png': 'PNG', 'gif': 'GIF', 'webp': 'WebP', 'pdf': 'PDF', 'flac': 'FLAC',
         'zip': 'ZIP', 'jar': 'ZIP', 'gz': 'GZIP', 'xz': 'XZ', 'zst': 'ZSTD'}
MOST = 40       # files of each kind to damage
BLOCK = 4096    # disks lose whole blocks of this size

program, folder = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
rnd = random.Random(1)

def fetch(name, repo, commit, files):
    d = f'{folder}/{name}'
    if os.path.isdir(d): return
    for a in (['init'], ['remote', 'add', 'origin', f'https://github.com/{repo}'], ['sparse-checkout', 'set', '--no-cone', files],
              ['fetch', '--depth=1', '--filter=blob:none', 'origin', commit], ['checkout', 'FETCH_HEAD']):
        os.makedirs(d, exist_ok=True)
        subprocess.run(['git', '-C', d, '-c', 'advice.detachedHead=false', *a], check=True, stdout=sys.stderr)
    shutil.rmtree(d + '/.git')

def run(*args):
    r = subprocess.run([program, *args], cwd=folder, capture_output=True, text=True, errors='replace')
    if r.returncode > 1 or r.returncode < 0: sys.exit(f'exit code {r.returncode}: {r.stderr}')
    return r.stdout

def read(path):
    with open(f'{folder}/{path}', 'rb') as f: return f.read()

def damage(d, other):
    """Every way to damage `d`, where `other` is another file."""
    place = lambda data: rnd.randrange(1, len(data) // BLOCK) * BLOCK
    a = place(d); yield 'The end is cut off', d[:a]
    a = place(d); yield 'The rest is only zeros', d[:a] + bytes(len(d) - a)
    a = place(d); yield '4 KB in the middle are missing', d[:a] + d[a + BLOCK:]
    a = place(d); yield '4 KB in the middle are zeros', d[:a] + bytes(BLOCK) + d[a + BLOCK:]
    a, b = place(d), place(other); yield '4 KB in the middle come from another file', d[:a] + other[b:b + BLOCK] + d[a + BLOCK:]
    a = rnd.randrange(len(d)); yield 'One single bit has changed', d[:a] + bytes([d[a] ^ 1 << rnd.randrange(8)]) + d[a + 1:]

for name, source in SAMPLES.items(): fetch(name, *source)
files = sorted(os.path.relpath(f'{d}/{f}', folder) for name in SAMPLES for d, _, fs in os.walk(f'{folder}/{name}') for f in fs)
# The program looks twice at a file that is only seconds old, which takes time.
for f in files:
    if not os.path.islink(f'{folder}/{f}'): os.utime(f'{folder}/{f}', (1, 1))

print(run(*SAMPLES))

listed = {json.loads(line).get('path') for line in run('--all', '--json', *SAMPLES).splitlines()}
healthy = collections.defaultdict(list)
for f in files:
    kind = KINDS.get(f.rsplit('.', 1)[-1].lower())
    if kind and f.isascii() and f not in listed and 9000 < os.path.getsize(f'{folder}/{f}') < 3_000_000: healthy[kind].append(f)
chosen = [(kind, f) for kind in sorted(healthy) for f in rnd.sample(healthy[kind], min(MOST, len(healthy[kind])))]

shutil.rmtree(f'{folder}/damaged', ignore_errors=True); os.mkdir(f'{folder}/damaged')
made = {}
for i, (kind, f) in enumerate(chosen):
    d = read(f)
    for j, (how, bad) in enumerate(damage(d, read(rnd.choice(chosen)[1]))):
        if bad == d: continue
        path = f'damaged/{i:03}-{j}.' + f.rsplit('.', 1)[-1]
        with open(f'{folder}/{path}', 'wb') as out: out.write(bad)
        os.utime(f'{folder}/{path}', (1, 1))
        made[path] = how, kind
found = {j['path'] for j in map(json.loads, run('--json', 'damaged', 'damaged').splitlines()) if j.get('result') == 'damaged'}

print('| Damage | Found | Not found |\n|---|---|---|')
for how in dict.fromkeys(how for how, _ in made.values()):
    all_ = [p for p in made if made[p][0] == how]
    missed = collections.Counter(made[p][1] for p in all_ if p not in found)
    print(f'| {how} | {len(all_) - sum(missed.values())} of {len(all_)} |', ', '.join(f'{n} {k}' for k, n in missed.most_common()) or '-', '|')
