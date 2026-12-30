; FindStartupDevice.s
; Looks for a disk with boot blocks
; $00151C-$00155A
;
; This introduction is about the 47 files from FindStartupDevice.s to SetRawTimeOut.s.
;
; BootMe calls FindStartupDevice, which returns only when the boot blocks of a disk are in memory.
; It examines the drives again and again. While no disk is good, VisualUpdate shows a disk icon. The
; icon alternates between no mark and a question mark. The files also have 7 traps that read and
; write the data for the start in the parameter RAM.
;
; DRIVES. All drives are in the drive queue (DrvQHdr). The driver .Sony adds the floppy drives when
; InitIOMgr opens it. The driver of a SCSI disk is on the disk, and the disk is not in the queue
; before this driver is in memory. Thus LoadDrivers calls SCSIBoots before each
; cycle. If the default startup disk is on a card, LOADSLOTDRVRS executes the boot code of the card,
; which loads the driver. A queue element has the number of the driver, which shows the type of the
; drive:
;
;     -5            a floppy drive.
;     -33 to -40    a SCSI disk with ID 0 to 7.
;     others        a disk on a card. BootMask has no bit for it.
;
; IsItHD20 looks for -2, the driver of the Hard Disk 20. This ROM has no driver with that number.
;
; PARAMETER RAM. The 7 traps read and write these bytes:
;
;     $76-$77    a reserved byte, and the type of the operating system (_GetOSDefault). It selects
;                the driver on a disk, and the boot code of a card gets it.
;     $78-$7B    the default startup disk (_GetDefaultStartup): the drive number and the driver
;                number. For a disk on a card: the device, the partition, the slot and the ID.
;                Driver 0 = no default disk.
;     $80-$81    the video card of the main screen (_GetVideoDefault): the slot and the ID.
;                OPNVIDDEFLT in OPNVIDDEFLT.s uses it.
;     $01        the wait for the internal hard disk (_InternalWait). After power-on this disk is
;                slower than the Macintosh. WaitForInternal does the wait, 20 seconds at most if
;                the byte has no other time. If no disk comes, the next starts do not wait.
;
; WHICH DRIVES. FindNextCandidate gives the next drive that is permitted. A3 points to the test:
;
;     default disk        first cycle                                next cycles
;     none                all drives                                 all drives
;     a floppy disk       the floppy drives                          the floppy drives
;     a different disk    the drives of its driver, floppy drives    all drives
;
; BootMask can also reject a drive. It has a bit for each of the drives 0 to 15 of the floppy and
; SCSI drivers. NeverAgain clears the bit if the driver does not know the drive, or if the
; eject of a disk without good boot blocks gives an
; error. BootMe clears it when it cannot boot from such a disk.
;
; ONE DRIVE. If the mouse button is down, CheckMouseEject ejects the disk. If the button is up, or
; if the eject gives an error, GetStartupInfo reads the boot blocks and looks for 'LK'. If they are
; not good, ReactToFailure ejects the disk. For a floppy drive, the icon then shows an X. An empty
; drive has no effect, and the next cycle examines it again.
;
; ICONS. The screen can have more than 1 bit for each pixel. Thus the 4 icons come to the screen
; with _CopyMask of QuickDraw, and not directly as the Sad Mac in CritErr.s. Each icon has 128 bytes
; for its picture and 128 bytes for its mask.

;---------------------------------------------------------------------------------------------------
; FindStartupDevice                                                                         $00151C
;
; Looks for a disk with boot blocks. It examines all drives again and again, and shows the disk icon
; with a question mark, until it finds one. The first search accepts only the drives of the default
; driver and the floppy drives, or all drives if there is no default disk. The next searches accept
; all drives. But if the default disk is a floppy disk, they accept only the floppy drives.
;
; These registers keep their meaning in all routines of the search:
;   D3.W  the default drive number, or -1
;   D3, high word  the type of the operating system, which selects the driver on a disk
;   D4.W  the driver of the default startup disk, or 0. Before LOADSLOTDRVRS a positive value is the
;         slot and the ID of a card
;   D6.W  the state of the disk icon, see VisualUpdate
;   A2.L  the current drive: an element of the drive queue, or 0
;   A3.L  the routine that accepts or rejects a drive
;   A4.L  the time for the next change of the disk icon
;
; In:    A6.L  as in BootMe
; Out:   A6.L  points to the boot blocks, which are in memory
;        BootDrive, BtDskRfn  the drive and its driver
; Uses:  D0-D4, D6, A0-A4
; Apple: OS/StartMgr/StartSearch.a:260-348
;---------------------------------------------------------------------------------------------------
FindStartupDevice:
        BSR.W     EmbarkOnSearch
        BSR.W     LOADSLOTDRVRS                 ; a default disk on a card: the card has the driver
        BSR.W     LoadDrivers                   ; the drivers of the SCSI disks come from the disks
        BSR.W     WaitForInternal
        BRA.S     FindStartupDevice.FirstEntry  ; the first search uses the A3 from EmbarkOnSearch
        ; A new search: new disks are possible.
FindStartupDevice.NextPass:
        BSR.W     PlanStrategy                  ; look at all drives again
        BSR.W     LoadDrivers
FindStartupDevice.TryAgain:
        BSR.W     VisualUpdate                  ; the disk icon
FindStartupDevice.FirstEntry:
        BSR.W     FindNextCandidate
        BEQ.S     FindStartupDevice.NextPass    ; no more drives
        BSR.W     SelectDevice
        BSR.W     CheckMouseEject
        BEQ.S     FindStartupDevice.TryAgain    ; the button is down, and the eject gave no error
        BSR.W     GetStartupInfo
        BEQ.S     FindStartupDevice.GotIt       ; good boot blocks
        BSR.W     ReactToFailure
        BRA.S     FindStartupDevice.TryAgain
FindStartupDevice.GotIt:
        BRA.W     ShowSuccess                   ; the RTS there returns to BootMe
