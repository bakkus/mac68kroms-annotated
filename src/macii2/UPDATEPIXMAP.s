; UPDATEPIXMAP.s
; This routine has no function
; $02528C-$02528E
;
; This introduction is about the 19 files from UPDATEPIXMAP.s to QDERROR.s.
;
; The Color Manager is the layer between a color and a pixel. A program gives a color as red, green
; and blue (RGBColor, 3 words of 16 bits). The screen memory has pixel values, and each value is the
; number of an entry in the color table of the screen. These files change one into the other, and
; change the entries. They use the tables of TheGDevice, the current device (BLOCKHEAD.s). Only
; GETSUBTABLE, MAKEITABLE, SAVEENTRIES and RESTOREENTRIES accept a different color table.
;
; FROM A COLOR TO A PIXEL. COLOR2INDEX does this, for example for the colors of the port, for the
; patterns and for a copy to a different depth. The steps are:
;
;     1. Call the search procedures of the device, the last one that a program added first
;        (gdSearchProc, ADDSEARCH). If one gives TRUE, its result is the pixel value.
;     2. ITABMATCH finds a near color in the color table, with the inverse table. It cannot do
;        this for a device whose pixels have the color itself (gdType 2).
;
; For some copies with a change of depth, StretchBits also adds a search procedure and removes it
; again. The loops for the arithmetic modes, for example in BitBlt.s, do not call COLOR2INDEX. They
; read the inverse table directly.
;
; INVERSE TABLE. It is slow to compare a color with 256 entries of a color table. The inverse table
; has the answers. The high bits of red, green and blue together are the index, and the byte there
; is the number of a near color:
;
;     +0          the seed of the color table
;     +4          the number of bits of each component: 3, 4 or 5
;     +6          the bytes: 512, 4096 or 32768 of them
;     after it    a word with the number of hidden colors, 4 bytes, and 256 bytes for the rings
;
; The devices of this ROM use 4 bits. Thus 2 colors with the same 4 high bits in each component have
; the same byte in the table. The second one is a hidden color. All colors of one byte are a ring:
; the list at the end has the number of the next one for each color. ITABMATCH goes through the ring
; and compares the full 16 bits. The distance of 2 colors is the largest of the 3 differences.
;
; HOW THE TABLE IS MADE. MAKEITABLE puts the colors into a box of cells, with red, green and blue as
; its 3 directions. Then each color goes to the free cells around its cell, one step at a time for
; all colors. When no cell is free, each cell has a color that is near. The box and the queue of
; cells are temporary, in the application heap. The first and the last color come first, because
; they are usually white and black.
;
; WHEN THE TABLE IS OLD. The seed at the start of the inverse table is that of the color table for
; which it is good. If the seeds are different, ITABMATCH calls _MakeITable before it continues.
; Thus a routine that changes the color table only gives it a new seed (GETCTSEED). The new inverse
; table comes with the next color. Because of this, a call of COLOR2INDEX can move memory.
;
; CHANGE OF THE COLORS. SETENTRIES gives colors to the driver of the card (cscSetEntries), and if
; the driver accepts them, to the color table of the device. The pixels in the memory of the screen
; do not change, but all pixels with this value show the new color. The value field of an entry in
; the table of a device has 2 bits and the owner:
;
;     bit 15       protect: SETENTRIES does not change the entry (PROTECTENTRY)
;     bit 14       reserve: in SETENTRIES only its owner can change the entry, and the
;                  inverse table does not
;                  have it (RESERVEENTRY)
;     bits 7-0     the owner: the low byte of gdID, which SETCLIENTID writes
;
; SAVEENTRIES and RESTOREENTRIES copy a list of entries. RESTOREENTRIES does not test the 2 bits,
; and does not change the seed. It is for a program that changes some colors for a short time.
;
; THE COLORS OF THE PORT. RGBForeColor and RGBBACKCOLOR write the color and its pixel value into a
; color port. A black and white port gets the nearest of the 8 colors of the first QuickDraw
; (RGB2OLD).
;
; ERRORS. The routines write an error into QDErr. QDERROR gives this value and clears it. If
; MAKEITABLE gets no memory for the box or the queue, it stops the system (_SysError).

;---------------------------------------------------------------------------------------------------
; UPDATEPIXMAP                                                                              $02528C
;
; This routine has no function. Apple's source has only an RTS for it too.
;
; In:    none
; Out:   none
; Uses:  no registers
; Apple: QuickDraw/ColorMgr.a:229-232
;---------------------------------------------------------------------------------------------------
UPDATEPIXMAP:
        RTS
