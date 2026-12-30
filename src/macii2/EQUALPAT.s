; EQUALPAT.s
; Compares two color patterns: their pixels, type, 8 bytes, PixMap and colors
; $020A9C-$020B38
;
; The start of StdComment.s also tells about this file.
;
; FAULTS. EQUALPAT has a fault.

;---------------------------------------------------------------------------------------------------
; EQUALPAT                                                                                  $020A9C
;
; Compares two color patterns: their pixels, type, 8 bytes, PixMap and colors. The pixels come
; first, because they are different most of the time.
;
; It does not compare the seed of the color table. Two tables with the same colors can have
; different seeds.
;
; FUNCTION EqualPat(srcPat, dstPat: PixPatHandle): BOOLEAN
;
; There is a fault in the test of the 8 bytes. It compares bytes 6 and 7 of the first pattern with
; bytes 4 and 5 of the second pattern. Thus the result is 0 for a pattern with itself, if these two
; parts are different. The picture then gets the same pattern again.
;
; In:    8(SP).L   the first pattern
;        4(SP).L   the second pattern
; Out:   $C(SP).B  1 = equal, 0 = not equal. The caller makes the room
; Uses:  D0-D2, A0, A1
; Map:   EQUALPAT
; Apple: QuickDraw/Pictures.a:3457-3542
;---------------------------------------------------------------------------------------------------
EQUALPAT:
        LINK.W    A6,#0
        MOVEM.L   A3-A4,-(SP)
        CLR.B     eqpResult(A6)                 ; not equal
        MOVEA.L   eqpDst(A6),A4
        MOVEA.L   (A4),A0
        MOVEA.L   patData(A0),A0
        MOVEA.L   (A0),A1                       ; A1 = the pixels of the second pattern
        _GetHandleSize
        MOVE.L    D0,D2
        MOVEA.L   eqpSrc(A6),A3
        MOVEA.L   (A3),A0
        MOVEA.L   patData(A0),A0
        _GetHandleSize
        CMP.L     D0,D2
        BNE.S     EQUALPAT.DONE                 ; the sizes are different
        LSR.L     #1,D0                         ; words
        SUBQ.W    #1,D0
        MOVEA.L   (A0),A0                       ; A0 = the pixels of the first pattern
EQUALPAT.pixels:
        CMPM.W    (A0)+,(A1)+
        BNE.S     EQUALPAT.DONE
        DBF       D0,EQUALPAT.pixels
        MOVEA.L   (A3),A0
        MOVEA.L   (A4),A1
        CMPM.W    (A0)+,(A1)+                   ; patType
        BNE.S     EQUALPAT.DONE
        ; The addresses are 2 bytes after the start of the records now.
        MOVE.L    pat1Data-2(A0),D0
        CMP.L     pat1Data-2(A1),D0
        BNE.S     EQUALPAT.DONE
        MOVE.L    pat1Data+2(A0),D1             ; bytes 4 to 7
        ; The low word of D1 has bytes 6 and 7 of the pattern. The word in memory has bytes 4 and 5:
        ; the fault.
        CMP.W     pat1Data+2(A1),D1
        BNE.S     EQUALPAT.DONE
        ; The PixMaps, from rowBytes up to the color table.
        MOVEA.L   (A0),A0                       ; patMap, a handle
        MOVEA.L   (A0),A0
        MOVEA.L   (A1),A1
        MOVEA.L   (A1),A1
        CMPM.L    (A0)+,(A1)+                   ; not the base address
        MOVE.W    #(pmTable-pmRowBytes)/2-1,D0
EQUALPAT.fields:
        CMPM.W    (A0)+,(A1)+
        BNE.S     EQUALPAT.DONE
        DBF       D0,EQUALPAT.fields
        ; The color tables.
        MOVEA.L   (A0),A0                       ; pmTable, a handle
        MOVEA.L   (A0),A0
        MOVEA.L   (A1),A1
        MOVEA.L   (A1),A1
        CMPM.L    (A0)+,(A1)+                   ; not the seed
        CMPM.W    (A0)+,(A1)+                   ; the flags
        BNE.S     EQUALPAT.DONE
        MOVE.W    (A0)+,D0                      ; ctSize, the entries - 1
        CMP.W     (A1)+,D0
        BNE.S     EQUALPAT.DONE
EQUALPAT.colors:
        CMPM.L    (A0)+,(A1)+                   ; index and red
        BNE.S     EQUALPAT.DONE
        CMPM.L    (A0)+,(A1)+                   ; green and blue
        BNE.S     EQUALPAT.DONE
        DBF       D0,EQUALPAT.colors
        MOVE.B    #1,eqpResult(A6)              ; equal
EQUALPAT.DONE:
        MOVEM.L   (SP)+,A3-A4
        UNLK      A6
        RTD       #8
