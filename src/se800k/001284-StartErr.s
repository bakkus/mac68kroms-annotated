; 001284-StartErr.s
; Exception vectors and the system error handler (OS/StartMgr/StartErr.a, StartAlert.a)
; $001284-$001BDE
;
; This module gets control after an error in a program or in the ROM. It saves the state of the
; program. Then it calls the debugger, or shows the box with the bomb. The box has a message and
; buttons from a table in the System file. Without that table, the module goes to the Sad Mac of
; CritErr.
;
; FROM THE ERROR TO THE BOX. There are 2 sources of errors, and the two go to SysErr2:
;
;     exception    vector -> a BSR of GenExcps -> ToDeepShit, which makes the error number from the
;                  position of the BSR. Vectors 2-11 give errors 1-10. An interrupt that has no
;                  other handler gives 13. All other vectors give 11.
;     _SysError    SystemError. The caller gives the error number in D0.
;
; SysErr2 calls the debugger if MacJmp shows that it can handle errors. For error 13, an address in
; MacJmp is sufficient. If not, it calls DSErrorHandler, which draws the box. When the handler
; returns 0 in D0, the program continues with the registers, PC and SR from the save area.
;
; An alert is not always an error. The start-up code shows "Welcome to Macintosh" with _SysError.
; The file system uses it to tell the user that a disk is necessary. An alert without buttons does
; not wait for the user.
;
; THE SAD MAC IS DIFFERENT. CritErr uses no stack and no traps, shows only 2 numbers and does not
; return. The box uses the stack, QuickDraw and a font, and the program can continue after it.
; DSErrorHandler goes to CritErr when DSAlertTab is 0, for example before the start-up code opens
; the System file.
;
; THE SAVE AREA. It has 128 bytes between the screen and the sound buffer.
;
;     $3FFC80  seRegs      D0-D7, A0-A7
;     $3FFCC0  errPC       PC
;     $3FFCC4  errSR       SR
;     $3FFCCC  errBusInfo  8 more bytes of the frame, after a bus or address error on a 68000
;     $3FFCD4  mbugLine    the command line and the variables of MicroBug
;
; MACJMP. It holds the address of the debugger, or 0. Its first byte has flags. Bit 7: the debugger
; or the error handler is active. Bit 6: the debugger can handle errors. Bit 5: it is in memory. If
; bit 7 is 1, a new exception does not change the saved state.
;
; THE ALERT TABLE. DSAlertTab points to the resource 'DSAT' 0, which the start-up code reads. The
; table is a count and then the entries: an ID, a size and the data. FindObject finds an entry by
; its ID.
;
;     alert      5 IDs: text, text, icon, procedure, list of buttons. Its ID is the error number.
;                If an error has no alert, the first alert of the table is for it
;     text       position, then letters. `/` starts a new row, and 0 is the end. The text of a
;                button has no position
;     icon       rectangle, then the dots
;     buttons    count, then for each button: ID of the text, rectangle, ID of the procedure
;     procedure  68000 code
;
; If RestProc is not 0, the handler uses the next list of buttons, which also has Resume.
;
; MICROBUG. The programmer's button gives error 13. If there is no debugger, but there is an alert
; table, DSErrorHandler starts MicroBug, a small debugger with the box as its window. Its commands
; are in the table .commands.
;
; THE LAST PART, from MEMTEST, is for StartTest1: a table of exception vectors and their handlers.
; They set a flag and an error code in D7. StartTest1 copies the table to address 0 after its tests,
; and then SysErrInit writes other vectors there.
;
; WHERE TO START. Read SysErrInit, ToDeepShit, SysErr2 and DSErrorHandler.
;
; FAULTS. Debugger, SysErr2, myPtInRect and TstBusError have faults.

;---------------------------------------------------------------------------------------------------
; SysErrInit                                                                                $001284
;
; Puts the ROM's exception handlers into vectors 2-63. Then it clears the save area for errors (128
; bytes at `seRegs`) and records that no debugger is there.
;
; Each of the vectors 2-11 gets a different BSR instruction in the table `GenExcps`. The 7 interrupt
; levels have the same BSR. All other vectors have one more BSR.
;
; In:    A6    return address. The routine does not use the stack
; Out:   none
; Uses:  D0, A0-A2
; Apple: OS/StartMgr/StartErr.a:149-233
;---------------------------------------------------------------------------------------------------
SysErrInit:
        SUBA.L    A0,A0
        ADDQ.L    #BusErrVct,A0                 ; start at vector 2, bus error
        LEA       GenExcps(PC),A1
        MOVEQ     #9,D0                         ; vectors 2-11: bus error to line 1111
SysErrInit.ownEntry:
        MOVE.L    A1,(A0)+
        ADDQ.L    #2,A1                         ; next BSR, 2 bytes
        DBF       D0,SysErrInit.ownEntry
        ; A1 points to entry 11 of the table, the entry for all other exceptions. Vectors 12-24 get
        ; it.
        MOVEQ     #$C,D0                        ; 13 vectors
SysErrInit.other:
        MOVE.L    A1,(A0)+
        DBF       D0,SysErrInit.other
        LEA       IRQEXCEPTION(PC),A2
        MOVEQ     #6,D0                         ; vectors 25-31, interrupt levels 1-7
SysErrInit.interrupt:
        MOVE.L    A2,(A0)+
        DBF       D0,SysErrInit.interrupt
        MOVEQ     #$1F,D0                       ; vectors 32-63: TRAP #0-15 and the remaining vectors
SysErrInit.trap:
        MOVE.L    A1,(A0)+
        DBF       D0,SysErrInit.trap
        LEA       seRegs,A0
        MOVEQ     #$1F,D0                       ; 32 long words
SysErrInit.clear:
        CLR.L     (A0)+
        DBF       D0,SysErrInit.clear
        CLR.L     MacJmp                        ; no debugger
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; Debugger                                                                                  $0012C6
;
; A routine for the trap `_Debugger`. No code of this ROM goes to it: the trap table has no routine
; for $A9FF, thus the trap goes to `BadTrap`. The purpose of the routine is to call the debugger in
; `MacJmp` with the arguments of the program. Without a debugger, it must have no effect.
;
; This code has an error and cannot call a debugger. It first sets the bit "debugger is active",
; which is the sign bit of the flag byte. The BLE tests N xor V. After the ADD.B in `DebugProlog`,
; N xor V is equal to that bit 7. Thus the BLE always goes to the exit, and the routine only removes
; the arguments. The source of 1994 has the same code.
;
; In:    (SP).L  return address
;        4(SP).W  command word for the debugger
;        6(SP).W  size of the arguments in bytes
;        8(SP)    the arguments
; Out:   all arguments are off the stack
; Uses:  A0
; Apple: OS/StartMgr/StartErr.a:245-271
;---------------------------------------------------------------------------------------------------
Debugger:
        MOVEM.L   D0-SP,seRegs                  ; all registers, with the stack pointer
        BSET      #dbgRunning,MacJmp
        LINK.W    A6,#0
        LEA       dbgArgs(A6),A0
        MOVE.W    (A0)+,D0                      ; command word
        MOVE.W    (A0)+,errCmdSize
        BSR.S     DebugProlog
        BLE.S     Debugger.none                 ; always goes to the exit, see above
        BSET      #$F,D0                        ; no program comes here: tell the debugger that a trap called it
        JSR       (A1)                          ; A0 = the arguments
        BRA.S     Debugger.exit
Debugger.none:
        MOVEQ     #seNoDB,D0                    ; no effect: the MOVEM below changes D0 again
Debugger.exit:
        UNLK      A6
        MOVEM.L   seRegs,D0-SP
        MOVEA.L   (SP)+,A0
        ADDA.W    errCmdSize,SP                 ; remove the arguments
        ADDQ.L    #4,SP                         ; and the size and command words
        BCLR      #dbgRunning,MacJmp
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; DebugProlog                                                                               $00130E
;
; Gets the debugger's address from `MacJmp` and tests its flags. The first byte of `MacJmp` is not
; part of the address. Bit 7 tells that the debugger is active, bit 6 that it can handle system
; errors, and bit 5 that it is in memory.
;
; In:    MacJmp.L  flags and address of the debugger
; Out:   A1    address of the debugger, or 0
;        N     bit 6: the debugger can handle system errors
; Uses:  D2, D3, A1
; Apple: OS/StartMgr/StartErr.a:277-284
; Doc:   Macsbug Reference and Debugging Guide, "How MacsBug Installs Itself", for the flags
;---------------------------------------------------------------------------------------------------
DebugProlog:
        MOVE.L    MacJmp,D2
        AND.L     Lo3Bytes,D2                   ; remove the flag byte
        MOVEA.L   D2,A1
        MOVE.B    MacJmp,D3
        ADD.B     D3,D3                         ; move bit 6 into the sign
        RTS

;---------------------------------------------------------------------------------------------------
; ToDeepShit                                                                                $001320
;
; All CPU exceptions come here from the table `GenExcps`. The routine finds the number of the
; exception, saves the state of the program, and continues in `SysErr2`.
;
; When the debugger is active (bit 7 of `MacJmp`), the routine does not save the new state. Then the
; state of the first error stays.
;
; In:    (SP).L  return address of the BSR in `GenExcps`
;        4(SP)   exception frame of the CPU
; Out:   D0.W    number of the exception, 1-13, for `SysErr2`
; Uses:  none. `SysErr2` gets the registers back from the save area
; Apple: OS/StartMgr/StartErr.a:302-339
;---------------------------------------------------------------------------------------------------
ToDeepShit:
        MOVE.W    #$2700,SR
        TST.B     MacJmp
        BMI.S     ToDeepShit.number             ; the debugger is active: do not save
        MOVEM.L   D0-SP,seRegs
        ; The number of the BSR comes from its return address: (return address - table) / 2. The
        ; first BSR gives 1.
ToDeepShit.number:
        LEA       GenExcps(PC),A0
        MOVE.L    (SP)+,D0
        SUB.L     A0,D0
        LSR.W     #1,D0
        ; On a 68000, errors 1 and 2 put 4 more words on top of SR and PC. Move them to the save
        ; area.
        TST.B     CPUFlag                       ; 0 = 68000
        BNE.S     ToDeepShit.popState
        CMPI.W    #2,D0                         ; only errors 1 and 2 have more words
        BGT.S     ToDeepShit.popState
        MOVE.L    (SP)+,errBusInfo
        MOVE.L    (SP)+,errBusInfo+4
ToDeepShit.popState:
        TST.B     MacJmp
        BMI.S     ToDeepShit.skipState
        MOVE.W    (SP)+,errSR
        MOVE.L    (SP)+,errPC
        BRA.S     ToDeepShit.go
ToDeepShit.skipState:
        ADDQ.L    #6,SP                         ; the debugger is active: ignore SR and PC
ToDeepShit.go:
        BRA.S     SysErr2

;---------------------------------------------------------------------------------------------------
; GenExcps                                                                                  $00136C
;
; The entry points of the exception vectors, one BSR for each. All of them go to `ToDeepShit`. The
; return address of the BSR tells which exception occurred.
;
; In:    the exception frame of the CPU on the stack
; Out:   see `ToDeepShit`
; Uses:  none. `SysErr2` gets the registers back from the save area
; Apple: OS/StartMgr/StartErr.a:348-366
;---------------------------------------------------------------------------------------------------
GenExcps:
        BSR.S     ToDeepShit                    ; 1: bus error
        BSR.S     ToDeepShit                    ; 2: address error
        BSR.S     ToDeepShit                    ; 3: illegal instruction
        BSR.S     ToDeepShit                    ; 4: zero divide
        BSR.S     ToDeepShit                    ; 5: CHK
        BSR.S     ToDeepShit                    ; 6: TRAPV
        BSR.S     ToDeepShit                    ; 7: privilege violation
        BSR.S     ToDeepShit                    ; 8: trace
        BSR.S     ToDeepShit                    ; 9: line 1010
        BSR.S     ToDeepShit                    ; 10: line 1111
        BSR.S     ToDeepShit                    ; 11: all others
        BSR.S     ToDeepShit                    ; 12: no vector uses it
IRQEXCEPTION:
        BSR.S     ToDeepShit                    ; 13: interrupt, also from the programmer's button

;---------------------------------------------------------------------------------------------------
; SystemError                                                                               $001386
;
; The trap `_SysError`. Saves the registers, SR and the return address, and continues in `SysErr2`.
; If the error handler returns, the program continues after the trap.
;
; In:    D0.W  number of the system error
; Out:   all registers as before. If bit 7 of MacJmp is 1, SP is 4 bytes lower
; Uses:  none
; Apple: OS/StartMgr/StartErr.a:386-401
;---------------------------------------------------------------------------------------------------
SystemError:
        MOVEM.L   D0-SP,seRegs
        MOVE.W    SR,errSR
        MOVE.L    (SP)+,errPC                   ; off the stack: SysErr2 returns with an RTE
        TST.B     CPUFlag                       ; 0 = 68000
        BEQ.S     SysErr2
        CLR.W     -(SP)                         ; 68010 and above: the format word, for the RTE

;---------------------------------------------------------------------------------------------------
; SysErr2                                                                                   $0013A2
;
; All exceptions and system errors come here. If a debugger can handle errors, the routine calls it.
; If not, it calls `DSErrorHandler`, which shows the alert. When the handler gives back 0, the
; program continues with the registers, SR and PC from the save area. The debugger can change them
; there.
;
; In:    D0.W  error number, 13 = interrupt
;        seRegs, errSR, errPC  state of the program
; Out:   all registers come from the save area
; Uses:  all. They come from the save area
; Apple: OS/StartMgr/StartErr.a:405-516
;---------------------------------------------------------------------------------------------------
SysErr2:
        TST.B     MacJmp
        BMI.S     SysErr2.number                ; the debugger is active: keep the first stack pointer
        MOVE.L    SP,errSP                      ; the A7 slot of seRegs: SP without the return address
SysErr2.number:
        BSET      #dbgRunning,MacJmp            ; an error in the handler must not change the saved state
        MOVE.W    D0,DSErrCode
        BSR.W     DebugProlog
        BPL.S     SysErr2.noDebugger            ; no debugger that can handle errors
        BNE.S     SysErr2.call                  ; always goes: N = 1, thus the result is not zero
        ; The programmer's button gives error 13. Then call the debugger in MacJmp, if there is one,
        ; with error 0. Then it can start.
SysErr2.noDebugger:
        CMPI.W    #dsIrqErr,D0
        BNE.S     SysErr2.alert
        MOVEQ     #0,D0
        BRA.S     SysErr2.call
SysErr2.alert:
        LEA       DSErrorHandler(PC),A1
SysErr2.call:
        MOVE.L    A1,D1
        BEQ.S     SysErr2.alert                 ; address 0: no debugger
        JSR       (A1)
        TST.W     D0
        BNE.S     SysErr2.alert                 ; the handler did not repair the error: show the alert
        BCLR      #dbgRunning,MacJmp
        ; After a _SysError with bit 7 of MacJmp set, errSP is from the MOVEM of SystemError. Then SP
        ; keeps the return address of the trap, and the program continues with SP 4 bytes lower.
        ; This occurs at the first _SysError after the user clicks Resume in an alert, because that
        ; button does not clear the bit (see RunButtonProc). MacsBug 6.2.2 does not use _SysError.
        MOVEM.L   seRegs,D0-SP                  ; SP from errSP: without the return address of the trap
        MOVE.L    errPC,-(SP)                   ; the frame for the RTE
        MOVE.W    errSR,-(SP)
        RTE

;---------------------------------------------------------------------------------------------------
; AllocFakeRgns                                                                             $0013F4
;
; Gives a port on the stack a visRgn and a clipRgn without the Memory Manager. The 2 handles point
; to 2 long words after the port. Those point to the same region in low memory, at `Scratch20`. The
; routine continues in `OpenClip`, which writes the data of the region.
;
; In:    A6    the port, with 8 free bytes after it
; Out:   none
; Uses:  D0, A0, A1
; Apple: OS/StartMgr/StartAlert.a:121-131
;---------------------------------------------------------------------------------------------------
AllocFakeRgns:
        LEA       visRgn(A6),A1
        LEA       portRec(A6),A0                ; A0 = the first simulated master pointer
        MOVE.L    A0,(A1)+                      ; visRgn
        ADDQ.W    #4,A0
        MOVE.L    A0,(A1)+                      ; clipRgn
        LEA       Scratch20,A1
        MOVE.L    A1,(A0)                       ; the same data for the 2 handles
        SUBQ.W    #4,A0
        MOVE.L    A1,(A0)

;---------------------------------------------------------------------------------------------------
; OpenClip                                                                                  $00140C
;
; Writes the largest possible region to `Scratch20`. Thus QuickDraw can draw on the full screen.
;
; In:    none
; Out:   none
; Uses:  D0, A0, A1
; Name:  Apple, StartAlert.a:132
;---------------------------------------------------------------------------------------------------
OpenClip:
        LEA       Scratch20,A1
        LEA       OpenClip.wideOpen(PC),A0
        MOVEQ     #$A,D0
        _BlockMove
        RTS
OpenClip.wideOpen:
        DC.W      $000A,$8001,$8001,$7FFF,$7FFF ; size 10, then the rectangle

;---------------------------------------------------------------------------------------------------
; ClipBox                                                                                   $001424
;
; Sets the clip region to the rectangle of the alert, in the coordinates of the port.
;
; In:    A5    as for QuickDraw
;        DSAlertRect  rectangle of the alert, with a flag in bit 7 of its first byte
; Out:   none
; Uses:  D0, D1, A0, A1
; Name:  Apple, StartAlert.a:149
; Apple: OS/StartMgr/StartAlert.a:144-159
;---------------------------------------------------------------------------------------------------
ClipBox:
        LEA       DSAlertRect,A0
        LEA       Scratch20+2,A1                ; after the size word of the region
        MOVEQ     #8,D0
        _BlockMove
        MOVE.L    A1,-(SP)                      ; for OffsetRect
        BCLR      #7,(A1)                       ; remove the flag
        MOVEA.L   (A5),A0                       ; A0 = the address of thePort
        MOVEA.L   (A0),A0
        MOVE.L    portBounds(A0),-(SP)          ; its corner: screen to port coordinates
        _OffsetRect
        RTS

;---------------------------------------------------------------------------------------------------
; DSErrorHandler                                                                            $001442
;
; Shows the system error alert: an icon, a message and buttons. It uses only a small part of the
; system. QuickDraw gets its variables and its port from the stack, not from the Memory Manager.
;
; The alert comes from a table, the 'DSAT' data at `DSAlertTab`. An alert has 5 words, each the ID
; of an entry: 2 texts, an icon, a procedure, a list of buttons. An ID of 0 is "none".
;
; In:    DSErrCode.W  error number. A negative number draws no new box. 13 starts `MicroBug`
;        DSAlertTab.L  the table, or 0
; Out:   D0    0: the program can continue. Some buttons do not return
; Uses:  all registers, SR
; Apple: OS/StartMgr/StartAlert.a:178-318
;---------------------------------------------------------------------------------------------------
DSErrorHandler:
        MOVE.W    #$2000,SR                     ; interrupts on, for the mouse and the keys
        MOVE.W    CurMap,-(SP)
        MOVE.W    SysMap,CurMap                 ; the system font must come from the System file
        ; Get space for the QuickDraw variables and a port. (A5) is the pointer to the variables, as
        ; in an application.
        LEA       -4(SP),A5
        SUBA.W    #alertFrame,SP
        MOVEA.L   SP,A6                         ; A6 = the port
        PEA       -4(A5)
        MOVE.B    QDExist,D3                    ; InitGraf must not change QDExist
        _InitGraf
        MOVE.B    D3,QDExist
        BSR.S     AllocFakeRgns
        MOVE.L    A6,-(SP)
        _InitPort
        MOVE.W    DSErrCode,-(SP)               ; the error number stays on the stack
        MOVE.L    DSAlertTab,D7                 ; D7 = the table, for FindObject
        BNE.S     DSErrorHandler.table
        ; No table, thus no message is possible: the system did not start. Show the Sad Mac.
        MOVEQ     #0,D6
        MOVE.W    (SP)+,D6                      ; second number on the screen = error number
        CLR.W     D7
        MOVE.W    #$F,D7                        ; first number on the screen = $F
        JMP       CritErr.L
DSErrorHandler.table:
        MOVE.W    (SP),D0
        BMI.S     DSErrorHandler.inBox          ; negative: the box is there
        CMPI.W    #dsIrqErr,D0                  ; programmer's button, and no debugger
        BEQ.W     MicroBug
        BSR.W     DrawBox
DSErrorHandler.inBox:
        BSR.S     ClipBox
        MOVE.W    (SP)+,D0
        BSR.S     FindObject
        ; If the table has no alert for this error, use the first alert of the table. That is the
        ; general system error alert.
        BNE.S     DSErrorHandler.found
        MOVEA.L   D7,A0
        ADDQ.L    #6,A0                         ; after the entry count, the ID and the size
DSErrorHandler.found:
        MOVEA.L   A0,A3                         ; A3 goes through the 5 IDs
        BSR.S     DSDrawText                    ; message text
        BSR.S     DSDrawText                    ; next text
        MOVE.W    (A3)+,D0
        BEQ.S     DSErrorHandler.procedure      ; no icon
        BSR.S     FindObject
        BEQ.S     DSErrorHandler.procedure
        ; The entry of an icon is a rectangle, then the dots. PlotIcon must have a handle, thus the
        ; address of the pointer on the stack is the handle.
        PEA       icnDots(A0)                   ; pointer to the dots
        MOVE.L    A0,-(SP)                      ; rectangle
        PEA       4(SP)                         ; simulated handle to the dots
        _PlotIcon
        ADDQ.W    #4,SP                         ; remove the pointer
DSErrorHandler.procedure:
        MOVE.W    (A3)+,D0
        BEQ.S     DSErrorHandler.buttons        ; no procedure
        BSR.S     FindObject
        BEQ.S     DSErrorHandler.buttons
        JSR       (A0)
DSErrorHandler.buttons:
        MOVE.W    (A3)+,D0
        BEQ.S     RTS2SysErr                    ; no buttons: return
        TST.L     RestProc
        BEQ.S     DSErrorHandler.draw           ; no procedure to continue the program
        ADDQ.W    #1,D0                         ; the next entry has one more button: Resume
DSErrorHandler.draw:
        BSR.W     DoButtons
        BNE.S     RunButtonProc                 ; the button has a procedure

;---------------------------------------------------------------------------------------------------
; RTS2SysErr                                                                                $0014DC
;
; End of `DSErrorHandler`: removes its data from the stack and returns "no error". `MicroBug` also
; ends here.
;
; In:    the data of `DSErrorHandler`
; Out:   D0    0
; Uses:  D0, A0, A1
; Name:  Apple, StartAlert.a:314
; Apple: OS/StartMgr/StartAlert.a:305-318
;---------------------------------------------------------------------------------------------------
RTS2SysErr:
        BSR.W     OpenClip
        ADDA.W    #alertFrame,SP
        MOVE.W    (SP)+,CurMap
        MOVEQ     #0,D0
        RTS
RunButtonProc:
        ; A button with a procedure. The RTS jumps to the procedure, not to the caller. The data of
        ; DSErrorHandler stays on the stack. The procedure does not go back to SysErr2, thus bit 7 of
        ; MacJmp stays set. The Resume procedure is in 'DSAT' 2 of the System file. It loads
        ; A5, SP and A0 from CurrentA5, CurStackBase and ResumeProc, and jumps to A0.
        MOVE.L    A0,-(SP)
        BSR.W     OpenClip
        RTS

;---------------------------------------------------------------------------------------------------
; FindObject                                                                                $0014F4
;
; Finds an entry in the alert table. An entry is an ID word, a size word and the data. The first
; word of the table is the number of entries.
;
; In:    D0.W  ID
;        D7.L  the table
; Out:   D0    -1 if found, 0 if not. The Z flag is the same
;        A0    data of the entry, or 0
; Uses:  D0, D1, A0
; Name:  Apple, StartAlert.a:328
;---------------------------------------------------------------------------------------------------
FindObject:
        MOVEA.L   D7,A0
        MOVE.W    (A0)+,D1
        BRA.S     FindObject.next
FindObject.entry:
        CMP.W     (A0)+,D0
        BEQ.S     FindObject.found
        ADDA.W    (A0)+,A0                      ; to the next entry
FindObject.next:
        DBF       D1,FindObject.entry
        MOVEQ     #0,D0
        SUBA.L    A0,A0
        RTS
FindObject.found:
        MOVEQ     #-1,D0
        ADDQ.W    #2,A0                         ; after the size word
        RTS

;---------------------------------------------------------------------------------------------------
; DSDrawText                                                                                $001510
;
; Draws one text of the alert. The entry has the position of the first row and then the text. A `/`
; starts a new row, and a zero byte ends the text.
;
; In:    A3    pointer to the ID word of the text
; Out:   A3    after the ID word
; Uses:  D0, D1, D3, A0-A3
; Name:  ours. Apple calls it DrawText, StartAlert.a:350
;---------------------------------------------------------------------------------------------------
DSDrawText:
        MOVE.W    (A3)+,D0
        BEQ.S     DSDrawText.done               ; no text
        BSR.S     FindObject
        BEQ.S     DSDrawText.done               ; not in the table
        MOVE.L    (A0)+,D3                      ; D3 = position: vertical, horizontal
        MOVEA.L   A0,A2                         ; A2 = start of the row
DSDrawText.scan:
        MOVE.B    (A0)+,D0
        BEQ.S     DSDrawText.row                ; end of the text
        CMPI.B    #'/',D0
        BNE.S     DSDrawText.scan
DSDrawText.row:
        MOVE.B    D0,-(SP)                      ; keep `/` or zero
        ; Push the arguments of DrawText first, then those of MoveTo.
        MOVE.L    A2,-(SP)
        CLR.W     -(SP)
        MOVE.L    A0,D0
        SUB.L     A2,D0
        SUBQ.W    #1,D0                         ; without the `/`
        MOVEA.L   A0,A2                         ; start of the next row
        MOVE.W    D0,-(SP)
        MOVE.L    D3,-(SP)
        _MoveTo
        _DrawText
        ADDI.L    #$E0000,D3                    ; 14 pixels down
        MOVEA.L   A2,A0
        MOVE.B    (SP)+,D0
        BNE.S     DSDrawText.scan               ; it was a `/`: next row
DSDrawText.done:
        RTS

;---------------------------------------------------------------------------------------------------
; DrawBox                                                                                   $00154A
;
; Draws the empty box of the alert. If a program put a procedure into `DSDrawProc`, that procedure
; draws the box, but only one time.
;
; In:    DSDrawProc.L  procedure. 0 or negative = none
;        DSAlertRect   rectangle. If bit 7 of its first byte is 1, the routine uses the standard
;        rectangle
; Out:   none
; Uses:  D0-D2, A0, A1, and what the procedure in DSDrawProc changes
; Name:  Apple, StartAlert.a:393
;---------------------------------------------------------------------------------------------------
DrawBox:
        MOVE.L    DSDrawProc,D0
        BLE.S     DrawBox.standard              ; none, or used before
        MOVE.L    D0,-(SP)                      ; the RTS jumps to the procedure
        BSET      #7,DSDrawProc                 ; now negative: do not use it again
        RTS
DrawBox.standard:
        LEA       DSAlertRect,A0
        BTST      #7,DSAlertRect
        BEQ.S     DrawSysAlert                  ; a caller gave the rectangle (the Disk Switch alert)

;---------------------------------------------------------------------------------------------------
; DrawSysErr                                                                                $001566
;
; Draws the box of a system error. It writes the standard rectangle for the 512 * 342 screen to
; `DSAlertRect`, and sets the flag "standard rectangle" in it.
;
; In:    A0    must be `DSAlertRect`
; Out:   none
; Uses:  D0-D2, A0, A1
; Name:  Apple, StartAlert.a:405. That version calculates the rectangle from the size of the screen
;---------------------------------------------------------------------------------------------------
DrawSysErr:
        MOVE.L    #dsRectTL,(A0)+               ; top 64, left 32
        MOVE.L    #dsRectBR,(A0)                ; bottom 190, right 480
        SUBQ.L    #4,A0
        BSR.S     DrawBox2
        BSET      #7,DSAlertRect
        RTS
DrawSysAlert:
        ; The box of a caller. Move the port to its corner: the text positions are relative to the
        ; box.
        BSR.S     DrawBox2
        MOVE.L    DSAlertRect,-(SP)
        _MovePortTo
        RTS

;---------------------------------------------------------------------------------------------------
; DrawBox2                                                                                  $001588
;
; Draws a box as the Dialog Manager does: a thin border, then a thick border 3 pixels from it.
;
; In:    A0    the rectangle. The routine changes it, then puts the same values back
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: OS/StartMgr/StartAlert.a:450-465
;---------------------------------------------------------------------------------------------------
DrawBox2:
        MOVE.L    A0,-(SP)                      ; 5 times the argument of the 5 calls below
        MOVE.L    A0,-(SP)
        MOVE.L    A0,-(SP)
        MOVE.L    A0,-(SP)
        MOVE.L    A0,-(SP)
        _EraseRect
        _FrameRect
        MOVE.L    #$20002,-(SP)                 ; pen of 2 * 2 pixels
        _PenSize
        MOVE.L    #$30003,-(SP)                 ; 3 pixels smaller on each side
        _InsetRect
        _FrameRect
        MOVE.L    #$FFFDFFFD,-(SP)              ; -3, -3: the first size again
        _InsetRect
        _PenNormal
NoButtons:
        RTS

;---------------------------------------------------------------------------------------------------
; DoButtons                                                                                 $0015B4
;
; Draws the buttons of the alert and waits until the user clicks one of them. Then it finds the
; procedure of that button.
;
; A list of buttons is a count and 12 bytes for each button: ID of the text, rectangle, ID of the
; procedure.
;
; In:    D0.W  ID of the list
;        D7.L  the alert table
; Out:   A0    procedure of the button, or 0
;        Z     1: no list or no procedure
; Uses:  D0-D3, A0-A3, SR
; Name:  Apple, StartAlert.a:475
; Apple: OS/StartMgr/StartAlert.a:468-560
;---------------------------------------------------------------------------------------------------
DoButtons:
        BSR.W     FindObject
        BEQ.S     NoButtons                     ; not in the table
        MOVEA.L   A0,A2                         ; A2 = the list
        MOVE.W    (A0)+,D3                      ; D3 = number of buttons
        MOVEA.L   A0,A3                         ; A3 = the first button
DoButtons.draw:
        MOVE.L    btnRect(A3),-(SP)
        ADDI.L    #$E0004,(SP)                  ; 14 pixels down, 4 to the right
        _MoveTo
        MOVE.W    (A3),D0                       ; ID of the text
        BSR.W     FindObject
        ; A trick: the size word is directly before the text. Its low byte is the length byte of a
        ;          Pascal string.
        SUBQ.W    #1,A0
        MOVE.L    A0,-(SP)
        _DrawString
        PEA       btnRect(A3)
        MOVE.L    #$100010,-(SP)                ; the corners are 16 * 16 pixels
        _FrameRoundRect
        ADDA.W    #btnSize,A3
        SUBQ.W    #1,D3
        BNE.S     DoButtons.draw
        MOVEA.L   (A5),A0
        PEA       arrow(A0)                     ; the arrow in the QuickDraw variables
        _SetCursor
        _ShowCursor
        MOVE.W    #$2000,SR                     ; interrupts on: they move the cursor
        ST        CrsrCouple                    ; the cursor follows the mouse
        CLR.B     VBLQueue                      ; remove the flag "VBL tasks in operation". An error in a VBL task does not remove it
        ; Wait until the user pushes the mouse button, and find the button of the alert below the
        ; mouse.
DoButtons.wait:
        TST.B     MBState                       ; 0 = the mouse button is down
        BNE.S     DoButtons.wait
        MOVEA.L   A2,A3
        MOVE.W    (A3)+,D3
        ADDQ.W    #btnRect,A3                   ; A3 = rectangle of the first button
DoButtons.find:
        BSR.S     myPtInRect
        BNE.S     DoButtons.track               ; the mouse is in this button
        ADDA.W    #btnSize,A3
        SUBQ.W    #1,D3
        BNE.S     DoButtons.find
        BRA.S     DoButtons.wait                ; in none of them: wait again
        ; Show the button in black while the mouse is in it, until the user releases the mouse
        ; button. D3 = 1: it is black.
DoButtons.track:
        BSR.S     InvertBut
        MOVEQ     #1,D3
DoButtons.follow:
        BSR.S     myPtInRect
        CMP.B     D0,D3
        BEQ.S     DoButtons.same                ; no change
        EORI.W    #1,D3                         ; the mouse went in or out
        BSR.S     InvertBut
DoButtons.same:
        TST.B     MBState
        BEQ.S     DoButtons.follow              ; the mouse button is down: continue
        TST.B     D3
        BEQ.S     DoButtons.wait                ; not in the button: no click
        MOVE.W    btnProc(A3),D0                ; ID of the procedure
        BSR.W     FindObject
        RTS

;---------------------------------------------------------------------------------------------------
; myPtInRect                                                                                $001640
;
; Tests if the mouse is in a button.
;
; The routine compares the mouse in screen coordinates with a rectangle in port coordinates. This is
; correct only when the port is at the corner of the screen. The box of a system error is. Apple's
; source of 1994 has a GlobalToLocal call here.
;
; In:    A3    the rectangle
; Out:   D0.B  1 = the mouse is in it, 0 = not. The Z flag is the same
; Uses:  D0, D1, A0
; Name:  Apple, StartAlert.a:565
;---------------------------------------------------------------------------------------------------
myPtInRect:
        SUBQ.W    #2,SP
        MOVE.L    Mouse,-(SP)
        MOVE.L    A3,-(SP)
        _PtInRect
        MOVE.B    (SP)+,D0
        RTS

;---------------------------------------------------------------------------------------------------
; InvertBut                                                                                 $00164E
;
; Changes the colors of a button: black to white, white to black.
;
; In:    A3    the rectangle of the button
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Name:  Apple, StartAlert.a:576
;---------------------------------------------------------------------------------------------------
InvertBut:
        MOVE.L    A3,-(SP)
        MOVE.L    #$100010,-(SP)
        _InverRoundRect
        RTS
MicroBug:
        ; MicroBug, the small debugger in the ROM. DSErrorHandler comes here when the user pushes
        ; the programmer's button and no debugger is in memory.
        ; It uses the alert box as its window. The first row is the command line. The other rows
        ; show the result.
        ; D7 = last command, D6 = free bytes, A4 = start of the command text, A6 = its end, SP =
        ; event record.
        ADDQ.L    #2,SP                         ; remove the error number
        LEA       DSAlertRect,A0
        BSR.W     DrawSysErr
        MOVE.L    #dsRectTL+$00060006,-(SP)     ; 6 pixels into the box
        _MovePortTo
        BSR.W     ClipBox
        SUBA.W    #evtBlkSize,SP
        CLR.W     D7                            ; no last command
        CLR.L     mbugDot
        CLR.L     mbugNext
        ; Start a new command: erase the row and fill the 34 bytes with the word $0020. Thus each
        ; odd byte is a space, and a command of 1 letter, such as G, reads as 'G '.
InvertBut.newLine:
        MOVE.L    #$1101B0,-(SP)                ; 17 rows, 432 columns
        CLR.L     -(SP)
        BSR.W     MBDoErase
        LEA       mbugLine+mbBufSize,A6
        MOVEQ     #0,D6
InvertBut.space:
        MOVE.W    #$20,-(A6)
        ADDQ.W    #2,D6
        CMPI.W    #mbBufSize,D6
        BNE.S     InvertBut.space
        MOVEA.L   A6,A4                         ; A4 = A6 = start of the text
        MOVE.L    #$F000A,-(SP)                 ; row 15, column 10
        _MoveTo
        MOVEQ     #'>',D0
        MOVE.W    D0,-(SP)
        _DrawChar
InvertBut.key:
        MOVEA.L   SP,A0                         ; event record
        MOVEQ     #8,D0                         ; mask: key-down events only
        _GetOSEvent
        BNE.S     InvertBut.key                 ; no key
        MOVE.L    evtMessage(SP),D0             ; low byte = ASCII code
        BCLR      #7,D0                         ; only 7 bits
        CMPI.B    #'a',D0
        BLT.S     InvertBut.upper
        BCLR      #5,D0                         ; small letter to capital letter
InvertBut.upper:
        CMPI.B    #$D,D0                        ; Return: do the command
        BEQ.S     InvertBut.return
        CMPI.B    #8,D0                         ; Backspace
        BNE.S     InvertBut.letter
        CMPA.L    A6,A4
        BEQ.S     InvertBut.key                 ; no text
        ; Backspace. The letter stays in memory after the new end. Return always reads 2 letters.
        ; Thus it can read a letter that the user removed.
        ADDQ.W    #1,D6
        SUBQ.L    #1,A6
        SUBQ.L    #4,SP                         ; space for the pen position
        MOVE.L    SP,-(SP)
        _GetPen
        MOVE.L    (SP),-(SP)                    ; 2 copies of the pen position = an empty rectangle
        SUBQ.L    #2,SP
        MOVE.B    (A6),D0
        MOVE.W    D0,-(SP)
        _CharWidth
        MOVE.W    (SP)+,D3
        SUB.W     D3,2(SP)                      ; left side = pen - width of the letter
        CLR.W     (SP)                          ; top = 0
        MOVE.L    SP,-(SP)                      ; move it 2 down
        CLR.W     -(SP)
        MOVE.W    #2,-(SP)
        _OffsetRect
        BSR.W     MBDoErase
        MOVE.W    D3,-(SP)                      ; move the pen to the left
        NEG.W     (SP)
        CLR.W     -(SP)
        _Move
        BRA.S     InvertBut.key
InvertBut.letter:
        TST.W     D6
        BEQ.S     InvertBut.key                 ; no free bytes
        SUBQ.W    #1,D6
        MOVE.B    D0,(A6)+
        MOVE.W    D0,-(SP)
        _DrawChar
        BRA.S     InvertBut.key
        ; Return. Without text, the last command starts again. Thus DM shows the next part of the
        ; memory.
InvertBut.return:
        CMPA.L    A4,A6
        BNE.S     InvertBut.search
        MOVE.W    D7,(A6)+
InvertBut.search:
        MOVE.W    (A4)+,D7                      ; the first 2 letters are the command
        LEA       InvertBut.commands(PC),A0
InvertBut.next:
        MOVE.W    (A0)+,D0
        BMI.S     InvertBut.lineDone            ; end of the table: not a command
        MOVE.W    (A0)+,D2                      ; D2 = offset of the routine
        CMPI.B    #'@',D0                       ; `@` is for all digits 0-7
        BNE.S     InvertBut.compare
        MOVE.B    D7,D0                         ; the digit from the user
        CMPI.B    #'0',D0
        BMI.S     InvertBut.next
        CMPI.B    #'7',D0
        BGT.S     InvertBut.next
InvertBut.compare:
        CMP.W     D0,D7
        BNE.S     InvertBut.next
        LEA       InvertBut.commands(PC),A0
        JSR       0(A0,D2.W)
InvertBut.lineDone:
        BRA.W     InvertBut.newLine
InvertBut.commands:
        DC.W      'G ',GCmd-InvertBut.commands  ; G [address]: go
        DC.W      'DM',DMCmd-InvertBut.commands ; DM [address]: show memory
        DC.W      'SM',SMCmd-InvertBut.commands ; SM address values: change memory
        DC.W      'TD',TDCmd-InvertBut.commands ; TD: show the saved registers
        DC.W      'D@',DCmd-InvertBut.commands  ; D0-D7 [value]: show or change a data register
        DC.W      'A@',ACmd-InvertBut.commands  ; A0-A7 [value]: an address register
        DC.W      'PC',PCCmd-InvertBut.commands ; PC [value]
        DC.W      'SR',SRCmd-InvertBut.commands ; SR [value]
        DC.W      -1                            ; end of the table

;---------------------------------------------------------------------------------------------------
; GCmd                                                                                      $001776
;
; Command G. Without an address, the program continues: the registers, PC and SR come from the save
; area, with the changes that the user made there. With an address, the routine jumps to it with the
; registers and the stack of MicroBug.
;
; In:    A4, A6  start and end of the text after the command
;        4(SP)   the event record of MicroBug, 16 bytes. The data of DSErrorHandler is above it.
;                Without an address, the routine removes the two
; Out:   does not return to MicroBug
; Uses:  D0-D6, A0, A1, A4, and what the program at the address changes
; Apple: OS/StartMgr/StartAlert.a:737-747
;---------------------------------------------------------------------------------------------------
GCmd:
        BSR.W     ReadToken
        BEQ.S     GCmd.resume                   ; no address
        MOVE.L    D0,-(SP)
        BSR.W     OpenClip
        RTS                                     ; jump to the address
GCmd.resume:
        ADDA.W    #$14,SP                       ; remove the return address and the event record
        CLR.B     DSWndUpdate                   ; GetNextEvent then draws the windows behind the box again
        BRA.W     RTS2SysErr

;---------------------------------------------------------------------------------------------------
; MBDoErase                                                                                 $001790
;
; Erases a rectangle that the caller pushed on the stack, and removes it from the stack.
;
; In:    4(SP)   rectangle, 8 bytes
; Out:   the rectangle is off the stack
; Uses:  D0-D2, A0-A2, and what the grafProcs of the port change
; Name:  Apple, StartAlert.a:752
;---------------------------------------------------------------------------------------------------
MBDoErase:
        MOVEA.L   (SP)+,A2
        MOVE.L    SP,-(SP)                      ; SP points to the rectangle
        _EraseRect
        ADDQ.L    #8,SP
        JMP       (A2)

;---------------------------------------------------------------------------------------------------
; DMCmd                                                                                     $00179A
;
; Command DM. Shows 96 bytes of memory in 6 rows, each an address and 8 words.
;
; In:    A4, A6  start and end of the text after the command. Without an address, the routine starts
;        at `mbugNext`
; Out:   mbugDot   first address
;        mbugNext  address after the last word
; Uses:  D0-D6, A0-A4, and what the grafProcs of the port change
; Apple: OS/StartMgr/StartAlert.a:758-791
;---------------------------------------------------------------------------------------------------
DMCmd:
        MOVE.L    #$7001B0,-(SP)                ; erase the result rows
        CLR.L     -(SP)
        BSR.S     MBDoErase
        BSR.W     ReadXToken
        BCLR      #0,D0                         ; an odd address gives an address error
        MOVEA.L   D0,A3
        MOVE.L    D0,mbugDot
        MOVEQ     #5,D6                         ; 6 rows
        MOVEQ     #$F,D5
DMCmd.row:
        ADDI.W    #$F,D5                        ; 15 pixels down
        MOVE.W    #$A,-(SP)
        MOVE.W    D5,-(SP)
        _MoveTo
        MOVE.L    A3,D0
        BSR.S     Print6Hx
        MOVEQ     #7,D4                         ; 8 words
        MOVEQ     #$23,D3
DMCmd.word:
        ADDI.W    #$2D,D3                       ; 45 pixels to the right
        MOVE.W    D3,-(SP)
        MOVE.W    D5,-(SP)
        _MoveTo
        MOVE.W    (A3)+,D0
        BSR.S     Print4Hx
        DBF       D4,DMCmd.word
        DBF       D6,DMCmd.row
        MOVE.L    A3,mbugNext                   ; the next DM continues here
        RTS

;---------------------------------------------------------------------------------------------------
; Print6Hx                                                                                  $0017EA
;
; Draws D0 as 6 hexadecimal digits, for an address of 24 bits. Each of the 4 routines continues in
; the next: 6, 4, 2 and 1 digits.
;
; In:    D0.L  number
; Out:   none
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Name:  Apple, StartAlert.a:793
;---------------------------------------------------------------------------------------------------
Print6Hx:
        SWAP      D0                            ; bits 16-23 first
        BSR.S     Print2Hx
        SWAP      D0

;---------------------------------------------------------------------------------------------------
; Print4Hx                                                                                  $0017F0
;
; Draws the low word of D0 as 4 hexadecimal digits.
;
; In:    D0.W  number
; Out:   none
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Name:  Apple, StartAlert.a:797
;---------------------------------------------------------------------------------------------------
Print4Hx:
        MOVE.W    D0,-(SP)
        ROXR.W    #8,D0                         ; high byte first
        BSR.S     Print2Hx
        MOVE.W    (SP)+,D0

;---------------------------------------------------------------------------------------------------
; Print2Hx                                                                                  $0017F8
;
; Draws the low byte of D0 as 2 hexadecimal digits.
;
; In:    D0.B  number
; Out:   none
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Apple: OS/StartMgr/StartAlert.a:802-805
;---------------------------------------------------------------------------------------------------
Print2Hx:
        MOVE.W    D0,-(SP)
        ROR.W     #4,D0                         ; high digit first
        BSR.S     PUTHEX
        MOVE.W    (SP)+,D0

;---------------------------------------------------------------------------------------------------
; PUTHEX                                                                                    $001800
;
; Draws the low 4 bits of D0 as one hexadecimal digit.
;
; In:    D0    number, in bits 0-3
; Out:   D0.B  the digit in ASCII
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Apple: OS/StartMgr/StartAlert.a:807-817
;---------------------------------------------------------------------------------------------------
PUTHEX:
        ANDI.B    #$F,D0
        ORI.B     #'0',D0
        CMPI.B    #'9',D0
        BLE.S     PUTHEX.draw
        ADDQ.W    #7,D0                         ; from `:` to `A`
PUTHEX.draw:
        MOVE.L    D0,-(SP)
        MOVE.W    D0,-(SP)
        _DrawChar
        MOVE.L    (SP)+,D0
        RTS

;---------------------------------------------------------------------------------------------------
; SMCmd                                                                                     $00181A
;
; Command SM. Writes values to memory, one after the other, and then shows the memory. The number of
; digits of a value gives its size: 1-2 digits are 1 byte, 3-4 are 2 bytes, 5-6 are 3 bytes, more
; are 4 bytes.
;
; In:    A4, A6  start and end of the text after the command: an address, then values
; Out:   mbugDot  the address, even. mbugNext  the address 96 bytes after it
; Uses:  D0-D7, A0-A4, and what the grafProcs of the port change
; Apple: OS/StartMgr/StartAlert.a:819-838
;---------------------------------------------------------------------------------------------------
SMCmd:
        BSR.W     ReadXToken
        MOVEA.L   D0,A1
        LEA       mbugDot,A0
        MOVE.L    D0,(A0)+
        MOVE.L    D0,(A0)+                      ; mbugNext too: DMCmd starts there
        MOVE.W    #'DM',D7                      ; then Return shows the next memory
SMCmd.value:
        BSR.W     ReadToken
        BEQ.W     DMCmd                         ; no more values: show the memory
        MOVEA.L   A1,A2                         ; A2 = start of this value
        ; Write the bytes from the last to the first. Thus an odd address is correct too.
SMCmd.byte:
        MOVE.B    D0,-1(A2,D1.W)
        ASR.L     #8,D0
        ADDQ.L    #1,A1
        SUBQ.L    #1,D1
        BNE.S     SMCmd.byte
        BRA.S     SMCmd.value

;---------------------------------------------------------------------------------------------------
; TDCmd                                                                                     $001846
;
; Command TD. Shows the save area: D0-D7, A0-A7, PC, SR.
;
; In:    none
; Out:   none
; Uses:  D0-D6, A0-A4, and what the grafProcs of the port change
; Name:  Apple, StartAlert.a:842
;---------------------------------------------------------------------------------------------------
TDCmd:
        MOVE.L    #seRegs,mbugNext
        BRA.W     DMCmd

;---------------------------------------------------------------------------------------------------
; DCmd                                                                                      $001854
;
; Command D0-D7. Shows or changes a saved data register. The G command gives the new value to the
; program.
;
; In:    D0.B  digit of the register, in ASCII
;        A4, A6  start and end of the text after the command
; Out:   none
; Uses:  D0-D6, A0-A4, and what the grafProcs of the port change
; Name:  Apple, StartAlert.a:847
;---------------------------------------------------------------------------------------------------
DCmd:
        LEA       seRegs,A3
        BRA.S     SetR

;---------------------------------------------------------------------------------------------------
; ACmd                                                                                      $00185C
;
; Command A0-A7. Shows or changes a saved address register.
;
; In:    D0.B  digit of the register, in ASCII
;        A4, A6  start and end of the text after the command
; Out:   none
; Uses:  D0-D6, A0-A4, and what the grafProcs of the port change
; Name:  Apple, StartAlert.a:850
;---------------------------------------------------------------------------------------------------
ACmd:
        LEA       seRegs+$20,A3                 ; after D0-D7
        BRA.S     SetR

;---------------------------------------------------------------------------------------------------
; PCCmd                                                                                     $001864
;
; Command PC. Shows or changes the saved PC.
;
; In:    A4, A6  start and end of the text after the command
; Out:   none
; Uses:  D0-D6, A0-A4, and what the grafProcs of the port change
; Name:  Apple, StartAlert.a:853
;---------------------------------------------------------------------------------------------------
PCCmd:
        LEA       errPC,A3
        BRA.S     SetR0

;---------------------------------------------------------------------------------------------------
; SRCmd                                                                                     $00186C
;
; Command SR. Shows or changes the saved SR, a word.
;
; In:    A4, A6  start and end of the text after the command
; Out:   none
; Uses:  D0-D6, A0-A4, and what the grafProcs of the port change
; Name:  Apple, StartAlert.a:856
;---------------------------------------------------------------------------------------------------
SRCmd:
        LEA       errSR,A3
        BSR.S     ReadToken
        BEQ.S     SetR2                         ; no value: show it
        MOVE.W    D0,(A3)
        RTS

;---------------------------------------------------------------------------------------------------
; SetR                                                                                      $00187A
;
; Shows or changes one long word in the save area. The entry `SetR0` is for a known address, and
; `SetR2` shows only a word.
;
; In:    D0.B  digit of the register, in ASCII
;        A3    address of register 0
;        A4, A6  start and end of the text after the command
; Out:   none
; Uses:  D0-D6, A0-A4, and what the grafProcs of the port change
; Name:  Apple, StartAlert.a:862
; Apple: OS/StartMgr/StartAlert.a:862-883
;---------------------------------------------------------------------------------------------------
SetR:
        BSR.S     GetHex
        LSL.L     #2,D0                         ; 4 bytes for a register
        ADDA.L    D0,A3
SetR0:
        BSR.S     ReadToken
        BEQ.S     SetR.show                     ; no value: show it. ReadToken gave D6 = 0
        MOVE.L    D0,(A3)
        RTS
SetR2:
        MOVEQ     #-1,D6                        ; D6 not 0 = only a word
SetR.show:
        MOVE.L    #$7001B0,-(SP)
        CLR.L     -(SP)
        BSR.W     MBDoErase
        MOVE.L    #$300010,-(SP)                ; row 48, column 16
        _MoveTo
        MOVE.W    (A3)+,D0
        TST.W     D6
        BNE.S     SetR.lastWord                 ; SR: one word
        BSR.W     Print4Hx
        MOVE.W    (A3)+,D0
SetR.lastWord:
        BSR.W     Print4Hx
        RTS

;---------------------------------------------------------------------------------------------------
; GetHex                                                                                    $0018B0
;
; Changes an ASCII digit to its value. The routine does not find incorrect digits.
;
; In:    D0.B  digit in ASCII
; Out:   D0.L  0-15
; Uses:  D0
; Name:  Apple, StartAlert.a:885
;---------------------------------------------------------------------------------------------------
GetHex:
        ANDI.L    #$FF,D0
        CMPI.B    #'9',D0
        BLE.S     GetHex.digit
        SUBQ.B    #7,D0                         ; `A`-`F` to the codes after `9`
GetHex.digit:
        ANDI.B    #$F,D0
        RTS

;---------------------------------------------------------------------------------------------------
; ReadXToken                                                                                $0018C4
;
; Reads a value from the command text. If there are no more values, it gives the address in
; `mbugNext`.
;
; In:    A4, A6  start and end of the text after the command
; Out:   D0.L  the value
; Uses:  D0-D6, A0, A4
; Name:  Apple, StartAlert.a:898
;---------------------------------------------------------------------------------------------------
ReadXToken:
        BSR.S     ReadToken
        BNE.S     ReadXToken.1
        MOVE.L    mbugNext,D0
ReadXToken.1:
        RTS

;---------------------------------------------------------------------------------------------------
; ReadToken                                                                                 $0018D0
;
; Reads one value from the command text. A value is a hexadecimal number, `.` (the last address),
; `PC`, or a saved register, `RD0` to `RA7`. A minus sign before a number changes its sign, and each
; `@` before a number gives the long word at that address. A value can also be a sum, for example
; `RA7+10` or `@RA0-4`.
;
; In:    A4    next letter
;        A6    end of the text
; Out:   D0.L  the value
;        D1    size in bytes, from the number of digits: 0-4
;        Z     1: no value
;        A4    after the value
; Uses:  D0-D6, A0, A4
; Apple: OS/StartMgr/StartAlert.a:903-1040
;---------------------------------------------------------------------------------------------------
ReadToken:
        MOVEQ     #0,D4                         ; D4 = sum
        MOVEQ     #0,D6                         ; D6 = size of the largest number
        ; Read one number of the sum: D5 = digits, D3 = number of `@` signs, D1 = the number.
ReadToken.number:
        MOVEQ     #0,D5
        CLR.W     mbugSign
        MOVEQ     #0,D3
        MOVEQ     #0,D0
        MOVEQ     #0,D1
ReadToken.spaces:
        CMPA.L    A6,A4                         ; end of the text
        BGE.W     ReadToken.end
ReadToken.prefix:
        MOVE.B    (A4)+,D0
        CMPI.B    #$20,D0                       ; a space, or a code below it
        BLE.S     ReadToken.spaces
        CMPI.B    #'@',D0
        BNE.S     ReadToken.notAt
        ADDQ.W    #1,D3
        BRA.S     ReadToken.prefix
ReadToken.notAt:
        CMPI.B    #'+',D0
        BEQ.S     ReadToken.prefix
        CMPI.B    #'-',D0
        BNE.S     ReadToken.notSign
        NOT.B     mbugSign
        BRA.S     ReadToken.prefix
ReadToken.notSign:
        CMPI.B    #'$',D0
        BNE.W     ReadToken.name
        MOVEQ     #0,D0
        MOVE.B    (A4)+,D0                      ; the digit after `$`
ReadToken.digit:
        BSR.S     GetHex
        ADDQ.W    #1,D5
        LSL.L     #4,D1                         ; number = number * 16 + digit
        ADD.L     D0,D1
        CMPA.L    A6,A4
        BGE.S     ReadToken.end
        MOVE.B    (A4)+,D0                      ; a code below `0` is the end of the number, for example a space or `+`
        CMPI.B    #'0',D0
        BGE.S     ReadToken.digit
ReadToken.end:
        TST.W     D3
        BEQ.S     ReadToken.sign
        MOVEQ     #8,D5                         ; a long word
ReadToken.indirect:
        BCLR      #0,D1                         ; only even addresses
        MOVEA.L   D1,A0
        MOVE.L    (A0),D1
        SUBQ.W    #1,D3
        BNE.S     ReadToken.indirect
ReadToken.sign:
        TST.B     mbugSign
        BEQ.S     ReadToken.add
        NEG.L     D1
ReadToken.add:
        ADD.L     D1,D4
        ; Size of the number: (digits + 1) / 2 bytes, 4 at the most. The largest size of the sum is
        ; the size of the value.
        ADDQ.W    #1,D5
        LSR.W     #1,D5
        CMPI.W    #4,D5
        BLE.S     ReadToken.size
        MOVEQ     #4,D5
ReadToken.size:
        CMP.W     D6,D5
        BLE.S     ReadToken.next
        MOVE.W    D5,D6
ReadToken.next:
        CMPI.B    #'+',D0
        BEQ.S     ReadToken.again
        CMPI.B    #'-',D0
        BNE.S     ReadToken.return
ReadToken.again:
        MOVE.B    D0,-(A4)                      ; read the sign again as part of the next number
        BRA.W     ReadToken.number
ReadToken.return:
        MOVE.L    D4,D0
        MOVE.L    D6,D1                         ; also sets Z
        RTS
        ; Not `$`: a name or a number. D2 = number of letters to read: the letters of the
        ; name after the first one, and one more for the next letter.
ReadToken.name:
        CMPI.B    #'.',D0
        BNE.S     ReadToken.notDot
        MOVE.L    mbugDot,D1
        MOVEQ     #1,D2
ReadToken.long:
        MOVEQ     #8,D5                         ; 8 digits: a long word
ReadToken.skip:
        MOVE.B    (A4)+,D0
        SUBQ.W    #1,D2
        BNE.S     ReadToken.skip
        BRA.S     ReadToken.end
ReadToken.notDot:
        MOVE.W    D0,D2
        LSL.W     #8,D2
        MOVE.B    (A4),D2
        CMPI.W    #'PC',D2                      ; first 2 letters
        BNE.S     ReadToken.notPC
        MOVE.L    errPC,D1
        MOVEQ     #2,D2
        BRA.S     ReadToken.long
ReadToken.notPC:
        CMPI.B    #'R',D0
        BNE.W     ReadToken.digit               ; no name: a number
        CMPI.B    #'A',D2
        BNE.S     ReadToken.notA
        LEA       seRegs+$20,A0                 ; the saved A0 to A7
ReadToken.register:
        MOVEQ     #0,D2
        MOVE.B    1(A4),D2                      ; number of the register
        SUBI.W    #'0',D2
        BMI.W     ReadToken.digit               ; not 0-7: no register
        CMPI.W    #7,D2
        BGT.W     ReadToken.digit
        LSL.W     #2,D2
        MOVE.L    0(A0,D2.W),D1                 ; the register from the save area
        MOVEQ     #3,D2
        BRA.S     ReadToken.long
ReadToken.notA:
        CMPI.B    #'D',D2
        BNE.W     ReadToken.digit
        LEA       seRegs,A0
        BRA.S     ReadToken.register
MEMTEST:
        ; The exception vectors for the power-on tests and the Test Manager, $000-$0FF. Vectors
        ; 13-14 and 48-58 are for a 68020, an FPU and a PMMU.
        ; The addresses are absolute: the ROM is at $400000. StartTest1 copies the table to address
        ; 0 only after its tests. Then SysErrInit writes other vectors. No other code uses the
        ; table.
        DC.L      $00002000                     ; 0: stack pointer
        DC.L      StartTest1                    ; 1: PC
        DC.L      TstBusError                   ; 2: bus error
        DC.L      TstAdrError                   ; 3: address error
        DC.L      TstIllError                   ; 4: illegal instruction
        DC.L      TstZerError                   ; 5: zero divide
        DC.L      TstChkError                   ; 6: CHK
        DC.L      TstTrapV                      ; 7: TRAPV
        DC.L      TstPrivError                  ; 8: privilege violation
        DC.L      TstTrace                      ; 9: trace
        DC.L      TstLineA                      ; 10: line 1010
        DC.L      TstLineF                      ; 11: line 1111
        DC.L      TstNotAssigned                ; 12
        DC.L      TstCpProtocol                 ; 13: coprocessor protocol error
        DC.L      TstFormat                     ; 14: incorrect frame format
        DC.L      TstSpurInt                    ; 15: interrupt without a vector
        DC.L      TstNotAssigned,TstNotAssigned,TstNotAssigned,TstNotAssigned ; 16-19
        DC.L      TstNotAssigned,TstNotAssigned,TstNotAssigned,TstNotAssigned ; 20-23
        DC.L      TstSpurInt                    ; 24: spurious interrupt
        DC.L      TstInt1,TstInt2,TstInt3,TstInt4 ; 25-28: interrupt levels 1-4
        DC.L      TstInt5,TstInt6,TstInt7       ; 29-31: interrupt levels 5-7
        DC.L      TstTrapN,TstTrapN,TstTrapN,TstTrapN ; 32-35: TRAP #0-3
        DC.L      TstTrapN,TstTrapN,TstTrapN,TstTrapN ; 36-39
        DC.L      TstTrapN,TstTrapN,TstTrapN,TstTrapN ; 40-43
        DC.L      TstTrapN,TstTrapN,TstTrapN,TstTrapN ; 44-47: TRAP #12-15
        DC.L      TstFpBranch                   ; 48: FPU, branch on an unordered condition
        DC.L      TstFpInexact                  ; 49: FPU, inexact result
        DC.L      TstFpZeroDiv                  ; 50: FPU, zero divide
        DC.L      TstFpUnderflow                ; 51: FPU, underflow
        DC.L      TstFpOperand                  ; 52: FPU, operand error
        DC.L      TstFpOverflow                 ; 53: FPU, overflow
        DC.L      TstFpNaN                      ; 54: FPU, signaling NaN
        DC.L      TstNotAssigned                ; 55
        DC.L      TstMmuConfig                  ; 56: PMMU, configuration
        DC.L      TstMmuIllegal                 ; 57: PMMU, illegal operation
        DC.L      TstMmuAccess                  ; 58: PMMU, access level
        DC.L      TstNotAssigned                ; 59
        DC.L      TstNotAssigned,TstNotAssigned,TstNotAssigned,TstNotAssigned ; 60-63

;---------------------------------------------------------------------------------------------------
; TstBusError                                                                               $001AE8
;
; Exception in a test: bus error. If the flag `tmBusErrOK` is set, the handler goes back to the test
; through A6, with the stack pointer from A5. No code in this ROM sets that flag.
;
; The tests read the flag `tmExcp`, which these handlers set. But `StartTest1` writes their
; addresses to the vectors only after its tests. Thus after power-on, no handler of this table can
; start in the first tests.
;
; In:    (SP)  the exception frame
;        D7    flags of the Test Manager
;        A5    stack pointer of the test
;        A6    return address of the test
; Out:   D7.W  $FF01, for an error that the test does not expect
; Uses:  D7, SP
; Name:  ours. Apple: BusError, USTStartUp.a:514
;---------------------------------------------------------------------------------------------------
TstBusError:
        BTST      #tmBusErrOK,D7
        BEQ.S     TstBusError.error
        MOVEA.L   A5,SP                         ; the stack as before the exception
        JMP       (A6)
TstBusError.error:
        MOVE.W    #$FF01,D7
        BRA.W     TstException

;---------------------------------------------------------------------------------------------------
; TstAdrError                                                                               $001AFA
;
; Exception in a test: address error.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF02
; Uses:  D7
; Name:  ours. Apple: AdrError, USTStartUp.a:522
;---------------------------------------------------------------------------------------------------
TstAdrError:
        MOVE.W    #$FF02,D7
        BRA.W     TstException

;---------------------------------------------------------------------------------------------------
; TstIllError                                                                               $001B02
;
; Exception in a test: illegal instruction.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF03
; Uses:  D7
; Name:  ours. Apple: illError, USTStartUp.a:525
;---------------------------------------------------------------------------------------------------
TstIllError:
        MOVE.W    #$FF03,D7
        BRA.W     TstException

;---------------------------------------------------------------------------------------------------
; TstZerError                                                                               $001B0A
;
; Exception in a test: zero divide.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF04
; Uses:  D7
; Name:  ours. Apple: ZerError, USTStartUp.a:528
;---------------------------------------------------------------------------------------------------
TstZerError:
        MOVE.W    #$FF04,D7
        BRA.W     TstException

;---------------------------------------------------------------------------------------------------
; TstChkError                                                                               $001B12
;
; Exception in a test: CHK instruction.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF05
; Uses:  D7
; Name:  ours. Apple: ChkError, USTStartUp.a:531
;---------------------------------------------------------------------------------------------------
TstChkError:
        MOVE.W    #$FF05,D7
        BRA.W     TstException

;---------------------------------------------------------------------------------------------------
; TstTrapV                                                                                  $001B1A
;
; Exception in a test: TRAPV instruction.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF06
; Uses:  D7
; Name:  ours. Apple: xTrapx, USTStartUp.a:534
;---------------------------------------------------------------------------------------------------
TstTrapV:
        MOVE.W    #$FF06,D7
        BRA.W     TstException

;---------------------------------------------------------------------------------------------------
; TstPrivError                                                                              $001B22
;
; Exception in a test: privilege violation.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF07
; Uses:  D7
; Name:  ours. Apple: PrivError, USTStartUp.a:537
;---------------------------------------------------------------------------------------------------
TstPrivError:
        MOVE.W    #$FF07,D7
        BRA.W     TstException

;---------------------------------------------------------------------------------------------------
; TstTrace                                                                                  $001B2A
;
; Exception in a test: trace.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF08
; Uses:  D7
; Name:  ours. Apple: Trace, USTStartUp.a:540
;---------------------------------------------------------------------------------------------------
TstTrace:
        MOVE.W    #$FF08,D7
        BRA.W     TstException

;---------------------------------------------------------------------------------------------------
; TstLineA                                                                                  $001B32
;
; Exception in a test: line 1010 instruction, thus a trap.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF09
; Uses:  D7
; Name:  ours. Apple: LineA, USTStartUp.a:543
;---------------------------------------------------------------------------------------------------
TstLineA:
        MOVE.W    #$FF09,D7
        BRA.W     TstException

;---------------------------------------------------------------------------------------------------
; TstLineF                                                                                  $001B3A
;
; Exception in a test: line 1111 instruction.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF0A
; Uses:  D7
; Name:  ours. Apple: LineF, USTStartUp.a:546
;---------------------------------------------------------------------------------------------------
TstLineF:
        MOVE.W    #$FF0A,D7
        BRA.W     TstException

;---------------------------------------------------------------------------------------------------
; TstNotAssigned                                                                            $001B42
;
; Exception in a test: vectors without a function: 12, 16-23, 55 and 59-63.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF0B
; Uses:  D7
; Name:  ours. Apple: NotAss, USTStartUp.a:549
;---------------------------------------------------------------------------------------------------
TstNotAssigned:
        MOVE.W    #$FF0B,D7
        BRA.W     TstException

;---------------------------------------------------------------------------------------------------
; TstCpProtocol                                                                             $001B4A
;
; Exception in a test: coprocessor protocol error. The 68000 does not have this exception.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF0C
; Uses:  D7
; Name:  ours. Apple: cpProtocol, USTStartUp.a:552
;---------------------------------------------------------------------------------------------------
TstCpProtocol:
        MOVE.W    #$FF0C,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstFormat                                                                                 $001B50
;
; Exception in a test: incorrect format of an exception frame. The 68000 does not have this
; exception.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF0D
; Uses:  D7
; Name:  ours. Apple: FormatX, USTStartUp.a:555
;---------------------------------------------------------------------------------------------------
TstFormat:
        MOVE.W    #$FF0D,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstSpurInt                                                                                $001B56
;
; Exception in a test: interrupt without a source or without a vector.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF0E
; Uses:  D7
; Name:  ours. Apple: SpurInterrupt, USTStartUp.a:558
;---------------------------------------------------------------------------------------------------
TstSpurInt:
        MOVE.W    #$FF0E,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstTrapN                                                                                  $001B5C
;
; Exception in a test: TRAP #0 to TRAP #15.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF0F
; Uses:  D7
; Name:  ours. Apple: Trap#N, USTStartUp.a:561
;---------------------------------------------------------------------------------------------------
TstTrapN:
        MOVE.W    #$FF0F,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstInt1                                                                                   $001B62
;
; Exception in a test: interrupt level 1.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF10
; Uses:  D7
; Name:  ours. Apple: IntLevel1, USTStartUp.a:564
;---------------------------------------------------------------------------------------------------
TstInt1:
        MOVE.W    #$FF10,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstInt2                                                                                   $001B68
;
; Exception in a test: interrupt level 2.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF11
; Uses:  D7
; Name:  ours. Apple: IntLevel2, USTStartUp.a:567
;---------------------------------------------------------------------------------------------------
TstInt2:
        MOVE.W    #$FF11,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstInt3                                                                                   $001B6E
;
; Exception in a test: interrupt level 3.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF12
; Uses:  D7
; Name:  ours. Apple: IntLevel3, USTStartUp.a:570
;---------------------------------------------------------------------------------------------------
TstInt3:
        MOVE.W    #$FF12,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstInt4                                                                                   $001B74
;
; Exception in a test: interrupt level 4.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF13
; Uses:  D7
; Name:  ours. Apple: IntLevel4, USTStartUp.a:573
;---------------------------------------------------------------------------------------------------
TstInt4:
        MOVE.W    #$FF13,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstInt5                                                                                   $001B7A
;
; Exception in a test: interrupt level 5.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF14
; Uses:  D7
; Name:  ours. Apple: IntLevel5, USTStartUp.a:577
;---------------------------------------------------------------------------------------------------
TstInt5:
        MOVE.W    #$FF14,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstInt6                                                                                   $001B80
;
; Exception in a test: interrupt level 6.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF15
; Uses:  D7
; Name:  ours. Apple: IntLevel6, USTStartUp.a:583
;---------------------------------------------------------------------------------------------------
TstInt6:
        MOVE.W    #$FF15,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstInt7                                                                                   $001B86
;
; Exception in a test: interrupt level 7, from the programmer's button. Only this exception stops
; the tests, because it sets the flag `tmNMI`.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF16
; Uses:  D7
; Name:  ours. Apple: IntLevel7, USTStartUp.a:592
;---------------------------------------------------------------------------------------------------
TstInt7:
        MOVE.W    #$FF16,D7
        BSET      #tmNMI,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstFpBranch                                                                               $001B90
;
; Exception in a test: branch on an unordered condition in the FPU.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF17
; Uses:  D7
; Name:  ours. Apple: FPCP#1, USTStartUp.a:653
;---------------------------------------------------------------------------------------------------
TstFpBranch:
        MOVE.W    #$FF17,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstFpInexact                                                                              $001B96
;
; Exception in a test: inexact result in the FPU.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF18
; Uses:  D7
; Name:  ours. Apple: FPCP#2, USTStartUp.a:657
;---------------------------------------------------------------------------------------------------
TstFpInexact:
        MOVE.W    #$FF18,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstFpZeroDiv                                                                              $001B9C
;
; Exception in a test: zero divide in the FPU.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF19
; Uses:  D7
; Name:  ours. Apple: FPCP#3, USTStartUp.a:661
;---------------------------------------------------------------------------------------------------
TstFpZeroDiv:
        MOVE.W    #$FF19,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstFpUnderflow                                                                            $001BA2
;
; Exception in a test: underflow in the FPU.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF1A
; Uses:  D7
; Name:  ours. Apple: FPCP#4, USTStartUp.a:665
;---------------------------------------------------------------------------------------------------
TstFpUnderflow:
        MOVE.W    #$FF1A,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstFpOperand                                                                              $001BA8
;
; Exception in a test: operand error in the FPU.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF1B
; Uses:  D7
; Name:  ours. Apple: FPCP#5, USTStartUp.a:669
;---------------------------------------------------------------------------------------------------
TstFpOperand:
        MOVE.W    #$FF1B,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstFpOverflow                                                                             $001BAE
;
; Exception in a test: overflow in the FPU.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF1C
; Uses:  D7
; Name:  ours. Apple: FPCP#6, USTStartUp.a:673
;---------------------------------------------------------------------------------------------------
TstFpOverflow:
        MOVE.W    #$FF1C,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstFpNaN                                                                                  $001BB4
;
; Exception in a test: a NaN that gives an exception in the FPU.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF1D
; Uses:  D7
; Name:  ours. Apple: FPCP#7, USTStartUp.a:677
;---------------------------------------------------------------------------------------------------
TstFpNaN:
        MOVE.W    #$FF1D,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstMmuConfig                                                                              $001BBA
;
; Exception in a test: configuration error in the PMMU.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF1E
; Uses:  D7
; Name:  ours. Apple: PMMUConfig, USTStartUp.a:681
;---------------------------------------------------------------------------------------------------
TstMmuConfig:
        MOVE.W    #$FF1E,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstMmuIllegal                                                                             $001BC0
;
; Exception in a test: illegal operation in the PMMU.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF1F
; Uses:  D7
; Name:  ours. Apple: PMMUillegal, USTStartUp.a:685
;---------------------------------------------------------------------------------------------------
TstMmuIllegal:
        MOVE.W    #$FF1F,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstMmuAccess                                                                              $001BC6
;
; Exception in a test: access level error in the PMMU. All the handlers for exceptions end here, at
; `TstException`.
;
; The handler sets the flag `tmExcp` and goes back to the test. The test reads the flag at its end.
; Interrupt level 7 does not go back: it goes to the Sad Mac.
;
; The end of the handler has an error for the 68000. After a bus or address error, the CPU puts 4
; more words on top of SR and PC. The RTE here does not remove them. Thus SR and PC get incorrect
; values, and the test does not continue.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF20, and the flag tmExcp
; Uses:  D7, SP, SR
; Name:  ours. Apple: PMMUAccess, USTStartUp.a:689
;---------------------------------------------------------------------------------------------------
TstMmuAccess:
        MOVE.W    #$FF20,D7
TstException:
        BSET      #tmExcp,D7
        BTST      #tmNMI,D7
        BEQ.S     TstMmuAccess.continue         ; not the programmer's button
        MOVEA.W   #$2000,SP                     ; the same stack as in StartTest1
        JMP       Error1Handler(PC)
TstMmuAccess.continue:
        RTE                                     ; back to the test
