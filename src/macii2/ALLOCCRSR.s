; ALLOCCRSR.s
; Makes the cursor record at the first call, and the memory for the expanded cursor of each active
; screen
; $01B352-$01B4BA
;
; The start of CRSRCORE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; ALLOCCRSR                                                                                 $01B352
;
; Makes the cursor record at the first call, and the memory for the expanded cursor of each active
; screen. Then it draws the cursor, if CrsrState is 0. The trap AllocCursor calls it, for example
; after a change of the depth or of the screens.
;
; The parts of the cursor record are in ColorEqu.a:366-379. It has the form of a PixPat in its first
; fields, thus PATCONVERT can expand its colors. The blocks that the interrupt routine uses have a
; lock. CCDATA has none.
;
; The expanded image and the mask get 256 bytes each: 16 rows of 16 pixels with 8 bits. Thus this
; ROM has no cursor for a screen with more than 8 bits. ShowCursor_CRSRCORE expands a cursor without
; color, and each cursor on a screen with 1 or 2 bits.
;
; In:    A5.L  the pointer to the QuickDraw globals is at (A5). Only the first call uses it
;              JAllocCrsr in low memory points here
; Out:   CrsrPtr  handle to the cursor record
;        the variables that SETCRSRDATA sets
; Uses:  none
; Apple: QuickDraw/CCrsrCore.a:973-1122
; Map:   ALLOCCRSR
;---------------------------------------------------------------------------------------------------
ALLOCCRSR:
        MOVEM.L   D0-D6/A0-A4/A6,-(SP)
        MOVE.L    TheZone,-(SP)
        MOVE.L    SysZone,TheZone               ; all blocks go into the system heap
        JSR       ([$F48.W,ZA0,ZA0.W])          ; _HideCursor. It does nothing if there is no cursor record
        MOVE.B    #1,CrsrBusy                   ; CrsrVBLTask must not touch the cursor
        MOVE.L    CrsrPtr,D0
        CMP.L     MinusOne,D0
        BNE.S     ALLOCCRSR.MAINOK              ; not the first call
        ; The first call: make the cursor record.
        MOVEQ     #CCSAVEREC,D1
        BSR.W     GETLOWHANDLE
        MOVE.L    A0,CrsrPtr
        MOVEA.L   (A0),A4                       ; A4 = the cursor record
        MOVEQ     #pmRec,D0                     ; the PixMap stays locked, thus put it low in the heap
        _ResrvMem
        CLR.L     -(SP)
        JSR       ([$160C.W,ZA0,ZA0.W])         ; _NewPixMap
        MOVEA.L   (SP)+,A0
        MOVE.L    A0,CCMAP(A4)
        _HLock
        MOVEQ     #2,D0                         ; 2 bytes: COPYHANDLE gives it the correct size
        JSR       RNEWHANDLE(PC)
        MOVE.L    A0,CCDATA(A4)
        ; The buffer for the saved bits. The largest area is 16 rows of 5 longs = 320 bytes. The
        ; reason for 624 bytes is not known.
        MOVE.L    #$270,D1
        BSR.W     GETLOWHANDLE
        MOVE.L    A0,CCSAVE(A4)
        MOVE.W    #oldCrsrPat-$10000,(A4)       ; a cursor without color
        CLR.W     CCDEPTH(A4)                   ; not expanded
        MOVEA.L   (A5),A0                       ; the QuickDraw globals of the program
        LEA       arrow(A0),A0
        LEA       TheCrsr,A1
        MOVEQ     #$10,D0                       ; 17 longs: image, mask and hot spot
ALLOCCRSR.copyArrow:
        MOVE.L    (A0)+,(A1)+
        DBF       D0,ALLOCCRSR.copyArrow
        ; For each active screen: make the buffers if necessary, and expand a color cursor.
ALLOCCRSR.MAINOK:
        MOVEA.L   CrsrPtr,A4
        MOVEA.L   (A4),A4                       ; A4 = the cursor record
        MOVE.L    DeviceList,D4                 ; D4 = the handle to the device
        MOVEA.L   D4,A6
ALLOCCRSR.NXTDEVICE:
        MOVEA.L   (A6),A6                       ; A6 = the device record, a locked block
        TST.W     gdFlags(A6)
        BPL.W     ALLOCCRSR.CHKNEXT             ; not active
        TST.W     gdCCDepth(A6)
        BNE.S     ALLOCCRSR.DOEXPAND            ; it has an expanded cursor, thus also its buffers
        MOVEA.L   gdCCXData(A6),A0
        _DisposHandle
        MOVE.L    #$100,D1                      ; 16 rows * 16 bytes
        BSR.W     GETLOWHANDLE
        MOVE.L    A0,gdCCXData(A6)
        MOVEA.L   gdCCXMask(A6),A0
        _DisposHandle
        BSR.W     GETLOWHANDLE                  ; D1 still has the size
        MOVE.L    A0,gdCCXMask(A6)
ALLOCCRSR.DOEXPAND:
        MOVEA.L   gdPMap(A6),A0
        MOVEA.L   (A0),A0
        MOVE.W    pixelSize(A0),D3              ; D3 = the depth of the screen
        CMP.W     gdCCDepth(A6),D3
        BEQ.W     ALLOCCRSR.CHKNEXT             ; the same depth: the image is good
        ; D6 = the depth as a shift.
        MOVE.W    D3,D0
        MOVEQ     #0,D6
ALLOCCRSR.NXTSHFT:
        LSR.W     #1,D0
        BCS.S     ALLOCCRSR.GOTSHFT             ; the bit of the depth: D6 is complete
        ADDQ.W    #1,D6
        BRA.S     ALLOCCRSR.NXTSHFT
ALLOCCRSR.GOTSHFT:
        CMPI.W    #cCrsrPat-$10000,(A4)
        BNE.S     ALLOCCRSR.CHKNEXT             ; without color: ShowCursor_CRSRCORE expands it
        CMPI.W    #2,D3
        BLE.S     ALLOCCRSR.CHKNEXT             ; 1 or 2 bits: ShowCursor_CRSRCORE expands the image of 1 bit
        ; PATCONVERT expands the colors of a PixPat for TheGDevice. It writes to the handle in
        ; CCXDATA.
        MOVE.L    gdCCXData(A6),CCXDATA(A4)
        MOVE.L    TheGDevice,-(SP)
        MOVE.L    D4,TheGDevice
        MOVE.L    CrsrPtr,-(SP)
        JSR       ([$1A4C.W,ZA0,ZA0.W])         ; trap $AB13: PATCONVERT
        MOVE.L    (SP)+,TheGDevice
        ; Expand the mask with the routine for this depth: each bit becomes a pixel of ones or
        ; zeros.
        LEA       TheCrsr+mask,A0
        MOVEA.L   ([gdCCXMask.W,A6,ZA0.W]),A1
        MOVEA.L   A1,A2
        MOVE.W    #$20,D0
        LSL.W     D6,D0
        ADDA.W    D0,A2                         ; the end of the buffer
        LEA       EXTBL(PC),A3
        ADDA.W    0(A3,D6.W*2),A3
        MOVEQ     #0,D0
        JSR       (A3)
        MOVE.W    D3,gdCCDepth(A6)
        ADD.W     D3,D3
        MOVE.W    D3,gdCCBytes(A6)              ; 16 pixels of n bits have 2 * n bytes
ALLOCCRSR.CHKNEXT:
        MOVE.L    gdNextGD(A6),D4
        MOVEA.L   D4,A6                         ; MOVEA does not change the condition codes
        BNE.W     ALLOCCRSR.NXTDEVICE
        ; The cursor record and low memory get the data of the screen with the cursor.
        BSR.W     GETMAINCRSR
        MOVEA.L   CrsrDevice,A1
        MOVEA.L   (A1),A1
        JSR       SETCRSRDATA(PC)
        MOVE.L    (SP)+,TheZone
        CLR.B     CrsrBusy
        JSR       ([$F4C.W,ZA0,ZA0.W])          ; _ShowCursor. After the first call the level is 0: _HideCursor did not count, and _ShowCursor limits the level
        MOVEM.L   (SP)+,D0-D6/A0-A4/A6
        RTS

;---------------------------------------------------------------------------------------------------
; GETLOWHANDLE                                                                              $01B4A2
;
; Gets a locked block of zeros, as low as possible in the current heap. If there is no space, the
; system stops with error 25 (dsMemFullErr).
;
; Name:  Apple, CCrsrCore.a:1125
; In:    D1.L  size in bytes
; Out:   A0.L  the handle
; Uses:  D0, A0
; Apple: QuickDraw/CCrsrCore.a:1133-1143
;---------------------------------------------------------------------------------------------------
GETLOWHANDLE:
        MOVE.L    D1,D0
        _ResrvMem                               ; make space at the start of the heap
        BNE.S     GETLOWHANDLE.MEMFULL          ; no space
        MOVE.L    D1,D0
        _NewHandleClear
        _HLock                                  ; it must not move
        RTS
GETLOWHANDLE.MEMFULL:
        MOVEQ     #dsMemFullErr,D0
        JSR       ([$1524.W,ZA0,ZA0.W])         ; _SysError
        _Debugger                               ; if _SysError comes back
