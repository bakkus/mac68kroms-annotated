; DISPOSCTABLE.s
; The trap _DisposCTable: releases the memory of a color table
; $01EAD0-$01EAD8
;
; The start of OPENCPORT.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; DISPOSCTABLE                                                                              $01EAD0
;
; The trap _DisposCTable: releases the memory of a color table.
;
; PROCEDURE DisposCTable(ctab: CTabHandle)
;
; In:    4(SP).L  the handle of the color table
; Out:   none. The routine removes the argument
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh V-78
; Map:   DISPOSCTABLE
;---------------------------------------------------------------------------------------------------
DISPOSCTABLE:
        MOVEA.L   (SP)+,A1                      ; return address
        MOVEA.L   (SP)+,A0
        _DisposHandle
        JMP       (A1)
