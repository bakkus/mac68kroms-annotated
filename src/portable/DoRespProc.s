; DoRespProc.s
; Step 5, the last step of a request: its response procedure
; $0163DC-$01642E
;
; The start of GetPID.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; DoRespProc                                                                                $0163DC
;
; Step 5, the last step of a request: its response procedure. The flag comes first, because the
; procedure can remove the request and dispose of it.
;
; Name:  Apple, NotificationMgr.c:771
; In:    4(SP).L  the request (NMRec)
;        8(SP).L  the interrupt level before NMTASK
; Out:   none
; Uses:  D0, D1, A0, and what the response procedure changes, but not D3-D7 and A2-A4
; Apple: Toolbox/NotificationMgr/NotificationMgr.c:769-783
; Doc:   Inside Macintosh VI, chapter 24
;---------------------------------------------------------------------------------------------------
DoRespProc:
        LINK.W    A6,#0
        MOVEM.L   A3-A4,-(SP)
        MOVEA.L   8(A6),A4
        MOVEA.L   nmResp(A4),A3
        ORI.W     #nmfRespDone,nmFlags(A4)
        MOVE.L    A3,D0
        BEQ.S     DoRespProc.done               ; no procedure
        CMPA.L    #-1,A3                        ; -1: only remove the request
        BNE.S     DoRespProc.call
        MOVE.L    A4,-(SP)
        JSR       NMRemove(PC)
        ADDQ.L    #4,SP
        BRA.S     DoRespProc.done
DoRespProc.call:
        MOVE.L    $C(A6),-(SP)                  ; interrupts on
        JSR       spl(PC)
        MOVE.L    A4,-(SP)                      ; the argument of the procedure
        JSR       (A3)
        ADDQ.L    #4,SP                         ; the argument of spl: a Pascal procedure removes its argument
DoRespProc.done:
        MOVEM.L   -8(A6),A3-A4
        UNLK      A6
        RTS
        DC.B      $80+10,'DoRespProc',0         ; the name of the routine for MacsBug
        DC.W      0                             ; the size of the constants after the name
