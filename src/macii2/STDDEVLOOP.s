; STDDEVLOOP.s
; Draws a shape on each screen that it touches
; $01D15C-$01D312
;
; The start of StdRect.s also tells about this file.
;
; FAULTS. STDDEVLOOP has a fault.

;---------------------------------------------------------------------------------------------------
; STDDEVLOOP                                                                                $01D15C
;
; Draws a shape on each screen that it touches. All standard routines for shapes use it. They give
; it 2 routines: one tells the rectangle around the shape, and one draws the shape on the current
; device.
;
; The Macintosh II can have a screen in each slot, and each screen has its own depth and colors. One
; port can touch more than one of them. The loop makes one device after another the current one
; (TheGDevice) and calls the draw routine again. With one device, or if the port does not draw on
; the screen, it calls the draw routine one time and does no more.
;
; The 2 routines are local routines of the caller and use the locals of the caller. Thus STDDEVLOOP
; gives them the A6 of the caller: its own LINK saved it at (A6).
;
; The draw routine must find the same port for each device. The loop restores the pen position and
; the highlight bit before each drawing. For a color port it also calculates the pixel values of the
; 2 colors again, if the color table is a different one. The open region and polygon get the shape
; only from the first drawing.
;
; There is a fault: the routine keeps the address of the PixMap of a color port during the call of
; the rectangle routine. For a text, that routine calls _StdTxMeas, which can load a font. If the
; PixMap moves then, the routine reads bounds at its last address. If other data is there, the
; rectangle is incorrect. It is possible that a screen does not show its part of the text.
;
; In:    8(SP).L  address of the draw routine: no arguments
;        4(SP).L  address of the rectangle routine: PROCEDURE (VAR theRect: Rect)
;        A3.L  the port
;        A5.L  QuickDraw's pointer to its globals is at (A5)
;        A6.L  frame of the caller
; Out:   HiliteMode  bit 7 is set: no highlight for the next call
; Uses:  D0-D2, A0, A1, and what the 2 routines change
; Apple: QuickDraw/Rects.a:137-367. Later: it also gets the colors from the Palette Manager
; Map:   STDDEVLOOP
;---------------------------------------------------------------------------------------------------
STDDEVLOOP:
        LINK.W    A6,#-sdlPnHFrac
        CLR.L     -sdlCurDev(A6)                ; no loop
        MOVEA.L   DeviceList,A0
        MOVEA.L   (A0),A0
        TST.L     gdNextGD(A0)
        BEQ.W     STDDEVLOOP.NOTSCRN            ; only one device
        CLR.W     -sdlDrawDone(A6)
        MOVEA.L   A3,A0
        JSR       ([$1A5C.W,ZA0,ZA0.W])         ; trap $AB17: PORTTOMAP
        MOVE.L    A0,-sdlPortPix(A6)
        MOVE.L    (A0),D0
        MOVEA.L   MainDevice,A0
        MOVEA.L   (A0),A1
        MOVEA.L   gdPMap(A1),A1
        MOVEA.L   (A1),A1
        CMP.L     (A1),D0                       ; a port on the screen has the baseAddr of the main screen, also for the other screens
        BNE.W     STDDEVLOOP.NOTSCRN
        ; The port draws on the screen. Save what a drawing can change.
        MOVE.B    HiliteMode,-sdlHilite(A6)
        MOVE.L    pnLoc(A3),-sdlPnLoc(A6)
        MOVE.W    pnLocHFrac(A3),-sdlPnHFrac(A6) ; only a color port has this field
        MOVE.L    SrcDevice,-(SP)
        MOVE.L    TheGDevice,-(SP)
        MOVE.L    polySave(A3),-(SP)
        MOVE.L    rgnSave(A3),-(SP)
        MOVEA.L   pmTable(A1),A0
        MOVEA.L   (A0),A0
        MOVE.L    ctSeed(A0),-sdlSeed(A6)       ; ctSeed of the main screen
        MOVE.L    fgColor(A3),-sdlFore(A6)
        MOVE.L    bkColor(A3),-sdlBack(A6)
        ; Ask for the rectangle around the shape. A6 is the frame of the caller during the call.
        MOVE.L    A6,-(SP)
        MOVEA.L   sdlRectProc(A6),A0
        PEA       -sdlRect(A6)
        MOVEA.L   (A6),A6
        JSR       (A0)
        MOVEA.L   (SP)+,A6
        ; Change it to global coordinates. PINIT corrects a side that goes out of the range of a
        ; word.
        LEA       -sdlRect(A6),A0
        MOVEA.L   -sdlPortPix(A6),A1
        MOVE.L    bounds(A1),D0                 ; topLeft of the bitmap
        MOVE.L    D0,D1
        SWAP      D1                            ; D1.W = top, D0.W = left
        SUB.W     D1,(A0)+                      ; top
        BVC.S     STDDEVLOOP.left
        JSR       ([$1A58.W,ZA0,ZA0.W])         ; trap $AB16: PINIT
STDDEVLOOP.left:
        SUB.W     D0,(A0)+                      ; left
        BVC.S     STDDEVLOOP.bottom
        JSR       ([$1A58.W,ZA0,ZA0.W])         ; trap $AB16: PINIT
STDDEVLOOP.bottom:
        SUB.W     D1,(A0)+                      ; bottom
        BVC.S     STDDEVLOOP.right
        JSR       ([$1A58.W,ZA0,ZA0.W])         ; trap $AB16: PINIT
STDDEVLOOP.right:
        SUB.W     D0,(A0)+                      ; right
        BVC.S     STDDEVLOOP.devices
        JSR       ([$1A58.W,ZA0,ZA0.W])         ; trap $AB16: PINIT
        ; The loop. A0 = handle of a device.
STDDEVLOOP.devices:
        MOVEA.L   DeviceList,A0
STDDEVLOOP.DONEXT:
        MOVEA.L   (A0),A1
        TST.W     gdFlags(A1)
        BPL.W     STDDEVLOOP.NXTDEV1            ; bit 15 clear: the device is not active
        MOVE.L    A0,TheGDevice
        MOVE.L    A0,SrcDevice
        MOVE.L    A0,-sdlCurDev(A6)
        ; Does the shape touch this screen?
        LEA       gdRect(A1),A0
        LEA       -sdlRect(A6),A1
        MOVE.L    (A1)+,D0
        MOVE.L    (A1)+,D1
        SWAP      D1
        CMP.W     (A0)+,D1                      ; bottom against the top of the screen
        BLE.W     STDDEVLOOP.NXTDEV
        SWAP      D1
        CMP.W     (A0)+,D1                      ; right against its left side
        BLE.W     STDDEVLOOP.NXTDEV
        SWAP      D0
        CMP.W     (A0)+,D0                      ; top against its bottom
        BGE.S     STDDEVLOOP.NXTDEV
        SWAP      D0
        CMP.W     (A0)+,D0                      ; left against its right side
        BGE.S     STDDEVLOOP.NXTDEV
        ; Yes. Give the port its state from before the first drawing.
        MOVE.B    -sdlHilite(A6),HiliteMode
        MOVE.L    -sdlPnLoc(A6),pnLoc(A3)
        TST.W     portBits+rowBytes(A3)
        BPL.S     STDDEVLOOP.NOTSCRN            ; an old port: ColorMap converts its colors for each device
        MOVE.W    -sdlPnHFrac(A6),pnLocHFrac(A3)
        ; A pixel value has a meaning only with its color table. If the seed is different, get the
        ; RGB values of the 2 colors and set them again. This writes the pixel values of this device
        ; into fgColor and bkColor.
        MOVEA.L   TheGDevice,A0
        MOVEA.L   (A0),A0
        MOVEA.L   gdPMap(A0),A0
        MOVEA.L   (A0),A0
        MOVEA.L   pmTable(A0),A0
        MOVEA.L   (A0),A0
        MOVE.L    ctSeed(A0),D0
        CMP.L     -sdlSeed(A6),D0
        BEQ.S     STDDEVLOOP.NOTSCRN            ; the same colors
        MOVE.L    D0,-sdlSeed(A6)
        SUBQ.W    #6,SP                         ; space for an RGBColor
        MOVE.L    SP,-(SP)
        JSR       ([$1664.W,ZA0,ZA0.W])         ; _GetForeColor
        MOVE.L    SP,-(SP)
        JSR       ([$1650.W,ZA0,ZA0.W])         ; _RGBForeColor
        MOVE.L    SP,-(SP)
        JSR       ([$1668.W,ZA0,ZA0.W])         ; _GetBackColor
        MOVE.L    SP,-(SP)
        JSR       ([$1654.W,ZA0,ZA0.W])         ; _RGBBackColor
        ADDQ.W    #6,SP
        ; Draw, with A6 at the frame of the caller.
STDDEVLOOP.NOTSCRN:
        MOVEA.L   sdlDrawProc(A6),A0
        MOVE.L    A6,-(SP)
        MOVEA.L   (A6),A6
        JSR       (A0)
        MOVEA.L   (SP)+,A6
        ST        -sdlDrawDone(A6)
        MOVE.L    -sdlCurDev(A6),D0
        BEQ.S     STDDEVLOOP.GOHOME             ; there was no loop, or it is at its end
        CLR.L     rgnSave(A3)                   ; only one drawing goes into the open region
        CLR.L     polySave(A3)                  ; and into the open polygon
STDDEVLOOP.NXTDEV:
        MOVEA.L   -sdlCurDev(A6),A0             ; the device of this pass
        MOVEA.L   (A0),A1
STDDEVLOOP.NXTDEV1:
        MOVE.L    gdNextGD(A1),D0               ; the next device
        MOVEA.L   D0,A0
        BNE.W     STDDEVLOOP.DONEXT
        ; No more devices. Restore the port and the device.
        CLR.L     -sdlCurDev(A6)
        MOVE.L    (SP)+,rgnSave(A3)
        MOVE.L    (SP)+,polySave(A3)
        MOVE.L    (SP)+,TheGDevice
        MOVE.L    (SP)+,SrcDevice
        MOVE.L    -sdlFore(A6),fgColor(A3)
        MOVE.L    -sdlBack(A6),bkColor(A3)
        ; The shape touched no screen: call the draw routine one time, now without the loop. The
        ; open region or polygon still needs the shape.
        TST.W     -sdlDrawDone(A6)              ; is it drawn?
        BEQ.S     STDDEVLOOP.NOTSCRN
STDDEVLOOP.GOHOME:
        BSET      #hiliteBit,HiliteMode         ; the highlight bit is good for one call only
        UNLK      A6
        RTD       #8
