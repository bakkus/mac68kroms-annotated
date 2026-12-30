; WMGR.s
; Window Manager
; $00B868-$00C764
;
; The traps that keep the window list, draw frames, and decide which part
; of the screen a program has to redraw. NewString, SetString and
; DeltaPoint live here and do not touch a window. InitWindows calls
; DELETEMENU_CONT_4, in the Menu Manager, to draw the empty menu bar.
;
; THE LIST. WindowList points at the front window, and nextWindow at the
; one behind it. Hidden windows stay in the list. FrontWindow returns the
; first visible window other than GhostWindow.
;
; THE RECORD. The record starts with a GrafPort, so a window pointer is a
; port pointer. visRgn and clipRgn are local. After the port:
;
;     windowKind     8 when NewWindow made it. A negative kind is a desk
;                    accessory
;     wVisible, wHilited, wGoAway, and one spare byte
;     structRgn      frame and content, global
;     contRgn        content, global
;     updateRgn      the content the program must draw, global
;     windowDef      the WDEF handle, with the variation in the high byte
;     wDataHandle, wTitleHandle, and wTitleWidth
;     wControlList, nextWindow, windowPic, wRefCon
;
; The record is $9C bytes. WMgrPort is a port for the whole screen, in
; global coordinates. GetSetWPort makes it current and leaves the caller's
; port in D4. ClipAbove reduces its clip to GrayRgn with the windows in
; front taken out. GrayRgn is the round-cornered screen without the menu
; bar.
;
; PAINTING. PaintOne draws one frame. The high byte of PaintWhite erases
; the changed content, and the high byte of SaveUpdate adds it to
; updateRgn. PaintBehind paints the desktop and then each visible window
; from a starting window to the back. CalcVis builds one visRgn.
; CalcVBehind repeats that for the windows a change actually meets.
;
; ShowHide and SizeWindow call SaveOld before the regions change and
; DrawNew after. DrawNew XORs the saved regions with the new ones.
; MoveWindow copies the pixels that remain on the screen.
;
; UPDATES AND ACTIVATE. CheckUpdate finds a visible window whose updateRgn
; is not empty. A windowPic is drawn instead of an event. BeginUpdate
; saves visRgn in SaveVisRgn, clips it to updateRgn, and clears updateRgn.
; CurActivate and CurDeactive each hold one window. A positive
; CurDeactive has not been delivered yet and is left in place.
; BringToFront and HiliteWindow post no event. DragFlag tells BringToFront
; to skip the frame, which is how MoveWindow avoids painting it twice.
;
; Doc:   Inside Macintosh Vol I, The Window Manager
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
; NewString                                                                                 $00B868
;
; FUNCTION NewString (theString: Str255): StringHandle. Copies a Pascal
; string into a new handle.
;
; In:    4(SP).L  the string
; Out:   8(SP).L  the handle. The string pointer is removed
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol I, The Window Manager, NewString
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
NewString:
        BSR.S     GET_STR_PTR_LEN                   ; length byte plus the text
        _PtrToHand
        MOVE.L    A0,8(SP)                          ; the handle
        MOVE.L    (SP)+,(SP)                        ; drop the string pointer
        RTS
;---------------------------------------------------------------------------------------------------
; GET_STR_PTR_LEN                                                                           $00B874
;
; The address and the size of the Pascal string on the stack. The offset
; includes the return address of this routine.
;
; In:    8(SP).L  the string
; Out:   A0.L  the same address
;        D0.L  the size, length byte included
; Uses:  D0, A0
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
GET_STR_PTR_LEN:
        MOVEA.L   8(SP),A0
        MOVEQ     #0,D0
        MOVE.B    (A0),D0
        ADDQ.W    #1,D0                             ; count the length byte
        RTS
;---------------------------------------------------------------------------------------------------
; SetString                                                                                 $00B880
;
; PROCEDURE SetString (h: StringHandle; theString: Str255). Replaces the
; contents of a string handle.
;
; In:    8(SP).L  the handle
;        4(SP).L  the string
; Out:   the handle's data. Both arguments are removed
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol I, The Window Manager, SetString
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
SetString:
        MOVEA.L   8(SP),A1
        BSR.S     GET_STR_PTR_LEN
        _PtrToXHand                                 ; resize the handle and copy
        BRA.W     STRIP_2PARAMS_RTS
;---------------------------------------------------------------------------------------------------
; FIND_PREV_WINDOW                                                                          $00B88C
;
; The window in front of a given window. Zero finds the last window,
; because the loop stops when nextWindow is zero.
;
; In:    D0.L  the window, or 0 for the last
; Out:   A0.L  the window in front of it, or 0 if it is first
;        D0.L  the value that was passed in
; Uses:  A1
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
FIND_PREV_WINDOW:
        MOVE.L    D0,-(SP)
        MOVEA.L   WindowList,A1                     ; the front window
        SUBA.L    A0,A0                             ; no window in front of it yet
FPWIN_LOOP:
        CMPA.L    (SP),A1
        BEQ.S     FPWIN_FOUND
        MOVEA.L   A1,A0
        MOVEA.L   nextWindow(A0),A1                 ; the one behind
        MOVE.L    A1,D0
        BNE.S     FPWIN_LOOP
FPWIN_FOUND:
        MOVE.L    (SP)+,D0
        RTS
;---------------------------------------------------------------------------------------------------
; INSERT_WINDOW                                                                             $00B8A6
;
; Links a window into WindowList behind another window. Nothing is drawn.
;
; In:    8(SP).L  the window
;        4(SP).L  the window that should be in front of it, or 0 for the end
; Out:   the list. Both arguments are removed
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
INSERT_WINDOW:
        MOVE.L    8(SP),D1
        MOVEA.L   D1,A1
        CLR.L     nextWindow(A1)                    ; it will be the last
        TST.L     WindowList
        BNE.S     INSWIN_HAS_LIST
        MOVE.L    D1,WindowList                     ; the only window
        BRA.S     STRIP_2PARAMS_RTS
INSWIN_HAS_LIST:
        MOVE.L    4(SP),D0
        BEQ.S     INSWIN_AT_END                     ; 0: append it
        MOVEA.L   D0,A0
        MOVE.L    nextWindow(A0),nextWindow(A1)     ; splice it in behind the given window
        MOVE.L    A1,nextWindow(A0)
        BRA.S     STRIP_2PARAMS_RTS
INSWIN_AT_END:
        MOVEQ     #0,D0                             ; 0 finds the last window
        BSR.S     FIND_PREV_WINDOW
        MOVE.L    D1,nextWindow(A0)
;---------------------------------------------------------------------------------------------------
; STRIP_2PARAMS_RTS                                                                         $00B8D8
;
; The shared return for two long arguments. The return address is under
; the arguments, so it is popped and the arguments are dropped.
;
; In:    8 bytes of arguments under the return address
; Out:   those arguments are gone
; Uses:  A0
;---------------------------------------------------------------------------------------------------
STRIP_2PARAMS_RTS:
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP                             ; drop the return, then 8 bytes of arguments
        JMP       (A0)
;---------------------------------------------------------------------------------------------------
; DeleteWindow                                                                              $00B8DE
;
; Unlinks a window. The screen is left as it is. The front window has no
; predecessor, so the unlink writes WindowList through the address
; WindowList-nextWindow.
;
; In:    4(SP).L  the window
; Out:   the list. The argument is removed
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
DeleteWindow:
        MOVE.L    4(SP),D0
        BSR.S     FIND_PREV_WINDOW
        MOVE.L    A0,D1
        BNE.S     DELWIN_UNLINK
        LEA       WindowList-nextWindow,A0          ; nextWindow of this address is WindowList
DELWIN_UNLINK:
        MOVEA.L   D0,A1
        MOVE.L    nextWindow(A1),nextWindow(A0)     ; the previous window skips this one
        BRA.S     CALCVIS_EXIT_2
;---------------------------------------------------------------------------------------------------
; CalcVis                                                                                   $00B8F6
;
; PROCEDURE CalcVis (window: WindowPeek). Builds visRgn: the content, on
; the desktop, with every visible frame in front removed. A hidden window
; gets an empty visRgn. The region is returned in local coordinates.
;
; In:    4(SP).L  the window, or 0
; Out:   visRgn. The argument is removed
; Uses:  D0-D2, D4, A0-A3
; Doc:   Inside Macintosh Vol I, The Window Manager, CalcVis
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
CalcVis:
        MOVEM.L   D4/A2-A3,-(SP)
        MOVE.L    $10(SP),D0
        BEQ.S     CALCVIS_EXIT
        MOVEA.L   D0,A2
        MOVE.L    visRgn(A2),D4                     ; visRgn, still local
        TST.B     wVisible(A2)                      ; hidden
        BNE.S     CALCVIS_VISIBLE
        MOVE.L    D4,-(SP)
        _SetEmptyRgn                                ; an empty visRgn
CALCVIS_EXIT:
        MOVEM.L   (SP)+,D4/A2-A3
;---------------------------------------------------------------------------------------------------
; CALCVIS_EXIT_2                                                                            $00B914
;
; The shared return for one long argument.
;
; In:    4 bytes of argument under the return address
; Out:   that argument is gone
;---------------------------------------------------------------------------------------------------
CALCVIS_EXIT_2:
        MOVE.L    (SP)+,(SP)                        ; drop the window pointer
CALCVIS_DONE:
        RTS
CALCVIS_VISIBLE:
        MOVE.L    GrayRgn,-(SP)                     ; the desktop
        MOVE.L    contRgn(A2),-(SP)                 ; the content, global
        MOVE.L    D4,-(SP)
        _SectRgn
        BSR.S     CALCVIS_CONT                      ; subtract every visible frame in front
        MOVE.L    D4,-(SP)
        MOVE.L    portBits+bounds(A2),-(SP)         ; the origin makes these coordinates local
        _OfsetRgn
        BRA.S     CALCVIS_EXIT
;---------------------------------------------------------------------------------------------------
; CALCVIS_CONT                                                                              $00B930
;
; Subtracts structRgn of every visible window in front of A2 from the
; region in D4. A2 equal to zero runs the whole list. The loop stops on
; the window itself.
;
; In:    D4.L  the region, global
;        A2.L  the window the subtraction stops at
; Out:   D4, the region
; Uses:  D0-D2, A0, A1, A3
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
CALCVIS_CONT:
        MOVEA.L   WindowList,A3
CALCVIS_LOOP:
        CMPA.L    A2,A3
        BEQ.S     CALCVIS_DONE
        TST.B     wVisible(A3)                      ; a hidden window covers nothing
        BEQ.S     CALCVIS_SKIP
        MOVE.L    D4,-(SP)
        MOVE.L    structRgn(A3),-(SP)               ; its frame
        MOVE.L    D4,-(SP)
        _DiffRgn
CALCVIS_SKIP:
        MOVEA.L   nextWindow(A3),A3
        BRA.S     CALCVIS_LOOP
;---------------------------------------------------------------------------------------------------
; CalcVBehind                                                                               $00B94E
;
; PROCEDURE CalcVisBehind (startWindow: WindowPeek; clobberedRgn:
; RgnHandle). Recalculates visRgn from this window back. A window whose
; content rectangle misses the changed area is left alone.
;
; In:    8(SP).L  the first window, or 0
;        4(SP).L  the changed area, global
; Out:   the visRgn values. Both arguments are removed
; Uses:  D0-D2, A0-A2
; Doc:   Inside Macintosh Vol I, The Window Manager, CalcVisBehind
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
CalcVBehind:
        MOVE.L    A2,-(SP)
        MOVE.L    $C(SP),D0
        BEQ.S     CALCVBEHIND_EMPTY
        MOVEA.L   D0,A2
CALCVBEHIND_NEXT:
        MOVE.L    A2,-(SP)
        BSR.S     CalcVis
CALCVBEHIND_SKIP:
        MOVEA.L   nextWindow(A2),A2
        MOVE.L    A2,D0
        BEQ.S     CALCVBEHIND_EMPTY
        TST.B     wVisible(A2)                      ; a hidden window
        BEQ.S     CALCVBEHIND_SKIP
        SUBQ.W    #2,SP
        MOVEA.L   contRgn(A2),A0
        MOVEA.L   (A0),A0
        PEA       rgnBBox(A0)                       ; the rectangle around the content
        MOVEA.L   $E(SP),A0
        MOVEA.L   (A0),A0
        PEA       rgnBBox(A0)                       ; the rectangle around the changed area
        PEA       ToolScratch                       ; the intersection itself is not kept
        _SectRect
        TST.B     (SP)+
        BEQ.S     CALCVBEHIND_SKIP                  ; they do not meet: skip the visRgn
        BRA.S     CALCVBEHIND_NEXT
CALCVBEHIND_EMPTY:
        MOVEA.L   (SP)+,A2
        BRA.W     STRIP_2PARAMS_RTS
;---------------------------------------------------------------------------------------------------
; ClipAbove                                                                                 $00B992
;
; PROCEDURE ClipAbove (window: WindowPeek). The clip of WMgrPort becomes
; GrayRgn without the visible windows in front of this one.
;
; In:    4(SP).L  the window, or 0 to remove every window
; Out:   clipRgn of WMgrPort. The argument is removed
; Uses:  D0-D2, D4, A0-A3
; Doc:   Inside Macintosh Vol I, The Window Manager, ClipAbove
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
ClipAbove:
        MOVEM.L   D4/A2-A3,-(SP)
        MOVEA.L   WMgrPort,A0
        MOVE.L    clipRgn(A0),D4                    ; clipRgn of the Window Manager port
        MOVEA.L   $10(SP),A2
        MOVE.L    D4,-(SP)
        MOVE.L    GrayRgn,-(SP)                     ; keep only the desktop
        MOVE.L    D4,-(SP)
        _SectRgn
        BSR.S     CALCVIS_CONT
        MOVEM.L   (SP)+,D4/A2-A3
        MOVE.L    (SP)+,(SP)
        RTS
;---------------------------------------------------------------------------------------------------
; PaintOne                                                                                  $00B9B6
;
; PROCEDURE PaintOne (window: WindowPeek; clobberedRgn: RgnHandle). Draws
; the frame of one window where the region changed. A zero window paints
; the desktop. The high byte of PaintWhite asks for the changed content
; to be erased. The high byte of SaveUpdate adds that content to
; updateRgn.
;
; In:    8(SP).L  the window, or 0 for the desktop
;        4(SP).L  the changed area, global
; Out:   the frame, and updateRgn when SaveUpdate asks. WMgrPort is current
; Uses:  D0-D4, A0-A3, and the WDEF, DeskHook and the port
; Doc:   Inside Macintosh Vol I, The Window Manager, PaintOne
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
PaintOne:
        MOVEM.L   D3-D4/A2-A3,-(SP)
        MOVEA.L   $18(SP),A2
        BSR.S     PAINTONE_CONT
        MOVE.L    A2,D0
        BNE.S     PAINTONE_NO
        MOVE.L    $14(SP),-(SP)
        _SetClip
        BSR.W     PAINTONE_CONT_2
PAINTONE_EXIT:
        MOVEM.L   (SP)+,D3-D4/A2-A3
        BRA.W     STRIP_2PARAMS_RTS
PAINTONE_NO:
        TST.B     wVisible(A2)                      ; hidden
        BEQ.S     PAINTONE_EXIT
        MOVE.L    $14(SP),-(SP)
        MOVE.L    structRgn(A2),-(SP)               ; the changed area inside the frame
        MOVE.L    D3,-(SP)
        _SectRgn
        BSR.S     PAINTONE_SKIP
        MOVE.L    A2,-(SP)
        BSR.S     ClipAbove                         ; windows in front come out of the clip
        BSR.S     PAINTONE_SKIP
        MOVEA.L   A2,A3
        BSR.W     MOVEWINDOW_CONT_2                 ; draw the frame
        BSR.W     PAINTBEHIND_EMPTY
        MOVEA.L   (SP)+,A3
        MOVE.L    contRgn(A2),-(SP)                 ; the changed part of the content
        MOVE.L    D3,-(SP)
        MOVE.L    A3,-(SP)
        _SectRgn
        TST.B     PaintWhite                        ; the high byte: erase that part
        BEQ.S     PAINTONE_NO_2
        MOVE.L    A3,-(SP)
        _EraseRgn
PAINTONE_NO_2:
        TST.B     SaveUpdate                        ; the high byte: add it to updateRgn
        BEQ.S     PAINTONE_NO_3
        MOVE.L    updateRgn(A2),-(SP)
        MOVE.L    A3,-(SP)
        MOVE.L    updateRgn(A2),-(SP)
        _UnionRgn
PAINTONE_NO_3:
        MOVE.L    A3,-(SP)
        _DisposRgn
        BRA.S     PAINTONE_EXIT
;---------------------------------------------------------------------------------------------------
; PAINTONE_CONT                                                                             $00BA28
;
; Makes WMgrPort current. PaintOne and PaintBehind share it.
;
; In:    A5.L  the QuickDraw globals
; Out:   A3.L  WMgrPort
;        D3.L  its clipRgn
;        D4.L  the port that was current
; Uses:  A0
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
PAINTONE_CONT:
        BSR.W     GetSetWPort
        MOVEA.L   WMgrPort,A3
        MOVE.L    clipRgn(A3),D3                    ; clipRgn is the work region
        RTS
;---------------------------------------------------------------------------------------------------
; PAINTONE_SKIP                                                                             $00BA36
;
; Returns from PaintOne when the work region is empty. The empty test's
; return address is dropped, so PaintOne's own return is the one taken.
;
; In:    D3.L  the region
; Out:   back to PaintOne's caller when the region is empty
; Uses:  D0, A0
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
PAINTONE_SKIP:
        SUBQ.W    #2,SP
        MOVE.L    D3,-(SP)
        _EmptyRgn
        TST.B     (SP)+
        BNE.S     PAINTONE_SKIP_ERR                 ; empty: nothing of this window to paint
        RTS
PAINTONE_SKIP_ERR:
        ADDQ.W    #4,SP                             ; do not return into PaintOne
        BRA.S     PAINTONE_EXIT
;---------------------------------------------------------------------------------------------------
; PAINTONE_CONT_2                                                                           $00BA46
;
; Paints the desktop in the current clip. DeskHook, when it is set, is
; the painter. It is entered with D0 clear and does not return here.
;
; In:    A3.L  WMgrPort
;        its clipRgn, the area to paint
; Out:   the desktop pixels
; Uses:  D0, A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
PAINTONE_CONT_2:
        CLR.L     -(SP)                             ; 0 removes every window from the clip
        _ClipAbove
        MOVE.L    DeskHook,D0                       ; no hook: paint the pattern. D0 is 0
        BEQ.S     PAINTONE_NO_4
        MOVEA.L   D0,A0
        MOVEQ     #0,D0                             ; the hook paints, and does not return here
        JMP       (A0)
PAINTONE_NO_4:
        PEA       portRect(A3)                      ; the screen
        PEA       DeskPattern
        _FillRect
        RTS
;---------------------------------------------------------------------------------------------------
; PaintBehind                                                                               $00BA62
;
; PROCEDURE PaintBehind (startWindow: WindowPeek; clobberedRgn: RgnHandle).
; Repaints a band of the screen: the desktop under the clip, then each
; visible window from the start window to the back. The content is erased
; once, and PaintWhite is cleared so PaintOne does not erase again.
;
; In:    8(SP).L  the first window, or 0 for the desktop only
;        4(SP).L  the changed area, global
; Out:   the screen. Both arguments are removed. WMgrPort is current
; Uses:  D0-D4, A0-A3, and the WDEF, DeskHook and the port
; Doc:   Inside Macintosh Vol I, The Window Manager, PaintBehind
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
PaintBehind:
        MOVEM.L   D3-D4/A2-A3,-(SP)
        BSR.S     PAINTONE_CONT
        MOVE.L    $14(SP),-(SP)
        MOVE.L    D3,-(SP)
        _CopyRgn
        BSR.S     PAINTBEHIND_EMPTY
        MOVE.L    (SP)+,D4
        MOVEA.L   $18(SP),A2
        MOVE.L    A2,-(SP)                          ; the window the paint starts at
        _ClipAbove
        MOVE.L    D3,-(SP)
        MOVE.L    D4,-(SP)
        _CopyRgn
        BSR.S     PAINTONE_CONT_2
        MOVE.L    D4,-(SP)
        MOVE.L    D3,-(SP)
        MOVE.L    D4,-(SP)
        _DiffRgn
        PEA       portRect(A3)                      ; the whole port, for the erase
        _ClipRect
        MOVE.L    D4,-(SP)
        _EraseRgn
        MOVE.L    D4,-(SP)
        _DisposRgn
        CLR.W     PaintWhite                        ; PaintOne must not erase a second time
PAINTBEHIND_LOOP:
        MOVE.L    A2,D0
        BEQ.S     PAINTBEHIND_OK
        TST.B     wVisible(A2)                      ; a hidden window
        BEQ.S     PAINTBEHIND_SKIP
        MOVE.L    A2,-(SP)
        MOVE.L    $18(SP),-(SP)                     ; the same changed area
        _PaintOne
PAINTBEHIND_SKIP:
        MOVEA.L   nextWindow(A2),A2
        BRA.S     PAINTBEHIND_LOOP
PAINTBEHIND_OK:
        ST.B      PaintWhite                        ; PaintOne erases again
        MOVEM.L   (SP)+,D3-D4/A2-A3
        BRA.W     STRIP_2PARAMS_RTS
;---------------------------------------------------------------------------------------------------
; PAINTBEHIND_EMPTY                                                                         $00BAC2
;
; A new empty region, left on the stack in place of the return address.
; Callers pop it. The same size as writing the two instructions out.
;
; In:    none
; Out:   (SP).L  the region
; Uses:  D0, A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
PAINTBEHIND_EMPTY:
        SUBQ.W    #4,SP
        _NewRgn
        MOVEA.L   4(SP),A0                          ; leave the new region on the stack
        MOVE.L    (SP)+,(SP)
        JMP       (A0)
;---------------------------------------------------------------------------------------------------
; SaveOld                                                                                   $00BACE
;
; PROCEDURE SaveOld (window: WindowPeek). Copies structRgn and contRgn
; before a change. DrawNew compares those copies and then frees them.
; One pair of copies is kept, at OldStructure and the long after it.
;
; In:    4(SP).L  the window
; Out:   the two copies. The argument is removed
; Uses:  D0, D3, D4, A0-A2
; Doc:   Inside Macintosh Vol I, The Window Manager, SaveOld
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
SaveOld:
        MOVEM.L   D3-D4/A2,-(SP)
        BSR.S     PAINTBEHIND_EMPTY
        MOVE.L    (SP)+,D3                          ; a copy of structRgn
        BSR.S     PAINTBEHIND_EMPTY
        MOVE.L    (SP)+,D4                          ; a copy of contRgn
        MOVEA.L   $10(SP),A2
        MOVE.L    structRgn(A2),-(SP)
        MOVE.L    D3,-(SP)
        _CopyRgn
        MOVE.L    contRgn(A2),-(SP)
        MOVE.L    D4,-(SP)
        _CopyRgn
        MOVEM.L   D3-D4,OldStructure                ; OldStructure, then the old content
        MOVEM.L   (SP)+,D3-D4/A2
        MOVE.L    (SP)+,(SP)
        RTS
;---------------------------------------------------------------------------------------------------
; DrawNew                                                                                   $00BAFC
;
; PROCEDURE DrawNew (window: WindowPeek; update: BOOLEAN). Repaints after
; SaveOld. The changed area is the old frame XOR the new frame, together
; with the old content XOR the new content. A hidden window contributes
; only the two old regions. The update flag is copied into SaveUpdate for
; the PaintOne of this window.
;
; In:    6(SP).L  the window
;        4(SP).B  nonzero: the new content joins updateRgn
;        OldStructure and the following long, from SaveOld
; Out:   the screen. The copies are freed and 6 bytes are removed
; Uses:  D0-D4, A0-A2, and the WDEF, DeskHook and the port
; Doc:   Inside Macintosh Vol I, The Window Manager, DrawNew
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
DrawNew:
        MOVEM.L   D3-D4/A2,-(SP)
        MOVEA.L   $12(SP),A2
        MOVEM.L   OldStructure,D3-D4
        TST.B     wVisible(A2)                      ; hidden: the copies are the whole change
        BEQ.S     DRAWNEW_SKIP
        MOVE.L    structRgn(A2),-(SP)
        MOVE.L    D3,-(SP)
        MOVE.L    D3,-(SP)                          ; the frame that appeared or vanished
        _XOrRgn
        MOVE.L    contRgn(A2),-(SP)
        MOVE.L    D4,-(SP)
        MOVE.L    D4,-(SP)                          ; the content that appeared or vanished
        _XOrRgn
DRAWNEW_SKIP:
        MOVE.L    D4,-(SP)
        MOVE.L    D3,-(SP)
        MOVE.L    D3,-(SP)
        _UnionRgn
        MOVE.B    $10(SP),SaveUpdate                ; the caller's flag, its high byte
        MOVE.L    A2,-(SP)
        MOVE.L    D3,-(SP)
        _PaintOne
        ST.B      SaveUpdate                        ; on again
        MOVE.L    nextWindow(A2),-(SP)              ; the windows behind this one
        MOVE.L    D3,-(SP)
        _PaintBehind
        MOVE.L    A2,-(SP)
        MOVE.L    D3,-(SP)
        _CalcVBehind                                ; this window, and the ones the change meets
        MOVE.L    D3,-(SP)
        _DisposRgn
        MOVE.L    D4,-(SP)
        _DisposRgn
        MOVEM.L   (SP)+,D3-D4/A2
;---------------------------------------------------------------------------------------------------
; DRAWNEW_EXIT                                                                              $00BB56
;
; The shared return for 6 bytes of arguments.
;
; In:    the return address, then 6 bytes
; Out:   those bytes are gone
; Uses:  A0
;---------------------------------------------------------------------------------------------------
DRAWNEW_EXIT:
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP                             ; drop the return, then 6 bytes
        JMP       (A0)
;---------------------------------------------------------------------------------------------------
; ShowHide                                                                                  $00BB5C
;
; PROCEDURE ShowHide (theWindow: WindowPtr; showFlag: BOOLEAN). Shows or
; hides a window and repairs the screen. The order of the list does not
; change, and neither does the highlight. An equal flag byte is left alone.
;
; In:    6(SP).L  the window
;        4(SP).B  nonzero shows it
; Out:   wVisible, the regions, and the screen. 6 bytes are removed
; Uses:  D0-D4, A0, A2, A3. A1 is saved: ShowWindow holds its return there
; Doc:   Inside Macintosh Vol I, The Window Manager, ShowHide
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
ShowHide:
        MOVEM.L   D3-D4/A1/A3,-(SP)
        MOVEA.L   $16(SP),A3
        MOVE.B    $14(SP),D3
        CMP.B     wVisible(A3),D3                   ; already shown, or already hidden
        BEQ.S     SHOWHIDE_SKIP
        BSR.S     GetSetWPort
        MOVE.L    A3,-(SP)
        _SaveOld
        MOVE.B    D3,wVisible(A3)                   ; wVisible
        BSR.W     MOVEWINDOW_EMPTY
        MOVE.L    A3,-(SP)
        ST.B      -(SP)
        _DrawNew
        BSR.S     RestorePort
SHOWHIDE_SKIP:
        MOVEM.L   (SP)+,D3-D4/A1/A3
        BRA.S     DRAWNEW_EXIT
;---------------------------------------------------------------------------------------------------
; GetSetWPort                                                                               $00BB8A
;
; WMgrPort becomes the current port. thePort is written directly.
;
; In:    A5.L  the QuickDraw globals
; Out:   D4.L  the port that was current, for RestorePort
; Uses:  A0
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
GetSetWPort:
        MOVEA.L   (A5),A0
        MOVE.L    (A0),D4                           ; thePort is the first QuickDraw global
        MOVE.L    WMgrPort,(A0)                     ; WMgrPort, without the trap
        RTS
;---------------------------------------------------------------------------------------------------
; RestorePort                                                                               $00BB94
;
; The port saved in D4 becomes current again.
;
; In:    D4.L  the port
; Out:   thePort
; Uses:  A0
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
RestorePort:
        MOVE.L    D4,-(SP)
        _SetPort
        RTS
;---------------------------------------------------------------------------------------------------
; GetWMgrPort                                                                               $00BB9A
;
; PROCEDURE GetWMgrPort (VAR wPort: GrafPtr). Returns the Window Manager
; port, which covers the screen.
;
; In:    4(SP).L  where the pointer goes
; Out:   that pointer. The argument is removed
; Uses:  A0, A1
; Doc:   Inside Macintosh Vol I, The Window Manager, GetWMgrPort
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
GetWMgrPort:
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0
        MOVE.L    WMgrPort,(A0)
        JMP       (A1)
;---------------------------------------------------------------------------------------------------
; CheckUpdate                                                                               $00BBA4
;
; FUNCTION CheckUpdate (VAR theEvent: EventRecord): BOOLEAN. Also entered
; as CheckUpDate. The event manager calls it when the queue has nothing
; the mask wants. The first visible window with a nonempty updateRgn
; wins. A windowPic is drawn here, and that window produces no event.
;
; In:    8(A6).L  the event record
; Out:   $C(A6).B  TRUE, in the high byte, when an update was stored.
;        The record receives the event code and the window. The argument
;        is removed
; Uses:  D0-D2, A0, A1, A3
; Doc:   Inside Macintosh Vol I, The Window Manager, CheckUpdate
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
CheckUpdate:
CheckUpDate:
        LINK.W    A6,#-8
        MOVE.L    A3,-(SP)
        CLR.W     $C(A6)                            ; FALSE, in the whole word
        SUBQ.W    #4,SP
        MOVE.L    SP,-(SP)
        _GetPort
        MOVE.L    WindowList,D0
        BEQ.S     CHECKUPDATE_EXIT
CHECKUPDATE_CONT:
        MOVEA.L   D0,A3
        TST.B     wVisible(A3)                      ; a hidden window
        BEQ.S     CHECKUPDATE_SKIP
        SUBQ.W    #2,SP
        MOVE.L    updateRgn(A3),-(SP)
        _EmptyRgn
        TST.B     (SP)+                             ; updateRgn empty
        BNE.S     CHECKUPDATE_SKIP
        TST.L     $94(A3)                           ; a picture fills the window: no event
        BEQ.S     CHECKUPDATE_NO
        MOVE.L    A3,-(SP)
        _SetPort
        SUBQ.W    #4,SP
        _NewRgn
        MOVE.L    (SP),-4(A6)
        _GetClip
        MOVE.L    clipRgn(A3),-(SP)                 ; clip to the whole port for the picture
        PEA       portRect(A3)
        _RectRgn
        MOVE.L    A3,-(SP)
        _BeginUpDate                                ; there is only one SaveVisRgn
        MOVEA.L   $94(A3),A0
        MOVE.L    A0,-(SP)
        MOVEA.L   (A0),A0
        PEA       picFrame(A0)                      ; the picture's own frame
        _DrawPicture
        MOVE.L    A3,-(SP)
        _EndUpDate
        MOVE.L    -4(A6),-(SP)
        MOVE.L    (SP),-(SP)
        _SetClip
        _DisposRgn
CHECKUPDATE_SKIP:
        MOVE.L    nextWindow(A3),D0
        BNE.S     CHECKUPDATE_CONT
CHECKUPDATE_EXIT:
        _SetPort
        MOVEA.L   (SP)+,A3
        UNLK      A6
        MOVE.L    (SP)+,(SP)
        RTS
CHECKUPDATE_NO:
        MOVEA.L   8(A6),A0                          ; the event record
        MOVE.W    #6,(A0)+                          ; an update event
        MOVE.L    A3,(A0)                           ; the message is the window
        ADDQ.B    #1,$C(A6)                         ; TRUE, in the high byte
        BRA.S     CHECKUPDATE_EXIT
;---------------------------------------------------------------------------------------------------
; CHECKUPDATE_CONT_2                                                                        $00BC2C
;
; A GrafPort on the heap, opened and left current. NewWindow calls the
; middle of this with the size of a window record. A storage pointer
; from the caller joins at CHECKUPDATE_CONT_3.
;
; In:    D0.L  the size, at CHECKUPDATE_EMPTY
;        A0.L  the bytes, at CHECKUPDATE_CONT_3
; Out:   A3.L  the port
; Uses:  D0, A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
CHECKUPDATE_CONT_2:
        MOVEQ     #108,D0                           ; the size of a GrafPort
CHECKUPDATE_EMPTY:
        _NewPtr
CHECKUPDATE_CONT_3:
        MOVEA.L   A0,A3
        MOVE.L    A0,-(SP)
        _OpenPort
        RTS
;---------------------------------------------------------------------------------------------------
; InitWindows                                                                               $00BC38
;
; PROCEDURE InitWindows. Builds the Window Manager port, paints the black
; corners and the desktop, draws the empty menu bar, and clears the
; window list. A program calls it once, after InitGraf and InitFonts.
;
; The corners are two black bands, 12 pixels at the top and 12 at the
; bottom, with a round rectangle of radius 16 filled in DeskPattern.
; DELETEMENU_CONT_4 then sets the clip to the top 20 rows, erases them,
; and draws the line under the menu bar. GrayRgn is that round screen
; minus the menu bar.
;
; In:    A5.L  the QuickDraw globals
; Out:   WMgrPort, GrayRgn, DeskPattern, WindowList, SaveVisRgn,
;        GhostWindow, CurActivate, CurDeactive, SaveUpdate, PaintWhite
; Uses:  D0-D5, A0, A1, A3, A4
; Doc:   Inside Macintosh Vol I, The Window Manager, InitWindows
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
InitWindows:
        MOVEM.L   D3-D5/A3-A4,-(SP)
        MOVE.L    MinusOne,SaveUpdate               ; SaveUpdate and PaintWhite, both words
        SUBQ.W    #4,SP
        MOVE.W    #$0010,-(SP)                      ; 'PAT ' 16, the desktop
        _GetPattern
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A0),A0
        MOVE.L    (A0)+,DeskPattern                 ; DeskPattern, eight bytes
        MOVE.L    (A0),DeskPattern+4
        BSR.S     CHECKUPDATE_CONT_2
        MOVE.L    A3,WMgrPort
        PEA       portRect(A3)
        MOVE.L    (SP),-(SP)
        LEA       Scratch8,A4
        MOVEQ     #12,D5
        MOVEA.L   (SP),A0
        MOVE.L    (A0)+,(A4)+
        MOVE.L    (A0),(A4)
        MOVE.W    (A0),D3                           ; the top 12 rows, black
        MOVE.W    D5,(A4)
        PEA       Scratch8
        _PaintRect
        MOVE.W    D3,(A4)
        SUB.W     D5,D3
        SUBQ.W    #4,A4                             ; the bottom 12 rows, black
        MOVE.W    D3,(A4)
        MOVE.L    A4,-(SP)
        _PaintRect
        MOVE.L    #$100010,D3                       ; 16 by 16 corners
        MOVE.L    D3,-(SP)
        PEA       DeskPattern
        _FillRoundRect
        JSR       DELETEMENU_CONT_4(PC)             ; the empty menu bar
        BSR.W     PAINTBEHIND_EMPTY
        MOVE.L    (SP)+,D5
        MOVE.L    D5,GrayRgn                        ; GrayRgn starts as the round screen
        _HidePen
        _OpenRgn
        MOVE.L    D3,-(SP)
        _FrameRoundRect
        MOVE.L    D5,-(SP)
        _CloseRgn
        _ShowPen
        MOVE.L    D5,-(SP)                          ; the clip is the menu bar from that call
        MOVE.L    clipRgn(A3),-(SP)
        MOVE.L    D5,-(SP)
        _DiffRgn                                    ; GrayRgn loses the menu bar
        MOVE.L    D5,-(SP)
        _SetClip
        _ShowCursor
        CLR.L     WindowList                        ; no windows
        BSR.W     PAINTBEHIND_EMPTY
        MOVE.L    (SP)+,SaveVisRgn                  ; BeginUpdate keeps a visRgn here
        CLR.L     GhostWindow                       ; FrontWindow skips no window
        LEA       CurActivate,A0
        CLR.L     (A0)+                             ; CurActivate
        CLR.L     (A0)+                             ; CurDeactive
        MOVEM.L   (SP)+,D3-D5/A3-A4
        RTS
;---------------------------------------------------------------------------------------------------
; INITWINDOWS_EMPTY                                                                         $00BCDC
;
; NewWindow comes here when the caller supplies the storage. The high
; byte is stripped, then the port is opened in those bytes.
;
; In:    D0.L  the storage
; Out:   A3.L  the port, current
; Uses:  D0, A0, A1
;---------------------------------------------------------------------------------------------------
INITWINDOWS_EMPTY:
        AND.L     Lo3Bytes,D0                       ; the high byte of a pointer is not an address
        MOVEA.L   D0,A0
        BSR.W     CHECKUPDATE_CONT_3
        BRA.S     NEWWINDOW_CONT
;---------------------------------------------------------------------------------------------------
; NewWindow                                                                                 $00BCE8
;
; FUNCTION NewWindow (wStorage, boundsRect, title, visible, procID,
; behind, goAwayFlag, refCon): WindowPtr. Fills a window record, links
; it, and draws the frame. Storage of zero allocates the $9C-byte record.
; A behind value with bit 0 set, which is how -1 arrives, puts the window
; in front and activates it.
;
; In:    8(A6).L    refCon
;        $C(A6).B   goAwayFlag
;        $E(A6).L   behind. 0 is the back, a set bit 0 is the front
;        $12(A6).W  procID. The resource ID is that word divided by 16,
;                   and the low four bits are the variation
;        $14(A6).B  visible
;        $16(A6).L  title
;        $1A(A6).L  boundsRect, the content, global
;        $1E(A6).L  wStorage, or 0
; Out:   $22(A6).L  the window. $1A bytes of arguments are removed
; Uses:  D0-D5, A0-A4, and the WDEF
; Doc:   Inside Macintosh Vol I, The Window Manager, NewWindow
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
NewWindow:
        LINK.W    A6,#0
        MOVEM.L   D3-D5/A2-A4,-(SP)
        BSR.W     GetSetWPort
        MOVE.L    $1E(A6),D0
        BNE.S     INITWINDOWS_EMPTY
        MOVEQ     #0,D0
        MOVE.W    #$009C,D0                         ; a window record
        BSR.W     CHECKUPDATE_EMPTY
NEWWINDOW_CONT:
        MOVE.L    A3,$22(A6)                        ; the result
        MOVE.W    #1,txFont(A3)                     ; applFont
        MOVEA.L   $1A(A6),A2
        MOVE.L    (A2),-(SP)
        _MovePortTo                                 ; topLeft of the content, global
        SUBQ.W    #4,SP
        MOVE.L    botRight(A2),-(SP)                ; bottomRight minus topLeft is the size
        MOVE.L    (A2),-(SP)
        BSR.W     DeltaPoint
        _PortSize
        MOVE.L    WMgrPort,-(SP)
        _SetPort
        LEA       windowKind(A3),A2
        MOVE.W    #8,(A2)+                          ; userKind: a window of a program
        TST.B     $14(A6)
        SNE.B     (A2)+                             ; wVisible, $FF or 0
        CLR.B     (A2)+                             ; not highlighted
        TST.B     $C(A6)
        SNE.B     (A2)+                             ; wGoAway, $FF or 0
        CLR.B     (A2)+                             ; the spare byte
        MOVEQ     #2,D3                             ; structRgn, contRgn, updateRgn
NEWWINDOW_LOOP:
        BSR.W     PAINTBEHIND_EMPTY
        MOVE.L    (SP)+,(A2)+
        DBF       D3,NEWWINDOW_LOOP
        MOVE.W    $12(A6),D3
        LSR.W     #4,D3                             ; procID / 16 is the resource ID
NEWWINDOW_LOOP_CONT:
        SUBQ.W    #4,SP
        MOVE.L    #$57444546,-(SP)                  ; 'WDEF'
        MOVE.W    D3,-(SP)
        _GetResource
        MOVEQ     #0,D3
        MOVE.L    (SP)+,(A2)                        ; missing: try WDEF 0
        BEQ.S     NEWWINDOW_LOOP_CONT
        MOVEQ     #15,D3
        AND.W     $12(A6),D3
        MOVE.B    D3,(A2)                           ; the variation, in the high byte of the handle
        ADDQ.W    #4,A2
        CLR.L     (A2)+                             ; wDataHandle
        MOVE.L    $16(A6),D3
        CLR.L     -(SP)
        MOVE.L    D3,-(SP)
        _NewString
        MOVE.L    (SP)+,(A2)+                       ; a copy of the title
        CLR.W     -(SP)
        MOVE.L    D3,-(SP)
        _StringWidth
        MOVE.W    (SP)+,(A2)+                       ; wTitleWidth
        CLR.L     (A2)+                             ; no controls
        CLR.L     (A2)+                             ; no window behind it yet
        CLR.L     (A2)+                             ; no picture
        MOVE.L    8(A6),(A2)+                       ; wRefCon
        MOVEQ     #3,D0
        BSR.W     MOVEWINDOW_OK                     ; wNew
        BSR.W     MOVEWINDOW_EMPTY
        MOVE.L    $E(A6),D5
        BTST.B    #0,D5                             ; bit 0 set: the value -1, so in front
        BNE.S     NEWWINDOW_OK
        TST.L     WindowList
        BEQ.S     NEWWINDOW_OK
        MOVE.L    A3,-(SP)
        MOVE.L    D5,-(SP)
        BSR.W     INSERT_WINDOW
NEWWINDOW_EXIT:
        MOVE.L    A3,-(SP)
        MOVE.L    structRgn(A3),-(SP)               ; draw the frame
        _PaintOne
        MOVE.L    A3,-(SP)
        MOVE.L    structRgn(A3),-(SP)               ; visRgn from here back
        _CalcVBehind
        BSR.W     RestorePort
        MOVEM.L   (SP)+,D3-D5/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$001A,SP
        JMP       (A0)
NEWWINDOW_OK:
        TST.B     wVisible(A3)                      ; hidden: no activate event
        BEQ.S     NEWWINDOW_NO
        SUBQ.W    #4,SP
        _FrontWindow
        MOVE.L    (SP)+,D0
        BEQ.S     NEWWINDOW_SKIP
        BSR.S     CLOSEWINDOW_CONT                  ; deactivate the window that was in front
NEWWINDOW_SKIP:
        ST.B      wHilited(A3)                      ; highlighted
        MOVE.L    A3,CurActivate                    ; the activate event
NEWWINDOW_NO:
        MOVE.L    WindowList,nextWindow(A3)         ; in front of the list
        MOVE.L    A3,WindowList
        BRA.S     NEWWINDOW_EXIT
;---------------------------------------------------------------------------------------------------
; CloseWindow                                                                               $00BDF8
;
; PROCEDURE CloseWindow (theWindow: WindowPtr). Hides the window, unlinks
; it, and frees the title, the three regions, the picture and the port.
; The record itself stays. Closing the front window posts a deactivate
; and activates the next one.
;
; In:    4(SP).L  the window
; Out:   the list and the screen. The argument is removed
; Uses:  D0-D4, A0-A3, and the WDEF
; Doc:   Inside Macintosh Vol I, The Window Manager, CloseWindow
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
CloseWindow:
        MOVEM.L   D3-D4/A3,-(SP)
        MOVEA.L   $10(SP),A3
        BSR.W     GetSetWPort
        SUBQ.W    #4,SP
        _FrontWindow
        MOVE.L    A3,-(SP)
        _KillControls                               ; wDispose
        MOVEQ     #4,D0
        BSR.W     MOVEWINDOW_OK
        MOVE.L    A3,-(SP)
        CLR.W     -(SP)
        _ShowHide                                   ; hide it, which repairs the screen
        MOVE.L    A3,-(SP)
        BSR.W     DeleteWindow
        MOVEA.L   wTitleHandle(A3),A0               ; the title
        _DisposHandle
        MOVE.L    structRgn(A3),-(SP)
        _DisposRgn
        MOVE.L    contRgn(A3),-(SP)
        _DisposRgn
        MOVE.L    updateRgn(A3),-(SP)
        _DisposRgn
        MOVE.L    A3,-(SP)
        _ClosePort
        MOVE.L    $94(A3),D0                        ; a window picture
        BEQ.S     CLOSEWINDOW_SKIP
        MOVE.L    D0,-(SP)
        _KillPicture
CLOSEWINDOW_SKIP:
        CMPA.L    (SP)+,A3                          ; compare with the front window, saved above
        BNE.S     CLOSEWINDOW_SKIP_NO
        MOVE.W    windowKind(A3),CurDeKind          ; it was in front. Keep its kind
        SUBQ.W    #4,SP
        _FrontWindow
        BSR.W     SELECTWINDOW_CONT_NO              ; activate the window that is now in front
CLOSEWINDOW_SKIP_NO:
        BSR.W     RestorePort
CLOSEWINDOW_SKIP_NO_NORESTORE:
        MOVEM.L   (SP)+,D3-D4/A3
        MOVE.L    (SP)+,(SP)
        RTS
;---------------------------------------------------------------------------------------------------
; CLOSEWINDOW_CONT                                                                          $00BE62
;
; Takes the highlight off a window and, unless a deactivate is already
; waiting, stores it in CurDeactive. CurDeactive is positive while the
; event has not been delivered.
;
; In:    D0.L  the window
; Out:   CurDeactive, CurDeKind, and the highlight
; Uses:  D0, A0, and the WDEF
;---------------------------------------------------------------------------------------------------
CLOSEWINDOW_CONT:
        MOVE.L    D0,-(SP)
        MOVE.L    D0,-(SP)
        CLR.W     -(SP)                             ; take the highlight off the old front window
        _HiliteWindow
        MOVE.L    (SP)+,D0
        TST.L     CurDeactive                       ; positive: a deactivate event is still waiting
        BGT.S     CLOSEWINDOW_CONT_SKIP
        MOVEA.L   D0,A0
        MOVE.W    windowKind(A0),CurDeKind          ; the kind of the window that went behind
        MOVE.L    D0,CurDeactive                    ; the deactivate event
CLOSEWINDOW_CONT_SKIP:
        RTS
;---------------------------------------------------------------------------------------------------
; DisposWindow                                                                              $00BE80
;
; PROCEDURE DisposeWindow (theWindow: WindowPtr). CloseWindow, then the
; record, which NewWindow allocated.
;
; In:    4(SP).L  the window
; Out:   the record is freed. The argument is removed
; Uses:  D0-D4, A0-A3
; Doc:   Inside Macintosh Vol I, The Window Manager, DisposeWindow
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
DisposWindow:
        MOVE.L    4(SP),-(SP)
        BSR.W     CloseWindow
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0
        _DisposPtr                                  ; the storage NewWindow allocated
        JMP       (A1)
;---------------------------------------------------------------------------------------------------
; ShowWindow                                                                                $00BE90
;
; PROCEDURE ShowWindow (theWindow: WindowPtr). A window that would be the
; front visible window is selected, which shows it and activates it.
; One that stays behind another visible window is only shown.
;
; In:    4(SP).L  the window
; Out:   the screen and, when it comes front, the activate state.
;        The argument is removed
; Uses:  D0-D4, A0-A3. The return address is held in A1
; Doc:   Inside Macintosh Vol I, The Window Manager, ShowWindow
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
ShowWindow:
        MOVEA.L   WindowList,A0
SHOWWINDOW_NO:
        TST.B     wVisible(A0)                      ; a visible window is already in front
        BNE.S     SHOWWINDOW_FOUND
        CMPA.L    4(SP),A0                          ; this is the first visible place in the list
        BEQ.S     SHOWWINDOW_OK
        MOVEA.L   nextWindow(A0),A0
        MOVE.L    A0,D0
        BNE.S     SHOWWINDOW_NO
SHOWWINDOW_FOUND:
        MOVEA.L   (SP)+,A1
        ST.B      -(SP)                             ; the return address stays in A1 across ShowHide
        _ShowHide                                   ; show it
        JMP       (A1)
SHOWWINDOW_OK:
        MOVE.L    A0,-(SP)
        _SelectWindow                               ; it becomes the front window
        BRA.S     SHOWWINDOW_FOUND
;---------------------------------------------------------------------------------------------------
; HideWindow                                                                                $00BEB6
;
; PROCEDURE HideWindow (theWindow: WindowPtr). Hides the window. If it
; was in front, the next front window is selected.
;
; In:    4(SP).L  the window
; Out:   the screen and the activate state. The argument is removed
; Uses:  D0-D4, A0-A3
; Doc:   Inside Macintosh Vol I, The Window Manager, HideWindow
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
HideWindow:
        SUBQ.W    #4,SP
        _FrontWindow
        MOVE.L    8(SP),-(SP)
        CLR.W     -(SP)
        _ShowHide                                   ; hide it
        MOVE.L    (SP)+,D0
        CMP.L     4(SP),D0
        BNE.S     HIDEWINDOW_DONE                   ; it was not the front window
        BSR.S     CLOSEWINDOW_CONT                  ; deactivate it
        SUBQ.W    #4,SP
        _FrontWindow
        MOVE.L    (SP),CurActivate                  ; the new front window, or none
        BEQ.S     HIDEWINDOW_EMPTY
        _SelectWindow                               ; select it, which also shows it
HIDEWINDOW_DONE:
        MOVE.L    (SP)+,(SP)
        RTS
HIDEWINDOW_EMPTY:
        ADDQ.W    #4,SP
        BRA.S     HIDEWINDOW_DONE
;---------------------------------------------------------------------------------------------------
; GetWRefCon                                                                                $00BEE0
;
; FUNCTION GetWRefCon (theWindow: WindowPtr): LONGINT. The same tail
; reads windowPic when D1 is $94.
;
; In:    4(SP).L  the window, under a 4-byte result
; Out:   (SP).L  wRefCon
; Uses:  D1, A0, A1
; Doc:   Inside Macintosh Vol I, The Window Manager, GetWRefCon
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
GetWRefCon:
        MOVE.W    #$0098,D1                         ; wRefCon
GETWREFCON_TAIL:
        MOVEA.L   (SP)+,A0
        MOVEA.L   (SP)+,A1
        MOVE.L    0(A1,D1.W),(SP)                   ; the long result replaces the argument
        JMP       (A0)
;---------------------------------------------------------------------------------------------------
; SetWRefCon                                                                                $00BEEE
;
; PROCEDURE SetWRefCon (theWindow: WindowPtr; data: LONGINT). The same
; tail writes windowPic when D1 is $94.
;
; In:    6(SP).L  the window
;        4(SP).L  the long
; Out:   wRefCon. Both arguments are removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, The Window Manager, SetWRefCon
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
SetWRefCon:
        MOVE.W    #$0098,D1                         ; wRefCon
SETWREFCON_TAIL:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D0
        MOVEA.L   (SP)+,A1
        MOVE.L    D0,0(A1,D1.W)
        JMP       (A0)
;---------------------------------------------------------------------------------------------------
; SetWindowPic                                                                              $00BEFE
;
; PROCEDURE SetWindowPic (theWindow: WindowPtr; pic: PicHandle). CheckUpdate
; draws this picture in place of an update event.
;
; In:    6(SP).L  the window
;        4(SP).L  the picture, or 0
; Out:   windowPic. Both arguments are removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, The Window Manager, SetWindowPic
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
SetWindowPic:
        MOVE.W    #$0094,D1                         ; windowPic
        BRA.S     SETWREFCON_TAIL
;---------------------------------------------------------------------------------------------------
; GetWindowPic                                                                              $00BF04
;
; FUNCTION GetWindowPic (theWindow: WindowPtr): PicHandle.
;
; In:    4(SP).L  the window, under a 4-byte result
; Out:   (SP).L  windowPic
; Uses:  D1, A0, A1
; Doc:   Inside Macintosh Vol I, The Window Manager, GetWindowPic
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
GetWindowPic:
        MOVE.W    #$0094,D1                         ; windowPic
        BRA.S     GETWREFCON_TAIL
;---------------------------------------------------------------------------------------------------
; GetWTitle                                                                                 $00BF0A
;
; PROCEDURE GetWTitle (theWindow: WindowPtr; title: Str255). Copies the
; Pascal title, length byte included.
;
; In:    8(SP).L  the window
;        4(SP).L  where the string goes
; Out:   the string. Both arguments are removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, The Window Manager, GetWTitle
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
GetWTitle:
        MOVEM.L   (SP)+,D1/A0-A1
        MOVEA.L   wTitleHandle(A1),A1               ; the title
        MOVEA.L   (A1),A1
        MOVEQ     #0,D0
        MOVE.B    (A1),D0                           ; the length byte
GETWTITLE_LOOP:
        MOVE.B    (A1)+,(A0)+                       ; one extra pass copies the length byte
        DBF       D0,GETWTITLE_LOOP
        MOVEA.L   D1,A0
        JMP       (A0)
;---------------------------------------------------------------------------------------------------
; SetWTitle                                                                                 $00BF22
;
; PROCEDURE SetWTitle (theWindow: WindowPtr; title: Str255). Replaces the
; title, measures it, and repaints the old frame together with the new one.
;
; In:    8(SP).L  the window
;        4(SP).L  the new title
; Out:   the title handle, wTitleWidth, and the frame. Both arguments
;        are removed
; Uses:  D0-D5, A0-A3, and the WDEF
; Doc:   Inside Macintosh Vol I, The Window Manager, SetWTitle
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
SetWTitle:
        MOVEM.L   D3-D5/A2-A3,-(SP)
        MOVE.L    $18(SP),D5
        MOVEA.L   $1C(SP),A3
        BSR.W     GetSetWPort
        MOVEA.L   structRgn(A3),A0                  ; a copy of the frame, before the title changes
        _HandToHand
        MOVE.L    A0,D3
        MOVE.L    wTitleHandle(A3),-(SP)
        MOVE.L    D5,-(SP)
        _SetString
        SUBQ.W    #2,SP
        MOVE.L    D5,-(SP)
        _StringWidth
        MOVE.W    (SP)+,wTitleWidth(A3)             ; the new width
        BSR.W     MOVEWINDOW_EMPTY
        MOVE.L    structRgn(A3),-(SP)
        MOVE.L    D3,-(SP)
        MOVE.L    D3,-(SP)                          ; the old frame and the new frame
        _UnionRgn
        MOVE.L    D3,-(SP)
        MOVE.L    contRgn(A3),-(SP)
        MOVE.L    D3,-(SP)
        _DiffRgn                                    ; without the content, so only the frame
        MOVE.L    A3,-(SP)
        MOVE.L    D3,-(SP)
        _PaintBehind
        MOVE.L    A3,-(SP)
        MOVE.L    D3,-(SP)
        _CalcVBehind
        MOVE.L    D3,-(SP)
        _DisposRgn
        BSR.W     RestorePort
        MOVEM.L   (SP)+,D3-D5/A2-A3
SETWTITLE_EXIT_TRAMP:
        BRA.W     STRIP_2PARAMS_RTS
;---------------------------------------------------------------------------------------------------
; DeltaPoint                                                                                $00BF80
;
; Subtracts the point nearer the top of the stack from the point under it.
; The caller leaves 4 bytes under the two points, and the difference
; replaces them. NewWindow uses it for the size of a rectangle. MoveWindow
; and GrowWindow use it for a movement.
;
; In:    8(SP).L  the point that is subtracted from
;        4(SP).L  the point that is subtracted
;        $C(SP).L the slot for the result, under those points
; Out:   the difference, as a point. The two points are removed
; Uses:  D0, A0
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
DeltaPoint:
        MOVE.W    8(SP),D0
        SUB.W     4(SP),D0                          ; vertical: second point minus first
        MOVE.W    D0,$C(SP)
        MOVE.W    $A(SP),D0
        SUB.W     6(SP),D0                          ; horizontal
        MOVE.W    D0,$E(SP)
        BRA.S     SETWTITLE_EXIT_TRAMP
;---------------------------------------------------------------------------------------------------
; MoveWindow                                                                                $00BF9A
;
; PROCEDURE MoveWindow (theWindow: WindowPtr; h, v: INTEGER; front:
; BOOLEAN). Moves the content's top-left to the global point. CopyBits
; shifts the pixels that stay on the screen. The uncovered strip is
; painted behind this window, and the part CopyBits did not fill is
; painted as this window. A true front flag selects the window without
; a second paint of the frame.
;
; In:    $A(SP).L  the window, before the saved registers
;        8(SP).W   h
;        6(SP).W   v
;        4(SP).B   nonzero: bring it to the front
; Out:   the window and the screen. 10 bytes are removed
; Uses:  D0-D6, A0-A4, and the WDEF
; Doc:   Inside Macintosh Vol I, The Window Manager, MoveWindow
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
MoveWindow:
        MOVEM.L   D3-D6/A3-A4,-(SP)
        BSR.W     GetSetWPort
        MOVEA.L   $22(SP),A3
        BSR.W     HILITEWINDOW_CONT_3               ; clip starts as the whole desktop
        BSR.W     PAINTBEHIND_EMPTY
        MOVE.L    (SP)+,D5
        MOVEA.L   structRgn(A3),A4                  ; structRgn
        MOVE.L    A4,-(SP)
        MOVEA.L   WMgrPort,A0
        MOVE.L    clipRgn(A0),-(SP)
        MOVE.L    D5,-(SP)
        _SectRgn                                    ; the part of the frame the port can draw
        MOVEA.L   A4,A0
        _HandToHand                                 ; the frame, before it moves
        MOVE.L    A0,D6
        MOVE.L    A4,-(SP)
        SUBQ.W    #4,SP
        MOVE.L    $26(SP),-(SP)                     ; the caller's global point, v then h
        SUBQ.W    #4,SP
        MOVE.L    portRect(A3),-(SP)                ; local topLeft of the content, and the origin
        MOVE.L    portBits+bounds(A3),-(SP)
        BSR.S     DeltaPoint                        ; the first difference is the content's global topLeft
        BSR.S     DeltaPoint                        ; that, minus the caller's point, is the move
        MOVE.L    (SP),D3
        _OfsetRgn                                   ; structRgn
        MOVE.L    contRgn(A3),-(SP)
        MOVE.L    D3,-(SP)
        _OfsetRgn                                   ; contRgn
        MOVE.L    updateRgn(A3),-(SP)
        MOVE.L    D3,-(SP)
        _OfsetRgn                                   ; updateRgn
        MOVE.L    D5,-(SP)
        MOVE.L    D3,-(SP)
        _OfsetRgn                                   ; the part that was visible moves with it
        PEA       portBits+bounds(A3)               ; the bitmap origin moves by the same point
        MOVE.L    D3,-(SP)
        BSR.W     BRINGTOFRONT_CONT_2               ; the point was negated for the global conversion
        _OffsetRect
        TST.B     $1C(SP)                           ; the front flag, in the high byte
        BEQ.S     MOVEWINDOW_SKIP
        MOVE.L    GrayRgn,-(SP)                     ; the moved pixels may cover every window
        _SetClip
MOVEWINDOW_SKIP:
        MOVEA.L   WMgrPort,A0
        PEA       portBits(A0)                      ; source and destination are both the screen
        MOVE.L    (SP),-(SP)
        MOVEA.L   D6,A0
        MOVEA.L   (A0),A0
        PEA       rgnBBox(A0)                       ; the old frame
        MOVEA.L   (A4),A0
        PEA       rgnBBox(A0)                       ; the new frame
        CLR.W     -(SP)
        MOVE.L    D5,-(SP)
        _CopyBits                                   ; srcCopy, through the moved visible part
        MOVE.L    A4,-(SP)
        MOVE.L    D5,-(SP)
        MOVE.L    D5,-(SP)
        _DiffRgn                                    ; the new frame without the copied pixels
        MOVE.L    nextWindow(A3),-(SP)              ; what the move uncovered
        MOVE.L    D6,-(SP)
        _PaintBehind
        TST.B     $1C(SP)
        BEQ.S     MOVEWINDOW_SKIP_2
        MOVE.L    A3,-(SP)
        ST.B      DragFlag                          ; BringToFront must not paint: PaintOne follows
        BSR.W     SELECTWINDOW_CONT
MOVEWINDOW_SKIP_2:
        MOVE.L    A3,-(SP)
        MOVE.L    D5,-(SP)
        _PaintOne                                   ; the part CopyBits did not fill
        MOVE.L    D6,-(SP)
        MOVE.L    A4,-(SP)
        MOVE.L    D6,-(SP)
        _UnionRgn                                   ; the old frame and the new frame
        MOVE.L    A3,-(SP)
        MOVE.L    D6,-(SP)
        _CalcVBehind                                ; visRgn from here back
        MOVE.L    D5,-(SP)
        _DisposRgn
        MOVE.L    D6,-(SP)
        _DisposRgn
        BSR.W     RestorePort
        MOVEM.L   (SP)+,D3-D6/A3-A4
        BRA.W     SIZEWINDOW_EXIT
;---------------------------------------------------------------------------------------------------
; MOVEWINDOW_OK                                                                             $00C076
;
; Calls the window definition. D0 is the message and D3 is its long
; parameter. The messages used in this file are 0 draw, 1 hit-test,
; 2 calculate regions, 3 initialize, 4 dispose, 5 grow outline, and
; 6 grow icon. The variation is the high byte of the handle. A purged
; definition is loaded, and the handle is locked for the call.
;
; In:    A3.L  the window
;        D0.W  the message
;        D3.L  the parameter
; Out:   D0.L  the definition's result
; Uses:  D0-D2, A0, A1, and the definition
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
MOVEWINDOW_OK:
        CLR.L     -(SP)
        MOVEQ     #0,D1
        MOVE.B    windowDef(A3),D1                  ; the variation
        MOVE.W    D1,-(SP)
        MOVE.L    A3,-(SP)                          ; room for the result
        MOVE.W    D0,-(SP)
        MOVE.L    D3,-(SP)
        MOVEA.L   windowDef(A3),A0
        MOVE.L    (A0),D0
        BNE.S     MOVEWINDOW_CONT
        MOVE.L    A0,-(SP)                          ; the stack copy must not carry the variation
        CLR.B     (SP)
        _LoadResource
        MOVE.L    (A0),D0
MOVEWINDOW_CONT:
        BSET.B    #7,(A0)                           ; lock the definition
        MOVEA.L   D0,A0
        JSR       (A0)
        MOVE.L    (SP)+,D0
        MOVEA.L   windowDef(A3),A0
        BCLR.B    #7,(A0)                           ; unlock it
        RTS
;---------------------------------------------------------------------------------------------------
; MOVEWINDOW_CONT_2                                                                         $00C0AA
;
; Draws the whole frame. The message is draw and the parameter is 0.
;
; In:    A3.L  the window
;        WMgrPort current, clipped to the part that may change
; Out:   the frame. D3 is preserved
; Uses:  D0-D2, A0, A1
;---------------------------------------------------------------------------------------------------
MOVEWINDOW_CONT_2:
        MOVE.L    D3,-(SP)                          ; wDraw, parameter 0
        MOVEQ     #0,D3
        MOVEQ     #0,D0
        BSR.S     MOVEWINDOW_OK
        MOVE.L    (SP)+,D3
        RTS
;---------------------------------------------------------------------------------------------------
; MOVEWINDOW_EMPTY                                                                          $00C0B6
;
; Calculates structRgn and contRgn when the window is visible. A hidden
; window gets three empty regions, including visRgn.
;
; In:    A3.L  the window
; Out:   the regions
; Uses:  D0-D2, A0, A1, and the definition
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
MOVEWINDOW_EMPTY:
        MOVEQ     #2,D0                             ; wCalcRgns
        TST.B     wVisible(A3)
        BNE.S     MOVEWINDOW_OK                     ; hidden: the three regions are empty
        MOVE.L    structRgn(A3),-(SP)               ; structRgn
        _SetEmptyRgn
        MOVE.L    contRgn(A3),-(SP)                 ; contRgn
        _SetEmptyRgn
        MOVE.L    visRgn(A3),-(SP)                  ; visRgn
        _SetEmptyRgn
        RTS
;---------------------------------------------------------------------------------------------------
; HiliteWindow                                                                              $00C0D2
;
; PROCEDURE HiliteWindow (theWindow: WindowPtr; fHilite: BOOLEAN). Sets
; wHilited and redraws the frame. The flag is compared in its high byte.
; No activate event is posted.
;
; In:    6(SP).L  the window
;        4(SP).B  nonzero highlights it
; Out:   wHilited and the frame. 6 bytes are removed
; Uses:  D0-D4, A0-A4, and the WDEF
; Doc:   Inside Macintosh Vol I, The Window Manager, HiliteWindow
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
HiliteWindow:
        MOVEM.L   D3-D4/A3-A4,-(SP)
        MOVEA.L   $16(SP),A3
        MOVE.B    $14(SP),D3
        BSR.W     GetSetWPort
        MOVE.B    wHilited(A3),D0                   ; the flag, in the high byte
        EOR.W     D3,D0
        LSR.W     #1,D0                             ; bit 0 of the high byte differs
        BCC.S     HILITEWINDOW_SKIP
        MOVE.B    D3,wHilited(A3)                   ; wHilited
        BSR.S     HILITEWINDOW_CONT
        BSR.S     MOVEWINDOW_CONT_2                 ; draw the frame in the new state
HILITEWINDOW_SKIP:
        BSR.W     RestorePort
        MOVEM.L   (SP)+,D3-D4/A3-A4
        BRA.W     DRAWNEW_EXIT
;---------------------------------------------------------------------------------------------------
; HILITEWINDOW_CONT                                                                         $00C100
;
; Clips WMgrPort to structRgn, then removes the windows in front.
; HILITEWINDOW_CONT_3 starts from GrayRgn instead of the frame, so a drag
; outline can cross the desktop.
;
; In:    A3.L  the window
;        WMgrPort current
; Out:   its clipRgn
; Uses:  D0-D2, D4, A0-A2
;---------------------------------------------------------------------------------------------------
HILITEWINDOW_CONT:
        MOVE.L    structRgn(A3),-(SP)               ; clip to the frame
HILITEWINDOW_CONT_2:
        _SetClip
        MOVE.L    A3,-(SP)
        _ClipAbove                                  ; then remove every window in front
        RTS
HILITEWINDOW_CONT_3:
        MOVE.L    GrayRgn,-(SP)                     ; clip to the desktop, windows included
        BRA.S     HILITEWINDOW_CONT_2
;---------------------------------------------------------------------------------------------------
; SizeWindow                                                                                $00C112
;
; PROCEDURE SizeWindow (theWindow: WindowPtr; w, h: INTEGER; fUpdate:
; BOOLEAN). The top-left stays. Width and height of zero return without
; writing the rectangle. A visible window is saved, recalculated, drawn,
; and passed to DrawNew with the update flag.
;
; In:    $A(SP).L  the window, before the saved registers
;        8(SP).W   the width
;        6(SP).W   the height
;        4(SP).B   nonzero: the new content joins updateRgn
; Out:   portRect and the screen. 10 bytes are removed
; Uses:  D0-D4, A0-A4, and the WDEF
; Doc:   Inside Macintosh Vol I, The Window Manager, SizeWindow
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
SizeWindow:
        MOVEM.L   D3-D4/A3-A4,-(SP)
        MOVE.L    $16(SP),D3                        ; width and height are both 0
        BEQ.S     SIZEWINDOW_DONE
        MOVEA.L   $1A(SP),A3
        MOVE.W    $16(SP),D4
        LEA       portRect(A3),A4                   ; portRect
        ADD.W     (A4)+,D4                          ; bottom = top + height
        ADD.W     (A4)+,D3                          ; right = left + width
        MOVE.W    D4,(A4)+
        MOVE.W    D3,(A4)+
        TST.B     wVisible(A3)
        BEQ.S     SIZEWINDOW_DONE
        BSR.W     GetSetWPort
        MOVE.L    A3,-(SP)
        _SaveOld
        BSR.W     MOVEWINDOW_EMPTY                  ; new structRgn and contRgn
        BSR.S     HILITEWINDOW_CONT                 ; clip to the frame
        BSR.W     MOVEWINDOW_CONT_2                 ; draw it
        MOVE.L    A3,-(SP)
        MOVE.W    $18(SP),-(SP)                     ; the update flag. Pushing the window moved it here
        _DrawNew
        BSR.W     RestorePort
SIZEWINDOW_DONE:
        MOVEM.L   (SP)+,D3-D4/A3-A4
;---------------------------------------------------------------------------------------------------
; SIZEWINDOW_EXIT                                                                           $00C158
;
; The shared return for 10 bytes of arguments. MoveWindow returns here.
;
; In:    the return address, then 10 bytes
; Out:   those bytes are gone
; Uses:  A0
;---------------------------------------------------------------------------------------------------
SIZEWINDOW_EXIT:
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000A,SP
        JMP       (A0)
;---------------------------------------------------------------------------------------------------
; TrackGoAway                                                                               $00C160
;
; FUNCTION TrackGoAway (theWindow: WindowPtr; thePt: Point): BOOLEAN.
; Follows the mouse while the button is down. Each time the hit-test
; enters or leaves the close box, the box is drawn with parameter 4.
; The definition inverts it, so the same call turns the mark off. The
; result is true when the button comes up inside the box, and the box
; is drawn once more so the mark does not stay.
;
; In:    $C(A6).L  the window
;        8(A6).L   the start point, local to the window
; Out:   $10(A6).B  the boolean, in the high byte. 8 bytes are removed
; Uses:  D0-D5, A0-A3, and the WDEF
; Doc:   Inside Macintosh Vol I, The Window Manager, TrackGoAway
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
TrackGoAway:
        LINK.W    A6,#-4
        MOVEM.L   D3-D5/A3,-(SP)
        BSR.W     GetSetWPort
        LEA       8(A6),A0
        MOVE.L    (A0)+,-4(A6)                      ; the start point
        MOVEA.L   (A0)+,A3                          ; the window
        CLR.W     (A0)                              ; FALSE until the button comes up inside the box
        MOVEQ     #0,D5
        BSR.S     HILITEWINDOW_CONT
TRACKGOAWAY_OK:
        MOVEQ     #1,D0
        MOVE.L    -4(A6),D3
        BSR.W     MOVEWINDOW_OK                     ; wHit, at that point
        CMPI.W    #4,D0                             ; 4 is the close box
        BEQ.S     TRACKGOAWAY_OK_2
        MOVEQ     #0,D0
TRACKGOAWAY_OK_2:
        CMP.W     D0,D5
        BEQ.S     TRACKGOAWAY_SKIP
        MOVE.W    D0,D5                             ; the part changed: draw the close box again
        BSR.S     TRACKGOAWAY_CONT
TRACKGOAWAY_SKIP:
        PEA       -4(A6)
        _GetMouse
        BSR.W     DRAGTHERGN_CONT_3
        CLR.W     -(SP)
        _WaitMouseUp
        TST.B     (SP)+
        BNE.S     TRACKGOAWAY_OK
        TST.W     D5
        BEQ.S     TRACKGOAWAY_NO
        ADDQ.B    #1,$10(A6)                        ; TRUE, in the high byte
        BSR.S     TRACKGOAWAY_CONT                  ; draw the close box once more, so it is not left inverted
TRACKGOAWAY_NO:
        BSR.W     RestorePort
        MOVEM.L   (SP)+,D3-D5/A3
        UNLK      A6
        BRA.W     STRIP_2PARAMS_RTS
TRACKGOAWAY_CONT:
        MOVEQ     #0,D0
        MOVEQ     #4,D3                             ; wDraw, parameter 4: the close box
        BSR.W     MOVEWINDOW_OK
        RTS
;---------------------------------------------------------------------------------------------------
; SelectWindow                                                                              $00C1CA
;
; PROCEDURE SelectWindow (theWindow: WindowPtr). Brings the window to the
; front, deactivates the one that was in front, and highlights the new
; one. CurActivate receives it. DragFlag is cleared, so the frame is
; painted. MoveWindow enters at SELECTWINDOW_CONT with DragFlag set.
;
; In:    4(SP).L  the window
; Out:   the order, the highlight, and the two activate globals.
;        The argument is removed
; Uses:  D0-D6, A0-A4, and the WDEF
; Doc:   Inside Macintosh Vol I, The Window Manager, SelectWindow
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
SelectWindow:
        CLR.B     DragFlag                          ; this entry paints. MoveWindow uses the one below
SELECTWINDOW_CONT:
        SUBQ.W    #4,SP
        _FrontWindow
        MOVE.L    8(SP),-(SP)
        BSR.S     BRINGTOFRONT_CONT
        MOVE.L    (SP)+,D0                          ; the old front window
        BEQ.S     SELECTWINDOW_CONT_NO
        CMP.L     4(SP),D0
        BEQ.S     SELECTWINDOW_OK                   ; there was none
        BSR.W     CLOSEWINDOW_CONT                  ; already in front: highlight it
SELECTWINDOW_CONT_NO:
        MOVE.L    4(SP),D0
        BEQ.S     SELECTWINDOW_OK_CONT
        MOVE.L    D0,CurActivate                    ; the activate event
SELECTWINDOW_OK:
        MOVE.L    D0,-(SP)
        ST.B      -(SP)                             ; highlight it
        _HiliteWindow
SELECTWINDOW_OK_CONT:
        MOVE.L    (SP)+,(SP)
        RTS
;---------------------------------------------------------------------------------------------------
; BringToFront                                                                              $00C1FA
;
; PROCEDURE BringToFront (theWindow: WindowPtr). Moves the window to the
; front of the list and repaints the part of its frame that windows in
; front had covered. The highlight and the activate globals stay as they
; were. DragFlag set skips that paint.
;
; In:    4(SP).L  the window
;        DragFlag.B  nonzero: do not paint the frame
; Out:   the list, visRgn of this window, and the frame. The argument
;        is removed
; Uses:  D0-D6, A0-A4, and the WDEF
; Doc:   Inside Macintosh Vol I, The Window Manager, BringToFront
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
BringToFront:
        CLR.B     DragFlag                          ; this entry paints the frame
BRINGTOFRONT_CONT:
        MOVEM.L   D3-D6/A2-A4,-(SP)
        MOVEA.L   $20(SP),A3
        BSR.W     GetSetWPort
        LEA       WindowList,A2                     ; A2 addresses WindowList as if it were a window
        CMPA.L    (A2),A3
        BEQ.W     BRINGTOFRONT_DONE_CONT            ; already in front
        BSR.W     PAINTBEHIND_EMPTY
        MOVE.L    (SP)+,D3
        MOVEA.L   (A2),A4
BRINGTOFRONT_NO:
        CMPA.L    A3,A4
        BEQ.S     BRINGTOFRONT_DONE
        TST.B     wVisible(A4)                      ; a hidden window in front adds nothing
        BEQ.S     BRINGTOFRONT_NO_SKIP
        MOVE.L    portBits+bounds(A4),D6            ; the bitmap origin
        MOVE.L    visRgn(A4),D5                     ; visRgn, local
        MOVE.L    D5,-(SP)
        MOVE.L    D6,-(SP)
        BSR.S     BRINGTOFRONT_CONT_2               ; negate the origin, so the region becomes global
        _OfsetRgn
        MOVE.L    D5,-(SP)
        MOVE.L    structRgn(A3),-(SP)               ; take out the window that is moving forward
        MOVE.L    D5,-(SP)
        _DiffRgn
        MOVE.L    D5,-(SP)
        MOVE.L    D6,-(SP)
        _OfsetRgn                                   ; back to local
        MOVE.L    structRgn(A4),-(SP)               ; its frame joins the area to repair
        MOVE.L    D3,-(SP)
        MOVE.L    D3,-(SP)
        _UnionRgn
BRINGTOFRONT_NO_SKIP:
        MOVEA.L   nextWindow(A4),A4
        MOVE.L    A4,D0
        BNE.S     BRINGTOFRONT_NO
BRINGTOFRONT_DONE:
        MOVE.L    A3,-(SP)
        BSR.W     DeleteWindow
        MOVE.L    (A2),nextWindow(A3)               ; the chosen window is now first
        MOVE.L    A3,(A2)
        TST.B     DragFlag                          ; set: MoveWindow paints the frame itself
        BNE.S     BRINGTOFRONT_DONE_SKIP
        MOVE.L    structRgn(A3),-(SP)               ; the part of this frame the windows in front covered
        MOVE.L    D3,-(SP)
        MOVE.L    D3,-(SP)
        _SectRgn
        MOVE.L    A3,-(SP)
        MOVE.L    D3,-(SP)
        _PaintOne
BRINGTOFRONT_DONE_SKIP:
        MOVE.L    A3,-(SP)
        _CalcVis                                    ; only this visRgn. The ones behind keep theirs
        MOVE.L    D3,-(SP)
        _DisposRgn
BRINGTOFRONT_DONE_CONT:
        BSR.W     RestorePort
        MOVEM.L   (SP)+,D3-D6/A2-A4
        MOVE.L    (SP)+,(SP)
        RTS
;---------------------------------------------------------------------------------------------------
; BRINGTOFRONT_CONT_2                                                                       $00C28E
;
; Negates both words of the point on the stack. Added to a local region,
; the negated bitmap origin carries it into global coordinates.
;
; In:    4(SP).L  the point, under the return address
; Out:   the same point, negated
;---------------------------------------------------------------------------------------------------
BRINGTOFRONT_CONT_2:
        NEG.W     4(SP)                             ; both words of the point
        NEG.W     6(SP)
        RTS
;---------------------------------------------------------------------------------------------------
; SendBehind                                                                                $00C298
;
; PROCEDURE SendBehind (theWindow, behindWindow: WindowPtr). Unlinks the
; window and inserts it behind the other one. Zero puts it at the back.
; If it was in front, the next visible window is selected first. The
; repaint and the new visRgn start at the window that was immediately
; behind it.
;
; In:    8(SP).L  the window
;        4(SP).L  the window that should end up in front of it, or 0
; Out:   the list and the screen. Both arguments are removed
; Uses:  D0-D4, A0-A3, and the WDEF
; Doc:   Inside Macintosh Vol I, The Window Manager, SendBehind
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
SendBehind:
        MOVEM.L   D3-D4/A3,-(SP)
        MOVEA.L   $14(SP),A3
        BSR.W     GetSetWPort
        SUBQ.W    #4,SP
        _FrontWindow
        CMPA.L    (SP)+,A3                          ; this window is in front
        BNE.S     SENDBEHIND_NO_2
        MOVEA.L   A3,A0
SENDBEHIND_NO:
        MOVEA.L   nextWindow(A0),A0
        MOVE.L    A0,D0
        BEQ.S     SENDBEHIND_NO_2
        TST.B     wVisible(A0)
        BEQ.S     SENDBEHIND_NO                     ; the next visible window becomes the front one
        MOVE.L    A0,-(SP)
        _SelectWindow
SENDBEHIND_NO_2:
        MOVE.L    A3,-(SP)
        BSR.W     DeleteWindow                      ; unlink it. nextWindow still names the one that was behind
        MOVE.L    structRgn(A3),D3
        MOVE.L    nextWindow(A3),-(SP)              ; that window, twice: CalcVBehind, then PaintBehind
        MOVE.L    (SP),-(SP)
        MOVE.L    A3,-(SP)
        MOVE.L    $1C(SP),-(SP)
        BSR.W     INSERT_WINDOW                     ; insert behind the caller's window
        MOVE.L    D3,-(SP)
        _CalcVBehind
        MOVE.L    D3,-(SP)
        _PaintBehind
        BSR.W     RestorePort
        MOVEM.L   (SP)+,D3-D4/A3
        BRA.W     STRIP_2PARAMS_RTS
;---------------------------------------------------------------------------------------------------
; BeginUpdate                                                                               $00C2EE
;
; PROCEDURE BeginUpdate (theWindow: WindowPtr). Also entered as
; BeginUpDate. visRgn is converted to global, saved in SaveVisRgn,
; intersected with updateRgn, and converted back. updateRgn is emptied.
; One SaveVisRgn is shared by every window.
;
; In:    4(SP).L  the window
; Out:   visRgn, updateRgn, SaveVisRgn. The argument is removed
; Uses:  D0-D4, A0, A1, A3
; Doc:   Inside Macintosh Vol I, The Window Manager, BeginUpdate
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
BeginUpdate:
BeginUpDate:
        MOVEM.L   D3-D4/A3,-(SP)
        MOVEA.L   $10(SP),A3
        MOVE.L    portBits+bounds(A3),D3            ; the bitmap origin
        MOVE.L    visRgn(A3),D4                     ; visRgn
        MOVE.L    D4,-(SP)
        MOVE.L    D3,-(SP)                          ; to global
        BSR.S     BRINGTOFRONT_CONT_2
        _OfsetRgn
        MOVE.L    D4,-(SP)
        MOVE.L    SaveVisRgn,-(SP)                  ; SaveVisRgn keeps the whole visRgn
        _CopyRgn
        MOVE.L    D4,-(SP)
        MOVE.L    updateRgn(A3),-(SP)               ; visRgn becomes the part that must be drawn
        MOVE.L    D4,-(SP)
        _SectRgn
        MOVE.L    D4,-(SP)
        MOVE.L    D3,-(SP)                          ; back to local
        _OfsetRgn
        MOVE.L    updateRgn(A3),-(SP)               ; the update has been taken
        _SetEmptyRgn
        BRA.W     CLOSEWINDOW_SKIP_NO_NORESTORE
;---------------------------------------------------------------------------------------------------
; EndUpdate                                                                                 $00C328
;
; PROCEDURE EndUpdate (theWindow: WindowPtr). Also entered as EndUpDate.
; Copies SaveVisRgn back into visRgn, in local coordinates, and empties
; the saved region.
;
; In:    4(SP).L  the window
; Out:   visRgn and SaveVisRgn. The argument is removed
; Uses:  D0-D2, A0, A1, A3
; Doc:   Inside Macintosh Vol I, The Window Manager, EndUpdate
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
EndUpdate:
EndUpDate:
        MOVE.L    A3,-(SP)
        MOVEA.L   8(SP),A3
        MOVE.L    SaveVisRgn,-(SP)                  ; SaveVisRgn, offset back to local
        MOVE.L    (SP),-(SP)
        MOVE.L    (SP),-(SP)
        MOVE.L    portBits+bounds(A3),-(SP)
        _OfsetRgn
        MOVE.L    visRgn(A3),-(SP)                  ; visRgn
        _CopyRgn
        _SetEmptyRgn                                ; SaveVisRgn is left empty
        MOVEA.L   (SP)+,A3
        MOVE.L    (SP)+,(SP)
        RTS
;---------------------------------------------------------------------------------------------------
; FrontWindow                                                                               $00C34A
;
; FUNCTION FrontWindow: WindowPtr. The first visible window in the list,
; other than GhostWindow.
;
; In:    a 4-byte result under the return address
; Out:   (SP).L  the window, or 0
; Uses:  D0, A0
; Doc:   Inside Macintosh Vol I, The Window Manager, FrontWindow
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
FrontWindow:
        MOVEA.L   WindowList,A0
FRONTWINDOW_LOOP:
        MOVE.L    A0,D0
        BEQ.S     FRONTWINDOW_LOOP_EXIT
        CMPA.L    GhostWindow,A0                    ; skip the window FrontWindow must ignore
        BEQ.S     FRONTWINDOW_LOOP_SKIP
        TST.B     wVisible(A0)                      ; the first visible window
        BNE.S     FRONTWINDOW_LOOP_EXIT
FRONTWINDOW_LOOP_SKIP:
        MOVEA.L   nextWindow(A0),A0
        BRA.S     FRONTWINDOW_LOOP
FRONTWINDOW_LOOP_EXIT:
        MOVE.L    A0,4(SP)
        RTS
;---------------------------------------------------------------------------------------------------
; DragWindow                                                                                $00C36A
;
; PROCEDURE DragWindow (theWindow: WindowPtr; startPt: Point; boundsRect:
; Rect). Drags a gray outline of the frame until the button comes up,
; then MoveWindow. The top of the limit is raised to 24 when the caller
; passed less, so the title stays under the menu bar. Command, bit 7 of
; KeyMap byte 6, keeps the window in its plane and clips the outline to
; the windows in front. Without Command the window comes to the front,
; and a click that does not move selects it.
;
; In:    $10(A6).L  the window
;        $C(A6).L   the start point, global
;        8(A6).L    the limit rectangle
; Out:   the window, when the outline moved inside the limit. 12 bytes
;        are removed
; Uses:  D0-D6, A0-A4, and the WDEF
; Doc:   Inside Macintosh Vol I, The Window Manager, DragWindow
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
DragWindow:
        LINK.W    A6,#-$24
        MOVEM.L   D3-D6/A3-A4,-(SP)
        SUBQ.W    #2,SP
        _WaitMouseUp
        TST.B     (SP)+                             ; the button is already up
        BEQ.W     DRAGWINDOW_SKIP_CONT
        MOVEA.L   8(A6),A0
        MOVE.W    (A0)+,D0
        CMPI.W    #$0018,D0                         ; top of the limit rectangle
        BCC.W     DRAGWINDOW_OK                     ; 24 keeps the title bar under the menu bar
        MOVEQ     #24,D0
DRAGWINDOW_OK:
        LEA       -$10(A6),A1
        MOVE.W    D0,(A1)+
        MOVE.W    (A0)+,(A1)+
        MOVE.L    (A0),(A1)
        MOVE.L    $C(A6),D3                         ; the start point
        MOVEA.L   $10(A6),A3                        ; the window
        BSR.W     GetSetWPort
        MOVE.L    GrayRgn,-(SP)
        _SetClip
        PEA       -$24(A6)                          ; KeyMap
        _GetKeys
        MOVE.B    -$1E(A6),D6                       ; byte 6, bit 7: the Command key
        BPL.S     DRAGWINDOW_SKIP
        BSR.W     HILITEWINDOW_CONT_3               ; Command down: do not draw over windows in front
DRAGWINDOW_SKIP:
        BSR.W     PAINTBEHIND_EMPTY
        MOVEA.L   (SP),A4
        MOVE.L    structRgn(A3),-(SP)               ; a copy of the frame
        MOVE.L    A4,-(SP)
        _CopyRgn
        MOVE.L    A4,-(SP)
        MOVE.L    D3,-(SP)                          ; the move, from DragGrayRgn
        PEA       -$10(A6)                          ; limitRect
        MOVE.L    (SP),-(SP)                        ; slopRect is the same rectangle
        CLR.W     -(SP)                             ; free axis, no action procedure
        CLR.L     -(SP)
        _DragGrayRgn
        MOVE.L    (SP)+,D5
        BEQ.S     DRAGWINDOW_EMPTY                  ; no move
        CMPI.W    #$8000,D5                         ; released outside the limit
        BEQ.S     DRAGWINDOW_SKIP_SKIP
        MOVE.L    A3,-(SP)
        MOVE.L    portRect(A3),D0                   ; global left of the content, plus the horizontal move
        SUB.W     portBits+bounds+left(A3),D0
        ADD.W     D5,D0
        MOVE.W    D0,-(SP)
        SWAP      D0
        SWAP      D5
        SUB.W     portBits+bounds(A3),D0            ; global top, plus the vertical move
        ADD.W     D5,D0
        MOVE.W    D0,-(SP)
        TST.B     D6
        SPL.B     -(SP)                             ; Command up: the front flag is true
        _MoveWindow
DRAGWINDOW_SKIP_SKIP:
        MOVE.L    A4,-(SP)
        _DisposRgn
        BSR.W     RestorePort
DRAGWINDOW_SKIP_CONT:
        MOVEM.L   (SP)+,D3-D6/A3-A4
        UNLK      A6
        BRA.W     GROWWINDOW_SKIP_CONT
DRAGWINDOW_EMPTY:
        TST.B     D6                                ; Command up, and the window did not move: select it
        BMI.S     DRAGWINDOW_SKIP_SKIP
        MOVE.L    A3,-(SP)
        _SelectWindow
        BRA.S     DRAGWINDOW_SKIP_SKIP
DRAGPATTERN_SRC:
        DC.W      $AA55,$AA55
DRAGPATTERN_REST:
        DC.W      $AA55,$AA55
;---------------------------------------------------------------------------------------------------
; DragGrayRgn                                                                               $00C424
;
; FUNCTION DragGrayRgn (theRgn, startPt, limitRect, slopRect, axis,
; actionProc): LONGINT. Installs the gray pattern and falls into
; DragTheRgn. The pattern is four words of $AA55.
;
; In:    the same stack as DragTheRgn
; Out:   DragPattern, then DragTheRgn's result
; Uses:  the registers DragTheRgn uses
; Doc:   Inside Macintosh Vol I, The Window Manager, DragGrayRgn
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
DragGrayRgn:
        MOVE.L    DRAGPATTERN_SRC(PC),DragPattern   ; DragPattern, eight bytes
        MOVE.L    DRAGPATTERN_REST(PC),DragPattern+4
;---------------------------------------------------------------------------------------------------
; DragTheRgn                                                                                $00C430
;
; Drags the region until the button comes up. The visible outline is the
; region inset by one and subtracted from itself, drawn in notPatXor.
; Inside limitRect the outline follows the mouse. Outside it, but inside
; slopRect, the point is pinned to the limit. Outside slopRect the
; outline is taken off the screen and left where it was. The axis is 0
; for both, 1 for horizontal, and any other value for vertical. The
; action procedure and DragHook are called on every pass.
;
; In:    8(A6).L    the action procedure, or 0
;        $C(A6).W   the axis
;        $E(A6).L   slopRect
;        $12(A6).L  limitRect
;        $16(A6).L  startPt, global
;        $1A(A6).L  the region
; Out:   $1E(A6).L  the offset, vertical word then horizontal. Both words
;        are $8000 when the button comes up outside slopRect. $16 bytes
;        of arguments are removed
; Uses:  D0-D5, A0-A3
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
DragTheRgn:
        LINK.W    A6,#-$14
        MOVEM.L   D3-D5/A3,-(SP)
        LEA       $16(A6),A0
        MOVE.L    (A0)+,D3                          ; startPt
        MOVEA.L   (A0)+,A3                          ; the region
        CLR.L     (A0)                              ; the result is 0 until the mouse moves
        PEA       -$14(A6)
        MOVE.L    (SP),-(SP)
        _GetPenState
        PEA       DragPattern
        _PenPat                                     ; the gray pattern
        MOVE.W    #$000E,-(SP)                      ; notPatXor
        _PenMode
        MOVE.L    A3,-(SP)
        BSR.W     PAINTBEHIND_EMPTY
        MOVE.L    (SP),D4
        _CopyRgn
        MOVE.L    D4,-(SP)
        MOVE.L    OneOne,-(SP)                      ; one pixel in
        _InsetRgn
        MOVE.L    A3,-(SP)
        MOVE.L    D4,-(SP)
        MOVE.L    A3,-(SP)
        _DiffRgn                                    ; the outline is the region minus that inset
        MOVE.L    D4,-(SP)
        _DisposRgn
        MOVE.L    A3,-(SP)
        _PaintRgn                                   ; draw the outline
        MOVEQ     #-1,D5                            ; the outline is showing
DRAGTHERGN_OK:
        SUBQ.W    #6,SP
        MOVE.L    SP,-(SP)
        _GetMouse
        MOVE.L    (SP),D4
        MOVE.L    $12(A6),-(SP)                     ; limitRect
        _PtInRect
        TST.B     (SP)+
        BEQ.W     DRAGTHERGN_CONT_4                 ; outside the limit
DRAGTHERGN_CONT:
        MOVE.L    D4,D1
        SWAP      D1
        CMP.L     D4,D3                             ; the mouse has not moved
        BEQ.S     DRAGTHERGN_SKIP_2
        MOVE.L    D4,-(SP)
        SUB.W     D3,D4
        SWAP      D3
        SUB.W     D3,D1
        MOVE.W    $C(A6),D0                         ; 0: both axes
        BEQ.S     DRAGTHERGN_CONT_2
        SUBQ.W    #1,D0                             ; 1: horizontal only
        BNE.S     DRAGTHERGN_CONT_NO
        CLR.W     D1
        BRA.S     DRAGTHERGN_CONT_2
DRAGTHERGN_CONT_NO:
        CLR.W     D4                                ; any other axis: vertical only
DRAGTHERGN_CONT_2:
        ADD.W     D1,$1E(A6)                        ; vertical half of the result
        ADD.W     D4,$20(A6)                        ; horizontal half
        MOVE.L    A3,-(SP)
        MOVE.W    D4,-(SP)
        MOVE.W    D1,-(SP)
        TST.W     D5
        BEQ.S     DRAGTHERGN_CONT_2_SKIP            ; XOR the old outline off
        MOVE.L    A3,-(SP)
        _PaintRgn
DRAGTHERGN_CONT_2_SKIP:
        _OfsetRgn
        MOVE.L    A3,-(SP)
        _PaintRgn                                   ; XOR the new outline on
        MOVEQ     #-1,D5
        MOVE.L    (SP)+,D3
DRAGTHERGN_SKIP_2:                                  ; the action procedure
        MOVE.L    8(A6),D0
        BSR.S     DRAGTHERGN_EMPTY
        BSR.S     DRAGTHERGN_CONT_3
        MOVE.L    Ticks,D0                          ; two ticks between samples
        ADDQ.L    #2,D0
DRAGTHERGN_NO_2:
        CMP.L     Ticks,D0
        BNE.S     DRAGTHERGN_NO_2
        SUBQ.W    #2,SP
        _WaitMouseUp
        TST.B     (SP)+
        BNE.S     DRAGTHERGN_OK
        TST.W     D5
        BEQ.S     DRAGTHERGN_SKIP_3                 ; the button is up. Erase the outline if it is showing
        MOVE.L    A3,-(SP)
        _PaintRgn
DRAGTHERGN_SKIP_3:
        _SetPenState
        SUBQ.W    #6,SP
        MOVE.L    SP,-(SP)
        _GetMouse
        MOVE.L    $E(A6),-(SP)                      ; slopRect
        _PtInRect
        TST.B     (SP)+
        BNE.S     DRAGTHERGN_SKIP_3_OK
        MOVE.L    #$80008000,$1E(A6)                ; released outside: both words are $8000
DRAGTHERGN_SKIP_3_OK:
        MOVEM.L   (SP)+,D3-D5/A3
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$0016,SP                         ; drop 4 bytes of result and $16 of arguments
        JMP       (A0)
DRAGTHERGN_CONT_3:
        MOVE.L    DragHook,D0                       ; DragHook
DRAGTHERGN_EMPTY:
        BEQ.S     DRAGTHERGN_SKIP_4
        MOVEA.L   D0,A0
        JSR       (A0)
DRAGTHERGN_SKIP_4:
        RTS
DRAGTHERGN_CONT_4:
        SUBQ.W    #2,SP
        MOVE.L    D4,-(SP)
        MOVE.L    $E(A6),-(SP)                      ; outside the limit, still inside the slop rectangle
        _PtInRect
        TST.B     (SP)+
        BNE.S     DRAGTHERGN_CONT_4_OK
        TST.W     D5
        BEQ.S     DRAGTHERGN_SKIP_2                 ; the outline is already hidden
        MOVEQ     #0,D5                             ; hide it, and leave it where it is
DRAGTHERGN_CONT_4_CONT:
        MOVE.L    A3,-(SP)
        _PaintRgn
        BRA.S     DRAGTHERGN_SKIP_2
DRAGTHERGN_CONT_4_OK:
        TST.W     D5
        BNE.S     DRAGTHERGN_OK_4                   ; the outline is hidden: show it on the edge
        MOVEQ     #1,D5
        BRA.S     DRAGTHERGN_CONT_4_CONT
DRAGTHERGN_OK_4:
        SUBQ.W    #4,SP
        MOVE.L    $12(A6),-(SP)                     ; pin the point to the limit, then move the outline
        MOVE.L    D4,-(SP)
        _PinRect
        MOVE.L    (SP)+,D4
        BRA.W     DRAGTHERGN_CONT
;---------------------------------------------------------------------------------------------------
; InvalRgn                                                                                  $00C558
;
; PROCEDURE InvalRgn (badRgn: RgnHandle). Unions the region into updateRgn
; of the current port, which is a window. The region is moved to global
; coordinates for the union and then put back.
;
; In:    4(SP).L  the region, local to the port
;        (A5)    the QuickDraw globals, and thePort
; Out:   updateRgn. The argument is removed
; Uses:  D0-D5, A0-A3
; Doc:   Inside Macintosh Vol I, The Window Manager, InvalRgn
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
InvalRgn:
        MOVEQ     #0,D0                             ; union: add the region to updateRgn
INVALRGN_CONT:
        MOVEM.L   D3-D5/A3,-(SP)
        MOVE.W    D0,D5
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A3
        MOVE.L    $14(SP),D4
        MOVE.L    portBits+bounds(A3),D3            ; the caller's region, to global
        MOVE.L    D4,-(SP)
        MOVE.L    D3,-(SP)
        BSR.W     BRINGTOFRONT_CONT_2
        _OfsetRgn
        MOVE.L    updateRgn(A3),-(SP)               ; updateRgn
        MOVE.L    D4,-(SP)
        MOVE.L    updateRgn(A3),-(SP)
        TST.W     D5
        BNE.S     INVALRGN_CONT_EMPTY               ; ValidRgn enters with a nonzero flag
        _UnionRgn
        BRA.S     INVALRGN_CONT_CONT
INVALRGN_CONT_EMPTY:
        _DiffRgn                                    ; subtract it
INVALRGN_CONT_CONT:
        MOVE.L    D4,-(SP)
        MOVE.L    D3,-(SP)                          ; the caller's region, back where it was
        _OfsetRgn
INVALRGN_CONT_EXIT:
        MOVEM.L   (SP)+,D3-D5/A3
        MOVE.L    (SP)+,(SP)
        RTS
;---------------------------------------------------------------------------------------------------
; InvalRect                                                                                 $00C598
;
; PROCEDURE InvalRect (badRect: Rect). The rectangle becomes a region and
; InvalRgn's body unions it.
;
; In:    4(SP).L  the rectangle, local
; Out:   updateRgn. The argument is removed
; Uses:  D0-D5, A0-A3
; Doc:   Inside Macintosh Vol I, The Window Manager, InvalRect
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
InvalRect:
        MOVEQ     #0,D0
INVALRECT_CONT:
        MOVEM.L   D2-D5/A3,-(SP)
        MOVE.W    D0,D5
        _NewRgn                                     ; a region for the rectangle
        MOVE.L    (SP),D4
        MOVE.L    $18(SP),-(SP)
        _RectRgn
        MOVE.L    D4,-(SP)
        MOVE.W    D5,D0
        BSR.S     INVALRGN_CONT
        MOVE.L    D4,-(SP)
        _DisposRgn
        BRA.S     INVALRGN_CONT_EXIT
;---------------------------------------------------------------------------------------------------
; ValidRgn                                                                                  $00C5B6
;
; PROCEDURE ValidRgn (goodRgn: RgnHandle). The same body as InvalRgn, with
; the region subtracted from updateRgn.
;
; In:    4(SP).L  the region, local
; Out:   updateRgn. The argument is removed
; Uses:  D0-D5, A0-A3
; Doc:   Inside Macintosh Vol I, The Window Manager, ValidRgn
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
ValidRgn:
        MOVEQ     #-1,D0                            ; difference: take the region out of updateRgn
        BRA.S     INVALRGN_CONT
;---------------------------------------------------------------------------------------------------
; ValidRect                                                                                 $00C5BA
;
; PROCEDURE ValidRect (goodRect: Rect). The rectangle is subtracted from
; updateRgn.
;
; In:    4(SP).L  the rectangle, local
; Out:   updateRgn. The argument is removed
; Uses:  D0-D5, A0-A3
; Doc:   Inside Macintosh Vol I, The Window Manager, ValidRect
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
ValidRect:
        MOVEQ     #-1,D0                            ; same, for a rectangle
        BRA.S     INVALRECT_CONT
;---------------------------------------------------------------------------------------------------
; GrowWindow                                                                                $00C5BE
;
; FUNCTION GrowWindow (theWindow: WindowPtr; startPt: Point; bBox: Rect):
; LONGINT. Follows the mouse with the grow outline from the definition.
; bBox limits the size: PinRect keeps the width and height inside it.
; The result is zero when the size does not change. Otherwise the low
; word is the width and the high word is the height.
;
; In:    $10(A6).L  the window
;        $C(A6).L   the start point, global
;        8(A6).L    bBox
; Out:   $14(A6).L  the size, or 0. 12 bytes of arguments are removed
; Uses:  D0-D7, A0-A4, and the WDEF
; Doc:   Inside Macintosh Vol I, The Window Manager, GrowWindow
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
GrowWindow:
        LINK.W    A6,#-$1C
        MOVEM.L   D3-D7/A3-A4,-(SP)
        BSR.W     GetSetWPort
        MOVE.L    $C(A6),D3                         ; the start point
        MOVEA.L   $10(A6),A3                        ; the window
        BSR.W     HILITEWINDOW_CONT_3
        PEA       -$1C(A6)
        MOVE.L    (SP),-(SP)
        _GetPenState
        _PenNormal
        MOVE.W    #$000E,-(SP)                      ; notPatXor
        _PenMode
        PEA       DRAGPATTERN_SRC(PC)
        _PenPat
        LEA       -8(A6),A4
        MOVE.L    portRect(A3),(A4)                 ; the content, local
        MOVE.L    portRect+botRight(A3),4(A4)
        MOVE.L    A4,-(SP)
        MOVE.L    portBits+bounds(A3),-(SP)         ; to global
        BSR.W     BRINGTOFRONT_CONT_2
        _OffsetRect
        BSR.W     GROWWINDOW_CONT                   ; wGrow draws this rectangle
        BSR.W     GROWWINDOW_CONT_3                 ; its width and height
        MOVE.L    D0,D6                             ; the size before the mouse moves
        SUBQ.W    #4,SP
        MOVE.L    D3,-(SP)
        MOVE.L    4(A4),-(SP)
        BSR.W     DeltaPoint                        ; bottomRight minus the start point
        MOVE.L    (SP)+,D5
INVALRECT_CONT_CONT:
        MOVE.L    D3,-(SP)
        BSR.W     GROWWINDOW_CONT_2
        MOVE.L    (SP),D0
        MOVE.L    D3,-(SP)
        MOVE.L    D0,-(SP)
        BSR.W     DeltaPoint
        MOVE.L    (SP)+,D7                          ; the corner did not move
        BEQ.S     GROWWINDOW_SKIP
        BSR.S     GROWWINDOW_CONT                   ; XOR the old outline off
        ADD.W     D7,6(A4)
        SWAP      D7                                ; the right
        ADD.W     D7,4(A4)
        BSR.S     GROWWINDOW_CONT                   ; the bottom
GROWWINDOW_SKIP:
        BSR.W     DRAGTHERGN_CONT_3
        CLR.W     -(SP)
        _WaitMouseUp
        TST.B     (SP)+
        BNE.S     INVALRECT_CONT_CONT
        BSR.S     GROWWINDOW_CONT
        BSR.S     GROWWINDOW_CONT_3
        CMP.L     D0,D6                             ; the size did not change
        BNE.S     GROWWINDOW_SKIP_EXIT
        MOVEQ     #0,D0                             ; a zero result
GROWWINDOW_SKIP_EXIT:
        MOVE.L    D0,$14(A6)                        ; width in the low word, height in the high word
        _SetPenState
        BSR.W     RestorePort
        MOVEM.L   (SP)+,D3-D7/A3-A4
        UNLK      A6
GROWWINDOW_SKIP_CONT:
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000C,SP
        JMP       (A0)
;---------------------------------------------------------------------------------------------------
; GROWWINDOW_CONT                                                                           $00C66E
;
; Asks the definition to draw the grow outline. The message is 5 and the
; parameter is the rectangle.
;
; In:    A3.L  the window
;        A4.L  the rectangle, global
;        D3.L  saved and restored
; Out:   the outline, XORed
; Uses:  D0-D2, A0, A1
;---------------------------------------------------------------------------------------------------
GROWWINDOW_CONT:
        MOVE.L    D3,-(SP)
        MOVEQ     #5,D0                             ; wGrow. D3 is the rectangle
        MOVE.L    A4,D3
        BSR.W     MOVEWINDOW_OK
        MOVE.L    (SP)+,D3
        RTS
;---------------------------------------------------------------------------------------------------
; GROWWINDOW_CONT_2                                                                         $00C67C
;
; The bottom-right the mouse is asking for, pinned so the size stays
; inside bBox. D5 is the offset from the start point to the original
; corner, so the corner tracks the mouse.
;
; In:    A4.L  the outline rectangle
;        D5.L  start point minus the original bottom-right
;        8(A6).L  bBox
; Out:   D3.L  the new bottom-right, global
; Uses:  D0, D3, D5, A0
;---------------------------------------------------------------------------------------------------
GROWWINDOW_CONT_2:
        MOVE.L    4(A4),-(SP)
        SUBQ.W    #8,SP
        MOVE.L    SP,-(SP)
        _GetMouse
        MOVE.L    D5,-(SP)                          ; the mouse
        BSR.W     DeltaPoint                        ; the grab offset from the first pass
        MOVE.L    (SP)+,4(A4)
        BSR.S     GROWWINDOW_CONT_3
        MOVE.L    (SP),4(A4)
        MOVE.L    8(A6),-(SP)                       ; bBox
        MOVE.L    D0,-(SP)                          ; the size, as a point
        _PinRect                                    ; pinned to bBox
        SWAP      D5
        MOVE.W    (A4),D3
        ADD.W     (SP)+,D3                          ; top plus the pinned height, plus the grab
        ADD.W     D5,D3
        SWAP      D3
        SWAP      D5
        MOVE.W    2(A4),D3                          ; left plus the pinned width
        ADD.W     (SP)+,D3
        ADD.W     D5,D3
        RTS
GROWWINDOW_CONT_3:
        SUBQ.W    #4,SP
        MOVE.L    4(A4),-(SP)
        MOVE.L    (A4),-(SP)
        BSR.W     DeltaPoint                        ; bottomRight minus topLeft
        MOVE.L    (SP)+,D0
        RTS
;---------------------------------------------------------------------------------------------------
; FindWindow                                                                                $00C6C4
;
; FUNCTION FindWindow (thePoint: Point; VAR whichWindow: WindowPtr):
; INTEGER. A vertical coordinate under 20 is the menu bar. Otherwise each
; visible window is hit-tested. The definition's part codes are converted
; to the FindWindow codes: content 1 becomes 3, drag 2 becomes 4, and
; every higher code is increased by 2. A negative windowKind is a desk
; accessory and returns inSysWindow. No hit, with DeskHook set, also
; returns inSysWindow and leaves whichWindow NIL.
;
; In:    $10(SP).L  the point, global, after the saved registers
;        $C(SP).L   whichWindow
; Out:   whichWindow, and the part code at $14(SP). 8 bytes are removed
; Uses:  D0-D3, A0-A3, and the WDEF
; Doc:   Inside Macintosh Vol I, The Window Manager, FindWindow
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
FindWindow:
        MOVEM.L   D3/A3,-(SP)
        LEA       $C(SP),A0
        MOVEA.L   (A0)+,A1
        CLR.L     (A1)                              ; whichWindow := NIL
        MOVE.L    (A0)+,D3                          ; the point. The vertical word is first
        CLR.W     (A0)                              ; inDesk, until a part replaces it
        CMPI.L    #$140000,D3                       ; vertical 20 is the first row under the menu bar
        BGE.S     FINDWINDOW_NO
        MOVEQ     #1,D0                             ; inMenuBar
        BRA.S     FINDWINDOW_OK_CONT
FINDWINDOW_NO:
        MOVEA.L   WindowList,A3
FINDWINDOW_LOOP:
        MOVE.L    A3,D0
        BEQ.W     FINDWINDOW_OK_2
        TST.B     wVisible(A3)                      ; a hidden window
        BEQ.S     FINDWINDOW_SKIP
        CLR.W     -(SP)
        MOVE.L    D3,-(SP)
        MOVE.L    structRgn(A3),-(SP)               ; the point is in the frame
        _PtInRgn
        TST.B     (SP)+
        BEQ.S     FINDWINDOW_SKIP
        MOVEQ     #1,D0
        BSR.W     MOVEWINDOW_OK                     ; wHit
        TST.W     D0                                ; 0: this window does not own the point
        BNE.S     FINDWINDOW_OK
FINDWINDOW_SKIP:
        MOVEA.L   nextWindow(A3),A3
        BRA.S     FINDWINDOW_LOOP
FINDWINDOW_OK:
        MOVEA.L   $C(SP),A0
        MOVE.L    A3,(A0)                           ; windowKind
        TST.W     windowKind(A3)
        BPL.S     FINDWINDOW_CONT                   ; negative: a desk accessory
        MOVEQ     #2,D0                             ; inSysWindow
FINDWINDOW_OK_CONT:
        BRA.S     FINDWINDOW_CONT_EXIT
FINDWINDOW_CONT:
        CMPI.W    #2,D0                             ; 1 is the content
        BLT.S     FINDWINDOW_INCONTENT
        BGT.S     FINDWINDOW_CONT_CONT
        MOVEQ     #4,D0                             ; 2 is the drag region, and inDrag is 4
        BRA.S     FINDWINDOW_CONT_EXIT
FINDWINDOW_CONT_CONT:
        ADDQ.W    #2,D0                             ; the grow box and the higher codes sit two above the WDEF
        BRA.S     FINDWINDOW_CONT_EXIT
FINDWINDOW_INCONTENT:
        MOVEQ     #3,D0                             ; inContent
FINDWINDOW_CONT_EXIT:
        MOVE.W    D0,$14(SP)
        MOVEM.L   (SP)+,D3/A3
        BRA.W     STRIP_2PARAMS_RTS
FINDWINDOW_OK_2:
        MOVE.L    DeskHook,D0                       ; no window. A DeskHook turns the result into inSysWindow
        BEQ.S     FINDWINDOW_CONT_EXIT
        MOVEQ     #2,D0
        BRA.S     FINDWINDOW_CONT_EXIT
;---------------------------------------------------------------------------------------------------
; DrawGrowIcon                                                                              $00C746
;
; PROCEDURE DrawGrowIcon (theWindow: WindowPtr). The definition draws the
; grow symbol in the content. The message is 6.
;
; In:    4(SP).L  the window
; Out:   the symbol. The argument is removed
; Uses:  D0-D4, A0-A3, and the WDEF
; Doc:   Inside Macintosh Vol I, The Window Manager, DrawGrowIcon
; Apple: Toolbox/WindowMgr/WindowMgr.a
;---------------------------------------------------------------------------------------------------
DrawGrowIcon:
        MOVEM.L   D4/A3,-(SP)
        MOVEA.L   $C(SP),A3
        BSR.W     GetSetWPort
        MOVEQ     #6,D0                             ; wDrawGIcon
        BSR.W     MOVEWINDOW_OK
        BSR.W     RestorePort
        MOVEM.L   (SP)+,D4/A3
        MOVE.L    (SP)+,(SP)
        RTS
