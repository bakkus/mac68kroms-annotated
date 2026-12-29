; BitTst.s
; Calls for one bit in memory: BitTst, BitSet and BitClr
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; BitTst
;
; Gives the value of a bit in memory. Bit 0 is the most significant bit of the first byte, the
; opposite of the 68000 order. Thus the bit number can be a pixel number in a row.
;
; In:    4(SP).L  the bit number, can be larger than 7 or negative
;        8(SP).L  the address of the first byte
; Out:   (SP).B  the value of the bit, 0 or 1
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Classic/Util.m.a:120-131
;---------------------------------------------------------------------------------------------------
BitTst:
        BSR.S     SHARE                         ; D0 = bit, D1 = byte offset, A0 = return address
        MOVEA.L   (SP)+,A1
        BTST      D0,0(A1,D1.L)
        SNE       (SP)
        NEG.B     (SP)                          ; -1 becomes 1, the TRUE of Pascal
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; BitSet
;
; Sets a bit in memory. The bit number is as in BitTst.
;
; In:    4(SP).L  the bit number
;        8(SP).L  the address of the first byte
; Out:   none. The routine removes the arguments
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Classic/Util.m.a:134-141
;
;---------------------------------------------------------------------------------------------------
BitSet:
        BSR.S     SHARE
        MOVEA.L   (SP)+,A1
        BSET      D0,0(A1,D1.L)
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; BitClr
;
; Clears a bit in memory. The bit number is as in BitTst.
;
; In:    4(SP).L  the bit number
;        8(SP).L  the address of the first byte
; Out:   none. The routine removes the arguments
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Classic/Util.m.a:144-151
;
;---------------------------------------------------------------------------------------------------
BitClr:
        BSR.S     SHARE
        MOVEA.L   (SP)+,A1
        BCLR      D0,0(A1,D1.L)
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SHARE
;
; Gets the arguments of BitTst, BitSet and BitClr. It changes the bit number into a byte offset and
; a 68000 bit number. The address of the first byte stays on the stack.
;
; In:    4(SP).L  the return address of the application
;        8(SP).L  the bit number, from the most significant bit
; Out:   A0.L  the return address of the application
;        D1.L  the byte offset, can be negative
;        D0.W  the bit number for BTST, BSET and BCLR
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Classic/Util.m.a:154-161
;---------------------------------------------------------------------------------------------------
SHARE:
        MOVEA.L   (SP)+,A1                      ; the return into BitTst, BitSet or BitClr
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D1
        MOVE.W    D1,D0
        ASR.L     #3,D1                         ; divide by 8, negative numbers go down
        NOT.W     D0                            ; the low 3 bits become 7 - n, BTST ignores the other bits
        JMP       (A1)
