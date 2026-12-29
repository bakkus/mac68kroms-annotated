; InitGlobalVars.s
; Gives the low-memory variables their initial values
; $000300-$0003F4
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitGlobalVars                                                                            $000300
;
; Gives the low-memory variables their initial values. StartInit1 filled them with $FF. This routine
; writes the addresses of the chips, clears each variable that must be 0, and sets some hooks.
;
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: OS/StartMgr/StartInit.a:2754-2868
;---------------------------------------------------------------------------------------------------
InitGlobalVars:
        MOVE.L    #$40800000,ROMBase            ; the 32-bit address of the ROM
        MOVEQ     #-1,D0
        MOVE.L    D0,SMGlobals                  ; no variables for the Sound Manager yet
        MOVE.L    #$50F18000,ASCBase            ; the sound chip on a board before revision 8
        BSR.W     REV8CHK                       ; which board?
        BNE.S     InitGlobalVars.oldBoard
        MOVE.L    #$50F14000,ASCBase            ; on a board of revision 8 or later
InitGlobalVars.oldBoard:
        MOVE.B    #$3F,ROM85                    ; the new ROMs, and the machine can switch off its power (HardwareEqu.a:1120)
        MOVE.W    #-$2400,HWCfgFlags            ; $DC00: this machine has SCSI (bit 15), the clock chip with 256 bytes (14), a 68881 (12), an MMU (11) and ADB (10)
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
        CLR.L     MBTicks                       ; the time of the last change of the button
        ; Font Manager and TextEdit.
        CLR.L     SysFontFam                    ; also SysFontSize
        CLR.L     WidthTabHandle
        CLR.W     TESysJust                     ; text starts at the left
        CLR.B     WordRedraw
        CLR.L     SynListHandle
        MOVE.W    MinusOne,FMExist
        JSR       InitCrsrVars(PC)
        MOVE.W    MinusOne,ChunkyDepth          ; -1: no pixel depth yet
        MOVE.L    MinusOne,CrsrPtr              ; no save area for the cursor
        MOVE.L    MinusOne,PortList             ; no list of GrafPorts
        CLR.W     SysVersion                    ; no patches from a System file
        BCLR      #0,AlarmState                 ; 0 = enable the flashes of the alarm, see GNEFilter. The comment in the 1994 source tells the opposite
        LEA       GNEFilter(PC),A0
        MOVE.L    A0,JGNEFilter                 ; GetNextEvent calls this filter for each event
        CLR.L     IAZNotify                     ; no routine to call when an application zone starts
        MOVE.W    #$FF7F,FlEvtMask              ; bit 7 clear: FlushEvents cannot remove a disk event
        ; White and black for the Color Manager: 3 words each, $FFFF and 0.
        MOVEQ     #-1,D0
        LEA       RGBWhite,A0
        MOVE.L    D0,(A0)+
        MOVE.W    D0,(A0)
        LEA       RGBBlack,A0
        CLR.L     (A0)+
        CLR.W     (A0)
        RTS
