; SSEARCHSRT.s
; Searches the Slot Resource Table for an sResource, or for the next one after it
; $004B86-$004C00
;
; The start of SREADBYTE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SSEARCHSRT                                                                                $004B86
;
; Searches the Slot Resource Table for an sResource, or for the next one after it. The records are
; in the order of slot, ID and external device, and the routine compares these 3 bytes as one
; number.
;
; In:    A0           the parameter block (SpBlock)
;        spSlot, spId, spExtDev   the sResource
;        spSPointer   the record where the search starts
;        spFlags      fCkForNext = 1: the next one, 0: this one
; Out:   D0           0, or smNoMoresRsrcs = not found
;        spSPointer   the record. If it is not found: the first record after its place in the
;                     order. For slot $FF it is not a useful value
; Uses:  D0, D2, A1
; Doc:   Inside Macintosh V-454
;---------------------------------------------------------------------------------------------------
SSEARCHSRT:
        MOVEM.L   D3-D4,-(SP)
        CMPI.B    #$FF,spSlot(A0)               ; $FF: the end mark
        BEQ.S     SSEARCHSRT.notFound
        MOVEA.L   spSPointer(A0),A1
        MOVEQ     #0,D2
        MOVE.B    spSlot(A0),D2                 ; D2 = slot, ID, external device
        LSL.L     #8,D2
        MOVE.B    spId(A0),D2
        LSL.L     #8,D2
        MOVE.B    spExtDev(A0),D2
        BTST      #fCkForNext,spFlags(A0)
        BEQ.S     SSEARCHSRT.this
        ; The next one: the first record with a higher number.
SSEARCHSRT.next:
        MOVE.L    (A1),D3
        AND.L     Lo3Bytes,D3                   ; without srtHWDev
        CMP.L     D2,D3
        BLE.S     SSEARCHSRT.skip
        CMPI.B    #$FF,srtSlot(A1)
        BEQ.S     SSEARCHSRT.notFound           ; the end mark
        BRA.S     SSEARCHSRT.found
SSEARCHSRT.skip:
        ADDA.W    #srtRecSize,A1
        BRA.S     SSEARCHSRT.next
        ; This one: the first record that is not lower.
SSEARCHSRT.this:
        MOVE.L    (A1),D3
        AND.L     Lo3Bytes,D3                   ; without srtHWDev
        CMP.L     D2,D3
        BLT.S     SSEARCHSRT.skip2
        CMPI.B    #$FF,srtSlot(A1)
        BEQ.S     SSEARCHSRT.notFound
        CMP.L     D2,D3
        BEQ.S     SSEARCHSRT.found
        BRA.S     SSEARCHSRT.notFound           ; a higher number: it is not in the table
SSEARCHSRT.skip2:
        ADDA.W    #srtRecSize,A1
        BRA.S     SSEARCHSRT.this
SSEARCHSRT.found:
        MOVE.L    A1,spSPointer(A0)
        MOVEQ     #0,D0
        BRA.S     SSEARCHSRT.done
SSEARCHSRT.notFound:
        MOVE.L    A1,spSPointer(A0)
        MOVE.L    #smNoMoresRsrcs,D0
SSEARCHSRT.done:
        MOVEM.L   (SP)+,D3-D4
        RTS
