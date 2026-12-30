; StdPutPic.s
; The standard routine that adds data to the open picture
; $01F9AC-$01FA2A
;
; The start of StdComment.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; StdPutPic                                                                                 $01F9AC
;
; The standard routine that adds data to the open picture. It makes the block of the picture larger
; when it is full, with 256 bytes to spare. If there is not sufficient memory, it makes an empty
; picture of 10 bytes. Then picIndex is 0, and StdPutPic ignores all data after that.
;
; PROCEDURE StdPutPic(dataPtr: Ptr; byteCount: INTEGER)
;
; In:    6(SP).L  dataPtr, the bytes
;        4(SP).W  byteCount
;        (A5).L   address of the QuickDraw globals
; Out:   none. The routine removes the arguments
; Uses:  D0, A0, A1
; Apple: QuickDraw/Pictures.a:261-328
;---------------------------------------------------------------------------------------------------
StdPutPic:
        LINK.W    A6,#0
        MOVEM.L   D7/A3-A4,-(SP)
        MOVEA.L   (A5),A4
        MOVEA.L   (A4),A4                       ; thePort
        TST.L     picSave(A4)
        BEQ.S     StdPutPic.GOHOME              ; no open picture
        MOVEA.L   picSave(A4),A4
        MOVEA.L   (A4),A1                       ; A1 = the record of the open picture
        MOVE.L    picIndex(A1),D7               ; D7 = the size before this data
        BEQ.S     StdPutPic.GOHOME              ; the memory was full before: the picture is dead
        MOVEA.L   (A1),A3                       ; A3 = the picture (thePic)
        MOVE.W    sppByteCount(A6),D0
        EXT.L     D0
        ADD.L     D7,D0                         ; D0 = the new size
        MOVE.L    D0,picIndex(A1)
        MOVEA.L   (A3),A0
        MOVE.W    D0,(A0)                       ; picSize gets only the low word of the size
        CMP.L     picMax(A1),D0
        BLE.S     StdPutPic.SIZEOK              ; the block is sufficiently large
        ; Make the block larger. SetHandleSize gives its result in the Z flag, and the MOVEA does
        ; not change the flags.
        ADDI.L    #$100,D0
        MOVE.L    D0,picMax(A1)
        MOVEA.L   A3,A0
        _SetHandleSize
        MOVEA.L   (A4),A1                       ; the picSave record can have a new address
        BEQ.S     StdPutPic.SIZEOK              ; no error
        ; Not sufficient memory. The picture becomes 10 bytes: a picSize of -1 and an empty
        ; picFrame.
        CLR.L     picIndex(A1)                  ; the mark of a dead picture
        MOVEQ     #picData,D0
        MOVEA.L   A3,A0
        _SetHandleSize
        MOVEA.L   (A3),A0
        MOVE.W    #-1,(A0)+                     ; picSize
        CLR.L     (A0)+                         ; picFrame
        CLR.L     (A0)+
        BRA.S     StdPutPic.GOHOME
StdPutPic.SIZEOK:
        MOVEA.L   (A1),A1
        MOVEA.L   (A1),A1
        ADDA.L    D7,A1                         ; the end of the data
        MOVEA.L   sppDataPtr(A6),A0
        MOVE.W    sppByteCount(A6),D0
        BRA.S     StdPutPic.START
StdPutPic.NXTBYTE:
        MOVE.B    (A0)+,(A1)+
StdPutPic.START:
        DBF       D0,StdPutPic.NXTBYTE          ; count the bytes
StdPutPic.GOHOME:
        MOVEM.L   (SP)+,D7/A3-A4
        UNLK      A6
        RTD       #6
