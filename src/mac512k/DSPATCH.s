; DSPATCH.s
; A-line trap dispatcher, GetTrapAddress and SetTrapAddress
; $001018-$0010C4
;
; A word whose top nibble is $A is not an instruction. The 68000 takes the line-1010
; exception and comes here. The dispatcher reads that trap word, finds a handler in the
; one table at mnStackSize, and calls it.
;
; mnStackSize is $0400. In this ROM that is the dispatch table, 512 signed words. Later
; ROMs use $0400 for a different global, the application stack size, and keep separate
; OS and Toolbox tables.
;
; THE TRAP WORD.
;
;     bit 11     0 = OS, 1 = Toolbox. The test is a compare with $A800.
;     bit 10     Toolbox only: auto-pop. The test is a compare with $AC00. The handler
;                returns to the caller of the JSR that reached the trap word.
;     bit 8      OS only: A0 is a result. The dispatcher does not save A0, and it clears
;                the bit before the table index. $A0nn and $A1nn are therefore one slot.
;
; The index is the low 9 bits, so $A0xx and $A8xx share a slot. Bits 9 and 10 of an OS
; trap are not part of the index. They stay in D1 for the handler. Toolbox numbers use
; bit 8 as part of the index, not as the A0 flag.
;
; A TABLE WORD. Bit 15 set means the handler is RAMBase plus the low 15 bits times 2.
; Bit 15 clear means ROMBase plus that distance. The handler is within 64K of the base.
; Adding the word to itself shifts bit 15 into the carry, which selects the base.
;
; The dispatcher returns with RTS, not RTE. The two bytes it allocates, together with the
; exception status word, are the long that a Toolbox call uses for the handler address.
; The OS path throws those four bytes away. A trap does not keep the caller's condition
; codes. An OS trap sets them from D0.W.
;
; Doc:   Inside Macintosh Vol II, the Trap Dispatcher
; Apple: OS/TrapDispatcher/Dispatch.a. The later source has two tables and a 68010 and
;        68020 entry. This routine is the 68000 path only

;---------------------------------------------------------------------------------------------------
; EMT1010_TrapDispatch                                                                      $001018
;
; The line-1010 handler. Toolbox traps get every register the caller had, and they return
; straight to the program. OS traps are called with D1.W equal to the trap word. The
; dispatcher restores D1, D2, A1 and A2, and also A0 when bit 8 was clear, then tests D0.W.
;
; In:    (SP).W   the exception status register
;        2(SP).L  the address of the trap word
; Out:   Toolbox: whatever the handler leaves
;        OS: D0 from the handler, and A0 from the handler if bit 8 was set. The condition
;            codes are those of D0.W
; Uses:  none that it does not restore, besides what the handler changes
; Doc:   Inside Macintosh Vol II, the Trap Dispatcher
;---------------------------------------------------------------------------------------------------
EMT1010_TrapDispatch:
        SUBQ.L    #2,SP                         ; with the status word, four bytes for an address
        MOVEM.L   D1-D2/A2,-(SP)
        MOVEA.L   $10(SP),A2                    ; the saved program counter
        MOVE.W    (A2)+,D2                      ; the trap word, and the PC moves past it
        MOVE.L    A2,$10(SP)
        MOVE.W    D2,D1                         ; an OS handler reads the flags in D1
        CMPI.W    #$A800,D2                     ; bit 11: Toolbox or OS
        BCS.S     TRAP_OS_PATH
        BSR.S     TRAP_RESOLVE_HANDLER
        MOVE.L    D2,$C(SP)                     ; the handler address covers the hole and the status
        CMPI.W    #$AC00,D1                     ; bit 10: auto-pop
        MOVEM.L   (SP)+,D1-D2/A2                ; does not change the condition codes
        BCS.S     TRAP_TBOX_DISPATCH
        MOVE.L    (SP)+,(SP)                    ; drop the address after the trap word
TRAP_TBOX_DISPATCH:
        RTS                                     ; to the handler, with the caller's registers

;---------------------------------------------------------------------------------------------------
; TRAP_RESOLVE_HANDLER                                                                      $001044
;
; Turns the low 9 bits of D2 into an absolute handler address. Does not clear bit 8.
; GetTrapAddress and SetTrapAddress use that form of the index. The OS path clears bit 8
; before it calls this.
;
; In:    D2.W  the trap word
; Out:   D2.L  the handler address
; Uses:  D2, A2
;---------------------------------------------------------------------------------------------------
TRAP_RESOLVE_HANDLER:
        ANDI.W    #$01FF,D2                     ; $A0xx and $A8xx share this index
        EXT.L     D2
        ADD.W     D2,D2                         ; word index
        LEA       mnStackSize,A2                ; the 512-word table at $0400
        MOVE.W    0(A2,D2.W),D2
        ADD.W     D2,D2                         ; bit 15 into the carry, offset = low 15 bits * 2
        BCS.S     TRAP_RESOLVE_RAM
        ADD.L     ROMBase,D2
        RTS
TRAP_RESOLVE_RAM:
        ADD.L     RAMBase,D2
        RTS
TRAP_OS_PATH:
        BCLR.B    #8,D2                         ; bit 8: A0 is a result, and it is not part of the index
        BNE.S     TRAP_OS_NOSAVEREG
        BSR.S     TRAP_RESOLVE_HANDLER
        MOVEA.L   D2,A2
        MOVEM.L   A0-A1,-(SP)
        JSR       (A2)
        MOVEM.L   (SP)+,A0-A1                   ; the handler's A0 is discarded
TRAP_OS_RETURN:
        MOVEM.L   (SP)+,D1-D2/A2
        ADDQ.W    #4,SP                         ; the hole and the exception status
        TST.W     D0
        RTS
TRAP_OS_NOSAVEREG:
        BSR.S     TRAP_RESOLVE_HANDLER
        MOVEA.L   D2,A2
        MOVE.L    A1,-(SP)                      ; A0 comes back from the handler
        JSR       (A2)
        MOVEA.L   (SP)+,A1
        BRA.S     TRAP_OS_RETURN

;---------------------------------------------------------------------------------------------------
; GetTrapAddress                                                                            $00108E
;
; The trap _GetTrapAddress. Returns the handler for the trap word in D0. The index is the
; low 9 bits, including bit 8. Unlike the OS path above, this routine does not clear bit 8.
;
; In:    D0.W  the trap word
; Out:   A0    the handler
;        D0.L  noErr
; Uses:  D0, D2, A0
; Doc:   Inside Macintosh Vol II, the Trap Dispatcher
; Apple: OS/TrapDispatcher/Dispatch.a. The later trap selects OSTable or ToolTable
;---------------------------------------------------------------------------------------------------
GetTrapAddress:
        MOVE.L    A2,-(SP)
        MOVE.W    D0,D2
        BSR.S     TRAP_RESOLVE_HANDLER
        MOVEA.L   D2,A0
        MOVEA.L   (SP)+,A2
        MOVEQ     #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; SetTrapAddress                                                                            $00109C
;
; The trap _SetTrapAddress. Stores a handler into the same table. An address below ROMBase
; is kept as a RAMBase offset with bit 15 set. Any other address is a ROMBase offset with
; bit 15 clear. The low 9 bits of D0 select the slot, and bit 8 is not cleared.
;
; In:    A0    the handler
;        D0.W  the trap word
; Out:   D0.L  noErr
; Uses:  D0, D1, A0
; Doc:   Inside Macintosh Vol II, the Trap Dispatcher
; Apple: OS/TrapDispatcher/Dispatch.a. The later trap selects OSTable or ToolTable
;---------------------------------------------------------------------------------------------------
SetTrapAddress:
        MOVE.L    A0,D1
        CMP.L     ROMBase,D1
        BLT.S     INSTDISP_RamPath
        SUB.L     ROMBase,D1
INSTDISP_Store:
        ROR.W     #1,D1                         ; bit 0, 0 for ROM and 1 for RAM, rotates into bit 15
        ANDI.W    #$01FF,D0
        ADD.W     D0,D0
        LEA       mnStackSize,A0
        MOVE.W    D1,0(A0,D0.W)
        MOVEQ     #0,D0
        RTS
INSTDISP_RamPath:
        SUB.L     RAMBase,D1
        ADDQ.W    #1,D1                         ; so the rotate sets bit 15
        BRA.S     INSTDISP_Store
