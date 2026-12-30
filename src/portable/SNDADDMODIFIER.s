; SNDADDMODIFIER.s
; _SndAddModifier: puts a modifier before all other modifiers of a channel, and sends it an initCmd
; $00F9A8-$00FB36
;
; The start of CallPascal.s also tells about this file.
;
; FAULTS. SNDADDMODIFIER has faults.

;---------------------------------------------------------------------------------------------------
; SNDADDMODIFIER                                                                            $00F9A8
;
; _SndAddModifier: puts a modifier before all other modifiers of a channel, and sends it an initCmd.
; The first one that a channel gets is its synthesizer. The code of the modifier is a routine of the
; program, or a 'snth' resource that this routine loads and locks. It first tries the resource with
; the ID + $800. If there is none and the ID is below $800, it tries the ID itself. The later source
; of Apple's System has the synthesizers for notes, wave tables and sampled sound with the IDs $801,
; $803 and $805.
;
; In:    4(SP).L  init, a parameter for the modifier
;        8(SP).W  ID of the 'snth' resource, if there is no address
;        $A(SP).L address of the modifier, or NIL
;        $E(SP).L channel
; Out:   $12(SP).W 0, badChannel, resProblem, or an error of the Memory Manager. An error of the
;        Resource Manager also gives resProblem
; Uses:  D0-D2, A0, A1 and what a synthesizer or a modifier changes
; Doc:   Inside Macintosh V, The Sound Manager, Sound Manager Routines. Resources/Sys.r:2988-2990
;        (the IDs)
;---------------------------------------------------------------------------------------------------
SNDADDMODIFIER:
        LINK.W    A6,#-$C
        MOVEM.L   D4-D7/A3-A4,-(SP)
        MOVE.W    $C(A6),D6                     ; ID of the resource
        MOVE.L    $12(A6),-(SP)                 ; channel
        JSR       checkChannel(PC)
        TST.B     D0
        ADDQ.L    #4,SP
        BEQ.S     SNDADDMODIFIER.good
        MOVE.W    #badChannel,$16(A6)
        BRA.W     SNDADDMODIFIER.exit
SNDADDMODIFIER.good:
        TST.L     $E(A6)
        BNE.S     SNDADDMODIFIER.makeStub       ; the program gave a routine
        TST.W     D6
        BNE.S     SNDADDMODIFIER.resource
        CLR.W     $16(A6)                       ; no routine and no ID: no modifier, and no error
        BRA.W     SNDADDMODIFIER.exit
        ; Load the 'snth' resource. ResLoad must be TRUE for this, and gets its old value back.
SNDADDMODIFIER.resource:
        MOVE.W    D6,D4
        ADDI.W    #$800,D4
        MOVEQ     #0,D0
        MOVE.B    ResLoad,D0
        MOVE.W    D0,D5                         ; D5 = the old ResLoad
        MOVEQ     #1,D0
        MOVE.B    D0,-(SP)
        _SetResLoad
        SUBQ.L    #4,SP
        MOVE.L    #synthCodeRsrc,-(SP)
        MOVE.W    D4,-(SP)
        JSR       MYGETRESOURCE(PC)
        MOVEA.L   (SP)+,A4
        MOVE.L    A4,D0
        BEQ.S     SNDADDMODIFIER.tryLow         ; no 'snth' with the ID + $800
        ; An empty handle: the resource is not in memory.
        TST.L     (A4)
        BNE.S     SNDADDMODIFIER.loaded
SNDADDMODIFIER.tryLow:
        CMPI.W    #$800,D6                      ; no second try for an ID of $800 or more
        BGE.S     SNDADDMODIFIER.test
        SUBQ.L    #4,SP
        MOVE.L    #synthCodeRsrc,-(SP)
        MOVE.W    D6,-(SP)
        JSR       MYGETRESOURCE(PC)
        MOVEA.L   (SP)+,A4
SNDADDMODIFIER.test:
        MOVE.L    A4,D0
        BEQ.S     SNDADDMODIFIER.resError
        TST.L     (A4)
        BNE.S     SNDADDMODIFIER.loaded
SNDADDMODIFIER.resError:
        SUBQ.L    #2,SP
        _ResError
        MOVE.W    (SP)+,D7
        BEQ.S     SNDADDMODIFIER.noError
        EXT.L     D7
        MOVE.L    D7,D0
        BRA.S     SNDADDMODIFIER.restore
SNDADDMODIFIER.noError:
        MOVE.L    #resProblem,D0                ; MYGETRESOURCE cleared ResErr, thus use this one
SNDADDMODIFIER.restore:
        MOVE.W    D0,D7                         ; keep the error during _SetResLoad
        MOVE.B    D5,-(SP)
        _SetResLoad
        MOVE.W    D7,$16(A6)
        BRA.W     SNDADDMODIFIER.exit
SNDADDMODIFIER.loaded:
        MOVE.B    D5,-(SP)
        _SetResLoad
        ; Lock a resource before the new stub. Another stub can use the same resource, and then this
        ; changes nothing: the resource is locked.
SNDADDMODIFIER.makeStub:
        TST.L     $E(A6)
        BNE.S     SNDADDMODIFIER.newStub        ; a routine of the program
        MOVE.L    A4,-(SP)
        JSR       HGetState(PC)
        MOVE.B    D0,D5                         ; D5 = the state of the handle before the lock
        MOVE.L    A4,-(SP)
        JSR       MoveHHi(PC)
        MOVE.L    A4,-(SP)
        JSR       HLock(PC)
        LEA       $C(SP),SP
SNDADDMODIFIER.newStub:
        MOVEQ     #msSize,D0
        MOVE.L    D0,-(SP)
        JSR       NewPtr(PC)
        MOVEA.L   D0,A3
        MOVE.L    A3,D0
        ADDQ.L    #4,SP
        BNE.S     SNDADDMODIFIER.fill
        ; No memory for the stub: give the resource its old state back.
        TST.L     $E(A6)
        BNE.S     SNDADDMODIFIER.noMemory
        EXT.W     D5
        EXT.L     D5
        MOVE.L    D5,-(SP)
        MOVE.L    A4,-(SP)
        JSR       HSetState(PC)
        ADDQ.L    #8,SP
SNDADDMODIFIER.noMemory:
        JSR       MemError(PC)
        MOVE.W    D0,$16(A6)
        BRA.S     SNDADDMODIFIER.exit
SNDADDMODIFIER.fill:
        MOVEQ     #0,D0
        MOVE.L    D0,msCount(A3)                ; no tickleCmd
        MOVE.L    D0,msEvery(A3)
        MOVE.L    D0,msUser(A3)
        CLR.B     msFlags(A3)
        TST.L     $E(A6)
        BNE.S     SNDADDMODIFIER.program        ; a routine of the program
        ORI.B     #1,msFlags(A3)                ; bit 0: a resource, locked by the Sound Manager
        ; If another stub uses the resource, the resource was locked before. The state from before
        ; the first lock is in that stub.
        MOVE.L    (A4),-(SP)
        JSR       findModifier(PC)
        MOVE.L    D0,amOther(A6)
        ADDQ.L    #4,SP
        BEQ.S     SNDADDMODIFIER.ownState       ; no other stub
        MOVEA.L   amOther(A6),A0
        MOVE.B    msHState(A0),msHState(A3)
        BRA.S     SNDADDMODIFIER.setCode
SNDADDMODIFIER.ownState:
        MOVE.B    D5,msHState(A3)
SNDADDMODIFIER.setCode:
        MOVE.L    (A4),msCode(A3)
        BRA.S     SNDADDMODIFIER.link
SNDADDMODIFIER.program:
        MOVE.L    $E(A6),msCode(A3)
SNDADDMODIFIER.link:
        ; There is a fault: the new modifier is in the list before it gets the initCmd, and the
        ; interrupts stay on. If the channel does not wait and its queue has commands, the timer
        ; interrupt can send them to the modifier first.
        MOVEA.L   $12(A6),A0                    ; the new stub becomes the first of the channel
        MOVE.L    firstMod(A0),msNext(A3)
        MOVEA.L   $12(A6),A0
        MOVE.L    A3,firstMod(A0)
        MOVE.W    #initCmd,amCmd(A6)
        MOVE.L    8(A6),amCmd+param2(A6)        ; init
        MOVE.L    A3,-(SP)
        PEA       amCmd(A6)                     ; the other stubs get it too, unless the modifier changes it to a nullCmd
        MOVE.L    $12(A6),-(SP)
        JSR       processCommandFrom(PC)
        CLR.W     $16(A6)
        LEA       $C(SP),SP
SNDADDMODIFIER.exit:
        MOVEM.L   -$24(A6),D4-D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDA.W    #$E,SP                        ; remove the arguments
        JMP       (A0)
        DC.B      $8E,'SNDADDMODIFIER',0        ; the name of the routine, for a debugger
        DC.W      0                             ; no constants follow the name
