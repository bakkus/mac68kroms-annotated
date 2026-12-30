; INITGESTALT.s
; Makes the variables of Gestalt in the system heap and the table with the functions of the ROM
; $016E4C-$016FEC
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; INITGESTALT                                                                               $016E4C
;
; Makes the variables of Gestalt in the system heap and the table with the functions of the ROM.
; StartInit1 calls it after it makes ExpandMem.
;
; The table starts with one entry that has the largest selector, $7FFFFFFF. Thus each new entry goes
; before an existing one, and findLong always has an entry at the end of its range. The function of
; this entry is $12345678, a number and not the address of a function.
;
; Name:  Apple, GestaltFunction.a:1528
; In:    ExpandMem  the extended variables
;        MemTop  the end of the RAM
; Out:   D0.L  0, or memFullErr
; Uses:  D0, D1, A0-A3
; Apple: OS/Gestalt/GestaltFunction.a:1528-1765 (a later version)
;---------------------------------------------------------------------------------------------------
INITGESTALT:
        MOVEQ     #gesSize,D0
        _NewPtrSysClear
        MOVE.L    A0,D0
        BEQ.W     INITGESTALT.memError          ; no memory
        MOVEA.L   ExpandMem,A1
        MOVE.L    A0,emGestalt(A1)
        MOVEA.L   A0,A2                         ; A2 = the variables
        MOVEQ     #8,D0                         ; the size of one entry
        _NewHandle +$400
        MOVE.L    A0,gesTable(A2)
        BEQ.W     INITGESTALT.memError          ; no memory
        _HLock
        MOVEA.L   (A0),A1
        MOVE.L    #$7FFFFFFF,(A1)               ; the largest selector
        MOVE.L    #$12345678,4(A1)              ; no function
        MOVE.L    #1,gesCount(A2)
        _HUnlock
        MOVE.L    MemTop,gesRAMSize(A2)
        JSR       FindGestaltMachine(PC)
        MOVE.W    D0,gesMachine(A2)
        ; Add the functions of the ROM, one after the other. The offsets are from the start of the
        ; list.
        LEA       INITGESTALT.SelectorTable(PC),A3
        MOVEA.L   A3,A2
INITGESTALT.addLoop:
        TST.L     (A3)
        BEQ.W     INITGESTALT.done              ; the end of the list
        MOVE.L    4(A3),D0
        ADD.L     A2,D0
        MOVE.L    D0,-(SP)                      ; the function
        MOVE.L    (A3),-(SP)                    ; the selector
        CLR.L     -(SP)                         ; add. This call does not use the fourth argument, the address for an old function
        JSR       newGestalt(PC)                ; no test of the error
        LEA       $C(SP),SP
        ADDQ.L    #8,A3
        BRA.S     INITGESTALT.addLoop
INITGESTALT.SelectorTable:
        DC.L      'mach',getMachineType-INITGESTALT.SelectorTable ; answer here: 10, the Portable
        DC.L      'sysv',getSysVersion-INITGESTALT.SelectorTable ; the version of the System file
        DC.L      'proc',getProcessor-INITGESTALT.SelectorTable ; 1, the 68000
        DC.L      'kbd ',getKeyboard-INITGESTALT.SelectorTable ; 6 or 7 for the internal keyboard
        DC.L      'atlk',getATalkVersion-INITGESTALT.SelectorTable ; the version of AppleTalk, or 0
        DC.L      'fpu ',getFPUType-INITGESTALT.SelectorTable ; 0, none
        DC.L      'mmu ',getMMUType-INITGESTALT.SelectorTable ; 0, none
        DC.L      'ram ',getRAMSize-INITGESTALT.SelectorTable ; the size of the RAM
        DC.L      'lram',getRAMSize-INITGESTALT.SelectorTable ; the same
        DC.L      'qd  ',qdVersion-INITGESTALT.SelectorTable ; 0, QuickDraw without color
        DC.L      'rom ',getROMSize-INITGESTALT.SelectorTable ; $40000, 256 KB
        DC.L      'vm  ',VMInfo-INITGESTALT.SelectorTable ; 0, no virtual memory
        DC.L      'powr',PowerMgr-INITGESTALT.SelectorTable ; $F, all parts of the Power Manager
        DC.L      'sccr',getSCCRd-INITGESTALT.SelectorTable ; $FD0000
        DC.L      'sccw',getSCCWr-INITGESTALT.SelectorTable ; $FD8000
        DC.L      'romv',getRomVersion-INITGESTALT.SelectorTable ; $037A
        DC.L      'via1',getVIA1-INITGESTALT.SelectorTable ; $F70000
        DC.L      'via2',getVIA2-INITGESTALT.SelectorTable ; gestaltUnknownErr
        DC.L      'rbv ',getRBV-INITGESTALT.SelectorTable ; gestaltUnknownErr
        DC.L      'vers',Internal-INITGESTALT.SelectorTable ; 1
        DC.L      'tabl',Internal-INITGESTALT.SelectorTable ; the handle of the table
        DC.L      'snd ',getSoundAttr-INITGESTALT.SelectorTable ; 1, stereo
        DC.L      'hdwr',getMachSpecific-INITGESTALT.SelectorTable ; $19: VIA, sound chip, SCC
        DC.L      'slot',getMachSpecific-INITGESTALT.SelectorTable ; $10, the slot of the Portable
        DC.L      'nubs',getMachSpecific-INITGESTALT.SelectorTable ; 0, no NuBus slots
        DC.L      'tmgr',getTimeMgrType-INITGESTALT.SelectorTable ; 3, the extended Time Manager
        DC.L      'addr',getAddrMode-INITGESTALT.SelectorTable ; 0, 24-bit addresses
        DC.L      'a/ux',getAuxVersion-INITGESTALT.SelectorTable ; gestaltUnknownErr
        DC.L      'slt1',getFirstSlot-INITGESTALT.SelectorTable ; gestaltUnknownErr
        DC.L      'pgsz',getPageSize-INITGESTALT.SelectorTable ; gestaltUnknownErr
        DC.L      $D,Internal-INITGESTALT.SelectorTable ; 'bbmc'
        DC.L      7,Internal-INITGESTALT.SelectorTable ; 'carl'
        DC.L      0,INITGESTALT-INITGESTALT.SelectorTable ; the end. The code does not use this offset
INITGESTALT.done:
        MOVEQ     #0,D0                         ; no error
INITGESTALT.initExit:
        RTS
INITGESTALT.memError:
        MOVEQ     #memFullErr,D0
        BRA.S     INITGESTALT.initExit

;---------------------------------------------------------------------------------------------------
; FindGestaltMachine                                                                        $016FC8
;
; Finds the type of the machine for the selector 'mach': BoxFlag plus 6. The result is 10 here,
; because WHICHBOARD sets BoxFlag to 4 if the ROM runs at its address in this machine. BoxFlag $FF
; gives 5, the SE.
;
; The first part is for a ROM with 0 in the high byte of its version, as in the Macintosh Plus. This
; ROM has 3 there.
;
; Name:  Apple, GestaltFunction.a:1780 (findMachType)
; In:    BoxFlag  the machine: 4 = Portable
; Out:   D0.W  the type of the machine
; Uses:  D0, A0
; Apple: OS/Gestalt/GestaltFunction.a:1780-1795
;---------------------------------------------------------------------------------------------------
FindGestaltMachine:
        MOVEA.L   ROMBase,A0
        MOVE.B    8(A0),D0                      ; the high byte of the version of the ROM
        BGT.S     FindGestaltMachine.noClass    ; always so in this ROM
        MOVE.W    #3,D0                         ; Macintosh 512K enhanced
        TST.W     HWCfgFlags                    ; the high bit is hwCbSCSI
        BPL.S     FindGestaltMachine.doneVers
        MOVE.W    #4,D0                         ; with SCSI: Macintosh Plus
        BRA.S     FindGestaltMachine.doneVers
FindGestaltMachine.noClass:
        MOVEQ     #0,D0
        MOVE.B    BoxFlag,D0
        ADDQ.B    #gestaltMacII,D0              ; BoxFlag 0 is a Macintosh II. A byte, so that $FF becomes 5
FindGestaltMachine.doneVers:
        RTS
