; ONEBITCTABLE.s
; Makes a color table for pixels of 1 bit: 0 is white and 1 is black
; $01E8DA-$01E8FC
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; ONEBITCTABLE                                                                              $01E8DA
;
; Makes a color table for pixels of 1 bit: 0 is white and 1 is black. A pattern or a bitmap of the
; old QuickDraw gets this table when it becomes a pixel map.
;
; The table has 2 entries of 8 bytes after its header of 8 bytes. Its seed is 1, the number of the
; standard table for 1 bit.
;
; In:    4(SP).L  the color table, a handle. Its size can be different
; Out:   the color table. The routine removes the argument
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/ColorAsm.a:81-109
;---------------------------------------------------------------------------------------------------
ONEBITCTABLE:
        MOVEA.L   (SP)+,A1                      ; A1 = the return address
        MOVEA.L   (SP)+,A0
        MOVEQ     #$18,D0                       ; ctRec and 2 entries
        JSR       RSETHSIZE(PC)
        MOVEA.L   (A0),A0
FILLONEBIT:
        ; FILLONEBIT is an entry for code that has the memory for the table: A0 = its address, A1 =
        ; the return address. BITSTOPIX uses it for a table in the stack frame of its caller.
        MOVEQ     #1,D1
        MOVE.L    D1,(A0)+                      ; ctSeed = 1
        MOVE.L    D1,(A0)+                      ; ctFlags = 0, ctSize = 1: the last entry is number 1
        CLR.W     (A0)+                         ; pixel 0:
        MOVEQ     #-1,D0
        MOVE.L    D0,(A0)+                      ; white: red and green = $FFFF
        MOVE.W    D0,(A0)+                      ; blue
        SWAP      D1                            ; D1 = $00010000
        MOVE.L    D1,(A0)+                      ; pixel 1: black: red = 0
        CLR.L     (A0)+                         ; green and blue
        JMP       (A1)
