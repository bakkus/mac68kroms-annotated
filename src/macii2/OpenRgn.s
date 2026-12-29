; OpenRgn.s
; Starts to record a region
; $02387A-$0238AA
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; OpenRgn                                                                                   $02387A
;
; Starts to record a region. Each line and each framed shape, but not an arc, then adds inversion
; points to a buffer, and CloseRgn makes a region from them. The routine hides the pen during this
; time, if pnVis was not more than 0. If a polygon is also open, each line goes only into the
; polygon.
;
; An inversion point is a position (v, h). All pixels below it and to the right of it change their
; state between "in the region" and "not in the region".
;
; PROCEDURE OpenRgn
;
; In:    (A5).L    address of the QuickDraw globals
; Out:   rgnBuf    a new buffer. If memory is full, NewHandle stops with system error 25.
;        rgnIndex  0, the number of bytes in use
;        rgnMax    256, the size of the buffer
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:281-300
;---------------------------------------------------------------------------------------------------
OpenRgn:
        MOVEM.L   D3/A2-A4,-(SP)
        MOVEA.L   (A5),A4                       ; QuickDraw globals
        MOVEA.L   (A4),A0                       ; thePort
        MOVEQ     #1,D0
        MOVE.L    D0,rgnSave(A0)                ; not 0: a region is open
        CLR.W     rgnIndex(A4)                  ; the buffer is empty
        CLR.L     -(SP)                         ; space for the result
        MOVE.W    #$100,-(SP)                   ; 256 bytes: 64 points
        MOVE.W    (SP),rgnMax(A4)
        JSR       NewHandle(PC)
        MOVE.L    (SP)+,rgnBuf(A4)
        JSR       ([$1058.W,ZA0,ZA0.W])         ; _HidePen
        MOVEM.L   (SP)+,D3/A2-A4
        RTS
