; PicItem.s
; Plays one opcode of a picture
; $025800-$02606C
;
; The start of GetUByte.s also tells about this file.
;
; FAULTS. PicItem and CTBitMap have faults.

;---------------------------------------------------------------------------------------------------
; PicItem                                                                                   $025800
;
; Plays one opcode of a picture. DrawPicture calls it until the result is FALSE. The opcodes from
; $00 to $1F set a value of the port or of the play state (PARMJMP). The opcodes from $20 to $FE
; draw: the high digit selects the kind of object (NOUNJMP). For a shape, the low 3 bits
; are the verb. For $30 to $6F, bit 3
; selects the last rectangle again. $FF is the end of the picture. All opcodes from $100 up go to
; STDOPCODEPROC, which skips their data.
;
; This ROM has no color, but it plays the pictures of version 2 of Color QuickDraw. RGB2OLD changes
; an RGB color to 1 of the 8 old colors. GETPICPIXPAT keeps only the 8 bytes
; of a color pattern. For the type ditherPat, it makes a gray pattern from the RGB color.
; MAPMODE changes the arithmetic modes to old ones. GETPM1DEEP makes a bitmap from a PixMap.
;
; There is a fault for the opcodes $D0 to $DF, which are not in use. The routine takes the size of
; their data as a word, but Inside Macintosh V gives them a long. The play of the picture then
; continues at an incorrect place.
;
; FUNCTION PicItem(VAR playState: PicPlayRec): BOOLEAN
;
; In:    4(SP).L  address of the play state
;        (A5).L   address of the QuickDraw globals
; Out:   8(SP).B  TRUE = there are more opcodes. FALSE = the end, or no memory
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Map:   PICITEM
; Apple: QuickDraw/Classic/Pictures.m.a:818-1972
;---------------------------------------------------------------------------------------------------
PicItem:
        LINK.W    A6,#-piSrcPix
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVE.L    SP,-piSaveSP(A6)              ; for ABORT
        MOVEA.L   (A5),A4                       ; A4 = the QuickDraw globals
        MOVEA.L   (A4),A3                       ; A3 = thePort
        CLR.B     piResult(A6)                  ; FALSE until now
        BSR.W     GetPicOp
        MOVE.W    D0,D7                         ; D7 = the opcode
        CMPI.W    #opEndPic,D7
        BEQ.W     DONE_PicItem
        BCS.S     PicItem.GoodOp                ; $00 to $FE
        ; An opcode from $100 up: skip its data.
        LEA       STDOPCODEPROC(PC),A0
        MOVEA.L   piPlayState(A6),A2
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        MOVE.W    D7,-(SP)
        MOVE.W    play2Version(A2),-(SP)
        JSR       (A0)
        MOVE.B    #1,piResult(A6)               ; TRUE
        BRA.W     DONE_PicItem
PicItem.GoodOp:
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
        MOVE.W    NOUNJMP(PC,D0.W),D0
PicDrawJump:
        JMP       NOUNJMP(PC,D0.W)
NOUNJMP:
        DC.W      DONE_PicItem-NOUNJMP          ; $0x: never here
        DC.W      DONE_PicItem-NOUNJMP          ; $1x: never here
        DC.W      TXLNOP-NOUNJMP                ; $2x: lines and text
        DC.W      RECTOP-NOUNJMP                ; $3x: rectangles
        DC.W      RRECTOP-NOUNJMP               ; $4x: round rectangles
        DC.W      OVALOP-NOUNJMP                ; $5x: ovals
        DC.W      ARCOP-NOUNJMP                 ; $6x: arcs
        DC.W      POLYOP-NOUNJMP                ; $7x: polygons
        DC.W      RGNOP_PicItem-NOUNJMP         ; $8x: regions
        DC.W      BITSOP-NOUNJMP                ; $9x: bits
        DC.W      COMMOP-NOUNJMP                ; $Ax: comments
        DC.W      DONE_PicItem-NOUNJMP          ; $Bx: not in use, no data
        DC.W      DONE_PicItem-NOUNJMP          ; $Cx: not in use, no data
        DC.W      IGNORESHORT-NOUNJMP           ; $Dx: not in use. A fault: the size is a long
        DC.W      IGNORELONG-NOUNJMP            ; $Ex: not in use, a long with the size and the data
        DC.W      IGNORELONG-NOUNJMP            ; $Fx: the same. $FF does not come here
PicItem.paramOp:
        ANDI.W    #$1F,D7
        ADD.W     D7,D7                         ; index in a table of words
        MOVE.W    PARMJMP(PC,D7.W),D0
        JMP       PARMJMP(PC,D0.W)
PARMJMP:
        DC.W      DONE_PicItem-PARMJMP          ; $00: no operation
        DC.W      XCLIP-PARMJMP                 ; $01: clip region
        DC.W      XBKPAT-PARMJMP                ; $02: background pattern
        DC.W      XTXFONT-PARMJMP               ; $03: font
        DC.W      XTXFACE-PARMJMP               ; $04: style of the text
        DC.W      XTXMODE-PARMJMP               ; $05: mode of the text
        DC.W      XSPXTRA-PARMJMP               ; $06: additional width of a space
        DC.W      XPNSIZE-PARMJMP               ; $07: pen size
        DC.W      XPNMODE-PARMJMP               ; $08: pen mode
        DC.W      XPNPAT-PARMJMP                ; $09: pen pattern
        DC.W      XFILLPAT-PARMJMP              ; $0A: fill pattern
        DC.W      XOVSIZE-PARMJMP               ; $0B: size of the round corners
        DC.W      XORIGIN-PARMJMP               ; $0C: change of the origin
        DC.W      XTXSIZE-PARMJMP               ; $0D: size of the text
        DC.W      XFGCOL-PARMJMP                ; $0E: foreground color
        DC.W      XBKCOL-PARMJMP                ; $0F: background color
        DC.W      TXRATIO-PARMJMP               ; $10: scale of the text
        DC.W      VERSION_PicItem-PARMJMP       ; $11: version of the picture
        DC.W      XBkPixPat-PARMJMP             ; $12: color background pattern
        DC.W      XPnPixPat-PARMJMP             ; $13: color pen pattern
        DC.W      XFillPixPat-PARMJMP           ; $14: color fill pattern
        DC.W      XPnLocHFrac-PARMJMP           ; $15: fraction of the pen location
        DC.W      XCHEXTRA-PARMJMP              ; $16: additional width of a character
        DC.W      DONE_PicItem-PARMJMP          ; $17: not in use
        DC.W      DONE_PicItem-PARMJMP          ; $18: not in use
        DC.W      DONE_PicItem-PARMJMP          ; $19: not in use
        DC.W      XRGBFGCOL-PARMJMP             ; $1A: RGB foreground color
        DC.W      XRGBBKCOL-PARMJMP             ; $1B: RGB background color
        DC.W      XHiliteMode-PARMJMP           ; $1C: highlight mode
        DC.W      XHiliteColor-PARMJMP          ; $1D: highlight color
        DC.W      XDefHilite-PARMJMP            ; $1E: usual highlight color
        DC.W      XOpColor-PARMJMP              ; $1F: color for the arithmetic modes
XCLIP:
        ; Opcode $01, clip region. playTheClip keeps it in the coordinates of the picture, because a
        ; change of the origin must map it again.
        BSR.W     GETHNDL                       ; a region into piHandle1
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
        BRA.W     KILL1
        ; Read 8, 4 or 2 bytes into the field of the port at A3.
PicItem.get8:
        MOVEQ     #8,D6
        BRA.W     GETDONE_PicItem
PicItem.get4:
        MOVEQ     #4,D6
        BRA.W     GETDONE_PicItem
PicItem.get2:
        MOVEQ     #2,D6
        BRA.W     GETDONE_PicItem
PicItem.getMode:
        JSR       GetWord(PC)                   ; a transfer mode
        JSR       MAPMODE(PC)                   ; an arithmetic mode becomes an old one
        MOVE.W    D0,(A3)
        BRA.W     DONE_PicItem
XFGCOL:
        ; The opcodes that only change one field of the port. A3 becomes the address of the field.
        LEA       fgColor(A3),A3
        BRA.S     PicItem.get4
XBKCOL:
        LEA       bkColor(A3),A3
        BRA.S     PicItem.get4
XBKPAT:
        LEA       bkPat(A3),A3
        BRA.S     PicItem.get8
XTXFONT:
        LEA       txFont(A3),A3
        BRA.S     PicItem.get2
XTXFACE:
        LEA       txFace(A3),A3
        MOVEQ     #1,D6                         ; one byte
        BRA.W     GETDONE_PicItem
XTXMODE:
        LEA       txMode(A3),A3
        BRA.S     PicItem.getMode
XTXSIZE:
        LEA       txSize(A3),A3                 ; the size is not scaled here: StdText gets the scale
        BRA.S     PicItem.get2
XSPXTRA:
        LEA       spExtra(A3),A3
        BRA.S     PicItem.get4
XPNSIZE:
        ; Opcode $07, pen size: scaled. A size of more than 0 stays at least 1.
        JSR       GetLong(PC)
        MOVE.L    D0,pnSize(A3)
        PEA       pnSize(A3)
        MOVEA.L   piPlayState(A6),A2
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        _ScalePt
        BRA.W     DONE_PicItem
TXRATIO:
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
        _ScalePt
        BRA.W     DONE_PicItem
VERSION_PicItem: JSR       GetUByte(PC)         ; opcode $11: the version
        MOVEA.L   piPlayState(A6),A3
        MOVE.W    D0,play2Version(A3)           ; if this is not 1, GetPicOp now reads words
        BRA.W     DONE_PicItem
XPNMODE:
        LEA       pnMode(A3),A3
        BRA.W     PicItem.getMode
XPNPAT:
        LEA       pnPat(A3),A3
        BRA.W     PicItem.get8
XFILLPAT:
        LEA       fillPat(A3),A3
        BRA.W     PicItem.get8
XOVSIZE:
        ; Opcode $0B, size of the round corners: scaled, for the subsequent round rectangles.
        JSR       GetLong(PC)
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    D0,playOvalSize(A2)
        PEA       playOvalSize(A2)
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        _ScalePt
        BRA.W     DONE_PicItem
XORIGIN:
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
        _NewRgn
        MOVE.L    (SP),-piHandle1(A6)
        BRA.W     PicItem.XCLIP2
        ; Opcodes $1A and $1B, an RGB color: the nearest of the 8 old colors.
XRGBFGCOL: LEA       fgColor(A3),A3
        BRA.S     PicItem.XRGBCOMMON
XRGBBKCOL: LEA       bkColor(A3),A3
PicItem.XRGBCOMMON:
        JSR       GetLong(PC)
        MOVE.L    D0,D6                         ; D6 = red and green
        JSR       GetWord(PC)
        MOVE.W    D0,-(SP)                      ; blue. The stack now has the RGB color
        MOVE.L    D6,-(SP)
        MOVEA.L   SP,A1
        BSR.W     RGB2OLD                       ; D0 = the old color
        MOVE.L    D0,(A3)
        ADDQ.W    #6,SP
        BRA.W     DONE_PicItem
        ; Opcodes $12 to $14, a color pattern: only its 8 bytes for black and white. For the
        ; type ditherPat, a gray pattern.
XBkPixPat: PEA       bkPat(A3)
        BRA.S     PicItem.XPixPat
XPnPixPat: PEA       pnPat(A3)
        BRA.S     PicItem.XPixPat
XFillPixPat: PEA       fillPat(A3)
PicItem.XPixPat:
        JSR       GETPICPIXPAT(PC)
        BRA.W     DONE_PicItem
        ; The next opcodes have no function without color. The routine reads their data and ignores
        ; it.
XPnLocHFrac: JSR       GetWord(PC)              ; $15: the fraction of the pen location
        BRA.W     DONE_PicItem
        ; $16: the additional width of each character.
XCHEXTRA: JSR       GetWord(PC)
        BRA.W     DONE_PicItem
XHiliteMode: BRA.W     DONE_PicItem             ; $1C: no data
XHiliteColor: JSR       GetLong(PC)             ; $1D: an RGB color
        MOVE.L    D0,D6
        JSR       GetWord(PC)
        BRA.W     DONE_PicItem
XDefHilite: BRA.W     DONE_PicItem              ; $1E: no data
XOpColor: JSR       GetLong(PC)                 ; $1F: an RGB color
        MOVE.L    D0,D6
        JSR       GetWord(PC)
        BRA.W     DONE_PicItem
CHKSAME:
        ; An opcode with a verb that has no function. D0 = the size of its data, D1 = the size if
        ; bit 3 of the opcode is set.
        TST.B     -piSameFlag(A6)
        BEQ.S     PicItem.IGCOUNT
        MOVE.L    D1,D0
        BRA.S     PicItem.IGCOUNT
IGNORELONG:
        JSR       GetLong(PC)                   ; the size is a long
        BRA.S     PicItem.IGCOUNT
IGNORESHORT:
        ; The size is a word. The SWAP pair makes a long from it.
        JSR       GetWord(PC)
        SWAP      D0                            ; the size is now in the high word
        CLR.W     D0
        SWAP      D0
PicItem.IGCOUNT:
        JSR       SKIPPICDATA(PC)
        BRA.W     DONE_PicItem
TXLNOP: CMPI.W    #3,D7
        BGT.S     IGNORESHORT                   ; $24 to $27 and $2C to $2F have no function
        TST.B     -piSameFlag(A6)
        BNE.S     PicItem.TEXTOP                ; bit 3 of the opcode: text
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
        BRA.W     CALL0
        ; Text. $28: a full location. $29: a horizontal change. $2A: a vertical change. $2B: the two
        ; changes. A change is 1 byte without a sign.
PicItem.TEXTOP:
        ANDI.W    #3,D7
        BEQ.S     PicItem.LONGTXT
        ROR.W     #1,D7                         ; bit 0: horizontal
        BCC.S     PicItem.DHOK
        BSR.W     GetUByte
        MOVEA.L   piPlayState(A6),A2
        ADD.W     D0,playTextLoc+h(A2)
PicItem.DHOK:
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
        JSR       GETPICDATA(PC)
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
        BRA.W     CALL0
RECTOP:
        ; Rectangles, $30 to $34. $38 to $3C use the last rectangle again, and have no data.
        CMPI.W    #4,D7
        BLE.S     ROK
        MOVEQ     #8,D0                         ; verbs 5 to 7 have no function: 8 bytes
        MOVEQ     #0,D1                         ; or no data
        BRA.W     CHKSAME
ROK:
        ; Opcodes $30 to $34 and $38 to $3C, rectangle.
        MOVE.B    D7,-(SP)                      ; the verb
        BSR.W     GETRECT_PicItem               ; it pushes the address of the mapped rectangle
        MOVEA.L   JStdRect,A0
        MOVE.L    grafProcs(A3),D0
        BEQ.S     PicItem.callRect
        MOVEA.L   D0,A0
        MOVEA.L   rectProc(A0),A0
PicItem.callRect:
        BRA.W     CALL0
RRECTOP:
        ; Round rectangles, $40 to $4C. The size of the corners comes from opcode $0B.
        CMPI.W    #4,D7
        BLE.S     RROK
        MOVEQ     #8,D0
        MOVEQ     #0,D1
        BRA.W     CHKSAME
RROK:
        ; Opcodes $40 to $44 and $48 to $4C, round rectangle.
        MOVE.B    D7,-(SP)                      ; the verb
        BSR.W     GETRECT_PicItem
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    playOvalSize(A2),-(SP)
        MOVEA.L   JStdRRect,A0
        MOVE.L    grafProcs(A3),D0
        BEQ.S     PicItem.callRRect
        MOVEA.L   D0,A0
        MOVEA.L   rRectProc(A0),A0
PicItem.callRRect:
        BRA.W     CALL0
OVALOP:
        ; Ovals, $50 to $5C.
        CMPI.W    #4,D7
        BLE.S     OVOK
        MOVEQ     #8,D0
        MOVEQ     #0,D1
        BRA.W     CHKSAME
OVOK:
        ; Opcodes $50 to $54 and $58 to $5C, oval.
        MOVE.B    D7,-(SP)                      ; the verb
        BSR.W     GETRECT_PicItem
        MOVEA.L   JStdOval,A0
        MOVE.L    grafProcs(A3),D0
        BEQ.S     PicItem.callOval
        MOVEA.L   D0,A0
        MOVEA.L   ovalProc(A0),A0
PicItem.callOval:
        BRA.W     CALL0
ARCOP:
        ; Arcs, $60 to $6C. The rectangle can be the last one, but the 2 angles are always there.
        CMPI.W    #4,D7
        BLE.S     ARCOK
        MOVEQ     #$C,D0                        ; not used: a rectangle and 2 angles
        MOVEQ     #4,D1                         ; or 2 angles
        BRA.W     CHKSAME
ARCOK:
        ; Opcodes $60 to $64 and $68 to $6C, arc.
        MOVE.B    D7,-(SP)                      ; the verb
        BSR.W     GETRECT_PicItem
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
        BRA.W     CALL0
POLYOP: CMPI.W    #4,D7                         ; verbs 5 to 7 have no function
        BLE.S     POLYOK
        TST.B     -piSameFlag(A6)
        BNE.S     PicItem.polyDone              ; bit 3: no data
        BSR.W     GETHNDL                       ; read the polygon. No code disposes of this block
PicItem.polyDone:
        BRA.W     DONE_PicItem
POLYOK:
        ; Opcodes $70 to $74, polygon. Bit 3 (the same polygon) has no effect here: the routine
        ; always reads a polygon.
        BSR.W     GETHNDL
        MOVE.L    -piHandle1(A6),-(SP)
        MOVEA.L   piPlayState(A6),A2
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        _MapPoly
        MOVE.B    D7,-(SP)                      ; the verb
        MOVE.L    -piHandle1(A6),-(SP)
        MOVEA.L   JStdPoly,A0
        MOVE.L    grafProcs(A3),D0
        BEQ.S     PicItem.callPoly
        MOVEA.L   D0,A0
        MOVEA.L   polyProc(A0),A0
PicItem.callPoly:
        BRA.W     CALL1
RGNOP_PicItem: CMPI.W    #4,D7                  ; verbs 5 to 7 have no function
        BLE.S     RGNOK
        TST.B     -piSameFlag(A6)
        BNE.S     PicItem.rgnDone               ; bit 3: no data
        BSR.W     GETHNDL                       ; read the region. No code disposes of this block
PicItem.rgnDone:
        BRA.W     DONE_PicItem
RGNOK:
        ; Opcodes $80 to $84 and $88 to $8C, region.
        BSR.W     GETHNDL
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
        BRA.W     CALL1
        ; Bits. $90 and $98: with 2 rectangles. $91 and $99: also with a mask region. The data is a
        ; BitMap, or a PixMap with its color table if bit 15 of rowBytes is set. The code does not
        ; look at bit 3 of the opcode: the size of a row tells if the rows are packed.
BITSOP: CMPI.W    #1,D7
        BGT.W     IGNORESHORT                   ; $92 to $97 and $9A to $9F: not in use
        JSR       GetWord(PC)
        MOVE.W    D0,rowBytes-piSrcPix(A6)
        MOVEQ     #8,D1                         ; the bytes of a BitMap after rowBytes: bounds
        MOVE.W    D0,D6                         ; D6 is negative for a PixMap
        BPL.S     PicItem.BITSOP1
        MOVEQ     #pmRec-bounds,D1              ; the bytes of a PixMap after rowBytes
PicItem.BITSOP1:
        PEA       bounds-piSrcPix(A6)           ; D1 = the bytes after rowBytes
        MOVE.W    D1,-(SP)
        JSR       GETPICDATA(PC)
        TST.W     D6
        BPL.S     PicItem.BITSOP2               ; a BitMap
        ; This is a PixMap. Read its color table. CTBitMap makes a table that gives 0 or 1 for each
        ; pixel value.
        MOVEQ     #ctRec,D0
        _NewHandle
        BNE.W     ABORT
        MOVE.L    A0,pmTable-piSrcPix(A6)
        MOVE.L    A0,-(SP)                      ; for CTBitMap
        MOVE.L    A0,-(SP)                      ; for GETPICTABLE
        JSR       GETPICTABLE(PC)
        MOVE.W    pixelSize-piSrcPix(A6),-(SP)
        JSR       CTBitMap(PC)
PicItem.BITSOP2:
        PEA       -piSrcRect(A6)                ; the source rectangle, and after it the destination
        MOVE.W    #$10,-(SP)
        JSR       GETPICDATA(PC)
        ; Put the arguments for StdBits on the stack: bitmap, 2 rectangles, mode, region.
        MOVEA.L   piPlayState(A6),A2
        PEA       -piDstRect(A6)
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        _MapRect
        PEA       -piSrcPix(A6)
        PEA       -piSrcRect(A6)
        PEA       -piDstRect(A6)
        JSR       GetWord(PC)
        JSR       MAPMODE(PC)                   ; an arithmetic mode becomes an old one
        MOVE.W    D0,-(SP)
        CLR.L     -(SP)                         ; no region
        TST.W     D7
        BEQ.S     PicItem.NOTRGN                ; $90 and $98
        ; The mask region: read it, and map it to the destination.
        BSR.W     GETHNDL
        MOVE.L    -piHandle1(A6),-(SP)
        MOVEA.L   piPlayState(A6),A2
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        _MapRgn
        MOVE.L    -piHandle1(A6),(SP)
        MOVE.L    -piHandle1(A6),-piHandle2(A6) ; piHandle1 becomes the bits
        ; Calculate the size of the bitmap with 1 bit for each pixel, and make a block for it.
PicItem.NOTRGN:
        MOVE.W    bounds+bottom-piSrcPix(A6),D6
        SUB.W     bounds-piSrcPix(A6),D6
        MOVE.W    D6,D5                         ; D5 = number of rows
        MOVEQ     #0,D0
        MOVE.W    rowBytes-piSrcPix(A6),D0
        BPL.S     PicItem.NOTPIX                ; a BitMap: the same rowBytes
        ANDI.W    #rbMask,D0                    ; without the 3 flags
        MOVE.W    pixelSize-piSrcPix(A6),D1
        ADD.W     D1,D0
        SUBQ.W    #1,D0
        DIVU.W    D1,D0                         ; bytes for 1 bit for each pixel, rounded up
        ADDQ.W    #1,D0                         ; and up to an even number
        BCLR      #0,D0
PicItem.NOTPIX:
        MOVE.W    D0,rowBytes-piSrcBits(A6)     ; the bytes of a row
        MULU.W    D0,D5
        MOVE.L    D5,D0
        _NewHandle
        BEQ.S     PicItem.MEMOK
        MOVEA.L   (SP)+,A0                      ; no memory: release the mask region, or nil
        _DisposHandle
        TST.W     rowBytes-piSrcPix(A6)
        BPL.S     PicItem.NOTPIX2               ; a BitMap has no color table
        MOVEA.L   pmTable-piSrcPix(A6),A0
        _DisposHandle
PicItem.NOTPIX2:
        BRA.W     ABORT
PicItem.MEMOK:
        _HLock
        MOVE.L    A0,-piHandle1(A6)
        PEA       -piSrcPix(A6)
        PEA       -piTxData(A6)                 ; the table of CTBitMap
        MOVE.L    A0,-(SP)
        MOVE.W    -piSrcBits+rowBytes(A6),-(SP)
        JSR       GETPM1DEEP(PC)                ; reads the rows and makes 1 bit from each pixel
        MOVEA.L   -piHandle1(A6),A0
        MOVE.L    (A0),-piSrcPix(A6)
        MOVE.W    rowBytes-piSrcPix(A6),D0
        BPL.S     PicItem.REALDO                ; a BitMap: the record is ready
        ; This is a PixMap. Make a BitMap record, and put its address in place of the PixMap in the
        ; arguments.
        LEA       -piSrcBits(A6),A1
        MOVE.L    A1,4+2+4+4(SP)
        MOVE.L    (A0),(A1)+                    ; baseAddr
        ADDQ.W    #2,A1                         ; rowBytes is there already
        LEA       bounds-piSrcPix(A6),A0
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0),(A1)
PicItem.REALDO:
        MOVEA.L   JStdBits,A0                   ; the bits are ready
        MOVE.L    grafProcs(A3),D0
        BEQ.S     PicItem.BITSOK
        MOVEA.L   D0,A0
        MOVEA.L   bitsProc(A0),A0
PicItem.BITSOK:
        JSR       (A0)
        MOVEA.L   -piHandle1(A6),A0
        _HUnlock
        TST.W     rowBytes-piSrcPix(A6)
        BPL.S     PicItem.DOKILL
        MOVEA.L   pmTable-piSrcPix(A6),A0
        _DisposHandle
PicItem.DOKILL:
        TST.W     D7                            ; was there a mask region?
        BEQ.W     KILL1
        BRA.W     KILL2

;---------------------------------------------------------------------------------------------------
; CTBitMap                                                                                  $025E62
;
; Makes a table for the pixel values of a PixMap: 1 = black, 0 = white, 1 byte for each value. The
; color table gives the color of a value, and RGB2PIXEL makes black or white from it. A color table
; does not always have all values. Of the values that are not there, the first half becomes white
; and the other half black.
;
; There is a fault if the color table has more entries than there are pixel values, for example 256
; entries for 4 bits. The number of values that are not there is then negative. The loops go on
; after the table and change bytes of the stack.
;
; PROCEDURE CTBitMap(table: CTabHandle; pixSize: INTEGER)
;
; The code after the end of this routine is a part of PicItem. It has the comments, and the read of
; a field of the port.
;
; In:    6(SP).L  the color table
;        4(SP).W  bits for each pixel
;        A6       the frame of PicItem
; Out:   piTxData  the table
; Uses:  D0-D2, D4, A0, A1
; Name:  Apple, Pictures.m.a:1704
; Apple: QuickDraw/Classic/Pictures.m.a:1704-1781
;---------------------------------------------------------------------------------------------------
CTBitMap:
        MOVEA.L   6(SP),A0
        MOVEA.L   (A0),A0
        ADDQ.W    #ctSize,A0
        MOVE.W    (A0)+,D4                      ; D4 = number of entries - 1. A0 = the first entry
        LEA       -piTxData(A6),A1
        MOVE.W    #$FF,D0
        MOVE.B    #$80,D2                       ; $80 marks a value that is not in the color table
CTBitMap.CLRLOOP:
        MOVE.B    D2,(A1)+
        DBF       D0,CTBitMap.CLRLOOP
        LEA       -piTxData(A6),A1
CTBitMap.CTLOOP:
        MOVE.W    (A0)+,D2                      ; the pixel value
        BSR.W     RGB2PIXEL
        MOVE.B    D0,0(A1,D2.W)                 ; 1 = black
        DBF       D4,CTBitMap.CTLOOP
        ; D4 = number of values that become 0, D1 = number of values that become 1.
        MOVE.W    4(SP),D0
        MOVEQ     #1,D1
        ASL.W     D0,D1                         ; D1 = number of pixel values
        MOVEA.L   6(SP),A0
        MOVEA.L   (A0),A0
        ADDQ.W    #ctSize,A0
        MOVE.W    (A0),D4
        SUB.W     D4,D1
        SUBQ.W    #1,D1                         ; without the values of the color table
        MOVE.W    D1,D4
        ASR.W     #1,D4                         ; half of them
        SUB.W     D4,D1
CTBitMap.ZeroLoop:
        TST.W     D4
        BEQ.S     CTBitMap.OneLoop
CTBitMap.ZeroLoop2:
        TST.B     (A1)+
        BPL.S     CTBitMap.ZeroLoop2            ; it has a color
        CLR.B     -1(A1)                        ; white
        SUBQ.W    #1,D4
        BRA.S     CTBitMap.ZeroLoop
CTBitMap.OneLoop:
        MOVEQ     #1,D0
CTBitMap.OneLoop1:
        TST.W     D1
        BEQ.S     CTBitMap.UndefDone
CTBitMap.OneLoop2:
        TST.B     (A1)+
        BPL.S     CTBitMap.OneLoop2
        MOVE.B    D0,-1(A1)                     ; black
        SUBQ.W    #1,D1
        BRA.S     CTBitMap.OneLoop1
CTBitMap.UndefDone:
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP                         ; remove the arguments
        JMP       (A0)
COMMOP:
        ; Comments. $A0: only a kind. $A1: a kind, a size and the data.
        TST.B     -piSameFlag(A6)
        BNE.W     IGNORESHORT                   ; $A8 to $AF: not used
        CMPI.W    #1,D7
        BGT.W     IGNORESHORT                   ; $A2 to $A7: not used
        JSR       GetWord(PC)                   ; the type of the comment
        MOVE.W    D0,-(SP)                      ; the kind
        TST.B     D7
        BNE.S     CTBitMap.LONGCOM
        CLR.W     -(SP)                         ; no data: size 0
        CLR.L     -(SP)                         ; and a nil handle
        MOVEA.L   JStdComment,A0
        MOVE.L    grafProcs(A3),D0
        BEQ.S     CTBitMap.callShort
        MOVEA.L   D0,A0
        MOVEA.L   commentProc(A0),A0
CTBitMap.callShort:
        BRA.W     CALL0
CTBitMap.LONGCOM:
        BSR.W     GetWord
        MOVE.W    D0,-(SP)                      ; the size
        CLR.W     D4                            ; the size word is not a part of the data
        BSR.W     GETHND2
        MOVE.L    -piHandle1(A6),-(SP)
        MOVEA.L   JStdComment,A0
        MOVE.L    grafProcs(A3),D0
        BEQ.S     CTBitMap.callLong
        MOVEA.L   D0,A0
        MOVEA.L   commentProc(A0),A0
CTBitMap.callLong:
        BRA.W     CALL1
        ; Hidden code, as evidence against a company that copies the ROM. A person starts it from a
        ; debugger with G and the address of this line ($925F2A when the Portable runs). No branch,
        ; call or address of the ROM goes to this line. A jump to a calculated address is possible.
        ; The code copies an image of 32 by 25 points to the top left corner of the screen, and then
        ; loops. The image has the text STOLEN FROM APPLE COMPUTER and an Apple logo.
        ; Andy Hertzfeld tells why Apple put such a picture into the ROM of the first Macintosh:
        ; Steve Jobs wanted to show it in court on the copied machine. See "Stolen From Apple",
        ; August 1983, https://folklore.org/Stolen_From_Apple.html. The same code and image are in
        ; QuickDraw 1984, Pictures.a:1121-1160.
        MOVEA.L   (A5),A0                       ; the QuickDraw globals
        MOVEA.L   screenBits(A0),A1             ; baseAddr: the address of the screen
        MOVE.W    screenBits+rowBytes(A0),D0
        LEA       CTBitMap.stolenImage(PC),A0
        MOVEQ     #24,D1                        ; 25 rows
CTBitMap.LOOP1:
        MOVE.L    (A0)+,(A1)
        ADDA.W    D0,A1
        DBF       D1,CTBitMap.LOOP1
CTBitMap.LOOP2:
        BRA.S     CTBitMap.LOOP2
CTBitMap.stolenImage:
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
GETDONE_PicItem:
        ; Read D6 bytes into the field of the port at A3.
        MOVE.L    A3,-(SP)
        MOVE.W    D6,-(SP)
        JSR       GETPICDATA(PC)
        BRA.W     DONE_PicItem

;---------------------------------------------------------------------------------------------------
; GETRECT_PicItem                                                                           $025FB4
;
; Gets the rectangle of an opcode and maps it to the destination. If bit 3 of the opcode is set, the
; picture has no rectangle here, and the routine uses the last one again. The result comes back on
; the stack, as an argument for the drawing routine.
;
; Name:  Apple, Pictures.a:1229 of 1984 (GETRECT)
; In:    A6      PicItem's frame, with piSameFlag and piPlayState
;        (A5).L  address of the QuickDraw globals
; Out:   (SP).L  address of the mapped rectangle, in place of the return address
; Uses:  D0, D1, A0-A2, and what the grafProcs of the port change
; Apple: QuickDraw 1984, Pictures.a:1229-1246
;---------------------------------------------------------------------------------------------------
GETRECT_PicItem:
        TST.B     -piSameFlag(A6)
        BNE.S     GETRECT_PicItem.SAME1         ; use the last rectangle again
        MOVEA.L   piPlayState(A6),A2
        PEA       (A2)                          ; playTheRect
        MOVE.W    #8,-(SP)
        JSR       GETPICDATA(PC)
GETRECT_PicItem.SAME1:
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
; GetPicOp                                                                                  $025FEE
;
; Reads the next opcode of the picture. In version 1 an opcode is 1 byte. In each other version it
; is a word at an even position. If the position is odd, the routine ignores 1 byte first.
;
; In:    A6      PicItem's frame, with piPlayState
;        (A5).L  address of the QuickDraw globals
; Out:   D0.W    the opcode
; Uses:  D0, D1, A0-A2, and what the grafProcs of the port change
; Name:  Apple, Pictures.m.a:1899
; Apple: QuickDraw/Classic/Pictures.m.a:1899-1916
;---------------------------------------------------------------------------------------------------
GetPicOp:
        MOVEA.L   piPlayState(A6),A2
        CMPI.W    #1,play2Version(A2)
        BEQ.S     GetPicOp.OLDPIC
        MOVEA.L   (A5),A0
        MOVE.L    playIndex(A0),D0
        BTST      #0,D0                         ; is the position odd?
        BEQ.S     GetPicOp.NOTODD
        JSR       GetUByte(PC)                  ; skip the byte
GetPicOp.NOTODD:
        JSR       GetWord(PC)                   ; the position is even
        RTS
GetPicOp.OLDPIC:
        JSR       GetUByte(PC)                  ; version 1: the opcode is a byte
        RTS

;---------------------------------------------------------------------------------------------------
; GETHNDL                                                                                   $026016
;
; Reads a region or a polygon from the picture into a new block. The two start with a word that
; gives their size. This entry reads the size and sets D4 to 2, because the size word is a part of
; the block. Then it continues in GETHND2.
;
; Name:  Apple, Pictures.a:1257 of 1984
; In:    A6             PicItem's frame
;        (A5).L         address of the QuickDraw globals
; Out:   -piHandle1(A6) the new block
;        A0             the same handle
; Uses:  D0, D1, D4, D5, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984, Pictures.a:1257-1258
;---------------------------------------------------------------------------------------------------
GETHNDL:
        MOVEQ     #2,D4                         ; the size word is in the block
        BSR.W     GetWord                       ; D0 = the size

;---------------------------------------------------------------------------------------------------
; GETHND2                                                                                   $02601C
;
; Makes a new block and reads data from the picture into it. If there is not sufficient memory, the
; routine does not return: ABORT ends PicItem. A size of 32768 or more becomes negative. Then the
; result depends on NewHandle.
;
; Name:  Apple, Pictures.a:1259 of 1984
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
GETHND2:
        EXT.L     D0
        MOVE.L    D0,D5
        _NewHandle
        BNE.W     ABORT                         ; no memory: the picture ends here
        MOVE.L    A0,-piHandle1(A6)
        _HLock
        MOVEA.L   (A0),A0
        MOVE.W    D5,(A0)                       ; the size word. If D4 = 0, the data writes over it
        SUB.W     D4,D5                         ; the picture gave the size word already
        PEA       0(A0,D4.W)
        MOVE.W    D5,-(SP)
        JSR       GETPICDATA(PC)
        MOVEA.L   -piHandle1(A6),A0
        _HUnlock
        RTS
CALL0:
        JSR       (A0)
        BRA.S     DONE_PicItem
CALL1:
        JSR       (A0)
        BRA.S     KILL1
KILL2:
        MOVEA.L   -piHandle2(A6),A0
        _DisposHandle
KILL1:
        MOVEA.L   -piHandle1(A6),A0
        _DisposHandle
        BRA.S     DONE_PicItem
ABORT:
        MOVEA.L   -piSaveSP(A6),SP
        CLR.B     piResult(A6)                  ; FALSE
DONE_PicItem:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS
