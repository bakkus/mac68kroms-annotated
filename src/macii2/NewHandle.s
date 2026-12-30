; NewHandle.s
; Gets a relocatable block for QuickDraw. SetHSize changes the size of a block
; $01E41A-$01E450
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; NewHandle                                                                                 $01E41A
;
; Gets a relocatable block for QuickDraw. It makes a Pascal function with a 16-bit size from the
; trap _NewHandle. If no memory is available, the system stops with error 25 (dsMemFullErr).
; The program gets no error from this routine.
;
; The bytes of the block are 0. A size of 0 gives a block of 2 bytes, thus a master pointer always
; has data behind it.
;
; In:    4(SP).W  the size in bytes, no sign
; Out:   (SP).L  the handle
; Uses:  D0, A0, A1
; Apple: QuickDraw/GrafAsm.a:55-70
;---------------------------------------------------------------------------------------------------
NewHandle:
        MOVEQ     #0,D0                         ; the high word of the size
        MOVEA.L   (SP)+,A1
        MOVE.W    (SP)+,D0
        BNE.S     NewHandle.sizeOK
        MOVEQ     #2,D0                         ; 0: get 2 bytes
NewHandle.sizeOK:
        _NewHandleClear                         ; the block is all 0
        BNE.S     MemFull_NewHandle             ; no memory
        MOVE.L    A0,(SP)
        JMP       (A1)
MemFull_NewHandle:
        MOVEQ     #dsMemFullErr,D0
        JSR       ([$1524.W,ZA0,ZA0.W])         ; _SysError, which does not come back
        _Debugger                               ; for a machine where it does come back

;---------------------------------------------------------------------------------------------------
; RNEWHANDLE                                                                                $01E436
;
; The same as NewHandle, with the arguments in registers and a size of 32 bits. A size of 0 stays 0.
;
; In:    D0.L  the size in bytes
; Out:   A0.L  the handle. The block is all 0
; Uses:  D0, A0
; Apple: QuickDraw/GrafAsm.a:79-86
;---------------------------------------------------------------------------------------------------
RNEWHANDLE:
        _NewHandleClear
        BNE.S     MemFull_NewHandle             ; no memory: error 25
        RTS

;---------------------------------------------------------------------------------------------------
; SetHSize                                                                                  $01E43C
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

;---------------------------------------------------------------------------------------------------
; RSETHSIZE                                                                                 $01E44A
;
; The same as SetHSize, with the arguments in registers and a size of 32 bits.
;
; In:    A0.L  the handle
;        D0.L  the new size in bytes
; Out:   none. If _SetHandleSize gives an error, the system stops with error 25
; Uses:  D0
; Apple: QuickDraw/GrafAsm.a:102-109
;---------------------------------------------------------------------------------------------------
RSETHSIZE:
        _SetHandleSize
        BNE.S     MemFull_NewHandle             ; an error, for example no memory: error 25
        RTS
