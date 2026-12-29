; checkChannel.s
; Tests if a channel is usable: its address is not NIL, and its queue has a length
; $0055AC-$0055C8
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; checkChannel                                                                              $0055AC
;
; Tests if a channel is usable: its address is not NIL, and its queue has a length.
;
; In:    4(SP).L  channel
; Out:   D0.L  0 = good, 1 = not good
; Uses:  D0, D1, A0
;---------------------------------------------------------------------------------------------------
checkChannel:
        MOVEA.L   4(SP),A0
        MOVE.L    A0,D0
        BNE.S     checkChannel.tryLength
checkChannel.bad:
        MOVEQ     #1,D1
        BRA.S     checkChannel.exit
checkChannel.tryLength:
        TST.W     sndQLength(A0)
        BNE.S     checkChannel.good
        BRA.S     checkChannel.bad
checkChannel.good:
        CLR.B     D1
checkChannel.exit:
        MOVEQ     #0,D0
        MOVE.B    D1,D0
        RTS
