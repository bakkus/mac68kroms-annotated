; StdGetPic.s
; The standard routine that reads data from a picture
; $0180AC-$0180D2
;
; The start of StdComment.s also tells about this file.
;
; FAULTS. StdGetPic has a fault.

;---------------------------------------------------------------------------------------------------
; StdGetPic                                                                                 $0180AC
;
; The standard routine that reads data from a picture. It copies the next bytes of the picture that
; DrawPicture plays, and moves the read position. It does not compare the position with the end of
; the picture.
;
; There is a fault here. The position moves by the count with its sign, but the loop copies the count
; without a sign. PicItem reads a bitmap that is not packed in one call. For a bitmap of 32768 to
; 65535 bytes, the position goes back by 65536 less the count. DrawPicture then reads its next
; operations from a position before the correct one. This can be in memory before the picture.
;
; PROCEDURE StdGetPic(dataPtr: Ptr; byteCount: INTEGER)
;
; In:    6(SP).L  dataPtr, where the bytes go
;        4(SP).W  byteCount
;        (A5).L   address of the QuickDraw globals. playPic is the picture, playIndex is the read
;        position
; Out:   playIndex  the new read position
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw 1984, Pictures.a:70-89
;---------------------------------------------------------------------------------------------------
StdGetPic:
        MOVEA.L   (SP)+,A0
        MOVE.W    (SP)+,D1                      ; byteCount
        MOVEA.L   (SP)+,A1                      ; dataPtr
        MOVE.L    A0,-(SP)                      ; only the return address stays
        MOVEA.L   (A5),A0                       ; the QuickDraw globals
        MOVE.L    playIndex(A0),D0              ; the position before this read
        EXT.L     D1
        ADD.L     D1,playIndex(A0)
        MOVEA.L   playPic(A0),A0
        MOVEA.L   (A0),A0
        ADDA.L    D0,A0                         ; the first byte to copy
        BRA.S     StdGetPic.START
StdGetPic.NXTBYTE:
        MOVE.B    (A0)+,(A1)+
StdGetPic.START:
        DBF       D1,StdGetPic.NXTBYTE          ; count the bytes
        RTS
