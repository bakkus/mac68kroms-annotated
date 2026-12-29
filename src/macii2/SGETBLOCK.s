; SGETBLOCK.s
; Copies an sBlock from the declaration ROM to a new block in RAM. An sBlock starts with its size, a
; long that counts itself
; $003CA4-$003CE8
;
; The start of SREADBYTE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SGETBLOCK                                                                                 $003CA4
;
; Copies an sBlock from the declaration ROM to a new block in RAM. An sBlock starts with its size, a
; long that counts itself. The copy does not have this long.
;
; In:    A0           the parameter block (SpBlock)
;        spSPointer   the list
;        spId         the ID of the entry
; Out:   D0           0, or an error, for example smNilsBlockErr = the sBlock has no data
;        spResult     the new block, in the current heap zone. The caller disposes of it
;        spSize       the size of the data
; Uses:  D0
; Apple: OS/SlotMgr/SlotMgr.a:447-498 (GetSlotBlock). There the block is in the system heap
; Doc:   Inside Macintosh V-446
;---------------------------------------------------------------------------------------------------
SGETBLOCK:
        MOVE.L    spSPointer(A0),-(SP)          ; sReadPBSize moves it to the data
        CLR.L     (A0)
        BSET      #fCkReserved,spFlags(A0)      ; the first byte of the size must be 0
        MOVEQ     #sReadPBSize,D0
        _SlotManager
        BNE.S     SGETBLOCK.done
        CMPI.L    #4,spSize(A0)
        BHI.S     SGETBLOCK.hasData
        MOVE.L    #smNilsBlockErr,D0            ; only the size, or less
        BRA.S     SGETBLOCK.done
SGETBLOCK.hasData:
        SUBQ.L    #4,spSize(A0)                 ; without the size itself
        BCLR      #fClear,spFlags(A0)           ; no zeros
        BCLR      #fSys,spFlags(A0)             ; in the current heap
        MOVEQ     #sNewPtr,D0                   ; spResult = the block
        _SlotManager
        BNE.S     SGETBLOCK.done
        MOVEQ     #sReadStruct,D0               ; copy the data. An error does not dispose of the block
        _SlotManager
SGETBLOCK.done:
        MOVE.L    (SP)+,spSPointer(A0)          ; the list again
        RTS
