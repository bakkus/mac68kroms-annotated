; RESTOREENTRIES.s
; Copies colors into some entries of a color table
; $025A14-$025B04
;
; The start of UPDATEPIXMAP.s also tells about this file.
;
; FAULTS. RESTOREENTRIES has a fault.

;---------------------------------------------------------------------------------------------------
; RESTOREENTRIES                                                                            $025A14
;
; Copies colors into some entries of a color table. A list gives the entry for each color. With
; SAVEENTRIES, a program can change some colors and later set them back.
;
; PROCEDURE RestoreEntries(srcTable, dstTable: CTabHandle; VAR selection: ReqListRec)
;
; If the destination is the color table of TheGDevice, the driver of the card gets the colors too.
; The routine does not test the bits for protect and reserve, and copies those of the source. It
; does not change the seed of the table, thus the inverse table stays as it is. For the driver, each
; ColorSpec must have its index in the value field. Thus the routine writes the list there for a
; short time, and keeps the correct values on the stack.
;
; There is a fault: if TheGDevice has no table that can change, the code sets the error, but then
; goes into the loop that copies. It did not load A3 at this time. If the list has 2 entries or
; more, the routine copies colors to an address that comes from the A3 of the caller. A later
; version leaves the routine (QuickDraw/ColorMgr.a:2003-2005).
;
; In:    12(SP).L  srcTable
;        8(SP).L   dstTable, or NIL for that of TheGDevice
;        4(SP).L   address of the list: number of entries minus 1, then the index for each, or -1 =
;                  ignore
; Out:   QDErr  0, cDevErr, cRangeErr = one of the indexes is too large, or the error of the driver
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/ColorMgr.a:1884-2020. Later: a test of the list before the driver call
;---------------------------------------------------------------------------------------------------
RESTOREENTRIES:
        LINK.W    A6,#-sceParms
        MOVEM.L   A2-A3,-(SP)
        CLR.W     QDErr
        MOVEA.L   ([rsvSrc.W,A6,ZA0.W]),A2      ; A2 = the source
        MOVEA.L   rsvList(A6),A1
        MOVE.W    reqLSize(A1),D2               ; number of entries, minus 1
        MOVEA.L   ([TheGDevice.W,ZA0,ZA0.W]),A0
        CMPI.W    #clutType,gdType(A0)
        BNE.W     RESTOREENTRIES.REDevErr       ; its colors cannot change
        MOVEA.L   ([gdPMap.W,A0,ZA0.W]),A0
        MOVEA.L   ([pmTable.W,A0,ZA0.W]),A0     ; A0 = the color table of the device
        MOVEA.L   ([rsvDst.W,A6,ZA0.W]),A3      ; A3 = the destination. For NIL this reads address 0
        CMPA.L    A0,A3
        BEQ.S     RESTOREENTRIES.device         ; it is the table of the device
        TST.L     rsvDst(A6)
        BNE.S     RESTOREENTRIES.JustInstall    ; a table without a device: only copy
        MOVEA.L   A0,A3
        ; Keep the value fields of the source on the stack, and write the list in their place.
RESTOREENTRIES.device:
        MOVEQ     #0,D1
        MOVE.W    D2,D1
        ADDQ.W    #1,D1                         ; number of entries
        ASL.W     #1,D1                         ; 2 bytes for each
        SUBA.W    D1,SP                         ; space on the stack
        MOVE.W    D2,D0
RESTOREENTRIES.keepValue:
        MOVE.W    ctTable(A2,D0.W*8),0(SP,D0.W*2)
        DBF       D0,RESTOREENTRIES.keepValue
        MOVE.W    D2,D0
RESTOREENTRIES.setIndex:
        MOVE.W    reqLData(A1,D0.W*2),ctTable(A2,D0.W*8)
        DBF       D0,RESTOREENTRIES.setIndex
        ; Give the colors to the driver of the card, as in SETENTRIES.
        CLR.L     ioCompletion-scePB(A6)        ; no completion routine
        CLR.W     ioVRefNum-scePB(A6)           ; not a volume
        MOVEA.L   ([TheGDevice.W,ZA0,ZA0.W]),A0
        MOVE.W    gdRefNum(A0),ioRefNum-scePB(A6)
        MOVE.W    #cscSetEntries,csCode-scePB(A6)
        LEA       -sceParms(A6),A0
        MOVE.L    A0,csParam-scePB(A6)
        LEA       ctTable(A2),A0
        MOVE.L    A0,csTable-sceParms(A6)
        MOVE.W    #-1,csStart-sceParms(A6)      ; each color has its index
        MOVE.W    D2,csCount-sceParms(A6)
        LEA       -scePB(A6),A0
        _Control  +$200
        TST.W     D0
        BEQ.S     RESTOREENTRIES.ReleaseSP      ; no error
        MOVE.W    D0,QDErr                      ; the code copies the colors also after an error of the driver
RESTOREENTRIES.ReleaseSP:
        MOVE.W    D2,D0                         ; D2 = the number of colors, minus 1
RESTOREENTRIES.restoreValue:
        MOVE.W    0(SP,D0.W*2),ctTable(A2,D0.W*8)
        DBF       D0,RESTOREENTRIES.restoreValue
        ADDA.W    D1,SP                         ; remove the values from the stack
        ; Copy the colors, from the last to the first.
RESTOREENTRIES.JustInstall:
        MOVE.W    reqLData(A1,D2.W*2),D0        ; the entry for this color
        CMPI.W    #invalColReq,D0
        BEQ.S     RESTOREENTRIES.JLoopCont      ; ignore it
        CMP.W     ctSize(A3),D0
        BGT.S     RESTOREENTRIES.JIErr          ; the index is too large
        MOVE.L    ctTable(A2,D2.W*8),ctTable(A3,D0.W*8) ; value and red
        MOVE.L    ctTable+rgb+green(A2,D2.W*8),ctTable+rgb+green(A3,D0.W*8) ; green and blue
RESTOREENTRIES.JLoopCont:
        DBF       D2,RESTOREENTRIES.JustInstall
        MOVEM.L   (SP)+,A2-A3
        UNLK      A6
        RTD       #$C
RESTOREENTRIES.JIErr:
        MOVE.W    #cRangeErr,QDErr
        BRA.S     RESTOREENTRIES.JLoopCont
RESTOREENTRIES.REDevErr:
        MOVE.W    #cDevErr,QDErr
        BRA.S     RESTOREENTRIES.JLoopCont      ; the fault: this goes into the loop
