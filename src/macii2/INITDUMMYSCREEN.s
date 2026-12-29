; INITDUMMYSCREEN.s
; Makes a screen of 32 x 32 pixels in RAM, and a graphics device for it
; $000AA0-$000B58
;
; The start of InitVidGlobals.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; INITDUMMYSCREEN                                                                           $000AA0
;
; Makes a screen of 32 x 32 pixels in RAM, and a graphics device for it. FROVIDEO uses it if no
; video card operates. Thus QuickDraw has a place to draw to, and the machine starts without a
; screen.
;
; Out:   the variables of the screen, as in RDVIDPARAM and INITVIDDEFLT, but not VideoInfoOK
; Uses:  D0-D2, A0, A1
; Apple: OS/StartMgr/StartInit.a:3957-4046
;---------------------------------------------------------------------------------------------------
INITDUMMYSCREEN:
        MOVEQ     #$20,D0                       ; 32 rows and 32 pixels in a row
        MOVE.W    D0,ColLines
        MOVE.W    D0,RowBits
        MOVEQ     #4,D1                         ; 4 bytes in a row
        MOVE.W    D1,ScreenRow
        MOVE.W    D1,CRSRROW
        MULU.W    D1,D0                         ; 128 bytes
        MOVE.L    D0,ScreenBytes
        _NewPtr
        MOVE.L    A0,ScrnBase
        MOVE.L    A0,IconTLAddr
        MOVE.L    A0,CRSRBASE
        MOVEQ     #$48,D0                       ; 72 pixels per inch
        MOVE.W    D0,ScrHRes
        MOVE.W    D0,ScrVRes
        CLR.L     -(SP)                         ; space for the result of _NewGDevice
        CLR.W     -(SP)                         ; argument: no driver
        MOVEQ     #-1,D0                        ; argument: mode -1, thus _NewGDevice does not ask a driver for the data
        MOVE.L    D0,-(SP)
        _NewGDevice
        MOVEA.L   (SP)+,A0
        MOVE.L    A0,TheGDevice
        MOVE.L    A0,DeviceList
        MOVE.L    A0,MainDevice
        MOVE.L    A0,SrcDevice
        MOVE.L    A0,CrsrDevice
        MOVEA.L   (A0),A1                       ; A1 = the device
        ; The flags screenActive, noDriver, screenDevice, allInit, mainScreen and ramInit.
        MOVE.W    #-$400,gdFlags(A1)
        MOVE.W    #4,gdResPref(A1)
        MOVEA.L   gdPMap(A1),A0                 ; A0 = the pixel map of the device
        MOVEA.L   (A0),A0
        MOVE.L    ScrnBase,pmBaseAddr(A0)
        MOVE.W    ScreenRow,pmRowBytes(A0)
        MOVEQ     #$20,D0
        MOVE.W    D0,pmBounds+right(A0)
        MOVE.W    D0,pmBounds+bottom(A0)
        MOVE.W    D0,gdRect+right(A1)
        MOVE.W    D0,gdRect+bottom(A1)
        MOVEQ     #$48,D0
        SWAP      D0                            ; a Fixed number: 72.0
        MOVE.L    D0,pmHRes(A0)
        MOVE.L    D0,pmVRes(A0)
        MOVEQ     #1,D0                         ; 1 bit for each pixel
        MOVE.W    D0,pmPixelSize(A0)
        MOVE.W    D0,pmCmpCount(A0)
        MOVE.W    D0,pmCmpSize(A0)
        ; The color table has 2 entries: 0 = white, 1 = black.
        MOVEA.L   pmTable(A0),A0
        MOVEA.L   (A0),A0
        MOVEQ     #1,D1
        MOVE.L    D1,(A0)+                      ; ctSeed
        MOVE.L    D1,(A0)+                      ; ctFlags = 0, ctSize = 1: 2 entries
        CLR.W     (A0)+                         ; entry 0: the value 0
        MOVEQ     #-1,D0
        MOVE.L    D0,(A0)+                      ; white
        MOVE.W    D0,(A0)+
        SWAP      D1
        MOVE.L    D1,(A0)+                      ; entry 1: the value 1, and red = 0
        CLR.L     (A0)+                         ; green = 0 and blue = 0
        RTS
