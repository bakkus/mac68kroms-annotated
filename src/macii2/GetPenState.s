; GetPenState.s
; Gives the location, size, mode and pattern of the pen. SetPenState sets them
; $019D60-$019DD4
;
; The start of StdLine.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GetPenState                                                                               $019D60
;
; The trap _GetPenState: copies the location, size, mode and pattern of the pen into a PenState
; record.
;
; PROCEDURE GetPenState(VAR pnState: PenState)
;
; The record has space for only the 8 bytes of a black and white pattern. If the pen of a color port
; has a color pattern, the routine writes its handle into these bytes and sets bit 15 of psMode.
; SetPenState looks at this bit. The record does not get pnLocHFrac.
;
; In:    4(SP).L  the address of the record
;        (A5).L   address of the QuickDraw globals
; Out:   the record. The routine removes the argument
; Uses:  D1, A0, A1
; Apple: QuickDraw/Lines.a:340-375
;---------------------------------------------------------------------------------------------------
GetPenState:
        MOVEA.L   (A5),A0                       ; the current port
        MOVEA.L   (A0),A0
        MOVE.W    portVersion(A0),D1            ; D1 is negative in a color port
        LEA       pnLoc(A0),A0                  ; the fields of the port have the same order as those of the record
        MOVEA.L   4(SP),A1
        MOVE.L    (A0)+,(A1)+                   ; psLoc
        MOVE.L    (A0)+,(A1)+                   ; psSize
        MOVE.W    (A0)+,(A1)+                   ; psMode
        TST.W     D1
        BMI.S     GetPenState.GETNEW            ; a color port
COPY2_GetPenState:
        ; SetPenState also uses these 4 instructions. There the copy goes from the record to the
        ; port.
        MOVE.L    (A0)+,(A1)+                   ; the 8 bytes of the pattern
        MOVE.L    (A0)+,(A1)+
DONE_GetPenState:
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS
GetPenState.GETNEW:
        MOVE.L    (A0),(A1)                     ; the handle of the pattern
        MOVEA.L   (A0),A0
        MOVEA.L   (A0),A0                       ; its record
        TST.W     patType(A0)
        BEQ.S     GetPenState.NOTNEW            ; type 0: a black and white pattern
        ORI.W     #$8000,psMode-psPat(A1)       ; the 8 bytes have a handle
        BRA.S     DONE_GetPenState
GetPenState.NOTNEW:
        MOVEA.L   patData(A0),A0                ; the pattern of an old port
        MOVEA.L   (A0),A0
        BRA.S     COPY2_GetPenState             ; copy its 8 bytes, as in an old port

;---------------------------------------------------------------------------------------------------
; SetPenState                                                                               $019D9C
;
; The trap _SetPenState: gives the pen the location, size, mode and pattern of a PenState record
; from _GetPenState.
;
; PROCEDURE SetPenState(pnState: PenState)
;
; In:    4(SP).L  the address of the record. Bit 15 of psMode: 1 = psPat has the handle of a color
;                 pattern
;        (A5).L   address of the QuickDraw globals
; Out:   none. The routine removes the argument
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Lines.a:378-406
;---------------------------------------------------------------------------------------------------
SetPenState:
        MOVEA.L   (A5),A0                       ; the current port
        MOVEA.L   (A0),A0
        MOVE.W    portVersion(A0),D1            ; D1 is negative in a color port
        LEA       pnLoc(A0),A1
        MOVEA.L   4(SP),A0
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.W    (A0)+,(A1)
        ANDI.W    #$7FFF,(A1)+                  ; without the flag
        TST.W     D1
        BPL.S     COPY2_GetPenState             ; an old port: copy the 8 bytes
        TST.W     psMode-psPat(A0)
        BPL.S     SetPenState.SETOLD            ; the record has 8 bytes, not a handle
        MOVE.L    (A0),-(SP)                    ; the handle
        JSR       ([$1628.W,ZA0,ZA0.W])         ; _PenPixPat
        BRA.S     DONE_GetPenState
SetPenState.SETOLD:
        MOVE.L    A0,-(SP)                      ; the address of the 8 bytes
        JSR       ([$1074.W,ZA0,ZA0.W])         ; _PenPat
        BRA.S     DONE_GetPenState
