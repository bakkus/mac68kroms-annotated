; InitDispatcher.s
; Unpacks the trap table from ROM to RAM. BadTrap, for a trap without a routine
;
; The start of GNEFilter.s also tells about this file.
;
; FAULTS. BadTrap has a fault.

;---------------------------------------------------------------------------------------------------
; InitDispatcher
;
; Unpacks the trap table from ROM to RAM, and connects the dispatcher to the A-line exception. The
; packed table uses 1 byte for most traps. It gives the distance from the routine of the last trap,
; because the routines of adjacent traps are frequently near each other.
;
; Out:   none
; Uses:  D0-D3, A0-A2
; Apple: OS/TrapDispatcher/Dispatch.a:508-521, 618-696
;---------------------------------------------------------------------------------------------------
InitDispatcher:
        ; Step 1: fill the tables with the address of BadTrap.
        LEA       ToolTable,A0
        LEA       BadTrap(PC),A1
        MOVE.W    #numTbTrap-1,D0               ; the number of Toolbox traps in this ROM (Values.inc)
InitDispatcher.fillTool:
        MOVE.L    A1,(A0)+
        DBF       D0,InitDispatcher.fillTool
        LEA       OSTable,A0
        MOVE.W    #255,D0                       ; 256 OS traps
InitDispatcher.fillOS:
        MOVE.L    A1,(A0)+
        DBF       D0,InitDispatcher.fillOS
        ; Step 2: unpack the table. First the Toolbox traps, then the OS traps.
        MOVEA.L   ROMBase,A0
        ADDA.L    DISPOFF(PC),A0                ; the packed table
        LEA       ToolTable,A1
        MOVEA.L   ROMBase,A2                    ; the address of the last routine
        MOVE.W    #numTbTrap,D0                 ; the number of Toolbox traps
        MOVEQ     #$7F,D2                       ; the mask for a 1-byte entry
        ; An entry with bit 7 clear has 2 bytes: a signed distance in words. The value 0 is the end
        ; of the table.
InitDispatcher.TablesLoop:
        MOVE.B    (A0)+,D1                      ; the next entry
        BMI.S     InitDispatcher.notSignedWord
        ASL.W     #8,D1
        MOVE.B    (A0)+,D1
        ADD.W     D1,D1                         ; words to bytes
        EXT.L     D1
        BEQ.S     InitDispatcher.TablesDone
InitDispatcher.add:
        ADDA.L    D1,A2
InitDispatcher.WriteEntry:
        MOVE.L    A2,(A1)
InitDispatcher.nextEntry:
        ADDQ.W    #4,A1
        SUBQ.W    #1,D0
        BNE.S     InitDispatcher.TablesLoop
        ; The Toolbox table is full. The counter of -1 does not end the loop again: the entry of 0
        ; ends it.
        MOVEQ     #-1,D0
        LEA       OSTable,A1
        BRA.S     InitDispatcher.TablesLoop
        ; An entry with bit 7 set has 1 byte: a positive distance in words. $80 and $FF are special.
InitDispatcher.notSignedWord:
        AND.L     D2,D1                         ; an entry of 1 byte
        BEQ.S     InitDispatcher.nextEntry      ; $80: no routine, keep BadTrap
        CMP.W     D2,D1
        BEQ.S     InitDispatcher.long           ; $FF: an offset from the start of the ROM
        ADD.W     D1,D1
        BRA.S     InitDispatcher.add
        ; $FF: the next 4 bytes are the offset. They move the $7F out of D1.
InitDispatcher.long:
        MOVEQ     #3,D3
InitDispatcher.byte:
        ASL.L     #8,D1
        MOVE.B    (A0)+,D1
        DBF       D3,InitDispatcher.byte
        MOVEA.L   ROMBase,A2
        BRA.S     InitDispatcher.add
        ; Step 3: select the dispatcher for the processor. Programs from Lotus read this code to get
        ;         the address of the dispatcher (comment in Dispatch.a:524-530). Thus the 1994 ROM
        ;         contains a copy of the last part of this routine that it does not execute.
InitDispatcher.TablesDone:
        MOVE.B    CPUFlag,D1
        LEA       ATRAP68010(PC),A0
        SUBQ.B    #1,D1
        BEQ.S     InitDispatcher.install        ; 68010
        LEA       EMT1010(PC),A0
        BMI.S     InitDispatcher.install        ; 68000: the LEA did not change the flags
        LEA       ATrap68020(PC),A0             ; 68020 or newer
InitDispatcher.install:
        MOVE.L    A0,Line1010
        RTS

;---------------------------------------------------------------------------------------------------
; BadTrap
;
; The routine for a trap that has no routine. It shows system error 12.
;
; A bug: the MOVEQ comes before SystemError saves the registers. Thus a debugger shows D0 = 12, and
; the program continues with D0 = 12. This is important for _Debugger ($A9FF) and _DebugStr ($ABFF),
; which have no routine in this ROM and thus come here. The patches of Apple for the SE and the Mac
; II save the registers first. They replace only these 2 traps (PatchSEROM.a:2504-2522, 5242-5245,
; PatchIIROM.a:3275-3294, 6565-6568). The source of 1994 also saves the registers first.
;
; If the debugger is active (bit 7 of MacJmp), SP is not correct at the return (see `SysErr2`): 4
; bytes too low in the SE, 2 bytes too high in the Mac II. After a Toolbox trap the program
; continues with this SP. After an OS trap the trap dispatcher then uses incorrect data from the
; stack, and the program does not continue.
;
; Out:   none. If the error handler returns, the program continues after the trap
; Uses:  D0
; Name:  Apple, Dispatch.a:705
; Apple: OS/TrapDispatcher/Dispatch.a:705-708
;---------------------------------------------------------------------------------------------------
BadTrap:
        MOVEQ     #dsCoreErr,D0                 ; this replaces the D0 of the program
        BRA.W     SystemError
