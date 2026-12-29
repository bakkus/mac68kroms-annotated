; MYROM.s
; ROM header, and the start up to BootRetry (OS/StartMgr/StartInit.a)
; $000000-$000210
;
; This is the start of the ROM, and the first code after a reset. Its data and its jumps have
; constant addresses, for code that is not in this ROM.
;
; RESET. The 68020 reads SP from address 0 and PC from address 4. After a reset, the hardware shows
; the ROM at address 0. Thus the 68020 gets the first 2 longs of this file. The first long is the
; checksum of the ROM, not an address. StartTest1 loads SP again before it uses it. The other long
; is $4080002A, the address of ROMResetEntry in the space of the ROM. The RAM comes to address 0
; when StartTest1 clears the bit vOverlay of VIA1.
;
; JUMPS. ROMResetEntry, StBoot and BadDiskEntry do the same: they go to StartBoot, and the Macintosh
; starts. StartBoot goes to the power-on tests in MEMTEST.s. EjectEntry and Critical do not start
; the Macintosh. They are entries to GOOFYDOEJECT and to CritErr. INITSLOTS also uses Critical.
;
; DATA. InitDispatcher finds the packed trap table with DISPOFF. The Resource Manager finds the map
; of the ROM resources with the long at $00001A. The AppleTalk drivers examine the version, the byte
; at $000009. StartUpROMTest compares the ROM with the checksum at each start.
;
; The ROM has 4 chips, one for each byte of the 32-bit data bus. ROMByteSums has a sum for each
; chip. Only RomTest uses these sums, a test of the Test Manager that shows which chip is defective.
; ROMForeignOS has 3 offsets for a different operating system: InitDispatcher, the trap dispatcher
; and BadTrap. No code of this ROM uses this table.
;
; THE START. The last part of this file, from StartInit1, and the 24 files from JmpTblInit.s to
; WriteSCC.s start the Macintosh after StartTest1. They prepare the chips, examine the RAM, give the
; low-memory variables their values, and start the managers of the ROM. StartInit1, StartInit2 and
; BootRetry do this. They do not return: each one continues in the next one, and BootRetry continues
; in BootMe. The routines in the other files are their steps.
;
; FROM RESET TO THE FINDER. This is the order of the start, with the file of each step.
;
;     1. A reset goes to StartBoot: interrupts off,         this file
;        reset the chips.
;     2. StartTest1: test the ROM, the chips and the        MEMTEST.s
;        first 1 KB of RAM, find the size of the RAM.
;     3. StartInit1: prepare the chips, set the cache on,   this file
;        test more RAM, play the beep, fill low memory      SystemBeep.s (the beep)
;        with $FF.
;     4. SysErrInit: the exception vectors.                 SysErrInit.s
;     5. StartInit2: measure the speed of the processor,    this file
;        start the 60 Hz signal, find the MMU,              SWAPMMUMODE.s
;        select 32-bit addresses.
;     6. BootRetry, interrupts off:
;        variables, vectors, trap tables,                   this file, GNEFilter.s to InitEvents.s
;        24-bit addresses, heap, resources,
;        the slots, with the first start code of each       SREADBYTE.s
;        NuBus card.
;        BootRetry, interrupts on:
;        ADB,                                               KBDMNGR.s
;        test the other RAM, move the stack,                MEMTEST.s
;        SCSI Manager,                                      SCSISTUFF.s
;        the drivers .Sony and .Sound,                      InitIOMgr.s
;        the first video card with its driver, cursor,      InitVidGlobals.s
;        gray screen.                                       DrawBeepScreen.s
;     7. BootMe: call FindStartupDevice.                    MYBOOT.s
;     8. FindStartupDevice: look for a startup disk, load   FindStartupDevice.s
;        the drivers of the SCSI disks, read the boot       SCSIBoots.s
;        blocks. No disk: the disk icon with a question
;        mark. A good disk: the Happy Mac.
;     9. BootMe: execute the code in the boot blocks,       MYBOOT.s
;        start the file system, open the System file and
;        execute its code, open the drivers of the other
;        cards, start the first application or the Finder.
;
; ERRORS. After power-on, there is no screen before step 6 starts the first video card. Thus an
; error of a test has a sound, and then the Test Manager gets commands from the modem port
; (MEMTEST.s). After step 6, CritErr can show the Sad Mac.
;
; COLD START, WARM START, NEW TRY. At its end, BootRetry writes 'WLSC' into WarmStart, because all
; RAM is good then. If this value is there after a reset, it is a warm start. Then the RAM from $400
; to the last $300 bytes gets no RAM test, because this test erases all data. INITSLOTS tells the
; cards that it is a warm start. If BootMe cannot start from a disk, it comes back to BootRetry
; (step 6). All managers start again, but steps 1 to 5 do not occur again.
;
; THE RAM. This is the RAM when BootRetry goes to BootMe:
;
;     $000000               exception vectors, low-memory variables, trap tables.
;     $001E00               the system heap, and after it an empty application heap.
;     MemTop / 2 - $400     SP. The stack goes down from here.
;     MemTop / 2 - $270     A5, the end of the QuickDraw globals.
;     MemTop / 2 - $200     the color GrafPort of the start.
;     MemTop / 2            A6, the address for the boot blocks.
;     MemTop - $300         BufPtr. In the SE the sound buffer is here. The sound chip of this
;                           machine does not read these bytes.
;
; The screen is in the memory of a video card, and the sound chip has its own buffers. Before this,
; SP is $2000 in StartTest1, $400 in StartInit1, and then $40000, or the end of a smaller RAM.
;
; LOW MEMORY. StartInit1 fills the RAM from $100 to $1E00 with $FF, because -1 shows for many
; variables that they have no value. InitGlobalVars then clears each variable that must be 0, and
; sets some others.
;
; CHIPS. The VIAs, the SCC, the disk chip and the SCSI chip have 2 routines each. One prepares the
; chip in StartInit1, for example InitVIA. The other one writes the address of the chip into
; low memory, for example InitVIAGlobals. BootRetry calls it through InitGlobalVars. VIA2 has no
; such variable. There are 2 types of main board. They have different addresses for the disk chip,
; the sound chip and the DMA of the SCSI chip. REV8CHK reads the type from a bit of VIA1.
;
; INTERRUPTS. InitXVectTables gives VIA1 level 1, VIA2 level 2 and the SCC level 4. A table in low
; memory has the routine for each source of a chip. The 60 Hz interrupt of the system is not the
; vertical blank of a screen. VIATimerEnables makes it with timer 1 of VIA2 (IntHnd.s).
;
; ADDRESSES. NUMAP is the map of the 24-bit addresses for a machine with the 68851 (SWAPMMUMODE.s).

BASEOFROM:
MYROM:
MYFIRSTPROC:
        DC.L      $9779D2C4                     ; the sum of all 16-bit words from $000004 to the end. A reset loads it into SP
        DC.L      ROMResetEntry                 ; a reset loads this into PC
        DC.B      1                             ; the number of the machine type
        DC.B      $78                           ; the version of the ROM. AppleTalk examines it to know if TimeDBRA exists (StartInit.a:1167)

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
        DC.W      0                             ; flags for patches in later ROMs
        DC.L      ROMForeignOS-MYFIRSTPROC      ; the offset of the table for other operating systems
        DC.L      $00027658                     ; the offset of the map of the ROM resources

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
        JMP       GOOFYDOEJECT(PC)
DISPOFF:
        DC.L      $00026EE2                     ; the offset of the packed trap table

;---------------------------------------------------------------------------------------------------
; Critical                                                                                  $000026
;
; The header entry to CritErr. If a video card is ready, CritErr shows the Sad Mac.
;
; In:    D7.L  the first error code, for the group
;        D6.L  the other error code, for the detail
; Out:   does not return
; Uses:  all
; Apple: OS/StartMgr/StartInit.a:1184
;---------------------------------------------------------------------------------------------------
Critical:
        JMP       CritErr(PC)
ROMResetEntry:
        ; The first instruction after a reset. The long at $000004 points to it.
        JMP       StartBoot(PC)
        DC.B      0                             ; the location of this code: 0 = in ROM
        DC.B      0                             ; not used
ROMByteSums:
        ; The sums of the bytes, one for each of the 4 ROM chips. The sums do not include the long
        ; at $000000 or this table.
        DC.L      $004B16D3                     ; the bytes at address 0, 4, 8 and so on
        DC.L      $00544C37                     ; the bytes at address 1, 5, 9 and so on
        DC.L      $004BB7DF                     ; the bytes at address 2, 6, 10 and so on
        DC.L      $0054DC33                     ; the bytes at address 3, 7, 11 and so on
ROMForeignOS:
        ; Entries for an operating system that is not the Macintosh system. Each long is an offset
        ; from the start of the ROM (Apple: ForeignOS, StartInit.a:1204).
        DC.L      InitDispatcher-MYFIRSTPROC    ; makes the trap tables
        DC.L      EMT1010-MYFIRSTPROC           ; the trap dispatcher
        DC.L      BadTrap-MYFIRSTPROC           ; the routine for a trap that does not exist
        DC.L      0                             ; the end

NUMAP:
        ; The table of the 68851 for 24-bit addresses. Bits 20 to 23 of an address select the row.
        ; Each row is a page descriptor for 1 MB: the high bits are the 32-bit address.
        ; $19 = a descriptor of a page (1), used (8) and modified ($10). $59 also has $40: the
        ; 68851 tells an external cache not to keep data from these addresses.
        ; Doc: MC68851 User's Manual, 5.1.5.3
        DC.L      $00000019                     ; $000000: RAM
        DC.L      $00100019                     ; $100000
        DC.L      $00200019                     ; $200000
        DC.L      $00300019                     ; $300000
        DC.L      $00400019                     ; $400000
        DC.L      $00500019                     ; $500000
        DC.L      $00600019                     ; $600000
        DC.L      $00700019                     ; $700000: the last 1 MB of RAM
        DC.L      $40000019                     ; $800000: the ROM
        DC.L      $F9000059                     ; $900000: slot $9
        DC.L      $FA000059                     ; $A00000: slot $A
        DC.L      $FB000059                     ; $B00000: slot $B
        DC.L      $FC000059                     ; $C00000: slot $C
        DC.L      $FD000059                     ; $D00000: slot $D
        DC.L      $FE000059                     ; $E00000: slot $E
        DC.L      $50000059                     ; $F00000: the chips on the board
StartBoot:
        MOVE.W    #$2700,SR
        RESET
        JMP       StartTest1(PC)

;---------------------------------------------------------------------------------------------------
; StartInit1                                                                                $00009A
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
        ; Step 2: the last $300 bytes of RAM. In the older machines this is the sound buffer. No
        ;         code after this puts sound there.
        MOVEA.L   A6,A1
        MOVEA.L   A6,A0                         ; A0 = the start, A1 = the end
        SUBA.W    #$300,A0
        JSR       RamTest(PC)                   ; returns only if the RAM is good
        MOVEA.L   #$50F18000,A3                 ; the sound chip on a board before revision 8
        BSR.W     REV8CHK                       ; which board?
        BNE.S     StartInit1.oldBoard           ; before revision 8
        MOVEA.L   #$50F14000,A3                 ; the sound chip on a board of revision 8 or later
StartInit1.oldBoard:
        MOVE.L    D7,-(SP)                      ; D7 = the type of processor
        MOVEQ     #$28,D0                       ; the length of the beep in the older machines. BootBeep does not use it here
        BSR.W     BootBeep                      ; A3 = the sound chip
        MOVE.L    (SP)+,D7
        ; Step 3: the RAM from the stack to $40000 (256 KB). BootRetry examines the remaining RAM
        ;         after it enables the interrupts.
        MOVEA.L   SP,A0                         ; the end of the RAM that StartTest1 examined, $400
        MOVEA.L   #$40000,A1
        CMPA.L    A1,A6
        BCC.S     StartInit1.2                  ; 256 KB or more
        MOVEA.L   A6,A1
        ; A warm start does not examine this RAM, because the test erases all data in it.
StartInit1.2:
        CMPI.L    #wmStConst,WarmStart
        BEQ.S     StartInit1.haveRAM            ; warm start: no test
        JSR       RamTest(PC)
StartInit1.haveRAM:
        MOVEA.L   A1,SP                         ; the stack moves to the top of the good RAM
        ; Step 4: fill the low-memory variables with $FF. The system heap starts at $1E00. WarmStart
        ;         is in this range. The stack keeps its value.
        MOVE.L    WarmStart,-(SP)
        LEA       MonkeyLives,A0                ; $0100, the first variable
        LEA       $1E00,A1
        BSR.W     FillWithOnes
        MOVE.L    (SP)+,WarmStart
        MOVE.B    D7,CPUFlag                    ; 2 = 68020
        MOVE.L    A6,MemTop
        LEA       StartInit2(PC),A6             ; SysErrInit returns with JMP (A6)
        JMP       SysErrInit(PC)                ; sets the exception vectors
StartInit2:
        ; StartInit2. It continues StartInit1 after SysErrInit sets the exception vectors. It
        ; measures the speed of the machine, finds the MMU and looks for a test ROM.
        ; These steps occur only one time in a boot. The steps that can occur again are in
        ; BootRetry.
        BSR.W     SetUpTimeK                    ; the speed of the processor, the SCC and the SCSI chip
        BSR.W     VIATimerEnables               ; the 60 Hz interrupt and the clock
        JSR       MMU_INIT(PC)                  ; from here the addresses have 32 bits
        ; The hook for a test ROM. The SE uses the same address, $F80080. But here the addresses
        ; have 32 bits now, and $F80080 is in the space of the RAM, not of a ROM.
        ; StartTest1 looks for the test ROM of this machine at $58000000. Thus this hook is possibly
        ; only a remainder.
        MOVEM.L   $F80080,D0/A0                 ; D0 = the signature, A0 = the code of the test ROM
        MOVE.L    #-$55AAAA56,D1                ; the inverted signature. Why it is inverted is not known
        NOT.L     D1                            ; $55AAAA55
        CMP.L     D0,D1
        BNE.S     StartInit1.noTestROM          ; no test ROM
        LEA       BootRetry(PC),A1              ; the test ROM can continue the boot at A1. It must set BufPtr
        JMP       (A0)
StartInit1.noTestROM:
        BSR.W     InitHiMemGlobals              ; continues in BootRetry
BootRetry:
        ; BootRetry. It starts all managers of the ROM, draws the gray screen and goes to BootMe,
        ; which looks for a startup disk. BootMe comes back here if a boot fails.
        ; Thus this code gives all managers a new start. It keeps the variables of StartInit1 and
        ; StartInit2: MemTop, BufPtr and the measured speeds.
        ; Step 1, without interrupts: the variables, the vectors, the traps and the heap.
        MOVE.W    #$2700,SR
        MOVEQ     #1,D0                         ; 32-bit addresses, also if BootMe comes back here
        MOVEA.L   JSwapMMU,A0
        JSR       (A0)                          ; the same routine as _SwapMMUMode. The trap tables are not ready yet
        MOVEA.L   #$50F02000,A0                 ; VIA2
        MOVE.B    #2,vIER(A0)                   ; no interrupts from the slots (bit 1)
        BSR.W     InitGlobalVars
        BSR.W     InitXVectTables
        BSR.W     InitDispatcher
        MOVEQ     #0,D0                         ; 24-bit addresses from here
        _SwapMMUMode
        BSR.W     GetPRAM                       ; the times for the keys and the mouse button
        BSR.W     InitMemMgr
        BSR.W     SetUpSysAppZone
        BSR.W     InitSwitcherTable
        BSR.W     InitRSRCMgr
        BSR.W     InitTimerMgr                  ; the Time Manager
        BSR.W     InitADBVars                   ; makes the ADB variables for InitADB below
        BSR.W     INITSLOTS                     ; the Slot Manager: finds the cards and executes their first start code
        MOVE.W    #$2000,SR                     ; interrupts on
        ; Step 2: the Apple Desktop Bus.
        JSR       InitADB(PC)                   ; the ADB Manager
        BSR.W     InitVidGlobals                ; only an RTS here. InitIOMgr below selects the video card and opens its driver
        ; Step 3: the remaining RAM, only at a cold start. The test erases all data in it.
        MOVEA.L   SP,A0                         ; the stack is at the top of the RAM that StartInit1 examined
        MOVEA.L   BufPtr,A1
        MOVEA.L   MemTop,A6                     ; RamTest does not read A6 in this ROM
        ; A warm start does not examine this RAM, because the test erases all data in it.
        CMPI.L    #wmStConst,WarmStart
        BEQ.S     StartInit1.RAMGood            ; warm start, or BootMe came back: no test
        JSR       RamTest(PC)
        ; Step 4: the stack moves to the middle of RAM. The heap below it gets more space.
StartInit1.RAMGood:
        BSR.W     CompBootStack
        MOVEA.L   A0,SP
        SUBA.W    #$2000,A0
        _SetApplLimit                           ; the heap must stay $2000 bytes below the stack
        ; Step 5: the drives, SCSI, the drivers with the first screen, and the cursor.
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
        MOVEA.L   SysZone,A0
        MOVE.L    A0,TheZone                    ; the system heap continues to be the current one
        MOVE.L    A0,ApplZone
        MOVE.L    (A0),HeapEnd
        ; Step 7: the $400 bytes above the stack are for QuickDraw and its GrafPort. The boot blocks
        ;         come after them.
        LEA       $400(SP),A6
        LEA       $190(SP),A5
        MOVEA.L   #$50F02000,A0                 ; VIA2
        MOVE.B    #$82,vIER(A0)                 ; interrupts from the slots on (bit 1)
        BSR.W     DrawBeepScreen                ; the gray screen
        ; From here the RAM is good. The next start is a warm start.
        MOVE.L    #wmStConst,WarmStart
        BRA.W     BootMe
