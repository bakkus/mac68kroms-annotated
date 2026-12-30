; SetupStretch.s
; Selects the loop that changes the width of a row
;
; The start of CopyBits.s also tells about this file.
;
; FAULTS. SHRINK has a fault.

;---------------------------------------------------------------------------------------------------
; SetupStretch
;
; Selects the loop that makes a row of dots wider or less wide. There are fast loops for the usual
; ratios, and 2 slow loops that do one dot at a time for all other ratios.
;
; In:    D0.W  width of the destination
;        D1.W  width of the source
; Out:   A0.L  address of the loop
;        D0.W  ratio for the loop: the smaller width / the larger width, as a fraction of 65536. For
;        EIGHTS: destination width / source width
; Uses:  D0, D1, D3, D4, A0. The call of _FixRatio does not change the others.
; Apple: QuickDraw 1984: Stretch.a:717-808
;
; Each loop has the same interface: A0 = source row, A1 = destination row, A2 = end of the
; destination row, D4.W = ratio. Each loop writes at least one group, and stops when A1 is at the
; end or after it. EIGHTS stops only after it.
;---------------------------------------------------------------------------------------------------
SetupStretch:
        LEA       DONE_SetupStretch(PC),A0      ; for a width that is not positive
        TST.W     D0
        BLE.W     SetupStretch.found
        TST.W     D1
        BLE.W     SetupStretch.found
        LEA       ONE(PC),A0
        CMP.W     D1,D0                         ; the same width: only the heights are different
        BEQ.W     SetupStretch.found
        BLT.S     SetupStretch.SHRNKING         ; the image becomes less wide
        ; Wider. D0 = source width / destination width. FixRatio does not round, thus 2/3 is $AAAA.
SetupStretch.STRCHING:
        MOVE.W    D0,D3
        MOVE.W    D1,D4
        CLR.L     -(SP)
        MOVE.W    D1,-(SP)                      ; numer
        MOVE.W    D0,-(SP)                      ; denom
        _FixRatio
        MOVE.L    (SP)+,D0
        LEA       Double(PC),A0                 ; 1/2
        CMPI.W    #-$8000,D0
        BEQ.S     SetupStretch.found
        LEA       QUAD(PC),A0                   ; 1/4
        CMPI.W    #$4000,D0
        BEQ.S     SetupStretch.found
        LEA       Eight(PC),A0                  ; 1/8
        CMPI.W    #$2000,D0
        BEQ.S     SetupStretch.found
        LEA       SIXTEEN(PC),A0                ; 1/16
        CMPI.W    #$1000,D0
        BEQ.S     SetupStretch.found
        LEA       ONE_5(PC),A0                  ; 2/3
        CMPI.W    #$AAAA,D0
        BEQ.S     SetupStretch.found
        LEA       TRIPLE(PC),A0                 ; 1/3
        CMPI.W    #$5555,D0
        BEQ.S     SetupStretch.found
        LEA       SIX(PC),A0                    ; 1/6
        CMPI.W    #$2AAA,D0
        BEQ.S     SetupStretch.found
        ; Is the factor a multiple of 8? DIVU gives the remainder in the high word and the quotient
        ; in the low word. One AND tests the remainder and the 3 low bits of the quotient.
        EXT.L     D3
        DIVU.W    D4,D3
        MOVE.W    D3,D1                         ; the factor
        ANDI.L    #$FFFF0007,D3
        BNE.S     SetupStretch.NOMATCH          ; not a multiple of 8
        MOVE.W    D1,D0                         ; this loop gets the factor, not a fraction
        LEA       EIGHTS(PC),A0
        RTS
SetupStretch.NOMATCH:
        LEA       STRCH(PC),A0                  ; no special ratio
SetupStretch.found:
        RTS
        ; Less wide. D0 = destination width / source width.
SetupStretch.SHRNKING:
        CLR.L     -(SP)
        MOVE.W    D0,-(SP)                      ; numer
        MOVE.W    D1,-(SP)                      ; denom
        _FixRatio
        MOVE.L    (SP)+,D0
        LEA       Half(PC),A0                   ; 1/2
        CMPI.W    #-$8000,D0
        BEQ.S     SetupStretch.found
        LEA       QRTR(PC),A0                   ; 1/4
        CMPI.W    #$4000,D0
        BEQ.S     SetupStretch.found
        LEA       THREE4(PC),A0                 ; 3/4
        CMPI.W    #$C000,D0
        BEQ.S     SetupStretch.found
        LEA       SHRINK(PC),A0                 ; all other ratios
        BRA.S     SetupStretch.found

;---------------------------------------------------------------------------------------------------
; ONE
;
; Copies a row and does not change its width. StretchBits uses it if only the height changes.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
; Out:   none
; Uses:  A0, A1
; Name:  Apple, Stretch.a:816 of 1984
; Apple: QuickDraw 1984: Stretch.a:816-820 (there the local label ONE)
;
;---------------------------------------------------------------------------------------------------
ONE:
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        CMPA.L    A2,A1
        BCS.S     ONE
        RTS

;---------------------------------------------------------------------------------------------------
; THREE4
;
; Makes a row less wide, to 3/4. Of each 4 dots, the first and the last stay. The 2 in the middle
; become one dot, black if one of them is black.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
; Out:   none
; Uses:  D0-D3, A0, A1
; Apple: QuickDraw 1984: Stretch.a:827-846
;---------------------------------------------------------------------------------------------------
THREE4:
        MOVEQ     #3,D3
        ROR.L     #2,D3                         ; D3 = $C0000000
        CLR.L     -(SP)                         ; space for a long
THREE4.THREE4A:
        MOVE.L    (A0)+,D0                      ; the next long word
        MOVEQ     #7,D2                         ; 8 groups of 4 dots
THREE4.THREE4B:
        ADD.L     D0,D0                         ; the first dot to the X flag
        ADDX.L    D1,D1                         ; and from there into the result
        ; An OR of 2 bits by addition: if one of the 2 highest bits is 1, the sum with $C0000000 has
        ; a carry. The sum makes these 2 bits wrong, but they are not necessary after this.
        ADD.L     D3,D0
        ADDX.L    D1,D1
        LSL.L     #3,D0                         ; the last bit that leaves D0 is the fourth dot
        ADDX.L    D1,D1
        DBF       D2,THREE4.THREE4B
        MOVE.L    D1,(SP)                       ; write 3 bytes. A1 can be odd
        MOVE.B    1(SP),(A1)+
        MOVE.B    2(SP),(A1)+
        MOVE.B    3(SP),(A1)+
        CMPA.L    A2,A1
        BCS.S     THREE4.THREE4A
        ADDQ.W    #4,SP
        RTS

;---------------------------------------------------------------------------------------------------
; Half
;
; Makes a row less wide, to 1/2. 2 dots become one, black if one of them is black. Thus thin black
; lines stay.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
; Out:   none
; Uses:  D0-D3, A0, A1
; Apple: QuickDraw 1984: Stretch.a:853-867
;---------------------------------------------------------------------------------------------------
Half:
        MOVEQ     #3,D3
        ROR.L     #2,D3                         ; D3 = $C0000000
Half.HALF1:
        MOVE.L    (A0)+,D0                      ; the next long word
        MOVEQ     #7,D2                         ; 8 groups of 4 dots
Half.HALF2:
        ADD.L     D3,D0                         ; carry = OR of the 2 highest bits, see THREE4
        ADDX.W    D1,D1                         ; here .W and below .L. The result is the same, because only the low word goes out
        LSL.L     #2,D0
        ADD.L     D3,D0
        ADDX.L    D1,D1
        LSL.L     #2,D0
        DBF       D2,Half.HALF2
        MOVE.W    D1,(A1)+                      ; 32 dots became 16
        CMPA.L    A2,A1
        BCS.S     Half.HALF1
        RTS

;---------------------------------------------------------------------------------------------------
; QRTR
;
; Makes a row less wide, to 1/4. 4 dots become one, black if one of them is black.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
; Out:   none
; Uses:  D0-D3, A0, A1
; Apple: QuickDraw 1984: Stretch.a:874-884
;---------------------------------------------------------------------------------------------------
QRTR:
        MOVE.L    #$F0000000,D3
QRTR.QRTR1:
        MOVE.L    (A0)+,D0                      ; the next long word
        MOVEQ     #7,D2                         ; 8 groups of 4 dots
QRTR.QRTR2:
        ADD.L     D3,D0                         ; carry = OR of the 4 highest bits, see THREE4
        ADDX.L    D1,D1
        LSL.L     #4,D0
        DBF       D2,QRTR.QRTR2
        MOVE.B    D1,(A1)+                      ; 32 dots became 8
        CMPA.L    A2,A1
        BCS.S     QRTR.QRTR1
        RTS

;---------------------------------------------------------------------------------------------------
; ONE_5
;
; Makes a row wider, by 1.5. Of each 2 dots, the second one becomes 2 dots. A table changes 4 dots
; into 6, and 2 source bytes become 3 bytes.
;
; This loop has the same fault as Double. The high byte of D0 must be 0 at the start.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw 1984: Stretch.a:891-921
;---------------------------------------------------------------------------------------------------
ONE_5:
        MOVE.B    (A0)+,D0
        MOVE.W    D0,D1
        LSR.B     #4,D1                         ; the left 4 dots
        MOVE.B    ONE_5.TABLE15(PC,D1.W),D2
        LSL.L     #6,D2                         ; 6 dots, at the top of the byte. Move them up, out of the way of the next 6
        ANDI.W    #$F,D0                        ; the right 4 dots
        MOVE.B    ONE_5.TABLE15(PC,D0.W),D2
        LSL.L     #6,D2
        MOVE.B    (A0)+,D0                      ; the second byte
        MOVE.W    D0,D1
        LSR.B     #4,D1
        MOVE.B    ONE_5.TABLE15(PC,D1.W),D2
        LSL.L     #6,D2
        ANDI.W    #$F,D0
        MOVE.B    ONE_5.TABLE15(PC,D0.W),D2
        LSR.L     #2,D2                         ; 24 dots, in the 3 low bytes of D2
        SWAP      D2
        MOVE.B    D2,(A1)+                      ; bits 16-23
        SWAP      D2
        MOVE.W    D2,D1
        ROR.W     #8,D1
        MOVE.B    D1,(A1)+                      ; bits 8-15
        MOVE.B    D2,(A1)+                      ; bits 0-7
        CMPA.L    A2,A1
        BCS.S     ONE_5
        RTS
ONE_5.TABLE15:
        DC.B    $00,$0C,$10,$1C                 ; 4 dots abcd become abbcdd, in the 6 high bits. Here ab = 00
        DC.B    $60,$6C,$70,$7C                 ; ab = 01
        DC.B    $80,$8C,$90,$9C                 ; ab = 10
        DC.B    $E0,$EC,$F0,$FC                 ; ab = 11

;---------------------------------------------------------------------------------------------------
; Double
;
; Makes a row wider, by 2. A table changes 4 dots into 8.
;
; There is a bug: the code uses D0.W as an index, but reads only its low byte. The high byte must be
; 0 at the start. StretchBits calls with D0 = 4 * sbDstLongs. This is 256 or more if the destination
; is wider than 2048 dots. Then the first 4 dots of each row come from an incorrect address. After
; that, the ANDI clears the high byte. A system patch clears D0 first (AllB&WQDPatch.a:589-600).
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
;        D0.W  must be less than 256
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw 1984: Stretch.a:928-941
;---------------------------------------------------------------------------------------------------
Double:
        MOVE.B    (A0)+,D0
        MOVE.W    D0,D1
        LSR.B     #4,D1                         ; the left 4 dots. The high byte of D1 stays
        MOVE.B    Double.TABLE2(PC,D1.W),(A1)+
        ANDI.W    #$F,D0                        ; the right 4 dots
        MOVE.B    Double.TABLE2(PC,D0.W),(A1)+
        CMPA.L    A2,A1
        BCS.S     Double
        RTS
Double.TABLE2:
        DC.B    $00,$03,$0C,$0F                 ; each dot 2 times: left dots 00
        DC.B    $30,$33,$3C,$3F                 ; 01
        DC.B    $C0,$C3,$CC,$CF                 ; 10
        DC.B    $F0,$F3,$FC,$FF                 ; 11

;---------------------------------------------------------------------------------------------------
; TRIPLE
;
; Makes a row wider, by 3. A source byte becomes 3 bytes, each from a different table. The dots at
; the limits between the bytes are in 2 tables.
;
; This loop has the same fault as Double, but only for the first byte that it writes in each row.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
;        D0.W  must be less than 256
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw 1984: Stretch.a:948-969
;---------------------------------------------------------------------------------------------------
TRIPLE:
        MOVE.B    (A0)+,D0
        MOVE.W    D0,D1
        MOVE.W    D0,D2
        LSR.B     #5,D2                         ; dots 0-2
        MOVE.B    TRIPLE.TABLE3A(PC,D2.W),(A1)+
        LSR.B     #2,D1
        ANDI.W    #$F,D1                        ; dots 2-5
        MOVE.B    TRIPLE.TABLE3B(PC,D1.W),(A1)+
        ANDI.W    #7,D0                         ; dots 5-7
        MOVE.B    TRIPLE.TABLE3C(PC,D0.W),(A1)+
        CMPA.L    A2,A1
        BCS.S     TRIPLE
        RTS
TRIPLE.TABLE3A:
        DC.B    $00,$03,$1C,$1F                 ; dots abc become aaabbbcc. Here a = 0
        DC.B    $E0,$E3,$FC,$FF                 ; a = 1
TRIPLE.TABLE3B:
        DC.B    $00,$01,$0E,$0F                 ; dots cdef become cdddeeef. Here cd = 00
        DC.B    $70,$71,$7E,$7F                 ; cd = 01
        DC.B    $80,$81,$8E,$8F                 ; cd = 10
        DC.B    $F0,$F1,$FE,$FF                 ; cd = 11
TRIPLE.TABLE3C:
        DC.B    $00,$07,$38,$3F                 ; dots fgh become ffggghhh. Here f = 0
        DC.B    $C0,$C7,$F8,$FF                 ; f = 1

;---------------------------------------------------------------------------------------------------
; QUAD
;
; Makes a row wider, by 4. A table changes 4 dots into a word.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw 1984: Stretch.a:977-992
;---------------------------------------------------------------------------------------------------
QUAD:
        MOVE.B    (A0)+,D0
        MOVE.W    D0,D1
        ANDI.W    #$F0,D1
        LSR.W     #3,D1                         ; the left 4 dots * 2
        MOVE.W    QUAD.TABLE4(PC,D1.W),(A1)+
        ANDI.W    #$F,D0
        ADD.W     D0,D0                         ; the right 4 dots * 2
        MOVE.W    QUAD.TABLE4(PC,D0.W),(A1)+
        CMPA.L    A2,A1
        BCS.S     QUAD
        RTS
QUAD.TABLE4:
        DC.W    $0000,$000F,$00F0,$00FF         ; each dot 4 times: left dots 00
        DC.W    $0F00,$0F0F,$0FF0,$0FFF         ; 01
        DC.W    $F000,$F00F,$F0F0,$F0FF         ; 10
        DC.W    $FF00,$FF0F,$FFF0,$FFFF         ; 11

;---------------------------------------------------------------------------------------------------
; SIX
;
; Makes a row wider, by 6. A source byte becomes 3 words, each from a different table, in the same
; way as TRIPLE.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw 1984: Stretch.a:998-1022
;---------------------------------------------------------------------------------------------------
SIX:
        MOVE.B    (A0)+,D0
        MOVE.W    D0,D1
        ANDI.W    #$E0,D1
        LSR.B     #4,D1                         ; dots 0-2, * 2
        MOVE.W    SIX.TABLE6A(PC,D1.W),(A1)+
        MOVE.W    D0,D1
        ANDI.W    #$3C,D1
        LSR.B     #1,D1                         ; dots 2-5, * 2
        MOVE.W    SIX.TABLE6B(PC,D1.W),(A1)+
        MOVE.W    D0,D1
        ANDI.W    #7,D1
        ADD.W     D1,D1                         ; dots 5-7, * 2
        MOVE.W    SIX.TABLE6C(PC,D1.W),(A1)+
        CMPA.L    A2,A1
        BCS.S     SIX
        RTS
SIX.TABLE6A:
        DC.W    $0000,$000F,$03F0,$03FF         ; dots abc: a 6 times, b 6 times, c 4 times. Here a = 0
        DC.W    $FC00,$FC0F,$FFF0,$FFFF         ; a = 1
SIX.TABLE6B:
        DC.W    $0000,$0003,$00FC,$00FF         ; dots cdef: c 2 times, d 6 times, e 6 times, f 2 times. Here cd = 00
        DC.W    $3F00,$3F03,$3FFC,$3FFF         ; cd = 01
        DC.W    $C000,$C003,$C0FC,$C0FF         ; cd = 10
        DC.W    $FF00,$FF03,$FFFC,$FFFF         ; cd = 11
SIX.TABLE6C:
        DC.W    $0000,$003F,$0FC0,$0FFF         ; dots fgh: f 4 times, g 6 times, h 6 times. Here f = 0
        DC.W    $F000,$F03F,$FFC0,$FFFF         ; f = 1

;---------------------------------------------------------------------------------------------------
; Eight
;
; Makes a row wider, by 8. A table changes 4 dots into a long. Each dot becomes a byte.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw 1984: Stretch.a:1030-1045
;---------------------------------------------------------------------------------------------------
Eight:
        MOVE.B    (A0)+,D0
        MOVE.W    D0,D1
        ANDI.W    #$F0,D1
        LSR.W     #2,D1                         ; the left 4 dots * 4
        MOVE.L    Eight.TABLE8(PC,D1.W),(A1)+
        ANDI.W    #$F,D0
        LSL.W     #2,D0                         ; the right 4 dots * 4
        MOVE.L    Eight.TABLE8(PC,D0.W),(A1)+
        CMPA.L    A2,A1
        BCS.S     Eight
        RTS
Eight.TABLE8:
        DC.L    $00000000,$000000FF,$0000FF00,$0000FFFF ; each dot 8 times: left dots 00
        DC.L    $00FF0000,$00FF00FF,$00FFFF00,$00FFFFFF ; 01
        DC.L    $FF000000,$FF0000FF,$FF00FF00,$FF00FFFF ; 10
        DC.L    $FFFF0000,$FFFF00FF,$FFFFFF00,$FFFFFFFF ; 11

;---------------------------------------------------------------------------------------------------
; SIXTEEN
;
; Makes a row wider, by 16. Each dot becomes a word.
;
; D0 has the source dots, and after them a 1 as an end mark. If a shift gives a carry and D0 becomes
; 0, the bit was the mark, and D0 is empty. The loops EIGHTS, SHRINK and STRCH use the same
; method. With it, a bit counter is not necessary.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw 1984: Stretch.a:1052-1067
;---------------------------------------------------------------------------------------------------
SIXTEEN:
        MOVEQ     #-1,D1                        ; black
        MOVE.W    #$8000,D0                     ; only the mark: D0 is empty
SIXTEEN.SIXTENA:
        ADD.W     D0,D0                         ; the next dot
        BCC.S     SIXTEEN.WHITE16               ; a white dot
        BNE.S     SIXTEEN.BLACK16               ; a black dot
        ; D0 is empty. The MOVE does not change the X flag, which has the mark. ADDX puts the mark
        ; in at the right, and the first new dot goes out at the left.
        MOVE.W    (A0)+,D0
        ADDX.W    D0,D0
        BCS.S     SIXTEEN.BLACK16
SIXTEEN.WHITE16:
        CLR.W     (A1)+
        CMPA.L    A2,A1
        BCS.S     SIXTEEN.SIXTENA
        RTS
SIXTEEN.BLACK16:
        MOVE.W    D1,(A1)+
        CMPA.L    A2,A1
        BCS.S     SIXTEEN.SIXTENA
        RTS

;---------------------------------------------------------------------------------------------------
; EIGHTS
;
; Makes a row wider by a multiple of 8, for example 24 or 32. Each dot becomes some bytes of $00 or
; $FF.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
;        D4.W  the factor
; Out:   none
; Uses:  D0-D2, D4, A0, A1
; Apple: QuickDraw 1984: Stretch.a:1074-1087
;---------------------------------------------------------------------------------------------------
EIGHTS:
        LSR.W     #3,D4
        SUBQ.W    #1,D4                         ; bytes for a dot, minus 1
        MOVE.W    #$8000,D0                     ; only the mark: D0 is empty, see SIXTEEN
EIGHTS.EIGHTS1:
        ADD.W     D0,D0                         ; the next dot
        BNE.S     EIGHTS.EIGHTS2                ; the carry is a dot
        MOVE.W    (A0)+,D0
        ADDX.W    D0,D0                         ; the carry is the first dot of the new word
EIGHTS.EIGHTS2:
        SCS       D1                            ; $FF for a black dot
        MOVE.W    D4,D2
EIGHTS.EIGHTS3:
        MOVE.B    D1,(A1)+                      ; the next byte
        CMPA.L    A2,A1
        ; This loop stops only after the end, not at the end as the other loops. It writes 1 byte
        ; too many, into the longs that StretchBits adds to the buffer.
        DBHI      D2,EIGHTS.EIGHTS3             ; until the dot or the row is complete
        BLS.S     EIGHTS.EIGHTS1                ; DBHI does not change the condition codes: the row is not complete
        BRA.S     DONE_SetupStretch

;---------------------------------------------------------------------------------------------------
; SHRINK
;
; Makes a row less wide, for all ratios that have no special loop. The loop reads one source dot at
; a time and adds the ratio to D3. When this gives a carry, the destination dot is complete. It is
; black if one of its source dots is black.
;
; There is a fault. FixRatio removes the last part of the fraction, thus the ratio can be too small.
; The last destination dot then also gets source dots to the right of the source rectangle. An
; example is a row of 190 dots that becomes 1 dot: a black dot at position 190 makes it black. For a
; source of 512 dots or less, this occurs only if the row becomes 69 times smaller or more. At most
; 3 dots come in.
;
; The loop always calculates all dots of the last long. Thus it can read many bytes after the end of
; the source row. For a row of 3935 dots that becomes 1 dot, it reads 15892 bytes too many.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
;        D4.W  destination width / source width, * 65536
; Out:   none
; Uses:  D0-D3, A0, A1
; Apple: QuickDraw 1984: Stretch.a:1095-1117
;---------------------------------------------------------------------------------------------------
SHRINK:
        CLR.W     D1                            ; D1 = the destination word
        MOVE.W    #$8000,D0                     ; only the mark: D0 is empty, see SIXTEEN
        MOVE.W    D0,D2                         ; D2 = the current destination dot, from the left
        MOVE.W    D4,D3
        LSR.W     #1,D3                         ; start at half a dot
SHRINK.NXTSRC1:
        ADD.W     D0,D0                         ; the next dot of the source
        BCC.S     SHRINK.WHITE1                 ; white
        BNE.S     SHRINK.BLACK1                 ; black
        MOVE.W    (A0)+,D0
        ADDX.W    D0,D0                         ; the first dot of the new word
        BCC.S     SHRINK.WHITE1
SHRINK.BLACK1:
        OR.W      D2,D1
SHRINK.WHITE1:
        ADD.W     D4,D3
        BCC.S     SHRINK.NXTSRC1                ; the same destination dot
        ROR.W     #1,D2                         ; the next one
        BCC.S     SHRINK.NXTSRC1                ; the word is not full
        MOVE.W    D1,(A1)+
        CLR.W     D1
        CMPA.L    A2,A1
        BCS.S     SHRINK.NXTSRC1
        RTS

;---------------------------------------------------------------------------------------------------
; STRCH
;
; Makes a row wider, for all ratios that have no special loop. The loop writes one destination dot
; at a time and adds the ratio to D3. A carry tells it to read the next source dot. There is one
; loop for black dots and one for white dots, thus it does not test the color again for each dot.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
;        D4.W  source width / destination width, * 65536
; Out:   none
; Uses:  D0-D3, A0, A1
; Name:  Apple, QuickDraw/Stretch.a:7481. QuickDraw 1984 has STRETCH (Stretch.a:1125)
; Apple: QuickDraw 1984: Stretch.a:1125-1159 (there the local label STRETCH)
;---------------------------------------------------------------------------------------------------
STRCH:
        CLR.W     D1                            ; D1 = the destination word
        MOVE.W    #$8000,D0                     ; only the mark: D0 is empty, see SIXTEEN
        MOVE.W    D0,D2                         ; D2 = the current destination dot, from the left
        MOVE.W    D4,D3
        LSR.W     #1,D3                         ; start at half a dot
STRCH.NXTSRC2:
        ADD.W     D0,D0                         ; the next dot of the source
        BCC.S     STRCH.WHITE2                  ; white
        BNE.S     STRCH.BLACK2                  ; black
        MOVE.W    (A0)+,D0
        ADDX.W    D0,D0                         ; the first dot of the new word
        BCC.S     STRCH.WHITE2
        BRA.S     STRCH.BLACK2
STRCH.BLACKOK:
        ADD.W     D4,D3                         ; one more destination dot for this source dot?
        BCS.S     STRCH.NXTSRC2                 ; this source dot is complete
STRCH.BLACK2:
        OR.W      D2,D1                         ; a black pixel
        ROR.W     #1,D2
        BCC.S     STRCH.BLACKOK                 ; the word is not full
        MOVE.W    D1,(A1)+
        CLR.W     D1
        CMPA.L    A2,A1
        BCS.S     STRCH.BLACKOK
        RTS
STRCH.WHITEOK:
        ADD.W     D4,D3                         ; one more destination dot for this source dot?
        BCS.S     STRCH.NXTSRC2                 ; this source dot is complete
STRCH.WHITE2:
        ROR.W     #1,D2
        BCC.S     STRCH.WHITEOK                 ; the word is not full
        MOVE.W    D1,(A1)+
        CLR.W     D1
        CMPA.L    A2,A1
        BCS.S     STRCH.WHITEOK                 ; if not, continue into the RTS of DONE_SetupStretch

;---------------------------------------------------------------------------------------------------
; DONE_SetupStretch
;
; An RTS. SetupStretch gives this address as the loop if a width is 0 or negative. The stretched row
; then stays white. It is also the exit of EIGHTS and STRCH.
;
; In:    none
; Out:   none
; Uses:  none
; Name:  Apple, Stretch.a:1159 of 1984 (DONE)
; Apple: QuickDraw 1984: Stretch.a:1159 (there the local label DONE)
;
;---------------------------------------------------------------------------------------------------
DONE_SetupStretch:
        RTS
