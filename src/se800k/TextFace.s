; TextFace.s
; Sets the style of the text. DrawChar and CharWidth
;
; The start of StdText.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; TextFace
;
; Sets the style of the text in the current port. A Style is one byte, in the low byte of the word
; on the stack.
;
; In:    4(SP).W  the style, in the low byte
;        (A5).L   address of the QuickDraw globals
; Out:   none. The routine removes the argument
; Uses:  A0
; Apple: QuickDraw 1984: Text.a:248-258
;---------------------------------------------------------------------------------------------------
TextFace:
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        MOVE.B    5(SP),txFace(A0)
        BRA.S     SHARE_TextFace

;---------------------------------------------------------------------------------------------------
; DrawChar
;
; Draws one character at the pen. It makes no copy: the argument on the stack is the text, with 1 as
; the number of characters.
;
; In:    4(SP).W  the character, in the low byte
; Out:   none. The routine removes the argument
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Text.a:263-269
;---------------------------------------------------------------------------------------------------
DrawChar:
        MOVE.W    #1,-(SP)
        PEA       7(SP)                         ; the low byte of the argument: 5(SP) at the entry
        JSR       CallText(PC)
        BRA.S     SHARE_TextFace

;---------------------------------------------------------------------------------------------------
; CharWidth
;
; Gives the width of a character in pixels. The argument on the stack is the text for TextWidth. The
; offset 7 starts at the word for the result.
;
; In:    4(SP).W  the character, in the low byte
; Out:   (SP).W  the width
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port and ResErrProc change
; Apple: QuickDraw 1984: Text.a:274-284
;---------------------------------------------------------------------------------------------------
CharWidth:
        CLR.W     -(SP)                         ; space for the result
        MOVE.L    SP,-(SP)                      ; textBuf = this space
        MOVE.L    #$10007,-(SP)                 ; byteCount = 1 and firstByte = 7
        JSR       TextWidth(PC)
        MOVE.W    (SP)+,6(SP)                   ; into the space for the result of CharWidth
SHARE_TextFace:
        MOVEA.L   (SP)+,A0
        ADDQ.W    #2,SP                         ; remove the argument
        JMP       (A0)
