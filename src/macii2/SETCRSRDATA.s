; SETCRSRDATA.s
; Puts the data of a screen into low memory for the cursor routines
; $01B2F6-$01B352
;
; The start of CRSRCORE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SETCRSRDATA                                                                               $01B2F6
;
; Puts the data of a screen into low memory for the cursor routines. ALLOCCRSR and FindCrsrDevice
; call it when the cursor gets a new screen or a new depth.
;
; In:    A1  the record of the device
; Out:   CrsrPin             the rectangle that the cursor cannot leave
;        ChunkyDepth         bits for a pixel
;        CRSRBASE, CRSRROW   base address and row size
;        ColLines, RowBits   height and width in pixels
;        the cursor record: the expanded image and mask, their depth and row size
; Uses:  D0, A0
; Apple: QuickDraw/CCrsrCore.a:913-944
; Map:   SETCRSRDATA
;---------------------------------------------------------------------------------------------------
SETCRSRDATA:
        MOVEA.L   CrsrPtr,A0
        MOVEA.L   (A0),A0                       ; the cursor record
        MOVE.L    gdCCXData(A1),CCXDATA(A0)
        MOVE.L    gdCCXMask(A1),CCXMASK(A0)
        MOVE.W    gdCCDepth(A1),CCDEPTH(A0)
        MOVE.W    gdCCBytes(A1),CCBYTES(A0)
        LEA       gdRect(A1),A0
        MOVE.L    (A0)+,CrsrPin
        MOVE.L    (A0),CrsrPin+botRight
        MOVEA.L   gdPMap(A1),A0
        MOVEA.L   (A0),A0                       ; A0 = the PixMap of the screen
        MOVE.W    pixelSize(A0),ChunkyDepth
        MOVE.L    (A0)+,CRSRBASE
        MOVE.W    (A0)+,D0
        ANDI.W    #$1FFF,D0                     ; without the flag bits of a PixMap
        MOVE.W    D0,CRSRROW
        ; A0 is now at the bounds of the PixMap.
        MOVE.W    bottom(A0),D0
        SUB.W     (A0),D0
        MOVE.W    D0,ColLines
        MOVE.W    right(A0),D0
        SUB.W     left(A0),D0
        MOVE.W    D0,RowBits
        RTS
