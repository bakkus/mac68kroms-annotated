; PackageMgr.s
; Package Manager
; $00FE82-$00FF1E
;
; A package is a resource of type 'PACK'. A program calls it
; through one trap. This file has the traps for packages 0 to
; 7. The code of a package is in the resource. Pack4 is
; FP68K, the arithmetic. Pack5 is Elems68K, the elementary
; functions. Pack7 is DECSTR68K, binary and decimal. Pack6 is
; the international utilities.
;
; AppPacks is eight handles. A handle of 0 means InitPack did
; not find the resource. InitPack stores the handle and leaves
; the resource unloaded. InitAllPacks does that for packages
; 4, 5, 6 and 7, then clears the word at FPState and stores
; the halt routine. The other four traps are here, and
; InitAllPacks leaves their handles alone.
;
; Each trap is one BSR.S. The dispatcher takes the package
; number from the return address, loads the resource when the
; master pointer is empty, and jumps to the first byte. The
; package returns to the program. If the handle is 0, the
; system error is 17 plus the number.
;
; Doc:   Inside Macintosh Vol I, The Package Manager
; Apple: Toolbox/PackageMgr.a
;---------------------------------------------------------------------------------------------------
; InitPack                                                                                  $00FE82
;
; PROCEDURE InitPack (packID: INTEGER). Gets the handle of one
; 'PACK' resource and stores it in AppPacks. The number is the
; resource ID. ResLoad is 0 for the call, so an unloaded
; resource comes back as an empty handle. The first use of
; the package reads it. A missing resource stores 0.
;
; In:    4(SP).W  the package number, 0 to 7
; Out:   the handle in AppPacks. The argument is removed
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol I, The Package Manager, InitPack
; Apple: Toolbox/PackageMgr.a
;---------------------------------------------------------------------------------------------------
InitPack:
        CLR.W     -(SP)                         ; ResLoad = 0
        _SetResLoad
        SUBQ.L    #4,SP                         ; space for the handle
        MOVE.L    #$5041434B,-(SP)              ; 'PACK'
        MOVE.W    $C(SP),-(SP)                  ; the number, which is the resource ID
        _GetResource
        MOVE.W    8(SP),D0                      ; the number again
        LSL.W     #2,D0                         ; four bytes for each handle
        LEA       AppPacks,A1
        MOVE.L    (SP)+,0(A1,D0.W)              ; the handle, or 0
        MOVE.B    #1,-(SP)                      ; ResLoad = 1. A7 moves two for a byte
        _SetResLoad
        MOVEA.L   (SP)+,A0                      ; return address
        ADDQ.L    #2,SP                         ; the package number
        JMP       (A0)
;---------------------------------------------------------------------------------------------------
; InitAllPacks                                                                              $00FEAE
;
; PROCEDURE InitAllPacks. Calls InitPack for packages 4, 5, 6
; and 7. Then the environment word at FPState is 0, and the
; long after it is the halt routine.
;
; In:    none
; Out:   AppPacks for packages 4 to 7. FPState and the halt
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol I, The Package Manager, InitAllPacks
; Apple: Toolbox/PackageMgr.a
;---------------------------------------------------------------------------------------------------
InitAllPacks:
        MOVE.W    #4,-(SP)                      ; FP68K
        BSR.S     InitPack
        MOVE.W    #5,-(SP)                      ; Elems68K
        BSR.S     InitPack
        MOVE.W    #6,-(SP)                      ; international utilities
        BSR.S     InitPack
        MOVE.W    #7,-(SP)                      ; DECSTR68K
        BSR.S     InitPack
        CLR.W     FPState                       ; the environment word
        LEA       SANE_HALT_HANDLER(PC),A0
        MOVE.L    A0,FPState+fpHaltVec          ; the halt routine
        RTS
;---------------------------------------------------------------------------------------------------
; SANE_HALT_HANDLER                                                                         $00FED4
;
; The halt routine InitAllPacks installs. It stops with system
; error 16, dsFPErr. A program can store another address at
; FPState+fpHaltVec.
;
; In:    none
; Out:   does not return
; Uses:  D0
; Apple: Toolbox/PackageMgr.a
;---------------------------------------------------------------------------------------------------
SANE_HALT_HANDLER:
        MOVEQ     #16,D0                        ; dsFPErr
        _SysError
;---------------------------------------------------------------------------------------------------
; PACK_DISPATCH                                                                             $00FED8
;
; The body of every package trap. The BSR.S in the trap leaves
; its return address on the stack. That address, minus Pack1,
; is twice the package number: Pack0 returns at Pack1, and
; each next trap is two bytes later. Doubling the difference
; is the offset of the handle in AppPacks.
;
; The return address is replaced with the master pointer, and
; RTS enters the package. D0 and A0 come back as the caller
; left them. A load can change the other registers first.
; The high byte of a master pointer is flags. The fetch uses
; the low three bytes.
;
; In:    (SP).L  the return address of the BSR.S
;        4(SP)  the return address and arguments of the program
; Out:   does not return to the trap. The package has the
;        stack of the program
; Uses:  D0 and A0 are restored. A load changes other registers
; Apple: Toolbox/PackageMgr.a
;---------------------------------------------------------------------------------------------------
PACK_DISPATCH:
        MOVEM.L   D0/A0,-(SP)
        MOVE.L    8(SP),D0                      ; the return address of the BSR.S
        LEA       Pack1(PC),A0
        SUB.L     A0,D0                         ; twice the package number
        ADD.W     D0,D0                         ; the offset of the handle
        LEA       AppPacks,A0
        ADDA.L    D0,A0
        TST.L     (A0)
        BEQ.S     PACKDISP_FAIL                 ; the handle is 0
        MOVEA.L   (A0),A0
        TST.L     (A0)
        BNE.S     PACKDISP_LOADED               ; the package is in memory
        MOVE.L    A0,-(SP)
        _LoadResource                           ; a failure leaves the master pointer 0
PACKDISP_LOADED:
        MOVE.L    (A0),8(SP)                    ; replaces the return address of the BSR.S
        MOVEM.L   (SP)+,D0/A0
        RTS                                     ; into the package
PACKDISP_FAIL:
        LSR.W     #2,D0                         ; the package number
        ADDI.W    #$0011,D0                     ; dsNoPackErr plus the number
        _SysError
;---------------------------------------------------------------------------------------------------
; Pack0                                                                                     $00FF0E
;
; The trap _Pack0, package 0. The return address selects the
; handle. InitAllPacks does not get this package.
;
; In:    the arguments of the package
; Out:   the package returns to the program
; Uses:  what the load and the package change
; Doc:   Inside Macintosh Vol I, The Package Manager
; Apple: Toolbox/PackageMgr.a
;---------------------------------------------------------------------------------------------------
Pack0:
        BSR.S     PACK_DISPATCH                 ; the return address gives package 0
;---------------------------------------------------------------------------------------------------
; Pack1                                                                                     $00FF10
;
; The trap _Pack1, package 1. InitAllPacks does not get this
; package.
;
; In:    the arguments of the package
; Out:   the package returns to the program
; Uses:  what the load and the package change
; Doc:   Inside Macintosh Vol I, The Package Manager
; Apple: Toolbox/PackageMgr.a
;---------------------------------------------------------------------------------------------------
Pack1:
        BSR.S     PACK_DISPATCH                 ; the return address gives package 1
;---------------------------------------------------------------------------------------------------
; Pack2                                                                                     $00FF12
;
; The trap _Pack2, package 2. InitAllPacks does not get this
; package.
;
; In:    the arguments of the package
; Out:   the package returns to the program
; Uses:  what the load and the package change
; Doc:   Inside Macintosh Vol I, The Package Manager
; Apple: Toolbox/PackageMgr.a
;---------------------------------------------------------------------------------------------------
Pack2:
        BSR.S     PACK_DISPATCH                 ; the return address gives package 2
;---------------------------------------------------------------------------------------------------
; Pack3                                                                                     $00FF14
;
; The trap _Pack3, package 3. InitAllPacks does not get this
; package.
;
; In:    the arguments of the package
; Out:   the package returns to the program
; Uses:  what the load and the package change
; Doc:   Inside Macintosh Vol I, The Package Manager
; Apple: Toolbox/PackageMgr.a
;---------------------------------------------------------------------------------------------------
Pack3:
        BSR.S     PACK_DISPATCH                 ; the return address gives package 3
;---------------------------------------------------------------------------------------------------
; Pack4                                                                                     $00FF16
;
; The trap _Pack4, package 4, the arithmetic. FP68K is the
; same entry. The halt routine above is the one InitAllPacks
; stores for it.
;
; In:    the arguments of the package
; Out:   the package returns to the program
; Uses:  what the load and the package change
; Doc:   Inside Macintosh Vol I, The Package Manager
; Apple: Toolbox/PackageMgr.a
;---------------------------------------------------------------------------------------------------
Pack4:
FP68K:
        BSR.S     PACK_DISPATCH                 ; the return address gives package 4
;---------------------------------------------------------------------------------------------------
; Pack5                                                                                     $00FF18
;
; The trap _Pack5, package 5, the elementary functions.
; Elems68K is the same entry.
;
; In:    the arguments of the package
; Out:   the package returns to the program
; Uses:  what the load and the package change
; Doc:   Inside Macintosh Vol I, The Package Manager
; Apple: Toolbox/PackageMgr.a
;---------------------------------------------------------------------------------------------------
Pack5:
Elems68K:
        BSR.S     PACK_DISPATCH                 ; the return address gives package 5
;---------------------------------------------------------------------------------------------------
; Pack6                                                                                     $00FF1A
;
; The trap _Pack6, package 6, the international utilities.
;
; In:    the arguments of the package
; Out:   the package returns to the program
; Uses:  what the load and the package change
; Doc:   Inside Macintosh Vol I, The Package Manager
; Apple: Toolbox/PackageMgr.a
;---------------------------------------------------------------------------------------------------
Pack6:
        BSR.S     PACK_DISPATCH                 ; the return address gives package 6
;---------------------------------------------------------------------------------------------------
; Pack7                                                                                     $00FF1C
;
; The trap _Pack7, package 7, binary and decimal. DECSTR68K
; is the same entry.
;
; In:    the arguments of the package
; Out:   the package returns to the program
; Uses:  what the load and the package change
; Doc:   Inside Macintosh Vol I, The Package Manager
; Apple: Toolbox/PackageMgr.a
;---------------------------------------------------------------------------------------------------
Pack7:
DECSTR68K:
        BSR.S     PACK_DISPATCH                 ; the return address gives package 7
