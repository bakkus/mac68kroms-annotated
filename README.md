# mac68kroms-annotated

The ROMs of the 68k Macintoshes as annotated assembly source. Each ROM builds with the m68k binutils of any modern Linux distribution, and the result is identical to the original, byte for byte.

The goal is to cover all the 68k ROMs, one at a time:

| ROM | Mac released | Checksum | Source | Status |
|---|---|---|---|---|
| Macintosh SE | 1987 | `B2E362A8` | [`src/se800k`](src/se800k) | published |
| Macintosh SE FDHD | 1989 | `B306E171` | | next |
| Macintosh Classic | 1990 | `A49F9914` | | next |
| All other 68k Macs | | | | planned |

The annotation was written with AI (Claude) and checked against the ROM bytes, Apple's documentation and other references. It is not perfect: if you find a mistake, open a PR.

To read a ROM, start with its `rom.s`, for example [`src/se800k/rom.s`](src/se800k/rom.s). It explains the conventions and which file covers what.

## Build

Install the m68k binutils:

    sudo dnf install binutils-m68k-linux-gnu      # Fedora
    sudo apt install binutils-m68k-linux-gnu      # Debian, Ubuntu

Then, from the top folder of the repository, for the Macintosh SE:

    m68k-linux-gnu-as -M -m68020 --register-prefix-optional -I src -o se800k.o src/se800k/rom.s
    m68k-linux-gnu-ld -e 0 -Ttext 0x400000 --oformat binary -o se800k.rom se800k.o

`-m68020` is needed for the SE too: its ROM has three `MOVEC` instructions, to check for a 68020 and to handle traps on one.

## Verify

    sha256sum -c se800k.sha256

This prints `se800k.rom: OK`. If you have a dump of your own ROM, you can also compare directly:

    cmp se800k.rom your-dump.rom

No output means that the two are identical.
