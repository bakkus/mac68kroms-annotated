; _fprocEXITsp.s
; Library code for a program with a 68881: the end of a routine that started with _fprocENTRYsp
; $016794-$0167DC
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; _fprocEXITsp                                                                              $016794
;
; Library code for a program with a 68881: the end of a routine that started with _fprocENTRYsp. It
; puts the control register back, and adds the new exceptions to the old status. If the low byte of
; the new status and the byte with the enabled exceptions have a common bit, it starts an exception.
; No code of this ROM calls it, and the 68000 cannot execute it.
;
; Name:  Apple, SANEMacs881.a:452
; In:    4(SP).L  FPCR, FPSR, a long 0, and the 8 bytes of the arguments, from _fprocENTRYsp
; Out:   none. It removes these 20 bytes
; Uses:  FP1, FPSR, FPCR
;---------------------------------------------------------------------------------------------------
_fprocEXITsp:
        FMOVE.W   D1,FP1                        ; keep D1
        FMOVE.L   FPSR,-(SP)
        MOVE.W    2(SP),D1                      ; the exceptions of the operation
        CLR.L     (SP)+
        FMOVEM.L  4(SP),FPSR/FPCR               ; the registers from before
        OR.W      D1,$A(SP)                     ; the status for the program has the exceptions of both
        AND.W     5(SP),D1                      ; the low byte is that of the enabled exceptions
        FMOVE.L   8(SP),FPSR
        TST.B     D1
        BEQ.S     _fprocEXITsp.done             ; none
        FNOP
        NOP
        FSAVE     -(SP)
        BCLR      #$1B,$18(SP)                  ; bit 27 of the flags at the end of the state of a 68881: 0 = an exception waits
        FRESTORE  (SP)+
        FNOP                                    ; the 68881 starts the exception here
_fprocEXITsp.done:
        FMOVE.W   FP1,D1
        MOVE.L    (SP),$14(SP)                  ; the return address goes over the last long
        ADDA.W    #$14,SP
        RTS
