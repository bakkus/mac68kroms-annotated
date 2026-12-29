; PlanStrategy.s
; Accepts more drives after the first search
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PlanStrategy
;
; Accepts more drives after the first search. If the default startup disk is a floppy disk, it
; changes nothing, and the search never accepts a hard disk.
;
; In:    D4.W  the driver of the default startup disk
;        A3.L  the test of the last search
; Out:   A3.L  the test for the next search
; Uses:  A3
;---------------------------------------------------------------------------------------------------
PlanStrategy:
        CMPI.W    #-5,D4                        ; the .Sony driver
        BEQ.S     PlanStrategy.exit
        LEA       IsItAnything(PC),A3           ; accept each drive
PlanStrategy.exit:
        RTS
