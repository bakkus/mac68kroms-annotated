; GetPicData.s
; Reads the next bytes of the picture that DrawPicture plays
; $018A04-$018A1A
;
; The start of StdComment.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GetPicData                                                                                $018A04
;
; Reads the next bytes of the picture that DrawPicture plays. It jumps to the read routine of the
; port, or to StdGetPic if grafProcs is nil. A program can install its own routine and read the
; picture from a file. Thus only the first 10 bytes of the picture must be in memory.
;
; PROCEDURE GetPicData(dataPtr: Ptr; byteCount: INTEGER)
;
; In:    6(SP).L  dataPtr, where the bytes go
;        4(SP).W  byteCount
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984, Pictures.a:1305-1318. The source does not use the trap table.
;---------------------------------------------------------------------------------------------------
GetPicData:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; thePort
        MOVE.L    grafProcs(A0),D0
        MOVEA.L   JStdGetPic,A0                 ; MOVEA keeps the flags
        BEQ.S     GetPicData.call               ; grafProcs is nil
        MOVEA.L   D0,A0
        MOVEA.L   getPicProc(A0),A0
GetPicData.call:
        JMP       (A0)                          ; the routine returns to our caller
