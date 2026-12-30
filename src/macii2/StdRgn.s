; StdRgn.s
; The standard routine that draws a region with a verb
; $0236AC-$02373A
;
; The start of StdPoly.s also tells about this file.
;
; FAULTS. StdRgn has a fault.

;---------------------------------------------------------------------------------------------------
; StdRgn                                                                                    $0236AC
;
; The standard routine that draws a region with a verb. First it records the operation in the open
; picture. Then STDDEVLOOP frames or fills the region on each screen that it touches. If the verb is
; frame and the user has a region open, it also adds the points of this region to the open one.
;
; A fault: the MOVE.B at the start does not change the high byte of D7.W, which is still that of the
;          caller. The routine then adds D7.W to the picture opcode. In a picture of version 2 an
;          opcode has 2 bytes, thus the record can get a wrong opcode. Apple's patch PB279 clears D7
;          first (Patches/PatchIIROM.a:3325-3343).
;
; PROCEDURE StdRgn(verb: GrafVerb; rgn: RgnHandle)
;
; In:    8(SP).B  verb: 0 = frame, 1 = paint, 2 = erase, 3 = invert, 4 = fill
;        4(SP).L  the region
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Regions.a:59-97. Later: it clears D7 first
;---------------------------------------------------------------------------------------------------
StdRgn:
        LINK.W    A6,#0
        MOVEM.L   D6-D7/A2-A4,-(SP)
        MOVE.B    stgVerb(A6),D7
        JSR       CheckPic(PC)                  ; A4 = QuickDraw globals, A3 = the port
        BLE.S     StdRgn.NOTPIC                 ; no open picture, or pnVis is less than -1
        MOVE.B    D7,-(SP)
        JSR       PutPicVerb(PC)                ; the pen and the patterns, if they changed
        MOVE.W    #$80,D0                       ; picture opcodes $80 to $84, one for each verb
        ADD.W     D7,D0                         ; adds the high byte of D7.W too
        JSR       DPUTPICOP(PC)
        MOVE.L    stgRgn(A6),-(SP)
        JSR       PutPicRgn(PC)                 ; the data of the region
StdRgn.NOTPIC:
        PEA       StdDraw_StdRgn(PC)            ; the routine that draws
        PEA       GetRect_StdRgn(PC)            ; the routine that gives the rectangle
        JSR       ([$1AA0.W,ZA0,ZA0.W])         ; trap $AB28: STDDEVLOOP
        MOVEM.L   (SP)+,D6-D7/A2-A4
        UNLK      A6
        RTD       #6

;---------------------------------------------------------------------------------------------------
; GetRect_StdRgn                                                                            $0236EE
;
; Gives STDDEVLOOP the bounds of the region. STDDEVLOOP calls it with A6 at the frame of StdRgn.
;
; In:    4(SP).L  address for the result
;        A6.L  frame of StdRgn
; Out:   the rectangle
; Uses:  D0, A0, A1
; Name:  Apple, Regions.a:105 (GetRect)
; Apple: QuickDraw/Regions.a:99-113
;---------------------------------------------------------------------------------------------------
GetRect_StdRgn:
        MOVE.L    (SP)+,D0                      ; return address
        MOVEA.L   (SP)+,A1                      ; the result
        MOVEA.L   stgRgn(A6),A0
        MOVEA.L   (A0),A0
        LEA       rgnBBox(A0),A0
        MOVE.L    (A0)+,(A1)+                   ; top and left
        MOVE.L    (A0),(A1)                     ; bottom and right
        MOVEA.L   D0,A0
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; StdDraw_StdRgn                                                                            $023704
;
; Draws the region on the current device, for STDDEVLOOP. With the verb frame it also adds the
; region to an open region.
;
; In:    D7.B  the verb
;        A3.L  the port
;        A4.L  the QuickDraw globals
;        (A5).L  address of the QuickDraw globals
;        A6.L  frame of StdRgn
; Out:   none
; Uses:  D0-D2, A0, A1
; Name:  Apple, Regions.a:122 (StdDraw)
; Apple: QuickDraw/Regions.a:116-139
;---------------------------------------------------------------------------------------------------
StdDraw_StdRgn:
        ; The argument for FrRgn or DrawRgn. PushVerb adds the mode and the pattern of the verb to
        ; it.
        MOVE.L    stgRgn(A6),-(SP)              ; the region
        JSR       ([$1A60.W,ZA0,ZA0.W])         ; trap $AB18: PushVerb
        TST.B     D7                            ; zero: frame
        BNE.S     StdDraw_StdRgn.NOTFR          ; an area
        TST.L     rgnSave(A3)
        BEQ.S     StdDraw_StdRgn.NOTRGN         ; no open region
        MOVE.L    stgRgn(A6),-(SP)
        MOVE.L    rgnBuf(A4),-(SP)
        PEA       rgnIndex(A4)
        PEA       rgnMax(A4)
        JSR       ([$1A6C.W,ZA0,ZA0.W])         ; trap $AB1B: PutRgn
StdDraw_StdRgn.NOTRGN:
        JSR       FrRgn(PC)                     ; frame the region
        BRA.S     StdDraw_StdRgn.DONE
StdDraw_StdRgn.NOTFR:
        JSR       DrawRgn(PC)                   ; all other verbs
StdDraw_StdRgn.DONE:
        RTS
