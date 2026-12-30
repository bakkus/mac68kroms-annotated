; GETPICPIXPAT.s
; Reads a color pattern from the picture. PUTGRAY makes a gray pattern for an RGB color
; $020BFE-$020D2A
;
; The start of StdComment.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GETPICPIXPAT                                                                              $020BFE
;
; Reads a color pattern from the picture, for the opcodes $12 to $14. In a color port, the PixPat of
; the port gets it. An old port gets only 8 bytes, in black and white.
;
; The picture has the type and the 8 bytes first. Then a pattern of type ditherPat has only an RGB
; color, and each other type has a PixMap, its colors and its pixels.
;
;          color port                     old port
;   dither   MakeRGBPat makes the pattern   PUTGRAY selects 1 of 8 grays
;   other    all data go into the PixPat    the 8 bytes, the other data go into a PixPat for no use
;
; In a color port, PATCONVERT then makes the pattern for the depth of the current device.
;
; The code of PUTGRAY is in the middle of this routine. NEWGP, GetMap_GETPICPIXPAT and
; DONE_GETPICPIXPAT are the parts after it.
;
; PROCEDURE GetPicPixPat(pat: Ptr; pixPat: PixPatHandle)
;
; In:    8(SP).L  address of the 8 bytes of the pattern in an old port
;        4(SP).L  the PixPat of a color port
;        A3       the port
;        A6       frame of PICITEM1
;        (A5).L   address of the QuickDraw globals
; Out:   the pattern
; Uses:  D0-D2, A0-A2, and what the grafProcs of the port change
; Map:   GETPICPIXPAT
; Apple: QuickDraw/Pictures.a:3677-3831
;---------------------------------------------------------------------------------------------------
GETPICPIXPAT:
        MOVEQ     #$A,D0                        ; the type, 2 bytes, and the pattern, 8 bytes
        SUBA.W    D0,SP                         ; keep them on the stack
        MOVE.L    SP,-(SP)
        MOVE.W    D0,-(SP)
        JSR       GetPicData(PC)
        CMPI.W    #ditherPat,(SP)
        BNE.W     GetMap_GETPICPIXPAT
        SUBQ.W    #6,SP                         ; room for an RGB color
        BSR.W     GetLong                       ; red and green
        MOVE.L    D0,(SP)
        BSR.W     GetWord                       ; blue
        MOVE.W    D0,4(SP)
        TST.W     portBits+rowBytes(A3)
        BMI.S     NEWGP                         ; a color port
        MOVE.L    SP,-(SP)                      ; address of the color
        MOVE.L    $1C(SP),-(SP)                 ; address of the pattern
        BSR.S     PUTGRAY
        ADDA.W    #$10,SP                       ; remove the color, the type and the pattern
        BRA.W     DONE_GETPICPIXPAT

;---------------------------------------------------------------------------------------------------
; PUTGRAY                                                                                   $020C38
;
; Makes a gray pattern of black and white dots for an RGB color. It calculates the luminance: 30 %
; red, 59 % green and 11 % blue. The highest 3 bits of the sum select 1 of 8 patterns.
;
; PROCEDURE PutGray(color: RGBColor; pat: Ptr)
;
; In:    8(SP).L  address of the color
;        4(SP).L  address of the pattern
; Out:   the 8 bytes of the pattern
; Uses:  D0, D1, A0, A1
; Map:   PUTGRAY
; Apple: QuickDraw/Pictures.a:3750-3778
;---------------------------------------------------------------------------------------------------
PUTGRAY:
        MOVEA.L   8(SP),A1
        MOVE.W    (A1)+,D0                      ; red
        MULU.W    #$4CCC,D0                     ; 0.30 * 65536
        MOVE.W    (A1)+,D1                      ; green
        MULU.W    #$970A,D1                     ; 0.59 * 65536
        ADD.L     D1,D0
        MOVE.W    (A1)+,D1                      ; blue
        MULU.W    #$1C28,D1                     ; 0.11 * 65536
        ADD.L     D1,D0
        CLR.W     D0                            ; keep only the high word
        ROL.L     #3,D0                         ; D0 = its highest 3 bits, 0 to 7
        LEA       PUTGRAY.SHADES(PC),A0
        LEA       0(A0,D0.W*4),A0               ; 4 bytes for each pattern
        MOVEA.L   4(SP),A1
        MOVE.L    (A0),(A1)+                    ; rows 0 to 3
        MOVE.L    (A0),(A1)                     ; rows 4 to 7, the same
        RTD       #8
        ; 4 rows for each gray, from black to white. The number is the part of dots that are black.
PUTGRAY.SHADES:
        DC.L      $FFFFFFFF                     ; 8 of 8
        DC.L      $DDFF77FF                     ; 7 of 8
        DC.L      $FF55FF55                     ; 6 of 8
        DC.L      $EE55BB55                     ; 5 of 8
        DC.L      $AA55AA55                     ; 4 of 8
        DC.L      $88552255                     ; 3 of 8
        DC.L      $88002200                     ; 1 of 8. There is no pattern with 2 of 8
        DC.L      $00000000                     ; 0 of 8
NEWGP:
        ; GETPICPIXPAT continues: a dither pattern for a color port. MakeRGBPat makes a pattern that
        ; looks like the RGB color on the current device.
        MOVE.L    $14(SP),-(SP)                 ; the PixPat
        PEA       4(SP)                         ; address of the color
        JSR       ([$1634.W,ZA0,ZA0.W])         ; _MakeRGBPat
        ADDQ.W    #6,SP                         ; remove the color
GetMap_GETPICPIXPAT:
        ; The type and the 8 bytes are on the stack.
        TST.W     portBits+rowBytes(A3)
        BMI.S     PUTGRAY.NEWPP
        MOVEA.L   $12(SP),A1                    ; address of the pattern in the old port
        MOVE.W    (SP)+,D0                      ; the type has no use here
        MOVE.L    (SP)+,(A1)+                   ; the 8 bytes
        MOVE.L    (SP)+,(A1)+
        MOVEA.L   8(A6),A2                      ; the play state
        MOVE.L    playTempPat(A2),-(SP)         ; the PixPat for data that an old port cannot use
        BSR.S     GETPMD                        ; to go past the data in the picture
        BRA.S     DONE_GETPICPIXPAT
PUTGRAY.NEWPP:
        MOVEA.L   $E(SP),A0
        MOVEA.L   (A0),A0
        MOVE.W    (SP)+,patType(A0)
        MOVE.L    (SP)+,pat1Data(A0)
        MOVE.L    (SP)+,pat1Data+4(A0)
        CMPI.W    #ditherPat,patType(A0)
        BEQ.S     PUTGRAY.NoData                ; the picture has no pixels for it
        MOVE.L    4(SP),-(SP)                   ; the PixPat
        BSR.S     GETPMD
PUTGRAY.NoData:
        MOVE.L    4(SP),-(SP)
        JSR       ([$1A4C.W,ZA0,ZA0.W])         ; trap $AB13: PATCONVERT
DONE_GETPICPIXPAT:
        RTD       #8

;---------------------------------------------------------------------------------------------------
; GETPMD                                                                                    $020CE0
;
; Reads the PixMap, the color table and the pixels of a color pattern from the picture.
;
; Name:  Apple, a local label in Pictures.a:3834
; In:    4(SP).L  the PixPat
;        (A5).L   address of the QuickDraw globals
; Out:   the PixMap, the colors and the pixels of the PixPat
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Pictures.a:3834-3878
;---------------------------------------------------------------------------------------------------
GETPMD:
        MOVEA.L   4(SP),A0
        MOVEA.L   (A0),A0
        MOVE.L    patMap(A0),-(SP)
        JSR       GETPICPIXMAP(PC)
        MOVEA.L   4(SP),A0
        MOVEA.L   (A0),A0
        MOVEA.L   patMap(A0),A1
        MOVEA.L   (A1),A1
        MOVEA.L   patData(A0),A0                ; the handle for the pixels
        MOVE.W    pmBounds+bottom(A1),D1
        SUB.W     pmBounds(A1),D1               ; D1 = the rows
        MOVE.W    pmRowBytes(A1),D0
        ANDI.W    #$1FFF,D0                     ; without the flag bits
        MULU.W    D1,D0                         ; bytes of all pixels
        JSR       RSETHSIZE(PC)
        MOVEA.L   4(SP),A1
        MOVEA.L   (A1),A1
        MOVEA.L   patMap(A1),A1
        MOVE.L    (A1),-(SP)                    ; address of the PixMap
        MOVE.L    A0,-(SP)                      ; the handle for the pixels
        JSR       GETPMDATA(PC)
        RTD       #4
