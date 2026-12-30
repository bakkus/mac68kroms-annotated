; WAITNEXTEVENT.s
; Gives the next event, or waits for it until a time is over or the mouse leaves a region
; $0102F0-$010368
;
; The start of MISCMGR.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; WAITNEXTEVENT                                                                             $0102F0
;
; FUNCTION WaitNextEvent (eventMask: INTEGER; VAR theEvent: EventRecord; sleep: LONGINT; mouseRgn:
; RgnHandle): BOOLEAN. Waits until there is an event, until the time is over, or until the mouse is
; out of a region. During the wait it calls _SystemTask and _GetNextEvent again and again. It gives
; no time to other applications: MultiFinder has its own version.
;
; In:    $10(SP).W  the mask of the event types that the caller wants
;        $C(SP).L  the address of the event record
;        8(SP).L  the longest time to wait, in ticks
;        4(SP).L  the region for the mouse, in global coordinates, or 0
; Out:   $12(SP).B  TRUE if there is an event. The routine removes the arguments.
; Uses:  D0-D2, A0, A1, and what an FKEY resource, ResErrProc, EjectNotify, the routine in DeskHook,
;        the window definition functions, the grafProcs of the port, the desk accessories, the
;        drivers
;        and the JGNEFilter procedure change
; Apple: Toolbox/ToolboxEventMgr/WaitNextEvent.a:21-94
;---------------------------------------------------------------------------------------------------
WAITNEXTEVENT:
        LINK.W    A6,#0
        MOVEM.L   D3-D4/A2,-(SP)
        MOVEQ     #-1,D4                        ; D4 = the last position of the mouse. This position is not possible
        MOVE.L    Ticks,D3                      ; D3 = the time when the wait ends
        ADD.L     $C(A6),D3
        BCC.S     WAITNEXTEVENT.WaitTimeOK
        MOVEQ     #-1,D3                        ; the sum is too large: wait as long as possible
WAITNEXTEVENT.WaitTimeOK:
        MOVEA.L   $10(A6),A2                    ; A2 = the event record
WAITNEXTEVENT.WaitLoop:
        _SystemTask
        SUBQ.W    #2,SP
        MOVE.W    $14(A6),-(SP)
        MOVE.L    A2,-(SP)
        _GetNextEvent
        MOVE.B    (SP)+,$16(A6)                 ; the result of _GetNextEvent
        BNE.S     WAITNEXTEVENT.WaitDone        ; there is an event
        CMP.L     evtTicks(A2),D3               ; a null event also has the time and the mouse position
        BLS.S     WAITNEXTEVENT.WaitDone        ; the time ended: the result is FALSE
        MOVE.L    8(A6),D0
        BEQ.S     WAITNEXTEVENT.WaitLoop        ; no region for the mouse
        ; Test the region only if the mouse moved since the last test.
        CMP.L     evtMouse(A2),D4
        BEQ.S     WAITNEXTEVENT.WaitLoop
        MOVE.L    evtMouse(A2),D4
        SUBQ.W    #2,SP
        MOVE.L    evtMouse(A2),-(SP)
        MOVE.L    D0,-(SP)
        _PtInRgn
        TST.B     (SP)+
        BNE.S     WAITNEXTEVENT.WaitLoop        ; the mouse is in the region
        ; The mouse is out of the region. If the mask has no app4Evt, the wait ends with FALSE.
        MOVE.W    $14(A6),D0
        BTST      #app4Evt,D0
        BEQ.S     WAITNEXTEVENT.WaitDone
        MOVE.W    #app4Evt,(A2)
        MOVE.L    #mouseMovedMessage<<24,evtMessage(A2) ; the event tells that the mouse moved
        ST        $16(A6)                       ; TRUE
WAITNEXTEVENT.WaitDone:
        MOVEM.L   (SP)+,D3-D4/A2
        UNLK      A6
        MOVEA.L   (SP),A0                       ; the return address
        LEA       $12(SP),SP                    ; remove it and the arguments
        JMP       (A0)
