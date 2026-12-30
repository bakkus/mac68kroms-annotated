; getGestalt.s
; Finds the function of a selector and calls it
; $016824-$01686E
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; getGestalt                                                                                $016824
;
; Finds the function of a selector and calls it. A function has the form of Pascal:
;
;     FUNCTION (selector: LONGINT; VAR answer: LONGINT): OSErr
;
; At the entry of a function, 4(SP) is the address of the answer, 8(SP) is the selector, and $C(SP)
; is the word for the error. The answer and the error are 0 before the call.
;
; Name:  Apple, GestaltFunction.a:398
; In:    D0.L  the selector
; Out:   D0.W  0, the error of the function, or gestaltUndefSelectorErr
;        A0.L  the answer, if D0 is 0
; Uses:  D0-D3, A0, A1, and what the function changes
; Apple: OS/Gestalt/GestaltFunction.a:384-430
;---------------------------------------------------------------------------------------------------
getGestalt:
        MOVE.L    D0,D3                         ; keep the selector
        SUBQ.L    #4,SP                         ; space for the index
        MOVE.L    SP,-(SP)
        MOVE.L    D0,-(SP)
        JSR       findLong(PC)
        ADDQ.L    #8,SP
        MOVE.L    (SP)+,D2                      ; D2 = the index in the table
        TST.W     D0
        BEQ.S     getGestalt.undefErr           ; the table does not have the selector
        MOVEA.L   ExpandMem,A0
        MOVEA.L   emGestalt(A0),A1              ; A1 = the variables of Gestalt
        MOVEA.L   (A1),A0
        _HLock
        MOVEA.L   (A1),A0
        MOVEA.L   (A0),A1
        LSL.L     #3,D2                         ; 8 bytes in an entry
        MOVEA.L   4(A1,D2.L),A1                 ; A1 = the function
        _HUnlock
        CLR.L     -(SP)                         ; the answer
        CLR.W     -(SP)                         ; the error
        MOVE.L    D3,-(SP)
        PEA       6(SP)                         ; the address of the answer
        JSR       (A1)
        MOVE.W    (SP)+,D0
        MOVEA.L   (SP)+,A0                      ; the answer
        BRA.S     getGestalt.exit
getGestalt.undefErr:
        MOVE.L    #gestaltUndefSelectorErr,D0
        BRA.S     getGestalt.exit
        MOVEQ     #0,D0                         ; no code comes here
getGestalt.exit:
        RTS
