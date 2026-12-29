; SysErrInit.s
; Puts the ROM's exception handlers into vectors 2-63
; $00201C-$002066
;
; This introduction is about the 6 files from SysErrInit.s to AllocFakeRgns.s.
;
; This code gets control after an error in a program or in the ROM. It saves the state of the
; program. Then it calls the debugger, or shows the box with the bomb. The box has a message and
; buttons from a table in the System file. Without that table, it goes to the Sad Mac of CritErr in
; CritErr.s.
;
; VECTORS. The 68020 finds its exception vectors at the address in its register VBR. The start-up
; code sets them in 4 steps:
;
;     1. StartTest1 in MEMTEST.s sets VBR to MEMTEST, a table in MEMTEST.s. The tests can
;        thus get an exception before the RAM is good.
;     2. After its tests, StartTest1 copies this table to address 0 and sets VBR to 0. VBR
;        stays 0 while the system operates.
;     3. SysErrInit writes vectors 2-63. All of them come here.
;     4. InitXVectTables in InitXVectTables.s writes the vectors of interrupt levels 1-6, and
;        InitDispatcher in InitDispatcher.s writes the vector of the traps.
;
; The handlers of MEMTEST set a flag and an error code in D7. Two of them do not go back to the
; test. Level 7 starts the Test Manager, and level 6 switches the power off. An expected bus error
; only goes to the address in A6. The Test Manager sets VBR to MEMTEST again.
;
; FROM THE ERROR TO THE BOX. There are 2 sources of errors, and the two go to SysErr2:
;
;     exception    vector -> a BSR of GenExcps -> ToDeepShit, which makes the error number from the
;                  position of the BSR. Vectors 2-11 give errors 1-10. The programmer's switch gives
;                  19. An interrupt that has no other handler gives 13. All other vectors give 11.
;     _SysError    SystemError. The caller gives the error number in D0.
;
; SysErr2 calls the debugger if MacJmp shows that it can handle errors. For errors 13 and 19, an
; address in MacJmp is sufficient. If not, it calls DSErrorHandler, which draws the box. When the
; handler returns 0 in D0, the program continues with the registers, PC and SR from the save area.
;
; An alert is not always an error. The start-up code shows "Welcome to Macintosh" with _SysError.
; The file system uses it to tell the user that a disk is necessary. An alert without buttons does
; not wait for the user.
;
; THE FRAME. The frame of a 68020 is SR, PC and a format word, and some errors have more words after
; it. ToDeepShit moves only SR and PC to the save area. The saved SP points to the format word. To
; continue the program, SysErr2 puts SR and PC back in front of this word, and thus the RTE finds
; the full frame. _SysError comes through the trap dispatcher and has no frame. SystemError makes a
; format word of 0 for it, which is the frame of 4 words. The code for a 68000 has no function in
; this machine.
;
; THE SAD MAC IS DIFFERENT. CritErr shows only 2 numbers and does not return. It draws directly in
; the RAM of the video card, without QuickDraw, and then starts the Test Manager. The box uses
; QuickDraw and a font, and the program can continue after it. DSErrorHandler goes to CritErr when
; DSAlertTab is 0, for example before the start-up code opens the System file. The numbers are then
; $F and the error number.
;
; THE SAVE AREA. It has 128 bytes in low memory, from SEVarBase. CritErr also saves the registers
; there.
;
;     $0C30  SEVarBase  D0-D7, A0-A7
;     $0C70  sePC       PC
;     $0C74  seSR       SR
;     $0C84             the command line of MicroBug, 34 bytes, and then its variables
;
; MACJMP. It holds the address of the debugger, or 0. Its first byte has flags. Bit 7: the debugger
; or the error handler is active. Bit 6: the debugger can handle errors. Bit 5: it is in memory. If
; bit 7 is 1, a new exception does not change the saved state.
;
; THE ALERT TABLE. DSAlertTab points to the resource 'DSAT' 0 during the start, and then to 'DSAT'
; 2. BootMe in MYBOOT.s reads them. A table is a count and then the entries: an ID, a size
; and the data. FindObject finds an entry by its ID.
;
;     alert      5 IDs: text, text, icon, procedure, list of buttons. Its ID is the error number.
;                If an error has no alert, the first alert of the table is for it
;     text       position, then letters. `/` starts a new row, and 0 is the end. The text of a
;                button has no position
;     icon       rectangle, then the dots. For alert numbers below 0 or above 29, a 'cicn' with
;                the ID of the icon replaces the dots with a color icon
;     buttons    count, then for each button: ID of the text, rectangle, ID of the procedure
;     procedure  68000 code
;
; If RestProc is not 0, the handler uses the next list of buttons, which also has Resume.
;
; The positions in the table are for a screen of 512 * 342 pixels. DrawSysErr calculates the place
; of the box from the size of the main screen, and writes the distance from the usual place to
; DSCtrAdj. ShowErrorAlert then moves its port by this distance.
;
; MICROBUG. The programmer's switch gives error 19. If MacJmp has a debugger, SysErr2 calls it. If
; not, and if there is an alert table, ShowErrorAlert starts MicroBug, a small debugger with an
; empty box as its window. It reads its command line from the event queue, with interrupts on.
;
;     G [address]            continue the program, or jump to the address
;     DM [address]           show 96 bytes of memory
;     SM address values      change memory
;     TD                     show the first 96 bytes of the save area
;     D0-D7, A0-A7, PC, SR   show a saved register, or give it a new value
;
; Return without a command starts the last command again. ReadToken reads the values: hexadecimal
; numbers, sums, saved registers such as RA7, `.` for the last address, and `@` for the long at an
; address. DM shows an address with 6 digits, thus with 24 bits. The code does not change the
; address mode of the program.

;---------------------------------------------------------------------------------------------------
; SysErrInit                                                                                $00201C
;
; Puts the ROM's exception handlers into vectors 2-63. Then it clears the save area for errors (128
; bytes at `SEVarBase`) and records that no debugger is there.
;
; Each of the vectors 2-11 gets a different BSR instruction in the table `GenExcps`. The interrupt
; levels 1-6 have the same BSR, and level 7 has its own routine. All other vectors have one more
; BSR. InitXVectTables writes the interrupt vectors again later.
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
        MOVEQ     #5,D0                         ; vectors 25-30, interrupt levels 1-6
SysErrInit.interrupt:
        MOVE.L    A2,(A0)+
        DBF       D0,SysErrInit.interrupt
        LEA       NMIEXCP(PC),A2                ; vector 31, the programmer's button
        MOVE.L    A2,(A0)+
        MOVEQ     #$1F,D0                       ; vectors 32-63: TRAP #0-15 and the remaining vectors
SysErrInit.trap:
        MOVE.L    A1,(A0)+
        DBF       D0,SysErrInit.trap
        CLR.B     NMIFlag                       ; the button can call the debugger
        LEA       SEVarBase,A0
        MOVEQ     #$1F,D0                       ; 32 long words
SysErrInit.clear:
        CLR.L     (A0)+
        DBF       D0,SysErrInit.clear
        CLR.L     MacJmp                        ; no debugger
        JMP       (A6)
