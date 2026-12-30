; removeLong.s
; Removes a selector from the table of Gestalt, and gives its function
; $017118-$0171F2
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; removeLong                                                                                $017118
;
; Removes a selector from the table of Gestalt, and gives its function. No code of this ROM calls
; it, and no trap goes to it.
;
; Name:  Apple, GestaltLookup.c:201
; In:    4(SP).L  the selector
;        8(SP).L  address for the function
; Out:   D0.W  0, or gestaltUndefSelectorErr
; Uses:  D0, D1, A0
; Apple: OS/Gestalt/GestaltLookup.c:192-224
;---------------------------------------------------------------------------------------------------
removeLong:
        LINK.W    A6,#-4
        MOVEM.L   D7/A3-A4,-(SP)
        MOVEA.L   $C(A6),A4
        PEA       -gesFrIndex(A6)
        MOVE.L    8(A6),-(SP)
        JSR       findLong(PC)
        TST.L     D0
        ADDQ.L    #8,SP
        BNE.S     removeLong.found              ; found
        MOVE.L    #gestaltUndefSelectorErr,D0
        BRA.W     removeLong.done
removeLong.found:
        MOVEA.L   ExpandMem,A0
        MOVEA.L   emGestalt(A0),A0
        MOVE.L    gesTable(A0),-(SP)
        JSR       HLock_01736C(PC)
        MOVEA.L   ExpandMem,A0
        MOVEA.L   emGestalt(A0),A0
        MOVEA.L   gesTable(A0),A0
        MOVEA.L   (A0),A3                       ; A3 = the first entry
        MOVE.L    -gesFrIndex(A6),D0
        ASL.L     #3,D0
        MOVE.L    4(A3,D0.L),(A4)               ; its function
        MOVE.L    -gesFrIndex(A6),D7
        ADDQ.L    #4,SP
        BRA.S     removeLong.testDown
        ; Move all entries after it down by one.
removeLong.down:
        MOVE.L    D7,D0
        ASL.L     #3,D0
        MOVE.L    D7,D1
        ASL.L     #3,D1
        MOVE.L    8(A3,D0.L),0(A3,D1.L)         ; the selector
        MOVE.L    D7,D0
        ASL.L     #3,D0
        MOVE.L    D7,D1
        ASL.L     #3,D1
        MOVE.L    $C(A3,D0.L),4(A3,D1.L)        ; the function
        ADDQ.L    #1,D7
removeLong.testDown:
        MOVEA.L   ExpandMem,A0
        MOVEA.L   emGestalt(A0),A0
        MOVE.L    gesCount(A0),D0
        SUBQ.L    #1,D0
        CMP.L     D7,D0
        BGT.S     removeLong.down
        MOVEA.L   ExpandMem,A0
        MOVEA.L   emGestalt(A0),A0
        SUBQ.L    #1,gesCount(A0)
        MOVEA.L   ExpandMem,A0
        MOVEA.L   emGestalt(A0),A0
        MOVE.L    gesTable(A0),-(SP)
        JSR       HUnlock(PC)
        MOVEA.L   ExpandMem,A0
        MOVEA.L   emGestalt(A0),A0
        MOVE.L    gesCount(A0),D0
        ASL.L     #3,D0
        MOVE.L    D0,-(SP)
        MOVEA.L   ExpandMem,A0
        MOVEA.L   emGestalt(A0),A0
        MOVE.L    gesTable(A0),-(SP)            ; the table becomes 8 bytes shorter
        JSR       SetHandleSize(PC)
        MOVEQ     #0,D0
        LEA       $C(SP),SP
removeLong.done:
        MOVEM.L   -$10(A6),D7/A3-A4
        UNLK      A6
        RTS
        DC.B      $80+10,'removeLong',0         ; the name of the routine for MacsBug
        DC.W      0                             ; the size of the constants after the name
