; 000666-BootSetup.s
; Set-up of time, trap dispatcher, memory, resources and files at start-up
; $000666-$000C8E
;
; This module has the second half of the start of the Macintosh. 000048-StartInit.s has the first
; half, and shows the full order of the start. There are 3 groups of routines here:
;
;     for BootRetry   InitDispatcher, InitIOMgr, InitMemMgr, InitRSRCMgr, InitTimerMgr
;     the boot        BootMe, with its small routines and the traps _InitFS and _InitEvents
;     after the boot  GNEFilter, for each GetNextEvent, and BadTrap, for a trap without a routine
;
; TRAPS. The ROM has the addresses of all trap routines in a packed table (01AA9C-TrapTable.s).
; InitDispatcher unpacks it to 2 tables in RAM: OSTable ($0400, 256 entries) and ToolTable ($0E00,
; 512 entries). The dispatcher uses only the tables in RAM. Thus a program or a System file can
; replace the routine of each trap.
;
; BOOT BLOCKS. BootMe starts the system from a disk. FindStartupDevice (000C8E-StartSearch.s) finds
; the disk and puts its first 1024 bytes at A6. They start with a record that controls the boot:
;
;     0    the signature 'LK'
;     2    bbEntry        code, which BootMe calls only if bbVersion tells it
;     6    bbVersion      high byte $44, or bits 15 and 14 set: call the code at bbEntry
;                         bits 15 and 13 set: the size of the system heap is relative
;     8    bbPageFlags    positive: keep memory for the alternative sound buffer
;                         negative: keep memory for the alternative sound and screen buffers
;     $A   7 names of 16 bytes: the System file, the Finder, 2 debugger files, the startup screen,
;                         the startup application, the clipboard file
;     $7A  bbCntFCBs      the number of open files, for InitFS
;     $7C  bbCntEvts      the number of events in the queue, for InitEvents
;     $86  bbSysHeapSize  the size of the system heap
;     $8C  bbSysHeapExtra and, at $90, bbSysHeapFract: the relative size
;
; THE BOOT. BootMe has 10 steps, with a comment above each one. In step 9, code from the System file
; changes the system. The first part is the data fork of the file, which is one block of code. Then
; come the 'INIT' resources 0 to 35. Step 10 starts the startup application of the boot blocks. If
; this file is not there, it starts the Finder.
;
; AFTER AN ERROR. If the volume does not mount or has no System file, BootMe ejects the disk and
; goes back to BootRetry. If the driver gives an error for the eject, BootMe clears the bit of this
; drive in BootMask. The next search then ignores the drive. An HD20 accepts the eject but keeps its
; disk, thus BootMe clears its bit too. The ROM disk also accepts the eject, but its bit stays set.
;
; FAULTS. BadTrap, BootMe and MouseInit have faults.

;---------------------------------------------------------------------------------------------------
; GNEFilter                                                                                 $000666
;
; Flashes the apple in the menu bar after the alarm. GetNextEvent calls this routine for each event
; through JGNEFilter. OneSecInt clears bit 5 of AlarmState each second. Thus the routine inverts the
; apple one time in a second. It beeps only the first time.
;
; In:    AlarmState   bit 7 = 1 for the usual apple, 0 for the inverted apple
;                     bit 6 = a beep is necessary
;                     bit 5 = no flash before the next second
;                     bit 1 = 0 for an alarm
;                     bit 0 = 0 to enable the flashes
; Out:   none
; Uses:  D0-D2, A0, A1
;---------------------------------------------------------------------------------------------------
GNEFilter:
        LEA       AlarmState,A1
        BSET      #5,(A1)
        BNE.S     GNEFilter.exit                ; wait for the next second
        MOVEQ     #3,D0                         ; bits 1 and 0
        AND.B     (A1),D0
        BNE.S     GNEFilter.exit                ; no alarm, or the flashes are off
        TST.B     WWExist
        BNE.S     GNEFilter.exit                ; no windows: $FF until InitWindows
        MOVE.L    MenuList,D0
        BEQ.S     GNEFilter.exit                ; no menu bar
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0
        TST.W     (A0)
        BLE.S     GNEFilter.exit                ; no menus in the bar
        ; The first menu must be the apple menu: a title with 1 character, $14, the apple.
        MOVEA.L   mlEntrySize(A0),A0            ; the first menu in the list. The header has the size of an entry
        MOVEA.L   (A0),A0
        CMPI.W    #$114,menuData(A0)            ; the title
        BNE.S     GNEFilter.exit                ; a different menu
        ; Remove the cursor if it is above the apple.
        MOVE.L    #$00010011,-(SP)              ; top 1, left 17
        MOVE.L    #$0013001E,-(SP)              ; bottom 19, right 30
        MOVEA.L   JShieldCursor,A0
        JSR       (A0)
        ; Invert the apple: 18 rows, pixels 17 to 29.
        MOVEA.L   ScrnBase,A0
        MOVE.W    ScreenRow,D0
        MOVE.L    #$00007FFC,D1                 ; 1 bit for each pixel to invert
        MOVEQ     #$11,D2
GNEFilter.row:
        ADDA.W    D0,A0                         ; the first row is row 1
        EOR.L     D1,(A0)
        DBF       D2,GNEFilter.row
        MOVEA.L   JShowCursor,A0
        JSR       (A0)
        ; Record the change in bit 7. InitWindows and DrawMenuBar set the bit to 1, because a new
        ; menu bar has the usual apple. No code in this ROM reads the bit.
        BCHG      #7,(A1)
        BCLR      #6,(A1)
        BEQ.S     GNEFilter.exit                ; not the first time
        MOVE.W    #8,-(SP)                      ; the length of the beep
        _SysBeep
GNEFilter.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; InitDispatcher                                                                            $0006DA
;
; Unpacks the trap table from ROM to RAM, and connects the dispatcher to the A-line exception. The
; packed table uses 1 byte for most traps. It gives the distance from the routine of the last trap,
; because the routines of adjacent traps are frequently near each other.
;
; Out:   none
; Uses:  D0-D3, A0-A2
; Apple: OS/TrapDispatcher/Dispatch.a:508-521, 618-696
;---------------------------------------------------------------------------------------------------
InitDispatcher:
        ; Step 1: fill the tables with the address of BadTrap.
        LEA       ToolTable,A0
        LEA       BadTrap(PC),A1
        MOVE.W    #511,D0                       ; 512 Toolbox traps
InitDispatcher.fillTool:
        MOVE.L    A1,(A0)+
        DBF       D0,InitDispatcher.fillTool
        LEA       OSTable,A0
        MOVE.W    #255,D0                       ; 256 OS traps
InitDispatcher.fillOS:
        MOVE.L    A1,(A0)+
        DBF       D0,InitDispatcher.fillOS
        ; Step 2: unpack the table. First the Toolbox traps, then the OS traps.
        MOVEA.L   ROMBase,A0
        ADDA.L    DISPOFF(PC),A0                ; the packed table
        LEA       ToolTable,A1
        MOVEA.L   ROMBase,A2                    ; the address of the last routine
        MOVE.W    #512,D0                       ; the number of Toolbox traps
        MOVEQ     #$7F,D2                       ; the mask for a 1-byte entry
        ; An entry with bit 7 clear has 2 bytes: a signed distance in words. The value 0 is the end
        ; of the table.
InitDispatcher.next:
        MOVE.B    (A0)+,D1
        BMI.S     InitDispatcher.short
        ASL.W     #8,D1
        MOVE.B    (A0)+,D1
        ADD.W     D1,D1                         ; words to bytes
        EXT.L     D1
        BEQ.S     InitDispatcher.done
InitDispatcher.add:
        ADDA.L    D1,A2
InitDispatcher.store:
        MOVE.L    A2,(A1)
InitDispatcher.skip:
        ADDQ.W    #4,A1
        SUBQ.W    #1,D0
        BNE.S     InitDispatcher.next
        ; The Toolbox table is full. The counter of -1 does not end the loop again: the entry of 0
        ; ends it.
        MOVEQ     #-1,D0
        LEA       OSTable,A1
        BRA.S     InitDispatcher.next
        ; An entry with bit 7 set has 1 byte: a positive distance in words. $80 and $FF are special.
InitDispatcher.short:
        AND.L     D2,D1
        BEQ.S     InitDispatcher.skip           ; $80: no routine, keep BadTrap
        CMP.W     D2,D1
        BEQ.S     InitDispatcher.long           ; $FF: an offset from the start of the ROM
        ADD.W     D1,D1
        BRA.S     InitDispatcher.add
        ; $FF: the next 4 bytes are the offset. They move the $7F out of D1.
InitDispatcher.long:
        MOVEQ     #3,D3
InitDispatcher.byte:
        ASL.L     #8,D1
        MOVE.B    (A0)+,D1
        DBF       D3,InitDispatcher.byte
        MOVEA.L   ROMBase,A2
        BRA.S     InitDispatcher.add
        ; Step 3: select the dispatcher for the processor. Programs from Lotus read this code to get
        ;         the address of the dispatcher (comment in Dispatch.a:524-530). Thus the 1994 ROM
        ;         contains a copy of the last part of this routine that it does not execute.
InitDispatcher.done:
        MOVE.B    CPUFlag,D1
        LEA       ATRAP68010(PC),A0
        SUBQ.B    #1,D1
        BEQ.S     InitDispatcher.install        ; 68010
        LEA       EMT1010(PC),A0
        BMI.S     InitDispatcher.install        ; 68000: the LEA did not change the flags
        LEA       ATrap68020(PC),A0             ; 68020 or newer
InitDispatcher.install:
        MOVE.L    A0,Line1010
        RTS

;---------------------------------------------------------------------------------------------------
; BadTrap                                                                                   $000768
;
; The routine for a trap that has no routine. It shows system error 12.
;
; A bug: the MOVEQ comes before SystemError saves the registers. Thus a debugger shows D0 = 12, and
; the program continues with D0 = 12. This is important for _Debugger ($A9FF) and _DebugStr ($ABFF),
; which have no routine in this ROM and thus come here. The patch of Apple for the SE saves the
; registers first. It replaces only these 2 traps (PatchSEROM.a:2504-2522, 5242-5245). The source
; of 1994 also saves the registers first.
;
; If the debugger is active (bit 7 of MacJmp), SP is 4 bytes lower at the return (see `SysErr2`).
; After a Toolbox trap the program continues with this SP. After an OS trap the trap dispatcher
; then uses incorrect data from the stack, and the program does not continue.
;
; Out:   none. If the error handler returns, the program continues after the trap
; Uses:  D0
; Name:  Apple, Dispatch.a:705
; Apple: OS/TrapDispatcher/Dispatch.a:705-708
;---------------------------------------------------------------------------------------------------
BadTrap:
        MOVEQ     #dsCoreErr,D0                 ; this replaces the D0 of the program
        BRA.W     SystemError

;---------------------------------------------------------------------------------------------------
; InitIOMgr                                                                                 $00076E
;
; Starts the Device Manager. It makes an empty table for 64 drivers and opens the drivers for the
; floppy disk and the sound. In a Classic, the call for the sound driver also installs .Screen. It
; installs .netBOOT only if the parameter RAM permits it, and .EDisk only for a start from the ROM
; disk. At the end the routine calls the installation routine of the serial drivers, in the ROM
; resource 'SERD' 0.
;
; Out:   UTableBase    the table, 4 bytes for each driver
;        UnitNtryCnt   64
; Uses:  D0, D3, A0-A2
; Apple: OS/StartMgr/StartInit.a:3267-3274, 3368-3372, 3400-3415
;---------------------------------------------------------------------------------------------------
InitIOMgr:
        MOVEQ     #64,D0
        MOVE.W    D0,UnitNtryCnt
        ASL.L     #2,D0                         ; 4 bytes for each driver
        _NewPtrSysClear
        MOVE.L    A0,UTableBase
        SUBA.W    #ioQElSize,SP                 ; a parameter block on the stack
        MOVEA.L   SP,A0
        CLR.B     ioPermssn(A0)                 ; read and write
        LEA       InitIOMgr.sonyName(PC),A1
        MOVE.L    A1,ioNamePtr(A0)
        _Open
        LEA       InitIOMgr.soundName(PC),A1
        JSR       eOpenXODrivers.L              ; open .Sound, and the new drivers that are necessary
        ADDA.W    #ioQElSize,SP
        SUBQ.W    #4,SP
        MOVE.L    #'SERD',-(SP)
        CLR.W     -(SP)
        MOVE.W    #-1,RomMapInsert              ; look only in the ROM
        _GetResource
        MOVE.L    (SP)+,D0
        BEQ.S     InitIOMgr.exit                ; not found
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0
        JSR       (A0)                          ; the installation routine
InitIOMgr.exit:
        RTS
InitIOMgr.sonyName:
        DC.B      5,'.Sony'
InitIOMgr.soundName:
        DC.B      6,'.Sound'
        DC.B      $20

;---------------------------------------------------------------------------------------------------
; InitMemMgr                                                                                $0007CA
;
; Sets the constants of the Memory Manager.
;
; Out:   none
; Uses:  none
;---------------------------------------------------------------------------------------------------
InitMemMgr:
        MOVE.L    #$FFFFFF,Lo3Bytes             ; the mask for the 24 address bits of the 68000. The high byte of a master pointer contains flags
        MOVE.L    #1024,MinStack                ; the minimum stack
        MOVE.L    #8192,DefltStack              ; the usual stack
        CLR.W     MMDefFlags
        RTS

;---------------------------------------------------------------------------------------------------
; InitRSRCMgr                                                                               $0007E8
;
; Starts the Resource Manager with the map of the ROM. No System file is open at this time.
;
; Out:   none
; Uses:  D0, A0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:1011-1027
;---------------------------------------------------------------------------------------------------
InitRSRCMgr:
        ST        SysMap                        ; negative: not initialized
        CLR.L     TopMapHndl                    ; no open files
        CLR.W     -(SP)                         ; space for the result
        _InitResources
        ADDQ.W    #2,SP                         ; ignore the result
        RTS

;---------------------------------------------------------------------------------------------------
; InitTimerMgr                                                                              $0007F8
;
; Makes the variables of the Time Manager: 8 bytes for its data, and the queue of its tasks after
; them.
;
; Out:   TimeVars   the block, 18 bytes in the system heap
; Uses:  D0, A0, A1
;---------------------------------------------------------------------------------------------------
InitTimerMgr:
        MOVEQ     #18,D0
        _NewPtrSysClear
        MOVE.L    A0,TimeVars
        LEA       MSQueue(A0),A1                ; the queue
        JSR       InitQueue(PC)
        RTS

;---------------------------------------------------------------------------------------------------
; BootMe                                                                                    $00080A
;
; Boots the system from a disk. The boot blocks of the disk contain the names of all files and the
; sizes of all tables. This code has no constants for them. After an error it ejects the disk and
; goes back to BootRetry. At the end it starts the startup application or the Finder.
;
; In:    A5.L  the address for the QuickDraw globals
;        A6.L  $400 bytes above SP. The memory around it has these parts:
;              -$400(A6)  SP, also the parameter block for all file calls
;              -$200(A6)  the GrafPort of DrawBeepScreen
;              0(A6)      the boot blocks, 1024 bytes
;              $400(A6)   the buffer for an open file
;              $800(A6)   the image of the startup screen
; Out:   does not return
; Uses:  all
; Apple: OS/StartMgr/StartBoot.a:292-399 (only the first and the last part. The 1994 ROM does the
;        other steps from the disk)
; Map:   MYBOOT and BOOTME
;---------------------------------------------------------------------------------------------------
BootMe:
MYBOOT:
        BSR.W     FindStartupDevice             ; waits for a disk with boot blocks, and reads them
        ; Step 1: the boot blocks can contain code. The first mark for this is version $44. The
        ;         newer mark is bits 7 and 6 of the version.
        MOVE.B    bbVersion(A6),D1
        CMPI.B    #bbOldExecVers,D1
        BEQ.S     BootMe.runBootBlocks
        ANDI.B    #$C0,D1
        CMPI.B    #$C0,D1
        BNE.S     BootMe.heapSize
BootMe.runBootBlocks:
        JSR       bbEntry(A6)
        ; Step 2: the end of the system heap. Boot blocks of version $14 or less get 96 KB.
BootMe.heapSize:
        MOVE.L    #$18000,D0
        MOVE.W    bbVersion(A6),D1
        CMPI.W    #bbOldVers,D1
        BLS.S     BootMe.fromStart
        ; New boot blocks (bit 15) can give a relative size (bit 13): a fraction of MemTop, plus a
        ; constant. The code adds it to the current end.
        BTST      #$F,D1
        BEQ.S     BootMe.absolute
        BTST      #$D,D1
        BEQ.S     BootMe.absolute
        SUBQ.W    #4,SP                         ; space for the result
        MOVE.L    MemTop,-(SP)
        MOVE.L    bbSysHeapFract(A6),-(SP)
        DC.W      $A84A                         ; _FracMul: MemTop * the fraction
        MOVE.L    (SP)+,D0
        ADD.L     bbSysHeapExtra(A6),D0
        MOVEA.L   SysZone,A0
        MOVEA.L   bkLim(A0),A0                  ; the current end
        ADDA.L    D0,A0
        BRA.S     BootMe.limit
        ; All other boot blocks give the full size of the heap.
BootMe.absolute:
        MOVE.L    bbSysHeapSize(A6),D0
BootMe.fromStart:
        MOVEA.L   SysZone,A0
        ADDA.L    D0,A0
        ; The heap must stay $2000 bytes below the stack.
BootMe.limit:
        MOVEA.L   SP,A1
        SUBA.W    #$2000,A1
        CMPA.L    A1,A0
        BLS.S     BootMe.setHeap
        MOVEA.L   A1,A0
BootMe.setHeap:
        _SetApplBase                            ; the system heap expands to A0
        MOVE.L    SysZone,TheZone
        ; Step 3: the event queue and the file system. The boot blocks give the number of events and
        ;         of open files.
        MOVE.W    bbCntEvts(A6),D0
        _InitEvents
        MOVE.W    bbCntFCBs(A6),D0
        _InitFS
        ; Step 4: mount the startup volume.
        LEA       MyIOPBA6(A6),A0
        MOVE.W    BootDrive,ioDrvNum(A0)
        _MountVol
        BNE.W     BootMe.tryAgain               ; eject, and try again
        ; The Finder data of the volume contains 2 folder numbers: the folder of the System file,
        ; and the folder of the startup application.
        CLR.L     ioNamePtr(A0)
        CLR.W     ioVolIndex(A0)
        ; An MFS volume has no folders, but HGetVInfo gives no error for it, and it does not write
        ; ioVFndrInfo. Then the 2 numbers are data that was on the stack before. This has no effect:
        ; OpenWD ignores the number for an MFS volume and gives the volume.
        _HGetVInfo
        BNE.S     BootMe.noFolders              ; an error: no folders
        MOVEA.L   ioVFndrInfo+4(A0),A4          ; the folder of the startup application, for step 10
        MOVE.L    ioVFndrInfo(A0),D0            ; the folder of the System file
        BSR.W     SetBootFolder
BootMe.noFolders:
        LEA       SysResName,A1
        LEA       bbSysName(A6),A0
        MOVEQ     #$10,D0
        _BlockMove
        ; Step 5: the startup screen. The file is only a bitmap of the screen, 512 by 342 pixels.
        LEA       bbScreenName(A6),A1
        MOVEQ     #1,D3                         ; read the file to $800(A6)
        BSR.W     LoadBootFile
        SNE       D7                            ; D7 = 0 stops the alerts of BootAlert, because they hide the picture
        BNE.S     BootMe.openSystem             ; no such file
        ; Make a BitMap on the stack, and copy it to the screen.
        MOVE.L    #$01560200,-(SP)              ; bottom 342, right 512
        CLR.L     -(SP)                         ; top 0, left 0
        MOVE.W    ScreenRow,-(SP)               ; rowBytes
        PEA       MyScrnImA6(A6)                ; baseAddr
        LEA       portBits+MyPortA6(A6),A2      ; portBits of the GrafPort
        MOVE.L    SP,-(SP)                      ; from this BitMap
        PEA       (A2)                          ; to the screen
        PEA       $E(SP)                        ; bounds of the first BitMap
        PEA       bounds(A2)                    ; bounds of the screen
        CLR.W     -(SP)                         ; srcCopy
        CLR.L     -(SP)                         ; no mask
        _CopyBits
        ADDA.W    #$E,SP                        ; remove the BitMap
        ; Step 6: open the System file.
BootMe.openSystem:
        SUBQ.W    #2,SP                         ; space for the result
        CLR.L     ResErrProc
        _InitResources
        TST.W     (SP)+
        BPL.S     BootMe.haveSystem             ; the file number is not negative: open
        LEA       MyIOPBA6(A6),A0
        CLR.L     ioNamePtr(A0)
        _UnmountVol
        JMP       BootMe.tryAgain(PC)
        ; Keep the table of the system alerts. SysError uses it for the first alert.
BootMe.haveSystem:
        SUBQ.W    #4,SP
        MOVE.L    #'DSAT',-(SP)
        CLR.W     -(SP)
        _GetResource
        MOVE.L    (SP)+,D5
        BNE.S     BootMe.haveTable              ; found
        MOVEQ     #0,D7                         ; no table: no alerts
        BRA.S     BootMe.welcome
BootMe.haveTable:
        MOVEA.L   D5,A0
        MOVE.L    (A0),DSAlertTab
BootMe.welcome:
        _InitFonts
        MOVEQ     #dsGreeting,D0                ; "Welcome to Macintosh"
        BSR.W     BootAlert
        ; Step 7: the memory above BufPtr. A flag in the boot blocks can keep this memory for the
        ;         alternative sound buffer ($600 bytes), or for that and the alternative screen
        ;         buffer (32 KB in all).
        MOVE.L    #$600,D0
        MOVE.W    bbPageFlags(A6),D1
        BEQ.S     BootMe.debugger               ; 0: none of them
        BPL.S     BootMe.takePage2              ; positive: only the sound buffer
        MOVEQ     #1,D0                         ; D0 = $8000 with short instructions
        ROR.W     #1,D0
BootMe.takePage2:
        SUB.L     D0,BufPtr
        ; Step 8: the debugger, below BufPtr. It can be in 2 files. Without the first file, the code
        ;         ignores the other one.
BootMe.debugger:
        SUBI.L    #$400,BufPtr                  ; space for the debugger
        LEA       bbDbg1Name(A6),A1
        BSR.W     LoadDebugger
        BEQ.S     BootMe.haveDebugger
        ADDI.L    #$400,BufPtr                  ; no debugger: give the space back
        BRA.S     BootMe.systemCode
BootMe.haveDebugger:
        JSR       (A1)                          ; the debugger must move BufPtr below its own code
        MOVEQ     #dsMacsBugInstalled,D0
        BSR.W     BootAlert
        LEA       bbDbg2Name(A6),A1
        BSR.W     LoadDebugger
        BNE.S     BootMe.systemCode
        JSR       (A1)
        MOVEQ     #dsDisassemblerInstalled,D0
        BSR.W     BootAlert
        ; Step 9: code from the System file. First the data fork, which is one block of code without
        ;         a name.
BootMe.systemCode:
        LEA       SysResName,A1
        MOVEQ     #-1,D3                        ; read the file to the system heap
        BSR.W     LoadBootFile
        BNE.S     BootMe.devices
        JSR       (A1)
BootMe.devices:
        BSR.W     InitADBDrvr
        BSR.W     MouseInit                     ; the mouse speed from the parameter RAM
        ; This releases the alert table, but DSAlertTab continues to point to it. If SysError uses
        ; it after this, the memory can contain other data.
        MOVE.L    D5,-(SP)
        _ReleaseResource
        MOVEQ     #$C,D0                        ; the parameters for the next application
        _NewHandle +$0600                       ; SYS and CLEAR
        MOVE.L    A0,AppParmHandle
        _InitApplZone
        _RDrvrInstall
        ; The code of the INIT resources 0 to 35. BootTmp8 keeps A5 and A6, thus an INIT can change
        ; them. It must not change D6, the counter, and A4, the folder for step 10.
        MOVEQ     #0,D6
BootMe.nextINIT:
        MOVEM.L   A5-A6,BootTmp8
        SUBQ.W    #4,SP
        MOVE.L    #'INIT',-(SP)
        MOVE.W    D6,-(SP)
        _GetResource
        MOVE.L    (SP)+,D7
        BEQ.S     BootMe.afterINIT              ; no INIT with this number
        MOVE.L    D7,-(SP)
        _DetachResource                         ; the code stays after its file closes
        MOVEA.L   D7,A0
        MOVE.L    (A0),D0
        AND.L     Lo3Bytes,D0                   ; remove the flags from the address
        MOVEA.L   D0,A0
        JSR       (A0)
BootMe.afterINIT:
        MOVEM.L   BootTmp8,A5-A6
        ADDQ.W    #1,D6
        CMPI.W    #36,D6
        BLT.S     BootMe.nextINIT
        PEA       MyPortA6(A6)
        _ClosePort                              ; the GrafPort of the boot
        MOVEQ     #2,D0                         ; D0 = $20000, 128 KB
        SWAP      D0
        _PurgeMem +$0400                        ; SYS: make free space in the system heap
        ; Enable the track cache of the floppy disk driver (control code 9).
        LEA       MyIOPBA6(A6),A0
        ; This instruction uses SP, and the others use A0. SP and A0 are equal here only if all code
        ; from the disk kept SP correct.
        MOVE.W    #-5,ioRefNum(SP)              ; the .Sony driver
        MOVE.W    #9,csCode(A0)
        MOVE.W    #$FF01,csParam(A0)            ; enable the cache, and install it
        _Control
        ; Step 10: start the first application. The names of the clipboard file and of the Finder
        ;          come from the boot blocks.
        LEA       bbScrapName(A6),A0
        LEA       ScrapTag,A1
        MOVE.L    A1,ScrapName
        MOVEQ     #$10,D0
        _BlockMove
        LEA       bbShellName(A6),A0
        LEA       FinderName,A1
        MOVEQ     #$10,D0
        _BlockMove
        CLR.W     CurApRefNum                   ; no application is open
        LEA       MyIOPBA6(A6),A0
        CLR.L     ioNamePtr(A0)
        _GetVol
        MOVE.W    ioVRefNum(A0),BootDrive       ; from here BootDrive is a volume or a folder, not a drive
        MOVE.L    A4,D0                         ; the folder of the startup application
        BSR.W     SetBootFolder
        LEA       bbHelloName(A6),A3
        BSR.S     FindBootFile
        BEQ.S     BootMe.launch                 ; found
        LEA       bbShellName(A6),A3            ; if not, the Finder
        BSR.S     FindBootFile
        BNE.S     BootMe.noFinder
        ; Put the parameters for Launch on the stack: the address of the name, and zeros for all
        ; others.
BootMe.launch:
        CLR.W     -(SP)
        CLR.L     -(SP)
        MOVE.L    A3,-(SP)
        MOVEA.L   SP,A0
        _Launch
BootMe.noFinder:
        MOVEQ     #dsFinderErr,D0
        _SysError
        _Debugger
        ; The boot is not possible. Eject the disk, and look for a different one. If the code comes
        ; from .noFinder, BootDrive is a volume or a folder and not a drive. Then the eject and the
        ; bit in BootMask are not for the startup drive. This occurs only if _SysError and _Debugger
        ; return.
BootMe.tryAgain:
        LEA       MyIOPBA6(A6),A0
        MOVE.W    BtDskRfn,ioRefNum(A0)         ; the driver of the startup disk
        MOVE.W    #ejectCode,csCode(A0)
        MOVE.W    BootDrive,D3
        MOVE.W    D3,ioDrvNum(A0)
        _Control
        BNE.S     BootMe.skipDrive              ; the drive cannot eject
        CMPI.W    #-2,BtDskRfn                  ; the HD20 driver: a hard disk that accepts an eject
        BNE.S     BootMe.retry
        ; A hard disk stays in its drive. Remove the drive from BootMask, or the same boot starts
        ; again without end.
BootMe.skipDrive:
        MOVE.W    BootMask,D0
        BCLR      D3,D0
        MOVE.W    D0,BootMask
BootMe.retry:
        BRA.W     BootRetry

;---------------------------------------------------------------------------------------------------
; BootAlert                                                                                 $000A84
;
; Shows one of the boot alerts with SysError. It shows no alert when there is a startup screen, or
; when there is no alert table.
;
; In:    D0.W  the alert number
;        D7.B  0 = no alerts
; Out:   none
; Uses:  none
; Name:  ours
;---------------------------------------------------------------------------------------------------
BootAlert:
        TST.B     D7
        BEQ.S     BootAlert.exit
        _SysError
BootAlert.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; FindBootFile                                                                              $000A8C
;
; Looks for a file in the current folder.
;
; In:    A3.L  the name
;        A6.L  as in BootMe
; Out:   Z     set: the file is there
;        D0.W  the result of GetFileInfo
; Uses:  D0, A0, and what the routines in FSQueueHook and DskSwtchHook change
; Name:  ours
;---------------------------------------------------------------------------------------------------
FindBootFile:
        LEA       MyIOPBA6(A6),A0
        CLR.W     ioVRefNum(A0)                 ; the default volume
        CLR.L     ioFileType(A0)                ; ioVersNum has this offset too. It also clears ioFDirIndex: look for the name
        MOVE.L    A3,ioNamePtr(A0)
        _GetFileInfo
        RTS

;---------------------------------------------------------------------------------------------------
; LoadDebugger                                                                              $000AA0
;
; Reads a debugger file to the memory directly below BufPtr. It sets D3 and continues in
; LoadBootFile.
;
; In:    A1.L  the name
;        A6.L  as in BootMe
; Out:   as LoadBootFile
; Uses:  D0, D2-D4, D6, A0-A2
; Name:  ours
;
;---------------------------------------------------------------------------------------------------
LoadDebugger:
        MOVEQ     #0,D3

;---------------------------------------------------------------------------------------------------
; LoadBootFile                                                                              $000AA2
;
; Reads the data fork of a file for the boot. D3 selects the memory for it. If the file contains
; code, the routine ignores its first 512 bytes. The cause is the Lisa Workshop, the system that
; Apple used before (MPW 2.0 Reference, page 11-3, about MacsBug). It reads all bytes of a startup
; screen.
;
; In:    A1.L  the name
;        A6.L  as in BootMe
;        D3.W  0 = to the memory directly below BufPtr
;              positive = all bytes to $800(A6)
;              negative = to a new block in the system heap
; Out:   Z     set: good
;        D0.W  0, or an error number that is not 0
;        A1.L  the address of the data
; Uses:  D0, D2, D4, D6, A0-A2
; Name:  ours
;---------------------------------------------------------------------------------------------------
LoadBootFile:
        LEA       MyIOPBA6(A6),A0
        MOVEQ     #-1,D2                        ; the result, if an error occurs
        ; Fill the parameter block from ioNamePtr up.
        LEA       ioNamePtr(A0),A2
        MOVE.L    A1,(A2)+
        CLR.L     (A2)+                         ; ioVRefNum and ioRefNum: the default folder
        CLR.B     (A2)+                         ; ioVersNum
        MOVE.B    #fsRdPerm,(A2)+               ; ioPermssn
        PEA       MyOwnBufA6(A6)                ; the file buffer. With it, Open does not use the heap
        MOVE.L    (SP)+,(A2)
        _Open
        BNE.S     LoadBootFile.exit             ; no such file
        _GetEOF
        BNE.S     LoadBootFile.close
        MOVE.L    (A2)+,D4                      ; A2 is at ioLEOF, the same field as the file buffer
        MOVEQ     #2,D6                         ; D6 = 512 with short instructions
        ASL.W     #8,D6
        SUB.L     D6,D4                         ; the length without the first 512 bytes
        TST.W     D3
        BMI.S     LoadBootFile.toHeap
        BNE.S     LoadBootFile.toScreenBuffer
        MOVEA.L   BufPtr,A1                     ; A1 = BufPtr - the length
        SUBA.L    D4,A1
LoadBootFile.read:
        LEA       MyIOPBA6(A6),A0
        LEA       ioBuffer(A0),A2
        MOVE.L    A1,(A2)+
        MOVE.L    D4,(A2)+                      ; ioReqCount
        ADDQ.W    #4,A2                         ; ignore ioActCount
        MOVE.W    #fsFromStart,(A2)+            ; ioPosMode
        MOVE.L    D6,(A2)                       ; ioPosOffset
        _Read
        BNE.S     LoadBootFile.close
        MOVEQ     #0,D2                         ; good
LoadBootFile.close:
        LEA       MyIOPBA6(A6),A0
        _Close
LoadBootFile.exit:
        MOVE.W    D2,D0                         ; also sets the flags
        RTS
        ; The startup screen: put the 512 bytes back, and read from 0.
LoadBootFile.toScreenBuffer:
        LEA       MyScrnImA6(A6),A1
        ADD.L     D6,D4
        MOVEQ     #0,D6
        BRA.S     LoadBootFile.read
        ; The System file: make a block of the correct length.
LoadBootFile.toHeap:
        MOVE.L    D4,D0
        _NewPtrSys
        MOVE.W    D0,D2                         ; the result, if there is no memory
        BNE.S     LoadBootFile.close
        MOVEA.L   A0,A1
        BRA.S     LoadBootFile.read

;---------------------------------------------------------------------------------------------------
; SetBootFolder                                                                             $000B12
;
; Makes a folder the default folder. It opens a working directory for the folder, with the name of
; the Finder ('ERIK') as its owner. Without a folder it has no effect.
;
; In:    D0.L  the number of the folder, or 0
;        A6.L  as in BootMe, with the volume in ioVRefNum of the parameter block
; Out:   none
; Uses:  D0, A0
; Name:  ours
;---------------------------------------------------------------------------------------------------
SetBootFolder:
        TST.L     D0
        BEQ.S     SetBootFolder.exit
        LEA       MyIOPBA6(A6),A0
        MOVE.L    D0,ioWDDirID(A0)
        CLR.L     ioNamePtr(A0)
        MOVE.L    #'ERIK',ioWDProcID(A0)
        MOVEQ     #1,D0                         ; selector 1: OpenWD
        _HFSDispatch
        BNE.S     SetBootFolder.exit
        _SetVol
SetBootFolder.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; MouseInit                                                                                 $000B34
;
; Sets the speed of the mouse. The parameter RAM contains a number from 0 to 4, and the 'mcky'
; resource with this number contains the 8 limits for the mouse routine. InitCrsrMgr gives the
; default limits.
;
; In:    SPVolCtl      bits 2-0 = sound volume, bits 6-3 = mouse speed, bit 7 = the alarm is on
;        MickeyBytes   the block for the mouse speed
; Out:   none
; Uses:  D0, A0, A1
; Apple: OS/Mouse.a:83-121 (the same task)
;---------------------------------------------------------------------------------------------------
MouseInit:
        MOVEQ     #0,D0
        ; This is an error: the shift does not remove bit 7. If the alarm is on, the number is 16 or
        ; more. Then the code below sets the mouse speed to 2, and it also clears bit 7, which stops
        ; the alarm. The 1994 source removes bit 7 first (Mouse.a:87).
        MOVE.B    SPVolCtl,D0
        LSR.B     #3,D0
        CMPI.B    #4,D0
        BLE.S     MouseInit.haveID              ; a good number
        ; A bad number: use 2, and correct SPVolCtl.
        MOVE.L    D3,-(SP)
        MOVE.W    #2,D0
        MOVE.W    D0,D3
        ANDI.B    #7,SPVolCtl                   ; keep only the sound volume
        LSL.B     #3,D3
        OR.B      D3,SPVolCtl
        MOVE.L    (SP)+,D3
MouseInit.haveID:
        SUBQ.W    #4,SP
        MOVE.L    #'mcky',-(SP)
        MOVE.W    D0,-(SP)
        _GetResource
        MOVE.L    (SP)+,D0
        BEQ.S     MouseInit.exit                ; not found: keep the default limits
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0
        MOVEA.L   MickeyBytes,A1
        ADDA.W    #mckTable,A1                  ; the limits are the last 8 bytes of the block
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0),(A1)
MouseInit.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; InitFS                                                                                    $000B7A
;
; Starts the file system. It makes the tables for open files and for working directories, a stack,
; the default search path and 3 disk caches. The first error stops it, and it does not release the
; memory.
;
; In:    D0.W  the number of open files, from the boot blocks. A machine with more than 128 KB gets
;        4 times this number
; Out:   D0.W  0 = good, -1 = not sufficient memory
; Uses:  D0-D2, A0-A2
; Apple: OS/HFS/TFS.a:1304-1432
;---------------------------------------------------------------------------------------------------
InitFS:
        TST.W     FSFCBLen
        BPL.W     InitFS.good                   ; not negative: the file system is there
        MOVE.W    #$5E,FSFCBLen                 ; the length of one entry for an open file, 94 bytes
        LEA       FileVars,A0
        MOVEQ     #$50,D1
InitFS.clear:
        CLR.W     (A0)+                         ; 81 words
        DBF       D1,InitFS.clear
        MOVE.W    #2,DrMstrBlk
        CMPI.W    #2,MemTop                     ; the high word of MemTop: 2 = 128 KB
        BLE.S     InitFS.haveCount
        LSL.W     #2,D0
InitFS.haveCount:
        MOVE.W    D0,D2
        ; The table of open files (FCBs). Its first word is its length.
        MULU.W    #94,D0
        ADDQ.W    #2,D0
        MOVE.W    D0,D1
        _NewPtrSysClear
        BNE.W     InitFS.noMemory
        MOVE.W    D1,(A0)
        MOVE.L    A0,FCBSPtr
        ; The table of working directories, with the same number of entries.
        MULU.W    #WDCBLen,D2
        MOVE.L    D2,D0
        ADDQ.W    #2,D0
        MOVE.W    D0,D1
        _NewPtrSysClear
        BNE.W     InitFS.noMemory
        MOVE.W    D1,(A0)
        MOVE.L    A0,WDCBsPtr
        ; Switcher must change this table with each application. The list for Switcher has 16-bit
        ; addresses. An entry with a 32-bit address has the address inverted: it is negative, and
        ; this shows the difference.
        MOVEA.L   SwitcherTPtr,A2
        MOVE.W    WDCBSWOS(PC),D0
        MOVE.L    A0,0(A2,D0.W)
        NOT.L     0(A2,D0.W)
        MOVE.W    D1,swLength(A2,D0.W)          ; the length
        ; The stack of the file system: $500 bytes, and $10 bytes above it. HFSStkTop points to the
        ; end of the $500 bytes.
        MOVE.L    #$510,D0
        _NewPtrSysClear
        BNE.S     InitFS.noMemory
        ADDA.W    #$500,A0
        MOVE.L    A0,HFSStkTop
        ; The search path (PMSP): a header of 6 bytes, then the length, then the entries.
        MOVEQ     #PMSPSize,D0
        _NewPtrSysClear
        BNE.S     InitFS.noMemory
        MOVE.W    PMSPSWOS(PC),D0
        MOVE.L    A0,0(A2,D0.W)
        NOT.L     0(A2,D0.W)
        ADDQ.L    #SPHdrSize,A0
        MOVEQ     #50,D0
        MOVE.W    D0,(A0)
        MOVE.L    A0,PMSPPtr
        ; The 3 caches. Each InitCache gets the number of blocks in D0 and the size of a block in
        ; D1.
        MOVE.W    #512,D1
        MOVEQ     #1,D0                         ; the volume bitmaps: 1 block
        JSR       InitCache.L
        BNE.S     InitFS.noMemory
        MOVE.L    A1,SysBMCPtr
        MOVEQ     #1,D0                         ; the volume data: 2 blocks, or 1 in a 128 KB machine
        CMPI.W    #2,MemTop
        BLE.S     InitFS.volumeCache
        MOVEQ     #2,D0
InitFS.volumeCache:
        JSR       InitCache.L
        BNE.S     InitFS.noMemory
        MOVE.L    A1,SysVolCPtr
        MOVEQ     #4,D0                         ; the catalogs: 16 blocks, or 4 in a 128 KB machine
        CMPI.W    #2,MemTop
        BLE.S     InitFS.catalogCache
        MOVEQ     #$10,D0
InitFS.catalogCache:
        JSR       InitCache.L
        BNE.S     InitFS.noMemory
        MOVE.L    A1,SysCtlCPtr
        LEA       DSHook(PC),A0
        MOVE.L    A0,DskSwtchHook               ; tells the user to put a disk into the drive
InitFS.good:
        MOVEQ     #0,D0
        RTS
InitFS.noMemory:
        MOVEQ     #-1,D0
        RTS

;---------------------------------------------------------------------------------------------------
; InitEvents                                                                                $000C64
;
; Makes the event queue. Each element has 22 bytes. It fills all elements with $FF.
;
; In:    D0.W  the number of events that the queue can hold
; Out:   D0.W  the result of NewPtr. The routine does not examine it
; Uses:  D0-D2, A0, A1
; Apple: OS/OSEventMgr.a:159-182
;---------------------------------------------------------------------------------------------------
InitEvents:
        MOVE.W    D0,D2
        MOVEQ     #evtQBlkSize,D0
        MULU.W    D2,D0
        MOVE.L    D0,D1
        _NewPtrSysClear
        ; Fill the low-memory variables from the top down: EvtBufCnt, EventQueue, SysEvtBuf and
        ; SysEvtMask.
        LEA       EvtBufCnt,A1
        SUBQ.W    #1,D2
        MOVE.W    D2,(A1)
        CLR.L     -(A1)                         ; the last element: none
        CLR.L     -(A1)                         ; the first element: none
        CLR.W     -(A1)                         ; the queue flags
        MOVE.L    A0,-(A1)                      ; SysEvtBuf
InitEvents.fill:
        NOT.W     (A0)+                         ; from 0 to $FFFF
        SUBQ.W    #2,D1
        BNE.S     InitEvents.fill
        MOVE.W    #$FFEF,-(A1)                  ; SysEvtMask: all events but key up
        CLR.W     KeyLast                       ; no key is down
        RTS
