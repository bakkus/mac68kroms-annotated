; SystemBeep.s
; The trap _SysBeep, and the start-up beep
; $0029B4-$002AB6
;
; This introduction is about the 2 files SystemBeep.s and QSTUFF.s.
;
; BootBeep makes the sound at the start-up. The trap _SysBeep, at the start of the file, uses it
; too. BootBeep writes to the sound buffer at SoundLow, where each sample is the high byte of a
; word. It operates without the Sound Driver, interrupts and the heap. It returns only when the
; sound is complete.
;
; Enqueue and Dequeue are the traps for the queues of the OS. The Device Manager, the VBL tasks, the
; events and the list of volumes use them. A queue header has the flags in a word, then qHead at 2
; and qTail at 6. The first long of an element is qLink, the address of the next one. InitQueue
; makes a queue header empty.

;---------------------------------------------------------------------------------------------------
; SystemBeep                                                                                $0029B4
;
; The trap _SysBeep: gets the attention of the user. If the Sound Driver plays a sound or the volume
; is 0, the menu bar flashes. If not, the speaker beeps. There is no flash before the Window Manager
; operates.
;
; In:    4(SP).W  the length of the beep, in ticks. BootBeep plays 2 ticks more
; Out:   none. The routine removes its argument from the stack
; Uses:  A0
; Name:  Apple, map. VectorTable.a:251 has SYSBEEP, the name of the trap
; Apple: Patches/SysBeepPatch.a:81-156 is a later form of the same routine
; Map:   SYSTEMBEEP
;---------------------------------------------------------------------------------------------------
SystemBeep:
        MOVEM.L   D0-D7/A1-A6,-(SP)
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
        ; A side effect: _Delay sets the interrupt mask to 0. After this path interrupts are on, also
        ; if the caller had them off. The path with the beep keeps the mask.
        _Delay
        _FlashMenuBar                           ; back to normal, with the second 0
        BRA.S     SystemBeep.done
SystemBeep.makeSound:
        MOVE.W    14*4+4(SP),D0                 ; the length, above 14 registers and the return address
        BSR.W     BootBeep
SystemBeep.done:
        MOVEM.L   (SP)+,D0-D7/A1-A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #2,SP                         ; remove the argument
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; BootBeep                                                                                  $0029EA
;
; Plays the sound at start-up and the sound of _SysBeep. It writes directly to the sound buffer,
; without the Sound Driver. The hardware plays this buffer one time for each video frame: 370
; samples, in the high byte of each word. The sound starts as a wave with steps. In each frame the
; routine makes the wave smoother, thus the sound becomes softer.
;
; The unit of the length is one video frame, which is also one tick, about 1/60 second. The sound
; stays on for 2 frames more than the length. One frame is for the first wave. The other one is
; there because the DBF of the loop starts with the length + 1. For a length of 40, the time is 42
; frames, about 0.7 seconds. The first frame is not complete, because the sound starts after the
; wait of 4 ms.
;
; In:    D0.W  the length in video frames. The start-up code uses 40
; Out:   none. The sound hardware stays on, with a silent buffer
; Uses:  D0-D3, D5, A0, A1, A4, A5
; Map:   BOOTBEEP
;---------------------------------------------------------------------------------------------------
BootBeep:
        MOVE.W    D0,D3                         ; D3 = the number of frames
        LEA       VBase,A5
        LEA       SoundLow,A0
        MOVEA.L   A0,A4                         ; A4 = the sound buffer
        ; Step 1. Wait for the start of a frame. Ticks can change only if interrupts are on. If they
        ; are off, as at start-up, the routine looks at the flag in the VIA that the vertical blank
        ; sets. If the flag is 1 from an earlier frame, this wait has no effect.
        MOVE.W    SR,D5
        ANDI.W    #$700,D5                      ; D5 = the interrupt mask
        BNE.S     BootBeep.poll1                ; interrupts are off
        MOVE.L    Ticks,D0
BootBeep.tick1:
        CMP.L     Ticks,D0
        BEQ.S     BootBeep.tick1
        BRA.S     BootBeep.frame1
BootBeep.poll1:
        MOVEQ     #-1,D0                        ; a maximum of 65536 times, thus a bad VIA does not stop the Macintosh here
BootBeep.loop1:
        BTST      #ifCA1,vIFR(A5)
        DBNE      D0,BootBeep.loop1
        MOVE.B    #1<<ifCA1,vIFR(A5)            ; clear the flag
        ; Wait 4 ms more. The purpose is not known. At start-up, the sound is off until the full
        ; wave is in the buffer, thus the wait is not necessary for the buffer. The Plus has the
        ; same wait ($0002BE).
BootBeep.frame1:
        MOVE.W    #$D00,D0
BootBeep.delay:
        DBF       D0,BootBeep.delay
        ; Step 2. Write the first wave: 19 samples each of $40, $FA, $06 and $C0, 5 times. That is
        ; 380 samples, 10 more than the buffer has. The last 10 go into the free RAM above it.
        MOVEQ     #4,D0                         ; 5 waves
BootBeep.wave:
        MOVE.L    #$C006FA40,D1                 ; 4 values, the low byte first
BootBeep.value:
        MOVEQ     #$13,D2                       ; 19 samples
BootBeep.sample:
        MOVE.B    D1,(A0)
        ADDQ.W    #2,A0                         ; the low byte of each word does not change
        SUBQ.W    #1,D2
        BNE.S     BootBeep.sample
        LSR.L     #8,D1                         ; the next value
        BNE.S     BootBeep.value                ; $C0 is the last one: then D1 is 0
        DBF       D0,BootBeep.wave
        BCLR      #vSndEnb,(A5)                 ; sound on (active low)
        ADDQ.W    #1,D3                         ; the DBF below then makes length + 1 new waves
        BRA.S     BootBeep.wait                 ; the first wave plays for one frame
        ; Step 3, for each frame: make a new wave of 74 samples from samples 73 to 148. Each new
        ; sample is the mean of 3 adjacent samples, and the middle one counts 2 times. This removes
        ; the high frequencies first.
BootBeep.smooth:
        MOVEA.L   A4,A0
        LEA       2*73(A0),A1                   ; the first sample to read
        MOVEQ     #$49,D0                       ; 74 new samples
BootBeep.mean:
        MOVE.B    (A1),D2                       ; left
        ADDQ.W    #4,A1
        MOVE.B    (A1),D1                       ; right
        ADD.W     D1,D2
        SUBQ.W    #2,A1
        MOVE.B    (A1),D1                       ; middle
        ADD.W     D1,D2
        ADD.W     D1,D2                         ; 2 times
        ADDQ.W    #3,D2                         ; add 3 to round the result up
        ASR.W     #2,D2                         ; divide by 4
        MOVE.B    D2,(A0)
        ADDQ.W    #2,A0
        DBF       D0,BootBeep.mean
        ; Fill the other 296 samples. Each is a copy of the sample 37 positions before. The buffer
        ; then has 10 waves of 37 samples, a sound of about 600 Hz. The 10 waves are equal, but in
        ; the first frame of this step, wave 1 is different from the other 9. The wave of step 2 has
        ; 76 samples, thus the sound is one octave lower in the first frame.
        MOVE.W    #296-1,D0
BootBeep.copy:
        MOVE.B    -2*37(A0),(A0)
        ADDQ.W    #2,A0
        DBF       D0,BootBeep.copy
        ; Step 4. Wait for the next frame, as in step 1.
BootBeep.wait:
        MOVEQ     #-1,D0
        TST.W     D5
        BNE.S     BootBeep.loop2                ; interrupts are off
        MOVE.L    Ticks,D0
BootBeep.tick2:
        CMP.L     Ticks,D0
        BEQ.S     BootBeep.tick2
        BRA.S     BootBeep.frame2
BootBeep.loop2:
        BTST      #ifCA1,vIFR(A5)
        DBNE      D0,BootBeep.loop2
        MOVE.B    #1<<ifCA1,vIFR(A5)            ; clear the flag
BootBeep.frame2:
        DBF       D3,BootBeep.smooth
        ; Step 5. Write the middle value $80 in all samples. This makes no sound.
        MOVEA.L   A4,A0
        MOVEQ     #-$80,D0
        MOVE.W    #370-1,D1
BootBeep.silent:
        MOVE.B    D0,(A0)
        ADDQ.W    #2,A0
        DBF       D1,BootBeep.silent
        RTS

;---------------------------------------------------------------------------------------------------
; ErrorBeep3                                                                                $002AB4
;
; The sound for an error, but the SE makes no sound. No code in this ROM calls it. Apple's map gives
; ErrorBeep1, ErrorBeep2 and ErrorBeep3 this same address.
;
; Map:   ERRORBEEP3, ERRORBEEP2 and ERRORBEEP1
; In:    A6  the return address. The code uses no stack
; Out:   none
; Uses:  none
;---------------------------------------------------------------------------------------------------
ErrorBeep3:
ERRORBEEP2:
ERRORBEEP1:
        JMP       (A6)
