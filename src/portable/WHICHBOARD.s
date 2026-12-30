; WHICHBOARD.s
; Puts the type of the machine into the high word of D7
; $0005F0-$00060C
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; WHICHBOARD                                                                                $0005F0
;
; Puts the type of the machine into the high word of D7. It is 4 if this code is at an address from
; $800000 on, as in the ROM at $900000. For all other addresses it is $FF.
;
; In:    D7.W  the type of the processor
; Out:   D7.L  the type of the machine in the high word, the type of the processor in the low word
; Uses:  D1, D7, A0
; Apple: OS/StartMgr/StartInit.a:2023-2027 (there the product information has the type)
;---------------------------------------------------------------------------------------------------
WHICHBOARD:
        SWAP      D7
        CLR.W     D7
        MOVE.B    #$FF,D7                       ; not known
        LEA       WHICHBOARD.done(PC),A0        ; the address of this code
        MOVE.L    A0,D1
        BTST      #$17,D1                       ; bit 23 = 1: in the ROM
        BEQ.S     WHICHBOARD.done
        MOVE.B    #boxPortable,D7
WHICHBOARD.done:
        SWAP      D7
        RTS
