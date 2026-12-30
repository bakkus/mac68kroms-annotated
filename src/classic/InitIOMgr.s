; InitIOMgr.s
; Starts the Device Manager
; $00076E-$0007CA
;
; The start of GNEFilter.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitIOMgr                                                                                 $00076E
;
; Starts the Device Manager. It makes an empty table for 64 drivers and opens the drivers for the
; floppy disk and the sound. In a Classic, the call for the sound driver also installs .Screen. It
; installs .netBOOT only if the bit in the parameter RAM is 1 and Command-Option-N-B is not down. It
; installs .EDisk only for a start from the ROM disk. At the end the routine calls the installation
; routine of the serial drivers, in the ROM resource 'SERD' 0.
;
; Out:   UTableBase    the table, 4 bytes for each driver
;        UnitNtryCnt   64
; Uses:  D0, D3, A0-A2
; Apple: OS/StartMgr/StartInit.a:3267-3274, 3294-3296, 3323-3327, 3368-3372,
;        3400-3415. The source starts more drivers between these lines
;---------------------------------------------------------------------------------------------------
InitIOMgr:
        MOVEQ     #64,D0
        MOVE.W    D0,UnitNtryCnt
        ASL.L     #2,D0                         ; 4 bytes for each driver
        _NewPtrSysClear
        MOVE.L    A0,UTableBase
        SUBA.W    #ioQElSize,SP                 ; a parameter block on the stack
        MOVEA.L   SP,A0
        CLR.B     ioPermssn(A0)                 ; 0: no request for read or write
        LEA       InitIOMgr.DiskName(PC),A1
        MOVE.L    A1,ioNamePtr(A0)
        _Open
        LEA       InitIOMgr.SndName(PC),A1
        JSR       eOpenXODrivers.L              ; open .Sound, and the new drivers that are necessary
        ADDA.W    #ioQElSize,SP
        SUBQ.W    #4,SP
        MOVE.L    #'SERD',-(SP)
        CLR.W     -(SP)
        MOVE.W    #-1,RomMapInsert              ; look also in the resources of the ROM
        _GetResource
        MOVE.L    (SP)+,D0
        BEQ.S     InitIOMgr.exitDrivers         ; not found
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0
        JSR       (A0)                          ; the installation routine
InitIOMgr.exitDrivers:
        RTS
InitIOMgr.DiskName:
        DC.B      5,'.Sony'
InitIOMgr.SndName:
        DC.B      6,'.Sound'
        DC.B      $20                           ; makes the length even, not part of the name
