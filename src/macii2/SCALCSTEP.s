; SCALCSTEP.s
; Calculates the step register, 4 distances from a byte of a declaration ROM to the next
; $004808-$0048D6
;
; The start of SREADBYTE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SCALCSTEP                                                                                 $004808
;
; Calculates the step register, 4 distances from a byte of a declaration ROM to the next. The ROM of
; a card can be on 1 to 4 of the 4 byte lanes of NuBus, and it has no bytes at the other addresses.
; A loop that reads the card adds the low byte of the register to its pointer, and then rotates the
; register to the right by 8 bits. With 3 lanes there are only 3 distances, in an order that depends
; on the first lane. The fourth is 0, and the loop rotates again.
;
;    Lanes     Consecutive bytes    From an ID to the next (4 bytes of the ROM)
;    1         4 4 4 4              $10 $10 $10 $10
;    2         2 2 2 2, 1 3 1 3 or 3 1 3 1   8 8 8 8
;    3         1 1 2, then 0       5 5 6, then 0
;    4         1 1 1 1              4 4 4 4
;
; In:    A0           the parameter block (SpBlock)
;        spSPointer   the first byte
;        spByteLanes  the byte lanes of the card, 1 bit each
;        spFlags      fConsecBytes = 1: from byte to byte, 0: from ID to ID
; Out:   D0           0, or smBadsPtrErr = the card does not use the byte lane of spSPointer
;        spResult     the step register
; Uses:  D0-D2
; Apple: OS/SlotMgr/SlotMgr.a:2988-3138 (CalcStep). There it is a table
; Doc:   Inside Macintosh V-453; Designing Cards and Drivers, page 8-6
;---------------------------------------------------------------------------------------------------
SCALCSTEP:
        BRA.W     CalcStepBody

;---------------------------------------------------------------------------------------------------
; StepsForBytes                                                                             $00480C
;
; Calculates the step register for consecutive bytes. It goes from lane to lane, and counts how far
; the next used lane is.
;
; In:    D3.B         the byte lane of the first byte, 0 to 3
;        D4.L         the byte lanes of the card
;        D2.B         how many they are
; Out:   D1.L         the step register
; Uses:  D1, D3
; Name:  ours
;---------------------------------------------------------------------------------------------------
StepsForBytes:
        MOVEM.L   D6-D7,-(SP)
        MOVEQ     #0,D1
        MOVEQ     #1,D6                         ; D6 = the distance
        MOVEQ     #3,D7                         ; 4 distances
StepsForBytes.nextLane:
        ADDQ.W    #1,D3
        ANDI.B    #3,D3
        CMPI.B    #3,D2                         ; 3 lanes: the last distance is 0
        BNE.S     StepsForBytes.tryLane
        TST.B     D7
        BNE.S     StepsForBytes.tryLane
        MOVEQ     #0,D6                         ; not used
        BRA.S     StepsForBytes.store
StepsForBytes.tryLane:
        BTST      D3,D4                         ; does the card use this lane?
        BNE.S     StepsForBytes.store
        ADDQ.B    #1,D6
        BRA.S     StepsForBytes.nextLane
StepsForBytes.store:
        MOVE.B    D6,D1                         ; the first distance goes to the low byte at the end
        ROR.L     #8,D1
        MOVEQ     #1,D6
        DBF       D7,StepsForBytes.nextLane
        MOVEM.L   (SP)+,D6-D7
        RTS

;---------------------------------------------------------------------------------------------------
; StepsForIDs                                                                               $004842
;
; Calculates the step register for the IDs of a list. An ID is 4 bytes of the ROM after the ID
; before it.
;
; In:    D3.B         the byte lane of the first ID, 0 to 3
;        D4.W         the byte lanes of the card
;        D2.L         how many they are
; Out:   D1.L         the step register
; Uses:  D1, D3-D5
; Name:  ours
;---------------------------------------------------------------------------------------------------
StepsForIDs:
        MOVEM.L   D6/A2,-(SP)
        CMPI.B    #3,D2
        BEQ.S     StepsForIDs.lanes3
        MOVEQ     #4,D6                         ; 1, 2 or 4 lanes: 4 bytes are 4, 2 or 1 longs
        DIVU.W    D2,D6
        LSL.L     #2,D6                         ; D6 = the distance, $10, 8 or 4
        MOVEQ     #3,D5
StepsForIDs.fill:
        MOVE.B    D6,D1                         ; the same 4 times
        ROR.L     #8,D1
        DBF       D5,StepsForIDs.fill
        BRA.S     StepsForIDs.done
        ; 3 lanes: 4 bytes are one long and one more lane, a distance of 5. It is 6 if this step
        ; goes over the lane that the card does not use. Two rotations put the 6 into its place: one
        ; for the first lane, one for the free lane.
StepsForIDs.lanes3:
        MOVE.L    #$5050506,D1
        NOT.B     D3                            ; 3 - the lane
        ANDI.B    #3,D3
        LSL.W     #3,D3                         ; 8 bits for each lane
        ROL.L     D3,D1
        SUBQ.W    #7,D4
        LEA       StepsForIDs.freeLane(PC),A2
        MOVE.B    0(A2,D4.W),D6                 ; the lane that is free
        LSL.W     #3,D6
        ROL.L     D6,D1
        AND.L     Lo3Bytes,D1                   ; the fourth distance is 0
StepsForIDs.done:
        MOVEM.L   (SP)+,D6/A2
        RTS
StepsForIDs.freeLane:
        DC.B   3,0,0,0,2,0,1,0                  ; by ByteLanes - 7: 7 = lane 3 is free, $B = 2, $D = 1, $E = 0
CalcStepBody:
        ; The code of SCALCSTEP.
        MOVEM.L   D3-D5,-(SP)
        MOVEQ     #0,D4                         ; the routines need D4 as a long
        MOVE.B    spByteLanes(A0),D4
        MOVE.B    spSPointer+3(A0),D3           ; D3 = the byte lane of the address
        ANDI.B    #3,D3
        BTST      D3,D4
        BNE.S     StepsForIDs.goodLane
        MOVE.L    #smBadsPtrErr,D0
        BRA.S     StepsForIDs.done2
StepsForIDs.goodLane:
        MOVEQ     #0,D2
        MOVEQ     #3,D5
StepsForIDs.count:
        BTST      D5,D4                         ; D2 = how many lanes the card uses
        BEQ.S     StepsForIDs.countNext
        ADDQ.W    #1,D2
StepsForIDs.countNext:
        DBF       D5,StepsForIDs.count
        BTST      #fConsecBytes,spFlags(A0)
        BEQ.S     StepsForIDs.ids
        BSR.W     StepsForBytes
        BRA.S     StepsForIDs.result
StepsForIDs.ids:
        BSR.W     StepsForIDs
StepsForIDs.result:
        MOVEQ     #noErr,D0
        MOVE.L    D1,(A0)
StepsForIDs.done2:
        MOVEM.L   (SP)+,D3-D5
        RTS
