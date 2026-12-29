; SetUpSysAppZone.s
; Makes the first heap
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SetUpSysAppZone
;
; Makes the first heap. Before BootRetry calls SetApplBase, it is the system heap and also the
; application heap. The Memory Manager can expand only the application heap. Thus this method lets
; the system heap expand while the drivers load.
;
; Out:   none
; Uses:  D0, A0
; Apple: OS/StartMgr/StartInit.a:2406-2451
;---------------------------------------------------------------------------------------------------
SetUpSysAppZone:
        LEA       SetUpSysAppZone.zoneParams(PC),A0
        _InitZone                               ; also sets TheZone
        MOVE.L    TheZone,SysZone
        MOVE.L    SysZone,RAMBase
        ; The application heap is the same heap. HeapEnd must agree with ApplZone.
        MOVEA.L   SysZone,A0
        MOVE.L    A0,ApplZone
        MOVEA.L   bkLim(A0),A0                  ; the end of the heap
        MOVE.L    A0,HeapEnd
        ; The heap must stay below the current stack and below the next stack, which BootRetry
        ; makes. Use the lower address.
        BSR.S     CompBootStack
        CMPA.L    SP,A0
        BLS.S     SetUpSysAppZone.haveStack     ; the next stack is lower
        MOVEA.L   SP,A0
SetUpSysAppZone.haveStack:
        SUBA.W    #$2000,A0                     ; the maximum length of the stack
        _SetApplLimit
        RTS
        ; The parameters for InitZone: the start of the heap, its end before it expands, the number
        ; of master pointers in a block, and the routine to call when the heap is full (none).
SetUpSysAppZone.zoneParams:
        DC.L      HeapStart                     ; Values.inc has the start for each ROM
        DC.L      HeapStart+SysZoneSize         ; the end
        DC.W      64                            ; master pointers in a block
        DC.L      0                             ; no routine
