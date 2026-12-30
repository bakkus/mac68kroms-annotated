; _MDEF_0_.s
; MDEF 0: the standard menu
; $0339F0-$0347F8
;
; This resource draws the items of a menu, finds and highlights the item at the mouse, and
; calculates the size of the menu. It also calculates the place of a pop-up menu. The Menu Manager
; calls it through CallMDefProc. The menu record is in MMGR.s. The box around the items comes from
; _MBDF_0_.s. The source of Apple is Toolbox/MenuMgr/StandardMDEF.a. The parts for Color QuickDraw
; do not run, because this ROM does not have it.
;
; THE ITEMS. The MDEF has no table of the positions. Each routine starts at item 1 and adds the
; heights of the items. An item has the height of a line of text (MFHeight), or that of its icon and
; 4 points if this is more. It has these parts, from left to right:
;
;     mark           a column of MWidMax points, also if there is no mark
;     icon           32 or 16 points, and the width of a space. Only if the item has an icon
;     text           in the style of the item
;     Command key    2 * MWidMax points at the right side, only if the item has a key or a submenu
;
; If TESysJust is negative, the parts go from right to left. If the text starts with '-' and the
; item has no icon and no key, it is a gray line without other parts. DrawTheItem makes an item gray
; if EnableTest finds that it is not enabled.
;
; THE COMMAND BYTE. Four values of this byte are not a key:
;
;     $1B  hMenuCmd         The item has a submenu, and the mark byte is its menu number. The item
;                           has an arrow at the position of the key, and no mark.
;     $1C  scriptMenuCmd    The icon byte is the number of a script. The item has no icon. Its text
;                           gets the system font of that script (SetScriptFont).
;     $1D  altMenuCmd1      The item has an 'ICON' that is reduced to 16 by 16 points.
;     $1E  altMenuCmd2      The item has a small icon, a 'SICN', 16 by 16 points.
;
; The resource ID of an icon is 256 + the icon byte.
;
; HOW THE CHOOSE MESSAGE WORKS. The caller gives the number of the item with the highlight, and gets
; the new number in the same variable. The number is 0 if no enabled item is at the mouse. If the
; number changed, InvertItem inverts the points of the 2 items. If the old item has a submenu, it
; draws the 2 items again. MenuSelect sends this message in its loop while a menu is open. The low
; word of MenuDisable has the number of the item at the mouse, also if the item is not enabled. The
; rectangle of that item goes into mbItemRect, in the block at MBSaveLoc. The Menu Manager uses it
; for a submenu.
;
; THE SCROLL. DoCalcMsg keeps the height of a menu less than the space below the menu bar minus 16
; points. A longer menu can scroll. TopMenuItem has the position of the top of item 1, which can be
; above the menu rectangle. AtMenuBottom has the end of the last item. If there are more items above
; or below, an arrow is in the first or the last line of the menu. That line is then not a part of
; the area for the items.
;
; While the mouse is directly above or below this area, each message moves the items by MFHeight
; rows, until the first or last item shows. If the mouse is near the area, DoScrollWait first waits
; for 10 ticks, or until the mouse goes farther away. _ScrollRect moves the pixels, and
; DrawScrolledItem draws the item that comes into view and the item next to it. A submenu can be
; open when the scroll starts. Thus the first message that must scroll does not move the items. It
; removes the highlight, draws the arrow if it is not there, sets the flag mbUglyScroll, and gives
; item 0. The Menu Manager then closes the submenu. A draw message clears the flag.
;
; A POP-UP MENU. DoPopUpItemMsg puts a given item at a given position. If the full menu fits on the
; screen, but not at this position, only the rectangle moves, by full lines. The item stays at its
; position. The menu can thus have free space at one end, and items out of view at the other end. If
; the menu is higher than the screen, the rectangle has only the lines that are on the screen.
;
; FAULTS. InvertItem, BlitUpScrollIndic, BitClearItem, DoCalcMsg, BlitHierArrow, GetItemRecord_MDEF
; and DoPopUpItemMsg have faults.

        DC.L      $C0000E08,$000000E4           ; header of a heap block: its length with this header, then the relative handle

;---------------------------------------------------------------------------------------------------
; _MDEF_0_                                                                                  $0339F8
;
; The start of resource 'MDEF' 0, the standard menu. It draws the items of a menu, finds the item at
; the mouse, calculates the size of the menu, or calculates the position of a pop-up menu. A message
; above 3 does nothing.
;
; The code locks the menu for the call, because the routines keep addresses in it. At the end the
; menu has no lock, also if the caller had locked it.
;
; The code for color is only for a ROM with Color QuickDraw. ROM85 is $7FFF in this machine. Thus
; mdpOnColor is 0 and that code does not run.
;
; Name:  _MDEF_0_ is the name of the maps of the SE and the Mac II
; In:    $14(SP).W  message
;        $10(SP).L  menu handle
;        $C(SP).L  address of the menu rectangle, not for message 2
;        8(SP).L  mouse position for message 1, 0 = only remove the highlight. For message 3: the
;                 left edge, then the top of the item
;        4(SP).L  address of the item number, only for messages 1 and 3
; Out:   see the routines of the messages
; Uses:  D0-D2, A0, A1, and what ResErrProc and the grafProcs of the port change, but not D3-D7 and
;        A2-A4
; Apple: Toolbox/MenuMgr/StandardMDEF.a:393-465
;---------------------------------------------------------------------------------------------------
_MDEF_0_:
        BRA.S     _MDEF_0_.StartMDEF
        DC.W      0                             ; flags
        DC.B      'MDEF'                        ; the type of this resource
        DC.W      0                             ; its ID
        DC.B      $00,$0C                       ; version 12: that of System 6.0 (StandardMDEF.a:404)
_MDEF_0_.StartMDEF:
        LINK.W    A6,#mdpOnColor
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVEA.L   MMENUHANDLE(A6),A3            ; A3 = the menu, a handle
        MOVEA.L   A3,A0
        _HLock                                  ; the routines keep addresses in the menu
        CLR.W     mdpInvert(A6)
        CLR.W     mdpScroll(A6)
        CLR.W     mdpOnColor(A6)
        CMPI.W    #$3FFF,ROM85                  ; $3FFF = the first ROM with Color QuickDraw
        SLS       mdpOnColor(A6)                ; 0 in this machine
        LEA       _MDEF_0_.GoMdefProc(PC),A0
        MOVE.W    MMESSAGE(A6),D0
        CMPI.W    #mPopUpMsg,D0
        BHI.S     _MDEF_0_.InvalidMsg           ; more than 3: no such message
        CMPI.W    #0,D0
        BCS.S     _MDEF_0_.InvalidMsg           ; less than 0: the branch never occurs, because the compare above has no sign
        ADD.W     D0,D0
        ADDA.W    _MDEF_0_.GoMdefProc(PC,D0.W),A0 ; the offset is relative to the table
        JSR       (A0)
_MDEF_0_.InvalidMsg:
        MOVEA.L   A3,A0
        _HUnlock
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDA.W    #$12,SP                       ; remove the 18 bytes of arguments
        JMP       (A0)
_MDEF_0_.GoMdefProc:
        DC.W      DoDrawMsg-_MDEF_0_.GoMdefProc ; 0, mDrawMsg: draw the items
        DC.W      DoChooseMsg-_MDEF_0_.GoMdefProc ; 1, mChooseMsg: find the item at the mouse
        DC.W      DoCalcMsg-_MDEF_0_.GoMdefProc ; 2, mSizeMsg: calculate the size
        DC.W      DoPopUpItemMsg-_MDEF_0_.GoMdefProc ; 3, mPopUpMsg: calculate the rectangle of a pop-up menu

;---------------------------------------------------------------------------------------------------
; DoChooseMsg                                                                               $033A60
;
; For message 1. It finds the item at the mouse, removes the highlight of the old item, and
; highlights the new one. The caller gives the number of the old item, and gets the new number in
; the same variable. If the mouse is above or below a menu that has more items there, the routine
; scrolls the menu by the height of one line. If the mouse is near the items, by not more than half
; of a line, the scroll is slow: each step waits for 10 ticks.
;
; A menu that can scroll shows an arrow in place of its first or last line. The routine makes the
; menu rectangle smaller by this line, and puts it back at the end.
;
; There can be an open submenu when the scroll starts. For this case, the first call that has to
; scroll does not move the items. It removes the highlight, draws the arrow if it is not there, and
; sets the flag mbUglyScroll. The Menu Manager then closes the submenu, and the next call scrolls.
;
; A disabled item gets no highlight, and its number does not go to the caller. A line between items
; (IsDash) is the same as a disabled item. MenuDisable has the number of the item in all cases.
;
; Name:  Apple, StandardMDEF.a:479
; In:    MPOINT(A6).L  mouse position, 0 = only remove the highlight
;        MWHICHITEM(A6).L  address of the number of the item with the highlight, 0 = none
;        MMENURECT(A6).L  address of the menu rectangle
;        A3.L  menu handle, locked
;        TopMenuItem  top of item 1. It is above the rectangle if the menu scrolls
;        AtMenuBottom  bottom of the last item
; Out:   the item number at that address: the new item, or 0
;        mbItemRect  in the block of MBSaveLoc: the rectangle of the item at the mouse
;        MenuDisable.L  menu number, then the number of the item at the mouse, 0 = none
; Uses:  D0-D7, A0-A2, A4, and what ResErrProc and the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMDEF.a:479-831
;---------------------------------------------------------------------------------------------------
DoChooseMsg:
        BSR.W     GetSizes_MDEF
        MOVEA.L   MWHICHITEM(A6),A4
        MOVE.W    (A4),D3                       ; D3 = the old item
        CLR.W     (A4)                          ; no new item yet
        MOVEA.L   MMENURECT(A6),A2
        MOVE.L    (A2),mdpMenuRect(A6)          ; keep the rectangle of the caller
        MOVE.L    bottom(A2),mdpMenuRect+bottom(A6)
        CLR.L     mdpWait(A6)                   ; 0 = a fast scroll
        MOVE.W    MFHeight(A6),D0
        ASR.W     #1,D0
        MOVE.W    D0,mdpSlow(A6)                ; half of the height of a line
        CLR.W     mdpSubItem(A6)
        MOVE.W    D3,D0
        MOVEA.L   (A3),A0
        BSR.W     GetItemRecord_MDEF            ; if there is no old item, A1 = 0, and the compare below reads the byte at 1
        CMPI.B    #hMenuCmd,itemCmd(A1)
        BNE.S     DoChooseMsg.NoSubMenu         ; the old item has no submenu
        MOVE.W    #1,mdpSubItem(A6)             ; InvertItem must draw it again
DoChooseMsg.NoSubMenu:
        MOVE.W    TopMenuItem,D4                ; D4 = the top of item 1
        MOVE.L    MPOINT(A6),D5
        BEQ.W     DoChooseMsg.NOITEMSEL         ; no position: no item
        ; If items are below or above the rectangle, there is an arrow in the last or first line.
        ; This line is not part of the area for the items.
        MOVE.W    AtMenuBottom,D0
        CMP.W     bottom(A2),D0
        BLE.S     DoChooseMsg.NoScroll          ; no arrow at the bottom
        MOVE.W    MFHeight(A6),D0
        SUB.W     D0,bottom(A2)
DoChooseMsg.NoScroll:
        MOVE.W    TopMenuItem,D0
        CMP.W     (A2),D0
        BGE.S     DoChooseMsg.NoScroll2         ; no arrow at the top
        MOVE.W    MFHeight(A6),D0
        ADD.W     D0,(A2)
DoChooseMsg.NoScroll2:
        CLR.W     -(SP)                         ; space for the result
        MOVE.L    D5,-(SP)
        MOVE.L    A2,-(SP)
        _PtInRect
        TST.B     (SP)+
        BNE.W     DoChooseMsg.inRect            ; in the area of the items
        CMP.W     left(A2),D5
        BLT.W     DoChooseMsg.NOITEMSEL         ; at the left of the menu
        CMP.W     right(A2),D5
        BGT.W     DoChooseMsg.NOITEMSEL         ; at the right of the menu
        ; The mouse is above or below. D7 = the distance of the scroll, positive = down.
        MOVE.W    MFHeight(A6),D7
        SWAP      D5                            ; vertical
        CMP.W     (A2),D5
        BGE.W     DoChooseMsg.notAbove          ; not above
        ; The mouse is above, and the items must go down. D4 = the new top of item 1.
        ADD.W     D7,D4
        CMP.W     (A2),D4
        BGT.W     DoChooseMsg.NOITEMSEL         ; item 1 shows already
        MOVE.W    (A2),D0                       ; D0 = how far the mouse is above the items
        SUB.W     D5,D0
        CMP.W     mdpSlow(A6),D0
        BGT.S     DoChooseMsg.ContDown          ; far: a fast scroll
        MOVE.L    #10,mdpWait(A6)               ; near: a step each 10 ticks
DoChooseMsg.ContDown:
        MOVE.W    AtMenuBottom,D0
        CMP.W     bottom(A2),D0
        BGT.S     DoChooseMsg.scroll            ; the arrow at the bottom is there already
        ADD.W     MFHeight(A6),D0
        CMP.W     bottom(A2),D0
        BLE.S     DoChooseMsg.scroll            ; the last item shows also after this step: no arrow
        MOVEA.L   A2,A0                         ; the last item shows, and now goes below the rectangle: draw the arrow
        BSR.W     BlitDownScrollIndic
        MOVE.W    MFHeight(A6),D0
        SUB.W     D0,bottom(A2)
DoChooseMsg.scroll:
        MOVE.W    D3,D0                         ; remove the highlight
        BSR.W     InvertItem
        MOVEA.L   MBSaveLoc,A0
        MOVEA.L   (A0),A0
        TST.W     mbUglyScroll(A0)
        BNE.S     DoChooseMsg.OkToScroll        ; the second call: a submenu is closed now
        MOVE.W    #1,mbUglyScroll(A0)
        BRA.S     DoChooseMsg.DoneScroll        ; do not scroll at this call
        ; Move the pixels. D6 = the region that is empty after this. The stack keeps this region and
        ; a second one, for the clip region.
DoChooseMsg.OkToScroll:
        MOVE.W    D4,TopMenuItem
        CLR.L     -(SP)
        _NewRgn
        MOVE.L    (SP),D6
        CLR.L     -(SP)
        _NewRgn
        BSR.W     SaveCurrentColors_MDEF
        MOVE.W    #mctRGB2,mdpColorPart(A6)     ; of no importance: only the background counts
        BSR.W     SetColors
        BSR.W     DoScrollWait                  ; for a slow scroll: wait
        MOVE.L    A2,-(SP)
        CLR.W     -(SP)                         ; no horizontal movement
        MOVE.W    D7,-(SP)
        MOVE.L    D6,-(SP)
        _ScrollRect
        BSR.W     ChkScrollArrows
        BSR.W     ResetPreviousColors_MDEF
        ; Draw the new item. This clip region has no effect, because InvertItem sets a different one.
        MOVE.L    (SP),-(SP)
        _GetClip
        MOVE.L    D6,-(SP)
        _SetClip
        BSR.W     DrawScrolledItem              ; draw the item that came into view
        ADD.W     D7,AtMenuBottom
        MOVE.L    (SP),-(SP)                    ; the old clip region
        _SetClip
        _DisposRgn
        _DisposRgn
DoChooseMsg.DoneScroll:
        CLR.W     MenuDisable+2                 ; the mouse is not on an item
        BRA.W     DoChooseMsg.DoChooseDone
        ; Not above. If it is below, the items must go up.
DoChooseMsg.notAbove:
        MOVE.W    bottom(A2),D0
        CMP.W     D0,D5
        BLT.W     DoChooseMsg.NOITEMSEL         ; not below
        CMP.W     AtMenuBottom,D0
        BGE.W     DoChooseMsg.NOITEMSEL         ; the last item shows already
        NEG.W     D7                            ; up
        ADD.W     D7,D4
        MOVE.W    D5,D0                         ; D0 = how far the mouse is below the items
        SUB.W     bottom(A2),D0
        CMP.W     mdpSlow(A6),D0
        BGT.S     DoChooseMsg.ContUp            ; far: a fast scroll
        MOVE.L    #10,mdpWait(A6)               ; near: a step each 10 ticks
DoChooseMsg.ContUp:
        MOVE.W    TopMenuItem,D0
        CMP.W     (A2),D0
        BNE.W     DoChooseMsg.scroll            ; the arrow at the top is there already, or free space is above item 1
        MOVEA.L   A2,A0                         ; item 1 shows, and now goes above the rectangle: draw the arrow
        BSR.W     BlitUpScrollIndic
        MOVE.W    MFHeight(A6),D0
        ADD.W     D0,(A2)
        BRA.W     DoChooseMsg.scroll
        ; In the menu. A pop-up menu can have free space above item 1, because its rectangle must
        ; stay on the screen. There, no item is at the mouse.
DoChooseMsg.inRect:
        CMP.W     (A2),D4
        BLE.S     DoChooseMsg.DoChoose
        CMP.W     MPOINT(A6),D4
        BGT.S     DoChooseMsg.NOITEMSEL         ; above item 1
        ; Add the heights of the items until the sum is below the mouse. D2 = the bottom of item D4.
DoChooseMsg.DoChoose:
        MOVE.W    D4,D2
        MOVEQ     #1,D4
DoChooseMsg.MSELOOP:
        MOVEA.L   (A3),A0
        MOVE.W    D4,D0
        BSR.W     GetItemRecord_MDEF
        BEQ.S     DoChooseMsg.NOITEMSEL         ; after the last item
        BSR.W     GetItemHeight
        ADD.W     D0,D2
        CMP.W     MPOINT(A6),D2
        BGT.S     DoChooseMsg.GOTSEL            ; the mouse is in this item
        ADDQ.W    #1,D4
        BRA.S     DoChooseMsg.MSELOOP
DoChooseMsg.GOTSEL:
        LEA       TempRect,A0
        MOVEA.L   MMENURECT(A6),A1
        MOVE.L    (A1)+,(A0)
        MOVE.L    (A1),bottom(A0)
        MOVE.W    D2,bottom(A0)
        SUB.W     D0,D2                         ; the top of the item
        MOVE.W    D2,(A0)
        MOVEA.L   MBSaveLoc,A0                  ; MenuSelect needs this rectangle when the mouse moves to a submenu
        MOVEA.L   (A0),A0
        MOVE.L    TempRect,mbItemRect(A0)
        MOVE.L    TempRect+bottom,mbItemRect+bottom(A0)
        BSR.W     EnableTest
        BEQ.S     DoChooseMsg.DoInverting       ; not enabled: the caller gets 0
        MOVE.W    D4,(A4)
        BRA.S     DoChooseMsg.DoInverting
DoChooseMsg.NOITEMSEL:
        CLR.W     D4                            ; no item: the result is 0
DoChooseMsg.DoInverting:
        CMP.W     (A4),D3
        BEQ.S     DoChooseMsg.GetDisabledItem   ; the same item: nothing to draw
        MOVE.W    D3,D0                         ; the old item, in its usual colors
        BSR.W     InvertItem
        MOVE.W    (A4),D0
        NOT.W     mdpInvert(A6)                 ; with the highlight
        BSR.W     InvertItem
        CLR.W     mdpInvert(A6)
DoChooseMsg.GetDisabledItem:
        MOVEA.L   (A3),A0
        SWAP      D4
        MOVE.W    menuID(A0),D4
        SWAP      D4                            ; high word = menu number, low word = item
        MOVE.L    D4,MenuDisable
DoChooseMsg.DoChooseDone:
        MOVE.L    mdpMenuRect(A6),(A2)          ; the rectangle of the caller
        MOVE.L    mdpMenuRect+bottom(A6),bottom(A2)
        RTS

;---------------------------------------------------------------------------------------------------
; DoScrollWait                                                                              $033C70
;
; Waits before a step of a slow scroll. The wait ends after mdpWait ticks, or earlier if the mouse
; goes farther from the items than half of a line. For a fast scroll it returns immediately.
;
; Name:  Apple, StandardMDEF.a:904
; In:    mdpWait(A6).L  the ticks to wait, 0 = do not wait
;        mdpSlow(A6).W  the limit of the slow area, in points
;        D7.W  the distance of the scroll, positive = down
;        A2.L  address of the menu rectangle without the arrows
; Out:   none
; Uses:  D0, D1, D5, A0, A1
; Apple: Toolbox/MenuMgr/StandardMDEF.a:904-940
;---------------------------------------------------------------------------------------------------
DoScrollWait:
        TST.L     mdpWait(A6)
        BEQ.S     DoScrollWait.NoWait           ; a fast scroll
        MOVE.L    D3,-(SP)
        SUBQ.W    #4,SP
        _TickCount
        MOVE.L    (SP)+,D3
        ADD.L     mdpWait(A6),D3                ; D3 = the end of the wait
DoScrollWait.loop:
        SUBQ.W    #4,SP                         ; space for the position
        MOVE.L    SP,-(SP)
        _GetMouse
        MOVE.L    (SP)+,D5
        SWAP      D5                            ; vertical
        TST.W     D7
        BGE.S     DoScrollWait.ScrollingDown    ; the items go down: the mouse is above them
        MOVE.W    D5,D0
        SUB.W     bottom(A2),D0                 ; how far the mouse is below the items
        CMP.W     mdpSlow(A6),D0
        BGT.S     DoScrollWait.DoneWait         ; far: stop the wait
        BRA.S     DoScrollWait.ContLoop
DoScrollWait.ScrollingDown:
        MOVE.W    (A2),D0                       ; how far the mouse is above the items
        SUB.W     D5,D0
        CMP.W     mdpSlow(A6),D0
        BGT.S     DoScrollWait.DoneWait         ; far: stop the wait
DoScrollWait.ContLoop:
        SUBQ.W    #4,SP
        _TickCount
        CMP.L     (SP)+,D3
        BGT.S     DoScrollWait.loop             ; the time is not over
DoScrollWait.DoneWait:
        MOVE.L    (SP)+,D3
DoScrollWait.NoWait:
        RTS

;---------------------------------------------------------------------------------------------------
; ChkScrollArrows                                                                           $033CB4
;
; Removes an arrow that is not necessary after the scroll, because the last or first item shows now.
; It makes the region of the empty area and the menu rectangle larger by the line of the arrow, and
; erases the region. DrawScrolledItem then draws the item there.
;
; It writes the new edge directly into the rectangle at the start of the region. This is correct
; only because the region is a rectangle.
;
; Name:  Apple, StandardMDEF.a:950
; In:    D6.L  the region of the empty area
;        D7.W  the distance of the scroll, positive = down
;        A2.L  address of the menu rectangle without the arrows
;        TopMenuItem  the new top of item 1
;        AtMenuBottom  the bottom of the last item before the scroll
;        A6.L  frame of the MDEF
; Out:   none. The menu rectangle can be larger by one line
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMDEF.a:950-994
;---------------------------------------------------------------------------------------------------
ChkScrollArrows:
        TST.W     D7
        BGE.S     ChkScrollArrows.ChkScrollDown ; down: the last item cannot come into view
        MOVE.W    D7,D0
        NEG.W     D0
        ADD.W     MFHeight(A6),D0               ; the line of the arrow
        ADD.W     bottom(A2),D0                 ; D0 = the bottom of the menu + one line, because AtMenuBottom does not have its new value
        CMP.W     AtMenuBottom,D0
        BLT.S     ChkScrollArrows.NotLastItem   ; there are more items below
        MOVEA.L   D6,A0
        MOVEA.L   (A0),A0
        MOVE.W    MFHeight(A6),D0
        ADD.W     D0,rgnBBox+bottom(A0)
        ADD.W     D0,bottom(A2)
        MOVE.L    D6,-(SP)
        _EraseRgn
ChkScrollArrows.NotLastItem:
        RTS
ChkScrollArrows.ChkScrollDown:
        MOVE.W    (A2),D0
        SUB.W     MFHeight(A6),D0               ; the line of the arrow
        CMP.W     TopMenuItem,D0
        BGT.S     ChkScrollArrows.NotFirstItem  ; there are more items above
        MOVEA.L   D6,A0
        MOVEA.L   (A0),A0
        MOVE.W    MFHeight(A6),D0
        SUB.W     D0,rgnBBox(A0)
        SUB.W     D0,(A2)
        MOVE.L    D6,-(SP)
        _EraseRgn
ChkScrollArrows.NotFirstItem:
        RTS

;---------------------------------------------------------------------------------------------------
; GetSizes_MDEF                                                                             $033D00
;
; Gets the sizes of the font of the current port, and calculates the height of an item. It also gets
; the width of a space, which is the distance between an icon and the text.
;
; If the system font and the current font are Chicago, the maximum width becomes 2 less. The mark
; column then has 2 points less, and the space for the Command key has 4 points less.
;
; Name:  Apple, StandardMDEF.a:1002 (GetSizes)
; In:    none
; Out:   MAscent(A6), MDescent(A6), MWidMax(A6), MFHeight(A6), mdpSpace(A6)
; Uses:  D0-D2, A0-A2, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1002-1027
;---------------------------------------------------------------------------------------------------
GetSizes_MDEF:
        LEA       MAscent(A6),A2
        MOVE.L    A2,-(SP)
        _GetFontInfo
        MOVE.W    (A2)+,D0                      ; ascent
        ADD.W     (A2)+,D0                      ; + descent
        TST.W     ROM85
        BMI.S     GetSizes_MDEF.last            ; a ROM of 64K does not have SysFontFam
        TST.W     SysFontFam
        BNE.S     GetSizes_MDEF.NotChicago      ; the system font is not Chicago
GetSizes_MDEF.last:
        TST.W     CurFMInput                    ; the family of the last font that a program used
        BNE.S     GetSizes_MDEF.NotChicago      ; not Chicago
        SUBQ.W    #2,(A2)
GetSizes_MDEF.NotChicago:
        ADDQ.W    #2,A2                         ; to the leading
        ADD.W     D0,(A2)                       ; MFHeight = ascent + descent + leading
        SUBQ.L    #2,SP                         ; space for the result
        MOVE.W    #$20,-(SP)                    ; the character: a space
        _CharWidth
        MOVE.W    (SP)+,mdpSpace(A6)
        RTS

;---------------------------------------------------------------------------------------------------
; GetIconSize                                                                               $033D32
;
; Gives the size of the icon of an item: 32 by 32 points, or half of that for a small icon or a
; reduced icon. An item with a script number has no icon.
;
; With Color QuickDraw, the routine first looks for a color icon, and gives its size.
;
; Name:  Apple, StandardMDEF.a:1035
; In:    A1.L  the 4 property bytes of the item
;        A6.L  frame of the MDEF
; Out:   D1.L  height in the high word, width in the low word. 0 = no icon
; Uses:  D0, D1, A0, and what ResErrProc changes
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1035-1088
;---------------------------------------------------------------------------------------------------
GetIconSize:
        CMPI.B    #scriptMenuCmd,itemCmd(A1)
        BEQ.S     GetIconSize.noIcon            ; the icon byte is a script number
        TST.B     itemIcon(A1)
        BNE.S     GetIconSize.hasIcon
GetIconSize.noIcon:
        MOVEQ     #0,D1
        RTS
GetIconSize.hasIcon:
        TST.B     mdpOnColor(A6)
        BEQ.S     GetIconSize.noColor           ; no color: always so in this machine
        SUBQ.L    #4,SP
        MOVE.L    #'cicn',-(SP)
        MOVE.W    #$100,D0                      ; the icons of menus have the IDs from 257
        MOVE.B    itemIcon(A1),D0
        MOVE.W    D0,-(SP)
        _GetResource
        MOVE.L    (SP)+,D1
        BEQ.S     GetIconSize.noColor           ; there is no color icon
        MOVE.L    D1,-(SP)
        _LoadResource                           ; the data must be in memory, also if ResLoad is 0
        MOVEA.L   D1,A0
        MOVEA.L   (A0),A0
        MOVE.L    iconPMap+bounds+bottom(A0),D1
        SUB.L     iconPMap+bounds(A0),D1
        BRA.S     GetIconSize.testShrunk
GetIconSize.noColor:
        MOVE.L    #$200020,D1                   ; 32 by 32
GetIconSize.testShrunk:
        CMPI.B    #altMenuCmd1,itemCmd(A1)      ; a reduced icon: an 'ICON' in 16 by 16 points
        BEQ.S     GetIconSize.smaller
        CMPI.B    #altMenuCmd2,itemCmd(A1)      ; a small icon, 'SICN'
        BNE.S     GetIconSize.exit
GetIconSize.smaller:
        LSR.L     #1,D1                         ; half of the 2 words
        BCLR      #$F,D1                        ; if the height is odd, its bit goes into the width
GetIconSize.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; GetItemHeightA4                                                                           $033D8E
;
; Gives the height of an item, as GetItemHeight, but with the properties in A4. It keeps A1.
;
; Name:  Apple, StandardMDEF.a:1098
; In:    A4.L  the 4 property bytes of the item
; Out:   D0.W  the height
;        D1.L  as from GetItemHeight
; Uses:  D0, D1, A0, and what ResErrProc changes
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1098-1103
;---------------------------------------------------------------------------------------------------
GetItemHeightA4:
        MOVEM.L   A1,-(SP)
        MOVEA.L   A4,A1
        BSR.S     GetItemHeight
        MOVEM.L   (SP)+,A1
        RTS

;---------------------------------------------------------------------------------------------------
; GetItemHeight                                                                             $033D9C
;
; Gives the height of an item: that of a line of text, or that of its icon and 4 points if this is
; more.
;
; Name:  Apple, StandardMDEF.a:1113
; In:    A1.L  the 4 property bytes of the item
;        MFHeight(A6).W  height of a line of text
; Out:   D0.W  the height
;        D1.L  width of the icon in the high word, or 0. Its height + 4 in the low word
; Uses:  D0, D1, A0, and what ResErrProc changes
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1113-1156
;---------------------------------------------------------------------------------------------------
GetItemHeight:
        BSR.S     GetIconSize
        SWAP      D1                            ; the height of the icon in the low word
        MOVE.W    MFHeight(A6),D0
        ADDQ.W    #4,D1
        CMP.W     D0,D1
        BLT.S     GetItemHeight.fontLarger      ; the text is higher
        MOVE.W    D1,D0
GetItemHeight.fontLarger:
        RTS

;---------------------------------------------------------------------------------------------------
; EnableTest                                                                                $033DAE
;
; Tells if an item is enabled. Bit 0 of menuEnable is for the full menu, and the bits 1 to 31 are
; for the items. The items above 31 have no bit, thus only bit 0 counts for them. A line between
; items is never enabled.
;
; Name:  Apple, StandardMDEF.a:1237
; In:    A3.L  menu handle
;        D4.W  item number
; Out:   Z flag  set = not enabled
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1237-1251
; Doc:   Inside Macintosh V-235, "Enable and Disable"
;---------------------------------------------------------------------------------------------------
EnableTest:
        MOVEA.L   (A3),A0
        MOVE.L    menuEnable(A0),D0
        CMPI.W    #$1F,D4
        BGT.S     EnableTest.menu               ; no bit for this item
        BTST      D4,D0
        BEQ.S     EnableTest.ETDONE             ; the item is not enabled
EnableTest.menu:
        BTST      #0,D0
        BEQ.S     EnableTest.ETDONE             ; the menu is not enabled
        MOVE.W    D4,D0
        BSR.W     GetItemRecord_MDEF
        BSR.W     IsDash                        ; the Z flag is set for a line
EnableTest.ETDONE:
        RTS

;---------------------------------------------------------------------------------------------------
; InvertItem                                                                                $033DD0
;
; Puts the highlight on an item, removes it, or draws an item after a scroll. It finds the position
; of the item from the heights of the items before it.
;
; In this machine, it usually inverts the points of the item: the same step puts the highlight on
; and removes it. After a scroll, it erases and draws the item. It also draws again if the old item
; has a submenu, because the closed submenu can leave wrong points there (StandardMDEF.a:1329-1334).
; With Color QuickDraw, it always draws the item again, because the highlight exchanges 2 colors.
;
; The routine compares only the low byte of the number, thus for item 257 it finds item 1. The
; source of 1994 compares the full word (StandardMDEF.a:1273).
;
; Name:  Apple, StandardMDEF.a:1261
; In:    A3.L  menu handle
;        D0.W  item number, 0 = do nothing. For a number after the last item it does nothing too
;        mdpInvert(A6).W  not 0 = with the highlight, only if the routine draws the item
;        mdpScroll(A6).W  not 0 = draw the item
;        mdpSubItem(A6).W  not 0 = draw the item
; Out:   none. It changes TempRect
; Uses:  D0-D2, A0, A1, and what ResErrProc and the grafProcs of the port change, but not D3 and D4
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1261-1372
;---------------------------------------------------------------------------------------------------
InvertItem:
        MOVEM.L   D3-D4,-(SP)
        MOVE.W    D0,D3                         ; D3 = the item number
        BEQ.W     InvertItem.INVERTDONE         ; no item
        MOVE.W    TopMenuItem,D2                ; D2 = the top of the item
        MOVEQ     #1,D4
InvertItem.IILOOP:
        MOVE.W    D4,D0
        MOVEA.L   (A3),A0
        BSR.W     GetItemRecord_MDEF
        BEQ.W     InvertItem.INVERTDONE         ; no such item
        BSR.S     GetItemHeight
        CMP.B     D3,D4                         ; only the low byte
        BEQ.S     InvertItem.GOINVERT
        ADD.W     D0,D2
        ADDQ.W    #1,D4
        BRA.S     InvertItem.IILOOP
InvertItem.GOINVERT:
        MOVE.B    1(A0),D1                      ; the first character. Nothing uses it
        LEA       TempRect,A0
        MOVEA.L   MMENURECT(A6),A1
        MOVE.L    (A1)+,(A0)                    ; the left and right sides of the menu
        MOVE.L    (A1),botRight(A0)
        MOVE.W    D2,top(A0)
        ADD.W     D0,D2
        MOVE.W    D2,bottom(A0)
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVE.W    #srcOr,-(SP)
        _TextMode
        ; Set the clip region to the item, but only its part in the menu rectangle and in the port.
        SUBQ.W    #4,SP                         ; the old clip region stays on the stack
        _NewRgn
        MOVE.L    (SP),-(SP)
        _GetClip
        SUBQ.W    #2,SP                         ; space for the result
        MOVE.L    MMENURECT(A6),-(SP)
        PEA       TempRect
        PEA       mdpArrowRect(A6)
        _SectRect
        ADDQ.W    #2,SP                         ; ignore the result
        SUBQ.W    #4,SP
        MOVE.L    SP,-(SP)
        _GetPort
        MOVEA.L   (SP)+,A0
        SUBQ.W    #2,SP
        PEA       portRect(A0)
        PEA       mdpArrowRect(A6)
        PEA       mdpArrowRect(A6)
        _SectRect
        ADDQ.W    #2,SP
        PEA       mdpArrowRect(A6)
        _ClipRect
        TST.W     mdpScroll(A6)
        BNE.S     InvertItem.DoRedraw           ; after a scroll: draw
        TST.W     mdpOnColor(A6)
        BNE.S     InvertItem.DoRedraw           ; Color QuickDraw: draw
        TST.W     mdpSubItem(A6)
        BNE.S     InvertItem.DoRedraw           ; the old item has a submenu: draw
        PEA       TempRect
        _InverRect
        BRA.S     InvertItem.RedrawDone
        ; Erase the item in the background color.
InvertItem.DoRedraw:
        BSR.W     SaveCurrentColors_MDEF
        MOVE.W    #mctRGB2,mdpColorPart(A6)     ; of no importance: only the background counts
        BSR.W     SetColors
        PEA       TempRect
        _EraseRect
        BSR.W     ResetPreviousColors_MDEF
        ; Draw the item again.
        LEA       TempRect,A0
        MOVE.W    (A0),D3
        ADD.W     MAscent(A6),D3                ; D3 = the baseline
        BSR.W     DrawTheItem
InvertItem.RedrawDone:
        MOVE.L    (SP),-(SP)                    ; the old clip region
        _SetClip
        _DisposRgn
        MOVEM.L   (SP)+,D3-D7/A2-A4
InvertItem.INVERTDONE:
        MOVEM.L   (SP)+,D3-D4
        RTS

;---------------------------------------------------------------------------------------------------
; GrayRect                                                                                  $033EA6
;
; Makes a rectangle gray: it paints the background color over half of the points.
;
; Name:  Apple, StandardMDEF.a:1382
; In:    A0.L  rectangle
;        A3.L  menu handle
;        D4.W  item number, only for color
;        mdpInvert(A6).W  not 0 = the 2 colors change places
;        (A5).L  address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1382-1398
;---------------------------------------------------------------------------------------------------
GrayRect:
        MOVE.L    A0,-(SP)                      ; for _PaintRect
        MOVEA.L   (A5),A0
        PEA       gray(A0)
        _PenPat
        MOVE.W    #patBic,-(SP)                 ; clear the points where the pattern is black
        _PenMode
        MOVE.W    #mctRGB2,mdpColorPart(A6)
        BSR.W     SetColors
        _PaintRect
        _PenNormal
        RTS

;---------------------------------------------------------------------------------------------------
; TweakPos                                                                                  $033EC6
;
; Gives a part of an item, such as the mark or the icon, its horizontal position. The free space for
; the remaining parts becomes smaller. For text from right to left, the parts go to the right side.
;
; Name:  Apple, StandardMDEF.a:1406
; In:    D0.W  width of the part
;        D5.W  left side of the free space
;        D6.W  right side of the free space
; Out:   D2.W  position of the part
;        D5.W, D6.W  the new free space
; Uses:  D2, D5, D6
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1406-1415
;---------------------------------------------------------------------------------------------------
TweakPos:
        MOVE.W    D5,D2
        ADD.W     D0,D5
        TST.B     TESysJust+1
        BPL.S     TweakPos.exit                 ; from left to right
        SUB.W     D0,D6
        SUB.W     D0,D5                         ; put the left side back
        MOVE.W    D6,D2
TweakPos.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; DrawScrolledItem                                                                          $033ED8
;
; Draws the item that comes into view after a scroll. This is faster than to draw all items of the
; menu. An item with an icon is higher than one step of the scroll. Thus the routine also draws the
; item next to it, on the side of the other items. InvertItem limits the change to the item and
; to the menu rectangle.
;
; Name:  Apple, StandardMDEF.a:1447
; In:    D4.W  the new top of item 1
;        D7.W  the distance of the scroll, positive = down
;        A2.L  address of the menu rectangle without the arrows
;        A3.L  menu handle
;        A6.L  frame of the MDEF
; Out:   none. It changes TempRect
; Uses:  D0-D4, A0, A1, and what ResErrProc and the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1447-1511
;---------------------------------------------------------------------------------------------------
DrawScrolledItem:
        MOVE.W    D4,D2                         ; D2 = the bottom of the item before item D4
        MOVEQ     #1,D4
        TST.W     D7
        BGE.S     DrawScrolledItem.ScrollingDown ; down
        ; D3 = a position in the empty area: 1 point from the edge of the menu.
        MOVE.W    bottom(A2),D3
        SUBQ.W    #1,D3
        BRA.S     DrawScrolledItem.Loop
DrawScrolledItem.ScrollingDown:
        MOVE.W    (A2),D3
        ADDQ.W    #1,D3
DrawScrolledItem.Loop:
        MOVEA.L   (A3),A0
        MOVE.W    D4,D0
        BSR.W     GetItemRecord_MDEF
        BEQ.S     DrawScrolledItem.LastItemSel  ; after the last item
        BSR.W     GetItemHeight
        ADD.W     D0,D2
        CMP.W     D3,D2
        BGT.S     DrawScrolledItem.GotSel       ; this item is at the position
        ADDQ.W    #1,D4
        BRA.S     DrawScrolledItem.Loop
DrawScrolledItem.LastItemSel:
        SUBQ.W    #1,D4                         ; the last item
DrawScrolledItem.GotSel:
        MOVE.W    D4,D0
        MOVE.W    #1,mdpScroll(A6)              ; InvertItem draws the item
        BSR.W     InvertItem
        TST.W     D7
        BGE.S     DrawScrolledItem.ScrollingDown2 ; down
        SUBQ.W    #1,D4                         ; the item above. Before item 1, InvertItem gets 0 and does nothing
        MOVE.W    D4,D0
        BSR.W     InvertItem
        BRA.S     DrawScrolledItem.NoItemSel
DrawScrolledItem.ScrollingDown2:
        ADDQ.W    #1,D4                         ; the item below
        MOVE.W    D4,D0
        BSR.W     InvertItem
DrawScrolledItem.NoItemSel:
        CLR.W     mdpScroll(A6)
        RTS

;---------------------------------------------------------------------------------------------------
; DoDrawMsg                                                                                 $033F2E
;
; For message 0. It draws the items of a menu, and an arrow in its first or last line if there are
; more items. The box of the menu is there already: SaveBitsBar of the MBDF draws it.
;
; Name:  Apple, StandardMDEF.a:1526
; In:    MMENURECT(A6).L  address of the menu rectangle
;        A3.L  menu handle, locked
;        TopMenuItem  top of item 1
; Out:   AtMenuBottom  bottom of the last item
;        mbUglyScroll  0, in the block of MBSaveLoc
; Uses:  D0-D2, A0-A2, and what ResErrProc and the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1526-1561
;---------------------------------------------------------------------------------------------------
DoDrawMsg:
        BSR.W     GetSizes_MDEF
        MOVEA.L   MMENURECT(A6),A0              ; nothing uses this address
        CLR.W     AtMenuBottom
        MOVEA.L   MBSaveLoc,A0
        MOVEA.L   (A0),A0
        CLR.W     mbUglyScroll(A0)              ; no scroll in this menu yet: see DoChooseMsg
        BSR.S     DrawMenu
        BSR.S     ChkScrollIndic
        RTS

;---------------------------------------------------------------------------------------------------
; DrawMenu                                                                                  $033F4A
;
; Draws all the items of a menu, from the position in TopMenuItem. The clip region stops the items
; that are out of the rectangle.
;
; Name:  Apple, StandardMDEF.a:1567
; In:    A3.L  menu handle, locked
;        MMENURECT(A6).L  address of the menu rectangle, for the left and right sides
;        TopMenuItem  top of item 1
; Out:   AtMenuBottom  end of the last item
; Uses:  D0-D2, A0, A1, and what ResErrProc and the grafProcs of the port change. It changes
;        TempRect
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1567-1608
;---------------------------------------------------------------------------------------------------
DrawMenu:
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVEQ     #1,D4
        MOVE.W    TopMenuItem,D3                ; D3 = the baseline of the item
        ADD.W     MAscent(A6),D3
        CLR.L     -(SP)                         ; style 0 and font 0: one long for the two arguments
        _TextFace
        _TextFont
        MOVE.W    #srcOr,-(SP)
        _TextMode
        ; One item. A0 = the menu rectangle. DrawTheItem sets the other registers.
DrawMenu.DRAW1MLOOP:
        MOVEA.L   MMENURECT(A6),A0              ; each item
        BSR.W     DrawTheItem
        BEQ.S     DoneDraw                      ; after the last item
        CMPI.B    #scriptMenuCmd,itemCmd(A4)
        BEQ.S     DrawMenu.add                  ; a script number, not an icon
        ; Go to the baseline of the subsequent item.
        TST.B     itemIcon(A4)
        BEQ.S     DrawMenu.add                  ; no icon
        MOVE.W    D7,D0                         ; add the other half of the difference
        LSR.W     #1,D0
        SUB.W     D0,D7
        ADD.W     D7,D3
DrawMenu.add:
        ADD.W     MFHeight(A6),D3
        ADDQ.W    #1,D4
        BRA.S     DrawMenu.DRAW1MLOOP
DoneDraw:
        SUB.W     MAscent(A6),D3                ; from the baseline to the top
        MOVE.W    D3,AtMenuBottom
        MOVEM.L   (SP)+,D3-D7/A2-A4
        RTS

;---------------------------------------------------------------------------------------------------
; ChkScrollIndic                                                                            $033F98
;
; Draws the arrow at the bottom if there are items below the menu rectangle, and the arrow at the
; top if there are items above it.
;
; Name:  Apple, StandardMDEF.a:1615
; In:    MMENURECT(A6).L  address of the menu rectangle
;        AtMenuBottom  the bottom of the last item
;        TopMenuItem  top of item 1
;        A3.L  menu handle
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1615-1627
;---------------------------------------------------------------------------------------------------
ChkScrollIndic:
        MOVEA.L   MMENURECT(A6),A0
        MOVE.W    AtMenuBottom,D0
        CMP.W     bottom(A0),D0
        BLE.S     ChkScrollIndic.CkUpIndic      ; no items below
        BSR.S     BlitDownScrollIndic
ChkScrollIndic.CkUpIndic:
        MOVEA.L   MMENURECT(A6),A0
        MOVE.W    TopMenuItem,D0
        CMP.W     top(A0),D0
        BGE.S     ChkScrollIndic.DoneChk        ; no items above
        BSR.S     BlitUpScrollIndic
ChkScrollIndic.DoneChk:
        RTS

;---------------------------------------------------------------------------------------------------
; BlitDownScrollIndic                                                                       $033FB8
;
; Draws the arrow for more items below, in the last line of the menu rectangle. It continues in
; DoTheBlit.
;
; Name:  Apple, StandardMDEF.a:1637
; In:    A0.L  the menu rectangle
;        A3.L  menu handle
;        A6.L  frame of the MDEF
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1637-1647
;---------------------------------------------------------------------------------------------------
BlitDownScrollIndic:
        MOVEM.L   D4/A3-A4,-(SP)
        MOVE.W    bottom(A0),mdpArrowRect+bottom(A6)
        MOVE.W    bottom(A0),mdpArrowRect(A6)
        MOVE.W    MFHeight(A6),D0
        SUB.W     D0,mdpArrowRect(A6)           ; top = bottom - one line
        MOVE.W    left(A0),mdpArrowRect+left(A6)
        MOVE.W    right(A0),mdpArrowRect+right(A6)
        LEA       DownArrow(PC),A4
        BRA.S     DoTheBlit

;---------------------------------------------------------------------------------------------------
; BlitUpScrollIndic                                                                         $033FE2
;
; Draws the arrow for more items above, in the first line of the menu rectangle.
;
; DoTheBlit, at the end of the routine, draws one of the 2 arrows. It erases the line, makes a
; BitMap record in the heap for the picture in the ROM, and copies the picture. Its position is
; MWidMax points from the left side. The picture has 16 by 16 points. Its size on the screen is the
; height of a line, but at least 16 points. With a font that has higher lines, the arrow becomes
; larger. Apple's source of 1994 takes the smaller number (StandardMDEF.a:1693-1698), as
; BlitHierArrow does here.
;
; There is a fault: no test tells if _NewHandle gave memory. Without it, the code uses the long at
; address 0 as the address of the record.
;
; Name:  Apple, StandardMDEF.a:1649
; In:    A0.L  the menu rectangle
;        A3.L  menu handle
;        A6.L  frame of the MDEF
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1649-1682
;---------------------------------------------------------------------------------------------------
BlitUpScrollIndic:
        MOVEM.L   D4/A3-A4,-(SP)
        MOVE.W    top(A0),mdpArrowRect(A6)
        MOVE.W    top(A0),mdpArrowRect+bottom(A6)
        MOVE.W    MFHeight(A6),D0
        ADD.W     D0,mdpArrowRect+bottom(A6)    ; bottom = top + one line
        MOVE.W    left(A0),mdpArrowRect+left(A6)
        MOVE.W    right(A0),mdpArrowRect+right(A6)
        LEA       UpArrow(PC),A4
DoTheBlit:
        BSR.W     SaveCurrentColors_MDEF        ; A4 = the picture
        MOVE.W    #-1,D4                        ; for color: no item, thus the colors of the menu
        MOVE.W    #mctRGB2,mdpColorPart(A6)
        BSR.W     SetColors
        PEA       mdpArrowRect(A6)
        _EraseRect
        MOVEQ     #$E,D0                        ; the size of a BitMap record
        _NewHandle
        _HLock                                  ; A3 keeps its address
        MOVEA.L   (A0),A3
        MOVE.W    #2,rowBytes(A3)
        CLR.L     bounds(A3)
        MOVE.L    #$100010,bounds+bottom(A3)    ; 16 by 16
        MOVE.L    A4,baseAddr(A3)               ; the picture is in the ROM
        ; The rectangle of the arrow: MWidMax points from the left side. Its 2 sides are the height
        ; of a line, but at least 16.
        MOVE.W    MWidMax(A6),D0
        ADD.W     mdpArrowRect+left(A6),D0
        MOVE.W    D0,mdpArrowRect+left(A6)
        MOVE.W    D0,mdpArrowRect+right(A6)
        MOVEQ     #16,D0
        CMP.W     MFHeight(A6),D0
        BGE.S     BlitUpScrollIndic.size        ; a line has 16 points or less
        MOVE.W    MFHeight(A6),D0
BlitUpScrollIndic.size:
        ADD.W     D0,mdpArrowRect+right(A6)
        MOVE.W    mdpArrowRect(A6),mdpArrowRect+bottom(A6)
        ADD.W     D0,mdpArrowRect+bottom(A6)
        SUBQ.W    #4,SP
        MOVE.L    SP,-(SP)
        _GetPort
        MOVEA.L   (SP)+,A0
        MOVE.L    A3,-(SP)                      ; source
        PEA       portBits(A0)                  ; destination
        PEA       bounds(A3)
        PEA       mdpArrowRect(A6)
        MOVE.W    #srcOr,-(SP)
        CLR.L     -(SP)                         ; no mask region
        _CopyBits
        MOVEA.L   A3,A0
        _RecoverHandle                          ; the handle from the address
        _DisposHandle
        MOVEM.L   (SP)+,D4/A3-A4
        BSR.W     ResetPreviousColors_MDEF
        RTS

;---------------------------------------------------------------------------------------------------
; IsDash                                                                                    $034092
;
; Tells if an item is a line between items: its text starts with '-', and it has no icon and no
; command key. An item with a script number is not a line, because its command byte is not 0.
;
; Name:  Apple, StandardMDEF.a:1806
; In:    A0.L  text of the item
;        A1.L  its 4 property bytes
; Out:   Z flag  set = it is a line
; Uses:  none
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1806-1814
;---------------------------------------------------------------------------------------------------
IsDash:
        CMPI.B    #'-',1(A0)
        BNE.S     IsDash.NoDash
        TST.B     itemIcon(A1)
        BNE.S     IsDash.NoDash
        TST.B     itemCmd(A1)
IsDash.NoDash:
        RTS

;---------------------------------------------------------------------------------------------------
; DrawTheItem                                                                               $0340A4
;
; Draws one item. An item has, from left to right: the mark, the icon, the text, and the Command
; symbol with its key. If TESysJust is negative, the parts go from right to left. At the end the
; routine makes the item gray if it is not enabled. A line between items is one gray line. With
; Color QuickDraw, each part has its own color.
;
; The command character can have a special meaning. With hMenuCmd, the item has a submenu, and the
; mark byte is its number. The routine then draws an arrow in place of the key. With scriptMenuCmd,
; the icon byte is the number of a script, and the text gets the font of this script. With $1D, the
; icon is reduced to 16 by 16 points. With $1E, the icon is a small icon, a 'SICN' resource.
;
; Name:  Apple, StandardMDEF.a:1854
; In:    D3.W  the baseline of the item, if it has no icon
;        D4.W  item number
;        A0.L  a rectangle with the left and right sides of the menu
;        A3.L  menu handle, locked
;        mdpInvert(A6).W  not 0 = with the highlight
;        (A5).L  address of the QuickDraw globals
; Out:   Z flag  set = there is no such item
;        D3.W  the baseline of the item. With an icon, this is lower by one half of D7
;        D5.W, D6.W  the free space that the text gets
;        D7.W  the rows more that an item with an icon has. Without an icon, D7 does not change
;        A4.L  the 4 property bytes of the item
; Uses:  D0-D3, D5-D7, A0-A2, A4, and what ResErrProc and the grafProcs of the port change. It
;        changes
;        TempRect
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1854-2319
;---------------------------------------------------------------------------------------------------
DrawTheItem:
        MOVE.W    left(A0),D5                   ; D5 and D6 = the left and right sides of the free space
        MOVE.W    right(A0),D6
        MOVE.W    D4,D0
        MOVEA.L   (A3),A0
        BSR.W     GetItemRecord_MDEF
        BEQ.W     DrawTheItem.NoDrawItem        ; there is no such item: the Z flag is set
        MOVEA.L   A0,A2                         ; A2 = the text
        MOVEA.L   A1,A4                         ; A4 = the properties
        BSR.W     SaveCurrentColors_MDEF
        MOVEA.L   A2,A0
        MOVEA.L   A4,A1
        BSR.S     IsDash
        BNE.S     DrawTheItem.NotDash           ; not a line
DrawDash:
        ; DrawDash (Apple, StandardMDEF.a:1880): a line between items. A gray line goes through the
        ; middle of the item, from side to side.
        MOVE.W    #mctRGB2,mdpColorPart(A6)
        BSR.W     SetColors
        MOVEA.L   (A5),A0
        PEA       gray(A0)
        _PenPat
        MOVE.W    D3,-(SP)                      ; keep the baseline
        MOVE.W    D5,-(SP)                      ; horizontal position for _MoveTo
        MOVE.W    MFHeight(A6),D0
        LSR.W     #1,D0                         ; half of the height, from the top of the item
        SUB.W     MAscent(A6),D0
        ADD.W     D0,D3
        MOVE.W    D3,-(SP)
        _MoveTo
        MOVE.W    D6,-(SP)                      ; to the right side
        MOVE.W    D3,-(SP)
        _LineTo
        MOVE.W    (SP)+,D3                      ; the baseline
        _PenNormal
        BRA.W     DoneDrawItem
        ; An item with text. D5 = the left side of the first part.
DrawTheItem.NotDash:
        ADDQ.W    #2,D5
        CMPI.B    #scriptMenuCmd,itemCmd(A4)
        BEQ.S     DrawTheItem.DrawMark          ; the icon byte is a script number
        MOVE.B    itemIcon(A4),D0
        BEQ.S     DrawTheItem.DrawMark          ; no icon
        BSR.W     GetItemHeightA4               ; D0 = the height of the item
        SUB.W     MFHeight(A6),D0
        MOVE.W    D0,D7                         ; D7 = the difference
        LSR.W     #1,D0
        ADD.W     D0,D3                         ; the text is in the middle
        ; The mark. Its column is there also if the item has no mark.
DrawTheItem.DrawMark:
        MOVE.W    MWidMax(A6),D0
        BSR.W     TweakPos
        CMPI.B    #hMenuCmd,itemCmd(A4)
        BEQ.S     DrawTheItem.CHKDRAWICON       ; the mark byte is the number of the submenu
        TST.B     itemMark(A4)
        BEQ.S     DrawTheItem.CHKDRAWICON       ; no mark
        MOVE.W    D2,-(SP)
        MOVE.W    D3,-(SP)
        _MoveTo
        MOVE.W    #mctRGB1,mdpColorPart(A6)     ; for color: the color of the mark
        BSR.W     SetColors
        CLR.W     D0
        MOVE.B    itemMark(A4),D0
        MOVE.W    D0,-(SP)
        _DrawChar
        ; The icon.
DrawTheItem.CHKDRAWICON:
        MOVEA.L   A4,A1
        BSR.W     GetIconSize                   ; D1 = its height and width
        TST.L     D1
        BEQ.W     DrawTheItem.DrawCmdChar       ; no icon
        LEA       TempRect,A0
        MOVE.L    A0,-(SP)                      ; the first argument of PlotItemIcon, or of _PlotCIcon
        MOVE.L    D1,-(SP)
        ; The top of the icon = the top of the item + 2.
        MOVE.W    D3,D1
        MOVE.W    D7,D0
        LSR.W     #1,D0
        SUB.W     D0,D1
        SUB.W     MAscent(A6),D1
        ADDQ.W    #2,D1
        MOVE.L    (SP)+,D0                      ; D0 = the size of the icon
        MOVE.W    D1,(A0)+                      ; top
        MOVE.W    D5,D2                         ; from left to right: at the left side of the free space
        TST.B     TESysJust+1
        BPL.S     DrawTheItem.LeftRight         ; from left to right
        MOVE.W    D6,D2                         ; at the right side
        SUB.W     D0,D2
DrawTheItem.LeftRight:
        MOVE.W    D2,(A0)+                      ; left
        MOVE.L    -4(A0),(A0)                   ; bottom and right start with the same values
        ADD.L     D0,(A0)                       ; + the height and the width
        ADD.W     mdpSpace(A6),D0               ; the icon and a space
        BSR.W     TweakPos
        TST.B     mdpOnColor(A6)
        BEQ.S     DrawTheItem.DoPlotIcon        ; no color: always so in this machine
        SUBQ.W    #4,SP
        MOVE.W    #$100,D0
        MOVE.B    itemIcon(A4),D0
        MOVE.W    D0,-(SP)
        _GetCIcon
        MOVE.L    (SP)+,mdpIcon(A6)
        BEQ.S     DrawTheItem.DoPlotIcon        ; no color icon
        CMPI.W    #4,mdpDepth(A6)
        BLT.S     DrawTheItem.fewColors
        PEA       RGBBlack
        _RGBForeColor
        PEA       RGBWhite
        _RGBBackColor
        BRA.S     DrawTheItem.plot
DrawTheItem.fewColors:
        PEA       RGBBlack
        PEA       RGBWhite
        TST.W     mdpInvert(A6)
        BNE.S     DrawTheItem.inverted
        _RGBBackColor
        _RGBForeColor
        BRA.S     DrawTheItem.plot
DrawTheItem.inverted:
        _RGBForeColor                           ; white
        _RGBBackColor                           ; black
DrawTheItem.plot:
        MOVE.L    mdpIcon(A6),-(SP)
        _PlotCIcon
        MOVE.L    mdpIcon(A6),-(SP)
        _DisposCIcon
        BRA.S     DrawTheItem.DrawCmdChar
        ; An icon in black and white. A 'SICN' has 16 by 16 points and an 'ICON' has 32 by 32.
DrawTheItem.DoPlotIcon:
        CMPI.B    #altMenuCmd2,itemCmd(A4)
        BNE.S     DrawTheItem.blackIcon         ; not a small icon
        CLR.L     -(SP)                         ; space for the handle
        MOVE.L    #'SICN',-(SP)
        BRA.S     DrawTheItem.get
DrawTheItem.blackIcon:
        CLR.L     -(SP)                         ; space for the handle
        MOVE.L    #'ICON',-(SP)
DrawTheItem.get:
        MOVE.W    #$100,D0
        MOVE.B    itemIcon(A4),D0
        MOVE.W    D0,-(SP)
        _GetResource                            ; the handle stays on the stack for PlotItemIcon
        MOVE.L    #$100010,D0                   ; a small icon: 16 by 16
        MOVEQ     #2,D1                         ; and 2 bytes in a row
        CMPI.B    #altMenuCmd2,itemCmd(A4)
        BEQ.S     DrawTheItem.plotIcon
        ADD.L     D0,D0                         ; 32 by 32
        ADD.L     D1,D1                         ; and 4 bytes in a row
DrawTheItem.plotIcon:
        MOVE.L    D0,-(SP)
        MOVE.W    D1,-(SP)
        MOVE.W    #mctRGB2,mdpColorPart(A6)
        BSR.W     SetColors
        BSR.W     PlotItemIcon
        ; The command key: at the right, or at the left for text from right to left.
DrawTheItem.DrawCmdChar:
        TST.B     itemCmd(A4)
        BEQ.S     DrawTheItem.DRAWITEXT         ; no command key
        CMPI.B    #scriptMenuCmd,itemCmd(A4)
        BEQ.S     DrawTheItem.DRAWITEXT         ; not a key
        CMPI.B    #altMenuCmd1,itemCmd(A4)
        BEQ.S     DrawTheItem.DRAWITEXT         ; a reduced icon: not a key
        CMPI.B    #altMenuCmd2,itemCmd(A4)
        BEQ.S     DrawTheItem.DRAWITEXT         ; a small icon: not a key
        MOVE.W    #mctRGB3,mdpColorPart(A6)
        BSR.W     SetColors
        MOVE.W    MWidMax(A6),D0
        ADD.W     D0,D0                         ; space for two characters
        SUB.W     D0,D6
        MOVE.W    D6,-(SP)
        TST.B     TESysJust+1
        BPL.S     DrawTheItem.drawkey           ; from left to right
        ADDQ.W    #2,D5                         ; from right to left: the key is at the left
        MOVE.W    D5,(SP)                       ; replace the position on the stack
        ADD.W     D0,D5
        ADD.W     D0,D6                         ; put the right side back
DrawTheItem.drawkey:
        MOVE.W    D3,-(SP)                      ; vertical position
        _MoveTo
        CMPI.B    #hMenuCmd,itemCmd(A4)
        BNE.S     DrawTheItem.DoCmdKey
        BSR.W     BlitHierArrow                 ; the arrow of a submenu
        BRA.S     DrawTheItem.DRAWITEXT
DrawTheItem.DoCmdKey:
        MOVE.B    TESysJust+1,D1
        EXT.W     D1
        BNE.S     DrawTheItem.JustifiedCmd      ; not 0: the key comes before the symbol
        MOVE.W    #commandMark,-(SP)            ; the Command symbol
        _DrawChar
        CLR.W     D0
        MOVE.B    itemCmd(A4),D0                ; the key
        MOVE.W    D0,-(SP)
        _DrawChar
        BRA.S     DrawTheItem.DRAWITEXT
DrawTheItem.JustifiedCmd:
        CLR.W     D0
        MOVE.B    itemCmd(A4),D0
        MOVE.W    D0,-(SP)
        _DrawChar
        MOVE.W    #commandMark,-(SP)
        _DrawChar
DrawTheItem.DRAWITEXT:
        MOVE.W    #mctRGB2,mdpColorPart(A6)
        BSR.W     SetColors
        CLR.W     D0
        MOVE.B    itemStyle(A4),D0
        MOVE.W    D0,-(SP)
        _TextFace
        CMPI.B    #scriptMenuCmd,itemCmd(A4)
        BNE.S     DrawTheItem.where
        MOVE.B    itemIcon(A4),D0               ; the script number
        BSR.W     SetScriptFont                 ; the font of the script
DrawTheItem.where:
        MOVE.B    TESysJust+1,D1
        EXT.W     D1
        BNE.S     DrawTheItem.DrawIntl          ; not left: _TextBox must align the text
        MOVE.W    D5,-(SP)
        MOVE.W    D3,-(SP)
        _MoveTo
        MOVE.L    A2,-(SP)
        _DrawString
        BRA.S     DrawTheItem.plain
DrawTheItem.DrawIntl:
        LEA       TempRect,A0
        SUBQ.W    #1,D5                         ; Apple: "textBox indents by one" (StandardMDEF.a:2249)
        MOVE.W    D3,(A0)
        MOVE.W    MAscent(A6),D0
        SUB.W     D0,(A0)+                      ; top
        MOVE.W    D5,(A0)+                      ; left
        MOVE.W    D3,(A0)
        MOVE.W    MDescent(A6),D0
        ADD.W     D0,(A0)+                      ; bottom
        MOVE.W    D6,(A0)                       ; right
        MOVEQ     #0,D0
        MOVE.B    (A2)+,D0                      ; the length
        MOVE.L    A2,-(SP)                      ; the characters
        MOVE.L    D0,-(SP)
        PEA       TempRect
        MOVE.W    D1,-(SP)                      ; the alignment
        _TextBox
DrawTheItem.plain:
        CLR.L     -(SP)                         ; style 0 and font 0
        _TextFace
        _TextFont
        ; Make the item gray if it is not enabled.
        BSR.W     EnableTest
        BNE.S     DoneDrawItem                  ; enabled
        BSR.S     BitClearItem
DoneDrawItem:
        BSR.W     ResetPreviousColors_MDEF
        MOVEQ     #1,D0                         ; clears the Z flag: the item is there
DrawTheItem.NoDrawItem:
        RTS

;---------------------------------------------------------------------------------------------------
; BitClearItem                                                                              $03431A
;
; Makes an item gray that DrawTheItem drew.
;
; There is a fault: the routine does not look for scriptMenuCmd. For an item with a script number,
; it takes this number as an icon, and adds one half of D7 to the position. D7 then has the value of
; an earlier item with an icon, or of the caller. Thus the gray area can be too low.
;
; Name:  Apple, StandardMDEF.a:2328
; In:    D3.W  the baseline of the item
;        D4.W  item number
;        D7.W  the rows more of an item with an icon
;        A3.L  menu handle
;        A4.L  the 4 property bytes of the item
;        A6.L  frame of the MDEF
; Out:   none. It changes TempRect
; Uses:  D0-D2, A0, A1, and what ResErrProc and the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMDEF.a:2328-2355
;---------------------------------------------------------------------------------------------------
BitClearItem:
        MOVEM.L   D3/D7,-(SP)
        ; Go to the baseline of the subsequent item.
        TST.B     itemIcon(A4)
        BEQ.S     BitClearItem.add              ; no icon
        MOVE.W    D7,D0                         ; add the other half of the difference
        LSR.W     #1,D0
        SUB.W     D0,D7
        ADD.W     D7,D3
BitClearItem.add:
        ADD.W     MFHeight(A6),D3
        LEA       TempRect,A0
        MOVEA.L   MMENURECT(A6),A1              ; the left and right sides of the menu
        MOVE.L    (A1),(A0)
        MOVE.L    bottom(A1),bottom(A0)
        SUB.W     MAscent(A6),D3                ; the top of the subsequent item
        MOVE.W    D3,bottom(A0)
        BSR.W     GetItemHeightA4               ; D0 = the height of the item
        SUB.W     D0,D3
        MOVE.W    D3,(A0)
        BSR.W     GrayRect
        MOVEM.L   (SP)+,D3/D7
        RTS

;---------------------------------------------------------------------------------------------------
; SetScriptFont                                                                             $034358
;
; Sets the font of the port to the system font of a script. If the result is negative, the font does
; not change.
;
; Name:  Apple, StandardMDEF.a:2365
; In:    D0.B  script number
; Out:   none
; Uses:  D0-D2, A0, A1, and what scriptTrap changes
; Apple: Toolbox/MenuMgr/StandardMDEF.a:2365-2378
;---------------------------------------------------------------------------------------------------
SetScriptFont:
        CLR.L     -(SP)                         ; space for the result
        ANDI.W    #$FF,D0                       ; only the low byte
        MOVE.W    D0,-(SP)
        MOVE.W    #smScriptSysFond,-(SP)
        MOVE.L    #smSelGetScript,-(SP)         ; GetScript: 4 bytes of arguments, a result of 4 bytes, selector smGetScript
        _ScriptUtil
        MOVE.L    (SP)+,D0
        BLT.S     SetScriptFont.verbErr         ; an error
        MOVE.W    D0,-(SP)
        _TextFont
SetScriptFont.verbErr:
        RTS

;---------------------------------------------------------------------------------------------------
; BlitHierArrow                                                                             $034376
;
; Draws the arrow of an item with a submenu, at the position of the pen. The picture has 16 by 16
; points. Its size on the screen is the height of a line, but not more than 16 points.
;
; There is a fault, as in DoTheBlit: no test tells if _NewHandle gave memory.
;
; Name:  Apple, StandardMDEF.a:1784
; In:    the pen of the port, at the baseline
;        A6.L  frame of the MDEF
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1784-1799
;---------------------------------------------------------------------------------------------------
BlitHierArrow:
        MOVEM.L   D4/A3,-(SP)
        SUBQ.W    #4,SP                         ; space for the position
        MOVE.L    SP,-(SP)
        _GetPen
        MOVE.L    (SP)+,D4
        SWAP      D4                            ; vertical
        SUB.W     MAscent(A6),D4                ; from the baseline to the top of the line
        SWAP      D4
        MOVE.L    D4,mdpArrowRect(A6)
        MOVE.L    D4,mdpArrowRect+bottom(A6)
        MOVE.W    MFHeight(A6),D4
        CMPI.W    #16,D4
        BLE.S     BlitHierArrow.size            ; a line has 16 points or less
        MOVE.W    #16,D4
BlitHierArrow.size:
        ADD.W     D4,mdpArrowRect+bottom(A6)
        ADD.W     D4,mdpArrowRect+right(A6)
        MOVEQ     #$E,D0                        ; the size of a BitMap record
        _NewHandle
        _HLock                                  ; A3 keeps its address
        MOVEA.L   (A0),A3
        MOVE.W    #2,rowBytes(A3)
        CLR.L     bounds(A3)
        MOVE.L    #$100010,bounds+bottom(A3)    ; 16 by 16
        LEA       HierArrow(PC),A1
        MOVE.L    A1,baseAddr(A3)               ; the dots are in the ROM
        SUBQ.W    #4,SP
        MOVE.L    SP,-(SP)
        _GetPort
        MOVEA.L   (SP)+,A0
        MOVE.L    A3,-(SP)                      ; source
        PEA       portBits(A0)                  ; destination
        PEA       bounds(A3)
        PEA       mdpArrowRect(A6)
        MOVE.W    #srcOr,-(SP)
        CLR.L     -(SP)                         ; no mask region
        _CopyBits
        MOVEA.L   A3,A0
        _RecoverHandle                          ; the handle from the address
        _DisposHandle
        MOVEM.L   (SP)+,D4/A3
        RTS

;---------------------------------------------------------------------------------------------------
; GetItemRecord_MDEF                                                                        $0343F2
;
; Finds an item in the data of a menu. After the menu title, each item has its text and then 4
; bytes: icon, command key, mark and style. A text with the length 0 ends the list. The Menu Manager
; has GetItemRecord for the same work, but its code is different. The MBDF has GetItemRecord_MBDF.
;
; There is a fault after an item with 252 characters or more. The sum of 4 and the length is then
; more than 255, and the next MOVE.B keeps the high byte of D1. Thus the step from the next item is
; 256 bytes too long.
;
; Name:  Apple, StandardMDEF.a:2404 (GetItemRecord)
; In:    A0.L  menu record
;        D0.W  item number
; Out:   A0.L  text of the item, or 0 = no such item
;        A1.L  its 4 property bytes, or 0
;        Z flag  set = no such item
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/MenuMgr/StandardMDEF.a:2404-2461. That version also keeps the
;        address of the last item that it found
;---------------------------------------------------------------------------------------------------
GetItemRecord_MDEF:
        TST.W     D0
        BLE.S     GetItemRecord_MDEF.NOITEM     ; 0 and negative numbers are not items
        MOVEQ     #0,D1
        LEA       menuData(A0),A1
        MOVE.B    (A1)+,D1                      ; the length of the title
        ADDA.W    D1,A1                         ; A1 = the first item
GetItemRecord_MDEF.GETILOOP:
        SUBQ.W    #1,D0
        BEQ.S     GetItemRecord_MDEF.GOTITEM    ; this is the item
        MOVE.B    (A1)+,D1
        BEQ.S     GetItemRecord_MDEF.NOITEM     ; the end of the list
        ADDQ.W    #4,D1                         ; the text and 4 bytes
        ADDA.W    D1,A1
        BRA.S     GetItemRecord_MDEF.GETILOOP
GetItemRecord_MDEF.NOITEM:
        SUBA.L    A0,A0
        MOVEA.L   A0,A1
        MOVE.L    A0,D0                         ; sets the Z flag
        RTS
GetItemRecord_MDEF.GOTITEM:
        TST.B     (A1)
        BEQ.S     GetItemRecord_MDEF.NOITEM     ; the end of the list
        MOVEA.L   A1,A0                         ; the text
        MOVE.B    (A1)+,D1
        ADDA.W    D1,A1                         ; the properties. ADDA does not change the Z flag: it is clear from the length
        RTS

;---------------------------------------------------------------------------------------------------
; DoCalcMsg                                                                                 $034422
;
; For message 2. It calculates menuWidth and menuHeight. The width is that of the widest item, but
; at most that of the port less 16 points. The height is the sum of all items, but less than that of
; the port without the menu bar minus 16 points. The height then includes each item that fits, also
; after one that does not, and the menu can scroll.
;
; The width of an item is the sum of its parts: the column of the mark, the icon, a space, and the
; text in its style. A command key adds 2 characters and 8 points. The sum gets 4 more points.
;
; Name:  Apple, StandardMDEF.a:2605
; In:    A3.L  menu handle, locked
;        the current port is the port of the Window Manager
;        A6.L  frame of the MDEF
; Out:   menuWidth and menuHeight of the menu. Without items, they are 0
; Uses:  D0-D2, D5-D7, A0-A2, A4, and what ResErrProc and the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMDEF.a:2605-2733
;---------------------------------------------------------------------------------------------------
DoCalcMsg:
        CLR.W     -(SP)                         ; the system font
        _TextFont
        BSR.W     GetSizes_MDEF
        SUBQ.L    #4,SP                         ; space for the port
        MOVE.L    SP,-(SP)                      ; _GetPort writes it there
        _GetPort
        MOVEA.L   (SP)+,A0
        MOVE.W    portRect+bottom(A0),D5        ; D5 = the height of the port
        SUB.W     portRect(A0),D5
        TST.W     ROM85
        BMI.S     DoCalcMsg.oldrom              ; a ROM of 64K does not have MBarHeight
        SUB.W     MBarHeight,D5
        BNE.S     DoCalcMsg.limit               ; always, if the screen is higher than the menu bar
DoCalcMsg.oldrom:
        SUBI.W    #20,D5
DoCalcMsg.limit:
        SUBI.W    #$10,D5                       ; a margin of 16 points
        ; D6 = the size of the menu: the height in the high word, the width in the low word.
        MOVEQ     #0,D6
        MOVEQ     #1,D0
        MOVEA.L   (A3),A0
        BSR.S     GetItemRecord_MDEF
        BEQ.W     DoCalcMsg.DoCalcDone1         ; no items: the size is 0
        MOVEA.L   A0,A4                         ; A4 = the text of the item
DoCalcMsg.CMLOOP:
        MOVEQ     #0,D7                         ; D7 = the width of this item
        MOVEA.L   (A3),A0
        MOVEQ     #0,D0
        MOVE.B    (A4),D0
        BEQ.W     DoCalcMsg.DoCalcDone          ; the end of the list
        LEA       1(A4,D0.W),A1                 ; its properties
        BSR.W     GetItemHeight
        SWAP      D1
        MOVE.W    D1,D7                         ; the width of the icon, or 0
        ADD.W     mdpSpace(A6),D7
        SWAP      D6                            ; the height goes into the low word
        ADD.W     D0,D6
        CMP.W     D5,D6
        BLT.S     DoCalcMsg.width               ; there is space for this item
        SUB.W     D0,D6                         ; no: the menu must scroll to show it
DoCalcMsg.width:
        SWAP      D6
        MOVE.W    MWidMax(A6),D1
        ADD.W     D1,D7                         ; the column of the mark
        CMPI.B    #scriptMenuCmd,itemCmd(A1)
        BEQ.S     DoCalcMsg.textwidth           ; not a key
        CMPI.B    #altMenuCmd1,itemCmd(A1)
        BEQ.S     DoCalcMsg.textwidth           ; a reduced icon: not a key
        CMPI.B    #altMenuCmd2,itemCmd(A1)
        BEQ.S     DoCalcMsg.textwidth           ; a small icon: not a key
        TST.B     itemCmd(A1)
        BEQ.S     DoCalcMsg.textwidth           ; no command key
        ADD.W     D1,D7                         ; two characters
        ADD.W     D1,D7
        ADDQ.W    #8,D7                         ; and 8 points of space
DoCalcMsg.textwidth:
        MOVEQ     #0,D1
        MOVE.B    itemStyle(A1),D1              ; the style changes the width
        MOVE.W    D1,-(SP)
        _TextFace
        CMPI.B    #scriptMenuCmd,itemCmd(A1)
        BNE.S     DoCalcMsg.usualFont
        MOVE.B    itemIcon(A1),D0               ; the script number
        BSR.W     SetScriptFont                 ; the font of the script
        CLR.W     -(SP)                         ; space for the result
        MOVE.L    A4,-(SP)
        _StringWidth
        CLR.W     -(SP)                         ; font 0 again
        _TextFont
        BRA.S     DoCalcMsg.add
DoCalcMsg.usualFont:
        CLR.W     -(SP)                         ; space for the result
        MOVE.L    A4,-(SP)
        _StringWidth
DoCalcMsg.add:
        ADD.W     (SP)+,D7
        CMP.W     D7,D6
        BGE.S     DoCalcMsg.CALCNEXT            ; not the widest item
        MOVE.W    D7,D6
DoCalcMsg.CALCNEXT:
        MOVEQ     #0,D0
        MOVE.B    (A4),D0
        LEA       5(A4,D0.W),A4                 ; the length byte, the text and 4 property bytes
        BRA.W     DoCalcMsg.CMLOOP
DoCalcMsg.DoCalcDone:
        ADDQ.W    #4,D6                         ; space at the right
        ; Limit the width.
DoCalcMsg.DoCalcDone1:
        SUBQ.L    #4,SP                         ; space for the port
        MOVE.L    SP,-(SP)
        _GetPort
        MOVEA.L   (SP)+,A0
        MOVE.W    portRect+right(A0),D0
        SUB.W     portRect+left(A0),D0
        SUBI.W    #16,D0
        CMP.W     D0,D6
        BLE.S     DoCalcMsg.store               ; there is space
        MOVE.W    D0,D6
DoCalcMsg.store:
        MOVEA.L   (A3),A0
        MOVE.W    D6,menuWidth(A0)
        SWAP      D6                            ; the height
        MOVE.W    D6,menuHeight(A0)
        CLR.W     -(SP)
        _TextFace
        RTS

;---------------------------------------------------------------------------------------------------
; DoPopUpItemMsg                                                                            $03451A
;
; For message 3. It calculates the rectangle of a pop-up menu. The caller selects an item and the
; position of its top left corner. The routine puts the menu there, so that this item is at the
; position, if the screen has space. For the item number 0, the top of the menu goes to the
; position.
;
; If the full menu fits on the screen, but not at this position, the rectangle moves by full lines
; until this end is on the screen. The routine does not test the other end. If the menu is almost as
; high as the screen, that end can go out of the screen or into the menu bar. TopMenuItem does not
; move with the rectangle. Thus the item stays at the position,
; and the menu can have free space at one end and more items to scroll at the other end.
;
; If there is no space for the menu, the rectangle goes from the first line that shows to the
; last one. It starts in row 2 or lower, or at the position for the item number 0. It ends 5
; rows or more above the end of the screen.
;
; Name:  Apple, StandardMDEF.a:2766
; In:    MWHICHITEM(A6).L  address of the item number, or 0 there
;        MPOINT(A6).W  left edge of the menu
;        MPOINT+2(A6).W  the top of the item, or of the menu for the item number 0
;        MMENURECT(A6).L  address of the rectangle for the result
;        A3.L  menu handle, locked
; Out:   the menu rectangle at that address
;        the word with the item number  the top of item 1, for TopMenuItem
; Uses:  D0-D6, A0-A2, A4, and what the menu definition routine, ResErrProc and the grafProcs of the
;        port change
; Apple: Toolbox/MenuMgr/StandardMDEF.a:2766-2989 (a later version)
;---------------------------------------------------------------------------------------------------
DoPopUpItemMsg:
        BSR.W     GetSizes_MDEF
        MOVEA.L   MWHICHITEM(A6),A4
        MOVE.W    (A4),D3                       ; D3 = the item number
        ; D6 = the height of the menu. D2 = the distance from the top of the menu to the top of the
        ; item.
        CLR.W     D2
        CLR.W     D6
        MOVEQ     #1,D4
DoPopUpItemMsg.Loop:
        CMP.W     D3,D4
        BGT.S     DoPopUpItemMsg.height         ; after the item
        MOVE.W    D6,D2                         ; the item, or one before it
DoPopUpItemMsg.height:
        MOVEA.L   (A3),A0
        MOVE.W    D4,D0
        BSR.W     GetItemRecord_MDEF
        BEQ.S     DoPopUpItemMsg.LoopComplete   ; after the last item
        BSR.W     GetItemHeight
        ADD.W     D0,D6
        ADDQ.W    #1,D4
        BRA.S     DoPopUpItemMsg.Loop
DoPopUpItemMsg.LoopComplete:
        TST.W     D2
        BNE.S     DoPopUpItemMsg.GotItem
        MOVEQ     #1,D4                         ; the distance is 0. Nothing uses D4 = 1
DoPopUpItemMsg.GotItem:
        MOVEA.L   (A3),A0
        TST.L     menuWidth(A0)                 ; the width and the height
        BPL.S     DoPopUpItemMsg.SkipCalcSize   ; the size is known
        MOVE.L    D2,-(SP)                      ; the MDEF calls itself for the size, thus keep D2
        MOVE.L    A3,-(SP)
        _CalcMenuSize
        MOVE.L    (SP)+,D2
DoPopUpItemMsg.SkipCalcSize:
        SUBQ.W    #4,SP                         ; space for the port
        MOVE.L    SP,-(SP)
        _GetPort
        MOVEA.L   (SP)+,A1
        MOVEA.L   MMENURECT(A6),A0
        MOVEA.L   (A3),A2                       ; A2 = the menu record
        MOVE.W    MPOINT+2(A6),D5               ; D5 = the necessary top of the item
        MOVE.W    D5,D4                         ; D4 = the top of item 1
        SUB.W     D2,D4
        ; Is there space for the full menu? For the item number 0, the space starts at the position.
        ; For another number, it is the full screen. 8 rows stay free.
        CMPI.W    #0,D3
DoPopUpItemMsg.other1:
        BNE.S     DoPopUpItemMsg.StdPopUp
        MOVE.W    portRect+bottom(A1),D0
        SUB.W     D5,D0
        SUBQ.W    #8,D0
        CMP.W     D6,D0
        BLT.S     DoPopUpItemMsg.HasToScroll    ; no
        BRA.S     DoPopUpItemMsg.WontScroll
DoPopUpItemMsg.StdPopUp:
        MOVE.W    portRect+bottom(A1),D0
        SUB.W     portRect(A1),D0
        SUBQ.W    #8,D0
        CMP.W     D6,D0
        BLT.S     DoPopUpItemMsg.HasToScroll    ; no
        ; There is space. Put the menu so that the item is at the position.
DoPopUpItemMsg.WontScroll:
        MOVE.W    D4,top(A0)
        MOVE.W    D4,(A4)                       ; the result for TopMenuItem
        MOVE.W    D4,bottom(A0)
        ADD.W     D6,bottom(A0)
        MOVE.W    portRect(A1),D0
        ADD.W     MBarHeight,D0
        ADDQ.W    #2,D0                         ; D0 = the first row: 2 rows below the bar
        CMP.W     D0,D4
        BGE.S     DoPopUpItemMsg.ChkBottom      ; the top is on the screen
        ; The top is too high: move the rectangle down by full lines.
        MOVE.W    D4,D1
DoPopUpItemMsg.TopLoop:
        ADD.W     MFHeight(A6),D1
        CMP.W     D0,D1
        BLT.S     DoPopUpItemMsg.TopLoop
        MOVE.W    D1,top(A0)
        ADD.W     D6,D1
        MOVE.W    D1,bottom(A0)
        BRA.S     DoPopUpItemMsg.AdjustLeftRight
DoPopUpItemMsg.ChkBottom:
        MOVE.W    D4,D0
        ADD.W     D6,D0
        MOVE.W    portRect+bottom(A1),D1
        SUBQ.W    #5,D1                         ; D1 = the last row: 5 rows above the end of the screen
        CMP.W     D1,D0
        BLE.S     DoPopUpItemMsg.AdjustLeftRight ; the bottom is on the screen
        ; The bottom is too low: move the rectangle up by full lines.
DoPopUpItemMsg.BotLoop:
        SUB.W     MFHeight(A6),D0
        CMP.W     D1,D0
        BGT.S     DoPopUpItemMsg.BotLoop
        MOVE.W    D0,bottom(A0)
        SUB.W     D6,D0
        MOVE.W    D0,top(A0)
        BRA.S     DoPopUpItemMsg.AdjustLeftRight
        ; The menu must scroll. Find the first line that is on the screen, from the position of item
        ; 1.
DoPopUpItemMsg.HasToScroll:
        MOVE.W    D4,(A4)                       ; the result for TopMenuItem
        MOVE.W    D4,D1
        MOVE.W    D1,top(A0)                    ; for the item number 0: the top is at the position
        CMPI.W    #0,D3
        BEQ.S     DoPopUpItemMsg.CalcBottom     ; item number 0
        MOVE.W    portRect(A1),D0
        ADDQ.W    #2,D0                         ; D0 = the first row: row 2 of the screen, also over the menu bar
        CMP.W     D0,D4
        BLE.S     DoPopUpItemMsg.CalcBelow      ; item 1 is above it
        MOVE.W    D4,D1
DoPopUpItemMsg.UpLoop:
        SUB.W     MFHeight(A6),D1
        CMP.W     D0,D1
        BGE.S     DoPopUpItemMsg.UpLoop
        ADD.W     MFHeight(A6),D1               ; back to the first line that is on the screen
        MOVE.W    D1,top(A0)
        BRA.S     DoPopUpItemMsg.CalcBottom
DoPopUpItemMsg.CalcBelow:
        MOVE.W    D4,D1                         ; also if item 1 starts exactly in the first row: the rectangle then starts one line too low
DoPopUpItemMsg.DownLoop:
        ADD.W     MFHeight(A6),D1
        CMP.W     D0,D1
        BLT.S     DoPopUpItemMsg.DownLoop
        MOVE.W    D1,top(A0)
        ; The bottom: the last line that is on the screen.
DoPopUpItemMsg.CalcBottom:
        MOVE.W    portRect+bottom(A1),D0
        SUBQ.W    #5,D0                         ; 5 rows stay free
DoPopUpItemMsg.BotLoop2:
        ADD.W     MFHeight(A6),D1
        CMP.W     D0,D1
        BLE.S     DoPopUpItemMsg.BotLoop2
        SUB.W     MFHeight(A6),D1
        MOVE.W    D1,bottom(A0)
        ; The left and right sides. 4 points stay free on each side of the screen.
DoPopUpItemMsg.AdjustLeftRight:
        MOVE.W    MPOINT(A6),D0
        MOVE.W    portRect+left(A1),D2
        ADDQ.W    #4,D2
        CMP.W     D2,D0
        BGE.S     DoPopUpItemMsg.TryRight       ; the left side is on the screen
        MOVE.W    D2,D0
DoPopUpItemMsg.TryRight:
        MOVE.W    D0,D1
        ADD.W     menuWidth(A2),D1
        MOVE.W    portRect+right(A1),D2
        SUBQ.W    #4,D2
        CMP.W     D2,D1
        BLE.S     DoPopUpItemMsg.StoreLeftRight ; the right side is on the screen
        MOVE.W    D2,D1                         ; no: move the menu to the left
        MOVE.W    D1,D0
        SUB.W     menuWidth(A2),D0
DoPopUpItemMsg.StoreLeftRight:
        MOVE.W    D0,left(A0)
        MOVE.W    D1,right(A0)
        RTS

;---------------------------------------------------------------------------------------------------
; SaveCurrentColors_MDEF                                                                    $03465C
;
; Keeps the 2 colors of the port, and finds the bits for each pixel of the screen. It does nothing
; in this machine, because these things are only necessary with Color QuickDraw.
;
; Name:  Apple, StandardMDEF.a:3087 (SaveCurrentColors)
; In:    none
; Out:   mdpSaveBack(A6), mdpSaveFore(A6)  only for color: the colors, 6 bytes each
;        mdpDepth(A6).W  only for color: bits for each pixel
; Uses:  D0-D2, A0, A1
;---------------------------------------------------------------------------------------------------
SaveCurrentColors_MDEF:
        TST.B     mdpOnColor(A6)
        BEQ.S     SaveCurrentColors_MDEF.SaveEnd ; no color: always so in this machine
SaveCurrentColors_MDEF.color:
        PEA       mdpSaveFore(A6)
        PEA       mdpSaveBack(A6)
        _GetBackColor
        _GetForeColor
        SUBQ.W    #4,SP
        MOVE.L    SP,-(SP)                      ; space for the port
        _GetPort
        MOVEA.L   (SP)+,A0
        SUBQ.W    #4,SP                         ; space for the result
        PEA       portRect(A0)
        _GetMaxDevice                           ; the active screen with the most bits that this port touches
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A0),A0
        MOVEA.L   gdPMap(A0),A1
        MOVEA.L   (A1),A1
        MOVE.W    pmPixelSize(A1),mdpDepth(A6)
SaveCurrentColors_MDEF.SaveEnd:
        RTS

;---------------------------------------------------------------------------------------------------
; ResetPreviousColors_MDEF                                                                  $034690
;
; Gives the port its usual 2 colors. In this machine these are always black on white. With Color
; QuickDraw, they are the colors that SaveCurrentColors_MDEF kept.
;
; Name:  Apple, StandardMDEF.a:3122 (ResetPreviousColors)
; In:    mdpSaveBack(A6), mdpSaveFore(A6)  only for color: the 2 colors
; Out:   none
; Uses:  D0-D2, A0, A1
;---------------------------------------------------------------------------------------------------
ResetPreviousColors_MDEF:
        TST.B     mdpOnColor(A6)
        BEQ.S     ResetPreviousColors_MDEF.ResetBW ; no color: always so in this machine
        PEA       mdpSaveFore(A6)
        PEA       mdpSaveBack(A6)
        _RGBBackColor
        _RGBForeColor
        BRA.S     ResetPreviousColors_MDEF.ResetEnd
ResetPreviousColors_MDEF.ResetBW:
        MOVEQ     #blackColor,D0                ; no colors: black on white
        MOVE.L    D0,-(SP)
        _ForeColor
        MOVEQ     #whiteColor,D0
        MOVE.L    D0,-(SP)
        _BackColor
ResetPreviousColors_MDEF.ResetEnd:
        RTS

;---------------------------------------------------------------------------------------------------
; SetColors                                                                                 $0346B2
;
; Sets the colors of the port for a part of an item. In this machine these are black on white, or
; white on black with the highlight.
;
; With Color QuickDraw, the colors come from the color table of the menus. The routine looks for the
; entry of the item, then for that of the menu title, and then for that of the menu bar. Without an
; entry, or on a screen with 1 bit for each pixel, it uses black on white:
;
;     entry     foreground                      background
;     item      mark, text or key, as selected  mctRGB4
;     title     mctRGB3                         mctRGB4
;     menu bar  mctRGB3                         mctRGB2
;
; For an item with the highlight, all parts have the color of the text. This color and the
; background change places.
;
; Name:  Apple, StandardMDEF.a:3154
; In:    mdpInvert(A6).W  not 0 = with the highlight
;        A3.L  menu handle
;        D4.W  only for color: item number. A number without an entry, such as -1, selects the
;              colors of the menu
;        mdpColorPart(A6).W  only for color: mctRGB1, mctRGB2 or mctRGB3
;        mdpDepth(A6).W  only for color: bits for each pixel
; Out:   none
; Uses:  D0-D2, A0, A1
;---------------------------------------------------------------------------------------------------
SetColors:
        TST.B     mdpOnColor(A6)
        BEQ.W     SetColors.bw                  ; no color: always so in this machine
SetColors.color:
        CMPI.W    #2,mdpDepth(A6)
        BLT.S     SetColors.SetDefault          ; 1 bit for each pixel
        TST.W     mdpInvert(A6)
        BEQ.S     SetColors.find                ; no highlight
        MOVE.W    #mctRGB2,mdpColorPart(A6)     ; the highlight: the color of the text for all parts
SetColors.find:
        SUBQ.W    #4,SP                         ; space for the result
        MOVEA.L   (A3),A0
        MOVE.W    menuID(A0),-(SP)
        MOVE.W    D4,-(SP)
        _GetMCEntry
        MOVE.L    (SP)+,D1
        BEQ.S     SetColors.TryTitleEntry       ; no entry for this item
        MOVEA.L   D1,A0
        MOVE.W    mdpColorPart(A6),D0
        PEA       0(A0,D0.W)                    ; the selected color
        PEA       mctRGB4(A0)                   ; the background of the menu
        BRA.S     SetColors.DoTheSet
SetColors.TryTitleEntry:
        SUBQ.W    #4,SP
        MOVEA.L   (A3),A0
        MOVE.W    menuID(A0),-(SP)
        CLR.W     -(SP)                         ; item 0: the title
        _GetMCEntry
        MOVE.L    (SP)+,D1
        BEQ.S     SetColors.TryMenuBarEntry     ; no entry for this title
        MOVEA.L   D1,A0
        MOVE.W    #mctRGB3,D0                   ; the default for the items
        PEA       0(A0,D0.W)
        PEA       mctRGB4(A0)                   ; the background of the menu
        BRA.S     SetColors.DoTheSet
SetColors.TryMenuBarEntry:
        SUBQ.W    #4,SP
        CLR.L     -(SP)                         ; menu 0, item 0: the entry of the menu bar
        _GetMCEntry
        MOVE.L    (SP)+,D1
        BEQ.S     SetColors.SetDefault          ; no entry
        MOVEA.L   D1,A0
        MOVE.W    #mctRGB3,D0
        PEA       0(A0,D0.W)                    ; the default for the items
        PEA       mctRGB2(A0)                   ; the default background of a menu
        BRA.S     SetColors.DoTheSet
SetColors.SetDefault:
        PEA       RGBBlack
        PEA       RGBWhite
        ; The stack has the addresses of the foreground color and the background color.
SetColors.DoTheSet:
        TST.W     mdpInvert(A6)
        BEQ.S     SetColors.usual
        _RGBForeColor                           ; the background color
        _RGBBackColor                           ; the foreground color
        BRA.S     SetColors.SetColorsDone
SetColors.usual:
        _RGBBackColor
        _RGBForeColor
        BRA.S     SetColors.SetColorsDone
        ; Black and white. The first trap call gets white, and the second one black.
SetColors.bw:
        MOVEQ     #blackColor,D0
        MOVE.L    D0,-(SP)
        MOVEQ     #whiteColor,D0
        MOVE.L    D0,-(SP)
        TST.W     mdpInvert(A6)
        BEQ.S     SetColors.bwUsual             ; no highlight
        _ForeColor                              ; the highlight: white text on black
        _BackColor
        BRA.S     SetColors.SetColorsDone
SetColors.bwUsual:
        _BackColor
        _ForeColor
SetColors.SetColorsDone:
        RTS

;---------------------------------------------------------------------------------------------------
; PlotItemIcon                                                                              $034758
;
; Draws the icon of an item in the current port with _CopyBits. It makes a BitMap for the icon in
; the low-memory variable IconBitmap. _CopyBits changes the size of the picture if the rectangle has
; another size: this is how a reduced icon gets 16 by 16 points.
;
; Name:  ours. PlotSIcon in StandardMBDF.a:2952 is the same code with a fixed size
; In:    4(SP).W  bytes in a row of the icon: 2 or 4
;        6(SP).L  size of the icon: height, width
;        $A(SP).L  the icon, a handle, or 0 = no icon
;        $E(SP).L  address of the rectangle, in local coordinates
;        (A5).L  address of the QuickDraw globals
; Out:   none. The routine removes the 4 arguments
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
;---------------------------------------------------------------------------------------------------
PlotItemIcon:
        LEA       IconBitmap,A1
        MOVE.L    $A(SP),D0
        BEQ.S     PlotItemIcon.exit             ; no icon
        MOVEA.L   D0,A0
        MOVE.L    (A0),(A1)+                    ; baseAddr: the bits of the icon
        MOVE.W    4(SP),(A1)+                   ; rowBytes
        CLR.L     (A1)+                         ; bounds: from 0,0
        MOVE.L    6(SP),(A1)                    ; to the size of the icon
        MOVE.L    $E(SP),D1                     ; the rectangle, before the stack changes
        LEA       IconBitmap,A1
        MOVE.L    A1,-(SP)                      ; source BitMap
        MOVEA.L   (A5),A0                       ; address of the QuickDraw globals
        MOVEA.L   (A0),A0                       ; thePort
        PEA       portBits(A0)                  ; destination BitMap
        PEA       bounds(A1)                    ; source rectangle: the full icon
        MOVE.L    D1,-(SP)                      ; destination rectangle
        CLR.W     -(SP)                         ; mode srcCopy
        CLR.L     -(SP)                         ; no mask
        _CopyBits
PlotItemIcon.exit:
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDA.W    #14,SP                        ; remove the 4 arguments
        JMP       (A0)
HierArrow:
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0020                         ; ..........#.....
        DC.W      $0030                         ; ..........##....
        DC.W      $0038                         ; ..........###...
        DC.W      $003C                         ; ..........####..
        DC.W      $003E                         ; ..........#####.
        DC.W      $003F                         ; ..........######
        DC.W      $003E                         ; ..........#####.
        DC.W      $003C                         ; ..........####..
        DC.W      $0038                         ; ..........###...
        DC.W      $0030                         ; ..........##....
        DC.W      $0020                         ; ..........#.....
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
DownArrow:
        ; The arrow for more items below.
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $7FF0                         ; .###########....
        DC.W      $3FE0                         ; ..#########.....
        DC.W      $1FC0                         ; ...#######......
        DC.W      $0F80                         ; ....#####.......
        DC.W      $0700                         ; .....###........
        DC.W      $0200                         ; ......#.........
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
UpArrow:
        ; The arrow for more items above.
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0200                         ; ......#.........
        DC.W      $0700                         ; .....###........
        DC.W      $0F80                         ; ....#####.......
        DC.W      $1FC0                         ; ...#######......
        DC.W      $3FE0                         ; ..#########.....
        DC.W      $7FF0                         ; .###########....
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      0                             ; no code reads this word
