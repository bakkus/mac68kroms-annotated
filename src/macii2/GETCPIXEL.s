; GETCPIXEL.s
; Gets the color of a pixel of the current port. GetPixel tells if a pixel is black
; $01DBD2-$01DCA6
;
; The start of InitCursor.s also tells about this file.
;
; FAULTS. SHARE_GETCPIXEL has a fault.

;---------------------------------------------------------------------------------------------------
; GETCPIXEL                                                                                 $01DBD2
;
; Gets the color of a pixel of the current port.
;
; PROCEDURE GetCPixel(h, v: INTEGER; VAR cPix: RGBColor)
;
; In:    10(SP).W  the horizontal coordinate, local
;        8(SP).W  the vertical coordinate, local
;        4(SP).L  the address for the color
; Out:   the RGBColor
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/QDUtil.a:1358-1386
; Doc:   Inside Macintosh V, Color QuickDraw Routines, page V-69
; Map:   GETCPIXEL
;---------------------------------------------------------------------------------------------------
GETCPIXEL:
        MOVE.L    8(SP),-(SP)                   ; the point again. SHARE_GETCPIXEL removes it
        MOVEQ     #1,D2                         ; get a color
        BSR.S     SHARE_GETCPIXEL
        RTD       #8                            ; remove the arguments

;---------------------------------------------------------------------------------------------------
; GetPixel                                                                                  $01DBDE
;
; Tells if a pixel of the current port is black. On a screen with colors, each pixel value that is
; not 0 is black. It continues in SHARE_GETCPIXEL.
;
; FUNCTION GetPixel(h, v: INTEGER): BOOLEAN
;
; In:    6(SP).W  the horizontal coordinate, local
;        4(SP).W  the vertical coordinate, local
; Out:   8(SP).B  1 = black, 0 = white
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/QDUtil.a:1388-1389
; Map:   GETPIXEL
;---------------------------------------------------------------------------------------------------
GetPixel:
        MOVEQ     #0,D2                         ; get a Boolean

;---------------------------------------------------------------------------------------------------
; SHARE_GETCPIXEL                                                                           $01DBE0
;
; Reads one pixel of the current port for GetPixel and GETCPIXEL. On the screen, it finds the device
; that has the point, and reads from the PixMap of that device. The cursor is hidden for that time.
;
; The test for the device has a fault. It also refuses the points on the top row and in the left
; column of the rectangle. BLT is correct and not BLE. For these points the routine finds no device
; and writes no result. GetPixel then gives what was on the stack, and GETCPIXEL does not change the
; color. Apple's later version has BLT.
;
; For a port that is not on the screen, the routine does not compare the point with the bounds. A
; point out of the bitmap gives a pixel of other memory.
;
; In:    8(SP).B  GetPixel: space for the result. GETCPIXEL: $C(SP) = the address for the color
;        6(SP).W  the horizontal coordinate
;        4(SP).W  the vertical coordinate
;        D2.W  0 = GetPixel, 1 = GETCPIXEL
; Out:   the result or the color. The routine removes the point
; Uses:  D0, D1, A0, A1
; Name:  Apple, QDUtil.a:1391 (SHARE)
; Apple: QuickDraw/QDUtil.a:1391-1524
;---------------------------------------------------------------------------------------------------
SHARE_GETCPIXEL:
        LINK.W    A6,#0
        MOVEM.L   D4-D5/A2-A3,-(SP)
        MOVE.L    TheGDevice,-(SP)
        JSR       ([$F48.W,ZA0,ZA0.W])          ; _HideCursor
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        JSR       ([$1A5C.W,ZA0,ZA0.W])         ; trap $AB17: PORTTOMAP. A0 = the BitMap or PixMap of the port
        ; Global coordinates: D4 = vertical, D5 = horizontal.
        MOVE.W    gpxVert(A6),D4
        SUB.W     bounds+top(A0),D4
        MOVE.W    gpxHoriz(A6),D5
        SUB.W     bounds+left(A0),D5
        MOVEA.L   MainDevice,A2
        MOVEA.L   (A2),A2
        MOVEA.L   gdPMap(A2),A2
        MOVEA.L   (A2),A2
        MOVE.L    (A0),D1
        CMP.L     (A2),D1                       ; a port on the screen has the baseAddr of the main screen
        BNE.S     SHARE_GETCPIXEL.NOTSCRN       ; not on the screen
        ; Find the active device that has the point.
        MOVEA.L   DeviceList,A3
SHARE_GETCPIXEL.DONXT:
        MOVEA.L   (A3),A2
        TST.W     gdFlags(A2)
        BPL.S     SHARE_GETCPIXEL.NXTDEV        ; not active
        LEA       gdRect(A2),A1
        CMP.W     (A1)+,D4
        BLE.S     SHARE_GETCPIXEL.NXTDEV        ; the fault: also the first row
        CMP.W     (A1)+,D5
        BLE.S     SHARE_GETCPIXEL.NXTDEV        ; the fault: also the first column
        CMP.W     (A1)+,D4
        BGE.S     SHARE_GETCPIXEL.NXTDEV        ; below the last row
        CMP.W     (A1)+,D5
        BLT.S     SHARE_GETCPIXEL.GOTDEV        ; it is in this device
SHARE_GETCPIXEL.NXTDEV:
        MOVE.L    gdNextGD(A2),D0
        MOVEA.L   D0,A3
        BNE.S     SHARE_GETCPIXEL.DONXT
        BRA.S     SHARE_GETCPIXEL.done          ; no device: no result
SHARE_GETCPIXEL.GOTDEV:
        MOVE.L    A3,TheGDevice                 ; for _Index2Color
        LEA       gdRect(A2),A1
        SUB.W     (A1)+,D4                      ; relative to this screen
        SUB.W     (A1)+,D5
        MOVEA.L   gdPMap(A2),A0
        MOVEA.L   (A0),A0
SHARE_GETCPIXEL.NOTSCRN:
        MOVE.W    rowBytes(A0),D1               ; here directly if the map is not the screen
        ANDI.W    #$1FFF,D1                     ; without the flag bits
        MULU.W    D4,D1
        MOVEA.L   (A0),A1
        ADDA.L    D1,A1
        MOVEQ     #1,D1                         ; a BitMap has 1 bit for each pixel
        TST.W     rowBytes(A0)
        BPL.S     SHARE_GETCPIXEL.OLDMAP        ; a BitMap
        MOVE.W    pixelSize(A0),D1
SHARE_GETCPIXEL.OLDMAP:
        MULU.W    D1,D5                         ; bit offset in the row
        BFEXTU    (A1){D5:D1},D0
        TST.W     D2
        BEQ.S     SHARE_GETCPIXEL.NOCOLOR       ; GetPixel
        MOVE.L    D0,-(SP)
        MOVE.L    gpxColor(A6),-(SP)
        JSR       ([$16D0.W,ZA0,ZA0.W])         ; _Index2Color
        BRA.S     SHARE_GETCPIXEL.done
SHARE_GETCPIXEL.NOCOLOR:
        TST.W     D0                            ; the result of GetPixel
        SNE       D0
        NEG.W     D0                            ; -1 becomes 1, the TRUE of Pascal
        MOVE.B    D0,gpxResult(A6)
SHARE_GETCPIXEL.done:
        MOVE.L    (SP)+,TheGDevice
        MOVEM.L   (SP)+,D4-D5/A2-A3
        UNLK      A6
        MOVE.L    (SP)+,(SP)                    ; the return address replaces the point
        JMP       ShowCursor(PC)                ; ShowCursor returns to the caller
