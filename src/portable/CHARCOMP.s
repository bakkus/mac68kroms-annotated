; CHARCOMP.s
; Compares two characters
; $019B60-$019B88
;
; This introduction is about the 30 files from CHARCOMP.s to XFORMX2STR.s.
;
; With these routines, a program writes and reads numbers as a user or a country writes them, such
; as '1,234.50' or '(1,234.50)'. They are 4 calls of the trap _ScriptUtil (XVISIBLELENGTH.s):
;
;     Str2Format     XSTR2FORM     makes a record from the text of a format
;     Format2Str     XFORM2STR     makes the text of a format from the record
;     FormatX2Str    XFORMX2STR    makes the text of a number
;     FormatStr2X    XFORMSTR2X    makes a number from a text
;
; The numbers are the 80-bit numbers of SANE. The result of each call is fFormatOK or an error.
; FormatStr2X can also give fBestGuess: the text did not agree with the format, but the routine
; found a number in it.
;
; THE FORMAT is a text such as '#,##0.00;(#,##0.00);zero'. It has 1 to 3 formats: for positive
; numbers, negative numbers and zero. There is a character for each digit. It tells what to write
; before the decimal character if the number has no digit there: tokZeroLead gives 0, tokNonLeader
; gives no text. tokLeadPlacer gives a different character, for example a space.
;
; THE NUMBERPARTS table has the characters with a special use. The caller gives it at each call,
; thus the same record can give the text with the characters of a different country.
;
;     $00   word        the version, 1
;     $02   31 words    entries 1 to 31, a character of 1 or 2 bytes in each, 0 = none. Entries 1 to
;                       14 are the parts, from tokLeftQuote to tokDecPoint. The other entries are
;                       characters that are text in a format also without tokLeftQuote
;     $40   3 texts     the exponents: npPePlus, npPeMinus and npPeMinusPlus
;     $82   a text      npAltNum: 10 digits that are not ASCII
;
; Only Str2Format tests the table (CHECKPARTSINTEGRITY).
;
; THE RECORD is a NumFormatString. It has the start and the flags of each of the 3 formats. It also
; has the position of the decimal character, and the number of digits before and after it. The codes
; of the 3 formats are in formString ($2C). A code below $20 is a part, and all other bytes are
; text. The first format starts at 1. Its field for the start has the end of the last format. Thus
; the end of each format is the start of the next one (NEXTFORMATCLASS).
;
; A NUMBER BECOMES TEXT in XFORMX2STR. CONVERTTOSTRING gets the digits from SANE. APPENDSYMBOL then
; makes the text for one code of the format at a time. It starts at the decimal character and goes
; to the left, thus the last digit is the first one. After that, it makes the text to the right of
; the decimal character. The digits of the exponent are the last step.
;
; A TEXT BECOMES A NUMBER in XFORMSTR2X. It compares the text with the 3 formats, one after the
; other. The digits go into a string that SANE can read. If no format agrees, the routine reads the
; text without a format.
;
; FRAMES AND VECTORS. The routines use the variables of their callers. Thus the address of a frame
; is an argument of many of them. The names show the frame: s2f is Str2Format, f2s is Format2Str,
; x2s is FormatX2Str, s2x is FormatStr2X. 13 routines have a vector in the SMgrRecord at IntlSpec,
; and each call of them goes through it. SMGRINITIALIZE writes these vectors (SMGRINITIALIZE.s).
; While SENDCHAR adds characters to a string, the first byte is its maximum and not its length.

;---------------------------------------------------------------------------------------------------
; CHARCOMP                                                                                  $019B60
;
; Compares two characters. It makes uppercase characters of them first, thus 'e' is equal to 'E'.
;
; In:    6(SP).W  a character of 1 or 2 bytes
;        4(SP).W  the other one
; Out:   8(SP).B  -1 if they are equal, 0 if not. The routine removes the arguments
; Uses:  D0, D1, A0
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:249-272
;---------------------------------------------------------------------------------------------------
CHARCOMP:
        LINK.W    A6,#0
        LEA       $A(A6),A0
        MOVE.W    #2,D0                         ; 2 bytes
        _UpperText
        MOVE.W    (A0),D1
        LEA       8(A6),A0
        MOVE.W    #2,D0
        _UpperText
        CMP.W     (A0),D1
        SEQ       $C(A6)
        MOVE.W    #4,D0                         ; bytes of the arguments
        BRA.W     STDUNLINK
