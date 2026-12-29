; REALCOLOR.s
; Tells if a color is in the color table of TheGDevice
; $02587A-$0258EE
;
; The start of UPDATEPIXMAP.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; REALCOLOR                                                                                 $02587A
;
; Tells if a color is in the color table of TheGDevice.
;
; FUNCTION RealColor(color: RGBColor): BOOLEAN
;
; The routine finds a near color and compares it with the given one. The comparison uses only the
; high bits, as many as the inverse table has for each component. Thus the result can be TRUE for a
; color that is only near. It can be FALSE if the entry of the color has the reserve bit, because
; COLOR2INDEX does not find it.
;
; In:    4(SP).L  address of the RGBColor
; Out:   8(SP).B  1 = TRUE
;        QDErr    that of INDEX2COLOR. It replaces an error of COLOR2INDEX
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/ColorMgr.a:1666-1702
;---------------------------------------------------------------------------------------------------
REALCOLOR:
        LINK.W    A6,#-rlcFound
        CLR.B     rlcResult(A6)                 ; FALSE
        SUBQ.W    #4,SP                         ; space for the index
        MOVE.L    rlcColor(A6),-(SP)
        JSR       ([$16CC.W,ZA0,ZA0.W])         ; _Color2Index
        ; The index stays on the stack, as the first argument of the next call.
        PEA       -rlcFound(A6)
        JSR       ([$16D0.W,ZA0,ZA0.W])         ; _Index2Color
        MOVEA.L   ([TheGDevice.W,ZA0,ZA0.W]),A0
        MOVEA.L   ([gdITable.W,A0,ZA0.W]),A0
        MOVE.W    iTabRes(A0),D2                ; bits to compare
        BFEXTU    ([rlcColor.W,A6,ZA0.W]){0:D2},D0 ; red
        BFEXTU    red-rlcFound(A6){0:D2},D1
        CMP.W     D0,D1
        BNE.S     REALCOLOR.exit                ; different: FALSE
        BFEXTU    ([rlcColor.W,A6,ZA0.W],green.W){0:D2},D0
        BFEXTU    green-rlcFound(A6){0:D2},D1
        CMP.W     D0,D1
        BNE.S     REALCOLOR.exit                ; different: FALSE
        BFEXTU    ([rlcColor.W,A6,ZA0.W],blue.W){0:D2},D0
        BFEXTU    blue-rlcFound(A6){0:D2},D1
        CMP.W     D0,D1
        BNE.S     REALCOLOR.exit                ; different: FALSE
        MOVE.B    #1,rlcResult(A6)
REALCOLOR.exit:
        UNLK      A6
        RTD       #4
