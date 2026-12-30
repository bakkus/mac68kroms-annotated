; ASYNCHCALLBACK.s
; The call-back routine of a channel that _SndPlay makes
; $00F85E-$00F8AA
;
; The start of CallPascal.s also tells about this file.
;
; FAULTS. ASYNCHCALLBACK has a fault.

;---------------------------------------------------------------------------------------------------
; ASYNCHCALLBACK                                                                            $00F85E
;
; The call-back routine of a channel that _SndPlay makes. An asynchronous _SndPlay of format 2 sends
; a callBackCmd after the sound. This routine then gives the resource its old lock state back. It
; marks the channel with sfPlayDone, but no code of this ROM reads that flag. The channel stays
; until SNDAPPDEAD releases it.
;
; In:    4(SP).L  the callBackCmd: param1 = the old state of the handle, param2 = the handle
;        8(SP).L  channel
; Out:   SoundActive  0
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
ASYNCHCALLBACK:
        LINK.W    A6,#0
        MOVEM.L   A3-A4,-(SP)
        MOVEA.L   $C(A6),A4                     ; channel
        MOVEA.L   8(A6),A3                      ; command
        MOVE.B    param1+1(A3),D0               ; the low byte
        EXT.W     D0
        EXT.L     D0
        MOVE.L    D0,-(SP)
        MOVE.L    param2(A3),-(SP)
        JSR       HSetState(PC)
        ORI.W     #sfPlayDone,sndFlags(A4)
        CLR.B     SoundActive                   ; .Sound uses this flag for its VBL task. The reason here is not known
        MOVEM.L   -8(A6),A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDQ.W    #8,SP                         ; remove the arguments
        JMP       (A0)
        DC.B      $8E,'ASYNCHCALLBACK',0        ; the name of the routine, for a debugger
        DC.W      0                             ; no constants follow the name
