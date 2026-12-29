; GETCPIXEL.s
; Gets the color of a pixel of the current port. GetPixel tells if a pixel is black
; $01DBD2-$01DCA6
;
; The start of InitCursor.s also tells about this file.
;
; FAULTS. ReadPortPixel has a fault.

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
        MOVE.L    8(SP),-(SP)                   ; the point again. ReadPortPixel removes it
        MOVEQ     #1,D2                         ; get a color
        BSR.S     ReadPortPixel
        RTD       #8                            ; remove the arguments

;---------------------------------------------------------------------------------------------------
; GetPixel                                                                                  $01DBDE
;
; Tells if a pixel of the current port is black. On a screen with colors, each pixel value that is
; not 0 is black. It continues in ReadPortPixel.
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
; ReadPortPixel                                                                             $01DBE0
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
; Name:  ours (SHARE of Apple)
; Apple: QuickDraw/QDUtil.a:1391-1524
;---------------------------------------------------------------------------------------------------
ReadPortPixel:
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
        BNE.S     ReadPortPixel.readPixel       ; not on the screen
        ; Find the active device that has the point.
        MOVEA.L   DeviceList,A3
ReadPortPixel.nextDevice:
        MOVEA.L   (A3),A2
        TST.W     gdFlags(A2)
        BPL.S     ReadPortPixel.notHere         ; not active
        LEA       gdRect(A2),A1
        CMP.W     (A1)+,D4
        BLE.S     ReadPortPixel.notHere         ; the fault: also the first row
        CMP.W     (A1)+,D5
        BLE.S     ReadPortPixel.notHere         ; the fault: also the first column
        CMP.W     (A1)+,D4
        BGE.S     ReadPortPixel.notHere         ; below the last row
        CMP.W     (A1)+,D5
        BLT.S     ReadPortPixel.found           ; it is in this device
ReadPortPixel.notHere:
        MOVE.L    gdNextGD(A2),D0
        MOVEA.L   D0,A3
        BNE.S     ReadPortPixel.nextDevice
        BRA.S     ReadPortPixel.done            ; no device: no result
ReadPortPixel.found:
        MOVE.L    A3,TheGDevice                 ; for _Index2Color
        LEA       gdRect(A2),A1
        SUB.W     (A1)+,D4                      ; relative to this screen
        SUB.W     (A1)+,D5
        MOVEA.L   gdPMap(A2),A0
        MOVEA.L   (A0),A0
ReadPortPixel.readPixel:
        MOVE.W    rowBytes(A0),D1
        ANDI.W    #$1FFF,D1                     ; without the flag bits
        MULU.W    D4,D1
        MOVEA.L   (A0),A1
        ADDA.L    D1,A1
        MOVEQ     #1,D1                         ; a BitMap has 1 bit for each pixel
        TST.W     rowBytes(A0)
        BPL.S     ReadPortPixel.haveDepth       ; a BitMap
        MOVE.W    pixelSize(A0),D1
ReadPortPixel.haveDepth:
        MULU.W    D1,D5                         ; bit offset in the row
        BFEXTU    (A1){D5:D1},D0
        TST.W     D2
        BEQ.S     ReadPortPixel.boolean         ; GetPixel
        MOVE.L    D0,-(SP)
        MOVE.L    gpxColor(A6),-(SP)
        JSR       ([$16D0.W,ZA0,ZA0.W])         ; _Index2Color
        BRA.S     ReadPortPixel.done
ReadPortPixel.boolean:
        TST.W     D0
        SNE       D0
        NEG.W     D0                            ; -1 becomes 1, the TRUE of Pascal
        MOVE.B    D0,gpxResult(A6)
ReadPortPixel.done:
        MOVE.L    (SP)+,TheGDevice
        MOVEM.L   (SP)+,D4-D5/A2-A3
        UNLK      A6
        MOVE.L    (SP)+,(SP)                    ; the return address replaces the point
        JMP       ShowCursor(PC)                ; ShowCursor returns to the caller
