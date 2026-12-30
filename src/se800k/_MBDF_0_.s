; _MBDF_0_.s
; MBDF 0: the menu bar (Toolbox/MenuMgr/StandardMBDF.a)
; $03884C-$038DFA
;
; This resource draws the menu bar and the empty box of an open menu. The MDEF draws the items in
; the box. The Menu Manager calls the MBDF. The menu list and the messages are in MMGR.s.
; MenuBarDefProc makes the port of the Window Manager the current port, with the system font and a
; clip region of the full screen. The routine of each message gets this port in A2 and the menu list
; in A3. A menu is an offset in the list.
;
; THE BAR. CalcBar puts the positions of the titles into the menu list, and the other routines read
; them there:
;
;     left edge of the first title    10
;     left edge of the next title     the edge before it + the width of the text + 13
;     start of the text               the left edge + 8
;     baseline                        the ascent + 2
;     black line below the bar        row MBarHeight - 1
;
; THE HIGHLIGHT. An inverted title shows which menu is open, or which menu has the command that the
; program does at this time. To put the title back, HiliteBar only inverts it one more time. Thus
; the Menu Manager must know if a title is inverted. DrawBar draws all the titles, and then inverts
; the title of the menu in TheMenu.
;
; THE BOX. SaveBitsBar first copies the part of the screen where the box and its shadow go. The copy
; is a block in the heap with a BitMap record at its start, and SavedHandle has its handle.
; RestoreBitsBar copies the points back, thus no window must draw again. There is only one such
; variable, thus the MBDF can keep the copy for only one box. If there is no memory for the copy,
; SavedHandle is 0, and RestoreBitsBar calls _PaintBehind for that area. The result of SaveBitsBar
; is the address of barMenuRect, the box without its frame. The MDEF draws in this rectangle.
;
; NOT IN USE. No code reads the 4 images of the apple at the end of the file.
;
; FAULTS. HitBar and CalcBar have faults.

        ; The header of a heap block: $C0 = the tag, $05AE = the length with this header. The long
        ; after it is the relative handle.
        DC.L      $C00005AE,$00000090

;---------------------------------------------------------------------------------------------------
; _MBDF_0_                                                                                  $038854
;
; The start of resource 'MBDF' 0, the definition of the menu bar. CallMBarProc calls it with a
; message (see MenuBarDefProc).
;
; In:    $A(SP).W  variant, 8(SP).W  message, 4(SP).L  parameter
; Out:   $C(SP).L  result
; Uses:  D0-D2, A0, A1, and what the menu definition routine, the window definition functions, the
;        routine in DeskHook, ResErrProc and the grafProcs of the port change, but not D3-D5 and
;        A2-A4
;---------------------------------------------------------------------------------------------------
_MBDF_0_:
        BRA.S     MenuBarDefProc
        DC.W      0                             ; flags
        DC.B      'MBDF'                        ; the type of this resource
        DC.W      0                             ; its ID
        DC.W      0                             ; version 0

;---------------------------------------------------------------------------------------------------
; MenuBarDefProc                                                                            $038860
;
; Does one message of the Menu Manager for the menu bar: it draws the bar, finds the title at a
; point, calculates the positions of the titles, highlights a title, and opens or closes the box of
; a menu. The MDEF draws the items of the menu. It draws in the port of the Window Manager, with the
; system font. All menus are offsets in the menu list: 6 is the first, and then 6 more for each.
;
; Name:  Apple, StandardMBDF.a:309
; In:    $A(SP).W  variant. This MBDF ignores it
;        8(SP).W  message, 0 to 8. There is no test: for 9 the routine takes the RTS of InitBar as
;        an offset and jumps to an odd address
;        4(SP).L  parameter of the message
; Out:   $C(SP).L  result. The hit test and SaveBitsBar set it
; Uses:  D0-D2, A0, A1, and what the menu definition routine, the window definition functions, the
;        routine in DeskHook, ResErrProc and the grafProcs of the port change, but not D3-D5 and
;        A2-A4
; Apple: Toolbox/MenuMgr/StandardMBDF.a:381-477. That version also has code for color
;---------------------------------------------------------------------------------------------------
MenuBarDefProc:
        LINK.W    A6,#mbHilited
        MOVEM.L   D3-D5/A2-A4,-(SP)
        MOVEA.L   (A5),A0
        MOVE.L    (A0),-(SP)                    ; the port of the caller, for the _SetPort at the end
        MOVEA.L   WMgrPort,A2                   ; A2 = this port, for all the handlers
        MOVE.L    A2,-(SP)
        _SetPort
        PEA       portRect(A2)
        _ClipRect                               ; clip to the full screen
        CLR.L     -(SP)                         ; font 0 and style 0: one long for the two arguments
        _TextFont
        _TextFace
        MOVEA.L   MenuList,A0
        TST.L     (A0)
        BNE.S     MenuBarDefProc.menuListOK     ; the list is in memory
        MOVEQ     #menuPrgErr,D0                ; the system error "a menu was purged"
        _SysError
MenuBarDefProc.menuListOK:
        _HLock                                  ; A3 points into the list
        MOVEA.L   (A0),A3                       ; A3 = the menu list
        LEA       MenuBarDefProc.GoBarProc(PC),A0
        MOVE.W    mbMessage(A6),D0
        ADD.W     D0,D0
        ADDA.W    MenuBarDefProc.GoBarProc(PC,D0.W),A0
        JSR       (A0)
        _SetPort                                ; the port of the caller, from the stack
        MOVEA.L   MenuList,A0
        _HUnlock
        MOVEM.L   (SP)+,D3-D5/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDQ.W    #8,SP                         ; remove the 8 bytes of arguments
        JMP       (A0)
MenuBarDefProc.GoBarProc:
        DC.W      DrawBar-MenuBarDefProc.GoBarProc ; 0: draw the bar
        DC.W      HitBar-MenuBarDefProc.GoBarProc ; 1: find the title at a point
        DC.W      CalcBar-MenuBarDefProc.GoBarProc ; 2: calculate the left edges of the titles
        DC.W      InitBar-MenuBarDefProc.GoBarProc ; 3: start
        DC.W      DisposeBar-MenuBarDefProc.GoBarProc ; 4: end
        DC.W      HiliteBar-MenuBarDefProc.GoBarProc ; 5: highlight a title
        DC.W      HeightBar-MenuBarDefProc.GoBarProc ; 6: calculate the height of the bar
        DC.W      SaveBitsBar-MenuBarDefProc.GoBarProc ; 7: open the box of a menu
        DC.W      RestoreBitsBar-MenuBarDefProc.GoBarProc ; 8: close it

;---------------------------------------------------------------------------------------------------
; InitBar                                                                                   $0388C6
;
; For message 3. This MBDF has nothing to prepare.
;
; Name:  Apple, StandardMBDF.a:507
; In:    none
; Out:   none
; Uses:  none
;
;---------------------------------------------------------------------------------------------------
InitBar:
        RTS

;---------------------------------------------------------------------------------------------------
; DisposeBar                                                                                $0388C8
;
; For message 4. This MBDF has nothing to release.
;
; Name:  Apple, StandardMBDF.a:530
; In:    none
; Out:   none
; Uses:  none
; Apple: Toolbox/MenuMgr/StandardMBDF.a:530-531
;
;---------------------------------------------------------------------------------------------------
DisposeBar:
        RTS

;---------------------------------------------------------------------------------------------------
; HeightBar                                                                                 $0388CA
;
; For message 6. It calculates the height of the menu bar from the system font. CalcMBHeight does
; the same calculation without the MBDF.
;
; Name:  Apple, StandardMBDF.a:542
; In:    none
; Out:   MBarHeight  ascent + descent + 5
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
; GetMenuInfo                                                                               $0388DA
;
; Gets the ascent and the descent of the font in the port of the Window Manager.
;
; Name:  Apple, StandardMBDF.a:558
; In:    none
; Out:   D0.L  ascent in the high word, descent in the low word
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMBDF.a:558-568. That version adds the leading and 1
;---------------------------------------------------------------------------------------------------
GetMenuInfo:
        SUBQ.W    #8,SP                         ; space for a FontInfo record
        MOVE.L    SP,-(SP)
        _GetFontInfo
        MOVE.L    (SP)+,D0
        ADDQ.W    #4,SP                         ; ignore the maximum width and the leading
        RTS

;---------------------------------------------------------------------------------------------------
; GetMenuAscent                                                                             $0388E6
;
; Calculates the vertical position of the baseline of the titles.
;
; Name:  Apple, StandardMBDF.a:577
; In:    none
; Out:   D4.L  ascent + 2
; Uses:  D0-D2, D4, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMBDF.a:577-583. That version adds the top of portRect, not 2.
;---------------------------------------------------------------------------------------------------
GetMenuAscent:
        BSR.S     GetMenuInfo
        SWAP      D0                            ; ascent
        MOVEQ     #0,D4
        MOVE.W    D0,D4
        ADDQ.W    #2,D4
        RTS

;---------------------------------------------------------------------------------------------------
; DrawBar                                                                                   $0388F2
;
; For message 0. It draws the menu bar with all its titles, and highlights the title of the menu in
; TheMenu.
;
; Name:  Apple, StandardMBDF.a:637
; In:    mbParam(A6).L  -1 = draw an empty bar, 0 = with the titles
;        A2.L  port of the Window Manager
;        A3.L  menu list
; Out:   none
; Uses:  D0-D4, A0, A1, A4, and what the grafProcs of the port change. It changes TempRect.
; Apple: Toolbox/MenuMgr/StandardMBDF.a:637-842
;---------------------------------------------------------------------------------------------------
DrawBar:
        ; Set the clip region to the bar. Then erase a rectangle with round corners that is as large
        ; as the screen. Only the part in the bar becomes white, and the two corners of the screen
        ; do not change.
        MOVE.L    clipRgn(A2),-(SP)
        CLR.L     -(SP)                         ; top and left
        MOVE.W    portRect+right(A2),-(SP)
        MOVE.W    MBarHeight,-(SP)              ; bottom
        _SetRecRgn
        PEA       portRect(A2)
        MOVE.L    #$100010,-(SP)
        _EraseRoundRect
        ; Draw the black line below the bar. First the two arguments of _LineTo go to the stack, and
        ; then the point for _MoveTo.
        MOVE.W    portRect+right(A2),-(SP)
        MOVEQ     #0,D0
        MOVE.W    MBarHeight,D0
        SUBQ.W    #1,D0
        MOVE.W    D0,-(SP)
        SWAP      D0                            ; vertical position in the high word, horizontal position 0
        MOVE.L    D0,-(SP)
        _MoveTo
        _LineTo
        CMPI.L    #-1,mbParam(A6)
        BEQ.S     DrawBar.exit                  ; no titles. The clip region stays on the bar
        PEA       portRect(A2)
        _ClipRect
        TST.W     (A3)                          ; lastMenu: the offset of the last menu
        BEQ.S     DrawBar.exit                  ; no menus
        ; Draw each title. D3 = the offset of the menu.
        CLR.W     mbHilited(A6)
        MOVEQ     #6,D3
DrawBar.DrawMLoop:
        MOVE.W    D3,D0                         ; each menu title
        BSR.W     GetTitleRect
        BSR.W     DrawATitle
        MOVE.W    TheMenu,D0                    ; the number of the highlighted menu
        MOVEA.L   menuoH(A3,D3.W),A4
        MOVEA.L   (A4),A4
        CMP.W     (A4),D0                       ; menuID
        BNE.S     DrawBar.NEXTDRAW
        MOVE.W    D3,mbHilited(A6)              ; keep its offset for the end
DrawBar.NEXTDRAW:
        ADDQ.W    #6,D3
        CMP.W     (A3),D3                       ; was this the last menu?
        BLE.S     DrawBar.DrawMLoop
        ; Now invert the highlighted title. All the titles are complete at this time.
        MOVE.W    mbHilited(A6),D0
        BEQ.S     DrawBar.exit                  ; none
        MOVE.W    D0,D3
        BSR.W     GetTitleRect
        MOVEA.L   menuoH(A3,D3.W),A0
        _HLock
        MOVEA.L   (A0),A4
        BSR.W     InvertTitle                   ; this also unlocks the menu
        MOVEA.L   menuoH(A3,D3.W),A0
        _HUnlock
DrawBar.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; HitBar                                                                                    $038980
;
; For message 1. It finds the title at a point. The bar has the rows from 0 to MBarHeight - 1. But
; the test also accepts the row MBarHeight, which is below the bar. It also accepts all rows above
; the bar (negative numbers). The source of 1994 accepts only the rows of the bar
; (StandardMBDF.a:1313-1326).
;
; Name:  Apple, StandardMBDF.a:1317
; In:    mbParam(A6).L  point, in global coordinates
;        A3.L  menu list
; Out:   mbResult(A6).L  offset of the menu, 0 = in the bar but not on a title, -1 = not in the bar
; Uses:  D0, D1
;---------------------------------------------------------------------------------------------------
HitBar:
        MOVE.L    mbParam(A6),D1
        SWAP      D1
        CMP.W     MBarHeight,D1                 ; the vertical position
        BGT.S     HitBar.outside                ; below the bar
        SWAP      D1
        CMP.W     lastRight(A3),D1
        BGE.S     HitBar.notitle                ; after the last title
        CMPI.W    #mbMenu1Loc,D1
        BLT.S     HitBar.notitle                ; before the first title
        ; Search from the last title to the first: the menu is the first one with its left edge at
        ; or before the point. The loop always ends, because the left edge of the first title is
        ; mbMenu1Loc.
        MOVEQ     #0,D0
        MOVE.W    (A3),D0
HitBar.HitLoop:
        CMP.W     menuLeft(A3,D0.W),D1          ; from the last title to the first
        BGE.S     HitBar.HitThisOne
        SUBQ.W    #6,D0
        BRA.S     HitBar.HitLoop
HitBar.HitThisOne:
        MOVE.L    D0,mbResult(A6)
HitBar.HitDone:
        RTS
HitBar.notitle:
        CLR.L     mbResult(A6)
        BRA.S     HitBar.HitDone
HitBar.outside:
        MOVE.L    #-1,mbResult(A6)
        BRA.S     HitBar.HitDone

;---------------------------------------------------------------------------------------------------
; CalcBar                                                                                   $0389BE
;
; For message 2. It calculates the left edge of each title. A title has the width of its text plus
; 13 points. This code has a bug. If the parameter is not 0, the routine starts with that menu, but
; does not put its offset into D4. D4 then has the value of the caller. Thus the routine adds the
; width of an incorrect title, or starts at an incorrect menu. InsertMenu is the only caller in the
; ROM and always sends 0. Apple's version of 1994 has a correction (StandardMBDF.a:1460-1461).
;
; Name:  Apple, StandardMBDF.a:1463
; In:    mbParam(A6).L  0 = all titles, or the offset of the first menu to calculate
;        A3.L  menu list
; Out:   menuLeft of each menu, lastRight of the list
; Uses:  D0-D4, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMBDF.a:1463-1556. That version also adds the menus of the system.
;---------------------------------------------------------------------------------------------------
CalcBar:
        MOVE.L    mbParam(A6),D0
        TST.W     D0
        BEQ.S     CalcBar.entireBar
        CMP.W     (A3),D0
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
        CMP.W     (A3),D4                       ; was this the last menu?
        BGT.S     CalcBar.CalcLoopDone
        MOVE.W    D3,menuLeft(A3,D4.W)          ; the left edge of the subsequent title
        BRA.S     CalcBar.CalcLoop
CalcBar.CalcLoopDone:
        MOVE.W    D3,lastRight(A3)
CalcBar.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; HiliteBar                                                                                 $0389FE
;
; For message 5. It highlights one title, or inverts the full bar. It has four states for a title.
; The states 0 and 1 are the same here: each call inverts the title, thus the caller must know its
; present state.
;
; Name:  Apple, StandardMBDF.a:1720
; In:    mbParam(A6).L  high word: 0 = usual, 1 = highlighted, 2 = gray, 3 = busy. Low word: offset
;        of the menu, or 0 for the full bar
;        A2.L  port of the Window Manager
;        A3.L  menu list
; Out:   none
; Uses:  D0-D3, A0, A1, and what the grafProcs of the port change. It changes TempRect.
; Apple: Toolbox/MenuMgr/StandardMBDF.a:1720-1796. That version puts back a copy of the points
;---------------------------------------------------------------------------------------------------
HiliteBar:
        MOVE.L    mbParam(A6),D0
        CMPI.W    #0,D0
        BEQ.W     FlipBar                       ; the full bar
        ; This compares an offset with a horizontal position, the right edge of the last title.
        ; Apple's later version uses lastMenu, the offset of the last menu. A title is at least 13
        ; points wide, thus the test never stops a correct offset.
        CMP.W     lastRight(A3),D0
        BGT.W     BarHiliteDone                 ; no such menu
        MOVE.L    D0,-(SP)                      ; GetTitleRect changes D0
        BSR.W     GetTitleRect
        MOVE.L    (SP)+,D0
        MOVEQ     #0,D3
        MOVE.W    D0,D3
        SWAP      D0                            ; the state
        CMPI.W    #3,D0
        BGT.W     BarHiliteDone                 ; not a known state
        BEQ.S     BusyTitle                     ; busy
        CMPI.W    #2,D0
        BEQ.S     DimTitle                      ; gray
        CMPI.W    #1,D0
        BEQ.S     InvertTitle                   ; highlighted
        PEA       TempRect                      ; usual: invert it back
        _InverRect
        BRA.W     BarHiliteDone
        PEA       TempRect.W                    ; no code comes here
        _EraseRect

;---------------------------------------------------------------------------------------------------
; DrawATitle                                                                                $038A46
;
; Draws the title of one menu. The title becomes gray if the menu is not enabled.
;
; Name:  Apple, StandardMBDF.a:988
; In:    A3.L  menu list
;        D3.W  offset of the menu
;        TempRect  rectangle of the title
; Out:   none
; Uses:  D0-D2, D4, A0, A1, A4, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMBDF.a:907-1042, DrawCommon and DrawATitle, with other code between
;---------------------------------------------------------------------------------------------------
DrawATitle:
        MOVEA.L   menuoH(A3,D3.W),A0            ; the menu
        _HLock
        MOVEA.L   (A0),A4                       ; A4 = the menu record
        BSR.W     GetMenuAscent                 ; D4 = the baseline
        MOVE.W    menuLeft(A3,D3.W),-(SP)
        ADDQ.W    #8,(SP)                       ; the text starts 8 points from the left edge
        MOVE.W    D4,-(SP)
        _MoveTo
        PEA       menuData(A4)                  ; the title
        _DrawString
        MOVEA.L   menuoH(A3,D3.W),A4
        MOVEA.L   (A4),A4
        BTST      #0,menuEnable+3(A4)           ; bit 0 of the flags: is the full menu enabled?
        BEQ.S     DimTitle                      ; no: gray
        BRA.S     UnlockTitle

;---------------------------------------------------------------------------------------------------
; InvertTitle                                                                               $038A72
;
; Inverts one title and unlocks its menu.
;
; Name:  ours
; In:    A3.L  menu list
;        D3.W  offset of the menu
;        TempRect  rectangle of the title
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
;---------------------------------------------------------------------------------------------------
InvertTitle:
        PEA       TempRect
        _InverRect
        BRA.S     UnlockTitle
BusyTitle:
        ; Here the routine makes the title gray or busy. A pattern in the mode patBic clears the
        ; points where the pattern is black.
        LEA       BusyPattern(PC),A0
        BRA.S     InvertTitle.paint
DimTitle:
        LEA       GrayPattern(PC),A0
InvertTitle.paint:
        MOVE.L    A0,-(SP)                      ; the argument of _PenPat
        MOVE.W    #patBic,-(SP)
        _PenMode
        _PenPat
        PEA       TempRect
        _PaintRect
        _PenNormal
UnlockTitle:
        MOVEA.L   menuoH(A3,D3.W),A0
        _HUnlock
BarHiliteDone:
        RTS
FlipBar:
        ; Invert the full bar. The clip region is the bar, and the rectangle has the round corners
        ; of the screen, as in DrawBar.
        MOVEQ     #0,D0                         ; 0 = the rectangle of the full bar
        BSR.W     GetTitleRect
        PEA       TempRect
        _ClipRect
        PEA       portRect(A2)
        MOVE.L    #$100010,-(SP)
        _InverRoundRect
        PEA       portRect(A2)                  ; clip to the full screen again
        _ClipRect
        BRA.S     BarHiliteDone

;---------------------------------------------------------------------------------------------------
; GetTitleRect                                                                              $038ABE
;
; Calculates the rectangle that a highlight inverts: from 1 point before the left edge of a title to
; 4 points after the left edge of the subsequent title. It does not include the first row of the bar
; and the black line. The rectangle of the full bar has these rows too.
;
; Name:  Apple, StandardMBDF.a:1881
; In:    A2.L  port of the Window Manager
;        A3.L  menu list
;        D0.W  offset of the menu, or 0 for the full bar
; Out:   TempRect  the rectangle
; Uses:  D0, A0
; Apple: Toolbox/MenuMgr/StandardMBDF.a:1881-1960. That version also has cases for
;        system menus, and adds the origin of portRect
;---------------------------------------------------------------------------------------------------
GetTitleRect:
        TST.W     D0
        BEQ.S     GetTitleRect.WholeBar         ; the full bar
        LEA       TempRect,A0
        MOVE.W    #1,(A0)+                      ; top
        MOVE.W    menuLeft(A3,D0.W),(A0)
        SUBQ.W    #1,(A0)+                      ; left
        MOVE.W    MBarHeight,(A0)
        SUBQ.W    #1,(A0)+                      ; bottom
        CMP.W     (A3),D0
        BEQ.S     GetTitleRect.useLastRight     ; the last menu
        ADDQ.W    #6,D0                         ; the subsequent menu
        MOVE.W    menuLeft(A3,D0.W),(A0)
        BRA.S     GetTitleRect.right
GetTitleRect.useLastRight:
        MOVE.W    lastRight(A3),(A0)            ; the last menu: its right side
GetTitleRect.right:
        ADDQ.W    #4,(A0)                       ; right
GetTitleRect.GTDone:
        RTS
GetTitleRect.WholeBar:
        LEA       TempRect,A0                   ; menu 0: the full bar
        CLR.L     (A0)+                         ; top and left
        MOVE.W    MBarHeight,(A0)+
        MOVE.W    portRect+right(A2),(A0)
        BRA.S     GetTitleRect.GTDone

;---------------------------------------------------------------------------------------------------
; SaveBitsBar                                                                               $038AFA
;
; For message 7. It opens the box of a menu. It keeps a copy of the screen behind the box, and draws
; an empty white box with a frame and a shadow. The MDEF then draws the items. The copy is one block
; in the heap: a BitMap record and then the points. If there is no memory for it, SavedHandle is 0,
; and RestoreBitsBar makes the windows draw again.
;
; Name:  Apple, StandardMBDF.a:1974
; In:    mbParam(A6).L  offset of the menu
;        A2.L  port of the Window Manager
;        A3.L  menu list
; Out:   mbResult(A6).L  address of barMenuRect, the rectangle of the menu without the frame
;        SavedHandle  the copy, a locked handle, or 0
; Uses:  D0-D4, A0-A4, and what the menu definition routine, ResErrProc and the grafProcs of the
;        port change. It changes TempRect.
; Apple: Toolbox/MenuMgr/StandardMBDF.a:1974-2106. That version has its data for five open menus
;---------------------------------------------------------------------------------------------------
SaveBitsBar:
        MOVE.L    mbParam(A6),D0
        MOVEA.L   menuoH(A3,D0.W),A1            ; the menu
        MOVE.W    menuLeft(A3,D0.W),D3
        MOVEA.L   (A1),A0
        TST.L     menuWidth(A0)                 ; the width and the height
        BPL.S     SaveBitsBar.sized             ; the size is known
        MOVE.L    A1,-(SP)                      ; keep the menu on the stack
        MOVE.L    A1,-(SP)
        _CalcMenuSize                           ; the size is -1: calculate it
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A0),A0
SaveBitsBar.sized:
        BSR.W     CalcMenuRect                  ; the result goes to mbMenuRect
        ; TempRect = the part of the screen to copy: the box with 4 points more at the left, at the
        ; right and at the bottom, for the frame and the shadow. The top does not change, because
        ; the code adds 4 to it before _InsetRect subtracts 4.
        LEA       TempRect,A3
        LEA       mbMenuRect(A6),A4
        MOVEA.L   A4,A2
        MOVE.L    A3,-(SP)                      ; for _InsetRect
        MOVE.W    (A2)+,(A3)
        ADDQ.W    #4,(A3)+                      ; top
        MOVE.W    (A2)+,(A3)+                   ; left
        MOVE.L    (A2),(A3)+                    ; bottom and right
        MOVE.L    #-$30004,-(SP)                ; -4 and -4
        _InsetRect
        ; D3 = the bytes of a row, an even number. D4 = the number of rows. A3 goes back through
        ; TempRect.
        MOVEQ     #$F,D3
        ADD.W     -(A3),D3                      ; right
        MOVE.W    -(A3),D4                      ; bottom
        SUB.W     -(A3),D3                      ; - left
        SUB.W     -(A3),D4                      ; - top
        LSR.W     #4,D3                         ; words for a row
        ADD.W     D3,D3                         ; bytes for a row
        MOVE.W    D3,D0
        MULU.W    D4,D0
        ADDI.W    #bitmapRec,D0
        _NewHandle
        BNE.W     NoSavedBits                   ; no memory
        _HLock
        MOVE.L    A0,SavedHandle
        ; Make the BitMap record. The points start immediately after it.
        MOVEA.L   (A0),A0
        MOVE.W    D3,rowBytes(A0)
        MOVE.L    A0,(A0)                       ; baseAddr = the record + 14
        ADDI.L    #bitmapRec,(A0)
        MOVE.L    (A3),bounds(A0)
        MOVE.L    botRight(A3),bounds+botRight(A0)
        MOVEA.L   WMgrPort,A1
        PEA       portBits(A1)                  ; from the screen
        MOVE.L    A0,-(SP)                      ; to the copy
        BSR.W     CopyMenuBits
DrawStruct:
        ; Draw the box.
        LEA       mbMenuRect(A6),A4
        MOVE.L    A4,-(SP)
        _EraseRect
        SUBQ.W    #2,SP                         ; space for the result
        MOVE.L    A4,-(SP)
        _EmptyRect
        TST.B     (SP)+
        BNE.S     SaveBitsBar.noframe           ; a menu without items: no frame and no shadow
        _PenNormal
        ; Put four points on the stack: _MoveTo and three _LineTo calls take them in the opposite
        ; sequence. The line goes down at the left, then along the bottom, and then up at the right.
        ; The black line of the bar is the top of the frame.
        MOVE.L    botRight(A4),-(SP)
        MOVE.L    (SP),-(SP)                    ; a second copy. The vertical word of the first one changes below
        MOVE.L    (A4),-(SP)                    ; top, left
        SUBQ.W    #1,2(SP)                      ; left - 1
        MOVE.L    (SP),-(SP)                    ; a copy of this point
        MOVE.W    bottom(A4),4(SP)              ; the second point: bottom, left - 1
        MOVE.W    (A4),$C(SP)                   ; the last point: top, right
        _MoveTo
        _LineTo
        _LineTo
        _LineTo
        ; The shadow: a pen of 2 by 2 points goes along the bottom and the right side. It starts 2
        ;             points after the corner.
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
        ; Give the rectangle to the Menu Manager.
SaveBitsBar.noframe:
        MOVE.L    mbMenuRect(A6),barMenuRect
        MOVE.L    mbMenuRect+4(A6),barMenuRect+4
        LEA       barMenuRect,A0
        MOVE.L    A0,mbResult(A6)
        RTS

;---------------------------------------------------------------------------------------------------
; CalcMenuRect                                                                              $038BF4
;
; Calculates the rectangle of an open menu. Its left side is at the left edge of the title. If there
; is not sufficient space at the right, the menu moves to the left, to 8 points from the side of the
; screen.
;
; Name:  Apple, StandardMBDF.a:2115
; In:    A0.L  menu record
;        A2.L  port of the Window Manager
;        D3.W  left edge of the title
; Out:   mbMenuRect(A6)  the rectangle
; Uses:  D0, D1, D3, A1
;---------------------------------------------------------------------------------------------------
CalcMenuRect:
        MOVE.W    D3,D0
        ADD.W     menuWidth(A0),D0
        ADDQ.W    #8,D0
        CMP.W     portRect+right(A2),D0
        BLE.S     CalcMenuRect.left             ; there is sufficient space
        MOVE.W    portRect+right(A2),D3
        SUBQ.W    #8,D3
        SUB.W     menuWidth(A0),D3
CalcMenuRect.left:
        LEA       mbMenuRect(A6),A1
        MOVE.W    MBarHeight,D1
        MOVE.W    D1,(A1)+                      ; top
        MOVE.W    D3,(A1)+                      ; left
        ADD.W     menuHeight(A0),D1
        MOVE.W    D1,(A1)+                      ; bottom
        ADD.W     menuWidth(A0),D3
        MOVE.W    D3,(A1)                       ; right
        RTS

;---------------------------------------------------------------------------------------------------
; CopyMenuBits                                                                              $038C26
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
        MOVEA.L   SavedHandle.W,A0              ; no code comes here. The trap is for color, and this ROM has no Color QuickDraw
        MOVE.L    A0,-(SP)
        _DisposPixMap
NoSavedBits:
        CLR.L     SavedHandle                   ; no memory for the copy
        BRA.W     DrawStruct

;---------------------------------------------------------------------------------------------------
; RestoreBitsBar                                                                            $038C48
;
; For message 8. It closes the box of a menu. It puts the copy of the screen back. If there is no
; copy, it draws the windows in that area again.
;
; Name:  Apple, StandardMBDF.a:2609
; In:    mbParam(A6).L  offset of the menu. The routine uses it only if there is no copy
;        A2.L  port of the Window Manager
;        A3.L  menu list
;        SavedHandle  the copy, or 0
; Out:   SavedHandle  0
; Uses:  D0-D4, A0, A1, A4, and what the menu definition routine, the window definition functions,
;        the routine in DeskHook, ResErrProc and the grafProcs of the port change
;---------------------------------------------------------------------------------------------------
RestoreBitsBar:
        MOVE.L    SavedHandle,D0
        BEQ.S     RestoreBitsBar.nocopy         ; no copy
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0
        MOVE.L    A0,-(SP)                      ; from the copy
        PEA       portBits(A2)                  ; to the screen
        BSR.S     CopyMenuBits
        MOVEA.L   SavedHandle,A0
        _DisposHandle
        CLR.L     SavedHandle
        RTS
        ; Calculate the rectangle of the menu again, with its frame and its shadow.
RestoreBitsBar.nocopy:
        MOVE.L    mbParam(A6),D0
        MOVE.W    menuLeft(A3,D0.W),D3
        MOVEA.L   menuoH(A3,D0.W),A4            ; A4 = the menu
        MOVEA.L   (A4),A0
        TST.L     menuWidth(A0)
        BPL.S     RestoreBitsBar.sized          ; the size is known
        MOVE.L    A4,-(SP)
        _CalcMenuSize
        MOVEA.L   (A4),A0
RestoreBitsBar.sized:
        BSR.W     CalcMenuRect
        LEA       mbMenuRect(A6),A1
        ADDQ.W    #2,A1                         ; the top does not change
        SUBQ.W    #1,(A1)+                      ; left
        ADDQ.W    #2,(A1)+                      ; bottom
        ADDQ.W    #2,(A1)                       ; right
        ; Make a region of it. The region stays on the stack until _DisposRgn.
        SUBQ.W    #4,SP                         ; space for the handle
        _NewRgn
        MOVE.L    (SP),-(SP)
        PEA       mbMenuRect(A6)
        _RectRgn
        SUBQ.W    #4,SP
        _FrontWindow
        MOVE.L    4(SP),-(SP)                   ; the region
        _PaintBehind                            ; draw the desktop and the windows from the front window back
        _DisposRgn
        RTS
BusyPattern:
        ; The two patterns for a title: busy, and gray.
        DC.B      $FF,$00,$FF,$00,$FF,$00,$FF,$00
GrayPattern:
        DC.B      $AA,$55,$AA,$55,$AA,$55,$AA,$55 ; gray

        ; Four images of the apple, 16 by 16 points. No code in this ROM uses them. The first two
        ; have 4 bits for a point. The comments show the color number of each point, and a dot for
        ; the background.
        ; 4 bits, background 0
        DC.W      $0000,$0000,$0000,$0000       ; ................
        DC.W      $0000,$0000,$0660,$0000       ; .........66.....
        DC.W      $0000,$0000,$6600,$0000       ; ........66......
        DC.W      $0000,$0000,$6000,$0000       ; ........6.......
        DC.W      $0000,$6666,$0666,$6000       ; ....6666.6666...
        DC.W      $0006,$6666,$6666,$6600       ; ...66666666666..
        DC.W      $0002,$2222,$2222,$0000       ; ...222222222....
        DC.W      $000B,$BBBB,$BBBB,$0000       ; ...BBBBBBBBB....
        DC.W      $000B,$BBBB,$BBBB,$0000       ; ...BBBBBBBBB....
        DC.W      $000A,$AAAA,$AAAA,$AA00       ; ...AAAAAAAAAAA..
        DC.W      $0000,$AAAA,$AAAA,$A000       ; ....AAAAAAAAA...
        DC.W      $0000,$8888,$8888,$8000       ; ....888888888...
        DC.W      $0000,$0CCC,$CCCC,$0000       ; .....CCCCCCC....
        DC.W      $0000,$00CC,$0CC0,$0000       ; ......CC.CC.....
        DC.W      $0000,$0000,$0000,$0000       ; ................
        DC.W      $0000,$0000,$0000,$0000       ; ................
        ; 4 bits, background $F
        DC.W      $FFFF,$FFFF,$FFFF,$FFFF       ; ................
        DC.W      $FFFF,$FFFF,$F66F,$FFFF       ; .........66.....
        DC.W      $FFFF,$FFFF,$66FF,$FFFF       ; ........66......
        DC.W      $FFFF,$FFFF,$6FFF,$FFFF       ; ........6.......
        DC.W      $FFFF,$6666,$F666,$6FFF       ; ....6666.6666...
        DC.W      $FFF6,$6666,$6666,$66FF       ; ...66666666666..
        DC.W      $FFF2,$2222,$2222,$FFFF       ; ...222222222....
        DC.W      $FFFB,$BBBB,$BBBB,$FFFF       ; ...BBBBBBBBB....
        DC.W      $FFFB,$BBBB,$BBBB,$FFFF       ; ...BBBBBBBBB....
        DC.W      $FFFA,$AAAA,$AAAA,$AAFF       ; ...AAAAAAAAAAA..
        DC.W      $FFFF,$AAAA,$AAAA,$AFFF       ; ....AAAAAAAAA...
        DC.W      $FFFF,$8888,$8888,$8FFF       ; ....888888888...
        DC.W      $FFFF,$FCCC,$CCCC,$FFFF       ; .....CCCCCCC....
        DC.W      $FFFF,$FFCC,$FCCF,$FFFF       ; ......CC.CC.....
        DC.W      $FFFF,$FFFF,$FFFF,$FFFF       ; ................
        DC.W      $FFFF,$FFFF,$FFFF,$FFFF       ; ................
        ; 1 bit
        DC.W      $0000                         ; ................
        DC.W      $0060                         ; .........##.....
        DC.W      $00C0                         ; ........##......
        DC.W      $0080                         ; ........#.......
        DC.W      $0F78                         ; ....####.####...
        DC.W      $1FFC                         ; ...###########..
        DC.W      $1FF0                         ; ...#########....
        DC.W      $1FF0                         ; ...#########....
        DC.W      $1FF0                         ; ...#########....
        DC.W      $1FFC                         ; ...###########..
        DC.W      $0FF8                         ; ....#########...
        DC.W      $0FF8                         ; ....#########...
        DC.W      $07F0                         ; .....#######....
        DC.W      $0360                         ; ......##.##.....
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        ; 1 bit, inverted
        DC.W      $FFFF                         ; ################
        DC.W      $FF9F                         ; #########..#####
        DC.W      $FF3F                         ; ########..######
        DC.W      $FF7F                         ; ########.#######
        DC.W      $F087                         ; ####....#....###
        DC.W      $E003                         ; ###...........##
        DC.W      $E00F                         ; ###.........####
        DC.W      $E00F                         ; ###.........####
        DC.W      $E00F                         ; ###.........####
        DC.W      $E003                         ; ###...........##
        DC.W      $F007                         ; ####.........###
        DC.W      $F007                         ; ####.........###
        DC.W      $F80F                         ; #####.......####
        DC.W      $FC9F                         ; ######..#..#####
        DC.W      $FFFF                         ; ################
        DC.W      $FFFF                         ; ################
