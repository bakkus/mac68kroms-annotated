; FLUSHAPPLNM.s
; Removes the requests that are in the memory of the program: from ApplZone to BufPtr, thus also in
; its stack and its global variables
; $015CD4-$015D3C
;
; The start of GetPID.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; FLUSHAPPLNM                                                                               $015CD4
;
; Removes the requests that are in the memory of the program: from ApplZone to BufPtr, thus also in
; its stack and its global variables. VIAZINIT calls it before a new program gets this memory,
; because the queue is then a list of bad addresses.
;
; Name:  Apple, NotificationMgr.c:492
; In:    none
; Out:   none
; Uses:  D0, D1, A0
; Apple: Toolbox/NotificationMgr/NotificationMgr.c:488-510
;---------------------------------------------------------------------------------------------------
FLUSHAPPLNM:
        LINK.W    A6,#0
        MOVEM.L   D7/A3-A4,-(SP)
        MOVE.L    SysZone,D0
        CMP.L     ApplZone,D0
        BEQ.S     FLUSHAPPLNM.done              ; there is only the system heap: at the start of the machine
        JSR       disable(PC)                   ; interrupts off. D7 = the old level
        MOVE.L    D0,D7
        MOVEA.L   BNMQHd,A0
        MOVEA.L   qHead(A0),A3                  ; the first request
        BRA.S     FLUSHAPPLNM.test
FLUSHAPPLNM.look:
        MOVEA.L   (A3),A4                       ; A4 = the next one, before NMRemove
        MOVE.L    BufPtr,-(SP)                  ; the end of the range
        MOVE.L    ApplZone,-(SP)
        MOVE.L    A3,-(SP)
        JSR       AddrInRange(PC)
        TST.B     D0
        LEA       $C(SP),SP
        BEQ.S     FLUSHAPPLNM.next              ; not in the memory of the program
        MOVE.L    A3,-(SP)
        JSR       NMRemove(PC)
        ADDQ.L    #4,SP
FLUSHAPPLNM.next:
        MOVEA.L   A4,A3
FLUSHAPPLNM.test:
        MOVE.L    A3,D0
        BNE.S     FLUSHAPPLNM.look
        MOVE.L    D7,-(SP)
        JSR       spl(PC)                       ; the level before disable
        ADDQ.L    #4,SP
FLUSHAPPLNM.done:
        MOVEM.L   -$C(A6),D7/A3-A4
        UNLK      A6
        RTS
        DC.B      $80+11,'FLUSHAPPLNM'          ; the name of the routine for MacsBug
        DC.W      0                             ; the size of the constants after the name
