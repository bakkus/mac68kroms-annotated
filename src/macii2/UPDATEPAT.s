; UPDATEPAT.s
; Records a pattern of the port in the open picture, if it is different from the last one
; $0209F4-$020A9C
;
; The start of StdComment.s also tells about this file.
;
; FAULTS. UPDATEPAT has faults.

;---------------------------------------------------------------------------------------------------
; UPDATEPAT                                                                                 $0209F4
;
; Records a pattern of the port in the open picture, if it is different from the last one.
; PutPicVerb calls it for the pen, the background and the fill pattern.
;
; An old port has the 8 bytes of a pattern. A color port has the handle of a PixPat, which can also
; be an old pattern (type 0). An old pattern goes into the picture with the old opcode, a color
; pattern with the new one.
;
; The state record has a place for both forms. The type of the saved PixPat tells which form the
; picture got last.
;
; There is a fault with a picture of version 2 in an old port. The routine then takes 4 bytes of a
; pattern as the handle of a PixPat, because it tests the version and not the port. A program gets
; such a picture if it calls OPENCPICTURE (trap $AA20) in an old port. OpenPicture makes version 1
; there. Apple's later source tests the port (Pictures.a:3392).
;
; PROCEDURE UpdatePat(srcPat: Ptr; srcPixPat: PixPatHandle; savePat: Ptr; savePixPat: PixPatHandle;
; oldOp, newOp: INTEGER)
;
; In:    $14(SP).L  address of the 8 bytes in an old port
;        $10(SP).L  the PixPat of a color port
;        $C(SP).L   address of the saved 8 bytes in the state record
;        8(SP).L    the saved PixPat
;        6(SP).W    opcode for an old pattern
;        4(SP).W    opcode for a color pattern
;        A4         address of the state record of the picture
;        (A5).L     address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Map:   UPDATEPAT
; Apple: QuickDraw/Pictures.a:3363-3453
;---------------------------------------------------------------------------------------------------
UPDATEPAT:
        LINK.W    A6,#0
        MOVEM.L   D5-D6,-(SP)
        CMPI.W    #pictVersion,picVersion(A4)
        BNE.S     UPDATEPAT.PATNEW
        MOVEA.L   uppSrcPat(A6),A0
        MOVE.L    (A0)+,D5                      ; D5/D6 = the pattern of the port
        MOVE.L    (A0),D6
UPDATEPAT.PAT3:
        MOVEA.L   uppSavePat(A6),A0             ; is it the pattern of before?
        CMP.L     (A0)+,D5
        BNE.S     UPDATEPAT.PAT4
        CMP.L     (A0),D6
        BEQ.W     UPDATEPAT.DONE                ; no change
UPDATEPAT.PAT4:
        MOVEA.L   uppSavePat(A6),A0             ; it is new: keep a copy
        MOVE.L    D5,(A0)+
        MOVE.L    D6,(A0)
        MOVE.W    uppOldOp(A6),D0
        JSR       DPUTPICOP(PC)
        MOVE.L    uppSavePat(A6),-(SP)          ; a fault: the state record can have a new address
        JSR       PutPicPat(PC)
        BRA.S     UPDATEPAT.DONE
        ; The port has a PixPat. An old pattern has its 8 bytes in the block patData.
UPDATEPAT.PATNEW:
        MOVEA.L   uppSavePP(A6),A1
        MOVEA.L   (A1),A1
        MOVE.W    (A1),D0                       ; patType: the form that the picture got last
        MOVEA.L   uppSrcPP(A6),A0
        MOVEA.L   (A0),A0
        CMPI.W    #oldPat,(A0)
        BNE.S     UPDATEPAT.NOTOLD
        CLR.W     (A1)                          ; the saved PixPat is now an old pattern
        MOVEA.L   patData(A0),A0
        MOVEA.L   (A0),A0
        MOVE.L    (A0)+,D5                      ; D5/D6 = the 8 bytes
        MOVE.L    (A0),D6
        CMPI.W    #oldPat,D0
        BNE.S     UPDATEPAT.PAT4                ; the last one had colors: record without a comparison
        BRA.S     UPDATEPAT.PAT3
UPDATEPAT.NOTOLD:
        CMPI.W    #oldPat,D0                    ; a pattern with colors
        BEQ.S     UPDATEPAT.DONEW               ; the last one was an old pattern: record
        CLR.B     -(SP)
        MOVE.L    uppSrcPP(A6),-(SP)
        MOVE.L    uppSavePP(A6),-(SP)
        JSR       EQUALPAT(PC)
        TST.B     (SP)+
        BNE.S     UPDATEPAT.DONE                ; the two are equal
UPDATEPAT.DONEW:
        MOVE.L    uppSrcPP(A6),-(SP)            ; it is new: keep a copy
        MOVE.L    uppSavePP(A6),-(SP)
        JSR       ([$1624.W,ZA0,ZA0.W])         ; _CopyPixPat: the saved PixPat gets the new pattern
        MOVE.W    uppNewOp(A6),D0
        JSR       DPUTPICOP(PC)
        MOVE.L    uppSavePP(A6),-(SP)
        JSR       PUTPICPIXPAT(PC)
UPDATEPAT.DONE:
        MOVEM.L   (SP)+,D5-D6
        UNLK      A6
        RTD       #$14
