; InitRSRCMgr.s
; Starts the Resource Manager with the map of the ROM
;
; The start of GNEFilter.s also tells about this file, in the Portable that of InitIOMgr.s.

;---------------------------------------------------------------------------------------------------
; InitRSRCMgr
;
; Starts the Resource Manager with the map of the ROM. No System file is open at this time.
;
; Out:   none
; Uses:  D0, A0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:1011-1027
;---------------------------------------------------------------------------------------------------
InitRSRCMgr:
        ST        SysMap                        ; negative: not initialized
        CLR.L     TopMapHndl                    ; no open files
        CLR.W     -(SP)                         ; space for the result
        _InitResources
        ADDQ.W    #2,SP                         ; ignore the result
        RTS
