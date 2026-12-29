; InitRgn.s
; Prepares a region for SeekRgn, which gives the region one row at a time as bits
; $023548-$023582
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitRgn                                                                                   $023548
;
; Prepares a region for SeekRgn, which gives the region one row at a time as bits. It fills a state
; record and makes a buffer of zeros for one row on the stack of the caller.
;
; In:    A0    data of the region
;        A1    address of the state record (rgnRec, 24 bytes)
;        D0.W  minH, left limit for the bits
;        D1.W  maxH, right limit for the bits
;        D2.W  leftH, the h of the first bit in the buffer
; Out:   SP    lower by the size of the buffer. The caller removes the buffer.
;        the state record, in front of the first row
; Uses:  D1, A0
; Apple: QuickDraw/SeekRgn.a:58-93. Later: it also makes the address of the region a 32-bit address
;---------------------------------------------------------------------------------------------------
InitRgn:
        MOVE.W    D0,minH(A1)
        MOVE.W    D1,maxH(A1)
        MOVE.W    D2,leftH(A1)
        MOVE.L    A0,(A1)                       ; rgnPtr
        MOVE.W    #-$7FFF,thisV(A1)             ; -32767: above all rows
        MOVE.W    rgnBBox+top(A0),nextV(A1)
        LEA       rgnData(A0),A0
        MOVE.L    A0,dataPtr(A1)
        MOVEA.L   (SP)+,A0                      ; return address: the buffer comes in its place
        SUB.W     D2,D1                         ; width in bits
        SUBQ.W    #1,D1
        LSR.W     #5,D1                         ; number of longs - 1
        MOVE.W    D1,scanSize(A1)
InitRgn.nextLong:
        CLR.L     -(SP)                         ; make the buffer, all zero
        DBF       D1,InitRgn.nextLong
        MOVE.L    SP,scanBuf(A1)
        JMP       (A0)
