; RGB2PAT.s
; Makes a gray pattern from an RGB color. RGB2PIXEL tells if a color is black or white
; $0263A0-$0263FA
;
; The start of GetUByte.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; RGB2PAT                                                                                   $0263A0
;
; Makes a gray pattern from an RGB color. The brightness is 0.30 * red + 0.59 * green + 0.11 * blue.
; Its 3 high bits select 1 of 8 patterns.
;
; In:    A1.L  address of the RGB color, 3 words
; Out:   D0.L  4 bytes of the pattern. The other 4 bytes are the same
;        A1.L  after the color
; Uses:  D0, D1, A1
; Map:   RGB2PAT
; Apple: QuickDraw/Classic/Pictures.m.a:2452-2484
;---------------------------------------------------------------------------------------------------
RGB2PAT:
        MOVE.W    (A1)+,D1                      ; red
        MULU.W    #$4CCC,D1                     ; 0.30
        MOVE.W    (A1)+,D0                      ; green
        MULU.W    #-$68F6,D0                    ; 0.59
        ADD.L     D0,D1
        MOVE.W    (A1)+,D0                      ; blue
        MULU.W    #$1C28,D0                     ; 0.11
        ADD.L     D0,D1
        CLR.W     D1                            ; the high word has the brightness
        ROL.L     #3,D1                         ; its 3 high bits go to the low word
        LSL.W     #2,D1                         ; 4 bytes for each pattern
        MOVE.L    RGB2PAT.PatTBL(PC,D1.W),D0
        RTS
RGB2PAT.PatTBL:
        DC.L   $FFFFFFFF                        ; black
        DC.L      $DDFF77FF                     ; 7/8 of the pixels are black
        DC.L      $FF55FF55                     ; 3/4
        DC.L      $EE55BB55                     ; 5/8
        DC.L      $AA55AA55                     ; 1/2
        DC.L      $88552255                     ; 3/8
        DC.L      $88002200                     ; 1/8
        DC.L      $00000000                     ; white

;---------------------------------------------------------------------------------------------------
; RGB2PIXEL                                                                                 $0263E2
;
; Tells if an RGB color is black or white in a bitmap. The brightness is the average of the 3 parts.
;
; In:    A0.L  address of the RGB color, 3 words
; Out:   D0.B  1 = black: the average is less than $8000. 0 = white
;        A0.L  after the color
; Uses:  D0, D1, A0
; Map:   RGB2PIXEL
; Apple: QuickDraw/Classic/Pictures.m.a:2492-2502
;---------------------------------------------------------------------------------------------------
RGB2PIXEL:
        MOVEQ     #0,D1
        MOVE.W    (A0)+,D1                      ; red
        MOVEQ     #0,D0
        MOVE.W    (A0)+,D0                      ; green
        ADD.L     D0,D1
        MOVE.W    (A0)+,D0                      ; blue
        ADD.L     D0,D1
        DIVU.W    #3,D1                         ; the average. N is its bit 15
        SGE       D0
        NEG.B     D0                            ; $FF gives 1
        RTS
