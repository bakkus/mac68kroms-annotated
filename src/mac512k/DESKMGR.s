; DESKMGR.s
; Desk Manager
; $00EF2A-$00F20E
;
; A desk accessory is a driver. OpenDeskAcc calls _Open with the
; name, and CloseDeskAcc calls _Close. The window keeps the driver
; reference number in windowKind. The number is negative.
; TEXTEDIT_CONT_2 turns it into a unit-table slot and returns the
; device control entry.
;
; TEXTEDIT_CONT_4 sends that driver an immediate _Control. The code
; in D0 is an event, a time slice, the cursor, a menu choice, or an
; Edit command.
;
; SystemEvent sees an event before the application does. The type
; selects the path:
;
;     null, mouse-down       the application keeps the event
;     mouse-up and the keys  the front accessory, if its mask has
;                            this type
;     update, activate       the accessory that owns the window
;     a new disk             _MountVol, and the application as well
;     type 9 and above       the application
;
; A mouse-down stays with the application, which calls SystemClick
; for a system window. SystemTask gives time to drivers that ask
; for it. SystemMenu delivers a menu choice, and SysEdit an Edit
; command.
;
; SYSEVT_KEYEVENT and SystemTask do not test for no front window.
; The search then reads windowKind from address $6C.
;
; Doc:   Inside Macintosh Vol I, The Desk Manager
; Apple: Toolbox/DeskMgr/DeskMgr.a
;---------------------------------------------------------------------------------------------------
; SystemEvent                                                                               $00EF2A
;
; FUNCTION SystemEvent (theEvent: EventRecord): BOOLEAN. Gives the
; event to a desk accessory, or mounts a disk. The result stays 0
; until a path marks the event used.
;
; The saved port is restored on every path. Types 0 to 8 index
; SYSEVT_DISPATCH, whose words are offsets from the table. Types 0
; and 1 go to SYSEVT_RESTORE. Types 2 to 5 go to SYSEVT_KEYEVENT.
; Types 6 and 8 go to SYSEVT_ACTIVATE. Type 7 goes to
; SYSEVT_DISKEVT.
;
; In:    4(SP).L  the event
; Out:   8(SP).B  1 when the system used the event
; Uses:  D0, D1, A0, A1. A3 is saved
; Doc:   Inside Macintosh Vol I, The Desk Manager, SystemEvent
; Apple: Toolbox/DeskMgr/DeskMgr.a
;---------------------------------------------------------------------------------------------------
SystemEvent:
        MOVE.L    A3,-(SP)
        MOVEA.L   8(SP),A3                  ; the event
        CLR.W     $C(SP)                    ; the application keeps it
        SUBQ.W    #4,SP                     ; the saved port
        MOVE.L    SP,-(SP)
        _GetPort
        MOVE.W    (A3),D0                   ; evtNum, the type
        CMPI.W    #9,D0
        BCC.S     SYSEVT_RESTORE            ; type 9 and above
        ADD.W     D0,D0
        LEA       SYSEVT_DISPATCH(PC),A0
        ADDA.W    0(A0,D0.W),A0
        JMP       (A0)
SYSEVT_DISPATCH:
        DC.W      $0016,$0016,$001E,$001E,$001E,$001E,$0072,$007E
        DC.W      $0072                     ; type 8, the same target as type 6
;---------------------------------------------------------------------------------------------------
; SYSEVT_HANDLED                                                                            $00EF60
;
; SYSEVT_HANDLED marks the event used. SYSEVT_RESTORE puts the port
; back and returns, and the event pointer is removed. A path that
; branches to SYSEVT_RESTORE leaves the result 0.
;
; In:    the stack from SystemEvent. $10(SP).B is the result
; Out:   to the caller of SystemEvent. A3 is restored
; Uses:  A3
;---------------------------------------------------------------------------------------------------
SYSEVT_HANDLED:
        ADDQ.B    #1,$10(SP)                ; the system used the event
SYSEVT_RESTORE:
        _SetPort
        MOVEA.L   (SP)+,A3
        MOVE.L    (SP)+,(SP)                ; drop the event pointer
        RTS
;---------------------------------------------------------------------------------------------------
; SYSEVT_KEYEVENT                                                                           $00EF6C
;
; Mouse-up, key-down, key-up and auto-key. The front window gets
; the event when it belongs to a desk accessory and dCtlEMask has
; a bit for this type. FrontWindow is not tested for no window.
;
; In:    A3.L  the event
; Out:   SYSEVT_HANDLED, or SYSEVT_RESTORE when the application
;        keeps the event
; Uses:  D0, D1, A0, A1
;---------------------------------------------------------------------------------------------------
SYSEVT_KEYEVENT:
        SUBQ.W    #4,SP
        _FrontWindow
        MOVEA.L   (SP)+,A0
        BSR.S     TEXTEDIT_CONT_2
        BNE.S     SYSEVT_RESTORE            ; not a desk accessory
        MOVE.W    (A3),D0
        MOVE.W    dCtlEMask(A1),D1
        BTST.L    D0,D1
        BEQ.S     SYSEVT_RESTORE            ; this type is not in the mask
        BSR.S     TEXTEDIT_CONT_3
        BRA.S     SYSEVT_HANDLED
;---------------------------------------------------------------------------------------------------
; TEXTEDIT_CONT_2                                                                           $00EF84
;
; Finds the driver that owns a window. windowKind holds the driver
; reference number, and a desk accessory's number is negative. The
; unit number is that word with the bits inverted.
;
; In:    A0.L  the window
; Out:   Z set when the window belongs to a driver
;        A0.L  handle of its device control entry. A1.L  the entry
;        D0.W  0, or -1 when windowKind is positive
; Uses:  D0, A0, A1
; Apple: Toolbox/DeskMgr/DeskMgr.a
;---------------------------------------------------------------------------------------------------
TEXTEDIT_CONT_2:
        MOVE.W    windowKind(A0),D0
        BPL.S     TEXTEDIT_ERR              ; a window of the application
        NOT.W     D0                        ; the unit number
        ASL.W     #2,D0
        MOVEA.L   UTableBase,A0
        MOVEA.L   0(A0,D0.W),A0             ; its slot in the unit table
        MOVEA.L   (A0),A1
        MOVEQ     #0,D0                     ; Z set
        RTS
TEXTEDIT_ERR:
        MOVEQ     #-1,D0                    ; Z clear
        RTS
;---------------------------------------------------------------------------------------------------
; TEXTEDIT_CONT_3                                                                           $00EFA0
;
; TEXTEDIT_CONT_3 sends accEvent, code 64. TEXTEDIT_CONT_4 builds a
; parameter block and calls _Control with bit 9 set, so the driver
; is called even when it is busy. ioRefNum, csCode and csParam are
; written. The rest of the block is left as it was. DA_ACCRUN_ENTRY
; sends accRun, code 65, through the same block. A3 is csParam.
; Callers that pass an event or a menu result set A3 first.
;
; In:    D0.W  the control code, at TEXTEDIT_CONT_4
;        A1.L  the device control entry
;        A3.L  csParam
; Out:   D0.W  the result of _Control. No caller reads it
; Uses:  D0, A0
; Apple: Toolbox/DeskMgr/DeskMgr.a
;---------------------------------------------------------------------------------------------------
TEXTEDIT_CONT_3:
        MOVEQ     #64,D0                    ; accEvent
TEXTEDIT_CONT_4:
        LINK.W    A6,#-$20                  ; the parameter block
        LEA       ioRefNum-sdcPB(A6),A0
        MOVE.W    dCtlRefNum(A1),(A0)+      ; ioRefNum
        MOVE.W    D0,(A0)+                  ; csCode
        MOVE.L    A3,(A0)                   ; csParam
        LEA       -sdcPB(A6),A0
        DC.W      $A204                     ; _Control, immediate
        UNLK      A6
        RTS
DA_ACCRUN_ENTRY:
        MOVEQ     #65,D0                    ; accRun
        BRA.S     TEXTEDIT_CONT_4
;---------------------------------------------------------------------------------------------------
; SYSEVT_ACTIVATE                                                                           $00EFC0
;
; Update and activate. The window is in the message, so it does
; not have to be in front, and dCtlEMask is not checked.
;
; In:    A3.L  the event
; Out:   SYSEVT_HANDLED, or SYSEVT_RESTORE for an application window
; Uses:  D0, A0, A1
;---------------------------------------------------------------------------------------------------
SYSEVT_ACTIVATE:
        MOVEA.L   evtMessage(A3),A0         ; the window
        BSR.S     TEXTEDIT_CONT_2
        BNE.S     SYSEVT_RESTORE            ; not a desk accessory
        BSR.S     TEXTEDIT_CONT_3
        BRA.S     SYSEVT_HANDLED
;---------------------------------------------------------------------------------------------------
; SYSEVT_DISKEVT                                                                            $00EFCC
;
; Mounts the disk in the drive given by the low word of the
; message. The result of _MountVol is written into the high word,
; and the event still goes to the application.
;
; In:    A3.L  the event
; Out:   SYSEVT_RESTORE, with the result still 0
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
SYSEVT_DISKEVT:
        SUBA.W    #$0018,SP                 ; a parameter block
        MOVEA.L   SP,A0
        MOVE.W    evtMessage+2(A3),ioDrvNum(A0)  ; the drive
        _MountVol
        ADDA.W    #$0018,SP
        MOVE.W    D0,evtMessage(A3)         ; the application reads this
        BRA.S     SYSEVT_RESTORE
;---------------------------------------------------------------------------------------------------
; SystemClick                                                                               $00EFE4
;
; PROCEDURE SystemClick (theEvent: EventRecord; theWindow: WindowPtr).
; A click in a desk-accessory window. The window definition returns
; the part under the mouse. No part does nothing. The title bar
; drags the window, inside screenBits.bounds. The close box tracks
; the mouse and then calls CloseOrnHook, or CloseDeskAcc when that
; hook is empty. Any other part is sent to the accessory when its
; window is in front, and SelectWindow when it is not.
;
; A zero window is a click on the desktop. DeskHook is called with
; D0 set to -1. The port is WMgrPort, the clip is GrayRgn, and
; ClipAbove is given 0 so every window leaves the clip. Painting
; enters the same hook with D0 clear.
;
; D3 keeps the device control entry across calls that can move an
; unlocked block. The variation code stays in the high byte of the
; handle passed to _LoadResource.
;
; In:    4(SP).L  the window, or 0. 8(SP).L  the event
;        A5.L  points at the QuickDraw globals, for the drag limit
; Out:   none. Both arguments are removed
; Uses:  D0-D2, A0, A1, and the window definition, DeskHook and
;        CloseOrnHook. D3, D4, A3 and A4 are saved
; Doc:   Inside Macintosh Vol I, The Desk Manager, SystemClick
; Apple: Toolbox/DeskMgr/DeskMgr.a
;---------------------------------------------------------------------------------------------------
SystemClick:
        MOVEM.L   D0/D3-D4/A3-A4,-(SP)      ; D0's slot holds the port
        MOVE.L    SP,-(SP)
        _GetPort
        MOVEA.L   $18(SP),A4                ; the window
        MOVE.L    $1C(SP),D4                ; the event
        MOVE.L    A4,D0
        BEQ.W     SYSTEMCLICK_EMPTY         ; no window
        MOVEA.L   D0,A0
        BSR.S     TEXTEDIT_CONT_2
        BNE.S     SYSTEMCLICK_EXIT          ; not a desk accessory
        MOVE.L    A1,D3                     ; the device control entry
        MOVEQ     #0,D0
        MOVE.B    windowDef(A4),D0          ; the variation in the high byte
        CLR.L     -(SP)                     ; the part
        MOVE.W    D0,-(SP)
        MOVE.L    A4,-(SP)
        MOVE.W    #1,-(SP)                  ; wHit
        MOVEA.L   D4,A0
        MOVE.L    evtMouse(A0),-(SP)
        MOVEA.L   windowDef(A4),A0
        BSET.B    #7,(A0)                   ; lock. The variation byte remains
        MOVE.L    A0,-(SP)
        _LoadResource
        MOVEA.L   (A0),A0
        JSR       (A0)
        MOVEA.L   windowDef(A4),A0
        BCLR.B    #7,(A0)                   ; unlock it
        MOVE.L    (SP)+,D0
        BEQ.S     SYSTEMCLICK_EXIT          ; in no part
        SUBQ.W    #2,D0
        BEQ.S     SYSTEMCLICK_OK            ; in the title bar
        SUBQ.W    #2,D0
        BEQ.S     SYSTEMCLICK_OK_2          ; in the close box
        CLR.L     -(SP)
        _FrontWindow
        MOVE.L    (SP)+,D0
        CMP.L     A4,D0
        BNE.S     SYSTEMCLICK_NO            ; behind the front window
        MOVEA.L   D4,A3                     ; the event, passed as csParam
        MOVEA.L   D3,A1
        BSR.W     TEXTEDIT_CONT_3
SYSTEMCLICK_EXIT:
        _SetPort
        MOVEM.L   (SP)+,D3-D4/A3-A4
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP                     ; the window and the event
        JMP       (A0)
SYSTEMCLICK_EMPTY:
        TST.L     DeskHook
        BEQ.S     SYSTEMCLICK_EXIT          ; no hook
        MOVE.L    WMgrPort,-(SP)
        _SetPort
        MOVE.L    GrayRgn,-(SP)
        _SetClip
        CLR.L     -(SP)                     ; every window comes out of the clip
        _ClipAbove
        MOVEA.L   D4,A0                     ; the event
        MOVEA.L   DeskHook,A1
        MOVEQ     #-1,D0                    ; a click. Painting passes 0
        JSR       (A1)
        BRA.S     SYSTEMCLICK_EXIT
SYSTEMCLICK_NO:
        MOVE.L    A4,-(SP)
        _SelectWindow
        BRA.S     SYSTEMCLICK_EXIT
SYSTEMCLICK_OK:
        MOVE.L    A4,-(SP)
        MOVEA.L   D4,A0
        MOVE.L    evtMouse(A0),-(SP)
        MOVEA.L   (A5),A0                   ; the QuickDraw globals
        PEA       screenBits+bounds(A0)     ; where the window may go
        _DragWindow
        BRA.S     SYSTEMCLICK_EXIT
SYSTEMCLICK_OK_2:
        CLR.W     -(SP)
        MOVE.L    A4,-(SP)
        MOVEA.L   D4,A0
        MOVE.L    evtMouse(A0),-(SP)
        _TrackGoAway
        TST.B     (SP)+
        BEQ.S     SYSTEMCLICK_EXIT          ; released outside the box
        MOVEA.L   D3,A1
        MOVE.L    CloseOrnHook,D0
        BNE.S     SYSTEMCLICK_OK_3          ; a hook closes it
        MOVE.W    dCtlRefNum(A1),-(SP)
        _CloseDeskAcc
        BRA.S     SYSTEMCLICK_EXIT
SYSTEMCLICK_OK_3:
        MOVEA.L   D0,A0
        JSR       (A0)                      ; A1 is still the device control entry
        BRA.S     SYSTEMCLICK_EXIT
;---------------------------------------------------------------------------------------------------
; SystemTask                                                                                $00F0BA
;
; PROCEDURE SystemTask. Gives time to the desk accessories and to
; other drivers. Bit 7 of TaskLock makes a nested call return at
; once. The front accessory is sent accCursor, code 66, unless it
; is busy. There is no test for no front window.
;
; Each slot of the unit table is then checked. The driver must be
; open, must want time, and must not be busy: bits 5 and 13 of
; dCtlFlags set, and bit 7 clear. A dCtlDelay of 0 runs on every
; call. Any other delay waits until that many ticks after
; dCtlCurTicks.
;
; In:    TaskLock bit 7 set while a call is running
; Out:   none
; Uses:  D0-D2, A0, A1. D3 and A3 are saved
; Doc:   Inside Macintosh Vol I, The Desk Manager, SystemTask
; Apple: Toolbox/DeskMgr/DeskMgr.a
;---------------------------------------------------------------------------------------------------
SystemTask:
        MOVEM.L   D3/A3,-(SP)
        BSET.B    #7,TaskLock
        BNE.W     SYSTEMTASK_CONT           ; a call is already running
        SUBQ.W    #4,SP
        MOVE.L    SP,-(SP)
        _GetPort
        CLR.L     -(SP)
        _FrontWindow
        MOVEA.L   (SP)+,A0
        BSR.W     TEXTEDIT_CONT_2
        BNE.S     SYSTEMTASK_SKIP           ; not a desk accessory
        BTST.B    #7,dCtlFlags+1(A1)        ; drvrActive
        BNE.S     SYSTEMTASK_SKIP
        MOVEQ     #66,D0                    ; accCursor
        BSR.W     TEXTEDIT_CONT_4
SYSTEMTASK_SKIP:
        MOVEA.L   UTableBase,A3
        MOVE.W    UnitNtryCnt,D3            ; how many slots
SYSTEMTASK_LOOP:
        MOVE.L    (A3)+,D0
        BEQ.S     SYSTEMTASK_SKIP_2         ; an empty slot
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A1
        MOVE.W    dCtlFlags(A1),D0
        ANDI.W    #$20A0,D0                 ; bits 13, 7 and 5
        CMPI.W    #$2020,D0                 ; wants time, is open, is not busy
        BNE.S     SYSTEMTASK_SKIP_2
        MOVEQ     #0,D0
        MOVE.W    dCtlDelay(A1),D0
        BEQ.S     SYSTEMTASK_EMPTY          ; every call
        ADD.L     dCtlCurTicks(A1),D0
        CMP.L     Ticks,D0
        BGT.S     SYSTEMTASK_SKIP_2         ; not yet
        MOVE.L    Ticks,dCtlCurTicks(A1)
SYSTEMTASK_EMPTY:
        BSR.W     DA_ACCRUN_ENTRY
SYSTEMTASK_SKIP_2:
        SUBQ.W    #1,D3
        BGT.S     SYSTEMTASK_LOOP
        _SetPort
        CLR.B     TaskLock
SYSTEMTASK_CONT:
        MOVEM.L   (SP)+,D3/A3
        RTS
;---------------------------------------------------------------------------------------------------
; SystemMenu                                                                                $00F132
;
; PROCEDURE SystemMenu (menuResult: LONGINT). Gives the selection
; to the open driver whose dCtlMenu matches the menu number. When
; MBarEnable is not 0, that value is the number used for the
; search, and the driver still receives the original result.
;
; In:    4(SP).L  the menu number in the high word, the item in the
;        low word
;        MBarEnable  0, or the menu owned by one desk accessory
; Out:   none. The argument is removed. No driver is called when
;        none owns the menu
; Uses:  D0-D2, A0, A1. A2 and A3 are saved
; Doc:   Inside Macintosh Vol I, The Desk Manager, SystemMenu
; Apple: Toolbox/DeskMgr/DeskMgr.a
;---------------------------------------------------------------------------------------------------
SystemMenu:
        MOVEM.L   A2-A3,-(SP)
        MOVE.L    $C(SP),D1
        SWAP      D1                        ; the menu number
        MOVE.W    MBarEnable,D0
        BEQ.S     SYSTEMMENU_EMPTY          ; the application owns the bar
        MOVE.W    D0,D1                     ; one accessory owns every menu
SYSTEMMENU_EMPTY:
        MOVEA.L   UTableBase,A2
        MOVE.W    UnitNtryCnt,D2
SYSTEMMENU_LOOP:
        MOVE.L    (A2)+,D0
        BEQ.S     SYSTEMMENU_SKIP           ; an empty slot
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A1
        BTST.B    #5,dCtlFlags+1(A1)        ; dOpened
        BEQ.S     SYSTEMMENU_SKIP
        CMP.W     dCtlMenu(A1),D1
        BNE.S     SYSTEMMENU_SKIP
        MOVEA.L   $C(SP),A3                 ; the original result, for csParam
        MOVEQ     #67,D0                    ; accMenu
        BSR.W     TEXTEDIT_CONT_4
        BRA.S     SYSTEMMENU_DONE
SYSTEMMENU_SKIP:
        SUBQ.W    #1,D2
        BGT.S     SYSTEMMENU_LOOP
SYSTEMMENU_DONE:
        MOVEM.L   (SP)+,A2-A3
        MOVE.L    (SP)+,(SP)                ; drop the menu result
        RTS
;---------------------------------------------------------------------------------------------------
; SysEdit                                                                                   $00F17A
;
; FUNCTION SystemEdit (editCmd: INTEGER): BOOLEAN. Gives an Edit
; command to the front desk accessory. The command is added to
; $44, so 0 becomes accUndo and the later commands follow it.
; 0 is Undo, 2 is Cut, 3 is Copy, 4 is Paste and 5 is Clear.
; The return drops the word argument at CLOSEDA_EPILOG.
;
; In:    4(SP).W  the command
; Out:   6(SP).B  1 when an accessory took it, else 0
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol I, The Desk Manager, SystemEdit
; Apple: Toolbox/DeskMgr/DeskMgr.a
;---------------------------------------------------------------------------------------------------
SysEdit:
        CLR.W     6(SP)                     ; the application handles it
        SUBQ.W    #8,SP                     ; the window, then the saved port
        PEA       4(SP)
        _GetPort
        _FrontWindow
        MOVE.L    (SP)+,D0
        BEQ.S     SYSEDIT_SKIP              ; no window
        MOVEA.L   D0,A0
        BSR.W     TEXTEDIT_CONT_2
        BNE.S     SYSEDIT_SKIP              ; not a desk accessory
        MOVE.W    8(SP),D0
        ADDI.W    #$0044,D0                 ; accUndo plus the command
        BSR.W     TEXTEDIT_CONT_4
        ADDQ.B    #1,$A(SP)                 ; an accessory took it
SYSEDIT_SKIP:
        _SetPort
        BRA.S     CLOSEDA_EPILOG
;---------------------------------------------------------------------------------------------------
; OpenDeskAcc                                                                               $00F1A8
;
; FUNCTION OpenDeskAcc (theAcc: Str255): INTEGER. Opens a desk
; accessory by name and brings its window to the front. The
; parameter block carries the name, a zero volume number, and
; zeros in the file-type word and in ioMix. The unit number is
; the reference number with the bits inverted. dCtlWindow, when
; the driver stored one, is selected and shown.
;
; In:    4(SP).L  the name
; Out:   8(SP).W  the driver reference number, or 0
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol I, The Desk Manager, OpenDeskAcc
; Apple: Toolbox/DeskMgr/DeskMgr.a
;---------------------------------------------------------------------------------------------------
OpenDeskAcc:
        CLR.W     8(SP)                     ; 0 when _Open fails
        SUBA.W    #$0020,SP                 ; a parameter block
        MOVE.L    $24(SP),ioNamePtr(SP)
        CLR.W     ioVRefNum(SP)
        CLR.W     ioFileType(SP)            ; ioFileType and ioPermssn
        CLR.L     ioMix(SP)
        MOVEA.L   SP,A0
        _Open
        BNE.S     OPENDESKACC_ERR
        MOVE.W    ioRefNum(SP),D0
        MOVE.W    D0,$28(SP)                ; the reference number
        NOT.W     D0                        ; the unit number
        ASL.W     #2,D0
        MOVEA.L   UTableBase,A1
        MOVEA.L   0(A1,D0.W),A1
        MOVEA.L   (A1),A1
        MOVE.L    dCtlWindow(A1),D0
        BEQ.S     OPENDESKACC_ERR           ; no window
        MOVE.L    D0,-(SP)
        MOVE.L    D0,-(SP)
        _SelectWindow
        _ShowWindow
OPENDESKACC_ERR:
        ADDA.W    #$0020,SP
        MOVE.L    (SP)+,(SP)                ; drop the name
        RTS
;---------------------------------------------------------------------------------------------------
; CloseDeskAcc                                                                              $00F1F4
;
; PROCEDURE CloseDeskAcc (refNum: INTEGER). Closes the driver.
; CLOSEDA_EPILOG also returns from SysEdit. The return address is
; taken off, and one argument word is dropped.
;
; In:    4(SP).W  the driver reference number
; Out:   none. D0.W keeps the result of _Close
; Uses:  D0, A0
; Doc:   Inside Macintosh Vol I, The Desk Manager, CloseDeskAcc
; Apple: Toolbox/DeskMgr/DeskMgr.a
;---------------------------------------------------------------------------------------------------
CloseDeskAcc:
        MOVE.W    4(SP),D0                  ; the reference number
        SUBA.W    #$001E,SP                 ; a parameter block
        MOVE.W    D0,ioRefNum(SP)
        MOVEA.L   SP,A0
        _Close
        ADDA.W    #$001E,SP
CLOSEDA_EPILOG:
        MOVEA.L   (SP)+,A0                  ; SysEdit returns here too
        ADDQ.W    #2,SP                     ; one word of arguments
        JMP       (A0)
