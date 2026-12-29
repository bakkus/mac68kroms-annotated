; WriteSCC.s
; Writes a table of bytes to the control register of one SCC channel
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; WriteSCC
;
; Writes a table of bytes to the control register of one SCC channel. The bytes are pairs: a
; register number and a value.
;
; In:    D1.W  the number of bytes
;        A0.L  the write address of the channel
;        A1.L  the read address of the channel
;        A2.L  the table
; Out:   A2.L  the end of the table
; Uses:  D1, D2, A2
;---------------------------------------------------------------------------------------------------
WriteSCC:
        MOVE.B    (A1),D2                       ; after a read, the SCC accepts a register number
        BRA.S     WriteSCC.2
        ; The SCC must have time between writes. Each of these moves writes a long to its own
        ; address. They change no data, and they use time.
WriteSCC.write:
        MOVE.L    (SP),(SP)
        MOVE.L    (SP),(SP)
        MOVE.B    (A2)+,(A0)
WriteSCC.2:
        DBF       D1,WriteSCC.write
        RTS
