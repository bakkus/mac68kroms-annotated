; Events.s
; Operating System Event Manager (OS/OSEventMgr.a)
; $00796C-$007AD4
;
; This module keeps the event queue. Interrupt handlers put events into it with _PostEvent, for
; example for a key, the mouse button or a disk. The Toolbox Event Manager in MISCMGR.s
; gets them with _GetOSEvent, and adds the activate and update events.
;
; THE QUEUE. An element has 22 bytes.
;
;     0      qLink, the next event
;     4      qType
;     6      the event number, or -1 if the element is free
;     8      the message
;     $C     the time in ticks
;     $10    the mouse position
;     $14    the modifier keys and the mouse button, one byte each
;
; The 16 bytes from offset 6 are the event record that a program gets. InitEvents in
; InitEvents.s makes all elements at the start, because an interrupt handler cannot allocate
; memory. The boot blocks give their number. If no element is free, a new event replaces the first
; one of the queue.
;
; MASKS. A mask has one bit for each event number. PostEvent ignores an event if its bit in
; SysEvtMask is 0. InitEvents sets all bits but the one for key-up. FlushEvents removes an event
; only if its bit in FlEvtMask is 1. This mask has a 0 for the disk event, and thus a program cannot
; remove a disk event with _FlushEvents.
;
; AUTOKEY. No interrupt handler makes the autoKey events. When a key goes down, the keyboard driver
; in KBDMNGR.s keeps its message in HiKeyLast and KeyLast, and the time in KeyTime. OSEventAvail
; makes the event when the caller wants autoKey events, and the queue has no event for the caller.
; KeyThresh is the time before the first autoKey event, and KeyRepThresh is the time from one to the
; next.
;
; FAULTS. OSEventAvail has faults.

;---------------------------------------------------------------------------------------------------
; Events                                                                                    $00796C
;
; The trap _PostEvent. It puts an event into the event queue, with the time, the mouse position and
; the modifier keys. The interrupt handlers of the mouse, the keyboard and the disks call it. Thus
; it cannot allocate memory, and it uses the fixed buffers that start at SysEvtBuf. If all buffers
; are in use, the routine discards the first event of the queue and uses its buffer.
;
; Map:   EVENTS and POSTEVENT
; In:    A0.W  the event number
;        D0.L  the event message
; Out:   D0.L  0, or 1 (evtNotEnb) if SysEvtMask does not permit this event
;        A0.L  the queue element, if D0 is 0 (the trap $A02F does not give it to its caller, but the
;              trap $A12F, _PPostEvent, does, and OSEventAvail uses it)
; Uses:  D0-D2, A0, A1
; Apple: OS/OSEventMgr.a:239-290, PostEvent
;---------------------------------------------------------------------------------------------------
Events:
POSTEVENT:
        MOVE.W    SysEvtMask,D2
        MOVE.W    A0,D1
        BTST      D1,D2                         ; one bit of the mask for each event number
        BNE.S     Events.GetFreeOne             ; the mask permits the event
        MOVEQ     #evtNotEnb,D0
        RTS
Events.GetFreeOne:
        MOVE.W    SR,-(SP)
        MOVE.L    D0,-(SP)
        MOVE.W    A0,-(SP)
        MOVEA.L   SysEvtBuf,A0
        ADDQ.L    #evtQWhat,A0                  ; A0 = the event record of the first buffer
        MOVEQ     #evtQBlkSize,D0
        MOVEQ     #-1,D1                        ; the event number -1 shows that a buffer is free
        SUBA.W    D0,A0                         ; the loop starts with an addition
        MOVE.W    EvtBufCnt,D2                  ; the number of buffers minus 1
        ORI.W     #$700,SR                      ; no interrupts: an interrupt handler can also post an event
Events.GetEbufLoop:
        ADDA.W    D0,A0
        CMP.W     (A0),D1
        DBEQ      D2,Events.GetEbufLoop
        LEA       EventQueue,A1                 ; LEA does not change the condition codes
        BEQ.S     Events.GotEvtElement          ; the buffer is free
        ; No free buffer. Remove the first event. If the queue has more than one, its last element
        ; does not change.
        MOVEA.L   qHead(A1),A0
        MOVE.L    (A0),qHead(A1)
        ADDQ.L    #evtQWhat,A0
Events.GotEvtElement:
        MOVE.W    (SP)+,(A0)                    ; a free buffer
        MOVE.L    (SP)+,evtMessage(A0)
        BSR.S     FillRecord                    ; the time, the mouse and the modifiers
        SUBQ.L    #evtQWhat,A0
        MOVE.W    #evType,qType(A0)
        JSR       Enqueue(PC)                   ; add it at the end, as _Enqueue does. A1 = EventQueue
        MOVE.W    (SP)+,SR
        MOVEQ     #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; FillRecord                                                                                $0079C6
;
; Puts the current time, the mouse position, the modifier keys and the mouse button into an event
; record.
;
; In:    A0.L  the event record
; Uses:  D1
; Apple: OS/OSEventMgr.a:294-303
;---------------------------------------------------------------------------------------------------
FillRecord:
        MOVE.L    Ticks,evtTicks(A0)
        MOVE.L    Mouse,evtMouse(A0)
        MOVE.W    KeyMap+6,D1                   ; the key codes $30-$3F: the modifiers are $37-$3E
        ROL.W     #1,D1                         ; move Command, key $37, to bit 0
        MOVE.B    D1,evtMeta(A0)
        MOVE.B    MBState,evtMBut(A0)           ; bit 7 is 0 if the button is down
        RTS

;---------------------------------------------------------------------------------------------------
; OSEventAvail                                                                              $0079E4
;
; The trap _OSEventAvail. It gives the first event that the caller wants, and does not remove it
; from the queue. If there is none, the caller wants autoKey events and the last key is down for a
; sufficient time, the routine makes an autoKey event. If not, the caller gets a null event with the
; current time and mouse position.
;
; In:    D0.W  the event mask: one bit for each event number
;        A0.L  the event record for the result, 16 bytes
; Out:   D0.L  0, or -1 for a null event
;        A1.L  the queue element, if D0 is 0 (GetOSEvent uses it)
;        CCR   from D0
; Uses:  D0-D2, A1
; Apple: OS/OSEventMgr.a:357-438
;---------------------------------------------------------------------------------------------------
OSEventAvail:
        LEA       EventQueue,A1
        MOVE.W    SR,-(SP)
        ORI.W     #$700,SR                      ; no interrupts: PostEvent in an interrupt can remove the first element
        MOVE.L    qHead(A1),D1
        BEQ.S     OSEventAvail.TstAutoEvent     ; the queue is empty
OSEventAvail.EventALoop:
        MOVEA.L   D1,A1
        MOVE.W    evtQWhat(A1),D1
        BTST      D1,D0                         ; does the caller want this event?
        BNE.S     OSEventAvail.GotEventAvail    ; yes
        MOVE.L    (A1),D1
        BNE.S     OSEventAvail.EventALoop
OSEventAvail.TstAutoEvent:
        AND.W     SysEvtMask,D0                 ; an event that SysEvtMask does not permit is not possible
        BTST      #autoKeyEvt,D0                ; does the caller want an autoKey event?
        BEQ.S     OSEventAvail.NoEventAvail     ; no, or SysEvtMask does not permit it
        MOVE.W    HiKeyLast,D0                  ; the message of the last key, in 2 variables. PostIt writes it, and a subsequent key code clears it
        SWAP      D0
        MOVE.W    KeyLast,D0
        TST.L     D0
        BEQ.S     OSEventAvail.NoEventAvail     ; no key is down, or a later key code cleared it
        MOVE.L    Ticks,D1
        MOVE.L    D1,D2
        SUB.L     KeyTime,D1                    ; the time since the key went down
        ; A fault: the 2 compares below use signed words. If a key stays down for 32768 ticks (9.1
        ; minutes) or more, the autoKey events stop.
        CMP.W     KeyThresh,D1
        BLT.S     OSEventAvail.NoEventAvail     ; too short for the first autoKey event, or 32,768 to 65,535 ticks (9.1 to 18.2 minutes): a negative word
        SUB.L     KeyRepTime,D2                 ; the time since the last autoKey event
        CMP.W     KeyRepThresh,D2
        BLT.S     OSEventAvail.NoEventAvail     ; too short for the next one, or a negative word: 32,768 to 65,535 ticks
        MOVE.L    Ticks,KeyRepTime
        MOVE.L    A0,-(SP)
        MOVEA.W   #autoKeyEvt,A0
        BSR.W     Events                        ; PostEvent
        MOVEA.L   A0,A1                         ; A1 = the new queue element
        MOVEA.L   (SP)+,A0
        ; A fault: the interrupts are on again before the copy, and before GetOSEvent removes the
        ; event. If all buffers are in use, PostEvent can put a new event into the first element.
        ; The caller can then get parts of the new event, and GetOSEvent removes it from the queue.
OSEventAvail.GotEventAvail:
        MOVE.W    (SP)+,SR
        MOVEQ     #evtBlkSize/4,D0
        MOVEM.L   A0-A1,-(SP)
        ADDQ.L    #evtQWhat,A1
OSEventAvail.copy:
        MOVE.L    (A1)+,(A0)+
        SUBQ.W    #1,D0
        BNE.S     OSEventAvail.copy
        MOVEM.L   (SP)+,A0-A1
        RTS                                     ; D0 = 0 from the loop
OSEventAvail.NoEventAvail:
        BSR.W     FillRecord
        MOVE.W    (SP)+,SR
        CLR.W     (A0)                          ; the event number of a null event is 0
        CLR.L     evtMessage(A0)
        MOVEQ     #-1,D0
        RTS

;---------------------------------------------------------------------------------------------------
; GetOSEvent                                                                                $007A6E
;
; The trap _GetOSEvent. It is the same as OSEventAvail, but it also removes the event from the
; queue.
;
; In:    D0.W  the event mask
;        A0.L  the event record for the result, 16 bytes
; Out:   D0.L  0, or -1 for a null event
; Uses:  D0-D2, A0, A1
; Apple: OS/OSEventMgr.a:461-470
;---------------------------------------------------------------------------------------------------
GetOSEvent:
        BSR.W     OSEventAvail
        BNE.S     GetOSEvent.EventDone          ; a null event is not in the queue
        MOVEA.L   A1,A0
        LEA       EventQueue,A1
        BSR.S     DeleteEvt
        MOVEQ     #0,D0
GetOSEvent.EventDone:
        RTS

;---------------------------------------------------------------------------------------------------
; DeleteEvt                                                                                 $007A80
;
; Removes an event from the queue and makes its buffer free.
;
; In:    A0.L  the queue element
;        A1.L  EventQueue
; Uses:  D0
; Apple: OS/OSEventMgr.a:484-486
; Name:  Apple, OSEventMgr.a:484
;---------------------------------------------------------------------------------------------------
DeleteEvt:
        JSR       Dequeue(PC)
        MOVE.W    #-1,evtQWhat(A0)              ; -1: PostEvent can use the buffer
        RTS

;---------------------------------------------------------------------------------------------------
; FlushEvents                                                                               $007A8C
;
; The trap _FlushEvents. It removes events from the queue, until it finds an event of a type that
; the caller gives as the stop mask.
;
; In:    D0.L  low word: the mask of the events to remove. High word: the stop mask
; Out:   D0.L  the number of the event that stopped the routine, or 0 if it examined all events
; Uses:  D0-D2, A0, A1
; Apple: OS/OSEventMgr.a:508-549
;---------------------------------------------------------------------------------------------------
FlushEvents:
        MOVE.W    SR,-(SP)
        MOVEM.L   D3-D4,-(SP)
        MOVEQ     #-1,D1                        ; not related to events: -1 in LastSPExtra is for the Font Manager (OSEventMgr.a:70)
        MOVE.L    D1,LastSPExtra
        MOVE.L    D0,D1
        SWAP      D1                            ; D1 = the stop mask
        MOVE.W    D0,D4
        AND.W     FlEvtMask,D4                  ; a mask of the events that a flush can remove. Disk events are not in it (OSEventMgr.a:74-79)
        LEA       EventQueue,A1
        ORI.W     #$700,SR                      ; no interrupts: the queue must not change
        MOVE.L    qHead(A1),D3
        BEQ.S     FlushEvents.AllFlushed
FlushEvents.FEventLoop:
        MOVEA.L   D3,A0
        MOVE.L    (A0),D3                       ; get the next element first, because this one can go away
        MOVE.W    evtQWhat(A0),D2
        BTST      D2,D1
        BNE.S     FlushEvents.FlushStop         ; stop. D2 = the number of this event
        BTST      D2,D4
        BEQ.S     FlushEvents.NoFlush           ; the caller does not want to remove it
        BSR.S     DeleteEvt
FlushEvents.NoFlush:
        TST.L     D3
        BNE.S     FlushEvents.FEventLoop
FlushEvents.AllFlushed:
        MOVEQ     #0,D2                         ; no event stopped the routine
FlushEvents.FlushStop:
        MOVEM.L   (SP)+,D3-D4
        MOVE.W    D2,D0
        EXT.L     D0
        MOVE.W    (SP)+,SR
        RTS
