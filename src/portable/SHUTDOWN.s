; SHUTDOWN.s
; Shutdown Manager (Toolbox/ShutDownMgr/ShutDownMgr.a)
; $009374-$009540
;
; The Shutdown Manager stops the machine or starts it again. Before this, it calls the routines that
; are in its queue. Programs can add routines. The trap _ShutDown has a selector:
;
;     0    start the manager (INITSHUTDOWNMGR in INITSHUTDOWNMGR.s)
;     1    ShutPower: power off
;     2    ShutRestart: start again
;     3    ShutInstall: add a routine
;     4    ShutRemove: remove a routine
;
; THE QUEUE. ShutDwnQHdr points to its header. An element has 10 bytes: the link, a word with flags,
; and the address of the routine. The flags tell when to call the routine. CallRoutines uses the
; bits in this sequence:
;
;     bit 3         before the drivers get their last call
;     bit 2         before the volumes go. DoDrivers has this bit
;     bit 0 or 1    before the power goes off, or before a new start. DoUnmount has the 2 bits
;
; The manager puts DoDrivers and DoUnmount there at its start. DoDrivers sends goodBye to each
; driver with the flag dNeedGoodBye. DoUnmount ejects and removes all volumes, from the last to the
; first. CallCleanUp calls a routine and then removes it from the queue.
;
; THE END. ShutRestart jumps to StBoot in the ROM header, without a RESET instruction. ShutPower
; makes the screen white and calls _PowerOff. In this machine, that is a sleep, and the next start
; is new (POWEROFF in POWERMNGR.s). The tests of byte 8 of the ROM are for other machines.
;
; Switcher can keep more than one application open. If it operates, CallRoutines only ends the
; current application.
;
; FAULTS. ShutInstall has a fault.

;---------------------------------------------------------------------------------------------------
; SHUTDOWN                                                                                  $009374
;
; The start of the Shutdown Manager, as in its resource 'INIT' for older machines: a branch, the
; type and the ID of the resource, and a word that is possibly the version. The branch goes to
; ShutInit. No code of this ROM that calls this address was found. INITSHUTDOWNMGR calls _ShutDown
; with selector 0, which also goes to ShutInit.
;
; Map:   SHUTDOWN, and MEMMGREND, the end label of the module before
; In:    none
; Out:   ShutDwnQHdr  the queue of the routines
; Uses:  D0-D2, A0, A1
;---------------------------------------------------------------------------------------------------
SHUTDOWN:
        BRA.W     SHUTDOWN.1
        DC.L      'INIT'
        DC.W      4                             ; the ID
        DC.W      $10A3                         ; not known
SHUTDOWN.1:
        BRA.S     ShutInit

;---------------------------------------------------------------------------------------------------
; SHUTDOWNDISP                                                                              $009382
;
; The trap _ShutDown, the Shutdown Manager. The word on the stack selects the function: 0 = start
; the manager, 1 = switch off, 2 = start again, 3 = add a routine to the queue, 4 or more = remove a
; routine.
;
; Programs can have routines in the queue, for the moment before the machine goes off. A flag word
; tells when to call each one. The manager has 2 routines of its own there: DoDrivers and DoUnmount.
;
; In:    4(SP).W  the selector
;        6(SP)    the arguments of ShutInstall or ShutRemove
;        (A5).L   address of the QuickDraw globals, for ShutPower
; Out:   the routine removes the selector and the arguments. ShutPower and ShutRestart do not return
; Uses:  D0-D2, A0, A1, and what the routines in the queue change
; Apple: Toolbox/ShutDownMgr/ShutDownMgr.a:392-407 (a later version)
;---------------------------------------------------------------------------------------------------
SHUTDOWNDISP:
        MOVE.L    (SP)+,D2                      ; the return address stays on the stack
        MOVE.W    (SP)+,D0
        MOVE.L    D2,-(SP)
        SUBQ.W    #sdPowerOff,D0
        BMI.S     ShutInit                      ; 0: start the manager
        BEQ.W     ShutPower                     ; 1: switch off
        SUBQ.W    #sdInstall-sdPowerOff,D0
        BMI.S     ShutRestart                   ; 2: start again
        BEQ.S     ShutInstall                   ; 3: add a routine
        BPL.S     ShutRemove                    ; 4 or more: remove a routine
ShutInit:
        ; Make the queue, with the 2 routines of the manager.
        MOVEQ     #$A,D0                        ; the size of a queue header
        _NewPtrSysClear
        MOVE.L    A0,ShutDwnQHdr
        PEA       DoDrivers(PC)                 ; DoDrivers
        MOVE.W    #sdOnUnmount,-(SP)            ; before the volumes go
        BSR.S     ShutInstall
        PEA       DoUnmount(PC)                 ; DoUnmount
        MOVE.W    #sdRestartOrPower,-(SP)       ; the 2 bits: at the end of ShutPower and of ShutRestart
        BSR.S     ShutInstall
        RTS

;---------------------------------------------------------------------------------------------------
; ShutInstall                                                                               $0093B6
;
; Adds a routine to the queue of the Shutdown Manager. The element goes to the end of the queue.
;
; There is no check of the result of _NewPtr. If the system heap is full, the routine writes to the
; address 0 and the bytes after it. The queue then has no last element, and CallCleanUp calls no
; routine, until a ShutInstall that has memory adds one more element.
;
; In:    4(SP).W  the flags: bit 0 = before the power goes off, 1 = before a new start, 2 = before
;                 the volumes go, 3 = before the drivers get their last call
;        6(SP).L  the routine
; Out:   D0.W  the result of _NewPtr. The routine removes the arguments
; Uses:  D0-D2, A0, A1
; Name:  Apple, ShutDownMgr.a:419
; Apple: Toolbox/ShutDownMgr/ShutDownMgr.a:419-431
;---------------------------------------------------------------------------------------------------
ShutInstall:
        MOVE.L    (SP)+,D2
        MOVE.W    (SP)+,D1                      ; the flags
        MOVEA.L   (SP)+,A0                      ; the routine
        MOVE.L    D2,-(SP)
        MOVEA.L   A0,A1
        MOVEQ     #$A,D0                        ; the size of an element
        _NewPtrSys
        MOVE.W    D1,qType(A0)                  ; the field of the type has the flags
        MOVE.L    A1,qType+2(A0)
        MOVEA.L   ShutDwnQHdr,A1
        _Enqueue
        RTS
ShutRemove:
        ; Remove a routine from the queue. In: 4(SP).L = the routine. Out: D0.L = 0, or -1 (qErr) if
        ; it is not there. It looks for the address only, thus the first element with this address
        ; goes.
        MOVE.L    (SP)+,D2
        MOVEA.L   (SP)+,A0
        MOVE.L    D2,-(SP)
        MOVE.L    A2,-(SP)
        MOVEA.L   ShutDwnQHdr,A1
        ADDQ.W    #qHead,A1
        MOVEA.L   (A1)+,A2
        MOVE.L    (A1),D0                       ; the last element
        BEQ.S     ShutInstall.NotFound          ; the queue is empty
ShutInstall.ScanLoop:
        CMPA.L    qType+2(A2),A0
        BEQ.S     ShutInstall.found
        MOVEA.L   (A2),A1                       ; the next element
        CMP.L     A2,D0                         ; is this the last one?
        MOVEA.L   A1,A2                         ; this does not change the flags
        BNE.S     ShutInstall.ScanLoop
ShutInstall.NotFound:
        MOVEQ     #qErr,D0
        BRA.S     ShutInstall.Terminate
ShutInstall.found:
        MOVEA.L   ShutDwnQHdr,A1
        MOVEA.L   A2,A0
        _Dequeue
        MOVEA.L   A2,A0                         ; release the memory of the element
        _DisposPtr
ShutInstall.Terminate:
        MOVEA.L   (SP)+,A2
        RTS
ShutRestart:
        ; Start the machine again.
        MOVEQ     #1,D0                         ; bit 1 = before a new start
        BSR.S     CallRoutines
        MOVEA.L   ROMBase,A0                    ; go to the second entry of the ROM, StBoot
        ; Byte 8 of the ROM is the high byte of its version. It is 3 in this machine. Here the code
        ; does not do a RESET, because the Portable has a problem with it (ShutDownMgr.a:507). The
        ; code is the same in more than one ROM.
        CMPI.B    #3,8(A0)
        LEA       $A(A0),A0                     ; LEA does not change the flags
        BEQ.S     ShutInstall.restart
        RESET                                   ; not in this ROM
ShutInstall.restart:
        JMP       (A0)
ShutPower:
        ; Switch the machine off. First fill the screen.
        MOVEQ     #0,D0                         ; bit 0 = before the power goes off
        BSR.S     CallRoutines
        SUBQ.W    #4,SP                         ; space for the port
        MOVE.L    SP,-(SP)
        _GetWMgrPort
        _SetPort                                ; the port of the Window Manager is all of the screen
        MOVEA.L   (A5),A0                       ; A0 = thePort in the QuickDraw globals
        MOVE.L    wideOpen(A0),-(SP)            ; the region for _FillRgn
        MOVEA.L   ROMBase,A1
        CMPI.B    #3,8(A1)
        BNE.S     ShutInstall.black
        PEA       white(A0)                     ; the Portable: white
        BRA.S     ShutInstall.fill
ShutInstall.black:
        PEA       black(A0)                     ; not in this ROM
ShutInstall.fill:
        MOVE.L    wideOpen(A0),-(SP)            ; for _SetClip
        _SetClip
        _FillRgn                                ; the region and the pattern from above
        MOVEA.L   ROMBase,A1
        CMPI.B    #3,8(A1)
        BEQ.S     ShutInstall.off
        BTST      #6,ROM85                      ; not in this ROM: bit 6 = 0 is a machine that can set its power to off (HardwareEqu.a:1120)
        BNE.S     ShutInstall.alert
ShutInstall.off:
        _PowerOff                               ; POWEROFF does not return here
ShutInstall.alert:
        CLR.L     RestProc                      ; not in this ROM: the alert has no button to continue
        MOVEQ     #42,D0                        ; the alert that tells the user to switch the machine off
        _SysError

;---------------------------------------------------------------------------------------------------
; CallRoutines                                                                              $009470
;
; Calls the routines in the queue of the Shutdown Manager. The sequence is: those that come before
; the drivers get their last call, those that come before the volumes go, and then those for the
; power or for the new start.
;
; If Switcher operates, the routine does not return. It ends the current program only.
;
; In:    D0.W  0 = the power goes off, 1 = a new start
; Out:   none
; Uses:  A0, and what the routines in the queue change
; Name:  Apple, ShutDownMgr.a:687
; Apple: Toolbox/ShutDownMgr/ShutDownMgr.a:687-706. That version has no test for Switcher
;---------------------------------------------------------------------------------------------------
CallRoutines:
        MOVEM.L   D0-D5/A1-A3,-(SP)
        MOVE.W    D0,D4
        TST.L     SwitchVars                    ; Switcher keeps the address of its data here
        BLE.S     CallRoutines.noSwitcher       ; 0 or negative: no Switcher
        MOVEM.L   (SP)+,D0-D5/A1-A3
        _ExitToShell
CallRoutines.noSwitcher:
        MOVEQ     #3,D5                         ; bit 3: before the drivers
        BSR.S     CallCleanUp
        MOVEQ     #2,D5                         ; bit 2: before the volumes. DoDrivers is one of these
        BSR.S     CallCleanUp
        MOVE.W    D4,D5                         ; bit 0 or 1. DoUnmount is one of these
        BSR.S     CallCleanUp
        MOVEM.L   (SP)+,D0-D5/A1-A3
        RTS

;---------------------------------------------------------------------------------------------------
; CallCleanUp                                                                               $009494
;
; Calls each routine in the queue that has a given bit in its flags, and then removes it from the
; queue. Thus no routine operates 2 times.
;
; In:    D5.W  the bit number
; Out:   none
; Uses:  D0-D3, A0-A3, and what the routines in the queue change
; Name:  Apple, ShutDownMgr.a:761
; Apple: Toolbox/ShutDownMgr/ShutDownMgr.a:761-793 (a later version, which only clears the flags)
;---------------------------------------------------------------------------------------------------
CallCleanUp:
        MOVEA.L   ShutDwnQHdr,A1
        LEA       qHead(A1),A3
        MOVEA.L   (A3)+,A2
        MOVE.L    (A3),D3                       ; D3 = the last element
        BEQ.S     CallCleanUp.NotFound          ; the queue is empty
CallCleanUp.ScanLoop:
        MOVEA.L   (A2),A3                       ; the next element. The code gets it before the removal
        MOVE.W    qType(A2),D0
        BTST      D5,D0
        BEQ.S     CallCleanUp.DontCallUs        ; not now
        MOVEA.L   qType+2(A2),A0
        MOVE.W    D5,D0                         ; the routine gets the bit number
        JSR       (A0)
        MOVE.L    qType+2(A2),-(SP)
        MOVE.W    #sdRemove,-(SP)
        _ShutDown
CallCleanUp.DontCallUs:
        CMP.L     A2,D3
        MOVEA.L   A3,A2
        BNE.S     CallCleanUp.ScanLoop
CallCleanUp.NotFound:
        RTS
DoDrivers:
        ; DoDrivers, the first routine of the manager: it tells each driver that wants it that the
        ; machine goes off. The call is _Control with csCode = -1 (goodBye).
        MOVEM.L   D0-D1/A0-A1,-(SP)             ; the routine changes no register
        SUBA.W    #ioQElSize,SP
        MOVE.W    #-1,csCode(SP)                ; goodBye = -1
        MOVEA.L   UTableBase,A1
        MOVE.W    UnitNtryCnt,D1
CallCleanUp.loop:
        MOVE.L    (A1)+,D0                      ; the handle of a device control entry (DCE)
        BEQ.S     CallCleanUp.next              ; no driver for this unit
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0                       ; no check for an empty handle. InstallRDrivers has one
        BTST      #dNeedGoodBye,dCtlFlags(A0)
        BEQ.S     CallCleanUp.next              ; the driver does not want the call
        MOVE.W    dCtlRefNum(A0),ioRefNum(SP)
        MOVEA.L   SP,A0
        _Control
CallCleanUp.next:
        SUBQ.W    #1,D1
        BNE.S     CallCleanUp.loop
        ADDA.W    #ioQElSize,SP
        MOVEM.L   (SP)+,D0-D1/A0-A1
        RTS

;---------------------------------------------------------------------------------------------------
; DoUnmount                                                                                 $009504
;
; Ejects the disks and removes all volumes. This is the second routine of the Shutdown Manager. It
; operates before the power goes off or the machine starts again. The routines of programs with the
; same bits come after it in the queue. Thus the volumes are not there when these operate.
;
; In:    none
; Out:   none
; Uses:  D0, D2, A0, A1
; Name:  Apple, ShutDownMgr.a:908 (the 1994 version is different)
;---------------------------------------------------------------------------------------------------
DoUnmount:
        SUBA.W    #50,SP                        ; a parameter block of 50 bytes
        MOVEA.L   SP,A0
        CLR.L     ioNamePtr(A0)                 ; the volume comes from ioVRefNum
        CLR.W     ioRefNum(A0)
        MOVEA.L   VCBQHdr+2,A1                  ; the first volume
        MOVE.L    VCBQHdr+6,D2                  ; the last volume
        BEQ.S     DoUnmount.AllFlushed          ; there are no volumes
        BSR.S     ZapVCBQueue
DoUnmount.AllFlushed:
        ADDA.W    #$32,SP
        RTS

;---------------------------------------------------------------------------------------------------
; ZapVCBQueue                                                                               $009524
;
; Ejects and removes a volume and all volumes after it in the queue. The routine calls itself for
; the next volume first. Thus the work starts at the last volume and ends at the first one, which is
; usually the startup disk.
;
; In:    A1.L  the VCB
;        D2.L  the last VCB of the queue
;        A0.L  a parameter block
; Out:   none
; Uses:  D0, A1
; Name:  Apple, ShutDownMgr.a:1067
;---------------------------------------------------------------------------------------------------
ZapVCBQueue:
        MOVE.W    D1,-(SP)
        MOVE.W    vcbVRefNum(A1),D1
        MOVE.L    (A1),-(SP)                    ; the next VCB. The stack keeps it, because MOVEA does not change the flags
        CMPA.L    D2,A1
        MOVEA.L   (SP)+,A1
        BEQ.S     ZapVCBQueue.FlushTime         ; this is the last one
        BSR.S     ZapVCBQueue
ZapVCBQueue.FlushTime:
        MOVE.W    D1,ioVRefNum(A0)
        _Eject
        _HUnmountVol                            ; also if files are open
        MOVE.W    (SP)+,D1
        RTS
