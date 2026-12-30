; NewSCHandle.s
; Glue for C: makes a relocatable block in the system heap
; $0172E8-$0172F6
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; NewSCHandle                                                                               $0172E8
;
; Glue for C: makes a relocatable block in the system heap. All its bytes are 0. No code of this ROM
;             calls it.
;
; Map:   NewSCHandle
; In:    4(SP).L  the size
; Out:   D0.L  the handle, or 0: no memory
;        MemErr  the error
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
NewSCHandle:
        MOVE.L    4(SP),D0
        _NewHandle +$600                        ; SYS and CLEAR
        MOVE.W    D0,MemErr
        MOVE.L    A0,D0
        RTS
