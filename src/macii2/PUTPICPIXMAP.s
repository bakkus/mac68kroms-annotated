; PUTPICPIXMAP.s
; Adds a PixMap and its color table to the open picture
; $020BCE-$020BFE
;
; The start of StdComment.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PUTPICPIXMAP                                                                              $020BCE
;
; Adds a PixMap and its color table to the open picture. The PixMap goes without its base address.
;
; PROCEDURE PutPicPixMap(map: PixMapHandle)
;
; In:    4(SP).L  the PixMap
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0, A0, A1, and what the grafProcs of the port change
; Map:   PUTPICPIXMAP
; Apple: QuickDraw/Pictures.a:3645-3674
;---------------------------------------------------------------------------------------------------
PUTPICPIXMAP:
        MOVEA.L   4(SP),A0
        _HLock                                  ; PutPicData can move memory
        MOVEA.L   (A0),A0
        PEA       pmRowBytes(A0)
        MOVE.W    #pmRec-4,-(SP)
        JSR       PutPicData(PC)
        MOVEA.L   4(SP),A0
        MOVEA.L   (A0),A0
        MOVE.L    pmTable(A0),D0
        BEQ.S     PUTPICPIXMAP.NOTABLE          ; no color table
        MOVE.L    D0,-(SP)
        JSR       PUTPICTABLE(PC)
PUTPICPIXMAP.NOTABLE:
        MOVEA.L   4(SP),A0                      ; the table is written, or there is none
        _HUnlock
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS
