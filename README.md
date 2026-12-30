# mac68kroms-annotated

The ROMs of the 68k Macintoshes as annotated assembly source. Each ROM builds with the m68k binutils of any modern Linux distribution, and the result is identical to the original, byte for byte.

The goal is to cover all the 68k ROMs, one at a time:

| ROM | Mac released | Checksum | Source | Status |
|---|---|---|---|---|
| Macintosh SE | 1987 | `B2E362A8` | [`src/se800k`](src/se800k) | published |
| Macintosh II (version 2) | 1987 | `9779D2C4` | [`src/macii2`](src/macii2) | published |
| Macintosh SE FDHD | 1989 | `B306E171` | [`src/sefdhd`](src/sefdhd) | published |
| Macintosh Portable | 1989 | `96CA3846` | [`src/portable`](src/portable) | published |
| Macintosh Classic | 1990 | `A49F9914` | [`src/classic`](src/classic) | published |
| All other 68k Macs | | | | planned |

The annotation was written with AI (Claude) and checked against the ROM bytes, Apple's documentation and [other references](#references). It is not perfect: if you find a mistake, open a PR.

To read a ROM, start with its `rom.s`, for example [`src/se800k/rom.s`](src/se800k/rom.s). It explains the conventions and lists the files by subject. The other ROMs have only the files that differ from the SE, and take the rest from `src/se800k`. For the SE FDHD and the Classic that is most of the ROM. The Mac II has mostly files of its own: a 68020, NuBus slots and Color QuickDraw are new there. The Portable also has mostly files of its own, for example for its battery and its sleep state, and takes the rest from the SE and the Mac II.

## Files

The source files follow Apple's official ROM maps: each module in the map is one file with the name of that module, and `rom.s` includes the files in ROM order. Only upper and lower case can differ, because the maps have most names in capitals.

The maps do not cover everything. For example, they leave out much of the code that was new in the Classic. A file for such a part has `not in Apple's map` beside its line in `rom.s`. The SE FDHD has no map of its own, so its files follow the map of the SE.

## Build

Install the m68k binutils:

    sudo dnf install binutils-m68k-linux-gnu      # Fedora
    sudo apt install binutils-m68k-linux-gnu      # Debian, Ubuntu

Then, from the top folder of the repository, choose a ROM and build it:

    rom=se800k base=0x400000        # or rom=sefdhd, or rom=classic
    m68k-linux-gnu-as -M -m68020 --register-prefix-optional -I src -o $rom.o src/$rom/rom.s
    m68k-linux-gnu-ld -e 0 -Ttext $base --oformat binary -o $rom.rom $rom.o

The Mac II and the Portable have their ROMs at different addresses. For them, the first line is one of these:

    rom=macii2 base=0x40800000
    rom=portable base=0x900000

`-m68020` is needed for all of them. The SE, the SE FDHD and the Classic have a 68000, but their ROMs have three `MOVEC` instructions, to check for a 68020 and to handle traps on one. The Portable also has a 68000, and its ROM has more code for a 68020.

## Verify

    sha256sum -c $rom.sha256

This prints the name of the ROM and `OK`, for example `se800k.rom: OK`. If you have a dump of your own ROM, you can also compare directly:

    cmp $rom.rom your-dump.rom

No output means that the two are identical.

### Reference ROMs

The original ROMs are available at <https://archive.org/details/macroms>.

| ROM | Date | Size | Checksum | MD5 |
|---|---|---|---|---|
| `se800k` | 1987-03 | 256 KB | `B2E362A8` | `9fb38bdcc0d53d9d380897ee53dc1322` |
| `macii2` | 1987-12 | 256 KB | `9779D2C4` | `66223be1497460f1e60885eeb35e03cc` |
| `sefdhd` | 1989-08 | 256 KB | `B306E171` | `886444d7abc1185112391b8656c7e448` |
| `portable` | 1989-07 | 256 KB | `96CA3846` | `29cbf05694b611b9d340dceabc91600a` |
| `classic` | 1990-10 | 512 KB | `A49F9914` | `c229bb677cb41b84b780c9e38a09173e` |

The date is the release of the Mac, but for the Mac II it is the date of this version of the ROM, and for the Portable it is the date in the ROM. The checksum is the first four bytes of the ROM.

## References

The bytes of the ROM decide what is true. The sources below are leads.

| In a comment | Where it comes from |
|---|---|
| `Apple: OS/HFS/TFS.a:1256-1295` | Apple's source of 1994: the file and lines, below `base/SuperMarioProj.1994-02-09/` in [elliotnunn/supermario](https://github.com/elliotnunn/supermario). It is later than these ROMs, so the code can differ. |
| `Apple: QuickDraw 1984, ...` | Apple's original QuickDraw source, [published by the Computer History Museum](https://computerhistory.org/blog/macpaint-and-quickdraw-source-code/) |
| `Map: ...` | Apple's ROM maps from MPW 3.5, in [cy384/68k-mac-rom-maps](https://github.com/cy384/68k-mac-rom-maps) |
| `Name: Apple, TFS.a:123` | The name comes from Apple's source |
| `Name: ours` | No official name known - a name was inferred from the code and created for this project |
| `Doc: ...` | The book or data sheet that is named there |
