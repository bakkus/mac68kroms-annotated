; 002CB6-TrapDispatcher.s
; A-trap dispatcher (OS/TrapDispatcher/Dispatch.a)
; $002CB6-$002DBA
;
; The 68000 has no instructions that start with $A. Such a word, a trap word, causes an exception,
; and the exception comes here. The dispatcher finds the routine for the trap in a table in RAM and
; calls it. Programs and the ROM use traps to call the system. A patch changes an address in the
; table. InitDispatcher in 000666-BootSetup.s makes the 2 tables from 01AA9C-TrapTable.s. It also
; selects the entry for the processor: EMT1010, ATRAP68010 or ATrap68020.
;
; THE TRAP WORD. Bit 11 selects one of 2 types.
;
;     Toolbox    1010 1a-n nnnn nnnn    n = the number, for the 512 entries of ToolTable
;                                       a = auto-pop, the dispatcher removes one return address
;     OS         1010 0ffc nnnn nnnn    n = the number, for the 256 entries of OSTable
;                                       f = 2 flags for the routine
;                                       c = 1: A0 is a result
;
; The dispatcher does not use the 2 flags. For the Device Manager, bit 10 is asynchronous and bit 9
; is immediate. For the Memory Manager, bit 10 is the system heap and bit 9 is clear the block.
;
; TOOLBOX TRAPS. The routine gets all registers and the stack as the caller had them, and returns
; directly to the program. The dispatcher saves no registers for the caller. Auto-pop is for a
; program that calls the trap word with a JSR: the routine then returns to the caller of the JSR.
;
; OS TRAPS. The routine gets the trap word in D1. The dispatcher gives D1, D2, A1 and A2 back to the
; caller, and also A0 if bit 8 is 0. D0 is the result, and the condition codes come from D0.W. The
; routine must save D3-D7 and A3-A6.
;
; The dispatcher ends with an RTS and not with an RTE. It discards the status register of the
; exception. Thus a trap does not keep the condition codes of the caller.
;
; OTHER ROUTINES. SetTrapAddress and GetTrapAddress write and read the 2 tables. The old type of
; these traps has one sequence of numbers for the 2 tables, and OldTrapTable selects the table. The
; last table, FSIODneTbl, is for the Device Manager.

;---------------------------------------------------------------------------------------------------
; ATrap68020                                                                                $002CB6
;
; The trap dispatcher for a 68020 or higher, for example on an expansion card of an
; SE. The processor of the SE and of the Classic is a 68000.
; InitDispatcher selects one of 3 entries for the processor that it finds. This one makes the
; exception frame the same as that of a 68000, clears the instruction cache, and continues in
; EMT1010.
;
; Map:   ATRAP68020 and DSPATCH
; In:    (SP).W   the status register
;        2(SP).L  the address of the trap word
;        6(SP).W  the format word that a 68000 does not have
; Out:   as EMT1010
; Uses:  none, and what the handler of the trap changes
;---------------------------------------------------------------------------------------------------
ATrap68020:
DSPATCH:
        MOVE.L    2(SP),4(SP)                   ; put the address in the position of the format word. The status register is not necessary
        MOVEM.L   D1-D2/A2,-(SP)
        ; Each trap clears the cache. A program or the system can change code in RAM, and the cache
        ; does not know that.
        MOVEC     CACR,D1
        BSET      #3,D1                         ; bit 3 = clear the instruction cache
        MOVEC     D1,CACR
        BRA.S     EMT1010Fetch

;---------------------------------------------------------------------------------------------------
; ATRAP68010                                                                                $002CCE
;
; The trap dispatcher for a 68010. Its exception frame also has a format word.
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
; EMT1010                                                                                   $002CD6
;
; The trap dispatcher. The processor comes here for each instruction $Axxx. The routine gets the
; trap number from that instruction and calls the handler from a table in RAM. ToolTable is for the
; Toolbox, and OSTable is for the OS. Programs can change these tables to patch a trap.
;
;   Trap word: 1010 1abn nnnn nnnn = Toolbox, a = 1: auto-pop. 9 bits of number, with b not used
;              1010 0ffc nnnn nnnn = OS, c = 1: A0 is a result. f = flags for the handler
;
; In:    (SP).W   the status register
;        2(SP).L  the address of the trap word
; Out:   Toolbox: all registers and the stack as the handler returns them
;        OS: D0 from the handler, and A0 if bit 8 of the trap word is 1. The condition codes are
;            those of D0.W
; Uses:  none, and what the handler of the trap changes
; Apple: OS/TrapDispatcher/Dispatch.a:132-201 describes the rules. The code there is different
; Map:   EMT1010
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
        ANDI.W    #$1FF,D2                      ; the trap number
        CMPI.W    #$A800,D1                     ; bit 11: Toolbox or OS?
        BCS.S     EMT1010.osTrap                ; OS
        ; A Toolbox trap. Put the address of the handler on the stack, and use RTS to jump to it.
        ; All registers then have the values of the caller, and the handler returns directly to the
        ; program.
        LEA       ToolTable,A2
        LSL.W     #2,D2
        MOVE.L    0(A2,D2.W),12(SP)             ; into the 4 free bytes
        CMPI.W    #$AC00,D1                     ; bit 10: auto-pop?
        MOVEM.L   (SP)+,D1-D2/A2                ; MOVEM does not change the condition codes
        BCS.S     EMT1010.jump                  ; no
        ; Auto-pop: the caller did a JSR to the trap word. Remove the address after the trap word.
        ; The handler then returns to the caller of the JSR.
        MOVE.L    (SP)+,(SP)
EMT1010.jump:
        RTS
        ; An OS trap. The dispatcher saves A0, A1, D1, D2 and A2 for the caller.
EMT1010.osTrap:
        LEA       OSTable,A2
        BCLR      #8,D2                         ; bit 8: is A0 a result?
        BNE.S     EMT1010.keepA0                ; yes
        LSL.W     #2,D2
        MOVEA.L   0(A2,D2.W),A2
        MOVEM.L   A0-A1,-(SP)
        JSR       (A2)                          ; D0, A0, A1 as the caller has them, D1.W = the trap word
        MOVEM.L   (SP)+,A0-A1
EMT1010.restore:
        MOVEM.L   (SP)+,D1-D2/A2
        ADDQ.W    #4,SP                         ; remove the 4 free bytes
        TST.W     D0                            ; condition codes for the caller, for example BNE after an error
        RTS
EMT1010.keepA0:
        LSL.W     #2,D2                         ; the same, but A0 comes from the handler
        MOVEA.L   0(A2,D2.W),A2
        MOVE.L    A1,-(SP)
        JSR       (A2)
        MOVEA.L   (SP)+,A1
        BRA.S     EMT1010.restore

;---------------------------------------------------------------------------------------------------
; SetTrapAddress                                                                            $002D3E
;
; The trap _SetTrapAddress: puts a new handler into a trap table. It has 2 types. The old type knows
; only the trap number and must find the table from it. In the new type (NGetTrapAddress,
; NSetTrapAddress) the trap word has bits that tell the table.
;
; In:    A0    the address of the new handler
;        D0.W  the trap number
;        D1.W  the trap word: bit 9 = new type, bit 10 = Toolbox
; Out:   D0.L  noErr
; Uses:  D0, A1
; Map:   SETTRAPADDRESS
;---------------------------------------------------------------------------------------------------
SetTrapAddress:
        BTST      #oldDisp,D1                   ; Apple's name, but 1 = the new type
        BEQ.S     SetTrapAddress.oldType        ; the old type
        ANDI.W    #$1FF,D0
        LEA       ToolTable,A1
        BTST      #toolDisp,D1
        BNE.S     SetTrapAddress.store          ; Toolbox
        ANDI.W    #$FF,D0                       ; the OS has only 256 traps
        LEA       OSTable,A1
SetTrapAddress.store:
        LSL.W     #2,D0
        MOVE.L    A0,0(A1,D0.W)
        MOVEQ     #noErr,D0
        RTS
SetTrapAddress.oldType:
        BSR.S     OldTrapTable
        BRA.S     SetTrapAddress.store

;---------------------------------------------------------------------------------------------------
; OldTrapTable                                                                              $002D68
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
; GetTrapAddress                                                                            $002D8E
;
; The trap _GetTrapAddress: gives the address of a trap handler. It has the same 2 types as
; SetTrapAddress.
;
; In:    D0.W  the trap number
;        D1.W  the trap word: bit 9 = new type, bit 10 = Toolbox
; Out:   A0    the address of the handler. The trap word has bit 8 set, thus the dispatcher does not
;        restore A0
;        D0.L  noErr
; Uses:  D0, A0, A1
; Map:   GETTRAPADDRESS
;---------------------------------------------------------------------------------------------------
GetTrapAddress:
        BTST      #oldDisp,D1
        BEQ.S     GetOldTrap                    ; the old type
        ANDI.W    #$1FF,D0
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
IOCORE:
FSIODneTbl:
        ; The start-up code makes JFetch, JStash and JIODone in low memory from these 3 offsets.
        ; Each points to a routine of the Device Manager.
        DC.W      Fetch-FSIODneTbl              ; JFetch
        DC.W      Stash-FSIODneTbl              ; JStash
        DC.W      IODone-FSIODneTbl             ; JIODone
