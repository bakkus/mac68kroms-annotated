; BLOCK2.s
; The trap _BlockMove: copies a block of memory
; $00EEA2-$00F0BE
;
; The start of HEAP.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; BlockMove                                                                                 $00EEA2
;
; The trap _BlockMove: copies a block of memory. The source and the destination can overlap. The
; Memory Manager also moves its blocks with this routine. The code is long because it is made for
; speed. It has a different loop for each alignment and each direction, and it jumps into rows of
; MOVE instructions.
;
; A call that copies first clears the instruction cache of the 68020, because the block can be code.
;
;  1. Direction. If the destination is below the source, the copy starts at the first byte. If not,
;  it starts at the end. This is always correct for blocks that overlap. The code does not examine
;  if they overlap.
;  2. Alignment. If one address is odd and the other is even, the routine copies bytes. If the two
;  are odd, it copies one byte first, and then the two are even. This is the rule of the 68000. The
;  68020 also permits longwords at odd addresses. A copy from the end can use them: see .downWords.
;  3. Size. Groups of 32 bytes go through 8 MOVE.L instructions. The last 0 to 31 bytes have a table
;  of branches with one entry for each number of bytes. The SE also has a loop with MOVEM for large
;  blocks, and this ROM does not.
;
; In:    A0.L  the source
;        A1.L  the destination
;        D0.L  the number of bytes. If it is 0 or negative, the routine does not copy.
; Out:   D0.L  0
; Uses:  D0-D2, A0, A1
; Name:  Apple, map: BLOCKMOVE and BLOCK2, and MEMMGREND, the end label of the module before
; Map:   BLOCKMOVE and BLOCK2, and MEMMGREND, the end label of the module before
;---------------------------------------------------------------------------------------------------
BlockMove:
BLOCK2:
        TST.L     D0
        BLE.S     BMDone                        ; no bytes to copy
        JSR       ([JCacheFlush.W,ZA0,ZA0.W])   ; VCACHEFLUSH. It changes D1
        ; The high byte of an address can hold flags, for example from a master pointer. The compare
        ; uses 24 bits only.
        MOVE.L    A0,D2
        AND.L     Lo3Bytes,D2
        MOVE.L    A1,D1
        AND.L     Lo3Bytes,D1
        SUB.L     D2,D1                         ; D1 = destination - source
        BGE.W     BlockMove.copyDown            ; the destination is above, or the same: copy down
        LSR.W     #1,D1                         ; bit 0: is only one address odd? The sign in bit 31 stays
        BCC.S     BlockMove.upWords             ; no: copy words and longwords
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
        ; Copy up in longwords.
BlockMove.upWords:
        LSR.W     #1,D2                         ; bit 0 = the two are odd
        BCC.S     BlockMove.upEven              ; even
        MOVE.B    (A0)+,(A1)+                   ; odd: after one byte, the two are even
        SUBQ.L    #1,D0
BlockMove.upEven:
        MOVE.L    D0,D1
        LSR.L     #5,D1                         ; D1 = the number of groups of 32 bytes
        BRA.S     BlockMove.upCount             ; DBF counts one more
BlockMove.upHigh:
        SWAP      D1                            ; the high word again. The low word is $FFFF from the DBF
BlockMove.up32:
        MOVE.L    (A0)+,(A1)+                   ; 8 longwords
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
BlockMove.upCount:
        DBF       D1,BlockMove.up32             ; count the low word
        SWAP      D1                            ; 32 bits: also count the high word
        DBF       D1,BlockMove.upHigh
        ANDI.W    #$1F,D0                       ; the last 0 to 31 bytes
        SUBI.W    #$20,D0
        ; D0 = the bytes left - 32, from -32 to -1. The table has 32 branches of 2 bytes and ends at
        ; .TailInc30. Thus the jump goes back from the end of the table. Entry n copies n bytes.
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
        ; Copy down: start after the last byte of each block.
BlockMove.copyDown:
        ADDA.L    D0,A0
        ADDA.L    D0,A1
        LSR.W     #1,D1                         ; bit 0: is only one address odd?
        BCC.S     BlockMove.downWords           ; no: copy words and longwords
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
        NEG.W     D0                            ; D0 = the number of instructions to skip, 0 to 7
        ADD.W     D0,D0                         ; 2 bytes of code for each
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
        ; Copy down in longwords. The code is the mirror of the code above.
BlockMove.downWords:
        LSR.W     #1,D2                         ; bit 0 = the first bytes are at odd addresses. The copy starts at the ends
        BCC.S     BlockMove.downEven            ; even start. If the size is odd, the longwords go to odd addresses
        MOVE.B    -(A0),-(A1)                   ; odd start: after one byte, the ends are even only if the size is even
        SUBQ.L    #1,D0
BlockMove.downEven:
        MOVE.L    D0,D1
        LSR.L     #5,D1                         ; D1 = the number of groups of 32 bytes
        BRA.S     BlockMove.downCount
BlockMove.downHigh:
        SWAP      D1                            ; the high word again
BlockMove.down32:
        MOVE.L    -(A0),-(A1)                   ; 8 longwords
        MOVE.L    -(A0),-(A1)
        MOVE.L    -(A0),-(A1)
        MOVE.L    -(A0),-(A1)
        MOVE.L    -(A0),-(A1)
        MOVE.L    -(A0),-(A1)
        MOVE.L    -(A0),-(A1)
        MOVE.L    -(A0),-(A1)
BlockMove.downCount:
        DBF       D1,BlockMove.down32           ; count the low word
        SWAP      D1                            ; also count the high word
        DBF       D1,BlockMove.downHigh
        ANDI.W    #$1F,D0                       ; the last 0 to 31 bytes
        SUBI.W    #$20,D0
        ; The same jump back from the end of the table.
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
