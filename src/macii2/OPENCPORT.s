; OPENCPORT.s
; Opens a color port
; $01E912-$01E948
;
; This introduction is about the 18 files from OPENCPORT.s to OPCOLOR.s.
;
; These files make and release the 3 records that Color QuickDraw adds to QuickDraw: the pixel map,
; the color table and the color port. Most routines are traps for programs. BITSTOPIX is for the
; drawing routines. Before they draw, it gives them a pixel map for each type of source or
; destination.
;
; PIXEL MAP. A bitmap has 1 bit for each pixel. In a pixel map of this ROM, a pixel has 1, 2, 4 or 8
; bits. The bits of one pixel are together, and the next pixel follows them. The value of a pixel is
; a number, and a color table has the color for it. A PixMap record has 50 bytes. Its first 14 bytes
; are the same as in a BitMap:
;
;     0       baseAddr, the address of the pixels
;     4       rowBytes, the bytes in a row. Bit 15 is 1: this is a pixel map, not a bitmap
;     6       bounds, the rectangle
;     $E      pmVersion, pmPackType and pmPackSize. The pixels of a device are not packed
;     $16     pmHRes and pmVRes, the pixels for each inch
;     $1E     pmPixelType: 0 = the value of the pixel is one number
;     $20     pmPixelSize, the depth: the number of bits for each pixel
;     $22     pmCmpCount, pmCmpSize and pmPlaneBytes, the form of a pixel
;     $2A     pmTable, the handle of the color table
;
; COLOR TABLE. The table starts with ctSeed (4 bytes), ctFlags, and ctSize, which is the number of
; entries - 1. Then each entry has 8 bytes: a value, red, green and blue. If bit 15 of ctFlags is 1,
; the table is for a device, and the value of a pixel is the number of the entry. If it is 0, the
; value of the pixel is in the entry.
;
; To compare 2 tables, QuickDraw compares only the seeds, and not the colors. Thus a table must get
; a new seed after each change of a color, and GETCTSEED gives it. The seed of each 'clut' in the
; ROM is its resource ID. GETCTSEED gives no number from 0 to $3FE.
;
; COLOR PORT. A color port (CGrafPort) has the same size as a GrafPort, and most fields are the
; same. Thus most calls for a GrafPort accept it. These fields are different:
;
;             GrafPort            CGrafPort
;     2       portBits            portPixMap, the handle of a pixel map
;     6       rowBytes of         portVersion, $C000: bits 15 and 14 are the sign of a color port
;     8       portBits, and       grafVars, the handle of a record with more colors
;     $C      its bounds          chExtra and pnLocHFrac, for text (StdText.s)
;     $20     bkPat, fillPat      bkPixPat, the handle of a pixel pattern (GETCCURSOR.s)
;     $24                         rgbFgColor and rgbBkColor, the 2 colors with 6 bytes each
;     $3A     pnPat               pnPixPat and fillPixPat, 2 more handles
;     $50     fgColor, bkColor    the pixel values of these 2 colors on the current device
;             (color numbers)
;
; In a GrafPort, the word at 6 is rowBytes, and its bit 15 is 0. Thus one test of this word tells
; the type of the port. The record at grafVars has the color for the arithmetic modes (rgbOpColor)
; and the highlight color (rgbHiliteColor).
;
; HOW A COLOR PORT STARTS. OPENCPORT makes the regions and the pixel map, and puts the port into
; PortList. INITCPORT then copies the pixel map of the current device into that of the port. The
; copy has the handle of the same color table. Thus a new color of the device is also in the port.
; CLOSECPORT releases the pixel map, but not this color table. It also releases the patterns of the
; port with patType 0. The other patterns are those of the program.
;
; BITSTOPIX. It makes a PixMap record in the stack frame of its caller. The source can be:
;
;     a pixel map, or a color port    a copy of the PixMap record
;     a bitmap                        a record with a depth of 1, and a color table with white
;                                     and black
;     one of them, if its address     the pixel map of the current device, with the bounds of the
;     is that of the main screen      source added
;
; The last row is for programs from before Color QuickDraw. Their port has a bitmap with the address
; of the screen, but the screen can have 8 bits for each pixel. The row uses the current device.
; Thus the same port also gives the correct pixels on a second screen.

;---------------------------------------------------------------------------------------------------
; OPENCPORT                                                                                 $01E912
;
; Opens a color port. It makes the 2 regions of the port and a block for its pixel map, and puts the
; port into PortList. Then the code continues in INITCPORT, which uses the argument that is still on
; the stack.
;
; INITCPORT and the routines that it calls make the 3 patterns and the record grafVars, because
; their fields are NIL here. The pixel map gets no color table of its own.
;
; In:    4(SP).L  the port
; Out:   the port, which is also the current port. INITCPORT removes the argument
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/ColorAsm.a:154-206
;---------------------------------------------------------------------------------------------------
OPENCPORT:
        MOVE.L    4(SP),-(SP)                   ; for INSPORTLIST
        MOVE.L    (SP),-(SP)                    ; for NEWPORT
        JSR       NEWPORT(PC)
        JSR       INSPORTLIST(PC)
        CLR.L     -(SP)                         ; space for the result
        MOVE.W    #pmRec,-(SP)
        JSR       NewHandle(PC)
        MOVEA.L   8(SP),A0                      ; the port, above the new handle and the return address
        MOVE.L    (SP)+,portPixMap(A0)
        CLR.L     bkPixPat(A0)                  ; NIL: OLDPATTONEW makes a new pattern
        CLR.L     pnPixPat(A0)
        CLR.L     fillPixPat(A0)
        CLR.L     grafVars(A0)                  ; NIL: INITCOLORSTUFF makes a new record
        MOVE.W    #-$4000,portVersion(A0)       ; cPortFlag: the 2 high bits tell that this is a color port
