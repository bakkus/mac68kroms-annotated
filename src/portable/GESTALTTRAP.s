; GESTALTTRAP.s
; The trap for the 3 calls of Gestalt
; $0167DC-$016824
;
; The start of _FC2X.s also tells about this file.
;
; FAULTS. GESTALTTRAP has a fault.

;---------------------------------------------------------------------------------------------------
; GESTALTTRAP                                                                               $0167DC
;
; The trap for the 3 calls of Gestalt. Bits 9 and 10 of the trap word select the call: _Gestalt
; ($A1AD), _NewGestalt ($A3AD) or _ReplaceGestalt ($A5AD).
;
; Gestalt tells a program about the machine and the system. The program gives a selector of 4
; characters. A table has a function for each selector, and a program can add its own functions.
;
; There is no test for a function in the heap of a program. Its address stays in the table after the
; end of the program. A patch of the System corrects this (PatchPortableROM.a:505-532).
;
; Name:  Apple, GestaltFunction.a:343
; In:    D0.L  the selector
;        D1.W  the trap word
;        A0    _NewGestalt and _ReplaceGestalt: the function
; Out:   D0.W  0 or an error. After _Gestalt, the high word can have a different value
;        A0    _Gestalt: the answer. _ReplaceGestalt: the old function
; Uses:  D0-D2, A0, A1, and what the function of a program changes, but not D3-D7 and A2-A4
; Apple: OS/Gestalt/GestaltFunction.a:343-381
;---------------------------------------------------------------------------------------------------
GESTALTTRAP:
        CMPI.W    #-$5E53,D1                    ; $A1AD: _Gestalt
        BEQ.S     GESTALTTRAP.getGestalt
        MOVE.L    A0,-(SP)                      ; space for the old function. For _NewGestalt, A0 comes back
        MOVE.L    SP,-(SP)                      ; its address
        MOVE.L    A0,-(SP)
        MOVE.L    D0,-(SP)
        CMPI.W    #-$5C53,D1                    ; $A3AD: _NewGestalt
        BEQ.S     GESTALTTRAP.newGestalt
        CMPI.W    #-$5A53,D1                    ; $A5AD: _ReplaceGestalt
        BNE.S     GESTALTTRAP.err               ; $A7AD: no such call
        MOVE.L    #1,-(SP)                      ; replace
        BRA.S     GESTALTTRAP.callNew
GESTALTTRAP.newGestalt:
        CLR.L     -(SP)                         ; add
GESTALTTRAP.callNew:
        JSR       newGestalt(PC)
        ADDA.W    #$10,SP
        MOVEA.L   (SP)+,A0                      ; the old function
        BRA.S     GESTALTTRAP.takeOff
GESTALTTRAP.getGestalt:
        MOVEM.L   D3-D7/A2-A4,-(SP)
        JSR       getGestalt(PC)
        MOVEM.L   (SP)+,D3-D7/A2-A4
        BRA.S     GESTALTTRAP.takeOff
GESTALTTRAP.err:
        ADDA.W    #$10,SP
        MOVEQ     #paramErr,D0
        NOP
GESTALTTRAP.takeOff:
        RTS
