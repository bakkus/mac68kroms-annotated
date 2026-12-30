; INITCPORT.s
; Gives each field of a color port its start value, and makes the port the current one
; $01E948-$01E982
;
; The start of OPENCPORT.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; INITCPORT                                                                                 $01E948
;
; Gives each field of a color port its start value, and makes the port the current one. The port
; gets a copy of the pixel map of the current device. For an old port the routine does nothing.
;
; The copy also has the handle of the color table of the device. Thus the port and the device use
; the same table. After a change of the colors, fgColor and bkColor keep their old pixel values.
;
; In:    4(SP).L  the port
; Out:   the port. The routine removes the argument
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/ColorAsm.a:210-258
;---------------------------------------------------------------------------------------------------
INITCPORT:
        MOVE.L    A2,-(SP)
        MOVEA.L   8(SP),A2                      ; A2 = the port
        TST.W     portVersion(A2)               ; bit 15 = a color port
        BPL.W     INITCPORT.done                ; an old port: do nothing
        JSR       INITSHARED(PC)                ; the fields that an old port has too
        MOVEA.L   TheGDevice,A0
        MOVEA.L   (A0),A0
        MOVEA.L   gdPMap(A0),A0
        MOVEA.L   (A0),A0                       ; A0 = the pixel map of the device
        MOVEA.L   portPixMap(A2),A1
        MOVEA.L   (A1),A1                       ; A1 = the pixel map of the port
        MOVE.W    #$18,D0                       ; 25 words, the full record
INITCPORT.NXTWORD:
        MOVE.W    (A0)+,(A1)+
        DBF       D0,INITCPORT.NXTWORD
        MOVE.L    A2,-(SP)
        JSR       INITCOLORSTUFF(PC)            ; the patterns, the colors and grafVars
INITCPORT.done:
        MOVEA.L   (SP)+,A2
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS
