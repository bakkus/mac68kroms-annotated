; getSoundAttr.s
; Selector 'snd ': the parts of the sound hardware
; $016B46-$016BC0
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; getSoundAttr                                                                              $016B46
;
; Selector 'snd ': the parts of the sound hardware. Bit 0 = stereo, bit 1 = the speaker gets the two
; channels together, bit 2 = the plug detector of a VIA2 or an RBV reads 0. The answer is 1 here:
; this machine has the sound chip, but no VIA2, no RBV, and it is not an SE/30.
;
; Name:  Apple. The 1994 source has GetSoundAttributes in its place
; In:    4(SP).L  address of the answer
;        8(SP).L  the selector
; Out:   $C(SP).W  0
; Uses:  D0, D1, A0
;---------------------------------------------------------------------------------------------------
getSoundAttr:
        MOVEQ     #0,D1
        MOVEA.L   ExpandMem,A0
        MOVEA.L   emGestalt(A0),A0
        CMPI.W    #gestaltMacSE30,gesMachine(A0)
        BNE.S     getSoundAttr.chip
        ORI.L     #2,D1                         ; bit 1
getSoundAttr.chip:
        MOVE.L    #'hdwr',D0
        _Gestalt
        MOVE.L    A0,D0
        ANDI.L    #8,D0                         ; bit 3: the sound chip (ASC)
        BEQ.S     getSoundAttr.store            ; no sound chip
        ORI.L     #1,D1                         ; bit 0: stereo
        MOVE.L    A0,D0
        ANDI.L    #2,D0                         ; bit 1: a VIA2
        BEQ.S     getSoundAttr.noVIA2
        MOVE.L    #'via2',D0                    ; A0 = its address. Its first register is port B
        _Gestalt
        BTST      #6,(A0)
        BRA.S     getSoundAttr.plug
getSoundAttr.noVIA2:
        MOVE.L    A0,D0
        ANDI.L    #4,D0                         ; bit 2: an RBV
        BEQ.S     getSoundAttr.store            ; no: always so in this machine
        MOVE.L    #$72627620,D0                 ; the selector 'rbv '
        _Gestalt
        ADDA.W    #0,A0                         ; the offset of the register is 0
        BTST      #6,(A0)
getSoundAttr.plug:
        BNE.S     getSoundAttr.store
        ORI.L     #4,D1                         ; bit 2
getSoundAttr.store:
        MOVEA.L   4(SP),A0
        MOVE.L    D1,(A0)
        CLR.W     $C(SP)                        ; no error
        MOVEA.L   (SP)+,A0
        ADDQ.L    #8,SP
        JMP       (A0)
