; SelectDevice.s
; Makes a drive the startup drive
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SelectDevice
;
; Makes a drive the startup drive. It puts the numbers of the drive and of its driver into the
; parameter block and into low memory. If the search rejects the drive after this, the next drive
; replaces them.
;
; In:    A2.L  the drive
;        A6.L  as in BootMe
; Out:   A0.L  the parameter block
;        BootDrive, BtDskRfn
; Uses:  D0, A0
; Apple: OS/StartMgr/StartSearch.a:827-837
;---------------------------------------------------------------------------------------------------
SelectDevice:
        LEA       MyIOPBA6(A6),A0
        MOVE.W    dQRefNum(A2),D0
        MOVE.W    D0,ioRefNum(A0)
        MOVE.W    D0,BtDskRfn
        MOVE.W    dQDrive(A2),D0
        MOVE.W    D0,ioDrvNum(A0)
        MOVE.W    D0,BootDrive
        RTS
