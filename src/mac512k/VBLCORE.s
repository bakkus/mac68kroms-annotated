; VBLCORE.s
; Vertical retrace tasks, VInstall and VRemove
; $000CEA-$000D38
;
; _VInstall and _VRemove maintain VBLQueue. The vertical-blank interrupt in IntHnd.s runs
; the queue. A VBL task element is:
;
;     0      qLink
;     4      qType, which must be vType (1)
;     6      vblAddr, the routine
;     $A     vblCount, ticks until the next call. 0 means the task does not run again
;     $C     vblPhase, used only by the adjustment below
;
; The phase adjustment is one DIVU of the 32-bit tick count by vblCount. The remainder
; comes back in the high word, and SWAP brings it down. That is Ticks mod vblCount when
; the quotient fits in 16 bits. A quotient that does not fit sets the overflow flag and
; leaves D0 unchanged; this code does not test the flag, so SWAP then uses the high half
; of Ticks. If vblPhase is not 0, vblCount grows by the absolute value of
; (remainder - vblPhase + 1). The later ROM divides the high and low halves of Ticks
; separately and adds a non-negative (phase - remainder) modulo the count. This routine
; does not.
;
; Doc:   Inside Macintosh Vol II, Vertical Retrace Manager
; Apple: OS/VerticalRetraceMgr.a. The phase code there is the later form

;---------------------------------------------------------------------------------------------------
; VInstall                                                                                  $000CEA
;
; The trap _VInstall. Queues the task in A0 on VBLQueue after the count adjustment above.
; A count of 0 is queued unchanged. A phase of 0 leaves the count unchanged.
;
; In:    A0    the VBL task
; Out:   D0.L  noErr, or vTypErr (-2) if qType is not vType
; Uses:  D0, D1, A1
; Doc:   Inside Macintosh Vol II, Vertical Retrace Manager
; Apple: OS/VerticalRetraceMgr.a
;---------------------------------------------------------------------------------------------------
VInstall:
        CMPI.W    #vType,qType(A0)
        BEQ.S     VINSTALL_SYNC
VINSTALL_TYPERR:
        MOVEQ     #-2,D0                        ; vTypErr
        RTS
VINSTALL_SYNC:
        MOVE.W    vblCount(A0),D1
        BEQ.S     VINSTALL_ENQUEUE              ; count 0: queue it and do not adjust
        MOVE.L    Ticks,D0
        DIVU.W    D1,D0                         ; quotient in the low word, remainder above
        SWAP      D0                            ; D0.W = Ticks mod vblCount, if the quotient fit
        MOVE.W    vblPhase(A0),D1
        BEQ.S     VINSTALL_ENQUEUE              ; phase 0: leave vblCount
        SUB.W     D1,D0                         ; remainder - phase
        ADDQ.W    #1,D0
        BPL.S     VINSTALL_PHASE_OK
        NEG.W     D0                            ; absolute value of (remainder - phase + 1)
VINSTALL_PHASE_OK:
        ADD.W     D0,vblCount(A0)
VINSTALL_ENQUEUE:
        LEA       VBLQueue,A1
        JSR       Enqueue(PC)
        MOVEQ     #0,D0                         ; noErr
        RTS

;---------------------------------------------------------------------------------------------------
; VRemove                                                                                   $000D22
;
; The trap _VRemove. Takes the task in A0 off VBLQueue. A task whose qType is not vType
; is not removed.
;
; In:    A0    the VBL task
; Out:   D0.L  noErr, qErr if it is not in the queue, or vTypErr if qType is not vType
;        A1    as on entry
; Uses:  D0
; Doc:   Inside Macintosh Vol II, Vertical Retrace Manager
; Apple: OS/VerticalRetraceMgr.a
;---------------------------------------------------------------------------------------------------
VRemove:
        CMPI.W    #vType,qType(A0)
        BNE.S     VINSTALL_TYPERR
        MOVE.L    A1,-(SP)
        LEA       VBLQueue,A1
        JSR       Dequeue(PC)
        MOVEA.L   (SP)+,A1
        RTS
