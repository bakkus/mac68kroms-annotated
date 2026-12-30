; LOADSLOTDRVRS.s
; If the default startup disk is on a card, executes the boot code of this card
; $00166C-$0016D6
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; LOADSLOTDRVRS                                                                             $00166C
;
; If the default startup disk is on a card, executes the boot code of this card. The code loads the
; driver of the disk and gives its number. Without such a code, there is no default disk. Then the
; first search accepts only floppy drives, and the later ones accept all disks.
;
; In:    D3.L  the parameters for the code: from the high byte a reserved byte, the type of the
;              operating system, the device and the partition
;        D4.W  positive = the slot (high byte) and the ID of the sResource. If it is 0 or negative,
;              the routine does nothing
; Out:   D4.W  the driver of the disk, or 0 = no default disk
; Uses:  D0, D4, A0, A1
; Apple: OS/StartMgr/StartSearch.a:471-546
;---------------------------------------------------------------------------------------------------
LOADSLOTDRVRS:
        TST.W     D4
        BLE.S     LOADSLOTDRVRS.Exit            ; not a disk on a card
        SUBA.W    #$38,SP                       ; space for a Slot Manager block (spBlock)
        MOVEA.L   SP,A0
        SUBA.W    #$18,SP                       ; space for the data for the boot code (seBlock)
        MOVEA.L   SP,A1
        MOVE.L    A1,spSExecPBlk(A0)
        MOVE.B    D4,spId(A0)
        LSR.W     #8,D4
        MOVE.B    D4,spSlot(A0)
        MOVEQ     #sFindSRsrcPtr,D0             ; the address of the sResource list
        _SlotManager
        BNE.S     LOADSLOTDRVRS.fail            ; no such card
        MOVE.B    spSlot(A0),seSlot(A1)
        MOVE.B    spId(A0),seSRsrcId(A1)
        MOVE.L    D3,D0
        MOVE.B    D0,sePartition(A1)
        LSR.L     #8,D0
        MOVE.B    D0,seDevice(A1)
        LSR.L     #8,D0
        MOVE.B    D0,seOSType(A1)
        LSR.L     #8,D0
        MOVE.B    D0,seReserved(A1)
        CLR.B     seBootState(A1)               ; sbState0: the code loads the driver of the startup disk
        MOVE.B    #sRsrcBootRec,spId(A0)
        MOVEQ     #sExec,D0                     ; copies the code to RAM and executes it
        _SlotManager
        BNE.S     LOADSLOTDRVRS.fail
        TST.W     seStatus(A1)                  ; the result of the code
        BNE.S     LOADSLOTDRVRS.fail
        MOVE.W    seRefNum(A1),D4
        BRA.S     LOADSLOTDRVRS.End
LOADSLOTDRVRS.fail:
        CLR.W     D4                            ; no default disk
LOADSLOTDRVRS.End:
        ADDA.W    #$50,SP
LOADSLOTDRVRS.Exit:
        RTS
