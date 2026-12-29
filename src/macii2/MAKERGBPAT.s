; MAKERGBPAT.s
; Makes a pixel pattern that looks like one RGB color
; $01F710-$01F7C4
;
; The start of GETCCURSOR.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; MAKERGBPAT                                                                                $01F710
;
; Makes a pixel pattern that looks like one RGB color, also on a device that does not have this
; color. The pattern gets patType 2 (ditherPat), 8 by 8 pixels of 2 bits:
;
;     even rows   0 1 0 1 0 1 0 1
;     odd rows    2 3 2 3 2 3 2 3
;
; The color goes into entry 4 of the color table, although a pixel of 2 bits cannot have the value
; 4. Entries 0 to 3 have no useful data yet. PATDITHER fills them when the pattern gets the depth of
; a device.
;
; In:    4(SP).L  the address of the color, an RGBColor
;        8(SP).L  the handle of the PixPat, from NEWPIXPAT
; Out:   the pattern. The routine removes the arguments
; Uses:  D0, A0, A1
; Apple: QuickDraw/Patterns.a:2031-2121
;---------------------------------------------------------------------------------------------------
MAKERGBPAT:
        LINK.W    A6,#0
        MOVEM.L   A2-A3,-(SP)
        MOVEA.L   mrgPattern(A6),A1             ; A1 = the pattern
        MOVEA.L   (A1),A0
        MOVE.W    #ditherPat,patType(A0)
        MOVE.W    #-1,patXValid(A0)             ; -1: the expanded pixels are not valid
        MOVE.L    #-$55AA55AB,D0                ; $AA55AA55, gray for an old port
        MOVE.L    D0,pat1Data(A0)
        MOVE.L    D0,pat1Data+4(A0)
        MOVEA.L   patMap(A0),A3                 ; A3 = the handle of the pixel map
        MOVEA.L   (A3),A0
        MOVEA.L   pmTable(A0),A0
        MOVEQ     #ctRec+(5*ctEntrySize),D0     ; 5 entries
        JSR       RSETHSIZE(PC)
        MOVEA.L   (A0),A0
        CLR.L     -(SP)
        JSR       ([$16A0.W,ZA0,ZA0.W])         ; _GetCTSeed
        MOVE.L    (SP)+,(A0)                    ; ctSeed
        CLR.W     ctFlags(A0)                   ; the pixel value is in each entry
        MOVE.W    #4,ctSize(A0)                 ; the number of the last entry
        LEA       ctTable+(4*ctEntrySize)(A0),A0
        MOVEA.L   mrgColor(A6),A2
        MOVE.W    #4,(A0)+                      ; value
        MOVE.L    (A2)+,(A0)+                   ; red and green
        MOVE.W    (A2)+,(A0)                    ; blue
        MOVEA.L   (A1),A0
        MOVEA.L   patData(A0),A0
        MOVEQ     #$10,D0                       ; 8 rows of 2 bytes
        JSR       RSETHSIZE(PC)
        MOVEA.L   (A0),A0
        MOVE.L    #$1111BBBB,D0                 ; a row with 0 1 0 1 0 1 0 1 and a row with 2 3 2 3 2 3 2 3
        MOVE.L    D0,(A0)+
        MOVE.L    D0,(A0)+
        MOVE.L    D0,(A0)+
        MOVE.L    D0,(A0)+
        ; Fill the pixel map from the record for 1 bit, and then change the fields that are
        ; different. COPYPMAP also writes pmTable. Thus the routine keeps the color table on the
        ; stack.
        MOVEA.L   (A3),A2
        MOVE.L    pmTable(A2),-(SP)
        LEA       ONEBITDATA(PC),A1
        JSR       COPYPMAP(PC)
        MOVEA.L   (A3),A2                       ; COPYPMAP changed A2
        MOVE.L    (SP)+,pmTable(A2)
        MOVE.W    #2,pmRowBytes(A2)             ; 2 bytes in a row, without the flag of a PixMap
        CLR.L     pmBounds(A2)                  ; top and left = 0
        MOVE.L    #$80008,pmBounds+botRight(A2) ; 8 rows of 8 pixels
        MOVE.W    #2,pmPixelSize(A2)
        MOVE.W    #2,pmCmpSize(A2)
        MOVEM.L   (SP)+,A2-A3
        UNLK      A6
        RTD       #8
