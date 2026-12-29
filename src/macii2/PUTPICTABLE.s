; PUTPICTABLE.s
; Adds a color table to the open picture, with its seed, its flags and its size
; $020B74-$020B9A
;
; The start of StdComment.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PUTPICTABLE                                                                               $020B74
;
; Adds a color table to the open picture, with its seed, its flags and its size.
;
; PROCEDURE PutPicTable(table: CTabHandle)
;
; In:    4(SP).L  the color table
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0, A0, A1, and what the grafProcs of the port change
; Map:   PUTPICTABLE
; Apple: QuickDraw/Pictures.a:3587-3606
;---------------------------------------------------------------------------------------------------
PUTPICTABLE:
        MOVEA.L   4(SP),A0
        _HLock                                  ; PutPicData can move memory
        MOVEA.L   (A0),A0
        MOVE.L    A0,-(SP)
        MOVE.W    ctSize(A0),D0
        ADDQ.W    #1,D0                         ; ctSize is the number of the last entry
        MULU.W    #ctEntrySize,D0
        ADDQ.W    #ctRec,D0
        MOVE.W    D0,-(SP)
        JSR       PutPicData(PC)
        MOVEA.L   4(SP),A0
        _HUnlock
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS
