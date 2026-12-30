; __NMINSTALL.s
; The trap _NMInstall ($A05E)
; $0166F6-$016702
;
; The start of GetPID.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; __NMINSTALL                                                                               $0166F6
;
; The trap _NMInstall ($A05E). A new request is activity: the machine goes to full speed.
;
; Name:  Apple, NotificationMgr.a:35
; In:    A0  the request (NMRec)
; Out:   D0.W  0, or nmTypErr
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/NotificationMgr/NotificationMgr.a:34-51
; Doc:   Inside Macintosh VI, chapter 24
;---------------------------------------------------------------------------------------------------
__NMINSTALL:
        MOVE.L    A0,-(SP)                      ; the argument of the C routine
        _IdleUpdate
        BSR.W     _NMInstall
        ADDQ.L    #4,SP
        RTS
