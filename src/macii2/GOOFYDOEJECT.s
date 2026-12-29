; GOOFYDOEJECT.s
; A jump to DoEject
; $000E92-$000E96
;
; The start of GNEFilter.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GOOFYDOEJECT                                                                              $000E92
;
; A jump to DoEject. The jump in the ROM header goes here.
;
; In:    D1.W  drive number
;        D2.W  who calls: 1 = the eject key or button, 2 = the Disk Switch hook
; Out:   none
; Uses:  D0, A0, and what the routine in EjectNotify changes
; Apple: OS/StartMgr/StartInit.a:1215-1216
;---------------------------------------------------------------------------------------------------
GOOFYDOEJECT:
        JMP       DoEject(PC)
