# stillopens

Will your files still open? `stillopens` reads the photos, documents, archives, databases and FLAC music in a folder from the first to the last byte and lists the damaged ones, each with a plain reason.

```
$ stillopens ~/Backup
damaged  Documents/invoice.pdf    the end of the file is missing
damaged  Photos/2019/beach.jpg    the end of the file is missing, 62% of the picture is there
damaged  Photos/2021/plan.png     picture data is damaged

4,812 files checked, 3 damaged.
212 files not checked: 207 other types, 5 protected with a password. See them with --all.
```

Old disks, memory cards and interrupted copies damage files without telling anybody, and the next backup keeps the broken copy. Most people notice years later. Run this on a backup or an old disk while a good copy may still exist somewhere else.

- **It changes nothing.** It opens files only for reading, and it never uses the network. (Your system may note when a file was last read.)
- **It needs no preparation.** Other tools compare files with checksums that you saved earlier. This one looks for the proof inside the file itself.
- **It says "damaged" only when the file proves it.** What it can't judge is "not checked", never "damaged".

## What it checks

| Files | What is checked |
|---|---|
| PNG, FLAC, GZIP, XZ, ZSTD | Everything, with the checksums inside the file |
| ZIP, Word, Excel, PowerPoint, OpenDocument, EPUB, JAR | Every file inside, with its checksum |
| JPEG, GIF, WebP | The picture is decoded to the end and must have the right size |
| PDF | Every packed part and picture inside, and the list of parts |
| SQLite databases | Every page, row and index, together with the `-wal` file |
| TAR | The name, size and checksum of every entry |

The content decides what a file is, not its name.

Videos, MP3, HEIC and raw photos are not checked yet. They are counted as "other types", and only an empty one or one full of zeros is listed. So a clean result says nothing about them.

## How to use it

```
stillopens [--all] [--json] [--jobs N] [--] PATH...
```

- `--all` lists every file that was not checked, and why. Without it, other types, files with a password, files that are only in the cloud, and links are just counted.
- `--json` prints one JSON object per line, and a summary at the end.
- `--jobs N` checks N files at the same time. For an old hard disk, `--jobs 1` is often faster and is easier on the disk.

Links in a folder are not followed. The exit code is 0 when nothing is damaged, 1 when a file is damaged or can't be read, and 2 when the check could not start or finish.

On a Mac, folders like Photos, Mail and Downloads are closed to the terminal until you allow it in System Settings, under Privacy & Security > Full Disk Access. A Mac also falls asleep during a long check; `caffeinate -i stillopens PATH` keeps it awake.

## What it can't see

A file that passes is not always perfect:

- **Some kinds have no checksums.** One changed byte in a photo can change a colour, in a database a number, and in a PDF a letter. The file still opens, so nothing is wrong that anybody could prove.
- **TAR archives have no checksum for the files inside.** Pack them with gzip, xz or zstd and everything is checked.
- **A few things are skipped on purpose:** camera data and colour profiles in photos, the film inside a motion photo, song titles, and everything behind a password.

If your files matter, keep checksums or a second copy as well.

## How well it works

2,235 public sample files, among them many strange but healthy ones, were not used while building it. Healthy ones were then damaged the way disks and copies do it. This many were found (TAR left out):

| Damage | Found |
|---|---|
| The end is cut off | 265 of 266 |
| The rest is only zeros | 264 of 266 |
| 4 KB in the middle are missing | 264 of 266 |
| 4 KB in the middle are zeros | 254 of 265 |
| 4 KB in the middle come from another file | 247 of 266 |
| One single bit has changed | 192 of 266 |

False alarms matter more. In all apps and system folders of a Mac, it checked 95,977 files and called 5 damaged: PDF files with a wrong checksum inside, which still open. If it calls a healthy file damaged, please [open an issue](../../issues) and say which program made the file.

That check looked at 663,364 files in 2 minutes, and none of its processes needed more than 264 MB of memory.

## Build it

It is written in [Blood](https://github.com/anomalyco/blood). You need Blood 0.0.26; on Linux also `clang` and `lld`.

```
git clone https://github.com/Raman-kr1/stillopens
cd stillopens
blood build stillopens.main -o stillopens
./stillopens ~/Backup
```

Tested on macOS and Linux, both on ARM processors. `blood test` runs the tests.

Separate processes do the checking. If one of them crashes on a file or never finishes, that costs one file and not the whole run, and the file is on the list.

## License

MIT
