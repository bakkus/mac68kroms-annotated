; LONGDATE2SECS.s
; Changes a date into seconds from 1904-01-01T00:00:00 (_LongDate2Secs)
; $018604-$018764
;
; The start of VALIDDATE.s also tells about this file.
;
; FAULTS. LONGDATE2SECS has faults.

;---------------------------------------------------------------------------------------------------
; LONGDATE2SECS                                                                             $018604
;
; Changes a date into seconds from 1904-01-01T00:00:00 (_LongDate2Secs). The result has 64 bits. A
; date before 1904 gives a negative number.
;
; The routine counts the days from 2001-01-01, because a cycle of 400 years starts there. The leap
; years are then the last ones of their groups. The last of 4 years is a leap year. The last of 100
; years is not, but the last of 400 years is one.
;
; If the day is 0, the routine uses the day of the year. If this is 0 too, it uses the week of the
; year and the day of the week. For these 2 cases the month must be 1: the month 0 is December of
; the year before. The other fields can be too large: month 13 is January of the next year.
;
; There are 3 faults. (1) A date in the year 2401 gives a time that is 2 days too early. (2) A date
; from the week and the weekday gives a day that is 3 days too late or 4 days too early. Before the
; year 1373 and after 2629, the error can be larger, because DIVS cannot make the quotient. (3) If
; the hour, the minute and the second together are less than 0, the result is 2^32 seconds too high.
;
; In:    8(A6).L    the selector
;        $C(A6).L   address for the time (LongDateTime)
;        $10(A6).L  address of the date (LongDateRec). The hours and minutes together must be less
;                   than 32,768 minutes
; Out:   the time
; Uses:  D0, D1, A0
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilDate.a:942-1212
; Doc:   Script Manager, LongDate2Secs and LongSecs2Date (SpInside Macintosh, The Script Manager)
;---------------------------------------------------------------------------------------------------
LONGDATE2SECS:
        LINK.W    A6,#-$E
        MOVEM.L   D3-D7/A2,-(SP)
        MOVEA.L   ldsDate(A6),A2
        LEA       (A2),A0
        ; D3 = the year from 2001. Before the year 1 there is no year 0: era -1 with year 1 is 0.
        MOVE.W    (A0)+,D1                      ; the era
        MOVE.W    (A0)+,D3
        TST.W     D1
        BGE.S     LONGDATE2SECS.EraAd
        SUBQ.W    #1,D3
        NEG.W     D3
LONGDATE2SECS.EraAd:
        SUBI.W    #2001,D3
        MOVE.W    (A0)+,D4                      ; D4 = the month, from 0
        ADDQ.W    #2,A0                         ; not the day
        SUBQ.W    #1,D4
        MOVEQ     #0,D5                         ; D5 = the days
        ; D6 = the seconds of the day.
        MOVE.W    (A0)+,D6
        MULS.W    #60,D6
        ADD.W     (A0)+,D6                      ; the minute
        MULS.W    #60,D6
        MOVE.W    (A0)+,D1                      ; the second
        EXT.L     D1
        ADD.L     D1,D6
        CLR.B     ldsLeap(A6)
        ; Move complete years from the month to the year.
        MOVE.W    #12,D7
        CMP.W     D7,D4
        BCS.S     LONGDATE2SECS.MonthsOk        ; 0 to 11
        EXT.L     D4
        DIVS.W    D7,D4
        ADD.W     D4,D3                         ; + the years
        SWAP      D4
        TST.W     D4
        BGE.S     LONGDATE2SECS.MonthsOk        ; D4 = the remainder
        SUBQ.W    #1,D3                         ; a negative remainder: 1 year less
        ADD.W     D7,D4
        ; Divide the years into 400, 100, 4 and 1, and add the days of each part. First, D3 must be
        ; from 0 to 399.
LONGDATE2SECS.MonthsOk:
        MOVE.W    #400,D7
        CMP.W     D7,D3
        BCS.S     LONGDATE2SECS.YearsPositive   ; 0 to 399
        BGT.S     LONGDATE2SECS.YearBig400      ; 400 itself does not go there: a fault, because the code then adds 400 years
        MOVE.W    D7,D0
        ADD.W     D3,D0
        BGE.S     LONGDATE2SECS.YearNegative    ; -400 to -1: add 400 years
LONGDATE2SECS.YearBig400:
        EXT.L     D3
        DIVS.W    D7,D3
        MOVE.W    D3,D1
        SWAP      D3
        EXT.L     D1
        MOVE.L    D1,-(SP)                      ; the number of 400 years
        MOVE.L    #dy400,-(SP)
        PEA       ldsProduct(A6)
        _LongMul
        ADD.L     ldsProduct+lowLong(A6),D5
        TST.W     D3
        BGE.S     LONGDATE2SECS.YearsPositive
LONGDATE2SECS.YearNegative:
        ADD.W     D7,D3
        SUBI.L    #dy400,D5
        ; For the year 2401, D3 is 800 here.
LONGDATE2SECS.YearsPositive:
        SUBQ.W    #1,D7
        CMP.W     D7,D3
        BNE.S     LONGDATE2SECS.LeapOk400       ; not the last of 400 years
        MOVE.B    #2,ldsLeap(A6)                ; a leap year: 2, and then -1 and +1
LONGDATE2SECS.LeapOk400:
        MOVE.W    #100,D7
        CMP.W     D7,D3
        BCS.S     LONGDATE2SECS.YearOk100
        EXT.L     D3
        DIVU.W    D7,D3
        MOVE.W    D3,D1
        SWAP      D3
        MULU.W    #dy100/2,D1                   ; the half of the days of 100 years
        ASL.L     #1,D1                         ; * 2
        ADD.L     D1,D5
LONGDATE2SECS.YearOk100:
        SUBQ.W    #1,D7
        CMP.W     D7,D3
        BNE.S     LONGDATE2SECS.LeapOk100       ; not the last of 100 years
        SUBQ.B    #1,ldsLeap(A6)                ; not a leap year
LONGDATE2SECS.LeapOk100:
        MOVEQ     #4,D7
        CMP.W     D7,D3
        BCS.S     LONGDATE2SECS.YearOk4
        EXT.L     D3
        DIVU.W    D7,D3
        MOVE.W    D3,D1
        SWAP      D3
        MULU.W    #dy4,D1
        ADD.L     D1,D5
LONGDATE2SECS.YearOk4:
        SUBQ.W    #1,D7
        CMP.W     D7,D3
        BNE.S     LONGDATE2SECS.LeapOk4         ; not the last of 4 years
        ADDQ.B    #1,ldsLeap(A6)
LONGDATE2SECS.LeapOk4:
        MULU.W    #dy1,D3
        ADD.L     D3,D5
        ; Add the days before the month.
        LEA       MONTHSTARTS(PC),A0
        TST.B     ldsLeap(A6)
        BLE.S     LONGDATE2SECS.LeapOk
        LEA       LEAPSTARTS(PC),A0
LONGDATE2SECS.LeapOk:
        ADD.W     D4,D4
        MOVEQ     #0,D0
        MOVE.W    0(A0,D4.W),D0
        ADD.L     D0,D5
        ; Add the day, the day of the year, or the week and the weekday.
        MOVE.W    ldDay(A2),D0
        BNE.S     LONGDATE2SECS.GotDay
        MOVE.W    dayOfYear(A2),D0
        BNE.S     LONGDATE2SECS.GotDay
        MOVE.W    weekOfYear(A2),D0
        SUBQ.W    #1,D0
        MULS.W    #7,D0                         ; the days before this week
        ; The weekday of the first day of the year. 2001-01-01 is a Monday, day 1 if Sunday is 0.
        ; The code subtracts this 1 from the days, but it must add it: a fault.
        MOVE.L    D5,D1
        SUBQ.L    #1,D1
        DIVS.W    #7,D1
        SWAP      D1
        TST.W     D1
        BGE.S     LONGDATE2SECS.first
        ADDQ.W    #7,D1                         ; a remainder below 0
LONGDATE2SECS.first:
        SUB.W     D1,D0
        ADD.W     ldDayOfWeek(A2),D0
        ADDQ.W    #1,D0
LONGDATE2SECS.GotDay:
        EXT.L     D0
        ADDI.L    #dy2001-1,D0                  ; from 1904, and the first day is day 1
        ADD.L     D0,D5
        ; Time = days * 86,400 + the seconds of the day.
        MOVE.L    D5,-(SP)
        MOVE.L    #sd1,-(SP)
        MOVE.L    ldsSecs(A6),-(SP)
        _LongMul
        MOVEQ     #0,D1
        MOVEA.L   ldsSecs(A6),A0
        MOVE.L    (A0)+,D0                      ; the high long
        ADD.L     D6,(A0)                       ; the low long
        ADDX.L    D1,D0                         ; only the carry, also if D6 is below 0: a fault
        MOVE.L    D0,-(A0)
        MOVEM.L   (SP)+,D3-D7/A2
        MOVE.W    #$C,D0                        ; size of the arguments with the selector
        BRA.W     STDUNLINK
        ; A name for a debugger.
        DC.B      8,'LDAT2SEX',0
