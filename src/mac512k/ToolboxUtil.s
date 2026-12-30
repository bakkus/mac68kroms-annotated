; ToolboxUtil.s
; Munger and Toolbox utilities
; $00EE32-$00EF2A

Munger:
        LINK.W    A6,#0
        MOVEM.L   D2-D7/A2-A4,-(SP)
        MOVEA.L   $1C(A6),A2
        MOVEA.L   A2,A0
        _GetHandleSize
        MOVE.L    D0,D5
        MOVE.L    $18(A6),D2
        MOVEA.L   $14(A6),A3
        MOVEA.L   $C(A6),A4
        MOVE.L    $10(A6),D3
        BEQ.S     MUNGER_NO_2
        BPL.S     MUNGER_OK
MUNGER_CONT_2:
        MOVE.L    D5,D3
        SUB.L     D2,D3
MUNGER_OK:
        MOVE.L    D5,D0
        SUB.L     D3,D0
        BLT.S     MUNGER_FOUND
        SUB.L     D2,D0
        BLT.S     MUNGER_CONT_2
        MOVE.L    A3,D0
        BEQ.S     MUNGER_EMPTY
        MOVE.L    (A2),D6
        MOVE.L    D5,D7
        ADD.L     D6,D7
        ADD.L     D2,D6
MUNGER_RETRY:
        MOVE.L    D3,D1
        MOVEA.L   D6,A0
        MOVEA.L   A3,A1
MUNGER_LOOP:
        CMP.L     D6,D7
        BCS.S     MUNGER_FOUND
        CMPM.B    (A0)+,(A1)+
        BNE.S     MUNGER_NEXT
        SUBQ.L    #1,D1
        BNE.S     MUNGER_LOOP
        MOVE.L    D6,D2
        SUB.L     (A2),D2
        BRA.S     MUNGER_CONT_6
MUNGER_NEXT:
        ADDQ.L    #1,D6
        BRA.S     MUNGER_RETRY
MUNGER_FOUND:
        MOVEQ     #-1,D2
        BRA.S     ENTRY_5_CONT_13
MUNGER_CONT_6:
        MOVE.L    A4,D0
        BEQ.S     ENTRY_5_CONT_13
MUNGER_EMPTY:
        MOVE.L    D5,D0
        SUB.L     D3,D0
        MOVE.L    D0,D5
        SUB.L     D2,D0
        MOVEA.L   (A2),A1
        ADDA.L    D2,A1
        MOVEA.L   A1,A0
        ADDA.L    D3,A0
        _BlockMove
        MOVEA.L   A2,A0
        MOVE.L    D5,D0
        _SetHandleSize
MUNGER_NO_2:
        MOVE.L    8(A6),D4
        BEQ.S     ENTRY_5_CONT_13
        MOVE.L    D5,D0
        ADD.L     D4,D0
        MOVEA.L   A2,A0
        _SetHandleSize
        BNE.S     ENTRY_5_CONT_13
        MOVEA.L   (A2),A1
        ADDA.L    D2,A1
        MOVEA.L   A1,A0
        ADDA.L    D4,A1
        MOVE.L    D5,D0
        SUB.L     D2,D0
        _BlockMove
        MOVEA.L   (A2),A1
        ADDA.L    D2,A1
        MOVEA.L   A4,A0
        MOVE.L    D4,D0
        _BlockMove
ENTRY_5_CONT_13:
        MOVE.L    D2,$20(A6)
        MOVEM.L   (SP)+,D2-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$0018,SP
        JMP       (A0)
HandToHand:
        MOVEA.L   A0,A1
        _GetHandleSize
        MOVE.L    D0,D1
        _NewHandle
        MOVEA.L   (A1),A1
        BRA.S     PTRTOHAND_CONT
PtrToXHand:
        EXG       A0,A1
        MOVE.L    D0,D1
        _SetHandleSize
        BRA.S     PTRTOHAND_CONT
PtrToHand:
        MOVEA.L   A0,A1
        MOVE.L    D0,D1
        _NewHandle
PTRTOHAND_CONT:
        BNE.S     PTRTOHAND_ERR
        MOVEQ     #0,D2
PTRTOHAND_CONT_2:
        MOVE.L    A0,-(SP)
        MOVEA.L   (A0),A0
        ADDA.L    D2,A0
        EXG       A0,A1
        MOVE.L    D1,D0
        _BlockMove
        MOVEA.L   (SP)+,A0
PTRTOHAND_ERR:
        RTS
HandAndHand:
        _GetHandleSize
        MOVEA.L   (A0),A0
PtrAndHand:
        MOVE.L    D0,D1
        EXG       A1,A0
        _GetHandleSize
        MOVE.L    D0,D2
        ADD.L     D1,D0
        _SetHandleSize
        BNE.S     PTRTOHAND_ERR
        BRA.S     PTRTOHAND_CONT_2
