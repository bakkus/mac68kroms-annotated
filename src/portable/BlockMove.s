; BlockMove.s
; Glue for C: calls _BlockMove
; $01739C-$0173B0
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; BlockMove                                                                                 $01739C
;
; Glue for C: calls _BlockMove.
;
; Map:   BlockMove
; In:    4(SP).L  the source
;        8(SP).L  the destination
;        $C(SP).L  the number of bytes
; Out:   MemErr  the error
; Uses:  D0, A0, A1
;---------------------------------------------------------------------------------------------------
BlockMove:
        MOVEA.L   4(SP),A0
        MOVEA.L   8(SP),A1
        MOVE.L    $C(SP),D0
        _BlockMove
        MOVE.W    D0,MemErr
        RTS
