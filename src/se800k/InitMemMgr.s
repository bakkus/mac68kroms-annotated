; InitMemMgr.s
; Sets the constants of the Memory Manager
;
; The start of GNEFilter.s also tells about this file, in the Portable that of InitIOMgr.s.

;---------------------------------------------------------------------------------------------------
; InitMemMgr
;
; Sets the constants of the Memory Manager.
;
; Out:   none
; Uses:  none
;---------------------------------------------------------------------------------------------------
InitMemMgr:
        MOVE.L    #$FFFFFF,Lo3Bytes             ; the mask for the 24 address bits. The high byte of a master pointer contains flags
        MOVE.L    #1024,MinStack                ; the minimum stack
        MOVE.L    #dfltStackSize,DefltStack     ; the usual stack (Values.inc)
        CLR.W     MMDefFlags
        RTS
