; CheckPic.s
; The start of each standard drawing routine
;
; The start of StdComment.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; CheckPic
;
; The start of each standard drawing routine. It tells if the routine must record its operation in a
; picture. If yes, it first records the colors, the origin and the clip region of the port, if they
; changed.
;
; OpenPicture calls HidePen, thus pnVis is usually -1 during the record. If pnVis is less
; than -1, the operations do not go into the picture.
;
; In:    (A5).L  address of the QuickDraw globals
; Out:   flags   GT = record the operation, LE = do not record it
;        A4      address of the QuickDraw globals
;        A3      the current port
; Uses:  D0, D1, A0, A1, A3, A4, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:2739-2836
;---------------------------------------------------------------------------------------------------
CheckPic:
        MOVE.L    D7,-(SP)
        MOVEA.L   (A5),A4                       ; A4 = the QuickDraw globals
        MOVEA.L   (A4),A3                       ; A3 = thePort
        TST.L     picSave(A3)
        BEQ.W     CheckPic.DONE                 ; no open picture: EQ
        CMPI.W    #-1,pnVis(A3)
        BLT.W     CheckPic.DONE                 ; less than -1: LT
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4                       ; A4 = the last state in the picture
        ; The foreground color, opcode $0E.
        MOVE.L    fgColor(A3),D7
        CMP.L     picFgColor(A4),D7
        BEQ.S     CheckPic.FGCOLOK
        MOVEQ     #$E,D0
        JSR       DPutPicByte(PC)
        MOVE.L    D7,-(SP)
        JSR       PutPicLong(PC)
        MOVEA.L   picSave(A3),A4                ; the calls can move the record
        MOVEA.L   (A4),A4
        MOVE.L    D7,picFgColor(A4)
        ; The background color, opcode $0F.
CheckPic.FGCOLOK:
        MOVE.L    bkColor(A3),D7
        CMP.L     picBkColor(A4),D7
        BEQ.S     CheckPic.BKCOLOK
        MOVEQ     #$F,D0
        JSR       DPutPicByte(PC)
        MOVE.L    D7,-(SP)
        JSR       PutPicLong(PC)
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
        MOVE.L    D7,picBkColor(A4)
        ; The origin, opcode $0C. The picture gets the change: horizontal in the high word, vertical
        ; in the low word.
CheckPic.BKCOLOK:
        MOVE.L    portRect(A3),D0
        CMP.L     picOrigin(A4),D0
        BEQ.S     CheckPic.ORIGNOK
        MOVE.W    portRect+left(A3),D7
        SUB.W     picOrigin+h(A4),D7
        ADD.W     D7,picOrigin+h(A4)            ; the horizontal change
        SWAP      D7
        MOVE.W    portRect(A3),D7
        SUB.W     picOrigin(A4),D7
        ADD.W     D7,picOrigin(A4)              ; the vertical change
        MOVEQ     #$C,D0
        JSR       DPutPicByte(PC)
        MOVE.L    D7,-(SP)
        JSR       PutPicLong(PC)
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
        ; The clip region, opcode $01.
CheckPic.ORIGNOK:
        CLR.B     -(SP)                         ; room for the result
        MOVE.L    clipRgn(A3),-(SP)
        MOVE.L    picClipRgn(A4),-(SP)
        JSR       EqualRgn(PC)
        TST.B     (SP)+
        BNE.S     CheckPic.CLIPOK               ; no change
        ; The arguments of CopyRgn. A4 is not correct after the calls.
        MOVE.L    clipRgn(A3),-(SP)
        MOVE.L    picClipRgn(A4),-(SP)
        MOVEQ     #1,D0
        JSR       DPutPicByte(PC)
        MOVE.L    clipRgn(A3),-(SP)
        JSR       PutPicRgn(PC)
        JSR       CopyRgn(PC)                   ; picClipRgn = clipRgn
CheckPic.CLIPOK:
        MOVEA.L   (A5),A4                       ; A4 = the QuickDraw globals again
        MOVEQ     #1,D0                         ; flags = GT
CheckPic.DONE:
        MOVEM.L   (SP)+,D7                      ; a MOVEM of one register, because MOVEM keeps the flags
        RTS
