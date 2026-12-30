; ColorMap.s
; Prepares the mode, the pattern and the colors for a transfer
; $01D93A-$01DBD2
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; ColorMap                                                                                  $01D93A
;
; Prepares the mode, the pattern and the colors for a transfer. StretchBits, DrawLine and DrawArc
; call it. The top part of their frames, to qfHilitColor, is the same, and ColorMap reads and writes
; it through A6.
;
; The routine does these steps:
;
;     1  The mode Xor becomes the highlight mode if the program cleared the highlight bit.
;     2  With 1 bit for each pixel, an old mode replaces an arithmetic mode.
;     3  The colors of the port become 2 long words of equal pixels, qfFColor and qfBColor.
;     4  For an arithmetic mode or a highlight, the routine gets the limits, the color tables and
;     the highlight color.
;
; In step 3, the colors have no effect in 5 cases, and qfFColor is -1 and qfBColor is 0: an Xor
; mode, a highlight, a PixPat with colors, text in a color font, and an old port with colrBit < 0.
;
; An old port with colrBit > 0 draws one plane, for example for a printer with colors. Then the
; routine changes only the mode and the pattern, as in the ROMs without color. The same code applies
; if the old port has a destination with 1 bit for each pixel.
;
; In:    A5.L  the pointer to the QuickDraw globals is at (A5)
;        A6.L  the frame, with qfLocMode, qfLocPat, qfNewPat, qfDstPix and qfMultiColor
;        HiliteMode  bit 7 = 0: srcXor and patXor become the highlight
;        TheGDevice  the device for the pixel values and the color tables
; Out:   qfLocMode, qfLocPat, qfNewPat  changed if necessary
;        qfFColor, qfBColor  the 2 colors
;        qfWeight to qfHilitColor  only for an arithmetic mode or a highlight
;        HiliteMode  bit 7 is set after srcXor or patXor
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/QDUtil.a:473-902. Later: it also has alpha channels
; Doc:   Inside Macintosh V, The Color Graphics Port, pages V-57 to V-61
; Map:   COLORMAP
;---------------------------------------------------------------------------------------------------
ColorMap:
        LINK.W    A4,#0                         ; no locals: this frame has no function
        MOVEM.L   D3-D7/A2-A3,-(SP)
        MOVEQ     #-1,D4                        ; the default foreground: all bits 1
        MOVEQ     #0,D5                         ; the default background: all bits 0
        MOVEA.L   (A5),A2
        MOVEA.L   (A2),A2                       ; A2 = the port
        MOVE.W    colrBit(A2),D2
        MOVE.W    -qfLocMode(A6),D3
        MOVE.L    fgColor(A2),D6
        MOVE.L    bkColor(A2),D7
        MOVE.W    D3,D1
        ANDI.W    #$FFF7,D3                     ; the mode without the pattern bit
        EOR.W     D3,D1                         ; D1 = only the pattern bit
        ; Is the mode srcXor or patXor? The highlight bit is good for one call. BSET sets it again,
        ; and tells what it was.
        CMPI.W    #srcXor,D3
        BNE.S     ColorMap.noXorSub
        BSET      #hiliteBit,HiliteMode
        BNE.S     ColorMap.noXorSub             ; it was set: a usual inversion
        MOVE.W    #$32,D3                       ; highlight mode, 50
ColorMap.noXorSub:
        BTST      #5,D3                         ; an arithmetic mode or a highlight?
        BEQ.S     ColorMap.leaveModeAlone
        CMPI.W    #1,pixelSize-qfDstPix(A6)     ; and 1 bit for each pixel?
        BNE.S     ColorMap.leaveModeAlone
        ANDI.W    #7,D3
        MOVE.B    ARITHMODE(PC,D3.W),D3         ; the old mode in its place
ColorMap.leaveModeAlone:
        OR.W      D1,D3                         ; with the pattern bit
        MOVE.W    D3,-qfLocMode(A6)
        MOVE.W    D3,D0
        BCLR      #3,D0                         ; Z = the old value of the bit
        SNE       D1                            ; D1.B = -1 for a pattern
        CMPI.W    #$32,D0                       ; the default colors for highlight, srcXor and notSrcXor
        BEQ.W     ColorMap.COLOROK
        CMPI.W    #srcXor,D0
        BEQ.W     ColorMap.COLOROK
        CMPI.W    #notSrcXor,D0
        BEQ.W     ColorMap.COLOROK
        TST.B     D1
        BNE.S     ColorMap.ISPAT                ; a pattern
        TST.B     -qfMultiColor(A6)
        BNE.W     ColorMap.COLOROK              ; the source has its own colors
        BRA.S     ColorMap.DestBitMap
ColorMap.ISPAT:
        TST.B     -qfNewPat(A6)                 ; the mode uses a pattern
        BEQ.S     ColorMap.DestBitMap           ; the pattern is not a PixPat
        MOVEA.L   -qfLocPat(A6),A0
        MOVEA.L   (A0),A0                       ; the handle of the PixPat
        MOVEA.L   (A0),A0
        TST.W     patType(A0)
        BNE.W     ColorMap.COLOROK              ; 1 or 2: it has its own colors
ColorMap.DestBitMap:
        TST.W     portBits+rowBytes(A2)         ; is it a color port?
        BPL.S     ColorMap.REMAP                ; an old port
        ; A color port. If 2 different colors have the same pixel value, the drawing is invisible.
        ; With 1 or 2 bits for each pixel this occurs often, and the routine then inverts the
        ; foreground color.
        CMPI.W    #2,pixelSize-qfDstPix(A6)
        BGT.S     ColorMap.REP                  ; more than 2 bits
        CMP.L     D6,D7
        BNE.S     ColorMap.REP                  ; different pixel values
        LEA       rgbFgColor(A2),A0
        LEA       rgbBkColor(A2),A1
        CMPM.L    (A0)+,(A1)+
        BNE.S     ColorMap.goOnAndFlip          ; different colors
        CMPM.W    (A0)+,(A1)+
        BEQ.S     ColorMap.REP                  ; the program selected 2 equal colors
ColorMap.goOnAndFlip:
        LEA       rgbFgColor(A2),A0
        SUBQ.W    #6,SP                         ; a copy of the RGBColor
        MOVEA.L   SP,A1
        MOVE.L    (A0)+,(A1)+
        MOVE.W    (A0)+,(A1)+
        MOVE.L    SP,-(SP)
        JSR       ([$16D4.W,ZA0,ZA0.W])         ; _InvertColor
        SUBQ.W    #4,SP                         ; space for the pixel value
        PEA       4(SP)
        JSR       ([$16CC.W,ZA0,ZA0.W])         ; _Color2Index
        MOVE.L    (SP)+,D6                      ; the new foreground pixel
        ADDQ.W    #6,SP
        BRA.S     ColorMap.REP
        ; An old port. colrBit < 0 = no colors. colrBit 0 on a destination with more than 1 bit =
        ; convert the old color numbers to pixel values.
ColorMap.REMAP:
        TST.W     D2                            ; colrBit
        BMI.W     ColorMap.COLOROK              ; no colors
        BNE.S     ColorMap.REMAP2               ; one plane
        CMPI.W    #1,pixelSize-qfDstPix(A6)
        BEQ.S     ColorMap.REMAP2               ; 1 bit: use bit 0 of the 2 colors
        MOVE.L    D7,D0
        BSR.W     mapToColor
        MOVE.L    D0,D7
        MOVE.L    D6,D0
        BSR.W     mapToColor
        MOVE.L    D0,D6
        ; Repeat each pixel value until it fills a long word.
ColorMap.REP:
        MOVE.W    pixelSize-qfDstPix(A6),D0     ; fill the long word with the color
        MOVE.L    D6,D4
        MOVE.L    D7,D5
        MOVEQ     #$20,D1                       ; bits in the long word
ColorMap.NXTPXL:
        SUB.W     D0,D1
        BLE.S     ColorMap.COLOROK              ; the long word is full
        LSL.L     D0,D4
        LSL.L     D0,D5
        OR.L      D6,D4
        OR.L      D7,D5
        BRA.S     ColorMap.NXTPXL
        ; Only one plane: D2 is its bit number in fgColor and bkColor. The mode and the pattern get
        ; this bit of the colors, thus the transfer itself has no colors.
ColorMap.REMAP2:
        MOVEQ     #3,D0                         ; bits 0-1: 0 = copy, 1 = OR, 2 = XOR, 3 = BIC
        AND.W     D3,D0
        BEQ.S     ColorMap.copy
        CMPI.W    #2,D0
        BEQ.S     ColorMap.COLOROK              ; Xor has no colors
        BGT.S     ColorMap.BICMODE
        MOVE.L    D6,D1                         ; OR uses only the foreground
ColorMap.SHARE:
        BTST      D2,D1                         ; is the bit of this plane 1 in the color?
        BNE.S     ColorMap.COLOROK              ; the mode is correct for this plane
        EORI.W    #2,D3                         ; OR becomes BIC, BIC becomes OR
        BRA.S     ColorMap.newMode
ColorMap.BICMODE:
        MOVE.L    D7,D1                         ; BIC uses only the background
        NOT.L     D1                            ; the test for BIC is the opposite
        BRA.S     ColorMap.SHARE
ColorMap.copy:
        MOVE.L    D6,D0                         ; a copy uses the 2 colors
        MOVE.L    D7,D1
        BTST      D2,D0
        BEQ.S     ColorMap.fore0                ; foreground bit 0
ColorMap.FORE1:
        BTST      D2,D1
        BEQ.S     ColorMap.COLOROK              ; 1 and 0: no change
        MOVEQ     #patCopy,D3                   ; 1 and 1: all ones
ColorMap.USEPAT:
        MOVEA.L   GrafGlobals(A5),A0
        LEA       black(A0),A0
        MOVE.L    A0,-qfLocPat(A6)
        SF        -qfNewPat(A6)                 ; an old pattern
        BRA.S     ColorMap.newMode
ColorMap.fore0:
        BTST      D2,D1
        BNE.S     ColorMap.INVMODE              ; 0 and 1: invert
        MOVEQ     #notPatCopy,D3                ; 0 and 0: all zeros
        BRA.S     ColorMap.USEPAT
ColorMap.INVMODE:
        EORI.W    #4,D3                         ; bit 2 of a mode inverts the source or the pattern
ColorMap.newMode:
        MOVE.W    D3,-qfLocMode(A6)
ColorMap.COLOROK:
        MOVE.L    D4,-qfFColor(A6)
        MOVE.L    D5,-qfBColor(A6)
        BTST      #5,D3
        BEQ.W     ColorMap.noArith              ; not an arithmetic mode or a highlight
        ; Values for the arithmetic modes. A color port has the limit or weight (OpColor) and the
        ; highlight color in its GrafVars. An old port gets black, white or gray, and the highlight
        ; color of the system.
        MOVE.W    pixelSize-qfDstPix(A6),D7
        MOVE.L    bkColor(A2),D5                ; the background color of the port
        TST.W     portBits+rowBytes(A2)
        BMI.S     ColorMap.setOpColor           ; a color port
        MOVE.L    D5,D0                         ; the old color number
        BSR.W     mapToColor
        MOVE.L    D0,D5                         ; D5 = the pixel value
        LEA       HiliteRGB,A2
        MOVEQ     #7,D0
        AND.W     D3,D0                         ; the mode modulo 8
        SUBQ.W    #1,D0
        BEQ.S     ColorMap.setWhite             ; addPin
        BMI.S     ColorMap.setGray              ; blend
        LEA       xrgbBlack(PC),A0              ; the others: black. Only subPin uses it
        BRA.S     ColorMap.setUpPinWeight
ColorMap.setWhite:
        LEA       xrgbWhite(PC),A0
        BRA.S     ColorMap.setUpPinWeight
ColorMap.setGray:
        LEA       xrgbGray(PC),A0
        BRA.S     ColorMap.setUpPinWeight
ColorMap.setOpColor:
        MOVEA.L   ([grafVars.W,A2,ZA0.W]),A0    ; the GrafVars
        LEA       rgbHiliteColor(A0),A2
        ; Write the 3 words in the opposite order. The loops count from 2 to 0 and get red first.
ColorMap.setUpPinWeight:
        MOVEQ     #2,D1
        LEA       6-qfWeight(A6),A1
        LEA       6-qfNotWeight(A6),A3
ColorMap.nextPin:
        MOVE.W    (A0)+,D0
        BNE.S     ColorMap.notZero
        MOVEQ     #1,D0                         ; the complement of 0 is 65536 and does not fit in a word
ColorMap.notZero:
        MOVE.W    D0,-(A1)
        NEG.W     D0
        MOVE.W    D0,-(A3)                      ; 65536 minus the weight
        DBF       D1,ColorMap.nextPin
        ; The pixel value of the highlight color. If it is the same as the background, a highlight
        ; has no effect. Then the routine inverts the highlight color.
        SUBQ.W    #6,SP                         ; space for an RGBColor
        SUBQ.W    #4,SP                         ; space for the result
        MOVE.L    A2,-(SP)
        JSR       ([$16CC.W,ZA0,ZA0.W])         ; _Color2Index
        CMP.L     (SP),D5
        BNE.S     ColorMap.notSame              ; different
        LEA       4(SP),A1
        MOVEA.L   A2,A0
        MOVE.L    (A0)+,(A1)+
        MOVE.W    (A0)+,(A1)+
        PEA       4(SP)
        JSR       ([$16D4.W,ZA0,ZA0.W])         ; _InvertColor
        PEA       4(SP)
        JSR       ([$16CC.W,ZA0,ZA0.W])         ; _Color2Index: the result goes to the same place
        ; The color table and the inverse table of the current device. The addresses are pointers
        ; into handles.
ColorMap.notSame:
        MOVEA.L   ([TheGDevice.W,ZA0,ZA0.W]),A0
        MOVEA.L   ([gdPMap.W,A0,ZA0.W]),A1
        MOVEA.L   ([gdITable.W,A0,ZA0.W]),A0    ; the inverse table
        MOVE.W    iTabRes(A0),D0
        MOVE.W    D0,-qfInvSize(A6)
        MOVEQ     #$10,D1                       ; bits in a word minus bits in the index
        SUB.W     D0,D1
        MOVE.W    D1,-qfRtShift(A6)
        MOVE.L    A0,-qfInvColor(A6)
        MOVEA.L   ([pmTable.W,A1,ZA0.W]),A1
        LEA       ctTable+rgb+red(A1),A1        ; red of the first color
        MOVE.L    A1,-qfColorTable(A6)
        ; Repeat the background and the highlight pixel through a long word.
        MOVE.L    D5,D2
        MOVE.L    (SP),D4
        MOVEQ     #$20,D1
ColorMap.nxtPixel:
        SUB.W     D7,D1
        BLE.S     ColorMap.done
        LSL.L     D7,D2
        OR.L      D5,D2
        LSL.L     D7,D4
        OR.L      (SP),D4
        BRA.S     ColorMap.nxtPixel
ColorMap.done:
        MOVE.L    D2,-qfTransColor(A6)
        MOVE.L    D4,-qfHilitColor(A6)
        ADDA.W    #$A,SP                        ; remove the pixel value and the RGBColor
ColorMap.noArith:
        MOVEM.L   (SP)+,D3-D7/A2-A3
        UNLK      A4
        RTS

;---------------------------------------------------------------------------------------------------
; mapToColor                                                                                $01DB94
;
; Converts an old color number to a pixel value of the current device, for ColorMap. ForeColor has
; the same conversion to a color.
;
; In:    D0.L  the old color number, from fgColor or bkColor of an old port
; Out:   D0.L  the pixel value
; Uses:  D0-D2, A0, A1
; Name:  Apple, QDUtil.a:927
; Apple: QuickDraw/QDUtil.a:927-941
;---------------------------------------------------------------------------------------------------
mapToColor:
        LSR.W     #1,D0                         ; bit 0 is 0 only for white
        BCS.S     mapToColor.index              ; not white
        ORI.W     #$E0,D0                       ; white has no color bits: give it all 3
mapToColor.index:
        LSR.W     #5,D0                         ; bits 6 to 8 are now bits 0 to 2: yellow, magenta, cyan
        ANDI.W    #7,D0
        MOVEA.L   QDColors,A0                   ; 8 ColorSpecs
        MOVE.L    rgb+green(A0,D0.W*8),-(SP)    ; green and blue
        MOVE.W    rgb+red(A0,D0.W*8),-(SP)      ; red
        CLR.L     -(SP)                         ; space for the result
        PEA       4(SP)
        JSR       ([$16CC.W,ZA0,ZA0.W])         ; _Color2Index
        MOVE.L    (SP)+,D0
        ADDQ.W    #6,SP
        RTS
xrgbBlack:
        ; The values of OpColor for an old port.
        DC.W      $0000,$0000,$0000
xrgbWhite:
        DC.W      $FFFF,$FFFF,$FFFF             ; white
xrgbGray:
        DC.W      $7FFF,$7FFF,$7FFF             ; gray: half of the maximum
