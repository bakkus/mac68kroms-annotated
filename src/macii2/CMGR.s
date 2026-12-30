; CMGR.s
; Control Manager (Toolbox/ControlMgr/ControlMgr.a)
; $011C36-$012296
;
; The Control Manager keeps the controls of a window, for example buttons, check boxes and scroll
; bars. It does not know how a control looks. A control definition, a resource of the type 'CDEF',
; draws the control and finds its parts. The Dialog Manager uses these traps for the controls in a
; dialog, and _CloseWindow disposes of the controls of its window with _KillControls. GetNewControl,
; which makes a control from a resource, is in GMGR.s.
;
; THE CONTROL. A control is a relocatable block. The title is at its end, thus SetCTitle changes the
; size of the block:
;
;     0      the handle of the next control of the window, or 0
;     4      contrlOwner, the window
;     8      contrlRect, in the coordinates of the window
;     $10    contrlVis: 0 = hidden, other = visible
;     $11    contrlHilite: 0 = no highlight, 254 or 255 = not active, other = a part code
;     $12    contrlValue, contrlMin and contrlMax, a word each
;     $18    contrlDefHandle: the handle of the CDEF
;     $1C    contrlData, for the CDEF. A scroll bar keeps the region of its indicator here
;     $20    contrlAction: TrackControl uses this actionProc if its argument is an odd number
;     $24    contrlRFcon, a value for the program
;     $28    contrlTitle, a Pascal string
;
; THE LIST. The field wControlList of a window has the first control. NewControl puts a control at
; the start, thus the first control is the newest. DrawControls goes from the start to the end, and
; if 2 controls overlap, the older one is on top. FindControl agrees with this. If more than one
; active control has the point, it gives the last one in the list.
;
; COLORS. The record of a control has no field for colors. They are in an auxiliary record, and the
; variable AuxCtlHead starts the list of these records:
;
;     0      the handle of the next record, or 0
;     4      the control, or 0 in the default record
;     8      acCTable, the color table: a color for the frame, the body, the text and the indicator
;     $E     acReserved, 1 byte: the variant, but only for 32-bit addresses
;
; The last record is the default record. InitWindows makes it, with the table 'cctb' 0. A control
; that has no record gets the colors of the default record. _SetCtlColor makes a record for such a
; control, if the new table is not that of the default record. GetNewControl calls it for a 'cctb'
; with the ID of the 'CNTL', and the Dialog Manager calls it for colors in an 'ictb'. DisposeControl
; calls it with the default table, and this removes the record from the list. _SetCtlColor and
; _GetAuxCtl are in WMGR.s. The CDEFs of the ROM call _GetAuxCtl and draw with the colors of the
; table.
;
; THE VARIANT. One CDEF can draw more than one type of control. The low 4 bits of the definition ID
; are the variant, which selects the type. The other bits are the ID of the CDEF. With 24-bit
; addresses, the variant is in the high byte of contrlDefHandle. A 32-bit address uses this byte.
; Thus, if MMU32bit is not 0, NewControl makes an auxiliary record and puts the variant there.
; GETCVARIANT, the trap _GetCVariant, reads the correct place.
;
; THE DEFINITION. CallControl sends a message to the CDEF. It makes the window the current port,
; loads the CDEF if necessary, and locks it for the call. CallDControl sends the draw message, but
; only if the control is visible. The files are _CDEF_0_.s and _CDEF_1_.s.
;
;     0      drawCtlMsg    draw the control or a part of it    CallDControl
;     1      hitCtlMsg     find the part at a point            TestControl
;     2      calcCtlMsg    calculate the region                EraseControl, DragCon1
;     3      newCtlMsg     set up contrlData                   NewControl
;     4      dispCtlMsg    release contrlData                  DisposeControl
;     5      posCtlMsg     the indicator moved: set the value  TrackControl
;     6      thumbCtlMsg   give the limits for the indicator   TrackControl
;     7      dragCtlMsg    do the full drag                    DragCon1
;     8      trackCtlMsg   do the work of an actionProc        TrackControl
;
; CDEF 0 has code only for the messages 0 to 2. CDEF 1 has no code for 7 and 8.
;
; HOW A CONTROL CHANGES. MoveControl, SizeControl and SetCTitle hide a visible control, change the
; record, and show the control again. To hide a control, EraseControl erases its region and adds it
; to the update region of the window. HiliteControl and SetCtlValue do not hide the control. If the
; new number is not the same as the old one, they send the draw message, with a part code, 254
; or 255.
;
; HOW TRACKCONTROL WORKS. The first part that the mouse is in selects one of 2 paths. An indicator
; has a part code of 128 or more:
;
;     usual part    The loop highlights the part only when the mouse is in it. Each time, it calls
;                   the actionProc, if there is one, with the control and the part code. The code
;                   is 0 if the mouse is not in the part.
;     indicator     The CDEF gives the limits. If it does not do the drag itself, DragTheRgn of the
;                   Window Manager moves an outline, and calls the actionProc without arguments. If
;                   the outline moved, the CDEF calculates the new value from the distance.
;
; DragCon1 does the drag for DragControl and for an indicator. DragFlag tells which of
; them it is, and CurDragAction has the actionProc for the indicator. The Window Manager also uses
; DragFlag, to tell BringToFront not to paint.
;
; FAULTS. NewControl, CallControl, DragCon1, TrackControl, DisposeControl and SetCTitle
; have faults.

;---------------------------------------------------------------------------------------------------
; NewControl                                                                                $011C36
;
; _NewControl: makes a control and puts it at the start of the control list of its window. Then the
; control definition (a 'CDEF' resource) gets the message to make its data, and it draws the control
; if the control is visible. The definition ID has 2 parts: ID / 16 is the number of the 'CDEF', and
; the low 4 bits are the variant.
;
; The variant goes into the high byte of the handle of the 'CDEF'. In 32-bit mode that byte is a
; part of the address. The control then gets an auxiliary record, and the variant goes into the
; reserved byte of that record. GetCVariant reads the correct place.
;
; This 32-bit part has a fault: _SetCtlColor makes a new block, and the control can move. A2 keeps
; the address from before, and the subsequent instructions write the owner, the rectangle and the
; visible flag there. This has no effect in 24-bit mode, because the routine then makes no auxiliary
; record.
;
; In:    4(SP).L  reference value
;        8(SP).W  definition ID
;        $A(SP).W  maximum, then $C(SP).W the minimum, $E(SP).W the value
;        $10(SP).B  is the control visible?
;        $12(SP).L  pointer to the title
;        $16(SP).L  pointer to the rectangle, in window coordinates
;        $1A(SP).L  window
; Out:   $1E(SP).L  control handle
; Uses:  D0, D2, A0, A1, and what the control definition and ResErrProc change
; Name:  Apple, ControlMgr.a:287
; Apple: Toolbox/ControlMgr/ControlMgr.a:287-419. In 1994 the routine reads the address again after
;        _SetCtlColor
; Map:   MMGREND, CMGR and NEWCONTROL
;---------------------------------------------------------------------------------------------------
NewControl:
CMGR:
        LINK.W    A6,#0
        MOVEM.L   D1/A2-A4,-(SP)
        ; A4 goes down through the arguments from the result on. This is their sequence on the
        ; stack.
        LEA       ncResult(A6),A4
        ; Make the control record. The title is at its end, thus its size changes with the length of
        ; the title. There is no test for an error from _NewHandle. Without memory, the
        ; control list of the window becomes empty.
        MOVEQ     #contrlSize+1,D0              ; the record and the length byte
        MOVEQ     #0,D1
        MOVEA.L   ncTitle(A6),A0
        MOVE.B    (A0),D1
        ADD.L     D1,D0
        _NewHandle
        MOVEA.L   A0,A3                         ; A3 = control handle
        MOVE.L    A0,(A4)                       ; the result
        MOVEA.L   (A3),A2
        TST.B     MMU32bit
        BEQ.S     NewControl.link               ; 24 bits: no auxiliary record
        ; 32 bits: make an auxiliary record with the default color table.
        SF        contrlVis(A2)                 ; hidden: _SetCtlColor must not draw it
        MOVE.L    A3,-(SP)
        MOVE.L    #-1,-(SP)                     ; -1 = the default colors, in a new record
        _SetCtlColor
        ; Put the control at the start of the list of the window.
NewControl.link:
        MOVEA.L   -(A4),A1                      ; window
        MOVE.L    A1,contrlOwner(A2)
        MOVE.L    wControlList(A1),(A2)         ; the control that was the first becomes the next
        MOVE.L    A3,wControlList(A1)
        LEA       contrlRect(A2),A1
        MOVEA.L   -(A4),A0                      ; the rectangle
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0),(A1)
        ; _SetCTitle hides the control before its work if contrlVis is not 0. Thus contrlVis must be
        ; 0 here.
        CLR.B     contrlVis(A2)
        MOVE.L    A3,-(SP)
        MOVE.L    -(A4),-(SP)                   ; title
        _SetCTitle
        MOVEA.L   (A3),A2                       ; the record can be at a new address
        LEA       contrlVis(A2),A0
        SUBQ.W    #2,A4                         ; the Boolean is in the high byte of its word
        TST.B     (A4)
        SNE       (A0)+                         ; contrlVis
        CLR.B     (A0)+                         ; contrlHilite: all parts active
        MOVE.W    -(A4),(A0)+                   ; value
        MOVE.W    -(A4),(A0)+                   ; minimum
        MOVE.W    -(A4),(A0)+                   ; maximum
        ; Get the control definition. If the resource is not there, try again with 'CDEF' 0, the
        ; buttons. If this also gives no handle, the loop does not end.
        MOVE.W    -(A4),D0                      ; definition ID
        LSR.W     #4,D0                         ; resource ID of the 'CDEF'
NewControl.GetCDefProc:
        SUBQ.W    #4,SP                         ; space for the handle
        MOVE.L    #'CDEF',-(SP)
        MOVE.W    D0,-(SP)
        MOVE.W    #-1,RomMapInsert              ; look also in the ROM resources
        _GetResource
        MOVEQ     #0,D0                         ; 'CDEF' 0 for one more try
        MOVEA.L   (A3),A0
        LEA       contrlDefHandle(A0),A0
        MOVE.L    (SP)+,(A0)
        BEQ.S     NewControl.GetCDefProc        ; not found
        MOVE.W    (A4),D0                       ; definition ID again
        ANDI.W    #$F,D0                        ; the variant
        TST.B     MMU32bit
        BEQ.S     NewControl.bits24             ; 24 bits
        ; 32 bits: write the variant into the auxiliary record.
        MOVE.L    A0,-(SP)
        MOVE.L    D0,-(SP)
        SUBQ.W    #6,SP                         ; space for the record handle and for the Boolean result
        MOVE.L    A3,-(SP)
        PEA       6(SP)                         ; address of that space
        _GetAuxCtl
        ADDQ.W    #2,SP                         ; ignore the Boolean
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A0),A0
        MOVE.L    (SP)+,D0
        MOVE.B    D0,acReserved(A0)
        MOVEA.L   (SP)+,A0
        BRA.S     NewControl.data
NewControl.bits24:
        MOVE.B    D0,(A0)                       ; it goes into the high byte of the handle
NewControl.data:
        ADDQ.W    #4,A0
        CLR.L     (A0)+                         ; contrlData
        CLR.L     (A0)+                         ; contrlAction
        MOVE.L    -(A4),(A0)+                   ; contrlRfCon
        MOVEQ     #newCtlMsg,D0                 ; the definition sets up its data
        BSR.S     CallControl
        TST.B     ncVisible(A6)
        BEQ.S     NewControl.NCDone             ; hidden
        MOVEQ     #0,D1                         ; draw all parts
        BSR.S     CallDControl
NewControl.NCDone:
        MOVEM.L   (SP)+,D1/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$1A,SP                       ; remove the 26 bytes of arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; CallDControl                                                                              $011D12
;
; Draws a control if it is not hidden. It sends the draw message to the control definition.
;
; In:    D1.W  part to draw, or 0 for all the control. The definition also gets the high word
;        A3.L  control handle
; Out:   none
; Uses:  D0-D2, A0, A1, and what the control definition and ResErrProc change
; Name:  Apple, ControlMgr.a:430
; Apple: Toolbox/ControlMgr/ControlMgr.a:430-434
;---------------------------------------------------------------------------------------------------
CallDControl:
        MOVEQ     #drawCtlMsg,D0
        MOVEA.L   (A3),A0
        TST.B     contrlVis(A0)
        ; The routine goes on into CallControl.
        BEQ.S     NoDControl                    ; hidden

;---------------------------------------------------------------------------------------------------
; CallControl                                                                               $011D1C
;
; Sends a message to the definition of a control and gives back its result. The window of the
; control is the current port during the call. The definition is a resource that the system can
; purge, thus the routine loads it again if necessary and locks it for the call.
;
; In:    D0.W  message
;        D1.L  parameter of the message. The high word of a part code or of DragFlag is not always 0
;        A3.L  control handle
; Out:   D0.L  result of the definition
; Uses:  D0-D2, A0, A1, and what the control definition and ResErrProc change
; Name:  Apple, ControlMgr.a:451
; Apple: Toolbox/ControlMgr/ControlMgr.a:451-516
;---------------------------------------------------------------------------------------------------
CallControl:
        BSR.W     OwnerPort                     ; save the port on the stack, and set the port of the control
        CLR.L     -(SP)                         ; space for the result
        ; The arguments of the definition: variant, control, message, parameter.
        CLR.W     -(SP)                         ; space for the variant
        MOVE.L    A3,-(SP)
        MOVE.W    D0,-(SP)
        MOVE.L    D1,-(SP)
        SUBQ.W    #2,SP                         ; space for the result of GetCVariant
        MOVE.L    A3,-(SP)
        _GetCVariant
        MOVE.W    (SP)+,$A(SP)                  ; the variant goes into its space
        MOVEA.L   (A3),A0
        MOVE.L    contrlDefHandle(A0),D0
        _StripAddress                           ; remove the variant from the high byte
        MOVEA.L   D0,A0
        TST.L     (A0)                          ; is the code in memory?
        BNE.S     CallControl.RealCDEF          ; yes
        MOVE.L    A0,-(SP)                      ; no: load it again. No test for an error
        _LoadResource
CallControl.RealCDEF:
        _HLock                                  ; the code of the control is in memory
        MOVEA.L   (A0),A0
        JSR       (A0)
        MOVEA.L   (A3),A0
        MOVEA.L   contrlDefHandle(A0),A0
        _HUnlock                                ; also if a call around this one has a lock on the CDEF
        MOVE.L    (SP)+,D0                      ; the result
RPortExit:
        _SetPort
NoDControl:
        RTS

;---------------------------------------------------------------------------------------------------
; GETCVARIANT                                                                               $011D5A
;
; Gets the variant of a control: the low 4 bits of its definition ID. NewControl put it into the
; high byte of the handle of the control definition, or in 32-bit mode into the auxiliary record.
;
; In:    4(SP).L  control handle
; Out:   8(SP).W  variant
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/ControlMgr/ControlMgr.a:528-550
; Map:   GETCVARIANT
;---------------------------------------------------------------------------------------------------
GETCVARIANT:
        MOVEA.L   4(SP),A0
        TST.B     MMU32bit
        BEQ.S     GETCVARIANT.bits24            ; 24 bits
        SUBQ.W    #6,SP                         ; space for the record handle and for the Boolean result
        MOVE.L    A0,-(SP)
        PEA       6(SP)                         ; address of that space
        _GetAuxCtl
        ADDQ.W    #2,SP                         ; ignore the Boolean
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A0),A0
        CLR.W     D0
        MOVE.B    acReserved(A0),D0
        BRA.S     GETCVARIANT.result
GETCVARIANT.bits24:
        MOVEA.L   (A0),A0
        MOVE.B    contrlDefHandle(A0),D0        ; the high byte of the handle
        ANDI.W    #$F,D0
GETCVARIANT.result:
        MOVE.W    D0,8(SP)
        MOVEA.L   (SP)+,A0
        ADDQ.W    #4,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; EraseControl                                                                              $011D90
;
; Erases a control from its window and adds its region to the update region. The control definition
; gives the region. The control is then hidden.
;
; In:    A3.L  control handle
; Out:   none
; Uses:  D0-D2, A0, A1, and what the control definition, ResErrProc and the grafProcs of the port
;        change
; Name:  Apple, ControlMgr.a:557
; Apple: Toolbox/ControlMgr/ControlMgr.a:557-608
;---------------------------------------------------------------------------------------------------
EraseControl:
        BSR.W     OwnerPort                     ; save the port on the stack, and set the port of the control
        ; Only A2-A4 must go on the stack. The space for A1 is the space for the result of _NewRgn.
        MOVEM.L   A1-A4,-(SP)
        _NewRgn
        MOVEA.L   (SP),A4                       ; A4 = the region, and it stays on the stack for _EraseRgn
        MOVEQ     #calcCtlMsg,D0
        MOVE.L    A4,D1
        BCLR      #$1F,D1                       ; high bit 0: the region of the full control, not only the indicator
        BSR.W     CallControl                   ; the definition sets the region
        _EraseRgn
        MOVE.L    A4,-(SP)
        _InvalRgn
        MOVE.L    A4,-(SP)
        _DisposRgn
        MOVEA.L   (A3),A0
        CLR.B     contrlVis(A0)                 ; hidden: _SetCtlColor in DisposeControl does not draw it again
        MOVEM.L   (SP)+,A2-A4
        BRA.S     RPortExit                     ; set the initial port again and return

;---------------------------------------------------------------------------------------------------
; DisposeControl                                                                            $011DBE
;
; _DisposControl: removes a control from the screen and from the list of its window, and releases
; its memory. It also releases the auxiliary record, but not with 32-bit addresses.
;
; In:    4(SP).L  control handle
; Out:   none
; Uses:  D0-D2, A0, A1, and what the control definition, ResErrProc and the grafProcs of the port
;        change
; Apple: Toolbox/ControlMgr/ControlMgr.a:616-724
;---------------------------------------------------------------------------------------------------
DisposeControl:
        MOVE.L    A3,-(SP)
        MOVEA.L   8(SP),A3
        ; A bug: this also erases a hidden control. Its area gets the background pattern, and the
        ;        program must draw it again. A patch of Apple does not make this call for a hidden
        ;        control (ControlMgrPatches.a:81-94).
        BSR.S     EraseControl                  ; also if the control is hidden
        ; Release the auxiliary record: _SetCtlColor removes it if the control gets the default
        ; color table. The arguments of _SetCtlColor go on the stack around the call that finds this
        ; table.
        MOVE.L    A3,-(SP)                      ; for _SetCtlColor
        CLR.L     -(SP)                         ; space for the record handle
        CLR.B     -(SP)                         ; space for the Boolean result
        CLR.L     -(SP)                         ; control 0: the default record
        PEA       6(SP)                         ; address for the record handle
        _GetAuxCtl
        ADDQ.W    #2,SP                         ; ignore the Boolean
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A0),A0
        MOVE.L    acCTable(A0),-(SP)            ; the default color table
        _SetCtlColor
        MOVEA.L   A3,A0                         ; the element to remove
        MOVEA.L   (A3),A1
        MOVEA.L   contrlOwner(A1),A1
        LEA       wControlList(A1),A1           ; the start of the list
        BSR.W     DeleteList
        MOVEQ     #dispCtlMsg,D0                ; the definition releases its data
        BSR.W     CallControl
        MOVEA.L   A3,A0
        _DisposHandle
        BRA.S     CShowDone

;---------------------------------------------------------------------------------------------------
; KillControls                                                                              $011DFC
;
; _KillControls: disposes of all controls of a window. Each time it disposes of the first one, until
; the list is empty.
;
; In:    4(SP).L  window
; Out:   none
; Uses:  D0-D2, A0, A1, and what the control definition, ResErrProc and the grafProcs of the port
;        change
; Apple: Toolbox/ControlMgr/ControlMgr.a:731-744
;---------------------------------------------------------------------------------------------------
KillControls:
        MOVE.L    A3,-(SP)
        MOVEA.L   8(SP),A3
KillControls.KillCLoop:
        MOVE.L    wControlList(A3),D0
        BEQ.S     CShowDone                     ; the list is empty
        MOVE.L    D0,-(SP)
        _DisposControl
        BRA.S     KillControls.KillCLoop

;---------------------------------------------------------------------------------------------------
; DRAWONECONTROL                                                                            $011E0E
;
; _Draw1Control: draws one control if it is not hidden.
;
; In:    4(SP).L  control handle
; Out:   none
; Uses:  D0-D2, A0, A1, and what the control definition and ResErrProc change
; Apple: Toolbox/ControlMgr/ControlMgr.a:751-756
;---------------------------------------------------------------------------------------------------
DRAWONECONTROL:
        MOVE.L    A3,-(SP)
        MOVEA.L   8(SP),A3
        MOVEA.L   (A3),A0
        TST.B     contrlVis(A0)
        BEQ.S     CShowDone                     ; hidden
        BRA.S     ShowCommon                    ; the same as ShowControl after its test

;---------------------------------------------------------------------------------------------------
; ShowControl                                                                               $011E1E
;
; _ShowControl: makes a control visible and draws it. There is no effect if the control is visible
; before the call.
;
; In:    4(SP).L  control handle
; Out:   none
; Uses:  D0-D2, A0, A1, and what the control definition and ResErrProc change
; Apple: Toolbox/ControlMgr/ControlMgr.a:764-786
;---------------------------------------------------------------------------------------------------
ShowControl:
        MOVE.L    A3,-(SP)
        MOVEA.L   8(SP),A3
        MOVEA.L   (A3),A0
        TST.B     contrlVis(A0)
        BNE.S     CShowDone                     ; visible before
        ST        contrlVis(A0)
ShowCommon:
        MOVEQ     #0,D1                         ; all parts
        BSR.W     CallDControl
CShowDone:
        MOVEA.L   (SP)+,A3
        MOVE.L    (SP)+,(SP)                    ; the return address replaces the argument
        RTS

;---------------------------------------------------------------------------------------------------
; HIDECONTROL                                                                               $011E3C
;
; _HideControl: erases a control and makes it not visible. There is no effect if the control is
; hidden before the call.
;
; In:    4(SP).L  control handle
; Out:   none
; Uses:  D0-D2, A0, A1, and what the control definition, ResErrProc and the grafProcs of the port
;        change
; Apple: Toolbox/ControlMgr/ControlMgr.a:793-809
;---------------------------------------------------------------------------------------------------
HIDECONTROL:
        MOVE.L    A3,-(SP)
        MOVEA.L   8(SP),A3
        MOVEA.L   (A3),A0
        TST.B     contrlVis(A0)
        BEQ.S     CShowDone                     ; hidden before
        BSR.W     EraseControl
        BRA.S     CShowDone

;---------------------------------------------------------------------------------------------------
; MoveControl                                                                               $011E50
;
; _MoveControl: moves a control to a new position in its window. A visible control goes off the
; screen first, and the routine then draws it at the new position.
;
; In:    4(SP).W  new top, vertical
;        6(SP).W  new left, horizontal
;        8(SP).L  control handle
; Out:   none
; Uses:  D0-D2, A0, A1, and what the control definition, ResErrProc and the grafProcs of the port
;        change
; Apple: Toolbox/ControlMgr/ControlMgr.a:817-857
;---------------------------------------------------------------------------------------------------
MoveControl:
        MOVEM.L   D3/A3,-(SP)
        MOVEA.L   $10(SP),A3
        MOVEA.L   (A3),A0
        MOVE.B    contrlVis(A0),D3              ; keep contrlVis in D3
        MOVE.L    A3,-(SP)
        _HideControl
        MOVEA.L   (A3),A0
        ADDQ.W    #contrlRect,A0
        MOVE.W    $C(SP),D0                     ; new top
        SUB.W     (A0),D0                       ; vertical distance
        MOVE.W    $E(SP),D1                     ; new left
        SUB.W     left(A0),D1                   ; horizontal distance
        MOVE.L    A0,-(SP)
        MOVE.W    D1,-(SP)
        MOVE.W    D0,-(SP)
        _OffsetRect
DoneMC0:
        ; Show the control again if it was visible. SizeControl also ends here.
        TST.B     D3
        BEQ.S     MoveControl.DoneMC            ; the control was not on the screen
        MOVE.L    A3,-(SP)
        _ShowControl
MoveControl.DoneMC:
        MOVEM.L   (SP)+,D3/A3
EightBytExit:
        ; The exit of routines with 8 bytes of arguments.
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; GetCRefCon                                                                                $011E8E
;
; _GetCRefCon: gets the reference value of a control.
;
; In:    4(SP).L  control handle
; Out:   8(SP).L  reference value
; Uses:  D1, A0, A1
; Apple: Toolbox/ControlMgr/ControlMgr.a:863-870
;---------------------------------------------------------------------------------------------------
GetCRefCon:
        MOVEQ     #contrlRFcon,D1
GetCCommon:
        ; D1 = offset of a long in the control record. GetCtlAction also comes here.
        MOVEA.L   (SP)+,A0
        MOVEA.L   (SP)+,A1                      ; control handle
        MOVEA.L   (A1),A1
        MOVE.L    0(A1,D1.W),(SP)               ; the result goes to the position of the argument
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SetCRefCon                                                                                $011E9C
;
; _SetCRefCon: sets the reference value of a control.
;
; In:    4(SP).L  reference value
;        8(SP).L  control handle
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/ControlMgr/ControlMgr.a:876-884
;---------------------------------------------------------------------------------------------------
SetCRefCon:
        MOVEQ     #contrlRFcon,D1
SetCCommon:
        ; D1 = offset of a long in the control record. SetCtlAction also comes here.
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D0                      ; new value
        MOVEA.L   (SP)+,A1                      ; control handle
        MOVEA.L   (A1),A1
        MOVE.L    D0,0(A1,D1.W)
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; GetCtlAction                                                                              $011EAC
;
; _GetCtlAction: gets the address of the actionProc of a control.
;
; In:    4(SP).L  control handle
; Out:   8(SP).L  address of the actionProc
; Uses:  D1, A0, A1
; Apple: Toolbox/ControlMgr/ControlMgr.a:890-892
;---------------------------------------------------------------------------------------------------
GetCtlAction:
        MOVEQ     #contrlAction,D1
        BRA.S     GetCCommon

;---------------------------------------------------------------------------------------------------
; SetCtlAction                                                                              $011EB0
;
; _SetCtlAction: sets the address of the actionProc of a control.
;
; In:    4(SP).L  address of the actionProc
;        8(SP).L  control handle
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/ControlMgr/ControlMgr.a:898-900
;---------------------------------------------------------------------------------------------------
SetCtlAction:
        MOVEQ     #contrlAction,D1
        BRA.S     SetCCommon

;---------------------------------------------------------------------------------------------------
; SizeControl                                                                               $011EB4
;
; _SizeControl: changes the width and the height of a control. The top left corner stays. A visible
; control goes off the screen first, and the routine then draws it in the new size.
;
; In:    4(SP).W  height
;        6(SP).W  width
;        8(SP).L  control handle
; Out:   none
; Uses:  D0-D2, A0, A1, and what the control definition, ResErrProc and the grafProcs of the port
;        change
; Apple: Toolbox/ControlMgr/ControlMgr.a:907-933
;---------------------------------------------------------------------------------------------------
SizeControl:
        MOVEM.L   D3/A3,-(SP)
        MOVEA.L   $10(SP),A3
        MOVEA.L   (A3),A0
        MOVE.B    contrlVis(A0),D3              ; keep contrlVis in D3
        MOVE.L    A3,-(SP)
        _HideControl
        MOVE.W    $C(SP),D0                     ; height
        MOVE.W    $E(SP),D1                     ; width
        MOVEA.L   (A3),A0
        ADDQ.W    #contrlRect,A0
        ADD.W     (A0)+,D0                      ; bottom = top + height
        ADD.W     (A0)+,D1                      ; right = left + width
        MOVE.W    D0,(A0)+
        MOVE.W    D1,(A0)+
        BRA.S     DoneMC0                       ; go on in MoveControl: show the control again

;---------------------------------------------------------------------------------------------------
; HiliteControl                                                                             $011EDC
;
; _HiliteControl: highlights one part of a control, or makes the full control inactive. The routine
; draws only if the state changes.
;
; In:    4(SP).W  0 = no highlight, 254 or 255 = the control is inactive, other = part code
;        6(SP).L  control handle
; Out:   none
; Uses:  D0-D2, A0, A1, and what the control definition and ResErrProc change
; Apple: Toolbox/ControlMgr/ControlMgr.a:943-970
;---------------------------------------------------------------------------------------------------
HiliteControl:
        MOVE.L    A3,-(SP)
        MOVEA.L   $A(SP),A3
        MOVEA.L   (A3),A0
        MOVEQ     #0,D1
        MOVEQ     #0,D0
        MOVE.B    9(SP),D1                      ; use only the low byte
        MOVE.B    contrlHilite(A0),D0
        CMP.B     D0,D1
        BEQ.S     HiliteControl.DoneHiControl   ; no change
        MOVE.B    D1,contrlHilite(A0)
        ; For the new state 0, the definition draws only the part that had the highlight before.
        ; Thus the other parts do not flicker.
        BNE.S     HiliteControl.draw
        MOVE.W    D0,D1                         ; the part from before. 255 = the full control
HiliteControl.draw:
        BSR.W     CallDControl
HiliteControl.DoneHiControl:
        MOVEA.L   (SP)+,A3
SixBytExit_CMGR:
        ; The exit of routines with 6 bytes of arguments.
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; GetCTitle                                                                                 $011F08
;
; _GetCTitle: copies the title of a control to a string of the caller.
;
; In:    4(SP).L  address for the string
;        8(SP).L  control handle
; Out:   the string
; Uses:  D0, A0, A1
; Apple: Toolbox/ControlMgr/ControlMgr.a:977-995
;---------------------------------------------------------------------------------------------------
GetCTitle:
        MOVE.L    (SP)+,D0
        MOVEA.L   (SP)+,A1                      ; destination for _BlockMove
        MOVEA.L   (SP)+,A0
        MOVE.L    D0,-(SP)                      ; the arguments are off the stack
        MOVEA.L   (A0),A0
        LEA       contrlTitle(A0),A0
        MOVEQ     #0,D0
        MOVE.B    (A0),D0
        ADDQ.L    #1,D0                         ; the length byte also
        _BlockMove
        RTS

;---------------------------------------------------------------------------------------------------
; SetCTitle                                                                                 $011F20
;
; _SetCTitle: gives a control a new title and draws the control again if it is visible. The record
; gets a new size, because the title is at its end. There is no test for an error from
; _SetHandleSize: if memory is full, the copy writes after the end of the record. A subsequent
; source of Apple has this test (ControlMgr.a:1024).
;
; In:    4(SP).L  pointer to the new title
;        8(SP).L  control handle
; Out:   none
; Uses:  D0-D2, A0, A1, and what the control definition, ResErrProc and the grafProcs of the port
;        change
; Apple: Toolbox/ControlMgr/ControlMgr.a:1001-1051
;---------------------------------------------------------------------------------------------------
SetCTitle:
        MOVEM.L   D3/A3-A4,-(SP)
        MOVEA.L   $14(SP),A3
        MOVEA.L   (A3),A0
        MOVE.B    contrlVis(A0),D3              ; keep contrlVis in D3
        MOVE.L    A3,-(SP)
        _HideControl
        MOVEA.L   $10(SP),A4                    ; new title
        MOVEQ     #0,D0
        MOVE.B    (A4),D0
        MOVE.L    D0,-(SP)                      ; keep its length
        ADDI.W    #contrlSize+1,D0              ; the record, the length byte and the title
        MOVEA.L   A3,A0
        _SetHandleSize
        MOVE.L    (SP)+,D0
        MOVEA.L   A4,A0
        MOVEA.L   (A3),A1
        LEA       contrlTitle(A1),A1
        ADDQ.W    #1,D0                         ; the length byte also
        _BlockMove
        TST.B     D3
        BEQ.S     SetCTitle.DoneSetCString      ; the control was not on the screen
        MOVE.L    A3,-(SP)
        _ShowControl
SetCTitle.DoneSetCString:
        MOVEM.L   (SP)+,D3/A3-A4
        BRA.W     EightBytExit

;---------------------------------------------------------------------------------------------------
; GetCtlValue                                                                               $011F62
;
; _GetCtlValue: gets the value of a control.
;
; In:    4(SP).L  control handle
; Out:   8(SP).W  value
; Uses:  D0, A0, A1
; Apple: Toolbox/ControlMgr/ControlMgr.a:1059-1069
;---------------------------------------------------------------------------------------------------
GetCtlValue:
        MOVEQ     #contrlValue,D0
GetCtlCommon:
        ; D0 = offset of a word in the control record. GetCtlMin and GetCtlMax also come here.
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A0),A0
        MOVE.W    0(A0,D0.W),(SP)               ; the result
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; GetCtlMin                                                                                 $011F70
;
; _GetMinCtl: gets the minimum of a control.
;
; In:    4(SP).L  control handle
; Out:   8(SP).W  minimum
; Uses:  D0, A0, A1
; Apple: Toolbox/ControlMgr/ControlMgr.a:1075-1077
;---------------------------------------------------------------------------------------------------
GetCtlMin:
        MOVEQ     #contrlMin,D0
        BRA.S     GetCtlCommon

;---------------------------------------------------------------------------------------------------
; GetCtlMax                                                                                 $011F74
;
; _GetMaxCtl: gets the maximum of a control.
;
; In:    4(SP).L  control handle
; Out:   8(SP).W  maximum
; Uses:  D0, A0, A1
; Apple: Toolbox/ControlMgr/ControlMgr.a:1083-1085
;---------------------------------------------------------------------------------------------------
GetCtlMax:
        MOVEQ     #contrlMax,D0
        BRA.S     GetCtlCommon

;---------------------------------------------------------------------------------------------------
; SetCtlValue                                                                               $011F78
;
; _SetCtlValue: sets the value of a control and draws its indicator again, if the new value is not
; the value of the record. The value stays between the minimum and the maximum.
;
; In:    4(SP).W  new value
;        6(SP).L  control handle
; Out:   none
; Uses:  D0-D2, A0, A1, and what the control definition and ResErrProc change
; Apple: Toolbox/ControlMgr/ControlMgr.a:1092-1134
;---------------------------------------------------------------------------------------------------
SetCtlValue:
        MOVEQ     #contrlValue,D0
SetCtlCommon:
        ; D0 = offset of the word to set. SetCtlMin and SetCtlMax also come here. After a new
        ; minimum or maximum, the value must again be in its range.
        MOVE.L    A3,-(SP)
        MOVEA.L   $A(SP),A3
        MOVE.W    8(SP),D1                      ; new word
        MOVEA.L   (A3),A0
        CMP.W     0(A0,D0.W),D1
        BEQ.S     SetCtlValue.ValSetDone        ; no change
        MOVE.W    D1,0(A0,D0.W)
        MOVE.W    contrlValue(A0),D1
        CMP.W     contrlMin(A0),D1
        BGE.S     SetCtlValue.notlow
        MOVE.W    contrlMin(A0),D1              ; below the minimum: use the minimum
SetCtlValue.notlow:
        CMP.W     contrlMax(A0),D1
        BLE.S     SetCtlValue.inrange
        MOVE.W    contrlMax(A0),D1              ; above the maximum: use the maximum
SetCtlValue.inrange:
        MOVE.W    D1,contrlValue(A0)
        MOVE.W    #inThumb,D1                   ; draw only the indicator
        BSR.W     CallDControl
SetCtlValue.ValSetDone:
        MOVEA.L   (SP)+,A3
        BRA.W     SixBytExit_CMGR

;---------------------------------------------------------------------------------------------------
; SetCtlMin                                                                                 $011FBA
;
; _SetMinCtl: sets the minimum of a control. If it is a different one, the routine also draws the
; indicator again.
;
; In:    4(SP).W  new minimum
;        6(SP).L  control handle
; Out:   none
; Uses:  D0-D2, A0, A1, and what the control definition and ResErrProc change
; Apple: Toolbox/ControlMgr/ControlMgr.a:1140-1142
;---------------------------------------------------------------------------------------------------
SetCtlMin:
        MOVEQ     #contrlMin,D0
        BRA.S     SetCtlCommon

;---------------------------------------------------------------------------------------------------
; SetCtlMax                                                                                 $011FBE
;
; _SetMaxCtl: sets the maximum of a control. If it is a different one, the routine also draws the
; indicator again.
;
; In:    4(SP).W  new maximum
;        6(SP).L  control handle
; Out:   none
; Uses:  D0-D2, A0, A1, and what the control definition and ResErrProc change
; Apple: Toolbox/ControlMgr/ControlMgr.a:1148-1150
;---------------------------------------------------------------------------------------------------
SetCtlMax:
        MOVEQ     #contrlMax,D0
        BRA.S     SetCtlCommon

;---------------------------------------------------------------------------------------------------
; TestControl                                                                               $011FC2
;
; _TestControl: tells which part of a control has a given point. The control definition does the
; test. A hidden control and a control with the highlight 255 always give 0.
;
; In:    4(SP).L  point, in window coordinates
;        8(SP).L  control handle
; Out:   $C(SP).W  part code, or 0
; Uses:  D0-D2, A0, A1, and what the control definition and ResErrProc change
; Apple: Toolbox/ControlMgr/ControlMgr.a:1159-1187
;---------------------------------------------------------------------------------------------------
TestControl:
        MOVE.L    A3,-(SP)
        MOVEA.L   $C(SP),A3
        MOVEA.L   (A3),A0
        CLR.W     $10(SP)                       ; result 0
        MOVE.B    contrlVis(A0),D1
        BEQ.S     TestControl.DoneTControl      ; hidden
        CMPI.B    #$FF,contrlHilite(A0)
        BEQ.S     TestControl.DoneTControl      ; the highlight is 255
        MOVE.L    8(SP),D1                      ; the point
        MOVEQ     #hitCtlMsg,D0
        BSR.W     CallControl
        MOVE.W    D0,$10(SP)                    ; part code
TestControl.DoneTControl:
        MOVEA.L   (SP)+,A3
        BRA.W     EightBytExit

;---------------------------------------------------------------------------------------------------
; DragControl                                                                               $011FF0
;
; _DragControl: moves an outline of a control with the mouse, and at the end moves the control
; there. TrackControl uses the same code for the indicator, with DragFlag set. This word is a hidden
; argument. It is 0 for a call through the trap.
;
; In:    4(SP).W  axis: 0 = all directions, 1 = only horizontal, 2 = only vertical
;        6(SP).L  pointer to slopRect: the mouse can go out of the limits this far
;        $A(SP).L  pointer to the limitRect
;        $E(SP).L  start point
;        $12(SP).L  control handle
; Out:   none
; Uses:  D0-D2, A0, A1, and what the control definition, the routines in DragHook and DeskHook, an
;        FKEY resource, ResErrProc, EjectNotify, the window definition functions, the grafProcs of
;        the port and the JGNEFilter procedure change
; Apple: Toolbox/ControlMgr/ControlMgr.a:1199-1311
;---------------------------------------------------------------------------------------------------
DragControl:
        ; The routine goes on into DragCon1.
        CLR.W     DragFlag                      ; the full control, not the indicator

;---------------------------------------------------------------------------------------------------
; DragCon1                                                                                  $011FF4
;
; Moves an outline of a control, or of its indicator, until the user releases the mouse button. The
; control definition can do all this work. If not, it gives the outline as a region, and the Window
; Manager moves the region. Only a full control then goes to its new position here. For an
; indicator, the caller gets the distance.
;
; In:    4(SP).W  axis: 0 = all directions, 1 = only horizontal, 2 = only vertical
;        6(SP).L  pointer to slopRect
;        $A(SP).L  pointer to the limitRect
;        $E(SP).L  start point
;        $12(SP).L  control handle
;        DragFlag  not zero: move the indicator
;        CurDragAction  actionProc for the indicator
; Out:   D1.L  distance: vertical in the high word, horizontal in the low word. 0 if the control did
;              not move, or if the definition did the work. For a full control that moved, the 2
;              words are in the opposite sequence
; Uses:  D0-D2, A0, A1, and what the control definition, the actionProc, the routines in DragHook
;        and DeskHook, an FKEY resource, ResErrProc, EjectNotify, the window definition functions,
;        the grafProcs of the port and the JGNEFilter procedure change
; Name:  Apple, ControlMgr.a:1201
; Apple: Toolbox/ControlMgr/ControlMgr.a:1201-1311 (there its name is DragCon1)
;---------------------------------------------------------------------------------------------------
DragCon1:
        LINK.W    A6,#0
        MOVEM.L   D3-D4/A3-A4,-(SP)
        MOVEM.L   dctLimit(A6),D3-D4/A3         ; D3 = limitRect, D4 = start point, A3 = control
        ; Give the definition the opportunity to do the full work. A result that is not zero means
        ; that it did.
        BSR.W     OwnerPort                     ; save the port on the stack, and set the port of the control
        MOVE.W    DragFlag,D1                   ; a fault: the CDEF gets all of D1, and its high word is that of the caller
        MOVEQ     #dragCtlMsg,D0
        BSR.W     CallControl
        TST.W     D0
        BNE.S     DragCon1.DoneDC1              ; the definition did the work
        ; The region goes on the stack and is the parameter of calcCtlMsg. The high bit of the
        ; handle means: only the indicator.
        JSR       GetNewRgn(PC)                 ; a new region
        TST.W     DragFlag
        SNE       (SP)                          ; high byte $FF: only the indicator
        MOVE.L    (SP),D1
        MOVEQ     #calcCtlMsg,D0                ; the definition sets the region
        BSR.W     CallControl
        CLR.B     (SP)                          ; a clean handle again
        MOVEA.L   (SP)+,A4
        ; Arguments of _DragTheRgn: region, start point, limitRect. A5 is on the stack only as space
        ; for the result.
        MOVEM.L   D3-D4/A4-A5,-(SP)
        MOVE.L    dctSlop(A6),-(SP)             ; slopRect
        MOVE.W    dctAxis(A6),-(SP)
        MOVE.L    CurDragAction,-(SP)
        TST.W     DragFlag
        BNE.S     DragCon1.drag                 ; the indicator
        CLR.L     (SP)                          ; no actionProc for a full control
DragCon1.drag:
        _DragTheRgn
        MOVE.L    A4,-(SP)
        _DisposRgn
        ; The result is the distance. The low word is $8000 if the mouse was out of slopRect at the
        ; end. For a large limitRect, DragTheRgn uses GrayRgn and not slopRect.
        MOVE.L    (SP)+,D3
        BEQ.S     DragCon1.DoneDrgControl       ; no distance
        CMPI.W    #-$8000,D3
        BNE.S     DragCon1.DCMoveIt
DragCon1.DoneDC1:
        MOVEQ     #0,D3
        BRA.S     DragCon1.DoneDrgControl
DragCon1.DCMoveIt:
        TST.W     DragFlag
        BNE.S     DragCon1.DoneDrgControl       ; the caller moves the indicator
        ; Add the distance to the top left corner. There is one ADD.W for each word, with a SWAP
        ; between, thus no carry goes from one to the other.
        MOVEA.L   (A3),A0
        MOVE.L    contrlRect(A0),D0
        ADD.W     D3,D0                         ; horizontal
        SWAP      D0
        SWAP      D3
        ADD.W     D3,D0                         ; vertical
        SWAP      D0
        MOVE.L    A3,-(SP)
        MOVE.L    D0,-(SP)
        _MoveControl
DragCon1.DoneDrgControl:
        _SetPort                                ; the initial port
        MOVE.L    D3,D1                         ; distance for TrackControl
        MOVEM.L   (SP)+,D3-D4/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$12,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; OwnerPort                                                                                 $012084
;
; Makes the window of a control the current port. The initial port stays on the stack above the
; return address, thus the caller can set it again with only _SetPort.
;
; In:    A3.L  control handle
; Out:   (SP).L  the initial port, after the return
; Uses:  D2, A0, A1
; Name:  Apple, ControlMgr.a:1317
; Apple: Toolbox/ControlMgr/ControlMgr.a:1317-1332
;---------------------------------------------------------------------------------------------------
OwnerPort:
        MOVE.L    (SP)+,D2
        SUBQ.W    #4,SP                         ; space for the port, above the return address
        MOVE.L    D2,-(SP)
        MOVEM.L   D0-D1,-(SP)                   ; CallControl has its message in D0 and D1
        PEA       $C(SP)                        ; address of the space
        _GetPort
        MOVEA.L   (A3),A0
        MOVE.L    contrlOwner(A0),-(SP)
        _SetPort
        MOVEM.L   (SP)+,D0-D1
        RTS

;---------------------------------------------------------------------------------------------------
; TrackControl                                                                              $0120A2
;
; _TrackControl: follows the mouse after a click in a control until the user releases the button. A
; usual part has its highlight only when the mouse is in it, and an actionProc operates again and
; again. An indicator (part code 128 or more) moves with the mouse.
;
; In:    4(SP).L  actionProc: NIL = none, an odd number = use the one of the control
;        8(SP).L  start point, in window coordinates
;        $C(SP).L  control handle
; Out:   $10(SP).W  part code. 0 = the mouse is not in the part, the indicator did not move, or the
;                   control definition did the drag itself
; Uses:  D0-D2, A0, A1, and what the control definition, the actionProc, the routines in DragHook
;        and DeskHook, an FKEY resource, ResErrProc, EjectNotify, the window definition functions,
;        the grafProcs of the port and the JGNEFilter procedure change
; Apple: Toolbox/ControlMgr/ControlMgr.a:1353-1582
;---------------------------------------------------------------------------------------------------
TrackControl:
        LINK.W    A6,#-tcThumb
        MOVEM.L   D3/A3,-(SP)
        MOVEA.L   tcControl(A6),A3              ; control handle
        MOVE.L    tcStart(A6),-tcMouse(A6)
        BSR.S     OwnerPort                     ; save the port on the stack, and set the port of the control
        MOVEQ     #0,D3                         ; D3 = part that the user pushes, not known at the start
        ; One time for each mouse position. The control handle goes on the stack here, because it is
        ; an argument of _HiliteControl below.
TrackControl.TrkCtlLoop:
        MOVE.L    A3,-(SP)
        CLR.W     -(SP)
        MOVE.L    A3,-(SP)
        MOVE.L    -tcMouse(A6),-(SP)
        _TestControl                            ; the part at the mouse
        TST.W     D3                            ; no part to follow yet? The start can be in no part
        BNE.S     TrackControl.CheckCPart       ; no
        MOVE.W    (SP),D3                       ; this part is the one to follow
        TST.B     D3                            ; part codes of indicators have bit 7. A fault: so does 254, the part of a control with the highlight 254
        BPL.S     TrackControl.CheckAction
        BRA.S     TrackControl.DoTheThumb       ; the indicator
TrackControl.CheckCPart:
        CMP.W     (SP),D3                       ; is the mouse in the same part?
        BEQ.S     TrackControl.CheckAction
        CLR.W     (SP)                          ; no: no highlight
TrackControl.CheckAction:
        MOVE.W    (SP),tcPart(A6)               ; the result, if this is the last position
        _HiliteControl                          ; highlight on or off
        ; Call the actionProc. An odd address is not a routine: it means: use the one of the
        ; control. If that is also odd, the control definition gets trackCtlMsg.
        MOVE.L    tcAction(A6),D0
        BEQ.S     TrackControl.TCNextMouse      ; no action
        BTST      #0,D0
        BEQ.S     TrackControl.UseGAction       ; an address
        MOVEA.L   (A3),A0
        MOVE.L    contrlAction(A0),D0
        BEQ.S     TrackControl.TCNextMouse      ; no action
        BTST      #0,D0
        BEQ.S     TrackControl.UseGAction       ; an address
        MOVEQ     #trackCtlMsg,D0
        MOVE.W    tcPart(A6),D1
        BSR.W     CallControl
        BRA.S     TrackControl.TCNextMouse
TrackControl.UseGAction:
        MOVE.L    A3,-(SP)                      ; arguments: the control and the part code
        MOVE.W    tcPart(A6),-(SP)
        MOVEA.L   D0,A0
        JSR       (A0)
TrackControl.TCNextMouse:
        PEA       -tcMouse(A6)
        _GetMouse
        CLR.W     -(SP)                         ; space for the result
        _WaitMouseUp
        TST.B     (SP)+
        BNE.S     TrackControl.TrkCtlLoop       ; the button is down
        MOVE.L    A3,-(SP)
        CLR.W     -(SP)                         ; no highlight
        _HiliteControl
TrackDone:
        ; FindControl also ends here, because its frame has the same form. The initial port is on
        ; the stack.
        _SetPort
        MOVEM.L   (SP)+,D3/A3
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$C,SP                        ; remove the 12 bytes of arguments
        JMP       (A0)
        ; An indicator: get its limits from the control definition. The start point goes in, and 2
        ; rectangles and the axis come back in the same memory.
TrackControl.DoTheThumb:
        MOVE.W    (SP)+,tcPart(A6)
        ADDQ.W    #4,SP                         ; the control handle for _HiliteControl is not necessary
        LEA       -tcThumb(A6),A0
        MOVE.L    tcStart(A6),(A0)
        MOVE.L    A0,D1
        MOVEQ     #thumbCtlMsg,D0
        BSR.W     CallControl
        ST        DragFlag                      ; tell DragCon1 that it is the indicator
        ; The actionProc, with the same rules as above. If the 2 addresses are odd, there is none.
        MOVE.L    tcAction(A6),D0
        BTST      #0,D0
        BEQ.S     TrackControl.setaction        ; an address, or none
        MOVEA.L   (A3),A0
        MOVE.L    contrlAction(A0),D0
        BTST      #0,D0
        BEQ.S     TrackControl.setaction
        MOVEQ     #0,D0
TrackControl.setaction:
        MOVE.L    D0,CurDragAction
        MOVE.L    A3,-(SP)
        MOVE.L    tcStart(A6),-(SP)
        LEA       -tcThumb(A6),A0
        MOVE.L    A0,-(SP)                      ; limitRect
        PEA       SRect(A0)                     ; slopRect
        MOVE.W    TAxis(A0),-(SP)
        BSR.W     DragCon1
        TST.L     D1                            ; D1 = distance
        BEQ.S     TrackControl.ReturnZero
        MOVEQ     #posCtlMsg,D0                 ; the definition sets the new value and draws the indicator
        BSR.W     CallControl
        BRA.S     TrackDone
        ; This is also the path when the definition does the full drag itself. The result is then 0
        ; although the value can have changed.
TrackControl.ReturnZero:
        CLR.W     tcPart(A6)
        BRA.S     TrackDone

;---------------------------------------------------------------------------------------------------
; UpdtControls                                                                              $012190
;
; _UpdtControl: draws the visible controls whose rectangle is fully or partly in a given region.
; D7 tells the common code in DrawControls which routine it is, and is also the number of bytes of
; the arguments.
;
; In:    4(SP).L  region handle
;        8(SP).L  window
; Out:   none
; Uses:  D0-D2, A0, A1, and what the control definition and ResErrProc change
; Apple: Toolbox/ControlMgr/ControlMgr.a:1593-1598
;---------------------------------------------------------------------------------------------------
UpdtControls:
        LINK.W    A6,#-dcPen
        MOVEM.L   D7/A3,-(SP)
        MOVEA.L   uctWindow(A6),A3
        MOVEQ     #8,D7                         ; with a region, 8 bytes of arguments
        BRA.S     DCCommon

;---------------------------------------------------------------------------------------------------
; DrawControls                                                                              $0121A0
;
; _DrawControls: draws all controls of a window that are visible. The first control in the list,
; which is the newest, comes first.
;
; In:    4(SP).L  window
; Out:   none
; Uses:  D0-D2, A0, A1, and what the control definition and ResErrProc change
; Apple: Toolbox/ControlMgr/ControlMgr.a:1606-1663
;---------------------------------------------------------------------------------------------------
DrawControls:
        LINK.W    A6,#-dcPen
        MOVEM.L   D7/A3,-(SP)
        MOVEA.L   drcWindow(A6),A3
        MOVEQ     #4,D7                         ; no region, 4 bytes of arguments
DCCommon:
        ; UpdtControls also comes here. Save the port on the stack, and the pen state of the window
        ; in the frame.
        SUBQ.W    #4,SP
        MOVE.L    SP,-(SP)                      ; _GetPort puts the port in this space
        _GetPort
        MOVE.L    A3,-(SP)
        _SetPort
        PEA       -dcPen(A6)
        MOVE.L    (SP),-(SP)                    ; one copy stays for _SetPenState
        _GetPenState
        _PenNormal
        MOVE.L    wControlList(A3),D0
        BEQ.S     DrawControls.DoneDrwCtls      ; no controls
DrawControls.DCLoop:
        MOVEA.L   D0,A3
        CMPI.W    #8,D7                         ; is there a region?
        BNE.S     DrawControls.DoDC             ; no
        SUBQ.W    #2,SP
        MOVEA.L   (A3),A0
        PEA       contrlRect(A0)
        MOVE.L    uctRegion(A6),-(SP)
        _RectInRgn
        TST.B     (SP)+
        BEQ.S     DrawControls.SkipDC           ; not in the region
DrawControls.DoDC:
        MOVEQ     #0,D1                         ; all parts
        BSR.W     CallDControl
DrawControls.SkipDC:
        MOVEA.L   (A3),A0
        MOVE.L    (A0),D0                       ; nextControl
        BNE.S     DrawControls.DCLoop
DrawControls.DoneDrwCtls:
        _SetPenState                            ; the argument is on the stack from the start
        _SetPort
        MOVE.L    D7,D0                         ; number of bytes of the arguments
        MOVEM.L   (SP)+,D7/A3
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.L    D0,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; DeleteList                                                                                $012200
;
; Removes an element from a linked list of handles. The first long of each element is the handle of
; the next one.
;
; In:    A0.L  handle of the element
;        A1.L  address of the start of the list
; Out:   D0.L  0 if the element was in the list, or -1
; Uses:  D0
; Name:  Apple, ControlMgr.a:1672
; Apple: Toolbox/ControlMgr/ControlMgr.a:1672-1700
;---------------------------------------------------------------------------------------------------
DeleteList:
        MOVEM.L   D1/A2-A3,-(SP)
        MOVEQ     #-1,D0                        ; not found, until the search finds it
        TST.L     (A1)
        BEQ.S     DeleteList.DELDONE            ; the list is empty
        ; A2 = current element, A3 = address of the long that points to it. The start of the list
        ; has the same form as an element.
        MOVEA.L   (A1),A2
        MOVEA.L   A1,A3
        BRA.S     DeleteList.DeleteNext
DeleteList.DELETELOOP:
        MOVEA.L   (A2),A3                       ; go to the next element
        MOVEA.L   (A3),A2
        MOVE.L    A2,D1
        BEQ.S     DeleteList.DELDONE            ; end of the list
DeleteList.DeleteNext:
        CMPA.L    A0,A2
        BNE.S     DeleteList.DELETELOOP
        MOVEA.L   (A2),A2                       ; found
        MOVE.L    (A2),(A3)                     ; the element before it now points to the one after it
        MOVEQ     #0,D0
DeleteList.DELDONE:
        MOVEM.L   (SP)+,D1/A2-A3
        RTS

;---------------------------------------------------------------------------------------------------
; FindControl                                                                               $012228
;
; _FindControl: finds the control and the part at a point in a window. The routine asks each control
; in the list. When it finds one, it does not stop: if controls overlap, the last one in the list is
; the result, which is the oldest. Inactive controls (highlight 255) do not count. The result is 0 if
; the window is not visible, or if the point is not in its portRect.
;
; In:    4(SP).L  address for the control handle
;        8(SP).L  window
;        $C(SP).L  point, in window coordinates
; Out:   $10(SP).W  part code, or 0
;        the control handle, or NIL
; Uses:  D0-D2, A0, A1, and what the control definition and ResErrProc change
; Apple: Toolbox/ControlMgr/ControlMgr.a:1712-1790
;---------------------------------------------------------------------------------------------------
FindControl:
        LINK.W    A6,#-4
        ; D2 goes on the stack only as space. _GetPort writes the port there. The stack is then the
        ; same as at the end of TrackControl, and this routine ends there.
        MOVEM.L   D2-D3/A3,-(SP)
        LEA       fctHandle(A6),A0              ; the arguments, from the last one
        MOVEA.L   (A0)+,A1
        CLR.L     (A1)                          ; no control
        MOVEA.L   (A0)+,A3                      ; window
        MOVE.L    (A0)+,D3                      ; point
        CLR.W     (A0)                          ; no part
        MOVE.L    SP,-(SP)
        _GetPort
        MOVE.L    A3,-(SP)
        _SetPort
        TST.B     wVisible(A3)
        BEQ.W     TrackDone                     ; the window is not visible
        CLR.W     -(SP)
        MOVE.L    D3,-(SP)
        PEA       portRect(A3)
        _PtInRect
        TST.B     (SP)+
        BEQ.W     TrackDone                     ; the point is not in the window
        MOVE.L    wControlList(A3),D0
        BEQ.W     TrackDone                     ; no controls
        MOVEA.L   D0,A3
FindControl.FControlLoop:
        MOVEA.L   (A3),A0
        CMPI.B    #$FF,contrlHilite(A0)
        BEQ.S     FindControl.SkipControl       ; the highlight is 255
        CLR.W     -(SP)
        MOVE.L    A3,-(SP)
        MOVE.L    D3,-(SP)
        _TestControl
        MOVE.W    (SP)+,D0
        BNE.S     FindControl.GotFControl       ; the point is in this control
FindControl.SkipControl:
        MOVEA.L   (A3),A0
        MOVEA.L   (A0),A3                       ; nextControl
        MOVE.L    A3,D0
        BNE.S     FindControl.FControlLoop
        BRA.W     TrackDone
FindControl.GotFControl:
        MOVEA.L   fctHandle(A6),A0              ; the variable of the caller
        MOVE.L    A3,(A0)
        MOVE.W    D0,tcPart(A6)                 ; the same position in the frame as in TrackControl
        BRA.S     FindControl.SkipControl       ; look also at the other controls
CMGREND:
