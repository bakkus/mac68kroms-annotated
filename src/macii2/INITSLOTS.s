; INITSLOTS.s
; Starts the queues for the slots, the Deferred Task Manager and the Slot Manager
; $000E32-$000E80
;
; The start of GNEFilter.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; INITSLOTS                                                                                 $000E32
;
; Starts everything for the slots: the queues for the slot interrupts and for the vertical blanks of
; the cards, the Deferred Task Manager and the Slot Manager. The Slot Manager also executes the
; first start code of each card. An error goes to CritErr and does not return. CritErr shows the sad
; Macintosh only if a video card is ready, thus not after power-on.
;
; In:    WarmStart  'WLSC' = a warm start
; Out:   none. After an error, Critical gets D7 = $1F and in D6 the step: 1 to 3, or the error of
;        the Slot Manager
; Uses:  D0, D1, A0-A2
;---------------------------------------------------------------------------------------------------
INITSLOTS:
        JSR       INITSDTBL(PC)                 ; the interrupt queue of each slot
        BEQ.S     INITSLOTS.vblQueues
        MOVEQ     #1,D6                         ; step 1
INITSLOTS.sadMac:
        MOVEQ     #$1F,D7                       ; the first error code: the slots
        BRA.W     Critical
INITSLOTS.vblQueues:
        JSR       INITVBLQS(PC)                 ; the VBL queue of each slot
        BEQ.S     INITSLOTS.priorities
        MOVEQ     #2,D6                         ; step 2
        BRA.S     INITSLOTS.sadMac
INITSLOTS.priorities:
        JSR       INITSPTBL(PC)                 ; the table with the order of the slots
        BEQ.S     INITSLOTS.deferred
        MOVEQ     #3,D6                         ; step 3
        BRA.S     INITSLOTS.sadMac
INITSLOTS.deferred:
        LEA       DTQueue,A1                    ; an empty queue of deferred tasks
        JSR       InitQueue(PC)
        LEA       DTINSTALL(PC),A1
        MOVE.L    A1,JDTInstall                 ; the vector of _DTInstall
        MOVEQ     #0,D0
        CMPI.L    #wmStConst,WarmStart
        BNE.S     INITSLOTS.slotMgr
        BSET      #fWarmStart,D0                ; tells the Slot Manager and the cards
INITSLOTS.slotMgr:
        JSR       STARTSDECLMGR(PC)
        BEQ.S     INITSLOTS.exit
        MOVE.L    D0,D6                         ; the error
        BRA.S     INITSLOTS.sadMac
INITSLOTS.exit:
        RTS
