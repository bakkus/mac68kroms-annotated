; PrGlue.s
; Printing glue (Toolbox/Printing/PrintGlue.a)
; $0127DA-$0129FC
;
; The start of SCRAPMGR.s also tells about this file.
;
; FAULTS. PrGlue and PrGetDCEHandle have faults.

;---------------------------------------------------------------------------------------------------
; PrGlue                                                                                    $0127DA
;
; All calls of the Printing Manager come here. The program puts its arguments on the stack, and then
; one long that tells what to do:
;        bits 27-31  the selector
;        bits 24-26  length of the function result: 0, 2 or 4
;        bits 16-23  ID of the 'PDEF' resource
;        bits 8-15   length of the arguments
;        bit 7       1 = unlock the 'PDEF' after the call
;        bits 0-6    offset of the routine in the 'PDEF'
;
; Selectors 0 to 15 are for the document and the dialogs. Their code is in a 'PDEF' resource of the
; current printer file. PrGlue reads the 'PDEF' and calls the routine in it. Selectors 16 to 26
; use the driver .Print or PrintErr, or open and close the printer file. Selectors 27 to 31 give
; paramErr.
;
; In:    4(SP).L  the long
;        8(SP)  the arguments
; Out:   the function result, after the arguments. PrintErr gets an error of PrGlue, of the driver
;        or of the printer file.
; Uses:  D0-D2, A0, A1, A3, A4, and what the routine in the 'PDEF' and ResErrProc change. A3 and A4
;        change only for selectors 27 to 31
; Apple: Libs/InterfaceSrcs/PrGlue.a:264-523. The later version looks for the 'PDEF' in the printer
;        file also when that file is not in the search path.
;---------------------------------------------------------------------------------------------------
PrGlue:
        LINK.W    A6,#0
        MOVEM.L   A3-A4,-(SP)
        MOVEQ     #0,D1
        MOVE.B    prFuncByt(A6),D1
        LSR.B     #3,D1                         ; D1 = selector
        BEQ.S     PrGlue.openDoc                ; 0: PrOpenDoc
        TST.B     prFuncByt(A6)
        BMI.S     PrGlue.lowLevel               ; bit 31: selector 16 or higher
        ; Find the ID of the 'PDEF'. If the ID in the long is 0, the 2 low bits of bDocLoop give it.
        ; These are the method of the current document, for example draft or spool.
        MOVEQ     #0,D2
        MOVE.B    prPDEFId(A6),D2
        BNE.S     PrGlue.getPDEF
        MOVEQ     #3,D2
        AND.B     PrintVars+bDocLoop,D2
        BRA.S     PrGlue.getPDEF
        ; PrOpenDoc gets the method from the print record of the program, and keeps it for the other
        ; calls of this document.
PrGlue.openDoc:
        MOVEA.L   prArgs+8(A6),A0               ; the print record
        MOVEA.L   (A0),A0
        MOVEQ     #3,D2
        AND.B     prJob+bJDocLoop(A0),D2
        ANDI.B    #$FC,PrintVars+bDocLoop
        OR.B      D2,PrintVars+bDocLoop
PrGlue.getPDEF:
        CLR.L     -(SP)
        MOVE.L    #'PDEF',-(SP)
        MOVE.W    D2,-(SP)
        _GetResource
        MOVE.L    (SP)+,D0
        BNE.S     PrGlue.havePDEF
        MOVE.W    #resNotFound,PrintErr
        BRA.W     PrGlue.abort
        ; Copy the arguments and the space for the result, because the routine in the 'PDEF' removes
        ; them.
PrGlue.havePDEF:
        MOVEA.L   D0,A4                         ; A4 = the 'PDEF'
        MOVEA.L   A4,A0
        _HLock
        LEA       prArgs(A6),A0
        MOVEQ     #7,D0
        AND.B     prFuncByt(A6),D0
        ADD.B     prParmByt(A6),D0
        SUBA.W    D0,SP
        MOVEA.L   SP,A1
        _BlockMove
        ; _BlockMove gives 0 in D0. Thus D0.W is the offset after the MOVE.B.
        MOVE.B    prCodeOfs(A6),D0
        ANDI.B    #$7F,D0                       ; without the unlock bit
        MOVEA.L   (A4),A0
        JSR       0(A0,D0.W)                    ; the routine of the printer
        MOVE.B    prCodeOfs(A6),D0
        BPL.S     PrGlue.locked                 ; bit 7 = 0: keep the lock
        MOVEA.L   A4,A0
        _HUnlock
PrGlue.locked:
        BRA.W     PrResultExit
        ; Selectors 16 and higher. Make a parameter block for the driver on the stack, and go to the
        ; routine for the selector.
PrGlue.lowLevel:
        SUBA.W    #ioQElSize,SP
        LEA       PrDriverName(PC),A0           ; the name '.Print'
        MOVE.L    A0,ioNamePtr(SP)
        MOVE.W    #-3,ioRefNum(SP)              ; iPrDrvrRef: the fixed number of .Print
        CLR.B     ioPermssn(SP)
        MOVEA.L   SP,A0                         ; A0 = the parameter block
        MOVEQ     #0,D0                         ; no error
        BCLR      #4,D1                         ; selector - 16
        ADD.W     D1,D1                         ; 2 bytes for each offset
        MOVE.W    PrJumpTable(PC,D1.W),D1
PrJump:
        JMP       PrJumpTable(PC,D1.W)
PrJumpTable:
        ; The offsets from the start of this table, for selectors 16 to 31. Apple's source has the
        ; names (PrGlue.a:389-404).
        DC.W      PrDrvrOpenCall-PrJumpTable    ; 16: PrDrvrOpen
        DC.W      PrDrvrCloseCall-PrJumpTable   ; 17: PrDrvrClose
        DC.W      PrDrvrDCECall-PrJumpTable     ; 18: PrDrvrDCE
        DC.W      PrDrvrVersCall-PrJumpTable    ; 19: PrDrvrVers
        DC.W      PrCtlCallCall-PrJumpTable     ; 20: PrCtlCall
        DC.W      PrPurgeCall-PrJumpTable       ; 21: PrPurge
        DC.W      PrNoPurgeCall-PrJumpTable     ; 22: PrNoPurge
        DC.W      PrErrorCall-PrJumpTable       ; 23: PrError
        DC.W      PrSetErrorCall-PrJumpTable    ; 24: PrSetError
        DC.W      PrOpenCall-PrJumpTable        ; 25: PrOpen
        DC.W      PrCloseCall-PrJumpTable       ; 26: PrClose
        DC.W      PrBadSelector-PrJumpTable     ; 27: no such call
        DC.W      PrBadSelector-PrJumpTable     ; 28: no such call
        DC.W      PrBadSelector-PrJumpTable     ; 29: no such call
        DC.W      PrBadSelector-PrJumpTable     ; 30: no such call
        DC.W      PrBadSelector-PrJumpTable     ; 31: no such call
PrBadSelector:
        ; This is a bug: the parameter block is still on the stack here. The exit takes A3 and A4
        ; from it, and not the values of the program. The error exit for a 'PDEF' that is not there
        ; is correct, because it has no parameter block.
        MOVE.W    #paramErr,PrintErr
PrGlue.abort:
        MOVEQ     #0,D1                         ; no function result
        MOVE.B    prParmByt(A6),D1
        BRA.W     PrExit
PrOpenCall:
        ; PrOpen: opens the driver and the printer file.
        MOVE.L    #-$80000000,-(SP)             ; selector 16: PrDrvrOpen
        _PrGlue
        ; This is a bug: this branch never occurs. PrDrvrOpen has no function result, and PrGlue
        ; then ends with the condition code EQ. Thus an error of the driver is lost: the code below
        ; puts the result of the printer file in PrintErr. Apple corrected this later.
        BNE.S     PrGlue.exit
        MOVEQ     #0,D1                         ; D1 = 0: PrOpen
        BRA.S     PrGlue.printerFile
PrCloseCall:
        ; PrClose: closes the driver and the printer file. To get the number of the file, it opens
        ;          the file again. There is a fault if the file has a lock: this opens a second copy,
        ;          and only that copy closes.
        MOVE.L    #-$78000000,-(SP)             ; selector 17: PrDrvrClose
        _PrGlue
        MOVEQ     #1,D1                         ; D1 = 1: PrClose
        ; String -8192 of the system file is the name of the current printer file.
PrGlue.printerFile:
        SUBQ.W    #4,SP
        MOVE.W    #-$2000,-(SP)
        _GetString
        MOVE.L    (SP)+,D0
        BNE.S     PrGlue.haveName               ; there is a name
        MOVE.W    #resNotFound,D0
        BRA.S     PrGlue.exit
PrGlue.haveName:
        MOVEA.L   D0,A1                         ; A1 = the name
        BSR.W     PrGetDefVol                   ; D0 = the default volume
        SWAP      D1                            ; D1 = the flag in the high word, the volume in the low word
        MOVE.W    D0,D1
        SUBQ.W    #2,SP                         ; for the number of the file
        MOVEA.L   A1,A0
        _HLock
        MOVE.L    (A1),-(SP)
        CLR.W     -(SP)                         ; the default volume. ORFCommon changes it to the startup disk
        CLR.B     -(SP)
        _OpenRFPerm
        MOVEA.L   A1,A0
        _HUnlock
        MOVE.W    D1,D0                         ; the default volume of the program
        SWAP      D1                            ; D1 = the flag again
        BSR.W     GoSetVol                      ; set it again. A fault: a default directory from _HSetVol becomes the root
        MOVE.W    (SP)+,D0                      ; the number of the file
        TST.W     ResErr
        BNE.S     PrGlue.result
        TST.W     D1                            ; PrOpen?
        BEQ.S     PrGlue.result                 ; yes: keep the file open
        MOVE.W    D0,-(SP)
        _CloseResFile
PrGlue.result:
        MOVE.W    ResErr,D0
PrGlue.exit:
        BRA.W     PrLowExit
PrDrvrOpenCall:
        ; PrDrvrOpen: opens the driver .Print.
        _Open
        BRA.S     PrLowExit
PrDrvrCloseCall:
        ; PrDrvrClose: closes the driver .Print.
        _Close
        BRA.S     PrLowExit
PrDrvrDCECall:
        ; PrDrvrDCE: gives the handle of the device control entry of the driver.
        BSR.S     PrGetDCEHandle
        ADDA.W    #ioQElSize-4,SP               ; keep 4 bytes for the result
        MOVE.L    A0,(SP)
        BRA.S     PrResultExit
PrDrvrVersCall:
        ; PrDrvrVers: gives the version of the driver. This is the low byte of the queue flags in
        ;             the device control entry.
        BSR.S     PrGetDCEHandle
        MOVEA.L   (A0),A0
        MOVEQ     #0,D0
        MOVE.B    dCtlQueue+1(A0),D0
        ADDA.W    #ioQElSize-2,SP               ; keep 2 bytes for the result
        MOVE.W    D0,(SP)
        BRA.S     PrResultExit
PrCtlCallCall:
        ; PrCtlCall: gives a control call with 3 longs to the driver.
        MOVE.L    prArgs(A6),csParam+8(A0)      ; lParam3
        MOVE.L    prArgs+4(A6),csParam+4(A0)    ; lParam2
        MOVE.L    prArgs+8(A6),csParam(A0)      ; lParam1
        MOVE.W    prArgs+12(A6),csCode(A0)      ; iWhichCtl
        _Control
        BRA.S     PrLowExit
PrPurgeCall:
        ; PrPurge: permits a purge of the driver.
        BSR.S     PrGetDCEHandle
        MOVEA.L   (A0),A0
        BTST      #dRAMBased,dCtlFlags+1(A0)
        BEQ.S     PrLowExit                     ; dCtlDriver is a pointer: no handle
        MOVEA.L   (A0),A0                       ; dCtlDriver
        _HPurge
        BRA.S     PrLowExit
PrNoPurgeCall:
        ; PrNoPurge: prevents a purge of the driver.
        BSR.S     PrGetDCEHandle
        MOVEA.L   (A0),A0
        BTST      #dRAMBased,dCtlFlags+1(A0)
        BEQ.S     PrLowExit                     ; dCtlDriver is a pointer: no handle
        MOVEA.L   (A0),A0                       ; dCtlDriver
        _HNoPurge
        BRA.S     PrLowExit

;---------------------------------------------------------------------------------------------------
; PrGetDCEHandle                                                                            $01298A
;
; Gets the handle of the device control entry of the driver .Print. The Device Manager answers
; status call 1 itself. There is no check of an error: if the unit table has no entry for .Print,
; A0 is the data that the stack had there before.
;
; Name:  ours, GetDCEHandle in PrGlue.a:482
; In:    A0  the parameter block
; Out:   A0  the handle
; Uses:  D0, A0
; Apple: Libs/InterfaceSrcs/PrGlue.a:482-523
;---------------------------------------------------------------------------------------------------
PrGetDCEHandle:
        MOVE.W    #1,csCode(A0)
        _Status
        MOVEA.L   csParam(A0),A0
        RTS
PrErrorCall:
        ; PrError: gives PrintErr to the program.
        ADDA.W    #ioQElSize-2,SP               ; keep 2 bytes for the result
        MOVE.W    PrintErr,(SP)
        BRA.S     PrResultExit
PrSetErrorCall:
        ; PrSetError: puts the argument of the program in PrintErr.
        MOVE.W    prArgs(A6),D0
PrLowExit:
        ; The exit of the calls without a function result. D0.W is the new value of PrintErr.
        ADDA.W    #ioQElSize,SP
        MOVE.W    D0,PrintErr
PrResultExit:
        ; In Apple's source this is GlueOut (PrintGlue.a:546).
        ; The exit of the calls that can have a function result. The result is at the top of the
        ; stack. Copy it to its position after the arguments.
        MOVEQ     #0,D1
        MOVE.B    prParmByt(A6),D1              ; D1 = length of the arguments
        MOVEQ     #7,D0
        AND.B     prFuncByt(A6),D0
        BEQ.S     PrExit                        ; no function result
        MOVE.W    D0,D2
        MOVEA.L   SP,A0
        LEA       prArgs(A6,D1.W),A1
        _BlockMove
        ADDA.W    D2,SP                         ; remove it from here
PrExit:
        MOVEM.L   (SP)+,A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0                      ; return address
        ADDA.L    D1,SP                         ; remove the arguments
        ADDQ.W    #4,SP                         ; and the long
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; PrGetDefVol                                                                               $0129D6
;
; Gives the number of the default volume, with volume number 0 in GoSetVol. This changes nothing,
; because 0 is the default volume.
;
; Name:  ours, GetDefDrive in PrGlue.a:531
; In:    none
; Out:   D0.W  the volume or the working directory
; Uses:  D0, A0, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: Libs/InterfaceSrcs/PrGlue.a:531-532
;
;---------------------------------------------------------------------------------------------------
PrGetDefVol:
        MOVEQ     #0,D0

;---------------------------------------------------------------------------------------------------
; GoSetVol                                                                                  $0129D8
;
; Sets the default volume, and gives its number back. There is no check of an error.
;
; In:    D0.W  the volume or the working directory. 0 = no change.
; Out:   D0.W  the default volume
; Uses:  D0, A0, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: Libs/InterfaceSrcs/PrGlue.a:533-542
;---------------------------------------------------------------------------------------------------
GoSetVol:
        SUBA.W    #ioVQElSize,SP
        MOVEA.L   SP,A0
        MOVE.W    D0,ioVRefNum(A0)
        CLR.L     ioVNPtr(A0)                   ; no name
        _SetVol
        _GetVol
        MOVE.W    ioVRefNum(A0),D0
        ADDA.W    #ioVQElSize,SP
        RTS
PrDriverName:
        DC.B      6,'.Print'                    ; the name of the printer driver
        DC.B      $20                           ; makes the length even, not part of the name
