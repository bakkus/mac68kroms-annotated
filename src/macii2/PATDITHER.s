; PATDITHER.s
; Selects the 4 colors of a pattern from MAKERGBPAT for the current device
; $01F5BA-$01F710
;
; The start of GETCCURSOR.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PATDITHER                                                                                 $01F5BA
;
; Selects the 4 colors of a pattern from MAKERGBPAT for the current device. The pattern is a square
; of 2 by 2 pixels that repeats, with the pixel values 0 to 3. Entry 4 of its color table has the
; color that the program asked for. From a distance, the 4 pixels together look like this color.
;
; The routine does the work for red, green and blue separately. It divides the component into
; levels, and the row of a table gives the values for the 4 pixels:
;
;     a device with 8 bits or more   13 levels from the values $0000, $5555, $AAAA and $FFFF
;     a device with fewer bits       5 levels from the values $0000 and $FFFF
;
; PATCONVERT calls the routine each time it expands such a pattern, and then finds the nearest color
; of the device for each of the 4.
;
; In:    4(SP).L  the handle of the PixPat. For another patType the routine does nothing
;        TheGDevice  the device
; Out:   entries 0 to 3 of the color table. The routine removes the argument
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Patterns.a:1893-2024
;---------------------------------------------------------------------------------------------------
PATDITHER:
        LINK.W    A6,#0
        MOVEM.L   D3/A2,-(SP)
        MOVEA.L   pdiPattern(A6),A0
        MOVEA.L   (A0),A2                       ; A2 = the PixPat
        CMPI.W    #ditherPat,patType(A2)
        BNE.W     PATDITHER.done                ; not from MAKERGBPAT
        MOVEA.L   patMap(A2),A0
        MOVEA.L   (A0),A0
        MOVEA.L   pmTable(A0),A0
        MOVEA.L   (A0),A0
        LEA       ctTable+(4*ctEntrySize)(A0),A0 ; the color of the program
        ; Make a Fixed number from each component: D0 = red, D1 = green, D2 = blue.
        MOVE.L    rgb+red(A0),D0                ; red and green
        MOVE.W    D0,D1
        CLR.W     D0                            ; without green
        SWAP      D1
        CLR.W     D1
        MOVE.W    rgb+blue(A0),D2
        SWAP      D2
        CLR.W     D2
        LEA       PATDITHER.levels13(PC),A0
        MOVE.L    #$13B13B13,D3                 ; 65536 / 13, Fixed
        MOVEA.L   TheGDevice,A1
        MOVEA.L   (A1),A1
        MOVEA.L   gdPMap(A1),A1
        MOVEA.L   (A1),A1
        CMPI.W    #8,pixelSize(A1)
        BGE.S     PATDITHER.haveTable
        LEA       PATDITHER.levels5(PC),A0
        MOVE.L    #$33333333,D3                 ; 65536 / 5, Fixed
PATDITHER.haveTable:
        DIVU.L    D3,D0                         ; D0 = the level of red, 0 to 12 or 0 to 4
        DIVU.L    D3,D1
        DIVU.L    D3,D2
        MOVEA.L   patMap(A2),A2
        MOVEA.L   (A2),A2
        MOVEA.L   pmTable(A2),A2
        MOVEA.L   (A2),A2
        LEA       ctTable(A2),A2                ; A2 = entry 0
        CLR.W     (A2)+                         ; value 0: the first pixel of an even row
        MOVE.W    0(A0,D0.W*8),(A2)+            ; a row of the table has 8 bytes: red
        MOVE.W    0(A0,D1.W*8),(A2)+            ; green
        MOVE.W    0(A0,D2.W*8),(A2)+            ; blue
        MOVE.W    #1,(A2)+                      ; value 1: the second pixel of an even row
        MOVE.W    2(A0,D0.W*8),(A2)+
        MOVE.W    2(A0,D1.W*8),(A2)+
        MOVE.W    2(A0,D2.W*8),(A2)+
        MOVE.W    #2,(A2)+                      ; value 2: the first pixel of an odd row
        MOVE.W    4(A0,D0.W*8),(A2)+
        MOVE.W    4(A0,D1.W*8),(A2)+
        MOVE.W    4(A0,D2.W*8),(A2)+
        MOVE.W    #3,(A2)+                      ; value 3: the second pixel of an odd row
        MOVE.W    6(A0,D0.W*8),(A2)+
        MOVE.W    6(A0,D1.W*8),(A2)+
        MOVE.W    6(A0,D2.W*8),(A2)+
PATDITHER.done:
        MOVEM.L   (SP)+,D3/A2
        UNLK      A6
        RTD       #4
PATDITHER.levels13:
        DC.W      $0000,$0000,$0000,$0000       ; level 0, the values for the pixels 0 to 3
        DC.W      $5555,$0000,$0000,$0000       ; 1
        DC.W      $5555,$0000,$0000,$5555       ; 2
        DC.W      $5555,$5555,$0000,$5555       ; 3
        DC.W      $5555,$5555,$5555,$5555       ; 4
        DC.W      $AAAA,$5555,$5555,$5555       ; 5
        DC.W      $AAAA,$5555,$5555,$AAAA       ; 6
        DC.W      $AAAA,$AAAA,$5555,$AAAA       ; 7
        DC.W      $AAAA,$AAAA,$AAAA,$AAAA       ; 8
        DC.W      $FFFF,$AAAA,$AAAA,$AAAA       ; 9
        DC.W      $FFFF,$AAAA,$AAAA,$FFFF       ; 10
        DC.W      $FFFF,$FFFF,$AAAA,$FFFF       ; 11
        DC.W      $FFFF,$FFFF,$FFFF,$FFFF       ; 12
PATDITHER.levels5:
        DC.W      $0000,$0000,$0000,$0000       ; level 0
        DC.W      $FFFF,$0000,$0000,$0000       ; 1
        DC.W      $FFFF,$0000,$0000,$FFFF       ; 2
        DC.W      $FFFF,$FFFF,$0000,$FFFF       ; 3
        DC.W      $FFFF,$FFFF,$FFFF,$FFFF       ; 4
