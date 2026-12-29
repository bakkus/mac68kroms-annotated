; SEXEC.s
; Copies an SExecBlock from the declaration ROM of a card to RAM, executes it, and disposes of the
; copy
; $004580-$0045E6
;
; The start of SREADBYTE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SEXEC                                                                                     $004580
;
; Copies an SExecBlock from the declaration ROM of a card to RAM, executes it, and disposes of the
; copy.
;
; In:    A0           the parameter block (SpBlock)
;        spSPointer   the list
;        spId         the ID of the entry
;        spSExecPBlk  a parameter block for the code (SEBlock)
; Out:   D0           0 = the code was executed, or an error. The result of the code is in seStatus
;        spResult     the address of the block, which is not valid now
; Uses:  D0, D2, A1
; Apple: OS/SlotMgr/SlotMgr.a:975-1104 (SlotExec)
; Doc:   Inside Macintosh V-452
;---------------------------------------------------------------------------------------------------
SEXEC:
        BRA.S     SExecBody

;---------------------------------------------------------------------------------------------------
; CkExecHeader                                                                              $004582
;
; Tests the header of an SExecBlock, and finds its code. The start of SEXEC jumps over this routine
; to SExecBody.
;
; In:    A2           the block in RAM
; Out:   D0           0, smCodeRevErr or smCPUErr. The condition codes agree with it
;        A2           the first instruction, if D0 is 0
; Uses:  D0, A1, A2
; Name:  ours, Revision2 in SlotMgr.a:1019
; Apple: OS/SlotMgr/SlotMgr.a:1003-1048 (Revision2)
; Doc:   Designing Cards and Drivers, page 8-3
;---------------------------------------------------------------------------------------------------
CkExecHeader:
        CMPI.B    #sExec2,(A2)
        BEQ.S     CkExecHeader.revisionOK
        MOVE.L    #smCodeRevErr,D0
        BRA.S     CkExecHeader.done
CkExecHeader.revisionOK:
        CMPI.B    #sCPU68020,exCPUId(A2)        ; code for a 68000 or a 68020
        BLS.S     CkExecHeader.cpuOK
        MOVE.L    #smCPUErr,D0
        BRA.S     CkExecHeader.done
CkExecHeader.cpuOK:
        ADDQ.L    #exCodeOffset,A2
        MOVEA.L   (A2),A1                       ; the offset counts from its own field
        ADDA.L    A1,A2
        MOVEQ     #0,D0
CkExecHeader.done:
        RTS
SExecBody:
        MOVEM.L   D3-D4/A2-A3,-(SP)
        MOVE.L    spSPointer(A0),-(SP)
        MOVEQ     #sGetBlock,D0                 ; spResult = a copy of the block in RAM
        _SlotManager
        BNE.S     CkExecHeader.done2
        MOVEA.L   (A0),A2
        MOVEA.L   A2,A3                         ; A3 = the block, for sDisposePtr
        BSR.S     CkExecHeader
        BNE.S     CkExecHeader.dispose          ; not usable
        MOVEM.L   D0-A6,-(SP)                   ; the code can change all registers
        MOVEA.L   spSExecPBlk(A0),A0            ; the code gets its parameter block in A0
        ; This code does not clear the instruction cache before the jump. The source of 1994
        ; clears it (SlotMgr.a:1083).
        JSR       (A2)                          ; the code of the card
        MOVEM.L   (SP)+,D0-A6
        MOVEQ     #noErr,D0
CkExecHeader.dispose:
        EXG       D0,D2                         ; D2 = the status
        MOVE.L    A3,spSPointer(A0)
        MOVEQ     #sDisposePtr,D0
        _SlotManager
        EXG       D2,D0
CkExecHeader.done2:
        MOVE.L    (SP)+,spSPointer(A0)          ; the list again
        MOVEM.L   (SP)+,D3-D4/A2-A3
        RTS
