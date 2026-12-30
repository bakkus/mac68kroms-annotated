; BLOCKMOVES.s
; _BlockMove (OS/MemoryMgr/BlockMove.a)
; $0080C2-$0083C8
;
; _BlockMove copies a block of memory. The Memory Manager and the file system call it through the
; vector JBlockMove, which is the entry of the trap in the trap table. The other code uses the trap.
;
; The module has 2 versions, and InitDispatcher selects one at the start. BLOCKMOVE is for the 68000
; of this machine. BLOCKMOVE68020 is for a 68020 or later on an accelerator board. Their code is not
; separate: the 68020 version uses the tables of the 68000 version.
;
;     copy                          68000 version    68020 version
;     entry                         BLOCKMOVE        BLOCKMOVE68020, which copies 1 to 12 bytes
;     from the first byte (up)      BLOCKMOVE        CopyInc68020
;     from the last byte (down)     CopyDec68000     CopyDec68020
;
; A copy goes down only if the destination starts in the source block. The high byte of an address
; can have flags, thus the compare uses 24 bits. For a block of 16 MB or more, the 68020 version
; compares the full addresses, and copies down if the destination is above. The 68000 cannot read a
; word at an odd address. If only one of the 2 addresses is odd, its version copies single bytes.
;
; In the other copies, the last 0 to 31 bytes go through a table of branches with one entry for each
; number. The jump into the table has a negative index from the label at its end, .TailInc27 or
; .TailDec27. Only the 68020 version does not use a table for a copy of 1 to 12 bytes.

;---------------------------------------------------------------------------------------------------
; BLOCKMOVES                                                                                $0080C2
;
; Copies a block that overlaps its destination, for BLOCKMOVE. The copy must start at the last byte,
; because the destination starts in the block. The code goes to the end of the two and continues at
; CopyDec68000. If the two addresses are equal, there is nothing to copy.
;
; In:    A0.L  the source
;        A1.L  the destination
;        D0.L  the number of bytes, more than 0
;        D1.L  the destination - the source, 24 bits, less than D0
; Out:   D0.L  0
; Uses:  D0-D2, A0, A1
;---------------------------------------------------------------------------------------------------
BLOCKMOVES:
        ADDA.L    D0,A0
        ADDA.L    D0,A1
        TST.L     D1
        BNE.W     CopyDec68000                  ; copy from the end
BMDone:
        MOVEQ     #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; BLOCKMOVE                                                                                 $0080D0
;
; The trap _BlockMove: copies a block of memory. The source and the destination can overlap. The
; Memory Manager also moves its blocks with this routine. The code is long because it is made for
; speed. It has a different loop for each alignment and each direction, and it jumps into rows of
; MOVE instructions.
;
;  1. Direction. If the destination starts in the block, the copy starts at the last byte
;  (BLOCKMOVES). If not, it starts at the first byte.
;  2. Alignment. If one address is odd and the other is even, the 68000 can copy only bytes. It
;  copies 8 in each loop. If the
;  two are odd, the routine copies one byte first, and then the two are even.
;  3. Size. Groups of 48 bytes go through 12 registers with MOVEM: from 526 bytes on, or from 269
;  bytes on if the copy starts at the end. Smaller groups of 32 bytes go
;  through 8 MOVE.L instructions. The last 0 to 31 bytes have a table of branches with one entry for
;  each number of bytes.
;
; The trap goes through JBlockMove. If the processor is a 68020 or later, InitDispatcher puts
; BLOCKMOVE68020 there.
;
; In:    A0.L  the source
;        A1.L  the destination
;        D0.L  the number of bytes. If it is 0 or negative, the routine does not copy.
; Out:   D0.L  0
; Uses:  D0-D2, A0, A1
; Map:   BLOCKMOVE and BLOCK2
;---------------------------------------------------------------------------------------------------
BLOCKMOVE:
        TST.L     D0
        BLE.S     BMDone                        ; no bytes to copy
        ; Is the destination in the block? The high byte of an address can have flags, for example
        ; from a master pointer. The compare uses 24 bits only. A destination below the source gives
        ; a large number, thus the answer is no.
        MOVE.L    A1,D1
        SUB.L     A0,D1                         ; D1 = the distance
        AND.L     Lo3Bytes,D1
        CMP.L     D0,D1
        BCS.S     BLOCKMOVES                    ; yes: copy from the end
        LSR.W     #1,D1                         ; bit 0: is only one address odd?
        BCS.S     BLOCKMOVE.upOdd               ; yes: bytes only
        ; Copy up in longwords.
        MOVE.L    A0,D2
        LSR.W     #1,D2                         ; bit 0 = the two are odd. The X flag keeps it
        BCC.S     BLOCKMOVE.upEven              ; even
        MOVE.B    (A0)+,(A1)+                   ; odd: after one byte, the two are even
BLOCKMOVE.upEven:
        MOVEQ     #$20,D2
        SUBX.L    D2,D0                         ; subtract 32, and 1 more for the odd byte: D0 = the bytes left - 32
        BMI.S     BLOCKMOVE.upTail              ; less than 32 bytes
        CMPI.L    #526-32,D0
        BLT.S     BLOCKMOVE.up32                ; less than 526 bytes: no MOVEM
        ; Copy up with MOVEM, 48 bytes in each loop. MOVEM to memory has no (A1)+ mode. Thus the
        ; code calculates each destination from the source and the distance in D1.
        MOVEM.L   D3-D7/A2-A6,-(SP)
        MOVEQ     #48,D2
        SUB.L     D2,D0
        ADD.W     D1,D1                         ; the LSR above divided the low word by 2: this is the distance again
BLOCKMOVE.upGroup:
        MOVEM.L   (A0)+,D2-D7/A1-A6             ; A1 is free here: 12 registers
        MOVEM.L   D2-D7/A1-A6,-$30(A0,D1.L)     ; to the source + the distance. A0 is 48 bytes further now
        MOVEQ     #$30,D2
        SUB.L     D2,D0
        BGT.S     BLOCKMOVE.upGroup
        ADD.L     D2,D0                         ; D0 = the bytes left - 32 again, 1 to 48
        LEA       0(A0,D1.L),A1                 ; A1 = the destination again
        MOVEM.L   (SP)+,D3-D7/A2-A6
        MOVEQ     #$20,D2
BLOCKMOVE.up32:
        MOVE.L    (A0)+,(A1)+                   ; 8 longwords
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        SUB.W     D2,D0
        BGE.S     BLOCKMOVE.up32                ; there are 32 bytes or more
        ; D0 = the bytes left - 32, from -32 to -1. The table has 32 entries of 2 bytes and ends at
        ; .TailInc27. Thus the jump goes back from the end of the table. Entry n copies n bytes.
BLOCKMOVE.upTail:
        ADD.W     D0,D0
        JMP       BLOCKMOVE.TailInc27(PC,D0.W)
        ; Copy up in bytes, 8 in each loop. The first jump goes into the row, for the count modulo
        ; 8.
BLOCKMOVE.upOdd:
        MOVEQ     #7,D1
        AND.W     D0,D1
        NEG.W     D1                            ; 2 bytes of code for each MOVE.B, back from .upBytes
        ADD.W     D1,D1
        JMP       BLOCKMOVE.upBytes(PC,D1.W)
BLOCKMOVE.up8Bytes:
        MOVE.B    (A0)+,(A1)+
        MOVE.B    (A0)+,(A1)+
        MOVE.B    (A0)+,(A1)+
        MOVE.B    (A0)+,(A1)+
        MOVE.B    (A0)+,(A1)+
        MOVE.B    (A0)+,(A1)+
        MOVE.B    (A0)+,(A1)+
        MOVE.B    (A0)+,(A1)+
BLOCKMOVE.upBytes:
        SUBQ.L    #8,D0
        BGE.S     BLOCKMOVE.up8Bytes            ; 8 bytes or more stay
        MOVEQ     #0,D0
        RTS
BLOCKMOVE.TailInc30:
        MOVE.L    (A0)+,(A1)+
BLOCKMOVE.TailInc26:
        MOVE.L    (A0)+,(A1)+
BLOCKMOVE.TailInc22:
        MOVE.L    (A0)+,(A1)+
BLOCKMOVE.TailInc18:
        MOVE.L    (A0)+,(A1)+
BLOCKMOVE.TailInc14:
        MOVE.L    (A0)+,(A1)+
BLOCKMOVE.TailInc10:
        MOVE.L    (A0)+,(A1)+
BLOCKMOVE.TailInc06:
        MOVE.L    (A0)+,(A1)+
BLOCKMOVE.TailInc02:
        MOVE.W    (A0)+,(A1)+
        MOVEQ     #0,D0                         ; no bytes left
        RTS
        ; The table: the entry for n bytes is at .TailInc27 - 64 + 2 * n. The entry for 31 is not a
        ;            branch.
        BRA.S     BLOCKMOVE.TailInc00           ; 0 bytes
        BRA.S     BLOCKMOVE.TailInc01           ; 1 byte
        BRA.S     BLOCKMOVE.TailInc02           ; 2 bytes
        BRA.S     BLOCKMOVE.TailInc03           ; 3 bytes
        BRA.S     BLOCKMOVE.TailInc04           ; 4 bytes
        BRA.S     BLOCKMOVE.TailInc05           ; 5 bytes
        BRA.S     BLOCKMOVE.TailInc06           ; 6 bytes
        BRA.S     BLOCKMOVE.TailInc07           ; 7 bytes
        BRA.S     BLOCKMOVE.TailInc08           ; 8 bytes
        BRA.S     BLOCKMOVE.TailInc09           ; 9 bytes
        BRA.S     BLOCKMOVE.TailInc10           ; 10 bytes
        BRA.S     BLOCKMOVE.TailInc11           ; 11 bytes
        BRA.S     BLOCKMOVE.TailInc12           ; 12 bytes
        BRA.S     BLOCKMOVE.TailInc13           ; 13 bytes
        BRA.S     BLOCKMOVE.TailInc14           ; 14 bytes
        BRA.S     BLOCKMOVE.TailInc15           ; 15 bytes
        BRA.S     BLOCKMOVE.TailInc16           ; 16 bytes
        BRA.S     BLOCKMOVE.TailInc17           ; 17 bytes
        BRA.S     BLOCKMOVE.TailInc18           ; 18 bytes
        BRA.S     BLOCKMOVE.TailInc19           ; 19 bytes
        BRA.S     BLOCKMOVE.TailInc20           ; 20 bytes
        BRA.S     BLOCKMOVE.TailInc21           ; 21 bytes
        BRA.S     BLOCKMOVE.TailInc22           ; 22 bytes
        BRA.S     BLOCKMOVE.TailInc23           ; 23 bytes
        BRA.S     BLOCKMOVE.TailInc24           ; 24 bytes
        BRA.S     BLOCKMOVE.TailInc25           ; 25 bytes
        BRA.S     BLOCKMOVE.TailInc26           ; 26 bytes
        BRA.S     BLOCKMOVE.TailInc27           ; 27 bytes
        BRA.S     BLOCKMOVE.TailInc28           ; 28 bytes
        BRA.S     BLOCKMOVE.TailInc29           ; 29 bytes
        BRA.S     BLOCKMOVE.TailInc30           ; 30 bytes
        MOVE.L    (A0)+,(A1)+                   ; 31 bytes
BLOCKMOVE.TailInc27:
        MOVE.L    (A0)+,(A1)+
BLOCKMOVE.TailInc23:
        MOVE.L    (A0)+,(A1)+
BLOCKMOVE.TailInc19:
        MOVE.L    (A0)+,(A1)+
BLOCKMOVE.TailInc15:
        MOVE.L    (A0)+,(A1)+
BLOCKMOVE.TailInc11:
        MOVE.L    (A0)+,(A1)+
BLOCKMOVE.TailInc07:
        MOVE.L    (A0)+,(A1)+
BLOCKMOVE.TailInc03:
        MOVE.W    (A0)+,(A1)+
BLOCKMOVE.TailInc01:
        MOVE.B    (A0)+,(A1)+
        MOVEQ     #0,D0
        RTS
BLOCKMOVE.TailInc28:
        MOVE.L    (A0)+,(A1)+
BLOCKMOVE.TailInc24:
        MOVE.L    (A0)+,(A1)+
BLOCKMOVE.TailInc20:
        MOVE.L    (A0)+,(A1)+
BLOCKMOVE.TailInc16:
        MOVE.L    (A0)+,(A1)+
BLOCKMOVE.TailInc12:
        MOVE.L    (A0)+,(A1)+
BLOCKMOVE.TailInc08:
        MOVE.L    (A0)+,(A1)+
BLOCKMOVE.TailInc04:
        MOVE.L    (A0)+,(A1)+
BLOCKMOVE.TailInc00:
        MOVEQ     #0,D0
        RTS
BLOCKMOVE.TailInc29:
        MOVE.L    (A0)+,(A1)+
BLOCKMOVE.TailInc25:
        MOVE.L    (A0)+,(A1)+
BLOCKMOVE.TailInc21:
        MOVE.L    (A0)+,(A1)+
BLOCKMOVE.TailInc17:
        MOVE.L    (A0)+,(A1)+
BLOCKMOVE.TailInc13:
        MOVE.L    (A0)+,(A1)+
BLOCKMOVE.TailInc09:
        MOVE.L    (A0)+,(A1)+
BLOCKMOVE.TailInc05:
        MOVE.L    (A0)+,(A1)+
        MOVE.B    (A0)+,(A1)+
        MOVEQ     #0,D0
        RTS
CopyInc68020:
        ; The 68020 version for more than 12 bytes. The cache of instructions can have old contents
        ; of the destination. Thus the RTS at the end goes to the routine that clears the cache, and
        ; that one returns to the caller.
        MOVE.L    JCacheFlush,-(SP)
        MOVE.L    A1,D1
        ; D2 = -4 to -1, from the last 2 bits of the destination: how many bytes to an address that
        ; is a multiple of 4. The 68020 can write such longwords faster. It can read words and
        ; longwords at odd addresses, thus the source has no test.
        MOVEQ     #-4,D2
        OR.L      D1,D2
        SUB.L     A0,D1
        AND.L     Lo3Bytes,D1
        CMP.L     D0,D1
        BCS.S     BLOCKMOVE.overlap2            ; the destination is in the block
        JMP       BLOCKMOVE.align(PC,D2.W*2)    ; copy 0 to 3 bytes. For D2 = -4, the BRA is the entry
        BRA.S     BLOCKMOVE.aligned             ; no bytes
        MOVE.B    (A0)+,(A1)+
        MOVE.B    (A0)+,(A1)+
        MOVE.B    (A0)+,(A1)+
BLOCKMOVE.align:
        ADD.L     D2,D0                         ; subtract these bytes
BLOCKMOVE.aligned:
        MOVEQ     #$20,D2
        SUB.L     D2,D0
        BGE.S     BLOCKMOVE.longsLoop
        JMP       BLOCKMOVE.TailInc27(PC,D0.W*2) ; the same table as for the 68000
BLOCKMOVE.longsLoop:
        MOVE.L    (A0)+,(A1)+                   ; 8 longwords
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        SUB.L     D2,D0
        BGE.S     BLOCKMOVE.longsLoop           ; there are 32 bytes or more
        JMP       BLOCKMOVE.TailInc27(PC,D0.W*2)
        ; The compare above is good only for blocks of less than 16 MB. For a larger one, compare
        ; the addresses.
BLOCKMOVE.overlap2:
        CMP.L     Lo3Bytes,D0
        BHI.S     BLOCKMOVE.large
        CMPA.L    A0,A1                         ; for the BNE below: ADDA does not change the flags
BLOCKMOVE.fromEnd:
        ADDA.L    D0,A0                         ; go to the end of the two
        ADDA.L    D0,A1
        BNE.W     CopyDec68020                  ; the two addresses are different
        MOVEQ     #0,D0                         ; no bytes left
        RTS
BLOCKMOVE.large:
        CMPA.L    A0,A1
        BCC.S     BLOCKMOVE.fromEnd             ; the destination is above
        JMP       BLOCKMOVE.align(PC,D2.W*2)    ; below: copy up

;---------------------------------------------------------------------------------------------------
; BLOCKMOVE68020                                                                            $00824C
;
; _BlockMove for a 68020 or a later processor. The Portable has a 68000, and does not use this code
; without a change: it is for an accelerator board with a faster processor (BlockMove.a:51-55).
; BLOCKMOVES, for the 68000, uses the part from CopyDec68000 to CopyDec68020. InitDispatcher puts
; its address into JBlockMove if CPUFlag is 2 or more.
;
; A block of 1 to 12 bytes goes through registers. Each write comes after the last read. Thus the
; direction has no effect. Such a short block is no reason to clear the instruction cache, and the
; code does not do it. A longer block goes to CopyInc68020.
;
; In:    A0.L  the source
;        A1.L  the destination
;        D0.L  the number of bytes. If it is 0 or negative, the routine does not copy
; Out:   D0.L  0
; Uses:  D0-D2, A0, A1, and what the routine in JCacheFlush changes
; Apple: OS/MemoryMgr/BlockMove.a:365-691 (a later version)
;---------------------------------------------------------------------------------------------------
BLOCKMOVE68020:
        MOVEQ     #-12,D1
        ADD.L     D0,D1
        BGT.S     CopyInc68020                  ; more than 12 bytes
        TST.L     D0
        BLE.S     BLOCKMOVE68020.done
        LSL.W     #3,D0                         ; the number of bits. A bit field uses only the last 5 bits of D0, and 0 is 32
        ADDQ.L    #4,D1                         ; D1 = the number of bytes - 8
        BLE.S     BLOCKMOVE68020.short1to8      ; 8 bytes or less
        ; 9 to 12 bytes: 2 longwords and 1 to 4 bytes.
        ADDQ.L    #8,A0
        BFEXTU    (A0){0:D0},D2                 ; the last bytes, at offset 8
        MOVE.L    -(A0),D1                      ; the longword at offset 4
        MOVE.L    -(A0),(A1)+                   ; the longword at offset 0
BLOCKMOVE68020.done5to8:
        MOVE.L    D1,(A1)+
BLOCKMOVE68020.done1to4:
        BFINS     D2,(A1){0:D0}                 ; write the last 1 to 4 bytes
BLOCKMOVE68020.done:
        MOVEQ     #0,D0
        RTS
BLOCKMOVE68020.short1to8:
        ADDQ.L    #4,D1
        BLE.S     BLOCKMOVE68020.short1to4      ; 4 bytes or less
        MOVE.L    (A0)+,D1
        BFEXTU    (A0){0:D0},D2
        BRA.S     BLOCKMOVE68020.done5to8
BLOCKMOVE68020.short1to4:
        BFEXTU    (A0){0:D0},D2
        BRA.S     BLOCKMOVE68020.done1to4
CopyDec68000:
        ; The 68000 version, copy down. A0 and A1 are the ends of the source and the destination.
        LSR.W     #1,D1                         ; bit 0: is only one address odd?
        BCS.S     BLOCKMOVE68020.downOdd        ; yes: bytes only
        ; Copy down in longwords. The code is the mirror of the code above.
        MOVE.L    A0,D2
        LSR.W     #1,D2                         ; bit 0 = the two are odd
        BCC.S     BLOCKMOVE68020.downEven       ; even
        MOVE.B    -(A0),-(A1)                   ; odd: after one byte, the two are even
BLOCKMOVE68020.downEven:
        MOVEQ     #$20,D2
        SUBX.L    D2,D0                         ; subtract 32, and 1 more for the odd byte
        BMI.S     BLOCKMOVE68020.downTail       ; less than 32 bytes
        CMPI.L    #269-32,D0
        BLT.S     BLOCKMOVE68020.down32         ; less than 269 bytes: no MOVEM
        ; Copy down with MOVEM, 48 bytes in each loop. Here the read has the problem: there is no
        ; MOVEM from -(A0).
        MOVEM.L   D3-D7/A2-A6,-(SP)
        MOVEQ     #48,D2
        SUB.L     D2,D0
        ADD.W     D1,D1                         ; the distance again
        NEG.L     D1                            ; D1 = the source - the destination
BLOCKMOVE68020.downGroup:
        MOVEM.L   -$30(A1,D1.L),D2-A0/A2-A6     ; from the source, 48 bytes below
        MOVEM.L   D2-A0/A2-A6,-(A1)
        MOVEQ     #$30,D2
        SUB.L     D2,D0
        BGT.S     BLOCKMOVE68020.downGroup
        ADD.L     D2,D0                         ; D0 = the bytes left - 32 again
        LEA       0(A1,D1.L),A0                 ; A0 = the source again
        MOVEM.L   (SP)+,D3-D7/A2-A6
        MOVEQ     #$20,D2
BLOCKMOVE68020.down32:
        MOVE.L    -(A0),-(A1)                   ; 8 longwords
        MOVE.L    -(A0),-(A1)
        MOVE.L    -(A0),-(A1)
        MOVE.L    -(A0),-(A1)
        MOVE.L    -(A0),-(A1)
        MOVE.L    -(A0),-(A1)
        MOVE.L    -(A0),-(A1)
        MOVE.L    -(A0),-(A1)
        SUB.W     D2,D0
        BGE.S     BLOCKMOVE68020.down32         ; there are 32 bytes or more
BLOCKMOVE68020.downTail:
        ADD.W     D0,D0                         ; the same table as for the copy up, for the other direction
        JMP       BLOCKMOVE68020.TailDec27(PC,D0.W)
        ; Copy down in bytes, 8 in each loop.
BLOCKMOVE68020.downOdd:
        MOVEQ     #7,D1
        AND.W     D0,D1
        NEG.W     D1
        ADD.W     D1,D1
        JMP       BLOCKMOVE68020.downBytes(PC,D1.W)
BLOCKMOVE68020.down8Bytes:
        MOVE.B    -(A0),-(A1)
        MOVE.B    -(A0),-(A1)
        MOVE.B    -(A0),-(A1)
        MOVE.B    -(A0),-(A1)
        MOVE.B    -(A0),-(A1)
        MOVE.B    -(A0),-(A1)
        MOVE.B    -(A0),-(A1)
        MOVE.B    -(A0),-(A1)
BLOCKMOVE68020.downBytes:
        SUBQ.L    #8,D0
        BGE.S     BLOCKMOVE68020.down8Bytes     ; 8 bytes or more stay
        MOVEQ     #0,D0
        RTS
BLOCKMOVE68020.TailDec30:
        MOVE.L    -(A0),-(A1)
BLOCKMOVE68020.TailDec26:
        MOVE.L    -(A0),-(A1)
BLOCKMOVE68020.TailDec22:
        MOVE.L    -(A0),-(A1)
BLOCKMOVE68020.TailDec18:
        MOVE.L    -(A0),-(A1)
BLOCKMOVE68020.TailDec14:
        MOVE.L    -(A0),-(A1)
BLOCKMOVE68020.TailDec10:
        MOVE.L    -(A0),-(A1)
BLOCKMOVE68020.TailDec06:
        MOVE.L    -(A0),-(A1)
BLOCKMOVE68020.TailDec02:
        MOVE.W    -(A0),-(A1)
        MOVEQ     #0,D0                         ; no bytes left
        RTS
        ; The table: the entry for n bytes is at .TailDec27 - 64 + 2 * n.
        BRA.S     BLOCKMOVE68020.TailDec00      ; 0 bytes
        BRA.S     BLOCKMOVE68020.TailDec01      ; 1 byte
        BRA.S     BLOCKMOVE68020.TailDec02      ; 2 bytes
        BRA.S     BLOCKMOVE68020.TailDec03      ; 3 bytes
        BRA.S     BLOCKMOVE68020.TailDec04      ; 4 bytes
        BRA.S     BLOCKMOVE68020.TailDec05      ; 5 bytes
        BRA.S     BLOCKMOVE68020.TailDec06      ; 6 bytes
        BRA.S     BLOCKMOVE68020.TailDec07      ; 7 bytes
        BRA.S     BLOCKMOVE68020.TailDec08      ; 8 bytes
        BRA.S     BLOCKMOVE68020.TailDec09      ; 9 bytes
        BRA.S     BLOCKMOVE68020.TailDec10      ; 10 bytes
        BRA.S     BLOCKMOVE68020.TailDec11      ; 11 bytes
        BRA.S     BLOCKMOVE68020.TailDec12      ; 12 bytes
        BRA.S     BLOCKMOVE68020.TailDec13      ; 13 bytes
        BRA.S     BLOCKMOVE68020.TailDec14      ; 14 bytes
        BRA.S     BLOCKMOVE68020.TailDec15      ; 15 bytes
        BRA.S     BLOCKMOVE68020.TailDec16      ; 16 bytes
        BRA.S     BLOCKMOVE68020.TailDec17      ; 17 bytes
        BRA.S     BLOCKMOVE68020.TailDec18      ; 18 bytes
        BRA.S     BLOCKMOVE68020.TailDec19      ; 19 bytes
        BRA.S     BLOCKMOVE68020.TailDec20      ; 20 bytes
        BRA.S     BLOCKMOVE68020.TailDec21      ; 21 bytes
        BRA.S     BLOCKMOVE68020.TailDec22      ; 22 bytes
        BRA.S     BLOCKMOVE68020.TailDec23      ; 23 bytes
        BRA.S     BLOCKMOVE68020.TailDec24      ; 24 bytes
        BRA.S     BLOCKMOVE68020.TailDec25      ; 25 bytes
        BRA.S     BLOCKMOVE68020.TailDec26      ; 26 bytes
        BRA.S     BLOCKMOVE68020.TailDec27      ; 27 bytes
        BRA.S     BLOCKMOVE68020.TailDec28      ; 28 bytes
        BRA.S     BLOCKMOVE68020.TailDec29      ; 29 bytes
        BRA.S     BLOCKMOVE68020.TailDec30      ; 30 bytes
        MOVE.L    -(A0),-(A1)                   ; 31 bytes
BLOCKMOVE68020.TailDec27:
        MOVE.L    -(A0),-(A1)
BLOCKMOVE68020.TailDec23:
        MOVE.L    -(A0),-(A1)
BLOCKMOVE68020.TailDec19:
        MOVE.L    -(A0),-(A1)
BLOCKMOVE68020.TailDec15:
        MOVE.L    -(A0),-(A1)
BLOCKMOVE68020.TailDec11:
        MOVE.L    -(A0),-(A1)
BLOCKMOVE68020.TailDec07:
        MOVE.L    -(A0),-(A1)
BLOCKMOVE68020.TailDec03:
        MOVE.W    -(A0),-(A1)
BLOCKMOVE68020.TailDec01:
        MOVE.B    -(A0),-(A1)
        MOVEQ     #0,D0
        RTS
BLOCKMOVE68020.TailDec28:
        MOVE.L    -(A0),-(A1)
BLOCKMOVE68020.TailDec24:
        MOVE.L    -(A0),-(A1)
BLOCKMOVE68020.TailDec20:
        MOVE.L    -(A0),-(A1)
BLOCKMOVE68020.TailDec16:
        MOVE.L    -(A0),-(A1)
BLOCKMOVE68020.TailDec12:
        MOVE.L    -(A0),-(A1)
BLOCKMOVE68020.TailDec08:
        MOVE.L    -(A0),-(A1)
BLOCKMOVE68020.TailDec04:
        MOVE.L    -(A0),-(A1)
BLOCKMOVE68020.TailDec00:
        MOVEQ     #0,D0
        RTS
BLOCKMOVE68020.TailDec29:
        MOVE.L    -(A0),-(A1)
BLOCKMOVE68020.TailDec25:
        MOVE.L    -(A0),-(A1)
BLOCKMOVE68020.TailDec21:
        MOVE.L    -(A0),-(A1)
BLOCKMOVE68020.TailDec17:
        MOVE.L    -(A0),-(A1)
BLOCKMOVE68020.TailDec13:
        MOVE.L    -(A0),-(A1)
BLOCKMOVE68020.TailDec09:
        MOVE.L    -(A0),-(A1)
BLOCKMOVE68020.TailDec05:
        MOVE.L    -(A0),-(A1)
        MOVE.B    -(A0),-(A1)
        MOVEQ     #0,D0
        RTS
CopyDec68020:
        ; The 68020 version, copy down. First copy 0 to 3 bytes, until the end of the destination is
        ; a multiple of 4.
        MOVE.L    A1,D1
        MOVEQ     #3,D2
        AND.L     D1,D2
        BEQ.S     BLOCKMOVE68020.aligned        ; no bytes
        NEG.L     D2
        JMP       BLOCKMOVE68020.align(PC,D2.W*2)
        MOVE.B    -(A0),-(A1)
        MOVE.B    -(A0),-(A1)
        MOVE.B    -(A0),-(A1)
BLOCKMOVE68020.align:
        ADD.L     D2,D0                         ; subtract these bytes
BLOCKMOVE68020.aligned:
        MOVEQ     #$20,D2
        SUB.L     D2,D0
        BGE.S     BLOCKMOVE68020.longsLoop
        JMP       BLOCKMOVE68020.TailDec27(PC,D0.W*2) ; the same table as for the 68000
BLOCKMOVE68020.longsLoop:
        MOVE.L    -(A0),-(A1)                   ; 8 longwords
        MOVE.L    -(A0),-(A1)
        MOVE.L    -(A0),-(A1)
        MOVE.L    -(A0),-(A1)
        MOVE.L    -(A0),-(A1)
        MOVE.L    -(A0),-(A1)
        MOVE.L    -(A0),-(A1)
        MOVE.L    -(A0),-(A1)
        SUB.L     D2,D0
        BGE.S     BLOCKMOVE68020.longsLoop
        JMP       BLOCKMOVE68020.TailDec27(PC,D0.W*2)
