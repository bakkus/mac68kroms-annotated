; NMINIT.s
; Makes the globals of the Notification Manager in the system heap
; $015B58-$015B90
;
; The start of GetPID.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; NMINIT                                                                                    $015B58
;
; Makes the globals of the Notification Manager in the system heap. BNMQHd gets their address. The
; block starts with the queue of requests, and its first fields are thus the header of this queue.
;
; Name:  Apple, NotificationMgr.c:435
; In:    none
; Out:   BNMQHd  the globals
; Uses:  D0, A0
; Apple: Toolbox/NotificationMgr/NotificationMgr.c:433-441 (a later version)
;---------------------------------------------------------------------------------------------------
NMINIT:
        LINK.W    A6,#0
        MOVEQ     #nmhSize,D0
        MOVE.L    D0,-(SP)
        JSR       NewSCPtr(PC)                  ; all bytes are 0
        MOVE.L    D0,BNMQHd
        MOVEA.L   BNMQHd,A0
        MOVE.B    #1,nmhUseNew(A0)              ; the MBDF has no icon to complete
        MOVEQ     #$20,D0                       ; the size of a small icon
        MOVE.L    D0,-(SP)
        JSR       NewSHandle(PC)
        MOVEA.L   BNMQHd,A0
        MOVE.L    D0,nmhCopyIcon(A0)
        UNLK      A6
        RTS
        DC.B      $80+6,'NMINIT',0              ; the name of the routine for MacsBug
        DC.W      0                             ; the size of the constants after the name
