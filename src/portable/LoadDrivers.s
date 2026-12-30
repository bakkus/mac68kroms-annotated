; LoadDrivers.s
; Loads the drivers from the SCSI disks
; $00295E-$002986
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; LoadDrivers                                                                               $00295E
;
; Loads the drivers from the SCSI disks. With the keys Command, Shift, Option and Delete down, the
; internal disk gets no driver.
;
; In:    SCSIPoll  bits 0 to 2 = the SCSI ID of the internal disk
; Out:   as SCSIBoots
; Uses:  D0, D1
; Apple: OS/StartMgr/StartSearch.a:598-611
;---------------------------------------------------------------------------------------------------
LoadDrivers:
        MOVEQ     #-1,D0                        ; all SCSI IDs
        MOVE.W    KeyMap+6,D1
        CMPI.W    #CmdShiftOptDel,D1
        BNE.S     LoadDrivers.GOLoadD           ; the keys are not down
        MOVE.B    SCSIPoll,D1
        ANDI.B    #7,D1                         ; the SCSI ID of the internal disk
        MOVEQ     #-1,D0                        ; all SCSI IDs
        BCLR      D1,D0                         ; but not the internal disk
LoadDrivers.GOLoadD:
        MOVE.L    A0,-(SP)
        ; A call of SCSIBoots.
LoadDrivers.2:
        LEA       SCSIBoots-LoadDrivers.2.L,A0
        JSR       LoadDrivers.2(PC,A0.L)
        MOVEA.L   (SP)+,A0
        RTS
