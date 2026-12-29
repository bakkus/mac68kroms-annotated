; JmpTblInit.s
; Fills a table of addresses in RAM from a table of 16-bit offsets in ROM
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; JmpTblInit
;
; Fills a table of addresses in RAM from a table of 16-bit offsets in ROM. Each offset is the
; distance from the start of the ROM table. JMPTBL2 is an entry to continue with more offsets from
; the same base. InitCrsrMgr of the Mac II uses it. The SE and the Portable do not use it.
;
; In:    A0.L  the table of offsets in ROM
;        A1.L  the table in RAM, 4 bytes for each address
;        D1.W  the number of addresses, less 1
; Out:   A0.L  the end of the offsets
;        A1.L  the end of the addresses
; Uses:  D0-D2, A0, A1
; Apple: OS/StartMgr/StartInit.a:2269-2275
;---------------------------------------------------------------------------------------------------
JmpTblInit:
        MOVE.L    A0,D0                         ; the base
JMPTBL2:
        MOVEQ     #0,D2                         ; the offset is unsigned: 0 to $FFFF
        MOVE.W    (A0)+,D2
        ADD.L     D0,D2
        MOVE.L    D2,(A1)+
        DBF       D1,JMPTBL2
        RTS
