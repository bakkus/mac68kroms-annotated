; getROMSize.s
; Selector 'rom ': the size of the ROM
; $016A40-$016A8C
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; getROMSize                                                                                $016A40
;
; Selector 'rom ': the size of the ROM. The ROM of this machine and of later ones has its size in
; the long at $40. It is $40000 here, 256 KB. For an earlier machine the size comes from a table.
;
; Name:  Apple, GestaltFunction.a:728
; In:    4(SP).L  address of the answer
;        8(SP).L  the selector
; Out:   $C(SP).W  0
; Uses:  D0, A0
; Apple: OS/Gestalt/GestaltFunction.a:728-745 (a later version without the table)
;---------------------------------------------------------------------------------------------------
getROMSize:
        MOVEQ     #0,D0
        MOVEA.L   ExpandMem,A0
        MOVEA.L   emGestalt(A0),A0
        MOVE.W    gesMachine(A0),D0
        CMPI.W    #gestaltPortable,D0
        BGE.S     getROMSize.romKnows           ; the Portable and later
        SUBQ.L    #1,D0                         ; the types start at 1
        LSL.L     #1,D0
        MOVE.W    getROMSize.sizes(PC,D0.W),D0
        LSL.L     #8,D0                         ; times 1,024 in two steps
        LSL.L     #2,D0
        BRA.S     getROMSize.machExit
getROMSize.romKnows:
        MOVEA.L   ROMBase,A0                    ; the size is in the ROM header
        MOVE.L    $40(A0),D0
getROMSize.machExit:
        MOVEA.L   4(SP),A0
        MOVE.L    D0,(A0)
        CLR.W     $C(SP)                        ; no error
        MOVEA.L   (SP)+,A0
        ADDQ.L    #8,SP
        JMP       (A0)
getROMSize.sizes:
        DC.W      64,64                         ; KB. Types 1 and 2: Macintosh 128K and 512K, Macintosh XL
        DC.W      128,128                       ; 3 and 4: 512K enhanced, Plus
        DC.W      256,256,256,256,256           ; 5 to 9: SE, II, IIx, IIcx, SE/30
