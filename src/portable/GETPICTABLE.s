; GETPICTABLE.s
; Reads a color table from the picture into a block and sets the size of the block
; $0260F2-$02614C
;
; The start of GetUByte.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GETPICTABLE                                                                               $0260F2
;
; Reads a color table from the picture into a block and sets the size of the block. The block and
; the picture have the same form: seed, flags, ctSize, and then 8 bytes for each entry.
;
; If bit 15 of the flags is 1, the entries are in the order of the pixel values. The first word of
; an entry is then not a pixel value, and the routine writes the numbers 0, 1, 2 and so on there.
;
; If there is no memory for the table, the system stops.
;
; PROCEDURE GetPicTable(table: CTabHandle)
;
; In:    4(SP).L  the color table
;        (A5).L   address of the QuickDraw globals
; Out:   the color table
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Map:   GETPICTABLE
; Apple: QuickDraw/Classic/Pictures.m.a:2055-2103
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
        _SetHandleSize
        BEQ.S     GETPICTABLE.haveSize
        MOVEQ     #dsMemFullErr,D0
        _SysError                               ; no memory: the system stops
GETPICTABLE.haveSize:
        _HLock                                  ; GetPicData can move memory
        MOVEA.L   (A0),A0
        MOVE.L    (SP)+,D0                      ; the flags and ctSize
        MOVE.L    (SP)+,(A0)+                   ; ctSeed
        MOVE.L    D0,(A0)+
        MOVE.L    A0,-(SP)                      ; address of the first entry
        MOVE.W    D2,-(SP)
        JSR       GETPICDATA(PC)
        MOVEA.L   4(SP),A0                      ; the color table
        _HUnlock
        MOVEA.L   (A0),A0
        TST.W     transIndex(A0)                ; the flags
        BPL.S     GETPICTABLE.done              ; the entries have their pixel values
        MOVE.W    ctSize(A0),D0                 ; number of entries - 1
        MOVEQ     #0,D1
        ADDQ.W    #ctRec,A0
GETPICTABLE.nextEntry:
        MOVE.W    D1,(A0)
        ADDQ.W    #ctEntrySize,A0
        ADDQ.W    #1,D1
        DBF       D0,GETPICTABLE.nextEntry
GETPICTABLE.done:
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS
