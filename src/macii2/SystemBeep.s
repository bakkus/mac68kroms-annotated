; SystemBeep.s
; The trap _SysBeep, and the sounds of the start-up
; $005DCA-$006004
;
; This introduction is about the 2 files SystemBeep.s and QSTUFF.s.
;
; These files have 3 parts: the system beep, the sounds of the start-up, and the traps for queues.
;
; THE SYSTEM BEEP. _SysBeep plays an 'snd ' resource with the Sound Manager (CallPascal.s). The
; parameter RAM has the ID of the resource. If it does not play, the trap plays 'snd ' 1. The ROM
; has this sound (_snd_1_Brass_Horn.s), but its synthesizer, 'snth' 5, is not in the ROM. The menu
; bar flashes if no sound plays, if the volume is 0, or if the driver .Sound plays a sound. If the
; interrupt level is not 0, the trap has no effect.
;
; THE SOUNDS OF THE START-UP. BootBeep plays the start-up sound. The self-test plays ERRORBEEP1 to
; ErrorBeep3 for its errors, and ERRORBEEP4 when its serial Test Manager starts. A program can also
; start the Test Manager. All 5 sounds come from PlayChipBeep, which writes directly to the sound
; chip. PlayChipBeep operates without the Sound Manager and without interrupts. It uses no RAM: the
; return address is in A6, and the wave is in the chip. Thus a sound is possible with bad RAM.
; Each sound has a record with its volume, its times and its voices.
;
; The chip has 4 buffers of 512 bytes, one for each voice. All 4 get the same wave. Each voice goes
; through its buffer with a different step, and thus has a different frequency. While the chip
; plays, the processor changes each sample to the mean of it and the sample before. Thus the wave
; becomes flat, and the sound becomes softer. If chipVersion is 0, the volume and control bits of
; the chip are different, and the wave is smaller.
;
; QUEUES. _Enqueue and _Dequeue are the traps for the queues of the OS. The file system, the events,
; the VBL tasks and the deferred tasks use them. A queue header has the flags in a word, then qHead
; at 2 and qTail at 6. The first long of an element is qLink, the address of the next one. These
; routines keep out all interrupts while they change a queue. InitQueue is in QSTUFF.s.

;---------------------------------------------------------------------------------------------------
; SystemBeep                                                                                $005DCA
;
; The trap _SysBeep. Plays the 'snd ' resource that the user selected in the Control Panel:
; parameter RAM has its ID at $7C. If that resource does not play, the routine plays 'snd ' 1. If
; the volume is 0, the driver .Sound plays a sound, or no sound plays, the menu bar flashes. The
; routine does nothing if the interrupt level is not 0, because the sound and the wait need
; interrupts. If WWExist is not 0, there is no flash. The routine does not read the duration.
;
; In:    4(SP).W  duration, not used
; Out:   none
; Uses:  A0
; Apple: Patches/SysBeepPatch.a:83-156 (a later form for older ROMs, which also tests a flag and the
;        clock chip)
; Doc:   Inside Macintosh V, The Sound Manager ('snd ' resources 1 to 4 are the system beeps)
;---------------------------------------------------------------------------------------------------
SystemBeep:
        MOVEM.L   D0-D7/A1-A6,-(SP)
        MOVE.W    SR,D0
        ANDI.W    #$700,D0                      ; interrupt level
        BNE.S     SystemBeep.done
        TST.B     SoundActive                   ; does the Sound Driver play a sound?
        BNE.S     SystemBeep.flash              ; yes: no beep
        TST.B     SdVolume
        BNE.S     SystemBeep.makeSound          ; volume above 0: beep
SystemBeep.flash:
        TST.B     WWExist                       ; 0 = the Window Manager is ready
        BNE.S     SystemBeep.done               ; not ready, thus no menu bar: do nothing
        CLR.L     -(SP)                         ; 2 arguments, one for each _FlashMenuBar: 0 = all of the menu bar
        _FlashMenuBar
        SUBA.L    A0,A0                         ; a wait of 8 ticks
        ADDQ.W    #8,A0
        _Delay
        _FlashMenuBar                           ; back to normal, with the second 0
        BRA.S     SystemBeep.done
SystemBeep.makeSound:
        CLR.W     -(SP)                         ; space for the ID
        MOVEA.L   SP,A0
        MOVE.L    #$2007C,D0                    ; 2 bytes at $7C
        _ReadXPRam
        MOVE.W    (SP),D0
SystemBeep.getsound:
        CLR.L     -(SP)                         ; the result of _RGetResource
        MOVE.L    #soundListRsrc,-(SP)
        MOVE.W    D0,-(SP)                      ; the ID. A second copy of it stays on the stack
        MOVE.B    ResLoad,D4
        MOVE.B    #1,ResLoad                    ; load the data also if the program set ResLoad to FALSE
        _RGetResource
        MOVE.B    D4,ResLoad
        MOVEA.L   (SP)+,A0
        CLR.W     -(SP)                         ; the result of _SndPlay
        CLR.L     -(SP)                         ; chan = NIL: a new channel, and wait for the end
        MOVE.L    A0,-(SP)                      ; an empty handle gives resProblem
        CLR.W     -(SP)                         ; async = FALSE
        _SndPlay
        MOVE.W    (SP)+,D0
        MOVE.W    (SP)+,D1                      ; the ID that we tried
        TST.W     D0
        BEQ.S     SystemBeep.done               ; it played
        CMPI.W    #1,D1
        BEQ.S     SystemBeep.flash              ; 'snd ' 1 also does not play
        MOVE.W    #1,D0                         ; try 'snd ' 1
        MOVE.W    D0,-(SP)
        BRA.S     SystemBeep.getsound
SystemBeep.done:
        MOVEM.L   (SP)+,D0-D7/A1-A6
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDQ.W    #2,SP                         ; remove the duration
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; BootBeep                                                                                  $005E4A
;
; Plays the start-up sound: a chord of 4 voices that start one after the other and become softer.
;
; In:    A3.L  base address of the sound chip
; Out:   none
; Uses:  D0-D7, A0-A2, A4, A5
;---------------------------------------------------------------------------------------------------
BootBeep:
        MOVE.L    A6,D6                         ; PlayChipBeep has its return address in A6
        LEA       BootBeepData(PC),A4
        LEA       BootBeep.back(PC),A6
        BRA.S     PlayChipBeep
BootBeep.back:
        MOVEA.L   D6,A6
        RTS

;---------------------------------------------------------------------------------------------------
; ERRORBEEP1                                                                                $005E5A
;
; Plays the first sound of the start-up test for an error: 4 voices, each 1 sample after the one
; before. The caller jumps here, with the return address in A6 and not on the stack.
;
; In:    A3.L  base address of the sound chip
;        A6.L  return address
; Out:   none
; Uses:  D0-D5, D7, A0-A2, A4, A5
;---------------------------------------------------------------------------------------------------
ERRORBEEP1:
        LEA       ErrorBeep1Data(PC),A4
        BRA.S     PlayChipBeep

;---------------------------------------------------------------------------------------------------
; ERRORBEEP2                                                                                $005E60
;
; Plays the second sound for an error: one voice.
;
; In:    A3.L  base address of the sound chip
;        A6.L  return address
; Out:   none
; Uses:  D0-D5, D7, A0-A2, A4, A5
;---------------------------------------------------------------------------------------------------
ERRORBEEP2:
        LEA       ErrorBeep2Data(PC),A4
        BRA.S     PlayChipBeep

;---------------------------------------------------------------------------------------------------
; ErrorBeep3                                                                                $005E66
;
; Plays the third sound for an error: 2 voices that start one after the other.
;
; In:    A3.L  base address of the sound chip
;        A6.L  return address
; Out:   none
; Uses:  D0-D5, D7, A0-A2, A4, A5
;---------------------------------------------------------------------------------------------------
ErrorBeep3:
        LEA       ErrorBeep3Data(PC),A4
        BRA.S     PlayChipBeep

;---------------------------------------------------------------------------------------------------
; ERRORBEEP4                                                                                $005E6C
;
; Plays the sound for the start of the serial Test Manager: 4 voices that start one after the other.
; The Test Manager starts after an error, or when a program calls _TestManager.
; PlayChipBeep has the code for all 5 sounds. It writes the same wave into the 4 buffers of the
; sound chip, and the chip plays it with a different step for each voice. While the chip plays, the
; processor makes each sample the mean of two adjacent samples. Thus the wave becomes flat, as the
; sound of a string does.
;
; In:    A3.L  base address of the sound chip
;        A6.L  return address
; Out:   none
; Uses:  D0-D5, D7, A0-A2, A4, A5
; Doc:   Guide to the Macintosh Family Hardware, chapter 13, ASC sound modes (4 buffers, step)
;---------------------------------------------------------------------------------------------------
ERRORBEEP4:
        LEA       ERRORBEEP4.chord(PC),A4
PlayChipBeep:
        ; Set up the sound chip. The record at A4 starts with two volumes: the high byte is for
        ; version 0 of the chip, the low byte for the others.
        CLR.B     chipMode(A3)                  ; off
        CLR.B     chipClock(A3)                 ; 22,255 samples each second
        MOVE.W    (A4)+,D0                      ; the volumes, 0 to 7
        LSL.W     #2,D0                         ; the low byte is in its place: bits 4-2
        TST.B     chipVersion(A3)
        BNE.S     ERRORBEEP4.setVolume
        LSR.W     #5,D0                         ; version 0: the high byte goes to bits 7-5
ERRORBEEP4.setVolume:
        MOVE.B    D0,chipVolume(A3)
        MOVE.B    #1,D0
        TST.B     chipVersion(A3)
        BNE.S     ERRORBEEP4.setControl
        CLR.B     D0
ERRORBEEP4.setControl:
        MOVE.B    D0,chipControl(A3)            ; one channel: 0 for version 0, 1 for the others
        LEA       chipPhase(A3),A0              ; all phases and steps = 0: no voice moves
        CLR.L     (A0)+
        CLR.L     (A0)+
        CLR.L     (A0)+
        CLR.L     (A0)+
        CLR.L     (A0)+
        CLR.L     (A0)+
        CLR.L     (A0)+
        CLR.L     (A0)+
        ; The ampCmd of System 4.2 writes an amplitude register only if the version of the chip is
        ; not 0. For version 0 it makes a new wave.
        MOVE.L    #-$1010102,(A0)+              ; +$830 to +$833: the amplitude of the 4 voices, 1 byte each. +$834 to +$837: a second set, which the ampCmd of System 4.2 does not change
        MOVE.L    #-$1010102,(A0)+
        MOVE.L    #$40,(A3)                     ; the fill loop below writes over these
        MOVE.L    #$40,$200(A3)
        MOVE.L    #$40,$400(A3)
        MOVE.L    #$40,$600(A3)
        MOVE.B    #chipModeWave,chipMode(A3)    ; 4 voices
        CLR.B     chipFifoCtl(A3)               ; bit 7 = 0: no command to the queue of samples
        ; Fill the 4 buffers with the wave. D3 has 4 levels, from the low byte up, for 64 samples
        ; each. 2 periods of 256 samples fill a buffer.
        MOVE.L    #$C001FF40,D3
        TST.B     chipVersion(A3)
        BNE.S     ERRORBEEP4.fill
        MOVE.L    #$30013F10,D3                 ; a wave with smaller levels for version 0
ERRORBEEP4.fill:
        MOVEA.L   A3,A0
        MOVEQ     #1,D0
ERRORBEEP4.period:
        MOVE.L    D3,D1
ERRORBEEP4.level:
        MOVEQ     #$3F,D2                       ; 64 samples
ERRORBEEP4.sample:
        MOVE.B    D1,$600(A0)
        MOVE.B    D1,$400(A0)
        MOVE.B    D1,$200(A0)
        MOVE.B    D1,(A0)+
        DBF       D2,ERRORBEEP4.sample
        LSR.L     #8,D1                         ; the next level
        BNE.S     ERRORBEEP4.level              ; until all 4 levels are out
        DBF       D0,ERRORBEEP4.period
        ; Play. The record goes on: the wait between two samples, the samples between two voices
        ; less 1, the number of samples, and the number of voices.
        MOVEM.L   (A4)+,D0-D2
        MOVE.W    (A4)+,D3                      ; number of voices
        MOVEQ     #0,D5                         ; the first voice starts now
        LEA       chipStep(A3),A5
        MOVEA.L   A3,A0
        LEA       512(A3),A1                    ; the end of the first buffer
        BRA.S     ERRORBEEP4.voice
ERRORBEEP4.smooth:
        MOVE.B    (A0),D7
        MOVEA.L   A0,A2
        ADDQ.W    #1,A0
        CMPA.L    A0,A1                         ; not at the end of the buffer
        BHI.S     ERRORBEEP4.mean
        MOVEA.L   A3,A0                         ; back to its start
ERRORBEEP4.mean:
        ADD.B     (A0),D7
        ROXR.B    #1,D7                         ; (this sample + next sample) / 2, with the carry as bit 8
        MOVE.B    D7,$600(A0)                   ; the same value for all 4 voices
        MOVE.B    D7,$400(A0)
        MOVE.B    D7,$200(A0)
        MOVE.B    D7,(A0)
        MOVE.W    D0,D4                         ; the wait sets how fast the sound becomes flat
ERRORBEEP4.wait:
        SUBQ.W    #1,D4
        BPL.S     ERRORBEEP4.wait
ERRORBEEP4.voice:
        TST.W     D3
        BEQ.S     ERRORBEEP4.nextSample         ; all voices play
        DBF       D5,ERRORBEEP4.nextSample      ; not yet time for the next voice
        MOVE.W    D1,D5
        MOVE.L    (A4)+,(A5)+                   ; a step above 0 starts the voice
        ADDQ.L    #4,A5
        SUBQ.W    #1,D3
ERRORBEEP4.nextSample:
        DBF       D2,ERRORBEEP4.smooth          ; until the last sample
        ; Stop the 4 voices and the chip.
        LEA       chipStep(A3),A0
        CLR.L     (A0)+
        ADDQ.L    #4,A0
        CLR.L     (A0)+
        ADDQ.L    #4,A0
        CLR.L     (A0)+
        ADDQ.L    #4,A0
        CLR.L     (A0)+
        CLR.B     chipMode(A3)
        JMP       (A6)                          ; back to the caller
BootBeepData:
          DC.B   2,4                            ; volume for version 0 of the chip, and for the others
          DC.L   35                             ; wait after each sample
          DC.L   300                            ; samples between the starts of two voices
          DC.L   30000                          ; number of samples
          DC.W   4                              ; voices
          DC.L   $18000                         ; steps in the buffer, with 15 bits after the point: 3
          DC.L   $20000                         ; 4
          DC.L   $18179                         ; 3.01, almost the first voice again
          DC.L   $30000                         ; 6
ErrorBeep1Data:
          DC.B   6,7                            ; volumes
          DC.L   100                            ; wait after each sample
          DC.L   0                              ; each voice starts 1 sample after the one before
          DC.L   5000                           ; number of samples
          DC.W   4                              ; voices
          DC.L   $C09C                          ; steps: 1.5
          DC.L   $E0B6                          ; 1.76
          DC.L   $120EA                         ; 2.26
          DC.L   $182B1                         ; 3.02
ErrorBeep2Data:
          DC.B   5,6                            ; volumes
          DC.L   100                            ; wait after each sample
          DC.L   3000                           ; samples between two voices
          DC.L   20000                          ; number of samples
          DC.W   1                              ; voices
          DC.L   $30272                         ; step: 6.02
ErrorBeep3Data:
          DC.B   5,6                            ; volumes
          DC.L   100                            ; wait after each sample
          DC.L   3000                           ; samples between two voices
          DC.L   20000                          ; number of samples
          DC.W   2                              ; voices
          DC.L   $30272                         ; steps: 6.02
          DC.L   $48524                         ; 9.04
ERRORBEEP4.chord:
        DC.B   6,7                              ; volumes
          DC.L   110                            ; wait after each sample
          DC.L   3000                           ; samples between two voices
          DC.L   25000                          ; number of samples
          DC.W   4                              ; voices
          DC.L   $143EF                         ; steps: 2.53
          DC.L   $194EB                         ; 3.16
          DC.L   $1E5E7                         ; 3.8
          DC.L   $28957                         ; 5.07
