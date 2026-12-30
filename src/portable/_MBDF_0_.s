; _MBDF_0_.s
; MBDF 0: the menu bar (Toolbox/MenuMgr/StandardMBDF.a)
; $032C30-$0339F0
;
; This resource draws the menu bar and the empty box of an open menu, and keeps the pixels behind
; the box. The MDEF draws the items in the box. The Menu Manager and FindWindow of the Window
; Manager call the MBDF through CALLMBARPROC. The Notification Manager has its own routine for the
; call. The menu list and the messages are in MMGR.s.
;
; MenuBarDefProc makes WMgrPort, the port of the Window Manager, the current port. The font is the
; system font. The routine of each message gets this port in A2 and the menu list in A3. A menu is
; an offset in the list. Many routines have a part for Color QuickDraw. This ROM does not have it,
; thus -mbfOnColor(A6) is 0 and these parts do not run.
;
; THE BAR. CalcBar puts the positions of the titles into the menu list. All its numbers start at the
; left side of the screen.
;
;     left edge of the first title    10
;     left edge of the next title     + the width of the text + 13
;     start of the text               the left edge + 8
;     area of the highlight           from the left edge - 1 to the next left edge + 4
;     baseline                        ascent + leading + 1, from the top of the screen
;     black line below the bar        row MBarHeight - 1
;
; On the display of the machine, the bar is a rectangle. If NTSC is not 0, the picture goes to
; another screen, and the bar has round corners at the top. DrawBar with the parameter -1 draws only
; the empty bar.
;
; THE HIGHLIGHT. DoSelected first keeps the pixels behind the title. Then it draws the title again
; in white on black. DoNormal puts the pixels back, and draws the full bar if there is no copy. The
; handle of the copy is menuTitleSave, in the menu list. FlipBar, for the menu offset 0, inverts the
; full bar.
;
; THE OPEN MENUS. With submenus, more than one box can be open. MBSaveLoc has the handle of a block
; in the system heap. InitBar makes it one time after the start of the system. The first word,
; lastMBSave, is the offset of the last open menu. The Menu Manager and the MDEF keep more values in
; the header. After the header there is space for 5 menus, 28 bytes for each:
;
;     0      mbRectSave, the rectangle of the menu, without its frame
;     8      mbBitsSave, the handle of the copy of the pixels, or 0
;     $C     mbMenuDir, the side to which the menu opened: 0 = right, 1 = left
;     $E     mbMLOffset, the offset in the menu list
;     $10    mbMLHandle, the menu
;     $14    mbTopScroll and mbBotScroll, the scroll position of the menu
;
; HOW A BOX OPENS. GetRectBar gives the rectangle. If the menu is not open, MakeMRect calculates it
; from the size of the menu. If the size is not known, the MDEF calculates it first. A submenu
; starts near its item, and opens to the same side as the menu before it if there is space. For a
; pop-up menu, the MDEF calculates the rectangle. SaveBitsBar then keeps the pixels, erases the box,
; draws the frame and the shadow, and adds the entry.
;
; HOW IT CLOSES. RestoreBitsBar puts the pixels of the last box back, thus no window must draw
; again. If there was no memory for the copy, _PaintBehind makes update events for the windows.
;
; THE COPY. SaveDemBits copies a part of the screen for a title or a box. It makes 2 blocks: a
; BitMap record and the pixels. If the trap _OSDispatch is there, the pixels go into the temporary
; memory of MultiFinder. If this memory is not sufficient, or without the trap, they go into the
; usual heap. The first byte of the pixel block tells which one it is. While the title has the
; highlight or the box is open, the 2 blocks can move. In this time baseAddr has the handle of the
; pixels, not their address.
;
; A SMALL ICON IN THE BAR. MoveSICNToAM draws the icon of a notification in the place of the apple,
; or draws the apple again. The first menu must have the title $14, the apple.
;
; FAULTS. CalcBar, HiliteBar, GetItemRecord_MBDF and GetItemHeight_MBDF have faults.

        DC.L      $C0000DC0,$000000DC           ; header of a heap block: its length with this header, then the relative handle

;---------------------------------------------------------------------------------------------------
; _MBDF_0_                                                                                  $032C38
;
; The start of resource 'MBDF' 0, the definition of the menu bar. CALLMBARPROC calls it with a
; message from 0 to 3 or from 5 to 11, and the Notification Manager with 13. No code of the ROM
; sends 4 or 12. A number above 13 does nothing.
;
; MenuBarDefProc makes the port of the Window Manager the current port, with the system font. It
; locks the menu list and calls the routine of the message. This routine gets the port in A2 and the
; menu list in A3. At the end, the port of the caller is the current port again, and the menu list
; has no lock.
;
; The code for color is only for a ROM with Color QuickDraw. ROM85 is $7FFF in this machine. Thus
; mbfOnColor is 0, the port is WMgrPort, and the color code does not run.
;
; In:    $C(SP).W  variant. This MBDF ignores it
;        $A(SP).W  message
;        8(SP).W  parameter 1, only for messages 7 and 13
;        4(SP).L  parameter 2
; Out:   $E(SP).L  result. Only messages 1, 9, 12 and 13 write it
; Uses:  D0-D2, A0, A1, and what the menu definition routine, the window definition functions, the
;        routine in DeskHook, ResErrProc and the grafProcs of the port change, but not D3-D5 and
;        A2-A4
; Apple: Toolbox/MenuMgr/StandardMBDF.a:365-479
;---------------------------------------------------------------------------------------------------
_MBDF_0_:
        BRA.S     MenuBarDefProc
        DC.W      0                             ; flags
        DC.B      'MBDF'                        ; the type of this resource
        DC.W      0                             ; its ID
        DC.B      $00,$0C                       ; version 12: that of System 6.0 (StandardMBDF.a:390)
MenuBarDefProc:
        LINK.W    A6,#-mbfFontRec
        MOVEM.L   D3-D5/A2-A4,-(SP)
        MOVEA.L   (A5),A0                       ; the QuickDraw globals
        MOVE.L    (A0),-(SP)                    ; thePort stays on the stack for the _SetPort at the end
        CLR.W     -mbfOnColor(A6)               ; this clears mbfOnLCD too
        CMPI.W    #$3FFF,ROM85                  ; $3FFF = the first ROM with Color QuickDraw
        SLS       -mbfOnColor(A6)               ; 0 in this machine
        ; The display of the Portable has square corners. Thus the bar does not get round corners
        ; there.
        MOVEA.L   ROMBase,A0
        CMPI.B    #3,MachineNumber(A0)          ; 3 = the Portable
        BNE.S     _MBDF_0_.select               ; another machine
        TST.B     NTSC                          ; 0 = the internal display
        BNE.S     _MBDF_0_.select               ; a video signal for another screen: round corners
        BSET      #7,-mbfOnLCD(A6)
_MBDF_0_.select:
        TST.B     -mbfOnColor(A6)
        BEQ.S     _MBDF_0_.SetBWPort
        MOVEA.L   WMgrCPort,A2                  ; A2 = the port for all routines below
        BRA.S     _MBDF_0_.setPort
_MBDF_0_.SetBWPort:
        MOVEA.L   WMgrPort,A2                   ; the port of this machine
_MBDF_0_.setPort:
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
        CMPI.W    #$D,D0
        BHI.S     _MBDF_0_.InvalidMsg           ; more than 13: no such message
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
        DC.W      DrawBar-_MBDF_0_.GoBarProc    ; 0: draw the bar
        DC.W      HitBar-_MBDF_0_.GoBarProc     ; 1: find the menu at a point
        DC.W      CalcBar-_MBDF_0_.GoBarProc    ; 2: calculate the positions of the titles
        DC.W      InitBar-_MBDF_0_.GoBarProc    ; 3: initialize
        DC.W      DisposeBar-_MBDF_0_.GoBarProc ; 4: no work
        DC.W      HiliteBar-_MBDF_0_.GoBarProc  ; 5: highlight a title
        DC.W      HeightBar-_MBDF_0_.GoBarProc  ; 6: calculate the height of the bar
        DC.W      SaveBitsBar-_MBDF_0_.GoBarProc ; 7: keep the pixels, draw the box of a menu
        DC.W      RestoreBitsBar-_MBDF_0_.GoBarProc ; 8: close the last menu
        DC.W      GetRectBar-_MBDF_0_.GoBarProc ; 9: get the rectangle of a menu
        DC.W      SaveAltBar-_MBDF_0_.GoBarProc ; 10: keep the scroll position
        DC.W      ResetScrollBar-_MBDF_0_.GoBarProc ; 11: set the scroll position again
        DC.W      ReturnMenuRgn-_MBDF_0_.GoBarProc ; 12: get the region of the bar
        DC.W      MoveSICNToAM-_MBDF_0_.GoBarProc ; 13: put a small icon in the place of the apple

;---------------------------------------------------------------------------------------------------
; FullClip_MBDF                                                                             $032CEE
;
; Makes the clip region of the port as large as possible. It uses the region wideOpen of QuickDraw,
; and does not make a region.
;
; Name:  Apple, StandardMBDF.a:489 (FullClip)
; In:    A2.L  the port of the Window Manager, the current port
;        A5.L  address of the pointer to the QuickDraw globals
; Out:   none
; Uses:  D0, A0, A1
; Apple: Toolbox/MenuMgr/StandardMBDF.a:489-494
;---------------------------------------------------------------------------------------------------
FullClip_MBDF:
        MOVEA.L   (A5),A0
        MOVE.L    wideOpen(A0),-(SP)
        _SetClip
        RTS

;---------------------------------------------------------------------------------------------------
; InitBar                                                                                   $032CF8
;
; For message 3. It records that no menu is open. The first call after the start of the system also
; makes the block that has the data of the open menus. This block stays in the system heap.
;
; The block has a header, and then space for 5 menus of mbEntrySize bytes. The first word,
; lastMBSave, is the offset of the last open menu, 0 = none. The header has a longer space than it
; needs. Thus the offset of each menu is a multiple of mbEntrySize:
;
;     mbRectSave   rectangle of the menu
;     mbBitsSave   BitMap handle with the pixels behind it, 0 = no copy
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
; DisposeBar                                                                                $032D18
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
; HeightBar                                                                                 $032D1A
;
; For message 6, which CalcMBHeight sends. It calculates the height of the menu bar from the
; system font.
;
; Name:  Apple, StandardMBDF.a:542
; In:    none
; Out:   MBarHeight  ascent + descent + leading + 4
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMBDF.a:542-549
;---------------------------------------------------------------------------------------------------
HeightBar:
        BSR.S     GetMenuInfo
        MOVEQ     #3,D1                         ; 3, and 1 is in the ascent of GetMenuInfo: 4 more points
        ADD.W     D0,D1                         ; + descent
        SWAP      D0
        ADD.W     D0,D1                         ; + ascent
        MOVE.W    D1,MBarHeight
        RTS

;---------------------------------------------------------------------------------------------------
; GetMenuInfo                                                                               $032D2A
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
; GetMenuAscent                                                                             $032D40
;
; Calculates the vertical position of the baseline of the titles.
;
; Name:  Apple, StandardMBDF.a:577
; In:    A2.L  the port of the Window Manager
; Out:   D4.L  ascent + leading + 1 + the top of the portRect
; Uses:  D0-D2, D4, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMBDF.a:577-583
;---------------------------------------------------------------------------------------------------
GetMenuAscent:
        BSR.S     GetMenuInfo
        SWAP      D0                            ; ascent
        ADD.W     portRect(A2),D0               ; + the first row of the screen
        MOVEQ     #0,D4                         ; the high word is 0
        MOVE.W    D0,D4
        RTS

;---------------------------------------------------------------------------------------------------
; ClipMBar                                                                                  $032D4E
;
; Sets the clip region of the port to the menu bar: the width of the screen and MBarHeight rows.
;
; Name:  Apple, StandardMBDF.a:591
; In:    A2.L  the port of the Window Manager
; Out:   none
; Uses:  D0, A0, A1
; Apple: Toolbox/MenuMgr/StandardMBDF.a:591-604
;---------------------------------------------------------------------------------------------------
ClipMBar:
        MOVE.L    clipRgn(A2),-(SP)
        MOVE.W    portRect+left(A2),-(SP)       ; left
        MOVE.W    portRect(A2),-(SP)            ; top
        MOVE.W    portRect+right(A2),-(SP)      ; right
        MOVE.W    portRect(A2),-(SP)            ; bottom = top + MBarHeight
        MOVE.W    MBarHeight,D0
        ADD.W     D0,(SP)
        _SetRecRgn
        RTS

;---------------------------------------------------------------------------------------------------
; DrawBar                                                                                   $032D6C
;
; For message 0. It draws the menu bar and then the titles, or only one title. On the internal
; display the bar has square corners. On another screen, it has round corners at the top. The title
; with the highlight comes last.
;
; DoSelected makes a new copy of the pixels behind the title with the highlight. If the menu list
; has the handle of an older copy, that copy is lost and stays in the heap. DrawMenuBar prevents
; this: it calls _HiliteMenu with 0 before the message.
;
; Name:  Apple, StandardMBDF.a:637
; In:    mbParam(A6).L  -1 = only the empty bar, 0 or less = the bar and all titles, more than 0 =
;                       the offset in the menu list of the one title to draw
;        A2.L  the port of the Window Manager
;        A3.L  menu list
; Out:   none. With -1, the clip region of the port stays the menu bar
; Uses:  D0-D4, A0, A1, A4, and what ResErrProc and the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMBDF.a:637-881
;---------------------------------------------------------------------------------------------------
DrawBar:
        BSR.S     ClipMBar
        MOVE.L    mbParam(A6),D3
        BGT.W     DrawBar.Its1Title             ; only one title
        TST.B     -mbfOnColor(A6)
        BEQ.S     DrawBar.DoErase               ; no color: always so in this machine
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
        ; Erase the full screen, but the clip region lets only the bar change.
DrawBar.DoErase:
        PEA       portRect(A2)
        BTST      #7,-mbfOnLCD(A6)
        BEQ.S     DrawBar.regErase              ; not the internal display
        _EraseRect
        BRA.S     DrawBar.doneErase
DrawBar.regErase:
        MOVE.L    #screenRadius,-(SP)           ; the ovals of the corners: 16 by 16
        _EraseRoundRect
DrawBar.doneErase:
        TST.B     -mbfOnColor(A6)
        BEQ.S     DrawBar.notColor
        PEA       RGBBlack                      ; black on white, for the corners
        PEA       RGBWhite
        _RGBBackColor
        _RGBForeColor
        ; Make the corners black, if they are round. The frame is 3 pixels wide and starts 3 pixels
        ; out of the screen, thus only its corners show.
DrawBar.notColor:
        MOVE.L    portRect(A2),TempRect
        MOVE.L    portRect+bottom(A2),TempRect+bottom
        LEA       TempRect,A0
        BTST      #7,-mbfOnLCD(A6)
        BNE.S     DrawBar.skipFrame             ; the internal display: no corners
        MOVE.L    A0,-(SP)
        MOVE.L    #-$20003,-(SP)                ; -3, -3: larger on each side
        _InsetRect
        MOVE.L    #$30003,-(SP)                 ; a pen of 3 by 3
        _PenSize
        LEA       TempRect,A0
        MOVE.L    A0,-(SP)
        MOVE.L    #$160016,-(SP)                ; ovals of 22 by 22 = 16 + 2 * 3
        _FrameRoundRect
DrawBar.skipFrame:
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
        BSR.W     ResetPreviousColors           ; black on white
        CMPI.L    #-1,mbParam(A6)
        BEQ.W     DrawBar.exit                  ; only the empty bar
        TST.W     lastMenu(A3)
        BEQ.W     DrawBar.DrawDone              ; no menus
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
        BRA.S     DrawBar.DrawDone
        ; Draw only one title. If its menu has the highlight, draw it that way.
DrawBar.Its1Title:
        CMP.W     lastMenu(A3),D3
        BGT.S     DrawBar.DrawDone              ; there is no such menu
        MOVE.L    D3,D0
        BSR.W     GetTitleRect                  ; TempRect = the rectangle of the title
        MOVEA.L   menuoH(A3,D3.W),A0
        _HLock
        MOVEA.L   (A0),A4                       ; A4 = the menu record
        BSR.S     Draw1Title
        MOVE.W    TheMenu,D0
        CMP.W     menuID(A4),D0                 ; does this menu have the highlight?
        BNE.S     DrawBar.Its1Done
        BSR.W     DoSelected
DrawBar.Its1Done:
        MOVEA.L   menuoH(A3,D3.W),A0
        _HUnlock
DrawBar.DrawDone:
        BSR.W     FullClip_MBDF
DrawBar.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; Draw1Title                                                                                $032ECE
;
; Draws a menu title without the highlight. For the first menu, which is usually the apple, it also
; records that no icon is in the place of the title. It continues in DrawCommon.
;
; Name:  Apple, StandardMBDF.a:898
; In:    as DrawCommon
;        A6.L  frame of the MBDF
; Out:   mbIconState in the block of MBSaveLoc  -1, only for the first menu
; Uses:  D0-D2, D4, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMBDF.a:898-905
;---------------------------------------------------------------------------------------------------
Draw1Title:
        CLR.W     -mbfSelect(A6)
        CMPI.W    #6,D3                         ; the first menu?
        BNE.S     DrawCommon
        MOVEA.L   MBSaveLoc,A0
        MOVEA.L   (A0),A0
        MOVE.W    #-1,mbIconState(A0)           ; the next small icon starts at its first position

;---------------------------------------------------------------------------------------------------
; DrawCommon                                                                                $032EE4
;
; Draws a menu title at its position, with or without the highlight: it sets the colors, erases the
; rectangle of the title, and continues in DrawSimple.
;
; Name:  Apple, StandardMBDF.a:907
; In:    -mbfSelect(A6).W  1 = with the highlight, 0 = without
;        TempRect  the rectangle of the title
;        D3.L  offset of the menu in the menu list
;        A2.L  the port of the Window Manager
;        A3.L  menu list
;        A4.L  menu record, locked
; Out:   none
; Uses:  D0-D2, D4, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMBDF.a:907-920
;---------------------------------------------------------------------------------------------------
DrawCommon:
        BSR.W     GetMenuAscent                 ; D4 = the baseline
        MOVE.W    menuLeft(A3,D3.W),-(SP)
        MOVE.W    portRect+left(A2),D0
        ADD.W     D0,(SP)
        ADDQ.W    #8,(SP)                       ; the text starts 8 pixels after the left edge
        MOVE.W    D4,-(SP)
        _MoveTo
        CLR.W     -mbfBackFlag(A6)              ; the colors of a title
        BSR.S     SetTitleColor
        PEA       TempRect
        _EraseRect

;---------------------------------------------------------------------------------------------------
; DrawSimple                                                                                $032F04
;
; Draws a menu title at the position of the pen. If the menu is not enabled, the title becomes gray.
; At the end the 2 colors of the port are usual again.
;
; With Color QuickDraw and 4 bits or more for each pixel, it draws the color icon 20 for a menu
; with the title $14. This part does not run in this machine.
;
; Name:  Apple, StandardMBDF.a:925
; In:    TempRect  the rectangle of the title
;        A2.L  the port of the Window Manager
;        A4.L  menu record, locked
;        A6.L  frame of the MBDF
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMBDF.a:925-1042 (a later version, which also draws icons
;        in place of a title)
;---------------------------------------------------------------------------------------------------
DrawSimple:
        MOVE.W    #srcOr,-(SP)
        _TextMode
        TST.B     -mbfOnColor(A6)
        BEQ.S     DrawSimple.DrawATitle         ; no color: always so in this machine
        CMPI.W    #$114,menuData(A4)            ; length 1 and the character $14: the apple
        BNE.S     DrawSimple.DrawATitle
        BSR.W     GetPixelDepth
        CMPI.W    #4,-mbfDepth(A6)
        BLT.S     DrawSimple.DrawATitle         ; less than 16 colors: use the font
        SUBQ.L    #4,SP
        MOVE.W    #$14,-(SP)                    ; the ID of the icon (rAppleWithMask, StandardMBDF.a:292)
        _GetCIcon
        MOVE.L    (SP)+,D0
        BEQ.S     DrawSimple.DrawATitle         ; not found: use the font
        MOVEA.L   D0,A1
        MOVEA.L   (A1),A0
        MOVEM.L   iconPMap+bounds(A0),D0-D1     ; the size of the icon
        MOVEM.L   D0-D1,-mbfAppleRect(A6)
        MOVE.L    A1,-(SP)                      ; for _DisposCIcon
        PEA       -mbfAppleRect(A6)
        MOVE.L    A1,-(SP)
        PEA       -mbfAppleRect(A6)
        SUBQ.L    #4,SP                         ; space for the position of the pen, which is the second argument of _OffsetRect
        MOVE.L    SP,-(SP)
        _GetPen
        _OffsetRect
        _PlotCIcon
        _DisposCIcon
        BRA.S     DrawSimple.gray
DrawSimple.DrawATitle:
        PEA       menuData(A4)
        _DrawString
DrawSimple.gray:
        BSR.W     PaintTitleDisable
        BSR.W     ResetPreviousColors
        RTS

;---------------------------------------------------------------------------------------------------
; SaveCurrentColors                                                                         $032F6A
;
; Keeps the 2 colors of the current port in the frame. ResetPreviousColors puts them back.
;
; Name:  Apple, StandardMBDF.a:1069
; In:    A6.L  frame of the MBDF
; Out:   -mbfSaveBack(A6), -mbfSaveFore(A6)  the colors, 6 bytes each
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/MenuMgr/StandardMBDF.a:1069-1074
;---------------------------------------------------------------------------------------------------
SaveCurrentColors:
        PEA       -mbfSaveBack(A6)
        _GetBackColor
        PEA       -mbfSaveFore(A6)
        _GetForeColor
        RTS

;---------------------------------------------------------------------------------------------------
; SetTitleColor                                                                             $032F78
;
; Sets the 2 colors of the port for a menu title, or for the box of an open menu. With the
; highlight, the 2 colors change places. In this machine they are black and white, and the code
; before the label bw does not run.
;
; With Color QuickDraw, the routine keeps the earlier colors and gets the new ones from the color
; table of the menus. On a screen with 1 bit for each pixel, they are black and white too.
;
; Name:  Apple, StandardMBDF.a:1083
; In:    -mbfSelect(A6).W  1 = with the highlight, 0 = without
;        -mbfBackFlag(A6).W  only for color: 1 = the box of a menu, 0 = a title
;        A2.L  the port of the Window Manager
;        A4.L  menu record
; Out:   the 2 colors of the port. For color also -mbfSaveBack(A6), -mbfSaveFore(A6) and
;        -mbfDepth(A6)
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/MenuMgr/StandardMBDF.a:1084-1188
;---------------------------------------------------------------------------------------------------
SetTitleColor:
        TST.B     -mbfOnColor(A6)
        BEQ.W     SetTitleColor.SetBW           ; no color: always so in this machine
        ; The code for color. Get the depth of the screen that has the box or the bar.
        BSR.S     SaveCurrentColors
        TST.W     -mbfBackFlag(A6)
        BEQ.S     SetTitleColor.FromTitle0
        LEA       mbMenuRect(A6),A0
        BRA.S     SetTitleColor.GetDepth
SetTitleColor.FromTitle0:
        LEA       portRect(A2),A0
SetTitleColor.GetDepth:
        BSR.W     RGetPixelDepth                ; -mbfDepth(A6) = bits for each pixel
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
        BRA.S     SetTitleColor.DoneSetTitleColor
        ; Black and white. The 2 trap calls take the 2 colors from the stack: the first call gets
        ; black. Without the highlight, that is _ForeColor.
SetTitleColor.SetBW:
        MOVEQ     #whiteColor,D0
        MOVE.L    D0,-(SP)
        MOVEQ     #blackColor,D0
        MOVE.L    D0,-(SP)
        TST.W     -mbfSelect(A6)
        BEQ.S     SetTitleColor.BWNormal        ; no highlight
        _BackColor                              ; the highlight: a black background and white text
        _ForeColor
        BRA.S     SetTitleColor.DoneSetTitleColor
SetTitleColor.BWNormal:
        _ForeColor
        _BackColor
SetTitleColor.DoneSetTitleColor:
        RTS

;---------------------------------------------------------------------------------------------------
; ResetPreviousColors                                                                       $033024
;
; Gives the port its usual 2 colors. In this machine these are always black on white. With Color
; QuickDraw, they are the colors that SaveCurrentColors kept.
;
; Name:  Apple, StandardMBDF.a:1212
; In:    -mbfSaveBack(A6), -mbfSaveFore(A6)  only for color: the 2 colors
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/MenuMgr/StandardMBDF.a:1212-1229
;---------------------------------------------------------------------------------------------------
ResetPreviousColors:
        TST.B     -mbfOnColor(A6)
        BEQ.S     ResetPreviousColors.ResetBW   ; no color: always so in this machine
        PEA       -mbfSaveFore(A6)
        PEA       -mbfSaveBack(A6)
        _RGBBackColor
        _RGBForeColor
        BRA.S     ResetPreviousColors.ResetDone
ResetPreviousColors.ResetBW:
        MOVEQ     #blackColor,D0
        MOVE.L    D0,-(SP)
        MOVEQ     #whiteColor,D0
        MOVE.L    D0,-(SP)
        _BackColor                              ; white
        _ForeColor                              ; black
ResetPreviousColors.ResetDone:
        RTS

;---------------------------------------------------------------------------------------------------
; PaintTitleDisable                                                                         $033046
;
; Makes a menu title gray if the menu is not enabled. It clears each second point of its rectangle.
; The pen of the port has its earlier state at the end.
;
; Name:  Apple, StandardMBDF.a:1239
; In:    TempRect  the rectangle of the title
;        A4.L  menu record
;        A5.L  address of the pointer to the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMBDF.a:1239-1259
;---------------------------------------------------------------------------------------------------
PaintTitleDisable:
        BTST      #0,menuEnable+3(A4)           ; bit 0 = the full menu
        BNE.S     PaintTitleDisable.EndCheck    ; enabled
        SUBA.W    #psRec,SP                     ; space for the state of the pen
        MOVE.L    SP,-(SP)
        _GetPenState
        MOVEA.L   (A5),A0
        PEA       gray(A0)
        _PenPat
        MOVE.W    #patBic,-(SP)                 ; clear the points where the pattern is black
        _PenMode
        PEA       TempRect
        _PaintRect
        MOVE.L    SP,-(SP)                      ; the argument of _SetPenState
        _SetPenState
        ADDA.W    #psRec,SP
PaintTitleDisable.EndCheck:
        RTS

;---------------------------------------------------------------------------------------------------
; GetPixelDepth                                                                             $033074
;
; Finds the bits for each pixel of the main screen. It continues in RGetPixelDepth. Only the code
; for color calls it.
;
; Name:  Apple, StandardMBDF.a:1268
; In:    A2.L  the port of the Window Manager
; Out:   -mbfDepth(A6).W  bits for each pixel
;        A1.L  the PixMap of the screen
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/MenuMgr/StandardMBDF.a:1268-1269
;---------------------------------------------------------------------------------------------------
GetPixelDepth:
        LEA       portRect(A2),A0

;---------------------------------------------------------------------------------------------------
; RGetPixelDepth                                                                            $033078
;
; Finds the bits for each pixel in a rectangle. The rectangle can touch more than one screen: the
; largest number counts. Only the code for color calls it, because _GetMaxDevice is a trap of Color
; QuickDraw.
;
; Name:  Apple, StandardMBDF.a:1270
; In:    A0.L  rectangle, in global coordinates
; Out:   -mbfDepth(A6).W  bits for each pixel
;        A0.L  the device, a handle
;        A1.L  its PixMap
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/MenuMgr/StandardMBDF.a:1270-1279
;---------------------------------------------------------------------------------------------------
RGetPixelDepth:
        SUBQ.W    #4,SP                         ; space for the result
        MOVE.L    A0,-(SP)
        _GetMaxDevice
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A0),A1
        MOVEA.L   gdPMap(A1),A1
        MOVEA.L   (A1),A1
        MOVE.W    pmPixelSize(A1),-mbfDepth(A6)
        RTS

;---------------------------------------------------------------------------------------------------
; HitBar                                                                                    $033090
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
;        A2.L  WMgrPort, the port of the Window Manager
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
; CalcBar                                                                                   $033118
;
; For message 2. It calculates the left edge of each title. A title has the width of its text plus
; 13 points. This code has a bug. If the parameter is not 0, the routine starts with that menu, but
; does not put its offset into D4. D4 then has the value of the caller. In CALLMBARPROC, this is the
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
MenusExist:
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
; HiliteBar                                                                                 $03315C
;
; For message 5. It puts the highlight on a menu title, or removes it. With the offset 0, it inverts
; the full bar.
;
; There is a fault: the test of the offset uses lastRight, which is a position on the screen, and
; not lastMenu. Thus it stops an offset after the last menu only if that is more
; than lastRight. MenuSelect can send the offset of a submenu to remove the highlight. If this is
; more than lastRight, the highlight stays. Apple's version of 1994 has a
; correction (StandardMBDF.a:1730).
;
; Name:  Apple, StandardMBDF.a:1720
; In:    mbParam(A6).W  1 = with the highlight, 0 = without
;        mbParam+2(A6).W  offset of the menu in the menu list, or 0 = the full bar
;        A2.L  the port of the Window Manager
;        A3.L  menu list
; Out:   none
; Uses:  D0-D4, A0, A1, A4, and what the menu bar definition routine, ResErrProc and the grafProcs
;        of the port change
; Apple: Toolbox/MenuMgr/StandardMBDF.a:1720-1758
;---------------------------------------------------------------------------------------------------
HiliteBar:
        BSR.W     ClipMBar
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
; DoNormal                                                                                  $0331A6
;
; Removes the highlight of a menu title: it puts the pixels behind the title back on the screen. The
; handle of these pixels is in the menu list, in the header of the submenus.
;
; If there is no copy, because there was no memory for it, the routine draws the full menu bar.
; TheMenu is then 0, thus no title gets the highlight. This is a call of the MBDF from the MBDF.
; When it ends, the menu list has no lock.
;
; Name:  Apple, StandardMBDF.a:1762
; In:    A2.L  WMgrPort, the port of the Window Manager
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
; DoSelected                                                                                $0331CC
;
; Highlights a menu title: it keeps the pixels behind the title, and draws the title again in white
; on black. The menu list gets the handle of the copy.
;
; Name:  Apple, StandardMBDF.a:1784
; In:    TempRect  the rectangle of the title
;        D3.L  offset of the menu in the menu list
;        A2.L  the port of the Window Manager
;        A3.L  menu list
;        A4.L  menu record, locked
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
        ; FlipBar (Apple, StandardMBDF.a:1804) is the part of HiliteBar for the full bar: it inverts
        ; the bar. The code for color exchanges only the color of the bar and that of the titles.
        ; For this it uses the highlight color of QuickDraw. The color port then keeps this color,
        ; because no code puts the old one back.
        TST.B     -mbfOnColor(A6)
        BEQ.S     DoSelected.DoInvert           ; no color: always so in this machine
FlipBarColor:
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
        ; Limit the clip region to the form of the screen: a rectangle for the internal display, or
        ; a rectangle with round corners. The handle of the new region stays on the stack for the 3
        ; calls.
DoSelected.DoInvert:
        SUBQ.W    #4,SP                         ; space for the result
        _NewRgn
        _OpenRgn
        PEA       portRect(A2)
        BTST      #7,-mbfOnLCD(A6)
        BEQ.S     DoSelected.round              ; not the internal display
        _FrameRect
        BRA.S     DoSelected.close
DoSelected.round:
        MOVE.L    #screenRadius,-(SP)           ; the same corners as in DrawBar
        _FrameRoundRect
DoSelected.close:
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
; GetTitleRect                                                                              $033266
;
; Calculates the rectangle of a menu title. It has the points that the highlight changes: not the
; first row of the bar and not the black line below it. It starts 1 point before the left edge of
; the title, and ends 4 points after the left edge of the next title.
;
; Name:  Apple, StandardMBDF.a:1881
; In:    D0.W  offset of the menu in the menu list, 0 = the full bar
;        A2.L  WMgrPort, the port of the Window Manager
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
; SaveBitsBar                                                                               $0332C4
;
; For message 7. It opens a menu: it keeps the pixels behind the menu, erases its rectangle, and
; draws a frame with a shadow. The MDEF draws the items later. The routine adds the menu to the
; block of the open menus. An empty rectangle gets no frame and no shadow, but it gets its entry in
; the block.
;
; The entry also has the side to which the menu opens. A submenu that opens from this menu reads it,
; to open to the same side.
;
; Name:  Apple, StandardMBDF.a:1974
; In:    mbfParam1(A6).W  offset of the menu in the menu list
;        mbParam(A6).L  address of the menu rectangle
;        A2.L  the port of the Window Manager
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
        SUBQ.W    #2,SP                         ; space for the result
        PEA       mbMenuRect(A6)
        _EmptyRect
        TST.B     (SP)+
        BNE.W     SaveBitsBar.SaveBitsDone      ; no frame for an empty menu
        TST.B     -mbfOnColor(A6)
        BEQ.S     SaveBitsBar.DoErase           ; no color: always so in this machine
        ; For color: erase in the background color of the menu.
        MOVE.W    mbfParam1(A6),D0
        MOVEA.L   menuoH(A3,D0.W),A1
        MOVEA.L   (A1),A4                       ; SetTitleColor reads only its menu number
        MOVE.W    #1,-mbfBackFlag(A6)           ; the colors of an open menu
        CLR.W     -mbfSelect(A6)
        BSR.W     SetTitleColor
SaveBitsBar.DoErase:
        LEA       mbMenuRect(A6),A4
        MOVE.L    A4,-(SP)
        _EraseRect
        TST.B     -mbfOnColor(A6)
        BEQ.S     SaveBitsBar.noColor
        BSR.W     ResetPreviousColors           ; the frame has the foreground color of the port, usually black
        ; The frame goes 1 point out of the menu rectangle: down, to the right, up, and to the left.
SaveBitsBar.noColor:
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
        ; Find the side to which this menu opens: to the left, if its left edge is not after that of
        ; the menu before it. The first menu opens to the right.
SaveBitsBar.SaveBitsDone:
        CLR.W     -mbfMenuDir(A6)               ; 0 = mbRightDir
        MOVEA.L   MBSaveLoc,A0
        MOVEA.L   (A0),A0
        MOVE.W    lastMBSave(A0),D0
        BEQ.S     SaveBitsBar.gotDir            ; no menu is open before this one
        MOVE.W    mbRectSave+left(A0,D0.W),D1
        CMP.W     mbMenuRect+left(A6),D1
        BLT.S     SaveBitsBar.gotDir            ; it starts after the menu before it: to the right
        MOVE.W    #mbLeftDir,-mbfMenuDir(A6)
        ; Add the menu to the block of the open menus.
SaveBitsBar.gotDir:
        ADDI.W    #mbEntrySize,lastMBSave(A0)
        MOVE.W    lastMBSave(A0),D0
        MOVE.L    mbMenuRect(A6),mbRectSave(A0,D0.W)
        MOVE.L    mbMenuRect+bottom(A6),mbRectSave+bottom(A0,D0.W)
        MOVE.L    SavedHandle,mbBitsSave(A0,D0.W) ; 0 = no memory: RestoreBitsBar makes the windows draw
        MOVE.W    -mbfMenuDir(A6),mbMenuDir(A0,D0.W)
        MOVE.W    mbfParam1(A6),D1
        MOVE.W    D1,mbMLOffset(A0,D0.W)
        MOVE.L    menuoH(A3,D1.W),mbMLHandle(A0,D0.W)
        RTS

;---------------------------------------------------------------------------------------------------
; CalcMenuRect                                                                              $0333E2
;
; Calculates the rectangle of a menu that is not open. If the menu has no size, it first calls the
; MDEF for the size.
;
; Name:  Apple, StandardMBDF.a:2115
; In:    mbParam+2(A6).W  offset of the menu in the menu list
;        mbParam(A6).W  vertical mouse position for a submenu, 0 = a menu of the bar
;        A2.L  WMgrPort, the port of the Window Manager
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
; MakeMRect                                                                                 $03340E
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
;        A2.L  WMgrPort, the port of the Window Manager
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
; GetItemRecord_MBDF                                                                        $03354E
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
; GetSizes                                                                                  $03357E
;
; Gets the sizes of the font in the port of the Window Manager, for MakeMRect. GetSizes_MDEF of the
; MDEF is almost the same, but it finds Chicago by its family.
;
; Name:  Apple, StandardMBDF.a:2500
; In:    the port of the Window Manager is the current port
; Out:   -mbfFontRec(A6)  the FontInfo record. The word of the leading then has the height of a line
;                         of text (mbfLineH)
; Uses:  D0-D2, A0-A2, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMBDF.a:2500-2511
;---------------------------------------------------------------------------------------------------
GetSizes:
        LEA       -mbfFontRec(A6),A2
        MOVE.L    A2,-(SP)
        _GetFontInfo
        MOVE.W    (A2)+,D0                      ; ascent
        ADD.W     (A2)+,D0                      ; + descent
        ; If the maximum width is 14, the code thinks that the font is Chicago, and uses 12.
        ; No code of the MBDF uses this width.
        CMPI.W    #$E,(A2)
        BNE.S     GetSizes.notChicago           ; not 14
        SUBQ.W    #2,(A2)
GetSizes.notChicago:
        ADDQ.W    #2,A2                         ; to the leading
        ADD.W     D0,(A2)                       ; mbfLineH = ascent + descent + leading
        RTS

;---------------------------------------------------------------------------------------------------
; GetItemHeight_MBDF                                                                        $033598
;
; Gives the height of a menu item for MakeMRect. An item with an icon has 36 points. All others have
; the height of a line of text.
;
; The items with a small icon or a reduced icon are not known here. The MDEF gives such an item 20
; points, or the height of a line if this is more. This routine gives 36. A submenu that opens from
; an item after it then has a wrong top.
;
; Name:  Apple, StandardMBDF.a:2519 (GetItemHeight)
; In:    A1.L  the 4 property bytes of the item
;        -mbfLineH(A6).W  height of a line of text
; Out:   D0.W  the height
; Uses:  D0
;---------------------------------------------------------------------------------------------------
GetItemHeight_MBDF:
        MOVE.W    -mbfLineH(A6),D0
        CMPI.B    #$1C,itemCmd(A1)              ; the item has a script number
        BEQ.S     GetItemHeight_MBDF.gotHeight
        TST.B     itemIcon(A1)
        BEQ.S     GetItemHeight_MBDF.gotHeight  ; no icon
        MOVEQ     #36,D0
GetItemHeight_MBDF.gotHeight:
        RTS

;---------------------------------------------------------------------------------------------------
; SaveDemBits                                                                               $0335AC
;
; Copies the points of TempRect from the screen into memory. SavedHandle gets the handle of a
; BitMap. With Color QuickDraw, it is a PixMap with the depth of the screen.
;
; The pixels are in a second block. The routine first tries the temporary memory of MultiFinder, so
; that a large menu does not need space in the heap of the application. If the trap _OSDispatch is
; not there, or if this memory is not sufficient, the routine uses the usual heap. The block of the
; pixels starts with a long. Its first byte tells RestoreDemBits which traps release the block: $FF
; = the temporary memory, 0 = the usual heap.
;
; At the end the 2 blocks have no lock, and can move. Thus baseAddr of the BitMap does not have the
; address of the pixels, but their handle. RestoreDemBits makes it an address again.
;
; Name:  Apple, StandardMBDF.a:2549
; In:    TempRect  the rectangle
;        A2.L  the port of the Window Manager
;        A6.L  frame of the MBDF
; Out:   SavedHandle  handle of the BitMap, 0 = no memory
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMBDF.a:2549-2556. In 1994 it calls _SaveBits
;---------------------------------------------------------------------------------------------------
SaveDemBits:
        MOVEM.L   D3-D4/A3-A4,-(SP)
        TST.B     -mbfOnColor(A6)
        BEQ.S     SaveDemBits.bitMap            ; no color: always so in this machine
        ; The code for color. Make a PixMap with the device of the screen as TheGDevice.
        LEA       TempRect,A0
        BSR.W     RGetPixelDepth                ; A0 = the device, A1 = its PixMap
        MOVEA.L   A1,A4
        MOVE.L    TheGDevice,-(SP)
        MOVE.L    A0,TheGDevice                 ; _NewPixMap takes the depth from TheGDevice
        SUBQ.L    #4,SP                         ; space for the result
        _NewPixMap
        MOVE.L    (SP)+,D0
        MOVE.L    (SP)+,TheGDevice
        TST.L     D0
        BEQ.W     SaveDemBits.none              ; no memory
        MOVEA.L   A4,A1
        MOVEA.L   D0,A0
        _HLock
        MOVE.L    A0,SavedHandle                ; the lock stays on during the calls below
        MOVEA.L   (A0),A4
        MOVEA.L   pmTable(A4),A0                ; the empty color table of the new PixMap
        _DisposHandle                           ; release it
        MOVE.L    pmTable(A1),pmTable(A4)       ; use the color table of the screen, not a copy of it
        MOVE.W    -mbfDepth(A6),D3              ; D3 = bits for each pixel
        BRA.S     SaveDemBits.size
        ; Black and white. Make a BitMap record of 14 bytes.
SaveDemBits.bitMap:
        MOVEQ     #$E,D0                        ; the size of a BitMap record
        _NewHandleClear
        BNE.W     SaveDemBits.none              ; no memory
        _HLock
        MOVE.L    A0,SavedHandle                ; the lock stays on during the calls below
        MOVEA.L   (A0),A4
        MOVEQ     #1,D3                         ; 1 bit for each pixel
        ; D3 = the bytes in a row, an even number. The 2 high bits of rowBytes stay: for a PixMap,
        ; bit 15 is 1.
SaveDemBits.size:
        MOVE.W    TempRect+right,D1
        SUB.W     TempRect+left,D1
        MULU.W    D1,D3
        ADDI.W    #$F,D3
        LSR.W     #4,D3                         ; to the next multiple of 16 bits
        ADD.W     D3,D3
        MOVE.W    rowBytes(A4),D1
        ANDI.W    #$C000,D1
        OR.W      D3,D1
        MOVE.W    D1,rowBytes(A4)
        MOVE.W    TempRect+bottom,D4
        SUB.W     TempRect,D4
        MULU.W    D4,D3
        ADDQ.L    #4,D3                         ; D3 = the size of the block: the pixels and the long at the start
        ; Is the trap _OSDispatch there? $8F and $9F are the numbers of _OSDispatch and
        ; _Unimplemented.
        MOVE.W    #$8F,D0
        _GetToolTrapAddress
        MOVEA.L   A0,A1
        MOVE.W    #$9F,D0
        _GetToolTrapAddress
        CMPA.L    A0,A1
        BEQ.S     SaveDemBits.usualHeap         ; no: use the usual heap
        ; Is there a sufficient block in the temporary memory? TempMaxMem gives the size of the
        ; largest block.
        SUBQ.L    #8,SP                         ; space for the result, and for the variable grow, which nothing reads
        PEA       4(SP)
        MOVE.W    #$15,-(SP)                    ; TempMaxMem
        _OSDispatch
        MOVE.L    (SP)+,D0
        ADDQ.L    #4,SP
        CMP.L     D3,D0
        BCS.S     SaveDemBits.usualHeap         ; too small
        ; Get the block with MFTempNewHandle, and lock it with MFTempHLock. This memory has its own
        ; traps. The usual traps of the Memory Manager do not know its handle.
        SUBQ.L    #6,SP                         ; space for the handle, and for the error code
        MOVE.L    D3,-(SP)
        PEA       8(SP)
        MOVE.W    #$1D,-(SP)                    ; MFTempNewHandle
        _OSDispatch
        MOVEA.L   (SP)+,A3                      ; A3 = the handle of the pixels
        TST.W     (SP)+
        BNE.S     SaveDemBits.usualHeap         ; an error
        SUBQ.L    #2,SP                         ; space for an error code
        MOVE.L    A3,-(SP)
        PEA       4(SP)
        MOVE.W    #$1E,-(SP)                    ; MFTempHLock
        _OSDispatch
        ADDQ.L    #2,SP
        MOVEA.L   (A3),A0
        ST        (A0)                          ; $FF: the block is in the temporary memory
        BRA.S     SaveDemBits.copy
SaveDemBits.noPixels:
        MOVEA.L   SavedHandle,A0                ; only this block: the color table is that of the screen
        _DisposHandle
SaveDemBits.none:
        CLR.L     SavedHandle
        BRA.S     SaveDemBits.exit
        ; The usual heap.
SaveDemBits.usualHeap:
        MOVE.L    D3,D0
        _NewHandle
        BNE.S     SaveDemBits.noPixels          ; no memory
        _HLock
        MOVEA.L   A0,A3                         ; A3 = the handle of the pixels
        MOVEA.L   (A3),A0
        SF        (A0)                          ; 0: the block is in the usual heap
        ; Complete the record, and copy the screen. The foreground color of the port is -1 for the
        ; copy: all bits are 1.
SaveDemBits.copy:
        MOVE.L    TempRect,bounds(A4)
        MOVE.L    TempRect+bottom,bounds+bottom(A4)
        ADDQ.L    #4,A0                         ; the pixels start after the long
        MOVE.L    A0,baseAddr(A4)
        MOVEA.L   A4,A0
        MOVE.L    fgColor(A2),-(SP)
        MOVEQ     #-1,D0
        MOVE.L    D0,fgColor(A2)
        PEA       portBits(A2)                  ; source: the screen
        MOVE.L    A0,-(SP)                      ; destination: the copy
        BSR.S     CopyMenuBits                  ; with A0 = the record: its bounds are the rectangle
        MOVE.L    (SP)+,fgColor(A2)
        ; Remove the 2 locks. The handle of the pixels goes into the place of their address.
        MOVEA.L   SavedHandle,A0
        _HUnlock
        MOVEA.L   (A0),A4
        MOVE.L    A3,baseAddr(A4)
        MOVEA.L   (A3),A0
        TST.B     (A0)                          ; which memory?
        BEQ.S     SaveDemBits.usualLock         ; the usual heap
        SUBQ.L    #2,SP
        MOVE.L    A3,-(SP)
        PEA       4(SP)
        MOVE.W    #$1F,-(SP)                    ; MFTempHUnlock
        _OSDispatch
        ADDQ.L    #2,SP
        BRA.S     SaveDemBits.exit
SaveDemBits.usualLock:
        MOVEA.L   A3,A0
        _HUnlock
SaveDemBits.exit:
        MOVEM.L   (SP)+,D3-D4/A3-A4
        RTS

;---------------------------------------------------------------------------------------------------
; CopyMenuBits                                                                              $0336F2
;
; Does the _CopyBits call for the copy of the screen, in the two directions. The caller puts the
; first two arguments on the stack. The routine removes its return address, adds the other
; arguments, and puts the address back.
;
; Name:  ours
; In:    8(SP).L  source BitMap
;        4(SP).L  destination BitMap
;        A0.L  BitMap record of the copy. Its bounds are the two rectangles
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
; GetA0SaveData                                                                             $033704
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
; GetA1SaveData                                                                             $03370E
;
; Gets the entry of the last open menu into A1, as GetA0SaveData does into A0.
;
; Name:  Apple, StandardMBDF.a:2576
; In:    MBSaveLoc  the block of the open menus
; Out:   A1.L  address of the entry
; Uses:  A1
; Apple: Toolbox/MenuMgr/StandardMBDF.a:2576-2579
;---------------------------------------------------------------------------------------------------
GetA1SaveData:
        MOVEA.L   MBSaveLoc,A1
        MOVEA.L   (A1),A1
        ADDA.W    lastMBSave(A1),A1
        RTS

;---------------------------------------------------------------------------------------------------
; RestoreBitsBar                                                                            $033718
;
; For message 8. It closes the menu that opened last: it puts the pixels behind it back on the
; screen. If there is no copy, the code at MakeUpdate makes the windows draw this area.
;
; Name:  Apple, StandardMBDF.a:2609
; In:    MBSaveLoc  the block of the open menus
;        A2.L  WMgrPort, the port of the Window Manager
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
; RestoreDemBits                                                                            $033738
;
; Puts the pixels that SaveDemBits kept back on the screen, and releases the 2 blocks. The first
; byte of the block with the pixels tells if it is in the temporary memory of MultiFinder. Then it
; has its own traps, by _OSDispatch.
;
; The caller puts the handle on the stack too, and removes it. The routine reads only A0.
;
; Name:  ours, made from SaveDemBits in StandardMBDF.a:2549
; In:    A0.L  the BitMap or PixMap from SaveDemBits, a handle. baseAddr has the handle of the
;              pixels
;        A2.L  the port of the Window Manager
;        A6.L  frame of the MBDF, with mbMenuRect, for MakeUpdate
; Out:   none
; Uses:  D0-D2, D4, A0, A1, and what the grafProcs of the port change
;---------------------------------------------------------------------------------------------------
RestoreDemBits:
        MOVEM.L   A3-A4,-(SP)
        MOVEA.L   A0,A4
        _HLock
        MOVEA.L   (A4),A0                       ; the record
        MOVEA.L   baseAddr(A0),A3               ; A3 = the handle of the pixels
        MOVEA.L   (A3),A1
        TST.B     (A1)                          ; which memory?
        BEQ.S     RestoreDemBits.usual          ; the usual heap
        SUBQ.L    #2,SP                         ; space for an error code
        MOVE.L    A3,-(SP)
        PEA       4(SP)
        MOVE.W    #$1E,-(SP)                    ; MFTempHLock
        _OSDispatch
        ADDQ.L    #2,SP
        BRA.S     RestoreDemBits.locked
RestoreDemBits.usual:
        MOVEA.L   A3,A0
        _HLock
        ; Both blocks have a lock. baseAddr gets the address of the pixels, after the long at the
        ; start.
RestoreDemBits.locked:
        MOVEA.L   (A4),A0
        MOVEA.L   (A3),A1
        ADDQ.L    #4,A1
        MOVE.L    A1,baseAddr(A0)
        MOVE.L    A0,-(SP)                      ; source: the copy
        PEA       portBits(A2)                  ; destination: the screen
        BSR.S     CopyMenuBits                  ; with A0 = the record: its bounds are the rectangle
        ; Release the record, and then the pixels.
        MOVEA.L   A4,A0
        _DisposHandle
        MOVEA.L   (A3),A0
        TST.B     (A0)
        BEQ.S     RestoreDemBits.usualDispose   ; the usual heap
        SUBQ.L    #2,SP
        MOVE.L    A3,-(SP)
        PEA       4(SP)
        MOVE.W    #$20,-(SP)                    ; MFTempDisposHandle
        _OSDispatch
        ADDQ.L    #2,SP
        BRA.S     RestoreDemBits.exit
RestoreDemBits.usualDispose:
        MOVEA.L   A3,A0
        _DisposHandle
RestoreDemBits.exit:
        MOVEM.L   (SP)+,A3-A4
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
; GetRectBar                                                                                $0337D6
;
; For message 9. It gets the rectangle of a menu. If the menu is open, this is the rectangle in the
; block of the open menus. If not, the routine calculates it. MenuSelect calls it before it opens a
; menu, and again in its loop.
;
; Name:  Apple, StandardMBDF.a:2649
; In:    mbParam+2(A6).W  offset of the menu in the menu list
;        mbParam(A6).W  vertical mouse position for a submenu, 0 = a menu of the bar
;        A2.L  WMgrPort, the port of the Window Manager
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
; SaveAltBar                                                                                $033816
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
; ResetScrollBar                                                                            $033840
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
; ReturnMenuRgn                                                                             $03386A
;
; For message 12. It makes a region of the caller the rectangle of the menu bar. The region does not
; have the round corners.
;
; Name:  Apple, StandardMBDF.a:2751
; In:    mbParam(A6).L  the region, a handle
;        A2.L  WMgrPort, the port of the Window Manager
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

;---------------------------------------------------------------------------------------------------
; MoveSICNToAM                                                                              $03388E
;
; For message 13. It puts a small icon in the place of the apple, or the apple back, for the
; Notification Manager. The change can come in one step, or as a movement to the left or right: each
; message then moves the picture by some points. mbIconState in the block of MBSaveLoc has the
; number of points that are still to come.
;
; The routine does nothing if the first menu does not have the title $14, the apple, or if a title
; has the highlight. It then gives 0. The ROM sends the message only with the distance 0.
;
; Name:  Apple, StandardMBDF.a:2773
; In:    mbfParam1(A6).W  distance: 0 = in one step, less than 0 = to the left, more = to the right
;        mbParam(A6).L  the small icon, a handle to 32 bytes, or 0 = the title of the menu
;        A2.L  the port of the Window Manager
;        A3.L  menu list
; Out:   mbfResult(A6).L  -1 = the picture is complete, the next one can come. 0 = the same picture
;                         must continue, or the routine did nothing
; Uses:  D0-D5, A0, A1, A4, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMBDF.a:2773-2947. That version also moves icon suites
;---------------------------------------------------------------------------------------------------
MoveSICNToAM:
        CLR.L     mbfResult(A6)
        MOVEQ     #6,D3                         ; D3 = the offset of the first menu
        CMP.W     lastMenu(A3),D3
        BGT.W     MoveSICNToAM.NoMoveS          ; there is no menu
        MOVE.W    lastMenu(A3),D0
        ADDQ.W    #6,D0                         ; the header of the submenus
        TST.L     menuTitleSave(A3,D0.W)
        BNE.W     MoveSICNToAM.NoMoveS          ; a title has the highlight
        MOVEA.L   menuoH(A3,D3.W),A0
        MOVEA.L   (A0),A4
        CMPI.W    #$114,menuData(A4)            ; length 1 and the character $14: the apple
        BNE.W     MoveSICNToAM.NoMoveS          ; not the apple
        _HLock
        BSR.W     ClipMBar                      ; only the bar can change
        CLR.W     -mbfSelect(A6)
        CLR.W     -mbfBackFlag(A6)
        BSR.W     SetTitleColor
        MOVE.L    D3,D0
        BSR.W     GetTitleRect                  ; TempRect = the rectangle of the title
        ; Make TempRect smaller, to the 16 points of a small icon. The 2 sides move in by half of
        ; the excess, but by not more than 8 points.
        MOVEQ     #$10,D1                       ; the width of an icon, and the maximum of the excess
        MOVE.W    TempRect+right,D0
        SUB.W     TempRect+left,D0
        SUB.W     D1,D0
        CMP.W     D1,D0
        BGE.S     MoveSICNToAM.inset
        MOVE.W    D0,D1
MoveSICNToAM.inset:
        PEA       TempRect
        ASR.W     #1,D1
        MOVE.L    D1,-(SP)                      ; horizontal: D1, vertical: 0
        _InsetRect
        MOVE.W    mbfParam1(A6),D4              ; D4 = the distance
        BEQ.S     MoveSICNToAM.NoScroll         ; one step
        ; A movement. Move the old picture, and limit the clip region to the free points.
        SUBQ.L    #4,SP                         ; space for the result
        _NewRgn
        MOVE.L    (SP)+,D5                      ; D5 = a region
        PEA       TempRect
        MOVE.W    D4,-(SP)
        CLR.W     -(SP)                         ; no vertical distance
        MOVE.L    D5,-(SP)
        _ScrollRect                             ; D5 = the area that the movement made free
        MOVE.L    D5,-(SP)
        _SetClip
        MOVE.L    D5,-(SP)
        _DisposRgn
        BRA.S     MoveSICNToAM.ScrollDone
MoveSICNToAM.NoScroll:
        PEA       TempRect
        _EraseRect
        ; D5 = the points that are still to come. If it is 0 or less, a new picture starts.
MoveSICNToAM.ScrollDone:
        MOVEA.L   MBSaveLoc,A0
        MOVEA.L   (A0),A0
        MOVE.W    mbIconState(A0),D5
        BGT.S     MoveSICNToAM.SameOld          ; the same picture
        MOVE.W    TempRect+right,D5
        SUB.W     TempRect+left,D5              ; a new picture: its full width
        ; D1 = the left edge of the picture at its last position.
MoveSICNToAM.SameOld:
        MOVE.W    TempRect+left,D1
        TST.L     mbParam(A6)
        BNE.S     MoveSICNToAM.anIcon           ; an icon
        MOVE.W    menuLeft(A3,D3.W),D1          ; the title starts where DrawCommon puts it
        ADD.W     portRect+left(A2),D1
        ADDQ.W    #8,D1
MoveSICNToAM.anIcon:
        MOVE.W    D4,D0
        BLT.S     MoveSICNToAM.ShiftLeft        ; to the left
        BGT.S     MoveSICNToAM.ShiftRight       ; to the right
        MOVEQ     #0,D5                         ; one step: nothing stays to come
        BRA.S     MoveSICNToAM.ShiftCommon
MoveSICNToAM.ShiftLeft:
        ADD.W     D0,D5                         ; less points to come, because the distance is negative
        ADD.W     D5,D1                         ; the picture is still to the right of its position
        BRA.S     MoveSICNToAM.ShiftCommon
MoveSICNToAM.ShiftRight:
        SUB.W     D0,D5
        SUB.W     D5,D1                         ; the picture is still to the left of its position
MoveSICNToAM.ShiftCommon:
        MOVEA.L   clipRgn(A2),A0                ; nothing uses this address
        MOVEA.L   (A0),A0
        MOVE.W    D1,-(SP)
        BSR.W     GetMenuAscent                 ; D4 = the baseline
        MOVE.W    D4,-(SP)
        _MoveTo
        MOVE.L    mbParam(A6),D0
        BEQ.S     MoveSICNToAM.NoIcon           ; no icon: the title
        ; The icon goes from 12 rows above the baseline to 4 rows below it.
        MOVE.L    #$FFF40000,-mbfAppleRect(A6)  ; top -12, left 0
        MOVE.L    #$40010,-mbfAppleRect+bottom(A6) ; bottom 4, right 16
        PEA       -mbfAppleRect(A6)             ; the first argument of PlotSIcon
        MOVE.L    D0,-(SP)                      ; the second argument: the icon
        PEA       -mbfAppleRect(A6)
        SUBQ.L    #4,-(SP)                      ; space for the position of the pen: the distance for _OffsetRect
        MOVE.L    SP,-(SP)
        _GetPen
        _OffsetRect
        BSR.S     PlotSIcon
        BRA.S     MoveSICNToAM.MoveSDone
MoveSICNToAM.NoIcon:
        BSR.W     DrawSimple
        ; Keep the state. The result is -1 if no points are to come.
MoveSICNToAM.MoveSDone:
        MOVEQ     #0,D0
        MOVEA.L   MBSaveLoc,A0
        MOVEA.L   (A0),A0
        MOVE.W    D5,mbIconState(A0)
        BGT.S     MoveSICNToAM.SameIcon         ; the picture is not complete
        MOVEQ     #-1,D0
MoveSICNToAM.SameIcon:
        MOVE.L    D0,mbfResult(A6)
        BSR.W     ResetPreviousColors
        BSR.W     FullClip_MBDF
        MOVEA.L   menuoH(A3,D3.W),A0
        _HUnlock
MoveSICNToAM.NoMoveS:
        RTS

;---------------------------------------------------------------------------------------------------
; PlotSIcon                                                                                 $0339B2
;
; Draws a small icon, 16 by 16 points, in the current port with _CopyBits. It makes a BitMap for the
; icon in the low-memory variable IconBitmap.
;
; Name:  Apple, StandardMBDF.a:2952
; In:    4(SP).L  the small icon, a handle to 32 bytes, or 0 = no icon
;        8(SP).L  address of the rectangle, in local coordinates
;        (A5).L  address of the QuickDraw globals
; Out:   none. The routine removes the 2 arguments
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMBDF.a:2952-2980
;---------------------------------------------------------------------------------------------------
PlotSIcon:
        LEA       IconBitmap,A1
        MOVE.L    4(SP),D0
        BEQ.S     PlotSIcon.DoneIPlot           ; no icon
        MOVEA.L   D0,A0
        MOVE.L    (A0),(A1)+                    ; baseAddr: the bits of the icon
        MOVE.W    #2,(A1)+                      ; rowBytes
        CLR.L     (A1)+                         ; bounds: from 0,0
        MOVE.L    #$100010,(A1)                 ; to 16,16
        MOVE.L    8(SP),D1                      ; the rectangle, before the stack changes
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
PlotSIcon.DoneIPlot:
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDQ.L    #8,SP                         ; remove the 2 arguments
        JMP       (A0)
