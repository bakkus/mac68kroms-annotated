; Sound.s
; Sound driver and the square-wave generator
; $0034AE-$00377C
;
; .Sound writes three kinds of sound into the 740-byte buffer at SoundBase. The mode word
; at the start of ioBuffer selects them: 0 is free-form, a positive word is four-tone, and
; a negative word is square-wave. Square-wave is a list of count, amplitude and duration.
; VIA timer 1 is the square-wave period. Bits 7 and 6 of vACR free-run T1 and toggle PB7.
; The level-1 sound enable is bit 7 of VIA port B at $EFE1FE. The volume is bits 0 to 2
; of port A at $EFFFFE, and the same value is kept in SdVolume.
;
; The bytes this driver writes are the even addresses. The odd bytes are the PWM values
; the disk driver uses, and the fill loop steps by 2 so it leaves them alone. 74 passes
; of 5 bytes is 370 samples.
;
; A vertical-retrace task does the work after Prime returns. Its element is SoundVBL:
; qLink, qType, vblAddr and vblCount. SoundVBL+vblCount is set to 1 so the task runs on
; the next tick. Completion is a jump through JIODone with A1 equal to SoundDCE.
;
; Doc:   Inside Macintosh Vol II, the Sound Driver
;        Guide to the Macintosh Family Hardware, the sound buffer and the VIA timers
; Apple: OS/Sound.a and Drivers/SoundDrvr.a

;---------------------------------------------------------------------------------------------------
; DRVR_Sound                                                                                $0034AE
;
; The header word $4E00 enables write, control and status, and sets dNeedLock. There is
; no read enable. Open stores the DCE, fills the buffer with $FF, sets the volume from
; SPVolCtl and clears SoundActive.
;
; In:    A1    the DCE, on open
; Out:   D0.W  0
; Uses:  D0, D1, A0
;---------------------------------------------------------------------------------------------------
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

;---------------------------------------------------------------------------------------------------
; E_Sound_Close                                                                             $0034DE
;
; Close, and the kill path of control, remove the retrace task, fill the buffer with $FF,
; stop timer 1, and set bit 7 of port B. That bit mutes the sound.
;
; In:    none
; Out:   D0.W  0
; Uses:  D0, D1, A0
;---------------------------------------------------------------------------------------------------
E_Sound_Close:
        BSR.S     SND_REMOVE_VBL
        BSR.S     SND_SILENCE_AND_RELEASE
        BSET.B    #7,($00EFE1FE).L              ; port B, the sound-enable bit, mute
        BRA.S     SND_OPEN_OK
SND_SILENCE_AND_RELEASE:
        MOVEQ     #-1,D0                        ; $FF, silence in this buffer
        BSR.S     SND_FILL_BUF
SND_RELEASE_T1_ONLY:
        MOVEA.L   VIA,A0
        ANDI.B    #$3F,vACR(A0)                 ; timer 1 no longer toggles PB7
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
        MOVEQ     #73,D1                        ; 74 passes, five samples each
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

;---------------------------------------------------------------------------------------------------
; SND_SET_VOLUME                                                                            $003532
;
; Writes bits 0 to 2 of VIA port A. The rest of that port is preserved. RTE restores the
; status register pushed below. SdVolume keeps the same three bits.
;
; In:    D0.B  the volume, 0 to 7
; Out:   the port and SdVolume
; Uses:  D1
;---------------------------------------------------------------------------------------------------
SND_SET_VOLUME:
        MOVE.W    SR,-(SP)
        ORI.W     #$0300,SR
        MOVE.B    ($00EFFFFE).L,D1              ; port A
        ANDI.W    #$00F8,D1
        ANDI.W    #7,D0
        MOVE.B    D0,SdVolume
        OR.W      D0,D1
        MOVE.B    D1,($00EFFFFE).L
        RTE

;---------------------------------------------------------------------------------------------------
; E_Sound_Control                                                                           $003554
;
; csCode 0 falls into status, which completes with noErr. After subtracting 2, a negative
; result is csCode 1 or less and takes the close path, which is how KillIO stops the sound.
; csCode 2 sets the volume from the low byte of csParam. A larger code fills the buffer
; from that same byte.
;
; In:    A0    the parameter block
; Out:   through JIODone, D0 = 0
; Uses:  D0, A1
; Doc:   Inside Macintosh Vol II, the Sound Driver
;---------------------------------------------------------------------------------------------------
E_Sound_Control:
        MOVE.W    csCode(A0),D0
        BEQ.S     E_Sound_Status
        SUBQ.W    #2,D0
        BEQ.S     SND_CTL_VOLUME
        BLT.W     E_Sound_Close                 ; csCode 1, or a negative code
        MOVE.W    csParam(A0),D0
        BSR.S     SND_FILL_BUF
E_Sound_Status:
        BRA.W     SND_IODONE_NOERR
SND_CTL_VOLUME:
        MOVE.W    csParam(A0),D0
        BSR.S     SND_SET_VOLUME
        BRA.S     E_Sound_Status

;---------------------------------------------------------------------------------------------------
; E_Sound_Prime                                                                             $003574
;
; Clears the mute bit and reads the mode word. Zero is free-form. Positive is four-tone.
; Negative is square-wave: each triplet is a timer count, an amplitude and a duration in
; retrace ticks. A duration of 0 ends the list. The same count is not written to T1 again.
; ioActCount advances by 6 for each triplet that was started. Prime itself returns 0; the
; retrace task finishes the request.
;
; In:    A0    the parameter block
; Out:   D0.W  0
; Uses:  D0-D2, A0, A1
;---------------------------------------------------------------------------------------------------
E_Sound_Prime:
        BCLR.B    #7,($00EFE1FE).L              ; unmute
        MOVEA.L   ioBuffer(A0),A1
        TST.W     (A1)+
        BEQ.W     SND_FREEFORM_ENTRY
        BPL.W     SND_4TONE_ENTRY
SND_SQWAVE_NEXT:
        MOVEM.W   (A1)+,D0-D2                   ; count, amplitude, duration
        TST.W     D2
        BEQ.W     SND_SQWAVE_FINISH
        MOVE.L    A0,-(SP)
        MOVEA.L   VIA,A0
        ORI.B     #$C0,vACR(A0)                 ; T1 free-runs and toggles PB7
        CMP.W     CurPitch,D0
        BEQ.S     SND_T1_READY
        MOVE.W    D0,CurPitch
        MOVE.B    D0,vT1C(A0)                   ; low byte of the T1 latch
        LSR.W     #8,D0
        MOVE.B    D0,vT1CH(A0)                  ; high byte starts the timer
SND_T1_READY:
        MOVE.W    D1,D0
        BSR.W     SND_FILL_BUF
        MOVE.W    D2,D0                         ; duration, in retrace counts
        LEA       P_SoundVBL_taskSquareWave(PC),A1
        BSR.S     SND_VBL_INSTALL
        MOVEA.L   (SP)+,A0
        ADDQ.L    #6,ioActCount(A0)
SND_PRIME_DONE:
        MOVEQ     #0,D0
        RTS
SND_VBL_IMMEDIATE:
        MOVEQ     #1,D0                         ; run on the next tick
SND_VBL_INSTALL:
        LEA       SoundVBL,A0
        MOVE.L    A0,D1
        CLR.L     (A0)+                         ; qLink, also when the task is already queued
        MOVE.W    #1,(A0)+                      ; qType
        MOVE.L    A1,(A0)+                      ; vblAddr
        MOVE.W    D0,(A0)+                      ; vblCount
        TST.B     SoundActive
        BNE.S     SND_VBL_INSTALLED
        ST.B      SoundActive
        MOVEA.L   D1,A0
        _VInstall
SND_VBL_INSTALLED:
        RTS

;---------------------------------------------------------------------------------------------------
; P_SoundVBL_taskSquareWave                                                                 $0035EE
;
; Steps to the next triplet. ioActCount is the offset already consumed. Four more bytes
; plus the two skipped here move past the triplet that just finished. The compare with
; ioReqCount decides whether another triplet is waiting. The end releases T1, clears
; CurPitch, removes the task, fills $FF and mutes.
;
; In:    the vertical-retrace call
; Out:   the next triplet started, or JIODone with D0 = 0
; Uses:  D0, A0, A1
;---------------------------------------------------------------------------------------------------
P_SoundVBL_taskSquareWave:
        MOVEA.L   SoundDCE,A1
        MOVEA.L   dCtlQHead(A1),A0
        MOVE.L    ioActCount(A0),D0
        MOVEA.L   ioBuffer(A0),A1
        ADDA.L    D0,A1
        ADDQ.L    #2,A1
        ADDQ.W    #4,D0
        CMP.L     ioReqCount(A0),D0
        BLT.S     SND_SQWAVE_NEXT
SND_SQWAVE_FINISH:
        BSR.W     SND_RELEASE_T1_ONLY
        CLR.W     CurPitch
SND_REMOVE_AND_IODONE:
        BSR.W     SND_REMOVE_VBL
        MOVEQ     #-1,D0
        BSR.W     SND_FILL_BUF
        BSET.B    #7,($00EFE1FE).L              ; mute
SND_IODONE_NOERR:
        MOVEQ     #0,D0
        MOVEA.L   SoundDCE,A1
        MOVEA.L   JIODone,A0
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SND_4TONE_ENTRY                                                                           $003630
;
; The long after the mode word is the address of the four-tone record. The retrace task
; is installed with a count of 1. Prime then returns.
;
; In:    A1    just past the mode word
; Out:   D0.W  0
; Uses:  A1
;---------------------------------------------------------------------------------------------------
SND_4TONE_ENTRY:
        MOVE.L    (A1)+,SoundPtr
        LEA       P_SoundVBL_task4Tone(PC),A1
SND_INSTALL_VBL_IMM:
        BSR.S     SND_VBL_IMMEDIATE
        BRA.S     SND_PRIME_DONE
SND_4TONE_DONE:
        MOVEM.L   (SP)+,D0-D7/A0-A6
        BRA.S     SND_REMOVE_AND_IODONE

;---------------------------------------------------------------------------------------------------
; P_SoundVBL_task4Tone                                                                      $003642
;
; Mixes four tones into the sound buffer. The record starts with a duration word. Zero
; ends the sound. SoundVBL+vblCount is set to 1 so this task runs again on the next tick.
; The twelve longs at the record are four rates, four phases and four wave pointers.
; The counter for each half starts at $B9. The first half is written at SoundBase+$172
; and the second half at SoundBase. A phase is kept in the high byte: the mask $FF0000
; selects it. The four wave bytes are added and shifted right by 2. D2 to D7, A0 and A1
; are written back.
;
; In:    the vertical-retrace call
; Out:   one buffer of samples, or the sound completed
; Uses:  D0-D7, A0-A6
;---------------------------------------------------------------------------------------------------
P_SoundVBL_task4Tone:
        MOVEM.L   D0-D7/A0-A6,-(SP)
        MOVEA.L   SoundPtr,A6
        TST.W     (A6)
        BEQ.S     SND_4TONE_DONE
        MOVE.W    #1,SoundVBL+vblCount
        SUBQ.W    #1,(A6)+                      ; one tick of duration
        MOVEM.L   (A6),D2-D7/A0-A5              ; rates, phases, wave pointers
        MOVEA.L   SoundBase,A6
        ADDA.W    #$0172,A6                     ; the second half of the 740-byte buffer
        MOVE.L    #$FF0000,D1                   ; the integer byte of a phase
        MOVE.W    #2,-(SP)                      ; two halves
        MOVE.W    #$00B9,-(SP)                  ; 185 samples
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
        LSR.W     #2,D1                         ; average of the four bytes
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

;---------------------------------------------------------------------------------------------------
; SND_FREEFORM_ENTRY                                                                        $0036D2
;
; Clears the fraction in dCtlPosition and installs the free-form task for the next tick.
;
; In:    none
; Out:   D0.W  0, through SND_PRIME_DONE
; Uses:  A1
;---------------------------------------------------------------------------------------------------
SND_FREEFORM_ENTRY:
        MOVEA.L   SoundDCE,A1
        CLR.L     dCtlPosition(A1)              ; the fraction carried between ticks
        LEA       P_SoundVBL_taskFreeForm(PC),A1
        BRA.W     SND_INSTALL_VBL_IMM

;---------------------------------------------------------------------------------------------------
; P_SoundVBL_taskFreeForm                                                                   $0036E2
;
; Copies free-form samples into the buffer. The long after the mode word is the number of
; source bytes per output sample, as a fixed value. dCtlPosition holds the fraction.
; The fill starts at SoundBase+$40. A4 is that address plus $2A4, which is SoundBase+$2E4,
; the end of the 740-byte buffer. D2 starts at $151 and counts the samples. The inner
; loop also stops when the source pointer reaches the end. A remainder is silence, 0.
; The compare is after the step of 2, and the fill wraps to SoundBase when the pointer
; reaches the end.
;
; When ioActCount has reached ioReqCount the request is completed. Otherwise
; SoundVBL+vblCount is set to 1.
;
; In:    the vertical-retrace call
; Out:   samples in the buffer, and the fraction stored back in dCtlPosition
; Uses:  D0-D3, A0-A4
;---------------------------------------------------------------------------------------------------
P_SoundVBL_taskFreeForm:
        MOVEA.L   SoundDCE,A1
        MOVEA.L   dCtlQHead(A1),A0
        MOVE.L    dCtlPosition(A1),D3
        MOVE.L    ioActCount(A0),D0
        CMP.L     ioReqCount(A0),D0
        BGE.W     SND_REMOVE_AND_IODONE
        MOVE.W    #1,SoundVBL+vblCount
        MOVE.L    A4,-(SP)
        MOVEA.L   ioBuffer(A0),A1
        ADDQ.W    #2,A1                         ; past the mode word
        MOVE.L    (A1)+,D1                      ; source bytes per sample, fixed
        MOVEA.L   A1,A3
        ADDA.L    ioReqCount(A0),A3             ; the end of the source
        ADDA.L    D0,A1
        MOVEA.L   SoundBase,A2
        ADDA.W    #$0040,A2
        LEA       $2A4(A2),A4                   ; SoundBase+$2E4, the end of the buffer
        CLR.W     -(SP)
        MOVE.W    #$0151,D2                     ; 337 samples
SND_RESAMPLE_OUTER:
        MOVEQ     #0,D0
SND_RESAMPLE_INNER:
        MOVE.B    (A1),(A2)
        ADDQ.W    #2,A2
        ADD.L     D1,D3
        SWAP      D3
        ADDA.W    D3,A1                         ; the integer part of the fixed step
        ADD.W     D3,D0
        CLR.W     D3
        SWAP      D3                            ; the fraction stays in dCtlPosition
        CMPA.L    A1,A3
        DBLE      D2,SND_RESAMPLE_INNER
        ADD.L     D0,ioActCount(A0)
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
        MOVEA.L   SoundBase,A2                  ; wrapped to the start of the buffer
SND_SILENCE_LOOP_INNER:
        DBF       D2,SND_SILENCE_LOOP
SND_FREEFORM_DONE:
        MOVEA.L   SoundDCE,A1
        MOVE.L    D3,dCtlPosition(A1)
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
