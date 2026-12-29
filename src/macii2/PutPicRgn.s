; PutPicRgn.s
; Adds a region or a polygon to the open picture
; $0208B8-$0208D2
;
; The start of StdComment.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PutPicRgn                                                                                 $0208B8
;
; Adds a region or a polygon to the open picture. The two start with their size, and the routine
; uses this word as the count.
;
; PROCEDURE PutPicRgn(rgn: RgnHandle)
;
; In:    4(SP).L  the region or the polygon
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0, A0, A1, and what the grafProcs of the port change
; Map:   PUTPICRGN
; Apple: QuickDraw/Pictures.a:3213-3229
;---------------------------------------------------------------------------------------------------
PutPicRgn:
        MOVEA.L   4(SP),A0
        _HLock                                  ; PutPicData can move memory
        MOVEA.L   (A0),A0
        MOVE.L    A0,-(SP)
        MOVE.W    (A0),-(SP)                    ; rgnSize or polySize
        JSR       PutPicData(PC)
        MOVEA.L   4(SP),A0
        _HUnlock
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS
