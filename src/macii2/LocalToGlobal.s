; LocalToGlobal.s
; Local and global coordinates, AddPt, SubPt, SetPort and GetPort
; $01E6EC-$01E75E
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; LocalToGlobal                                                                             $01E6EC
;
; Changes a point from the coordinates of the current port to global coordinates.
;
; In:    4(SP).L  the address of the point
;        (A5).L  address of the QuickDraw globals
; Out:   the point. The routine removes the argument
; Uses:  no registers
; Apple: QuickDraw/Classic/GrafAsm.m.a:291-301
;---------------------------------------------------------------------------------------------------
LocalToGlobal:
        MOVEM.L   D0-D2/A0-A1,-(SP)
        MOVEQ     #1,D2                         ; subtract
        BRA.S     LocalGlobal

;---------------------------------------------------------------------------------------------------
; GlobalToLocal                                                                             $01E6F4
;
; Changes a point from global coordinates to the coordinates of the current port. In global
; coordinates, the top left corner of the bitmap or pixel map of the port is (0,0). For a port on
; the screen, this is the top left corner of the main screen.
;
; In:    4(SP).L  the address of the point
;        (A5).L   address of the QuickDraw globals
; Out:   the point. The routine removes the argument
; Uses:  no registers
; Apple: QuickDraw/GrafAsm.a:630-641
;---------------------------------------------------------------------------------------------------
GlobalToLocal:
        MOVEM.L   D0-D2/A0-A1,-(SP)
        MOVEQ     #0,D2                         ; add
LocalGlobal:
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        JSR       ([$1A5C.W,ZA0,ZA0.W])         ; trap $AB17: PORTTOMAP. A0 = the bitmap or the pixel map of the port
        MOVEA.L   $18(SP),A1                    ; the argument, above 5 registers and the return address
        MOVE.W    bounds+top(A0),D0
        MOVE.W    bounds+left(A0),D1
        BSR.S     ADDSUB
        MOVEM.L   (SP)+,D0-D2/A0-A1
        BRA.S     QDPop4

;---------------------------------------------------------------------------------------------------
; ADDSUB                                                                                    $01E718
;
; Adds an offset to a point in memory, or subtracts it. LocalToGlobal, GlobalToLocal, AddPt and
; SubPt use it.
;
; In:    A1.L  the address of the point
;        D0.W  the vertical offset
;        D1.W  the horizontal offset
;        D2.W  0 = add, 1 = subtract
; Out:   the point
; Uses:  D0, D1, A1
; Apple: QuickDraw/Classic/GrafAsm.m.a:325-331
;---------------------------------------------------------------------------------------------------
ADDSUB:
        TST.W     D2
        BEQ.S     ADDSUB.add
        NEG.W     D0
        NEG.W     D1
ADDSUB.add:
        ADD.W     D0,(A1)+
        ADD.W     D1,(A1)+
        RTS

;---------------------------------------------------------------------------------------------------
; AddPt                                                                                     $01E726
;
; Adds a point to a point in memory.
;
; In:    4(SP).L  the address of the destination
;        8(SP).L  the source, a Point
; Out:   the destination. The routine removes the arguments
; Uses:  no registers
; Apple: QuickDraw/Classic/GrafAsm.m.a:337-342
;---------------------------------------------------------------------------------------------------
AddPt:
        MOVEM.L   D0-D2/A1,-(SP)
        MOVEQ     #0,D2                         ; add
        BRA.S     AddSubPt

;---------------------------------------------------------------------------------------------------
; SubPt                                                                                     $01E72E
;
; Subtracts a point from a point in memory.
;
; In:    4(SP).L  the address of the destination
;        8(SP).L  the source, a Point
; Out:   the destination. The routine removes the arguments
; Uses:  no registers
; Apple: QuickDraw/Classic/GrafAsm.m.a:348-360
;---------------------------------------------------------------------------------------------------
SubPt:
        MOVEM.L   D0-D2/A1,-(SP)
        MOVEQ     #1,D2                         ; subtract
AddSubPt:
        ; In QuickDraw 1984 this is SHARE2 (GrafAsm.a:280).
        MOVEA.L   $14(SP),A1                    ; the destination, above 4 registers and the return address
        MOVE.W    20+4+v(SP),D0
        MOVE.W    20+4+h(SP),D1
        BSR.S     ADDSUB
        MOVEM.L   (SP)+,D0-D2/A1
        MOVE.L    (SP)+,(SP)                    ; the return address moves up 4 bytes
QDPop4:
        ; In QuickDraw 1984 this is SHARE3 (GrafAsm.a:286).
        MOVE.L    (SP)+,(SP)                    ; the end of 6 routines: remove 4 bytes of arguments
        RTS

;---------------------------------------------------------------------------------------------------
; SetPort                                                                                   $01E74C
;
; Makes a port the current one. No other data changes, thus a change of the port is very fast.
;
; In:    4(SP).L  the port
;        (A5).L   address of the QuickDraw globals
; Out:   none. The routine removes the argument
; Uses:  A0
; Apple: QuickDraw/Classic/GrafAsm.m.a:366-374
;---------------------------------------------------------------------------------------------------
SetPort:
        MOVEA.L   GrafGlobals(A5),A0
        MOVE.L    4(SP),thePort(A0)
        BRA.S     QDPop4

;---------------------------------------------------------------------------------------------------
; GetPort                                                                                   $01E754
;
; Gives the current port.
;
; In:    4(SP).L  the address of a long word for the port
;        (A5).L   address of the QuickDraw globals
; Out:   the port in that long word. The routine removes the argument
; Uses:  A0, A1
; Apple: QuickDraw/Classic/GrafAsm.m.a:380-386
;---------------------------------------------------------------------------------------------------
GetPort:
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   4(SP),A1
        MOVE.L    thePort(A0),(A1)
        BRA.S     QDPop4
