; InternalWait.s
; The trap _InternalWait
; $00288A-$0028B2
;
; The start of FindStartupDevice.s also tells about this file.
;
; FAULTS. InternalWait has a fault.

;---------------------------------------------------------------------------------------------------
; InternalWait                                                                              $00288A
;
; The trap _InternalWait. It controls the wait for the internal hard disk at the start. The data is
; one byte in the parameter RAM, at address 1. Bits 4-0 are the maximum wait in seconds. Bits 7-5
; are the wait flags. A0 selects one of 8 small routines.
;
; In:    A0.W  the selector, 0 to 7, as in the table below
;        D0.B  the new value, for the selectors 1 and 3
; Out:   D0.B  the value, for the selectors 0 and 2
; Uses:  D0, D1, A0, A1
; Apple: OS/StartMgr/StartSearch.a:1339-1365
;---------------------------------------------------------------------------------------------------
InternalWait:
        MOVE.L    A0,D1
        ; This limit is an error: the table has 8 entries, and the last selector is 7. The selectors
        ; 8 and 9 use the code of EmbarkOnSearch as a table. The 1994 source has the same error.
        CMPI.W    #9,D1
        BHI.S     InternalWait.exit
        LSL.W     #1,D1                         ; 2 bytes for each entry
        LEA       InternalWait.MyTable(PC),A1
        MOVE.W    0(A1,D1.W),D1
        JSR       0(A1,D1.W)
InternalWait.exit:
        RTS
        ; The table contains the distance from its start to each routine.
InternalWait.MyTable:
        DC.W      IGETTIMEOUT-InternalWait.MyTable,ISETTIMEOUT-InternalWait.MyTable,IGETWAITFLAGS-InternalWait.MyTable,ISETWAITFLAGS-InternalWait.MyTable,IDISABLEDYNWAIT-InternalWait.MyTable,IENABLEDYNWAIT-InternalWait.MyTable,IDISABLEPERMWAIT-InternalWait.MyTable,IENABLEPERMWAIT-InternalWait.MyTable
