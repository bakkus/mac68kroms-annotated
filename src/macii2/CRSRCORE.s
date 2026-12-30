; CRSRCORE.s
; Cursor: its image and mouse movement, screen calls, PinRect (QuickDraw/CCrsrCore.a)
; $01AB94-$01B2F6
;
; This introduction is about the 3 files from CRSRCORE.s to ALLOCCRSR.s.
;
; These files put the cursor on the screen and move it with the mouse. They write the cursor into
; the same memory that QuickDraw draws in, and keep the pixels below it. Thus QuickDraw must hide
; the cursor before it draws at that position. In this machine, the cursor can have colors, and it
; can go from one screen to a different one. A screen can have 1, 2, 4 or 8 bits for each pixel.
;
; HOW THE CODE IS CALLED. The cursor traps are in the 8 files from ALLOCCURSOR.s to ObscureCursor.s.
; They jump through vectors in low memory. There are 10 vectors: 8 from JHideCursor ($0800) to
; JCrsrObscure ($081C), JAllocCrsr ($088C) and JSetCCrsr ($0890). InitCrsrMgr puts the addresses of
; this code there. The vertical blank interrupt calls CrsrVBLTask through JCrsrTask. ScrnBitMap and
; PinRect are traps too. PinRect moves a point into a rectangle.
;
; THE VARIABLES.
;
;     TheCrsr        the image, the mask and the hot spot of the cursor, with 1 bit for each pixel
;     CrsrPtr        the handle of the cursor record, or -1 before the first _AllocCursor
;     CrsrDevice     the screen with the cursor
;     CrsrState      the level: 0 = shown, less than 0 = hidden
;     CrsrVis        not 0: the cursor is on the screen now
;     CrsrObscure    not 0: ObscureCursor hid the cursor until the mouse moves
;     CrsrBusy       not 0: a routine changes the cursor, thus the interrupt must not touch it
;     CrsrRect       the area with the cursor, empty if there is none. Its 0,0 is the top left
;                    corner of the screen with the cursor
;     CrsrPin        the rectangle of this screen in global coordinates
;     ChunkyDepth    the depth of this screen. CRSRBASE, CRSRROW, ColLines and RowBits have its
;                    address, its row size, its height and its width
;     CrsrNew        not 0: the mouse moved
;     CrsrCouple     0: the cursor does not follow the mouse
;
; THE CURSOR RECORD. ALLOCCRSR makes this block of 80 bytes at its first call. It is in the system
; heap. The record, the saved pixels and the expanded images have a lock, because the interrupt uses
; them.
;
;     0       the type: $8000 = 1 bit for each pixel (_SetCursor), $8001 = with colors (_SetCCursor)
;     2       CCMAP and CCDATA, the pixel map and the pixels of a color cursor
;     $A      CCXDATA and CCXMASK, the image and the mask in the depth of the screen
;     $12     CCSAVE, the pixels of the screen below the cursor
;     $16     CCLASTCRSR, the last image with 1 bit, to find a change
;     $36     CCID, the ID of the color cursor
;     $3A     CCDEPTH, the depth of the expanded image, and CCBYTES, its row size, at $4C
;     $3C     CCSTATEREGS, the place on the screen that HideCursor_CRSRCORE writes back
;
; ALLOCCRSR makes 2 blocks of 256 bytes for the expanded image and the mask of each active screen.
; This is the space for 16 rows of 16 pixels with 8 bits.
;
; DEPTH. The record of each active device has an expanded image and mask (gdCCXData, gdCCXMask). For
; a color cursor, SetCCursor_CRSRCORE makes them for all screens with 4 or 8 bits at one time.
; PATCONVERT (PATCONVERT.s) finds the colors. All other cursors have 1 bit for each pixel in the
; source, and ShowCursor_CRSRCORE expands them when the image or the depth is new. This includes a
; color cursor on a screen with 1 or 2 bits: it shows its black and white image. If a screen gets a
; new depth, INITGDEVICE writes 0 into gdCCDepth. The next call of _AllocCursor, for example from
; InitGraf, then makes the images of a color cursor again.
;
; HOW THE CURSOR IS DRAWN. ShowCursor_CRSRCORE saves the long words of the screen that the cursor
; touches, and writes the cursor there. In the mask, a pixel of the image replaces that of the
; screen. Out of the mask, a pixel of the image inverts it. BFEXTU gets 32 bits from each position
; of the image, thus the loop has no shift.
;
; THE LEVEL. HideCursor subtracts 1 from CrsrState, and ShowCursor adds 1, up to 0. Thus a program
; calls ShowCursor one time for each hide. ShieldCursor subtracts 1 too, but it hides the cursor
; only if a rectangle touches it. At the right edge of the screen, it can also hide a cursor that
; the rectangle does not touch. If the cursor is not hidden, it stays on the screen with a level
; below 0. If the mouse moves at that time, CrsrVBLTask removes the cursor, and it cannot come back
; before ShowCursor. Thus it cannot move into the area where the program draws.
;
; FROM THE MOUSE TO THE SCREEN. There are 3 positions. The mouse driver in KBDMNGR.s adds each
; movement to MTemp and copies CrsrCouple to CrsrNew. At the next vertical blank of the screen with
; the cursor, CrsrVBLTask does these steps:
;
;     1. The movement is MTemp - RawMouse. Its length is the larger part + half of the smaller one.
;     2. The average of a maximum of 8 lengths selects a factor from the table at MickeyBytes. A
;        fast movement gets a larger factor.
;     3. RawMouse changes by the new movement. ScrnPin keeps it in CrsrPin. MTemp gets the same
;        value.
;     4. MouseMask and MouseOffset change this position, and the result goes into Mouse.
;     5. HideCursor and ShowCursor draw the cursor at Mouse. If ObscureCursor hid it, only
;        ShowCursor is necessary.
;
; FROM ONE SCREEN TO THE NEXT. If the position is out of CrsrPin, ScrnPin calls FindScreen. This
; routine looks in the device list for an active screen with this position. If there is one, it
; hides the cursor, if ObscureCursor did not hide it, and makes this screen CrsrDevice. SETCRSRDATA
; copies the data of the screen into low memory and into the cursor record. _AttachVBL connects
; CrsrVBLTask to the vertical blank of its card. The routine then goes directly to the end of
; CrsrVBLTask, which shows the cursor. If there is no such screen, the cursor stays at the edge.
;
; FAULTS. ShowCursor_CRSRCORE, SetCCursor_CRSRCORE, SetCursor_CRSRCORE and CrsrVBLTask have faults.

CRSRCORE:
InitCrTable:
        ; The offsets of the cursor routines. At the start of the system, InitCrsrMgr changes them
        ; to addresses and puts them in low memory, from $0800.
        DC.W      HideCursor_CRSRCORE-InitCrTable ; $0800 JHideCursor
        DC.W      ShowCursor_CRSRCORE-InitCrTable ; $0804 JShowCursor
        DC.W      ShieldCursor_CRSRCORE-InitCrTable ; $0808 JShieldCursor
        DC.W      ScrnAddress-InitCrTable       ; $080C JScrnAddr
        DC.W      ScrnSize-InitCrTable          ; $0810 JScrnSize
        DC.W      InitCursor_CRSRCORE-InitCrTable ; $0814 JInitCrsr
        DC.W      SetCursor_CRSRCORE-InitCrTable ; $0818 JSetCrsr
        DC.W      ObscureCursor_CRSRCORE-InitCrTable ; $081C JCrsrObscure
        DC.W      ALLOCCRSR-InitCrTable         ; $088C JAllocCrsr, not $0820. NewCrsrJTbl in lowmem.inc
        DC.W      SetCCursor_CRSRCORE-InitCrTable ; $0890 JSetCCrsr

;---------------------------------------------------------------------------------------------------
; ObscureCursor_CRSRCORE                                                                    $01ABA8
;
; Hides the cursor until the mouse moves. CrsrVBLTask shows it again. A second call before that has
; no effect. Thus a program can call it for each character that the user types. The routine
; continues in HideCursor_CRSRCORE.
;
; Name:  Apple, CrsrCore.a:209 (ObscureCursor)
; In:    none. JCrsrObscure in low memory points here
; Out:   none
; Uses:  none
; Apple: QuickDraw/CCrsrCore.a:533-536 (a later form)
;---------------------------------------------------------------------------------------------------
ObscureCursor_CRSRCORE:
        MOVE.B    #1,CrsrBusy                   ; CrsrVBLTask must not touch the cursor
        TST.L     CrsrPtr
        BMI.S     DoneHide                      ; no cursor record: ALLOCCRSR did not run
        BSET      #0,CrsrObscure
        BNE.S     DoneHide                      ; not the first call: no effect

;---------------------------------------------------------------------------------------------------
; HideCursor_CRSRCORE                                                                       $01ABBC
;
; Hides the cursor one level more. If the cursor is on the screen, the routine writes the saved bits
; back. A program calls ShowCursor_CRSRCORE one time for each call of this routine.
;
; The cursor record at CrsrPtr has the place on the screen, because the size of the area depends on
; the pixel depth. ShowCursor_CRSRCORE puts it there. If there is no cursor record, the routine does
; nothing. It does not count the call either.
;
; Name:  Apple, CrsrCore.a:228 (HideCursor)
; In:    none. JHideCursor in low memory points here
; Out:   CrsrState  the hide level, 1 less
;        CrsrRect   empty, if the cursor was on the screen
; Uses:  none
; Apple: QuickDraw/CCrsrCore.a:545-564, 1940-1969 (a later form, in 2 parts)
;---------------------------------------------------------------------------------------------------
HideCursor_CRSRCORE:
        MOVE.B    #1,CrsrBusy                   ; CrsrVBLTask must not touch the cursor
        TST.L     CrsrPtr
        BMI.S     DoneHide                      ; no cursor record
        TST.B     CrsrVis
        BEQ.S     HideCursor_CRSRCORE.NOHIDE    ; not on the screen: only count
        MOVEM.L   D0-D2/A0-A2,-(SP)
        LEA       CrsrRect,A1
        MOVE.W    (A1),D1                       ; top
        CLR.L     (A1)+                         ; CrsrRect becomes empty: ShieldCursor_CRSRCORE examines it
        SUB.W     (A1),D1                       ; top - bottom
        CLR.L     (A1)
        NEG.W     D1                            ; D1 = the number of rows
        BEQ.S     HideCursor_CRSRCORE.DRKXLPLYTKC ; no row was visible
        MOVEA.L   ([CrsrPtr.W,ZA0,ZA0.W]),A0
        MOVEA.L   CCSAVE(A0),A1                 ; the handle to the saved bits. It is locked
        MOVEA.L   (A1),A1                       ; A1 = the saved bits
        ; D0 = rows - 1, D1 = longs in a row - 1, D2 = bytes from the end of the area to its next
        ; row, A2 = the address on the screen.
        LEA       CCSTATEREGS(A0),A0
        MOVEM.L   (A0)+,D0-D2/A2
HideCursor_CRSRCORE.restoreRow:
        MOVEA.L   D1,A0                         ; keep the number of longs
HideCursor_CRSRCORE.restoreLong:
        MOVE.L    (A1)+,(A2)+
        DBF       D1,HideCursor_CRSRCORE.restoreLong
        MOVE.L    A0,D1
        ADDA.W    D2,A2
        DBF       D0,HideCursor_CRSRCORE.restoreRow
HideCursor_CRSRCORE.DRKXLPLYTKC:
        CLR.B     CrsrVis                       ; the cursor does not show
        MOVEM.L   (SP)+,D0-D2/A0-A2
HideCursor_CRSRCORE.NOHIDE:
        SUBQ.W    #1,CrsrState                  ; count the call
DoneHide:
        CLR.B     CrsrBusy
        RTS

;---------------------------------------------------------------------------------------------------
; InitCursor_CRSRCORE                                                                       $01AC18
;
; Shows the cursor after any number of calls to HideCursor. It sets the hide level to 0 and
; continues in ShowCursor_CRSRCORE.
;
; Name:  Apple, CrsrCore.a:306 (InitCursor)
; In:    none. JInitCrsr in low memory points here
; Out:   none
; Uses:  none
; Apple: QuickDraw/CCrsrCore.a:574-578 (a later form)
;---------------------------------------------------------------------------------------------------
InitCursor_CRSRCORE:
        MOVE.B    #1,CrsrBusy
        TST.L     CrsrPtr
        BMI.S     DoneHide                      ; no cursor record
        CLR.B     CrsrObscure
        CLR.W     CrsrState                     ; ShowCursor_CRSRCORE adds 1, and then sets 0 again

;---------------------------------------------------------------------------------------------------
; ShowCursor_CRSRCORE                                                                       $01AC2C
;
; Shows the cursor one level more. If the level comes to 0, the routine saves the bits of the screen
; below the cursor. Then it draws the cursor at the position in Mouse.
;
; The screen can have 1 to 8 bits for a pixel. The cursor record at CrsrPtr keeps the image and the
; mask in the depth of the screen, 16 rows each. The routine expands them only if the image or the
; depth changed. A cursor of SetCursor has 1 bit for a pixel: a 1 becomes a pixel of all ones, a 0 a
; pixel of all zeros. On a screen with 1 or 2 bits, a color cursor also shows its image of 1 bit.
;
; The routine draws whole longs. BFEXTU takes 32 bits from any bit position of a row, also from a
; position before the row. Thus the loop has no shift, and 2 masks remove the bits at the left and
; right. In the mask, a pixel of the image replaces the pixel of the screen. Out of the mask, the
; image inverts the screen (XOR).
;
; This routine has 5 faults. The comment at ShowCursor_CRSRCORE.EXPMASK describes the fifth.
;
; The routine compares only the image with the last one, not the mask. A cursor with the same image
; and a different mask keeps the old expanded mask.
;
; If the right edge of the cursor is at the end of a long, the routine saves one long too many. At
; the right edge of the screen, this is the first long of the next row. On a card without space
; between the rows, the left edge of the screen can get wrong bits. Apple corrected this with a
; patch (Patches/PatchIIROM.a:5077-5367, which jumps back to $01ADC2).
;
; On a screen with 1 or 2 bits, $01ACB6 writes the depth into the high word of the ID of a color
; cursor (CCID). Thus SetCCursor does not find that the cursor is the same, and draws it again.
;
; The routine does not clear CrsrObscure. If it shows a cursor that ObscureCursor hid, the next
; ObscureCursor has no effect until the mouse moves.
;
; Name:  Apple, CrsrCore.a:328 (ShowCursor)
; In:    none. JShowCursor in low memory points here
;        Mouse, TheCrsr, CrsrPin
;        ChunkyDepth, CRSRBASE, CRSRROW, ColLines, RowBits  the screen with the cursor, from
;                                                           SETCRSRDATA
; Out:   CrsrState  the hide level, 1 more, but not more than 0
;        CrsrRect   the area with saved bits, in coordinates of this screen
;        the saved bits and their place, in the cursor record
; Uses:  none
; Apple: QuickDraw/CCrsrCore.a:593-605, 1156-1501 (a later form). Patches/PatchIIROM.a:5099-5367 has
;        the code of this ROM to $01ADC2, corrected.
;---------------------------------------------------------------------------------------------------
ShowCursor_CRSRCORE:
        MOVE.B    #1,CrsrBusy
        TST.L     CrsrPtr
        BMI.S     DoneHide                      ; no cursor record
        ADDQ.W    #1,CrsrState
        BLT.S     DoneHide                      ; the level is below 0: no change on the screen
        CLR.W     CrsrState
        TST.B     CrsrVis
        BNE.S     DoneHide                      ; the screen shows the cursor: no work
        MOVEM.L   D0-A6,-(SP)
        ; D7 = the depth as a shift: 0, 1, 2, 3 for 1, 2, 4, 8 bits.
        LEA       TheCrsr,A2                    ; A2 = the image of 1 bit, then the mask, then the hot spot
        LEA       SHFTTBL(PC),A0
        MOVE.W    ChunkyDepth,D1                ; D1 = bits for a pixel
        MOVEQ     #0,D7
        MOVE.B    0(A0,D1.W),D7
        ; Is the expanded image that of this cursor and of this depth?
        MOVEA.L   ([CrsrPtr.W,ZA0,ZA0.W]),A4    ; A4 = the cursor record, a locked block
        CMPI.W    #cCrsrPat-$10000,(A4)
        BNE.S     ShowCursor_CRSRCORE.OLDCUR    ; a cursor of SetCursor
        CMP.W     CCDEPTH(A4),D1
        BEQ.W     ShowCursor_CRSRCORE.NOEXPAND  ; the same depth: no work
        CMPI.W    #2,D1
        BGT.S     ShowCursor_CRSRCORE.EXPMASK   ; more than 2 bits: SetCCursor or ALLOCCRSR expanded the image. Expand only the mask
        BRA.S     ShowCursor_CRSRCORE.CPYDATA   ; 1 or 2 bits: use the image of 1 bit
ShowCursor_CRSRCORE.OLDCUR:
        LEA       CCLASTCRSR(A4),A0             ; the last image
        MOVEA.L   A2,A1
        MOVEQ     #7,D0                         ; 8 longs
ShowCursor_CRSRCORE.compare:
        CMPM.L    (A0)+,(A1)+
        BNE.S     ShowCursor_CRSRCORE.GOEXPAND  ; a different image
        DBF       D0,ShowCursor_CRSRCORE.compare
        CMP.W     CCDEPTH(A4),D1
        BEQ.S     ShowCursor_CRSRCORE.NOEXPAND  ; the same image and depth: no work
        ; The expanded images of all the screens are now old. Depth 0 says this.
ShowCursor_CRSRCORE.GOEXPAND:
        MOVEA.L   DeviceList,A0
ShowCursor_CRSRCORE.NXTGD:
        MOVEA.L   (A0),A0
        TST.W     gdFlags(A0)
        BPL.S     ShowCursor_CRSRCORE.NOTACT    ; not an active device
        CLR.W     gdCCDepth(A0)
ShowCursor_CRSRCORE.NOTACT:
        MOVE.L    gdNextGD(A0),D0               ; the next device
        MOVEA.L   D0,A0                         ; MOVEA does not change the condition codes
        BNE.S     ShowCursor_CRSRCORE.NXTGD
        ; Keep the new image of 1 bit, for the next compare.
ShowCursor_CRSRCORE.CPYDATA:
        LEA       CCLASTCRSR(A4),A0
        MOVEA.L   A2,A1
        MOVEQ     #7,D0
ShowCursor_CRSRCORE.copy:
        MOVE.L    (A1)+,(A0)+
        DBF       D0,ShowCursor_CRSRCORE.copy
        MOVE.W    D1,(A0)+                      ; the end of the image is CCID: this write is a fault
        MOVE.W    D1,CCDEPTH(A4)
        ADD.W     D1,D1                         ; 16 pixels of n bits have 2 * n bytes
        MOVE.W    D1,CCBYTES(A4)                ; bytes in a row of the expanded cursor
        ; Expand the image. The routine of EXTBL for this depth gets A0 = the source, A1 = the
        ; destination, A2 = its end.
        MOVEA.L   A2,A0
        MOVEA.L   ([CCXDATA.W,A4,ZA0.W]),A1
        MOVEA.L   A1,A2
        MOVE.W    #$20,D5                       ; bytes of the image of 1 bit
        LSL.W     D7,D5                         ; bytes of the expanded image
        ADDA.W    D5,A2
        LEA       EXTBL(PC),A3
        ADDA.W    0(A3,D7.W*2),A3               ; the table has offsets
        MOVEQ     #0,D0                         ; the routine reads D0 as an index
        JSR       (A3)
        ; Expand the mask. D5 has the size only if the code above ran. The jump from $01AC76 comes
        ; here with D5 of the caller, and the end of the buffer is wrong. Apple corrected this in
        ; 1988 (CCrsrCore.a:1261). Cause: _InitGDevice with a color cursor, and no _AllocCursor.
ShowCursor_CRSRCORE.EXPMASK:
        LEA       TheCrsr+mask,A0
        MOVEA.L   ([CCXMASK.W,A4,ZA0.W]),A1
        MOVEA.L   A1,A2
        ADDA.W    D5,A2
        LEA       EXTBL(PC),A3
        ADDA.W    0(A3,D7.W*2),A3
        MOVEQ     #0,D0
        JSR       (A3)
        ; Vertical. D2 = the first row on the screen, D3 = the row after the last one.
ShowCursor_CRSRCORE.NOEXPAND:
        MOVEA.L   ([CCXDATA.W,A4,ZA0.W]),A2     ; A2 = the expanded image
        MOVEA.L   ([CCXMASK.W,A4,ZA0.W]),A3     ; A3 = the expanded mask
        MOVEQ     #$10,D5                       ; the cursor has 16 rows and 16 pixels in a row
        MOVE.W    Mouse,D2
        SUB.W     CrsrPin,D2                    ; from global coordinates to those of this screen
        SUB.W     TheCrsr+hotSpot,D2
        MOVE.W    D2,D3
        ADD.W     D5,D3
        CMP.W     D5,D3
        BGE.S     ShowCursor_CRSRCORE.CHKBOT    ; not above the screen
        NEG.W     D2                            ; D2 = the number of rows above the screen
        CMP.W     D5,D2
        BEQ.W     ShowCursor_CRSRCORE.DoneShow  ; all 16 rows: nothing to draw, and CrsrVis stays 0
        MULU.W    CCBYTES(A4),D2
        ADDA.L    D2,A2                         ; start at the first visible row
        ADDA.L    D2,A3
        MOVEQ     #0,D2                         ; the top of the screen
ShowCursor_CRSRCORE.CHKBOT:
        MOVE.W    ColLines,D4                   ; the bottom of the screen
        CMP.W     D4,D3
        BLE.S     ShowCursor_CRSRCORE.CHKLFT    ; not below the screen
        MOVE.W    D4,D3
        ; Horizontal. D0 = the first pixel on the screen, D1 = the pixel after the last one, D6 =
        ; the number of pixels to the left of the screen.
ShowCursor_CRSRCORE.CHKLFT:
        MOVEQ     #0,D6
        MOVE.W    Mouse+2,D0
        SUB.W     CrsrPin+left,D0
        SUB.W     TheCrsr+hotSpot+h,D0
        MOVE.W    D0,D1
        ADD.W     D5,D1
        CMP.W     D5,D1
        BGE.S     ShowCursor_CRSRCORE.CHKRT     ; not to the left of the screen
        SUB.W     D0,D6
        MOVEQ     #0,D0
ShowCursor_CRSRCORE.CHKRT:
        MOVE.W    RowBits,D4
        CMP.W     D4,D1
        BLE.S     ShowCursor_CRSRCORE.RTOK      ; not to the right of the screen
        MOVE.W    D4,D1
        ; A5 = the long on the screen with the first pixel.
ShowCursor_CRSRCORE.RTOK:
        MOVEA.L   CRSRBASE,A5
        MOVEA.W   CRSRROW,A0
        MOVE.W    A0,D4
        MULU.W    D2,D4
        ADDA.L    D4,A5
        LSL.W     D7,D0                         ; pixels to bits
        MOVE.W    D0,D4
        ANDI.W    #$FFE0,D4                     ; the start of the long
        MOVE.W    D4,D5
        ASR.W     #3,D5                         ; bits to bytes
        ADDA.W    D5,A5
        ; CrsrRect is the area that ShieldCursor_CRSRCORE examines. Its width is 32 or 64 pixels.
        ; This is correct for 1 bit only. For a larger depth the rectangle can be wider than the
        ; area, thus ShieldCursor hides the cursor more frequently than necessary.
        LEA       CrsrRect,A1
        MOVE.W    D2,(A1)+                      ; top
        MOVE.W    D4,D5
        LSR.W     D7,D5                         ; bits to pixels
        MOVE.W    D5,(A1)+                      ; left
        MOVE.W    D3,(A1)+                      ; bottom
        MOVE.W    D5,(A1)                       ; right = left + 32
        ADDI.W    #$20,(A1)
        EOR.W     D1,D5                         ; are the left and the right edge in the same 32 pixels?
        ANDI.W    #$FFE0,D5
        BEQ.S     ShowCursor_CRSRCORE.SAMELONG  ; yes
        ADDI.W    #$20,(A1)                     ; no: 32 pixels more
        ; The position in the cursor row, in bits, for BFEXTU. It is negative if the cursor starts
        ; in the middle of a long.
ShowCursor_CRSRCORE.SAMELONG:
        ANDI.W    #$1F,D0                       ; D0 = the bits before the cursor in the first long
        LSL.W     D7,D6                         ; the pixels that are not visible, in bits
        SUB.W     D0,D6
        ; The size of the area: D5 = longs in a row - 1, D3 = rows - 1, A0 = bytes from the end of
        ; the area to its next row.
        LSL.W     D7,D1                         ; the right edge, in bits
        MOVE.W    D1,D5
        SUB.W     D4,D5
        LSR.W     #5,D5                         ; one too many if the right edge is the start of a long
        SUB.W     D2,D3
        SUBQ.W    #1,D3
        MOVE.W    D5,D2
        ADDQ.W    #1,D2
        LSL.W     #2,D2
        SUBA.W    D2,A0                         ; A0 was the row size of the screen
        ; The masks: D4 for the first long, D2 for the last one.
        MOVEQ     #-1,D4
        LSR.L     D0,D4
        ANDI.W    #$1F,D1
        MOVEQ     #-1,D2
        LSR.L     D1,D2
        NOT.L     D2                            ; right edge at the start of a long: the mask is 0, and the long too many does not change
        ; Keep the place for HideCursor_CRSRCORE. MOVEM writes the 4 registers down from CCBYTES to
        ; CCSTATEREGS. Lower addresses get D3, then D5, A0 and A5.
        LEA       CCBYTES(A4),A6
        MOVEA.W   (A6),A1                       ; A1 = bytes in a row of the cursor
        MOVEA.L   ([CCSAVE.W,A4,ZA0.W]),A4      ; A4 = the buffer for the saved bits
        MOVEM.L   D3/D5/A0/A5,-(A6)
        MOVEA.L   D5,A6                         ; A6 = longs in a row - 1
        EXT.L     D6                            ; BFEXTU reads all 32 bits of the offset
        MOVE.L    D6,-(SP)                      ; 4(SP) = the offset for the start of each row
        MOVE.L    D4,-(SP)                      ; (SP) = the left mask
        ; For each row. The flags always show D5: 0 = the last long of the row, below 0 = the row is
        ; complete.
        TST.W     D5
        BRA.S     ShowCursor_CRSRCORE.START
ShowCursor_CRSRCORE.END:
        AND.L     D2,D4                         ; use the right mask too
ShowCursor_CRSRCORE.MAIN:
        BFEXTU    (A2){D6:32},D0                ; 32 bits of the image, moved to the position on the screen
        BFEXTU    (A3){D6:32},D1                ; and of the mask
        ADDI.L    #$20,D6
        AND.L     D4,D0                         ; remove the bits out of the cursor
        AND.L     D4,D1
        MOVE.L    (A5),(A4)+                    ; save the screen
        ; Result = (image AND mask) OR (screen AND NOT mask), then XOR (image AND NOT mask).
        MOVE.L    D0,D7
        AND.L     D1,D7                         ; D7 = the pixels that replace the screen
        NOT.L     D1
        AND.L     D1,D0                         ; D0 = the pixels that invert the screen
        AND.L     (A5),D1                       ; D1 = the screen out of the mask
        OR.L      D7,D1
        EOR.L     D0,D1
        MOVE.L    D1,(A5)+
        MOVEQ     #-1,D4                        ; no mask for the longs in the middle
        SUBQ.W    #1,D5
ShowCursor_CRSRCORE.START:
        BGT.S     ShowCursor_CRSRCORE.MAIN      ; are there more long words in this row?
        BEQ.S     ShowCursor_CRSRCORE.END       ; the last long, or the only one
        MOVE.L    4(SP),D6                      ; for the next row
        MOVE.L    (SP),D4
        ADDA.L    A1,A3                         ; next row of the mask
        ADDA.L    A1,A2                         ; and of the image
        ADDA.L    A0,A5
        MOVE.L    A6,D5                         ; sets the flags for the test. DBF does not change them
        DBF       D3,ShowCursor_CRSRCORE.START
        ADDQ.W    #8,SP                         ; remove the 2 values
        MOVE.B    #1,CrsrVis
ShowCursor_CRSRCORE.DoneShow:
        MOVEM.L   (SP)+,D0-A6
        CLR.B     CrsrBusy
        RTS

;---------------------------------------------------------------------------------------------------
; ShieldCursor_CRSRCORE                                                                     $01AE30
;
; Hides the cursor if it touches a rectangle. A program draws in this rectangle, and then calls
; ShowCursor. In the other case, the routine only lowers the hide level, and the cursor stays on the
; screen. Thus the program must call ShowCursor after each call, the same as after HideCursor.
;
; CrsrRect has the coordinates of the screen with the cursor, and its top left corner is 0,0. The
; rectangle has global coordinates. Thus the routine subtracts the corner of the device in
; CrsrDevice.
;
; If the left edge of CrsrRect is in the last 16 pixels of a row, the routine hides the cursor
; without the 3 others. The saved bits can be in the next row. Apple's patch goes past it to $01AE58
; (Patches/PatchIIROM.a:5371-5400), because its new ShowCursor does not save too many bits.
;
; PROCEDURE ShieldCursor(left, top, right, bottom: INTEGER)
;
; Name:  Apple, CrsrCore.a:739 (ShieldCursor)
; In:    $A(SP).W  left of the rectangle, in global coordinates
;        8(SP).W   top
;        6(SP).W   right
;        4(SP).W   bottom
;        CrsrRect  the area of the cursor. JShieldCursor in low memory points here
; Out:   none. The routine removes the arguments
; Uses:  none
; Apple: QuickDraw/CCrsrCore.a:487-522, 646-688 (a later form), QuickDraw/Classic/CrsrCore.a:739-774
;---------------------------------------------------------------------------------------------------
ShieldCursor_CRSRCORE:
        MOVEM.L   D0/A0-A1,-(SP)
        LEA       CrsrRect,A0
        MOVEA.L   CrsrDevice,A1
        MOVEA.L   (A1),A1
        ADDA.W    #gdRect,A1                    ; A1 = the rectangle of the device
        MOVE.W    $10(SP),D0                    ; bottom of the rectangle. 12 bytes of registers are on the stack
        SUB.W     (A1),D0                       ; top of the device
        CMP.W     (A0)+,D0
        BLT.S     ShieldCursor_CRSRCORE.NOSECT  ; the rectangle is above the cursor
        MOVE.W    RowBits,D0                    ; the width of the screen
        SUBI.W    #$10,D0
        CMP.W     (A0),D0
        BLE.S     ShieldCursor_CRSRCORE.SECT    ; the area starts in the last 16 pixels of the row: hide
        MOVE.W    $12(SP),D0                    ; right of the rectangle
        SUB.W     left(A1),D0
        CMP.W     (A0)+,D0
        BLE.S     ShieldCursor_CRSRCORE.NOSECT  ; the rectangle is to the left of the cursor
        MOVE.W    $14(SP),D0                    ; top of the rectangle
        SUB.W     (A1),D0
        CMP.W     (A0)+,D0
        BGE.S     ShieldCursor_CRSRCORE.NOSECT  ; the rectangle is below the cursor
        MOVE.W    $16(SP),D0                    ; left of the rectangle
        SUB.W     left(A1),D0
        CMP.W     (A0),D0
        BGE.S     ShieldCursor_CRSRCORE.NOSECT  ; the rectangle is to the right of the cursor
ShieldCursor_CRSRCORE.SECT:
        BSR.W     HideCursor_CRSRCORE           ; the rectangle touches the cursor
        BRA.S     ShieldCursor_CRSRCORE.DONE
ShieldCursor_CRSRCORE.NOSECT:
        SUBQ.W    #1,CrsrState                  ; only count
ShieldCursor_CRSRCORE.DONE:
        MOVEM.L   (SP)+,D0/A0-A1
        MOVE.L    (SP)+,(SP)                    ; remove the arguments: 4 bytes
        MOVE.L    (SP)+,(SP)                    ; and 4 more
        RTS

;---------------------------------------------------------------------------------------------------
; SetCCursor_CRSRCORE                                                                       $01AE8E
;
; Sets a color cursor, and draws it if CrsrState is 0. If its ID is the same as that of the color
; cursor in use, the routine does nothing.
;
; The routine copies the full cursor into the cursor record. For each active screen it then makes
; the image and the mask in the depth of that screen. Thus the cursor can move from one screen to a
; different one, and the interrupt routine does not have to expand it. A screen with 1 or 2 bits for
; a pixel gets depth 0, and ShowCursor_CRSRCORE uses the image of 1 bit there.
;
; This routine has 4 faults. The comment at the copy of crsrXData describes the fourth.
;
; The handle of the cursor is not locked, but A2 keeps a pointer to its data. _CopyPixMap and
; COPYHANDLE change the size of blocks, and the memory can move. The later source locks the handle
; (CCrsrCore.a:705-709).
;
; $01AF76 uses A2 for the end of a buffer and does not put the old value back. If there is a second
; screen, the loop reads the fields of the cursor from there. Apple corrected this with a patch of
; PATCONVERT (Patches/PatchIIROM.a:2046-2095).
;
; The routine does not limit the hot spot. SetCursor_CRSRCORE limits it to 0 to 16.
;
; PROCEDURE SetCCursor(cCrsr: CCrsrHandle)
;
; Name:  Apple, CCrsrCore.a:703 (SetCCursor)
; In:    4(SP).L  handle to the color cursor
;        JSetCCrsr in low memory points here
; Out:   none. The routine removes the argument
;        TheCrsr  the image and the mask of 1 bit, and the hot spot
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/CCrsrCore.a:703-825 (a later form)
; Doc:   Inside Macintosh V, Color QuickDraw, SetCCursor
;---------------------------------------------------------------------------------------------------
SetCCursor_CRSRCORE:
        MOVEM.L   D3-D4/A2-A4,-(SP)
        MOVEA.L   ([$18.W,SP,ZA0.W]),A2         ; 20 bytes of registers and the return address. A2 = the new cursor
        MOVEA.L   ([CrsrPtr.W,ZA0,ZA0.W]),A3    ; A3 = the cursor record, a locked block
        MOVE.L    crsrID(A2),D0
        CMPI.W    #cCrsrPat-$10000,(A3)
        BNE.S     SetCCursor_CRSRCORE.NotCC     ; the last cursor had no color: no compare
        CMP.L     CCID(A3),D0
        BEQ.W     SetCCursor_CRSRCORE.SCCDONE   ; the same cursor
        ; Copy the cursor into the cursor record.
SetCCursor_CRSRCORE.NotCC:
        MOVE.B    #1,CrsrBusy                   ; CrsrVBLTask must not touch the cursor
        MOVE.L    D0,CCID(A3)
        LEA       crsr1Data(A2),A0
        LEA       TheCrsr,A1
        MOVEQ     #$10,D0                       ; 17 longs: image, mask and hot spot
SetCCursor_CRSRCORE.copyAll:
        MOVE.L    (A0)+,(A1)+
        DBF       D0,SetCCursor_CRSRCORE.copyAll
        LEA       crsr1Data(A2),A0
        LEA       CCLASTCRSR(A3),A1             ; for the compare in ShowCursor_CRSRCORE
        MOVEQ     #7,D0                         ; 8 longs: the image
SetCCursor_CRSRCORE.copyImage:
        MOVE.L    (A0)+,(A1)+
        DBF       D0,SetCCursor_CRSRCORE.copyImage
        MOVE.W    (A2),(A3)                     ; the type: cCrsrPat, a color cursor
        MOVE.L    crsrMap(A2),-(SP)
        MOVE.L    CCMAP(A3),-(SP)
        JSR       ([$1614.W,ZA0,ZA0.W])         ; _CopyPixMap
        MOVE.L    crsrData(A2),-(SP)
        MOVE.L    CCDATA(A3),-(SP)
        JSR       ([$1A14.W,ZA0,ZA0.W])         ; trap $AB05: COPYHANDLE
        ; For each active screen: make the image and the mask in its depth.
        MOVE.L    DeviceList,D4                 ; D4 = the handle to the device
        MOVEA.L   D4,A4
SetCCursor_CRSRCORE.NXTSCR:
        MOVEA.L   (A4),A4                       ; A4 = the device record, a locked block
        TST.W     gdFlags(A4)
        BPL.W     SetCCursor_CRSRCORE.CHKNXT    ; not active
        MOVEA.L   gdPMap(A4),A0
        MOVEA.L   (A0),A0
        MOVE.W    pixelSize(A0),D3              ; D3 = the depth of the screen
        CLR.W     gdCCDepth(A4)                 ; 0 = no expanded image
        MOVE.W    crsrXValid(A2),D0             ; the depth of the expanded image in the cursor of the program
        BEQ.S     SetCCursor_CRSRCORE.GOEXP     ; it has none
        CMP.W     D3,D0
        BNE.S     SetCCursor_CRSRCORE.GOEXP     ; not the depth of this screen
        ; The program has the image in this depth: copy it. This part is not complete. The
        ; destination is CCXDATA and not gdCCXData of this device. The mask and gdCCBytes stay those
        ; of the last cursor.
        MOVE.W    D0,gdCCDepth(A4)
        MOVE.L    crsrXData(A2),-(SP)
        MOVE.L    CCXDATA(A3),-(SP)
        JSR       ([$1A14.W,ZA0,ZA0.W])         ; trap $AB05: COPYHANDLE
        BRA.S     SetCCursor_CRSRCORE.CHKNXT
        ; Expand the colors with PATCONVERT. The cursor record has the form of a PixPat, and
        ; PATCONVERT writes to the handle in CCXDATA. It uses the colors of TheGDevice.
SetCCursor_CRSRCORE.GOEXP:
        CMPI.W    #cCrsrPat-$10000,(A3)
        BNE.S     SetCCursor_CRSRCORE.DONEONE   ; not a color cursor: depth 0
        CMPI.W    #2,D3
        BLE.S     SetCCursor_CRSRCORE.DONEONE   ; 1 or 2 bits: depth 0, ShowCursor_CRSRCORE expands the image of 1 bit
        MOVE.W    D3,gdCCDepth(A4)
        MOVE.L    gdCCXData(A4),CCXDATA(A3)
        MOVE.L    TheGDevice,-(SP)
        MOVE.L    D4,TheGDevice
        MOVE.L    CrsrPtr,-(SP)
        JSR       ([$1A4C.W,ZA0,ZA0.W])         ; trap $AB13: PATCONVERT
        MOVE.L    (SP)+,TheGDevice
        ; D1 = the depth as a shift.
        MOVE.W    D3,D0
        MOVEQ     #0,D1
SetCCursor_CRSRCORE.NXTSHFT1:
        LSR.W     #1,D0                         ; count the shift for this depth
        BCS.S     SetCCursor_CRSRCORE.GOTSHFT1  ; the bit of the depth: D1 is complete
        ADDQ.W    #1,D1
        BRA.S     SetCCursor_CRSRCORE.NXTSHFT1
        ; Expand the mask, as in ShowCursor_CRSRCORE.
SetCCursor_CRSRCORE.GOTSHFT1:
        LEA       TheCrsr+mask,A0
        MOVEA.L   ([gdCCXMask.W,A4,ZA0.W]),A1
        MOVEA.L   A1,A2                         ; A2 was the new cursor: a fault if there is a next screen
        MOVE.W    #$20,D0
        LSL.W     D1,D0
        ADDA.W    D0,A2                         ; the end of the buffer
        LEA       EXTBL(PC),A3
        ADDA.W    0(A3,D1.W*2),A3
        MOVEQ     #0,D0
        JSR       (A3)
        MOVEA.L   ([CrsrPtr.W,ZA0,ZA0.W]),A3
SetCCursor_CRSRCORE.DONEONE:
        MOVE.W    gdCCDepth(A4),D0
        ADD.W     D0,D0
        MOVE.W    D0,gdCCBytes(A4)              ; 16 pixels of n bits have 2 * n bytes
SetCCursor_CRSRCORE.CHKNXT:
        MOVE.L    gdNextGD(A4),D4
        MOVEA.L   D4,A4                         ; MOVEA does not change the condition codes
        BNE.W     SetCCursor_CRSRCORE.NXTSCR
        ; The cursor record gets the image of the screen with the cursor again, because the loop
        ; used its field CCXDATA. Then draw the cursor.
        BSR.S     GETMAINCRSR
        JSR       ([$F48.W,ZA0,ZA0.W])          ; _HideCursor
        JSR       ([$F4C.W,ZA0,ZA0.W])          ; _ShowCursor
SetCCursor_CRSRCORE.SCCDONE:
        CLR.B     CrsrBusy
        MOVEM.L   (SP)+,D3-D4/A2-A4
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS

;---------------------------------------------------------------------------------------------------
; GETMAINCRSR                                                                               $01AFC0
;
; Copies the expanded cursor of the screen with the cursor into the cursor record: the handles, the
; depth and the row size.
;
; In:    CrsrDevice  the device with the cursor
;        CrsrPtr     the cursor record
; Out:   none
; Uses:  A0, A1
; Apple: QuickDraw/CCrsrCore.a:829-837
; Map:   GETMAINCRSR
;---------------------------------------------------------------------------------------------------
GETMAINCRSR:
        MOVEA.L   CrsrDevice,A0
        MOVEA.L   (A0),A0
        MOVEA.L   CrsrPtr,A1
        MOVEA.L   (A1),A1
        MOVE.L    gdCCXData(A0),CCXDATA(A1)
        MOVE.L    gdCCXMask(A0),CCXMASK(A1)
        MOVE.W    gdCCDepth(A0),CCDEPTH(A1)
        MOVE.W    gdCCBytes(A0),CCBYTES(A1)
        RTS

;---------------------------------------------------------------------------------------------------
; SetCursor_CRSRCORE                                                                        $01AFE6
;
; Sets the image, the mask and the hot spot of a cursor without color. If one of them is different
; from before, it hides and shows the cursor. If CrsrState is 0, the new image comes on the
; screen.
;
; The routine ignores the arguments for the height and the mask. It always copies 64 bytes from the
; address of the image, because the mask comes after the image in a Cursor record.
;
; There is a fault if a color cursor has the same image of 1 bit: it stays on the screen. If the
; mask and hotSpot are the same too, the routine does not draw. If not, ShowCursor_CRSRCORE sees the
; same image, and uses the expanded image with colors again.
;
; PROCEDURE SetCursor(hotSpot: Point; height: INTEGER; data: Ptr; mask: Ptr)
;
; Name:  Apple, CCrsrCore.a:850 (SetCursor)
; In:    $E(SP).L  hotSpot
;        $C(SP).W  height, not used
;        8(SP).L   address of the image and the mask
;        4(SP).L   address of the mask, not used
;        JSetCrsr in low memory points here
; Out:   TheCrsr   the new cursor
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/CCrsrCore.a:850-900 (a later form)
;---------------------------------------------------------------------------------------------------
SetCursor_CRSRCORE:
        MOVEA.L   ([CrsrPtr.W,ZA0,ZA0.W]),A0    ; the cursor record
        MOVE.W    #oldCrsrPat-$10000,(A0)       ; its type: a cursor without color
SetCursorData:
        MOVEA.L   8(SP),A0
        LEA       TheCrsr,A1
        MOVEQ     #16-1,D2                      ; 16 longs: the image and the mask
        MOVEQ     #0,D1                         ; D1 = the number of differences
SetCursor_CRSRCORE.SetCurLoop:
        MOVE.L    (A0)+,D0
        CMP.L     (A1),D0
        BEQ.S     SetCursor_CRSRCORE.copy
        ADDQ.W    #1,D1
SetCursor_CRSRCORE.copy:
        MOVE.L    D0,(A1)+
        DBF       D2,SetCursor_CRSRCORE.SetCurLoop
        ; Limit the hot spot to 0 to 16. BLS is for numbers without a sign, thus a negative number
        ; becomes 16.
        MOVE.L    $E(SP),D0
        MOVEQ     #16,D2
        CMP.W     D2,D0
        BLS.S     SetCursor_CRSRCORE.vertical   ; horizontal is correct
        MOVE.W    D2,D0
SetCursor_CRSRCORE.vertical:
        SWAP      D0
        CMP.W     D2,D0
        BLS.S     SetCursor_CRSRCORE.hotSpotOK  ; vertical is correct
        MOVE.W    D2,D0
SetCursor_CRSRCORE.hotSpotOK:
        SWAP      D0
        CMP.L     TheCrsr+hotSpot,D0
        BEQ.S     SetCursor_CRSRCORE.anyChange  ; the same hotSpot
        ADDQ.W    #1,D1
        MOVE.L    D0,TheCrsr+hotSpot
SetCursor_CRSRCORE.anyChange:
        TST.W     D1
        BEQ.S     SetCursor_CRSRCORE.exit       ; the same cursor: no work on the screen
        BSR.W     HideCursor_CRSRCORE           ; if the cursor was hidden, the two calls only change the level
        BSR.W     ShowCursor_CRSRCORE
SetCursor_CRSRCORE.exit:
        MOVEA.L   (SP)+,A0
        ADDA.W    #14,SP                        ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; ScrnAddress                                                                               $01B040
;
; Gives the address of the bits of the screen.
;
; FUNCTION ScrnAddress: Ptr
;
; In:    none. JScrnAddr in low memory points here
; Out:   4(SP).L  the address
; Uses:  none
; Apple: QuickDraw/Classic/CrsrCore.a:863-865
;---------------------------------------------------------------------------------------------------
ScrnAddress:
        MOVE.L    ScrnBase,4(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; ScrnSize                                                                                  $01B048
;
; Gives the width and the height of the main screen, in pixels.
;
; PROCEDURE ScrnSize(VAR hDots, vDots: INTEGER)
;
; In:    8(SP).L  address for the width
;        4(SP).L  address for the height
;        JScrnSize in low memory points here
; Out:   the 2 words. The routine removes the arguments
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/CCrsrCore.a:1990-2003
; Map:   SCRNSIZE
;---------------------------------------------------------------------------------------------------
ScrnSize:
        MOVE.L    (SP)+,D0                      ; the return address
        MOVEA.L   MainDevice,A0
        MOVEA.L   (A0),A0                       ; the device record of the main screen
        MOVEA.L   (SP)+,A1                      ; first the height, the last argument
        MOVE.W    gdRect+bottom(A0),D1
        SUB.W     gdRect+top(A0),D1
        MOVE.W    D1,(A1)
        MOVEA.L   (SP)+,A1                      ; then the width
        MOVE.W    gdRect+right(A0),D1
        SUB.W     gdRect+left(A0),D1
        MOVE.W    D1,(A1)
        MOVEA.L   D0,A0
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; ScrnBitMap                                                                                $01B06C
;
; Copies the bitmap of the main screen: the base address, the row size and the bounds.
;
; PROCEDURE ScrnBitMap(VAR x: BitMap)
;
; In:    4(SP).L  address for the bitmap, 14 bytes
; Out:   the bitmap. The routine removes the argument
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/CCrsrCore.a:2011-2025
; Map:   SCRNBITMAP
;---------------------------------------------------------------------------------------------------
ScrnBitMap:
        MOVE.L    (SP)+,D0                      ; the return address
        MOVEA.L   MainDevice,A0
        MOVEA.L   (A0),A0                       ; the device record of the main screen
        MOVEA.L   gdPMap(A0),A0
        MOVEA.L   (A0),A0                       ; its PixMap
        MOVEA.L   (SP)+,A1
        MOVE.L    (A0)+,(A1)+                   ; base address
        MOVE.W    (A0)+,D1
        ANDI.W    #$1FFF,D1                     ; the row size without the flag bits of a PixMap
        MOVE.W    D1,(A1)+
        MOVE.L    (A0)+,(A1)+                   ; bounds: top and left
        MOVE.L    (A0)+,(A1)+                   ; bottom and right
        MOVEA.L   D0,A0
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; CrsrVBLTask                                                                               $01B08E
;
; Moves the cursor on the screen. The vertical blank interrupt of the screen with the cursor calls
; it through JCrsrTask (SLOTVBLINT). For a movement, MouseDrvr only changes MTemp and copies
; CrsrCouple to CrsrNew.
;
; The distance that the cursor moves is not the distance that the mouse moves. A fast movement goes
; farther, by a factor from mckTable. At startup, a resource of type 'mcky' can replace this table.
; To find the speed, the routine uses the average of up to 8 ticks, because one tick has only
; some counts. The difference between the distance and the average does not disappear. The routine
; keeps one half of it in mckError. It adds this to the movement of this tick and to the calculation
; of the next tick.
;
; If the distance is 0, the routine does not copy RawMouse to Mouse. This is a fault. A technical
; note of Apple (DV 520) tells how a program moves the cursor to a position. The program writes the
; position to MTemp and RawMouse, and sets CrsrNew. In this ROM the cursor does not move until the
; mouse moves, unless the program also writes Mouse. A patch of Apple for this ROM replaces the full
; routine (Patches/PatchIIROM.a:737-741). The source of 1994 also copies the position.
;
; Horizontal and vertical have the same factor, thus the movement keeps its direction.
;
; If the new position is out of the screen, ScrnPin examines the other screens. If the position is
; on one of them, the cursor goes there, and ScrnPin does not come back to this routine.
;
; In:    CrsrNew     not 0 if the mouse moved
;        CrsrBusy    not 0 if a cursor routine is at work
;        CrsrCouple  0 if the cursor does not follow the mouse
;        MTemp       the new position, RawMouse the last one
; Out:   Mouse, RawMouse, MTemp  the new position of the cursor, in global coordinates
; Uses:  D0-D3, A0, A1, A3
; Apple: QuickDraw/CCrsrCore.a:158-330, with the one difference above and without the later limit
;        for the movement
;---------------------------------------------------------------------------------------------------
CrsrVBLTask:
        TST.B     CrsrNew
        BEQ.W     CrsrVBLTask.TrackDone         ; the mouse did not move
        TST.B     CrsrBusy
        BNE.W     CrsrVBLTask.TrackDone         ; a routine uses the cursor: try again at the next tick
        TST.B     CrsrCouple
        BEQ.W     CrsrVBLTask.NoComp            ; only draw the cursor again
        ; D0 = the horizontal movement, D1 = the vertical one.
        MOVE.W    MTemp+h,D0
        SUB.W     RawMouse+h,D0
        MOVE.W    MTemp,D1
        SUB.W     RawMouse,D1
        ; The distance, without a square root: the larger movement + half of the smaller one.
        MOVE.W    D0,D2
        BGE.S     CrsrVBLTask.AbslXl
        NEG.W     D2                            ; D2 = the horizontal distance
CrsrVBLTask.AbslXl:
        MOVE.W    D1,D3
        BGE.S     CrsrVBLTask.AbslYl
        NEG.W     D3
CrsrVBLTask.AbslYl:
        CMP.W     D2,D3
        BLS.S     CrsrVBLTask.MagDone
        EXG       D2,D3                         ; D2 = the larger one
CrsrVBLTask.MagDone:
        ASR.W     #1,D3
        ADD.W     D2,D3
        BEQ.W     CrsrVBLTask.NoComp            ; no movement: draw the cursor again
        MOVEA.L   MickeyBytes,A0
        MOVEM.L   D4-D5,-(SP)                   ; D4 and D5 are for the calculation only
        MOVE.W    (A0),D4                       ; D4 = the number of samples
        CMP.W     mckMaxCount(A0),D4
        BGE.S     CrsrVBLTask.CountOK
        ADDQ.W    #1,(A0)                       ; one sample more at the next tick
        ; Add the last distances to this one, and move each one to the next older position. The jump
        ; goes into the middle of the list, thus the routine adds only the samples in use.
CrsrVBLTask.CountOK:
        MOVE.W    D3,D5
        MOVE.W    D4,D2
        SUBQ.W    #1,D2
        ASL.W     #1,D2                         ; a BRA.S has 2 bytes
MouseSumJump:
        JMP       JTab_CRSRCORE(PC,D2.W)
JTab_CRSRCORE:
        BRA.S     CrsrVBLTask.E1                ; 1 sample: only the new one
MouseSum2:
        BRA.S     CrsrVBLTask.E2                ; 2 samples
MouseSum3:
        BRA.S     CrsrVBLTask.E3
MouseSum4:
        BRA.S     CrsrVBLTask.E4
MouseSum5:
        BRA.S     CrsrVBLTask.E5
MouseSum6:
        BRA.S     CrsrVBLTask.E6
MouseSum7:
        BRA.S     CrsrVBLTask.E7
E8_CRSRCORE:
        ADD.W     mckMag7(A0),D5                ; 8 samples: no jump
CrsrVBLTask.E7:
        ADD.W     mckMag6(A0),D5
        MOVE.W    mckMag6(A0),mckMag7(A0)
CrsrVBLTask.E6:
        ADD.W     mckMag5(A0),D5
        MOVE.W    mckMag5(A0),mckMag6(A0)
CrsrVBLTask.E5:
        ADD.W     mckMag4(A0),D5
        MOVE.W    mckMag4(A0),mckMag5(A0)
CrsrVBLTask.E4:
        ADD.W     mckMag3(A0),D5
        MOVE.W    mckMag3(A0),mckMag4(A0)
CrsrVBLTask.E3:
        ADD.W     mckMag2(A0),D5
        MOVE.W    mckMag2(A0),mckMag3(A0)
CrsrVBLTask.E2:
        ADD.W     mckMag1(A0),D5
        MOVE.W    mckMag1(A0),mckMag2(A0)
CrsrVBLTask.E1:
        MOVE.W    D3,mckMag1(A0)
        ; D5 = the average. Half of the divisor gives the nearest result.
        MOVE.W    D4,D2
        ASR.W     #1,D2
        ADD.W     D2,D5
        EXT.L     D5
        DIVU.W    D4,D5
        MOVE.W    D3,D4                         ; D4 = the true distance
        ; D3 = the average + half of the difference that remains.
        SUB.W     D5,D3                         ; the distance - the average
        ADD.W     mckError(A0),D3
        CMPI.W    #-1,D3                        ; -1 / 2 is -1 with ASR: without this, the error never becomes 0
        BNE.S     CrsrVBLTask.DivOK
        CLR.W     D3
CrsrVBLTask.DivOK:
        ASR.W     #1,D3
        MOVE.W    D3,mckError(A0)
        ADD.W     D5,D3
        CMPI.W    #255,D5
        BLS.S     CrsrVBLTask.MaxDone
        MOVE.B    #255,D5                       ; the compare below uses only the low byte
        ; Find the factor: the position of the first limit in the table that is not less than the
        ; average. The 4th and 5th limits of InitCrsrMgr are 255, thus the loop always stops with
        ; them.
CrsrVBLTask.MaxDone:
        MOVEA.L   MickeyBytes,A0
        ADDA.W    #mckTable,A0
        CLR.W     D2
CrsrVBLTask.search:
        ADDQ.B    #1,D2
        CMP.B     (A0)+,D5
        BHI.S     CrsrVBLTask.search
        ; New movement = movement * factor * D3 / the true distance.
        MULS.W    D2,D3                         ; factor * D3
        MULS.W    D3,D0                         ; horizontal
        DIVS.W    D4,D0
        MULS.W    D3,D1                         ; vertical
        DIVS.W    D4,D1
        MOVEM.L   (SP)+,D4-D5
        ADD.W     D0,RawMouse+h
        ADD.W     D1,RawMouse
        LEA       CrsrPin,A0                    ; the rectangle of the screen with the cursor
        MOVE.L    RawMouse,D0
        BSR.S     ScrnPin
        MOVE.L    D0,RawMouse
        MOVE.L    D0,MTemp                      ; the interrupts continue from here
        ; MouseMask and MouseOffset can put the cursor on a grid. InitCrsrMgr sets the mask to
        ; $FFFFFFFF, which has no effect.
        AND.L     MouseMask,D0
        MOVE.L    MouseOffset,D1
        BEQ.S     CrsrVBLTask.SkipPin           ; no offset
        ADD.L     D1,D0
        BSR.S     ScrnPin
CrsrVBLTask.SkipPin:
        MOVE.L    D0,Mouse
        ; Draw the cursor at the new position: hide, then show. After ObscureCursor the cursor is
        ; hidden, thus the routine does not hide it again. If a program called ShowCursor after
        ; ObscureCursor, the cursor is on the screen. Then it stays at its old position until the
        ; subsequent tick with a movement.
CrsrVBLTask.Repaint:
        TST.B     CrsrObscure
        BNE.S     SHOWIT_CRSRCORE
        BSR.W     HideCursor_CRSRCORE
SHOWIT_CRSRCORE:
        CLR.B     CrsrNew                       ; FindScreen comes here if the cursor is on a different screen
        CLR.B     CrsrObscure
        BSR.W     ShowCursor_CRSRCORE
        RTS
CrsrVBLTask.TrackDone:
        MOVEA.L   MickeyBytes,A0
        MOVE.W    #1,(A0)                       ; the subsequent movement starts with a new average
        CLR.W     mckError(A0)
        RTS
CrsrVBLTask.NoComp:
        MOVEA.L   MickeyBytes,A0
        MOVE.W    #1,(A0)
        CLR.W     mckError(A0)
        BRA.S     CrsrVBLTask.Repaint

;---------------------------------------------------------------------------------------------------
; ScrnPin                                                                                   $01B1EA
;
; Moves a point into the rectangle of the screen with the cursor. The right and bottom edges are not
; a part of the rectangle, thus the largest values are right - 1 and bottom - 1.
;
; Before it changes a coordinate, the routine calls FindScreen, because the point can be on
; another screen. If FindScreen finds a screen, it removes 2 return addresses from the stack and
; jumps into CrsrVBLTask. Thus only CrsrVBLTask can call this routine.
;
; Name:  Apple, CCrsrCore.a:337
; In:    D0.L  the point: vertical in the high word
;        A0    address of the rectangle
; Out:   D0.L  the point in the rectangle
; Uses:  D0-D3, A1, A3, and A0 if the cursor goes to another screen
; Apple: QuickDraw/CCrsrCore.a:337-365
;---------------------------------------------------------------------------------------------------
ScrnPin:
        CMP.W     left(A0),D0
        BGE.S     ScrnPin.LEFTOK
        BSR.S     FindScreen                    ; to the left of this screen: is it on another one?
        MOVE.W    left(A0),D0
ScrnPin.LEFTOK:
        CMP.W     right(A0),D0                  ; not past the left edge
        BLT.S     ScrnPin.RIGHTOK
        BSR.S     FindScreen                    ; to the right
        MOVE.W    right(A0),D0
        SUBQ.W    #1,D0
ScrnPin.RIGHTOK:
        SWAP      D0                            ; not past the right edge: now the vertical position
        CMP.W     (A0),D0
        BGE.S     ScrnPin.TOPOK
        SWAP      D0
        BSR.S     FindScreen                    ; above. The routine needs the point in its first form
        SWAP      D0
        MOVE.W    (A0),D0                       ; top
ScrnPin.TOPOK:
        CMP.W     bottom(A0),D0                 ; not above the top
        BLT.S     ScrnPin.BOTOK
        SWAP      D0
        BSR.S     FindScreen                    ; below
        SWAP      D0
        MOVE.W    bottom(A0),D0
        SUBQ.W    #1,D0
ScrnPin.BOTOK:
        SWAP      D0                            ; not below the bottom: the horizontal position is low again
        RTS

;---------------------------------------------------------------------------------------------------
; FindScreen                                                                                $01B228
;
; Looks for the active screen that contains a point. If there is one, the routine moves the cursor
; to it. If not, it returns, and ScrnPin limits the point.
;
; To change the screen, the routine hides the cursor and puts the position into the 3 mouse
; variables. It then puts the data of the new device into low memory. _AttachVBL makes the vertical
; blank of the new screen call CrsrVBLTask from now on. Then the routine goes to the end of
; CrsrVBLTask, which draws the cursor.
;
; Name:  Apple, CCrsrCore.a:373
; In:    D0.L  the point: vertical in the high word
;        (SP).L  return address into ScrnPin, 4(SP).L the one into CrsrVBLTask
; Out:   none, if no screen has the point. D0 and A0 do not change. If a screen has it, the routine
;        does not come back.
; Uses:  D1-D3, A1, A3. If a screen has the point: D0-D3, A0, A1, A3
; Apple: QuickDraw/CCrsrCore.a:373-428
;---------------------------------------------------------------------------------------------------
FindScreen:
        MOVE.W    D0,D3                         ; D3 = horizontal
        MOVE.L    D0,D1
        SWAP      D1                            ; D1 = vertical
        MOVE.L    DeviceList,D2
        BMI.S     FindScreen.NoDev              ; -1: no device
FindScreen.DoDev:
        MOVEA.L   D2,A3
        MOVEA.L   (A3),A3
        TST.W     gdFlags(A3)
        BPL.S     FindScreen.NxtDev             ; not an active device
        LEA       gdRect(A3),A1
        CMP.W     (A1)+,D1
        BLT.S     FindScreen.NxtDev             ; above it
        CMP.W     (A1)+,D3
        BLT.S     FindScreen.NxtDev             ; to the left of it
        CMP.W     (A1)+,D1
        BGE.S     FindScreen.NxtDev             ; below it
        CMP.W     (A1)+,D3
        BLT.S     FindScreen.GotDev             ; the point is on this screen
FindScreen.NxtDev:
        MOVE.L    gdNextGD(A3),D2
        BNE.S     FindScreen.DoDev
FindScreen.NoDev:
        RTS
        ; ShowCursor_CRSRCORE changes the depth and the row size only in the cursor record. Keep
        ; them in the device that the cursor leaves.
FindScreen.GotDev:
        MOVEA.L   CrsrPtr,A0
        MOVEA.L   (A0),A0
        MOVEA.L   CrsrDevice,A1
        MOVEA.L   (A1),A1
        MOVE.W    CCDEPTH(A0),gdCCDepth(A1)
        MOVE.W    CCBYTES(A0),gdCCBytes(A1)
        TST.B     CrsrObscure
        BNE.S     FindScreen.setMouse           ; ObscureCursor hid it: do not hide it again
        BSR.W     HideCursor_CRSRCORE
FindScreen.setMouse:
        SWAP      D3                            ; D3 = the point
        MOVE.W    D1,D3
        SWAP      D3
        MOVE.L    D3,MTemp
        MOVE.L    D3,RawMouse
        MOVE.L    D3,Mouse
        MOVE.L    D2,CrsrDevice                 ; the new device
        MOVEA.L   A3,A1                         ; A3 = its record
        JSR       SETCRSRDATA(PC)
        ; The slot of the new screen, from the device control entry of its driver.
        MOVE.W    (A3),D0                       ; gdRefNum
        NOT.W     D0                            ; the unit number: the driver number is -(unit number) - 1
        ASL.W     #2,D0
        MOVEA.L   UTableBase,A0
        MOVEA.L   0(A0,D0.W),A3                 ; the handle to the device control entry
        MOVEA.L   (A3),A0
        MOVEQ     #0,D0
        MOVE.B    dCtlSlot(A0),D0
        _AttachVBL
        ADDQ.W    #8,SP                         ; remove the 2 return addresses, into ScrnPin and into CrsrVBLTask
        BRA.W     SHOWIT_CRSRCORE

;---------------------------------------------------------------------------------------------------
; PinGuts                                                                                   $01B2B6
;
; Moves a point into a rectangle. The right and bottom edges are not a part of the rectangle, thus
; the largest values are right - 1 and bottom - 1.
;
; Name:  Apple, CCrsrCore.a:436
; In:    D0.L  the point: vertical in the high word
;        A0    address of the rectangle
; Out:   D0.L  the point in the rectangle
; Uses:  D0
; Apple: QuickDraw/CCrsrCore.a:436-458
;---------------------------------------------------------------------------------------------------
PinGuts:
        CMP.W     left(A0),D0
        BGE.S     PinGuts.checkRight
        MOVE.W    left(A0),D0
PinGuts.checkRight:
        CMP.W     right(A0),D0
        BLT.S     PinGuts.vertical
        MOVE.W    right(A0),D0
        SUBQ.W    #1,D0
PinGuts.vertical:
        SWAP      D0
        CMP.W     (A0),D0
        BGE.S     PinGuts.checkBottom
        MOVE.W    (A0),D0                       ; top
PinGuts.checkBottom:
        CMP.W     bottom(A0),D0
        BLT.S     PinGuts.exit
        MOVE.W    bottom(A0),D0
        SUBQ.W    #1,D0
PinGuts.exit:
        SWAP      D0
        RTS

;---------------------------------------------------------------------------------------------------
; PinRect                                                                                   $01B2E4
;
; Moves a point into a rectangle.
;
; FUNCTION PinRect(theRect: Rect; thePt: Point): LONGINT
;
; In:    8(SP).L  address of the rectangle
;        4(SP).L  the point
; Out:   $C(SP).L the point in the rectangle
; Uses:  D0, A0
; Apple: QuickDraw/Classic/CrsrCore.a:1117-1126
;---------------------------------------------------------------------------------------------------
PinRect:
        MOVE.L    4(SP),D0
        MOVEA.L   8(SP),A0
        BSR.S     PinGuts
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP                         ; remove the arguments
        MOVE.L    D0,(SP)                       ; the function result
        JMP       (A0)
