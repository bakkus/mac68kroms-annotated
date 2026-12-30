; _NMInstall.s
; The body of the trap _NMInstall ($A05E): puts a request at the end of the queue
; $015B90-$015BDE
;
; The start of GetPID.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; _NMInstall                                                                                $015B90
;
; The body of the trap _NMInstall ($A05E): puts a request at the end of the queue. NMTASK does the
; work later, one step in each call of SystemTask. The routine needs no memory, thus an interrupt
; routine can call it.
;
; There is no test for a request that is in the queue at this time.
;
; Name:  Apple, NotificationMgr.c:448
; In:    4(SP).L  the request (NMRec)
; Out:   D0.W  0, or nmTypErr: qType is not nmType
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/NotificationMgr/NotificationMgr.c:443-458 (later: it also calls IdleUpdate)
; Doc:   Inside Macintosh VI, chapter 24; Technical Note 184
;---------------------------------------------------------------------------------------------------
_NMInstall:
        LINK.W    A6,#0
        MOVE.L    A3,-(SP)
        MOVEA.L   8(A6),A3
        MOVEQ     #nmType,D0
        CMP.W     qType(A3),D0
        BEQ.S     _NMInstall.typeOK
        MOVE.W    #nmTypErr,D0
        BRA.S     _NMInstall.done
_NMInstall.typeOK:
        CLR.W     nmFlags(A3)                   ; no step is done
        MOVEQ     #0,D0
        MOVE.L    D0,nmPrivate(A3)              ; no mark record and no icon record
        JSR       GetPID(PC)                    ; the program of the request, for its mark in the Apple menu
        MOVE.W    D0,nmReserved(A3)
        MOVEA.L   BNMQHd,A0
        MOVE.L    A0,-(SP)                      ; the queue of requests is at the start of the globals
        MOVE.L    A3,-(SP)
        JSR       Enqueue(PC)
        MOVEQ     #0,D0
_NMInstall.done:
        MOVEA.L   -4(A6),A3
        UNLK      A6
        RTS
        DC.B      $80+10,'_NMInstall',0         ; the name of the routine for MacsBug
        DC.W      0                             ; the size of the constants after the name
