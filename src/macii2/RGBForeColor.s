; RGBForeColor.s
; Sets the foreground color of the current port. RGBBACKCOLOR sets the background color
; $0257BC-$025832
;
; The start of UPDATEPIXMAP.s also tells about this file.
;
; FAULTS. RGB2OLD has a fault.

;---------------------------------------------------------------------------------------------------
; RGBForeColor                                                                              $0257BC
;
; Sets the foreground color of the current port.
;
; PROCEDURE RGBForeColor(color: RGBColor)
;
; A CGrafPort keeps the color itself and the pixel value for TheGDevice. A GrafPort can keep only
; one of the 8 colors of the first QuickDraw, and gets the one that RGB2OLD selects.
;
; RGBBACKCOLOR comes in at SetPortColor with the 2 fields for the background.
;
; In:    4(SP).L  address of the RGBColor
;        (A5).L   address of the QuickDraw globals
; Out:   fgColor of the port, and rgbFgColor of a CGrafPort
;        QDErr of COLOR2INDEX, only for a CGrafPort
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/ColorMgr.a:1503-1551. Later: it tells the Palette Manager
;---------------------------------------------------------------------------------------------------
RGBForeColor:
        MOVEQ     #fgColor,D0
        MOVEQ     #rgbFgColor,D1
SetPortColor:
        ; In Apple's source this is SHARE (ColorMgr.a:1509).
        MOVEA.L   4(SP),A1                      ; the color
        MOVEA.L   (A5),A0                       ; QuickDraw globals
        MOVEA.L   (A0),A0                       ; thePort
        PEA       0(A0,D0.W)                    ; the address of the pixel value, for the end
        TST.W     portBits+rowBytes(A0)
        BMI.S     RGBForeColor.colorPort        ; a CGrafPort
        JSR       RGB2OLD(PC)
        BRA.S     RGBForeColor.store            ; D0 = the color for a GrafPort
RGBForeColor.colorPort:
        MOVE.L    (A1),0(A0,D1.W)               ; red and green
        MOVE.W    blue(A1),blue(A0,D1.W)
        ; COLOR2INDEX gets a copy of the color on the stack.
        MOVE.L    green(A1),-(SP)               ; green and blue
        MOVE.W    red(A1),-(SP)
        SUBQ.W    #4,SP                         ; space for the result
        PEA       4(SP)
        JSR       ([$16CC.W,ZA0,ZA0.W])         ; _Color2Index
        MOVE.L    (SP)+,D0                      ; the pixel value
        ADDQ.W    #6,SP                         ; remove the copy
RGBForeColor.store:
        MOVEA.L   (SP)+,A0
        MOVE.L    D0,(A0)
        RTD       #4

;---------------------------------------------------------------------------------------------------
; RGB2OLD                                                                                   $025800
;
; Changes a color to the nearest of the 8 colors of the first QuickDraw.
;
; There is a fault with greenColor. Its green part in the ROM is only $64AF (_clut_127_DefQDColors),
; and this routine reads a part below $8000 as off. Thus a GrafPort with greenColor gets blackColor,
; if a routine reads its color with GetForeColor and puts it back with RGBForeColor.
;
; In:    A1.L  address of the RGBColor
; Out:   D0.L  the color for a GrafPort: blackColor, whiteColor, redColor and so on
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/ColorMgr.a:1555-1586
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
        LEA       RGB2OLD.oldColors(PC),A0
        MOVEQ     #0,D0
        MOVE.W    0(A0,D1.W*2),D0               ; D0 = the color for a GrafPort
        RTS
        ; The colors of the first QuickDraw. The index is 4 * red + 2 * green + blue.
RGB2OLD.oldColors:
        DC.W      blackColor                    ; 0: no part is on
        DC.W      blueColor                     ; 1: blue
        DC.W      greenColor                    ; 2: green
        DC.W      cyanColor                     ; 3: green and blue
        DC.W      redColor                      ; 4: red
        DC.W      magentaColor                  ; 5: red and blue
        DC.W      yellowColor                   ; 6: red and green
        DC.W      whiteColor                    ; 7: all 3 parts are on

;---------------------------------------------------------------------------------------------------
; RGBBACKCOLOR                                                                              $02582C
;
; Sets the background color of the current port, as RGBForeColor does for the foreground.
;
; PROCEDURE RGBBackColor(color: RGBColor)
;
; In:    4(SP).L  address of the RGBColor
;        (A5).L   address of the QuickDraw globals
; Out:   bkColor of the port, and rgbBkColor of a CGrafPort
;        QDErr of COLOR2INDEX, only for a CGrafPort
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/ColorMgr.a:1597-1601
;---------------------------------------------------------------------------------------------------
RGBBACKCOLOR:
        MOVEQ     #bkColor,D0
        MOVEQ     #rgbBkColor,D1
        BRA.S     SetPortColor
