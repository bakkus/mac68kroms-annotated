; SNEXTTYPESRSRC.s
; Finds the next sResource of a given type, for example the next video device
; $003F10-$003F82
;
; The start of SREADBYTE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SNEXTTYPESRSRC                                                                            $003F10
;
; Finds the next sResource of a given type, for example the next video device. It calls sNextSRsrc
; until the type agrees.
;
; In:    A0           the parameter block (SpBlock)
;        spSlot, spId, spExtDev   the sResource before it. All 0 = start
;        spCategory, spCType, spDrvrSW, spDrvrHW   the type, 4 words
;        spTBMask     1 bit for each word of the type that can have any value: 3 = spCategory,
;                     2 = spCType, 1 = spDrvrSW, 0 = spDrvrHW
; Out:   D0           0, or smNoMoresRsrcs = no more
;        A0           as sNextSRsrc. The type is that of the sResource, with no mask
; Uses:  D0-D2
; Doc:   Inside Macintosh V-443
;---------------------------------------------------------------------------------------------------
SNEXTTYPESRSRC:
        MOVEM.L   D3-D4,-(SP)
        LINK.W    A6,#-$10
        MOVE.L    spCategory(A0),ntWanted(A6)
        MOVE.L    spDrvrSW(A0),ntWanted+4(A6)
        MOVE.L    MinusOne,ntMask(A6)           ; all bits count
        MOVE.L    MinusOne,ntMask+4(A6)
        MOVEQ     #3,D2                         ; the 4 bits of spTBMask
SNEXTTYPESRSRC.nextBit:
        BTST      D2,spTBMask(A0)
        BEQ.S     SNEXTTYPESRSRC.bitDone        ; this word must agree
        MOVE.W    D2,D1
        NOT.W     D1                            ; bit 3 is word 0
        ANDI.W    #3,D1
        LSL.W     #1,D1
        CLR.W     ntWanted(A6,D1.W)             ; this word can have any value
        CLR.W     ntMask(A6,D1.W)
SNEXTTYPESRSRC.bitDone:
        DBF       D2,SNEXTTYPESRSRC.nextBit
SNEXTTYPESRSRC.next:
        MOVEQ     #sNextSRsrc,D0
        _SlotManager
        BNE.S     SNEXTTYPESRSRC.noMore
        MOVE.L    spCategory(A0),D3
        MOVE.L    spDrvrSW(A0),D4
        AND.L     ntMask(A6),D3
        AND.L     ntMask+4(A6),D4
        CMP.L     ntWanted(A6),D3
        BNE.S     SNEXTTYPESRSRC.next           ; a different type
        CMP.L     ntWanted+4(A6),D4
        BNE.S     SNEXTTYPESRSRC.next
        MOVEQ     #noErr,D0
        BRA.S     SNEXTTYPESRSRC.done
SNEXTTYPESRSRC.noMore:
        MOVE.L    #smNoMoresRsrcs,D0
SNEXTTYPESRSRC.done:
        UNLK      A6
        MOVEM.L   (SP)+,D3-D4
        RTS
