; COPYHANDLE.s
; Copies the data of one handle into another handle
; $01E3F0-$01E41A
;
; The start of InitCursor.s also tells about this file.
;
; FAULTS. COPYHANDLE has a fault.

;---------------------------------------------------------------------------------------------------
; COPYHANDLE                                                                                $01E3F0
;
; Copies the data of one handle into another handle. The destination gets the size of the source. If
; one of the 2 handles is NIL, the routine copies nothing.
;
; There is a fault. The change of the size can move or purge blocks. If the source is purgeable and
; goes away then, the routine copies from address 0. A later version keeps the source in memory for
; that time.
;
; In:    4(SP).L  the destination, a handle
;        8(SP).L  the source, a handle
; Out:   none. The routine removes the arguments. If the destination cannot get the size, the system
;        stops with error 25
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/QDUtil.a:4689-4730
;---------------------------------------------------------------------------------------------------
COPYHANDLE:
        MOVE.L    8(SP),D0
        BEQ.S     COPYHANDLE.done               ; no source
        MOVEA.L   D0,A0                         ; A0 = the source
        MOVE.L    4(SP),D0
        BEQ.S     COPYHANDLE.done               ; no destination
        MOVEA.L   D0,A1                         ; A1 = the destination
        _GetHandleSize
        MOVE.L    D0,D1                         ; D1 = the size
        EXG       A0,A1
        JSR       RSETHSIZE(PC)                 ; the destination gets this size
        EXG       A0,A1
        MOVEA.L   (A0),A0                       ; the addresses, after the last change of the memory
        MOVEA.L   (A1),A1
        MOVE.L    D1,D0
        _BlockMove                              ; from A0 to A1
COPYHANDLE.done:
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDQ.W    #8,SP                         ; remove the arguments
        JMP       (A0)
