; BootGlue.s
; Library code: long arithmetic, glue for the traps, AppleTalk, old bytes of a picture
; (Libs/InterfaceSrcs/OSTraps.a, pi*.a)
; $021DF0-$022924
;
; This module has the library routines that the linker added to the C code of .netBOOT and .ATBOOT.
; C and Pascal put arguments on the stack, but the system traps have them in registers. A glue
; routine moves the arguments, calls the trap and puts the result on the stack.
;
;     $021DF0   glLongMul to glUnsignedMod: arithmetic with longs, for C
;     $021EAE   glCompactMem to glPBHOpen: the Memory Manager and other traps
;     $021F9C   OpenXPP to CtlCall_BootGlue: the calls of the drivers .MPP, .ATP and .XPP
;     $0220E4   BuildDDPwds and NBPSetEntity: data for the calls of .MPP
;     $022160   ListEl1: the variables of the AppleTalk glue
;     $022250   RemoveHdlBlks to NBPExtract: open .MPP, sockets, names
;     $0225B2   glMemset
;     $0225EA   826 bytes of picture 0 of the SE
;
; THE RESULT. In most routines, the return address is in A1 or D1 during the trap. The caller makes
; space for the result before the arguments, as for a Pascal function, and finds the result at the
; top of the stack. The glue of the Memory Manager also writes the error into MemErr.
;
; CODE WITH NO USE. The linker adds a full module if the program uses one routine of it. Of the 32
; calls to the AppleTalk drivers, .ATBOOT uses PWriteDDP and PLookupName. Routines with no caller
; have this in their description.
;
; STRANGE. The variables at ListEl1 are in the ROM, and cannot change. The library is for programs in
; RAM. The routines write to them with no effect. This gives no error: .ATBOOT gives a socket
; listener to .MPP, and the list of handles is always empty.
;
; FAULTS. glUnsignedMod can give an incorrect result if it divides by more than $40000000.
; CalcCheckSum gives an incorrect sum for a datagram without data.

;---------------------------------------------------------------------------------------------------
; glLongMulArgs                                                                             $021DF0
;
; Multiplies 2 longs from the stack. It has no caller: the compiler puts the longs into D0 and D1
; and calls glLongMul. The code continues there.
;
; In:    4(SP).L  the first long
;        8(SP).L  the second long
; Out:   D0.L  the low 32 bits of the product
; Uses:  D0, D1, A0
; Name:  ours
;---------------------------------------------------------------------------------------------------
glLongMulArgs:
        MOVE.L    4(SP),D0
        MOVE.L    8(SP),D1

;---------------------------------------------------------------------------------------------------
; glLongMul                                                                                 $021DF8
;
; Multiplies 2 longs. The 68000 multiplies only words, and the C compiler calls this routine for
; longs. The product of the 2 high words has no part in the low 32 bits, and the routine leaves it
; out.
;
; In:    D0.L  the first long
;        D1.L  the second long
; Out:   D0.L  the low 32 bits of the product, with a sign or without
; Uses:  D0, D1, A0
; Name:  ours, ULMULT in iopruntime_a.txt:232: a C library of Apple, with other code for the same job
;---------------------------------------------------------------------------------------------------
glLongMul:
        MOVE.L    D2,-(SP)
        MOVE.L    D0,D2
        MULU.W    D1,D2                         ; low * low
        MOVEA.L   D2,A0
        MOVE.L    D1,D2
        SWAP      D2
        MULU.W    D0,D2                         ; low * high
        SWAP      D0
        MULU.W    D0,D1                         ; high * low
        ADD.W     D1,D2                         ; only the low 16 bits of this sum count
        SWAP      D2                            ; they are the high word of the product
        CLR.W     D2
        ADDA.L    D2,A0
        MOVE.L    A0,D0
        MOVE.L    (SP)+,D2
        RTS

;---------------------------------------------------------------------------------------------------
; glLongDivArgs                                                                             $021E18
;
; Divides 2 longs from the stack, with a sign. It has no caller. The code continues in glLongDiv.
;
; In:    4(SP).L  the divisor
;        8(SP).L  the number to divide
; Out:   D0.L  the quotient
; Uses:  D0, D1
; Name:  ours
;---------------------------------------------------------------------------------------------------
glLongDivArgs:
        MOVE.L    4(SP),D1
        MOVE.L    8(SP),D0

;---------------------------------------------------------------------------------------------------
; glLongDiv                                                                                 $021E20
;
; Divides 2 longs with a sign. The C compiler calls it for a division.
;
; In:    D0.L  the number to divide
;        D1.L  the divisor
; Out:   D0.L and D1.L  the quotient, rounded to 0
; Uses:  D0, D1
; Name:  ours, LDIVT in iopruntime_a.txt:77: a C library of Apple, with other code for the same job
;---------------------------------------------------------------------------------------------------
glLongDiv:
        JSR       glLongMod(PC)
        MOVE.L    D1,D0
        RTS

;---------------------------------------------------------------------------------------------------
; glLongModArgs                                                                             $021E28
;
; Gives the remainder of 2 longs from the stack, with a sign. It has no caller. The code continues
; in glLongMod.
;
; In:    4(SP).L  the divisor
;        8(SP).L  the number to divide
; Out:   D0.L  the remainder
; Uses:  D0, D1
; Name:  ours
;---------------------------------------------------------------------------------------------------
glLongModArgs:
        MOVE.L    4(SP),D1
        MOVE.L    8(SP),D0

;---------------------------------------------------------------------------------------------------
; glLongMod                                                                                 $021E30
;
; Divides 2 longs with a sign, and gives the quotient and the remainder. It divides the absolute
; values with glUnsignedMod and then sets the signs: the remainder has the sign of the number.
;
; In:    D0.L  the number to divide
;        D1.L  the divisor
; Out:   D0.L  the remainder
;        D1.L  the quotient
; Uses:  D0, D1
; Name:  ours, LMODT in iopruntime_a.txt:112: a C library of Apple, with other code for the same job
;---------------------------------------------------------------------------------------------------
glLongMod:
        MOVEM.L   D5-D6,-(SP)
        MOVE.L    D0,D5                         ; D5 = the number, for its sign
        BPL.S     glLongMod.numberOK
        NEG.L     D0
glLongMod.numberOK:
        MOVE.L    D1,D6                         ; D6 = the divisor, for its sign
        BPL.S     glLongMod.divisorOK
        NEG.L     D1
glLongMod.divisorOK:
        JSR       glUnsignedMod(PC)
        TST.L     D5
        BPL.S     glLongMod.remainderOK
        NEG.L     D0                            ; negative number: negative remainder
glLongMod.remainderOK:
        EOR.L     D5,D6                         ; different signs: negative quotient
        BPL.S     glLongMod.done
        NEG.L     D1
glLongMod.done:
        MOVEM.L   (SP)+,D5-D6
        RTS

;---------------------------------------------------------------------------------------------------
; glUnsignedModArgs                                                                         $021E56
;
; Divides 2 longs from the stack, with no sign. It has no caller. The code continues in
; glUnsignedMod.
;
; In:    4(SP).L  the divisor
;        8(SP).L  the number to divide
; Out:   D0.L  the remainder
;        D1.L  the quotient
; Uses:  D0, D1
; Name:  ours
;---------------------------------------------------------------------------------------------------
glUnsignedModArgs:
        MOVE.L    4(SP),D1
        MOVE.L    8(SP),D0

;---------------------------------------------------------------------------------------------------
; glUnsignedMod                                                                             $021E5E
;
; Divides 2 longs with no sign. If the divisor is a word, 2 DIVU instructions do the work, as in a
; division by hand with digits of 16 bits. If not, the quotient has 16 bits or less, and a loop
; makes it bit by bit. The loop compares with BLT, which uses signs. Thus each division
; by $80000000 or more gives an incorrect result. A division by $40000001 or more also does this for
; some numbers of $80000000 or more. No caller in this ROM has such numbers.
;
; In:    D0.L  the number to divide
;        D1.L  the divisor
; Out:   D0.L  the remainder
;        D1.L  the quotient
; Uses:  D0, D1
; Name:  ours, ULMODT in iopruntime_a.txt:211: a C library of Apple, with other code for the same job
;---------------------------------------------------------------------------------------------------
glUnsignedMod:
        MOVEM.L   D2-D4,-(SP)
        MOVE.L    D1,D2
        SWAP      D2
        TST.W     D2                            ; the high word of the divisor
        BNE.S     glUnsignedMod.longDivisor
        MOVE.W    D0,D3                         ; D3 = the low word of the number
        CLR.W     D0
        SWAP      D0
        BEQ.S     glUnsignedMod.lowWord         ; the high word of the number is 0
        DIVU.W    D1,D0                         ; the high word of the quotient
        MOVE.W    D0,D2
glUnsignedMod.lowWord:
        SWAP      D2                            ; the remainder is in the high word of D0
        MOVE.W    D3,D0
        DIVU.W    D1,D0                         ; the low word of the quotient
        MOVE.W    D0,D2
        MOVE.L    D2,D1
        CLR.W     D0
        SWAP      D0                            ; the remainder
        BRA.S     glUnsignedMod.done
        ; The divisor is larger than a word. D0 = the high word of the number, D2 = its low word.
glUnsignedMod.longDivisor:
        MOVE.L    D0,D2
        CLR.W     D0
        SWAP      D0
        SWAP      D2
        CLR.W     D2
        MOVE.L    D1,D3                         ; D3 = the divisor
        MOVEQ     #0,D1                         ; D1 = the quotient
        MOVEQ     #$F,D4                        ; 16 bits
glUnsignedMod.nextBit:
        ADD.L     D2,D2                         ; move the next bit of the number into D0
        ADDX.L    D0,D0
        ADD.L     D1,D1                         ; space for the next bit of the quotient
        CMP.L     D3,D0
        BLT.S     glUnsignedMod.noBit
        SUB.L     D3,D0                         ; the divisor fits: bit = 1
        ADDQ.B    #1,D1
glUnsignedMod.noBit:
        DBF       D4,glUnsignedMod.nextBit
glUnsignedMod.done:
        MOVEM.L   (SP)+,D2-D4
        RTS

;---------------------------------------------------------------------------------------------------
; glCompactMem                                                                              $021EAE
;
; _CompactMem for C and Pascal. It has no caller. The last lines are the common end of the calls of
; the Memory Manager: they write the error into MemErr and return through A1.
;
; In:    4(SP).L  the size that the program needs
; Out:   8(SP).L  size of the largest free block
;        MemErr   0
; Uses:  D0, A1
; Name:  Apple, CompactMem
; Apple: Libs/InterfaceSrcs/OSTraps.a:142-148. There it does not write MemErr
;---------------------------------------------------------------------------------------------------
glCompactMem:
        MOVEA.L   (SP)+,A1
        MOVE.L    (SP)+,D0
        _CompactMem
        MOVE.L    D0,(SP)
        NOP
glNoMemError:
        MOVEQ     #0,D0
glMemExit:
        MOVE.L    A1,-(SP)                      ; the return address
glSaveMemErr:
        MOVE.W    D0,MemErr
        RTS

;---------------------------------------------------------------------------------------------------
; glClearMemErr                                                                             $021EC2
;
; Sets MemErr to 0 and returns. It has no caller.
;
; In:    none
; Out:   MemErr  0
; Uses:  D0
; Name:  ours
;---------------------------------------------------------------------------------------------------
glClearMemErr:
        MOVEQ     #0,D0
        BRA.S     glSaveMemErr

;---------------------------------------------------------------------------------------------------
; glNewPtr                                                                                  $021EC6
;
; _NewPtr for C and Pascal: a block in the current heap.
;
; In:    4(SP).L  the size
; Out:   8(SP).L  its address, or 0
;        MemErr   0 or an error
; Uses:  D0, A0, A1
; Name:  Apple, NewPtr
; Apple: Libs/InterfaceSrcs/OSTraps.a:219-225. There it does not write MemErr
;---------------------------------------------------------------------------------------------------
glNewPtr:
        MOVEA.L   (SP)+,A1
        MOVE.L    (SP)+,D0
        _NewPtr
        MOVE.L    A0,(SP)
        JMP       glMemExit(PC)

;---------------------------------------------------------------------------------------------------
; glNewPtrSys                                                                               $021ED2
;
; _NewPtrSys for C and Pascal: a block in the system heap.
;
; In:    4(SP).L  the size
; Out:   8(SP).L  its address, or 0
;        MemErr   0 or an error
; Uses:  D0, A0, A1
; Name:  Apple, NewPtrSys
; Apple: Libs/InterfaceSrcs/OSTraps.a:227-233. There it does not write MemErr
;---------------------------------------------------------------------------------------------------
glNewPtrSys:
        MOVEA.L   (SP)+,A1
        MOVE.L    (SP)+,D0
        _NewPtrSys
        MOVE.L    A0,(SP)
        JMP       glMemExit(PC)

;---------------------------------------------------------------------------------------------------
; glNewPtrSysClear                                                                          $021EDE
;
; _NewPtrSysClear for C and Pascal: a block of zeros in the system heap.
;
; In:    4(SP).L  the size
; Out:   8(SP).L  its address, or 0
;        MemErr   0 or an error
; Uses:  D0, A0, A1
; Name:  Apple, NewPtrSysClear
; Apple: Libs/InterfaceSrcs/OSTraps.a:243-249. There it does not write MemErr
;---------------------------------------------------------------------------------------------------
glNewPtrSysClear:
        MOVEA.L   (SP)+,A1
        MOVE.L    (SP)+,D0
        _NewPtrSysClear
        MOVE.L    A0,(SP)
        JMP       glMemExit(PC)

;---------------------------------------------------------------------------------------------------
; glDisposPtr                                                                               $021EEA
;
; _DisposPtr for C and Pascal: releases a block.
;
; In:    4(SP).L  the block
; Out:   MemErr   0 or an error
; Uses:  D0, A0, A1
; Name:  Apple, DisposPtr
; Apple: Libs/InterfaceSrcs/OSTraps.a:3146-3151. There it does not write MemErr
;---------------------------------------------------------------------------------------------------
glDisposPtr:
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0
        _DisposPtr
        JMP       glMemExit(PC)

;---------------------------------------------------------------------------------------------------
; glGetPtrSize                                                                              $021EF4
;
; _GetPtrSize for C and Pascal. After an error the size is 0.
;
; In:    4(SP).L  the block
; Out:   8(SP).L  its size
;        MemErr   0 or an error
; Uses:  D0, A0, A1
; Name:  Apple, GetPtrSize
; Apple: Libs/InterfaceSrcs/OSTraps.a:268-277. There it does not write MemErr
;---------------------------------------------------------------------------------------------------
glGetPtrSize:
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0
        _GetPtrSize
        MOVE.L    D0,(SP)
        BPL.S     glGetPtrSize.done             ; a size
        CLR.L     (SP)                          ; D0 is the error
        JMP       glMemExit(PC)
glGetPtrSize.done:
        JMP       glNoMemError(PC)              ; the size is correct

;---------------------------------------------------------------------------------------------------
; glBlockMove                                                                               $021F08
;
; _BlockMove for C and Pascal. The return address is in D1, because the trap uses A1.
;
; In:    4(SP).L   number of bytes
;        8(SP).L   the destination
;        $C(SP).L  the source
; Out:   MemErr    0. _BlockMove gives no error
; Uses:  D0, D1, A0, A1
; Name:  Apple, BlockMove
; Apple: Libs/InterfaceSrcs/OSTraps.a:540-548. There it does not write MemErr
;---------------------------------------------------------------------------------------------------
glBlockMove:
        MOVE.L    (SP)+,D1
        MOVE.L    (SP)+,D0
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0
        _BlockMove
        MOVEA.L   D1,A1
        JMP       glMemExit(PC)

;---------------------------------------------------------------------------------------------------
; glGetTrapAddress                                                                          $021F18
;
; _GetTrapAddress for C and Pascal.
;
; In:    4(SP).W  the trap
; Out:   6(SP).L  address of its routine
; Uses:  D0, A0, A1
; Name:  Apple, GetTrapAddress
; Apple: Libs/InterfaceSrcs/OSTraps.a:819-825
;---------------------------------------------------------------------------------------------------
glGetTrapAddress:
        MOVEA.L   (SP)+,A1
        MOVE.W    (SP)+,D0
        _GetTrapAddress
        MOVE.L    A0,(SP)
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; glNGetTrapAddress                                                                         $021F22
;
; Gets the address of a trap routine from the table for the Toolbox or for the operating system.
;
; In:    4(SP).B  1 = Toolbox, 0 = operating system
;        6(SP).W  the trap
; Out:   8(SP).L  address of its routine
; Uses:  D0, D1, A0, A1
; Name:  Apple, NGetTrapAddress
; Apple: Libs/InterfaceSrcs/OSTraps.a:839-851
;---------------------------------------------------------------------------------------------------
glNGetTrapAddress:
        MOVEA.L   (SP)+,A1
        MOVE.B    (SP)+,D1
        MOVE.W    (SP)+,D0
        MOVE.L    A1,-(SP)
        TST.B     D1
        BEQ.S     glNGetTrapAddress.system
        _GetToolTrapAddress
        BRA.S     glNGetTrapAddress.done
glNGetTrapAddress.system:
        _GetOSTrapAddress
glNGetTrapAddress.done:
        MOVE.L    A0,4(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; glDequeue                                                                                 $021F3A
;
; _Dequeue for C and Pascal: removes an element from a queue.
;
; In:    4(SP).L  the queue header
;        8(SP).L  the element
; Out:   $C(SP).W  0, or qErr if the element is not in the queue
; Uses:  D0, A0, A1
; Name:  Apple, Dequeue
; Apple: Libs/InterfaceSrcs/OSTraps.a:1080-1088, with other instructions
;---------------------------------------------------------------------------------------------------
glDequeue:
        MOVEA.L   4(SP),A1
        MOVEA.L   8(SP),A0
        _Dequeue
        MOVE.W    D0,$C(SP)
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; glPBClose                                                                                 $021F4E
;
; _Close for C and Pascal: closes a driver or a file.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block
; Out:   $A(SP).W  the result
; Uses:  D0, A0, A1, and what the driver changes
; Name:  Apple, PBClose
; Apple: Libs/InterfaceSrcs/OSTraps.a:1188
;---------------------------------------------------------------------------------------------------
glPBClose:
        MOVEA.L   (SP)+,A1
        MOVE.B    (SP)+,D0
        MOVEA.L   (SP)+,A0
        BNE.S     glPBClose.async
        _Close
        BRA.S     glPBClose.done
glPBClose.async:
        _Close +$400                            ; asynchronous
glPBClose.done:
        MOVE.W    D0,(SP)
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; glPBControl                                                                               $021F60
;
; _Control for C and Pascal: a Control call to a driver.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block
; Out:   $A(SP).W  the result
; Uses:  D0, A0, A1, and what the driver changes
; Name:  Apple, PBControl
; Apple: Libs/InterfaceSrcs/OSTraps.a:1197
;---------------------------------------------------------------------------------------------------
glPBControl:
        MOVEA.L   (SP)+,A1
        MOVE.B    (SP)+,D0
        MOVEA.L   (SP)+,A0
        BNE.S     glPBControl.async
        _Control
        BRA.S     glPBControl.done
glPBControl.async:
        _Control +$400                          ; asynchronous
glPBControl.done:
        MOVE.W    D0,(SP)
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; glSNextTypesRsrc                                                                          $021F72
;
; Finds the next resource of a type on the cards in the slots. The Macintosh Classic has no slots,
; and its ROM has no routine for the trap _SlotManager.
;
; In:    4(SP).L  the parameter block of the Slot Manager
; Out:   8(SP).W  the result
; Uses:  D0, A0, A1
; Name:  Apple, SNextTypesRsrc
; Apple: Libs/InterfaceSrcs/SlotTraps.a:329-330
;---------------------------------------------------------------------------------------------------
glSNextTypesRsrc:
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0
        MOVEQ     #sNextTypeSRsrc,D0
        _SlotManager
        MOVE.W    D0,(SP)
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; glSReadDrvrName                                                                           $021F7E
;
; Reads the name of the driver of a slot resource. The ROM has no routine for this trap.
;
; In:    4(SP).L  the parameter block of the Slot Manager
; Out:   8(SP).W  the result
; Uses:  D0, A0, A1
; Name:  Apple, SReadDrvrName
; Apple: Libs/InterfaceSrcs/SlotTraps.a:341-342
;---------------------------------------------------------------------------------------------------
glSReadDrvrName:
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0
        MOVEQ     #sReadDrvrName,D0
        _SlotManager
        MOVE.W    D0,(SP)
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; glPBHOpen                                                                                 $021F8A
;
; _HOpen for C and Pascal: opens a driver or a file.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block
; Out:   $A(SP).W  the result
; Uses:  D0, A0, A1, and what the driver changes
; Name:  Apple, PBHOpen
; Apple: Libs/InterfaceSrcs/OSTraps.a:1959
;---------------------------------------------------------------------------------------------------
glPBHOpen:
        MOVEA.L   (SP)+,A1
        MOVE.B    (SP)+,D0
        MOVEA.L   (SP)+,A0
        BNE.S     glPBHOpen.async
        _HOpen
        BRA.S     glPBHOpen.done
glPBHOpen.async:
        _Open +$600                             ; asynchronous
glPBHOpen.done:
        MOVE.W    D0,(SP)
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; OpenXPP                                                                                   $021F9C
;
; Opens the AppleTalk driver .XPP, which has the session protocol ASP and the calls for a file
; server. .MPP must be open before. If it is not, .XPP gives portInUse. The routine has no caller.
;
; This routine starts the glue for the AppleTalk drivers. The linker puts all of it into the ROM,
; although .ATBOOT uses only PWriteDDP and PLookupName.
;
; In:    4(SP).L  address of a word for the reference number
; Out:   8(SP).W  0, portInUse or a different error of _Open
;        the word has the reference number: -41 if there is no error
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, nAppleTalk.a:71
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:71-88. The test for the ROM of 64 KB is not there
; Doc:   Inside Macintosh: Networking, "OpenXPP"
;---------------------------------------------------------------------------------------------------
OpenXPP:
        MOVE.W    ROM85,D0
        BPL.S     OpenXPP.open                  ; not the ROM of 64 KB: always here
        BTST      #xppLoadedBit,PortBUse        ; .XPP is open
        BEQ.S     OpenXPP.open
        MOVE.W    #-(xppUnitNum+1),D1           ; its reference number
        MOVEQ     #0,D0
        BRA.S     OpenXPP.done
OpenXPP.open:
        SUBA.W    #ioQElSize,SP
        MOVEA.L   SP,A0
        LEA       XPPName(PC),A1
        MOVE.L    A1,ioFileName(A0)
        CLR.B     ioPermssn(A0)
        _Open
        MOVE.W    ioRefNum(A0),D1
        ADDA.W    #ioQElSize,SP
OpenXPP.done:
        MOVEA.L   (SP)+,A0
        MOVEA.L   (SP)+,A1
        MOVE.W    D1,(A1)
        MOVE.W    D0,(SP)
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; PAttachPH                                                                                 $021FD8
;
; Control call 245 to .MPP, attachPH: installs a protocol handler for one LAP type. From then on,
; .MPP calls the handler in an interrupt for each frame of this type that comes in. There is space
; for 8 types, and DDP uses 2 of them. The routine has no caller.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block:
;                 $1C protType.B  the LAP type, 1 to 127
;                 $1E handler.L   the protocol handler
; Out:   $A(SP).W  0, or lapProtErr: the type is not 1 to 127, it has a handler, or the table is
;                  full
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, nAppleTalk.a:145
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:145-147
; Doc:   Inside Macintosh II, "The AppleTalk Manager", AttachPH
;---------------------------------------------------------------------------------------------------
PAttachPH:
        MOVE.W    #attachPH,D0
        BRA.W     MPPCtlCall

;---------------------------------------------------------------------------------------------------
; PDetachPH                                                                                 $021FE0
;
; Control call 244 to .MPP, detachPH: removes the protocol handler of a LAP type. After that, .MPP
; discards the frames of this type. The routine has no caller.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block:
;                 $1C protType.B  the LAP type
; Out:   $A(SP).W  0, or lapProtErr: no handler has this type
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, nAppleTalk.a:148
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:148-150
; Doc:   Inside Macintosh II, "The AppleTalk Manager", DetachPH
;---------------------------------------------------------------------------------------------------
PDetachPH:
        MOVE.W    #detachPH,D0
        BRA.W     MPPCtlCall

;---------------------------------------------------------------------------------------------------
; PWriteLAP                                                                                 $021FE8
;
; Control call 243 to .MPP, writeLAP: sends one frame directly to a node of the same cable, or to
; all nodes. Most programs use DDP, which also goes through bridges. The routine has no caller.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block:
;                 $1E wdsPointer.L  the write data structure. Its first buffer starts with the LAP
;                                   header: destination node ($FF = all), a free byte, LAP type
; Out:   $A(SP).W  0, lapProtErr: the type is not 1 to 127, or excessCollsns: the line was busy or
;                  the node did not answer, after 32 tries
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, nAppleTalk.a:151
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:151-153
; Doc:   Inside Macintosh II, "The AppleTalk Manager", WriteLAP
;---------------------------------------------------------------------------------------------------
PWriteLAP:
        MOVE.W    #writeLAP,D0
        BRA.W     MPPCtlCall

;---------------------------------------------------------------------------------------------------
; POpenSkt                                                                                  $021FF0
;
; Control call 248 to .MPP, openSkt: opens a DDP socket. From then on, .MPP calls the socket
; listener in an interrupt for each datagram to this socket. The routine has no caller. .ATBOOT
; makes the same call with DDPOpenSocket.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block:
;                 $1C socket.B    1 to 127, or 0: .MPP selects a free number from $80 to $FE
;                 $1E listener.L  the socket listener
; Out:   $A(SP).W  0, or ddpSktErr: the number is above 127, the socket is open, or the table is
;                  full
;        socket.B  the number of the open socket
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, nAppleTalk.a:154
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:154-156
; Doc:   Inside Macintosh: Networking, "POpenSkt"
;---------------------------------------------------------------------------------------------------
POpenSkt:
        MOVE.W    #openSkt,D0
        BRA.W     MPPCtlCall

;---------------------------------------------------------------------------------------------------
; PCloseSkt                                                                                 $021FF8
;
; Control call 247 to .MPP, closeSkt: closes a DDP socket. After that, .MPP discards the datagrams
; to it. The routine has no caller. .ATBOOT makes the same call with DDPCloseSocket.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block:
;                 $1C socket.B  the socket
; Out:   $A(SP).W  0, or ddpSktErr: the socket is not open
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, nAppleTalk.a:157
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:157-159
; Doc:   Inside Macintosh: Networking, "PCloseSkt"
;---------------------------------------------------------------------------------------------------
PCloseSkt:
        MOVE.W    #closeSkt,D0
        BRA.W     MPPCtlCall

;---------------------------------------------------------------------------------------------------
; PWriteDDP                                                                                 $022000
;
; Control call 246 to .MPP, writeDDP: sends one datagram with a maximum of 586 bytes of data to a
; socket, also on a different network. DDP gets no answer. Thus the result 0 shows that the packet
; is out, but not that it came to the socket. .ATBOOT sends its requests to the server with this
; call.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block:
;                 $1C socket.B        the socket that sends. It must be open
;                 $1D checkSumFlag.B  not 0 = with a checksum. Only a datagram to a different
;                                     network can have one
;                 $1E wdsPointer.L    the write data structure. BuildDDPwds makes it
; Out:   $A(SP).W  0, ddpSktErr: the socket is not open, ddpLenErr: too much data, noBridgeErr: a
;                  different network, no bridge, and sysNetNum is not 0, or excessCollsns: as for
;                  PWriteLAP
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, nAppleTalk.a:160
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:160-162
; Doc:   Inside Macintosh: Networking, "PWriteDDP"
;---------------------------------------------------------------------------------------------------
PWriteDDP:
        MOVE.W    #writeDDP,D0
        BRA.W     MPPCtlCall

;---------------------------------------------------------------------------------------------------
; PRegisterName                                                                             $022008
;
; Control call 253 to .MPP, registerName: gives a name to a socket of this node. From then on, .MPP
; answers the lookups of other nodes for this name (Name-Binding Protocol). If verifyFlag is on,
; .MPP first asks the network if a different node has the name. The routine has no caller.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block:
;                 $1C interval.B    the time between two packets, in units of 8 ticks. From
;                                    128 on, the first time is incorrect: see NBPStart
;                 $1D count.B       the number of packets. 0 = 256
;                 $1E ntQElPtr.L    the element for the names table, with the name and the socket.
;                                   .MPP uses this memory until PRemoveName
;                 $22 verifyFlag.B  not 0 = make sure that the name is new
; Out:   $A(SP).W  0, nbpDuplicate: the name is in use, tooManyReqs: 6 calls are active, nbpNISErr:
;                  .MPP cannot open its socket for names, reqAborted: from PKillNBP, or
;                  memFullErr
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, nAppleTalk.a:163
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:163-165
; Doc:   Inside Macintosh: Networking, "PRegisterName"
;---------------------------------------------------------------------------------------------------
PRegisterName:
        MOVE.W    #registerName,D0
        BRA.W     MPPCtlCall

;---------------------------------------------------------------------------------------------------
; PLookupName                                                                               $022010
;
; Control call 251 to .MPP, lookupName: finds the names on the network that agree with a name, and
; their addresses. .MPP sends the question again after each interval and collects the answers in the
; buffer. The call ends when it has maxToGet names, when no byte of the buffer is free, or after the
; last packet. If no node answers, the result is 0 and numGotten is 0. .ATBOOT finds its server with
; this call.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block:
;                 $1C interval.B     the time between two packets, in units of 8 ticks. From
;                                    128 on, the first time is incorrect: see NBPStart
;                 $1D count.B        the number of packets. 0 = 256
;                 $1E entityPtr.L    object, type and zone. '=' = each object or type, '*' = this
;                                    zone
;                 $22 retBuffPtr.L   the buffer. NBPExtract reads it
;                 $26 retBuffSize.W  its size
;                 $28 maxToGet.W     the number of names that is sufficient
; Out:   $A(SP).W  0, tooManyReqs: 6 calls are active, or reqAborted: from PKillNBP
;        $2A numGotten.W  the number of names in the buffer
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, nAppleTalk.a:166
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:166-168
; Doc:   Inside Macintosh: Networking, "PLookupName"
;---------------------------------------------------------------------------------------------------
PLookupName:
        MOVE.W    #lookupName,D0
        BRA.W     MPPCtlCall

;---------------------------------------------------------------------------------------------------
; PConfirmName                                                                              $022018
;
; Control call 250 to .MPP, confirmName: asks one node if a name continues to have the address that
; the caller knows. PLookupName asks all nodes, thus this call makes less traffic. The routine has
; no caller.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block:
;                 $1C interval.B     the time between two packets, in units of 8 ticks. From
;                                    128 on, the first time is incorrect: see NBPStart
;                 $1D count.B        the number of packets. 0 = 256
;                 $1E entityPtr.L    object, type and zone
;                 $22 confirmAddr.L  the address: network, node, socket
; Out:   $A(SP).W  0, nbpNoConfirm: no answer, nbpConfDiff: the name has a different socket,
;                  tooManyReqs: 6 calls are active, or reqAborted: from PKillNBP
;        $26 newSocket.B  the socket from the answer
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, nAppleTalk.a:169
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:169-171
; Doc:   Inside Macintosh: Networking, "PConfirmName"
;---------------------------------------------------------------------------------------------------
PConfirmName:
        MOVE.W    #confirmName,D0
        BRA.W     MPPCtlCall

;---------------------------------------------------------------------------------------------------
; PRemoveName                                                                               $022020
;
; Control call 252 to .MPP, removeName: removes a name from the names table of this node. No packet
; goes out. The routine has no caller.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block:
;                 $1E entityPtr.L  object, type and zone. .MPP does not compare the zone
; Out:   $A(SP).W  0, or nbpNotFound
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, nAppleTalk.a:172
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:172-174
; Doc:   Inside Macintosh: Networking, "PRemoveName"
;---------------------------------------------------------------------------------------------------
PRemoveName:
        MOVE.W    #removeName,D0
        BRA.W     MPPCtlCall

;---------------------------------------------------------------------------------------------------
; PSetSelfSend                                                                              $022028
;
; Control call 256 to .MPP, setSelfSend: tells if this node gets the packets that it sends to itself
; or to all nodes. Two programs on one Macintosh can then use the network between them. The flag is
; the same for all programs. The routine has no caller.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block:
;                 $1C newSelfFlag.B  not 0 = on
; Out:   $A(SP).W  0
;        $1D oldSelfFlag.B  the flag before the call
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, nAppleTalk.a:175
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:175-177
; Doc:   Inside Macintosh: Networking, "PSetSelfSend"
;---------------------------------------------------------------------------------------------------
PSetSelfSend:
        MOVE.W    #setSelfSend,D0
        BRA.W     MPPCtlCall

;---------------------------------------------------------------------------------------------------
; PKillNBP                                                                                  $022030
;
; Control call 254 to .MPP, killNBP: ends an active PLookupName, PConfirmName or PRegisterName call.
; That call gets the result reqAborted. The routine has no caller.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block:
;                 $1C nKillQEl.L  the parameter block of the call to end
; Out:   $A(SP).W  0, or cbNotFound: that call is not active
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, nAppleTalk.a:178
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:178-180
; Doc:   Inside Macintosh: Networking, "PKillNBP"
;---------------------------------------------------------------------------------------------------
PKillNBP:
        MOVE.W    #killNBP,D0
        BRA.S     MPPCtlCall

;---------------------------------------------------------------------------------------------------
; POpenATPSkt                                                                               $022036
;
; Control call 254 to .ATP, openATPSkt: opens a socket for PGetRequest and PNSendRequest. The
; routine has no caller.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block:
;                 $1C atpSocket.B  the socket, or 0: .MPP selects one
;                 $1E addrBlock.L  the network, node and socket from which it accepts requests. In
;                                  each part, 0 = all
; Out:   $A(SP).W  0, tooManySkts: 32 sockets are open, noDataArea: no send block is free, or an
;                  error of openSkt
;        atpSocket.B  the number of the open socket
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, nAppleTalk.a:190
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:190-192
; Doc:   Inside Macintosh: Networking, "POpenATPSkt"
;---------------------------------------------------------------------------------------------------
POpenATPSkt:
        MOVE.W    #openATPSkt,D0
        BRA.W     ATPCtlCall

;---------------------------------------------------------------------------------------------------
; PCloseATPSkt                                                                              $02203E
;
; Control call 250 to .ATP, closeATPSkt: closes a socket that POpenATPSkt opened. In this ROM, the
; calls that wait at the socket do not end. The routine has no caller.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block:
;                 $1C atpSocket.B  the socket
; Out:   $A(SP).W  0, badATPSkt: .ATP did not open it, noDataArea: no send block is free, or an
;                  error of closeSkt
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, nAppleTalk.a:193
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:193-195
; Doc:   Inside Macintosh: Networking, "PCloseATPSkt"
;---------------------------------------------------------------------------------------------------
PCloseATPSkt:
        MOVE.W    #closeATPSkt,D0
        BRA.S     ATPCtlCall

;---------------------------------------------------------------------------------------------------
; PSendRequest                                                                              $022044
;
; Control call 255 to .ATP, sendRequest: sends one packet with a request, and ends when the response
; of 1 to 8 packets is here. If a packet does not come in time, .ATP sends the request again. It
; opens a socket for this one transaction. The routine has no caller.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block:
;                 $12 userData.L    4 bytes for the ATP header
;                 $1D atpFlags.B    bit atpXOBit = exactly-once, bit sendCHK = with a checksum
;                 $1E addrBlock.L   the destination: network, node, socket
;                 $22 reqLength.W   the size of the request, maximum 578 bytes
;                 $24 reqPointer.L  the request
;                 $28 bdsPointer.L  the buffers for the response (BDS)
;                 $2C numOfBuffs.B  their number, maximum 8
;                 $2D timeoutVal.B  the time until the next try, in seconds. 0 = no next try
;                 $2F retryCount.B  the number of tries after the first. 255 = no limit
; Out:   $A(SP).W  0, reqFailed: no full response after the last try, tooManyReqs: 12 calls are
;                  active, ddpLenErr: too much data, noDataArea: no send block is free,
;                  reqAborted, or an error of openSkt
;        $16 reqTID.W      the transaction ID, for PRelTCB
;        $1C currBitmap.B  a bit for each response that did not come
;        $2E numOfResps.B  the number of responses that came
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, nAppleTalk.a:196
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:196-198
; Doc:   Inside Macintosh: Networking, "PSendRequest"
;---------------------------------------------------------------------------------------------------
PSendRequest:
        MOVE.W    #sendRequest,D0
        BRA.S     ATPCtlCall

;---------------------------------------------------------------------------------------------------
; PGetRequest                                                                               $02204A
;
; Control call 253 to .ATP, getRequest: waits for a request to a socket from POpenATPSkt. The call
; ends when a request is in the buffer. The program then answers with PSendResponse. The routine has
; no caller.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block:
;                 $1C atpSocket.B   the socket
;                 $22 reqLength.W   the size of the buffer
;                 $24 reqPointer.L  the buffer
; Out:   $A(SP).W  0, badATPSkt: .ATP did not open the socket, or reqAborted: from PKillGetReq
;        $12 userData.L   the 4 user bytes of the request
;        $1D atpFlags.B   the control byte. Bit atpXOBit = exactly-once
;        $1E addrBlock.L  the sender
;        $22 reqLength.W  the size of the request
;        $2C bitmap.B     a bit for each response that the sender wants
;        $2E transID.W    the transaction ID, for the response
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, nAppleTalk.a:199
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:199-201
; Doc:   Inside Macintosh: Networking, "PGetRequest"
;---------------------------------------------------------------------------------------------------
PGetRequest:
        MOVE.W    #getRequest,D0
        BRA.S     ATPCtlCall

;---------------------------------------------------------------------------------------------------
; PSendResponse                                                                             $022050
;
; Control call 252 to .ATP, sendResponse: sends the first packets of the response to a request, or
; all of them. In an exactly-once transaction, the call ends when the requester has all packets,
; after 30 seconds without a packet, or with PRelRspCB. The routine has no caller.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block:
;                 $1C atpSocket.B   the socket that got the request
;                 $1D atpFlags.B    bit atpEOMBit = there are less packets than the requester wants
;                 $1E addrBlock.L   the requester
;                 $28 bdsPointer.L  the data and the user bytes of each packet (BDS)
;                 $2C numOfBuffs.B  the number of packets to send, maximum 8
;                 $2D bdsSize.B     the number of entries in the BDS, also for PAddResponse
;                 $2E transID.W     the transaction ID of the request
; Out:   $A(SP).W  0, badATPSkt, badBuffNum: more than 8 packets, ddpLenErr: too much data,
;                  noDataArea: no send block is free, or noRelErr: no release for 30 seconds
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, nAppleTalk.a:202
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:202-204
; Doc:   Inside Macintosh: Networking, "PSendResponse"
;---------------------------------------------------------------------------------------------------
PSendResponse:
        MOVE.W    #sendResponse,D0
        BRA.S     ATPCtlCall

;---------------------------------------------------------------------------------------------------
; PAddResponse                                                                              $022056
;
; Control call 251 to .ATP, addResponse: sends one more packet of a response that PSendResponse
; started. The routine has no caller.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block:
;                 $12 userData.L    4 bytes for the ATP header
;                 $1C atpSocket.B   the socket that got the request
;                 $1D atpFlags.B    bit atpEOMBit = this is the last packet
;                 $1E addrBlock.L   the requester
;                 $22 reqLength.W   the size of the data, maximum 578 bytes
;                 $24 reqPointer.L  the data
;                 $2C rspNum.B      the number of the packet, 0 to 7
;                 $2E transID.W     the transaction ID of the request
; Out:   $A(SP).W  0, badATPSkt, badBuffNum: rspNum is above 7, ddpLenErr: too much data,
;                  noDataArea: no send block is free, or noSendResp: an exactly-once request that
;                  had no PSendResponse before
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, nAppleTalk.a:205
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:205-207
; Doc:   Inside Macintosh: Networking, "PAddResponse"
;---------------------------------------------------------------------------------------------------
PAddResponse:
        MOVE.W    #addResponse,D0
        BRA.S     ATPCtlCall

;---------------------------------------------------------------------------------------------------
; PRelTCB                                                                                   $02205C
;
; Control call 256 to .ATP, relTCB: ends a PSendRequest call before its response is here. The caller
; gives its transaction ID. That call gets the result reqAborted. .ATP does not find PNSendRequest
; calls here. The routine has no caller.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block:
;                 $1E addrBlock.L  the destination of the request
;                 $2E transID.W    its transaction ID, from reqTID
; Out:   $A(SP).W  0, cbNotFound: there is no such call, or noDataArea: no send block is free
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, nAppleTalk.a:208
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:208-210
; Doc:   Inside Macintosh: Networking, "PRelTCB"
;---------------------------------------------------------------------------------------------------
PRelTCB:
        MOVE.W    #relTCB,D0
        BRA.S     ATPCtlCall

;---------------------------------------------------------------------------------------------------
; PRelRspCB                                                                                 $022062
;
; Control call 249 to .ATP, relRspCB: ends an exactly-once transaction for the responder, and does
; not wait for the release from the requester. The PSendResponse call gets the result 0. The routine
; has no caller.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block:
;                 $1C atpSocket.B  the socket that got the request
;                 $1E addrBlock.L  the requester
;                 $2E transID.W    the transaction ID of the request
; Out:   $A(SP).W  0, badATPSkt, or cbNotFound: there is no such transaction
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, nAppleTalk.a:211
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:211-213
; Doc:   Inside Macintosh: Networking, "PRelRspCB"
;---------------------------------------------------------------------------------------------------
PRelRspCB:
        MOVE.W    #relRspCB,D0
        BRA.S     ATPCtlCall

;---------------------------------------------------------------------------------------------------
; PNSendRequest                                                                             $022068
;
; Control call 248 to .ATP, nSendRequest: does the same as PSendRequest, but sends from a socket
; that POpenATPSkt opened. Many of these calls can use one socket at the same time. The routine has
; no caller.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block, as for PSendRequest, and:
;                 $1C atpSocket.B  the socket that sends
;                 $2D timeoutVal.B  0 = the next try after 256 seconds. Then no time between tries
;                 $30 2 bytes for .ATP: its timer for this call
; Out:   $A(SP).W  as for PSendRequest, or badATPSkt: .ATP did not open the socket. Here tooManyReqs
;                  is for the number of calls at this socket. .ATP calculates the limit from the
;                  speed of the processor (avMaxNSends)
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, nAppleTalk.a:214
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:214-216
; Doc:   Inside Macintosh: Networking, "PNSendRequest"
;---------------------------------------------------------------------------------------------------
PNSendRequest:
        MOVE.W    #nSendRequest,D0
        BRA.S     ATPCtlCall

;---------------------------------------------------------------------------------------------------
; PKillSendReq                                                                              $02206E
;
; Control call 258 to .ATP, killSendReq: ends a PSendRequest or PNSendRequest call before its
; response is here. The caller gives the parameter block of that call. That call gets the result
; reqAborted. The routine has no caller.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block:
;                 $2C aKillQEl.L  the parameter block of the call to end
; Out:   $A(SP).W  0, cbNotFound: that call is not active, or noDataArea: no send block is free
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, nAppleTalk.a:217
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:217-219
; Doc:   Inside Macintosh: Networking, "PKillSendReq"
;---------------------------------------------------------------------------------------------------
PKillSendReq:
        MOVE.W    #killSendReq,D0
        BRA.S     ATPCtlCall

;---------------------------------------------------------------------------------------------------
; PKillGetReq                                                                               $022074
;
; Control call 257 to .ATP, killGetReq: ends a PGetRequest call that waits for a request. That call
; gets the result reqAborted. The routine has no caller.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block:
;                 $2C aKillQEl.L  the parameter block of the call to end
; Out:   $A(SP).W  0, or cbNotFound: that call does not wait
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, nAppleTalk.a:220
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:220-222
; Doc:   Inside Macintosh: Networking, "PKillGetReq"
;---------------------------------------------------------------------------------------------------
PKillGetReq:
        MOVE.W    #killGetReq,D0
        BRA.S     ATPCtlCall

;---------------------------------------------------------------------------------------------------
; glASPOpenSession                                                                          $02207A
;
; Control call 255 to .XPP, openSess: opens a session with a server. A session is a connection for
; commands: the server gets each command one time. .XPP sends a tickle packet each 30 seconds while
; it is open. The routine has no caller.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block, with ioRefNum:
;                 $1E aspTimeout.B   the time until the next try, in seconds. 0 = no next try
;                 $1F aspRetry.B     the number of tries after the first
;                 $20 serverAddr.L   the server: network, node, socket
;                 $24 scbPointer.L   $C0 bytes for the session control block. .XPP uses them until
;                                    the session is closed
;                 $28 attnRoutine.L  a routine for messages of the server and for the close, or 0
; Out:   $A(SP).W  0, aspNoMoreSess: 10 sessions are open, aspNoServers: no answer, reqAborted: from
;                  glASPAbortOS, or an error of the server or of .ATP
;        $1C sessRefnum.W  the number of the session, for the other calls
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, nAppleTalk.a:238
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:238-240
; Doc:   Inside Macintosh: Networking, "ASPOpenSession"
;---------------------------------------------------------------------------------------------------
glASPOpenSession:
        MOVE.W    #openSess,D0
        BRA.S     CtlCall_BootGlue

;---------------------------------------------------------------------------------------------------
; glASPCloseSession                                                                         $022080
;
; Control call 254 to .XPP, closeSess: tells the server that the session ends, and closes it. The
; commands that wait in the session end with an error. The routine has no caller.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block, with ioRefNum:
;                 $1C sessRefnum.W  the number of the session
; Out:   $A(SP).W  0, aspParamErr: no such session, or aspSessClosed: the session is not open
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, nAppleTalk.a:241
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:241-243
; Doc:   Inside Macintosh: Networking, "ASPCloseSession"
;---------------------------------------------------------------------------------------------------
glASPCloseSession:
        MOVE.W    #closeSess,D0
        BRA.S     CtlCall_BootGlue

;---------------------------------------------------------------------------------------------------
; glASPAbortOS                                                                              $022086
;
; Control call 248 to .XPP, abortOS: ends an active glASPOpenSession call that waits for the answer
; of the server. That call gets the result reqAborted. The routine has no caller.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block, with ioRefNum:
;                 $1C abortSCBPtr.L  the session control block of that call
; Out:   $A(SP).W  0, or cbNotFound: no such call waits for a server
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, nAppleTalk.a:244
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:244-246
; Doc:   Inside Macintosh: Networking, "ASPAbortOS"
;---------------------------------------------------------------------------------------------------
glASPAbortOS:
        MOVE.W    #abortOS,D0
        BRA.S     CtlCall_BootGlue

;---------------------------------------------------------------------------------------------------
; glASPGetParms                                                                             $02208C
;
; Control call 249 to .XPP, getParms: gets the limits of the driver. No packet goes out, and a
; session is not necessary. The routine has no caller.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block, with ioRefNum
; Out:   $A(SP).W  0
;        $1C aspMaxCmdSize.W   the largest command: 578 bytes
;        $1E aspQuantumSize.W  the largest reply, and the largest data of a write: 4624 bytes
;        $20 numSesss.W        the number of sessions: 10
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, nAppleTalk.a:247
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:247-249
; Doc:   Inside Macintosh: Networking, "ASPGetParms"
;---------------------------------------------------------------------------------------------------
glASPGetParms:
        MOVE.W    #getParms,D0
        BRA.S     CtlCall_BootGlue

;---------------------------------------------------------------------------------------------------
; glASPCloseAll                                                                             $022092
;
; Control call 247 to .XPP, closeAll: closes the sessions of all programs, one after the other. It
; does not end if it comes to a session that a glASPCloseSession call closes at that time. The
; routine has no caller.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block, with ioRefNum
; Out:   $A(SP).W  0
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, nAppleTalk.a:250
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:250-252
; Doc:   Inside Macintosh: Networking, "ASPCloseAll"
;---------------------------------------------------------------------------------------------------
glASPCloseAll:
        MOVE.W    #closeAll,D0
        BRA.S     CtlCall_BootGlue

;---------------------------------------------------------------------------------------------------
; glASPUserWrite                                                                            $022098
;
; Control call 252 to .XPP, userWrite: sends a command with data to the server, and gets the reply.
; The data does not go out with the command. The server asks for it when it has a buffer. The
; routine has no caller.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block, as for glASPUserCommand, and:
;                 $2C wdSize.W  the size of the data, maximum 4624 bytes
;                 $2E wdPtr.L   the data
; Out:   $A(SP).W  as for glASPUserCommand
;        $2C wdSize.W  the number of bytes that went out
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, nAppleTalk.a:253
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:253-255
; Doc:   Inside Macintosh: Networking, "ASPUserWrite"
;---------------------------------------------------------------------------------------------------
glASPUserWrite:
        MOVE.W    #userWrite,D0
        BRA.S     CtlCall_BootGlue

;---------------------------------------------------------------------------------------------------
; glASPUserCommand                                                                          $02209E
;
; Control call 253 to .XPP, userCommand: sends a command to the server of a session, and gets the
; reply. .XPP does not examine the command. The routine has no caller.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block, with ioRefNum:
;                 $1C sessRefnum.W  the number of the session
;                 $1E aspTimeout.B  the time until the next try, in seconds. The tries have no limit
;                                   0: see PNSendRequest
;                 $20 cbSize.W      the size of the command, maximum 578 bytes
;                 $22 cbPtr.L       the command
;                 $26 rbSize.W      the size of the buffer for the reply
;                 $28 rbPtr.L       the buffer
;                 $32 ccbStart      memory for the driver: a parameter block and a BDS for .ATP
; Out:   $A(SP).W  0, aspParamErr: no such session, aspSessClosed, aspSizeErr: the command is too
;                  large, aspBufTooSmall: a part of the reply is lost, or an error of .ATP
;        $12 cmdResult.L  4 bytes from the server
;        $26 rbSize.W     the size of the reply
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, nAppleTalk.a:256
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:256-258
; Doc:   Inside Macintosh: Networking, "ASPUserCommand"
;---------------------------------------------------------------------------------------------------
glASPUserCommand:
        MOVE.W    #userCommand,D0
        BRA.S     CtlCall_BootGlue

;---------------------------------------------------------------------------------------------------
; glASPGetStatus                                                                            $0220A4
;
; Control call 251 to .XPP, getStatus: asks a server for its status block. A session is not
; necessary. A program can thus examine a server before the login. The routine has no caller.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block, with ioRefNum:
;                 $1E aspTimeout.B  the time until the next try, in seconds. 0 = no next try
;                 $1F aspRetry.B    the number of tries after the first
;                 $20 serverAddr.L  the server: network, node, socket
;                 $26 rbSize.W      the size of the buffer
;                 $28 rbPtr.L       the buffer
;                 $32 ccbStart      memory for the driver: a parameter block and a BDS for .ATP
; Out:   $A(SP).W  0, aspNoServers: no answer, aspBufTooSmall: a part of the block is lost,
;                  or an error of .ATP
;        $26 rbSize.W  the size of the status block
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, nAppleTalk.a:259
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:259-261
; Doc:   Inside Macintosh: Networking, "ASPGetStatus"
;---------------------------------------------------------------------------------------------------
glASPGetStatus:
        MOVE.W    #getStatus,D0
        BRA.S     CtlCall_BootGlue

;---------------------------------------------------------------------------------------------------
; glAFPCommand                                                                              $0220AA
;
; Control call 250 to .XPP, afpCall: sends a command of the AppleTalk Filing Protocol to a file
; server. The first byte of the command is its code, and .XPP selects the session calls from it. A
; login also opens the session, and a logout closes it. A long read or write goes in parts of 4624
; bytes. The routine has no caller.
;
; In:    4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block, with ioRefNum. The fields are those of glASPUserWrite. For a
;                 login, there are 3 different ones:
;                 $2C afpAddrBlock.L    the server: network, node, socket
;                 $30 afpSCBPtr.L       memory for the session control block
;                 $34 afpAttnRoutine.L  the attention routine, or 0
; Out:   $A(SP).W  0, afpParmErr: a bad command code or cbSize = 0, controlErr: a login
;                  with cbSize above 578, or an error of the session calls
;        $12 cmdResult.L  the result of the server
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, nAppleTalk.a:262
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:262-264
; Doc:   Inside Macintosh: Networking, "AFPCommand"
;---------------------------------------------------------------------------------------------------
glAFPCommand:
        MOVE.W    #afpCall,D0
        BRA.S     CtlCall_BootGlue
MPPCtlCall:
        ; MPPCtlCall: the end of the calls to .MPP. It puts the reference number into the parameter
        ;             block.
        MOVEA.L   6(SP),A0
        MOVE.W    #-(mppUnitNum+1),ioRefNum(A0) ; .MPP
        BRA.S     CtlCall_BootGlue

;---------------------------------------------------------------------------------------------------
; ATPCtlCall                                                                                $0220BC
;
; The end of the calls to .ATP and, from CtlCall_BootGlue, of all 32 calls of this glue. It puts the
; code into the parameter block and makes the Control call. The result replaces the arguments on the
; stack.
;
; An asynchronous call returns immediately, and the result 0 shows only that the driver has the
; call. ioResult is 1 until the call ends. Then it has the real result, and the driver calls the
; routine at ioCompletion.
;
; If the driver is not open, each call gives badUnitErr, notOpenErr or controlErr.
;
; In:    D0.W     the code of the call
;        4(SP).B  not 0 = asynchronous
;        6(SP).L  the parameter block
; Out:   $A(SP).W  the result
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, nAppleTalk.a:226
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:226-293
;---------------------------------------------------------------------------------------------------
ATPCtlCall:
        MOVEA.L   6(SP),A0
        MOVE.W    #-(atpUnitNum+1),ioRefNum(A0) ; .ATP
CtlCall_BootGlue:
        MOVEA.L   (SP)+,A1                      ; the return address
        MOVE.B    (SP)+,D1                      ; the flag for asynchronous
        MOVEA.L   (SP)+,A0
        MOVE.W    D0,csCode(A0)
        TST.B     D1
        BNE.S     ATPCtlCall.async
        _Control
        BRA.S     ATPCtlCall.done
ATPCtlCall.async:
        _Control +$400                          ; asynchronous
ATPCtlCall.done:
        MOVE.W    D0,(SP)
        JMP       (A1)
XPPName:
        DC.B      4,'.XPP',0                    ; the name of the driver, for OpenXPP

;---------------------------------------------------------------------------------------------------
; BuildDDPwds                                                                               $0220E4
;
; Makes the write data structure (WDS) for a datagram with one block of data. The first entry is a
; header of 17 bytes. .MPP needs it at an odd address, and the routine does not use its first byte.
; The second entry is the data.
;
; In:    4(SP).W    size of the data
;        6(SP).W    DDP type, in the low byte
;        8(SP).L    destination: network, node, socket
;        $C(SP).L   the data
;        $10(SP).L  17 bytes for the header
;        $14(SP).L  14 bytes for the WDS
; Out:   the WDS and the header
; Uses:  none
; Name:  Apple, nAppleTalk.a:369
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:369-393
;---------------------------------------------------------------------------------------------------
BuildDDPwds:
        MOVEM.L   D1-D2/A0-A2,-(SP)
        MOVEM.L   $18(SP),D1-D2/A0-A2           ; D1 = size and type, D2 = destination, A0 = data, A1 = header, A2 = WDS
        PEA       1(A1)                         ; the odd address
        MOVE.L    (SP)+,2(A2)                   ; address of the header. .MPP puts its size at 0(A2)
        MOVE.L    A0,wdsEntrySz+2(A2)
        CLR.W     2*wdsEntrySz(A2)              ; the end of the WDS
        SWAP      D2                            ; the network
        MOVE.W    D2,1+lapHdSz+ddpDstNet(A1)
        SWAP      D2
        MOVE.B    D2,1+lapHdSz+ddpDstSkt(A1)
        ASR.W     #8,D2
        MOVE.B    D2,1+lapHdSz+ddpDstNode(A1)
        MOVE.B    D1,1+lapHdSz+ddpType(A1)
        SWAP      D1
        MOVE.W    D1,wdsEntrySz(A2)             ; size of the data
        MOVEM.L   (SP)+,D1-D2/A0-A2
        MOVE.L    (SP),$14(SP)                  ; move the return address over the 20 bytes of arguments
        ADDA.W    #$14,SP
        RTS

;---------------------------------------------------------------------------------------------------
; NBPSetEntity                                                                              $022128
;
; Puts the 3 parts of an NBP name together in a buffer: object, type and zone.
;
; In:    4(SP).L    the zone, a string
;        8(SP).L    the type, a string
;        $C(SP).L   the object, a string
;        $10(SP).L  the buffer, maximum 99 bytes
; Out:   the buffer
; Uses:  none
; Name:  Apple, nAppleTalk.a:398
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:398-409
;---------------------------------------------------------------------------------------------------
NBPSetEntity:
        MOVEM.L   D0/A0-A1,-(SP)
        MOVEQ     #$1C,D0                       ; the object, as an offset for the stack in MoveAstring
        BSR.S     MoveAstring
        MOVE.W    #$18,D0                       ; the type
        BSR.S     MoveAstring
        MOVE.W    #$14,D0                       ; the zone
        BSR.S     MoveAstring
        MOVEM.L   (SP)+,D0/A0-A1
        MOVE.L    (SP),$10(SP)                  ; move the return address over the 16 bytes of arguments
        ADDA.W    #$10,SP
        RTS

;---------------------------------------------------------------------------------------------------
; MoveAstring                                                                               $02214A
;
; Copies one string to the end of the name for NBPSetEntity. The buffer address on the stack of the
; caller moves on by the size of the string.
;
; In:    D0.W  offset of the argument from the stack pointer
; Out:   none
; Uses:  D0, A0, A1
; Name:  Apple, nAppleTalk.a:410
; Apple: Libs/InterfaceSrcs/nAppleTalk.a:410-419
;---------------------------------------------------------------------------------------------------
MoveAstring:
        MOVEA.L   0(SP,D0.W),A0
        MOVEQ     #0,D0
        MOVE.B    (A0),D0
        ADDQ.L    #1,D0                         ; and the length byte
        MOVEA.L   $20(SP),A1                    ; the buffer
        ADD.L     D0,$20(SP)                    ; the next string goes after this one
        _BlockMove
        RTS
ListEl1:
        ; The variables of the socket glue. In a program, the linker puts them with the code in RAM.
        ; In the ROM they are always 0, and a write to them has no effect. The routines after them
        ; that use these variables thus cannot do all their work here. .ATBOOT has its own socket
        ; listener and does not need the variables.
        DC.L      0                             ; ListEl1: the first handle to dispose of
        DCB.B     4*6,0                         ; myHndlrTable: 4 protocol handlers, no code here uses them
theSocketTable: DCB.B  12,0                     ; theSocketTable: 12 socket numbers
        DCB.B     12,0                          ; 12 flags: a packet came in
        DCB.B     12*4,0                        ; 12 addresses of read blocks
saveArea: DC.W   0                              ; saveArea: offset of the entry in the table
        DC.L      0                             ; the end of the header in the read header area
        ; No code of this ROM uses the next 6 variables. In the full library they are for .MPP
        ; protocol handlers, DDPWrite, DDPRead and .ATP.
        DC.L      0                             ; tmpHandler
        DC.W      0                             ; myRHALen
        DC.W      0                             ; tmpHndlrEntry
        DC.L      0                             ; retAddr
        DC.L      0                             ; returnAddr
        DC.L      0                             ; SktQElList
MPPName:
        DC.B      4,'.MPP '                     ; MPPName
        DC.B      4,'.ATP '                     ; ATPName
        DC.B      0                             ; NBPLoadStatus
        DC.B      0                             ; for a word address
        DCB.B     99,0                          ; tmpEntityName: a buffer for the name of an NBP call
        DC.B      0                             ; makes the length even

;---------------------------------------------------------------------------------------------------
; RemoveHdlBlks                                                                             $022250
;
; Disposes of the handles in the list at skListHead. Code at interrupt time cannot release memory.
; It puts the handles into this list, and DDPOpenSocket, DDPCloseSocket and NBPExtract release them.
; In the ROM the list is always empty.
;
; In:    none
; Out:   none
; Uses:  D0, A0
; Name:  Apple, piMAIN.a:382
; Apple: Libs/InterfaceSrcs/piMAIN.a:378-402
;---------------------------------------------------------------------------------------------------
RemoveHdlBlks:
        MOVEM.L   A1-A2,-(SP)
        LEA       ListEl1(PC),A1                ; the list head
RemoveHdlBlks.next:
        MOVE.W    SR,-(SP)
        MOVE.W    #$2600,SR                     ; interrupts off: levels 1 to 6
        MOVEA.L   skListHead(A1),A0
        MOVEA.L   (A0),A2                       ; before the test for 0: an empty list reads address 0
        MOVE.L    A0,D0
        BEQ.S     RemoveHdlBlks.unlinked        ; the end of the list
        MOVE.L    (A2),skListHead(A1)           ; each handle has the address of the next in its block
RemoveHdlBlks.unlinked:
        MOVE.W    (SP)+,SR
        TST.L     D0
        BEQ.S     RemoveHdlBlks.done
        _DisposHandle
        BRA.S     RemoveHdlBlks.next
RemoveHdlBlks.done:
        MOVEM.L   (SP)+,A1-A2
        RTS
ExitD3:
        ; The common end of the 2 socket calls. D2 = the return address, D0 = the result, and the
        ; first long on the stack is D3 of the caller.
        MOVE.L    (SP)+,D3
        MOVE.W    D0,(SP)
        MOVEA.L   D2,A1
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; UnlockAndLinkHdl                                                                          $022280
;
; Unlocks a handle and puts it at the start of the list for RemoveHdlBlks. An interrupt routine can
; call it. The first 4 bytes of the block become the link.
;
; In:    A0.L  the handle
; Out:   the list. In the ROM the write to skListHead has no effect
; Uses:  D0
; Name:  Apple, piMAIN.a:518
; Apple: Libs/InterfaceSrcs/piMAIN.a:518-533
;---------------------------------------------------------------------------------------------------
UnlockAndLinkHdl:
        MOVE.L    A1,-(SP)
        _HUnlock
        MOVEA.L   (A0),A1                       ; the block
        MOVE.W    SR,-(SP)
        MOVE.W    #$2600,SR                     ; interrupts off
        MOVE.L    ListEl1(PC),(A1)              ; the link to the first handle
        LEA       ListEl1(PC),A1
        MOVE.L    A0,skListHead(A1)
        MOVE.W    (SP)+,SR
        MOVEA.L   (SP)+,A1
        RTS

;---------------------------------------------------------------------------------------------------
; IsMPPOpen                                                                                 $02229C
;
; Tells if the driver .MPP is open.
;
; In:    PortBUse  the use of the printer port
; Out:   4(SP).B   1 = open, 0 = not open
; Uses:  D0, D1
; Name:  Apple, piMAIN.a:654
; Apple: Libs/InterfaceSrcs/piMAIN.a:654-664
;---------------------------------------------------------------------------------------------------
IsMPPOpen:
        MOVEQ     #0,D1
        MOVE.B    PortBUse,D0
        BMI.S     IsMPPOpen.done                ; negative: the port is free
        ANDI.B    #$F,D0
        SUBQ.B    #useATalk,D0
        BNE.S     IsMPPOpen.done
        MOVEQ     #1,D1
IsMPPOpen.done:
        MOVE.B    D1,4(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; glMPPOpen                                                                                 $0222B4
;
; Opens the driver .MPP, if it is not open. .ATBOOT calls this routine before it looks for a server.
;
; In:    none
; Out:   4(SP).W  0, portInUse, portNotCf or an error of the driver
; Uses:  D0, D1, A0, A1, and what the driver changes
; Name:  Apple, MPPOpen in piMAIN.a:775
; Apple: Libs/InterfaceSrcs/piMAIN.a:775-812
;---------------------------------------------------------------------------------------------------
glMPPOpen:
        CLR.W     -(SP)                         ; for the result of IsMPPOpen
        JSR       IsMPPOpen(PC)
        CLR.W     D0
        TST.B     (SP)+
        BNE.S     glMPPOpen.done                ; open: no error
        MOVE.B    PortBUse,D1
        BMI.S     glMPPOpen.free                ; the port is free
        MOVEQ     #portInUse,D0
        BRA.S     glMPPOpen.done
glMPPOpen.free:
        MOVE.B    SPConfig,D0
        ANDI.B    #$F,D0
        SUBQ.B    #useATalk,D0
        BLE.S     glMPPOpen.open                ; the port is for AppleTalk, or for no special use
        MOVEQ     #portNotCf,D0
        BRA.S     glMPPOpen.done
glMPPOpen.open:
        SUBA.W    #ioQElSize,SP
        MOVEA.L   SP,A0
        LEA       MPPName(PC),A1
        MOVE.L    A1,ioFileName(A0)
        CLR.B     ioPermssn(A0)
        _Open
        ADDA.W    #ioQElSize,SP
glMPPOpen.done:
        MOVE.W    D0,4(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; SocketListener                                                                            $0222F8
;
; The socket listener of the glue: it puts a datagram into the buffer of a DDPRead call. .MPP calls
; it at interrupt time. DDPRead is not in the ROM, .ATBOOT has its own listener, and the variables
; cannot change. The routine thus has no use here. The bytes of a packet come faster than the
; routine can find the buffer. It first reads 4 bytes into the read header area. Then it finds the
; buffer, reads the other bytes, and copies the first 4.
;
; In:    A0-A2.L  for .MPP: the chip and the variables
;        A3.L     the end of the header in the read header area
;        A4.L     ReadPacket. ReadRest is at 2(A4)
;        D0.B     number of the socket
;        D1.W     number of bytes that are not read
; Out:   the AppleTalk record and its buffer
; Uses:  D0-D3, A0, A1, A3, A5, and what the routines at A4 change
; Name:  Apple, piDDP.a:83
; Apple: Libs/InterfaceSrcs/piDDP.a:83-243
;---------------------------------------------------------------------------------------------------
SocketListener:
        MOVEQ     #4,D3
        CMP.W     D3,D1
        BCC.S     SocketListener.readFirst
        MOVE.W    D1,D3                         ; the packet has less than 4 bytes
SocketListener.readFirst:
        LEA       saveArea(PC),A5               ; A5 = the saved values
        MOVE.L    A3,skRHAPtr(A5)
        MOVE.W    D3,D2
        SWAP      D2                            ; D2 = number of bytes and the socket
        MOVE.B    D0,D2
        TST.W     D3
        BEQ.S     SocketListener.find
        JSR       (A4)                          ; ReadPacket. The next lines have little time
        BNE.S     SocketListener.error          ; an error
        ; Find the socket in the table, and its read block.
SocketListener.find:
        LEA       theSocketTable(PC),A3
        MOVEQ     #12-1,D3
SocketListener.nextSocket:
        CMP.B     0(A3,D3.W),D2
        DBEQ      D3,SocketListener.nextSocket
        BNE.S     SocketListener.discard
        LSL.W     #2,D3                         ; 4 bytes for an address
        MOVE.W    D3,(A5)
        MOVEA.L   skReadPtr(A3,D3.W),A3
        MOVE.L    A3,D0
        BEQ.S     SocketListener.discard        ; no program waits for a packet
        MOVEA.L   rbRecord(A3),A3
        MOVEA.L   (A3),A3                       ; A3 = the AppleTalk record
        MOVE.W    abReqCount(A3),D3
        MOVEA.L   abDataPtr(A3),A3
        SWAP      D2
        ADDA.W    D2,A3                         ; after the first bytes
        SUB.W     D2,D3
        JSR       2(A4)                         ; ReadRest
        BNE.S     SocketListener.error
        BRA.S     SocketListener.havePacket
SocketListener.error:
        RTS
        ; ReadRest with a size of 0 discards the packet.
SocketListener.discard:
        MOVEQ     #0,D3
        JMP       2(A4)
        ; The packet is in memory. D3 is less than 0 if the buffer was too small.
SocketListener.havePacket:
        TST.W     D3
        BGE.S     SocketListener.setRecord
        MOVE.W    #buf2SmallErr,D0
SocketListener.setRecord:
        MOVE.L    A2,-(SP)                      ; keep the variables of .MPP
        LEA       saveArea(PC),A1
        LEA       theSocketTable(PC),A2
        MOVE.W    (A1),D1
        MOVEA.L   skReadPtr(A2,D1.W),A2
        MOVEA.L   rbRecord(A2),A0
        MOVEA.L   (A0),A0                       ; A0 = the AppleTalk record
        MOVE.W    abReqCount(A0),D1
        SUB.W     D3,D1
        MOVE.W    D1,abActCount(A0)
        MOVEA.L   skRHAPtr(A1),A3
        MOVEA.L   abDataPtr(A0),A2
        CMP.W     abReqCount(A0),D2
        BLE.S     SocketListener.copyNext
        MOVE.W    abReqCount(A0),D2             ; only the bytes that go into the buffer
        ; Copy the first bytes, from the last to the first.
SocketListener.copyNext:
        SUBQ.W    #1,D2
        BLT.S     SocketListener.copied
        MOVE.B    0(A3,D2.W),0(A2,D2.W)
        BRA.S     SocketListener.copyNext
SocketListener.copied:
        MOVEA.L   (SP)+,A2
        ; Fill the record: result, type, sender and destination.
        MOVE.W    D0,abResult(A0)
        CLR.B     abType-1(A0)
        MOVE.B    ddpType-ddphSzLong(A3),abType(A0)
        MOVE.B    ddpSrcSkt-ddphSzLong(A3),abSocket(A0)
        CLR.B     abNodeID-1(A0)
        MOVE.B    toRHA+lapDstAdr(A2),abNodeID(A0)
        MOVE.W    (A1),D2
        MOVE.W    D2,D1
        LSR.W     #2,D1                         ; the index for the flags
        LEA       theSocketTable(PC),A1
        CMPI.B    #shortDDP,toRHA+lapType(A2)
        BNE.S     SocketListener.longHeader     ; a long header
        MOVE.B    toRHA+lapSrcAdr(A2),abNode(A0)
        CLR.W     abNet(A0)                     ; this network
        MOVEA.L   skReadPtr(A1,D2.W),A3
        BRA.S     SocketListener.complete
SocketListener.longHeader:
        MOVE.B    ddpSrcNode-ddphSzLong(A3),abNode(A0)
        MOVE.W    ddpSrcNet-ddphSzLong(A3),abNet(A0)
        TST.W     ddpChecksum-ddphSzLong(A3)
        MOVEA.L   skReadPtr(A1,D2.W),A3
        BEQ.S     SocketListener.complete       ; the sender made no checksum
        TST.W     D0
        BNE.S     SocketListener.complete       ; the buffer does not have the full packet
        BSR.W     CalcCheckSum
        BEQ.S     SocketListener.complete       ; a good checksum
        TST.B     rbSumErr(A3)
        BEQ.S     SocketListener.exit           ; discard the packet, and wait for the next
        MOVE.W    #ckSumErr,abResult(A0)
        ; The read is complete. Tell the program with an event, or with the flag in the table.
SocketListener.complete:
        MOVEA.L   rbRecord(A3),A0
        _HUnlock
        TST.B     rbAsync(A3)
        BEQ.S     SocketListener.sync
        MOVE.L    A0,D0                         ; the message: the handle of the record
        MOVEA.W   #netWorkEvt,A0
        _PostEvent
        BRA.S     SocketListener.unlink
SocketListener.sync:
        ST        skRcvFlag(A1,D1.W)
SocketListener.unlink:
        MOVE.L    (A3),skReadPtr(A1,D2.W)       ; the next read block
        MOVEA.L   rbHandle(A3),A0
        JSR       UnlockAndLinkHdl(PC)
SocketListener.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; CalcCheckSum                                                                              $022432
;
; Calculates the checksum of a datagram with a long header, and compares it. The checksum starts at
; the network number of the destination and includes the data. If there is no data, the sum is
; incorrect: see DoCheckSum.
;
; In:    A0.L  the AppleTalk record
;        A2.L  the variables of .MPP
; Out:   D3.W  0 = the checksum is good, and the condition codes for it
; Uses:  D0, D3
; Name:  Apple, piDDP.a:269
; Apple: Libs/InterfaceSrcs/piDDP.a:269-285
;---------------------------------------------------------------------------------------------------
CalcCheckSum:
        MOVEM.L   D1/A1,-(SP)
        CLR.W     D3
        LEA       toRHA+lapHdSz+ddpDstNet(A2),A1
        MOVEQ     #ddphSzLong-ddpDstNet,D1      ; the header without its size and checksum
        BSR.S     DoCheckSum
        MOVEA.L   abDataPtr(A0),A1
        MOVE.W    abActCount(A0),D1
        BSR.S     DoCheckSum
        TST.W     D3
        BNE.S     CalcCheckSum.compare
        SUBQ.W    #1,D3                         ; 0 means no checksum: a sum of 0 becomes -1
CalcCheckSum.compare:
        SUB.W     toRHA+lapHdSz+ddpChecksum(A2),D3
        MOVEM.L   (SP)+,D1/A1
        RTS

;---------------------------------------------------------------------------------------------------
; DoCheckSum                                                                                $02245A
;
; Adds bytes to a DDP checksum. After each byte the sum rotates left by 1 bit.
;
; In:    A1.L  the bytes
;        D1.W  their number. 0 gives 65536 bytes
;        D3.W  the sum
; Out:   D3.W  the new sum
; Uses:  D0, D1, D3, A1
; Name:  Apple, piDDP.a:301
; Apple: Libs/InterfaceSrcs/piDDP.a:301-307
;---------------------------------------------------------------------------------------------------
DoCheckSum:
        CLR.W     D0
        SUBQ.W    #1,D1
DoCheckSum.next:
        MOVE.B    (A1)+,D0
        ADD.W     D0,D3
        ROL.W     #1,D3
        DBF       D1,DoCheckSum.next
        RTS

;---------------------------------------------------------------------------------------------------
; LookUpSkt                                                                                 $02246A
;
; Finds a socket in the table of the glue.
;
; In:    D3.B  number of the socket
; Out:   D1.W  its index, and the condition code EQ if it is there
;        A1.L  the table
; Uses:  D1, A1
; Name:  Apple, piDDP.a:326
; Apple: Libs/InterfaceSrcs/piDDP.a:326-333
;---------------------------------------------------------------------------------------------------
LookUpSkt:
        LEA       theSocketTable(PC),A1
        MOVEQ     #12-1,D1
LookUpSkt.next:
        CMP.B     0(A1,D1.W),D3
        DBEQ      D1,LookUpSkt.next
        RTS

;---------------------------------------------------------------------------------------------------
; DDPOpenSocket                                                                             $02247A
;
; Opens a DDP socket. If the caller gives no listener, the routine installs SocketListener and
; writes the socket into its table. .ATBOOT opens socket 10 with its own listener.
;
; In:    4(SP).L   the socket listener, or 0
;        8(SP).L   address of a word with the socket number. 0 = .MPP selects a number
; Out:   $C(SP).W  0, ddpSktErr or an error of .MPP
;        the word has the socket number
; Uses:  D0-D2, A0, A1, and what the driver changes
; Name:  Apple, piDDP.a:374
; Apple: Libs/InterfaceSrcs/piDDP.a:374-428
;---------------------------------------------------------------------------------------------------
DDPOpenSocket:
        JSR       RemoveHdlBlks(PC)
        MOVE.L    (SP)+,D2                      ; D2 = the return address
        MOVEA.L   (SP)+,A1
        MOVE.L    A1,D1                         ; D1 = the listener
        BNE.S     DDPOpenSocket.haveListener
        LEA       SocketListener(PC),A1
        MOVE.L    A1,D1
DDPOpenSocket.haveListener:
        MOVEA.L   (SP)+,A1
        MOVE.L    D3,-(SP)
        MOVE.B    1(A1),D3                      ; the low byte of the word
        SUBA.W    #ioQElSize,SP
        MOVEA.L   SP,A0
        MOVE.B    D3,socket(A0)
        MOVE.L    D1,listener(A0)
        MOVE.W    #openSkt,csCode(A0)
        MOVE.W    #-(mppUnitNum+1),ioRefNum(A0) ; .MPP
        _Control
        TST.W     D0
        BNE.S     DDPOpenSocket.done
        MOVE.B    socket(A0),D3                 ; .MPP gives the number that it selected
        MOVE.B    D3,1(A1)
        LEA       SocketListener(PC),A0
        CMPA.L    D1,A0
        BNE.S     DDPOpenSocket.done            ; the listener of the caller: no entry in the table
        LEA       theSocketTable(PC),A1
        MOVE.W    #12-1,D1
DDPOpenSocket.nextEntry:
        TST.B     0(A1,D1.W)
        DBEQ      D1,DDPOpenSocket.nextEntry
        BNE.S     DDPOpenSocket.full            ; the table is full
        MOVE.B    D3,0(A1,D1.W)
        CLR.B     skRcvFlag(A1,D1.W)
        LSL.W     #2,D1
        CLR.L     skReadPtr(A1,D1.W)
        BRA.S     DDPOpenSocket.done
DDPOpenSocket.full:
        MOVE.W    #ddpSktErr,D0
DDPOpenSocket.done:
        ADDA.W    #ioQElSize,SP
        JMP       ExitD3(PC)

;---------------------------------------------------------------------------------------------------
; DDPCloseSocket                                                                            $0224F2
;
; Closes a DDP socket. The table of the glue can have reads of this socket that wait for a packet.
; The routine puts their memory into the list for RemoveHdlBlks.
;
; In:    4(SP).W  the socket number
; Out:   6(SP).W  0 or an error of .MPP
; Uses:  D0-D2, A0, A1, and what the driver changes
; Name:  Apple, piDDP.a:464
; Apple: Libs/InterfaceSrcs/piDDP.a:464-507
;---------------------------------------------------------------------------------------------------
DDPCloseSocket:
        JSR       RemoveHdlBlks(PC)
        MOVE.L    (SP)+,D2                      ; D2 = the return address
        MOVE.W    (SP)+,D0
        MOVE.L    D3,-(SP)
        MOVE.B    D0,D3
        SUBA.W    #ioQElSize,SP
        MOVEA.L   SP,A0
        MOVE.B    D3,socket(A0)
        MOVE.W    #closeSkt,csCode(A0)
        MOVE.W    #-(mppUnitNum+1),ioRefNum(A0) ; .MPP
        _Control
        ADDA.W    #ioQElSize,SP
        TST.B     D0
        BNE.S     DDPCloseSocket.done
        JSR       LookUpSkt(PC)
        BNE.S     DDPCloseSocket.done           ; not in the table
        CLR.B     0(A1,D1.W)                    ; the entry is free
        CLR.B     skRcvFlag(A1,D1.W)
        LSL.W     #2,D1
        MOVEA.L   skReadPtr(A1,D1.W),A0
        CLR.L     skReadPtr(A1,D1.W)
        MOVEA.L   A0,A1                         ; A1 = the first read block
DDPCloseSocket.nextRead:
        MOVE.L    A1,D0
        BEQ.S     DDPCloseSocket.done
        MOVEA.L   rbRecord(A1),A0
        _HUnlock
        MOVEA.L   A1,A0
        _RecoverHandle
        MOVEA.L   (A1),A1                       ; the next read block
        JSR       UnlockAndLinkHdl(PC)
        BRA.S     DDPCloseSocket.nextRead
DDPCloseSocket.done:
        JMP       ExitD3(PC)

;---------------------------------------------------------------------------------------------------
; NBPExtract                                                                                $022552
;
; Gets one name and its address from the reply buffer of a PLookupName call. The buffer has entries
; of different sizes: 4 bytes for the address, 1 byte for the enumerator, and 3 strings. The routine
; ignores the enumerator. It goes from entry to entry, from the first.
;
; In:    4(SP).L    place for the address: network, node, socket
;        8(SP).L    place for the name: object, type and zone, 34 bytes for each
;        $C(SP).W   number of the entry, 1 = the first
;        $E(SP).W   number of entries in the buffer
;        $10(SP).L  the buffer
; Out:   $14(SP).W  0, or extractErr if there is no such entry
; Uses:  D0-D2, A0, A1
; Name:  Apple, piNBP.a:351
; Apple: Libs/InterfaceSrcs/piNBP.a:351-391
;---------------------------------------------------------------------------------------------------
NBPExtract:
        JSR       RemoveHdlBlks(PC)
        LEA       $C(SP),A0
        MOVE.W    #extractErr,D2                ; if the number is not good
        MOVE.W    (A0)+,D1
        BEQ.S     NBPExtract.ExtError           ; 0 is not a number of an entry
        CMP.W     (A0)+,D1
        BHI.S     NBPExtract.ExtError           ; too large
        MOVEA.L   (A0),A1
NBPExtract.ExtLoop:
        SUBQ.W    #1,D1                         ; the next entry
        BEQ.S     NBPExtract.ExtGot
        ADDQ.W    #tupleName,A1
        CLR.W     D2
        MOVE.B    (A1),D2                       ; D2 = the sizes of the 3 strings
        ADD.B     1(A1,D2.W),D2
        ADD.B     2(A1,D2.W),D2
        ADDQ.B    #3,D2                         ; and their 3 length bytes
        ADDA.W    D2,A1
        BRA.S     NBPExtract.ExtLoop
NBPExtract.ExtGot:
        MOVEA.L   4(SP),A0                      ; the address, 4 bytes
        MOVE.B    (A1)+,(A0)+
        MOVE.B    (A1)+,(A0)+
        MOVE.B    (A1)+,(A0)+
        MOVE.B    (A1)+,(A0)+
        ADDQ.W    #1,A1                         ; the enumerator: it makes 2 names on one socket different
        MOVEQ     #3,D2                         ; 3 strings. D2 also becomes 0, the result
        MOVE.L    8(SP),D0
NBPExtract.nextString:
        MOVEA.L   D0,A0
        MOVE.B    (A1),D1                       ; length
NBPExtract.nextByte:
        MOVE.B    (A1)+,(A0)+                   ; the length byte also moves
        SUBQ.B    #1,D1
        BCC.S     NBPExtract.nextByte
        ADDI.L    #34,D0                        ; space for one string
        SUBQ.W    #1,D2
        BNE.S     NBPExtract.nextString
NBPExtract.ExtError:
        MOVEA.L   (SP)+,A1
        ADDA.W    #$10,SP                       ; remove the 16 bytes of arguments
        MOVE.W    D2,(SP)
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; glMemset                                                                                  $0225B2
;
; Writes the same byte into each byte of a block. .ATBOOT clears the record of its graphics with it.
;
; In:    4(SP).L   the block
;        8(SP).L   the byte, in the low 8 bits
;        $C(SP).L  number of bytes
; Out:   D0.L      the block
; Uses:  D0
; Name:  Apple, memset of the C library
;---------------------------------------------------------------------------------------------------
glMemset:
        LINK.W    A6,#0
        MOVEM.L   D6-D7/A3-A4,-(SP)
        MOVE.L    $10(A6),D6
        MOVE.L    $C(A6),D7
        MOVEA.L   8(A6),A4
        MOVEA.L   A4,A3                         ; keep the address for the result
        BRA.S     glMemset.test
glMemset.next:
        MOVE.B    D7,(A4)+
glMemset.test:
        MOVE.L    D6,D0
        SUBQ.L    #1,D6
        TST.L     D0
        BHI.S     glMemset.next
        MOVE.L    A3,D0
        MOVEM.L   -$10(A6),D6-D7/A3-A4
        UNLK      A6
        RTS
        DC.B      $80+6,'memset',0              ; the name of the routine for MacsBug: length and text
        DC.W      0                             ; the size of the constants: none
OldPictures1:
        ; These 826 bytes are old: they are bytes of picture 0 of the SE (SlidePic0), at the same
        ; address. The new code is shorter than the pictures, and Apple did not clear the space.
        DC.W      $8020,$2454,$5455,$0841,$0204,$8090,$A821,$0091,$24A0,$14A2,$81F9,$0014,$F7FA,$F77F,$5D54,$9455
        DC.W      $2ADB,$6EDA,$EEDD,$F755,$AFFF,$0041,$7FFA,$FF01,$A09F,$FAFF,$1AF0,$49FF,$FE8B,$4808,$0294,$9285
        DC.W      $2022,$0000,$5008,$0202,$822A,$8521,$0952,$1095,$F900,$14FF,$7FD5,$EAF6,$9251,$493F,$6DB5,$DB7F
        DC.W      $F75E,$FAFF,$FFE9,$147F,$FAFF,$02C8,$2F7F,$FBFF,$1AE1,$0BFF,$FEB5,$4100,$4000,$8000,$AA81,$0841
        DC.W      $0222,$4450,$0880,$2809,$5402,$C824,$F900,$14FF,$FF7F,$BFDA,$A545,$2AAD,$B5B5,$6F5B,$776A,$AEDF
        DC.W      $FFF4,$00BF,$FBFF,$04FE,$A009,$42D7,$FCFF,$1AC8,$2BFF,$FF55,$2022,$0422,$2550,$0809,$4008,$2880
        DC.W      $114A,$A492,$8294,$02A8,$2442,$F900,$14F7,$FAEA,$F57D,$5494,$A2BE,$D6DF,$6DFF,$DDAB,$B57F,$FFFD
        DC.W      $4A3F,$FCFF,$06FE,$A115,$0000,$14BF,$FDFF,$1A82,$AFFF,$FF4B,$A800,$0080,$0004,$4120,$0202,$8009
        DC.W      $0AAA,$9228,$5422,$A885,$2152,$F900,$14FF,$FFBF,$DFF7,$52AA,$8A57,$5AD5,$B5B7,$EDBE,$D7EB,$FFFF
        DC.W      $505F,$FDFF,$08EA,$9108,$4020,$1100,$255F,$FEFF,$1A50,$BFFF,$FF2A,$A144,$8808,$4820,$1104,$1090
        DC.W      $1520,$40B5,$7BEF,$492A,$9414,$8B29,$F900,$14FF,$FFF5,$7BD6,$A911,$297D,$EF75,$B77F,$77EB,$5ABF
        DC.W      $7FFF,$D507,$FEFF,$03AA,$9200,$02FE,$0002,$4141,$57FE,$FF1A,$027F,$FFFF,$A694,$1000,$0001,$0104
        DC.W      $5140,$0140,$0415,$7FFF,$FFEA,$8842,$52A4,$85F9,$0025,$EFFA,$ADAF,$7DA5,$5555,$7D6B,$5EDD,$FFD6
        DC.W      $AD6A,$F5FF,$FFFD,$55FF,$FFFA,$0000,$0440,$0500,$8208,$0804,$FFFF,$FE0B,$FEFF,$0D97,$5000,$4081
        DC.W      $0008,$2002,$0404,$0041,$14FD,$FF04,$A22A,$8221,$55F9,$00FE,$FF22,$FDEB,$54A4,$92D7,$BDD6,$D6BB
        DC.W      $BFB6,$EFD6,$BFFF,$FF52,$FFFF,$2050,$4450,$1000,$4820,$8000,$202B,$FFFC,$55FE,$FF0D,$AB49,$4A08
        DC.W      $1012,$0001,$0880,$4015,$1042,$FDFF,$04ED,$A8A8,$8B2A,$F900,$10FF,$7D57,$76BE,$D22A,$2AFE,$D57B
        DC.W      $7BEF,$EADA,$B5BB,$FEFF,$11AA,$FFFC,$8002,$0001,$0090,$0200,$1041,$0105,$FFF9,$1FFE,$FF0D,$ADA4
        DC.W      $0001,$0000,$4108,$2009,$1140,$042B,$FDFF,$04F4,$8A2A,$948A,$F900,$25FF,$FFFD,$5FF5,$E949,$45FA
        DC.W      $EFAB,$AD7E,$DEAB,$76AF,$5FFF,$FFF9,$7FF0,$0A00,$8008,$2405,$2891,$0208,$0840,$7FF4,$6FFE,$FF0D
        DC.W      $D752,$A550,$0444,$0840,$0220,$040A,$2115,$FDFF,$04F2,$290A,$24A9,$F900,$10FF,$FFF7,$F55F,$5525
        DC.W      $55D7,$AADE,$B7F7,$BFB7,$5EF5,$FEFF,$10FC,$2FD5,$2048,$1242,$0155,$EF50,$2000,$4011,$7FF2,$FDFF
        DC.W      $0DDB,$A880,$0220,$0000,$1108,$82A0,$A088,$47FD,$FF04,$FAA4,$A888,$25F9,$0016,$EFFF,$5DFF,$FAF4
        DC.W      $A457,$FD7F,$75FA,$BFAA,$D5EB,$D7BF,$FFFF,$FEAD,$01FD,$0009,$8ABB,$FFD4,$8092,$1104,$7FD2,$FDFF
        DC.W      $0DEF,$A410,$2001,$0892,$0440,$080A,$0480,$57FD,$FF04,$F552,$A254,$95F9,$0011,$FEFF,$FF5E,$EEAA
        DC.W      $552B,$FF55,$B75F,$FAFF,$5FBF,$BEEF,$FEFF,$0614,$2809,$1244,$882B,$FEFF,$0554
