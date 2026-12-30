; PACKBITS.s
; The trap _PackBits: packs a row of bytes. UnpackBits does the opposite
; $024A96-$024B9C
;
; The start of CopyBits.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PACKBITS                                                                                  $024A96
;
; Trap _PackBits. Packs a row of any length. PackBits, the routine after it, can only do 127 bytes
; correctly. Thus this routine calls it for each 127 bytes and for the last part.
;
; PROCEDURE PackBits(VAR srcPtr, dstPtr: Ptr; srcBytes: INTEGER)
;
; In:    10(SP).L  address of the variable srcPtr
;        6(SP).L   address of the variable dstPtr
;        4(SP).W   number of bytes
; Out:   srcPtr, dstPtr  after the bytes that the routine used
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/Bitmaps.m.a:934-948
; Map:   PACKBITS
;---------------------------------------------------------------------------------------------------
PACKBITS:
        MOVE.W    D3,-(SP)
        MOVE.W    6(SP),D3                      ; D3 = number of bytes
PACKBITS.nextchunk:
        MOVE.W    D3,D0                         ; D0 = bytes that remain
        MOVEQ     #$7F,D1
        SUB.W     D1,D3
        BLS.S     PACKBITS.lastchunk            ; 127 or less: the last part
        BSR.S     restore_PACKBITS
        BRA.S     PACKBITS.nextchunk
PACKBITS.lastchunk:
        MOVE.W    D0,D1
        BSR.S     restore_PACKBITS
        MOVE.W    (SP)+,D3
        MOVEA.L   (SP)+,A0
        ADDA.W    #$A,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; restore_PACKBITS                                                                          $024AB6
;
; Calls PackBits for one part of a row, with the 2 variables of the caller of PACKBITS.
;
; In:    D1.W  number of bytes, 0 to 127
;        the stack of PACKBITS: its return address in it, then D3.W, and its arguments
; Out:   none
; Uses:  D0-D2, A0, A1
; Name:  Apple, Bitmaps.m.a:950 (restore)
;---------------------------------------------------------------------------------------------------
restore_PACKBITS:
        MOVE.L    $10(SP),-(SP)                 ; the address of srcPtr
        MOVE.L    $10(SP),-(SP)                 ; the address of dstPtr
        MOVE.W    D1,-(SP)
        JSR       PackBits(PC)
        RTS

;---------------------------------------------------------------------------------------------------
; PackBits                                                                                  $024AC6
;
; Packs a row of bytes. 3 or more equal bytes become 2 bytes: a count and the value. All other bytes
; stay as they are, in groups with a count before each group.
;
; PROCEDURE PackBits(VAR srcPtr, dstPtr: Ptr; srcBytes: INTEGER)
;
; A count n of 0 to 127: n + 1 bytes follow, copy them. A count of -1 to -127: one byte follows,
; write it 1 - n times. The count has one byte, thus Apple's limit for srcBytes is 127. The routine
; does not test this. PACKBITS, the routine of the trap, divides longer rows into parts of 127
; bytes.
;
; The routine looks at up to 2 bytes after the end of the source. They do not change the result
; after UnpackBits.
;
; In:    10(SP).L  address of the source pointer
;        6(SP).L   address of the destination pointer
;        4(SP).W   number of bytes to pack
; Out:   the source pointer   moved by srcBytes
;        the destination pointer   the first free byte
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw 1984: Bitmaps.a:889-973
; Doc:   Technote 1023 (limit of 127 bytes before System 6.0.2)
;---------------------------------------------------------------------------------------------------
PackBits:
        MOVE.L    A2,-(SP)                      ; now each argument is 4 bytes farther from SP
        MOVEA.L   $E(SP),A0
        MOVEA.L   (A0),A0                       ; A0 = source
        MOVEA.L   $A(SP),A1
        MOVEA.L   (A1),A1                       ; A1 = destination
        MOVE.W    8(SP),D1
        SUBQ.W    #1,D1                         ; D1 = bytes after the current byte
        BLT.S     PackBits.DONE                 ; no bytes
        MOVE.B    (A0)+,D0                      ; D0 = the current byte
        BRA.S     PackBits.START
        ; A run of equal bytes ended, but not the source. Write its count and start a new group.
PackBits.FILLOP:
        MOVE.B    -1(A0),D0                     ; the byte after the run
        SUB.W     A0,D2
        ADDQ.W    #1,D2                         ; 1 - the number of equal bytes
        MOVE.B    D2,(A2)
        ; Start of a group. D2 = low word of its source address + 1, A2 = the place of its count.
PackBits.START:
        MOVE.W    A0,D2
        MOVEA.L   A1,A2
        CLR.B     (A1)+                         ; keep space for the count
        CMP.B     (A0),D0
        BNE.S     PackBits.DOCOPY               ; not equal
        CMP.B     1(A0),D0
        BNE.S     PackBits.DOCOPY               ; only 2 equal bytes
        BRA.S     PackBits.DOFILL               ; 3 equal bytes: a run
        ; Copy bytes until 3 equal bytes follow.
PackBits.NXTCOPY:
        MOVE.B    (A0)+,D0
        CMP.B     (A0),D0
        BNE.S     PackBits.DOCOPY
        CMP.B     1(A0),D0
        BEQ.S     PackBits.COPYOP               ; 3 equal bytes: end this group
PackBits.DOCOPY:
        MOVE.B    D0,(A1)+
        DBF       D1,PackBits.NXTCOPY
        ; The source ends in a copy group.
PackBits.ENDCOPY:
        SUB.W     A0,D2
        NEG.W     D2                            ; number of bytes - 1
        MOVE.B    D2,(A2)
        BRA.S     PackBits.DONE
        ; A run starts here. The current byte is its first byte.
PackBits.COPYOP:
        TST.W     D1
        BEQ.S     PackBits.DOCOPY               ; the last byte of the source: the other 2 are not part of it
        SUB.W     A0,D2
        NOT.W     D2                            ; -x - 1 = NOT x: the number of copied bytes - 1
        MOVE.B    D2,(A2)
        MOVE.L    A0,D2                         ; a new group, for the run
        MOVEA.L   A1,A2
        CLR.B     (A1)+
        ; Find the end of the run. If the current byte is the last one of the source, the count
        ; becomes 0. That is a copy group of 1 byte, thus it is also correct.
PackBits.DOFILL:
        MOVE.B    D0,(A1)+
PackBits.NXTFILL:
        CMP.B     (A0)+,D0
        DBNE      D1,PackBits.NXTFILL
        BEQ.S     PackBits.ENDFILL              ; end of the source
        SUBQ.W    #1,D1                         ; DBNE does not count the byte that is different
        BGE.S     PackBits.FILLOP               ; more source bytes
PackBits.ENDFILL:
        SUB.W     A0,D2                         ; the last group of equal bytes
        ADDQ.W    #1,D2
        MOVE.B    D2,(A2)
        ; Give the new pointers. For a negative srcBytes, the source pointer also moves, by srcBytes
        ; as a number without a sign.
PackBits.DONE:
        MOVEQ     #0,D0
        MOVE.W    8(SP),D0                      ; srcBytes
        MOVEA.L   $E(SP),A0                     ; srcPtr
        ADD.L     D0,(A0)
        MOVEA.L   $A(SP),A2                     ; dstPtr
        MOVE.L    A1,(A2)
        MOVEA.L   (SP)+,A2
SHARE_PackBits:
        MOVEA.L   (SP)+,A0
        ADDA.W    #$A,SP                        ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; UnpackBits                                                                                $024B56
;
; Unpacks data from PackBits, until the destination has the given number of bytes. The routine does
; this test only between groups. Thus bad data can write up to 127 bytes after the end of the
; destination.
;
; PROCEDURE UnpackBits(VAR srcPtr, dstPtr: Ptr; dstBytes: INTEGER)
;
; In:    10(SP).L  address of the source pointer
;        6(SP).L   address of the destination pointer
;        4(SP).W   number of bytes after the data is unpacked
; Out:   the source pointer   the byte after the packed data
;        the destination pointer   the byte after the unpacked data
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw 1984: Bitmaps.a:985-1013
;---------------------------------------------------------------------------------------------------
UnpackBits:
        MOVEA.L   $A(SP),A0                     ; address of srcPtr
        MOVEA.L   (A0),A0                       ; A0 = source
        MOVEA.L   6(SP),A1                      ; address of dstPtr
        MOVEA.L   (A1),A1                       ; A1 = destination
        MOVE.W    4(SP),D2                      ; dstBytes
        EXT.L     D2
        ADD.L     A1,D2                         ; D2 = end of the destination
        BRA.S     UnpackBits.nextGroup
UnpackBits.copyGroup:
        EXT.W     D1                            ; 0 to 127: copy this number + 1 bytes
UnpackBits.copyByte:
        MOVE.B    (A0)+,(A1)+
        DBF       D1,UnpackBits.copyByte
UnpackBits.nextGroup:
        CMPA.L    D2,A1
        BCC.S     UnpackBits.exit               ; complete
        MOVE.B    (A0)+,D1                      ; the count
        BPL.S     UnpackBits.copyGroup          ; a copy group
        NEG.B     D1
        ; $80 stays $80 after NEG.B, and this sets the overflow flag. The routine ignores this
        ; count.
        BVS.S     UnpackBits.nextGroup
        EXT.W     D1
        MOVE.B    (A0)+,D0                      ; the value to repeat
UnpackBits.fillByte:
        MOVE.B    D0,(A1)+
        DBF       D1,UnpackBits.fillByte
        BRA.S     UnpackBits.nextGroup
UnpackBits.exit:
        MOVE.L    A0,D0
        MOVEA.L   $A(SP),A0                     ; srcPtr
        MOVE.L    D0,(A0)
        MOVEA.L   6(SP),A0                      ; dstPtr
        MOVE.L    A1,(A0)
        BRA.S     SHARE_PackBits
