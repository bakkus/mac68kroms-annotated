; findLong.s
; Finds a selector in the table of Gestalt
; $0171F2-$0172A2
;
; The start of _FC2X.s also tells about this file.
;
; FAULTS. findLong has a fault.

;---------------------------------------------------------------------------------------------------
; findLong                                                                                  $0171F2
;
; Finds a selector in the table of Gestalt. If it is not there, the index is the place for a new
; entry.
;
; FAULT: this is not a binary search, but its result is correct. The code compares the length of the
;        range with 1, and adds the result (0 or 1) to the start of the range. Thus it looks at the
;        first or the second entry of the range, and not at the middle. With the 33 entries of the
;        ROM it can need 17 passes, and not 6. The 1994 source divides the length by 2: '>> 1'
;        (GestaltLookup.c:250).
;
; Name:  Apple, GestaltLookup.c:238
; In:    4(SP).L  the selector
;        8(SP).L  address for the index
; Out:   D0.W  1 = found, 0 = not in the table
; Uses:  D0, D1, A0
; Apple: OS/Gestalt/GestaltLookup.c:227-262
;---------------------------------------------------------------------------------------------------
findLong:
        LINK.W    A6,#0
        MOVEM.L   D4-D7/A3-A4,-(SP)
        MOVEA.L   $C(A6),A4                     ; A4 = the address for the index
        MOVE.L    8(A6),D4                      ; D4 = the selector
        MOVEA.L   ExpandMem,A0
        MOVEA.L   emGestalt(A0),A0
        MOVE.L    gesTable(A0),-(SP)
        JSR       HLock_01736C(PC)
        MOVEA.L   ExpandMem,A0
        MOVEA.L   emGestalt(A0),A0
        MOVEA.L   gesTable(A0),A0
        MOVEA.L   (A0),A3                       ; A3 = the first entry
        MOVEQ     #0,D6                         ; D6 = the start of the range
        MOVEA.L   ExpandMem,A0
        MOVEA.L   emGestalt(A0),A0
        MOVE.L    gesCount(A0),D5
        SUBQ.L    #1,D5                         ; D5 = the end of the range, the last entry
        ADDQ.L    #4,SP
findLong.again:
        MOVE.L    D5,D0
        SUB.L     D6,D0
        MOVEQ     #1,D1
        CMP.L     D0,D1
        SLT       D7                            ; is the range longer than 1?
        ANDI.W    #1,D7
        EXT.L     D7
        ADD.L     D6,D7                         ; D7 = the entry to look at. FAULT: only the first or the second of the range
        MOVE.L    D7,D0
        ASL.L     #3,D0
        CMP.L     0(A3,D0.L),D4
        BGE.S     findLong.notBefore            ; the selector is not before this entry
        MOVE.L    D7,D5                         ; the range ends here
        BRA.S     findLong.test
findLong.notBefore:
        MOVE.L    D7,D0
        ASL.L     #3,D0
        CMP.L     0(A3,D0.L),D4
        BLE.S     findLong.found                ; not after it: the same selector
        MOVE.L    D7,D6                         ; the range starts after this entry
        ADDQ.L    #1,D6
        BRA.S     findLong.test
findLong.found:
        MOVE.L    D7,(A4)
        MOVEA.L   ExpandMem,A0
        MOVEA.L   emGestalt(A0),A0
        MOVE.L    gesTable(A0),-(SP)
        JSR       HUnlock(PC)
        MOVEQ     #1,D0
        ADDQ.L    #4,SP
        BRA.S     findLong.done
findLong.test:
        CMP.L     D5,D6
        BNE.S     findLong.again                ; until the range has one entry
        MOVE.L    D6,(A4)                       ; the place for a new entry
        MOVEA.L   ExpandMem,A0
        MOVEA.L   emGestalt(A0),A0
        MOVE.L    gesTable(A0),-(SP)
        JSR       HUnlock(PC)
        MOVEQ     #0,D0
        ADDQ.L    #4,SP
findLong.done:
        MOVEM.L   -$18(A6),D4-D7/A3-A4
        UNLK      A6
        RTS
        DC.B      $80+8,'findLong',0            ; the name of the routine for MacsBug
        DC.W      0                             ; the size of the constants after the name
