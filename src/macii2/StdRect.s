; StdRect.s
; The standard routine for rectangles
; $01D0DA-$01D15C
;
; This introduction is about the 16 files from StdRect.s to PutRect.s.
;
; These files draw rectangles, and have the calls that calculate with them. They also have 3
; routines for the other shapes: STDDEVLOOP, PushVerb and RSect. They are a short example for the
; path of a QuickDraw call. The introduction of InitCursor.s has the steps of this path.
;
; THE RECTANGLE. A Rect has 4 words: top, left, bottom, right. The coordinates are lines between the
; pixels. Thus the pixels at the bottom and right coordinates are not in the rectangle. It is empty
; if the bottom is not below the top, or the right side is not to the right of the left side.
;
; HOW A RECTANGLE IS DRAWN. FrameRect, PaintRect, EraseRect and InvertRect select a verb. FillRect
; and FillCRect first put their pattern into the port (SETFILLPAT). FillCRect is for a pattern with
; colors, a PixPat. CallRect calls the rectangle routine of the port, or StdRect if grafProcs is 0.
; StdRect records the rectangle in an open picture. Then it calls STDDEVLOOP with the addresses of 2
; routines of the group:
;
;     GetRect_StdRect     gives the rectangle around the shape
;     StdDraw_StdRect    draws on one screen:
;         frame           PutRect adds the 4 corners to an open region. FRMRECT draws the outline:
;                         4 rectangles, or 1 if the pen fills the full width or height
;         other verbs     PushVerb gives the mode and the pattern, and DrawRect draws the area
;
; FRMRECT and DrawRect call StretchBits. They give it the bitmap of the port as source and as
; destination, because a pattern has no source.
;
; MORE THAN ONE SCREEN. The Macintosh II can have a video card in each slot. All screens together
; are one large area with global coordinates. Each screen has a record, its graphics device
; (GDevice), with its rectangle in this area, its depth and its colors. The records are a list, and
; DeviceList has the handle of the first one. One window can touch 2 screens, and the pixel value of
; a color can be different on each of them.
;
; STDDEVLOOP is the loop for this. If the list has only one device, or if the port does not draw on
; the screen, it calls the draw routine one time. If not, it does these steps:
;
;     1. It saves the location of the pen, the 2 colors, the highlight bit, rgnSave, polySave,
;        TheGDevice (the current device) and SrcDevice.
;     2. It gets the rectangle around the shape and changes it to global coordinates.
;     3. For each active device that the rectangle touches, it writes the device into TheGDevice.
;        It puts the pen and the highlight bit back. If the port is a color port and the color table
;        is a different one, it gets new pixel values for the 2 colors. Then it calls the draw
;        routine, which clips to the bounds of this screen.
;     4. After the first call it clears rgnSave and polySave until the end of the loop. Thus an open
;        region or polygon gets the shape only one time.
;     5. At the end it puts the devices, the colors, rgnSave and polySave back. The pen stays where
;        the draw routine put it. If no screen touched the shape, it then calls the draw routine one
;        time. An open region or polygon gets the shape from this call.
;
; At its end, STDDEVLOOP sets the highlight bit, because a highlight is for one call only.
;
; The 8 standard routines for text, lines and the 6 shapes with a verb use STDDEVLOOP. StdBits does
; not. It has its own loop, DEVLOOP in StdBits.s, because the source of CopyBits can also be on more
; than one screen.
;
; FOR THE OTHER SHAPES. PushVerb gives the mode and the pattern for a verb. For an old port, the
; pattern is the address of 8 bytes. For a color port, it is the address of a field with the handle
; of a PixPat. A color port has no PixPat for black. Thus the verb invert writes black into its fill
; pattern.
;
; RSect calculates the intersection of any number of rectangles. For example, DrawArc calls it with
; the rectangle of the shape, the bounds of the PixMap and the boxes of clipRgn and visRgn. The Z
; flag is set if the result is empty.
;
; THE CALCULATIONS. The calls from SetRect to PtInRect do not use the port. An empty rectangle has
; not the same effect in all of them. SectRect gives 4 zeros if the 2 rectangles do not intersect.
; UnionRect also uses the coordinates of an empty rectangle. EqualRect compares only coordinates.

;---------------------------------------------------------------------------------------------------
; StdRect                                                                                   $01D0DA
;
; The standard routine for rectangles, the low-level routine below FrameRect, PaintRect and the
; others. It writes the rectangle into an open picture. Then STDDEVLOOP draws the frame or the area
; on each screen. A frame also goes into an open region.
;
; PROCEDURE StdRect(verb: GrafVerb; r: Rect)
;
; In:    8(SP).B  the verb: 0 = frame, 1 = paint, 2 = erase, 3 = invert, 4 = fill
;        4(SP).L  address of the rectangle
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Rects.a:55-134
;---------------------------------------------------------------------------------------------------
StdRect:
        LINK.W    A6,#0
        MOVEM.L   D7/A3-A4,-(SP)
        MOVE.B    strVerb(A6),D7
        JSR       CheckPic(PC)                  ; A4 = the QuickDraw globals, A3 = the port, GT = write the picture
        BLE.S     StdRect.NOTPIC                ; no picture
        MOVE.B    D7,-(SP)
        JSR       PutPicVerb(PC)                ; writes the pen or pattern data that changed
        MOVEQ     #picOpRect,D0
        ADD.W     D7,D0                         ; one opcode for each verb
        MOVE.B    D0,-(SP)
        MOVE.L    strRect(A6),-(SP)
        JSR       PutPicRect(PC)
StdRect.NOTPIC:
        PEA       StdDraw_StdRect(PC)           ; the routine that draws
        PEA       GetRect_StdRect(PC)           ; the routine that gives the rectangle
        JSR       ([$1AA0.W,ZA0,ZA0.W])         ; trap $AB28: STDDEVLOOP
        MOVEM.L   (SP)+,D7/A3-A4
        UNLK      A6
        RTD       #6

;---------------------------------------------------------------------------------------------------
; GetRect_StdRect                                                                           $01D118
;
; Gives STDDEVLOOP the rectangle around the shape, for a rectangle the shape itself. STDDEVLOOP
; calls it with A6 at the frame of StdRect.
;
; At StdDraw_StdRect is the second routine for STDDEVLOOP, with the same A6. It draws the rectangle
; on one device.
;
; In:    4(SP).L  address for the result
;        A6.L  frame of StdRect
; Out:   the rectangle
; Uses:  D0, A0, A1
; Name:  Apple, Rects.a:102 (GetRect)
; Apple: QuickDraw/Rects.a:102-134
;---------------------------------------------------------------------------------------------------
GetRect_StdRect:
        MOVE.L    (SP)+,D0                      ; return address
        MOVEA.L   (SP)+,A1                      ; the result
        MOVEA.L   strRect(A6),A0
        MOVE.L    (A0)+,(A1)+                   ; top and left
        MOVE.L    (A0),(A1)                     ; bottom and right
        MOVEA.L   D0,A0
        JMP       (A0)
StdDraw_StdRect:
        ; In: D7.B the verb, A3 the port, A4 the globals, A6 the frame of StdRect. StdRect saved D7,
        ;     A3 and A4.
        MOVE.L    strRect(A6),-(SP)             ; the argument for FRMRECT or DrawRect
        TST.B     D7                            ; zero: frame
        BNE.S     GetRect_StdRect.NOTFR
        TST.L     rgnSave(A3)
        BEQ.S     GetRect_StdRect.NOTRGN        ; no open region
        MOVE.L    strRect(A6),-(SP)
        MOVE.L    rgnBuf(A4),-(SP)
        PEA       rgnIndex(A4)
        PEA       rgnMax(A4)
        JSR       PutRect(PC)                   ; add the 4 corners to the region
GetRect_StdRect.NOTRGN:
        JSR       FRMRECT(PC)                   ; frame the rectangle
        BRA.S     GetRect_StdRect.DONESD
GetRect_StdRect.NOTFR:
        JSR       ([$1A60.W,ZA0,ZA0.W])         ; trap $AB18: PushVerb
        JSR       DrawRect(PC)
GetRect_StdRect.DONESD:
        RTS
