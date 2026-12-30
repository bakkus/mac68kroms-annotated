; InitIOMgr.s
; Starts the Device Manager
; $000902-$000970
;
; This introduction is about the 5 files from InitIOMgr.s to GOOFYDOEJECT.s.
;
; 4 of these files have steps of BootRetry in MYROM.s, which shows the full order of the start:
; InitIOMgr, InitMemMgr, InitRSRCMgr and INITDTQUEUE. GOOFYDOEJECT is only a jump for the ROM
; header. BootMe, which starts the system from a disk, is in MYBOOT.s.

;---------------------------------------------------------------------------------------------------
; InitIOMgr                                                                                 $000902
;
; Starts the Device Manager. It makes an empty table for 64 drivers and opens 3 drivers: .Sony,
; .EDisk and .Sound. At the end the routine calls the installation routine of the serial drivers, in
; the ROM resource 'SERD' 0.
;
; Out:   UTableBase    the table, 4 bytes for each driver
;        UnitNtryCnt   64
; Uses:  D0, D3, A0, A1
; Apple: OS/StartMgr/StartInit.a:3267-3274, 3368-3372, 3400-3415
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
        LEA       InitIOMgr.EDiskName(PC),A1
        MOVE.L    A1,ioNamePtr(A0)
        _Open
        LEA       InitIOMgr.SndName(PC),A1
        MOVE.L    A1,ioNamePtr(A0)
        _Open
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
InitIOMgr.EDiskName:
        DC.B      6,'.EDisk'
        DC.B      $00                           ; makes the length even
