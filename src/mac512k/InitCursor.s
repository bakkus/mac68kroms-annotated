; InitCursor.s
; InitCursor, SetCursor, HideCursor, ShowCursor, ObscureCursor
; $00533A-$0053B4
;
; The QuickDraw cursor traps. Each one reaches the cursor core through the glue in
; QuickGlue.s. The glue pushes one address from the jump table at $0800 and returns
; into that routine. InitCrsr, SetCrsr, P_HideCursor, P_ShowCursor, P_ShieldCursor
; and P_CrsrObscure are in CRSRCORE.s.
;
; The arrow is the cursor at arrow in the QuickDraw globals: 32 bytes of image, the
; mask at mask, and the hotspot point at hotSpot. A point is v then h, so the
; horizontal word is hotSpot+h. (A5) holds the address of thePort. The other globals
; are below that address. InitGraf builds the arrow, the patterns and the rest.
;
; Doc:   Inside Macintosh Vol I, QuickDraw, the cursor
; Apple: QuickDraw/Classic/LCursor.m.a

;---------------------------------------------------------------------------------------------------
; InitCursor                                                                                $00533A
;
; Shows the arrow and clears the hide level. SetCursor installs the arrow, then
; InitCrsr clears CrsrObscure and CrsrState and falls into ShowCursor.
;
; In:    (A5)   the address of thePort
; Out:   the arrow cursor, shown
; Uses:  D0-D2, A0, A1. SetCrsr leaves those registers changed
; Doc:   Inside Macintosh Vol I, QuickDraw, InitCursor
; Apple: QuickDraw/Classic/LCursor.m.a
;---------------------------------------------------------------------------------------------------
InitCursor:
        MOVEA.L   (A5),A0                       ; QuickDraw globals
        PEA       arrow(A0)
        JSR       SetCursor(PC)
        JMP       PUSH_JInitCrsr(PC)

;---------------------------------------------------------------------------------------------------
; SetCursor                                                                                 $005348
;
; Installs the cursor whose pointer is on the stack. The record is 32 bytes of image,
; 32 bytes of mask, and the hotspot point. This routine pushes the 14 bytes SetCrsr
; removes: the hotspot h, the hotspot v, the height 16, the image address, and the
; mask address. SetCrsr copies 16 longs from the image address, which covers the image
; and the mask that follows it, and takes the hotspot from the long at the two words.
; The height and the separate mask pointer are in the block it discards.
;
; In:    4(SP)  the cursor
; Out:   TheCrsr updated. The cursor pointer is removed
; Uses:  D0-D2, A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, SetCursor
; Apple: QuickDraw/Classic/LCursor.m.a
;---------------------------------------------------------------------------------------------------
SetCursor:
        MOVEA.L   4(SP),A0
        MOVE.W    hotSpot+h(A0),-(SP)           ; h, then v: the hotspot point
        MOVE.W    hotSpot(A0),-(SP)
        MOVE.W    #$0010,-(SP)                  ; height. SetCrsr does not read it
        PEA       (A0)                          ; image. The mask follows it
        PEA       mask(A0)
        JSR       PUSH_JSetCrsr(PC)
        MOVE.L    (SP)+,(SP)                    ; drop the cursor pointer
        RTS

;---------------------------------------------------------------------------------------------------
; HideCursor                                                                                $005366
;
; Hides the cursor and decrements the hide level. P_HideCursor saves its registers.
;
; In:    none
; Out:   none
; Uses:  none
; Doc:   Inside Macintosh Vol I, QuickDraw, HideCursor
; Apple: QuickDraw/Classic/LCursor.m.a
;---------------------------------------------------------------------------------------------------
HideCursor:
        JMP       PUSH_JHideCursor(PC)

;---------------------------------------------------------------------------------------------------
; ShowCursor                                                                                $00536A
;
; Increments the hide level and draws the cursor when the level comes up to 0.
; P_ShowCursor saves its registers.
;
; In:    none
; Out:   none
; Uses:  none
; Doc:   Inside Macintosh Vol I, QuickDraw, ShowCursor
; Apple: QuickDraw/Classic/LCursor.m.a
;---------------------------------------------------------------------------------------------------
ShowCursor:
        JMP       PUSH_JShowCursor(PC)

;---------------------------------------------------------------------------------------------------
; ShieldCursor                                                                              $00536E
;
; Hides the cursor while a rectangle is being drawn, then the matching ShowCursor
; shows it again. shieldRect is a pointer. offsetPt is a point, v then h, and is
; subtracted from the rectangle so both are in global coordinates. The four words
; pushed for P_ShieldCursor are left, top, right and bottom, so the word nearest
; the return address is the bottom.
;
; In:    8(A6)   offsetPt, v then h
;        $C(A6)  shieldRect
; Out:   none. The arguments are removed
; Uses:  none
; Doc:   Inside Macintosh Vol I, QuickDraw, ShieldCursor
; Apple: QuickDraw/Classic/LCursor.m.a
;---------------------------------------------------------------------------------------------------
ShieldCursor:
        LINK.W    A6,#0
        MOVEM.L   D0-D2/A0-A1,-(SP)
        MOVEA.L   $C(A6),A0
        MOVE.W    left(A0),D0
        SUB.W     8+h(A6),D0
        MOVE.W    D0,-(SP)
        MOVE.W    (A0),D0                       ; top
        SUB.W     8+v(A6),D0
        MOVE.W    D0,-(SP)
        MOVE.W    right(A0),D0
        SUB.W     8+h(A6),D0
        MOVE.W    D0,-(SP)
        MOVE.W    bottom(A0),D0
        SUB.W     8+v(A6),D0
        MOVE.W    D0,-(SP)                      ; bottom is nearest the return
        JSR       PUSH_JShieldCursor(PC)
        MOVEM.L   (SP)+,D0-D2/A0-A1
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP                         ; offsetPt and shieldRect
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; ObscureCursor                                                                             $0053B0
;
; Hides the cursor until the next time it moves. P_CrsrObscure saves its registers.
;
; In:    none
; Out:   none
; Uses:  none
; Doc:   Inside Macintosh Vol I, QuickDraw, ObscureCursor
; Apple: QuickDraw/Classic/LCursor.m.a
;---------------------------------------------------------------------------------------------------
ObscureCursor:
        JMP       PUSH_JCrsrObscure(PC)
