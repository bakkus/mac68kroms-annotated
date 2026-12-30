; FrameRgn.s
; The calls that draw regions
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; FrameRgn
;
; Draws the edge of a region with the pen of the port, on the inner side of the region. This entry
; and the 3 entries after it only set the verb. CallRgn does all other work.
;
; PROCEDURE FrameRgn(rgn: RgnHandle)
;
; In:    4(SP).L  the region
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Regions.m.a:83-90
;---------------------------------------------------------------------------------------------------
FrameRgn:
        MOVEQ     #frame,D0                     ; verb
        BRA.S     CallRgn

;---------------------------------------------------------------------------------------------------
; PaintRgn
;
; Fills a region with the pattern and the mode of the pen.
;
; PROCEDURE PaintRgn(rgn: RgnHandle)
;
; In:    4(SP).L  the region
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Regions.m.a:94-99
;---------------------------------------------------------------------------------------------------
PaintRgn:
        MOVEQ     #paint,D0                     ; verb
        BRA.S     CallRgn

;---------------------------------------------------------------------------------------------------
; EraseRgn
;
; Fills a region with the background pattern.
;
; PROCEDURE EraseRgn(rgn: RgnHandle)
;
; In:    4(SP).L  the region
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Regions.m.a:103-108
;---------------------------------------------------------------------------------------------------
EraseRgn:
        MOVEQ     #erase,D0                     ; verb
        BRA.S     CallRgn

;---------------------------------------------------------------------------------------------------
; InvertRgn
;
; Inverts the pixels in a region.
;
; PROCEDURE InvertRgn(rgn: RgnHandle)
;
; In:    4(SP).L  the region
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Regions.m.a:112-117
;---------------------------------------------------------------------------------------------------
InvertRgn:
        MOVEQ     #invert,D0                    ; verb
        BRA.S     CallRgn

;---------------------------------------------------------------------------------------------------
; FillRgn
;
; Fills a region with a pattern of the caller. The routine copies the pattern into the port and
; continues in CallRgn.
;
; PROCEDURE FillRgn(rgn: RgnHandle; pat: Pattern)
;
; In:    8(SP).L  the region
;        4(SP).L  address of the pattern, 8 bytes
;        (A5).L   address of the QuickDraw globals
; Out:   fillPat of the port = the pattern
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Regions.m.a:121-134
;---------------------------------------------------------------------------------------------------
FillRgn:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEA.L   (SP)+,A1                      ; pattern
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0                       ; QuickDraw globals
        MOVEA.L   (A0),A0                       ; thePort
        LEA       fillPat(A0),A0
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (A1)+,(A0)+
        MOVEQ     #fill,D0                      ; verb
        ; Apple's source has BRA.S CallRgn here. A BRA.S cannot go to the next instruction, thus the
        ; ROM has a NOP.
        NOP

;---------------------------------------------------------------------------------------------------
; CallRgn
;
; The shared end of the 5 region calls. It adds the verb to the arguments and jumps to the routine
; that draws. This is rgnProc from the grafProcs of the port, or the standard routine.
;
; In:    D0.B     verb
;        4(SP).L  the region
;        (A5).L   address of the QuickDraw globals
; Out:   none. The routine that draws returns to the caller of the region call.
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Regions.m.a:139-158
;---------------------------------------------------------------------------------------------------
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
        BEQ.S     CallRgn.USESTD                ; grafProcs = NIL: the standard routine
        MOVEA.L   D0,A0
        MOVEA.L   rgnProc(A0),A0
CallRgn.USESTD:
        JMP       (A0)
