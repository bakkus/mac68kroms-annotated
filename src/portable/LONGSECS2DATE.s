; LONGSECS2DATE.s
; Changes seconds from 1904-01-01T00:00:00 into a date (_LongSecs2Date)
; $0187BA-$01895A
;
; The start of VALIDDATE.s also tells about this file.
;
; FAULTS. LONGSECS2DATE has a fault.

;---------------------------------------------------------------------------------------------------
; LONGSECS2DATE                                                                             $0187BA
;
; Changes seconds from 1904-01-01T00:00:00 into a date (_LongSecs2Date). It is the opposite of
; LONGDATE2SECS, and also counts from 2001-01-01.
;
; If the time is about 28,000 years or more after 1904, or 32,000 years before it, the result is
; 1904-01-01.
;
; There is a fault for one day: 2401-01-01 gives January 2 of that year.
;
; D4 tells if the year is a leap year: more than 4 = yes. Bit 0 is 1 if the year is not in the last
; 4 of 100 years. Then come 2 for the last 100 of 400 years, and 4 for the last of 4 years.
;
; In:    8(A6).L    the selector
;        $C(A6).L   address for the date (LongDateRec)
;        $10(A6).L  address of the time (LongDateTime)
; Out:   the date. All fields get a value. The last word of the 3 reserved words does not change
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilDate.a:1223-1549
; Doc:   Script Manager, LongDate2Secs and LongSecs2Date (SpInside Macintosh, The Script Manager)
;---------------------------------------------------------------------------------------------------
LONGSECS2DATE:
        LINK.W    A6,#-$18
        MOVEM.L   D3-D7/A2,-(SP)
        MOVEA.L   lsdDate(A6),A2
        MOVEQ     #1,D4
        MOVEA.L   lsdSecs(A6),A0
        MOVE.L    (A0)+,D0
        MOVE.L    (A0)+,D1
        CMPI.L    #maxLongDate,D0
        BCS.S     LONGSECS2DATE.DateInRange     ; from 1904 on, and not too late
        BGE.S     LONGSECS2DATE.OutOfRangeDate  ; too late
        CMPI.L    #minLongDate,D0
        BGE.S     LONGSECS2DATE.DateInRange
LONGSECS2DATE.OutOfRangeDate:
        MOVEQ     #0,D0                         ; use the time 0
        MOVEQ     #0,D1
        ; D5 = the days, D6 = the seconds of the day.
LONGSECS2DATE.DateInRange:
        MOVE.L    #sd1,D2
        BSR.W     LONGDIV
        MOVE.L    D1,D5
        MOVE.L    D0,D6
        BGE.S     LONGSECS2DATE.SecsPlus
        ADDI.L    #sd1,D6                       ; a remainder below 0: 1 day less
        SUBQ.L    #1,D5
        ; The day of the week. 1904-01-01 is a Friday, day 6.
LONGSECS2DATE.SecsPlus:
        MOVE.L    D5,D0
        ADDQ.L    #5,D0
        DIVS.W    #7,D0
        BVC.S     LONGSECS2DATE.Mod7Ok          ; the quotient has 16 bits
        DIVS.W    #16807,D0                     ; too many days: divide by 7^5 first
        SWAP      D0                            ; its remainder
        EXT.L     D0
        DIVS.W    #7,D0
LONGSECS2DATE.Mod7Ok:
        SWAP      D0                            ; the remainder
        TST.W     D0
        BGE.S     LONGSECS2DATE.DofWPlus
        ADDQ.W    #7,D0                         ; below 0
LONGSECS2DATE.DofWPlus:
        ADDQ.W    #1,D0                         ; 1 = Sunday
        LEA       ldDayOfWeek(A2),A0
        MOVE.W    D0,(A0)
        ; Second, minute and hour, back from there.
        MOVE.W    #60,D0
        DIVU.W    D0,D6
        SWAP      D6
        MOVE.W    D6,-(A0)                      ; the second
        CLR.W     D6
        SWAP      D6                            ; D6 = the minutes
        DIVU.W    D0,D6
        MOVE.W    D6,D0
        SWAP      D6
        MOVE.W    D6,-(A0)                      ; the minute
        MOVE.W    D0,-(A0)                      ; the hour
        LEA       pm(A2),A0
        CMPI.W    #12,D0
        SGE       D0
        NEG.B     D0                            ; 1 = afternoon
        MOVE.W    D0,(A0)+
        CLR.L     (A0)+                         ; 2 of the 3 reserved words
        ; The year. D3 = the years from 2001. First, D5 must be from 0 to the days of 400 years.
        SUBI.L    #dy2001,D5
        MOVEQ     #0,D3
        MOVE.L    #dy400,D7
        CMP.L     D7,D5
        BCS.S     LONGSECS2DATE.In400Range      ; the first 400 years
        BGT.S     LONGSECS2DATE.Adjust400       ; the first day after them does not go there: a fault, because the code then adds 400 years
        MOVE.L    D7,D0
        ADD.L     D5,D0
        BGE.S     LONGSECS2DATE.Adjust400Neg    ; the 400 years before 2001
LONGSECS2DATE.Adjust400:
        MOVE.L    D7,D2                         ; the divisor
        MOVE.L    D5,D1                         ; the dividend
        SLT       D0                            ; its high long: the sign
        EXT.W     D0
        EXT.L     D0
        BSR.W     LONGDIV
        MULS.W    #400,D1
        ADD.L     D1,D3
        MOVE.L    D0,D5
        BGE.S     LONGSECS2DATE.In400Range      ; the remainder is good
LONGSECS2DATE.Adjust400Neg:
        ADDI.L    #dy400,D5
        SUBI.L    #400,D3
        ; Years in groups of 100.
LONGSECS2DATE.In400Range:
        CLR.W     D0                            ; D0 = the years to add
        MOVE.L    #dy100,D7
        CMP.L     D7,D5
        BLT.S     LONGSECS2DATE.InRange100      ; the first 100 years
        MOVE.L    D5,D1
        DIVU.W    #-$7154,D5                    ; dy100
        MOVE.W    D5,D0
        CLR.W     D5
        SWAP      D5                            ; D5 = the remaining days
        MULU.W    #100,D0
        CMPI.W    #300,D0
        BLT.S     LONGSECS2DATE.InRange100
        BEQ.S     LONGSECS2DATE.Leap100
        SUBI.L    #100,D0                       ; 400: this is the last day of the 400 years, in the last 100
        ADDI.L    #dy100,D5
LONGSECS2DATE.Leap100:
        ADDQ.B    #2,D4
LONGSECS2DATE.InRange100:
        ADD.W     D0,D3
        ; Years in groups of 4.
        DIVU.W    #dy4,D5
        MOVE.W    D5,D0
        ASL.W     #2,D0                         ; 4 * the number of groups
        SWAP      D5                            ; the remaining days
        CMPI.W    #96,D0
        BNE.S     LONGSECS2DATE.InRange4
        SUBQ.B    #1,D4                         ; the last 4 of 100 years
LONGSECS2DATE.InRange4:
        ADD.L     D0,D3                         ; only the low word of D3 has a use
        EXT.L     D5
        ; Years.
        DIVU.W    #dy1,D5
        MOVE.W    D5,D0
        SWAP      D5                            ; the remaining days
        CMPI.W    #3,D0
        BLT.S     LONGSECS2DATE.InRange1
        BEQ.S     LONGSECS2DATE.Leap1
        SUBQ.W    #1,D0                         ; 4: this is the last day of a leap year, the last of 4 years
        ADDI.W    #dy1,D5
LONGSECS2DATE.Leap1:
        ADDQ.B    #4,D4
LONGSECS2DATE.InRange1:
        ADD.W     D0,D3                         ; D5 = the day of the year, from 0
        MOVE.W    D5,D0
        ADDQ.W    #1,D0
        MOVE.W    D0,dayOfYear(A2)
        ; The week of the year. Week 1 has January 1, and each week starts on Sunday.
        MOVE.W    D5,D1
        EXT.L     D1
        DIVU.W    #7,D1
        MOVE.W    D1,D0
        SWAP      D1
        CMP.W     ldDayOfWeek(A2),D1
        BLT.S     LONGSECS2DATE.WeekOk
        ADDQ.W    #1,D0
LONGSECS2DATE.WeekOk:
        ADDQ.W    #1,D0
        MOVE.W    D0,weekOfYear(A2)
        ; The month and the day.
        LEA       MONTHSTARTS(PC),A0
        CMPI.B    #4,D4
        BLE.S     LONGSECS2DATE.ArrayOk         ; not a leap year
        LEA       LEAPSTARTS(PC),A0
LONGSECS2DATE.ArrayOk:
        MOVEQ     #-1,D0
LONGSECS2DATE.FindMonthLoop:
        ADDQ.W    #1,D0                         ; D0 = the month
        CMP.W     (A0)+,D5
        BGE.S     LONGSECS2DATE.FindMonthLoop   ; this month starts at the day or before it
        ; The year and the era.
        LEA       (A2),A1
        CLR.W     D1
        ADDI.W    #2001,D3
        BGT.S     LONGSECS2DATE.EraOk
        MOVEQ     #-1,D1                        ; before the year 1: era = -1
        NEG.W     D3                            ; 0 is the year 1 of this era
        ADDQ.W    #1,D3
LONGSECS2DATE.EraOk:
        MOVE.W    D1,(A1)+                      ; era
        MOVE.W    D3,(A1)+                      ; year
        MOVE.W    D0,(A1)+                      ; month
        SUB.W     -4(A0),D5                     ; - the days before the month
        ADDQ.W    #1,D5
        MOVE.W    D5,(A1)+                      ; day
        MOVEM.L   (SP)+,D3-D7/A2
        MOVE.W    #$C,D0                        ; size of the arguments with the selector
        BRA.W     STDUNLINK
        ; A name for a debugger.
        DC.B      8,'LSEX2DAT',0
