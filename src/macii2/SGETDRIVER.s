; SGETDRIVER.s
; Loads the driver of an sResource into the system heap
; $004D84-$004E4C
;
; The start of SREADBYTE.s also tells about this file.
;
; FAULTS. StatLoadDrvr has a fault.

;---------------------------------------------------------------------------------------------------
; SGETDRIVER                                                                                $004D84
;
; Loads the driver of an sResource into the system heap. First it looks for code of the card that
; does this (sRsrcLoadRec). If this does not work, it copies the driver from the declaration ROM.
;
; In:    A0           the parameter block (SpBlock)
;        spSlot, spId, spExtDev   the sResource
;        spSExecPBlk  a parameter block (SEBlock) for the code of the card
; Out:   D0.W         0, or smsGetDrvrErr
;        spResult     a handle to the driver, 0 after an error
; Uses:  D0, D2, A1
; Apple: OS/SlotMgr/SlotMgr.a:1296-1516 (GetSlotDrvr)
; Doc:   Inside Macintosh V-455
;---------------------------------------------------------------------------------------------------
SGETDRIVER:
        BRA.W     BeginGetSlotDrvr

;---------------------------------------------------------------------------------------------------
; DynLoadDrvr                                                                               $004D88
;
; Lets the card load its driver: executes the code of the entry sRsrcLoadRec. This code puts a
; handle into seResult.
;
; In:    A0           the parameter block (SpBlock), as for SGETDRIVER
; Out:   D0.W         0, or smsGetDrvrErr. The condition codes agree with it
;        spResult     the handle, if D0 is 0
;        spFlags      seFlags of the code
; Uses:  D0, A2
; Name:  Apple, SlotMgr.a:1358
; Apple: OS/SlotMgr/SlotMgr.a:1329-1385
;---------------------------------------------------------------------------------------------------
DynLoadDrvr:
        MOVEQ     #sFindSRsrcPtr,D0
        _SlotManager
        BNE.S     DynLoadDrvr.DError
        MOVE.B    #sRsrcLoadRec,spId(A0)
        MOVEQ     #sExec,D0
        _SlotManager
        BNE.S     DynLoadDrvr.DError            ; there is no such entry, or its code is not usable
        MOVEA.L   spSExecPBlk(A0),A2
        TST.W     seStatus(A2)                  ; the result of the code
        BNE.S     DynLoadDrvr.DError
        MOVE.L    seResult(A2),(A0)
        MOVE.B    seFlags(A2),spFlags(A0)
        MOVEQ     #0,D0
        BRA.S     DynLoadDrvr.EndDynLoad
DynLoadDrvr.DError:
        MOVE.L    #smsGetDrvrErr,D0
DynLoadDrvr.EndDynLoad:
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; StatLoadDrvr                                                                              $004DBC
;
; Copies a driver from the declaration ROM to a new block in the system heap. The entry sRsrcDrvrDir
; is a list of drivers, one for each type of processor. The code of SGETDRIVER starts after this
; routine, at BeginGetSlotDrvr.
;
; In:    A0, A1       the parameter block (SpBlock), as for SGETDRIVER
; Out:   D0.L         0, or smsGetDrvrErr
;        spResult     the handle, 0 after an error
;        A0           the parameter block
; Uses:  D0, A0, A3
; Name:  Apple, SlotMgr.a:1419
; Apple: OS/SlotMgr/SlotMgr.a:1389-1474
;---------------------------------------------------------------------------------------------------
StatLoadDrvr:
        MOVEQ     #sRsrcInfo,D0                 ; spSPointer = the list of the sResource
        _SlotManager
        BNE.S     StatLoadDrvr.SError2
        MOVE.B    #sRsrcDrvrDir,spId(A0)
        MOVEQ     #sFindStruct,D0
        _SlotManager
        BNE.S     StatLoadDrvr.SError2
        MOVE.B    #sMacOS68020,spId(A0)         ; first a driver for the 68020
        BSET      #fCkReserved,spFlags(A0)
        MOVEQ     #sReadPBSize,D0
        _SlotManager
        BEQ.S     StatLoadDrvr.gotSize
        ; Then a driver for the 68000. An error in the code: if the card has no driver for the
        ; 68020, this step gives an error. Here spSPointer is 0, from sFindStruct, and the next call
        ; must have the address of the list there. It returns smsPointerNil.
        MOVE.B    #sMacOS68000,spId(A0)
        BSET      #fCkReserved,spFlags(A0)
        MOVEQ     #sReadPBSize,D0
        _SlotManager
        BNE.S     StatLoadDrvr.SError2
StatLoadDrvr.gotSize:
        SUBQ.L    #4,spSize(A0)                 ; without the size itself
        MOVE.L    spSize(A0),D0
        _ResrvMem +$400                         ; make space as low as possible in the system heap
        BNE.S     StatLoadDrvr.SError2
        MOVE.L    spSize(A0),D0
        _NewHandle +$400                        ; flag $400: in the system heap
        BNE.S     StatLoadDrvr.SError2
        JSR       JSlotDrvrBlock.L              ; A3 = the handle, spResult = the block without its flags, A0 = the parameter block
        MOVEQ     #sReadStruct,D0               ; copy the driver
        _SlotManager
        BNE.S     StatLoadDrvr.SError1
        ; The source of 1994 clears the instruction cache here (SlotMgr.a:1456). This code does not.
        MOVE.L    A3,(A0)
        MOVEQ     #0,D0
        BRA.S     StatLoadDrvr.EndStatLoad
StatLoadDrvr.SError1:
        MOVEA.L   A3,A0                         ; the read gave an error
        _DisposHandle
StatLoadDrvr.SError2:
        MOVEA.L   A1,A0                         ; spResult = 0
        CLR.L     (A0)
        MOVE.L    #smsGetDrvrErr,D0
StatLoadDrvr.EndStatLoad:
        RTS
BeginGetSlotDrvr:
        ; The code of SGETDRIVER.
        MOVEM.L   A2-A3,-(SP)
        MOVEA.L   A0,A1                         ; A1 = the parameter block
        MOVE.B    spId(A0),D2
        BSR.W     DynLoadDrvr
        BEQ.S     StatLoadDrvr.Done
        MOVE.B    D2,spId(A0)
        BSR.W     StatLoadDrvr
StatLoadDrvr.Done:
        MOVEA.L   A1,A0
        MOVE.B    D2,spId(A0)
        MOVEM.L   (SP)+,A2-A3
        RTS
