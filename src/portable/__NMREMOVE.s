; __NMREMOVE.s
; The trap _NMRemove ($A05F)
; $016702-$01670E
;
; The start of GetPID.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; __NMREMOVE                                                                                $016702
;
; The trap _NMRemove ($A05F). This is activity too: the machine goes to full speed.
;
; Name:  Apple, NotificationMgr.a:54
; In:    A0  the request (NMRec)
; Out:   D0.W  0, nmTypErr or qErr
; Uses:  D0, A0, A1
; Apple: Toolbox/NotificationMgr/NotificationMgr.a:53-70
; Doc:   Inside Macintosh VI, chapter 24
;---------------------------------------------------------------------------------------------------
__NMREMOVE:
        MOVE.L    A0,-(SP)                      ; the argument of the C routine
        _IdleUpdate
        BSR.W     _NMRemove
        ADDQ.L    #4,SP
        RTS
