; DISPOSGDEVICE.s
; The trap _DisposGDevice: disposes of a graphics device and all its blocks
; $018E3C-$018E84
;
; The start of BLOCKHEAD.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; DISPOSGDEVICE                                                                             $018E3C
;
; The trap _DisposGDevice: disposes of a graphics device and all its blocks. It does not take the
; device out of the device list.
;
; PROCEDURE DisposGDevice(gdh: GDHandle)
;
; In:    4(SP).L  the handle of the device
; Out:   none
; Uses:  D0, A0, A1
; Apple: QuickDraw/GDevice.a:259-280
; Doc:   Inside Macintosh V-123. It shows a function without an argument, which is wrong
;---------------------------------------------------------------------------------------------------
DISPOSGDEVICE:
        MOVEA.L   (SP)+,A1                      ; the return address. DISPOSGDHANDLES keeps A1
        MOVE.L    (SP),-(SP)                    ; a copy of the argument
        BSR.S     DISPOSGDHANDLES
        MOVEA.L   (SP)+,A0                      ; the device itself
        _DisposHandle
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; DISPOSGDHANDLES                                                                           $018E48
;
; Disposes of the blocks that belong to a graphics device: the inverse table, the cursor data, the
; cursor mask and the pixel map with its color table. The device stays, and its fields keep the old
; handles.
;
; In:    4(SP).L  the handle of the device
; Out:   none. The routine removes the argument
; Uses:  D0, A0
; Apple: QuickDraw/GDevice.a:283-307
;---------------------------------------------------------------------------------------------------
DISPOSGDHANDLES:
        MOVE.L    A1,-(SP)
        MOVEA.L   8(SP),A1                      ; the argument
        MOVEA.L   (A1),A1
        MOVE.L    gdPMap(A1),-(SP)              ; for the last step
        MOVE.L    gdITable(A1),D0
        BEQ.S     DISPOSGDHANDLES.noTable       ; there is none
        MOVEA.L   D0,A0
        _DisposHandle
DISPOSGDHANDLES.noTable:
        MOVE.L    gdCCXData(A1),D0
        BEQ.S     DISPOSGDHANDLES.noData
        MOVEA.L   D0,A0
        _DisposHandle
DISPOSGDHANDLES.noData:
        MOVE.L    gdCCXMask(A1),D0
        BEQ.S     DISPOSGDHANDLES.noMask
        MOVEA.L   D0,A0
        _DisposHandle
DISPOSGDHANDLES.noMask:
        MOVE.L    (SP)+,D0                      ; the pixel map
        BEQ.S     DISPOSGDHANDLES.noMap
        MOVE.L    D0,-(SP)                      ; argument
        JSR       ([$1610.W,ZA0,ZA0.W])         ; _DisposPixMap
DISPOSGDHANDLES.noMap:
        MOVEA.L   (SP)+,A1
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS
