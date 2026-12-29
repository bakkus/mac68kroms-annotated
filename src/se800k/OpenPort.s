; OpenPort.s
; Makes a new port
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; OpenPort
;
; Makes a new port. It gets the 2 regions of the port and continues in InitPort.
;
; In:    4(SP).L  the address of the GrafPort record
; Out:   none. The routine removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/GrafAsm.m.a:173-187
;---------------------------------------------------------------------------------------------------
OpenPort:
        CLR.L     -(SP)                         ; space for the result
        JSR       NewRgn(PC)
        CLR.L     -(SP)                         ; result 1 stays on the stack
        JSR       NewRgn(PC)
        MOVEA.L   $C(SP),A0                     ; the port, above the 2 results
        MOVE.L    (SP)+,clipRgn(A0)
        MOVE.L    (SP)+,visRgn(A0)
