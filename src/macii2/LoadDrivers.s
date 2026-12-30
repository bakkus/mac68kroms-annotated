; LoadDrivers.s
; Loads the drivers from the SCSI disks
; $0016D6-$0016F4
;
; The start of FindStartupDevice.s also tells about this file.
;
; FAULTS. LoadDrivers has a fault.

;---------------------------------------------------------------------------------------------------
; LoadDrivers                                                                               $0016D6
;
; Loads the drivers from the SCSI disks. The keys Command, Shift, Option and Delete stop this.
;
; In:    D3.L  high word: the type of the operating system, which selects the driver on each disk
; Out:   as SCSIBoots
; Uses:  D0, D1
; Apple: OS/StartMgr/StartSearch.a:598-611
;---------------------------------------------------------------------------------------------------
LoadDrivers:
        MOVEQ     #-1,D0                        ; all SCSI IDs
        MOVE.W    KeyMap+6,D1
        CMPI.W    #CmdShiftOptDel,D1
        BNE.S     LoadDrivers.GOLoadD           ; the keys are not down
        ; An error: with the keys down, only the internal disk must stay out. But the MOVEQ clears
        ;           the full mask, and the BCLR has no effect. Thus no SCSI disk gets a driver. The
        ;           source of 1994 has no such MOVEQ (StartSearch.a:598-603).
        MOVE.B    SCSIPoll,D1
        ANDI.B    #7,D1                         ; the SCSI ID of the internal disk
        MOVEQ     #0,D0
        BCLR      D1,D0
LoadDrivers.GOLoadD:
        JSR       SCSIBoots(PC)
        RTS
