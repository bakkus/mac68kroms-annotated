; WaitForInternal.s
; Waits for the internal hard disk
; $0028D2-$00295E
;
; The start of FindStartupDevice.s also tells about this file.
;
; FAULTS. WaitForInternal has a fault.

;---------------------------------------------------------------------------------------------------
; WaitForInternal                                                                           $0028D2
;
; Waits for the internal hard disk. SCSIGet switches its power on, and it needs some time until
; it is ready. Without this wait, the Macintosh boots from a different disk, or shows the
; question mark. If the disk does not come in time, the routine sets a flag, and the next boots do
; not wait. TryDevice ($01029C) clears the flag if it finds the disk.
;
; In:    SCSIPoll  bits 0 to 2 = the SCSI ID of this disk, from the parameter RAM
; Out:   none
; Uses:  D0, D1, A0
; Apple: OS/StartMgr/StartSearch.a:629-737
;---------------------------------------------------------------------------------------------------
WaitForInternal:
        MOVEM.L   D5/A2,-(SP)
        MOVEA.W   #kGetWaitFlags,A0
        _InternalWait
        ANDI.B    #$80,D0                       ; DynWaitBit
        BNE.S     WaitForInternal.RawExit       ; the disk did not come at an earlier start: do not wait
        SUBA.L    A0,A0                         ; kGetTimeout
        _InternalWait
        BNE.S     WaitForInternal.UseGivenTime  ; the user or a program set a time
        MOVE.W    #$14,D0                       ; the usual time: 20 seconds
WaitForInternal.UseGivenTime:
        MULU.W    #60,D0                        ; seconds to ticks. Ticks started at 0 in this boot
        MOVE.L    D0,D5
        ; Set a mark in the parameter RAM during the wait. If the disk driver crashes, the mark
        ; stays. But this ROM never examines the mark (bit 6). The comment in the 1994 source tells
        ; that the next boot then does not wait. The test at $0028DC looks only at bit 7.
        MOVEA.W   #kDisablePermWait,A0
        _InternalWait
        ; The loop: load the driver from the disk, and look for its drive.
WaitForInternal.WaitForIt:
        MOVE.W    KeyMap+6,D0
        CMPI.W    #CmdShiftOptDel,D0
        BEQ.S     WaitForInternal.RawExit       ; the user does not want this disk. This exit does not clear the mark
        MOVEQ     #0,D1
        MOVE.B    SCSIPoll,D1                   ; D1 = the SCSI ID
        ANDI.B    #7,D1
        MOVEQ     #0,D0
        BSET      D1,D0                         ; D0 = a mask with only this ID
        MOVE.L    A0,-(SP)
        ; A call of SCSIBoots.
WaitForInternal.3:
        LEA       SCSIBoots-WaitForInternal.3.L,A0
        JSR       WaitForInternal.3(PC,A0.L)
        MOVEA.L   (SP)+,A0
        BEQ.S     WaitForInternal.MyExit        ; the ID has no driver and cannot get one later: stop
        SUBA.L    A2,A2
        MOVE.W    #-33,D0
        SUB.W     D1,D0                         ; the number of its driver: -33 for ID 0, -34 for ID 1 and so on
        MOVE.W    D0,D1
WaitForInternal.FindIntHD:
        BSR.W     NextDQEntry                   ; the next drive in the queue
        BEQ.S     WaitForInternal.EndOfQueue    ; no more drives
        CMP.W     dQRefNum(A2),D1
        BNE.S     WaitForInternal.FindIntHD
        BRA.S     WaitForInternal.MyExit        ; found
WaitForInternal.EndOfQueue:
        CMP.L     Ticks,D5                      ; D5 = the end of the time
        BCS.S     WaitForInternal.NoDrivePresent ; there is no more time
        ; Wait 16 ticks before the next try.
        MOVEQ     #$F,D0
        ADD.L     Ticks,D0
WaitForInternal.DelayLoop:
        CMP.L     Ticks,D0
        BCC.S     WaitForInternal.DelayLoop     ; there is more time
        BRA.S     WaitForInternal.WaitForIt
WaitForInternal.NoDrivePresent:
        MOVEA.W   #kDisableDynWait,A0           ; no disk: do not wait at the next start
        _InternalWait
WaitForInternal.MyExit:
        MOVEA.W   #kEnablePermWait,A0           ; no crash: clear the mark
        _InternalWait
WaitForInternal.RawExit:
        MOVEM.L   (SP)+,D5/A2
        RTS
