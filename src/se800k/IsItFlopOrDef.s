; IsItFlopOrDef.s
; The test for the first search, if there is a default startup disk
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; IsItFlopOrDef
;
; The test for the first search, if there is a default startup disk. It accepts this disk and all
; floppy drives. If the default disk is a floppy disk, the next searches also use this test.
;
; In:    A2.L  the drive
;        D3.W  the default drive number, or -1 for all drives of the driver
;        D4.W  the default driver
; Out:   Z     set: accept it
; Uses:  none
; Apple: OS/StartMgr/StartSearch.a:1049-1053 (the same test)
;---------------------------------------------------------------------------------------------------
IsItFlopOrDef:
        CMP.W     dQRefNum(A2),D4
        BNE.S     IsItFloppy                    ; a different driver
        CMPI.W    #-1,D3
        BEQ.S     IsItFlopOrDef.exit            ; all drives of this driver are good
        CMP.W     dQDrive(A2),D3
        BNE.S     IsItFloppy
IsItFlopOrDef.exit:
        RTS
