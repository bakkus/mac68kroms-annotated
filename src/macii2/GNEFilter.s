; GNEFilter.s
; Flashes the apple in the menu bar after the alarm
; $000C3E-$000D0A
;
; This introduction is about the 15 files from GNEFilter.s to InitEvents.s.
;
; These files have the second half of the start of the Macintosh. MYROM.s has the first half,
; and shows the full order of the start. There are 3 groups of routines here:
;
;     for BootRetry   InitDispatcher, InitIOMgr, InitMemMgr, InitRSRCMgr, INITSLOTS, InitTimerMgr.
;     the boot        BootMe, with its small routines and the traps _InitFS and _InitEvents.
;     after the boot  GNEFilter, for each GetNextEvent, and BadTrap, for a trap without a routine.
;
; TRAPS. The ROM has the addresses of all trap routines in a packed table (DSPTABLE.s).
; InitDispatcher unpacks it to 2 tables in RAM: OSTable ($0400, 256 entries) and ToolTable ($0E00,
; 1024 entries). The dispatcher uses only the tables in RAM. Thus a program or a System file can
; replace the routine of each trap. Many routines of this ROM call through these tables without the
; dispatcher: JSR ([$1480]) calls the routine of _GetResource.
;
; SLOTS. INITSLOTS prepares the work with the NuBus cards. Its order is: the queues for the slot
; interrupts and for the vertical blanks, the Deferred Task Manager, and the Slot Manager. The Slot
; Manager executes the first start code of each card (SREADBYTE.s). The drivers of the cards
; come later: InitIOMgr opens the driver of the main screen, and OPENSLOTS opens all others in step
; 7 of the boot. The error code of INITSLOTS is $1F.
;
; BOOT BLOCKS. BootMe starts the system from a disk. FindStartupDevice finds
; the disk and puts its first 1024 bytes at A6. They start with a record that controls the boot:
;
;     0    the signature 'LK'.
;     2    bbEntry        code. BootMe calls it only if bbVersion tells this.
;     6    bbVersion      high byte $44, or bits 15 and 14 set: call the code at bbEntry.
;                         Bits 15 and 13 set: the size of the system heap is relative.
;     8    bbPageFlags    the use of the other sound and screen buffers. BootMe ignores it, because
;                         the screen and the sound are not in the RAM of this machine.
;     $A   7 names of 16 bytes: the System file, the Finder, 2 debugger files, the startup screen,
;                         the startup application, the clipboard file.
;     $7A  bbCntFCBs      the number of open files, for InitFS. InitFS makes 4 times this number.
;     $7C  bbCntEvts      the number of events in the queue, for InitEvents.
;     $86  bbSysHeapSize  the size of the system heap.
;     $8C  bbSysHeapExtra and, at $90, bbSysHeapFract: the relative size.
;
; THE BOOT. BootMe has 10 steps, with a comment above each one. The startup screen of step 5 is a
; picture, 'PICT' 0, or a bitmap of 512 by 342 pixels. It goes to the middle of the screen, because
; the size of a screen is not constant here. In step 7, code from the System file changes the
; system: the data fork of the file is one block of code. In step 8 come the 'INIT' resources 0 to
; 35. Before each one, the system heap gets 16 KB of free space. Step 10 starts the startup
; application of the boot blocks. If this file is not there, it starts the Finder.
;
; AFTER AN ERROR. If the volume does not mount or has no System file, BootMe ejects the disk and
; goes back to BootRetry. If the drive cannot eject, BootMe clears the bit of this drive in
; BootMask. The next search then ignores a floppy or SCSI drive, but not a disk on a card.
;
; FAULTS. GNEFilter has a fault.

;---------------------------------------------------------------------------------------------------
; GNEFilter                                                                                 $000C3E
;
; Flashes the apple in the menu bar after the alarm. GetNextEvent calls this routine for each event
; through JGNEFilter. OneSecInt clears bit 5 of AlarmState each second. Thus the routine inverts the
; apple one time in a second. It beeps only the first time. It draws with QuickDraw, because the
; screen can have more than 1 bit for each pixel.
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
        BNE.W     GNEFilter.exit                ; wait for the next second
        MOVEQ     #3,D0                         ; bits 1 and 0
        AND.B     (A1),D0
        BNE.W     GNEFilter.exit                ; no alarm, or the flashes are off
        TST.B     WWExist
        BNE.W     GNEFilter.exit                ; no windows: $FF until InitWindows
        MOVE.L    MenuList,D0
        BEQ.W     GNEFilter.exit                ; no menu bar
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0
        TST.W     (A0)
        BLE.W     GNEFilter.exit                ; no menus in the bar
        ; The first menu must be the apple menu: a title with 1 character, $14, the apple.
        MOVEA.L   menu1Size(A0),A0              ; the first menu in the list, after its header
        MOVEA.L   (A0),A0
        CMPI.W    #$114,menuData(A0)            ; the title
        BNE.W     GNEFilter.exit                ; a different menu
        ; Keep the clip region of the current port. The code then changes the clip region of
        ; WMgrPort to its portRect, and does not put the old one back. InitWindows gives
        ; WMgrPort a very large clip region.
        SUBQ.W    #4,SP                         ; space for the region
        _NewRgn
        MOVE.L    (SP),-(SP)
        _GetClip                                ; the region stays on the stack
GNEOldClip:
        SUBQ.W    #4,SP                         ; space for the current port
        MOVE.L    SP,-(SP)
        _GetPort
        MOVE.L    WMgrPort,-(SP)
        _SetPort
        MOVEA.L   WMgrPort,A0
        PEA       portRect(A0)                  ; the rectangle of the main screen
        _ClipRect
        ; Make a rectangle in the first title. It starts 6 pixels after the left side of the title,
        ; and ends 2 pixels before the next title. Its top is 2 pixels below the top of the bar.
        MOVEA.L   WMgrPort,A0
        MOVEA.L   MenuList,A1
        MOVEA.L   (A1),A1
        MOVE.W    #6,D1                         ; the offset of the first menu in the list
        SUBQ.W    #8,SP
        MOVEQ     #2,D0
        ADD.W     portRect+top(A0),D0
        MOVE.W    D0,(SP)                       ; top
        MOVE.W    4(A1,D1.W),D0                 ; the left side of the first title
        ADDQ.W    #6,D0
        ADD.W     portRect+left(A0),D0
        MOVE.W    D0,left(SP)
        CMP.W     (A1),D1                       ; is it the last menu too?
        BEQ.S     GNEFilter.lastMenu
        MOVE.W    $A(A1,D1.W),D0                ; no: the left side of the next title
        BRA.S     GNEFilter.haveRight
GNEFilter.lastMenu:
        MOVE.W    2(A1),D0                      ; the right side of the last title
GNEFilter.haveRight:
        SUBQ.W    #2,D0
        ADD.W     portRect+left(A0),D0
        MOVE.W    D0,right(SP)
        MOVE.W    MBarHeight,D0
        SUBQ.W    #1,D0                         ; not the line below the bar
        ADD.W     portRect+top(A0),D0
        MOVE.W    D0,bottom(SP)
        MOVE.L    SP,-(SP)
        _InverRect                              ; from the usual apple to the inverted one, or back
        ADDQ.W    #8,SP
        _SetPort                                ; the port at the entry
        MOVE.L    (SP),-(SP)                    ; its clip region
        _SetClip
        _DisposRgn
        LEA       AlarmState,A1
        ; Record the change in bit 7. InitWindows and DrawMenuBar set the bit to 1, because a new
        ; menu bar has the usual apple. No code in this ROM reads the bit.
        BCHG      #7,(A1)
        BCLR      #6,(A1)
        BEQ.S     GNEFilter.exit                ; not the first time
        MOVE.W    #8,-(SP)                      ; the length of the beep
        _SysBeep
GNEFilter.exit:
        RTS
