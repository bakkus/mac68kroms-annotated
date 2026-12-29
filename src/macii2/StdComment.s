; StdComment.s
; The standard routine for picture comments
; $01F92E-$01F98C
;
; This introduction is about the 41 files from StdComment.s to MapRatio.s.
;
; A picture is a list of QuickDraw operations in one relocatable block. OpenPicture starts the
; record. The standard routines, such as StdRect, then add each operation to the picture. CopyMask
; does not use a standard routine, thus no picture records it. ScrollRect sets picSave to 0 while it
; draws. ClosePicture ends the record. DrawPicture does the operations again, in a rectangle that
; the caller gives. BootMe, the Window Manager and the Dialog Manager call it too. The files from
; GetUByte.s to MapRatio.s have the routines that read and write the data.
;
; THE FORMAT. A picture has version 1 or version 2. Version 1 is the format of the ROMs without
; color. Each version starts with these fields:
;
;     bytes 0-1   picSize, only the low word of the size.
;     bytes 2-9   picFrame, the rectangle around the picture.
;     bytes 10-   the operations. Each has an opcode, and after it the data.
;
;                         version 1                version 2
;     an opcode           1 byte                   1 word, always at an even offset
;     the first opcode    $11, with a byte 1       $0011, with a word $02FF
;     the second one      an operation             $0C00, with a header of 24 bytes
;     the end             $FF                      $00FF
;     colors              only the first 8         also RGB colors and color patterns
;     arithmetic modes    one of the modes 0 to 3  yes
;                         in place of them, but not for an image
;
; The header has -1, the frame as 4 Fixed numbers and a long of 0.
;
;     $01-$11     set a value: clip, patterns, pen, text, colors, origin, version.
;     $12-$16     PixPats, the fraction of the text location, and the space between characters.
;     $1A-$1F     RGB colors, the highlight, and the operand of the arithmetic modes.
;     $20-$23     a line.
;     $28-$2B     text.
;     $30-$8F     a shape. The high digit: 3 = rectangle, 4 = round rectangle, 5 = oval, 6 = arc,
;                 7 = polygon, 8 = region. The low 3 bits are the verb. If bit 3 is set, the
;                 types 3 to 6 use the last rectangle again.
;     $90-$99     a BitMap or a PixMap: bit 0 = with a mask region, bit 3 = with packed rows.
;     $A0, $A1    a comment, without and with data.
;     $0100-$FFFF for subsequent versions of QuickDraw. The opcode or its data tells the size.
;
; WHICH VERSION. OpenPicture makes version 1 in a GrafPort and version 2 in a color port. The call
; _OpenCPicture always makes version 2. DrawPicture can play each version in each type of port. In a
; GrafPort, an RGB color becomes the nearest of the 8 colors. A PixPat becomes its pattern of 8
; bytes, or a gray pattern if its type is ditherPat. In a color port, 5 opcodes have a fault.
;
; HOW THE ROM RECORDS. The port has the handle of a record in picSave. It keeps the state that the
; picture knows: pen, patterns, text, colors, origin and clip. It starts with the values that
; DrawPicture gives to the port, but the highlight color is black and not that of the system. Thus
; only the differences go into the picture. OpenPicture also hides the pen, if pnVis was not more
; than 0. Then the operations do not go to the screen. If pnVis is below -1, only comments go into
; the picture. ClosePicture adds the end opcode and calls ShowPen.
;
; HOW THE ROM DRAWS A PICTURE. DrawPicture saves the port and gives it the start values. A color
; port gets 3 new patterns for this time, and the patterns of the program do not change. The clip
; region is empty at the start, thus no drawing shows before opcode $01. PICITEM1 then does one
; opcode for each call. It maps the coordinates from picFrame to the rectangle of the caller. Then
; it calls the grafProc or the standard routine. The port then gets all but its grafVars data back.
;
; OPCODES WITHOUT A FUNCTION. PICITEM1 knows the size of the data for the opcodes below $100 that
; are not in use, and ignores this data. An opcode from $100 on goes to STDOPCODEPROC, or to
; opcodeProc of a color port with grafProcs. STDOPCODEPROC ignores the data too. Thus this ROM can
; play a picture from a subsequent QuickDraw, without the new operations. The header $0C00 also goes
; there.
;
; NO MEMORY. If the block of an open picture cannot become larger, StdPutPic makes the picture
; empty. If PICITEM1 cannot get a block for a region, a polygon, a comment or pixels, it stops as at
; the end of the picture. In the two conditions, the program gets no error.
;
; STRANGE. PICITEM1 has hidden code that no branch goes to. It shows the text STOLEN FROM APPLE
; COMPUTER, as evidence against a copied ROM. The code is from a machine with 1 bit for each pixel.
; On a deeper screen the image is not correct.
;
; THE DATA OF A PICTURE. The files from GetUByte.s to MapRatio.s have the routines that the others
; call. They read and write the data of a picture, and find the changes of the port. The last part
; maps points and rectangles. The format of a picture is above.
;
; THE DATA. All data after picFrame goes through 2 routines. GetPicData reads and PutPicData writes.
; They call getPicProc and putPicProc of the port, or StdGetPic and StdPutPic if grafProcs is 0.
; Thus a program can keep a picture in a file. GetPicData also moves the read position, playIndex in
; the QuickDraw globals. The other routines from GetUByte to PutPicRgn are for data of one type: a
; byte, a word, a long, a rectangle, an opcode, a region.
;
; OPCODES. DPUTPICOP writes an opcode of 1 byte or 1 word. The version of the picture selects the
; size. For version 2, PUTPICPAD first adds a byte of 0 if the offset is odd. PutPicRect keeps the
; last rectangle. If the new one is the same, it adds 8 to the opcode and writes no rectangle.
;
; THE CHANGES OF THE PORT. A standard routine calls 2 routines before it writes its opcode:
;
;     CheckPic      tells if a picture is open. If yes, it compares the port with the record in
;                   picSave: the colors, the origin and the clip region. It writes an opcode for
;                   each difference. The 9 standard routines that draw call it.
;     PutPicVerb    does the same for the pen and the patterns, but only for those that the verb
;                   uses. The routines for lines and the 6 shapes call it.
;
; StdText records the fields for text with its own code. For a picture of version 1,
; CheckPic changes an RGB color to one of the first 8 colors. PutPicVerb changes an arithmetic mode
; to one of the modes 0 to 3. For version 2 and a color port, CheckPic also records the operand of
; the arithmetic modes and the highlight color.
;
; PATTERNS. UPDATEPAT records a pattern. In a picture of version 1 it is 8 bytes. In version 2, a
; PixPat with patType 0 is also 8 bytes. All other types have a new opcode and this data:
;
;     1. the type, and the 8 bytes for a GrafPort
;     2. for the type ditherPat, only the RGB color that the pattern shows
;     3. for a different type, the PixMap without its address, its color table and its pixels
;
; EQUALPAT tells if such a pattern changed. GETPICPIXPAT reads the data into the PixPat of a color
; port. A GrafPort gets the 8 bytes, or one of 8 grays for a ditherPat (PUTGRAY). For a GrafPort,
; the remaining data goes into a PixPat that has no use.
;
; PIXELS. PackBits packs each row, and the size of the packed row comes before it. This size is a
; byte, or a word if rowBytes is more than 250. If rowBytes is less than 8, the rows are not in
; packed form. GETPMDATA and PUTPMDATA do this work row by row, with a buffer on the stack.
;
; MAPS. These calls change a value from one rectangle to a different rectangle, where the same image
; can have a different size:
;
;     ScalePt       a height and a width, for example of the pen. If a size is more than 0, the
;                   result is a minimum of 1.
;     MapPt         a point. The corners of one rectangle go to the corners of the other one.
;     MapRect       a rectangle, by its 2 corners. MapRgn is in MapRgn.s, and MapPoly
;                   is in MapPoly.s.
;     MAPFIXPT      a point with a fraction, for the location of text in a color port.
;     MapRatio      the scale of text.
;
; ScalePt and MapPt calculate with words. If a result is more than 32767, it is not correct, and
; the program gets no error.

;---------------------------------------------------------------------------------------------------
; StdComment                                                                                $01F92E
;
; The standard routine for picture comments. It records the comment in the open picture. A comment
; has no effect on the screen: it is data for a program that reads the picture. Without an open
; picture, the routine does nothing.
;
; PROCEDURE StdComment(kind, dataSize: INTEGER; dataHandle: Handle)
;
; In:    $A(SP).W  kind, the type of the comment
;        8(SP).W   dataSize, the number of bytes. 0 or less: a comment without data
;        4(SP).L   dataHandle, the data
;        (A5).L    address of the QuickDraw globals
; Out:   none. The routine removes the arguments
; Uses:  D0, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Pictures.a:187-236
;---------------------------------------------------------------------------------------------------
StdComment:
        LINK.W    A6,#0
        MOVEM.L   D6-D7,-(SP)
        MOVEA.L   (A5),A0                       ; the QuickDraw globals
        MOVEA.L   (A0),A0                       ; thePort
        TST.L     picSave(A0)
        BEQ.S     StdComment.exit               ; no open picture
        MOVE.W    scKind(A6),D6
        MOVE.W    scDataSize(A6),D7
        BGT.S     StdComment.long               ; the comment has data
        MOVE.W    #opShortComment,D0
        JSR       DPUTPICOP(PC)
        MOVE.W    D6,-(SP)
        JSR       PutPicWord(PC)
        BRA.S     StdComment.exit
StdComment.long:
        MOVE.W    #opLongComment,D0
        JSR       DPUTPICOP(PC)
        MOVE.W    D6,-(SP)
        JSR       PutPicWord(PC)
        MOVE.W    D7,-(SP)
        JSR       PutPicWord(PC)
        MOVEA.L   scDataHandle(A6),A0
        _HLock                                  ; PutPicData can move memory
        MOVE.L    (A0),-(SP)                    ; address of the data
        MOVE.W    D7,-(SP)
        JSR       PutPicData(PC)
        MOVEA.L   scDataHandle(A6),A0
        _HUnlock
StdComment.exit:
        MOVEM.L   (SP)+,D6-D7
        UNLK      A6
        RTD       #8
