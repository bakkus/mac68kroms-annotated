; tickleModifier.s
; Sends a tickleCmd to a modifier, because its time is over
; $00F4AC-$00F4EA
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; tickleModifier                                                                            $00F4AC
;
; Sends a tickleCmd to a modifier, because its time is over. The command also goes through the stubs
; after it, unless the modifier changes it to a nullCmd.
;
; In:    4(SP).L  channel
;        8(SP).L  modifier stub
; Out:   none
; Uses:  D0-D2, A0, A1 and what a synthesizer or a modifier changes
;---------------------------------------------------------------------------------------------------
tickleModifier:
        LINK.W    A6,#-8
        MOVEM.L   A3-A4,-(SP)
        MOVEA.L   $C(A6),A4
        MOVEA.L   8(A6),A3
        MOVE.W    #tickleCmd,tkCmd(A6)          ; the parameters are not set
        MOVE.L    A4,-(SP)
        PEA       tkCmd(A6)
        MOVE.L    A3,-(SP)
        JSR       processCommandFrom(PC)
        MOVEM.L   -$10(A6),A3-A4
        UNLK      A6
        RTS
        DC.B      $8E,'tickleModifier',0        ; the name of the routine, for a debugger
        DC.W      0                             ; no constants follow the name
