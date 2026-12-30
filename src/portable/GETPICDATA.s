; GETPICDATA.s
; Reads data of the picture that DrawPicture plays
; $0260C2-$0260F2
;
; The start of GetUByte.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GETPICDATA                                                                                $0260C2
;
; Reads data of the picture that DrawPicture plays. It calls getPicProc, and then moves the position
; in the picture. All other routines that read a picture use this one. The routine moves playIndex,
; and a getPicProc of a program does not have to do it.
;
; PROCEDURE GetPicData(dataPtr: Ptr; byteCount: INTEGER)
;
; In:    6(SP).L  address for the data
;        4(SP).W  number of bytes
;        (A5).L   address of the QuickDraw globals
; Out:   the data
;        playIndex  the position after the data
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Map:   GETPICDATA
; Apple: QuickDraw/Classic/Pictures.m.a:2030-2052
;---------------------------------------------------------------------------------------------------
GETPICDATA:
        MOVE.L    6(SP),-(SP)                   ; a copy of the arguments: the call removes it
        MOVE.W    8(SP),-(SP)
GetPicData:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; thePort
        MOVE.L    grafProcs(A0),D0
        MOVEA.L   JStdGetPic,A0                 ; MOVEA keeps the flags
        BEQ.S     GETPICDATA.USESTD             ; grafProcs is nil
        MOVEA.L   D0,A0
        MOVEA.L   getPicProc(A0),A0
GETPICDATA.USESTD:
        JSR       (A0)
        MOVEQ     #0,D0
        MOVE.W    4(SP),D0                      ; the number of bytes, without a sign
        MOVEA.L   (A5),A0
        ADD.L     D0,playIndex(A0)
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP                         ; remove the arguments
        JMP       (A0)
