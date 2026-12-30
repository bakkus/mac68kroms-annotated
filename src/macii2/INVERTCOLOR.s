; INVERTCOLOR.s
; Gives the opposite of a color
; $02577A-$0257BC
;
; The start of UPDATEPIXMAP.s also tells about this file.
;
; FAULTS. INVERTCOLOR has a fault.

;---------------------------------------------------------------------------------------------------
; INVERTCOLOR                                                                               $02577A
;
; Gives the opposite of a color.
;
; PROCEDURE InvertColor(VAR myColor: RGBColor)
;
; A program can add its own routines for this to the device (ADDCOMP). The routine calls them one
; after another, until one gives TRUE. If all give FALSE, it inverts all bits of red, green and
; blue.
;
; There is a fault in the call of such a routine: the space for the result moved SP by 2 bytes, but
; the code still reads the argument at 8(SP). Thus the routine gets a wrong address: half of the
; return address and half of the correct one. A later version uses 10(SP)
; (QuickDraw/ColorMgr.a:1467).
;
; In:    4(SP).L  address of the RGBColor
; Out:   the opposite color
; Uses:  D0, A0, and what the routines of the program change
; Apple: QuickDraw/ColorMgr.a:1456-1491
;---------------------------------------------------------------------------------------------------
INVERTCOLOR:
        MOVE.L    A2,-(SP)
        MOVEA.L   ([TheGDevice.W,ZA0,ZA0.W]),A2 ; the device
        MOVE.L    gdCompProc(A2),D0             ; its first element
INVERTCOLOR.nextProc:
        BEQ.S     INVERTCOLOR.DefComp           ; no more
        MOVEA.L   D0,A2                         ; A2 = the element
        MOVEA.L   D0,A0
        _HLock                                  ; it must not move during the call
        CLR.B     -(SP)                         ; space for the result
        MOVE.L    8(SP),-(SP)                   ; the fault: the address is at 10(SP) here
        MOVEA.L   (A0),A0
        MOVEA.L   compProc(A0),A0
        JSR       (A0)                          ; FUNCTION (VAR rgb: RGBColor): BOOLEAN
        MOVEA.L   A2,A0
        _HUnlock
        TST.B     (SP)+
        BNE.S     INVERTCOLOR.FoundComp         ; TRUE: it changed the color
        MOVEA.L   (A2),A0
        MOVE.L    nxtComp(A0),D0
        BRA.S     INVERTCOLOR.nextProc
INVERTCOLOR.FoundComp:
        MOVEA.L   (SP)+,A2
        RTD       #4
INVERTCOLOR.DefComp:
        MOVEA.L   8(SP),A0                      ; the argument
        NOT.W     (A0)+                         ; red
        NOT.W     (A0)+                         ; green
        NOT.W     (A0)                          ; blue
        BRA.S     INVERTCOLOR.FoundComp
