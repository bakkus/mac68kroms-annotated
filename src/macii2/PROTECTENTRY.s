; PROTECTENTRY.s
; Sets or clears the protect bit or the reserve bit of a color in the color table of TheGDevice
; $025B92-$025C0A
;
; The start of UPDATEPIXMAP.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PROTECTENTRY                                                                              $025B92
;
; Sets or clears the protect bit of a color in the color table of TheGDevice. SETENTRIES does not
; change a protected color.
;
; PROCEDURE ProtectEntry(index: INTEGER; protect: BOOLEAN)
;
; In:    6(SP).W  the index
;        4(SP).B  1 = protect, 0 = do not
; Out:   QDErr  0, cRangeErr = index too large, cProtectErr = the bit is 1 and the call sets it
; Uses:  D0, D2, A0
; Apple: QuickDraw/ColorMgr.a:2110-2126
;---------------------------------------------------------------------------------------------------
PROTECTENTRY:
        MOVEQ     #protectBit,D2
        BSR.S     SetTableBit
PROTECTENTRY.exit:
        RTD       #4
TableBitProtErr:
        ; In Apple's source this is ProtErr (ColorMgr.a:2118).
        ; SetTableBit comes here after an error. The return address of SetTableBit is on the stack.
        ; The code removes it and returns from PROTECTENTRY or RESERVEENTRY, which have the same
        ; arguments.
        MOVE.W    #cProtectErr,QDErr
        BRA.S     PROTECTENTRY.leave
TableBitRangeErr:
        ; In Apple's source this is RangeErr (ColorMgr.a:2122).
        MOVE.W    #cRangeErr,QDErr
PROTECTENTRY.leave:
        ADDQ.W    #4,SP
        BRA.S     PROTECTENTRY.exit

;---------------------------------------------------------------------------------------------------
; SetTableBit                                                                               $025BAC
;
; Sets or clears a bit of an entry in the color table of TheGDevice, for PROTECTENTRY and
; RESERVEENTRY.
;
; In:    D2.L      number of the bit in the first byte of the value field: 7 = protect, 6 = reserve
;        10(SP).W  the index, the argument of the caller
;        8(SP).B   1 = set, 0 = clear, the argument of the caller
; Out:   A0.L  the color table
;        D0.W  the index
;        After an error it does not return to its caller, but to the caller of that routine
; Uses:  D0, A0
; Name:  ours (CTCommon of Apple)
; Apple: QuickDraw/ColorMgr.a:2137-2153
;---------------------------------------------------------------------------------------------------
SetTableBit:
        CLR.W     QDErr
        MOVEA.L   ([TheGDevice.W,ZA0,ZA0.W]),A0
        MOVEA.L   ([gdPMap.W,A0,ZA0.W]),A0
        MOVEA.L   ([pmTable.W,A0,ZA0.W]),A0
        MOVE.W    $A(SP),D0                     ; index
        CMP.W     ctSize(A0),D0
        BGT.S     TableBitRangeErr              ; the index is too large
        TST.B     8(SP)
        BEQ.S     SetTableBit.clear             ; clear the bit
        BTST      D2,ctTable(A0,D0.W*8)
        BNE.S     TableBitProtErr               ; it is 1 already: an error
        BSET      D2,ctTable(A0,D0.W*8)
        BRA.S     SetTableBit.exit
SetTableBit.clear:
        BCLR      D2,ctTable(A0,D0.W*8)
SetTableBit.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; RESERVEENTRY                                                                              $025BE4
;
; Sets or clears the reserve bit of a color in the color table of TheGDevice. Color2Index does not
; find a reserved color, and in SETENTRIES only its owner can change it.
;
; PROCEDURE ReserveEntry(index: INTEGER; reserve: BOOLEAN)
;
; The inverse table must not have a reserved color. Thus the color table gets a new seed, and
; ITABMATCH makes the inverse table again.
;
; In:    6(SP).W  the index
;        4(SP).B  1 = reserve, 0 = do not
; Out:   QDErr  0, cRangeErr = index too large, cProtectErr = the bit is 1 and the call sets it
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/ColorMgr.a:2167-2181
;---------------------------------------------------------------------------------------------------
RESERVEENTRY:
        MOVEQ     #reserveBit,D2
        BSR.S     SetTableBit
        TST.B     4(SP)
        BEQ.S     RESERVEENTRY.newSeed          ; clear: the owner stays
        MOVE.W    ctTable(A0,D0.W*8),D1         ; D1 has no use
        MOVEA.L   ([TheGDevice.W,ZA0,ZA0.W]),A1
        MOVE.B    gdID+1(A1),ctTable+1(A0,D0.W*8) ; the owner, the low byte
RESERVEENTRY.newSeed:
        CLR.L     -(SP)                         ; space for the result
        JSR       GETCTSEED(PC)
        MOVE.L    (SP)+,ctSeed(A0)
        RTD       #4
