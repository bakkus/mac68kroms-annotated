; INITDATECACHE.s
; Prepares the record that _String2Date and _String2Time need (_InitDateCache)
; $018A60-$018C6E
;
; The start of VALIDDATE.s also tells about this file.
;
; FAULTS. INITDATECACHE and CopyArray have faults.

;---------------------------------------------------------------------------------------------------
; INITDATECACHE                                                                             $018A60
;
; Prepares the record that _String2Date and _String2Time need (_InitDateCache). Thus these 2
; routines do not get the resources each time. The record has the current date, the names of the
; days and months, and the strings for AM and PM. It also has the 2 separators as tokens, and a
; TokenBlock.
;
; The data comes from 'itl0', 'itl1' and 'itl4' of the script for formats. If this script goes from
; right to left, the character $A0 is also a space.
;
; There are 3 faults. (1) The code gets the handle of 'itl0' and then loads 'itl1' before it uses
; 'itl0'. If the Memory Manager purges 'itl0' for this, the routine uses the address 0. (2) If a
; string in the resources has only spaces, see BLOCK2STRING. (3) At most 1 character of the string
; for a time with 24 hours gets into the record. STRING2TIME thus does not find a longer string.
; CopyArray has one more fault.
;
; In:    8(A6).L    the selector
;        $C(A6).L   address of the DateCacheRecord
; Out:   $10(A6).W  0, an error of the Resource Manager, or fatalDateTime
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilDate.a:1988-2389. There 'itl0' is used before 'itl1' comes.
;        PatchPortableROM.a:1230-1502 corrects CopyArray
; Doc:   Script Manager, InitDateCache (SpInside Macintosh, The Script Manager)
;---------------------------------------------------------------------------------------------------
INITDATECACHE:
        LINK.W    A6,#idcTime
        MOVEM.L   D3-D4/A2-A4,-(SP)
        CLR.W     idcResult(A6)
        MOVEA.L   idcCache(A6),A2
        ; The second space character: $A0 for a script from right to left, $20 again for the others.
        MOVE.B    #$20,idcAltSpace(A6)
        SUBQ.L    #6,SP                         ; the result of _IntlScript is the first argument of _GetScript
        MOVE.L    #smSelIntlScript,-(SP)
        _ScriptUtil
        MOVE.W    #smScriptRight,-(SP)
        MOVE.L    #smSelGetScript,-(SP)
        _ScriptUtil
        TST.L     (SP)+
        BEQ.S     INITDATECACHE.NoAltSpace
        MOVE.B    #$A0,idcAltSpace(A6)
        ; The current date, and the first date of the Macintosh.
INITDATECACHE.NoAltSpace:
        LEA       idcTime(A6),A0
        CLR.L     (A0)+                         ; the high long
        MOVE.L    Time,(A0)+
        PEA       idcTime(A6)
        PEA       dcNow(A2)
        MOVE.L    #smSelLongSecs2Date,-(SP)
        _ScriptUtil
        LEA       idcTime(A6),A0
        CLR.L     (A0)+
        CLR.L     (A0)+
        PEA       idcTime(A6)
        PEA       dcBase(A2)
        MOVE.L    #smSelLongSecs2Date,-(SP)
        _ScriptUtil
        ; Load 'itl0' and 'itl1'.
        CLR.L     -(SP)
        CLR.W     -(SP)                         ; 'itl0'
        MOVE.W    #iuGetIntl,-(SP)
        _Pack6
        MOVE.L    (SP)+,idcItl0(A6)
        MOVE.W    ResErr,D0
        BEQ.S     INITDATECACHE.GotIntl0Ok
        MOVE.W    D0,idcResult(A6)
        BRA.W     INITDATECACHE.Exit
INITDATECACHE.GotIntl0Ok:
        CLR.L     -(SP)
        MOVE.W    #1,-(SP)                      ; 'itl1'
        MOVE.W    #iuGetIntl,-(SP)
        _Pack6
        MOVE.L    (SP)+,idcItl1(A6)
        TST.W     ResErr
        BEQ.S     INITDATECACHE.GetSeparators
        MOVE.W    ResErr,idcResult(A6)
        BRA.W     INITDATECACHE.Exit
        ; Copy the strings and separators of 'itl0'. BLOCK2STRING can move memory, thus lock it.
INITDATECACHE.GetSeparators:
        MOVEA.L   idcItl0(A6),A3
        MOVEA.L   A3,A0
        _MoveHHi
        MOVEA.L   A3,A0
        _HLock
        MOVEA.L   (A3),A3                       ; 0 if the Memory Manager purged 'itl0': a fault
        LEA       eveStr(A3),A0
        LEA       dcEvening(A2),A1
        MOVEQ     #4,D0
        MOVE.B    #1,D1
        MOVE.B    idcAltSpace(A6),D2
        JSR       BLOCK2STRING(PC)
        LEA       mornStr(A3),A0
        LEA       dcMorning(A2),A1
        MOVEQ     #4,D0
        MOVE.B    #1,D1
        MOVE.B    idcAltSpace(A6),D2
        JSR       BLOCK2STRING(PC)
        LEA       timeSuff(A3),A0
        LEA       dc24Hour(A2),A1
        MOVEQ     #1,D0
        MOVE.B    #1,D1
        MOVE.B    idcAltSpace(A6),D2
        JSR       BLOCK2STRING(PC)
        MOVE.B    timeSep(A3),dcTimeSep(A2)     ; the character. The token comes below
        MOVE.B    dateOrder(A3),dcDateOrder(A2)
        MOVE.B    dateSep(A3),dcTimeSep+1(A2)   ; after the time separator, for one call of _IntlTokenize
        MOVEA.L   idcItl0(A6),A0
        _HUnlock
        ; The order of the long date. For the code, 0 is month, day, year, and $FF is day, month,
        ; year. Inside Macintosh has the opposite. This has no effect, because the 2 orders are
        ; equal in CvtTables. Each other format has 4 fields of 2 bits. Only the order of the day
        ; and the year is important, because day and month names are text.
        MOVEA.L   idcItl1(A6),A3
        MOVEA.L   A3,A0
        _MoveHHi
        MOVEA.L   A3,A0
        _HLock
        MOVEA.L   (A3),A3
        MOVEQ     #mdy,D1
        CLR.W     D0
        MOVE.B    lngDateFmt(A3),D0
        BEQ.S     INITDATECACHE.GotLong
        MOVEQ     #dmy,D1
        CMPI.B    #$FF,D0
        BEQ.S     INITDATECACHE.GotLong
INITDATECACHE.LongFmtLoop:
        MOVE.B    D0,D2                         ; the next field, from the low bits
        ANDI.B    #3,D2
        CMPI.B    #longDay,D2
        BEQ.S     INITDATECACHE.GotLong         ; the day comes first: dmy
        CMPI.B    #longYear,D2
        BEQ.S     INITDATECACHE.LongYearFirst
        LSR.B     #2,D0
        BNE.S     INITDATECACHE.LongFmtLoop
INITDATECACHE.LongYearFirst:
        MOVEQ     #ymd,D1                       ; also if all other bits are 0
INITDATECACHE.GotLong:
        MOVE.B    D1,dcLongOrder(A2)
        MOVE.B    abbrLen(A3),dcAbbrLen(A2)
        ; Copy the names. A4 has no effect: CopyArray copies from A3, and A3 goes on in the
        ; second call. Thus the first call copies the 7 days and 5 months, and the second one copies
        ; the other 7 months.
        LEA       months(A3),A4
        LEA       dcNames(A2),A1
        MOVEQ     #$B,D3                        ; 12 names
        JSR       CopyArray(PC)
        LEA       (A3),A4
        LEA       dcNames2(A2),A1
        MOVEQ     #6,D3                         ; 7 names
        JSR       CopyArray(PC)
        MOVEA.L   idcItl1(A6),A0
        _HUnlock
        ; Prepare the TokenBlock, for these 2 tokens and for the subsequent calls.
        LEA       idcTokens(A6),A0
        MOVE.L    A0,dcTokens+tokenList(A2)
        MOVEQ     #2,D0
        MOVE.L    D0,dcTokens+tokenLength(A2)   ; 2 tokens
        CLR.L     dcTokens+tokenCount(A2)
        CLR.L     dcTokens+doString(A2)         ; doString, doAppend, doAlphanumeric and doNest are off
        LEA       dcTokens+leftDelims(A2),A0
        MOVE.W    #$D,D0                        ; 14 words: the marks of quotes and comments, and 2 codes
INITDATECACHE.LOOP0:
        MOVE.W    #tokenNil,(A0)+               ; there is no such mark
        DBF       D0,INITDATECACHE.LOOP0
        CLR.L     -(SP)
        MOVE.W    #4,-(SP)                      ; 'itl4'
        MOVE.W    #iuGetIntl,-(SP)
        _Pack6
        MOVE.L    (SP)+,dcTokens+itlResource(A2)
        ; Change the 2 separators into tokens. The words then replace the characters.
        LEA       dcTimeSep(A2),A0
        MOVE.L    A0,dcTokens(A2)
        MOVEQ     #2,D0
        MOVE.L    D0,dcTokens+sourceLength(A2)  ; 2 characters
        CLR.B     -(SP)
        PEA       dcTokens(A2)
        MOVE.L    #smSelIntlTokenize,-(SP)
        _ScriptUtil
        TST.B     (SP)+
        BEQ.S     INITDATECACHE.GotSeparators
        MOVE.W    #fatalDateTime,idcResult(A6)
        BRA.S     INITDATECACHE.Exit
INITDATECACHE.GotSeparators:
        MOVE.W    idcTokens(A6),dcTimeSep(A2)
        MOVE.W    idcTokens+$E(A6),dcDateSep(A2) ; the second token
        MOVE.L    #32,dcTokens+tokenLength(A2)  ; the subsequent calls have space for 32 tokens
INITDATECACHE.Exit:
        MOVEM.L   (SP)+,D3-D4/A2-A4
        MOVE.W    #8,D0                         ; size of the argument with the selector
        BRA.W     STDUNLINK

;---------------------------------------------------------------------------------------------------
; CopyArray                                                                                 $018C4C
;
; Copies names from 'itl1' to the record of INITDATECACHE. In the resource and in the record, each
; name has 16 bytes: the length and the text.
;
; INITDATECACHE gives the source in A4, but the routine uses A3, which is the start of 'itl1' at the
; first call. The result is good all the same, because the 7 days and the 12 months are together in
; the resource and in the record. STRING2DATE looks for the days before the months.
;
; There is a fault: the routine puts the length only into the low byte of D0, but BLOCK2STRING uses
; the long. If 'itl2' has no tables, _UpperText gives the error $FF40 in D0. The length of each name
; after the first one then has no effect: the copy goes on to the next character 0, at most 255
; bytes.
;
; Name:  Apple, ScriptMgrUtilDate.a:2396
; In:    A1.L  the destination
;        A3.L  the source
;        D3.W  the number of names - 1
;        A6    the frame of INITDATECACHE
; Out:   A3.L  after the last name
; Uses:  D0-D4, A0, A1, A3
;---------------------------------------------------------------------------------------------------
CopyArray:
        MOVE.L    A1,D4                         ; D4 = the destination
CopyArray.name:
        MOVEA.L   A3,A0                         ; the source of 1994 has A4 here
        MOVEA.L   D4,A1
        MOVE.B    (A0)+,D0                      ; the length. The other bytes of D0 do not change: a fault
        MOVEQ     #1,D1                         ; remove spaces at the start
        MOVE.B    idcAltSpace(A6),D2
        JSR       BLOCK2STRING(PC)
        ADDI.L    #$10,D4
        ADDA.W    #$10,A3
        DBF       D3,CopyArray.name
        RTS
