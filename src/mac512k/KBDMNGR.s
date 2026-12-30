; KBDMNGR.s
; Keyboard and mouse
; $001522-$001690
;
; The keyboard is an Intel 8021 on the VIA shift register. InitKeyboard clears the key
; state, installs the shift-register handler at Lvl1DT+8, and sends the model command.
; A key byte from the 8021 has bit 7 set for a release. Bits 6 to 1 are the key code;
; the shift discards bit 0. The code is posted as event 3 on the way down and event 4
; on the way up, and the matching bit in KeyMap is updated.
;
; The two longs at ($029E) and ($02A2) are procedure pointers. They are not named in
; the include file. A keypad byte selects the second one. ($0217) is a flag byte
; between HiKeyLast and KbdLast. It is set when a keypad prefix arrives.
;
; KBD_SEND_CMD ends in RTE. That returns from the shift-register interrupt. The boot
; call of InitKeyboard returns by the same RTE.
;
; Doc:   Inside Macintosh Vol III, the keyboard; Vol I, the Event Manager
; Apple: OS/Keyboard.a and OS/Keypad.a

;---------------------------------------------------------------------------------------------------
; InitKeyboard                                                                              $001522
;
; Clears KbdType, HiKeyLast and KeyMap, then marks HiKeyLast so the first KybdTask does
; not decide that the keyboard is missing. The handler goes into the shift-register slot
; of Lvl1DT. KybdTask is stored at JKybdTask. Execution falls into the model query.
;
; In:    none
; Out:   KbdType, the keymap, and the two procedure pointers cleared
; Uses:  A0, A1, D0, D1
;---------------------------------------------------------------------------------------------------
InitKeyboard:
        CLR.B     KbdType
        CLR.L     HiKeyLast                     ; HiKeyLast and the byte at ($0217), then KbdLast
        BSR.W     ZERO_KEYMAP
        ST.B      HiKeyLast
        LEA       VIAInt_KeyDataReady(PC),A0
        MOVE.L    A0,Lvl1DT+8                   ; shift-register interrupt, VIA flag bit 2
        CLR.L     ($029E).W                     ; key-translation procedure
        CLR.L     ($02A2).W                     ; keypad-translation procedure
        LEA       KybdTask(PC),A0
        MOVE.L    A0,JKybdTask

;---------------------------------------------------------------------------------------------------
; GetKeyboardModelNumber                                                                    $00154A
;
; Sends command $16, the model-number inquiry. 22 is that command. KbdLast is set so the
; next byte from the keyboard is stored in KbdType instead of posted as a key.
; The VIA peripheral-control register is cleared before the shift-register interrupt is
; enabled. $87 in vIER sets bits 0, 1 and 2: CA2, CA1 and the shift register.
;
; In:    none
; Out:   falls into KBD_SEND_CMD with D0 = 22
; Uses:  A1, D0
;---------------------------------------------------------------------------------------------------
GetKeyboardModelNumber:
        MOVEA.L   VIA,A1
        CLR.B     vPCR(A1)
        MOVE.B    #$87,vIER(A1)                 ; set CA2, CA1 and the shift register
        MOVEQ     #22,D0                        ; $16, ask for the model number
        ST.B      KbdLast

;---------------------------------------------------------------------------------------------------
; KBD_SEND_CMD                                                                              $00155E
;
; Shifts one command byte out to the keyboard. Bits 4 to 2 of vACR are the shift-register
; mode. $E3 clears them. $18 selects shift out under the external clock, and a zero in
; vSR is the sync pulse. The mode is then put back, $1C selects shift out under timer 2,
; and D0 is written to vSR. RTE returns from the interrupt that called this, and it is
; also how InitKeyboard returns to the boot code.
;
; In:    D0.B  the command
;        A1    the VIA, loaded again here
; Out:   the command is in the shift register
; Uses:  D1
; Doc:   Guide to the Macintosh Family Hardware, the VIA shift register
;---------------------------------------------------------------------------------------------------
KBD_SEND_CMD:
        MOVEA.L   VIA,A1
        MOVE.W    SR,-(SP)
        ORI.W     #$0300,SR
        MOVE.B    vACR(A1),D1
        ANDI.B    #$E3,D1                       ; shift-register mode bits 4 to 2 off
        MOVE.W    D1,-(SP)
        MOVE.B    D1,vACR(A1)
        CLR.B     vSR(A1)                       ; sync pulse
        ORI.B     #$18,D1                       ; shift out on the external clock
        MOVE.B    D1,vACR(A1)
        CLR.B     vSR(A1)
        NOP
        MOVE.W    (SP)+,D1
        MOVE.B    D1,vACR(A1)                   ; shift register disabled again
        ORI.B     #$1C,D1                       ; shift out under timer 2
        MOVE.B    D1,vACR(A1)
        MOVE.B    D0,vSR(A1)                    ; the command byte
        RTE

;---------------------------------------------------------------------------------------------------
; VIAInt_KeyDataReady                                                                       $00159C
;
; The level-1 handler for the shift register. A1 is the VIA. Bit 4 of vACR is set while
; a command is still being shifted out: the interrupt flag is cleared, a short delay
; runs, the mode bit is cleared, and the shift register is read. A received byte goes
; to KBD_DATA_RECEIVED. $7B means no key changed, and the inquiry command $10 is sent.
; A nonzero KbdLast means this byte is the model number for KbdType.
;
; In:    A1    the VIA
; Out:   a key is posted, or another command is sent
; Uses:  D0, D1, D2, D3, A0
; Doc:   Inside Macintosh Vol I, the Event Manager
;---------------------------------------------------------------------------------------------------
VIAInt_KeyDataReady:
        BTST.B    #4,vACR(A1)                   ; still shifting a command out
        BEQ.S     KBD_DATA_RECEIVED
        MOVE.B    #4,vIFR(A1)                   ; clear the shift-register flag
        MOVE.W    #$0096,D0
KBD_SEND_DELAY:
        DBF       D0,KBD_SEND_DELAY
        BCLR.B    #4,vACR(A1)
        MOVE.B    vSR(A1),D0
        RTS
KBD_DATA_RECEIVED:
        ST.B      HiKeyLast                     ; a response arrived
        MOVE.B    vSR(A1),D0
        MOVE.B    D0,D3                         ; bit 7 is kept for the up/down test
        CMPI.B    #$7B,D0                       ; no key transition
        BEQ.S     KBD_SEND_INQUIRY
        TST.B     KbdLast
        BEQ.S     KBD_CHK_KEYPAD
        MOVE.B    D0,KbdType
        CLR.B     KbdLast
        BRA.S     KBD_SEND_INQUIRY
KBD_CHK_KEYPAD:
        CMPI.B    #$79,D0                       ; keypad prefix
        BNE.S     KBD_PROCESS_KEY
        ST.B      ($0217).W                     ; the next code is a keypad key
        MOVEQ     #20,D0                        ; $14, the instant command
        BRA.S     KBD_SEND_CMD_JMP
KBD_SEND_INQUIRY:
        MOVEQ     #16,D0                        ; $10, ask for the next key
KBD_SEND_CMD_JMP:
        BRA.W     KBD_SEND_CMD

;---------------------------------------------------------------------------------------------------
; KBD_PROCESS_KEY                                                                           $0015F2
;
; Turns the raw byte into a key code and posts it. The low 7 bits are shifted right by
; one, which drops bit 0 and leaves the key code. The flag at ($0217) adds $40, the
; keypad range. Bit 7 set is a release: event 4, and KeyLast is cleared when the code
; matches. Bit 7 clear is event 3, and KeyTime, KeyRepTime and KeyLast are set from Ticks.
; _PostEvent is called with the event code in A0 and the message in D0. Inquiry follows.
;
; In:    D0.B  the raw byte
;        D3.B  the same byte, including bit 7
; Out:   an event, unless the translation procedure returns 0 in D0
; Uses:  D0, D1, D2, A0
; Doc:   Inside Macintosh Vol I, the Event Manager
;---------------------------------------------------------------------------------------------------
KBD_PROCESS_KEY:
        MOVEQ     #127,D2
        AND.B     D0,D2
        LSR.B     #1,D2                         ; bits 6 to 1 of the raw byte
        TST.B     ($0217).W
        BEQ.S     KBD_CHK_KEY_UP
        ADDI.W    #$0040,D2                     ; keypad codes sit $40 above the key codes
KBD_CHK_KEY_UP:
        TST.B     D3
        BPL.S     KBD_TRANSLATE                 ; bit 7 clear: the key went down
        MOVE.W    KeyLast,D1
        LSR.W     #8,D1
        CMP.B     D1,D2
        BNE.S     KBD_TRANSLATE
        CLR.W     KeyLast
KBD_TRANSLATE:
        MOVE.L    D2,-(SP)
        BSR.S     UPDATE_KEYMAP
        MOVE.L    (SP)+,D2
        LSL.W     #8,D2                         ; key code in the high byte of the message
        MOVE.B    D0,D2                         ; the byte returned by the translation
        BEQ.S     KBD_SEND_INQUIRY              ; a zero byte is not posted
        MOVEQ     #4,D0                         ; key-up event
        TST.B     D3
        BMI.S     KBD_DO_POST
        MOVEQ     #3,D0                         ; key-down event
        MOVE.L    Ticks,KeyTime
        MOVE.L    Ticks,KeyRepTime
        MOVE.W    D2,KeyLast
KBD_DO_POST:
        MOVEA.L   D0,A0
        MOVE.L    D2,D0
        _PostEvent
        BRA.S     KBD_SEND_INQUIRY

;---------------------------------------------------------------------------------------------------
; UPDATE_KEYMAP                                                                            $001640
;
; Sets or clears the KeyMap bit for the code in D2. Bit 7 of D3 chooses the direction.
; The procedure pointer at ($029E) is the return address, unless ($0217) is set, in which
; case ($02A2) is used and the flag is cleared. A nil pointer is discarded and this
; routine returns. A pointer returns through RTS, so the procedure runs and then returns
; to the caller of UPDATE_KEYMAP. D1 is given the word at KeyMap+6.
;
; In:    D2.W  the key code
;        D3.B  bit 7 set to clear the bit
; Out:   D0    whatever the procedure leaves, or the discarded nil pointer
;        D1    KeyMap+6
; Uses:  A0
;---------------------------------------------------------------------------------------------------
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
        MOVE.W    KeyMap+6,D1
        TST.L     (SP)
        BNE.S     KEYMAP_CALL_TRANS
        MOVE.L    (SP)+,D0
KEYMAP_CALL_TRANS:
        RTS

;---------------------------------------------------------------------------------------------------
; KybdTask                                                                                  $001670
;
; JKybdTask. HiKeyLast is set by a received byte and cleared here. If it is still clear,
; nothing has arrived since the last task: KbdType is cleared and the model command is
; sent. The RTE in KBD_SEND_CMD returns to ZERO_KEYMAP, which clears nine words at KeyMap.
;
; In:    none
; Out:   HiKeyLast clear. KeyMap clear when the keyboard was quiet
; Uses:  D0, A0, A1
;---------------------------------------------------------------------------------------------------
KybdTask:
        TST.B     HiKeyLast
        BNE.S     KYBDTASK_CLEAR_FLAG
        CLR.B     KbdType
        BSR.W     GetKeyboardModelNumber        ; sends $16 and returns by RTE
ZERO_KEYMAP:
        LEA       KeyMap,A0
        MOVEQ     #8,D0                         ; nine words
KEYMAP_ZERO_LOOP:
        CLR.W     (A0)+
        DBF       D0,KEYMAP_ZERO_LOOP
KYBDTASK_CLEAR_FLAG:
        CLR.B     HiKeyLast
        RTS
