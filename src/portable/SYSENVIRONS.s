; SYSENVIRONS.s
; The trap _SysEnvirons
; $007FC8-$0080C2
;
; The start of SYSUTIL.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SYSENVIRONS                                                                               $007FC8
;
; The trap _SysEnvirons. It fills a record that tells which machine this is, and which System it
; has. The values come from _Gestalt. Only the last field, sysVRefNum, comes from the File Manager.
;
; Some fields have a test for one error of _Gestalt, gestaltUnknownErr. There is no test for the
; fields systemVersion, hasFPU, hasColorQD and atDrvrVersNum.
;
; In:    A0.L  the record, 16 bytes
;        D0.W  the version of the record that the caller wants: 1 or 2
; Out:   D0.W  0, envBadVers for a version of 0 or less: the record does not change, or
;              envVersTooBig for a version above 2: the record gets the fields of version 2
;        environsVersion  the version that the caller gave, also after envVersTooBig
; Uses:  D0, D1, A2
; Apple: OS/SysUtil.a:1286-1485 (a later version)
;---------------------------------------------------------------------------------------------------
SYSENVIRONS:
        MOVEM.L   D2/A0,-(SP)
        MOVEA.L   A0,A2                         ; A2 = the record
        MOVE.W    #envBadVers,D2                ; D2 = the result
        TST.W     D0
        BLE.W     SYSENVIRONS.exit              ; 0 or less: error
        CLR.W     D2
        MOVE.W    D0,D1
        CMPI.W    #curSysEnvVers,D0
        BLE.S     SYSENVIRONS.GetSize
        MOVE.W    #envVersTooBig,D2             ; but continue
        MOVE.W    #$10,D0                       ; the size of the record
        BRA.S     SYSENVIRONS.ZeroWorld
SYSENVIRONS.GetSize:
        MOVE.W    #$10,D0                       ; the same size for version 1
SYSENVIRONS.ZeroWorld:
        ASR.W     #1,D0                         ; words
        SUBQ.W    #1,D0
SYSENVIRONS.ZeroLoop:
        CLR.W     (A0)+
        DBF       D0,SYSENVIRONS.ZeroLoop
        MOVE.W    D1,environsVersion(A2)
        ; The machine. The numbers of _Gestalt are 2 larger than those of this record.
        MOVE.L    #'mach',D0
        _Gestalt
        CMPI.W    #gestaltUnknownErr,D0
        BNE.S     SYSENVIRONS.OkMach
        SUBA.L    A0,A0                         ; envMachUnknown
        BRA.S     SYSENVIRONS.SaveMach
SYSENVIRONS.OkMach:
        SUBQ.W    #2,A0                         ; the machine is known
SYSENVIRONS.SaveMach:
        MOVE.W    A0,machineType(A2)
        ; The version of the System.
        MOVE.L    #'sysv',D0
        _Gestalt
        MOVE.W    A0,systemVersion(A2)
        ; The processor.
        MOVE.L    #'proc',D0
        _Gestalt
        CMPI.W    #gestaltUnknownErr,D0
        BNE.S     SYSENVIRONS.OkProc
        SUBA.L    A0,A0                         ; envCPUUnknown
SYSENVIRONS.OkProc:
        MOVE.W    A0,processor(A2)
        ; The FPU. _Gestalt gives 0 if there is none.
        MOVE.L    #$66707520,D0                 ; 'fpu '
        _Gestalt
        MOVE.L    A0,D0
        BEQ.S     SYSENVIRONS.NoFPU
        MOVE.B    #1,hasFPU(A2)
        ; QuickDraw. The value 0 tells: without color.
SYSENVIRONS.NoFPU:
        MOVE.L    #$71642020,D0                 ; 'qd  '
        _Gestalt
        MOVE.L    A0,D0
        BEQ.S     SYSENVIRONS.NoCQD
        MOVE.B    #1,hasColorQD(A2)
        ; The keyboard.
SYSENVIRONS.NoCQD:
        MOVE.L    #$6B626420,D0                 ; 'kbd '
        _Gestalt
        CMPI.W    #gestaltUnknownErr,D0
        BNE.S     SYSENVIRONS.OkKeyBd
        SUBA.L    A0,A0                         ; envUnknownKbd
SYSENVIRONS.OkKeyBd:
        MOVE.W    A0,keyBoardType(A2)
        ; The version of the AppleTalk driver.
        MOVE.L    #'atlk',D0
        _Gestalt
        MOVE.W    A0,atDrvrVersNum(A2)
        ; A working directory for the folder of the System file, for sysVRefNum. After an error, the
        ; field stays 0, and the caller gets no error.
        MOVEQ     #0,D0
        MOVE.W    #122/2-1,D1                   ; a parameter block of 122 bytes, all 0
SYSENVIRONS.block:
        CLR.W     -(SP)
        DBF       D1,SYSENVIRONS.block
        MOVEA.L   SP,A0
        MOVE.W    SysMap,$18(A0)                ; the reference number of the System file
        MOVEQ     #8,D0                         ; _GetFCBInfo
        _HFSDispatch
        BNE.S     SYSENVIRONS.FixStack
        MOVE.W    ioFCBVRefNum(A0),ioVRefNum(A0) ; its volume
        _HGetVInfo                              ; the Finder information of the volume
        BNE.S     SYSENVIRONS.FixStack
        MOVE.L    ioVFndrInfo(A0),ioWDDirID(A0) ; the directory ID of the System folder
        MOVE.L    #'ERIK',ioWDProcID(A0)        ; the creator that the Finder also uses
        MOVEQ     #1,D0                         ; _OpenWD
        _HFSDispatch
        BNE.S     SYSENVIRONS.FixStack
        MOVE.W    ioVRefNum(A0),sysVRefNum(A2)
SYSENVIRONS.FixStack:
        ADDA.W    #122,SP
SYSENVIRONS.exit:
        MOVE.W    D2,D0
        MOVEM.L   (SP)+,D2/A0
        RTS
