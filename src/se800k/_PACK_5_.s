; _PACK_5_.s
; PACK 5: elementary functions (Toolbox/SANE/Elems68K1.a, Elems68K2.a, Elems68K3.a)
; $01B11A-$01C180
;
; This package has the functions of SANE that are more than arithmetic: logarithms, powers, 2
; financial functions, sin, cos, tan, atan, and a random number. It calls PACK 4 (_FP68K) for each
; step. The start of _PACK_4_.s tells about the number formats and the environment. No other
; code in this ROM calls PACK 5.
;
; THE OPERATION CODE. It is not the operation word of PACK 4. Bits 7-1 are the index into ELEMSTAB.
; Bit 15 tells that there is a source. Bit 14 tells that there is also a source 2. Each operand is
; an extended number, but the power i of FOXPWRI is a 16-bit integer.
;
;                          destination    source       source 2
;     one operand          x, result      -            -
;     x^i, x^y             x, result      i or y       -
;     Compound, Annuity    result         periods n    rate r
;
; REGISTERS AND CELLS. START_PACK5 prepares them for all the functions. A4 has the address of the
; destination, D4 that of the source, and D5 that of source 2. D3 is the operation code. D1 and D2
; have the classes of the operands. The frame has 6 cells for temporary values: the integers I and J
; and the extended numbers W, X, Y and Z.
;
; EXCEPTIONS. START_PACK5 saves the environment of the caller and sets it to 0. Thus the steps give
; extended results. At the end, RESULTDELIVERED puts the environment back and adds the flags. Only
; there can an exception call the halt procedure. The steps can set flags that are not correct for
; the result. For this, the package has small routines that clear, set or test a flag: CLEARUFLOW,
; FORCEINEXACT, TESTOFLOW and others.
;
; THE METHOD. Most functions first change the operand into a small number. Then they calculate the
; quotient of 2 polynomials for it. POLYEVAL calculates each of them from a table. The tables are at
; the end of the module.
;
;     logarithm        x = 2^L * q. LOGAPPROX calculates log2(q), and the result is L + log2(q).
;     power of 2       x = k + f. EXPAPPROX calculates 2^f - 1. The code adds 1, and then SCALBXX
;                      multiplies by 2^k.
;     base e           The code is the same, but it also multiplies or divides by ln(2).
;     sin, cos, tan    TRIGREDUCTION makes the remainder of a division by pi/2.
;     atan             ATANGUTS uses 1/x if x is more than 1.
;
; XPWRY, Compound and Annuity call the full package again, for example with FOLOG2X and FOEXP2X.
;
; WHERE TO START. Read START_PACK5 and RESULTDELIVERED, then EXPTOP with SPLIT2 and EXPAPPROX.
;
; FAULTS. CLASSIFY has a fault.

rom.end:

        DC.L      $C0001066,$00000054           ; block header of the Memory Manager: size, and offset of the master pointer in the zone

;---------------------------------------------------------------------------------------------------
; _PACK_5_                                                                                  $01B122
;
; PACK 5, the elementary functions of SANE: logarithms, powers, financial and trigonometric
; functions, and random numbers. The trap _Elems68K jumps here. The package calculates all with
; extended numbers (80 bits), and calls PACK 4 (_FP68K) for each arithmetic operation.
;
; In:    4(SP).W  operation code
;        6(SP).L  address of the destination, an extended number. It is also the operand of
;        functions with one operand
;        $A(SP).L  address of the source, if the operation code has bit 15
;        $E(SP).L  address of source 2, if the operation code also has bit 14
; Out:   the result in the destination. The package removes the arguments.
; Uses:  none
; Apple: Toolbox/SANE/Elems68K1.a:131-140
;---------------------------------------------------------------------------------------------------
_PACK_5_:
        BRA.S     START_PACK5
        DC.W      0                             ; the standard header of a code resource: flags
        DC.L      'PACK'                        ; type
        DC.W      5                             ; ID
        DC.W      1                             ; version

;---------------------------------------------------------------------------------------------------
; START_PACK5                                                                               $01B12E
;
; The start of all operations. It saves the registers, prepares the stack for the end, and finds the
; class of each operand. Then it goes to the code of the operation.
;
; The stack trick: the routine writes the return address in the position of the last argument. The
; high word of the old return address gets the number of bytes to that position. Thus one exit is
; sufficient for 1, 2 or 3 operands.
;
; In:    the stack of _PACK_5_
; Out:   D3.L  operation code
;        A4.L  destination
;        D4.L  source
;        D5.L  source 2. If there is none: the destination
;        D1.W  class of D5, less FCINF: low byte 0 = infinity, 1 = zero, 2 = normal, 3 = denormal.
;        Bit 15 = the sign
;        D2.W  class of D4, in the same form. $0C if there is no source, or if it is an integer
;        A6.L  frame with the cells I, J, W, X, Y and Z
; Uses:  D0-D5, A0, A3, A4, A6 at the jump to the operation. RESULTDELIVERED restores them
; Name:  Apple, Elems68K1.a:142 (START)
; Apple: Toolbox/SANE/Elems68K1.a:142-218
;---------------------------------------------------------------------------------------------------
START_PACK5:
        LINK.W    A6,#-elLock
        MOVEM.L   D0-A4,-(SP)
        MOVEQ     #0,D3
        ; Lock the package, because the Memory Manager can move or purge a package from a file. This
        ; is not necessary for the copy in ROM.
        MOVEA.L   AppPacks+20,A0                ; the handle of PACK 5
        MOVE.B    (A0),-elLock(A6)
        BSET      #7,(A0)                       ; the lock bit of the master pointer
        LEA       elReturn(A6),A3               ; A3 = position of the return address
        LEA       elArgs(A6),A0
        MOVE.W    (A0)+,D3                      ; operation code
        BPL.S     DSTONLY                       ; one operand
        MOVEA.L   (A0)+,A4                      ; destination
        MOVE.L    (A0),D4                       ; source
        BTST      #OP3ADRS,D3
        BNE.S     START_PACK5.HAVESRC2          ; 3 operands
        ; Two operands.
        MOVE.L    (A3),(A0)                     ; the return address replaces the address of the source
        MOVE.W    #KI2ADRS,(A3)                 ; the distance to it, from the old return address
        MOVE.L    A4,D5                         ; there is no source 2
        MOVEQ     #$F,D2                        ; a class that is not a NaN
        CMPI.W    #OPXPWRI,D3                   ; FOXPWRI: the source is an integer, not an extended number
        BEQ.S     START_PACK5.CLASSSKIP
START_PACK5.CLASSCOM:
        MOVEA.L   D4,A0                         ; find the class of the source
        BSR.S     CLASSIFY
        MOVE.W    D0,D2                         ; D2 = class of the source
START_PACK5.CLASSSKIP:
        BRA.S     CLASSDSTORSRC2
        ; Three operands: Compound and Annuity.
START_PACK5.HAVESRC2:
        ADDQ.L    #4,A0
        MOVE.L    (A0),D5                       ; source 2
        MOVE.L    (A3),(A0)                     ; the return address replaces its address
        MOVE.W    #KI3ADRS,(A3)
        BRA.S     START_PACK5.CLASSCOM

;---------------------------------------------------------------------------------------------------
; CLASSIFY                                                                                  $01B17E
;
; Finds the class of an extended number.
;
; The code after the subroutine is the other part of START_PACK5. It has the functions with one
; operand, the test for NaNs, and the jump to the operation.
;
; In:    A0.L  address of the number
;        A6.L  frame of the package, with cell I
; Out:   D0.W  FCSNAN (1), FCQNAN, FCINF, FCZERO, FCNORM or FCDENORM (6). Bit 15 = the sign
; Uses:  D0, cell I
; Apple: Toolbox/SANE/Elems68K1.a:228-334
;---------------------------------------------------------------------------------------------------
CLASSIFY:
        PEA       (A0)
        PEA       -elCellI(A6)
        MOVE.W    #FOCLASS,-(SP)
        _FP68K
        MOVE.W    -elCellI(A6),D0               ; the class, negative for a negative number
        BPL.S     CLASSIFY.exit
        NEG.W     D0
        ORI.W     #$8000,D0                     ; the sign goes into bit 15
CLASSIFY.exit:
        RTS
DSTONLY:
        ; One operand.
        MOVEQ     #$F,D2                        ; a class that is not a NaN
        MOVEA.L   (A0),A4                       ; destination
        MOVE.L    (A3),(A0)                     ; the return address replaces its address
        MOVE.W    #KI1ADRS,(A3)
        MOVE.L    A4,D5                         ; there is no source 2
CLASSDSTORSRC2:
        ; All forms continue here.
        MOVEA.L   D5,A0
        BSR.S     CLASSIFY
        MOVE.W    D0,D1                         ; D1 = class of source 2 or the destination
        ; Save the environment of the caller, and set the default: no exceptions, no halts, round to
        ; nearest.
        PEA       -elEnv(A6)
        MOVE.W    #FOPROCENTRY,-(SP)
        _FP68K
        ; A NaN as operand gives a NaN as result. If the source is a NaN, add the operands: PACK 4
        ; selects the correct NaN of the two. In Compound and Annuity, the result can have the
        ; address of the source. Then the copy replaces the NaN, and the result is 2 * r.
        SUBQ.B    #FCINF,D2
        BGE.S     CLASSIFY.NOT2NANS             ; the source is not a NaN
        MOVEA.L   D5,A0
        MOVEA.L   A4,A1
        BSR.S     A0TOA1
        MOVE.L    D4,-(SP)
        PEA       (A4)
        CLR.W     -(SP)                         ; FOADD
        _FP68K
        BRA.S     CLASSIFY.NANEXIT
        ; Only the other operand is a NaN: copy it. The copy operation also finds a signaling NaN.
CLASSIFY.NOT2NANS:
        SUBQ.B    #FCINF,D1
        BGE.S     CLASSIFY.liftoff              ; no NaN
        MOVE.L    D5,-(SP)
        PEA       (A4)
        MOVE.W    #FOZ2X,-(SP)
        _FP68K
CLASSIFY.NANEXIT:
        BRA.W     RESULTDELIVERED
        ; Jump to the operation. The low byte of the code is the index into the table.
CLASSIFY.liftoff:
        MOVE.W    D3,D0
        ANDI.W    #OPMASK,D0
        MOVE.W    ELEMSTAB(PC,D0.W),D0
        JMP       CLASSIFY.liftoff(PC,D0.W)
ELEMSTAB:
        DC.W      LOGTOP-CLASSIFY.liftoff       ; $0000 FOLNX: ln(x)
        DC.W      LOGTOP-CLASSIFY.liftoff       ; $0002 FOLOG2X: log2(x)
        DC.W      LOGTOP-CLASSIFY.liftoff       ; $0004 FOLN1X: ln(1 + x)
        DC.W      LOGTOP-CLASSIFY.liftoff       ; $0006 FOLOG21X: log2(1 + x)
        DC.W      EXPTOP-CLASSIFY.liftoff       ; $0008 FOEXPX: e^x
        DC.W      EXPTOP-CLASSIFY.liftoff       ; $000A FOEXP2X: 2^x
        DC.W      EXP1TOP-CLASSIFY.liftoff      ; $000C FOEXP1X: e^x - 1
        DC.W      EXP1TOP-CLASSIFY.liftoff      ; $000E FOEXP21X: 2^x - 1
        DC.W      XPWRITOP-CLASSIFY.liftoff     ; $8010 FOXPWRI: x^i, i = integer
        DC.W      XPWRYTOP-CLASSIFY.liftoff     ; $8012 FOXPWRY: x^y
        DC.W      COMPOUNDTOP-CLASSIFY.liftoff  ; $C014 FOCOMPOUND: Compound, (1 + r)^n
        DC.W      ANNUITYTOP-CLASSIFY.liftoff   ; $C016 FOANNUITY: Annuity
        DC.W      SINTOP-CLASSIFY.liftoff       ; $0018 FOSINX: sin(x)
        DC.W      COSTOP-CLASSIFY.liftoff       ; $001A FOCOSX: cos(x)
        DC.W      TANTOP-CLASSIFY.liftoff       ; $001C FOTANX: tan(x)
        DC.W      ATANTOP-CLASSIFY.liftoff      ; $001E FOATANX: arctan(x)
        DC.W      RANDTOP-CLASSIFY.liftoff      ; $0020 FORANDX: the next random number

;---------------------------------------------------------------------------------------------------
; A0TOA1                                                                                    $01B20A
;
; Copies an extended number, 10 bytes.
;
; In:    A0.L  the number
;        A1.L  address for the copy
; Out:   A1.L  the same address. A0 is 8 larger
; Uses:  A0
; Apple: Toolbox/SANE/Elems68K1.a:342-347
;
;---------------------------------------------------------------------------------------------------
A0TOA1:
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.W    (A0),(A1)
        SUBQ.L    #8,A1
        RTS

;---------------------------------------------------------------------------------------------------
; POLYEVAL                                                                                  $01B214
;
; Calculates a polynomial with the procedure of Horner: result = coefficient 1, then result = result
; * x + next coefficient. The table has the degree (a word), and then the coefficients, with that of
; the highest power first.
;
; In:    A0.L  address for the result
;        A1.L  table
;        A2.L  address of x
; Out:   (A0)  the result
;        A1.L  the address after the table
; Uses:  D0, A1
; Apple: Toolbox/SANE/Elems68K1.a:366-385
;---------------------------------------------------------------------------------------------------
POLYEVAL:
        MOVE.W    (A1)+,D0                      ; the degree
        PEA       (A1)
        PEA       (A0)
        MOVE.W    #FOZ2X,-(SP)                  ; result = coefficient 1
        _FP68K
POLYEVAL.POLYLOOP:
        PEA       (A2)                          ; each coefficient
        PEA       (A0)
        MOVE.W    #FOMUL,-(SP)                  ; * x
        _FP68K
        ADDQ.L    #8,A1                         ; the next coefficient, 10 bytes
        ADDQ.L    #2,A1
        PEA       (A1)
        PEA       (A0)
        CLR.W     -(SP)                         ; FOADD
        _FP68K
        SUBQ.W    #1,D0
        BGT.S     POLYEVAL.POLYLOOP
        ADDQ.L    #8,A1
        ADDQ.L    #2,A1
        RTS

;---------------------------------------------------------------------------------------------------
; CLEARUFLOW                                                                                $01B240
;
; Clears the flag of the exception Underflow. This routine and the 3 after it set D0 and continue at
; CLEARX.
;
; In:    none
; Out:   none
; Uses:  D0
; Apple: Toolbox/SANE/Elems68K1.a:393-395
;---------------------------------------------------------------------------------------------------
CLEARUFLOW:
        MOVEQ     #FBUFLOW,D0
        BRA.S     CLEARX

;---------------------------------------------------------------------------------------------------
; CLEAROFLOW                                                                                $01B244
;
; Clears the flag of the exception Overflow.
;
; In:    none
; Out:   none
; Uses:  D0
; Apple: Toolbox/SANE/Elems68K1.a:396-398
;---------------------------------------------------------------------------------------------------
CLEAROFLOW:
        MOVEQ     #FBOFLOW,D0
        BRA.S     CLEARX

;---------------------------------------------------------------------------------------------------
; CLEARINVALID                                                                              $01B248
;
; Clears the flag of the exception Invalid.
;
; In:    none
; Out:   none
; Uses:  D0
; Apple: Toolbox/SANE/Elems68K1.a:399-401
;---------------------------------------------------------------------------------------------------
CLEARINVALID:
        MOVEQ     #FBINVALID,D0
        BRA.S     CLEARX

;---------------------------------------------------------------------------------------------------
; CLEARINEXACT                                                                              $01B24C
;
; Clears the flag of the exception Inexact. The code below also has the last part of all routines
; that clear, set or test a flag.
;
; In:    none
; Out:   none
; Uses:  D0
; Apple: Toolbox/SANE/Elems68K1.a:402-414
;---------------------------------------------------------------------------------------------------
CLEARINEXACT:
        MOVEQ     #FBINEXACT,D0
CLEARX:
        SUBQ.L    #2,SP                         ; space for the environment word
        PEA       (SP)
        MOVE.W    #FOGETENV,-(SP)
        _FP68K
        BCLR      D0,(SP)                       ; the exception flags are in the high byte
        PEA       (SP)
        MOVE.W    #FOSETENV,-(SP)
        _FP68K
CLEAREXIT:
        ADDQ.L    #2,SP
        TST.B     D0                            ; for the TEST routines
        RTS

;---------------------------------------------------------------------------------------------------
; FORCEOFLOW                                                                                $01B268
;
; Sets the flag of the exception Overflow. This routine and the 4 after it set D0 and continue at
; FORCEX. The package operates without halts. Thus the flag has no effect until RESULTDELIVERED.
;
; In:    none
; Out:   none
; Uses:  D0
; Apple: Toolbox/SANE/Elems68K1.a:421-423
;---------------------------------------------------------------------------------------------------
FORCEOFLOW:
        MOVEQ     #FBOFLOW,D0
        BRA.S     FORCEX

;---------------------------------------------------------------------------------------------------
; FORCEUFLOW                                                                                $01B26C
;
; Sets the flag of the exception Underflow.
;
; In:    none
; Out:   none
; Uses:  D0
; Apple: Toolbox/SANE/Elems68K1.a:424-426
;---------------------------------------------------------------------------------------------------
FORCEUFLOW:
        MOVEQ     #FBUFLOW,D0
        BRA.S     FORCEX

;---------------------------------------------------------------------------------------------------
; FORCEDIVZER                                                                               $01B270
;
; Sets the flag of the exception Divide-by-zero.
;
; In:    none
; Out:   none
; Uses:  D0
; Apple: Toolbox/SANE/Elems68K1.a:427-429
;---------------------------------------------------------------------------------------------------
FORCEDIVZER:
        MOVEQ     #FBDIVZER,D0
        BRA.S     FORCEX

;---------------------------------------------------------------------------------------------------
; FORCEINVALID                                                                              $01B274
;
; Sets the flag of the exception Invalid.
;
; In:    none
; Out:   none
; Uses:  D0
; Apple: Toolbox/SANE/Elems68K1.a:430-432
;---------------------------------------------------------------------------------------------------
FORCEINVALID:
        MOVEQ     #FBINVALID,D0
        BRA.S     FORCEX

;---------------------------------------------------------------------------------------------------
; FORCEINEXACT                                                                              $01B278
;
; Sets the flag of the exception Inexact.
;
; In:    none
; Out:   none
; Uses:  D0
; Apple: Toolbox/SANE/Elems68K1.a:433-439
;---------------------------------------------------------------------------------------------------
FORCEINEXACT:
        MOVEQ     #FBINEXACT,D0
FORCEX:
        MOVE.W    D0,-(SP)
        PEA       (SP)
        MOVE.W    #FOSETXCP,-(SP)
        _FP68K
        BRA.S     CLEAREXIT

;---------------------------------------------------------------------------------------------------
; TESTDIVZER                                                                                $01B286
;
; Tests the flag of the exception Divide-by-zero. This routine and the 4 after it set D0 and
; continue at TESTX.
;
; In:    none
; Out:   Z flag = 1 if the exception did not occur
; Uses:  D0
; Apple: Toolbox/SANE/Elems68K1.a:445-447
;---------------------------------------------------------------------------------------------------
TESTDIVZER:
        MOVEQ     #FBDIVZER,D0
        BRA.S     TESTX

;---------------------------------------------------------------------------------------------------
; TESTUFLOW                                                                                 $01B28A
;
; Tests the flag of the exception Underflow.
;
; In:    none
; Out:   Z flag = 1 if the exception did not occur
; Uses:  D0
; Apple: Toolbox/SANE/Elems68K1.a:448-450
;---------------------------------------------------------------------------------------------------
TESTUFLOW:
        MOVEQ     #FBUFLOW,D0
        BRA.S     TESTX

;---------------------------------------------------------------------------------------------------
; TESTOFLOW                                                                                 $01B28E
;
; Tests the flag of the exception Overflow.
;
; In:    none
; Out:   Z flag = 1 if the exception did not occur
; Uses:  D0
; Apple: Toolbox/SANE/Elems68K1.a:451-453
;---------------------------------------------------------------------------------------------------
TESTOFLOW:
        MOVEQ     #FBOFLOW,D0
        BRA.S     TESTX

;---------------------------------------------------------------------------------------------------
; TESTINVALID                                                                               $01B292
;
; Tests the flag of the exception Invalid.
;
; In:    none
; Out:   Z flag = 1 if the exception did not occur
; Uses:  D0
; Apple: Toolbox/SANE/Elems68K1.a:454-456
;---------------------------------------------------------------------------------------------------
TESTINVALID:
        MOVEQ     #FBINVALID,D0
        BRA.S     TESTX

;---------------------------------------------------------------------------------------------------
; TESTINEXACT                                                                               $01B296
;
; Tests the flag of the exception Inexact.
;
; In:    none
; Out:   Z flag = 1 if the exception did not occur
; Uses:  D0
; Apple: Toolbox/SANE/Elems68K1.a:457-464
;---------------------------------------------------------------------------------------------------
TESTINEXACT:
        MOVEQ     #FBINEXACT,D0
TESTX:
        MOVE.W    D0,-(SP)
        PEA       (SP)
        MOVE.W    #FOTESTXCP,-(SP)              ; the answer goes into the high byte of the word
        _FP68K
        MOVE.B    (SP),D0
        BRA.S     CLEAREXIT                     ; remove the word and set the Z flag

;---------------------------------------------------------------------------------------------------
; SCALBXX                                                                                   $01B2A6
;
; Calculates (A0) * 2^(A1), where (A1) is an integer in the form of an extended number. The scale
; operation of PACK 4 accepts only a 16-bit integer. Thus a larger power uses 2 steps, and each step
; has a maximum of 32767. This is sufficient for an overflow or underflow of all numbers.
;
; In:    A0.L  the number, and the result
;        A1.L  the power
;        A6.L  frame of the package, with the cells J and Y
; Out:   (A0)  the result
; Uses:  A3, cells J and Y
; Apple: Toolbox/SANE/Elems68K1.a:473-520
;---------------------------------------------------------------------------------------------------
SCALBXX:
        MOVE.W    #MAXINT,-elCellJ(A6)
        LEA       -elCellY+10(A6),A3            ; the end of cell Y
        MOVE.L    fpSigLo(A1),-(A3)             ; copy the power to Y, from the end to the start
        MOVE.L    fpSigHi(A1),-(A3)
        MOVE.W    (A1),-(A3)
        BCLR      #7,(A3)                       ; Y = |power|
        BSR.S     VSMAXINT
        BGE.S     SCALBXX.SKIPFIRSTSCALB        ; not more than 32767: one step
        PEA       FPKMAXINT(PC)
        PEA       (A3)
        MOVE.W    #FOSUB,-(SP)                  ; Y = Y - 32767
        _FP68K
        TST.B     (A1)                          ; the sign of the power
        BPL.S     SCALBXX.first
        NEG.W     -elCellJ(A6)
SCALBXX.first:
        BSR.S     SCALEINT                      ; step 1: 32767 or -32767
SCALBXX.SKIPFIRSTSCALB:
        BSR.S     VSMAXINT
        BGE.S     SCALBXX.rest
        PEA       FPKMAXINT(PC)                 ; more than 32767 again: use 32767
        BRA.S     SCALBXX.convert
SCALBXX.rest:
        PEA       (A3)
SCALBXX.convert:
        PEA       -elCellJ(A6)
        MOVE.W    #FFINT+FOX2Z,-(SP)            ; J = Y as an integer
        _FP68K
        TST.B     (A1)
        BPL.S     SCALEINT
        NEG.W     -elCellJ(A6)

;---------------------------------------------------------------------------------------------------
; SCALEINT                                                                                  $01B2F6
;
; Calculates (A0) * 2^J, where J is the integer in cell J. SCALBXX calls it for its first step and
; continues into it for the last step.
;
; In:    A0.L  the number, and the result
;        A6.L  frame of the package. Cell J has the power
; Out:   (A0)  the result
; Uses:  none
; Apple: Toolbox/SANE/Elems68K1.a:525-529
;---------------------------------------------------------------------------------------------------
SCALEINT:
        PEA       -elCellJ(A6)
        PEA       (A0)
        MOVE.W    #FFINT+FOSCALB,-(SP)
        _FP68K
        RTS

;---------------------------------------------------------------------------------------------------
; VSMAXINT                                                                                  $01B304
;
; Compares 32767 with the number in cell Y.
;
; In:    A6.L  frame of the package. Cell Y has the number
; Out:   condition codes: GE if Y is not larger than 32767
; Uses:  none
; Apple: Toolbox/SANE/Elems68K1.a:534-538
;---------------------------------------------------------------------------------------------------
VSMAXINT:
        PEA       -elCellY(A6)
        PEA       FPKMAXINT(PC)                 ; 32767
        MOVE.W    #FOCMP,-(SP)
        _FP68K
        RTS

;---------------------------------------------------------------------------------------------------
; LOGTOP                                                                                    $01B314
;
; The operations ln(x), log2(x), ln(1 + x) and log2(1 + x). All of them calculate log2(1 + t) with
; LOGAPPROX, for a small t. Then ln is log2 * ln(2).
;
; Special values: log(+infinity) = +infinity, log(0) = -infinity with Divide-by-zero, and log(1 + 0)
; = 0. A negative x gives a NaN. For log(1 + x), only an x less than -1 does this, and x = -1 gives
; -infinity with Divide-by-zero.
;
; In:    A4.L  x, and the result
;        D1.W  class of x
;        D3.W  operation code
; Out:   goes to RESULTDELIVERED
; Uses:  D0-D7, A0-A4, A6, cells J, W, X and Y. The registers get the values of the caller of the
;        package
; Apple: Toolbox/SANE/Elems68K1.a:554-705
;---------------------------------------------------------------------------------------------------
LOGTOP:
        SUBQ.B    #1,D1
        BPL.S     LOGTOP.LOGFINITE              ; x is not infinity
        TST.W     D1
        BPL.W     PINFSTUFF                     ; +infinity
LOGTOP.LOGERROR:
        MOVEQ     #NANLOG,D0
        BRA.W     ERRORNAN
LOGTOP.LOGFINITE:
        BTST      #elBit1PlusX,D3
        BNE.S     LOGTOP.LOG1PLUSX
        TST.B     D1                            ; log(x): is x 0?
        BEQ.S     LOGTOP.LOG0
        TST.W     D1                            ; the sign
        BMI.S     LOGTOP.LOGERROR
        BRA.S     LOGTOP.LOG2R
LOGTOP.LOG1PLUSX:
        TST.B     D1
        BEQ.W     RESULTDELIVERED               ; log(1 + 0) = 0: x is the result
        ; Compare -1 with x.
        PEA       (A4)
        PEA       FPKM1(PC)                     ; -1
        MOVE.W    #FOCMP,-(SP)
        _FP68K
        BHI.S     LOGTOP.LOGERROR               ; x is less than -1
        BCS.S     LOGTOP.LOG12R                 ; x is more than -1
LOGTOP.LOG0:
        BRA.W     DIVM0STUFF                    ; log(0)
        ; log(1 + x), x more than -1. Cell W = x, and then 1 + x in the destination. If 1 + x is
        ; near 1, use the initial x, because the addition loses the low bits of a small x.
LOGTOP.LOG12R:
        MOVEA.L   A4,A0                         ; log(1 + x)
        LEA       -elCellW(A6),A1
        BSR.W     A0TOA1
        PEA       FPK1(PC)                      ; 1.0
        PEA       (A4)
        CLR.W     -(SP)                         ; FOADD
        _FP68K
        PEA       FPKSQRTHALF(PC)               ; the square root of 1/2
        PEA       (A4)
        MOVE.W    #FOCMP,-(SP)
        _FP68K
        BLE.S     LOGTOP.LOG2R                  ; 1 + x is too small
        PEA       (A4)
        PEA       FPKSQRT2(PC)                  ; the square root of 2
        MOVE.W    #FOCMP,-(SP)
        _FP68K
        BLS.S     LOGTOP.LOG2R                  ; 1 + x is too large
        MOVEA.L   A1,A0
        MOVEA.L   A4,A1
        BSR.W     A0TOA1                        ; the initial x again
        BSR.W     LOGAPPROX
        BRA.W     LOGTOP.LOGFINI
        ; log2(t) = L + log2(q), where t = 2^L * q, and q is between the square roots of 1/2 and 2.
LOGTOP.LOG2R:
        MOVEA.L   A4,A0
        LEA       -elCellW(A6),A1
        BSR.W     A0TOA1
        PEA       (A1)
        MOVE.W    #FOLOGB,-(SP)                 ; W = L, the binary exponent
        _FP68K
        BCHG      #7,(A1)                       ; -L
        MOVEA.L   A4,A0
        BSR.W     SCALBXX                       ; q = t * 2^-L, from 1 to 2
        BCHG      #7,(A1)                       ; L again
        PEA       FPKSQRT2(PC)                  ; the square root of 2
        PEA       (A4)
        MOVE.W    #FOCMP,-(SP)
        _FP68K
        BLE.W     LOGTOP.qOK
        PEA       FPK1(PC)                      ; q is larger: L = L + 1 and q = q / 2
        PEA       -elCellW(A6)
        CLR.W     -(SP)
        _FP68K
        PEA       FPK2(PC)                      ; 2.0
        PEA       (A4)
        MOVE.W    #FODIV,-(SP)
        _FP68K
LOGTOP.qOK:
        PEA       FPK1(PC)                      ; LOGAPPROX must have q - 1
        PEA       (A4)
        MOVE.W    #FOSUB,-(SP)
        _FP68K
        BSR.W     LOGAPPROX
        PEA       -elCellW(A6)
        PEA       (A4)
        CLR.W     -(SP)                         ; + L
        _FP68K
LOGTOP.LOGFINI:
        BTST      #elBitBase2,D3
        BNE.S     LOGTOP.done
        PEA       FPKLOGE2(PC)                  ; ln(2)
        PEA       (A4)
        MOVE.W    #FOMUL,-(SP)
        _FP68K
LOGTOP.done:
        BRA.W     RESULTDELIVERED

;---------------------------------------------------------------------------------------------------
; LOGAPPROX                                                                                 $01B406
;
; Calculates log2(1 + s), for 1 + s between the square roots of 1/2 and 2. With r = s / (2 + s), the
; result is r * P(r * r) / Q(r * r). P and Q are polynomials.
;
; In:    A4.L  s, and the result
;        A6.L  frame of the package, with the cells J, X and Y
; Out:   (A4)  the result, with the flag Inexact. If s = 0: 0, and no flag.
;        For a denormal s also the flag Underflow
; Uses:  D0, A0-A2, cells J, X and Y
; Apple: Toolbox/SANE/Elems68K1.a:725-806
;---------------------------------------------------------------------------------------------------
LOGAPPROX:
        PEA       (A4)
        PEA       -elCellJ(A6)
        MOVE.W    #FOCLASS,-(SP)
        _FP68K
        MOVE.W    -elCellJ(A6),D0
        BPL.S     LOGAPPROX.class
        NEG.W     D0
LOGAPPROX.class:
        SUBQ.W    #FCZERO,D0
        BNE.S     LOGAPPROX.LANONZERO
        RTS                                     ; s = 0
LOGAPPROX.LANONZERO:
        SUBQ.W    #1,D0                         ; FCNORM?
        BEQ.S     LOGAPPROX.LANORMAL
        ; A denormal number: log2(1 + s) = s / ln(2) is accurate, and the polynomials are not.
        PEA       FPKLOGE2(PC)                  ; ln(2)
        BSR.W     FORCEUFLOW
        BRA.S     LOGAPPROX.LAFINI
LOGAPPROX.LANORMAL:
        MOVEA.L   A4,A0
        LEA       -elCellX(A6),A1               ; X = s
        BSR.W     A0TOA1
        PEA       FPK2(PC)                      ; 2.0
        PEA       (A4)
        CLR.W     -(SP)                         ; s = s + 2
        _FP68K
        PEA       (A4)
        PEA       (A1)
        MOVE.W    #FODIV,-(SP)                  ; X = r
        _FP68K
        MOVEA.L   A1,A0
        PEA       (A1)                          ; the 2 operands of the multiplication below
        PEA       (A1)
        LEA       -elCellY(A6),A1               ; Y = r
        BSR.W     A0TOA1
        MOVE.W    #FOMUL,-(SP)                  ; X = r * r
        _FP68K
        MOVEA.L   A4,A0
        LEA       LOG21P(PC),A1                 ; coefficients of P
        LEA       -elCellX(A6),A2
        BSR.W     POLYEVAL                      ; the destination = P(r * r)
        PEA       -elCellY(A6)
        PEA       (A4)
        MOVE.W    #FOMUL,-(SP)                  ; * r
        _FP68K
        LEA       -elCellY(A6),A0
        LEA       LOG21Q(PC),A1                 ; coefficients of Q
        LEA       -elCellX(A6),A2
        BSR.W     POLYEVAL                      ; Y = Q(r * r)
        BSR.W     CLEARUFLOW                    ; an underflow in these steps is not important
        PEA       -elCellY(A6)
LOGAPPROX.LAFINI:
        PEA       (A4)                          ; the last step: divide
        MOVE.W    #FODIV,-(SP)
        _FP68K
        BSR.W     FORCEINEXACT
        RTS

;---------------------------------------------------------------------------------------------------
; P0STUFF                                                                                   $01B4A0
;
; The result is +0. This entry and the entries below store a constant as the result and go to
; RESULTDELIVERED. Many operations use them for their special values.
;
; In:    A4.L  destination
; Out:   does not return here
; Uses:  D0-D7, A0-A4, A6. They get the values of the caller of the package
; Apple: Toolbox/SANE/Elems68K1.a:814-816
;
;---------------------------------------------------------------------------------------------------
P0STUFF:
        LEA       FPK0(PC),A0
        BRA.S     STUFFVAL

;---------------------------------------------------------------------------------------------------
; M0STUFF                                                                                   $01B4A6
;
; The result is -0.
;
; In:    A4.L  destination
; Out:   does not return here
; Uses:  D0-D7, A0-A4, A6. They get the values of the caller of the package
; Apple: Toolbox/SANE/Elems68K1.a:817-819
;
;---------------------------------------------------------------------------------------------------
M0STUFF:
        LEA       FPKM0(PC),A0
        BRA.S     STUFFVAL

;---------------------------------------------------------------------------------------------------
; P1STUFF                                                                                   $01B4AC
;
; The result is 1.
;
; In:    A4.L  destination
; Out:   does not return here
; Uses:  D0-D7, A0-A4, A6. They get the values of the caller of the package
; Apple: Toolbox/SANE/Elems68K1.a:820-822
;
;---------------------------------------------------------------------------------------------------
P1STUFF:
        LEA       FPK1(PC),A0
        BRA.S     STUFFVAL

;---------------------------------------------------------------------------------------------------
; M1STUFF                                                                                   $01B4B2
;
; The result is -1. Below it are 2 more entries: DIVP0STUFF for +infinity with Divide-by-zero, and
; PINFSTUFF for +infinity.
;
; In:    A4.L  destination
; Out:   does not return here
; Uses:  D0-D7, A0-A4, A6. They get the values of the caller of the package
; Apple: Toolbox/SANE/Elems68K1.a:823-830
;---------------------------------------------------------------------------------------------------
M1STUFF:
        LEA       FPKM1(PC),A0
        BRA.S     STUFFVAL
DIVP0STUFF:
        BSR.W     FORCEDIVZER
PINFSTUFF:
        LEA       FPKINF(PC),A0
        BRA.S     STUFFVAL

;---------------------------------------------------------------------------------------------------
; DIVM0STUFF                                                                                $01B4C2
;
; The result is -infinity, with Divide-by-zero. MINFSTUFF is the entry without the exception.
;
; In:    A4.L  destination
; Out:   does not return here
; Uses:  D0-D7, A0-A4, A6. They get the values of the caller of the package
; Apple: Toolbox/SANE/Elems68K1.a:831-841
;---------------------------------------------------------------------------------------------------
DIVM0STUFF:
        BSR.W     FORCEDIVZER
MINFSTUFF:
        LEA       FPKMINF(PC),A0
STUFFVAL:
        MOVEA.L   A4,A1                         ; copy the constant at (A0) to the destination
        BSR.W     A0TOA1
        BRA.S     RESULTDELIVERED

;---------------------------------------------------------------------------------------------------
; ERRORNAN                                                                                  $01B4D2
;
; The result is a NaN, with the exception Invalid. The code in the NaN tells which function found
; the error.
;
; In:    D0.L  code of the NaN, 1 to 255
;        A4.L  destination
; Out:   does not return here
; Uses:  D0-D7, A0-A4, A6. They get the values of the caller of the package
; Apple: Toolbox/SANE/Elems68K1.a:848-854
;---------------------------------------------------------------------------------------------------
ERRORNAN:
        ORI.L     #$7FFF4000,D0                 ; the largest exponent, and the bit for a quiet NaN
        MOVE.L    D0,(A4)+
        CLR.L     (A4)+
        CLR.W     (A4)
        SUBQ.L    #8,A4                         ; the start of the number again
        BSR.W     FORCEINVALID

;---------------------------------------------------------------------------------------------------
; RESULTDELIVERED                                                                           $01B4E4
;
; The end of all operations. It restores the environment of the caller and adds the exceptions of
; this operation. If the caller has a halt for one of them, the halt occurs here.
;
; The code after the RTS is a different part: the operations e^x and 2^x.
;
; In:    the frame of START_PACK5
; Out:   returns to the caller of the package
; Uses:  D0-D7, A0-A4, A6. They get the values of the caller of the package
; Apple: Toolbox/SANE/Elems68K1.a:866-888
;        Toolbox/SANE/Elems68K2.a:33-97 (the part after the RTS)
;---------------------------------------------------------------------------------------------------
RESULTDELIVERED:
        PEA       -elEnv(A6)
        MOVE.W    #FOPROCEXIT,-(SP)
        _FP68K
        MOVEA.L   AppPacks+20,A0
        MOVE.B    -elLock(A6),(A0)              ; the flags of the handle, as before
        MOVEM.L   (SP)+,D0-A4
        UNLK      A6
        ADDA.W    (SP),SP                       ; START_PACK5 put the distance to the return address here
        RTS
EXPTOP:
        ; The operations e^x and 2^x. 2^x = 2^k * 2^f, where k is an integer and f is the fraction.
        ; And e^x = 2^(x / ln(2)). Special values: 1 for 0, +0 for -infinity.
        SUBQ.B    #1,D1
        BEQ.S     P1STUFF                       ; x = 0: the result is 1
        BGT.S     RESULTDELIVERED.EXPNONZERO    ; a number
        TST.W     D1
        BMI.S     P0STUFF                       ; -infinity
        BRA.S     RESULTDELIVERED               ; +infinity is the result
RESULTDELIVERED.EXPNONZERO:
        BTST      #elBitBase2,D3
        BEQ.S     RESULTDELIVERED.EXPR
        BSR.S     SPLIT2                        ; 2^x
        BRA.S     RESULTDELIVERED.EXPROOT
RESULTDELIVERED.EXPR:
        BSR.W     SPLIT                         ; base e
        BSR.W     TESTOFLOW
        BEQ.S     RESULTDELIVERED.EXPROOT       ; no overflow
        ; x / ln(2) is too large for an extended number. The result is +infinity, or +0 with
        ; Underflow for a negative x. For a smaller x, SCALBXX finds the overflow.
        BSR.W     FORCEINEXACT
        TST.W     D1
        BPL.S     PINFSTUFF                     ; +infinity
        BSR.W     CLEAROFLOW
        BSR.W     FORCEUFLOW
        BRA.W     P0STUFF
RESULTDELIVERED.EXPROOT:
        BSR.W     EXPAPPROX                     ; 2^f - 1
        PEA       FPK1(PC)                      ; 1.0
        PEA       (A4)
        CLR.W     -(SP)                         ; FOADD
        _FP68K
        MOVEA.L   A4,A0
        LEA       -elCellW(A6),A1               ; k
        BSR.W     SCALBXX                       ; * 2^k
        BRA.S     RESULTDELIVERED

;---------------------------------------------------------------------------------------------------
; SPLIT2                                                                                    $01B54E
;
; Divides a number t into an integer and a fraction, for base 2.
;
; In:    A4.L  t
;        A6.L  frame of the package, with cell W
; Out:   cell W  the nearest integer
;        (A4)  t - W, from -1/2 to 1/2
; Uses:  D0, A0, A1
; Apple: Toolbox/SANE/Elems68K2.a:103-116
;---------------------------------------------------------------------------------------------------
SPLIT2:
        MOVEA.L   A4,A0
        LEA       -elCellW(A6),A1
        BSR.W     A0TOA1
        PEA       (A1)
        MOVE.W    #FORTI,-(SP)
        _FP68K
        BSR.W     CLEARINEXACT                  ; the round operation is not an error of the result
        PEA       (A1)
        PEA       (A4)
        MOVE.W    #FOSUB,-(SP)
        _FP68K
        RTS

;---------------------------------------------------------------------------------------------------
; SPLIT                                                                                     $01B570
;
; Divides a number t for base e: t = k * ln(2) + f. The operation Remainder gives f without an
; error. A simple division by ln(2) first loses accuracy for a large t.
;
; The code after it has 2 more operations: e^x - 1 and 2^x - 1.
;
; In:    A4.L  t
;        A6.L  frame of the package, with cell W
; Out:   cell W  k
;        (A4)  f / ln(2)
;        Overflow is 1 if t / ln(2) is too large for an extended number
; Uses:  D0, A0, A1
; Name:  Apple, Elems68K2.a:125
; Apple: Toolbox/SANE/Elems68K2.a:125-148
;        Toolbox/SANE/Elems68K2.a:154-243 (EXP1TOP)
;---------------------------------------------------------------------------------------------------
SPLIT:
        MOVEA.L   A4,A0
        LEA       -elCellW(A6),A1               ; W = t
        BSR.W     A0TOA1
        PEA       FPKLOGE2(PC)                  ; the address of ln(2), 3 times on the stack for 3 operations
        MOVE.L    (SP),-(SP)
        MOVE.L    (SP),-(SP)
        PEA       (A4)
        MOVE.W    #FOREM,-(SP)                  ; (A4) = f
        _FP68K
        PEA       (A4)
        PEA       (A1)
        MOVE.W    #FOSUB,-(SP)                  ; W = t - f
        _FP68K
        PEA       (A1)
        MOVE.W    #FODIV,-(SP)                  ; W = k
        _FP68K
        PEA       (A1)
        MOVE.W    #FORTI,-(SP)                  ; make sure that it is an integer
        _FP68K
        PEA       (A4)
        MOVE.W    #FODIV,-(SP)                  ; (A4) = f / ln(2)
        _FP68K
        BRA.W     CLEARINEXACT
EXP1TOP:
        ; The operations e^x - 1 and 2^x - 1. They give an accurate result for a small x, where e^x
        ; is near 1. Special values: x for 0 and +infinity, -1 for -infinity.
        SUBQ.B    #1,D1
        BGT.S     SPLIT.EXP1FINITE              ; a number, not 0
        BEQ.W     SPLIT.EXPEASY                 ; 0
        TST.W     D1
        BMI.W     M1STUFF                       ; -infinity
SPLIT.EXPEASY:
        BRA.W     RESULTDELIVERED
SPLIT.EXP1FINITE:
        SUBQ.B    #1,D1                         ; D1 = 0 for a normal number, 1 for a denormal number
        BTST      #elBitBase2,D3
        BEQ.S     SPLIT.EXP1R                   ; base e
        TST.B     D1
        BEQ.S     SPLIT.EXP21RNORM              ; normal
        ; A denormal x: 2^x - 1 is x * ln(2), and e^x - 1 is x.
        PEA       FPKLOGE2(PC)                  ; ln(2)
        PEA       (A4)
        MOVE.W    #FOMUL,-(SP)
        _FP68K
SPLIT.EXP1OUT:
        BSR.W     FORCEUFLOW                    ; x is very small
        BSR.W     FORCEINEXACT
        BRA.S     SPLIT.EXP1RDONE
SPLIT.EXP21RNORM:
        BSR.W     SPLIT2                        ; base 2
        BRA.S     SPLIT.EXP1ROOT
SPLIT.EXP1R:
        TST.B     D1                            ; base e
        BNE.S     SPLIT.EXP1OUT                 ; denormal
        BSR.S     SPLIT
        BSR.W     TESTOFLOW
        BEQ.S     SPLIT.EXP1ROOT                ; no overflow
        BSR.W     FORCEINEXACT
        TST.W     D1
        BPL.W     PINFSTUFF                     ; +infinity
        BSR.W     CLEAROFLOW
        BRA.W     M1STUFF                       ; -1
SPLIT.EXP1ROOT:
        BSR.W     EXPAPPROX                     ; 2^f - 1
        PEA       FPK0(PC)                      ; 0
        PEA       -elCellW(A6)
        MOVE.W    #FOCMP,-(SP)
        _FP68K
        BEQ.S     SPLIT.EXP1RDONE               ; k = 0: this is the result
        ; ((2^f - 1) + 1) * 2^k - 1
        PEA       FPK1(PC)                      ; 1.0
        PEA       (A4)
        CLR.W     -(SP)                         ; FOADD
        _FP68K
        MOVEA.L   A4,A0
        LEA       -elCellW(A6),A1
        BSR.W     SCALBXX
        PEA       FPK1(PC)                      ; 1.0
        PEA       (A4)
        MOVE.W    #FOSUB,-(SP)
        _FP68K
        BSR.W     CLEARUFLOW
SPLIT.EXP1RDONE:
        BRA.W     RESULTDELIVERED

;---------------------------------------------------------------------------------------------------
; EXPAPPROX                                                                                 $01B644
;
; Calculates 2^t - 1 for t from -1/2 to 1/2. The result is 2 * t * P(t * t) / (Q(t * t) - t * P(t *
; t)). P and Q are polynomials.
;
; The code after it has the operation x^i.
;
; In:    A4.L  t, and the result
;        A6.L  frame of the package, with the cells X and Y
; Out:   (A4)  the result, with the flag Inexact. If t = 0: 0, and no flag
; Uses:  D0, A0-A2, cells X and Y
; Apple: Toolbox/SANE/Elems68K2.a:253-298
;        Toolbox/SANE/Elems68K2.a:306-380 (XPWRITOP)
;---------------------------------------------------------------------------------------------------
EXPAPPROX:
        PEA       FPK0(PC)                      ; 0
        PEA       (A4)
        MOVE.W    #FOCMP,-(SP)
        _FP68K
        BNE.S     EXPAPPROX.EXPHARD
        RTS                                     ; t = 0: the result is 0
EXPAPPROX.EXPHARD:
        LEA       -elCellY(A6),A1               ; t is not 0
        MOVEA.L   A4,A0
        BSR.W     A0TOA1
        PEA       (A1)
        PEA       (A1)
        MOVE.W    #FOMUL,-(SP)                  ; Y = t * t
        _FP68K
        LEA       -elCellX(A6),A0
        LEA       EXP21P(PC),A1                 ; coefficients of P
        LEA       -elCellY(A6),A2
        BSR.W     POLYEVAL                      ; X = P(t * t)
        PEA       -elCellX(A6)
        PEA       (A4)
        MOVE.W    #FOMUL,-(SP)                  ; (A4) = t * P
        _FP68K
        LEA       -elCellX(A6),A0
        LEA       EXP21Q(PC),A1                 ; coefficients of Q
        LEA       -elCellY(A6),A2
        BSR.W     POLYEVAL                      ; X = Q(t * t)
        PEA       (A4)
        PEA       -elCellX(A6)
        MOVE.W    #FOSUB,-(SP)                  ; X = Q - t * P
        _FP68K
        PEA       FPK2(PC)                      ; 2.0
        PEA       (A4)
        MOVE.W    #FOMUL,-(SP)
        _FP68K
        PEA       -elCellX(A6)
        PEA       (A4)
        MOVE.W    #FODIV,-(SP)
        _FP68K
        BSR.W     FORCEINEXACT
        BRA.W     CLEARUFLOW                    ; an underflow in these steps is not important
XPWRITOP:
        ; The operation x^i, where i is a 16-bit integer.
        MOVEA.L   D4,A0
        MOVE.W    (A0),D2                       ; D2 = i
        BEQ.W     P1STUFF                       ; x^0 = 1 for each x but a NaN, also for 0 and infinity
        SUBQ.B    #1,D1
        BGT.S     EXPAPPROX.FINPWRI             ; a number, not 0
        ; x is 0 or infinity. If i is odd, the sign of x stays. ASR puts the low bit of i into C and
        ; X, and BCLR does not change X. Thus ADDX makes the initial i again and sets the condition
        ; codes.
        ASR.W     #1,D2
        BCS.S     EXPAPPROX.sign                ; odd
        BCLR      #7,(A4)                       ; even: no sign
EXPAPPROX.sign:
        ADDX.W    D2,D2
        BPL.W     RESULTDELIVERED               ; i is positive: x is the result
        TST.B     D1
        BPL.S     EXPAPPROX.ZPWRNEG             ; x = 0
        TST.B     (A4)
        BPL.W     P0STUFF                       ; +infinity^negative = +0
        BRA.W     M0STUFF                       ; -infinity^negative = -0
EXPAPPROX.ZPWRNEG:
        TST.B     (A4)                          ; 0 with a negative power
        BPL.W     DIVP0STUFF                    ; +0^negative = +infinity
        BRA.W     DIVM0STUFF                    ; -0^negative = -infinity
EXPAPPROX.FINPWRI:
        MOVE.W    D2,D0
        BPL.S     EXPAPPROX.size
        NEG.W     D0
EXPAPPROX.size:
        CMPI.W    #elSmallExp,D0
        BHI.S     EXPAPPROX.XPWRBIG
        BSR.S     XPWRK                         ; multiply
        BRA.W     RESULTDELIVERED
        ; A large i: use the logarithm. XPWRY operates only for a positive x. Thus the code removes
        ;            the sign and sets it again if i is odd.
EXPAPPROX.XPWRBIG:
        MOVE.W    (A4),-(SP)                    ; the sign of x
        BCLR      #7,(A4)
        MOVE.L    D4,-(SP)                      ; address of i
        PEA       -elCellW(A6)
        MOVE.L    (SP),D4                       ; D4 = cell W: the new source
        MOVE.W    #FFINT+FOZ2X,-(SP)            ; W = i as an extended number
        _FP68K
        BSR.W     XPWRY                         ; |x|^i
        MOVE.W    (SP)+,D0                      ; the sign of x
        BPL.S     EXPAPPROX.done
        ASR.W     #1,D2
        BCC.S     EXPAPPROX.done                ; i is even
        BSET      #7,(A4)
EXPAPPROX.done:
        BRA.W     RESULTDELIVERED

;---------------------------------------------------------------------------------------------------
; XPWRK                                                                                     $01B72C
;
; Calculates x^i with multiplications. For a negative i, it calculates 1 / x^|i|. If x^|i| gives an
; overflow or an underflow, it starts again with 1 / x, because the correct result is possibly a
; usual number.
;
; In:    A4.L  x, and the result
;        D0.W  |i|
;        D2.W  i
;        A6.L  frame of the package, with the cells W and X
; Out:   (A4)  x^i
; Uses:  D0, A0, A1, cells W and X
; Apple: Toolbox/SANE/Elems68K2.a:388-433
;---------------------------------------------------------------------------------------------------
XPWRK:
        MOVEA.L   A4,A0
        LEA       -elCellX(A6),A1               ; keep x
        BSR.W     A0TOA1
        BSR.S     XPWRKLOOP                     ; W = x^|i|
        TST.W     D2
        BMI.S     XPWRK.XPWRKDIV                ; i is negative
XPWRK.XPWRKSTORE:
        MOVEA.L   A1,A0                         ; W is the result
        MOVEA.L   A4,A1
        BRA.W     A0TOA1
XPWRK.XPWRKDIV:
        LEA       FPK1(PC),A0                   ; 1.0
        LEA       (A4),A1
        BSR.W     A0TOA1
        BSR.W     TESTUFLOW
        BNE.S     XPWRK.XPWRKCLEAR              ; underflow
        BSR.W     TESTOFLOW
        BNE.S     XPWRK.XPWRKCLEAR              ; overflow
        PEA       -elCellW(A6)
        PEA       (A4)
        MOVE.W    #FODIV,-(SP)                  ; 1 / x^|i|
        _FP68K
        RTS
XPWRK.XPWRKCLEAR:
        BSR.W     CLEAROFLOW                    ; ignore the exceptions until here
        BSR.W     CLEARUFLOW
        PEA       -elCellX(A6)
        PEA       (A4)
        MOVE.W    #FODIV,-(SP)                  ; 1 / x
        _FP68K
        MOVE.W    D2,D0
        BPL.S     XPWRK.size
        NEG.W     D0
XPWRK.size:
        BSR.S     XPWRKLOOP
        BRA.S     XPWRK.XPWRKSTORE

;---------------------------------------------------------------------------------------------------
; XPWRKLOOP                                                                                 $01B786
;
; Calculates x^n for an integer n, 0 or more. It looks at the bits of n, the low bit first. For each
; bit after the first, x becomes its square. If the bit is 1, the routine multiplies the result by
; that x. Thus x^255 uses 15 multiplications, not 254.
;
; In:    A4.L  x. The routine changes it
;        D0.W  n
;        A6.L  frame of the package, with cell W
; Out:   A1.L  address of cell W, which has x^n
; Uses:  D0, A0, A1
; Apple: Toolbox/SANE/Elems68K2.a:442-461
;---------------------------------------------------------------------------------------------------
XPWRKLOOP:
        LEA       FPK1(PC),A0                   ; 1.0
        LEA       -elCellW(A6),A1
        BSR.W     A0TOA1
        BRA.S     XPWRKLOOP.XKLPENTRY
XPWRKLOOP.XKLPTOP:
        PEA       (A4)                          ; the next square
        PEA       (A4)
        MOVE.W    #FOMUL,-(SP)
        _FP68K
XPWRKLOOP.XKLPENTRY:
        LSR.W     #1,D0                         ; the next bit of n
        BCC.S     XPWRKLOOP.XKLPSKIP            ; 0
        PEA       (A4)
        PEA       (A1)
        MOVE.W    #FOMUL,-(SP)
        _FP68K
XPWRKLOOP.XKLPSKIP:
        TST.W     D0
        BNE.S     XPWRKLOOP.XKLPTOP
        RTS

;---------------------------------------------------------------------------------------------------
; XPWRY                                                                                     $01B7B2
;
; Calculates x^y as 2^(y * log2(x)), for x that is not negative. The package calls itself for the
; logarithm and for the power of 2. It works in cell X and stores the result only at the end,
; because the two operands can be the same number in memory.
;
; In:    A4.L  address of x, extended. The result goes there
;        D4.L  address of y, extended
;        A6    frame of the package
; Out:   (A4)  x^y
; Uses:  A0, A1, cell X
; Name:  Apple, Elems68K2.a:471
; Apple: Toolbox/SANE/Elems68K2.a:471-500
;---------------------------------------------------------------------------------------------------
XPWRY:
        MOVEA.L   A4,A0
        LEA       -elCellX(A6),A1
        BSR.W     A0TOA1                        ; cell X = x
        PEA       (A1)
        MOVE.W    #FOLOG2X,-(SP)
        BSR.W     _PACK_5_                      ; X = log2(x)
        MOVE.L    D4,-(SP)
        PEA       (A1)
        MOVE.W    #FOMUL,-(SP)
        _FP68K                                  ; X = y * log2(x)
        PEA       (A1)
        MOVE.W    #FOEXP2X,-(SP)
        BSR.W     _PACK_5_                      ; X = 2^X
        MOVEA.L   A1,A0
        MOVEA.L   A4,A1
        BRA.W     A0TOA1                        ; copy X to the destination and return
XPWRYTOP:
        ; The operation x^y (FOXPWRY). Here and in the operations below, A4 has the address of the
        ; destination. D4 has the address of the source, and D5 that of source 2. D1 and D2 are the
        ; class codes less FCINF: the low byte is 0 = infinity, 1 = zero, 2 = normal, 3 = denormal.
        ; Bit 15 is the sign. D1 is for x = (A4), D2 for y = (D4). See Elems68K2.a:505-570.
        TST.W     D1
        BMI.S     XPWRY.NEGPWRY                 ; x is negative, or -0
        BSR.W     XPWRYCOM
        BRA.W     RESULTDELIVERED               ; end of the package
XPWRY9ERR:
        ; The error exit of XPWRYCOM. That code is a subroutine, and this exit does not return to
        ; its caller. Thus it removes the return address first.
        ADDQ.L    #4,SP
XPWRY.XPWRYERR:
        BSR.W     CLEARINEXACT                  ; the error is Invalid only, not Inexact
        MOVEQ     #NANPOWER,D0
        BRA.W     ERRORNAN                      ; the result is a NaN with this code
        ; x is negative: the power has a value only if y is an integer.
XPWRY.NEGPWRY:
        TST.B     D2
        BEQ.S     XPWRY.XPWRYERR                ; y = infinity: error
        MOVEA.L   D4,A0
        LEA       -elCellW(A6),A1
        BSR.W     A0TOA1                        ; cell W = y
        PEA       (A1)
        MOVE.W    #FORTI,-(SP)
        _FP68K                                  ; W = the nearest integer
        BSR.W     TESTINEXACT                   ; did this change W?
        BNE.S     XPWRY.XPWRYERR                ; yes, y is not an integer: error
        ; Is y odd? Divide it by 2 and make an integer from it again. If this sets the Inexact flag,
        ; y is odd. Keep the flags in cell J, because the next steps change them.
        PEA       FPK2(PC)
        PEA       (A1)
        MOVE.W    #FODIV,-(SP)
        _FP68K                                  ; W = y / 2
        PEA       (A1)
        MOVE.W    #FORTI,-(SP)
        _FP68K                                  ; Inexact if y is odd
        PEA       -elCellJ(A6)                  ; J = environment word: flags in the high byte
        MOVE.W    #FOGETENV,-(SP)
        _FP68K
        BSR.W     CLEARINEXACT
        BCLR      #7,(A4)                       ; x = |x|
        BSR.W     XPWRYCOM                      ; |x|^y
        BTST      #FBINEXACT,-elCellJ(A6)
        BEQ.S     XPWRY.done                    ; y is even: the result is positive
        BCHG      #7,(A4)                       ; y is odd: change the sign
XPWRY.done:
        BRA.W     RESULTDELIVERED

;---------------------------------------------------------------------------------------------------
; XPWRYCOM                                                                                  $01B850
;
; Calculates x^y for x that is not negative, with all special values. 0^0, infinity^0 and 1^infinity
; are errors: the code goes to XPWRY9ERR and does not return. An integer y from -255 to 255 goes to
; the routine that multiplies, and -32768 too. All other values go to XPWRY.
;
; The comment in Apple's source (Elems68K2.a:591) tells you that 0^infinity is also an error. The
; code does not do that: it gives 0 for +infinity, and infinity with a division by zero for
; -infinity.
;
; In:    A4.L  address of x, extended. The result goes there. The routine ignores the sign in D1
;        D4.L  address of y, extended
;        D1.W  class of x, less FCINF
;        D2.W  class of y, less FCINF. Bit 15 is the sign of y
;        A6    frame of the package
; Out:   (A4)  x^y
; Uses:  D0-D7, A0-A4, A6, cells I, W and X. D3-D5, A2-A4 and A6 change only after an error: they
;        get the values of the caller of the package
; Name:  Apple, Elems68K2.a:583
; Apple: Toolbox/SANE/Elems68K2.a:583-672
;---------------------------------------------------------------------------------------------------
XPWRYCOM:
        SUBQ.B    #1,D1                         ; -1 = infinity, 0 = zero, 1 or 2 = other number
        BNE.S     XPWRYCOM.NONPWRY              ; not 0^y
        SUBQ.B    #1,D2
        BEQ.S     XPWRY9ERR                     ; 0^0: error
        TST.W     D2
        BPL.S     XPWRYCOM.zero                 ; 0^positive = 0
        BSR.W     FORCEDIVZER                   ; 0^negative = infinity: set the flag Divide-by-zero
        LEA       FPKINF(PC),A0
        BRA.S     XPWRYCOM.store
XPWRYCOM.zero:
        LEA       FPK0(PC),A0
XPWRYCOM.store:
        MOVEA.L   A4,A1
        BRA.W     A0TOA1                        ; copy the constant and return
XPWRYCOM.NONPWRY:
        BPL.S     XPWRYCOM.FINPWRY              ; x is not infinity
        SUBQ.B    #1,D2
        BNE.S     XPWRYCOM.XPWRYOK              ; infinity^y, y not zero
        BRA.W     XPWRY9ERR                     ; infinity^0: error
XPWRYCOM.FINPWRY:
        SUBQ.B    #1,D2
        BPL.S     XPWRYCOM.XPWRYOK              ; y is not infinity
        PEA       FPK1(PC)
        PEA       (A4)
        MOVE.W    #FOCMP,-(SP)
        _FP68K                                  ; x = 1?
        BEQ.W     XPWRY9ERR                     ; 1^infinity: error
        ; Is y a small integer? Convert it to a 16-bit integer. Invalid shows that y is too large,
        ; and Inexact that y has a fraction.
XPWRYCOM.XPWRYOK:
        MOVE.W    D2,D6                         ; keep the class of y: -1 = infinity
        MOVE.L    D4,-(SP)
        PEA       -elCellI(A6)
        MOVE.W    #FFINT+FOX2Z,-(SP)
        _FP68K                                  ; cell I = y as an integer
        BSR.W     TESTINVALID
        SNE       D7                            ; D7 = y is too large
        BSR.W     CLEARINVALID                  ; this Invalid is not an error of the caller
        BSR.W     TESTINEXACT
        SNE       D1
        OR.B      D1,D7                         ; too large, or not an integer
        BNE.S     XPWRYCOM.XPWRYHARD            ; use the logarithm
        MOVE.W    -elCellI(A6),D2
        MOVE.W    D2,D0                         ; D2 = the power with its sign, D0 = its size
        BPL.S     XPWRYCOM.size
        NEG.W     D0
XPWRYCOM.size:
        CMPI.W    #elSmallExp,D0
        ; The routine that multiplies returns to the caller of XPWRYCOM. The compare operation
        ; includes the sign, and NEG does not change -32768. Thus a power of -32768 also goes there.
        ; The result is correct, because that routine uses D0 as an unsigned number.
        BLE.W     XPWRK
XPWRYCOM.XPWRYHARD:
        BSR.W     CLEARINEXACT                  ; the flag from the test of y
        BSR.W     XPWRY                         ; 2^(y * log2(x))
        TST.B     D6
        BMI.W     CLEARINEXACT                  ; y = infinity: the result is accurate, clear Inexact and return
        RTS
COMPOUNDTOP:
        ; The operation Compound (FOCOMPOUND): (1 + r)^n, with r = (D5) and n = (D4). D1 has the
        ; class of r, D2 the class of n. See Elems68K2.a:684-785.
        PEA       FPKM1(PC)
        MOVE.L    D5,-(SP)
        MOVE.W    #FOCMP,-(SP)
        _FP68K                                  ; compare r with -1
        BLT.W     XPWRYCOM.ERRFINAN             ; r < -1: error
        BGT.W     XPWRYCOM.CMPGTM1
        SUBQ.B    #1,D2
        BNE.S     XPWRYCOM.CMPM1N               ; r = -1 and n is not 0
XPWRYCOM.CMPTOZERO:
        BRA.W     P1STUFF                       ; base^0 = 1
XPWRYCOM.CMPM1N:
        MOVEA.L   D4,A0
        TST.B     (A0)                          ; sign of n
        BMI.W     DIVP0STUFF                    ; 0^negative = infinity, Divide-by-zero
XPWRYCOM.CMPZERO:
        BRA.W     P0STUFF                       ; 0^positive = 0
        ; r is more than -1. Look at n, and then at r if n is infinity.
XPWRYCOM.CMPGTM1:
        SUBQ.B    #1,D2
        BEQ.S     XPWRYCOM.CMPTOZERO            ; n = 0
        BGT.S     XPWRYCOM.CMPTOFIN             ; n is not infinity
        SUBQ.B    #1,D1                         ; n = infinity: is r = 0?
        BEQ.S     XPWRYCOM.ERRFINAN             ; 1^infinity: error
        EOR.W     D2,D1                         ; the sign bits of r and n
        BMI.S     XPWRYCOM.CMPZERO              ; they are different: 0
        BRA.W     PINFSTUFF                     ; the same: +infinity
XPWRYCOM.CMPTOFIN:
        LEA       -elCellX(A6),A1
        MOVEA.L   D5,A0
        BSR.W     A0TOA1                        ; cell X = r
        ; Select the method. If |r| is less than 2^-128, ln(1 + r) is equal to r. Then the result is
        ; e^(n * r). The comment in Elems68K2.a:734 gives the limit as 2^-64, but the exponent $3F7F
        ; is 128 below that of 1.
        MOVE.W    (A1),D0                       ; sign and exponent of r
        BCLR      #$F,D0
        CMPI.W    #$3F7F,D0
        BLT.S     XPWRYCOM.cmpbasee             ; r is very small
        PEA       (A1)
        MOVE.W    #FOLOG21X,-(SP)
        BSR.W     _PACK_5_                      ; X = log2(1 + r)
        MOVE.L    D4,-(SP)
        PEA       (A1)
        MOVE.W    #FOMUL,-(SP)
        _FP68K                                  ; X = n * log2(1 + r)
        PEA       (A1)
        MOVE.W    #FOEXP2X,-(SP)                ; then 2^X
        BRA.S     XPWRYCOM.cmpresult
XPWRYCOM.cmpbasee:
        MOVE.L    D4,-(SP)                      ; a very small r
        PEA       (A1)
        MOVE.W    #FOMUL,-(SP)
        _FP68K                                  ; X = n * r
        PEA       (A1)
        MOVE.W    #FOEXPX,-(SP)                 ; then e^X
XPWRYCOM.cmpresult:
        BSR.W     CLEARUFLOW                    ; an underflow before this step has no effect on the result
        BSR.W     _PACK_5_                      ; X = the result
        MOVEA.L   A1,A0
        MOVEA.L   A4,A1
        BSR.W     A0TOA1
        BRA.W     RESULTDELIVERED               ; end of the package
XPWRYCOM.ERRFINAN:
        MOVEQ     #NANFINAN,D0
        BRA.W     ERRORNAN                      ; the result is a NaN with this code
ANNUITYTOP:
        ; The operation Annuity (FOANNUITY): (1 - (1 + r)^-n) / r, with r = (D5) and n = (D4). It is
        ; the value of n equal payments of 1 at the interest rate r. D1 has the class of r, D2 the
        ; class of n. See Elems68K2.a:793-1008.
        PEA       FPKM1(PC)
        MOVE.L    D5,-(SP)
        MOVE.W    #FOCMP,-(SP)
        _FP68K                                  ; compare r with -1
        BLT.S     XPWRYCOM.ERRFINAN             ; r < -1: error
        BNE.S     XPWRYCOM.ANNOK                ; r > -1
        SUBQ.B    #1,D2
        BEQ.S     XPWRYCOM.ANN0                 ; r = -1 and n = 0: 0
        TST.W     D2
        BPL.W     DIVP0STUFF                    ; r = -1, n positive: infinity, Divide-by-zero
XPWRYCOM.ANNM1:
        BRA.W     M1STUFF                       ; r = -1, n negative: -1
XPWRYCOM.ANNOK:
        SUBQ.B    #1,D2
        BNE.S     XPWRYCOM.ANNXN                ; n is not 0
XPWRYCOM.ANN0:
        BRA.W     P0STUFF
XPWRYCOM.ANNXN:
        SUBQ.B    #1,D1
        BGT.S     XPWRYCOM.ANNROK               ; r is not infinity and not 0
        BLT.S     XPWRYCOM.ANNRINF              ; r = +infinity
        ; The limit for r = 0 is n. The code also comes here when n is infinity and its sign is
        ; different from that of r. The result is then this infinity.
XPWRYCOM.ANNSRC:
        MOVEA.L   A4,A1
        MOVEA.L   D4,A0
        BSR.W     A0TOA1                        ; result = n
        BRA.W     RESULTDELIVERED
XPWRYCOM.ANNRINF:
        TST.W     D2
        BPL.S     XPWRYCOM.ANN0                 ; n positive: 0
        ; r is +infinity and n is negative: the result is near -(r^(-n - 1)). Compare n with -1.
        PEA       FPKM1(PC)
        MOVE.L    D4,-(SP)
        MOVE.W    #FOCMP,-(SP)
        _FP68K
        BEQ.S     XPWRYCOM.ANNM1                ; n = -1: -1
        BGT.W     M0STUFF                       ; n more than -1: -0
        BRA.W     MINFSTUFF                     ; n less than -1: -infinity
XPWRYCOM.ANNROK:
        TST.B     D2                            ; the rate is not infinity
        BPL.S     XPWRYCOM.ANNDOIT              ; n is not infinity
        EOR.W     D2,D1
        BMI.S     XPWRYCOM.ANNSRC               ; n = infinity with a different sign: result = n
        ; n is infinity with the sign of r. Then (1 + r)^-n is 0, and the result is 1 / r.
        MOVEA.L   D5,A0
        LEA       -elCellX(A6),A1
        BSR.W     A0TOA1                        ; cell X = r, because the result can have the same address
        PEA       (A1)
        MOVEA.L   A4,A1
        LEA       FPK1(PC),A0
        BSR.W     A0TOA1                        ; result = 1
        PEA       (A1)
        MOVE.W    #FODIV,-(SP)
        _FP68K                                  ; result = 1 / r
        BRA.W     RESULTDELIVERED
        ; The general method. As in Compound, the method for |r| less than 2^-128 uses ln(1 + r) =
        ; r.
XPWRYCOM.ANNDOIT:
        LEA       -elCellX(A6),A1
        MOVEA.L   D5,A0
        BSR.W     A0TOA1                        ; cell X = r
        MOVE.W    (A1),D0                       ; sign and exponent of r
        BCLR      #$F,D0
        CMPI.W    #$3F7F,D0
        BLT.S     XPWRYCOM.annbasee             ; r is very small
        PEA       (A1)
        MOVE.W    #FOLOG21X,-(SP)
        BSR.W     _PACK_5_                      ; X = log2(1 + r)
        MOVE.L    D4,-(SP)
        PEA       (A1)
        MOVE.W    #FOMUL,-(SP)
        _FP68K                                  ; X = n * log2(1 + r)
        BCHG      #7,(A1)                       ; X = -X
        CMPI.W    #$4007,(A1)                   ; this compare includes the sign: is X positive and 256 or more?
        BLT.S     XPWRYCOM.annSmall             ; no: the power is not very large
        MOVEA.L   D5,A0
        CMPI.W    #$407F,(A0)                   ; is r 2^128 or more?
        BGE.S     XPWRYCOM.annspecial           ; yes: a special method prevents an overflow
XPWRYCOM.annSmall:
        PEA       (A1)
        MOVE.W    #FOEXP21X,-(SP)               ; then 2^X - 1
        BRA.S     XPWRYCOM.annPower
XPWRYCOM.annbasee:
        MOVE.L    D4,-(SP)                      ; the rate is very small
        PEA       (A1)
        MOVE.W    #FOMUL,-(SP)
        _FP68K                                  ; X = n * r
        BCHG      #7,(A1)                       ; X = -X
        PEA       (A1)
        MOVE.W    #FOEXP1X,-(SP)                ; then e^X - 1
XPWRYCOM.annPower:
        BSR.W     _PACK_5_                      ; X = (1 + r)^-n - 1
        BCHG      #7,(A1)                       ; X = 1 - (1 + r)^-n
        MOVE.L    D5,-(SP)
        PEA       (A1)
        MOVE.W    #FODIV,-(SP)
        _FP68K                                  ; X = X / r
        ; The steps above can set flags that are not correct for the result. Clear Underflow and
        ; Overflow, then set them from the class of the result.
XPWRYCOM.annclear:
        BSR.W     CLEARUFLOW
        BSR.W     CLEAROFLOW
        MOVEA.L   A1,A0
        BSR.W     CLASSIFY                      ; D0 = class of X
        SUBQ.B    #FCINF,D0
        BNE.S     XPWRYCOM.annNotInf            ; not infinity
        BSR.W     FORCEOFLOW                    ; Overflow
        BRA.S     XPWRYCOM.ANNDOUT
XPWRYCOM.annNotInf:
        SUBQ.B    #FCNORM-FCINF,D0
        BEQ.S     XPWRYCOM.ANNDOUT              ; a normalized number: no flag
        BSR.W     FORCEUFLOW                    ; zero or denormal: Underflow
XPWRYCOM.ANNDOUT:
        LEA       -elCellX(A6),A0
        MOVEA.L   A4,A1
        BSR.W     A0TOA1                        ; result = X
        BRA.W     RESULTDELIVERED
        ; r is very large and (1 + r)^-n can overflow before the division by r. Here 1 + r is equal
        ; to r, and the 1 before the power has no effect. Thus the result is -(r^-(n + 1)).
XPWRYCOM.annspecial:
        MOVEA.L   D5,A0
        BSR.W     A0TOA1                        ; cell X = r
        PEA       (A1)
        MOVE.W    #FOLOG2X,-(SP)
        BSR.W     _PACK_5_                      ; X = log2(r)
        LEA       -elCellY(A6),A1
        MOVEA.L   D4,A0
        BSR.W     A0TOA1                        ; cell Y = n
        PEA       FPK1(PC)
        PEA       (A1)
        CLR.W     -(SP)                         ; FOADD
        _FP68K                                  ; Y = n + 1
        PEA       (A1)
        LEA       -elCellX(A6),A1
        PEA       (A1)
        MOVE.W    #FOMUL,-(SP)
        _FP68K                                  ; X = (n + 1) * log2(r)
        BCHG      #7,(A1)
        PEA       (A1)
        MOVE.W    #FOEXP2X,-(SP)
        BSR.W     _PACK_5_                      ; X = r^-(n + 1)
        BCHG      #7,(A1)                       ; X = -X
        BRA.S     XPWRYCOM.annclear
SINTOP:
        ; The operation sin(x) (FOSINX), with x = (A4) and its class in D1. The code makes x
        ; smaller, into the range from -pi/4 to pi/4. D2 counts the quarter turns. An odd count uses
        ; the cosine of the remainder. Bit 1 of the count changes the sign. The cosine starts with a
        ; count of 1, because cos(x) = sin(x + pi/2). See Elems68K3.a:37-88.
        MOVEQ     #NANTRIG,D0                   ; the error code, for x = infinity
        MOVEQ     #0,D2                         ; count of quarter turns
        SUBQ.B    #1,D1
        BEQ.W     RESULTDELIVERED               ; sin(0) = 0, with its sign
XPWRYCOM.SINCOSCOM:
        BMI.W     ERRORNAN                      ; infinity: NaN
        BSR.S     TRIGREDUCTION                 ; x = the remainder, D2 = the count
        BTST      #0,D2
        BNE.S     XPWRYCOM.cosine               ; odd: cosine
        BSR.S     SINGUTS
        BRA.S     XPWRYCOM.sign
XPWRYCOM.cosine:
        BSR.W     COSGUTS
XPWRYCOM.sign:
        ANDI.W    #3,D2
        SUBQ.W    #2,D2                         ; is the count 2 or 3?
        BMI.S     TRIGFINI                      ; no
        BCHG      #7,(A4)                       ; the result is negative
TRIGFINI:
        ; The last step of sin, cos, tan and atan. The flags that the steps above set are not
        ; correct for the result. The code always sets Inexact. It sets Underflow only for a
        ; denormal result.
        BSR.W     CLEARUFLOW
        BSR.W     FORCEINEXACT
        PEA       (A4)
        PEA       -elCellI(A6)
        MOVE.W    #FOCLASS,-(SP)
        _FP68K                                  ; cell I = class of the result, negative for a negative number
        MOVE.W    -elCellI(A6),D0
        BPL.S     XPWRYCOM.class
        NEG.W     D0
XPWRYCOM.class:
        SUBQ.W    #FCDENORM,D0
        BNE.S     XPWRYCOM.done                 ; not denormal
        BSR.W     FORCEUFLOW                    ; Underflow
XPWRYCOM.done:
        BRA.W     RESULTDELIVERED               ; end of the package
COSTOP:
        ; The operation cos(x) (FOCOSX). See Elems68K3.a:114-119.
        MOVEQ     #NANTRIG,D0
        MOVEQ     #1,D2                         ; start with one quarter turn
        SUBQ.B    #1,D1
        BNE.S     XPWRYCOM.SINCOSCOM
        BRA.W     P1STUFF                       ; cos(0) = 1

;---------------------------------------------------------------------------------------------------
; TRIGREDUCTION                                                                             $01BB20
;
; Makes the operand of a trigonometric function smaller, into the range from -pi/4 to pi/4. It uses
; the remainder for a division by pi/2. The value for pi/2 has only 64 bits, and the remainder is
; accurate for that value, not for the true pi/2. Thus the error of the functions increases with the
; operand.
;
; In:    A4.L  address of x, extended
;        D2.W  count of quarter turns to start with
; Out:   (A4)  the remainder
;        D2.W  the count plus D0 of the remainder operation: the low 7 bits of the quotient, with
;        its sign
; Uses:  D0, D2
; Name:  Apple, Elems68K3.a:129
; Apple: Toolbox/SANE/Elems68K3.a:129-134
;---------------------------------------------------------------------------------------------------
TRIGREDUCTION:
        PEA       FPKPI2(PC)
        PEA       (A4)
        MOVE.W    #FOREM,-(SP)
        _FP68K                                  ; x REM pi/2, D0 = quotient
        ADD.W     D0,D2
        RTS

;---------------------------------------------------------------------------------------------------
; SINGUTS                                                                                   $01BB30
;
; Calculates sin(x) for |x| of pi/4 or less. With S = x*x, the formula is x - x*S * P(S)/Q(S).
;
; In:    A4.L  address of x, extended
;        A6    frame of the package
; Out:   (A4)  sin(x)
; Uses:  D0, A0-A2, cells W, X and Y
; Name:  Apple, Elems68K3.a:146
; Apple: Toolbox/SANE/Elems68K3.a:146-161
;---------------------------------------------------------------------------------------------------
SINGUTS:
        LEA       SINQ(PC),A2
        BSR.S     POVERQ                        ; X = P(S)/Q(S), W = S
        PEA       (A4)
        PEA       (A2)
        MOVE.W    #FOMUL,-(SP)
        _FP68K                                  ; W = x*S
        PEA       (A2)
        PEA       (A0)
        MOVE.W    #FOMUL,-(SP)
        _FP68K                                  ; X = x*S * P/Q
        PEA       (A0)
        PEA       (A4)
        MOVE.W    #FOSUB,-(SP)
        _FP68K                                  ; x - X
        RTS

;---------------------------------------------------------------------------------------------------
; T2POVERQ                                                                                  $01BB56
;
; Calculates S * P(S)/Q(S), with S = x*x. COSGUTS and TANGUTS start with it.
;
; In:    A2.L  table for Q, with the table for P after it
;        A4.L  address of x, extended
;        A6    frame of the package
; Out:   A0.L  address of cell X, which has S * P(S)/Q(S)
;        A2.L  address of cell W, which has S
; Uses:  D0, A0-A2, cells W, X and Y
; Name:  Apple, Elems68K3.a:174
; Apple: Toolbox/SANE/Elems68K3.a:174-180
;---------------------------------------------------------------------------------------------------
T2POVERQ:
        BSR.S     POVERQ
        PEA       (A2)
        PEA       (A0)
        MOVE.W    #FOMUL,-(SP)
        _FP68K                                  ; X = S * P(S)/Q(S)
        RTS

;---------------------------------------------------------------------------------------------------
; POVERQ                                                                                    $01BB64
;
; Calculates the quotient of two polynomials, P(S)/Q(S), with S = x*x. All trigonometric functions
; of the package use such a quotient for the part that is not a simple power of x.
;
; In:    A2.L  table for Q, with the table for P after it
;        A4.L  address of x, extended
;        A6    frame of the package
; Out:   A0.L  address of cell X, which has P(S)/Q(S)
;        A2.L  address of cell W, which has S
; Uses:  D0, A0-A2, cells W, X and Y
; Name:  Apple, Elems68K3.a:193
; Apple: Toolbox/SANE/Elems68K3.a:193-213
;---------------------------------------------------------------------------------------------------
POVERQ:
        MOVEA.L   A4,A0
        LEA       -elCellW(A6),A1
        BSR.W     A0TOA1                        ; cell W = x
        PEA       (A1)
        PEA       (A1)
        MOVE.W    #FOMUL,-(SP)
        _FP68K                                  ; W = S
        EXG       A1,A2                         ; A1 = table, A2 = W
        LEA       -elCellY(A6),A0
        BSR.W     POLYEVAL                      ; Y = Q(S). A1 points to the table for P
        PEA       (A0)                          ; the source for the division below
        LEA       -elCellX(A6),A0
        BSR.W     POLYEVAL                      ; X = P(S)
        PEA       (A0)
        MOVE.W    #FODIV,-(SP)
        _FP68K                                  ; X = X / Y
        RTS

;---------------------------------------------------------------------------------------------------
; COSGUTS                                                                                   $01BB96
;
; Calculates cos(x) for |x| of pi/4 or less. With S = x*x and R = S*S * P(S)/Q(S), the formula is 1
; - S/2 + R. For S more than 1/4 the code uses Z = |x| - 1/2 and the equal formula 7/8 - (Z/2 +
; (Z*Z/2 - R)). Its terms after the first are smaller.
;
; In:    A4.L  address of x, extended
;        A6    frame of the package
; Out:   (A4)  cos(x)
; Uses:  D0, A0-A2, cells W, X and Y
; Name:  Apple, Elems68K3.a:228
; Apple: Toolbox/SANE/Elems68K3.a:228-299
;---------------------------------------------------------------------------------------------------
COSGUTS:
        LEA       COSQ(PC),A2
        BSR.S     T2POVERQ                      ; X = S * P(S)/Q(S), W = S
        PEA       (A2)
        PEA       (A0)
        MOVE.W    #FOMUL,-(SP)
        _FP68K                                  ; X = R
        PEA       FPKFOURTH(PC)
        PEA       (A2)
        MOVE.W    #FOCMP,-(SP)
        _FP68K                                  ; compare S with 1/4
        BGT.S     COSGUTS.CGBIG
        ; S is 1/4 or less: 1 - S/2 + R.
        PEA       FPKHALF(PC)
        PEA       (A2)
        MOVE.W    #FOMUL,-(SP)
        _FP68K                                  ; W = S/2
        PEA       (A2)
        PEA       (A0)
        MOVE.W    #FOSUB,-(SP)
        _FP68K                                  ; X = R - S/2
        MOVEA.L   A4,A1
        BSR.W     A0TOA1                        ; result = X
        PEA       FPK1(PC)
        PEA       (A4)
        CLR.W     -(SP)                         ; FOADD
        _FP68K                                  ; result = 1 + X
        RTS
        ; S is more than 1/4: 7/8 - (Z/2 + (Z*Z/2 - R)).
COSGUTS.CGBIG:
        BCLR      #7,(A4)                       ; |x|: cos(-x) = cos(x)
        PEA       FPKHALF(PC)
        PEA       (A4)
        MOVE.W    #FOSUB,-(SP)
        _FP68K                                  ; result = Z = |x| - 1/2
        PEA       (A0)                          ; address of R, the source for the subtraction at $01BC12
        MOVEA.L   A4,A0
        MOVEA.L   A2,A1
        BSR.W     A0TOA1                        ; W = Z
        PEA       FPKHALF(PC)
        PEA       (A1)
        MOVE.W    #FOMUL,-(SP)
        _FP68K                                  ; W = Z/2
        PEA       (A1)
        PEA       (A4)
        MOVE.W    #FOMUL,-(SP)
        _FP68K                                  ; result = Z*Z/2
        PEA       (A4)
        MOVE.W    #FOSUB,-(SP)
        _FP68K                                  ; result = Z*Z/2 - R
        PEA       (A1)
        PEA       (A4)
        CLR.W     -(SP)                         ; FOADD
        _FP68K                                  ; result = Z/2 + (Z*Z/2 - R)
        BCHG      #7,(A4)                       ; change the sign
        PEA       FPK78(PC)
        PEA       (A4)
        CLR.W     -(SP)                         ; FOADD
        _FP68K                                  ; add 7/8
        RTS
TANTOP:
        ; The operation tan(x) (FOTANX), with x = (A4) and its class in D1. After an odd count of
        ; quarter turns the result is -1/tan of the remainder. See Elems68K3.a:319-360.
        MOVEQ     #NANTRIG,D0                   ; the error code, for x = infinity
        MOVEQ     #0,D2                         ; the count starts with 0
        SUBQ.B    #1,D1
        BMI.W     ERRORNAN                      ; infinity: NaN
        BEQ.W     RESULTDELIVERED               ; tan(0) = 0, with its sign
        BSR.W     TRIGREDUCTION                 ; x = the remainder, D2 = the count
        BSR.S     TANGUTS                       ; tan(remainder)
        ROR.W     #1,D2
        BCC.S     COSGUTS.done                  ; the count is even: this is the result
        BCHG      #7,(A4)                       ; change the sign
        MOVEA.L   A4,A0
        LEA       -elCellW(A6),A1
        BSR.W     A0TOA1                        ; cell W = -tan
        PEA       (A1)
        LEA       FPK1(PC),A0
        MOVEA.L   A4,A1
        BSR.W     A0TOA1                        ; result = 1
        PEA       (A4)
        MOVE.W    #FODIV,-(SP)
        _FP68K                                  ; result = -1/tan
        ; If the remainder is 0, the division gives infinity with an incorrect sign. Change the sign
        ; then.
        BSR.W     TESTDIVZER                    ; test Divide-by-zero
        BEQ.S     COSGUTS.done
        BCHG      #7,(A4)
COSGUTS.done:
        BRA.W     TRIGFINI

;---------------------------------------------------------------------------------------------------
; TANGUTS                                                                                   $01BC74
;
; Calculates tan(x) for |x| of pi/4 or less. With S = x*x and R = x*S*S * P(S)/Q(S), the formula is
; x + (x*S/3 + R). For S more than 1/4 the code divides x*S/3 into S/4 + S*(x - 3/4)/3, and adds the
; number x last.
;
; In:    A4.L  address of x, extended
;        A6    frame of the package
; Out:   (A4)  tan(x)
; Uses:  D0, A0-A2, cells W, X, Y and Z
; Name:  Apple, Elems68K3.a:370
; Apple: Toolbox/SANE/Elems68K3.a:370-453
;---------------------------------------------------------------------------------------------------
TANGUTS:
        LEA       TANQ(PC),A2
        BSR.W     T2POVERQ                      ; X = S * P(S)/Q(S), W = S
        MOVEA.L   A4,A0
        LEA       -elCellZ(A6),A1
        BSR.W     A0TOA1                        ; cell Z = x
        PEA       (A2)
        PEA       (A1)
        MOVE.W    #FOMUL,-(SP)
        _FP68K                                  ; Z = x*S
        PEA       (A1)
        LEA       -elCellX(A6),A0
        PEA       (A0)
        MOVE.W    #FOMUL,-(SP)
        _FP68K                                  ; X = R
        PEA       FPKFOURTH(PC)
        PEA       (A2)
        MOVE.W    #FOCMP,-(SP)
        _FP68K                                  ; compare S with 1/4
        BGT.S     TANGUTS.TGBIG
        ; S is 1/4 or less: x + (x*S/3 + R).
        PEA       FPK3(PC)
        PEA       (A1)
        MOVE.W    #FODIV,-(SP)
        _FP68K                                  ; Z = x*S/3
        PEA       (A1)
        PEA       (A0)
        CLR.W     -(SP)                         ; FOADD
        _FP68K                                  ; X = x*S/3 + R
        BRA.S     TANGUTS.TGFIN
        ; S is more than 1/4: x + (S/4 + (S*(x - 3/4)/3 + R)).
TANGUTS.TGBIG:
        PEA       (A0)                          ; address of R, the source for the addition at $01BCF4
        MOVEA.L   A4,A0
        LEA       -elCellY(A6),A1
        BSR.W     A0TOA1                        ; cell Y = x
        PEA       FPK34(PC)
        PEA       (A1)
        MOVE.W    #FOSUB,-(SP)
        _FP68K                                  ; Y = x - 3/4
        PEA       FPK3(PC)
        PEA       (A1)
        MOVE.W    #FODIV,-(SP)
        _FP68K                                  ; Y = (x - 3/4)/3
        PEA       (A2)
        PEA       (A1)
        MOVE.W    #FOMUL,-(SP)
        _FP68K                                  ; Y = S*(x - 3/4)/3
        PEA       (A1)
        CLR.W     -(SP)                         ; FOADD
        _FP68K                                  ; Y = Y + R
        PEA       FPKFOURTH(PC)
        PEA       (A2)
        MOVE.W    #FOMUL,-(SP)
        _FP68K                                  ; W = S/4
        PEA       (A2)
        PEA       (A1)
        CLR.W     -(SP)                         ; FOADD
        _FP68K                                  ; Y = Y + S/4
        MOVEA.L   A1,A0
TANGUTS.TGFIN:
        PEA       (A0)                          ; A0 = cell X or cell Y
        PEA       (A4)
        CLR.W     -(SP)                         ; FOADD
        _FP68K                                  ; result = x + (A0)
        RTS
ATANTOP:
        ; The operation atan(x) (FOATANX), with x = (A4) and its class in D1. The code calculates
        ; atan(|x|) and then puts back the sign of x. See Elems68K3.a:478-497.
        SUBQ.B    #1,D1
        BGE.S     TANGUTS.ATFINITE              ; not infinity
        LEA       FPKPI2(PC),A0
        MOVEA.L   A4,A1
        BSR.W     A0TOA1                        ; result = pi/2
        CLR.B     D1                            ; only the sign bit of x stays in D1.W
        OR.W      D1,(A4)                       ; the sign of the result
        BRA.S     TANGUTS.ATQUICK
TANGUTS.ATFINITE:
        BNE.S     TANGUTS.ATHARD                ; not zero
TANGUTS.ATQUICK:
        BRA.W     RESULTDELIVERED               ; atan(0) = 0. This exit does not set Inexact
TANGUTS.ATHARD:
        BCLR      #7,(A4)                       ; |x|
        BSR.S     ATANGUTS
        CLR.B     D1
        OR.W      D1,(A4)                       ; the sign of x
        BRA.W     TRIGFINI

;---------------------------------------------------------------------------------------------------
; ATANGUTS                                                                                  $01BD3E
;
; Calculates atan(x) for x more than 0. If x is more than 1, the routine uses atan(x) = pi/2 -
; atan(1/x). Then T is 1 or less. The routine finds the small number T - atan(T), and subtracts it
; from T only at the end.
;
; For T up to tan(pi/12), T - atan(T) is T * P(T*T)/Q(T*T). For a larger T, the routine uses C =
; tan(pi/6) = 1/sqrt(3). The formula is atan(T) = pi/6 + atan(B), with B = (T - C)/(1 + T*C). Then T
; - atan(T) is A + B * P(B*B)/Q(B*B) + (C - pi/6), with A = (T - C)/(1 + 1/(T*C)).
;
; In:    A4.L  address of x, extended, more than 0
;        A6    frame of the package
; Out:   (A4)  atan(x)
; Uses:  D0, D2, A0-A2, cells W, X, Y and Z
; Name:  Apple, Elems68K3.a:503
; Apple: Toolbox/SANE/Elems68K3.a:503-637
;---------------------------------------------------------------------------------------------------
ATANGUTS:
        MOVEQ     #0,D2                         ; D2 = 0: x is 1 or less
        PEA       FPK1(PC)
        PEA       (A4)
        MOVE.W    #FOCMP,-(SP)
        _FP68K                                  ; compare x with 1
        BLS.S     ATANGUTS.AGNOINV
        MOVEQ     #-1,D2                        ; x is more than 1: use 1/x
        MOVEA.L   A4,A0
        LEA       -elCellW(A6),A1
        BSR.W     A0TOA1                        ; cell W = x
        PEA       (A1)
        LEA       FPK1(PC),A0
        MOVEA.L   A4,A1
        BSR.W     A0TOA1                        ; result = 1
        PEA       (A1)
        MOVE.W    #FODIV,-(SP)
        _FP68K                                  ; result = 1/x
        ; Keep a copy of T on the stack for the last step. Then select the method.
ATANGUTS.AGNOINV:
        MOVE.L    (A4)+,-(SP)                   ; T is not above 1
        MOVE.L    (A4)+,-(SP)
        MOVE.W    (A4),-(SP)
        SUBQ.L    #8,A4
        PEA       FPKATNCONS(PC)
        PEA       (A4)
        MOVE.W    #FOCMP,-(SP)
        _FP68K                                  ; compare T with tan(pi/12)
        BGT.S     ATANGUTS.AGLONGFORM
        LEA       ATANQ(PC),A2
        BSR.W     POVERQ                        ; X = P(T*T)/Q(T*T)
        PEA       (A0)
        PEA       (A4)
        MOVE.W    #FOMUL,-(SP)
        _FP68K                                  ; result = T * P/Q
        BRA.W     ATANGUTS.AGFINI
ATANGUTS.AGLONGFORM:
        MOVEA.L   A4,A0                         ; the longer calculation
        LEA       -elCellW(A6),A1
        BSR.W     A0TOA1                        ; cell W = T
        PEA       FPKX2(PC)
        PEA       (A1)
        MOVE.W    #FOMUL,-(SP)
        _FP68K                                  ; W = T*C
        PEA       (A1)                          ; the source for the division
        LEA       FPK1(PC),A0
        LEA       -elCellY(A6),A1
        BSR.W     A0TOA1                        ; cell Y = 1
        PEA       (A1)
        MOVE.W    #FODIV,-(SP)
        _FP68K                                  ; Y = 1/(T*C)
        PEA       FPK1(PC)
        PEA       (A1)
        CLR.W     -(SP)                         ; FOADD
        _FP68K                                  ; Y = 1 + 1/(T*C)
        PEA       FPK1(PC)
        PEA       -elCellW(A6)
        CLR.W     -(SP)                         ; FOADD
        _FP68K                                  ; W = 1 + T*C
        PEA       FPKX2(PC)
        PEA       (A4)
        MOVE.W    #FOSUB,-(SP)
        _FP68K                                  ; result = T - C
        MOVEA.L   A4,A0
        LEA       -elCellZ(A6),A1
        BSR.W     A0TOA1                        ; cell Z = T - C
        PEA       -elCellW(A6)
        PEA       (A4)
        MOVE.W    #FODIV,-(SP)
        _FP68K                                  ; result = B
        PEA       -elCellY(A6)
        PEA       (A1)
        MOVE.W    #FODIV,-(SP)
        _FP68K                                  ; Z = A
        LEA       ATANQ(PC),A2
        BSR.W     POVERQ                        ; X = P(B*B)/Q(B*B). This keeps Z
        PEA       (A0)
        PEA       (A4)
        MOVE.W    #FOMUL,-(SP)
        _FP68K                                  ; result = B * P/Q
        PEA       FPKX2FX2(PC)
        PEA       (A4)
        CLR.W     -(SP)                         ; FOADD
        _FP68K                                  ; add C - pi/6
        PEA       -elCellZ(A6)
        PEA       (A4)
        CLR.W     -(SP)                         ; FOADD
        _FP68K                                  ; add A
        ; The result field has T - atan(T). Move T from the stack to cell W. The words come in the
        ; opposite sequence, thus A1 starts at the last word.
ATANGUTS.AGFINI:
        LEA       8-elCellW(A6),A1
        MOVE.W    (SP)+,(A1)
        MOVE.L    (SP)+,-(A1)
        MOVE.L    (SP)+,-(A1)
        PEA       (A1)
        PEA       (A4)
        MOVE.W    #FOSUB,-(SP)
        _FP68K                                  ; result = -atan(T)
        TST.W     D2
        BNE.S     ATANGUTS.AGSUBPI2             ; x was more than 1
        BCHG      #7,(A4)                       ; atan(T)
        RTS
ATANGUTS.AGSUBPI2:
        PEA       FPKPI2(PC)
        PEA       (A4)
        CLR.W     -(SP)                         ; FOADD
        _FP68K                                  ; pi/2 - atan(T)
        RTS
RANDTOP:
        ; The operation random (FORANDX): the next number of a sequence, x = (7^5 * x) modulo (2^31
        ; - 1). The caller supplies an integer from 1 to 2^31 - 2. The method is from an article of
        ; L. Schrage in an ACM magazine, June 1979 (see Elems68K3.a:641-668).
        PEA       FPKARAND(PC)
        PEA       (A4)
        MOVE.W    #FOMUL,-(SP)
        _FP68K                                  ; x = 7^5 * x
        PEA       FPKPRAND(PC)
        PEA       (A4)
        MOVE.W    #FOREM,-(SP)
        _FP68K                                  ; the remainder is between -(2^30) and 2^30
        TST.B     (A4)                          ; is the remainder positive?
        BPL.S     ATANGUTS.randDone
        PEA       FPKPRAND(PC)
        PEA       (A4)
        CLR.W     -(SP)                         ; FOADD
        _FP68K                                  ; move it into the range from 1 to 2^31 - 2
ATANGUTS.randDone:
        BRA.W     RESULTDELIVERED               ; end of the package
LOG21P:
        ; The tables of the polynomials and the constants of the package. Each number is extended: a
        ; word with the sign and the exponent, then 64 bits of digits. A table starts with the
        ; highest power, N. Then it has N + 1 factors, that of the highest power first. The value of
        ; each factor is beside it. S is the argument that POLYEVAL gets, a square. The formula for
        ; log2(1 + T) is R * P(R*R)/Q(R*R), with R = T/(2 + T). This is the table for P. See
        ; Elems68K1.a:710-715.
        DC.W      5                             ; the degree
        DC.W      $3FF6,$B946,$46AF,$F6CE,$3BFF ; 0.00282706476 * S^5
        DC.W      $3FF9,$94F4,$3221,$4D61,$FBEB ; 0.0181828479 * S^4
        DC.W      $3FFB,$DC97,$8903,$D944,$7893 ; 0.107710905 * S^3
        DC.W      $3FFF,$9F9E,$3946,$57CA,$1D05 ; 1.24701611 * S^2
        DC.W      $C001,$CD6B,$C53A,$46EC,$DC9A ; -6.41940557 * S
        DC.W      $4001,$B483,$97E7,$BAE6,$FCE0 ; 5.64106364
LOG21Q:
        ; Q for log2(1 + T).
        DC.W      2                             ; the degree
        DC.W      $3FFF,$8000,$0000,$0000,$0000 ; 1 * S^2
        DC.W      $C000,$B818,$35C3,$CE0A,$5E1D ; -2.87647766 * S
        DC.W      $3FFF,$FA3E,$DF0E,$DDF4,$1A96 ; 1.95504368
EXP21P:
        ; The formula for 2^T - 1 is 2*T*P(T*T) / (Q(T*T) - T*P(T*T)). This is the table for P. See
        ; Elems68K2.a:246-249.
        DC.W      3                             ; the degree
        DC.W      $BFEE,$FF88,$90C8,$1B20,$9B79 ; -0.0000152309811 * S^3
        DC.W      $3FF9,$DA5C,$84EF,$B813,$272F ; 0.0266554448 * S^2
        DC.W      $4003,$97D3,$BAEA,$F80F,$FD45 ; 18.9783839 * S
        DC.W      $4009,$AB86,$71A1,$95BE,$FF0C ; 1372.20137
EXP21Q:
        ; Q for 2^T - 1.
        DC.W      2                             ; the degree
        DC.W      $3FFF,$8000,$0000,$0000,$0000 ; 1 * S^2
        DC.W      $4006,$D548,$7002,$984B,$5AB4 ; 213.282959 * S
        DC.W      $400A,$F775,$612E,$96B7,$0780 ; 3959.33623
FPK1:
        ; Constants.
        DC.W      $3FFF,$8000,$0000,$0000,$0000 ; 1
FPKM1:
        DC.W      $BFFF,$8000,$0000,$0000,$0000 ; -1
FPK0:
        DC.W      $0000,$0000,$0000,$0000,$0000 ; 0
FPKM0:
        DC.W      $8000,$0000,$0000,$0000,$0000 ; -0
FPK2:
        DC.W      $4000,$8000,$0000,$0000,$0000 ; 2
FPKMAXINT:
        DC.W      $400D,$FFFE,$0000,$0000,$0000 ; 32767, the largest step for one FOSCALB operation
FPKINF:
        DC.W      $7FFF,$0000,$0000,$0000,$0000 ; infinity
FPKMINF:
        DC.W      $FFFF,$0000,$0000,$0000,$0000 ; -infinity
FPK3:
        DC.W      $4000,$C000,$0000,$0000,$0000 ; 3
FPKFOURTH:
        DC.W      $3FFD,$8000,$0000,$0000,$0000 ; 1/4
FPKHALF:
        DC.W      $3FFE,$8000,$0000,$0000,$0000 ; 1/2
FPK34:
        DC.W      $3FFE,$C000,$0000,$0000,$0000 ; 3/4
FPK78:
        DC.W      $3FFE,$E000,$0000,$0000,$0000 ; 7/8
FPKPI2:
        DC.W      $3FFF,$C90F,$DAA2,$2168,$C235 ; pi/2
FPKPI4: DC.W      $3FFE,$C90F,$DAA2,$2168,$C235 ; pi/4. The package does not use it
FPKARAND: DC.W      $400D,$834E,$0000,$0000,$0000 ; 16807 = 7^5
FPKPRAND: DC.W      $401D,$FFFF,$FFFE,$0000,$0000 ; 2147483647 = 2^31 - 1
FPKSQRT2:
        DC.W      $3FFF,$B504,$F333,$F9DE,$6484 ; sqrt(2)
FPKSQRTHALF:
        DC.W      $3FFE,$B504,$F333,$F9DE,$6484 ; sqrt(1/2)
FPKE:   DC.W      $4000,$ADF8,$5458,$A2BB,$4A9B ; e. The package does not use it
FPKLOGE2:
        DC.W      $3FFE,$B172,$17F7,$D1CF,$79AC ; ln(2)
FPKX2:  DC.W      $3FFE,$93CD,$3A2C,$8198,$E26A ; C of ATANGUTS: 1/sqrt(3) = tan(pi/6)
FPKX2FX2: DC.W      $3FFA,$DC2A,$86B1,$5FDB,$6462 ; C - pi/6
FPKATNCONS: DC.W      $3FFD,$8930,$A2F4,$F66A,$B18A ; tan(pi/12): above this number ATANGUTS uses C
SINQ:
        ; The tables for sin(x), first Q and then P. The sequence is important: POVERQ finds P
        ; through the end of Q.
        DC.W      3                             ; the degree
        DC.W      $3FFF,$8000,$0000,$0000,$0000 ; 1 * S^3
        DC.W      $4007,$88D8,$B844,$A6A8,$5A30 ; 273.693123 * S^2
        DC.W      $400E,$8A15,$8A49,$0979,$2320 ; 35349.5402 * S
        DC.W      $4013,$FAA9,$FE26,$FE63,$F22B ; 2053439.77
SINP:   DC.W      3                             ; the degree
        DC.W      $BFFE,$C250,$86AE,$43F5,$CBF5 ; -0.759041231 * S^3
        DC.W      $4006,$9E76,$EC66,$BEE7,$6BA2 ; 158.464545 * S^2
        DC.W      $C00C,$AF51,$A1D6,$C4C4,$AA01 ; -11220.4080 * S
        DC.W      $4011,$A71B,$FEC4,$A997,$F6CE ; 342239.962
COSQ:
        ; The tables for cos(x), first Q and then P.
        DC.W      3                             ; the degree
        DC.W      $3FFF,$8000,$0000,$0000,$0000 ; 1 * S^3
        DC.W      $4007,$A6D9,$6A95,$FBDF,$9685 ; 333.698565 * S^2
        DC.W      $400E,$C7A7,$EA65,$E85D,$156B ; 51111.9156 * S
        DC.W      $4014,$D26E,$871C,$7B17,$52B2 ; 3447713.78
COSP:   DC.W      3                             ; the degree
        DC.W      $BFFB,$D57E,$18D7,$A6F6,$D758 ; -0.104244417 * S^3
        DC.W      $4003,$E364,$937E,$32B3,$D072 ; 28.4241094 * S^2
        DC.W      $C00A,$A62D,$4056,$586B,$C045 ; -2658.82821 * S
        DC.W      $4010,$8C49,$AF68,$520F,$8C7A ; 143654.741
TANQ:
        ; The tables for tan(x), first Q and then P.
        DC.W      3                             ; the degree
        DC.W      $BFFF,$8000,$0000,$0000,$0000 ; -1 * S^3
        DC.W      $4005,$B513,$0324,$83C0,$0955 ; 90.5371334 * S^2
        DC.W      $C009,$D1FF,$B242,$5762,$E0CF ; -1679.99051 * S
        DC.W      $400A,$E190,$9309,$9376,$66AB ; 3609.03590
TANP:   DC.W      3                             ; the degree
        DC.W      $BFE9,$B1FC,$3363,$D79B,$2838 ; -3.31523193e-7 * S^3
        DC.W      $3FFD,$AA9D,$71D8,$3EC7,$4CD1 ; 0.333232458 * S^2
        DC.W      $C003,$E9CD,$8E24,$B965,$7DBB ; -29.2253688 * S
        DC.W      $4007,$F09A,$3670,$9D4B,$1836 ; 481.204786
        ; The tables for atan(x), first Q and then P. The last factor of P is 0.
ATANQ:  DC.W      4                             ; the degree
        DC.W      $3FFF,$98D3,$1EAE,$2AFA,$5DAD ; 1.19394287 * S^4
        DC.W      $4003,$8F79,$4CD8,$B3CD,$EFD9 ; 17.9342286 * S^3
        DC.W      $4005,$8E37,$ED85,$70B8,$B368 ; 71.1092340 * S^2
        DC.W      $4005,$CDA4,$BEA1,$AC59,$F3B8 ; 102.821767 * S
        DC.W      $4004,$C405,$9C55,$4CF0,$C656 ; 49.0054792
ATANP:  DC.W      4                             ; the degree
        DC.W      $3FFF,$8000,$0000,$0000,$0000 ; 1 * S^4
        DC.W      $4002,$A23B,$6C13,$1F92,$0E30 ; 10.1395074 * S^3
        DC.W      $4003,$C3C8,$593D,$FA3A,$486F ; 24.4728265 * S^2
        DC.W      $4003,$82AE,$6838,$DDF5,$D945 ; 16.3351597 * S
        DC.W      $0000,$0000,$0000,$0000,$0000 ; 0
