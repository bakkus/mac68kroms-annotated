; 019FFE-PackageMgr.s
; Package Manager and date conversion (Toolbox/PackageMgr.a, SexyDate.a)
; $019FFE-$01A19C
;
; A package is a 'PACK' resource with code that programs call through one trap. This module has the
; traps for the 16 packages, 0 to 15. PACK 4, 5 and 7 are in the ROM, and the others must come from
; a file.
;
; THE HANDLES. Low memory has the handle of each package, in AppPacks (0 to 7) and App2Packs (8 to
; 15). A handle of 0 tells that there is no such package. InitPack only finds the resource and keeps
; the handle. _InitApplZone calls _InitAllPacks for each new application heap, because the packages
; from a file can be in the heap that goes away. InitAllPacks also sets the floating-point
; environment (FPState) to its initial condition.
;
; A CALL. Each package trap is only a BSR.S to PackJump, which finds the number of the package from
; the return address. If the package is not in memory, PackJump loads it. Then it jumps to the first
; byte of the package, with the registers and the stack of the caller. If there is no package, the
; result is system error 17 plus the number of the package.
;
; DATES. Secs2Date and Date2Secs, at the end, have no connection with the packages. They convert
; between seconds since 1904-01-01 and a record of 7 words: year, month, day, hour, minute, second
; and day of the week. For the months they use a linear formula, not a table.
;
; FAULTS. PackJump has a fault.

;---------------------------------------------------------------------------------------------------
; InitPack                                                                                  $019FFE
;
; The trap _InitPack. It gets the handle of one package, a resource of type 'PACK', and keeps it in
; low memory. The package does not operate yet. If the resource is not there, the handle is 0, and
; the first call of the package gives a system error.
;
; In:    4(SP).W  number of the package, 0 to 15
; Out:   the handle, in AppPacks or App2Packs. The routine removes the argument.
; Uses:  D0, A0
; Name:  Apple, PackageMgr.a:138
; Apple: Toolbox/PackageMgr.a:138-158
; Map:   FMGREND, PACKDISPATCHER and INITPACK
;---------------------------------------------------------------------------------------------------
InitPack:
FMGREND:
PACKDISPATCHER:
        ; The stack after these steps: ID, type, space for the handle, return address, number.
        SUBQ.L    #4,SP                         ; space for the handle
        MOVE.L    #'PACK',-(SP)
        MOVE.W    $C(SP),-(SP)                  ; the ID = the number of the package
        ; This word (MapFalse of Apple) sets 2 flags. RomMapInsert = $FF: look also in the ROM
        ; resources. TmpResLoad = 0: do not read the resource here. The first call of the package
        ; reads it.
        MOVE.W    #$FF00,RomMapInsert
        _GetResource
        MOVE.W    8(SP),D0                      ; the number again
        BSR.S     GetPHand                      ; A0 = the position for the handle
        MOVE.L    (SP)+,(A0)
        MOVEA.L   (SP)+,A0                      ; return address
        ADDQ.L    #2,SP                         ; remove the number
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; InitAllPacks                                                                              $01A020
;
; The trap _InitAllPacks. It calls InitPack for packages 0 to 15, and it sets the floating-point
; environment to its initial condition.
;
; The routine has no loop of calls. It puts 16 arguments and 16 return addresses on the stack. Each
; return address is InitPack, only the last one is the caller. Thus each InitPack returns into the
; next one.
;
; In:    none
; Out:   16 handles in AppPacks and App2Packs
;        FPState
; Uses:  D0, A0
; Apple: Toolbox/PackageMgr.a:163-176
;---------------------------------------------------------------------------------------------------
InitAllPacks:
        MOVEA.L   (SP)+,A0                      ; A0 = the caller, the return address for package 15
        MOVEQ     #$F,D0                        ; package 15 is the first on the stack, thus it is the last one to start
InitAllPacks.push:
        MOVE.W    D0,-(SP)
        MOVE.L    A0,-(SP)
        LEA       InitPack(PC),A0               ; the return address for all other packages
        DBF       D0,InitAllPacks.push
        MOVE.L    A0,-(SP)                      ; the RTS below starts InitPack for package 0
        CLR.W     FPState                       ; the initial environment: no exceptions, no halts
        LEA       FPException(PC),A0
        MOVE.L    A0,FPState+2                  ; the address of the halt routine
        RTS                                     ; to InitPack

;---------------------------------------------------------------------------------------------------
; FPException                                                                               $01A040
;
; The default halt routine of the floating-point package. It stops the system with system error 16.
; An application can put its own routine in FPState+2.
; If a debugger continues the program, the code of GetPHand comes next.
;
; In:    none
; Out:   does not return
; Uses:  D0
; Name:  Apple, PackageMgr.a:183
; Apple: Toolbox/PackageMgr.a:183-185
;---------------------------------------------------------------------------------------------------
FPException:
        MOVEQ     #dsFPErr,D0
        _SysError

;---------------------------------------------------------------------------------------------------
; GetPHand                                                                                  $01A044
;
; Finds the position in low memory that has the handle of a package. There are 2 tables of 8
; handles, at different addresses.
;
; In:    D0.W  number of the package, 0 to 15
; Out:   A0.L  address of the handle in low memory
; Uses:  D0, A0
; Apple: Toolbox/PackageMgr.a:194-203
;---------------------------------------------------------------------------------------------------
GetPHand:
        LEA       App2Packs,A0                  ; packages 8 to 15
        SUBQ.W    #8,D0
        BGE.S     GetPHand.index
        LEA       AppPacks,A0                   ; packages 0 to 7
        ADDQ.W    #8,D0
GetPHand.index:
        LSL.W     #2,D0                         ; 4 bytes for each handle
        ADDA.W    D0,A0
        RTS

;---------------------------------------------------------------------------------------------------
; PackJump                                                                                  $01A058
;
; The code for all 16 package traps. It finds which trap made the call, loads the package if it is
; not in memory, and jumps to its first byte. All registers stay as they are, because a package can
; have arguments in registers.
;
; Each package trap is one BSR.S, 2 bytes long. Its return address, less the address of Pack1, is
; thus 2 times the number of the package. No code returns to that address: PackJump puts the address
; of the package there, and RTS jumps to it.
;
; In:    (SP).L  return address of the BSR.S in the package trap
;        4(SP)   return address and arguments of the caller
; Out:   does not return to the trap. The package gets the stack of the caller.
; Uses:  none, and what ResErrProc and the package change
; Name:  ours (Apple: PackCom, PackageMgr.a:211)
; Apple: Toolbox/PackageMgr.a:211-249
;---------------------------------------------------------------------------------------------------
PackJump:
        MOVEM.L   D0/A0,-(SP)
        MOVE.L    8(SP),D0                      ; the return address of the BSR.S
        LEA       Pack1(PC),A0
        SUB.L     A0,D0                         ; 2 times the number
        LSR.W     #1,D0                         ; the number of the package
        BSR.S     GetPHand                      ; A0 = position of the handle
        TST.L     (A0)
        BEQ.S     PackJump.noPack               ; no handle: there is no such resource
        MOVEA.L   (A0),A0                       ; A0 = the handle
        TST.L     (A0)
        BNE.S     PackJump.loaded               ; the package is in memory
        ; The package is not in memory: InitPack did not load it, or the Memory Manager purged it.
        ; $FFFF (MapTrue of Apple): look also in the ROM resources, and read the data.
        MOVE.L    A0,-(SP)
        MOVE.W    #$FFFF,RomMapInsert
        _LoadResource                           ; does not change A0
        ; A bug: the code does not test ResErr. After a read error the master pointer is not 0, and
        ; the block has incorrect data. Then the RTS goes into that data.
        TST.L     (A0)
        BEQ.S     PackJump.noPack               ; not loaded: error
        ; The flags in the high byte of the master pointer must not go into the PC.
PackJump.loaded:
        MOVE.L    (A0),D0
        _StripAddress
        MOVE.L    D0,8(SP)                      ; replaces the return address of the BSR.S
        MOVEM.L   (SP)+,D0/A0
        RTS                                     ; to the package
        ; There is no package. The system error is 17 plus the number of the package. Apple has
        ; names for packages 0 to 7 only. Packages 8 to 15 give 25 to 32. Some of these numbers are
        ; also other errors: 25 is dsMemFullErr and 26 is dsBadLaunch.
PackJump.noPack:
        MOVE.L    8(SP),D0
        LEA       Pack1(PC),A0
        SUB.L     A0,D0
        LSR.W     #1,D0                         ; the number again
        ADDI.W    #dsNoPackErr,D0
        _SysError

;---------------------------------------------------------------------------------------------------
; Pack0                                                                                     $01A0A2
;
; The trap _Pack0: package 0, the List Manager.
;
; In:    the arguments of the package
; Out:   does not return here: the package returns to the caller
; Uses:  none, and what ResErrProc and the package change
; Apple: Toolbox/PackageMgr.a:255
;---------------------------------------------------------------------------------------------------
Pack0:
        BSR.S     PackJump                      ; the return address gives the number 0

;---------------------------------------------------------------------------------------------------
; Pack1                                                                                     $01A0A4
;
; The trap _Pack1: package 1. This ROM does not have it, and no code here shows its use.
;
; In:    the arguments of the package
; Out:   does not return here: the package returns to the caller
; Uses:  none, and what ResErrProc and the package change
; Apple: Toolbox/PackageMgr.a:256
;---------------------------------------------------------------------------------------------------
Pack1:
        BSR.S     PackJump                      ; the return address gives the number 1

;---------------------------------------------------------------------------------------------------
; Pack2                                                                                     $01A0A6
;
; The trap _Pack2: package 2, the Disk Initialization Package.
;
; In:    the arguments of the package
; Out:   does not return here: the package returns to the caller
; Uses:  none, and what ResErrProc and the package change
; Apple: Toolbox/PackageMgr.a:257
;---------------------------------------------------------------------------------------------------
Pack2:
        BSR.S     PackJump                      ; the return address gives the number 2

;---------------------------------------------------------------------------------------------------
; Pack3                                                                                     $01A0A8
;
; The trap _Pack3: package 3, the Standard File Package.
;
; In:    the arguments of the package
; Out:   does not return here: the package returns to the caller
; Uses:  none, and what ResErrProc and the package change
; Apple: Toolbox/PackageMgr.a:258
;---------------------------------------------------------------------------------------------------
Pack3:
        BSR.S     PackJump                      ; the return address gives the number 3

;---------------------------------------------------------------------------------------------------
; PACK4                                                                                     $01A0AA
;
; The trap _FP68K: package 4, the floating-point arithmetic. It is in this ROM.
;
; In:    the arguments of the package
; Out:   does not return here: the package returns to the caller
; Uses:  none. After FOREM also D0
; Apple: Toolbox/PackageMgr.a:259
;---------------------------------------------------------------------------------------------------
PACK4:
        BSR.S     PackJump                      ; the return address gives the number 4

;---------------------------------------------------------------------------------------------------
; PACK5                                                                                     $01A0AC
;
; The trap _Elems68K: package 5, the elementary functions. It is in this ROM.
;
; In:    the arguments of the package
; Out:   does not return here: the package returns to the caller
; Uses:  none
; Apple: Toolbox/PackageMgr.a:260
;---------------------------------------------------------------------------------------------------
PACK5:
        BSR.S     PackJump                      ; the return address gives the number 5

;---------------------------------------------------------------------------------------------------
; Pack6                                                                                     $01A0AE
;
; The trap _Pack6: package 6, the International Utilities Package.
;
; In:    the arguments of the package
; Out:   does not return here: the package returns to the caller
; Uses:  none, and what ResErrProc and the package change
; Apple: Toolbox/PackageMgr.a:261
;---------------------------------------------------------------------------------------------------
Pack6:
        BSR.S     PackJump                      ; the return address gives the number 6

;---------------------------------------------------------------------------------------------------
; Pack7                                                                                     $01A0B0
;
; The trap _DECSTR68K: package 7, the conversion between binary and decimal numbers. It is in this
; ROM.
;
; In:    the arguments of the package
; Out:   does not return here: the package returns to the caller
; Uses:  D0, D1, A0, A1. Selector 0 changes none of them, selector 1 changes only D0
; Apple: Toolbox/PackageMgr.a:262
;---------------------------------------------------------------------------------------------------
Pack7:
        BSR.S     PackJump                      ; the return address gives the number 7

;---------------------------------------------------------------------------------------------------
; Pack8                                                                                     $01A0B2
;
; The trap _Pack8: package 8. This ROM does not have it, and no code here shows its use.
;
; In:    the arguments of the package
; Out:   does not return here: the package returns to the caller
; Uses:  none, and what ResErrProc and the package change
; Apple: Toolbox/PackageMgr.a:263
;---------------------------------------------------------------------------------------------------
Pack8:
        BSR.S     PackJump                      ; the return address gives the number 8

;---------------------------------------------------------------------------------------------------
; Pack9                                                                                     $01A0B4
;
; The trap _Pack9: package 9. This ROM does not have it, and no code here shows its use.
;
; In:    the arguments of the package
; Out:   does not return here: the package returns to the caller
; Uses:  none, and what ResErrProc and the package change
; Apple: Toolbox/PackageMgr.a:264
;---------------------------------------------------------------------------------------------------
Pack9:
        BSR.S     PackJump                      ; the return address gives the number 9

;---------------------------------------------------------------------------------------------------
; Pack10                                                                                    $01A0B6
;
; The trap _Pack10: package 10. This ROM does not have it, and no code here shows its use.
;
; In:    the arguments of the package
; Out:   does not return here: the package returns to the caller
; Uses:  none, and what ResErrProc and the package change
; Apple: Toolbox/PackageMgr.a:265
;---------------------------------------------------------------------------------------------------
Pack10:
        BSR.S     PackJump                      ; the return address gives the number 10

;---------------------------------------------------------------------------------------------------
; Pack11                                                                                    $01A0B8
;
; The trap _Pack11: package 11. This ROM does not have it, and no code here shows its use.
;
; In:    the arguments of the package
; Out:   does not return here: the package returns to the caller
; Uses:  none, and what ResErrProc and the package change
; Apple: Toolbox/PackageMgr.a:266
;---------------------------------------------------------------------------------------------------
Pack11:
        BSR.S     PackJump                      ; the return address gives the number 11

;---------------------------------------------------------------------------------------------------
; Pack12                                                                                    $01A0BA
;
; The trap _Pack12: package 12. This ROM does not have it, and no code here shows its use.
;
; In:    the arguments of the package
; Out:   does not return here: the package returns to the caller
; Uses:  none, and what ResErrProc and the package change
; Apple: Toolbox/PackageMgr.a:267
;---------------------------------------------------------------------------------------------------
Pack12:
        BSR.S     PackJump                      ; the return address gives the number 12

;---------------------------------------------------------------------------------------------------
; Pack13                                                                                    $01A0BC
;
; The trap _Pack13: package 13. This ROM does not have it, and no code here shows its use.
;
; In:    the arguments of the package
; Out:   does not return here: the package returns to the caller
; Uses:  none, and what ResErrProc and the package change
; Apple: Toolbox/PackageMgr.a:268
;---------------------------------------------------------------------------------------------------
Pack13:
        BSR.S     PackJump                      ; the return address gives the number 13

;---------------------------------------------------------------------------------------------------
; Pack14                                                                                    $01A0BE
;
; The trap _Pack14: package 14. This ROM does not have it, and no code here shows its use.
;
; In:    the arguments of the package
; Out:   does not return here: the package returns to the caller
; Uses:  none, and what ResErrProc and the package change
; Apple: Toolbox/PackageMgr.a:269
;---------------------------------------------------------------------------------------------------
Pack14:
        BSR.S     PackJump                      ; the return address gives the number 14

;---------------------------------------------------------------------------------------------------
; Pack15                                                                                    $01A0C0
;
; The trap _Pack15: package 15. This ROM does not have it, and no code here shows its use.
;
; In:    the arguments of the package
; Out:   does not return here: the package returns to the caller
; Uses:  none, and what ResErrProc and the package change
; Apple: Toolbox/PackageMgr.a:270
;---------------------------------------------------------------------------------------------------
Pack15:
        BSR.S     PackJump                      ; the return address gives the number 15

;---------------------------------------------------------------------------------------------------
; Secs2Date                                                                                 $01A0C2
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
PACKMGREND:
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
        BNE.S     Secs2Date.janFeb              ; not a leap year
        ADDQ.W    #1,D3
Secs2Date.janFeb:
        CLR.W     D2
        SWAP      D2
        LSR.W     #2,D2                         ; D2 = day of the year, from 0
        ; The month comes from a straight line, not from a table. The line is correct only for
        ; months from March on. Thus January and February are a different case, and the day count
        ; starts again at March 1.
        MOVEQ     #1,D4                         ; add 1 to the month for January and February
        CMP.W     D3,D2
        BLT.S     Secs2Date.line                ; before March
        ADDQ.W    #2,D4                         ; add 3 for all other months
        SUB.W     D3,D2                         ; days since March 1
        ; Months = (days * 128 + 71) / 3919. This is 30.6 days for each month. The remainder / 128
        ; is the day of the month.
Secs2Date.line:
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
; Date2Secs                                                                                 $01A13A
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
        BLE.S     Date2Secs.line                ; January or February
        SUBQ.W    #2,D2                         ; months since March
        MOVEQ     #31+28,D3
        ANDI.W    #3,D4                         ; a leap year?
        BNE.S     Date2Secs.notLeap
        ADDQ.W    #1,D3
Date2Secs.notLeap:
        ADD.W     D3,D1                         ; add January and February
Date2Secs.line:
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
