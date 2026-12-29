; SysErrInit.s
; Puts the exception handlers of the ROM into vectors 2-63
; $001284-$0012C6
;
; This introduction is about the 6 files from SysErrInit.s to AllocFakeRgns.s.
;
; These files get control after an error in a program or in the ROM. They save the state of the
; program. Then they call the debugger, or show the box with the bomb. The box has a message and
; buttons from a table in the System file. Without that table, the code goes to the Sad Mac of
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
; bit 7 is 1, a new exception does not change the saved registers, PC and SR. A bus or address error
; on a 68000 writes errBusInfo each time.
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
; WHERE TO START. Read SysErrInit, ToDeepShit, SysErr2 and DSErrorHandler.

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
