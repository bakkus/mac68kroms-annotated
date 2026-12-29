; MAKEITABLE.s
; Makes the inverse table for a color table
; $02528E-$0255BE
;
; The start of UPDATEPIXMAP.s also tells about this file.
;
; FAULTS. MAKEITABLE and SeedITable have faults.

;---------------------------------------------------------------------------------------------------
; MAKEITABLE                                                                                $02528E
;
; Makes the inverse table for a color table. The inverse table immediately gives the index of the
; color for each red, green and blue. This is a near color, but not always the nearest one.
;
; PROCEDURE MakeITable(colorTab: CTabHandle; inverseTab: ITabHandle; res: INTEGER)
;
; The table uses only the mitRes highest bits of each component. These 3 * mitRes bits together are
; the index, with red first. Each entry is a byte, the index in the color table:
;
;     +0       ctSeed of the color table that it belongs to
;     +4       mitRes, 3 to 5
;     +6       2^(3 * mitRes) bytes: 512, 4096 or 32768
;     after it a word: the number of hidden colors
;              4 bytes, 0
;              256 bytes, one for each color: the next color with the same entry
;
; If 2 colors have the same high bits, they have one entry. The second is a hidden color. The last
; 256 bytes connect all colors of an entry to a ring, and ITABMATCH looks through the ring. If an
; entry has only one color, this color points to its own index.
;
; The routine uses a box of cells, with red, green and blue as its 3 directions. First it puts each
; color into its cell. Then each color goes on from cell to cell, all at the same speed, thus each
; cell gets a near color. A queue has the cells with a new color. The routine gets a cell from the
; queue. Each of the 6 cells around it that has no color gets the same color and goes into the
; queue. The outer cells are an edge without colors, thus the loop does not test for the end of the
; box.
;
; The box has a word for each cell: $8000 = no color, $7FFF = edge, else the index of the color. The
; size of the queue comes from the resource 'mitq' 0.
;
; In:    $A(SP).L  the color table, or NIL for that of TheGDevice
;        6(SP).L   the inverse table, or NIL for that of TheGDevice
;        4(SP).W   mitRes, or 0 for gdResPref of TheGDevice
; Out:   QDErr  cResErr = mitRes is not 3 to 5, cNoMemErr = an error when the
;               inverse table gets its size, for example no memory.
;               If there is no memory for the box or the queue, the system stops with cTempMemErr
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/ColorMgr.a:266-800. Later: an error in QDErr in place of the stop, and a fast
;        table for grays
;---------------------------------------------------------------------------------------------------
MAKEITABLE:
        LINK.W    A6,#-mitInfo
        MOVEM.L   D3-D7/A2-A5,-(SP)
        CLR.W     QDErr
        MOVE.W    mitRes(A6),D7
        CMPI.L    #-1,TheGDevice
        BEQ.S     MAKEITABLE.checkRes           ; there is no TheGDevice: it cannot give a value for 0
        MOVEA.L   ([TheGDevice.W,ZA0,ZA0.W]),A0
        TST.L     mitITabH(A6)
        BNE.S     MAKEITABLE.colorTable         ; the caller gave one
        MOVE.L    gdITable(A0),mitITabH(A6)
MAKEITABLE.colorTable:
        TST.L     mitCTabH(A6)
        BNE.S     MAKEITABLE.resolution         ; the caller gave one
        MOVEA.L   ([gdPMap.W,A0,ZA0.W]),A1
        MOVE.L    pmTable(A1),mitCTabH(A6)
MAKEITABLE.resolution:
        TST.W     D7
        BNE.S     MAKEITABLE.checkRes           ; the caller gave one
        MOVE.W    gdResPref(A0),D7
        BNE.S     MAKEITABLE.setRes
        MOVEQ     #4,D7                         ; no value in the device: 4 bits
MAKEITABLE.setRes:
        MOVE.W    D7,mitRes(A6)
MAKEITABLE.checkRes:
        CMPI.W    #2,D7
        BLE.S     MAKEITABLE.badRes             ; too small
        CMPI.W    #6,D7
        BLT.S     MAKEITABLE.resOk
MAKEITABLE.badRes:
        MOVE.W    #cResErr,QDErr
        BRA.W     MakeITableExit
        ; Give the inverse table its size. A purged handle gets a new block.
MAKEITABLE.resOk:
        MOVE.W    D7,D1
        MOVEQ     #1,D0                         ; 2^(3 * mitRes) entries
        LSL.L     D1,D0
        LSL.L     D1,D0
        LSL.L     D1,D0
        ADDQ.L    #iTTable,D0
        MOVE.L    D0,-mitInfo(A6)               ; offset of the part for the hidden colors
        ADDI.L    #$106,D0                      ; its size: 6 bytes and 256 bytes
        MOVEA.L   mitITabH(A6),A0
        TST.L     (A0)
        BEQ.S     MAKEITABLE.purged             ; purged
        _SetHandleSize
        BRA.S     MAKEITABLE.haveSize
MAKEITABLE.purged:
        _ReallocHandle
MAKEITABLE.haveSize:
        BEQ.S     MAKEITABLE.tableOk
        MOVE.W    #cNoMemErr,QDErr
        BRA.W     MakeITableExit
        ; The queue and the box are temporary, in the application heap.
MAKEITABLE.tableOk:
        MOVE.L    TheZone,-mitZone(A6)
        MOVE.L    ApplZone,TheZone
        SUBQ.W    #4,SP                         ; space for the result
        MOVE.L    #'mitq',-(SP)
        CLR.W     -(SP)                         ; ID 0
        _RGetResource
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A0),A0
        MOVE.L    -$C(A0,D7.W*4),D0             ; the long word for mitRes 3, 4 or 5: bytes for the queue
        MOVE.L    D0,D3                         ; D3 = size of the queue
        _NewPtr
        BEQ.S     MAKEITABLE.queueOk
        MOVE.W    #cTempMemErr,D0
        BRA.W     MakeITableFail
MAKEITABLE.queueOk:
        MOVE.L    A0,-mitQStart(A6)
        ADDA.L    D3,A0
        MOVEA.L   A0,A5                         ; A5 = end of the queue
        MOVEQ     #1,D6                         ; cells on an edge = 2^mitRes
        LSL.L     D7,D6
        MOVE.L    D6,D5                         ; D5 = this number
        ADDQ.W    #2,D6                         ; D6 = with the 2 edges: also the distance of 2 cells on the green axis
        MOVE.L    D6,D0                         ; all cells
        MULU.W    D6,D0
        MULU.W    D6,D0
        LSL.L     #1,D0                         ; 2 bytes for each cell
        MOVE.L    D0,-mitCubeSize(A6)
        _NewHandle
        BEQ.S     MAKEITABLE.cubeOk
        MOVE.W    #cTempMemErr,D0
        BRA.W     MakeITableFail
        ; Fill the box. First comes a layer of edge, but its last row is part of the first loop pass
        ; below.
MAKEITABLE.cubeOk:
        MOVE.L    A0,-mitCubeH(A6)
        MOVEA.L   (A0),A0
        MOVEA.L   A0,A3                         ; A3 = the box
        MOVE.L    #$7FFF7FFF,D1                 ; 2 cells of edge
        MOVE.L    #-$7FFF8000,D0                ; 2 cells without a color
        MOVE.W    D6,D4
        MULU.W    D6,D4
        SUB.W     D6,D4
        SUBQ.W    #1,D4                         ; long words - 1
        LSR.W     #1,D4
MAKEITABLE.fillTop:
        MOVE.L    D1,(A0)+
        DBF       D4,MAKEITABLE.fillTop
        ; From here the long words start one cell before. Thus the right edge of a row and the left
        ; edge of the next row are in one long word.
        SUBQ.L    #2,A0
        MOVE.W    D5,D4                         ; a layer for each red value
        SUBQ.W    #1,D4
MAKEITABLE.fillLayer:
        MOVE.L    D6,D3                         ; 2 rows of edge: the end of one layer and the start of the next
        SUBQ.W    #1,D3
MAKEITABLE.fillWall:
        MOVE.L    D1,(A0)+
        DBF       D3,MAKEITABLE.fillWall
        MOVE.L    D5,D2                         ; a row for each green value
        SUBQ.W    #1,D2
MAKEITABLE.fillRow:
        MOVE.L    D1,(A0)+                      ; right edge, and left edge of the next row
        MOVE.W    D5,D3                         ; 2 cells in a long word
        LSR.W     #1,D3
        SUBQ.W    #1,D3
MAKEITABLE.fillCells:
        MOVE.L    D0,(A0)+
        DBF       D3,MAKEITABLE.fillCells
        DBF       D2,MAKEITABLE.fillRow
        DBF       D4,MAKEITABLE.fillLayer
        MOVE.W    D1,(A0)+                      ; the cell that the shift left out
        MOVE.W    D6,D4                         ; the last layer, and one row more
        MULU.W    D6,D4
        ADD.L     D6,D4
        SUBQ.W    #1,D4
        LSR.W     #1,D4
MAKEITABLE.fillBottom:
        MOVE.L    D1,(A0)+
        DBF       D4,MAKEITABLE.fillBottom
        ; Make a table that gives the position of a component in the box. It has 256 entries of 4
        ; words: red, green, blue, and a word that is not used. It is in the last $800 bytes of the
        ; queue, because the queue uses that space only after the last use of the table.
        MOVE.L    D6,D4                         ; 2^mitRes values, minus 1
        SUBQ.W    #3,D4
        MOVEQ     #8,D3
        SUB.W     mitRes(A6),D3
        MOVEQ     #1,D5                         ; entries with the same value: 2^(8 - mitRes)
        LSL.W     D3,D5
        SUBQ.W    #1,D5
        MOVE.L    D6,D7                         ; D7 = cells in a layer: the distance of 2 cells on the red axis
        MULU.W    D6,D7
        MOVE.L    D7,D0                         ; red starts with the offset of the first cell that is not edge
        ADD.L     D6,D0
        ADDQ.W    #1,D0
        MOVEQ     #0,D1                         ; green
        MOVEQ     #0,D2                         ; blue
        MOVEA.L   A5,A0
        SUBA.W    #$800,A0
        MOVEA.L   A0,A2                         ; A2 = this table
MAKEITABLE.nextValue:
        MOVE.L    D5,D3
MAKEITABLE.sameValue:
        MOVE.W    D0,(A0)+                      ; red
        MOVE.W    D1,(A0)+                      ; green
        MOVE.W    D2,(A0)+                      ; blue
        ADDQ.W    #2,A0
        DBF       D3,MAKEITABLE.sameValue
        ADD.W     D7,D0                         ; next layer
        ADD.W     D6,D1                         ; next row
        ADDQ.W    #1,D2                         ; next cell
        DBF       D4,MAKEITABLE.nextValue
        ; Put the colors into the box and the queue. A color with the same cell as one before it
        ; becomes hidden. The first and the last color come first, because these are normally white
        ; and black, which a GrafPort uses.
        MOVEA.L   -mitQStart(A6),A4             ; A4 = where the next entry of the queue goes
        ADDQ.W    #2,A4                         ; the queue starts with its second word
        MOVEA.L   ([mitITabH.W,A6,ZA0.W]),A1
        ADDA.L    -mitInfo(A6),A1               ; A1 = the part for the hidden colors
        CLR.W     ITabHidden(A1)                ; no hidden color
        CLR.L     2(A1)                         ; 4 bytes without a use
        MOVEA.L   ([mitCTabH.W,A6,ZA0.W]),A0    ; A0 = the color table
        MOVEQ     #0,D5                         ; first color
        BSR.S     SeedITable
        MOVE.W    ctSize(A0),D5                 ; last color
        BSR.S     SeedITable
        ; The number of the others is ctSize - 1. There is a fault: BLE leaves the routine also for
        ; D4 = 0, thus the second color of a table with 3 colors does not get into the inverse
        ; table.
        MOVE.L    D5,D4
        SUBQ.W    #2,D4                         ; number of colors that remain, minus 1
        BLE.S     SpreadITable
        MOVEQ     #1,D5                         ; second color
MAKEITABLE.nextColor:
        BSR.S     SeedITable
        ADDQ.W    #1,D5
        DBF       D4,MAKEITABLE.nextColor
        BRA.S     SpreadITable

;---------------------------------------------------------------------------------------------------
; SeedITable                                                                                $02544E
;
; Puts one color of the color table into the box and into the queue, for MAKEITABLE. It ignores a
; color with the reserve bit: such a color is for one program, and ITABMATCH does not find it.
;
; In:    D5.L  index of the color
;        A0.L  the color table
;        A1.L  the part for the hidden colors in the inverse table
;        A2.L  the table with the positions of the components
;        A3.L  the box
;        A4.L  where the next entry of the queue goes
;        A5.L  end of the queue
;        A6.L  frame of MAKEITABLE
; Out:   A4.L  where the next entry of the queue goes
; Uses:  D0-D2, A4
; Name:  ours (QUtil of Apple)
; Apple: QuickDraw/ColorMgr.a:655-678
;---------------------------------------------------------------------------------------------------
SeedITable:
        BTST      #reserveBit,ctTable(A0,D5.W*8)
        BNE.S     SeedITable.exit               ; the reserve bit is set
        MOVEQ     #0,D0
        MOVEQ     #0,D1
        MOVE.B    ctTable+rgb+red(A0,D5.W*8),D0 ; the high byte of the component
        MOVE.W    0(A2,D0.W*8),D1               ; its position
        MOVE.B    ctTable+rgb+green(A0,D5.W*8),D0
        ADD.W     2(A2,D0.W*8),D1
        MOVE.B    ctTable+rgb+blue(A0,D5.W*8),D0
        ADD.W     4(A2,D0.W*8),D1               ; D1 = the cell of this color
        MOVE.W    0(A3,D1.L*2),D2               ; what is in it
        BMI.S     SeedITable.newCell            ; negative: no color
        ; A different color has this cell. Put the new color into its ring, after that color.
        MOVE.B    ITabInfo(A1,D2.W),ITabInfo(A1,D5.W)
        MOVE.B    D5,ITabInfo(A1,D2.W)
        ADDQ.W    #1,ITabHidden(A1)             ; one more hidden color
        BRA.S     SeedITable.exit
SeedITable.newCell:
        MOVE.B    D5,ITabInfo(A1,D5.W)          ; a ring of one color
        MOVE.W    D5,0(A3,D1.L*2)
        CMPA.L    A4,A5                         ; end of the queue: go to its start
        BNE.S     SeedITable.queue
        MOVEA.L   -mitQStart(A6),A4
SeedITable.queue:
        MOVE.L    D1,D0
        ADDI.L    #0,D0                         ; the same macro adds a distance below. Here it is 0
        MOVE.W    D0,(A4)+                      ; the cell goes into the queue
SeedITable.exit:
        RTS
SpreadITable:
        ; In Apple's source this is QVille (ColorMgr.a:690).
        ; Move the colors through the box. A1 = where the next entry comes from the queue. D5, D6
        ; and D7 = the distance to a cell beside it on the blue, green and red axis.
        MOVEA.L   -mitQStart(A6),A1
        ADDQ.L    #2,A1
        MOVEQ     #1,D5
        BRA.W     SeedITable.takeNext
SeedITable.spread:
        LEA       0(A3,D1.L*2),A0               ; A0 = the cell from the queue
        MOVE.W    (A0),D4                       ; its color
        BTST      #7,0(A0,D5.L*2)               ; one side on the blue axis: bit 15 = no color. The edge has 0 in this bit
        BEQ.S     SeedITable.blueOther          ; it has a color, or it is edge
        MOVE.W    D4,0(A0,D5.L*2)               ; give it the color
        CMPA.L    A4,A5                         ; end of the queue: go to its start
        BNE.S     SeedITable.queueBlue
        MOVEA.L   -mitQStart(A6),A4
SeedITable.queueBlue:
        MOVE.L    D1,D0                         ; put the cell into the queue
        ADD.L     D5,D0
        MOVE.W    D0,(A4)+
SeedITable.blueOther:
        NEG.L     D5                            ; the other side on the blue axis
        BTST      #7,0(A0,D5.L*2)
        BEQ.S     SeedITable.greenSide
        MOVE.W    D4,0(A0,D5.L*2)
        CMPA.L    A4,A5
        BNE.S     SeedITable.queueBlue2
        MOVEA.L   -mitQStart(A6),A4
SeedITable.queueBlue2:
        MOVE.L    D1,D0
        ADD.L     D5,D0
        MOVE.W    D0,(A4)+
SeedITable.greenSide:
        BTST      #7,0(A0,D6.L*2)               ; one side on the green axis
        BEQ.S     SeedITable.greenOther
        MOVE.W    D4,0(A0,D6.L*2)
        CMPA.L    A4,A5
        BNE.S     SeedITable.queueGreen
        MOVEA.L   -mitQStart(A6),A4
SeedITable.queueGreen:
        MOVE.L    D1,D0
        ADD.L     D6,D0
        MOVE.W    D0,(A4)+
SeedITable.greenOther:
        NEG.L     D6                            ; the other side on the green axis
        BTST      #7,0(A0,D6.L*2)
        BEQ.S     SeedITable.redSide
        MOVE.W    D4,0(A0,D6.L*2)
        CMPA.L    A4,A5
        BNE.S     SeedITable.queueGreen2
        MOVEA.L   -mitQStart(A6),A4
SeedITable.queueGreen2:
        MOVE.L    D1,D0
        ADD.L     D6,D0
        MOVE.W    D0,(A4)+
SeedITable.redSide:
        BTST      #7,0(A0,D7.L*2)               ; one side on the red axis
        BEQ.S     SeedITable.redOther
        MOVE.W    D4,0(A0,D7.L*2)
        CMPA.L    A4,A5
        BNE.S     SeedITable.queueRed
        MOVEA.L   -mitQStart(A6),A4
SeedITable.queueRed:
        MOVE.L    D1,D0
        ADD.L     D7,D0
        MOVE.W    D0,(A4)+
SeedITable.redOther:
        NEG.L     D7                            ; the other side on the red axis
        BTST      #7,0(A0,D7.L*2)
        BEQ.S     SeedITable.takeNext
        MOVE.W    D4,0(A0,D7.L*2)
        CMPA.L    A4,A5
        BNE.S     SeedITable.queueRed2
        MOVEA.L   -mitQStart(A6),A4
SeedITable.queueRed2:
        MOVE.L    D1,D0
        ADD.L     D7,D0
        MOVE.W    D0,(A4)+
        MOVEQ     #0,D1
        ; Get the next cell from the queue. D1 = 0 if the queue is empty. The cell with the number 0
        ; is edge, thus the queue does not have it.
SeedITable.takeNext:
        CMPA.L    A1,A5                         ; end of the queue: go to its start
        BNE.S     SeedITable.testEmpty
        MOVEA.L   -mitQStart(A6),A1
SeedITable.testEmpty:
        CMPA.L    A4,A1
        BNE.S     SeedITable.take
        MOVEQ     #0,D1                         ; empty: the box is complete
        BRA.S     SeedITable.test
SeedITable.take:
        MOVE.W    (A1)+,D1
SeedITable.test:
        BNE.W     SeedITable.spread
        ; Copy the box into the inverse table, as bytes and without the edges.
        MOVEA.L   mitITabH(A6),A0
        MOVEA.L   (A0),A0
        MOVEA.L   ([mitCTabH.W,A6,ZA0.W]),A2
        MOVE.L    ctSeed(A2),(A0)+
        MOVE.W    mitRes(A6),(A0)+
        MOVE.L    -mitCubeSize(A6),D0
        LSR.L     #1,D0                         ; number of cells
        SUBQ.W    #1,D0
        MOVEA.L   -mitCubeH(A6),A2
        MOVEA.L   (A2),A2
SeedITable.pack:
        MOVE.W    (A2)+,D1
        CMPI.W    #$7FFF,D1
        BEQ.S     SeedITable.packNext           ; edge
        MOVE.B    D1,(A0)+
SeedITable.packNext:
        DBF       D0,SeedITable.pack
        MOVEA.L   -mitCubeH(A6),A0
        _DisposHandle
        MOVEA.L   -mitQStart(A6),A0
        _DisposPtr
        MOVE.L    -mitZone(A6),TheZone
MakeITableExit:
        ; In Apple's source this is MITDone (ColorMgr.a:787).
        MOVEM.L   (SP)+,D3-D7/A2-A5
        UNLK      A6
        RTD       #$A
MakeITableFail:
        ; In Apple's source this is MakeIErr (ColorMgr.a:794).
        ; No memory for the queue or the box: D0 = cTempMemErr. A patch of Apple gives this error in
        ; QDErr and does not stop the system (Patches/PatchIIROM.a:638-639).
        JSR       ([$1524.W,ZA0,ZA0.W])         ; _SysError
