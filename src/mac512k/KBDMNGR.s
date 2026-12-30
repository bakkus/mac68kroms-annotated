; KBDMNGR.s
; Keyboard and mouse
; $001522-$001690

InitKeyboard:
        CLR.B     KbdType
        CLR.L     HiKeyLast
        BSR.W     ZERO_KEYMAP
        ST.B      HiKeyLast
        LEA       VIAInt_KeyDataReady(PC),A0
        MOVE.L    A0,($019A).W
        CLR.L     ($029E).W
        CLR.L     ($02A2).W
        LEA       KybdTask(PC),A0
        MOVE.L    A0,JKybdTask
GetKeyboardModelNumber:
        MOVEA.L   VIA,A1
        CLR.B     $1800(A1)
        MOVE.B    #$87,$1C00(A1)
        MOVEQ     #22,D0
        ST.B      KbdLast
KBD_SEND_CMD:
        MOVEA.L   VIA,A1
        MOVE.W    SR,-(SP)
        ORI.W     #$0300,SR
        MOVE.B    $1600(A1),D1
        ANDI.B    #$E3,D1
        MOVE.W    D1,-(SP)
        MOVE.B    D1,$1600(A1)
        CLR.B     $1400(A1)
        ORI.B     #$18,D1
        MOVE.B    D1,$1600(A1)
        CLR.B     $1400(A1)
        NOP
        MOVE.W    (SP)+,D1
        MOVE.B    D1,$1600(A1)
        ORI.B     #$1C,D1
        MOVE.B    D1,$1600(A1)
        MOVE.B    D0,$1400(A1)
        RTE
VIAInt_KeyDataReady:
        BTST.B    #4,$1600(A1)
        BEQ.S     KBD_DATA_RECEIVED
        MOVE.B    #4,$1A00(A1)
        MOVE.W    #$0096,D0
KBD_SEND_DELAY:
        DBF       D0,KBD_SEND_DELAY
        BCLR.B    #4,$1600(A1)
        MOVE.B    $1400(A1),D0
        RTS
KBD_DATA_RECEIVED:
        ST.B      HiKeyLast
        MOVE.B    $1400(A1),D0
        MOVE.B    D0,D3
        CMPI.B    #$7B,D0
        BEQ.S     KBD_SEND_INQUIRY
        TST.B     KbdLast
        BEQ.S     KBD_CHK_KEYPAD
        MOVE.B    D0,KbdType
        CLR.B     KbdLast
        BRA.S     KBD_SEND_INQUIRY
KBD_CHK_KEYPAD:
        CMPI.B    #$79,D0
        BNE.S     KBD_PROCESS_KEY
        ST.B      ($0217).W
        MOVEQ     #20,D0
        BRA.S     KBD_SEND_CMD_JMP
KBD_SEND_INQUIRY:
        MOVEQ     #16,D0
KBD_SEND_CMD_JMP:
        BRA.W     KBD_SEND_CMD
KBD_PROCESS_KEY:
        MOVEQ     #127,D2
        AND.B     D0,D2
        LSR.B     #1,D2
        TST.B     ($0217).W
        BEQ.S     KBD_CHK_KEY_UP
        ADDI.W    #$0040,D2
KBD_CHK_KEY_UP:
        TST.B     D3
        BPL.S     KBD_TRANSLATE
        MOVE.W    KeyLast,D1
        LSR.W     #8,D1
        CMP.B     D1,D2
        BNE.S     KBD_TRANSLATE
        CLR.W     KeyLast
KBD_TRANSLATE:
        MOVE.L    D2,-(SP)
        BSR.S     UPDATE_KEYMAP
        MOVE.L    (SP)+,D2
        LSL.W     #8,D2
        MOVE.B    D0,D2
        BEQ.S     KBD_SEND_INQUIRY
        MOVEQ     #4,D0
        TST.B     D3
        BMI.S     KBD_DO_POST
        MOVEQ     #3,D0
        MOVE.L    Ticks,KeyTime
        MOVE.L    Ticks,KeyRepTime
        MOVE.W    D2,KeyLast
KBD_DO_POST:
        MOVEA.L   D0,A0
        MOVE.L    D2,D0
        _PostEvent
        BRA.S     KBD_SEND_INQUIRY
UPDATE_KEYMAP:
        LEA       KeyMap,A0
        MOVE.W    D2,D1
        LSR.W     #3,D1
        ADDA.W    D1,A0
        BSET.B    D2,(A0)
        TST.B     D3
        BPL.S     KEYMAP_CHK_DIRECTION
        BCLR.B    D2,(A0)
KEYMAP_CHK_DIRECTION:
        MOVE.L    ($029E).W,-(SP)
        TST.B     ($0217).W
        BEQ.S     KEYMAP_SEL_TRANS
        MOVE.L    ($02A2).W,(SP)
        CLR.B     ($0217).W
KEYMAP_SEL_TRANS:
        MOVE.W    ($017A).W,D1
        TST.L     (SP)
        BNE.S     KEYMAP_CALL_TRANS
        MOVE.L    (SP)+,D0
KEYMAP_CALL_TRANS:
        RTS
KybdTask:
        TST.B     HiKeyLast
        BNE.S     KYBDTASK_CLEAR_FLAG
        CLR.B     KbdType
        BSR.W     GetKeyboardModelNumber
ZERO_KEYMAP:
        LEA       KeyMap,A0
        MOVEQ     #8,D0
KEYMAP_ZERO_LOOP:
        CLR.W     (A0)+
        DBF       D0,KEYMAP_ZERO_LOOP
KYBDTASK_CLEAR_FLAG:
        CLR.B     HiKeyLast
        RTS
