; SNDADDMODIFIER.s
; _SndAddModifier: puts a modifier before all other modifiers of a channel, and sends it an initCmd
; $005850-$005984
;
; The start of CallPascal.s also tells about this file.
;
; FAULTS. SNDADDMODIFIER has a fault.

;---------------------------------------------------------------------------------------------------
; SNDADDMODIFIER                                                                            $005850
;
; _SndAddModifier: puts a modifier before all other modifiers of a channel, and sends it an initCmd.
; The first one that a channel gets is its synthesizer. The code of the modifier is a routine of the
; program, or a 'snth' resource that this routine loads and locks.
;
; There is a fault: the new modifier is in the list before it gets the initCmd, and the interrupts
; stay on. If the channel does not wait and its queue has commands, the timer interrupt can send
; them to the modifier first.
;
; In:    4(SP).L  init, a parameter for the modifier
;        8(SP).W  ID of the 'snth' resource, if there is no address
;        $A(SP).L address of the modifier, or NIL
;        $E(SP).L channel
; Out:   $12(SP).W 0, badChannel, resProblem, or an error of the Resource Manager or the Memory
;        Manager
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh V, The Sound Manager, Sound Manager Routines
;---------------------------------------------------------------------------------------------------
SNDADDMODIFIER:
        LINK.W    A6,#-8
        MOVEM.L   D3-D6/A2-A3,-(SP)
        MOVE.L    $E(A6),D3                     ; address of the modifier
        MOVE.W    $C(A6),D4                     ; ID of the resource
        MOVE.L    8(A6),D5                      ; init
        MOVE.L    $12(A6),-(SP)                 ; channel
        JSR       checkChannel(PC)
        MOVE.B    D0,D0                         ; test the result, a byte
        ADDQ.L    #4,SP
        BEQ.S     SNDADDMODIFIER.good
        MOVE.W    #badChannel,D0
        BRA.W     SNDADDMODIFIER.exit
SNDADDMODIFIER.good:
        TST.L     D3
        BNE.S     SNDADDMODIFIER.makeStub       ; the program gave a routine
        TST.W     D4
        BNE.S     SNDADDMODIFIER.resource
        CLR.W     D0                            ; no routine and no ID: no modifier, and no error
        BRA.W     SNDADDMODIFIER.exit
        ; Load the 'snth' resource. ResLoad must be TRUE for this, and gets its old value back.
SNDADDMODIFIER.resource:
        MOVEQ     #0,D6
        MOVE.B    ResLoad,D6
        MOVE.B    #1,-(SP)
        _SetResLoad
        SUBQ.L    #4,SP
        MOVE.L    #synthCodeRsrc,-(SP)
        MOVE.W    D4,-(SP)
        _RGetResource
        MOVE.L    (SP)+,D0
        MOVEA.L   D0,A3
        CMPA.W    #0,A3
        BEQ.W     SNDADDMODIFIER.resError
        TST.L     (A3)                          ; empty handle: the resource is not in memory
        BNE.S     SNDADDMODIFIER.loaded
SNDADDMODIFIER.resError:
        SUBQ.L    #2,SP
        _ResError
        MOVE.W    (SP)+,D0
        MOVE.W    D0,D3
        BEQ.S     SNDADDMODIFIER.noError
        MOVE.W    D3,D0
        EXT.L     D0
        BRA.S     SNDADDMODIFIER.restore
SNDADDMODIFIER.noError:
        MOVE.L    #resProblem,D0                ; there is no error number, thus use this one
SNDADDMODIFIER.restore:
        MOVE.W    D0,D3                         ; keep the error during _SetResLoad
        MOVE.B    D6,-(SP)
        _SetResLoad
        MOVE.W    D3,D0
        BRA.W     SNDADDMODIFIER.exit
SNDADDMODIFIER.loaded:
        MOVE.B    D6,-(SP)
        _SetResLoad
SNDADDMODIFIER.makeStub:
        PEA       msSize
        JSR       NewPtr(PC)
        MOVEA.L   D0,A2
        CMPA.W    #0,A2
        ADDQ.L    #4,SP
        BNE.S     SNDADDMODIFIER.fill
        JSR       MemError(PC)
        BRA.W     SNDADDMODIFIER.exit
SNDADDMODIFIER.fill:
        CLR.L     msCount(A2)                   ; no tickleCmd
        CLR.L     msEvery(A2)
        CLR.L     msUser(A2)
        CLR.B     msFlags(A2)
        TST.L     D3
        BNE.S     SNDADDMODIFIER.program        ; a routine of the program
        ORI.B     #1,msFlags(A2)                ; bit 0: a resource, locked by the Sound Manager
        ; If another stub uses the resource, the resource is locked now. The state from before the
        ; lock is in that stub.
        MOVE.L    (A3),-(SP)
        JSR       findModifier(PC)
        MOVEA.L   D0,A0
        CMPA.W    #0,A0
        ADDQ.L    #4,SP
        BEQ.S     SNDADDMODIFIER.getState       ; no other stub
        MOVE.B    msHState(A0),msHState(A2)
        BRA.S     SNDADDMODIFIER.lock
SNDADDMODIFIER.getState:
        MOVE.L    A3,-(SP)
        JSR       HGetState(PC)
        MOVE.B    D0,msHState(A2)
        ADDQ.L    #4,SP
SNDADDMODIFIER.lock:
        MOVE.L    A3,-(SP)
        JSR       HLock(PC)
        MOVE.L    (A3),msCode(A2)
        ADDQ.L    #4,SP
        BRA.S     SNDADDMODIFIER.link
SNDADDMODIFIER.program:
        MOVE.L    D3,msCode(A2)
SNDADDMODIFIER.link:
        MOVEA.L   $12(A6),A0                    ; the new stub becomes the first of the channel
        MOVE.L    firstMod(A0),msNext(A2)
        MOVEA.L   $12(A6),A0
        MOVE.L    A2,firstMod(A0)
        MOVE.W    #initCmd,amCmd(A6)
        MOVE.L    D5,amCmd+param2(A6)
        MOVE.L    A2,-(SP)
        PEA       amCmd(A6)                     ; the other stubs get it too, unless the modifier changes it to a nullCmd
        MOVE.L    $12(A6),-(SP)
        JSR       processCommandFrom(PC)
        CLR.W     D0
        LEA       $C(SP),SP
SNDADDMODIFIER.exit:
        MOVE.W    D0,$16(A6)
        MOVEM.L   -$20(A6),D3-D6/A2-A3
        UNLK      A6
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDA.L    #$E,SP                        ; remove the arguments
        JMP       (A0)
