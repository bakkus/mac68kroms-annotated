; OpenPort.s
; Opens a port of the old kind, with a bitmap
; $01E5DC-$01E5EA
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; OpenPort                                                                                  $01E5DC
;
; Opens a port of the old kind, with a bitmap. It makes the 2 regions of the port and puts the port
; into PortList. The code continues in InitPort, which uses the argument that is still on the stack.
;
; In:    4(SP).L  the port
; Out:   the port, which is also the current port. InitPort removes the argument
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/GrafAsm.a:443-454
;---------------------------------------------------------------------------------------------------
OpenPort:
        MOVE.L    4(SP),-(SP)                   ; for INSPORTLIST
        MOVE.L    (SP),-(SP)                    ; for NEWPORT
        JSR       NEWPORT(PC)
        JSR       INSPORTLIST(PC)
