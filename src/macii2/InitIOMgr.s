; InitIOMgr.s
; Starts the Device Manager
; $000D9E-$000E04
;
; The start of GNEFilter.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitIOMgr                                                                                 $000D9E
;
; Starts the Device Manager. It makes an empty table for the drivers, opens the drivers for the
; floppy disk and the sound, and starts the main screen with its driver. Then it calls the
; installation routine of the serial drivers, in the ROM resource 'SERD' 0.
;
; Out:   UTableBase    the table, 4 bytes for each driver
;        UnitNtryCnt   64
; Uses:  D0-D3, A0-A2
; Apple: OS/StartMgr/StartInit.a:3267-3274, 3368-3372, 3400-3415
;---------------------------------------------------------------------------------------------------
InitIOMgr:
        MOVEQ     #64,D0                        ; 64 drivers
        MOVE.W    D0,UnitNtryCnt
        MOVE.L    #$80,D0                       ; memory for 128 drivers, so that the table can become longer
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
        MOVE.L    A1,ioNamePtr(A0)
        _Open
        BSR.W     FROVIDEO                      ; A0 = the parameter block for the video driver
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
