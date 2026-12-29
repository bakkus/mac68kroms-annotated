; InitIWMGlobals.s
; Writes the address of the disk chip (IWM) into low memory
; $000692-$0006AA
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitIWMGlobals                                                                            $000692
;
; Writes the address of the disk chip (IWM) into low memory.
;
; Out:   IWM   the address, which is different on a board before revision 8
; Uses:  A0
;---------------------------------------------------------------------------------------------------
InitIWMGlobals:
        MOVE.L    #$50F1C000,IWM                ; before revision 8
        BSR.W     REV8CHK
        BNE.S     InitIWMGlobals.done
        MOVE.L    #$50F16000,IWM                ; revision 8 or later
InitIWMGlobals.done:
        RTS
