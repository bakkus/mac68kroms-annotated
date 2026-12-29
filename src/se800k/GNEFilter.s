; GNEFilter.s
; Flashes the apple in the menu bar after the alarm
; $000666-$0006DA
;
; This introduction is about the 10 files from GNEFilter.s to InitEvents.s.
;
; These files have the second half of the start of the Macintosh. MYROM.s has the first half, and
; shows the full order of the start. There are 3 groups of routines here:
;
;     for BootRetry   InitDispatcher, InitIOMgr, InitMemMgr, InitRSRCMgr, InitTimerMgr
;     the boot        BootMe, with its small routines and the traps _InitFS and _InitEvents
;     after the boot  GNEFilter, for each GetNextEvent, and BadTrap, for a trap without a routine
;
; TRAPS. The ROM has the addresses of all trap routines in a packed table (DSPTABLE.s).
; InitDispatcher unpacks it to 2 tables in RAM: OSTable ($0400, 256 entries) and ToolTable ($0E00,
; 512 entries). The dispatcher uses only the tables in RAM. Thus a program or a System file can
; replace the routine of each trap.
;
; BOOT BLOCKS. BootMe starts the system from a disk. FindStartupDevice finds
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
; disk, thus BootMe clears its bit too. In the Classic, the ROM disk also accepts the eject.
; BootMask has no bit for the ROM disk, thus it cannot reject that drive.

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
        MOVEA.L   menu1Size(A0),A0              ; the first menu in the list, after its header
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
