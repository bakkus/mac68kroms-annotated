; GETCCURSOR.s
; Gets a color cursor from a resource 'crsr'
; $01ED2C-$01ED3A
;
; This introduction is about the 16 files from GETCCURSOR.s to DISPOSCICON.s.
;
; These files make, change and release 3 types of picture with colors: the pixel pattern, the color
; cursor and the color icon. The depth and the colors of such a picture can be different from those
; of the screen. Thus the code also gives the pixels the depth and the colors of the screen. It does
; not draw the patterns and the cursors. StretchBits, DrawLine and DrawArc draw the patterns, and
; CRSRCORE.s draws the cursors. _CopyMask draws the icons for PLOTCICON.
;
; PIXEL PATTERN. A pattern of the first QuickDraw has 8 bytes: 8 rows of 8 pixels in black and
; white. A pixel pattern (PixPat) can have a different size and colors. The code is correct only if
; the width and the height are powers of 2. The record has 28 bytes, and a color port has 3 handles
; of such records:
;
;     0       patType: 0 = a pattern of 8 bytes that the port made. 1 = a pattern with colors.
;             2 = a pattern for one RGB color
;     2       patMap, the pixel map (OPENCPORT.s)
;     6       patData, the handle of the pixels
;     $A      patXData, the handle of the expanded pixels, in the depth of the screen
;     $E      patXValid, the depth of the expanded pixels, or -1 if they are not good
;     $10     patXMap, a record with the form of the expanded pixels: the seed of the color table
;             for which they are good, the size of a row, and the position in the port
;     $14     pat1Data, 8 bytes for a black and white port
;
; TYPE 0. A color port accepts the calls with a pattern of 8 bytes, such as _PenPat. OLDPATTONEW
; then puts the 8 bytes into a PixPat of type 0. In a copy mode, 1 bits get the foreground color,
; and 0 bits the background color. The next such call changes the same record. If the program sets
; a different PixPat (PENPIXPAT, PHILPIXPAT or BACKPIXPAT), the code releases this record.
;
; TYPE 2. MAKERGBPAT makes a pattern for a color that the screen possibly does not have. This method
; has the name dithering. The pattern has squares of 2 by 2 pixels, and the average of the 4 pixels
; is near the color. PATDITHER selects the 4 colors, one component after the other. For a device
; with 8 bits or more, each component has 13 levels. For a device with less than 8 bits, it has 5.
;
; HOW A PATTERN GETS THE DEPTH OF THE SCREEN. StretchBits, DrawLine and DrawArc call PatExpand. It
; does these steps:
;
;     1. A pattern of 8 bytes, or type 0: ExpandOldPattern makes the pixels again for each call,
;        because the colors of the port can be different.
;     2. The other types: if patXValid is the depth of TheGDevice, and the seed is that of its color
;        table, the expanded pixels are good. If not, PATCONVERT makes them again.
;     3. Turn the rows if the port has a different position. A pattern starts at the same point of
;        the port, and not at the shape. Thus the pattern continues from one shape to the next.
;
; The result is small or large. The small one has 16 rows of 4 bytes, thus a loop can use a full
; long word for each row. The large one is for a wide or a high pattern. It has the rows of the
; pattern, each with 4 bytes or more, and 2 masks tell where it starts again.
;
; FROM ONE COLOR TABLE TO ANOTHER. MAKESCALETBL makes a table on the stack of its caller. For each
; pixel value of a source, it has the value for the current device. _Color2Index finds this value.
; Some values of the source can have no entry in its color table. They get colors in equal steps,
; from black to white or between the 2 colors of the port. PATCONVERT, the Font Manager
; (FontManager.s) and StretchBits use this table.
;
; CURSOR AND ICON. A color cursor (CCrsr) has the same first fields as a PixPat. Thus GETPIXPAT,
; PATCONVERT and DISPOSCCURSOR are for the 2 records. In a cursor, bit 15 of the type is 1. At $14
; it has a usual cursor of 68 bytes. At $5C it has an ID, and GETCCURSOR writes a new number there.
; A color icon has 3 images: a pixel map, a mask, and a bitmap in black and white. If the icon has
; this bitmap, PLOTCICON uses it on a screen with 1 or 2 bits for each pixel.
;
; RESOURCES. The resources 'ppat', 'crsr' and 'cicn' have all parts in one block. GETPIXPAT,
; GETCCURSOR and GETCICON make a block for each part, or for some parts together, and the record
; gets their handles. The resource does not change. The program must release the result.

;---------------------------------------------------------------------------------------------------
; GETCCURSOR                                                                                $01ED2C
;
; Gets a color cursor from a resource 'crsr'. The work is the same as for a pixel pattern. Thus the
; routine gives its resource type and the size of its record to PATSHARE, in GETPIXPAT.
;
; In:    4(SP).W  the resource ID
; Out:   6(SP).L  the handle of the color cursor, or NIL. PATSHARE removes the argument
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Patterns.a:108-123
;---------------------------------------------------------------------------------------------------
GETCCURSOR:
        MOVE.W    4(SP),D0
        MOVE.L    #'crsr',D1
        MOVEQ     #crsrRec,D2
        BRA.S     PATSHARE
