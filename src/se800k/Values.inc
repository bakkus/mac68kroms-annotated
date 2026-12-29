; Values that are not the same in all ROMs. Each ROM has a file with this name, or uses that of the SE.
; The SE, the SE FDHD and the Classic have the same values.

; The machine
DBase                   EQU     $DFE1FF   ; HardwarePrivateEqu.a:3047
hiIntMask               EQU     $300      ; HardwareEqu.a:325
SCCRBase                EQU     $9FFFF8   ; HardwareEqu.a:396
SCCWBase                EQU     $BFFFF9   ; HardwareEqu.a:397
SCSIRd                  EQU     $5FF000   ; HardwareEqu.a:501
SCSIWr                  EQU     $5FF001   ; HardwareEqu.a:502
VBase                   EQU     $EFE1FE   ; HardwareEqu.a:391

; The start of the system
HeapStart               EQU     $1600     ; HardwarePrivateEqu.a:3181  the start of the first heap
numTbTrap               EQU     $200      ; HardwarePrivateEqu.a:3055  the number of Toolbox traps in the trap table
dfltStackSize           EQU     $2000     ; SysEqu.a:407  the first value of DefltStack
bootMemEnd              EQU     MemTop    ; the variable with the end of the RAM that CompBootStack divides (our name)

; The resources. The header of a resource has the position of its master pointer in the zone of the ROM resources.
blkPad                  EQU     0         ; the bytes of zero that fill a block of 4*n+2 bytes to a multiple of 4 (our name)
mpPACK4                 EQU     $58       ; PACK 4 (our name)
mpPACK7                 EQU     $5C       ; PACK 7 (our name)
mpKCHR0                 EQU     $88       ; KCHR 0 (our name)
mpKMAP0                 EQU     $8C       ; KMAP 0 (our name)
mpCURS4                 EQU     $A0       ; CURS 4 (our name)
mpCURS1                 EQU     $A4       ; CURS 1 (our name)
mpCURS3                 EQU     $A8       ; CURS 3 (our name)
mpCURS2                 EQU     $AC       ; CURS 2 (our name)
mpFONT0                 EQU     $B4       ; FONT 0 Chicago (our name)
mpFONT393               EQU     $B8       ; FONT 393 (our name)
mpFONT396               EQU     $BC       ; FONT 396 (our name)
mpFONT521               EQU     $C0       ; FONT 521 (our name)
