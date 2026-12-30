; DISPOSCCURSOR.s
; Frees a pixel pattern or a color cursor with all its blocks
; $01EEAC-$01EF16
;
; The start of GETCCURSOR.s also tells about this file.
;
; FAULTS. DISPOSCCURSOR has a fault.

;---------------------------------------------------------------------------------------------------
; DISPOSCCURSOR                                                                             $01EEAC
;
; Frees a pixel pattern or a color cursor with all its blocks. The traps _DisposPixPat and
; _DisposCCursor both come here. The type of a cursor is negative.
;
; After a pattern is free, the routine looks at all open ports. If a color port has this pattern as
; its pen, background or fill pattern, that field becomes NIL. The next call of OLDPATTONEW for the
; field makes a new pattern.
;
; There is a fault. The routine does not look for a NIL handle or a purged block. It then reads its
; handles from low memory, and gives them to _DisposHandle. For a NIL handle it reads them at the
; address that is in the long at 0. A patch of Apple adds the 2 tests (PatchIIROM.a:3352-3374).
;
; Map:   DISPOSCCURSOR and DISPOSPIXPAT
; In:    4(SP).L  the handle of the PixPat or color cursor
; Out:   none. The routine removes the argument
; Uses:  D0, D2, A0, A1
; Apple: QuickDraw/Patterns.a:311-363
;---------------------------------------------------------------------------------------------------
DISPOSCCURSOR:
DISPOSPIXPAT:
        MOVEA.L   4(SP),A1
        MOVEA.L   (A1),A1
        MOVE.W    patType(A1),-(SP)             ; kept on the stack for the end
        BMI.S     DISPOSCCURSOR.cursor          ; a cursor has no patXMap
        MOVEA.L   patXMap(A1),A0
        _DisposHandle
DISPOSCCURSOR.cursor:
        MOVEA.L   patData(A1),A0
        _DisposHandle
        MOVEA.L   patXData(A1),A0
        _DisposHandle
        MOVE.L    patMap(A1),-(SP)
        JSR       ([$1610.W,ZA0,ZA0.W])         ; _DisposPixMap, which also frees the color table
        MOVEA.L   6(SP),A0                      ; the argument, above the type and the return address
        MOVE.L    A0,D2                         ; D2 = the old handle, for the search below
        _DisposHandle
        TST.W     (SP)+                         ; the type
        BMI.S     DISPOSCCURSOR.done            ; a cursor: no port has it
        ; Remove the pattern from all open color ports.
        MOVEA.L   PortList,A1
        MOVEA.L   (A1),A1
        MOVE.W    (A1)+,D0                      ; D0 = the number of ports
        BRA.S     DISPOSCCURSOR.ChkPort
DISPOSCCURSOR.NxtPort:
        MOVEA.L   (A1)+,A0
        TST.W     portVersion(A0)               ; bit 15 = a color port
        BPL.S     DISPOSCCURSOR.ChkPort         ; an old port has no handles
        CMP.L     pnPixPat(A0),D2
        BNE.S     DISPOSCCURSOR.notPen
        CLR.L     pnPixPat(A0)
DISPOSCCURSOR.notPen:
        CMP.L     bkPixPat(A0),D2
        BNE.S     DISPOSCCURSOR.notBack
        CLR.L     bkPixPat(A0)
DISPOSCCURSOR.notBack:
        CMP.L     fillPixPat(A0),D2
        BNE.S     DISPOSCCURSOR.ChkPort
        CLR.L     fillPixPat(A0)
DISPOSCCURSOR.ChkPort:
        DBF       D0,DISPOSCCURSOR.NxtPort
DISPOSCCURSOR.done:
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS
