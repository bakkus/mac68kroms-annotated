; NMRemove.s
; Glue for C: calls the trap _NMRemove
; $016716-$01671E
;
; The start of GetPID.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; NMRemove                                                                                  $016716
;
; Glue for C: calls the trap _NMRemove.
;
; Name:  Apple, NotificationMgr.a:84
; In:    4(SP).L  the request (NMRec)
; Out:   D0.W  0, nmTypErr or qErr
; Uses:  D0, A0
; Apple: Toolbox/NotificationMgr/NotificationMgr.a:83-90
;---------------------------------------------------------------------------------------------------
NMRemove:
        MOVEA.L   4(SP),A0
        _NMRemove
        RTS
