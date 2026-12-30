; MYROM.s
; ROM header, and the start up to BootRetry (OS/StartMgr/StartInit.a)
; $000000-$000224
;
; This is the start of the ROM. Its data and its jumps have constant addresses, for code that is not
; in this ROM.
;
; RESET. The 68000 reads SP from address 0 and PC from address 4. After a reset, the hardware shows
; the ROM at address 0 too. Thus the 68000 gets the first 2 longs of this file. The first long is
; the checksum of the ROM, not an address. The code after the reset loads SP again before it uses
; it. The other long is $90002A, the address of the third jump to StartBoot, in the space of the
; ROM. The first access to $900000-$9FFFFF puts the RAM at address 0.
;
; JUMPS. The jump at $00002A, StBoot and BadDisk do the same: they go to StartBoot, and the
; Macintosh starts. _ShutDown uses StBoot for a new start. Eject_MYROM and Critical do not start the
; Macintosh. They are entries to DoEject and to CritErr.
;
; DATA. The machine type 3 is the Portable. Some routines of the ROM look at this byte, for example
; the Shutdown Manager. InitDispatcher finds the packed trap table with DISPOFF. The Resource
; Manager finds the map of the ROM resources with the long at $00001A. The AppleTalk drivers examine
; the version, the byte at $000009. StartUpROMTest compares the ROM with the checksum at each start,
; but not at a wake-up.
;
; The ROM has 2 chips, one for each byte of the 16-bit data bus. ROMByteSums has a sum for each
; chip. RomTest compares them. It is test 4 of the Test Manager (TMPROC.s), and the start does not
; use it.
;
; THE START. The last part of this file, from StartInit1, and the 28 files from JmpTblInit.s to
; InitCrsrMgr.s start the Macintosh after StartTest1. They prepare the chips, test the RAM at a
; cold start, give the low-memory variables their values, and start the managers of the ROM.
; StartInit1, StartInit2 and BootRetry do this. They do not return: each one continues in the next
; one, and BootRetry continues in BootMe. The routines in the other files are their steps.
;
; FROM RESET TO THE FINDER. This is the order of the start, with the file of each step.
;
;     1. StartBoot: interrupts off. After sleep, go to      this file
;        WAKEUP. If not, start the machine.                 POWERMNGR.s (WAKEUP)
;     2. StartTest1: switch the chips on, test the ROM,     STARTTEST.s
;        the power chip and the screen memory, find the     CRITPROC.s, NONCRITPROC.s (the tests)
;        size of the RAM, play the startup sound, test      SIZEMEMORY.s (the size)
;        the SCC, the VIA and the sound chip.               SystemBeep.s (the sound)
;     3. StartInit1: prepare the chips, test the RAM at     this file
;        a cold start, fill low memory with $FF.
;     4. SysErrInit: the exception vectors.                 SysErrInit.s
;     5. StartInit2: measure the speed of the processor,    this file
;        start the 60 Hz interrupt and the pulse of each
;        second, set BufPtr.
;     6. BootRetry, interrupts off:
;        variables, interrupt tables, trap tables,          DISPATCHER.s
;        heap, Power Manager, resources, ADB variables.     SetUpSysAppZone.s, INITPMGRVARS.s
;        BootRetry, interrupts on:
;        move the stack, SCSI Manager,                      SCSISTUFF.s
;        the drivers .Sony, .EDisk and .Sound, ADB,         InitIOMgr.s, KBDMNGR.s
;        cursor, Gestalt, gray screen.                      InitCrsrMgr.s, INITGESTALT.s
;     7. BootMe: call FindStartupDevice.                    MYBOOT.s
;     8. FindStartupDevice: load the drivers of the         FindStartupDevice.s
;        SCSI disks, look for a startup disk, read the      SCSIBoots.s (the drivers)
;        boot blocks, show the Happy Mac. After 2 minutes   FindStartupDevice.s
;        without a disk, the machine goes to sleep.
;     9. BootMe: execute code in the boot blocks, if any,   MYBOOT.s
;        start the file system, open the System file and
;        execute its code, start the first application or
;        the Finder.
;
; ERRORS. After an error of a critical test in step 2 or 3 there is a sound, and CritErr
; (CritErr.s) shows the Sad Mac. Then the Test Manager in TMPROC.s gets commands from the modem
; port. With the test jumper there is no Sad Mac, and the machine does not start: the Test Manager
; gets control after step 2.
;
; COLD START, WARM START, NEW TRY. At its end, BootRetry writes 'WLSC' into WarmStart. If this value
; is there in step 3, it is a warm start. Then the RAM gets no test in this step, because this test
; erases all data. If BootMe cannot start from a disk, it comes back to BootRetry (step 6). All
; managers start again, but steps 1 to 5 do not occur again.
;
; SLEEP. The power chip resets the 68000 at the end of sleep. GOTOSLEEP writes 'SARA' into WarmStart
; before the sleep. With this value StartBoot goes to WAKEUP, and there is no start and no test.
; POWEROFF clears WarmStart. The next start is then a cold start.
;
; THE RAM. This is the RAM when BootRetry goes to BootMe:
;
;     $000000               exception vectors, low-memory variables, trap tables.
;     $001E00               the system heap, and after it an empty application heap.
;     BufPtr / 2 - $400     SP. The stack goes down from here.
;     BufPtr / 2 - $270     A5, the end of the QuickDraw globals.
;     BufPtr / 2 - $200     the GrafPort of the start.
;     BufPtr / 2            A6, the address for the boot blocks.
;     BufPtr                $300 bytes. In older machines the sound buffer is here.
;     BufPtr + $300         the RAM disk, if there is one, up to MemTop.
;
; The parameter RAM has the size of the RAM disk. The screen has its own memory at $FA8000, and the
; sound chip has its own buffers. In StartInit1, SP is in the middle of the RAM below the RAM disk.
;
; LOW MEMORY. StartInit1 fills the RAM from $100 to $1E00 with $FF, because -1 shows for many
; variables that they have no value. InitGlobalVars then clears each variable that must be 0, and
; sets some others.
;
; CHIPS. The VIA, the SCC, the disk chip and the SCSI chip have 2 routines each. One prepares the
; chip in StartInit1, for example InitVIA. The other one writes the address of the chip into
; low memory, for example InitVIAGlobals. BootRetry calls it through InitGlobalVars. The power chip
; has the clock, the parameter RAM and the ADB. The VIA only connects it to the 68000. At its end,
; BootRetry switches off the power of the SWIM, the SCC, the modem and the serial driver chips.
;
; FAR CALLS. A branch or a JSR with an address relative to PC goes not more than 32 KB on a 68000.
; For a routine that is farther away, the code loads its distance into A0. JSR adds A0 to PC.
;
; FAULTS. StartInit1 has a fault.

BASEOFROM:
MYROM:
MYFIRSTPROC:
        DC.L      $96CA3846                     ; the checksum of the ROM
        DC.L      ResetEntry
        DC.B      3                             ; the number of the machine type (machine, MPW HardwareEqu.a:530)
        DC.B      $7A                           ; the version of the ROM

;---------------------------------------------------------------------------------------------------
; StBoot                                                                                    $00000A
;
; The entry to boot the machine again, at a constant address in the ROM header. StBoot, BadDisk
; and the jump at $00002A are equal jumps in the ROM header. Each jump goes to StartBoot,
; which starts the full boot, or goes to WAKEUP if WarmStart has the value sleepConst.
;
; Out:   does not return
; Uses:  all
; Name:  Apple, StartInit.a:1175
; Apple: OS/StartMgr/StartInit.a:1175
;---------------------------------------------------------------------------------------------------
StBoot:
        JMP       StartBoot(PC)

;---------------------------------------------------------------------------------------------------
; BadDisk                                                                                   $00000E
;
; The entry to boot again after a bad startup disk. In this ROM it does the same as StBoot. It does
; not eject the disk, although the comment in the 1994 source tells this.
;
; Out:   does not return
; Uses:  all
; Name:  Apple, StartInit.a:1176
; Apple: OS/StartMgr/StartInit.a:1176
;---------------------------------------------------------------------------------------------------
BadDisk:
        JMP       StartBoot(PC)
        DC.W      0                             ; the release number of the ROM: none
        DC.W      0                             ; not used
        DC.L      $44                           ; the offset of the table for other operating systems, at the end of this header
        DC.L      $27250                        ; the offset of the map of the ROM resources

;---------------------------------------------------------------------------------------------------
; Eject_MYROM                                                                               $00001E
;
; The header entry to DoEject. With it, code in RAM can eject a disk at an address that is the same
; in each ROM.
;
; In:    D1.W  drive number
;        D2.W  who calls: 1 = the eject key or button, 2 = the Disk Switch hook
; Out:   none
; Uses:  D0, A0, and what the routine in EjectNotify changes
; Name:  Apple, StartInit.a:1182 (Eject)
; Apple: OS/StartMgr/StartInit.a:1182
;---------------------------------------------------------------------------------------------------
Eject_MYROM:
        JMP       GOOFYDOEJECT(PC)
DISPOFF:
        DC.L      RESTOP-MYFIRSTPROC            ; the offset of the packed trap table. InitDispatcher reads it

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
;---------------------------------------------------------------------------------------------------
Critical:
        JMP       CritErr(PC)
ResetEntry:
        JMP       StartBoot(PC)
        DC.B      0                             ; the location of this code: 0 = in ROM
        DC.B      0                             ; not used
ROMByteSums:
        DC.L      $00961F12,$00AA82FA           ; the sums of the bytes at even and at odd addresses, without this list and without the first long
        DC.L      0,0                           ; no more ROM chips
        DC.L      $40000                        ; the size of the ROM in bytes
        ; The table for other operating systems, 5 offsets. Its form is in Apple's source
        ; (StartInit.a:1204-1208).
        DC.L      InitDispatcher-MYFIRSTPROC    ; fills the 2 trap tables
        DC.L      EMT1010-MYFIRSTPROC           ; the trap dispatcher
        DC.L      BadTrap-MYFIRSTPROC           ; the routine for a trap without code
        DC.L      EMT1010-MYFIRSTPROC           ; in the source of 1994: the start of the Slot Manager. This machine has none
        DC.L      0                             ; in the source of 1994: the start of the Memory Manager

;---------------------------------------------------------------------------------------------------
; StartBoot                                                                                 $000058
;
; The start of all boots, and the end of sleep. The power chip resets the 68000 at the wake-up. If
; WarmStart is 'SARA', GOTOSLEEP wrote it, and the code goes to WAKEUP. If not, it goes to
; StartTest1, which continues at StartInit1.
;
; In:    WarmStart  'SARA' = the machine slept
; Out:   does not return
; Uses:  all
; Name:  Apple, StartInit.a:1229
; Apple: OS/StartMgr/StartInit.a:1229-1293, OS/PowerMgr/PowerMgr.a:4667-4682 (PortableCheck, the
;        same test in a later form)
;---------------------------------------------------------------------------------------------------
StartBoot:
        MOVE.W    #$2700,SR                     ; supervisor state, no interrupts
        ; After a reset the ROM is also at address 0 and hides the RAM. The 68000 starts at $90002A.
        ; The long at $000004 has this address. Thus the code is at $900000, and D0 is not 0.
        ; The jump is for code at address 0. The first access to $900000-$9FFFFF
        ; puts the RAM at address 0.
        LEA       MYFIRSTPROC(PC),A0
        MOVE.L    A0,D0
        BNE.S     StartBoot.atROM               ; the ROM is at its usual address: no jump
        MOVE.L    #$900000,D0
        JMP       StartBoot.atROM(PC,D0.L)
StartBoot.atROM:
        TST.W     $FE0000                       ; the read sets the processor to its normal speed
        MOVE.W    #6,$FE0200                    ; the control of the internal and external RAM (RAMconfigInit, MPW HardwareEqu.a:601)
        ; A wake-up changes WarmStart back to 'WLSC'. Thus a later reset without sleep does not come
        ; here again.
        CMPI.L    #sleepConst,WarmStart
        BNE.S     StartBoot.noSleep             ; no: a start
        MOVE.L    #wmStConst,WarmStart
        JMP       WAKEUP(PC)
StartBoot.noSleep:
        JMP       StartTest1(PC)

;---------------------------------------------------------------------------------------------------
; StartInit1                                                                                $000096
;
; The first step after the self-test. It prepares the chips, does a test of the RAM at a cold start,
; and gives the low-memory variables their initial values. Then it starts all managers. From here to
; BootMe the code does not return: each part continues in the next one.
;
; In:    A5.L  the end of the RAM for programs: below the RAM disk, if there is one
;        A6.L  the end of the RAM
;        SP    half of A5
; Out:   continues at BootMe: A5, A6 and SP as at $0001E6
; Uses:  all
; Apple: OS/StartMgr/StartInit.a:1294-1875 (a later form)
;---------------------------------------------------------------------------------------------------
StartInit1:
        ; Step 1: the chips.
        BSR.W     InitVIA
        BSR.W     InitSCC
        BSR.W     InitIWM
        BSR.W     InitSCSI
        BSR.W     WhichCPU                      ; D7.B = the type of processor
        BSR.W     WHICHBOARD                    ; adds the type of machine in the high word of D7
        ; Step 2, only at a cold start: the test of the RAM below A5. It erases all data there.
        ; First the upper half, with the stack below it. Then the lower half, with the stack at A5.
        ; The RAM disk above A5 keeps its data.
        CMPI.L    #wmStConst,WarmStart
        BEQ.S     StartInit1.haveRAM            ; warm start: no test
        MOVEA.L   A5,A1                         ; the upper half: from SP to A5
        MOVEA.L   SP,A0
        JSR       RamTest(PC)
        MOVEA.L   SP,A1                         ; the lower half: from 0 to the stack
        SUBA.L    A0,A0
        MOVEA.L   A5,SP                         ; the stack goes above the area of the test
        JSR       RamTest(PC)
        MOVEA.L   A1,SP                         ; the stack goes back to the middle
        ; Step 3: fill the low-memory variables with $FF, up to the system heap at $1E00. WarmStart
        ;         is in this range, thus the stack keeps its value.
StartInit1.haveRAM:
        MOVE.L    WarmStart,-(SP)
        LEA       MonkeyLives,A0                ; $0100, the first variable
        LEA       $1E00,A1
        BSR.W     FillWithOnes
        MOVE.L    (SP)+,WarmStart
        MOVE.B    D7,CPUFlag                    ; 0 = 68000
        SWAP      D7
        MOVE.B    D7,BoxFlag                    ; 4 = Macintosh Portable
        MOVE.L    A6,MemTop                     ; includes the RAM disk
        LEA       StartInit2(PC),A6             ; SysErrInit returns with JMP (A6)
        JMP       SysErrInit(PC)                ; sets the exception vectors
StartInit2:
        ; StartInit2. Step 4, after SysErrInit: these steps occur only one time in a boot. BootRetry
        ; has the steps that can occur again.
        BSR.W     SetUpTimeK                    ; the speed of the processor and of the access to 3 chips
        BSR.W     VIATimerEnables               ; the 60 Hz interrupt and the pulse of each second
        CLR.B     MMUType                       ; no MMU
        ; The hook for a test ROM, at $80 in the ROM for diagnostics. StartTest1 looks for a
        ; test ROM at $F80000, with the same signature.
        MOVEM.L   $F80080,D0/A0                 ; D0 = the signature, A0 = the code of the test ROM
        CMPI.L    #tstRomSign,D0
        BNE.S     StartInit1.noTestROM          ; no test ROM
        LEA       BootRetry(PC),A1              ; the test ROM can continue the boot at A1. It must set BufPtr
        JMP       (A0)
StartInit1.noTestROM:
        BSR.W     InitHiMemGlobals              ; continues in BootRetry
BootRetry:
        ; BootRetry. It starts all managers of the ROM, draws the gray screen and goes to BootMe,
        ; which looks for a startup disk. BootMe comes back here if a boot fails.
        ; Thus this code gives all managers a new start. It keeps the variables of steps 3 and 4:
        ; MemTop, BufPtr and the measured speeds.
        ; Step 5, without interrupts: the variables, the vectors, the traps, the heap and the first
        ; managers.
        MOVE.W    #$2700,SR
        ; Disable the interrupt of the shift register, which the ADB of other machines uses
        ; (StartInit.a:788-789). In the first pass this does not work: VIA has no address yet, only
        ; $FFFFFFFF.
        ; The byte then goes to $001BFF, in the table of the Toolbox traps. InitDispatcher fills
        ; this table later. InitVIA disabled all interrupts of the VIA before.
        MOVEA.L   VIA,A1
        MOVE.B    #4,vIER(A1)                   ; bit 7 = 0: disable. Bit 2 = the shift register
        BSR.W     InitGlobalVars
        ; A call of INITINTHANDLER: the tables of the interrupts.
StartInit1.4:
        LEA       INITINTHANDLER-StartInit1.4.L,A0
        JSR       StartInit1.4(PC,A0.L)
        BSR.W     InitDispatcher                ; the trap tables
        BSR.W     GetPRAM                       ; the times for the keys, the mouse button and the caret
        BSR.W     InitMemMgr
        BSR.W     SetUpSysAppZone               ; the first heap
        BSR.W     InitSwitcherTable
        BSR.W     INITPMGRVARS                  ; the Power Manager and its variables
        BSR.W     InitRSRCMgr
        ; A call of NMINIT, the Notification Manager.
StartInit1.5:
        LEA       NMINIT-StartInit1.5.L,A0
        JSR       StartInit1.5(PC,A0.L)
        ; A call of INITTIMEMGR, the Time Manager.
StartInit1.6:
        LEA       INITTIMEMGR-StartInit1.6.L,A0
        JSR       StartInit1.6(PC,A0.L)
        BSR.W     InitADBVars                   ; before InitADB, which sends the first commands to the ADB
        BSR.W     INITSHUTDOWNMGR
        BSR.W     INITDTQUEUE                   ; the queue of the deferred tasks
        MOVE.W    #$2000,SR                     ; interrupts on
        BSR.W     InitVidGlobals
        ; Step 6: the stack moves to the middle of the RAM. The heap below it gets more space.
        BSR.W     CompBootStack
        MOVEA.L   A0,SP
        SUBA.W    #$2000,A0
        _SetApplLimit                           ; the heap must stay $2000 bytes below the stack
        ; Step 7: the drives, SCSI, the drivers, the ADB with keyboard and mouse, and the cursor.
        LEA       DrvQHdr,A1                    ; an empty list of drives
        JSR       InitQueue(PC)
        ; A call of InitSCSIMgr, the SCSI Manager.
StartInit1.7:
        LEA       InitSCSIMgr-StartInit1.7.L,A0
        JSR       StartInit1.7(PC,A0.L)
        BSR.W     InitIOMgr                     ; opens the drivers .Sony, .EDisk and .Sound
        ; A call of InitADB, the start of the ADB.
StartInit1.8:
        LEA       InitADB-StartInit1.8.L,A0
        JSR       StartInit1.8(PC,A0.L)
        BSR.W     InitCrsrMgr
        ; Step 8: more low-memory variables, in a block of the system heap. It starts with its
        ;         version and its length.
        MOVEQ     #$70,D0
        _NewPtrSysClear
        MOVE.L    A0,ExpandMem
        MOVEA.L   A0,A4
        MOVE.W    #$106,(A0)+                   ; the version, 1.06
        MOVE.L    #$70,(A0)                     ; the length
        ; A call of INITGESTALT.
StartInit1.9:
        LEA       INITGESTALT-StartInit1.9.L,A0
        JSR       StartInit1.9(PC,A0.L)
        ; Step 9: SetApplBase adds $4000 bytes to the system heap, less its last block. It puts an
        ;         empty application heap after that.
        MOVEA.L   SysZone,A0
        MOVEA.L   bkLim(A0),A0                  ; the end of the system heap
        ADDA.W    #$4000,A0
        _SetApplBase
        MOVEA.L   SysZone,A0
        MOVE.L    A0,TheZone                    ; the system heap continues to be the current one
        MOVE.L    A0,ApplZone
        MOVE.L    (A0),HeapEnd
        ; Step 10: the $400 bytes above the stack are for QuickDraw and its GrafPort. The boot
        ;          blocks come after them.
        LEA       $400(SP),A6
        LEA       $190(SP),A5
        ; Step 11: switch off all chips that the start does not use now. A driver switches its chip
        ;          on again. The internal disk and the sound chip stay on.
        LEA       -$10(SP),SP
        LEA       $C(SP),A0                     ; the byte to send. The block for _PMgrOp starts 12 bytes before it
        MOVE.L    A0,8(SP)                      ; the address for a reply: this command has none
        MOVE.L    A0,4(SP)                      ; the address of the data
        MOVEQ     #$5B,D0                       ; off: SWIM, SCC, modem, serial driver chips and -5 V (allOff, PowerPrivEqu.a:921-928)
        MOVE.B    D0,(A0)
        MOVE.W    #1,2(SP)                      ; 1 byte of data
        MOVE.W    #powerCntl,(SP)
        MOVEA.L   SP,A0
        _PMgrOp
        LEA       $10(SP),SP
        BSR.W     DrawBeepScreen                ; the gray screen
        ; From here the RAM is good. The next start is a warm start.
        MOVE.L    #wmStConst,WarmStart
        BRA.W     BootMe
