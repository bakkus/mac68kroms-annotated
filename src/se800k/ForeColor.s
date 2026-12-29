; ForeColor.s
; Sets the colors and the color plane of the current port. PortLong and PortWord write one field
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; ForeColor
;
; Sets the foreground color of the current port.
;
; In:    4(SP).L  the color
;        (A5).L  address of the QuickDraw globals
; Out:   none. The routine removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Util.m.a:228-235
;---------------------------------------------------------------------------------------------------
ForeColor:
        MOVEQ     #fgColor,D0
        BRA.S     PortLong

;---------------------------------------------------------------------------------------------------
; BackColor
;
; Sets the background color of the current port. The code continues in PortLong.
;
; In:    4(SP).L  the color
;        (A5).L  address of the QuickDraw globals
; Out:   none. The routine removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Util.m.a:238-246
;---------------------------------------------------------------------------------------------------
BackColor:
        MOVEQ     #bkColor,D0

;---------------------------------------------------------------------------------------------------
; PortLong
;
; Writes a long word into a field of the current port. It is the end of ForeColor and BackColor.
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
; ColorBit
;
; Selects the color plane that QuickDraw draws for the current port. ColorMap uses the field. The
; code continues in PortWord.
;
; In:    4(SP).W  the bit number in fgColor and bkColor
;        (A5).L  address of the QuickDraw globals
; Out:   none. The routine removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Util.m.a:261-267
;---------------------------------------------------------------------------------------------------
ColorBit:
        MOVEQ     #colrBit,D0

;---------------------------------------------------------------------------------------------------
; PortWord
;
; Writes a word into a field of the current port. It is the end of ColorBit, GrafDevice, TextFont,
; TextMode, TextSize and PenMode.
;
; In:    D0.W  the offset of the field in the port
;        4(SP).W  the value
;        (A5).L   address of the QuickDraw globals
; Out:   none. The routine removes the argument
; Uses:  A0, A1
; Apple: QuickDraw/Classic/Util.m.a:271-279
;---------------------------------------------------------------------------------------------------
PortWord:
        MOVEA.L   (SP)+,A1
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        MOVE.W    (SP)+,0(A0,D0.W)
        JMP       (A1)
