; OpenPicture.s
; Starts the record of a picture
; $01FA98-$01FBF8
;
; The start of StdComment.s also tells about this file.
;
; FAULTS. OpenPicture has faults.

;---------------------------------------------------------------------------------------------------
; OpenPicture                                                                               $01FA98
;
; Starts the record of a picture. From now on the standard drawing routines add each operation to
; it. The function hides the pen, if pnVis was not more than 0. Then the operations do not go to the
; screen. A picture in an old port has version 1, with opcodes of 1 byte. A picture in a color port
; always has version 2, with opcodes of 1 word.
;
; A picture has a size word, the frame and then the opcodes. The picSave record in the port keeps
; the last state in the picture: pen, patterns, text, colors, origin and clip. The routines that
; record compare the port with it, and record only the differences.
;
; There are 3 faults. For a color port, the function first looks if the heap has 1000 bytes. If not,
; it gives nil, but the pen stays hidden. ClosePicture does not repair this, because picSave is nil.
;
; For an old port there is no such test. If there is no memory for the picSave record, the function
; then uses the address in the long word at 0 as the record, and writes there.
;
; The third fault is in the loop that makes the 3 patterns. A4 is an address in the picSave record,
; but _NewPixPat can move this block. The handles then go to a wrong place, and the record has no
; valid handles. A patch of Apple corrects this (PatchIIROM.a:394).
;
; FUNCTION OpenPicture(picFrame: Rect): PicHandle
;
; In:    4(SP).L  address of picFrame
;        (A5).L   address of the QuickDraw globals
; Out:   8(SP).L  the picture. nil if a picture is open already, or if the heap does not have the
;                 1000 bytes for a color port. The routine removes the argument
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Pictures.a:578-795
;---------------------------------------------------------------------------------------------------
OpenPicture:
        LINK.W    A6,#-2
        MOVE.W    #pictVersion,opSaveVersion(A6)
OPSHARE:
        MOVEM.L   D3/A3-A4,-(SP)
        CLR.L     opResult(A6)                  ; nil
        MOVEA.L   (A5),A4                       ; A4 = the QuickDraw globals
        MOVEA.L   (A4),A3                       ; A3 = thePort
        TST.L     picSave(A3)
        BNE.W     OpenPicture.exit              ; a picture is open already
        JSR       ([$1058.W,ZA0,ZA0.W])         ; _HidePen: from now on, no drawing on the screen
        TST.W     portVersion(A3)               ; bit 15 = a color port
        BPL.S     OpenPicture.oldPort
        MOVE.W    #npicVersion,opSaveVersion(A6)
        MOVE.L    #1000,D0                      ; is there this much memory?
        _NewHandle
        BNE.W     OpenPicture.exit              ; no memory. The pen stays hidden: the fault
        _DisposHandle                           ; it was only a test
OpenPicture.oldPort:
        MOVE.L    #$8C,D0                       ; the picSave record. The code does not look for an error
        _NewHandle
        MOVEA.L   A0,A4                         ; A4 = the picSave record
        MOVE.L    A4,picSave(A3)
        CLR.L     -(SP)                         ; the result stays on the stack until $01FB18
        JSR       ([$1160.W,ZA0,ZA0.W])         ; _NewRgn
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
        ; Fill the picSave record with the start state of DrawPicture. The highlight color is black.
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
        MOVE.W    opSaveVersion(A6),(A4)+       ; picVersion
        CLR.L     (A4)+                         ; picRGBFgCol: black
        CLR.W     (A4)+
        MOVE.L    D0,(A4)+                      ; picRGBBkCol: white
        MOVE.W    D0,(A4)+
        MOVE.L    #$8000,(A4)+                  ; picChExtra = 0 and picLocHFrac = 1/2
        CLR.L     (A4)+                         ; picRGBOpColor: black
        CLR.W     (A4)+
        CLR.L     (A4)+                         ; picRGBHiColor: black
        CLR.W     (A4)+
        CMPI.W    #pictVersion,opSaveVersion(A6)
        BEQ.S     OpenPicture.putVersion        ; version 1 has no color patterns
        ; Make 3 patterns of the old kind: picFillPP, picPnPP and picBkPP.
        MOVEQ     #2,D3                         ; 3 patterns
OpenPicture.pattern:
        CLR.L     -(SP)
        JSR       ([$161C.W,ZA0,ZA0.W])         ; _NewPixPat. It can move the picSave record, but A4 does not change
        MOVEA.L   (SP)+,A0
        MOVE.L    A0,(A4)+
        MOVEA.L   (A0),A0
        CLR.W     patType(A0)                   ; an old pattern: the picture does not know a color pattern
        DBF       D3,OpenPicture.pattern
        ; The first opcode of a picture tells its version.
OpenPicture.putVersion:
        MOVEQ     #opVersion,D0
        JSR       DPUTPICOP(PC)
        MOVE.W    opSaveVersion(A6),D0
        CMPI.W    #pictVersion,D0
        BNE.S     OpenPicture.version2
        JSR       DPutPicByte(PC)               ; version 1: one byte
        BRA.S     OpenPicture.exit
OpenPicture.version2:
        MOVE.W    D0,-(SP)                      ; $02FF
        JSR       PutPicWord(PC)
        ; Version 2 has a header of 24 bytes after that: -1, the frame as 4 Fixed numbers (left,
        ; top, right, bottom), and 0. The code makes it on the stack, from the end to the start.
        MOVE.W    #ngHeaderOp,D0
        JSR       DPUTPICOP(PC)
        CLR.L     -(SP)                         ; reserved
        MOVEA.L   opPicFrame(A6),A0
        MOVE.L    bottom(A0),D0
        CLR.W     D0                            ; the high word is the integer part
        MOVE.L    D0,-(SP)
        MOVE.L    right(A0),D0
        CLR.W     D0
        MOVE.L    D0,-(SP)
        MOVE.L    top(A0),D0
        CLR.W     D0
        MOVE.L    D0,-(SP)
        MOVE.L    left(A0),D0
        CLR.W     D0
        MOVE.L    D0,-(SP)
        MOVEQ     #-1,D0                        ; the mark of this form of the header
        MOVE.L    D0,-(SP)
        MOVE.L    SP,-(SP)                      ; the address of the header
        MOVE.W    #$18,-(SP)                    ; 24 bytes
        JSR       PutPicData(PC)
        ADDA.W    #$18,SP
OpenPicture.exit:
        MOVEM.L   (SP)+,D3/A3-A4
        UNLK      A6
        RTD       #4
