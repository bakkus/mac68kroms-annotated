; StdRRect.s
; The standard routine for round rectangles
; $021274-$021328
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; StdRRect                                                                                  $021274
;
; The standard routine for round rectangles, for all 5 verbs. CallRRect uses it if the port has no
; grafProcs. It records the shape in an open picture. Then STDDEVLOOP draws it on each screen that
; it touches, and the first drawing also adds the outline to an open region (only to frame).
;
; PROCEDURE StdRRect(verb: GrafVerb; r: Rect; ovWd, ovHt: INTEGER)
;
; In:    4(SP).W  height of the corner ovals
;        6(SP).W  width of the corner ovals
;        8(SP).L  address of the rectangle
;        $C(SP).B verb: 0 frame, 1 paint, 2 erase, 3 invert, 4 fill
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/RRects.a:36-88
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
        MOVEQ     #opOvSize,D0
        JSR       DPUTPICOP(PC)
        JSR       PutPicLong(PC)
StdRRect.OVALOK:
        MOVEQ     #$40,D0                       ; opcodes $40-$44: round rectangle, plus the verb
        ADD.W     D7,D0
        MOVE.B    D0,-(SP)                      ; only the low byte: the high byte of D7 has no meaning
        MOVE.L    srrRect(A6),-(SP)
        JSR       PutPicRect(PC)
StdRRect.NOTPIC:
        PEA       StdDraw_StdRRect(PC)          ; the routine that draws
        PEA       GetRect_StdRRect(PC)          ; the routine that gives the rectangle
        JSR       ([$1AA0.W,ZA0,ZA0.W])         ; trap $AB28: STDDEVLOOP
        MOVEM.L   (SP)+,D7/A3-A4
        UNLK      A6
        RTD       #$A

;---------------------------------------------------------------------------------------------------
; GetRect_StdRRect                                                                          $0212D2
;
; Gives STDDEVLOOP the rectangle around the shape. STDDEVLOOP calls it with A6 at the frame of
; StdRRect.
;
; StdDraw_StdRRect is the second routine for STDDEVLOOP, with the same A6. It draws the shape on
; one device. A round rectangle is an arc of 360 degrees, and DrawArc does all the work.
;
; In:    4(SP).L  address for the result
;        A6.L  frame of StdRRect
; Out:   the rectangle
; Uses:  D0, A0, A1
; Name:  Apple, RRects.a:97 (GetRect)
; Apple: QuickDraw/RRects.a:97-135
;---------------------------------------------------------------------------------------------------
GetRect_StdRRect:
        MOVE.L    (SP)+,D0                      ; return address
        MOVEA.L   (SP)+,A1                      ; the result
        MOVEA.L   srrRect(A6),A0
        MOVE.L    (A0)+,(A1)+                   ; top and left
        MOVE.L    (A0),(A1)                     ; bottom and right
        MOVEA.L   D0,A0
        JMP       (A0)
StdDraw_StdRRect:
        ; In: D7.B the verb, A3 the port, A4 the globals, A6 the frame of StdRRect. StdRRect saved
        ;     D7, A3 and A4. The code pushes the arguments of DrawArc one after another.
        MOVE.L    srrRect(A6),-(SP)
        CLR.B     -(SP)                         ; hollow = FALSE: the full area
        TST.B     D7
        BNE.S     GetRect_StdRRect.DOIT         ; not frame
        TST.L     rgnSave(A3)
        BEQ.S     GetRect_StdRRect.NOTRGN       ; no open region
        MOVE.L    srrRect(A6),-(SP)
        MOVE.L    srrOvSize(A6),-(SP)           ; width and height
        MOVE.L    rgnBuf(A4),-(SP)
        PEA       rgnIndex(A4)
        PEA       rgnMax(A4)
        JSR       ([$1A68.W,ZA0,ZA0.W])         ; trap $AB1A: PutOval adds the outline to the region
GetRect_StdRRect.NOTRGN:
        MOVE.B    #1,(SP)                       ; hollow = TRUE: only the outline
GetRect_StdRRect.DOIT:
        MOVE.L    srrOvSize(A6),-(SP)           ; width and height
        JSR       ([$1A60.W,ZA0,ZA0.W])         ; trap $AB18: PushVerb pushes the mode and the pattern
        CLR.W     -(SP)                         ; the first angle
        MOVE.W    #360,-(SP)                    ; the full circle
        JSR       ([$1A24.W,ZA0,ZA0.W])         ; trap $AB09: DrawArc
        RTS
