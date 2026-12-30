; FrameRgn.s
; The calls that draw regions
; $02373A-$023780
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; FrameRgn                                                                                  $02373A
;
; Draws the edge of a region with the pen of the port, on the inner side of the region. This entry
; and the 3 entries after it only set the verb. CallRgn does all other work.
;
; PROCEDURE FrameRgn(rgn: RgnHandle)
;
; In:    4(SP).L  the region
;        (A5).L  address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Regions.m.a:83-90
;---------------------------------------------------------------------------------------------------
FrameRgn:
        MOVEQ     #frame,D0                     ; verb
        BRA.S     CallRgn

;---------------------------------------------------------------------------------------------------
; PaintRgn                                                                                  $02373E
;
; Fills a region with the pattern and the mode of the pen.
;
; PROCEDURE PaintRgn(rgn: RgnHandle)
;
; In:    4(SP).L  the region
;        (A5).L  address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Regions.m.a:94-99
;---------------------------------------------------------------------------------------------------
PaintRgn:
        MOVEQ     #paint,D0                     ; verb
        BRA.S     CallRgn

;---------------------------------------------------------------------------------------------------
; EraseRgn                                                                                  $023742
;
; Fills a region with the background pattern.
;
; PROCEDURE EraseRgn(rgn: RgnHandle)
;
; In:    4(SP).L  the region
;        (A5).L  address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Regions.m.a:103-108
;---------------------------------------------------------------------------------------------------
EraseRgn:
        MOVEQ     #erase,D0                     ; verb
        BRA.S     CallRgn

;---------------------------------------------------------------------------------------------------
; InvertRgn                                                                                 $023746
;
; Inverts the pixels in a region. If HiliteMode bit 7 is 0, it can highlight the region, as
; InvertRect.
;
; PROCEDURE InvertRgn(rgn: RgnHandle)
;
; In:    4(SP).L  the region
;        (A5).L  address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Regions.m.a:112-117
;---------------------------------------------------------------------------------------------------
InvertRgn:
        MOVEQ     #invert,D0                    ; verb
        BRA.S     CallRgn

;---------------------------------------------------------------------------------------------------
; FillRgn                                                                                   $02374A
;
; Fills a region with a pattern of the caller. The code continues in FILLCRGN, where D0 = 0 tells
; that the pattern is the address of 8 bytes, and not a PixPat.
;
; PROCEDURE FillRgn(rgn: RgnHandle; pat: Pattern)
;
; In:    8(SP).L  the region
;        4(SP).L  address of the pattern, 8 bytes
;        (A5).L  address of the QuickDraw globals
; Out:   the fill pattern of the port
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Regions.a:185
;---------------------------------------------------------------------------------------------------
FillRgn:
        MOVEQ     #0,D0                         ; a pattern of 8 bytes
        BRA.S     SHARE_FrameRgn

;---------------------------------------------------------------------------------------------------
; FILLCRGN                                                                                  $02374E
;
; Fills a region with a color pattern.
;
; PROCEDURE FillCRgn(rgn: RgnHandle; ppat: PixPatHandle)
;
; FillRgn comes in at $023750 with D0 = 0. SETFILLPAT puts the pattern into the port, and then the
; verb is fill. CallRgn is the common part of all 6 entries.
;
; In:    8(SP).L  the region
;        4(SP).L  handle of the pattern. For FillRgn: address of the pattern, 8 bytes
;        (A5).L  address of the QuickDraw globals
; Out:   the fill pattern of the port
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Regions.a:193-225
;---------------------------------------------------------------------------------------------------
FILLCRGN:
        MOVEQ     #1,D0                         ; a PixPat
SHARE_FrameRgn:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEA.L   (SP)+,A1                      ; the pattern
        MOVE.L    A0,-(SP)
        MOVE.L    A1,-(SP)
        JSR       ([$1A8C.W,ZA0,ZA0.W])         ; trap $AB23: SETFILLPAT
        MOVEQ     #fill,D0                      ; verb
CallRgn:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEA.L   (SP)+,A1                      ; region
        ; Put the verb below the region. The stack then has the arguments of StdRgn.
        MOVE.B    D0,-(SP)
        MOVE.L    A1,-(SP)
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0                       ; QuickDraw globals
        MOVEA.L   (A0),A0                       ; thePort
        MOVE.L    grafProcs(A0),D0
        ; The address of StdRgn comes from its entry in the trap table. Thus a patch of the _StdRgn
        ; trap also has an effect here.
        MOVEA.L   JStdRgn,A0                    ; does not change the Z flag
        BEQ.S     FILLCRGN.USESTD               ; grafProcs = NIL: the standard routine
        MOVEA.L   D0,A0
        MOVEA.L   rgnProc(A0),A0
FILLCRGN.USESTD:
        JMP       (A0)
