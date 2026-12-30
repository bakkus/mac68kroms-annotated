; SAVEENTRIES.s
; Copies some entries of a color table into a new table
; $025B04-$025B92
;
; The start of UPDATEPIXMAP.s also tells about this file.
;
; FAULTS. SAVEENTRIES has a fault.

;---------------------------------------------------------------------------------------------------
; SAVEENTRIES                                                                               $025B04
;
; Copies some entries of a color table into a new table. A list gives the entries.
;
; PROCEDURE SaveEntries(srcTable, resultTable: CTabHandle; VAR selection: ReqListRec)
;
; An index that is too large for the source becomes -1 in the list, and the result gets no color for
; it. RESTOREENTRIES ignores this index.
;
; There is a fault: the routine reads the address of the source before it changes the size of the
; result. If the source is not locked, this can move it. The routine then copies from the address
; before the move.
;
; In:    12(SP).L  srcTable, or NIL for that of TheGDevice
;        8(SP).L   resultTable. The routine sets its size
;        4(SP).L   address of the list: number of entries minus 1, then the index of each
; Out:   the result, with a seed of 0
;        QDErr  0, cNoMemErr, or cRangeErr = one of the indexes is too large
; Uses:  D0, D2, A0, A1
; Apple: QuickDraw/ColorMgr.a:2035-2098. Later: cDevErr if the device has no table that can change
;---------------------------------------------------------------------------------------------------
SAVEENTRIES:
        LINK.W    A6,#0
        MOVE.L    A2,-(SP)
        CLR.W     QDErr
        TST.L     rsvSrc(A6)
        BNE.S     SAVEENTRIES.source
        MOVEA.L   ([TheGDevice.W,ZA0,ZA0.W]),A0
        MOVEA.L   ([gdPMap.W,A0,ZA0.W]),A0
        MOVEA.L   ([pmTable.W,A0,ZA0.W]),A2     ; A2 = the source
        BRA.S     SAVEENTRIES.haveSource
SAVEENTRIES.source:
        MOVEA.L   ([rsvSrc.W,A6,ZA0.W]),A2
SAVEENTRIES.haveSource:
        MOVEA.L   rsvList(A6),A1
        MOVE.W    reqLSize(A1),D2               ; number of entries, minus 1
        MOVE.W    D2,D0
        ADDQ.W    #1,D0
        MULU.W    #ctEntrySize,D0
        ADDQ.W    #ctTable,D0                   ; and the start of the table
        MOVEA.L   rsvDst(A6),A0
        TST.L     (A0)
        BEQ.S     SAVEENTRIES.purged            ; no block
        _SetHandleSize
        BRA.S     SAVEENTRIES.haveSize
SAVEENTRIES.purged:
        _ReallocHandle
SAVEENTRIES.haveSize:
        BEQ.S     SAVEENTRIES.sizeOk
        MOVE.W    #cNoMemErr,QDErr
        BRA.S     SAVEENTRIES.SaveEntDone
SAVEENTRIES.sizeOk:
        MOVEA.L   (A0),A0
        CLR.L     ctSeed(A0)
        CLR.W     ctFlags(A0)
        MOVE.W    D2,ctSize(A0)
SAVEENTRIES.SavLoop:
        MOVE.W    reqLData(A1,D2.W*2),D0
        CMP.W     ctSize(A2),D0
        BGT.S     SAVEENTRIES.SaveEntRangeErr   ; the index is too large
        MOVE.L    ctTable(A2,D0.W*8),ctTable(A0,D2.W*8) ; value and red
        MOVE.L    ctTable+rgb+green(A2,D0.W*8),ctTable+rgb+green(A0,D2.W*8) ; green and blue
SAVEENTRIES.SLoopCont:
        DBF       D2,SAVEENTRIES.SavLoop
SAVEENTRIES.SaveEntDone:
        MOVEA.L   (SP)+,A2
        UNLK      A6
        RTD       #$C
SAVEENTRIES.SaveEntRangeErr:
        MOVE.W    #invalColReq,reqLData(A1,D2.W*2)
        MOVE.W    #cRangeErr,QDErr
        BRA.S     SAVEENTRIES.SLoopCont
