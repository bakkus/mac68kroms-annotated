; PLOTCICON.s
; Draws a color icon in a rectangle of the current port
; $01F886-$01F914
;
; The start of GETCCURSOR.s also tells about this file.
;
; FAULTS. PLOTCICON has a fault.

;---------------------------------------------------------------------------------------------------
; PLOTCICON                                                                                 $01F886
;
; Draws a color icon in a rectangle of the current port. _CopyMask does the work: it copies only the
; pixels where the mask is 1. If the rectangle has another size than the icon, the icon changes its
; size.
;
; If the port has 1 or 2 bits for each pixel, the routine uses the black and white icon, if there
; is one. Else it uses the pixels with colors.
;
; The addresses of the images are good only during this call. Thus the icon and its pixels
; are locked, and both are not locked at the end.
;
; There is a fault. The routine does not set the foreground and the background color of the port. If
; they are not black and white, _CopyMask gives the icon other colors. A patch of Apple sets them
; for the time of the drawing (PatchIIROM.a:655).
;
; In:    4(SP).L  the handle of the color icon
;        8(SP).L  the address of the rectangle, in local coordinates
; Out:   none. The routine removes the arguments
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Patterns.a:2249, a later version
;---------------------------------------------------------------------------------------------------
PLOTCICON:
        LINK.W    A6,#pciDstPix
        MOVEM.L   D3/A2-A4,-(SP)
        MOVEA.L   pciIcon(A6),A4                ; A4 = the icon
        MOVEA.L   A4,A0
        _HLock
        MOVEA.L   (A4),A3                       ; A3 = the address of the icon
        MOVE.W    iconPMap+bounds+bottom(A3),D3
        SUB.W     iconPMap+bounds+top(A3),D3    ; D3 = the height
        ; Put the addresses of the 3 images into their records.
        LEA       iconRec(A3),A0
        MOVE.L    A0,iconMask+baseAddr(A3)
        MOVE.W    iconMask+rowBytes(A3),D0
        MULU.W    D3,D0
        ADDA.L    D0,A0                         ; the black and white icon is after the mask
        MOVE.L    A0,iconBMap+baseAddr(A3)
        MOVEA.L   iconData(A3),A0
        _HLock
        MOVEA.L   (A0),A0
        MOVE.L    A0,iconPMap+baseAddr(A3)
        ; Make a PixMap for the port, to know its depth.
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        LEA       portBits(A0),A1
        LEA       pciDstPix(A6),A2
        JSR       ([$1A08.W,ZA0,ZA0.W])         ; trap $AB02: BITSTOPIX
        LEA       iconBMap(A3),A1
        TST.W     rowBytes(A1)
        BEQ.S     PLOTCICON.noOneBit            ; 0: the icon has no black and white image
        CMPI.W    #2,pciDstPix+pixelSize(A6)
        BLE.S     PLOTCICON.OneBit              ; 1 or 2 bits: black and white
PLOTCICON.noOneBit:
        MOVEA.L   A3,A1                         ; iconPMap
PLOTCICON.OneBit:
        MOVE.L    A1,-(SP)                      ; srcBits
        PEA       iconMask(A3)                  ; maskBits
        PEA       pciDstPix(A6)                 ; dstBits
        PEA       bounds(A1)                    ; srcRect: the full image
        PEA       iconMask+bounds(A3)           ; maskRect
        MOVE.L    pciRect(A6),-(SP)             ; dstRect
        JSR       ([$E5C.W,ZA0,ZA0.W])          ; _CopyMask
        MOVEA.L   iconData(A3),A0
        _HUnlock
        MOVEA.L   A4,A0
        _HUnlock
        MOVEM.L   (SP)+,D3/A2-A4
        UNLK      A6
        RTD       #8
