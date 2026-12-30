; InitGlobalVars.s
; Gives the low-memory variables their initial values
; $000460-$000524
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitGlobalVars                                                                            $000460
;
; Gives the low-memory variables their initial values. StartInit1 filled them with $FF. This routine
; writes the addresses of the chips, clears each variable that must be 0, and sets some hooks.
;
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: OS/StartMgr/StartInit.a:2766-2868 (later, with more variables)
;---------------------------------------------------------------------------------------------------
InitGlobalVars:
        LEA       MYFIRSTPROC(PC),A0
        MOVE.L    A0,ROMBase
        MOVEQ     #-1,D0
        MOVE.L    D0,SMGlobals                  ; the Sound Manager is not started
        MOVE.L    #SndBase,ASCBase
        MOVE.B    #$7F,ROM85                    ; bit 7 = 0: a ROM of 128 KB or more. Bit 6 = 1: no power-off, but ShutPower first looks at the machine type (rom85Bits, HardwareEqu.a:773)
        MOVE.W    #hwCmSCSI+hwCmClock+hwCmADB+hwCmPwrMgr,HWCfgFlags
        MOVE.L    #$10001,OneOne                ; constants that other ROM code reads
        MOVEQ     #-1,D0
        MOVE.L    D0,MinusOne
        ; The addresses of the chips.
        BSR.W     InitSCCGlobals
        BSR.W     InitIWMGlobals
        BSR.W     InitVIAGlobals
        BSR.W     InitSCSIGlobals
        CLR.L     DSAlertTab                    ; no table of system alerts
        MOVE.W    MinusOne,FSFCBLen             ; -1: the file system is not initialized
        ; The 3 vectors of the Device Manager: JFetch, JStash and JIODone.
InitGlobalVars.1:
        LEA       FSIODneTbl-InitGlobalVars.1.L,A0
        LEA       InitGlobalVars.1(PC,A0.L),A0
        LEA       JFetch,A1
        MOVEQ     #2,D1                         ; 3 addresses
        BSR.W     JmpTblInit
        ; Flags and hooks, all off.
        CLR.B     DskVerify
        CLR.B     LoadTrap
        CLR.B     MmInOK                        ; "initial memory mgr checks ok?" (SysEqu.a:1350). No code of this ROM reads it
        CLR.W     SysEvtMask                    ; no events can go into the queue
        CLR.L     JKybdTask
        CLR.L     StkLowPt                      ; 0 stops the stack check in the vertical-retrace routine
        LEA       VBLQueue,A1
        JSR       InitQueue(PC)
        CLR.L     Ticks
        MOVE.B    #$80,MBState                  ; the mouse button is up
        CLR.L     MBTicks
        ; Font Manager and TextEdit.
        CLR.L     SysFontFam                    ; also SysFontSize
        CLR.L     WidthTabHandle
        CLR.W     TESysJust                     ; text starts at the left
        CLR.B     WordRedraw
        JSR       InitCrsrVars(PC)
        CLR.W     SysVersion                    ; no patches from a System file
        BCLR      #0,AlarmState                 ; 0 = enable the alarm, see NMGNEFILTER. The comment in the 1994 source tells the opposite
InitGlobalVars.2:
        LEA       NMGNEFILTER-InitGlobalVars.2.L,A0
        LEA       InitGlobalVars.2(PC,A0.L),A0
        MOVE.L    A0,JGNEFilter                 ; GetNextEvent calls this filter for each event
        CLR.L     IAZNotify
        MOVE.W    #$FF7F,FlEvtMask              ; bit 7 clear: FlushEvents cannot remove a disk event
        RTS
