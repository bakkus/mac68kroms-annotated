; CRSRCORE.s
; Cursor: its image and mouse movement, screen calls, PinRect (QuickDraw/Classic/CrsrCore.a)
; $02679C-$026B6E
;
; This module puts the cursor on the screen and moves it with the mouse. It writes the cursor into
; the same bits that QuickDraw draws in, and keeps the bits below it. Thus QuickDraw must hide the
; cursor before it draws at that position.
;
; HOW THE CODE IS CALLED. The cursor traps are the 6 files from InitCursor.s to ObscureCursor.s,
; which jump through vectors in low memory. There are 8 vectors, from JHideCursor ($0800) to
; JCrsrObscure ($081C). InitCrsrMgr puts the addresses of this module there, from the table
; InitCrTable at the start of this file. The 60 Hz interrupt (VBLInt) calls CrsrVBLTask through
; JCrsrTask. ScrnBitMap and PinRect are traps too. PinRect moves a point into a rectangle.
;
; THE VARIABLES.
;
;     TheCrsr        the image, the mask and the hot spot of the cursor
;     CrsrState      the level: 0 = shown, less than 0 = hidden
;     CrsrVis        not 0: the cursor is on the screen now
;     CrsrObscure    not 0: ObscureCursor hid the cursor until the mouse moves
;     CrsrBusy       not 0: a routine changes the cursor, thus the interrupt must not touch it
;     CrsrRect       the area on the screen with the cursor, empty if there is none
;     CrsrSave       the bits of the screen below the cursor, 16 longs
;     CrsrAddr       the address of these bits on the screen
;     CrsrNew        not 0: the mouse moved
;     CrsrCouple     0: the cursor does not follow the mouse
;
; THE LEVEL. HideCursor subtracts 1 from CrsrState, and ShowCursor adds 1, up to 0. Thus a program
; calls ShowCursor one time for each hide. ShieldCursor hides the cursor only if its area touches a
; rectangle. But it always subtracts 1. If the cursor does not touch, it stays on the screen with a
; level below 0. If the mouse moves at that time, CrsrVBLTask removes the cursor, and it cannot come
; back before ShowCursor. Thus it cannot move into the area where the program draws.
;
; FROM THE MOUSE TO THE SCREEN. There are 3 positions. MouseDrvr in KBDMNGR.s adds each movement to
; MTemp and copies CrsrCouple to CrsrNew. At the next 60 Hz interrupt, CrsrVBLTask does these steps,
; if CrsrBusy is 0:
;
;     1. The movement is MTemp - RawMouse. Its length is the larger part + half of the smaller one.
;     2. The average of up to 8 lengths selects a factor from the table at MickeyBytes. A fast
;        movement gets a larger factor.
;     3. RawMouse changes by the new movement, but stays in CrsrPin. MTemp gets the same value.
;     4. MouseMask and MouseOffset change this position, and the result goes into Mouse.
;     5. HideCursor and ShowCursor draw the cursor at Mouse. If ObscureCursor hid it, only
;        ShowCursor is necessary.
;
; If MTemp and RawMouse are the same, there is no factor, and RawMouse goes to Mouse. A program can
; thus put the cursor at a position: it writes the position to the 2 variables and sets CrsrNew.
; CrsrCouple must not be 0.
;
; THE SCREEN. RowBits and ColLines give its width and height. The 80 bytes of a row are in the code
; of HideCursor_CRSRCORE and ShowCursor_CRSRCORE. ScrnBitMap reads them from ScreenRow.
;
; THE POWER MANAGER. If SetCursor changes the cursor, it calls _IdleUpdate, because a new cursor is
; activity. It also sets watchCrsr if the address of the image is in RAMwatchPtr or ROMwatchPtr. The
; ROM does not write these 2 variables. The patch of Apple for this ROM puts the addresses of 'CURS'
; 4 of the System file and of the ROM there (PatchPortableROM.a:263-265).
;
; FAULTS. ShowCursor_CRSRCORE has a fault.

CRSRCORE:
InitCrTable:
        ; The offsets of the 8 cursor routines, from the start of this table. At the start of the
        ; system, InitCrsrMgr changes them to addresses and puts them in low memory, from $0800 to
        ; $081F. The cursor traps jump through these addresses. This table is not a part of the
        ; pictures.
        DC.W      HideCursor_CRSRCORE-InitCrTable ; $0800 JHideCursor
        DC.W      ShowCursor_CRSRCORE-InitCrTable ; $0804 JShowCursor
        DC.W      ShieldCursor_CRSRCORE-InitCrTable ; $0808 JShieldCursor
        DC.W      ScrnAddress-InitCrTable       ; $080C JScrnAddr
        DC.W      ScrnSize-InitCrTable          ; $0810 JScrnSize
        DC.W      InitCursor_CRSRCORE-InitCrTable ; $0814 JInitCrsr
        DC.W      SetCursor_CRSRCORE-InitCrTable ; $0818 JSetCrsr
        DC.W      ObscureCursor_CRSRCORE-InitCrTable ; $081C JCrsrObscure

;---------------------------------------------------------------------------------------------------
; ObscureCursor_CRSRCORE                                                                    $0267AC
;
; Hides the cursor until the mouse moves. CrsrVBLTask shows it again. A second call before that has
; no effect. Thus a program can call it for each character that the user types. The routine
; continues in HideCursor_CRSRCORE.
;
; Name:  Apple, CrsrCore.a:209 (ObscureCursor)
; In:    none. JCrsrObscure in low memory points here
; Out:   none
; Uses:  none
; Apple: QuickDraw/Classic/CrsrCore.a:202-218
;---------------------------------------------------------------------------------------------------
ObscureCursor_CRSRCORE:
        MOVE.B    #1,CrsrBusy                   ; CrsrVBLTask must not touch the cursor
        BSET      #0,CrsrObscure
        BNE.S     DoneHide                      ; not the first call: no effect

;---------------------------------------------------------------------------------------------------
; HideCursor_CRSRCORE                                                                       $0267BA
;
; Hides the cursor one level more. If the cursor is on the screen, the routine writes the saved bits
; back. A program calls ShowCursor_CRSRCORE one time for each call of this routine.
;
; Name:  Apple, CrsrCore.a:228 (HideCursor)
; In:    none. JHideCursor in low memory points here
; Out:   CrsrState  the hide level, 1 less
; Uses:  none
; Apple: QuickDraw/Classic/CrsrCore.a:228-258
;---------------------------------------------------------------------------------------------------
HideCursor_CRSRCORE:
        MOVE.B    #1,CrsrBusy                   ; CrsrVBLTask must not touch the cursor
        TST.B     CrsrVis
        BEQ.S     HideCursor_CRSRCORE.NOHIDE    ; not on the screen: only count
        MOVEM.L   D0-D1/A0-A1,-(SP)
        LEA       CrsrRect,A1
        MOVE.W    (A1),D1                       ; top
        CLR.L     (A1)+                         ; CrsrRect becomes empty: ShieldCursor examines it
        SUB.W     (A1),D1                       ; top - bottom
        CLR.L     (A1)
        NEG.W     D1                            ; D1 = the number of rows
        BEQ.S     HideCursor_CRSRCORE.DRKXLPLYTKC ; no row was visible
        MOVEA.L   CrsrAddr,A1
        LEA       CrsrSave,A0
        MOVEQ     #80,D0                        ; bytes of a row on the screen
HideCursor_CRSRCORE.ERASLP:
        MOVE.L    (A0)+,(A1)                    ; 32 points in each row
        ADDA.W    D0,A1
        SUBQ.W    #1,D1
        BGT.S     HideCursor_CRSRCORE.ERASLP
HideCursor_CRSRCORE.DRKXLPLYTKC:
        CLR.B     CrsrVis                       ; the cursor does not show
        MOVEM.L   (SP)+,D0-D1/A0-A1
HideCursor_CRSRCORE.NOHIDE:
        SUBQ.W    #1,CrsrState                  ; count the call
DoneHide:
        CLR.B     CrsrBusy
        RTS

;---------------------------------------------------------------------------------------------------
; InitCursor_CRSRCORE                                                                       $0267FE
;
; Shows the cursor after any number of calls to HideCursor. It sets the hide level to 0 and
; continues in ShowCursor_CRSRCORE.
;
; Name:  Apple, CrsrCore.a:306 (InitCursor)
; In:    none. JInitCrsr in low memory points here
; Out:   none
; Uses:  none
; Apple: QuickDraw/Classic/CrsrCore.a:306-317
;---------------------------------------------------------------------------------------------------
InitCursor_CRSRCORE:
        MOVE.B    #1,CrsrBusy
        CLR.B     CrsrObscure
        CLR.W     CrsrState                     ; ShowCursor_CRSRCORE adds 1, and then sets 0 again

;---------------------------------------------------------------------------------------------------
; ShowCursor_CRSRCORE                                                                       $02680C
;
; Shows the cursor one level more. If the level comes to 0, the routine saves the bits of the screen
; below the cursor. Then it draws the cursor at the position in Mouse.
;
; The routine always saves and writes 32 points in each row, at a left edge that is a multiple of
; 16. A cursor of 16 points at any position is in this area. At the edges of the screen, it moves
; the area to the inner side and removes the bits that are not on the screen.
;
; There is a fault: the routine does not clear CrsrObscure. If it shows a cursor that ObscureCursor
; hid, the next ObscureCursor has no effect until the mouse moves. A system patch clears the flag
; (AllB&WQDPatch.a:2102-2117).
;
; Name:  Apple, CrsrCore.a:328 (ShowCursor)
; In:    none. JShowCursor in low memory points here
;        Mouse, TheCrsr, ScrnBase, RowBits, ColLines
; Out:   CrsrState  the hide level, 1 more, but not more than 0
;        CrsrRect   the area on the screen that has saved bits
;        CrsrSave   the saved bits
; Uses:  none
; Apple: QuickDraw/Classic/CrsrCore.a:328-445. The size of the screen comes from RowBits and
;        ColLines, but the 80 bytes of a row are in the code.
;---------------------------------------------------------------------------------------------------
ShowCursor_CRSRCORE:
        MOVE.B    #1,CrsrBusy
        ADDQ.W    #1,CrsrState
        BLT.S     DoneHide                      ; the level is below 0: no change on the screen
        CLR.W     CrsrState
        TST.B     CrsrVis                       ; the screen shows the cursor: no work
        BNE.S     DoneHide
        MOVEM.L   D0-D5/A0-A3,-(SP)
        MOVEQ     #16,D5                        ; used until $026888
        LEA       CrsrSave,A0
        LEA       TheCrsr,A2                    ; A2 = the image
        LEA       TheCrsr+mask,A3               ; A3 = the mask
        ; Horizontal. D0 = the left edge of the cursor. D2 = the number of bits to shift left, 1 to
        ; 16. D3 = the 16 bits of a long that the cursor uses.
        MOVE.W    Mouse+h,D0
        SUB.W     TheCrsr+hotSpot+h,D0
        MOVEQ     #$F,D2                        ; the position in a word
        AND.W     D0,D2
        NEG.W     D2
        ADD.W     D5,D2
        MOVEQ     #0,D3                         ; D3 = $0000FFFF, in 4 bytes of code
        SUBQ.W    #1,D3
        LSL.L     D2,D3
        ANDI.W    #$FFF0,D0                     ; a multiple of 16
        BGE.S     ShowCursor_CRSRCORE.checkRight ; no part is to the left of the screen
        ; A part of the cursor is to the left of the screen. The area moves 16 points to the right,
        ; thus the mask moves 16 bits to the left. The bits that leave the long are the bits that
        ; are not visible.
        MOVEQ     #0,D0
        SWAP      D3
        SUB.W     D3,D3                         ; low word = 0
        ADD.W     D5,D2                         ; 16 bits more
ShowCursor_CRSRCORE.checkRight:
        MOVE.W    RowBits,D1
        SUBI.W    #32,D1
        CMP.W     D1,D0                         ; is the area after the right side of the screen?
        BLE.S     ShowCursor_CRSRCORE.vertical  ; the area is on the screen
        MOVE.W    RowBits,D0                    ; yes: the last 32 points
        SUBI.W    #32,D0
        SUB.W     D3,D3                         ; low word = 0
        SWAP      D3
        ADD.W     D5,D2
        ; Vertical. D4 = the number of visible rows.
ShowCursor_CRSRCORE.vertical:
        MOVE.W    D5,D4                         ; 16
        MOVE.W    Mouse,D1
        SUB.W     TheCrsr+hotSpot,D1            ; D1 = the top edge of the cursor
        BGE.S     ShowCursor_CRSRCORE.checkBottom ; not above the screen
        ADD.W     D1,D4                         ; D1 is negative: decrease the number of rows
        ADD.W     D1,D1                         ; a row has 2 bytes
        SUBA.W    D1,A2                         ; start at the first visible row
        SUBA.W    D1,A3
        MOVEQ     #0,D1                         ; the top of the screen
ShowCursor_CRSRCORE.checkBottom:
        MOVE.W    ColLines,D5                   ; the last position with 16 visible rows
        SUBI.W    #$10,D5
        CMP.W     D5,D1
        BLE.S     ShowCursor_CRSRCORE.setRect   ; no part is below the screen
        MOVE.W    ColLines,D4
        SUB.W     D1,D4                         ; only the rows above the bottom of the screen
ShowCursor_CRSRCORE.setRect:
        LEA       CrsrRect,A1
        MOVE.W    D1,(A1)+                      ; top
        MOVE.W    D0,(A1)+                      ; left
        MOVE.W    D1,(A1)                       ; bottom
        ADD.W     D4,(A1)+
        MOVE.W    D0,(A1)                       ; right
        ADDI.W    #32,(A1)
        ; The address on the screen. HideCursor_CRSRCORE uses CrsrAddr to write the saved bits back.
        MOVEA.L   ScrnBase,A1
        LSR.W     #3,D0                         ; bytes
        ADDA.W    D0,A1
        MOVEQ     #80,D5                        ; bytes of a row on the screen
        MULU.W    D5,D1
        ADDA.L    D1,A1
        MOVE.L    A1,CrsrAddr
        BRA.S     ShowCursor_CRSRCORE.nextRow   ; there can be no rows
        ; For each row: move the image and the mask to their position. Then screen = (screen AND NOT
        ; mask) XOR image. Where the mask is 0, an image bit of 1 inverts the screen.
ShowCursor_CRSRCORE.drawRow:
        MOVE.W    (A2)+,D0
        ROL.L     D2,D0                         ; the high word has old bits, the AND removes them
        AND.L     D3,D0
        MOVE.W    (A3)+,D1
        ROL.L     D2,D1
        AND.L     D3,D1
        NOT.L     D1
        MOVE.L    (A1),(A0)+                    ; save the screen
        AND.L     D1,(A1)
        EOR.L     D0,(A1)
        ADDA.W    D5,A1
ShowCursor_CRSRCORE.nextRow:
        DBF       D4,ShowCursor_CRSRCORE.drawRow
        MOVE.B    #1,CrsrVis
        MOVEM.L   (SP)+,D0-D5/A0-A3
        CLR.B     CrsrBusy
        RTS

;---------------------------------------------------------------------------------------------------
; ShieldCursor_CRSRCORE                                                                     $0268EA
;
; Hides the cursor if its area in CrsrRect touches a rectangle. The area is 32 points wide, thus the
; 16 points of the cursor can be out of the rectangle. A program draws in this rectangle, and then
; calls ShowCursor. In the other case, the routine only lowers the hide level, and the cursor stays
; on the screen. Thus the program must call ShowCursor after each call, the same as after
; HideCursor.
;
; PROCEDURE ShieldCursor(left, top, right, bottom: INTEGER)
;
; Name:  Apple, CrsrCore.a:739 (ShieldCursor)
; In:    $A(SP).W  left of the rectangle, in global coordinates
;        8(SP).W   top
;        6(SP).W   right
;        4(SP).W   bottom
;        CrsrRect  the area of the cursor. JShieldCursor in low memory points here
; Out:   none
; Uses:  none
; Apple: QuickDraw/Classic/CrsrCore.a:739-774
;---------------------------------------------------------------------------------------------------
ShieldCursor_CRSRCORE:
        MOVEM.L   D0/A0,-(SP)
        LEA       CrsrRect,A0
        MOVE.W    $C(SP),D0                     ; bottom of the rectangle. 8 bytes of registers are on the stack
        CMP.W     (A0)+,D0
        BLT.S     ShieldCursor_CRSRCORE.NOSECT  ; the rectangle is above the cursor
        MOVE.W    RowBits,D0                    ; the width of the screen
        SUBI.W    #$10,D0
        CMP.W     (A0),D0
        BLE.S     ShieldCursor_CRSRCORE.SECT    ; the area starts in the last 16 pixels of the row. Not possible: ShowCursor_CRSRCORE puts it 32 or more from the end
        MOVE.W    $E(SP),D0                     ; right of the rectangle
        CMP.W     (A0)+,D0
        BLE.S     ShieldCursor_CRSRCORE.NOSECT  ; the rectangle is to the left of the cursor
        MOVE.W    $10(SP),D0                    ; top of the rectangle
        CMP.W     (A0)+,D0
        BGE.S     ShieldCursor_CRSRCORE.NOSECT  ; the rectangle is below the cursor
        MOVE.W    $12(SP),D0                    ; left of the rectangle
        CMP.W     (A0),D0
        BGE.S     ShieldCursor_CRSRCORE.NOSECT  ; the rectangle is to the right of the cursor
ShieldCursor_CRSRCORE.SECT:
        BSR.W     HideCursor_CRSRCORE           ; the rectangle touches the cursor
        BRA.S     ShieldCursor_CRSRCORE.DONE
ShieldCursor_CRSRCORE.NOSECT:
        SUBQ.W    #1,CrsrState                  ; only count
ShieldCursor_CRSRCORE.DONE:
        MOVEM.L   (SP)+,D0/A0
        MOVE.L    (SP)+,(SP)                    ; remove the arguments: 4 bytes
        MOVE.L    (SP)+,(SP)                    ; and 4 more
        RTS

;---------------------------------------------------------------------------------------------------
; SetCursor_CRSRCORE                                                                        $026932
;
; Sets the image, the mask and the hot spot of the cursor. If one of them is different from before,
; it hides and shows the cursor. If CrsrState is 0, the new image comes on the screen. The change is
; also activity of the user for the Power Manager (_IdleUpdate).
;
; If the image is the watch, the routine sets watchCrsr in the variables of the Power Manager.
; IdleMind reads it only while the mouse button is down. Thus the watch alone does not prevent the
; idle speed. The routine only compares the address of the image with RAMwatchPtr and ROMwatchPtr.
; No instruction of the ROM writes these 2 addresses. The patch of Apple for this ROM
; puts them there (PatchPortableROM.a:263-265). A program with its own copy of the
; watch does not have this effect.
;
; The routine ignores the arguments for the height and the mask. It always copies 64 bytes from the
; address of the image, because the mask comes after the image in a Cursor record.
;
; PROCEDURE SetCursor(hotSpot: Point; height: INTEGER; data: Ptr; mask: Ptr)
;
; Name:  Apple, CrsrCore.a:788 (SetCursor)
; In:    $E(SP).L  hotSpot
;        $C(SP).W  height, not used
;        8(SP).L   address of the image and the mask
;        4(SP).L   address of the mask, not used
;        JSetCrsr in low memory points here
; Out:   TheCrsr   the new cursor
;        watchCrsr  not 0 = the watch
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/CrsrCore.a:775-855. The source gives the order of the arguments.
;---------------------------------------------------------------------------------------------------
SetCursor_CRSRCORE:
        MOVEA.L   8(SP),A0
        MOVEA.L   PmgrBase,A1
        SF        watchCrsr(A1)                 ; not the watch
        MOVE.L    A0,D0
        _StripAddress                           ; removes the high byte of the address
        CMP.L     RAMwatchPtr(A1),D0
        BEQ.S     SetCursor_CRSRCORE.isWatch
        CMP.L     ROMwatchPtr(A1),D0
        BNE.S     SetCursor_CRSRCORE.copyCursor
SetCursor_CRSRCORE.isWatch:
        ST        watchCrsr(A1)
SetCursor_CRSRCORE.copyCursor:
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
        _IdleUpdate                             ; a new cursor is activity: the idle time starts again
SetCursor_CRSRCORE.exit:
        MOVEA.L   (SP)+,A0
        ADDA.W    #14,SP                        ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; ScrnAddress                                                                               $0269A0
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
; ScrnSize                                                                                  $0269A8
;
; Gives the size of the screen in pixels, from low memory.
;
; PROCEDURE ScrnSize(VAR hDots, vDots: INTEGER)
;
; In:    8(SP).L  address of hDots
;        4(SP).L  address of vDots. JScrnSize in low memory points here
; Out:   hDots    RowBits
;        vDots    ColLines
; Uses:  A0, A1
; Apple: QuickDraw/Classic/CrsrCore.a:874-880
;---------------------------------------------------------------------------------------------------
ScrnSize:
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0                      ; vDots
        MOVE.W    ColLines,(A0)
        MOVEA.L   (SP)+,A0                      ; hDots
ScrnCmn:
        MOVE.W    RowBits,(A0)
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; ScrnBitMap                                                                                $0269B8
;
; Fills a BitMap record that describes the screen. It uses the end of ScrnSize for the last word.
;
; PROCEDURE ScrnBitMap(VAR x: BitMap)
;
; In:    4(SP).L  address of the record
; Out:   the record
; Uses:  A0, A1
; Apple: QuickDraw/Classic/CrsrCore.a:888-895.
;---------------------------------------------------------------------------------------------------
ScrnBitMap:
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0
        MOVE.L    ScrnBase,(A0)+                ; baseAddr
        MOVE.W    ScreenRow,(A0)+               ; rowBytes
        CLR.L     (A0)+                         ; top and left of bounds
        MOVE.W    ColLines,(A0)+                ; bottom
        BRA.S     ScrnCmn                       ; right, and return

;---------------------------------------------------------------------------------------------------
; CrsrVBLTask                                                                               $0269CC
;
; Moves the cursor on the screen. The 60 Hz interrupt (VBLInt) calls it through JCrsrTask. MouseDrvr
; in KBDMNGR.s only adds the movement to MTemp and copies CrsrCouple to CrsrNew.
;
; The distance that the cursor moves is not the distance that the mouse moves. A fast movement goes
; farther, by a factor from mckTable. At startup, a resource of type 'mcky' can replace this table.
; To find the speed, the routine uses the average of up to 8 ticks, because one tick has only
; some counts. The difference between the distance and the average does not disappear. The routine
; keeps one half of it in mckError. It adds this to the movement of this tick and to the calculation
; of the next tick.
;
; If the distance is 0, the routine only copies RawMouse to Mouse, and the average starts again.
; Thus a program can move the cursor to a position: it writes the position to MTemp and RawMouse,
; and sets CrsrNew. CrsrCouple must not be 0. A technical note of Apple (DV 520) tells this method.
;
; Horizontal and vertical have the same factor, thus the movement keeps its direction.
;
; In:    CrsrNew     not 0 if the mouse moved
;        CrsrBusy    not 0 if a cursor routine is at work
;        CrsrCouple  0 if the cursor does not follow the mouse
;        MTemp       the new position, RawMouse the last one
; Out:   Mouse, RawMouse, MTemp  the new position of the cursor
; Uses:  D0-D3, A0
; Apple: QuickDraw/Classic/CrsrCore.a:919-1080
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
        MOVEA.L   MickeyBytes,A0
        CMP.W     D2,D3
        BLS.S     CrsrVBLTask.MagDone
        EXG       D2,D3                         ; D2 = the larger one
CrsrVBLTask.MagDone:
        ASR.W     #1,D3
        ADD.W     D2,D3
        BNE.S     CrsrVBLTask.DoComp            ; there is a movement
        MOVE.W    #1,(A0)                       ; no movement: 1 sample at the next tick
        CLR.W     mckError(A0)                  ; and no distance that remains
        BRA.W     CrsrVBLTask.DoPin             ; use the position
CrsrVBLTask.DoComp:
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
CrsrVBLTask.DoPin:
        LEA       CrsrPin,A0                    ; the rectangle that limits the cursor
        MOVE.L    RawMouse,D0
        BSR.S     PinGuts
        MOVE.L    D0,RawMouse
        MOVE.L    D0,MTemp                      ; the interrupts continue from here
        ; MouseMask and MouseOffset can put the cursor on a grid. InitCrsrMgr sets the mask to
        ; $FFFFFFFF, which has no effect.
        AND.L     MouseMask,D0
        MOVE.L    MouseOffset,D1
        BEQ.S     CrsrVBLTask.SkipPin           ; no offset
        ADD.L     D1,D0
        BSR.S     PinGuts
CrsrVBLTask.SkipPin:
        MOVE.L    D0,Mouse
        ; Draw the cursor at the new position: hide, then show. After ObscureCursor the cursor is
        ; hidden, thus the routine does not hide it again. If a program called ShowCursor after
        ; ObscureCursor, the cursor is on the screen. Then it stays at its old position until the
        ; subsequent tick with a movement.
CrsrVBLTask.Repaint:
        TST.B     CrsrObscure
        BNE.S     CrsrVBLTask.Unpainted
        _HideCursor
CrsrVBLTask.Unpainted:
        CLR.B     CrsrNew
        CLR.B     CrsrObscure
        _ShowCursor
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
; PinGuts                                                                                   $026B2E
;
; Moves a point into a rectangle. The right and bottom edges are not a part of the rectangle, thus
; the largest values are right - 1 and bottom - 1.
;
; In:    D0.L  the point: vertical in the high word
;        A0    address of the rectangle
; Out:   D0.L  the point in the rectangle
; Uses:  D0
; Apple: QuickDraw/Classic/CrsrCore.a:1089-1111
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
; PinRect                                                                                   $026B5C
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
