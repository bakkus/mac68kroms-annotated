; _fprocENTRYsp.s
; Library code for a program with a 68881: the start of a routine that uses _FP68K for one operation
; $01676A-$016794
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; _fprocENTRYsp                                                                             $01676A
;
; Library code for a program with a 68881: the start of a routine that uses _FP68K for one
; operation. It keeps the control register and the status register of the 68881 below the two
; arguments, and then stops all exceptions. No code of this ROM calls it, and the 68000 cannot
; execute it.
;
; FP0 has no number here. It carries the 8 bytes of the arguments, because FMOVEM does not change
; them.
;
; Name:  Apple, SANEMacs881.a:446
; In:    4(SP).L  the 2 arguments of the operation, 8 bytes
; Out:   4(SP).L  a copy of the 2 arguments. Below it: FPCR, FPSR, a long 0, and the first copy
; Uses:  FP0, FPIAR, FPSR, FPCR
;---------------------------------------------------------------------------------------------------
_fprocENTRYsp:
        FMOVE.L   (SP)+,FPIAR                   ; FPIAR = the return address
        CLR.L     -(SP)                         ; 0 and the 8 bytes of the arguments are the 12 bytes of FP0
        FMOVEM.X  (SP),FP0
        FMOVEM.L  FPSR/FPCR,-(SP)
        CLR.L     -(SP)
        MOVE.L    4(SP),-(SP)
        ANDI.L    #$FF,(SP)                     ; keep only the precision and the direction to round to
        FMOVEM.L  (SP)+,FPSR/FPCR               ; FPSR = 0
        FMOVEM.X  FP0,-(SP)
        CLR.L     (SP)+                         ; remove the 0: the arguments stay
        FMOVE.L   FPIAR,-(SP)
        RTS
