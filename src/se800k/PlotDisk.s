; PlotDisk.s
; Draws the disk icon in the center of the screen, and then the mark on it
; $000F34-$000FE2
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PlotDisk                                                                                  $000F34
;
; Draws the disk icon in the center of the screen, and then the mark on it. It writes directly to
; the screen memory. PutIcon and PutSymbol return through A6, not with RTS. CritErr also uses
; PutIcon for the Sad Mac.
;
; In:    A0.L  the mark, 16 by 15 pixels, or 0
; Out:   none
; Uses:  D0, D2, A0, A1
;---------------------------------------------------------------------------------------------------
PlotDisk:
        MOVEM.L   D3-D7/A2-A6,-(SP)
        MOVE.L    A0,D7
        _HideCursor
        ; Wait for the next vertical retrace. The change of the icon then does not flicker.
        MOVE.L    Ticks,D0
PlotDisk.wait:
        CMP.L     Ticks,D0
        BEQ.S     PlotDisk.wait
        LEA       DiskIconPacked(PC),A4
        ; The address of the screen is a constant for a machine with 4 MB. The address is correct
        ; for less RAM only if the RAM repeats up to 4 MB.
        MOVEA.L   #$3FA700+145*64+30,A2         ; row 145, byte 30 (pixel 240)
        LEA       PlotDiskMark(PC),A6
        JMP       PutIcon(PC)

;---------------------------------------------------------------------------------------------------
; PlotDiskMark                                                                              $000F58
;
; Continues PlotDisk after PutIcon. It draws the mark, if there is one, and shows the cursor again.
;
; In:    D7.L  the mark, or 0
; Out:   none
; Uses:  D2-D7, A2-A6. Only D2 changes for the caller of `PlotDisk`
; Name:  ours
;---------------------------------------------------------------------------------------------------
PlotDiskMark:
        TST.W     D7
        BEQ.S     PlotDiskMark.done             ; no mark
        MOVEA.L   #$3FA700+160*64+31,A2         ; row 160, pixel 248: inside the icon
        MOVEA.L   D7,A4
        MOVEQ     #14,D2                        ; 15 rows
        LEA       PlotDiskMark.done(PC),A6
        JMP       PUTSYMBOL(PC)
PlotDiskMark.done:
        _ShowCursor
        MOVEM.L   (SP)+,D3-D7/A2-A6
        RTS
QMARK:
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $07E0                         ; .....######.....
        DC.W      $0FF0                         ; ....########....
        DC.W      $0C30                         ; ....##....##....
        DC.W      $0C30                         ; ....##....##....
        DC.W      $0070                         ; .........###....
        DC.W      $00E0                         ; ........###.....
        DC.W      $01C0                         ; .......###......
        DC.W      $0180                         ; .......##.......
        DC.W      $0180                         ; .......##.......
        DC.W      $0000                         ; ................
        DC.W      $0180                         ; .......##.......
        DC.W      $0180                         ; .......##.......
        DC.W      $0000                         ; ................
XMARK:
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $1008                         ; ...#........#...
        DC.W      $381C                         ; ..###......###..
        DC.W      $1C38                         ; ...###....###...
        DC.W      $0E70                         ; ....###..###....
        DC.W      $07E0                         ; .....######.....
        DC.W      $03C0                         ; ......####......
        DC.W      $03C0                         ; ......####......
        DC.W      $07E0                         ; .....######.....
        DC.W      $0E70                         ; ....###..###....
        DC.W      $1C38                         ; ...###....###...
        DC.W      $381C                         ; ..###......###..
        DC.W      $1008                         ; ...#........#...
        DC.W      $0000                         ; ................
DiskIconPacked:
        ; The disk icon, 32 by 32 pixels, packed for PutIcon. First, each row is the difference
        ; (EOR) from the row above it, thus equal rows become zero. Then a byte of flags comes
        ; before each 8 bytes (2 rows). Bit 0 is for the first byte. 1 = the byte is zero and is not
        ; here. The comments show the 2 rows of each line.
        DC.B      $00,$7F,$FF,$FF,$F5,$FE,$FF,$FE,$FF ; .###########################.#.# #......#...............#....#.#.
        DC.B      $33,$70,$0F,$F8,$07           ; #......#.........###...#.....#.# #......#........#...#..#......#.
        DC.B      $F7,$03                       ; #......#........#...#..#.......# #......#........#...#..#.......#
        DC.B      $FF                           ; #......#........#...#..#.......# #......#........#...#..#.......#
        DC.B      $BB,$F8,$70                   ; #......#.........###...#.......# #......#...............#.......#
        DC.B      $98,$01,$FF,$FF,$FF,$FE       ; #.......###############........# #..............................#
        DC.B      $FF                           ; #..............................# #..............................#
        DC.B      $00,$07,$FF,$FF,$E0,$0F,$FF,$FF,$F0 ; #....######################....# #...#......................#...#
        DC.B      $FF                           ; #...#......................#...# #...#......................#...#
        DC.B      $FF                           ; #...#......................#...# #...#......................#...#
        DC.B      $FF                           ; #...#......................#...# #...#......................#...#
        DC.B      $FF                           ; #...#......................#...# #...#......................#...#
        DC.B      $FF                           ; #...#......................#...# #...#......................#...#
        DC.B      $FF                           ; #...#......................#...# #...#......................#...#
        DC.B      $FF                           ; #...#......................#...# #...#......................#...#
        DC.B      $0F,$77,$FF,$FF,$EF           ; #...#......................#...# ###############################.
