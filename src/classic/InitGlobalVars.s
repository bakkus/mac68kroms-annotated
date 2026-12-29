; InitGlobalVars.s
; Gives the system variables their first values
; $000262-$00030C
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitGlobalVars                                                                            $000262
;
; Gives the system variables their first values, for the managers that start after it. StartInit1
; filled all of them with $FF. Thus this routine clears many of the variables that must be 0.
;
; Out:   none
; Uses:  D0-D2, A0-A2
; Apple: OS/StartMgr/StartInit.a:2766-2868 (later, with more variables)
;---------------------------------------------------------------------------------------------------
InitGlobalVars:
        MOVE.L    #$400000,ROMBase
        MOVE.B    #$7F,ROM85                    ; bit 7 clear: a ROM of 128 KB or more. The low byte stays $FF
        ; This call is in the place of the instruction of the SE that writes HWCfgFlags. The routine
        ; writes HWCfgFlags, and it also finds out if the machine is a Classic.
        JSR       eSetXOBox.L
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
        ; The vectors that each driver uses: JFetch, JStash and JIODone.
        LEA       FSIODneTbl(PC),A0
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
        BCLR      #0,AlarmState                 ; 0 = enable the flashes of the alarm, see GNEFilter. The comment in the 1994 source tells the opposite
        LEA       GNEFilter(PC),A0
        MOVE.L    A0,JGNEFilter                 ; GetNextEvent calls this filter for each event
        CLR.L     IAZNotify
        MOVE.W    #$FF7F,FlEvtMask              ; bit 7 clear: FlushEvents cannot remove a disk event
        RTS
