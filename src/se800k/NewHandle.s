; NewHandle.s
; Gets a relocatable block for QuickDraw. SetHSize changes the size of a block
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; NewHandle
;
; Gets a relocatable block for QuickDraw. It makes a Pascal function with a 16-bit size from the
; trap _NewHandle. If no memory is available, the system stops with error 25 (dsMemFullErr):
; QuickDraw does not return memory errors to the program.
;
; In:    4(SP).W  the size in bytes, no sign
; Out:   (SP).L  the handle
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/GrafAsm.m.a:61-79
;---------------------------------------------------------------------------------------------------
NewHandle:
        MOVEQ     #0,D0                         ; the high word of the size
        MOVEA.L   (SP)+,A1
        MOVE.W    (SP)+,D0
        _NewHandle
        BNE.S     MemFull_NewHandle             ; no memory
        MOVE.L    A0,(SP)
        JMP       (A1)
MemFull_NewHandle:
        MOVEQ     #dsMemFullErr,D0
        _SysError
        DC.W      $A9FF                         ; a trap to the debugger, if _SysError returns

;---------------------------------------------------------------------------------------------------
; SetHSize
;
; Changes the size of a relocatable block for QuickDraw. If _SetHandleSize gives an error, the
; system stops with error 25, as in NewHandle. A handle without a block also gives an error.
;
; In:    4(SP).W  the new size in bytes, no sign
;        6(SP).L  the handle
; Out:   none. The routine removes the arguments
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/GrafAsm.m.a:82-90
;---------------------------------------------------------------------------------------------------
SetHSize:
        MOVEQ     #0,D0
        MOVEA.L   (SP)+,A1
        MOVE.W    (SP)+,D0
        MOVEA.L   (SP)+,A0
        _SetHandleSize
        BNE.S     MemFull_NewHandle             ; an error, for example no memory
        JMP       (A1)
