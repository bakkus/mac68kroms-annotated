; NEWPIXPAT.s
; Makes a new pixel pattern with patType 1, a color pattern
; $01EE44-$01EEAC
;
; The start of GETCCURSOR.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; NEWPIXPAT                                                                                 $01EE44
;
; Makes a new pixel pattern with patType 1, a color pattern. Its pixel map has the fields of the
; current device and an empty color table. The block for the pixels has 8 bytes with 0. The pattern
; for old ports is gray.
;
; In:    none
; Out:   4(SP).L  the handle of the PixPat. The caller makes the space for it before the call
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Patterns.a:269-308
;---------------------------------------------------------------------------------------------------
NEWPIXPAT:
        CLR.L     -(SP)
        MOVE.W    #ppXInfo,-(SP)
        JSR       NewHandle(PC)
        CLR.L     -(SP)
        MOVE.W    #ppRec,-(SP)
        JSR       NewHandle(PC)
        CLR.L     -(SP)
        JSR       ([$160C.W,ZA0,ZA0.W])         ; _NewPixMap
        MOVEA.L   (SP),A0                       ; the pixel map. No code uses it
        CLR.L     -(SP)
        MOVE.W    #8,-(SP)                      ; 8 bytes, the size of an old pattern
        JSR       NewHandle(PC)
        CLR.L     -(SP)
        CLR.W     -(SP)                         ; size 0: NewHandle gives 2 bytes
        JSR       NewHandle(PC)
        MOVE.L    (SP)+,D2                      ; the block for the expanded pixels
        MOVE.L    (SP)+,D1                      ; the block for the pixels
        MOVE.L    (SP)+,D0                      ; the pixel map
        MOVEA.L   (SP)+,A1                      ; the PixPat. The handle of its ppXInfo record stays on the stack
        MOVE.L    A1,8(SP)                      ; the result, above that handle and the return address
        MOVEA.L   (A1),A0
        MOVE.L    D0,patMap(A0)
        MOVE.L    D1,patData(A0)
        MOVE.L    D2,patXData(A0)
        MOVE.L    (SP)+,patXMap(A0)
        MOVE.L    #-$55AA55AB,D0                ; $AA55AA55, gray
        MOVE.L    D0,pat1Data(A0)
        MOVE.L    D0,pat1Data+4(A0)
        MOVE.W    #newPat,patType(A0)
        MOVE.W    #-1,patXValid(A0)             ; -1: the expanded pixels are not valid
        RTS
