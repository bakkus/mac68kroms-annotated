; COPYPIXPAT.s
; Copies a pixel pattern into another one
; $01EFC0-$01F004
;
; The start of GETCCURSOR.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; COPYPIXPAT                                                                                $01EFC0
;
; Copies a pixel pattern into another one. Each block of the destination stays a separate block and
; gets the contents of the same block of the source.
;
; The routine first copies the fields and puts the 4 pairs of handles on the stack. The copies of
; the blocks come after that, because they move memory and the 2 addresses are then not valid.
;
; In:    4(SP).L  the destination, the handle of a PixPat
;        8(SP).L  the source, the handle of a PixPat
; Out:   the destination. The routine removes the arguments
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Patterns.a:492-533
;---------------------------------------------------------------------------------------------------
COPYPIXPAT:
        MOVEQ     #4,D0                         ; the number of words in pat1Data, the fields after the handles. No code uses it
        MOVEA.L   8(SP),A0
        MOVEA.L   (A0),A0
        MOVEA.L   4(SP),A1
        MOVEA.L   (A1),A1
        MOVE.W    (A0)+,(A1)+                   ; patType
        MOVE.L    (A0)+,-(SP)                   ; patMap
        MOVE.L    (A1)+,-(SP)
        MOVE.L    (A0)+,-(SP)                   ; patData
        MOVE.L    (A1)+,-(SP)
        MOVE.L    (A0)+,-(SP)                   ; patXData
        MOVE.L    (A1)+,-(SP)
        MOVE.W    (A0)+,(A1)+                   ; patXValid
        MOVE.L    (A0)+,-(SP)                   ; patXMap
        MOVE.L    (A1)+,-(SP)
        MOVE.L    (A0)+,(A1)+                   ; pat1Data
        MOVE.L    (A0)+,(A1)+
        JSR       ([$1A14.W,ZA0,ZA0.W])         ; trap $AB05: COPYHANDLE, patXMap
        JSR       ([$1A14.W,ZA0,ZA0.W])         ; trap $AB05: COPYHANDLE, patXData
        JSR       ([$1A14.W,ZA0,ZA0.W])         ; trap $AB05: COPYHANDLE, patData
        JSR       ([$1614.W,ZA0,ZA0.W])         ; _CopyPixMap, patMap
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDQ.W    #8,SP                         ; remove the arguments
        JMP       (A0)
