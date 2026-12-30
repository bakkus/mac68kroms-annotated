; GETPM1DEEP.s
; Reads the pixels of a BitMap or a PixMap from the picture and makes a bitmap with 1 bit for each
; pixel
; $0261FA-$026376
;
; The start of GetUByte.s also tells about this file.
;
; FAULTS. GETPM1DEEP has a fault.

;---------------------------------------------------------------------------------------------------
; GETPM1DEEP                                                                                $0261FA
;
; Reads the pixels of a BitMap or a PixMap from the picture and makes a bitmap with 1 bit for each
; pixel.
;
; A row of 8 bytes or more is packed. Its size is before it: 1 byte, or a word if rowBytes is more
; than 250. The rows of a BitMap go directly into the block. The rows of a PixMap first go to a
; buffer on the stack, and MapRow changes them. If a PixMap has 1 bit for each pixel and 0 is white
; and 1 black, the rows also go directly into the block.
;
; There is a fault in this last case for a PixMap with less than 8 bytes for a row. The routine
; reads these rows into the buffer, but no code copies them into the block. The bitmap then shows
; the data that the heap had there before.
;
; PROCEDURE GetPM1Deep(src: Ptr; table: Ptr; data: Handle; rowBytes: INTEGER)
;
; In:    14(SP).L  address of the PixMap or BitMap. Its baseAddr has no value at this time
;        10(SP).L  the table of CTBitMap. It has no use for a BitMap
;        6(SP).L   the block for the bits. It has a lock and the correct size
;        4(SP).W   rowBytes of the new bitmap
;        (A5).L    address of the QuickDraw globals
; Out:   the bits in the block
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Map:   GETPM1DEEP
; Apple: QuickDraw/Classic/Pictures.m.a:2196-2334
;---------------------------------------------------------------------------------------------------
GETPM1DEEP:
        LINK.W    A6,#-gp1MustMap
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVE.L    SP,-gp1SaveSP(A6)
        MOVEA.L   gp1Dst(A6),A2                 ; A2 = the PixMap or BitMap
        MOVEA.L   gp1Data(A6),A0
        MOVE.L    (A0),-gp1Out(A6)
        MOVE.W    bounds+bottom(A2),D7
        SUB.W     bounds(A2),D7                 ; D7 = number of rows
        MOVE.W    rowBytes(A2),D5
        SMI       -gp1MustMap(A6)               ; bit 15: a PixMap
        ANDI.W    #rbMask,D5                    ; D5 = bytes for a row in the picture
        ; D6 = space for a packed row. _PackBits can make it larger by 1 byte for each 127 bytes.
        ; The code takes 1 byte for each 64 bytes, and an even number.
        MOVE.W    D5,D6
        ADDI.W    #$3F,D6
        LSR.W     #6,D6
        ADDQ.W    #1,D6
        BCLR      #0,D6
        ADD.W     D5,D6
        CMPI.W    #8,D5
        BGE.S     GETPM1DEEP.DOUNPACK           ; the rows are packed
        TST.W     rowBytes(A2)
        BPL.W     GETPM1DEEP.NOPACK             ; a BitMap with short rows: read all rows in one call
GETPM1DEEP.DOUNPACK:
        TST.B     -gp1MustMap(A6)
        BEQ.S     GETPM1DEEP.GETBUF
        MOVE.W    pixelSize(A2),D4              ; D4 = bits for each pixel
        MOVE.W    D4,D0
        LSL.W     #1,D0
        NEG.W     D0
        _GetMaskTable                           ; A0 = MASKTAB. Word n from the end of its left masks has 1 in the last n bits
        MOVE.W    16*2*2(A0,D0.W),D3            ; D3 = the mask for 1 pixel
        MOVEA.L   gp1Table(A6),A4               ; A4 = the table
        CMPI.W    #1,D4
        BNE.S     GETPM1DEEP.GETBUF             ; more than 1 bit: change the pixels
        CMPI.W    #1,(A4)                       ; 0 stays 0, and 1 stays 1?
        SNE       -gp1MustMap(A6)
GETPM1DEEP.GETBUF:
        SUBA.W    D5,SP                         ; for the unpacked row
        SUBA.W    D6,SP                         ; for the packed row
        MOVE.L    SP,-gp1PackBuf(A6)
        MOVE.L    -gp1Out(A6),-gp1DstPtr(A6)    ; the rows go into the block. For a PixMap, this changes below
        BRA.S     GETPM1DEEP.START1
        ; Read a row. D0 = its size in the picture.
GETPM1DEEP.MORE1:
        CMPI.W    #8,D5
        BGE.S     GETPM1DEEP.packed
        MOVE.W    D5,D0                         ; not packed
        BRA.S     GETPM1DEEP.readRow
GETPM1DEEP.packed:
        CMPI.W    #$FA,D5
        BGT.S     GETPM1DEEP.wordSize           ; more than 250 bytes: the size is a word
        JSR       GetUByte(PC)
        BRA.S     GETPM1DEEP.readRow
GETPM1DEEP.wordSize:
        JSR       GetWord(PC)
GETPM1DEEP.readRow:
        MOVEA.L   -gp1PackBuf(A6),A0
        MOVE.L    A0,-(SP)
        MOVE.L    A0,-gp1SrcPtr(A6)
        TST.B     -gp1MustMap(A6)
        BPL.S     GETPM1DEEP.NOTMAP
        ADDA.W    D6,A0                         ; the second buffer
        MOVE.L    A0,-gp1DstPtr(A6)
GETPM1DEEP.NOTMAP:
        MOVE.W    D0,-(SP)
        JSR       GETPICDATA(PC)
        MOVEA.L   -gp1PackBuf(A6),A0
        CMPI.W    #8,D5
        BLT.S     GETPM1DEEP.unpacked           ; not packed: A0 = the row
        PEA       -gp1SrcPtr(A6)
        PEA       -gp1DstPtr(A6)                ; _UnpackBits moves it to the next row
        MOVE.W    D5,-(SP)
        _UnpackBits
        MOVEA.L   -gp1PackBuf(A6),A0
        ADDA.W    D6,A0                         ; A0 = the unpacked row
GETPM1DEEP.unpacked:
        TST.B     -gp1MustMap(A6)
        BEQ.S     GETPM1DEEP.START1             ; the fault: a short row stays in the buffer
        JSR       MapRow(PC)
GETPM1DEEP.START1:
        DBF       D7,GETPM1DEEP.MORE1           ; are there more rows?
        BRA.S     GETPM1DEEP.done
GETPM1DEEP.NOPACK:
        MULU.W    D7,D5                         ; bytes of all rows
        MOVE.L    -gp1Out(A6),-(SP)
        MOVE.W    D5,-(SP)
        JSR       GETPICDATA(PC)
GETPM1DEEP.done:
        MOVEA.L   -gp1SaveSP(A6),SP             ; removes the buffers
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$E,SP                        ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; MapRow                                                                                    $0262FC
;
; Changes one row of a PixMap to 1 bit for each pixel. The table of CTBitMap gives the bit for each
; value. The routine makes a word with 16 bits and then writes it. There is a faster loop for 8 bits
; for each pixel.
;
; In:    A0.L  the row, unpacked
;        A2.L  the PixMap
;        A4.L  the table of CTBitMap
;        D3.W  the mask for 1 pixel
;        D4.W  bits for each pixel
;        A6    the frame of GETPM1DEEP
; Out:   gp1Out  the address of the next row
; Uses:  D0-D2, D5-D7, A0, A1. D5 to D7 keep only their low words
; Name:  Apple, Pictures.m.a:2342
; Apple: QuickDraw/Classic/Pictures.m.a:2342-2417
;---------------------------------------------------------------------------------------------------
MapRow:
        MOVEM.W   D5-D7,-(SP)
        MOVE.W    bounds+right(A2),D7
        SUB.W     bounds+left(A2),D7            ; D7 = number of pixels
        MOVEA.L   -gp1Out(A6),A1
        CMPI.W    #8,D4                         ; 8 bits
        BEQ.S     MapRow.EIGHTLOOP
MapRow.NEXTOUTWORD:
        MOVEQ     #$10,D6                       ; D6 = free bits in the output word
        MOVEQ     #0,D2                         ; D2 = the output word
MapRow.NEXTINWORD:
        MOVEQ     #$10,D1                       ; D1 = bits in the input word
        MOVE.W    (A0)+,D5
MapRow.NEXTPIX:
        ROL.W     D4,D5                         ; the next pixel to the right side
        MOVE.W    D5,D0
        AND.W     D3,D0
        LSL.W     #1,D2
        OR.B      0(A4,D0.W),D2                 ; its bit
        SUBQ.W    #1,D7
        SUBQ.W    #1,D6
        SUB.W     D4,D1
        BGT.S     MapRow.NEXTPIX                ; one more pixel in this word
        TST.W     D7
        BLE.S     MapRow.lastWord               ; the end of the row
        TST.W     D6
        BGT.S     MapRow.NEXTINWORD             ; there is space in the output word
        MOVE.W    D2,(A1)+
        BRA.S     MapRow.NEXTOUTWORD
MapRow.lastWord:
        LSL.W     D6,D2                         ; the bits start at the left
        MOVE.W    D2,(A1)+
        MOVEQ     #0,D0
        MOVE.W    gp1RowBytes(A6),D0
        ADD.L     D0,-gp1Out(A6)
        BRA.S     MapRow.SHRUNK
MapRow.EIGHTLOOP:
        MOVEQ     #0,D0
MapRow.nextWord8:
        MOVEQ     #$F,D6                        ; D6 = free bits - 1
        MOVEQ     #0,D2
MapRow.nextPixel8:
        MOVE.B    (A0)+,D0
        LSL.W     #1,D2
        OR.B      0(A4,D0.W),D2                 ; its bit
        SUBQ.W    #1,D7
        BLE.S     MapRow.lastWord8              ; the end of the row
        DBF       D6,MapRow.nextPixel8
        MOVE.W    D2,(A1)+
        BRA.S     MapRow.nextWord8
MapRow.lastWord8:
        LSL.W     D6,D2
        MOVE.W    D2,(A1)+
        MOVE.W    gp1RowBytes(A6),D0
        ADD.L     D0,-gp1Out(A6)
MapRow.SHRUNK:
        MOVEM.W   (SP)+,D5-D7
        RTS
