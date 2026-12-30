; _FC2X.s
; Library code for a program with a 68881: changes a number of type comp (a 64-bit integer) to
; extended
; $01671E-$01676A
;
; This introduction is about the 56 files from _FC2X.s to Delay.s.
;
; Gestalt tells a program about the machine and the system. The program gives _Gestalt a selector,
; usually 4 characters such as 'mach' or 'ram ', and gets a long as the answer. _NewGestalt adds a
; selector, and _ReplaceGestalt changes the function of one. GESTALTTRAP has the 3 calls.
;
; VARIABLES. INITGESTALT makes them in the system heap at the start. emGestalt in ExpandMem has
; their address:
;
;     $0  gesTable    the handle of the table
;     $4  gesCount    the number of entries, 33 after INITGESTALT
;     $8  gesRAMSize  MemTop at the start
;     $C  gesMachine  the type of the machine, BoxFlag + 6. It is 10 here
;     $E  gesScratch  space for a register of the memory unit
;
; TABLE. An entry has 8 bytes: the selector and the address of its function. The entries are in the
; sequence of the selectors, as numbers with a sign. The last entry has the largest possible
; selector and no function. The routine findLong finds an entry, or the position for a new one.
;
; FUNCTIONS. For each _Gestalt call, getGestalt calls the function of the selector. The function
; writes a long for the answer and gives a word for the error. The answer and the error are 0 before
; the call. The answer comes back in A0. 5 of the functions use _Gestalt again.
;
; ANSWERS. The list INITGESTALT.SelectorTable has the 32 selectors of the ROM, with the answers of
; this machine. The code is not only for the Portable. It also has parts for a VIA2, an RBV chip, NuBus
; slots, a 68020 or a 68881, and this machine does not use them. The table in getMachSpecific has 14
; types of machines. The selectors 'rbv ', 'via2', 'a/ux', 'slt1' and 'pgsz' give the error
; gestaltUnknownErr here.
;
; OTHER CODE. The first 3 files are library code for a program with a 68881. No code of the ROM
; calls them, and the 68000 cannot execute them. The files from NewSPtr.s to Delay.s let C code call
; traps: they get the arguments from the stack. Gestalt and the Notification Manager (GetPID.s) use
; most of them. The C code of Gestalt is newGestalt, removeLong and findLong. No code calls
; removeLong.

;---------------------------------------------------------------------------------------------------
; _FC2X                                                                                     $01671E
;
; Library code for a program with a 68881: changes a number of type comp (a 64-bit integer) to
; extended. The macros of Apple's SANEMacs881.a call it. No instruction and no table of this ROM
; uses it, and the 68000 of this machine cannot execute it.
;
; Name:  Apple, SANEMacs881.a:129
; In:    8(SP).L  address of the comp number
;        4(SP).L  address for the result, 12 bytes
; Out:   FP0 and the result  the number as extended. $8000000000000000 gives a NaN
; Uses:  FP0
;---------------------------------------------------------------------------------------------------
_FC2X:
        MOVEM.L   D0-D1,-(SP)
        MOVEM.L   ([$10.W,SP,ZA0.W]),D0-D1      ; D0 = the high long, D1 = the low long
        TST.L     D1
        BGT.S     _FC2X.sum                     ; more than 0: the two longs are a correct sum
        BEQ.S     _FC2X.lowZero
        ADDQ.L    #1,D0                         ; less than 0: the 68881 adds D1 with its sign, thus the high long must be 1 more
_FC2X.sum:
        FMOVE.L   D0,FP0
        FSCALE.W  #$20,FP0                      ; times 2^32
        FADD.L    D1,FP0
        BVC.S     _FC2X.done                    ; the V flag is that of the ADDQ
        FADD.S    #$5F800000,FP0                ; D0 went from $7FFFFFFF to $80000000: add 2^64
_FC2X.done:
        MOVEM.L   (SP)+,D0-D1
        FMOVE.X   FP0,([4.W,SP,ZA0.W])
        RTS
_FC2X.lowZero:
        NEG.L     D0                            ; is the number $8000000000000000, the NaN of comp?
        BVS.S     _FC2X.nan
        NEG.L     D0                            ; no: the old value
        BRA.S     _FC2X.sum
_FC2X.nan:
        FMOVE.S   #$7FC01400,FP0                ; the NaN with code 20
        BRA.S     _FC2X.done
