; CHECKDEVICES.s
; Puts all screens in the state that the user selected in the Control Panel
; $019142-$01943E
;
; The start of BLOCKHEAD.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; CHECKDEVICES                                                                              $019142
;
; Puts all screens in the state that the user selected in the Control Panel. This is the resource
; 'scrn' 0 of the System file: the mode, the colors and the place of each screen. InitGraf calls the
; routine. The flag allInit of the first device lets it do its work only one time.
;
; The resource must agree with the video cards of the machine, in the same order. If one card is new
; or in a different slot, the routine changes nothing.
;
;     count.W            number of screens. Then for each screen:
;     hardware.W         spDrvrHW of the card
;     slot.W
;     dCtlDevBase.L
;     mode.W             the video mode
;     flagMask.W         the bits of gdFlags that stay
;     flags.W            the bits of gdFlags to set
;     clut.W             ID of a color table, -1 = the standard table of the depth
;     gama.W             ID of a gamma table, -1 = the driver keeps its default
;     rect               the screen in global coordinates, 8 bytes
;     controls.W         number of driver calls. Then for each call:
;         csCode.W, size.W, and the data
;
; In:    DeviceList   the devices from the start of the system
; Out:   MainDevice, TheGDevice, SrcDevice, ScrnBase   the screen with the menu bar
;        Mouse, MTemp, RawMouse   the mouse at the same place of its screen
; Uses:  D0-D2, A0, A1, and what ResErrProc changes
; Apple: QuickDraw/GDevice.a:833-1336
; Doc:   Inside Macintosh V-121
;---------------------------------------------------------------------------------------------------
CHECKDEVICES:
        LINK.W    A6,#-$88
        MOVEM.L   D6-D7/A2-A4,-(SP)
        MOVEA.L   DeviceList,A0
        MOVEA.L   (A0),A0                       ; the first device
        MOVE.W    gdFlags(A0),D0
        BTST      #allInit,D0
        BNE.W     CHECKDEVICES.exit             ; the work is done
        CLR.L     -(SP)                         ; space for the result
        MOVE.L    #'scrn',-(SP)
        CLR.W     -(SP)                         ; ID 0
        JSR       ([$1480.W,ZA0,ZA0.W])         ; _GetResource
        MOVE.L    (SP)+,D0
        BEQ.W     CHECKDEVICES.exit             ; no such resource, or it did not load: the screens stay as they are
        MOVEA.L   DeviceList,A0
        MOVEA.L   (A0),A0
        BSET      #allInit,gdFlags(A0)          ; not again, also if the resource is bad
        MOVE.L    D0,-(SP)                      ; argument for _ReleaseResource at the end
        MOVEA.L   D0,A0
        _HLock
        MOVEA.L   (A0),A4                       ; A4 = the data
        MOVE.L    A4,ckdStart(A6)
        MOVE.W    (A4)+,D7                      ; D7 = the number of screens
        ; Step 1: compare the resource with the machine. The Slot Manager gives one video card after
        ;         the other.
        LEA       ckdSlotBlock(A6),A0
        MOVE.L    #catDisplay<<16+typVideo,spCategory(A0) ; and spCType
        MOVE.W    #drSwApple,spDrvrSW(A0)       ; with the driver calls of Apple
        MOVE.B    #1,spTBMask(A0)               ; each spDrvrHW is good
        CLR.B     spSlot(A0)                    ; from the first slot
        CLR.B     spId(A0)
        CLR.B     spExtDev(A0)
CHECKDEVICES.nextCard:
        LEA       ckdSlotBlock(A6),A0
        MOVEQ     #sNextTypeSRsrc,D0
        _SlotManager
        BEQ.S     CHECKDEVICES.card
        TST.W     D7                            ; no more cards: all screens of the resource must have one
        BEQ.S     CHECKDEVICES.good
CHECKDEVICES.bad:
        BRA.W     CHECKDEVICES.release
CHECKDEVICES.card:
        MOVE.W    (A4)+,D0                      ; the kind of card in the resource
        CMP.W     spDrvrHW(A0),D0               ; the same card?
        BNE.S     CHECKDEVICES.bad
        MOVE.W    (A4)+,D0
        CMP.B     spSlot(A0),D0                 ; in the same slot?
        BNE.S     CHECKDEVICES.bad
        MOVE.W    spRefNum(A0),D0
        NOT.W     D0                            ; the number in the unit table
        ASL.W     #2,D0
        MOVEA.L   UTableBase,A1
        MOVEA.L   0(A1,D0.W),A3                 ; the handle of the DCE
        MOVEA.L   (A3),A1                       ; the DCE
        MOVE.L    dCtlDevBase(A1),D0
        CMP.L     (A4)+,D0
        BNE.S     CHECKDEVICES.bad
        MOVEA.L   DeviceList,A3                 ; is there a device for this driver?
        MOVE.W    spRefNum(A0),D1
CHECKDEVICES.nextDevice:
        MOVEA.L   (A3),A1
        CMP.W     gdRefNum(A1),D1
        BEQ.S     CHECKDEVICES.matches
        MOVE.L    gdNextGD(A1),D0
        MOVEA.L   D0,A3
        BNE.S     CHECKDEVICES.nextDevice       ; MOVEA does not change the condition codes
        BRA.S     CHECKDEVICES.bad
CHECKDEVICES.matches:
        ADDA.W    #$12,A4                       ; go after the rectangle
        MOVE.W    (A4)+,D0                      ; number of driver calls
        BRA.S     CHECKDEVICES.skipCalls
CHECKDEVICES.skipCall:
        MOVE.L    (A4)+,D1                      ; code and size. Only the size counts below
        ADDA.W    D1,A4
CHECKDEVICES.skipCalls:
        DBF       D0,CHECKDEVICES.skipCall
        SUBQ.W    #1,D7                         ; one screen of the resource is good
        BMI.S     CHECKDEVICES.bad              ; there are more cards than screens
        BRA.S     CHECKDEVICES.nextCard
        ; Step 2: remove the cursor. The mouse gets the coordinates of its screen, because this
        ;         screen can get a different place.
CHECKDEVICES.good:
        JSR       ([$F48.W,ZA0,ZA0.W])          ; _HideCursor
        MOVE.B    #1,CrsrBusy                   ; the interrupt routine does not touch the cursor
        MOVEA.L   CrsrDevice,A0
        MOVEA.L   (A0),A0
        MOVE.L    gdRect(A0),D0                 ; top and left
        SUB.W     D0,Mouse+h
        SWAP      D0
        SUB.W     D0,Mouse                      ; the vertical part
        MOVE.L    Mouse,MTemp
        MOVE.L    Mouse,RawMouse
        ; Step 3: go through the resource again and put each screen in its state. D7 counts the
        ;         screens, A3 = the device.
        MOVEA.L   ckdStart(A6),A4
        MOVE.W    (A4)+,D7
        SUBQ.W    #1,D7
CHECKDEVICES.nextScreen:
        LEA       ckdSlotBlock(A6),A0
        MOVE.L    #catDisplay<<16+typVideo,spCategory(A0)
        MOVE.W    #drSwApple,spDrvrSW(A0)
        MOVE.W    (A4)+,spDrvrHW(A0)            ; this card
        CLR.B     spTBMask(A0)                  ; all 4 words must agree
        MOVE.W    (A4)+,D0
        MOVE.B    D0,spSlot(A0)
        CLR.B     spId(A0)
        CLR.B     spExtDev(A0)
        MOVEQ     #sNextTypeSRsrc,D0
        _SlotManager
        BNE.W     CHECKDEVICES.bad              ; not possible after step 1. The cursor stays hidden in this case
        MOVE.W    spRefNum(A0),D1               ; D1 = the driver
        MOVEA.L   DeviceList,A3
CHECKDEVICES.findDevice:
        MOVEA.L   (A3),A0
        CMP.W     gdRefNum(A0),D1
        BEQ.S     CHECKDEVICES.found
        MOVE.L    gdNextGD(A0),D0
        MOVEA.L   D0,A3
        BNE.S     CHECKDEVICES.findDevice
        BRA.W     CHECKDEVICES.bad
CHECKDEVICES.found:
        MOVE.L    (A4)+,D0                      ; go after dCtlDevBase. A4 is now at the mode
        MOVEA.L   (A3),A1
        MOVE.W    gdFlags(A1),D0
        AND.W     2(A4),D0                      ; the mask
        OR.W      4(A4),D0                      ; the new bits
        BSET      #ramInit,D0                   ; the rectangle below comes from the user
        BSET      #screenDevice,D0
        MOVE.W    D0,gdFlags(A1)
        MOVE.W    gdFlags(A1),D0
        BTST      #mainScreen,D0                ; the screen with the menu bar
        BEQ.S     CHECKDEVICES.init
        MOVE.L    A3,MainDevice
        MOVE.L    A3,TheGDevice
        MOVE.L    A3,SrcDevice
        MOVEA.L   (A3),A0
        MOVEA.L   gdPMap(A0),A0
        MOVEA.L   (A0),A0
        MOVE.L    pmBaseAddr(A0),D0
        MOVE.L    D0,ScrnBase
CHECKDEVICES.init:
        MOVE.W    D1,-(SP)                      ; the driver
        ; These 2 pushes make the long argument with the mode: the last one is its high word.
        MOVE.W    (A4)+,-(SP)
        CLR.W     -(SP)
        MOVE.L    A3,-(SP)
        JSR       ([$16B8.W,ZA0,ZA0.W])         ; _InitGDevice
        ADDQ.W    #4,A4                         ; the mask and the flags
        MOVE.W    (A4)+,D0                      ; the color table
        CMPI.W    #-1,D0
        BEQ.S     CHECKDEVICES.gamma            ; -1: the standard table of this depth
        CLR.L     -(SP)                         ; space for the result
        MOVE.W    D0,-(SP)
        JSR       ([$1660.W,ZA0,ZA0.W])         ; _GetCTable
        MOVE.L    (SP)+,D0
        BEQ.S     CHECKDEVICES.gamma            ; no such resource, or no memory
        ; Copy the table into that of the pixel map. The handle of that table stays on the stack for
        ; the steps below.
        MOVEA.L   (A3),A0
        MOVEA.L   gdPMap(A0),A0
        MOVEA.L   (A0),A0
        MOVE.L    pmTable(A0),-(SP)             ; argument for _MakeITable
        MOVE.L    D0,-(SP)                      ; argument for _DisposCTable
        MOVE.L    D0,-(SP)                      ; from the new table
        MOVE.L    pmTable(A0),-(SP)             ; to the table of the pixel map
        JSR       ([$1A14.W,ZA0,ZA0.W])         ; trap $AB05: COPYHANDLE
        JSR       ([$1690.W,ZA0,ZA0.W])         ; _DisposCTable
        MOVEA.L   (SP),A0                       ; the table of the pixel map
        _HLock
        LEA       ckdVideo(A6),A1               ; give it to the driver
        MOVEA.L   (A0),A0
        CLR.W     csStart(A1)
        MOVE.W    ctSize(A0),csCount(A1)        ; the number of entries - 1
        LEA       ctTable(A0),A0
        MOVE.L    A0,csTable(A1)
        LEA       ckdParams(A6),A0
        MOVE.L    A1,csParam(A0)
        MOVE.W    #cscSetEntries,csCode(A0)
        CLR.L     ioCompletion(A0)
        CLR.W     ioVRefNum(A0)
        MOVEA.L   (A3),A1
        MOVE.W    gdRefNum(A1),ioRefNum(A0)
        _Control  +$200                         ; at once, not in a queue
        MOVEA.L   (SP),A0
        _HUnlock
        MOVEA.L   (A3),A1
        MOVE.L    gdITable(A1),-(SP)
        MOVEQ     #4,D0                         ; 4 bits of each color
        MOVE.W    D0,gdResPref(A1)
        MOVE.W    D0,-(SP)
        JSR       ([$16E4.W,ZA0,ZA0.W])         ; _MakeITable
        ; The gamma table corrects the brightness of the colors.
CHECKDEVICES.gamma:
        MOVE.W    (A4)+,D0
        CMPI.W    #-1,D0
        BEQ.S     CHECKDEVICES.place            ; -1: none
        CLR.L     -(SP)                         ; space for the result
        MOVE.L    #'gama',-(SP)
        MOVE.W    D0,-(SP)
        JSR       ([$1480.W,ZA0,ZA0.W])         ; _GetResource
        MOVE.L    (SP)+,D0
        BEQ.S     CHECKDEVICES.place            ; no such resource, or it did not load
        MOVE.L    D0,-(SP)                      ; argument for _ReleaseResource
        MOVEA.L   (SP),A0
        _HLock
        LEA       ckdVideo(A6),A1
        MOVE.L    (A0),csGTable(A1)             ; the address of the table
        LEA       ckdParams(A6),A0
        MOVE.L    A1,csParam(A0)
        MOVE.W    #cscSetGamma,csCode(A0)
        CLR.L     ioCompletion(A0)
        CLR.W     ioVRefNum(A0)
        MOVEA.L   (A3),A1
        MOVE.W    gdRefNum(A1),ioRefNum(A0)
        _Control  +$200
        MOVEA.L   (SP),A0
        _HUnlock
        JSR       ([$148C.W,ZA0,ZA0.W])         ; _ReleaseResource
        ; The place of the screen goes into the device and into its pixel map.
CHECKDEVICES.place:
        MOVEA.L   (A3),A0
        MOVEA.L   gdPMap(A0),A1
        MOVEA.L   (A1),A1
        ADDQ.W    #pmBounds,A1
        LEA       gdRect(A0),A0
        MOVE.L    (A4)+,D0                      ; top and left
        MOVE.L    D0,(A1)+
        MOVE.L    D0,(A0)+
        MOVE.L    (A4),(A1)                     ; bottom and right
        MOVE.L    (A4)+,(A0)+
        MOVE.W    (A4)+,D6                      ; D6 = the number of driver calls
        BRA.S     CHECKDEVICES.nextCall
        ; Send the driver calls that the resource has for this card.
CHECKDEVICES.call:
        LEA       ckdParams(A6),A0
        LEA       4(A4),A1                      ; the data, after the code and the size
        MOVE.L    A1,csParam(A0)
        MOVE.W    (A4)+,csCode(A0)
        CLR.L     ioCompletion(A0)
        CLR.W     ioVRefNum(A0)
        MOVEA.L   (A3),A1
        MOVE.W    gdRefNum(A1),ioRefNum(A0)
        _Control  +$200
        MOVE.W    (A4)+,D0                      ; the size
        ADDA.W    D0,A4
CHECKDEVICES.nextCall:
        DBF       D6,CHECKDEVICES.call
        DBF       D7,CHECKDEVICES.nextScreen
        ; Step 4: the mouse gets global coordinates again, and the cursor comes back.
        MOVEA.L   CrsrDevice,A0
        MOVEA.L   (A0),A0
        MOVE.L    gdRect(A0),D0
        ADD.W     D0,Mouse+h
        SWAP      D0
        ADD.W     D0,Mouse
        MOVE.L    Mouse,MTemp
        MOVE.L    Mouse,RawMouse
        CLR.B     CrsrBusy
        JSR       ([$F4C.W,ZA0,ZA0.W])          ; _ShowCursor
CHECKDEVICES.release:
        JSR       ([$148C.W,ZA0,ZA0.W])         ; _ReleaseResource. Its argument is on the stack
CHECKDEVICES.exit:
        MOVEM.L   (SP)+,D6-D7/A2-A4
        UNLK      A6
        RTS
