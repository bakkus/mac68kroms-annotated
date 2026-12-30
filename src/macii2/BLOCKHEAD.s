; BLOCKHEAD.s
; The trap _NewGDevice: makes a graphics device with all its blocks in the system heap
; $018DA2-$018E3C
;
; This introduction is about the 14 files from BLOCKHEAD.s to GETDEVPIX.s.
;
; The Macintosh II can have a video card in each slot. The screens can have different sizes, depths
; and colors. Color QuickDraw has a record for each screen, the GDevice (graphics device). The first
; QuickDraw has no such record, because it has one screen with 1 bit for each pixel. These files
; make these records. They put a card into a video mode, and they give the devices to programs.
; INITVIDDEFLT, INITDUMMYSCREEN and ADDVIDDEVICE call _NewGDevice at the start-up. InitGraf calls
; CHECKDEVICES.
;
; NEW IDEAS. The first QuickDraw does not have these:
;
;     depth            the number of bits for each pixel: 1, 2, 4 or 8
;     color table      a list of colors. Each color has red, green and blue, with 16 bits each. The
;                      value of a pixel is the number of an entry in this list.
;     pixel map        a bitmap with more fields. They tell the depth and the color table
;                      (OPENCPORT.s).
;     inverse table    the color table in the other direction: it gives the pixel value for a color
;                      (UPDATEPIXMAP.s).
;     video mode       a number that selects a depth of the card. Mode $80 has 1 bit
;
; THE RECORD. A GDevice has 62 bytes. Its block and those of its tables are in the system heap.
;
;     0       gdRefNum, the reference number of the video driver
;     2       gdID, a number that a program selects for itself. SETENTRIES writes it as the owner of
;             a color.
;     4       gdType: 0 = the driver can change the colors of the card, 1 = it cannot,
;             2 = the pixel is a color, and not the number of an entry.
;     6       gdITable, the inverse table.
;     $A      gdResPref, how many bits of each color the inverse table uses. The code here uses 4.
;     $C      gdSearchProc, and gdCompProc at $10: 2 lists of procedures of programs. They find the
;             pixel value for a color, and the opposite of a color.
;     $14     gdFlags, below
;     $16     gdPMap, the pixel map of the screen
;     $1E     gdNextGD, the next device in the list, or 0.
;     $22     gdRect, the position of the screen in global coordinates
;     $2A     gdMode, the video mode.
;     $2E     gdCCBytes, gdCCDepth, gdCCXData and gdCCXMask: the row size, the depth, the image and
;             the mask of the cursor for this screen (CRSRCORE.s).
;
;     gdFlags, bit 0     1 = color, 0 = gray
;             bit 10     ramInit: gdRect is correct. If it is 0, the rectangle of the card is.
;             bit 11     mainScreen: the screen with the menu bar.
;             bit 12     allInit: CHECKDEVICES has no work. The code tests it only in the first
;                        device of the list.
;             bit 13     screenDevice: the device is a screen
;             bit 14     noDriver: the device has no driver
;             bit 15     screenActive: the screen is in use
;
; THE DEVICE LIST. Low memory has the handles of these devices:
;
;     DeviceList    the first device. Its gdNextGD has the second one
;     MainDevice    the screen with the menu bar
;     TheGDevice    the current device. Color QuickDraw changes colors to pixels with its tables,
;                   also if the port is not on a screen.
;     SrcDevice     the current device for the source of a copy (_CopyBits)
;     CrsrDevice    the screen with the cursor
;
; A shape can touch 2 screens. STDDEVLOOP and DEVLOOP (StdBits.s) then go through the list. They
; draw one time for each active screen that the shape touches, with this screen as TheGDevice.
;
; HOW A DEVICE STARTS. _NewGDevice makes the blocks and calls INITGDEVICE. The mode -1 is for a
; device without a driver, and the caller then fills in the record. For a new mode, INITGDEVICE does
; these steps:
;
;     1. GETDEVPIXMAP reads the data of the mode from the declaration ROM of the card, and writes it
;        into the pixel map. The colors come from the resource 'clut' with the depth as its ID,
;        if gdType is not 2.
;     2. 3 calls of the driver change the mode, fill the screen with gray, and select color or gray.
;     3. If the driver can change the colors of the card, one more call gives it the color table.
;     4. _MakeITable makes the inverse table, but not if gdType is 2.
;
; At the end, also if the mode is not new, it makes gdRect equal to the rectangle of the pixel map,
; or the opposite. The flag ramInit selects the direction. The caller gets no error of the driver.
;
; THE CHOICES OF THE USER. The resource 'scrn' 0 of the System file has the mode, the flags, the
; colors and the position of each screen. CHECKDEVICES compares it with the video cards. If each
; card is in its slot, the routine starts all devices again with these values. If not, the devices
; do not change. The flag allInit prevents this work before the drivers of all cards are open, and
; also a second time. In this ROM, a second screen gets the flag screenActive only from this
; resource, or from a program that calls _SetDeviceAttribute.
;
; FAULTS. NEWGDEVICE has a fault.

;---------------------------------------------------------------------------------------------------
; NEWGDEVICE                                                                                $018DA2
;
; The trap _NewGDevice: makes a graphics device with all its blocks in the system heap, and lets
; _InitGDevice fill it in for a driver and a video mode. The handles of the device and of its pixel
; map stay locked.
;
; The name in Apple's map is that of the end of the Font Manager, which is the same address. The
; routine is NewGDevice in Apple's source.
;
; FUNCTION NewGDevice(refNum: INTEGER; mode: LONGINT): GDHandle
;
; There are 2 faults after a memory error. The result is not 0: it is the handle of a device whose
; blocks the routine disposed of. If the first _ResrvMem fails, A2 has no value of this routine, and
; DISPOSGDHANDLES uses the A2 of the caller as a device.
;
; Map:   NEWGDEVICE and BLOCKHEAD, and FMGREND, the end label of the module before
; In:    4(SP).L  the video mode. -1 = no driver: the device stays empty, and the caller fills it in
;        8(SP).W  the reference number of the driver, which is open
; Out:   (SP).L  the handle of the device
; Uses:  D0-D2, A0, A1, and what ResErrProc changes
; Apple: QuickDraw/GDevice.a:137-222. There a card without color stays a device without color
; Doc:   Inside Macintosh V-122
;---------------------------------------------------------------------------------------------------
NEWGDEVICE:
BLOCKHEAD:
        LINK.W    A6,#0
        MOVEM.L   A2-A3,-(SP)
        CLR.L     ngdResult(A6)                 ; no device
        MOVE.L    TheZone,-(SP)
        MOVE.L    SysZone,TheZone               ; all blocks go into the system heap
        MOVEQ     #gdRec,D0                     ; make space at the low end of the heap
        _ResrvMem                               ; it does not move, thus it must not divide the heap
        BNE.S     NEWGDEVICE.NOMEM              ; fault: A2 has no value yet
        MOVEQ     #gdRec,D0
        _NewHandleClear                         ; an error here has no test
        _HLock
        MOVEA.L   A0,A2                         ; A2 = the handle of the device, A3 = its address
        MOVEA.L   (A2),A3
        MOVEQ     #2,D0                         ; the inverse table, 2 bytes at first
        _NewHandleClear
        BNE.S     NEWGDEVICE.NOMEM
        MOVE.L    A0,gdITable(A3)
        MOVEQ     #2,D0                         ; the data of a color cursor for the depth of this device
        _NewHandleClear
        BNE.S     NEWGDEVICE.NOMEM
        MOVE.L    A0,gdCCXData(A3)
        MOVEQ     #2,D0                         ; and its mask
        _NewHandleClear
        BNE.S     NEWGDEVICE.NOMEM
        MOVE.L    A0,gdCCXMask(A3)
        MOVEQ     #CCSAVEREC,D0                 ; more than the pixel map needs, $32 bytes
        _ResrvMem
        BNE.S     NEWGDEVICE.NOMEM
        CLR.L     -(SP)                         ; space for the result
        JSR       OPENPIXMAP(PC)                ; an empty pixel map with a color table
        MOVE.L    (SP),gdPMap(A3)
        MOVEA.L   (SP)+,A0
        _HLock
        MOVE.L    ngdMode(A6),D0
        CMPI.L    #-1,D0
        BEQ.S     NEWGDEVICE.DONE               ; no driver
        ; The mode with 1 bit for each pixel is black and white. All other modes get the color flag.
        CMPI.W    #oneBitMode,D0
        BEQ.S     NEWGDEVICE.Mono
        BSET      #gdDevType,gdFlags+1(A3)      ; 1 = color
NEWGDEVICE.Mono:
        MOVE.W    ngdRefNum(A6),-(SP)           ; each mode
        MOVE.L    ngdMode(A6),-(SP)
        MOVE.L    A2,-(SP)
        JSR       ([$16B8.W,ZA0,ZA0.W])         ; _InitGDevice
NEWGDEVICE.DONE:
        MOVE.L    (SP)+,TheZone                 ; the heap zone of the caller
        MOVE.L    A2,ngdResult(A6)              ; also after an error
        MOVEM.L   (SP)+,A2-A3
        UNLK      A6
        RTD       #6
NEWGDEVICE.NOMEM:
        MOVE.L    A2,-(SP)
        JSR       DISPOSGDHANDLES(PC)
        BRA.S     NEWGDEVICE.DONE
