; _DRVR_3_.Sound.s
; DRVR 3: the sound driver .Sound
; $036C88-$037020
;
; This driver plays the sounds that a program writes to it. InitIOMgr opens it at the start. The
; Device Manager is in IOCORE.s. _SysBeep does not call the driver, but it reads 2 of its variables.
; If SoundActive is not 0 (the driver plays a sound), or if SdVolume is 0, the menu bar flashes and
; there is no beep. There is no flash before the Window Manager operates.
;
; THE HARDWARE. The sound buffer at SoundBase has 370 words in RAM. The video hardware reads one
; word for each line of the screen, and its high byte is one sample. The low byte is not for the
; sound, thus the driver writes only the high bytes. All samples of the buffer are for one tick.
; Three bits in register A of the VIA set the volume, and the line vSndEnb sets the sound on or off.
; Timer 1 of the VIA can change that line without the processor.
;
; THE CALLS. Open sets the volume from the parameter RAM. Status has no effect. Control 1 (KillIO)
; and close stop the sound. Control 2 sets the volume, and control 3 and above fill the buffer with
; one level. The write call starts a sound (SoundPrime). The first word of its buffer selects one of
; the 3 synthesizers:
;
;     negative   square wave. Then 3 words for each tone: the count for the timer, the
;                amplitude, and the duration in ticks. The sound ends at a duration of 0, or
;                at the end of the buffer
;     0          free form. Then a long with the step for each sample, 1.0 = $10000, and
;                then the samples
;     positive   4 tones. Then the address of a record: the duration, 4 pairs of rate and
;                phase, and 4 addresses of waveforms of 256 bytes
;
; HOW A SOUND CONTINUES. SoundPrime starts the sound and returns. The request stays at the head of
; the queue. The only VBL task of the driver, SoundVBL in low memory, does the other work. SoundDCE
; has the DCE for it. SndInstallVBL puts one of 3 routines into the task:
;
;     SquareWaveVBL   It operates at the end of each tone and starts the next one. During the
;                     tone, the buffer has one constant level, and the timer makes the wave.
;     FreeFormVBL     At each tick, it copies the next part of the samples into the sound buffer.
;     FourToneVBL     At each tick, it calculates the 370 samples from the 4 waveforms.
;
; The last 2 routines do not start at the first sample of the buffer, because the hardware reads the
; buffer at the same time. The description of FourToneVBL gives the calculation.
;
; At the end of the sound, DoneVBL removes the task and fills the buffer with the last level. Then
; it goes to IODone, which starts the next Write in the queue. The free form is different: when its
; samples are complete, the task stays in the queue. Thus the next sound can follow without a break.
;
; TIMER 1. T1Arbitrate shows if the timer is free. If other code has it, the square wave has no
; tone.
;
; FAULTS. SoundControl, SndInstallVBL, SquareWaveVBL, FourToneVBL and FreeFormVBL have faults.
; SoundPrime has a fault too.

        DC.L      $C0000398,$00000078           ; header of a heap block: its length with this header, then the relative handle
_DRVR_3_.Sound:
        DC.W      $4E00                         ; drvrFlags: lock in memory, and accept Status, Control and Write calls
        DC.W      0,0,0                         ; no drvrDelay, no events, no menu
        DC.W      SoundOpen-_DRVR_3_.Sound
        DC.W      SoundPrime-_DRVR_3_.Sound
        DC.W      SoundControl-_DRVR_3_.Sound
        DC.W      SoundStatus-_DRVR_3_.Sound
        DC.W      SoundClose-_DRVR_3_.Sound
        DC.B      6,'.Sound'
        DC.B      $20                           ; makes the length even

;---------------------------------------------------------------------------------------------------
; SoundOpen                                                                                 $036CAA
;
; The Open routine of the sound driver. It fills the buffer with the middle level and sets the
; volume from the parameter RAM.
;
; The driver has 3 synthesizers: square wave, 4 tones, and free form. A Write call starts a sound,
; and the first word of its buffer selects the synthesizer. The sound comes from the sound buffer,
; 370 words in RAM. The video hardware reads one word for each line of the screen and sends its high
; byte to the speaker. In the first SE, the low byte is for the speed of the disk in a 400K drive
; (see InitHiMemGlobals). The SE FDHD does not use it. In the Classic it controls the brightness of
; the screen. Thus the driver writes only each second byte.
;
; Name:  ours
; In:    A1.L  device control entry (DCE)
; Out:   D0.L  0
;        SoundDCE  the DCE, for the VBL tasks
; Uses:  D0, D1, A0
; Doc:   SpInside Macintosh, Sound Driver, "Sound Driver Hardware", for the buffer
;---------------------------------------------------------------------------------------------------
SoundOpen:
        MOVE.L    A1,SoundDCE
        BSR.S     SndSilence                    ; the middle level, no sound. Release the timer
        MOVE.B    SPVolCtl,D0                   ; the copy of the parameter RAM
        BSR.W     SndSetVolume
        CLR.B     SoundActive                   ; the VBL task is not in the queue
SoundGood:
        MOVEQ     #0,D0                         ; also the end of SoundClose
        RTS
SoundKill:
        ; KillIO, from SoundControl. CurPitch = 0 makes sure that the next square wave starts the
        ; timer again, if its count is not 0. The other steps are the same as in SoundClose.
        CLR.W     CurPitch

;---------------------------------------------------------------------------------------------------
; SoundClose                                                                                $036CC4
;
; The Close routine of the sound driver, and the second part of KillIO. It stops the sound that
; plays.
;
; KillIO does not complete the request here. The Device Manager does that after the return.
;
; Name:  ours
; In:    none
; Out:   D0.L  0
; Uses:  D0, D1, A0
;---------------------------------------------------------------------------------------------------
SoundClose:
        BSR.S     SndRemoveVBL                  ; stop the VBL task
        BSR.S     SndSilence                    ; the middle level, no sound. Release the timer
        BRA.S     SoundGood

;---------------------------------------------------------------------------------------------------
; SndSilence                                                                                $036CCA
;
; Puts $80 into the sound buffer. That is the middle between the lowest level and the highest, and
; the speaker does not move. Then it continues in SndFreeTimer.
;
; Name:  ours
; In:    none
; Out:   SoundLevel  $80
; Uses:  D0, D1, A0
;---------------------------------------------------------------------------------------------------
SndSilence:
        MOVE.B    #$80,D0
        BSR.S     SndFillBuffer

;---------------------------------------------------------------------------------------------------
; SndFreeTimer                                                                              $036CD0
;
; Releases timer 1 of the VIA, which makes the square wave. If the driver does not have the timer,
; the routine has no effect.
;
; The byte T1Arbitrate is the lock for the timer: $FF = free, 0 = this driver has it. If bit 7 is 0
; in a different value, other code has it.
;
; Name:  ours
; In:    none
; Out:   T1Arbitrate  $FF, if it was 0
; Uses:  A0
;---------------------------------------------------------------------------------------------------
SndFreeTimer:
        MOVEA.L   VIA,A0
        TST.B     T1Arbitrate
        BNE.S     SndFreeTimer.done             ; not 0: the driver does not have the timer
        ANDI.B    #$3F,vACR(A0)                 ; timer 1 stops after one count, and its output PB7 is off
        ST        T1Arbitrate                   ; free
SndFreeTimer.done:
        RTS

;---------------------------------------------------------------------------------------------------
; SndRemoveVBL                                                                              $036CE6
;
; Removes the VBL task of the driver from the queue, if it is there. SoundActive tells if it is.
;
; Name:  ours
; In:    none
; Out:   SoundActive  0
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
SndRemoveVBL:
        TST.B     SoundActive
        BEQ.S     SndRemoveVBL.done             ; not in the queue
        LEA       SoundVBL,A0
        _VRemove
        CLR.B     SoundActive
SndRemoveVBL.done:
        RTS

;---------------------------------------------------------------------------------------------------
; SndHoldLevel                                                                              $036CF8
;
; Fills the sound buffer with the level of the last sample. A sound ends with this. Thus the speaker
; stays in its last position and does not jump to the middle.
;
; Name:  ours
; In:    SoundLevel  the level
; Out:   none
; Uses:  D0, D1, A0
;---------------------------------------------------------------------------------------------------
SndHoldLevel:
        MOVE.B    SoundLevel,D0

;---------------------------------------------------------------------------------------------------
; SndFillBuffer                                                                             $036CFC
;
; Puts one level into all 370 samples of the sound buffer. MOVEP writes only each second byte, thus
; the low bytes do not change.
;
; Name:  ours
; In:    D0.B  the level, 0 to 255
; Out:   SoundLevel  this level
;        D0.L  the level in each of its 4 bytes
; Uses:  D0, D1, A0
;---------------------------------------------------------------------------------------------------
SndFillBuffer:
        MOVE.B    D0,SoundLevel
        MOVE.B    D0,D1                         ; copy the byte into all 4 bytes of D0
        LSL.W     #8,D0
        MOVE.B    D1,D0
        MOVE.W    D0,D1
        SWAP      D0
        MOVE.W    D1,D0
        MOVEA.L   SoundBase,A0
        MOVEQ     #46-1,D1                      ; 46 * 8 samples
SndFillBuffer.fill:
        MOVEP.L   D0,0(A0)                      ; 4 samples
        MOVEP.L   D0,8(A0)
        ADDA.W    #$10,A0
        DBF       D1,SndFillBuffer.fill
        MOVEP.W   D0,0(A0)                      ; the last 2 samples
        RTS

;---------------------------------------------------------------------------------------------------
; SndSetVolume                                                                              $036D28
;
; Sets the volume of the speaker: 3 bits in register A of the VIA. The other bits of the register
; control the disk, the screen and the serial port. Interrupt routines can change them. Thus the
; interrupts are off during the change.
;
; Name:  ours
; In:    D0.W  volume, 0 to 7 (only the 3 low bits)
; Out:   SdVolume  the volume
; Uses:  D0, D1
;---------------------------------------------------------------------------------------------------
SndSetVolume:
        MOVE.W    SR,-(SP)
        ORI.W     #hiIntMask,SR
        MOVE.B    VBase+vBufA,D1
        ANDI.W    #$F8,D1                       ; keep the other 5 bits
        ANDI.W    #vSound,D0
        MOVE.B    D0,SdVolume
        OR.W      D0,D1
        MOVE.B    D1,VBase+vBufA
        MOVE.W    (SP)+,SR
        RTS

;---------------------------------------------------------------------------------------------------
; SoundControl                                                                              $036D4C
;
; The Control routine of the sound driver. Code 1 is KillIO, and code 2 sets the volume. Code 3 and
; all higher codes set the amplitude: the routine fills the buffer with one level, also during a
; square wave. Code 0 has no effect.
;
; An immediate call must end with an RTS. But here codes 0, 2 and higher end through IODone also for
; an immediate call. IODone then completes the Write call that is first in the queue, and calls its
; completion routine. If no other Write call waits, a square wave continues without its request. At
; the end of the tone, SquareWaveVBL does not find the request. It has no test for this, and uses
; address 0 as the request. The vectors for trace and for the traps are then ioReqCount and
; ioActCount. Their values from the ROM end the sound at this time. The subsequent tones of the
; buffer do not play.
;
; Name:  ours
; In:    A0.L  parameter block: csCode, and csParam.W = the volume or the amplitude
; Out:   KillIO returns with D0 = 0. The others go to IODone with D0 = 0
; Uses:  D0-D2, A0, A1, and what the completion routine changes
; Doc:   SpInside Macintosh, Sound Driver, "Sound Driver Hardware", for code 3. Device Manager, for
;        the RTS after an immediate call
;---------------------------------------------------------------------------------------------------
SoundControl:
        MOVE.W    csCode(A0),D0
        BEQ.S     SoundStatus                   ; 0: only complete the call
        SUBQ.W    #2,D0
        BEQ.S     SoundVolume                   ; 2: the volume
        BLT.W     SoundKill                     ; 1, or a negative code: KillIO
        MOVE.W    csParam(A0),D0
        BSR.S     SndFillBuffer

;---------------------------------------------------------------------------------------------------
; SoundStatus                                                                               $036D60
;
; The Status routine of the sound driver. It accepts all codes and has no effect. SoundControl also
; ends here, because GoToIODone is too far away for a short branch.
;
; Name:  ours
; In:    none
; Out:   goes to IODone with D0 = 0
; Uses:  D0-D2, A0, A1, and what the completion routine changes
;---------------------------------------------------------------------------------------------------
SoundStatus:
        BRA.W     GoToIODone
SoundVolume:
        ; Control code 2: set the volume.
        MOVE.W    csParam(A0),D0
        BSR.S     SndSetVolume
        BRA.S     SoundStatus

;---------------------------------------------------------------------------------------------------
; SoundPrime                                                                                $036D6C
;
; The Write routine of the sound driver. It starts a sound and then returns. A VBL task continues
; the sound and completes the request at its end. The first word of the buffer selects the
; synthesizer.
;
; The code below is for the square wave. This sound is almost no work for the 68000. The sound
; buffer has one constant level, and timer 1 of the VIA sets the sound on and off. Its output PB7 is
; the line vSndEnb. The buffer of the request has 3 words for each tone: count, amplitude and
; duration.
;
; Name:  ours
; In:    A0.L  parameter block of the Write call
; Out:   D0.L  0. The request stays in the queue, but not if the first tone has the duration 0
; Uses:  D0-D2, A0, A1, and what the completion routine changes
; Doc:   SpInside Macintosh, Sound Driver, "Sound Driver Synthesizers", for the buffers
;---------------------------------------------------------------------------------------------------
SoundPrime:
        BCLR      #vSndEnb,VBase+vBufB          ; 0 = sound on
        MOVEA.L   ioBuffer(A0),A1
        TST.W     (A1)+                         ; the mode
        BEQ.W     FreeFormStart                 ; 0 = ffMode, free form
        BPL.W     FourToneStart                 ; 1 = ftMode, 4 tones
SWNextTone:
        ; Start one tone of the square wave. SquareWaveVBL also comes here, for the next tone. D0 =
        ; count for the timer, D1 = amplitude, D2 = duration.
        MOVEM.W   (A1)+,D0-D2                   ; A0 = the request, A1 = the tone
        TST.W     D2
        BEQ.W     SWStop                        ; a duration of 0 is the end of the list
        MOVE.L    A0,-(SP)
        ; Get timer 1. If other code has it, there is no wave: the buffer gets the level, but it
        ; stays on.
        TST.B     T1Arbitrate
        BEQ.S     SoundPrime.haveTimer          ; 0: the driver has it
        BCLR      #7,T1Arbitrate                ; BCLR tests the lock and gets it in one instruction
        BEQ.S     SoundPrime.setLevel           ; bit 7 was 0: other code has it
        CLR.B     T1Arbitrate
SoundPrime.haveTimer:
        MOVEA.L   VIA,A0
        ORI.B     #$C0,vACR(A0)                 ; timer 1 starts again and again, and changes PB7 each time
        CMP.W     CurPitch,D0
        BEQ.S     SoundPrime.setLevel           ; the same count: the timer continues, but not if other code had it in the last tone
        MOVE.B    D0,vT1C(A0)                   ; low byte
        ROR.W     #8,D0
        MOVE.B    D0,vT1CH(A0)                  ; high byte: the timer starts
        ROR.W     #8,D0
SoundPrime.setLevel:
        MOVE.W    D0,CurPitch
        MOVE.W    D1,D0
        BSR.W     SndFillBuffer                 ; the amplitude is the level in the buffer
        MOVE.W    D2,D0                         ; the duration, in ticks
        LEA       SquareWaveVBL(PC),A1
        BSR.S     SndInstallVBL
        MOVEA.L   (SP)+,A0
        ADDQ.L    #6,ioActCount(A0)             ; 6 bytes of the buffer are complete
SoundPending:
        MOVEQ     #0,D0                         ; the request is not complete
        RTS

;---------------------------------------------------------------------------------------------------
; SndNextTick                                                                               $036DD8
;
; Starts a VBL task of the driver at the next tick. This entry is for the synthesizers that fill the
; buffer again for each frame.
;
; Name:  ours
; In:    A1.L  the task
; Out:   SoundActive  $FF
; Uses:  D0, D1, A0
;---------------------------------------------------------------------------------------------------
SndNextTick:
        MOVEQ     #1,D0

;---------------------------------------------------------------------------------------------------
; SndInstallVBL                                                                             $036DDA
;
; Prepares the VBL task of the driver: after D0 ticks, the interrupt routine calls A1. There is only
; one such task, SoundVBL in low memory. If it is in the queue, the routine only changes its fields.
;
; But the routine then also clears the link to the next task in the queue. The queue loses all tasks
; after this one. A newer System corrects this with a patch of _VInstall, which keeps SoundVBL at
; the end of the queue (PatchSEROM.a:1012).
;
; Name:  ours
; In:    D0.W  number of ticks
;        A1.L  the task
; Out:   SoundActive  $FF
; Uses:  D0, D1, A0
;---------------------------------------------------------------------------------------------------
SndInstallVBL:
        LEA       SoundVBL,A0
        MOVE.L    A0,D1
        CLR.L     (A0)+                         ; the link field: this is the bug
        MOVE.W    #vType,(A0)+                  ; qType
        MOVE.L    A1,(A0)+                      ; vblAddr
        MOVE.W    D0,(A0)+                      ; vblCount
        CLR.W     (A0)                          ; vblPhase
        TST.B     SoundActive
        BNE.S     SndInstallVBL.done            ; it is in the queue
        ST        SoundActive
        MOVEA.L   D1,A0
        _VInstall
SndInstallVBL.done:
        RTS

;---------------------------------------------------------------------------------------------------
; SquareWaveVBL                                                                             $036DFC
;
; The VBL task of the square wave. It operates when the duration of a tone ends, and not at each
; tick. It starts the next tone, or ends the request.
;
; Name:  ours
; In:    SoundDCE  the DCE. The first request in its queue is the sound
; Out:   none
; Uses:  D0-D2, A0, A1, and what the completion routine changes
;---------------------------------------------------------------------------------------------------
SquareWaveVBL:
        MOVEA.L   SoundDCE,A1
        MOVEA.L   dCtlQHead(A1),A0
        MOVE.L    ioActCount(A0),D0             ; 6 for each tone until now
        MOVEA.L   ioBuffer(A0),A1
        ADDA.L    D0,A1
        ADDQ.L    #2,A1                         ; A1 = the next tone, after the mode word
        ; This is a bug: the next tone ends at ioActCount + 8, but the test uses + 4. If the buffer
        ; ends after 3, 4 or 5 bytes of a tone, the driver starts this tone. Then it reads the last
        ; 3, 2 or 1 bytes of the tone after the end of the buffer. A buffer of full tones has no
        ; problem. The addition also changes only the low word: after 10922 tones the sum is 0. Thus
        ; the driver starts one more tone, also if the buffer ends there.
        ADDQ.W    #4,D0                         ; is there one more tone?
        CMP.L     ioReqCount(A0),D0
        BLT.W     SWNextTone                    ; yes
SWStop:
        ; The end of the square wave.
        BSR.W     SndFreeTimer
        CLR.W     CurPitch                      ; the timer stopped, thus the next tone must start it

;---------------------------------------------------------------------------------------------------
; DoneVBL                                                                                   $036E22
;
; Ends a sound and its request: no VBL task, the last level in the buffer, then IODone.
;
; Name:  Apple (the name in a patch for the Macintosh Plus, PatchPlusROM.a:1336)
; In:    none
; Out:   see GoToIODone
; Uses:  D0-D2, A0, A1, and what the completion routine changes
;---------------------------------------------------------------------------------------------------
DoneVBL:
        BSR.W     SndRemoveVBL
        BSR.W     SndHoldLevel

;---------------------------------------------------------------------------------------------------
; GoToIODone                                                                                $036E2A
;
; Completes the current request without an error. If the queue of the driver has one more Write
; call, IODone starts it: it calls SoundPrime before it returns.
;
; Name:  Apple (the name in a patch for the Macintosh Plus, PatchPlusROM.a:1336)
; In:    none
; Out:   D0.L  0, for IODone
;        A1.L  the DCE, for IODone
; Uses:  D0-D2, A0, A1, and what the completion routine changes
;---------------------------------------------------------------------------------------------------
GoToIODone:
        MOVEQ     #0,D0
        MOVEA.L   SoundDCE,A1
        MOVEA.L   JIODone,A0
        JMP       (A0)
FourToneStart:
        ; Start the synthesizer with 4 tones. The buffer has only the address of a record with the
        ; duration, the rates, the phases and the waveforms. The driver reads this record again at
        ; each tick. Thus a program can change it while the sound plays.
        MOVE.L    (A1)+,SoundPtr
        LEA       FourToneVBL(PC),A1
SndStartTask:
        BSR.S     SndNextTick                   ; FreeFormStart uses this also
        BRA.S     SoundPending
FourToneEnd:
        ; The end of the sound, from FourToneVBL.
        MOVEM.L   (SP)+,D0-A6
        BRA.S     DoneVBL

;---------------------------------------------------------------------------------------------------
; FourToneVBL                                                                               $036E48
;
; The VBL task of the synthesizer with 4 tones, here the voices 1 to 4. At each tick, it calculates
; the 370 samples of one frame. A sample is the sum of 4 waveform bytes, divided by 4. Each waveform
; has 256 bytes. Its position has 16 bits after the point, and its rate tells how far it moves for
; each sample. Only bits 16 to 23 of the position select the byte, thus the waveform starts again
; without a test.
;
; The task starts in the middle of the buffer, at sample 185, and continues at the start of the
; buffer. The hardware reads one sample for each line of the screen, at the same time. The loop is
; faster than the hardware. Thus samples 185 to 369 are complete before the hardware comes to them,
; also with a delay of 8 ms. Samples 0 to 184 change only after the hardware read their last values.
; If the start is much higher than 185, the loop is before the hardware there. This follows from the
; times of the instructions. No source tells it.
;
; If voices 2 to 4 have the rate 0, their 3 bytes do not change. A shorter loop then moves only
; voice 1, and it starts at sample 70.
;
; Name:  ours
; In:    SoundPtr  the record (FTSoundRec)
; Out:   the record: one tick less, and the new phases
; Uses:  none. At the end of the sound: D0-D2, A0, A1, and what the completion routine changes
;---------------------------------------------------------------------------------------------------
FourToneVBL:
        MOVEM.L   D0-A6,-(SP)
        MOVEA.L   SoundPtr,A6
        TST.W     (A6)                          ; the duration
        BEQ.S     FourToneEnd                   ; 0: the sound ends
        MOVE.W    #1,SoundVBL+vblCount          ; the next call is at the next tick
        SUBQ.W    #1,(A6)+
        ; D2, D4, D6 and A0 are the rates. D3, D5, D7 and A1 are the phases. A2 to A5 are the
        ; waveforms.
        MOVEM.L   (A6),D2-A5
        MOVEA.L   SoundBase,A6
        MOVE.L    #$FF0000,D1                   ; the mask for the byte position
        MOVE.L    A0,D0                         ; the rates of voices 4, 3 and 2
        BNE.S     FourToneVBL.fourTones
        MOVE.L    D6,D0
        BNE.S     FourToneVBL.fourTones
        MOVE.L    D4,D0
        BEQ.S     FourToneVBL.oneTone           ; all 0: only voice 1 moves
        ; The stack has 2 counters: the samples in this half, and the number of these parts. All
        ; registers are in use.
FourToneVBL.fourTones:
        ADDA.W    #185*2,A6
        MOVE.W    #2,-(SP)
        MOVE.W    #185,-(SP)
FourToneVBL.sample:
        CLR.W     D1                            ; D1 = the mask in the high word, the sum in the low word
        ADD.L     D2,D3                         ; the next position of each voice
        ADD.L     D4,D5
        ADD.L     D6,D7
        ADDA.L    A0,A1
        MOVE.L    D3,D0                         ; voice 1
        AND.L     D1,D0
        SWAP      D0
        MOVE.B    0(A2,D0.W),D1
        MOVE.L    D5,D0                         ; voice 2
        AND.L     D1,D0
        SWAP      D0
        MOVE.B    0(A3,D0.W),D0
        ADD.W     D0,D1
        MOVE.L    D7,D0                         ; voice 3
        AND.L     D1,D0
        SWAP      D0
        MOVE.B    0(A4,D0.W),D0
        ADD.W     D0,D1
        MOVE.L    A1,D0                         ; voice 4
        AND.L     D1,D0
        SWAP      D0
        MOVE.B    0(A5,D0.W),D0
        ADD.W     D0,D1
        LSR.W     #2,D1                         ; the sum divided by 4
        MOVE.B    D1,(A6)
        ADDQ.W    #2,A6                         ; go around the low byte
        SUBQ.W    #1,(SP)
        BNE.S     FourToneVBL.sample
        ; This is a bug. The level must come from the last sample, -2(A6). A2 is the waveform of
        ; voice 1, thus the byte comes from 2 bytes before the waveform. At the end of the sound,
        ; SndHoldLevel fills the buffer with it.
        MOVE.B    -2(A2),SoundLevel
        MOVEA.L   SoundBase,A6
        MOVE.W    #185,(SP)
        SUBQ.W    #1,2(SP)                      ; the second half?
        BNE.S     FourToneVBL.sample
        BRA.S     FourToneVBL.save
        ; Only voice 1 moves. Calculate the sum of the other 3 bytes one time and keep it on the
        ; stack.
FourToneVBL.oneTone:
        ADDA.W    #70*2,A6                      ; this loop is faster, thus it starts at a lower sample
        MOVE.W    #2,-(SP)
        MOVE.W    #300,-(SP)
        MOVE.L    D5,D0                         ; voice 2
        AND.L     D1,D0
        SWAP      D0
        MOVE.B    0(A3,D0.W),D0
        MOVE.W    D0,-(SP)
        MOVE.L    D7,D0                         ; voice 3
        AND.L     D1,D0
        SWAP      D0
        MOVE.B    0(A4,D0.W),D0
        ADD.W     D0,(SP)
        MOVE.L    A1,D0                         ; voice 4
        AND.L     D1,D0
        SWAP      D0
        MOVE.B    0(A5,D0.W),D0
        ADD.W     D0,(SP)
FourToneVBL.sample1:
        CLR.W     D1
        ADD.L     D2,D3
        MOVE.L    D3,D0                         ; voice 1
        AND.L     D1,D0
        SWAP      D0
        MOVE.B    0(A2,D0.W),D1
        ADD.W     (SP),D1                       ; plus the other 3
        LSR.W     #2,D1
        MOVE.B    D1,(A6)
        ADDQ.W    #2,A6
        SUBQ.W    #1,2(SP)
        BNE.S     FourToneVBL.sample1
        MOVE.B    -2(A2),SoundLevel             ; the same bug
        MOVEA.L   SoundBase,A6
        MOVE.W    #70,2(SP)                     ; then the samples 0 to 69
        SUBQ.W    #1,4(SP)
        BNE.S     FourToneVBL.sample1
        ADDQ.W    #2,SP
        ; Write the rates and the new phases back to the record.
FourToneVBL.save:
        ADDQ.W    #4,SP                         ; remove the counters
        MOVEA.L   SoundPtr,A6
        ADDQ.W    #2,A6
        MOVEM.L   D2-A1,(A6)
        MOVEM.L   (SP)+,D0-A6
        RTS
FreeFormStart:
        ; Start the free-form sound. dCtlPosition has the part of the position after the point.
        MOVEA.L   SoundDCE,A1
        CLR.L     dCtlPosition(A1)
        LEA       FreeFormVBL(PC),A1
        BRA.W     SndStartTask

;---------------------------------------------------------------------------------------------------
; FreeFormVBL                                                                               $036F60
;
; The VBL task of the free-form synthesizer. At each tick, it copies the next part of the waveform
; into the 370 samples of the sound buffer. The count in the request tells how far the position
; moves for each sample, with 16 bits after the point.
;
; The task starts at sample 32 and ends with the samples 0 to 31. It is much faster than the
; hardware that reads the buffer. The loop uses 64 to 68 cycles of the processor for each sample,
; without the wait states of the memory. The hardware reads one sample each 352 cycles.
;
; When a request is complete, the task stays in the queue and the buffer does not change. Thus, if
; IODone starts the next request, the sound continues without a break. If there is no request at the
; next tick, the task stops.
;
; The task has 2 errors. ioReqCount is the size of the full buffer, with the 6 bytes before the
; waveform. The task uses it as the size of the waveform and plays the 6 bytes after the buffer
; also. At the end of the sound, the samples after it get 0 and not the last level. That loop also
; writes one sample too many.
;
; Name:  ours, ROMBMap in Patches/PatchPlusROM.a:1362: the task of the Plus, with the same loop and a
;        different start
; In:    SoundDCE  the DCE
; Out:   ioActCount of the request: the number of bytes until now
;        SoundLevel  the last sample
; Uses:  D0-D3, A0-A3, and what the completion routine changes
;---------------------------------------------------------------------------------------------------
FreeFormVBL:
        MOVEA.L   SoundDCE,A1
        MOVE.L    dCtlQHead(A1),D0
        BNE.S     FreeFormVBL.request           ; there is a request
        BSR.W     SndRemoveVBL                  ; none: stop the task
        BSR.W     SndHoldLevel                  ; stay at the last level
        RTS
FreeFormVBL.request:
        MOVEA.L   D0,A0
        MOVE.L    ioActCount(A0),D0
        CMP.L     ioReqCount(A0),D0
        BLT.S     FreeFormVBL.play
        BSR.W     DoneVBL                       ; no data: complete the request
        BRA.S     FreeFormVBL                   ; look at the next one
FreeFormVBL.play:
        MOVE.L    dCtlPosition(A1),D3           ; the part of the position after the point
        MOVE.W    #1,SoundVBL+vblCount          ; the next call is at the next tick
        MOVE.L    A4,-(SP)
        MOVEA.L   ioBuffer(A0),A1
        ADDQ.W    #2,A1                         ; go around the mode
        MOVE.L    (A1)+,D1                      ; D1 = count, the step for each sample
        MOVEA.L   A1,A3
        ADDA.L    ioReqCount(A0),A3             ; A3 = the end of the waveform, 6 bytes too far
        ADDA.L    D0,A1                         ; A1 = the next byte
        MOVEA.L   SoundBase,A2
        ADDA.W    #32*2,A2                      ; A2 = sample 32: this loop is the fastest (see FourToneVBL)
        LEA       338*2(A2),A4                  ; A4 = the end of the sound buffer
        CLR.W     -(SP)                         ; flag: 0 = the first part
        MOVE.W    #338-1,D2
FreeFormVBL.part:
        MOVEQ     #0,D0                         ; D0 counts the bytes that we use
        ; The loop for one sample. The sum has the full bytes in its high word. They go to the
        ; pointer, and only the low word stays for the next sample.
FreeFormVBL.sample:
        MOVE.B    (A1),(A2)
        ADDQ.W    #2,A2
        ADD.L     D1,D3                         ; add the step
        SWAP      D3
        ADDA.W    D3,A1                         ; move the pointer
        ADD.W     D3,D0
        CLR.W     D3
        SWAP      D3
        CMPA.L    A1,A3                         ; is this the end of the waveform?
        DBLE      D2,FreeFormVBL.sample         ; if it is, D2 does not count this sample
        ADD.L     D0,ioActCount(A0)
        TST.W     (SP)+                         ; which part?
        BEQ.S     FreeFormVBL.firstPart         ; the first
        TST.W     D2                            ; did the waveform end in this part?
        BMI.S     FreeFormVBL.frameDone         ; no
        ; The waveform is at its end. Fill the rest of the frame with 0. D2 is the number of these
        ; samples, but DBF does one more. The last 0 thus goes to sample 32, the first sample of
        ; this frame. If the waveform ends at sample 369, the first 0 goes to the word after the
        ; sound buffer, and sample 32 does not change.
FreeFormVBL.fillRest:
        MOVEQ     #0,D0
FreeFormVBL.fill:
        MOVE.B    D0,(A2)
        ADDQ.W    #2,A2
        CMPA.L    A2,A4
        BGT.S     FreeFormVBL.nextFill          ; not at the end of the sound buffer
        MOVEA.L   SoundBase,A2                  ; continue at its start
FreeFormVBL.nextFill:
        DBF       D2,FreeFormVBL.fill
FreeFormVBL.frameDone:
        MOVEA.L   SoundDCE,A1
        MOVE.L    D3,dCtlPosition(A1)
        MOVE.B    -2(A2),SoundLevel             ; here A2 is the pointer into the sound buffer, thus this is correct
        MOVEA.L   (SP)+,A4
        MOVE.L    ioActCount(A0),D0
        CMP.L     ioReqCount(A0),D0
        BLT.S     FreeFormVBL.done              ; there is more to play
        BSR.W     GoToIODone                    ; complete the request. The task stays in the queue
FreeFormVBL.done:
        RTS
        ; The end of the first part. If the waveform is at its end, the 32 samples at the start of
        ; the buffer also get 0.
FreeFormVBL.firstPart:
        TST.W     D2
        BMI.S     FreeFormVBL.second            ; there is more to play
        ADDI.W    #32,D2
        BRA.S     FreeFormVBL.fillRest
FreeFormVBL.second:
        MOVE.W    #1,-(SP)                      ; flag: 1 = the second part
        MOVEA.L   SoundBase,A2
        MOVEQ     #32-1,D2                      ; the samples 0 to 31
        BRA.S     FreeFormVBL.part
