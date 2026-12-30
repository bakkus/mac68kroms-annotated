; DrawPicture.s
; Draws a picture in the current port
; $025664-$0257B2
;
; The start of GetUByte.s also tells about this file.
;
; FAULTS. DrawPicture has faults.

;---------------------------------------------------------------------------------------------------
; DrawPicture                                                                               $025664
;
; Draws a picture in the current port. The frame of the picture becomes the destination rectangle.
;
; The routine keeps a copy of the port and sets its fields to the values of a new port. Then it
; calls PicItem for each opcode until PicItem gives FALSE, and puts the port back. The play state
; has the values that more than one opcode uses. Examples are 2 rectangles for the scale, the last
; rectangle, pen and text location, 2 clip regions and the version. A picture has version 1 until
; the version opcode comes.
;
; The Memory Manager cannot purge the picture during this time. If its data is not in memory at the
; start, nothing shows.
;
; There is a fault: the first pen size is (1,1), and the routine does not scale it. OpenPicture has
; the same start value, and PutPicVerb records only a change of the size. Until
; then, a line of 1 pixel stays 1 pixel
; wide in a larger picture, but a line of 2 pixels gets the scale.
;
; PROCEDURE DrawPicture(myPicture: PicHandle; dstRect: Rect)
;
; In:    8(SP).L  the picture
;        4(SP).L  address of the destination rectangle
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Map:   DRAWPICTURE
; Apple: QuickDraw/Classic/Pictures.m.a:482-758
;---------------------------------------------------------------------------------------------------
DrawPicture:
        LINK.W    A6,#-pdSaveState
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVEA.L   (A5),A4                       ; A4 = the QuickDraw globals
        MOVEA.L   (A4),A3                       ; A3 = thePort
        TST.L     dpMyPicture(A6)
        BEQ.W     DrawPicture.GOHOME            ; nil
        ; The numerators of the scale: the size of the destination. They are for text. The other
        ; routines use the two rectangles.
        MOVEA.L   dpDstRect(A6),A0
        MOVE.W    right(A0),D0
        SUB.W     left(A0),D0
        BLE.W     DrawPicture.GOHOME            ; no width
        MOVE.W    D0,playNumer+h-pdPlayState(A6)
        MOVE.W    bottom(A0),D0
        SUB.W     (A0),D0
        BLE.W     DrawPicture.GOHOME            ; no height
        MOVE.W    D0,playNumer-pdPlayState(A6)
        LEA       playToRect-pdPlayState(A6),A1
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        ; The denominators: the size of the picture's frame.
        MOVEA.L   dpMyPicture(A6),A0
        MOVEA.L   (A0),A0
        MOVE.L    A0,D0
        BEQ.W     DrawPicture.GOHOME            ; the data is not in memory
        LEA       picFrame(A0),A0
        MOVE.W    right(A0),D0
        SUB.W     left(A0),D0
        BLE.W     DrawPicture.GOHOME            ; no width
        MOVE.W    D0,playDenom+h-pdPlayState(A6)
        MOVE.W    bottom(A0),D0
        SUB.W     (A0),D0
        BLE.W     DrawPicture.GOHOME            ; no height
        MOVE.W    D0,playDenom-pdPlayState(A6)
        LEA       playFromRect-pdPlayState(A6),A1
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        ; Keep a copy of the full port.
        MOVEA.L   A3,A0
        LEA       -pdSavePort(A6),A1
        MOVEQ     #portRec/2-1,D0               ; words
DrawPicture.SAVELP:
        MOVE.W    (A0)+,(A1)+
        DBF       D0,DrawPicture.SAVELP
        ; The reads can move memory: the Memory Manager must not purge the picture.
        MOVEA.L   dpMyPicture(A6),A0
        _HGetState
        MOVE.B    D0,-pdSaveState(A6)
        MOVEA.L   dpMyPicture(A6),A0
        _HNoPurge
        ; Tell StdGetPic which picture to read, and where the opcodes start.
        CLR.L     patAlign(A4)
        MOVE.L    dpMyPicture(A6),playPic(A4)
        MOVE.L    #picData,playIndex(A4)
        LEA       -pdPlayState(A6),A0
        CLR.L     (A0)+                         ; playTheRect
        CLR.L     (A0)+
        CLR.L     (A0)+                         ; playPenLoc
        CLR.L     (A0)+                         ; playTextLoc
        CLR.L     (A0)+                         ; playOvalSize
        MOVE.L    clipRgn(A3),playUserClip-pdPlayState(A6) ; the clip region of the program
        CLR.L     -(SP)
        _NewRgn
        MOVE.L    (SP)+,playTheClip-pdPlayState(A6) ; the clip region of the picture
        CLR.L     -(SP)
        _NewRgn
        MOVE.L    (SP)+,clipRgn(A3)             ; the port gets a temporary one
        ; Set the fields of the port to their start values. The same values are in the picSave
        ; record of OpenPicture.
        LEA       bkPat(A3),A0
        CLR.L     (A0)+                         ; bkPat: white
        CLR.L     (A0)+
        MOVEQ     #-1,D0
        MOVE.L    D0,(A0)+                      ; fillPat: black
        MOVE.L    D0,(A0)+
        CLR.L     (A0)+                         ; pnLoc
        MOVE.L    #$10001,D1
        MOVE.L    D1,(A0)+                      ; pnSize = (1, 1), without the scale: a fault
        MOVE.W    #patCopy,(A0)+                ; pnMode
        MOVE.L    D0,(A0)+                      ; pnPat: black
        MOVE.L    D0,(A0)+
        ADDQ.W    #2,A0                         ; pnVis does not change
        CLR.L     (A0)+                         ; txFont and txFace
        MOVE.W    #srcOr,(A0)+                  ; txMode
        CLR.W     (A0)+                         ; txSize
        CLR.L     (A0)+                         ; spExtra
        MOVE.L    #blackColor,(A0)+             ; fgColor
        MOVE.L    #whiteColor,(A0)+             ; bkColor
        MOVE.W    #1,play2Version-pdPlayState(A6) ; version 1 until opcode $11 comes
DrawPicture.MORE:
        CLR.B     -(SP)                         ; room for the result
        PEA       -pdPlayState(A6)
        JSR       PicItem(PC)
        MOVE.B    (SP)+,D0
        BNE.S     DrawPicture.MORE              ; TRUE: there are more opcodes
        MOVEA.L   dpMyPicture(A6),A0
        MOVE.B    -pdSaveState(A6),D0
        _HSetState                              ; the Memory Manager can purge it again, if it could before
        MOVEA.L   playTheClip-pdPlayState(A6),A0
        _DisposHandle
        MOVEA.L   clipRgn(A3),A0                ; the temporary clip
        _DisposHandle
        LEA       -pdSavePort(A6),A0
        MOVEQ     #portRec/2-1,D0
DrawPicture.DONELP:
        MOVE.W    (A0)+,(A3)+
        DBF       D0,DrawPicture.DONELP
        CLR.L     patAlign(A4)
        CLR.L     playPic(A4)
        CLR.L     playIndex(A4)
DrawPicture.GOHOME:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP                         ; remove the arguments
        JMP       (A0)
