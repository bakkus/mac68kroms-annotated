; _clut_1_1BitStd.s
; clut 1: the standard color table for 1 bit
; $027968-$027988
;
; This introduction is about the 9 files from _clut_1_1BitStd.s to _cctb_0_.s.
;
; These 9 resources are the default colors of the Mac II. The SE does not have them. They are in the
; map of the ROM resources (ResourceMap.s). For all but gama 0, the ROM looks in the open
; files first, and then in its map. Thus a file can have a different version of them. The 8 bytes
; before each resource are its block header for the Memory Manager.
;
; A COLOR TABLE. Each 'clut', 'wctb' and 'cctb' has the form of a color table. An RGB value has 16
; bits for each of red, green and blue. A value of 0 is dark, and $FFFF is the full light.
;
;     0     ctSeed     a number for the table, to compare it with others. A 'clut' has its ID here
;     4     ctFlags    $8000 = a table for a device: the number of the entry is the pixel value
;     6     ctSize     the number of entries - 1
;     8     entries of 8 bytes: a value, red, green, blue
;
; CLUT 1, 2, 4 AND 8. The ID is the depth, the number of bits for each pixel. These tables are for
; devices. ctFlags is $8000, and the value in each entry is 0. Entry 0 is white and the last entry
; is black. Thus a pixel of 1 bit is the same as in the first QuickDraw.
;
;     1     2 entries    white, black
;     2     4 entries    white, $ACAC gray, $5555 gray, black
;     4     16 entries   white, yellow, orange, red, magenta, purple, blue, cyan, green, dark green,
;                        brown, tan, 3 grays, black
;     8     256 entries  0 to 214: all colors with $FFFF, $CCCC, $9999, $6666, $3333 or 0 in the 3
;                        parts, but not black. Blue changes first, and red last
;                        215 to 254: 10 levels each of red, green, blue and gray, from $EEEE to
;                        $1111. These levels are not in the first part. 255: black
;
; GETDEVPIXMAP gets the table for a screen that can change its colors. A card with a fixed table
; usually gets it too, because of a fault in that routine. It uses the trap _GetCTable (GETCTABLE).
; The result is a copy.
;
; CLUT 127. It has the 8 colors of the first QuickDraw: 0 black, 1 yellow, 2 magenta, 3 red, 4 cyan,
; 5 green, 6 blue, 7 white. The value in each entry is this number, and ctFlags is 0. The first
; InitGraf copies the entries to a block, and QDColors has its address.
; ForeColor and BackColor get the RGB value for a color port from there. GetForeColor, GETBACKCOLOR
; and ColorMap get it for the color of a GrafPort, which is one of these 8. Color 5 has a green
; part of only $64AF, and RGB2OLD changes it to black.
;
; GAMA 0. This is the gamma table. It corrects the light of a screen, which is not in proportion to
; the values of the colors. It has 6 words, and then 1 byte for each of the 256 levels:
;
;     0     gVersion        0                       6     gChanCnt      1 table for the 3 colors
;     2     gType           0                       8     gDataCnt      $100 entries
;     4     gFormulaSize    0 bytes of other data   10    gDataWidth    8 bits in an entry
;
; Level 1 becomes 5, for example, and no level becomes smaller. At the start, INITDEFGAMMA in
; INITDEFGAMMA.s gives the address of the table to the driver of each video card. The driver
; uses the levels. The ROM of the Mac II does not read them.
;
; MITQ 0. MAKEITABLE makes the inverse table, which gives a near color of a device for an RGB value.
; For this, it uses a queue in memory. This resource has the size of the queue in bytes. The 3 longs
; are for an inverse table with 3, 4 and 5 bits of each color. They are $12A0, $2200 and $3C00.
;
; WCTB 0 AND CCTB 0. The default colors of windows and controls are black and white. The value in an
; entry is the number of the part. InitWindows in WMGR.s puts the handles into the default records
; at AuxWinHead and AuxCtlHead. A window or control without a record uses them.
;
;     wctb 0    0 content white, 1 frame black, 2 text black, 3 highlight black, 4 title bar white
;     cctb 0    0 frame black, 1 body white, 2 text black, 3 indicator white

        DC.L      $C0000020,$00000054
_clut_1_1BitStd:
        DC.L      $00000001                     ; ctSeed: the ID of the resource
        DC.W      $8000                         ; ctFlags: the table of a device. The value fields have no index
        DC.W      1                             ; ctSize: the last index, thus 2 entries
        ; The entries: value, red, green, blue
        DC.W      0,$FFFF,$FFFF,$FFFF           ; 0: white
        DC.W      0,$0000,$0000,$0000           ; 1: black
