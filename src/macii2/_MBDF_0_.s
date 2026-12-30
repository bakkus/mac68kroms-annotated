; _MBDF_0_.s
; MBDF 0: the menu bar (Toolbox/MenuMgr/StandardMBDF.a)
; $030F04-$031B18
;
; This resource draws the menu bar and the empty box of an open menu, and keeps the pixels behind
; it. The MDEF draws the items in the box. The Menu Manager calls the MBDF through CallMBarProc, and
; FindWindow of the Window Manager does this too. The menu list, the color table of the menus and
; the messages are in MMGR.s.
;
; MenuBarDefProc makes the color port of the Window Manager, WMgrCPort, the current port. The font
; is the system font. The routine of each message gets this port in A2 and the menu list in A3. The
; portRect of this port is the main screen, and the bar and the menus are only there. A menu is an
; offset in the list.
;
; THE BAR. CalcBar puts the positions of the titles into the menu list, and the other routines read
; them there. They start at the left side of the screen:
;
;     left edge of the first title    10
;     left edge of the next title     the edge before it + the width of the text + 13
;     start of the text               the left edge + 8
;     baseline                        ascent + leading + 1, from the top of the screen
;     black line below the bar        row MBarHeight - 1
;
; THE COLORS. If the main screen has 1 bit for each pixel, all is black and white. If it has more,
; SetTitleColor gets the colors from the color table of the menus with GetMCEntry. It looks for the
; entry of the title first, and then for the entry of the bar (menu 0, item 0). The 4 colors of the
; 2 entries have different functions:
;
;     color      entry of a title           entry of the bar
;     mctRGB1    the title                  the titles that have no entry
;     mctRGB2    the bar behind the title   the box of a menu that has no entry
;     mctRGB3    not used here              the items of a menu that has no entry
;     mctRGB4    the box of the menu        the bar
;
; The box has its color here, but the MDEF selects the color of the items. If a menu is not enabled,
; its title becomes gray. A title that is only the character $14 is the apple. If the screen has 4
; bits for each pixel or more, DrawColorApple draws a picture with 6 colors from the ROM.
;
; THE HIGHLIGHT. A title with the highlight shows which menu is open. DoSelected first keeps the
; pixels behind the title. Then it draws the title again, and its 2 colors change places. DoNormal
; puts the pixels back, and draws the full bar if there is no copy. The handle of the copy is
; menuTitleSave, in the menu list. DrawBar draws all the titles, and then the title of the menu in
; TheMenu with the highlight. With the parameter -1, it draws only the empty bar. FlipBar, for the
; menu offset 0, inverts the full bar.
;
; THE OPEN MENUS. With the submenus, more than one box can be open. MBSaveLoc has the handle of a
; block with a header and space for 5 boxes, 28 bytes for each. The first word of the block,
; lastMBSave, is the offset of the last open box. InitBar makes the block one time. An entry has:
;
;     0      mbRectSave, the rectangle of the menu, without its frame
;     8      mbBitsSave, the handle of the pixels behind the box, or 0
;     $C     mbMenuDir, the side to which the menu opened: 0 = right, 1 = left
;     $E     mbMLOffset, the offset in the menu list
;     $10    mbMLHandle, the menu
;     $14    mbTopScroll and mbBotScroll, the scroll position of the menu
;
; HOW A BOX OPENS. GetRectBar gives the rectangle. If the menu is not open, MakeMRect calculates it
; from the size of the menu. If the size is not known, the MDEF calculates it first. A submenu
; starts near its item, and opens to the same side as the menu before it if there is space.
; SaveBitsBar then keeps the pixels, erases the box, draws the frame and the shadow, and adds the
; entry.
;
; HOW IT CLOSES. RestoreBitsBar puts the pixels of the last box back, thus no window must draw
; again. If there was no memory for the copy, it calls _PaintBehind for the area.
;
; THE COPY. SaveDemBits makes a PixMap with the depth of the screen, for a title or a box. It does
; not copy the color table of the screen, but puts the handle of that table into the PixMap. While
; the title has the highlight or the box is open, the 2 blocks can move. In this time baseAddr has
; the handle of the pixels and not their address.
;
; FAULTS. DrawBar, DrawCommon, DrawColorApple, CalcBar, HiliteBar, SaveBitsBar and
; GetItemRecord_MBDF have faults.

        ; The header of a heap block: $C0 = the tag, $0C14 = the length with this header. The long
        ; after it is the relative handle.
        DC.L      $C0000C14,$00000104

;---------------------------------------------------------------------------------------------------
; _MBDF_0_                                                                                  $030F0C
;
; The start of resource 'MBDF' 0, the definition of the menu bar. CallMBarProc calls it with a
; message from 0 to 12. A higher number does nothing.
;
; MenuBarDefProc makes the color port of the Window Manager the current port, with the system font.
; It locks the menu list and calls the routine of the message. This routine gets the port in A2 and
; the menu list in A3. At the end, the port of the caller is the current port again, and the menu
; list has no lock.
;
; In:    $C(SP).W  variant. This MBDF ignores it
;        $A(SP).W  message
;        8(SP).W  parameter 1, only for message 7
;        4(SP).L  parameter 2
; Out:   $E(SP).L  result. Only messages 1, 9 and 12 write it
; Uses:  D0-D2, A0, A1, and what the menu definition routine, the window definition functions, the
;        routine in DeskHook, ResErrProc and the grafProcs of the port change, but not D3-D5 and
;        A2-A4
; Apple: Toolbox/MenuMgr/StandardMBDF.a:381-457
;---------------------------------------------------------------------------------------------------
_MBDF_0_:
        BRA.S     MenuBarDefProc
        DC.W      0                             ; flags
        DC.B      'MBDF'                        ; the type of this resource
        DC.W      0                             ; its ID
        DC.W      0                             ; version 0
MenuBarDefProc:
        LINK.W    A6,#-mbfFontInfo
        MOVEM.L   D3-D5/A2-A4,-(SP)
        MOVEA.L   (A5),A0                       ; the QuickDraw globals
        MOVE.L    (A0),-(SP)                    ; thePort stays on the stack for the _SetPort at the end
        MOVEA.L   WMgrCPort,A2                  ; A2 = the port for all routines below
        MOVE.L    A2,-(SP)
        _SetPort
        CLR.L     -(SP)                         ; font 0 and style 0: one long for the two arguments
        _TextFont
        _TextFace
        MOVEA.L   MenuList,A0
        TST.L     (A0)
        BNE.S     _MBDF_0_.menuListOK           ; the list is in memory
        MOVEQ     #menuPrgErr,D0                ; the system error "a menu was purged"
        _SysError
_MBDF_0_.menuListOK:
        _HLock                                  ; A3 points into the list
        MOVEA.L   (A0),A3                       ; A3 = the menu list
        LEA       _MBDF_0_.GoBarProc(PC),A0
        MOVE.W    mbfMessage(A6),D0
        CMPI.W    #$C,D0
        BHI.S     _MBDF_0_.InvalidMsg           ; more than 12: no such message
        CMPI.W    #0,D0
        BCS.S     _MBDF_0_.InvalidMsg           ; less than 0: the branch never occurs, because the compare above has no sign
        ADD.W     D0,D0
        ADDA.W    _MBDF_0_.GoBarProc(PC,D0.W),A0 ; the offset is relative to the table
        JSR       (A0)
_MBDF_0_.InvalidMsg:
        _SetPort                                ; the port of the caller, from the stack
        MOVEA.L   MenuList,A0
        _HUnlock
        MOVEM.L   (SP)+,D3-D5/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDA.W    #$A,SP                        ; remove the 10 bytes of arguments. The result stays
        JMP       (A0)
_MBDF_0_.GoBarProc:
        DC.W   DrawBar-_MBDF_0_.GoBarProc       ; 0: draw the menu bar
        DC.W      HitBar-_MBDF_0_.GoBarProc     ; 1: which menu is at this position?
        DC.W      CalcBar-_MBDF_0_.GoBarProc    ; 2: calculate the left edges of the titles
        DC.W      InitBar-_MBDF_0_.GoBarProc    ; 3: start
        DC.W      DisposeBar-_MBDF_0_.GoBarProc ; 4: end
        DC.W      HiliteBar-_MBDF_0_.GoBarProc  ; 5: highlight a title, or put it back
        DC.W      HeightBar-_MBDF_0_.GoBarProc  ; 6: calculate the height of the bar
        DC.W      SaveBitsBar-_MBDF_0_.GoBarProc ; 7: keep the pixels behind a menu, draw its box
        DC.W      RestoreBitsBar-_MBDF_0_.GoBarProc ; 8: put the pixels behind the last menu back
        DC.W      GetRectBar-_MBDF_0_.GoBarProc ; 9: get the rectangle of a menu
        DC.W      SaveAltBar-_MBDF_0_.GoBarProc ; 10: keep the scroll position of a menu
        DC.W      ResetScrollBar-_MBDF_0_.GoBarProc ; 11: set the scroll position again
        DC.W      ReturnMenuRgn-_MBDF_0_.GoBarProc ; 12: get the region of the menu bar

;---------------------------------------------------------------------------------------------------
; FullClip_MBDF                                                                             $030F8E
;
; Sets the clip region to the full screen of the menu bar.
;
; Name:  Apple, StandardMBDF.a:489 (FullClip)
; In:    A2.L  the color port of the Window Manager
; Out:   clipRgn of the current port
; Uses:  D0, A0, A1
; Apple: Toolbox/MenuMgr/StandardMBDF.a:489-494. In 1994 it uses the region wideOpen
;---------------------------------------------------------------------------------------------------
FullClip_MBDF:
        PEA       portRect(A2)
        _ClipRect
        RTS

;---------------------------------------------------------------------------------------------------
; InitBar                                                                                   $030F96
;
; For message 3. It records that no menu is open. The first call after the start of the system also
; makes the block that has the data of the open menus. This block stays in the system heap.
;
; The block has a header, and then space for 5 menus of mbEntrySize bytes. The first word,
; lastMBSave, is the offset of the last open menu, 0 = none. The header has a longer space than it
; needs. Thus the offset of each menu is a multiple of mbEntrySize:
;
;     mbRectSave   rectangle of the menu
;     mbBitsSave   PixMap handle with the pixels behind it, 0 = no copy
;     mbMenuDir    the side to which it opened
;     mbMLOffset   its offset in the menu list
;     mbMLHandle   its menu handle
;     mbTopScroll  TopMenuItem of this menu
;     mbBotScroll  AtMenuBottom of this menu
;
; Name:  Apple, StandardMBDF.a:507
; In:    none
; Out:   MBSaveLoc  the handle of the block
; Uses:  D0, A0
; Apple: Toolbox/MenuMgr/StandardMBDF.a:507-521
;---------------------------------------------------------------------------------------------------
InitBar:
        CMPI.L    #-1,MBSaveLoc                 ; -1 from the start of the system: no block
        BNE.S     InitBar.clearIt               ; the block is there
        MOVE.L    #mbSaveSize,D0                ; the size of 6 menus: the header and 5 menus
        _NewHandle +$600                        ; SYS and CLEAR
        MOVE.L    A0,MBSaveLoc
InitBar.clearIt:
        MOVEA.L   MBSaveLoc,A0
        MOVEA.L   (A0),A0
        CLR.W     lastMBSave(A0)                ; no menu is open
        RTS

;---------------------------------------------------------------------------------------------------
; DisposeBar                                                                                $030FB6
;
; For message 4. This MBDF has nothing to release.
;
; Name:  Apple, StandardMBDF.a:530
; In:    none
; Out:   none
; Uses:  none
; Apple: Toolbox/MenuMgr/StandardMBDF.a:530-531
;---------------------------------------------------------------------------------------------------
DisposeBar:
        RTS

;---------------------------------------------------------------------------------------------------
; HeightBar                                                                                 $030FB8
;
; For message 6. It calculates the height of the menu bar from the system font. CalcMBHeight, which
; does not use the MBDF, does not add the leading and 1.
;
; Name:  Apple, StandardMBDF.a:542
; In:    none
; Out:   MBarHeight  ascent + leading + 1 + descent + 5
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMBDF.a:542-549
;---------------------------------------------------------------------------------------------------
HeightBar:
        BSR.S     GetMenuInfo
        MOVEQ     #5,D1
        ADD.W     D0,D1                         ; + descent
        SWAP      D0
        ADD.W     D0,D1                         ; + ascent
        MOVE.W    D1,MBarHeight
        RTS

;---------------------------------------------------------------------------------------------------
; GetMenuInfo                                                                               $030FC8
;
; Gets the ascent and the descent of the font in the port of the Window Manager. The ascent includes
; the leading and 1 more pixel.
;
; Name:  Apple, StandardMBDF.a:558
; In:    none
; Out:   D0.L  ascent + leading + 1 in the high word, descent in the low word
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMBDF.a:558-568
;---------------------------------------------------------------------------------------------------
GetMenuInfo:
        SUBQ.W    #8,SP                         ; space for a FontInfo record
        MOVE.L    SP,-(SP)
        _GetFontInfo
        MOVE.L    (SP)+,D0                      ; ascent and descent. The other 2 words stay on the stack
        SWAP      D0                            ; ascent in the low word
        ADD.W     2(SP),D0                      ; + leading
        ADDQ.W    #1,D0
        SWAP      D0
        ADDQ.W    #4,SP                         ; remove the maximum width and the leading
        RTS

;---------------------------------------------------------------------------------------------------
; GetMenuAscent                                                                             $030FDE
;
; Calculates the vertical position of the baseline of the titles.
;
; Name:  Apple, StandardMBDF.a:577
; In:    none
; Out:   D4.L  ascent + leading + 1
; Uses:  D0-D2, D4, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMBDF.a:577-583. In 1994 it also adds the top of the portRect
;---------------------------------------------------------------------------------------------------
GetMenuAscent:
        BSR.S     GetMenuInfo
        SWAP      D0                            ; ascent
        MOVEQ     #0,D4                         ; the high word is 0
        MOVE.W    D0,D4
        RTS

;---------------------------------------------------------------------------------------------------
; DrawBar                                                                                   $030FE8
;
; For message 0. It draws the menu bar in its color, with round corners at the top of the screen,
; and then the titles. It draws the title with the highlight last.
;
; A fault: if a title has the highlight, DoSelected makes a new copy of the pixels behind it. The
;          handle of the old copy in the menu list is lost, and its 2 blocks stay in the heap.
;          Apple's patch for this ROM calls HiliteMenu(0) before the bar draws, and the usual
;          HiliteMenu after it.
;
; Name:  Apple, StandardMBDF.a:637
; In:    mbParam(A6).L  -1 = only the empty bar. All other values also draw the titles
;        A2.L  the color port of the Window Manager
;        A3.L  menu list
; Out:   none. With -1, the clip region of the port stays the menu bar
; Uses:  D0-D4, A0, A1, A4, and what ResErrProc and the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMBDF.a:637-881. The patch: Patches/PatchIIROM.a:522-524
;---------------------------------------------------------------------------------------------------
DrawBar:
        ; Set the clip region to the menu bar: the width of the screen and MBarHeight rows.
        MOVE.L    clipRgn(A2),-(SP)
        MOVE.W    portRect+left(A2),-(SP)       ; left
        MOVE.W    portRect(A2),-(SP)            ; top
        MOVE.W    portRect+right(A2),-(SP)      ; right
        MOVE.W    portRect(A2),-(SP)            ; bottom = top + MBarHeight
        MOVE.W    MBarHeight,D0
        ADD.W     D0,(SP)
        _SetRecRgn
        ; Set the color of the bar, if the screen has 2 bits for each pixel or more.
        BSR.W     SaveCurrentColors
        BSR.W     GetPixelDepth                 ; -mbfDepth(A6) = bits for each pixel
        CMPI.W    #2,-mbfDepth(A6)
        BLT.S     DrawBar.DoErase               ; black and white
        SUBQ.W    #4,SP
        CLR.L     -(SP)                         ; menu 0, item 0: the entry of the menu bar
        _GetMCEntry
        MOVE.L    (SP)+,D0
        BEQ.S     DrawBar.DoDefault             ; the table has no such entry
        MOVEA.L   D0,A0
        PEA       mctRGB1(A0)                   ; the color of the titles
        PEA       mctRGB4(A0)                   ; the color of the bar
        _RGBBackColor
        _RGBForeColor
        BRA.S     DrawBar.DoErase
DrawBar.DoDefault:
        PEA       RGBBlack                      ; black on white
        PEA       RGBWhite
        _RGBBackColor
        _RGBForeColor
        ; Erase the full screen, but the clip region lets only the bar change. The corners have a
        ; radius of 8 pixels.
DrawBar.DoErase:
        PEA       portRect(A2)
        MOVE.L    #screenRadius,-(SP)           ; the ovals of the corners: 16 by 16
        _EraseRoundRect
        ; Make the corners black. The frame is 3 pixels wide and starts 3 pixels out of the screen,
        ; thus only its corners show.
        PEA       RGBBlack
        PEA       RGBWhite
        _RGBBackColor
        _RGBForeColor
        MOVE.L    portRect(A2),TempRect
        MOVE.L    portRect+bottom(A2),TempRect+bottom
        LEA       TempRect,A0
        MOVE.L    A0,-(SP)
        MOVE.L    #-$20003,-(SP)                ; -3, -3: larger on each side
        _InsetRect
        MOVE.L    #$30003,-(SP)                 ; a pen of 3 by 3
        _PenSize
        LEA       TempRect,A0
        MOVE.L    A0,-(SP)
        MOVE.L    #$160016,-(SP)                ; ovals of 22 by 22 = 16 + 2 * 3
        _FrameRoundRect
        _PenNormal
        ; Draw the black line below the bar, in its last row.
        MOVE.W    portRect+right(A2),-(SP)      ; the end of the line: right, last row
        MOVE.W    portRect+left(A2),D0
        SWAP      D0
        MOVE.W    portRect(A2),D0
        ADD.W     MBarHeight,D0
        SUBQ.W    #1,D0                         ; the last row of the bar
        MOVE.W    D0,-(SP)
        SWAP      D0
        MOVE.L    D0,-(SP)                      ; the start of the line: left, last row
        _MoveTo
        _LineTo
        BSR.W     ResetPreviousColors
        CMPI.L    #-1,mbParam(A6)
        BEQ.S     DrawBar.exit                  ; only the empty bar
        TST.W     lastMenu(A3)
        BEQ.S     DrawBar.DrawDone              ; no menus
        ; Draw each title without the highlight.
        CLR.W     -mbfHilited(A6)               ; no title with the highlight
        MOVEQ     #6,D3                         ; D3 = the offset of the first menu
DrawBar.DrawMLoop:
        MOVE.W    D3,D0                         ; the next title
        BSR.W     GetTitleRect                  ; TempRect = the rectangle of the title
        MOVEA.L   menuoH(A3,D3.W),A0
        _HLock
        MOVEA.L   (A0),A4                       ; A4 = the menu record
        BSR.S     Draw1Title
        MOVE.W    TheMenu,D0
        MOVEA.L   menuoH(A3,D3.W),A4
        MOVEA.L   (A4),A4
        CMP.W     menuID(A4),D0                 ; does this menu have the highlight?
        BNE.S     DrawBar.NEXTDRAW
        MOVE.W    D3,-mbfHilited(A6)
DrawBar.NEXTDRAW:
        MOVEA.L   menuoH(A3,D3.W),A0
        _HUnlock
        ADDQ.W    #6,D3
        CMP.W     lastMenu(A3),D3
        BLE.S     DrawBar.DrawMLoop
        ; Then draw the title with the highlight again.
        MOVE.W    -mbfHilited(A6),D0
        BEQ.S     DrawBar.DrawDone              ; none
        MOVE.W    -mbfHilited(A6),D0            ; D0 has this value already
        MOVE.W    D0,D3
        BSR.W     GetTitleRect
        MOVEA.L   menuoH(A3,D3.W),A0
        _HLock
        MOVEA.L   (A0),A4
        BSR.W     DoSelected
        MOVEA.L   menuoH(A3,D3.W),A0
        _HUnlock
DrawBar.DrawDone:
        BSR.W     FullClip_MBDF
DrawBar.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; Draw1Title                                                                                $031110
;
; Draws a menu title without the highlight. It continues in DrawCommon.
;
; Name:  Apple, StandardMBDF.a:898
; In:    as DrawCommon
;        A6.L  frame of the MBDF
; Out:   none
; Uses:  D0-D2, D4, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMBDF.a:898-899
;---------------------------------------------------------------------------------------------------
Draw1Title:
        CLR.W     -mbfSelect(A6)

;---------------------------------------------------------------------------------------------------
; DrawCommon                                                                                $031114
;
; Draws a menu title in its colors. The apple is a picture in color if the screen has 4 bits for
; each pixel or more. If the menu is not enabled, the routine removes one half of the dots of the
; title.
;
; After the apple in color, the port gets black and white, and not its colors from before. The
; reason: DrawColorApple sets black and white, and then SetTitleColor keeps these 2 colors as the
; old ones.
;
; There is a fault. At the end the port has the usual pen, and the routine does not put back the
; pen of the program.
;
; Name:  Apple, StandardMBDF.a:907
; In:    -mbfSelect(A6).W  1 = with the highlight
;        TempRect  the rectangle of the title
;        D3.L  offset of the menu in the menu list
;        A2.L  the color port of the Window Manager
;        A3.L  menu list
;        A4.L  menu record, locked
;        (A5).L  address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, D4, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMBDF.a:907-1042
;---------------------------------------------------------------------------------------------------
DrawCommon:
        BSR.S     SaveCurrentColors
        CLR.W     -mbfBackFlag(A6)              ; the colors of a title
        BSR.S     SetTitleColor
        PEA       TempRect
        _EraseRect
        MOVE.W    #srcOr,-(SP)
        _TextMode
        CMPI.W    #$0100+appleMark,menuData(A4) ; a title of 1 character, the apple?
        BNE.S     DrawCommon.text
        BSR.W     DrawColorApple
        BNE.S     DrawCommon.text               ; no picture: too few colors, or no memory
        CLR.W     -mbfBackFlag(A6)
        BSR.S     SetTitleColor                 ; the title colors again, for the gray
        BRA.S     DrawCommon.gray
DrawCommon.text:
        BSR.W     GetMenuAscent                 ; D4 = the baseline
        MOVE.W    menuLeft(A3,D3.W),-(SP)
        MOVE.W    portRect+left(A2),D0
        ADD.W     D0,(SP)
        ADDQ.W    #8,(SP)                       ; the text starts 8 pixels after the left edge
        MOVE.W    D4,-(SP)
        _MoveTo
        PEA       menuData(A4)                  ; the title
        _DrawString
DrawCommon.gray:
        BSR.W     PaintTitleDisable
        _PenNormal
        BSR.W     ResetPreviousColors
        RTS

;---------------------------------------------------------------------------------------------------
; SaveCurrentColors                                                                         $031164
;
; Keeps the 2 colors of the current port in the frame. ResetPreviousColors puts them back.
;
; Name:  Apple, StandardMBDF.a:1069
; In:    A6.L  frame of the MBDF
; Out:   -mbfSaveBack(A6), -mbfSaveFore(A6)  the colors, 6 bytes each
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/MenuMgr/StandardMBDF.a:1069-1074
;---------------------------------------------------------------------------------------------------
SaveCurrentColors:
        PEA       -mbfSaveBack(A6)
        _GetBackColor
        PEA       -mbfSaveFore(A6)
        _GetForeColor
        RTS

;---------------------------------------------------------------------------------------------------
; SetTitleColor                                                                             $031172
;
; Sets the colors of the port for a menu title, or for the background of an open menu. The colors
; come from the color table of the menus. The routine first keeps the old colors, as
; SaveCurrentColors does.
;
; It looks for the entry of the title, and then for that of the menu bar. Without an entry, or on a
; screen with 1 bit for each pixel, it uses black on white:
;
;     entry     a title                    an open menu
;     title     mctRGB1 on mctRGB2         mctRGB1 on mctRGB4
;     menu bar  mctRGB1 on mctRGB4         mctRGB3 on mctRGB2
;
; For the highlight, the 2 colors change places.
;
; Name:  Apple, StandardMBDF.a:1083
; In:    -mbfBackFlag(A6).W  1 = an open menu, 0 = a title
;        -mbfSelect(A6).W  1 = with the highlight
;        A2.L  the color port of the Window Manager
;        A4.L  menu record
; Out:   -mbfSaveBack(A6), -mbfSaveFore(A6)  the old colors of the port
;        -mbfDepth(A6).W  bits for each pixel of the screen
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/MenuMgr/StandardMBDF.a:1083-1187
; Doc:   Inside Macintosh V-233 and V-234, the entries of the color table
;---------------------------------------------------------------------------------------------------
SetTitleColor:
        PEA       -mbfSaveFore(A6)
        PEA       -mbfSaveBack(A6)
        _GetBackColor
        _GetForeColor
        BSR.W     GetPixelDepth
        CMPI.W    #2,-mbfDepth(A6)
        BLT.S     SetTitleColor.DefaultColors   ; 1 bit for each pixel
        SUBQ.W    #4,SP
        MOVE.W    menuID(A4),-(SP)
        CLR.W     -(SP)                         ; item 0: the title
        _GetMCEntry
        MOVE.L    (SP)+,D0
        BEQ.S     SetTitleColor.TryMenuBar      ; no entry for this title
        MOVEA.L   D0,A0
        TST.W     -mbfBackFlag(A6)
        BEQ.S     SetTitleColor.FromTitle1
        PEA       mctRGB1(A0)                   ; of no importance: the caller only erases
        PEA       mctRGB4(A0)                   ; the background of this menu
        BRA.S     SetTitleColor.SetColors
SetTitleColor.FromTitle1:
        PEA       mctRGB1(A0)                   ; the title
        PEA       mctRGB2(A0)                   ; the menu bar
        BRA.S     SetTitleColor.SetColors
SetTitleColor.TryMenuBar:
        SUBQ.W    #4,SP                         ; no entry for the title: try the menu bar
        CLR.L     -(SP)                         ; menu 0, item 0: the entry of the menu bar
        _GetMCEntry
        MOVE.L    (SP)+,D0
        BEQ.S     SetTitleColor.DefaultColors   ; no entry
        MOVEA.L   D0,A0
        TST.W     -mbfBackFlag(A6)
        BEQ.S     SetTitleColor.FromTitle2
        PEA       mctRGB3(A0)                   ; the default for the items
        PEA       mctRGB2(A0)                   ; the default background of a menu
        BRA.S     SetTitleColor.SetColors
SetTitleColor.FromTitle2:
        PEA       mctRGB1(A0)                   ; the default for titles
        PEA       mctRGB4(A0)                   ; the menu bar
        BRA.S     SetTitleColor.SetColors
SetTitleColor.DefaultColors:
        PEA       RGBBlack
        PEA       RGBWhite
        ; The stack has the addresses of the foreground color and the background color.
SetTitleColor.SetColors:
        TST.W     -mbfSelect(A6)
        BEQ.S     SetTitleColor.pop             ; no highlight
        MOVEA.L   (SP),A0                       ; exchange the 2 addresses
        MOVE.L    4(SP),(SP)
        MOVE.L    A0,4(SP)
SetTitleColor.pop:
        _RGBBackColor
        _RGBForeColor
        RTS

;---------------------------------------------------------------------------------------------------
; ResetPreviousColors                                                                       $0311F6
;
; Puts the 2 colors of the port back to those in the frame.
;
; Name:  Apple, StandardMBDF.a:1212
; In:    -mbfSaveBack(A6), -mbfSaveFore(A6)  the colors from SaveCurrentColors or SetTitleColor
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/MenuMgr/StandardMBDF.a:1212-1229
;---------------------------------------------------------------------------------------------------
ResetPreviousColors:
        PEA       -mbfSaveFore(A6)
        PEA       -mbfSaveBack(A6)
        _RGBBackColor
        _RGBForeColor
        RTS

;---------------------------------------------------------------------------------------------------
; PaintTitleDisable                                                                         $031204
;
; Makes a menu title gray if the menu is not enabled. It paints the background color over each
; second dot.
;
; Name:  Apple, StandardMBDF.a:1239
; In:    TempRect  the rectangle of the title
;        A4.L  menu record
;        A5.L  address of the pointer to the QuickDraw globals
; Out:   none. The pen of the port stays changed
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMBDF.a:1239-1259. In 1994 it puts the pen back
;---------------------------------------------------------------------------------------------------
PaintTitleDisable:
        BTST      #0,menuEnable+3(A4)           ; bit 0 = the full menu
        BNE.S     PaintTitleDisable.EndCheck
        MOVEA.L   (A5),A0
        PEA       gray(A0)
        _PenPat
        MOVE.W    #patBic,-(SP)                 ; clear the points where the pattern is black
        _PenMode
        PEA       TempRect
        _PaintRect
PaintTitleDisable.EndCheck:
        RTS

;---------------------------------------------------------------------------------------------------
; DrawColorApple                                                                            $031222
;
; Draws the title of the apple menu as a small apple with 6 colors. A mask of 1 bit keeps the
; background around the apple.
;
; The routine makes a PixMap for the picture, a color table and a BitMap for the mask. The pixels
; and the mask stay in the ROM. The picture has 4 bits for each pixel, thus the routine works only
; if the screen has 4 or more.
;
; It does not examine if the BitMap has memory. Without it, the mask is the code at $40810000.
;
; Name:  ours
; In:    D3.L  offset of the menu in the menu list
;        A2.L  the color port of the Window Manager
;        A3.L  menu list
;        A6.L  frame of the MBDF
; Out:   Z flag  set = the apple is on the screen
;        D0.L  0, or 1 = no apple: too few colors, or no memory
; Uses:  D0-D2, A0, A1
;---------------------------------------------------------------------------------------------------
DrawColorApple:
        MOVE.L    A4,-(SP)                      ; A4 becomes the address of the PixMap
        BSR.W     GetPixelDepth
        CMPI.W    #4,-mbfDepth(A6)
        BLT.W     DrawColorApple.no             ; fewer than 16 colors
        ; CopyMask changes the colors of the picture if the port is not black on white.
        PEA       RGBBlack
        PEA       RGBWhite
        _RGBBackColor
        _RGBForeColor
        SUBQ.W    #4,SP
        _NewPixMap
        MOVE.L    (SP)+,D0
        BEQ.W     DrawColorApple.no
        MOVEA.L   D0,A0
        MOVE.L    A0,-mbfApplePix(A6)
        _HLock                                  ; A4 stays correct during the calls below
        MOVEA.L   (A0),A4
        MOVEA.L   pmTable(A4),A0                ; the empty color table of the new PixMap
        _DisposHandle
        LEA       AppleImage4(PC),A0            ; the pixels are in the ROM
        MOVE.L    A0,pmBaseAddr(A4)
        MOVE.W    #4,pmPixelSize(A4)
        MOVE.W    #8,pmRowBytes(A4)
        BSET      #7,pmRowBytes(A4)             ; the flag of a PixMap in the high byte
        CLR.L     pmBounds(A4)
        MOVE.L    #$D0010,pmBounds+bottom(A4)   ; 13 rows of 16 pixels
        ; The rectangle on the screen: from row 2, and from 6 pixels after the left edge of the
        ; title to 2 pixels before that of the next title.
        MOVE.W    #2,-mbfAppleRect(A6)
        MOVE.W    portRect(A2),D0
        ADD.W     D0,-mbfAppleRect(A6)
        MOVE.W    menuLeft(A3,D3.W),D0
        ADDQ.W    #6,D0
        ADD.W     portRect+left(A2),D0
        MOVE.W    D0,-mbfAppleRect+left(A6)
        CMP.W     lastMenu(A3),D3
        BEQ.S     DrawColorApple.last           ; there is no next title
        MOVE.W    menuLeft+6(A3,D3.W),D0
        BRA.S     DrawColorApple.right
DrawColorApple.last:
        MOVE.W    lastRight(A3),D0
DrawColorApple.right:
        SUBQ.W    #2,D0
        ADD.W     portRect+left(A2),D0
        MOVE.W    D0,-mbfAppleRect+right(A6)
        MOVE.W    MBarHeight,-mbfAppleRect+bottom(A6)
        SUBQ.W    #5,-mbfAppleRect+bottom(A6)   ; 13 rows if MBarHeight is 20
        MOVE.W    portRect(A2),D0
        ADD.W     D0,-mbfAppleRect+bottom(A6)
        ; Copy the color table into the heap, because pmTable is a handle.
        LEA       AppleColors(PC),A0
        LEA       AppleColorsEnd(PC),A1
        MOVE.L    A1,D0
        SUB.L     A0,D0                         ; its length
        _PtrToHand
        CMPI.W    #0,D0
        BNE.S     DrawColorApple.noTable
        MOVE.L    A0,pmTable(A4)
        ; Make a block with a BitMap record for the mask.
        MOVE.W    #bitmapRec,D0
        _NewHandle
        MOVE.L    A0,-(SP)                      ; keep the handle
        _HLock
        MOVEA.L   (A0),A0
        MOVE.W    #2,rowBytes(A0)
        CLR.L     bounds(A0)
        MOVE.L    #$D0010,bounds+bottom(A0)     ; 13 rows of 16 dots
        LEA       AppleMask(PC),A1
        MOVE.L    A1,baseAddr(A0)               ; the mask is in the ROM too
        ; Copy the picture through the mask.
        MOVE.L    A4,-(SP)                      ; source: the PixMap
        MOVE.L    A0,-(SP)                      ; mask
        PEA       portPixMap(A2)                ; destination: the screen
        PEA       pmBounds(A4)
        PEA       bounds(A0)
        PEA       -mbfAppleRect(A6)
        _CopyMask
        MOVEA.L   (SP)+,A0                      ; the block with the BitMap
        _DisposHandle
        MOVE.L    -mbfApplePix(A6),-(SP)
        _DisposPixMap                           ; also its color table
        MOVEQ     #0,D0
        BRA.S     DrawColorApple.exit
DrawColorApple.noTable:
        MOVEA.L   -mbfApplePix(A6),A0
        _DisposHandle
DrawColorApple.no:
        MOVEQ     #1,D0
DrawColorApple.exit:
        MOVEA.L   (SP)+,A4
        RTS

;---------------------------------------------------------------------------------------------------
; GetPixelDepth                                                                             $03132E
;
; Finds how many bits a pixel of the screen with the menu bar has. It uses the active screen with
; the most bits that the portRect of this port touches.
;
; Name:  Apple, StandardMBDF.a:1268
; In:    A2.L  the color port of the Window Manager
; Out:   -mbfDepth(A6).W  bits for each pixel
;        A1.L  address of the PixMap of this screen
; Uses:  D0, A0, A1
; Apple: Toolbox/MenuMgr/StandardMBDF.a:1268-1279
;---------------------------------------------------------------------------------------------------
GetPixelDepth:
        SUBQ.W    #4,SP                         ; space for the result
        PEA       portRect(A2)
        _GetMaxDevice
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A0),A0
        MOVEA.L   gdPMap(A0),A1
        MOVEA.L   (A1),A1
        MOVE.W    pmPixelSize(A1),-mbfDepth(A6)
        RTS

;---------------------------------------------------------------------------------------------------
; HitBar                                                                                    $031348
;
; For message 1. It finds the menu at the mouse. First it compares the point with the bar and its
; titles. If the point is not in the bar, it compares it with the open menus. It starts with the
; last one, because that one is in front.
;
; A title starts at its left edge and ends at the left edge of the next one. The last title ends at
; lastRight.
;
; Name:  Apple, StandardMBDF.a:1317
; In:    mbParam(A6).L  the point, in global coordinates
;        A2.L  the color port of the Window Manager
;        A3.L  menu list
; Out:   mbfResult(A6).L  offset of the menu in the menu list
;                         0 = in the bar, but not on a title
;                         -1 = not in the bar and not in an open menu
; Uses:  D0, D1, D3, A0, A3
; Apple: Toolbox/MenuMgr/StandardMBDF.a:1317-1444
;---------------------------------------------------------------------------------------------------
HitBar:
        MOVE.L    mbParam(A6),D1
        SWAP      D1                            ; vertical
        MOVE.W    portRect(A2),D0
        CMP.W     D0,D1
        BLT.S     HitBar.notInBar               ; above the bar
        ADD.W     MBarHeight,D0
        CMP.W     D0,D1
        BGE.S     HitBar.notInBar               ; below the bar
        SWAP      D1                            ; horizontal
        MOVE.W    portRect+left(A2),D0
        CMP.W     D0,D1
        BLT.S     HitBar.notInBar
        MOVE.W    portRect+right(A2),D0
        CMP.W     D0,D1
        BGT.S     HitBar.notInBar
        ; The point is in the bar. Look from the last title to the first.
        SUB.W     portRect+left(A2),D1          ; the edges in the menu list start at 0
        CMP.W     lastRight(A3),D1
        BGT.S     HitBar.noTitle                ; after the last title
        CMPI.W    #mbMenu1Loc,D1
        BLT.S     HitBar.noTitle                ; before the first title
        MOVEQ     #0,D0
        MOVE.W    lastMenu(A3),D0
HitBar.HitLoop:
        CMP.W     menuLeft(A3,D0.W),D1          ; for offset 0 this is mbResID
        BGE.S     HitBar.HitThisOne
        SUBQ.W    #6,D0
        BRA.S     HitBar.HitLoop
HitBar.HitThisOne:
        MOVE.L    D0,mbfResult(A6)
HitBar.HitDone:
        RTS
HitBar.noTitle:
        CLR.L     mbfResult(A6)
        BRA.S     HitBar.HitDone
        ; The point is not in the bar. Look from the last open menu to the first.
HitBar.notInBar:
        MOVEA.L   MBSaveLoc,A0
        MOVEA.L   (A0),A3
        MOVE.W    lastMBSave(A3),D3
        BEQ.S     HitBar.NotInAnyMenu           ; no menu is open
HitBar.RectLoop:
        CLR.W     -(SP)                         ; space for the result
        MOVE.L    mbParam(A6),-(SP)
        PEA       mbRectSave(A3,D3.W)
        _PtInRect
        TST.B     (SP)+
        BNE.S     HitBar.FoundMenu
        SUBI.W    #mbEntrySize,D3
        BEQ.S     HitBar.NotInAnyMenu           ; no more menus
        BRA.S     HitBar.RectLoop
HitBar.FoundMenu:
        CLR.L     mbfResult(A6)                 ; the high word is 0
        MOVE.W    mbMLOffset(A3,D3.W),mbfResult+2(A6)
        BRA.S     HitBar.HitDone
HitBar.NotInAnyMenu:
        MOVE.L    MinusOne,mbfResult(A6)
        BRA.S     HitBar.HitDone

;---------------------------------------------------------------------------------------------------
; CalcBar                                                                                   $0313D0
;
; For message 2. It calculates the left edge of each title. A title has the width of its text plus
; 13 points. This code has a bug. If the parameter is not 0, the routine starts with that menu, but
; does not put its offset into D4. D4 then has the value of the caller. In CallMBarProc, this is the
; state of the MBDF handle. Thus the routine takes a menu from an incorrect place. The callers in
; the ROM always send 0. Apple's version of 1994 has a correction (StandardMBDF.a:1460-1461).
;
; Name:  Apple, StandardMBDF.a:1463
; In:    mbParam(A6).L  0 = all titles, or the offset of the first menu to calculate
;        A3.L  menu list
; Out:   menuLeft of each menu, lastRight of the list
; Uses:  D0-D4, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMBDF.a:1463-1556
;---------------------------------------------------------------------------------------------------
CalcBar:
        TST.W     lastMenu(A3)
        BEQ.S     CalcBar.exit                  ; no menus
        MOVE.L    mbParam(A6),D0
        TST.W     D0
        BEQ.S     CalcBar.entireBar
        CMP.W     lastMenu(A3),D0
        BGT.S     CalcBar.exit                  ; there is no such menu
        MOVE.W    menuLeft(A3,D0.W),D3          ; D4 is not set here
        BRA.S     CalcBar.CalcLoop
CalcBar.entireBar:
        MOVEQ     #mbMenu1Loc,D3
        MOVEQ     #6,D4                         ; the first menu
        MOVE.W    D3,menuLeft(A3,D4.W)
CalcBar.CalcLoop:
        MOVEA.L   menuoH(A3,D4.W),A0            ; the menu
        MOVEA.L   (A0),A0
        CLR.W     -(SP)                         ; space for the width
        PEA       menuData(A0)                  ; the title
        _StringWidth
        ADD.W     (SP)+,D3
        ADDI.W    #mTitleSpace,D3               ; the space between two titles
        ADDQ.W    #6,D4
        CMP.W     lastMenu(A3),D4               ; was this the last menu?
        BGT.S     CalcBar.CalcLoopDone
        MOVE.W    D3,menuLeft(A3,D4.W)          ; the left edge of the subsequent title
        BRA.S     CalcBar.CalcLoop
CalcBar.CalcLoopDone:
        MOVE.W    D3,lastRight(A3)
CalcBar.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; HiliteBar                                                                                 $031414
;
; For message 5. It highlights a menu title, or puts a title back to its usual look. For the offset
; 0 it inverts the full bar.
;
; For a title, the high word selects the work: 1 = highlight, 0 or less = usual look. A higher
; number does nothing.
;
; The test of the offset compares it with lastRight, which is a position on the screen. The correct
; value is lastMenu, as in Apple's version of 1994. Thus the test finds only an offset above
; lastRight. The Menu Manager takes each offset from the menu list. MenuSelect can send that of a
; submenu.
;
; Name:  Apple, StandardMBDF.a:1720
; In:    mbParam(A6).W  1 or 0, see above
;        mbParam+2(A6).W  offset of the menu in the menu list, 0 = the full bar
;        A2.L  the color port of the Window Manager
;        A3.L  menu list
; Out:   none
; Uses:  D0-D4, A0, A1, A4, and what the menu bar definition routine, ResErrProc and the grafProcs of
;        the port change
; Apple: Toolbox/MenuMgr/StandardMBDF.a:1720-1756
;---------------------------------------------------------------------------------------------------
HiliteBar:
        ; Set the clip region to the menu bar.
        MOVE.L    clipRgn(A2),-(SP)
        MOVE.W    portRect+left(A2),-(SP)
        MOVE.W    portRect(A2),-(SP)
        MOVE.W    portRect+right(A2),-(SP)
        MOVE.W    portRect(A2),-(SP)
        MOVE.W    MBarHeight,D0
        ADD.W     D0,(SP)
        _SetRecRgn
        MOVE.W    mbParam+2(A6),D0
        CMPI.W    #0,D0
        BEQ.W     FlipBar                       ; 0: the full bar
        CMP.W     lastRight(A3),D0              ; not lastMenu: see above
        BGT.S     DoneHilite
        BSR.W     GetTitleRect                  ; TempRect = the rectangle of the title
        MOVEQ     #0,D3
        MOVE.W    mbParam+2(A6),D3
        CMPI.W    #1,mbParam(A6)
        BGT.S     DoneHilite                    ; a state from 2 up has no code
        MOVEA.L   menuoH(A3,D3.W),A0
        _HLock
        MOVEA.L   (A0),A4
        CMPI.W    #1,mbParam(A6)
        BEQ.S     HiliteBar.highlight
        BSR.S     DoNormal
        BRA.S     HiliteBar.unlock
HiliteBar.highlight:
        BSR.S     DoSelected
HiliteBar.unlock:
        MOVEA.L   menuoH(A3,D3.W),A0
        _HUnlock
DoneHilite:
        BSR.W     FullClip_MBDF
        RTS

;---------------------------------------------------------------------------------------------------
; DoNormal                                                                                  $031476
;
; Removes the highlight of a menu title: it puts the pixels behind the title back on the screen. The
; handle of these pixels is in the menu list, in the header of the submenus.
;
; If there is no copy, the routine draws the full menu bar. This occurs if there was no memory for
; the copy, or if a new list from _SetMenuBar has no copy. TheMenu is then 0, thus no title gets the
; highlight. This is a call of the MBDF from the MBDF. When it ends, the menu list has no lock.
;
; Name:  Apple, StandardMBDF.a:1762
; In:    A2.L  the color port of the Window Manager
;        A3.L  menu list
; Out:   SavedHandle  0
; Uses:  D0-D2, D4, A0, A1, and what the menu bar definition routine, ResErrProc and the grafProcs
;        of the port change
; Apple: Toolbox/MenuMgr/StandardMBDF.a:1762-1778
;---------------------------------------------------------------------------------------------------
DoNormal:
        MOVE.W    lastMenu(A3),D0
        ADDQ.W    #6,D0                         ; the header of the submenus comes after the last menu
        MOVEA.L   menuTitleSave(A3,D0.W),A0
        CLR.L     menuTitleSave(A3,D0.W)
        MOVE.L    A0,D0
        BNE.S     DoNormal.restore
        CLR.W     TheMenu
        _DrawMenuBar
        BRA.S     DoNormal.done
DoNormal.restore:
        MOVE.L    A0,-(SP)                      ; the argument. A0 has it too
        BSR.W     RestoreDemBits
        ADDQ.W    #4,SP
DoNormal.done:
        CLR.L     SavedHandle
        RTS

;---------------------------------------------------------------------------------------------------
; DoSelected                                                                                $03149C
;
; Highlights a menu title: it keeps the pixels behind the title, and draws the title with the 2
; colors exchanged. The menu list gets the handle of the copy.
;
; Name:  Apple, StandardMBDF.a:1784
; In:    TempRect  the rectangle of the title
;        D3.L  offset of the menu in the menu list
;        A2.L  the color port of the Window Manager
;        A3.L  menu list
;        A4.L  menu record, locked
;        (A5).L  address of the QuickDraw globals
;        A6.L  frame of the MBDF
; Out:   SavedHandle  0
; Uses:  D0-D2, D4, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMBDF.a:1784-1796
;---------------------------------------------------------------------------------------------------
DoSelected:
        BSR.W     SaveDemBits
        MOVE.W    lastMenu(A3),D0
        ADDQ.W    #6,D0                         ; the header of the submenus
        MOVE.L    SavedHandle,menuTitleSave(A3,D0.W) ; 0 = there was no memory
        CLR.L     SavedHandle
        MOVE.W    #1,-mbfSelect(A6)
        BSR.W     DrawCommon
        RTS
FlipBar:
        ; FlipBar (Apple, StandardMBDF.a:1804) is the part of HiliteBar for the full bar. It inverts
        ; the bar. On a screen with 2 bits for each pixel or more, it exchanges only the color of
        ; the bar and that of the titles. For this it uses the highlight color of QuickDraw. The
        ; color port keeps this new highlight color, because no code puts the old one back.
        BSR.W     SaveCurrentColors
        BSR.W     GetPixelDepth
        CMPI.W    #2,-mbfDepth(A6)
        BLT.S     DoSelected.DoInvert           ; 1 bit for each pixel: a usual inversion
        SUBQ.W    #4,SP
        CLR.L     -(SP)                         ; menu 0, item 0: the entry of the menu bar
        _GetMCEntry
        MOVE.L    (SP)+,D0
        BEQ.S     DoSelected.DoDefault
        MOVEA.L   D0,A0
        PEA       mctRGB1(A0)                   ; the color of the titles becomes the highlight color
        PEA       mctRGB4(A0)                   ; the color of the bar
        BRA.S     DoSelected.DoColorSet
DoSelected.DoDefault:
        PEA       RGBBlack                      ; black and white
        PEA       RGBWhite
DoSelected.DoColorSet:
        _RGBBackColor
        _HiliteColor
        BCLR      #hiliteBit,HiliteMode         ; 0 = the next inversion exchanges the background and the highlight color
        ; Remove the round corners of the screen from the clip region. The handle of the new region
        ; stays on the stack for the 3 calls.
DoSelected.DoInvert:
        SUBQ.W    #4,SP                         ; space for the result
        _NewRgn
        _OpenRgn
        PEA       portRect(A2)
        MOVE.L    #screenRadius,-(SP)           ; the same corners as in DrawBar
        _FrameRoundRect
        MOVE.L    (SP),-(SP)
        _CloseRgn
        MOVE.L    (SP),-(SP)
        MOVE.L    clipRgn(A2),-(SP)
        MOVE.L    clipRgn(A2),-(SP)             ; the result
        _SectRgn
        _DisposRgn
        PEA       portRect(A2)
        _InverRect
        BSR.W     ResetPreviousColors
        BRA.W     DoneHilite

;---------------------------------------------------------------------------------------------------
; GetTitleRect                                                                              $031524
;
; Calculates the rectangle of a menu title. It has the points that the highlight changes: not the
; first row of the bar and not the black line below it. It starts 1 point before the left edge of
; the title, and ends 4 points after the left edge of the next title.
;
; Name:  Apple, StandardMBDF.a:1881
; In:    D0.W  offset of the menu in the menu list, 0 = the full bar
;        A2.L  the color port of the Window Manager
;        A3.L  menu list
; Out:   TempRect  the rectangle
; Uses:  D0, D1, A0
; Apple: Toolbox/MenuMgr/StandardMBDF.a:1881-1960
;---------------------------------------------------------------------------------------------------
GetTitleRect:
        TST.W     D0
        BEQ.S     GetTitleRect.WholeBar
        LEA       TempRect,A0
        MOVE.W    portRect(A2),(A0)
        ADDQ.W    #1,(A0)+                      ; top + 1
        MOVE.W    menuLeft(A3,D0.W),(A0)
        MOVE.W    portRect+left(A2),D1
        ADD.W     D1,(A0)
        SUBQ.W    #1,(A0)+                      ; left - 1
        MOVE.W    portRect(A2),(A0)
        MOVE.W    MBarHeight,D1
        ADD.W     D1,(A0)
        SUBQ.W    #1,(A0)+                      ; bottom: without the black line
        MOVE.W    portRect+left(A2),(A0)
        CMP.W     lastMenu(A3),D0
        BEQ.S     GetTitleRect.useLastRight
        ADDQ.W    #6,D0                         ; the next menu
        MOVE.W    menuLeft(A3,D0.W),D1
        ADD.W     D1,(A0)
        BRA.S     GetTitleRect.margin
GetTitleRect.useLastRight:
        MOVE.W    lastRight(A3),D1              ; the last menu: its right side
        ADD.W     D1,(A0)
GetTitleRect.margin:
        ADDQ.W    #4,(A0)                       ; right + 4
GetTitleRect.GTDone:
        RTS
        ; The full bar, with its first row and the black line. The callers in this MBDF do not send
        ; 0.
GetTitleRect.WholeBar:
        LEA       TempRect,A0
        MOVE.W    portRect(A2),(A0)+
        MOVE.W    portRect+left(A2),(A0)+
        MOVE.W    portRect(A2),(A0)
        MOVE.W    MBarHeight,D1
        ADD.W     D1,(A0)+
        MOVE.W    portRect+right(A2),(A0)
        BRA.S     GetTitleRect.GTDone

;---------------------------------------------------------------------------------------------------
; SaveBitsBar                                                                               $031582
;
; For message 7. It opens a menu: it keeps the pixels behind the menu, erases its rectangle in the
; color of the menu, and draws a frame with a shadow. The MDEF draws the items later. The routine
; adds the menu to the block of the open menus.
;
; A fault: the word mbMenuDir of the new entry comes from the frame, but no code writes this word
;          for message 7. MakeMRect writes it for message 9, and that is a different call with its
;          own frame. Thus the entry gets the word that was on the stack. A submenu that opens from
;          this menu reads it. If it is not 1, the submenu opens to the right, if there is space,
;          also when the menus before it went to the left. Apple's later version calculates the word
;          here, from the left edge of the menu before (StandardMBDF.a:2080-2091).
;
; Name:  Apple, StandardMBDF.a:1974
; In:    mbfParam1(A6).W  offset of the menu in the menu list
;        mbParam(A6).L  address of the menu rectangle
;        A2.L  the color port of the Window Manager
;        A3.L  menu list
; Out:   none
; Uses:  D0-D2, A0, A1, A4, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMBDF.a:1974-2106
;---------------------------------------------------------------------------------------------------
SaveBitsBar:
        BSR.W     FullClip_MBDF
        MOVEA.L   mbParam(A6),A0
        LEA       mbMenuRect(A6),A1
        MOVE.L    (A0),(A1)
        MOVE.L    bottom(A0),bottom(A1)
        ; TempRect = the area with the frame and the shadow, 4 points more on each side. At the top
        ; it is 1 point more. For a menu of the bar, this is the last row of the bar.
        LEA       TempRect,A0
        LEA       mbMenuRect(A6),A1
        MOVE.L    A0,-(SP)
        MOVE.W    (A1),(A0)
        ADDQ.W    #3,(A0)                       ; top + 3 - 4
        MOVE.W    left(A1),left(A0)
        MOVE.L    bottom(A1),bottom(A0)
        MOVE.L    #-$30004,-(SP)                ; -4, -4
        _InsetRect
        BSR.W     SaveDemBits                   ; SavedHandle = the copy
        ; Erase the menu rectangle in the background color of the menu.
        MOVE.W    mbfParam1(A6),D0
        MOVEA.L   menuoH(A3,D0.W),A1
        MOVEA.L   (A1),A4                       ; SetTitleColor reads only its menu number
        MOVE.W    #1,-mbfBackFlag(A6)           ; the colors of an open menu
        BSR.W     SaveCurrentColors             ; not necessary: SetTitleColor does this too
        CLR.W     -mbfSelect(A6)
        BSR.W     SetTitleColor
        LEA       mbMenuRect(A6),A4
        MOVE.L    A4,-(SP)
        _EraseRect
        BSR.W     ResetPreviousColors           ; the frame has the foreground color of the port, usually black
        SUBQ.W    #2,SP                         ; space for the result
        MOVE.L    A4,-(SP)
        _EmptyRect
        TST.B     (SP)+
        BNE.S     SaveBitsBar.SaveBitsDone      ; no frame for an empty menu
        ; The frame goes 1 point out of the menu rectangle: down, to the right, up, and to the left.
        _PenNormal
        MOVE.W    left(A4),-(SP)
        SUBQ.W    #1,(SP)                       ; left - 1, for 3 calls
        MOVE.W    (SP),-(SP)
        MOVE.W    (SP),-(SP)
        MOVE.W    (A4),-(SP)
        _MoveTo
        MOVE.W    bottom(A4),-(SP)
        _LineTo
        MOVE.W    right(A4),-(SP)
        MOVE.W    bottom(A4),-(SP)
        _LineTo
        MOVE.W    right(A4),-(SP)
        MOVE.W    (A4),-(SP)
        SUBQ.W    #1,(SP)                       ; top - 1
        _LineTo
        MOVE.W    (A4),-(SP)
        SUBQ.W    #1,(SP)
        _LineTo
        ; Draw the shadow. A pen of 2 by 2 points goes along the bottom and the right side. It
        ; starts 2 points after the corner.
        MOVE.L    #$20002,-(SP)
        _PenSize
        MOVE.W    right(A4),D0
        MOVE.W    D0,-(SP)
        MOVE.W    (A4),-(SP)                    ; the last point: top + 2, right
        ADDQ.W    #2,(SP)
        MOVE.W    D0,-(SP)
        MOVE.W    bottom(A4),D0
        MOVE.W    D0,-(SP)                      ; the middle point: bottom, right
        MOVE.W    left(A4),-(SP)
        ADDQ.W    #2,(SP)
        MOVE.W    D0,-(SP)                      ; the first point: bottom, left + 2
        _MoveTo
        _LineTo
        _LineTo
        _PenNormal
        ; Add the menu to the block of the open menus.
SaveBitsBar.SaveBitsDone:
        MOVEA.L   MBSaveLoc,A0                  ; now the entry in MBSaveLoc
        MOVEA.L   (A0),A0
        ADDI.W    #mbEntrySize,lastMBSave(A0)
        MOVE.W    lastMBSave(A0),D0
        MOVE.L    mbMenuRect(A6),mbRectSave(A0,D0.W)
        MOVE.L    mbMenuRect+bottom(A6),mbRectSave+bottom(A0,D0.W)
        MOVE.L    SavedHandle,mbBitsSave(A0,D0.W) ; 0 = no memory: RestoreBitsBar makes the windows draw
        MOVE.W    -mbfMenuDir(A6),mbMenuDir(A0,D0.W) ; no code of this call wrote this word
        MOVE.W    mbfParam1(A6),D1
        MOVE.W    D1,mbMLOffset(A0,D0.W)
        MOVE.L    menuoH(A3,D1.W),mbMLHandle(A0,D0.W)
        RTS

;---------------------------------------------------------------------------------------------------
; CalcMenuRect                                                                              $03167C
;
; Calculates the rectangle of a menu that is not open. If the menu has no size, it first calls the
; MDEF for the size.
;
; Name:  Apple, StandardMBDF.a:2115
; In:    mbParam+2(A6).W  offset of the menu in the menu list
;        mbParam(A6).W  vertical mouse position for a submenu, 0 = a menu of the bar
;        A2.L  the color port of the Window Manager
;        A3.L  menu list
; Out:   mbMenuRect(A6)  the rectangle
;        D3.W  its left edge + menuWidth
; Uses:  D0, D1, D3, A0, A1, and what the menu definition routine, ResErrProc and the grafProcs of
;        the port change
; Apple: Toolbox/MenuMgr/StandardMBDF.a:2115-2138
;---------------------------------------------------------------------------------------------------
CalcMenuRect:
        MOVE.L    mbParam(A6),D0
        MOVE.W    mbParam(A6),-mbfMouseV(A6)
        MOVEA.L   menuoH(A3,D0.W),A1
        MOVE.W    menuLeft(A3,D0.W),D3
        ADD.W     portRect+left(A2),D3          ; D3 = the left edge of the title on the screen
        MOVEA.L   (A1),A0
        TST.L     menuWidth(A0)                 ; the width and the height
        BPL.S     CalcMenuRect.SkipCalcSize     ; the size is known
        MOVE.L    A1,-(SP)                      ; keep the menu on the stack
        MOVE.L    A1,-(SP)
        _CalcMenuSize                           ; the size is -1: calculate it
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A0),A0
CalcMenuRect.SkipCalcSize:
        BSR.S     MakeMRect                     ; the result goes to mbMenuRect
        RTS

;---------------------------------------------------------------------------------------------------
; MakeMRect                                                                                 $0316A8
;
; Calculates the rectangle of a menu from its size.
;
; A menu of the bar starts below the bar, at the left edge of its title. If less than 8 points
; are free at the right side of the screen, its right edge is 8 points before that side.
;
; The top of a submenu starts at the top of its item in the menu before it. This item is the one at
; the mouse. Then the routine corrects 2 cases:
;
;     - The top is less than 7 points below the bar: it is then 7 points below it.
;     - The bottom is less than 12 points above the end of the screen: the menu goes up to there.
;       A very long menu can thus start above the bar.
;
; The submenu opens to the same side as the menu before it. On the right, it covers 4 points of that
; menu, on the left 8 points. If there is no space on that side, it goes to the other side. If there
; is none there too, it covers more of the menu before it.
;
; Name:  Apple, StandardMBDF.a:2150
; In:    -mbfMouseV(A6).W  vertical mouse position for a submenu, 0 = a menu of the bar
;        D3.W  left edge of the title, only for a menu of the bar
;        A0.L  menu record, with its size
;        A2.L  the color port of the Window Manager
; Out:   mbMenuRect(A6)  the rectangle
;        -mbfMenuDir(A6).W  the side to which the menu opens
;        D3.W  the right edge of the rectangle
; Uses:  D0, D1, D3, A1, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMBDF.a:2150-2352. In 1994 the bar can be on a screen that does not
;        start at row 0
;---------------------------------------------------------------------------------------------------
MakeMRect:
        MOVE.W    -mbfMouseV(A6),D1
        BNE.S     MakeMRect.MakeHMRect
        ; A menu of the bar.
        CLR.W     -mbfMenuDir(A6)               ; 0 = mbRightDir
        MOVE.W    portRect(A2),D1               ; D1 = top: the first row below the bar
        ADD.W     MBarHeight,D1
        MOVE.W    D3,D0
        ADD.W     menuWidth(A0),D0
        ADDQ.W    #8,D0                         ; a margin of 8 points
        CMP.W     portRect+right(A2),D0
        BLE.S     MakeMRect.StoreRect           ; there is space
        MOVE.W    #mbLeftDir,-mbfMenuDir(A6)
        MOVE.W    portRect+right(A2),D3
        SUBQ.W    #8,D3
        SUB.W     menuWidth(A0),D3
        ; Write the rectangle: D1 = top, D3 = left.
MakeMRect.StoreRect:
        LEA       mbMenuRect(A6),A1
        MOVE.W    D1,(A1)+
        MOVE.W    D3,(A1)+
        ADD.W     menuHeight(A0),D1
        MOVE.W    D1,(A1)+
        ADD.W     menuWidth(A0),D3
        MOVE.W    D3,(A1)
        RTS
        ; A submenu. First find the item at the mouse in the menu before it: D2 goes down by the
        ; height of each item until it is below the mouse.
MakeMRect.MakeHMRect:
        MOVEM.L   D2-D5/A0-A3,-(SP)
        MOVE.L    D1,D5                         ; D5 = the mouse position
        BSR.W     GetSizes
        BSR.W     GetA1SaveData                 ; A1 = the entry of the menu before
        MOVE.W    mbTopScroll(A1),D2            ; the top of its item 1. It can scroll
        MOVEA.L   mbMLHandle(A1),A3
        MOVEA.L   (A3),A3
        MOVEQ     #1,D4                         ; D4 = item number
MakeMRect.ItemLoop:
        MOVE.W    D4,D0                         ; each item
        MOVEA.L   A3,A0
        BSR.W     GetItemRecord_MBDF
        BSR.W     GetItemHeight_MBDF            ; D0 = the height of the item
        ADD.W     D0,D2
        CMP.W     D5,D2
        BGT.S     MakeMRect.FoundItem           ; its bottom is below the mouse
        ADDQ.W    #1,D4
        BRA.S     MakeMRect.ItemLoop
MakeMRect.FoundItem:
        SUB.W     D0,D2                         ; the top of the item
        MOVE.W    D2,D1
        MOVEM.L   (SP)+,D2-D5/A0-A3             ; also A0 = the menu record of the submenu again
        SUBI.W    #7,D1                         ; the minimum is MBarHeight + 7
        CMP.W     MBarHeight,D1
        BGE.S     MakeMRect.SetBottom
        MOVE.W    MBarHeight,D1
MakeMRect.SetBottom:
        ADDQ.W    #7,D1                         ; the top is not in the menu bar
        MOVE.W    D1,D0
        ADD.W     menuHeight(A0),D0
        ADDI.W    #$C,D0                        ; a margin of 12 points
        CMP.W     portRect+bottom(A2),D0
        BLS.S     MakeMRect.BottomOK
        MOVE.W    portRect+bottom(A2),D0
        SUBI.W    #$C,D0
        SUB.W     menuHeight(A0),D0
        MOVE.W    D0,D1
        ; Then the side. D3 = the left edge.
MakeMRect.BottomOK:
        BSR.W     GetA1SaveData
        MOVE.W    mbMenuDir(A1),-mbfMenuDir(A6) ; the same side as the menu before
        CMPI.W    #mbLeftDir,-mbfMenuDir(A6)
        BEQ.S     MakeMRect.MenuToLeft
        MOVE.W    mbRectSave+right(A1),D0
        SUBI.W    #4,D0                         ; cover 4 points of the menu before
        MOVE.W    D0,D3
        ADD.W     menuWidth(A0),D0
        ADDQ.W    #8,D0                         ; a margin of 8 points
        CMP.W     portRect+right(A2),D0
        BLE.S     MakeMRect.DoneMakeH           ; there is space
        MOVE.W    #mbLeftDir,-mbfMenuDir(A6)    ; no space: to the left
        MOVE.W    mbRectSave+left(A1),D0
        SUB.W     menuWidth(A0),D0
        ADDQ.W    #8,D0                         ; cover 8 points of the menu before
        MOVE.W    D0,D3
        SUBQ.W    #8,D0
        CMP.W     portRect+left(A2),D0
        BGE.S     MakeMRect.DoneMakeH
        MOVE.W    portRect+left(A2),D0          ; no space here too: 8 points from the left side of the screen
        ADDQ.W    #8,D0
        MOVE.W    D0,D3
        CLR.W     -mbfMenuDir(A6)               ; the next submenu goes to the right
        BRA.S     MakeMRect.DoneMakeH
MakeMRect.MenuToLeft:
        MOVE.W    mbRectSave+left(A1),D0
        ADDI.W    #8,D0
        SUB.W     menuWidth(A0),D0
        MOVE.W    D0,D3
        SUBQ.W    #8,D0
        CMP.W     portRect+left(A2),D0
        BGT.S     MakeMRect.DoneMakeH           ; there is space
        CLR.W     -mbfMenuDir(A6)               ; no space: to the right
        MOVE.W    mbRectSave+right(A1),D0
        SUBQ.W    #4,D0
        MOVE.W    D0,D3
        ADD.W     menuWidth(A0),D0
        ADDQ.W    #8,D0
        CMP.W     portRect+right(A2),D0
        BLE.S     MakeMRect.DoneMakeH
        MOVE.W    portRect+right(A2),D0         ; no space here too: 8 points from the right side of the screen
        SUB.W     menuWidth(A0),D0
        SUBQ.W    #8,D0
        MOVE.W    D0,D3
        MOVE.W    #mbLeftDir,-mbfMenuDir(A6)
MakeMRect.DoneMakeH:
        BRA.W     MakeMRect.StoreRect

;---------------------------------------------------------------------------------------------------
; GetItemRecord_MBDF                                                                        $0317E8
;
; Finds an item in the data of a menu. After the menu title, each item has its text and then 4
; bytes: icon, command key, mark and style. A text with the length 0 ends the list. The Menu Manager
; has GetItemRecord for the same work. Its code is different.
;
; There is a fault after an item with 252 characters or more. The sum of 4 and the length is then
; more than 255, and the next MOVE.B keeps the high byte of D1. Thus the step from the next item is
; 256 bytes too long.
;
; Name:  Apple, StandardMBDF.a:2364 (GetItemRecord)
; In:    A0.L  menu record
;        D0.W  item number
; Out:   A0.L  text of the item, or 0 = no such item
;        A1.L  its 4 property bytes, or 0
;        Z flag  set = no such item
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a:3224-3270
;---------------------------------------------------------------------------------------------------
GetItemRecord_MBDF:
        TST.W     D0
        BLE.S     GetItemRecord_MBDF.NoItem     ; 0 and negative numbers are not items
        MOVEQ     #0,D1
        LEA       menuData(A0),A1
        MOVE.B    (A1)+,D1                      ; the length of the title
        ADDA.W    D1,A1                         ; A1 = the first item
GetItemRecord_MBDF.GetILoop:
        SUBQ.W    #1,D0
        BEQ.S     GetItemRecord_MBDF.GotItem    ; this is the item
        MOVE.B    (A1)+,D1
        BEQ.S     GetItemRecord_MBDF.NoItem     ; the end of the list
        ADDQ.W    #4,D1                         ; the text and 4 bytes
        ADDA.W    D1,A1
        BRA.S     GetItemRecord_MBDF.GetILoop
GetItemRecord_MBDF.NoItem:
        SUBA.L    A0,A0
        MOVEA.L   A0,A1
        MOVE.L    A0,D0                         ; sets the Z flag
        RTS
GetItemRecord_MBDF.GotItem:
        TST.B     (A1)
        BEQ.S     GetItemRecord_MBDF.NoItem     ; the end of the list
        MOVEA.L   A1,A0                         ; the text
        MOVE.B    (A1)+,D1
        ADDA.W    D1,A1                         ; the properties. ADDA does not change the Z flag: it is clear from the length
        RTS

;---------------------------------------------------------------------------------------------------
; GetSizes                                                                                  $031818
;
; Gets the sizes of the system font for the heights of the menu items. The MDEF calculates the
; same height, but its test for Chicago is different.
;
; Name:  Apple, StandardMBDF.a:2500
; In:    A6.L  frame of the MBDF
; Out:   -mbfHeight(A6).W  the height of a line: ascent + descent + leading
; Uses:  D0-D2, A0-A2, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMBDF.a:2500-2511
;---------------------------------------------------------------------------------------------------
GetSizes:
        LEA       -mbfFontInfo(A6),A2
        MOVE.L    A2,-(SP)
        _GetFontInfo
        MOVE.W    (A2)+,D0                      ; ascent
        ADD.W     (A2)+,D0                      ; + descent
        ; If the maximum width is 14, the code thinks that the font is Chicago, and uses 12. The
        ; MDEF needs this width. The MBDF does not.
        CMPI.W    #$E,(A2)
        BNE.S     GetSizes.notChicago           ; not 14
        SUBQ.W    #2,(A2)
GetSizes.notChicago:
        ADDQ.W    #2,A2                         ; to the leading
        ADD.W     D0,(A2)                       ; mbfHeight = ascent + descent + leading
        RTS

;---------------------------------------------------------------------------------------------------
; GetItemHeight_MBDF                                                                        $031832
;
; Finds the height of a menu item: 36 rows with an icon, or the height of a line. The command
; character $1C tells that the icon number is not an icon, but a script. GetItemHeight in the MDEF
; does the same.
;
; Name:  Apple, StandardMBDF.a:2519 (GetItemHeight)
; In:    A1.L  the 4 property bytes of the item
;        -mbfHeight(A6).W  the height of a line
; Out:   D0.W  the height
; Uses:  D0
; Apple: Toolbox/MenuMgr/StandardMBDF.a:2519-2534. In 1994 the icon can have 2 sizes
;---------------------------------------------------------------------------------------------------
GetItemHeight_MBDF:
        MOVE.W    -mbfHeight(A6),D0
        CMPI.B    #$1C,itemCmd(A1)              ; the item has a script number
        BEQ.S     GetItemHeight_MBDF.gotHeight
        TST.B     itemIcon(A1)
        BEQ.S     GetItemHeight_MBDF.gotHeight  ; no icon
        MOVEQ     #$24,D0
GetItemHeight_MBDF.gotHeight:
        RTS

;---------------------------------------------------------------------------------------------------
; SaveDemBits                                                                               $031846
;
; Copies the points of TempRect from the screen into the heap. The copy has 2 blocks: a PixMap, and
; its pixels. The PixMap gets its bits for each pixel from TheGDevice, usually this screen. It uses
; the color table of the screen itself, not a copy of it.
;
; At the end the 2 blocks have no lock, and can move. Thus baseAddr of the PixMap does not have the
; address of the pixels, but their handle. RestoreDemBits makes it an address again.
;
; Name:  Apple, StandardMBDF.a:2549
; In:    TempRect  the rectangle
;        A2.L  the color port of the Window Manager
;        A6.L  frame of the MBDF
; Out:   SavedHandle  handle of the PixMap, 0 = no memory
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMBDF.a:2549-2556. In 1994 it calls _SaveBits
;---------------------------------------------------------------------------------------------------
SaveDemBits:
        MOVEM.L   D3-D4/A3-A4,-(SP)
        ; D3 = the words of a row, for 1 bit a pixel. D4 = the number of rows.
        MOVEQ     #$F,D3
        LEA       TempRect,A3
        ADD.W     right(A3),D3                  ; + 15: the next multiple of 16
        SUB.W     left(A3),D3
        MOVE.W    bottom(A3),D4
        SUB.W     (A3),D4
        LSR.W     #4,D3
        ADD.W     D3,D3                         ; bytes
        BSR.W     GetPixelDepth                 ; A1 = the PixMap of the screen
        MOVE.L    pmTable(A1),-mbfColorTbl(A6)
        MULU.W    -mbfDepth(A6),D3              ; bytes of a row, for all bits of a pixel
        SUBQ.W    #4,SP                         ; space for the result
        _NewPixMap
        MOVE.L    (SP)+,D0
        BEQ.S     SaveDemBits.none
        MOVEA.L   D0,A0
        _HLock
        MOVE.L    A0,SavedHandle                ; the lock stays on during the calls below
        MOVEA.L   (A0),A4
        MOVEA.L   pmTable(A4),A0                ; the empty color table of the new PixMap
        _DisposHandle
        MOVE.L    -mbfColorTbl(A6),pmTable(A4)
        MOVE.L    D4,D0
        MULU.W    D3,D0                         ; the size of the pixels
        _NewHandle
        BNE.S     SaveDemBits.noPixels
        _HLock
        MOVEA.L   (A0),A0
        MOVE.L    A0,pmBaseAddr(A4)
        MOVE.W    D3,pmRowBytes(A4)
        BSET      #7,pmRowBytes(A4)             ; the flag of a PixMap in the high byte
        MOVE.L    (A3),pmBounds(A4)
        MOVE.L    bottom(A3),pmBounds+bottom(A4)
        PEA       portPixMap(A2)                ; source: the screen
        MOVEA.L   SavedHandle,A0
        MOVEA.L   (A0),A0
        MOVE.L    A0,-(SP)                      ; destination: the copy
        BSR.S     CopyMenuBits
        MOVEA.L   SavedHandle,A0
        _HUnlock
        MOVEA.L   (A0),A4
        MOVEA.L   pmBaseAddr(A4),A0             ; back from the address of the pixels to their handle
        _RecoverHandle
        _HUnlock
        MOVE.L    A0,pmBaseAddr(A4)             ; the handle, in place of the address
SaveDemBits.exit:
        MOVEM.L   (SP)+,D3-D4/A3-A4
        RTS
SaveDemBits.noPixels:
        MOVEA.L   SavedHandle,A0                ; only this block: the color table is that of the screen
        _DisposHandle
SaveDemBits.none:
        CLR.L     SavedHandle
        BRA.S     SaveDemBits.exit

;---------------------------------------------------------------------------------------------------
; CopyMenuBits                                                                              $0318E0
;
; Does the _CopyBits call for the copy of the screen, in the two directions. The caller puts the
; first two arguments on the stack. The routine removes its return address, adds the other
; arguments, and puts the address back.
;
; Name:  ours
; In:    8(SP).L  source: the PixMap of the copy, or portPixMap of the color port (the screen)
;        4(SP).L  destination: the other one
;        A0.L  PixMap record of the copy. Its bounds are the two rectangles
; Out:   none
; Uses:  D0-D2, D4, A0, A1, and what the grafProcs of the port change
;---------------------------------------------------------------------------------------------------
CopyMenuBits:
        MOVE.L    (SP)+,D4
        PEA       bounds(A0)
        MOVE.L    (SP),-(SP)                    ; the same rectangle for the destination
        CLR.W     -(SP)                         ; srcCopy
        CLR.L     -(SP)                         ; no mask region
        _CopyBits
        MOVE.L    D4,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; RestoreBitsBar                                                                            $0318F2
;
; For message 8. It closes the menu that opened last: it puts the pixels behind it back on the
; screen. If there is no copy, the code at MakeUpdate makes the windows draw this area.
;
; Name:  Apple, StandardMBDF.a:2609
; In:    MBSaveLoc  the block of the open menus
;        A2.L  the color port of the Window Manager
; Out:   MBSaveLoc  the block has one menu less
; Uses:  D0-D2, D4, A0, A1, and what the window definition functions, the routine in DeskHook,
;        ResErrProc and the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMBDF.a:2609-2626
;---------------------------------------------------------------------------------------------------
RestoreBitsBar:
        BSR.W     FullClip_MBDF
        BSR.S     GetA0SaveData
        MOVEA.L   mbBitsSave(A0),A0
        MOVE.L    A0,D0
        BEQ.S     MakeUpdate                    ; no copy
        MOVE.L    A0,-(SP)                      ; the argument. A0 has it too
        BSR.S     RestoreDemBits
        ADDQ.W    #4,SP
        MOVEA.L   MBSaveLoc,A0
        MOVEA.L   (A0),A0
        SUBI.W    #mbEntrySize,lastMBSave(A0)
        RTS

;---------------------------------------------------------------------------------------------------
; RestoreDemBits                                                                            $031912
;
; Copies the pixels that SaveDemBits kept back to the screen, and releases the 2 blocks of the copy.
; The color table is that of the screen, thus it stays.
;
; Name:  ours, made from SaveDemBits in StandardMBDF.a:2549
; In:    4(SP).L  handle of the PixMap. The caller removes it
;        A0.L  the same handle
;        A2.L  the color port of the Window Manager
; Out:   none
; Uses:  D0-D2, D4, A0, A1, and what the grafProcs of the port change
;---------------------------------------------------------------------------------------------------
RestoreDemBits:
        MOVEA.L   (A0),A1
        MOVEA.L   pmBaseAddr(A1),A0             ; the handle of the pixels
        _HLock
        MOVE.L    (A0),pmBaseAddr(A1)           ; the address, which CopyBits needs
        MOVEA.L   4(SP),A0
        _HLock
        MOVEA.L   (A0),A0
        MOVE.L    A0,-(SP)                      ; source: the copy
        PEA       portPixMap(A2)                ; destination: the screen
        BSR.S     CopyMenuBits
        MOVEA.L   4(SP),A0                      ; the argument
        MOVEA.L   (A0),A0
        MOVEA.L   pmBaseAddr(A0),A0
        _RecoverHandle                          ; from the address of the pixels to their handle
        _DisposHandle
        MOVEA.L   4(SP),A0
        _DisposHandle
        RTS

;---------------------------------------------------------------------------------------------------
; GetA0SaveData                                                                             $03193E
;
; Gets the entry of the last open menu.
;
; Name:  Apple, StandardMBDF.a:2564
; In:    MBSaveLoc  the block of the open menus
; Out:   A0.L  address of the entry
; Uses:  A0
; Apple: Toolbox/MenuMgr/StandardMBDF.a:2564-2568
;---------------------------------------------------------------------------------------------------
GetA0SaveData:
        MOVEA.L   MBSaveLoc,A0
        MOVEA.L   (A0),A0
        ADDA.W    lastMBSave(A0),A0
        RTS

;---------------------------------------------------------------------------------------------------
; GetA1SaveData                                                                             $031948
;
; Gets the entry of the last open menu into A1, as GetA0SaveData does into A0.
;
; Name:  Apple, StandardMBDF.a:2576
; In:    MBSaveLoc  the block of the open menus
;        A6.L  frame of the MBDF, with mbMenuRect, for MakeUpdate
; Out:   A1.L  address of the entry
; Uses:  A1
; Apple: Toolbox/MenuMgr/StandardMBDF.a:2576-2579
;---------------------------------------------------------------------------------------------------
GetA1SaveData:
        MOVEA.L   MBSaveLoc,A1
        MOVEA.L   (A1),A1
        ADDA.W    lastMBSave(A1),A1
        RTS
MakeUpdate:
        ; MakeUpdate is the part of RestoreBitsBar for a menu without a copy of the
        ; pixels.
        ; It calls PaintBehind for the menu with its frame and shadow. The windows there get update
        ; events.
        LEA       mbMenuRect(A6),A1
        MOVEA.L   MBSaveLoc,A0
        MOVEA.L   (A0),A0
        MOVE.W    lastMBSave(A0),D0
        MOVE.L    mbRectSave(A0,D0.W),(A1)+
        MOVE.L    mbRectSave+bottom(A0,D0.W),(A1)+
        ADDQ.W    #2,-(A1)                      ; right + 2
        ADDQ.W    #2,-(A1)                      ; bottom + 2
        SUBQ.W    #1,-(A1)                      ; left - 1
        SUBQ.W    #1,-(A1)                      ; top - 1
        SUBQ.W    #4,SP                         ; the region stays on the stack for the 3 calls
        _NewRgn
        MOVE.L    (SP),-(SP)
        PEA       mbMenuRect(A6)
        _RectRgn
        SUBQ.W    #4,SP                         ; space for the result, which is the first argument of PaintBehind
        _FrontWindow
        MOVE.L    4(SP),-(SP)
        _PaintBehind
        _DisposRgn
        MOVEA.L   MBSaveLoc,A0
        MOVEA.L   (A0),A0
        SUBI.W    #mbEntrySize,lastMBSave(A0)
        RTS

;---------------------------------------------------------------------------------------------------
; GetRectBar                                                                                $031992
;
; For message 9. It gets the rectangle of a menu. If the menu is open, this is the rectangle in the
; block of the open menus. If not, the routine calculates it. MenuSelect calls it before it opens a
; menu, and again in its loop.
;
; Name:  Apple, StandardMBDF.a:2649
; In:    mbParam+2(A6).W  offset of the menu in the menu list
;        mbParam(A6).W  vertical mouse position for a submenu, 0 = a menu of the bar
;        A2.L  the color port of the Window Manager
;        A3.L  menu list
; Out:   mbfResult(A6).L  address of the rectangle: TempRect, or an address in the block of the
;                         open menus, which has no lock
; Uses:  D0, D1, D3, A0, A1, and what the menu definition routine, ResErrProc and the grafProcs of
;        the port change
; Apple: Toolbox/MenuMgr/StandardMBDF.a:2649-2677
;---------------------------------------------------------------------------------------------------
GetRectBar:
        MOVE.L    mbParam(A6),D0                ; only the low word counts
        MOVEA.L   MBSaveLoc,A0
        MOVEA.L   (A0),A0
        MOVE.W    lastMBSave(A0),D1
        BEQ.S     GetRectBar.MenuNotFound       ; no menu is open
GetRectBar.MenuLoop:
        CMP.W     mbMLOffset(A0,D1.W),D0
        BEQ.S     GetRectBar.MenuFound
        SUBI.W    #mbEntrySize,D1
        BEQ.S     GetRectBar.MenuNotFound
        BRA.S     GetRectBar.MenuLoop
GetRectBar.MenuFound:
        LEA       mbRectSave(A0,D1.W),A1
        MOVE.L    A1,mbfResult(A6)
GetRectBar.RectBarDone:
        RTS
GetRectBar.MenuNotFound:
        BSR.W     CalcMenuRect
        LEA       TempRect,A0
        LEA       mbMenuRect(A6),A1
        MOVE.L    (A1),(A0)
        MOVE.L    bottom(A1),bottom(A0)
        MOVE.L    A0,mbfResult(A6)
        BRA.S     GetRectBar.RectBarDone

;---------------------------------------------------------------------------------------------------
; SaveAltBar                                                                                $0319D2
;
; For message 10. It keeps the 2 variables of the MDEF for the scroll of a menu. The Menu Manager
; calls it after the MDEF draws a menu or finds an item. Each menu has its own scroll position.
;
; Name:  Apple, StandardMBDF.a:2694
; In:    mbParam+2(A6).W  offset of the menu in the menu list
;        TopMenuItem, AtMenuBottom  the values of this menu
; Out:   mbTopScroll and mbBotScroll of its entry, if the menu is open
; Uses:  D0, D1, A0
; Apple: Toolbox/MenuMgr/StandardMBDF.a:2694-2710
;---------------------------------------------------------------------------------------------------
SaveAltBar:
        MOVE.L    mbParam(A6),D0
        MOVEA.L   MBSaveLoc,A0
        MOVEA.L   (A0),A0
        MOVE.W    lastMBSave(A0),D1
        BEQ.S     SaveAltBar.SaveAltBarDone     ; no menu is open
SaveAltBar.MenuLoop:
        CMP.W     mbMLOffset(A0,D1.W),D0
        BEQ.S     SaveAltBar.MenuFound
        SUBI.W    #mbEntrySize,D1
        BEQ.S     SaveAltBar.SaveAltBarDone
        BRA.S     SaveAltBar.MenuLoop
SaveAltBar.MenuFound:
        MOVE.W    TopMenuItem,mbTopScroll(A0,D1.W)
        MOVE.W    AtMenuBottom,mbBotScroll(A0,D1.W)
SaveAltBar.SaveAltBarDone:
        RTS

;---------------------------------------------------------------------------------------------------
; ResetScrollBar                                                                            $0319FC
;
; For message 11. It gives the MDEF the scroll position of a menu again. This is necessary when a
; submenu was open, because the MDEF has only one pair of variables.
;
; Name:  Apple, StandardMBDF.a:2726
; In:    mbParam+2(A6).W  offset of the menu in the menu list
; Out:   TopMenuItem, AtMenuBottom  the values of this menu, if it is open
; Uses:  D0, D1, A0
; Apple: Toolbox/MenuMgr/StandardMBDF.a:2726-2742
;---------------------------------------------------------------------------------------------------
ResetScrollBar:
        MOVE.L    mbParam(A6),D0
        MOVEA.L   MBSaveLoc,A0
        MOVEA.L   (A0),A0
        MOVE.W    lastMBSave(A0),D1
        BEQ.S     ResetScrollBar.ResetBarDone   ; no menu is open
ResetScrollBar.MenuLoop:
        CMP.W     mbMLOffset(A0,D1.W),D0
        BEQ.S     ResetScrollBar.MenuFound
        SUBI.W    #mbEntrySize,D1
        BEQ.S     ResetScrollBar.ResetBarDone
        BRA.S     ResetScrollBar.MenuLoop
ResetScrollBar.MenuFound:
        MOVE.W    mbTopScroll(A0,D1.W),TopMenuItem
        MOVE.W    mbBotScroll(A0,D1.W),AtMenuBottom
ResetScrollBar.ResetBarDone:
        RTS

;---------------------------------------------------------------------------------------------------
; ReturnMenuRgn                                                                             $031A26
;
; For message 12. It makes a region of the caller the rectangle of the menu bar. The region does not
; have the round corners.
;
; Name:  Apple, StandardMBDF.a:2751
; In:    mbParam(A6).L  the region, a handle
;        A2.L  the color port of the Window Manager
; Out:   mbfResult(A6).L  the same handle
; Uses:  D0, A0, A1
; Apple: Toolbox/MenuMgr/StandardMBDF.a:2751-2768
;---------------------------------------------------------------------------------------------------
ReturnMenuRgn:
        MOVE.L    mbParam(A6),-(SP)
        MOVE.W    portRect+left(A2),-(SP)
        MOVE.W    portRect(A2),-(SP)
        MOVE.W    portRect+right(A2),-(SP)
        MOVE.W    portRect(A2),-(SP)
        MOVE.W    MBarHeight,D0
        ADD.W     D0,(SP)
        _SetRecRgn
        MOVE.L    mbParam(A6),mbfResult(A6)
        RTS
AppleImage4:
        ; The apple in color for DrawColorApple: 13 rows of 16 pixels, 4 bits a pixel. A digit is a
        ; number in AppleColors, 0 (.) = white.
        DC.L      $00000000,$01100000           ; .........11.....
        DC.L      $00000000,$11000000           ; ........11......
        DC.L      $00000000,$10000000           ; ........1.......
        DC.L      $00001111,$01110000           ; ....1111.111....
        DC.L      $00011111,$11111000           ; ...1111111111...
        DC.L      $00022222,$22200000           ; ...22222222.....
        DC.L      $00033333,$33300000           ; ...33333333.....
        DC.L      $00033333,$33300000           ; ...33333333.....
        DC.L      $00044444,$44444000           ; ...4444444444...
        DC.L      $00004444,$44444000           ; ....444444444...
        DC.L      $00005555,$55550000           ; ....55555555....
        DC.L      $00000666,$66660000           ; .....6666666....
        DC.L      $00000066,$06600000           ; ......66.66.....
AppleMask:
        ; The mask of the apple, 1 bit a pixel.
        DC.W      $0060                         ; .........##.....
        DC.W      $00C0                         ; ........##......
        DC.W      $0080                         ; ........#.......
        DC.W      $0F70                         ; ....####.###....
        DC.W      $1FF8                         ; ...##########...
        DC.W      $1FE0                         ; ...########.....
        DC.W      $1FE0                         ; ...########.....
        DC.W      $1FE0                         ; ...########.....
        DC.W      $1FF8                         ; ...##########...
        DC.W      $0FF8                         ; ....#########...
        DC.W      $0FF0                         ; ....########....
        DC.W      $07F0                         ; .....#######....
        DC.W      $0360                         ; ......##.##.....
AppleColors:
        ; The color table of the apple.
        DC.L      $00005000                     ; ctSeed
        DC.W      0                             ; the flags
        DC.W      8-1                           ; ctSize: 8 colors
        DC.W      0,$FFFF,$FFFF,$FFFF           ; white: number, red, green, blue
        DC.W      1,$0000,$9E9E,$0000           ; green
        DC.W      2,$FFFF,$E6E6,$0000           ; yellow
        DC.W      3,$FFFF,$8C8C,$3232           ; orange
        DC.W      4,$FAFA,$0000,$3939           ; red
        DC.W      5,$DEDE,$0000,$BFBF           ; purple
        DC.W      6,$0000,$0000,$EAEA           ; blue
        DC.W      7,$0000,$0000,$0000           ; black, not in the picture
AppleColorsEnd:
        DC.L      0                             ; no code reads this long
