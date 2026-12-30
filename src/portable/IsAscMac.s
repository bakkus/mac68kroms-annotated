; IsAscMac.s
; Asks _Gestalt if the machine has the sound chip (ASC)
; $00F026-$00F064
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; IsAscMac                                                                                  $00F026
;
; Asks _Gestalt if the machine has the sound chip (ASC). If _Gestalt does not know the selector, the
; answer is yes. No code of this ROM calls this routine.
;
; In:    none
; Out:   D0.L  not 0 = the machine has the sound chip
; Uses:  D0, A0, A1
;---------------------------------------------------------------------------------------------------
IsAscMac:
        LINK.W    A6,#-4
        MOVE.L    D7,-(SP)
        PEA       iaAnswer(A6)
        MOVE.L    #'hdwr',-(SP)                 ; the selector for the attributes of the hardware
        JSR       GestaltCall(PC)
        MOVE.W    D0,D7
        EXT.L     D7
        CMPI.L    #-$15AF,D7                    ; -5551: unknown selector
        BNE.S     IsAscMac.test
        MOVEQ     #1,D0                         ; yes
        BRA.S     IsAscMac.exit
IsAscMac.test:
        MOVEQ     #8,D0                         ; bit 3 of the answer: the sound chip
        AND.L     iaAnswer(A6),D0
IsAscMac.exit:
        MOVE.L    -8(A6),D7
        UNLK      A6
        RTS
        DC.B      $88,'IsAscMac',0              ; the name of the routine, for a debugger
        DC.W      0                             ; no constants follow the name
