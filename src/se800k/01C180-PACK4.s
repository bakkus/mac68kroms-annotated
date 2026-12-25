; 01C180-PACK4.s
; PACK 4: floating-point arithmetic (Toolbox/SANE/FPCtrl.a, FPOps.a, FPBD.a)
; $01C180-$01D340
;
; This package is the arithmetic of SANE, the Standard Apple Numerics Environment. One trap, _FP68K,
; does all the operations. They calculate, compare, and convert between number formats and to and
; from decimal records. In this ROM, only PACK 5 calls the trap.
;
; THE OPERATION WORD. The caller puts the addresses of the operands on the stack, that of the
; destination last, and then the operation word. The package removes all of them. Bits 4-0 of the
; word select the operation. An even code is arithmetic, for example FOADD. An odd code does the
; other work, for example with the environment, a sign, or a decimal number. Bits 13-11 are the
; format:
;
;     0  FFEXT   extended, 10 bytes: sign, 15 bits of exponent, 64 bits of significand
;     1  FFDBL   double, 8 bytes: sign, 11 bits of exponent, 52 bits of fraction
;     2  FFSGL   single, 4 bytes: sign, 8 bits of exponent, 23 bits of fraction
;     4  FFINT   integer, 2 bytes
;     5  FFLNG   integer, 4 bytes
;     6  FFCOMP  comp, an integer of 8 bytes. The number -(2^63) is its NaN
;
; Usually this is the format of the source, and the destination is an extended number. For FOX2Z and
; FOD2B it is the format of the destination. For FONEXT, the 2 operands have this format.
;
; THE ENVIRONMENT. FPState has one word, and then the address of the halt procedure.
;
;     bits 14-13  the rounding direction: 0 = to the nearest, 1 = up, 2 = down, 3 = to zero
;     bits 12-8   the exception flags: Inexact, Divide-by-zero, Overflow, Underflow, Invalid
;     bit 7       ROUND increased the last result
;     bits 6-5    the precision of results: 0 = extended, 1 = double, 2 = single
;     bits 4-0    the halts, one for each exception, in the same order as the flags
;
; Arithmetic sets flags, but it does not clear a flag that is there. If the halt bit of a new
; exception is 1, CHKERR calls the halt procedure.
;
; A NUMBER IN THE REGISTERS. FPUnpack changes all formats into the one below. An operation with one
; operand has it in the registers of the source. The result is also there.
;
;                   source      destination
;     significand   D4:D5       A1:A2         64 bits. The first bit of a usual number is 1
;     exponent      A4          A3            with the bias $3FFF. $7FFF = infinity or a NaN
;     sign          D6, bit 7   D6, bit 6     bit 5 of D6 = 1: the signs are different
;
; The low word of D7 has the bits below the significand, for ROUND. The high word of D6 has the
; control bits of the operation, and bits 12-8 of D6 are its new exception flags.
;
; HOW ARITHMETIC WORKS. A call from a program starts at FPBEGIN. A call from the package to its own
; code starts at REFP68K.
;
;     1. FPCOM adds a word of OPMASKS to the operation word. It tells which operands to read.
;     2. FPUnpack reads the operands. If one is a NaN, NANS does the work of steps 3 and 4.
;     3. The code of the operation calculates, for example ADDTOP. If there are 2 operands, a table
;        has 9 combinations of number, zero and infinity.
;     4. COERCE makes the result agree with the precision, and finds Underflow and Overflow.
;     5. FPPack writes the result in the format of the destination.
;     6. CHKERR adds the flags to the environment, and POP1 or POP2 returns.
;
; FOCMP, FOCPX and FOCLASS do not do steps 4 and 5. The result of a comparison is in the CCR. An odd
; code goes from FPCOM to ODDBALL.
;
; DECIMAL NUMBERS. A decimal record has a sign, an exponent, and the digits as text. FOD2B makes a
; 64-bit integer from the digits, and FOB2D makes an integer with the necessary number of digits.
; DBCORE does the other part for them: it multiplies or divides by a power of 10. These 2 operations
; and FONEXT call the package again for their steps. Thus the halt procedure can get the operation
; word of such a step.
;
; WHERE TO START. Read REFP68K, FPUnpack, ADDTOP, COERCE and FPPack before the operations.
;
; FAULTS. SCOERCE and PACKEXT have faults.

        ; This long and the next are the header of a block in the zone of the ROM resources. They
        ; give the size of the block and the offset of its master pointer in the zone.
        DC.L      $C00011C0,$00000058

;---------------------------------------------------------------------------------------------------
; _PACK_4_                                                                                  $01C188
;
; The start of the resource 'PACK' 4. The trap _FP68K (_Pack4) comes here. Other names for it are
; the Standard Apple Numerics Environment (SANE) and the Floating-Point Arithmetic Package.
;
; In:    (SP).L   return address
;        4(SP).W  operation word, for example FFEXT+FOADD
;        6(SP).L  address of the destination
;        $A(SP).L  address of the source, for an operation with 2 addresses
; Out:   see FPCOM
; Uses:  CCR. After FOREM also D0
; Map:   _PACK_4_
; Apple: Toolbox/SANE/FPCtrl.a:50-59
;---------------------------------------------------------------------------------------------------
_PACK_4_:
        BRA.S     FPBEGIN
        DC.W      0                             ; flags
        DC.L      'PACK'                        ; resource type
        DC.W      4                             ; resource ID
        DC.W      2                             ; version

;---------------------------------------------------------------------------------------------------
; FPBEGIN                                                                                   $01C194
;
; The entry for an external caller. It saves the registers and gets the address of the
; floating-point environment, then FPCOM does the operation.
;
; In:    the stack of _PACK_4_
; Out:   to FPCOM, with A0 = address of FPState
; Uses:  CCR. After FOREM also D0
; Name:  Apple, FPCtrl.a:83
; Apple: Toolbox/SANE/FPCtrl.a:83-124
;---------------------------------------------------------------------------------------------------
FPBEGIN:
        LINK.W    A6,#-fpCount                  ; space for the number of bytes to remove at the end
        MOVEM.L   D0-A4,-(SP)                   ; 13 longs. D0 is on top
        MOVEA.W   #FPState,A0
        BRA.S     FPCOM
OPMASKS:
        ; One word for each operation with an even code. FPCOM adds it to the operation word. $80:
        ; it reads the destination. $40: it reads the source. $20: it gives a result. $01: it has 2
        ; addresses. $100: the format in the operation word is for the destination, not the source.
        DC.W      $00E1                         ; FOADD
        DC.W      $00E1                         ; FOSUB
        DC.W      $00E1                         ; FOMUL
        DC.W      $00E1                         ; FODIV
        DC.W      $00C1                         ; FOCMP
        DC.W      $00C1                         ; FOCPX
        DC.W      $00E1                         ; FOREM
        DC.W      $0061                         ; FOZ2X
        DC.W      $0161                         ; FOX2Z
        DC.W      $00A0                         ; FOSQRT
        DC.W      $00A0                         ; FORTI
        DC.W      $00A0                         ; FOTTI
        DC.W      $00A1                         ; FOSCALB: a special code reads the integer source
        DC.W      $00A0                         ; FOLOGB
        DC.W      $0041                         ; FOCLASS: a special code writes the integer result

;---------------------------------------------------------------------------------------------------
; REFP68K                                                                                   $01C1C0
;
; The entry for a call from the package to itself. It does not calculate the address of the
; environment again. It continues into FPCOM, which does one operation of FP68K.
;
; FPCOM reads the operation word, unpacks the operands and goes to the code of the operation. After
; that it packs the result, sets the exception flags, calls the halt procedure if it is necessary,
; and removes the arguments.
;
; In:    the stack of _PACK_4_
;        A0.L  address of the environment: a word with flags and modes, then the address of the halt
;        procedure
; Out:   the result, at the address of the destination
;        CCR   result of a comparison: Z = equal, C and N and X = less, V = not comparable (a NaN),
;        none = more. CCR = 0 for other operations with an even code. After an operation with an odd
;        code it has no meaning
;        D0.W  only for FOREM: the low 7 bits of the quotient, with its sign
; Uses:  the caller sees only CCR change, and D0 after FOREM
; Name:  Apple, FPCtrl.a:154
; Apple: Toolbox/SANE/FPCtrl.a:154-445
;---------------------------------------------------------------------------------------------------
REFP68K:
        LINK.W    A6,#-fpCount
        MOVEM.L   D0-A4,-(SP)
FPCOM:
        MOVE.W    fpOpWord(A6),D6
        MOVEQ     #fpOpMask,D7                  ; D7 = operation code
        AND.W     D6,D7
        BCLR      #0,D6
        BNE.W     ODDBALL                       ; odd code: an operation on the environment, or decimal
        BCLR      #FBLSTRND,fpEnvLow(A0)        ; ROUND sets this bit if it increases the result
        ; Make the control bits. D6 gets the information from the table. Bits 15 and 14 get the
        ; precision that the environment sets: single, double, or none of them for extended.
        OR.W      OPMASKS(PC,D7.W),D6
        MOVEQ     #PRECMSK,D0                   ; the precision is in the low byte
        AND.B     fpEnvLow(A0),D0
        ROR.W     #7,D0                         ; to bits 14 and 15
        OR.W      D0,D6
        BTST      #8,D6
        BEQ.S     REFP68K.haveMask              ; the format is for the source
        ; The format in the operation word is for the result. Move it to the bits for the
        ; destination. The result must also have the precision of that format, not that of the
        ; environment.
        MOVE.W    D6,D0
        ANDI.W    #$FF,D6                       ; remove format and precision
        ANDI.W    #OPFOMASK,D0
        MOVE.W    D0,D1
        LSL.W     #3,D1                         ; FFDBL goes to bit 14, FFSGL to bit 15
        ROR.W     #3,D0                         ; from bits 11-13 to bits 8-10
        OR.W      D0,D6
        OR.W      D1,D6
        ; From here, the high word of D6 has the control bits. Its low word is for the result:
        ; exception flags in the high byte and the signs in the low byte. D2 shows which operands
        ; are NaNs, and D3 shows the class of the operands.
REFP68K.haveMask:
        SWAP      D6
        MOVEQ     #0,D2
        MOVE.L    D2,D3
        MOVE.W    D2,D6
        ; Unpack the destination and then the source. The last operand is in D4:D5 (digits), A4
        ; (exponent) and bit 7 of D6 (sign). If there are 2 operands, the destination moves to
        ; A1:A2, A3 and bit 6 of D6.
        BTST      #fpDstInBit,D6
        BEQ.S     REFP68K.source                ; not an input
        MOVE.L    D6,D0
        SWAP      D0
        ROR.W     #7,D0                         ; the format * 2 in bits 1-3
        MOVEA.L   LKADR1(A6),A3
        BSR.W     FPUnpack
REFP68K.source:
        BTST      #fpSrcInBit,D6
        BEQ.S     REFP68K.haveOperands          ; one operand only
        MOVEA.L   D4,A1                         ; the destination goes to A1:A2
        MOVEA.L   D5,A2
        MOVE.L    A4,-(SP)                      ; its exponent: D4, D5 and A4 get the source
        ROR.B     #1,D6                         ; its sign goes to bit 6
        ADD.W     D2,D2                         ; D2 = 4 if the destination is a NaN
        MOVE.W    D3,D0
        ADD.W     D3,D3
        ADD.W     D0,D3                         ; D3 = 3 * class of the destination
        MOVE.L    D6,D0
        SWAP      D0
        ROL.W     #6,D0                         ; the format of the source * 2 in bits 1-3
        MOVEA.L   LKADR2(A6),A3
        BSR.W     FPUnpack
        MOVEA.L   (SP)+,A3                      ; A3 = exponent of the destination
        ; Bit 5 of D6 = 1 if the signs of the 2 operands are different. The shift to the left sets V
        ; if bit 7 changes.
REFP68K.haveOperands:
        ASL.B     #1,D6
        BVC.S     REFP68K.sameSign
        BSET      #6,D6
REFP68K.sameSign:
        ROXR.B    #1,D6                         ; the signs go back to their positions
        ; Go to the code of the operation. D7 is clear: its high word is for the CCR result, and its
        ; low word is for the bits below the digits. D3 selects one of 9 combinations: 3 * class of
        ; the destination + class of the source. The classes are 0 = number, 2 = zero, 4 = infinity.
        MOVE.W    D7,D0
        MOVEQ     #0,D7
        PEA       REFP68K.prepack(PC)           ; the return address for that code
        TST.W     D2                            ; is an operand a NaN?
        BNE.W     NANS
REFP68K.dispatch:
        MOVE.W    REFP68K.operations(PC,D0.W),D0
        JMP       REFP68K.dispatch(PC,D0.W)
        ; The code of each operation, as an offset from the instruction before the jump.
REFP68K.operations:                             ; operations with an even code
        DC.W      ADDTOP-REFP68K.dispatch       ; FOADD
        DC.W      SUBTOP-REFP68K.dispatch       ; FOSUB
        DC.W      MULTOP-REFP68K.dispatch       ; FOMUL
        DC.W      DIVTOP-REFP68K.dispatch       ; FODIV
        DC.W      CMPTOP-REFP68K.dispatch       ; FOCMP
        DC.W      CMPTOP-REFP68K.dispatch       ; FOCPX
        DC.W      REMTOP-REFP68K.dispatch       ; FOREM
        DC.W      CVT2E-REFP68K.dispatch        ; FOZ2X
        DC.W      CVTE2-REFP68K.dispatch        ; FOX2Z
        DC.W      SQRTTOP-REFP68K.dispatch      ; FOSQRT
        DC.W      RINT-REFP68K.dispatch         ; FORTI
        DC.W      TINT-REFP68K.dispatch         ; FOTTI
        DC.W      $0930                         ; FOSCALB, at $01CB90
        DC.W      LOGBTOP-REFP68K.dispatch      ; FOLOGB
        DC.W      $0940                         ; FOCLASS, at $01CBA0
        ; The code of the operation returns here. Write the result, if there is one.
REFP68K.prepack:
        BTST      #fpDstOutBit,D6
        BEQ.S     CHKERR                        ; FOCMP, FOCPX, FOCLASS: no result number
        MOVE.L    D6,D0
        SWAP      D0
        ROR.W     #7,D0                         ; the format * 2 in bits 1-3
        BSR.W     FPPack
CHKERR:
        ; Add the new exception flags to the environment. An exception causes a halt if its bit in
        ; the low byte of the environment word is set.
        SWAP      D7                            ; CCR result to the low word
        MOVE.W    (A0),D0
        CLR.B     D6                            ; only the flags
        OR.W      D6,D0
        MOVE.W    D0,(A0)+                      ; A0 points to the address of the halt procedure
        ROR.W     #8,D6                         ; new flags to the low byte, above the halt bits
        AND.W     D6,D0
        BEQ.S     REFP68K.noHalt                ; no new exception with its halt bit set
        ; Call the halt procedure with a Pascal interface: HaltProc(VAR information; address3,
        ; address2, address1: Ptr; operation: INTEGER). The information is the word of exceptions,
        ; then the CCR result. The copy of the arguments starts 2 bytes too low, to have 4 longs.
        ; ADDQ removes that word. The procedure must keep D6, because the code uses it after the
        ; call.
        MOVE.W    D7,-(SP)
        MOVE.W    D0,-(SP)
        PEA       (SP)
        MOVEM.L   fpRet+2(A6),D0-D3
        MOVEM.L   D0-D3,-(SP)
        ADDQ.L    #2,SP                         ; remove the low word of the return address
        MOVEA.L   (A0),A0
        JSR       (A0)
        MOVE.L    (SP)+,D7                      ; the procedure can change the CCR result
REFP68K.noHalt:
        BTST      #fpTwoAdrBit,D6
        BEQ.S     POP1
POP2:
        MOVEQ     #STKREM2,D0                   ; return address, operation word, 2 addresses
        MOVEQ     #LKADR2,D1
        BRA.S     POPIT

;---------------------------------------------------------------------------------------------------
; POP1                                                                                      $01C2CA
;
; The exit of the package after an operation with one address. POP2 and POP3 are for 2 and 3
; addresses. POPIT, which all of them use, puts back the registers and removes the arguments.
;
; In:    D7.B  CCR for the caller
;        A6    frame of the package. The saved registers are on the stack below it
; Out:   CCR   from D7
;        D0-D7, A0-A4, A6  the values of the caller
; Uses:  D0-D7, A0-A4, A6
; Name:  Apple, FPCtrl.a:446
; Apple: Toolbox/SANE/FPCtrl.a:446-456
;---------------------------------------------------------------------------------------------------
POP1:
        MOVEQ     #STKREM1,D0                   ; return address, operation word, 1 address
        MOVEQ     #LKADR1,D1
POPIT:
        ; The count goes into the word that is on top of the stack after the MOVEM. The return
        ; address replaces the last argument. MOVEM and ADDA do not change the CCR.
        MOVE.W    D0,-fpCount(A6)
        MOVE.L    fpRet(A6),0(A6,D1.W)
        MOVEA.L   (A6),A6                       ; as UNLK, but SP stays at the saved registers
        MOVE.W    D7,CCR
        MOVEM.L   (SP)+,D0-A4
        ADDA.W    (SP),SP                       ; SP = address of the return address
        RTS

;---------------------------------------------------------------------------------------------------
; POP3                                                                                      $01C2E4
;
; The exit of the package after an operation with 3 addresses. Only the conversion from binary to
; decimal (FOB2D) has 3.
;
; In:    as for POP1
; Out:   as for POP1
; Uses:  D0-D7, A0-A4, A6
; Name:  Apple, FPCtrl.a:464
; Apple: Toolbox/SANE/FPCtrl.a:464-467
;---------------------------------------------------------------------------------------------------
POP3:
        MOVEQ     #STKREM3,D0                   ; return address, operation word, 3 addresses
        MOVEQ     #LKADR3,D1
        BRA.S     POPIT

;---------------------------------------------------------------------------------------------------
; FPUnpack                                                                                  $01C2EA
;
; Reads a number of one of the 6 formats and divides it into sign, exponent and digits (the
; significand, 64 bits). All operations use such numbers. The exponent has the bias of the extended
; format. Bit 63 of the significand is always 1 for a number that is not 0.
;
; In:    D0.W  format in bits 1-3: 0 = extended, 1 = double, 2 = single, 4 = 16-bit integer, 5 =
;        32-bit integer, 6 = comp (64-bit integer)
;        A3.L  address of the number
;        D6    bit 7 = 0
; Out:   D4:D5  digits
;        A4.L  exponent: 0 for zero, $7FFF for infinity and NaN
;        D6    bit 7 = sign. Bit 8, the Invalid flag, is set for a signaling NaN
;        D2.W  2 more for a NaN
;        D3.W  2 more for zero, 4 more for infinity
;        D3    bit 31 is set for a denormal number
; Uses:  D0-D6, A4
; Name:  ours. Apple's name is UNPACK, FPCtrl.a:522
; Apple: Toolbox/SANE/FPCtrl.a:522-749
;---------------------------------------------------------------------------------------------------
FPUnpack:
        MOVEQ     #0,D4
        MOVE.L    D4,D5
        ANDI.W    #$E,D0
        MOVE.W    UNPCASE(PC,D0.W),D0
        JMP       FPUnpack(PC,D0.W)
UNPCASE:
        DC.W      UNPEXT-FPUnpack               ; 0: extended
        DC.W      UNPDBL-FPUnpack               ; 1: double
        DC.W      UNPSGL-FPUnpack               ; 2: single
        DC.W      UNPEXT-FPUnpack               ; 3: not a format, the same as extended
        DC.W      UNPI16-FPUnpack               ; 4: 16-bit integer
        DC.W      UNPI32-FPUnpack               ; 5: 32-bit integer
        DC.W      UNPC64-FPUnpack               ; 6: comp
UNPI16:
        ; Integers: start with the exponent for the top bit of the integer, without the bias.
        MOVEQ     #$F,D0
        MOVE.W    (A3),D4
        SWAP      D4                            ; the integer is at the left end of D4
        BRA.S     FPUnpack.integer
UNPI32:
        MOVEQ     #$1F,D0
        MOVE.L    (A3),D4
        BRA.S     FPUnpack.integer
UNPC64:
        MOVEQ     #$3F,D0
        MOVE.L    (A3),D4
        MOVE.L    fpLow32(A3),D5
        BEQ.S     FPUnpack.compNaN              ; the low long is 0: is it the NaN?
        TST.L     D4
        BRA.S     FPUnpack.intSign
FPUnpack.compNaN:
        CMPI.L    #-$80000000,D4                ; the comp format has one NaN, the number -(2^63)
        BNE.S     FPUnpack.integer
        MOVEA.W   #fpMaxExp,A4
        MOVEQ     #NANCOMP,D4
        SWAP      D4
        BSET      #QNANBIT,D4                   ; it does not cause Invalid
        BRA.S     FPUnpack.nan
FPUnpack.integer:
        TST.L     D4
        BEQ.S     FPUnpack.zero
FPUnpack.intSign:
        BPL.S     FPUnpack.intBias
        BSET      #7,D6                         ; sign, then the positive value
        NEG.L     D5
        NEGX.L    D4
FPUnpack.intBias:
        ADDI.W    #fpBias,D0
        TST.L     D4
        BMI.S     FPUnpack.number               ; bit 63 is 1
        BRA.S     FPUnpack.normalize            ; shift, but do not set the mark for a denormal number
UNPEXT:
        MOVE.W    (A3),D0                       ; sign and exponent
        BPL.S     FPUnpack.extDigits
        BSET      #7,D6
        BCLR      #$F,D0
FPUnpack.extDigits:
        MOVE.L    fpSigHi(A3),D4
        MOVE.L    fpSigLo(A3),D5
        CMPI.W    #fpMaxExp,D0
        BEQ.S     FPUnpack.maxExp
        TST.L     D4
        BMI.S     FPUnpack.number               ; bit 63 is 1: the usual number
        ; Bit 63 is 0: the number is zero, or it is denormal.
FPUnpack.zeroOrTiny:
        TST.L     D4
        BNE.S     FPUnpack.denormal
        TST.L     D5
        BNE.S     FPUnpack.denormal
FPUnpack.zero:
        SUBA.L    A4,A4                         ; exponent 0
        ADDQ.W    #fpZeroArg,D3
        RTS
FPUnpack.denormal:
        BSET      #$1F,D3                       ; FOCLASS uses this mark
FPUnpack.normalize:
        SUBQ.W    #1,D0                         ; move the first 1 to bit 63
        ADD.L     D5,D5
        ADDX.L    D4,D4
        BPL.S     FPUnpack.normalize
FPUnpack.number:
        EXT.L     D0
        MOVEA.L   D0,A4
        RTS
FPUnpack.maxExp:
        MOVEA.W   #fpMaxExp,A4                  ; infinity or NaN
        BCLR      #$1F,D4                       ; ignore bit 63
        TST.L     D4
        BNE.S     FPUnpack.nan
        TST.L     D5
        BNE.S     FPUnpack.nan
        ADDQ.W    #fpInfArg,D3
        RTS
FPUnpack.nan:
        BSET      #QNANBIT,D4
        BNE.S     FPUnpack.countNaN             ; it was a quiet NaN
        BSET      #FBINVALID+8,D6               ; a signaling NaN: it becomes quiet, and the operation is invalid
FPUnpack.countNaN:
        ADDQ.W    #2,D2
        RTS
UNPSGL:
        ; Single: sign, 8 bits of exponent, 23 bits of fraction. The first 1 of a usual number is
        ;         not in the format.
        MOVEQ     #0,D0
        MOVE.L    (A3),D4
        ADD.B     D6,D6                         ; make space for the sign, at bit 7
        ADD.L     D4,D4
        ROXR.B    #1,D6
        ROL.L     #8,D4                         ; exponent to the low byte
        MOVE.B    D4,D0
        BEQ.S     FPUnpack.sglTiny              ; zero or denormal
        MOVE.B    #1,D4                         ; the first 1 of the number, in place of the exponent
        ROR.L     #1,D4
        CMPI.B    #$FF,D0                       ; infinity or NaN
        BEQ.S     FPUnpack.maxExp
        ADDI.W    #$3F80,D0                     ; change the bias from $7F to $3FFF
        BRA.S     FPUnpack.number
FPUnpack.sglTiny:
        MOVE.W    #$3F81,D0                     ; a denormal number has the exponent of the smallest usual number
        ROR.L     #1,D4
        BRA.S     FPUnpack.zeroOrTiny
UNPDBL:
        ; Double: sign, 11 bits of exponent, 52 bits of fraction. The bits go 11 positions to the
        ;         left across the 2 longs. A rotate and a mask are faster than shifts.
        MOVE.L    (A3),D4
        BPL.S     FPUnpack.dblShift
        BSET      #7,D6
FPUnpack.dblShift:
        MOVE.L    fpLow32(A3),D5
        ROL.L     #8,D5
        ROL.L     #3,D5
        ROL.L     #8,D4
        ROL.L     #4,D4
        MOVE.W    D4,D0                         ; D0 = exponent, with other bits
        LSR.L     #1,D4                         ; space for the first 1
        ANDI.W    #$F800,D4
        MOVE.W    D5,D1                         ; 11 bits go from D5 to D4
        ANDI.W    #$7FF,D1
        OR.W      D1,D4
        ANDI.W    #$F800,D5
        ANDI.W    #$7FF,D0                      ; only the exponent
        BNE.S     FPUnpack.dblNumber
        MOVE.W    #$3C01,D0                     ; zero or denormal, with the exponent of the smallest usual number
        BRA.W     FPUnpack.zeroOrTiny
FPUnpack.dblNumber:
        CMPI.W    #$7FF,D0                      ; infinity or NaN?
        BEQ.W     FPUnpack.maxExp
        BSET      #$1F,D4                       ; the first 1 of the number
        ADDI.W    #$3C00,D0                     ; change the bias from $3FF to $3FFF
        BRA.W     FPUnpack.number

;---------------------------------------------------------------------------------------------------
; INVALIDOP                                                                                 $01C426
;
; The end of an operation that has no correct result, for example 0/0. It sets Invalid and makes a
; quiet NaN that has the code of the cause. It then goes to the code for NaNs, because the result
; format can be an integer.
;
; In:    D0.L  code of the NaN, for example NANDIV
; Out:   D4:D5, A4  the result
;        D6    the Invalid flag
; Uses:  D0, D4-D6, A4
; Name:  Apple, FPCtrl.a:780
; Apple: Toolbox/SANE/FPCtrl.a:780-787
;---------------------------------------------------------------------------------------------------
INVALIDOP:
        BSET      #FBINVALID+8,D6
        SWAP      D0                            ; the code goes to bits 16-23 of the digits
        BSET      #QNANBIT,D0
        MOVE.L    D0,D4
        MOVEQ     #0,D5
        MOVEA.W   #fpMaxExp,A4
        BRA.S     INVALIDOP.takeSrc
NANS:
        ; One or 2 operands are NaNs: D2 = 2 for the source, 4 for the destination, 6 for the two.
        ; The result is the NaN. If there are 2, the NaN with the larger code is the result, and the
        ; source if the codes are equal. See FPCtrl.a:790-908.
        CMPI.W    #2,D2
        BEQ.S     INVALIDOP.takeSrc             ; only the source
        CMPI.W    #4,D2
        BEQ.S     INVALIDOP.takeDst             ; only the destination
        MOVE.L    #$FF0000,D0                   ; the bits of the code
        MOVE.L    A1,D1
        AND.L     D0,D1
        AND.L     D4,D0
        CMP.L     D0,D1
        BLE.S     INVALIDOP.takeSrc             ; the code of the source is larger or equal
INVALIDOP.takeDst:
        ROL.B     #1,D6                         ; sign of the destination to bit 7
        MOVEA.L   A3,A4
        MOVE.L    A2,D5
        MOVE.L    A1,D4
        ; Make the NaN agree with the format of the result.
INVALIDOP.takeSrc:
        BTST      #fpDstIntBit,D6
        BEQ.S     INVALIDOP.floating
        ; An integer format: the result is the most negative integer. This is also the NaN of the
        ; comp format. For comp, the code here does not set Invalid: a quiet NaN stays a NaN.
        MOVEQ     #0,D4
        MOVEQ     #1,D5
        ROR.L     #1,D5                         ; D5 = $80000000
        BTST      #fpDstLongBit,D6              ; 32-bit integer
        BNE.S     INVALIDOP.intNaN
        BTST      #fpDstCompBit,D6
        BNE.S     INVALIDOP.compResult
        SWAP      D5                            ; 16-bit integer: $8000
INVALIDOP.intNaN:
        BSET      #FBINVALID+8,D6
        RTS
INVALIDOP.compResult:
        EXG       D4,D5                         ; $80000000 in the high long
        RTS
INVALIDOP.floating:
        BTST      #fpDstOutBit,D6
        BNE.S     INVALIDOP.toFormat            ; a number as the result
        BTST      #fpOpHighBit,D6
        BNE.S     INVALIDOP.classNaN            ; FOCLASS
        MOVEQ     #fpUnordered,D0               ; FOCMP or FOCPX
        BRA.W     CMPFIN
        ; FOCLASS: only a signaling NaN has set Invalid. The operation causes no exception, thus the
        ;          code clears the flag.
INVALIDOP.classNaN:
        MOVEQ     #FCSNAN,D0
        BCLR      #FBINVALID+8,D6
        BNE.S     INVALIDOP.7
        ADDQ.W    #1,D0                         ; FCQNAN
INVALIDOP.7:
        BRA.W     CLASSFIN
INVALIDOP.toFormat:
        BTST      #fpSingleBit,D6
        BEQ.S     INVALIDOP.maybeDouble
        MOVEQ     #0,D5                         ; single: remove the bits that the format does not have
        MOVE.B    D5,D4
        BRA.S     INVALIDOP.check
INVALIDOP.maybeDouble:
        BTST      #fpDoubleBit,D6
        BEQ.S     INVALIDOP.check
        ANDI.W    #$F800,D5                     ; double: the same
INVALIDOP.check:
        MOVE.L    D4,D0
        BCLR      #QNANBIT,D0
        OR.L      D5,D0
        BNE.S     INVALIDOP.nanDone             ; bits stay: a correct NaN
        MOVEQ     #NANZERO,D4                   ; a NaN without a code gets this one
        SWAP      D4
        BSET      #QNANBIT,D4
INVALIDOP.nanDone:
        RTS

;---------------------------------------------------------------------------------------------------
; RDSTSGN                                                                                   $01C4CC
;
; The result of the operation is the destination operand, with its sign. The tables of the
; operations use this routine and its 2 other entries. RDST is for an operation that has the sign of
; the result in bit 7 of D6 already. RSRC is for a result that is equal to the source.
;
; In:    A1:A2, A3  the destination
;        D6    bit 6 = its sign
; Out:   D4:D5, A4, bit 7 of D6  the result
; Uses:  D4-D6, A4
; Name:  Apple, FPCtrl.a:941
; Apple: Toolbox/SANE/FPCtrl.a:941-949
;---------------------------------------------------------------------------------------------------
RDSTSGN:
        ADD.B     D6,D6                         ; bit 6 to bit 7
RDST:
        MOVE.L    A1,D4
        MOVE.L    A2,D5
        MOVEA.L   A3,A4
RSRC:
        RTS                                     ; the source is in the result registers already

;---------------------------------------------------------------------------------------------------
; RTSHIFT                                                                                   $01C4D6
;
; Shifts the digits to the right and keeps the information about the lost bits. The bits go into D7:
; bit 15 is the first bit below the digits. The low byte of D7 becomes $FF if a 1 goes out of D7.
; This is sufficient for ROUND.
;
; In:    D4:D5, D7.W  digits and the bits below it
;        D0.W  number of positions, 1 or more. The routine uses it as an unsigned number
; Out:   D4:D5, D7.W  the result
; Uses:  D0, D1, D4, D5, D7
; Name:  Apple, FPCtrl.a:959
; Apple: Toolbox/SANE/FPCtrl.a:959-971
;---------------------------------------------------------------------------------------------------
RTSHIFT:
        CMPI.W    #$42,D0                       ; more than 66 positions give the same result as 66
        BLS.S     RTSHIFT.1
        MOVE.W    #$42,D0
RTSHIFT.1:
        LSR.L     #1,D4
        ROXR.L    #1,D5
        ROXR.W    #1,D7
        SCS       D1                            ; a 1 went out
        OR.B      D1,D7                         ; keep it in the low byte
        SUBQ.W    #1,D0
        BNE.S     RTSHIFT.1
        RTS

;---------------------------------------------------------------------------------------------------
; ZNORMCOERCE                                                                               $01C4F0
;
; Makes the result from a number that can be zero or can have zeros at its left end. A result of 0
; gets the exponent 0 and goes back to the caller. All others go to NORMCOERCE.
;
; In:    as for COERCE, but the first 1 can be at each position, or there is none
; Out:   as for COERCE
; Uses:  D0-D2, D4-D7, A3, A4
; Name:  Apple, FPCtrl.a:986
; Apple: Toolbox/SANE/FPCtrl.a:986-995
;---------------------------------------------------------------------------------------------------
ZNORMCOERCE:
        TST.L     D4
        BNE.S     NORMCOERCE
        TST.L     D5
        BNE.S     NORMCOERCE
        TST.W     D7                            ; only bits below the digits
        BNE.S     NORMCOERCE
        SUBA.L    A4,A4                         ; zero
        RTS

;---------------------------------------------------------------------------------------------------
; NORMCOERCE                                                                                $01C500
;
; Moves the first 1 of the digits to bit 63 and makes the exponent smaller for each position. Then
; it continues into COERCE. The number must not be zero, because the loop has no other end.
;
; In:    as for COERCE, but the first 1 can be at each position
; Out:   as for COERCE
; Uses:  D0-D2, D4-D7, A3, A4
; Name:  Apple, FPCtrl.a:1001
; Apple: Toolbox/SANE/FPCtrl.a:1001-1010
;---------------------------------------------------------------------------------------------------
NORMCOERCE:
        TST.L     D4
        BRA.S     NORMCOERCE.2
NORMCOERCE.1:
        SUBQ.L    #1,A4
        ADD.W     D7,D7                         ; the bits below the digits come in from the right
        ADDX.L    D5,D5
        ADDX.L    D4,D4
NORMCOERCE.2:
        BPL.S     NORMCOERCE.1

;---------------------------------------------------------------------------------------------------
; COERCE                                                                                    $01C50E
;
; Makes a calculated number agree with the precision of the result: extended, double or single. It
; looks for an underflow, then ROUND removes the bits that the format does not have, then it looks
; for an overflow. Each precision has different code, to save tests.
;
; In:    D4:D5  digits, bit 63 = 1
;        D7.W  bits below the digits, as from RTSHIFT
;        A4.L  exponent, 32 bits because it can be out of range
;        D6    bits 31 and 30 = single, double. Bit 7 = sign
;        A0.L  address of the environment
; Out:   D4:D5, A4  the result
;        D6    the flags Inexact, Underflow and Overflow
; Uses:  D0-D2, D4-D7, A3, A4
; Name:  Apple, FPCtrl.a:1022
; Apple: Toolbox/SANE/FPCtrl.a:1022-1047
;---------------------------------------------------------------------------------------------------
COERCE:
        TST.L     D6                            ; bit 31: single
        BMI.W     SCOERCE
        BTST      #fpDoubleBit,D6
        BNE.W     DCOERCE
        SUBA.L    A3,A3                         ; the smallest exponent
        BSR.S     UFLOW
        MOVEQ     #0,D1                         ; D1:D2 = 1 in the last position
        MOVEQ     #1,D2
        BTST      #0,D5                         ; is the last bit 1? This sets Z for ROUND
        BSR.S     ROUND
        MOVEA.W   #$7FFE,A3                     ; the largest exponent of a number
        BSR.S     OFLOW
        BEQ.S     COERCE.1                      ; no overflow, or infinity is correct
        MOVEA.L   A3,A4                         ; the largest number: all bits are 1
        MOVEQ     #-1,D4
        MOVE.L    D4,D5
COERCE.1:
        RTS

;---------------------------------------------------------------------------------------------------
; UFLOW                                                                                     $01C53A
;
; Looks if the exponent is too small for the format. If it is, the routine makes a denormal number:
; it sets the smallest exponent and shifts the digits to the right. It sets Underflow. ROUND clears
; the flag again if the shift moved only zeros out.
;
; In:    A3.L  smallest exponent of the format
;        A4.L  exponent
;        D4:D5, D7.W  digits
; Out:   D4:D5, D7.W, A4  the number, with an exponent not less than A3
;        D6    the Underflow flag
; Uses:  D0, D1, D4-D7, A4
; Name:  Apple, FPCtrl.a:1056
; Apple: Toolbox/SANE/FPCtrl.a:1056-1073
;---------------------------------------------------------------------------------------------------
UFLOW:
        MOVE.L    A3,D0
        SUB.L     A4,D0
        BGT.S     UFLOW.1                       ; too small by D0 positions
        RTS
UFLOW.1:
        BSET      #FBUFLOW+8,D6
        MOVEA.L   A3,A4
        ; The count is a word without a sign. The largest one comes from FOSCALB with -32768, for the
        ; smallest extended number and a single result: $3F81 + 63 + 32768 = 49088.
        BRA.S     RTSHIFT

;---------------------------------------------------------------------------------------------------
; ROUND                                                                                     $01C54A
;
; Removes the bits below the digits and increases the digits by 1 in the last position, if the mode
; of the environment tells it to. The modes are: to the nearest number (and to the even one if 2 are
; equally near), up, down, and to zero.
;
; In:    Z     0 = the last bit of the digits is 1
;        D7.W  bits below the digits: bit 15 is the first
;        D1:D2  a 1 in the last position of the format
;        D4:D5, A4  the number
;        D6    bit 7 = sign
;        A0.L  address of the environment
; Out:   D4:D5, A4  the result
;        D6    the Inexact flag. Underflow becomes 0 if the number is accurate
;        (A0)  bit FBLSTRND of the low byte = 1 if it increased the digits
; Uses:  D0, D4-D6, A4
; Name:  Apple, FPCtrl.a:1084
; Apple: Toolbox/SANE/FPCtrl.a:1084-1149
;---------------------------------------------------------------------------------------------------
ROUND:
        SNE       D0                            ; D0 = the last bit is 1
        TST.W     D7
        BNE.S     ROUND.inexact
        BCLR      #FBUFLOW+8,D6                 ; a denormal number without an error is not an underflow
        RTS
ROUND.inexact:
        BSET      #FBINEXACT+8,D6
        BTST      #FBRNDLO,(A0)
        BEQ.S     ROUND.nearOrDown              ; nearest or down
        BTST      #FBRNDHI,(A0)
        BEQ.S     ROUND.up                      ; up
        RTS                                     ; to zero: only remove the bits
ROUND.up:
        TST.B     D6
        BPL.S     ROUND.increase                ; positive: increase
        RTS
ROUND.nearOrDown:
        BTST      #FBRNDHI,(A0)
        BNE.S     ROUND.down                    ; down
        CMPI.W    #-$8000,D7                    ; compare the bits with 1/2
        BCC.S     ROUND.half
        RTS                                     ; less
ROUND.half:
        BHI.S     ROUND.increase                ; more
        TST.B     D0
        BNE.S     ROUND.increase                ; equal, and the last bit is 1: go to the even number
        RTS
ROUND.down:
        TST.B     D6
        BMI.S     ROUND.increase                ; negative: increase
        RTS
ROUND.increase:
        BSET      #FBLSTRND,fpEnvLow(A0)
        ADD.L     D2,D5
        ADDX.L    D1,D4
        BCC.S     ROUND.7                       ; no carry
        ROXR.L    #1,D4                         ; all bits were 1: only the first bit stays 1, and the exponent increases
        ADDQ.L    #1,A4
ROUND.7:
        RTS

;---------------------------------------------------------------------------------------------------
; OFLOW                                                                                     $01C59C
;
; Looks if the exponent is too large for the format. If it is, the routine sets Overflow and Inexact
; and makes infinity. In some modes the result is the largest number of the format, not infinity.
; Then the caller must make it, because it is different for each format.
;
; In:    A3.L  largest exponent of the format
;        A4.L  exponent
;        D6    bit 7 = sign
;        A0.L  address of the environment
; Out:   Z     1 = the number is ready, 0 = the caller must make the largest number
;        D4:D5, A4  infinity after an overflow
;        D6    the flags Overflow and Inexact
; Uses:  D0, D1, D4-D6, A4
; Name:  Apple, FPCtrl.a:1158
; Apple: Toolbox/SANE/FPCtrl.a:1158-1213
;---------------------------------------------------------------------------------------------------
OFLOW:
        CMPA.L    A4,A3
        BLT.S     OFLOW.overflow
        CLR.W     D0                            ; sets Z
        RTS
OFLOW.overflow:
        BSET      #FBOFLOW+8,D6
        BSET      #FBINEXACT+8,D6
        MOVEA.W   #fpMaxExp,A4
        MOVEQ     #0,D4
        MOVE.L    D4,D5
        MOVE.B    (A0),D1
        ANDI.B    #RNDMSK,D1
        BNE.S     OFLOW.directed                ; not the mode "nearest"
        RTS                                     ; nearest: infinity
OFLOW.directed:
        CMPI.B    #RND0,D1
        BNE.S     OFLOW.upOrDown
        TST.B     D1                            ; to zero: the largest number. D1 is not 0, thus Z = 0
        RTS
OFLOW.upOrDown:
        TST.B     D6
        BMI.S     OFLOW.negative
        CMPI.B    #RNDUP,D1                     ; a positive number is infinity only in the mode "up"
        RTS
OFLOW.negative:
        CMPI.B    #RNDDN,D1                     ; a negative number only in the mode "down"
        RTS
SCOERCE:
        ; COERCE for single: 24 bits, all in the high 3 bytes of D4. See FPCtrl.a:1221-1252.
        MOVEA.W   #$3F81,A3                     ; the smallest exponent of the single format
        BSR.W     UFLOW
        TST.L     D5                            ; D5 is below the last position: keep only if it is 0
        SNE       D0
        OR.B      D0,D7
        ADD.B     D4,D4                         ; bit 7 of D4 is the first bit below the last position
        ; This puts the bit into bit 15 of D7, but bit 0 of D7 goes out and the code does not keep
        ; it. DCOERCE does. If bit 0 is the only one that is 1, the result can be incorrect. With
        ; the precision single and the nearest mode, 1 + (2^-24 + 2^-79) gives 1. The correct result
        ; is 1 + 2^-23. The code can also fail to set Inexact.
        ROXR.W    #1,D7                         ; first bit to bit 15
        OR.B      D4,D7                         ; the other 7 bits
        MOVEQ     #0,D5
        CLR.B     D4
        MOVE.L    #$100,D1                      ; D1:D2 = 1 in the last position
        MOVEQ     #0,D2
        BTST      #8,D4                         ; the last bit, for ROUND
        BSR.W     ROUND
        MOVEA.W   #$407E,A3                     ; the largest exponent of the single format
        BSR.S     OFLOW
        BEQ.S     OFLOW.sglDone                 ; no overflow, or infinity is correct
        MOVEA.L   A3,A4                         ; the largest number: 24 bits are 1
        MOVEQ     #-1,D4
        CLR.B     D4
OFLOW.sglDone:
        RTS
DCOERCE:
        ; COERCE for double: 53 bits. The low 11 bits of D5 are below the last position. See
        ; FPCtrl.a:1255-1286.
        MOVEA.W   #$3C01,A3                     ; the smallest exponent of the double format
        BSR.W     UFLOW
        MOVE.W    #$7FF,D0
        AND.W     D5,D0                         ; D0 = the 11 bits
        ANDI.W    #$F800,D5
        LSL.W     #5,D0                         ; to bits 5-15
        LSR.W     #1,D7                         ; add the old bits of D7. Only bit 15 must be accurate
        BCC.S     OFLOW.join
        BSET      #0,D7                         ; keep a lost 1
OFLOW.join:
        OR.W      D0,D7
        MOVEQ     #0,D1                         ; D1:D2 = 1 in the last position
        MOVE.L    #$800,D2
        BTST      #$B,D5                        ; the last bit, for ROUND
        BSR.W     ROUND
        MOVEA.W   #$43FE,A3                     ; the largest exponent of the double format
        BSR.W     OFLOW
        BEQ.S     OFLOW.dblDone                 ; no overflow, or infinity is correct
        MOVEA.L   A3,A4                         ; the largest number: 53 bits are 1
        MOVEQ     #-1,D4
        MOVE.L    #-$800,D5
OFLOW.dblDone:
        RTS

;---------------------------------------------------------------------------------------------------
; FPPack                                                                                    $01C654
;
; Writes the result in one of the 6 formats to the address of the destination. COERCE or the code
; for NaNs has removed all bits that the format does not have.
;
; In:    D0.W  format in bits 1-3, as for FPUnpack
;        D4:D5, A4  digits and exponent. An integer is in D5, comp in D4:D5
;        D6    bit 7 = sign, and the flag Underflow
;        A6    frame of the package
; Out:   the number in memory
; Uses:  D0, D3-D6, A3
; Name:  ours. Apple's name is PACK, FPCtrl.a:1307
; Apple: Toolbox/SANE/FPCtrl.a:1307-1463
;---------------------------------------------------------------------------------------------------
FPPack:
        ANDI.W    #$E,D0
        MOVE.W    PACKCASE(PC,D0.W),D0
        MOVEA.L   LKADR1(A6),A3
        MOVE.W    A4,D3
        ; The code for single and double uses the result of this CMPI: MOVE.W (PC) comes before it,
        ; and JMP does not change the CCR.
        CMPI.W    #fpMaxExp,D3                  ; infinity or NaN?
        JMP       FPPack(PC,D0.W)
PACKCASE:
        DC.W      PACKEXT-FPPack                ; 0: extended
        DC.W      PACKDBL-FPPack                ; 1: double
        DC.W      PACKSGL-FPPack                ; 2: single
        DC.W      0                             ; 3: not a format. The jump goes to FPPack again with D0 = 0: extended
        DC.W      PACKI16-FPPack                ; 4: 16-bit integer
        DC.W      PACKI32-FPPack                ; 5: 32-bit integer
        DC.W      PACKC64-FPPack                ; 6: comp
PACKI16:
        MOVE.W    D5,(A3)
        RTS
PACKI32:
        MOVE.L    D5,(A3)
        RTS
PACKC64:
        MOVE.L    D4,(A3)+
        MOVE.L    D5,(A3)
        RTS
PACKEXT:
        ; Extended. With the precision single or double, a denormal number of that format is a usual
        ; extended number. Move its first 1 to bit 63. The code does this only if Underflow is set.
        ; ROUND clears Underflow for an accurate denormal number. Such a number goes to memory with
        ; bit 63 = 0 and an exponent that is not 0. Its value is correct, but FOCLASS tells that it
        ; is denormal.
        BTST      #FBUFLOW+8,D6
        BEQ.S     FPPack.extSign                ; no underflow
        TST.W     D3
        BEQ.S     FPPack.extSign                ; a denormal extended number has the exponent 0: correct
        TST.L     D4
        BNE.S     FPPack.extTest
        TST.L     D5
        BNE.S     FPPack.extShift
        MOVEQ     #0,D3                         ; zero
        BRA.S     FPPack.extSign
FPPack.extShift:
        SUBQ.W    #1,D3
        ADD.L     D5,D5
        ADDX.L    D4,D4
FPPack.extTest:
        BPL.S     FPPack.extShift               ; no 1 in bit 63
FPPack.extSign:
        TST.B     D6
        BPL.S     FPPack.extStore
        ADDI.W    #-$8000,D3                    ; the sign bit
FPPack.extStore:
        MOVE.W    D3,(A3)+
        MOVE.L    D4,(A3)+
        MOVE.L    D5,(A3)
        RTS
PACKSGL:
        ; Single. The first 1 is not in the format, and the sign and the exponent go in front of the
        ; 23 bits. Infinity, NaN and denormal numbers have a 0 in bit 63. For them the exponent
        ; becomes 1 less. Thus the start values here are 1 more than the correct exponents $FF and
        ; 0.
        BNE.S     FPPack.sglNumber              ; not infinity or NaN
        MOVE.W    #$4080,D3                     ; $100 after the subtraction below
        BRA.S     FPPack.sglBias
FPPack.sglNumber:
        TST.W     D3
        BNE.S     FPPack.sglBias                ; not zero
        MOVE.W    #$3F81,D3                     ; 1 after the subtraction below
FPPack.sglBias:
        SUBI.W    #$3F80,D3                     ; change the bias from $3FFF to $7F
        ADD.L     D4,D4                         ; remove the first 1
        BCS.S     FPPack.sglJoin                ; it was a 1
        SUBQ.W    #1,D3
FPPack.sglJoin:
        OR.W      D3,D4                         ; the exponent goes to the low byte, which is empty
        ROR.L     #8,D4                         ; and then to the top
        ADD.B     D6,D6                         ; X = sign
        ROXR.L    #1,D4                         ; the sign comes in from the left. The last bit goes out, it is 0
        MOVE.L    D4,(A3)
        RTS
PACKDBL:
        ; Double: the same method, but the 52 bits go 11 positions to the right across the 2 longs.
        BNE.S     FPPack.dblNumber              ; not infinity or NaN
        MOVE.W    #$4400,D3                     ; $800 after the subtraction below
        BRA.S     FPPack.dblBias
FPPack.dblNumber:
        TST.W     D3
        BNE.S     FPPack.dblBias                ; not zero
        MOVE.W    #$3C01,D3                     ; 1 after the subtraction below
FPPack.dblBias:
        SUBI.W    #$3C00,D3                     ; change the bias from $3FFF to $3FF
        TST.L     D4
        BMI.S     FPPack.dblJoin                ; bit 63 is 1
        SUBQ.W    #1,D3
FPPack.dblJoin:
        MOVE.L    #$7FF,D0                      ; 11 bits go from D4 to D5
        AND.L     D4,D0
        OR.L      D0,D5
        ROR.L     #8,D5                         ; D5 is complete
        ROR.L     #3,D5
        ANDI.W    #$F800,D4
        ADD.L     D4,D4                         ; remove the first 1
        OR.W      D3,D4                         ; the exponent
        ROR.L     #8,D4
        ROR.L     #3,D4
        ADD.B     D6,D6                         ; X = sign
        ROXR.L    #1,D4
        MOVE.L    D4,(A3)+
        MOVE.L    D5,(A3)
        RTS
SUBTOP:
        ; Subtraction, destination - source: change the sign of the source and the bit that shows
        ; different signs, then add. For the operations, see also the register list at $01C20E:
        ; source D4:D5, A4, bit 7 of D6, and destination A1:A2, A3, bit 6. See FPOps.a:41-190.
        EORI.B    #$A0,D6
ADDTOP:
        MOVE.W    FPPack.addCases(PC,D3.W),D3   ; D3 selects the combination
        JMP       ADDTOP(PC,D3.W)
FPPack.addCases:                                ; destination + source
        DC.W      ADDNUM-ADDTOP                 ; number + number
        DC.W      ADDS0-ADDTOP                  ; number + 0
        DC.W      RSRC-ADDTOP                   ; number + infinity
        DC.W      ADDD0-ADDTOP                  ; 0 + number
        DC.W      ADD00-ADDTOP                  ; 0 + 0
        DC.W      RSRC-ADDTOP                   ; 0 + infinity
        DC.W      RDSTSGN-ADDTOP                ; infinity + number
        DC.W      RDSTSGN-ADDTOP                ; infinity + 0
        DC.W      ADDINF-ADDTOP                 ; infinity + infinity
ADDNUM:
        ; The operands are numbers. The number with the larger exponent goes to D3:A2, and the other
        ; one to D4:D5 for the shift to the right. The first instructions are for a larger source.
        MOVE.L    D4,D3
        MOVE.L    A1,D4                         ; D4:D5 = destination, D3:A2 = source
        EXG       D5,A2
        MOVE.W    A4,D0
        SUB.W     A3,D0                         ; D0 = difference of the exponents
        BEQ.S     FPPack.aligned                ; equal: no shift
        ; The difference can be 32829, more than a signed word can hold. BGT gives the correct answer,
        ; because it also reads the V flag. RTSHIFT uses the count as a number without a sign.
        BGT.S     FPPack.align                  ; the source is larger
        EXG       D5,A2                         ; the destination is larger: interchange them
        EXG       D4,D3
        NEG.W     D0
        MOVEA.L   A3,A4                         ; the larger exponent
        ADD.B     D6,D6                         ; the sign of the destination goes to bit 7
        ASR.B     #1,D6                         ; bit 5 (different signs) goes back, and bit 7 does not change
FPPack.align:
        BSR.W     RTSHIFT
FPPack.aligned:
        BTST      #5,D6                         ; different signs?
        BNE.S     FPPack.subtract
        ; Equal signs: add.
        ADD.L     A2,D5
        ADDX.L    D3,D4
        BCC.S     FPPack.sum                    ; no carry
        ROXR.L    #1,D4                         ; the carry becomes bit 63
        ROXR.L    #1,D5
        ROXR.W    #1,D7
        ADDQ.L    #1,A4
FPPack.sum:
        BRA.W     COERCE
        ; Different signs: subtract the larger number from the smaller one. The result is usually
        ; negative, then the code makes it positive.
FPPack.subtract:
        NOT.B     D6                            ; the sign of the smaller number
        SUB.L     A2,D5
        SUBX.L    D3,D4
        BEQ.S     FPPack.zeroSum                ; the result is zero
        BCC.S     FPPack.difference             ; the exponents were equal, and D4:D5 was larger
        NEG.W     D7                            ; change the sign of D4:D5 and the bits below
        NEGX.L    D5
        NEGX.L    D4
        NOT.B     D6                            ; the sign of the larger number
FPPack.difference:
        BRA.W     NORMCOERCE
ADD00:
        ; 0 + 0, and a difference of 0. If the signs are equal, the result has this sign. If not, it
        ; is +0, but -0 in the mode "down". A result of 0 does not go to COERCE.
        BTST      #5,D6                         ; different signs?
        BEQ.S     FPPack.zeroDone               ; no: the source is the result
FPPack.zeroSum:
        SUBA.L    A4,A4                         ; exponent 0
        CLR.B     D6                            ; +0
        BTST      #FBRNDHI,(A0)
        BEQ.S     FPPack.zeroDone               ; nearest or up
        BTST      #FBRNDLO,(A0)
        BNE.S     FPPack.zeroDone               ; to zero
        NOT.B     D6                            ; down: -0
FPPack.zeroDone:
        RTS
ADDS0:
        ; One operand is 0: the result is the other one. It goes through COERCE, because the
        ; precision can be less than that of the operand.
        MOVE.L    A2,D5                         ; the destination to the result registers
        MOVE.L    A1,D4
        MOVEA.L   A3,A4
        ADD.B     D6,D6
ADDD0:
        BRA.W     COERCE
ADDINF:
        BTST      #5,D6                         ; different signs?
        BNE.S     FPPack.infMinusInf
        RTS                                     ; infinity with the same sign
FPPack.infMinusInf:
        MOVEQ     #NANADD,D0                    ; infinity - infinity has no value
        BRA.W     INVALIDOP
MULTOP:
        ; Multiplication, destination * source. See FPOps.a:209-308.
        ROL.B     #2,D6                         ; bit 5 to bit 7: the sign of the product
        MOVEQ     #NANMUL,D0                    ; code for INVALIDOP
        MOVE.W    FPPack.mulCases(PC,D3.W),D3
        JMP       MULTOP(PC,D3.W)
FPPack.mulCases:                                ; destination * source
        DC.W      MULNUM-MULTOP                 ; number * number
        DC.W      RSRC-MULTOP                   ; number * 0
        DC.W      RSRC-MULTOP                   ; number * infinity
        DC.W      RDST-MULTOP                   ; 0 * number
        DC.W      RSRC-MULTOP                   ; 0 * 0
        DC.W      INVALIDOP-MULTOP              ; 0 * infinity
        DC.W      RDST-MULTOP                   ; infinity * number
        DC.W      INVALIDOP-MULTOP              ; infinity * 0
        DC.W      RSRC-MULTOP                   ; infinity * infinity
MULNUM:
        ; The product of 2 numbers of 64 bits has 128 bits. The code adds 4 products of 32 * 32
        ; bits, from the right to the left. If the low long of the source is 0, it makes only 2
        ; products. If that of the destination is also 0, it makes only 1. Numbers from the single
        ; format have such a low long.
        ADDA.L    A3,A4                         ; add the exponents
        SUBA.W    #fpBias-1,A4                  ; remove one bias. The 1 is for the position of the point
        MOVEM.L   D5-D6/A0,-(SP)                ; MULU32 uses D6 and A0. D5 is on top: the low long of the source
        MOVEA.L   D4,A3                         ; A3 = high long of the source
        MOVEQ     #0,D4                         ; the sum is in D4:D5, with its carry in A0
        MOVE.L    D4,D5
        MOVEA.L   D4,A0
        MOVE.L    (SP),D1
        BNE.S     FPPack.lowSource              ; low long of the source is not 0
        MOVE.L    A2,D0
        BEQ.S     FPPack.highLongs              ; the two low longs are 0: only one product
        BRA.S     FPPack.lowDest
FPPack.lowSource:
        MOVE.L    A2,D0
        BSR.S     MULU32                        ; low * low
        TST.L     D5                            ; bits 0-31 of the product: only note if they are not 0
        SNE       D7
        MOVE.L    D4,D5                         ; move the sum 32 positions to the right
        MOVEQ     #0,D4
        MOVE.L    (SP),D1
        MOVE.L    A1,D0
        BSR.S     MULU32                        ; low source * high destination
FPPack.lowDest:
        MOVE.L    A3,D1
        MOVE.L    A2,D0
        BSR.S     MULU32                        ; high source * low destination
        ; Bits 32-63 of the product are complete at this point. The high word goes to D7, the bits
        ; below the result. For the low word, the code only keeps the information that it is not 0.
        TST.W     D5
        SNE       D0
        OR.B      D0,D7
        SWAP      D5
        OR.W      D5,D7
        MOVE.L    D4,D5                         ; move the sum 32 positions to the right, with the carry
        MOVE.L    A0,D4
FPPack.highLongs:
        MOVE.L    A3,D1
        MOVE.L    A1,D0
        BSR.S     MULU32                        ; high * high
        MOVEM.L   (SP)+,D0/D6/A0                ; D0 gets the low long of the source, which is not necessary
        BRA.W     NORMCOERCE

;---------------------------------------------------------------------------------------------------
; MULU32                                                                                    $01C824
;
; Multiplies two 32-bit numbers and adds the product to a 64-bit sum. The 68000 can multiply only
; words. Thus the routine makes 4 products: with D0 = A:B and D1 = X:Y these are B*Y, A*Y, B*X and
; A*X.
;
; In:    D0.L, D1.L  the 2 numbers
;        D4:D5  the sum
;        A0    the carry of the sum
; Out:   D4:D5, A0  the new sum and its carry
; Uses:  D0-D6, A0
; Name:  Apple, FPOps.a:325
; Apple: Toolbox/SANE/FPOps.a:325-376
;---------------------------------------------------------------------------------------------------
MULU32:
        MOVE.W    D1,D2
        MOVE.W    D1,D3
        MULU.W    D0,D2                         ; D2 = B*Y
        MOVE.W    D0,D6
        SWAP      D0
        SWAP      D1
        MULU.W    D1,D6                         ; D6 = B*X
        MULU.W    D0,D3                         ; D3 = A*Y
        MULU.W    D0,D1                         ; D1 = A*X
        SWAP      D2
        MOVEQ     #0,D0
        MOVE.W    D2,D0
        ADD.L     D0,D3                         ; D3 = A*Y + high word of B*Y. This cannot give a carry
        ADD.L     D6,D3                         ; add B*X. X = carry
        MOVE.W    D3,D2
        SWAP      D2                            ; D2 = low long of the product
        CLR.W     D3                            ; CLR does not change X: the carry replaces the low word of D3
        ADDX.W    D3,D3
        SWAP      D3
        ADD.L     D3,D1                         ; D1 = high long of the product
        ADD.L     D2,D5                         ; add to the sum
        ADDX.L    D1,D4
        BCC.S     MULU32.1
        ADDQ.W    #1,A0
MULU32.1:
        RTS
DIVTOP:
        ; Division, destination / source. See FPOps.a:395-522.
        ROL.B     #2,D6                         ; bit 5 to bit 7: the sign of the quotient
        MOVEQ     #NANDIV,D0                    ; code for INVALIDOP
        MOVE.W    MULU32.divCases(PC,D3.W),D3
        JMP       DIVTOP(PC,D3.W)
MULU32.divCases:                                ; destination / source
        DC.W      DIVNUM-DIVTOP                 ; number / number
        DC.W      DIVBY0-DIVTOP                 ; number / 0
        DC.W      DIVBYI-DIVTOP                 ; number / infinity
        DC.W      RDST-DIVTOP                   ; 0 / number
        DC.W      INVALIDOP-DIVTOP              ; 0 / 0
        DC.W      RDST-DIVTOP                   ; 0 / infinity
        DC.W      RDST-DIVTOP                   ; infinity / number
        DC.W      RDST-DIVTOP                   ; infinity / 0
        DC.W      INVALIDOP-DIVTOP              ; infinity / infinity
DIVBY0:
        BSET      #FBDIVZER+8,D6                ; the result is infinity
        MOVEA.W   #fpMaxExp,A4
        MOVEQ     #0,D4
        MOVE.L    D4,D5
        RTS
DIVBYI:
        SUBA.L    A4,A4                         ; the result is 0
        MOVE.L    A4,D4
        MOVE.L    D4,D5
        RTS
DIVNUM:
        ; The operands are numbers. The code calculates 65 bits of the quotient: 64 for the result
        ; and the first one below it. For single, 33 are sufficient. If the digits of the
        ; destination are less than those of the source, the first bit is 0. Then it calculates one
        ; more and makes the exponent 1 less.
        EXG       A3,A4
        SUBA.L    A3,A4                         ; A4 = exponent of destination - exponent of source
        ADDA.W    #fpBias,A4
        MOVEQ     #$41,D0
        TST.L     D6
        BPL.S     MULU32.count                  ; not single
        MOVEQ     #$21,D0
MULU32.count:
        CMP.L     A1,D4
        BNE.S     MULU32.compare
        CMP.L     A2,D5
MULU32.compare:
        BLS.S     MULU32.divide                 ; the source is not larger
        ADDQ.W    #1,D0
        SUBQ.L    #1,A4
MULU32.divide:
        MOVE.L    A1,D1                         ; dividend D1:D2, divisor D3:A2
        MOVE.L    A2,D2
        MOVE.L    D4,D3
        MOVEA.L   D5,A2
        BSR.S     Restore
        ; The first bit of the quotient is always 1, and the loop moved it out of D4:D5. The last
        ; bit is the one below the result. A shift to the right with X = 1 puts all bits in their
        ; positions.
        TST.L     D6
        BPL.S     MULU32.putBack                ; not single
        MOVE.L    D5,D4                         ; single: the quotient is in D5
        MOVEQ     #0,D5
MULU32.putBack:
        MOVE.W    #$10,CCR                      ; X = 1
        ROXR.L    #1,D4
        ROXR.L    #1,D5
        ROXR.W    #1,D7                         ; first bit below the result
        OR.L      D2,D1                         ; is the remainder 0?
        SNE       D7                            ; the low byte shows a remainder that is not 0
        BRA.W     COERCE

;---------------------------------------------------------------------------------------------------
; Restore                                                                                   $01C8CA
;
; Divides two 64-bit numbers, one bit of the quotient for each step. For each step it subtracts the
; divisor if this is possible, then shifts. FODIV, FOREM and the conversion to decimal use it.
;
; In:    D0.W  number of bits to calculate, 1 to 65535
;        D1:D2  dividend
;        D3:A2  divisor
; Out:   D4:D5  the last 64 bits of the quotient
;        D1:D2  remainder. The routine does not shift it after the last step
;        D0.W  0
; Uses:  D0-D2, D4, D5
; Name:  Apple, FPOps.a:533
; Apple: Toolbox/SANE/FPOps.a:533-556
;---------------------------------------------------------------------------------------------------
Restore:
        MOVEQ     #0,D4
        MOVE.L    D4,D5
        BRA.S     Restore.try                   ; no shift before the first step
Restore.next:
        ADD.L     D5,D5
        ADDX.L    D4,D4
        ADD.L     D2,D2                         ; 2 * remainder
        ADDX.L    D1,D1
        BCS.S     Restore.subtract              ; it has 65 bits: larger than the divisor
Restore.try:
        CMP.L     D3,D1
        BNE.S     Restore.less
        CMP.L     A2,D2
Restore.less:
        BCS.S     Restore.count                 ; the divisor is larger: this bit is 0
Restore.subtract:
        ADDQ.B    #1,D5                         ; this bit is 1
        SUB.L     A2,D2
        SUBX.L    D3,D1
Restore.count:
        SUBQ.W    #1,D0
        BNE.S     Restore.next
        RTS
REMTOP:
        ; Remainder, destination REM source (FOREM). The result is destination - N * source, with N
        ; = the integer nearest to the quotient, the even one if 2 are equally near. Thus the result
        ; is between -source/2 and source/2, and it is accurate. The caller gets the low 7 bits of N
        ; with its sign in D0. See FPOps.a:620-740.
        ; The offset 6(SP) is the low word of the saved D0. On the stack above it are only the
        ; return address and the high word of D0.
        CLR.W     6(SP)                         ; N = 0
        ADD.B     D6,D6                         ; bit 7 = sign of the destination, bit 6 = sign of N
        MOVEQ     #NANREM,D0                    ; code for INVALIDOP
        ANDI.L    #$3FFFFFFF,D6                 ; the result is always extended
        MOVE.W    Restore.remCases(PC,D3.W),D3
        JMP       REMTOP(PC,D3.W)
Restore.remCases:                               ; destination REM source
        DC.W      REMNUM-REMTOP                 ; number REM number
        DC.W      INVALIDOP-REMTOP              ; number REM 0
        DC.W      REMDST-REMTOP                 ; number REM infinity
        DC.W      RDST-REMTOP                   ; 0 REM number
        DC.W      INVALIDOP-REMTOP              ; 0 REM 0
        DC.W      RDST-REMTOP                   ; 0 REM infinity
        DC.W      INVALIDOP-REMTOP              ; infinity REM number
        DC.W      INVALIDOP-REMTOP              ; infinity REM 0
        DC.W      INVALIDOP-REMTOP              ; infinity REM infinity
REMNUM:
        ; The integer part of the quotient has (difference of the exponents + 1) bits. The code
        ; calculates all of them and the first bit after the point. This can be more than 32000
        ; steps.
        MOVE.L    A3,D0
        ADDQ.L    #2,D0
        SUB.L     A4,D0                         ; D0 = number of bits
        BGT.S     Restore.remDivide             ; 1 or more
REMDST:
        ; The destination is less than half of the source, or the source is infinity. The result is
        ; the destination.
        MOVE.L    A1,D4
        MOVE.L    A2,D5
        MOVEA.L   A3,A4
        BRA.S     Restore.remDone
Restore.remDivide:
        SUBQ.L    #1,A4                         ; the remainder is for half of the source
        MOVE.L    A1,D1
        MOVE.L    A2,D2
        MOVE.L    D4,D3
        MOVEA.L   D5,A2
        BSR.S     Restore                       ; D1:D2 = remainder, D4:D5 = quotient
        ; The last bit of the quotient is the one after the point. 0: the remainder is less than
        ; half of the source. 1 with a remainder of 0: it is equal to half, and N must be even. 1
        ; with a remainder: it is more than half.
        BTST      #0,D5
        BEQ.S     Restore.storeN                ; less than half: N is correct
        TST.L     D1
        BNE.S     Restore.nextN
        TST.L     D2
        BNE.S     Restore.nextN
        BTST      #1,D5                         ; half: is N even?
        BEQ.S     Restore.complement            ; yes: keep N, the result is half of the source
Restore.nextN:
        BCHG      #7,D6                         ; N is 1 more, and the result has the opposite sign
        ADDQ.W    #2,D5                         ; bit 0 is the bit after the point, thus 2
Restore.complement:
        EXG       D2,A2                         ; D1:D2 = source - remainder
        EXG       D1,D3
        SUB.L     A2,D2
        SUBX.L    D3,D1
Restore.storeN:
        LSR.B     #1,D5                         ; only the integer bits
        BTST      #6,D6                         ; the sign of N
        BEQ.S     Restore.positiveN             ; positive
        NEG.B     D5
Restore.positiveN:
        EXT.W     D5
        MOVE.W    D5,6(SP)                      ; D0 of the caller
        MOVE.L    D1,D4
        MOVE.L    D2,D5
Restore.remDone:
        BRA.W     ZNORMCOERCE
CMPTOP:
        ; Comparison, destination - source (FOCMP and FOCPX). The code for each combination gives
        ; the CCR in D0. It does not go to COERCE, because there is no result number. See
        ; FPOps.a:770-877.
        MOVE.W    CMPCASE(PC,D3.W),D3
        JSR       CMPTOP(PC,D3.W)

;---------------------------------------------------------------------------------------------------
; CMPFIN                                                                                    $01C974
;
; The last step of FOCMP and FOCPX. The code for NaNs also comes here. If an operand is a NaN, FOCPX
; sets Invalid, and FOCMP does not.
;
; In:    D0.W  CCR for the caller
;        D6    bit 17 = 1 for FOCPX
; Out:   D7    high word = CCR
;        D6    the flag Invalid
; Uses:  D6, D7
; Name:  Apple, FPOps.a:783
; Apple: Toolbox/SANE/FPOps.a:783-792
;---------------------------------------------------------------------------------------------------
CMPFIN:
        CMPI.W    #fpUnordered,D0
        BNE.S     CMPFIN.setCCR
        BTST      #fpCmpxBit,D6
        BEQ.S     CMPFIN.setCCR
        BSET      #FBINVALID+8,D6
CMPFIN.setCCR:
        MOVE.W    D0,D7
        SWAP      D7
        RTS
CMPCASE:
        DC.W      CMPNUM-CMPTOP                 ; number - number
        DC.W      CMPS0-CMPTOP                  ; number - 0
        DC.W      CMPD0-CMPTOP                  ; number - infinity
        DC.W      CMPD0-CMPTOP                  ; 0 - number
        DC.W      CMP0-CMPTOP                   ; 0 - 0
        DC.W      CMPD0-CMPTOP                  ; 0 - infinity
        DC.W      CMPS0-CMPTOP                  ; infinity - number
        DC.W      CMPS0-CMPTOP                  ; infinity - 0
        DC.W      CMPINF-CMPTOP                 ; infinity - infinity

;---------------------------------------------------------------------------------------------------
; CMPS0                                                                                     $01C99C
;
; Compares a destination that is far from zero with a source that has no effect: x - 0, or infinity
; - x. Only the sign of the destination is important. The result of x - 0 is the same as that of 0 -
; (-x). Thus the routine inverts the sign and continues into CMPD0.
;
; In:    D6    bit 6 = sign of the destination
; Out:   D0.W  CCR
; Uses:  D0, D6
; Name:  Apple, FPOps.a:818
; Apple: Toolbox/SANE/FPOps.a:818-820
;---------------------------------------------------------------------------------------------------
CMPS0:
        ADD.B     D6,D6                         ; sign of the destination to bit 7
        NOT.B     D6

;---------------------------------------------------------------------------------------------------
; CMPD0                                                                                     $01C9A0
;
; Compares a destination that has no effect with the source: 0 - x, or x - infinity. Only the sign
; of the source is important.
;
; In:    D6    bit 7 = sign of the source
; Out:   D0.W  CCR
; Uses:  D0
; Name:  Apple, FPOps.a:825
; Apple: Toolbox/SANE/FPOps.a:825-831
;---------------------------------------------------------------------------------------------------
CMPD0:
        MOVEQ     #fpGreater,D0
        TST.B     D6
        BMI.S     CMPD0.1                       ; the source is negative: the destination is more
        MOVEQ     #fpLess,D0
CMPD0.1:
        RTS

;---------------------------------------------------------------------------------------------------
; CMPINF                                                                                    $01C9AA
;
; Compares two infinities. If the signs are equal, the infinities are equal.
;
; In:    D6    bit 7 = sign of the source, bit 5 = the signs are different
; Out:   D0.W  CCR
; Uses:  D0
; Name:  Apple, FPOps.a:836
; Apple: Toolbox/SANE/FPOps.a:836-838
;---------------------------------------------------------------------------------------------------
CMPINF:
        BTST      #5,D6
        BNE.S     CMPD0                         ; different signs: the sign of the source is sufficient

;---------------------------------------------------------------------------------------------------
; CMP0                                                                                      $01C9B0
;
; Gives the CCR for equal operands. +0 and -0 are also equal.
;
; In:    none
; Out:   D0.W  CCR
; Uses:  D0
; Name:  Apple, FPOps.a:839
; Apple: Toolbox/SANE/FPOps.a:839-841
;---------------------------------------------------------------------------------------------------
CMP0:
        MOVEQ     #fpEqual,D0
        RTS

;---------------------------------------------------------------------------------------------------
; CMPNUM                                                                                    $01C9B4
;
; Compares two numbers that are not 0. All numbers have their first 1 in bit 63, thus the routine
; compares the exponents first, and then the digits.
;
; In:    D4:D5, A4, bit 7 of D6  source
;        A1:A2, A3  destination
;        D6    bit 5 = the signs are different
; Out:   D0.W  CCR
; Uses:  D0, D6
; Name:  Apple, FPOps.a:849
; Apple: Toolbox/SANE/FPOps.a:849-877
;---------------------------------------------------------------------------------------------------
CMPNUM:
        BTST      #5,D6
        BNE.S     CMPD0                         ; different signs: the sign of the source is sufficient
        CMPA.L    A4,A3
        BGT.S     CMPNUM.destLarger             ; the destination is farther from 0
        BLT.S     CMPNUM.sourceLarger           ; the source is farther from 0
        CMPA.L    D4,A1
        BHI.S     CMPNUM.destLarger
        BCS.S     CMPNUM.sourceLarger
        CMPA.L    D5,A2
        BEQ.S     CMP0
        BCS.S     CMPNUM.sourceLarger
CMPNUM.destLarger:
        NOT.B     D6
CMPNUM.sourceLarger:
        MOVEQ     #fpLess,D0
        TST.B     D6
        BPL.S     CMPNUM.3                      ; positive numbers: less. Negative: more
        MOVEQ     #fpGreater,D0
CMPNUM.3:
        RTS
CVT2E:
        ; Conversion to extended (FOZ2X). FPUnpack did the work. A number goes through COERCE for
        ; the precision of the environment. Zero and infinity do not change. See FPOps.a:903-906.
        TST.W     D3
        BEQ.W     COERCE
        RTS

;---------------------------------------------------------------------------------------------------
; RINT                                                                                      $01C9E0
;
; Makes an integer from a number, in the same format, in the mode that the environment sets (FORTI).
; It shifts the digits until the last position of the precision has the value 1. Then COERCE removes
; the fraction as it does for all results.
;
; In:    D3.W  0 = a number
;        D4:D5, A4, D6  the operand
;        A0.L  address of the environment
; Out:   D4:D5, A4  the result
;        D6    Inexact, if there was a fraction
; Uses:  D0-D2, D4-D7, A2-A4
; Name:  Apple, FPOps.a:912
; Apple: Toolbox/SANE/FPOps.a:912-919
;---------------------------------------------------------------------------------------------------
RINT:
        TST.W     D3
        BEQ.S     RINT.number
        RTS                                     ; zero and infinity stay as they are
RINT.number:
        BSR.S     IPALIGN
        MOVEA.W   (A0),A2                       ; TINT keeps the environment here
        BRA.S     COMINT

;---------------------------------------------------------------------------------------------------
; TINT                                                                                      $01C9EC
;
; Makes an integer from a number and only removes the fraction (FOTTI). It sets the mode "to zero"
; for a short time and uses the code of RINT.
;
; In:    as for RINT
; Out:   as for RINT
; Uses:  D0-D2, D4-D7, A2-A4
; Name:  Apple, FPOps.a:925
; Apple: Toolbox/SANE/FPOps.a:925-962
;---------------------------------------------------------------------------------------------------
TINT:
        TST.W     D3
        BEQ.S     TINT.number
        RTS                                     ; zero and infinity stay as they are
TINT.number:
        BSR.S     IPALIGN
        MOVEA.W   (A0),A2                       ; keep the environment
        BSET      #FBRNDHI,(A0)                 ; the 2 bits = 1: to zero
        BSET      #FBRNDLO,(A0)
COMINT:
        ; The last step of RINT and TINT. The initial environment word goes back with all its bits.
        ; Thus the code also removes the bit FBLSTRND that ROUND set. These 2 operations do not show
        ; an increase of the result.
        BSR.W     COERCE
        MOVE.W    A2,(A0)
        TST.L     D4                            ; the first 1 is in bit 63
        BMI.S     TINT.done
        BNE.S     TINT.shift
        TST.L     D5
        BNE.S     TINT.shift
        SUBA.L    A4,A4                         ; the result is 0
        BRA.S     TINT.done
TINT.shift:
        SUBQ.L    #1,A4                         ; move the first 1 to bit 63
        ADD.L     D5,D5
        ADDX.L    D4,D4
        BPL.S     TINT.shift
TINT.done:
        RTS

;---------------------------------------------------------------------------------------------------
; IPALIGN                                                                                   $01CA1C
;
; Shifts a number to the right until the last position of its precision has the value 1: 24, 53 or
; 64 bits. All bits of the fraction are then below that position. A number that is too large for
; this is an integer, and the routine does not change it.
;
; In:    D4:D5, D7.W, A4  the number
;        D6    bits 31 and 30 = the precision
; Out:   D4:D5, D7.W, A4  the number after the shift
;        CCR   GT = the routine shifted it, LE = it is too large
; Uses:  D0, D1, D4, D5, D7, A4
; Name:  Apple, FPOps.a:969
; Apple: Toolbox/SANE/FPOps.a:969-979
;---------------------------------------------------------------------------------------------------
IPALIGN:
        TST.L     D6
        BMI.S     IPALIGN.single
        BTST      #fpDoubleBit,D6
        BEQ.S     IALIGN                        ; extended
        MOVEQ     #$34,D0                       ; double: 53 bits, the first one has the value 2^52
        BRA.W     FINALIGN
IPALIGN.single:
        MOVEQ     #$17,D0                       ; single: 24 bits
        BRA.W     FINALIGN

;---------------------------------------------------------------------------------------------------
; IALIGN                                                                                    $01CA32
;
; The same as IPALIGN, but always for 64 bits. The conversion to an integer uses it: the integer is
; then in D4:D5.
;
; In:    D4:D5, D7.W, A4  the number
; Out:   as for IPALIGN
; Uses:  D0, D1, D4, D5, D7, A4
; Name:  Apple, FPOps.a:980
; Apple: Toolbox/SANE/FPOps.a:980-992
;---------------------------------------------------------------------------------------------------
IALIGN:
        MOVEQ     #$3F,D0
FINALIGN:
        ADDI.W    #fpBias,D0
        MOVE.W    D0,D1
        SUB.L     A4,D0                         ; D0 = number of positions
        BGT.S     IALIGN.shift
        RTS                                     ; the number is too large, or it has the correct position
IALIGN.shift:
        MOVEA.W   D1,A4                         ; the new exponent
        BSR.W     RTSHIFT
        MOVE.W    #0,CCR                        ; GT, because the caller looks at the CCR
        RTS

;---------------------------------------------------------------------------------------------------
; CVTE2                                                                                     $01CA4C
;
; Conversion from extended to a different format (FOX2Z). Single and double need only COERCE. For an
; integer, the code here uses the mode of the environment, and then compares the result with the
; range of the format. If it is not in the range, the result is the most negative integer, with
; Invalid and without Inexact.
;
; In:    D3.W  class of the source
;        D4:D5, A4, D6  the source
;        A0.L  address of the environment
; Out:   D5, or D4:D5 for comp  the integer
;        D4:D5, A4  the result for single and double
;        D6    flags
; Uses:  D0-D2, D4-D7, A3, A4
; Name:  Apple, FPOps.a:999
; Apple: Toolbox/SANE/FPOps.a:999-1075
;---------------------------------------------------------------------------------------------------
CVTE2:
        BTST      #fpDstIntBit,D6
        BEQ.S     CVT2E                         ; single, double or extended
        CMPI.W    #fpZeroArg,D3
        BNE.S     CVTE2.notZero
        RTS
CVTE2.notZero:
        CMPI.W    #fpInfArg,D3
        BNE.S     CVTE2.finite
        MOVEQ     #-1,D4                        ; infinity is too large for each format
        BRA.S     CVTE2.range
CVTE2.finite:
        BSR.S     IALIGN
        BLE.S     CVTE2.range                   ; 2^63 or more: too large for each format
        MOVEQ     #0,D1                         ; D1:D2 = 1 in the last position
        MOVEQ     #1,D2
        BTST      #0,D5                         ; the last bit, for ROUND
        BSR.W     ROUND
        ; D1 = the size of the most negative integer: $80000000, or $8000 for 16 bits.
CVTE2.range:
        MOVEQ     #1,D1
        ROR.L     #1,D1
        BTST      #fpDstLongBit,D6
        BNE.S     CVTE2.smallInt                ; 32-bit integer
        BTST      #fpDstCompBit,D6
        BNE.S     CVTE2.comp
        SWAP      D1
CVTE2.smallInt:
        TST.L     D4
        BNE.S     CVTE2.tooLarge                ; too large
        CMP.L     D1,D5
        BHI.S     CVTE2.tooLarge
        BCS.S     CVTE2.inRange                 ; in the range
        TST.B     D6                            ; equal to D1: permitted only for a negative number
        BPL.S     CVTE2.tooLarge
CVTE2.inRange:
        TST.B     D6
        BPL.S     CVTE2.intDone
        NEG.L     D5                            ; negative
        NEGX.L    D4
CVTE2.intDone:
        RTS
CVTE2.tooLarge:
        MOVE.L    D1,D5
CVTE2.invalid:
        BSET      #FBINVALID+8,D6
        BCLR      #FBINEXACT+8,D6
        RTS
CVTE2.comp:
        TST.L     D4
        BPL.S     CVTE2.inRange                 ; less than 2^63
        MOVEQ     #0,D5                         ; the NaN of the comp format
        MOVE.L    D1,D4
        BRA.S     CVTE2.invalid
SQRTTOP:
        ; Square root (FOSQRT). See FPOps.a:1097-1264. The method finds one bit of the root in each
        ; step. For each step, add the next 2 bits of the number to the remainder and try to
        ; subtract (root so far, then the bits 01). If this is possible, the next bit of the root is
        ; 1.
        CMPI.W    #fpZeroArg,D3
        BNE.S     CVTE2.rootNotZero
        RTS                                     ; the root of +0 is +0, and of -0 is -0
CVTE2.rootNotZero:
        MOVEQ     #NANSQRT,D0                   ; code for INVALIDOP
        TST.B     D6
        BMI.W     INVALIDOP                     ; a negative number has no root
        CMPI.W    #fpInfArg,D3
        BNE.S     CVTE2.rootFinite
        RTS                                     ; the root of infinity
        ; Divide the exponent by 2. The bias is odd, thus the bit that goes out is 1 if the exponent
        ; without the bias is even. If it is odd, shift the digits one more position. MOVE from SR
        ; keeps the carry. The 68010 and the processors after it let this instruction only in
        ; supervisor mode. In user mode it causes an exception.
CVTE2.rootFinite:
        MOVE.W    A4,D0
        ASR.W     #1,D0
        MOVE.W    SR,D1                         ; C = 1: even exponent
        BCC.S     CVTE2.halfBias                ; odd exponent
        ADDQ.W    #1,D0
CVTE2.halfBias:
        ADDI.W    #$1FFF,D0                     ; make the bias correct again
        MOVEA.W   D0,A4
        MOVEA.L   D6,A1                         ; A1 and A2 keep D6 and D7
        MOVEA.L   D7,A2
        MOVE.L    D5,D7                         ; D6:D7 = the digits
        MOVE.L    D4,D6
        MOVEQ     #0,D3
        MOVE.L    D3,D2
        ; D1:D2:D3 is the remainder, D0:D4:D5 the root. The first bit of the root is always 1. Thus
        ; the code does the first step here: the root is 3, which is the bit 1 and one more 1 at the
        ; end. Each step starts and ends with this 1 at the end.
        ADD.L     D7,D7
        ADDX.L    D6,D6
        ADDX.W    D3,D3
        MOVE.W    D1,CCR                        ; the carry from above
        BCS.S     CVTE2.startRoot
        ADD.L     D7,D7                         ; odd exponent: one more shift
        ADDX.L    D6,D6
        ADDX.W    D3,D3
CVTE2.startRoot:
        MOVE.L    D2,D0
        MOVE.L    D2,D4
        MOVEQ     #3,D5
        SUBQ.W    #1,D3                         ; the first subtraction
        MOVEQ     #$41,D1
        MOVEA.W   D1,A3                         ; A3 = counter, 65 steps
        MOVEQ     #0,D1
CVTE2.rootStep:
        ADD.L     D7,D7                         ; the next 2 bits come into the remainder
        ADDX.L    D6,D6
        ADDX.L    D3,D3
        ADDX.L    D2,D2
        ADDX.W    D1,D1
        ADD.L     D7,D7
        ADDX.L    D6,D6
        ADDX.L    D3,D3
        ADDX.L    D2,D2
        ADDX.W    D1,D1
        ADD.L     D5,D5                         ; root * 2
        ADDX.L    D4,D4
        ADDX.W    D0,D0
        SUBQ.W    #1,D5                         ; ...10 becomes ...01
        SUB.L     D5,D3                         ; subtract the root
        SUBX.L    D4,D2
        SUBX.W    D0,D1
        BCC.S     CVTE2.oneBit                  ; this is possible
        ADD.L     D5,D3                         ; not possible: add it again. The bit is 0
        ADDX.L    D4,D2
        ADDX.W    D0,D1
        BRA.S     CVTE2.rootCount
CVTE2.oneBit:
        ADDQ.W    #2,D5                         ; ...01 becomes ...11: the bit is 1
CVTE2.rootCount:
        EXG       D0,A3                         ; there is no free data register for the counter
        SUBQ.W    #1,D0
        EXG       D0,A3
        BNE.S     CVTE2.rootStep                ; EXG does not change the CCR
        MOVE.L    A1,D6
        MOVE.L    A2,D7
        OR.L      D2,D1                         ; is the remainder 0?
        OR.L      D3,D1
        BNE.S     CVTE2.rootShift
        SUBQ.W    #1,D5                         ; yes, the root is accurate: remove the 1 at the end
CVTE2.rootShift:
        MOVEQ     #3,D1                         ; 66 bits and the 1 at the end: shift 3 positions
CVTE2.rootShift3:
        LSR.W     #1,D0                         ; the bits below the result go to D7
        ROXR.L    #1,D4
        ROXR.L    #1,D5
        ROXR.W    #1,D7
        SUBQ.W    #1,D1
        BNE.S     CVTE2.rootShift3
        BRA.W     COERCE
LOGBTOP:
        ; Exponent of a number as a number (FOLOGB): 3 for 8, 9 or 15.5. The result has no relation
        ; to the sign of the operand. See FPOps.a:1282-1324.
        CLR.B     D6
        CMPI.W    #fpZeroArg,D3
        BNE.S     CVTE2.logNotZero
        ORI.W     #$880,D6                      ; zero: bit 11 is Divide-by-zero, bit 7 the sign. The result is -infinity
        MOVEA.W   #fpMaxExp,A4
        MOVEQ     #0,D4
        MOVE.L    D4,D5
        RTS
CVTE2.logNotZero:
        CMPI.W    #fpInfArg,D3
        BNE.S     CVTE2.logFinite
        RTS                                     ; infinity: +infinity
CVTE2.logFinite:
        MOVEQ     #0,D5
        SUBA.W    #fpBias,A4
        MOVE.L    A4,D4
        BPL.S     CVTE2.logSize
        ORI.B     #$80,D6                       ; a negative exponent
        NEG.L     D4
CVTE2.logSize:
        MOVEA.W   #$401E,A4                     ; an integer in D4 has the exponent 31
        BRA.W     ZNORMCOERCE

;---------------------------------------------------------------------------------------------------
; SCALBTOP                                                                                  $01CB90
;
; The SANE operation Scalb (FOSCALB): multiplies a number by a power of 2. It only adds the integer
; of the caller to the exponent. Zero, infinity and NaN do not change.
;
; In:    D3.W         0 = a number, 2 = zero, 4 = infinity
;        D4, D5       significand
;        D6           operation word in the high word, sign in bit 7
;        A4           exponent with its bias of $3FFF
;        LKADR2(A6).L address of the integer
; Out:   D4, D5, A4   the result, rounded. D6 has the exceptions.
; Uses:  D0-D2, D4-D7, A3, A4
; Name:  Apple, FPOps.a:1336
; Apple: Toolbox/SANE/FPOps.a:1336-1348
;---------------------------------------------------------------------------------------------------
SCALBTOP:
        TST.W     D3
        BEQ.S     SCALBTOP.scale                ; a usual number
        RTS                                     ; zero or infinity: the same result
SCALBTOP.scale:
        MOVEA.L   LKADR2(A6),A3
        ADDA.W    (A3),A4
        BRA.W     COERCE                        ; the end of all arithmetic: rounds, and finds overflow and underflow
CLASSTOP:
        ; CLASSTOP: the SANE operation that finds the class of a number (FOCLASS). The result is an
        ;           integer from 1 to 6, with the sign of the number. A NaN has the class 1 or 2. It
        ;           does not come here: the code for NaNs jumps directly to CLASSFIN.
        ; In: D3 = 0 for a number, 2 for zero, 4 for infinity. Bit 31 of D3 is 1 if the first bit of
        ;     the significand was 0.
        ; An extended number whose first bit is 0 always gets the class "denormal" here, also if its
        ; exponent is large. The code of Apple for the 68020 looks at the exponent too
        ; (FP020OPS.a:1702-1708).
        MOVEQ     #FCNORM,D0
        TST.L     D3
        BMI.S     SCALBTOP.oneMore              ; the first bit was 0: class 6, FCDENORM
        BEQ.S     CLASSFIN                      ; FCNORM is correct
        SUBQ.W    #2,D0                         ; 3 = FCINF
        CMPI.W    #fpInfArg,D3                  ; infinity?
        BEQ.S     CLASSFIN                      ; yes
SCALBTOP.oneMore:
        ADDQ.W    #1,D0                         ; 4 = FCZERO, or 6 = FCDENORM

;---------------------------------------------------------------------------------------------------
; CLASSFIN                                                                                  $01CBB2
;
; The end of the Class operation. It gives the sign of the operand to the class code and stores the
; code for the caller.
;
; In:    D0.W         class code, 1 to 6
;        D6.B         not 0 = the operand is negative
;        LKADR1(A6).L address of the integer for the result
; Out:   the integer = the class code, negative for a negative operand
; Uses:  D0, A3
; Name:  Apple, FPOps.a:1376
; Apple: Toolbox/SANE/FPOps.a:1376-1384
;---------------------------------------------------------------------------------------------------
CLASSFIN:
        TST.B     D6
        BEQ.S     CLASSFIN.store                ; positive
        NEG.W     D0
CLASSFIN.store:
        MOVEA.L   LKADR1(A6),A3
        MOVE.W    D0,(A3)
        RTS
ODDBALL:
        ; ODDBALL: the operations of SANE with an odd operation word. These are not arithmetic: they
        ;          read and write the environment, change a sign, or convert to and from decimal.
        ;          The even operation words are the arithmetic.
        ; In: D6 = the operation word with bit 0 clear, D7 = its bits 4 to 1, thus 2 times the index
        ;     of the operation. A0 = the address of the SANE environment word. The address of the
        ;     exception handler is in the 4 bytes after it.
        ; Each operation gets A1 = the first address on the stack (DST) and A2 = the second (SRC).
        ; It ends in POP1, POP2 or POP3, which remove 1, 2 or 3 addresses from the stack.
        ; The code does not examine if the operation is in the table. The operation words $1D and
        ; $1F read their jump offset from the code after the table. The exit puts D7 into the CCR.
        ; Thus after an operation that only goes to POP1, the condition codes are the low byte of
        ; its jump offset.
        MOVEM.L   LKADR1(A6),A1-A2
        MOVE.W    ODDTAB(PC,D7.W),D7            ; D7 = offset of the operation
OddJump:
        JMP       ODDBALL(PC,D7.W)
ODDTAB:
        DC.W      PUTW-ODDBALL                  ; FOSETENV $01: write the environment
        DC.W      GETW-ODDBALL                  ; FOGETENV $03: read the environment
        DC.W      PUTV-ODDBALL                  ; FOSETHV $05: set the exception handler
        DC.W      GETV-ODDBALL                  ; FOGETHV $07: read the address of the exception handler
        DC.W      D2B-ODDBALL                   ; FOD2B $09: decimal to binary
        DC.W      B2D-ODDBALL                   ; FOB2D $0B: binary to decimal
        DC.W      NEGZ-ODDBALL                  ; FONEG $0D: change the sign
        DC.W      ABSZ-ODDBALL                  ; FOABS $0F: absolute value
        DC.W      CPSZ-ODDBALL                  ; FOCPYSGN $11: copy the sign
        DC.W      NEXTZ-ODDBALL                 ; FONEXT $13: the next number
        DC.W      SETXCP-ODDBALL                ; FOSETXCP $15: signal an exception
        DC.W      ENTRYP-ODDBALL                ; FOPROCENTRY $17: save and clear the environment
        DC.W      EXITP-ODDBALL                 ; FOPROCEXIT $19: put the environment back
        DC.W      TESTXCP-ODDBALL               ; FOTESTXCP $1B: is an exception flag set?
PUTW:
        MOVE.W    (A1),(A0)                     ; the environment = the word of the caller
        BRA.S     CLASSFIN.pop1
ENTRYP:
        ; ENTRYP: the start of a procedure that does arithmetic with a clean environment. The caller
        ;         gets a copy of the environment. Then the environment becomes 0: the nearest number
        ;         is the result, no exception flag is set, and no exception calls the handler.
        MOVE.W    (A0),(A1)
        CLR.W     (A0)
        BRA.S     CLASSFIN.pop1
GETW:
        MOVE.W    (A0),(A1)
        BRA.S     CLASSFIN.pop1
PUTV:
        MOVE.L    (A1),fpHaltVec(A0)            ; the address of the exception handler comes after the environment word
        BRA.S     CLASSFIN.pop1
GETV:
        MOVE.L    fpHaltVec(A0),(A1)
        BRA.S     CLASSFIN.pop1
NEGZ:
        BCHG      #7,(A1)                       ; all the float formats have the sign in the first bit
        BRA.S     CLASSFIN.pop1
ABSZ:
        BCLR      #7,(A1)
CLASSFIN.pop1:
        BRA.W     POP1
TESTXCP:
        ; TESTXCP: the byte at DST becomes 1 if the exception flag is set, 0 if it is not. At the
        ;          start, the word at DST is the number of the flag, 0 to 4.
        MOVE.W    (A1),D0
        BTST      D0,(A0)                       ; the flags are in the high byte of the environment
        SNE       D0
        NEG.B     D0                            ; $FF becomes 1
        MOVE.B    D0,(A1)
        BRA.S     CLASSFIN.pop1
CPSZ:
        ; CPSZ: copies the sign of the DST operand to the SRC operand. The SRC operand is thus the
        ;       result, against the usual direction of SANE.
        BTST      #7,(A1)
        BEQ.S     CLASSFIN.plus                 ; DST is positive
        BSET      #7,(A2)
        BRA.S     CLASSFIN.pop2
CLASSFIN.plus:
        BCLR      #7,(A2)
CLASSFIN.pop2:
        BRA.W     POP2                          ; remove 2 addresses and return
NEXTZ:
        ; NEXTZ: the SANE operation NextAfter (FONEXT). It changes the SRC operand to the next
        ;        number of its format in the direction of the DST operand. The formats are single,
        ;        double and extended.
        ; In each format, the exponent is directly above the significand. Thus the next number is
        ; the same bits, read as one integer, plus 1 or minus 1. Only zero and the extended format
        ; need more work, because the extended format keeps the first bit of the significand.
        ; The routine calls SANE itself ($01C1C0) to convert and to compare. It ends as the
        ; arithmetic operations do, because an overflow or underflow can call the exception handler.
        SUBA.W    #nxFrame,SP
        MOVEA.L   SP,A4                         ; A4 = the frame
        MOVE.W    D6,D5
        ANDI.W    #OPFOMASK,D5                  ; D5 = the format of the operands
        ADDQ.W    #1,D6                         ; the mark for 2 addresses: the exit at $01C296 reads it
        SWAP      D6                            ; the operation word goes to the high word, as in the arithmetic
        CLR.W     D6                            ; no exceptions at the start
        MOVE.L    A2,-(SP)                      ; SRC operand
        PEA       nxSrc(A4)
        MOVEQ     #FOZ2X,D0                     ; convert to extended
        OR.W      D5,D0
        MOVE.W    D0,-(SP)
        BSR.W     REFP68K
        ; Compare SRC with zero. D4 keeps the result for the step down.
        CLR.L     (A4)
        CLR.L     4(A4)
        CLR.W     8(A4)
        PEA       (A4)                          ; the zero
        PEA       nxSrc(A4)
        MOVE.W    #FOCMP,-(SP)
        BSR.W     REFP68K
        SNE       D4                            ; D4.B = 0: SRC is zero
        MOVE.L    A1,-(SP)                      ; DST operand
        PEA       (A4)
        MOVE.W    D0,-(SP)                      ; D0 has the same operation word of the conversion
        BSR.W     REFP68K
        ; Compare SRC with DST.
        PEA       (A4)
        PEA       nxSrc(A4)
        MOVE.W    #FOCMP,-(SP)
        BSR.W     REFP68K
        BVC.S     CLASSFIN.ordered              ; V = 1: one of them is a NaN
        ; A NaN is in the operands. A multiplication selects the NaN that has priority, and the
        ; routine stores it as the result.
        PEA       (A4)
        PEA       nxSrc(A4)
        MOVE.W    #FOMUL,-(SP)
        BSR.W     REFP68K
        PEA       nxSrc(A4)
        MOVE.L    A2,-(SP)                      ; the result goes to SRC
        MOVEQ     #FOX2Z,D0                     ; convert from extended
        OR.W      D5,D0
        MOVE.W    D0,-(SP)
        BSR.W     REFP68K
        BRA.W     CLASSFIN.exit
        ; Away from zero the bits go up, and to zero they go down. The sign of SRC and the result of
        ; FOCMP select the direction.
CLASSFIN.ordered:
        BEQ.S     CLASSFIN.exit                 ; equal: no change
        BCC.S     CLASSFIN.larger               ; SRC is larger than DST
        BTST      #7,(A2)
        BEQ.S     CLASSFIN.up                   ; SRC is smaller and positive: up
        BRA.S     CLASSFIN.down                 ; smaller and negative: down
CLASSFIN.larger:
        BTST      #7,(A2)
        BEQ.S     CLASSFIN.down                 ; larger and positive: down
CLASSFIN.up:
        BTST      #SRCMD,D5                     ; single?
        BEQ.S     CLASSFIN.upDouble
        ADDQ.L    #1,(A2)
        BRA.S     CLASSFIN.errors
CLASSFIN.upDouble:
        BTST      #SRCLO,D5                     ; double?
        BEQ.S     CLASSFIN.upExt
        ADDQ.L    #1,fpLow32(A2)                ; low 32 bits, then the carry
        BCC.S     CLASSFIN.upDone
        ADDQ.L    #1,(A2)
CLASSFIN.upDone:
        BRA.S     CLASSFIN.errors
CLASSFIN.upExt:
        ADDQ.L    #1,fpSigLo(A2)                ; low 32 bits of the significand
        BCC.S     CLASSFIN.errors
        ADDQ.L    #1,fpSigHi(A2)                ; the high 32 bits
        BCC.S     CLASSFIN.errors
        ; The addition gave a carry, and the significand is 0. The X flag has the carry, and ROXR
        ; puts it into the first bit. Then the exponent goes up by 1.
        ROXR.W    fpSigHi(A2)
        ADDQ.W    #1,(A2)
        CMPI.W    #fpMaxExp,(A2)                ; is the result infinity?
        BEQ.S     CLASSFIN.infinite
        CMPI.W    #-1,(A2)
        BNE.S     CLASSFIN.errors
CLASSFIN.infinite:
        BCLR      #7,fpSigHi(A2)                ; the first bit of an infinity is 0
        ; The exceptions come from the class of the result. NextAfter of the largest number is
        ; infinity: overflow. A result that is zero or denormal is an underflow.
CLASSFIN.errors:
        MOVE.L    A2,-(SP)
        PEA       nxClass(A4)
        MOVEQ     #FOCLASS,D0
        OR.W      D5,D0
        MOVE.W    D0,-(SP)
        BSR.W     REFP68K
        MOVE.W    nxClass(A4),D1
        BPL.S     CLASSFIN.class
        NEG.W     D1
CLASSFIN.class:
        CMPI.W    #FCINF,D1
        BNE.S     CLASSFIN.finite
        ORI.W     #ERRWXO,D6
        BRA.S     CLASSFIN.exit
CLASSFIN.finite:
        CMPI.W    #FCNORM,D1
        BEQ.S     CLASSFIN.exit
        ORI.W     #ERRWXU,D6
CLASSFIN.exit:
        ADDA.W    #nxFrame,SP
        BRA.W     CHKERR                        ; add the exceptions to the environment, then call the handler or return
        ; The step to zero. If SRC is zero, its sign can be opposite to the direction. Then the sign
        ; changes and the step goes away from zero: the result is the smallest denormal number with
        ; the other sign.
CLASSFIN.down:
        BTST      #SRCMD,D5                     ; single?
        BEQ.S     CLASSFIN.downDouble
        TST.B     D4
        BNE.S     CLASSFIN.downSingle           ; not zero
        BCHG      #7,(A2)                       ; the other sign
        ADDQ.L    #1,(A2)
        BRA.S     CLASSFIN.errors
CLASSFIN.downSingle:
        SUBQ.L    #1,(A2)
        BRA.S     CLASSFIN.errors
CLASSFIN.downDouble:
        BTST      #SRCLO,D5                     ; double?
        BEQ.S     CLASSFIN.downExt
        TST.B     D4
        BNE.S     CLASSFIN.decDouble            ; not zero
        BCHG      #7,(A2)
        ADDQ.W    #1,fpLow32+2(A2)
        BRA.S     CLASSFIN.errors
CLASSFIN.decDouble:
        SUBQ.L    #1,fpLow32(A2)                ; low 32 bits, then the borrow
        BCC.S     CLASSFIN.decDone
        SUBQ.L    #1,(A2)
CLASSFIN.decDone:
        BRA.S     CLASSFIN.errors
CLASSFIN.downExt:
        TST.B     D4                            ; SRC is zero?
        BNE.S     CLASSFIN.decExt               ; no
        BCHG      #7,(A2)
        ADDQ.W    #1,fpSigLo+2(A2)
        BRA.S     CLASSFIN.errors
CLASSFIN.decExt:
        SUBQ.L    #1,fpSigLo(A2)                ; low 32 bits of the significand
        BCC.S     CLASSFIN.toErrors             ; no borrow: done
        SUBQ.L    #1,fpSigHi(A2)
        BMI.S     CLASSFIN.stillNormal          ; the first bit is 1, or the high part was 0
        ; The first bit became 0. With the smallest exponent this is correct: the number is
        ; denormal. With a larger exponent, the first bit becomes 1 again and the exponent goes down
        ; by 1.
        TST.W     (A2)                          ; smallest exponent?
        BEQ.S     CLASSFIN.toErrors
        CMPI.W    #-$8000,(A2)                  ; the same, for a negative number
        BEQ.S     CLASSFIN.toErrors
        ADDI.W    #-$8000,fpSigHi(A2)           ; set the first bit
        BRA.S     CLASSFIN.decExp
CLASSFIN.stillNormal:
        BCC.S     CLASSFIN.toErrors             ; no borrow from the exponent
        ; The high part went from 0 to $FFFFFFFF. This occurs if SRC is infinity: the result is the
        ; largest number.
CLASSFIN.decExp:
        SUBQ.W    #1,(A2)
CLASSFIN.toErrors:
        BRA.W     CLASSFIN.errors
SETXCP:
        ; SETXCP: signals an exception, as if an arithmetic operation had made it. The word at DST
        ;         is the number of the exception, 0 to 4.
        SWAP      D6                            ; D6 has the same contents as in the arithmetic
        CLR.W     D6
        MOVE.W    (A1),D0
        ADDQ.W    #8,D0                         ; the flags are bits 8 to 12
        BSET      D0,D6
        BRA.S     CLASSFIN.signal
EXITP:
        ; EXITP: the end of a procedure that started with ENTRYP. It puts the environment of the
        ;        caller back, and then signals the exceptions that occurred in the procedure.
        SWAP      D6
        MOVE.W    #$1F00,D6                     ; the 5 exception flags
        AND.W     (A0),D6                       ; the flags from the procedure
        MOVE.W    (A1),(A0)                     ; the environment of the caller
CLASSFIN.signal:
        BRA.W     CHKERR                        ; add the flags, then call the handler or return
D2B:
        ; D2B: converts a decimal record to a binary number (FOD2B). It makes a 64-bit integer from
        ;      the first 19 digits. Then DBCORE multiplies or divides it by a power of 10.
        ; In: A2 = the decimal record: sign, exponent, and a string of digits. The string can also
        ;     start with I for infinity or N for a NaN. A1 = the address for the result. The
        ;     operation word gives its format.
        ; The code does not examine the digits. For example, B2D writes `?` if a number is too
        ; large. D2B reads this character as the digit 15.
        SUBA.W    #cvD2BFrame,SP                ; space for 2 extended numbers: the result and the power of 10
        MOVEA.L   SP,A3                         ; A3 = the frame
        LEA       decSig(A2),A4
        MOVE.W    decExp(A2),D3
        SWAP      D6                            ; keep the operation word in the high word
        MOVEQ     #0,D4                         ; D4, D5 = the 64-bit integer
        MOVE.L    D4,D5
        MOVE.L    D4,D7                         ; D7.B = the digit that D4 and D5 have no space for
        MOVEQ     #19,D2                        ; 19 digits always fit in 64 bits
        MOVE.B    (A4)+,D6                      ; D6.B = length of the string
        BEQ.S     DBZSTO                        ; no digits: zero
        MOVE.B    (A4),D0                       ; first character
        CMPI.B    #'I',D0
        BEQ.S     DBNFIN                        ; infinity
        CMPI.B    #'N',D0
        BNE.S     DBZER                         ; a number
        ; A NaN: up to 16 hexadecimal digits come after the N. The first 4 digits are the code of
        ;        the NaN. If there are less than 4, zeros go before them: N11 is the same as N0011.
        MOVE.B    -1(A4),D2                     ; length
        ADDQ.L    #1,A4                         ; skip the N
        SUBQ.B    #1,D2
        MOVEQ     #8,D0                         ; 8 digits for the high part
        CMPI.B    #4,D2
        BGE.S     CLASSFIN.high                 ; 4 digits or more
        SUBQ.B    #4,D0
        ADD.B     D2,D0                         ; 4 zeros and the digits that are there
CLASSFIN.high:
        BSR.S     GetHexits
        MOVE.L    D5,D4
        MOVEQ     #0,D5
        MOVEQ     #8,D0                         ; 8 digits for the low part
        BSR.S     GetHexits
        BRA.S     StoreNaN

;---------------------------------------------------------------------------------------------------
; GetHexits                                                                                 $01CDFC
;
; Reads hexadecimal digits of a NaN from a decimal record into D5. After the end of the string it
; continues with zeros.
;
; In:    D0.W  how many digits to make
;        D2.B  how many characters the string has
;        D5.L  0
;        A4    the next character
; Out:   D5.L  the digits. The first is the highest.
;        D2.B  decreased by D0
;        A4    after the last character that it read
; Uses:  D0-D2, D5, A4
; Name:  ours
; Apple: Toolbox/SANE/FPBD.a:130-145
;---------------------------------------------------------------------------------------------------
GetHexits:
        ROL.L     #4,D5
        SUBQ.B    #1,D2
        BMI.S     GetHexits.next                ; the string has no more characters: a zero
        MOVE.B    (A4)+,D1
        CMPI.B    #'9',D1
        BLE.S     GetHexits.digit
        ; The low 4 bits of A to F are 1 to 6, in the two letter sizes. Plus 9 gives 10 to 15.
        ADDI.B    #9,D1
GetHexits.digit:
        ANDI.B    #$F,D1
        OR.B      D1,D5
GetHexits.next:
        SUBQ.W    #1,D0
        BNE.S     GetHexits
        RTS

;---------------------------------------------------------------------------------------------------
; StoreNaN                                                                                  $01CE1A
;
; The end of D2B for a NaN. The labels after it are the ends of D2B for an infinity, a zero and a
; usual number.
;
; In:    D4, D5  up to 16 hexadecimal digits, the significand of the NaN
;        D6      operation word in the high word
;        A2      decimal record
;        A3      frame of D2B
; Out:   through DBSTORE: the result at LKADR1(A6)
; Uses:  D0-D7, A0-A4, A6
; Name:  ours
; Apple: Toolbox/SANE/FPBD.a:150-177
;---------------------------------------------------------------------------------------------------
StoreNaN:
        ANDI.L    #$7FFFFFFF,D4                 ; the first bit has no function in a NaN
        BNE.S     DBNFIN                        ; the high 32 bits are not 0
        ; A significand of 0 is an infinity, not a NaN. Thus if the high 32 bits are 0, they get the
        ; code 21 and the bit QNANBIT. The code does not look at the low 32 bits.
        MOVEQ     #NANZERO,D4
        SWAP      D4
        BSET      #QNANBIT,D4
DBNFIN:
        ; DBNFIN: stores a NaN or an infinity. For an infinity, D4 and D5 are 0.
        MOVE.W    #fpMaxExp,D0                  ; the largest exponent
        BRA.S     StoreNaN.sign
DBZER:
        ; DBZER: not I and not N. If the first digit is 0, the number is zero.
        CMPI.B    #'0',D0
        BNE.S     SIGDIGS
DBZSTO:
        MOVEQ     #0,D0
StoreNaN.sign:
        TST.B     (A2)                          ; the sign of the record
        BEQ.S     StoreNaN.store                ; positive
        BSET      #$F,D0                        ; sign bit
StoreNaN.store:
        BSR.W     TOA3
        BRA.W     DBSTORE

;---------------------------------------------------------------------------------------------------
; DIG10                                                                                     $01CE48
;
; Multiplies the 64-bit integer in D4 and D5 by 10: it makes 2 times the number, then 8 times, and
; adds the two.
;
; In:    D4, D5  the integer, high and low 32 bits
; Out:   D4, D5  10 times the integer. A carry out of 64 bits is lost.
; Uses:  D0, D1, D4, D5
; Apple: Toolbox/SANE/FPBD.a:183-194
;---------------------------------------------------------------------------------------------------
DIG10:
        ADD.L     D5,D5                         ; 2 times
        ADDX.L    D4,D4
        MOVE.L    D5,D1                         ; keep it in D0 and D1
        MOVE.L    D4,D0
        ADD.L     D5,D5                         ; 4 times
        ADDX.L    D4,D4
        ADD.L     D5,D5                         ; 8 times
        ADDX.L    D4,D4
        ADD.L     D1,D5                         ; 8 times + 2 times
        ADDX.L    D0,D4
        RTS
SIGDIGS:
        ; SIGDIGS: the main part of D2B for a usual number. It reads the digits into D4 and D5, at
        ;          most 19 of them. 19 digits always fit in 64 bits.
        BSR.S     DIG10                         ; the number until here, times 10
        MOVEQ     #$F,D0                        ; value of the character
        AND.B     (A4)+,D0
        ADD.L     D0,D5
        CLR.W     D0                            ; only the carry
        ADDX.L    D0,D4
        SUBQ.B    #1,D6                         ; one character less in the string
        BEQ.S     DIG10.endDigits               ; the end of the string
        SUBQ.B    #1,D2                         ; space for one digit less
        BNE.S     SIGDIGS
        ; More than 19 digits. If digit 20 is not 0, the 19 digits are not the full number. DBCORE
        ; uses D7 to make the result inexact.
        MOVE.B    #$F,D7
        AND.B     (A4),D7                       ; digit 20
        BRA.S     DIG10.number
        ; Less than 19 digits. A positive exponent becomes smaller if the integer gets zeros at its
        ; end. This makes the power of 10 smaller, and thus more accurate. 10 to the power 27 is the
        ; largest that an extended number holds with no error.
DIG10.zeros:
        CMPI.W    #$1B,D3                       ; 27: no error in the power of 10
        BLE.S     DIG10.number
        BSR.S     DIG10
        SUBQ.W    #1,D3
DIG10.endDigits:
        SUBQ.W    #1,D2                         ; space for more digits?
        BNE.S     DIG10.zeros
        ; The exponent $403E is the bias $3FFF + 63. With it, an extended number has the value of
        ; its 64-bit significand, read as an integer. The first bit can be 0, because the
        ; multiplication can also read such a number.
DIG10.number:
        MOVE.W    #$403E,D0
        TST.B     (A2)                          ; the sign of the record
        BEQ.S     DIG10.scale
        BSET      #$F,D0                        ; sign bit
DIG10.scale:
        BSR.S     TOA3                          ; the number goes into the frame
        BSR.S     DBCORE                        ; times or divided by the power of 10
DBSTORE:
        ; DBSTORE: converts the extended number in the frame to the format of the caller. This is
        ;          the one step that rounds in the direction that the environment selects. It can
        ;          also signal overflow or underflow.
        SWAP      D6                            ; the operation word of the caller
        ANDI.W    #OPFOMASK,D6
        ORI.W     #FOX2Z,D6                     ; convert from extended
        PEA       (A3)
        MOVE.L    LKADR1(A6),-(SP)              ; the address for the result
        MOVE.W    D6,-(SP)
        BSR.W     REFP68K
        ADDA.W    #cvD2BFrame,SP
        BRA.W     POP2                          ; remove 2 addresses and return

;---------------------------------------------------------------------------------------------------
; TOA3                                                                                      $01CEB6
;
; Stores an extended number in memory.
;
; In:    D0.W    sign and exponent
;        D4, D5  significand
;        A3      address for the 10 bytes
; Out:   none. A3 does not change.
; Uses:  none
; Name:  Apple, FPBD.a:294
; Apple: Toolbox/SANE/FPBD.a:294-299
;
;---------------------------------------------------------------------------------------------------
TOA3:
        MOVE.W    D0,(A3)+
        MOVE.L    D4,(A3)+
        MOVE.L    D5,(A3)
        SUBQ.L    #6,A3
        RTS

;---------------------------------------------------------------------------------------------------
; DBCORE                                                                                    $01CEC0
;
; Multiplies or divides a number by a power of 10. The two conversions, from decimal and to decimal,
; both use this routine. If the result has an error, the last bit tells this to the conversion,
; which rounds the result again.
;
; In:    D3.W     exponent: multiply by 10 to this power. A negative exponent divides.
;        D7.B     not 0 = the number has more digits than its 64 bits hold
;        0(A3)    the number, extended
;        A0       SANE environment
; Out:   0(A3)    the result
;        cvPow10(A3)  the power of 10
;        (A0)     environment with the inexact flag set, if the result has an error
; Uses:  D0, D1, D6, D7, A1, A2
; Name:  Apple, FPBD.a:309
; Apple: Toolbox/SANE/FPBD.a:309-423
;---------------------------------------------------------------------------------------------------
DBCORE:
        ; Select the rounding direction for the power of 10. Its error must move the result in the
        ; direction that the caller selected. For a negative number and for a division, the
        ; direction is opposite. The store also clears the 5 exception flags. Thus they show only
        ; the errors of this routine.
        MOVE.B    (A0),D6
        MOVE.B    D6,-(SP)                      ; keep the environment of the caller
        ANDI.B    #RNDMSK,D6                    ; D6 = the rounding direction of the caller
        BEQ.S     DBCORE.nearest                ; to the nearest
        MOVEQ     #RNDDN,D1                     ; down is the usual direction
        TST.B     (A3)
        BPL.S     DBCORE.positive               ; a positive number
        CMPI.B    #RNDDN,D6
        BEQ.S     DBCORE.up                     ; negative and down: a larger power
        BRA.S     DBCORE.direction              ; negative and up or to zero: a smaller power
DBCORE.nearest:
        MOVE.B    D6,(A0)
        BRA.S     DBCORE.power
DBCORE.positive:
        CMPI.B    #RNDUP,D6
        BNE.S     DBCORE.direction              ; down or to zero: a smaller power
DBCORE.up:
        EORI.B    #RNDMSK,D1                    ; down becomes up
DBCORE.direction:
        TST.W     D3
        BPL.S     DBCORE.setMode                ; multiply
        EORI.B    #RNDMSK,D1                    ; divide: the opposite direction
DBCORE.setMode:
        MOVE.B    D1,(A0)
        ; Calculate the power of 10. Then multiply or divide, and remove the bits that are too many
        ; (RND0). In this mode the inexact flag shows that there were such bits.
DBCORE.power:
        LEA       cvPow10(A3),A1
        BSR.W     POW10
        ORI.B     #RND0,(A0)
        PEA       cvPow10(A3)
        PEA       (A3)
        MOVEQ     #FOMUL,D0
        TST.W     D3
        BPL.S     DBCORE.scale
        MOVEQ     #FODIV,D0
DBCORE.scale:
        MOVE.W    D0,-(SP)
        BSR.W     REFP68K
        ; Was there an error in the power, in the operation, or in the digits? D0 becomes 1 if there
        ; was.
        BTST      #FBINEXACT,(A0)
        SNE       D0
        TST.B     D7                            ; digits that did not fit
        SNE       D7
        OR.B      D7,D0
        MOVE.B    (A0),D1                       ; the new flags
        ANDI.B    #$1F,D1
        OR.B      (SP)+,D1                      ; plus the modes and the flags of the caller
        MOVE.B    D1,(A0)
        NEG.B     D0                            ; $FF becomes 1
        BEQ.S     DBCORE.exit                   ; the result is accurate
        BSET      #FBINEXACT,(A0)
        TST.B     D6                            ; the rounding direction of the caller
        BEQ.S     DBCORE.sticky                 ; to the nearest
        CMPI.B    #RND0,D6
        BEQ.S     DBCORE.exit                   ; to zero: the removed bits have no effect
        ; Up or down: add one half of the last bit, with the sign of the number, in the rounding
        ;             direction of the caller. SANE then changes the last bit if the direction is
        ;             away from zero. One half of the last bit is a significand of 1 and an exponent
        ;             that is 1 less.
        MOVE.L    #1,-(SP)                      ; significand = 1
        CLR.L     -(SP)
        MOVE.W    (A3),-(SP)                    ; sign and exponent of the number
        SUBQ.W    #1,(SP)                       ; exponent - 1
        BCS.S     DBCORE.smallest               ; it was 0, the smallest: not possible
        BVC.S     DBCORE.addHalf                ; V = 1: it was $8000, the same for a negative number
DBCORE.smallest:
        ADDQ.W    #1,(SP)                       ; the exponent of the number again
DBCORE.addHalf:
        PEA       (SP)                          ; address of this small number
        PEA       (A3)
        CLR.W     -(SP)                         ; FOADD
        BSR.W     REFP68K
        ADDA.W    #$A,SP
        BRA.S     DBCORE.exit
        ; To the nearest: set the last bit. The next rounding then knows that the number is not in
        ; the middle between two results.
DBCORE.sticky:
        MOVE.W    (A3),D0
        ADDQ.W    #1,D0
        ADD.W     D0,D0                         ; remove the sign
        BEQ.S     DBCORE.exit                   ; infinity or NaN: do not change it
        BSET      #0,fpSigLo+3(A3)
DBCORE.exit:
        RTS
; TAB10: large powers of 10, for POW10. POW10 reads the table from the end to the start. Each row has the exponent, the error of the
; value, and the value as an extended number. The error is 1 if the value is too large, -1 if it is too small, and 0 if it is accurate.
; It is always less than one third of the last bit.
        DC.W      14,0,$402D,$B5E6,$20F4,$8000,$0000
        DC.W      27,0,$4058,$CECB,$8F27,$F420,$0F3A ; the largest power with no error
        DC.W      55,1,$40B5,$D0CF,$4B50,$CFE2,$0766
        DC.W      108,1,$4165,$DA01,$EE64,$1A70,$8DEA
        DC.W      206,-1,$42AB,$9F79,$A169,$BD20,$3E41
        DC.W      412,1,$4557,$C6B0,$A096,$A952,$02BE
        DC.W      824,1,$4AB0,$9A35,$B246,$41D0,$5953
        DC.W      1648,1,$5561,$B9C9,$4B7F,$A8D7,$6515
TAB10E:
        DC.W      3296,1,$6AC4,$86D4,$8D66,$26C2,$7EEC

;---------------------------------------------------------------------------------------------------
; POW10                                                                                     $01CFE8
;
; Calculates a power of 10. It finds the exponent as a sum of exponents from TAB10 and multiplies
; the values. The small table TAB10S has the powers 0 to 14, for the part that is left.
;
; In:    D3.W  exponent. The routine uses its absolute value, at most 5000.
;        A0    SANE environment. Its rounding direction selects the direction of the error.
;        A1    address for the result, an extended number
; Out:   (A1)  the power of 10. From 4933 it is infinity or the largest number: an overflow.
;        (A0)  inexact flag set, if the result has an error
; Uses:  D0, D1, A2
; Name:  Apple, FPBD.a:542
; Apple: Toolbox/SANE/FPBD.a:542-660
;---------------------------------------------------------------------------------------------------
POW10:
        MOVEQ     #TAB10SZ,D1                   ; 9 rows. Bit 31 = 0: the result has no value at this time
        MOVE.W    D3,D0
        BPL.S     POW10.positive
        NEG.W     D0
POW10.positive:
        CMPI.W    #$F,D0
        BCS.S     POW10.small                   ; 0 to 14: the small table has it
        CMPI.W    #5000,D0
        BCS.S     POW10.limited
        MOVE.W    #5000,D0                      ; more always gives an overflow
POW10.limited:
        LEA       TAB10E(PC),A2                 ; the last row, 10 to the power 3296
POW10.row:
        CMP.W     (A2),D0
        BCS.S     POW10.nextRow                 ; this power is too large
        SUB.W     (A2)+,D0                      ; A2 = the error of the value
        TST.W     (A2)
        BEQ.S     POW10.asIs                    ; accurate
        ; The value in the table has an error. If its direction is not the direction of the mode,
        ; correct the last bit by 1.
        BSET      #FBINEXACT,(A0)
        BTST      #FBRNDHI,(A0)                 ; 1 = down or to zero
        BEQ.S     POW10.notDown
        TST.W     (A2)
        BLE.S     POW10.asIs                    ; the value is too small: correct for this mode
        BRA.S     POW10.adjust
POW10.notDown:
        BTST      #FBRNDLO,(A0)                 ; 1 = up
        BEQ.S     POW10.asIs                    ; to the nearest: use the table
        TST.W     (A2)
        BGE.S     POW10.asIs                    ; the value is too large: correct for this mode
        ; The table is in ROM. Make a copy of the value on the stack, with the new last word. The
        ; change does not make a carry.
POW10.adjust:
        MOVE.L    A2,-(SP)
        MOVE.W    $A(A2),-(SP)                  ; the last word of the value
        TST.W     (A2)+                         ; A2 = the value
        BPL.S     POW10.tooLarge
        ADDQ.W    #1,(SP)                       ; too small: one more
        BRA.S     POW10.copy
POW10.tooLarge:
        SUBQ.W    #1,(SP)
POW10.copy:
        MOVE.L    4(A2),-(SP)
        MOVE.L    (A2),-(SP)
        MOVEA.L   SP,A2
        BSR.S     PTMUL
        ADDQ.L    #8,SP
        ADDQ.L    #2,SP
        MOVEA.L   (SP)+,A2                      ; the error in the table again
        ADDQ.L    #2,A2
        BRA.S     POW10.rowDone
POW10.asIs:
        ADDQ.L    #2,A2
        BSR.S     PTMUL
POW10.rowDone:
        SUBQ.L    #4,A2                         ; the start of the row
POW10.nextRow:
        SUBA.W    #$E,A2                        ; 14 bytes in a row
        SUBQ.W    #1,D1
        BNE.S     POW10.row
        ; D0 is 14 or less here. The code continues in PTMUL, which returns to the caller.
POW10.small:
        MULU.W    #10,D0                        ; size of an extended number
        LEA       TAB10S(PC,D0.W),A2

;---------------------------------------------------------------------------------------------------
; PTMUL                                                                                     $01D062
;
; One step of POW10. The first call stores the value as the result. The next calls multiply the
; result by the value. Bit 31 of D1 is the mark for this, above the row counter in the low word.
;
; In:    D1.L  bit 31: 0 = this is the first value
;        A0    SANE environment
;        A1    the result
;        A2    the value, extended
; Out:   D1.L  bit 31 = 1
; Uses:  D1
; Apple: Toolbox/SANE/FPBD.a:668-684
;---------------------------------------------------------------------------------------------------
PTMUL:
        TST.L     D1
        BPL.S     PTMUL.first                   ; the first value
        PEA       (A2)
        PEA       (A1)
        MOVE.W    #FOMUL,-(SP)
        BSR.W     REFP68K
        RTS
PTMUL.first:
        MOVE.W    (A2)+,(A1)+                   ; copy 10 bytes
        MOVE.L    (A2)+,(A1)+
        MOVE.L    (A2),(A1)
        SUBQ.L    #6,A1                         ; A1 and A2 as before
        SUBQ.L    #6,A2
        BSET      #$1F,D1
        RTS
TAB10S:
; TAB10S: the powers of 10 from 0 to 14, as extended numbers. All are accurate.
        DC.W      $3FFF,$8000,$0000,$0000,$0000 ; 1
        DC.W      $4002,$A000,$0000,$0000,$0000 ; 10
        DC.W      $4005,$C800,$0000,$0000,$0000 ; 100
        DC.W      $4008,$FA00,$0000,$0000,$0000 ; 1000
        DC.W      $400C,$9C40,$0000,$0000,$0000 ; 10 to the power 4
        DC.W      $400F,$C350,$0000,$0000,$0000 ; 5
        DC.W      $4012,$F424,$0000,$0000,$0000 ; 6
        DC.W      $4016,$9896,$8000,$0000,$0000 ; 7
        DC.W      $4019,$BEBC,$2000,$0000,$0000 ; 8
        DC.W      $401C,$EE6B,$2800,$0000,$0000 ; 9
        DC.W      $4020,$9502,$F900,$0000,$0000 ; 10
        DC.W      $4023,$BA43,$B740,$0000,$0000 ; 11
        DC.W      $4026,$E8D4,$A510,$0000,$0000 ; 12
        DC.W      $402A,$9184,$E72A,$0000,$0000 ; 13
        DC.W      $402D,$B5E6,$20F4,$8000,$0000 ; 14
B2D:
        ; B2D: converts a binary number to a decimal record (FOB2D). The DecForm record has a style
        ;      and a number of digits. For FloatDecimal it is the number of all digits. For
        ;      FixedDecimal it is the number of digits after the decimal point.
        ; The method: multiply the number by a power of 10, and change it to an integer that has the
        ;             necessary number of digits. Then write the integer as text. The exponent of
        ;             the record is the opposite of that power.
        ; In: A2 = the number, in the format of the operation word. A1 = the decimal record for the
        ;     result. LKADR3(A6) = the address of the DecForm record.
        ; A special result has one character: 0 for zero, I for infinity, ? for a number that is too
        ; large for FixedDecimal. A NaN gives N and 16 hexadecimal digits.
        MOVE.W    D6,D0
        ROL.W     #6,D0                         ; the format, times 2, for the routine at $01C2EA
        MOVEQ     #0,D2                         ; D2: the number is a NaN
        MOVE.L    D2,D3                         ; D3: 2 = zero, 4 = infinity
        MOVE.L    D2,D6                         ; D6: the sign
        MOVE.L    D2,D7                         ; D7: no more digits than the 64 bits hold, for DBCORE
        MOVEA.L   A2,A3                         ; the source address
        BSR.W     FPUnpack                      ; D4, D5 = significand, A4 = exponent
        MOVE.W    A4,D0
        MOVEA.L   LKADR3(A6),A4                 ; A4 = the DecForm record
        SUBA.W    #cvB2DFrame,SP
        MOVEA.L   SP,A3                         ; A3 = the frame
        ROL.B     #1,D6                         ; the sign goes from bit 7 to bit 0
        MOVE.B    D6,(A1)                       ; sign of the record
        MOVE.B    #1,decSig(A1)                 ; one character, for all the special results
        TST.W     D2
        BEQ.S     B2DNotNaN                     ; not a NaN
        ; NaN: the letter N, then all 64 bits of the significand. The exponent of the record gets no
        ;      value.
        ADDQ.L    #decSig,A1
        MOVE.B    #17,(A1)+                     ; length
        MOVE.B    #'N',(A1)+
        BSR.S     PutHexits
        MOVE.L    D5,D4
        BSR.S     PutHexits
        SUBA.W    #$16,A1                       ; no effect: the exit does not use A1
        BRA.W     BDFIN

;---------------------------------------------------------------------------------------------------
; PutHexits                                                                                 $01D15E
;
; Writes the 32 bits of D4 as 8 hexadecimal digits.
;
; In:    D4  the value
;        A1  address for the text
; Out:   A1  after the 8 characters
;        D4  does not change
; Uses:  D0, D1, A1
; Name:  ours
; Apple: Toolbox/SANE/FPBD.a:884-899
;---------------------------------------------------------------------------------------------------
PutHexits:
        MOVEQ     #8,D0
PutHexits.digit:
        ROL.L     #4,D4                         ; the next digit, from the highest
        MOVEQ     #$F,D1
        AND.B     D4,D1
        ORI.B     #'0',D1
        CMPI.B    #'9',D1
        BLE.S     PutHexits.store
        ADDQ.B    #7,D1                         ; $3A becomes $41, the letter A
PutHexits.store:
        MOVE.B    D1,(A1)+
        SUBQ.W    #1,D0
        BNE.S     PutHexits.digit
        RTS
B2DNotNaN:
        ; The number is not a NaN. Zero and infinity have their text here.
        TST.W     D3
        BEQ.S     PutHexits.number              ; a usual number
        MOVEQ     #'0',D0
        CMPI.W    #fpZeroArg,D3                 ; zero
        BEQ.S     PutHexits.special
        MOVEQ     #'I',D0
PutHexits.special:
        MOVE.B    D0,decSig+1(A1)
        BRA.W     BDFIN
        ; Make an estimate of the logarithm of the number, with base 2, in D1. The high word is the
        ; exponent without its bias. The low word is a fraction: the bits after the first bit of the
        ; number. The estimate can be too small, but not too large.
PutHexits.number:
        MOVE.L    D4,D1                         ; the high word has the first 16 bits of the number
        MOVE.W    D0,D1                         ; exponent
        SUBI.W    #fpBias,D1                    ; remove the bias
        SWAP      D1
        ADD.W     D1,D1                         ; remove the first bit, which is always 1
        ; For a denormal number, the routine at $01C2EA moved the bits to the left. Move them back,
        ; because the extended format has no negative exponent.
        TST.W     D0
        BPL.S     PutHexits.toFrame
PutHexits.denorm:
        LSR.L     #1,D4
        ROXR.L    #1,D5
        ADDQ.W    #1,D0
        BMI.S     PutHexits.denorm
PutHexits.toFrame:
        ROR.W     #1,D6                         ; the sign goes to bit 15
        OR.W      D6,D0
        BSR.W     TOA3
        MOVEQ     #0,D4                         ; FixedDecimal: no estimate
        TST.B     (A4)                          ; 0 = FloatDecimal, 1 = FixedDecimal
        BNE.S     PutHexits.convert             ; FixedDecimal
        ; Multiply the estimate by 0.30103, the logarithm of 2 with base 10. This changes the base
        ; to 10. The constant is this fraction times 2 to the power 32. For a negative estimate the
        ; constant is 1 larger. Thus this result also is not too large.
        MOVE.L    #$4D104D42,D0
        TST.L     D1
        BPL.S     PutHexits.logTen              ; positive
        ADDQ.W    #1,D0
        ; Multiply 32 bits by 32 bits, with 3 multiplications of 16 by 16 bits. Only the integer
        ; part is necessary. Thus the routine does not calculate the product of the low words.
PutHexits.logTen:
        MOVE.L    D0,D4                         ; high word of the constant by the fraction
        SWAP      D4
        MULU.W    D1,D4
        CLR.W     D4
        SWAP      D4
        SWAP      D1                            ; the integer part, with its sign
        MOVE.W    D1,D5
        MULS.W    D0,D5                         ; low word of the constant by the integer part
        SWAP      D5
        EXT.L     D5
        ADD.L     D5,D4
        SWAP      D0
        MULS.W    D1,D0                         ; high word of the constant by the integer part
        ADD.L     D0,D4
        SWAP      D4                            ; D4 = the integer part
        ADDQ.W    #1,D4                         ; D4 = number of digits before the decimal point
        ; Find the power of 10. For FloatDecimal it is the number of digits that the caller wants,
        ; less the digits before the decimal point. For FixedDecimal D4 is 0, and the power is the
        ; number of digits after the decimal point.
PutHexits.convert:
        BSR.W     BDGETCNT
        SUB.W     D4,D3
        MOVEA.L   LKADR1(A6),A1                 ; the decimal record
        MOVE.W    D3,decExp(A1)
        NEG.W     decExp(A1)                    ; exponent of the record
        MOVE.W    (A3),cvSave(A3)               ; keep the number: the estimate can be 1 too small
        MOVE.L    fpSigHi(A3),cvSave+fpSigHi(A3)
        MOVE.L    fpSigLo(A3),cvSave+fpSigLo(A3)
        BSR.W     DBCORE                        ; multiply or divide
        PEA       (A3)
        MOVE.W    #FORTI,-(SP)                  ; change it to an integer, as the environment selects
        BSR.W     REFP68K
        ; Is the integer too large? For FloatDecimal it must be less than 10 to the power of the
        ; number of digits. For FixedDecimal the limit is 19 digits, because more do not fit in 64
        ; bits.
        LEA       cvPow10(A3),A1
        TST.B     (A4)
        BNE.S     PutHexits.fixed               ; FixedDecimal
        BSR.S     BDGETCNT
        BRA.S     PutHexits.limit
PutHexits.fixed:
        MOVEQ     #19,D3
PutHexits.limit:
        BSR.W     POW10                         ; (A1) = the limit
        ; Compare the extended numbers as bits, without the sign of the integer. This is correct
        ; because the first bit of each is 1.
        MOVE.W    (A3),D0
        BCLR      #$F,D0
        CMP.W     (A1),D0
        BNE.S     PutHexits.compared
        MOVE.L    fpSigHi(A3),D0
        CMP.L     fpSigHi(A1),D0
        BNE.S     PutHexits.compared
        MOVE.L    fpSigLo(A3),D0
        CMP.L     fpSigLo(A1),D0
PutHexits.compared:
        BCS.S     BD85                          ; smaller: correct
        TST.B     (A4)
        BNE.S     PutHexits.overflow            ; FixedDecimal: too large
        ; FloatDecimal: the estimate was 1 too small, or the last digit went up and 999 became 1000.
        ; Get the number again and calculate with one digit more before the decimal point.
        ADDQ.W    #1,D4
        MOVE.W    cvSave(A3),(A3)
        MOVE.L    cvSave+fpSigHi(A3),fpSigHi(A3)
        MOVE.L    cvSave+fpSigLo(A3),fpSigLo(A3)
        BRA.S     PutHexits.convert
PutHexits.overflow:
        MOVEA.L   LKADR1(A6),A1
        MOVE.B    #'?',decSig+1(A1)
        BRA.W     BDFIN

;---------------------------------------------------------------------------------------------------
; BDGETCNT                                                                                  $01D268
;
; Gets the number of digits from the DecForm record. For FloatDecimal it makes the number 1 to 19.
; For FixedDecimal it does not change it.
;
; In:    A4    DecForm record
; Out:   D3.W  number of digits
; Uses:  D3
; Apple: Toolbox/SANE/FPBD.a:1116-1130
;---------------------------------------------------------------------------------------------------
BDGETCNT:
        MOVE.W    dfDigits(A4),D3
        TST.B     (A4)                          ; 0 = FloatDecimal, 1 = FixedDecimal
        BNE.S     BDGETCNT.done                 ; FixedDecimal
        TST.W     D3
        BLE.S     BDGETCNT.atLeastOne
        CMPI.W    #19,D3
        BLE.S     BDGETCNT.done
        MOVEQ     #$13,D3
        BRA.S     BDGETCNT.done
BDGETCNT.atLeastOne:
        MOVEQ     #1,D3
BDGETCNT.done:
        RTS
BD85:
        ; BD85: the integer is not too large. For FloatDecimal it can be too small: it must have the
        ;       full number of digits. If not, it becomes the smallest integer with this number of
        ;       digits: 1 and then zeros.
        TST.B     (A4)                          ; 0 = FloatDecimal, 1 = FixedDecimal
        BNE.S     BDGETCNT.write                ; FixedDecimal: all sizes are correct
        BSR.S     BDGETCNT
        SUBQ.W    #1,D3                         ; 10 to the power of one less than the number of digits
        BSR.W     POW10
        MOVE.W    (A3),D0                       ; the absolute value
        BCLR      #$F,D0
        CMP.W     (A1),D0
        BNE.S     BDGETCNT.compared
        MOVE.L    fpSigHi(A3),D0
        CMP.L     fpSigHi(A1),D0
        BNE.S     BDGETCNT.compared
        MOVE.L    fpSigLo(A3),D0
        CMP.L     fpSigLo(A1),D0
BDGETCNT.compared:
        BCC.S     BDGETCNT.write                ; not smaller: correct
        MOVE.W    (A1),(A3)                     ; the integer = the limit
        MOVE.L    fpSigHi(A1),fpSigHi(A3)
        MOVE.L    fpSigLo(A1),fpSigLo(A3)
        ; The source of 1994 has no instruction here. Its list of changes tells that a branch with
        ; no function is removed (FPBD.a:14). Possibly this is that branch: a short branch cannot go
        ; to the next instruction, and the ROM has a NOP in its position.
        NOP
        ; Write the integer as text. Divide it by 10 to the power 19, to get a fraction. Then
        ; multiply the fraction 19 times by 10: each time the next digit comes out at the left.
BDGETCNT.write:
        MOVEA.L   LKADR1(A6),A1
        MOVE.W    (A3),D3                       ; sign and exponent
        MOVE.L    fpSigHi(A3),D1
        BNE.S     BDGETCNT.notZero              ; not zero
        MOVE.B    #'0',decSig+1(A1)             ; possible only for FixedDecimal
        BRA.W     BDFIN
BDGETCNT.notZero:
        MOVE.L    fpSigLo(A3),D2
        BCLR      #$F,D3                        ; the sign is in the record
        SUBI.W    #$403E,D3                     ; $403E = the exponent of a 64-bit integer
        BEQ.S     BDGETCNT.divide
BDGETCNT.align:
        LSR.L     #1,D1                         ; move the integer to the right end of D1 and D2
        ROXR.L    #1,D2
        ADDQ.W    #1,D3
        BMI.S     BDGETCNT.align
        ; Divide the integer by 10 to the power 19, $8AC7230489E80000. D4 and D5 get the fraction.
        ; The routine at $01C8CA makes one bit in each step: 1 bit before the binary point and 64
        ; after it.
BDGETCNT.divide:
        MOVE.L    #$8AC72304,D3                 ; high 32 bits
        MOVEA.L   #$89E80000,A2                 ; low 32 bits
        MOVEQ     #65,D0
        BSR.W     Restore
        ; The division removed the last bits. Without a correction, the digits 1000 can become 0999.
        ; Thus add 1 to the last bit. D0 is 0 after the division, and ADDX adds only the carry.
        ADDQ.L    #1,D5
        ADDX.L    D0,D4
        ADDQ.L    #decSig,A1                    ; A1 = length byte of the text
        MOVEA.L   A1,A2                         ; A2 = the characters
        CLR.B     (A2)+                         ; length 0 at the start
        MOVEQ     #19,D6
        ; D0, D4 and D5 are one number of 80 bits. The low byte of D0 gets the digit.
BDGETCNT.nextDigit:
        ADD.L     D5,D5                         ; 2 times
        ADDX.L    D4,D4
        ADDX.W    D0,D0
        MOVE.L    D5,D3                         ; keep it
        MOVE.L    D4,D2
        MOVE.W    D0,D1
        ADD.L     D5,D5                         ; 4 times
        ADDX.L    D4,D4
        ADDX.W    D0,D0
        ADD.L     D5,D5                         ; 8 times
        ADDX.L    D4,D4
        ADDX.W    D0,D0
        ADD.L     D3,D5                         ; 8 times + 2 times
        ADDX.L    D2,D4
        ADDX.W    D1,D0
        ; The text must not start with a zero. For this, the high byte of D0 is not 0 after the
        ; first digit. The OR sets its bit 0 each time, thus the multiplication by 10 cannot make
        ; the byte 0. Thus the text gets each zero after the first digit.
        TST.W     D0
        BEQ.S     BDGETCNT.skip                 ; a zero at the start: no text
        ORI.L     #$130,D0                      ; '0' + the digit, and the mark in the high byte
        MOVE.B    D0,(A2)+
        CLR.B     D0                            ; only the mark stays
        ADDQ.B    #1,(A1)                       ; length
BDGETCNT.skip:
        SUBQ.B    #1,D6
        BNE.S     BDGETCNT.nextDigit
BDFIN:
        ; BDFIN: the exit of B2D for all results.
        ADDA.W    #cvB2DFrame,SP
        BRA.W     POP3                          ; remove 3 addresses and return
