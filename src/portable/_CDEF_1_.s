; _CDEF_1_.s
; CDEF 1: scroll bars (Toolbox/ControlMgr/ScrollBarCDEF.a)
; $031B24-$0320F4
;
; This resource draws a scroll bar, finds the part at a point, and changes a position of the
; indicator into a value. The Control Manager calls it. The control record and the messages are in
; CMGR.s.
;
; THE DIRECTION. No field of the record tells if the bar is vertical or horizontal. TestHV compares
; the height with the width. It gives 0 or 2, and the code adds this to the offset of a side in a
; rectangle. Thus top(A1,D0.W) is the top or the left, and one code is sufficient for the 2
; directions.
;
; THE PARTS. TestHV also gives the width of the bar. The arrows and the indicator are as long as the
; bar is wide:
;
;     first arrow     at the top or at the left
;     free length     the length of the bar less these 3 parts. The indicator moves in it
;     indicator       its distance from the first arrow is
;                     free length * (value - minimum) / (maximum - minimum)
;     second arrow    at the bottom or at the right
;
; The images of the arrows have 16 by 16 points. For a different width, _CopyBits changes their
; size. A bar that is not active has no indicator, and the area between the arrows is white. The
; same is true if the minimum is equal to the maximum. Variant 1 draws only the arrows and the
; frame, and its hit test finds only the arrows.
;
; COLOR. The same code is in the ROM of a machine with Color QuickDraw. ROM85 is $7FFF here, thus
; cdIsColor is 0, and all code that uses a color table does not run.
;
; THE INDICATOR. The field contrlData has a region for it, which InitSBar makes. CalcIBox sets this
; region from the value. The draw message, the hit test and the message for the region of the
; indicator call it. If the user moves the indicator, the Control Manager gets the limits from
; ThumbSBar and moves an outline. Then it gives the distance to MoveSBar. This routine calculates
; the value from the position, and calls _SetCtlValue. If the value is new, that trap sends a draw
; message with the part inThumb. DrawSBar then draws the area and the indicator, but not the arrows.
;
; FAULTS. DrawSBar, CalcIBox, MoveSBar, RoundOff and ThumbSBar have faults.

        DC.L      $C00005D0,$000000AC           ; header of a heap block: its length with this header, then the relative handle

;---------------------------------------------------------------------------------------------------
; _CDEF_1_                                                                                  $031B2C
;
; The start of resource 'CDEF' 1, the definition of scroll bars. The Control Manager calls it with a
; message (see CDEF1).
;
; In:    $E(SP).W  variant, $A(SP).L  control, 8(SP).W  message, 4(SP).L  parameter
; Out:   $10(SP).L  result
; Uses:  D0-D2, A0, and what the control definition, ResErrProc and the grafProcs of the port
;        change, but not D3-D6 and A1-A4
;---------------------------------------------------------------------------------------------------
_CDEF_1_:
        BRA.S     CDEF1
        DC.W      0                             ; flags
        DC.B      'CDEF'                        ; the type of this resource
        DC.W      1                             ; its ID
        DC.B      $00,$0A                       ; version 10
CDEF1:
        ; CDEF1 does one message of the Control Manager for a scroll bar. Variant 1 draws
        ; only the arrows and the frame, without the gray area and the indicator. Apple's notes say
        ; that it is for Microsoft (ScrollBarCDEF.a:140). The indicator, also named the thumb, is a
        ; region. Its handle is in contrlData. CalcIBox calculates it again to draw, for the hit
        ; test and for the message for its region. MoveSBar and ThumbSBar use the region as it is.
        ; The messages 0 to 6, 10 and 11 have a routine. For all others the result does not change.
        ; It stays 0, because the Control Manager puts a 0 there before the call. For dragCtlMsg,
        ; this lets the Control Manager drag the indicator. The hit test gives a part code, and 10
        ; and 11 give 1. The other messages give 0.
        ; The messages 10 and 11 are for a Control Manager with 32-bit addresses, as in CDEF 0. The
        ; Control Manager of this ROM sends message 2 in their place.
        ; With Color QuickDraw, the routine also gets the color table of the control, and keeps the
        ; colors of the caller. That part does not run in this machine, because ROM85 is $7FFF.
        LINK.W    A6,#cd1SaveBack
        MOVEM.L   D3-D6/A1-A4,-(SP)
        CMPI.W    #thumbCtlMsg,cdMessage(A6)
        BLS.S     _CDEF_1_.MsgOK                ; message 0 to 6
        CMPI.W    #calcWholeCtlMsg,cdMessage(A6)
        BEQ.S     _CDEF_1_.MsgOK
        CMPI.W    #calcThumbCtlMsg,cdMessage(A6)
        BNE.W     _CDEF_1_.exit                 ; not a known message
_CDEF_1_.MsgOK:
        PEA       SavePen(A6)
        _GetPenState
        _PenNormal                              ; 1 by 1, black, copy mode
        CMPI.W    #$3FFF,ROM85                  ; $3FFF = the first ROM with Color QuickDraw
        SLS       cdIsColor(A6)
        BHI.S     _CDEF_1_.args                 ; no color: always so in this machine
        MOVEA.L   (A5),A0                       ; A0 = the port. The code does not use it
        MOVEA.L   (A0),A0
        PEA       cd1SaveFore(A6)
        _GetForeColor
        PEA       cd1SaveBack(A6)
        _GetBackColor
        ; Get the auxiliary record of the control, with its color table. _GetAuxCtl puts its handle
        ; into the long below the Boolean result.
        CLR.L     -(SP)
        CLR.B     -(SP)
        MOVE.L    cdControl(A6),-(SP)
        PEA       6(SP)
        _GetAuxCtl
        ADDQ.W    #2,SP
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A0),A0
        MOVEA.L   acCTable(A0),A0
        MOVE.L    A0,cdColorTblH(A6)
        _HLock                                  ; locked, because the next line keeps its address
        MOVE.L    (A0),cdColorTbl(A6)
        ; Get the arguments. They are in the registers for all the handlers.
_CDEF_1_.args:
        LEA       cdParam(A6),A0
        MOVE.L    (A0)+,D3                      ; D3 = the parameter
        MOVE.W    (A0)+,D0                      ; the message
        MOVEA.L   (A0)+,A3                      ; A3 = the control
        MOVE.W    (A0)+,D6                      ; D6 = the variant
        CLR.L     (A0)                          ; the result
        MOVEA.L   (A3),A0                       ; A0 = the control record
        ; The table has no place for the messages 7 to 9. Thus 10 and 11 become the indexes 7 and 8.
        CMPI.W    #thumbCtlMsg,D0
        BLS.W     _CDEF_1_.index
        SUBQ.W    #3,D0
_CDEF_1_.index:
        ADD.W     D0,D0
        LEA       _CDEF_1_.GoScrollBar(PC),A1
        ADDA.W    0(A1,D0.W),A1
        JSR       (A1)
        PEA       SavePen(A6)
        _SetPenState
        TST.B     cdIsColor(A6)
        BEQ.S     _CDEF_1_.exit
        MOVEA.L   cdColorTblH(A6),A0
        _HUnlock                                ; this clears a lock from before too
        PEA       cd1SaveFore(A6)
        _RGBForeColor
        PEA       cd1SaveBack(A6)
        _RGBBackColor
_CDEF_1_.exit:
        MOVEM.L   (SP)+,D3-D6/A1-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDA.W    #$C,SP                        ; remove the 12 bytes of arguments
        JMP       (A0)
_CDEF_1_.GoScrollBar:
        DC.W      DrawSBar-_CDEF_1_.GoScrollBar ; 0, drawCtlMsg
        DC.W      HitSBar-_CDEF_1_.GoScrollBar  ; 1, hitCtlMsg
        DC.W      CalcSBar-_CDEF_1_.GoScrollBar ; 2, calcCtlMsg
        DC.W      InitSBar-_CDEF_1_.GoScrollBar ; 3, newCtlMsg
        DC.W      DispSBar-_CDEF_1_.GoScrollBar ; 4, dispCtlMsg
        DC.W      MoveSBar-_CDEF_1_.GoScrollBar ; 5, posCtlMsg
        DC.W      ThumbSBar-_CDEF_1_.GoScrollBar ; 6, thumbCtlMsg
        DC.W      CalcWholeSBar-_CDEF_1_.GoScrollBar ; 10, calcWholeCtlMsg
        DC.W      CalcThumbSBar-_CDEF_1_.GoScrollBar ; 11, calcThumbCtlMsg
DownRightArrows:
        ; The images of the arrow boxes, 16 by 16 points: 4 arrows, each also highlighted. The two
        ; labels share the table: the second label points $40 bytes after the first. From each
        ; label, the images for a horizontal bar are at 0 and for a vertical bar at $80. A
        ; highlighted image comes $20 bytes after the usual image.
        ; Right arrow, $00 from DownRightArrows
        DC.W      $FFFF                         ; ################
        DC.W      $8081                         ; #.......#......#
        DC.W      $80C1                         ; #.......##.....#
        DC.W      $80A1                         ; #.......#.#....#
        DC.W      $8F91                         ; #...#####..#...#
        DC.W      $8809                         ; #...#.......#..#
        DC.W      $8805                         ; #...#........#.#
        DC.W      $8803                         ; #...#.........##
        DC.W      $8805                         ; #...#........#.#
        DC.W      $8809                         ; #...#.......#..#
        DC.W      $8F91                         ; #...#####..#...#
        DC.W      $80A1                         ; #.......#.#....#
        DC.W      $80C1                         ; #.......##.....#
        DC.W      $8081                         ; #.......#......#
        DC.W      $8001                         ; #..............#
        DC.W      $FFFF                         ; ################
        ; Right arrow, highlighted, $20 from DownRightArrows
        DC.W      $FFFF                         ; ################
        DC.W      $8081                         ; #.......#......#
        DC.W      $80C1                         ; #.......##.....#
        DC.W      $80E1                         ; #.......###....#
        DC.W      $8FF1                         ; #...########...#
        DC.W      $8FF9                         ; #...#########..#
        DC.W      $8FFD                         ; #...##########.#
        DC.W      $8FFF                         ; #...############
        DC.W      $8FFD                         ; #...##########.#
        DC.W      $8FF9                         ; #...#########..#
        DC.W      $8FF1                         ; #...########...#
        DC.W      $80E1                         ; #.......###....#
        DC.W      $80C1                         ; #.......##.....#
        DC.W      $8081                         ; #.......#......#
        DC.W      $8001                         ; #..............#
        DC.W      $FFFF                         ; ################
UpLeftArrows:
        ; Left arrow, $40 from DownRightArrows, $00 from UpLeftArrows
        DC.W      $FFFF                         ; ################
        DC.W      $8101                         ; #......#.......#
        DC.W      $8301                         ; #.....##.......#
        DC.W      $8501                         ; #....#.#.......#
        DC.W      $89F1                         ; #...#..#####...#
        DC.W      $9011                         ; #..#.......#...#
        DC.W      $A011                         ; #.#........#...#
        DC.W      $C011                         ; ##.........#...#
        DC.W      $A011                         ; #.#........#...#
        DC.W      $9011                         ; #..#.......#...#
        DC.W      $89F1                         ; #...#..#####...#
        DC.W      $8501                         ; #....#.#.......#
        DC.W      $8301                         ; #.....##.......#
        DC.W      $8101                         ; #......#.......#
        DC.W      $8001                         ; #..............#
        DC.W      $FFFF                         ; ################
        ; Left arrow, highlighted, $60 from DownRightArrows, $20 from UpLeftArrows
        DC.W      $FFFF                         ; ################
        DC.W      $8101                         ; #......#.......#
        DC.W      $8301                         ; #.....##.......#
        DC.W      $8701                         ; #....###.......#
        DC.W      $8FF1                         ; #...########...#
        DC.W      $9FF1                         ; #..#########...#
        DC.W      $BFF1                         ; #.##########...#
        DC.W      $FFF1                         ; ############...#
        DC.W      $BFF1                         ; #.##########...#
        DC.W      $9FF1                         ; #..#########...#
        DC.W      $8FF1                         ; #...########...#
        DC.W      $8701                         ; #....###.......#
        DC.W      $8301                         ; #.....##.......#
        DC.W      $8101                         ; #......#.......#
        DC.W      $8001                         ; #..............#
        DC.W      $FFFF                         ; ################
        ; Down arrow, $80 from DownRightArrows
        DC.W      $FFFF                         ; ################
        DC.W      $8001                         ; #..............#
        DC.W      $8001                         ; #..............#
        DC.W      $8FE1                         ; #...#######....#
        DC.W      $8821                         ; #...#.....#....#
        DC.W      $8821                         ; #...#.....#....#
        DC.W      $8821                         ; #...#.....#....#
        DC.W      $F83D                         ; #####.....####.#
        DC.W      $A009                         ; #.#.........#..#
        DC.W      $9011                         ; #..#.......#...#
        DC.W      $8821                         ; #...#.....#....#
        DC.W      $8441                         ; #....#...#.....#
        DC.W      $8281                         ; #.....#.#......#
        DC.W      $8101                         ; #......#.......#
        DC.W      $8001                         ; #..............#
        DC.W      $FFFF                         ; ################
        ; Down arrow, highlighted, $A0 from DownRightArrows
        DC.W      $FFFF                         ; ################
        DC.W      $8001                         ; #..............#
        DC.W      $8001                         ; #..............#
        DC.W      $8FE1                         ; #...#######....#
        DC.W      $8FE1                         ; #...#######....#
        DC.W      $8FE1                         ; #...#######....#
        DC.W      $8FE1                         ; #...#######....#
        DC.W      $FFFD                         ; ##############.#
        DC.W      $BFF9                         ; #.###########..#
        DC.W      $9FF1                         ; #..#########...#
        DC.W      $8FE1                         ; #...#######....#
        DC.W      $87C1                         ; #....#####.....#
        DC.W      $8381                         ; #.....###......#
        DC.W      $8101                         ; #......#.......#
        DC.W      $8001                         ; #..............#
        DC.W      $FFFF                         ; ################
        ; Up arrow, $80 from UpLeftArrows
        DC.W      $FFFF                         ; ################
        DC.W      $8001                         ; #..............#
        DC.W      $8101                         ; #......#.......#
        DC.W      $8281                         ; #.....#.#......#
        DC.W      $8441                         ; #....#...#.....#
        DC.W      $8821                         ; #...#.....#....#
        DC.W      $9011                         ; #..#.......#...#
        DC.W      $A009                         ; #.#.........#..#
        DC.W      $F83D                         ; #####.....####.#
        DC.W      $8821                         ; #...#.....#....#
        DC.W      $8821                         ; #...#.....#....#
        DC.W      $8821                         ; #...#.....#....#
        DC.W      $8FE1                         ; #...#######....#
        DC.W      $8001                         ; #..............#
        DC.W      $8001                         ; #..............#
        DC.W      $FFFF                         ; ################
        ; Up arrow, highlighted, $A0 from UpLeftArrows
        DC.W      $FFFF                         ; ################
        DC.W      $8001                         ; #..............#
        DC.W      $8101                         ; #......#.......#
        DC.W      $8381                         ; #.....###......#
        DC.W      $87C1                         ; #....#####.....#
        DC.W      $8FE1                         ; #...#######....#
        DC.W      $9FF1                         ; #..#########...#
        DC.W      $BFF9                         ; #.###########..#
        DC.W      $FFFD                         ; ##############.#
        DC.W      $8FE1                         ; #...#######....#
        DC.W      $8FE1                         ; #...#######....#
        DC.W      $8FE1                         ; #...#######....#
        DC.W      $8FE1                         ; #...#######....#
        DC.W      $8001                         ; #..............#
        DC.W      $8001                         ; #..............#
        DC.W      $FFFF                         ; ################

;---------------------------------------------------------------------------------------------------
; SetUpColor_CDEF1                                                                          $031D04
;
; Finds the color of a part of the scroll bar in the color table of the control, and puts the
; address of the color on the stack, for _RGBForeColor or _RGBBackColor. If the table does not have
; the part, the routine gives the first color. It is a copy of SetUpColor_CDEF0 in CDEF 0, because
; each resource must have all its code.
;
; Name:  Apple, ScrollBarCDEF.a:1582 (SetUpColor)
; In:    D0.W  the part code: cFrameColor, cBodyColor or cThumbColor
;        cdColorTbl(A6)  the color table
; Out:   (SP).L  the address of the color, for the caller
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
SetUpColor_CDEF1:
        MOVE.L    D1,-(SP)
        MOVEA.L   cdColorTbl(A6),A0
        MOVE.W    ctSize(A0),D1                 ; the index of the last entry
        MULU.W    #8,D1                         ; 8 bytes in an entry
SetUpColor_CDEF1.legalIndex:
        CMP.W     ctTable(A0,D1.W),D0
        BEQ.S     SetUpColor_CDEF1.foundIt
        SUBQ.W    #8,D1
        BGE.S     SetUpColor_CDEF1.legalIndex
        MOVEQ     #0,D1                         ; not in the table: the first entry
SetUpColor_CDEF1.foundIt:
        LEA       ctTable+2(A0,D1.W),A0
        MOVE.L    A0,D0
        MOVE.L    (SP)+,D1
        MOVEA.L   (SP)+,A0                      ; the return address
        MOVE.L    D0,-(SP)                      ; the address of the color goes into its place
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; DrawSBar                                                                                  $031D2C
;
; Draws the scroll bar, or only one arrow, or only the indicator with the area between the arrows.
;
; A change to the highlight state 254, or from 254 to 0, sends the part 254. This is not a part of
; the bar, thus the routine draws no part. The bar changes its look only when another message draws
; the parts.
;
; In color, black becomes the frame color, and white becomes the body color. Thus the arrows and the
; gray pattern have these 2 colors. The indicator has the thumb color as its background.
;
; Name:  Apple, ScrollBarCDEF.a:468
; In:    A0.L  control record
;        A3.L  control handle
;        D3.W  part to draw: 0 or $FF in the low byte = all, inUpButton, inDownButton, inThumb = all
;              except the arrows
;        D6.W  variant
;        A6.L  frame of CDEF1
;        (A5).L  address of the QuickDraw globals
; Out:   none
; Uses:  D0-D4, A0, A1, and what ResErrProc and the grafProcs of the port change. It changes
;        TempRect and IconBitmap.
; Apple: Toolbox/ControlMgr/ScrollBarCDEF.a:554-692 (a later version)
;---------------------------------------------------------------------------------------------------
DrawSBar:
        TST.B     cdIsColor(A6)
        BEQ.S     DrawSBar.noColor
        MOVEQ     #cFrameColor,D0
        BSR.S     SetUpColor_CDEF1
        _RGBForeColor
        MOVEQ     #cBodyColor,D0
        BSR.S     SetUpColor_CDEF1
        _RGBBackColor
        MOVEA.L   (A3),A0                       ; the record: the color traps can move it
DrawSBar.noColor:
        TST.B     contrlVis(A0)
        BEQ.W     StubSBar                      ; hidden
        CMPI.B    #$FF,D3
        BNE.S     DrawSBar.part                 ; a part
        MOVEQ     #0,D3                         ; after a change to the state 255, or from it to 0, draw all
DrawSBar.part:
        MOVE.B    contrlHilite(A0),D4           ; nothing uses this value
        ; The first arrow: a square at the top or at the left. The number in D0 selects the
        ; direction: 0(A1,D0) is the top or the left, and 4(A1,D0) is the bottom or the right.
        BSR.W     GetTCtlRect
        BSR.W     TestHV
        MOVE.W    top(A1,D0.W),D1
        ADD.W     D2,D1                         ; D2 = the width of the bar
        MOVE.W    D1,bottom(A1,D0.W)
        LEA       UpLeftArrows(PC),A1
        MOVEQ     #inUpButton,D1
        MOVEM.W   D0/D2,-(SP)
        BSR.S     ShouldIDraw
        BNE.S     DrawSBar.SkipUp               ; do not draw this part
        BSR.W     DrawArrowBox
        ; The second arrow: a square at the bottom or at the right.
DrawSBar.SkipUp:
        BSR.W     GetTCtlRect
        MOVEM.W   (SP)+,D0/D2
        MOVE.W    bottom(A1,D0.W),D1
        SUB.W     D2,D1
        MOVE.W    D1,top(A1,D0.W)
        LEA       DownRightArrows(PC),A1
        MOVEQ     #inDownButton,D1
        BSR.S     ShouldIDraw
        BNE.S     DrawSBar.SkipDown             ; do not draw this part
        BSR.W     DrawArrowBox
        ; The area between the arrows: light gray, or white if the bar is not active.
DrawSBar.SkipDown:
        CMPI.W    #1,D6
        BEQ.W     FrameCtl                      ; variant 1: only the frame
        MOVE.W    #inThumb,D1
        BSR.S     ShouldIDraw
        BNE.S     StubSBar                      ; an arrow, or no part, was necessary
        BSR.W     GetTCtlRect
        MOVE.L    A1,-(SP)                      ; the rectangle for _FillRect
        BSR.W     GetOldStyleLtGray
        MOVE.L    A0,-(SP)                      ; the pattern for _FillRect
        BSR.S     IsDisabled
        BNE.S     DrawSBar.fill                 ; active
        MOVEA.L   (A5),A0
        LEA       white(A0),A0
        MOVE.L    A0,(SP)                       ; white in place of gray
DrawSBar.fill:
        LEA       TempRect,A1
        MOVEA.L   A1,A0
        BSR.S     TestHV
        SWAP      D2                            ; the width of the bar for the long direction
        MOVE.W    #1,D2                         ; 1 for the other direction: keep the frame
        TST.W     D0
        BEQ.S     DrawSBar.inset                ; vertical: the high word is for the vertical direction
        SWAP      D2
DrawSBar.inset:
        MOVE.L    A1,-(SP)
        MOVE.L    D2,-(SP)
        _InsetRect
        _FillRect                               ; with the two arguments from above
        BRA.S     DoIndicatorColor              ; now the indicator

;---------------------------------------------------------------------------------------------------
; ShouldIDraw                                                                               $031DDE
;
; Tells if the caller must draw a part.
;
; Name:  Apple, ScrollBarCDEF.a:834
; In:    D1.W  part code of the part
;        D3.W  part that the message asks for, or 0 for all
; Out:   Z flag  set = draw it
; Uses:  none
; Apple: Toolbox/ControlMgr/ScrollBarCDEF.a:834-841. That version also draws all parts for inThumb.
;---------------------------------------------------------------------------------------------------
ShouldIDraw:
        TST.W     D3
        BEQ.S     StubSBar                      ; all parts
        CMP.W     D1,D3
StubSBar:
        RTS

;---------------------------------------------------------------------------------------------------
; IsDisabled                                                                                $031DE6
;
; Tells if the scroll bar is not active. This is so for the highlight states 254 and 255, and also
; if the minimum and the maximum are the same.
;
; Name:  Apple, ScrollBarCDEF.a:846
; In:    A3.L  control handle
;        (A5).L  address of the QuickDraw globals, for DoIndicator
;        A6.L  frame of CDEF1, for DoIndicatorColor and DoIndicator
; Out:   Z flag  set = not active
;        A0.L  control record
; Uses:  D0, A0
; Apple: Toolbox/ControlMgr/ScrollBarCDEF.a:846-854. That version has no test for 254
;---------------------------------------------------------------------------------------------------
IsDisabled:
        MOVEA.L   (A3),A0
        MOVE.B    contrlHilite(A0),D0
        ADDQ.B    #1,D0
        BEQ.S     IsDisabled.doneChecking       ; 255
        ADDQ.B    #1,D0
        BEQ.S     IsDisabled.doneChecking       ; 254
        MOVE.W    contrlMin(A0),D0
        CMP.W     contrlMax(A0),D0
IsDisabled.doneChecking:
        RTS
DoIndicatorColor:
        TST.B     cdIsColor(A6)
        BEQ.S     DoIndicator
        MOVEQ     #cThumbColor,D0
        BSR.W     SetUpColor_CDEF1
        _RGBBackColor
DoIndicator:
        BSR.W     CalcIBox
        BSR.S     IsDisabled
        BEQ.S     FrameCtl                      ; not active
        MOVE.L    contrlData(A0),-(SP)          ; the indicator, for _FrameRgn
        MOVE.L    (SP),-(SP)                    ; and for _FillRgn
        MOVEA.L   (A5),A0
        PEA       white(A0)
        _FillRgn
        _FrameRgn
FrameCtl:
        MOVEA.L   (A3),A0
        PEA       contrlRect(A0)
        _FrameRect
        RTS

;---------------------------------------------------------------------------------------------------
; TestHV                                                                                    $031E2E
;
; Finds the direction of a bar from the form of its rectangle. The result is an offset: with it, the
; same code can use the top and bottom of a rectangle, or the left and right.
;
; In:    A0.L  rectangle
; Out:   D0.L  0 = vertical (also for a square), 2 = horizontal. The Z flag agrees with it
;        D2.W  the width of the bar, that is, its smaller dimension
; Uses:  D0-D2
; Apple: Toolbox/ControlMgr/ScrollBarCDEF.a:861-876
;---------------------------------------------------------------------------------------------------
TestHV:
        MOVE.W    bottom(A0),D0
        SUB.W     top(A0),D0
        MOVE.W    right(A0),D1
        SUB.W     left(A0),D1
        CMP.W     D0,D1
        BGT.S     TestHV.horizontal             ; the width is larger than the height
        MOVE.W    D1,D2
        MOVEQ     #0,D0
        RTS
TestHV.horizontal:
        MOVE.W    D0,D2
        MOVEQ     #2,D0
        RTS

;---------------------------------------------------------------------------------------------------
; DrawArrowBox                                                                              $031E4C
;
; Draws one arrow box. It selects one of four images, from the direction of the bar and from the
; highlight state.
;
; Name:  Apple, ScrollBarCDEF.a:776
; In:    A1.L  UpLeftArrows or DownRightArrows
;        A3.L  control handle
;        D0.W  0 = vertical, 2 = horizontal
;        D1.B  part code of the arrow
;        TempRect  its box
;        (A5).L  address of the QuickDraw globals
; Out:   none
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change. It changes IconBitmap.
;---------------------------------------------------------------------------------------------------
DrawArrowBox:
        MOVEA.L   (A3),A0
        CMP.B     contrlHilite(A0),D1
        BNE.S     DrawArrowBox.direction        ; the user does not press this arrow
        ADDA.W    #$20,A1                       ; the highlighted image
DrawArrowBox.direction:
        TST.W     D0
        BNE.S     DrawArrowBox.plot             ; horizontal
        ADDA.W    #$80,A1                       ; the images of a vertical bar
DrawArrowBox.plot:
        CLR.W     D0                            ; D0 = srcCopy
        BSR.S     PlotSymbol_CDEF1
        RTS

;---------------------------------------------------------------------------------------------------
; PlotSymbol_CDEF1                                                                          $031E66
;
; Copies an image of 16 by 16 points to the current port. _CopyBits changes the size of the image if
; the box has another size.
;
; Name:  Apple, ScrollBarCDEF.a:1678 (PlotSymbol)
; In:    A1.L  image
;        D0.W  transfer mode
;        TempRect  destination
;        (A5).L  address of the QuickDraw globals
; Out:   none
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change. It changes IconBitmap.
;---------------------------------------------------------------------------------------------------
PlotSymbol_CDEF1:
        ; Make a BitMap record for the image in low memory.
        LEA       IconBitmap,A0
        MOVE.L    A1,(A0)+                      ; baseAddr
        MOVE.W    #2,(A0)+                      ; rowBytes
        CLR.L     (A0)+                         ; bounds: 0, 0, 16, 16
        MOVE.L    #$100010,(A0)
        PEA       IconBitmap                    ; the source
        MOVEA.L   (SP),A0
        MOVEA.L   (A5),A1
        MOVEA.L   (A1),A1                       ; A1 = the current port
        PEA       portBits(A1)                  ; the destination
        PEA       bounds(A0)
        PEA       TempRect
        MOVE.W    D0,-(SP)
        CLR.L     -(SP)                         ; no mask region
        _CopyBits
        RTS

;---------------------------------------------------------------------------------------------------
; CalcIBox                                                                                  $031E96
;
; Calculates the position of the indicator from the value of the control, and puts it into the
; indicator's region. The indicator is between the 2 arrows. It is as long as the bar is wide, and
; 1 point smaller on each side of the bar. The free length is the length of the bar less three
; squares: two arrows and the indicator. The distance from the first arrow is free length * (value -
; minimum) / (maximum - minimum).
;
; In:    A3.L  control handle
; Out:   IndicatorRect(A6)  the rectangle of the indicator
;        contrlData  region of the indicator, set to the same rectangle
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/ControlMgr/ScrollBarCDEF.a:883-947
;---------------------------------------------------------------------------------------------------
CalcIBox:
        MOVE.W    D3,-(SP)
        LEA       IndicatorRect(A6),A1
        BSR.S     GetCtlRect                    ; start with the rectangle of the control
        MOVEQ     #0,D1                         ; not necessary: the MULU below writes all of D1
        MOVEA.L   (A3),A0
        LEA       contrlRect(A0),A0
        BSR.S     TestHV
        MOVE.W    D2,D3                         ; D3 = the width of the bar
        ; D1 = the free length. If the bar is shorter than three squares, it is negative. MULU uses
        ; it as a large positive number, and the indicator gets a wrong position for each value
        ; between the minimum and the maximum.
        MOVE.W    bottom(A0,D0.W),D1
        SUB.W     top(A0,D0.W),D1
        SUB.W     D2,D1                         ; the first arrow
        SUB.W     D2,D1                         ; the second arrow
        SUB.W     D2,D1                         ; the indicator
        MOVEA.L   (A3),A0
        MOVE.W    contrlValue(A0),D2
        SUB.W     contrlMin(A0),D2
        MULU.W    D2,D1
        MOVE.W    contrlMax(A0),D2
        SUB.W     contrlMin(A0),D2
        BEQ.S     CalcIBox.Scale0               ; minimum = maximum: put the indicator at the start
        DIVU.W    D2,D1
        BSR.W     RoundOff
        ADD.W     D3,D1                         ; after the first arrow
        ; D1 = the distance from the start of the bar. Set the two sides in the long direction, and
        ; then move the other two sides in by 1.
CalcIBox.UpdateIRect:
        LEA       IndicatorRect(A6),A1
        ADD.W     top(A1,D0.W),D1
        MOVE.W    D1,top(A1,D0.W)
        ADD.W     D3,D1                         ; the indicator is as long as the bar is wide
        MOVE.W    D1,bottom(A1,D0.W)
        EORI.W    #2,D0                         ; the other direction
        ADDQ.W    #1,top(A1,D0.W)
        SUBQ.W    #1,bottom(A1,D0.W)
        MOVE.L    contrlData(A0),-(SP)
        MOVE.L    A1,-(SP)
        _RectRgn
        MOVE.W    (SP)+,D3
        RTS
CalcIBox.Scale0:
        MOVE.W    D3,D1
        BRA.S     CalcIBox.UpdateIRect

;---------------------------------------------------------------------------------------------------
; GetTCtlRect                                                                               $031F04
;
; Copies the rectangle of the control to TempRect.
;
; Name:  Apple, ScrollBarCDEF.a:953
; In:    A3.L  control handle
; Out:   A1.L  address of TempRect
;        A0.L  address of contrlRect in the record
; Uses:  A0, A1
; Apple: Toolbox/ControlMgr/ScrollBarCDEF.a:953-959
;---------------------------------------------------------------------------------------------------
GetTCtlRect:
        LEA       TempRect,A1

;---------------------------------------------------------------------------------------------------
; GetCtlRect                                                                                $031F08
;
; Copies the rectangle of the control.
;
; Name:  Apple, ScrollBarCDEF.a:954
; In:    A1.L  destination
;        A3.L  control handle
; Out:   A0.L  address of contrlRect in the record
; Uses:  A0
; Apple: Toolbox/ControlMgr/ScrollBarCDEF.a:954-959
;---------------------------------------------------------------------------------------------------
GetCtlRect:
        MOVEA.L   (A3),A0
        LEA       contrlRect(A0),A0
        MOVE.L    (A0),(A1)
        MOVE.L    botRight(A0),botRight(A1)
NoSBarHit:
        RTS

;---------------------------------------------------------------------------------------------------
; HitSBar                                                                                   $031F18
;
; The hit test: finds the part of the scroll bar at a point. The sequence of the tests is: first
; arrow, second arrow, indicator, and then the areas before and after the indicator.
;
; Name:  Apple, ScrollBarCDEF.a:965
; In:    A0.L  control record
;        A3.L  control handle
;        D3.L  point, in window coordinates
;        D6.W  variant
; Out:   cdResult+2(A6).W  part code, 254 for a bar with the highlight state 254, or no change (0)
;                          if there is no hit
; Uses:  D0-D4, A0, A1, A4
; Apple: Toolbox/ControlMgr/ScrollBarCDEF.a:965-1054
;---------------------------------------------------------------------------------------------------
HitSBar:
        MOVE.B    contrlHilite(A0),D4
        CMPI.B    #$FE,D4
        BEQ.S     HitSBar.inrect                ; 254: the result is not 0
        BSR.W     IsDisabled
        BEQ.S     NoSBarHit                     ; not active: no hit
HitSBar.inrect:
        LEA       contrlRect(A0),A4             ; A4 = the rectangle of the control
        CLR.W     -(SP)                         ; space for the result
        MOVE.L    D3,-(SP)
        MOVE.L    A4,-(SP)
        _PtInRect
        TST.B     (SP)+
        BEQ.S     NoSBarHit                     ; not in the control
        ADDQ.B    #2,D4
        BEQ.S     HitSBar.state254              ; 254
        ; From here to the indicator test, the low word of D3 is the coordinate in the long
        ; direction, D0 = the direction, D2 = the width of the bar.
        BSR.S     NormalizePt
        MOVE.W    D3,D1
        SUB.W     top(A4,D0.W),D1
        CMP.W     D2,D1
        BGT.S     HitSBar.notup                 ; after the first arrow
        MOVEQ     #inUpButton,D0
        BRA.S     HitSBar.UpdateResult
HitSBar.notup:
        MOVE.W    bottom(A4,D0.W),D1
        SUB.W     D3,D1
        CMP.W     D2,D1
        BGT.S     HitSBar.CheckInd              ; before the second arrow
        MOVEQ     #inDownButton,D0
HitSBar.UpdateResult:
        MOVE.W    D0,cdResult+2(A6)
        RTS
HitSBar.state254:
        MOVE.W    #$FE,D0
        BRA.S     HitSBar.UpdateResult
HitSBar.CheckInd:
        CMPI.W    #1,D6
        BEQ.S     NoSBarHit                     ; variant 1: there is no indicator and no page area
        BSR.W     CalcIBox                      ; the region of the indicator, from the value
        BSR.S     NormalizePt                   ; the same call puts the point back
        CLR.W     -(SP)                         ; space for the result
        MOVE.L    D3,-(SP)
        MOVEA.L   (A3),A0
        MOVE.L    contrlData(A0),-(SP)
        _PtInRgn
        TST.B     (SP)+
        BEQ.S     HitSBar.CheckPage             ; not in the indicator
        MOVE.W    #inThumb,D0
        BRA.S     HitSBar.UpdateResult
        ; In a page area. Compare the point with the middle of the indicator.
HitSBar.CheckPage:
        BSR.S     NormalizePt
        MOVEA.L   (A3),A0
        MOVEA.L   contrlData(A0),A0
        MOVEA.L   (A0),A0
        LEA       rgnBBox(A0),A0
        MOVE.W    bottom(A0,D0.W),D1
        SUB.W     top(A0,D0.W),D1
        LSR.W     #1,D1
        ADD.W     top(A0,D0.W),D1               ; D1 = the middle
        CMP.W     D1,D3
        BLT.S     HitSBar.PageItUp              ; before the indicator
        MOVEQ     #inPageDown,D0
        BRA.S     HitSBar.UpdateResult
HitSBar.PageItUp:
        MOVEQ     #inPageUp,D0
        BRA.S     HitSBar.UpdateResult

;---------------------------------------------------------------------------------------------------
; NormalizePt                                                                               $031FAE
;
; Puts the important coordinate of a point into the low word: the vertical one for a vertical bar. A
; second call puts the point back.
;
; Name:  Apple, ScrollBarCDEF.a:1059
; In:    A4.L  rectangle of the bar
;        D3.L  point
; Out:   D3.L  point, with its words in the other sequence if the bar is vertical
;        D0.L  direction, as from TestHV
;        D2.W  width of the bar
; Uses:  D0-D3, A0
; Apple: Toolbox/ControlMgr/ScrollBarCDEF.a:1059-1064
;---------------------------------------------------------------------------------------------------
NormalizePt:
        MOVEA.L   A4,A0
        BSR.W     TestHV
        BNE.S     NormalizePt.exit              ; horizontal: the low word is already the horizontal coordinate
        SWAP      D3
NormalizePt.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; CalcSBar                                                                                  $031FBA
;
; Calculates the region of the scroll bar, or of its indicator. For the indicator it also sets the
; pattern that the Control Manager uses to drag the outline.
;
; Name:  Apple, ScrollBarCDEF.a:1071
; In:    A0.L  control record
;        A3.L  control handle
;        D3.L  region that gets the result. The high bit is set for the indicator
; Out:   DragPattern  light gray, only for the indicator
; Uses:  D0-D3, A0, A1, and what ResErrProc changes
; Apple: Toolbox/ControlMgr/ScrollBarCDEF.a:1071-1091
; Doc:   Spinside, The Control Manager, "The Routine to Calculate Regions"
;---------------------------------------------------------------------------------------------------
CalcSBar:
        TST.L     D3
        BPL.S     GetWholeRgn                   ; the full scroll bar
        ANDI.L    #$FFFFFF,D3                   ; the indicator: remove the flag, which is the full high byte
GetIndRgn:
        BSR.W     CalcIBox
        MOVEA.L   (A3),A0
        MOVE.L    contrlData(A0),-(SP)          ; the source
        MOVE.L    D3,-(SP)
        _CopyRgn
        BSR.S     GetOldStyleLtGray
        MOVE.L    (A0)+,DragPattern
        MOVE.L    (A0),DragPattern+4
        RTS

;---------------------------------------------------------------------------------------------------
; CalcWholeSBar                                                                             $031FDE
;
; Does message 10: gives the region of the full scroll bar. It sets the result to 1, which tells the
; caller that this definition knows the message. The Control Manager of this ROM does not send it.
;
; Name:  Apple, ScrollBarCDEF.a:1095
; In:    A0.L  control record
;        D3.L  region that gets the result. The handle can use all 32 bits
; Out:   cdResult(A6).L  1
; Uses:  D0, A0, A1
; Apple: Toolbox/ControlMgr/ScrollBarCDEF.a:1095-1101
;---------------------------------------------------------------------------------------------------
CalcWholeSBar:
        MOVE.B    #1,cdResult+3(A6)             ; the low byte of the long, which is 0 before this
GetWholeRgn:
        MOVE.L    D3,-(SP)
        PEA       contrlRect(A0)
        _RectRgn
        RTS

;---------------------------------------------------------------------------------------------------
; CalcThumbSBar                                                                             $031FEE
;
; Does message 11: gives the region of the indicator. The result is 1, as for message 10. The
; Control Manager of this ROM does not send it.
;
; Name:  Apple, ScrollBarCDEF.a:1103
; In:    A3.L  control handle
;        D3.L  region that gets the result. The handle can use all 32 bits
; Out:   cdResult(A6).L  1
;        DragPattern  light gray
; Uses:  D0-D2, A0, A1, and what ResErrProc changes
; Apple: Toolbox/ControlMgr/ScrollBarCDEF.a:1103-1105
;---------------------------------------------------------------------------------------------------
CalcThumbSBar:
        MOVE.B    #1,cdResult+3(A6)
        BRA.S     GetIndRgn

;---------------------------------------------------------------------------------------------------
; GetOldStyleLtGray                                                                         $031FF6
;
; Gets the light gray pattern of scroll bars, resource 'PAT ' 17.
;
; Name:  Apple, ScrollBarCDEF.a:1131
; In:    none
; Out:   A0.L  address of the pattern. The pattern can move when memory moves
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/ControlMgr/ScrollBarCDEF.a:1131-1136. That version gives back the handle
;---------------------------------------------------------------------------------------------------
GetOldStyleLtGray:
        SUBQ.W    #4,SP                         ; space for the handle
        MOVE.W    #sBarPatID,-(SP)
        _GetPattern
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A0),A0
        RTS

;---------------------------------------------------------------------------------------------------
; MoveSBar                                                                                  $032004
;
; Sets the value of the control after the user drags the indicator to a new position. This is the
; calculation of CalcIBox in the opposite direction: value = minimum + distance * (maximum -
; minimum) / free length. _SetCtlValue draws the indicator again if this value is new.
;
; The free length has no test. It is 0 if the length of the bar is 3 times its width. The division
; then causes an exception. The mouse cannot cause this. The limits of ThumbSBar are then only 1
; point long, thus the distance is 0. The Control Manager then does not send this message. Only a
; program that sends the message itself gets the exception.
;
; In:    A0.L  control record
;        A3.L  control handle
;        D3.L  point: the vertical and the horizontal distance of the movement
; Out:   contrlValue
; Uses:  D0-D3, A0, A1, A4, and what the control definition and ResErrProc change
; Apple: Toolbox/ControlMgr/ScrollBarCDEF.a:1141-1191
; Doc:   Spinside, The Control Manager, "The Position Routine"
;---------------------------------------------------------------------------------------------------
MoveSBar:
        MOVEA.L   contrlData(A0),A0
        MOVEA.L   (A0),A0
        LEA       rgnBBox(A0),A4                ; A4 = the present rectangle of the indicator
        ADD.W     left(A4),D3
        SWAP      D3
        ADD.W     top(A4),D3                    ; D3 = the new position
        MOVEA.L   (A3),A0
        LEA       contrlRect(A0),A0
        BSR.W     TestHV
        BEQ.S     MoveSBar.relative             ; vertical: the low word is correct
        SWAP      D3
        ; D3 = the distance of the indicator from the first arrow.
MoveSBar.relative:
        SUB.W     top(A0,D0.W),D3
        SUB.W     D2,D3                         ; the first arrow
        ; D2 = the free length: the bar less three squares.
        MOVE.W    bottom(A0,D0.W),D1
        SUB.W     top(A0,D0.W),D1
        SUB.W     D2,D1
        SUB.W     D2,D1
        SUB.W     D2,D1
        MOVE.W    D1,D2
        MOVEA.L   (A3),A0
        MOVE.W    contrlMax(A0),D1
        SUB.W     contrlMin(A0),D1
        MULU.W    D3,D1
        DIVU.W    D2,D1
        BSR.S     RoundOff
        ADD.W     contrlMin(A0),D1
        MOVE.L    A3,-(SP)
        MOVE.W    D1,-(SP)
        _SetCtlValue
        RTS

;---------------------------------------------------------------------------------------------------
; InitSBar                                                                                  $032056
;
; Makes an empty region for the indicator of a new scroll bar.
;
; Name:  Apple, ScrollBarCDEF.a:1196
; In:    A3.L  control handle
; Out:   contrlData  the region
; Uses:  D0, A0, A1
; Apple: Toolbox/ControlMgr/ScrollBarCDEF.a:1196-1200
;---------------------------------------------------------------------------------------------------
InitSBar:
        SUBQ.W    #4,SP                         ; space for the handle
        _NewRgn
        MOVEA.L   (A3),A0                       ; the record can be at a new address
        MOVE.L    (SP)+,contrlData(A0)
        RTS

;---------------------------------------------------------------------------------------------------
; DispSBar                                                                                  $032062
;
; Releases the region of the indicator before the Control Manager releases the control.
;
; Name:  Apple, ScrollBarCDEF.a:1204
; In:    A0.L  control record
; Out:   none
; Uses:  D0, A0
; Apple: Toolbox/ControlMgr/ScrollBarCDEF.a:1204-1206
;---------------------------------------------------------------------------------------------------
DispSBar:
        MOVEA.L   contrlData(A0),A0
        _DisposHandle
        RTS

;---------------------------------------------------------------------------------------------------
; RoundOff                                                                                  $03206A
;
; Rounds the quotient of a DIVU to the nearest integer. The comparison uses signed numbers. If the
; divisor is more than $8000, a remainder of $8000 or more looks negative, and the routine does not
; round up. Then the result is 1 too small: the position of the indicator, or the value.
;
; In:    D1.L  result of DIVU: the remainder in the high word, the quotient in the low word
;        D2.W  divisor
; Out:   D1.W  quotient, plus 1 if the remainder is more than half of the divisor
; Uses:  D1
; Apple: Toolbox/ControlMgr/ScrollBarCDEF.a:1211-1228
;---------------------------------------------------------------------------------------------------
RoundOff:
        MOVE.W    D0,-(SP)
        MOVE.W    D2,D0
        LSR.W     #1,D0
        SWAP      D1                            ; the remainder
        CMP.W     D0,D1
        BLE.S     RoundOff.TruncateIt           ; do not round up
        SWAP      D1
        ADDQ.W    #1,D1
RoundOff.RoundDone:
        MOVE.W    (SP)+,D0
        RTS
RoundOff.TruncateIt:
        SWAP      D1
        BRA.S     RoundOff.RoundDone

;---------------------------------------------------------------------------------------------------
; ThumbSBar                                                                                 $032082
;
; Gives the Control Manager the limits to drag the indicator. The limits are an area for the mouse,
; an area where the outline stays visible, and a direction.
;
; This is a bug: if the length of the bar is less than 3 times its width, limitRect is empty. The
; Window Manager then puts each mouse position before the start. The indicator shows at its correct
; position if the value is the minimum. If the user only clicks it there, MoveSBar sets the maximum.
;
; In:    A3.L  control handle
;        D3.L  address of a record. It starts with the point where the user pressed the button
; Out:   the same record: limitRect, slopRect and the axis
; Uses:  D0-D4, A0-A2, A4
; Apple: Toolbox/ControlMgr/ScrollBarCDEF.a:1241-1302
; Doc:   Spinside, The Control Manager, "The Thumb Routine"
;---------------------------------------------------------------------------------------------------
ThumbSBar:
        MOVEA.L   D3,A4
        MOVE.L    (A4),D3                       ; D3 = the point. The rectangle replaces it
        LEA       (A4),A2                       ; A2 = limitRect
        MOVEA.L   A2,A1
        BSR.W     GetCtlRect
        MOVEA.L   A2,A0
        BSR.W     TestHV
        ; limitRect: the bar without the arrows, but with 24 points more at each side. The user does
        ; not lose the indicator when the mouse goes a little to the side.
        MOVE.W    D2,-(SP)                      ; the width of the bar, for the end of the routine
        SWAP      D2
        MOVE.W    #-$18,D2
        MOVE.W    D0,D4                         ; D4 = the direction
        BEQ.S     ThumbSBar.vertical            ; vertical
        SWAP      D2
        BRA.S     ThumbSBar.inset
ThumbSBar.vertical:
        SWAP      D3                            ; the low word of D3 = the vertical coordinate
ThumbSBar.inset:
        MOVE.L    A2,-(SP)
        MOVE.L    D2,-(SP)
        _InsetRect
        ; slopRect: the same, but with 128 points more at each end.
        LEA       SRect(A4),A0
        MOVE.L    (A4),(A0)
        MOVE.L    botRight(A4),botRight(A0)
        MOVE.L    #-$800000,D0                  ; -128 for the vertical direction
        TST.W     D4
        BEQ.S     ThumbSBar.slop                ; vertical
        SWAP      D0
ThumbSBar.slop:
        MOVE.L    A0,-(SP)
        MOVE.L    D0,-(SP)
        _InsetRect
        ; limitRect gets its correct ends. The limits are for the mouse and not for the indicator.
        ; D3 = the distance from the start of the indicator to the mouse, and the ends move by this
        ; distance. The far end also moves back by the length of the indicator less 1.
        MOVEA.L   (A3),A0
        MOVEA.L   contrlData(A0),A0
        MOVEA.L   (A0),A0
        SUB.W     rgnBBox(A0,D4.W),D3
        ADD.W     D3,top(A2,D4.W)
        MOVE.W    (SP)+,D2
        SUBQ.W    #1,D2
        SUB.W     D2,bottom(A2,D4.W)
        ADD.W     D3,bottom(A2,D4.W)
        ; The direction becomes the axis: 0, vertical, gives vAxisOnly (2), and 2, horizontal, gives
        ; hAxisOnly (1).
        LSR.W     #1,D4
        EORI.W    #1,D4
        ADDQ.W    #1,D4
        MOVE.W    D4,TAxis(A4)
        RTS
