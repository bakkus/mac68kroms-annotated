; InitIWMGlobals.s
; Puts the address of the floppy disk chip into low memory
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitIWMGlobals
;
; Puts the address of the floppy disk chip into low memory. This is an IWM. In the SE FDHD, the
; Classic and the Portable it is a SWIM, which starts as an IWM.
;
; Out:   IWM   the address
; Uses:  none
;
;---------------------------------------------------------------------------------------------------
InitIWMGlobals:
        MOVE.L    #DBase,IWM
        RTS
