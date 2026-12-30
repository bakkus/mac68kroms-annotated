; OLDPATTONEW.s
; Puts a pattern of the old kind, 8 bytes, into a field that has the handle of a PixPat
; $01F004-$01F08A
;
; The start of GETCCURSOR.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; OLDPATTONEW                                                                               $01F004
;
; Puts a pattern of the old kind, 8 bytes, into a field that has the handle of a PixPat. The result
; has patType 0: it belongs to the port, and QuickDraw draws it with the foreground and the
; background color.
;
; If the field already has a pattern with patType 0, the routine uses it again and changes only its
; contents. If the field is NIL or has a pattern of the program, the field gets a new PixPat. The
; pattern of the program stays in memory.
;
; The pixel map of such a pattern is not a real one. It has 1 byte in a row, but a real one has an
; even number, and it has no flag of a pixel map.
;
; In:    4(SP).L  the address of the field with the handle
;        8(SP).L  the address of the pattern, 8 bytes. It must not be in a block that moves
; Out:   the field and its PixPat. The routine removes the arguments
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Patterns.a:537-618
;---------------------------------------------------------------------------------------------------
OLDPATTONEW:
        LINK.W    A6,#0
        MOVEM.L   A2-A3,-(SP)
        MOVEA.L   optHandle(A6),A0
        MOVE.L    (A0),D0
        BEQ.S     OLDPATTONEW.GetHandle         ; no pattern
        MOVEA.L   D0,A3                         ; A3 = the PixPat
        MOVEA.L   (A3),A1
        TST.W     patType(A1)
        BEQ.S     OLDPATTONEW.GotHandle         ; a pattern of the port
OLDPATTONEW.GetHandle:
        CLR.L     -(SP)                         ; space for the result
        JSR       ([$161C.W,ZA0,ZA0.W])         ; _NewPixPat
        MOVEA.L   optHandle(A6),A0
        MOVE.L    (SP)+,(A0)
        MOVEA.L   (A0),A3
        MOVEA.L   (A3),A1
        CLR.W     patType(A1)                   ; oldPat
        MOVEA.L   patMap(A1),A1
        MOVEA.L   (A1),A1
        MOVE.L    pmTable(A1),-(SP)
        JSR       ONEBITCTABLE(PC)              ; white and black
        MOVEA.L   (A3),A1                       ; read the address again: the block can move
OLDPATTONEW.GotHandle:
        MOVE.W    #-1,patXValid(A1)             ; -1: the expanded pixels are not valid
        MOVEA.L   patData(A1),A0                ; 8 bytes, from NEWPIXPAT
        MOVEA.L   (A0),A0
        MOVEA.L   optPattern(A6),A1
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (A1)+,(A0)+
        ; Fill the pixel map from the record for 1 bit. COPYPMAP also writes pmTable, thus the
        ; routine keeps the color table on the stack.
        MOVEA.L   (A3),A2
        MOVEA.L   patMap(A2),A2
        MOVEA.L   (A2),A2
        MOVEA.L   A2,A3                         ; A3 stays at the start of the record
        MOVE.L    pmTable(A3),-(SP)
        LEA       ONEBITDATA(PC),A1
        JSR       COPYPMAP(PC)
        MOVE.W    #1,pmRowBytes(A3)             ; 1 byte in a row
        CLR.L     pmBounds(A3)                  ; top and left = 0
        MOVE.L    #$80008,pmBounds+botRight(A3) ; 8 rows of 8 pixels
        MOVE.L    (SP)+,pmTable(A3)
        MOVEM.L   (SP)+,A2-A3
        UNLK      A6
        RTD       #8
