; COPYPIXMAP.s
; Copies a pixel map into another pixel map
; $01EB78-$01EBA2
;
; The start of OPENCPORT.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; COPYPIXMAP                                                                                $01EB78
;
; Copies a pixel map into another pixel map. The 2 color tables stay separate blocks: the routine
; copies the contents. It does not copy the pixels. Thus the 2 pixel maps have the same baseAddr.
;
; In:    4(SP).L  the destination, the handle of a PixMap
;        8(SP).L  the source, the handle of a PixMap
; Out:   the destination. The routine removes the arguments
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/ColorAsm.a:582-617
;---------------------------------------------------------------------------------------------------
COPYPIXMAP:
        MOVEA.L   8(SP),A0
        MOVEA.L   (A0),A0
        MOVEA.L   4(SP),A1
        MOVEA.L   (A1),A1
        MOVEQ     #$14,D0                       ; 21 words, all fields before pmTable
COPYPIXMAP.NXTWORD:
        MOVE.W    (A0)+,(A1)+
        DBF       D0,COPYPIXMAP.NXTWORD
        MOVE.L    4(A0),4(A1)                   ; pmReserved. A0 and A1 are at pmTable
        MOVE.L    (A0),-(SP)                    ; the color table of the source
        MOVE.L    (A1),-(SP)                    ; the color table of the destination
        JSR       ([$1A14.W,ZA0,ZA0.W])         ; trap $AB05: COPYHANDLE
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDQ.W    #8,SP                         ; remove the arguments
        JMP       (A0)
