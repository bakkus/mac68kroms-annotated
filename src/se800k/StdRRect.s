; StdRRect.s
; The standard routine for round rectangles
;
; The start of BitBlt.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; StdRRect
;
; The standard routine for round rectangles, for all 5 verbs. CallRRect uses it if the port has no
; grafProcs. It has up to 3 steps: record the shape in an open picture, add the outline to an open
; region (only to frame), and draw. To draw, a round rectangle is an arc of 360 degrees, and DrawArc
; does all the work.
;
; In:    4(SP).W  height of the corner ovals
;        6(SP).W  width of the corner ovals
;        8(SP).L  address of the rectangle
;        $C(SP).B verb: 0 frame, 1 paint, 2 erase, 3 invert, 4 fill
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: RRects.a:19-87
;---------------------------------------------------------------------------------------------------
StdRRect:
        LINK.W    A6,#0
        MOVEM.L   D7/A3-A4,-(SP)
        MOVE.B    srrVerb(A6),D7
        JSR       CheckPic(PC)                  ; A3 = port, A4 = QuickDraw globals
        BLE.S     StdRRect.NOTPIC               ; no open picture, or pnVis is less than -1
        ; Record in the picture: first the pen and the patterns that this verb uses, if they
        ; changed.
        MOVE.B    D7,-(SP)
        JSR       PutPicVerb(PC)
        MOVEA.L   picSave(A3),A0
        MOVEA.L   (A0),A0
        ; The size of the corners has a special opcode. Write it only if it is not the same as the
        ; last one in this picture.
        MOVE.L    srrOvSize(A6),D0              ; height and width together
        CMP.L     picOvSize(A0),D0
        BEQ.S     StdRRect.OVALOK               ; the same
        MOVE.L    D0,picOvSize(A0)
        MOVE.L    D0,-(SP)                      ; for PutPicLong
        MOVEQ     #$B,D0                        ; opcode OvSize
        JSR       DPutPicByte(PC)
        JSR       PutPicLong(PC)
StdRRect.OVALOK:
        MOVEQ     #$40,D0                       ; opcodes $40-$44: round rectangle, plus the verb
        ADD.W     D7,D0
        MOVE.B    D0,-(SP)
        MOVE.L    srrRect(A6),-(SP)
        JSR       PutPicRect(PC)
StdRRect.NOTPIC:
        MOVE.L    srrRect(A6),-(SP)             ; for DrawArc: the rectangle
        CLR.B     -(SP)                         ; hollow = false
        TST.B     D7
        BNE.S     StdRRect.DOIT                 ; not frame: solid
        TST.L     rgnSave(A3)
        BEQ.S     StdRRect.NOTRGN               ; no open region
        ; Frame with an open region: add the outline to the region.
        MOVE.L    srrRect(A6),-(SP)
        MOVE.L    srrOvSize(A6),-(SP)
        MOVE.L    rgnBuf(A4),-(SP)
        PEA       rgnIndex(A4)
        PEA       rgnMax(A4)
        JSR       PutOval(PC)
StdRRect.NOTRGN:
        MOVE.B    #1,(SP)                       ; change hollow to true
StdRRect.DOIT:
        MOVE.L    srrOvSize(A6),-(SP)           ; size of the corners
        JSR       PushVerb(PC)                  ; mode and pattern for the verb in D7
        CLR.W     -(SP)                         ; startAngle = 0
        MOVE.W    #360,-(SP)                    ; arcAngle = 360: complete
        JSR       DrawArc(PC)
        MOVEM.L   (SP)+,D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$A,SP
        JMP       (A0)
