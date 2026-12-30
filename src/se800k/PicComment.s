; PicComment.s
; Puts a comment into the open picture
;
; The start of StdComment.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PicComment
;
; Puts a comment into the open picture. It jumps to the routine for comments of the port, or to
; StdComment if the port has no routines of its own.
;
; PROCEDURE PicComment(kind, dataSize: INTEGER; dataHandle: Handle)
;
; In:    $A(SP).W  kind, the type of the comment
;        8(SP).W   dataSize, the number of bytes
;        4(SP).L   dataHandle, the data
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:319-331
;---------------------------------------------------------------------------------------------------
PicComment:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; thePort
        MOVE.L    grafProcs(A0),D0
        ; From the trap table, thus a patch of the trap has an effect. MOVEA keeps the flags.
        MOVEA.L   JStdComment,A0
        BEQ.S     PicComment.USESTD             ; grafProcs is nil
        MOVEA.L   D0,A0
        MOVEA.L   commentProc(A0),A0
PicComment.USESTD:
        JMP       (A0)                          ; the routine returns to our caller
