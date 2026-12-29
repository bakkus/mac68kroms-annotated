; SETCPIXEL.s
; Gives one pixel a color
; $01ECB4-$01ED08
;
; The start of OPENCPORT.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SETCPIXEL                                                                                 $01ECB4
;
; Gives one pixel a color. The routine draws a line of length 0 with a pen of 1 pixel in that color.
; Thus the usual rules of a line apply: the clip region, an open picture, and more than one screen.
; The pen and the foreground color of the port get their old values back, but not pnLocHFrac.
; A GrafPort with greenColor has blackColor after the call, because of a fault in RGB2OLD.
;
; In:    4(SP).L  the address of the color, an RGBColor
;        8(SP).W  the vertical coordinate
;        10(SP).W  the horizontal coordinate
; Out:   none. The routine removes the arguments
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/ColorAsm.a:813-857
;---------------------------------------------------------------------------------------------------
SETCPIXEL:
        LINK.W    A6,#scpForeColor
        PEA       scpPenState(A6)
        JSR       ([$1060.W,ZA0,ZA0.W])         ; _GetPenState
        PEA       scpForeColor(A6)
        JSR       ([$1664.W,ZA0,ZA0.W])         ; _GetForeColor
        MOVE.L    scpColor(A6),-(SP)
        JSR       ([$1650.W,ZA0,ZA0.W])         ; _RGBForeColor
        JSR       ([$1078.W,ZA0,ZA0.W])         ; _PenNormal: 1 pixel, black, patCopy
        MOVE.L    scpPoint(A6),-(SP)
        JSR       ([$104C.W,ZA0,ZA0.W])         ; _MoveTo
        CLR.L     -(SP)                         ; no distance in the 2 directions
        JSR       ([$1048.W,ZA0,ZA0.W])         ; _Line
        PEA       scpForeColor(A6)
        JSR       ([$1650.W,ZA0,ZA0.W])         ; _RGBForeColor
        PEA       scpPenState(A6)
        JSR       ([$1064.W,ZA0,ZA0.W])         ; _SetPenState, which also moves the pen back
        UNLK      A6
        RTD       #8
