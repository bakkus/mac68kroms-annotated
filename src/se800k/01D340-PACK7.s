; 01D340-PACK7.s
; PACK 7: binary and decimal conversion (Toolbox/SANE/BinDec.a, Str2Dec.a, Dec2Str.a)
; $01D340-$01D88E
;
; This package converts numbers to text, and text to numbers. A selector on the stack selects one of
; 5 routines. No code in this ROM calls the package.
;
; INTEGERS. NumToString and StringToNum convert between a 32-bit integer in D0 and the Pascal string
; at A0. NumToString is in Pack7Select, and StringToNum is in Pack7Select1.
;
; DECIMAL RECORDS. The other 3 routines do not make a binary number. The routines _pstr2dec and
; _cstr2dec change a text into a decimal record, and _dec2str changes the record into a text. PACK 4
; converts between the record and a binary number (FOD2B and FOB2D). Thus a program makes 2 calls
; for each direction.
;
;     decimal record    byte 0    the sign: 1 = negative
;                       word 2    the exponent, a power of 10
;                       byte 4    the digits, a Pascal string. The decimal point is after the last
;                                 digit. 0 = zero, I = infinity, N and hexadecimal digits = a NaN,
;                                 ? = the number was too large for FOB2D
;     DecForm record    byte 0    the style: 0 = FloatDecimal, 1 = FixedDecimal
;                       word 2    the number of digits. FixedDecimal: only those after the point
;
; A record from a text has 20 digits or less. If the text has more, AppendDigit combines digit 20
; and all digits after it into one. PACK 4 uses it only to know that the first 19 digits are not the
; full number. The exponent of such a record is that of the first 19 digits.
;
; THE SCAN. The routines _pstr2dec and _cstr2dec use the same code. The position in the code is the
; state of the scan, and each character selects the next state. At the end of the text, ScanChar
; does not return to its caller, but goes to the end of the scan. If the last characters are not a
; part of the number, BackUp goes back to the last correct position.
;
; FAULTS. Pack7Select and ScanChar have faults.

; The header of the resource, the same as that of a memory block: a tag and the size ($54E). Then comes the offset of the master pointer.
; DoRomEntry in the Resource Manager reads this offset and makes the handle in the heap zone for the ROM resources.
        DC.L      $C000054E,$0000005C

;---------------------------------------------------------------------------------------------------
; _PACK_7_                                                                                  $01D348
;
; The Binary-Decimal Conversion Package, PACK 7: conversions between numbers and text. A routine
; selector on the stack selects one of 5 routines.
;
; In:    4(SP).W  selector: 0 = NumToString, 1 = StringToNum, 2 = _pstr2dec, 3 = _dec2str, 4 =
;        _cstr2dec
; Out:   see each routine
; Uses:  D0, D1, A0, A1. Selector 0 changes none of them, selector 1 changes only D0
; Map:   _PACK_7_
; Apple: Toolbox/SANE/BinDec.a:62-73
;---------------------------------------------------------------------------------------------------
_PACK_7_:
        BRA.S     Pack7Select                   ; skip the header of the package
        DC.W      0                             ; flags
        DC.B      'PACK'                        ; resource type
        DC.W      7                             ; resource ID
        DC.W      1                             ; version

;---------------------------------------------------------------------------------------------------
; Pack7Select                                                                               $01D354
;
; Finds the routine for the selector. Selector 0, NumToString, continues here: it changes a 32-bit
; integer into a Pascal string. The string has a minus sign only for a negative number, and no zeros
; at the start.
;
; NumToString:
; In:    D0.L     the integer
;        A0       address for the string
;        4(SP).W  selector
; Out:   (A0)     the string, 11 characters or less. All registers keep their values.
; Uses:  D0, D1, A0, A1. Selector 0, NumToString, changes none of them. Selector 1 changes only D0.
;        D0 does not get the address of the string. This is different from Inside Macintosh.
; Name:  ours. Apple: LBIN2DEC, BinDec.a:93
; Apple: Toolbox/SANE/BinDec.a:72-157
; Doc:   Inside Macintosh: Text, chapter 5, NumToString
;---------------------------------------------------------------------------------------------------
Pack7Select:
        SUBQ.W    #1,4(SP)
        BPL.S     Pack7Select1                  ; selector 1 or more
        ; Remove the selector: the return address moves up by one word.
        MOVE.L    (SP),2(SP)
        ADDQ.W    #2,SP
        ; D1 to D5 get the number as 10 decimal digits, 2 in the low byte of each register.
        MOVEM.L   D0-D6/A1,-(SP)
        MOVEQ     #0,D1
        MOVEQ     #0,D2
        MOVEQ     #0,D3
        MOVEQ     #0,D4
        MOVEQ     #0,D5
        MOVEQ     #$1F,D6                       ; 32 bits
        LEA       1(A0),A1                      ; the first character comes after the length byte
        TST.L     D0
        BGT.S     Pack7Select.nextBit
        BMI.S     Pack7Select.negative
        MOVE.B    #'0',(A1)+                    ; only here is a zero at the start correct
        BRA.S     Pack7Select.length
Pack7Select.negative:
        MOVE.B    #'-',(A1)+
        ; NEG does not change $80000000. This is correct, because the loop reads D0 as a positive
        ; number of 32 bits.
        NEG.L     D0
        ; For each bit of D0, from the highest: multiply the decimal number by 2 and add the bit.
        ; ADD puts the bit into the X flag, and each ABCD adds X and gives its carry to the next
        ; one. DBF does not change X.
Pack7Select.nextBit:
        ADD.L     D0,D0
        ABCD      D5,D5
        ABCD      D4,D4
        ABCD      D3,D3
        ABCD      D2,D2
        ABCD      D1,D1
        DBF       D6,Pack7Select.nextBit        ; D6 = -1 at the end: the mark "no digit at this time"
        BSR.S     BD1OUT                        ; D1, the 2 highest digits
        MOVE.B    D2,D1
        BSR.S     BD1OUT
        MOVE.B    D3,D1
        BSR.S     BD1OUT
        MOVE.B    D4,D1
        BSR.S     BD1OUT
        MOVE.B    D5,D1
        BSR.S     BD1OUT
Pack7Select.length:
        MOVE.W    A1,D0                         ; length = end - start - 1
        SUB.W     A0,D0
        SUBQ.B    #1,D0
        MOVE.B    D0,(A0)                       ; length byte
        MOVEM.L   (SP)+,D0-D6/A1
        RTS

;---------------------------------------------------------------------------------------------------
; BD1OUT                                                                                    $01D3B6
;
; Writes 2 decimal digits of NumToString. It calls BD1DIGOUT for the high digit and continues into
; it for the low digit.
;
; In:    D1.W  the 2 digits, 4 bits each, in the low byte
;        D6.W  negative = no digit at this time
;        A1    address for the text
; Out:   A1, D6  as BD1DIGOUT
; Uses:  D1, D6, A1
; Name:  Apple, BinDec.a:164
; Apple: Toolbox/SANE/BinDec.a:164-167
;---------------------------------------------------------------------------------------------------
BD1OUT:
        ROR.W     #4,D1                         ; the low byte has only the high digit, and the low digit is in bits 15 to 12
        BSR.S     BD1DIGOUT
        ROL.W     #4,D1                         ; BD1DIGOUT made the low byte 0: it gets only the low digit

;---------------------------------------------------------------------------------------------------
; BD1DIGOUT                                                                                 $01D3BC
;
; Writes one decimal digit of NumToString, but not a zero at the start of the number.
;
; In:    D1.B  the digit, 0 to 9
;        D6.W  negative = no digit at this time
;        A1    address for the text
; Out:   A1    after the text
;        D1.B  0, for BD1OUT
;        D6    0 after the first digit that is not zero
; Uses:  D1, D6, A1
; Apple: Toolbox/SANE/BinDec.a:173-186
;---------------------------------------------------------------------------------------------------
BD1DIGOUT:
        TST.W     D6
        BPL.S     BD1DIGOUT.write               ; after the first digit: write all digits
        TST.B     D1
        BEQ.S     BD1DIGOUT.skip                ; a zero at the start: no text
        MOVEQ     #0,D6                         ; write each digit from here
BD1DIGOUT.write:
        ORI.B     #'0',D1
        MOVE.B    D1,(A1)+
        SUB.B     D1,D1
BD1DIGOUT.skip:
        RTS
Pack7Select1:
        ; The selector is 1 or more. D0 = selector less 1, and the return address moves to the
        ; position of the selector.
        MOVE.W    4(SP),D0
        MOVE.L    (SP),2(SP)
        ADDQ.W    #2,SP
        SUBQ.W    #1,D0
        BPL.S     BD1DIGOUT.select2             ; selector 2 or more
        ; Selector 1, StringToNum: changes the Pascal string at A0 into a 32-bit integer in D0. The
        ; string can start with a plus or minus sign. All other registers keep their values.
        ; The code does not examine the characters: it uses the low 4 bits of each. It also does not
        ; find an overflow. The result is then the correct number modulo 2 to the power 32.
        MOVEM.L   D1-D3/A0,-(SP)
        MOVEQ     #0,D0                         ; the number
        MOVEQ     #0,D1
        MOVEQ     #0,D3                         ; 1 = negative
        MOVE.B    (A0)+,D2                      ; length
        BEQ.S     BD1DIGOUT.numDone             ; no characters: 0
        CMPI.B    #'+',(A0)
        BEQ.S     BD1DIGOUT.skipSign
        CMPI.B    #'-',(A0)
        BNE.S     BD1DIGOUT.digit
        MOVEQ     #1,D3
BD1DIGOUT.skipSign:
        ADDQ.L    #1,A0
        SUBQ.B    #1,D2
        BEQ.S     BD1DIGOUT.numDone             ; only a sign: 0
BD1DIGOUT.digit:
        MOVEQ     #$F,D1
        AND.B     (A0)+,D1
        ADD.L     D0,D0                         ; 2 times the number
        ADD.L     D0,D1                         ; + the digit
        LSL.L     #2,D0                         ; 8 times the number
        ADD.L     D1,D0                         ; 10 times the number + the digit
        SUBQ.B    #1,D2
        BNE.S     BD1DIGOUT.digit
        TST.B     D3
        BEQ.S     BD1DIGOUT.numDone
        NEG.L     D0
BD1DIGOUT.numDone:
        MOVEM.L   (SP)+,D1-D3/A0
        RTS
        ; Selectors 2, 3 and 4. With a selector above 4 the routine returns. Only the selector
        ; goes away: the arguments stay on the stack. A negative selector does not come here: the
        ; BPL at Pack7Select sends it to the code of selector 0. Only -32768 comes here, because it
        ; becomes 32767 there.
BD1DIGOUT.select2:
        SUBQ.W    #1,D0
        BMI.S     BD1DIGOUT.toPstr              ; 2
        BEQ.S     BD1DIGOUT.toDec2Str           ; 3
        CMPI.W    #1,D0
        BEQ.S     BD1DIGOUT.toCstr              ; 4
        RTS
BD1DIGOUT.toPstr:
        JMP       _pstr2dec(PC)
BD1DIGOUT.toDec2Str:
        JMP       _dec2str(PC)
BD1DIGOUT.toCstr:
        JMP       _cstr2dec(PC)                 ; jumps to the next instruction
        ; _cstr2dec and _pstr2dec change text into a decimal record. D2B in PACK 4 can then change
        ; the record into a binary number. The text of _cstr2dec is a C string, and that of
        ; _pstr2dec is a Pascal string. All other code is the same.
        ; PROCEDURE _pstr2dec(s: DecStr; VAR index: INTEGER; VAR d: Decimal; VAR validPrefix:
        ; BOOLEAN).
        ; The text can have spaces and tabs, a sign, digits with a decimal point, and an exponent
        ; after E. INF, the infinity sign, NAN and NAN(code) are also correct.
        ; In: 16(SP).L = the string, 12(SP).L = address of the index, 8(SP).L = address of the
        ;     record, 4(SP).L = address of validPrefix. The index is the position in the string at
        ;     which the scan starts.
        ; Out: the index after the last character that is a part of the number. If there is no
        ;      number, the index does not change, and the record has a signaling NaN with the code
        ;      $11. The Boolean validPrefix is 1 if the scan came to the end of the string: more
        ;      characters can possibly continue the number. The exit removes the arguments from the
        ;      stack.
        ; The scan is a machine with states. Each state is a piece of code, and the next character
        ; selects the jump to the next state. D4 bit 31 = 1 for a C string. D6 = a position to go
        ; back to if the characters after it are not correct, or -1 if there is no such position.
        ; D1 = a correction for the exponent: +1 for each digit after the first 19, -1
        ; for each digit after the decimal point. D2.B = number of digits in the record. D5 = the
        ; exponent in the text. A0 = next character, A1 = the record, A2 = the last digit in the
        ; record, A3 = the last character of a Pascal string.
_cstr2dec: MOVEQ     #1,D1                      ; bit 31 = 1: a C string
        ROR.L     #1,D1
        BRA.S     BD1DIGOUT.start
_pstr2dec: MOVEQ     #0,D1
BD1DIGOUT.start:
        LINK.W    A6,#0
        MOVEM.L   D2-D7/A2-A3,-(SP)
        MOVEM.L   scRecord(A6),D4-D6            ; D4 = record, D5 = address of the index, D6 = string
        ; Remove the high byte of the address, because CMPA compares A0 and A3 with 32 bits.
        AND.L     Lo3Bytes,D6
        MOVEA.L   D6,A0
        MOVEA.L   D5,A1
        MOVEQ     #0,D6
        MOVE.B    (A0),D6                       ; length byte. A C string does not use it.
        LEA       0(A0,D6.W),A3                 ; A3 = the last character
        ADDA.W    (A1),A0                       ; A0 = the first character of the scan
        MOVE.L    A0,D6                         ; no number at this time: go back to the start
        MOVEA.L   D4,A1
        LEA       decSig(A1),A2
        MOVE.L    D1,D4                         ; D4 = the flags
        ; The constants '0' in D4 and '9' in D7 have no function. Each CMPI has its character in the
        ; instruction.
        ADDI.B    #$30,D4
        MOVEQ     #$39,D7
        MOVEQ     #0,D0
        MOVEQ     #0,D1
        MOVEQ     #0,D2
        MOVEQ     #0,D3
        MOVEQ     #0,D5
        CLR.L     (A1)                          ; sign and exponent = 0
        ; The record starts as the NaN N0011. This is the result if there is no number in the text.
        MOVE.L    #$054E3030,(A2)               ; length 5, N, 0, 0
        MOVE.W    #'11',4(A2)
BD1DIGOUT.blanks:
        BSR.W     ScanChar
        CMPI.B    #$20,D0                       ; space
        BEQ.S     BD1DIGOUT.blanks
        CMPI.B    #$CA,D0                       ; $CA: the space that does not break a line
        BEQ.S     BD1DIGOUT.blanks
        CMPI.B    #9,D0                         ; tab
        BEQ.S     BD1DIGOUT.blanks
        CMPI.B    #'+',D0
        BEQ.S     BD1DIGOUT.afterSign
        CMPI.B    #'-',D0
        BNE.S     BD1DIGOUT.leadZeros
        ADDQ.B    #1,(A1)                       ; sign of the record = 1
BD1DIGOUT.afterSign:
        BSR.S     ScanChar
        ; Zeros at the start do not go into the record. Bit scZero keeps the information that there
        ; was one: 0 is a correct number.
BD1DIGOUT.leadZeros:
        CMPI.B    #'0',D0
        BCS.S     BD1DIGOUT.belowZero
LeadZero:
        BHI.S     BD1DIGOUT.aboveZero
        BSET      #scZero,D4
        MOVEQ     #-1,D6                        ; the text until here is a number
        BSR.S     ScanChar
        BRA.S     BD1DIGOUT.leadZeros
BD1DIGOUT.belowZero:
        CMPI.B    #'.',D0
        BEQ.W     ScanPoint
        TST.W     D4                            ; was there a zero?
        BPL.W     BackUp                        ; no: there is no number
        BRA.W     NumberEnd                     ; yes: the number is 0
BD1DIGOUT.aboveZero:
        CMPI.B    #'9',D0
        BLS.S     BD1DIGOUT.digits
        TST.W     D4                            ; a letter or a symbol
        BPL.W     ScanInfNaN                    ; no zero before it: INF or NAN?
        BRA.W     ScanExponent                  ; after a zero: E?
BD1DIGOUT.digits:
        MOVEQ     #-1,D6                        ; the text until here is a number
BD1DIGOUT.moreDigits:
        BSR.S     AppendDigit
        BCS.S     BD1DIGOUT.endInteger
        CMPI.B    #'9',D0
        BLS.S     BD1DIGOUT.moreDigits
BD1DIGOUT.endInteger:
        CMPI.B    #'.',D0
        BNE.W     ScanExponent                  ; E?
        BSR.S     ScanChar
        BCS.W     NumberEnd                     ; the number ends with the decimal point
        BRA.S     ScanFraction

;---------------------------------------------------------------------------------------------------
; AppendDigit                                                                               $01D4FC
;
; Puts a digit of the text into the decimal record and gets the next character. The record has space
; for 20 digits. The 20th tells only if the number has more digits that are not zero: all digits
; from the 20th are combined in it with OR.
;
; In:    D0.B  the digit, a character
;        D1.W  correction for the exponent
;        D2.B  number of digits in the record
;        A2    the last digit in the record
; Out:   as ScanChar: D0.B = the next character, and the condition codes
;        D1.W  + 1 if the digit is not one of the first 19
;        D2.B, A2  changed for the new digit
; Uses:  D0-D7, A0-A3, A6. D3-D7, A1, A3 and A6 change only at the end of the text,
;        where the package ends
; Apple: Toolbox/SANE/Str2Dec.a:380-395
;---------------------------------------------------------------------------------------------------
AppendDigit:
        CMPI.B    #19,D2
        BLT.S     AppendDigit.append            ; less than 19 digits
        BGT.S     AppendDigit.combine           ; 20 digits: no space
        ADDQ.W    #1,D1                         ; digit 20: the record has its value after the decimal point
AppendDigit.append:
        ADDQ.L    #1,A2
        MOVE.B    D0,(A2)
        ADDQ.B    #1,D2
        BRA.S     ScanChar
AppendDigit.combine:
        OR.B      D0,(A2)
        ADDQ.W    #1,D1

;---------------------------------------------------------------------------------------------------
; ScanChar                                                                                  $01D512
;
; Gets the next character of the text. At the end of the text it does not return: it ends the scan
; and goes to the exit of _pstr2dec.
;
; In:    D4    bit 31 = 1: a C string
;        D6    the position to go back to, or -1
;        A0    the next character
;        A3    the last character of a Pascal string
; Out:   D0.B  the character
;        CCR   the character compared with '0': C = 1 if it is below '0'
;        A0    after the character
; Uses:  D0, D2-D7, A0-A3, A6. D2-D7, A1-A3 and A6 change only at the end of the text,
;        where the package ends
; Name:  ours. Apple: GetChar, Str2Dec.a:404
; Apple: Toolbox/SANE/Str2Dec.a:404-436
;---------------------------------------------------------------------------------------------------
ScanChar:
        TST.L     D4
        BPL.S     ScanChar.pascal               ; a Pascal string
        MOVE.B    (A0)+,D0
        BEQ.S     ScanChar.endText              ; the zero byte at the end
        BRA.S     ScanChar.compare
ScanChar.pascal:
        CMPA.L    A0,A3
        BLT.S     ScanChar.endPascal            ; after the last character
        MOVE.B    (A0)+,D0
ScanChar.compare:
        CMPI.B    #'0',D0
        RTS
        ; The end of the text. A0 goes one position too far, as for a C string. NumberEnd corrects
        ; this. The return address stays on the stack, and the UNLK at the exit removes it.
ScanChar.endPascal:
        ADDQ.L    #1,A0
ScanChar.endText:
        BSET      #scValid,D4
        TST.L     D6                            ; is the text before this a full number?
        BPL.W     BackUp                        ; no: go back
        BRA.W     NumberEnd                     ; yes
ScanPoint:
        ; State 6 of Apple's source: a decimal point with no digit before it except zeros. Zeros
        ; after the point do not go into the record, but each one makes the exponent 1 smaller.
        BSR.S     ScanChar
        BEQ.S     ScanChar.pointZero            ; a zero
        BCS.S     ScanChar.notDigit             ; not a digit
        CMPI.B    #'9',D0
        BLS.S     ScanChar.fraction             ; a digit from 1 to 9
ScanChar.notDigit:
        TST.W     D4                            ; was there a zero?
        BPL.W     BackUp                        ; no: a point alone is not a number
        BRA.S     ScanExponent                  ; yes: E?
ScanChar.pointZero:
        BSET      #scZero,D4
        MOVEQ     #-1,D6                        ; the text until here is a number
        SUBQ.W    #1,D1
        BRA.S     ScanPoint
        ; State 7: the digits after the decimal point. Each makes the exponent 1 smaller.
ScanChar.fraction:
        MOVEQ     #-1,D6                        ; the text until here is a number
        SUBQ.W    #1,D1
        BSR.S     AppendDigit
        BCS.S     NumberEnd                     ; below '0': the end
ScanFraction:
        CMPI.B    #'9',D0
        BLS.S     ScanChar.fraction
ScanExponent:
        ; State 8: the exponent. If no digit follows the E, as in 3E-, the number ends before the E.
        ;          D6 keeps the position of the E for this.
        MOVE.L    A0,D6
        SUBQ.L    #1,D6
        CMPI.B    #'E',D0
        BEQ.S     ScanChar.afterE
        CMPI.B    #'e',D0
        BNE.S     NumberEnd                     ; no exponent: the end
ScanChar.afterE:
        BSR.S     ScanChar
        CMPI.B    #'+',D0
        BEQ.S     ScanChar.nextExp
        CMPI.B    #'-',D0
        BNE.S     ScanChar.expDigit
        BSET      #scNegExp,D2
ScanChar.nextExp:
        BSR.S     ScanChar
ScanChar.expDigit:
        CMPI.B    #'0',D0
        BCS.S     ScanChar.endExp               ; not a digit
        CMPI.B    #'9',D0
        BHI.S     ScanChar.endExp
        MOVEQ     #-1,D6                        ; the text until here is a number
        ANDI.W    #$F,D0
        MULU.W    #10,D5
        ADD.W     D0,D5
        ; An exponent from 8192 stops at 8192, above the range of the extended format. But the
        ; test sees only the low word: 65536 to 73727 become 0 to 8191.
        CMPI.W    #scMaxExp,D5
        BCS.S     ScanChar.expOK
        MOVE.W    #scMaxExp,D5
ScanChar.expOK:
        BRA.S     ScanChar.nextExp
ScanChar.endExp:
        TST.L     D6                            ; were there digits?
        BPL.W     BackUp                        ; no: go back to the E
NumberEnd:
        ; NumberEnd: the scan read one character too many. BackUp comes to .finish with the correct
        ;            position.
        SUBQ.L    #1,A0
ScanChar.finish:
        TST.B     D2                            ; digits in the record?
        BNE.S     ScanChar.nonZero
        TST.W     D4                            ; was there a zero?
        BPL.S     ScanChar.exit                 ; no: the NaN in the record stays
        MOVE.W    #$0130,(A2)                   ; length 1, '0'. The exponent is 0.
        BRA.S     ScanChar.exit
ScanChar.nonZero:
        TST.L     D2                            ; bit scNegExp
        BPL.S     ScanChar.trim
        NEG.W     D5
        ; Remove zeros at the end of the digits. Each one makes the exponent 1 larger. Digit 20 is
        ; different: AppendDigit counted it in D1.
ScanChar.trim:
        CMPI.B    #'0',decSig(A1,D2.W)          ; the last digit
        BNE.S     ScanChar.store
        SUBQ.B    #1,D2
        CMPI.B    #19,D2                        ; was it digit 20?
        BEQ.S     ScanChar.trimNext
        ADDQ.W    #1,D5
ScanChar.trimNext:
        BRA.S     ScanChar.trim
ScanChar.store:
        MOVE.B    D2,decSig(A1)                 ; length
        ADD.W     D1,D5                         ; the exponent in the text + the correction
        MOVE.W    D5,decExp(A1)
        ; The exit. The index is the position after the number, from the start of the string.
ScanChar.exit:
        SUBA.L    scString(A6),A0
        MOVEA.L   scIndex(A6),A1
        MOVE.W    A0,(A1)
        MOVEA.L   scReturn(A6),A0               ; the return address
        MOVEA.L   scPrefix(A6),A1
        SWAP      D4                            ; bit scValid goes to bit 0
        MOVE.B    D4,(A1)
        MOVEM.L   -scRegs(A6),D2-D7/A2-A3
        UNLK      A6
        ADDA.W    #scArgs,SP
        JMP       (A0)
ScanInfNaN:
        ; State 99: the text does not start as a number. Is it the infinity sign, INF or NAN? Small
        ;           letters are also correct.
        CMPI.B    #$B0,D0                       ; $B0: the infinity sign
        BEQ.W     ScanChar.infinity
        SUBQ.L    #1,A0                         ; read the character again, as a capital
        MOVEQ     #'I',D3
        BSR.W     GetMapped
        BEQ.W     ScanChar.inf                  ; I
        CMPI.B    #'N',D0
        BNE.S     BackUp
        MOVEQ     #'A',D3
        BSR.W     GetMapped
        BNE.S     BackUp
        MOVEQ     #'N',D3
        BSR.W     GetMapped
        BNE.W     BackUp
        ; NAN with no code gives N4000, a quiet NaN with the code 0. A2 goes to the last 2 digits,
        ; the code.
        MOVE.L    #$054E3430,(A2)+              ; length 5, N, 4, 0
        MOVE.W    #'00',(A2)
        MOVE.L    A0,D6                         ; the text until here is correct
        BSR.W     ScanChar
        CMPI.B    #'(',D0
        BNE.S     BackUp                        ; no code
        MOVEQ     #0,D3                         ; D3 = the code
ScanChar.codeDigit:
        BSR.W     ScanChar
        BCS.S     ScanChar.endCode
        CMPI.B    #'9',D0
        BHI.S     BackUp                        ; a letter: go back to the (
        MULU.W    #10,D3
        ANDI.W    #$F,D0
        ADD.W     D0,D3
        BRA.S     ScanChar.codeDigit
ScanChar.endCode:
        CMPI.B    #')',D0
        BNE.S     BackUp
        ; Write the code as 2 hexadecimal digits. The two ROR exchange the bytes of D0, so that the
        ; low digit comes last. Only the low 8 bits of the code have an effect: 256 gives the code
        ; 0.
        BSR.S     NibOut                        ; the low digit
        ROR.W     #8,D0
        ROR.B     #4,D3
        BSR.S     NibOut                        ; the high digit
        ROR.W     #8,D0
        MOVE.W    D0,(A2)
        BRA.S     ScanChar.complete
BackUp:
        ; BackUp: the last characters are not a part of the number. Go back to the last good
        ;         position.
        MOVEA.L   D6,A0
        BRA.W     ScanChar.finish
ScanChar.inf:
        MOVEQ     #'N',D3
        BSR.S     GetMapped
        BNE.S     BackUp
        MOVEQ     #'F',D3
        BSR.S     GetMapped
        BNE.S     BackUp
ScanChar.infinity:
        MOVE.W    #$0149,(A2)                   ; length 1, 'I'
        ; INF and NAN(code) are complete here. validPrefix becomes 1 only if the string ends here
        ; too.
ScanChar.complete:
        MOVEQ     #-1,D6
        TST.L     D4
        BPL.S     ScanChar.pascalEnd            ; a Pascal string
        MOVE.B    (A0),D0
        BNE.W     ScanChar.exit                 ; not the end of the C string
        BRA.S     ScanChar.atEnd
ScanChar.pascalEnd:
        CMPA.L    A0,A3
        BGE.W     ScanChar.exit                 ; not the end
ScanChar.atEnd:
        BSET      #scValid,D4
        BRA.W     ScanChar.exit

;---------------------------------------------------------------------------------------------------
; GetMapped                                                                                 $01D6AC
;
; Gets the next character, changes a small letter to a capital, and compares it with the letter that
; the caller looks for.
;
; In:    D3.B  the letter
;        D4, D6, A0, A3  as for ScanChar
; Out:   D0.B  the character
;        CCR   Z = 1: it is the letter
; Uses:  D0, D2-D7, A0-A3, A6. D2-D7, A1-A3 and A6 change only at the end of the text,
;        where the package ends
; Apple: Toolbox/SANE/Str2Dec.a:725-734
;---------------------------------------------------------------------------------------------------
GetMapped:
        BSR.W     ScanChar
        CMPI.B    #'a',D0
        BCS.S     GetMapped.compare
        CMPI.B    #'z',D0
        BHI.S     GetMapped.compare
        SUBI.B    #$20,D0
GetMapped.compare:
        CMP.B     D3,D0
        RTS

;---------------------------------------------------------------------------------------------------
; NibOut                                                                                    $01D6C4
;
; Changes 4 bits into a hexadecimal digit. It does not change the high byte of D0, because the
; caller keeps the other digit there.
;
; In:    D3  the value in the low 4 bits
; Out:   D0.B  the character, 0 to 9 or A to F
; Uses:  D0
; Apple: Toolbox/SANE/Str2Dec.a:741-750
;---------------------------------------------------------------------------------------------------
NibOut:
        MOVE.B    #$F,D0
        AND.B     D3,D0
        CMPI.B    #9,D0
        BLS.S     NibOut.digit
        ADDQ.B    #7,D0                         ; with $30: $41, the letter A
NibOut.digit:
        ADDI.B    #'0',D0
        RTS

;---------------------------------------------------------------------------------------------------
; _dec2str                                                                                  $01D6D8
;
; Changes a decimal record into text. The DecForm record selects the style: FloatDecimal gives text
; as -1.25e+3, and FixedDecimal gives text as -1250.00. If the text needs more than 80 characters,
; the result is the string `?`.
;
; PROCEDURE _dec2str(f: DecForm; d: Decimal; VAR s: DecStr)
;
; In:    12(SP).L  address of the DecForm record: style, number of digits
;        8(SP).L   address of the decimal record
;        4(SP).L   address for the string
; Out:   the string. The routine removes the arguments from the stack.
; Uses:  D0, D1, A0, A1
; Name:  Apple, Dec2Str.a:80
; Apple: Toolbox/SANE/Dec2Str.a:80-155
;---------------------------------------------------------------------------------------------------
_dec2str:
        MOVEM.L   D2-D5,-(SP)
        LINK.W    A6,#0
        MOVEA.L   dsForm(A6),A0
        MOVE.L    (A0),D5                       ; D5 = DecForm: style in bit 24, number of digits in the low word
        MOVEA.L   dsString(A6),A0               ; A0 = string
        MOVEA.L   dsRecord(A6),A1               ; A1 = decimal record
        MOVE.L    (A1)+,D4                      ; D4 = sign in bit 24, exponent in the low word
        ADDQ.W    #1,A0                         ; after the length byte
        ; D2 = length of the text less 80. Each piece of code adds the length of its text first. If
        ; D2 is more than 0, the text is too long.
        MOVEQ     #-dsMax,D2
        MOVEQ     #0,D1
        MOVE.B    (A1)+,D1                      ; D1 = number of digits in the record
        BEQ.S     _dec2str.isError              ; none: the BEQ at .isError jumps too, because Z is 1
        BTST      #$18,D4                       ; the sign
        BEQ.S     _dec2str.plus
        MOVE.B    #'-',(A0)+
        BRA.S     _dec2str.signDone
_dec2str.plus:
        BTST      #$18,D5                       ; style
        BNE.S     _dec2str.kind                 ; FixedDecimal: no character for plus
        MOVE.B    #$20,(A0)+                    ; FloatDecimal: a space
_dec2str.signDone:
        ADDQ.W    #1,D2
_dec2str.kind:
        MOVE.B    (A1),D0                       ; first character of the digits
        CMPI.B    #'?',D0                       ; the conversion in PACK 4 had an overflow
_dec2str.isError:
        BEQ.W     DecError
        ORI.B     #$20,D0                       ; a capital becomes a small letter
        CMPI.B    #'i',D0
        BEQ.W     DecInf
        CMPI.B    #'n',D0
        BNE.S     DecNumber                     ; a number
        ; A NaN. Write NAN( ), with 3 decimal digits for the code. The code comes from hexadecimal
        ; digits 3 and 4 after the N. In a NaN of SANE, these digits are the 8-bit code.
        MOVE.B    #'N',(A0)+
        MOVE.B    #'A',(A0)+
        MOVE.B    #'N',(A0)+
        MOVE.B    #'(',(A0)+
        MOVE.B    #')',3(A0)                    ; after the 3 digits
        ADDQ.W    #5,D2                         ; 5 of the 8 characters. The digits add the other 3.
        MOVEQ     #0,D3
        CMPI.B    #5,D1                         ; N and 4 digits
        BLE.S     _dec2str.code
        MOVEQ     #5,D1                         ; ignore the digits after these
_dec2str.code:
        BSR.S     Hex2Bin                       ; the low digit of the code
        MOVE.L    D3,D0
        BSR.S     Hex2Bin                       ; the high digit
        ASL.B     #4,D3
        OR.L      D0,D3
CodeToText:
        MOVEQ     #4,D0                         ; 2 times the number of digits less 1: always write 3 digits
        BRA.S     WriteNumber

;---------------------------------------------------------------------------------------------------
; Hex2Bin                                                                                   $01D75E
;
; Gets the value of one hexadecimal digit in the code of a NaN. If there are no more digits, it does
; not return: it jumps to the code that writes the number.
;
; In:    D1.W  position after the digit. The N is at position 0.
;        A1    the characters
;        D3    the result until here
; Out:   D3.B  value of the digit, 0 to 15
;        D1.W  decreased by 1
; Uses:  D0-D5, A0, A1, A6. D0, D2, D4, D5, A0, A1 and A6 change only when no digit is left:
;        then the package writes the code and ends
; Name:  Apple, Dec2Str.a:148
; Apple: Toolbox/SANE/Dec2Str.a:148-155
;---------------------------------------------------------------------------------------------------
Hex2Bin:
        SUBQ.W    #1,D1
        BLE.S     CodeToText                    ; only the N is left. The return address stays on the stack until the UNLK.
        MOVE.B    0(A1,D1.W),D3
        CMPI.B    #'9',D3
        BLE.S     Hex2Bin.digit
        SUBQ.B    #7,D3                         ; the letter A: $41 becomes $3A
Hex2Bin.digit:
        ANDI.B    #$F,D3
        RTS
DecNumber:
        ; A number. Zero gets one digit and the exponent 0.
        CMPI.B    #'0',(A1)
        BNE.S     Hex2Bin.notZero
        MOVEQ     #1,D1
        MOVEQ     #0,D4
Hex2Bin.notZero:
        BTST      #$18,D5                       ; style
        BNE.W     DecFixed                      ; FixedDecimal
        ; FloatDecimal: the first digit, the decimal point, the other digits, zeros, then the
        ; exponent. DecForm does not limit the digits: if the record has more, the text gets all of
        ; them. FOB2D with the same DecForm record gives the correct number.
        TST.W     D5                            ; number of digits of the DecForm record
        BGT.S     Hex2Bin.oneDigit
        MOVEQ     #1,D5                         ; 1 or more
Hex2Bin.oneDigit:
        MOVEQ     #1,D0
        BSR.S     AddDigits
        MOVE.W    D1,D3
        EXT.L     D3
        SUBQ.L    #1,D3                         ; D3 = number of digits after the point
        BGT.S     Hex2Bin.point
        CMPI.W    #1,D5                         ; only 1 digit and no zeros: no point
        BLE.S     Hex2Bin.exponent
Hex2Bin.point:
        BSR.S     AddPoint
        MOVE.W    D3,D0
        BSR.S     AddDigits
        MOVE.W    D5,D0                         ; zeros, if the record has less digits
        SUB.W     D1,D0
        BSR.S     AddZeros
Hex2Bin.exponent:
        ADDQ.W    #2,D2                         ; e and its sign
        BGT.S     DecError
        MOVE.B    #'e',(A0)+
        ; In the record, the decimal point is after the last digit. Here it is after the first
        ; digit. Thus the exponent becomes larger by the number of digits after the point.
        EXT.L     D4
        ADD.L     D4,D3
        BLT.S     Hex2Bin.negExp
        MOVE.B    #'+',(A0)+
        BRA.S     Hex2Bin.expDigits
Hex2Bin.negExp:
        MOVE.B    #'-',(A0)+
        NEG.L     D3
Hex2Bin.expDigits:
        MOVEQ     #0,D0                         ; start with the smallest power of 10
WriteNumber:
        ; Write D3 as a decimal number. D0 selects a row in the table of powers of 10. First find
        ; the number of digits. Then divide by each power, from the largest to the smallest. The
        ; code of a NaN starts with D0 = 4, thus it always gets 3 digits.
        LEA       DecPowers(PC),A1
Hex2Bin.size:
        ADDQ.W    #2,D0
        CMP.W     -2(A1,D0.W),D3
        BCS.S     Hex2Bin.lower                 ; D3 is smaller than this power
        CMPI.B    #8,D0                         ; the table has 4 rows
        BLT.S     Hex2Bin.size
Hex2Bin.divide:
        DIVU.W    -2(A1,D0.W),D3                ; the digit, and the remainder in the high word
Hex2Bin.lastDigit:
        ADDQ.W    #1,D2
        BGT.S     DecError
        ADDI.W    #'0',D3
        MOVE.B    D3,(A0)+
        SWAP      D3                            ; the remainder
        EXT.L     D3
Hex2Bin.lower:
        SUBQ.W    #2,D0                         ; the next smaller power
        BGT.S     Hex2Bin.divide
        BEQ.S     Hex2Bin.lastDigit             ; the digit for 1 needs no division
        BRA.S     DecEnd                        ; complete

;---------------------------------------------------------------------------------------------------
; AddDigits                                                                                 $01D7F2
;
; Copies digits from the decimal record to the string.
;
; In:    D0.W  number of digits, and the condition codes for this number
;        D2.W  length less 80
;        A0    the string
;        A1    the digits
; Out:   D2, A0, A1  changed for the new digits
; Uses:  D0, D2-D5, A0, A1, A6. D3-D5 and A6 change only when the string is too long:
;        then the package ends
; Apple: Toolbox/SANE/Dec2Str.a:237-243
;---------------------------------------------------------------------------------------------------
AddDigits:
        BLE.S     AddDigits.exit                ; none
        ADD.W     D0,D2
        BGT.S     DecError                      ; too long
AddDigits.copy:
        MOVE.B    (A1)+,(A0)+
        SUBQ.W    #1,D0
        BGT.S     AddDigits.copy
AddDigits.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; AddPoint                                                                                  $01D800
;
; Writes a decimal point to the string.
;
; In:    D2.W  length less 80
;        A0    the string
; Out:   D2, A0  changed for the new character. D0 does not change.
; Uses:  D2-D5, A0, A6. D3-D5 and A6 change only when the string is too long:
;        then the package ends
; Name:  Apple, Dec2Str.a:245
; Apple: Toolbox/SANE/Dec2Str.a:245-248
;---------------------------------------------------------------------------------------------------
AddPoint:
        ADDQ.W    #1,D2
        BGT.S     DecError                      ; too long
        MOVE.B    #'.',(A0)+
        RTS
AddOneZero:
        ; The loop of AddZeros.
        ADDQ.W    #1,D2
        BGT.S     DecError                      ; too long
        MOVE.B    #'0',(A0)+

;---------------------------------------------------------------------------------------------------
; AddZeros                                                                                  $01D812
;
; Writes zeros to the string. If the number is 0 or negative, it writes none.
;
; In:    D0.W  number of zeros
;        D2.W  length less 80
;        A0    the string
; Out:   D2, A0  changed for the zeros
; Uses:  D0, D2-D5, A0, A6. D3-D5 and A6 change only when the string is too long:
;        then the package ends
; Name:  Apple, Dec2Str.a:253
; Apple: Toolbox/SANE/Dec2Str.a:250-255
;---------------------------------------------------------------------------------------------------
AddZeros:
        SUBQ.W    #1,D0
        BGE.S     AddOneZero
        RTS
DecError:
        ; The result is `?`: the text is too long, or the record has no digits or a `?`. The jumps
        ; from AddDigits, AddPoint and AddZeros leave a return address on the stack. The UNLK
        ; removes it.
        MOVEA.L   dsString(A6),A0
        MOVE.W    #$013F,(A0)                   ; length 1, '?'
        BRA.S     AddZeros.exit
DecFixed:
        ; FixedDecimal. D3 = number of digits before the decimal point. There are 3 forms: the point
        ; is in the middle of the digits, after them, or before them.
        MOVE.W    D1,D3
        ADD.W     D4,D3
        BLE.S     AddZeros.before               ; before them
        TST.W     D4                            ; exponent
        BGE.S     AddZeros.after                ; after them
        MOVE.W    D3,D0                         ; the point is in the middle
        BSR.S     AddDigits
        BSR.S     AddPoint
        MOVEQ     #0,D0                         ; the digits after the point
        SUB.W     D4,D0
        BRA.S     AddZeros.lastDigits
AddZeros.after:
        MOVE.W    D1,D0                         ; all digits
        BSR.S     AddDigits
        MOVE.W    D4,D0                         ; zeros up to the point
        BSR.S     AddZeros
        MOVE.W    D5,D0                         ; number of digits after the point
        BLE.S     DecEnd                        ; none: no point
        BSR.S     AddPoint
        BSR.S     AddZeros
        BRA.S     DecEnd
AddZeros.before:
        MOVEQ     #1,D0                         ; 0 and the point
        BSR.S     AddZeros
        BSR.S     AddPoint
        MOVEQ     #0,D0
        SUB.W     D3,D0                         ; zeros between the point and the first digit
        BSR.S     AddZeros
        MOVE.W    D1,D0                         ; all digits
AddZeros.lastDigits:
        BSR.S     AddDigits
        MOVE.W    D4,D0                         ; zeros at the end, if the record has less digits after the point than the DecForm record
        ADD.W     D5,D0
        BSR.S     AddZeros
DecEnd:
        ; The exit: the length byte, then the registers.
        MOVEA.L   dsString(A6),A0
        ADDI.W    #dsMax,D2
        MOVE.B    D2,(A0)
AddZeros.exit:
        UNLK      A6
        MOVEM.L   (SP)+,D2-D5/A0                ; A0 = the return address, which is above the registers
        ADDA.W    #$C,SP                        ; the 3 arguments
        JMP       (A0)
DecInf:
        MOVE.B    #'I',(A0)+
        MOVE.B    #'N',(A0)+
        MOVE.B    #'F',(A0)
        ADDQ.W    #3,D2
        BRA.S     DecEnd
DecPowers:
        DC.W      10,100,1000,10000
