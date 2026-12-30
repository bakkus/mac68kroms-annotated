; StdBits.s
; The standard routine for CopyBits into the current port. DEVLOOP copies for each screen
; $024320-$024A1E
;
; This introduction is about the 8 files from StdBits.s to PackBits.s.
;
; These routines copy bitmaps, make masks from them, scroll them and pack their rows. All of them
; have traps, but not the loop for the screens (DEVLOOP) and not GODEVLOOP and CMDEVLOOP, which call
; it. The ROM also uses these traps. An example is the Menu Manager, which copies with _CopyBits.
;
; BITMAPS AND PIXMAPS. The source and the destination of a copy can be a BitMap or a PixMap. A
; PixMap is the record for pixels with colors. It has more fields than a BitMap, for example the
; depth (pixelSize) and the color table (pmTable). Bit 15 of rowBytes is 1 for a PixMap. If the
; address is that of the bits field of a color port, BITSTOMAP gives the PixMap of the port. The
; number of bytes in a row is only in the low 13 bits of rowBytes.
;
; THE SCREEN. If a bitmap has the base address of the main screen, it is all screens together. The
; bounds then give its position in the global coordinates. Each screen has a GDevice record with its
; rectangle, its PixMap and its color table. DeviceList is the start of the list of these records.
; TheGDevice is the device of the destination, and SrcDevice that of the source.
;
; HOW CopyBits WORKS. It compares the destination with the bitmap of the current port:
;
;     the current port      It calls the bitsProc of the port, or StdBits if grafProcs is 0. StdBits
;                           records the bits in an open picture. If the pen is visible, it then
;                           calls DEVLOOP, with visRgn, clipRgn and maskRgn.
;     a different bitmap    If the source or the destination is the screen, GODEVLOOP calls DEVLOOP.
;                           If not, CopyBits calls StretchBits. Here maskRgn clips the copy, but the
;                           clip regions of the port have no effect.
;
; CopyMask also calls DEVLOOP. The mask is a bitmap with 1 bit for each pixel. It clips to visRgn
; and clipRgn only if the destination is the current port. No picture records this copy, because the
; routine does not use grafProcs.
;
; DEVLOOP. With one screen, it calls StretchBits one time. With 2 or more, it calls it one time for
; each pair of a source screen and a destination screen:
;
;     1. It makes a list of the active screens that the source rectangle touches, and a list for the
;        destination rectangle. For a bitmap in memory, the list has only the main screen.
;     2. If source and destination are the screen, one copy can change the source of the next one.
;        Thus it puts the lists in an order. The screen that is farthest in the direction of the
;        move is the first.
;     3. For each pair, it sets SrcDevice and TheGDevice, and cuts the 2 rectangles to the part on
;        the source screen. If the current port is a color port, and the color table is different
;        from the last one, it calculates the 2 pixel values of the port again.
;
; StretchBits changes the size, the depth and the colors, and clips to the destination screen.
;
; BITS IN A PICTURE. StdBits records only the part of the source in the source rectangle, and up to
; 7 more pixels a side. A BitMap has 1 bit for each pixel. A PixMap goes into the picture with its
; depth and its color table. If the source is the screen, there can be more than one depth. Thus
; StdBits first copies this part into a block in the heap, with the depth of the deepest screen
; there. This copy has 1 bit for each pixel if the source is a BitMap or if the picture has version
; 1. The routine packs rows of 8 bytes or more.
;
; PACKED ROWS. PackBits makes groups. A count of 0 to 127 comes before count + 1 bytes to copy. A
; count of -1 to -127 comes before one byte, and the result has 1 - count copies of that byte. The
; rows in pictures have this form (StdComment.s).
;
; SEEDFILL AND CALCMASK. They are for bitmaps with 1 bit for each pixel and use the same code,
; MakeMask. It starts with a destination that is all 1. A 0 is paint, and black dots of the source
; stop it. The paint moves until a cycle through the image makes no change. For CalcMask, the paint
; comes from all sides of the image. For SeedFill, it starts at one dot, and at the end the routine
; inverts the result.
;
; SCROLLRECT. It calculates 2 regions. The first is the part of the rectangle in visRgn and clipRgn.
; The second is the part of the first that gets dots from the copy. _CopyBits moves the dots, from
; the port to the port. During this copy the port has black and white as its colors, because other
; colors change the pixels. The area without new dots goes to the caller as updateRgn, and _EraseRgn
; fills it with the background pattern. If updateRgn is 0, the routine does not do this last step.
;
; FAULTS. StdBits and DEVLOOP have faults.

;---------------------------------------------------------------------------------------------------
; StdBits                                                                                   $024320
;
; The standard routine that copies a bitmap into the current port, the low-level routine below
; CopyBits. It writes the source into an open picture. Then DEVLOOP draws it on each screen that it
; touches.
;
; PROCEDURE StdBits(srcBits: BitMap; srcRect, dstRect: Rect; mode: INTEGER; maskRgn: RgnHandle)
;
; A picture needs one block of pixels with one depth. If the source is the screen, it can be on two
; cards with different depths. Then the routine first copies srcRect into a new PixMap, as deep as
; the deepest screen under it. In a picture of version 1 this copy has 1 bit for each pixel, because
; such a picture cannot have a PixMap. A source in memory is not changed: a PixMap in memory goes as
; a PixMap also into a picture of version 1.
;
; Then the routine makes the source smaller, to srcRect. The left side moves out to a full
; byte, the right by up to 7 pixels. The record has the opcode, the PixMap or BitMap without its
; address, the color table of a PixMap, the 2 rectangles, the mode, the region and the rows:
;
;     $90  BitsRect       $91  with a region
;     $98  PackBitsRect   $99  with a region. The rows are packed, if a row has 8 bytes or more.
;
; There is a fault: if srcRect is above or below the source, with 1 row or more between them, bottom
; becomes less than top. Then PUTPMDATA counts with DBF from a negative number, and puts more than
; 32767 rows into the picture.
;
; There is one more fault. The routine writes an arithmetic mode or the highlight mode also into a
; picture of version 1. An older machine does not know these modes. StdText and PutPicVerb write
; the nearest old mode there.
;
; In:    18(SP).L  address of the source: a BitMap, a PixMap, or the bits field of a color port.
;                  If this field is the screen and a picture is open, the routine reads incorrect
;                  bounds. It then looks for the deepest screen at an incorrect position
;        14(SP).L  address of the source rectangle
;        10(SP).L  address of the destination rectangle, in local coordinates of the port
;        8(SP).W   mode
;        4(SP).L   maskRgn, or NIL
;        (A5).L    address of the QuickDraw globals
; Out:   HiliteMode  bit 7 = 1 if the pen is visible: no highlight for the next call
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/BitMaps.a:116-705. Later: also a PixMap in memory becomes 1 bit deep for a
;        picture of version 1, and one screen needs no copy
;---------------------------------------------------------------------------------------------------
StdBits:
        LINK.W    A6,#-bdlMaskRect
        MOVEM.L   D3-D7/A2-A4,-(SP)
        JSR       CheckPic(PC)                  ; A4 = QuickDraw globals, A3 = the port
        BLE.W     StdBits.NOTPIC                ; no open picture, or pnVis is less than -1
        MOVEQ     #8,D6                         ; size of a Rect, also the smallest row for PackBits
        MOVEA.L   stbSrcBits(A6),A1
        TST.W     rowBytes(A1)
        SPL       D7                            ; D7 = -1: the record has 1 bit for each pixel. Here for a BitMap
        LEA       -bdlSrcPix(A6),A2             ; a PixMap for the source, also for a BitMap
        JSR       ([$1A08.W,ZA0,ZA0.W])         ; trap $AB02: BITSTOPIX
        LEA       SHFTTBL(PC),A0                ; the depth as a shift: 0 for 1 bit, 1 for 2 bits
        MOVE.W    pixelSize-bdlSrcPix(A6),D0
        MOVEQ     #0,D3                         ; D3 = depth of the source as a shift
        MOVE.B    0(A0,D0.W),D3
        ; Is the source the screen? The base address of the main screen is also that of a bitmap for
        ; all screens.
        MOVEA.L   MainDevice,A0
        MOVEA.L   (A0),A0
        MOVEA.L   gdPMap(A0),A0
        MOVEA.L   (A0),A0
        MOVE.L    baseAddr(A0),D0
        CLR.L     -bdlTempBits(A6)              ; no copy yet
        CMP.L     -bdlSrcPix(A6),D0
        BNE.W     StdBits.NOTSCRN               ; the source is in memory
        ; The source is the screen. Find the deepest screen under srcRect.
        MOVEA.L   stbSrcRect(A6),A0
        LEA       -bdlSrcRect(A6),A1
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        PEA       -bdlSrcRect(A6)
        MOVEA.L   stbSrcBits(A6),A0             ; srcRect in global coordinates: minus the top left of the bounds
        MOVE.L    bounds(A0),D0
        NEG.W     D0
        SWAP      D0
        NEG.W     D0
        SWAP      D0
        MOVE.L    D0,-(SP)
        JSR       ([$10A0.W,ZA0,ZA0.W])         ; _OffsetRect
        CLR.L     -(SP)                         ; space for the result
        PEA       -bdlSrcRect(A6)
        JSR       ([$169C.W,ZA0,ZA0.W])         ; _GetMaxDevice
        MOVE.L    (SP)+,D0
        BEQ.W     StdBits.BITSOK                ; srcRect is on no screen: do not record
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0
        MOVEA.L   gdPMap(A0),A0
        MOVEA.L   (A0),A0
        LEA       -bdlTempPix(A6),A1            ; its PixMap is the pattern for the copy
        MOVEQ     #$18,D0                       ; 25 words
StdBits.copyMap:
        MOVE.W    (A0)+,(A1)+
        DBF       D0,StdBits.copyMap
        MOVEA.L   stbSrcRect(A6),A0
        LEA       bounds-bdlTempPix(A6),A1      ; the bounds of the copy = srcRect
        MOVE.L    (A0)+,D1                      ; top and left
        MOVE.L    D1,(A1)+
        MOVE.L    (A0)+,D0                      ; bottom and right
        MOVE.L    D0,(A1)+
        MOVE.W    D0,D5                         ; D5 = width in pixels
        SUB.W     D1,D5
        EXT.L     D5
        MOVEQ     #0,D3                         ; 1 bit for each pixel
        TST.B     D7
        BNE.S     StdBits.ITSBITS               ; a BitMap
        MOVEA.L   picSave(A3),A0
        MOVEA.L   (A0),A0
        CMPI.W    #pictVersion,picVersion(A0)
        SEQ       D7                            ; a picture of version 1: 1 bit for each pixel too
        BEQ.S     StdBits.ITSBITS
        LEA       SHFTTBL(PC),A0
        MOVE.W    pixelSize-bdlTempPix(A6),D2
        MOVE.B    0(A0,D2.W),D3                 ; D3 = depth of the copy as a shift
StdBits.ITSBITS:
        LSL.L     D3,D5                         ; width in bits
        MOVEQ     #$F,D2                        ; up to a full word
        ADD.L     D2,D5
        ASR.L     #4,D5
        BLE.W     StdBits.BITSOK                ; no width: do not record
        ADD.W     D5,D5                         ; bytes in a row
        MOVE.W    D5,rowBytes-bdlTempPix(A6)
        MOVE.W    D5,D4
        TST.B     D7
        BNE.S     StdBits.NOFLAG                ; a BitMap
        ORI.W     #$8000,rowBytes-bdlTempPix(A6) ; bit 15: a PixMap
StdBits.NOFLAG:
        SWAP      D1                            ; the tops and bottoms
        SWAP      D0
        SUB.W     D1,D0                         ; height
        MULU.W    D5,D0
        _NewHandle
        BNE.W     StdBits.BITSOK                ; no memory: do not record
        MOVE.L    A0,-bdlTempBits(A6)
        _HLock
        MOVEA.L   (A0),A0
        MOVE.L    A0,-bdlTempPix(A6)            ; baseAddr of the copy
        ; Copy the screen into the block. The picture must not record this copy, and black must be
        ; the foreground color, so that the copy has the colors of the screen. This is correct only
        ; for a white background. The routine does not change that color.
        MOVE.L    picSave(A3),-(SP)
        CLR.L     picSave(A3)
        SUBQ.W    #6,SP                         ; space for an RGBColor
        MOVE.L    SP,-(SP)
        JSR       ([$1664.W,ZA0,ZA0.W])         ; _GetForeColor
        MOVEQ     #blackColor,D0
        MOVE.L    D0,-(SP)
        JSR       ([$F88.W,ZA0,ZA0.W])          ; _ForeColor
        PEA       -bdlSrcPix(A6)                ; source
        PEA       -bdlTempPix(A6)               ; destination
        MOVE.L    stbSrcRect(A6),-(SP)          ; srcRect
        MOVE.L    (SP),-(SP)                    ; dstRect: the same
        CLR.W     -(SP)                         ; srcCopy
        CLR.L     -(SP)                         ; no region
        JSR       ([$11B0.W,ZA0,ZA0.W])         ; _CopyBits
        MOVE.L    SP,-(SP)
        JSR       ([$1650.W,ZA0,ZA0.W])         ; _RGBForeColor
        ADDQ.W    #6,SP
        MOVE.L    (SP)+,picSave(A3)
        LEA       -bdlTempPix(A6),A0            ; the copy is the source from here on
        LEA       -bdlSrcPix(A6),A1
        MOVEQ     #$18,D0
StdBits.newSource:
        MOVE.W    (A0)+,(A1)+
        DBF       D0,StdBits.newSource
        ; Make the PixMap smaller, to the part of the source in srcRect. A3 = address of its first
        ; byte, D4 = rowBytes of the source.
StdBits.NOTSCRN:
        LEA       -bdlSrcPix(A6),A1
        MOVEA.L   baseAddr(A1),A3
        MOVE.W    rowBytes(A1),D4
        ANDI.W    #$1FFF,D4                     ; without the flags
        MOVEA.L   stbSrcRect(A6),A0
        MOVE.W    (A0),D0                       ; top
        SUB.W     bounds+top(A1),D0
        BLE.S     StdBits.topOk                 ; srcRect starts at the top of the source or above
        ADD.W     D0,bounds+top(A1)
        MULU.W    D4,D0                         ; bytes in the rows above srcRect
        ADDA.L    D0,A3
StdBits.topOk:
        MOVE.W    bottom(A0),D0
        CMP.W     bounds+bottom(A1),D0
        BGE.S     StdBits.BOTOK                 ; srcRect goes to the bottom of the source or below
        MOVE.W    D0,bounds+bottom(A1)
StdBits.BOTOK:
        MOVE.W    left(A0),D0
        SUB.W     bounds+left(A1),D0
        BLE.S     StdBits.leftOk                ; srcRect starts at the left of the source or before
        EXT.L     D0
        LSL.L     D3,D0                         ; pixels as bits
        ASR.L     #3,D0                         ; full bytes to the left of srcRect
        ADDA.L    D0,A3
        LSL.L     #3,D0                         ; and back to pixels
        ASR.L     D3,D0
        ADD.W     D0,bounds+left(A1)
StdBits.leftOk:
        MOVE.W    right(A0),D0                  ; right side: a full byte, up to 7 pixels more
        SUB.W     bounds+left(A1),D0
        EXT.L     D0
        ADDQ.L    #7,D0
        LSL.L     D3,D0
        ANDI.W    #$FFF8,D0
        ASR.L     D3,D0
        ADD.W     bounds+left(A1),D0
        CMP.W     bounds+right(A1),D0
        BGE.S     StdBits.rightOk               ; srcRect goes to the right side of the source or after it
        MOVE.W    D0,bounds+right(A1)
        ; Calculate the new rowBytes, an even number.
StdBits.rightOk:
        MOVE.W    bounds+right(A1),D5
        SUB.W     bounds+left(A1),D5
        EXT.L     D5
        LSL.L     D3,D5
        MOVEQ     #$F,D0
        ADD.L     D0,D5
        ASR.L     #4,D5
        BLE.W     StdBits.BITSOK                ; no width: do not record
        ADD.W     D5,D5
        MOVE.W    D5,rowBytes(A1)
        ORI.W     #$8000,rowBytes(A1)           ; a PixMap
        MOVE.W    #opBitsRect,-(SP)
        TST.L     stbMaskRgn(A6)
        BEQ.S     StdBits.NOTRGN                ; no region
        ADDQ.W    #1,(SP)                       ; opcode with a region
StdBits.NOTRGN:
        CMP.W     D6,D5                         ; rows of less than 8 bytes?
        BLT.S     StdBits.OPOK                  ; yes: do not pack
        ADDQ.W    #8,(SP)                       ; opcode for packed rows
StdBits.OPOK:
        JSR       PUTPICOP(PC)
        MOVEQ     #$2E,D0                       ; bytes of a PixMap after its address
        TST.B     D7
        BEQ.S     StdBits.DOPM                  ; a PixMap
        ANDI.W    #$1FFF,rowBytes-bdlSrcPix(A6) ; a BitMap: no flags
        MOVEQ     #$A,D0                        ; bytes of a BitMap after its address
StdBits.DOPM:
        PEA       rowBytes-bdlSrcPix(A6)
        MOVE.W    D0,-(SP)
        JSR       PutPicData(PC)
        TST.B     D7
        BNE.S     StdBits.noTable               ; a BitMap has no color table
        MOVE.L    pmTable-bdlSrcPix(A6),-(SP)
        JSR       PUTPICTABLE(PC)
StdBits.noTable:
        MOVE.L    stbSrcRect(A6),-(SP)
        MOVE.W    D6,-(SP)
        JSR       PutPicData(PC)                ; srcRect
        MOVE.L    stbDstRect(A6),-(SP)
        MOVE.W    D6,-(SP)
        JSR       PutPicData(PC)                ; dstRect
        MOVE.W    stbMode(A6),-(SP)
        JSR       PutPicWord(PC)                ; mode
        TST.L     stbMaskRgn(A6)
        BEQ.S     StdBits.NOMASK                ; no region
        MOVE.L    stbMaskRgn(A6),-(SP)
        JSR       PutPicRgn(PC)                 ; the data of the region
StdBits.NOMASK:
        LEA       -bdlSrcPix(A6),A0
        MOVE.L    A0,-(SP)
        MOVE.L    A3,-(SP)                      ; first byte
        MOVE.W    D4,-(SP)                      ; rowBytes of the source
        JSR       PUTPMDATA(PC)                 ; the rows
        MOVE.L    -bdlTempBits(A6),D0
        BEQ.S     StdBits.BITSOK                ; no copy
        MOVEA.L   D0,A0
        _DisposHandle
StdBits.BITSOK:
        MOVEA.L   (A4),A3                       ; A3 = the port again
        ; Draw the bits in the port.
StdBits.NOTPIC:
        TST.W     pnVis(A3)
        BLT.S     StdBits.GOHOME                ; the pen is hidden
        LEA       portBits(A3),A0
        MOVE.L    A0,-bdlDstBits(A6)
        MOVE.L    visRgn(A3),-bdlRgnA(A6)
        MOVE.L    clipRgn(A3),-bdlRgnB(A6)
        CLR.L     -bdlMaskBits(A6)              ; no mask
        CLR.L     -bdlMaskRect(A6)
        BSR.S     DEVLOOP
StdBits.GOHOME:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        RTD       #$12

;---------------------------------------------------------------------------------------------------
; DEVLOOP                                                                                   $0245BA
;
; Copies a bitmap with StretchBits, one time for each pair of a source screen and a destination
; screen. StdBits, CopyBits and CopyMask use it.
;
; A bitmap with the base address of the main screen means all screens together. Each screen has its
; own depth, colors and address, thus one copy can become some copies. For each screen that the
; source rectangle touches, the loop makes a record, and the same for the destination. It then goes
; through both lists and sets SrcDevice and TheGDevice for each copy. The source rectangle becomes
; the part on that screen, and the destination rectangle changes with it. The clip to the
; destination screen is the work of StretchBits.
;
; If source and destination are both on the screen, one copy can write over the source of the next
; copy. Thus the routine sorts the lists by the direction of the move: the screen that is farthest
; in this direction comes first.
;
; If only one screen exists, the routine calls StretchBits one time, and does nothing of all this.
;
; There is a fault with 2 or more screens: a destination in memory gets the main screen as
; TheGDevice, although the program can have a different device there. With one screen TheGDevice
; does not change. A later version uses TheGDevice (QuickDraw/BitMaps.a:104 and 760).
;
; In:    A3.L  the port
;        A5.L  QuickDraw's pointer to its globals is at (A5)
;        A6.L  a frame as that of StdBits, with its arguments. From the caller: bdlDstBits, bdlRgnA,
;        bdlRgnB, bdlMaskBits, bdlMaskRect
; Out:   HiliteMode  bit 7 is set: no highlight for the next call
; Uses:  D0-D2, D5-D7, A0-A2, A4
; Apple: QuickDraw/BitMaps.a:708-1275. Later: the colors of a palette, and screens that overlap
;---------------------------------------------------------------------------------------------------
DEVLOOP:
        MOVEA.L   DeviceList,A0                 ; first device
        MOVEA.L   (A0),A0
        MOVE.L    gdNextGD(A0),D0
        BNE.S     DEVLOOP.MANYVIDI              ; 2 or more screens
        ; One screen: StretchBits with the arguments as they are.
        MOVE.L    stbSrcBits(A6),-(SP)
        MOVE.L    -bdlMaskBits(A6),-(SP)
        MOVE.L    -bdlDstBits(A6),-(SP)
        MOVE.L    stbSrcRect(A6),-(SP)
        MOVE.L    -bdlMaskRect(A6),-(SP)
        MOVE.L    stbDstRect(A6),-(SP)
        MOVE.W    stbMode(A6),-(SP)
        ANDI.W    #$FFF7,(SP)                   ; no pattern mode, also if the program set its bit
        CLR.L     -(SP)                         ; no pattern
        MOVE.L    -bdlRgnA(A6),-(SP)
        MOVE.L    -bdlRgnB(A6),-(SP)
        MOVE.L    stbMaskRgn(A6),-(SP)          ; third clip region
        BNE.S     DEVLOOP.MASKOK1               ; the caller gave a region
        MOVEA.L   (A5),A0
        MOVE.L    wideOpen(A0),(SP)             ; NIL: no limit
DEVLOOP.MASKOK1:
        CLR.W     -(SP)                         ; the source is no color font
        JSR       ([$1A9C.W,ZA0,ZA0.W])         ; trap $AB27: StretchBits
        RTS
        ; Two lists for the case that a bitmap is not the screen. Each has one entry, for the main
        ; screen.
DEVLOOP.MANYVIDI:
        MOVE.L    SP,-bdlSaveSP(A6)
        LEA       -bdlDstDef(A6),A1
        MOVE.L    A1,-bdlDstList(A6)
        MOVEA.L   MainDevice,A0
        MOVE.L    A0,(A1)+                      ; the destination device
        CLR.L     (A1)+                         ; end of the list
        MOVE.L    A1,-bdlSrcList(A6)
        LEA       -bdlDefSrc(A6),A2
        MOVE.L    A2,(A1)+                      ; the source record
        CLR.L     (A1)+                         ; end of the list
        MOVE.L    A0,bdrDevice(A2)
        ; Is the source or the destination the screen? D0 = address of the main screen. BITSTOMAP
        ; and PORTTOMAP change only A0.
        MOVEA.L   (A0),A0
        MOVEA.L   gdPMap(A0),A0
        MOVEA.L   (A0),A0
        MOVE.L    baseAddr(A0),D0
        MOVEA.L   -bdlDstBits(A6),A0
        JSR       ([$1A04.W,ZA0,ZA0.W])         ; trap $AB01: BITSTOMAP
        MOVE.L    A0,-bdlDstBits(A6)
        MOVEA.L   A0,A1                         ; A1 = the destination
        MOVEA.L   stbSrcBits(A6),A0
        JSR       ([$1A04.W,ZA0,ZA0.W])         ; trap $AB01: BITSTOMAP
        MOVEA.L   A0,A2                         ; A2 = the source
        CMP.L     baseAddr(A0),D0
        SEQ       D6                            ; D6 = -1: the source is the screen
        CMP.L     baseAddr(A1),D0
        SEQ       D7                            ; D7 = -1: the destination is the screen
        MOVEQ     #6,D2                         ; order 6: from the top left, good for all other cases
        MOVE.B    D6,D5
        AND.B     D7,D5
        BEQ.S     DEVLOOP.DIROK                 ; not both the screen: no overlap
        ; Both are the screen. D2 = 0 for a move down and to the right, plus 2 for a move to the
        ; left, plus 4 for a move up.
        MOVEQ     #0,D2
        MOVE.L    ([stbSrcRect.W,A6,ZA0.W]),D0  ; top and left of srcRect
        SUB.W     bounds+left(A0),D0            ; global
        MOVE.L    ([stbDstRect.W,A6,ZA0.W]),D1  ; top and left of dstRect
        SUB.W     bounds+left(A1),D1
        CMP.W     D1,D0
        BLE.S     DEVLOOP.TORT                  ; to the right, or no move
        ADDQ.W    #2,D2
DEVLOOP.TORT:
        SWAP      D0                            ; the tops
        SWAP      D1
        SUB.W     bounds(A0),D0
        SUB.W     bounds(A1),D1
        CMP.W     D1,D0
        BLE.S     DEVLOOP.DIROK                 ; down, or no move
        ADDQ.W    #4,D2
DEVLOOP.DIROK:
        LEA       DEVLOOP.CMPTBL(PC),A4         ; D2 selects the order
        ADDA.W    0(A4,D2.W),A4                 ; A4 = the routine that compares 2 screens
        TST.B     D6
        BEQ.W     DEVLOOP.CHKDST                ; the source is not the screen: keep the list with one entry
        ; srcRect in global coordinates. PINIT corrects a coordinate with an overflow.
        MOVEA.L   stbSrcRect(A6),A1
        LEA       -bdlGlobSrc(A6),A0
        MOVE.L    (A1)+,(A0)                    ; top and left
        MOVE.L    (A1)+,botRight(A0)
        MOVE.L    bounds(A2),D0
        MOVE.L    D0,D1                         ; left in D0, top in D1
        SWAP      D1
        SUB.W     D1,(A0)+                      ; top
        BVC.S     DEVLOOP.srcLeft
        JSR       ([$1A58.W,ZA0,ZA0.W])         ; trap $AB16: PINIT
DEVLOOP.srcLeft:
        SUB.W     D0,(A0)+
        BVC.S     DEVLOOP.srcBottom
        JSR       ([$1A58.W,ZA0,ZA0.W])         ; trap $AB16: PINIT
DEVLOOP.srcBottom:
        SUB.W     D1,(A0)+
        BVC.S     DEVLOOP.srcRight
        JSR       ([$1A58.W,ZA0,ZA0.W])         ; trap $AB16: PINIT
DEVLOOP.srcRight:
        SUB.W     D0,(A0)+
        BVC.S     DEVLOOP.srcDevices
        JSR       ([$1A58.W,ZA0,ZA0.W])         ; trap $AB16: PINIT
        ; Make a record on the stack for each active screen that srcRect touches. A record has a
        ; flag, the device and the rectangle. The flag is 1, or 0 for the end, or negative after the
        ; sort used the record.
DEVLOOP.srcDevices:
        MOVEA.L   DeviceList,A2
        CLR.W     -(SP)                         ; end of the records
DEVLOOP.DONEXT1:
        MOVEA.L   (A2),A0                       ; A0 = the record of this device
        TST.W     gdFlags(A0)                   ; bit 15: active
        BPL.S     DEVLOOP.NXTDEV1
        CLR.B     -(SP)                         ; space for the result
        PEA       -bdlGlobSrc(A6)
        PEA       gdRect(A0)
        PEA       -bdlSect(A6)
        JSR       ([$10A8.W,ZA0,ZA0.W])         ; _SectRect
        TST.B     (SP)+
        BEQ.S     DEVLOOP.NXTDEV1               ; not on this screen
        LEA       -bdlSect(A6),A0
        MOVE.L    botRight(A0),-(SP)
        MOVE.L    (A0),-(SP)
        MOVE.L    A2,-(SP)                      ; the device
        MOVE.W    #1,-(SP)                      ; flag
DEVLOOP.NXTDEV1:
        MOVEA.L   (A2),A0                       ; the next device
        MOVE.L    gdNextGD(A0),D0
        MOVEA.L   D0,A2
        BNE.S     DEVLOOP.DONEXT1
        ; Sort: find the best record that is not used, and push its address. This occurs until no
        ;       record remains. The best is pushed first, thus it is the last in the list.
        MOVEA.L   SP,A2                         ; the first record
        CLR.L     -(SP)                         ; end of the list
        MOVEQ     #0,D1                         ; NIL
DEVLOOP.NXTLOOP:
        MOVEA.L   A2,A0                         ; the next pass
        MOVEA.L   D1,A1                         ; A1 = the best record of this pass, none yet
DEVLOOP.NXTRECT:
        TST.W     (A0)                          ; the flag
        BMI.S     DEVLOOP.DONEXT                ; used
        BEQ.S     DEVLOOP.LASTRECT              ; end of the records
        CMP.L     A1,D1
        BEQ.S     DEVLOOP.NORECT                ; the first one in this pass
        JSR       (A4)                          ; compare: Z = the record in A1 stays the best
        BEQ.S     DEVLOOP.DONEXT
DEVLOOP.NORECT:
        MOVEA.L   A0,A1                         ; the best one until now
DEVLOOP.DONEXT:
        ADDA.W    #bdrSize,A0                   ; the next record
        BRA.S     DEVLOOP.NXTRECT
DEVLOOP.LASTRECT:
        CMP.L     A1,D1                         ; the end of this pass
        BEQ.S     DEVLOOP.ENDLOOP               ; no record remains
        ST        (A1)                          ; used
        MOVE.L    A1,-(SP)
        BRA.S     DEVLOOP.NXTLOOP
DEVLOOP.ENDLOOP:
        MOVE.L    SP,-bdlSrcList(A6)            ; the list of the source is complete
        ; The same for the destination. Its list has the devices themselves, because the rectangles
        ; are not necessary later.
DEVLOOP.CHKDST:
        TST.B     D7
        BEQ.W     DEVLOOP.DRAWLOOP              ; the destination is not the screen
        MOVEA.L   stbDstRect(A6),A1
        LEA       -bdlGlobDst(A6),A0
        MOVE.L    (A1)+,(A0)
        MOVE.L    (A1)+,botRight(A0)
        MOVEA.L   -bdlDstBits(A6),A1
        MOVE.L    bounds(A1),D0
        MOVE.L    D0,D1                         ; left in D0, top in D1
        SWAP      D1
        SUB.W     D1,(A0)+
        BVC.S     DEVLOOP.dstLeft
        BSR.W     PINIT
DEVLOOP.dstLeft:
        SUB.W     D0,(A0)+
        BVC.S     DEVLOOP.dstBottom
        BSR.W     PINIT
DEVLOOP.dstBottom:
        SUB.W     D1,(A0)+
        BVC.S     DEVLOOP.dstRight
        BSR.W     PINIT
DEVLOOP.dstRight:
        SUB.W     D0,(A0)+
        BVC.S     DEVLOOP.dstDevices
        BSR.W     PINIT
DEVLOOP.dstDevices:
        MOVEA.L   DeviceList,A2
        CLR.W     -(SP)                         ; end of the records
DEVLOOP.DONEXT2:
        MOVEA.L   (A2),A0                       ; A0 = the record of this device
        TST.W     gdFlags(A0)                   ; bit 15: active
        BPL.S     DEVLOOP.NXTDEV2
        CLR.B     -(SP)                         ; space for the result
        PEA       -bdlGlobDst(A6)
        PEA       gdRect(A0)
        PEA       -bdlSect(A6)
        JSR       ([$10A8.W,ZA0,ZA0.W])         ; _SectRect
        TST.B     (SP)+
        BEQ.S     DEVLOOP.NXTDEV2               ; not on this screen
        LEA       -bdlSect(A6),A0
        MOVE.L    botRight(A0),-(SP)
        MOVE.L    (A0),-(SP)
        MOVE.L    A2,-(SP)                      ; the device
        MOVE.W    #1,-(SP)                      ; flag
DEVLOOP.NXTDEV2:
        MOVEA.L   (A2),A0                       ; the next device
        MOVE.L    gdNextGD(A0),D0
        MOVEA.L   D0,A2
        BNE.S     DEVLOOP.DONEXT2
        MOVEA.L   SP,A2                         ; the first record
        CLR.L     -(SP)                         ; end of the list
        MOVEQ     #0,D1
DEVLOOP.NXTLUP2:
        MOVEA.L   A2,A0                         ; the next pass
        MOVEA.L   D1,A1
DEVLOOP.NXTRCT2:
        TST.W     (A0)                          ; the flag
        BMI.S     DEVLOOP.DONXT2                ; used
        BEQ.S     DEVLOOP.LSTRCT2               ; end of the records
        CMP.L     A1,D1
        BEQ.S     DEVLOOP.NORCT2                ; the first one in this pass
        JSR       (A4)                          ; compare: Z = the record in A1 stays the best
        BEQ.S     DEVLOOP.DONXT2
DEVLOOP.NORCT2:
        MOVEA.L   A0,A1                         ; the best one until now
DEVLOOP.DONXT2:
        ADDA.W    #bdrSize,A0                   ; the next record
        BRA.S     DEVLOOP.NXTRCT2
DEVLOOP.LSTRCT2:
        CMP.L     A1,D1                         ; the end of this pass
        BEQ.S     DEVLOOP.ENDLUP2               ; no record remains
        ST        (A1)                          ; used
        MOVE.L    bdrDevice(A1),-(SP)
        BRA.S     DEVLOOP.NXTLUP2
DEVLOOP.ENDLUP2:
        MOVE.L    SP,-bdlDstList(A6)            ; the list of the destination is complete
        ; Keep all that the loop changes: the 2 devices, the 2 pixel values of the port, and
        ; HiliteMode.
DEVLOOP.DRAWLOOP:
        MOVE.L    TheGDevice,-(SP)
        MOVE.L    SrcDevice,-(SP)
        MOVEA.L   TheGDevice,A0
        MOVEA.L   (A0),A0
        MOVEA.L   gdPMap(A0),A0
        MOVEA.L   (A0),A0
        MOVEA.L   pmTable(A0),A0
        MOVEA.L   (A0),A0
        MOVE.L    ctSeed(A0),-bdlSeed(A6)
        MOVE.L    fgColor(A3),-bdlSaveFg(A6)
        MOVE.L    bkColor(A3),-bdlSaveBk(A6)
        MOVE.B    HiliteMode,-bdlHilite(A6)
        ; Copy the 2 rectangles. D7 = the difference of their sizes, 0 if the copy does not change
        ; the size.
        LEA       -bdlDstRect(A6),A1            ; bdlSrcRect follows it
        MOVEA.L   stbDstRect(A6),A0
        MOVE.L    (A0)+,D0                      ; top and left
        MOVE.L    D0,(A1)+
        MOVE.L    (A0)+,D7                      ; bottom and right
        MOVE.L    D7,(A1)+
        SUB.W     D0,D7                         ; width of dstRect
        SWAP      D0
        SWAP      D7
        SUB.W     D0,D7                         ; height of dstRect, and the width is in the high word
        MOVEA.L   stbSrcRect(A6),A0
        MOVE.L    (A0)+,D0
        MOVE.L    D0,(A1)+
        MOVE.L    (A0)+,D1
        MOVE.L    D1,(A1)+
        SWAP      D7
        ADD.W     D0,D7                         ; minus the width of srcRect
        SUB.W     D1,D7
        SWAP      D7
        SWAP      D0
        SWAP      D1
        ADD.W     D0,D7                         ; minus the height of srcRect
        SUB.W     D1,D7
        MOVEA.L   -bdlSrcList(A6),A2
        ; The loop for the source screens, and in it the loop for the destination screens.
DEVLOOP.NXTSRC:
        MOVEA.L   -bdlDstList(A6),A4
        MOVE.L    (A2)+,D0                      ; the next record
        MOVEA.L   D0,A0
        BEQ.W     DEVLOOP.done                  ; end of the list
        MOVE.L    bdrDevice(A0),SrcDevice
DEVLOOP.NXTDST:
        MOVE.L    (A4)+,D1
        BEQ.S     DEVLOOP.NXTSRC                ; end of the list: next source screen
        MOVE.L    D1,TheGDevice
        TST.B     D6                            ; is the source the screen?
        BEQ.W     DEVLOOP.CLIPOK                ; no: the full rectangle
        ; Make srcRect smaller, to the part on this screen, and dstRect by the same distances.
        MOVEA.L   -4(A2),A0                     ; the record of this source screen
        ADDQ.W    #bdrRect,A0
        MOVE.L    (A0)+,D0                      ; top and left
        MOVE.L    (A0)+,D1                      ; bottom and right
        CMP.L     -bdlGlobSrc(A6),D0
        BNE.S     DEVLOOP.DOTRIM
        CMP.L     botRight-bdlGlobSrc(A6),D1
        BEQ.S     DEVLOOP.CLIPOK                ; all of srcRect is on this screen
DEVLOOP.DOTRIM:
        MOVEA.L   stbDstRect(A6),A0             ; start again with the full rectangles
        LEA       -bdlDstRect(A6),A1
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVEA.L   stbSrcRect(A6),A0
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        SUB.W     left-bdlGlobSrc(A6),D0
        BLE.S     DEVLOOP.cutTop                ; the left side is on this screen
        ADD.W     D0,left-bdlSrcRect(A6)
        ADD.W     D0,left-bdlDstRect(A6)
DEVLOOP.cutTop:
        SWAP      D0
        SUB.W     -bdlGlobSrc(A6),D0
        BLE.S     DEVLOOP.cutRight
        ADD.W     D0,-bdlSrcRect(A6)
        ADD.W     D0,-bdlDstRect(A6)
DEVLOOP.cutRight:
        SUB.W     right-bdlGlobSrc(A6),D1
        BPL.S     DEVLOOP.cutBottom
        ADD.W     D1,right-bdlSrcRect(A6)
        ADD.W     D1,right-bdlDstRect(A6)
DEVLOOP.cutBottom:
        SWAP      D1
        SUB.W     bottom-bdlGlobSrc(A6),D1
        BPL.S     DEVLOOP.cutDone
        ADD.W     D1,bottom-bdlSrcRect(A6)
        ADD.W     D1,bottom-bdlDstRect(A6)
DEVLOOP.cutDone:
        TST.L     D7
        BEQ.S     DEVLOOP.CLIPOK                ; the same size: dstRect is correct
        ; The copy changes the size. Then dstRect is the new srcRect, mapped from srcRect to
        ; dstRect.
        LEA       -bdlSrcRect(A6),A0
        LEA       -bdlDstRect(A6),A1
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        PEA       -bdlDstRect(A6)
        MOVE.L    stbSrcRect(A6),-(SP)
        MOVE.L    stbDstRect(A6),-(SP)
        JSR       ([$11E8.W,ZA0,ZA0.W])         ; _MapRect
        ; StretchBits changes HiliteMode, thus restore it for each copy.
DEVLOOP.CLIPOK:
        MOVE.B    -bdlHilite(A6),HiliteMode
        TST.W     portBits+rowBytes(A3)
        BPL.S     DEVLOOP.DOIT                  ; an old port has no pixel values
        MOVEA.L   TheGDevice,A0
        MOVEA.L   (A0),A0
        MOVEA.L   gdPMap(A0),A0
        MOVEA.L   (A0),A0
        MOVEA.L   pmTable(A0),A0
        MOVEA.L   (A0),A0
        MOVE.L    ctSeed(A0),D0
        CMP.L     -bdlSeed(A6),D0
        BEQ.S     DEVLOOP.DOIT                  ; the same colors as before
        ; Another color table: calculate the 2 pixel values of the port for this screen.
        MOVE.L    D0,-bdlSeed(A6)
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
DEVLOOP.DOIT:
        MOVE.L    stbSrcBits(A6),-(SP)          ; the colors are correct: copy
        MOVE.L    -bdlMaskBits(A6),-(SP)
        MOVE.L    -bdlDstBits(A6),-(SP)
        PEA       -bdlSrcRect(A6)
        MOVE.L    -bdlMaskRect(A6),-(SP)
        PEA       -bdlDstRect(A6)
        MOVE.W    stbMode(A6),-(SP)
        ANDI.W    #$FFF7,(SP)                   ; no pattern mode
        CLR.L     -(SP)                         ; no pattern
        MOVE.L    -bdlRgnA(A6),-(SP)
        MOVE.L    -bdlRgnB(A6),-(SP)
        MOVE.L    stbMaskRgn(A6),-(SP)
        BNE.S     DEVLOOP.MASKOK                ; the caller gave a region
        MOVEA.L   (A5),A0
        MOVE.L    wideOpen(A0),(SP)             ; NIL: no limit
DEVLOOP.MASKOK:
        CLR.W     -(SP)                         ; the source is no color font
        JSR       ([$1A9C.W,ZA0,ZA0.W])         ; trap $AB27: StretchBits
        BRA.W     DEVLOOP.NXTDST
DEVLOOP.done:
        MOVE.L    (SP)+,SrcDevice
        MOVE.L    (SP)+,TheGDevice
        MOVE.L    -bdlSaveFg(A6),fgColor(A3)
        MOVE.L    -bdlSaveBk(A6),bkColor(A3)
        BSET      #hiliteBit,HiliteMode
        MOVEA.L   -bdlSaveSP(A6),SP             ; removes the lists and the records
        RTS
        ; The routines that compare the screens in 2 records. A0 = the new record, A1 = the best
        ; until now. Out: D0 and the Z flag, 0 = the record in A1 stays.
DEVLOOP.CMPTBL:
        DC.W     DEVLOOP.upLeft-DEVLOOP.CMPTBL  ; 0: a move down and to the right
        DC.W      DEVLOOP.upRight-DEVLOOP.CMPTBL ; 2: down and to the left
        DC.W      DEVLOOP.DNLEFT-DEVLOOP.CMPTBL ; 4: up and to the right
        DC.W      DEVLOOP.DNRIGHT-DEVLOOP.CMPTBL ; 6: up and to the left
        ; Is A0 above A1 or to the left of it?
DEVLOOP.upLeft:
        MOVE.W   bdrRect+bottom(A0),D0
        CMP.W     bdrRect+top(A1),D0
        BLE.S     DEVLOOP.XTRUE
        MOVE.W    bdrRect+right(A0),D0
        CMP.W     bdrRect+left(A1),D0
        BLE.S     DEVLOOP.XTRUE
DEVLOOP.XFALSE:
        MOVEQ #0,D0
        RTS
DEVLOOP.XTRUE:
        MOVEQ    #1,D0
        RTS
        ; Is A0 below A1 or to the left of it?
DEVLOOP.DNLEFT:
        MOVE.W bdrRect+top(A0),D0
        CMP.W     bdrRect+bottom(A1),D0
        BGE.S     DEVLOOP.XTRUE
        MOVE.W    bdrRect+right(A0),D0
        CMP.W     bdrRect+left(A1),D0
        BLE.S     DEVLOOP.XTRUE
        BRA.S     DEVLOOP.XFALSE
        ; Is A0 above A1 or to the right of it?
DEVLOOP.upRight:
        MOVE.W  bdrRect+bottom(A0),D0
        CMP.W     bdrRect+top(A1),D0
        BLE.S     DEVLOOP.XTRUE
        MOVE.W    bdrRect+left(A0),D0
        CMP.W     bdrRect+right(A1),D0
        BGE.S     DEVLOOP.XTRUE
        BRA.S     DEVLOOP.XFALSE
        ; Is A0 below A1 or to the right of it?
DEVLOOP.DNRIGHT:
        MOVE.W bdrRect+top(A0),D0
        CMP.W     bdrRect+bottom(A1),D0
        BGE.S     DEVLOOP.XTRUE
        MOVE.W    bdrRect+left(A0),D0
        CMP.W     bdrRect+right(A1),D0
        BGE.S     DEVLOOP.XTRUE
        BRA.S     DEVLOOP.XFALSE
