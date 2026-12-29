; MYROM.s
; ROM header, and the start up to BootRetry (OS/StartMgr/StartInit.a)
; $000000-$00016E
;
; This is the start of the ROM, and the first code after a reset. Its data and its jumps have
; constant addresses, for code that is not in this ROM.
;
; RESET. The 68000 reads SP from address 0 and PC from address 4. At a reset, the hardware shows
; the ROM at address 0. Thus the 68000 gets the first 2 longs of this file. The first long is the
; checksum of the ROM, not an address. StartTest1 loads SP again before it uses it. The other long
; is $40002A, the address of ROMResetEntry. The first access to $400000-$5FFFFF puts the RAM at
; address 0 (Guide to the Macintosh Family Hardware, 2nd edition, chapter 3).
;
; JUMPS. ROMResetEntry, StBoot and BadDiskEntry do the same: they go to StartBoot, and the Macintosh
; starts. StartBoot goes to the power-on tests in MEMTEST.s. EjectEntry and Critical do not start
; the Macintosh. They are entries to DoEject and CritErr.
;
; DATA. InitDispatcher finds the packed trap table with DISPOFF. The Resource Manager finds the map
; of the ROM resources with the long at $00001A. The AppleTalk drivers examine the version, the byte
; at $000009. StartUpROMTest compares the ROM with the checksum at each start. The 2 sums in
; ROMByteSums are for RomTest, a test of the Test Manager.
;
; THE 3 MACHINES. The SE, the SE FDHD and the Classic have the same code in this file. Only the
; checksum, the 2 sums in ROMByteSums and the word at $000014 are different (Header.inc). The machine
; type and the version are the same, thus these 2 bytes do not show which machine it is. In the
; Classic, BoxFlag shows it (SetXOBox in XOPatches.s).
;
; The ROM of the Classic has 512 KB. Its checksum and its 2 sums are only for the first 256 KB. The
; last 151 blocks of the ROM disk are in this part (ROMDisk2.s). The start does not examine the part
; of the disk from $040000.
;
; THE START. The last part of this file, from StartInit1, and the 26 files from JmpTblInit.s to
; InitCrsrMgr.s start the Macintosh after the first tests of the hardware. They prepare the chips,
; examine the RAM, give the low-memory variables their values, and start the managers of the ROM.
; StartInit1, StartInit2 and BootRetry do this. They do not return: each one continues in the next
; one, and BootRetry continues in BootMe. The routines in the 26 files are their steps.
;
; FROM RESET TO THE BOOT BLOCKS. This is the order of the start, with the module of each step.
;
;     1. a reset goes to StartBoot, interrupts off          this file
;     2. StartTest1: test the ROM, the chips and the        MEMTEST.s
;        first 1 KB of RAM, find the size of the RAM
;     3. StartInit1: prepare the chips, test more RAM,      this file
;        play the beep, fill low memory with $FF            SystemBeep.s (the beep)
;     4. SysErrInit: the exception vectors                  SysErrInit.s
;     5. StartInit2: measure the speed of the processor     this file
;     6. BootRetry: variables, traps, heap, managers,       this file
;        interrupts on, ADB, test the other RAM,
;        drivers, cursor, gray screen
;     7. BootMe: call FindStartupDevice                     MYBOOT.s
;     8. FindStartupDevice: find the disk,                  FindStartupDevice.s
;        load the SCSI drivers,                             SCSIBoots.s
;        read the boot blocks, show the Happy Mac           CritErr.s (the picture)
;     9. BootMe: execute the code in the boot blocks, open  MYBOOT.s
;        the System file, start the first application
;
; If a test of step 2, 3 or 6 finds an error, CritErr in CritErr.s shows the Sad Mac, and the start
; stops. With a test jumper, or the test connection of the Classic, the Test Manager in MEMTEST.s
; gets control. If the parameter RAM of a Classic also has the key of the burn-in, the tests in
; BurnIn.s come first.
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
;     MemTop - $380         the save area for errors (SysErrInit.s), 128 bytes
;     MemTop - $300         SoundBase: the sound buffer
;
; Before this, SP is $400 in StartInit1, and then $40000, or the end of a smaller RAM.
;
; LOW MEMORY. StartInit1 fills the variables with $FF, because -1 shows for many of them that they
; have no value. InitGlobalVars then clears many variables that must be 0, and sets some others.
; Other routines of the start clear their own variables, for example SysErrInit and InitMemMgr.
;
; CHIPS. The VIA, the SCC, the disk chip and the SCSI chip have 2 routines each. One prepares the
; chip in StartInit1, for example InitVIA. The other one writes the address of the chip into
; low memory, for example InitVIAGlobals. BootRetry calls it through InitGlobalVars.
;
; WHERE TO START. Read StartInit1, StartInit2 and BootRetry, and then BootMe in MYBOOT.s.
; Read the small routines when one of these calls them.

BASEOFROM:
MYROM:
MYFIRSTPROC:
        DC.L      romCheckSum                   ; the sum of the 16-bit words from $000004 to $03FFFE. RESET loads it into SP
        DC.L      ROMResetEntry                 ; RESET loads this into PC
        DC.B      2                             ; the number of the machine type
        DC.B      $76                           ; the version of the ROM. AppleTalk examines it to know if TimeDBRA exists (StartInit.a:1167)

;---------------------------------------------------------------------------------------------------
; StBoot                                                                                    $00000A
;
; The entry to boot the machine again, at a constant address in the ROM header. StBoot, BadDiskEntry
; and ROMResetEntry are equal jumps in the ROM header. Each jump starts the full boot.
;
; Out:   does not return
; Uses:  all
; Name:  Apple, StartInit.a:1175
; Apple: OS/StartMgr/StartInit.a:1175
;
;---------------------------------------------------------------------------------------------------
StBoot:
        JMP       StartBoot(PC)

;---------------------------------------------------------------------------------------------------
; BadDiskEntry                                                                              $00000E
;
; The entry to boot again after a bad startup disk. In this ROM it does the same as StBoot. It does
; not eject the disk, although the comment in the 1994 source tells this.
;
; Out:   does not return
; Uses:  all
; Name:  ours (Apple: BadDisk, StartInit.a:1176)
; Apple: OS/StartMgr/StartInit.a:1176
;---------------------------------------------------------------------------------------------------
BadDiskEntry:
        JMP       StartBoot(PC)
        DC.W      0                             ; the release number of the ROM: none
        DC.W      romWord14                     ; 0, but $12F1 in the Classic: probably the release number, 1.2f1. Later ROMs have that at $000012 (HardwarePrivateEqu.a:2860), and flags for patches here
        DC.L      0                             ; the table for other operating systems in later ROMs
        DC.L      ROMResourceMap-MYFIRSTPROC    ; the offset of the map of the ROM resources

;---------------------------------------------------------------------------------------------------
; EjectEntry                                                                                $00001E
;
; The header entry to DoEject. With it, code in RAM can eject a disk at an address that is the same
; in each ROM.
;
; In:    D1.W  drive number
;        D2.W  who calls: 1 = the eject key or button, 2 = the Disk Switch hook
; Out:   none
; Uses:  D0, A0, and what the routine in EjectNotify changes
; Name:  ours (Apple: Eject, StartInit.a:1182)
; Apple: OS/StartMgr/StartInit.a:1182
;---------------------------------------------------------------------------------------------------
EjectEntry:
        JMP       DoEject(PC)
DISPOFF:
        DC.L      RESTOP-MYFIRSTPROC            ; the offset of the packed trap table, for InitDispatcher

;---------------------------------------------------------------------------------------------------
; Critical                                                                                  $000026
;
; The header entry to CritErr. CritErr shows the Sad Mac with its error codes.
;
; In:    D7.L  the first error code, for the group
;        D6.L  the other error code, for the detail
; Out:   does not return
; Uses:  all
; Apple: OS/StartMgr/StartInit.a:1184
;
;---------------------------------------------------------------------------------------------------
Critical:
        JMP       CritErr(PC)

;---------------------------------------------------------------------------------------------------
; ROMResetEntry                                                                             $00002A
;
; The first instruction after a hardware reset. The long at $000004 points to it.
;
; Out:   does not return
; Uses:  all
; Name:  ours (Apple: ResetEntry, StartInit.a:1185)
; Apple: OS/StartMgr/StartInit.a:1185
;---------------------------------------------------------------------------------------------------
ROMResetEntry:
        JMP       StartBoot(PC)
        DC.B      0                             ; the location of this code: 0 = in ROM
        DC.B      0                             ; not used
ROMByteSums:
        ; Two checks of the first 256 KB. The SE and the SE FDHD have a ROM chip for each sum. The
        ; Classic has 1 chip. The sums do not include the long at $000000 or this table.
        DC.L      romSumEven                    ; the sum of all bytes at even addresses
        DC.L      romSumOdd                     ; the sum of all bytes at odd addresses
        DC.L      0,0                           ; for a machine with 4 ROM chips

;---------------------------------------------------------------------------------------------------
; StartBoot                                                                                 $000040
;
; The start of all boots. It stops the interrupts and starts the test of the machine, StartTest1.
; StartTest1 continues at StartInit1.
;
; Out:   does not return
; Uses:  all
; Name:  Apple, StartInit.a:1229
; Apple: OS/StartMgr/StartInit.a:1229-1293 (the SE has only the first and the last step)
;---------------------------------------------------------------------------------------------------
StartBoot:
        MOVE.W    #$2700,SR                     ; supervisor state, no interrupts
        JMP       StartTest1(PC)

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
