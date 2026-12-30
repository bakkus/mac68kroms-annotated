; MAKESCALETBL.s
; Makes a table that gives the pixel for the current device for each pixel of a pixel map with a
; different depth or other colors
; $01F49E-$01F5BA
;
; The start of GETCCURSOR.s also tells about this file.
;
; FAULTS. MAKESCALETBL has a fault.

;---------------------------------------------------------------------------------------------------
; MAKESCALETBL                                                                              $01F49E
;
; Makes a table that gives the pixel for the current device for each pixel of a pixel map with a
; different depth or other colors. The table stays on the stack of the caller after the return. It
; has one word for each possible pixel, 2 to 256 words.
;
; The first step looks for the nearest color of the device for each entry of the color table. If the
; color table has fewer entries than the pixel can have values, the others get a series of colors in
; equal steps. The highest free pixel gets the first color, and the lowest free pixel the last
; color:
;
;     mode with bit 5        from the foreground to the background color of the port
;     other modes            from black to white
;
; There is a fault. The routine does not compare the entries with the depth. If the color table has
; more entries than the pixel can have values, or a too large value in an entry, it writes after the
; end of the table. There it destroys the stack of the caller. The source of 1994 limits the number
; of entries (Patterns.a:1510-1514).
;
; In:    4(SP).W  a transfer mode
;        6(SP).L  the address of the PixMap record. The routine reads its depth and its color table
;        TheGDevice  the device
;        A5.L  the A5 of the program, for a mode with bit 5
; Out:   (SP)  the table, 2 bytes for each pixel. The routine removes the arguments
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Patterns.a:1340
;---------------------------------------------------------------------------------------------------
MAKESCALETBL:
        MOVEA.L   (SP)+,A0                      ; the return address
        MOVE.W    (SP)+,D2                      ; the mode
        MOVEA.L   (SP)+,A1                      ; the pixel map
        MOVE.W    pixelSize(A1),D1
        MOVEQ     #1,D0
        LSL.W     D1,D0                         ; the number of possible pixels
        MOVE.W    D0,D1                         ; D1 = this number
        LSR.W     #1,D0
        SUBQ.W    #1,D0
MAKESCALETBL.free:
        MOVE.L    MinusOne,-(SP)                ; -1 in each word: no color yet
        DBF       D0,MAKESCALETBL.free
        MOVE.L    A0,-(SP)                      ; the return address is now below the table
        MOVEM.L   D3-D7/A2,-(SP)
        MOVE.W    D2,D7                         ; D7 = the mode
        MOVEQ     #0,D5
        MOVE.W    D1,D5                         ; D5 = the number of possible pixels
        SUBQ.W    #8,SP                         ; space for a color. The RGB starts at 2(SP)
        MOVEQ     #-1,D6                        ; no color table: no entries
        MOVE.L    pmTable(A1),D0
        BEQ.S     MAKESCALETBL.noPredefinedColors
        MOVEA.L   D0,A2                         ; A2 = the color table
        MOVE.W    ([A2,ZA0.W],ctSize.W),D4      ; D4 = the number of the last entry
        MOVEQ     #0,D6
        MOVE.W    D4,D6                         ; D6 = the same number
MAKESCALETBL.nxtEntry:
        MOVEA.L   (A2),A0                       ; read the address again: the block can move
        MOVE.W    D4,D3                         ; D3 = the pixel of this entry
        TST.W     ctFlags(A0)                   ; bit 15: a table of a device, where the pixel is the number of the entry
        BMI.S     MAKESCALETBL.UseIndex
        MOVE.W    ctTable(A0,D4.W*8),D3         ; else the entry has the pixel in its value field
MAKESCALETBL.UseIndex:
        MOVE.W    ctTable+rgb(A0,D4.W*8),2(SP)  ; red
        MOVE.L    ctTable+rgb+green(A0,D4.W*8),4(SP) ; green and blue
        CLR.L     -(SP)                         ; space for the result
        PEA       6(SP)                         ; the RGB
        JSR       ([$16CC.W,ZA0,ZA0.W])         ; _Color2Index
        MOVE.L    (SP)+,D0
        MOVE.W    D0,$24(SP,D3.W*2)             ; the table, above 8 bytes, 6 registers and the return address
        DBF       D4,MAKESCALETBL.nxtEntry
MAKESCALETBL.noPredefinedColors:
        ADDQ.L    #1,D6                         ; make a series of colors
        SUB.L     D5,D6                         ; D6 = the entries, minus the possible pixels
        NEG.L     D6                            ; D6 = the number of free pixels
        BLE.W     MAKESCALETBL.noRelativeColors ; none
        ; Give the free pixels a series of colors. The first color is at (SP), the last color at
        ; 6(SP).
        MOVEQ     #-1,D0
        MOVE.L    D0,-(SP)                      ; the last color: white
        MOVE.W    D0,-(SP)
        CLR.L     -(SP)                         ; the first color: black
        CLR.W     -(SP)
        BTST      #5,D7
        BEQ.S     MAKESCALETBL.haveColors
        PEA       6(SP)                         ; the last color: the background of the port
        JSR       ([$1668.W,ZA0,ZA0.W])         ; _GetBackColor
        MOVE.L    SP,-(SP)                      ; the first color: the foreground of the port
        JSR       ([$1664.W,ZA0,ZA0.W])         ; _GetForeColor
        ; Make 3 Fixed numbers from the first color. Each has 1/2 more, to round. On the stack, blue
        ; is the lowest one, then green and red.
MAKESCALETBL.haveColors:
        MOVEA.L   SP,A1
        MOVEA.L   A1,A2
        MOVEQ     #2,D0
MAKESCALETBL.startColor:
        MOVE.W    #-$8000,-(SP)                 ; the fraction 1/2
        MOVE.W    (A1)+,-(SP)                   ; the integer part
        DBF       D0,MAKESCALETBL.startColor
        MOVEA.L   A2,A1
        LEA       $3C(SP,D5.W*2),A2             ; A2 = the address after the table
        SUBQ.W    #1,D6                         ; D6 = the number of steps
        BEQ.S     MAKESCALETBL.findUnused       ; one free pixel: no step
        ; Divide the distance between the 2 colors by the number of steps, for each component.
        LEA       6(A1),A0                      ; the last color
        MOVEQ     #2,D0
MAKESCALETBL.nextColor:
        MOVEQ     #0,D1
        MOVE.W    (A0)+,D1
        SUB.W     (A1)+,D1                      ; the last color minus the first color
        SCS       D7                            ; D7 = the sign
        BCC.S     MAKESCALETBL.orderedOK
        NEG.W     D1
MAKESCALETBL.orderedOK:
        SWAP      D1                            ; make it Fixed
        DIVU.L    D6,D1
        TST.B     D7
        BEQ.S     MAKESCALETBL.notFlipped
        NEG.L     D1
MAKESCALETBL.notFlipped:
        MOVE.L    D1,-(SP)                      ; one step, with its sign
        DBF       D0,MAKESCALETBL.nextColor
        MOVEM.L   (SP)+,D3-D5                   ; the steps: D3 = blue, D4 = green, D5 = red
MAKESCALETBL.findUnused:
        TST.W     -(A2)                         ; look down from the end of the table
        BPL.S     MAKESCALETBL.findUnused       ; this pixel has a color
        MOVE.W    8(SP),$C(SP)                  ; the integer parts are the RGB: red
        MOVE.W    4(SP),$E(SP)                  ; green
        MOVE.W    (SP),$10(SP)                  ; blue
        CLR.L     -(SP)                         ; space for the result
        PEA       $10(SP)                       ; the RGB
        JSR       ([$16CC.W,ZA0,ZA0.W])         ; _Color2Index
        MOVE.L    (SP)+,D0
        MOVE.W    D0,(A2)
        MOVEM.L   (SP)+,D0-D2                   ; blue, green and red
        ADD.L     D3,D0
        ADD.L     D4,D1
        ADD.L     D5,D2
        MOVEM.L   D0-D2,-(SP)
        DBF       D6,MAKESCALETBL.findUnused
        ADDA.W    #$18,SP                       ; 3 Fixed numbers and 2 colors
MAKESCALETBL.noRelativeColors:
        MOVEM.L   (SP)+,D0-D1/D3-D7/A2          ; D0 and D1 take the 8 bytes of the space for a color
        RTS                                     ; the return address is directly below the table
