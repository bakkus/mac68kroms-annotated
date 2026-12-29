; PACKDISPATCHER.s
; Package Manager (Toolbox/PackageMgr.a)
;
; This introduction is about the 2 files PACKDISPATCHER.s and SEXYDATE.s.
;
; A package is a 'PACK' resource with code that programs call through one trap. PACKDISPATCHER.s has
; the traps for the 16 packages, 0 to 15. PACK 4, 5 and 7 are in the ROM (_PACK_4_.s, _PACK_5_.s,
; _PACK_7_.s), and the others must come from a file.
;
; THE HANDLES. Low memory has the handle of each package, in AppPacks (0 to 7) and App2Packs (8 to
; 15). A handle of 0 tells that InitPack did not get the resource. InitPack only finds it and keeps
; the handle. _InitApplZone calls _InitAllPacks for each new application heap, because the packages
; from a file can be in the heap that goes away. InitAllPacks also clears the word at FPState and
; puts the address of FPException after it. PACK 4 calls the routine at this address for a halt.
; FPException gives system error 16.
;
; A CALL. The traps for PACK 4 and PACK 5, the floating-point packages, have a fast way. If the
; package is in memory, they jump to it directly. In all other cases, a package trap is only a BSR.S
; to PackJump. This routine finds the number of the package from the return address. If the package
; is not in memory, PackJump loads it. Then it jumps to the first byte of the package. The package
; gets the registers and the stack of the caller. If there is no package, the result is system error
; 17 plus the number of the package.
;
; DATES. Secs2Date and Date2Secs, in SEXYDATE.s, have no connection with the packages. They convert
; between seconds since 1904-01-01 and a record of 7 words: year, month, day, hour, minute, second
; and day of the week. For the months they use a linear formula, not a table.
;
; FAULTS. PackJump has a fault.

;---------------------------------------------------------------------------------------------------
; InitPack
;
; The trap _InitPack. It gets the handle of one package, a resource of type 'PACK', and keeps it in
; low memory. The package does not operate yet. If the resource is not there, the handle is 0, and
; the first call of the package gives a system error.
;
; In:    4(SP).W  number of the package, 0 to 15
; Out:   the handle, in AppPacks or App2Packs. The routine removes the argument.
; Uses:  D0, A0
; Name:  Apple, PackageMgr.a:126
; Map:   INITPACK and PACKDISPATCHER
; Apple: Toolbox/PackageMgr.a:138-158
;---------------------------------------------------------------------------------------------------
InitPack:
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
; InitAllPacks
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
; FPException
;
; The default halt routine of the floating-point package. It stops the system with system error 16.
; An application can put its own routine in FPState+2.
; If a debugger continues the program, the code of PACK4 comes next.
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
; PACK4
;
; The trap _Pack4: package 4, the arithmetic of SANE. The others, but not PACK5, go through
; PackJump. This one has a fast way, because a program calls it for each floating-point operation.
;
; If the package is in memory, the routine puts its address on the stack, and RTS jumps to it. If
; not, Pack4Slow does the usual work. The fast way does not remove the high byte of the address, as
; PackJump does. In 24-bit mode this has no effect.
;
; In:    the arguments of the package
; Out:   does not return here: the package returns to the caller
; Uses:  none, and what ResErrProc and the package change
; Map:   PACK4
;---------------------------------------------------------------------------------------------------
PACK4:
        MOVEM.L   D0/A0-A1,-(SP)                ; the position of A1 is the space for the address. The routine does not change A1
        MOVE.L    AppPacks+16,D0                ; the handle of package 4
        BEQ.S     PACK4.slow                    ; none: the usual way gives the system error
        MOVEA.L   D0,A0
        MOVE.L    (A0),8(SP)                    ; the address of the package. This MOVE also tests it
        BEQ.S     PACK4.slow                    ; the package is not in memory: load it
        MOVEM.L   (SP)+,D0/A0                   ; the address is now at the top of the stack
        RTS                                     ; to the package
PACK4.slow:
        MOVEM.L   (SP)+,D0/A0
        ADDQ.L    #4,SP                         ; remove the space for the address
        BRA.W     Pack4Slow

;---------------------------------------------------------------------------------------------------
; PACK5
;
; The trap _Pack5: package 5, the elementary functions of SANE. It has the same fast way as PACK4.
;
; In:    the arguments of the package
; Out:   does not return here: the package returns to the caller
; Uses:  none, and what ResErrProc and the package change
; Map:   PACK5
;---------------------------------------------------------------------------------------------------
PACK5:
        MOVEM.L   D0/A0-A1,-(SP)                ; the position of A1 is the space for the address. The routine does not change A1
        MOVE.L    AppPacks+20,D0                ; the handle of package 5
        BEQ.S     PACK5.slow                    ; none
        MOVEA.L   D0,A0
        MOVE.L    (A0),8(SP)                    ; the address of the package. This MOVE also tests it
        BEQ.S     PACK5.slow                    ; the package is not in memory
        MOVEM.L   (SP)+,D0/A0                   ; the address is now at the top of the stack
        RTS                                     ; to the package
PACK5.slow:
        MOVEM.L   (SP)+,D0/A0
        ADDQ.L    #4,SP                         ; remove the space for the address
        BRA.S     Pack5Slow

;---------------------------------------------------------------------------------------------------
; GetPHand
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
; PackJump
;
; The code for the package traps. It finds which trap made the call, loads the package if it is not
; in memory, and jumps to its first byte. All registers stay as they are, because a package can have
; arguments in registers. PACK4 and PACK5 come here only if the handle or the package is not there.
;
; Each call is one BSR.S, 2 bytes long. Its return address, less the address of Pack1, is thus 2
; times the number of the package. No code returns to that address: PackJump puts the address of the
; package there, and RTS jumps to it.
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
        BEQ.S     PackJump.noPack               ; no handle: InitPack did not get the resource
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
; Pack0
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
; Pack1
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
; Pack2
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
; Pack3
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
Pack4Slow:
        BSR.S     PackJump                      ; the return address gives the number 4
Pack5Slow:
        BSR.S     PackJump                      ; the return address gives the number 5

;---------------------------------------------------------------------------------------------------
; Pack6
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
; Pack7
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
; Pack8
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
; Pack9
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
; Pack10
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
; Pack11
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
; Pack12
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
; Pack13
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
; Pack14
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
; Pack15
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
PACKMGREND:
