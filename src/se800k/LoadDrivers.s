; LoadDrivers.s
; Loads the drivers of all SCSI disks
; $000D86-$000D9A
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; LoadDrivers                                                                               $000D86
;
; Loads the drivers of all SCSI disks. If the user holds down Command, Shift, Option and Delete, it
; ignores the internal disk (ID 0). The user can thus boot from a different disk when the internal
; disk is defective.
;
; Out:   D0.B  a bit for each SCSI ID, from SCSIBoots
; Uses:  D0, D1
; Apple: OS/StartMgr/StartSearch.a:598-611
;---------------------------------------------------------------------------------------------------
LoadDrivers:
        MOVEQ     #-2,D0                        ; all IDs but 0
        MOVE.W    KeyMap+6,D1
        CMPI.W    #CmdShiftOptDel,D1
        BEQ.S     LoadDrivers.GOLoadD
        MOVEQ     #-1,D0                        ; all IDs
LoadDrivers.GOLoadD:
        JSR       SCSIBoots(PC)
        RTS
