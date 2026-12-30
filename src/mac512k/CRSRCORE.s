; CRSRCORE.s
; Cursor state, shield, and the arrow
; $000D38-$001018
;
; The cursor routines behind the jump vectors at $0800. Boot turns DT_mCRSRCore into those
; eight addresses. JHideCursor is the first. The low-memory cursor is TheCrsr: 32 bytes of
; image, 32 bytes of mask at TheCrsr+mask, and the hotspot point at TheCrsr+hotSpot.
; A point is v then h, so the vertical word is TheCrsr+hotSpot and the horizontal word is
; TheCrsr+hotSpot+h. The screen under the cursor is saved in the 64 bytes at NewCrsrJTbl,
; one long per row. The include's name is a later jump table at the same address.
;
; CrsrState is the hide level. HideCursor decrements it and ShowCursor increments it.
; The cursor is drawn only when the level comes up to 0 and CrsrVis is clear. CrsrBusy
; is set while the image changes, and the VBL task will not touch it then. CrsrObscure
; hides the cursor until the next move. CrsrCouple, when nonzero, makes the cursor follow
; the mouse: the SCC routines copy it into CrsrNew, and the VBL task moves the cursor
; when CrsrNew is set.
;
; The mouse is two quadrature signals. Channel A DCD and VIA port B bit 4 are horizontal.
; Channel B DCD and port B bit 5 are vertical. The SCC handlers change MTemp. The VBL task
; turns the difference from RawMouse into a pinned Mouse. The screen is 512 by 342, a row
; of 64 bytes. The hotspot can put the 16-by-16 image on a byte that is not a word
; boundary, so the draw uses a 32-bit mask.
;
; Doc:   Inside Macintosh Vol I, QuickDraw, the cursor
; Apple: QuickDraw/Classic/CrsrCore.a. The later file is the same job on a different
;        screen, and the mouse handlers have moved out of it

;---------------------------------------------------------------------------------------------------
; DT_mCRSRCore                                                                              $000D38
;
; Eight words. JmpTblInit adds each one to the address of this table and stores the eight
; addresses from $0800, JHideCursor, through $081C:
;
;     $001E  P_HideCursor       $006E  P_ShowCursor
;     $013C  P_ShieldCursor     $01B2  P_ScrnAddress
;     $01BA  P_ScrnSize         $0060  InitCrsr
;     $017E  SetCrsr            $0010  P_CrsrObscure
;---------------------------------------------------------------------------------------------------
DT_mCRSRCore:
        DC.W      $001E,$006E,$013C,$01B2,$01BA,$0060,$017E,$0010

;---------------------------------------------------------------------------------------------------
; P_CrsrObscure                                                                             $000D48
;
; ObscureCursor. Sets bit 0 of CrsrObscure and, the first time, falls into HideCursor.
; A later call only clears CrsrBusy. The next CrsrVBLTask clears the flag and draws again.
;
; In:    none
; Out:   none
; Uses:  none, and what P_HideCursor uses when it falls through
;---------------------------------------------------------------------------------------------------
P_CrsrObscure:
        MOVE.B    #1,CrsrBusy
        BSET.B    #0,CrsrObscure
        BNE.S     CRSR_CLEAR_BUSY

;---------------------------------------------------------------------------------------------------
; P_HideCursor                                                                              $000D56
;
; HideCursor. If the cursor is on the screen, puts the saved longs back and clears
; CrsrRect and CrsrVis. Always decrements CrsrState.
;
; In:    none
; Out:   CrsrState  one less. CrsrVis clear if the cursor was erased
; Uses:  none
;---------------------------------------------------------------------------------------------------
P_HideCursor:
        MOVE.B    #1,CrsrBusy
        TST.B     CrsrVis
        BEQ.S     HIDE_DEC_STATE
        MOVEM.L   D0-D1/A0-A1,-(SP)
        LEA       CrsrRect,A1
        MOVE.W    (A1),D1                       ; top
        CLR.L     (A1)+                         ; top and left
        SUB.W     (A1),D1                       ; top - bottom
        CLR.L     (A1)                          ; bottom and right
        NEG.W     D1                            ; the height
        MOVEA.L   CrsrAddr,A1
        LEA       NewCrsrJTbl,A0                ; one saved long per row
        MOVEQ     #64,D0                        ; bytes in a screen row
HIDE_RESTORE_ROW:
        MOVE.L    (A0)+,(A1)
        ADDA.W    D0,A1
        SUBQ.W    #1,D1
        BNE.S     HIDE_RESTORE_ROW
        CLR.B     CrsrVis
        MOVEM.L   (SP)+,D0-D1/A0-A1
HIDE_DEC_STATE:
        SUBQ.W    #1,CrsrState
CRSR_CLEAR_BUSY:
        CLR.B     CrsrBusy
        RTS

;---------------------------------------------------------------------------------------------------
; InitCrsr                                                                                  $000D98
;
; Clears the obscure flag and the hide level, then falls into ShowCursor and draws.
;
; In:    none
; Out:   as P_ShowCursor
; Uses:  as P_ShowCursor
;---------------------------------------------------------------------------------------------------
InitCrsr:
        MOVE.B    #1,CrsrBusy
        CLR.B     CrsrObscure
        CLR.W     CrsrState

;---------------------------------------------------------------------------------------------------
; P_ShowCursor                                                                              $000DA6
;
; ShowCursor. Increments CrsrState. A negative result stays hidden. Otherwise the level is
; forced to 0. If CrsrVis is already set, nothing is drawn. The draw aligns the 16-bit
; image and mask to the horizontal bit of Mouse, clips them to the 512-by-342 screen, and
; writes CrsrRect. The right edge of that rectangle is 32 pixels past the left, because
; the shifted cursor occupies two words. Each row saves the screen long, clears the bits
; the mask owns, and exclusive-ors the image. DBF counts through zero, so it draws one
; more row than the value in D4.
;
; In:    none
; Out:   CrsrState  0 if the cursor is shown, or still negative
;        CrsrVis, CrsrAddr, CrsrRect, and the saved screen, when a draw happens
; Uses:  none
;---------------------------------------------------------------------------------------------------
P_ShowCursor:
        MOVE.B    #1,CrsrBusy
        ADDQ.W    #1,CrsrState
        BLT.S     CRSR_CLEAR_BUSY               ; still hidden
        CLR.W     CrsrState
        TST.B     CrsrVis
        BNE.S     CRSR_CLEAR_BUSY
        MOVEM.L   D0-D5/A0-A3,-(SP)
        MOVEQ     #16,D5
        LEA       NewCrsrJTbl,A0
        LEA       TheCrsr,A2                    ; image, 16 words
        LEA       TheCrsr+mask,A3
        MOVE.W    Mouse+h,D0
        SUB.W     TheCrsr+hotSpot+h,D0          ; left edge of the image
        MOVEQ     #15,D2
        AND.W     D0,D2                         ; bit within the word
        NEG.W     D2
        ADD.W     D5,D2                         ; rotate that brings the image onto that bit
        MOVEQ     #0,D3
        SUBQ.W    #1,D3
        LSL.L     D2,D3                         ; D3 keeps the pixels that are on the screen
        ANDI.W    #$FFF0,D0                     ; left edge of the long that gets the cursor
        BGE.S     SHOW_CLIP_RIGHT
        MOVEQ     #0,D0
        SWAP      D3
        SUB.W     D3,D3                         ; drop the half that is off the left
        ADD.W     D5,D2
SHOW_CLIP_RIGHT:
        CMPI.W    #$01E0,D0                     ; 480 = 512 - 32
        BLE.S     SHOW_CLIP_VERT
        MOVE.W    #$01E0,D0
        SUB.W     D3,D3                         ; drop the half that is off the right
        SWAP      D3
        ADD.W     D5,D2
SHOW_CLIP_VERT:
        MOVE.W    D5,D4                         ; 16 rows, before clipping
        MOVE.W    Mouse,D1                      ; vertical word of Mouse
        SUB.W     TheCrsr+hotSpot,D1
        BGE.S     SHOW_CLIP_BOTTOM
        ADD.W     D1,D4                         ; fewer rows; D1 is negative
        ADD.W     D1,D1                         ; words to skip in the image
        SUBA.W    D1,A2
        SUBA.W    D1,A3
        MOVEQ     #0,D1
SHOW_CLIP_BOTTOM:
        CMPI.W    #$0146,D1                     ; 326 = 342 - 16
        BLE.S     SHOW_SET_RECT
        MOVE.W    #$0156,D4                     ; 342 - top
        SUB.W     D1,D4
SHOW_SET_RECT:
        LEA       CrsrRect,A1
        MOVE.W    D1,(A1)+                      ; top, left
        MOVE.W    D0,(A1)+
        MOVE.W    D1,(A1)
        ADD.W     D4,(A1)+                      ; bottom = top + the row count
        MOVE.W    D0,(A1)
        ADDI.W    #$0020,(A1)                   ; right = left + 32
        MOVEA.L   ScrnBase,A1
        LSR.W     #3,D0                         ; pixels to bytes
        ADDA.W    D0,A1
        MOVEQ     #64,D5
        MULU.W    D5,D1
        ADDA.L    D1,A1
        MOVE.L    A1,CrsrAddr
        BRA.S     SHOW_DRAW_TEST
SHOW_DRAW_ROW:
        MOVE.W    (A2)+,D0
        ROL.L     D2,D0
        AND.L     D3,D0
        MOVE.W    (A3)+,D1
        ROL.L     D2,D1
        AND.L     D3,D1
        NOT.L     D1                            ; 0 where the cursor replaces the screen
        MOVE.L    (A1),(A0)+                    ; save the long under this row
        AND.L     D1,(A1)
        EOR.L     D0,(A1)
        ADDA.W    D5,A1
SHOW_DRAW_TEST:
        DBF       D4,SHOW_DRAW_ROW
        MOVE.B    #1,CrsrVis
        MOVEM.L   (SP)+,D0-D5/A0-A3
        CLR.B     CrsrBusy
        RTS

;---------------------------------------------------------------------------------------------------
; P_ShieldCursor                                                                            $000E74
;
; ShieldCursor, after the glue has subtracted the offset point. The four words under the
; return address are the shield's bottom, right, top and left, in that order. The cursor
; is hidden when those edges meet CrsrRect, and also when CrsrRect.left is at least 496,
; past the right of the 512-wide screen. A shield that misses still decrements CrsrState,
; so the matching ShowCursor balances it. Either way the eight bytes of the rectangle are
; removed.
;
; In:    4(SP)   shield bottom, right, top, left, four words
; Out:   CrsrState decremented, or the cursor hidden when the rectangle hits it
; Uses:  none
; Doc:   Inside Macintosh Vol I, QuickDraw, ShieldCursor
;---------------------------------------------------------------------------------------------------
P_ShieldCursor:
        MOVEM.L   D0/A0,-(SP)
        LEA       CrsrRect,A0
        MOVE.W    $C(SP),D0                     ; shield bottom
        CMP.W     (A0)+,D0
        BLT.S     SHIELD_NO_OVERLAP             ; bottom is above the cursor
        CMPI.W    #$01F0,(A0)                   ; cursor left >= 496
        BGE.S     SHIELD_DO_HIDE
        MOVE.W    $E(SP),D0                     ; shield right
        CMP.W     (A0)+,D0
        BLE.S     SHIELD_NO_OVERLAP             ; right does not pass the cursor's left
        MOVE.W    $10(SP),D0                    ; shield top
        CMP.W     (A0)+,D0
        BGE.S     SHIELD_NO_OVERLAP             ; top is below the cursor
        MOVE.W    $12(SP),D0                    ; shield left
        CMP.W     (A0),D0
        BGE.S     SHIELD_NO_OVERLAP             ; left does not pass the cursor's right
SHIELD_DO_HIDE:
        BSR.W     P_HideCursor
        BRA.S     SHIELD_RETURN
SHIELD_NO_OVERLAP:
        SUBQ.W    #1,CrsrState
SHIELD_RETURN:
        MOVEM.L   (SP)+,D0/A0
        MOVE.L    (SP)+,(SP)
        MOVE.L    (SP)+,(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; SetCrsr                                                                                   $000EB6
;
; Copies 16 longs, the image and the mask, from the pointer at 8(SP) into TheCrsr, and
; stores the hotspot long at $E(SP). The other six bytes of the 14-byte argument are not
; read. The cursor is erased and drawn again only when a long differs.
;
; In:    8(SP)   the cursor record, image then mask
;        $E(SP)  the hotspot point
; Out:   TheCrsr updated. The 14 argument bytes are removed
; Uses:  none
;---------------------------------------------------------------------------------------------------
SetCrsr:
        MOVEA.L   8(SP),A0
        LEA       TheCrsr,A1
        MOVEQ     #15,D2
        MOVEQ     #0,D1
SETCRSR_CMP_LOOP:
        MOVE.L    (A0)+,D0
        CMP.L     (A1),D0
        BEQ.S     SETCRSR_STORE
        ADDQ.W    #1,D1
SETCRSR_STORE:
        MOVE.L    D0,(A1)+
        DBF       D2,SETCRSR_CMP_LOOP
        MOVE.L    $E(SP),TheCrsr+hotSpot
        TST.W     D1
        BEQ.S     SETCRSR_RETURN
        BSR.W     P_HideCursor
        BSR.W     P_ShowCursor
SETCRSR_RETURN:
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000E,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; P_ScrnAddress                                                                             $000EEA
;
; Returns ScrnBase in the long at 4(SP), the slot the caller left for the result.
;
; In:    4(SP)  the result long
; Out:   that long = ScrnBase
; Uses:  none
;---------------------------------------------------------------------------------------------------
P_ScrnAddress:
        MOVE.L    ScrnBase,4(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; P_ScrnSize                                                                                $000EF2
;
; Writes the screen size through two pointers. The pointer closer to the return address
; receives the height, 342. The next receives the width, 512.
;
; In:    the two pointers under the return address
; Out:   342 and 512 through those pointers
; Uses:  none
;---------------------------------------------------------------------------------------------------
P_ScrnSize:
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0
        MOVE.W    #$0156,(A0)                   ; 342
        MOVEA.L   (SP)+,A0
        MOVE.W    #$0200,(A0)                   ; 512
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; SCCInt_AChng_MouseH                                                                       $000F02
;
; Horizontal mouse step, from a DCD change on SCC channel A. RR0 bit 3 is shifted onto
; VIA port B bit 4 and the two are exclusive-ored. Bit 4 set steps MTemp+h to the right,
; and clear steps to the left. CrsrNew becomes CrsrCouple, so an uncoupled cursor does
; not ask the VBL task to move.
;
; In:    D0.B  the new RR0, from ExtAInt
; Out:   MTemp+h, CrsrNew
; Uses:  D0, D1
;---------------------------------------------------------------------------------------------------
SCCInt_AChng_MouseH:
        MOVE.B    ($00EFE1FE).L,D1              ; VIA port B. Bit 4 is the other X phase
        ADD.W     D0,D0                         ; RR0 bit 3, DCD, moves to bit 4
        EOR.W     D0,D1
        BTST.B    #4,D1
        BEQ.S     MOUSE_MOVE_LEFT
        ADDQ.W    #1,MTemp+h
        MOVE.B    CrsrCouple,CrsrNew
        RTS
MOUSE_MOVE_LEFT:
        SUBQ.W    #1,MTemp+h
        MOVE.B    CrsrCouple,CrsrNew
        RTS

;---------------------------------------------------------------------------------------------------
; SCCInt_BChng_MouseV                                                                       $000F2A
;
; Vertical mouse step, from a DCD change on SCC channel B. DCD is shifted onto port B
; bit 5. The exclusive-or set steps MTemp up, a smaller v. Clear steps down.
;
; In:    D0.B  the new RR0, from ExtBInt
; Out:   MTemp, CrsrNew
; Uses:  D0, D1
;---------------------------------------------------------------------------------------------------
SCCInt_BChng_MouseV:
        MOVE.B    ($00EFE1FE).L,D1              ; VIA port B. Bit 5 is the other Y phase
        ADD.W     D0,D0
        ADD.W     D0,D0                         ; DCD from bit 3 to bit 5
        EOR.W     D0,D1
        BTST.B    #5,D1
        BEQ.S     MOUSE_MOVE_DOWN
        SUBQ.W    #1,MTemp
        MOVE.B    CrsrCouple,CrsrNew
        RTS
MOUSE_MOVE_DOWN:
        ADDQ.W    #1,MTemp
        MOVE.B    CrsrCouple,CrsrNew
CRSVBL_RETURN:
        RTS

;---------------------------------------------------------------------------------------------------
; CrsrVBLTask                                                                               $000F54
;
; The routine boot stores in JCrsrTask. Returns at once when CrsrNew is clear or CrsrBusy
; is set. If CrsrCouple is clear, it redraws where the cursor already is and does not
; apply the mouse delta.
;
; When the cursor is coupled, the delta is MTemp minus RawMouse. If the scaling flag at
; $08D3 is nonzero and the sum of the absolute deltas is at least CrsrThresh, both deltas
; are doubled. Boot stores $FF at $08D3 when bit 3 of PCDeskPat is set, and 0 otherwise.
; RawMouse is pinned to CrsrPin, and MTemp is set to that pinned point. Mouse is RawMouse
; after MouseMask, plus MouseOffset when that long is not zero, pinned again. The old
; cursor is erased unless it was obscured, the flags are cleared, and the cursor is drawn.
;
; In:    none
; Out:   RawMouse, MTemp, Mouse, and the cursor on the screen
; Uses:  D0-D2, A0
;---------------------------------------------------------------------------------------------------
CrsrVBLTask:
        TST.B     CrsrNew
        BEQ.S     CRSVBL_RETURN
        TST.B     CrsrBusy
        BNE.S     CRSVBL_RETURN
        TST.B     CrsrCouple
        BEQ.S     CRSVBL_REDRAW
        MOVE.W    MTemp,D0                      ; new v minus raw v
        SUB.W     RawMouse,D0
        MOVE.W    D0,D2
        BGE.S     CRSVBL_HORIZ_DELTA
        NEG.W     D2
CRSVBL_HORIZ_DELTA:
        MOVE.W    MTemp+h,D1
        SUB.W     RawMouse+h,D1
        BGE.S     CRSVBL_ADD_HDELTA
        SUB.W     D1,D2                         ; D2 = |dv| + |dh|
        BRA.S     CRSVBL_ACCEL
CRSVBL_ADD_HDELTA:
        ADD.W     D1,D2
CRSVBL_ACCEL:
        TST.B     ($08D3).W                     ; nonzero: scale a large movement
        BEQ.S     CRSVBL_APPLY_DELTA
        CMP.W     CrsrThresh,D2
        BLT.S     CRSVBL_APPLY_DELTA
        ADD.W     D1,D1
        ADD.W     D0,D0
CRSVBL_APPLY_DELTA:
        ADD.W     D1,RawMouse+h
        ADD.W     D0,RawMouse
        LEA       CrsrPin,A0
        MOVE.L    RawMouse,D0
        BSR.S     PIN_POINT_TO_RECT
        MOVE.L    D0,RawMouse
        MOVE.L    D0,MTemp
        AND.L     MouseMask,D0
        MOVE.L    MouseOffset,D1
        BEQ.S     CRSVBL_UPDATE_POS
        ADD.L     D1,D0
        BSR.S     PIN_POINT_TO_RECT
CRSVBL_UPDATE_POS:
        MOVE.L    D0,Mouse
CRSVBL_REDRAW:
        TST.B     CrsrObscure
        BNE.S     CRSVBL_CLEAR_FLAGS
        BSR.W     P_HideCursor
CRSVBL_CLEAR_FLAGS:
        CLR.B     CrsrNew
        CLR.B     CrsrObscure
        BSR.W     P_ShowCursor
        RTS

;---------------------------------------------------------------------------------------------------
; PIN_POINT_TO_RECT                                                                         $000FD8
;
; Keeps the point in D0 inside the rectangle at A0. The low word is h and the high word
; is v. The right and bottom edges are exclusive: a coordinate past the edge becomes one
; less than the edge. The top and left edges are inclusive.
;
; In:    D0.L  the point, v in the high word
;        A0    the rectangle: top, left, bottom, right
; Out:   D0.L  the pinned point
; Uses:  D0
;---------------------------------------------------------------------------------------------------
PIN_POINT_TO_RECT:
        CMP.W     left(A0),D0
        BGE.S     PIN_CHECK_RIGHT
        MOVE.W    left(A0),D0
PIN_CHECK_RIGHT:
        CMP.W     right(A0),D0
        BLE.S     PIN_CHECK_TOP
        MOVE.W    right(A0),D0
        SUBQ.W    #1,D0
PIN_CHECK_TOP:
        SWAP      D0
        CMP.W     (A0),D0                       ; top
        BGE.S     PIN_CHECK_BOTTOM
        MOVE.W    (A0),D0
PIN_CHECK_BOTTOM:
        CMP.W     bottom(A0),D0
        BLE.S     PIN_DONE
        MOVE.W    bottom(A0),D0
        SUBQ.W    #1,D0
PIN_DONE:
        SWAP      D0
        RTS

;---------------------------------------------------------------------------------------------------
; PinRect                                                                                   $001006
;
; The trap _PinRect. Pins the point at 4(SP) to the rectangle pointer at 8(SP) and leaves
; the point on the stack.
;
; In:    4(SP)  the point
;        8(SP)  pointer to the rectangle
; Out:   the pinned point where the arguments were
; Uses:  D0, A0
; Doc:   Inside Macintosh Vol I, QuickDraw, PinRect
;---------------------------------------------------------------------------------------------------
PinRect:
        MOVE.L    4(SP),D0
        MOVEA.L   8(SP),A0
        BSR.S     PIN_POINT_TO_RECT
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        MOVE.L    D0,(SP)
        JMP       (A0)
