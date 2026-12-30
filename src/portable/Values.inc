; Values that are not the same in all ROMs, for the files that this ROM shares with other ROMs.

; The machine
DBase                   EQU     $F6E1FF   ; HardwarePrivateEqu.a:3284
hiIntMask               EQU     $300      ; HardwareEqu.a:325
SCSIRd                  EQU     $F90000   ; HardwareEqu.a:589
SCSIWr                  EQU     $F90001   ; HardwareEqu.a:590
SCCRBase                EQU     $FD0000   ; the address to read the SCC
SCCWBase                EQU     $FD8000   ; the address to write to the SCC
VBase                   EQU     $F70000   ; HardwareEqu.a:581

; The start of the system
HeapStart               EQU     $1E00     ; HardwarePrivateEqu.a:3299  the start of the first heap
dfltStackSize           EQU     $2000     ; SysEqu.a:407  the first value of DefltStack
bootMemEnd              EQU     BufPtr    ; the variable with the end of the RAM that CompBootStack divides (our name)

; The resources. The header of a resource has the position of its master pointer in the zone of the ROM resources.
blkPad                  EQU     2         ; the bytes of zero that fill a block of 4*n+2 bytes to a multiple of 4 (our name)
mpPACK4                 EQU     $5C       ; PACK 4 (our name)
mpXPP                   EQU     $94       ; DRVR 40 .XPP (our name)
mpWDEF1                 EQU     $EC       ; WDEF 1 (our name)
mpWDEF0                 EQU     $F4       ; WDEF 0 (our name)
mpCURS4                 EQU     $FC       ; CURS 4 (our name)
mpCURS1                 EQU     $104      ; CURS 1 (our name)
mpCURS3                 EQU     $10C      ; CURS 3 (our name)
mpCURS2                 EQU     $114      ; CURS 2 (our name)
mpFONT0                 EQU     $11C      ; FONT 0 Chicago (our name)
mpFONT393               EQU     $124      ; FONT 393 (our name)
mpFONT396               EQU     $12C      ; FONT 396 (our name)
mpFONT521               EQU     $134      ; FONT 521 (our name)
mpFONT384               EQU     $13C      ; FONT 384 Geneva (our name)
mpFONT512               EQU     $144      ; FONT 512 Monaco (our name)
mpFONT12                EQU     $14C      ; FONT 12 (our name)
mpKMAP0                 EQU     $BC       ; KMAP 0 (our name)
mpsnd1                  EQU     $154      ; snd 1 Brass Horn (our name)

; The driver .XPP
xppVersion              EQU     7         ; the version of the driver (our name)
xppMaxSess              EQU     10        ; the number of sessions that it has space for (our name)
