; SBUSERRPROC.s
; The bus error routine of the Slot Manager
; $004F28-$004F44
;
; The start of SREADBYTE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SBUSERRPROC                                                                               $004F28
;
; The bus error routine of the Slot Manager. The vector points to it while the code reads a
; declaration ROM. The RTE makes the processor do the failed read again. After the last try, the
; routine makes a new stack frame, and the RTE goes to the address in smBusErrExit.
;
; The caller puts the number of tries into D7 before each read. For an empty slot, all tries fail.
;
; In:    D7.W         how many tries are left
;        A2           the record at SInfoPtr. NextDirEntry has a different value here: an error
;        (SP)         the long bus error frame of the 68020 (format $B, $5C bytes). The code does
;                     not test the format
; Out:   D0           0 = do the read again, or smUnExBusErr = the last try failed
; Uses:  D0, D7
; Apple: OS/SlotMgr/SlotMgr.a:3390-3465 (pBusException), in different code: there it does not try
;        again
;---------------------------------------------------------------------------------------------------
SBUSERRPROC:
        MOVEQ     #0,D0
        SUBQ.W    #1,D7
        BNE.S     SBUSERRPROC.return            ; read again: the RTE uses the data in the frame
        MOVE.L    #smUnExBusErr,D0
        MOVE.W    (SP),D7                       ; the status register
        ADDA.W    #$5C,SP                       ; remove the frame
        ; A new frame of 4 words: format 0, the address, the status register.
        CLR.W     -(SP)
        MOVE.L    smBusErrExit(A2),-(SP)
        MOVE.W    D7,-(SP)
SBUSERRPROC.return:
        RTE
