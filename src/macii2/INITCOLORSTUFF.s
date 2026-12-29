; INITCOLORSTUFF.s
; Gives the fields that only a color port has their start values
; $01E982-$01EA00
;
; The start of OPENCPORT.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; INITCOLORSTUFF                                                                            $01E982
;
; Gives the fields that only a color port has their start values. The background pattern becomes
; white, and the pen pattern and the fill pattern black. The foreground color is black and the
; background color is white. The highlight color is that of HiliteRGB.
;
; _ForeColor and _BackColor act on the current port. Thus the argument must be the current port.
;
; DrawPicture also calls this routine, for a picture that starts to draw in a color port.
;
; In:    4(SP).L  the port, a color port
; Out:   the port. The routine removes the argument
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/ColorAsm.a:261-333
;---------------------------------------------------------------------------------------------------
INITCOLORSTUFF:
        MOVE.L    A2,-(SP)
        MOVEA.L   8(SP),A2                      ; A2 = the port
        ; Put 8 bytes with 0 on the stack, a white pattern of the old kind. The handle of the PixPat
        ; goes to the field whose address is the last argument.
        CLR.L     -(SP)
        CLR.L     -(SP)
        MOVE.L    SP,-(SP)                      ; the address of the pattern
        PEA       bkPixPat(A2)
        JSR       ([$1A44.W,ZA0,ZA0.W])         ; trap $AB11: OLDPATTONEW
        NOT.L     (SP)                          ; the 8 bytes become $FF, a black pattern
        NOT.L     4(SP)
        MOVE.L    SP,-(SP)
        PEA       pnPixPat(A2)
        JSR       ([$1A44.W,ZA0,ZA0.W])         ; trap $AB11: OLDPATTONEW
        MOVE.L    SP,-(SP)
        PEA       fillPixPat(A2)
        JSR       ([$1A44.W,ZA0,ZA0.W])         ; trap $AB11: OLDPATTONEW
        ADDQ.W    #8,SP                         ; remove the pattern
        MOVE.L    #blackColor,-(SP)
        JSR       ([$F88.W,ZA0,ZA0.W])          ; _ForeColor
        MOVE.L    #whiteColor,-(SP)
        JSR       ([$F8C.W,ZA0,ZA0.W])          ; _BackColor
        MOVE.L    #$8000,chExtra(A2)            ; chExtra = 0, pnLocHFrac = 1/2
        TST.L     grafVars(A2)
        BNE.S     INITCOLORSTUFF.haveVars       ; the port already has the record
        MOVEQ     #grafVarRec,D0                ; the new record is all 0: no palette color
        JSR       RNEWHANDLE(PC)
        MOVE.L    A0,grafVars(A2)
INITCOLORSTUFF.haveVars:
        MOVEA.L   ([grafVars.W,A2,ZA0.W]),A0
        CLR.L     (A0)+                         ; rgbOpColor = black
        CLR.W     (A0)+
        MOVE.L    HiliteRGB,(A0)+               ; rgbHiliteColor
        MOVE.W    HiliteRGB+4,(A0)+
        MOVEA.L   (SP)+,A2
        MOVE.L    (SP)+,(SP)
        RTS
