; PutPicVerb.s
; Records the fields of the port that a verb uses, if they are different from the last state in the
; picture
; $020904-$0209F4
;
; The start of StdComment.s also tells about this file.
;
; FAULTS. PutPicVerb has a fault.

;---------------------------------------------------------------------------------------------------
; PutPicVerb                                                                                $020904
;
; Records the fields of the port that a verb uses, if they are different from the last state in the
; picture. Each field has its own opcode. The standard routines call this before they record an
; object.
;
;        frame   pen size, pen mode, pen pattern
;        paint   pen mode, pen pattern
;        erase   background pattern
;        invert  no field
;        fill    fill pattern
;
; A picture of version 1 has no arithmetic pen modes. The routine writes one of the 4 source modes
; in place of such a mode.
;
; There is a fault at that point. At $0209AA it compares the new mode with the text mode of the
; picture, and not with the pen mode. If the two are equal, the pen mode does not go into the
; picture, and the last pen mode stays. The text mode is srcOr when the picture starts. For example,
; the modes subPin, transparent and adMin then do not go into the picture. If the two are different,
; the mode goes into the picture again each time, also if it did not change.
;
; PROCEDURE PutPicVerb(verb: GrafVerb)
;
; In:    4(SP).B  the verb
;        (A5).L   address of the QuickDraw globals. The port must have an open picture
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Map:   PUTPICVERB
; Apple: QuickDraw/Pictures.a:3268-3358
;---------------------------------------------------------------------------------------------------
PutPicVerb:
        LINK.W    A6,#0
        MOVEM.L   D7/A3-A4,-(SP)
        MOVEA.L   (A5),A4
        MOVEA.L   (A4),A3                       ; A3 = thePort
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4                       ; A4 = the last state in the picture
        MOVE.B    ppvVerb(A6),D7
        CMPI.B    #paint,D7
        BLT.S     PutPicVerb.FRAME1             ; frame
        BEQ.S     PutPicVerb.PAINT1
        CMPI.B    #invert,D7
        BEQ.W     PutPicVerb.DONE               ; invert: no field
        BLT.S     PutPicVerb.ERASE1             ; erase
        ; The fill pattern. UPDATEPAT gets both forms of the pattern and both opcodes, and selects.
PutPicVerb.FILL1:
        PEA       fillPat(A3)
        MOVE.L    fillPixPat(A3),-(SP)
        PEA       picFillPat(A4)
        MOVE.L    picFillPP(A4),-(SP)
        MOVE.W    #opFillPat,-(SP)
        MOVE.W    #opFillPixPat,-(SP)
        JSR       UPDATEPAT(PC)
        BRA.W     PutPicVerb.DONE
PutPicVerb.ERASE1:
        PEA       bkPat(A3)
        MOVE.L    bkPixPat(A3),-(SP)
        PEA       picBkPat(A4)
        MOVE.L    picBkPP(A4),-(SP)
        MOVE.W    #opBkPat,-(SP)
        MOVE.W    #opBkPixPat,-(SP)
        JSR       UPDATEPAT(PC)
        BRA.S     PutPicVerb.DONE
PutPicVerb.FRAME1:
        MOVE.L    pnSize(A3),D7
        CMP.L     picPnSize(A4),D7
        BEQ.S     PutPicVerb.PAINT1             ; no change
        MOVEQ     #opPnSize,D0
        JSR       DPUTPICOP(PC)
        MOVE.L    D7,-(SP)
        JSR       PutPicLong(PC)
        MOVEA.L   picSave(A3),A4                ; the calls can move the record
        MOVEA.L   (A4),A4
        MOVE.L    D7,picPnSize(A4)
PutPicVerb.PAINT1:
        MOVE.W    pnMode(A3),D7
        CMP.W     picPnMode(A4),D7
        BEQ.S     PutPicVerb.MODEOK             ; no change
        CMPI.W    #pictVersion,picVersion(A4)
        BNE.S     PutPicVerb.DOMODE             ; version 2 has all modes
        BTST      #5,D7                         ; bit 5: an arithmetic mode, from $20
        BEQ.S     PutPicVerb.DOMODE
        ANDI.W    #7,D7
        MOVE.B    PutPicVerb.ARITHMODE(PC,D7.W),D7
        CMP.W     picTxMode(A4),D7              ; the fault: this is the text mode
        BEQ.S     PutPicVerb.MODEOK             ; no change
PutPicVerb.DOMODE:
        MOVEQ     #opPnMode,D0                  ; the pen mode is new
        JSR       DPUTPICOP(PC)
        MOVE.W    D7,-(SP)
        JSR       PutPicWord(PC)
        MOVEA.L   picSave(A3),A4                ; the calls can move the record
        MOVEA.L   (A4),A4
        MOVE.W    D7,picPnMode(A4)
PutPicVerb.MODEOK:
        PEA       pnPat(A3)                     ; the pen pattern
        MOVE.L    pnPixPat(A3),-(SP)
        PEA       picPnPat(A4)
        MOVE.L    picPnPP(A4),-(SP)
        MOVE.W    #opPnPat,-(SP)
        MOVE.W    #opPnPixPat,-(SP)
        JSR       UPDATEPAT(PC)
PutPicVerb.DONE:
        MOVEM.L   (SP)+,D7/A3-A4
        UNLK      A6
        RTD       #2
        ; The mode for a picture of version 1, in place of each arithmetic mode.
PutPicVerb.ARITHMODE:
        DC.B    srcCopy                         ; $20 blend
        DC.B      srcBic                        ; $21 addPin
        DC.B      srcXor                        ; $22 addOver
        DC.B      srcOr                         ; $23 subPin
        DC.B      srcOr                         ; $24 transparent
        DC.B      srcBic                        ; $25 adMax
        DC.B      srcXor                        ; $26 subOver
        DC.B      srcOr                         ; $27 adMin
