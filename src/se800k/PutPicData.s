; PutPicData.s
; Adds bytes to the open picture
;
; The start of StdComment.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PutPicData
;
; Adds bytes to the open picture. It jumps to the write routine of the port, or to StdPutPic if
; grafProcs is nil. A program can install its own routine and write the picture to a file.
;
; PROCEDURE PutPicData(dataPtr: Ptr; byteCount: INTEGER)
;
; In:    6(SP).L  dataPtr, the bytes
;        4(SP).W  byteCount
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:2506-2519
;---------------------------------------------------------------------------------------------------
PutPicData:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; thePort
        MOVE.L    grafProcs(A0),D0
        MOVEA.L   JStdPutPic,A0                 ; MOVEA keeps the flags
        BEQ.S     PutPicData.USESTD             ; grafProcs is nil
        MOVEA.L   D0,A0
        MOVEA.L   putPicProc(A0),A0
PutPicData.USESTD:
        JMP       (A0)                          ; the routine returns to our caller
