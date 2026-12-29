; SETCPORTPIX.s
; Gives the current color port a different pixel map
; $01EA64-$01EA78
;
; The start of OPENCPORT.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SETCPORTPIX                                                                               $01EA64
;
; Gives the current color port a different pixel map. QuickDraw then draws in this pixel map. For an
; old port the routine does nothing: SetPortBits is the call for it. The routine does not free the
; pixel map that was there.
;
; In:    4(SP).L  the handle of the PixMap
;        (A5).L   address of the QuickDraw globals
; Out:   none. The routine removes the argument
; Uses:  A0
; Apple: QuickDraw/ColorAsm.a:411-422
;---------------------------------------------------------------------------------------------------
SETCPORTPIX:
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        TST.W     portVersion(A0)               ; bit 15 = a color port
        BPL.S     SETCPORTPIX.done              ; an old port
        MOVE.L    4(SP),portPixMap(A0)
SETCPORTPIX.done:
        RTD       #4
