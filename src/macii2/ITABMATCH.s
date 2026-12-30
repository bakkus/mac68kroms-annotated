; ITABMATCH.s
; Finds the index of a near color in the color table of TheGDevice, with the inverse table
; $0255BE-$0256C6
;
; The start of UPDATEPIXMAP.s also tells about this file.
;
; FAULTS. ITABMATCH has faults.

;---------------------------------------------------------------------------------------------------
; ITABMATCH                                                                                 $0255BE
;
; Finds the index of a near color in the color table of TheGDevice, with the inverse table.
; Color2Index calls it if no routine of a program gave a result.
;
; The result is not always the nearest color. The routine compares only the colors of one
; ring. With 4 bits, a gray of $0FFF can get a gray of $0000, also if the table has $1000.
;
; FUNCTION ITabMatch(myColor: RGBColor; VAR matchPos: LONGINT): BOOLEAN
;
; If the color table changed, its seed is different from that in the inverse table. Then the routine
; first makes the inverse table again. The table gives a color, but more colors can be in the same
; entry. Thus the routine goes through the ring of this color (MAKEITABLE) and selects the nearest
; one. The distance is the largest of the 3 differences.
;
; There is a fault in the distance: a difference is a signed word. If a component is more than $7FFF
; from the color in the table, the result is 65536 minus the true difference, and the color looks
; near. This has an effect only if the entry has hidden colors.
;
; In:    8(SP).L   address of the RGBColor
;        4(SP).L   address of a long word for the index
; Out:   12(SP).B  1 = the index is there, 0 = the inverse table was old and MAKEITABLE failed
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/ColorMgr.a:1020-1183. Later: a failed MAKEITABLE does not matter, and a fast way
;        for grays
;---------------------------------------------------------------------------------------------------
ITABMATCH:
        LINK.W    A6,#-itmEnd
        MOVE.L    A2,-(SP)
        CLR.B     itmResult(A6)                 ; no result until now
        MOVEA.L   ([TheGDevice.W,ZA0,ZA0.W]),A2 ; A2 = the device
        MOVEA.L   ([gdPMap.W,A2,ZA0.W]),A1
        MOVEA.L   pmTable(A1),A0                ; A0 = handle of its color table
        MOVE.L    ([A0,ZA0.W]),D1               ; D1 = ctSeed
        MOVE.L    ([gdITable.W,A2,ZA0.W]),D0    ; D0 = the inverse table
        CMP.L     (ZA0,D0.L),D1                 ; the seed at its start
        BEQ.S     ITABMATCH.tableOk             ; the inverse table is good
        MOVE.L    A0,-(SP)
        MOVE.L    gdITable(A2),-(SP)
        MOVE.W    gdResPref(A2),-(SP)
        JSR       ([$16E4.W,ZA0,ZA0.W])         ; _MakeITable
        TST.W     QDErr
        BNE.W     ITABMATCH.MtchEnd             ; an error: no result
        ; MAKEITABLE gets and moves memory. If the block of the device moved, A2 is not good here. A
        ; later version reads the handle again (QuickDraw/ColorMgr.a:1054).
        MOVE.L    ([gdITable.W,A2,ZA0.W]),D0
ITABMATCH.tableOk:
        MOVEA.L   D0,A0
        MOVE.W    iTabRes(A0),D2
        ; Make the index of the entry from the high bits of red, green and blue.
        MOVEA.L   itmColor(A6),A1
        BFEXTU    red(A1){0:D2},D0              ; red
        LSL.L     D2,D0
        BFEXTU    green(A1){0:D2},D1            ; green
        OR.L      D1,D0
        LSL.L     D2,D0
        BFEXTU    blue(A1){0:D2},D1             ; blue
        OR.L      D1,D0
        MOVE.B    iTTable(A0,D0.W),D1           ; D1 = the color for this entry
        MOVEQ     #1,D0                         ; 2^(3 * res), the size of the table
        LSL.L     D2,D0
        LSL.L     D2,D0
        LSL.L     D2,D0
        LEA       iTTable(A0,D0.L),A1           ; A1 = the part for the hidden colors
        CMP.B     ITabInfo(A1,D1.W),D1          ; does it point to itself?
        BEQ.S     ITABMATCH.FoundIt             ; yes: no hidden color
        ; Look through the ring. A0 = the color, A2 = the color table, D1 = the index.
        MOVEA.L   itmColor(A6),A0
        MOVEA.L   ([TheGDevice.W,ZA0,ZA0.W]),A2
        MOVEA.L   ([gdPMap.W,A2,ZA0.W]),A2
        MOVEA.L   ([pmTable.W,A2,ZA0.W]),A2
        MOVE.W    D1,-itmBest(A6)
        MOVE.W    D1,-itmEnd(A6)
        MOVE.W    #$7FFF,-itmDist(A6)           ; the largest signed word
ITABMATCH.Repeatr:
        MOVE.W    ctTable+rgb+red(A2,D1.W*8),D0 ; compare with this color
        SUB.W     red(A0),D0
        BPL.S     ITABMATCH.redOk
        NEG.W     D0
ITABMATCH.redOk:
        MOVE.W    ctTable+rgb+green(A2,D1.W*8),D2
        SUB.W     green(A0),D2
        BPL.S     ITABMATCH.greenOk
        NEG.W     D2
ITABMATCH.greenOk:
        CMP.W     D2,D0
        BGE.S     ITABMATCH.blue
        MOVE.W    D2,D0                         ; the larger one
ITABMATCH.blue:
        MOVE.W    ctTable+rgb+blue(A2,D1.W*8),D2
        SUB.W     blue(A0),D2
        BPL.S     ITABMATCH.blueOk
        NEG.W     D2
ITABMATCH.blueOk:
        CMP.W     D2,D0
        BGE.S     ITABMATCH.compare
        MOVE.W    D2,D0                         ; the larger one
ITABMATCH.compare:
        TST.W     D0
        BEQ.S     ITABMATCH.FoundIt             ; the same color: stop here
        CMP.W     -itmDist(A6),D0
        BGE.S     ITABMATCH.NotBest             ; not nearer
        MOVE.W    D0,-itmDist(A6)
        MOVE.W    D1,-itmBest(A6)
ITABMATCH.NotBest:
        MOVE.B    ITabInfo(A1,D1.W),D1          ; the next color of the ring
        CMP.W     -itmEnd(A6),D1
        BNE.S     ITABMATCH.Repeatr
        MOVE.W    -itmBest(A6),D1
ITABMATCH.FoundIt:
        MOVEA.L   itmMatch(A6),A0
        EXT.L     D1
        MOVE.L    D1,(A0)
        MOVE.B    #1,itmResult(A6)
ITABMATCH.MtchEnd:
        MOVEA.L   (SP)+,A2
        UNLK      A6
        RTD       #8
