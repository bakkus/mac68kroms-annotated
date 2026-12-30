; SCALCSPOINTER.s
; Adds an offset to an address in a declaration ROM
; $004CF4-$004D84
;
; The start of SREADBYTE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SCALCSPOINTER                                                                             $004CF4
;
; Adds an offset to an address in a declaration ROM. The offset counts bytes of the ROM, but the ROM
; can use only some of the 4 byte lanes, and has no bytes at the other addresses. The routine first
; goes a number of longs, and then from lane to lane.
;
; In:    A0           the parameter block (SpBlock)
;        spSPointer   the address
;        spOffsetData the offset, 24 bits with a sign. If bit 23 is 0, the high byte must be 0
;        spByteLanes  the byte lanes of the card, 1 bit each
; Out:   D0           0, or smBadsPtrErr = the card does not use the byte lane of the address
;        spSPointer   the new address
; Uses:  D0-D2, A1
; Apple: OS/SlotMgr/SlotMgr.a:1170-1290 (CalcsPointer)
; Doc:   Inside Macintosh V-455
;---------------------------------------------------------------------------------------------------
SCALCSPOINTER:
        MOVEM.L   D3-D6,-(SP)
        MOVEA.L   spSPointer(A0),A1
        MOVEQ     #0,D1
        MOVE.W    A1,D1
        ANDI.B    #3,D1                         ; D1 = the byte lane of the address
        BTST      D1,spByteLanes(A0)
        BNE.S     SCALCSPOINTER.C20
        MOVE.L    #smBadsPtrErr,D0
        BRA.S     SCALCSPOINTER.End
SCALCSPOINTER.C20:
        MOVEQ     #0,D2                         ; the start is in a lane that the card uses
        MOVEQ     #3,D3
SCALCSPOINTER.For:
        BTST      D3,spByteLanes(A0)            ; count these lanes, from 3 to 0
        BEQ.S     SCALCSPOINTER.EndFor
        ADDQ.W    #1,D2                         ; D2 = how many lanes the card uses
SCALCSPOINTER.EndFor:
        DBF       D3,SCALCSPOINTER.For
        TST.B     D2
        BNE.S     SCALCSPOINTER.C30             ; always: the test at $004D04 found one lane
        MOVE.L    #smByteLanesErr,D0
        BRA.S     SCALCSPOINTER.End
SCALCSPOINTER.C30:
        MOVE.L    spOffsetData(A0),D4           ; the offset, 24 bits with a sign
        BTST      #$17,D4
        BEQ.S     SCALCSPOINTER.C35
        ORI.L     #$FF000000,D4                 ; extend the sign from bit 23
SCALCSPOINTER.C35:
        MOVE.L    D4,D5                         ; the sign is correct
        DIVSL.L   D2,D6:D5                      ; D5 = longs, D6 = the bytes that remain, with the sign of the offset
        LSL.L     #2,D5                         ; D5 = the distance in addresses
        TST.B     D6
        BEQ.S     SCALCSPOINTER.C50
        BPL.S     SCALCSPOINTER.PlRemainder     ; forward
        ; Go back from lane to lane. Only a lane that the card uses counts.
        NEG.W     D6
        SUBQ.W    #1,D6
SCALCSPOINTER.Repeat_MI:
        SUBQ.B    #1,D1                         ; 1 byte back
        ANDI.B    #3,D1
        SUBQ.L    #1,D5
        BTST      D1,spByteLanes(A0)
        BEQ.S     SCALCSPOINTER.Repeat_MI
        DBF       D6,SCALCSPOINTER.Repeat_MI
        BRA.S     SCALCSPOINTER.C50
        ; Go forward in the same way.
SCALCSPOINTER.PlRemainder:
        SUBQ.W    #1,D6
SCALCSPOINTER.Repeat_PL:
        ADDQ.B    #1,D1                         ; 1 byte forward
        ANDI.B    #3,D1
        ADDQ.L    #1,D5
        BTST      D1,spByteLanes(A0)
        BEQ.S     SCALCSPOINTER.Repeat_PL
        DBF       D6,SCALCSPOINTER.Repeat_PL
SCALCSPOINTER.C50:
        ADD.L     D5,spSPointer(A0)             ; D5 = the distance in bytes
        MOVEQ     #0,D0
SCALCSPOINTER.End:
        MOVEM.L   (SP)+,D3-D6
        RTS
