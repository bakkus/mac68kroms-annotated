; _WDEF_0_.s
; WDEF 0: standard windows
; $0395A4-$039C40
;
; This resource draws the frames of the standard windows. It calculates the regions of a window, and
; finds the part of the window at a point. The Window Manager calls it. The window record and the
; use of the 2 regions are in WMGR.s. The windows with round corners are in _WDEF_1_.s.
;
; MESSAGES. WDEFStart gets a message from 0 to 6 and calls its routine from the table .GoDocProc. It
; makes the Window Manager port the current port. Only DrawGIcon draws in the port of the window.
; The routines get their arguments in registers:
;
;     D3   the parameter: a part to draw, a point, or a pointer to a rectangle
;     D5   the type of the frame, bits 0 and 1 of the variation code
;     D6   the full variation code. Bit 2 = no grow box, bit 3 = zoom box
;     D7   the height of the title bar, from the title font. It is odd, and 19 or more
;     A3   the window
;     A6   the frame, with the result, the work region TempRgn and the position of the boxes
;
; TYPES. CalcDoc makes contRgn from the portRect of the window. Then it adds these parts to make
; structRgn. Only type 0 has a title bar:
;
;     0   document window: a frame of 1 pixel, the title bar, and a shadow of 1 pixel
;     1   dialog box with a double frame, 8 pixels at each side
;     2   dialog box with a frame of 1 pixel
;     3   dialog box with a frame of 1 pixel and a shadow of 2 pixels
;
; DrawDoc gets the frame and the title bar from structRgn, and not from the portRect.
;
; THE BOXES. The title bar shows its lines, and the boxes that the window has, only if the window is
; active. Each box is a picture of 16 by 16 pixels. A second picture has only the pixels that change
; while the user holds the button down on the box. If the parameter of the draw message is 4 or
; more, DrawDoc draws only this second picture, with an XOR. The same message again removes it.
; DrawDoc does not draw the grow box. A program calls _DrawGrowIcon for that, which sends message 6.
;
; THE ZOOM BOX. InitDoc makes a block of 2 rectangles for it, and wDataHandle has the handle. The
; first rectangle is the size that the user selected. The second is the size for the full screen.
; CalcDoc calls IsItSmall, which compares the window with the second rectangle. If the window is not
; near it, the current size goes into the first rectangle. HitDoc uses the same test. Its result is
; 5 for a window with the full size, and 6 for the other windows.
;
; FAULTS. DoTitleString_WDEF0 and HitDoc have faults.

        DC.L      $C000069C                     ; header of a heap block: the length of the block with this header
        DC.L      $9C                           ; the relative handle: position of its master pointer in the ROM zone (DoRomEntry)

;---------------------------------------------------------------------------------------------------
; _WDEF_0_                                                                                  $0395AC
;
; The entry of WDEF 0. The Window Manager calls it as a function with 4 arguments. WDEFStart
; explains them.
;
; FUNCTION MyWindow(varCode: INTEGER; theWindow: WindowPtr; message: INTEGER; param: LONGINT):
; LONGINT
;
; Apple: Toolbox/WindowMgr/StandardWDEF.a:333-397
;---------------------------------------------------------------------------------------------------
_WDEF_0_:
        BRA.S     WDEFStart
        DC.W      0                             ; flags
        DC.L      'WDEF'                        ; the resource type
        DC.W      0                             ; the resource ID
        DC.W      5                             ; the version

;---------------------------------------------------------------------------------------------------
; WDEFStart                                                                                 $0395B8
;
; The main routine of WDEF 0. It draws the document windows and the dialog boxes. It measures the
; title font in the WMgrPort, makes a temporary region, and calls the routine for the message.
;
; Bits 0 and 1 of the variation code select the frame: 0 = document window, 1 = dialog box with a
; double frame, 2 = box with a thin frame, 3 = box with a shadow. Bit 2 removes the grow box and bit
; 3 adds the zoom box.
;
; In:    $E(SP).W  variation code
;        $A(SP).L  the window
;        8(SP).W  message, 0 to 6: the order is in the table .GoDocProc. The routine does not examine
;        the range.
;        4(SP).L  parameter: a part number for draw, a point for hit test, a pointer to a Rect for
;        grow
; Out:   $10(SP).L  result, 0 if the message has none
; Uses:  D0-D2, A0, and what the grafProcs of the ports change
; Name:  Apple, StandardWDEF.a:401
; Apple: Toolbox/WindowMgr/StandardWDEF.a:401-602. That version also has code for color.
;---------------------------------------------------------------------------------------------------
WDEFStart:
        LINK.W    A6,#-$C
        MOVEM.L   D3-D7/A1-A4,-(SP)
        MOVEA.L   (A5),A0                       ; the QuickDraw globals
        MOVE.L    (A0),-(SP)                    ; keep the current port (thePort) for the end
        MOVE.L    WMgrPort,-(SP)
        _SetPort
        ; The height of the title bar is ascent + descent + 4, and it is odd. Apple's source gives
        ; the reason: symmetry (StandardWDEF.a:514).
        LEA       WAscent(A6),A3
        MOVE.L    A3,-(SP)
        _GetFontInfo
        MOVE.W    (A3)+,D7                      ; ascent
        ADD.W     (A3)+,D7                      ; descent
        ADDQ.W    #4,D7
        BSET      #0,D7
        MOVEQ     #19,D1                        ; the minimum height
        CMP.W     D1,D7
        BGE.S     WDEFStart.setHeight
        ; A small font: put half of the missing rows above the text.
        SUB.W     D7,D1
        LSR.W     #1,D1
        ADD.W     D1,WAscent(A6)
        MOVEQ     #19,D7
WDEFStart.setHeight:
        MOVE.W    D7,(A3)+                      ; WHeight. The other routines use D7
        MOVE.W    D7,D0
        SUBI.W    #13,D0                        ; the box has 11 rows, the frame 2
        LSR.W     #1,D0
        MOVE.W    D0,(A3)                       ; WBoxDelta: 3 for a title bar of 19 rows
        CLR.L     -(SP)
        _NewRgn
        MOVE.L    (SP)+,TempRgn(A6)
        ; Put the arguments into registers.
        LEA       wdfArgs(A6),A0
        MOVE.L    (A0)+,D3                      ; D3 = parameter
        MOVE.W    (A0)+,D0                      ; D0 = message
        MOVEA.L   (A0)+,A3                      ; A3 = window
        MOVE.W    (A0)+,D5
        MOVE.W    D5,D6                         ; D6 = the full variation code
        ANDI.W    #3,D5                         ; D5 = the type of the frame
        CLR.L     (A0)                          ; result = 0
        ; Get the routine from the table. Each entry is an offset from the start of the table.
        ADD.W     D0,D0
        LEA       WDEFStart.GoDocProc(PC),A0
        ADDA.W    WDEFStart.GoDocProc(PC,D0.W),A0
        JSR       (A0)
        MOVE.L    TempRgn(A6),-(SP)
        _DisposRgn
        _SetPort                                ; the port from the start
        MOVEM.L   (SP)+,D3-D7/A1-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$C,SP                        ; remove the arguments
        JMP       (A0)
WDEFStart.GoDocProc:
        DC.W      DrawDoc-WDEFStart.GoDocProc   ; 0  draw the frame
        DC.W      HitDoc-WDEFStart.GoDocProc    ; 1  find the part at a point
        DC.W      CalcDoc-WDEFStart.GoDocProc   ; 2  calculate the regions
        DC.W      InitDoc-WDEFStart.GoDocProc   ; 3  new window
        DC.W      DisposeDoc-WDEFStart.GoDocProc ; 4  the window goes away
        DC.W      GrowDoc-WDEFStart.GoDocProc   ; 5  draw the outline for a new size
        DC.W      DrawGIcon-WDEFStart.GoDocProc ; 6  draw the grow box

;---------------------------------------------------------------------------------------------------
; InitDoc                                                                                   $039644
;
; Prepares a new window that has a zoom box (message 3). It makes a block with 2 rectangles in
; global coordinates. The first is the size that the user selected. The second is the screen
; without the menu bar and the title bar of the window, less 3 pixels at each side.
;
; The window gets no zoom box if there is no memory, or if the ROM is the old one of 64K.
;
; In:    D6.W  varCode
;        D7.W  height of the title bar
;        A3  the window
;        (A5).L  address of the QuickDraw globals
; Out:   wZoom(A3).B  1 = the window has a zoom box
;        wDataHandle(A3).L  handle of the block
; Uses:  D0, D1, A0, A1, A4
; Name:  Apple, StandardWDEF.a:613
; Apple: Toolbox/WindowMgr/StandardWDEF.a:613-666 (there each window gets the block)
;---------------------------------------------------------------------------------------------------
InitDoc:
        BTST      #docZoomBit,D6
        BEQ.S     GetRectDone                   ; the window must not have one
        CLR.B     wZoom(A3)
        TST.W     ROM85
        BMI.S     GetRectDone                   ; a ROM of 64K
        MOVEQ     #16,D0                        ; 2 rectangles
        _NewHandleClear                         ; D0 = error
        BNE.S     GetRectDone
        ADDQ.B    #1,wZoom(A3)
        MOVE.L    A0,wDataHandle(A3)
        MOVEA.L   (A0),A4
        ; The other rectangle: the screen, 3 pixels smaller at each side.
        ADDQ.W    #8,A4
        MOVEA.L   (A5),A1                       ; the QuickDraw globals
        MOVE.L    screenBits+bounds+topLeft(A1),(A4)+
        MOVE.L    screenBits+bounds+botRight(A1),(A4)+
        MOVEQ     #3,D0
        SUB.W     D0,-(A4)                      ; right
        SUB.W     D0,-(A4)                      ; bottom
        ADD.W     D0,-(A4)                      ; left
        ADD.W     D0,-(A4)                      ; top
        ; The code adds the height of the title bar 2 times: for the menu bar and for the title bar.
        ; It does not use MBarHeight.
        ADD.W     D7,(A4)
        ADD.W     D7,(A4)
        MOVEA.L   (A0),A4                       ; the first rectangle: the current size of the window

;---------------------------------------------------------------------------------------------------
; GetRect_WDEF0                                                                             $039680
;
; Gets the contents rectangle of the window in global coordinates. InitDoc continues into it.
;
; In:    A3  the window
;        A4  address for the rectangle
; Out:   (A4)  the rectangle
; Uses:  D0, D1, A0, A1
; Name:  Apple, StandardWDEF.a:2077 (GetRect)
; Apple: Toolbox/WindowMgr/StandardWDEF.a:2077-2090
;---------------------------------------------------------------------------------------------------
GetRect_WDEF0:
        MOVE.L    A4,-(SP)
        MOVE.L    portRect+topLeft(A3),(A4)
        MOVE.L    portRect+botRight(A3),botRight(A4)
        ; Local to global: subtract the topLeft of the bounds of the port.
        MOVE.L    portBits+bounds(A3),-(SP)
        NEG.W     (SP)
        NEG.W     2(SP)
        _OffsetRect
GetRectDone:
        RTS

;---------------------------------------------------------------------------------------------------
; IsItSmall                                                                                 $03969A
;
; Finds if the window has the full-screen size at this time. If not, the routine keeps the current
; size as the size that the user selected.
;
; A window has the full-screen size if topLeft and botRight are near their positions: at most 7
; pixels above or to the left, at most 6 below or to the right. Thus a small move by the user does
; not count.
;
; In:    A3  the window. It must have a zoom box.
; Out:   condition codes  EQ = full-screen size, NE = not
;        the first rectangle in wDataHandle, if NE
; Uses:  D0, D1, A0-A2, A4
; Name:  Apple, StandardWDEF.a:2026
; Apple: Toolbox/WindowMgr/StandardWDEF.a:2026-2049
;---------------------------------------------------------------------------------------------------
IsItSmall:
        SUBQ.W    #8,SP                         ; space for a rectangle
        MOVEA.L   SP,A4
        BSR.S     GetRect_WDEF0                 ; the current size
        MOVEA.L   wDataHandle(A3),A0
        MOVEA.L   (A0),A2
        ADDQ.W    #stdState,A2                  ; A2 = the full-screen rectangle
        BSR.S     ChkPoint                      ; topLeft
        BNE.S     IsItSmall.isSmall
        BSR.S     ChkPoint                      ; botRight
        BEQ.S     IsItSmall.NotSmall
IsItSmall.isSmall:
        MOVEA.L   wDataHandle(A3),A0
        MOVEA.L   (A0),A4
        BSR.S     GetRect_WDEF0                 ; keep the current size
        MOVEQ     #1,D0                         ; NE
        ; The exit. An ADDQ to an address register does not change the condition codes.
IsItSmall.NotSmall:
        ADDQ.W    #8,SP
        RTS

;---------------------------------------------------------------------------------------------------
; ChkPoint                                                                                  $0396BE
;
; Finds if 2 points are near. It makes a rectangle around the point at A2, 7 pixels to each side,
; and tests the point at A4. IsItSmall calls it 2 times, thus the routine moves A2 and A4 to the
; next points.
;
; In:    A2  address of the first point, the center
;        A4  address of the second point
; Out:   condition codes  EQ = near, NE = not
;        A2, A4  4 more than before
; Uses:  D0, D1, A0-A2, A4
; Name:  Apple, StandardWDEF.a:2053
; Apple: Toolbox/WindowMgr/StandardWDEF.a:2053-2073
;---------------------------------------------------------------------------------------------------
ChkPoint:
        MOVE.L    (A2),-(SP)                    ; botRight = the point
        MOVE.L    (A2)+,-(SP)                   ; topLeft = the same point
        MOVE.L    SP,-(SP)                      ; the address of this rectangle
        MOVE.L    #$FFF9FFF9,-(SP)              ; (-7,-7): 7 pixels larger at each side
        _InsetRect
        CLR.W     -(SP)
        MOVE.L    (A4)+,-(SP)
        PEA       6(SP)                         ; the rectangle is after the 6 bytes of the other arguments
        _PtInRect
        SUBQ.B    #1,(SP)                       ; TRUE (1) becomes 0, FALSE (0) becomes $FF
        MOVE.B    (SP)+,D0                      ; this sets the condition codes
        ADDQ.W    #8,SP                         ; remove the rectangle
        RTS

;---------------------------------------------------------------------------------------------------
; DocHasZoom                                                                                $0396DE
;
; Finds if the window has a zoom box: the variation code asks for it, and InitDoc made the block.
;
; In:    D6.W  varCode
;        A3  the window
; Out:   condition codes  NE = zoom box, EQ = none
; Uses:  none
; Name:  ours. Apple has this test at IsThereZoom in a different routine (StandardWDEF.a:424)
;---------------------------------------------------------------------------------------------------
DocHasZoom:
        BTST      #docZoomBit,D6
        BEQ.S     DocHasZoom.exit
        TST.B     wZoom(A3)
DocHasZoom.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; DisposeDoc                                                                                $0396EA
;
; Releases the block with the 2 rectangles of the zoom box (message 4).
;
; In:    D6.W  varCode
;        A3  the window
; Out:   none
; Uses:  D0, A0
; Name:  Apple, StandardWDEF.a:674
; Apple: Toolbox/WindowMgr/StandardWDEF.a:674-681 (there without the test for a zoom box)
;---------------------------------------------------------------------------------------------------
DisposeDoc:
        BSR.S     DocHasZoom
        BEQ.S     DisposeDoc.DisposeDone        ; there is no block
        MOVEA.L   wDataHandle(A3),A0
        _DisposHandle
DisposeDoc.DisposeDone:
        RTS

;---------------------------------------------------------------------------------------------------
; DrawDoc                                                                                   $0396F6
;
; Draws the window frame, its shadow, and the title bar of a document window (message 0). If the
; parameter is the close box or the zoom box, it only inverts the picture in that box.
;
; The title bar of an active window has 6 black lines. The routine first draws the title, and then
; the lines to the left and to the right of it. Apple's source gives the reason: the title must not
; flicker (StandardWDEF.a:927).
;
; In:    D3.W  4 = invert the close box, more than 4 = invert the zoom box, less = draw the frame
;        D5.W  type of the frame: 0 = document, 1 to 3 = dialog boxes
;        D6.W  varCode
;        D7.W  height of the title bar
;        A3  the window
;        A6  frame of WDEFStart
;        (A5).L  address of the QuickDraw globals
; Out:   none. It changes TempRect.
; Uses:  D0-D4, A0, A1, A4, and what the grafProcs of the port change
; Name:  Apple, StandardWDEF.a:691
; Apple: Toolbox/WindowMgr/StandardWDEF.a:691-1168 (there with _DeviceLoop, also in color)
;---------------------------------------------------------------------------------------------------
DrawDoc:
        TST.B     wVisible(A3)
        BEQ.W     DrawDoc.exitDrawDoc
        CMPI.W    #wInGoAway,D3
        BGE.W     EORStuff
        _PenNormal
        TST.W     D5
        BNE.W     DocDialogFrame                ; a dialog box has no title bar
        ; The title bar: an outline with white in it.
        BSR.W     BuildTBarRect_WDEF0
        PEA       TempRect
        MOVE.L    (SP),-(SP)                    ; 3 copies of the address, for 3 traps
        MOVE.L    (SP),-(SP)
        _FrameRect
        MOVE.L    OneOne,-(SP)
        _InsetRect
        _EraseRect
        BSR.W     DoTitleString_WDEF0           ; the title. D3 and D4 = the left and right end of the space for it
        TST.B     wHilited(A3)
        BEQ.W     DrawDoc.frame
        ; The lines. The pattern starts at the corner of the lines, because patAlign moves it
        ; there.
        PEA       TempRect
        MOVE.W    #1,-(SP)
        MOVE.W    WBoxDelta(A6),-(SP)           ; 11 rows for a title bar of 19
        _InsetRect
        MOVE.W    TempRect+right,-(SP)          ; keep the right edge
        MOVE.W    D3,TempRect+right             ; the lines to the left of the title
        MOVE.L    TempRect,D0
        ANDI.L    #$00070007,D0                 ; a pattern has 8 by 8 pixels
        MOVEA.L   (A5),A4
        MOVE.L    D0,patAlign(A4)
        PEA       TempRect
        PEA       DrawDoc.lines(PC)
        _FillRect
        ; At the right side, a window with a zoom box needs 26 pixels of lines, also if the title is
        ; too long.
        BSR.W     DocHasZoom
        BEQ.S     DrawDoc.rightLines
        MOVE.W    (SP),D0
        SUBI.W    #26,D0                        ; the width of the box and the space around it
        CMP.W     D4,D0
        BGE.S     DrawDoc.rightLines            ; there is sufficient space
        MOVE.W    D0,D4                         ; the lines start before the end of the title
DrawDoc.rightLines:
        MOVE.W    (SP)+,TempRect+right
        MOVE.W    D4,TempRect+left              ; the lines to the right of the title
        PEA       TempRect
        PEA       DrawDoc.lines(PC)
        _FillRect
        CLR.L     patAlign(A4)
        TST.B     wGoAway(A3)
        BEQ.S     DrawDoc.DoZoom
        BSR.W     BuildTBarRect_WDEF0
        LEA       DocGoAwayBits(PC),A1
        MOVEQ     #srcCopy,D0
        BSR.W     PlotGoAway_WDEF0
        ; The picture of the zoom box.
DrawDoc.DoZoom:
        BSR.W     DocHasZoom
        BEQ.S     DrawDoc.frame                 ; the window does not have this box
        BSR.W     BuildTBarRect_WDEF0
        LEA       DocZoomBits(PC),A1
        MOVEQ     #srcCopy,D0
        BSR.W     PlotZoom
DrawDoc.frame:
        MOVE.L    OneOne,D4                     ; a document window has a shadow of 1 pixel
DocDrawFrame:
        ; The frame. The code subtracts the shadow from the rectangle in the structure region, and
        ; draws with a pointer to it.
        ; At the end it adds the shadow again. The region has no lock during this time.
        MOVEA.L   structRgn(A3),A0
        MOVEA.L   (A0),A0
        LEA       rgnBBox(A0),A4                ; A4 = the rectangle of the window
        SUB.W     D4,bottom(A4)
        SUB.W     D4,right(A4)
        MOVE.L    A4,-(SP)
        _FrameRect
        CMPI.W    #altDBoxProc,D5
        BEQ.S     DrawDoc.shadow
        TST.W     D5
        BNE.S     DrawDoc.NoDrop
DrawDoc.shadow:
        BSR.W     DocDrawShadow                 ; document window or dialog box with a shadow
DrawDoc.NoDrop:
        CMPI.W    #dBoxProc,D5
        BNE.S     DrawDoc.NotFancy
        ; The double frame of a dialog box, from the outer side: 1 pixel black (from the first
        ; _FrameRect), 2 white, 2 black, 3 white.
        MOVE.L    (A4),TempRect
        MOVE.L    botRight(A4),TempRect+botRight
        PEA       TempRect
        MOVE.L    (SP),-(SP)                    ; 3 copies of the address, for 3 traps
        MOVE.L    (SP),-(SP)
        MOVE.L    OneOne,-(SP)
        _InsetRect
        MOVE.L    #$00070007,-(SP)              ; a pen of 7 by 7: the full frame in white
        _PenSize
        MOVEA.L   (A5),A0
        PEA       white(A0)
        _PenPat
        _FrameRect
        MOVEA.L   (A5),A0
        PEA       black(A0)
        _PenPat
        MOVE.L    #$00020002,-(SP)              ; (2,2) for the pen and for the distance from the white frame
        MOVE.L    (SP),-(SP)
        _PenSize
        _InsetRect
        PEA       TempRect
        _FrameRect
        _PenNormal
        ; Add the shadow again.
DrawDoc.NotFancy:
        ADD.W     D4,bottom(A4)
        ADD.W     D4,right(A4)
DrawDoc.exitDrawDoc:
        RTS
DrawDoc.lines:
        DC.B      $FF,$00,$FF,$00,$FF,$00,$FF,$00 ; black and white rows, one after the other

;---------------------------------------------------------------------------------------------------
; BuildTBarRect_WDEF0                                                                       $039836
;
; Calculates the rectangle of the title bar of a document window, from the bounding box of its
; structure region.
;
; In:    A3  the window
;        D7.W  height of the title bar
; Out:   TempRect  the rectangle. Its right edge is 1 less than that of the region, because the
;        shadow has 1 pixel.
;        A0  the address of TempRect
; Uses:  D0, A0, A1
; Name:  Apple, StandardWDEF.a:1988 (BuildTBarRect)
; Apple: Toolbox/WindowMgr/StandardWDEF.a:1988-2007
;---------------------------------------------------------------------------------------------------
BuildTBarRect_WDEF0:
        LEA       TempRect,A0
        MOVEA.L   structRgn(A3),A1
        MOVEA.L   (A1),A1
        ADDQ.W    #rgnBBox,A1
        MOVE.L    (A1)+,(A0)
        MOVE.L    (A1),botRight(A0)
        MOVE.W    (A0),D0
        ADD.W     D7,D0
        MOVE.W    D0,bottom(A0)
        SUBQ.W    #1,right(A0)
        RTS
EORStuff:
        ; DrawDoc continues here to invert the close box or the zoom box. The condition codes are
        ; from its comparison with wInGoAway. Each box has one more picture, with only the pixels
        ; that change.
        BEQ.S     EORGoAway_WDEF0               ; equal: the close box
        BSR.W     DocHasZoom
        BEQ.S     DocEorDone                    ; the window does not have this box
        BSR.S     BuildTBarRect_WDEF0
        LEA       DocZoomXor(PC),A1
        MOVEQ     #srcXor,D0

;---------------------------------------------------------------------------------------------------
; PlotZoom                                                                                  $039866
;
; Draws a picture in the position of the zoom box. EORStuff also continues into it.
;
; In:    D0.W  transfer mode for CopyBits
;        A1  the picture: 16 by 16 pixels
;        TempRect  the rectangle of the title bar
;        A6  frame of WDEFStart
; Out:   none. It changes TempRect.
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Name:  Apple, StandardWDEF.a:1870
; Apple: Toolbox/WindowMgr/StandardWDEF.a:1870-1917. There the picture gives its
;        size, and the code erases the box before it draws
;---------------------------------------------------------------------------------------------------
PlotZoom:
        LEA       TempRect,A0
        MOVE.W    right(A0),left(A0)            ; start from the right edge
        MOVEQ     #-22,D1                       ; 22 pixels to the left
        BRA.S     PlotIt
EORGoAway_WDEF0:
        BSR.S     BuildTBarRect_WDEF0
        LEA       DocGoAwayXor(PC),A1
        MOVEQ     #srcXor,D0

;---------------------------------------------------------------------------------------------------
; PlotGoAway_WDEF0                                                                          $03987C
;
; Draws a picture in the position of the close box. EORGoAway_WDEF0 also continues into it.
;
; In:    D0.W  transfer mode for CopyBits
;        A1  the picture: 16 by 16 pixels
;        TempRect  the rectangle of the title bar
;        A6  frame of WDEFStart
; Out:   none. It changes TempRect.
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Name:  Apple, StandardWDEF.a:1863 (PlotGoAway)
; Apple: Toolbox/WindowMgr/StandardWDEF.a:1863-1866, 1890-1917. There the picture
;        gives its size, and the code erases the box before it draws
;---------------------------------------------------------------------------------------------------
PlotGoAway_WDEF0:
        LEA       TempRect,A0
        MOVEQ     #7,D1                         ; 7 pixels from the left edge
PlotIt:
        ; For each box: make a rectangle of 16 by 16 pixels.
        ADD.W     D1,left(A0)
        MOVE.W    WBoxDelta(A6),D1
        ADD.W     D1,(A0)
        SUBQ.W    #1,(A0)                       ; the first 2 rows of the picture are empty
        MOVE.L    (A0)+,(A0)                    ; botRight = topLeft
        MOVEQ     #16,D1                        ; height and width of the picture
        ADD.W     D1,(A0)+                      ; bottom
        ADD.W     D1,(A0)                       ; right
        MOVE.L    #$00100010,D1                 ; the size of the picture for PlotSymbol_WDEF0
        BSR.W     PlotSymbol_WDEF0
DocEorDone:
        RTS
DocDialogFrame:
        ; DrawDoc continues here for the dialog boxes. Only type 3 has a shadow, 2 pixels down and
        ; right.
        MOVE.L    #$00020002,D4
        CMPI.W    #altDBoxProc,D5
        BEQ.W     DocDrawFrame
        MOVEQ     #0,D4                         ; no shadow
        BRA.W     DocDrawFrame

;---------------------------------------------------------------------------------------------------
; DoTitleString_WDEF0                                                                       $0398B6
;
; Draws the window title in the center of the title bar, and clips it to the space between the
; boxes. If the title is too long, it starts at the left end of this space.
;
; There is a bug here. The routine gives DrawString a pointer into the title block, without a lock.
; The trap calls FMSwapFont before it reads the characters. FMSwapFont usually moves no memory,
; because GetFontInfo in WDEFStart made the same request. But a call after GetFontInfo can purge the
; font, for example NewRgn. Then FMSwapFont loads the font again ($0192FE). If the title is in the
; same heap, its block can move. Then the trap reads incorrect characters. The fonts in the ROM are
; safe, because the Memory Manager cannot purge them. Apple's later source locks the handle here,
; and calls this an old bug.
;
; In:    A3  the window
;        D6.W  varCode
;        TempRect  the white part of the title bar
;        A6  frame of WDEFStart
;        (A5).L  address of the QuickDraw globals
; Out:   D3.W  left end of the space for the title: 6 pixels before the text
;        D4.W  right end: 6 pixels after the text, or after the limit for a text that is too long
; Uses:  D0-D4, A0, A1, and what the grafProcs of the port change
; Name:  Apple, StandardWDEF.a:926 (DoTitleString)
; Apple: Toolbox/WindowMgr/StandardWDEF.a:926-1030. There a title in a window
;        without a zoom box has the same limit on each side, and an empty title gets no space.
;        The code locks the title. Line 191 there tells
;        about the bug.
;---------------------------------------------------------------------------------------------------
DoTitleString_WDEF0:
        MOVE.W    TempRect+right,D4
        MOVE.W    D4,D3
        SUB.W     TempRect+left,D3
        SUB.W     wTitleWidth(A3),D3
        ASR.W     #1,D3                         ; D3 = free space at each side. It is negative if the title is too long
        MOVEQ     #2,D0                         ; the minimum without a close box
        TST.B     wGoAway(A3)
        BEQ.S     DoTitleString_WDEF0.atLeast
        MOVEQ     #32,D0                        ; 32 pixels for the close box
DoTitleString_WDEF0.atLeast:
        CMP.W     D0,D3
        BGE.S     DoTitleString_WDEF0.position
        MOVE.W    D0,D3
DoTitleString_WDEF0.position:
        ADD.W     TempRect+left,D3              ; D3 = the horizontal position of the text
        MOVE.W    D4,-(SP)                      ; keep the right edge
        BSR.W     DocHasZoom
        BEQ.S     DoTitleString_WDEF0.doneAdjustRight
        SUBI.W    #32,D4                        ; 32 pixels for the box at the right
        ; Set the clip region to the part of TempRect that is also in the clip region of the port.
DoTitleString_WDEF0.doneAdjustRight:
        MOVE.L    TempRgn(A6),-(SP)
        MOVE.L    (SP),-(SP)
        _GetClip                                ; keep the clip region
        MOVE.W    D4,TempRect+right
        PEA       TempRect
        _ClipRect
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; thePort
        MOVE.L    clipRgn(A0),-(SP)
        MOVE.L    (SP),-(SP)
        _SectRgn                                ; kept region AND rectangle
        MOVE.W    (SP)+,TempRect+right
        MOVE.W    D3,-(SP)                      ; horizontal
        MOVE.W    TempRect,D0
        ADD.W     WAscent(A6),D0
        ADDQ.W    #1,D0
        MOVE.W    D0,-(SP)                      ; vertical: the baseline
        _MoveTo
        MOVEA.L   wTitleHandle(A3),A0
        MOVE.L    (A0),-(SP)                    ; the title string, not locked
        _DrawString
        MOVE.L    TempRgn(A6),-(SP)
        _SetClip
        ; Calculate the space that the lines in the title bar must not use.
        MOVE.W    D3,D0
        SUBQ.W    #6,D3
        ADD.W     wTitleWidth(A3),D0            ; the end of the text
        CMP.W     D4,D0
        BGE.S     DoTitleString_WDEF0.atEnd     ; the text is too long: it ends at the limit
        MOVE.W    D0,D4
DoTitleString_WDEF0.atEnd:
        ADDQ.W    #6,D4
        RTS
DocZoomBits:
; The pictures for the boxes in the title bar. The pixels in the columns 0, 14 and 15 continue the
; lines of the title bar. The zoom box:
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $BFFB                         ; #.###########.##
        DC.W      $2088                         ; ..#.....#...#...
        DC.W      $A08B                         ; #.#.....#...#.##
        DC.W      $2088                         ; ..#.....#...#...
        DC.W      $A08B                         ; #.#.....#...#.##
        DC.W      $2088                         ; ..#.....#...#...
        DC.W      $BF8B                         ; #.#######...#.##
        DC.W      $2008                         ; ..#.........#...
        DC.W      $A00B                         ; #.#.........#.##
        DC.W      $2008                         ; ..#.........#...
        DC.W      $BFFB                         ; #.###########.##
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
DocZoomXor:
; The pixels that change when the user holds the button down on the zoom box
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0180                         ; .......##.......
        DC.W      $09A0                         ; ....#..##.#.....
        DC.W      $05C0                         ; .....#.###......
        DC.W      $0080                         ; ........#.......
        DC.W      $1CF0                         ; ...###..####....
        DC.W      $1F80                         ; ...######.......
        DC.W      $0540                         ; .....#.#.#......
        DC.W      $0920                         ; ....#..#..#.....
        DC.W      $0100                         ; .......#........
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
DocGoAwayBits:
; The close box:
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $BFFB                         ; #.###########.##
        DC.W      $2008                         ; ..#.........#...
        DC.W      $A00B                         ; #.#.........#.##
        DC.W      $2008                         ; ..#.........#...
        DC.W      $A00B                         ; #.#.........#.##
        DC.W      $2008                         ; ..#.........#...
        DC.W      $A00B                         ; #.#.........#.##
        DC.W      $2008                         ; ..#.........#...
        DC.W      $A00B                         ; #.#.........#.##
        DC.W      $2008                         ; ..#.........#...
        DC.W      $BFFB                         ; #.###########.##
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
DocGoAwayXor:
; The pixels that change when the user holds the button down on the close box
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0100                         ; .......#........
        DC.W      $0920                         ; ....#..#..#.....
        DC.W      $0540                         ; .....#.#.#......
        DC.W      $0000                         ; ................
        DC.W      $1C70                         ; ...###...###....
        DC.W      $0000                         ; ................
        DC.W      $0540                         ; .....#.#.#......
        DC.W      $0920                         ; ....#..#..#.....
        DC.W      $0100                         ; .......#........
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................

;---------------------------------------------------------------------------------------------------
; HitDoc                                                                                    $0399B8
;
; Finds the part of the window at a point (message 1).
;
; The test for the close box and the zoom box is 1 row too low. The rows below are for a title bar
; of 19 rows, and count up from the contents. The pictures have the rows 5 to 15, and the test
; accepts the rows 4 to 14.
;
; In:    D3.L  the point in global coordinates
;        D5.W  type of the frame: 0 = document, 1 to 3 = dialog boxes
;        D6.W  varCode
;        D7.W  height of the title bar
;        A3  the window
;        A6  frame of WDEFStart
; Out:   WResult(A6).L  1 = contents, 2 = title bar, 3 = grow box, 4 = close box, 5 = zoom box of a
;        window with the full-screen size, 6 = zoom box of other windows. It stays 0 if the point
;        is in none of them.
; Uses:  D0-D4, A0-A2, A4
; Name:  Apple, StandardWDEF.a:1249
; Apple: Toolbox/WindowMgr/StandardWDEF.a:1249-1388. There the contents are the
;        full structure rectangle without the title bar, thus also the frame and the shadow
;---------------------------------------------------------------------------------------------------
HitDoc:
        CLR.W     -(SP)
        MOVE.L    D3,-(SP)
        MOVE.L    contRgn(A3),-(SP)
        _PtInRgn
        TST.B     (SP)+
        BEQ.S     HitDoc.NotInContent
        ; The point is in the contents. The grow box is the last 14 by 14 pixels of an active
        ; document window.
        TST.W     D5
        BNE.S     HitDoc.JustContent            ; a dialog box has only contents
        BTST      #docNoGrowBit,D6
        ; BTST changes only the Z flag. BGT also reads N and V, which the TST.W above made 0. Thus
        ; BGT operates as BNE.
        BGT.S     HitDoc.JustContent            ; no grow box
        TST.B     wHilited(A3)
        BEQ.S     HitDoc.JustContent            ; not active
        MOVEA.L   contRgn(A3),A0
        MOVEA.L   (A0),A0
        MOVE.L    rgnBBox+botRight(A0),D0       ; bottom in the high word, right in the low word
        MOVEQ     #14,D4
        SUB.W     D4,D0
        CMP.W     D0,D3                         ; horizontal
        BLT.S     HitDoc.JustContent
        SWAP      D0
        SUB.W     D4,D0
        SWAP      D3
        CMP.W     D0,D3                         ; vertical
        BLT.S     HitDoc.JustContent
        MOVEQ     #wInGrow,D0
        BRA.W     HitDoc.DoneHitDoc
HitDoc.JustContent:
        MOVEQ     #wInContent,D0
        BRA.S     HitDoc.DoneHitDoc
        ; The point is not in the contents. Is it in the title bar?
HitDoc.NotInContent:
        TST.W     D5
        BNE.S     HitDoc.DoneHitDoc2            ; a dialog box has no title bar
        BSR.W     BuildTBarRect_WDEF0
        CLR.W     -(SP)
        MOVE.L    D3,-(SP)
        MOVE.L    A0,-(SP)                      ; BuildTBarRect_WDEF0 gives the address of TempRect
        _PtInRect
        TST.B     (SP)+
        BEQ.S     HitDoc.DoneHitDoc2            ; on the frame, or not in the window: no part
        TST.B     wHilited(A3)
        BEQ.S     HitDoc.ItsInDrag              ; the boxes operate only in the active window
        ; Vertical: 0 is the top of the contents, and the title bar has negative values.
        MOVE.L    D3,D0
        SWAP      D0
        ADD.W     portBits+bounds+top(A3),D0    ; global to local
        SUB.W     portRect+top(A3),D0           ; relative to the top edge, also after SetOrigin
        ADD.W     WBoxDelta(A6),D0
        BPL.S     HitDoc.ItsInDrag              ; below the boxes
        ADDI.W    #11,D0                        ; a box has 11 rows
        BMI.S     HitDoc.ItsInDrag              ; above the boxes
        TST.B     wGoAway(A3)
        BEQ.S     HitDoc.HitZoom
        ; Horizontal: the close box has the columns 8 to 18 from the left edge of the contents.
        MOVE.L    D3,D0
        ADD.W     portBits+bounds+left(A3),D0
        SUB.W     portRect+left(A3),D0
        CMPI.W    #18,D0
        BGT.S     HitDoc.HitZoom                ; too far right: try the zoom box
        SUBQ.W    #8,D0
        BMI.S     HitDoc.ItsInDrag              ; too far left
        MOVEQ     #wInGoAway,D0
        BRA.S     HitDoc.DoneHitDoc
        ; Horizontal: the zoom box has the columns -19 to -9 from the right edge of the contents.
HitDoc.HitZoom:
        BSR.W     DocHasZoom                    ; not the close box: the zoom box
        BEQ.S     HitDoc.ItsInDrag
        MOVE.W    D3,D0
        ADD.W     portBits+bounds+left(A3),D0
        SUB.W     portRect+right(A3),D0
        CMPI.W    #-19,D0
        BLT.S     HitDoc.ItsInDrag              ; too far left
        CMPI.W    #-9,D0
        BGT.S     HitDoc.ItsInDrag              ; too far right
        BSR.W     IsItSmall
        BEQ.S     HitDoc.fullSize               ; the window has the full-screen size
        MOVEQ     #wInZoomOut,D0
        BRA.S     HitDoc.DoneHitDoc
HitDoc.fullSize:
        MOVEQ     #wInZoomIn,D0
        BRA.S     HitDoc.DoneHitDoc
HitDoc.ItsInDrag:
        MOVEQ     #wInDrag,D0
HitDoc.DoneHitDoc:
        MOVE.L    D0,WResult(A6)
HitDoc.DoneHitDoc2:
        RTS

;---------------------------------------------------------------------------------------------------
; CalcDoc                                                                                   $039A7E
;
; Calculates the content region and the structure region of the window from its portRect (message
; 2). For a window with a zoom box, it also keeps the new size as the size that the user selected.
; It does not do this if the window is near the full-screen size.
;
; In:    D5.W  type of the frame: 0 = document, 1 to 3 = dialog boxes
;        D6.W  varCode
;        D7.W  height of the title bar
;        A3  the window
;        A6  frame of WDEFStart
; Out:   the regions in contRgn and structRgn
; Uses:  D0-D2, D4, A0-A2, A4. It changes TempRect.
; Name:  Apple, StandardWDEF.a:1397
; Apple: Toolbox/WindowMgr/StandardWDEF.a:1397-1470. That version also has a dialog box with a
;        title bar
;---------------------------------------------------------------------------------------------------
CalcDoc:
        BSR.W     DocHasZoom
        BEQ.S     CalcDoc.contents              ; no zoom box
        BSR.W     IsItSmall                     ; only to keep the current size
        ; The content region is the portRect in global coordinates.
CalcDoc.contents:
        LEA       TempRect,A0
        MOVE.L    A0,-(SP)
        MOVE.L    portRect+topLeft(A3),(A0)+
        MOVE.L    portRect+botRight(A3),(A0)
        MOVE.L    portBits+bounds(A3),-(SP)
        NEG.W     (SP)
        NEG.W     2(SP)
        _OffsetRect
        MOVE.L    contRgn(A3),-(SP)
        PEA       TempRect
        _RectRgn
        ; The structure region adds the frame. The handle and the address stay on the stack for
        ; _RectRgn.
        MOVE.L    #$00020002,D4                 ; a shadow of 2 pixels, for the dialog box of type 3
        MOVE.L    structRgn(A3),-(SP)
        PEA       TempRect
        MOVE.L    (SP),-(SP)
        MOVE.L    MinusOne,-(SP)                ; 1 pixel larger at each side
        _InsetRect
        TST.W     D5
        BNE.S     CalcDoc.DoDBoxCalc
        MOVE.W    D7,D0                         ; the title bar
        SUBQ.W    #1,D0                         ; the frame includes 1 of these rows
        SUB.W     D0,TempRect
        LSR.L     #1,D4                         ; changes (2,2) to (1,1): a shadow of 1 pixel
CalcDoc.CalcCommon:
        _RectRgn
        TST.W     D5
        BEQ.S     CalcDoc.addShadow
        CMPI.W    #altDBoxProc,D5
        BNE.S     CalcDoc.CalcDone
        ; Add the shadow: the same rectangle, some pixels down and right.
CalcDoc.addShadow:
        MOVE.L    TempRgn(A6),-(SP)
        PEA       TempRect
        MOVE.L    (SP),-(SP)
        MOVE.L    D4,-(SP)
        _OffsetRect
        _RectRgn
        MOVE.L    structRgn(A3),-(SP)
        MOVE.L    TempRgn(A6),-(SP)
        MOVE.L    structRgn(A3),-(SP)           ; the result
        _UnionRgn
CalcDoc.CalcDone:
        RTS
CalcDoc.DoDBoxCalc:
        CMPI.W    #dBoxProc,D5                  ; a box without a title bar
        BNE.S     CalcDoc.CalcCommon
        PEA       TempRect
        MOVE.L    #$FFF9FFF9,-(SP)              ; (-7,-7): 7 pixels more for the double frame
        _InsetRect
        BRA.S     CalcDoc.CalcCommon

;---------------------------------------------------------------------------------------------------
; GrowDoc                                                                                   $039B10
;
; Draws the outline of the window while the user drags the grow box (message 5). The outline shows
; the title bar and the 2 scroll bars. WDEFStart sets the port, and the caller sets the pen and its
; mode.
;
; In:    D3.L  pointer to the rectangle of the contents, in global coordinates
;        D7.W  height of the title bar
; Out:   none. The rectangle has its initial values again.
; Uses:  D0-D2, A0, A1, A3, and what the grafProcs of the port change
; Name:  Apple, StandardWDEF.a:1480
; Apple: Toolbox/WindowMgr/StandardWDEF.a:1480-1526
;---------------------------------------------------------------------------------------------------
GrowDoc:
        MOVE.L    D3,-(SP)
        MOVE.L    MinusOne,-(SP)                ; 1 pixel larger for the frame
        _InsetRect
        MOVEA.L   D3,A3
        MOVE.L    (A3),-(SP)                    ; keep topLeft, without the title bar
        MOVE.W    D7,D0
        SUBQ.W    #1,D0
        SUB.W     D0,(A3)                       ; top: add the title bar
        MOVE.L    D3,-(SP)
        _FrameRect
        ; The line above the horizontal scroll bar.
        MOVE.W    left(A3),-(SP)
        MOVE.W    bottom(A3),-(SP)
        SUBI.W    #16,(SP)                      ; a scroll bar has 16 pixels
        MOVE.L    (SP),-(SP)                    ; a copy for _MoveTo. The other is for _LineTo
        _MoveTo
        MOVE.W    right(A3),2(SP)               ; the same row, at the right edge
        _LineTo
        ; The line below the title bar.
        MOVE.L    (SP),(A3)                     ; the initial topLeft
        MOVE.L    (SP),-(SP)
        _MoveTo
        MOVE.W    right(A3),2(SP)
        _LineTo
        ; The line to the left of the vertical scroll bar.
        MOVE.W    right(A3),-(SP)
        SUBI.W    #16,(SP)
        MOVE.W    (A3),-(SP)                    ; top
        MOVE.L    (SP),-(SP)
        _MoveTo
        MOVE.W    bottom(A3),(SP)
        _LineTo
        MOVE.L    D3,-(SP)
        MOVE.L    OneOne,-(SP)                  ; the initial rectangle
        _InsetRect
        RTS

;---------------------------------------------------------------------------------------------------
; DocDrawShadow                                                                             $039B6A
;
; Draws the shadow of a window: a line along the right edge and a line along the bottom edge. The
; routine puts the arguments for 3 traps on the stack first, thus the last point is the start of the
; line.
;
; In:    D4.L  height and width of the shadow. It is also the pen size.
;        A4  the rectangle of the window without the shadow
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Name:  ours
; Apple: Toolbox/WindowMgr/StandardWDEF.a:757-773 (different there: in DrawDoc, from the other end)
;---------------------------------------------------------------------------------------------------
DocDrawShadow:
        MOVE.L    D4,-(SP)
        _PenSize
        MOVE.W    right(A4),D0
        ; The end: the right edge, below the top by the size of the shadow.
        MOVE.W    D0,-(SP)
        MOVE.W    (A4),-(SP)                    ; top
        ADD.W     D4,(SP)
        ; The corner: right and bottom.
        MOVE.W    D0,-(SP)
        MOVE.W    bottom(A4),D0
        MOVE.W    D0,-(SP)
        ; The start: the bottom edge, right of the left edge by the size of the shadow.
        MOVE.W    left(A4),-(SP)
        ADD.W     D4,(SP)
        MOVE.W    D0,-(SP)
        _MoveTo
        _LineTo
        _LineTo
        _PenNormal
        RTS

;---------------------------------------------------------------------------------------------------
; PlotSymbol_WDEF0                                                                          $039B92
;
; Copies a small picture to TempRect in the current port. If the sizes are different, CopyBits
; changes the size of the picture.
;
; In:    D0.W  transfer mode for CopyBits
;        D1.L  height and width of the picture
;        A1  the picture: 2 bytes for each row
;        TempRect  the destination
;        (A5).L  address of the QuickDraw globals
; Out:   none. It writes a BitMap to IconBitmap.
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Name:  Apple, StandardWDEF.a:1927 (PlotSymbol)
; Apple: Toolbox/WindowMgr/StandardWDEF.a:1946-1965. There rowBytes and bounds come
;        from the picture, and the mode is always srcCopy
;---------------------------------------------------------------------------------------------------
PlotSymbol_WDEF0:
        LEA       IconBitmap,A0
        MOVE.L    A1,(A0)+                      ; baseAddr
        MOVE.W    #2,(A0)+                      ; rowBytes
        CLR.L     (A0)+                         ; bounds.topLeft
        MOVE.L    D1,(A0)                       ; bounds.botRight
        PEA       IconBitmap                    ; the source BitMap
        MOVEA.L   (SP),A0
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
; DrawGIcon                                                                                 $039BBE
;
; Draws the grow box in the bottom right corner of the contents, and the lines between the scroll
; bars and the contents (message 6). In a window that is not active, the box is empty. The routine
; draws in the port of the window.
;
; The box has 15 by 15 pixels, but the picture has 16 by 16. Thus CopyBits must make the picture
; smaller each time.
;
; In:    A3  the window
;        (A5).L  address of the QuickDraw globals
; Out:   none. It changes TempRect.
; Uses:  D0-D2, A0, A1, A4, and what the grafProcs of the port change
; Name:  Apple, StandardWDEF.a:1534
; Apple: Toolbox/WindowMgr/StandardWDEF.a:1534-1744 (with _DeviceLoop). The picture there has 15 by
;        15 pixels.
;---------------------------------------------------------------------------------------------------
DrawGIcon:
        MOVEA.L   (A5),A0
        MOVE.L    (A0),-(SP)                    ; keep the WMgrPort
        MOVE.L    A3,-(SP)
        _SetPort
        ; TempRect = the last 15 by 15 pixels of the portRect.
        LEA       TempRect,A4
        MOVE.L    portRect+botRight(A3),botRight(A4)
        MOVE.L    botRight(A4),(A4)             ; topLeft = botRight
        SUBI.W    #15,(A4)                      ; top
        SUBI.W    #15,left(A4)
        TST.B     wHilited(A3)
        BEQ.S     DrawGIcon.erase               ; not active: an empty box
        LEA       DrawGIcon.growBits(PC),A1
        MOVEQ     #srcCopy,D0
        MOVE.L    #$00100010,D1                 ; the size of the picture
        BSR.S     PlotSymbol_WDEF0
        ; The line to the left of the vertical scroll bar, from the top to the bottom.
DrawGIcon.PlotBoundary:
        MOVE.W    left(A4),-(SP)                ; the 2 lines of the box
        MOVE.W    (SP),-(SP)                    ; the same column for _LineTo
        MOVE.W    portRect+top(A3),-(SP)
        _MoveTo
        MOVE.W    portRect+bottom(A3),-(SP)
        _LineTo
        ; The line above the horizontal scroll bar, from the left edge to the right edge.
        MOVE.W    portRect+left(A3),-(SP)
        MOVE.W    (A4),-(SP)                    ; top of the box
        _MoveTo
        MOVE.W    portRect+right(A3),-(SP)
        MOVE.W    (A4),-(SP)
        _LineTo
        _SetPort                                ; the WMgrPort again
        RTS
DrawGIcon.erase:
        PEA       TempRect
        _EraseRect
        BRA.S     DrawGIcon.PlotBoundary
DrawGIcon.growBits:
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $1FE0                         ; ...########.....
        DC.W      $1020                         ; ...#......#.....
        DC.W      $103E                         ; ...#......#####.
        DC.W      $1022                         ; ...#......#...#.
        DC.W      $1022                         ; ...#......#...#.
        DC.W      $1022                         ; ...#......#...#.
        DC.W      $1022                         ; ...#......#...#.
        DC.W      $1FE2                         ; ...########...#.
        DC.W      $0402                         ; .....#........#.
        DC.W      $0402                         ; .....#........#.
        DC.W      $0402                         ; .....#........#.
        DC.W      $07FE                         ; .....##########.
        DC.W      $0000                         ; ................
