; getTimeMgrType.s
; Selector 'tmgr': the version of the Time Manager
; $016BC0-$016BF8
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; getTimeMgrType                                                                            $016BC0
;
; Selector 'tmgr': the version of the Time Manager. The function installs a task with $FFFF as its
; type, and looks at the bits that _InsTime changes: no change of bit 15 = version 1, no change of
; bit 14 = version 2. _InsTime of this ROM clears both, thus the answer is 3 here, the extended Time
; Manager.
;
; Name:  Apple, GestaltFunction.a:963
; In:    4(SP).L  address of the answer
;        8(SP).L  the selector
; Out:   $C(SP).W  0
; Uses:  D0, D1, A0
; Apple: OS/Gestalt/GestaltFunction.a:963-979
;---------------------------------------------------------------------------------------------------
getTimeMgrType:
        SUBA.W    #tmQSize,SP
        MOVEA.L   SP,A0
        CLR.L     tmCount(A0)                   ; "avoid bug in standard time mgr" (GestaltFunction.a:965)
        MOVE.W    #-1,qType(A0)
        _InsTime
        MOVEQ     #1,D1
        MOVE.B    qType(A0),D0                  ; the high byte
        BMI.S     getTimeMgrType.remove         ; version 1
        ADDQ.L    #1,D1
        ADD.B     D0,D0                         ; bit 14 becomes the sign
        BMI.S     getTimeMgrType.remove         ; version 2
        ADDQ.L    #1,D1
getTimeMgrType.remove:
        _RmvTime
        ADDA.W    #tmQSize,SP
        MOVEA.L   4(SP),A0
        MOVE.L    D1,(A0)
        CLR.W     $C(SP)                        ; no error
        MOVEA.L   (SP)+,A0
        ADDQ.L    #8,SP
        JMP       (A0)
