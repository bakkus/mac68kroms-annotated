; GetPicData.s
; Reads the next bytes of the picture that DrawPicture plays
; $0207C2-$0207F0
;
; The start of StdComment.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GetPicData                                                                                $0207C2
;
; Reads the next bytes of the picture that DrawPicture plays. It calls the read routine of the port,
; or StdGetPic if grafProcs is nil. A program can install its own routine and read the picture from
; a file. Thus only the first 10 bytes of the picture must be in memory.
;
; Then the routine adds the count to playIndex. Thus this position is correct with a read routine of
; a program too.
;
; PROCEDURE GetPicData(dataPtr: Ptr; byteCount: INTEGER)
;
; In:    6(SP).L  dataPtr, where the bytes go
;        4(SP).W  byteCount
;        (A5).L   address of the QuickDraw globals
; Out:   playIndex  more by byteCount
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Pictures.a:3051-3072
;---------------------------------------------------------------------------------------------------
GetPicData:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; thePort
        MOVE.L    grafProcs(A0),D0
        MOVEA.L   JStdGetPic,A0                 ; MOVEA keeps the flags
        BEQ.S     GetPicData.USESTD             ; grafProcs is nil
        MOVEA.L   D0,A0
        MOVEA.L   getPicProc(A0),A0
GetPicData.USESTD:
        MOVE.L    6(SP),-(SP)
        MOVE.W    8(SP),-(SP)                   ; the push before moved SP: this is byteCount too
        JSR       (A0)
        MOVEA.L   (A5),A0
        MOVEQ     #0,D0                         ; byteCount has no sign here
        MOVE.W    4(SP),D0
        ADD.L     D0,playIndex(A0)              ; relative to thePort
        RTD       #6
