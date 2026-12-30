; GETPMDATA.s
; Reads the pixels of a PixMap or BitMap from the picture
; $020DB0-$020E48
;
; The start of StdComment.s also tells about this file.
;
; FAULTS. GETPMDATA has a fault.

;---------------------------------------------------------------------------------------------------
; GETPMDATA                                                                                 $020DB0
;
; Reads the pixels of a PixMap or BitMap from the picture. The rows are in the form of PackBits, one
; after another, each with its count of bytes. The count is a byte, or a word if rowBytes is more
; than 250. If rowBytes is less than 8, the rows have no packing and no count.
;
; The buffer on the stack has 2 * rowBytes. The routine does not compare the count with it. A
; picture with a wrong count thus writes over the stack above the buffer.
;
; PROCEDURE GetPMData(map: Ptr; data: Handle)
;
; In:    8(SP).L  address of the PixMap or BitMap. The routine uses rowBytes and the bounds
;        4(SP).L  the block for the pixels, with sufficient size
;        (A5).L   address of the QuickDraw globals
; Out:   the pixels
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Map:   GETPMDATA
; Apple: QuickDraw/getPMData.a:312-425
;---------------------------------------------------------------------------------------------------
GETPMDATA:
        LINK.W    A6,#-pmdSaveSP
        MOVEM.L   D5-D7/A2-A3,-(SP)
        MOVE.L    SP,-pmdSaveSP(A6)
        MOVEA.L   gpdPixMap(A6),A2
        MOVEA.L   gpdData(A6),A0
        _HLock                                  ; the reads can move memory
        MOVEA.L   (A0),A3
        MOVEQ     #8,D6
        MOVE.W    pmBounds+bottom(A2),D7
        SUB.W     pmBounds(A2),D7               ; D7 = the rows
        MOVE.W    pmRowBytes(A2),D5
        ANDI.W    #$1FFF,D5                     ; D5 = rowBytes, without the flag bits
        CMP.W     D6,D5
        BLT.S     GETPMDATA.NOPACK
        ; Make SP a multiple of 4, for a fast buffer. SP is always even, thus only bit 1 is of
        ; interest.
        MOVE.L    SP,D1
        BTST      #1,D1
        BEQ.S     GETPMDATA.even
        CLR.W     -(SP)
GETPMDATA.even:
        SUBA.W    D5,SP
        SUBA.W    D5,SP
        MOVE.L    SP,-pmdBuffer(A6)
        MOVE.L    A3,-pmdDstPtr(A6)             ; UnpackBits moves it from row to row
        BRA.S     GETPMDATA.START1
GETPMDATA.MORE1:
        CMPI.W    #$FA,D5                       ; is the count a word?
        BGT.S     GETPMDATA.word
        JSR       GetUByte(PC)                  ; the count of the packed row, a byte
        BRA.S     GETPMDATA.read
GETPMDATA.word:
        JSR       GetWord(PC)
GETPMDATA.read:
        MOVE.L    -pmdBuffer(A6),-(SP)
        MOVE.L    (SP),-pmdSrcPtr(A6)
        MOVE.W    D0,-(SP)
        JSR       GetPicData(PC)
        PEA       -pmdSrcPtr(A6)
        PEA       -pmdDstPtr(A6)
        MOVE.W    D5,-(SP)                      ; the bytes of the full row
        JSR       ([$1140.W,ZA0,ZA0.W])         ; _UnpackBits
GETPMDATA.START1:
        DBF       D7,GETPMDATA.MORE1            ; the next row
        BRA.S     GETPMDATA.done
GETPMDATA.NOPACK:
        MULU.W    D7,D5                         ; all rows in one read. The count is only the low word of the size
        MOVE.L    A3,-(SP)
        MOVE.W    D5,-(SP)
        JSR       GetPicData(PC)
GETPMDATA.done:
        MOVEA.L   gpdData(A6),A0
        _HUnlock
        MOVEA.L   -pmdSaveSP(A6),SP             ; removes the buffer
        MOVEM.L   (SP)+,D5-D7/A2-A3
        UNLK      A6
        RTD       #8
