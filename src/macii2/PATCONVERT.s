; PATCONVERT.s
; Changes the pixels of a color pattern or a color cursor to the depth and the color table of the
; current device
; $01F36A-$01F49E
;
; The start of GETCCURSOR.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PATCONVERT                                                                                $01F36A
;
; Changes the pixels of a color pattern or a color cursor to the depth and the color table of the
; current device. The result goes into patXData. A pattern and a cursor have the same first fields,
; thus one routine is sufficient.
;
; MAKESCALETBL makes a table on the stack with the new pixel for each old pixel. The routine then
; takes the pixels one by one from the source, with bit fields.
;
; A pattern whose row fits into 32 bits at the new depth repeats until a row has 32 bits. If it is
; not higher than 16 rows, it also repeats to 16 rows, and patXRow becomes 0. This is the small form
; of PatExpand. A cursor does not repeat.
;
; The code works only for a width and a height that are a power of 2, and it does not test this.
;
; In:    4(SP).L  the handle of the PixPat or color cursor
;        TheGDevice  the device
;        A5.L  the A5 of the program
; Out:   patXData and, for a pattern, the record behind patXMap. The routine removes the argument
; Uses:  D0-D2, A1
; Apple: QuickDraw/Patterns.a:1060-1230
;---------------------------------------------------------------------------------------------------
PATCONVERT:
        LINK.W    A6,#-$E
        MOVEM.L   D3-A0/A2-A4,-(SP)
        MOVE.L    SP,pcvSaveSP(A6)
        JSR       GETDEVPIX(PC)
        MOVE.W    pixelSize(A0),D6              ; D6 = the depth of the device
        EXT.L     D6                            ; a long, for the additions below
        MOVEA.L   pcvPattern(A6),A4             ; A4 = the pattern
        MOVEA.L   (A4),A1
        MOVE.W    patType(A1),D0
        BMI.S     PATCONVERT.NoDither           ; a cursor has no patXMap
        MOVEA.L   patXMap(A1),A0
        MOVEA.L   (A0),A0
        CLR.W     LastOfst(A0)                  ; the new rows are at position 0
        CMPI.W    #ditherPat,D0
        BNE.S     PATCONVERT.NoDither
        ; A pattern from MAKERGBPAT. Select its 4 colors for this device first.
        MOVE.L    A4,-(SP)
        JSR       ([$1A50.W,ZA0,ZA0.W])         ; trap $AB14: PATDITHER
        MOVEA.L   (A4),A1                       ; read the address again: the block can move
PATCONVERT.NoDither:
        MOVEA.L   patMap(A1),A3                 ; A3 = the handle of the pixel map
        MOVEA.L   (A3),A0
        MOVE.W    pixelSize(A0),D7              ; D7 = the depth of the source
        EXT.L     D7
        MOVE.W    rowBytes(A0),D0
        ANDI.W    #rbMask,D0
        MOVE.W    D0,pcvSrcRow(A6)
        CLR.W     pcvRepeatH(A6)                ; each pixel one time
        CLR.W     pcvRepeatV(A6)
        LEA       bounds+right(A0),A2
        MOVE.W    (A2),D4                       ; right
        MOVE.W    -(A2),D3                      ; bottom
        SUB.W     -(A2),D4                      ; minus left: D4 = the width
        SUB.W     -(A2),D3                      ; minus top: D3 = the height
        MOVE.W    D4,D0
        SUBQ.W    #1,D0
        MOVE.W    D0,pcvWidth(A6)
        MOVE.W    D3,D0
        SUBQ.W    #1,D0
        MOVE.W    D0,pcvHeight(A6)
        MOVE.W    patType(A1),D0
        BPL.S     PATCONVERT.NoCrsr
        LSR.W     #3,D4                         ; a cursor: the bytes in a row at 1 bit
        MULU.W    D6,D4                         ; and at the depth of the device
        BRA.S     PATCONVERT.GotReps
        ; How many times does the pattern fit into 32 bits?
PATCONVERT.NoCrsr:
        MOVEA.L   patXMap(A1),A2
        MOVEA.L   (A2),A2                       ; A2 = the ppXInfo record
        MULU.W    D6,D4                         ; D4 = the bits in a row at the depth of the device
        MOVEQ     #$20,D0
        DIVU.W    D4,D0
        SUBQ.W    #1,D0
        BMI.S     PATCONVERT.NOREPS             ; wider than 32 bits
        MOVE.W    D0,pcvRepeatH(A6)
        CLR.W     patXRow(A2)                   ; 0 = the small form
        MOVEQ     #4,D4                         ; 4 bytes in a row
        MOVEQ     #$10,D0                       ; 16 rows
        DIVU.W    D3,D0
        CMPI.W    #1,D0
        BLT.S     PATCONVERT.NOREPS2            ; higher than 16 rows: the large form with 4 bytes in a row
        MULU.W    D0,D3                         ; D3 = 16 rows
        SUBQ.W    #1,D0
        MOVE.W    D0,pcvRepeatV(A6)
        BRA.S     PATCONVERT.REPS
PATCONVERT.NOREPS:
        LSR.W     #3,D4                         ; bits to bytes
PATCONVERT.NOREPS2:
        MOVE.W    D4,patXRow(A2)                ; D4 = the bytes in a row
PATCONVERT.REPS:
        MOVE.W    D4,D0                         ; the masks for the position in the pattern
        SUBQ.W    #1,D0
        ANDI.W    #$FFFC,D0                     ; a multiple of 4: the drawing loops read long words
        MOVE.W    D0,patXHMask(A2)
        MOVE.W    D4,D0
        MULU.W    D3,D0
        SUBQ.W    #1,D0                         ; the size of the full pattern, minus 1
        MOVE.W    D0,patXVMask(A2)
PATCONVERT.GotReps:
        MOVE.W    D4,D0                         ; the size of the block
        MULU.W    D3,D0                         ; the size of the result
        MOVEA.L   (A4),A0
        MOVEA.L   patXData(A0),A0
        JSR       RSETHSIZE(PC)
        MOVE.L    (A3),-(SP)                    ; the pixel map
        MOVE.W    #$20,-(SP)                    ; the mode blend, for its bit 5: MAKESCALETBL then uses the colors of the port
        JSR       ([$1A38.W,ZA0,ZA0.W])         ; trap $AB0E: MAKESCALETBL, which leaves its table at (SP)
        MOVEA.L   (A4),A1
        MOVEA.L   ([patXData.W,A1,ZA0.W]),A2    ; A2 = the result
        MOVEQ     #0,D5                         ; D5 = the bit number in the result
PATCONVERT.NXTPASS:
        MOVEA.L   (A4),A1
        MOVEA.L   ([patData.W,A1,ZA0.W]),A3     ; A3 = the source
        MOVE.W    pcvHeight(A6),D3
PATCONVERT.NXTSCAN:
        MOVE.W    pcvRepeatH(A6),D2
PATCONVERT.NXTREP:
        MOVEQ     #0,D4                         ; D4 = the bit number in the row of the source
        MOVE.W    pcvWidth(A6),D1
PATCONVERT.NXTPXL:
        BFEXTU    (A3){D4:D7},D0                ; the old pixel
        MOVE.W    0(SP,D0.W*2),D0               ; the new pixel
        BFINS     D0,(A2){D5:D6}
        ADD.L     D7,D4
        ADD.L     D6,D5
        DBF       D1,PATCONVERT.NXTPXL
        DBF       D2,PATCONVERT.NXTREP
        ADDA.W    pcvSrcRow(A6),A3
        DBF       D3,PATCONVERT.NXTSCAN
        SUBQ.W    #1,pcvRepeatV(A6)
        BPL.S     PATCONVERT.NXTPASS            ; the full pattern one more time, below
        MOVEA.L   pcvSaveSP(A6),SP              ; this also removes the table
        MOVEM.L   (SP)+,D3-A0/A2-A4
        UNLK      A6
        RTD       #4
