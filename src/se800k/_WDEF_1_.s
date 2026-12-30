; _WDEF_1_.s
; WDEF 1: windows with round corners (Toolbox/WindowMgr/RoundedWDEF.a)
; $03920A-$0395A4
;
; This resource draws the frame of a window with round corners and a black title bar. It calculates
; the regions of the window, and finds the part of the window at a point. The Window Manager calls
; it. The window record is in WMGR.s. The code ignores the messages from 3 up. It never draws a grow
; box or a zoom box.
;
; THE SIZES. At each call, WDEF1 calculates the height of the title bar from the font of the
; Window Manager port. The minimum is 19 rows. The caller selects one of 8 sizes for the corners
; with the variation code (varCode). The sizes are in the table of GetRadPoint.
;
; THE REGIONS. CalcDoc_WDEF1 calculates the 2 regions from the portRect of the window:
;
;     contRgn      The portRect in global coordinates. The 2 corners at the top are square.
;     structRgn    The title bar and the contents, with a frame of 1 point. It has no square corner.
;
; MakeRoundRegion calls _FrameRoundRect while a region is open. This makes all 4 corners round. If 2
; corners must be square, the routine adds a strip of 8 rows on that side.
;
; HOW DRAWRDOC WORKS. It draws the title bar in black on white. If the window is active, it adds the
; close box, if there is one, and then inverts the bar. If the window is not active, the title bar
; stays white and shows no close box. The Window Manager follows the mouse after a click in the
; close box. When the mouse goes into the box or out of it, a draw message with the part 4 comes.
; The code then draws a second picture with an XOR. The first call shows the box as pushed, and the
; next call removes this.
;
; FAULTS. DoTitleString, HitDoc_WDEF1, MakeRoundRegion and PlotSymbol have faults.

        DC.L      $C000039A                     ; header of a heap block: the length of the block with this header
        DC.L      $98                           ; the relative handle: position of its master pointer in the ROM zone (DoRomEntry)

;---------------------------------------------------------------------------------------------------
; _WDEF_1_                                                                                  $039212
;
; The entry of WDEF 1. The Window Manager calls it as a function with 4 arguments. WDEF1 explains
; them.
;
; FUNCTION MyWindow(varCode: INTEGER; theWindow: WindowPtr; message: INTEGER; param: LONGINT):
; LONGINT
;
; Apple: Toolbox/WindowMgr/RoundedWDEF.a:136-150
;---------------------------------------------------------------------------------------------------
_WDEF_1_:
        BRA.S     WDEF1
        DC.W      0                             ; flags
        DC.L      'WDEF'                        ; the resource type
        DC.W      1                             ; the resource ID
        DC.W      4                             ; the version

;---------------------------------------------------------------------------------------------------
; WDEF1                                                                                     $03921E
;
; The main routine of WDEF 1. It draws the windows with round corners: a black title bar and no grow
; box or zoom box. It measures the title font in the WMgrPort, and calls the routine for the
; message.
;
; The variation code selects the round corners. The routine ignores bit 0, thus the codes 0 and 1
; give the same corners.
;
; In:    $E(SP).W  variation code, 0 to 15
;        $A(SP).L  the window
;        8(SP).W  message: 0 = draw, 1 = hit test, 2 = calculate the regions. The routine ignores
;        3 and higher. It does not test for a negative message.
;        4(SP).L  parameter: a part number for draw, a point for hit test
; Out:   $10(SP).L  result, 0 if the message has none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change, but not D3-D5, A3 and A4
; Name:  Apple, RoundedWDEF.a:114
; Apple: Toolbox/WindowMgr/RoundedWDEF.a:150-274. That version also has code for color.
;---------------------------------------------------------------------------------------------------
WDEF1:
        LINK.W    A6,#-8
        MOVEM.L   D3-D5/A3-A4,-(SP)
        MOVEA.L   (A5),A0                       ; the QuickDraw globals
        MOVE.L    (A0),-(SP)                    ; keep the current port (thePort) for the end
        MOVE.L    WMgrPort,-(SP)
        _SetPort
        ; The height of the title bar is ascent + descent + 4, and the routine makes it odd. Only the
        ; source of Apple gives the cause: the text must be in the center.
        LEA       WAscent(A6),A3
        MOVE.L    A3,-(SP)
        _GetFontInfo
        MOVE.W    (A3)+,D0                      ; ascent
        ADD.W     (A3)+,D0                      ; descent
        ADDQ.W    #4,D0
        BSET      #0,D0
        MOVEQ     #19,D1                        ; the minimum height
        CMP.W     D1,D0
        BGE.S     WDEF1.setHeight
        ; A small font: put half of the missing rows above the text.
        SUB.W     D0,D1
        LSR.W     #1,D1
        ADD.W     D1,WAscent(A6)
        MOVEQ     #19,D0
WDEF1.setHeight:
        MOVE.W    D0,(A3)+                      ; WHeight
        SUBI.W    #13,D0                        ; the close box and the rows around it need 13
        LSR.W     #1,D0
        MOVE.W    D0,(A3)                       ; WBoxDelta: 3 for a title bar of 19 rows
        ; Put the arguments into registers.
        LEA       wdfArgs(A6),A0
        MOVE.L    (A0)+,D3                      ; D3 = parameter
        MOVE.W    (A0)+,D0                      ; D0 = message
        MOVEA.L   (A0)+,A3                      ; A3 = window
        MOVE.W    (A0)+,D5
        LSR.W     #1,D5                         ; ignore bit 0 of the variation code
        ASL.W     #2,D5                         ; D5 = offset of a long in the table of GetRadPoint
        CLR.L     (A0)                          ; result = 0
        CMPI.W    #3,D0
        BGE.S     WDEF1.exit                    ; nothing to do for new, dispose, grow and grow icon
        ASL.W     #2,D0                         ; each entry of the branch table has 4 bytes
        JSR       GoDocProc(PC,D0.W)
WDEF1.exit:
        _SetPort                                ; the port from the start
        MOVEM.L   (SP)+,D3-D5/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$C,SP                        ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; GoDocProc                                                                                 $03928A
;
; The branch table for the messages. Message 0 is draw.
;
; In, Out: as DrawDoc_WDEF1
; Uses:  D0-D3, A0, A1, A4, and what the grafProcs of the port change
; Name:  Apple, RoundedWDEF.a:278
; Apple: Toolbox/WindowMgr/RoundedWDEF.a:278-283
;---------------------------------------------------------------------------------------------------
GoDocProc:
        BRA.W     DrawDoc_WDEF1

;---------------------------------------------------------------------------------------------------
; RDocHitEntry                                                                              $03928E
;
; The entry of the branch table for message 1, hit test.
;
; In, Out: as HitDoc_WDEF1
; Uses:  D0-D2, D4, A0, A4
; Name:  ours
;---------------------------------------------------------------------------------------------------
RDocHitEntry:
        BRA.W     HitDoc_WDEF1

;---------------------------------------------------------------------------------------------------
; RDocCalcEntry                                                                             $039292
;
; The entry of the branch table for message 2, calculate the regions.
;
; In, Out: as CalcDoc_WDEF1
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change, but not A3
; Name:  ours
;---------------------------------------------------------------------------------------------------
RDocCalcEntry:
        BRA.W     CalcDoc_WDEF1
DoneDoc:
        RTS                                     ; also the exit of DrawDoc_WDEF1 for a window that is not visible

;---------------------------------------------------------------------------------------------------
; DrawDoc_WDEF1                                                                             $039298
;
; Draws the window frame and the title bar (message 0). If the parameter is the close box, it only
; inverts the picture in that box.
;
; For an active window, the routine draws all black on white, and then inverts the title bar.
;
; In:    D3.W  4 = invert the close box, other values = draw the frame
;        D5.W  offset in the table of GetRadPoint
;        A3  the window
;        A6  frame of WDEF1
; Out:   none. It changes TempRect.
; Uses:  D0-D3, A0, A1, A4, and what the grafProcs of the port change
; Name:  Apple, RoundedWDEF.a:364 (DrawDoc)
; Apple: Toolbox/WindowMgr/RoundedWDEF.a:364-503. That version also has code for color
;---------------------------------------------------------------------------------------------------
DrawDoc_WDEF1:
        TST.B     wVisible(A3)
        BEQ.S     DoneDoc
        CMPI.W    #wInGoAway,D3
        BEQ.W     EorGoAway_WDEF1
        ; TempRect = the top part of the window with the height of the title bar.
        LEA       TempRect,A0
        MOVEA.L   structRgn(A3),A1
        MOVEA.L   (A1),A1
        ADDQ.W    #rgnBBox,A1
        MOVE.L    (A1)+,(A0)+                   ; topLeft
        MOVE.L    (A1),(A0)                     ; botRight
        MOVE.W    top-bottom(A0),D0             ; A0 points to the field bottom: this is top
        ADD.W     WHeight(A6),D0
        MOVE.W    D0,(A0)
        ; Make a region from this rectangle, with round corners only at the top. The handle stays on
        ; the stack as the first argument of MakeRoundRegion.
        CLR.L     -(SP)
        _NewRgn
        MOVEA.L   (SP),A4                       ; A4 = the region
        PEA       TempRect
        BSR.W     GetRadPoint
        MOVE.L    D0,-(SP)
        ST        -(SP)                         ; round at the top
        CLR.W     -(SP)                         ; not round at the bottom
        BSR.W     MakeRoundRegion
        MOVE.L    A4,-(SP)
        _FrameRgn                               ; the outline of the title bar
        MOVE.L    A4,-(SP)
        MOVE.L    OneOne,-(SP)                  ; 1 pixel smaller: the outline stays
        _InsetRgn
        MOVE.L    A4,-(SP)
        _EraseRgn
        BSR.W     DoTitleString                 ; the title, black on white
        TST.B     wHilited(A3)
        BEQ.S     DrawDoc_WDEF1.DisposIt        ; not active: the title bar stays white, without a close box
        TST.B     wGoAway(A3)
        BEQ.S     DrawDoc_WDEF1.DoHilite        ; no close box
        MOVEQ     #srcCopy,D1
        LEA       GoAwaySymbol(PC),A1           ; its picture: an empty box
        BSR.S     PlotGoAway
DrawDoc_WDEF1.DoHilite:
        SUBQ.W    #1,TempRect+bottom            ; the last row is the line between the title bar and the contents
        PEA       TempRect
        _InverRect                              ; now the title bar is black, with a white title and close box
DrawDoc_WDEF1.DisposIt:
        MOVE.L    A4,-(SP)
        _DisposRgn
        MOVE.L    structRgn(A3),-(SP)
        _FrameRgn                               ; the outline of the full window. It also repairs the outline after the inversion
        RTS

;---------------------------------------------------------------------------------------------------
; BuildTBarRect                                                                             $039316
;
; Calculates the rectangle of the title bar of a window of WDEF 1, from the bounding box of its
; structure region.
;
; In:    A3  the window
;        WHeight(A6).W  height of the title bar
; Out:   TempRect  the rectangle. Its right edge is 1 less than that of the window.
;        A0  the address of TempRect
; Uses:  D0, A0, A1
; Apple: Toolbox/WindowMgr/RoundedWDEF.a:508-522
;---------------------------------------------------------------------------------------------------
BuildTBarRect:
        LEA       TempRect,A0
        MOVEA.L   structRgn(A3),A1
        MOVEA.L   (A1),A1
        ADDQ.W    #rgnBBox,A1
        MOVE.L    (A1)+,(A0)
        MOVE.L    (A1),botRight(A0)
        MOVE.W    (A0),D0
        ADD.W     WHeight(A6),D0
        MOVE.W    D0,bottom(A0)
        SUBQ.W    #1,right(A0)
        RTS
EorGoAway_WDEF1:
        ; DrawDoc_WDEF1 continues here to invert the close box. The second picture has only the
        ; pixels that change.
        ; An XOR with it draws the hit close box, and one more XOR removes it.
        BSR.S     BuildTBarRect
        LEA       GoAwaySymbol(PC),A1
        ADDA.W    #$20,A1                       ; the second picture: 32 bytes after the first
        MOVEQ     #srcXor,D1

;---------------------------------------------------------------------------------------------------
; PlotGoAway                                                                                $039344
;
; Draws a picture of 16 by 16 pixels in the position of the close box. EorGoAway_WDEF1 also continues
; into it.
;
; In:    D1.W  transfer mode for CopyBits
;        A1  the picture
;        A3  the window
;        TempRect  the rectangle of the title bar
;        WBoxDelta(A6).W  position of the close box below the top
; Out:   TempRect  the rectangle of the title bar again
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/WindowMgr/RoundedWDEF.a:534-549
;---------------------------------------------------------------------------------------------------
PlotGoAway:
        LEA       TempRect,A0
        MOVE.W    WBoxDelta(A6),D0
        ADD.W     D0,(A0)
        SUBQ.W    #1,(A0)                       ; the first 2 rows of the picture are empty
        ADDQ.W    #8,left(A0)                   ; 8 pixels from the left edge
        MOVE.L    (A0)+,(A0)                    ; botRight = topLeft
        MOVEQ     #16,D0                        ; height and width of the picture
        ADD.W     D0,(A0)+                      ; bottom
        ADD.W     D0,(A0)                       ; right
        MOVE.W    D1,D0                         ; PlotSymbol takes the mode in D0
        MOVE.L    #$00100010,D1                 ; not used: PlotSymbol writes this size itself
        BSR.S     PlotSymbol
        BSR.S     BuildTBarRect
        RTS

;---------------------------------------------------------------------------------------------------
; PlotSymbol                                                                                $03936A
;
; Copies a picture of 16 by 16 pixels to TempRect in the current port.
;
; In:    D0.W  transfer mode for CopyBits
;        A1  the picture: 16 words
;        TempRect  the destination
;        (A5).L  address of the QuickDraw globals
; Out:   none. It writes a BitMap to IconBitmap.
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/WindowMgr/RoundedWDEF.a:555-576
;---------------------------------------------------------------------------------------------------
PlotSymbol:
        LEA       IconBitmap,A0
        MOVE.L    A1,(A0)                       ; baseAddr
        MOVE.W    #2,rowBytes(A0)               ; each row has 2 bytes
        MOVE.L    #$00100010,bounds+botRight(A0) ; the code does not write topLeft. The other users of IconBitmap write 0 there, but the start of the machine fills it with -1
        MOVE.L    A0,-(SP)                      ; the source BitMap
        MOVEA.L   (A5),A1
        MOVEA.L   (A1),A1                       ; thePort
        PEA       portBits(A1)                  ; the destination BitMap
        PEA       bounds(A0)                    ; all of the source
        PEA       TempRect
        MOVE.W    D0,-(SP)
        CLR.L     -(SP)                         ; no mask region
        _CopyBits
        RTS

;---------------------------------------------------------------------------------------------------
; DoTitleString                                                                             $039398
;
; Draws the window title in the center of the title bar. If the window has a close box, the title
; starts a minimum of 28 pixels from the left edge.
;
; There is a bug here. The routine gives DrawString a pointer into the title block, without a lock.
; If the Memory Manager purged the font after GetFontInfo in WDEF1, the trap loads it again. Then
; the title can move. WDEF 0 has the same bug: see $0398B6. Apple added _HLock here after this ROM,
; and called this an old bug.
;
; In:    A3  the window
;        WAscent(A6).W  ascent of the font
;        WHeight(A6).W  height of the title bar
; Out:   TempRect  the rectangle of the title bar
; Uses:  D0, D1, D3, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/WindowMgr/RoundedWDEF.a:580-635. Its line 102 has the remark about the bug.
;---------------------------------------------------------------------------------------------------
DoTitleString:
        BSR.W     BuildTBarRect
        MOVE.W    TempRect+right,D3
        SUB.W     TempRect+left,D3
        SUB.W     wTitleWidth(A3),D3
        ASR.W     #1,D3                         ; D3 = free space at each side. It is negative if the title is too long
        TST.B     wGoAway(A3)
        BEQ.S     DoTitleString.position        ; no close box: no minimum
        TST.W     D3
        BMI.S     DoTitleString.minimum
        CMPI.W    #28,D3                        ; a minimum of 28 pixels, for the close box
        BGT.S     DoTitleString.position
DoTitleString.minimum:
        MOVEQ     #28,D3
DoTitleString.position:
        ADD.W     TempRect+left,D3
        MOVE.W    D3,-(SP)                      ; the horizontal position for MoveTo
        MOVE.W    TempRect,D0
        ADD.W     WAscent(A6),D0                ; the baseline
        ADDQ.W    #2,D0
        MOVE.W    D0,-(SP)
        _MoveTo
        MOVEA.L   wTitleHandle(A3),A0
        MOVE.L    (A0),-(SP)                    ; the title string, not locked
        _DrawString
        RTS

;---------------------------------------------------------------------------------------------------
; GetRadPoint                                                                               $0393DA
;
; Gets the size of the corner oval from a table.
;
; In:    D5.W  offset in the table of GetRadPoint
; Out:   D0.L  height and width of the oval
; Uses:  D0
; Name:  Apple, RoundedWDEF.a:641
; Apple: Toolbox/WindowMgr/RoundedWDEF.a:641-653
;---------------------------------------------------------------------------------------------------
GetRadPoint:
        MOVE.L    GetRadPoint.radiusTable(PC,D5.W),D0
        RTS
GetRadPoint.radiusTable:
        DC.W      16,16                         ; variation codes 0 and 1: rDocProc
        DC.W      4,4                           ; 2 and 3
        DC.W      6,6                           ; 4 and 5
        DC.W      8,8                           ; 6 and 7
        DC.W      10,10                         ; 8 and 9
        DC.W      12,12                         ; 10 and 11
        DC.W      20,20                         ; 12 and 13
        DC.W      24,24                         ; 14 and 15

;---------------------------------------------------------------------------------------------------
; MakeRoundRegion                                                                           $039400
;
; Makes a region from a rectangle. The corners at the top, at the bottom, or at both are round.
;
; FrameRoundRect makes all 4 corners round. If 2 of them must be square, the routine adds a strip of
; 8 rows at that side. If the rectangle has fewer than 8 rows, the strip goes past its other side.
;
; PROCEDURE MakeRoundRegion(theRgn: RgnHandle; theRect: Rect; corner: Point; topRound, botRound:
; BOOLEAN)
;
; In:    $10(SP).L  handle of the region
;        $C(SP).L  pointer to the rectangle
;        8(SP).L  height and width of the corner oval, 0 = square corners
;        6(SP).W  not 0: round at the top
;        4(SP).W  not 0: round at the bottom
; Out:   the region. The routine removes the arguments.
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change, but not A3. It can change
;        ToolScratch.
; Apple: Toolbox/WindowMgr/RoundedWDEF.a:659-746
;---------------------------------------------------------------------------------------------------
MakeRoundRegion:
        LINK.W    A6,#0
        MOVE.L    A3,-(SP)
        TST.L     rrBotRound(A6)                ; tests topRound and botRound at the same time
        BEQ.S     MakeRoundRegion.PlainRect     ; no round corners: a rectangle is sufficient
        TST.L     rrCorner(A6)
        BNE.S     MakeRoundRegion.ComplexRect
MakeRoundRegion.PlainRect:
        MOVE.L    rrRgn(A6),-(SP)
        MOVE.L    rrRect(A6),-(SP)
        _RectRgn
        BRA.S     MakeRoundRegion.MMRDone
        ; Record the outline of the rectangle as a region. The pen is off, thus the screen does not
        ; change.
MakeRoundRegion.ComplexRect:
        _HidePen
        _OpenRgn
        MOVE.L    rrRect(A6),-(SP)
        MOVE.L    rrCorner(A6),-(SP)
        _FrameRoundRect
        MOVE.L    rrRgn(A6),-(SP)
        _CloseRgn
        _ShowPen
        ; Make the strip that covers the corners that must be square. The strip has 8 rows, but the
        ; ovals 20 and 24 (the codes 12 to 15) have a curve of 10 and 12 rows. The effect is small.
        ; For the oval 24 in the contents, the strip does not include 1 pixel at each side, in the
        ; first row after it. In a title bar of 19 rows, it covers all pixels. For the oval 20, it
        ; covers all pixels.
        MOVEA.L   rrRect(A6),A0
        TST.W     rrBotRound(A6)
        BNE.S     MakeRoundRegion.CheckTRound   ; round at the bottom: look at the top
        MOVE.W    bottom(A0),D1
        MOVE.W    D1,D0
        SUBQ.W    #8,D0                         ; the strip is the last 8 rows
        BRA.S     MakeRoundRegion.SquareIt
MakeRoundRegion.CheckTRound:
        TST.W     rrTopRound(A6)
        BNE.S     MakeRoundRegion.MMRDone       ; round at the two sides: no strip
        MOVE.W    (A0),D0
        MOVE.W    D0,D1
        ADDQ.W    #8,D1                         ; the strip is the first 8 rows
MakeRoundRegion.SquareIt:
        LEA       ToolScratch,A1
        MOVE.W    D0,(A1)+                      ; top
        MOVE.W    left(A0),(A1)+
        MOVE.W    D1,(A1)+                      ; bottom
        MOVE.W    right(A0),(A1)
        CLR.L     -(SP)
        _NewRgn
        MOVEA.L   (SP),A3                       ; A3 = region for the strip. Its handle stays on the stack as an argument
        PEA       ToolScratch
        _RectRgn
        ; Add the strip to the region.
        MOVE.L    rrRgn(A6),-(SP)
        MOVE.L    A3,-(SP)
        MOVE.L    rrRgn(A6),-(SP)               ; the result
        _UnionRgn
        MOVE.L    A3,-(SP)
        _DisposRgn
MakeRoundRegion.MMRDone:
        MOVEA.L   (SP)+,A3
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$10,SP                       ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; HitDoc_WDEF1                                                                              $03948C
;
; Finds the part of the window at a point (message 1). The result is the contents, the title bar or
; the close box.
;
; The test for the close box is 1 row too low. The rows below are for a title bar of 19 rows, and
; count up from the contents. The picture has the rows 5 to 15, and the test accepts the rows 4 to
; 14.
;
; At the 2 round corners at the bottom, some points of the frame are in the rectangle of the
; contents, but not in their region. For these points the result is the title bar.
;
; In:    D3.L  the point in global coordinates
;        A3  the window
;        A6  frame of WDEF1
; Out:   WResult(A6).L  1 = in the contents, 2 = in the title bar, 4 = in the close box. It stays 0
;        if the point is in none of them.
; Uses:  D0-D2, D4, A0, A4
; Name:  Apple, RoundedWDEF.a:751 (HitDoc)
; Apple: Toolbox/WindowMgr/RoundedWDEF.a:751-830
;---------------------------------------------------------------------------------------------------
HitDoc_WDEF1:
        MOVEQ     #$10,D4                       ; not used
        CLR.W     -(SP)
        MOVE.L    D3,-(SP)
        MOVE.L    contRgn(A3),-(SP)
        _PtInRgn
        TST.B     (SP)+
        BEQ.S     HitDoc_WDEF1.NotInContent
        MOVEQ     #wInContent,D0
        BRA.S     HitDoc_WDEF1.DoneHitDoc
HitDoc_WDEF1.NotInContent:
        CLR.W     -(SP)
        MOVE.L    D3,-(SP)
        MOVE.L    structRgn(A3),-(SP)
        _PtInRgn
        TST.B     (SP)+
        BEQ.S     HitDoc_WDEF1.DoneHit1         ; not in the window: no part
        ; Is the point in the title bar? Move the top of the rectangle in the content region up, and
        ; test the point. Then put the correct top back.
        ; The code changes the region data for this time.
        CLR.W     -(SP)
        MOVE.L    D3,-(SP)
        MOVEA.L   contRgn(A3),A4
        MOVEA.L   (A4),A4
        ADDQ.W    #rgnBBox,A4
        MOVE.W    WHeight(A6),D0
        SUB.W     D0,(A4)                       ; top
        MOVE.L    A4,-(SP)
        _PtInRect
        MOVE.W    WHeight(A6),D0
        ADD.W     D0,(A4)                       ; the correct top again
        TST.B     (SP)+
        BEQ.S     HitDoc_WDEF1.DoneHit1         ; on the frame, but not at a round corner: no part
        TST.B     wGoAway(A3)
        BEQ.S     HitDoc_WDEF1.ItsInDrag
        TST.B     wHilited(A3)
        BEQ.S     HitDoc_WDEF1.ItsInDrag        ; the close box operates only in the active window
        ; Horizontal: the box has the columns 8 to 18 from the left edge of the contents.
        MOVE.W    D3,D0
        ADD.W     portBits+bounds+left(A3),D0   ; global to local
        SUB.W     portRect+left(A3),D0          ; relative to the left edge, also after SetOrigin
        CMPI.W    #18,D0
        BGT.S     HitDoc_WDEF1.ItsInDrag        ; too far right
        SUBQ.W    #8,D0
        BMI.S     HitDoc_WDEF1.ItsInDrag        ; too far left
        ; Vertical: 0 is the top of the contents, and the title bar has negative values.
        MOVE.L    D3,D0
        SWAP      D0                            ; the vertical part
        ADD.W     portBits+bounds+top(A3),D0
        SUB.W     portRect+top(A3),D0
        ADD.W     WBoxDelta(A6),D0
        BPL.S     HitDoc_WDEF1.ItsInDrag        ; below the box
        ADDI.W    #11,D0                        ; the box has 11 rows
        BMI.S     HitDoc_WDEF1.ItsInDrag        ; above the box
        MOVEQ     #wInGoAway,D0
        BRA.S     HitDoc_WDEF1.DoneHitDoc
HitDoc_WDEF1.ItsInDrag:
        MOVEQ     #wInDrag,D0
HitDoc_WDEF1.DoneHitDoc:
        MOVE.L    D0,WResult(A6)
HitDoc_WDEF1.DoneHit1:
        RTS

;---------------------------------------------------------------------------------------------------
; CalcDoc_WDEF1                                                                             $039512
;
; Calculates the content region and the structure region of the window from its portRect (message
; 2). The contents have round corners only at the bottom. The full window has 4 round corners.
;
; In:    D5.W  offset in the table of GetRadPoint
;        A3  the window
;        A6  frame of WDEF1
; Out:   the regions in contRgn and structRgn
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change, but not A3. It changes TempRect.
; Name:  Apple, RoundedWDEF.a:836 (CalcDoc)
; Apple: Toolbox/WindowMgr/RoundedWDEF.a:836-869
;---------------------------------------------------------------------------------------------------
CalcDoc_WDEF1:
        LEA       TempRect,A0
        MOVE.L    A0,-(SP)                      ; the rectangle for _OffsetRect
        MOVE.L    portRect+topLeft(A3),(A0)+
        MOVE.L    portRect+botRight(A3),(A0)
        ; Local to global: subtract the topLeft of the bounds of the port.
        MOVE.L    portBits+bounds(A3),-(SP)
        NEG.W     2(SP)
        NEG.W     (SP)
        _OffsetRect
        MOVEA.L   contRgn(A3),A0
        CLR.W     D1                            ; square at the top
        BSR.S     GoMakeRgn
        PEA       TempRect
        MOVE.L    MinusOne,-(SP)                ; 1 pixel larger on each side, for the frame
        _InsetRect
        MOVE.W    WHeight(A6),D0
        SUBQ.W    #1,D0                         ; the frame includes 1 of these rows
        SUB.W     D0,TempRect                   ; add the title bar
        MOVEQ     #1,D1                         ; round at the top
        MOVEA.L   structRgn(A3),A0

;---------------------------------------------------------------------------------------------------
; GoMakeRgn                                                                                 $03954E
;
; Makes a region from TempRect, with round corners at the bottom. CalcDoc_WDEF1 calls it for the
; contents, and then continues into it for the full window.
;
; In:    D1.W  not 0: round corners also at the top
;        D5.W  offset in the table of GetRadPoint
;        A0  handle of the region
;        TempRect  the rectangle
; Out:   the region
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change, but not A3
; Apple: Toolbox/WindowMgr/RoundedWDEF.a:871-882
;---------------------------------------------------------------------------------------------------
GoMakeRgn:
        MOVE.L    A0,-(SP)
        PEA       TempRect
        BSR.W     GetRadPoint
        MOVE.L    D0,-(SP)
        MOVE.W    D1,-(SP)
        ST        -(SP)                         ; round at the bottom
        BSR.W     MakeRoundRegion
        RTS
GoAwaySymbol:
; The close box of WDEF 1. PlotGoAway puts column 0 at 7 pixels from the left edge of the contents.
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $7FF0                         ; .###########....
        DC.W      $4010                         ; .#.........#....
        DC.W      $4010                         ; .#.........#....
        DC.W      $4010                         ; .#.........#....
        DC.W      $4010                         ; .#.........#....
        DC.W      $4010                         ; .#.........#....
        DC.W      $4010                         ; .#.........#....
        DC.W      $4010                         ; .#.........#....
        DC.W      $4010                         ; .#.........#....
        DC.W      $4010                         ; .#.........#....
        DC.W      $7FF0                         ; .###########....
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
; The pixels that change when the user holds the button down on the close box. EorGoAway_WDEF1 draws
; them with an XOR.
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $7FF0                         ; .###########....
        DC.W      $4210                         ; .#....#....#....
        DC.W      $5250                         ; .#.#..#..#.#....
        DC.W      $4A90                         ; .#..#.#.#..#....
        DC.W      $4010                         ; .#.........#....
        DC.W      $5DD0                         ; .#.###.###.#....
        DC.W      $4010                         ; .#.........#....
        DC.W      $4A90                         ; .#..#.#.#..#....
        DC.W      $5250                         ; .#.#..#..#.#....
        DC.W      $4210                         ; .#....#....#....
        DC.W      $7FF0                         ; .###########....
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
