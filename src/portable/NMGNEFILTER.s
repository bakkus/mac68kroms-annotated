; NMGNEFILTER.s
; Makes a notification from the alarm of the clock
; $01642E-$0164F4
;
; The start of GetPID.s also tells about this file.
;
; FAULTS. NMGNEFILTER has faults.

;---------------------------------------------------------------------------------------------------
; NMGNEFILTER                                                                               $01642E
;
; Makes a notification from the alarm of the clock. InitGlobalVars puts the address of this routine
; into JGNEFilter. Thus GetNextEvent calls it at the end of each call.
;
; If the 2 low bits of AlarmState are 0, the alarm is on. The routine then makes a request in the
; system heap, with a small icon (the 'SICN' resource -16385) and the system beep. If the bits are
; not 0, it removes the request.
;
; FAULT: the block of the request (36 bytes) stays in the system heap at the end of each alarm. The
;        routine disposes only of the copy of the icon. The block is also lost if there is no memory
;        for the copy. The 1994 source has the same faults.
;
; Name:  Apple, NotificationMgr.c:787
; In:    AlarmState  the state of the alarm
; Out:   none
; Uses:  D0, A0, A1, and what ResErrProc changes
; Apple: Toolbox/NotificationMgr/NotificationMgr.c:785-823
;---------------------------------------------------------------------------------------------------
NMGNEFILTER:
        LINK.W    A6,#0
        MOVEM.L   D7/A3-A4,-(SP)
        MOVEA.L   BNMQHd,A0
        MOVEA.L   nmhAlarmRec(A0),A3            ; A3 = the request of the alarm, or 0
        MOVEQ     #3,D0
        AND.B     AlarmState,D0
        BNE.S     NMGNEFILTER.noAlarm           ; no alarm
        MOVE.L    A3,D0
        BNE.W     NMGNEFILTER.done              ; there is a request from an earlier call
        MOVE.W    #MapTrue,RomMapInsert         ; also look in the resources of the ROM
        SUBQ.L    #4,SP
        MOVE.L    #'SICN',-(SP)
        MOVE.W    #-$4001,-(SP)
        _GetResource
        MOVEA.L   (SP)+,A4
        MOVE.L    A4,D0
        BEQ.S     NMGNEFILTER.done              ; not found: no notification
        MOVE.L    A4,-(SP)
        JSR       GetHandleSize(PC)
        MOVE.L    D0,D7                         ; D7 = the size of the icon
        MOVEQ     #nmRefCon+4,D0                ; the size of a request
        MOVE.L    D0,-(SP)
        JSR       NewSCPtr(PC)
        MOVEA.L   D0,A3
        MOVE.L    A3,D0
        ADDQ.L    #8,SP
        BEQ.S     NMGNEFILTER.release           ; no memory
        MOVE.L    D7,-(SP)
        JSR       NewSHandle(PC)
        MOVE.L    D0,nmIcon(A3)                 ; a copy, because _ReleaseResource follows
        ADDQ.L    #4,SP
        BEQ.S     NMGNEFILTER.release           ; no memory. FAULT: the block in A3 is lost
        MOVE.L    D7,-(SP)
        MOVEA.L   nmIcon(A3),A0
        MOVE.L    (A0),-(SP)
        MOVE.L    (A4),-(SP)
        JSR       BlockMove(PC)
        MOVE.W    #nmType,qType(A3)
        MOVEQ     #-1,D0                        ; the system beep
        MOVE.L    D0,nmSound(A3)
        MOVE.L    A3,-(SP)
        JSR       NMInstall(PC)                 ; nmMark, nmStr and nmResp are 0: no mark, no alert, no response
        MOVEA.L   BNMQHd,A0
        MOVE.L    A3,nmhAlarmRec(A0)
        LEA       $10(SP),SP
NMGNEFILTER.release:
        MOVE.L    A4,-(SP)
        _ReleaseResource
        BRA.S     NMGNEFILTER.done
NMGNEFILTER.noAlarm:
        MOVE.L    A3,D0
        BEQ.S     NMGNEFILTER.done              ; there is no request: no work
        MOVE.L    A3,-(SP)
        JSR       NMRemove(PC)
        MOVE.L    nmIcon(A3),-(SP)
        JSR       DisposHandle(PC)
        MOVEA.L   BNMQHd,A0
        MOVEQ     #0,D0
        MOVE.L    D0,nmhAlarmRec(A0)            ; FAULT: the block in A3 stays in the heap
        ADDQ.L    #8,SP
NMGNEFILTER.done:
        MOVEM.L   -$C(A6),D7/A3-A4
        UNLK      A6
        RTS
        DC.B      $80+11,'NMGNEFILTER'          ; the name of the routine for MacsBug
        DC.W      0                             ; the size of the constants after the name
