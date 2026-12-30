; SWAPMMUMODE.s
; _SwapMMUMode, and the start of the 68851 or of the 24-bit mode chip
; $003A8A-$003BAA
;
; The 68020 has addresses of 32 bits. The 68000 ignores the high 8 bits, and the software can keep
; flags there. For example, the Memory Manager has the flags of a block in the high byte of its
; master pointer. Thus the Macintosh II has 2 modes. In 24-bit mode, a chip between the
; processor and the bus ignores the high byte, and makes a 32-bit address from the other bits. In
; 32-bit mode the bus gets the address of the processor. This module finds the chip and changes the
; mode.
;
; THE MAP of 24-bit mode. Bits 20 to 23 of an address select one of 16 parts of 1 MB:
;
;     $000000-$7FFFFF    the RAM, 8 MB at most.
;     $800000-$8FFFFF    the ROM. Its 32-bit address is $40000000.
;     $900000-$EFFFFF    slots $9 to $E: only the first 1 MB of the space $Fs000000 of each slot.
;     $F00000-$FFFFFF    the chips of the Macintosh. Their 32-bit address is $50000000.
;
; The ROM operates at $40800000, and it uses the chips at $50F00000. These addresses are correct in
; the 2 modes: without the high byte, they are $800000 and $F00000.
;
; THE CHIP. MMUType has its type. COMPMMUTYPE tries an instruction of the 68851. If it causes an
; exception, the chip is the AMU.
;
;     1    the AMU, a chip of Apple. Its map is constant. Its mode is bit vFC3 of port B of VIA2:
;          0 = 24 bits, 1 = 32 bits.
;     3    the 68851 of Motorola, which can replace the AMU. Its map is the table NUMAP in
;          MYROM.s, 16 longs. In 24-bit mode it uses this table. In 32-bit mode its register TC is
;          0, and the address does not change.
;
; THE MODE. MMU32bit has the mode: 0 = 24 bits, 1 = 32 bits. The chip and MMU32bit change while the
; interrupts are off. Thus an interrupt routine always finds a chip and a variable that agree.
; MMU_INIT selects 32-bit addresses. BootRetry selects 24-bit addresses when the trap tables are
; complete, and the system and the programs operate with these (MYROM.s).
;
; THE USERS. The routines of the Slot Manager select 32-bit addresses for a short time, because a
; card can have data above its first 1 MB. An interrupt can occur during this time. Thus the
; routines for VIA1, VIA2 and the SCC in IntHnd.s first select 24-bit addresses. At their end they
; select the mode of the interrupted code again. They call SWAPMMUMODE through the vector JSwapMMU,
; which is faster than the trap.
;
; FAULTS. SwapTo32Bit has a fault.

;---------------------------------------------------------------------------------------------------
; SWAPMMUMODE                                                                               $003A8A
;
; The trap _SwapMMUMode. Selects 24-bit or 32-bit addresses. Code in the ROM also calls it through
; JSwapMMU, which is faster and operates before the trap tables are ready. The interrupt routines do
; this. The routine writes to the chip also if the mode is correct at that time.
;
; In:    D0.B  the new mode: 0 = 24 bits, all other values = 32 bits
; Out:   D0.L  the old mode
;        MMU32bit  the new mode
; Uses:  D0, D1, A0
; Apple: OS/MMU/MMUPatches.a:47-115 and 163-210 are later forms, one for each chip
;---------------------------------------------------------------------------------------------------
SWAPMMUMODE:
        MOVE.B    MMU32bit,-(SP)                ; the old mode
        MOVE.B    D0,D1                         ; D1 = the new mode
        BEQ.S     SWAPMMUMODE.to24
        BSR.W     SwapTo32Bit
        BRA.S     SWAPMMUMODE.done
SWAPMMUMODE.to24:
        BSR.W     SwapTo24Bit
SWAPMMUMODE.done:
        MOVEQ     #0,D0
        MOVE.B    (SP)+,D0
        RTS

;---------------------------------------------------------------------------------------------------
; MMU_INIT                                                                                  $003AA2
;
; Finds the chip that changes the addresses, sets its variables and selects 32-bit addresses.
;
; Out:   MMUType    1 = the chip of Apple (AMU), 3 = the 68851
;        JSwapMMU   the address of SWAPMMUMODE
;        MMUTbl, MMUTblSize  the table for the 68851, or 0
;        BoxFlag    0
; Uses:  D0, D1, A0, A1
;---------------------------------------------------------------------------------------------------
MMU_INIT:
        CLR.B     MMUFlags
        CLR.B     MMU32bit
        CLR.B     BoxFlag                       ; the type of the machine
        CLR.L     MMUTbl
        CLR.L     MMUTblSize
        LEA       SWAPMMUMODE(PC),A0
        MOVE.L    A0,JSwapMMU
        BSR.S     COMPMMUTYPE
        MOVE.B    D0,MMUType
        SUBQ.B    #3,D0                         ; the 68851?
        BNE.S     MMU_INIT.setMode
        LEA       NUMAP.L,A0                    ; the table for 24-bit addresses
        MOVE.L    A0,MMUTbl
        MOVE.L    #$40,MMUTblSize               ; 16 longs
MMU_INIT.setMode:
        MOVEQ     #1,D0                         ; 32-bit addresses
        BRA.S     SWAPMMUMODE

;---------------------------------------------------------------------------------------------------
; COMPMMUTYPE                                                                               $003ADE
;
; Finds the type of the chip that changes the addresses.
;
; Out:   D0.L  3 = the 68851, 1 = the chip of Apple (AMU)
; Uses:  D0, A0, A1
;---------------------------------------------------------------------------------------------------
COMPMMUTYPE:
        LEA       $50F02000,A0                  ; VIA2
        BCLR      #vFC3,vBufB(A0)               ; 24-bit addresses, if it is the AMU
        BSET      #vFC3,vDIRB(A0)               ; the pin is an output from here
        MOVEQ     #3,D0                         ; the result for a 68851
        BSR.S     ProbePMMU
        BNE.S     COMPMMUTYPE.haveType          ; there is a 68851
        MOVEQ     #1,D0
COMPMMUTYPE.haveType:
        RTS

;---------------------------------------------------------------------------------------------------
; ProbePMMU                                                                                 $003AF8
;
; Looks for a 68851. It reads a register of this chip. Without the chip, the instruction causes a
; line 1111 exception, and NoPMMUTrap continues.
;
; In:    D0.L  the value to give back if there is a 68851, not 0
; Out:   D0.L  the same value, or 0 = no 68851. The condition codes agree with it
; Uses:  D0, A0, A1
; Name:  ours
;---------------------------------------------------------------------------------------------------
ProbePMMU:
        MOVE.L    $2C,-(SP)                     ; keep the vector for line 1111
        LEA       NoPMMUTrap(PC),A0
        MOVE.L    A0,$002C
        MOVEA.L   SP,A1                         ; NoPMMUTrap goes back to this stack
        PMOVE     TC,A0                         ; read the register TC
        BRA.S     ProbePMMUExit                 ; no exception: the chip is there

;---------------------------------------------------------------------------------------------------
; NoPMMUTrap                                                                                $003B0C
;
; The exception routine of ProbePMMU. It does not use RTE. It discards the exception frame and
; returns to the caller of ProbePMMU.
;
; In:    A1.L  the stack of ProbePMMU, with the old vector on it
; Out:   D0.L  0
; Uses:  D0, SP
; Name:  ours
;---------------------------------------------------------------------------------------------------
NoPMMUTrap:
        MOVEA.L   A1,SP                         ; discards the exception frame
        MOVEQ     #0,D0
ProbePMMUExit:
        MOVE.L    (SP)+,$002C                   ; the old vector
        TST.L     D0
        RTS

;---------------------------------------------------------------------------------------------------
; SwapTo32Bit                                                                               $003B18
;
; Selects 32-bit addresses. For the AMU this is a bit of VIA2. The 68851 stops all translation of
; addresses.
;
; An error with the AMU: the BSET reads and writes port B of VIA2, and this clears the flag CB1 of
; the chip. The flag shows an interrupt of the sound chip, which is then lost. SwapTo24Bit has the
; same error. A patch of the System then causes a new interrupt (MMUPatches.a:49-62).
;
; In:    D1.B  the new mode, for MMU32bit
;        MMUType  the chip
; Out:   none
; Uses:  D0, A0
; Name:  ours. It is @to32 in SwapHMMU of Apple (MMUPatches.a:93), with other code
;---------------------------------------------------------------------------------------------------
SwapTo32Bit:
        MOVE.B    MMUType,D0
        SUBQ.B    #1,D0                         ; 1 = the AMU
        BNE.S     SwapTo32Bit.notAMU
        LEA       $50F02000,A0                  ; VIA2
        MOVE.W    SR,-(SP)
        ORI.W     #$700,SR                      ; an interrupt here can find a mode that does not agree with MMU32bit
        MOVE.B    D1,MMU32bit
        BSET      #vFC3,vBufB(A0)               ; 32 bits
        BSET      #vFC3,vDIRB(A0)               ; the pin is an output
        MOVE.W    (SP)+,SR
        BRA.S     SwapTo32Bit.done32
SwapTo32Bit.notAMU:
        SUBQ.B    #2,D0                         ; 3 = the 68851
        BNE.S     SwapTo32Bit.done32            ; no chip that this code knows
        MOVEQ     #0,D0                         ; bit 31 of TC = 0: no translation
        MOVE.W    SR,-(SP)
        ORI.W     #$700,SR
        MOVE.B    D1,MMU32bit
        PMOVE     D0,TC                         ; the 68851 uses the address of the processor from here
        MOVE.W    (SP)+,SR
SwapTo32Bit.done32:
        RTS

;---------------------------------------------------------------------------------------------------
; SwapTo24Bit                                                                               $003B56
;
; Selects 24-bit addresses. For the AMU this is a bit of VIA2. The 68851 gets the address of its
; table and starts the translation.
;
; In:    D1.B  the new mode, for MMU32bit
;        MMUType  the chip
;        MMUTbl   the table for the 68851
; Out:   none
; Uses:  D0, A0
; Name:  ours
;---------------------------------------------------------------------------------------------------
SwapTo24Bit:
        MOVE.B    MMUType,D0
        SUBQ.B    #1,D0                         ; 1 = the AMU
        BNE.S     SwapTo24Bit.notAMU
        LEA       $50F02000,A0                  ; VIA2
        MOVE.W    SR,-(SP)
        ORI.W     #$700,SR                      ; an interrupt here can find a mode that does not agree with MMU32bit
        MOVE.B    D1,MMU32bit
        BCLR      #vFC3,vBufB(A0)               ; 24 bits. It has the same error as in SwapTo32Bit
        BSET      #vFC3,vDIRB(A0)               ; the pin is an output
        MOVE.W    (SP)+,SR
        BRA.S     SwapTo24Bit.done24
SwapTo24Bit.notAMU:
        SUBQ.B    #2,D0                         ; 3 = the 68851
        BNE.S     SwapTo24Bit.done24
        MOVE.L    MMUTbl,D0                     ; the table
        BEQ.S     SwapTo24Bit.done24            ; no table: do not change the mode
        MOVE.W    SR,-(SP)
        ; Make the root pointer on the stack: the limit $7FFF, the type 2 (a table with 4 bytes in
        ; each row), and then the address of the table.
        MOVE.L    D0,-(SP)
        MOVE.L    #$7FFF0202,-(SP)
        ORI.W     #$700,SR
        MOVE.B    D1,MMU32bit
        PMOVE     (SP)+,CRP                     ; also removes the root pointer from the stack
        ; The value for TC, $80F84500: translation on, pages of 32 KB, ignore the high 8 bits of an
        ; address. The next 4 bits select a row of the table. Doc: MC68851 User's Manual, 6.1.3.
        ; The manual says that the translation must be off before a write to TC that starts it. This
        ; code does not make sure of that. A patch in the System first sets bit 31 to 0
        ; (MMUPatches.a:200).
        MOVE.L    #-$7F07BB00,D0
        PMOVE     D0,TC
        MOVE.W    (SP)+,SR
SwapTo24Bit.done24:
        RTS
