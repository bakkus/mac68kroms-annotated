; GETPICPIXMAP.s
; Reads a PixMap and its color table from the picture
; $020B9A-$020BCE
;
; The start of StdComment.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GETPICPIXMAP                                                                              $020B9A
;
; Reads a PixMap and its color table from the picture. The picture has the PixMap without the base
; address. The handle of the color table in the picture has no meaning, thus the routine keeps the
; handle that the record had.
;
; PROCEDURE GetPicPixMap(map: PixMapHandle)
;
; In:    4(SP).L  the PixMap, with the handle of a color table
;        (A5).L   address of the QuickDraw globals
; Out:   the PixMap, with a base address of 0, and the color table
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Map:   GETPICPIXMAP
; Apple: QuickDraw/Pictures.a:3610-3641
;---------------------------------------------------------------------------------------------------
GETPICPIXMAP:
        MOVEA.L   4(SP),A0
        _HLock                                  ; GetPicData can move memory
        MOVEA.L   (A0),A0
        MOVE.L    pmTable(A0),-(SP)             ; keep the handle of our table
        CLR.L     (A0)+                         ; pmBaseAddr
        MOVE.L    A0,-(SP)                      ; address of pmRowBytes
        MOVE.W    #pmRec-4,-(SP)
        JSR       GetPicData(PC)
        MOVE.L    (SP)+,D0                      ; our table
        MOVEA.L   4(SP),A0
        MOVEA.L   (A0),A0
        MOVE.L    D0,pmTable(A0)
        MOVE.L    D0,-(SP)
        JSR       GETPICTABLE(PC)
        MOVEA.L   4(SP),A0
        _HUnlock
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS
