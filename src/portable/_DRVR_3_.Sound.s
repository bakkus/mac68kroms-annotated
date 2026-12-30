; _DRVR_3_.Sound.s
; DRVR 3: the sound driver .Sound
; $02FCFC-$030258
;
; This driver plays the sounds that a program writes to it. InitIOMgr opens it at the start. The
; Device Manager is in IOCORE.s. The Sound Manager (CallPascal.s) is a different and newer interface
; for sound. It does not use this driver, and the driver does not use it.
;
; _SysBeep (SystemBeep.s) uses the Sound Manager, but it reads 2 variables of the driver. If
; SoundActive is not 0, the VBL task of the driver is in the queue. The menu bar then flashes, and
; there is no beep. The same occurs if SdVolume is 0.
;
; THE HARDWARE. In the older machines, the video hardware reads the sound from a buffer in RAM. This
; machine has the sound chip of the Mac II, with its address in ASCBase. The chip has 4 buffers of
; 512 bytes, and its registers start at $800. The driver uses 2 modes of the chip, which chipMode
; selects:
;
;     chipModeFifo   The driver writes all samples to the first address of the chip. The chip plays
;                    them in this order, 22,255 samples each second. This is 370 for each tick.
;     chipModeWave   The chip plays the waves in its buffers again and again, without the processor.
;                    chipStep has the speed of each voice.
;
; The register chipVolume has the volume. If chipVersion is 0, the volume and control bits are
; different, and the square wave has one half of the amplitude. The task of a sound comes from the
; 60 Hz interrupt, and the driver uses no timer of the VIA. The chip has an interrupt of level 2,
; with the SCC. SoundChipInt is its handler, and it only clears the interrupt.
;
; The driver does not switch the power of the sound circuit. Each access to the chip switches it on
; (Developer Note of the Macintosh Portable, 4.4). SNDWATCH in POWERMNGR.s switches it off after 10
; seconds or more without an access.
;
; THE CALLS. Open sets the volume from the copy of the parameter RAM. Status has no effect. Control
; 1 (KillIO) and close set the chip to off and stop the VBL task of the sound. Control 2 sets the
; volume. Control 3 and above write a square wave with a new amplitude into the buffers of the chip.
; The write call starts a sound (SoundPrime). The first word of its buffer selects one of the 3
; synthesizers:
;
;     negative   square wave, chipModeWave. Then 3 words for each tone: the count, the
;                amplitude, and the duration in ticks. The sound ends at a duration of 0, or
;                at the end of the buffer
;     0          free form, chipModeFifo. Then a long with the step for each sample, 1.0 =
;                $10000, and then the samples
;     positive   4 tones, chipModeFifo. Then the address of a record: a word with the duration
;                in ticks, 4 pairs of rate and phase, and 4 addresses of waveforms of 256 bytes
;
; THE SQUARE WAVE. The count of a tone is that for timer 1 of the VIA, which makes the wave in the
; SE. The timer has a clock of 783,360 Hz, and the level of the sound changes at the end of each
; count. From this count, the driver calculates the step that gives the same frequency. The buffers
; of voices 1 and 3 have one period of the wave. The steps of voices 2 and 4 are 0.
;
; The 4 tones do not use the 4 voices of the chip. For each sample, the driver adds one byte of each
; waveform and divides the sum by 4. It gives the result to the chip.
;
; HOW A SOUND CONTINUES. SoundPrime starts the sound and returns. The request stays at the head of
; the queue. SoundVBL in low memory is the VBL task for all sounds, and SoundDCE has the DCE for it.
; SndInstallVBL puts one of 3 routines into the task:
;
;     SquareWaveVBL   It operates at the end of each tone and starts the next one.
;     FreeFormVBL     At each tick, it writes the next 370 samples to the chip, or less at the end.
;     FourToneVBL     At each tick, it calculates 370 samples and writes them to the chip.
;
; The last 2 routines do not examine if the chip has space for the samples.
;
; At the end of a square wave or of the 4 tones, the driver sets the chip to off and removes the
; task. Then it goes to IODone, which starts the next Write in the queue. The free form is
; different: when its samples are complete, the chip stays on and the task stays in the queue. Thus
; a sound of samples that comes next can follow without a break. If no request is there at the next
; tick, FreeFormVBL sets the chip to off and removes the task.
;
; PROGRAMS WITHOUT THE DRIVER. A program for the older machines can write its samples to the address
; in SoundBase. A 0 in bit 7 (vSndEnb) of port B of the VIA then starts the sound. Thus SoundOpen
; puts the address of the chip into SoundBase. It also installs a second VBL task, WatchSoundLine,
; which looks at the bit each 61 ticks. When the bit changes to 0, the task prepares the chip for
; samples, if it is not in chipModeFifo. When it changes to 1, the task sets the chip to off, also
; during a sound of the driver. This task stays in the queue after a close. If SoundBase is 0 or
; there is no memory for the task, SoundOpen does none of these steps, and it does not install
; SoundChipInt.
;
; FAULTS. SoundOpen, SoundControl, SndInstallVBL, SquareWaveVBL and FreeFormVBL have faults.

        DC.L      $C000055C,$0000008C
SoundDRVR:
        DC.W      $4E00                         ; drvrFlags: lock in memory, and accept Status, Control and Write calls
        DC.W      0,0,0                         ; no drvrDelay, no events, no menu
        DC.W      SoundOpen-SoundDRVR
        DC.W      SoundPrime-SoundDRVR
        DC.W      SoundControl-SoundDRVR
        DC.W      SoundStatus-SoundDRVR
        DC.W      SoundClose-SoundDRVR
        DC.B      6,'.Sound'
        DC.B      ' '

;---------------------------------------------------------------------------------------------------
; SoundOpen                                                                                 $02FD1E
;
; The Open routine of the sound driver. It sets the volume from the parameter RAM, and installs a
; task for programs that use the sound hardware of the older machines directly.
;
; The driver has 3 synthesizers: square wave, 4 tones, and free form. A Write call starts a sound,
; and the first word of its buffer selects the synthesizer. The Portable has no sound buffer in RAM.
; The driver gives the sound to the sound chip, in 2 ways. For the square wave, the chip plays the
; waves in its 4 buffers (chipModeWave). For the other two, the driver calculates 370 samples at
; each tick. It writes them one after the other to the same address, and the chip plays them in this
; order (chipModeFifo).
;
; A program for an older machine writes its samples to the address in SoundBase, and sets bit 7 of
; port B of the VIA to 0. Thus the driver puts the address of the sound chip into SoundBase, and
; WatchSoundLine looks at the bit.
;
; The names of the registers in ours.inc come from this driver and from Apple's test of the chip.
; That test has a table with the names in the order of the register numbers
; (USTNonCritTsts.a:1871-1889).
;
; Name:  ours
; In:    A1.L  device control entry (DCE)
; Out:   D0.L  0
;        SoundDCE  the DCE, for the VBL tasks
;        SoundBase  the sound chip. It does not change if it was 0, or if there is no memory for the
;                   task
; Uses:  D0, A0, A1
;---------------------------------------------------------------------------------------------------
SoundOpen:
        MOVE.L    A1,SoundDCE
        MOVE.B    SPVolCtl,D0                   ; the copy of the parameter RAM
        BSR.W     SndSetVolume
        CLR.B     SoundActive                   ; the VBL task is not in the queue
        TST.L     SoundBase
        BEQ.S     SoundGood                     ; no buffer: there is nothing to replace
        MOVEQ     #sndLineTaskSize,D0
        _NewPtrSys
        TST.W     D0
        BNE.S     SoundGood                     ; no memory
        CLR.L     (A0)
        MOVE.W    #vType,vblType(A0)
        LEA       WatchSoundLine(PC),A1
        MOVE.L    A1,vblAddr(A0)
        MOVE.W    #61,vblCount(A0)              ; one call in 61 ticks, approximately 1 second
        MOVE.W    #9,vblPhase(A0)               ; in the ticks where Ticks MOD 61 = 9. Tasks with the same count can thus use other ticks
        MOVEA.L   VIA,A1
        BSET      #vSndEnb,vBufB(A1)            ; 1 = sound off on the older machines
        ; A fault: this word has $80 in its low byte, but WatchSoundLine reads the high byte. The
        ;          first call of the task thus sees a change to 1 if the bit is 1, and switches the
        ;          chip off one time.
        MOVE.W    #$80,sndLineState(A0)
        _VInstall
        MOVEA.L   ASCBase,A0
        MOVE.L    A0,SoundBase                  ; the chip takes the place of the sound buffer
        LEA       SoundChipInt(PC),A0           ; the interrupt handler for the sound chip
        MOVE.L    A0,VIA2DT+16                  ; Lvl2SCCInt goes there if the SCC has no interrupt
SoundGood:
        MOVEQ     #0,D0                         ; also the end of SoundClose
        RTS

;---------------------------------------------------------------------------------------------------
; SoundChipInt                                                                              $02FD7C
;
; The interrupt handler for the sound chip. It only reads the register at +$804 of the chip. The
; read clears the interrupt. Apple's test of the chip has the name ascFifoInt for this register
; (USTNonCritTsts.a:1766).
;
; This block also contains the start of KillIO, which continues in SoundClose.
;
; In:    SoundBase  the sound chip
; Out:   none
; Uses:  A0
; Name:  ours
;---------------------------------------------------------------------------------------------------
SoundChipInt:
        MOVEA.L   SoundBase,A0
        TST.B     $804(A0)
        RTS
SoundKill:
        ; KillIO, from SoundControl. The other steps are the same as in SoundClose.
        CLR.W     CurPitch

;---------------------------------------------------------------------------------------------------
; SoundClose                                                                                $02FD8A
;
; The Close routine of the sound driver, and the second part of KillIO. It switches the chip off and
; stops the task of the sound. The task WatchSoundLine continues.
;
; KillIO does not complete the request here. The Device Manager does that after the return.
;
; Name:  ours
; In:    none
; Out:   D0.L  0
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
SoundClose:
        MOVEA.L   ASCBase,A0
        CLR.B     chipMode(A0)                  ; off
        BSR.S     SndRemoveVBL                  ; stop the VBL task
        BRA.S     SoundGood

;---------------------------------------------------------------------------------------------------
; SndRemoveVBL                                                                              $02FD96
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
; SndFillBuffer                                                                             $02FDA8
;
; Makes a square wave in the sound chip: one period, in the buffers of voices 1 and 3. The first
; half has the middle level plus the amplitude, and the second half has the middle level minus it.
; The start of the second half gets the middle level itself.
;
; SoundControl also calls it, to change the amplitude during a square wave. It does not look at
; chipMode, thus it also writes into the chip during a sound of samples.
;
; The amplitude goes to one half, thus 255 fills the full range. If chipVersion is 0, all levels are
; one half again. BootBeep also has a lower wave for this version of the chip.
;
; Name:  ours
; In:    D0.B  the amplitude, 0 to 255
; Out:   SoundLevel  this amplitude
; Uses:  D0, D1, D3, A0, A1
;---------------------------------------------------------------------------------------------------
SndFillBuffer:
        MOVE.B    D0,SoundLevel
        MOVEA.L   ASCBase,A0
        MOVEA.L   D2,A1                         ; keep D2: it has the duration
        MOVE.B    #$80,D2                       ; D2 = the middle level
        LSR.B     #1,D0
        TST.B     chipVersion(A0)
        BNE.S     SndFillBuffer.levels
        MOVE.B    #$40,D2
        LSR.B     #1,D0                         ; 0 to 63
SndFillBuffer.levels:
        MOVE.B    D2,D1
        SUB.B     D0,D1                         ; D1 = the low level
        ADD.B     D2,D0                         ; D0 = the high level
        MOVE.W    #256-1,D3
SndFillBuffer.fill:
        MOVE.B    D1,$400+256(A0)               ; voice 3, second half
        MOVE.B    D1,256(A0)                    ; voice 1, second half
        MOVE.B    D0,$400(A0)                   ; voice 3, first half
        MOVE.B    D0,(A0)+                      ; voice 1, first half
        DBF       D3,SndFillBuffer.fill
        MOVE.B    D2,(A0)                       ; the first sample of the second half: the middle level
        MOVE.B    D2,$400(A0)
        MOVE.L    A1,D2
        RTS

;---------------------------------------------------------------------------------------------------
; SndSetVolume                                                                              $02FDEA
;
; Sets the volume of the sound chip. In the SE, 3 bits of the VIA set the volume.
;
; Name:  ours
; In:    D0.W  volume, 0 to 7 (only the 3 low bits)
; Out:   SdVolume  the volume
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
SndSetVolume:
        ANDI.W    #7,D0
        MOVE.B    D0,SdVolume
        MOVEA.L   ASCBase,A0
        LSL.B     #2,D0                         ; bits 4-2
        TST.B     chipVersion(A0)
        BNE.S     SndSetVolume.setVolume
        LSL.B     #3,D0                         ; version 0: bits 7-5
SndSetVolume.setVolume:
        MOVE.B    D0,chipVolume(A0)
        RTS

;---------------------------------------------------------------------------------------------------
; SoundControl                                                                              $02FE06
;
; The Control routine of the sound driver. Code 1 is KillIO, and code 2 sets the volume. Code 3 and
; all higher codes set the amplitude: the routine writes a square wave with this amplitude into the
; chip, also during a sound. Code 0 has no effect.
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
; Uses:  D0-D3, A0, A1, and what the completion routine changes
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
; SoundStatus                                                                               $02FE1A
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
; SoundPrime                                                                                $02FE26
;
; The Write routine of the sound driver. It starts a sound and then returns. A VBL task continues
; the sound and completes the request at its end. The first word of the buffer selects the
; synthesizer.
;
; The code below is for the square wave. The sound chip makes the wave: voices 1 and 3 go through
; their buffers, which have one period of it. The buffer of the request has 3 words for each tone:
; count, amplitude and duration. The count is that of timer 1 of the VIA in the older machines.
;
; The code clears and writes most registers of the chip one byte at a time. The cause is not known.
; The Mac II writes longs.
;
; Name:  ours
; In:    A0.L  parameter block of the Write call
; Out:   D0.L  0. The request stays in the queue, but not if the first tone has the duration 0
; Uses:  D0-D3, A0, A1, and what the completion routine changes
; Doc:   SpInside Macintosh, Sound Driver, "Sound Driver Synthesizers", for the buffers
;---------------------------------------------------------------------------------------------------
SoundPrime:
        MOVEA.L   ioBuffer(A0),A1
        TST.W     (A1)+                         ; the mode
        BEQ.W     FreeFormSetup                 ; 0 = ffMode, free form
        BPL.W     FourToneStart                 ; 1 = ftMode, 4 tones
        MOVE.L    A0,-(SP)                      ; keep the request: SWNextTone needs it
        ; Set up the chip for the square wave. A0 = its registers.
        MOVEA.L   ASCBase,A0
        LEA       chipVersion(A0),A0
        CLR.B     chipClock-chipVersion(A0)
        TST.B     (A0)
        BNE.S     SoundPrime.newChip
        MOVE.B    #2,chipControl-chipVersion(A0) ; 2 channels, with 2 voices for each
        BRA.S     SoundPrime.clear
SoundPrime.newChip:
        MOVE.B    #3,chipControl-chipVersion(A0)
        ; All phases and steps = 0: no voice moves. These are 32 bytes, from chipPhase on.
SoundPrime.clear:
        MOVEM.L   D0/A0,-(SP)
        ADDA.W    #chipPhase-chipVersion,A0
        MOVE.W    #32-1,D0
SoundPrime.clearByte:
        CLR.B     (A0)+
        DBF       D0,SoundPrime.clearByte
        MOVEM.L   (SP)+,D0/A0
        ; The amplitude of each voice, 1 byte: $FE for the voices 1 and 3, 0 for 2 and 4. The next 4
        ; bytes get the same values. BootBeep writes $FE to all 8, and their function is not
        ; certain.
        MOVE.B    #$FE,$30(A0)
        CLR.B     $31(A0)
        MOVE.B    #$FE,$32(A0)
        CLR.B     $33(A0)
        MOVE.B    #$FE,$34(A0)
        CLR.B     $35(A0)
        MOVE.B    #$FE,$36(A0)
        CLR.B     $37(A0)
        CLR.B     chipOneShot-chipVersion(A0)
        CMPI.B    #chipModeWave,chipMode-chipVersion(A0)
        BEQ.S     SoundPrime.isWave
        MOVE.B    #chipModeWave,chipMode-chipVersion(A0)
SoundPrime.isWave:
        MOVEA.L   (SP)+,A0                      ; A0 = the request again
SWNextTone:
        ; Start one tone. SquareWaveVBL also comes here, for the next tone, with the request in A0.
        ; D0 = count, D1 = amplitude, D2 = duration.
        MOVEM.W   (A1)+,D0-D2                   ; A1 = the tone
        TST.W     D2
        BEQ.W     SWStop                        ; a duration of 0 is the end of the list
        MOVE.L    A0,-(SP)
        MOVE.W    D0,CurPitch
        ; The step = $11999999 / count = 17.6 * 2^24 / count. At 22,254.5 samples each second, 17.6
        ; passes for each sample are 391,680 / count periods each second, if the full buffer is
        ; 2^24. That is the frequency of the timer: 783,360 counts each second, and the level
        ; changes after each count.
        ; Thus the 512 samples use 9 bits of the step, and there are 15 bits after the point. The
        ; note synthesizer of System 4.2 uses the same scale. The Guide gives a step 24 bits.
        MOVEQ     #0,D3
        TST.W     D0
        BEQ.S     SoundPrime.setStep            ; a count of 0: no wave
        MOVE.L    #$11999999,D3                 ; 17.6 * 2^24
        DIVU.W    D0,D3                         ; good if the count is above $1199
        BVS.S     SoundPrime.long               ; the quotient has more than 16 bits
        ANDI.L    #$FFFF,D3                     ; without the remainder
        BRA.S     SoundPrime.setStep
        ; A division in 2 steps, because the 68000 divides only by a word with a result of 16 bits.
SoundPrime.long:
        SWAP      D3
        MOVE.L    D3,-(SP)
        ANDI.L    #$FFFF,D3                     ; the high word of the number
        DIVU.W    D0,D3                         ; gives the high word of the result
        MOVE.W    D3,2(SP)                      ; keep it
        MOVE.W    (SP)+,D3                      ; the remainder, and the low word of the number
        DIVU.W    D0,D3                         ; gives the low word of the result
        SWAP      D3
        MOVE.W    (SP)+,D3                      ; the high word
        SWAP      D3
SoundPrime.setStep:
        MOVEA.L   ASCBase,A0
        MOVE.B    D3,chipStep+3(A0)             ; voice 1: one byte at a time, from the low byte
        MOVE.B    D3,chipStep+16+3(A0)          ; voice 3
        ROR.L     #8,D3
        MOVE.B    D3,chipStep+2(A0)
        MOVE.B    D3,chipStep+16+2(A0)
        ROR.L     #8,D3
        MOVE.B    D3,chipStep+1(A0)
        MOVE.B    D3,chipStep+16+1(A0)
        ROR.L     #8,D3
        MOVE.B    D3,chipStep(A0)
        MOVE.B    D3,chipStep+16(A0)
        MOVE.W    D1,D0
        BSR.W     SndFillBuffer                 ; the wave with this amplitude
        MOVE.W    D2,D0                         ; the duration, in ticks
        LEA       SquareWaveVBL(PC),A1
        BSR.S     SndInstallVBL
        MOVEA.L   (SP)+,A0
        ADDQ.L    #6,ioActCount(A0)             ; 6 bytes of the buffer are complete
SoundPending:
        MOVEQ     #0,D0                         ; the request is not complete
        RTS

;---------------------------------------------------------------------------------------------------
; SndNextTick                                                                               $02FF2A
;
; Starts a VBL task of the driver at the next tick. This entry is for the synthesizers that write
; samples to the chip at each tick.
;
; Name:  ours
; In:    A1.L  the task
; Out:   SoundActive  $FF
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
SndNextTick:
        MOVEQ     #1,D0

;---------------------------------------------------------------------------------------------------
; SndInstallVBL                                                                             $02FF2C
;
; Prepares the VBL task of the driver: after D0 ticks, the interrupt routine calls A1. There is only
; one such task, SoundVBL in low memory. If it is in the queue, the routine only changes its count.
;
; There is a fault: the routine does not change vblAddr then. FreeFormVBL leaves the task in the
; queue when it completes a request. If the next request in the queue is for a square wave or 4
; tones, its task does not start. FreeFormVBL then uses the buffer of that request as samples.
;
; Name:  ours
; In:    D0.W  number of ticks
;        A1.L  the task
; Out:   SoundActive  $FF
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
SndInstallVBL:
        LEA       SoundVBL,A0
        MOVE.W    D0,vblCount(A0)
        TST.B     SoundActive
        BNE.S     SndInstallVBL.done            ; it is in the queue: only a new count
        CLR.L     (A0)
        MOVE.W    #vType,vblType(A0)
        MOVE.L    A1,vblAddr(A0)
        CLR.W     vblPhase(A0)
        _VInstall
        ST        SoundActive
SndInstallVBL.done:
        RTS

;---------------------------------------------------------------------------------------------------
; SquareWaveVBL                                                                             $02FF52
;
; The VBL task of the square wave. It operates when the duration of a tone ends, and not at each
; tick. It starts the next tone, or ends the request.
;
; Name:  ours
; In:    SoundDCE  the DCE. The first request in its queue is the sound
; Out:   none
; Uses:  D0-D3, A0, A1, and what the completion routine changes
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
        CLR.W     CurPitch                      ; the end of the square wave
        MOVEA.L   ASCBase,A0
        LEA       chipVersion(A0),A0
        ; The steps of the 4 voices = 0, one byte at a time: no voice moves.
        CLR.B     chipStep-chipVersion(A0)      ; voice 1
        CLR.B     $15(A0)
        CLR.B     $16(A0)
        CLR.B     $17(A0)
        CLR.B     chipStep+8-chipVersion(A0)    ; voice 2
        CLR.B     $1D(A0)
        CLR.B     $1E(A0)
        CLR.B     $1F(A0)
        CLR.B     chipStep+16-chipVersion(A0)   ; voice 3
        CLR.B     $25(A0)
        CLR.B     $26(A0)
        CLR.B     $27(A0)
        CLR.B     chipStep+24-chipVersion(A0)   ; voice 4
        CLR.B     $2D(A0)
        CLR.B     $2E(A0)
        CLR.B     $2F(A0)
        CLR.B     chipMode-chipVersion(A0)      ; the chip is off
        CLR.B     chipControl-chipVersion(A0)
        CLR.B     chipFifoCtl-chipVersion(A0)
        CLR.B     4(A0)                         ; the flags of the interrupt, at +$804 (ascFifoInt of Apple)

;---------------------------------------------------------------------------------------------------
; DoneVBL                                                                                   $02FFCC
;
; Ends a sound and its request: no VBL task, then IODone. It does not change the chip. SWStop and
; FourToneStop set the chip to off before this. FreeFormVBL does it after this, if no request waits.
;
; In:    none
; Out:   see GoToIODone
; Uses:  D0-D2, A0, A1, and what the completion routine changes
; Name:  Apple (the name in a patch for the Macintosh Plus, PatchPlusROM.a:1336)
;---------------------------------------------------------------------------------------------------
DoneVBL:
        BSR.W     SndRemoveVBL

;---------------------------------------------------------------------------------------------------
; GoToIODone                                                                                $02FFD0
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
        ; If the chip does not play samples at this time, prepare it for them.
        MOVEA.L   ASCBase,A1
        LEA       chipVersion(A1),A1
        CMPI.B    #chipModeFifo,chipMode-chipVersion(A1)
        BEQ.S     GoToIODone.start              ; it plays: the new sound continues without a break
        CLR.B     chipClock-chipVersion(A1)
        TST.B     (A1)
        BNE.S     GoToIODone.newChip
        CLR.B     chipControl-chipVersion(A1)   ; one channel
        BRA.S     GoToIODone.setMode
GoToIODone.newChip:
        MOVE.B    #1,chipControl-chipVersion(A1)
GoToIODone.setMode:
        MOVE.B    #$FE,$30(A1)                  ; the amplitudes, as in SoundPrime
        CLR.B     $31(A1)
        MOVE.B    #$FE,$32(A1)
        CLR.B     $33(A1)
        MOVE.B    #$FE,$34(A1)
        CLR.B     $35(A1)
        MOVE.B    #$FE,$36(A1)
        CLR.B     $37(A1)
        MOVE.B    #chipModeFifo,chipMode-chipVersion(A1)
        BSET      #7,chipFifoCtl-chipVersion(A1) ; discard the samples in the chip
        BCLR      #7,chipFifoCtl-chipVersion(A1)
GoToIODone.start:
        LEA       FourToneVBL(PC),A1
SndStartTask:
        BSR.W     SndNextTick                   ; FreeFormStart uses this also
        BRA.W     SoundPending
FourToneStop:
        MOVEA.L   ASCBase,A1                    ; the end of the sound, from FourToneVBL
        CLR.B     chipMode(A1)                  ; off
FourToneEnd:
        MOVEM.L   (SP)+,D0-A6                   ; the registers from the start of FourToneVBL
        BRA.W     DoneVBL

;---------------------------------------------------------------------------------------------------
; FourToneVBL                                                                               $03005A
;
; The VBL task of the synthesizer with 4 tones, here the voices 1 to 4. At each tick, it calculates
; 370 samples and gives them to the sound chip. The chip plays 22,255 samples each second, which is
; 370 for each tick.
;
; A sample is the sum of 4 waveform bytes, divided by 4. Each waveform has 256 bytes. Its position
; has 16 bits after the point, and its rate tells how far it moves for each sample. Only bits 16 to
; 23 of the position select the byte, thus the waveform starts again without a test.
;
; The driver does not use the 4 voices of the chip for this. All samples go to the first address of
; the chip, in their order. In the SE the hardware reads a buffer in RAM at the same time. Thus the
; SE starts in the middle of its buffer, and has a second loop for one voice. The code here needs
; neither. It does not look if the chip has space for the samples.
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
        BEQ.S     FourToneStop                  ; 0: the sound ends
        LEA       SoundVBL,A0                   ; again at the next tick
        MOVE.W    #1,vblCount(A0)
        SUBQ.W    #1,(A6)+
        ; D2, D4, D6 and A0 are the rates. D3, D5, D7 and A1 are the phases. A2 to A5 are the
        ; waveforms.
        MOVEM.L   (A6),D2-A5
        MOVEA.L   ASCBase,A6                    ; A6 = the address for all samples
        MOVE.L    #$FF0000,D1                   ; the mask for the byte position
        MOVE.W    #370,-(SP)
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
        MOVE.B    D1,(A6)                       ; to the chip
        SUBQ.W    #1,(SP)
        BNE.S     FourToneVBL.sample
        MOVE.B    D1,SoundLevel                 ; the last sample. In the SE, this has a fault
        ADDQ.W    #2,SP                         ; remove the counter
        MOVEA.L   SoundPtr,A6
        ADDQ.W    #2,A6
        MOVEM.L   D2-A1,(A6)
        MOVEM.L   (SP)+,D0-A6
        RTS
FreeFormSetup:
        ; FreeFormSetup: a Write call with mode 0. If the chip does not play samples at this time,
        ; prepare it for them, as at FourToneStart.
        MOVEA.L   ASCBase,A1
        LEA       chipVersion(A1),A1
        CMPI.B    #chipModeFifo,chipMode-chipVersion(A1)
        BEQ.S     FreeFormStart
        CLR.B     chipClock-chipVersion(A1)
        TST.B     (A1)
        BNE.S     FourToneVBL.newChip
        CLR.B     chipControl-chipVersion(A1)   ; one channel
        BRA.S     FourToneVBL.setMode
FourToneVBL.newChip:
        MOVE.B    #1,chipControl-chipVersion(A1)
FourToneVBL.setMode:
        MOVE.B    #$FE,$30(A1)                  ; the amplitudes, as in SoundPrime
        CLR.B     $31(A1)
        MOVE.B    #$FE,$32(A1)
        CLR.B     $33(A1)
        MOVE.B    #$FE,$34(A1)
        CLR.B     $35(A1)
        MOVE.B    #$FE,$36(A1)
        CLR.B     $37(A1)
        MOVE.B    #chipModeFifo,chipMode-chipVersion(A1)
        BSET      #7,chipFifoCtl-chipVersion(A1) ; discard the samples in the chip
        BCLR      #7,chipFifoCtl-chipVersion(A1)
FreeFormStart:
        ; Start the free-form sound. dCtlPosition has the part of the position after the point.
        MOVEA.L   SoundDCE,A1
        CLR.L     dCtlPosition(A1)
        LEA       FreeFormVBL(PC),A1
        BRA.W     SndStartTask

;---------------------------------------------------------------------------------------------------
; FreeFormVBL                                                                               $030148
;
; The VBL task of the free-form synthesizer. At each tick, it gives the next 370 samples to the
; sound chip. The count in the request tells how far the position moves for each sample, with 16
; bits after the point.
;
; When a request is complete, the task stays in the queue. Thus, if IODone starts the next request,
; the sound continues without a break. If there is no request at the next tick, the task switches
; the chip off and stops.
;
; The task has an error. ioReqCount is the size of the full buffer, with the 6 bytes before the
; waveform. The task uses it as the size of the waveform, and reads the 6 bytes after the buffer
; also. The second error of the SE, one sample too many at the end, is not here: the code does not
; fill the last frame.
;
; Name:  ours
; In:    SoundDCE  the DCE
; Out:   ioActCount of the request: the number of bytes until now
;        SoundLevel  the byte before the next position. With a step of 1.0, that is the last sample
; Uses:  D0-D3, A0-A3, and what the completion routine changes
;---------------------------------------------------------------------------------------------------
FreeFormVBL:
        MOVEA.L   SoundDCE,A1
        MOVE.L    dCtlQHead(A1),D0
        BNE.S     FreeFormVBL.request           ; there is a request
        MOVEA.L   ASCBase,A1
        CLR.B     chipMode(A1)                  ; no more sound: off
        BSR.W     SndRemoveVBL                  ; stop the task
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
        LEA       SoundVBL,A3                   ; again at the next tick
        MOVE.W    #1,vblCount(A3)
        MOVEA.L   ioBuffer(A0),A1
        ADDQ.W    #2,A1                         ; go around the mode
        MOVE.L    (A1)+,D1                      ; D1 = count, the step for each sample
        MOVEA.L   A1,A3
        ADDA.L    ioReqCount(A0),A3             ; A3 = the end of the waveform, 6 bytes too far
        ADDA.L    D0,A1                         ; A1 = the next byte
        MOVEA.L   ASCBase,A2                    ; A2 = the address for all samples
        MOVE.W    #370-1,D2
        MOVEQ     #0,D0                         ; D0 counts the bytes that we use
        ; The loop for one sample. The sum has the full bytes in its high word. They go to the
        ; pointer, and only the low word stays for the next sample.
FreeFormVBL.sample:
        MOVE.B    (A1),(A2)                     ; to the chip
        ADD.L     D1,D3                         ; add the step
        SWAP      D3
        ADDA.W    D3,A1                         ; move the pointer
        ADD.W     D3,D0
        CLR.W     D3
        SWAP      D3
        CMPA.L    A1,A3                         ; is this the end of the waveform?
        DBLE      D2,FreeFormVBL.sample         ; if it is, D2 does not count this sample
        ADD.L     D0,ioActCount(A0)
        MOVE.B    -1(A1),SoundLevel
        MOVEA.L   SoundDCE,A1
        MOVE.L    D3,dCtlPosition(A1)
        MOVE.L    ioActCount(A0),D0
        CMP.L     ioReqCount(A0),D0
        BLT.S     FreeFormVBL.done              ; there is more to play
        BSR.W     GoToIODone                    ; complete the request. The task stays in the queue
FreeFormVBL.done:
        RTS

;---------------------------------------------------------------------------------------------------
; WatchSoundLine                                                                            $0301D0
;
; A VBL task for programs that use the sound hardware of the older machines directly. Such a program
; sets bit 7 of port B of the VIA to 0 to switch the sound on, and to 1 to switch it off. Then it
; writes to the address in SoundBase, which is the sound chip on this machine.
;
; The task looks at the bit each 61 ticks, approximately one time in a second. If it changed to 0,
; the task prepares the chip for samples. If it changed to 1, the task switches the chip off, also
; if the driver plays a sound.
;
; Name:  ours
; In:    A0.L  the task, with sndLineState after it
; Out:   none
; Uses:  D0, D1, A0, A1
;---------------------------------------------------------------------------------------------------
WatchSoundLine:
        MOVE.W    #61,vblCount(A0)              ; the next call
        MOVEA.L   VIA,A1
        MOVE.B    vBufB(A1),D0
        ANDI.B    #$80,D0
        MOVE.B    sndLineState(A0),D1
        EOR.B     D0,D1
        BEQ.S     WatchSoundLine.done           ; no change
        MOVE.B    D0,sndLineState(A0)
        BEQ.S     WatchSoundLine.on             ; 0: sound on
        MOVEA.L   ASCBase,A1
        CLR.B     chipMode(A1)                  ; off
        RTS
WatchSoundLine.on:
        MOVEA.L   ASCBase,A0
        LEA       chipVersion(A0),A0
        CMPI.B    #chipModeFifo,chipMode-chipVersion(A0)
        BEQ.S     WatchSoundLine.done           ; the chip plays samples now
        CLR.B     chipClock-chipVersion(A0)
        TST.B     (A0)
        BNE.S     WatchSoundLine.newChip
        CLR.B     chipControl-chipVersion(A0)   ; one channel
        BRA.S     WatchSoundLine.setMode
WatchSoundLine.newChip:
        MOVE.B    #1,chipControl-chipVersion(A0)
WatchSoundLine.setMode:
        MOVE.B    #$FE,$30(A0)                  ; the amplitudes, as in SoundPrime
        CLR.B     $31(A0)
        MOVE.B    #$FE,$32(A0)
        CLR.B     $33(A0)
        MOVE.B    #$FE,$34(A0)
        CLR.B     $35(A0)
        MOVE.B    #$FE,$36(A0)
        CLR.B     $37(A0)
        MOVE.B    #chipModeFifo,chipMode-chipVersion(A0)
        BSET      #7,chipFifoCtl-chipVersion(A0) ; discard the samples in the chip
        BCLR      #7,chipFifoCtl-chipVersion(A0)
WatchSoundLine.done:
        RTS
