; InitGraf.s
; Starts QuickDraw for a program
; $01E450-$01E5BC
;
; The start of InitCursor.s also tells about this file.
;
; FAULTS. InitGraf has a fault.

;---------------------------------------------------------------------------------------------------
; InitGraf                                                                                  $01E450
;
; Starts QuickDraw for a program. The program gives the address of thePort, the last of its
; QuickDraw globals. The routine fills the globals below that address.
;
; The first call after the start of the machine also makes 2 tables for the full system. It makes
; the table QDColors, with the RGB values of the 8 colors of the old QuickDraw. It makes PortList,
; the empty list of all open ports.
;
; CHECKDEVICES puts the screens in the state that the user selected. It does this only one time,
; after OPENSLOTS opened the drivers of all cards. Thus the first call of InitGraf does not do it.
;
; screenBits is for programs that know only bitmaps. It gets the address and the bounds of the main
; screen. Its rowBytes is that of the screen, divided by the depth.
;
; At the end the routine calls AllocCursor and InitFonts. A program does not get a visible cursor
; before the globals are complete.
;
; In:    4(SP).L  the address of thePort in the globals of the program
;        A5.L  the A5 of the program: the address of thePort goes to (A5)
; Out:   none. The routine removes the argument
;        TheGDevice, SrcDevice and LastTxGDevice  the main device
;        HiliteRGB  the highlight color of the parameter RAM
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/GrafAsm.a:231-421
;---------------------------------------------------------------------------------------------------
InitGraf:
        LINK.W    A6,#0
        MOVEM.L   D2/A2/A4,-(SP)
        MOVEA.L   igfPort(A6),A4                ; the argument
        MOVE.L    A4,GrafGlobals(A5)
        CLR.B     QDExist                       ; 0: QuickDraw is ready
        JSR       ([$F48.W,ZA0,ZA0.W])          ; _HideCursor: the depth of the screen can change below
        LEA       lastGrafGlob(A4),A0
        LEA       thePort+4(A4),A1
InitGraf.CLRLP:
        CLR.W     (A0)+                         ; thePort also becomes 0: no port
        CMPA.L    A1,A0
        BNE.S     InitGraf.CLRLP
        ; Make wideOpen, a region with all coordinates. It is a handle that the Memory Manager does
        ; not know: the master pointer and the data are in the globals.
        LEA       wideData(A4),A4
        MOVE.L    A4,D0
        MOVE.W    #$A,(A4)+                     ; rgnSize: a rectangular region
        MOVE.L    #-$7FFE7FFF,(A4)+             ; rgnBBox: top and left = -32767
        MOVE.L    #$7FFF7FFF,(A4)+              ; bottom and right = 32767
        MOVE.L    A4,D1
        MOVE.L    D0,(A4)+                      ; wideMaster = the address of wideData
        MOVE.L    D1,(A4)+                      ; wideOpen = the address of wideMaster
        MOVEQ     #1,D0
        MOVE.L    D0,(A4)+                      ; randSeed = 1
        ; Get screenBits, the bitmap of the screen. The step with GETDEVPIX below writes it again.
        MOVE.L    A4,-(SP)
        _ScrnBitMap                             ; writes 14 bytes
        ; Copy the arrow and the 5 patterns from the ROM.
        ADDA.W    #$E,A4
        MOVEQ     #$1A,D0                       ; 27 long words
        LEA       InitGraf.CURDATA(PC),A0
InitGraf.CRSRLP:
        MOVE.L    (A0)+,(A4)+
        DBF       D0,InitGraf.CRSRLP
        ; The first call after OPENSLOTS sets the depth and the colors of each screen, if the
        ; resource 'scrn' agrees with the cards.
        JSR       CHECKDEVICES(PC)
        MOVEA.L   MainDevice,A0                 ; the screen with the menu bar
        MOVE.L    A0,TheGDevice
        MOVE.L    A0,SrcDevice                  ; the source for CopyBits is this screen too
        ; Make QDColors, the 8 colors of the old QuickDraw. InitCrsrVars puts 0 there at the start.
        MOVE.L    QDColors,D0
        MOVEA.L   D0,A0                         ; MOVEA keeps the condition codes of the MOVE before it
        BGT.S     InitGraf.GotColors            ; an address: the table is there
        SUBQ.W    #4,SP                         ; space for the result
        MOVE.W    #defQDColors,-(SP)            ; the resource 'clut' 127
        JSR       ([$1660.W,ZA0,ZA0.W])         ; _GetCTable
        MOVEQ     #$40,D0                       ; 8 entries of 8 bytes. No test for an error: without memory, the copy below goes to address 0
        _NewPtrSysClear
        MOVE.L    A0,QDColors
        MOVEA.L   (SP),A1
        MOVEA.L   (A1),A1                       ; A1 = the color table
        ADDQ.W    #ctTable,A1                   ; skip its header
        MOVEQ     #$F,D0                        ; 16 long words
InitGraf.NxtLong:
        MOVE.L    (A1)+,(A0)+
        DBF       D0,InitGraf.NxtLong
        JSR       ([$1690.W,ZA0,ZA0.W])         ; _DisposCTable, with the result of _GetCTable as its argument
        ; Make PortList, the list of all open ports. It starts with a word, the number of ports. The
        ; start of the machine puts -1 there.
InitGraf.GotColors:
        MOVEQ     #-1,D0
        MOVEA.L   PortList,A0
        CMP.L     A0,D0
        BNE.S     InitGraf.PListOK              ; there is a list
        MOVEQ     #2,D0                         ; only the count, which is 0
        JSR       RNEWHANDLE(PC)
        MOVE.L    A0,PortList
        ; Copy the start of the pixel map of the main screen to screenBits, as a bitmap.
InitGraf.PListOK:
        JSR       GETDEVPIX(PC)
        MOVEA.L   A0,A4                         ; A4 = the pixel map
        MOVEA.L   GrafGlobals(A5),A1
        LEA       screenBits(A1),A1
        MOVE.L    (A0)+,(A1)+                   ; baseAddr
        MOVE.W    (A0)+,D2                      ; rowBytes, with the flag of a pixel map
        ANDI.W    #rbMask,D2                    ; without the flag bits
        MOVE.W    pixelSize(A4),D1              ; D1 = the bits of a pixel
        ; An old program sees a screen with 1 bit for each pixel. The bitmap has the same width as
        ; the screen, if the depth divides rowBytes: 640 pixels of 8 bits have 640 bytes, and
        ; screenBits gets 80.
        MOVE.W    D2,D0
        EXT.L     D0
        DIVU.W    D1,D0                         ; the remainder is lost
        MOVE.W    D0,(A1)+
        MOVE.L    (A0)+,(A1)+                   ; bounds, top and left
        MOVE.L    (A0)+,(A1)+                   ; bounds, bottom and right
        JSR       ([$1674.W,ZA0,ZA0.W])         ; _AllocCursor: the memory for the cursor at this depth
        MOVE.L    TheGDevice,LastTxGDevice      ; the device of the last text
        JSR       ([$11F8.W,ZA0,ZA0.W])         ; _InitFonts
        MOVE.L    #qdHilitePRAM,D0
        LEA       HiliteRGB,A0
        _ReadXPRam                              ; HiliteRGB = the 6 bytes of the parameter RAM
        JSR       ([$F4C.W,ZA0,ZA0.W])          ; _ShowCursor
        MOVEM.L   (SP)+,D2/A2/A4
        UNLK      A6
        RTD       #4
        ; arrow: data
InitGraf.CURDATA:
        DC.W      $0000                         ; ................
        DC.W      $4000                         ; .X..............
        DC.W      $6000                         ; .XX.............
        DC.W      $7000                         ; .XXX............
        DC.W      $7800                         ; .XXXX...........
        DC.W      $7C00                         ; .XXXXX..........
        DC.W      $7E00                         ; .XXXXXX.........
        DC.W      $7F00                         ; .XXXXXXX........
        DC.W      $7F80                         ; .XXXXXXXX.......
        DC.W      $7C00                         ; .XXXXX..........
        DC.W      $6C00                         ; .XX.XX..........
        DC.W      $4600                         ; .X...XX.........
        DC.W      $0600                         ; .....XX.........
        DC.W      $0300                         ; ......XX........
        DC.W      $0300                         ; ......XX........
        DC.W      $0000                         ; ................
        ; arrow: mask
        DC.W      $C000                         ; XX..............
        DC.W      $E000                         ; XXX.............
        DC.W      $F000                         ; XXXX............
        DC.W      $F800                         ; XXXXX...........
        DC.W      $FC00                         ; XXXXXX..........
        DC.W      $FE00                         ; XXXXXXX.........
        DC.W      $FF00                         ; XXXXXXXX........
        DC.W      $FF80                         ; XXXXXXXXX.......
        DC.W      $FFC0                         ; XXXXXXXXXX......
        DC.W      $FFE0                         ; XXXXXXXXXXX.....
        DC.W      $FE00                         ; XXXXXXX.........
        DC.W      $EF00                         ; XXX.XXXX........
        DC.W      $CF00                         ; XX..XXXX........
        DC.W      $8780                         ; X....XXXX.......
        DC.W      $0780                         ; .....XXXX.......
        DC.W      $0380                         ; ......XXX.......
        DC.W      1,1                           ; arrow: hotSpot
        DC.B      $77,$DD,$77,$DD,$77,$DD,$77,$DD ; dkGray
        DC.B      $88,$22,$88,$22,$88,$22,$88,$22 ; ltGray
        DC.B      $AA,$55,$AA,$55,$AA,$55,$AA,$55 ; gray
        DC.B      $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; black
        DC.B      $00,$00,$00,$00,$00,$00,$00,$00 ; white
