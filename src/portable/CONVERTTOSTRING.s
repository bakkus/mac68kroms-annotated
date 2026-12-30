; CONVERTTOSTRING.s
; Makes the digits of a number for FormatX2Str: before the decimal character (last digit first),
; after it, and of the exponent (last digit first)
; $01AD18-$01AE56
;
; The start of CHARCOMP.s also tells about this file.
;
; FAULTS. CONVERTTOSTRING has faults.

;---------------------------------------------------------------------------------------------------
; CONVERTTOSTRING                                                                           $01AD18
;
; Makes the digits of a number for FormatX2Str: before the decimal character (last digit first),
; after it, and of the exponent (last digit first). SANE rounds the number to the digits that the
; format has.
;
; The 3 strings have space for 49 digits, and the routine does not test this. A format with more
; digits thus writes over other variables. With 114 digits or more after the decimal character,
; the saved A6 and then the return address of FormatX2Str get other bytes.
;
; In:    14(SP).L  address of the number. It is positive or a zero
;        12(SP).B  true if the format has an exponent
;        10(SP).W  number of digits before the decimal character in the format
;        8(SP).W  number of digits after it
;        4(SP).L  the frame of XFORMX2STR
; Out:   x2sPre, x2sPost, x2sExp, x2sNegExp and x2sLastSig of XFORMX2STR
;        The routine removes the arguments
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:3523-3710
;---------------------------------------------------------------------------------------------------
CONVERTTOSTRING:
        LINK.W    A6,#-$22
        MOVEM.L   D4-D7/A2-A4,-(SP)
        MOVE.W    ctsPost(A6),D6
        MOVE.W    ctsPre(A6),D4
        MOVEA.L   8(A6),A4                      ; A4 = the frame of XFORMX2STR
        MOVE.B    D6,-x2sPost(A4)               ; the length of the strings
        MOVE.B    D4,-x2sPre(A4)
        MOVE.W    D6,-x2sLastSig(A4)
        MOVE.B    ctsExp(A6),D0
        BEQ.W     CONVERTTOSTRING.noExp
        ; With an exponent: SANE gives as many digits as the format has, but
        ; not more than 19. The number is then an
        ; integer with an exponent.
        LEA       -ctsDecExp(A6),A2
        CLR.B     -ctsStyle(A6)
        MOVE.W    D4,D0
        ADD.W     D6,D0
        MOVE.W    D0,-ctsDigits(A6)
        JSR       NUM2DEC(PC)
        CMPI.B    #'0',1-ctsSig(A6)
        BNE.S     CONVERTTOSTRING.fixForZeroDone
        ; The number is 0: the record has only one digit and no correct exponent. Fill the strings
        ; with zeros.
        MOVE.B    #'0',D0
        LEA       1-x2sPre(A4),A0
        MOVE.W    D4,D7
        SUBQ.W    #1,D7
        BLT.S     CONVERTTOSTRING.fixForZeroPreDone
CONVERTTOSTRING.fixForZeroPre:
        MOVE.B    D0,(A0)+
        DBF       D7,CONVERTTOSTRING.fixForZeroPre
CONVERTTOSTRING.fixForZeroPreDone:
        LEA       1-x2sPost(A4),A0
        MOVE.W    D6,D7
        SUBQ.W    #1,D7
        BLT.S     CONVERTTOSTRING.fixForZeroPostDone
CONVERTTOSTRING.fixForZeroPost:
        MOVE.B    D0,(A0)+
        DBF       D7,CONVERTTOSTRING.fixForZeroPost
CONVERTTOSTRING.fixForZeroPostDone:
        CLR.W     (A2)
        CLR.B     -x2sNegExp(A4)
        BRA.S     CONVERTTOSTRING.pastPostDec
CONVERTTOSTRING.fixForZeroDone:
        MOVEQ     #0,D1
        MOVE.W    (A2),D0
        ADD.W     D6,D0                         ; the exponent for a decimal character after the first digits
        BPL.S     CONVERTTOSTRING.noNegate
        NEG.W     D0
        ST        D1
CONVERTTOSTRING.noNegate:
        MOVE.B    D1,-x2sNegExp(A4)             ; the sign of the exponent
        MOVE.W    D0,(A2)
        LEA       1-x2sPre(A4),A0
        LEA       1-ctsSig(A6,D4.W),A1          ; A1 = the first digit after the decimal character
        MOVEA.L   A1,A3
        MOVE.W    D4,D7
        SUBQ.W    #1,D7
        BLT.S     CONVERTTOSTRING.preDecDone
CONVERTTOSTRING.preDecLoop:
        MOVE.B    -(A3),(A0)+                   ; the last digit first
        DBF       D7,CONVERTTOSTRING.preDecLoop
CONVERTTOSTRING.preDecDone:
        LEA       1-x2sPost(A4),A0
        MOVE.W    D6,D7
        SUBQ.W    #1,D7
        BLT.S     CONVERTTOSTRING.pastPostDec
CONVERTTOSTRING.postDecLoop:
        MOVE.B    (A1)+,(A0)+
        DBF       D7,CONVERTTOSTRING.postDecLoop
CONVERTTOSTRING.pastPostDec:
        MOVE.W    (A2),D0
        LEA       -x2sExp(A4),A0
        JSR       INT2STRING(PC)
        BRA.S     CONVERTTOSTRING.donePreDec
        ; Without an exponent: SANE gives all digits before the decimal character, and as many after
        ; it as the format has. The record has no zeros at the start of the number, for example for
        ; 0.05. If these digits are an integer of 10 to the power 19 or more, the record has only
        ; '?'. The code does not test this, and the '?' goes into the text as a digit.
CONVERTTOSTRING.noExp:
        SF        -x2sNegExp(A4)
        CLR.B     -x2sExp(A4)
        MOVE.B    #1,-ctsStyle(A6)
        MOVE.W    D6,-ctsDigits(A6)
        JSR       NUM2DEC(PC)
        LEA       1-x2sPost(A4),A0
        CLR.W     D0
        LEA       -ctsSig(A6),A3
        MOVE.B    (A3)+,D0                      ; the number of digits
        MOVE.W    D6,D7
        SUBQ.W    #1,D7
        BLT.S     CONVERTTOSTRING.donePost
        SUB.W     D6,D0                         ; the digits before the decimal character
        BGE.S     CONVERTTOSTRING.canCopy
CONVERTTOSTRING.makeZeroes:
        MOVE.B    #'0',(A0)+                    ; less than 0: zeros come first after the decimal character
        SUBQ.W    #1,D6                         ; D6 = digits of the record that are after the decimal character
        ADDQ.W    #1,D0
        DBGE      D7,CONVERTTOSTRING.makeZeroes
        SUBQ.W    #1,D7                         ; DBGE did not count the last zero
CONVERTTOSTRING.canCopy:
        ADDA.W    D0,A3
CONVERTTOSTRING.copyPost:
        MOVE.B    (A3)+,(A0)+
        DBF       D7,CONVERTTOSTRING.copyPost
CONVERTTOSTRING.donePost:
        LEA       -ctsSig(A6),A3                ; the digits before the decimal character
        MOVEQ     #0,D5
        MOVE.B    (A3)+,D5
        SUB.W     D6,D5                         ; the digits before the decimal character, 0 if there is none
        ADDA.W    D5,A3
        LEA       -x2sPre(A4),A0
        MOVE.B    D5,(A0)+
        SUBQ.W    #1,D5
        BLT.S     CONVERTTOSTRING.donePreDec
CONVERTTOSTRING.preDecLoop1:
        MOVE.B    -(A3),(A0)+                   ; the last digit first
        DBF       D5,CONVERTTOSTRING.preDecLoop1
        ; Find the last digit after the decimal character that is not 0. The first digit always
        ; stays.
CONVERTTOSTRING.donePreDec:
        MOVE.W    -x2sLastSig(A4),D0
        SUBI.W    #x2sPost-1,D0
        LEA       0(A4,D0.W),A0
CONVERTTOSTRING.eatZeroes:
        CMPI.B    #'0',-(A0)
        BNE.S     CONVERTTOSTRING.LOUT
        CMPI.W    #1,-x2sLastSig(A4)
        BEQ.S     CONVERTTOSTRING.LOUT
        SUBQ.W    #1,-x2sLastSig(A4)
        BRA.S     CONVERTTOSTRING.eatZeroes
CONVERTTOSTRING.LOUT:
        MOVEM.L   (SP)+,D4-D7/A2-A4
        MOVE.W    #$E,D0
        BRA.W     STDUNLINK
