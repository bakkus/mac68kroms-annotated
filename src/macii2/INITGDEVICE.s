; INITGDEVICE.s
; The trap _InitGDevice: puts a video device into a mode, and fills in its record for this mode
; $018E84-$018FC0
;
; The start of BLOCKHEAD.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; INITGDEVICE                                                                               $018E84
;
; The trap _InitGDevice: puts a video device into a mode, and fills in its record for this mode. The
; data of the mode comes from the declaration ROM of the card. Then the driver gets the mode, a gray
; screen, and the choice between color and gray. If gdType is 0, it also gets the color table. If
; gdType is not 2, the device then gets a new inverse table: the pixel value for each color.
;
; If the mode is the same as before, the driver gets no call. Thus a new value of the flag gdDevType
; does not reach the card. In Apple's later source the call for color or gray comes also in this
; case.
;
; PROCEDURE InitGDevice(refNum: INTEGER; mode: LONGINT; gdh: GDHandle)
;
; In:    4(SP).L  the handle of the device
;        8(SP).L  the video mode. -1 = no driver: only the reference number, the mode and the
;                 rectangle change
;        12(SP).W  the reference number of the driver
;        gdDevType of the device  1 = color, 0 = gray
;        ramInit of the device  1 = gdRect is right, 0 = the rectangle of the card is right
; Out:   none. The routine does not examine the errors of the driver
; Uses:  D0-D2, A0, A1, and what ResErrProc changes
; Apple: QuickDraw/GDevice.a:311-605. That routine also corrects the ports, the cursor and the
;        palettes
; Doc:   Inside Macintosh V-123
;---------------------------------------------------------------------------------------------------
INITGDEVICE:
        LINK.W    A6,#-$54
        MOVEM.L   A2-A3,-(SP)
        MOVEA.L   igdDevice(A6),A0
        _HGetState
        MOVE.W    D0,igdDevState(A6)
        _HLock
        MOVEA.L   (A0),A2                       ; A2 = the device
        MOVEA.L   gdPMap(A2),A0
        _HGetState
        MOVE.W    D0,igdMapState(A6)
        _HLock
        MOVEA.L   (A0),A3                       ; A3 = its pixel map
        MOVE.L    TheGDevice,igdOldDevice(A6)
        MOVE.W    igdRefNum(A6),gdRefNum(A2)
        MOVE.L    igdMode(A6),D0
        CMP.L     gdMode(A2),D0
        BEQ.W     INITGDEVICE.ModeOK            ; the device has this mode
        MOVE.L    D0,gdMode(A2)
        NOT.L     D0                            ; -1 becomes 0
        BEQ.W     INITGDEVICE.ModeOK            ; no driver
        CLR.W     gdCCDepth(A2)                 ; the cursor data is not good for the new depth
        ; Fill in the pixel map from the declaration ROM.
        MOVE.W    igdRefNum(A6),-(SP)
        MOVE.L    igdMode(A6),-(SP)
        MOVE.L    gdPMap(A2),-(SP)
        PEA       gdType(A2)                    ; the routine writes the type here
        JSR       GETDEVPIXMAP(PC)
        ; Change the card to the new mode.
        LEA       igdParams(A6),A0              ; A0 = the parameter block
        CLR.L     ioCompletion(A0)
        CLR.W     ioVRefNum(A0)
        MOVE.W    igdRefNum(A6),ioRefNum(A0)
        MOVE.W    #cscSetMode,csCode(A0)
        LEA       igdVideo(A6),A1               ; A1 = the data for the driver
        MOVE.L    A1,csParam(A0)
        MOVE.L    igdMode(A6),D0
        MOVE.W    D0,csMode(A1)
        CLR.W     csPage(A1)                    ; the first page of the screen RAM
        CLR.L     csData(A1)
        _Control  +$200                         ; at once, not in a queue
        MOVE.W    #cscGrayPage,csCode(A0)       ; fill the page with gray
        _Control  +$200
        ; Tell the card to show colors, or only their brightness. The driver has the opposite value
        ; of the flag: 1 = gray.
INITGDEVICE.GrayOrColor:
        MOVE.W    gdFlags(A2),D0
        NOT.W     D0
        ANDI.W    #1,D0                         ; only gdDevType
        MOVE.B    D0,csMode(A1)
        MOVE.W    #cscSetGray,csCode(A0)
        _Control  +$200
        CMPI.W    #clutType,gdType(A2)
        BNE.S     INITGDEVICE.NoTbl             ; the card has no color table that the driver can change
        ; Give the color table of the pixel map to the card.
        MOVEA.L   pmTable(A3),A0
        _HLock
        LEA       igdVideo(A6),A1
        MOVEA.L   (A0),A0
        CLR.W     csStart(A1)                   ; from entry 0
        MOVE.W    ctSize(A0),csCount(A1)        ; the number of entries - 1
        LEA       ctTable(A0),A0                ; the first entry
        MOVE.L    A0,csTable(A1)
        LEA       igdParams(A6),A0
        MOVE.W    #cscSetEntries,csCode(A0)
        MOVE.L    A1,csParam(A0)
        _Control  +$200
        MOVEA.L   pmTable(A3),A0
        _HUnlock
INITGDEVICE.NoTbl:
        CMPI.W    #directType,gdType(A2)
        BEQ.S     INITGDEVICE.ModeOK            ; a pixel is a color, not a number of an entry: no inverse table
        MOVE.L    pmTable(A3),-(SP)
        MOVE.L    gdITable(A2),-(SP)
        MOVEQ     #4,D0                         ; the table looks at the 4 high bits of red, green and blue
        MOVE.W    D0,gdResPref(A2)
        MOVE.W    D0,-(SP)
        JSR       ([$16E4.W,ZA0,ZA0.W])         ; _MakeITable
        ; The device and its pixel map must have the same rectangle, in global coordinates. If the
        ; user selected a place for the screen, the rectangle of the device is right. If not, that
        ; of the card is right.
INITGDEVICE.ModeOK:
        LEA       bounds(A3),A0                 ; from the pixel map
        LEA       gdRect(A2),A1                 ; to the device
        MOVE.W    gdFlags(A2),D0
        BTST      #ramInit,D0
        BEQ.S     INITGDEVICE.BndsOK
        EXG       A0,A1                         ; the other direction
INITGDEVICE.BndsOK:
        MOVE.L    (A0)+,(A1)+                   ; top and left
        MOVE.L    (A0)+,(A1)+                   ; bottom and right
        MOVE.L    igdOldDevice(A6),TheGDevice
        MOVEA.L   gdPMap(A2),A0
        MOVE.W    igdMapState(A6),D0
        _HSetState
        MOVEA.L   igdDevice(A6),A0
        MOVE.W    igdDevState(A6),D0
        _HSetState
        MOVEM.L   (SP)+,A2-A3
        UNLK      A6
        RTD       #$A
