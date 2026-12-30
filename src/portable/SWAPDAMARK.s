; SWAPDAMARK.s
; Changes the mark of the item in the Apple menu that a mark record tells
; $01600C-$016100
;
; The start of GetPID.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SWAPDAMARK                                                                                $01600C
;
; Changes the mark of the item in the Apple menu that a mark record tells. The item is a program or
; a desk accessory:
;
;     nmMark     MultiFinder   item
;     negative   no            the desk accessory with this reference number
;     negative   yes           the same, if its driver is in the system heap, or if the program of
;                              the request is the current one. If not, the program of the request
;     positive   yes           the program of the request
;     positive   no            none: the Apple menu has no programs
;
; If the unit table has no driver for a negative nmMark, the item is that of a positive nmMark.
; If the driver is in the heap of a different program, the current program does not find it. The
; routine then marks the program (NotificationMgr.c:286-288).
;
; Name:  Apple, NotificationMgr.c:617 (SwapAppMark)
; In:    8(SP).L  the mark record
;        6(SP).W  the old mark
;        4(SP).W  the new mark
; Out:   none
; Uses:  D0-D2, A0, A1, and what _OSDispatch of MultiFinder changes
; Apple: Toolbox/NotificationMgr/NotificationMgr.c:276-312 and 613-629 (a later version for the
;        Application menu, as two routines)
;---------------------------------------------------------------------------------------------------
SWAPDAMARK:
        LINK.W    A6,#-$156
        MOVEM.L   D5-D7/A3-A4,-(SP)
        JSR       GetAppleMenu(PC)
        MOVEA.L   D0,A4                         ; A4 = the Apple menu
        MOVE.L    A4,D0
        BEQ.W     SWAPDAMARK.done               ; none: no work
        MOVEA.L   $C(A6),A0
        MOVE.W    nmxPID(A0),D5                 ; D5 = the program
        MOVEA.L   $C(A6),A0
        MOVE.W    nmxMark(A0),D6                ; D6 = nmMark
        BGE.S     SWAPDAMARK.noAccessory        ; not negative: no desk accessory
        MOVEA.L   UTableBase,A0
        MOVE.W    D6,D0
        NOT.W     D0                            ; the entry in the unit table: -1 - reference number
        EXT.L     D0
        ASL.L     #2,D0
        MOVE.L    0(A0,D0.L),D0
        BRA.S     SWAPDAMARK.haveDCE
SWAPDAMARK.noAccessory:
        MOVEQ     #0,D0
SWAPDAMARK.haveDCE:
        MOVEA.L   D0,A3                         ; A3 = the DCE handle, or 0
        CLR.W     D7                            ; D7 = the item number, 0 = none
        EXT.L     D5
        MOVEQ     #-1,D0
        CMP.L     D5,D0
        BEQ.S     SWAPDAMARK.accessory          ; no MultiFinder
        MOVE.L    A3,D0
        BEQ.S     SWAPDAMARK.program
        MOVEA.L   SysZone,A0                    ; is the driver in the system heap?
        MOVE.L    bkLim(A0),-(SP)               ; the end of the zone
        MOVE.L    SysZone,-(SP)
        MOVEA.L   (A3),A0
        MOVE.L    dCtlDriver(A0),-(SP)
        JSR       AddrInRange(PC)
        TST.B     D0
        LEA       $C(SP),SP
        BNE.S     SWAPDAMARK.program            ; yes: all programs can use it
        JSR       GetPID(PC)
        CMP.W     D5,D0
        BEQ.S     SWAPDAMARK.program            ; the request is from the current program
        MOVEQ     #0,D0
        MOVEA.L   D0,A3                         ; mark the program, not the desk accessory
SWAPDAMARK.program:
        MOVE.L    A3,D0
        BNE.S     SWAPDAMARK.accessory
        SUBQ.L    #4,SP                         ; space for the result
        MOVE.W    D5,-(SP)
        PEA       -swdInfo(A6)
        MOVEQ     #$17,D0                       ; selector 23: TWGetProcInfo (task.h:104). It fills a record about the program
        MOVE.W    D0,-(SP)
        _OSDispatch
        PEA       -swdName(A6)
        MOVE.L    A4,-(SP)
        JSR       FindItem(PC)
        MOVE.W    D0,D7
        LEA       $C(SP),SP
SWAPDAMARK.accessory:
        MOVE.L    A3,D0
        BEQ.S     SWAPDAMARK.haveItem           ; not a desk accessory
        MOVE.W    #MapTrue,RomMapInsert         ; also look in the resources of the ROM
        SUBQ.L    #4,SP
        MOVE.L    #'DRVR',-(SP)
        MOVE.W    D6,D0
        NOT.W     D0                            ; the ID of the resource is the entry in the unit table
        MOVE.W    D0,-(SP)
        _GetResource
        PEA       -swdID(A6)
        PEA       -swdType(A6)
        PEA       -swdDrvrName(A6)
        _GetResInfo
        PEA       -swdDrvrName(A6)              ; the item has the name of the driver
        MOVE.L    A4,-(SP)
        JSR       FindItem(PC)
        MOVE.W    D0,D7
        ADDQ.L    #8,SP
SWAPDAMARK.haveItem:
        TST.W     D7
        BEQ.S     SWAPDAMARK.done               ; not in the menu
        MOVE.L    A4,-(SP)
        MOVE.W    D7,-(SP)
        MOVE.L    8(A6),-(SP)                   ; the old mark and the new mark, as one long
        JSR       SWAPITEMMARKS(PC)
SWAPDAMARK.done:
        MOVEM.L   -$16A(A6),D5-D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        JMP       (A0)
        DC.B      $80+10,'SWAPDAMARK',0         ; the name of the routine for MacsBug
        DC.W      0                             ; the size of the constants after the name
