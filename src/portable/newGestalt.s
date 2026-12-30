; newGestalt.s
; Adds a function to the table of Gestalt, or replaces one
; $016FEC-$017118
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; newGestalt                                                                                $016FEC
;
; Adds a function to the table of Gestalt, or replaces one. The table is in the sequence of its
; selectors, as numbers with a sign.
;
;     call              selector is in the table   selector is not in the table
;     _NewGestalt       gestaltDupSelectorErr      adds an entry
;     _ReplaceGestalt   replaces the function      gestaltUndefSelectorErr
;
; Name:  Apple, GestaltLookup.c:106
; In:    4(SP).L  0 = add, 1 = replace
;        8(SP).L  the selector
;        $C(SP).L  the function
;        $10(SP).L  address for the old function, only for replace
; Out:   D0.W  0, paramErr: the address is odd, memFullErr, or an error of the table above
; Uses:  D0, D1, A0
; Apple: OS/Gestalt/GestaltLookup.c:86-189 (a later version: it makes a new table for each call)
;---------------------------------------------------------------------------------------------------
newGestalt:
        LINK.W    A6,#-4
        MOVEM.L   D4-D7/A3-A4,-(SP)
        MOVEA.L   $14(A6),A4                    ; A4 = the address for the old function
        MOVE.L    $C(A6),D4                     ; D4 = the selector
        MOVE.L    8(A6),D6                      ; D6 = 1: replace
        MOVE.L    $10(A6),D0
        BTST      #0,D0                         ; is the address odd?
        BEQ.S     newGestalt.even
        MOVEQ     #paramErr,D0
        BRA.W     newGestalt.done
newGestalt.even:
        MOVEQ     #1,D5                         ; D5 = 1: the selector is in the table
        PEA       -gesFrIndex(A6)
        MOVE.L    D4,-(SP)
        JSR       findLong(PC)
        TST.L     D0
        ADDQ.L    #8,SP
        BNE.S     newGestalt.inTable            ; found
        TST.L     D6
        BEQ.S     newGestalt.longer             ; add
        MOVE.W    #gestaltUndefSelectorErr,D0
        BRA.W     newGestalt.done
        ; Add: make the table 8 bytes longer.
newGestalt.longer:
        MOVEA.L   ExpandMem,A0
        MOVEA.L   emGestalt(A0),A0
        MOVE.L    gesCount(A0),D0
        ADDQ.L    #1,D0
        ASL.L     #3,D0                         ; 8 bytes for each entry
        MOVE.L    D0,-(SP)
        MOVEA.L   ExpandMem,A0
        MOVEA.L   emGestalt(A0),A0
        MOVE.L    gesTable(A0),-(SP)
        JSR       SetHandleSize(PC)
        TST.W     MemErr
        ADDQ.L    #8,SP
        BEQ.S     newGestalt.isLonger
        MOVEQ     #memFullErr,D0
        BRA.W     newGestalt.done
newGestalt.isLonger:
        MOVEQ     #0,D5
        BRA.S     newGestalt.change
newGestalt.inTable:
        TST.L     D6
        BNE.S     newGestalt.change
        MOVE.W    #gestaltDupSelectorErr,D0
        BRA.W     newGestalt.done
newGestalt.change:
        MOVEA.L   ExpandMem,A0
        MOVEA.L   emGestalt(A0),A0
        MOVE.L    gesTable(A0),-(SP)
        JSR       HLock_01736C(PC)
        MOVEA.L   ExpandMem,A0
        MOVEA.L   emGestalt(A0),A0
        MOVEA.L   gesTable(A0),A0
        MOVEA.L   (A0),A3                       ; A3 = the first entry
        TST.L     D5
        ADDQ.L    #4,SP
        BNE.S     newGestalt.haveEntry          ; the entry is there
        ; Move all entries from the index on up by one.
        MOVEA.L   ExpandMem,A0
        MOVEA.L   emGestalt(A0),A0
        MOVE.L    gesCount(A0),D7               ; D7 = the index of the new last entry
        BRA.S     newGestalt.testUp
newGestalt.up:
        MOVE.L    D7,D0
        ASL.L     #3,D0
        MOVE.L    D7,D1
        ASL.L     #3,D1
        MOVE.L    -8(A3,D0.L),0(A3,D1.L)        ; the selector
        MOVE.L    D7,D0
        ASL.L     #3,D0
        MOVE.L    D7,D1
        ASL.L     #3,D1
        MOVE.L    -4(A3,D0.L),4(A3,D1.L)        ; the function
        SUBQ.L    #1,D7
newGestalt.testUp:
        CMP.L     -gesFrIndex(A6),D7
        BGT.S     newGestalt.up
        MOVEA.L   ExpandMem,A0
        MOVEA.L   emGestalt(A0),A0
        ADDQ.L    #1,gesCount(A0)
        MOVE.L    -gesFrIndex(A6),D0
        ASL.L     #3,D0
        MOVE.L    D4,0(A3,D0.L)                 ; the new selector
newGestalt.haveEntry:
        TST.L     D6
        BEQ.S     newGestalt.setFunction        ; add: there is no old function
        MOVE.L    -gesFrIndex(A6),D0
        ASL.L     #3,D0
        MOVE.L    4(A3,D0.L),(A4)               ; the old function
newGestalt.setFunction:
        MOVE.L    -gesFrIndex(A6),D0
        ASL.L     #3,D0
        MOVE.L    $10(A6),4(A3,D0.L)            ; the new function
        MOVEA.L   ExpandMem,A0
        MOVEA.L   emGestalt(A0),A0
        MOVE.L    gesTable(A0),-(SP)
        JSR       HUnlock(PC)
        MOVEQ     #0,D0
        ADDQ.L    #4,SP
newGestalt.done:
        MOVEM.L   -$1C(A6),D4-D7/A3-A4
        UNLK      A6
        RTS
        DC.B      $80+10,'newGestalt',0         ; the name of the routine for MacsBug
        DC.W      0                             ; the size of the constants after the name
