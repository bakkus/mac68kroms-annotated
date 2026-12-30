; PushVerb.s
; Pushes the transfer mode and the pattern for a verb
;
; The start of StdRect.s also tells about this file.
;
; FAULTS. PushVerb has a fault.

;---------------------------------------------------------------------------------------------------
; PushVerb
;
; Pushes the transfer mode and the pattern for a verb. The standard routines for all shapes use it.
; It does not test the mode of the pen. With a source mode in the pen (0 to 7), RgnBlt uses the
; bitmap also as the source, and not the pattern. In a rectangle this has 4 effects:
;     0, 1, 7       no pixel changes
;     2, 3          the pixels become white
;     4             the pixels change to the opposite color
;     5, 6          the pixels become black
;
; These modes must not draw (Inside Macintosh I-170).
;
; In:    D7.B  the verb: 0 = frame, 1 = paint, 2 = erase, 3 = invert, 4 = fill
;        A3.L  the port
;        A4.L  the QuickDraw globals
; Out:   (SP).L  address of the pattern
;        4(SP).W  the mode
; Uses:  A0
; Apple: QuickDraw/Classic/Rects.m.a:82-117
;---------------------------------------------------------------------------------------------------
PushVerb:
        MOVEA.L   (SP)+,A0
        MOVE.W    #patCopy,-(SP)                ; the mode for erase and fill
        CMPI.B    #paint,D7
        BLE.S     PushVerb.PAINT1               ; frame or paint
        CMPI.B    #invert,D7
        BLT.S     PushVerb.ERASE1               ; erase
        BEQ.S     PushVerb.INVERT1
        PEA       fillPat(A3)                   ; fill
        BRA.S     PushVerb.DONE
PushVerb.ERASE1:
        PEA       bkPat(A3)
        BRA.S     PushVerb.DONE
PushVerb.INVERT1:
        ADDQ.W    #patXor-patCopy,(SP)
        PEA       black(A4)
        BRA.S     PushVerb.DONE
PushVerb.PAINT1:
        MOVE.W    pnMode(A3),(SP)               ; frame and paint use the mode and pattern of the pen
        PEA       pnPat(A3)
PushVerb.DONE:
        JMP       (A0)
