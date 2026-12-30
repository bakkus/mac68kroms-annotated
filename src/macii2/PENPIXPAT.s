; PENPIXPAT.s
; Sets the pen, fill or background pattern of the current port to a pixel pattern
; $01EF4A-$01EFC0
;
; The start of GETCCURSOR.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PENPIXPAT                                                                                 $01EF4A
;
; Sets the pen pattern of the current port to a pixel pattern. The work is in BACKPIXPAT, in the
; part that starts at CPATSHARE.
;
; In:    4(SP).L  the handle of the PixPat
;        (A5).L  address of the QuickDraw globals
; Out:   none. The routine removes the argument
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Patterns.a:406-417
;---------------------------------------------------------------------------------------------------
PENPIXPAT:
        MOVEQ     #pnPixPat,D0                  ; the field of a color port
        MOVEQ     #pnPat,D1                     ; the field of an old port, at the same place
        BRA.S     CPATSHARE

;---------------------------------------------------------------------------------------------------
; PHILPIXPAT                                                                                $01EF50
;
; Sets the fill pattern of the current port to a pixel pattern. The work is in BACKPIXPAT, in the
; part that starts at CPATSHARE.
;
; In:    4(SP).L  the handle of the PixPat
;        (A5).L  address of the QuickDraw globals
; Out:   none. The routine removes the argument
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Patterns.a:419-428
;---------------------------------------------------------------------------------------------------
PHILPIXPAT:
        MOVEQ     #fillPixPat,D0
        MOVEQ     #fillPat,D1
        BRA.S     CPATSHARE

;---------------------------------------------------------------------------------------------------
; BACKPIXPAT                                                                                $01EF56
;
; Sets the background pattern of the current port to a pixel pattern. CPATSHARE is the part that
; PENPIXPAT and PHILPIXPAT also use.
;
; A color port gets the handle itself, and the pattern still belongs to the program. If the field
; had a pattern of the old kind, the routine frees it, because it belonged to the port.
;
; An old port has space for only 8 bytes. It gets the black and white copy that each PixPat has. For
; a pattern from MAKERGBPAT it gets one of 8 gray patterns: PUTGRAY selects it by the brightness of
; the color.
;
; In:    4(SP).L  the handle of the PixPat
;        (A5).L   address of the QuickDraw globals
;        CPATSHARE: D0.W  the offset of the field in a color port
;        CPATSHARE: D1.W  the offset of the field in an old port
; Out:   none. The routine removes the argument
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Patterns.a:430-489
;---------------------------------------------------------------------------------------------------
BACKPIXPAT:
        MOVEQ     #bkPixPat,D0
        MOVEQ     #bkPat,D1
CPATSHARE:
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        TST.W     portVersion(A0)               ; bit 15 = a color port
        BMI.S     BACKPIXPAT.COLOR
        MOVEA.L   4(SP),A1
        MOVEA.L   (A1),A1
        CMPI.W    #ditherPat,patType(A1)
        BEQ.S     BACKPIXPAT.DITHER
        LEA       pat1Data(A1),A1               ; the black and white copy
        LEA       0(A0,D1.W),A0
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (A1)+,(A0)+
        BRA.S     BACKPIXPAT.done
        ; MAKERGBPAT keeps the color that the program asked for in entry 4 of the color table.
BACKPIXPAT.DITHER:
        MOVEA.L   patMap(A1),A1
        MOVEA.L   (A1),A1
        MOVEA.L   pmTable(A1),A1
        MOVEA.L   (A1),A1
        PEA       ctTable+(4*ctEntrySize)+rgb(A1) ; the color
        PEA       0(A0,D1.W)                    ; the address for the 8 bytes
        JSR       PUTGRAY(PC)
        BRA.S     BACKPIXPAT.done
BACKPIXPAT.COLOR:
        MOVE.L    0(A0,D0.W),D1                 ; D1 = the pattern that is there
        BEQ.S     BACKPIXPAT.PUTPAT             ; none
        MOVEA.L   D1,A0
        MOVEA.L   (A0),A0
        TST.W     patType(A0)
        BNE.S     BACKPIXPAT.PUTPAT             ; it belongs to the program
        MOVE.W    D0,-(SP)                      ; keep the offset
        MOVE.L    D1,-(SP)
        JSR       ([$1620.W,ZA0,ZA0.W])         ; _DisposPixPat
        MOVE.W    (SP)+,D0
BACKPIXPAT.PUTPAT:
        MOVEA.L   GrafGlobals(A5),A0            ; put the new pattern in the port
        MOVEA.L   thePort(A0),A0
        MOVE.L    4(SP),0(A0,D0.W)
BACKPIXPAT.done:
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS
