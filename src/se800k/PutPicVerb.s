; PutPicVerb.s
; Records the fields of the port that a verb uses
;
; The start of StdComment.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PutPicVerb
;
; Records the fields of the port that a verb uses, if they are different from the last state in the
; picture. Each field has its own opcode. The standard routines call this before they record an
; object.
;
;        frame   pen size, pen mode, pen pattern
;        paint   pen mode, pen pattern
;        erase   background pattern
;        invert  no field
;        fill    fill pattern
;
; PROCEDURE PutPicVerb(verb: GrafVerb)
;
; In:    4(SP).B  the verb
;        (A5).L   address of the QuickDraw globals. The port must have an open picture
; Out:   none
; Uses:  D0, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:2645-2735
;---------------------------------------------------------------------------------------------------
PutPicVerb:
        LINK.W    A6,#0
        MOVEM.L   D5-D7/A3-A4,-(SP)
        MOVEA.L   (A5),A4
        MOVEA.L   (A4),A3                       ; A3 = thePort
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4                       ; A4 = the last state in the picture
        MOVE.B    ppvVerb(A6),D7
        CMPI.B    #paint,D7
        BLT.S     PutPicVerb.FRAME1             ; frame
        BEQ.W     PutPicVerb.PAINT1
        CMPI.B    #invert,D7
        BEQ.W     PutPicVerb.DONE               ; invert: no field
        BLT.S     PutPicVerb.ERASE1             ; erase
        ; fill: the fill pattern, opcode $0A.
        MOVE.L    fillPat(A3),D5
        MOVE.L    fillPat+4(A3),D6
        CMP.L     picFillPat(A4),D5
        BNE.S     PutPicVerb.newFillPat
        CMP.L     picFillPat+4(A4),D6
        BEQ.W     PutPicVerb.DONE               ; no change
PutPicVerb.newFillPat:
        MOVE.L    D5,picFillPat(A4)
        MOVE.L    D6,picFillPat+4(A4)
        MOVEQ     #$A,D0
        JSR       DPutPicByte(PC)
        PEA       fillPat(A3)
        JSR       PutPicPat(PC)
        BRA.W     PutPicVerb.DONE
        ; erase: the background pattern, opcode $02.
PutPicVerb.ERASE1:
        MOVE.L    bkPat(A3),D5
        MOVE.L    bkPat+4(A3),D6
        CMP.L     picBkPat(A4),D5
        BNE.S     PutPicVerb.NEWBK
        CMP.L     picBkPat+4(A4),D6
        BEQ.W     PutPicVerb.DONE               ; no change
PutPicVerb.NEWBK:
        MOVE.L    D5,picBkPat(A4)
        MOVE.L    D6,picBkPat+4(A4)
        MOVEQ     #2,D0
        JSR       DPutPicByte(PC)
        PEA       bkPat(A3)
        JSR       PutPicPat(PC)
        BRA.S     PutPicVerb.DONE
        ; frame: the pen size, opcode $07. Then the same fields as for paint.
PutPicVerb.FRAME1:
        MOVE.L    pnSize(A3),D6
        CMP.L     picPnSize(A4),D6
        BEQ.S     PutPicVerb.PAINT1             ; no change
        MOVEQ     #7,D0
        JSR       DPutPicByte(PC)
        MOVE.L    D6,-(SP)
        JSR       PutPicLong(PC)
        MOVEA.L   picSave(A3),A4                ; the calls can move the record
        MOVEA.L   (A4),A4
        MOVE.L    D6,picPnSize(A4)
        ; paint: the pen mode, opcode $08, and the pen pattern, opcode $09.
PutPicVerb.PAINT1:
        MOVE.W    pnMode(A3),D6
        CMP.W     picPnMode(A4),D6
        BEQ.S     PutPicVerb.MODEOK             ; no change
        MOVEQ     #8,D0
        JSR       DPutPicByte(PC)
        MOVE.W    D6,-(SP)
        JSR       PutPicWord(PC)
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
        MOVE.W    D6,picPnMode(A4)
PutPicVerb.MODEOK:
        MOVE.L    pnPat(A3),D5
        MOVE.L    pnPat+4(A3),D6
        CMP.L     picPnPat(A4),D5
        BNE.S     PutPicVerb.newPnPat
        CMP.L     picPnPat+4(A4),D6
        BEQ.S     PutPicVerb.DONE               ; no change
PutPicVerb.newPnPat:
        MOVE.L    D5,picPnPat(A4)
        MOVE.L    D6,picPnPat+4(A4)
        MOVEQ     #9,D0
        JSR       DPutPicByte(PC)
        PEA       pnPat(A3)
        JSR       PutPicPat(PC)
PutPicVerb.DONE:
        MOVEM.L   (SP)+,D5-D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #2,SP                         ; remove the argument
        JMP       (A0)
