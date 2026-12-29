; SDELETESRTREC.s
; Removes the record of an sResource from the Slot Resource Table
; $004EDA-$004F28
;
; The start of SREADBYTE.s also tells about this file.
;
; FAULTS. SDELETESRTREC has a fault.

;---------------------------------------------------------------------------------------------------
; SDELETESRTREC                                                                             $004EDA
;
; Removes the record of an sResource from the Slot Resource Table. Then nobody finds this sResource
; there. For example, start code can remove a video mode that the card does not have.
;
; In:    A0           the parameter block (SpBlock)
;        spSlot, spId, spExtDev   the sResource
; Out:   D0           0, or smRecNotFnd
;        EndSRTPtr    1 record lower, if D0 is 0
; Uses:  D0, A1
; Doc:   Inside Macintosh V-451
;---------------------------------------------------------------------------------------------------
SDELETESRTREC:
        MOVEM.L   A2,-(SP)
        MOVE.B    spId(A0),-(SP)
        MOVEA.L   A0,A2                         ; A2 = the parameter block
        MOVE.L    SRsrcTblPtr,spSPointer(A0)
        BCLR      #fCkForNext,spFlags(A0)
        MOVEQ     #sSearchSRT,D0
        _SlotManager
        BEQ.S     SDELETESRTREC.found
        MOVE.L    #smRecNotFnd,D0
        BRA.W     SDELETESRTREC.done
SDELETESRTREC.found:
        MOVEA.L   spSPointer(A0),A1             ; to this record
        MOVEA.L   A1,A0
        ADDA.W    #srtRecSize,A0                ; from the next one
        ; An error in the code: the size is only correct if EndSRTPtr is below $10000. The SUB.W
        ; changes only the low word, and the high word of the address stays in D0. Then _BlockMove
        ; moves at least 64 KB after the table too.
        MOVE.L    EndSRTPtr,D0
        SUB.W     A1,D0
        _BlockMove                              ; all records after it, and the end mark
        SUBI.L    #srtRecSize,EndSRTPtr
        MOVEQ     #0,D0
SDELETESRTREC.done:
        MOVEA.L   A2,A0
        MOVE.B    (SP)+,spId(A0)
        MOVEM.L   (SP)+,A2
        RTS
