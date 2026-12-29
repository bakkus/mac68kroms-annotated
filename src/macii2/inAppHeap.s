; inAppHeap.s
; Tells if an address is in the heap of the application
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; inAppHeap
;
; Tells if an address is in the heap of the application.
;
; In:    4(SP).L  address
; Out:   D0.L  1 = in the heap, 0 = not
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
inAppHeap:
        MOVE.L    4(SP),D0
        _StripAddress
        MOVE.L    D0,-(SP)                      ; the address without its flags
        MOVE.L    ApplZone,D0
        _StripAddress
        CMP.L     (SP),D0
        BHI.S     inAppHeap.outside             ; before the start of the heap
        MOVEA.L   ApplZone,A0
        MOVE.L    bkLim(A0),D0                  ; the end of the heap
        _StripAddress
        CMP.L     (SP),D0
        BCS.S     inAppHeap.outside             ; after the end
        MOVEQ     #1,D0
        ADDQ.W    #4,SP
        RTS
inAppHeap.outside:
        MOVEQ     #0,D0
        ADDQ.W    #4,SP
        RTS
