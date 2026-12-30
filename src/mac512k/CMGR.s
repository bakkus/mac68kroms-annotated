; CMGR.s
; Control Manager
; $00D19A-$00D724
;
; The traps that create controls, track the mouse in them, and change
; their value and their rectangle. The CDEF draws a control, hits it,
; and builds the region a drag uses. This file calls it and keeps the
; record.
;
; THE LIST. wControlList in the window is the first control. The first
; long of a control is the next one. NewControl inserts at the head, so
; the newest control is in front. DisposeControl unlinks a control before
; it frees the handle.
;
; THE RECORD. One relocatable block. The title is a Pascal string at
; the end, so the handle is 41 bytes plus the text:
;
;     0      the next control
;     4      contrlOwner, the window
;     8      contrlRect
;     $10    contrlVis. $FF when it is visible
;     $11    contrlHilite. 0 is none, 255 is inactive
;     $12    contrlValue, contrlMin, contrlMax
;     $18    contrlDefHandle. The variation is in its high byte
;     $1C    contrlData
;     $20    contrlAction
;     $24    contrlRfCon
;     $28    contrlTitle
;
; Messages to the CDEF are 0 draw, 1 test, 2 the region, 3 init, 4
; dispose, 5 the thumb moved, 6 the drag rectangle, 7 drag, and 8
; autoTrack. The call locks the CDEF and passes the variation as its
; own word. An odd action proc is a flag: it selects contrlAction, and
; if that is odd too, TrackControl sends autoTrack instead.
;
; DragFlag is clear for a drag of the whole control and set for a drag
; of the indicator. CurDragAction is the proc DragTheRgn calls, or 0.
;
; Doc:   Inside Macintosh Vol I, The Control Manager
; Apple: Toolbox/ControlMgr/ControlMgr.a
;---------------------------------------------------------------------------------------------------
; NewControl                                                                                $00D19A
;
; FUNCTION NewControl (theWindow: WindowPtr; boundsRect: Rect;
; title: Str255; visible: BOOLEAN; value, min, max: INTEGER;
; procID: INTEGER; refCon: LongInt): ControlHandle.
;
; The block is 41 bytes plus the title. It is linked at the head of
; the window's control list, so the newest control is in front. The
; procID's high 12 bits are the CDEF resource. The low 4 bits are the
; variation, stored in the high byte of that handle. A missing CDEF is
; requested again as CDEF 0, and a second miss does not leave the loop.
; Message 3 initializes it. A visible control is then drawn.
;
; In:    refCon at 8(A6), then procID, max, min, value, visible,
;        the title, the bounds, the window, and the result at $22(A6)
; Out:   $22(A6).L  the handle. $1A bytes of arguments are removed
; Uses:  D0, D1, A0-A4, and the CDEF
; Doc:   Inside Macintosh Vol I, The Control Manager, NewControl
; Apple: Toolbox/ControlMgr/ControlMgr.a
;---------------------------------------------------------------------------------------------------
NewControl:
        LINK.W    A6,#0
        MOVEM.L   A2-A4,-(SP)
        LEA       $22(A6),A4
        MOVEQ     #41,D0                            ; 41 bytes through the title's length byte, plus the text
        MOVEQ     #0,D1
        MOVEA.L   $16(A6),A0
        MOVE.B    (A0),D1
        ADD.L     D1,D0
        _NewHandle
        MOVEA.L   A0,A3
        MOVE.L    A0,(A4)                           ; the handle is the result
        MOVEA.L   (A3),A2
        MOVEA.L   -(A4),A1
        MOVE.L    A1,contrlOwner(A2)                ; the window owns it
        MOVE.L    wControlList(A1),(A2)             ; the next control is the old head of the list
        MOVE.L    A3,wControlList(A1)               ; this control is the new head
        LEA       contrlRect(A2),A1
        MOVEA.L   -(A4),A0
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0),(A1)
        CLR.B     contrlVis(A2)                     ; hidden until the visible flag is stored
        MOVE.L    A3,-(SP)
        MOVE.L    -(A4),-(SP)
        _SetCTitle
        MOVEA.L   (A3),A2
        LEA       contrlVis(A2),A0
        SUBQ.W    #2,A4
        TST.B     (A4)                              ; the boolean is in the high byte
        SNE.B     (A0)+                             ; contrlVis is $FF when visible
        CLR.B     (A0)+                             ; contrlHilite = 0
        MOVE.W    -(A4),(A0)+                       ; value, then min, then max
        MOVE.W    -(A4),(A0)+
        MOVE.W    -(A4),(A0)+
        MOVE.W    -(A4),D0
        LSR.W     #4,D0                             ; the resource ID is procID divided by 16
NEWCONTROL_CONT_4:
        SUBQ.W    #4,SP
        MOVE.L    #$43444546,-(SP)                  ; 'CDEF'
        MOVE.W    D0,-(SP)
        _GetResource
        MOVEQ     #0,D0                             ; a missing CDEF retries as CDEF 0
        MOVEA.L   (A3),A0
        LEA       contrlDefHandle(A0),A0
        MOVE.L    (SP)+,(A0)
        BEQ.S     NEWCONTROL_CONT_4                 ; still missing: this loops
        MOVE.W    (A4),D0
        ANDI.W    #$000F,D0                         ; the variation is the low 4 bits
        MOVE.B    D0,(A0)                           ; stored in the high byte of the handle
        ADDQ.W    #4,A0
        CLR.L     (A0)+                             ; contrlData
        CLR.L     (A0)+                             ; contrlAction
        MOVE.L    -(A4),(A0)+                       ; contrlRfCon
        MOVEQ     #3,D0                             ; message 3: init
        BSR.S     NEWCONTROL_FOUND
        TST.B     $14(A6)                           ; the visible flag
        BEQ.S     NEWCONTROL_CONT_5
        MOVEQ     #0,D1                             ; the part is 0: the whole control
        BSR.S     NEWCONTROL_CONT_6
NEWCONTROL_CONT_5:
        MOVEM.L   (SP)+,A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$001A,SP                         ; drop the arguments and leave the handle
        JMP       (A0)
;---------------------------------------------------------------------------------------------------
; NEWCONTROL_CONT_6                                                                         $00D238
;
; Draws the control when it is visible. Message 0, and D1 is the part
; to draw. The port is restored on the way out.
;
; In:    A3.L  the control. D1.L  the part, or 0 for the whole control
; Out:   the control, drawn when contrlVis is set
; Uses:  D0, D2, A0
; Apple: Toolbox/ControlMgr/ControlMgr.a
;---------------------------------------------------------------------------------------------------
NEWCONTROL_CONT_6:
        MOVEQ     #0,D0
        MOVEA.L   (A3),A0
        TST.B     contrlVis(A0)                     ; hidden: the draw is skipped
        BEQ.S     NEWCONTROL_OK_RTS
;---------------------------------------------------------------------------------------------------
; NEWCONTROL_FOUND                                                                          $00D242
;
; Calls the CDEF. D0 is the message and D1 is the parameter. The
; variation is passed separately, from the high byte of the handle.
; The CDEF is loaded and locked when its master pointer is NIL, and
; unlocked afterwards. The result comes back in D0.
;
; In:    A3.L  the control. D0.W  the message. D1.L  the parameter
; Out:   D0.L  whatever the CDEF returns
; Uses:  D2, A0
; Apple: Toolbox/ControlMgr/ControlMgr.a
;---------------------------------------------------------------------------------------------------
NEWCONTROL_FOUND:
        BSR.W     DRAGCONTROL_CONT_2                ; saves the port, and makes the owner the current port
        CLR.L     -(SP)
        MOVEA.L   (A3),A0
        MOVEQ     #0,D2
        MOVE.B    contrlDefHandle(A0),D2            ; the variation, from the high byte
        MOVE.W    D2,-(SP)
        MOVE.L    A3,-(SP)
        MOVE.W    D0,-(SP)
        MOVE.L    D1,-(SP)
        MOVEA.L   (A3),A0
        MOVEA.L   contrlDefHandle(A0),A0
        TST.L     (A0)                              ; NIL: the CDEF was purged
        BNE.S     NEWCONTROL_OK
        MOVE.L    A0,-(SP)
        CLR.B     (SP)                              ; so the variation is not part of the handle
        _LoadResource
NEWCONTROL_OK:
        BSET.B    #7,(A0)                           ; lock it
        MOVEA.L   (A0),A0
        JSR       (A0)
        MOVE.L    (SP)+,D0
        MOVEA.L   (A3),A0
        MOVEA.L   contrlDefHandle(A0),A0
        BCLR.B    #7,(A0)                           ; unlock it
NEWCONTROL_CONT_2:
        _SetPort
NEWCONTROL_OK_RTS:
        RTS
;---------------------------------------------------------------------------------------------------
; NEWCONTROL_CONT_3                                                                         $00D280
;
; Asks the CDEF for the control's region, erases it, and invalidates
; it. Message 2. Bit 31 of the region handle is cleared before the call.
;
; In:    A3.L  the control. The port is the owner's on return
; Out:   the region erased and invalidated, then disposed
; Uses:  D0, D1, A0, A4, and the CDEF
; Apple: Toolbox/ControlMgr/ControlMgr.a
;---------------------------------------------------------------------------------------------------
NEWCONTROL_CONT_3:
        BSR.W     DRAGCONTROL_CONT_2
        MOVEM.L   A1-A4,-(SP)                       ; A1's slot is where NewRgn returns the handle
        _NewRgn
        MOVEA.L   (SP),A4
        MOVEQ     #2,D0                             ; message 2: the control's region
        MOVE.L    A4,D1
        BCLR.B    #$1F,D1                           ; bit 31 of the handle is cleared
        BSR.S     NEWCONTROL_FOUND
        _EraseRgn
        MOVE.L    A4,-(SP)
        _InvalRgn
        MOVE.L    A4,-(SP)
        _DisposRgn
        MOVEM.L   (SP)+,A2-A4
        BRA.S     NEWCONTROL_CONT_2
;---------------------------------------------------------------------------------------------------
; DisposControl                                                                             $00D2A6
;
; PROCEDURE DisposeControl (theControl: ControlHandle). Erases it,
; takes it out of the window's list, sends message 4, and disposes
; of the handle.
;
; In:    4(SP).L  the control
; Out:   the control is gone. The argument is removed
; Uses:  D0, A0, A1, A3, and the CDEF
; Doc:   Inside Macintosh Vol I, The Control Manager, DisposeControl
; Apple: Toolbox/ControlMgr/ControlMgr.a
;---------------------------------------------------------------------------------------------------
DisposControl:
        MOVE.L    A3,-(SP)
        MOVEA.L   8(SP),A3
        BSR.S     NEWCONTROL_CONT_3                 ; erase it
        MOVEA.L   A3,A0
        MOVEA.L   (A3),A1
        MOVEA.L   4(A1),A1
        LEA       wControlList(A1),A1               ; the head of the owner's control list
        BSR.W     DRAWCONTROLS_CONT_2
        MOVEQ     #4,D0                             ; message 4: dispose
        BSR.S     NEWCONTROL_FOUND
        MOVEA.L   A3,A0
        _DisposHandle
        BRA.S     SHOWCONTROL_EXIT
;---------------------------------------------------------------------------------------------------
; KillControls                                                                              $00D2C8
;
; PROCEDURE KillControls (theWindow: WindowPtr). Disposes every
; control on the window. Each DisposeControl unlinks the head, so the
; loop follows the new head.
;
; In:    4(SP).L  the window
; Out:   the window has no controls. The argument is removed
; Uses:  D0, A0, A1, A3, and the CDEF
; Doc:   Inside Macintosh Vol I, The Control Manager, KillControls
; Apple: Toolbox/ControlMgr/ControlMgr.a
;---------------------------------------------------------------------------------------------------
KillControls:
        MOVE.L    A3,-(SP)
        MOVEA.L   8(SP),A3
KILLCONTROLS_EMPTY:
        MOVE.L    wControlList(A3),D0               ; the front control
        BEQ.S     SHOWCONTROL_EXIT
        MOVE.L    D0,-(SP)
        _DisposControl                              ; DisposControl unlinks it, so the next head is new
        BRA.S     KILLCONTROLS_EMPTY
;---------------------------------------------------------------------------------------------------
; ShowControl                                                                               $00D2DA
;
; PROCEDURE ShowControl (theControl: ControlHandle). Sets contrlVis
; and draws. A control that is already visible is left alone.
;
; In:    4(SP).L  the control
; Out:   the control visible. The argument is removed
; Uses:  D0, D1, A0, A3, and the CDEF
; Doc:   Inside Macintosh Vol I, The Control Manager, ShowControl
; Apple: Toolbox/ControlMgr/ControlMgr.a
;---------------------------------------------------------------------------------------------------
ShowControl:
        MOVE.L    A3,-(SP)
        MOVEA.L   8(SP),A3
        MOVEA.L   (A3),A0
        TST.B     contrlVis(A0)                     ; already visible
        BNE.S     SHOWCONTROL_EXIT
        ST.B      contrlVis(A0)                     ; $FF
        MOVEQ     #0,D1
        BSR.W     NEWCONTROL_CONT_6
SHOWCONTROL_EXIT:
        MOVEA.L   (SP)+,A3
        MOVE.L    (SP)+,(SP)
        RTS
;---------------------------------------------------------------------------------------------------
; HideControl                                                                               $00D2F8
;
; PROCEDURE HideControl (theControl: ControlHandle). Erases a visible
; control and clears contrlVis.
;
; In:    4(SP).L  the control
; Out:   the control hidden. The argument is removed
; Uses:  D0, D1, A0, A3, A4, and the CDEF
; Doc:   Inside Macintosh Vol I, The Control Manager, HideControl
; Apple: Toolbox/ControlMgr/ControlMgr.a
;---------------------------------------------------------------------------------------------------
HideControl:
        MOVE.L    A3,-(SP)
        MOVEA.L   8(SP),A3
        MOVEA.L   (A3),A0
        TST.B     contrlVis(A0)                     ; already hidden
        BEQ.S     SHOWCONTROL_EXIT
        BSR.W     NEWCONTROL_CONT_3                 ; erase it while it is still visible
        MOVEA.L   (A3),A0
        CLR.B     contrlVis(A0)
        BRA.S     SHOWCONTROL_EXIT
;---------------------------------------------------------------------------------------------------
; MoveControl                                                                               $00D312
;
; PROCEDURE MoveControl (theControl: ControlHandle; h, v: INTEGER).
; Hides it, moves contrlRect so its top and left are (v, h), and shows
; it again when it was visible.
;
; In:    4(SP).W  v, then h, then the control
; Out:   the rect moved. 8 bytes of arguments are removed
; Uses:  D0, D1, D3, A0, A3
; Doc:   Inside Macintosh Vol I, The Control Manager, MoveControl
; Apple: Toolbox/ControlMgr/ControlMgr.a
;---------------------------------------------------------------------------------------------------
MoveControl:
        MOVEM.L   D3/A3,-(SP)
        MOVEA.L   $10(SP),A3
        MOVEA.L   (A3),A0
        MOVE.B    contrlVis(A0),D3                  ; remember whether it was visible
        MOVE.L    A3,-(SP)
        _HideControl
        MOVEA.L   (A3),A0
        ADDQ.W    #8,A0                             ; contrlRect
        MOVE.W    $C(SP),D0
        SUB.W     (A0),D0                           ; v minus top
        MOVE.W    $E(SP),D1
        SUB.W     left(A0),D1                       ; h minus left
        MOVE.L    A0,-(SP)
        MOVE.W    D1,-(SP)
        MOVE.W    D0,-(SP)
        _OffsetRect
MOVECONTROL_OK:
        TST.B     D3                                ; show it again when it had been visible
        BEQ.S     MOVECONTROL_SKIP
        MOVE.L    A3,-(SP)
        _ShowControl
MOVECONTROL_SKIP:
        MOVEM.L   (SP)+,D3/A3
MOVECONTROL_CONT:
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        JMP       (A0)
;---------------------------------------------------------------------------------------------------
; GetCRefCon                                                                                $00D350
;
; FUNCTION GetCRefCon (theControl: ControlHandle): LongInt. The long
; at contrlRfCon, which is byte 36 of the record.
;
; In:    4(SP).L  the control
; Out:   the refCon, in the result slot. The control is removed
; Uses:  D1, A0, A1
; Doc:   Inside Macintosh Vol I, The Control Manager, GetCRefCon
; Apple: Toolbox/ControlMgr/ControlMgr.a
;---------------------------------------------------------------------------------------------------
GetCRefCon:
        MOVEQ     #36,D1                            ; 36 is contrlRfCon
MOVECONTROL_CONT_4:
        MOVEA.L   (SP)+,A0
        MOVEA.L   (SP)+,A1
        MOVEA.L   (A1),A1
        MOVE.L    0(A1,D1.W),(SP)                   ; the long at that offset, over the result
        JMP       (A0)
;---------------------------------------------------------------------------------------------------
; SetCRefCon                                                                                $00D35E
;
; PROCEDURE SetCRefCon (theControl: ControlHandle; data: LongInt).
;
; In:    4(SP).L  the data, then the control
; Out:   contrlRfCon. Both arguments are removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, The Control Manager, SetCRefCon
; Apple: Toolbox/ControlMgr/ControlMgr.a
;---------------------------------------------------------------------------------------------------
SetCRefCon:
        MOVEQ     #36,D1                            ; 36 is contrlRfCon
SETCREFCON_CONT:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D0
        MOVEA.L   (SP)+,A1
        MOVEA.L   (A1),A1
        MOVE.L    D0,0(A1,D1.W)
        JMP       (A0)
;---------------------------------------------------------------------------------------------------
; GetCtlAction                                                                              $00D36E
;
; FUNCTION GetCtlAction (theControl: ControlHandle): ProcPtr. The
; pointer at contrlAction, byte 32.
;
; In:    4(SP).L  the control
; Out:   the proc, in the result slot. The control is removed
; Uses:  D1, A0, A1
; Doc:   Inside Macintosh Vol I, The Control Manager, GetCtlAction
; Apple: Toolbox/ControlMgr/ControlMgr.a
;---------------------------------------------------------------------------------------------------
GetCtlAction:
        MOVEQ     #32,D1                            ; 32 is contrlAction
        BRA.S     MOVECONTROL_CONT_4
;---------------------------------------------------------------------------------------------------
; SetCtlAction                                                                              $00D372
;
; PROCEDURE SetCtlAction (theControl: ControlHandle; actionProc: ProcPtr).
;
; In:    4(SP).L  the proc, then the control
; Out:   contrlAction. Both arguments are removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, The Control Manager, SetCtlAction
; Apple: Toolbox/ControlMgr/ControlMgr.a
;---------------------------------------------------------------------------------------------------
SetCtlAction:
        MOVEQ     #32,D1                            ; 32 is contrlAction
        BRA.S     SETCREFCON_CONT
;---------------------------------------------------------------------------------------------------
; SizeControl                                                                               $00D376
;
; PROCEDURE SizeControl (theControl: ControlHandle; w, h: INTEGER).
; Hides it, then sets the bottom to top + h and the right to left + w.
; Shows it again when it was visible. MoveControl's tail does that.
;
; In:    4(SP).W  h, then w, then the control
; Out:   the rect resized. 8 bytes of arguments are removed
; Uses:  D0, D1, D3, A0, A3
; Doc:   Inside Macintosh Vol I, The Control Manager, SizeControl
; Apple: Toolbox/ControlMgr/ControlMgr.a
;---------------------------------------------------------------------------------------------------
SizeControl:
        MOVEM.L   D3/A3,-(SP)
        MOVEA.L   $10(SP),A3
        MOVEA.L   (A3),A0
        MOVE.B    contrlVis(A0),D3                  ; remember whether it was visible
        MOVE.L    A3,-(SP)
        _HideControl
        MOVE.W    $C(SP),D0
        MOVE.W    $E(SP),D1
        MOVEA.L   (A3),A0
        ADDQ.W    #8,A0                             ; contrlRect
        ADD.W     (A0)+,D0                          ; height plus top
        ADD.W     (A0)+,D1                          ; width plus left
        MOVE.W    D0,(A0)+                          ; the new bottom
        MOVE.W    D1,(A0)+                          ; the new right
        BRA.S     MOVECONTROL_OK
;---------------------------------------------------------------------------------------------------
; HiliteControl                                                                             $00D39E
;
; PROCEDURE HiliteControl (theControl: ControlHandle; hiliteState: INTEGER).
; Stores the low byte and redraws when it changed. Turning the hilite
; off passes the old value as the part to draw. Any other new value is
; the part to draw. 255 is the inactive state.
;
; In:    4(SP).W  the state, then the control
; Out:   contrlHilite. 6 bytes of arguments are removed
; Uses:  D0, D1, A0, A3, and the CDEF
; Doc:   Inside Macintosh Vol I, The Control Manager, HiliteControl
; Apple: Toolbox/ControlMgr/ControlMgr.a
;---------------------------------------------------------------------------------------------------
HiliteControl:
        MOVE.L    A3,-(SP)
        MOVEA.L   $A(SP),A3
        MOVEA.L   (A3),A0
        MOVEQ     #0,D1
        MOVEQ     #0,D0
        MOVE.B    9(SP),D1                          ; the new hilite, from the low byte
        MOVE.B    contrlHilite(A0),D0               ; the old hilite
        CMP.B     D0,D1
        BEQ.S     HILITECONTROL_OK
        MOVE.B    D1,contrlHilite(A0)
        BNE.S     HILITECONTROL_CONT
        MOVE.W    D0,D1                             ; the new state is 0: draw the old part
HILITECONTROL_CONT:
        BSR.W     NEWCONTROL_CONT_6
HILITECONTROL_OK:
        MOVEA.L   (SP)+,A3
HILITECONTROL_CONT_2:
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP
        JMP       (A0)
;---------------------------------------------------------------------------------------------------
; GetCTitle                                                                                 $00D3CA
;
; PROCEDURE GetCTitle (theControl: ControlHandle; VAR title: Str255).
; Copies the Pascal string at contrlTitle.
;
; In:    the string, then the control
; Out:   the string. Both arguments are removed
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol I, The Control Manager, GetCTitle
; Apple: Toolbox/ControlMgr/ControlMgr.a
;---------------------------------------------------------------------------------------------------
GetCTitle:
        MOVE.L    (SP)+,D0
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0
        MOVE.L    D0,-(SP)
        MOVEA.L   (A0),A0
        LEA       contrlTitle(A0),A0                ; the title, a Pascal string
        MOVEQ     #0,D0
        MOVE.B    (A0),D0
        ADDQ.L    #1,D0                             ; the length byte too
        _BlockMove
        RTS
;---------------------------------------------------------------------------------------------------
; SetCTitle                                                                                 $00D3E2
;
; PROCEDURE SetCTitle (theControl: ControlHandle; title: Str255).
; Hides it, sizes the handle to 41 plus the text, and copies the
; string, length byte included. Shows it again when it was visible.
;
; In:    the title, then the control
; Out:   the title. 8 bytes of arguments are removed
; Uses:  D0, D3, A0, A1, A3, A4
; Doc:   Inside Macintosh Vol I, The Control Manager, SetCTitle
; Apple: Toolbox/ControlMgr/ControlMgr.a
;---------------------------------------------------------------------------------------------------
SetCTitle:
        MOVEM.L   D3/A3-A4,-(SP)
        MOVEA.L   $14(SP),A3
        MOVEA.L   (A3),A0
        MOVE.B    contrlVis(A0),D3                  ; remember whether it was visible
        MOVE.L    A3,-(SP)
        _HideControl
        MOVEA.L   $10(SP),A4
        MOVEQ     #0,D0
        MOVE.B    (A4),D0
        MOVE.L    D0,-(SP)
        ADDI.W    #$0029,D0                         ; 41 plus the length of the text
        MOVEA.L   A3,A0
        _SetHandleSize
        MOVE.L    (SP)+,D0
        MOVEA.L   A4,A0
        MOVEA.L   (A3),A1
        LEA       contrlTitle(A1),A1
        ADDQ.W    #1,D0                             ; the length byte too
        _BlockMove
        TST.B     D3
        BEQ.S     GETCTITLE_SKIP
        MOVE.L    A3,-(SP)
        _ShowControl
GETCTITLE_SKIP:
        MOVEM.L   (SP)+,D3/A3-A4
        BRA.W     MOVECONTROL_CONT
;---------------------------------------------------------------------------------------------------
; GetCtlValue                                                                               $00D424
;
; FUNCTION GetCtlValue (theControl: ControlHandle): INTEGER. The word
; at contrlValue, byte 18.
;
; In:    4(SP).L  the control
; Out:   the value. The control is removed
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol I, The Control Manager, GetCtlValue
; Apple: Toolbox/ControlMgr/ControlMgr.a
;---------------------------------------------------------------------------------------------------
GetCtlValue:
        MOVEQ     #18,D0                            ; 18 is contrlValue
GETCTLVALUE_CONT:
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A0),A0
        MOVE.W    0(A0,D0.W),(SP)
        JMP       (A1)
;---------------------------------------------------------------------------------------------------
; GetMinCtl                                                                                 $00D432
;
; FUNCTION GetCtlMin (theControl: ControlHandle): INTEGER. Byte 20.
;
; In:    4(SP).L  the control
; Out:   contrlMin. The control is removed
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol I, The Control Manager, GetCtlMin
; Apple: Toolbox/ControlMgr/ControlMgr.a
;---------------------------------------------------------------------------------------------------
GetMinCtl:
        MOVEQ     #20,D0                            ; 20 is contrlMin
        BRA.S     GETCTLVALUE_CONT
;---------------------------------------------------------------------------------------------------
; GetMaxCtl                                                                                 $00D436
;
; FUNCTION GetCtlMax (theControl: ControlHandle): INTEGER. Byte 22.
;
; In:    4(SP).L  the control
; Out:   contrlMax. The control is removed
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol I, The Control Manager, GetCtlMax
; Apple: Toolbox/ControlMgr/ControlMgr.a
;---------------------------------------------------------------------------------------------------
GetMaxCtl:
        MOVEQ     #22,D0                            ; 22 is contrlMax
        BRA.S     GETCTLVALUE_CONT
;---------------------------------------------------------------------------------------------------
; SetCtlValue                                                                               $00D43A
;
; PROCEDURE SetCtlValue (theControl: ControlHandle; theValue: INTEGER).
; Pins the value to min and max. A value that changed redraws with
; inThumb ($81) as the part, which moves the indicator.
;
; In:    4(SP).W  the value, then the control
; Out:   contrlValue. 6 bytes of arguments are removed
; Uses:  D0, D1, A0, A3, and the CDEF
; Doc:   Inside Macintosh Vol I, The Control Manager, SetCtlValue
; Apple: Toolbox/ControlMgr/ControlMgr.a
;---------------------------------------------------------------------------------------------------
SetCtlValue:
        MOVEQ     #18,D0                            ; 18 is contrlValue
SETCTLVALUE_CONT:
        MOVE.L    A3,-(SP)
        MOVEA.L   $A(SP),A3
        MOVE.W    8(SP),D1
        MOVEA.L   (A3),A0
        CMP.W     0(A0,D0.W),D1
        BEQ.S     SETCTLVALUE_OK
        MOVE.W    D1,0(A0,D0.W)
        MOVE.W    contrlValue(A0),D1                ; keep the value between min and max
        CMP.W     contrlMin(A0),D1
        BGE.S     SETCTLVALUE_NO
        MOVE.W    contrlMin(A0),D1
SETCTLVALUE_NO:
        CMP.W     contrlMax(A0),D1
        BLE.S     SETCTLVALUE_NO_2
        MOVE.W    contrlMax(A0),D1
SETCTLVALUE_NO_2:
        MOVE.W    D1,contrlValue(A0)                ; the value may have been pinned
        MOVE.W    #$0081,D1                         ; inThumb. Message 0 redraws the indicator
        BSR.W     NEWCONTROL_CONT_6
SETCTLVALUE_OK:
        MOVEA.L   (SP)+,A3
        BRA.W     HILITECONTROL_CONT_2
;---------------------------------------------------------------------------------------------------
; SetMinCtl                                                                                 $00D47C
;
; PROCEDURE SetCtlMin (theControl: ControlHandle; minValue: INTEGER).
; The value is pinned again, and a change redraws the indicator.
;
; In:    4(SP).W  the minimum, then the control
; Out:   contrlMin and possibly contrlValue. 6 bytes are removed
; Uses:  D0, D1, A0, A3, and the CDEF
; Doc:   Inside Macintosh Vol I, The Control Manager, SetCtlMin
; Apple: Toolbox/ControlMgr/ControlMgr.a
;---------------------------------------------------------------------------------------------------
SetMinCtl:
        MOVEQ     #20,D0                            ; 20 is contrlMin
        BRA.S     SETCTLVALUE_CONT
;---------------------------------------------------------------------------------------------------
; SetMaxCtl                                                                                 $00D480
;
; PROCEDURE SetCtlMax (theControl: ControlHandle; maxValue: INTEGER).
; The value is pinned again, and a change redraws the indicator.
;
; In:    4(SP).W  the maximum, then the control
; Out:   contrlMax and possibly contrlValue. 6 bytes are removed
; Uses:  D0, D1, A0, A3, and the CDEF
; Doc:   Inside Macintosh Vol I, The Control Manager, SetCtlMax
; Apple: Toolbox/ControlMgr/ControlMgr.a
;---------------------------------------------------------------------------------------------------
SetMaxCtl:
        MOVEQ     #22,D0                            ; 22 is contrlMax
        BRA.S     SETCTLVALUE_CONT
;---------------------------------------------------------------------------------------------------
; TestControl                                                                               $00D484
;
; FUNCTION TestControl (theControl: ControlHandle; thePoint: Point):
; INTEGER. Returns 0 when the control is hidden or inactive (hilite
; 255). Otherwise message 1 asks the CDEF which part contains the point.
;
; In:    4(SP).L  the point, then the control
; Out:   the part. 8 bytes of arguments are removed
; Uses:  D0, D1, A0, A3, and the CDEF
; Doc:   Inside Macintosh Vol I, The Control Manager, TestControl
; Apple: Toolbox/ControlMgr/ControlMgr.a
;---------------------------------------------------------------------------------------------------
TestControl:
        MOVE.L    A3,-(SP)
        MOVEA.L   $C(SP),A3
        MOVEA.L   (A3),A0
        CLR.W     $10(SP)                           ; the result word, so far 0
        MOVE.B    contrlVis(A0),D1                  ; hidden
        BEQ.S     TESTCONTROL_FOUND
        CMPI.B    #$FF,contrlHilite(A0)             ; 255: inactive
        BEQ.S     TESTCONTROL_FOUND
        MOVE.L    8(SP),D1
        MOVEQ     #1,D0                             ; message 1, the point
        BSR.W     NEWCONTROL_FOUND
        MOVE.W    D0,$10(SP)
TESTCONTROL_FOUND:
        MOVEA.L   (SP)+,A3
        BRA.W     MOVECONTROL_CONT
;---------------------------------------------------------------------------------------------------
; DragControl                                                                               $00D4B2
;
; PROCEDURE DragControl (theControl; startPt: Point; limitRect,
; slopRect: Rect; axis: INTEGER). Clears DragFlag, so this is a drag
; of the whole control. TrackControl calls the continuation with
; DragFlag set, for the indicator.
;
; Message 7 lets the CDEF drag it. A nonzero result means it did.
; Otherwise the CDEF builds a region (message 2) and DragTheRgn moves
; the outline. A whole-control drag with a real delta calls MoveControl.
; A thumb drag leaves the delta in D1 and does not move the control.
; The outside-slop result $8000 is turned into no delta.
;
; In:    8(A6).W  axis, then slopRect, limitRect, startPt, control
; Out:   D1.L  the delta for the internal caller. 18 bytes are removed
; Uses:  D0-D4, A0-A5, and the CDEF
; Doc:   Inside Macintosh Vol I, The Control Manager, DragControl
; Apple: Toolbox/ControlMgr/ControlMgr.a
;---------------------------------------------------------------------------------------------------
DragControl:
        CLR.W     DragFlag                          ; a whole control, not a thumb
DRAGCONTROL_CONT:
        LINK.W    A6,#0
        MOVEM.L   D3-D4/A3-A4,-(SP)
        MOVEM.L   $E(A6),D3-D4/A3
        BSR.W     DRAGCONTROL_CONT_2
        MOVE.W    DragFlag,D1                       ; D1 is DragFlag, the parameter of message 7
        MOVEQ     #7,D0
        BSR.W     NEWCONTROL_FOUND
        TST.W     D0
        BNE.S     DRAGCONTROL_EXIT                  ; nonzero: the CDEF did the drag
        JSR       PAINTBEHIND_EMPTY(PC)             ; a new region, left on the stack
        TST.W     DragFlag
        SNE.B     (SP)                              ; DragFlag sets the high byte of that handle
        MOVE.L    (SP),D1
        MOVEQ     #2,D0                             ; message 2 fills the region. The high byte is the flag
        BSR.W     NEWCONTROL_FOUND
        CLR.B     (SP)                              ; the handle is valid again
        MOVEA.L   (SP)+,A4
        MOVEM.L   D3-D4/A4-A5,-(SP)                 ; A5 only reserves the result long
        MOVE.L    $A(A6),-(SP)
        MOVE.W    8(A6),-(SP)
        MOVE.L    CurDragAction,-(SP)
        TST.W     DragFlag
        BNE.S     DRAGCONTROL_OK
        CLR.L     (SP)                              ; DragFlag is clear: pass no action
DRAGCONTROL_OK:
        _DragTheRgn
        MOVE.L    A4,-(SP)
        _DisposRgn
        MOVE.L    (SP)+,D3
        BEQ.S     DRAGCONTROL_DONE
        CMPI.W    #$8000,D3                         ; released outside the slop rectangle
        BNE.S     DRAGCONTROL_NO
DRAGCONTROL_EXIT:
        MOVEQ     #0,D3                             ; no move
        BRA.S     DRAGCONTROL_DONE
DRAGCONTROL_NO:
        TST.W     DragFlag                          ; a thumb drag does not move the whole control
        BNE.S     DRAGCONTROL_DONE
        MOVEA.L   (A3),A0
        MOVE.L    contrlRect(A0),D0                 ; top and left
        ADD.W     D3,D0
        SWAP      D0
        SWAP      D3
        ADD.W     D3,D0
        SWAP      D0
        MOVE.L    A3,-(SP)
        MOVE.L    D0,-(SP)
        _MoveControl                                ; MoveControl(h, v) from the new top and left
DRAGCONTROL_DONE:
        _SetPort
        MOVE.L    D3,D1                             ; the delta comes back in D1
        MOVEM.L   (SP)+,D3-D4/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$0012,SP                         ; control, point, two rects and the axis
        JMP       (A0)
;---------------------------------------------------------------------------------------------------
; DRAGCONTROL_CONT_2                                                                        $00D546
;
; Saves the current port under the return address and sets the port
; to the control's window. The matching _SetPort restores it.
;
; In:    A3.L  the control
; Out:   the owner's port is current. The old port is on the stack
; Uses:  D2, A0
; Apple: Toolbox/ControlMgr/ControlMgr.a
;---------------------------------------------------------------------------------------------------
DRAGCONTROL_CONT_2:
        MOVE.L    (SP)+,D2
        SUBQ.W    #4,SP
        MOVE.L    SP,-(SP)                          ; the caller's port, under the return address
        _GetPort
        MOVE.L    D2,-(SP)
        MOVEA.L   (A3),A0
        MOVE.L    contrlOwner(A0),-(SP)             ; the control's window
        _SetPort
        RTS
;---------------------------------------------------------------------------------------------------
; TrackControl                                                                              $00D55A
;
; FUNCTION TrackControl (theControl: ControlHandle; startPt: Point;
; actionProc: ProcPtr): INTEGER. Follows the mouse until the button
; comes up and returns the part, or 0.
;
; An odd actionProc is a flag. When that flag is set and contrlAction
; is a real proc, the proc is contrlAction. When both are odd, message
; 8 (autoTrack) runs instead of a proc. An even actionProc is called
; as itself.
;
; A part with bit 7 set is the thumb. Message 6 asks the CDEF for the
; limit rect, the slop rect and the axis. DragControl then runs with
; DragFlag set. A nonzero delta sends message 5 so the CDEF can move
; the indicator. Any other part is hilited while the mouse is in it,
; and the action runs once per pass.
;
; In:    8(A6).L  the action, $C(A6).L  the point, $10(A6).L  the control
; Out:   $14(A6).W  the part. 12 bytes of arguments are removed
; Uses:  D0-D4, A0-A5, and the CDEF
; Doc:   Inside Macintosh Vol I, The Control Manager, TrackControl
; Apple: Toolbox/ControlMgr/ControlMgr.a
;---------------------------------------------------------------------------------------------------
TrackControl:
        LINK.W    A6,#-$1C
        MOVEM.L   D3/A3,-(SP)
        MOVEA.L   $10(A6),A3
        MOVE.L    $C(A6),-8(A6)                     ; the start point
        BSR.S     DRAGCONTROL_CONT_2
        MOVEQ     #0,D3
TRACKCONTROL_LOOP:
        MOVE.L    A3,-(SP)
        CLR.W     -(SP)
        MOVE.L    A3,-(SP)
        MOVE.L    -8(A6),-(SP)
        _TestControl
        TST.W     D3
        BNE.S     TRACKCONTROL_NO
        MOVE.W    (SP),D3
        TST.B     D3                                ; bit 7 set: this part is the thumb
        BPL.S     TRACKCONTROL_NO_2
        BRA.S     TRACKCONTROL_OK
TRACKCONTROL_NO:
        CMP.W     (SP),D3
        BEQ.S     TRACKCONTROL_NO_2
        CLR.W     (SP)
TRACKCONTROL_NO_2:
        MOVE.W    (SP),$14(A6)
        _HiliteControl
        MOVE.L    8(A6),D0                          ; the action argument
        BEQ.S     TRACKCONTROL_EMPTY
        BTST.B    #0,D0                             ; an odd address is a flag, not a proc
        BEQ.S     TRACKCONTROL_NO_3
        MOVEA.L   (A3),A0
        MOVE.L    contrlAction(A0),D0               ; the control's own action
        BEQ.S     TRACKCONTROL_EMPTY
        BTST.B    #0,D0
        BEQ.S     TRACKCONTROL_NO_3
        MOVEQ     #8,D0                             ; both odd: message 8, autoTrack
        MOVE.W    $14(A6),D1
        BSR.W     NEWCONTROL_FOUND
        BRA.S     TRACKCONTROL_EMPTY
TRACKCONTROL_NO_3:
        MOVE.L    A3,-(SP)
        MOVE.W    $14(A6),-(SP)
        MOVEA.L   D0,A0
        JSR       (A0)
TRACKCONTROL_EMPTY:
        PEA       -8(A6)
        _GetMouse
        CLR.W     -(SP)
        _WaitMouseUp
        TST.B     (SP)+
        BNE.S     TRACKCONTROL_LOOP
        MOVE.L    A3,-(SP)
        CLR.W     -(SP)
        _HiliteControl
TRACKCONTROL_EXIT:
        _SetPort
        MOVEM.L   (SP)+,D3/A3
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000C,SP
        JMP       (A0)
TRACKCONTROL_OK:
        MOVE.W    (SP)+,$14(A6)                     ; the part is the function result
        ADDQ.W    #4,SP
        LEA       -$1C(A6),A0
        MOVE.L    $C(A6),(A0)                       ; the start point, for the CDEF to build on
        MOVE.L    A0,D1
        MOVEQ     #6,D0                             ; message 6. The CDEF fills the drag rects
        BSR.W     NEWCONTROL_FOUND
        ST.B      DragFlag                          ; DragFlag: this drag is the indicator
        MOVE.L    8(A6),D0
        BTST.B    #0,D0                             ; an odd action means: use contrlAction
        BEQ.S     TRACKCONTROL_OK_2
        MOVEA.L   (A3),A0
        MOVE.L    contrlAction(A0),D0
        BTST.B    #0,D0
        BEQ.S     TRACKCONTROL_OK_2
        MOVEQ     #0,D0                             ; both odd: no action during the drag
TRACKCONTROL_OK_2:
        MOVE.L    D0,CurDragAction
        MOVE.L    A3,-(SP)
        MOVE.L    $C(A6),-(SP)
        LEA       -$1C(A6),A0
        MOVE.L    A0,-(SP)
        PEA       8(A0)                             ; slop rect, 8 bytes after the limit rect
        MOVE.W    $10(A0),-(SP)                     ; the axis word, 16 bytes after the limit rect
        BSR.W     DRAGCONTROL_CONT
        TST.L     D1                                ; D1 is the drag delta
        BEQ.S     TRACKCONTROL_NO_4
        MOVEQ     #5,D0                             ; message 5: the thumb moved
        BSR.W     NEWCONTROL_FOUND
        BRA.S     TRACKCONTROL_EXIT
TRACKCONTROL_NO_4:
        CLR.W     $14(A6)                           ; no drag: no part
        BRA.S     TRACKCONTROL_EXIT
;---------------------------------------------------------------------------------------------------
; DrawControls                                                                              $00D648
;
; PROCEDURE DrawControls (theWindow: WindowPtr). Draws each visible
; control, from the front of the list to the back. The pen is normal
; for the drawing and restored afterwards.
;
; In:    8(A6).L  the window
; Out:   the controls. The argument is removed
; Uses:  D0, D1, A0, A3, and the CDEF
; Doc:   Inside Macintosh Vol I, The Control Manager, DrawControls
; Apple: Toolbox/ControlMgr/ControlMgr.a
;---------------------------------------------------------------------------------------------------
DrawControls:
        LINK.W    A6,#-$18
        MOVE.L    A3,-(SP)
        MOVEA.L   8(A6),A3
        SUBQ.W    #4,SP
        MOVE.L    SP,-(SP)
        _GetPort
        MOVE.L    A3,-(SP)
        _SetPort
        PEA       -$18(A6)
        MOVE.L    (SP),-(SP)
        _GetPenState
        _PenNormal
        MOVE.L    wControlList(A3),D0               ; the first control
        BEQ.S     UPDTCONTROL_EXIT
UPDTCONTROL_BODY:
        MOVEA.L   D0,A3
        MOVEA.L   (A3),A0
        TST.B     contrlVis(A0)                     ; skip a hidden control
        BEQ.S     UPDTCONTROL_LOOP
        MOVEQ     #0,D1                             ; the whole control
        BSR.W     NEWCONTROL_CONT_6
UPDTCONTROL_LOOP:
        MOVEA.L   (A3),A0
        MOVE.L    (A0),D0                           ; the next control. 0 ends the list
        BNE.S     UPDTCONTROL_BODY
UPDTCONTROL_EXIT:
        _SetPenState
        _SetPort
        MOVEA.L   (SP)+,A3
        UNLK      A6
        MOVE.L    (SP)+,(SP)
        RTS
;---------------------------------------------------------------------------------------------------
; DRAWCONTROLS_CONT_2                                                                       $00D68E
;
; Unlinks the control in A0 from the list whose head address is A1.
; The first long of a control is the next one. A missing control
; leaves D0 as -1.
;
; In:    A0.L  the control. A1.L  the address of the list head
; Out:   D0.L  0 when it was unlinked, -1 when it was not there
; Uses:  A2, A3. D1 is saved
; Apple: Toolbox/ControlMgr/ControlMgr.a
;---------------------------------------------------------------------------------------------------
DRAWCONTROLS_CONT_2:
        MOVEM.L   D1/A2-A3,-(SP)
        MOVEQ     #-1,D0
        TST.L     (A1)
        BEQ.S     DRAWCONTROLS_FOUND
        MOVEA.L   (A1),A2
        MOVEA.L   A1,A3
        BRA.S     DRAWCONTROLS_CONT_3
DRAWCONTROLS_NEXT:
        MOVEA.L   (A2),A3
        MOVEA.L   (A3),A2
        MOVE.L    A2,D1
        BEQ.S     DRAWCONTROLS_FOUND
DRAWCONTROLS_CONT_3:
        CMPA.L    A0,A2
        BNE.S     DRAWCONTROLS_NEXT                 ; not this control
        MOVEA.L   (A2),A2                           ; the record. Its first long is the next control
        MOVE.L    (A2),(A3)                         ; that next control overwrites the link
        MOVEQ     #0,D0
DRAWCONTROLS_FOUND:
        MOVEM.L   (SP)+,D1/A2-A3
        RTS
;---------------------------------------------------------------------------------------------------
; FindControl                                                                               $00D6B6
;
; FUNCTION FindControl (thePoint: Point; theWindow: WindowPtr;
; VAR theControl: ControlHandle): INTEGER. Returns 0 when the window
; is invisible, the point is outside its portRect, or no control hits.
; Inactive controls (hilite 255) are skipped. Message 1 tests the rest.
;
; The walk does not stop at the first hit. New controls are inserted
; at the front, so the hit that remains is the one furthest back.
;
; In:    8(A6).L  the VAR, $C(A6).L  the window, $10(A6).L  the point
; Out:   $14(A6).W  the part, and the VAR control. 12 bytes are removed
; Uses:  D0-D3, A0, A1, A3, and the CDEF
; Doc:   Inside Macintosh Vol I, The Control Manager, FindControl
; Apple: Toolbox/ControlMgr/ControlMgr.a
;---------------------------------------------------------------------------------------------------
FindControl:
        LINK.W    A6,#-4
        MOVEM.L   D2-D3/A3,-(SP)
        LEA       8(A6),A0
        MOVEA.L   (A0)+,A1
        CLR.L     (A1)                              ; the VAR control, so far NIL
        MOVEA.L   (A0)+,A3                          ; the window
        MOVE.L    (A0)+,D3                          ; the point
        CLR.W     (A0)                              ; the result, so far 0
        MOVE.L    SP,-(SP)
        _GetPort
        MOVE.L    A3,-(SP)
        _SetPort
        TST.B     wVisible(A3)                      ; an invisible window has no control
        BEQ.W     TRACKCONTROL_EXIT
        CLR.W     -(SP)
        MOVE.L    D3,-(SP)
        PEA       portRect(A3)                      ; the window's contents
        _PtInRect
        TST.B     (SP)+
        BEQ.W     TRACKCONTROL_EXIT
        MOVE.L    wControlList(A3),D0               ; the first control
        BEQ.W     TRACKCONTROL_EXIT
        MOVEA.L   D0,A3
FINDCONTROL_NEXT:
        MOVEA.L   (A3),A0
        CMPI.B    #$FF,contrlHilite(A0)             ; 255: inactive, skip it
        BEQ.S     FINDCONTROL_SKIP
        CLR.W     -(SP)
        MOVE.L    A3,-(SP)
        MOVE.L    D3,-(SP)                          ; the point
        _TestControl
        MOVE.W    (SP)+,D0
        BNE.S     FINDCONTROL_FOUND
FINDCONTROL_SKIP:
        MOVEA.L   (A3),A0
        MOVEA.L   (A0),A3                           ; the next control
        MOVE.L    A3,D0
        BNE.S     FINDCONTROL_NEXT
        BRA.W     TRACKCONTROL_EXIT
FINDCONTROL_FOUND:
        MOVEA.L   8(A6),A0
        MOVE.L    A3,(A0)                           ; the control
        MOVE.W    D0,$14(A6)                        ; the part
        BRA.S     FINDCONTROL_SKIP                  ; the walk goes on, so a later hit replaces this one
