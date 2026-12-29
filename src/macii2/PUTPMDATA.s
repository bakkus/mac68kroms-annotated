; PUTPMDATA.s
; Adds the pixels of a PixMap or BitMap to the open picture, row by row
; $020E48-$020EF2
;
; The start of StdComment.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PUTPMDATA                                                                                 $020E48
;
; Adds the pixels of a PixMap or BitMap to the open picture, row by row. GETPMDATA tells the form of
; the data. In memory the rows can have more bytes than rowBytes. The rest of such a row does not go
; into the picture.
;
; PROCEDURE PutPMData(map, data: Ptr; oldRowBytes: INTEGER)
;
; In:    $A(SP).L  address of the PixMap or BitMap. rowBytes is the size of a row in the picture
;        6(SP).L   address of the pixels
;        4(SP).W   bytes from one row to the next in memory
;        (A5).L    address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Map:   PUTPMDATA
; Apple: QuickDraw/Pictures.a:4383-4487
;---------------------------------------------------------------------------------------------------
PUTPMDATA:
        LINK.W    A6,#-pmdSaveSP
        MOVEM.L   D4-D7/A2-A3,-(SP)
        MOVE.L    SP,-pmdSaveSP(A6)
        MOVEA.L   ppdPixMap(A6),A2
        MOVEA.L   ppdData(A6),A3                ; A3 = the row in memory
        MOVE.W    ppdRow(A6),D4
        MOVEQ     #8,D6
        MOVE.W    pmBounds+bottom(A2),D7
        SUB.W     pmBounds(A2),D7               ; D7 = the rows
        MOVE.W    pmRowBytes(A2),D5
        ANDI.W    #$1FFF,D5                     ; D5 = rowBytes, without the flag bits
        CMP.W     D6,D5
        BLT.S     PUTPMDATA.smallNext
        ; Make SP a multiple of 4. The buffer has 2 * rowBytes, because a packed row can be longer
        ; than the row.
        MOVE.L    SP,D1
        BTST      #1,D1
        BEQ.S     PUTPMDATA.aligned
        CLR.W     -(SP)
PUTPMDATA.aligned:
        SUBA.W    D5,SP
        SUBA.W    D5,SP
        MOVE.L    SP,-pmdBuffer(A6)
        BRA.S     PUTPMDATA.next
PUTPMDATA.row:
        MOVE.L    A3,-pmdSrcPtr(A6)
        MOVEA.L   -pmdBuffer(A6),A0
        MOVE.L    A0,-pmdDstPtr(A6)
        PEA       -pmdSrcPtr(A6)
        PEA       -pmdDstPtr(A6)
        MOVE.W    D5,-(SP)
        JSR       ([$113C.W,ZA0,ZA0.W])         ; _PackBits
        MOVE.L    -pmdDstPtr(A6),D6
        MOVEA.L   -pmdBuffer(A6),A0
        SUB.L     A0,D6                         ; D6 = the bytes of the packed row
        CMPI.W    #$FA,D5
        BGT.S     PUTPMDATA.word
        MOVE.B    D6,-(SP)                      ; the count, a byte
        JSR       PutPicByte(PC)
        BRA.S     PUTPMDATA.data
PUTPMDATA.word:
        MOVE.W    D6,-(SP)
        JSR       PutPicWord(PC)
PUTPMDATA.data:
        MOVE.L    -pmdBuffer(A6),-(SP)
        MOVE.W    D6,-(SP)
        JSR       PutPicData(PC)
        ADDA.W    D4,A3                         ; the next row
PUTPMDATA.next:
        DBF       D7,PUTPMDATA.row
        BRA.S     PUTPMDATA.done
PUTPMDATA.smallRow:
        MOVE.L    A3,-(SP)                      ; less than 8 bytes: no packing and no count
        MOVE.W    D5,-(SP)
        JSR       PutPicData(PC)
        ADDA.W    D4,A3
PUTPMDATA.smallNext:
        DBF       D7,PUTPMDATA.smallRow
PUTPMDATA.done:
        MOVEA.L   -pmdSaveSP(A6),SP             ; removes the buffer
        MOVEM.L   (SP)+,D4-D7/A2-A3
        UNLK      A6
        RTD       #$A
