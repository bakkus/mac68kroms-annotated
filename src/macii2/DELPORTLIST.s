; DELPORTLIST.s
; Takes a port out of PortList
; $01E8AA-$01E8DA
;
; The start of InitCursor.s also tells about this file.
;
; FAULTS. DELPORTLIST has faults.

;---------------------------------------------------------------------------------------------------
; DELPORTLIST                                                                               $01E8AA
;
; Takes a port out of PortList. CLOSECPORT calls it before it frees the memory of the port.
;
; There are 2 faults. The routine subtracts 1 from the count before it looks for the port. If the
; port is not in the list, the count is wrong, and the last port of the list is lost.
;
; The other fault is in the search. _Munger compares at each byte, and not only at the start of each
; address. If the last bytes of one address and the first bytes of the next one look like the port,
; _Munger removes these 4 bytes. The addresses after them are then wrong. A later version of Apple
; has its own loop for the search.
;
; In:    4(SP).L  the port
; Out:   PortList. The routine removes the argument
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/GrafAsm.a:941-988, a later version
;---------------------------------------------------------------------------------------------------
DELPORTLIST:
        MOVEA.L   PortList,A0
        MOVEA.L   (A0),A0
        TST.W     (A0)
        BEQ.S     DELPORTLIST.done              ; the list is empty
        SUBQ.W    #1,(A0)                       ; one port less
        CLR.L     -(SP)                         ; space for the result
        MOVE.L    PortList,-(SP)                ; h
        MOVEQ     #2,D0                         ; offset: after the count
        MOVE.L    D0,-(SP)
        PEA       $10(SP)                       ; ptr1: the argument, the port to look for
        MOVEQ     #4,D0                         ; len1: 4 bytes
        MOVE.L    D0,-(SP)
        PEA       DELPORTLIST.done(PC)          ; ptr2: any address that is not NIL, thus _Munger changes the block
        CLR.L     -(SP)                         ; len2 = 0: remove the 4 bytes
        JSR       ([$1580.W,ZA0,ZA0.W])         ; _Munger
        MOVE.L    (SP)+,D0                      ; the result is not used
DELPORTLIST.done:
        MOVE.L    (SP)+,(SP)
        RTS
