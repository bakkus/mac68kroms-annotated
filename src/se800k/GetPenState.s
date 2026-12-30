; GetPenState.s
; Gives the location, size, mode and pattern of the pen. SetPenState sets them
;
; The start of StdLine.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GetPenState
;
; Copies the location, size, mode and pattern of the pen from the port to a record of the caller. It
; uses the code of SetPenState.
;
; PROCEDURE GetPenState(VAR pnState: PenState)
;
; In:    4(SP).L  address of the PenState record
;        (A5).L  address of the QuickDraw globals
; Out:   the record has the state
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Lines.m.a:297-305
;---------------------------------------------------------------------------------------------------
GetPenState:
        MOVEQ     #1,D0                         ; copy from the port
        BRA.S     SHARE_GetPenState

;---------------------------------------------------------------------------------------------------
; SetPenState
;
; Sets the location, size, mode and pattern of the pen from a record of the caller.
;
; PROCEDURE SetPenState(pnState: PenState)
;
; In:    4(SP).L  address of the PenState record
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Lines.m.a:307-324
;---------------------------------------------------------------------------------------------------
SetPenState:
        CLR.W     D0                            ; copy to the port
SHARE_GetPenState:
        MOVEA.L   (A5),A0                       ; GetPenState continues here, with 1 in D0
        MOVEA.L   (A0),A0
        ; The fields of the port from pnLoc to pnPat have the same order as a PenState record. Thus
        ; one copy of 18 bytes is sufficient.
        LEA       pnLoc(A0),A0
        MOVEA.L   4(SP),A1
        TST.W     D0                            ; which direction?
        BNE.S     SetPenState.NOTSET
        EXG       A0,A1                         ; to the port: the port is the destination
SetPenState.NOTSET:
        MOVE.L    (A0)+,(A1)+                   ; pnLoc
        MOVE.L    (A0)+,(A1)+                   ; pnSize
        MOVE.W    (A0)+,(A1)+                   ; pnMode
        MOVE.L    (A0)+,(A1)+                   ; pnPat, 8 bytes
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS
