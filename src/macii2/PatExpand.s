; PatExpand.s
; Makes the pattern for a drawing operation at the depth of the destination
; $01F08A-$01F36A
;
; The start of GETCCURSOR.s also tells about this file.
;
; FAULTS. PatExpand has a fault.

;---------------------------------------------------------------------------------------------------
; PatExpand                                                                                 $01F08A
;
; Makes the pattern for a drawing operation at the depth of the destination. StretchBits, DrawLine
; and DrawArc call it with their shared frame at A6. The result is in memory at qfExPat, and has one
; of 2 forms:
;
;     small   qfPatRow = 0: 16 rows of 4 bytes. The code repeats the pattern to this size
;     large   qfPatRow = the bytes in a row, a power of 2, with the masks qfPatHMask and qfPatVMask
;
; If the destination is an old port, the pattern is 8 bytes. The routine then makes a buffer on the
; stack below the frame of the caller, and it stays there after the return. For a color port, the
; pattern is the handle of a PixPat, and ExpandPixPat continues.
;
; In:    A6    the shared frame: qfLocPat, qfNewPat, qfLocMode, qfDstPix, qfDstShift, qfFColor,
;              qfBColor
;        A5.L  the A5 of the program
;        D7.L  -1 = invert a pattern of the old kind, 0 = do not
; Out:   qfExPat(A6), qfPatRow(A6), qfPatHMask(A6), qfPatVMask(A6)
;        SP    lower by the size of the buffer, for a pattern of 8 bytes
; Uses:  D0-D2, D7, A0, A1
; Apple: QuickDraw/Patterns.a:623-696
;---------------------------------------------------------------------------------------------------
PatExpand:
        TST.B     -qfNewPat(A6)
        BNE.W     ExpandPixPat                  ; the handle of a PixPat
        MOVEA.L   (SP)+,A0                      ; the return address, because the buffer goes above it
        MOVEQ     #$40,D0                       ; 64 bytes for 1, 2 and 4 bits
        MOVE.W    -qfDstShift(A6),D1
        LSR.W     #3,D1                         ; a shift of 3 gives 1
        BEQ.S     PatExpand.haveSize
        LSL.W     D1,D0                         ; 8 bits: 128 bytes. The code for this depth writes only 64
PatExpand.haveSize:
        SUBA.W    D0,SP
        MOVE.L    SP,-qfExPat(A6)
        MOVE.L    A0,-(SP)

;---------------------------------------------------------------------------------------------------
; ExpandOldPattern                                                                          $01F0A8
;
; Expands a pattern of 8 bytes to the depth of the destination, and gives it the colors for the
; transfer mode. PatExpand continues here for an old port, and ExpandPixPat calls it for a PixPat
; with patType 0.
;
; For a copy mode or an arithmetic mode, the 1 bits get the foreground pixel and the 0 bits the
; background pixel. The drawing loop then only copies. For the other modes the result is a mask: all
; bits 1 or all bits 0. The drawing loop puts the color in.
;
; The pattern starts at a fixed place in the port, and not at the edge of each shape. Thus the
; routine turns each row by the left coordinate of the bounds. patAlign moves the pattern more. For
; a vertical part of patAlign the code makes 2 copies of the 8 bytes, and starts in the first one.
;
; At 1 bit, patStretch = 2 makes each dot 2 by 2 dots. patStretch = -2 does the same with only one
; black dot in each group of 4. These 2 ways do not use the colors. Other depths ignore patStretch.
;
; In:    A6    the shared frame, with qfLocPat as the address of the 8 bytes
;        A5.L  the A5 of the program
;        D7.L  -1 = invert the pattern, 0 = do not
; Out:   the memory at qfExPat(A6), and qfPatRow, qfPatHMask, qfPatVMask
; Uses:  D0-D2, A0, A1
; Name:  ours, PSHARE in Patterns.a:699
; Apple: QuickDraw/Patterns.a:699-819
;---------------------------------------------------------------------------------------------------
ExpandOldPattern:
        LINK.W    A4,#-$20
        MOVEM.L   D3-D6/A2-A3/A5,-(SP)
        MOVE.W    -qfLocMode(A6),D0
        MOVE.W    bounds+left-qfDstPix(A6),D2   ; D2 = the horizontal offset of the port
        MOVE.L    -qfFColor(A6),D3
        MOVE.L    -qfBColor(A6),D4
        MOVE.W    -qfDstShift(A6),D5
        MOVEA.L   -qfLocPat(A6),A0
        LEA       -qfPatRow(A6),A1              ; the 3 words for the form of the pattern, then qfExPat
        ANDI.W    #$F3,D0                       ; the mode without the bits for 'pattern' and 'invert'
        BEQ.S     ExpandOldPattern.haveColors   ; a copy mode
        BTST      #5,D0
        BNE.S     ExpandOldPattern.haveColors   ; an arithmetic mode
        MOVEQ     #-1,D3                        ; a mask: 1 bits
        MOVEQ     #0,D4                         ; and 0 bits
ExpandOldPattern.haveColors:
        MOVEA.L   GrafGlobals(A5),A3
        ; The vertical part of patAlign: 0 to 7 rows.
        MOVEQ     #7,D0
        AND.W     patAlign(A3),D0
        BEQ.S     ExpandOldPattern.rowOK
        MOVE.L    (A0),-pteTwoPat(A4)
        MOVE.L    (A0)+,8-pteTwoPat(A4)
        MOVE.L    (A0),4-pteTwoPat(A4)
        MOVE.L    (A0),12-pteTwoPat(A4)
        LEA       -pteTwoPat(A4),A0
        ADDA.W    D0,A0                         ; start at this row
ExpandOldPattern.rowOK:
        ADD.W     patAlign+h(A3),D2
        MOVEQ     #7,D6
        AND.W     D6,D2                         ; D2 = 0 to 7 pixels to the left
        TST.W     D5                            ; the depth
        BNE.S     ExpandOldPattern.3            ; more than 1 bit: no patStretch
        MOVEA.L   thePort(A3),A3
        MOVE.W    patStretch(A3),D0
        CMPI.W    #-2,D0
        BEQ.S     ExpandOldPattern.thin
        CMPI.W    #2,D0
        BEQ.S     ExpandOldPattern.double
        ; Call the routine for this depth. It sets qfPatRow and the 2 masks too.
ExpandOldPattern.3:
        LEA       EXTBL1(PC),A2
        ADDA.W    0(A2,D5.W*2),A2               ; EXTBL1 has offsets from its start
        JSR       (A2)
        BRA.S     ExpandOldPattern.done
ExpandOldPattern.double:
        CLR.W     (A1)+                         ; qfPatRow = 0: 16 rows of 4 bytes
        CLR.L     (A1)+                         ; qfPatHMask and qfPatVMask
        MOVEA.L   (A1),A1                       ; the buffer
        ; Size 2 by 2: a table changes 4 pixels into 8.
        CLR.W     D0                            ; the high byte of the index must be 0
ExpandOldPattern.doubleRow:
        MOVE.B    (A0)+,D0
        EOR.B     D7,D0                         ; invert
        ROL.B     D2,D0                         ; the horizontal position
        MOVE.B    D0,-(SP)
        LSR.B     #4,D0                         ; the left 4 pixels
        MOVE.B    ExpandOldPattern.doubleTab(PC,D0.W),(A1)+ ; become 8 pixels
        MOVEQ     #$F,D0
        AND.B     (SP)+,D0                      ; the right 4 pixels
        MOVE.B    ExpandOldPattern.doubleTab(PC,D0.W),(A1)+
        MOVE.W    -2(A1),(A1)+                  ; the first 16 pixels again, to fill 32
        MOVE.L    -4(A1),(A1)+                  ; the next row is the same
        DBF       D6,ExpandOldPattern.doubleRow
        BRA.S     ExpandOldPattern.done
ExpandOldPattern.thin:
        CLR.W     (A1)+                         ; the same 3 words
        CLR.L     (A1)+
        MOVEA.L   (A1),A1
        ; Size 2 by 2, but thin: the table puts a white pixel before each pixel.
        CLR.W     D0
ExpandOldPattern.thinRow:
        MOVE.B    (A0)+,D0
        EOR.B     D7,D0
        ROL.B     D2,D0
        MOVE.B    D0,-(SP)
        LSR.B     #4,D0
        MOVE.B    ExpandOldPattern.thinTab(PC,D0.W),(A1)+ ; 4 pixels become 8
        MOVEQ     #$F,D0
        AND.B     (SP)+,D0
        MOVE.B    ExpandOldPattern.thinTab(PC,D0.W),(A1)+
        MOVE.W    -2(A1),(A1)+
        CLR.L     (A1)+                         ; the next row is white
        DBF       D6,ExpandOldPattern.thinRow
ExpandOldPattern.done:
        MOVEM.L   (SP)+,D3-D6/A2-A3/A5
        UNLK      A4
        RTS
ExpandOldPattern.doubleTab:
        DC.B      $00,$03,$0C,$0F,$30,$33,$3C,$3F,$C0,$C3,$CC,$CF,$F0,$F3,$FC,$FF ; 4 pixels become 8: each bit 2 times
        ; 4 pixels become 8: each bit with a 0 before it
ExpandOldPattern.thinTab:
        DC.B      $00,$01,$04,$05,$10,$11,$14,$15,$40,$41,$44,$45,$50,$51,$54,$55
ExpandPixPat:
        ; ExpandPixPat is the part of PatExpand for a PixPat. The expanded pixels stay in the block
        ; patXData of the pattern, thus the next operation can use them again.
        ; For a color pattern, a new expansion is necessary only if the depth or the color table is
        ; different from the last time.
        ; If only the position is different, the code turns the rows that are there. The record
        ; behind patXMap remembers the position and the color table, and patXValid the depth.
        LINK.W    A4,#-$20
        MOVEM.L   D3-D6/A2-A3/A5,-(SP)
        MOVE.L    SP,-pteSaveSP(A4)
        MOVEA.L   GrafGlobals(A5),A3
        MOVE.L    A3,-pteGlobals(A4)
        MOVE.L    A5,-pteSaveA5(A4)
        MOVEA.L   -qfLocPat(A6),A0              ; the address of the field in the port
        MOVEA.L   (A0),A0                       ; the handle
        MOVEA.L   (A0),A0                       ; the PixPat
        TST.W     patType(A0)
        BNE.S     ExpandOldPattern.colorPattern
        ; A pattern of the old kind. Expand its 8 bytes each time, because the colors of the port
        ; can be different. The buffer is patXData.
        MOVEA.L   patXData(A0),A0
        MOVEQ     #$40,D0                       ; 64 bytes, or 128 for 8 bits
        MOVE.W    -qfDstShift(A6),D1
        LSR.W     #3,D1
        BEQ.S     ExpandOldPattern.haveSize
        LSL.L     D1,D0
ExpandOldPattern.haveSize:
        JSR       RSETHSIZE(PC)
        MOVE.L    (A0),-qfExPat(A6)             ; not locked
        MOVEA.L   -qfLocPat(A6),A0
        MOVE.L    A0,-(SP)                      ; ExpandOldPattern wants the address of the 8 bytes at qfLocPat. Keep the old value
        MOVEA.L   (A0),A0
        MOVEA.L   (A0),A0
        MOVEA.L   patData(A0),A0
        MOVEA.L   (A0),A0
        MOVE.L    A0,-qfLocPat(A6)
        JSR       ExpandOldPattern(PC)
        MOVE.L    (SP)+,-qfLocPat(A6)
ExpandOldPattern.end:
        MOVEA.L   -pteSaveSP(A4),SP
        BRA.W     ExpandOldPattern.done
        ; A color pattern. Are the depth and the color table of the device the same as the last
        ; time?
ExpandOldPattern.colorPattern:
        MOVEA.L   -qfLocPat(A6),A0
        MOVEA.L   (A0),A0                       ; A0 = the PixPat handle
        MOVEA.L   (A0),A2                       ; A2 = the PixPat
        MOVEA.L   TheGDevice,A1
        MOVEA.L   (A1),A1
        MOVEA.L   gdPMap(A1),A1
        MOVEA.L   (A1),A1
        MOVE.W    pixelSize(A1),D1              ; D1 = the depth
        MOVEA.L   pmTable(A1),A1
        MOVEA.L   (A1),A1
        MOVE.L    ctSeed(A1),D0                 ; D0 = the seed
        MOVEA.L   patXMap(A2),A5
        MOVEA.L   (A5),A5                       ; A5 = the ppXInfo record
        CMP.W     patXValid(A2),D1              ; the depth of the last time, or -1
        BNE.S     ExpandOldPattern.convert
        CMP.L     LastCTable(A5),D0
        BEQ.S     ExpandOldPattern.converted
ExpandOldPattern.convert:
        MOVE.L    D0,LastCTable(A5)
        MOVE.W    D1,patXValid(A2)
        MOVE.L    A0,-(SP)
        MOVEA.L   -pteSaveA5(A4),A5             ; the program's A5 for the call
        JSR       ([$1A4C.W,ZA0,ZA0.W])         ; trap $AB13: PATCONVERT, which starts again at position 0
        ; Give the form of the pattern to the caller.
ExpandOldPattern.converted:
        MOVEA.L   -qfLocPat(A6),A0
        MOVEA.L   (A0),A0
        MOVEA.L   (A0),A0                       ; A0 = the PixPat
        MOVEA.L   patXMap(A0),A5
        MOVEA.L   (A5),A5                       ; A5 = the ppXInfo record
        MOVE.L    ([patXData.W,A0,ZA0.W]),-qfExPat(A6) ; not locked
        MOVE.W    patXRow(A5),-qfPatRow(A6)
        MOVE.W    patXHMask(A5),-qfPatHMask(A6)
        MOVE.W    patXVMask(A5),-qfPatVMask(A6)
        ; Did the position change? The saved offset includes patAlign, but this test compares it
        ; without patAlign. With a horizontal patAlign and no change, the test fails. The code below
        ; then finds a shift of 0 and only saves the same values again. This is also a bug. The
        ; new left side can be the saved offset. The test then finds no change, and the pattern is
        ; at a wrong position. This occurs only if the call before did not turn the rows.
        LEA       LastOfst(A5),A2
        MOVEA.L   thePort(A3),A1
        MOVE.W    (A2)+,D0
        CMP.W     bounds+left-qfDstPix(A6),D0
        BNE.S     ExpandOldPattern.turn
        CMP.L     (A2)+,D7                      ; LastInvert
        BNE.S     ExpandOldPattern.turn
        MOVE.W    patAlign(A3),D0
        CMP.W     (A2)+,D0                      ; LastAlign, vertical
        BNE.S     ExpandOldPattern.turn
        MOVE.W    patAlign+h(A3),D0
        CMP.W     (A2)+,D0                      ; LastAlign, horizontal
        BNE.S     ExpandOldPattern.turn
        MOVE.W    patStretch(A1),D0
        CMP.W     (A2)+,D0                      ; LastStretch
        BEQ.W     ExpandOldPattern.done         ; nothing changed
        ; Save the values for the next time. LastOfst already has its new value. After a turn of the
        ; rows, D7 is a bit number and no longer the invert flag. The next call then finds a
        ; difference and comes here one more time.
ExpandOldPattern.save:
        LEA       LastInvert(A5),A2
        MOVE.L    D7,(A2)+
        MOVEA.L   -pteGlobals(A4),A3
        MOVE.L    patAlign(A3),(A2)+            ; LastAlign
        MOVEA.L   thePort(A3),A1
        MOVE.W    patStretch(A1),(A2)+          ; LastStretch
        BRA.W     ExpandOldPattern.end
        ; Turn each row of the expanded pattern to the left, from the old position to the new one.
        ; The pixels that go out at the left come in at the right. This code does not use the
        ; vertical part of patAlign.
ExpandOldPattern.turn:
        MOVE.W    patXRow(A5),D0                ; D0 = the bytes in a row
        BNE.S     ExpandOldPattern.haveRow
        MOVEQ     #4,D0                         ; a small pattern
ExpandOldPattern.haveRow:
        MOVEA.L   patMap(A0),A1
        MOVEA.L   (A1),A1                       ; A1 = the pixel map of the source, for its height
        MOVE.W    -qfDstShift(A6),D1
        LSL.W     #3,D0                         ; bytes to bits
        MOVE.W    D0,D3                         ; D3 = the bits in a row
        MOVE.W    D0,D4
        LSR.W     D1,D4                         ; D4 = the pixels in a row
        LSR.W     #5,D0                         ; bits to long words
ExpandOldPattern.clear:
        CLR.L     -(SP)                         ; a buffer for one row, and one long word more
        DBF       D0,ExpandOldPattern.clear
        MOVE.W    bounds+left-qfDstPix(A6),D2
        ADD.W     patAlign+h(A3),D2
        MOVE.W    D2,D0                         ; the new position
        SUB.W     LastOfst(A5),D2               ; minus the old one
        MOVE.W    D0,LastOfst(A5)
        SUBQ.W    #1,D4                         ; the width is a power of 2: make a mask
        AND.W     D4,D2
        BEQ.S     ExpandOldPattern.save         ; the rows are right already
        LSL.W     D1,D2                         ; pixels to bits
        MOVE.W    D2,-pteRotShift(A4)
        MOVE.W    D3,-pteRotSize(A4)
        MOVEA.L   patXData(A0),A3
        MOVEA.L   (A3),A3                       ; A3 = the first row
        MOVEQ     #$20,D6                       ; D6 = 32, a constant
        MOVEQ     #$10,D5                       ; a small pattern has 16 rows
        TST.W     patXRow(A5)
        BEQ.S     ExpandOldPattern.nextRow
        MOVE.W    pmBounds+bottom(A1),D5
        SUB.W     pmBounds+top(A1),D5
        MOVEQ     #0,D3
        BRA.S     ExpandOldPattern.nextRow
ExpandOldPattern.row:
        MOVEA.L   SP,A2                         ; A2 = the buffer
        MOVE.W    -pteRotSize(A4),D3
        MOVE.W    -pteRotShift(A4),D2
        MOVE.W    D2,D7                         ; D7 = the bit to start at
        EXT.L     D7
        SUB.W     D7,D3                         ; D3 = the bits from there to the end of the row
ExpandOldPattern.long1:
        BFEXTU    (A3){D7:32},D0                ; 32 bits
        ADD.L     D6,D7
        SUB.W     D6,D3
        BMI.S     ExpandOldPattern.rowEnd       ; the row ends in this long word
        MOVE.L    D0,(A2)+
        BRA.S     ExpandOldPattern.long1
        ; Put the last bits of the row and the first bits of the same row together in one long word.
ExpandOldPattern.rowEnd:
        MOVE.L    D6,D1
        ADD.W     D3,D1                         ; D1 = the number of bits that are still from the end of the row
        ROL.L     D1,D0                         ; move them to the low end
        BFINS     D0,(A2){0:D1}                 ; the high bits of the long word
        NEG.W     D3                            ; D3 = the bits to fill
        BFEXTU    (A3){0:D3},D0                 ; the start of the row
        BFINS     D0,(A2){D1:D3}
        ADDQ.W    #4,A2                         ; the next long word
        SUB.W     D3,D2                         ; D2 = the bits from the start of the row that are still to do
        BLE.S     ExpandOldPattern.copyBack
ExpandOldPattern.long2:
        BFEXTU    (A3){D3:32},D0                ; 32 bits
        ADD.L     D6,D3
        SUB.W     D6,D2
        BMI.S     ExpandOldPattern.copyBack
        MOVE.L    D0,(A2)+
        BRA.S     ExpandOldPattern.long2
ExpandOldPattern.copyBack:
        MOVEA.L   SP,A2                         ; the buffer goes back into the pattern
        MOVE.W    -pteRotSize(A4),D0
        SUBQ.W    #1,D0
        LSR.W     #5,D0                         ; the number of long words, minus 1
ExpandOldPattern.long3:
        MOVE.L    (A2)+,(A3)+                   ; A3 goes to the next row
        DBF       D0,ExpandOldPattern.long3
ExpandOldPattern.nextRow:
        DBF       D5,ExpandOldPattern.row
        BRA.W     ExpandOldPattern.save
