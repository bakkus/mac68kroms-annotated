; WaitForInternal.s
; Waits for the internal hard disk (SCSI ID 0)
; $000D24-$000D86
;
; The start of FindStartupDevice.s also tells about this file.
;
; FAULTS. WaitForInternal has a fault.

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
        BEQ.S     WaitForInternal.done          ; no driver for ID 0 can start: do not wait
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
