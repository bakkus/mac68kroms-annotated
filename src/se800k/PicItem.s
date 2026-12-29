; PicItem.s
; Plays one opcode of a picture
; $018394-$018A04
;
; The start of StdComment.s also tells about this file.
;
; FAULTS. PicItem has a fault.

;---------------------------------------------------------------------------------------------------
; PicItem                                                                                   $018394
;
; Plays one opcode of a picture. Opcodes below $20 change the port or the play state. The other
; opcodes draw, but $A0 and $A1 give a comment. For a shape, the high digit gives the object, and
; the low 3 bits give the verb. The routine maps the data from the picture's frame to the
; destination. Then it calls the drawing routine of the port, or the standard routine from the trap
; table.
;
; If there is not sufficient memory, the routine gives FALSE, the same as at the end of the picture.
; Thus the remaining part of the picture is missing, and the caller gets no error.
;
; An opcode that is not known has no operation. But the routine does not skip the data of that
; opcode, and takes the data as the next opcodes.
;
; The mask region of a bitmap (opcodes $91 and $99) is not mapped. It stays in the coordinates of
; the picture, but the bitmap gets the new position and size. Apple's later source maps the region
; (Pictures.m.a:1622-1625).
;
; FUNCTION PicItem(VAR playState: PicPlayRec): BOOLEAN
;
; In:    4(SP).L  address of the play state
;        (A5).L   address of the QuickDraw globals
; Out:   8(SP).B  FALSE at the end of the picture, or if the memory is full
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984, Pictures.a:527-1300
;---------------------------------------------------------------------------------------------------
PicItem:
        LINK.W    A6,#-piSaveSP
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVE.L    SP,-piSaveSP(A6)              ; for PicAbort
        MOVEA.L   (A5),A4                       ; A4 = the QuickDraw globals
        MOVEA.L   (A4),A3                       ; A3 = thePort
        BSR.W     GetUByte
        MOVE.W    D0,D7                         ; D7 = the opcode
        CMPI.B    #$FF,D7
        BNE.S     PicItem.notEnd                ; not the end of the picture
        CLR.B     piResult(A6)                  ; FALSE
        BRA.W     PicDone
PicItem.notEnd:
        MOVE.B    #1,piResult(A6)               ; TRUE
        CMPI.W    #$20,D7
        BCS.S     PicItem.paramOp               ; opcodes that only set values
        ; An opcode that draws. D7 = the verb, D0 = the high digit * 2, for the table.
        MOVE.B    D7,D0
        ANDI.W    #$F0,D0
        BTST      #3,D7
        SNE       -piSameFlag(A6)               ; bit 3: use the same rectangle, or packed bits, or text
        ANDI.W    #7,D7                         ; the verb
        LSR.W     #3,D0
        MOVE.W    PicDrawOps(PC,D0.W),D0
PicDrawJump:
        JMP       PicDrawOps(PC,D0.W)
PicDrawOps:
        DC.W    PicDone-PicDrawOps              ; $0x: not possible here
        DC.W    PicDone-PicDrawOps              ; $1x: not possible here
        DC.W    PicOpLineText-PicDrawOps        ; $2x: lines, and text if bit 3 is set
        DC.W    PicOpRect-PicDrawOps            ; $3x
        DC.W    PicOpRRect-PicDrawOps           ; $4x
        DC.W    PicOpOval-PicDrawOps            ; $5x
        DC.W    PicOpArc-PicDrawOps             ; $6x
        DC.W    PicOpPoly-PicDrawOps            ; $7x
        DC.W    PicOpRgn-PicDrawOps             ; $8x
        DC.W    PicOpBits-PicDrawOps            ; $9x: bitmaps
        DC.W    PicOpComment-PicDrawOps         ; $Ax
        DC.W    PicDone-PicDrawOps              ; $Bx: no operation
        DC.W    PicDone-PicDrawOps              ; $Cx
        DC.W    PicDone-PicDrawOps              ; $Dx
        DC.W    PicDone-PicDrawOps              ; $Ex
        DC.W    PicDone-PicDrawOps              ; $Fx
        DC.W    PicDone-PicDrawOps              ; not used: a 17th entry
PicItem.paramOp:
        ANDI.W    #$1F,D7
        ADD.W     D7,D7                         ; index in a table of words
        MOVE.W    PicParamOps(PC,D7.W),D0
PicParamJump:
        JMP       PicParamOps(PC,D0.W)
PicParamOps:
        DC.W    PicDone-PicParamOps             ; $00: no operation
        DC.W    PicOpClip-PicParamOps           ; $01: clip region
        DC.W    PicOpBkPat-PicParamOps          ; $02: background pattern
        DC.W    PicOpTxFont-PicParamOps         ; $03: font
        DC.W    PicOpTxFace-PicParamOps         ; $04: text style
        DC.W    PicOpTxMode-PicParamOps         ; $05: text mode
        DC.W    PicOpSpExtra-PicParamOps        ; $06: more width for each space
        DC.W    PicOpPnSize-PicParamOps         ; $07: pen size
        DC.W    PicOpPnMode-PicParamOps         ; $08: pen mode
        DC.W    PicOpPnPat-PicParamOps          ; $09: pen pattern
        DC.W    PicOpFillPat-PicParamOps        ; $0A: fill pattern
        DC.W    PicOpOvSize-PicParamOps         ; $0B: size of the round corners
        DC.W    PicOpOrigin-PicParamOps         ; $0C: change of the origin
        DC.W    PicOpTxSize-PicParamOps         ; $0D: text size
        DC.W    PicOpFgColor-PicParamOps        ; $0E: foreground color
        DC.W    PicOpBkColor-PicParamOps        ; $0F: background color
        DC.W    PicOpTxRatio-PicParamOps        ; $10: scale of the text
        DC.W    PicOpVersion-PicParamOps        ; $11: version of the picture
        DC.W    PicDone-PicParamOps             ; $12 to $1F: no operation
        DC.W    PicDone-PicParamOps
        DC.W    PicDone-PicParamOps
        DC.W    PicDone-PicParamOps
        DC.W    PicDone-PicParamOps
        DC.W    PicDone-PicParamOps
        DC.W    PicDone-PicParamOps
        DC.W    PicDone-PicParamOps
        DC.W    PicDone-PicParamOps
        DC.W    PicDone-PicParamOps
        DC.W    PicDone-PicParamOps
        DC.W    PicDone-PicParamOps
        DC.W    PicDone-PicParamOps
        DC.W    PicDone-PicParamOps
PicOpClip:
        ; Opcode $01, clip region. playTheClip keeps it in the coordinates of the picture, because a
        ; change of the origin must map it again.
        BSR.W     PicReadRgn                    ; a region into piHandle1
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    -piHandle1(A6),-(SP)
        MOVE.L    playTheClip(A2),-(SP)
        ; The clip of the port = the mapped clip of the picture and the clip of the caller. The two
        ; arguments of CopyRgn are on the stack: source, destination.
PicItem.XCLIP2:
        JSR       CopyRgn(PC)
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    -piHandle1(A6),-(SP)
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       MapRgn(PC)
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    -piHandle1(A6),-(SP)
        MOVE.L    playUserClip(A2),-(SP)
        MOVE.L    clipRgn(A3),-(SP)
        JSR       SectRgn(PC)
        BRA.W     PicKill1
        ; Read 8, 4 or 2 bytes into the field of the port at A3.
PicItem.get8:
        MOVEQ     #8,D6
        BRA.W     PicItem.GETDONE
PicItem.get4:
        MOVEQ     #4,D6
        BRA.W     PicItem.GETDONE
PicItem.get2:
        MOVEQ     #2,D6
        BRA.W     PicItem.GETDONE
PicOpFgColor:
        ; The opcodes that only change one field of the port. A3 becomes the address of the field.
        LEA       fgColor(A3),A3
        BRA.S     PicItem.get4
PicOpBkColor:
        LEA       bkColor(A3),A3
        BRA.S     PicItem.get4
PicOpBkPat:
        LEA       bkPat(A3),A3
        BRA.S     PicItem.get8
PicOpTxFont:
        LEA       txFont(A3),A3
        BRA.S     PicItem.get2
PicOpTxFace:
        LEA       txFace(A3),A3
        MOVEQ     #1,D6                         ; one byte
        BRA.W     PicItem.GETDONE
PicOpTxMode:
        LEA       txMode(A3),A3
        BRA.S     PicItem.get2
PicOpTxSize:
        LEA       txSize(A3),A3                 ; the size is not scaled here: StdText gets the scale
        BRA.S     PicItem.get2
PicOpSpExtra:
        LEA       spExtra(A3),A3
        BRA.S     PicItem.get4
PicOpPnSize:
        ; Opcode $07, pen size: scaled. A size of more than 0 stays at least 1.
        JSR       GetLong(PC)
        MOVE.L    D0,pnSize(A3)
        PEA       pnSize(A3)
        MOVEA.L   piPlayState(A6),A2
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       ScalePt(PC)
        BRA.W     PicDone
PicOpTxRatio:
        ; Opcode $10, scale of the text. The picture gives a fraction, for example 1/1. MapRatio
        ; changes it to one with the size of the frame as the denominator. Then the result of
        ; ScalePt has sufficient precision.
        MOVEA.L   piPlayState(A6),A3
        JSR       GetLong(PC)
        MOVE.L    D0,playNumer(A3)
        JSR       GetLong(PC)
        MOVE.L    D0,playDenom(A3)
        PEA       playNumer(A3)
        PEA       playDenom(A3)
        PEA       playFromRect(A3)
        JSR       MapRatio(PC)
        PEA       playNumer(A3)
        PEA       playFromRect(A3)
        PEA       playToRect(A3)
        JSR       ScalePt(PC)
        BRA.W     PicDone
PicOpVersion:
        ; Opcode $11, version. The routine does not examine the number.
        BSR.W     GetUByte
        BRA.W     PicDone
PicOpPnMode:
        LEA       pnMode(A3),A3
        BRA.W     PicItem.get2
PicOpPnPat:
        LEA       pnPat(A3),A3
        BRA.W     PicItem.get8
PicOpFillPat:
        LEA       fillPat(A3),A3
        BRA.W     PicItem.get8
PicOpOvSize:
        ; Opcode $0B, size of the round corners: scaled, for the subsequent round rectangles.
        JSR       GetLong(PC)
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    D0,playOvalSize(A2)
        PEA       playOvalSize(A2)
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       ScalePt(PC)
        BRA.W     PicDone
PicOpOrigin:
        ; Opcode $0C, change of the origin: horizontal change in the high word, vertical change in
        ; the low word. This is not the sequence of a Point. The frame moves with the origin, thus
        ; the image stays at the same position. patAlign moves the patterns.
        JSR       GetLong(PC)
        MOVEA.L   piPlayState(A6),A2
        ADD.W     D0,playFromRect(A2)           ; top
        ADD.W     D0,playFromRect+bottom(A2)
        ADD.W     D0,patAlign(A4)               ; vertical
        SWAP      D0                            ; now the horizontal change
        ADD.W     D0,playFromRect+left(A2)
        ADD.W     D0,playFromRect+right(A2)
        ADD.W     D0,patAlign+h(A4)
        ; The clip has a new position too. The stack gets the arguments for the CopyRgn at .XCLIP2.
        ; The result of NewRgn is the destination, and it is also piHandle1.
        MOVE.L    playTheClip(A2),-(SP)
        CLR.L     -(SP)
        JSR       NewRgn(PC)
        MOVE.L    (SP),-piHandle1(A6)
        BRA.W     PicItem.XCLIP2
PicOpLineText:
        TST.B     -piSameFlag(A6)
        BNE.W     PicItem.TEXTOP                ; bit 3 of the opcode: text
        ; Lines. $20: start and end point. $21: only the end point, from the old pen location. $22:
        ; start point and a short change. $23: only a short change.
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    playPenLoc(A2),D0
        ROR.W     #1,D7                         ; bit 0: start at the old pen location
        BCS.S     PicItem.LNFROM
        BSR.W     GetLong
PicItem.LNFROM:
        MOVE.L    D0,pnLoc(A3)                  ; the start of the line
        MOVE.L    D0,-piNewPt(A6)
        MOVEA.L   piPlayState(A6),A2
        PEA       pnLoc(A3)
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       MapPt(PC)
        ROR.W     #1,D7                         ; bit 1: the short change
        BCS.S     PicItem.SHORTLN
        BSR.W     GetLong
        MOVE.L    D0,-piNewPt(A6)               ; the end point
        BRA.S     PicItem.LNOK
PicItem.SHORTLN:
        BSR.W     GETSBYTE                      ; 2 bytes with a sign: horizontal, vertical
        ADD.W     D0,-piNewPt+h(A6)
        BSR.W     GETSBYTE
        ADD.W     D0,-piNewPt(A6)
PicItem.LNOK:
        MOVEA.L   piPlayState(A6),A2            ; the end of the line
        MOVE.L    -piNewPt(A6),playPenLoc(A2)   ; the next line can start here
        PEA       -piNewPt(A6)
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       MapPt(PC)
        MOVE.L    -piNewPt(A6),-(SP)
        MOVEA.L   JStdLine,A0
        MOVE.L    grafProcs(A3),D0
        BEQ.S     PicItem.callLine              ; the port has no routines of its own
        MOVEA.L   D0,A0
        MOVEA.L   lineProc(A0),A0
PicItem.callLine:
        BRA.W     PicCallProc
        ; Text. $28: a full location. $29: a horizontal change. $2A: a vertical change. $2B: the two
        ; changes. A change is 1 byte without a sign.
PicItem.TEXTOP:
        ANDI.W    #3,D7
        BEQ.S     PicItem.LONGTXT
        ROR.W     #1,D7                         ; bit 0: horizontal
        BCC.S     PicItem.testVert
        BSR.W     GetUByte
        MOVEA.L   piPlayState(A6),A2
        ADD.W     D0,playTextLoc+h(A2)
PicItem.testVert:
        ROR.W     #1,D7                         ; bit 1: vertical
        BCC.S     PicItem.TEXTOP2
        BSR.W     GetUByte
        MOVEA.L   piPlayState(A6),A2
        ADD.W     D0,playTextLoc(A2)
        BRA.S     PicItem.TEXTOP2
PicItem.LONGTXT:
        BSR.W     GetLong                       ; the location has 2 words
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    D0,playTextLoc(A2)
PicItem.TEXTOP2:
        BSR.W     GetUByte
        MOVE.W    D0,D6                         ; D6 = the number of characters
        PEA       -piTxData(A6)
        MOVE.W    D6,-(SP)
        JSR       GetPicData(PC)
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    playTextLoc(A2),pnLoc(A3)
        PEA       pnLoc(A3)
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       MapPt(PC)
        ; StdText(byteCount, textBuf, numer, denom)
        MOVE.W    D6,-(SP)
        PEA       -piTxData(A6)
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    playNumer(A2),-(SP)
        MOVE.L    playDenom(A2),-(SP)
        MOVEA.L   JStdText,A0
        MOVE.L    grafProcs(A3),D0
        BEQ.S     PicItem.callText
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0                       ; textProc
PicItem.callText:
        BRA.W     PicCallProc
PicOpRect:
        ; Opcodes $30 to $37, rectangle.
        MOVE.B    D7,-(SP)                      ; the verb
        BSR.W     PicGetRect                    ; it pushes the address of the mapped rectangle
        MOVEA.L   JStdRect,A0
        MOVE.L    grafProcs(A3),D0
        BEQ.S     PicItem.callRect
        MOVEA.L   D0,A0
        MOVEA.L   rectProc(A0),A0
PicItem.callRect:
        BRA.W     PicCallProc
PicOpRRect:
        ; In QuickDraw 1984 this is RRECTOP (Pictures.a:917).
        ; Opcodes $40 to $47, round rectangle.
        MOVE.B    D7,-(SP)                      ; the verb
        BSR.W     PicGetRect
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    playOvalSize(A2),-(SP)
        MOVEA.L   JStdRRect,A0
        MOVE.L    grafProcs(A3),D0
        BEQ.S     PicItem.callRRect
        MOVEA.L   D0,A0
        MOVEA.L   rRectProc(A0),A0
PicItem.callRRect:
        BRA.W     PicCallProc
PicOpOval:
        ; Opcodes $50 to $57, oval.
        MOVE.B    D7,-(SP)                      ; the verb
        BSR.W     PicGetRect
        MOVEA.L   JStdOval,A0
        MOVE.L    grafProcs(A3),D0
        BEQ.S     PicItem.callOval
        MOVEA.L   D0,A0
        MOVEA.L   ovalProc(A0),A0
PicItem.callOval:
        BRA.W     PicCallProc
PicOpArc:
        ; In QuickDraw 1984 this is ARCOP (Pictures.a:947).
        ; Opcodes $60 to $67, arc.
        MOVE.B    D7,-(SP)                      ; the verb
        BSR.W     PicGetRect
        BSR.W     GetWord                       ; start angle
        MOVE.W    D0,-(SP)
        BSR.W     GetWord                       ; arc angle
        MOVE.W    D0,-(SP)
        MOVEA.L   JStdArc,A0
        MOVE.L    grafProcs(A3),D0
        BEQ.S     PicItem.callArc
        MOVEA.L   D0,A0
        MOVEA.L   arcProc(A0),A0
PicItem.callArc:
        BRA.W     PicCallProc
PicOpPoly:
        ; Opcodes $70 to $77, polygon. Bit 3 (the same polygon) has no effect here: the routine
        ; always reads a polygon.
        BSR.W     PicReadRgn
        MOVE.L    -piHandle1(A6),-(SP)
        MOVEA.L   piPlayState(A6),A2
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       MapPoly(PC)
        MOVE.B    D7,-(SP)                      ; the verb
        MOVE.L    -piHandle1(A6),-(SP)
        MOVEA.L   JStdPoly,A0
        MOVE.L    grafProcs(A3),D0
        BEQ.S     PicItem.callPoly
        MOVEA.L   D0,A0
        MOVEA.L   polyProc(A0),A0
PicItem.callPoly:
        BRA.W     PicCallKill
PicOpRgn:
        ; Opcodes $80 to $87, region.
        BSR.W     PicReadRgn
        MOVE.L    -piHandle1(A6),-(SP)
        MOVEA.L   piPlayState(A6),A2
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       MapRgn(PC)
        MOVE.B    D7,-(SP)                      ; the verb
        MOVE.L    -piHandle1(A6),-(SP)
        MOVEA.L   JStdRgn,A0
        MOVE.L    grafProcs(A3),D0
        BEQ.S     PicItem.callRgn
        MOVEA.L   D0,A0
        MOVEA.L   rgnProc(A0),A0
PicItem.callRgn:
        BRA.W     PicCallKill
PicOpBits:
        ; Bitmaps. $90: a rectangle. $91: with a mask region. $98 and $99: the same with packed
        ; rows. One read fills rowBytes, bounds, the source rectangle and the destination rectangle,
        ; because they follow each other in the frame.
        PEA       -piSrcBits+rowBytes(A6)
        MOVE.W    #26,-(SP)                     ; 2 + 3 * 8
        JSR       GetPicData(PC)
        MOVEA.L   piPlayState(A6),A2
        PEA       -piDstRect(A6)
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       MapRect(PC)
        ; StdBits(srcBits, srcRect, dstRect, mode, maskRgn)
        PEA       -piSrcBits(A6)
        PEA       -piSrcRect(A6)
        PEA       -piDstRect(A6)
        BSR.W     GetWord                       ; the mode
        MOVE.W    D0,-(SP)
        TST.W     D7                            ; the verb: 0 = no mask region
        BNE.S     PicItem.USERGN
        CLR.L     -(SP)                         ; maskRgn = nil
        BRA.S     PicItem.haveMask
PicItem.USERGN:
        BSR.W     PicReadRgn                    ; the region is not mapped, refer to the description
        MOVE.L    -piHandle1(A6),-(SP)
        MOVE.L    -piHandle1(A6),-piHandle2(A6) ; piHandle1 becomes the bits
        ; Get a block for the bits: height * rowBytes.
PicItem.haveMask:
        MOVE.W    -piSrcBits+bounds+bottom(A6),D6
        SUB.W     -piSrcBits+bounds(A6),D6      ; D6 = the height
        MOVE.W    D6,D5
        MULU.W    -piSrcBits+rowBytes(A6),D5    ; D5 = the size
        MOVE.L    D5,D0
        _NewHandle
        BEQ.W     PicItem.MEMOK
        MOVEA.L   (SP)+,A0                      ; no memory: release the mask region, or nil
        _DisposHandle
        BRA.W     PicAbort
PicItem.MEMOK:
        _HLock
        MOVE.L    A0,-piHandle1(A6)
        MOVEA.L   -piHandle1(A6),A0
        TST.B     -piSameFlag(A6)
        BEQ.S     PicItem.notPacked             ; not packed
        MOVE.L    (A0),-piDstPtr(A6)
        BRA.S     PicItem.nextRow
PicItem.unpackRow:
        BSR.W     GetUByte                      ; the packed size of the row
        PEA       -piTxData(A6)
        MOVE.L    (SP),-piSrcPtr(A6)            ; a copy of the address, for UnpackBits
        MOVE.W    D0,-(SP)
        JSR       GetPicData(PC)
        PEA       -piSrcPtr(A6)
        PEA       -piDstPtr(A6)                 ; UnpackBits moves it to the next row
        MOVE.W    -piSrcBits+rowBytes(A6),-(SP)
        JSR       UnpackBits(PC)
PicItem.nextRow:
        DBF       D6,PicItem.unpackRow
        BRA.S     PicItem.drawBits
PicItem.notPacked:
        MOVE.L    (A0),-(SP)                    ; all rows in one read. The count is only the low word of the size
        MOVE.W    D5,-(SP)
        JSR       GetPicData(PC)
PicItem.drawBits:
        MOVEA.L   -piHandle1(A6),A0
        MOVE.L    (A0),-piSrcBits(A6)           ; baseAddr
        MOVEA.L   JStdBits,A0
        MOVE.L    grafProcs(A3),D0
        BEQ.S     PicItem.BITSOK
        MOVEA.L   D0,A0
        MOVEA.L   bitsProc(A0),A0
PicItem.BITSOK:
        JSR       (A0)
        MOVEA.L   -piHandle1(A6),A0
        _HUnlock
        TST.W     D7                            ; was there a mask region?
        BEQ.W     PicKill1
        BRA.W     KILL2
PicOpComment:
        ; Comments. $A0: only a kind. $A1: a kind, a size and the data.
        BSR.W     GetWord
        MOVE.W    D0,-(SP)                      ; the kind
        TST.B     D7
        BNE.S     PicItem.LONGCOM
        CLR.W     -(SP)                         ; no data: size 0
        CLR.L     -(SP)                         ; and a nil handle
        MOVEA.L   JStdComment,A0
        MOVE.L    grafProcs(A3),D0
        BEQ.S     PicItem.callShort
        MOVEA.L   D0,A0
        MOVEA.L   commentProc(A0),A0
PicItem.callShort:
        BRA.W     PicCallProc
PicItem.LONGCOM:
        BSR.W     GetWord
        MOVE.W    D0,-(SP)                      ; the size
        CLR.W     D4                            ; the size word is not a part of the data
        BSR.W     PicReadBlock
        MOVE.L    -piHandle1(A6),-(SP)
        MOVEA.L   JStdComment,A0
        MOVE.L    grafProcs(A3),D0
        BEQ.S     PicItem.callLong
        MOVEA.L   D0,A0
        MOVEA.L   commentProc(A0),A0
PicItem.callLong:
        BRA.W     PicCallKill
        ; Hidden code, as evidence against a company that copies the ROM. A person starts it from a
        ; debugger with G and the address of this line ($4188A4 when the SE runs). No branch, call
        ; or address of the ROM goes to this line. A jump to a calculated address is possible. The
        ; code copies an image of 32 by 25 points to the top left corner of the screen, and then
        ; loops. The image has the text STOLEN FROM APPLE COMPUTER and an Apple logo.
        ; Andy Hertzfeld tells why Apple put such a picture into the ROM of the first Macintosh:
        ; Steve Jobs wanted to show it in court on the copied machine. See "Stolen From Apple",
        ; August 1983, https://folklore.org/Stolen_From_Apple.html. The same code and image are in
        ; QuickDraw 1984, Pictures.a:1121-1160.
        MOVEA.L   (A5),A0                       ; the QuickDraw globals
        MOVEA.L   screenBits(A0),A1             ; baseAddr: the address of the screen
        MOVE.W    screenBits+rowBytes(A0),D0
        LEA       PicItem.stolenImage(PC),A0
        MOVEQ     #24,D1                        ; 25 rows
PicItem.LOOP1:
        MOVE.L    (A0)+,(A1)                    ; the next row of the image
        ADDA.W    D0,A1
        DBF       D1,PicItem.LOOP1
PicItem.LOOP2:
        BRA.S     PicItem.LOOP2                 ; the end: a loop without an exit
PicItem.stolenImage:
        DC.L    $00000000                       ; ................................
        DC.L    $7EE9D200                       ; .######.###.#..###.#..#.........
        DC.L    $44A91A00                       ; .#...#..#.#.#..#...##.#.........
        DC.L    $74A99610                       ; .###.#..#.#.#..##..#.##....#....
        DC.L    $14A91230                       ; ...#.#..#.#.#..#...#..#...##....
        DC.L    $74EFD260                       ; .###.#..###.######.#..#..##.....
        DC.L    $00000040                       ; .........................#......
        DC.L    $77744358                       ; .###.###.###.#...#....##.#.##...
        DC.L    $4557C7FC                       ; .#...#.#.#.#.#####...#########..
        DC.L    $77554FFE                       ; .###.###.#.#.#.#.#..###########.
        DC.L    $46544FF8                       ; .#...##..#.#.#...#..#########...
        DC.L    $45744FF0                       ; .#...#.#.###.#...#..########....
        DC.L    $00000FF0                       ; ....................########....
        DC.L    $7774EFF8                       ; .###.###.###.#..###.#########...
        DC.L    $55548FFE                       ; .#.#.#.#.#.#.#..#...###########.
        DC.L    $7774CFFE                       ; .###.###.###.#..##..###########.
        DC.L    $544487BC                       ; .#.#.#...#...#..#....####.####..
        DC.L    $5447E318                       ; .#.#.#...#...######...##...##...
        DC.L    $00000000                       ; ................................
        DC.L    $7745D7FE                       ; .###.###.#...#.###.#.##########.
        DC.L    $456D554A                       ; .#...#.#.##.##.#.#.#.#.#.#..#.#.
        DC.L    $4555D56E                       ; .#...#.#.#.#.#.###.#.#.#.##.###.
        DC.L    $4545154C                       ; .#...#.#.#...#.#...#.#.#.#..##..
        DC.L    $77451D7A                       ; .###.###.#...#.#...###.#.####.#.
        DC.L    $00000000                       ; ................................
        ; Read D6 bytes into the field of the port at A3.
PicItem.GETDONE:
        MOVE.L    A3,-(SP)
        MOVE.W    D6,-(SP)
        JSR       GetPicData(PC)
        BRA.W     PicDone

;---------------------------------------------------------------------------------------------------
; GetUByte                                                                                  $01892E
;
; Reads one byte of the picture as a number from 0 to 255.
;
; In:    (A5).L  address of the QuickDraw globals
; Out:   D0.W    the byte, without a sign
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:117-125
;---------------------------------------------------------------------------------------------------
GetUByte:
        CLR.B     -(SP)                         ; room for the byte. A byte on the stack uses 2 bytes
        MOVE.L    SP,-(SP)                      ; its address
        MOVE.W    #1,-(SP)
        JSR       GetPicData(PC)
        CLR.W     D0                            ; clear the high byte
        MOVE.B    (SP)+,D0
        RTS

;---------------------------------------------------------------------------------------------------
; GETSBYTE                                                                                  $018940
;
; Reads one byte of the picture as a number from -128 to 127.
;
; In:    (A5).L  address of the QuickDraw globals
; Out:   D0.W    the byte, with its sign
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:132-140
;---------------------------------------------------------------------------------------------------
GETSBYTE:
        CLR.B     -(SP)                         ; room for the byte
        MOVE.L    SP,-(SP)                      ; its address
        MOVE.W    #1,-(SP)
        JSR       GetPicData(PC)
        MOVE.B    (SP)+,D0
        EXT.W     D0                            ; give the word the sign of the byte
        RTS

;---------------------------------------------------------------------------------------------------
; GetWord                                                                                   $018952
;
; Reads the next word of the picture.
;
; In:    (A5).L  address of the QuickDraw globals
; Out:   D0.W    the word
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:147-154
;---------------------------------------------------------------------------------------------------
GetWord:
        CLR.W     -(SP)                         ; room for the word
        MOVE.L    SP,-(SP)                      ; its address
        MOVE.W    #2,-(SP)
        JSR       GetPicData(PC)
        MOVE.W    (SP)+,D0
        RTS

;---------------------------------------------------------------------------------------------------
; GetLong                                                                                   $018962
;
; Reads the next long of the picture.
;
; In:    (A5).L  address of the QuickDraw globals
; Out:   D0.L    the long
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:161-168
;---------------------------------------------------------------------------------------------------
GetLong:
        CLR.L     -(SP)                         ; room for the long
        MOVE.L    SP,-(SP)                      ; its address
        MOVE.W    #4,-(SP)
        JSR       GetPicData(PC)
        MOVE.L    (SP)+,D0
        RTS

;---------------------------------------------------------------------------------------------------
; PicGetRect                                                                                $018972
;
; Gets the rectangle of an opcode and maps it to the destination. If bit 3 of the opcode is set, the
; picture has no rectangle here, and the routine uses the last one again. The result comes back on
; the stack, as an argument for the drawing routine.
;
; Name:  ours. GETRECT in QuickDraw 1984, Pictures.a:1229
; In:    A6      PicItem's frame, with piSameFlag and piPlayState
;        (A5).L  address of the QuickDraw globals
; Out:   (SP).L  address of the mapped rectangle, in place of the return address
; Uses:  D0, D1, A0-A2, and what the grafProcs of the port change
; Apple: QuickDraw 1984, Pictures.a:1229-1246
;---------------------------------------------------------------------------------------------------
PicGetRect:
        TST.B     -piSameFlag(A6)
        BNE.S     PicGetRect.SAME1              ; use the last rectangle again
        MOVEA.L   piPlayState(A6),A2
        PEA       (A2)                          ; playTheRect
        MOVE.W    #8,-(SP)
        JSR       GetPicData(PC)
PicGetRect.SAME1:
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    (A2),-piDstRect(A6)
        MOVE.L    playTheRect+botRight(A2),-piDstRect+botRight(A6)
        PEA       -piDstRect(A6)
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       MapRect(PC)
        MOVEA.L   (SP)+,A0                      ; the return address
        PEA       -piDstRect(A6)
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; PicReadRgn                                                                                $0189AC
;
; Reads a region or a polygon from the picture into a new block. The two start with a word that
; gives their size. This entry reads the size and sets D4 to 2, because the size word is a part of
; the block. Then it continues in PicReadBlock.
;
; Name:  ours. GETHNDL in QuickDraw 1984, Pictures.a:1257
; In:    A6             PicItem's frame
;        (A5).L         address of the QuickDraw globals
; Out:   -piHandle1(A6) the new block
;        A0             the same handle
; Uses:  D0, D1, D4, D5, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984, Pictures.a:1257-1258
;---------------------------------------------------------------------------------------------------
PicReadRgn:
        MOVEQ     #2,D4                         ; the size word is in the block
        BSR.S     GetWord                       ; D0 = the size

;---------------------------------------------------------------------------------------------------
; PicReadBlock                                                                              $0189B0
;
; Makes a new block and reads data from the picture into it. If there is not sufficient memory, the
; routine does not return: PicAbort ends PicItem. A size of 32768 or more becomes negative. Then the
; result depends on NewHandle.
;
; Name:  ours. GETHND2 in QuickDraw 1984, Pictures.a:1259
; In:    D0.W           the size of the block
;        D4.W           2 = the block starts with its size word, 0 = the block has only data
;        A6             PicItem's frame
;        (A5).L         address of the QuickDraw globals
; Out:   -piHandle1(A6) the new block
;        A0             the same handle
; Uses:  D0, D1, D5, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984, Pictures.a:1259-1274. The source has an HLock at the end in place of the
;        HUnlock.
;---------------------------------------------------------------------------------------------------
PicReadBlock:
        EXT.L     D0
        MOVE.L    D0,D5
        _NewHandle
        BNE.W     PicAbort                      ; no memory: the picture ends here
        MOVE.L    A0,-piHandle1(A6)
        _HLock
        MOVEA.L   -piHandle1(A6),A0
        MOVEA.L   (A0),A0
        MOVE.W    D5,(A0)                       ; the size word. If D4 = 0, the data writes over it
        SUB.W     D4,D5                         ; the picture gave the size word already
        PEA       0(A0,D4.W)
        MOVE.W    D5,-(SP)
        JSR       GetPicData(PC)
        MOVEA.L   -piHandle1(A6),A0
        _HUnlock
        RTS

;---------------------------------------------------------------------------------------------------
; PicCallProc                                                                               $0189DC
;
; Calls the drawing routine and ends PicItem.
;
; Name:  ours. CALL0 in QuickDraw 1984, Pictures.a:1281
; In:    A0  the drawing routine. Its arguments are on the stack
;        A6  PicItem's frame
; Out:   none
; Uses:  D0-D7, A0-A4, A6, and what the grafProcs of the port change. D3-D7, A2-A4 and A6 get the
;        values of the caller of PicItem
; Apple: QuickDraw 1984, Pictures.a:1281-1282
;
;---------------------------------------------------------------------------------------------------
PicCallProc:
        JSR       (A0)
        BRA.S     PicDone

;---------------------------------------------------------------------------------------------------
; PicCallKill                                                                               $0189E0
;
; Calls the drawing routine, releases the block in piHandle1, and ends PicItem.
;
; Name:  ours. CALL1 in QuickDraw 1984, Pictures.a:1284
; In:    A0              the drawing routine. Its arguments are on the stack
;        -piHandle1(A6)  the block to release
; Out:   none
; Uses:  D0-D7, A0-A4, A6, and what the grafProcs of the port change. D3-D7, A2-A4 and A6 get the
;        values of the caller of PicItem
; Apple: QuickDraw 1984, Pictures.a:1284-1285
;
;---------------------------------------------------------------------------------------------------
PicCallKill:
        JSR       (A0)
        BRA.S     PicKill1

;---------------------------------------------------------------------------------------------------
; KILL2                                                                                     $0189E4
;
; Releases the blocks in piHandle2 and piHandle1, and ends PicItem. The entry PicKill1 releases only
; piHandle1.
;
; In:    -piHandle2(A6)  the mask region of a bitmap
;        -piHandle1(A6)  the other block
; Out:   none
; Uses:  D0, D3-D7, A0, A2-A4, A6. D3-D7, A2-A4 and A6 get the values of the caller of PicItem
; Apple: QuickDraw 1984, Pictures.a:1289-1294
;---------------------------------------------------------------------------------------------------
KILL2:
        MOVEA.L   -piHandle2(A6),A0
        _DisposHandle
PicKill1:
        MOVEA.L   -piHandle1(A6),A0
        _DisposHandle
        BRA.S     PicDone

;---------------------------------------------------------------------------------------------------
; PicAbort                                                                                  $0189F2
;
; Ends PicItem when there is not sufficient memory. It sets the stack back, from any depth of calls
; and arguments. The result FALSE tells DrawPicture to stop.
;
; Name:  ours. ABORT in QuickDraw 1984, Pictures.a:1296
; In:    A6  PicItem's frame
; Out:   piResult(A6).B  FALSE
; Uses:  D3-D7, A2-A4, A6: they get the values of the caller of PicItem
; Apple: QuickDraw 1984, Pictures.a:1296-1297
;---------------------------------------------------------------------------------------------------
PicAbort:
        MOVEA.L   -piSaveSP(A6),SP
        CLR.B     piResult(A6)                  ; FALSE

;---------------------------------------------------------------------------------------------------
; PicDone                                                                                   $0189FA
;
; The end of PicItem, for all opcodes.
;
; Name:  ours. DONE in QuickDraw 1984, Pictures.a:1299
; In:    A6  PicItem's frame
; Out:   none
; Uses:  D3-D7, A2-A4, A6: they get the values of the caller
; Apple: QuickDraw 1984, Pictures.a:1299-1300
;---------------------------------------------------------------------------------------------------
PicDone:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS
