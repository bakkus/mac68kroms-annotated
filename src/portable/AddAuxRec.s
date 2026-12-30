; AddAuxRec.s
; Makes sure that a queue of mark records or icon records has a free record at its end
; $01597C-$0159C0
;
; The start of GetPID.s also tells about this file.
;
; FAULTS. AddAuxRec has a fault.

;---------------------------------------------------------------------------------------------------
; AddAuxRec                                                                                 $01597C
;
; Makes sure that a queue of mark records or icon records has a free record at its end. NMTASK calls
; it with the interrupts on, because it needs memory of the system heap.
;
; FAULT: there is no test of the result of NewSCPtr. Without memory, Enqueue puts address 0 at the
;        end of the queue. The next record then does not get a link from the records before it, and
;        it writes its address at address 0. The code that starts at the front of the queue
;        does not find this record. Thus its icon does not come. Its mark comes, but does not go
;        away with the request, and a new Apple menu does not get it.
;
; Name:  Apple, NotificationMgr.c:326
; In:    4(SP).L  size of a new record
;        8(SP).L  the queue
; Out:   none
; Uses:  D0, A0, A1
; Apple: Toolbox/NotificationMgr/NotificationMgr.c:324-333
;---------------------------------------------------------------------------------------------------
AddAuxRec:
        LINK.W    A6,#0
        MOVEM.L   A3-A4,-(SP)
        MOVEA.L   $C(A6),A4                     ; A4 = the queue
        MOVE.L    A4,-(SP)
        JSR       GetFreeAux(PC)
        TST.L     D0
        ADDQ.L    #4,SP
        BNE.S     AddAuxRec.done                ; there is a free one
        MOVE.L    8(A6),-(SP)                   ; the size
        JSR       NewSCPtr(PC)                  ; all bytes are 0, thus the type is 0: free
        MOVEA.L   D0,A3
        MOVE.L    A4,-(SP)
        MOVE.L    A3,-(SP)
        JSR       Enqueue(PC)                   ; at the end of the queue
        LEA       $C(SP),SP
AddAuxRec.done:
        MOVEM.L   -8(A6),A3-A4
        UNLK      A6
        RTS
        DC.B      $80+9,'AddAuxRec'             ; the name of the routine for MacsBug
        DC.W      0                             ; the size of the constants after the name
