; GetForeColor.s
; Gives the foreground color of the current port. GETBACKCOLOR gives the background color
; $025832-$02587A
;
; The start of UPDATEPIXMAP.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GetForeColor                                                                              $025832
;
; Gives the foreground color of the current port.
;
; PROCEDURE GetForeColor(VAR color: RGBColor)
;
; A CGrafPort keeps the color itself. A GrafPort has one of the 8 colors of the first QuickDraw. Its
; bits 6 to 8 are yellow, magenta and cyan. These 3 bits are the number of the color in the table at
; QDColors: 0 = black, 1 = yellow, 2 = magenta, 3 = red, 4 = cyan, 5 = green, 6 = blue, 7 = white.
;
; GETBACKCOLOR comes in at GetPortColor with the 2 fields for the background.
;
; In:    4(SP).L  address of the RGBColor for the result
;        (A5).L   address of the QuickDraw globals
; Out:   the color
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/ColorMgr.a:1610-1641
;---------------------------------------------------------------------------------------------------
GetForeColor:
        MOVEQ     #fgColor,D0
        MOVEQ     #rgbFgColor,D1
GetPortColor:
        ; In Apple's source this is SHARE (ColorMgr.a:1616).
        MOVEA.L   4(SP),A1                      ; the address for the result
        MOVEA.L   (A5),A0                       ; the QuickDraw globals
        MOVEA.L   (A0),A0                       ; thePort
        TST.W     portBits+rowBytes(A0)
        BPL.S     GetForeColor.oldPort          ; a GrafPort
        MOVE.L    0(A0,D1.W),(A1)               ; red and green
        MOVE.W    blue(A0,D1.W),blue(A1)
GetForeColor.exit:
        MOVEA.L   (SP)+,A0
        ADDQ.W    #4,SP                         ; remove the argument
        JMP       (A0)
        ; A GrafPort. Bit 0 is 1 in all its colors except white, and white has the bits 6 to 8 at 0.
GetForeColor.oldPort:
        MOVE.L    0(A0,D0.W),D0                 ; its color
        LSR.W     #1,D0                         ; bit 0 goes to the carry flag
        BCS.S     GetForeColor.index            ; not white
        ORI.W     #$E0,D0                       ; white: set the 3 bits, now in bits 5 to 7
GetForeColor.index:
        LSR.W     #5,D0
        ANDI.W    #7,D0                         ; the number of the color
        MOVEA.L   QDColors,A0                   ; the table: 8 bytes for each color, a word and the RGBColor
        LEA       rgb(A0,D0.W*8),A0
        MOVE.L    (A0)+,(A1)+                   ; red and green
        MOVE.W    (A0)+,(A1)+                   ; blue
        BRA.S     GetForeColor.exit

;---------------------------------------------------------------------------------------------------
; GETBACKCOLOR                                                                              $025874
;
; Gives the background color of the current port, as GetForeColor does for the foreground.
;
; PROCEDURE GetBackColor(VAR color: RGBColor)
;
; In:    4(SP).L  address of the RGBColor for the result
;        (A5).L   address of the QuickDraw globals
; Out:   the color
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/ColorMgr.a:1650-1654
;---------------------------------------------------------------------------------------------------
GETBACKCOLOR:
        MOVEQ     #bkColor,D0
        MOVEQ     #rgbBkColor,D1
        BRA.S     GetPortColor
