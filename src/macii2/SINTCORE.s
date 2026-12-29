; SINTCORE.s
; The queues for the slot interrupts, and the traps _SIntInstall and _SIntRemove
; $005CAC-$005DB2
;
; This introduction is about the 2 files SINTCORE.s and DTCORE.s.
;
; These files put routines into the queues for the interrupts of the NuBus cards. The code that
; calls these routines is in IntHnd.s: SLOTINT for the slots, and VDISPTCH for the deferred
; tasks. INITSLOTS makes the queues before the Slot Manager starts.
;
; SLOT INTERRUPTS. All 6 slots have the same interrupt, at level 2. SlotQDT points to a table of 6
; addresses, one queue header for each slot. The driver of a card puts its routine into the queue of
; its slot with _SIntInstall, and removes it with _SIntRemove. The element of the queue:
;
;     $00  sqLink   the next element
;     $04  sqType   6
;     $06  sqPrio   the priority, 0 to 255
;     $08  sqAddr   the routine. It returns 0 in D0.W if the interrupt is from a different source
;     $0C  sqParm   a value that the routine gets in A1
;
; SlotPrTbl points to a table with the priority and the number of each slot. SLOTINT examines the
; slots in the order of this table, the highest priority first. The priority of a slot is the
; highest that one of its routines had. _SIntRemove does not make it lower. In the queue of one
; slot, the order is opposite: the routine with the lowest priority is first.
;
; DEFERRED TASKS. An interrupt routine keeps out all interrupts of its level and below. Thus a card
; can give the long part of its work to a deferred task. _DTInstall puts the task into DTQueue. An
; interrupt routine can also call this code through the vector JDTInstall. At the end of an
; interrupt, VDISPTCH calls the tasks with all interrupts on, and removes them. It does this only if
; the level before the interrupt was 0. The element of the queue:
;
;     $00  dtLink   the next element
;     $04  dtType   7
;     $08  dtAddr   the routine
;     $0C  dtParm   a value that the routine gets in A1
;
; FAULTS. SINTINSTALL has a fault.

;---------------------------------------------------------------------------------------------------
; INITSDTBL                                                                                 $005CAC
;
; Makes the queues for the slot interrupts in the system heap: a table of 6 addresses, and an empty
; queue header for each slot.
;
; Map:   INITSDTBL and SINTCORE
; In:    none
; Out:   D0.L  0, or the memory error
;        SlotQDT.L  the table, slot $9 first
; Uses:  D0, D1, A0, A1
; Apple: OS/SlotMgr/SlotInterrupts.a:556-589, InitSDTbl (a later form, with one block for all slots)
;---------------------------------------------------------------------------------------------------
INITSDTBL:
SINTCORE:
        MOVEQ     #$18,D0                       ; 6 addresses
        _NewPtrSysClear
        BNE.S     INITSDTBL.exit                ; no memory
        MOVE.L    A0,SlotQDT
        MOVEA.L   A0,A1
        MOVEQ     #5,D1                         ; 6 slots
INITSDTBL.queue:
        MOVEQ     #$A,D0                        ; size of a queue header: flags, first element, last element
        _NewPtrSysClear
        BNE.S     INITSDTBL.exit                ; no memory
        MOVE.L    A0,(A1)+
        DBF       D1,INITSDTBL.queue
        MOVEQ     #0,D0
INITSDTBL.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; INITSPTBL                                                                                 $005CCA
;
; Makes the table that gives the order in which SLOTINT looks at the slots. Each entry has a
; priority (word) and a slot number less 9 (word). At the start all priorities are 0, and slot $E is
; the first.
;
; In:    none
; Out:   D0.L  0, or the memory error
;        SlotPrTbl.L  the table, 6 entries
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
INITSPTBL:
        MOVEQ     #$18,D0                       ; 6 entries of 4 bytes
        _NewPtrSysClear
        BNE.S     INITSPTBL.exit                ; no memory
        MOVE.L    A0,SlotPrTbl
        MOVEQ     #5,D0                         ; slot $E
INITSPTBL.entry:
        MOVE.L    D0,(A0)+
        DBF       D0,INITSPTBL.entry
        MOVEQ     #0,D0
INITSPTBL.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; SINTINSTALL                                                                               $005CE0
;
; _SIntInstall: puts an interrupt routine into the queue of a slot. SLOTINT calls the routines of a
; queue in sequence, until one says that the interrupt was its own. The routine also moves the slot
; to its new place in SlotPrTbl, if the new priority is higher than each earlier one of that slot.
; Apple names an error here. Between slots, the priority $FF is the first, but in the queue of one
; slot it is the last. System 7.0 corrects this.
;
; In:    A0.L  queue element: sqType = 6, sqPrio (only the low byte), sqAddr, sqParm
;        D0.W  slot, $9 to $E
; Out:   D0.L  0, vTypErr, or slotNumErr
; Uses:  D0-D2, A0, A1
; Apple: OS/SlotMgr/SlotInterrupts.a:142-192 (new code, with no order between
;        slots). Lines 166-170 tell about the error
; Doc:   Inside Macintosh V, The Device Manager, Slot Device Interrupts, pages V-426 to V-428
;---------------------------------------------------------------------------------------------------
SINTINSTALL:
        CMPI.W    #sIQType,sqType(A0)
        BEQ.S     SINTINSTALL.checkSlot
        MOVEQ     #vTypErr,D0
        BRA.S     SINTINSTALL.error
SINTINSTALL.checkSlot:
        BSR.W     CHKSLOT
        BEQ.S     SINTINSTALL.install
SINTINSTALL.error:
        RTS
SINTINSTALL.install:
        MOVE.W    D1,D0                         ; slot number less 9
        MOVE.W    SR,-(SP)
        ORI.W     #$200,SR                      ; no slot interrupts
        MOVE.L    D0,-(SP)
        LSL.W     #2,D0
        MOVEA.L   SlotQDT,A1
        MOVEA.L   0(A1,D0.W),A1
        ADDQ.W    #qHead,A1                     ; A1 = address of the first link
        CLR.L     sqLink(A0)
        MOVE.L    (A1),D0                       ; the first element
        BNE.S     SINTINSTALL.search
        MOVE.L    A0,(A1)+                      ; empty queue: first and last element
        MOVE.L    A0,(A1)
        BRA.S     SINTINSTALL.priority
        ; The queue has elements. The loop puts the new one before the first element with a priority
        ; that is not lower.
        ; Thus the lowest priority comes first, which is the error that Apple names.
SINTINSTALL.search:
        MOVEM.L   A2-A3,-(SP)
        MOVEA.L   A1,A3                         ; A3 = qHead of the header
        MOVE.W    sqPrio(A0),D1
        ANDI.W    #$FF,D1
        MOVEA.L   D0,A2
SINTINSTALL.compare:
        CMP.W     sqPrio(A2),D1
        BLS.S     SINTINSTALL.before            ; put it before this element
        MOVE.L    sqLink(A2),D0
        BEQ.S     SINTINSTALL.atEnd             ; the end of the queue
        MOVEA.L   A2,A1
        MOVEA.L   D0,A2
        BRA.S     SINTINSTALL.compare
SINTINSTALL.before:
        MOVE.L    A0,sqLink(A1)                 ; qHead or the link of the element before
        MOVE.L    A2,sqLink(A0)
        BRA.S     SINTINSTALL.restore
SINTINSTALL.atEnd:
        MOVE.L    A0,sqLink(A2)
        MOVE.L    A0,qTail-qHead(A3)
SINTINSTALL.restore:
        MOVEM.L   (SP)+,A2-A3
SINTINSTALL.priority:
        MOVE.L    (SP)+,D0                      ; slot number less 9
        MOVE.W    sqPrio(A0),D1
        ANDI.W    #$FF,D1
        MOVEA.L   SlotPrTbl,A0
        ; Find the entry of the slot in SlotPrTbl.
SINTINSTALL.findSlot:
        MOVE.L    (A0)+,D2
        CMP.W     D0,D2
        BNE.S     SINTINSTALL.findSlot
        SWAP      D2
        CMP.W     D1,D2
        BCC.S     SINTINSTALL.done              ; the slot has this priority or a higher one: no change
        ; Find the new place of the slot. The table has the highest priority first.
        MOVEA.L   SlotPrTbl,A0
SINTINSTALL.findPlace:
        MOVE.L    (A0)+,D2
        CMP.W     D0,D2
        BEQ.S     SINTINSTALL.setPriority       ; the slot is already in its place: only change the priority
        SWAP      D2
        CMP.W     D1,D2
        BCC.S     SINTINSTALL.findPlace         ; this entry stays before the slot
        MOVE.W    D1,-4(A0)                     ; the new entry goes here
        MOVE.W    D0,-2(A0)
        SWAP      D2                            ; D2 = the entry that was here
        ; Move the entries down, up to the old place of the slot.
SINTINSTALL.moveDown:
        MOVE.L    (A0),D1
        MOVE.L    D2,(A0)+
        CMP.W     D1,D0
        BEQ.S     SINTINSTALL.done              ; that was the old entry of the slot
        MOVE.L    D1,D2
        BRA.S     SINTINSTALL.moveDown
SINTINSTALL.setPriority:
        MOVE.W    D1,-4(A0)
SINTINSTALL.done:
        MOVE.W    (SP)+,SR
        MOVEQ     #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; SINTREMOVE                                                                                $005D90
;
; _SIntRemove: takes an interrupt routine out of the queue of a slot. The priority of the slot in
; SlotPrTbl does not change.
;
; In:    A0.L  queue element
;        D0.W  slot, $9 to $E
; Out:   D0.L  0, vTypErr, qErr, or slotNumErr
; Uses:  D0, D1, A1
; Apple: OS/SlotMgr/SlotInterrupts.a:195-224 (new code)
;---------------------------------------------------------------------------------------------------
SINTREMOVE:
        CMPI.W    #sIQType,sqType(A0)
        BEQ.S     SINTREMOVE.checkSlot
        MOVEQ     #vTypErr,D0
        BRA.S     SINTREMOVE.exit
SINTREMOVE.checkSlot:
        BSR.W     CHKSLOT
        BNE.S     SINTREMOVE.exit               ; a wrong slot
        MOVE.W    D1,D0
        MOVEA.L   SlotQDT,A1
        LSL.W     #2,D0
        MOVEA.L   0(A1,D0.W),A1
        _Dequeue
SINTREMOVE.exit:
        RTS
