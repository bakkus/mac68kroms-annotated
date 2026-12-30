; TextFont.s
; Sets the font number, the mode and the size of the text
; $0197E8-$019804
;
; The start of StdText.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; TextFont                                                                                  $0197E8
;
; Sets the font number of the current port. The Font Manager looks for the font only when the
; program draws or measures text.
;
; In:    4(SP).W  the font number
; Out:   none. PortWord removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw/Text.a:985-994
;---------------------------------------------------------------------------------------------------
TextFont:
        MOVEQ     #txFont,D0
        BRA.S     SHARE_TextFont

;---------------------------------------------------------------------------------------------------
; TextMode                                                                                  $0197EC
;
; Sets the transfer mode for text in the current port.
;
; In:    4(SP).W  the mode
; Out:   none. PortWord removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw/Text.a:997-1003
;---------------------------------------------------------------------------------------------------
TextMode:
        MOVEQ     #txMode,D0
        BRA.S     SHARE_TextFont

;---------------------------------------------------------------------------------------------------
; TextSize                                                                                  $0197F0
;
; Sets the size of the text in the current port. In a color port it also clears chExtra, because
; _CharExtra calculates that value with the size.
;
; In:    4(SP).W  the size in points, 0 = the standard size of the system
; Out:   none. PortWord removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw/Text.a:1010-1021
;---------------------------------------------------------------------------------------------------
TextSize:
        MOVEA.L   ([A5,ZA0.W]),A0               ; the current port
        TST.W     portVersion(A0)               ; negative in a color port
        BPL.S     doOld_TextFont                ; an old port has no chExtra
        CLR.W     chExtra(A0)
doOld_TextFont:
        MOVEQ     #txSize,D0
SHARE_TextFont:
        ; TextFont and TextMode come here. D0 is the offset of the field in the port.
        JMP       PortWord(PC)
