; DrawPicture.s
; Draws a picture into the current port, and scales it from its frame to a rectangle
; $01FC68-$01FDFE
;
; The start of StdComment.s also tells about this file.
;
; FAULTS. DrawPicture has faults.

;---------------------------------------------------------------------------------------------------
; DrawPicture                                                                               $01FC68
;
; Draws a picture into the current port, and scales it from its frame to a rectangle. PICITEM1 plays
; one opcode at a time. During this, the port has the fields that a picture expects at its start. At
; the end, the routine restores all the fields of the port record. If the picture is nil or one of
; the rectangles is empty, the routine does nothing.
;
; A color port gets 3 new patterns for this time, and its own patterns stay as they are. For an old
; port, the routine makes one PixPat, because the data of a color pattern in the picture must go
; into a block.
;
; There are 4 faults. The routine does not look for a purged picture, and then reads the picture at
; address 0. The Memory Manager can also purge the picture during the drawing.
;
; The second fault: a grafProc must not call DrawPicture. The position in the picture is in the
; QuickDraw globals, and the end of the inner DrawPicture clears it. A system patch corrects these 2
; faults (QuickDrawPatches.a:86-157).
;
; The third fault: the first pen size (1,1) has no scale, but each pen size in the picture gets one.
; Thus 2 lines with the same pen can have a different thickness. A later version corrects this
; (Pictures.a:1208-1211).
;
; The fourth fault: the record behind grafVars of a color port is not part of the copy.
; INITCOLORSTUFF and the opcodes $1D to $1F write into this record. After the call, the program has
; lost the values from its calls of OpColor and HiliteColor.
;
; PROCEDURE DrawPicture(myPicture: PicHandle; dstRect: Rect)
;
; In:    8(SP).L  the picture
;        4(SP).L  address of dstRect
;        (A5).L   address of the QuickDraw globals
; Out:   none. The routine removes the arguments
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Pictures.a:934-1331
;---------------------------------------------------------------------------------------------------
DrawPicture:
        LINK.W    A6,#-cdpSavePort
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
        MOVE.W    D0,playNumer+h-cdpPlayState(A6)
        MOVE.W    bottom(A0),D0
        SUB.W     (A0),D0
        BLE.W     DrawPicture.exit              ; no height
        MOVE.W    D0,playNumer-cdpPlayState(A6)
        LEA       playToRect-cdpPlayState(A6),A1
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        ; The denominators: the size of the picture's frame.
        MOVEA.L   dpMyPicture(A6),A0
        MOVEA.L   (A0),A0
        LEA       picFrame(A0),A0
        MOVE.W    right(A0),D0
        SUB.W     left(A0),D0
        BLE.W     DrawPicture.exit              ; no width
        MOVE.W    D0,playDenom+h-cdpPlayState(A6)
        MOVE.W    bottom(A0),D0
        SUB.W     (A0),D0
        BLE.W     DrawPicture.exit              ; no height
        MOVE.W    D0,playDenom-cdpPlayState(A6)
        LEA       playFromRect-cdpPlayState(A6),A1
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        ; Keep a copy of the full port.
        MOVEA.L   A3,A0
        LEA       -cdpSavePort(A6),A1
        MOVEQ     #portRec/2-1,D0               ; words
DrawPicture.savePort:
        MOVE.W    (A0)+,(A1)+
        DBF       D0,DrawPicture.savePort
        ; Tell StdGetPic which picture to read, and where the opcodes start.
        CLR.L     patAlign(A4)
        MOVE.L    dpMyPicture(A6),playPic(A4)
        MOVE.L    #picData,playIndex(A4)
        LEA       -cdpPlayState(A6),A0
        CLR.L     (A0)+                         ; playTheRect
        CLR.L     (A0)+
        CLR.L     (A0)+                         ; playPenLoc
        CLR.L     (A0)+                         ; playTextLoc
        CLR.L     (A0)+                         ; playOvalSize
        MOVE.L    clipRgn(A3),playUserClip-cdpPlayState(A6) ; the region of the program
        CLR.L     -(SP)
        JSR       ([$1160.W,ZA0,ZA0.W])         ; _NewRgn: the clip region of the picture
        MOVE.L    (SP)+,playTheClip-cdpPlayState(A6)
        MOVE.W    #-$8000,D0                    ; the fraction 1/2
        MOVE.W    D0,playTxHFrac-cdpPlayState(A6)
        MOVE.W    D0,playNewHFrac-cdpPlayState(A6)
        CLR.L     -(SP)
        JSR       ([$1160.W,ZA0,ZA0.W])         ; _NewRgn
        MOVE.L    (SP)+,clipRgn(A3)             ; the port gets a temporary region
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
        TST.W     portVersion(A3)               ; bit 15 = a color port
        BMI.S     DrawPicture.colorPort
        CLR.L     -(SP)
        JSR       ([$161C.W,ZA0,ZA0.W])         ; _NewPixPat
        MOVE.L    (SP)+,playTempPat-cdpPlayState(A6)
        BRA.S     DrawPicture.play
        ; A color port: the code above wrote the patterns of an old port over the 3 handles. NIL
        ; makes INITCOLORSTUFF get new patterns. The handles of the program are in the copy of the
        ; port.
DrawPicture.colorPort:
        CLR.L     bkPixPat(A3)
        CLR.L     pnPixPat(A3)
        CLR.L     fillPixPat(A3)
        MOVE.L    A3,-(SP)
        JSR       INITCOLORSTUFF(PC)            ; this also changes the record behind grafVars: the fault
DrawPicture.play:
        MOVE.W    #pictVersion,playVersion-cdpPlayState(A6) ; the default. The picture tells its version
DrawPicture.nextItem:
        CLR.B     -(SP)                         ; room for the result
        PEA       -cdpPlayState(A6)
        JSR       PICITEM1(PC)
        MOVE.B    (SP)+,D0
        BNE.S     DrawPicture.nextItem          ; TRUE: there are more opcodes
        MOVEA.L   playTheClip-cdpPlayState(A6),A0
        _DisposHandle
        TST.W     portVersion(A3)
        BMI.S     DrawPicture.colorPats
        MOVE.L    playTempPat-cdpPlayState(A6),-(SP)
        JSR       ([$1620.W,ZA0,ZA0.W])         ; _DisposPixPat
        BRA.S     DrawPicture.restore
DrawPicture.colorPats:
        MOVE.L    bkPixPat(A3),-(SP)
        JSR       ([$1620.W,ZA0,ZA0.W])         ; _DisposPixPat
        MOVE.L    pnPixPat(A3),-(SP)
        JSR       ([$1620.W,ZA0,ZA0.W])         ; _DisposPixPat
        MOVE.L    fillPixPat(A3),-(SP)
        JSR       ([$1620.W,ZA0,ZA0.W])         ; _DisposPixPat
DrawPicture.restore:
        MOVEA.L   clipRgn(A3),A0                ; the temporary clip
        _DisposHandle
        LEA       -cdpSavePort(A6),A0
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
        RTD       #8
