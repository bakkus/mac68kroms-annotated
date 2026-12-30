; QuickGlue.s
; QuickDraw glue and small helpers
; $00B208-$00B280
;
; QuickDraw allocates, resizes, locks and disposes its handles here. It
; also reaches the cursor routines and FMSwapFont through vectors in low
; memory.
;
; NewHandle_Inline and SetHSize take a word size. The high half of D0 is
; cleared, so the trap sees an unsigned long. A nonzero result from
; _NewHandle or _SetHandleSize falls into MEMFULL_SYSERR. D0 becomes 25,
; dsMemFullErr. _SysError is called, and _Debugger runs if that returns.
; The caller does not resume.
;
; KILLPICTURE_BODY disposes the handle under the return address.
; KillPicture jumps to it, and other QuickDraw routines call it the same
; way. HLock_Inline and HUNLOCK_POP_RTS set and clear bit 7 of the master
; pointer, the lock flag, and then remove the handle.
;
; A PUSH_J routine pushes one long and returns into it. The caller's
; return address stays on the stack. Boot fills eight addresses from
; JHideCursor, through JmpTblInit and DT_mCRSRCore. The longs at $080C
; and $0810 have no include name. They hold P_ScrnAddress and P_ScrnSize.
; FMSwapFont is trap $A901. It pushes JSwapFont the same way. InitFonts
; stores SwapFont there, and QuickDraw jumps to this label.
;
; Doc:   Inside Macintosh Vol I, QuickDraw and the Font Manager
; Apple: QuickDraw/Classic/GrafAsm.m.a, LCursor.m.a
;        Toolbox/FontMgr/FontMgr.a


;---------------------------------------------------------------------------------------------------
; NewHandle_Inline                                                                          $00B208
;
; Allocates a relocatable block. The caller leaves a long for the handle,
; pushes the word size, and calls. The handle replaces that long.
;
; In:    4(SP).W  the size
;        6(SP).L  space for the handle
; Out:   (SP).L  the handle. A failed _NewHandle stops in MEMFULL_SYSERR
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol II, Memory Manager, NewHandle
; Apple: QuickDraw/Classic/GrafAsm.m.a
;---------------------------------------------------------------------------------------------------
NewHandle_Inline:
        MOVEQ     #0,D0                         ; high word of the size
        MOVEA.L   (SP)+,A1
        MOVE.W    (SP)+,D0
        _NewHandle
        BNE.S     MEMFULL_SYSERR                ; nonzero: system error 25
        MOVE.L    A0,(SP)                       ; the handle, in the reserved long
        JMP       (A1)
MEMFULL_SYSERR:
        MOVEQ     #25,D0                        ; dsMemFullErr
        _SysError
        _Debugger                               ; runs if _SysError returns

;---------------------------------------------------------------------------------------------------
; SetHSize                                                                                  $00B21C
;
; Changes the size of a handle. The new size is a word, zero-extended to
; the long _SetHandleSize takes. The handle and the size are popped
; before the trap. A nonzero result stops in MEMFULL_SYSERR.
;
; In:    4(SP).W  the new size
;        6(SP).L  the handle
; Out:   the arguments are removed. No return on failure
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol II, Memory Manager, SetHandleSize
; Apple: QuickDraw/Classic/GrafAsm.m.a
;---------------------------------------------------------------------------------------------------
SetHSize:
        MOVEQ     #0,D0                         ; high word of the new size
        MOVEA.L   (SP)+,A1
        MOVE.W    (SP)+,D0
        MOVEA.L   (SP)+,A0
        _SetHandleSize
        BNE.S     MEMFULL_SYSERR
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; KILLPICTURE_BODY                                                                          $00B22A
;
; Disposes one handle. The return address is popped first, so a jump
; from KillPicture returns to KillPicture's caller. The result of
; _DisposHandle is ignored.
;
; In:    4(SP).L  the handle
; Out:   the handle is removed
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, KillPicture
; Apple: QuickDraw 1984: Pictures.a
;---------------------------------------------------------------------------------------------------
KILLPICTURE_BODY:
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0                      ; the handle
        _DisposHandle
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; HLock_Inline                                                                              $00B232
;
; Sets bit 7 of the master pointer, the lock flag, and removes the
; handle. The address in the master pointer is left as it was.
;
; In:    4(SP).L  the handle
; Out:   the handle is locked, and removed from the stack
; Uses:  A0
; Doc:   Inside Macintosh Vol II, Memory Manager, HLock
; Apple: QuickDraw/Classic/GrafAsm.m.a
;---------------------------------------------------------------------------------------------------
HLock_Inline:
        MOVEA.L   4(SP),A0
        BSET.B    #7,(A0)                       ; lock bit of the master pointer
        MOVE.L    (SP)+,(SP)                    ; drop the handle
        RTS

;---------------------------------------------------------------------------------------------------
; HUNLOCK_POP_RTS                                                                           $00B23E
;
; Clears bit 7 of the master pointer and removes the handle.
;
; In:    4(SP).L  the handle
; Out:   the handle is unlocked, and removed from the stack
; Uses:  A0
; Doc:   Inside Macintosh Vol II, Memory Manager, HUnlock
; Apple: QuickDraw/Classic/GrafAsm.m.a
;---------------------------------------------------------------------------------------------------
HUNLOCK_POP_RTS:
        MOVEA.L   4(SP),A0
        BCLR.B    #7,(A0)                       ; clear the lock bit
        MOVE.L    (SP)+,(SP)                    ; drop the handle
        RTS

;---------------------------------------------------------------------------------------------------
; PUSH_JShowCursor                                                                          $00B24A
;
; ShowCursor comes here. The RTS jumps to the address in JShowCursor,
; and P_ShowCursor returns to ShowCursor's caller.
;
; In:    none
; Out:   none
; Uses:  none
; Doc:   Inside Macintosh Vol I, QuickDraw, ShowCursor
; Apple: QuickDraw/Classic/LCursor.m.a
;---------------------------------------------------------------------------------------------------
PUSH_JShowCursor:
        MOVE.L    JShowCursor,-(SP)
        RTS                                     ; jump through the vector

;---------------------------------------------------------------------------------------------------
; PUSH_JHideCursor                                                                          $00B250
;
; HideCursor comes here. The RTS jumps to JHideCursor, which is
; P_HideCursor.
;
; In:    none
; Out:   none
; Uses:  none
; Doc:   Inside Macintosh Vol I, QuickDraw, HideCursor
; Apple: QuickDraw/Classic/LCursor.m.a
;---------------------------------------------------------------------------------------------------
PUSH_JHideCursor:
        MOVE.L    JHideCursor,-(SP)
        RTS                                     ; jump through the vector

;---------------------------------------------------------------------------------------------------
; PUSH_JSetCrsr                                                                             $00B256
;
; SetCursor comes here, with the cursor block it built still on the
; stack. The RTS jumps to JSetCrsr, which is SetCrsr.
;
; In:    the block SetCursor pushed
; Out:   SetCrsr removes that block
; Uses:  none
; Doc:   Inside Macintosh Vol I, QuickDraw, SetCursor
; Apple: QuickDraw/Classic/LCursor.m.a
;---------------------------------------------------------------------------------------------------
PUSH_JSetCrsr:
        MOVE.L    JSetCrsr,-(SP)
        RTS                                     ; jump through the vector

;---------------------------------------------------------------------------------------------------
; PUSH_JInitCrsr                                                                            $00B25C
;
; InitCursor comes here after installing the arrow. The RTS jumps to
; JInitCrsr, which is InitCrsr.
;
; In:    none
; Out:   none
; Uses:  none
; Doc:   Inside Macintosh Vol I, QuickDraw, InitCursor
; Apple: QuickDraw/Classic/LCursor.m.a
;---------------------------------------------------------------------------------------------------
PUSH_JInitCrsr:
        MOVE.L    JInitCrsr,-(SP)
        RTS                                     ; jump through the vector

;---------------------------------------------------------------------------------------------------
; PUSH_JCrsrObscure                                                                         $00B262
;
; ObscureCursor comes here. The RTS jumps to JCrsrObscure, which is
; P_CrsrObscure.
;
; In:    none
; Out:   none
; Uses:  none
; Doc:   Inside Macintosh Vol I, QuickDraw, ObscureCursor
; Apple: QuickDraw/Classic/LCursor.m.a
;---------------------------------------------------------------------------------------------------
PUSH_JCrsrObscure:
        MOVE.L    JCrsrObscure,-(SP)
        RTS                                     ; jump through the vector

;---------------------------------------------------------------------------------------------------
; PUSH_JShieldCursor                                                                        $00B268
;
; ShieldCursor comes here with the rectangle it pushed. The RTS jumps
; to JShieldCursor, which is P_ShieldCursor.
;
; In:    the rectangle words ShieldCursor pushed
; Out:   P_ShieldCursor removes them
; Uses:  none
; Doc:   Inside Macintosh Vol I, QuickDraw, ShieldCursor
; Apple: QuickDraw/Classic/LCursor.m.a
;---------------------------------------------------------------------------------------------------
PUSH_JShieldCursor:
        MOVE.L    JShieldCursor,-(SP)
        RTS                                     ; jump through the vector

;---------------------------------------------------------------------------------------------------
; PUSH_JScrnAddr                                                                            $00B26E
;
; InitGraf comes here for the screen address. The long at $080C has no
; include name. Boot stores P_ScrnAddress there, and that routine writes
; ScrnBase into the long under the return address.
;
; In:    4(SP).L  space for the address
; Out:   that long is ScrnBase
; Uses:  none
; Doc:   Inside Macintosh Vol I, QuickDraw, InitGraf
; Apple: QuickDraw/Classic/GrafAsm.m.a
;---------------------------------------------------------------------------------------------------
PUSH_JScrnAddr:
        MOVE.L    ($080C).W,-(SP)               ; P_ScrnAddress. No include name
        RTS                                     ; jump through the vector

;---------------------------------------------------------------------------------------------------
; PUSH_JScrnSize                                                                            $00B274
;
; InitGraf comes here for the screen size. The long at $0810 has no
; include name. Boot stores P_ScrnSize there. The pointer nearer the
; return address receives the height, 342. The next receives the width,
; 512. Both pointers are removed.
;
; In:    the two pointers under the return address
; Out:   342 and 512 through those pointers
; Uses:  none
; Doc:   Inside Macintosh Vol I, QuickDraw, InitGraf
; Apple: QuickDraw/Classic/GrafAsm.m.a
;---------------------------------------------------------------------------------------------------
PUSH_JScrnSize:
        MOVE.L    ($0810).W,-(SP)               ; P_ScrnSize. No include name
        RTS                                     ; jump through the vector

;---------------------------------------------------------------------------------------------------
; FMSwapFont                                                                                $00B27A
;
; Trap $A901. The RTS jumps to the address in JSwapFont. InitFonts stores
; SwapFont there. QuickDraw jumps to this label from StdText, so it takes
; the same vector. SwapFont reads the FMInput at 4(SP) and writes the
; FMOutPtr at 8(SP), then removes the FMInput.
;
; In:    4(SP).L  the FMInput
;        8(SP).L  the result
; Out:   the FMOutPtr is stored, and the FMInput is removed
; Uses:  none
; Doc:   Inside Macintosh Vol I, Font Manager, FMSwapFont
; Apple: Toolbox/FontMgr/FontMgr.a
;---------------------------------------------------------------------------------------------------
FMSwapFont:
        MOVE.L    JSwapFont,-(SP)
        RTS                                     ; jump through the vector
