; FindStartupDevice.s
; Looks for a disk with boot blocks
; $000C8E-$000CC8
;
; This introduction is about the 38 files from FindStartupDevice.s to SetRawTimeOut.s.
;
; BootMe calls FindStartupDevice, which returns only when the boot blocks of a disk are in memory.
; It examines the drives again and again. While no disk is good, VisualUpdate shows a disk icon. The
; icon alternates between no mark and a question mark. There are also the traps _GetDefaultStartup,
; _SetDefaultStartup and _InternalWait. They read and write the data in the parameter RAM that
; controls the start.
;
; DRIVES. All drives are in the drive queue (DrvQHdr). The driver .Sony adds the floppy drives when
; BootRetry opens it. The driver of a SCSI disk is on the disk, and the disk is not in the queue
; before this driver is in memory. Thus LoadDrivers calls SCSIBoots before each cycle. A queue
; element has the number of the driver, which shows the type of the drive:
;
;     -5            a floppy drive
;     -2            an HD20
;     -33 to -40    a SCSI disk with ID 0 to 7
;     -50           only in the Classic: a server on the network, .netBOOT (NetBoot.s)
;     -53           only in the Classic: the ROM disk, .EDisk (EDisk.s)
;
; PARAMETER RAM. The 4 bytes at $78 are the default startup disk: a drive number and a driver
; number. Driver 0 = no default disk. The byte at 1 controls the wait for the internal hard disk
; (SCSI ID 0). After power-on this disk is slower than the Macintosh. WaitForInternal does the wait.
;
; WHICH DRIVES. FindNextCandidate gives the next drive that is permitted. A3 points to the test:
;
;     default disk            first cycle                        next cycles
;     none                    all drives                         all drives
;     a floppy disk           the floppy drives                  the floppy drives
;     a different disk        this disk and the floppy drives    all drives
;
; BootMask can also reject a drive. It has a bit for each of the drives 0 to 15 of the floppy, HD20
; and SCSI drivers. If a boot is not possible and the eject gives an error, BootMe clears the bit.
; For an HD20, an error is not necessary. The ROM disk of the Classic has no bit.
;
; ONE DRIVE. If the mouse button is down, CheckMouseEject ejects the disk. If the button is up, or
; if the eject gives an error, GetStartupInfo reads the boot blocks and looks for 'LK'. If they are
; not good, ReactToFailure ejects the disk. For a floppy drive, the icon then shows an X. An empty
; drive has no effect, and the next cycle examines it again.
;
; WHERE TO START. Read FindStartupDevice. Its description has the registers that all its routines
; use. Then read the routines in the order in which it calls them.

;---------------------------------------------------------------------------------------------------
; FindStartupDevice                                                                         $000C8E
;
; Looks for a disk with boot blocks. It examines all drives again and again, and shows the disk icon
; with a question mark, until it finds one. The first search accepts only the default startup disk
; and the floppy drives, or all drives if there is no default disk. The next searches accept all
; drives. But if the default disk is a floppy disk, they accept only the floppy drives.
;
; These registers keep their meaning in all routines of the search:
;   D3.W  the default drive number, or -1
;   D4.W  the driver of the default startup disk, or 0
;   D6.W  the state of the disk icon, see VisualUpdate
;   A2.L  the current drive: an element of the drive queue, or 0
;   A3.L  the routine that accepts or rejects a drive
;   A4.L  the time for the next change of the disk icon
;
; In:    A6.L  as in BootMe
; Out:   A6.L  points to the boot blocks, which are in memory
;        BootDrive, BtDskRfn  the drive and its driver
; Uses:  D0-D6, A0-A4
; Apple: OS/StartMgr/StartSearch.a:260-348
;---------------------------------------------------------------------------------------------------
FindStartupDevice:
        BSR.W     EmbarkOnSearch
        BSR.W     LoadDrivers                   ; the hard disk drivers come from the disks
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
