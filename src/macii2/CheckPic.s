; CheckPic.s
; The start of each standard drawing routine
; $020EF2-$02110C
;
; The start of StdComment.s also tells about this file.
;
; FAULTS. CheckPic has a fault.

;---------------------------------------------------------------------------------------------------
; CheckPic                                                                                  $020EF2
;
; The start of each standard drawing routine. It tells if the routine must record its operation in a
; picture. If yes, it first records the state of the port that changed after the last operation.
;
;          port    version 1 of the picture        version 2
;   all    all     origin, clip region             origin, clip region
;          old     fgColor and bkColor             fgColor and bkColor
;          color   RGB colors, changed to the      RGB colors, the color of the arithmetic modes,
;                  8 colors of old ports            the highlight color
;
; Version 2 also gets the opcode opHiliteMode for each operation while the highlight bit of
; HiliteMode is 0. There is no saved state for this bit.
;
; OpenPicture calls HidePen, thus pnVis is usually -1 during the record. If pnVis is less
; than -1, the operations do not go into the picture.
;
; In:    (A5).L  address of the QuickDraw globals
; Out:   flags   GT = record the operation, LE = do not record it
;        A4      address of the QuickDraw globals
;        A3      the current port
; Uses:  D0, D1, A0, A1, A3, A4, and what the grafProcs of the port change
; Map:   CHECKPIC
; Apple: QuickDraw/Pictures.a:4491-4748
;---------------------------------------------------------------------------------------------------
CheckPic:
        MOVEM.L   D6-D7,-(SP)
        MOVEA.L   (A5),A4                       ; A4 = the QuickDraw globals
        MOVEA.L   (A4),A3                       ; A3 = thePort
        TST.L     picSave(A3)
        BEQ.W     CheckPic.exit                 ; no open picture: EQ
        CMPI.W    #-1,pnVis(A3)
        BLT.W     CheckPic.exit                 ; less than -1: LT
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4                       ; A4 = the last state in the picture
        CMPI.W    #pictVersion,picVersion(A4)
        BEQ.W     CheckPic.fgColor              ; version 1 has none of the next 3 opcodes
        TST.W     portBits+rowBytes(A3)
        BPL.W     CheckPic.hiliteMode           ; an old port
        ; The color of the arithmetic modes, opcode $1F.
        MOVEA.L   grafVars(A3),A0
        MOVEA.L   (A0),A0
        MOVE.L    rgbOpColor(A0),D7             ; red and green
        MOVE.W    rgbOpColor+blue(A0),D6
        CMP.L     picRGBOpColor(A4),D7
        BNE.S     CheckPic.opColor
        CMP.W     picRGBOpColor+blue(A4),D6
        BEQ.S     CheckPic.hilite               ; no change
CheckPic.opColor:
        MOVEQ     #opOpColor,D0
        JSR       DPUTPICOP(PC)
        MOVE.L    D7,-(SP)
        JSR       PutPicLong(PC)
        MOVE.W    D6,-(SP)
        JSR       PutPicWord(PC)
        MOVEA.L   picSave(A3),A4                ; the calls can move the record
        MOVEA.L   (A4),A4
        MOVE.L    D7,picRGBOpColor(A4)
        MOVE.W    D6,picRGBOpColor+blue(A4)
        ; The highlight color. If the new color is that of the system, opcode $1E has no color with
        ; it. Then the picture gets the highlight color of the machine that plays it.
CheckPic.hilite:
        MOVEA.L   grafVars(A3),A0
        MOVEA.L   (A0),A0
        MOVE.L    rgbHiliteColor(A0),D7         ; red and green
        MOVE.W    rgbHiliteColor+blue(A0),D6
        CMP.L     picRGBHiColor(A4),D7
        BNE.S     CheckPic.hiliteChanged
        CMP.W     picRGBHiColor+blue(A4),D6
        BEQ.S     CheckPic.hiliteMode           ; no change
CheckPic.hiliteChanged:
        CMP.L     HiliteRGB,D7
        BNE.S     CheckPic.hiliteRGB            ; not the color of the system
        CMP.W     HiliteRGB+blue,D6
        BNE.S     CheckPic.hiliteRGB
        MOVEQ     #opDefHilite,D0
        JSR       DPUTPICOP(PC)
        BRA.S     CheckPic.hiliteSave
CheckPic.hiliteRGB:
        MOVEQ     #opHiliteColor,D0
        JSR       DPUTPICOP(PC)
        MOVE.L    D7,-(SP)
        JSR       PutPicLong(PC)
        MOVE.W    D6,-(SP)
        JSR       PutPicWord(PC)
CheckPic.hiliteSave:
        MOVEA.L   picSave(A3),A4                ; the calls can move the record
        MOVEA.L   (A4),A4
        MOVE.L    D7,picRGBHiColor(A4)
        MOVE.W    D6,picRGBHiColor+blue(A4)
        ; The highlight bit of HiliteMode, opcode $1C.
CheckPic.hiliteMode:
        BTST      #hiliteBit,HiliteMode
        BNE.S     CheckPic.fgColor              ; 1 = no highlight
        MOVEQ     #opHiliteMode,D0
        JSR       DPUTPICOP(PC)                   ; a fault: this can move the record, but A4 stays the same
        ; The foreground color, opcode $0E or $1A.
CheckPic.fgColor:
        MOVE.L    fgColor(A3),D7
        TST.W     portBits+rowBytes(A3)
        BPL.S     CheckPic.fgOld                ; an old port
        MOVE.L    rgbFgColor(A3),D7
        MOVE.W    rgbFgColor+blue(A3),D6
        CMPI.W    #pictVersion,picVersion(A4)
        BNE.S     CheckPic.fgRGB                ; version 2 has RGB colors
        MOVE.W    D6,-(SP)                      ; the RGB color on the stack
        MOVE.L    D7,-(SP)
        MOVEA.L   SP,A1
        JSR       RGB2OLD(PC)                   ; D0 = the color for an old port
        MOVE.L    D0,D7
        ADDQ.W    #6,SP                         ; remove the RGB color
CheckPic.fgOld:
        CMP.L     picFgColor(A4),D7
        BEQ.S     CheckPic.bkColor              ; no change
        MOVEQ     #opFgColor,D0
        JSR       DPUTPICOP(PC)
        MOVE.L    D7,-(SP)
        JSR       PutPicLong(PC)
        MOVEA.L   picSave(A3),A4                ; the calls can move the record
        MOVEA.L   (A4),A4
        MOVE.L    D7,picFgColor(A4)
        BRA.S     CheckPic.bkColor
CheckPic.fgRGB:
        CMP.L     picRGBFgCol(A4),D7
        BNE.S     CheckPic.fgRGBNew
        CMP.W     picRGBFgCol+blue(A4),D6
        BEQ.S     CheckPic.bkColor              ; no change
CheckPic.fgRGBNew:
        MOVEQ     #opRGBFgCol,D0
        JSR       DPUTPICOP(PC)
        MOVE.L    D7,-(SP)
        JSR       PutPicLong(PC)
        MOVE.W    D6,-(SP)
        JSR       PutPicWord(PC)
        MOVEA.L   picSave(A3),A4                ; the calls can move the record
        MOVEA.L   (A4),A4
        MOVE.L    D7,picRGBFgCol(A4)
        MOVE.W    D6,picRGBFgCol+blue(A4)
        ; The background color, opcode $0F or $1B.
CheckPic.bkColor:
        MOVE.L    bkColor(A3),D7
        TST.W     portBits+rowBytes(A3)
        BPL.S     CheckPic.bkOld                ; an old port
        MOVE.L    rgbBkColor(A3),D7
        MOVE.W    rgbBkColor+blue(A3),D6
        CMPI.W    #pictVersion,picVersion(A4)
        BNE.S     CheckPic.bkRGB                ; version 2 has RGB colors
        MOVE.W    D6,-(SP)                      ; the RGB color on the stack
        MOVE.L    D7,-(SP)
        MOVEA.L   SP,A1
        JSR       RGB2OLD(PC)                   ; D0 = the color for an old port
        MOVE.L    D0,D7
        ADDQ.W    #6,SP                         ; remove the RGB color
CheckPic.bkOld:
        CMP.L     picBkColor(A4),D7
        BEQ.S     CheckPic.origin               ; no change
        MOVEQ     #opBkColor,D0
        JSR       DPUTPICOP(PC)
        MOVE.L    D7,-(SP)
        JSR       PutPicLong(PC)
        MOVEA.L   picSave(A3),A4                ; the calls can move the record
        MOVEA.L   (A4),A4
        MOVE.L    D7,picBkColor(A4)
        BRA.S     CheckPic.origin
CheckPic.bkRGB:
        CMP.L     picRGBBkCol(A4),D7
        BNE.S     CheckPic.bkRGBNew
        CMP.W     picRGBBkCol+blue(A4),D6
        BEQ.S     CheckPic.origin               ; no change
CheckPic.bkRGBNew:
        MOVEQ     #opRGBBkCol,D0
        JSR       DPUTPICOP(PC)
        MOVE.L    D7,-(SP)
        JSR       PutPicLong(PC)
        MOVE.W    D6,-(SP)
        JSR       PutPicWord(PC)
        MOVEA.L   picSave(A3),A4                ; the calls can move the record
        MOVEA.L   (A4),A4
        MOVE.L    D7,picRGBBkCol(A4)
        MOVE.W    D6,picRGBBkCol+blue(A4)
        ; The origin, opcode $0C. The picture gets the change: horizontal in the high word, vertical
        ; in the low word.
CheckPic.origin:
        MOVE.L    portRect(A3),D0
        CMP.L     picOrigin(A4),D0
        BEQ.S     CheckPic.clip                 ; no change
        MOVE.W    portRect+left(A3),D7
        SUB.W     picOrigin+h(A4),D7
        ADD.W     D7,picOrigin+h(A4)            ; the horizontal change
        SWAP      D7
        MOVE.W    portRect(A3),D7
        SUB.W     picOrigin(A4),D7
        ADD.W     D7,picOrigin(A4)              ; the vertical change
        MOVEQ     #opOrigin,D0
        JSR       DPUTPICOP(PC)
        MOVE.L    D7,-(SP)
        JSR       PutPicLong(PC)
        MOVEA.L   picSave(A3),A4                ; the calls can move the record
        MOVEA.L   (A4),A4
        ; The clip region, opcode $01.
CheckPic.clip:
        CLR.B     -(SP)                         ; room for the result
        MOVE.L    clipRgn(A3),-(SP)
        MOVE.L    picClipRgn(A4),-(SP)
        JSR       ([$118C.W,ZA0,ZA0.W])         ; _EqualRgn
        TST.B     (SP)+
        BNE.S     CheckPic.record               ; no change
        ; The arguments of the CopyRgn at $0210FC. A4 is not correct after the calls.
        MOVE.L    clipRgn(A3),-(SP)
        MOVE.L    picClipRgn(A4),-(SP)
        MOVEQ     #opClip,D0
        JSR       DPUTPICOP(PC)
        MOVE.L    clipRgn(A3),-(SP)
        JSR       PutPicRgn(PC)
        JSR       ([$1170.W,ZA0,ZA0.W])         ; _CopyRgn
CheckPic.record:
        MOVEA.L   (A5),A4
        MOVEQ     #1,D0                         ; GT: record
CheckPic.exit:
        MOVEM.L   (SP)+,D6-D7                   ; MOVEM does not change the flags
        RTS
