; INITPMGRVARS.s
; Makes the variables of the Power Manager, and connects the interrupt of the power chip
; $000322-$000416
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; INITPMGRVARS                                                                              $000322
;
; Makes the variables of the Power Manager, and connects the interrupt of the power chip. It
; installs 2 VBL tasks: SNDWATCH switches the sound circuit off, and BATWATCH watches the battery.
; The user's times for sleep and disk come from the parameter RAM. If the parameter RAM has no such
; values, the routine writes the usual ones into it.
;
; Out:   PmgrBase  the variables, 158 bytes, with the names of PmgrRec
;        NTSC      the kind of screen, from $75 of the parameter RAM without bit 7
; Uses:  D0, A0-A2
; Apple: OS/PowerMgr/PowerMgr.a:618-678 (the same task in a later form)
;---------------------------------------------------------------------------------------------------
INITPMGRVARS:
        MOVE.L    #$9E,D0                       ; the bytes from SleepTime to the end of SwVBLTask
        _NewPtrSysClear
        MOVE.L    A0,PmgrBase
        MOVEA.L   A0,A2
        LEA       SleepQHdr(A2),A1              ; no routines to call at sleep
        JSR       InitQueue(PC)
        ST        TOdirtyFlag(A2)               ; BATWATCH must read the times again
        ; The last activity of the user and of the disk: tick 1.
        MOVEQ     #1,D0
        MOVE.L    D0,LastAct(A2)
        MOVE.L    D0,LastHd(A2)
        MOVE.B    #CPUSpeed16MHz,SaveSpeedo(A2) ; full speed, not idle
        LEA       BATINT(PC),A1
        MOVE.L    A1,vBatInt(A2)                ; the battery changed
        LEA       ENVINT(PC),A1
        MOVE.L    A1,vEnvInt(A2)                ; bit 2 of the interrupt cause
        ; The VBL task for the sound, each 10 seconds.
        LEA       SwVBLTask(A2),A0
        MOVE.W    #vType,vblType(A0)
        MOVE.W    #SndWFreq,vblCount(A0)        ; 600 ticks
        LEA       SNDWATCH(PC),A1
        MOVE.L    A1,vblAddr(A0)
        _VInstall
        ; The VBL task for the battery, each second.
        LEA       BatVBLTask(A2),A0
        MOVE.W    #vType,vblType(A0)
        MOVE.W    #BatFreq,vblCount(A0)         ; 60 ticks
        LEA       BATWATCH(PC),A1
        MOVE.L    A1,vblAddr(A0)
        _VInstall
        LEA       PMGRINT(PC),A0
        MOVE.L    A0,Lvl1DT+16                  ; CB1, the interrupt of the power chip
        ; A command to the power chip: do not ask the ADB devices for data by itself.
        LEA       -$10(SP),SP
        LEA       $C(SP),A0                     ; the block for _PMgrOp starts 12 bytes before its data
        MOVE.L    A0,8(SP)                      ; the address for a reply: this command has none
        MOVE.L    A0,4(SP)                      ; the address of the data
        CLR.L     (A0)
        CLR.W     2(SP)                         ; no data
        MOVE.W    #pMgrADBoff,(SP)
        MOVEA.L   SP,A0
        _PMgrOp
        ; Read the 16 bytes from $70 of the parameter RAM into the same block. A0 is still its
        ; address.
        MOVE.L    #$100070,D0
        _ReadXPRam
        MOVE.B    5(A0),NTSCcopy(A2)            ; $75: the kind of screen, with the color of the border in bit 7
        MOVE.B    NTSCcopy(A2),NTSC
        BCLR      #7,NTSC
        ; $70 = the time to sleep, $71 = the time to stop the disk, $72 = the battery warning, $73 =
        ; the lowest battery.
        ; If the 2 times are both 0, or the 2 battery values are both 0, all 4 bytes get their usual
        ; values.
        TST.W     (A0)
        BEQ.S     INITPMGRVARS.default          ; both times are 0
        TST.W     2(A0)
        BNE.S     INITPMGRVARS.haveTimes        ; the battery values are there: use all 4
INITPMGRVARS.default:
        MOVE.B    #DfltSlpTime,(A0)             ; 8 minutes, in units of 15 seconds
        MOVE.B    #DfltHDTime,1(A0)             ; 4 minutes
        MOVE.W    #$4E3E,2(A0)                  ; the battery warning at 5.90 V, the end at 5.74 V: 5.12 V + n / 100
        MOVE.L    #$40070,D0                    ; 4 bytes at $70
        _WriteXPRam
INITPMGRVARS.haveTimes:
        MOVE.B    (A0),(A2)                     ; SleepTime
        MOVE.B    1(A0),HDTime(A2)
        MOVE.W    2(A0),LowWarn(A2)             ; also Cutoff
        LEA       $10(SP),SP
        ; Ignore an interrupt that the power chip asked for before this time. Then enable its
        ; interrupt.
        MOVEA.L   VIA,A1
        MOVE.B    #$90,vIFR(A1)                 ; bit 4 = CB1
        MOVE.B    #$90,vIER(A1)
        RTS
