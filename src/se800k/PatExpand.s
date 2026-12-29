; PatExpand.s
; Makes a buffer of 16 rows of 32 pixels from a pattern of 8 by 8 pixels
;
; The start of InitCursor.s also tells about this file.
;
; FAULTS. PatExpand has a fault.

;---------------------------------------------------------------------------------------------------
; PatExpand
;
; Makes a buffer of 16 rows of 32 pixels from a pattern of 8 by 8 pixels. Then one long word is
; sufficient for each row on the screen. The pattern stays in position relative to the port, as
; patAlign and the offset tell.
;
; If patStretch in the port is 2, each pixel becomes 2 by 2 pixels. If patStretch is -2, only 1 of
; these 4 pixels gets the value, and the other 3 are white. All other values give the usual pattern.
; If patStretch is 2 or -2, each step of a horizontal or vertical offset moves the pattern by 2
; pixels.
;
; In:    A0.L  the address of the pattern
;        A1.L  the buffer, 64 bytes
;        D2.W  the horizontal offset from global to local coordinates
;        D7.B  -1 = invert the pattern, 0 = do not
; Out:   the buffer
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/Util.m.a:330-447
;---------------------------------------------------------------------------------------------------
PatExpand:
        LINK.W    A6,#-$10                      ; space for 2 copies of the pattern
        MOVE.L    A4,-(SP)
        MOVEA.L   GrafGlobals(A5),A4
        MOVEQ     #7,D0
        AND.W     patAlign(A4),D0
        BEQ.S     PatExpand.rowsOK              ; no vertical offset
        ; Move the pattern up: put 2 copies in sequence, and start at the offset.
        MOVE.L    (A0),-pexCopies(A6)
        MOVE.L    (A0)+,8-pexCopies(A6)
        MOVE.L    (A0),4-pexCopies(A6)
        MOVE.L    (A0),12-pexCopies(A6)
        LEA       -pexCopies(A6),A0
        ADDA.W    D0,A0                         ; start in copy 1, the 8 rows can go into copy 2
PatExpand.rowsOK:
        ADD.W     patAlign+h(A4),D2
        MOVEQ     #7,D1                         ; the counter for 8 rows, and the mask for modulo 8
        AND.W     D1,D2
        MOVEA.L   thePort(A4),A4
        MOVE.W    patStretch(A4),D0
        CMPI.W    #2,D0
        BEQ.S     PatExpand.double              ; each pixel becomes 2 by 2
        CMPI.W    #-2,D0
        BEQ.S     PatExpand.thin                ; the same, but only one pixel in 4 gets the value
        ; The usual pattern: the row contains the 8 pixels 4 times.
PatExpand.normal:
        MOVE.B    (A0)+,D0
        EOR.B     D7,D0                         ; invert, if the mode tells it
        ROL.B     D2,D0                         ; turn the row to its horizontal position
        MOVE.B    D0,(A1)+
        MOVE.B    D0,(A1)+
        MOVE.W    -2(A1),(A1)+                  ; the row is 4 bytes long
        MOVE.L    -4(A1),$1C(A1)                ; rows 8-15 are the same as rows 0-7
        DBF       D1,PatExpand.normal
        BRA.S     PatExpand.done
        ; Size 2 by 2: a table changes 4 pixels into 8.
PatExpand.double:
        CLR.W     D0                            ; the high byte of the index must be 0
PatExpand.DLOOP:
        MOVE.B    (A0)+,D0                      ; the next row
        EOR.B     D7,D0
        ROL.B     D2,D0
        MOVE.B    D0,-(SP)
        LSR.B     #4,D0                         ; the left 4 pixels
        MOVE.B    PatExpand.doubleTab(PC,D0.W),(A1)+ ; become 8 pixels
        MOVEQ     #$F,D0
        AND.B     (SP)+,D0                      ; the right 4 pixels
        MOVE.B    PatExpand.doubleTab(PC,D0.W),(A1)+
        MOVE.W    -2(A1),(A1)+
        MOVE.L    -4(A1),(A1)+                  ; the next row is the same
        DBF       D1,PatExpand.DLOOP
        BRA.S     PatExpand.done
        ; Size 2 by 2, but thin: the table puts a white pixel before each pixel.
PatExpand.thin:
        CLR.W     D0
PatExpand.THINLP:
        MOVE.B    (A0)+,D0                      ; the next row
        EOR.B     D7,D0
        ROL.B     D2,D0
        MOVE.B    D0,-(SP)
        LSR.B     #4,D0
        MOVE.B    PatExpand.thinTab(PC,D0.W),(A1)+
        MOVEQ     #$F,D0
        AND.B     (SP)+,D0
        MOVE.B    PatExpand.thinTab(PC,D0.W),(A1)+
        MOVE.W    -2(A1),(A1)+
        CLR.L     (A1)+                         ; the next row is white
        DBF       D1,PatExpand.THINLP
PatExpand.done:
        MOVEA.L   (SP)+,A4
        UNLK      A6
        RTS
PatExpand.doubleTab:
        ; 4 pixels become 8: each bit 2 times
        DC.B      $00,$03,$0C,$0F,$30,$33,$3C,$3F,$C0,$C3,$CC,$CF,$F0,$F3,$FC,$FF
PatExpand.thinTab:
        ; 4 pixels become 8: each bit with a 0 before it
        DC.B      $00,$01,$04,$05,$10,$11,$14,$15,$40,$41,$44,$45,$50,$51,$54,$55
