; SKIPPICDATA.s
; Reads bytes of the picture and does not use them
; $026096-$0260C2
;
; The start of GetUByte.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SKIPPICDATA                                                                               $026096
;
; Reads bytes of the picture and does not use them. It reads parts of at most 256 bytes into a
; buffer on the stack. Thus the position in the picture moves, also if the program has its own
; getPicProc.
;
; In:    D0.L     the number of bytes
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Name:  Apple, Pictures.m.a:2001
; Apple: QuickDraw/Classic/Pictures.m.a:2001-2025
;---------------------------------------------------------------------------------------------------
SKIPPICDATA:
        MOVEM.L   D6-D7,-(SP)
        MOVE.L    #$100,D6                      ; D6 = 256
        SUBA.L    D6,SP
        MOVE.L    D0,D7                         ; D7 = the bytes that remain
        BEQ.S     SKIPPICDATA.IGDONE
SKIPPICDATA.NXTCHNK:
        MOVE.W    D6,D0
        CMP.L     D6,D7
        BGE.S     SKIPPICDATA.IGSIZEOK
        MOVE.W    D7,D0                         ; fewer than 256 bytes
SKIPPICDATA.IGSIZEOK:
        MOVE.L    SP,-(SP)                      ; the buffer
        MOVE.W    D0,-(SP)
        JSR       GETPICDATA(PC)
        SUB.L     D6,D7
        BGT.S     SKIPPICDATA.NXTCHNK
SKIPPICDATA.IGDONE:
        ADDA.L    D6,SP
        MOVEM.L   (SP)+,D6-D7
        RTS
