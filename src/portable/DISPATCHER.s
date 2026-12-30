; DISPATCHER.s
; A-trap dispatcher (OS/TrapDispatcher/Dispatch.a)
; $004DB6-$004FC6
;
; The 68000 has no instructions that start with $A. Such a word, a trap word, causes an exception,
; and the exception comes here through the vector at $0028. The dispatcher finds the routine for the
; trap in a table in RAM and goes to it. Programs and the ROM use traps to call the system. A patch
; changes an address in the table. The entry of a trap without a routine has the address of BadTrap,
; which gives system error 12.
;
; 3 DISPATCHERS. InitDispatcher makes the 2 tables from DSPTABLE.s. It also selects a dispatcher by
; CPUFlag, the type of the processor: EMT1010 for a 68000, Dispatcher68010 for a 68010, and
; ATrap68020 for all others. This machine has a 68000 and uses EMT1010.
;
; THE TRAP WORD. Bit 11 selects one of 2 types.
;
;     Toolbox    1010 1ann nnnn nnnn    n = the number, for the 1,024 entries of ToolTable at $0E00
;                                       a = auto-pop, the dispatcher removes one return address
;     OS         1010 0ffc nnnn nnnn    n = the number, for the 256 entries of OSTable at $0400
;                                       f = 2 flags for the routine
;                                       c = 1: A0 is a result
;
; The dispatcher does not use the 2 flags. For the Device Manager, bit 10 is asynchronous and bit 9
; is immediate. For _PMgrOp and _Sleep, the 2 bits select different functions.
;
; TOOLBOX TRAPS. The routine gets all registers and the stack as the caller had them, and returns
; directly to the program. The dispatcher saves no registers for the caller. Auto-pop is for a
; program that calls the trap word with a JSR: the routine then returns to the caller of the JSR.
;
; OS TRAPS. The routine gets the trap word in D1. The dispatcher gives D1, D2, A1 and A2 back to the
; caller, and also A0 if bit 8 is 0. D0 is the result, and the condition codes come from D0.W.
;
; The dispatcher ends with an RTS and not with an RTE. It discards the status register of the
; exception. Thus a trap does not keep the condition codes of the caller.
;
; TRAP ADDRESSES. SetTrapAddress and GetTrapAddress write and read the 2 tables. Bit 9 of their trap
; word selects the type of the call. If it is 1, bit 10 selects the table. If it is 0, the 2 tables
; have one sequence of numbers, up to $1FF, and FindTableEntry finds the table from the number. That
; type of the call cannot get to the Toolbox traps above $1FF.
;
; THE CACHE. A 68020 keeps instructions in a cache, and new code in memory can thus stay without
; effect. JCacheFlush is the name of entry $BD of OSTable. On the 68000 its routine, VCACHEFLUSH, is
; only an RTS.
;
; FAULTS. BadTrap has a fault.

;---------------------------------------------------------------------------------------------------
; EMT1010                                                                                   $004DB6
;
; The A-trap dispatcher for the 68000. Each trap is an instruction $Axxx. It makes an exception, and
; the vector at $0028 has the address of this routine. Bit 11 of the instruction is 1 for a trap of
; the Toolbox and 0 for one of the Operating System.
; For the Toolbox, the routine changes no register. Bits 0 to 9 select one of 1,024 entries of
; ToolTable. The trap routine starts as after a JSR. If bit 10 (auto-pop) is 1, the dispatcher
; removes the return address of the trap: the trap routine returns to the caller of the code that
; has the trap. For the Operating System, bits 0 to 7 select one of 256 entries of OSTable. The
; dispatcher saves D1, D2, A1, A2, and also A0 if bit 8 is 0. The trap routine gets the instruction
; in D1.W. At the end the condition codes show D0.W. The status register of the exception does not
; come back. Thus the trap routine starts with the interrupt mask of the caller.
;
; Map:   EMT1010 and DISPATCHER
; In:    (SP).W   the SR
;        2(SP).L  the address of the trap instruction
; Out:   to the trap routine: D1.W = the instruction, only for the Operating System
;        after an OS trap: the condition codes for D0.W
; Uses:  only what the trap routine changes, but not D1, D2, A1 and A2 after an OS trap, and not A0
;        if bit 8 is 0
; Apple: OS/TrapDispatcher/DispatchPatch.a:155-242. The code there also has the traps from $AC00 on.
;        OS/TrapDispatcher/Dispatch.a:132-201 has the rules
;---------------------------------------------------------------------------------------------------
EMT1010:
DISPATCHER:
        MOVE.W    D3,-(SP)
        MOVE.L    A2,-(SP)
        MOVEA.L   8(SP),A2                      ; the address of the trap
        MOVE.W    (A2)+,D3                      ; the instruction. A2 = the address after it
        CMPI.W    #$A800,D3
        BCS.S     OSTrap68000                   ; an OS trap
ToolTrap68000:
        ; A Toolbox trap. $A800 to $ABFF, 4 times, is $A000 to $AFFC in 16 bits. With the auto-pop
        ; bit it is $B000 or more. Without it, D3 is negative after the SUBI: ToolTable + $1000 + D3
        ; is the entry.
        ADD.W     D3,D3
        ADD.W     D3,D3
        SUBI.W    #$B000,D3
        BCC.S     EMT1010.AutoPop               ; auto-pop
        MOVE.L    A2,8(SP)                      ; the return address for the trap routine
        MOVEA.W   D3,A2
        MOVE.W    4(SP),D3                      ; the saved D3
        MOVE.L    ToolTable+$1000(A2),4(SP)     ; its address goes over the saved D3 and the SR
        MOVEA.L   (SP)+,A2
        RTS                                     ; this RTS is the jump to the trap routine
EMT1010.AutoPop:
        MOVEA.W   D3,A2
        MOVE.L    ToolTable(A2),8(SP)           ; it replaces the return address of the trap
        MOVEA.L   (SP)+,A2
        MOVE.W    (SP),D3
        ADDQ.W    #4,SP                         ; D3 and the SR
        RTS                                     ; the jump

;---------------------------------------------------------------------------------------------------
; Dispatcher68010                                                                           $004DF4
;
; The A-trap dispatcher for the 68010, whose exception has one word more: the format, after the
; address. The routine puts D3 over the SR. Thus the stack is the same as in EMT1010, and it can
; continue there. The format word is in the position of the low word of the return address.
;
; Name:  ours. MacPlusAndSEATrap68010 (DispatchPatch.a:244) has the same code
; In:    (SP).W   the SR
;        2(SP).L  the address of the trap instruction
;        6(SP).W  the format word
; Out:   as EMT1010
; Uses:  only what the trap routine changes, but not D1, D2, A1 and A2 after an OS trap, and not A0
;        if bit 8 is 0
;---------------------------------------------------------------------------------------------------
Dispatcher68010:
        MOVE.W    D3,(SP)
        MOVE.L    A2,-(SP)
        MOVEA.L   6(SP),A2                      ; the address of the trap
        MOVE.W    (A2)+,D3
        CMPI.W    #$A800,D3
        BCC.S     ToolTrap68000
OSTrap68000:
        ; An OS trap, for the 68000 and the 68010. A2 is the address after the instruction, D3 the
        ; instruction.
        MOVE.L    A2,8(SP)                      ; the return address
        MOVE.L    D2,-(SP)
        MOVE.L    D1,-(SP)
        MOVE.L    A1,-(SP)
        MOVE.W    D3,D1                         ; the instruction, for the trap routine
        ANDI.W    #$100,D3
        BNE.S     Dispatcher68010.A0NotSaved    ; bit 8 = 1: the trap gives a result in A0
        MOVE.L    A0,-(SP)
        MOVE.B    D1,D3                         ; the high byte of D3 is 0: the number of the trap
        ADD.W     D3,D3
        ADD.W     D3,D3
        MOVEA.W   D3,A2
        MOVE.W    $14(SP),D3                    ; the saved D3
        MOVEA.L   OSTable(A2),A2
        JSR       (A2)
        MOVEA.L   (SP)+,A0
        MOVEA.L   (SP)+,A1
        MOVEM.L   (SP)+,D1-D2/A2
        TST.W     D0                            ; the condition codes for the result
        ADDQ.W    #4,SP                         ; the saved D3 and the word after it
        RTS
        ; The same without A0. The high byte of D3 is 1 here, thus D3 * 4 already includes $400, the
        ; address of OSTable.
Dispatcher68010.A0NotSaved:
        MOVE.B    D1,D3
        ADD.W     D3,D3
        ADD.W     D3,D3
        MOVEA.W   D3,A2
        MOVE.W    $10(SP),D3                    ; the saved D3
        MOVEA.L   (A2),A2
        JSR       (A2)
        MOVEA.L   (SP)+,A1
        MOVEM.L   (SP)+,D1-D2/A2
        TST.W     D0
        ADDQ.W    #4,SP
        RTS
        DC.W      $0000                         ; fills to a multiple of 16 from the start of the module

;---------------------------------------------------------------------------------------------------
; ATrap68020                                                                                $004E56
;
; The A-trap dispatcher for the 68020 and later processors, with their address modes. The Portable
; has a 68000 and never uses it: InitDispatcher installs it only if CPUFlag is 2 or more. Apple's
; source has all 3 dispatchers for each machine whose processor is older than the 68020, and selects
; one at the start. The rules are those of EMT1010.
;
; Name:  Apple, Dispatch.a:261
; In:    (SP).W   the SR
;        2(SP).L  the address of the trap instruction
;        6(SP).W  the format word
; Out:   as EMT1010
; Uses:  only what the trap routine changes, but not D1, D2, A1 and A2 after an OS trap, and not A0
;        if bit 8 is 0
; Apple: OS/TrapDispatcher/Dispatch.a:195-201, 261-322
;---------------------------------------------------------------------------------------------------
ATrap68020:
        MOVE.L    A2,-(SP)
        MOVE.L    D2,-(SP)
        MOVEA.L   $A(SP),A2                     ; the address of the trap
        MOVE.W    (A2)+,D2
        CMPI.W    #$A800,D2
        BCS.S     ATrap68020.OsTrap
        SUBI.W    #$AC00,D2
        BCC.S     ATrap68020.AutoPop            ; auto-pop
        MOVE.L    ($1E00.W,ZA0,D2.W*4),8(SP)    ; ToolTable + $1000: D2 is negative
        MOVE.L    A2,$C(SP)                     ; the return address
        MOVE.L    (SP)+,D2
        MOVEA.L   (SP)+,A2
        RTS
        DC.W      $0000,$0000,$0000,$0000       ; fills to a multiple of 16 from the start of the module
ATrap68020.AutoPop:
        MOVE.L    ($E00.W,ZA0,D2.W*4),8(SP)     ; ToolTable
        MOVE.L    (SP)+,D2
        MOVEA.L   (SP)+,A2
        RTD       #4                            ; the jump, and the return address of the trap goes away
ATrap68020.OsTrap:
        MOVE.L    D1,-(SP)
        MOVE.L    A1,-(SP)
        MOVE.W    D2,D1                         ; the instruction, for the trap routine
        MOVE.L    A2,$14(SP)                    ; the return address
        ANDI.W    #$100,D2
        BNE.S     ATrap68020.A0NotSaved         ; bit 8 = 1: the trap gives a result in A0
        MOVE.B    D1,D2
        MOVE.L    A0,-(SP)
        JSR       ([$400.W,ZA0,D2.W*4])         ; through OSTable
        MOVEA.L   (SP)+,A0
        MOVEA.L   (SP)+,A1
        MOVE.L    (SP)+,D1
        MOVE.L    (SP)+,D2
        MOVEA.L   (SP)+,A2
        TST.W     D0
        ADDQ.W    #4,SP
        RTS
        DC.W      $0000,$0000,$0000             ; fills to a multiple of 16 from the start of the module
ATrap68020.A0NotSaved:
        MOVE.B    D1,D2                         ; D2 = $100 + the number, thus D2 * 4 includes the address of OSTable
        JSR       ([ZA0,D2.W*4])
        MOVEA.L   (SP)+,A1
        MOVE.L    (SP)+,D1
        MOVE.L    (SP)+,D2
        MOVEA.L   (SP)+,A2
        TST.W     D0
        ADDQ.W    #4,SP
        RTS

;---------------------------------------------------------------------------------------------------
; FindTableEntry                                                                            $004EDA
;
; Finds the entry of a trap in the two tables, for GetTrapAddress and SetTrapAddress. Bit 9 of the
; trap word is 1 for the new numbers. Then bit 10 selects the table: 1 = Toolbox, 0 = Operating
; System. If bit 9 is 0, the number is one of the old list with 512 traps: $00 to $4F, $54 and $57
; are of the Operating System, and the others are of the Toolbox. The routine ends in CACHEFLUSH.
;
; Name:  Apple, Dispatch.a:342
; In:    D0.W  the number of the trap
;        D1.W  the trap word of _GetTrapAddress or _SetTrapAddress
; Out:   A1.L  the address of the entry
; Uses:  D0, D1, A1
; Apple: OS/TrapDispatcher/Dispatch.a:342-364
;---------------------------------------------------------------------------------------------------
FindTableEntry:
        LSL.W     #6,D1                         ; bit 10 goes to the carry, bit 9 to the sign
        BPL.S     FindTableEntry.oldTrap        ; an old number
        BCC.S     FindTableEntry.osTrap         ; a new number, Operating System
FindTableEntry.toolTrap:
        ANDI.W    #numTrapMask,D0
        LEA       ToolTable,A1
FindTableEntry.done:
        ADD.W     D0,D0
        ADD.W     D0,D0
        ADDA.W    D0,A1
        BRA.S     CACHEFLUSH
FindTableEntry.oldTrap:
        ANDI.W    #$1FF,D0
        MOVEQ     #-$57,D1                      ; D1 = the number - $57
        ADD.W     D0,D1
        BGT.S     FindTableEntry.toolTrap       ; $58 to $1FF
        BEQ.S     FindTableEntry.osTrap         ; $57
        ADDQ.W    #8,D1                         ; the number - $4F
        BLE.S     FindTableEntry.osTrap         ; $00 to $4F
        SUBQ.W    #5,D1                         ; the number - $54
        BNE.S     FindTableEntry.toolTrap       ; $50 to $53, $55 and $56
FindTableEntry.osTrap:
        ANDI.W    #$FF,D0
        LEA       OSTable,A1
        BRA.S     FindTableEntry.done

;---------------------------------------------------------------------------------------------------
; GetTrapAddress                                                                            $004F0E
;
; The trap _GetTrapAddress ($A046). It gives the address of a trap routine. For a trap without a
; routine, this is the address of BadTrap.
;
; In:    D0.W  the number of the trap
;        D1.W  the trap word: bits 9 and 10 as in FindTableEntry
; Out:   A0.L  the address of its routine
;        D0.L  0
; Uses:  D0, D1, A0, A1
; Apple: OS/TrapDispatcher/Dispatch.a:400-405
;---------------------------------------------------------------------------------------------------
GetTrapAddress:
        BSR.S     FindTableEntry
        MOVEA.L   (A1),A0
        MOVEQ     #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; SetTrapAddress                                                                            $004F16
;
; The trap _SetTrapAddress ($A047). It puts a new address into the table of the traps. All calls of
; the trap go to the new routine after this.
;
; In:    D0.W  the number of the trap
;        D1.W  the trap word: bits 9 and 10 as in FindTableEntry
;        A0.L  the address of the new routine
; Out:   D0.L  0
; Uses:  D0, D1, A1
; Apple: OS/TrapDispatcher/Dispatch.a:454-461. There, the cache is cleared after the change
;---------------------------------------------------------------------------------------------------
SetTrapAddress:
        BSR.S     FindTableEntry
        MOVE.L    A0,(A1)
        MOVEQ     #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; CACHEFLUSH                                                                                $004F1E
;
; Clears the instruction cache of the processor, through JCacheFlush. _Read, the Segment Loader and
; the routines for trap addresses call it before any change of the memory. On the 68000 it does
; nothing.
;
; Out:   none
; Uses:  D1 on a 68020, and nothing on a 68000 (VCACHEFLUSH)
; Apple: OS/TrapDispatcher/Dispatch.a:479-481
;---------------------------------------------------------------------------------------------------
CACHEFLUSH:
        MOVE.L    JCacheFlush,-(SP)             ; a jump that does not change a register
        RTS

;---------------------------------------------------------------------------------------------------
; vCacheFlush68020                                                                          $004F24
;
; Clears the instruction cache of a 68020. InitDispatcher puts its address into JCacheFlush if
; CPUFlag is 2 or more, thus not in the Portable. It continues in VCACHEFLUSH.
;
; Name:  Apple, DispatchPatch.a:551
; Out:   none
; Uses:  D1
; Apple: OS/TrapDispatcher/Dispatch.a:483-489
;---------------------------------------------------------------------------------------------------
vCacheFlush68020:
        MOVEC     CACR,D1
        BSET      #3,D1                         ; the bit that clears the instruction cache
        MOVEC     D1,CACR

;---------------------------------------------------------------------------------------------------
; VCACHEFLUSH                                                                               $004F30
;
; The routine in JCacheFlush for the 68000 and the 68010, which have no cache. It is also the trap
; $A0BD.
;
; Out:   none
; Uses:  none
;---------------------------------------------------------------------------------------------------
VCACHEFLUSH:
        RTS

;---------------------------------------------------------------------------------------------------
; LotusTrapCode                                                                             $004F32
;
; This code never runs. Apple's source tells why it is here: Lotus reads the instructions of the ROM
; to find the trap dispatcher, probably to go around a debugger. It looks for the MOVE to $0028 and
; the LEA before it. Apple keeps a copy of the older code for this, before the real one.
;
; Name:  ours
; Uses:  D0-D2, A0-A4. The code goes on in InitDispatcher
; Apple: OS/TrapDispatcher/Dispatch.a:522-536
;---------------------------------------------------------------------------------------------------
LotusTrapCode:
        LEA       EMT1010(PC),A0
        BEQ.S     LotusTrapCode.kludge          ; a 68000
        LEA       ATrap68020(PC),A0
LotusTrapCode.kludge:
        MOVE.L    A0,$0028                      ; the vector for $Axxx instructions

;---------------------------------------------------------------------------------------------------
; InitDispatcher                                                                            $004F40
;
; Fills ToolTable and OSTable, and installs the trap dispatcher for the processor. The ROM has the
; addresses in a compressed list, 1,024 traps of the Toolbox and then those of the Operating System.
; An entry has the distance from the last routine before it:
;   $80               no routine: BadTrap
;   $81 to $FE        bits 0 to 6 * 2: forward
;   $FF and a long    the address from the start of the ROM
;   $0001 to $7FFF    * 2, as a number with a sign: forward or back
;   $0000             the end of the list
;
; In:    ROMBase, CPUFlag
; Out:   the two tables, the vector at $0028, and for a 68020 also JCacheFlush and JBlockMove
; Uses:  D0-D2, A0-A4
; Apple: OS/TrapDispatcher/Dispatch.a:507-521, 538-696 (later, with one dispatcher for all)
;---------------------------------------------------------------------------------------------------
InitDispatcher:
        LEA       BadTrap(PC),A4
        MOVEA.L   ROMBase,A3
        MOVEA.L   A3,A2                         ; the first distance is from the start of the ROM
        LEA       ToolTable,A1
        MOVEA.L   A3,A0
        ADDA.L    DispTableOff(A0),A0           ; A0 = the list
        MOVEQ     #$7F,D2                       ; the mask for bits 0 to 6
        MOVE.W    #$3FF,D0                      ; 1,024 entries for the Toolbox
InitDispatcher.TablesLoop:
        MOVE.B    (A0)+,D1
        BMI.S     InitDispatcher.notSignedWord  ; one byte, or $FF
        LSL.W     #8,D1
        MOVE.B    (A0)+,D1
InitDispatcher.DoubleOffset:
        ADD.W     D1,D1                         ; * 2
        BEQ.S     InitDispatcher.TablesDone     ; the end
        ADDA.W    D1,A2
InitDispatcher.WriteEntry:
        MOVE.L    A2,(A1)+
InitDispatcher.nextEntry:
        DBF       D0,InitDispatcher.TablesLoop
        ; The Toolbox is done. D0 is -1 here, thus the DBF does not stop the loop again: the list
        ; has its end.
        LEA       OSTable,A1
        BRA.S     InitDispatcher.TablesLoop
InitDispatcher.notSignedWord:
        AND.W     D2,D1
        BEQ.S     InitDispatcher.unused         ; $80
        CMP.W     D2,D1
        BNE.S     InitDispatcher.DoubleOffset
        MOVE.B    (A0)+,(A1)+                   ; $FF: a long, which can be at an odd address
        MOVE.B    (A0)+,(A1)+
        MOVE.B    (A0)+,(A1)+
        MOVE.B    (A0)+,(A1)+
        MOVEA.L   -(A1),A2                      ; take it back out of the table
        ADDA.L    A3,A2
        BRA.S     InitDispatcher.WriteEntry
InitDispatcher.unused:
        MOVE.L    A4,(A1)+
        BRA.S     InitDispatcher.nextEntry
InitDispatcher.TablesDone:
        CMPI.B    #1,CPUFlag                    ; the LEA does not change the condition codes
        LEA       EMT1010(PC),A0
        BCS.S     InitDispatcher.setVector      ; 0: a 68000
        LEA       Dispatcher68010(PC),A0
        BEQ.S     InitDispatcher.setVector      ; 1: a 68010
        LEA       ATrap68020(PC),A0
        LEA       vCacheFlush68020(PC),A1
        MOVE.L    A1,JCacheFlush
        LEA       BLOCKMOVE68020(PC),A1
        MOVE.L    A1,JBlockMove
InitDispatcher.setVector:
        MOVE.L    A0,$0028                      ; the vector for $Axxx instructions
        RTS

;---------------------------------------------------------------------------------------------------
; BadTrap                                                                                   $004FBA
;
; The routine of each trap that this ROM does not have: system error 12.
;
; Out:   does not return, if no debugger repairs the error. If bit 7 of MacJmp is 1 at the trap, SP
;        is 4 bytes lower after it
; Uses:  none. A debugger that continues gets the registers back at $00385C
;---------------------------------------------------------------------------------------------------
BadTrap:
        MOVEM.L   D0-SP,SEVarBase               ; all registers, for the error handler
        MOVEQ     #dsCoreErr,D0
        JMP       SYSERR1(PC)
