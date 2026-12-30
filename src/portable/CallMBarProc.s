; CallMBarProc.s
; Calls the definition routine of the menu bar (MBDF)
; $015EEC-$015F7A
;
; The start of GetPID.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; CallMBarProc                                                                              $015EEC
;
; Calls the definition routine of the menu bar (MBDF). It is CALLMBARPROC of the Menu Manager in C.
;
; For some calls the MBDF writes no result. D0 is then the value that the stack had before the call.
; MBDF 0 gives 0 for message 13 if the first menu is not the Apple menu, or while a menu title is
; highlighted.
;
; Name:  Apple, NotificationMgr.c:566 (NMCallMBarProc)
; In:    4(SP).L  message, in the low word
;        8(SP).L  parameter 1, in the low word
;        $C(SP).L  parameter 2
; Out:   D0.L  the result of the MBDF, or 0: no menu list or no MBDF
; Uses:  D0, A0, and what the grafProcs of the port and an MBDF of a program change
; Apple: Toolbox/NotificationMgr/NotificationMgr.c:563-590
;---------------------------------------------------------------------------------------------------
CallMBarProc:
        LINK.W    A6,#0
        MOVEM.L   D5-D7/A3-A4,-(SP)
        MOVEA.L   MenuList,A3
        MOVE.L    A3,D0
        BEQ.S     CallMBarProc.noList           ; no menu list
        MOVEA.L   (A3),A4
        MOVE.L    A4,D0
        BEQ.S     CallMBarProc.noList           ; purged
        MOVE.W    mbResID(A4),D7                ; D7 = the resource number of the MBDF
        BRA.S     CallMBarProc.haveID
CallMBarProc.noList:
        MOVEQ     #0,D0
        BRA.S     CallMBarProc.done
CallMBarProc.haveID:
        MOVE.W    #MapTrue,RomMapInsert         ; also look in the resources of the ROM
        SUBQ.L    #4,SP
        MOVE.L    #'MBDF',-(SP)
        MOVE.W    D7,-(SP)
        _GetResource
        MOVEA.L   (SP)+,A3
        MOVE.L    A3,D0
        BEQ.S     CallMBarProc.noMBDF           ; no such resource
        MOVE.L    A3,-(SP)
        JSR       HGetState_0173B0(PC)
        MOVE.W    D0,D5                         ; D5 = the state of the handle
        MOVE.L    A3,-(SP)
        JSR       HLock_01736C(PC)
        SUBQ.L    #4,SP                         ; space for the result
        MOVEQ     #7,D0                         ; the variant: the low 3 bits
        AND.W     D7,D0
        MOVE.W    D0,-(SP)
        MOVE.W    $A(A6),-(SP)                  ; message
        MOVE.W    $E(A6),-(SP)                  ; parameter 1
        MOVE.L    $10(A6),-(SP)                 ; parameter 2
        MOVEA.L   (A3),A0
        JSR       (A0)
        MOVE.L    (SP)+,D6
        EXT.L     D5
        MOVE.L    D5,-(SP)
        MOVE.L    A3,-(SP)
        JSR       HSetState_0173B8(PC)          ; the state of the handle from HGetState
        MOVE.L    D6,D0
        LEA       $10(SP),SP                    ; the arguments of the 3 calls
        BRA.S     CallMBarProc.done
CallMBarProc.noMBDF:
        MOVEQ     #0,D0
CallMBarProc.done:
        MOVEM.L   -$14(A6),D5-D7/A3-A4
        UNLK      A6
        RTS
        DC.B      $80+12,'CallMBarProc',0       ; the name of the routine for MacsBug
        DC.W      0                             ; the size of the constants after the name
