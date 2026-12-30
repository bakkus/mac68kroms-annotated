; Date.s
; Seconds to date and date to seconds
; $00FF1E-$010000
;
; Secs2Date and Date2Secs convert between a long of seconds
; and seven words: year, month, day, hour, minute, second,
; and the day of the week. The seconds start at 1904-01-01
; 00:00. Sunday is 1. Date2Secs ignores the day of the week.
;
; A year is days * 4 / 1461, so every fourth year from 1904
; is a leap year. That covers the whole long. The month comes
; from a straight line of about 30.6 days, measured from
; March. January and February are a separate case.
;
; Doc:   Inside Macintosh Vol II, OS Utilities
; Apple: Toolbox/SexyDate.a
;---------------------------------------------------------------------------------------------------
; Secs2Date                                                                                 $00FF1E
;
; The trap _Secs2Date. One long of seconds becomes the seven
; words. 86400 does not fit in DIVU, so the code divides half
; of the seconds by 43200 and puts the low bit back.
;
; In:    D0.L  seconds, with no sign
;        A0.L  the record
; Out:   the seven words. The registers are restored
; Uses:  none
; Doc:   Inside Macintosh Vol II, OS Utilities, Secs2Date
; Apple: Toolbox/SexyDate.a
;---------------------------------------------------------------------------------------------------
Secs2Date:
        MOVEM.L   D0-D4/A0,-(SP)
        MOVEQ     #0,D1
        LSR.L     #$1,D0                        ; the low bit goes into X
        ROXR.L    #$1,D1                        ; and into bit 31 of D1
        DIVU.W    #$A8C0,D0                     ; 43200, half of a day
        SWAP      D0
        MOVE.W    D0,D1                         ; half of the seconds in the last day
        ROL.L     #$1,D1                        ; D1 = the seconds in the last day
        CLR.W     D0
        SWAP      D0                            ; D0 = the whole days
        MOVE.L    D0,D2
        ASL.L     #$2,D2                        ; * 4
        DIVU.W    #$05B5,D2                     ; 1461 days in four years
        ADDI.W    #$0770,D2                     ; 1904
        MOVE.W    D2,(A0)+                      ; year
        MOVEQ     #59,D3                        ; January and February, 31 plus 28
        ANDI.W    #3,D2                         ; 1904 is a leap year, so a multiple of 4 is one
        BNE.S     S2D_NOT_LEAP
        ADDQ.W    #1,D3                         ; February has 29
S2D_NOT_LEAP:
        CLR.W     D2
        SWAP      D2                            ; the remainder of the year division
        LSR.W     #2,D2                         ; the day of the year, from 0
        MOVEQ     #1,D4                         ; add 1 for January and February
        CMP.W     D3,D2
        BLT.S     S2D_PAST_FEB                  ; still in January or February
        ADDQ.W    #2,D4                         ; add 3 from March on
        SUB.W     D3,D2                         ; days since 1 March
S2D_PAST_FEB:
        LSL.L     #$7,D2                        ; * 128
        MOVEQ     #71,D3
        ADD.L     D3,D2
        DIVU.W    #$0F4F,D2                     ; 3919. About 30.6 days for a month
        ADD.W     D4,D2                         ; the month, 1 to 12
        SWAP      D2
        LSR.W     #7,D2                         ; the remainder / 128
        ADDQ.W    #1,D2                         ; the day, from 1
        MOVE.L    D2,(A0)+                      ; month, then day
        DIVU.W    #$0E10,D1                     ; 3600
        MOVE.W    D1,(A0)+                      ; hour
        CLR.W     D1
        SWAP      D1                            ; the seconds left in the hour
        DIVU.W    #$003C,D1                     ; 60
        SWAP      D1                            ; minute in the high word, second in the low
        MOVE.L    D1,(A0)+                      ; minute, then second
        ADDQ.W    #5,D0                         ; day 0 is a Friday, which this count calls 6
        DIVU.W    #7,D0
        SWAP      D0
        ADDQ.W    #1,D0                         ; 1 to 7. Sunday is 1
        MOVE.W    D0,(A0)                       ; the day of the week
        MOVEM.L   (SP)+,D0-D4/A0
        RTS
;---------------------------------------------------------------------------------------------------
; Date2Secs                                                                                 $00FF96
;
; The trap _Date2Secs. The record becomes seconds since
; 1904-01-01 00:00. The read starts at the minute and walks
; back to the year, so A0 is the record again at the end.
; The day of the week is ignored, and the fields are not
; tested. 86400 does not fit in one multiply, so the days are
; multiplied by 43200 and doubled.
;
; In:    A0.L  the record
; Out:   D0.L  the seconds, with no sign. A0 is the record again
; Uses:  D0
; Doc:   Inside Macintosh Vol II, OS Utilities, Date2Secs
; Apple: Toolbox/SexyDate.a
;---------------------------------------------------------------------------------------------------
Date2Secs:
        MOVEM.L   D1-D4,-(SP)
        MOVEQ     #0,D0
        ADDQ.L    #8,A0                         ; the minute
        MOVE.L    (A0),D1                       ; minute and second
        MOVE.W    D1,D0                         ; the second
        SWAP      D1                            ; the minute
        MOVE.W    -(A0),D2                      ; the hour
        MOVEQ     #60,D3
        MULU.W    D3,D2
        ADD.W     D1,D2
        MULU.W    D3,D2
        ADD.L     D2,D0                         ; the seconds in the last day
        MOVE.W    -(A0),D1                      ; the day
        SUBQ.W    #1,D1                         ; from 0
        MOVE.W    -(A0),D2                      ; the month
        MOVE.W    -(A0),D3                      ; the year. A0 is the record again
        MOVE.W    D3,D4
        SUBI.W    #$0770,D3                     ; years since 1904
        MULU.W    #$05B5,D3                     ; * 1461
        ADDQ.L    #3,D3                         ; the leap day of each first year
        LSR.L     #$2,D3                        ; / 4
        ADD.W     D3,D1                         ; days in the years before this one
        SUBQ.W    #1,D2                         ; the month, from 0
        CMPI.W    #1,D2
        BLE.S     S2D_IN_JAN_FEB                ; January or February
        SUBQ.W    #2,D2                         ; months since March
        MOVEQ     #59,D3                        ; January and February
        ANDI.W    #3,D4                         ; a leap year has year mod 4 = 0
        BNE.S     S2D_PAST_FEB_NO
        ADDQ.W    #1,D3
S2D_PAST_FEB_NO:
        ADD.W     D3,D1                         ; add January and February
S2D_IN_JAN_FEB:
        MULU.W    #$0F4D,D2                     ; * 3917
        ADDI.W    #$0034,D2                     ; + 52, then / 128
        LSR.W     #7,D2
        ADD.W     D2,D1                         ; days since 1904-01-01
        MULU.W    #$A8C0,D1                     ; * 43200
        ADD.L     D1,D1                         ; * 86400
        ADD.L     D1,D0
        MOVEM.L   (SP)+,D1-D4
        RTS
; Date2Secs ends at the RTS above. The eight bytes through
; $00FFFF fill the ROM. size_Main is the last byte.
        ADDQ.W    #1,A0
        SUBQ.B    #1,-(A0)
        DC.W      $5744
        DC.B      $41
size_Main:
        DC.B      $20
