; tickleModifier.s
; Sends a tickleCmd to a modifier, because its time is over
; $005484-$0054AA
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; tickleModifier                                                                            $005484
;
; Sends a tickleCmd to a modifier, because its time is over. The command also goes through the stubs
; after it, unless the modifier changes it to a nullCmd.
;
; In:    4(SP).L  channel
;        8(SP).L  modifier stub
; Out:   none
; Uses:  D0, D1, A0, A1
;---------------------------------------------------------------------------------------------------
tickleModifier:
        LINK.W    A6,#-8
        MOVE.L    8(A6),D0                      ; channel
        MOVE.L    $C(A6),D1                     ; modifier stub
        MOVE.W    #tickleCmd,tkCmd(A6)          ; the parameters are not set
        MOVE.L    D1,-(SP)
        PEA       tkCmd(A6)
        MOVE.L    D0,-(SP)
        JSR       processCommandFrom(PC)
        LEA       $C(SP),SP
        UNLK      A6
        RTS
