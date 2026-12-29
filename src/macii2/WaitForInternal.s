; WaitForInternal.s
; Waits for the internal hard disk
; $0015EA-$00166C
;
; The start of FindStartupDevice.s also tells about this file.
;
; FAULTS. WaitForInternal has a fault.

;---------------------------------------------------------------------------------------------------
; WaitForInternal                                                                           $0015EA
;
; Waits for the internal hard disk. The disk starts at the same time as the computer, and the
; computer is faster. Without this wait, the Macintosh boots from a different disk, or shows the
; question mark. If the disk does not come in time, the routine sets a flag, and the next boots do
; not wait.
;
; In:    D3.L  high word: the type of the operating system, which selects the driver on the disk
;        SCSIPoll  bits 0 to 2 = the SCSI ID of this disk, from the parameter RAM
; Out:   none
; Uses:  D0, D1, A0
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
        MOVE.W    #$14,D0                       ; the usual time: 20 seconds
WaitForInternal.haveTime:
        MULU.W    #60,D0                        ; seconds to ticks. Ticks started at 0 in this boot
        MOVE.L    D0,D5
        ; Set a mark in the parameter RAM during the wait. If the disk driver crashes, the mark
        ; stays. But this ROM never examines the mark (bit 6). The comment in the 1994 source tells
        ; that the next boot then does not wait. The test at $0015F4 looks only at bit 7.
        MOVEA.W   #kDisablePermWait,A0
        _InternalWait
        ; The loop: load the driver from the disk, and look for its drive.
WaitForInternal.poll:
        MOVE.W    KeyMap+6,D0
        CMPI.W    #CmdShiftOptDel,D0
        BEQ.S     WaitForInternal.exit          ; the user does not want this disk. This exit does not clear the mark
        MOVEQ     #0,D1
        MOVE.B    SCSIPoll,D1                   ; D1 = the SCSI ID
        ANDI.B    #7,D1
        MOVEQ     #0,D0
        BSET      D1,D0                         ; D0 = a mask with only this ID
        JSR       SCSIBoots(PC)
        BEQ.S     WaitForInternal.done          ; no driver for this ID can start: do not wait
        SUBA.L    A2,A2
        MOVE.W    #-33,D0
        SUB.W     D1,D0                         ; the number of its driver: -33 for ID 0, -34 for ID 1 and so on
        MOVE.W    D0,D1
WaitForInternal.nextDrive:
        BSR.W     NextDQEntry
        BEQ.S     WaitForInternal.noDrive       ; no more drives
        CMP.W     dQRefNum(A2),D1
        BNE.S     WaitForInternal.nextDrive
        BRA.S     WaitForInternal.done          ; found
WaitForInternal.noDrive:
        CMP.L     Ticks,D5                      ; D5 = the end of the time
        BCS.S     WaitForInternal.noDisk        ; there is no more time
        ; Wait 16 ticks before the next try.
        MOVEQ     #$F,D0
        ADD.L     Ticks,D0
WaitForInternal.tick:
        CMP.L     Ticks,D0
        BCC.S     WaitForInternal.tick          ; there is more time
        BRA.S     WaitForInternal.poll
WaitForInternal.noDisk:
        MOVEA.W   #kDisableDynWait,A0           ; no disk: do not wait at the next start
        _InternalWait
WaitForInternal.done:
        MOVEA.W   #kEnablePermWait,A0           ; no crash: clear the mark
        _InternalWait
WaitForInternal.exit:
        MOVEM.L   (SP)+,D5/A2
        RTS
