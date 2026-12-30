; StdRgn.s
; The standard routine that draws a region with a verb
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; StdRgn
;
; The standard routine that draws a region with a verb. First it records the operation in the open
; picture. Then it frames or fills the region. If the verb is frame and the user has a region open,
; it also adds the points of this region to the open one.
;
; PROCEDURE StdRgn(verb: GrafVerb; rgn: RgnHandle)
;
; In:    8(SP).B  verb: 0 = frame, 1 = paint, 2 = erase, 3 = invert, 4 = fill
;        4(SP).L  the region
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Regions.m.a:34-79
;---------------------------------------------------------------------------------------------------
StdRgn:
        LINK.W    A6,#0
        MOVEM.L   D6-D7/A2-A4,-(SP)
        MOVE.B    stgVerb(A6),D7
        JSR       CheckPic(PC)                  ; A4 = QuickDraw globals, A3 = the port
        BLE.S     StdRgn.NOTPIC                 ; no open picture, or pnVis is less than -1
        MOVE.B    D7,-(SP)
        JSR       PutPicVerb(PC)                ; the pen and the patterns, if they changed
        MOVE.W    #$80,D0                       ; picture opcodes $80 to $84, one for each verb
        ADD.W     D7,D0
        JSR       DPutPicByte(PC)
        MOVE.L    stgRgn(A6),-(SP)
        JSR       PutPicRgn(PC)                 ; the data of the region
        ; Push the region, the mode and the pattern. They are the arguments of FrRgn or of DrawRgn
        ; below.
StdRgn.NOTPIC:
        MOVE.L    stgRgn(A6),-(SP)
        JSR       PushVerb(PC)
        TST.B     D7
        BNE.S     StdRgn.NOTFR                  ; not frame
        ; Frame. If a region is open, add the points of this region to its buffer.
        TST.L     rgnSave(A3)
        BEQ.S     StdRgn.NOTRGN                 ; no region is open
        MOVE.L    stgRgn(A6),-(SP)
        MOVE.L    rgnBuf(A4),-(SP)
        PEA       rgnIndex(A4)
        PEA       rgnMax(A4)
        JSR       PutRgn(PC)
StdRgn.NOTRGN:
        JSR       FrRgn(PC)
        BRA.S     StdRgn.GOHOME
StdRgn.NOTFR:
        JSR       DrawRgn(PC)
StdRgn.GOHOME:
        MOVEM.L   (SP)+,D6-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP                         ; remove the arguments
        JMP       (A0)
