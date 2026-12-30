; checkChannel.s
; Tests if a channel is usable: its address is not NIL, and its queue has a length
; $00F620-$00F652
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; checkChannel                                                                              $00F620
;
; Tests if a channel is usable: its address is not NIL, and its queue has a length.
;
; In:    4(SP).L  channel
; Out:   D0.B  0 = good, 1 = not good
; Uses:  D0
;---------------------------------------------------------------------------------------------------
checkChannel:
        LINK.W    A6,#0
        MOVE.L    A3,-(SP)
        MOVEA.L   8(A6),A3
        MOVE.L    A3,D0
        BNE.S     checkChannel.tryLength
        MOVEQ     #1,D0
        BRA.S     checkChannel.exit
checkChannel.tryLength:
        TST.W     sndQLength(A3)
        SEQ       D0
        NEG.B     D0                            ; D0 = 1: the length is 0
checkChannel.exit:
        MOVEA.L   -4(A6),A3
        UNLK      A6
        RTS
        DC.B      $8C,'checkChannel',0          ; the name of the routine, for a debugger
        DC.W      0                             ; no constants follow the name
