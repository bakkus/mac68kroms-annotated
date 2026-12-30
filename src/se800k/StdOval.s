; StdOval.s
; The standard routine for ovals
;
; The start of FrameRoundRect.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; StdOval
;
; The standard routine for ovals, for all 5 verbs. CallOval uses it if the port has no grafProcs. It
; records the oval in an open picture, adds it to an open region (only to frame), and draws it. An
; oval is a round rectangle with corners as large as the rectangle.
;
; In:    4(SP).L  address of the rectangle
;        8(SP).B  verb: 0 frame, 1 paint, 2 erase, 3 invert, 4 fill
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Ovals.a:15-80
;---------------------------------------------------------------------------------------------------
StdOval:
        LINK.W    A6,#-4                        ; 2 words: the oval width at -2(A6), the height at -4(A6)
        MOVEM.L   D7/A3-A4,-(SP)
        MOVE.B    sovVerb(A6),D7
        JSR       CheckPic(PC)                  ; A3 = port, A4 = QuickDraw globals
        BLE.S     StdOval.NOTPIC                ; no open picture, or pnVis is less than -1
        MOVE.B    D7,-(SP)
        JSR       PutPicVerb(PC)                ; pen and patterns that the verb uses, if they changed
        MOVEQ     #$50,D0                       ; opcodes $50-$54: oval, plus the verb
        ADD.W     D7,D0
        MOVE.B    D0,-(SP)
        MOVE.L    sovRect(A6),-(SP)
        JSR       PutPicRect(PC)
StdOval.NOTPIC:
        MOVEA.L   sovRect(A6),A0
        MOVE.W    right(A0),D0
        SUB.W     left(A0),D0
        MOVE.W    D0,h-sovSize(A6)              ; oval width = width of the rectangle
        MOVE.W    bottom(A0),D0
        SUB.W     (A0),D0
        MOVE.W    D0,-sovSize(A6)               ; oval height = height of the rectangle
        MOVE.L    A0,-(SP)                      ; for DrawArc: the rectangle
        TST.B     D7                            ; frame = 0
        BNE.S     StdOval.NOTFR                 ; not frame: solid
        TST.L     rgnSave(A3)
        BEQ.S     StdOval.NOTRGN                ; no open region
        ; Frame with an open region: add the outline to the region.
        MOVE.L    A0,-(SP)
        MOVE.L    -sovSize(A6),-(SP)            ; width and height together
        MOVE.L    rgnBuf(A4),-(SP)
        PEA       rgnIndex(A4)
        PEA       rgnMax(A4)
        JSR       PutOval(PC)
StdOval.NOTRGN:
        MOVE.B    #1,-(SP)                      ; hollow = true
        BRA.S     StdOval.DOIT
StdOval.NOTFR:
        CLR.B     -(SP)                         ; hollow = false
StdOval.DOIT:
        MOVE.L    -sovSize(A6),-(SP)
        JSR       PushVerb(PC)                  ; mode and pattern for the verb in D7
        CLR.W     -(SP)                         ; startAngle = 0
        MOVE.W    #360,-(SP)                    ; arcAngle = 360: complete
        JSR       DrawArc(PC)
        MOVEM.L   (SP)+,D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP
        JMP       (A0)
