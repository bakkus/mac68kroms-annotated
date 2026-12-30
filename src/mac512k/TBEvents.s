; TBEvents.s
; Toolbox Event Manager
; $00B690-$00B868
;
; The traps that read the keyboard, the mouse, the clock and the event
; queue. GetKeys copies the 16 bytes of KeyMap. Button tests MBState:
; bit 7 is set while the button is up, and a down button stores 1 in
; the high byte of the result. TickCount reads Ticks. GetMouse reads
; the global Mouse, lets the journal see that point, and converts it
; into the current port. StillDown and WaitMouseUp ask Button, then
; the queue.
;
; GetNextEvent and EventAvail share one body. An activate event is
; built from CurDeactive or CurActivate before the Operating System
; queue is read. A null event can become an update from CheckUpdate
; when the mask asks for one. Only GetNextEvent gives the event to
; SystemEvent. Either caller calls GetMouse for a null event, and
; the point is discarded.
;
; JournalFlag is 0 when the journal is off, positive while it records
; and negative while it plays. The driver is JournalRef. Control is
; called with a 40-byte parameter block. A failure clears JournalFlag
; and sets CrsrCouple, so the cursor follows the mouse again.
;
; The word before the final text branches backward. The text is
; "(C) 1982 Apple AJH".
;
; Doc:   Inside Macintosh Vol I, The Toolbox Event Manager
; Apple: Toolbox/ToolboxEventMgr/ToolboxEventMgr.a


;---------------------------------------------------------------------------------------------------
; GetKeys                                                                                   $00B690
;
; Copies KeyMap into the caller's 16 bytes. The journal sees the same
; pointer, with code 3, and can replace those bytes. The pointer is
; then removed.
;
; In:    4(SP).L  the map
; Out:   the 16 bytes. The argument is removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, The Toolbox Event Manager, GetKeys
; Apple: Toolbox/ToolboxEventMgr/ToolboxEventMgr.a
;---------------------------------------------------------------------------------------------------
GetKeys:
        MOVEA.L   4(SP),A1
        LEA       KeyMap,A0
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVEA.L   4(SP),A1
        MOVEQ     #3,D1                         ; jcGetKeys
        BSR.S     JOURNAL_DISPATCH
        MOVE.L    (SP)+,(SP)                    ; drop the pointer
        RTS
;---------------------------------------------------------------------------------------------------
; Button                                                                                    $00B6AC
;
; The result stays false while bit 7 of MBState is set, the button-up
; state. A down button stores 1 in the high byte of the result word.
; The journal code is 2, and the journal returns to the caller.
;
; In:    none
; Out:   4(SP).W  the boolean, in the high byte
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, The Toolbox Event Manager, Button
; Apple: Toolbox/ToolboxEventMgr/ToolboxEventMgr.a
;---------------------------------------------------------------------------------------------------
Button:
        LEA       4(SP),A1
        CLR.W     (A1)
        TST.B     MBState
        BMI.S     BTN_DONE                      ; bit 7 set: the button is up
        ADDQ.B    #1,(A1)                       ; the high byte becomes 1
BTN_DONE:
        MOVEQ     #2,D1                         ; jcButton
        BRA.S     JOURNAL_DISPATCH
;---------------------------------------------------------------------------------------------------
; TickCount                                                                                 $00B6BE
;
; Stores Ticks and falls into the journal with code 0. The driver can
; replace the long.
;
; In:    none
; Out:   4(SP).L  the ticks
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, The Toolbox Event Manager, TickCount
; Apple: Toolbox/ToolboxEventMgr/ToolboxEventMgr.a
;---------------------------------------------------------------------------------------------------
TickCount:
        LEA       4(SP),A1
        MOVE.L    Ticks,(A1)
        MOVEQ     #0,D1                         ; jcTickCount
;---------------------------------------------------------------------------------------------------
; JOURNAL_DISPATCH                                                                          $00B6C8
;
; Passes the result at A1 to the journal driver. A flag of 0 returns
; at once. A positive flag uses csCode 17 and a negative flag uses
; csCode 16. The block holds JournalRef, that code, the result
; pointer and the caller's code. ADDA leaves the flags from Control,
; and a nonzero result turns the journal off.
;
; In:    D1.W  0 ticks, 1 mouse, 2 button, 3 keys, 4 an event
;        A1.L  the result
; Out:   the driver's write through A1, when the call succeeds
; Uses:  D0, A0
; Apple: Toolbox/ToolboxEventMgr/ToolboxEventMgr.a
;---------------------------------------------------------------------------------------------------
JOURNAL_DISPATCH:
        MOVE.W    JournalFlag,D0
        BEQ.S     JRNL_RTS                      ; the journal is off
        BPL.S     JRNL_RECORD                   ; positive: record
        MOVEQ     #16,D0                        ; jPlayCtl
        BRA.S     JRNL_CONTROL
JRNL_RECORD:
        MOVEQ     #17,D0                        ; jRecordCtl
JRNL_CONTROL:
        SUBA.W    #$0028,SP                     ; 40 bytes
        MOVE.W    D0,csCode(SP)
        MOVE.W    JournalRef,ioRefNum(SP)
        MOVE.L    A1,csParam(SP)                ; the result
        MOVE.W    D1,csParam+4(SP)              ; which caller
        MOVEA.L   SP,A0
        _Control
        ADDA.W    #$0028,SP                     ; the flags stay as Control left them
        BNE.S     JRNL_DISABLE                  ; the driver returned an error
        RTS
JRNL_DISABLE:
        CLR.W     JournalFlag
        ST.B      CrsrCouple                    ; the cursor follows the mouse again
JRNL_RTS:
        RTS
;---------------------------------------------------------------------------------------------------
; GetMouse                                                                                  $00B702
;
; Reads Mouse in global coordinates. The journal sees that point.
; GlobalToLocal then converts the caller's point into the current
; port, and the pointer is removed.
;
; In:    4(SP).L  the point
; Out:   the point, in local coordinates. The argument is removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, The Toolbox Event Manager, GetMouse
; Apple: Toolbox/ToolboxEventMgr/ToolboxEventMgr.a
;---------------------------------------------------------------------------------------------------
GetMouse:
        MOVEA.L   4(SP),A1
        MOVE.L    Mouse,(A1)                    ; global
        MOVEQ     #1,D1                         ; jcGetMouse
        BSR.S     JOURNAL_DISPATCH
        MOVE.L    4(SP),-(SP)
        _GlobalToLocal
        MOVE.L    (SP)+,(SP)                    ; drop the pointer
        RTS
;---------------------------------------------------------------------------------------------------
; StillDown                                                                                 $00B718
;
; The result is true when the button is down and EventAvail with
; mask 7 finds nothing. That mask is a null, a mouse-down and a
; mouse-up.
; A queued event leaves the result false. The 20-byte frame holds the
; event record EventAvail fills.
;
; In:    none
; Out:   8(A6).W  the boolean, in the high byte
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, The Toolbox Event Manager, StillDown
; Apple: Toolbox/ToolboxEventMgr/ToolboxEventMgr.a
;---------------------------------------------------------------------------------------------------
StillDown:
        LINK.W    A6,#-$14                      ; room for an event record
        CLR.W     8(A6)                         ; false
        SUBQ.W    #2,SP
        _Button
        TST.W     (SP)+
        BEQ.S     STILLDN_DONE                  ; the button is up
        SUBQ.W    #2,SP
        MOVE.W    #7,-(SP)                      ; null, mouse-down and mouse-up
        PEA       -$14(A6)
        _EventAvail
        TST.W     (SP)+
        BNE.S     STILLDN_DONE                  ; a queued event: stay false
        ADDQ.B    #1,8(A6)                      ; true, in the high byte
STILLDN_DONE:
        UNLK      A6
        RTS
;---------------------------------------------------------------------------------------------------
; WaitMouseUp                                                                               $00B740
;
; Returns whatever StillDown returned. When that is false, GetNextEvent
; with mask 4 removes one mouse-up into the local record. UNLK drops
; the boolean GetNextEvent leaves behind.
;
; In:    none
; Out:   8(A6).W  StillDown's boolean
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, The Toolbox Event Manager, WaitMouseUp
; Apple: Toolbox/ToolboxEventMgr/ToolboxEventMgr.a
;---------------------------------------------------------------------------------------------------
WaitMouseUp:
        LINK.W    A6,#-$14
        CLR.W     -(SP)
        _StillDown
        MOVE.W    (SP)+,8(A6)                   ; StillDown's result
        BNE.S     WAITMUP_DONE                  ; the button is still down
        SUBQ.W    #2,SP
        MOVE.W    #4,-(SP)                      ; mouse-up
        PEA       -$14(A6)
        _GetNextEvent                           ; UNLK drops this boolean
WAITMUP_DONE:
        UNLK      A6
        RTS
;---------------------------------------------------------------------------------------------------
; EventAvail                                                                                $00B75E
;
; Enters the shared body with D0 set to -1. The event stays on the
; queue, and SystemEvent is skipped.
;
; In:    4(SP).L  the event record
;        8(SP).W  the mask
; Out:   the boolean, from the shared body. The arguments are removed
; Uses:  D0-D2, A0, A1. D3 and A3 are restored
; Doc:   Inside Macintosh Vol I, The Toolbox Event Manager, EventAvail
; Apple: Toolbox/ToolboxEventMgr/ToolboxEventMgr.a
;---------------------------------------------------------------------------------------------------
EventAvail:
        MOVEQ     #-1,D0                        ; EventAvail
        BRA.S     TBOX_GET_EVENT
;---------------------------------------------------------------------------------------------------
; GetNextEvent                                                                              $00B762
;
; Enters the shared body with D0 clear. GetOSEvent removes the event,
; and a result that SystemEvent accepts is cleared.
;
; In:    4(SP).L  the event record
;        8(SP).W  the mask
; Out:   the boolean, from the shared body. The arguments are removed
; Uses:  D0-D2, A0, A1. D3 and A3 are restored
; Doc:   Inside Macintosh Vol I, The Toolbox Event Manager, GetNextEvent
; Apple: Toolbox/ToolboxEventMgr/ToolboxEventMgr.a
;---------------------------------------------------------------------------------------------------
GetNextEvent:
        MOVEQ     #0,D0                         ; GetNextEvent
;---------------------------------------------------------------------------------------------------
; TBOX_GET_EVENT                                                                            $00B764
;
; The body of GetNextEvent and EventAvail. Activate events come first,
; then the Operating System queue, then CheckUpdate. D3 selects the
; caller. A null evtNum with bit 6 set in the mask asks CheckUpdate
; for an update. GetNextEvent gives a nonempty result to SystemEvent
; and clears it when SystemEvent returns true. A null event calls
; GetMouse, and the point is thrown away.
;
; In:    D0.L  -1 for EventAvail, 0 for GetNextEvent
;        8(A6).L   the event record
;        $C(A6).W  the mask
; Out:   $E(A6).W  the boolean. The two arguments are removed
; Uses:  D0-D2, A0, A1. D3 and A3 are restored
; Apple: Toolbox/ToolboxEventMgr/ToolboxEventMgr.a
;---------------------------------------------------------------------------------------------------
TBOX_GET_EVENT:
        LINK.W    A6,#0
        MOVEM.L   D3/A3,-(SP)
        MOVE.L    D0,D3                         ; -1 EventAvail, 0 GetNextEvent
        CLR.W     $E(A6)                        ; false
        MOVEA.L   8(A6),A3                      ; the event record
        MOVE.W    $C(A6),D0                     ; the mask
        MOVEA.L   A3,A0
        BSR.W     SYNTH_ACTIVATE
        BEQ.S     TGEVT_POLL_OS                 ; no activate event
        ADDQ.B    #1,$E(A6)                     ; true, in the high byte
        BRA.S     TGEVT_SYSEVT
TGEVT_POLL_OS:
        MOVE.W    $C(A6),D0
        MOVEA.L   A3,A0
        TST.W     D3
        BPL.S     TGEVT_GET_OS                  ; GetNextEvent removes the event
        _OSEventAvail
        BRA.S     TGEVT_JOURNAL
TGEVT_GET_OS:
        _GetOSEvent
TGEVT_JOURNAL:
        MOVEA.L   A3,A1
        MOVEQ     #4,D1                         ; jcEvent
        BSR.W     JOURNAL_DISPATCH
        TST.W     (A3)                          ; evtNum
        BEQ.S     TGEVT_CHK_UPDATE              ; null
        ADDQ.B    #1,$E(A6)
        BRA.S     TGEVT_SYSEVT
TGEVT_CHK_UPDATE:
        MOVE.W    $C(A6),D0
        BTST.B    #6,D0                         ; update events
        BEQ.S     TGEVT_SYSEVT
        CLR.W     -(SP)
        MOVE.L    A3,-(SP)
        _CheckUpDate
        MOVE.W    (SP)+,$E(A6)                  ; CheckUpdate's boolean
TGEVT_SYSEVT:
        TST.W     D3
        BMI.S     TGEVT_CLEANUP                 ; EventAvail skips SystemEvent
        TST.W     $E(A6)
        BEQ.S     TGEVT_CLEANUP                 ; nothing to give the system
        SUBQ.W    #2,SP
        MOVE.L    A3,-(SP)
        _SystemEvent
        TST.W     (SP)+
        BEQ.S     TGEVT_CLEANUP                 ; the program keeps the event
        CLR.W     $E(A6)                        ; the system took it
TGEVT_CLEANUP:
        TST.W     (A3)                          ; evtNum
        BNE.S     TGEVT_RETURN
        PEA       Scratch8                      ; the point is discarded
        _GetMouse
TGEVT_RETURN:
        MOVEM.L   (SP)+,D3/A3
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP                         ; the record and the mask
        JMP       (A0)
;---------------------------------------------------------------------------------------------------
; SYNTH_ACTIVATE                                                                            $00B7EC
;
; Builds an activate event from CurDeactive or CurActivate, ahead of
; the queue. Bit 7 of that long is set once GetNextEvent has delivered
; it, so the long reads as negative and a later call skips it. A
; positive CurDeactive is delivered first. EventAvail reports the
; event and leaves the bit clear.
;
; OSEventAvail with a mask of 0 fills a null event and leaves A0 on
; it. The what word becomes 8 and the message becomes the window.
; Bit 0 of the modifiers is 1 for an activate. Bit 1 is set when
; CurDeKind and the activate window's windowKind have different signs.
; CurDeKind is the windowKind the Window Manager saved.
;
; The word after the final CLR.W branches to SACT_BUILD_EVT. The
; copyright text that follows it is skipped.
;
; In:    D0.W  the mask
;        D3.W  0 for GetNextEvent, -1 for EventAvail
;        A0.L  the event record
;        A3.L  the same record
; Out:   D1.L  -1 when an event was built, 0 otherwise. Z follows D1
; Uses:  D0, D2, A0
; Apple: Toolbox/ToolboxEventMgr/ToolboxEventMgr.a
;---------------------------------------------------------------------------------------------------
SYNTH_ACTIVATE:
        BTST.B    #8,D0                         ; activate events
        BEQ.S     SACT_NO_EVENT
        MOVE.L    CurDeactive,D1
        BGT.S     SACT_DO_DEACT                 ; a window to deactivate
        MOVE.L    CurActivate,D1
        BLE.S     SACT_NO_EVENT                 ; none, or already delivered
        MOVEQ     #1,D2                         ; bit 0: activate
SACT_BUILD_EVT:
        MOVEQ     #0,D0                         ; an empty mask
        _OSEventAvail                           ; a null event. A0 stays put
        MOVE.W    #8,(A0)+                      ; activateEvt
        MOVE.L    D1,(A0)                       ; the window
        MOVE.L    CurDeactive,D0
        BEQ.S     SACT_SET_MODS
        MOVE.W    CurDeKind,D0                  ; the saved windowKind
        MOVE.L    CurActivate,D1
        BEQ.S     SACT_SET_MODS
        MOVEA.L   D1,A0
        MOVE.W    windowKind(A0),D1
        EOR.W     D0,D1
        BPL.S     SACT_SET_MODS                 ; the same sign
        ADDQ.W    #2,D2                         ; bit 1
SACT_SET_MODS:
        MOVE.W    evtMeta(A3),D0
        ANDI.W    #$FFFC,D0                     ; the other modifier bits stay
        OR.W      D2,D0
        MOVE.W    D0,evtMeta(A3)
        TST.W     D3
        BNE.S     SACT_HAS_EVENT                ; EventAvail leaves the bit clear
        LSR.W     #1,D0                         ; carry is the activate bit
        BCC.S     SACT_MARK_DEACT
        BSET.B    #7,CurActivate                ; delivered: the long is negative
SACT_HAS_EVENT:
        MOVEQ     #-1,D1                        ; an event
        RTS
SACT_NO_EVENT:
        MOVEQ     #0,D1                         ; none
        RTS
SACT_MARK_DEACT:
        BSET.B    #7,CurDeactive
        BRA.S     SACT_HAS_EVENT
SACT_DO_DEACT:
        CLR.W     D2                            ; bit 0: deactivate
        DC.W      $60AA                         ; BRA.S SACT_BUILD_EVT
        DC.B      '(C) 1982 Apple AJH'          ; skipped by the branch above
