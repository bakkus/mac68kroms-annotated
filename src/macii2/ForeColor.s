; ForeColor.s
; Sets the colors and the color plane of the current port. PortLong and PortWord write one field
; $01D83E-$01D8A8
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; ForeColor                                                                                 $01D83E
;
; Sets the foreground color of the current port from one of the 8 old color numbers.
;
; In an old port the number itself goes into the port. In a color port it becomes an RGBColor from
; the table at QDColors, and _RGBForeColor finds the pixel value. BackColor uses the same code.
;
; The old numbers are planes for a printer and a screen. Bit 0 is 0 only for white. Bits 6 to 8 are
; yellow, magenta and cyan, and select one of the 8 colors.
;
; PROCEDURE ForeColor(color: LONGINT)
;
; In:    4(SP).L  the color
;        (A5).L   address of the QuickDraw globals
; Out:   none. The routine removes the argument
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/QDUtil.a:334-372
;---------------------------------------------------------------------------------------------------
ForeColor:
        MOVEQ     #fgColor,D0
OldColorShare:
        MOVEA.L   (A5),A0                       ; for BackColor, D0 = bkColor
        MOVEA.L   (A0),A0
        TST.W     portBits+rowBytes(A0)
        BPL.S     PortLong                      ; an old port
        MOVE.W    D0,-(SP)
        MOVE.L    6(SP),D0                      ; the color
        ; These 2 instructions get the PixMap of the port. The code does not use it.
        MOVEA.L   portBits(A0),A0
        MOVEA.L   (A0),A0
        LSR.L     #1,D0                         ; bit 0
        BCS.S     ForeColor.index               ; not white
        ORI.W     #$E0,D0                       ; white has no color bits: give it all 3
ForeColor.index:
        LSR.W     #5,D0                         ; bits 6 to 8 are now bits 0 to 2
        ANDI.W    #7,D0
        MOVEA.L   QDColors,A0
        PEA       rgb(A0,D0.W*8)                ; the RGBColor in the ColorSpec
        CMPI.W    #fgColor,4(SP)                ; foreground or background?
        BNE.S     ForeColor.back
        JSR       ([$1650.W,ZA0,ZA0.W])         ; _RGBForeColor
        BRA.S     ForeColor.done
ForeColor.back:
        JSR       ([$1654.W,ZA0,ZA0.W])         ; _RGBBackColor
ForeColor.done:
        MOVE.W    (SP)+,D0
        MOVEA.L   (SP)+,A1
        ADDQ.W    #4,SP                         ; remove the argument
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; BackColor                                                                                 $01D88A
;
; Sets the background color of the current port from one of the 8 old color numbers. ForeColor does
; the work.
;
; PROCEDURE BackColor(color: LONGINT)
;
; In:    4(SP).L  the color
;        (A5).L  address of the QuickDraw globals
; Out:   none. The routine removes the argument
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/QDUtil.a:379-381
; Map:   BACKCOLOR
;---------------------------------------------------------------------------------------------------
BackColor:
        MOVEQ     #bkColor,D0
        BRA.S     OldColorShare

;---------------------------------------------------------------------------------------------------
; PortLong                                                                                  $01D88E
;
; Writes a long word into a field of the current port. ForeColor and BackColor end here if the port
; is not a color port.
;
; In:    D0.W  the offset of the field in the port
;        4(SP).L  the value
;        (A5).L   address of the QuickDraw globals
; Out:   none. The routine removes the argument
; Uses:  A0, A1
; Apple: QuickDraw/Classic/Util.m.a:250-258
;---------------------------------------------------------------------------------------------------
PortLong:
        MOVEA.L   (SP)+,A1
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        MOVE.L    (SP)+,0(A0,D0.W)
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; ColorBit                                                                                  $01D89A
;
; Selects the color plane that QuickDraw draws for the current port. ColorMap uses the field only if
; the port is not a color port. The code continues in PortWord.
;
; In:    4(SP).W  the bit number in fgColor and bkColor
;        (A5).L   address of the QuickDraw globals
; Out:   none. The routine removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Util.m.a:261-279
;---------------------------------------------------------------------------------------------------
ColorBit:
        MOVEQ     #colrBit,D0
PortWord:
        MOVEA.L   (SP)+,A1
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        MOVE.W    (SP)+,0(A0,D0.W)
        JMP       (A1)
