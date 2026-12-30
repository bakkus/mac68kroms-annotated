; _MDEF_0_.s
; MDEF 0: the standard menu
; $038DFA-$03920A
;
; This resource draws the items of a menu, finds and inverts the item at the mouse, and calculates
; the size of the menu. The Menu Manager calls it. The menu record is in MMGR.s. The box
; around the items comes from _MBDF_0_.s. Some System files replace this MDEF with a newer one.
; The description of EnableTest names them.
;
; THE ITEMS. The MDEF has no table of the positions. Each routine starts at item 1 and adds the
; heights of the items. An item with an icon has 36 rows. All others have MFHeight rows, the height
; of a line of text. An item has these parts, from left to right:
;
;     mark           a column of MWidMax points, also if there is no mark
;     icon           40 points, only if the item has an icon
;     text           in the style of the item
;     Command key    2 * MWidMax points at the right side, only if the item has a key
;
; If TESysJust is negative, the parts go from right to left. If the text starts with '-', the item
; is a gray line. DrawMenu makes an item gray if EnableTest finds that it is not enabled.
;
; HOW THE CHOOSE MESSAGE WORKS. The caller gives the number of the inverted item, and gets the new
; number in the same variable. The number is 0 if no enabled item is at the mouse. If the number
; changed, InvertItem inverts the two items. MenuSelect sends this message in its loop while a menu
; is open.
;
; THE SCROLL. DoCalcMsg limits the height of a menu to the space below the menu bar. A longer menu
; can scroll.
; The variable mdTopItem has the position of the top of item 1, which can be above the menu
; rectangle. The variable mdBottom has the end of the last item. While the mouse is above or below
; the menu, each message moves the items by MFHeight rows, until the first or last item shows.
; _ScrollRect moves the points. Then DrawMenu draws all items again, but the clip region is only the
; empty area. The menu has no sign to show that there are more items.
;
; WHERE TO START. Read GetSizes, GetItemRecord_MDEF and InvertItem first, then StartMDEF and
; DrawMenu.
;
; FAULTS. EnableTest, InvertItem, DrawMenu, GetItemRecord_MDEF and DoCalcMsg have faults.

        ; The header of a heap block: $C0 = the tag, $0410 = the length with this header. The long
        ; after it is the relative handle.
        DC.L      $C0000410,$00000094

;---------------------------------------------------------------------------------------------------
; _MDEF_0_                                                                                  $038E02
;
; The start of resource 'MDEF' 0, the standard definition of menus. The Menu Manager calls it with a
; message (see StartMDEF).
;
; In:    $14(SP).W  message, and the other arguments of StartMDEF
; Uses:  D0-D2, A0, A1, and what ResErrProc and the grafProcs of the port change, but not D3-D7 and
;        A2-A4
;---------------------------------------------------------------------------------------------------
_MDEF_0_:
        BRA.S     StartMDEF
        DC.W      0                             ; flags
        DC.B      'MDEF'                        ; the type of this resource
        DC.W      0                             ; its ID
        DC.W      4                             ; its version

;---------------------------------------------------------------------------------------------------
; StartMDEF                                                                                 $038E0E
;
; Does one message of the Menu Manager for a menu: it draws the items, finds the item at the mouse
; position, or calculates the size of the menu. A menu that is higher than the screen can scroll.
; While the mouse is above or below the menu, each choose message scrolls it by the height of an
; item without an icon.
;
; Name:  Apple, StandardMDEF.a:406
; In:    $14(SP).W  message: 0 = draw, 1 = choose, all others = calculate the size
;        $10(SP).L  menu handle
;        $C(SP).L  address of the menu rectangle
;        8(SP).L  mouse position, or 0 = only remove the highlight
;        4(SP).L  address of the item number: in = the highlighted item, out = the new one, or 0
; Out:   the item number, for the choose message. The fields menuWidth and menuHeight, for the size
;        message
; Uses:  D0-D2, A0, A1, and what ResErrProc and the grafProcs of the port change, but not D3-D7 and
;        A2-A4
; Apple: Toolbox/MenuMgr/StandardMDEF.a:406-830. That version also has submenus, color and arrows
;        for the scroll
;---------------------------------------------------------------------------------------------------
StartMDEF:
        LINK.W    A6,#-8
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVEA.L   MMENUHANDLE(A6),A3            ; A3 = the menu
        MOVE.W    MMESSAGE(A6),D0
        BEQ.W     DoDrawMsg                     ; mDrawMsg
        SUBQ.W    #1,D0
        BNE.W     DoCalcMsg                     ; not mChooseMsg
        ; The choose message. D3 = the highlighted item, and (A4) = the new item. It is 0 until the
        ; code finds one.
        BSR.W     GetSizes
        MOVEA.L   MWHICHITEM(A6),A4
        MOVE.W    (A4),D3
        CLR.W     (A4)
        MOVEA.L   MMENURECT(A6),A2              ; A2 = the menu rectangle
        MOVE.W    mdTopItem,D4                  ; D4 = the top of item 1
        MOVE.L    MPOINT(A6),D5
        BEQ.W     StartMDEF.DoInverting         ; the Menu Manager flashes the item: no item now
        CLR.W     -(SP)                         ; space for the result
        MOVE.L    D5,-(SP)
        MOVE.L    A2,-(SP)
        _PtInRect
        TST.B     (SP)+
        BNE.S     StartMDEF.DoChoose            ; in the menu
        ; Not in the menu. Above it or below it, the menu scrolls. The code does not test the
        ; horizontal position, thus the mouse does not have to be directly above the menu. Apple's
        ; later version tests it (StandardMDEF.a:537-539).
        MOVE.W    MFHeight(A6),D7               ; D7 = the distance to scroll
        SWAP      D5                            ; the vertical position
        CMP.W     top(A2),D5
        BGE.S     StartMDEF.below               ; not above the menu
        ADD.W     D7,D4
        CMP.W     top(A2),D4
        BGT.S     StartMDEF.DoInverting         ; the first item is fully visible: do not scroll
        ; Scroll the menu by D7 points. The clip region is then the empty area that _ScrollRect
        ; leaves, thus the draw routine fills only that.
StartMDEF.scroll:
        MOVE.W    D3,D0                         ; remove the highlight
        BSR.W     InvertItem
        MOVE.W    D4,mdTopItem
        CLR.L     -(SP)
        _NewRgn
        MOVE.L    (SP),D6                       ; D6 = a region for the empty area. Both handles stay on the stack for _DisposRgn
        CLR.L     -(SP)
        _NewRgn
        MOVE.L    A2,-(SP)
        CLR.W     -(SP)                         ; horizontal distance
        MOVE.W    D7,-(SP)                      ; vertical distance
        MOVE.L    D6,-(SP)
        _ScrollRect
        MOVE.L    (SP),-(SP)
        _GetClip                                ; keep the clip region
        MOVE.L    D6,-(SP)
        _SetClip
        BSR.W     DrawMenu
        MOVE.L    (SP),-(SP)                    ; put the clip region back
        _SetClip
        _DisposRgn                              ; the copy of the clip region
        _DisposRgn                              ; the empty area
        BRA.S     DoChooseDone                  ; the new item is 0
StartMDEF.below:
        MOVE.W    bottom(A2),D0
        CMP.W     D0,D5
        BLT.S     StartMDEF.DoInverting         ; not below the menu, but at its side
        CMP.W     mdBottom,D0
        BGE.S     StartMDEF.DoInverting         ; the last item is fully visible: do not scroll
        NEG.W     D7                            ; up
        ADD.W     D7,D4
        BRA.S     StartMDEF.scroll
        ; In the menu. Add the heights of the items until the sum is below the mouse. D2 = the
        ; bottom of item D4.
StartMDEF.DoChoose:
        MOVE.W    D4,D2
        MOVEQ     #1,D4
StartMDEF.MSELOOP:
        MOVEA.L   (A3),A0
        MOVE.W    D4,D0
        BSR.W     GetItemRecord_MDEF
        BEQ.S     StartMDEF.DoInverting         ; after the last item
        BSR.S     GetItemHeight
        ADD.W     D0,D2
        CMP.W     MPOINT(A6),D2
        BGT.S     StartMDEF.GOTSEL              ; the mouse is in this item
        ADDQ.W    #1,D4
        BRA.S     StartMDEF.MSELOOP
StartMDEF.GOTSEL:
        BSR.S     EnableTest                    ; the item below the mouse
        BEQ.S     StartMDEF.DoInverting         ; not enabled: the item number stays 0
        MOVE.W    D4,(A4)
        ; If the item changed, move the highlight.
StartMDEF.DoInverting:
        CMP.W     (A4),D3
        BEQ.S     DoChooseDone                  ; the same item
        MOVE.W    D3,D0                         ; the old item back to its usual look
        BSR.S     InvertItem
        MOVE.W    (A4),D0                       ; highlight the new item
        BSR.S     InvertItem
DoChooseDone:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDA.W    #$12,SP                       ; remove the 18 bytes of arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; GetSizes                                                                                  $038EE4
;
; Gets the sizes of the font of the current port, and calculates the height of an item.
;
; Name:  Apple, StandardMDEF.a:1002
; In:    none
; Out:   MAscent(A6), MDescent(A6), MWidMax(A6), MFHeight(A6)
; Uses:  D0-D2, A0-A2, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1002-1027
;---------------------------------------------------------------------------------------------------
GetSizes:
        LEA       MAscent(A6),A2
        MOVE.L    A2,-(SP)
        _GetFontInfo
        MOVE.W    (A2)+,D0                      ; ascent
        ADD.W     (A2)+,D0                      ; + descent
        ; If the maximum width is 14, the code thinks that the font is Chicago, and uses 12. The
        ; column of the mark then has 2 points less, and the space for the Command key
        ; has 4 points less.
        CMPI.W    #$E,(A2)
        BNE.S     GetSizes.notChicago           ; not 14
        SUBQ.W    #2,(A2)
GetSizes.notChicago:
        ADDQ.W    #2,A2                         ; to the leading
        ADD.W     D0,(A2)                       ; MFHeight = ascent + descent + leading
        RTS

;---------------------------------------------------------------------------------------------------
; GetItemHeight                                                                             $038EFE
;
; Gives the height of one item.
;
; Name:  Apple, StandardMDEF.a:1113
; In:    A1.L  icon byte of the item, with its other properties after it
;        A6.L  frame of the MDEF
; Out:   D0.W  36 for an item with an icon, or MFHeight
; Uses:  D0
;---------------------------------------------------------------------------------------------------
GetItemHeight:
        MOVE.W    MFHeight(A6),D0
        TST.B     itemIcon(A1)
        BEQ.S     GetItemHeight.1               ; no icon
        MOVEQ     #36,D0                        ; 32 for the icon, and 4 for the space
GetItemHeight.1:
        RTS

;---------------------------------------------------------------------------------------------------
; EnableTest                                                                                $038F0A
;
; Tells if an item is enabled. Bit 0 of menuEnable is for the full menu, and the bits 1 to 31 are
; for the items.
;
; An error in the ROM: for an item above 31, the routine goes to the test of bit 0 but does not load
; menuEnable. It thus tests the D0 of its caller. For the choose message, this is the height of the
; item: an item with an even height is not enabled. The usual height is even: 16 for the font
; Chicago 12, and 36 with an icon. Thus the user cannot select an item above 31. But SpInside
; Macintosh tells that these items are always enabled. The source of 1994 loads the flags first
; (StandardMDEF.a:1238).
;
; The history in the source has the correction on 1986-11-25 (StandardMDEF.a:213). This ROM has
; version 4 of the MDEF, without the correction. The System file 4.1 (April 1987) has version 10,
; which loads the flags first. Its resource 'ROv#' for this ROM contains MDEF 0. Thus the SE uses the
; MDEF of that file and not this one (see RomOverRide). The System files 4.2 (version 11), 4.3 (1987)
; and 6.0.8 (1991) do the same.
;
; The System file 4.0 (January 1987) also has a corrected MDEF 0, with the version 4. But it has no
; 'ROvr' resource, and _GetResource looks in the ROM first. Thus the SE uses the MDEF of the ROM with
; that file. But PTCH 630 of that file corrects the test. Its _TextFace looks for the return address
; $0390CE, and its _PtInRect looks for $038E4C. These patches load the flags and do the test.
;
; Name:  Apple, StandardMDEF.a:1237
; In:    A3.L  menu handle
;        D4.W  item number
; Out:   Z flag  set = not enabled
; Uses:  D0, A0
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1237-1248
; Doc:   SpInside Macintosh, Menu Manager, "Enable and Disable"
;---------------------------------------------------------------------------------------------------
EnableTest:
        CMPI.W    #31,D4
        BGT.S     EnableTest.menu               ; no bit for this item. D0 does not have the flags here
        MOVEA.L   (A3),A0
        MOVE.L    menuEnable(A0),D0
        BTST      D4,D0
        BEQ.S     EnableTest.ETDONE             ; the item is not enabled
EnableTest.menu:
        BTST      #0,D0
EnableTest.ETDONE:
        RTS

;---------------------------------------------------------------------------------------------------
; InvertItem                                                                                $038F20
;
; Inverts one item, or makes it gray. It finds the position of the item from the heights of the
; items before it.
;
; There is no test for the end of the list. If the number is too large, the routine inverts an area
; below the last item. The Menu Manager does not cause this: it starts with 0, and each other number
; comes from this MDEF. The routine compares only the low byte of the number, thus for item 257 it
; inverts item 1. The source of 1994 has a test for the end and compares the full word
; (StandardMDEF.a:1270-1273).
;
; Name:  Apple, StandardMDEF.a:1261
; In:    A3.L  menu handle
;        D0.W  item number, 0 = do nothing. With bit 15 set: make the item gray
;        A6.L  frame of the MDEF
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change, but not D3 and D4. It changes
;        TempRect.
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1261-1289. There the routine draws the item again
;        and does not invert it
;---------------------------------------------------------------------------------------------------
InvertItem:
        MOVEM.L   D3-D4,-(SP)
        MOVE.W    D0,D3                         ; D3 = the item number with bit 15
        BEQ.S     InvertItem.exit               ; no item
        MOVE.W    mdTopItem,D2                  ; D2 = the top of the item
        MOVEQ     #1,D4
InvertItem.IILOOP:
        MOVE.W    D4,D0
        MOVEA.L   (A3),A0
        BSR.W     GetItemRecord_MDEF
        BSR.S     GetItemHeight
        CMP.B     D3,D4                         ; only the low byte: bit 15 has no effect here
        BEQ.S     InvertItem.GOINVERT
        ADD.W     D0,D2
        ADDQ.W    #1,D4
        BRA.S     InvertItem.IILOOP
InvertItem.GOINVERT:
        MOVE.B    1(A0),D1                      ; the first character of the item
        LEA       TempRect,A0
        MOVEA.L   MMENURECT(A6),A1
        MOVE.L    (A1)+,(A0)                    ; the left and right sides of the menu
        MOVE.L    (A1),botRight(A0)
        MOVE.W    D2,top(A0)
        ADD.W     D0,D2
        MOVE.W    D2,bottom(A0)
        TST.W     D3
        BMI.S     InvertItem.gray               ; bit 15: gray
        MOVE.L    A0,-(SP)
        _InverRect
InvertItem.exit:
        MOVEM.L   (SP)+,D3-D4
        RTS
InvertItem.gray:
        CMPI.B    #'-',D1
        BEQ.S     InvertItem.exit               ; a line between items is gray already
        BSR.W     GrayRect
        BRA.S     InvertItem.exit

;---------------------------------------------------------------------------------------------------
; TweakPos                                                                                  $038F76
;
; Gives a part of an item, such as the mark or the icon, its horizontal position. The free space for
; the remaining parts becomes smaller. For text from right to left, the parts go to the right side.
;
; Name:  Apple, StandardMDEF.a:1406
; In:    D0.W  width of the part
;        D5.W  left side of the free space
;        D6.W  right side of the free space
;        A6.L  frame of the MDEF, with MMENURECT and MAscent, for DoDrawMsg and DoneDraw
; Out:   D2.W  position of the part
;        D5.W, D6.W  the new free space
; Uses:  D2, D5, D6
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1406-1415. That version does not add the 2 points
;---------------------------------------------------------------------------------------------------
TweakPos:
        MOVE.W    D5,D2
        ADDQ.W    #2,D2
        ADD.W     D0,D5
        TST.B     TESysJust+1
        BPL.S     TweakPos.exit                 ; from left to right
        SUB.W     D0,D6
        SUB.W     D0,D5                         ; put the left side back
        MOVE.W    D6,D2
TweakPos.exit:
        RTS
DoDrawMsg:
        ; The draw message. The menu starts with item 1 at the top of the rectangle.
        MOVEA.L   MMENURECT(A6),A0
        MOVE.W    top(A0),mdTopItem
        BSR.S     DrawMenu
        BRA.W     DoChooseDone
DoneDraw:
        ; The end of DrawMenu. Record where the last item ends.
        SUB.W     MAscent(A6),D3
        MOVE.W    D3,mdBottom
        MOVEM.L   (SP)+,D3-D6/A4
        RTS

;---------------------------------------------------------------------------------------------------
; DrawMenu                                                                                  $038FA6
;
; Draws all the items of a menu. An item has, from left to right: the mark, the icon, the text, and
; the Command symbol with its key. The clip region stops the items that are out of the rectangle.
; The code does not lock the menu, but A2 and A4 point into it for a full item. _GetResource for an
; icon can move memory, and then these addresses are wrong.
;
; Name:  Apple, StandardMDEF.a:1567
; In:    A3.L  menu handle
;        mdTopItem  top of item 1
;        (A5).L  address of the QuickDraw globals
; Out:   mdBottom  end of the last item
; Uses:  D0-D2, D7, A0-A2, and what ResErrProc and the grafProcs of the port change, but not D3-D6
;        and A4. It changes TempRect.
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1567-1608, 1854-2317 is a later form of the same work
;---------------------------------------------------------------------------------------------------
DrawMenu:
        MOVEM.L   D3-D6/A4,-(SP)
        BSR.W     GetSizes
        MOVEQ     #1,D4                         ; D4 = the item number
        MOVE.W    mdTopItem,D3
        ADD.W     MAscent(A6),D3                ; D3 = the baseline of the text
        ; One item. D5 and D6 = the left and right sides of the free space. A2 = the text, A4 = the
        ; properties.
DrawMenu.DRAW1MLOOP:
        MOVEA.L   MMENURECT(A6),A0              ; each item
        MOVE.L    (A0)+,D5                      ; top and left
        MOVE.L    (A0),D6                       ; bottom and right
        MOVE.W    D4,D0
        MOVEA.L   (A3),A0
        BSR.W     GetItemRecord_MDEF
        BEQ.S     DoneDraw                      ; after the last item
        MOVEA.L   A0,A2
        MOVEA.L   A1,A4
        MOVE.B    itemStyle(A4),D0              ; nothing uses this value
        CMPI.B    #'-',1(A2)
        BEQ.W     DrawMenu.DrawDash             ; a line between items
        MOVE.B    itemIcon(A4),D0
        BEQ.S     DrawMenu.DrawMark             ; no icon
        ; An item with an icon is higher. Move the baseline down by half of the difference. D7 = the
        ; difference.
        MOVEQ     #36,D0
        SUB.W     MFHeight(A6),D0
        MOVE.W    D0,D7
        LSR.W     #1,D0
        ADD.W     D0,D3
        ; The mark. Its column is always there.
DrawMenu.DrawMark:
        MOVE.W    MWidMax(A6),D0
        BSR.S     TweakPos
        TST.B     itemMark(A4)
        BEQ.S     DrawMenu.CHKDRAWICON          ; no mark
        MOVE.W    D2,-(SP)
        MOVE.W    D3,-(SP)
        _MoveTo
        CLR.W     D0
        MOVE.B    itemMark(A4),D0
        MOVE.W    D0,-(SP)
        _DrawChar
        ; The icon: resource 'ICON' with the ID 256 + the icon byte, in a square of 32 points.
DrawMenu.CHKDRAWICON:
        TST.B     itemIcon(A4)
        BEQ.S     DrawMenu.DrawCmdChar          ; no icon
        MOVEQ     #40,D0
        BSR.W     TweakPos
        LEA       TempRect,A0
        MOVE.L    A0,-(SP)                      ; for _PlotIcon
        ; The top of the icon = the top of the item + 2.
        MOVE.W    D3,D1
        MOVE.W    D7,D0
        LSR.W     #1,D0
        SUB.W     D0,D1
        SUB.W     MAscent(A6),D1
        ADDQ.W    #2,D1
        MOVE.W    D1,(A0)+                      ; top
        MOVE.W    D2,(A0)
        ADDQ.W    #3,(A0)+                      ; left
        MOVE.L    -4(A0),(A0)                   ; bottom and right start with the same values
        ADDI.W    #32,(A0)+
        ADDI.W    #32,(A0)
        CLR.L     -(SP)                         ; space for the handle
        MOVE.L    #'ICON',-(SP)
        MOVE.W    #$100,D0
        MOVE.B    itemIcon(A4),D0
        MOVE.W    D0,-(SP)
        _GetResource                            ; the handle stays on the stack for _PlotIcon
        _PlotIcon
        ; The command key: at the right, or at the left for text from right to left.
DrawMenu.DrawCmdChar:
        TST.B     itemCmd(A4)
        BEQ.S     DrawMenu.DRAWITEXT            ; no command key
        MOVE.W    MWidMax(A6),D0
        ADD.W     D0,D0                         ; space for two characters
        SUB.W     D0,D6
        MOVE.W    D6,-(SP)
        TST.B     TESysJust+1
        BPL.S     DrawMenu.drawkey              ; from left to right
        MOVE.W    D5,(SP)                       ; replace the position on the stack
        ADDQ.W    #2,(SP)
        ADD.W     D0,D5
        ADD.W     D0,D6                         ; put the right side back
DrawMenu.drawkey:
        MOVE.W    D3,-(SP)                      ; vertical position
        _MoveTo
        MOVE.W    #17,-(SP)                     ; the Command symbol
        _DrawChar
        CLR.W     D0
        MOVE.B    itemCmd(A4),D0                ; the key
        MOVE.W    D0,-(SP)
        _DrawChar
        CLR.W     -(SP)
        _TextFace
        ; The text, in the style of the item.
DrawMenu.DRAWITEXT:
        CLR.W     D0
        MOVE.B    itemStyle(A4),D0
        MOVE.W    D0,-(SP)
        _TextFace
        MOVE.B    TESysJust+1,D1
        EXT.W     D1
        BNE.S     DrawMenu.DrawIntl             ; not left: _TextBox must align the text
        MOVE.W    D5,-(SP)
        MOVE.W    D3,-(SP)
        _MoveTo
        MOVE.L    A2,-(SP)
        _DrawString
        BRA.S     DrawMenu.plain
DrawMenu.DrawIntl:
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
DrawMenu.plain:
        CLR.W     -(SP)
        _TextFace
        ; Make the item gray if it is not enabled.
DrawMenu.enabled:
        BSR.W     EnableTest
        BNE.S     DrawMenu.DoneDrawItem         ; enabled
        MOVE.W    D4,D0
        ORI.W     #$8000,D0                     ; bit 15: gray, do not invert
        BSR.W     InvertItem
        ; Go to the baseline of the subsequent item.
DrawMenu.DoneDrawItem:
        TST.B     itemIcon(A4)                  ; the next item
        BEQ.S     DrawMenu.add                  ; no icon
        MOVE.W    D7,D0                         ; add the other half of the difference
        LSR.W     #1,D0
        SUB.W     D0,D7
        ADD.W     D7,D3
DrawMenu.add:
        ADD.W     MFHeight(A6),D3
        ADDQ.W    #1,D4
        BRA.W     DrawMenu.DRAW1MLOOP
        ; A line between items: a gray line in the middle of the height.
DrawMenu.DrawDash:
        MOVEA.L   (A5),A0
        PEA       gray(A0)
        _PenPat
        MOVE.W    D3,-(SP)                      ; keep the baseline
        MOVE.W    D5,-(SP)                      ; horizontal position for _MoveTo
        MOVE.W    MFHeight(A6),D0
        LSR.W     #1,D0
        SUB.W     MAscent(A6),D0
        ADD.W     D0,D3
        MOVE.W    D3,-(SP)
        _MoveTo
        MOVE.W    D6,-(SP)                      ; to the right side
        MOVE.W    D3,-(SP)
        _LineTo
        MOVE.W    (SP)+,D3                      ; the baseline
        _PenNormal
        BRA.S     DrawMenu.DoneDrawItem

;---------------------------------------------------------------------------------------------------
; GetItemRecord_MDEF                                                                        $03911C
;
; Finds an item in the data of a menu. After the menu title, each item has its text and then 4
; bytes: icon, command key, mark and style. A text with the length 0 ends the list. The Menu Manager
; has GetItemRecord for the same work. Its code is different.
;
; There is a fault after an item with 252 characters or more. The sum of 4 and the length is then
; more than 255, and the next MOVE.B keeps the high byte of D1. A1 of the next item is then 256 too
; high, and the routine does not find the items after it correctly.
;
; Name:  Apple, StandardMDEF.a:2404 (GetItemRecord)
; In:    A0.L  menu record
;        D0.W  item number
;        A6.L  frame of the MDEF, with the sizes from GetSizes, for DoCalcMsg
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
DoCalcMsg:
        ; DoCalcMsg, the size message: calculates menuWidth and menuHeight. A menu is at most as
        ; high as the screen without the menu bar, less 4 points. The height then includes each item
        ; that fits, also after one that does not. The menu can scroll (Apple:
        ; StandardMDEF.a:2605-2733).
        SUBQ.W    #4,SP                         ; space for the port of the caller
        MOVE.L    SP,-(SP)                      ; _GetPort writes it there
        _GetPort
        MOVE.L    WMgrPort,-(SP)
        _SetPort
        MOVEA.L   WMgrPort,A0
        MOVE.W    portRect+bottom(A0),D5        ; the height of the screen
        TST.W     ROM85
        BMI.S     GetItemRecord_MDEF.oldrom     ; a ROM of 64K does not have MBarHeight
        SUB.W     MBarHeight,D5
        BNE.S     GetItemRecord_MDEF.limit      ; always, if the screen is higher than the menu bar
GetItemRecord_MDEF.oldrom:
        SUBI.W    #20,D5
GetItemRecord_MDEF.limit:
        SUBQ.W    #4,D5                         ; the height must stay below D5
        BSR.W     GetSizes
        ; D6 = the size of the menu: the height in the high word, the width in the low word.
        MOVEQ     #0,D6
        MOVEQ     #1,D0
        MOVEA.L   (A3),A0
        BSR.S     GetItemRecord_MDEF
        BEQ.S     GetItemRecord_MDEF.DoCalcDone1 ; no items: the size is 0
        MOVEA.L   A0,A4                         ; A4 = the text of the item
GetItemRecord_MDEF.CMLOOP:
        MOVEQ     #0,D7                         ; D7 = the width of this item
        MOVEA.L   (A3),A0
        MOVEQ     #0,D0
        MOVE.B    (A4),D0
        BEQ.S     GetItemRecord_MDEF.DoCalcDone ; the end of the list
        LEA       1(A4,D0.W),A1                 ; its properties
        BSR.W     GetItemHeight
        TST.B     itemIcon(A1)
        BEQ.S     GetItemRecord_MDEF.height     ; no icon
        MOVEQ     #40,D7                        ; the width for an icon
        MOVEQ     #36,D0                        ; the height
GetItemRecord_MDEF.height:
        SWAP      D6                            ; the height goes into the low word
        ADD.W     D0,D6
        CMP.W     D5,D6
        BLT.S     GetItemRecord_MDEF.width      ; there is space for this item
        SUB.W     D0,D6                         ; no: the menu must scroll to show it
GetItemRecord_MDEF.width:
        SWAP      D6
        MOVE.W    MWidMax(A6),D1
        ADD.W     D1,D7                         ; the column of the mark
        TST.B     itemCmd(A1)
        BEQ.S     GetItemRecord_MDEF.textwidth  ; no command key
        ADD.W     D1,D7                         ; two characters
        ADD.W     D1,D7
        ADDQ.W    #8,D7                         ; and 8 points of space
GetItemRecord_MDEF.textwidth:
        MOVEQ     #0,D1
        MOVE.B    itemStyle(A1),D1              ; the style changes the width
        MOVE.W    D1,-(SP)
        _TextFace
        ; A bug: A4 is an address in the menu, and the menu is not locked. _StringWidth can load a
        ;        font, for example the bold font of a family, and then the menu can move. After
        ;        that, A4 does not point to the menu, and the calculated size is not correct. The
        ;        source of 1994 finds each item again from the handle (StandardMDEF.a:2658-2662).
        CLR.W     -(SP)                         ; space for the result
        MOVE.L    A4,-(SP)
        _StringWidth
        ADD.W     (SP)+,D7
        CMP.W     D7,D6
        BGE.S     GetItemRecord_MDEF.CALCNEXT   ; not the widest item
        MOVE.W    D7,D6
GetItemRecord_MDEF.CALCNEXT:
        MOVEQ     #0,D0
        MOVE.B    (A4),D0
        LEA       5(A4,D0.W),A4                 ; the length byte, the text and 4 property bytes
        BRA.S     GetItemRecord_MDEF.CMLOOP
GetItemRecord_MDEF.DoCalcDone:
        ADDQ.W    #4,D6                         ; space at the right
GetItemRecord_MDEF.DoCalcDone1:
        MOVEA.L   (A3),A0                       ; also for a menu without items
        MOVE.W    D6,menuWidth(A0)
        SWAP      D6
        MOVE.W    D6,menuHeight(A0)
        CLR.W     -(SP)
        _TextFace
        _SetPort                                ; the port of the caller, from the stack
        BRA.W     DoChooseDone

;---------------------------------------------------------------------------------------------------
; GrayRect                                                                                  $0391F4
;
; Makes a rectangle gray: it clears half of the points.
;
; Name:  Apple, StandardMDEF.a:1382
; In:    A0.L  rectangle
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
        _PaintRect
        _PenNormal
        RTS
