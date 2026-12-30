; VALIDDATE.s
; Tells if a date is possible (_ValidDate)
; $018260-$0182F8
;
; This introduction is about the 11 files from VALIDDATE.s to STRING2DATE.s.
;
; The date routines of the Script Manager. They change seconds into a date and back, and test a
; date. They change one field of a date for a control panel, and find a date or a time in a text.
; Programs call them with _ScriptUtil and a selector. XSCRIPTUTIL (XVISIBLELENGTH.s) has the table
; of these routines.
;
; THE TWO FORMS OF A TIME. A LongDateTime is a number of 64 bits: the seconds from
; 1904-01-01T00:00:00. It is negative before 1904. For a time from 1904 to 2040, the low long is the
; same number as in the variable Time. A LongDateRec has the fields of the date, one word each:
;
;     $00  era: 0, or -1 before the year 1         $0E  day of the week: 1 = Sunday
;     $02  year                                    $10  day of the year, from 1
;     $04  month, from 1                           $12  week of the year, from 1
;     $06  day, from 1                             $14  pm: 1 from 12 hours on
;     $08  hour, 0 to 23                           $16  3 reserved words
;     $0A  minute
;     $0C  second
;
; The number of a field is its offset divided by 2 (yearField = 1). ValidDate and ToggleDate use
; these numbers.
;
; SECONDS AND DATE. LONGDATE2SECS and LONGSECS2DATE count from 2001-01-01, because there a cycle of
; 400 years starts. They divide the days or years into groups of 400, 100, 4 and 1. LONGDATE2SECS
; accepts fields that are too large or too small. VALIDDATE uses this: it changes a date into
; seconds and back, and a field that is then different was not possible. TOGGLEDATE changes a field,
; calls _ValidDate, and changes the date again until it is good. If no change helps, it gives an
; error.
;
; TEXT TO DATE. A program first calls INITDATECACHE. This routine copies names and formats from
; 'itl0', 'itl1' and 'itl4' into the DateCacheRecord of the program:
;
;     $002  the current date (LongDateRec)         $19C  token between the parts of a date
;     $01E  the date 1904-01-01                    $19E  order of the short date
;     $03A  7 days and 12 months, 16 bytes each    $19F  order of the long date
;     $16A  string for PM                          $1A0  length of a short name
;     $17A  string for AM                          $1A2  the TokenBlock for _IntlTokenize
;     $18A  string for a time with 24 hours
;     $19A  token between hour and minute
;
; STRING2DATE and STRING2TIME have the same stack frame, the same start (DateTimeEntry) and the same
; end (DTComFinish, DTComExit). _IntlTokenize divides the text into words, numbers and signs. A loop
; then examines the tokens. It puts up to 3 numbers into dtNumbers. MATCHSTRING looks for the words
; in the record. The table at CvtTables tells which number is the year, the month and the day. At
; the end, _ValidDate tests the date.
;
; The result is a word of bits. If bit 15 is 0, there is usually a date or a time. The other bits
; then tell what is not as in the resources: an unknown word, a different order or a different sign.
; Bit 0 (longDateFound) tells that the text has the name of a month. If bit 15 is 1, the date of the
; caller does not change.
;
; The tables are at the end of XVISIBLELENGTH.s: scrTable is for GetScript and SetScript, and
; the others are for the dates. No code reads SECSINDAYX and MAXOLDDATE, and no code calls COMPARE.

;---------------------------------------------------------------------------------------------------
; VALIDDATE                                                                                 $018260
;
; Tells if a date is possible (_ValidDate). It changes the date into seconds and then the seconds
; into a second date. If a field is not the same in the 2 dates, its value was not possible, for
; example the day 31 in April.
;
; The caller selects the fields to test: bit n of the flags is for field n. Bit 31 (smallDateBit)
; permits only a time that fits in the variable Time: 1904 to 2040. If bit 27 (genCdevRangeBit) is
; also 1, only the years 1920 to 2019 are permitted.
;
; In:    8(A6).L    the selector
;        $C(A6).L   address for the seconds (LongDateTime)
;        $10(A6).L  the flags
;        $14(A6).L  address of the date (LongDateRec)
; Out:   $18(A6).W  -1 (validDateFields) = good, or the number of the last field that is not good.
;                   yearField if the time is not in the limits
;        the seconds
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilDate.a:273-376
; Doc:   Script Manager, ToggleDate and ValidDate (SpInside Macintosh, The Script Manager)
;---------------------------------------------------------------------------------------------------
VALIDDATE:
        LINK.W    A6,#vdDate2
        MOVEM.L   D3/A2-A4,-(SP)
        MOVE.W    #yearField,D3                 ; the result, if the time is not in the limits
        MOVEA.L   vdSecs(A6),A2
        LEA       vdDate2(A6),A3
        MOVEA.L   vdDate(A6),A4
        MOVE.L    A4,-(SP)
        MOVE.L    A2,-(SP)
        MOVE.L    #smSelLongDate2Secs,-(SP)
        _ScriptUtil
        MOVE.L    vdFlags(A6),D0
        BTST      #smallDateBit,D0
        BEQ.S     VALIDDATE.InRange             ; no limits
        ; Test the limits.
        TST.L     highLong(A2)
        BNE.S     VALIDDATE.ValidExit           ; more than 32 bits: not from 1904 to 2040
        BTST      #genCdevRangeBit,D0
        BEQ.S     VALIDDATE.InRange
        CMPI.L    #genCdevRangeLo,lowLong(A2)
        BCS.S     VALIDDATE.ValidExit           ; before 1920
        CMPI.L    #genCdevRangeHi,lowLong(A2)
        BHI.S     VALIDDATE.ValidExit           ; after 2019-12-31T23:59:53
VALIDDATE.InRange:
        MOVE.L    A2,-(SP)
        MOVE.L    A3,-(SP)
        MOVE.L    #smSelLongSecs2Date,-(SP)
        _ScriptUtil
        ; Compare the 2 dates from the field pm back to the field era.
        MOVE.L    vdFlags(A6),D2
        MOVE.W    #validDateFields,D3
        ADDA.W    #pm+2,A4
        ADDA.W    #pm+2,A3
        MOVEQ     #pmField,D1                   ; D1 = the number of the field
VALIDDATE.ValidLoop:
        MOVE.W    -(A3),D0
        CMP.W     -(A4),D0
        DBNE      D1,VALIDDATE.ValidLoop
        BEQ.S     VALIDDATE.ValidExit           ; all fields are the same
        BTST      D1,D2                         ; does the caller want this field?
        DBNE      D1,VALIDDATE.ValidLoop        ; no: go on
        BEQ.S     VALIDDATE.ValidExit
        MOVE.W    D1,D3                         ; the number of the field
VALIDDATE.ValidExit:
        MOVE.W    D3,vdResult(A6)
        MOVEM.L   (SP)+,D3/A2-A4
        MOVE.W    #$10,D0                       ; size of the arguments with the selector
        BRA.W     STDUNLINK
        ; The name of the routine, for a debugger.
        DC.B      8,'VALIDDAT',0
