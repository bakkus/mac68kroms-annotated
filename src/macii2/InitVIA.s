; InitVIA.s
; Prepares VIA1 and VIA2
; $0006F2-$00073E
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitVIA                                                                                   $0006F2
;
; Prepares VIA1 and VIA2. It sets the output pins to a safe state, and disables all interrupts of
; the two chips.
;
; Out:   none
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
InitVIA:
        ; VIA1. Port A: the sound volume of older machines is 1. The ROM is not at address 0, SEL is
        ; 0, and channel A of the SCC uses the internal clock.
        MOVEA.L   #$50F00000,A0
        MOVE.B    #1,vBufA(A0)                  ; all bits 0, but bit 0
        MOVE.B    #$3F,vDIRA(A0)                ; bits 0 to 5 are outputs
        MOVE.B    #7,vBufB(A0)                  ; the clock chip is not selected: its bits are 1
        MOVE.B    #$87,vDIRB(A0)                ; bit 7 and the 3 bits of the clock chip are outputs
        MOVE.B    #$7F,vIER(A0)                 ; no interrupts
        ; VIA2. The size of the RAM is in bits 6 and 7 of port A. The code reads them and writes
        ; them back. Then it makes them outputs, so that the GLUE chip keeps the correct size.
        MOVEA.L   #$50F02000,A0
        MOVE.L    vBufA(A0),D0                  ; a read of 4 bytes. All 4 addresses select the same register. D0.B is the last byte
        ORI.B     #0,D0                         ; no effect
        MOVE.B    D0,vBufA(A0)
        MOVE.B    #$C0,vDIRA(A0)                ; bits 6 and 7 are outputs, the slot interrupts are inputs
        ; Port B: the value has the cache on (bit 0) and the power on (bit 2). But only bit 7, the
        ;         60 Hz signal, is an output now. A later routine makes a bit an output when it uses
        ;         it.
        MOVE.B    #5,vBufB(A0)
        MOVE.B    #$80,vDIRB(A0)
        MOVE.B    #$7F,vIER(A0)                 ; no interrupts
        RTS
