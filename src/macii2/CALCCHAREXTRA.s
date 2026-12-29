; CALCCHAREXTRA.s
; Calculates the extra width of each character
; $019B16-$019B6C
;
; The start of StdText.s also tells about this file.
;
; FAULTS. CALCCHAREXTRA has a fault.

;---------------------------------------------------------------------------------------------------
; CALCCHAREXTRA                                                                             $019B16
;
; Calculates the extra width of each character. The field chExtra has the width for a size of 1
; point, as a number with 4 bits before the point and 12 after it. Thus the routine multiplies it by
; the size and by the horizontal scale of the request. It also divides by the scale that
; the Font Manager gives back, because the callers multiply the sum by this scale later.
;
; There is a fault: the routine puts 0 into the high word of D0, and a negative chExtra becomes
; positive. For example, -1/4096 of a point becomes almost 16. _CharExtra accepts a negative number
; (Inside Macintosh V-77), but the characters move far apart, not together. Apple corrected this on
; 1987-06-04 (Text.a:122).
;
; In:    D0.W  chExtra of the port
;        WidthPtr, CurFMInput, FOutRec  the last answer of the Font Manager
; Out:   D0.L  the extra width, a Fixed number
; Uses:  D0
;---------------------------------------------------------------------------------------------------
CALCCHAREXTRA:
        MOVEM.L   D1-D2/A0-A1,-(SP)
        SUBQ.W    #8,SP                         ; space for 2 results
        SWAP      D0                            ; fault: EXT.L is correct here
        CLR.W     D0
        SWAP      D0
        ASL.L     #4,D0                         ; a Fixed number
        MOVE.L    D0,-(SP)                      ; argument 1 of _FixMul
        MOVEA.L   WidthPtr,A0                   ; the width table
        MOVEQ     #0,D0
        MOVE.W    widthFSize(A0),D0             ; the size of the request, not of the font that the Font Manager found
        SWAP      D0
        MOVE.L    D0,-(SP)
        JSR       ([$FA0.W,ZA0,ZA0.W])          ; _FixMul: the extra width for this size
        SUBQ.W    #8,SP                         ; space for 2 results
        MOVE.W    CurFMNumer+h,-(SP)            ; the horizontal scale of the request
        MOVE.W    CurFMDenom+h,-(SP)
        JSR       ([$FA4.W,ZA0,ZA0.W])          ; _FixRatio
        SUBQ.W    #4,SP                         ; space for the result
        MOVE.W    FOutDenom+h,-(SP)             ; 1 / the horizontal scale that remains
        MOVE.W    FOutNumer+h,-(SP)
        JSR       ([$FA4.W,ZA0,ZA0.W])          ; _FixRatio
        JSR       ([$FA0.W,ZA0,ZA0.W])          ; _FixMul: the product of the 2 scales
        JSR       ([$FA0.W,ZA0,ZA0.W])          ; _FixMul: the result
        MOVEM.L   (SP)+,D0-D2/A0-A1             ; the result on the stack goes into D0
        RTS
