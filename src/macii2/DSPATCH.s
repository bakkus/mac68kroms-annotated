; DSPATCH.s
; A-trap dispatcher, trap addresses, cache flush (OS/TrapDispatcher/Dispatch.a)
; $0064BA-$006600
;
; The processor has no instructions that start with $A. Such a word, a trap word, causes an
; exception, and the exception comes here through the vector Line1010. The dispatcher finds the
; routine for the trap in a table in RAM and calls it. Programs and the ROM use traps to call the
; system. A patch changes an address in the table. The entry of a trap without a routine has the
; address of BadTrap in InitDispatcher.s, which gives system error 12.
;
; 3 DISPATCHERS. InitDispatcher makes the 2 tables from DSPTABLE.s. It also selects a dispatcher by
; CPUFlag, the type of the processor: EMT1010 for a 68000, ATRAP68010 for a 68010, and ATrap68020
; for all others. This machine has a 68020 and uses ATrap68020. The 3 dispatchers use the same code
; for the OS traps, DspatchOS.
;
; THE TRAP WORD. Bit 11 selects one of 2 types.
;
;     Toolbox    1010 1ann nnnn nnnn    n = the number, for the 1,024 entries of ToolTable at $0E00
;                                       a = auto-pop, the dispatcher removes one return address
;     OS         1010 0ffc nnnn nnnn    n = the number, for the 256 entries of OSTable at $0400
;                                       f = 2 flags for the routine
;                                       c = 1: A0 is a result
;
; Bit 9 is thus a part of the number of a Toolbox trap. The calls of Color QuickDraw have numbers
; above $1FF, for example $AA00.
;
; The dispatcher does not use the 2 flags. For the Device Manager, bit 10 is asynchronous and bit 9
; is immediate. For the Memory Manager, bit 10 is the system heap and bit 9 is clear the block.
;
; THE FRAME. The exception puts 4 words on the stack: the status register, the address of the trap
; word (2 words) and the format word. A 68000 does not have the last one. ATrap68020 moves the
; address up, into the format word. The 4 free bytes below it hold the address of a Toolbox routine,
; and an RTS then jumps to that routine. The dispatcher uses no RTE, and it discards the status
; register. Thus a trap does not keep the condition codes of the caller.
;
; TOOLBOX TRAPS. The routine gets all registers and the stack as the caller had them, and returns
; directly to the program. The dispatcher saves no registers for the caller. Auto-pop is for a
; program that calls the trap word with a JSR: the routine then returns to the caller of the JSR.
;
; OS TRAPS. The routine gets the trap word in D1. The dispatcher gives D1, D2, A1 and A2 back to the
; caller, and also A0 if bit 8 is 0. D0 is the result, and the condition codes come from D0.W. The
; routine must save D3-D7 and A3-A6.
;
; THE CACHE. The 68020 keeps instructions in a cache. If a program writes new code to an address in
; the cache, the processor can continue to use the instructions from before. VCACHEFLUSH, the trap
; $A0BD, clears the full cache. The ROM does not use the trap word. JCacheFlush is the name of entry
; $BD of OSTable, and the ROM calls the routine through this entry. The callers are _SetTrapAddress,
; _GetTrapAddress, _Read, _BlockMove and 2 routines of the Segment Loader.
;
; TRAP ADDRESSES. SETTRAPADDRESS and GETTRAPADDRESS write and read the 2 tables. Bit 9 of the trap
; word selects the type of the call. If it is 1, bit 10 selects the table. If it is 0, the 2 tables
; have one sequence of numbers, up to $1FF, and OldTrapTable finds the table from the number. That
; type of the call cannot get to the Toolbox traps above $1FF.

;---------------------------------------------------------------------------------------------------
; ATrap68020                                                                                $0064BA
;
; The trap dispatcher of the Mac II, for a 68020. The processor comes here for each instruction
; $Axxx. The routine gets the trap number from that instruction, and calls the handler from a table
; in RAM. ToolTable is for the Toolbox, and OSTable is for the OS. Programs can change these tables
; to patch a trap.
;
;   Trap word: 1010 1ann nnnn nnnn = Toolbox, a = 1: auto-pop. 10 bits of number
;              1010 0ffc nnnn nnnn = OS, c = 1: A0 is a result. f = flags for the handler
;
; In:    (SP).W   the status register
;        2(SP).L  the address of the trap word
;        6(SP).W  the format word of the exception frame
; Out:   Toolbox: all registers and the stack as the handler returns them
;        OS: D0 from the handler, and A0 if bit 8 of the trap word is 1. The condition codes are
;            those of D0.W
; Uses:  none, and what the handler of the trap changes
; Name:  Apple calls it ATrap68020 in 1994
; Map:   ATRAP68020 and DSPATCH
; Apple: OS/TrapDispatcher/Dispatch.a:134-323 (the rules, and a later form of the code)
;---------------------------------------------------------------------------------------------------
ATrap68020:
DSPATCH:
        MOVE.L    2(SP),4(SP)                   ; the address goes over the format word. This leaves 4 free bytes below it
        MOVEM.L   D1-D2/A2,-(SP)
        MOVEA.L   $10(SP),A2                    ; the address of the trap word
        MOVE.W    (A2)+,D2
        MOVE.L    A2,$10(SP)                    ; return to the instruction after it
        MOVE.W    D2,D1                         ; an OS handler finds its flags in D1
        ANDI.W    #$3FF,D2
        CMPI.W    #$A800,D1                     ; bit 11: Toolbox or OS?
        BCS.S     DspatchOS                     ; OS
        MOVE.L    (ToolTable.W,ZA0,D2.W*4),$C(SP) ; the handler goes into the 4 free bytes
        CMPI.W    #$AC00,D1                     ; bit 10: auto-pop?
        MOVEM.L   (SP)+,D1-D2/A2                ; MOVEM does not change the condition codes
        BCC.S     ATrap68020.autoPop
        RTS                                     ; to the handler
        ; Auto-pop: the caller did a JSR to the trap word. Remove the address after the trap word.
        ; The handler then returns to the caller of the JSR.
ATrap68020.autoPop:
        MOVE.L    (SP)+,(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; ATRAP68010                                                                                $0064F2
;
; The trap dispatcher for a 68010. Its exception frame also has a format word. InitDispatcher
; selects it only if CPUFlag is 1.
;
; In:    as ATrap68020
; Out:   as EMT1010
; Uses:  none, and what the handler of the trap changes
; Map:   ATRAP68010
;---------------------------------------------------------------------------------------------------
ATRAP68010:
        MOVE.L    2(SP),4(SP)                   ; put the address in the position of the format word
        BRA.S     EMT1010Save

;---------------------------------------------------------------------------------------------------
; EMT1010                                                                                   $0064FA
;
; The trap dispatcher for a 68000, whose exception frame has no format word. InitDispatcher selects
; it only if CPUFlag is 0. For the 68020 of the Mac II, it selects ATrap68020. The part DspatchOS,
; for the traps of the OS, is common to the three dispatchers.
;
; In:    (SP).W   the status register
;        2(SP).L  the address of the trap word
; Out:   as ATrap68020
; Uses:  none, and what the handler of the trap changes
; Apple: OS/TrapDispatcher/Dispatch.a:132-201 (the rules. The code there is different)
;---------------------------------------------------------------------------------------------------
EMT1010:
        SUBQ.L    #2,SP                         ; 4 bytes free below the return address: space for an address
EMT1010Save:
        MOVEM.L   D1-D2/A2,-(SP)
EMT1010Fetch:
        MOVEA.L   16(SP),A2                     ; the address of the trap word
        MOVE.W    (A2)+,D2
        MOVE.L    A2,16(SP)                     ; return to the instruction after it
        MOVE.W    D2,D1                         ; an OS handler finds its flags in D1
        ANDI.W    #$3FF,D2
        CMPI.W    #$A800,D1                     ; bit 11: Toolbox or OS?
        BCS.S     DspatchOS                     ; OS
        MOVE.L    (ToolTable.W,ZA0,D2.W*4),$C(SP)
        CMPI.W    #$AC00,D1                     ; bit 10: auto-pop?
        MOVEM.L   (SP)+,D1-D2/A2                ; MOVEM does not change the condition codes
        BCC.S     EMT1010.autoPop
        RTS
EMT1010.autoPop:
        MOVE.L    (SP)+,(SP)                    ; auto-pop: remove one return address, as in ATrap68020
        RTS
DspatchOS:
        ; A trap of the OS. D2 = the low 10 bits of the trap word, and only the low 8 are the
        ; number.
        BCLR      #9,D2
        BCLR      #8,D2                         ; bit 8: is A0 a result?
        BNE.S     EMT1010.keepA0                ; yes
        MOVEA.L   (OSTable.W,ZA0,D2.W*4),A2
        MOVEM.L   A0-A1,-(SP)
        JSR       (A2)                          ; D0, A0, A1 as the caller has them, D1.W = the trap word
        MOVEM.L   (SP)+,A0-A1
        MOVEM.L   (SP)+,D1-D2/A2
        ADDQ.W    #4,SP                         ; remove the 4 free bytes
        TST.W     D0                            ; condition codes for the caller, for example BNE after an error
        RTS
EMT1010.keepA0:
        MOVEA.L   (OSTable.W,ZA0,D2.W*4),A2
        MOVE.L    A1,-(SP)
        JSR       (A2)
        MOVEA.L   (SP)+,A1
        MOVEM.L   (SP)+,D1-D2/A2
        ADDQ.W    #4,SP                         ; remove the 4 free bytes
        TST.W     D0                            ; condition codes for the caller, for example BNE after an error
        RTS

;---------------------------------------------------------------------------------------------------
; SETTRAPADDRESS                                                                            $006568
;
; _SetTrapAddress: puts a new handler into a trap table. It has 2 types. The old type knows only the
; trap number and must find the table from it. In the new type (NSetTrapAddress) the trap word has
; bits that tell the table. The routine also clears the instruction cache, because the program can
; have new code at the address of the handler.
;
; In:    A0.L  the address of the new handler
;        D0.W  the trap number
;        D1.W  the trap word: bit 9 = new type, bit 10 = Toolbox
; Out:   D0.L  noErr
; Uses:  D0, A1
; Apple: OS/TrapDispatcher/Dispatch.a:408-461 (new code)
;---------------------------------------------------------------------------------------------------
SETTRAPADDRESS:
        MOVE.L    D1,-(SP)
        JSR       ([JCacheFlush.W,ZA0,ZA0.W])   ; clear the cache. This changes D1
        MOVE.L    (SP)+,D1
SetTrapAddress:
        ; This entry does the work without the cache.
        BTST      #9,D1
        BEQ.S     SETTRAPADDRESS.oldType        ; old type
        ANDI.W    #$3FF,D0
        LEA       ToolTable,A1
        BTST      #toolDisp,D1
        BNE.S     SETTRAPADDRESS.store          ; Toolbox
        ANDI.W    #$FF,D0                       ; the OS has only 256 traps
        LEA       OSTable,A1
SETTRAPADDRESS.store:
        LSL.W     #2,D0
        MOVE.L    A0,0(A1,D0.W)
        MOVEQ     #noErr,D0
        RTS
SETTRAPADDRESS.oldType:
        BSR.S     OldTrapTable
        BRA.S     SETTRAPADDRESS.store

;---------------------------------------------------------------------------------------------------
; OldTrapTable                                                                              $00659C
;
; Finds the table for a trap number of the old type. In the first Macintosh, the Toolbox and the OS
; had one table together. Numbers $00 to $4F, $54 (_UprString) and $57 (_SetApplBase) are OS traps,
; and all others are Toolbox traps.
;
; In:    D0.W  the trap number
; Out:   D0.W  the number, only its low 9 bits
;        A1    OSTable or ToolTable
; Uses:  D0, A1
; Name:  ours
; Apple: OS/TrapDispatcher/Dispatch.a:167-175 gives the rule, and lines 353-363 have it in different
;        code
;---------------------------------------------------------------------------------------------------
OldTrapTable:
        ANDI.W    #$1FF,D0
        LEA       ToolTable,A1
        CMPI.W    #$57,D0
        BHI.S     OldTrapTable.done             ; $58 and higher: Toolbox
        BEQ.S     OldTrapTable.osTrap           ; $57: OS
        CMPI.W    #$4F,D0
        BLS.S     OldTrapTable.osTrap           ; $00 to $4F: OS
        CMPI.W    #$54,D0
        BNE.S     OldTrapTable.done             ; $50 to $53, $55, $56: Toolbox
OldTrapTable.osTrap:
        LEA       OSTable,A1
OldTrapTable.done:
        RTS
GetOldTrap:
        ; This is a part of GetTrapAddress, for the old type.
        BSR.S     OldTrapTable
        BRA.S     GetTrapEntry

;---------------------------------------------------------------------------------------------------
; GETTRAPADDRESS                                                                            $0065C2
;
; _GetTrapAddress: gives the address of a trap handler. It has the same 2 types as SETTRAPADDRESS,
; and also clears the instruction cache.
;
; In:    D0.W  the trap number
;        D1.W  the trap word: bit 9 = new type, bit 10 = Toolbox
; Out:   A0.L  the address of the handler. The trap word has bit 8 set, thus the dispatcher keeps
;              the new A0
;        D0.L  noErr
; Uses:  D0, A0, A1
; Apple: OS/TrapDispatcher/Dispatch.a:369-405 (new code)
;---------------------------------------------------------------------------------------------------
GETTRAPADDRESS:
        MOVE.L    D1,-(SP)
        JSR       ([JCacheFlush.W,ZA0,ZA0.W])   ; clear the cache. This changes D1
        MOVE.L    (SP)+,D1
GetTrapAddress:
        ; This entry does the work without the cache.
        BTST      #9,D1
        BEQ.S     GetOldTrap                    ; old type
        ANDI.W    #$3FF,D0
        LEA       ToolTable,A1
        BTST      #toolDisp,D1
        BNE.S     GetTrapEntry                  ; Toolbox
        ANDI.W    #$FF,D0                       ; the OS has only 256 traps
        LEA       OSTable,A1
GetTrapEntry:
        LSL.W     #2,D0
        MOVEA.L   0(A1,D0.W),A0
        MOVEQ     #noErr,D0
        RTS

;---------------------------------------------------------------------------------------------------
; VCACHEFLUSH                                                                               $0065F2
;
; Clears the instruction cache of the 68020. A program that changes code in memory must do this. If
; not, the cache can give the instructions from before the change. JCacheFlush has the address of
; this routine.
; The routine is also the trap $A0BD. JCacheFlush is the entry of this trap in OSTable.
;
; In:    none
; Out:   none
; Uses:  D1
; Apple: OS/TrapDispatcher/Dispatch.a:463-477 (the description)
;---------------------------------------------------------------------------------------------------
VCACHEFLUSH:
        MOVEC     CACR,D1
        BSET      #3,D1                         ; bit 3 = clear all entries. The other bits stay
        MOVEC     D1,CACR
        RTS
