; INSPORTLIST.s
; Adds a port to PortList, the list of all open ports
; $01E880-$01E8AA
;
; The start of InitCursor.s also tells about this file.
;
; FAULTS. INSPORTLIST has a fault.

;---------------------------------------------------------------------------------------------------
; INSPORTLIST                                                                               $01E880
;
; Adds a port to PortList, the list of all open ports. The list is a word with the number of ports,
; and then the address of each port. The new port becomes the first one.
;
; When a program frees a pixel pattern, DISPOSCCURSOR goes through the list and clears each field
; that has this pattern.
;
; In:    4(SP).L  the port
; Out:   PortList. The routine removes the argument
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/GrafAsm.a:915-938
;---------------------------------------------------------------------------------------------------
INSPORTLIST:
        CLR.L     -(SP)                         ; space for the result
        MOVE.L    PortList,-(SP)                ; h
        MOVEQ     #2,D0                         ; offset: after the count
        MOVE.L    D0,-(SP)
        CLR.L     -(SP)                         ; ptr1: no pattern
        CLR.L     -(SP)                         ; len1 = 0: only put bytes in
        PEA       $18(SP)                       ; ptr2: the argument itself, above 5 long words and the return address
        MOVEQ     #4,D0                         ; len2: 4 bytes
        MOVE.L    D0,-(SP)
        JSR       ([$1580.W,ZA0,ZA0.W])         ; _Munger
        MOVE.L    (SP)+,D0                      ; the result is not used
        MOVEA.L   PortList,A0                   ; read the address again: the block can move
        MOVEA.L   (A0),A0
        ADDQ.W    #1,(A0)                       ; one port more, also if _Munger had no memory to put it in
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS
