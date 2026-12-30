; RGB2OLD.s
; Changes an RGB color to the nearest of the 8 colors of the old QuickDraw
; $026376-$0263A0
;
; The start of GetUByte.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; RGB2OLD                                                                                   $026376
;
; Changes an RGB color to the nearest of the 8 colors of the old QuickDraw.
;
; In:    A1.L  address of the RGB color, 3 words
; Out:   D0.L  the color, for example redColor
;        A1.L  after the color
; Uses:  D0, D1, A1
; Map:   RGB2OLD
; Apple: QuickDraw/Classic/Pictures.m.a:2420-2449
;---------------------------------------------------------------------------------------------------
RGB2OLD:
        ; Use only the highest bit of each part: below $8000 = off, from $8000 = on. Each shift puts
        ; this bit into the high word of D1. After 3 shifts, the high word is 4 * red + 2 * green +
        ; blue.
        MOVEQ     #0,D1
        MOVE.W    (A1)+,D1                      ; red
        LSL.L     #1,D1
        MOVE.W    (A1)+,D1                      ; green
        LSL.L     #1,D1
        MOVE.W    (A1)+,D1                      ; blue
        LSL.L     #1,D1
        SWAP      D1                            ; D1 = the number of the color
        LSL.W     #1,D1                         ; 2 bytes for each color
        MOVEQ     #0,D0
        MOVE.W    RGB2OLD.MapTBL(PC,D1.W),D0
        RTS
RGB2OLD.MapTBL:
        DC.W     blackColor                     ; red, green and blue off
        DC.W      blueColor                     ; blue
        DC.W      greenColor                    ; green
        DC.W      cyanColor                     ; green and blue
        DC.W      redColor                      ; red
        DC.W      magentaColor                  ; red and blue
        DC.W      yellowColor                   ; red and green
        DC.W      whiteColor                    ; all on
