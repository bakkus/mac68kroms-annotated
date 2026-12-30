; GETSUBTABLE.s
; Writes the index of a near color of a target table into each entry of a table
; $025CCE-$025D82
;
; The start of UPDATEPIXMAP.s also tells about this file.
;
; FAULTS. GETSUBTABLE has a fault.

;---------------------------------------------------------------------------------------------------
; GETSUBTABLE                                                                               $025CCE
;
; Finds a near color of a target table for each color of a table, and writes its index into the
; value field.
;
; PROCEDURE GetSubTable(myColors: CTabHandle; iTabRes: INTEGER; targetTbl: CTabHandle)
;
; The search uses Color2Index, which looks only at TheGDevice. Thus the routine makes a temporary
; inverse table for the target and puts it into the device during the search. The seed in the
; inverse table must agree with that of the color table, or ITABMATCH makes the inverse table again.
;
; There is a fault: the device gets myColors as its color table, not the target. If a color of the
; target is hidden in the inverse table, ITABMATCH compares the colors of the ring in the wrong
; table. The result can then be a color that is not the nearest of the ring.
;
; In:    10(SP).L  myColors, the table that gets the indexes
;        8(SP).W   bits for each component, 3 to 5, or 0 for gdResPref. No use if the target is NIL
;        4(SP).L   the target table, or NIL for that of TheGDevice
; Out:   the value fields of myColors
;        QDErr  an error of MAKEITABLE, or else that of the last call of COLOR2INDEX
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/ColorMgr.a:2365-2432
;---------------------------------------------------------------------------------------------------
GETSUBTABLE:
        LINK.W    A6,#-gstSaveTab
        MOVEM.L   D3/A2,-(SP)
        TST.L     gstTarget(A6)
        BEQ.S     GETSUBTABLE.UseOldTable       ; NIL: the device is good as it is
        _NewEmptyHandle
        MOVE.L    A0,-gstInv(A6)
        MOVE.L    gstTarget(A6),-(SP)
        MOVE.L    A0,-(SP)
        MOVE.W    gstRes(A6),-(SP)
        JSR       ([$16E4.W,ZA0,ZA0.W])         ; _MakeITable
        TST.W     QDErr
        BNE.S     GETSUBTABLE.BailOut           ; an error
        MOVEA.L   ([TheGDevice.W,ZA0,ZA0.W]),A1
        MOVE.L    gdITable(A1),-gstSaveInv(A6)
        MOVE.L    -gstInv(A6),gdITable(A1)
        MOVEA.L   ([gdPMap.W,A1,ZA0.W]),A1
        MOVE.L    pmTable(A1),-gstSaveTab(A6)
        MOVE.L    gstColors(A6),pmTable(A1)     ; the fault: this is not the target
        MOVEA.L   ([pmTable.W,A1,ZA0.W]),A1
        MOVE.L    ctSeed(A1),D0
        MOVEA.L   ([-gstInv.W,A6,ZA0.W]),A1
        MOVE.L    D0,ITabSeed(A1)               ; so that ITABMATCH does not make it again
GETSUBTABLE.UseOldTable:
        MOVEA.L   gstColors(A6),A0
        _HLock
        MOVEA.L   (A0),A2
        MOVE.W    ctSize(A2),D3
GETSUBTABLE.nextColor:
        SUBQ.W    #4,SP                         ; space for the result
        PEA       ctTable+rgb(A2,D3.W*8)
        JSR       ([$16CC.W,ZA0,ZA0.W])         ; _Color2Index
        ADDQ.W    #2,SP                         ; only the low word of the index
        MOVE.W    (SP)+,ctTable(A2,D3.W*8)
        DBF       D3,GETSUBTABLE.nextColor
        MOVEA.L   gstColors(A6),A0
        _HUnlock
        TST.L     gstTarget(A6)
        BEQ.S     GETSUBTABLE.exit              ; the device did not change
        MOVEA.L   ([TheGDevice.W,ZA0,ZA0.W]),A1
        MOVE.L    -gstSaveInv(A6),gdITable(A1)
        MOVEA.L   ([gdPMap.W,A1,ZA0.W]),A1
        MOVE.L    -gstSaveTab(A6),pmTable(A1)
GETSUBTABLE.BailOut:
        MOVEA.L   -gstInv(A6),A0
        _DisposHandle
GETSUBTABLE.exit:
        MOVEM.L   (SP)+,D3/A2
        UNLK      A6
        RTD       #$A
