; InitSCSIGlobals.s
; Puts the addresses of the SCSI chip into low memory
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitSCSIGlobals
;
; Puts the addresses of the SCSI chip into low memory. SCSIBase is for the registers. SCSIDMA and
; SCSIHsk are for the data: a read or a write there also tells the chip that it can send the next
; byte.
;
; Out:   SCSIBase, SCSIDMA, SCSIHsk
; Uses:  none
;---------------------------------------------------------------------------------------------------
InitSCSIGlobals:
        MOVE.L    #SCSIRd,SCSIBase
        MOVE.L    #SCSIRd+$200,SCSIDMA
        MOVE.L    #SCSIRd+$200,SCSIHsk              ; one address for all transfers
        RTS
