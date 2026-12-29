; GetMaskTab.s
; The masks for the left and the right edge of a row
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GetMaskTab
;
; Gives the address of the mask tables. Thus a program can use them in the ROM.
;
; In:    none
; Out:   A0.L  the address of MASKTAB
; Uses:  A0
; Apple: QuickDraw/Classic/Util.m.a:283-293
;
;---------------------------------------------------------------------------------------------------
GetMaskTab:
        LEA       MASKTAB(PC),A0
        RTS

;---------------------------------------------------------------------------------------------------
; LeftMask
;
; Gives the mask for the left edge of a row: the pixel at the coordinate and all pixels to its right
; in the same word.
;
; In:    D0.W  the horizontal coordinate
; Out:   D0.W  the mask
; Uses:  D0
; Apple: QuickDraw/Classic/Util.m.a:295-299
;---------------------------------------------------------------------------------------------------
LeftMask:
        ANDI.W    #$F,D0                        ; the position in the word
        ADD.W     D0,D0                         ; 2 bytes for each mask
        MOVE.W    LeftMaskTab(PC,D0.W),D0
        RTS

;---------------------------------------------------------------------------------------------------
; RightMask
;
; Gives the mask for the right edge of a row: all pixels of the word to the left of the coordinate.
; The pixel at the coordinate is not in the mask, because a right edge is not part of a rectangle.
;
; In:    D0.W  the horizontal coordinate
; Out:   D0.W  the mask, 0 if the coordinate is the first pixel of a word
; Uses:  D0
; Apple: QuickDraw/Classic/Util.m.a:302-305
;
;---------------------------------------------------------------------------------------------------
RightMask:
        ANDI.W    #$F,D0
        ADD.W     D0,D0
        MOVE.W    MASKTAB(PC,D0.W),D0
        RTS

;---------------------------------------------------------------------------------------------------
; BitMask
;
; Gives the mask for one pixel. No code in this ROM calls it.
;
; In:    D0.W  the horizontal coordinate
; Out:   D0.W  the mask
; Uses:  D0
; Apple: QuickDraw/Classic/Util.m.a:307-310
;---------------------------------------------------------------------------------------------------
BitMask:
        ANDI.W    #$F,D0
        ADD.W     D0,D0
        MOVE.W    BitMask.bitMasks(PC,D0.W),D0
        RTS
MASKTAB:
        ; The mask tables. Each has one word for each of the 16 pixels of a word. DrawSlab of the SE
        ; and the Portable finds the left masks at $20 from MASKTAB. DrawSlab of the Mac II does not
        ; use the tables: it makes its masks with shifts.
        ; right masks: the first 0 to 15 pixels
        DC.W      $0000,$8000,$C000,$E000,$F000,$F800,$FC00,$FE00
        DC.W      $FF00,$FF80,$FFC0,$FFE0,$FFF0,$FFF8,$FFFC,$FFFE
LeftMaskTab:
        ; left masks: all pixels from 0 to 15 on
        DC.W      $FFFF,$7FFF,$3FFF,$1FFF,$0FFF,$07FF,$03FF,$01FF
        DC.W      $00FF,$007F,$003F,$001F,$000F,$0007,$0003,$0001
BitMask.bitMasks:
        ; one pixel, from 0 to 15
        DC.W      $8000,$4000,$2000,$1000,$0800,$0400,$0200,$0100
        DC.W      $0080,$0040,$0020,$0010,$0008,$0004,$0002,$0001
