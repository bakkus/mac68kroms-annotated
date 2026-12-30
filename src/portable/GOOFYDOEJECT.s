; GOOFYDOEJECT.s
; A jump to DoEject
; $0009B0-$0009BA
;
; The start of InitIOMgr.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GOOFYDOEJECT                                                                              $0009B0
;
; A jump to DoEject. Eject_MYROM in the ROM header comes here, because DoEject is more than 32 KB
; away from the header.
;
; In:    D1.W  drive number
;        D2.W  who calls: 1 = the eject key or button, 2 = the Disk Switch hook
; Out:   none
; Uses:  D0, A0, and what the routine in EjectNotify changes
; Apple: OS/StartMgr/StartInit.a:1215-1216
;---------------------------------------------------------------------------------------------------
GOOFYDOEJECT:
        ; The jump has a long offset in A0, because a branch of the 68000 has only 16 bits.
        LEA       DoEject-GOOFYDOEJECT.L,A0
        JMP       GOOFYDOEJECT(PC,A0.L)
