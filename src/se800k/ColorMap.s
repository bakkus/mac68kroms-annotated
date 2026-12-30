; ColorMap.s
; Changes a transfer mode and a pattern for one color plane
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; ColorMap
;
; Changes a transfer mode and a pattern for one color plane. A plane has 1 bit for each pixel: bit
; colrBit of the color. Thus the color black can be 0 in the plane, and the mode must change. The
; new values replace the arguments, and the caller removes them.
;
; The copy modes use the bits of the foreground and the background color. 1 and 0 make no change,
; and 0 and 1 invert the mode. If the bits are equal, the plane gets all ones or all zeros. An OR
; mode writes the foreground color: if its bit is 0, OR becomes BIC. A BIC mode writes the
; background color: if its bit is 1, BIC becomes OR. The XOR modes do not change.
;
; In:    4(SP).L  the address of the pattern
;        8(SP).W  the mode
;        (A5).L   address of the QuickDraw globals
; Out:   4(SP).L  the address of the pattern, or of the black pattern
;        8(SP).W  the mode, changed
; Uses:  no registers
; Apple: QuickDraw/Classic/Util.m.a:452-521
;---------------------------------------------------------------------------------------------------
ColorMap:
        MOVEM.L   D0-D3/A0,-(SP)
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        MOVE.L    A0,D0
        BEQ.S     ColorMap.COLOROK              ; no port
        BTST      #0,D0
        BNE.S     ColorMap.COLOROK              ; an odd address is not a port
        MOVE.W    colrBit(A0),D2
        BMI.S     ColorMap.COLOROK              ; negative: no color
        MOVE.W    8+20(SP),D3                   ; the mode
        MOVEQ     #3,D0                         ; bits 0-1: 0 = copy, 1 = OR, 2 = XOR, 3 = BIC
        AND.W     D3,D0
        BEQ.S     ColorMap.copy
        CMPI.W    #2,D0
        BEQ.S     ColorMap.COLOROK
        BGT.S     ColorMap.BICMODE
        ; An OR mode uses only the foreground color.
ColorMap.ORMODE:
        MOVE.L    fgColor(A0),D1
ColorMap.SHARE:
        BTST      D2,D1                         ; test the bit of the plane
        BNE.S     ColorMap.COLOROK              ; the mode is correct for this plane
        EORI.W    #2,D3                         ; OR becomes BIC, BIC becomes OR
        BRA.S     ColorMap.newMode
        ; A BIC mode uses only the background color.
ColorMap.BICMODE:
        MOVE.L    bkColor(A0),D1
        NOT.L     D1                            ; the test for BIC is the opposite
        BRA.S     ColorMap.SHARE
        ; A copy mode uses the foreground and the background color.
ColorMap.copy:
        MOVE.L    fgColor(A0),D0
        MOVE.L    bkColor(A0),D1
        BTST      D2,D0
        BEQ.S     ColorMap.fore0                ; foreground bit 0
ColorMap.FORE1:
        BTST      D2,D1
        BEQ.S     ColorMap.COLOROK              ; 1 and 0: no change
        MOVEQ     #patCopy,D3                   ; 1 and 1: all ones
ColorMap.USEPAT:
        MOVEA.L   GrafGlobals(A5),A0
        LEA       black(A0),A0
        MOVE.L    A0,4+20(SP)                   ; the pattern
        BRA.S     ColorMap.newMode
ColorMap.fore0:
        BTST      D2,D1
        BNE.S     ColorMap.INVMODE              ; 0 and 1: invert
        MOVEQ     #notPatCopy,D3                ; 0 and 0: all zeros
        BRA.S     ColorMap.USEPAT
ColorMap.INVMODE:
        EORI.W    #4,D3                         ; bit 2 of a mode inverts the source or the pattern
ColorMap.newMode:
        MOVE.W    D3,8+20(SP)
ColorMap.COLOROK:
        MOVEM.L   (SP)+,D0-D3/A0
        RTS
