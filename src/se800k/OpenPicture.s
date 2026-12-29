; OpenPicture.s
; Starts the record of a picture
;
; The start of StdComment.s also tells about this file.
;
; FAULTS. OpenPicture has a fault.

;---------------------------------------------------------------------------------------------------
; OpenPicture
;
; Starts the record of a picture. From now on the standard drawing routines add each operation to
; it. The function hides the pen, if pnVis was not more than 0. Then the operations do not go to the
; screen.
;
; A picture has a size word, the frame and then the opcodes. The picSave record in the port keeps
; the last state in the picture: pen, patterns, text, colors, origin and clip. PutPicVerb and
; CheckPic compare the port with it, and record only the differences.
;
; There is a fault if the heap does not have 500 bytes. The function gives nil, but the pen stays
; hidden. ClosePicture does not repair this, because picSave is nil.
;
; FUNCTION OpenPicture(picFrame: Rect): PicHandle
;
; In:    4(SP).L  address of picFrame
;        (A5).L   address of the QuickDraw globals
; Out:   8(SP).L  the picture. nil if a picture is open already, or if the memory is full
; Uses:  D0, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984, Pictures.a:181-287. The ROM does not have the lines 210-220, which change a
;        wide-open clip.
;---------------------------------------------------------------------------------------------------
OpenPicture:
        LINK.W    A6,#0
        MOVEM.L   A3-A4,-(SP)
        CLR.L     opResult(A6)                  ; nil
        MOVEA.L   (A5),A4
        MOVEA.L   (A4),A3                       ; A3 = thePort
        TST.L     picSave(A3)
        BNE.W     OpenPicture.exit              ; a picture is open already
        JSR       HidePen(PC)
        ; Make sure that the heap has 500 bytes. The routine does not test the result of the
        ; NewHandle calls below.
        MOVE.L    #500,D0
        _NewHandle
        BNE.W     OpenPicture.exit              ; no memory
        _DisposHandle                           ; it was only a test
        MOVEQ     #picSaveRec,D0
        _NewHandle
        MOVEA.L   A0,A4                         ; A4 = the picSave record
        MOVE.L    A4,picSave(A3)
        CLR.L     -(SP)                         ; the result stays on the stack until picClipRgn gets it
        JSR       NewRgn(PC)
        MOVE.L    #256,D0                       ; first size of the picture
        _NewHandle
        MOVEA.L   A0,A1
        MOVE.L    A1,opResult(A6)
        ; The head of the picture: picSize and picFrame.
        MOVEA.L   (A4),A4
        MOVE.L    A1,(A4)+                      ; thePic
        MOVEA.L   (A1),A1
        MOVE.W    #picData,(A1)+                ; picSize = only the head
        MOVEA.L   opPicFrame(A6),A0
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        ; Fill the picSave record with the state that DrawPicture sets at its start.
        MOVE.L    #256,(A4)+                    ; picMax
        MOVE.L    #picData,(A4)+                ; picIndex: the opcodes come after the head
        MOVE.L    (SP)+,(A4)+                   ; picClipRgn, an empty region
        CLR.L     (A4)+                         ; picBkPat: white
        CLR.L     (A4)+
        CLR.L     (A4)+                         ; picTxFont and picTxFace
        MOVE.W    #srcOr,(A4)+                  ; picTxMode
        CLR.W     (A4)+                         ; picTxSize
        CLR.L     (A4)+                         ; picSpExtra
        MOVE.L    #$10001,D0                    ; the point (1, 1)
        MOVE.L    D0,(A4)+                      ; picTxNumer
        MOVE.L    D0,(A4)+                      ; picTxDenom
        CLR.L     (A4)+                         ; picTxLoc
        CLR.L     (A4)+                         ; picPnLoc
        MOVE.L    D0,(A4)+                      ; picPnSize
        MOVE.W    #patCopy,(A4)+                ; picPnMode
        MOVEQ     #-1,D0
        MOVE.L    D0,(A4)+                      ; picPnPat: black
        MOVE.L    D0,(A4)+
        MOVE.L    D0,(A4)+                      ; picFillPat: black
        MOVE.L    D0,(A4)+
        CLR.L     (A4)+                         ; picTheRect: empty
        CLR.L     (A4)+
        CLR.L     (A4)+                         ; picOvSize
        MOVE.L    portRect(A3),(A4)+            ; picOrigin
        MOVE.L    #blackColor,(A4)+             ; picFgColor
        MOVE.L    #whiteColor,(A4)+             ; picBkColor
        MOVE.W    #$1101,-(SP)                  ; opcode $11, version 1
        JSR       PutPicWord(PC)
OpenPicture.exit:
        MOVEM.L   (SP)+,A3-A4
        UNLK      A6
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS
