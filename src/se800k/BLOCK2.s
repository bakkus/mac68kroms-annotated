; BLOCK2.s
; The trap _BlockMove: copies a block of memory
; $00B28C-$00B4FC
;
; The start of HEAP.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; BlockMove                                                                                 $00B28C
;
; The trap _BlockMove: copies a block of memory. The source and the destination can overlap. The
; Memory Manager also moves its blocks with this routine. The code is long because it is made for
; speed. It has a different loop for each alignment and each direction, and it jumps into rows of
; MOVE instructions.
;
;  1. Direction. If the destination is below the source, the copy starts at the first byte. If not,
;  it starts at the end. This is always correct for blocks that overlap. The code does not examine
;  if they overlap.
;  2. Alignment. If one address is odd and the other is even, the 68000 can copy only bytes. If the
;  two are odd, the routine copies one byte first, and then the two are even.
;  3. Size. Groups of 48 bytes go through 12 registers with MOVEM. Smaller groups of 32 bytes go
;  through 8 MOVE.L instructions. The last 0 to 31 bytes have a table of branches with one entry for
;  each number of bytes.
;
; In:    A0.L  the source
;        A1.L  the destination
;        D0.L  the number of bytes. If it is 0 or negative, the routine does not copy.
; Out:   D0.L  0
; Uses:  D0-D2, A0, A1
; Map:   BLOCKMOVE and BLOCK2, and MEMMGREND, the end label of the module before
;---------------------------------------------------------------------------------------------------
BlockMove:
BLOCK2:
        TST.L     D0
        BLE.S     BMDone                        ; no bytes to copy
        ; The high byte of an address can hold flags, for example from a master pointer. The compare
        ; uses 24 bits only.
        MOVE.L    A0,D2
        AND.L     Lo3Bytes,D2
        MOVE.L    A1,D1
        AND.L     Lo3Bytes,D1
        SUB.L     D2,D1                         ; D1 = destination - source
        BLT.S     BlockMove.parity              ; the destination is below: copy up
        ADDA.L    D0,A0                         ; copy down: start after the last byte
        ADDA.L    D0,A1
BlockMove.parity:
        LSR.W     #1,D1                         ; bit 0: is only one address odd? The sign in bit 31 stays
        BCC.S     BlockMove.words               ; no: copy words and longwords
        TST.L     D1
        BPL.S     BlockMove.downBytes           ; plus: copy down
        ; Copy up in bytes, 8 in each loop.
BlockMove.upBytes:
        SUBQ.L    #8,D0
        BLE.S     BlockMove.upLastBytes         ; the last 1 to 8 bytes
        MOVE.B    (A0)+,(A1)+
        MOVE.B    (A0)+,(A1)+
        MOVE.B    (A0)+,(A1)+
        MOVE.B    (A0)+,(A1)+
        MOVE.B    (A0)+,(A1)+
        MOVE.B    (A0)+,(A1)+
        MOVE.B    (A0)+,(A1)+
        MOVE.B    (A0)+,(A1)+
        BRA.S     BlockMove.upBytes
BlockMove.upLastBytes:
        NEG.W     D0                            ; D0 = the number of instructions to skip, 0 to 7
        ADD.W     D0,D0                         ; 2 bytes of code for each
BMUpByteJump:
        JMP       BMUpByte8(PC,D0.W)
BMUpByte8:
        MOVE.B    (A0)+,(A1)+
BMUpByte7:
        MOVE.B    (A0)+,(A1)+
BMUpByte6:
        MOVE.B    (A0)+,(A1)+
BMUpByte5:
        MOVE.B    (A0)+,(A1)+
BMUpByte4:
        MOVE.B    (A0)+,(A1)+
BMUpByte3:
        MOVE.B    (A0)+,(A1)+
BMUpByte2:
        MOVE.B    (A0)+,(A1)+
BMUpByte1:
        MOVE.B    (A0)+,(A1)+
BMDone:
        MOVEQ     #0,D0                         ; noErr
        RTS
        ; Copy down in bytes, 8 in each loop.
BlockMove.downBytes:
        SUBQ.L    #8,D0
        BLE.S     BlockMove.downLastBytes       ; the last 1 to 8 bytes
        MOVE.B    -(A0),-(A1)
        MOVE.B    -(A0),-(A1)
        MOVE.B    -(A0),-(A1)
        MOVE.B    -(A0),-(A1)
        MOVE.B    -(A0),-(A1)
        MOVE.B    -(A0),-(A1)
        MOVE.B    -(A0),-(A1)
        MOVE.B    -(A0),-(A1)
        BRA.S     BlockMove.downBytes
BlockMove.downLastBytes:
        NEG.W     D0
        ADD.W     D0,D0
BMDownByteJump:
        JMP       BMDownByte8(PC,D0.W)
BMDownByte8:
        MOVE.B    -(A0),-(A1)
BMDownByte7:
        MOVE.B    -(A0),-(A1)
BMDownByte6:
        MOVE.B    -(A0),-(A1)
BMDownByte5:
        MOVE.B    -(A0),-(A1)
BMDownByte4:
        MOVE.B    -(A0),-(A1)
BMDownByte3:
        MOVE.B    -(A0),-(A1)
BMDownByte2:
        MOVE.B    -(A0),-(A1)
BMDownByte1:
        MOVE.B    -(A0),-(A1)
BMDownDone:
        MOVEQ     #0,D0                         ; noErr
        RTS
        ; The two addresses are both even or both odd.
BlockMove.words:
        MOVE.W    A0,D2                         ; bit 0 = the two are odd
        TST.L     D1
        BPL.W     BlockMove.down                ; plus: copy down
        ; Copy up in longwords.
        LSR.W     #1,D2
        BCC.S     BlockMove.upEven              ; even
        MOVE.B    (A0)+,(A1)+                   ; odd: after one byte, the two are even
        SUBQ.L    #1,D0
BlockMove.upEven:
        SUBI.L    #$20,D0                       ; from here D0 = the bytes left - 32
        BMI.S     BlockMove.upTail              ; less than 32 bytes
        CMPI.L    #$A0,D0                       ; is a MOVEM loop faster?
        BLT.S     BlockMove.up32                ; less than 192 bytes: no
        ; Copy up with MOVEM, 48 bytes in each loop. MOVEM to memory has no (A1)+ mode. Thus the
        ; loop writes down from the end of each group with -(A1). Then it adds 96 to go to the end
        ; of the next group.
        MOVEM.L   D3-D7/A2-A6,-(SP)
        SUBI.L    #$30,D0
        ADDA.W    #$30,A1                       ; the end of the first group
BlockMove.upGroup:
        MOVEM.L   (A0)+,D1-D7/A2-A6             ; 12 registers
        MOVEM.L   D1-D7/A2-A6,-(A1)
        ADDA.W    #$60,A1                       ; to the end of the next group
        SUBI.L    #$30,D0
        BGT.S     BlockMove.upGroup
        SUBA.W    #$30,A1                       ; back to the first byte that is not copied
        ADDI.W    #$30,D0                       ; 1 to 48, for a minimum of 33 bytes left
        MOVEM.L   (SP)+,D3-D7/A2-A6
BlockMove.up32:
        MOVE.L    (A0)+,(A1)+                   ; 8 longwords
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        SUBI.W    #$20,D0
        BGE.S     BlockMove.up32                ; there are 32 bytes or more
        ; D0 = the bytes left - 32, from -32 to -1. The table has 32 branches of 2 bytes and ends at
        ; .TailInc30. Thus the jump goes back from the end of the table. Entry n copies n bytes.
BlockMove.upTail:
        ADD.W     D0,D0
BMUpJump:
        JMP       BlockMove.TailInc30(PC,D0.W)
BlockMove.TailInc28:
        MOVE.L    (A0)+,(A1)+                   ; 28 bytes left
BlockMove.TailInc24:
        MOVE.L    (A0)+,(A1)+                   ; 24 bytes left
BlockMove.TailInc20:
        MOVE.L    (A0)+,(A1)+                   ; 20 bytes left
BlockMove.TailInc16:
        MOVE.L    (A0)+,(A1)+                   ; 16 bytes left
BlockMove.TailInc12:
        MOVE.L    (A0)+,(A1)+                   ; 12 bytes left
BlockMove.TailInc08:
        MOVE.L    (A0)+,(A1)+                   ; 8 bytes left
BlockMove.TailInc04:
        MOVE.L    (A0)+,(A1)+                   ; 4 bytes left
BlockMove.TailInc00:
        MOVEQ     #0,D0                         ; no bytes left
        RTS
BMUpLeft0:
        BRA.S     BlockMove.TailInc00
BMUpLeft1:
        BRA.S     BlockMove.TailInc01
BMUpLeft2:
        BRA.S     BlockMove.TailInc02
BMUpLeft3:
        BRA.S     BlockMove.TailInc03
BMUpLeft4:
        BRA.S     BlockMove.TailInc04
BMUpLeft5:
        BRA.S     BlockMove.TailInc05
BMUpLeft6:
        BRA.S     BlockMove.TailInc06
BMUpLeft7:
        BRA.S     BlockMove.TailInc07
BMUpLeft8:
        BRA.S     BlockMove.TailInc08
BMUpLeft9:
        BRA.S     BlockMove.TailInc09
BMUpLeft10:
        BRA.S     BlockMove.TailInc10
BMUpLeft11:
        BRA.S     BlockMove.TailInc11
BMUpLeft12:
        BRA.S     BlockMove.TailInc12
BMUpLeft13:
        BRA.S     BlockMove.TailInc13
BMUpLeft14:
        BRA.S     BlockMove.TailInc14
BMUpLeft15:
        BRA.S     BlockMove.TailInc15
BMUpLeft16:
        BRA.S     BlockMove.TailInc16
BMUpLeft17:
        BRA.S     BlockMove.TailInc17
BMUpLeft18:
        BRA.S     BlockMove.TailInc18
BMUpLeft19:
        BRA.S     BlockMove.TailInc19
BMUpLeft20:
        BRA.S     BlockMove.TailInc20
BMUpLeft21:
        BRA.S     BlockMove.TailInc21
BMUpLeft22:
        BRA.S     BlockMove.TailInc22
BMUpLeft23:
        BRA.S     BlockMove.TailInc23
BMUpLeft24:
        BRA.S     BlockMove.TailInc24
BMUpLeft25:
        BRA.S     BlockMove.TailInc25
BMUpLeft26:
        BRA.S     BlockMove.TailInc26
BMUpLeft27:
        BRA.S     BlockMove.TailInc27
BMUpLeft28:
        BRA.S     BlockMove.TailInc28
BMUpLeft29:
        BRA.S     BlockMove.TailInc29
BMUpLeft30:
        BRA.S     BlockMove.TailInc30
BMUpLeft31:
        BRA.S     BlockMove.TailInc31
BlockMove.TailInc30:
        MOVE.L    (A0)+,(A1)+
BlockMove.TailInc26:
        MOVE.L    (A0)+,(A1)+
BlockMove.TailInc22:
        MOVE.L    (A0)+,(A1)+
BlockMove.TailInc18:
        MOVE.L    (A0)+,(A1)+
BlockMove.TailInc14:
        MOVE.L    (A0)+,(A1)+
BlockMove.TailInc10:
        MOVE.L    (A0)+,(A1)+
BlockMove.TailInc06:
        MOVE.L    (A0)+,(A1)+
BlockMove.TailInc02:
        MOVE.W    (A0)+,(A1)+
        MOVEQ     #0,D0
        RTS
BlockMove.TailInc31:
        MOVE.L    (A0)+,(A1)+
BlockMove.TailInc27:
        MOVE.L    (A0)+,(A1)+
BlockMove.TailInc23:
        MOVE.L    (A0)+,(A1)+
BlockMove.TailInc19:
        MOVE.L    (A0)+,(A1)+
BlockMove.TailInc15:
        MOVE.L    (A0)+,(A1)+
BlockMove.TailInc11:
        MOVE.L    (A0)+,(A1)+
BlockMove.TailInc07:
        MOVE.L    (A0)+,(A1)+
BlockMove.TailInc03:
        MOVE.W    (A0)+,(A1)+
BlockMove.TailInc01:
        MOVE.B    (A0)+,(A1)+
        MOVEQ     #0,D0
        RTS
BlockMove.TailInc29:
        MOVE.L    (A0)+,(A1)+
BlockMove.TailInc25:
        MOVE.L    (A0)+,(A1)+
BlockMove.TailInc21:
        MOVE.L    (A0)+,(A1)+
BlockMove.TailInc17:
        MOVE.L    (A0)+,(A1)+
BlockMove.TailInc13:
        MOVE.L    (A0)+,(A1)+
BlockMove.TailInc09:
        MOVE.L    (A0)+,(A1)+
BlockMove.TailInc05:
        MOVE.L    (A0)+,(A1)+
        MOVE.B    (A0)+,(A1)+
        MOVEQ     #0,D0
        RTS
        ; Copy down in longwords. The code is the mirror of the code above.
BlockMove.down:
        LSR.W     #1,D2                         ; bit 0 = the two are odd
        BCC.S     BlockMove.downEven            ; even
        MOVE.B    -(A0),-(A1)                   ; odd: after one byte, the two are even
        SUBQ.L    #1,D0
BlockMove.downEven:
        SUBI.L    #$20,D0                       ; from here D0 = the bytes left - 32
        BMI.S     BlockMove.downTail            ; less than 32 bytes
        CMPI.L    #$A0,D0
        BLT.S     BlockMove.down32              ; less than 192 bytes: no MOVEM
        ; Copy down with MOVEM, 48 bytes in each loop. Here the read has the problem: there is no
        ; MOVEM from -(A0).
        MOVEM.L   D3-D7/A2-A6,-(SP)
        SUBI.L    #$30,D0
        SUBA.W    #$30,A0                       ; the start of the last group
BlockMove.downGroup:
        MOVEM.L   (A0)+,D1-D7/A2-A6             ; 12 registers
        MOVEM.L   D1-D7/A2-A6,-(A1)
        SUBA.W    #$60,A0                       ; back to the start of the group below
        SUBI.L    #$30,D0
        BGT.S     BlockMove.downGroup
        ADDA.W    #$30,A0                       ; after the last byte that is not copied
        ADDI.W    #$30,D0                       ; 1 to 48, for a minimum of 33 bytes left
        MOVEM.L   (SP)+,D3-D7/A2-A6
BlockMove.down32:
        MOVE.L    -(A0),-(A1)                   ; 8 longwords
        MOVE.L    -(A0),-(A1)
        MOVE.L    -(A0),-(A1)
        MOVE.L    -(A0),-(A1)
        MOVE.L    -(A0),-(A1)
        MOVE.L    -(A0),-(A1)
        MOVE.L    -(A0),-(A1)
        MOVE.L    -(A0),-(A1)
        SUBI.W    #$20,D0
        BGE.S     BlockMove.down32              ; there are 32 bytes or more
        ; The same jump back from the end of the table.
BlockMove.downTail:
        ADD.W     D0,D0
BMDownJump:
        JMP       BlockMove.TailDec30(PC,D0.W)
BlockMove.TailDec28:
        MOVE.L    -(A0),-(A1)                   ; 28 bytes left
BlockMove.TailDec24:
        MOVE.L    -(A0),-(A1)                   ; 24 bytes left
BlockMove.TailDec20:
        MOVE.L    -(A0),-(A1)                   ; 20 bytes left
BlockMove.TailDec16:
        MOVE.L    -(A0),-(A1)                   ; 16 bytes left
BlockMove.TailDec12:
        MOVE.L    -(A0),-(A1)                   ; 12 bytes left
BlockMove.TailDec08:
        MOVE.L    -(A0),-(A1)                   ; 8 bytes left
BlockMove.TailDec04:
        MOVE.L    -(A0),-(A1)                   ; 4 bytes left
BlockMove.TailDec00:
        MOVEQ     #0,D0                         ; no bytes left
        RTS
BMDownLeft0:
        BRA.S     BlockMove.TailDec00
BMDownLeft1:
        BRA.S     BlockMove.TailDec01
BMDownLeft2:
        BRA.S     BlockMove.TailDec02
BMDownLeft3:
        BRA.S     BlockMove.TailDec03
BMDownLeft4:
        BRA.S     BlockMove.TailDec04
BMDownLeft5:
        BRA.S     BlockMove.TailDec05
BMDownLeft6:
        BRA.S     BlockMove.TailDec06
BMDownLeft7:
        BRA.S     BlockMove.TailDec07
BMDownLeft8:
        BRA.S     BlockMove.TailDec08
BMDownLeft9:
        BRA.S     BlockMove.TailDec09
BMDownLeft10:
        BRA.S     BlockMove.TailDec10
BMDownLeft11:
        BRA.S     BlockMove.TailDec11
BMDownLeft12:
        BRA.S     BlockMove.TailDec12
BMDownLeft13:
        BRA.S     BlockMove.TailDec13
BMDownLeft14:
        BRA.S     BlockMove.TailDec14
BMDownLeft15:
        BRA.S     BlockMove.TailDec15
BMDownLeft16:
        BRA.S     BlockMove.TailDec16
BMDownLeft17:
        BRA.S     BlockMove.TailDec17
BMDownLeft18:
        BRA.S     BlockMove.TailDec18
BMDownLeft19:
        BRA.S     BlockMove.TailDec19
BMDownLeft20:
        BRA.S     BlockMove.TailDec20
BMDownLeft21:
        BRA.S     BlockMove.TailDec21
BMDownLeft22:
        BRA.S     BlockMove.TailDec22
BMDownLeft23:
        BRA.S     BlockMove.TailDec23
BMDownLeft24:
        BRA.S     BlockMove.TailDec24
BMDownLeft25:
        BRA.S     BlockMove.TailDec25
BMDownLeft26:
        BRA.S     BlockMove.TailDec26
BMDownLeft27:
        BRA.S     BlockMove.TailDec27
BMDownLeft28:
        BRA.S     BlockMove.TailDec28
BMDownLeft29:
        BRA.S     BlockMove.TailDec29
BMDownLeft30:
        BRA.S     BlockMove.TailDec30
BMDownLeft31:
        BRA.S     BlockMove.TailDec31
BlockMove.TailDec30:
        MOVE.L    -(A0),-(A1)
BlockMove.TailDec26:
        MOVE.L    -(A0),-(A1)
BlockMove.TailDec22:
        MOVE.L    -(A0),-(A1)
BlockMove.TailDec18:
        MOVE.L    -(A0),-(A1)
BlockMove.TailDec14:
        MOVE.L    -(A0),-(A1)
BlockMove.TailDec10:
        MOVE.L    -(A0),-(A1)
BlockMove.TailDec06:
        MOVE.L    -(A0),-(A1)
BlockMove.TailDec02:
        MOVE.W    -(A0),-(A1)
        MOVEQ     #0,D0
        RTS
BlockMove.TailDec31:
        MOVE.L    -(A0),-(A1)
BlockMove.TailDec27:
        MOVE.L    -(A0),-(A1)
BlockMove.TailDec23:
        MOVE.L    -(A0),-(A1)
BlockMove.TailDec19:
        MOVE.L    -(A0),-(A1)
BlockMove.TailDec15:
        MOVE.L    -(A0),-(A1)
BlockMove.TailDec11:
        MOVE.L    -(A0),-(A1)
BlockMove.TailDec07:
        MOVE.L    -(A0),-(A1)
BlockMove.TailDec03:
        MOVE.W    -(A0),-(A1)
BlockMove.TailDec01:
        MOVE.B    -(A0),-(A1)
        MOVEQ     #0,D0
        RTS
BlockMove.TailDec29:
        MOVE.L    -(A0),-(A1)
BlockMove.TailDec25:
        MOVE.L    -(A0),-(A1)
BlockMove.TailDec21:
        MOVE.L    -(A0),-(A1)
BlockMove.TailDec17:
        MOVE.L    -(A0),-(A1)
BlockMove.TailDec13:
        MOVE.L    -(A0),-(A1)
BlockMove.TailDec09:
        MOVE.L    -(A0),-(A1)
BlockMove.TailDec05:
        MOVE.L    -(A0),-(A1)
        MOVE.B    -(A0),-(A1)
        MOVEQ     #0,D0
        RTS
