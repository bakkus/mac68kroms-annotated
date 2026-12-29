; ClosePort.s
; Releases the 2 regions of a port
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; ClosePort
;
; Releases the 2 regions of a port. The record stays, because it belongs to the program. If the port
; is the current one, thePort does not change.
;
; In:    4(SP).L  the address of the GrafPort record
; Out:   none. The routine removes the argument
; Uses:  D0, A0
; Apple: QuickDraw/Classic/GrafAsm.m.a:250-264
;---------------------------------------------------------------------------------------------------
ClosePort:
        MOVEA.L   4(SP),A0
        MOVEA.L   clipRgn(A0),A0
        _DisposHandle
        MOVEA.L   4(SP),A0
        MOVEA.L   visRgn(A0),A0
        _DisposHandle
        MOVE.L    (SP)+,(SP)
        RTS
