; Values that are not the same in all ROMs, for the files that this ROM shares with other ROMs.

; The machine
hiIntMask               EQU     $700      ; HardwareEqu.a:690
SCCRBase                EQU     $50F04000 ; HardwareEqu.a:846
SCCWBase                EQU     $50F04000 ; HardwareEqu.a:847
VBase                   EQU     $50F00000 ; HardwareEqu.a:842

; The start of the system
HeapStart               EQU     $1E00     ; HardwarePrivateEqu.a:3299  the start of the first heap
numTbTrap               EQU     $400      ; HardwarePrivateEqu.a:2347  the number of Toolbox traps in the trap table
dfltStackSize           EQU     $6000     ; the first value of DefltStack: SysEqu.a:407 has another value
bootMemEnd              EQU     MemTop    ; the variable with the end of the RAM that CompBootStack divides (our name)

; The resources. The header of a resource has the position of its master pointer in the zone of the ROM resources.
blkPad                  EQU     2         ; the bytes of zero that fill a block of 4*n+2 bytes to a multiple of 4 (our name)
mpPACK7                 EQU     $AC       ; PACK 7 (our name)
mpKCHR0                 EQU     $F4       ; KCHR 0 (our name)
mpKMAP0                 EQU     $FC       ; KMAP 0 (our name)
mpCURS4                 EQU     $124      ; CURS 4 (our name)
mpCURS1                 EQU     $12C      ; CURS 1 (our name)
mpCURS3                 EQU     $134      ; CURS 3 (our name)
mpCURS2                 EQU     $13C      ; CURS 2 (our name)
mpFONT0                 EQU     $144      ; FONT 0 Chicago (our name)
mpFONT393               EQU     $14C      ; FONT 393 (our name)
mpFONT396               EQU     $154      ; FONT 396 (our name)
mpFONT521               EQU     $15C      ; FONT 521 (our name)
mpXPP                   EQU     $DC       ; DRVR 40 .XPP (our name)
mpWDEF1                 EQU     $114      ; WDEF 1 (our name)
mpWDEF0                 EQU     $11C      ; WDEF 0 (our name)
mpFONT384               EQU     $164      ; FONT 384 Geneva (our name)
mpFONT512               EQU     $16C      ; FONT 512 Monaco (our name)
mpFONT12                EQU     $174      ; FONT 12 (our name)
mpsnd1                  EQU     $194      ; snd 1 Brass Horn (our name)

; The driver .XPP
xppVersion              EQU     6         ; the version of the driver (our name)
xppMaxSess              EQU     20        ; the number of sessions that it has space for (our name)
