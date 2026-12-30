; TextFont.s
; Sets the font number, the mode and the size of the text
;
; The start of StdText.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; TextFont
;
; Sets the font number of the current port. The Font Manager looks for the font only when the
; program draws or measures text.
;
; In:    4(SP).W  the font number
; Out:   none. PortWord removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw 1984: Text.a:288-297
;---------------------------------------------------------------------------------------------------
TextFont:
        MOVEQ     #txFont,D0
        BRA.S     SHARE_TextFont

;---------------------------------------------------------------------------------------------------
; TextMode
;
; Sets the transfer mode for text in the current port.
;
; In:    4(SP).W  the mode
; Out:   none. PortWord removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw 1984: Text.a:302-306
;---------------------------------------------------------------------------------------------------
TextMode:
        MOVEQ     #txMode,D0
        BRA.S     SHARE_TextFont

;---------------------------------------------------------------------------------------------------
; TextSize
;
; Sets the size of the text in the current port.
;
; In:    4(SP).W  the size in points, 0 = the standard size
; Out:   none. PortWord removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw 1984: Text.a:311-315
;---------------------------------------------------------------------------------------------------
TextSize:
        MOVEQ     #txSize,D0
SHARE_TextFont:
        JMP       PortWord(PC)
