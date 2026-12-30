; PushVerb.s
; Pushes the transfer mode and the pattern for a verb
; $01D328-$01D37C
;
; The start of StdRect.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PushVerb                                                                                  $01D328
;
; Pushes the transfer mode and the pattern for a verb. The standard routines for all shapes use it.
;
; For an old port, the pattern is the address of its 8 bytes. A color port has the handle of a
; PixPat in its place, and the pattern is the address of the handle. StretchBits knows the kind from
; the port.
;
; A color port has no PixPat for black. Thus the verb invert writes black into the fill pattern of
; the port.
;
; In:    D7.B  the verb: 0 = frame, 1 = paint, 2 = erase, 3 = invert, 4 = fill
;        A3.L  the port
;        A4.L  the QuickDraw globals
;        A5.L  address of the pointer to the globals. Only invert in a color port reads it
; Out:   (SP).L  address of the pattern or of its handle
;        4(SP).W  the mode
; Uses:  D0-D2, A0, A1. D1 and D2 change only for invert in a color port
; Apple: QuickDraw/Rects.a:383-432
;---------------------------------------------------------------------------------------------------
PushVerb:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVE.W    #patCopy,-(SP)                ; the mode for erase and fill
        CMPI.B    #paint,D7
        BLE.S     PushVerb.PAINT1               ; frame or paint
        CMPI.B    #invert,D7
        BLT.S     PushVerb.ERASE1               ; erase
        BEQ.S     PushVerb.INVERT1
        LEA       fillPat(A3),A1                ; fill
        TST.W     portBits+rowBytes(A3)
        BPL.S     PushVerb.OLDPORT              ; an old port
PushVerb.USEPPAT:
        LEA       fillPixPat(A3),A1             ; the pattern of a color port
PushVerb.OLDPORT:
        MOVE.L    A1,-(SP)
        BRA.S     PushVerb.exit
PushVerb.ERASE1:
        PEA       bkPat(A3)                     ; in a color port, bkPixPat has the same offset
        BRA.S     PushVerb.exit
PushVerb.INVERT1:
        ADDQ.W    #patXor-patCopy,(SP)
        LEA       black(A4),A1                  ; -$10 from the globals
        TST.W     portBits+rowBytes(A3)
        BPL.S     PushVerb.OLDPORT              ; an old port: the black pattern of QuickDraw
        MOVE.L    A0,-(SP)                      ; the return address
        MOVE.L    A1,-(SP)                      ; the argument: black
        MOVEQ     #0,D0                         ; an old pattern, not a PixPat
        JSR       ([$1A8C.W,ZA0,ZA0.W])         ; trap $AB23: SETFILLPAT
        MOVEA.L   (SP)+,A0
        BRA.S     PushVerb.USEPPAT
        ; The mode of the pen, with the pattern bit always set. Thus a source mode in the pen also
        ; draws with the pattern.
PushVerb.PAINT1:
        MOVE.W    pnMode(A3),D0
        OR.W      D0,(SP)
        PEA       pnPat(A3)                     ; in a color port, pnPixPat has the same offset
PushVerb.exit:
        JMP       (A0)
