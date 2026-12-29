; CHAREXTRA.s
; The trap _CharExtra: sets the extra width of each character but the space, in the current port
; $019B6C-$019B98
;
; The start of StdText.s also tells about this file.
;
; FAULTS. CHAREXTRA has a fault.

;---------------------------------------------------------------------------------------------------
; CHAREXTRA                                                                                 $019B6C
;
; The trap _CharExtra: sets the extra width of each character but the space, in the current port.
; Only a color port has this field, and _TextSize clears it. Thus a program must set the size first.
;
; PROCEDURE CharExtra(extra: Fixed)
;
; The field has only 16 bits. The routine divides the width by the size and keeps 4 bits before the
; point and 12 after it.
;
; There is a fault: a size of 0 has the meaning 'standard size', but the routine divides by it. If
; the width is not negative, _FixDiv then gives its largest value, and chExtra becomes $FFFF.
; CALCCHAREXTRA makes almost 16 pixels for each point from this. This occurs also with
; _CharExtra(0). Apple's later source uses the size of the system font.
;
; In:    4(SP).L  the extra width in pixels, a Fixed number
; Out:   none. The routine removes the argument
; Uses:  D0, A0
; Apple: QuickDraw/Text.a:1740-1775
; Doc:   Inside Macintosh V-77
;---------------------------------------------------------------------------------------------------
CHAREXTRA:
        MOVEA.L   ([A5,ZA0.W]),A0               ; the current port
        TST.W     portVersion(A0)               ; negative in a color port
        BPL.S     CHAREXTRA.oldPort             ; an old port has no chExtra
        SUBQ.W    #4,SP                         ; space for the result
        MOVE.L    8(SP),-(SP)                   ; the argument
        MOVE.W    txSize(A0),D0                 ; fault: 0 is possible
        SWAP      D0                            ; a Fixed number
        CLR.W     D0
        MOVE.L    D0,-(SP)
        DC.W      $A84D                         ; _FixDiv
        MOVE.L    (SP)+,D0
        ASR.L     #4,D0                         ; 12 bits after the point stay in the low word
        MOVEA.L   ([A5,ZA0.W]),A0
        MOVE.W    D0,chExtra(A0)
CHAREXTRA.oldPort:
        RTD       #4
