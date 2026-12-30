; SETENTRIES.s
; Changes colors in the color table of TheGDevice and in its video card
; $0258EE-$025A14
;
; The start of UPDATEPIXMAP.s also tells about this file.
;
; FAULTS. SETENTRIES has a fault.

;---------------------------------------------------------------------------------------------------
; SETENTRIES                                                                                $0258EE
;
; Changes colors in the color table of TheGDevice and in its video card.
;
; PROCEDURE SetEntries(start, count: INTEGER; aTable: CSpecArray)
;
; The routine has 2 modes. With start of 0 or more, the colors go into the entries from start on.
; With start = -1, the value field of each ColorSpec gives the index of its entry.
;
; First the routine tests all entries. If one of them gives an error, the table does not change. An
; entry with the protect bit gives an error. An entry with the reserve bit can change only if its
; owner is the program that calls. The device has the ID of this program in gdID. Then the driver of
; the card gets the new colors. If the driver accepts them, the color table gets them too, with gdID
; as the owner. The table then gets a new seed, thus ITABMATCH makes the inverse table again.
;
; There is a fault with start = -1: the test uses only the low byte of the value field, but the copy
; uses the full word. If the high byte is not 0, the test does not see it, and the routine writes to
; an address that is not in the table.
;
; In:    10(SP).W  start, or -1
;        8(SP).W   count, the number of colors minus 1
;        4(SP).L   address of the ColorSpecs
; Out:   QDErr  cDevErr = the device has no table that can change, cRangeErr = no such entry,
;               cProtectErr = the entry is protected or of a different program, or the error of the
;               driver.
;               No change if there is no error
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/ColorMgr.a:1717-1868. Later: it also sets a flag for the Palette Manager
;---------------------------------------------------------------------------------------------------
SETENTRIES:
        LINK.W    A6,#-sceParms
        MOVEM.L   D3/A2,-(SP)
        MOVEA.L   ([TheGDevice.W,ZA0,ZA0.W]),A0
        MOVE.W    gdID(A0),D2                   ; D2 = the ID of the program
        CMPI.W    #clutType,gdType(A0)
        BNE.W     SETENTRIES.SEDevErr           ; its colors cannot change
        MOVEA.L   ([gdPMap.W,A0,ZA0.W]),A0
        MOVEA.L   ([pmTable.W,A0,ZA0.W]),A2     ; A2 = the color table
        MOVE.W    sceCount(A6),D1
        MOVE.W    sceStart(A6),D0
        BMI.S     SETENTRIES.IndexMode          ; -1: each color has its index
        ; Test the entries, from the last to the first.
SETENTRIES.SeqMode:
        ADD.W     D1,D0
        CMP.W     ctSize(A2),D0
        BGT.S     SETENTRIES.RangeErr           ; the last is after the end of the table
SETENTRIES.testEntry:
        BTST      #protectBit,ctTable(A2,D0.W*8)
        BNE.S     SETENTRIES.ProtError          ; protected
        BTST      #reserveBit,ctTable(A2,D0.W*8)
        BEQ.S     SETENTRIES.entryOk            ; free
        CMP.B     ctTable+1(A2,D0.W*8),D2       ; the owner, the low byte of the value field
        BNE.S     SETENTRIES.ProtError          ; a different program
SETENTRIES.entryOk:
        SUBQ.W    #1,D0
        DBF       D1,SETENTRIES.testEntry
        BRA.S     SETENTRIES.OKFine
SETENTRIES.RangeErr:
        MOVE.W    #cRangeErr,D0
        BRA.W     SETENTRIES.SEError
SETENTRIES.ProtError:
        MOVE.W    #cProtectErr,D0
        BRA.W     SETENTRIES.SEError
        ; The same test for start = -1. The index is in each ColorSpec.
SETENTRIES.IndexMode:
        MOVEA.L   sceTable(A6),A0
SETENTRIES.testNext:
        MOVE.W    value(A0),D0
        ANDI.W    #$FF,D0                       ; only the low byte
        CMP.W     ctSize(A2),D0
        BGT.S     SETENTRIES.RangeErr
        BTST      #protectBit,ctTable(A2,D0.W*8)
        BNE.S     SETENTRIES.ProtError          ; protected
        BTST      #reserveBit,ctTable(A2,D0.W*8)
        BEQ.S     SETENTRIES.indexOk            ; free
        CMP.B     ctTable+1(A2,D0.W*8),D2       ; the owner
        BNE.S     SETENTRIES.ProtError          ; a different program
SETENTRIES.indexOk:
        ADDQ.W    #colorSpecSize,A0
        DBF       D1,SETENTRIES.testNext
        ; Give the colors to the driver of the card, with the control call 3. The flag $200 makes it
        ; immediate: the call does not wait in the queue of the driver.
SETENTRIES.OKFine:
        MOVE.W    sceStart(A6),csStart-sceParms(A6)
        MOVE.W    sceCount(A6),csCount-sceParms(A6)
        MOVE.L    sceTable(A6),csTable-sceParms(A6)
        CLR.L     ioCompletion-scePB(A6)        ; no completion routine
        CLR.W     ioVRefNum-scePB(A6)           ; not a volume
        MOVEA.L   ([TheGDevice.W,ZA0,ZA0.W]),A1
        MOVE.W    gdRefNum(A1),ioRefNum-scePB(A6)
        MOVE.W    #cscSetEntries,csCode-scePB(A6)
        LEA       -sceParms(A6),A1
        MOVE.L    A1,csParam-scePB(A6)
        LEA       -scePB(A6),A0
        _Control  +$200
        TST.W     D0
        BNE.S     SETENTRIES.SEError            ; the driver gives an error: do not change the table
        ; Put the colors into the color table. The bits for protect and reserve do not change.
        MOVEA.L   sceTable(A6),A0
        MOVE.W    sceCount(A6),D0
        MOVE.W    sceStart(A6),D1
        BMI.S     SETENTRIES.InstIndex          ; -1: each color has its index
        LEA       ctTable(A2,D1.W*8),A1
SETENTRIES.nextColor:
        ADDQ.W    #1,A1                         ; not the byte with the 2 bits
        MOVE.B    D2,(A1)+                      ; the owner
        MOVE.L    (A0)+,D3                      ; the value field, not used, and red
        MOVE.W    D3,(A1)+
        MOVE.L    (A0)+,(A1)+                   ; green and blue
        DBF       D0,SETENTRIES.nextColor
        BRA.S     SETENTRIES.FinishUp
SETENTRIES.InstIndex:
        MOVE.W    (A0)+,D3                      ; the index, all 16 bits
        MOVE.B    D2,ctTable+1(A2,D3.W*8)       ; the owner
        MOVE.W    (A0)+,ctTable+rgb+red(A2,D3.W*8)
        MOVE.L    (A0)+,ctTable+rgb+green(A2,D3.W*8) ; green and blue
        DBF       D0,SETENTRIES.InstIndex
SETENTRIES.FinishUp:
        CLR.L     -(SP)                         ; space for the result
        JSR       GETCTSEED(PC)
        MOVE.L    (SP)+,ctSeed(A2)
        MOVE.L    MinusOne,LastSPExtra          ; -1: the Font Manager discards its color fonts and width tables
SETENTRIES.SEDone:
        MOVEM.L   (SP)+,D3/A2
        UNLK      A6
        RTD       #8
SETENTRIES.SEDevErr:
        MOVE.W    #cDevErr,D0
SETENTRIES.SEError:
        MOVE.W    D0,QDErr
        BRA.S     SETENTRIES.SEDone
