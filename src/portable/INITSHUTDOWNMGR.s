; INITSHUTDOWNMGR.s
; Starts the Shutdown Manager with its selector 0, which makes its queue
; $00031C-$000322
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; INITSHUTDOWNMGR                                                                           $00031C
;
; Starts the Shutdown Manager with its selector 0, which makes its queue. The queue starts with 2
; routines of the ROM, DoDrivers and DoUnmount.
;
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: OS/StartMgr/StartInit.a:1691-1692
;---------------------------------------------------------------------------------------------------
INITSHUTDOWNMGR:
        CLR.W     -(SP)                         ; selector 0: the start of the manager
        _ShutDown
        RTS
