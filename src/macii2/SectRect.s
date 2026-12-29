; SectRect.s
; Calculates the rectangle that 2 or more rectangles have in common
; $01D566-$01D5FE
;
; The start of StdRect.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SectRect                                                                                  $01D566
;
; Calculates the rectangle that 2 rectangles have in common.
;
; FUNCTION SectRect(src1, src2: Rect; VAR dstRect: Rect): BOOLEAN
;
; In:    12(SP).L  address of src1
;        8(SP).L  address of src2
;        4(SP).L  address of the result. It can be the same as src1 or src2
; Out:   16(SP).B  1 = they intersect, 0 = they do not
;        the result, or 4 zeros if they do not intersect
; Uses:  D0, A0
; Apple: QuickDraw/Classic/Rects.m.a:433-461
;---------------------------------------------------------------------------------------------------
SectRect:
        LINK.W    A6,#0
        MOVE.L    srtSrc1(A6),-(SP)
        MOVE.L    srtSrc2(A6),-(SP)
        MOVE.W    #2,-(SP)                      ; number of rectangles
        MOVE.L    srtDstRect(A6),-(SP)
        BSR.S     RSect                         ; Z set = empty
        SNE       srtResult(A6)                 ; $FF if it is not empty
        NEG.B     srtResult(A6)                 ; $FF becomes 1, the value of TRUE in Pascal
        UNLK      A6
        RTD       #$C

;---------------------------------------------------------------------------------------------------
; RSect                                                                                     $01D58A
;
; Calculates the rectangle that any number of rectangles have in common. The drawing routines use it
; to find the area that can show. The caller pushes the addresses, then their number, then the
; address of the result. RSect removes them all.
;
; In:    10(SP)  the addresses of the rectangles, 4 bytes each
;        8(SP).W  number of rectangles
;        4(SP).L  address of the result. It can be the same as a source
; Out:   Z     set = empty, clear = not empty
;        the result, or 4 zeros if it is empty
; Uses:  D0, A0
; Name:  Apple, Rects.m.a:477
; Apple: QuickDraw/Classic/Rects.m.a:477-524
;---------------------------------------------------------------------------------------------------
RSect:
        LINK.W    A6,#0
        MOVEM.L   D1-D4/A1,-(SP)
        LEA       rstCount(A6),A1               ; the number, with the addresses after it
        MOVE.W    (A1)+,D0
        BLE.S     RSect.empty                   ; no rectangles: empty
        MOVEA.L   (A1)+,A0
        MOVEM.W   (A0)+,D1-D4                   ; D1 = top, D2 = left, D3 = bottom, D4 = right
        SUBQ.W    #1,D0
        BRA.S     RSect.RTOK                    ; examine if the first one is empty
RSect.nextRect:
        MOVEA.L   (A1)+,A0
        CMP.W     (A0)+,D1                      ; keep the larger top
        BGE.S     RSect.topDone
        MOVE.W    top-2(A0),D1
RSect.topDone:
        CMP.W     (A0)+,D2                      ; keep the larger left side
        BGE.S     RSect.leftDone
        MOVE.W    left-4(A0),D2
RSect.leftDone:
        CMP.W     (A0)+,D3                      ; keep the smaller bottom
        BLE.S     RSect.bottomDone
        MOVE.W    bottom-6(A0),D3
RSect.bottomDone:
        CMP.W     (A0)+,D4                      ; keep the smaller right side
        BLE.S     RSect.RTOK
        MOVE.W    right-8(A0),D4
RSect.RTOK:
        CMP.W     D1,D3                         ; is the result empty?
        BLE.S     RSect.empty                   ; empty: stop immediately
        CMP.W     D2,D4
        BLE.S     RSect.empty
        DBF       D0,RSect.nextRect
        BRA.S     RSect.store
RSect.empty:
        CLR.W     D1                            ; each empty result is 0,0,0,0
        CLR.W     D2
        CLR.W     D3
        CLR.W     D4
RSect.store:
        MOVEA.L   rstDstRect(A6),A0
        MOVE.W    D1,(A0)+
        MOVE.W    D2,(A0)+
        MOVE.W    D3,(A0)+
        MOVE.W    D4,(A0)+
        MOVE.W    rstCount(A6),D0               ; number of rectangles
        LSL.W     #2,D0
        ADDQ.W    #6,D0                         ; D0 = number of argument bytes: 4 for each rectangle, and 6
        ; Bottom = top only if the result is empty. No instruction after this one changes Z. Thus
        ; the caller can branch immediately after the call.
        CMP.W     D1,D3
        MOVEM.L   (SP)+,D1-D4/A1
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    D0,SP
        JMP       (A0)
