; 000C8E-StartSearch.s
; Search for a start-up disk, boot blocks, happy Mac and question mark (OS/StartMgr/StartSearch.a)
; $000C8E-$001092
;
; BootMe calls FindStartupDevice, which returns only when the boot blocks of a disk are in memory.
; It examines the drives again and again. While no disk is good, VisualUpdate shows a disk icon. The
; icon alternates between no mark and a question mark. The module also has the traps
; _GetDefaultStartup, _SetDefaultStartup and _InternalWait. They read and write the data in the
; parameter RAM that controls the start.
;
; DRIVES. All drives are in the drive queue (DrvQHdr). The driver .Sony adds the floppy drives when
; BootRetry opens it. The driver of a SCSI disk is on the disk, and the disk is not in the queue
; before this driver is in memory. Thus LoadDrivers calls SCSIBoots (00404C-SCSIBoot.s) before each
; cycle. A queue element has the number of the driver, which shows the type of the drive:
;
;     -5            a floppy drive
;     -2            an HD20
;     -33 to -40    a SCSI disk with ID 0 to 7
;     -50           only in the Classic: a server on the network, .netBOOT (01D91C-NetBoot.s)
;     -53           only in the Classic: the ROM disk, .EDisk (03E1BE-EDisk.s)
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
; BootMask can also reject a drive. It has a bit for each of the drives 0 to 15. BootMe clears the
; bit when it cannot boot from a disk that stays in its drive.
;
; ONE DRIVE. If the mouse button is down, CheckMouseEject ejects the disk. If no disk comes out,
; GetStartupInfo reads the boot blocks and looks for 'LK'. If they are not good, ReactToFailure
; ejects the disk. For a floppy drive, the icon then shows an X. An empty drive has no effect,
; and the next cycle examines it again.
;
; WHERE TO START. Read FindStartupDevice. Its description has the registers that all its routines
; use. Then read the routines in the order in which it calls them.
;
; FAULTS. InternalWait and NeverAgain have faults.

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
        BRA.S     FindStartupDevice.find        ; the first search uses the A3 from EmbarkOnSearch
        ; A new search: new disks are possible.
FindStartupDevice.newSearch:
        BSR.W     PlanStrategy
        BSR.W     LoadDrivers
FindStartupDevice.next:
        BSR.W     VisualUpdate                  ; the disk icon
FindStartupDevice.find:
        BSR.W     FindNextCandidate
        BEQ.S     FindStartupDevice.newSearch   ; no more drives
        BSR.W     SelectDevice
        BSR.W     CheckMouseEject
        BEQ.S     FindStartupDevice.next        ; the user ejected the disk
        BSR.W     GetStartupInfo
        BEQ.S     FindStartupDevice.found       ; good boot blocks
        BSR.W     ReactToFailure
        BRA.S     FindStartupDevice.next
FindStartupDevice.found:
        BRA.W     ShowSuccess                   ; the RTS there returns to BootMe

;---------------------------------------------------------------------------------------------------
; GetDefaultStartup                                                                         $000CC8
;
; The trap _GetDefaultStartup. It reads the default startup disk from the parameter RAM.
;
; In:    A0.L  memory for the 4 bytes: the drive number (-1 = all) and the driver (0 = no default)
; Out:   D0.W  the result of ReadXPRam
; Uses:  D0
; Apple: OS/StartMgr/StartSearch.a:1549-1556
;---------------------------------------------------------------------------------------------------
GetDefaultStartup:
        MOVE.L    #$00040078,D0                 ; 4 bytes at address $78
        _ReadXPRam
        RTS

;---------------------------------------------------------------------------------------------------
; SetDefaultStartup                                                                         $000CD2
;
; The trap _SetDefaultStartup. It writes the default startup disk to the parameter RAM.
;
; In:    A0.L  the 4 bytes, as in GetDefaultStartup
; Out:   D0.W  the result of WriteXPRam
; Uses:  D0
; Apple: OS/StartMgr/StartSearch.a:1579-1586
;---------------------------------------------------------------------------------------------------
SetDefaultStartup:
        MOVE.L    #$00040078,D0                 ; 4 bytes at address $78
        _WriteXPRam
        RTS

;---------------------------------------------------------------------------------------------------
; InternalWait                                                                              $000CDC
;
; The trap _InternalWait. It controls the wait for the internal hard disk at the start. The data is
; one byte in the parameter RAM, at address 1. Bits 4-0 are the maximum wait in seconds. Bits 7-5
; are the wait flags. A0 selects one of 8 small routines.
;
; In:    A0.W  the selector, 0 to 7, as in the table below
;        D0.B  the new value, for the selectors 1 and 3
; Out:   D0.B  the value, for the selectors 0 and 2
; Uses:  D0, D1, A0, A1
; Apple: OS/StartMgr/StartSearch.a:1339-1365
;---------------------------------------------------------------------------------------------------
InternalWait:
        MOVE.L    A0,D1
        ; This limit is an error: the table has 8 entries, and the last selector is 7. The selectors
        ; 8 and 9 use the code of EmbarkOnSearch as a table. The 1994 source has the same error.
        CMPI.W    #9,D1
        BHI.S     InternalWait.exit
        LSL.W     #1,D1                         ; 2 bytes for each entry
        LEA       InternalWait.table(PC),A1
        MOVE.W    0(A1,D1.W),D1
        JSR       0(A1,D1.W)
InternalWait.exit:
        RTS
        ; The table contains the distance from its start to each routine.
InternalWait.table:
        DC.W      GetTimeout-InternalWait.table,SetTimeout-InternalWait.table,GetWaitFlags-InternalWait.table,SetWaitFlags-InternalWait.table,DisableDynWait-InternalWait.table,EnableDynWait-InternalWait.table,DisablePermWait-InternalWait.table,EnablePermWait-InternalWait.table

;---------------------------------------------------------------------------------------------------
; EmbarkOnSearch                                                                            $000D04
;
; Sets the registers for the search in FindStartupDevice.
;
; Out:   D3, D4, D6, A2-A4  as in FindStartupDevice
; Uses:  D0, D3, D4, D6, A0, A2-A4
; Apple: OS/StartMgr/StartSearch.a:377 (the same purpose)
;---------------------------------------------------------------------------------------------------
EmbarkOnSearch:
        SUBQ.L    #4,SP                         ; space for the default startup disk
        MOVEA.L   SP,A0
        _GetDefaultStartup
        MOVE.W    (SP)+,D3                      ; the drive number
        MOVE.W    (SP)+,D4                      ; the driver
        SUBA.L    A2,A2                         ; start at the first drive
        LEA       IsItFlopOrDef(PC),A3          ; accept only floppy drives and the default disk
        TST.W     D4
        BNE.S     EmbarkOnSearch.haveTest       ; there is a default disk
        LEA       IsItAnything(PC),A3
EmbarkOnSearch.haveTest:
        MOVEA.L   Ticks,A4                      ; the icon can change immediately
        CLR.W     D6
        RTS

;---------------------------------------------------------------------------------------------------
; WaitForInternal                                                                           $000D24
;
; Waits for the internal hard disk (SCSI ID 0). The disk starts at the same time as the computer,
; and the computer is faster. Without this wait, the Macintosh boots from a different disk, or shows
; the question mark. If the disk does not come in time, the routine sets a flag, and the next boots
; do not wait. TryDevice in the Event Manager clears the flag when it finds a disk with ID 0.
;
; Out:   none
; Uses:  D0, A0
; Apple: OS/StartMgr/StartSearch.a:629-737
;---------------------------------------------------------------------------------------------------
WaitForInternal:
        MOVEM.L   D5/A2,-(SP)
        MOVEA.W   #kGetWaitFlags,A0
        _InternalWait
        ANDI.B    #$80,D0                       ; DynWaitBit
        BNE.S     WaitForInternal.exit          ; the disk did not come at an earlier start: do not wait
        SUBA.L    A0,A0                         ; kGetTimeout
        _InternalWait
        BNE.S     WaitForInternal.haveTime      ; the user or a program set a time
        MOVE.W    #15,D0                        ; usual time: 15 seconds
WaitForInternal.haveTime:
        MULU.W    #60,D0                        ; seconds to ticks. Ticks started at 0 in this boot
        MOVE.L    D0,D5
        ; Set a mark in the parameter RAM during the wait. If the disk driver crashes, the mark
        ; stays. But this ROM never examines the mark (bit 6). The comment in the 1994 source tells
        ; that the next boot then does not wait. The test at $000D2E looks only at bit 7.
        MOVEA.W   #kDisablePermWait,A0
        _InternalWait
        ; The loop: load the driver from the disk with ID 0, and look for its drive.
WaitForInternal.poll:
        MOVE.W    KeyMap+6,D0
        CMPI.W    #CmdShiftOptDel,D0
        BEQ.S     WaitForInternal.exit          ; the user does not want this disk. This exit does not clear the mark
        MOVEQ     #1,D0                         ; only ID 0
        JSR       SCSIBoots(PC)
        BEQ.S     WaitForInternal.done          ; the disk is there, but its blocks are not correct
        SUBA.L    A2,A2
WaitForInternal.nextDrive:
        BSR.W     NextDQEntry
        BEQ.S     WaitForInternal.noDrive       ; no more drives
        CMPI.W    #-$21,dQRefNum(A2)            ; -33 is the driver for ID 0
        BNE.S     WaitForInternal.nextDrive
        BRA.S     WaitForInternal.done          ; found
WaitForInternal.noDrive:
        CMP.L     Ticks,D5
        BCC.S     WaitForInternal.poll          ; there is more time
        MOVEA.W   #kDisableDynWait,A0           ; no disk: do not wait at the next start
        _InternalWait
WaitForInternal.done:
        MOVEA.W   #kEnablePermWait,A0           ; no crash: clear the mark
        _InternalWait
WaitForInternal.exit:
        MOVEM.L   (SP)+,D5/A2
        RTS

;---------------------------------------------------------------------------------------------------
; LoadDrivers                                                                               $000D86
;
; Loads the drivers of all SCSI disks. If the user holds down Command, Shift, Option and Delete, it
; ignores the internal disk (ID 0). The user can thus boot from a different disk when the internal
; disk is defective.
;
; Out:   D0.B  a bit for each SCSI ID, from SCSIBoots
; Uses:  D0, D1
; Apple: OS/StartMgr/StartSearch.a:598-611
;---------------------------------------------------------------------------------------------------
LoadDrivers:
        MOVEQ     #-2,D0                        ; all IDs but 0
        MOVE.W    KeyMap+6,D1
        CMPI.W    #CmdShiftOptDel,D1
        BEQ.S     LoadDrivers.load
        MOVEQ     #-1,D0                        ; all IDs
LoadDrivers.load:
        JSR       SCSIBoots(PC)
        RTS

;---------------------------------------------------------------------------------------------------
; PlanStrategy                                                                              $000D9A
;
; Accepts more drives after the first search. If the default startup disk is a floppy disk, it
; changes nothing, and the search never accepts a hard disk.
;
; In:    D4.W  the driver of the default startup disk
;        A3.L  the test of the last search
; Out:   A3.L  the test for the next search
; Uses:  A3
;---------------------------------------------------------------------------------------------------
PlanStrategy:
        CMPI.W    #-5,D4                        ; the .Sony driver
        BEQ.S     PlanStrategy.exit
        LEA       IsItAnything(PC),A3           ; accept each drive
PlanStrategy.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; FindNextCandidate                                                                         $000DA6
;
; Finds the next drive that the search can use. BootMask must permit it, and the test in A3 must
; accept it.
;
; In:    A2.L  the last drive, or 0 to start
;        A3.L  the test. It sets Z if the drive in A2 is acceptable
; Out:   A2.L  the drive, or 0 = no more drives
;        Z     set: no more drives
; Uses:  D0, D1, A2
; Apple: OS/StartMgr/StartSearch.a:761-784
;---------------------------------------------------------------------------------------------------
FindNextCandidate:
        BSR.W     NextDQEntry
        BEQ.S     FindNextCandidate.exit        ; no more drives
        BSR.W     IsReject
        BEQ.S     FindNextCandidate             ; BootMask rejects this drive
        JSR       (A3)
        BNE.S     FindNextCandidate             ; the test rejects it
FindNextCandidate.exit:
        MOVE.L    A2,D0                         ; sets Z
        RTS

;---------------------------------------------------------------------------------------------------
; NextDQEntry                                                                               $000DBA
;
; Goes to the next element of the drive queue.
;
; In:    A2.L  the current element, or 0 to start
; Out:   A2.L  the next element, or 0 at the end
;        Z     set: at the end
; Uses:  D0, A2
; Apple: OS/StartMgr/StartSearch.a:803-808
;---------------------------------------------------------------------------------------------------
NextDQEntry:
        MOVE.L    A2,D0
        BNE.S     NextDQEntry.next
        MOVEA.L   DrvQHdr+qHead,A2              ; the first element
        BRA.S     NextDQEntry.exit
NextDQEntry.next:
        MOVEA.L   qLink(A2),A2
NextDQEntry.exit:
        MOVE.L    A2,D0
        RTS

;---------------------------------------------------------------------------------------------------
; SelectDevice                                                                              $000DCA
;
; Makes a drive the startup drive. It puts the numbers of the drive and of its driver into the
; parameter block and into low memory. If the search rejects the drive after this, the next drive
; replaces them.
;
; In:    A2.L  the drive
;        A6.L  as in BootMe
; Out:   A0.L  the parameter block
;        BootDrive, BtDskRfn
; Uses:  D0, A0
; Apple: OS/StartMgr/StartSearch.a:827-837
;---------------------------------------------------------------------------------------------------
SelectDevice:
        LEA       MyIOPBA6(A6),A0
        MOVE.W    dQRefNum(A2),D0
        MOVE.W    D0,ioRefNum(A0)
        MOVE.W    D0,BtDskRfn
        MOVE.W    dQDrive(A2),D0
        MOVE.W    D0,ioDrvNum(A0)
        MOVE.W    D0,BootDrive
        RTS

;---------------------------------------------------------------------------------------------------
; CheckMouseEject                                                                           $000DE8
;
; Ejects the disk if the mouse button is down. This is the method to get a disk out of the drive at
; the start.
;
; In:    A6.L  as in BootMe, with the drive in the parameter block
; Out:   Z     set: the disk is out
; Uses:  D0, A0
; Apple: OS/StartMgr/StartSearch.a:853-874
;---------------------------------------------------------------------------------------------------
CheckMouseEject:
        TST.B     MBState
        BMI.S     CheckMouseEject.exit          ; the button is up: Z is clear
        BSR.W     EjectMe
CheckMouseEject.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; GetStartupInfo                                                                            $000DF4
;
; Reads the first 1024 bytes of the disk to the memory at A6, and examines their signature, 'LK'.
;
; In:    A0.L  the parameter block with the drive
;        A6.L  memory for the boot blocks
; Out:   Z     set: good boot blocks
;        D0.W  the result of Read
; Uses:  D0
; Apple: OS/StartMgr/StartSearch.a:891-902
;---------------------------------------------------------------------------------------------------
GetStartupInfo:
        MOVE.W    #fsFromStart,ioPosMode(A0)
        CLR.L     ioPosOffset(A0)
        MOVE.L    A6,ioBuffer(A0)
        MOVE.L    #1024,ioReqCount(A0)
        _Read
        BNE.S     GetStartupInfo.exit           ; read error
        CMPI.W    #'LK',(A6)
GetStartupInfo.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; ReactToFailure                                                                            $000E14
;
; Selects what to do with a drive that has no good boot blocks. A drive without a disk stays in the
; search. A floppy disk comes out, and the disk icon shows an X.
;
; In:    D0.W  the result of GetStartupInfo
;        A2.L  the drive
;        A6.L  as in BootMe
; Out:   D6    bit 10 set: show an X
; Uses:  D0, D1, D6, A0
; Apple: OS/StartMgr/StartSearch.a:921-939
;---------------------------------------------------------------------------------------------------
ReactToFailure:
        CMPI.W    #offLinErr,D0
        BEQ.S     ReactToFailure.exit           ; no disk, or a disk that is not ready: try it again in the next search
        CMPI.W    #noDriveErr,D0
        BEQ.S     ReactToFailure.notAgain
        BSR.W     EjectMe
        BEQ.S     ReactToFailure.showIt         ; the disk came out. A different disk in this drive can be good
ReactToFailure.notAgain:
        BSR.W     NeverAgain
ReactToFailure.showIt:
        BSR.W     ShowDeviceFail
ReactToFailure.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; VisualUpdate                                                                              $000E30
;
; Changes the disk icon in the center of the screen one time each second. The icon alternates
; between the empty disk and a disk with a mark. The mark is a question mark, or an X for the first
; 3 times after a bad floppy disk.
;
; In:    D6.W  the state of the icon:
;              bit 10    a floppy disk was bad: start to show the X
;              bit 9     the icon has no mark: the next change draws a mark
;              bit 8     the first call is done
;              bits 7-0  how many more times to show the X
;        A4.L  the time of the next change
; Out:   D6, A4  the new state and time
; Uses:  D0, D2, D6, A0, A1, A4
; Apple: OS/StartMgr/StartSearch.a:1111-1143
;---------------------------------------------------------------------------------------------------
VisualUpdate:
        ; The first call draws no icon. Thus there is no icon if the first or second drive is good.
        BSET      #8,D6
        BEQ.S     VisualUpdate.exit
        CMPA.L    Ticks,A4
        BHI.S     VisualUpdate.exit             ; too early
        MOVEA.L   Ticks,A4
        ADDA.W    #60,A4                        ; 1 second after this change
        BCLR      #10,D6
        BEQ.S     VisualUpdate.change
        MOVE.B    #3,D6                         ; a bad floppy disk: show the X 3 times
VisualUpdate.change:
        BCHG      #9,D6
        BNE.S     VisualUpdate.mark             ; it is time for a mark
        BSR.W     ShowPlainDisk
        BRA.S     VisualUpdate.exit
VisualUpdate.mark:
        TST.B     D6
        BEQ.S     VisualUpdate.question         ; no X necessary
        BSR.W     ShowDiskX
        SUBQ.B    #1,D6
        BRA.S     VisualUpdate.exit
VisualUpdate.question:
        BSR.W     ShowDiskQ
VisualUpdate.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; EnableXFlash                                                                              $000E6C
;
; Tells VisualUpdate to show the X.
;
; Out:   D6    bit 10 set
; Uses:  D6
;---------------------------------------------------------------------------------------------------
EnableXFlash:
        BSET      #10,D6
        RTS

;---------------------------------------------------------------------------------------------------
; ShowSuccess                                                                               $000E72
;
; Draws the happy Macintosh, after the search finds a good disk.
;
; Out:   none
; Uses:  D2-D5, A0-A2, A4
;---------------------------------------------------------------------------------------------------
ShowSuccess:
        _HideCursor
        MOVEM.L   A5-A6,-(SP)
        LEA       ShowSuccess.1(PC),A6          ; HappyMac returns through A6, not with RTS
        JMP       HappyMac(PC)
ShowSuccess.1:
        MOVEM.L   (SP)+,A5-A6
        RTS

;---------------------------------------------------------------------------------------------------
; EjectMe                                                                                   $000E86
;
; Ejects the disk of the drive in the parameter block.
;
; In:    A6.L  as in BootMe, with the drive in the parameter block
; Out:   A0.L  the parameter block
;        Z     set: the disk is out
;        D0.W  the result of Control
; Uses:  D0, A0
; Apple: OS/StartMgr/StartSearch.a:871-874
;---------------------------------------------------------------------------------------------------
EjectMe:
        LEA       MyIOPBA6(A6),A0
        MOVE.W    #ejectCode,csCode(A0)
        _Control
        RTS

;---------------------------------------------------------------------------------------------------
; IsReject                                                                                  $000E94
;
; Looks in BootMask for a drive that is not permitted. BootMe clears the bit of a drive when a boot
; from it is not possible.
;
; In:    A2.L  the drive
; Out:   Z     set: do not use the drive
; Uses:  D0, D1
;---------------------------------------------------------------------------------------------------
IsReject:
        BSR.W     InBootMask
        BNE.S     IsReject.exit                 ; BootMask has no bit for this drive: accept it
        MOVE.W    dQDrive(A2),D1
        MOVE.W    BootMask,D0
        BTST      D1,D0
IsReject.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; IsItFlopOrDef                                                                             $000EA6
;
; The test for the first search. It accepts the default startup disk and all floppy drives.
;
; In:    A2.L  the drive
;        D3.W  the default drive number, or -1 for all drives of the driver
;        D4.W  the default driver
; Out:   Z     set: accept it
; Uses:  none
; Apple: OS/StartMgr/StartSearch.a:1049-1053 (the same test)
;---------------------------------------------------------------------------------------------------
IsItFlopOrDef:
        CMP.W     dQRefNum(A2),D4
        BNE.S     IsItFloppy                    ; a different driver
        CMPI.W    #-1,D3
        BEQ.S     IsItFlopOrDef.exit            ; all drives of this driver are good
        CMP.W     dQDrive(A2),D3
        BNE.S     IsItFloppy
IsItFlopOrDef.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; IsItFloppy                                                                                $000EBA
;
; Examines if a drive is a floppy drive.
;
; In:    A2.L  the drive
; Out:   Z     set: a floppy drive
; Uses:  none
; Apple: OS/StartMgr/StartSearch.a:1069-1070
;---------------------------------------------------------------------------------------------------
IsItFloppy:
        CMPI.W    #-5,dQRefNum(A2)              ; the .Sony driver
        RTS

;---------------------------------------------------------------------------------------------------
; IsItHD20                                                                                  $000EC2
;
; Examines if a drive is an HD20 hard disk.
;
; In:    A2.L  the drive
; Out:   Z     set: an HD20
; Uses:  none
;---------------------------------------------------------------------------------------------------
IsItHD20:
        CMPI.W    #-2,dQRefNum(A2)              ; the driver of the HD20
        RTS

;---------------------------------------------------------------------------------------------------
; IsItSCSI                                                                                  $000ECA
;
; Examines if a drive is a SCSI disk. The drivers for the SCSI IDs 0 to 7 have the numbers -33 to
; -40.
;
; In:    A2.L  the drive
; Out:   Z     set: a SCSI disk
; Uses:  D0
;---------------------------------------------------------------------------------------------------
IsItSCSI:
        MOVE.W    dQRefNum(A2),D0
        CMPI.W    #-$28,D0
        BCS.S     IsItSCSI.exit                 ; less than -40: Z is clear
        CMPI.W    #-$21,D0
        BHI.S     IsItSCSI.exit                 ; more than -33: Z is clear
        MOVEQ     #0,D0                         ; sets Z
IsItSCSI.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; IsItAnything                                                                              $000EDE
;
; The test for all searches after the first. It accepts each drive.
;
; Out:   Z     set
; Uses:  none
; Apple: OS/StartMgr/StartSearch.a:1087-1089
;---------------------------------------------------------------------------------------------------
IsItAnything:
        CMP.W     D0,D0                         ; always equal
        RTS

;---------------------------------------------------------------------------------------------------
; NeverAgain                                                                                $000EE2
;
; This routine has an error and no effect. It must remove a drive from the search, but it clears the
; bit only in D0 and does not write BootMask back. Thus the search reads a bad hard disk again and
; again. The 1994 source has the missing instruction (StartSearch.a:934).
;
; In:    A2.L  the drive
; Out:   none
; Uses:  D0, D1
;---------------------------------------------------------------------------------------------------
NeverAgain:
        BSR.W     InBootMask
        BNE.S     NeverAgain.exit               ; BootMask has no bit for this drive
        MOVE.W    dQDrive(A2),D1
        MOVE.W    BootMask,D0
        BCLR      D1,D0                         ; a MOVE.W D0,BootMask is missing after this
NeverAgain.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; InBootMask                                                                                $000EF4
;
; Examines if BootMask has a bit for a drive. It has bits for the drives 0 to 15 of the floppy, HD20
; and SCSI drivers.
;
; In:    A2.L  the drive
; Out:   Z     set: there is a bit
; Uses:  D0
;---------------------------------------------------------------------------------------------------
InBootMask:
        BSR.W     IsItFloppy
        BEQ.S     InBootMask.known
        BSR.W     IsItHD20
        BEQ.S     InBootMask.known
        BSR.W     IsItSCSI
        BNE.S     InBootMask.exit
InBootMask.known:
        CMPI.W    #15,dQDrive(A2)
        BHI.S     InBootMask.exit               ; the number is too high: Z is clear
        MOVEQ     #0,D0                         ; sets Z
InBootMask.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; ShowDeviceFail                                                                            $000F12
;
; Tells VisualUpdate to show the X, if the bad drive is a floppy drive.
;
; In:    A2.L  the drive
; Out:   D6    bit 10 set for a floppy drive
; Uses:  D6
;---------------------------------------------------------------------------------------------------
ShowDeviceFail:
        BSR.W     IsItFloppy
        BNE.S     ShowDeviceFail.exit
        BSR.W     EnableXFlash
ShowDeviceFail.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; ShowPlainDisk                                                                             $000F1E
;
; Draws the disk icon without a mark.
;
; Out:   none
; Uses:  D0, D2, A0, A1
;---------------------------------------------------------------------------------------------------
ShowPlainDisk:
        SUBA.L    A0,A0                         ; no mark
        JMP       PlotDisk(PC)

;---------------------------------------------------------------------------------------------------
; ShowDiskQ                                                                                 $000F24
;
; Draws the disk icon with a question mark.
;
; Out:   none
; Uses:  D0, D2, A0, A1
;
;---------------------------------------------------------------------------------------------------
ShowDiskQ:
        LEA       QMARK(PC),A0
        JMP       PlotDisk(PC)

;---------------------------------------------------------------------------------------------------
; ShowDiskX                                                                                 $000F2C
;
; Draws the disk icon with an X.
;
; Out:   none
; Uses:  D0, D2, A0, A1
;
;---------------------------------------------------------------------------------------------------
ShowDiskX:
        LEA       XMARK(PC),A0
        JMP       PlotDisk(PC)

;---------------------------------------------------------------------------------------------------
; PlotDisk                                                                                  $000F34
;
; Draws the disk icon in the center of the screen, and then the mark on it. It writes directly to
; the screen memory. PutIcon and PutSymbol return through A6, not with RTS. CritErr also uses
; PutIcon for the sad Macintosh.
;
; In:    A0.L  the mark, 16 by 15 pixels, or 0
; Out:   none
; Uses:  D0, D2, A0, A1
;---------------------------------------------------------------------------------------------------
PlotDisk:
        MOVEM.L   D3-D7/A2-A6,-(SP)
        MOVE.L    A0,D7
        _HideCursor
        ; Wait for the next vertical retrace. The change of the icon then does not flicker.
        MOVE.L    Ticks,D0
PlotDisk.wait:
        CMP.L     Ticks,D0
        BEQ.S     PlotDisk.wait
        LEA       DiskIconPacked(PC),A4
        ; The address of the screen is a constant for a machine with 4 MB. The address is correct
        ; for less RAM only if the RAM repeats up to 4 MB.
        MOVEA.L   #$3FA700+145*64+30,A2         ; row 145, byte 30 (pixel 240)
        LEA       PlotDiskMark(PC),A6
        JMP       PutIcon(PC)

;---------------------------------------------------------------------------------------------------
; PlotDiskMark                                                                              $000F58
;
; Continues PlotDisk after PutIcon. It draws the mark, if there is one, and shows the cursor again.
;
; In:    D7.L  the mark, or 0
; Out:   none
; Uses:  D2-D7, A2-A6. Only D2 changes for the caller of `PlotDisk`
; Name:  ours
;---------------------------------------------------------------------------------------------------
PlotDiskMark:
        TST.W     D7
        BEQ.S     PlotDiskMark.done             ; no mark
        MOVEA.L   #$3FA700+160*64+31,A2         ; row 160, pixel 248: inside the icon
        MOVEA.L   D7,A4
        MOVEQ     #14,D2                        ; 15 rows
        LEA       PlotDiskMark.done(PC),A6
        JMP       PUTSYMBOL(PC)
PlotDiskMark.done:
        _ShowCursor
        MOVEM.L   (SP)+,D3-D7/A2-A6
        RTS
QMARK:
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $07E0                         ; .....######.....
        DC.W      $0FF0                         ; ....########....
        DC.W      $0C30                         ; ....##....##....
        DC.W      $0C30                         ; ....##....##....
        DC.W      $0070                         ; .........###....
        DC.W      $00E0                         ; ........###.....
        DC.W      $01C0                         ; .......###......
        DC.W      $0180                         ; .......##.......
        DC.W      $0180                         ; .......##.......
        DC.W      $0000                         ; ................
        DC.W      $0180                         ; .......##.......
        DC.W      $0180                         ; .......##.......
        DC.W      $0000                         ; ................
XMARK:
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $1008                         ; ...#........#...
        DC.W      $381C                         ; ..###......###..
        DC.W      $1C38                         ; ...###....###...
        DC.W      $0E70                         ; ....###..###....
        DC.W      $07E0                         ; .....######.....
        DC.W      $03C0                         ; ......####......
        DC.W      $03C0                         ; ......####......
        DC.W      $07E0                         ; .....######.....
        DC.W      $0E70                         ; ....###..###....
        DC.W      $1C38                         ; ...###....###...
        DC.W      $381C                         ; ..###......###..
        DC.W      $1008                         ; ...#........#...
        DC.W      $0000                         ; ................
DiskIconPacked:
        ; The disk icon, 32 by 32 pixels, packed for PutIcon. First, each row is the difference
        ; (EOR) from the row above it, thus equal rows become zero. Then a byte of flags comes
        ; before each 8 bytes (2 rows). Bit 0 is for the first byte. 1 = the byte is zero and is not
        ; here. The comments show the 2 rows of each line.
        DC.B      $00,$7F,$FF,$FF,$F5,$FE,$FF,$FE,$FF ; .###########################.#.# #......#...............#....#.#.
        DC.B      $33,$70,$0F,$F8,$07           ; #......#.........###...#.....#.# #......#........#...#..#......#.
        DC.B      $F7,$03                       ; #......#........#...#..#.......# #......#........#...#..#.......#
        DC.B      $FF                           ; #......#........#...#..#.......# #......#........#...#..#.......#
        DC.B      $BB,$F8,$70                   ; #......#.........###...#.......# #......#...............#.......#
        DC.B      $98,$01,$FF,$FF,$FF,$FE       ; #.......###############........# #..............................#
        DC.B      $FF                           ; #..............................# #..............................#
        DC.B      $00,$07,$FF,$FF,$E0,$0F,$FF,$FF,$F0 ; #....######################....# #...#......................#...#
        DC.B      $FF                           ; #...#......................#...# #...#......................#...#
        DC.B      $FF                           ; #...#......................#...# #...#......................#...#
        DC.B      $FF                           ; #...#......................#...# #...#......................#...#
        DC.B      $FF                           ; #...#......................#...# #...#......................#...#
        DC.B      $FF                           ; #...#......................#...# #...#......................#...#
        DC.B      $FF                           ; #...#......................#...# #...#......................#...#
        DC.B      $FF                           ; #...#......................#...# #...#......................#...#
        DC.B      $0F,$77,$FF,$FF,$EF           ; #...#......................#...# ###############################.

;---------------------------------------------------------------------------------------------------
; GetTimeout                                                                                $000FE2
;
; Selector 0 of _InternalWait. It gives the maximum wait for the internal disk.
;
; Out:   D0.L  the time in seconds, or 0 for the usual time
; Uses:  D0, A0
; Apple: OS/StartMgr/StartSearch.a:1377-1380
;
;---------------------------------------------------------------------------------------------------
GetTimeout:
        JSR       GetRawTimeOut(PC)
        ANDI.B    #$1F,D0
        RTS

;---------------------------------------------------------------------------------------------------
; SetTimeout                                                                                $000FEC
;
; Selector 1 of _InternalWait. It sets the maximum wait for the internal disk and keeps the wait
; flags.
;
; In:    D0.B  the time in seconds. A value above 31 becomes 31
; Out:   none
; Uses:  D0, D1, A0
; Apple: OS/StartMgr/StartSearch.a:1405-1416
;---------------------------------------------------------------------------------------------------
SetTimeout:
        MOVE.B    D0,-(SP)
        JSR       GetRawTimeOut(PC)
        MOVE.B    (SP)+,D1                      ; the new time
        CMPI.B    #31,D1                        ; the maximum for 5 bits
        BLS.S     SetTimeout.inRange
        MOVE.B    #31,D1
SetTimeout.inRange:
        ANDI.B    #$E0,D0                       ; the wait flags
        OR.B      D1,D0
        JMP       SetRawTimeOut(PC)             ; returns to the caller

;---------------------------------------------------------------------------------------------------
; GetWaitFlags                                                                              $001008
;
; Selector 2 of _InternalWait. It gives the wait flags.
;
; Out:   D0.L  bits 7-5 = the flags, all other bits 0
; Uses:  D0, A0
; Apple: OS/StartMgr/StartSearch.a:1391-1394
;
;---------------------------------------------------------------------------------------------------
GetWaitFlags:
        JSR       GetRawTimeOut(PC)
        ANDI.B    #$E0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; SetWaitFlags                                                                              $001012
;
; Selector 3 of _InternalWait. It sets the wait flags and keeps the time.
;
; In:    D0.B  bits 7-5 = the flags
; Out:   none
; Uses:  D0, D1, A0
; Apple: OS/StartMgr/StartSearch.a:1427-1435
;---------------------------------------------------------------------------------------------------
SetWaitFlags:
        MOVE.B    D0,-(SP)
        JSR       GetRawTimeOut(PC)
        MOVE.B    (SP)+,D1                      ; the new flags
        ANDI.B    #$E0,D1
        ANDI.B    #$1F,D0                       ; the time
        OR.B      D1,D0
        JMP       SetRawTimeOut(PC)

;---------------------------------------------------------------------------------------------------
; DisableDynWait                                                                            $001028
;
; Selector 4 of _InternalWait. After this, the start does not wait for the internal disk.
;
; Out:   none
; Uses:  D0, A0
; Apple: OS/StartMgr/StartSearch.a:1483-1487
;---------------------------------------------------------------------------------------------------
DisableDynWait:
        MOVEA.W   #kGetWaitFlags,A0
        _InternalWait
        BSET      #DynWaitBit,D0
        MOVEA.W   #kSetWaitFlags,A0
        _InternalWait
        RTS

;---------------------------------------------------------------------------------------------------
; EnableDynWait                                                                             $00103A
;
; Selector 5 of _InternalWait. After this, the start waits for the internal disk.
;
; Out:   none
; Uses:  D0, A0
; Apple: OS/StartMgr/StartSearch.a:1496-1500
;---------------------------------------------------------------------------------------------------
EnableDynWait:
        MOVEA.W   #kGetWaitFlags,A0
        _InternalWait
        BCLR      #DynWaitBit,D0
        MOVEA.W   #kSetWaitFlags,A0
        _InternalWait
        RTS

;---------------------------------------------------------------------------------------------------
; DisablePermWait                                                                           $00104C
;
; Selector 6 of _InternalWait. It sets the mark that WaitForInternal uses for a crash of the disk
; driver.
;
; Out:   none
; Uses:  D0, A0
; Apple: OS/StartMgr/StartSearch.a:1509-1513
;---------------------------------------------------------------------------------------------------
DisablePermWait:
        MOVEA.W   #kGetWaitFlags,A0
        _InternalWait
        BSET      #PermWaitBit,D0
        MOVEA.W   #kSetWaitFlags,A0
        _InternalWait
        RTS

;---------------------------------------------------------------------------------------------------
; EnablePermWait                                                                            $00105E
;
; Selector 7 of _InternalWait. It clears the mark of DisablePermWait.
;
; Out:   none
; Uses:  D0, A0
; Apple: OS/StartMgr/StartSearch.a:1522-1526
;---------------------------------------------------------------------------------------------------
EnablePermWait:
        MOVEA.W   #kGetWaitFlags,A0
        _InternalWait
        BCLR      #PermWaitBit,D0
        MOVEA.W   #kSetWaitFlags,A0
        _InternalWait
        RTS

;---------------------------------------------------------------------------------------------------
; GetRawTimeOut                                                                             $001070
;
; Reads the byte with the time and the wait flags from the parameter RAM.
;
; Out:   D0.L  the byte
;        Z     set: the byte is 0
; Uses:  D0, A0
; Apple: OS/StartMgr/StartSearch.a:1466-1474
;---------------------------------------------------------------------------------------------------
GetRawTimeOut:
        CLR.B     -(SP)                         ; 1 byte on the stack, for the result
        MOVEA.L   SP,A0
        MOVE.L    #$00010001,D0                 ; 1 byte at address 1
        _ReadXPRam
        MOVEQ     #0,D0
        MOVE.B    (SP)+,D0
        RTS

;---------------------------------------------------------------------------------------------------
; SetRawTimeOut                                                                             $001082
;
; Writes the byte with the time and the wait flags to the parameter RAM.
;
; In:    D0.B  the byte
; Out:   none
; Uses:  D0, A0
; Apple: OS/StartMgr/StartSearch.a:1446-1454
;---------------------------------------------------------------------------------------------------
SetRawTimeOut:
        MOVE.B    D0,-(SP)
        MOVEA.L   SP,A0
        MOVE.L    #$00010001,D0                 ; 1 byte at address 1
        _WriteXPRam
        MOVE.B    (SP)+,D0                      ; also removes the byte from the stack
        RTS
