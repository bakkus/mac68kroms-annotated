; _PACK_4_.s
; PACK 4: floating-point arithmetic with the 68881
; $029508-$02A600
;
; This package is the arithmetic of SANE, the Standard Apple Numerics Environment. One trap, _FP68K,
; does all the operations. They calculate, compare, and convert between number formats and to and
; from decimal records. In this ROM, only PACK 5 calls the trap.
;
; The Mac II has a 68881, a chip for floating-point numbers with its own registers, FP0 to FP7. Here
; it calculates, and most arithmetic operations are one instruction of it. The other code of the
; package makes the difference between the 68881 and SANE. SANE has arguments on the stack, extended
; numbers of 10 bytes, a code in each NaN, and halts. The SE calculates with the 68000.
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
; FOD2B it is the format of the destination. For FONEXT, the 2 operands have this format. An
; arithmetic operation that is not in the table for its format gives system error 81.
;
; TWO FORMS OF A NUMBER. An extended number of SANE has 10 bytes. The 68881 reads and writes 12,
; because it has a word without a function after the sign and the exponent. Thus the code puts the
; 10 bytes on the stack from their end to their start, and the last long also fills that word. The
; 68881 has no instruction for the format comp. Comp2X and FromD2B do this conversion.
;
; THE ENVIRONMENT. It is in 2 registers of the 68881, FPCR and FPSR. FPSR has the exception flags,
; and FPCR has the other parts. EGet and ESet change between these registers and the word of SANE:
;
;     bits 14-13  the rounding direction: 0 = to the nearest, 1 = up, 2 = down, 3 = to zero
;     bits 12-8   the exception flags: Inexact, Divide-by-zero, Overflow, Underflow, Invalid
;     bit 7       always 0 here
;     bits 6-5    the precision of results: 0 = extended, 1 = double, 2 = single
;     bits 4-0    the halts, one for each exception, in the same order as the flags
;
; A halt is a call of the procedure whose address is at FPState+2. InitAllPacks writes the address
; of FPException there. The package does not read the word at FPState. The Segment Loader resets the
; 68881 for each new program (VLAUNCHINIT), and this gives the environment its first value.
;
; HOW ARITHMETIC WORKS.
;
;     1. FPBEGIN keeps FPSR and FPCR in D5. It clears FPSR and the halt bits of FPCR. Thus no
;        exception stops the 68881.
;     2. It loads the destination into FP0, if the operation has it as an operand.
;     3. The operation and the format are the index into a table of 8 * 16 entries. Each entry is
;        the offset of the code for them, for example an FADD.D for FOADD with FFDBL.
;     4. Return2Args or Return1Arg writes FP0 to the destination. FOCMP, FOCPX, FOX2Z, FOCLASS and
;        an FOZ2X from extended go to Exit2Args, because this step has no work for them.
;     5. If FOADD, FOSUB, FOMUL, FODIV, FOREM or FOSQRT made a new NaN, the code writes a number
;        into the NaN that tells the operation.
;     6. The code adds the flags from before to the new ones. If the halt bit of a new exception is
;        1, it calls the halt procedure.
;
; FOCMP and FOCPX give their result in the CCR. FOREM also gives the low 7 bits of the quotient in
; D0, with its sign. All other registers of the processor stay. The package does not save FP0 and
; FP1. Thus a program that uses the 68881 directly cannot keep numbers there during a call.
;
; An operation with an odd code goes through a second table. FOD2B, FOB2D, FONEXT, FOSETXCP and
; FOPROCEXIT also do step 6. The others cannot cause an exception, and end near Exit1NoHalt.
;
; DECIMAL NUMBERS. A decimal record has a sign, an exponent, and the digits as text. FOD2B makes an
; integer in FP0 from a maximum of 19 digits. FOB2D makes an integer with the necessary number of
; digits, a maximum of 19, and writes it as text. DBCORE does the other part for them: it multiplies
; or divides by a power of 10. POW10 calculates this power from 2 tables. The powers up to 10^14 and
; 10^27 are accurate in them. For the other ones, the table tells if the value is too small or too
; large.
;
; FAULTS. _PACK_4_, ESet, SetExp, GetHexits, DBCORE, PTMUL and PutHexits have faults.

        DC.L      $C00010F8,$000000A4

;---------------------------------------------------------------------------------------------------
; _PACK_4_                                                                                  $029510
;
; The start of the resource 'PACK' 4. The trap _FP68K (_Pack4) comes here. Other names for it are
; the Standard Apple Numerics Environment (SANE) and the Floating-Point Arithmetic Package.
;
; In the Mac II the 68881 calculates. Most arithmetic operations are one instruction of it. The code
; around it gives the result the form of SANE: extended numbers of 10 bytes, the codes in a NaN, the
; exception flags and the halts. The SE has a version of this package without a coprocessor.
;
; The environment of SANE is in the 68881: FPCR has the halts, the precision and the rounding, and
; FPSR has the exception flags. EGet and ESet change between the 2 forms. Only the address of the
; halt procedure is in low memory, at FPState+2. The package does not use the word at FPState.
;
; The package does not save FP0 and FP1. A program that uses the 68881 directly must not keep
; numbers there across a call.
;
; There are faults in 5 operations: see at FOCLASS ($029AEE), FOCPYSGN (CopySign), FOB2D (B2D),
; FONEXT ($029E44) and FOD2B ($02A0F0). The 2 decimal conversions also have an error for the
; rounding up, down and to zero (DBCORE).
;
; In:    (SP).L    return address
;        4(SP).W   operation word, for example FFEXT+FOADD
;        6(SP).L   address of the destination, or of the only operand
;        $A(SP).L  address of the source, for an operation with 2 addresses
;        $E(SP).L  address of the format of the text, only for FOB2D
; Out:   the result, at the address of the destination
;        CCR   result of a comparison: Z = equal, C and N and X = less, V = not comparable (a NaN),
;              none = more. It has no meaning after the other operations
;        D0.W  only for FOREM: the low 7 bits of the quotient, with its sign
; Uses:  FP0, FP1, CCR, D0 after FOREM, and what the halt procedure changes
; Apple: Toolbox/SANE/FP881Ctrl.a:72-336
;        Toolbox/SANE/FP881Arith.a:62-791 (the operations)
; Doc:   MC68881/MC68882 User's Manual, 6.1 (the exceptions)
; Map:   _PACK_4_
;---------------------------------------------------------------------------------------------------
_PACK_4_:
        BRA.S     FPBEGIN
        DC.W      0                             ; flags
        DC.L      'PACK'                        ; resource type
        DC.W      4                             ; resource ID
        DC.B      $00,$06                       ; version 6
FPBEGIN:
        LINK.W    A6,#-fpCount                  ; space for the number of bytes to remove at the end
        MOVEM.L   D0-D1/D5/A0-A1,-(SP)
        ; Keep the environment of the caller in D5: the high word is the low word of FPSR, the low
        ; word is that of FPCR.
        FMOVE.L   FPSR,D5
        MOVEQ     #0,D1
        SWAP      D5
        FMOVE.L   FPCR,D0
        MOVE.W    D0,D5                         ; no halts, and default modes: FPCR stays
        BEQ.S     _PACK_4_.noHalts
        MOVE.B    D5,D1                         ; the halts are in the high byte
        FMOVE.L   D1,FPCR                       ; the same modes, but no exception stops the 68881
        MOVEQ     #0,D1
_PACK_4_.noHalts:
        MOVE.W    fpOpWord(A6),D0
        BTST      D1,D0                         ; D1 = 0: an odd code is not arithmetic
        BNE.W     _PACK_4_.NonArith
        FMOVE.L   D1,FPSR                       ; clear the flags. The end adds the old flags again
        ANDI.W    #fpArithMask,D0
        CMPI.B    #FOZ2X,D0
        BLT.S     _PACK_4_.twoOps               ; FOADD to FOREM: 2 operands
        CMPI.B    #FOSQRT,D0
        BLT.S     _PACK_4_.convert              ; FOZ2X, FOX2Z
        CMPI.B    #FOCLASS,D0
        BEQ.S     _PACK_4_.index                ; it reads its operands itself
        BRA.S     _PACK_4_.oneOp                ; FOSQRT to FOLOGB: load only the destination
_PACK_4_.convert:
        MOVEA.L   LKADR2(A6),A0
        MOVEA.L   LKADR1(A6),A1
        BRA.S     _PACK_4_.index
_PACK_4_.twoOps:
        MOVEA.L   LKADR2(A6),A0                 ; A0 = address of the source
_PACK_4_.oneOp:
        MOVEA.L   LKADR1(A6),A1                 ; A1 = address of the destination
        ; Load the destination into FP0. A number of SANE has 10 bytes, and one of the 68881 has 12.
        ; Its second word has no meaning. Thus the code pushes the 10 bytes from their end, and the
        ; last long is the first 4 bytes of the number. Its low word is junk, and falls on that
        ; second word.
        ; All operations with an extended source do the same.
        ADDQ.L    #6,A1
        MOVE.L    (A1),-(SP)
        MOVE.L    -(A1),-(SP)
        SUBQ.L    #2,A1
        MOVE.L    (A1),-(SP)
        FMOVE.X   (SP)+,FP0
        ; D1 = index into the table: bits 1 to 4 = the operation, bits 5 to 7 = the format.
_PACK_4_.index:
        MOVE.B    D0,D1
        LSR.W     #6,D0                         ; bits 11 to 13 of the operation word go to bits 5 to 7
        OR.B      D0,D1
_PACK_4_.ArithOp:
        MOVE.W    _PACK_4_.ArithTab(PC,D1.W),D1
        JMP       _PACK_4_.ArithOp(PC,D1.W)
        ; The arithmetic operations, one row for each format. The format is that of the source, for
        ; FOX2Z that of the destination.
_PACK_4_.ArithTab:
        DC.W      _PACK_4_.addExt-_PACK_4_.ArithOp ; format FFEXT, extended: FOADD
        DC.W      _PACK_4_.subExt-_PACK_4_.ArithOp ; FOSUB
        DC.W      _PACK_4_.mulExt-_PACK_4_.ArithOp ; FOMUL
        DC.W      _PACK_4_.divExt-_PACK_4_.ArithOp ; FODIV
        DC.W      _PACK_4_.cmpExt-_PACK_4_.ArithOp ; FOCMP
        DC.W      _PACK_4_.cpxExt-_PACK_4_.ArithOp ; FOCPX
        DC.W      _PACK_4_.remExt-_PACK_4_.ArithOp ; FOREM
        DC.W      _PACK_4_.CVTE2ext-_PACK_4_.ArithOp ; FOZ2X
        DC.W      _PACK_4_.CVTE2ext-_PACK_4_.ArithOp ; FOX2Z
        DC.W      _PACK_4_.SQRText-_PACK_4_.ArithOp ; FOSQRT
        DC.W      _PACK_4_.RINText-_PACK_4_.ArithOp ; FORTI
        DC.W      _PACK_4_.TINText-_PACK_4_.ArithOp ; FOTTI
        DC.W      _PACK_4_.SCALBext-_PACK_4_.ArithOp ; FOSCALB
        DC.W      _PACK_4_.LOGBexT-_PACK_4_.ArithOp ; FOLOGB
        DC.W      _PACK_4_.classExt-_PACK_4_.ArithOp ; FOCLASS
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.addDbl-_PACK_4_.ArithOp ; format FFDBL, double: FOADD
        DC.W      _PACK_4_.subDbl-_PACK_4_.ArithOp ; FOSUB
        DC.W      _PACK_4_.mulDbl-_PACK_4_.ArithOp ; FOMUL
        DC.W      _PACK_4_.divDbl-_PACK_4_.ArithOp ; FODIV
        DC.W      _PACK_4_.cmpDbl-_PACK_4_.ArithOp ; FOCMP
        DC.W      _PACK_4_.cpxDbl-_PACK_4_.ArithOp ; FOCPX
        DC.W      _PACK_4_.remDbl-_PACK_4_.ArithOp ; FOREM
        DC.W      _PACK_4_.CVTdbl2E-_PACK_4_.ArithOp ; FOZ2X
        DC.W      _PACK_4_.CVTE2dbl-_PACK_4_.ArithOp ; FOX2Z
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.classDbl-_PACK_4_.ArithOp ; FOCLASS
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.addSgl-_PACK_4_.ArithOp ; format FFSGL, single: FOADD
        DC.W      _PACK_4_.subSgl-_PACK_4_.ArithOp ; FOSUB
        DC.W      _PACK_4_.mulSgl-_PACK_4_.ArithOp ; FOMUL
        DC.W      _PACK_4_.divSgl-_PACK_4_.ArithOp ; FODIV
        DC.W      _PACK_4_.cmpSgl-_PACK_4_.ArithOp ; FOCMP
        DC.W      _PACK_4_.cpxSgl-_PACK_4_.ArithOp ; FOCPX
        DC.W      _PACK_4_.remSgl-_PACK_4_.ArithOp ; FOREM
        DC.W      _PACK_4_.CVTsgl2E-_PACK_4_.ArithOp ; FOZ2X
        DC.W      _PACK_4_.CVTE2sgl-_PACK_4_.ArithOp ; FOX2Z
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.classSgl-_PACK_4_.ArithOp ; FOCLASS
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp ; format not used
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.addInt-_PACK_4_.ArithOp ; format FFINT, 16-bit integer: FOADD
        DC.W      _PACK_4_.subInt-_PACK_4_.ArithOp ; FOSUB
        DC.W      _PACK_4_.mulInt-_PACK_4_.ArithOp ; FOMUL
        DC.W      _PACK_4_.divInt-_PACK_4_.ArithOp ; FODIV
        DC.W      _PACK_4_.cmpInt-_PACK_4_.ArithOp ; FOCMP
        DC.W      _PACK_4_.cpxInt-_PACK_4_.ArithOp ; FOCPX
        DC.W      _PACK_4_.remInt-_PACK_4_.ArithOp ; FOREM
        DC.W      _PACK_4_.CVTint2E-_PACK_4_.ArithOp ; FOZ2X
        DC.W      _PACK_4_.CVTE2int-_PACK_4_.ArithOp ; FOX2Z
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.SCALBext-_PACK_4_.ArithOp ; FOSCALB
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.addLong-_PACK_4_.ArithOp ; format FFLNG, 32-bit integer: FOADD
        DC.W      _PACK_4_.subLong-_PACK_4_.ArithOp ; FOSUB
        DC.W      _PACK_4_.mulLong-_PACK_4_.ArithOp ; FOMUL
        DC.W      _PACK_4_.divLong-_PACK_4_.ArithOp ; FODIV
        DC.W      _PACK_4_.cmpLong-_PACK_4_.ArithOp ; FOCMP
        DC.W      _PACK_4_.cpxLong-_PACK_4_.ArithOp ; FOCPX
        DC.W      _PACK_4_.remLong-_PACK_4_.ArithOp ; FOREM
        DC.W      _PACK_4_.CVTlong2E-_PACK_4_.ArithOp ; FOZ2X
        DC.W      _PACK_4_.CVTE2long-_PACK_4_.ArithOp ; FOX2Z
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.addComp-_PACK_4_.ArithOp ; format FFCOMP, 64-bit integer: FOADD
        DC.W      _PACK_4_.subComp-_PACK_4_.ArithOp ; FOSUB
        DC.W      _PACK_4_.mulComp-_PACK_4_.ArithOp ; FOMUL
        DC.W      _PACK_4_.divComp-_PACK_4_.ArithOp ; FODIV
        DC.W      _PACK_4_.cmpComp-_PACK_4_.ArithOp ; FOCMP
        DC.W      _PACK_4_.cpxComp-_PACK_4_.ArithOp ; FOCPX
        DC.W      _PACK_4_.remComp-_PACK_4_.ArithOp ; FOREM
        DC.W      _PACK_4_.CVTcomp2E-_PACK_4_.ArithOp ; FOZ2X
        DC.W      _PACK_4_.CVTE2comp-_PACK_4_.ArithOp ; FOX2Z
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.classComp-_PACK_4_.ArithOp ; FOCLASS
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp ; format not used
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.ArithOp
_PACK_4_.NonArith:
        MOVE.W    D0,D1                         ; NextAfter must have it
        ANDI.W    #fpOpMask,D0
_PACK_4_.NAop:
        MOVE.W    _PACK_4_.NATab(PC,D0.W),D0
        JMP       _PACK_4_.NAop(PC,D0.W)
        ; The operations with an odd code. The 68881 has no instructions for most of them.
_PACK_4_.NATab:
        DC.W      SetEnv-_PACK_4_.NAop          ; FOSETENV
        DC.W      GetEnv-_PACK_4_.NAop          ; FOGETENV
        DC.W      SetHv-_PACK_4_.NAop           ; FOSETHV
        DC.W      GetHv-_PACK_4_.NAop           ; FOGETHV
        DC.W      D2B-_PACK_4_.NAop             ; FOD2B
        DC.W      B2D-_PACK_4_.NAop             ; FOB2D
        DC.W      Negate-_PACK_4_.NAop          ; FONEG
        DC.W      Abs-_PACK_4_.NAop             ; FOABS
        DC.W      CopySign-_PACK_4_.NAop        ; FOCPYSGN
        DC.W      NextAfter-_PACK_4_.NAop       ; FONEXT
        DC.W      SetExp-_PACK_4_.NAop          ; FOSETXCP
        DC.W      ProcEnt-_PACK_4_.NAop         ; FOPROCENTRY
        DC.W      ProcEx-_PACK_4_.NAop          ; FOPROCEXIT
        DC.W      TestExp-_PACK_4_.NAop         ; FOTESTXCP
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.NAop
        DC.W      _PACK_4_.UnknownOp-_PACK_4_.NAop
_PACK_4_.UnknownOp:
        MOVEQ     #$51,D0                       ; system error 81: an operation that is not there
        _SysError
        ; FOADD: destination + source.
_PACK_4_.addExt:
        ADDQ.L    #6,A0
        MOVE.L    (A0),-(SP)
        MOVE.L    -(A0),-(SP)
        SUBQ.L    #2,A0
        MOVE.L    (A0),-(SP)
        FADD.X    (SP)+,FP0
        BRA.W     Return2Args
_PACK_4_.addDbl:
        FADD.D    (A0),FP0
        BRA.W     Return2Args
_PACK_4_.addSgl:
        FADD.S    (A0),FP0
        BRA.W     Return2Args
_PACK_4_.addInt:
        FADD.W    (A0),FP0
        BRA.W     Return2Args
_PACK_4_.addLong:
        FADD.L    (A0),FP0
        BRA.W     Return2Args
_PACK_4_.addComp:
        BSR.W     Comp2X                        ; FP1 = the source
        FADD.X    FP1,FP0
        BRA.W     Return2Args
        ; FOSUB: destination - source.
_PACK_4_.subExt:
        ADDQ.L    #6,A0
        MOVE.L    (A0),-(SP)
        MOVE.L    -(A0),-(SP)
        SUBQ.L    #2,A0
        MOVE.L    (A0),-(SP)
        FSUB.X    (SP)+,FP0
        BRA.W     Return2Args
_PACK_4_.subDbl:
        FSUB.D    (A0),FP0
        BRA.W     Return2Args
_PACK_4_.subSgl:
        FSUB.S    (A0),FP0
        BRA.W     Return2Args
_PACK_4_.subInt:
        FSUB.W    (A0),FP0
        BRA.W     Return2Args
_PACK_4_.subLong:
        FSUB.L    (A0),FP0
        BRA.W     Return2Args
_PACK_4_.subComp:
        BSR.W     Comp2X                        ; FP1 = the source
        FSUB.X    FP1,FP0
        BRA.W     Return2Args
        ; FOMUL: destination * source.
_PACK_4_.mulExt:
        ADDQ.L    #6,A0
        MOVE.L    (A0),-(SP)
        MOVE.L    -(A0),-(SP)
        SUBQ.L    #2,A0
        MOVE.L    (A0),-(SP)
        FMUL.X    (SP)+,FP0
        BRA.W     Return2Args
_PACK_4_.mulDbl:
        FMUL.D    (A0),FP0
        BRA.W     Return2Args
_PACK_4_.mulSgl:
        FMUL.S    (A0),FP0
        BRA.W     Return2Args
_PACK_4_.mulInt:
        FMUL.W    (A0),FP0
        BRA.W     Return2Args
_PACK_4_.mulLong:
        FMUL.L    (A0),FP0
        BRA.W     Return2Args
_PACK_4_.mulComp:
        BSR.W     Comp2X                        ; FP1 = the source
        FMUL.X    FP1,FP0
        BRA.W     Return2Args
        ; FODIV: destination / source.
_PACK_4_.divExt:
        ADDQ.L    #6,A0
        MOVE.L    (A0),-(SP)
        MOVE.L    -(A0),-(SP)
        SUBQ.L    #2,A0
        MOVE.L    (A0),-(SP)
        FDIV.X    (SP)+,FP0
        BRA.W     Return2Args
_PACK_4_.divDbl:
        FDIV.D    (A0),FP0
        BRA.W     Return2Args
_PACK_4_.divSgl:
        FDIV.S    (A0),FP0
        BRA.W     Return2Args
_PACK_4_.divInt:
        FDIV.W    (A0),FP0
        BRA.W     Return2Args
_PACK_4_.divLong:
        FDIV.L    (A0),FP0
        BRA.W     Return2Args
_PACK_4_.divComp:
        BSR.W     Comp2X                        ; FP1 = the source
        FDIV.X    FP1,FP0
        BRA.W     Return2Args
        ; FOCMP: compares the destination with the source. A1 = the value of CCR for the caller.
_PACK_4_.cmpExt:
        ADDQ.L    #6,A0
        MOVE.L    (A0),-(SP)
        MOVE.L    -(A0),-(SP)
        SUBQ.L    #2,A0
        MOVE.L    (A0),-(SP)
        FCMP.X    (SP)+,FP0
        BRA.S     _PACK_4_.CompareCtnd
_PACK_4_.cmpDbl:
        FCMP.D    (A0),FP0
        BRA.S     _PACK_4_.CompareCtnd
_PACK_4_.cmpSgl:
        FCMP.S    (A0),FP0
        BRA.S     _PACK_4_.CompareCtnd
_PACK_4_.cmpInt:
        FCMP.W    (A0),FP0
        BRA.S     _PACK_4_.CompareCtnd
_PACK_4_.cmpLong:
        FCMP.L    (A0),FP0
        BRA.S     _PACK_4_.CompareCtnd
_PACK_4_.cmpComp:
        BSR.W     Comp2X                        ; FP1 = the source
        FCMP.X    FP1,FP0
        ; First test for 'equal': for 2 zeros or infinities the 68881 can set Z and N.
_PACK_4_.CompareCtnd:
        FBNE    _PACK_4_.notEqual
        MOVEA.W   #fpEqual,A1
        BRA.W     Exit2Args
_PACK_4_.notEqual:
        FBUGE   _PACK_4_.notLess                ; not less: more, or a NaN
        MOVEA.W   #fpLess,A1
        BRA.W     Exit2Args
_PACK_4_.notLess:
        FBULE   _PACK_4_.unordered              ; not more: a NaN
        SUBA.W    A1,A1                         ; 0 = fpGreater
        BRA.W     Exit2Args
_PACK_4_.unordered:
        MOVEA.W   #fpUnordered,A1
        BRA.W     Exit2Args
        ; FOCPX: the same comparison, but a NaN sets the flag Invalid. The trick is FBST, a branch
        ;        that always goes. It is one of the conditions that set Invalid if the comparison
        ;        had a NaN. The other branches here do not.
_PACK_4_.cpxExt:
        ADDQ.L    #6,A0
        MOVE.L    (A0),-(SP)
        MOVE.L    -(A0),-(SP)
        SUBQ.L    #2,A0
        MOVE.L    (A0),-(SP)
        FCMP.X    (SP)+,FP0
        FBST    _PACK_4_.CompareCtnd
_PACK_4_.cpxDbl:
        FCMP.D    (A0),FP0
        FBST    _PACK_4_.CompareCtnd
_PACK_4_.cpxSgl:
        FCMP.S    (A0),FP0
        FBST    _PACK_4_.CompareCtnd
_PACK_4_.cpxInt:
        FCMP.W    (A0),FP0
        FBST    _PACK_4_.CompareCtnd
_PACK_4_.cpxLong:
        FCMP.L    (A0),FP0
        FBST    _PACK_4_.CompareCtnd
_PACK_4_.cpxComp:
        BSR.W     Comp2X                        ; FP1 = the source
        FCMP.X    FP1,FP0
        FBST    _PACK_4_.CompareCtnd
        ; FOREM: the remainder of destination / source. The quotient is the nearest integer.
_PACK_4_.remExt:
        ADDQ.L    #6,A0
        MOVE.L    (A0),-(SP)
        MOVE.L    -(A0),-(SP)
        SUBQ.L    #2,A0
        MOVE.L    (A0),-(SP)
        FREM.X    (SP)+,FP0
        BRA.S     _PACK_4_.MoveQuot
_PACK_4_.remDbl:
        FREM.D    (A0),FP0
        BRA.S     _PACK_4_.MoveQuot
_PACK_4_.remSgl:
        FREM.S    (A0),FP0
        BRA.S     _PACK_4_.MoveQuot
_PACK_4_.remInt:
        FREM.W    (A0),FP0
        BRA.S     _PACK_4_.MoveQuot
_PACK_4_.remLong:
        FREM.L    (A0),FP0
        BRA.S     _PACK_4_.MoveQuot
_PACK_4_.remComp:
        BSR.W     Comp2X                        ; FP1 = the source
        FREM.X    FP1,FP0
_PACK_4_.MoveQuot:
        FMOVE.L   FPSR,D0                       ; bits 16 to 23 = the sign of the quotient and its low 7 bits
        SWAP      D0
        BCLR      #7,D0                         ; the sign
        BEQ.S     _PACK_4_.positive             ; positive
        NEG.B     D0
_PACK_4_.positive:
        EXT.W     D0
        MOVE.L    D0,-fpSavedD0(A6)             ; the caller gets it in D0
        BRA.W     Return2Args
        ; FOZ2X from extended and FOX2Z to extended: a copy.
_PACK_4_.CVTE2ext:
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.W    (A0),(A1)
        BRA.W     Exit2Args
        ; FOZ2X: other formats to extended.
_PACK_4_.CVTdbl2E:
        FMOVE.D   (A0),FP0
        BRA.W     Return2Args
_PACK_4_.CVTsgl2E:
        FMOVE.S   (A0),FP0
        BRA.W     Return2Args
_PACK_4_.CVTint2E:
        FMOVE.W   (A0),FP0
        BRA.W     Return2Args
_PACK_4_.CVTlong2E:
        FMOVE.L   (A0),FP0
        BRA.W     Return2Args
_PACK_4_.CVTcomp2E:
        BSR.W     Comp2X                        ; FP1 = the source
        FMOVE.X   FP1,FP0
        BRA.W     Return2Args
        ; FOX2Z: extended to other formats. The store instruction rounds.
_PACK_4_.CVTE2dbl:
        ADDQ.L    #6,A0                         ; A1 = the destination
        MOVE.L    (A0),-(SP)
        MOVE.L    -(A0),-(SP)
        SUBQ.L    #2,A0
        MOVE.L    (A0),-(SP)
        FMOVE.X   (SP)+,FP0
        FMOVE.D   FP0,(A1)
        BRA.W     Exit2Args
_PACK_4_.CVTE2sgl:
        ADDQ.L    #6,A0
        MOVE.L    (A0),-(SP)
        MOVE.L    -(A0),-(SP)
        SUBQ.L    #2,A0
        MOVE.L    (A0),-(SP)
        FMOVE.X   (SP)+,FP0
        FMOVE.S   FP0,(A1)
        BRA.W     Exit2Args
_PACK_4_.CVTE2int:
        ADDQ.L    #6,A0
        MOVE.L    (A0),-(SP)
        MOVE.L    -(A0),-(SP)
        SUBQ.L    #2,A0
        MOVE.L    (A0),-(SP)
        FMOVE.X   (SP)+,FP0
        FMOVE.W   FP0,(A1)                      ; a number that does not fit sets OPERR
        FMOVE.L   FPSR,D0                       ; also a NaN or infinity
        BTST      #fpsrOperr,D0
        BEQ.S     _PACK_4_.intDone              ; the number fits
        ; SANE has only one result for all these: the smallest integer. The 68881 stores the largest
        ; one for a large positive number, and the first bits of a NaN. Inexact goes off.
        MOVE.W    #-$8000,(A1)
        BCLR      #fpsrInexact,D0
        FMOVE.L   D0,FPSR
_PACK_4_.intDone:
        BRA.W     Exit2Args
_PACK_4_.CVTE2long:
        ADDQ.L    #6,A0
        MOVE.L    (A0),-(SP)
        MOVE.L    -(A0),-(SP)
        SUBQ.L    #2,A0
        MOVE.L    (A0),-(SP)
        FMOVE.X   (SP)+,FP0
        FMOVE.L   FP0,(A1)
        FMOVE.L   FPSR,D0
        BTST      #fpsrOperr,D0
        BEQ.S     _PACK_4_.longDone             ; the number fits
        MOVE.L    #-$80000000,(A1)              ; as for the 16-bit integer
        BCLR      #fpsrInexact,D0
        FMOVE.L   D0,FPSR
_PACK_4_.longDone:
        BRA.W     Exit2Args
        ; The format comp is an integer of 64 bits, which the 68881 does not have.
_PACK_4_.CVTE2comp:
        ADDQ.L    #6,A0
        MOVE.L    (A0),-(SP)
        MOVE.L    -(A0),-(SP)
        SUBQ.L    #2,A0
        MOVE.L    (A0),-(SP)
        FMOVE.X   (SP)+,FP0
        FBOR    FromD2B                         ; not a NaN
        BRA.S     _PACK_4_.NaNInput
FromD2B:
        ; FP0 to comp, also for D2B. The value of $8000000000000000 is the NaN of this format.
        FINT.X    FP0,FP0                       ; an integer
        FGETEXP.X FP0,FP1                       ; FP1 = the exponent
        FSUB.W    #$3E,FP1                      ; minus 62
        FBOLE   _PACK_4_.fits                   ; less than 2^63
        BRA.S     _PACK_4_.NaNCreated           ; too large, infinity, or a NaN from D2B
_PACK_4_.fits:
        MOVEA.L   D2,A0                         ; keep D2 in A0
        FMOVE.X   FP0,-(SP)                     ; the 64 bits of the significand
        FMOVE.W   FP1,D2
        ADDQ.L    #4,SP                         ; not the exponent
        NEG.W     D2                            ; 62 - exponent
        MOVE.L    (SP)+,D1
        MOVE.L    (SP)+,D0
        ; The significand has the bit for 2^exponent at its left end. Move it to the right by 63 -
        ; exponent.
_PACK_4_.shift:
        LSR.L     #1,D1
        ROXR.L    #1,D0
        DBF       D2,_PACK_4_.shift
        MOVE.L    A0,D2
        FTST.X    FP0
        FBOGE   _PACK_4_.Deliver
        NEG.L     D0                            ; a negative number: change the sign of the 64 bits
        NEGX.L    D1
_PACK_4_.Deliver:
        MOVE.L    D1,(A1)+
        MOVE.L    D0,(A1)
        BRA.W     Exit2Args
_PACK_4_.NaNCreated:
        FMOVE.L   FPSR,D0                       ; the flag Invalid on, and Inexact off
        BSET      #fpsrInvalid,D0
        BCLR      #fpsrInexact,D0
        FMOVE.L   D0,FPSR
_PACK_4_.NaNInput:
        MOVEQ     #0,D0
        MOVEQ     #1,D1
        ROR.L     #1,D1                         ; $80000000
        BRA.S     _PACK_4_.Deliver
        ; FOSQRT, FORTI (round to an integer) and FOTTI (remove the fraction).
_PACK_4_.SQRText:
        FSQRT.X   FP0,FP0
        BRA.W     Return1Arg
_PACK_4_.RINText:
        FINT.X    FP0,FP0
        BRA.W     Return1Arg
_PACK_4_.TINText:
        FINTRZ.X  FP0,FP0
        BRA.W     Return1Arg
        ; FOSCALB: destination * 2^n, where the source is a 16-bit integer n. The code adds n to the
        ;          exponent of the number. The instruction FSCALE does not operate correctly near
        ;          the limits in the first 68881 chips (mask A93N): it gives 0 or infinity too early
        ;          (FP881Arith.a:636-647).
_PACK_4_.SCALBext:
        FBEQ    Return2Args                     ; zero stays
        FBUN    Return2Args                     ; a NaN stays
        MOVEA.L   LKADR2(A6),A0
        BFEXTU    (A1){1:15},D0                 ; D0 = the exponent
        CMPI.W    #fpMaxExp,D0
        BEQ.W     Return2Args                   ; infinity stays
        MOVE.W    (A0),D1                       ; n
        EXT.L     D1
        ADD.L     D1,D0
        BLE.S     _PACK_4_.SumTooSmall          ; the result is possibly a denormal number, or 0
        CMPI.L    #fpMaxExp,D0
        BGE.S     _PACK_4_.SumTooBig            ; possibly an overflow
        ADDQ.L    #6,A1
        MOVE.L    (A1),-(SP)
        MOVE.L    -(A1),-(SP)
        SUBQ.L    #2,A1
        MOVE.L    (A1),-(SP)
        BFINS     D0,(SP){1:15}                 ; the new exponent
        FMOVE.X   (SP)+,FP0
        BRA.W     Return2Args
        ; An overflow: take the largest exponent and multiply by 2. The 68881 then makes
        ; infinity or the largest number, by the rounding, and sets the flags. A number with the
        ; exponent 0 can come here too, and is then correct.
_PACK_4_.SumTooBig:
        FMOVEM.X  FP0,-(SP)
        MOVE.W    #$7FFE,D0
        BFINS     D0,(SP){1:15}
        FMOVEM.X  (SP)+,FP0
        FADD.X    FP0,FP0                       ; * 2
        BRA.W     Return2Args
        ; An underflow. D0 = the new exponent, but not less than -65: all smaller results are the
        ; same. Make the single number 2^D0, give the significand the exponent 0, and multiply. The
        ; 68881 rounds only one time.
_PACK_4_.SumTooSmall:
        FMOVEM.X  FP0,-(SP)
        CMPI.W    #-$41,D0
        BGE.S     _PACK_4_.limited
        MOVEQ     #-$41,D0
_PACK_4_.limited:
        ADDI.L    #$7F,D0                       ; + the bias of a single number
        LSL.W     #7,D0                         ; to bits 23 to 30
        SWAP      D0
        FMOVE.S   D0,FP0
        BFCLR     (SP){1:15}                    ; the exponent 0
        FMUL.X    (SP)+,FP0
        BRA.W     Return2Args
        ; FOLOGB: the binary exponent of the number.
_PACK_4_.LOGBexT:
        FBNE    _PACK_4_.notZero                ; not zero
        FLOG2.X   FP0,FP0                       ; log2(0) = -infinity, with the flag Divide-by-zero
        BRA.W     Return1Arg
_PACK_4_.notZero:
        FMOVE.L   FPSR,D0
        BTST      #fpsrInf,D0
        BEQ.S     _PACK_4_.finite
        FABS.X    FP0,FP0                       ; infinity, also for -infinity
        BRA.W     Return1Arg
_PACK_4_.finite:
        FGETEXP.X FP0,FP0
        BRA.W     Return1Arg
        ; FOCLASS: the class of the source as an integer, FCSNAN to FCDENORM. It is negative for a
        ;          negative number. D1 = the exponent, to find a denormal number. A fault: the FMOVE
        ;          of a signaling NaN sets the flag Invalid, and can start a halt.
_PACK_4_.classExt:
        MOVEA.L   LKADR2(A6),A0
        MOVEA.L   LKADR1(A6),A1
        ADDQ.L    #6,A0
        MOVE.L    (A0),-(SP)
        MOVE.L    -(A0),-(SP)
        SUBQ.L    #2,A0
        MOVE.L    (A0),-(SP)
        FMOVE.X   (SP)+,FP0
        BFEXTU    (A0){1:16},D1                 ; the exponent, and the first bit of the significand
        BRA.S     _PACK_4_.TestIt
_PACK_4_.classDbl:
        MOVEA.L   LKADR2(A6),A0
        MOVEA.L   LKADR1(A6),A1
        FMOVE.D   (A0),FP0
        BFEXTU    (A0){1:11},D1
        BRA.S     _PACK_4_.TestIt
_PACK_4_.classSgl:
        MOVEA.L   LKADR2(A6),A0
        MOVEA.L   LKADR1(A6),A1
        FMOVE.S   (A0),FP0
        BFEXTU    (A0){1:8},D1
        BRA.S     _PACK_4_.TestIt
_PACK_4_.classComp:
        MOVEA.L   LKADR2(A6),A0
        MOVEA.L   LKADR1(A6),A1
        BSR.S     Comp2X
        FMOVE.X   FP1,FP0
        MOVEQ     #-1,D1                        ; an integer is never denormal
_PACK_4_.TestIt:
        FMOVE.L   FPSR,D0
        BTST      #fpsrZero,D0
        BEQ.S     _PACK_4_.notZero2
        MOVEQ     #FCZERO,D1
        BRA.S     _PACK_4_.SignCheck
_PACK_4_.notZero2:
        BTST      #fpsrInf,D0
        BEQ.S     _PACK_4_.notInf
        MOVEQ     #FCINF,D1
        BRA.S     _PACK_4_.SignCheck
_PACK_4_.notInf:
        BTST      #fpsrNaN,D0
        BEQ.S     _PACK_4_.number               ; a number
        ; A signaling NaN sets bit 14 (SNAN) of FPSR. But the code reads FPCR, not FPSR. There, bit
        ; 14 is the permission for this exception, which $029536 cleared. Thus the result is always
        ; FCQNAN, and never FCSNAN.
        FMOVE.L   FPCR,D1
        BTST      #fpsrSNaN,D1
        BEQ.S     _PACK_4_.quiet                ; always
        MOVEQ     #FCSNAN,D1
        BRA.S     _PACK_4_.SignCheck
_PACK_4_.quiet:
        MOVEQ     #FCQNAN,D1
        BRA.S     _PACK_4_.SignCheck
_PACK_4_.number:
        TST.W     D1                            ; the exponent is not 0
        BNE.S     _PACK_4_.normal
        MOVEQ     #FCDENORM,D1
        BRA.S     _PACK_4_.SignCheck
_PACK_4_.normal:
        MOVEQ     #FCNORM,D1
_PACK_4_.SignCheck:
        BTST      #fpsrNeg,D0
        BEQ.S     _PACK_4_.storeClass
        NEG.W     D1
_PACK_4_.storeClass:
        MOVE.W    D1,(A1)
        BRA.S     Exit2Args

;---------------------------------------------------------------------------------------------------
; Comp2X                                                                                    $029B16
;
; Changes an integer of 64 bits (FFCOMP) into an extended number in FP1. The 68881 does not have
; this format. The absolute value of the integer becomes the significand, with the exponent 63. The
; 68881 moves the first 1 bit of it to the left end.
;
; The code after this routine is the end of all arithmetic operations, the part for a halt, and the
; table of the NaN codes.
;
; In:    A0.L  address of the integer
; Out:   FP1   the number. $8000000000000000 gives a NaN
; Uses:  D1, FP1
; Name:  Apple, FP881Arith.a:799
; Apple: Toolbox/SANE/FP881Arith.a:799-835 (Comp2X)
;        Toolbox/SANE/FP881Arith.a:841-977 (the end)
;---------------------------------------------------------------------------------------------------
Comp2X:
        TST.L     (A0)
        BPL.S     Comp2X.positive               ; positive
        ; A negative number: 0 - number, on the stack. SUBX cannot subtract a register from memory,
        ; thus the code makes 0 or -1 from X, and subtracts the high part from it.
        CLR.L     -(SP)
        MOVE.L    4(A0),D1                      ; the low part
        SUB.L     D1,(SP)
        ROXR.L    #1,D1                         ; X, the borrow, goes into the sign bit
        SMI       D1                            ; $FF = there was a borrow
        BFEXTS    D1{24:8},D1                   ; -1, or 0
        MOVE.L    D1,-(SP)
        MOVE.L    (A0),D1                       ; the high part
        SUB.L     D1,(SP)
        BPL.S     Comp2X.negative               ; the largest negative number stays negative: it is the NaN of this format
        CLR.L     4(SP)
        MOVE.L    #$40000000+NANCOMP<<16,(SP)   ; a quiet NaN with the code NANCOMP
        MOVE.L    #fpMaxExp<<16,-(SP)
        BRA.S     Comp2X.load
Comp2X.negative:
        MOVE.L    #$C03E0000,-(SP)              ; the sign, and the exponent 63 with its bias
        BRA.S     Comp2X.load
Comp2X.positive:
        MOVE.L    4(A0),-(SP)
        MOVE.L    (A0),-(SP)
        MOVE.L    #$403E0000,-(SP)              ; the exponent 63 with its bias
Comp2X.load:
        FMOVE.X   (SP)+,FP1
        RTS
Exit1Arg:
        ; The ends of the operations. D0 = the bytes to remove: the word at fpCount, the frame link,
        ; the return address, the operation word, and the addresses without the last one. The return
        ; address goes to the position of the last one: A0 = this position.
        ; Exit: there is no result to store. Return: FP0 is the result, and A1 its address.
        MOVEQ     #STKREM1,D0
        LEA       LKADR1(A6),A0
        BRA.S     Comp2X.Exit2
Exit2Args:
        MOVEQ     #STKREM2,D0
        LEA       LKADR2(A6),A0
        BRA.S     Comp2X.Exit2
Exit3Args:
        MOVEQ     #STKREM3,D0
        LEA       LKADR3(A6),A0
        BRA.S     Comp2X.Exit2
Return1Arg:
        MOVEQ     #STKREM1,D0
        LEA       LKADR1(A6),A0
        BRA.S     Comp2X.Exit
        ; No code comes here. Apple's source has this entry too, for an operation with 3 addresses
        ; and a result in FP0. The only one with 3 addresses is B2D, and it uses Exit3Args.
Return3Args:
        MOVEQ     #STKREM3,D0
        LEA       LKADR3(A6),A0
        BRA.S     Comp2X.Exit
Return2Args:
        MOVEQ     #STKREM2,D0
        LEA       LKADR2(A6),A0
Comp2X.Exit:
        FMOVEM.X  FP0,-(SP)                     ; FMOVEM does not round, and sets no flags
        MOVE.W    (SP)+,(A1)+                   ; the sign and the exponent
        ADDQ.L    #2,SP                         ; not the second word
        MOVE.L    (SP)+,(A1)+
        MOVE.L    (SP)+,(A1)
Comp2X.Exit2:
        MOVE.W    D0,-fpCount(A6)               ; the number of bytes that go away at the end
        FMOVE.L   FPSR,D0
        BTST      #fpsrOperr,D0
        BNE.S     Comp2X.AppleNaN               ; the operation had no result
Comp2X.AppleNaNRtn:
        MOVE.W    D0,D1                         ; D1 = the exceptions of this operation
        SWAP      D5                            ; D5 = the initial FPSR
        OR.B      D5,D0                         ; the initial flags again
        FMOVE.L   D0,FPSR
ExitProcEx:
        SWAP      D5
        MOVEQ     #0,D0
        MOVE.W    D5,D0                         ; the high word is 0
        FMOVE.L   D0,FPCR                       ; the modes and halts of the caller
        LSR.W     #8,D0                         ; D0 = the 8 halt bits of the caller
        BEQ.S     Comp2X.PastHalter             ; none
        ; Halt check. The flags in D1 are, from bit 7: Invalid, Overflow, Underflow, Divide-by-zero,
        ; Inexact. The permissions in D0 have 3 bits for Invalid, and then the others in the same
        ; sequence. The arithmetic shift by 2 copies bit 7 two times. Thus each flag comes below its
        ; permission.
        ASR.B     #2,D1
        AND.B     D0,D1
        BEQ.S     Comp2X.PastHalter             ; no exception with a halt
        ; Make the stack frame for the halt procedure. The last part is a record: the exceptions,
        ; CCR and D0. The procedure can change CCR and D0.
Comp2X.HaltCode:
        MOVE.L    A0,-(SP)                      ; keep A0
        MOVE.L    -fpSavedD0(A6),-(SP)          ; D0
        MOVE.W    A1,-(SP)                      ; CCR
        MOVEQ     #fpExcMask,D0
        LSR.B     #1,D1                         ; bit 0 = Inexact, up to bit 4 = Invalid
        AND.B     D1,D0
        MOVE.B    ToSANE(PC,D0.W),D0            ; in the sequence of SANE
        MOVE.W    D0,-(SP)
        MOVE.L    SP,-(SP)                      ; address of the record
        MOVE.L    LKADR3(A6),-(SP)
        MOVE.L    LKADR2(A6),-(SP)
        MOVE.L    LKADR1(A6),-(SP)
        MOVE.W    fpOpWord(A6),-(SP)
        MOVEA.W   #FPState,A1
        MOVEA.L   fpHaltVec(A1),A1
        JSR       (A1)                          ; the procedure removes its 18 bytes of arguments, but not the record
        MOVEA.L   (SP)+,A1                      ; the low word is CCR. The high word, the exceptions, has no use
        MOVE.L    (SP)+,-fpSavedD0(A6)
        MOVEA.L   (SP)+,A0
Comp2X.PastHalter:
        MOVE.L    fpRet(A6),(A0)                ; the return address goes to the position of the last address
        MOVE.W    A1,D1
        MOVE.W    D1,CCR                        ; only FOCMP and FOCPX put a value for CCR into A1
        MOVEA.L   (A6),A6                       ; UNLK without the stack: A6 of the caller
        MOVEM.L   (SP)+,D0-D1/D5/A0-A1
        ADDA.W    (SP),SP                       ; the number of bytes at fpCount
        RTS
        ; OPERR: the result is a new NaN of the 68881. SANE has a code in each NaN that tells which
        ;        operation made it. Write the code of this operation into the result. The other
        ;        operations go on without a change.
Comp2X.AppleNaN:
        MOVE.W    fpOpWord(A6),D1
        ROR.B     #1,D1                         ; an odd code becomes negative
        BMI.S     Comp2X.AppleNaNRtn
        CMPI.B    #FOSQRT/2,D1
        BGT.S     Comp2X.AppleNaNRtn
        EXT.W     D1
        MOVE.B    Comp2X.NaNcode(PC,D1.W),D1
        BMI.S     Comp2X.AppleNaNRtn            ; -1: no NaN in this operation
        CLR.L     (A1)                          ; A1 = the last 4 bytes of the result
        MOVE.L    #$40000000,-(A1)              ; a quiet NaN
        OR.B      D1,1(A1)
        BRA.W     Comp2X.AppleNaNRtn
Comp2X.NaNcode:
        DC.B      NANADD                        ; FOADD: infinity - infinity
        DC.B      NANADD                        ; FOSUB: the same
        DC.B      NANMUL                        ; FOMUL: 0 * infinity
        DC.B      NANDIV                        ; FODIV: 0 / 0 or infinity / infinity
        DC.B      -1                            ; FOCMP
        DC.B      -1                            ; FOCPX
        DC.B      NANREM                        ; FOREM
        DC.B      -1                            ; FOZ2X
        DC.B      -1                            ; FOX2Z
        DC.B      NANSQRT                       ; FOSQRT: a negative number
ToSANE:
        ; The 5 exceptions from the sequence of the 68881 to that of SANE. The index has, from bit
        ; 4: Invalid, Overflow, Underflow, Divide-by-zero, Inexact. The result has, from bit 0:
        ; Invalid, Underflow, Overflow, Divide-by-zero, Inexact.
        DC.B      $00,$10,$08,$18,$02,$12,$0A,$1A,$04,$14,$0C,$1C,$06,$16,$0E,$1E ; without Invalid
        DC.B      $01,$11,$09,$19,$03,$13,$0B,$1B,$05,$15,$0D,$1D,$07,$17,$0F,$1F ; with Invalid
        ; FOGETENV: gives the environment as the word of SANE.
GetEnv: BSR.S     EGet
        MOVEA.L   LKADR1(A6),A1
        MOVE.W    D1,(A1)
        BRA.W     Exit1NoHalt

;---------------------------------------------------------------------------------------------------
; EGet                                                                                      $029C6A
;
; Changes the environment of the 68881 into the word of SANE. The word of SANE has: bits 14 and 13 =
; rounding, 12 to 8 = exception flags, 6 and 5 = precision, 4 to 0 = halts. Bit 7, FBLSTRND, is
; always 0 here.
;
; In:    D5.L  high word = low word of FPSR, low word = low word of FPCR
; Out:   D1.W  the environment
; Uses:  D0, D1
; Name:  Apple, FP881NonArith.a:52
; Apple: Toolbox/SANE/FP881NonArith.a:52-103
;---------------------------------------------------------------------------------------------------
EGet:
        MOVEQ     #$13,D1                       ; the 5 flags are bits 23 to 19 of D5
        MOVE.L    D5,D0
        LSR.L     D1,D0
        ANDI.W    #fpExcMask,D0
        MOVE.B    ToSANE(PC,D0.W),D1
        LSL.W     #8,D1                         ; the flags
        ; The halts. The 68881 has 8 bits for them, SANE has 5. 3 bits are for Invalid, and 2 for
        ; Inexact.
        MOVE.W    D5,-(SP)
        MOVE.B    (SP),D0                       ; the high byte of FPCR
        LSR.B     #1,D0                         ; INEX1
        BCC.S     EGet.noInex1
        ORI.B     #1,D0                         ; Inexact is on if INEX1 or INEX2 is on
EGet.noInex1:
        CMPI.B    #$10,D0                       ; a bit for Invalid
        BCS.S     EGet.noInvalid
        BSET      #0,D1                         ; the halt for Invalid
EGet.noInvalid:
        ANDI.W    #$F,D0                        ; Overflow, Underflow, Divide-by-zero, Inexact
        OR.B      ToSANE(PC,D0.W),D1
        MOVE.W    #$C0,D0
        AND.W     (SP),D0
        ROL.B     #2,D0                         ; the precision, bits 7 and 6
        OR.B      EGet.RPrec(PC,D0.W),D1
        MOVEQ     #$30,D0
        AND.W     (SP)+,D0
        LSR.B     #3,D0                         ; the direction bits, times 2
        OR.W      EGet.rDir(PC,D0.W),D1
        RTS
EGet.RPrec:
        DC.B      $00                           ; extended
        DC.B      $40                           ; single
        DC.B      $20                           ; double
        DC.B      $00                           ; no value of the 68881
EGet.rDir:
        DC.W      $0000                         ; to nearest
        DC.W      $6000                         ; to zero
        DC.W      $4000                         ; down
        DC.W      $2000                         ; up
        ; FOSETENV: sets the environment from the word of SANE.
SetEnv: MOVEA.L   LKADR1(A6),A1
        MOVE.W    (A1),D0
        BSR.S     ESet
        BRA.W     Exit1NoHalt

;---------------------------------------------------------------------------------------------------
; ESet                                                                                      $029CC8
;
; Changes the environment word of SANE into the values for the 68881. The exception flags go
; directly into FPSR. The halts and modes go into D5, and the end of the operation puts them into
; FPCR.
;
; The code after this routine has the operations with an odd code, except FOGETENV, FOSETENV and
; FOB2D.
;
; In:    D0.W  the environment, a word of SANE
; Out:   D5.W  the value for FPCR
;        FPSR  its 5 flags
; Uses:  D0, D1, D5
; Name:  Apple, FP881NonArith.a:117
; Apple: Toolbox/SANE/FP881NonArith.a:117-175
;        Toolbox/SANE/FP881NonArith.a:180-610 (the operations)
;---------------------------------------------------------------------------------------------------
ESet:
        MOVE.W    D0,-(SP)
        MOVEQ     #fpExcMask,D0                 ; the high byte: the exception flags
        AND.B     (SP),D0
        FMOVE.L   FPSR,D1
        MOVE.B    ESet.fromSANE(PC,D0.W),D1
        FMOVE.L   D1,FPSR                       ; the other bits of FPSR stay
        MOVEQ     #fpExcMask,D0                 ; the low byte: the halts
        AND.W     (SP),D0
        MOVE.B    ESet.fromSANE(PC,D0.W),D0
        ; The byte has, from bit 7: Invalid, Overflow, Underflow, Divide-by-zero, Inexact, and 3
        ; zeros. The 68881 has 3 bits for Invalid and 2 for Inexact. The first arithmetic shift
        ; copies the bit at the left end 2 times. The second one does this for Inexact, after the
        ; other bits went into the high byte.
        ASR.B     #2,D0
        LSL.W     #6,D0
        ASR.B     #1,D0
        LSL.W     #2,D0                         ; all 8 bits in the high byte
        MOVEQ     #0,D1
        MOVE.B    #3,D0                         ; a mask, and the count for ROL
        MOVE.B    (SP),D1
        ROL.B     D0,D1                         ; bits 14 and 13: the direction
        AND.B     D0,D1
        MOVE.B    ESet.rrDir(PC,D1.W),D0
        MOVEQ     #$60,D1
        AND.W     (SP)+,D1
        ROL.B     #3,D1                         ; bits 6 and 5: the precision
        OR.B      ESet.RRPrec(PC,D1.W),D0
        MOVE.W    D0,D5
        RTS
        ; The 5 exceptions of SANE to the bits 7 to 3 of FPSR, the opposite of ToSANE.
ESet.fromSANE:
        DC.B      $00,$80,$20,$A0,$40,$C0,$60,$E0,$10,$90,$30,$B0,$50,$D0,$70,$F0 ; without Inexact
        DC.B      $08,$88,$28,$A8,$48,$C8,$68,$E8,$18,$98,$38,$B8,$58,$D8,$78,$F8 ; with Inexact
ESet.RRPrec:
        DC.B      $00                           ; extended
        DC.B      $80                           ; double
        DC.B      $40                           ; single
        DC.B      $00                           ; no value of SANE
ESet.rrDir:
        DC.B      $00                           ; to nearest
        DC.B      $30                           ; up
        DC.B      $20                           ; down
        DC.B      $10                           ; to zero
        ; FOSETHV and FOGETHV: set and get the address of the halt procedure.
SetHv:  MOVEA.W   #FPState+fpHaltVec,A0
        MOVEA.L   LKADR1(A6),A1
        MOVE.L    (A1),(A0)
        BRA.W     Exit1NoHalt
GetHv:  MOVEA.W   #FPState+fpHaltVec,A0
        MOVEA.L   LKADR1(A6),A1
        MOVE.L    (A0),(A1)
        BRA.W     Exit1NoHalt
        ; FONEG and FOABS. They change the first bit, the sign of each floating-point format.
Negate: MOVEA.L   LKADR1(A6),A0
        BCHG      #7,(A0)
        BRA.W     Exit1NoHalt
Abs:    MOVEA.L   LKADR1(A6),A0
        BCLR      #7,(A0)
        BRA.W     Exit1NoHalt
        ; FOPROCENTRY: gives the environment to the caller, and sets the default: no flags, no
        ; halts, to nearest, extended.
ProcEnt: BSR.W     EGet
        MOVEA.L   LKADR1(A6),A0
        MOVE.W    D1,(A0)
        MOVEQ     #0,D5                         ; the end puts it into FPCR
        FMOVE.L   D5,FPSR
        BRA.W     Exit1NoHalt
        ; FOTESTXCP: the word is the number of an exception, FBINVALID to FBINEXACT. Its high byte
        ;            becomes 1 if the flag is on, or 0.
TestExp: MOVEA.L   LKADR1(A6),A0
        MOVE.W    (A0),D1
        MOVE.W    ESet.IndTab(PC,D1.W*2),D1     ; the bit for this exception in D5
        CLR.W     (A0)
        BTST      D1,D5
        BEQ.S     ESet.flagOff
        ADDQ.B    #1,(A0)
ESet.flagOff:
        BRA.W     Exit1NoHalt
ESet.IndTab:
        DC.W      7+16                          ; FBINVALID: a flag of FPSR, in the high word of D5
        DC.W      5+16                          ; FBUFLOW
        DC.W      6+16                          ; FBOFLOW
        DC.W      4+16                          ; FBDIVZER
        DC.W      3+16                          ; FBINEXACT
        ; FONEXT, NextAfter: changes the source to the next number of its format in the direction of
        ; the destination. The formats are single, double and extended.
        ; The method: add or subtract the smallest number that exists, and round in the same
        ;             direction. The sum is then the next extended number. When the code stores it
        ;             as a double or single number, the 68881 rounds in this direction again.
        ; D1: the low word is the format, 0 = extended, negative = double, 1 = single. The high bits
        ;     are flags: 31 = SRC is infinity, 30 = its sign, 29 = SRC or DST is a signaling NaN.
NextAfter: FMOVE.L   #0,FPCR
        FMOVEM.X  FP2,-(SP)
        FMOVE.X   #$000000000000000000000001,FP2 ; the smallest denormal number
        MOVEA.L   LKADR2(A6),A0                 ; SRC, and also the result
        MOVEQ     #FONEXT,D0
        EOR.W     D0,D1                         ; only the format stays
        ROL.W     #4,D1                         ; bit 11 (double) to bit 15, bit 12 (single) to bit 0
        BNE.S     ESet.srcDblSgl
        ADDQ.L    #6,A0
        MOVE.L    (A0),-(SP)
        MOVE.L    -(A0),-(SP)
        SUBQ.L    #2,A0
        MOVE.L    (A0),-(SP)
        FMOVE.X   (SP)+,FP0
        BRA.S     ESet.srcLoaded
ESet.srcDblSgl:
        BPL.S     ESet.srcSgl
        FMOVE.D   (A0),FP0
        BRA.S     ESet.srcLoaded
ESet.srcSgl:
        FMOVE.S   (A0),FP0
ESet.srcLoaded:
        FMOVE.L   FPSR,D0                       ; D0 stays the same up to $029E44
        BTST      #fpsrSNaN,D0
        BEQ.S     ESet.srcNotSNaN
        BSET      #nxSNaN,D1
        BRA.W     ESet.State6
ESet.srcNotSNaN:
        BTST      #fpsrInf,D0
        BEQ.S     ESet.State3
        BSET      #$1F,D1                       ; SRC is infinity
        BTST      #fpsrNeg,D0
        BEQ.S     ESet.State3
        BSET      #nxSrcNeg,D1
ESet.State3:
        MOVEA.L   LKADR1(A6),A1
        TST.W     D1
        BNE.S     ESet.dstDblSgl
        ADDQ.L    #6,A1
        MOVE.L    (A1),-(SP)
        MOVE.L    -(A1),-(SP)
        SUBQ.L    #2,A1
        MOVE.L    (A1),-(SP)
        FMOVE.X   (SP)+,FP1
        BRA.S     ESet.dstLoaded
ESet.dstDblSgl:
        BPL.S     ESet.dstSgl
        FMOVE.D   (A1),FP1
        BRA.S     ESet.dstLoaded
ESet.dstSgl:
        FMOVE.S   (A1),FP1
ESet.dstLoaded:
        FBOR    ESet.State4                     ; DST is not a NaN. A NaN in SRC goes on from here, and becomes the result
        FMOVE.X   FP1,FP0                       ; DST is a NaN: it is the result
        BTST      #6,2(A1)                      ; the bit for a quiet NaN, but only in an extended number
        BNE.S     ESet.State6
        BSET      #nxSNaN,D1
        BRA.S     ESet.State6
ESet.State4:
        FCMP.X    FP0,FP1
        FBNE    ESet.State5
        ; The numbers are equal: SRC stays. But D0 still has the FPSR from $029DDC, with the initial
        ; flags of the program. They go into FPSR as if this operation set them. If one of them has
        ; a halt, the halt procedure starts, although nothing occurred here.
        BRA.W     ESet.State9
ESet.State5:
        TST.L     D1
        BGE.S     ESet.finite                   ; SRC is not infinity
        ; From infinity: the largest number of the format, with the sign of SRC.
        MOVEQ     #-1,D0
        TST.W     D1
        BNE.S     ESet.maxDblSgl
        MOVE.W    #$7FFE,(A0)+
        MOVE.L    D0,(A0)+
        MOVE.L    D0,(A0)
        SUBQ.W    #6,A0
        BRA.S     ESet.maxSign
ESet.maxDblSgl:
        BPL.S     ESet.maxSgl
        MOVE.L    #$7FEFFFFF,(A0)+              ; a double number
        MOVE.L    D0,(A0)
        SUBQ.W    #4,A0
        BRA.S     ESet.maxSign
ESet.maxSgl:
        MOVE.L    #$7F7FFFFF,(A0)               ; a single number
ESet.maxSign:
        BTST      #nxSrcNeg,D1
        BEQ.S     ESet.noFlags
        BSET      #7,(A0)
ESet.noFlags:
        MOVEQ     #0,D0
        BRA.W     ESet.State9
        ; A finite number. FPCR: $20 = round down, $30 = round up.
ESet.finite:
        FBOGT   ESet.up                         ; DST is more than SRC
        MOVEQ     #$20,D0
        FMOVE.L   D0,FPCR
        FSUB.X    FP2,FP0
        BRA.S     ESet.moved
ESet.up:
        MOVEQ     #$30,D0
        FMOVE.L   D0,FPCR
        FADD.X    FP2,FP0
ESet.moved:
        FBNE    ESet.State6
        FNEG.X    FP0,FP0                       ; the result is 0: change its sign
        ; Store the result, and look if it became infinity. D0 = the flags for FPSR.
ESet.State6:
        TST.W     D1
        BNE.S     ESet.storeDblSgl
        FMOVE.X   FP0,-(SP)
        MOVE.L    (SP)+,(A0)+
        SUBQ.L    #2,A0                         ; only 2 bytes of the first long
        MOVE.L    (SP)+,(A0)+
        MOVE.L    (SP)+,(A0)
        SUBQ.L    #6,A0
        FMOVE.L   FPSR,D0
        BTST      #nxSNaN,D1
        BEQ.S     ESet.testInf
        MOVE.L    #$80,D0                       ; Invalid
        BRA.S     ESet.State85
ESet.testInf:
        BTST      #fpsrInf,D0
        BEQ.S     ESet.State8
        BRA.S     ESet.State7
ESet.storeDblSgl:
        BPL.S     ESet.storeSgl
        FMOVE.D   FP0,(A0)
        MOVE.L    (A0),D0
        ADD.L     D0,D0                         ; without the sign
        CMPI.L    #-$200000,D0                  ; infinity, as a double number * 2
        BNE.S     ESet.State8
        TST.L     4(A0)
        BNE.S     ESet.State8
        BRA.S     ESet.State7
ESet.storeSgl:
        FMOVE.S   FP0,(A0)
        MOVE.L    (A0),D0
        ADD.L     D0,D0
        CMPI.L    #-$1000000,D0                 ; infinity, as a single number * 2
        BNE.S     ESet.State8
ESet.State7:
        TST.L     D1
        BMI.S     ESet.State8                   ; SRC was infinity too: no exception
        MOVEQ     #$48,D0                       ; Overflow and Inexact
        BRA.S     ESet.State85
ESet.State8:
        MOVEQ     #0,D0
        ; If the exponent of the result is 0, the number is denormal or 0: Underflow and Inexact.
ESet.State85:
        TST.W     D1
        BNE.S     ESet.tinyDblSgl
        MOVE.W    #fpMaxExp,D1
        TST.B     2(A0)
        BMI.S     ESet.State9                   ; the first bit is 1: the number is not denormal
        BRA.S     ESet.testExp
ESet.tinyDblSgl:
        BPL.S     ESet.tinySgl
        MOVE.W    #$7FF0,D1                     ; the exponent bits of a double number
        BRA.S     ESet.testExp
ESet.tinySgl:
        MOVE.W    #nxSingleExp,D1               ; the exponent bits of a single number
ESet.testExp:
        AND.W     (A0),D1
        BNE.S     ESet.State9
        MOVEQ     #$28,D0                       ; Underflow and Inexact
ESet.State9:
        MOVEQ     #0,D1
        MOVE.W    D0,D1
        FMOVE.L   D1,FPSR
        FMOVEM.X  (SP)+,FP2
        BRA.W     Exit2Args
        ; FOPROCEXIT: sets the environment that FOPROCENTRY gave, and then adds the flags that are
        ;             on now. The halt check of the common end sees these flags. Thus a halt for an
        ;             exception inside a procedure comes at its end.
ProcEx: FMOVE.L   FPSR,D1
        MOVEA.W   D1,A1                         ; keep the flags of the procedure
        MOVEA.L   LKADR1(A6),A0
        MOVE.W    (A0),D0
        BSR.W     ESet                          ; FPSR and D5 = the saved environment
        MOVEQ     #STKREM1,D0
        LEA       LKADR1(A6),A0
        MOVE.W    D0,-fpCount(A6)
        MOVE.W    A1,D1                         ; only the new flags are for the halt check
        FMOVE.L   FPSR,D0
        OR.W      D1,D0                         ; the initial flags and the new ones
        FMOVE.L   D0,FPSR
        SWAP      D5                            ; ExitProcEx changes the 2 words again
        BRA.W     ExitProcEx
        ; FOSETXCP: sets the flag of one exception, as if an operation had made it. The halt check
        ;           then sees all flags that are on, not only this one.
SetExp: FMOVE.L   #0,FPSR
        MOVEA.L   LKADR1(A6),A0
        BSR.W     EGet
        MOVE.W    (A0),D0                       ; the number of the exception
        ADDQ.W    #8,D0                         ; the flags are bits 8 to 12
        BSET      D0,D1
        MOVE.W    D1,D0
        BSR.W     ESet
        BRA.W     Exit1Arg                      ; with the halt check
        ; FOCPYSGN. This has an error: it does the opposite of the SE. SANE copies the sign of DST
        ; to SRC, and SRC is the result. This code gives DST the sign of SRC. Apple's later version
        ; corrects it, and says so (FP881NonArith.a:577-588).
CopySign: MOVEA.L   LKADR1(A6),A0
        MOVEA.L   LKADR2(A6),A1
        BCLR      #7,(A0)                       ; the sign of DST
        TST.B     (A1)
        BPL.S     ESet.Exit2NoHalt              ; SRC is positive
        BSET      #7,(A0)
ESet.Exit2NoHalt:
        MOVEQ     #STKREM2,D0
        MOVE.L    fpRet(A6),LKADR2(A6)
        BRA.S     ESet.AndOut
Exit1NoHalt:
        ; The end of the operations with one address that cause no exception: no halt check, and
        ; FPSR stays.
        MOVEQ     #STKREM1,D0
        MOVE.L    fpRet(A6),LKADR1(A6)
ESet.AndOut:
        MOVE.W    D0,-fpCount(A6)
        MOVE.W    D5,D0                         ; ESet and ProcEnt changed D5
        FMOVE.L   D0,FPCR
        MOVEA.L   (A6),A6                       ; as at the end of the arithmetic
        MOVEM.L   (SP)+,D0-D1/D5/A0-A1
        ADDA.W    (SP),SP
        RTS
        ; FOD2B: converts a decimal record to a binary number. The first 19 digits make an integer
        ;        in FP0. Then DBCORE multiplies or divides it by a power of 10.
        ; The string of the record can also start with I for infinity or N for a NaN. The code does
        ; not examine the digits. For example, B2D writes ? if a number is too large. D2B reads this
        ; character as the digit 15.
        ; D3: the low word is the exponent. Bit 30 = 1: digits went away, and the result is not
        ;     accurate. Bit 31 is for PTMUL.
D2B:    FMOVE.L   #0,FPSR
        MOVEM.L   D2-D3/D5/D7,-(SP)
        FMOVEM.X  FP2,-(SP)
        ANDI.L    #$FF,D5                       ; no halts in this operation
        MOVEQ     #0,D3
        FMOVECR.X #$F,FP0                       ; constant $0F in the ROM of the 68881 is 0
        MOVEA.L   LKADR2(A6),A0
        MOVE.W    decExp(A0),D3
        LEA       decSig(A0),A1
        MOVEQ     #19,D2                        ; 19 digits fit in the 64 bits of the significand
        FMOVECR.X #$33,FP1                      ; constant $33 is 10
        MOVE.B    (A1)+,D1                      ; length of the string
        BEQ.W     DBZSTO                        ; no digits: zero
        MOVE.B    (A1),D0
        CMPI.B    #'I',D0
        BEQ.S     DBINF
        CMPI.B    #'N',D0
        BNE.S     DBZER
        ; A NaN: up to 16 hexadecimal digits come after the N. The first 4 digits are the code. If
        ;        there are less than 4, zeros go before them: N11 is the same as N0011, if the
        ;        exponent of the record is 0.
        ADDQ.L    #1,A1
        SUBQ.B    #1,D1
        MOVEQ     #8,D2                         ; 8 digits for the high part
        CMPI.B    #4,D1
        BGE.S     ESet.highPart                 ; 4 digits or more
        SUBQ.B    #4,D2
        ADD.B     D1,D2                         ; 4 zeros, and the digits that are there
ESet.highPart:
        BSR.S     GetHexits
        SUBQ.L    #8,SP                         ; the 64 bits of the significand
        MOVE.L    D3,(SP)
        MOVEQ     #0,D3
        MOVEQ     #8,D2                         ; 8 digits for the low part
        BSR.S     GetHexits
        MOVE.L    D3,4(SP)
        BRA.S     StoreNaN

;---------------------------------------------------------------------------------------------------
; GetHexits                                                                                 $02A020
;
; Reads hexadecimal digits of a NaN from a decimal record. After the end of the string it continues
; with zeros.
;
; The code after it is the other part of D2B: the NaN, infinity, zero, the digits, and the end for
; each format.
;
; In:    A1.L  the next character
;        D1.B  number of characters that the string still has
;        D2.W  number of digits to make
;        D3.L  first call: the exponent of the record. Second call: 0
; Out:   D3.L  the digits. First call: the exponent of the record is also in it (OR)
;        A1, D1  after these digits
;        D2.W  0
; Uses:  D0-D3, A1
; Name:  ours (the name of the same routine in the SE)
; Apple: Toolbox/SANE/FP881B2DC.a:131-145
;        Toolbox/SANE/FP881B2DC.a:151-315 (the other part of D2B)
;---------------------------------------------------------------------------------------------------
GetHexits:
        ROL.L     #4,D3
        SUBQ.B    #1,D1
        BMI.S     GetHexits.count               ; the end of the string: a zero
        MOVE.B    (A1)+,D0
        CMPI.B    #'9',D0
        BLE.S     GetHexits.digit
        ADDI.B    #9,D0                         ; A to F: the low 4 bits become 10 to 15
GetHexits.digit:
        ANDI.B    #$F,D0
        OR.B      D0,D3
GetHexits.count:
        SUBQ.W    #1,D2
        BNE.S     GetHexits
        RTS
StoreNaN:
        ; The NaN: 2 longs of significand on the stack, and D3 = a copy of the low one.
        ANDI.L    #$3FFFFFFF,(SP)               ; without the 2 bits at the left end
        OR.L      (SP),D3
        BNE.S     GetHexits.codeOK
        MOVEQ     #NANZERO,D3                   ; the other bits are 0: this is infinity. Give the NaN the code NANZERO
        SWAP      D3
        MOVE.L    D3,(SP)
GetHexits.codeOK:
        ORI.B     #$40,(SP)                     ; the bit for a quiet NaN
GetHexits.DBNFIN:
        MOVE.W    #fpMaxExp,D0
        TST.B     (A0)
        BEQ.S     GetHexits.signOK              ; decSgn: 0 = positive
        BSET      #$F,D0
GetHexits.signOK:
        SWAP      D0
        MOVE.L    D0,-(SP)
        FMOVE.X   (SP)+,FP0                     ; the exponent, a word without a meaning, and the significand
        BRA.S     GetHexits.DBStore
DBINF:
        MOVEQ     #0,D0                         ; the significand of infinity
        MOVE.L    D0,-(SP)
        MOVE.L    D0,-(SP)
        BRA.S     GetHexits.DBNFIN
DBZER:
        CMPI.B    #'0',D0
        BNE.S     GetHexits.SigDigs             ; not a zero
DBZSTO:
        TST.B     (A0)
        BEQ.S     GetHexits.toStore             ; positive: FP0 is +0
        FNEG.X    FP0,FP0
GetHexits.toStore:
        BRA.S     GetHexits.DBStore
        ; The digits: FP0 = FP0 * 10 + digit, for a maximum of 19 digits.
GetHexits.SigDigTop:
        FMUL.X    FP1,FP0
GetHexits.SigDigs:
        MOVEQ     #$F,D0                        ; the low 4 bits of a character are its digit
        AND.B     (A1)+,D0
        FADD.B    D0,FP0
        SUBQ.B    #1,D1
        BEQ.S     GetHexits.Canon               ; no more digits
        SUBQ.B    #1,D2
        BNE.S     GetHexits.SigDigTop           ; not the 19th digit
        ; The string has 20 digits. If the last one is not 0, the result is not accurate.
        MOVEQ     #$F,D0
        AND.B     (A1),D0
        BEQ.S     GetHexits.DoneDig
        BSET      #fpLostBit,D3
        BRA.S     GetHexits.DoneDig
        ; Less than 19 digits and a large exponent: multiply by 10 here, up to 19 digits or down to
        ; the exponent 27. DBCORE has an accurate value for 10^27, but not for larger powers.
GetHexits.CanonTop:
        CMPI.W    #$1B,D3
        BLE.S     GetHexits.DoneDig
        FMUL.X    FP1,FP0
        SUBQ.W    #1,D3
GetHexits.Canon:
        SUBQ.W    #1,D2
        BNE.S     GetHexits.CanonTop
GetHexits.DoneDig:
        TST.B     (A0)
        BEQ.S     GetHexits.scale
        FNEG.X    FP0,FP0
GetHexits.scale:
        BSR.S     DBCORE                        ; multiply by 10^D3
GetHexits.DBStore:
        FMOVEM.X  (SP)+,FP2
        MOVEM.L   (SP)+,D2-D3/D5/D7
        MOVEA.L   LKADR1(A6),A1
        MOVE.W    fpOpWord(A6),D1
        ; The format of the result: move bits 13 to 11 of the operation word to the left end of a
        ; byte, and look at one after the other.
        LSR.W     #6,D1
        ADD.B     D1,D1
        BCS.S     GetHexits.IntFormat           ; bit 13: an integer
        ADD.B     D1,D1
        BCS.S     GetHexits.Sformat             ; bit 12: single
        BPL.W     Return2Args                   ; bit 11 is 0: extended
        FMOVE.D   FP0,(A1)
        BRA.W     Exit2Args
GetHexits.Sformat:
        FMOVE.S   FP0,(A1)
        BRA.W     Exit2Args
GetHexits.IntFormat:
        ADD.B     D1,D1
        BCS.W     FromD2B                       ; bit 12: comp
        BMI.S     GetHexits.Lformat             ; bit 11: a long
        ; Here SANE is not complete. FOX2Z changes the result to the smallest integer if the number
        ; does not fit, or if it is a NaN. This code keeps the value of the 68881: 32767 for a large
        ; positive number, and the first bits of a NaN.
        FMOVE.W   FP0,(A1)
        BRA.W     Exit2Args
GetHexits.Lformat:
        FMOVE.L   FP0,(A1)
        BRA.W     Exit2Args

;---------------------------------------------------------------------------------------------------
; DBCORE                                                                                    $02A100
;
; Multiplies FP0 by a power of 10, for the 2 decimal conversions. The rounding is that of the
; caller, with errors for up, down and to zero.
;
; The method: calculate the power of 10 with a rounding that makes the error go in the direction of
;             the caller's rounding. Multiply or divide with a rounding toward zero. Then the first
;             bits of the result are correct, and the flag Inexact tells if there is a rest. To
;             nearest: the last bit becomes 1 if there is a rest. The next step, which rounds to
;             fewer bits, then does not see a false half. Up or down: the code adds a half of the
;             last bit, but with the incorrect sign (see at $02A17A).
;
; In:    FP0   the number: with its sign for D2B, the absolute value for B2D
;        D3.W  the power, positive or negative. Bit 30 = 1: digits went away. Bit 31 = 0
;        D5.L  FPCR of the caller, without halts
;        A0.L  the source: a decimal record for D2B, the binary number for B2D. The test at $02A108
;              looks at bit 7 of its first byte
; Out:   FP0   the result
; Uses:  D0-D3, D7, A1, FP0-FP2
; Name:  Apple, FP881B2DC.a:325
; Apple: Toolbox/SANE/FP881B2DC.a:325-469
;        Toolbox/SANE/FP881B2DC.a:481-566 (the table)
;---------------------------------------------------------------------------------------------------
DBCORE:
        MOVE.L    D5,D7
        MOVEQ     #$30,D1                       ; the rounding: 0 = to nearest, $10 = toward zero, $20 = down, $30 = up
        AND.B     D7,D1
        BEQ.S     DBCORE.power                  ; to nearest: no change
        ; The rounding for the power. For a negative exponent the power is the divisor. Then a
        ; larger power makes the result smaller, and the direction is the opposite.
        ; For D2B the test of the sign does not operate: a decimal record has 0 or 1 in this byte,
        ; and bit 7 is 0. Thus the code takes the number as positive, although FP0 has a sign.
        TST.B     (A0)
        BPL.S     DBCORE.positive               ; positive
        CMPI.B    #$20,D1                       ; the mode for down?
        BEQ.S     DBCORE.powUp0
DBCORE.powDown0:
        TST.W     D3
        BMI.S     DBCORE.powUp                  ; divide: round the power up
        ; There is an error. The mask $FFDF clears only bit 5 of the rounding, and bit 4 stays. Thus
        ; the result is the mode for down only if the caller has that mode. If the caller has the
        ; mode for up or to zero, the result is the mode for up.
        ; The error of the power then goes in the incorrect direction. In the mode to zero, a small
        ; number with 19 digits is then frequently 1 too large. The later source of Apple
        ; has the same mask (FP881B2DC.a:350).
DBCORE.powDown:
        ANDI.L    #$FFDF,D7                     ; round the power down, but see above
        ORI.B     #$20,D7
        BRA.S     DBCORE.setPow
DBCORE.positive:
        CMPI.B    #$30,D1                       ; the mode for up?
        BNE.S     DBCORE.powDown0
DBCORE.powUp0:
        TST.W     D3
        BMI.S     DBCORE.powDown
DBCORE.powUp:
        ORI.B     #$30,D7                       ; round the power up
DBCORE.setPow:
        FMOVE.L   D7,FPCR
DBCORE.power:
        BSR.W     POW10                         ; FP2 = 10^|D3|
        MOVE.L    D5,D7
        ANDI.L    #$FFDF,D7                     ; to zero
        ORI.B     #$10,D7
        FMOVE.L   D7,FPCR
        TST.W     D3
        BPL.S     DBCORE.multiply
        FDIV.X    FP2,FP0                       ; a negative exponent: divide
        BRA.S     DBCORE.scaled
DBCORE.multiply:
        FMUL.X    FP2,FP0
DBCORE.scaled:
        FMOVE.L   FPSR,D0
        BTST      #9,D0                         ; INEX2: the last operation was not accurate
        BNE.S     DBCORE.Tweak
        BTST      #fpLostBit,D3
        BNE.S     DBCORE.Tweak
        BRA.S     DBCORE.DBExit
DBCORE.Tweak:
        BSET      #fpsrInexact,D0
        FMOVE.L   D0,FPSR
        TST.B     D1                            ; the mode of the caller
        BEQ.S     DBCORE.Jam1LSB                ; to nearest
        CMPI.B    #$10,D1
        BEQ.S     DBCORE.DBExit                 ; to zero: no more change
        ; Up or down: add 2^(exponent - 64), a half of the last bit, in the direction of the sign.
        ;             But the code has the incorrect sign: FNEG operates for a positive number, not
        ;             for a negative one. FPCR still has the rounding toward zero of $02A144. Thus
        ;             the absolute value becomes smaller by 1 in the last bit. For example, B2D with
        ;             5 digits then makes 0.29999 from 0.3 in the mode for down, and 0.30000 in
        ;             the mode to zero. If FP0 is 0, the result is -2^-64.
        ;             FP0 is 0 after a division by a power above 10^4932, which is infinity.
        FGETEXP.X FP0,FP1
        FMOVECR.X #$32,FP2                      ; constant $32 is 1
        FTST.X    FP0
        FBUN    DBCORE.done                     ; a NaN stays
        FBOLT   DBCORE.halfSign                 ; negative: FP2 stays positive
        FNEG.X    FP2,FP2
DBCORE.halfSign:
        FSCALE.W  #-$40,FP2
        FSCALE.X  FP1,FP2
        FADD.X    FP2,FP0
DBCORE.done:
        BRA.S     DBCORE.DBExit
DBCORE.Jam1LSB:
        FMOVE.X   FP0,-(SP)                     ; look at the exponent
        MOVE.W    (SP),D0
        ADDQ.W    #1,D0                         ; $7FFF or $FFFF: infinity or a NaN
        ADD.W     D0,D0
        BNE.S     DBCORE.jamLast
        ADDA.W    #$C,SP                        ; the number goes away from the stack
        BRA.S     DBCORE.DBExit
DBCORE.jamLast:
        BSET      #0,$B(SP)                     ; the last bit of the significand
        FMOVE.X   (SP)+,FP0
DBCORE.DBExit:
        FMOVE.L   D5,FPCR                       ; the modes of the caller again
        RTS
        ; The large powers of 10: the exponent, the error of the value, and the number in the form
        ; of the 68881. The error: 1 = the value is too large, -1 = too small, 0 = accurate. POW10
        ; uses the table from its end to its start.
        DC.W      14,0,$402D,$0000,$B5E6,$20F4,$8000,$0000 ; 10^14
        DC.W      27,0,$4058,$0000,$CECB,$8F27,$F420,$0F3A ; the largest accurate one
        DC.W      55,1,$40B5,$0000,$D0CF,$4B50,$CFE2,$0766 ; 10^55
        DC.W      108,1,$4165,$0000,$DA01,$EE64,$1A70,$8DEA ; 10^108
        DC.W      206,-1,$42AB,$0000,$9F79,$A169,$BD20,$3E41 ; 10^206
        DC.W      412,1,$4557,$0000,$C6B0,$A096,$A952,$02BE ; 10^412
        DC.W      824,1,$4AB0,$0000,$9A35,$B246,$41D0,$5953 ; 10^824
        DC.W      1648,1,$5561,$0000,$B9C9,$4B7F,$A8D7,$6515 ; 10^1648
TAB10E:
        DC.W      3296,1,$6AC4,$0000,$86D4,$8D66,$26C2,$7EEC ; 10^3296

;---------------------------------------------------------------------------------------------------
; POW10                                                                                     $02A254
;
; Calculates 10^|D3| as an extended number. It multiplies entries of TAB10E and one of TAB10S. For
; 14 or less one entry is sufficient, and the result is accurate. A power above 5000 becomes 5000,
; because it is too large for all numbers.
;
; If the value of an entry has an error in the incorrect direction, the routine changes its last bit
; by 1.
;
; In:    D3.W  the power. Bit 31 of D3 is 0: FP2 has no value
;        D7.L  bits 5 and 4 = the rounding for the result, as in FPCR
; Out:   FP2   10^|D3|
;        D3.L  bit 30 = 1 if an entry above 10^27 is a factor, bit 31 = 1
; Uses:  D2, D3, D7, A1, FP1, FP2
; Name:  Apple, FP881B2DC.a:580
; Apple: Toolbox/SANE/FP881B2DC.a:580-680
;---------------------------------------------------------------------------------------------------
POW10:
        MOVEQ     #26,D2
        LSL.L     D2,D7                         ; the rounding goes to bits 31 and 30, the exponent has the low word
        MOVEQ     #9,D2
        MOVE.W    D3,D7
        BPL.S     POW10.abs
        NEG.W     D7
POW10.abs:
        CMPI.W    #15,D7
        BCS.S     POW10.PTQUICK                 ; one entry of TAB10S is sufficient
        CMPI.W    #5000,D7
        BCS.S     POW10.table
        MOVE.W    #$1388,D7
POW10.table:
        LEA       TAB10E(PC),A1
        ; One entry for each cycle, from the largest one down. A1 = the entry.
POW10.PTLOOP:
        CMP.W     (A1),D7
        BCS.S     POW10.PTSKIP                  ; larger than the power that stays
        SUB.W     (A1)+,D7                      ; A1 = its error
        TST.W     (A1)
        BEQ.S     POW10.asIs                    ; accurate
        BSET      #fpLostBit,D3
        ; One comparison finds the rounding: carry = to nearest, negative without carry = up,
        ; positive = down or toward zero.
        CMPI.L    #$3FFFFFFF,D7
        BMI.S     POW10.upOrNear                ; to nearest, or up
        TST.W     (A1)
        BLE.S     POW10.asIs                    ; down: a value that is too small is correct
        BRA.S     POW10.adjust
POW10.upOrNear:
        BCS.S     POW10.asIs                    ; to nearest: the value is the nearest one
        TST.W     (A1)
        BGE.S     POW10.asIs                    ; up: a value that is too large is correct
        ; The error has the incorrect direction. Change the last bit in a copy on the stack.
POW10.adjust:
        MOVE.L    $A(A1),-(SP)
        TST.W     (A1)+
        BPL.S     POW10.minusOne
        ADDQ.L    #1,(SP)
        BRA.S     POW10.copied
POW10.minusOne:
        SUBQ.L    #1,(SP)
POW10.copied:
        MOVE.L    4(A1),-(SP)
        MOVE.L    (A1),-(SP)
        FMOVE.X   (SP)+,FP1
        BRA.S     POW10.use
POW10.asIs:
        ADDQ.L    #2,A1
        FMOVE.X   (A1),FP1
POW10.use:
        BSR.S     PTMUL
        SUBQ.L    #4,A1                         ; A1 = the start of the entry
POW10.PTSKIP:
        SUBA.W    #16,A1                        ; to the entry before
        SUBQ.W    #1,D2
        BNE.S     POW10.PTLOOP
        ; D7 = the power that stays, 0 to 14. Each number of TAB10S has 12 bytes. The routine then
        ; continues into PTMUL.
POW10.PTQUICK:
        LSL.W     #2,D7                         ; times 4
        MOVE.W    D7,D2
        ADD.W     D7,D7                         ; times 8
        ADD.W     D2,D7                         ; times 12
        FMOVE.X   TAB10S(PC,D7.W),FP1

;---------------------------------------------------------------------------------------------------
; PTMUL                                                                                     $02A2D0
;
; Multiplies the power of 10 in FP2 by FP1. The first time it only copies FP1. Bit 31 of D3 tells if
; FP2 has a value.
;
; The code after it is the table TAB10S, and then B2D.
;
; In:    FP1   the factor
;        FP2   the power up to here
;        D3.L  bit 31 = 0: FP2 has no value
; Out:   FP2   the product
;        D3.L  bit 31 = 1
; Uses:  D3, FP2
; Name:  Apple, FP881B2DC.a:689
; Apple: Toolbox/SANE/FP881B2DC.a:689-700
;        Toolbox/SANE/FP881B2DC.a:836-969 (the start of B2D)
;---------------------------------------------------------------------------------------------------
PTMUL:
        TST.L     D3
        BPL.S     PTMUL.first
        FMUL.X    FP1,FP2
        RTS
PTMUL.first:
        FMOVE.X   FP1,FP2
        BSET      #fpPowBit,D3
        RTS
TAB10S:
        ; The powers of 10 from 0 to 14, in the form of the 68881. All are accurate.
        DC.W      $3FFF,$0000,$8000,$0000,$0000,$0000 ; 1
        DC.W      $4002,$0000,$A000,$0000,$0000,$0000 ; 10
        DC.W      $4005,$0000,$C800,$0000,$0000,$0000 ; 100
        DC.W      $4008,$0000,$FA00,$0000,$0000,$0000 ; 1000
        DC.W      $400C,$0000,$9C40,$0000,$0000,$0000 ; 10 to the power 4
        DC.W      $400F,$0000,$C350,$0000,$0000,$0000 ; 5
        DC.W      $4012,$0000,$F424,$0000,$0000,$0000 ; 6
        DC.W      $4016,$0000,$9896,$8000,$0000,$0000 ; 7
        DC.W      $4019,$0000,$BEBC,$2000,$0000,$0000 ; 8
        DC.W      $401C,$0000,$EE6B,$2800,$0000,$0000 ; 9
        DC.W      $4020,$0000,$9502,$F900,$0000,$0000 ; 10
        DC.W      $4023,$0000,$BA43,$B740,$0000,$0000 ; 11
        DC.W      $4026,$0000,$E8D4,$A510,$0000,$0000 ; 12
        DC.W      $402A,$0000,$9184,$E72A,$0000,$0000 ; 13
        DC.W      $402D,$0000,$B5E6,$20F4,$8000,$0000 ; 14
        ; FOB2D: converts a binary number to a decimal record. The DecForm record has a style and a
        ;        number of digits. For FloatDecimal it is the number of all digits. For FixedDecimal
        ;        it is the number of digits after the decimal point.
        ; The method: multiply the number by a power of 10, and change it to an integer that has the
        ;             necessary number of digits. Then write the integer as text. The exponent of
        ;             the record is the opposite of that power.
        ; A special result has one character: 0 for zero, I for infinity, ? for a number that is too
        ; large for FixedDecimal. A NaN gives N and 16 hexadecimal digits.
        ; There is an error. The code does not clear D3. Its bit 30, fpLostBit, then comes from the
        ; caller. If it is 1, DBCORE changes the last bit of an accurate result, but not in the mode
        ; to zero. In the mode for down, 100 can become 99.9999999. The patch PB172 clears D3 first
        ; (PatchIIROM.a:1980-2043).
B2D:    FMOVE.L   #0,FPSR
        MOVEM.L   D2-D7/A2-A3,-(SP)
        FMOVEM.X  FP2-FP3,-(SP)
        ANDI.L    #$FF,D5
        MOVE.L    D5,D7                         ; no halts in this operation
        MOVEA.L   LKADR2(A6),A0                 ; the number
        MOVEA.L   LKADR1(A6),A2                 ; the decimal record
        MOVEA.L   LKADR3(A6),A3                 ; the DecForm record
        CLR.L     (A2)+                         ; positive, exponent 0
        MOVE.W    #$130,(A2)                    ; the string 0: this is correct for zero. A2 = its start
        BFEXTU    D1{18:3},D0                   ; D1 = the operation word: bits 13 to 11, the format
        ADD.W     D0,D0
        ANDI.W    #fpOpMask,D0                  ; no effect: the 3 bits * 2 fit
PTMUL.B2Dop:
        MOVE.W    PTMUL.B2DTab(PC,D0.W),D0      ; the base of the offsets
        JMP       PTMUL.B2Dop(PC,D0.W)
PTMUL.B2DTab:
        DC.W      PTMUL.B2Dext-PTMUL.B2Dop      ; FFEXT
        DC.W      PTMUL.B2Ddbl-PTMUL.B2Dop      ; FFDBL
        DC.W      PTMUL.B2Dsgl-PTMUL.B2Dop      ; FFSGL
        DC.W      PTMUL.B2Dint-PTMUL.B2Dop      ; not used
        DC.W      PTMUL.B2Dint-PTMUL.B2Dop      ; FFINT
        DC.W      PTMUL.B2Dlong-PTMUL.B2Dop     ; FFLNG
        DC.W      PTMUL.B2Dcomp-PTMUL.B2Dop     ; FFCOMP
        DC.W      PTMUL.B2Dint-PTMUL.B2Dop      ; not used
        ; Load the number into FP0. The sign goes into the record, the byte at decSgn. A MOVE to the
        ; stack gives the sign.
PTMUL.B2Dext:
        MOVE.L    fpSigLo(A0),-(SP)
        MOVE.L    fpSigHi(A0),-(SP)
        MOVE.L    (A0),-(SP)                    ; the exponent, and 2 bytes that the 68881 ignores
        BPL.S     PTMUL.extPlus
        MOVE.B    #1,decSgn-decSig(A2)
PTMUL.extPlus:
        FMOVE.X   (SP)+,FP0
        BRA.S     PTMUL.B2Dfp
PTMUL.B2Ddbl:
        MOVE.L    4(A0),-(SP)
        MOVE.L    (A0),-(SP)
        BPL.S     PTMUL.dblPlus
        MOVE.B    #1,decSgn-decSig(A2)
PTMUL.dblPlus:
        FMOVE.D   (SP)+,FP0
        BRA.S     PTMUL.B2Dfp
PTMUL.B2Dsgl:
        MOVE.L    (A0),-(SP)
        BPL.S     PTMUL.sglPlus
        MOVE.B    #1,decSgn-decSig(A2)
PTMUL.sglPlus:
        FMOVE.S   (SP)+,FP0
        BRA.S     PTMUL.B2Dfp
PTMUL.B2Dint:
        MOVE.W    (A0),-(SP)
        BPL.S     PTMUL.intPlus
        MOVE.B    #1,decSgn-decSig(A2)
PTMUL.intPlus:
        FMOVE.W   (SP)+,FP0
        BRA.S     PTMUL.B2Dfp
PTMUL.B2Dlong:
        MOVE.L    (A0),-(SP)
        BPL.S     PTMUL.longPlus
        MOVE.B    #1,decSgn-decSig(A2)
PTMUL.longPlus:
        FMOVE.L   (SP)+,FP0
        BRA.S     PTMUL.B2Dfp
        ; A comp number. The branch after the call looks at the condition codes of the last MOVE in
        ; Comp2X, because the FMOVE there does not change them. That MOVE has the first long of the
        ; number, with its sign.
PTMUL.B2Dcomp:
        BSR.W     Comp2X
        BPL.S     PTMUL.compPlus
        MOVE.B    #1,decSgn-decSig(A2)
PTMUL.compPlus:
        FMOVE.X   FP1,FP0
PTMUL.B2Dfp:
        FMOVE.X   FP0,-(SP)                     ; 12 bytes on the stack up to BDFIN
        FABS.X    FP0,FP0                       ; the sign is in the record
        FMOVE.L   FPSR,D0
        FMOVE.X   FP0,FP3                       ; FP3 = the number, for a second try
        LSL.L     #6,D0                         ; carry = zero, bit 31 = infinity, bit 30 = NaN
        BCS.W     BDFIN                         ; zero: the record is correct
        BMI.S     Inf                           ; infinity
        BTST      #$1E,D0
        BEQ.S     BD1                           ; a number
        MOVE.W    #$114E,(A2)+                  ; a string of 17 characters that starts with N
        MOVE.L    4(SP),D6                      ; the high part of the significand
        BSR.S     PutHexits
        MOVE.L    8(SP),D6
        BSR.S     PutHexits
        BRA.W     BDFIN

;---------------------------------------------------------------------------------------------------
; PutHexits                                                                                 $02A482
;
; Writes a long as 8 hexadecimal digits, for the significand of a NaN.
;
; The code after it is the other part of B2D, which makes the digits of a number.
;
; In:    D6.L  the number
;        A2.L  address for the text
; Out:   A2.L  the address after the text
; Uses:  D0, D1, A2
; Name:  ours (the name of the same routine in the SE)
; Apple: Toolbox/SANE/FP881B2DC.a:974-988
;        Toolbox/SANE/FP881B2DC.a:993-1296 (the other part of B2D)
;---------------------------------------------------------------------------------------------------
PutHexits:
        MOVEQ     #8,D0
PutHexits.digit:
        ROL.L     #4,D6                         ; 8 times 4 bits: at the end D6 is as before
        MOVEQ     #$F,D1
        AND.B     D6,D1
        ORI.B     #'0',D1
        CMPI.B    #'9',D1
        BLE.S     PutHexits.store
        ADDQ.B    #7,D1                         ; from A to F
PutHexits.store:
        MOVE.B    D1,(A2)+
        SUBQ.W    #1,D0
        BNE.S     PutHexits.digit
        RTS
Inf:
        MOVE.W    #$149,(A2)                    ; the string I
        BRA.W     BDFIN
BD1:
        ; A number that is not 0. D4 = the number of digits before the decimal point, for
        ; FloatDecimal.
        TST.B     (A3)                          ; the style
        BEQ.S     PutHexits.float               ; FloatDecimal
        MOVEQ     #0,D4                         ; FixedDecimal: the scale is only the number of digits
        BRA.S     PutHexits.BD3
        ; Find the logarithm to the base 10 without a logarithm instruction. A number is 2^e * (1 +
        ; f). The code uses e + f as its logarithm to the base 2, which has a small error, and
        ; multiplies it by the logarithm of 2.
        ; D1 = e + f with 15 bits for the fraction, D6 = log10(2) * 2^32. The integer part of the
        ; product is one less than the number of digits. It is too large only for some denormal
        ; extended numbers. For a negative e, the factor is larger by 1.
PutHexits.float:
        MOVE.L    #$4D104D42,D6
        MOVE.L    4(SP),D1                      ; the first bits of the significand
        MOVE.W    (SP),D1                       ; the sign and the exponent replace the low word
        BCLR      #$F,D1
        SUBI.W    #fpBias,D1
        BPL.S     PutHexits.logOK
        ADDQ.L    #1,D6
PutHexits.logOK:
        SWAP      D1                            ; the exponent is the high word
        ADD.W     D1,D1                         ; the first 1 bit of the significand goes away
        MULS.L    D1,D4:D6                      ; D4 = the high 32 bits of the product
        SWAP      D4                            ; the integer part
        ADDQ.W    #1,D4
        ; The scale: D3 = digits - D4. The loop comes back here if D4 was too small by 1, or if the
        ; number became 10^digits after the rounding.
PutHexits.BD3:
        FMOVE.L   D5,FPCR
        MOVE.L    (A3),D6
        TST.B     (A3)                          ; the style again
        BNE.S     PutHexits.digits              ; FixedDecimal: use the number as it is
        TST.W     D6
        BLE.S     PutHexits.one                 ; less than 1: use 1
        CMPI.W    #19,D6                        ; more than 19: use 19
        BLE.S     PutHexits.digits
        MOVEQ     #19,D6
        BRA.S     PutHexits.digits
PutHexits.one:
        MOVEQ     #1,D6
PutHexits.digits:
        MOVE.W    D6,D3
        BCLR      #fpPowBit,D3                  ; no value in FP2. The code does not clear bit 30 here
        SUB.W     D4,D3
        MOVE.W    D3,decExp-decSig(A2)
        NEG.W     decExp-decSig(A2)             ; the exponent of the record
        MOVEQ     #0,D0                         ; no use: DBCORE writes a new value into D0
        BSR.W     DBCORE
        ; Round to an integer with the rounding of the caller. FP0 has no sign here. Thus for a
        ; negative number, up and down give the opposite of what the caller wants.
        FINT.X    FP0,FP0
        ; Compare it with 10^digits. For FixedDecimal the limit is 10^19.
        TST.B     (A3)
        BNE.S     PutHexits.fixedLimit
        MOVE.L    D6,D3
        BRA.S     PutHexits.limit
PutHexits.fixedLimit:
        MOVEQ     #19,D3
PutHexits.limit:
        MOVE.L    D5,D7
        BSR.W     POW10
        FCMP.X    FP2,FP0
        FBGE    PutHexits.tooLarge
        BRA.S     PutHexits.BD85                ; it has the correct number of digits, or less
PutHexits.tooLarge:
        TST.B     (A3)
        BNE.S     PutHexits.overflow            ; FixedDecimal
        ADDQ.W    #1,D4                         ; one digit too many: do it again
        FMOVE.X   FP3,FP0
        BRA.S     PutHexits.BD3
PutHexits.overflow:
        MOVE.W    #$13F,(A2)                    ; the string ?
        BRA.W     BDFIN
        ; FloatDecimal: compare it with 10^(digits - 1). It must not have fewer digits.
PutHexits.BD85:
        TST.B     (A3)
        BNE.S     PutHexits.BD9
        MOVE.L    D6,D3
        SUBQ.W    #1,D3                         ; digits - 1
        MOVE.L    D5,D7
        BSR.W     POW10
        FCMP.X    FP2,FP0
        FBLT    PutHexits.tooSmall
        BRA.S     PutHexits.BD9
PutHexits.tooSmall:
        FMOVE.X   FP2,FP0                       ; use that limit
PutHexits.BD9:
        FINT.X    FP0,FP0                       ; round to an integer
        FBNE    PutHexits.notZero
        MOVE.W    #$130,(A2)                    ; FixedDecimal can give 0
        BRA.W     BDFIN
        ; Make the digits. FP0 / 10^19 is a fraction, less than 1. Each multiplication by 10 then
        ; gives one digit to the left of the point.
PutHexits.notZero:
        MOVE.L    #$60913D00,-(SP)              ; 10^19 as a double number, which is accurate
        MOVE.L    #$43E158E4,-(SP)
        FMOVE.L   D5,FPCR
        FMOVE.L   FPSR,D5                       ; the division must not change the flags
        FMOVE.D   (SP)+,FP1
        FDIV.X    FP1,FP0
        FMOVE.X   FP0,-(SP)
        MOVE.W    (SP)+,D0                      ; the exponent. FP0 is not negative
        ADDQ.L    #2,SP
        MOVE.L    (SP)+,D3                      ; D3, D4 = the significand
        MOVE.L    (SP)+,D4
        SUBI.W    #fpBias-1,D0
        BEQ.S     PutHexits.fraction            ; the number is 1/2 or more: the point is already at the left end
        ; Move the significand to the right by the exponent. First 32 bits, if the shift is more
        ; than that.
        CMPI.W    #-$20,D0
        BPL.S     PutHexits.shift
        MOVE.L    D3,D4
        MOVEQ     #0,D3
        ADDI.W    #$20,D0
PutHexits.shift:
        MOVE.W    D0,D2
        ADDI.W    #$20,D2                       ; 32 - shift
        NEG.W     D0
        LSR.L     D0,D4                         ; the low part
        MOVE.L    D3,D6
        LSL.L     D2,D6                         ; the bits that go from the high part to the low part
        OR.L      D6,D4
        LSR.L     D0,D3                         ; the high part
PutHexits.fraction:
        FMOVE.L   D5,FPSR                       ; the flags before the division
        MOVEQ     #0,D0
        ; The division rounds, and the digits then do not become 999... But the division uses the
        ; mode of the caller. In the mode for up, the last digit can thus be 1 too large.
        ADDQ.L    #1,D4                         ; add 1 to the last bit
        ADDX.L    D0,D3
        MOVEA.L   A2,A0                         ; A0 = the length byte
        CLR.B     (A2)+
        MOVEQ     #19,D1                        ; 19 digits
        ; D0, D3, D4 = 10 times the fraction: 2 times, plus 8 times.
PutHexits.nextDigit:
        ADD.L     D4,D4
        ADDX.L    D3,D3
        ADDX.W    D0,D0
        MOVE.L    D4,D2                         ; 2 times, in D7, D6 and D2
        MOVE.L    D3,D6
        MOVE.W    D0,D7
        ADD.L     D4,D4                         ; 4 times
        ADDX.L    D3,D3
        ADDX.W    D0,D0
        ADD.L     D4,D4                         ; 8 times
        ADDX.L    D3,D3
        ADDX.W    D0,D0
        ADD.L     D2,D4                         ; 10 times
        ADDX.L    D6,D3
        ADDX.W    D7,D0
        ; D0.B is the digit. The high byte of D0 becomes 1 after the first digit that is not 0. Thus
        ; the code writes no zeros before that digit, but all after it.
        TST.W     D0
        BEQ.S     PutHexits.skip                ; a zero at the start
        ORI.L     #$100+'0',D0
        MOVE.B    D0,(A2)+
        CLR.B     D0                            ; the fraction stays in D3 and D4, and the high byte stays
        ADDQ.B    #1,(A0)                       ; the length
PutHexits.skip:
        SUBQ.B    #1,D1
        BNE.S     PutHexits.nextDigit
BDFIN:
        ADDA.W    #12,SP                        ; the copy of the number
        FMOVEM.X  (SP)+,FP2-FP3
        MOVEM.L   (SP)+,D2-D7/A2-A3
        BRA.W     Exit3Args                     ; remove 3 addresses and return
