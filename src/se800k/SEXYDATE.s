; SEXYDATE.s
; Date conversion (Toolbox/SexyDate.a)
;
; The start of PACKDISPATCHER.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; Secs2Date
;
; The trap _Secs2Date. It converts seconds since 1904-01-01 00:00 to a date and time record. It is
; correct for all 32-bit values, because each 4th year from 1904 to 2040 is a leap year.
;
; In:    D0.L  seconds, without a sign
;        A0.L  address of the record: 7 words
; Out:   the record: year, month, day, hour, minute, second, day of the week (1 = Sunday)
; Uses:  none
; Apple: Toolbox/SexyDate.a:31-141
; Map:   PACKMGREND, SEXYDATE and SECS2DATE
;---------------------------------------------------------------------------------------------------
Secs2Date:
SEXYDATE:
        MOVEM.L   D0-D4/A0,-(SP)
        ; Divide by the 86400 seconds of a day. That number is too large for DIVU. Thus the code
        ; divides half of the seconds by 43200, and adds the low bit to the remainder after that.
        MOVEQ     #0,D1
        LSR.L     #1,D0                         ; the low bit goes into X
        ROXR.L    #1,D1                         ; and into bit 31 of D1
        DIVU.W    #43200,D0
        SWAP      D0
        MOVE.W    D0,D1                         ; half of the seconds in the last day
        ROL.L     #1,D1                         ; 2 times the remainder, and bit 31 becomes bit 0: D1 = seconds in the last day
        CLR.W     D0
        SWAP      D0                            ; D0 = number of complete days
        ; The year = days * 4 / 1461, because 4 years have 1461 days. The first of each 4 years is
        ; the leap year.
        MOVE.L    D0,D2
        ASL.L     #2,D2
        DIVU.W    #4*365+1,D2
        ADDI.W    #1904,D2
        MOVE.W    D2,(A0)+                      ; year
        MOVEQ     #31+28,D3                     ; days in January and February
        ANDI.W    #3,D2                         ; remainder of year / 4
        BNE.S     Secs2Date.SDNOTLEAP           ; not a leap year
        ADDQ.W    #1,D3
Secs2Date.SDNOTLEAP:
        CLR.W     D2
        SWAP      D2
        LSR.W     #2,D2                         ; D2 = day of the year, from 0
        ; The month comes from a straight line, not from a table. The line is correct only for
        ; months from March on. Thus January and February are a different case, and the day count
        ; starts again at March 1.
        MOVEQ     #1,D4                         ; add 1 to the month for January and February
        CMP.W     D3,D2
        BLT.S     Secs2Date.SDJANORFEB          ; before March
        ADDQ.W    #2,D4                         ; add 3 for all other months
        SUB.W     D3,D2                         ; days since March 1
        ; Months = (days * 128 + 71) / 3919. This is 30.6 days for each month. The remainder / 128
        ; is the day of the month.
Secs2Date.SDJANORFEB:
        LSL.L     #7,D2                         ; * 128
        MOVEQ     #71,D3
        ADD.L     D3,D2
        DIVU.W    #3919,D2
        ADD.W     D4,D2                         ; month, 1 to 12
        SWAP      D2
        LSR.W     #7,D2                         ; / 128
        ADDQ.W    #1,D2                         ; day, from 1
        MOVE.L    D2,(A0)+                      ; month and day
        ; The time of the day.
        DIVU.W    #3600,D1
        MOVE.W    D1,(A0)+                      ; hour
        CLR.W     D1
        SWAP      D1                            ; the remainder: seconds in the last hour
        DIVU.W    #60,D1
        SWAP      D1
        MOVE.L    D1,(A0)+                      ; minute and second
        ; Day 0 was a Friday: day 6 of the week.
        ADDQ.W    #5,D0
        DIVU.W    #7,D0
        SWAP      D0
        ADDQ.W    #1,D0
        MOVE.W    D0,(A0)                       ; day of the week, 1 to 7
        MOVEM.L   (SP)+,D0-D4/A0
        RTS

;---------------------------------------------------------------------------------------------------
; Date2Secs
;
; The trap _Date2Secs. It converts a date and time record to seconds since 1904-01-01 00:00. It
; reads the record from the end to the start, and A0 has its initial value again at the end. It does
; not test the fields, and it ignores the day of the week.
;
; In:    A0.L  address of the record: year, month, day, hour, minute, second (words)
; Out:   D0.L  seconds, without a sign
; Uses:  D0
; Apple: Toolbox/SexyDate.a:153-221
;---------------------------------------------------------------------------------------------------
Date2Secs:
        MOVEM.L   D1-D4,-(SP)
        ; Seconds in the last day = ((hour * 60) + minute) * 60 + second.
        MOVEQ     #0,D0
        ADDQ.L    #minute,A0                    ; the date record of SysEqu.a starts with the year
        MOVE.L    (A0),D1                       ; minute and second
        MOVE.W    D1,D0                         ; second
        SWAP      D1
        MOVE.W    -(A0),D2                      ; hour
        MOVEQ     #60,D3
        MULU.W    D3,D2
        ADD.W     D1,D2
        MULU.W    D3,D2
        ADD.L     D2,D0                         ; D0 = seconds in the last day
        MOVE.W    -(A0),D1                      ; day, from 1
        SUBQ.W    #1,D1
        MOVE.W    -(A0),D2                      ; month
        MOVE.W    -(A0),D3                      ; year. A0 has its initial value again
        MOVE.W    D3,D4
        ; Days in the complete years = ((year - 1904) * 1461 + 3) / 4. The + 3 counts the leap day
        ; of the first year of each 4.
        SUBI.W    #1904,D3
        MULU.W    #4*365+1,D3
        ADDQ.L    #3,D3
        LSR.L     #2,D3
        ADD.W     D3,D1                         ; D1 = number of days
        ; Days in the complete months, again from a straight line that starts at March. For January
        ; and February, only the line is necessary.
        SUBQ.W    #1,D2                         ; month, from 0
        CMPI.W    #1,D2
        BLE.S     Date2Secs.DSJANORFEB          ; January or February
        SUBQ.W    #2,D2                         ; months since March
        MOVEQ     #31+28,D3
        ANDI.W    #3,D4                         ; a leap year?
        BNE.S     Date2Secs.DSNOTLEAP
        ADDQ.W    #1,D3
Date2Secs.DSNOTLEAP:
        ADD.W     D3,D1                         ; add January and February
Date2Secs.DSJANORFEB:
        MULU.W    #3917,D2                      ; days = (months * 3917 + 52) / 128
        ADDI.W    #52,D2
        LSR.W     #7,D2
        ADD.W     D2,D1                         ; D1 = days since 1904-01-01
        ; Days * 86400, as 2 * 43200, because 86400 is more than 16 bits.
        MULU.W    #43200,D1
        ADD.L     D1,D1
        ADD.L     D1,D0
        MOVEM.L   (SP)+,D1-D4
        RTS
