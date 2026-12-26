; 000048-StartInit.s
; Start-up: chips, RAM, low memory, managers (Apple: OS/StartMgr/StartInit.a)
; $000048-$000666
;
; This module starts the Macintosh after the first tests of the hardware. It prepares the chips,
; examines the RAM, gives the low-memory variables their values, and starts the managers of the ROM.
; StartInit1, StartInit2 and BootRetry do this. They do not return: each one continues in the next
; one, and BootRetry continues in BootMe. The other routines of the file are their steps.
;
; FROM RESET TO THE BOOT BLOCKS. This is the order of the start, with the module of each step.
;
;     1. a reset goes to StartBoot, interrupts off          000000-Header.s
;     2. StartTest1: test the ROM, the chips and the        001BDE-SelfTest.s
;        first 1 KB of RAM, find the size of the RAM
;     3. StartInit1: prepare the chips, test more RAM,      this module
;        play the beep, fill low memory with $FF            0029EA-BootBeep.s (the beep)
;     4. SysErrInit: the exception vectors                  001284-StartErr.s
;     5. StartInit2: measure the speed of the processor     this module
;     6. BootRetry: variables, traps, heap, managers,       this module, 000666-BootSetup.s
;        interrupts on, ADB, test the other RAM,
;        drivers, cursor, gray screen
;     7. BootMe: call FindStartupDevice                     000666-BootSetup.s
;     8. FindStartupDevice: look for a startup disk,        000C8E-StartSearch.s
;        load the drivers of the SCSI disks,                00404C-SCSIBoot.s
;        read the boot blocks, show the happy Macintosh     001092-StartFail.s (the picture)
;     9. BootMe: execute the code in the boot blocks, open  000666-BootSetup.s
;        the System file, start the first application
;
; If a test of step 2, 3 or 6 finds an error, CritErr in 001092-StartFail.s shows the sad Macintosh,
; and the start stops. With a test connection, the Test Manager in 001BDE-SelfTest.s gets control.
;
; COLD START, WARM START, NEW TRY. BootRetry writes 'WLSC' into WarmStart when all RAM is good. If
; this value is there after a reset, it is a warm start. Then the RAM from $400 to the screen gets
; no RAM test, because this test erases all data. If BootMe cannot start from a disk, it comes back
; to BootRetry (step 6). All managers start again, but steps 1 to 5 do not occur again.
;
; THE RAM. This is the RAM when BootRetry goes to BootMe:
;
;     $000000               exception vectors, low-memory variables, trap tables
;     $001600               the system heap, and after it an empty application heap
;     MemTop / 2 - $400     SP. The stack goes down from here
;     MemTop / 2 - $270     A5, the end of the QuickDraw globals
;     MemTop / 2 - $200     the GrafPort of the start
;     MemTop / 2            A6, the address for the boot blocks
;     MemTop - $5900        BufPtr and ScrnBase: the screen, $5580 bytes
;     MemTop - $380         the save area for errors (001284-StartErr.s), 128 bytes
;     MemTop - $300         SoundBase: the sound buffer
;
; Before this, SP is $400 in StartInit1, and then $40000, or the end of a smaller RAM.
;
; LOW MEMORY. StartInit1 fills the variables with $FF, because -1 shows for many of them that they
; have no value. InitGlobalVars then clears each variable that must be 0, and sets some others.
;
; CHIPS. The VIA, the SCC, the disk chip and the SCSI chip have 2 routines each. One prepares the
; chip in StartInit1, for example InitVIA. The other one only writes the address of the chip into
; low memory, for example InitVIAGlobals. BootRetry calls it through InitGlobalVars.
;
; WHERE TO START. Read StartInit1, StartInit2 and BootRetry, and then BootMe in 000666-BootSetup.s.
; Read the small routines when one of these calls them.

;---------------------------------------------------------------------------------------------------
; StartInit1                                                                                $000048
;
; The first step after the test of the machine. It prepares the chips, examines the RAM that the
; first steps use, and plays the startup beep. Then it gives the low-memory variables an initial
; value. From here to BootMe the code does not return: each part continues in the next one.
;
; In:    A6.L  the top of RAM
;        SP    $0400
;        D7.L  0
; Out:   SP    the top of RAM or $40000: the lower address
;        continues at StartInit2
; Uses:  all
; Apple: OS/StartMgr/StartInit.a:1294-1319, 1421-1422, 1567
;---------------------------------------------------------------------------------------------------
StartInit1:
        ; Step 1: the chips.
        BSR.W     InitVIA
        BSR.W     InitSCC
        BSR.W     InitIWM
        BSR.W     InitSCSI
        BSR.W     WhichCPU                      ; D7.B = the type of processor
        ; Step 2: the top $5900 bytes of RAM. They hold the screen and the sound buffer. The beep
        ;         uses the sound buffer.
        MOVEA.L   A6,A1
        MOVEA.L   A6,A0
        SUBA.W    #$5900,A0
        JSR       RamTest(PC)                   ; returns only if the RAM is good
        MOVEQ     #$28,D0                       ; the length of the beep, in video frames
        BSR.W     BootBeep
        ; Step 3: the RAM from the stack to $40000 (256 KB). BootRetry examines the remaining RAM
        ;         after it enables the interrupts.
        MOVEA.L   SP,A0
        MOVEA.L   #$40000,A1
        CMPA.L    A1,A6
        BCC.S     StartInit1.1                  ; 256 KB or more
        MOVEA.L   A6,A1
StartInit1.1:
        ; A warm start does not examine this RAM, because the test erases all data in it.
        CMPI.L    #wmStConst,WarmStart
        BEQ.S     StartInit1.haveRAM            ; warm start: no test
        JSR       RamTest(PC)
StartInit1.haveRAM:
        MOVEA.L   A1,SP                         ; the stack moves to the top of the good RAM
        ; Step 4: fill the low-memory variables with $FF. The system heap starts at $1600.
        ; WarmStart is in this range. The stack keeps its value.
        MOVE.L    WarmStart,-(SP)
        LEA       MonkeyLives,A0                ; $0100, the first variable
        LEA       $1600,A1
        BSR.W     FillWithOnes
        MOVE.L    (SP)+,WarmStart
        MOVE.B    D7,CPUFlag                    ; 0 = 68000
        MOVE.L    A6,MemTop
        LEA       StartInit2(PC),A6             ; SysErrInit returns with JMP (A6)
        JMP       SysErrInit(PC)                ; sets the exception vectors

;---------------------------------------------------------------------------------------------------
; StartInit2                                                                                $0000B0
;
; Continues StartInit1 after SysErrInit sets the exception vectors. It measures the speed of the
; machine and looks for a test ROM. These steps occur only one time in a boot. The steps that can
; occur again are in BootRetry.
;
; In:    MemTop      the top of RAM
; Out:   continues at BootRetry
; Uses:  all
; Name:  ours
; Apple: OS/StartMgr/StartInit.a:1607-1609
;---------------------------------------------------------------------------------------------------
StartInit2:
        BSR.W     SetUpTimeK
        BSR.W     VIATimerEnables               ; the VIA interrupts for the clock and the vertical retrace
        ; StartTest1 looks for a test ROM at $F80000, before it examines the hardware. This hook is
        ; at $F80080: the hardware is good at this point.
        MOVEM.L   $F80080,D0/A0                 ; D0 = the signature, A0 = the code of the test ROM
        CMPI.L    #$55AAAA55,D0
        BNE.S     StartInit2.noTestROM          ; no test ROM
        LEA       BootRetry(PC),A1              ; the test ROM can continue the boot at A1. It must set BufPtr
        JMP       (A0)
StartInit2.noTestROM:
        BSR.W     InitHiMemGlobals              ; falls into BootRetry

;---------------------------------------------------------------------------------------------------
; BootRetry                                                                                 $0000D2
;
; Starts all managers of the ROM, draws the gray screen and goes to BootMe, which looks for a
; startup disk. BootMe comes back here after an unsatisfactory boot. Thus this code gives all
; managers a new start. It keeps the variables of StartInit1 and StartInit2.
;
; In:    MemTop      the top of RAM
;        BufPtr      the top of the RAM for programs
;        WarmStart   'WLSC' = do not examine the RAM
; Out:   continues at BootMe
;        SP    the middle of RAM, less $400
;        A5    SP + $190, the end of the QuickDraw globals
;        A6    SP + $400, the address for the boot blocks
; Uses:  all
; Apple: OS/StartMgr/StartInit.a:1628-1875
;---------------------------------------------------------------------------------------------------
BootRetry:
        ; Step 1, without interrupts: the variables, the vectors, the traps and the heap.
        MOVE.W    #$2700,SR
        BSR.W     InitGlobalVars
        BSR.W     InitXVectTables
        BSR.W     InitDispatcher
        BSR.W     GetPRAM                       ; the times for the keys and the mouse button
        BSR.W     InitMemMgr
        BSR.W     SetUpSysAppZone
        BSR.W     InitSwitcherTable
        BSR.W     InitRSRCMgr
        BSR.W     InitTimerMgr                  ; Time Manager
        BSR.W     InitADBVars                   ; makes the ADB variables for InitADB below
        MOVE.W    #$2000,SR                     ; interrupts on
        ; Step 2: the Apple Desktop Bus and the screen.
        JSR       InitADB(PC)
        BSR.W     InitVidGlobals
        ; Step 3: the remaining RAM, only at a cold start. The test erases all data in it.
        MOVEA.L   SP,A0                         ; the stack is at the top of the RAM that StartInit1 examined
        MOVEA.L   BufPtr,A1
        MOVEA.L   MemTop,A6                     ; RamTest gets MemTop in A6
        CMPI.L    #wmStConst,WarmStart
        BEQ.S     BootRetry.RAMGood             ; warm start, or BootMe came back: no test
        JSR       RamTest(PC)
        ; Step 4: the stack moves to the middle of RAM. The heap below it gets more space.
BootRetry.RAMGood:
        BSR.W     CompBootStack
        MOVEA.L   A0,SP
        SUBA.W    #$2000,A0
        _SetApplLimit                           ; the heap must stay $2000 bytes below the stack
        ; Step 5: the drives, SCSI, the drivers and the cursor.
        LEA       DrvQHdr,A1                    ; an empty list of drives
        JSR       InitQueue(PC)
        JSR       InitSCSIMgr.L
        BSR.W     InitIOMgr
        BSR.W     InitCrsrMgr
        ; Step 6: SetApplBase adds $4000 bytes to the system heap, less its last block. It puts an
        ;         empty application heap after that.
        MOVEA.L   SysZone,A0
        MOVEA.L   bkLim(A0),A0                  ; the end of the system heap
        ADDA.W    #$4000,A0
        _SetApplBase
        MOVE.L    SysZone,TheZone               ; the system heap continues to be the current one
        ; Step 7: the $400 bytes above the stack are for QuickDraw and its GrafPort. The boot blocks
        ;         come after them.
        LEA       $400(SP),A6
        LEA       $190(SP),A5
        BSR.W     DrawBeepScreen
        ; From here the RAM is good. The next start is a warm start.
        MOVE.L    #wmStConst,WarmStart
        BRA.W     BootMe

;---------------------------------------------------------------------------------------------------
; JmpTblInit                                                                                $00016E
;
; Fills a table of addresses in RAM from a table of 16-bit offsets in ROM. Each offset is the
; distance from the start of the ROM table. JMPTBL2 is an entry to continue with more offsets from
; the same base. This ROM does not use it.
;
; In:    A0.L  the table of offsets in ROM
;        A1.L  the table in RAM, 4 bytes for each address
;        D1.W  the number of addresses, less 1
; Out:   A0.L  the end of the offsets
;        A1.L  the end of the addresses
; Uses:  D0-D2, A0, A1
; Apple: OS/StartMgr/StartInit.a:2269-2275
;---------------------------------------------------------------------------------------------------
JmpTblInit:
        MOVE.L    A0,D0                         ; the base
JMPTBL2:
        MOVEQ     #0,D2                         ; the offset is unsigned: 0 to $FFFF
        MOVE.W    (A0)+,D2
        ADD.L     D0,D2
        MOVE.L    D2,(A1)+
        DBF       D1,JMPTBL2
        RTS

;---------------------------------------------------------------------------------------------------
; FillWithOnes                                                                              $00017E
;
; Fills memory with $FF. StartInit1 uses it for the low-memory variables. In many of these
; variables, -1 shows that they have no value.
;
; In:    A0.L  the start
;        A1.L  the end. The length is a number of longs, and not 0
; Out:   A0.L  the end
; Uses:  D0, D1, A0
; Apple: OS/StartMgr/StartInit.a:2293-2298 (the same task with a different loop)
;---------------------------------------------------------------------------------------------------
FillWithOnes:
        MOVE.L    A1,D0
        SUB.L     A0,D0
        LSR.L     #2,D0                         ; the number of longs
        MOVEQ     #-1,D1
FillWithOnes.fill:
        MOVE.L    D1,(A0)+
        SUBQ.L    #1,D0
        BNE.S     FillWithOnes.fill
        RTS

;---------------------------------------------------------------------------------------------------
; CompBootStack                                                                             $00018E
;
; Gives the address of the stack during the boot: the middle of RAM, less $400 bytes.
;
; Out:   A0.L  the address for SP
; Uses:  D0, A0
; Apple: OS/StartMgr/StartInit.a:2314-2322 (the same task with a different calculation)
;---------------------------------------------------------------------------------------------------
CompBootStack:
        MOVE.L    MemTop,D0
        LSR.L     #1,D0
        MOVEA.L   D0,A0
        SUBA.W    #$400,A0                      ; space for QuickDraw and the GrafPort of BootRetry
        RTS

;---------------------------------------------------------------------------------------------------
; SetUpSysAppZone                                                                           $00019C
;
; Makes the first heap. During the boot it is the system heap and also the application heap. The
; Memory Manager can expand only the application heap. Thus this method lets the system heap expand
; while the drivers load.
;
; Out:   none
; Uses:  D0, A0
; Apple: OS/StartMgr/StartInit.a:2406-2451
;---------------------------------------------------------------------------------------------------
SetUpSysAppZone:
        LEA       SetUpSysAppZone.zoneParams(PC),A0
        _InitZone                               ; also sets TheZone
        MOVE.L    TheZone,SysZone
        MOVE.L    SysZone,RAMBase
        ; The application heap is the same heap. HeapEnd must agree with ApplZone.
        MOVEA.L   SysZone,A0
        MOVE.L    A0,ApplZone
        MOVEA.L   bkLim(A0),A0                  ; the end of the heap
        MOVE.L    A0,HeapEnd
        ; The heap must stay below the current stack and below the next stack, which BootRetry
        ; makes. Use the lower address.
        BSR.S     CompBootStack
        CMPA.L    SP,A0
        BLS.S     SetUpSysAppZone.haveStack     ; the next stack is lower
        MOVEA.L   SP,A0
SetUpSysAppZone.haveStack:
        SUBA.W    #$2000,A0                     ; the maximum length of the stack
        _SetApplLimit
        RTS
        ; The parameters for InitZone: the start of the heap, its end before it expands, the number
        ; of master pointers in a block, and the routine to call when the heap is full (none).
SetUpSysAppZone.zoneParams:
        DC.W      0,$1600,0,$2E00,64,0,0

;---------------------------------------------------------------------------------------------------
; DrawBeepScreen                                                                            $0001DA
;
; Draws the gray screen with its black corners, and the arrow. It draws the corners first, with a
; border of 3 pixels around the screen rectangle. Only the corners of this border are on the screen.
; The gray area does not touch them. Apple's source says that the corners thus do not flicker.
;
; In:    A5.L  the end of free memory for the QuickDraw globals
;        A6.L  $200 bytes above free memory for a GrafPort
; Out:   none
; Uses:  D0-D2, A0-A2
; Apple: OS/StartMgr/StartInit.a:3467-3516
;---------------------------------------------------------------------------------------------------
DrawBeepScreen:
        PEA       -4(A5)
        _InitGraf
        PEA       MyPortA6(A6)                  ; the GrafPort of the boot
        _OpenPort
        MOVEA.L   GrafGlobals(A5),A2            ; A2 = the QuickDraw globals
        PEA       arrow(A2)
        _SetCursor
        LEA       screenBits+bounds(A2),A0
        MOVE.L    A0,-(SP)                      ; for FillRoundRect at the end
        LEA       TempRect,A1
        MOVE.L    A1,-(SP)                      ; for FrameRoundRect
        MOVE.L    A1,-(SP)                      ; for InsetRect
        MOVE.L    (A0)+,(A1)+                   ; TempRect = the screen
        MOVE.L    (A0),(A1)
        MOVE.L    #$FFFDFFFD,-(SP)              ; -3 and -3: 3 pixels larger on each side
        _InsetRect
        MOVE.L    #$30003,-(SP)
        _PenSize
        MOVE.L    #$160016,-(SP)                ; the size of the corners: 16 + 2 * 3 pixels
        _FrameRoundRect                         ; the black corners
        _PenNormal
        MOVE.L    #$100010,-(SP)                ; corners of 16 pixels
        PEA       gray(A2)
        _FillRoundRect                          ; the rectangle is on the stack from $0001F2
        RTS

;---------------------------------------------------------------------------------------------------
; InitADBVars                                                                               $000228
;
; Makes the block of variables for the ADB Manager, and puts the interrupt routine of the manager in
; the level-1 table. The shift register of the VIA receives the ADB bytes. Its interrupt tells the
; manager about each byte.
;
; Out:   ADBBase     the block: 370 bytes, all zero, in the system heap
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
InitADBVars:
        MOVE.W    #$172,D0
        _NewPtrSysClear
        MOVE.L    A0,ADBBase
        LEA       FDBShiftInt(PC),A0
        MOVE.L    A0,Lvl1DT+8                   ; the entry for the VIA shift register
        RTS

;---------------------------------------------------------------------------------------------------
; InitHiMemGlobals                                                                          $00023C
;
; Divides the top of RAM. The sound buffer has the last $300 bytes, and the $5600 bytes below it are
; for the screen. BufPtr points below the screen, to the end of the memory for programs. BootRetry
; does not call this routine. Thus a test ROM can set a different BufPtr.
;
; In:    MemTop      the top of RAM
; Out:   BufPtr      MemTop - $5900
;        SoundBase   MemTop - $300
;        PWMBuf1, PWMBuf2  MemTop - $2FF
; Uses:  A0
; Apple: OS/StartMgr/StartInit.a:2736-2751 (only the purpose is the same)
;---------------------------------------------------------------------------------------------------
InitHiMemGlobals:
        MOVE.W    #-1,PWMValue                  ; no disk speed is set
        MOVEA.L   MemTop,A0
        ; The sound buffer contains words. The even bytes are the sound. The odd bytes are for the
        ; signal that controls the motor speed of a 400 KB disk drive (PWM). The routine is that of
        ; the SE. In a Classic the odd bytes control the brightness of the screen (03E000-Screen.s).
        SUBA.W    #$2FF,A0
        MOVE.L    A0,PWMBuf1
        MOVE.L    A0,PWMBuf2                    ; there is only one buffer: the pointers are equal
        SUBQ.W    #1,A0                         ; back to the first even byte
        MOVE.L    A0,SoundBase
        SUBA.W    #$5600,A0
        MOVE.L    A0,BufPtr
        RTS

;---------------------------------------------------------------------------------------------------
; InitGlobalVars                                                                            $000262
;
; Gives the system variables their first values, for the managers that start after it. StartInit1
; filled all of them with $FF. Thus this routine clears each variable that must be 0.
;
; Out:   none
; Uses:  D0-D2, A0-A2
; Apple: OS/StartMgr/StartInit.a:2766-2868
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
SWITCHGOODIES:
; The list for Switcher. Switcher runs more than one application, and it keeps a copy of these
; variables for each of them. Each entry has an address and a length. InitSwitcherTable copies the
; list to RAM.
        DC.W      $0400,$0400                   ; the table of the OS traps
        DC.W      $0E00,$0800                   ; the table of the Toolbox traps
        DC.W      $0B80,$0080                   ; Toolbox variables
        DC.W      $0376,2                       ; HFSFlags
        DC.W      $0384,2                       ; DefVRefNum
        DC.W      $0352,4                       ; DefVCBPtr
        DC.W      $02F8,2                       ; ScrDmpEnb
        DC.W      $0398,4                       ; CurDirStore
        DC.W      $0D54,4                       ; MBProcHndl
        DC.W      0,0,0                         ; the table of working directories. InitFS writes this entry
        DC.W      0,0,4                         ; the search path of the file system (PMSP). InitFS writes this entry
        DC.W      0,0                           ; the end
WDCBSWOS:
        DC.W      36                            ; the offset of the entry for the working directories
PMSPSWOS:
        DC.W      42                            ; the offset of the entry for the PMSP

;---------------------------------------------------------------------------------------------------
; InitSwitcherTable                                                                         $000344
;
; Copies the list for Switcher to the system heap. The list must be in RAM, because InitFS adds
; entries to it.
;
; Out:   SwitcherTPtr  the list
; Uses:  D0, A0, A1
; Apple: OS/StartMgr/StartInit.a:3063-3072
;---------------------------------------------------------------------------------------------------
InitSwitcherTable:
        MOVEQ     #$34,D0                       ; the length of the list
        _NewPtrSysClear
        MOVEA.L   A0,A1
        LEA       SWITCHGOODIES(PC),A0
        MOVEQ     #$34,D0
        _BlockMove
        MOVE.L    A1,SwitcherTPtr
        RTS

;---------------------------------------------------------------------------------------------------
; GetPRAM                                                                                   $000358
;
; Reads the parameter RAM of the clock chip, and gets the times for the keys, the mouse button and
; the caret from it. Each time has 4 bits.
;
; Out:   KeyRepThresh  the time between repeats of a key, in ticks
;        KeyThresh     the time before the first repeat, in ticks
;        CaretTime     the time between flashes of the caret, in ticks
;        DoubleTime    the maximum time for a double click, in ticks
; Uses:  D0, D1
; Apple: OS/StartMgr/StartInit.a:2633-2665
;---------------------------------------------------------------------------------------------------
GetPRAM:
        _InitUtil                               ; copies the parameter RAM to low memory
        MOVEQ     #0,D1
        MOVE.B    SPKbd,D1                      ; high 4 bits = the delay, low 4 bits = the rate
        MOVEQ     #$F,D0
        AND.W     D1,D0
        BNE.S     GetPRAM.haveRate
        MOVEQ     #$48,D0                       ; rate 0: 144 ticks, very slow
GetPRAM.haveRate:
        ADD.W     D0,D0                         ; the unit is 2 ticks
        MOVE.W    D0,KeyRepThresh
        LSR.W     #4,D1
        BNE.S     GetPRAM.haveDelay
        MOVE.W    #$1FFF,D1                     ; delay 0: 9 minutes, thus almost never
GetPRAM.haveDelay:
        LSL.W     #2,D1                         ; the unit is 4 ticks
        MOVE.W    D1,KeyThresh
        MOVE.B    SPClikCaret,D1                ; high 4 bits = double click, low 4 bits = caret
        MOVEQ     #$F,D0
        AND.B     D1,D0
        LSL.B     #2,D0                         ; the unit is 4 ticks
        MOVE.L    D0,CaretTime
        LSR.B     #2,D1                         ; the high 4 bits, times 4, in one shift
        MOVEQ     #$3C,D0
        AND.B     D1,D0
        MOVE.L    D0,DoubleTime
        RTS

;---------------------------------------------------------------------------------------------------
; InitXVectTables                                                                           $000396
;
; Fills the tables for the interrupts. The VIA has level 1 and the serial chip (SCC) has level 2.
; Each level has a table with a routine for each source. First the code fills all entries with an
; RTS. Thus an interrupt without a routine has no effect.
;
; Out:   none
; Uses:  D0, A0-A2
;---------------------------------------------------------------------------------------------------
InitXVectTables:
        LEA       Lvl1DT,A0
        LEA       LVL1RTS(PC),A1
        MOVEA.L   A0,A2
        MOVEQ     #$F,D0                        ; 8 entries for level 1, then 8 for level 2
InitXVectTables.fill:
        MOVE.L    A1,(A0)+
        DBF       D0,InitXVectTables.fill
        ; Level 1: the clock and the vertical retrace. InitADBVars adds the ADB Manager.
        LEA       OneSecInt(PC),A0
        MOVE.L    A0,(A2)+                      ; entry 0: one time each second, VIA CA2
        LEA       VBLInt(PC),A0
        MOVE.L    A0,(A2)                       ; entry 1: the vertical retrace, VIA CA1
        ; Level 2: a change of an input signal of the SCC.
        LEA       Lvl2DT+4,A2                   ; entry 1: channel B
        LEA       ExtBInt(PC),A0
        MOVE.L    A0,(A2)
        LEA       ExtAInt(PC),A0
        MOVE.L    A0,$10(A2)                    ; entry 5: channel A
        ; ExtAInt and ExtBInt use one more table, with 4 entries.
        LEA       ExtStsDT,A2
        LEA       LVL1RTS(PC),A0
        MOVE.L    A0,(A2)+
        MOVE.L    A0,(A2)+
        MOVE.L    A0,(A2)+
        MOVE.L    A0,(A2)
        ; The vectors of the processor.
        LEA       AutoInt1,A2
        LEA       IntHnd(PC),A0
        MOVE.L    A0,(A2)+
        LEA       LVL2INT(PC),A0
        MOVE.L    A0,(A2)+
        LEA       SPURIOUS(PC),A0               ; only an RTE
        MOVE.L    A0,(A2)                       ; level 3
        RTS

;---------------------------------------------------------------------------------------------------
; WhichCPU                                                                                  $0003EE
;
; Finds the type of the processor. It tries an instruction that only a 68020 or a newer processor
; has. On the other processors this causes an illegal-instruction exception, and CPUProbeTrap
; continues. CPUProbeTrap looks at the exception frame: the frame of a 68010 is one word longer.
;
; In:    SR    supervisor state
; Out:   D7.B  0 = 68000, 1 = 68010, 2 = 68020 or newer
; Uses:  D0, D1, D7, A0, A1
; Apple: OS/StartMgr/StartInit.a:1994-2005 (the same task with a different method)
;---------------------------------------------------------------------------------------------------
WhichCPU:
        LEA       $0010,A1                      ; the vector for an illegal instruction
        MOVE.L    (A1),-(SP)                    ; keep the initial vector
        LEA       CPUProbeTrap(PC),A0
        MOVE.L    A0,(A1)
        MOVEA.L   SP,A0                         ; CPUProbeTrap goes back to this stack
        ; The frame of a 68000 ends at this word. The zero makes sure that CPUProbeTrap does not
        ; find $0010 there.
        CLR.W     -(SP)
        MOVEQ     #2,D1
        MOVEQ     #1,D0                         ; the bit that enables the cache of a 68020
        MOVEC     D0,CACR                       ; 68000 and 68010: exception, to CPUProbeTrap
        BRA.S     WhichCPUExit                  ; no exception: 68020 or newer

;---------------------------------------------------------------------------------------------------
; CPUProbeTrap                                                                              $000408
;
; The exception routine of WhichCPU. It does not use RTE. It discards the exception frame and
; returns to the caller of WhichCPU.
;
; In:    A0.L  the stack of WhichCPU, with the initial vector on it
;        A1.L  $10, the address of the vector
; Out:   D7.B  0 = 68000, 1 = 68010
; Uses:  D1, D7
; Name:  ours
;---------------------------------------------------------------------------------------------------
CPUProbeTrap:
        MOVEQ     #1,D1
        ; The frame of a 68000 is SR and PC, 6 bytes. A 68010 also puts the offset of the vector on
        ; the stack, $0010, at 6(SP).
        CMPI.W    #$10,6(SP)
        BEQ.S     WhichCPUExit                  ; 68010
        MOVEQ     #0,D1
WhichCPUExit:
        MOVEA.L   A0,SP                         ; discards the exception frame
        MOVE.L    (SP)+,(A1)                    ; the initial vector
        MOVE.B    D1,D7
        RTS

;---------------------------------------------------------------------------------------------------
; SetUpTimeK                                                                                $00041C
;
; Measures the speed of the processor. It counts how many times a small loop operates in one
; millisecond. An interrupt from timer 2 of the VIA stops the loop. The drivers use the results to
; wait. The first loop is empty. The other loop reads the SCC.
;
; In:    SR    supervisor state. The VIA has no other interrupt enabled
; Out:   TimeDBRA    the count of an empty DBF loop in 1 ms, 785 on an SE (see LAPTimes)
;        TimeSCCDB   the count of a loop with an SCC read in 1 ms
; Uses:  D0, D1, A0, A1
; Apple: OS/StartMgr/StartInit.a:2050-2140 (the same method with a table of loops)
;---------------------------------------------------------------------------------------------------
SetUpTimeK:
        MOVE.W    SR,-(SP)
        MOVE.L    AutoInt1,-(SP)                ; TimeSCCDBDone puts the vector and SR back
        MOVEA.L   #VBase,A1
        ; Timer 2 counts clock pulses. The $FF in the high byte makes sure that it does not
        ; interrupt too early.
        BCLR      #5,vACR(A1)
        MOVE.B    #$FF,vT2CH(A1)
        MOVE.B    #$A0,vIER(A1)                 ; enable the interrupt of timer 2
        ANDI.W    #$F8FF,SR
        MOVE.L    SP,D1                         ; the interrupt routines go back to this stack
        LEA       TimeDBRADone(PC),A0
        MOVE.L    A0,AutoInt1
        MOVEQ     #-1,D0                        ; the counter starts at $FFFF
        ; This branch goes to a branch that comes back to the next line. It has no function in this
        ; ROM. The Mac II has the same bytes at $00058E. On its 68020, the 2 branches put the long
        ; after the loop into the cache of the processor, but not the loop. The Classic II ($000836)
        ; does not have them. It first operates the loop with a count of 2, for the cache
        ; (StartInit.a:2123 of 1994). This branch possibly has the same purpose.
        BRA.S     SetUpTimeK.begin
SetUpTimeK.time:
        MOVE.B    #$F,vT2C(A1)                  ; $030F = 783 clock pulses of the VIA = 1 ms
        MOVE.B    #3,vT2CH(A1)                  ; starts the timer
        ; The interrupt stops this loop, with the count in D0.
SetUpTimeK.count:
        DBF       D0,SetUpTimeK.count
        BRA.S     TimeDBRADone                  ; only a very fast processor gets here
SetUpTimeK.begin:
        BRA.S     SetUpTimeK.time

;---------------------------------------------------------------------------------------------------
; TimeDBRADone                                                                              $000460
;
; The interrupt routine for the first loop of SetUpTimeK. It keeps the count, and starts the loop
; that reads the SCC. It does not use RTE: it discards the exception frame and continues the work of
; SetUpTimeK.
;
; In:    D0.W  $FFFF less the count
;        D1.L  the stack of SetUpTimeK
;        A1.L  the VIA
; Out:   continues at TimeSCCDBDone
; Uses:  D0, A0
; Name:  ours
;---------------------------------------------------------------------------------------------------
TimeDBRADone:
        TST.B     vT2C(A1)                      ; the read clears the interrupt
        NOT.W     D0                            ; the count
        MOVE.W    D0,TimeDBRA
        MOVEA.L   D1,SP                         ; discards the exception frame
        ANDI.W    #$F8FF,SR
        LEA       TimeSCCDBDone(PC),A0
        MOVE.L    A0,AutoInt1
        MOVEA.L   #SCCRBase,A0
        MOVEQ     #-1,D0
        BRA.S     TimeDBRADone.begin
TimeDBRADone.time:
        MOVE.B    #$F,vT2C(A1)                  ; 1 ms again
        MOVE.B    #3,vT2CH(A1)
TimeDBRADone.count:
        BTST      #0,(A0)                       ; a read of the SCC
        DBF       D0,TimeDBRADone.count
        BRA.S     TimeSCCDBDone
TimeDBRADone.begin:
        BRA.S     TimeDBRADone.time

;---------------------------------------------------------------------------------------------------
; TimeSCCDBDone                                                                             $00049A
;
; The interrupt routine for the loop that reads the SCC. It keeps the count, puts the vector and SR
; back, and returns to the caller of SetUpTimeK.
;
; In:    D0.W  $FFFF less the count
;        D1.L  the stack of SetUpTimeK
;        A1.L  the VIA
; Out:   none
; Uses:  D0
; Name:  ours
;---------------------------------------------------------------------------------------------------
TimeSCCDBDone:
        TST.B     vT2C(A1)                      ; the read clears the interrupt
        NOT.W     D0
        MOVE.W    D0,TimeSCCDB
        MOVEA.L   D1,SP                         ; discards the exception frame
        MOVE.B    #$20,vIER(A1)                 ; disable the interrupt of timer 2
        MOVE.L    (SP)+,AutoInt1
        MOVE.W    (SP)+,SR
        RTS

;---------------------------------------------------------------------------------------------------
; InitSCSIGlobals                                                                           $0004B4
;
; Puts the addresses of the SCSI chip into low memory. SCSIBase is for the registers. SCSIDMA and
; SCSIHsk are for the data: a read or a write there also tells the chip that it can send the next
; byte.
;
; Out:   SCSIBase, SCSIDMA, SCSIHsk
; Uses:  none
;---------------------------------------------------------------------------------------------------
InitSCSIGlobals:
        MOVE.L    #SCSIRd,SCSIBase
        MOVE.L    #$5FF200,SCSIDMA              ; SCSIRd + $200
        MOVE.L    #$5FF200,SCSIHsk              ; one address for all transfers
        RTS

;---------------------------------------------------------------------------------------------------
; InitSCSI                                                                                  $0004CE
;
; Clears the control registers of the SCSI chip. After this the chip does not drive the SCSI signals
; and does not interrupt.
;
; Out:   none
; Uses:  A0
;---------------------------------------------------------------------------------------------------
InitSCSI:
        LEA       SCSIWr,A0
        CLR.B     sICR(A0)                      ; drive no signal
        CLR.B     sMR(A0)                       ; no DMA, no arbitration
        CLR.B     sTCR(A0)                      ; no SCSI phase
        CLR.B     sSER(A0)                      ; ignore all SCSI addresses
        RTS

;---------------------------------------------------------------------------------------------------
; InitIWMGlobals                                                                            $0004E6
;
; Puts the address of the floppy disk chip into low memory. This is a SWIM, which
; starts as an IWM.
;
; Out:   IWM   the address
; Uses:  none
;
;---------------------------------------------------------------------------------------------------
InitIWMGlobals:
        MOVE.L    #$DFE1FF,IWM
        RTS

;---------------------------------------------------------------------------------------------------
; InitIWM                                                                                   $0004F0
;
; Sets the mode of the floppy disk chip, a SWIM that operates as an IWM. An access to one of its
; addresses sets or clears one of its control signals. The chip accepts a new mode only when no
; drive is on: if a drive is on, the same write goes to the data register. Thus the routine waits,
; and then writes the mode again and again until it reads the same value back. If the timer of the
; chip is active, a drive stays on for 0.5 seconds after the motor signal goes off. The routine has
; no time limit: if the chip is bad, the boot stops here.
;
; Out:   none
; Uses:  D0, D2, A0
; Apple: OS/StartMgr/StartInit.a:4202-4222
; Doc:   IWM Specification, rev. 19, pages 13 to 15 (registers, mode, status)
;---------------------------------------------------------------------------------------------------
InitIWM:
        MOVEA.L   #$DFE1FF,A0
        MOVEQ     #IWMInitMode,D0               ; the clock of 15.7 MHz divided by 8, no motor timer, asynchronous, latch
InitIWM.wait:
        TST.B     mtrOff(A0)                    ; the motor off
        TST.B     q6H(A0)                       ; the next read gets the status
        MOVE.B    q7L(A0),D2                    ; the status, with the mode in the low 5 bits
        BTST      #5,D2
        BNE.S     InitIWM.wait                  ; a drive is on: wait
        AND.B     D0,D2
        CMP.B     D0,D2
        BEQ.S     InitIWM.ready                 ; the mode is correct
        MOVE.B    D0,q7H(A0)                    ; write the mode
        TST.B     q7L(A0)
        BRA.S     InitIWM.wait
InitIWM.ready:
        TST.B     q6L(A0)                       ; back to the read mode
        RTS

;---------------------------------------------------------------------------------------------------
; InitVIAGlobals                                                                            $000520
;
; Puts the address of the VIA into low memory.
;
; Out:   VIA   the address
; Uses:  none
;---------------------------------------------------------------------------------------------------
InitVIAGlobals:
        MOVE.L    #VBase,VIA
        RTS

;---------------------------------------------------------------------------------------------------
; InitVIA                                                                                   $00052A
;
; Gives the VIA its first port values and stops all its interrupts. The VIA controls the sound, the
; screen buffer, the clock chip, ADB, and the line SEL of the disk drives. In an SE it also selects
; the internal drive. The routine writes each value before the direction. Thus a pin has the correct
; value when it becomes an output.
;
; Out:   none
; Uses:  A0
;---------------------------------------------------------------------------------------------------
InitVIA:
        MOVEA.L   #VBase,A0
        ; Port A, $69: sound volume 1, the usual screen buffer. In a Classic, PA4 = 0 is 'screen
        ; on' for the driver .Screen (03E000-Screen.s). In an SE it selects the top internal drive.
        ; The Classic has only one internal drive.
        MOVE.B    #$69,vBufA(A0)
        MOVE.B    #$7F,vDIRA(A0)                ; only bit 7 is an input: the request from the SCC
        ; Port B, $C7: sound off, SCSI interrupt off, the clock chip not selected.
        MOVE.B    #$C7,(A0)
        MOVE.B    #$C7,vDIRB(A0)                ; the ADB pins, bits 5 to 3, are inputs
        MOVE.B    #$7F,vIER(A0)                 ; bit 7 clear: disable the 7 interrupts
        RTS

;---------------------------------------------------------------------------------------------------
; VIATimerEnables                                                                           $00054E
;
; Enables the interrupts of the clock and of the vertical retrace. The processor does not accept
; them before BootRetry changes SR.
;
; Out:   none
; Uses:  A0
;---------------------------------------------------------------------------------------------------
VIATimerEnables:
        MOVEA.L   #VBase,A0
        ANDI.B    #$F0,vPCR(A0)                 ; CA1 and CA2 interrupt when the signal falls
        MOVE.B    #$83,vIER(A0)                 ; CA2: the clock, CA1: the vertical retrace
        RTS

;---------------------------------------------------------------------------------------------------
; InitSCCGlobals                                                                            $000562
;
; Puts the addresses of the serial chip (SCC) into low memory. The chip has different addresses for
; reads and for writes.
;
; Out:   SCCWr, SCCRd
;        PollProc   0 = no routine gets the serial data while a disk driver stops the interrupts
; Uses:  none
;---------------------------------------------------------------------------------------------------
InitSCCGlobals:
        MOVE.L    #SCCWBase,SCCWr
        MOVE.L    #SCCRBase,SCCRd
        CLR.L     PollProc
        RTS
SCCInitTable:
; The values for the SCC: the number of a write register, then its value. First channel B.
        DC.B      9,$40                         ; reset channel B
        DC.B      4,$4C                         ; clock / 16, 2 stop bits, no parity
        DC.B      2,0                           ; interrupt vector 0
        DC.B      3,$C0                         ; 8 bits of data, the receiver is off
        DC.B      15,$08                        ; interrupt when the DCD input changes
        DC.B      0,$10                         ; clear the interrupts from the inputs
        DC.B      0,$10                         ; 2 times, because the chip can hold 2 of them
        DC.B      1,$01                         ; enable the interrupts from the inputs
; Channel A.
        DC.B      9,$80                         ; reset channel A
        DC.B      4,$4C
        DC.B      3,$C0
        DC.B      15,$08
        DC.B      0,$10
        DC.B      0,$10
        DC.B      1,$01
        DC.B      9,$0A                         ; enable the interrupts of the chip. It gives no vector

;---------------------------------------------------------------------------------------------------
; InitSCC                                                                                   $000598
;
; Resets the serial chip (SCC), and sets its channels from SCCInitTable. Only a change of an input
; can cause an interrupt after this.
;
; Out:   none
; Uses:  D1, D2, A0-A2
; Doc:   SCC User's Manual (Zilog, 1992), pages 5-2 to 5-20, for each value of SCCInitTable
;---------------------------------------------------------------------------------------------------
InitSCC:
        MOVEA.L   #SCCWBase,A0                  ; the control register of channel B
        MOVEA.L   #SCCRBase,A1
        ; A read of an odd address in the read space of the SCC resets the full chip (Inside
        ; Macintosh III, the hardware chapter).
        TST.B     -1(A1)
        LEA       SCCInitTable(PC),A2
        MOVEQ     #$10,D1                       ; 16 bytes for channel B
        BSR.S     WriteSCC
        ADDQ.L    #2,A0                         ; the addresses of channel A
        ADDQ.L    #2,A1
        MOVEQ     #$10,D1                       ; 16 bytes for channel A
        BSR.S     WriteSCC
        RTS

;---------------------------------------------------------------------------------------------------
; WriteSCC                                                                                  $0005BA
;
; Writes a table of bytes to the control register of one SCC channel. The bytes are pairs: a
; register number and a value.
;
; In:    D1.W  the number of bytes
;        A0.L  the write address of the channel
;        A1.L  the read address of the channel
;        A2.L  the table
; Out:   A2.L  the end of the table
; Uses:  D1, D2, A2
;---------------------------------------------------------------------------------------------------
WriteSCC:
        MOVE.B    (A1),D2                       ; after a read, the SCC accepts a register number
        BRA.S     WriteSCC.2
        ; The SCC must have time between writes. Each of these moves writes a long to its own
        ; address. They change no data, and they use time.
WriteSCC.write:
        MOVE.L    (SP),(SP)
        MOVE.L    (SP),(SP)
        MOVE.B    (A2)+,(A0)
WriteSCC.2:
        DBF       D1,WriteSCC.write
        RTS

;---------------------------------------------------------------------------------------------------
; InitVidGlobals                                                                            $0005CA
;
; Puts the data of the screen into low memory. The screen has 512 by 342 pixels, and its
; memory starts at BufPtr.
;
; In:    BufPtr      the end of the memory for programs
; Out:   ScrnBase, ScreenRow, VertRRate, ScrVRes, ScrHRes
; Uses:  none
;---------------------------------------------------------------------------------------------------
InitVidGlobals:
        MOVE.L    BufPtr,ScrnBase
        MOVE.W    #64,ScreenRow                 ; bytes in a row
        MOVE.W    #60,VertRRate                 ; Hz
        MOVE.L    #$00480048,ScrVRes            ; 72 pixels for each inch, vertical and horizontal
        RTS

;---------------------------------------------------------------------------------------------------
; InitCrsrVars                                                                              $0005E6
;
; Clears the low-memory variables of the cursor, from $0800 to $08F1.
;
; Out:   none
; Uses:  A0, A1
; Apple: OS/StartMgr/StartInit.a:2882-2888
;---------------------------------------------------------------------------------------------------
InitCrsrVars:
        LEA       GrafBegin,A0
        LEA       GrafEnd,A1                    ; WWExist, the next variable, stays $FF
InitCrsrVars.clear:
        CLR.W     (A0)+
        CMPA.L    A1,A0
        BCS.S     InitCrsrVars.clear
        RTS

;---------------------------------------------------------------------------------------------------
; InitCrsrMgr                                                                               $0005F6
;
; Starts the cursor. It puts the mouse at 15,15 and makes the block that the mouse routine uses for
; its speed. Then it connects the cursor routines to their vectors in low memory.
;
; Out:   MTemp, RawMouse, Mouse   15,15
;        CrsrPin       the screen rectangle
;        MickeyBytes   the block for the mouse speed
; Uses:  D0-D2, A0, A1
; Apple: OS/StartMgr/StartInit.a:2916-2963
;---------------------------------------------------------------------------------------------------
InitCrsrMgr:
        MOVE.L    #$F000F,D0
        LEA       MTemp,A0
        MOVE.L    D0,(A0)+                      ; MTemp
        MOVE.L    D0,(A0)+                      ; RawMouse
        MOVE.L    D0,(A0)+                      ; Mouse
        ; CrsrPin, the rectangle that the mouse cannot go out of. It is the screen: 342 by 512.
        CLR.L     (A0)+
        MOVE.W    #ScrRows,(A0)+
        MOVE.W    #ScrPixels,(A0)
        ; The block has 3 parts: 2 words of control data, the last 7 speeds and mckError, and 8
        ; bytes with limits.
        MOVEQ     #28,D0
        _NewPtrSys
        MOVE.L    A0,MickeyBytes
        MOVE.W    #1,(A0)                       ; the number of speeds in the block
        MOVE.W    #8,mckMaxCount(A0)            ; the maximum: the mouse routine uses the average of 8
        CLR.W     mckError(A0)                  ; half of the difference from the average speed: 0
        LEA       InitCrsrMgr.mouseBytes(PC),A1
        ADDA.W    #mckTable,A0                  ; the limits are the last 8 bytes of the block
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (A1),(A0)
        ; The variables below $08F2, from the top down.
        LEA       GrafEnd,A1
        LEA       CrsrVBLTask.L,A0
        MOVE.L    A0,-(A1)                      ; JCrsrTask
        MOVE.W    #6,-(A1)                      ; CrsrThresh
        ; The 8 cursor vectors, from JHideCursor to JCrsrObscure.
        LEA       InitCrTable.L,A0
        LEA       JHideCursor,A1
        MOVEQ     #7,D1                         ; 8 vectors
        BSR.W     JmpTblInit
        MOVEQ     #-1,D0
        MOVE.W    D0,CrsrNew                    ; also CrsrCouple: the cursor moves with the mouse
        MOVE.L    D0,MouseMask                  ; use each bit of the mouse position
        RTS
        ; The limits for the mouse speed: 4, 10, 15 and 255. The mouse routine multiplies the
        ; movement by 1 up to the first limit, by 2 up to the next one, then by 3 and by 4. The last
        ; 3 bytes are not limits. They are SMH, the initials of the programmer who changed the mouse
        ; code in October 1986 (StartBoot.a:198-201). Steve Horowitz changed the same code
        ; (CrsrCore.a:901-904), but no source puts this name with the initials.
InitCrsrMgr.mouseBytes:
        DC.L      $040A0FFF
        DC.L      $FF534D48
