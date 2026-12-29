; InitSCSI.s
; Prepares the SCSI chip: it drives no signal and starts no transfer
; $00066C-$000692
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitSCSI                                                                                  $00066C
;
; Prepares the SCSI chip: it drives no signal and starts no transfer.
;
; Out:   none
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
InitSCSI:
        MOVE.L    #$50F10000,D0                 ; the address on a board before revision 8
        BSR.W     REV8CHK
        BNE.S     InitSCSI.haveAddress
        MOVE.L    #$50F10000,D0                 ; the address on the other boards: it is the same. The test has no effect
InitSCSI.haveAddress:
        MOVEA.L   D0,A0
        CLR.B     sICR(A0)                      ; drive no signal
        CLR.B     sMR(A0)                       ; no DMA, no arbitration
        CLR.B     sTCR(A0)                      ; no SCSI phase
        CLR.B     sSER(A0)                      ; ignore all SCSI addresses
        RTS
