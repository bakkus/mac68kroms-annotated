; StdOval.s
; The standard routine for ovals
; $024F56-$025002
;
; The start of DrawArc.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; StdOval                                                                                   $024F56
;
; The standard routine for ovals, for all 5 verbs. CallOval uses it if the port has no grafProcs. It
; records the oval in an open picture, adds it to an open region (only to frame), and draws it. An
; oval is a round rectangle with corners as large as the rectangle. STDDEVLOOP makes the drawing on
; each screen that the oval touches.
;
; In:    4(SP).L  address of the rectangle
;        8(SP).B  verb: 0 frame, 1 paint, 2 erase, 3 invert, 4 fill
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Ovals.a:34-73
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
        PEA       StdDraw_StdOval(PC)           ; the routine that draws
        PEA       GetRect_StdOval(PC)           ; the routine that gives the rectangle
        JSR       ([$1AA0.W,ZA0,ZA0.W])         ; trap $AB28: STDDEVLOOP
        MOVEM.L   (SP)+,D7/A3-A4
        UNLK      A6
        RTD       #6

;---------------------------------------------------------------------------------------------------
; GetRect_StdOval                                                                           $024F94
;
; Gives STDDEVLOOP the rectangle around the oval. STDDEVLOOP calls it with A6 at the frame of
; StdOval.
;
; At StdDraw_StdOval is the second routine for STDDEVLOOP, with the same A6. It draws the oval on
; the current device.
;
; In:    4(SP).L  address for the result
;        A6.L  frame of StdOval
; Out:   the rectangle
; Uses:  D0, A0, A1
; Name:  Apple, Ovals.a:82 (GetRect)
; Apple: QuickDraw/Ovals.a:82-129
;---------------------------------------------------------------------------------------------------
GetRect_StdOval:
        MOVE.L    (SP)+,D0                      ; return address
        MOVEA.L   (SP)+,A1                      ; the result
        MOVEA.L   sovRect(A6),A0
        MOVE.L    (A0)+,(A1)+                   ; top and left
        MOVE.L    (A0),(A1)                     ; bottom and right
        MOVEA.L   D0,A0
        JMP       (A0)
StdDraw_StdOval:
        ; In: D7.B the verb, A3 the port, A4 the globals, A6 the frame of StdOval. It changes D0-D2,
        ;     A0 and A1.
        MOVEA.L   sovRect(A6),A0
        MOVE.W    right(A0),D0
        SUB.W     left(A0),D0
        MOVE.W    D0,h-sovSize(A6)              ; oval width = width of the rectangle
        MOVE.W    bottom(A0),D0
        SUB.W     (A0),D0
        MOVE.W    D0,-sovSize(A6)               ; oval height = height of the rectangle
        MOVE.L    A0,-(SP)                      ; for DrawArc: the rectangle
        TST.B     D7                            ; frame = 0
        BNE.S     GetRect_StdOval.NOTFR         ; not frame: the area
        TST.L     rgnSave(A3)
        BEQ.S     GetRect_StdOval.NOTRGN        ; no open region
        ; Frame with an open region: add the outline to the region.
        MOVE.L    A0,-(SP)
        MOVE.L    -sovSize(A6),-(SP)            ; width and height together
        MOVE.L    rgnBuf(A4),-(SP)
        PEA       rgnIndex(A4)
        PEA       rgnMax(A4)
        JSR       ([$1A68.W,ZA0,ZA0.W])         ; trap $AB1A: PutOval
GetRect_StdOval.NOTRGN:
        MOVE.B    #1,-(SP)                      ; only the outline
        BRA.S     GetRect_StdOval.DOIT
GetRect_StdOval.NOTFR:
        CLR.B     -(SP)                         ; the full area
GetRect_StdOval.DOIT:
        MOVE.L    -sovSize(A6),-(SP)            ; width and height together
        JSR       ([$1A60.W,ZA0,ZA0.W])         ; trap $AB18: PushVerb
        CLR.W     -(SP)                         ; startAngle
        MOVE.W    #360,-(SP)                    ; arcAngle, in degrees: the full oval
        JSR       ([$1A24.W,ZA0,ZA0.W])         ; trap $AB09: DrawArc
        RTS
