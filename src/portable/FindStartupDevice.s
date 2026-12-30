; FindStartupDevice.s
; Finds the startup disk and reads its boot blocks
; $0027E2-$002876
;
; This introduction is about the 44 files from FindStartupDevice.s to InitEvents.s.
;
; BootMe boots the machine. BootRetry (MYROM.s) goes to it after the set-up of the managers. It
; calls FindStartupDevice, which returns only when the boot blocks of a disk are in memory. The
; files before MYBOOT.s have the steps of FindStartupDevice and 3 traps: _GetDefaultStartup,
; _SetDefaultStartup and _InternalWait.
;
; DRIVES. All drives are in the drive queue (DrvQHdr). InitIOMgr opens .Sony and .EDisk, which add
; their drives. The driver of a SCSI disk is on the disk, and the disk is not in the queue before
; this driver is in memory. Thus LoadDrivers calls SCSIBoots before each search. A queue element has
; the number of the driver, which shows the type of the drive:
;
;     -5            a floppy drive
;     -2            an HD20. The driver is .Sony too, with a second number
;     -33 to -40    a SCSI disk with ID 0 to 7
;     -49           a RAM disk or ROM disk of .EDisk (_DRVR_48_.EDisk.s)
;
; PARAMETER RAM. The 4 bytes at $78 are the default startup disk: a drive number and a driver
; number. Driver 0 = no default disk. The byte at 1 controls the wait for the internal hard disk:
;
;     bits 4-0   the maximum wait in seconds, 0 = 20 seconds
;     bit 6      the wait is not complete. No code of this ROM examines this bit
;     bit 7      the disk did not come: do not wait
;
; WHICH DRIVES. FindNextCandidate gives the next drive that is permitted. A3 points to the test:
;
;     default disk        first search                               next searches
;     none                all drives                                 all drives
;     a floppy disk       the floppy drives                          the floppy drives
;     a different disk    this disk and the floppy drives            all drives
;
; If its drive number is -1, the default disk is each drive of its driver. BootMask can also reject
; a drive. It has a bit for each of the drives 0 to 15. NeverAgain clears the bit if the eject of a
; disk without good boot blocks gives an error, or if the driver does not know the drive. An HD20
; and a drive of .EDisk give no error, thus each search examines them again. BootMe clears the bit
; when it cannot boot from a disk that stays in its drive.
;
; ONE DRIVE. If the mouse button is down, CheckMouseEject ejects the disk. If the button is up, or
; if the eject gives an error, GetStartupInfo reads the boot blocks and looks for 'LK'. If they are
; not good, ReactToFailure ejects the disk. For a floppy drive, the icon then shows an X. An empty
; drive has no effect, and the next search examines it again.
;
; ICONS. The Happy Mac and the 3 disk icons come to the screen with _CopyMask of QuickDraw. Each
; icon has 128 bytes for its picture and 128 bytes for its mask. The Sad Mac in CritErr.s has
; other code, which does not use QuickDraw.
;
; THE BOOT. BootMe has 10 steps, with a comment above each one. The boot blocks give the names of
; the files (System file, debugger, startup screen, first application, Finder), and the sizes of the
; event queue, the table of open files and the system heap. A boot that fails goes back to
; BootRetry, which makes a new start of all managers. BootMe also has code for a color port, from
; the Mac II. This ROM makes no such port.
;
; THE LOOP. FindStartupDevice is a loop, and the files before MYBOOT.s have its steps. If a
; search finds no disk and 2 minutes are over, FindStartupDevice sends the sleep command to the
; power chip.

;---------------------------------------------------------------------------------------------------
; FindStartupDevice                                                                         $0027E2
;
; Finds the startup disk and reads its boot blocks. It looks at all drives again and again, until a
; drive has good boot blocks. If this takes more than 2 minutes, it puts the machine to sleep. This
; is FindStartupDevice of Apple.
;
; Map:   FINDSTARTUPDEVICE and PRLOG
; In:    A6    1024 bytes of memory, for the boot blocks
; Out:   the boot blocks at (A6). BtDskRfn and BootDrive tell the disk
; Uses:  D0, D1, D3, D4, D6, A0-A4
; Apple: OS/StartMgr/StartSearch.a:265-346 (FindStartupDevice)
;---------------------------------------------------------------------------------------------------
FindStartupDevice:
PRLOG:
        BSR.W     EmbarkOnSearch                ; the default startup disk of the user
        MOVE.L    Ticks,-(SP)                   ; (SP) = the start of the search
        BSR.W     LoadDrivers
        BSR.W     WaitForInternal               ; the internal hard disk can need some seconds
        BRA.S     FindStartupDevice.FirstEntry  ; the first search uses the A3 from EmbarkOnSearch
        ; No disk in this search. Is the time over?
FindStartupDevice.NextPass:
        MOVE.L    Ticks,D0                      ; no more drives
        SUB.L     (SP),D0
        CMPI.L    #$1C20,D0                     ; 7,200 ticks = 2 minutes
        BLS.S     FindStartupDevice.nosleep     ; no: search again
        ; Send the sleep command to the power chip. The sleep queue and the drivers do not know
        ; about it, and WarmStart does not get the mark 'SARA'. Thus a key starts the machine again,
        ; with a warm start. Bit 3 of the reply to $78 is 0 after a sleep ($000CC4).
        LEA       -$10(SP),SP
        LEA       $C(SP),A0
        MOVE.L    #sleepSig,(A0)                ; 'MATT', the sign that the chip needs for this command
        MOVE.L    A0,8(SP)                      ; the address for the reply
        MOVE.L    A0,4(SP)                      ; the address of the data
        MOVE.W    #4,2(SP)                      ; 4 bytes
        MOVE.W    #sleepReq,(SP)
        MOVEA.L   SP,A0
        _PMgrOp
        MOVE.W    (A0),D0                       ; _PMgrOp puts the first byte of the reply into the word at the start of the block
        LEA       $10(SP),SP
        CMPI.W    #sleepAck,D0                  ; the chip agrees
        BNE.S     FindStartupDevice.nosleep     ; no: search again
        ; Clear the screen and wait for the end of the power.
        MOVEA.L   ScrnBase,A0
        MOVE.L    ScreenBytes,D1
        LSR.L     #2,D1
        SUBQ.W    #1,D1
        MOVEQ     #0,D0
FindStartupDevice.white:
        MOVE.L    D0,(A0)+
        DBF       D1,FindStartupDevice.white
FindStartupDevice.waitsleep:
        BRA.S     FindStartupDevice.waitsleep   ; the power chip takes the power away
        ; A new search: new disks are possible.
FindStartupDevice.nosleep:
        BSR.W     PlanStrategy                  ; look at all drives again
        BSR.W     LoadDrivers
FindStartupDevice.TryAgain:
        BSR.W     VisualUpdate                  ; the disk icon
FindStartupDevice.FirstEntry:
        BSR.W     FindNextCandidate
        BEQ.S     FindStartupDevice.NextPass    ; no more drives
        BSR.W     SelectDevice
        BSR.W     CheckMouseEject
        BEQ.S     FindStartupDevice.TryAgain    ; the user ejected the disk
        BSR.W     GetStartupInfo
        BEQ.S     FindStartupDevice.GotIt       ; good boot blocks
        BSR.W     ReactToFailure
        BRA.S     FindStartupDevice.TryAgain
FindStartupDevice.GotIt:
        ADDQ.L    #4,SP                         ; remove the start time
        BRA.W     ShowSuccess                   ; the RTS there returns to BootMe
