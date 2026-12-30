; TOGGLEDATE.s
; Changes one field of a time, for a control panel that sets the clock (_ToggleDate)
; $0182F8-$018604
;
; The start of VALIDDATE.s also tells about this file.
;
; FAULTS. TOGGLEDATE has faults.

;---------------------------------------------------------------------------------------------------
; TOGGLEDATE                                                                                $0182F8
;
; Changes one field of a time, for a control panel that sets the clock (_ToggleDate). With a delta
; of 1 or -1, the field goes 1 up or down. With a delta of 0, the user typed a character.
;
; After the last value of a field comes the first one. But if smallDateBit is 0, the last year
; goes back by 149, and the year 1 goes up by 149. If the new value makes a different field
; wrong, that field goes down. For example, one month after January 31 is February 28 or 29.
;
; A digit goes to the end of the number: 54 minutes and a 2 give 42. If this number is not possible,
; the routine tries 02, and then 20. For the AM/PM field, a character of the other half of the day
; changes the half.
;
; There is a fault: the routine writes 10 bytes to the time of the caller, which has 8. The 2 bytes
; after it get a word from the stack frame. This does not occur when only AM/PM changes.
;
; In:    8(A6).L    the selector
;        $C(A6).L   address of the TogglePB: the flags, and the letters for AM and PM
;        $10(A6).W  the character
;        $12(A6).B  delta
;        $14(A6).B  the field: yearField to secondField, or pmField
;        $16(A6).L  address of the time (LongDateTime)
; Out:   $1A(A6).W  toggleOk, or an error
;        the time
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilDate.a:421-916
; Doc:   Script Manager, ToggleDate and ValidDate (SpInside Macintosh, The Script Manager)
;---------------------------------------------------------------------------------------------------
TOGGLEDATE:
        LINK.W    A6,#tdFlags
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVE.B    tdDelta(A6),D3                ; D3 = delta
        EXT.W     D3
        MOVEQ     #0,D4
        MOVE.B    tdField(A6),D4                ; D4 = the field
        MOVE.W    D4,D0
        ADD.W     D0,D0
        LEA       tdDate(A6,D0.W),A2            ; A2 = the field in the date
        LEA       MAXVAL(PC),A4
        ; ValidDate must test only the fields from era to second. In the 12-hour mode, it must also
        ; test pm.
        MOVEA.L   tdParams(A6),A0
        MOVE.L    togFlags(A0),D0
        ANDI.W    #dateStdMask,D0
        BTST      #togDelta12HourBit,D0
        BEQ.S     TOGGLEDATE.doneForcePmBit
        ORI.W     #pmMask,D0
TOGGLEDATE.doneForcePmBit:
        MOVE.L    D0,tdFlags(A6)
        MOVE.L    tdSecs(A6),-(SP)
        PEA       tdDate(A6)
        MOVE.L    #smSelLongSecs2Date,-(SP)
        _ScriptUtil
        TST.W     tdDate+era(A6)
        BLT.W     UnknownError                  ; a year before 1: error
        ; Test the limits, if the caller wants them. A year that is not from 1920 to 2019 changes by
        ; 100.
        MOVE.W    #toggleErr3,tdResult(A6)
        MOVE.L    tdFlags(A6),D0
        BTST      #smallDateBit,D0
        BEQ.S     TOGGLEDATE.doneTogRangeCheck
        MOVEA.L   tdSecs(A6),A0
        TST.L     highLong(A0)
        BNE.W     ToggleExit                    ; not from 1904 to 2040: error
        BTST      #genCdevRangeBit,D0
        BEQ.S     TOGGLEDATE.doneTogRangeCheck
        CMPI.L    #genCdevRangeLo,lowLong(A0)
        BCS.S     TOGGLEDATE.togRangeLow        ; before 1920
        CMPI.L    #genCdevRangeHi,lowLong(A0)
        BLS.S     TOGGLEDATE.doneTogRangeCheck
        SUBI.W    #100,tdDate+ldYear(A6)
        BRA.S     TOGGLEDATE.doneTogRangeCheck
TOGGLEDATE.togRangeLow:
        ADDI.W    #100,tdDate+ldYear(A6)
        ; Test delta and the field.
TOGGLEDATE.doneTogRangeCheck:
        MOVE.W    #toggleBadDelta,tdResult(A6)
        MOVE.W    D3,D0
        SUBQ.W    #1,D0
        BGT.S     TOGGLEDATE.ToggleExit3        ; more than 1: error
        ADDQ.W    #2,D0
        BLT.S     TOGGLEDATE.ToggleExit3        ; less than -1: error
        MOVE.W    #toggleBadField,tdResult(A6)
        CMPI.W    #pmField,D4
        BNE.S     TOGGLEDATE.NotSpecialPM
        TST.W     D3
        BEQ.S     TOGGLEDATE.FieldRangeOk       ; a character for AM or PM
        BRA.W     TOGGLEDATE.SwapAmPm           ; AM/PM up or down is the same: the other half of the day
TOGGLEDATE.ToggleExit3:
        BRA.W     ToggleExit
TOGGLEDATE.NotSpecialPM:
        CMPI.W    #yearField,D4
        BLT.S     TOGGLEDATE.ToggleExit3
        CMPI.W    #secondField,D4
        BGT.S     TOGGLEDATE.ToggleExit3
TOGGLEDATE.FieldRangeOk:
        TST.W     D3
        BNE.W     NoCharInput                   ; up or down
        ; A character. First, the letters for AM and PM.
        MOVE.W    #toggleBadChar,tdResult(A6)
        LEA       tdChar(A6),A0
        MOVEQ     #2,D0
        _UpperText                              ; to a capital letter
        MOVE.W    (A0),D6                       ; D6 = the character
        BEQ.S     TOGGLEDATE.ToggleExit3        ; no character: error
        CMPI.W    #pmField,D4
        BNE.S     TOGGLEDATE.NoSpecPM2
        MOVEA.L   tdParams(A6),A0
        ADDQ.W    #pmChars,A0
        CMPI.W    #12,tdDate+ldHour(A6)
        BLT.S     TOGGLEDATE.letters            ; in the morning, a letter of PM changes the half
        ADDA.W    #amChars-pmChars,A0           ; in the afternoon, a letter of AM
TOGGLEDATE.letters:
        MOVEQ     #3,D1                         ; 4 letters
TOGGLEDATE.MatchLoop:
        CMP.B     (A0)+,D6
        DBEQ      D1,TOGGLEDATE.MatchLoop
        BEQ.W     TOGGLEDATE.SwapAmPm           ; found: change the half of the day
        ; A digit, $30 to $39 or $B0 to $B9.
TOGGLEDATE.NoSpecPM2:
        MOVE.W    #toggleBadNum,tdResult(A6)
        CMPI.W    #$FF,D6
        BHI.W     TOGGLEDATE.ToggleExit2        ; a character of 2 bytes: error
        ANDI.W    #$7F,D6
        CMPI.W    #'0',D6
        BCS.W     TOGGLEDATE.ToggleExit2
        CMPI.W    #'9',D6
        BHI.W     TOGGLEDATE.ToggleExit2
        ANDI.B    #$F,D6                        ; D6 = the value of the digit
        MOVE.W    (A2),D5                       ; D5 = the value of the field
        ; In the 12-hour mode, change the hour into the hour that the user sees.
        CMPI.W    #hourField,D4
        BNE.S     TOGGLEDATE.doneHourShiftDown
        MOVE.L    tdFlags(A6),D1
        BTST      #togChar12HourBit,D1
        BEQ.S     TOGGLEDATE.doneHourShiftDown
        BTST      #togCharZCycleBit,D1          ; 1 = hours from 0 to 11, 0 = from 1 to 12
        BEQ.S     TOGGLEDATE.hourShiftDown0
        CMPI.W    #12,D5
        BLT.S     TOGGLEDATE.doneHourShiftDown
        SUBI.W    #12,D5
        BRA.S     TOGGLEDATE.doneHourShiftDown
TOGGLEDATE.hourShiftDown0:
        CMPI.W    #12,D5                        ; the hours are 1 to 12
        BLE.S     TOGGLEDATE.hourShiftDown1
        SUBI.W    #12,D5
        BRA.S     TOGGLEDATE.doneHourShiftDown
TOGGLEDATE.hourShiftDown1:
        TST.W     D5                            ; 12 or less
        BNE.S     TOGGLEDATE.doneHourShiftDown
        MOVEQ     #12,D5                        ; hour 0 is 12
        ; Divide the value into its hundreds (D7) and the last 2 digits (D5): only these change.
TOGGLEDATE.doneHourShiftDown:
        MOVE.W    D5,D1
        EXT.L     D1
        DIVS.W    #100,D1
        SWAP      D1
        MOVE.W    D5,D7
        SUB.W     D1,D7                         ; 1967: D7 = 1900
        SUB.W     D7,D5                         ; D5 = 67
        BGE.S     TOGGLEDATE.NumLoop
        NEG.W     D6                            ; a year below 0
        ; Move the digits 1 to the left, and add the new one: 67 and 5 give 75.
TOGGLEDATE.NumLoop:
        MULS.W    #10,D5
        CMPI.W    #100,D5
        BLT.S     TOGGLEDATE.BaseOk
        DIVS.W    #100,D5                       ; only the last 2 digits
        SWAP      D5
TOGGLEDATE.BaseOk:
        MOVE.W    D7,D0
        ADD.W     D5,D0
        ADD.W     D6,D0                         ; D0 = the new value
        ; In the 12-hour mode, change the hour back to 0 to 23.
        CMPI.W    #hourField,D4
        BNE.S     TOGGLEDATE.doneHourShiftUp
        MOVE.L    tdFlags(A6),D1
        BTST      #togChar12HourBit,D1
        BEQ.S     TOGGLEDATE.doneHourShiftUp
        BTST      #togCharZCycleBit,D1
        BEQ.S     TOGGLEDATE.hourShiftUp0
        CMPI.W    #12,D0
        BGE.S     TOGGLEDATE.hourShiftUpErr     ; hour 12 or more: not possible
        TST.W     tdDate+pm(A6)
        BEQ.S     TOGGLEDATE.doneHourShiftUp    ; morning
        ADDI.W    #12,D0
        BRA.S     TOGGLEDATE.doneHourShiftUp
TOGGLEDATE.hourShiftUp0:
        TST.W     D0                            ; the hours are 1 to 12
        BEQ.S     TOGGLEDATE.hourShiftUpErr     ; hour 0: not possible
        TST.W     tdDate+pm(A6)
        BEQ.S     TOGGLEDATE.hourShiftUp1
        CMPI.W    #12,D0
        BEQ.S     TOGGLEDATE.doneHourShiftUp    ; 12 at noon stays 12
        BGT.S     TOGGLEDATE.hourShiftUpErr     ; above 12: not possible
        ADDI.W    #12,D0
        BRA.S     TOGGLEDATE.doneHourShiftUp
TOGGLEDATE.hourShiftUp1:
        CMPI.W    #12,D0                        ; the morning
        BGT.S     TOGGLEDATE.hourShiftUpErr     ; above 12: not possible
        BLT.S     TOGGLEDATE.doneHourShiftUp
        CLR.W     D0                            ; 12 at night is 0
        BRA.S     TOGGLEDATE.doneHourShiftUp
TOGGLEDATE.hourShiftUpErr:
        MOVE.W    #-1,D0                        ; ValidDate does not accept it
TOGGLEDATE.doneHourShiftUp:
        MOVE.W    D0,(A2)
        BSR.W     xValidDate                    ; negative = the date is good
        BLT.W     SetNewDate
        CMPI.W    #yearField,D4
        BNE.S     TOGGLEDATE.doneTogYearAdjust
        ; With the limits 1920 to 2019, a year in a different century changes by 100.
        MOVE.L    tdFlags(A6),D0
        BTST      #smallDateBit,D0
        BEQ.S     TOGGLEDATE.doneTogYearAdjust
        BTST      #genCdevRangeBit,D0
        BEQ.S     TOGGLEDATE.doneTogYearAdjust
        TST.L     tdNewSecs(A6)
        BMI.S     TOGGLEDATE.togAdjustUp        ; before 1904
        BNE.S     TOGGLEDATE.togAdjustDown      ; after 2040
        CMPI.L    #genCdevRangeLo,tdNewSecs+lowLong(A6)
        BCS.S     TOGGLEDATE.togAdjustUp
        CMPI.L    #genCdevRangeHi,tdNewSecs+lowLong(A6)
        BLS.S     TOGGLEDATE.doneTogYearAdjust
TOGGLEDATE.togAdjustDown:
        SUBI.W    #100,(A2)
        BRA.S     TOGGLEDATE.togRecheckValid
TOGGLEDATE.togAdjustUp:
        ADDI.W    #100,(A2)
TOGGLEDATE.togRecheckValid:
        BSR.S     xValidDate
        BLT.W     SetNewDate
        ; Not possible: try again with fewer digits. When only the new digit is there, try it as the
        ; first of 2.
TOGGLEDATE.doneTogYearAdjust:
        TST.W     D5
        BNE.W     TOGGLEDATE.NumLoop
        TST.W     D6
        BEQ.S     TOGGLEDATE.ToggleExit2
        MOVE.W    D6,D5                         ; the digit as the last 2 digits. The loop makes 10 times the digit
        CLR.W     D6                            ; and adds nothing
        BRA.W     TOGGLEDATE.NumLoop
TOGGLEDATE.ToggleExit2:
        BRA.W     ToggleExit
        ; Go to the other half of the day.
TOGGLEDATE.SwapAmPm:
        MOVE.W    tdDate+ldHour(A6),D0
        SUBI.W    #12,D0
        BGE.S     TOGGLEDATE.setHour
        ADDI.W    #24,D0
TOGGLEDATE.setHour:
        MOVE.W    D0,tdDate+ldHour(A6)
        PEA       tdDate(A6)
        MOVE.L    tdSecs(A6),-(SP)              ; the time of the caller
        MOVE.L    #smSelLongDate2Secs,-(SP)
        _ScriptUtil
        BRA.W     ReturnOk

;---------------------------------------------------------------------------------------------------
; xValidDate                                                                                $018558
;
; Tests the date of TOGGLEDATE with _ValidDate.
;
; Name:  Apple, ScriptMgrUtilDate.a:785
; In:    A6    the frame of TOGGLEDATE
; Out:   D0.W  -1 = good, or the number of the wrong field. The condition codes are those of this
;              value
;        tdNewSecs  the seconds
; Uses:  D0-D2, A0, A1
;---------------------------------------------------------------------------------------------------
xValidDate:
        CLR.W     -(SP)
        PEA       tdDate(A6)
        MOVE.L    tdFlags(A6),-(SP)
        PEA       tdNewSecs(A6)
        MOVE.L    #smSelValidDate,-(SP)
        _ScriptUtil
        MOVE.W    (SP)+,D0
        RTS

;---------------------------------------------------------------------------------------------------
; CopyDate0to1                                                                              $018572
;
; Keeps a copy of the date of TOGGLEDATE in tdSaved. The code goes on into CopyDateA0toA1.
;
; Name:  Apple, ScriptMgrUtilDate.a:798
; In:    A6  the frame of TOGGLEDATE
; Out:   none
; Uses:  D0, A0, A1
;---------------------------------------------------------------------------------------------------
CopyDate0to1:
        LEA       tdDate(A6),A0
        LEA       tdSaved(A6),A1

;---------------------------------------------------------------------------------------------------
; CopyDateA0toA1                                                                            $01857A
;
; Copies a LongDateRec. The code goes on into CopyDateLoop.
;
; Name:  Apple, ScriptMgrUtilDate.a:801
; In:    A0  the source
;        A1  the destination
; Out:   none
; Uses:  D0, A0, A1
;---------------------------------------------------------------------------------------------------
CopyDateA0toA1:
        MOVE.W    #LongDateRecSize/2-1,D0

;---------------------------------------------------------------------------------------------------
; CopyDateLoop                                                                              $01857E
;
; Copies words. After it comes the part of TOGGLEDATE for a delta of 1 or -1.
;
; Name:  Apple, ScriptMgrUtilDate.a:803
; In:    A0    the source
;        A1    the destination
;        D0.W  the number of words - 1
;        A6    the frame of TOGGLEDATE, for NoCharInput, SetNewDate and ReturnOk
; Out:   none
; Uses:  D0, A0, A1
;---------------------------------------------------------------------------------------------------
CopyDateLoop:
        MOVE.W    (A0)+,(A1)+
        DBF       D0,CopyDateLoop
        RTS
NoCharInput:
        ; Up or down. D3 = delta, D4 = the field, A2 = the field in the date, A4 = MAXVAL.
        BSR.S     CopyDate0to1                  ; keep the date
        ADD.W     D3,(A2)
        BSR.S     xValidDate
        BLT.S     SetNewDate                    ; the new date is good
        ; A field is wrong. Is it a smaller unit than the field that changed?
        CMPI.W    #pmField,D0
        BNE.S     CopyDateLoop.donePmAdjust
        MOVE.W    #hourField,D0                 ; the hour is wrong if pm is wrong
CopyDateLoop.donePmAdjust:
        CMP.W     D4,D0
        BLE.S     CopyDateLoop.NoFiner          ; no: it is the field itself, or a larger unit
        ; Yes: make the wrong field smaller until the date is good, for example the day 31 in a
        ;      short month.
        ADD.W     D0,D0
        LEA       tdDate(A6,D0.W),A3
        MOVE.W    0(A4,D0.W),D5                 ; the number of values
CopyDateLoop.FinerLoop:
        SUBQ.W    #1,(A3)
        BSR.S     xValidDate
        DBLT      D5,CopyDateLoop.FinerLoop
        BLT.S     SetNewDate                    ; good
        ; The field itself is after its last or before its first value. Go back by the number of
        ; values. Then go on with delta until the date is good: this is the value at the other end.
CopyDateLoop.NoFiner:
        LEA       tdSaved(A6),A0
        LEA       tdDate(A6),A1
        BSR.S     CopyDateA0toA1                ; the date before the change
        MOVE.W    D4,D0
        ADD.W     D0,D0
        MOVE.W    0(A4,D0.W),D5                 ; the number of values
        MOVE.W    D5,D0
        TST.W     D3
        BLT.S     CopyDateLoop.DeltaNegative    ; delta -1: go up
        NEG.W     D0                            ; delta 1: go down
CopyDateLoop.DeltaNegative:
        ADD.W     D0,(A2)
CopyDateLoop.BackwardsLoop:
        ADD.W     D3,(A2)
        BSR.S     xValidDate
        DBLT      D5,CopyDateLoop.BackwardsLoop
        BLT.S     SetNewDate                    ; good
UnknownError:
        MOVEQ     #toggleUnknown,D0
        BRA.S     CopyDateLoop.ToggleResult
SetNewDate:
        LEA       tdNewSecs(A6),A0
        MOVEA.L   tdSecs(A6),A1                 ; the time of the caller
        MOVE.W    #4,D0                         ; 5 words are copied, but a LongDateTime has 4: a fault
        BSR.S     CopyDateLoop
ReturnOk:
        MOVEQ     #toggleOk,D0
CopyDateLoop.ToggleResult:
        MOVE.W    D0,tdResult(A6)
ToggleExit:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        MOVE.W    #$12,D0                       ; size of the arguments with the selector
        BRA.W     STDUNLINK
        ; The name of the routine, for a debugger.
        DC.B      8,'TOGGLEDA',0
