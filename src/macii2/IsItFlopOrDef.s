; IsItFlopOrDef.s
; The test for the first search
; $001800-$001816
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; IsItFlopOrDef                                                                             $001800
;
; The test for the first search. It accepts all drives of the default driver and all floppy drives.
;
; In:    A2.L  the drive
;        D3.W  the default drive number. The routine does not use it
;        D4.W  the default driver
; Out:   Z     set: accept it
; Uses:  none
; Apple: OS/StartMgr/StartSearch.a:1049-1053 (the same test)
;---------------------------------------------------------------------------------------------------
IsItFlopOrDef:
        CMP.W     dQRefNum(A2),D4
        BNE.S     IsItFloppy                    ; a different driver
        BRA.S     IsItFlopOrDef.exit            ; accept each drive of this driver
        ; No code comes here, because of the branch above. These lines compare the drive number too:
        ; -1 means all drives of the driver.
        CMPI.W    #-1,D3
        BEQ.S     IsItFlopOrDef.exit            ; all drives of this driver are good
        CMP.W     dQDrive(A2),D3
        BNE.S     IsItFloppy
IsItFlopOrDef.exit:
        RTS
