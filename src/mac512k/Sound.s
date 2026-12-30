; Sound.s
; Sound driver and the square-wave generator
; $0034AE-$00377C

DRVR_Sound:
        DC.W      $4E00,$0000,$0000,$0000,$001A,$00C6,$00A6,$00BA
        DC.W      $0030
        DC.B      6,'.Sound'
        DC.B      $20
E_Sound_Open:
        MOVE.L    A1,SoundDCE
        BSR.S     SND_SILENCE_AND_RELEASE
        MOVE.B    SPVolCtl,D0
        BSR.W     SND_SET_VOLUME
        CLR.B     SoundActive
SND_OPEN_OK:
        MOVEQ     #0,D0
        RTS
E_Sound_Close:
        BSR.S     SND_REMOVE_VBL
        BSR.S     SND_SILENCE_AND_RELEASE
        BSET.B    #7,($00EFE1FE).L
        BRA.S     SND_OPEN_OK
SND_SILENCE_AND_RELEASE:
        MOVEQ     #-1,D0
        BSR.S     SND_FILL_BUF
SND_RELEASE_T1_ONLY:
        MOVEA.L   VIA,A0
        ANDI.B    #$3F,$1600(A0)
        RTS
SND_REMOVE_VBL:
        TST.B     SoundActive
        BEQ.S     SND_REMOVE_VBL_NOT_ACTIVE
        LEA       SoundVBL,A0
        _VRemove
        CLR.B     SoundActive
SND_REMOVE_VBL_NOT_ACTIVE:
        RTS
SND_FILL_BUF:
        MOVE.B    D0,SoundLevel
        MOVEA.L   SoundBase,A0
        MOVEQ     #73,D1
SND_FILL_LOOP:
        MOVE.B    D0,(A0)
        ADDQ.W    #2,A0
        MOVE.B    D0,(A0)
        ADDQ.W    #2,A0
        MOVE.B    D0,(A0)
        ADDQ.W    #2,A0
        MOVE.B    D0,(A0)
        ADDQ.W    #2,A0
        MOVE.B    D0,(A0)
        ADDQ.W    #2,A0
        DBF       D1,SND_FILL_LOOP
        RTS
SND_SET_VOLUME:
        MOVE.W    SR,-(SP)
        ORI.W     #$0300,SR
        MOVE.B    ($00EFFFFE).L,D1
        ANDI.W    #$00F8,D1
        ANDI.W    #7,D0
        MOVE.B    D0,SdVolume
        OR.W      D0,D1
        MOVE.B    D1,($00EFFFFE).L
        RTE
E_Sound_Control:
        MOVE.W    $1A(A0),D0
        BEQ.S     E_Sound_Status
        SUBQ.W    #2,D0
        BEQ.S     SND_CTL_VOLUME
        BLT.W     E_Sound_Close
        MOVE.W    $1C(A0),D0
        BSR.S     SND_FILL_BUF
E_Sound_Status:
        BRA.W     SND_IODONE_NOERR
SND_CTL_VOLUME:
        MOVE.W    $1C(A0),D0
        BSR.S     SND_SET_VOLUME
        BRA.S     E_Sound_Status
E_Sound_Prime:
        BCLR.B    #7,($00EFE1FE).L
        MOVEA.L   $20(A0),A1
        TST.W     (A1)+
        BEQ.W     SND_FREEFORM_ENTRY
        BPL.W     SND_4TONE_ENTRY
SND_SQWAVE_NEXT:
        MOVEM.W   (A1)+,D0-D2
        TST.W     D2
        BEQ.W     SND_SQWAVE_FINISH
        MOVE.L    A0,-(SP)
        MOVEA.L   VIA,A0
        ORI.B     #$C0,$1600(A0)
        CMP.W     CurPitch,D0
        BEQ.S     SND_T1_READY
        MOVE.W    D0,CurPitch
        MOVE.B    D0,$800(A0)
        LSR.W     #8,D0
        MOVE.B    D0,$A00(A0)
SND_T1_READY:
        MOVE.W    D1,D0
        BSR.W     SND_FILL_BUF
        MOVE.W    D2,D0
        LEA       P_SoundVBL_taskSquareWave(PC),A1
        BSR.S     SND_VBL_INSTALL
        MOVEA.L   (SP)+,A0
        ADDQ.L    #6,$28(A0)
SND_PRIME_DONE:
        MOVEQ     #0,D0
        RTS
SND_VBL_IMMEDIATE:
        MOVEQ     #1,D0
SND_VBL_INSTALL:
        LEA       SoundVBL,A0
        MOVE.L    A0,D1
        CLR.L     (A0)+
        MOVE.W    #1,(A0)+
        MOVE.L    A1,(A0)+
        MOVE.W    D0,(A0)+
        TST.B     SoundActive
        BNE.S     SND_VBL_INSTALLED
        ST.B      SoundActive
        MOVEA.L   D1,A0
        _VInstall
SND_VBL_INSTALLED:
        RTS
P_SoundVBL_taskSquareWave:
        MOVEA.L   SoundDCE,A1
        MOVEA.L   8(A1),A0
        MOVE.L    $28(A0),D0
        MOVEA.L   $20(A0),A1
        ADDA.L    D0,A1
        ADDQ.L    #2,A1
        ADDQ.W    #4,D0
        CMP.L     $24(A0),D0
        BLT.S     SND_SQWAVE_NEXT
SND_SQWAVE_FINISH:
        BSR.W     SND_RELEASE_T1_ONLY
        CLR.W     CurPitch
SND_REMOVE_AND_IODONE:
        BSR.W     SND_REMOVE_VBL
        MOVEQ     #-1,D0
        BSR.W     SND_FILL_BUF
        BSET.B    #7,($00EFE1FE).L
SND_IODONE_NOERR:
        MOVEQ     #0,D0
        MOVEA.L   SoundDCE,A1
        MOVEA.L   JIODone,A0
        JMP       (A0)
SND_4TONE_ENTRY:
        MOVE.L    (A1)+,SoundPtr
        LEA       P_SoundVBL_task4Tone(PC),A1
SND_INSTALL_VBL_IMM:
        BSR.S     SND_VBL_IMMEDIATE
        BRA.S     SND_PRIME_DONE
SND_4TONE_DONE:
        MOVEM.L   (SP)+,D0-D7/A0-A6
        BRA.S     SND_REMOVE_AND_IODONE
P_SoundVBL_task4Tone:
        MOVEM.L   D0-D7/A0-A6,-(SP)
        MOVEA.L   SoundPtr,A6
        TST.W     (A6)
        BEQ.S     SND_4TONE_DONE
        MOVE.W    #1,($0274).W
        SUBQ.W    #1,(A6)+
        MOVEM.L   (A6),D2-D7/A0-A5
        MOVEA.L   SoundBase,A6
        ADDA.W    #$0172,A6
        MOVE.L    #$FF0000,D1
        MOVE.W    #2,-(SP)
        MOVE.W    #$00B9,-(SP)
SND_MIX_SAMPLE:
        CLR.W     D1
        ADD.L     D2,D3
        ADD.L     D4,D5
        ADD.L     D6,D7
        ADDA.L    A0,A1
        MOVE.L    D3,D0
        AND.L     D1,D0
        SWAP      D0
        MOVE.B    0(A2,D0.W),D1
        MOVE.L    D5,D0
        AND.L     D1,D0
        SWAP      D0
        MOVE.B    0(A3,D0.W),D0
        ADD.W     D0,D1
        MOVE.L    D7,D0
        AND.L     D1,D0
        SWAP      D0
        MOVE.B    0(A4,D0.W),D0
        ADD.W     D0,D1
        MOVE.L    A1,D0
        AND.L     D1,D0
        SWAP      D0
        MOVE.B    0(A5,D0.W),D0
        ADD.W     D0,D1
        LSR.W     #2,D1
        MOVE.B    D1,(A6)
        ADDQ.W    #2,A6
        SUBQ.W    #1,(SP)
        BNE.S     SND_MIX_SAMPLE
        MOVEA.L   SoundBase,A6
        MOVE.W    #$00B9,(SP)
        SUBQ.W    #1,2(SP)
        BNE.S     SND_MIX_SAMPLE
SND_SAVE_VOICES:
        ADDQ.W    #4,SP
        MOVEA.L   SoundPtr,A6
        ADDQ.W    #2,A6
        MOVEM.L   D2-D7/A0-A1,(A6)
        MOVEM.L   (SP)+,D0-D7/A0-A6
        RTS
SND_FREEFORM_ENTRY:
        MOVEA.L   SoundDCE,A1
        CLR.L     $10(A1)
        LEA       P_SoundVBL_taskFreeForm(PC),A1
        BRA.W     SND_INSTALL_VBL_IMM
P_SoundVBL_taskFreeForm:
        MOVEA.L   SoundDCE,A1
        MOVEA.L   8(A1),A0
        MOVE.L    $10(A1),D3
        MOVE.L    $28(A0),D0
        CMP.L     $24(A0),D0
        BGE.W     SND_REMOVE_AND_IODONE
        MOVE.W    #1,($0274).W
        MOVE.L    A4,-(SP)
        MOVEA.L   $20(A0),A1
        ADDQ.W    #2,A1
        MOVE.L    (A1)+,D1
        MOVEA.L   A1,A3
        ADDA.L    $24(A0),A3
        ADDA.L    D0,A1
        MOVEA.L   SoundBase,A2
        ADDA.W    #$0040,A2
        LEA       $2A4(A2),A4
        CLR.W     -(SP)
        MOVE.W    #$0151,D2
SND_RESAMPLE_OUTER:
        MOVEQ     #0,D0
SND_RESAMPLE_INNER:
        MOVE.B    (A1),(A2)
        ADDQ.W    #2,A2
        ADD.L     D1,D3
        SWAP      D3
        ADDA.W    D3,A1
        ADD.W     D3,D0
        CLR.W     D3
        SWAP      D3
        CMPA.L    A1,A3
        DBLE      D2,SND_RESAMPLE_INNER
        ADD.L     D0,$28(A0)
        TST.W     (SP)+
        BEQ.S     SND_FREEFORM_NEXT_BUF
        TST.W     D2
        BMI.S     SND_FREEFORM_DONE
SND_FILL_SILENCE:
        MOVEQ     #0,D0
SND_SILENCE_LOOP:
        MOVE.B    D0,(A2)
        ADDQ.W    #2,A2
        CMPA.L    A2,A4
        BGT.S     SND_SILENCE_LOOP_INNER
        MOVEA.L   SoundBase,A2
SND_SILENCE_LOOP_INNER:
        DBF       D2,SND_SILENCE_LOOP
SND_FREEFORM_DONE:
        MOVEA.L   SoundDCE,A1
        MOVE.L    D3,$10(A1)
        MOVEA.L   (SP)+,A4
        RTS
SND_FREEFORM_NEXT_BUF:
        TST.W     D2
        BMI.S     SND_FREEFORM_WRAP
        ADDI.W    #$0020,D2
        BRA.S     SND_FILL_SILENCE
SND_FREEFORM_WRAP:
        MOVE.W    #1,-(SP)
        MOVEA.L   SoundBase,A2
        MOVEQ     #31,D2
        BRA.S     SND_RESAMPLE_OUTER
