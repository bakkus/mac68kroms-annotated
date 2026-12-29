; GETPICTABLE.s
; Reads a color table from the picture into a block and sets the size of the block
; $020B38-$020B74
;
; The start of StdComment.s also tells about this file.
;
; FAULTS. GETPICTABLE has a fault.

;---------------------------------------------------------------------------------------------------
; GETPICTABLE                                                                               $020B38
;
; Reads a color table from the picture into a block and sets the size of the block. The block and
; the picture have the same form: seed, flags, ctSize, and then 8 bytes for each entry.
;
; The seed also comes from the picture. A different table in memory can have the same seed. Code
; that compares only the seeds then takes the two tables as equal. Apple corrected this later: a
; seed from 256 gets a new value (Pictures.a:3554-3560).
;
; PROCEDURE GetPicTable(table: CTabHandle)
;
; In:    4(SP).L  the color table
;        (A5).L   address of the QuickDraw globals
; Out:   the color table
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Map:   GETPICTABLE
; Apple: QuickDraw/Pictures.a:3546-3583
;---------------------------------------------------------------------------------------------------
GETPICTABLE:
        JSR       GetLong(PC)                   ; the seed
        MOVE.L    D0,-(SP)
        JSR       GetLong(PC)                   ; the flags and ctSize
        MOVE.L    D0,-(SP)
        MOVE.W    D0,D2
        ADDQ.W    #1,D2                         ; ctSize is the number of the last entry
        MULU.W    #ctEntrySize,D2
        MOVE.L    D2,D0                         ; D2 = the bytes of all entries
        ADDQ.W    #ctRec,D0
        MOVEA.L   $C(SP),A0                     ; the handle, below the 2 long words
        JSR       RSETHSIZE(PC)
        _HLock                                  ; GetPicData can move memory
        MOVEA.L   (A0),A0
        MOVE.L    (SP)+,D0                      ; the flags and ctSize
        MOVE.L    (SP)+,(A0)+                   ; ctSeed
        MOVE.L    D0,(A0)+
        MOVE.L    A0,-(SP)                      ; address of the first entry
        MOVE.W    D2,-(SP)
        JSR       GetPicData(PC)
        MOVEA.L   4(SP),A0
        _HUnlock
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS
