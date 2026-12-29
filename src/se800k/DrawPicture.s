; DrawPicture.s
; Draws a picture into the current port
; $018268-$018394
;
; The start of StdComment.s also tells about this file.
;
; FAULTS. DrawPicture has faults.

;---------------------------------------------------------------------------------------------------
; DrawPicture                                                                               $018268
;
; Draws a picture into the current port, and scales it from its frame to a rectangle. PicItem plays
; one opcode at a time. During this, the port has the fields that a picture expects at its start. At
; the end, the routine restores all the fields of the port. If the picture is nil or one of the
; rectangles is empty, the routine does nothing.
;
; There are 3 faults. The routine does not look for a purged picture, and then reads the picture at
; address 0. The Memory Manager can also purge the picture during the drawing, because PicItem gets
; memory for bitmaps and regions. The second fault: a grafProc must not call DrawPicture. The
; position in the picture is in the QuickDraw globals, and the end of the inner DrawPicture clears
; it. A system patch corrects these 2 faults (QuickDrawPatches.a:86-157). The third fault: the first
; pen size (1,1) has no scale, but each pen size in the picture gets one. Thus 2 lines with the same
; pen can have a different thickness (DrawPicturePlusSE.a:363-366).
;
; PROCEDURE DrawPicture(myPicture: PicHandle; dstRect: Rect)
;
; In:    8(SP).L  the picture
;        4(SP).L  address of dstRect
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984, Pictures.a:334-522
;---------------------------------------------------------------------------------------------------
DrawPicture:
        LINK.W    A6,#-dpSavePort
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVEA.L   (A5),A4                       ; A4 = the QuickDraw globals
        MOVEA.L   (A4),A3                       ; A3 = thePort
        TST.L     dpMyPicture(A6)
        BEQ.W     DrawPicture.exit              ; nil
        ; The numerators of the scale: the size of the destination. They are for text. The other
        ; routines use the two rectangles.
        MOVEA.L   dpDstRect(A6),A0
        MOVE.W    right(A0),D0
        SUB.W     left(A0),D0
        BLE.W     DrawPicture.exit              ; no width
        MOVE.W    D0,-dpPlayState+playNumer+h(A6)
        MOVE.W    bottom(A0),D0
        SUB.W     (A0),D0
        BLE.W     DrawPicture.exit              ; no height
        MOVE.W    D0,-dpPlayState+playNumer(A6)
        LEA       -dpPlayState+playToRect(A6),A1
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        ; The denominators: the size of the picture's frame.
        MOVEA.L   dpMyPicture(A6),A0
        MOVEA.L   (A0),A0
        LEA       picFrame(A0),A0
        MOVE.W    right(A0),D0
        SUB.W     left(A0),D0
        BLE.W     DrawPicture.exit              ; no width
        MOVE.W    D0,-dpPlayState+playDenom+h(A6)
        MOVE.W    bottom(A0),D0
        SUB.W     (A0),D0
        BLE.W     DrawPicture.exit              ; no height
        MOVE.W    D0,-dpPlayState+playDenom(A6)
        LEA       -dpPlayState+playFromRect(A6),A1
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        ; Keep a copy of the full port.
        MOVEA.L   A3,A0
        LEA       -dpSavePort(A6),A1
        MOVEQ     #portRec/2-1,D0               ; words
DrawPicture.savePort:
        MOVE.W    (A0)+,(A1)+
        DBF       D0,DrawPicture.savePort
        ; Tell StdGetPic which picture to read, and where the opcodes start.
        CLR.L     patAlign(A4)
        MOVE.L    dpMyPicture(A6),playPic(A4)
        MOVE.L    #picData,playIndex(A4)
        LEA       -dpPlayState(A6),A0
        CLR.L     (A0)+                         ; playTheRect
        CLR.L     (A0)+
        CLR.L     (A0)+                         ; playPenLoc
        CLR.L     (A0)+                         ; playTextLoc
        CLR.L     (A0)+                         ; playOvalSize
        ; The clip of the caller stays in playUserClip. The port gets a temporary region. PicItem
        ; puts the intersection of the picture's clip and the caller's clip there. The new region is
        ; empty, thus a picture without a clip opcode does not show on the screen. CheckPic writes
        ; this opcode when a program records a picture.
        MOVE.L    clipRgn(A3),-dpPlayState+playUserClip(A6)
        CLR.L     -(SP)
        JSR       NewRgn(PC)
        MOVE.L    (SP)+,-dpPlayState+playTheClip(A6)
        CLR.L     -(SP)
        JSR       NewRgn(PC)
        MOVE.L    (SP)+,clipRgn(A3)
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
DrawPicture.nextItem:
        CLR.B     -(SP)                         ; room for the result
        PEA       -dpPlayState(A6)
        JSR       PicItem(PC)
        MOVE.B    (SP)+,D0
        BNE.S     DrawPicture.nextItem          ; TRUE: there are more opcodes
        ; Release the regions and restore the port.
        MOVEA.L   -dpPlayState+playTheClip(A6),A0
        _DisposHandle
        MOVEA.L   clipRgn(A3),A0                ; the temporary clip
        _DisposHandle
        LEA       -dpSavePort(A6),A0
        MOVEQ     #portRec/2-1,D0
DrawPicture.restorePort:
        MOVE.W    (A0)+,(A3)+
        DBF       D0,DrawPicture.restorePort
        CLR.L     patAlign(A4)
        CLR.L     playPic(A4)
        CLR.L     playIndex(A4)
DrawPicture.exit:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP                         ; remove the arguments
        JMP       (A0)
