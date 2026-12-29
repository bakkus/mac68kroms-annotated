; InitSCSIGlobals.s
; Writes the addresses of the SCSI chip into low memory
; $000634-$00066C
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitSCSIGlobals                                                                           $000634
;
; Writes the addresses of the SCSI chip into low memory. The addresses for the data transfer are
; different on a board before revision 8.
;
; Out:   SCSIBase  the registers
;        SCSIDMA   data without a handshake
;        SCSIHsk   data with a handshake: the processor waits for each byte
; Uses:  A0
;---------------------------------------------------------------------------------------------------
InitSCSIGlobals:
        MOVE.L    #$50F10000,SCSIBase           ; first the addresses of a board before revision 8
        MOVE.L    #$50F14000,SCSIDMA
        MOVE.L    #$50F08000,SCSIHsk
        BSR.W     REV8CHK
        BNE.S     InitSCSIGlobals.done          ; it is such a board
        MOVE.L    #$50F10000,SCSIBase           ; the same address
        MOVE.L    #$50F12000,SCSIDMA
        MOVE.L    #$50F06000,SCSIHsk
InitSCSIGlobals.done:
        RTS
