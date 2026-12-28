#!/bin/sh
# Makes every file in this folder from made-up text. Needs Info-ZIP, gzip, xz, zstd and GNU tar, for example:
#   docker run --rm -v "$PWD:/out" IMAGE sh /out/make.sh
set -e
export TZ=UTC LC_ALL=C.UTF-8
mkdir /tmp/work && cd /tmp/work

mkdir -p letters/old
seq -f 'Dear reader, this is line %g of a made-up letter.' 60 > letters/first.txt
seq -f 'Line %g was written later.' 9 > letters/old/second.txt
printf 'short' > letters/short.txt
: > letters/empty.txt
seq -s ' ' 900 > numbers.txt
find . -exec touch -d '2026-01-02 03:04:06' {} +

zip -qrX /out/letters.zip letters
zip -qrX - letters numbers.txt | cat > /out/streamed.zip
zip -qrXfz /out/zip64.zip letters
zip -qrXP made-up /out/locked.zip letters
zip -qrXZ bzip2 /out/bzip2.zip letters

gzip -c numbers.txt > /out/numbers.gz

xz -T1 -c numbers.txt > /out/numbers.xz
xz -T1 --block-size=1000 --check=sha256 -c numbers.txt > /out/blocks.xz
xz -T1 --x86 --lzma2 -c numbers.txt > /out/x86.xz

zstd -q -c numbers.txt > /out/numbers.zst
for i in $(seq 300); do echo "sample $i of a made-up letter, line $((i * 7))" > /tmp/sample$i; done
zstd -q --train /tmp/sample* --maxdict=2000 -o /tmp/dictionary
zstd -q -D /tmp/dictionary -c letters/first.txt > /out/dictionary.zst

long=$(printf 'a-very-long-name-%.0s' 1 2 3 4 5 6 7 8 9)
echo 'content' > "$long"
ln letters/first.txt linked.txt
ln -s letters/first.txt symlink.txt
for i in 0 3 5 8 11 14 99; do printf 'piece %s' $i | dd of=holes.bin bs=512 seek=$i conv=notrunc status=none; done
find . -exec touch -hd '2026-01-02 03:04:06' {} +
t='tar -b1 --sort=name --owner=me:1000 --group=us:1000'
$t --format=ustar -cf /out/ustar.tar letters linked.txt symlink.txt
$t --format=gnu --sparse --hole-detection=raw -cf /out/gnu.tar "$long" holes.bin letters/short.txt
$t --format=posix --sparse --hole-detection=raw --pax-option=delete=atime,delete=ctime -cf /out/pax.tar "$long" holes.bin letters/short.txt
