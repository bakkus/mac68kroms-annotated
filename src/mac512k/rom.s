; The ROM of the Macintosh 512K (1984), 64K, checksum $28BA4E50.
; Work in progress: initial skeleton for the 64K ROM target.
;
; Build:
;     rom=mac512k base=0x400000
;     m68k-linux-gnu-as -M -m68020 --register-prefix-optional -I src -o $rom.o src/$rom/rom.s
;     m68k-linux-gnu-ld -e 0 -Ttext $base --oformat binary -o $rom.rom $rom.o

        INCLUDE   include/apple.inc
        INCLUDE   include/ours.inc
        INCLUDE   include/lowmem.inc
        INCLUDE   include/traps.inc
