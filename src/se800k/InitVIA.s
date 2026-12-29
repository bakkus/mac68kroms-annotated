; InitVIA.s
; Gives the VIA its first port values and stops all its interrupts
; $00052A-$00054E
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitVIA                                                                                   $00052A
;
; Gives the VIA its first port values and stops all its interrupts. The VIA controls the sound, the
; screen buffer, the clock chip, ADB, and the line SEL of the disk drives. In an SE and an SE FDHD
; it also selects the internal drive. The routine writes each value before the direction. Thus a pin
; has the correct value when it becomes an output.
;
; Out:   none
; Uses:  A0
;---------------------------------------------------------------------------------------------------
InitVIA:
        MOVEA.L   #VBase,A0
        ; Port A, $69: sound volume 1, the usual screen buffer. In an SE and an SE FDHD, PA4 = 0
        ; selects the top internal drive. In a Classic it is 'screen on' for the driver .Screen
        ; (Screen.s). The Classic has only one internal drive.
        MOVE.B    #$69,vBufA(A0)
        MOVE.B    #$7F,vDIRA(A0)                ; only bit 7 is an input: the request from the SCC
        ; Port B, $C7: sound off, SCSI interrupt off, the clock chip not selected.
        MOVE.B    #$C7,(A0)
        MOVE.B    #$C7,vDIRB(A0)                ; the ADB pins, bits 5 to 3, are inputs
        MOVE.B    #$7F,vIER(A0)                 ; bit 7 clear: disable the 7 interrupts
        RTS
