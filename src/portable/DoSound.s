; DoSound.s
; Step 3 of a request: the sound
; $01619C-$0161F4
;
; The start of GetPID.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; DoSound                                                                                   $01619C
;
; Step 3 of a request: the sound. The flag comes before the sound, because the interrupts are on
; while the sound plays.
;
; Name:  Apple, NotificationMgr.c:662
; In:    4(SP).L  the request (NMRec)
;        8(SP).L  the interrupt level before NMTASK
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/NotificationMgr/NotificationMgr.c:660-689 (a later version: it makes its own sound
;        channel with the volume of the system beep)
;---------------------------------------------------------------------------------------------------
DoSound:
        LINK.W    A6,#0
        MOVEM.L   A3-A4,-(SP)
        MOVEA.L   8(A6),A4
        MOVEA.L   nmSound(A4),A3                ; A3 = the 'snd ' resource, -1 or 0
        ORI.W     #nmfSoundDone,nmFlags(A4)
        MOVE.L    A3,D0
        BEQ.S     DoSound.done                  ; no sound
        MOVE.L    $C(A6),-(SP)
        JSR       spl(PC)
        CMPA.L    #-1,A3
        ADDQ.L    #4,SP
        BNE.S     DoSound.play
        MOVEQ     #3,D0                         ; -1: the system beep. _SysBeep does not use the duration
        MOVE.W    D0,-(SP)
        _SysBeep
        BRA.S     DoSound.done
DoSound.play:
        SUBQ.L    #2,SP                         ; space for the result
        MOVEQ     #0,D0                         ; no channel: the Sound Manager makes one
        MOVE.L    D0,-(SP)
        MOVE.L    A3,-(SP)
        MOVEQ     #0,D1                         ; FALSE: wait for the end of the sound
        MOVE.B    D1,-(SP)
        _SndPlay
        ADDQ.L    #2,SP                         ; the result is not used
DoSound.done:
        MOVEM.L   -8(A6),A3-A4
        UNLK      A6
        RTS
        DC.B      $80+7,'DoSound'               ; the name of the routine for MacsBug
        DC.W      0                             ; the size of the constants after the name
