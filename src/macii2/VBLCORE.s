; VBLCORE.s
; The traps _VInstall and _VRemove, and the VBL tasks of the slots (OS/VerticalRetraceMgr.a)
; $006344-$0064BA
;
; The start of IntHnd.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; VInstall                                                                                  $006344
;
; The trap _VInstall: adds a task to the VBL queue. The caller can give a phase. Tasks with equal
; counts can then operate in different ticks.
;
; In:    A0    the queue element: vblAddr, vblCount and vblPhase
; Out:   D0.L  noErr, or vTypErr if qType is not vType
; Uses:  D0-D2, A1
; Name:  Apple, VerticalRetraceMgr.a:118
; Map:   VINSTALL and VBLCORE
; Apple: OS/VerticalRetraceMgr.a:87-157
;---------------------------------------------------------------------------------------------------
VInstall:
VBLCORE:
        CMPI.W    #vType,qType(A0)
        BEQ.S     VInstall.typeOK
VTypeError:
        MOVEQ     #-2,D0                        ; vTypErr: this is not a VBL task
        RTS
VInstall.typeOK:
        MOVE.W    vblCount(A0),D1
        BEQ.S     VInstall.QueueIt              ; count 0: ignore the phase
        TST.W     vblPhase(A0)
        BEQ.S     VInstall.QueueIt              ; no phase: the first time is after vblCount ticks
        ; Calculate Ticks MOD vblCount. The quotient can be more than 16 bits, thus 2 divisions are
        ; necessary. The first divides the high word. The next one divides the remainder together
        ; with the low word.
        MOVE.W    SR,-(SP)
        ORI.W     #$100,SR                      ; no VBL interrupt while the routine changes the count
        MOVE.L    Ticks,D0
        SWAP      D0
        MOVEQ     #0,D2
        MOVE.W    D0,D2
        DIVU.W    D1,D2
        SWAP      D2                            ; the remainder of the high word
        MOVE.W    D2,D0                         ; goes above the low word
        SWAP      D0
        DIVU.W    D1,D0
        SWAP      D0                            ; D0.W = Ticks MOD vblCount
        ; Add the phase less this number to the count. The task then operates in those ticks where
        ; Ticks MOD vblCount is the phase. For this, the phase must be less than vblCount, and the
        ; task must write the same count again each time.
        SUB.W     vblPhase(A0),D0
        NEG.W     D0
        BPL.S     VInstall.PhaseDone            ; not negative
        ADD.W     D1,D0                         ; add one full count
VInstall.PhaseDone:
        ADD.W     D0,vblCount(A0)
        MOVE.W    (SP)+,SR
VInstall.QueueIt:
        LEA       VBLQueue,A1
        JSR       Enqueue(PC)
        MOVEQ     #noErr,D0
        RTS

;---------------------------------------------------------------------------------------------------
; VRemove                                                                                   $006394
;
; The trap _VRemove: removes a task from the VBL queue.
;
; In:    A0    the queue element
; Out:   D0.L  noErr, qErr if the element is not in the queue, or vTypErr if qType is not vType
; Uses:  D0
; Apple: OS/VerticalRetraceMgr.a:168-175
; Map:   VREMOVE
;---------------------------------------------------------------------------------------------------
VRemove:
        CMPI.W    #vType,qType(A0)
        BNE.S     VTypeError
        MOVE.L    A1,-(SP)
        LEA       VBLQueue,A1
        JSR       Dequeue(PC)
        MOVEA.L   (SP)+,A1
CORESTUB:
        RTS

;---------------------------------------------------------------------------------------------------
; INITVBLQS                                                                                 $0063AA
;
; Makes the VBL queues of the 6 slots and their tick counts in the system heap, all empty. No slot
; has the primary screen until _AttachVBL selects one.
;
; In:    none
; Out:   D0.L  0, or the memory error
;        SlotVBLQ.L   table of 6 queue headers
;        SlotTICKS.L  table of 6 counts
;        JVBLTask.L   DOVBLTASK
; Uses:  D0, D1, A0, A2
;---------------------------------------------------------------------------------------------------
INITVBLQS:
        MOVEQ     #$18,D0                       ; 6 addresses
        _NewPtrSysClear
        BNE.S     INITVBLQS.exit                ; no memory
        MOVE.L    A0,SlotVBLQ
        MOVEA.L   A0,A2
        MOVEQ     #5,D1                         ; 6 slots
INITVBLQS.queue:
        MOVEQ     #$A,D0                        ; size of a queue header: flags, first element, last element
        _NewPtrSysClear
        BNE.S     INITVBLQS.exit                ; no memory
        MOVE.L    A0,(A2)+
        DBF       D1,INITVBLQS.queue
        CLR.L     ScrnVBLPtr
        LEA       DOVBLTASK(PC),A0
        MOVE.L    A0,JVBLTask
        MOVEQ     #$18,D0                       ; 6 longs
        _NewPtrSysClear
        BNE.S     INITVBLQS.exit                ; no memory
        MOVE.L    A0,SlotTICKS
        MOVEQ     #0,D0
INITVBLQS.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; SLOTVINSTALL                                                                              $0063DE
;
; _SlotVInstall: adds a task to the VBL queue of a slot. The count is in VBLs of the screen card in
; that slot, not in ticks. The caller can give a phase. Tasks with equal counts can then operate at
; different VBLs.
;
; In:    A0.L  the queue element: vblAddr, vblCount and vblPhase
;        D0.W  slot, $9 to $E
; Out:   D0.L  0, vTypErr if qType is not vType, or slotNumErr
; Uses:  D0-D2, A1
; Apple: OS/VerticalRetraceMgr.a:309-331 (new code)
; Doc:   Inside Macintosh V, The Vertical Retrace Manager
;---------------------------------------------------------------------------------------------------
SLOTVINSTALL:
        CMPI.W    #vType,qType(A0)
        BEQ.S     SLOTVINSTALL.typeOK
SlotVTypeErr:
        MOVEQ     #vTypErr,D0                   ; this is not a VBL task
        RTS
SLOTVINSTALL.typeOK:
        BSR.W     CHKSLOT
        BNE.S     SLOTVINSTALL.exit             ; not a good slot
        MOVE.W    D1,D0                         ; slot number less 9
        MOVE.W    vblCount(A0),D1
        BEQ.S     SLOTVINSTALL.install          ; count 0: ignore the phase
        TST.W     vblPhase(A0)
        BEQ.S     SLOTVINSTALL.install          ; no phase: the first time is after vblCount VBLs
        ; Calculate the VBL count of the slot MOD vblCount. The quotient can be more than 16 bits,
        ; thus 2 divisions are necessary.
        ; The first divides the high word. The next one divides the remainder together with the low
        ; word.
        MOVE.W    SR,-(SP)
        ORI.W     #$200,SR                      ; no slot interrupt while the routine changes the count
        MOVE.L    D0,-(SP)
        MOVEA.L   SlotTICKS,A1
        LSL.W     #2,D0
        MOVE.L    0(A1,D0.W),D0                 ; the VBL count of this slot
        SWAP      D0
        MOVEQ     #0,D2
        MOVE.W    D0,D2
        DIVU.W    D1,D2
        SWAP      D2                            ; the remainder of the high word
        MOVE.W    D2,D0                         ; goes above the low word
        SWAP      D0
        DIVU.W    D1,D0
        SWAP      D0                            ; D0.W = VBL count MOD vblCount
        ; Add the phase less this number to the count. The task then operates in those VBLs where
        ; the VBL count MOD vblCount is the phase. The conditions are the same as in VInstall.
        SUB.W     vblPhase(A0),D0
        NEG.W     D0
        BPL.S     SLOTVINSTALL.add              ; not negative
        ADD.W     D1,D0                         ; add one full count
SLOTVINSTALL.add:
        ADD.W     D0,vblCount(A0)
        MOVE.L    (SP)+,D0
        MOVE.W    (SP)+,SR
SLOTVINSTALL.install:
        MOVEA.L   SlotVBLQ,A1
        LSL.W     #2,D0
        MOVEA.L   0(A1,D0.W),A1
        JSR       Enqueue(PC)
        MOVEQ     #noErr,D0
SLOTVINSTALL.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; SLOTVREMOVE                                                                               $006446
;
; _SlotVRemove: removes a task from the VBL queue of a slot.
;
; In:    A0.L  the queue element
;        D0.W  slot, $9 to $E
; Out:   D0.L  0, vTypErr, slotNumErr, or qErr if the element is not in the queue
; Uses:  D0, D1
; Apple: OS/VerticalRetraceMgr.a:333-351 (new code)
;---------------------------------------------------------------------------------------------------
SLOTVREMOVE:
        CMPI.W    #vType,qType(A0)
        BNE.S     SlotVTypeErr
        BSR.S     CHKSLOT
        BNE.S     SLOTVREMOVE.exit              ; not a good slot
        MOVE.W    D1,D0
        MOVE.L    A1,-(SP)
        MOVEA.L   SlotVBLQ,A1
        LSL.W     #2,D0
        MOVEA.L   0(A1,D0.W),A1
        JSR       Dequeue(PC)
        MOVEA.L   (SP)+,A1
SLOTVREMOVE.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; ATTACHVBL                                                                                 $006468
;
; _AttachVBL: selects the slot that moves the cursor at its VBL.
;
; In:    D0.W  slot, $9 to $E
; Out:   D0.L  0 or slotNumErr
;        ScrnVBLPtr.L  the VBL queue header of the slot
; Uses:  D0, D1, A1
; Apple: OS/VerticalRetraceMgr.a:354-369 (new code)
;---------------------------------------------------------------------------------------------------
ATTACHVBL:
        BSR.S     CHKSLOT
        BNE.S     ATTACHVBL.exit                ; not a good slot
        MOVE.W    D1,D0
        MOVE.W    SR,-(SP)
        ORI.W     #$200,SR                      ; no slot interrupt
        MOVEA.L   SlotVBLQ,A1
        LSL.W     #2,D0
        MOVE.L    0(A1,D0.W),ScrnVBLPtr
        MOVE.W    (SP)+,SR
        MOVEQ     #0,D0
ATTACHVBL.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; DOVBLTASK                                                                                 $006486
;
; _DoVBLTask: does the VBL work for one slot. The interrupt routine of a screen card calls it
; through JVBLTask at each VBL.
;
; In:    D0.W  slot, $9 to $E
; Out:   D0.L  0 or slotNumErr
; Uses:  D0-D3, A0-A3
; Apple: OS/VerticalRetraceMgr.a:372-404 (new code)
; Doc:   Inside Macintosh V, The Vertical Retrace Manager
;---------------------------------------------------------------------------------------------------
DOVBLTASK:
        BSR.S     CHKSLOT
        BNE.S     DOVBLTASK.exit                ; not a good slot
        MOVE.W    D1,D0
        MOVEA.L   SlotVBLQ,A1                   ; the VBL queue header of the slot
        LSL.W     #2,D0
        MOVEA.L   0(A1,D0.W),A1
        JSR       SLOTVBLINT(PC)                ; D0 = 4 * the slot number less 9
        MOVEQ     #0,D0
DOVBLTASK.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; CHKSLOT                                                                                   $00649E
;
; Tests a slot number, and changes it to an index for the slot tables. Only the low byte of the
; number counts.
;
; In:    D0.B  slot number
; Out:   D0.L  0, or slotNumErr if the slot is not $9 to $E. The Z flag shows it
;        D1.W  slot number less 9
; Uses:  D0, D1
;---------------------------------------------------------------------------------------------------
CHKSLOT:
        ANDI.W    #$FF,D0
        MOVE.W    D0,D1
        MOVE.L    #slotNumErr,D0
        CMPI.W    #$E,D1
        BGT.S     CHKSLOT.exit                  ; above slot $E
        SUBI.W    #9,D1
        BLT.S     CHKSLOT.exit                  ; below slot $9
        MOVEQ     #0,D0
CHKSLOT.exit:
        RTS
