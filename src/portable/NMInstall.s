; NMInstall.s
; Glue for C: calls the trap _NMInstall
; $01670E-$016716
;
; The start of GetPID.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; NMInstall                                                                                 $01670E
;
; Glue for C: calls the trap _NMInstall.
;
; Name:  Apple, NotificationMgr.a:75
; In:    4(SP).L  the request (NMRec)
; Out:   D0.W  0, or nmTypErr
; Uses:  D0, A0
; Apple: Toolbox/NotificationMgr/NotificationMgr.a:74-81
;---------------------------------------------------------------------------------------------------
NMInstall:
        MOVEA.L   4(SP),A0
        _NMInstall
        RTS
