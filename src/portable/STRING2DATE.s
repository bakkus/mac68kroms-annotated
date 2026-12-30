; STRING2DATE.s
; Finds a date or a time in a text (_String2Date, _String2Time)
; $018C6E-$01920C
;
; The start of VALIDDATE.s also tells about this file.
;
; FAULTS. STRING2DATE, FixValue and STRING2TIME have faults.

;---------------------------------------------------------------------------------------------------
; STRING2DATE                                                                               $018C6E
;
; Finds a date in a text (_String2Date). The tokenizer divides the text into words, numbers and
; separators. The routine takes up to 3 numbers and the names of a day and a month. A word that it
; does not know gives only a warning.
;
; If there is a name of a month, the order of the other 2 numbers comes from the long date of
; 'itl1'. If not, all comes from the short date of 'itl0'. Of 2 numbers, one is the month and one is
; the day. 1 number is the day. The current date gives the parts that are not in the text.
;
; A year below 100 is in the current century. But in the years 91 to 99 of a century, 0 to 10 is in
; the next one, and in the years 0 to 10, 91 to 99 is in the previous one. A year from 100 to 999 is
; in the current 1,000 years.
;
; There are 4 faults. (1) After the name of a month, the routine takes the next word as the name of
; a day, but does not look for it. The number of the day is then not correct, and the result is
; dateTimeInvalid. (2) A number of 65,536 or more loses its high bits: 65,537 is 1. (3) For a number
; with bit 31 = 1, the routine stops without the error bit. (4) If the long date of 'itl1' has the
; year before the day, the text 5 January gives the month 5 and the day 1.
;
; In:    8(A6).L    the selector
;        $C(A6).L   address of the date (LongDateRec) for the result
;        $10(A6).L  address of a long: the length of the text that the routine used
;        $14(A6).L  address of the DateCacheRecord from _InitDateCache
;        $18(A6).L  length of the text
;        $1C(A6).L  address of the text
; Out:   $20(A6).W  0, or bits: longDateFound and warnings. If bit 15 is 1, there is no date
;        the date   era, year, month, day and dayOfWeek. dayOfWeek is 0 if the text has no name
;                   of a day. The other fields do not change
;        the length up to the end of the last part of the date
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilDate.a:2507-3004. PatchPortableROM.a:1508-1762 corrects the
;        first fault
; Doc:   Script Manager, String2Date and String2Time (SpInside Macintosh, The Script Manager)
;---------------------------------------------------------------------------------------------------
STRING2DATE:
        LINK.W    A6,#dtStrings
        MOVEM.L   D3-D7/A2-A4,-(SP)
        BSR.W     DateTimeEntry                 ; the tokens. A3 = the first one, D3 = their number - 1, D5 = -1, D6 = D7 = 0
        TST.W     dtResult(A6)
        BNE.W     DTComExit                     ; no text, or an error of the tokenizer
        ; D4 = the position of the month name in dtNumbers, or -1. D5 = the position of the last
        ; number.
        MOVEQ     #-1,D4
        CLR.W     dtDayFound(A6)
        ; Start with the current date.
        LEA       dcNow(A4),A1
        LEA       dtDate(A6),A0
        MOVE.L    (A1)+,(A0)+                   ; the era and the year
        MOVE.L    (A1)+,(A0)+                   ; month and day
        MOVE.L    (A1)+,(A0)+                   ; hour and minute
        MOVE.W    (A1)+,(A0)+                   ; second
        CLR.W     (A0)+                         ; no day of the week
        MOVE.B    dcAbbrLen(A4),D6              ; D6 = the smallest length of a name
        ; Look at each token.
STRING2DATE.TokenLoop:
        MOVE.W    theToken(A3),D1
        CMPI.W    #tokenLeftParen,D1            ; the first token that is a sign
        BGE.S     STRING2DATE.FoundSeparator
        SUBQ.W    #1,D1                         ; tokenWhite
        BEQ.W     STRING2DATE.TokenLoopEnd
        SUBQ.W    #3,D1                         ; tokenAlpha
        BEQ.S     STRING2DATE.FoundAlpha
        SUBQ.W    #1,D1                         ; tokenNumeric
        BEQ.S     STRING2DATE.NumberToken
        SUBQ.W    #6,D1                         ; tokenAltNum
        BEQ.S     STRING2DATE.NumberToken
        BRA.W     STRING2DATE.TokenLoopEnd      ; the other tokens have no effect
        ; A separator. D7 = the number of separators after the last part.
STRING2DATE.FoundSeparator:
        TST.B     D7
        BEQ.S     STRING2DATE.OneDelimFound
        ORI.W     #tooManySeps,dtResult(A6)
STRING2DATE.OneDelimFound:
        ADDQ.B    #1,D7
        TST.W     D5
        BMI.W     STRING2DATE.TokenLoopEnd      ; before the first number
        BNE.S     STRING2DATE.CheckDateSep
        MOVE.W    D1,dtSep(A6)                  ; after the first number: keep it
        BRA.W     STRING2DATE.TokenLoopEnd
STRING2DATE.CheckDateSep:
        CMP.W     dtSep(A6),D1
        BEQ.W     STRING2DATE.TokenLoopEnd
        ORI.W     #sepNotIntlSep+sepNotConsistent,dtResult(A6)
        BRA.W     STRING2DATE.TokenLoopEnd
        ; A number. Without a separator before it, the separator is a space.
STRING2DATE.NumberToken:
        TST.W     D7
        BNE.S     STRING2DATE.takeNumber
        TST.W     D5
        BLT.S     STRING2DATE.takeNumber        ; the first number
        BNE.S     STRING2DATE.notSecond
        MOVE.W    #tokenWhite,dtSep(A6)
        BRA.S     STRING2DATE.takeNumber
STRING2DATE.notSecond:
        CMPI.W    #tokenWhite,dtSep(A6)
        BEQ.S     STRING2DATE.takeNumber
        ORI.W     #sepNotIntlSep+sepNotConsistent,dtResult(A6)
STRING2DATE.takeNumber:
        MOVEQ     #0,D7
        CMPI.W    #2,D5
        BGE.S     STRING2DATE.ExtrnsToken       ; there are 3 numbers before this one
        MOVEA.L   stringPosition(A3),A0
        JSR       VALIDLONG(PC)
        BMI.W     DTComExit                     ; bit 31 is 1: the end, but no error in the result
        BSR.W     FixValue                      ; only the low word
        BRA.S     STRING2DATE.TokenRecognized
        ; A word. Is it the name of a day or a month?
STRING2DATE.FoundAlpha:
        MOVEQ     #0,D7
        MOVEA.L   stringPosition(A3),A2
        ADDQ.L    #1,A2                         ; after the length byte
        MOVEA.L   A2,A0
        MOVE.L    dtkLength(A3),D0
        _UpperText
        TST.W     D4
        BPL.S     STRING2DATE.SearchForDay      ; there is a month before this word: no comparison with the names of the days, a fault
        CLR.W     -(SP)
        MOVE.L    A2,-(SP)
        MOVE.W    dtkLength+2(A3),-(SP)
        MOVE.W    D6,-(SP)
        PEA       dcNames(A4)                   ; 7 days, then 12 months
        MOVE.W    #15,-(SP)
        MOVE.W    #19,-(SP)
        JSR       MATCHSTRING(PC)
        MOVE.W    (SP)+,D2
        BLE.S     STRING2DATE.ExtrnsToken       ; not found
        SUBQ.W    #7,D2                         ; D2 = the month
        BLE.S     STRING2DATE.SearchForDay      ; it is a day
        CMPI.W    #2,D5
        BGE.S     STRING2DATE.ExtrnsToken       ; there are 3 numbers before this one
        ADDQ.W    #1,D5
        MOVE.W    D5,D1
        ADD.W     D1,D1
        LEA       dtNumbers(A6),A1
        MOVE.W    D2,0(A1,D1.W)
        MOVE.W    D5,D4                         ; D4 = its position
        BRA.S     STRING2DATE.TokenRecognized
STRING2DATE.SearchForDay:
        TST.B     dtDayFound(A6)
        BNE.S     STRING2DATE.ExtrnsToken       ; there is a day before this one
        SLE       dtDayFound(A6)                ; always $FF here
        ADDQ.W    #7,D2                         ; 1 = Sunday
        MOVE.W    D2,dtDate+ldDayOfWeek(A6)
        TST.W     D5
        BMI.S     STRING2DATE.NoWarning         ; before the first number
        ORI.W     #fieldOrderNotIntl,dtResult(A6)
STRING2DATE.NoWarning:
        BRA.S     STRING2DATE.TokenRecognized
STRING2DATE.ExtrnsToken:
        TST.W     dtUnknown(A6)
        BPL.S     STRING2DATE.TokenLoopEnd      ; not the first unknown token
        MOVE.W    D3,dtUnknown(A6)
        BRA.S     STRING2DATE.TokenLoopEnd
STRING2DATE.TokenRecognized:
        MOVE.W    D3,dtLastIndex(A6)
        MOVE.L    A3,dtLastToken(A6)
        ; Stop if there are 3 numbers and the day of the week.
STRING2DATE.TokenLoopEnd:
        ADDA.W    #tokenRecSize,A3
        CMPI.W    #2,D5
        SGE       D0
        AND.B     dtDayFound(A6),D0
        DBNE      D3,STRING2DATE.TokenLoop
        TST.W     D5
        BPL.S     STRING2DATE.CheckRestTokens
        ORI.W     #dateTimeNotFound,dtResult(A6)
        BRA.W     DTComExit
STRING2DATE.CheckRestTokens:
        BSR.W     CheckRest                     ; the tokens after the last part
        ; D2 = the order of the parts: that of the long date if there is a month name, or that of
        ; the short date.
        LEA       CvtTables(PC),A0
        LEA       dtNumbers(A6),A1
        MOVE.B    dcLongOrder(A4),D2
        TST.W     D4
        BPL.S     STRING2DATE.CheckDateOrder    ; there is a month name
        MOVE.B    dcDateOrder(A4),D2
        TST.W     D5
        BEQ.S     STRING2DATE.MonthNotFound     ; only 1 number
        MOVE.W    dtSep(A6),D0
        CMP.W     dcDateSep(A4),D0
        BEQ.S     STRING2DATE.MonthNotFound
        ORI.W     #sepNotIntlSep,dtResult(A6)
        BRA.S     STRING2DATE.MonthNotFound
STRING2DATE.CheckDateOrder:
        ORI.W     #longDateFound,dtResult(A6)
        ANDI.W    #$FFB3,dtResult(A6)           ; without sepNotIntlSep, fieldOrderNotIntl and sepNotConsistent
        TST.W     D5
        BNE.S     STRING2DATE.NotMonthOnly      ; more than the month
        MOVEQ     #1,D5
        MOVE.W    #1,2(A1)                      ; day 1 of the month
STRING2DATE.NotMonthOnly:
        MOVE.W    D4,D0                         ; 6 orders for each position of the month
        MULU.W    #6,D0
        ADD.B     D2,D0
        MOVE.B    0(A0,D0.W),D2                 ; the order with the month at its position
        ; Get the parts from dtNumbers in this order. The table has the position of year, month and
        ; day.
STRING2DATE.MonthNotFound:
        MOVEQ     #0,D1
        LEA       dtDate(A6),A2
        MOVE.W    D5,D0
        MULU.W    #$18,D0                       ; 6 rows of 4 bytes for each quantity of numbers
        ADD.B     D2,D2                         ; 4 bytes for each order
        ADD.B     D2,D2
        ADD.B     D2,D0
        MOVE.B    dtReorder(A0,D0.W),D1
        BMI.S     STRING2DATE.YearNotDefined    ; no year in the text
        ADD.W     D1,D1
        MOVE.W    0(A1,D1.W),dtDate+ldYear(A6)
STRING2DATE.YearNotDefined:
        MOVE.B    dtReorder+1(A0,D0.W),D1
        BMI.S     STRING2DATE.MonthNotDefined   ; no month in the text
        ADD.W     D1,D1
        MOVE.W    0(A1,D1.W),dtDate+ldMonth(A6)
STRING2DATE.MonthNotDefined:
        MOVE.B    dtReorder+2(A0,D0.W),D1       ; the day
        ADD.W     D1,D1
        MOVE.W    0(A1,D1.W),dtDate+ldDay(A6)
        ; A short year. Add the century or the 1,000 years of the current date.
        CMPI.W    #1,D5
        BLE.S     STRING2DATE.ValidateDate      ; no year in the text
        MOVE.W    dcBase+ldYear(A4),D0          ; 1904
        MOVE.W    dtDate+ldYear(A6),D1
        CMP.W     D1,D0
        BLE.S     STRING2DATE.ValidateDate      ; 1904 or more: complete
        CMPI.W    #100,D1
        BGE.S     STRING2DATE.Adjust1000
        MOVE.W    dcNow+ldYear(A4),D0
        DIVU.W    #100,D0
        MULU.W    #100,D0
        MOVE.W    D0,D1
        MOVE.W    dcNow+ldYear(A4),D0
        SUB.W     D1,D0                         ; D0 = the current year in its century
        MOVE.W    dtDate+ldYear(A6),D1
        CMPI.W    #90,D0
        BLS.S     STRING2DATE.checkLowerYear
        CMPI.W    #10,D1
        BGT.S     STRING2DATE.Adjust100
        ADDI.W    #100,dtDate+ldYear(A6)        ; the next century
        BRA.S     STRING2DATE.Adjust100
STRING2DATE.checkLowerYear:
        CMPI.W    #10,D0
        BGT.S     STRING2DATE.Adjust100
        CMPI.W    #90,D1
        BLS.S     STRING2DATE.Adjust100
        SUBI.W    #100,dtDate+ldYear(A6)        ; the previous century
STRING2DATE.Adjust100:
        MOVE.W    #100,D0
        BRA.S     STRING2DATE.AdjustYear
STRING2DATE.Adjust1000:
        CMPI.W    #1000,D1
        BGE.S     STRING2DATE.ValidateDate      ; 1000 to 1903: complete
        MOVE.W    #1000,D0
STRING2DATE.AdjustYear:
        MOVE.W    dcNow+ldYear(A4),D1
        DIVU.W    D0,D1
        MULU.W    D0,D1
        ADD.W     D1,dtDate+ldYear(A6)
        ; Test the date. If the text has a day of the week, it must also be correct.
STRING2DATE.ValidateDate:
        MOVEQ     #yearMask+monthMask+dayMask,D0
        TST.W     dtDate+ldDayOfWeek(A6)
        BEQ.S     STRING2DATE.check
        ORI.L     #dayOfWeekMask,D0
STRING2DATE.check:
        BSR.W     CheckValid
        BLT.S     STRING2DATE.FoundDate
        ORI.W     #dateTimeInvalid,dtResult(A6)
        BRA.S     DTComExit
STRING2DATE.FoundDate:
        MOVEA.L   dtRecord(A6),A1
        LEA       dtDate(A6),A0
        MOVE.W    ldDayOfWeek(A0),ldDayOfWeek(A1)
        MOVE.L    (A0)+,(A1)+                   ; the era and the year
        MOVE.L    (A0)+,(A1)+                   ; month and day
        MOVEA.L   dtUsed(A6),A0
DTComFinish:
        ; STRING2TIME also ends here, with A0 = the address of a long. Length in use = position of
        ; the last token + its length - address of the text.
        MOVEA.L   dtLastToken(A6),A1
        MOVE.L    position(A1),(A0)
        MOVE.L    dtText(A6),D0
        SUB.L     dtkLength(A1),D0
        SUB.L     D0,(A0)
DTComExit:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$18,SP                       ; the selector and the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; CheckRest                                                                                 $018F12
;
; Looks at the tokens that STRING2DATE or STRING2TIME did not use, and sets bits in the result. The
; bit extraneousStrings is for an unknown word, or a number after 3 others, before the last part.
; The bit leftOverChars is for text after it that is not only spaces.
;
; Name:  Apple, ScriptMgrUtilDate.a:3006
; In:    A6  the frame
; Out:   dtResult
; Uses:  D1, D3, A3
;---------------------------------------------------------------------------------------------------
CheckRest:
        MOVEA.L   dtLastToken(A6),A3
        ADDA.W    #tokenRecSize,A3              ; the token after the last part
        MOVE.W    dtLastIndex(A6),D3            ; D3 = the number of tokens after it
        TST.W     dtUnknown(A6)
        BMI.S     CheckRest.NoExTokens          ; no unknown token
        CMP.W     dtUnknown(A6),D3              ; D3 counts down
        BGT.S     CheckRest.NoExTokens          ; it is after the last part
        ORI.W     #extraneousStrings,dtResult(A6)
CheckRest.NoExTokens:
        MOVEQ     #0,D1                         ; Z = 1 for the start of the loop
        BRA.S     CheckRest.LoopEnd
CheckRest.CheckToken:
        MOVE.W    theToken(A3),D1
        SUBQ.W    #1,D1                         ; 0 = tokenWhite
        ADDA.W    #tokenRecSize,A3
CheckRest.LoopEnd:
        DBNE      D3,CheckRest.CheckToken
        TST.B     D3
        BMI.S     CheckRest.done                ; only spaces
        ORI.W     #leftOverChars,dtResult(A6)
CheckRest.done:
        RTS

;---------------------------------------------------------------------------------------------------
; FixValue                                                                                  $018F4C
;
; Puts a number into the next position of dtNumbers.
;
; Name:  Apple, ScriptMgrUtilDate.a:3035
; In:    D0.W  the number
;        D5.W  the position of the last number, -1 = none
;        A6    the frame
; Out:   D5.W  its position
; Uses:  D1, D5, A1
;---------------------------------------------------------------------------------------------------
FixValue:
        ADDQ.W    #1,D5
        MOVE.W    D5,D1
        ADD.W     D1,D1
        LEA       dtNumbers(A6),A1
        MOVE.W    D0,0(A1,D1.W)
        RTS

;---------------------------------------------------------------------------------------------------
; DateTimeEntry                                                                             $018F5C
;
; The start of STRING2DATE and STRING2TIME: it prepares the variables and divides the text into
; tokens. The TokenBlock is in the DateCacheRecord, but its lists are in the frame.
;
; If the length of the text is 0 or less, only dtResult gets a value.
;
; Name:  Apple, ScriptMgrUtilDate.a:3044
; In:    A6    the frame
; Out:   dtResult  0, dateTimeNotFound for no text, or fatalDateTime for an error of the tokenizer
;        A3    the first token
;        A4    the DateCacheRecord
;        D3.W  the number of tokens - 1
;        D5.L  -1
;        D6.L, D7.L  0
;        dtUsed  the long at this address is 0
; Uses:  D0-D3, D5-D7, A0, A1, A3, A4
;---------------------------------------------------------------------------------------------------
DateTimeEntry:
        MOVE.W    #dateTimeNotFound,dtResult(A6)
        TST.L     dtLen(A6)
        BLE.S     DateTimeEntry.DateEntryExit
        CLR.W     dtResult(A6)
        MOVEA.L   dtCache(A6),A4
        MOVEQ     #0,D7
        MOVEQ     #0,D6
        MOVEQ     #-1,D5
        CLR.W     dtSep(A6)
        CLR.W     dtLastIndex(A6)
        MOVE.W    #-1,dtUnknown(A6)
        MOVEA.L   dtUsed(A6),A0
        CLR.L     (A0)
        LEA       dtNumbers(A6),A0
        CLR.L     (A0)+
        CLR.W     (A0)+
        ; Complete the TokenBlock, with the strings of the tokens too.
        LEA       dtTokens(A6),A0
        MOVE.L    A0,dcTokens+tokenList(A4)
        ST        dcTokens+doString(A4)
        LEA       dtStrings(A6),A0
        MOVE.L    A0,dcTokens+stringList(A4)
        MOVE.L    #300,dcTokens+stringLength(A4)
        MOVE.L    dtText(A6),dcTokens(A4)
        MOVE.L    dtLen(A6),dcTokens+sourceLength(A4)
        LEA       dtTokens(A6),A3
        CLR.B     -(SP)
        PEA       dcTokens(A4)
        MOVE.L    #smSelIntlTokenize,-(SP)
        _ScriptUtil
        TST.B     (SP)+
        BEQ.S     DateTimeEntry.HandleTokens
        ORI.W     #fatalDateTime,dtResult(A6)   ; more than 32 tokens is also an error
        BRA.S     DateTimeEntry.DateEntryExit
DateTimeEntry.HandleTokens:
        MOVE.L    dcTokens+tokenCount(A4),D3
        SUBQ.W    #1,D3
        CLR.W     dtResult(A6)
DateTimeEntry.DateEntryExit:
        RTS

;---------------------------------------------------------------------------------------------------
; CheckValid                                                                                $018FE4
;
; Tests the date in the frame of STRING2DATE or STRING2TIME with _ValidDate.
;
; Name:  Apple, ScriptMgrUtilDate.a:3112
; In:    D0.L  the bits of the fields to test
;        A6    the frame
; Out:   the condition codes: negative = the date is good
; Uses:  D0-D2, A0, A1
;---------------------------------------------------------------------------------------------------
CheckValid:
        CLR.W     -(SP)
        PEA       dtDate(A6)
        MOVE.L    D0,-(SP)
        PEA       dtSecs(A6)
        MOVE.L    #smSelValidDate,-(SP)
        _ScriptUtil
        TST.W     (SP)+
        RTS
CvtTables:
        ; The tables of STRING2DATE. There are 6 orders: mdy = 0, dmy = 1, ymd = 2, myd = 3, dym =
        ; 4, ydm = 5. The first table gives the order that has the month at the position of its
        ; name.
        DC.B      mdy,mdy,myd,myd,mdy,myd       ; the month name is the first part
        DC.B      dmy,dmy,ymd,ymd,dmy,ymd       ; the month name is the second part
        DC.B      dym,dym,ydm,ydm,dym,ydm       ; the month name is the last part
        ; For each quantity of numbers and each order: the position of the year, the month and the
        ; day in dtNumbers, and a byte that is not in use. -1 = this part is not in the text.
DateReorder: DC.B -1,-1,0,0,-1,-1,0,0           ; 1 number: always the day
        DC.B      -1,-1,0,0,-1,-1,0,0           ; the same for the third and the fourth order
        DC.B      -1,-1,0,0,-1,-1,0,0           ; the same for the last 2 orders
        DC.B      -1,0,1,0                      ; 2 numbers: month, day
        DC.B      -1,1,0,0                      ; day, month
        DC.B      -1,0,1,0                      ; month, day
        DC.B      -1,0,1,0                      ; month, day
        DC.B      -1,1,0,0                      ; day, month
        DC.B      -1,1,0,0                      ; day, month
        DC.B      2,0,1,0                       ; 3 numbers: month, day, year
        DC.B      2,1,0,0                       ; day, month, year
        DC.B      0,1,2,0                       ; year, month, day
        DC.B      1,0,2,0                       ; month, year, day
        DC.B      1,2,0,0                       ; day, year, month
        DC.B      0,2,1,0                       ; year, day, month

;---------------------------------------------------------------------------------------------------
; STRING2TIME                                                                               $019056
;
; Finds a time in a text (_String2Time). It has up to 3 numbers, for the hour, the minute and the
; second. After them, there can be the string for AM, for PM or for a time with 24 hours. The parts
; that are not in the text are 0. The frame and the end are those of STRING2DATE.
;
; With PM, 1 to 11 become 13 to 23. With AM, 12 is 0. Without AM, the hour 24 is also 0.
;
; There is a fault with large numbers, as in STRING2DATE. The hour 65,537 is 1. For a number with
; bit 31 = 1, the routine stops without the error bit.
;
; In:    8(A6).L    the selector
;        $C(A6).L   address of the date (LongDateRec) for the result
;        $10(A6).L  address of a long: the length of the text that the routine used
;        $14(A6).L  address of the DateCacheRecord from _InitDateCache
;        $18(A6).L  length of the text
;        $1C(A6).L  address of the text
; Out:   $20(A6).W  0, or bits for warnings. If bit 15 is 1, there is no time
;        the date   hour, minute and second. The other fields do not change
;        the length up to the end of the last part of the time
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilDate.a:3142-3376
; Doc:   Script Manager, String2Date and String2Time (SpInside Macintosh, The Script Manager)
;---------------------------------------------------------------------------------------------------
STRING2TIME:
        LINK.W    A6,#dtStrings
        MOVEM.L   D3-D7/A2-A4,-(SP)
        BSR.W     DateTimeEntry                 ; the tokens. A3 = the first one, D3 = their number - 1, D5 = -1, D6 = D7 = 0
        TST.W     dtResult(A6)
        BNE.W     DTComExit                     ; no text, or an error of the tokenizer
        CLR.W     D4                            ; D4 = -1 for PM, 1 for AM
        ; _ValidDate needs a full date: use 1904-01-01.
        LEA       dtDate(A6),A0
        LEA       dcBase(A4),A1
        MOVE.W    ldDayOfWeek(A1),ldDayOfWeek(A0)
        MOVE.L    (A1)+,(A0)+                   ; the era and the year
        MOVE.L    (A1)+,(A0)+                   ; month and day
        ; Look at each token, up to a string for AM, PM or 24 hours. D6 = $FF if there was one.
STRING2TIME.TokenLoop:
        MOVE.W    theToken(A3),D1
        CMPI.W    #tokenLeftParen,D1            ; the first token that is a sign
        BGE.S     STRING2TIME.FoundSeparator
        SUBQ.W    #1,D1
        BEQ.W     STRING2TIME.TokenLoopEnd      ; tokenWhite
        SUBQ.W    #3,D1
        BEQ.W     STRING2TIME.FoundAlpha        ; tokenAlpha
        SUBQ.W    #1,D1
        BEQ.S     STRING2TIME.NumberToken       ; tokenNumeric
        SUBQ.W    #6,D1
        BEQ.S     STRING2TIME.NumberToken       ; tokenAltNum
        BRA.W     STRING2TIME.TokenLoopEnd      ; the other tokens have no effect
        ; A sign between the numbers. D7 = the number of signs after the last part.
STRING2TIME.FoundSeparator:
        TST.B     D7
        BEQ.S     STRING2TIME.OneDelimFound
        ORI.W     #tooManySeps,dtResult(A6)
STRING2TIME.OneDelimFound:
        ADDQ.B    #1,D7
        TST.W     D5
        BEQ.S     STRING2TIME.GetTimeSep        ; after the first number
        BPL.S     STRING2TIME.CheckTimeSep      ; after the second one, or after the third one
        ORI.W     #extraneousStrings,dtResult(A6) ; before the first number
        BRA.W     STRING2TIME.TokenLoopEnd
STRING2TIME.GetTimeSep:
        MOVE.W    D1,dtSep(A6)
        BRA.W     STRING2TIME.TokenLoopEnd
STRING2TIME.CheckTimeSep:
        CMP.W     dtSep(A6),D1
        BEQ.W     STRING2TIME.TokenLoopEnd
        ORI.W     #sepNotIntlSep+sepNotConsistent,dtResult(A6)
        BRA.W     STRING2TIME.TokenLoopEnd
        ; A number. Without a sign before it, the separator is a space.
STRING2TIME.NumberToken:
        TST.W     D7
        BNE.S     STRING2TIME.takeNumber
        TST.W     D5
        BLT.S     STRING2TIME.takeNumber        ; the first number
        BNE.S     STRING2TIME.notSecond
        MOVE.W    #tokenWhite,dtSep(A6)
        BRA.S     STRING2TIME.takeNumber
STRING2TIME.notSecond:
        CMPI.W    #tokenWhite,dtSep(A6)
        BEQ.S     STRING2TIME.takeNumber
        ORI.W     #sepNotIntlSep+sepNotConsistent,dtResult(A6)
STRING2TIME.takeNumber:
        MOVEQ     #0,D7
        CMPI.W    #2,D5
        BGE.S     STRING2TIME.ExtrnsToken       ; there are 3 numbers before this one
        MOVEA.L   stringPosition(A3),A0
        JSR       VALIDLONG(PC)
        BMI.W     DTComExit                     ; bit 31 is 1: the end, but no error in the result
        TST.B     D6                            ; always 0 here, because the loop stops after such a string
        BEQ.S     STRING2TIME.RightFieldOrder
        ORI.W     #fieldOrderNotIntl,dtResult(A6)
STRING2TIME.RightFieldOrder:
        BSR.W     FixValue                      ; only the low word
        BRA.S     STRING2TIME.TokenRecognized
        ; A word. Is it one of the 3 strings?
STRING2TIME.FoundAlpha:
        TST.B     D6
        BNE.S     STRING2TIME.ExtrnsToken
        MOVEA.L   stringPosition(A3),A2
        ADDQ.L    #1,A2                         ; after the length byte
        MOVEA.L   A2,A0
        MOVE.L    dtkLength(A3),D0
        _UpperText
        CLR.W     -(SP)
        MOVE.L    A2,-(SP)
        MOVE.W    dtkLength+2(A3),-(SP)
        MOVE.W    #2,-(SP)                      ; an abbreviation has 2 or more characters
        PEA       dcEvening(A4)                 ; PM, AM, 24 hours
        MOVE.W    #15,-(SP)
        MOVE.W    #3,-(SP)
        JSR       MATCHSTRING(PC)
        MOVE.W    (SP)+,D2
        BLE.S     STRING2TIME.DiscardAlpha      ; not found
        CMPI.W    #2,D2                         ; 1 = PM, 2 = AM, 3 = 24 hours
        BGT.S     STRING2TIME.GotRightString
        ST        D4                            ; PM: -1. The condition codes do not change
        BLT.S     STRING2TIME.GotRightString
        NEG.B     D4                            ; AM: 1
STRING2TIME.GotRightString:
        ST        D6
        TST.B     D7
        BEQ.S     STRING2TIME.DiscardAlpha      ; good: no sign before the string
        ORI.W     #tooManySeps,dtResult(A6)
STRING2TIME.DiscardAlpha:
        MOVEQ     #0,D7
        TST.B     D6
        BNE.S     STRING2TIME.TokenRecognized
STRING2TIME.ExtrnsToken:
        TST.W     dtUnknown(A6)
        BPL.S     STRING2TIME.TokenLoopEnd      ; not the first unknown token
        MOVE.W    D3,dtUnknown(A6)
        BRA.S     STRING2TIME.TokenLoopEnd
STRING2TIME.TokenRecognized:
        MOVE.W    D3,dtLastIndex(A6)
        MOVE.L    A3,dtLastToken(A6)
STRING2TIME.TokenLoopEnd:
        ADDA.W    #tokenRecSize,A3
        TST.B     D6
        DBNE      D3,STRING2TIME.TokenLoop
        TST.W     D5
        BPL.S     STRING2TIME.CheckRestTokens   ; there is a number
        ORI.W     #dateTimeNotFound,dtResult(A6)
        BRA.W     DTComExit
STRING2TIME.CheckRestTokens:
        BSR.W     CheckRest                     ; the tokens after the last part
        TST.W     D5
        BEQ.S     STRING2TIME.CheckPMString     ; only the hour
        MOVE.W    dtSep(A6),D0
        CMP.W     dcTimeSep(A4),D0
        BEQ.S     STRING2TIME.CheckPMString
        ORI.W     #sepNotIntlSep,dtResult(A6)
        ; Change the hour to 0 to 23.
STRING2TIME.CheckPMString:
        MOVEQ     #12,D0
        TST.B     D4
        BEQ.S     STRING2TIME.SaveTime          ; no AM and no PM
        BLT.S     STRING2TIME.FixPM
        SUB.W     dtNumbers(A6),D0
        BGT.S     STRING2TIME.SaveTime          ; AM, and 0 to 11
        NEG.W     D0                            ; 12 is 0, 13 is 1
        MOVE.W    D0,dtNumbers(A6)
        BRA.S     STRING2TIME.SaveTime
STRING2TIME.FixPM:
        CMP.W     dtNumbers(A6),D0
        BLE.S     STRING2TIME.SaveTime          ; 12 or more
        ADD.W     D0,dtNumbers(A6)
STRING2TIME.SaveTime:
        CMPI.W    #24,dtNumbers(A6)
        BNE.S     STRING2TIME.test
        CLR.W     dtNumbers(A6)
STRING2TIME.test:
        LEA       dtNumbers(A6),A2
        LEA       dtDate+ldHour(A6),A3
        MOVE.L    (A2)+,(A3)+                   ; hour and minute
        MOVE.W    (A2)+,(A3)+                   ; second
        MOVEQ     #hourMask+minuteMask+secondMask,D0
        BSR.W     CheckValid
        BLT.S     STRING2TIME.FoundTime
        ORI.W     #dateTimeInvalid,dtResult(A6)
        BRA.W     DTComExit
STRING2TIME.FoundTime:
        MOVEA.L   dtRecord(A6),A1
        ADDQ.L    #ldHour,A1
        LEA       dtDate+ldHour(A6),A0
        MOVE.L    (A0)+,(A1)+                   ; hour and minute
        MOVE.W    (A0)+,(A1)+                   ; second
        MOVEA.L   dtUsed(A6),A0
        BRA.W     DTComFinish
