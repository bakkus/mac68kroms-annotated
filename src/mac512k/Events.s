; Events.s
; Operating System Event Manager
; $00377C-$0038D4

; The Operating System Event Manager keeps the event queue. Interrupt handlers
; post into it with _PostEvent. The Toolbox Event Manager fetches with
; _GetOSEvent. The queue elements are the fixed buffers at SysEvtBuf.
;
; AN ELEMENT has 22 bytes.
;
;     0      qLink, the next element, or 0
;     4      qType, set to 4 (evType) when the element is queued
;     6      the event number, or -1 when the element is free
;     8      the message
;     $C     the time, in ticks
;     $10    the mouse, as a Point
;     $14    one byte of modifier keys, then one byte of mouse-button state
;
; The 16 bytes from offset 6 are the event record a caller receives. EventQueue
; is a 10-byte queue header: qFlags, qHead, qTail. EvtBufCnt is the word after
; that header. PostEvent examines up to EvtBufCnt+1 elements.
;
; MASKS. A mask has one bit per event number. PostEvent posts an event only
; when its bit in SysEvtMask is set. The caller of OSEventAvail, GetOSEvent
; and FlushEvents passes its own mask.
;
; AUTO-KEY. OSEventAvail is what posts an auto-key event. The keyboard driver
; stores the key that is down in KeyLast, a word whose high byte is the key
; code, and stores the time in KeyTime. OSEventAvail posts event 5 when the
; caller asked for it, the queue has nothing else for that caller, and the key
; has been down for KeyThresh ticks, then again every KeyRepThresh ticks.
;
; Doc:   Inside Macintosh Vol II, the Operating System Event Manager
; Apple: OS/OSEventMgr.a. The 1994 source differs.

;---------------------------------------------------------------------------------------------------
; PostEvent                                                                                 $00377C

; The trap _PostEvent ($A02F). A0.W is the event number and D0 is the
; message. The event is ignored when its bit in SysEvtMask is clear, and
; D0 is then 1 (evtNotEnb). Otherwise the interrupt mask is raised to 1,
; so a level-1 handler does not post again while the queue is updated.

; The search starts on the event-number field of the buffers at SysEvtBuf.
; A number of -1 is a free element. DBEQ stops on the first free element,
; and otherwise examines EvtBufCnt+1 of them.
; When every one is in use, the head of the queue is unlinked and reused.
; Enqueue puts that element back at the tail, and repairs qTail when the
; unlink left the queue empty. The element is filled with the event number,
; the message, the time, the mouse and the modifiers, and qType is set to 4.

; Enqueue returns with RTE, so the JSR comes back here with A0 still the
; element. D0 is 0. A0 is the queue element. The trap $A02F has bit 8 clear
; and the dispatcher restores the caller's A0. The trap $A12F, _PPostEvent,
; returns this A0, and OSEventAvail uses it.

; In:    A0.W  the event number
;        D0.L  the message
; Out:   D0.L  0, or 1 when SysEvtMask rejects the event
;        A0.L  the queue element, when D0 is 0
; Uses:  D1, D2, A1
; Doc:   Inside Macintosh Vol II, the Operating System Event Manager
; Apple: OS/OSEventMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
PostEvent:
        MOVE.W    SysEvtMask,D2
        MOVE.W    A0,D1  ; the event number selects one bit of the mask
        BTST.L    D1,D2
        BNE.S     POSTEVENT_CONT
        MOVEQ     #1,D0  ; evtNotEnb
        RTS
POSTEVENT_CONT:
        MOVE.W    SR,-(SP)
        MOVE.L    D0,-(SP)
        MOVE.W    A0,-(SP)
        MOVEA.L   SysEvtBuf,A0
        ADDQ.L    #6,A0  ; the event number sits 6 bytes into the element
        MOVEQ     #22,D0  ; evtQBlkSize, the bytes in one element
        MOVEQ     #-1,D1  ; a free element stores -1 as its event number
        SUBA.W    D0,A0
        MOVE.W    EvtBufCnt,D2
        ORI.W     #$0100,SR  ; interrupt mask 1
POSTEVENT_SCAN_LOOP:
        ADDA.W    D0,A0
        CMP.W     (A0),D1  ; A0 is on the event number
        DBEQ      D2,POSTEVENT_SCAN_LOOP
        LEA       EventQueue,A1
        BEQ.S     POSTEVENT_FILL
        MOVEA.L   qHead(A1),A0
        MOVE.L    (A0),qHead(A1)  ; unlink the head. (A0) is its qLink
        ADDQ.L    #6,A0
POSTEVENT_FILL:
        MOVE.W    (SP)+,(A0)
        MOVE.L    (SP)+,evtMessage(A0)
        BSR.S     FILL_EVENT_FIELDS
        SUBQ.L    #6,A0
        MOVE.W    #4,qType(A0)  ; evType
        JSR       Enqueue(PC)
        MOVE.W    (SP)+,SR
        MOVEQ     #0,D0
        RTS
;---------------------------------------------------------------------------------------------------
; FILL_EVENT_FIELDS                                                                         $0037D6

; Writes the time, the mouse, the modifier keys and the button into an
; event record. KeyMap+6 is the word of keys $30 to $3F. Rotating it left
; by one puts Command, key $37, into bit 0 of the byte stored as the
; modifiers. Shift, Caps Lock, Option and Control follow it. MBState's
; high bit is 0 while the button is down.

; In:    A0.L  the event record
; Out:   the record's time, mouse, modifiers and button
; Uses:  D1
; Apple: OS/OSEventMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
FILL_EVENT_FIELDS:
        MOVE.L    Ticks,evtTicks(A0)
        MOVE.L    Mouse,evtMouse(A0)
        MOVE.W    KeyMap+6,D1  ; keys $30-$3F
        ROL.W     #1,D1  ; Command, key $37, moves to bit 0
        MOVE.B    D1,evtMeta(A0)
        MOVE.B    MBState,evtMBut(A0)  ; bit 7 is 0 while the button is down
        RTS
;---------------------------------------------------------------------------------------------------
; OSEventAvail                                                                              $0037F4

; The trap _OSEventAvail ($A030). Walks the queue and returns the first
; event whose bit is set in D0, without removing it. The mask is raised
; to 1 for the walk.

; When the queue has nothing for this mask, the mask is ANDed with
; SysEvtMask and an auto-key is considered. KeyLast must be non-zero, bit
; 5 of the mask must be set, and both the time since KeyTime and the time
; since KeyRepTime must compare above their thresholds as signed words.
; A gap of 32768 to 65535 ticks has a negative low word and does not
; repeat. The auto-key is event 5. Its message is KeyLast, zero-extended.

; The saved status is restored before the 16-byte record is copied. A
; level-1 PostEvent can therefore reuse this element, when no buffer is
; free, while the copy is running. GetOSEvent removes the element only
; after that, with the mask already restored. Four longs are copied, so
; D0 is 0. A1 is the queue element. GetOSEvent is a BSR and sees A1; a
; trap return does not, because the dispatcher restores A1.

; A null event is filled with the current time and mouse, then the event
; number and the message are cleared. D0 is -1.

; In:    D0.W  the mask of event numbers the caller wants
;        A0.L  the 16-byte event record to fill
; Out:   D0.L  0, or -1 for a null event
;        A1.L  the queue element, when D0 is 0
;        the caller's record
; Uses:  D1, D2
; Doc:   Inside Macintosh Vol II, the Operating System Event Manager
; Apple: OS/OSEventMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
OSEventAvail:
        LEA       EventQueue,A1
        MOVE.W    SR,-(SP)
        ORI.W     #$0100,SR  ; interrupt mask 1
        MOVE.L    qHead(A1),D1
        BEQ.S     OSEVENT_NOMATCH
OSEVENT_WALK:
        MOVEA.L   D1,A1
        MOVE.W    evtQWhat(A1),D1
        BTST.L    D1,D0
        BNE.S     OSEVENT_RETURN
        MOVE.L    (A1),D1  ; qLink
        BNE.S     OSEVENT_WALK
OSEVENT_NOMATCH:
        AND.W     SysEvtMask,D0
        TST.W     KeyLast  ; high byte is the key code, low byte the keyboard byte
        BEQ.S     OSEVENT_NONE
        BTST.B    #5,D0  ; autoKey
        BEQ.S     OSEVENT_NONE
        MOVE.L    Ticks,D1
        MOVE.L    D1,D2
        SUB.L     KeyTime,D1
        CMP.W     KeyThresh,D1  ; a negative low word is 32768 to 65535 ticks
        BLT.S     OSEVENT_NONE
        SUB.L     KeyRepTime,D2
        CMP.W     KeyRepThresh,D2
        BLT.S     OSEVENT_NONE
        MOVE.L    Ticks,KeyRepTime
        MOVE.L    A0,-(SP)
        MOVEA.W   #5,A0  ; autoKey
        MOVEQ     #0,D0
        MOVE.W    KeyLast,D0
        BSR.W     PostEvent
        MOVEA.L   A0,A1
        MOVEA.L   (SP)+,A0
OSEVENT_RETURN:
        MOVE.W    (SP)+,SR
        MOVEQ     #4,D0  ; four longs, the 16-byte event record
        MOVEM.L   A0-A1,-(SP)
        ADDQ.L    #6,A1
OSEVENT_COPY_LOOP:
        MOVE.L    (A1)+,(A0)+
        SUBQ.W    #1,D0
        BNE.S     OSEVENT_COPY_LOOP
        MOVEM.L   (SP)+,A0-A1
        RTS
OSEVENT_NONE:
        BSR.W     FILL_EVENT_FIELDS
        MOVE.W    (SP)+,SR
        CLR.W     (A0)  ; a null event number is 0
        CLR.L     evtMessage(A0)
        MOVEQ     #-1,D0
        RTS
;---------------------------------------------------------------------------------------------------
; GetOSEvent                                                                                $00387C

; The trap _GetOSEvent ($A031). Same as OSEventAvail, then removes the
; event. A null event is not on the queue. Dequeue's D0 is replaced with 0.

; In:    D0.W  the mask of event numbers the caller wants
;        A0.L  the 16-byte event record to fill
; Out:   D0.L  0, or -1 for a null event
;        the caller's record
; Uses:  D1, D2, A0, A1
; Doc:   Inside Macintosh Vol II, the Operating System Event Manager
; Apple: OS/OSEventMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
GetOSEvent:
        BSR.W     OSEventAvail
        BNE.S     GETOSEVENT_DONE
        MOVEA.L   A1,A0
        LEA       EventQueue,A1
        BSR.S     DEQUEUE_INVALIDATE
        MOVEQ     #0,D0
GETOSEVENT_DONE:
        RTS
;---------------------------------------------------------------------------------------------------
; DEQUEUE_INVALIDATE                                                                        $00388E

; Removes the element and marks it free with -1, so PostEvent can use the
; buffer. Dequeue returns with RTE and leaves A0 as the element. qLink is
; left as Dequeue left it.

; In:    A0.L  the queue element
;        A1.L  EventQueue
; Out:   the element is off the queue and its event number is -1
; Uses:  D0
; Apple: OS/OSEventMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
DEQUEUE_INVALIDATE:
        JSR       Dequeue(PC)
        MOVE.W    #$FFFF,evtQWhat(A0)
        RTS
;---------------------------------------------------------------------------------------------------
; FlushEvents                                                                               $00389A

; The trap _FlushEvents ($A032). The low word of D0 is the mask of events
; to remove. The high word, moved into D1, is the mask of events that stop
; the walk. The interrupt mask is raised to 1. qLink is read before a
; possible dequeue. An event whose stop bit is set stays on the queue and
; ends the walk, even when its remove bit is also set. Any other event
; with its remove bit set is dequeued and marked free. D2 is 0 when the
; walk reaches the end. The low word of D0 becomes D2. The high word of D0
; is still the stop mask.

; RTE restores the status word saved on entry, including the interrupt
; mask, and returns to the caller. The dispatcher then tests D0.W.

; In:    D0.L  low word: events to remove. High word: where to stop.
; Out:   D0.W  the event that stopped the walk, or 0
; Uses:  D1-D4, A0, A1
; Doc:   Inside Macintosh Vol II, the Operating System Event Manager
; Apple: OS/OSEventMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
FlushEvents:
        MOVE.W    SR,-(SP)
        MOVEM.L   D3-D4,-(SP)
        MOVE.L    D0,D1
        SWAP      D1
        MOVE.W    D0,D4
        LEA       EventQueue,A1
        ORI.W     #$0100,SR  ; interrupt mask 1
        MOVE.L    qHead(A1),D3
        BEQ.S     FLUSH_QUEUE_EMPTY
FLUSH_WALK_LOOP:
        MOVEA.L   D3,A0
        MOVE.L    (A0),D3  ; qLink, read before this element can be removed
        MOVE.W    evtQWhat(A0),D2
        BTST.L    D2,D1  ; the stop mask wins
        BNE.S     FLUSH_EXIT
        BTST.L    D2,D4
        BEQ.S     FLUSH_NEXT_ENTRY
        BSR.S     DEQUEUE_INVALIDATE
FLUSH_NEXT_ENTRY:
        TST.L     D3
        BNE.S     FLUSH_WALK_LOOP
FLUSH_QUEUE_EMPTY:
        MOVEQ     #0,D2
FLUSH_EXIT:
        MOVEM.L   (SP)+,D3-D4
        MOVE.W    D2,D0
        RTE  ; the status word saved on entry, then back to the caller
