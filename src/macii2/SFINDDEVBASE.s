; SFINDDEVBASE.s
; Calculates the address of a device on a card
; $0040FC-$004152
;
; The start of SREADBYTE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SFINDDEVBASE                                                                              $0040FC
;
; Calculates the address of a device on a card. The sResource has an offset in one of 2 entries:
; minorBaseOS is for the 1 MB of the slot that 24-bit addresses can reach, and majorBaseOS is for
; its 256 MB, which need 32-bit addresses.
;
; In:    A0           the parameter block (SpBlock)
;        spSlot, spId the sResource
; Out:   D0           0, or an error
;        spResult     the address: $Fss00000 + the offset, or $s0000000 + the offset. 0 after an
;                     error
; Uses:  D0-D2
; Apple: OS/SlotMgr/SlotMgr.a:812-938 (FindDevBase). There a flag in sRsrcFlags selects $Fs000000
; Doc:   Inside Macintosh V-451
;---------------------------------------------------------------------------------------------------
SFINDDEVBASE:
        MOVE.B    spId(A0),-(SP)
        MOVEQ     #sFindSRsrcPtr,D0             ; spSPointer = the list of this sResource
        _SlotManager
        BNE.S     FindDevBaseFail
        MOVE.B    #minorBaseOS,spId(A0)
        MOVEQ     #sReadLong,D0                 ; spResult = the offset
        _SlotManager
        BEQ.S     SFINDDEVBASE.minor
        MOVE.B    #majorBaseOS,spId(A0)
        MOVEQ     #sReadLong,D0
        _SlotManager
        BNE.S     FindDevBaseFail               ; an error, for example no such entry
FindDevBaseMajor:
        MOVEQ     #0,D1
        MOVE.B    spSlot(A0),D1
        SWAP      D1
        MOVEQ     #$C,D2                        ; $s0000000
        LSL.L     D2,D1
        ADD.L     (A0),D1
        BRA.S     FindDevBaseSet
SFINDDEVBASE.minor:
        MOVEQ     #0,D1
        MOVE.B    spSlot(A0),D1
        LSL.B     #4,D1
        OR.B      spSlot(A0),D1                 ; $ss
        ORI.W     #$F00,D1                      ; $0Fss
        SWAP      D1
        LSL.L     #4,D1                         ; $Fss00000: good in the 2 modes if the card ignores bits 20 to 23. In 24-bit mode the high byte has no effect
        ADD.L     (A0),D1
FindDevBaseSet:
        MOVE.L    D1,(A0)
        MOVEQ     #0,D0
        BRA.S     SFINDDEVBASE.done
FindDevBaseFail:
        CLR.L     (A0)                          ; D0 = the error
SFINDDEVBASE.done:
        MOVE.B    (SP)+,spId(A0)
        RTS
