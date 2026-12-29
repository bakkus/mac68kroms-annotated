; PICITEM1.s
; Plays one opcode of a picture
; $01FDFE-$020790
;
; The start of StdComment.s also tells about this file.
;
; FAULTS. PICITEM1 and SkipPicBytes have faults.

;---------------------------------------------------------------------------------------------------
; PICITEM1                                                                                  $01FDFE
;
; Plays one opcode of a picture. Opcodes below $20 change the port or the play state. The other
; opcodes draw, but $A0 and $A1 give a comment. For a shape, the high digit gives the object, and
; the low 3 bits give the verb. The routine maps
; the data from the picture's frame to the destination. Then it calls the drawing routine of the
; port, or the standard routine from the trap table.
;
; Some opcodes below $100 have no function. The routine knows the size of their data and skips them.
; An opcode above $FF goes to opcodeProc or STDOPCODEPROC. Thus an old system can play pictures of a
; later one.
;
; If there is no memory for a region, a polygon, a comment or pixels, the routine gives FALSE.
; Thus the remaining part of the picture is missing, and the caller gets no error.
;
; There are 5 faults:
;
; The opcodes $02, $09 and $0A write a pattern of 8 bytes directly into the port. In a color port,
; the same places have the handles of the patterns and the colors. DrawPicture then calls
; _DisposPixPat with the bits of a pattern as a handle. The opcodes $0E and $0F change only fgColor
; and bkColor, and not the RGB colors of a color port. Pictures of version 1 use all these opcodes.
; A later version calls BackPat, PenPat and ForeColor there (Pictures.a:144, 1573-1612).
;
; For a pixel map in an old port with its own grafProcs, the routine must make a bitmap. If there is
; no memory for it, the arguments of the bitsProc stay on the stack. The registers then get wrong
; values at the end. DrawPicture uses A3 after that: it writes the saved port to a wrong address.
;
; If there is no memory for the pixels or the mask region of a pixel map, its color table stays in
; memory. The same is true for the block of a polygon or a region with a reserved verb ($75 to $77,
; $85 to $87).
;
; The drawing opcodes come after SkipPicBytes. They are a part of this routine and use its frame.
;
; FUNCTION PicItem1(VAR playState: PicPlayRec): BOOLEAN
;
; In:    4(SP).L  address of the play state
;        (A5).L   address of the QuickDraw globals
; Out:   8(SP).B  FALSE at the end of the picture, or if the memory is full. The routine removes the
;                 argument
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Pictures.a:1335-1907
;---------------------------------------------------------------------------------------------------
PICITEM1:
        LINK.W    A6,#-cpiSaveSP
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVE.L    SP,-cpiSaveSP(A6)             ; for PicAbort
        MOVEA.L   (A5),A4                       ; A4 = the QuickDraw globals
        MOVEA.L   (A4),A3                       ; A3 = thePort
        MOVEA.L   piPlayState(A6),A2
        CLR.B     piResult(A6)                  ; FALSE: the end of the picture
        BSR.W     GetPicOp
        MOVE.W    D0,D7                         ; D7 = the opcode
        CMPI.W    #opEndPic,D7
        BEQ.W     PicDone
        BCS.S     PICITEM1.known                ; below $FF
        ; $100 and more: an opcode that this QuickDraw does not know. MOVEA does not change the
        ; condition codes of the MOVE before it. An old port has the short form of the QDProcs
        ; record, without opcodeProc.
        MOVE.L    grafProcs(A3),D0
        MOVEA.L   JStdOpcode,A0                 ; _StdOpcodeProc
        BEQ.S     PICITEM1.callOpcode           ; grafProcs is nil
        TST.W     portVersion(A3)
        BPL.S     PICITEM1.callOpcode           ; an old port
        MOVEA.L   D0,A0
        MOVEA.L   opcodeProc(A0),A0
PICITEM1.callOpcode:
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        MOVE.W    D7,-(SP)
        MOVE.W    playVersion(A2),-(SP)
        JSR       (A0)
        MOVE.B    #1,piResult(A6)               ; TRUE: there are more opcodes
        BRA.W     PicDone
PICITEM1.known:
        MOVE.B    #1,piResult(A6)               ; TRUE: there are more opcodes
        CMPI.W    #$20,D7
        BCS.S     PICITEM1.paramOp              ; below $20: a change of the port or the play state
        MOVE.B    D7,D0                         ; D0 = the object, in the high digit
        ANDI.W    #$F0,D0
        BTST      #3,D7                         ; bit 3: use the last rectangle again, or a different object
        SNE       -cpiSameFlag(A6)
        ANDI.W    #7,D7                         ; the verb
        LSR.W     #3,D0                         ; index in a table of words
        MOVE.W    PicDrawOps(PC,D0.W),D0
PicDrawJump:
        JMP       PicDrawOps(PC,D0.W)
PicDrawOps:
        DC.W      PicDone-PicDrawOps            ; $0x: not possible here
        DC.W      PicDone-PicDrawOps            ; $1x: not possible here
        DC.W      PicOpLineText-PicDrawOps      ; $2x: lines, and text if bit 3 is set
        DC.W      PicOpRects-PicDrawOps         ; $3x: rectangles
        DC.W      PicOpRRects-PicDrawOps        ; $4x: round rectangles
        DC.W      PicOpOvals-PicDrawOps         ; $5x: ovals
        DC.W      PicOpArcs-PicDrawOps          ; $6x: arcs
        DC.W      PicOpPolys-PicDrawOps         ; $7x: polygons
        DC.W      PicOpRgns-PicDrawOps          ; $8x: regions
        DC.W      PicOpBits-PicDrawOps          ; $9x: bitmaps and pixel maps
        DC.W      PicOpComment-PicDrawOps       ; $Ax: comments
        DC.W      PicDone-PicDrawOps            ; $Bx: reserved, without data
        DC.W      PicDone-PicDrawOps            ; $Cx: reserved, without data
        DC.W      PicSkipShort-PicDrawOps       ; $Dx: reserved, a word with the size, then the data
        DC.W      PicSkipLong-PicDrawOps        ; $Ex: reserved, a long word with the size, then the data
        DC.W      PicSkipLong-PicDrawOps        ; $F0 to $FE: the same
PICITEM1.paramOp:
        ANDI.W    #$1F,D7
        ADD.W     D7,D7                         ; index in a table of words
        MOVE.W    PicParamOps(PC,D7.W),D0
        JMP       PicParamOps(PC,D0.W)
PicParamOps:
        DC.W      PicDone-PicParamOps           ; $00: no operation
        DC.W      PicOpClip-PicParamOps         ; $01: clip region
        DC.W      PicOpBkPat-PicParamOps        ; $02: background pattern
        DC.W      PicOpTxFont-PicParamOps       ; $03: font
        DC.W      PicOpTxFace-PicParamOps       ; $04: text style
        DC.W      PicOpTxMode-PicParamOps       ; $05: text mode
        DC.W      PicOpSpExtra-PicParamOps      ; $06: more width for each space
        DC.W      PicOpPnSize-PicParamOps       ; $07: pen size
        DC.W      PicOpPnMode-PicParamOps       ; $08: pen mode
        DC.W      PicOpPnPat-PicParamOps        ; $09: pen pattern
        DC.W      PicOpFillPat-PicParamOps      ; $0A: fill pattern
        DC.W      PicOpOvSize-PicParamOps       ; $0B: size of the round corners
        DC.W      PicOpOrigin-PicParamOps       ; $0C: change of the origin
        DC.W      PicOpTxSize-PicParamOps       ; $0D: text size
        DC.W      PicOpFgColor-PicParamOps      ; $0E: foreground color, one of the 8 old colors
        DC.W      PicOpBkColor-PicParamOps      ; $0F: background color, one of the 8 old colors
        DC.W      PicOpTxRatio-PicParamOps      ; $10: scale of the text
        DC.W      PicOpVersion-PicParamOps      ; $11: version of the picture
        DC.W      PicOpBkPixPat-PicParamOps     ; $12: background pattern with colors
        DC.W      PicOpPnPixPat-PicParamOps     ; $13: pen pattern with colors
        DC.W      PicOpFillPixPat-PicParamOps   ; $14: fill pattern with colors
        DC.W      PicOpPnLocHFrac-PicParamOps   ; $15: fraction of the horizontal text location
        DC.W      PicOpChExtra-PicParamOps      ; $16: more width for each character
        DC.W      PicDone-PicParamOps           ; $17 to $19: no operation
        DC.W      PicDone-PicParamOps
        DC.W      PicDone-PicParamOps
        DC.W      PicOpRGBFgCol-PicParamOps     ; $1A: foreground color, RGB
        DC.W      PicOpRGBBkCol-PicParamOps     ; $1B: background color, RGB
        DC.W      PicOpHiliteMode-PicParamOps   ; $1C: use the highlight color for the next inversion
        DC.W      PicOpHiliteColor-PicParamOps  ; $1D: highlight color, RGB
        DC.W      PicOpDefHilite-PicParamOps    ; $1E: the highlight color of the system
        DC.W      PicOpOpColor-PicParamOps      ; $1F: the color for the arithmetic modes
PicOpClip:
        ; Opcode $01, clip region. playTheClip keeps it in the coordinates of the picture, because a
        ; change of the origin must map it again.
        BSR.W     PicReadRgn                    ; a region into piHandle1
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    -piHandle1(A6),-(SP)
        MOVE.L    playTheClip(A2),-(SP)
PICITEM1.setClip:
        JSR       ([$1170.W,ZA0,ZA0.W])         ; _CopyRgn. PicOpOrigin comes here with 2 other regions on the stack
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    -piHandle1(A6),-(SP)
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       ([$11EC.W,ZA0,ZA0.W])         ; _MapRgn
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    -piHandle1(A6),-(SP)
        MOVE.L    playUserClip(A2),-(SP)
        MOVE.L    clipRgn(A3),-(SP)
        JSR       ([$1190.W,ZA0,ZA0.W])         ; _SectRgn: the clip of the program stays a limit
        BRA.W     PicKill1
        ; Read 8, 4 or 2 bytes into the field of the port at A3.
PICITEM1.get8:
        MOVEQ     #8,D6
        BRA.W     PicReadPortField
PICITEM1.get4:
        MOVEQ     #4,D6
        BRA.W     PicReadPortField              ; 4 bytes
PICITEM1.get2:
        MOVEQ     #2,D6
        BRA.W     PicReadPortField              ; 2 bytes
PicOpFgColor:
        ; The opcodes that only change one field of the port. A3 becomes the address of the field.
        LEA       fgColor(A3),A3                ; a color port keeps its old RGB color: a fault
        BRA.S     PICITEM1.get4
PicOpBkColor:
        LEA       bkColor(A3),A3
        BRA.S     PICITEM1.get4
PicOpBkPat:
        LEA       bkPat(A3),A3                  ; in a color port, this is the handle of the pattern: a fault
        BRA.S     PICITEM1.get8
PicOpTxFont:
        LEA       txFont(A3),A3
        BRA.S     PICITEM1.get2
PicOpTxFace:
        LEA       txFace(A3),A3
        MOVEQ     #1,D6                         ; one byte
        BRA.W     PicReadPortField
PicOpTxMode: PEA       txMode(A3)               ; the address of the field
        BRA.W     PICITEM1.getMode
PicOpTxSize:
        LEA       txSize(A3),A3                 ; the size is not scaled here: StdText gets the scale
        BRA.S     PICITEM1.get2
PicOpSpExtra:
        LEA       spExtra(A3),A3
        BRA.S     PICITEM1.get4
PicOpPnSize:
        ; Opcode $07, pen size: scaled. A size of more than 0 stays at least 1.
        JSR       GetLong(PC)
        MOVE.L    D0,pnSize(A3)
        PEA       pnSize(A3)
        MOVEA.L   piPlayState(A6),A2
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       ([$11E0.W,ZA0,ZA0.W])         ; _ScalePt: a size of more than 0 stays at least 1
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
        JSR       ([$11E0.W,ZA0,ZA0.W])         ; _ScalePt
        BRA.W     PicDone
        ; Opcode $11, version. Version 1 has 1 byte with the opcode and 1 byte with the number.
        ; Version 2 has the word $0011 and the word $02FF. Until this opcode the routine reads
        ; bytes. Thus it takes the first 0 of version 2 as an opcode without operation.
PicOpVersion: JSR       GetUByte(PC)
        CMPI.W    #pictVersion,D0
        BEQ.S     PICITEM1.putVersion
        MOVE.W    D0,D6                         ; the high byte
        LSL.W     #8,D6
        JSR       GetUByte(PC)
        MOVE.B    D0,D6
        MOVE.W    D6,D0
PICITEM1.putVersion:
        MOVEA.L   piPlayState(A6),A3
        MOVE.W    D0,playVersion(A3)
        BRA.W     PicDone
        ; Opcodes $08 and $05, transfer modes. An old port with its own grafProcs gets the most
        ; equivalent one of the old modes. The routines of such a port can be from before the
        ; arithmetic modes.
PicOpPnMode: PEA       pnMode(A3)
PICITEM1.getMode:
        JSR       GetWord(PC)
        TST.W     portVersion(A3)
        BMI.S     PICITEM1.setMode              ; a color port can use all modes
        TST.L     grafProcs(A3)
        BEQ.S     PICITEM1.setMode              ; the standard routines know all modes too
        BTST      #5,D0
        BEQ.S     PICITEM1.setMode              ; not an arithmetic mode
        ANDI.W    #7,D0
        MOVE.B    PICITEM1.oldModes(PC,D0.W),D0
PICITEM1.setMode:
        MOVEA.L   (SP)+,A0                      ; the address of the field
        MOVE.W    D0,(A0)
        BRA.W     PicDone
PICITEM1.oldModes:
        DC.B      srcCopy,srcBic,srcXor,srcOr   ; for blend, addPin, addOver, subPin
        DC.B      srcOr,srcBic,srcXor,srcOr     ; for transparent, addMax, subOver, adMin
PicOpPnPat:
        LEA       pnPat(A3),A3                  ; in a color port, this is the handle of the pattern: a fault
        BRA.W     PICITEM1.get8
PicOpFillPat:
        LEA       fillPat(A3),A3                ; in a color port, these are parts of the 2 RGB colors: a fault
        BRA.W     PICITEM1.get8
PicOpOvSize:
        ; Opcode $0B, size of the round corners: scaled, for the subsequent round rectangles.
        JSR       GetLong(PC)
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    D0,playOvalSize(A2)
        PEA       playOvalSize(A2)
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       ([$11E0.W,ZA0,ZA0.W])         ; _ScalePt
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
        ; The clip has a new position too. The stack gets the arguments for the CopyRgn at .setClip.
        ; The result of NewRgn is the destination, and it is also piHandle1.
        MOVE.L    playTheClip(A2),-(SP)
        CLR.L     -(SP)
        JSR       ([$1160.W,ZA0,ZA0.W])         ; _NewRgn
        MOVE.L    (SP),-piHandle1(A6)
        BRA.W     PICITEM1.setClip
PicOpRGBFgCol: JSR       GetLong(PC)            ; red and green
        MOVE.L    D0,D6
        JSR       GetWord(PC)                   ; blue
        MOVE.W    D0,-(SP)
        MOVE.L    D6,-(SP)
        MOVE.L    SP,-(SP)                      ; the address of the RGBColor on the stack
        JSR       ([$1650.W,ZA0,ZA0.W])         ; _RGBForeColor
        ADDQ.W    #6,SP
        BRA.W     PicDone
PicOpRGBBkCol: JSR       GetLong(PC)
        MOVE.L    D0,D6
        JSR       GetWord(PC)
        MOVE.W    D0,-(SP)
        MOVE.L    D6,-(SP)
        MOVE.L    SP,-(SP)
        JSR       ([$1654.W,ZA0,ZA0.W])         ; _RGBBackColor
        ADDQ.W    #6,SP
        BRA.W     PicDone
        ; Opcodes $12 to $14, color patterns. A color port has the handle of a PixPat, and an old
        ; port has 8 bytes. The addresses are the same, except for the fill pattern. GETPICPIXPAT
        ; gets the 2 arguments, and uses the one for the kind of the port.
PicOpBkPixPat: PEA       bkPat(A3)
        MOVE.L    bkPixPat(A3),-(SP)
        BRA.S     PICITEM1.getPixPat
PicOpPnPixPat: PEA       pnPat(A3)
        MOVE.L    pnPixPat(A3),-(SP)
        BRA.S     PICITEM1.getPixPat
PicOpFillPixPat: PEA       fillPat(A3)
        MOVE.L    fillPixPat(A3),-(SP)
PICITEM1.getPixPat:
        JSR       GETPICPIXPAT(PC)
        BRA.W     PicDone
PicOpPnLocHFrac: JSR       GetWord(PC)
        TST.W     portVersion(A3)
        BPL.S     PICITEM1.ignore               ; only a color port has this field
        MOVEA.L   piPlayState(A6),A2
        MOVE.W    D0,playNewHFrac(A2)           ; for the next text
PICITEM1.ignore:
        BRA.W     PicDone
PicOpChExtra: JSR       GetWord(PC)
        TST.W     portVersion(A3)
        BPL.S     PICITEM1.ignore
        MOVE.W    D0,chExtra(A3)
        BRA.W     PicDone
PicOpHiliteMode: BCLR      #hiliteBit,HiliteMode ; 0 = the next inversion uses the highlight color
        BRA.W     PicDone
PicOpHiliteColor: JSR       GetLong(PC)         ; red and green
        MOVE.L    D0,D6
        JSR       GetWord(PC)                   ; blue
        TST.W     portVersion(A3)
        BPL.S     PICITEM1.hiliteDone           ; only a color port has this field
        MOVEA.L   grafVars(A3),A0
        MOVEA.L   (A0),A0
        MOVE.L    D6,rgbHiliteColor(A0)
        MOVE.W    D0,rgbHiliteColor+blue(A0)
PICITEM1.hiliteDone:
        BRA.W     PicDone
PicOpDefHilite: TST.W     portVersion(A3)
        BPL.S     PICITEM1.defaultDone
        MOVEA.L   grafVars(A3),A0
        MOVEA.L   (A0),A0
        MOVE.L    HiliteRGB,rgbHiliteColor(A0)
        MOVE.W    HiliteRGB+4,rgbHiliteColor+blue(A0)
PICITEM1.defaultDone:
        BRA.W     PicDone
PicOpOpColor: JSR       GetLong(PC)             ; red and green
        MOVE.L    D0,D6
        JSR       GetWord(PC)                   ; blue
        TST.W     portVersion(A3)
        BPL.S     PICITEM1.opColorDone
        MOVEA.L   grafVars(A3),A0
        MOVEA.L   (A0),A0
        MOVE.L    D6,rgbOpColor(A0)
        MOVE.W    D0,rgbOpColor+blue(A0)
PICITEM1.opColorDone:
        BRA.W     PicDone
PicSkipObject:
        ; Skip the data of an opcode without a function. PicSkipObject: D0 = the size, D1 = the size
        ; if the opcode uses the last rectangle again.
        TST.B     -cpiSameFlag(A6)
        BEQ.S     PICITEM1.skip
        MOVE.L    D1,D0
        BRA.S     PICITEM1.skip
PicSkipLong: JSR       GetLong(PC)              ; a long word with the size
        BRA.S     PICITEM1.skip
PicSkipShort:
        JSR       GetWord(PC)                   ; a word with the size, no sign
        SWAP      D0                            ; clear the high word
        CLR.W     D0
        SWAP      D0
PICITEM1.skip:
        BSR.S     SkipPicBytes
        BRA.W     PicDone

;---------------------------------------------------------------------------------------------------
; SkipPicBytes                                                                              $02019E
;
; Reads bytes of the picture and does not use them. It reads parts of at most 256 bytes into a
; buffer on the stack. Thus the position in the picture moves, also if the program has its own
; getPicProc.
;
; After this small routine, the drawing opcodes of PICITEM1 follow. They use its frame at A6 and end
; at PicDone. In them, A3 is the port, A4 the QuickDraw globals, and D7 the verb.
;
; In:    D0.L     the number of bytes
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Name:  ours. IGCOUNT in Apple's source
; Apple: QuickDraw/Pictures.a:1909-1927. The drawing opcodes: 1944-2880
;---------------------------------------------------------------------------------------------------
SkipPicBytes:
        MOVEM.L   D6-D7,-(SP)
        MOVE.L    #$100,D6                      ; D6 = 256
        SUBA.L    D6,SP
        MOVE.L    D0,D7                         ; D7 = the bytes that remain
        BEQ.S     SkipPicBytes.skipped
SkipPicBytes.part:
        MOVE.W    D6,D0
        CMP.L     D6,D7
        BGE.S     SkipPicBytes.readPart
        MOVE.W    D7,D0                         ; fewer than 256 bytes
SkipPicBytes.readPart:
        MOVE.L    SP,-(SP)                      ; the buffer
        MOVE.W    D0,-(SP)
        JSR       GetPicData(PC)
        SUB.L     D6,D7
        BGT.S     SkipPicBytes.part
SkipPicBytes.skipped:
        ADDA.L    D6,SP
        MOVEM.L   (SP)+,D6-D7
        RTS
        ; Lines. $20: start and end point. $21: only the end point, from the last pen location. $22:
        ; start point and a short change. $23: only a short change.
PicOpLineText: CMPI.W    #3,D7
        BGT.S     PicSkipShort                  ; $24 to $27, $2C to $2F: not used
        TST.B     -cpiSameFlag(A6)
        BNE.W     SkipPicBytes.text             ; bit 3 of the opcode: text
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    playPenLoc(A2),D0             ; the end of the last line
        ROR.W     #1,D7                         ; bit 0: start at the last pen location
        BCS.S     SkipPicBytes.haveStart
        JSR       GetLong(PC)
SkipPicBytes.haveStart:
        MOVE.L    D0,pnLoc(A3)
        MOVE.L    D0,-cpiNewPt(A6)
        MOVEA.L   piPlayState(A6),A2
        PEA       pnLoc(A3)
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       ([$11E4.W,ZA0,ZA0.W])         ; _MapPt
        ROR.W     #1,D7                         ; bit 1: the short change
        BCS.S     SkipPicBytes.shortLine
        JSR       GetLong(PC)
        MOVE.L    D0,-cpiNewPt(A6)              ; the end point
        BRA.S     SkipPicBytes.haveEnd
SkipPicBytes.shortLine:
        BSR.W     GETSBYTE                      ; 2 bytes with a sign: horizontal, vertical
        ADD.W     D0,h-cpiNewPt(A6)
        BSR.W     GETSBYTE
        ADD.W     D0,-cpiNewPt(A6)
SkipPicBytes.haveEnd:
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    -cpiNewPt(A6),playPenLoc(A2)  ; the next line can start here
        PEA       -cpiNewPt(A6)
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       ([$11E4.W,ZA0,ZA0.W])         ; _MapPt
        MOVE.L    -cpiNewPt(A6),-(SP)
        MOVEA.L   JStdLine,A0                   ; _StdLine
        MOVE.L    grafProcs(A3),D0
        BEQ.S     SkipPicBytes.callLine         ; grafProcs is nil. The same test comes before each call below
        MOVEA.L   D0,A0
        MOVEA.L   lineProc(A0),A0
SkipPicBytes.callLine:
        BRA.W     PicCallProc
        ; Text. $28: a full location. $29: a horizontal change. $2A: a vertical change. $2B: the two
        ; changes. A change is 1 byte without a sign.
SkipPicBytes.text:
        MOVEA.L   piPlayState(A6),A2
        MOVE.W    playNewHFrac(A2),playTxHFrac(A2) ; the fraction from opcode $15
        MOVE.W    #-$8000,playNewHFrac(A2)      ; 1/2 for the text after this one
        ANDI.W    #3,D7
        BEQ.S     SkipPicBytes.longText
        ROR.W     #1,D7                         ; bit 0: horizontal
        BCC.S     SkipPicBytes.testVert
        JSR       GetUByte(PC)
        MOVEA.L   piPlayState(A6),A2
        ADD.W     D0,playTextLoc+h(A2)
SkipPicBytes.testVert:
        ROR.W     #1,D7                         ; bit 1: vertical
        BCC.S     SkipPicBytes.getText
        JSR       GetUByte(PC)
        MOVEA.L   piPlayState(A6),A2
        ADD.W     D0,playTextLoc(A2)
        BRA.S     SkipPicBytes.getText
SkipPicBytes.longText:
        JSR       GetLong(PC)                   ; the full location
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    D0,playTextLoc(A2)
SkipPicBytes.getText:
        JSR       GetUByte(PC)
        MOVE.W    D0,D6                         ; D6 = the number of characters
        PEA       -cpiTxData(A6)
        MOVE.W    D6,-(SP)
        JSR       GetPicData(PC)
        MOVE.L    playTextLoc(A2),pnLoc(A3)
        MOVEA.L   piPlayState(A6),A2
        CMPI.W    #pictVersion,playVersion(A2)
        BEQ.S     SkipPicBytes.mapInteger       ; version 1 has no fractions
        TST.W     portVersion(A3)
        BPL.S     SkipPicBytes.mapInteger       ; only a color port has a field for the fraction
        ; Map the location as 2 Fixed numbers. Thus the fraction of the position stays.
        MOVE.W    playTxHFrac(A2),-(SP)         ; horizontal, fraction
        MOVE.W    playTextLoc+h(A2),-(SP)       ; horizontal, integer
        MOVE.W    #-$8000,-(SP)                 ; vertical, fraction: 1/2
        MOVE.W    playTextLoc(A2),-(SP)         ; vertical, integer
        MOVE.L    SP,-(SP)                      ; the address of the point
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       MAPFIXPT(PC)
        MOVE.W    (SP)+,pnLoc(A3)               ; vertical
        MOVE.W    (SP)+,D0                      ; its fraction is not used
        MOVE.W    (SP)+,pnLoc+h(A3)             ; horizontal
        MOVE.W    (SP)+,pnLocHFrac(A3)
        BRA.S     SkipPicBytes.drawText
SkipPicBytes.mapInteger:
        PEA       pnLoc(A3)
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       ([$11E4.W,ZA0,ZA0.W])         ; _MapPt
        ; StdText(byteCount, textBuf, numer, denom)
SkipPicBytes.drawText:
        MOVE.W    D6,-(SP)
        PEA       -cpiTxData(A6)
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    playNumer(A2),-(SP)
        MOVE.L    playDenom(A2),-(SP)
        MOVEA.L   JStdText,A0                   ; _StdText
        MOVE.L    grafProcs(A3),D0
        BEQ.S     SkipPicBytes.callText
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0                       ; textProc
SkipPicBytes.callText:
        BRA.W     PicCallProc
        ; Rectangles, $30 to $34. $38 to $3C use the last rectangle again, and have no data.
PicOpRects: CMPI.W    #4,D7
        BLE.W     PicOpRect
        MOVEQ     #8,D0                         ; verbs 5 to 7 have no function: 8 bytes
        MOVEQ     #0,D1                         ; or no data
        BRA.W     PicSkipObject
PicOpRect:
        MOVE.B    D7,-(SP)                      ; the verb
        BSR.W     PicGetRect                    ; PicGetRect puts the address of the mapped rectangle on the stack
        MOVEA.L   JStdRect,A0                   ; _StdRect
        MOVE.L    grafProcs(A3),D0
        BEQ.S     SkipPicBytes.callRect
        MOVEA.L   D0,A0
        MOVEA.L   rectProc(A0),A0
SkipPicBytes.callRect:
        BRA.W     PicCallProc
        ; Round rectangles, $40 to $4C. The size of the corners comes from opcode $0B.
PicOpRRects: CMPI.W    #4,D7
        BLE.W     PicOpRRect
        MOVEQ     #8,D0
        MOVEQ     #0,D1
        BRA.W     PicSkipObject
PicOpRRect:
        ; In QuickDraw 1984 this is RRECTOP (Pictures.a:917).
        MOVE.B    D7,-(SP)
        BSR.W     PicGetRect
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    playOvalSize(A2),-(SP)
        MOVEA.L   JStdRRect,A0                  ; _StdRRect
        MOVE.L    grafProcs(A3),D0
        BEQ.S     SkipPicBytes.callRRect
        MOVEA.L   D0,A0
        MOVEA.L   rRectProc(A0),A0
SkipPicBytes.callRRect:
        BRA.W     PicCallProc
        ; Ovals, $50 to $5C.
PicOpOvals: CMPI.W    #4,D7
        BLE.W     PicOpOval
        MOVEQ     #8,D0
        MOVEQ     #0,D1
        BRA.W     PicSkipObject
PicOpOval:
        MOVE.B    D7,-(SP)
        BSR.W     PicGetRect
        MOVEA.L   JStdOval,A0                   ; _StdOval
        MOVE.L    grafProcs(A3),D0
        BEQ.S     SkipPicBytes.callOval
        MOVEA.L   D0,A0
        MOVEA.L   ovalProc(A0),A0
SkipPicBytes.callOval:
        BRA.W     PicCallProc
        ; Arcs, $60 to $6C. The rectangle can be the last one, but the 2 angles are always there.
PicOpArcs: CMPI.W    #4,D7
        BLE.W     SkipPicBytes.arc
        MOVEQ     #$C,D0                        ; not used: a rectangle and 2 angles
        MOVEQ     #4,D1                         ; or 2 angles
        BRA.W     PicSkipObject
SkipPicBytes.arc:
        MOVE.B    D7,-(SP)
        BSR.W     PicGetRect
        JSR       GetWord(PC)                   ; the start angle
        MOVE.W    D0,-(SP)
        JSR       GetWord(PC)                   ; the angle of the arc
        MOVE.W    D0,-(SP)
        MOVEA.L   JStdArc,A0                    ; _StdArc
        MOVE.L    grafProcs(A3),D0
        BEQ.S     SkipPicBytes.callArc
        MOVEA.L   D0,A0
        MOVEA.L   arcProc(A0),A0
SkipPicBytes.callArc:
        BRA.W     PicCallProc
        ; Polygons, $70 to $74. For opcodes $78 to $7C, the code reads a polygon too.
PicOpPolys: CMPI.W    #4,D7
        BLE.W     SkipPicBytes.poly
        TST.B     -cpiSameFlag(A6)              ; verbs without a function
        BNE.S     SkipPicBytes.polyDone         ; $7D to $7F: no data
        BSR.W     PicReadRgn                    ; the code does not release this block
SkipPicBytes.polyDone:
        BRA.W     PicDone
SkipPicBytes.poly:
        BSR.W     PicReadRgn                    ; a polygon starts with its size, the same as a region
        MOVE.L    -piHandle1(A6),-(SP)
        MOVEA.L   piPlayState(A6),A2
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       ([$11F0.W,ZA0,ZA0.W])         ; _MapPoly
        MOVE.B    D7,-(SP)
        MOVE.L    -piHandle1(A6),-(SP)
        MOVEA.L   JStdPoly,A0                   ; _StdPoly
        MOVE.L    grafProcs(A3),D0
        BEQ.S     SkipPicBytes.callPoly
        MOVEA.L   D0,A0
        MOVEA.L   polyProc(A0),A0
SkipPicBytes.callPoly:
        BRA.W     PicCallKill
        ; Regions, $80 to $84. For opcodes $88 to $8C, the code reads a region too.
PicOpRgns: CMPI.W    #4,D7
        BLE.W     SkipPicBytes.region
        TST.B     -cpiSameFlag(A6)              ; verbs without a function
        BNE.S     SkipPicBytes.regionDone
        BSR.W     PicReadRgn                    ; the code does not release this block
SkipPicBytes.regionDone:
        BRA.W     PicDone
SkipPicBytes.region:
        BSR.W     PicReadRgn
        MOVE.L    -piHandle1(A6),-(SP)
        MOVEA.L   piPlayState(A6),A2
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       ([$11EC.W,ZA0,ZA0.W])         ; _MapRgn
        MOVE.B    D7,-(SP)
        MOVE.L    -piHandle1(A6),-(SP)
        MOVEA.L   JStdRgn,A0                    ; _StdRgn
        MOVE.L    grafProcs(A3),D0
        BEQ.S     SkipPicBytes.callRgn
        MOVEA.L   D0,A0
        MOVEA.L   rgnProc(A0),A0
SkipPicBytes.callRgn:
        BRA.W     PicCallKill
        ; Bitmaps and pixel maps. $90: a rectangle. $91: with a mask region. $98 and $99: the same
        ; with packed rows. GETPMDATA knows from rowBytes if a row is packed, thus the 2 pairs use
        ; the same code.
PicOpBits: CMPI.W    #1,D7
        BGT.W     PicSkipShort                  ; the other opcodes of this group have no function
        JSR       GetWord(PC)
        MOVE.W    D0,rowBytes-cpiSrcPix(A6)
        MOVEQ     #8,D1                         ; a bitmap: only the bounds
        MOVE.W    D0,D6                         ; D6 = rowBytes, for the test below
        BPL.S     SkipPicBytes.getMap
        MOVEQ     #pmRec-pmBounds,D1            ; a pixel map: all fields from the bounds on
SkipPicBytes.getMap:
        PEA       bounds-cpiSrcPix(A6)
        MOVE.W    D1,-(SP)
        JSR       GetPicData(PC)
        TST.W     D6
        BPL.S     SkipPicBytes.getRects         ; a bitmap has no color table
        MOVEQ     #ctRec,D0                     ; GETPICTABLE makes the block larger
        JSR       RNEWHANDLE(PC)
        MOVE.L    A0,pmTable-cpiSrcPix(A6)
        MOVE.L    A0,-(SP)
        JSR       GETPICTABLE(PC)
SkipPicBytes.getRects:
        PEA       -piSrcRect(A6)                ; the 2 rectangles follow each other in the frame
        MOVE.W    #$10,-(SP)
        JSR       GetPicData(PC)
        MOVEA.L   piPlayState(A6),A2
        PEA       -piDstRect(A6)
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       ([$11E8.W,ZA0,ZA0.W])         ; _MapRect
        ; StdBits(srcBits, srcRect, dstRect, mode, maskRgn)
        PEA       -cpiSrcPix(A6)
        PEA       -piSrcRect(A6)
        PEA       -piDstRect(A6)
        JSR       GetWord(PC)                   ; the mode
        MOVE.W    D0,-(SP)
        CLR.L     -(SP)                         ; maskRgn = nil
        TST.W     D7                            ; the verb: 0 = no mask region
        BEQ.S     SkipPicBytes.haveMask
        BSR.W     PicReadRgn
        MOVE.L    -piHandle1(A6),-(SP)
        MOVEA.L   piPlayState(A6),A2
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       ([$11EC.W,ZA0,ZA0.W])         ; _MapRgn
        MOVE.L    -piHandle1(A6),(SP)           ; maskRgn
        MOVE.L    -piHandle1(A6),-piHandle2(A6) ; piHandle1 becomes the pixels
        ; Get a block for the pixels: height * rowBytes.
SkipPicBytes.haveMask:
        MOVE.W    bounds+bottom-cpiSrcPix(A6),D6
        SUB.W     bounds-cpiSrcPix(A6),D6       ; D6 = the height
        MOVE.W    D6,D5
        MOVE.W    rowBytes-cpiSrcPix(A6),D0
        ANDI.W    #rbMask,D0
        MULU.W    D0,D5                         ; D5 = the size
        MOVE.L    D5,D0
        _NewHandle
        BEQ.S     SkipPicBytes.haveBlock
        MOVEA.L   (SP)+,A0                      ; no memory: release the mask region, or nil
        _DisposHandle
        BRA.W     PicAbort                      ; the color table stays in memory: a fault
SkipPicBytes.haveBlock:
        MOVE.L    A0,-piHandle1(A6)
        PEA       -cpiSrcPix(A6)
        MOVE.L    A0,-(SP)
        JSR       GETPMDATA(PC)
        MOVEA.L   -piHandle1(A6),A0
        _HLock
        MOVE.L    (A0),baseAddr-cpiSrcPix(A6)
        MOVEA.L   JStdBits,A0                   ; _StdBits
        MOVE.L    grafProcs(A3),D0
        BEQ.S     SkipPicBytes.callBits         ; the standard routine
        TST.W     rowBytes-cpiSrcPix(A6)
        BPL.S     SkipPicBytes.useProc          ; a bitmap
        TST.W     portVersion(A3)
        BMI.S     SkipPicBytes.useProc          ; a color port
        ; A pixel map in an old port with its own grafProcs. These routines are from before color,
        ; and can know only bitmaps. Thus the routine first copies the image into a new bitmap of
        ; the same size.
        LEA       rowBytes-cpiSrcPix(A6),A0
        MOVEQ     #0,D0
        MOVE.W    (A0)+,D0
        ANDI.W    #rbMask,D0
        LSL.L     #3,D0                         ; bytes to bits
        DIVU.W    pixelSize-cpiSrcPix(A6),D0    ; D0 = the pixels in a row
        ADDI.W    #$F,D0                        ; up to a full word
        LSR.L     #4,D0                         ; pixels to words
        BEQ.S     SkipPicBytes.bitsDone         ; no width. The arguments stay on the stack here too
        ADD.W     D0,D0                         ; words to bytes
        LEA       rowBytes-cpiSrcBits(A6),A1
        MOVE.W    D0,(A1)+
        MOVE.L    (A0)+,(A1)+                   ; bounds, top and left
        MOVE.L    (A0)+,(A1)+                   ; bounds, bottom and right
        MULU.W    D6,D0                         ; D6 = the height
        _NewHandle
        BNE.S     SkipPicBytes.bitsDone         ; no memory. The 18 bytes of arguments stay on the stack: a fault
        _HLock
        MOVE.L    (A0),baseAddr-cpiSrcBits(A6)
        MOVE.L    A0,-(SP)
        PEA       -cpiSrcPix(A6)
        PEA       -cpiSrcBits(A6)
        PEA       bounds-cpiSrcPix(A6)          ; srcRect
        MOVE.L    (SP),-(SP)                    ; dstRect: the same
        CLR.W     -(SP)                         ; srcCopy
        CLR.L     -(SP)                         ; no mask region
        JSR       ([$11B0.W,ZA0,ZA0.W])         ; _CopyBits
        MOVEA.L   -piHandle1(A6),A0             ; the pixels are not necessary after this
        _DisposHandle
        MOVE.L    (SP)+,-piHandle1(A6)          ; the bitmap
        LEA       -cpiSrcBits(A6),A0
        MOVE.L    A0,$E(SP)                     ; replace the first argument, srcBits, which is above the others
        MOVE.L    grafProcs(A3),D0
SkipPicBytes.useProc:
        MOVEA.L   D0,A0
        MOVEA.L   bitsProc(A0),A0
SkipPicBytes.callBits:
        JSR       (A0)                          ; it removes the 5 arguments
SkipPicBytes.bitsDone:
        MOVEA.L   -piHandle1(A6),A0
        _HUnlock
        TST.W     rowBytes-cpiSrcPix(A6)
        BPL.S     SkipPicBytes.noTable
        MOVEA.L   pmTable-cpiSrcPix(A6),A0
        _DisposHandle
SkipPicBytes.noTable:
        TST.W     D7                            ; was there a mask region?
        BEQ.W     PicKill1
        BRA.W     KILL2
        ; Comments. $A0: only the type. $A1: the type, the size and the data.
PicOpComment: TST.B     -cpiSameFlag(A6)
        BNE.W     PicSkipShort                  ; $A8 to $AF: not used
        CMPI.W    #1,D7
        BGT.W     PicSkipShort                  ; $A2 to $A7: not used
        JSR       GetWord(PC)                   ; the type of the comment
        MOVE.W    D0,-(SP)
        TST.B     D7
        BNE.S     SkipPicBytes.longComment
        CLR.W     -(SP)                         ; dataSize = 0
        CLR.L     -(SP)                         ; dataHandle = nil
        MOVEA.L   JStdComment,A0                ; _StdComment
        MOVE.L    grafProcs(A3),D0
        BEQ.S     SkipPicBytes.callShort
        MOVEA.L   D0,A0
        MOVEA.L   commentProc(A0),A0
SkipPicBytes.callShort:
        BRA.W     PicCallProc
SkipPicBytes.longComment:
        JSR       GetWord(PC)
        MOVE.W    D0,-(SP)                      ; the size
        CLR.W     D4                            ; the size word is not a part of the data
        BSR.W     PicReadBlock
        MOVE.L    -piHandle1(A6),-(SP)
        MOVEA.L   JStdComment,A0
        MOVE.L    grafProcs(A3),D0
        BEQ.S     SkipPicBytes.callLong
        MOVEA.L   D0,A0
        MOVEA.L   commentProc(A0),A0
SkipPicBytes.callLong:
        BRA.W     PicCallKill
        ; Hidden code, as evidence against a company that copies the ROM. A person starts it from a
        ; debugger with G and the address of this line, $40820638.
        ; No branch, call or address of the ROM goes to this line. A jump to a calculated address is
        ; possible.
        ; The code copies an image of 32 by 25 points to the top left corner of the screen, and then
        ; loops. The image has the text STOLEN FROM APPLE COMPUTER and an Apple logo.
        ; The code is from a machine with 1 bit for each pixel. InitGraf divides rowBytes of
        ; screenBits by the depth of the screen. Thus with 8 bits the 25 parts of the image do not
        ; come below each other. Only a screen with 1 bit shows the image correctly.
        ; Andy Hertzfeld tells the reason for such a picture in the ROM of the first Macintosh.
        ; Steve Jobs wanted to show it on the copied machine, as evidence. See "Stolen From Apple",
        ; August 1983, https://folklore.org/Stolen_From_Apple.html.
        ; The same image is in QuickDraw 1984, Pictures.a:1121-1160.
        MOVEA.L   (A5),A0                       ; the QuickDraw globals
        MOVEA.L   screenBits(A0),A1             ; baseAddr: the address of the screen
        MOVE.W    screenBits+rowBytes(A0),D0
        ANDI.W    #rbMask,D0
        LEA       SkipPicBytes.stolenImage(PC),A0
        MOVEQ     #24,D1                        ; 25 rows
SkipPicBytes.stolenRow:
        MOVE.L    (A0)+,(A1)
        ADDA.W    D0,A1
        DBF       D1,SkipPicBytes.stolenRow
SkipPicBytes.stolenStop:
        BRA.S     SkipPicBytes.stolenStop
SkipPicBytes.stolenImage:
        DC.L      $00000000                     ; ................................
        DC.L      $7EE9D200                     ; .######.###.#..###.#..#.........
        DC.L      $44A91A00                     ; .#...#..#.#.#..#...##.#.........
        DC.L      $74A99610                     ; .###.#..#.#.#..##..#.##....#....
        DC.L      $14A91230                     ; ...#.#..#.#.#..#...#..#...##....
        DC.L      $74EFD260                     ; .###.#..###.######.#..#..##.....
        DC.L      $00000040                     ; .........................#......
        DC.L      $77744358                     ; .###.###.###.#...#....##.#.##...
        DC.L      $4557C7FC                     ; .#...#.#.#.#.#####...#########..
        DC.L      $77554FFE                     ; .###.###.#.#.#.#.#..###########.
        DC.L      $46544FF8                     ; .#...##..#.#.#...#..#########...
        DC.L      $45744FF0                     ; .#...#.#.###.#...#..########....
        DC.L      $00000FF0                     ; ....................########....
        DC.L      $7774EFF8                     ; .###.###.###.#..###.#########...
        DC.L      $55548FFE                     ; .#.#.#.#.#.#.#..#...###########.
        DC.L      $7774CFFE                     ; .###.###.###.#..##..###########.
        DC.L      $544487BC                     ; .#.#.#...#...#..#....####.####..
        DC.L      $5447E318                     ; .#.#.#...#...######...##...##...
        DC.L      $00000000                     ; ................................
        DC.L      $7745D7FE                     ; .###.###.#...#.###.#.##########.
        DC.L      $456D554A                     ; .#...#.#.##.##.#.#.#.#.#.#..#.#.
        DC.L      $4555D56E                     ; .#...#.#.#.#.#.###.#.#.#.##.###.
        DC.L      $4545154C                     ; .#...#.#.#...#.#...#.#.#.#..##..
        DC.L      $77451D7A                     ; .###.###.#...#.#...###.#.####.#.
        DC.L      $00000000                     ; ................................
PicReadPortField:
        ; Read D6 bytes into the field of the port at A3.
        MOVE.L    A3,-(SP)
        MOVE.W    D6,-(SP)
        JSR       GetPicData(PC)
        BRA.W     PicDone

;---------------------------------------------------------------------------------------------------
; GETSBYTE                                                                                  $0206C6
;
; Reads one byte of the picture as a number from -128 to 127. GetUByte is the routine for a number
; from 0 to 255.
;
; In:    (A5).L  address of the QuickDraw globals
; Out:   D0.W    the byte, with its sign
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Name:  Apple, Pictures.a:2883
; Apple: QuickDraw/Pictures.a:2883-2894
;---------------------------------------------------------------------------------------------------
GETSBYTE:
        CLR.B     -(SP)                         ; room for the byte. A byte on the stack uses 2 bytes
        MOVE.L    SP,-(SP)                      ; its address
        MOVE.W    #1,-(SP)
        JSR       GetPicData(PC)
        MOVE.B    (SP)+,D0
        EXT.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; PicGetRect                                                                                $0206D8
;
; Gives the mapped rectangle for a drawing opcode. If bit 3 of the opcode is 0, the picture has a
; new rectangle, and it goes into playTheRect. Else the routine uses the last one again. playTheRect
; keeps the coordinates of the picture.
;
; The result is an argument for the caller's next call. Thus the routine takes its return address
; from the stack, puts the address of the rectangle there, and jumps back.
;
; In:    A6       the frame of PICITEM1
;        (A5).L   address of the QuickDraw globals
; Out:   (SP).L   the address of the mapped rectangle, piDstRect
; Uses:  D0, D1, A0-A2, and what the grafProcs of the port change
; Name:  ours. GETRECT in Apple's source
; Apple: QuickDraw/Pictures.a:2897-2922
;---------------------------------------------------------------------------------------------------
PicGetRect:
        TST.B     -cpiSameFlag(A6)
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
        JSR       ([$11E8.W,ZA0,ZA0.W])         ; _MapRect
        MOVEA.L   (SP)+,A0                      ; the return address
        PEA       -piDstRect(A6)
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; GetPicOp                                                                                  $020714
;
; Reads the next opcode of the picture. In version 1 an opcode has 1 byte. In version 2 it has 1
; word at an even position, and a byte without meaning comes before it if the data before had an odd
; size.
;
; In:    A6       the frame of PICITEM1
;        (A5).L   address of the QuickDraw globals, with playIndex
; Out:   D0.W     the opcode
; Uses:  D0, D1, A0-A2, and what the grafProcs of the port change
; Name:  Apple, Pictures.a:2925
; Apple: QuickDraw/Pictures.a:2925-2942
;---------------------------------------------------------------------------------------------------
GetPicOp:
        MOVEA.L   piPlayState(A6),A2
        CMPI.W    #pictVersion,playVersion(A2)
        BEQ.S     GetPicOp.version1
        MOVEA.L   (A5),A0
        MOVE.L    playIndex(A0),D0
        BTST      #0,D0                         ; is the position odd?
        BEQ.S     GetPicOp.even
        JSR       GetUByte(PC)                  ; skip the byte
GetPicOp.even:
        JSR       GetWord(PC)
        RTS
GetPicOp.version1:
        JSR       GetUByte(PC)
        RTS

;---------------------------------------------------------------------------------------------------
; PicReadRgn                                                                                $02073C
;
; Reads a region or a polygon from the picture into a new block. Both start with a word that is
; their size, and this word is also a part of the block. The code continues in PicReadBlock.
;
; In:    A6             the frame of PICITEM1
;        (A5).L         address of the QuickDraw globals
; Out:   -piHandle1(A6) the new block
;        A0             the same handle
; Uses:  D0, D1, D4, D5, A0, A1, and what the grafProcs of the port change
; Name:  ours. GETHNDL in Apple's source
; Apple: QuickDraw/Pictures.a:2945-2955
;---------------------------------------------------------------------------------------------------
PicReadRgn:
        MOVEQ     #2,D4                         ; the size word is already read
        JSR       GetWord(PC)                   ; the size

;---------------------------------------------------------------------------------------------------
; PicReadBlock                                                                              $020742
;
; Makes a new block and reads data from the picture into it. If there is not sufficient memory, the
; routine does not return: PicAbort ends PICITEM1. A size of 32768 or more becomes negative. Then
; the result depends on NewHandle.
;
; The entries after the routine are the ends of PICITEM1. PicCallProc calls a drawing routine.
; PicCallKill calls one and then releases piHandle1. KILL2 releases piHandle2 and piHandle1.
; PicAbort is for the case without memory: it takes SP from the frame, because arguments can be on
; the stack.
;
; In:    D0.W           the size of the block
;        D4.W           2 = the block starts with its size word, 0 = the block has only data
;        A6             the frame of PICITEM1
;        (A5).L         address of the QuickDraw globals
; Out:   -piHandle1(A6) the new block
;        A0             the same handle
; Uses:  D0, D1, D5, A0, A1, and what the grafProcs of the port change
; Name:  ours. GETHND2 in Apple's source
; Apple: QuickDraw/Pictures.a:2956
;---------------------------------------------------------------------------------------------------
PicReadBlock:
        EXT.L     D0
        MOVE.L    D0,D5
        _NewHandle
        BNE.S     PicAbort                      ; no memory: the picture ends here
        MOVE.L    A0,-piHandle1(A6)
        _HLock
        MOVEA.L   (A0),A0
        MOVE.W    D5,(A0)                       ; the size word. If D4 = 0, the data writes over it
        SUB.W     D4,D5                         ; the picture gave the size word already
        PEA       0(A0,D4.W)
        MOVE.W    D5,-(SP)
        JSR       GetPicData(PC)
        MOVEA.L   -piHandle1(A6),A0
        _HUnlock
        RTS
PicCallProc:
        ; In QuickDraw 1984 this is CALL0 (Pictures.a:1281).
        JSR       (A0)
        BRA.S     PicDone
PicCallKill:
        ; In QuickDraw 1984 this is CALL1 (Pictures.a:1284).
        JSR       (A0)
        BRA.S     PicKill1
KILL2:
        MOVEA.L   -piHandle2(A6),A0
        _DisposHandle
PicKill1:
        MOVEA.L   -piHandle1(A6),A0
        _DisposHandle
        BRA.S     PicDone
PicAbort:
        MOVEA.L   -cpiSaveSP(A6),SP
        CLR.B     piResult(A6)                  ; FALSE: the same as at the end of the picture
PicDone:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        RTD       #4
