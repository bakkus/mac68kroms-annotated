; InitSCSI.s
; Clears the control registers of the SCSI chip
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitSCSI
;
; Clears the control registers of the SCSI chip. After this the chip does not drive the SCSI signals
; and interrupts only after a reset of the SCSI bus. In the Portable, WAKEUP calls it too, because
; the chip loses its state in sleep.
;
; Out:   none
; Uses:  A0
;---------------------------------------------------------------------------------------------------
InitSCSI:
        LEA       SCSIWr,A0
        CLR.B     sICR(A0)                      ; drive no signal
        CLR.B     sMR(A0)                       ; no DMA, no arbitration
        CLR.B     sTCR(A0)                      ; no SCSI phase
        CLR.B     sSER(A0)                      ; ignore all SCSI addresses
        RTS
