; CRSRCORE.s
; Cursor: its image and mouse movement, screen calls, PinRect (QuickDraw/Classic/CrsrCore.a)
; $018DBC-$019150
;
; This module puts the cursor on the screen and moves it with the mouse. It writes the cursor into
; the same bits that QuickDraw draws in, and keeps the bits below it. Thus QuickDraw must hide the
; cursor before it draws at that position.
;
; HOW THE CODE IS CALLED. The cursor traps are in the 6 files from InitCursor.s to ObscureCursor.s.
; They jump through vectors in low memory. There are 8 vectors, from JHideCursor ($0800) to
; JCrsrObscure ($081C). InitCrsrMgr puts the addresses of this module there, from the offsets in
; InitCrTable. The vertical blank interrupt calls CrsrVBLTask through JCrsrTask. ScrnBitMap and
; PinRect are traps too. PinRect moves a point into a rectangle.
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
; FROM THE MOUSE TO THE SCREEN. There are 3 positions. MouseDrvr in KBDMNGR.s adds each
; movement to MTemp and copies CrsrCouple to CrsrNew. At the next vertical blank, CrsrVBLTask does
; these steps:
;
;     1. The movement is MTemp - RawMouse. Its length is the larger part + half of the smaller one.
;     2. The average of up to 8 lengths selects a factor from the table at MickeyBytes. A fast
;        movement gets a larger factor.
;     3. RawMouse changes by the new movement, but stays in CrsrPin. MTemp gets the same value.
;     4. MouseMask and MouseOffset change this position, and the result goes into Mouse.
;     5. HideCursor and ShowCursor draw the cursor at Mouse. If ObscureCursor hid it, only
;        ShowCursor is necessary.
;
; THE SCREEN. The numbers 512, 342 and 64 bytes for a row are in the code. Only ScrnBitMap reads
; ScreenRow in this module.
;
; WHERE TO START. Read CoreHideCursor and CoreShowCursor, then CrsrVBLTask.
;
; FAULTS. CrsrVBLTask and CoreShowCursor have faults.

CRSRCORE:
InitCrTable:
        ; The offsets of the cursor routines. At the start of the system, InitCrsrMgr changes them
        ; to addresses and puts them in low memory, from $0800.
        DC.W    CoreHideCursor-InitCrTable      ; $0800 JHideCursor
        DC.W    CoreShowCursor-InitCrTable      ; $0804 JShowCursor
        DC.W    CoreShieldCursor-InitCrTable    ; $0808 JShieldCursor
        DC.W    ScrnAddress-InitCrTable         ; $080C JScrnAddr
        DC.W    ScrnSize-InitCrTable            ; $0810 JScrnSize
        DC.W    CoreInitCursor-InitCrTable      ; $0814 JInitCrsr
        DC.W    CoreSetCursor-InitCrTable       ; $0818 JSetCrsr
        DC.W    CoreObscureCursor-InitCrTable   ; $081C JCrsrObscure

;---------------------------------------------------------------------------------------------------
; CoreObscureCursor                                                                         $018DCC
;
; Hides the cursor until the mouse moves. CrsrVBLTask shows it again. A second call before that has
; no effect. Thus a program can call it for each character that the user types. The routine
; continues in CoreHideCursor.
;
; Name:  ours. ObscureCursor in Apple's source
; In:    none. JCrsrObscure in low memory points here
; Out:   none
; Uses:  none
; Apple: QuickDraw/Classic/CrsrCore.a:202-218
;---------------------------------------------------------------------------------------------------
CoreObscureCursor:
        MOVE.B    #1,CrsrBusy                   ; CrsrVBLTask must not touch the cursor
        BSET      #0,CrsrObscure
        BNE.S     CoreCursorDone                ; not the first call: no effect

;---------------------------------------------------------------------------------------------------
; CoreHideCursor                                                                            $018DDA
;
; Hides the cursor one level more. If the cursor is on the screen, the routine writes the saved bits
; back. A program calls CoreShowCursor one time for each call of this routine.
;
; Name:  ours. HideCursor in Apple's source
; In:    none. JHideCursor in low memory points here
; Out:   CrsrState  the hide level, 1 less
; Uses:  none
; Apple: QuickDraw/Classic/CrsrCore.a:228-258
;---------------------------------------------------------------------------------------------------
CoreHideCursor:
        MOVE.B    #1,CrsrBusy                   ; CrsrVBLTask must not touch the cursor
        TST.B     CrsrVis
        BEQ.S     CoreHideCursor.count          ; not on the screen: only count
        MOVEM.L   D0-D1/A0-A1,-(SP)
        LEA       CrsrRect,A1
        MOVE.W    (A1),D1                       ; top
        CLR.L     (A1)+                         ; CrsrRect becomes empty: ShieldCursor examines it
        SUB.W     (A1),D1                       ; top - bottom
        CLR.L     (A1)
        NEG.W     D1                            ; D1 = the number of rows
        BEQ.S     CoreHideCursor.notVisible     ; no row was visible
        MOVEA.L   CrsrAddr,A1
        LEA       CrsrSave,A0
        MOVEQ     #64,D0                        ; bytes in a screen row
CoreHideCursor.restoreRow:
        MOVE.L    (A0)+,(A1)                    ; 32 points in each row
        ADDA.W    D0,A1
        SUBQ.W    #1,D1
        BGT.S     CoreHideCursor.restoreRow
CoreHideCursor.notVisible:
        CLR.B     CrsrVis
        MOVEM.L   (SP)+,D0-D1/A0-A1
CoreHideCursor.count:
        SUBQ.W    #1,CrsrState
CoreCursorDone:
        CLR.B     CrsrBusy
        RTS

;---------------------------------------------------------------------------------------------------
; CoreInitCursor                                                                            $018E1E
;
; Shows the cursor after any number of calls to HideCursor. It sets the hide level to 0 and
; continues in CoreShowCursor.
;
; Name:  ours. InitCursor in Apple's source
; In:    none. JInitCrsr in low memory points here
; Out:   none
; Uses:  none
; Apple: QuickDraw/Classic/CrsrCore.a:306-317
;---------------------------------------------------------------------------------------------------
CoreInitCursor:
        MOVE.B    #1,CrsrBusy
        CLR.B     CrsrObscure
        CLR.W     CrsrState                     ; CoreShowCursor adds 1, and then sets 0 again

;---------------------------------------------------------------------------------------------------
; CoreShowCursor                                                                            $018E2C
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
; Name:  ours. ShowCursor in Apple's source
; In:    none. JShowCursor in low memory points here
;        Mouse, TheCrsr, ScrnBase
; Out:   CrsrState  the hide level, 1 more, but not more than 0
;        CrsrRect   the area on the screen that has saved bits
;        CrsrSave   the saved bits
; Uses:  none
; Apple: QuickDraw/Classic/CrsrCore.a:328-445. The ROM has fixed numbers for the size of the screen.
;---------------------------------------------------------------------------------------------------
CoreShowCursor:
        MOVE.B    #1,CrsrBusy
        ADDQ.W    #1,CrsrState
        BLT.S     CoreCursorDone                ; the level is below 0: no change on the screen
        CLR.W     CrsrState
        TST.B     CrsrVis                       ; the screen shows the cursor: no work
        BNE.S     CoreCursorDone
        MOVEM.L   D0-D5/A0-A3,-(SP)
        MOVEQ     #16,D5                        ; used until $018EC4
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
        BGE.S     CoreShowCursor.checkRight     ; no part is to the left of the screen
        ; A part of the cursor is to the left of the screen. The area moves 16 points to the right,
        ; thus the mask moves 16 bits to the left. The bits that leave the long are the bits that
        ; are not visible.
        MOVEQ     #0,D0
        SWAP      D3
        SUB.W     D3,D3                         ; low word = 0
        ADD.W     D5,D2                         ; 16 bits more
CoreShowCursor.checkRight:
        CMPI.W    #480,D0                       ; 512 - 32
        BLE.S     CoreShowCursor.vertical       ; the area is on the screen
        ; A part of the area is to the right of the screen. It moves 16 points to the left, and the
        ; mask moves 16 bits to the right. ROL by 16 more has the same effect as a shift to the
        ; right.
        MOVE.W    #480,D0
        SUB.W     D3,D3                         ; low word = 0
        SWAP      D3
        ADD.W     D5,D2
        ; Vertical. D4 = the number of visible rows.
CoreShowCursor.vertical:
        MOVE.W    D5,D4                         ; 16
        MOVE.W    Mouse,D1
        SUB.W     TheCrsr+hotSpot,D1            ; D1 = the top edge of the cursor
        BGE.S     CoreShowCursor.checkBottom    ; not above the screen
        ADD.W     D1,D4                         ; D1 is negative: decrease the number of rows
        ADD.W     D1,D1                         ; a row has 2 bytes
        SUBA.W    D1,A2                         ; start at the first visible row
        SUBA.W    D1,A3
        MOVEQ     #0,D1                         ; the top of the screen
CoreShowCursor.checkBottom:
        CMPI.W    #326,D1                       ; 342 - 16
        BLE.S     CoreShowCursor.setRect
        MOVE.W    #342,D4
        SUB.W     D1,D4                         ; only the rows above the bottom of the screen
CoreShowCursor.setRect:
        LEA       CrsrRect,A1
        MOVE.W    D1,(A1)+                      ; top
        MOVE.W    D0,(A1)+                      ; left
        MOVE.W    D1,(A1)                       ; bottom
        ADD.W     D4,(A1)+
        MOVE.W    D0,(A1)                       ; right
        ADDI.W    #32,(A1)
        ; The address on the screen. CoreHideCursor uses CrsrAddr to write the saved bits back.
        MOVEA.L   ScrnBase,A1
        LSR.W     #3,D0                         ; bytes
        ADDA.W    D0,A1
        MOVEQ     #64,D5                        ; bytes in a screen row
        MULU.W    D5,D1
        ADDA.L    D1,A1
        MOVE.L    A1,CrsrAddr
        BRA.S     CoreShowCursor.nextRow        ; there can be no rows
        ; For each row: move the image and the mask to their position. Then screen = (screen AND NOT
        ; mask) XOR image. Where the mask is 0, an image bit of 1 inverts the screen.
CoreShowCursor.drawRow:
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
CoreShowCursor.nextRow:
        DBF       D4,CoreShowCursor.drawRow
        MOVE.B    #1,CrsrVis
        MOVEM.L   (SP)+,D0-D5/A0-A3
        CLR.B     CrsrBusy
        RTS

;---------------------------------------------------------------------------------------------------
; CoreShieldCursor                                                                          $018EFA
;
; Hides the cursor if its area in CrsrRect touches a rectangle. The area is 32 points wide, thus the
; 16 points of the cursor can be out of the rectangle. A program draws in this rectangle, and then
; calls ShowCursor. In the other case, the routine only lowers the hide level, and the cursor stays
; on the screen. Thus the program must call ShowCursor after each call, the same as after
; HideCursor.
;
; PROCEDURE ShieldCursor(left, top, right, bottom: INTEGER)
;
; Name:  ours. ShieldCursor in Apple's source
; In:    $A(SP).W  left of the rectangle, in global coordinates
;        8(SP).W   top
;        6(SP).W   right
;        4(SP).W   bottom
;        CrsrRect  the area of the cursor. JShieldCursor in low memory points here
; Out:   none
; Uses:  none
; Apple: QuickDraw/Classic/CrsrCore.a:739-774
;---------------------------------------------------------------------------------------------------
CoreShieldCursor:
        MOVEM.L   D0/A0,-(SP)
        LEA       CrsrRect,A0
        MOVE.W    $C(SP),D0                     ; bottom of the rectangle. 8 bytes of registers are on the stack
        CMP.W     (A0)+,D0
        BLT.S     CoreShieldCursor.noTouch      ; the rectangle is above the cursor
        CMPI.W    #496,(A0)                     ; 512 - 16
        ; True if the saved bits go past the right edge. Not possible: the left edge is 480 or less.
        BGE.S     CoreShieldCursor.touch
        MOVE.W    $E(SP),D0                     ; right of the rectangle
        CMP.W     (A0)+,D0
        BLE.S     CoreShieldCursor.noTouch      ; the rectangle is to the left of the cursor
        MOVE.W    $10(SP),D0                    ; top of the rectangle
        CMP.W     (A0)+,D0
        BGE.S     CoreShieldCursor.noTouch      ; the rectangle is below the cursor
        MOVE.W    $12(SP),D0                    ; left of the rectangle
        CMP.W     (A0),D0
        BGE.S     CoreShieldCursor.noTouch      ; the rectangle is to the right of the cursor
CoreShieldCursor.touch:
        BSR.W     CoreHideCursor
        BRA.S     CoreShieldCursor.exit
CoreShieldCursor.noTouch:
        SUBQ.W    #1,CrsrState                  ; only count
CoreShieldCursor.exit:
        MOVEM.L   (SP)+,D0/A0
        MOVE.L    (SP)+,(SP)                    ; remove the arguments: 4 bytes
        MOVE.L    (SP)+,(SP)                    ; and 4 more
        RTS

;---------------------------------------------------------------------------------------------------
; CoreSetCursor                                                                             $018F3C
;
; Sets the image, the mask and the hot spot of the cursor. If one of them is different from before,
; it hides and shows the cursor. If CrsrState is 0, the new image comes on the screen.
;
; The routine ignores the arguments for the height and the mask. It always copies 64 bytes from the
; address of the image, because the mask comes after the image in a Cursor record.
;
; PROCEDURE SetCursor(hotSpot: Point; height: INTEGER; data: Ptr; mask: Ptr)
;
; Name:  ours. SetCursor in Apple's source
; In:    $E(SP).L  hotSpot
;        $C(SP).W  height, not used
;        8(SP).L   address of the image and the mask
;        4(SP).L   address of the mask, not used
;        JSetCrsr in low memory points here
; Out:   TheCrsr   the new cursor
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/CrsrCore.a:788-855. The source gives the order of the arguments.
;---------------------------------------------------------------------------------------------------
CoreSetCursor:
        MOVEA.L   8(SP),A0
        LEA       TheCrsr,A1
        MOVEQ     #16-1,D2                      ; 16 longs: the image and the mask
        MOVEQ     #0,D1                         ; D1 = the number of differences
CoreSetCursor.compare:
        MOVE.L    (A0)+,D0
        CMP.L     (A1),D0
        BEQ.S     CoreSetCursor.copy
        ADDQ.W    #1,D1
CoreSetCursor.copy:
        MOVE.L    D0,(A1)+
        DBF       D2,CoreSetCursor.compare
        ; Limit the hot spot to 0 to 16. BLS is for numbers without a sign, thus a negative number
        ; becomes 16.
        MOVE.L    $E(SP),D0
        MOVEQ     #16,D2
        CMP.W     D2,D0
        BLS.S     CoreSetCursor.vertical        ; horizontal is correct
        MOVE.W    D2,D0
CoreSetCursor.vertical:
        SWAP      D0
        CMP.W     D2,D0
        BLS.S     CoreSetCursor.hotSpotOK       ; vertical is correct
        MOVE.W    D2,D0
CoreSetCursor.hotSpotOK:
        SWAP      D0
        CMP.L     TheCrsr+hotSpot,D0
        BEQ.S     CoreSetCursor.anyChange       ; the same hotSpot
        ADDQ.W    #1,D1
        MOVE.L    D0,TheCrsr+hotSpot
CoreSetCursor.anyChange:
        TST.W     D1
        BEQ.S     CoreSetCursor.exit            ; the same cursor: no work on the screen
        BSR.W     CoreHideCursor                ; if the cursor was hidden, the two calls only change the level
        BSR.W     CoreShowCursor
CoreSetCursor.exit:
        MOVEA.L   (SP)+,A0
        ADDA.W    #14,SP                        ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; ScrnAddress                                                                               $018F8C
;
; Gives the address of the bits of the screen.
;
; FUNCTION ScrnAddress: Ptr
;
; In:    none. JScrnAddr in low memory points here
; Out:   4(SP).L  the address
; Uses:  none
; Apple: QuickDraw/Classic/CrsrCore.a:863-865
;
;---------------------------------------------------------------------------------------------------
ScrnAddress:
        MOVE.L    ScrnBase,4(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; ScrnSize                                                                                  $018F94
;
; Gives the size of the screen in points. This ROM has the numbers in the code.
;
; PROCEDURE ScrnSize(VAR hDots, vDots: INTEGER)
;
; In:    8(SP).L  address of hDots
;        4(SP).L  address of vDots. JScrnSize in low memory points here
; Out:   hDots    512
;        vDots    342
; Uses:  A0, A1
; Apple: QuickDraw/Classic/CrsrCore.a:874-880. The source reads the size from low memory.
;---------------------------------------------------------------------------------------------------
ScrnSize:
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0                      ; vDots
        MOVE.W    #342,(A0)
        MOVEA.L   (SP)+,A0                      ; hDots
ScrnCmn:
        MOVE.W    #512,(A0)
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; ScrnBitMap                                                                                $018FA4
;
; Fills a BitMap record that describes the screen. It uses the end of ScrnSize for the last word.
;
; PROCEDURE ScrnBitMap(VAR x: BitMap)
;
; In:    4(SP).L  address of the record
; Out:   the record
; Uses:  A0, A1
; Apple: QuickDraw/Classic/CrsrCore.a:888-895. The source reads the size from low memory.
;---------------------------------------------------------------------------------------------------
ScrnBitMap:
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0
        MOVE.L    ScrnBase,(A0)+                ; baseAddr
        MOVE.W    ScreenRow,(A0)+               ; rowBytes
        CLR.L     (A0)+                         ; top and left of bounds
        MOVE.W    #342,(A0)+                    ; bottom
        BRA.S     ScrnCmn                       ; right, and return

;---------------------------------------------------------------------------------------------------
; CrsrVBLTask                                                                               $018FB8
;
; Moves the cursor on the screen. The vertical retrace interrupt calls it 60 times each second
; through JCrsrTask. For a movement, MouseDrvr only changes MTemp and copies CrsrCouple to CrsrNew.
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
; mouse moves, unless the program also writes Mouse. A patch of Apple for the SE replaces the
; routine (Patches/PatchSEROM.a:1793-2037). The source of 1994 also copies the position.
;
; Horizontal and vertical have the same factor, thus the movement keeps its direction.
;
; In:    CrsrNew     not 0 if the mouse moved
;        CrsrBusy    not 0 if a cursor routine is at work
;        CrsrCouple  0 if the cursor does not follow the mouse
;        MTemp       the new position, RawMouse the last one
; Out:   Mouse, RawMouse, MTemp  the new position of the cursor
; Uses:  D0-D3, A0
; Apple: QuickDraw/Classic/CrsrCore.a:919-1080, with the one difference above
;---------------------------------------------------------------------------------------------------
CrsrVBLTask:
        TST.B     CrsrNew
        BEQ.W     CrsrVBLTask.noMove            ; the mouse did not move
        TST.B     CrsrBusy
        BNE.W     CrsrVBLTask.noMove            ; a routine uses the cursor: try again at the next tick
        TST.B     CrsrCouple
        BEQ.W     CrsrVBLTask.noSpeed           ; only draw the cursor again
        ; D0 = the horizontal movement, D1 = the vertical one.
        MOVE.W    MTemp+h,D0
        SUB.W     RawMouse+h,D0
        MOVE.W    MTemp,D1
        SUB.W     RawMouse,D1
        ; The distance, without a square root: the larger movement + half of the smaller one.
        MOVE.W    D0,D2
        BGE.S     CrsrVBLTask.absVert
        NEG.W     D2                            ; D2 = the horizontal distance
CrsrVBLTask.absVert:
        MOVE.W    D1,D3
        BGE.S     CrsrVBLTask.larger
        NEG.W     D3
CrsrVBLTask.larger:
        CMP.W     D2,D3
        BLS.S     CrsrVBLTask.distance
        EXG       D2,D3                         ; D2 = the larger one
CrsrVBLTask.distance:
        ASR.W     #1,D3
        ADD.W     D2,D3
        BEQ.W     CrsrVBLTask.noSpeed           ; no movement: draw the cursor again
        MOVEA.L   MickeyBytes,A0
        MOVEM.L   D4-D5,-(SP)                   ; D4 and D5 are for the calculation only
        MOVE.W    (A0),D4                       ; D4 = the number of samples
        CMP.W     mckMaxCount(A0),D4
        BGE.S     CrsrVBLTask.sum
        ADDQ.W    #1,(A0)                       ; one sample more at the next tick
        ; Add the last distances to this one, and move each one to the next older position. The jump
        ; goes into the middle of the list, thus the routine adds only the samples in use.
CrsrVBLTask.sum:
        MOVE.W    D3,D5
        MOVE.W    D4,D2
        SUBQ.W    #1,D2
        ASL.W     #1,D2                         ; a BRA.S has 2 bytes
MouseSumJump:
        JMP       MouseSumTable(PC,D2.W)
MouseSumTable:
        BRA.S     CrsrVBLTask.add1              ; 1 sample: only the new one
MouseSum2:
        BRA.S     CrsrVBLTask.add2              ; 2 samples
MouseSum3:
        BRA.S     CrsrVBLTask.add3
MouseSum4:
        BRA.S     CrsrVBLTask.add4
MouseSum5:
        BRA.S     CrsrVBLTask.add5
MouseSum6:
        BRA.S     CrsrVBLTask.add6
MouseSum7:
        BRA.S     CrsrVBLTask.add7
MouseSum8:
        ADD.W     mckMag7(A0),D5                ; 8 samples: no jump
CrsrVBLTask.add7:
        ADD.W     mckMag6(A0),D5
        MOVE.W    mckMag6(A0),mckMag7(A0)
CrsrVBLTask.add6:
        ADD.W     mckMag5(A0),D5
        MOVE.W    mckMag5(A0),mckMag6(A0)
CrsrVBLTask.add5:
        ADD.W     mckMag4(A0),D5
        MOVE.W    mckMag4(A0),mckMag5(A0)
CrsrVBLTask.add4:
        ADD.W     mckMag3(A0),D5
        MOVE.W    mckMag3(A0),mckMag4(A0)
CrsrVBLTask.add3:
        ADD.W     mckMag2(A0),D5
        MOVE.W    mckMag2(A0),mckMag3(A0)
CrsrVBLTask.add2:
        ADD.W     mckMag1(A0),D5
        MOVE.W    mckMag1(A0),mckMag2(A0)
CrsrVBLTask.add1:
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
        BNE.S     CrsrVBLTask.half
        CLR.W     D3
CrsrVBLTask.half:
        ASR.W     #1,D3
        MOVE.W    D3,mckError(A0)
        ADD.W     D5,D3
        CMPI.W    #255,D5
        BLS.S     CrsrVBLTask.factor
        MOVE.B    #255,D5                       ; the compare below uses only the low byte
        ; Find the factor: the position of the first limit in the table that is not less than the
        ; average. The 4th and 5th limits of InitCrsrMgr are 255, thus the loop always stops with
        ; them.
CrsrVBLTask.factor:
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
        LEA       CrsrPin,A0                    ; the rectangle that limits the cursor
        MOVE.L    RawMouse,D0
        BSR.S     PinGuts
        MOVE.L    D0,RawMouse
        MOVE.L    D0,MTemp                      ; the interrupts continue from here
        ; MouseMask and MouseOffset can put the cursor on a grid. InitCrsrMgr sets the mask to
        ; $FFFFFFFF, which has no effect.
        AND.L     MouseMask,D0
        MOVE.L    MouseOffset,D1
        BEQ.S     CrsrVBLTask.setMouse          ; no offset
        ADD.L     D1,D0
        BSR.S     PinGuts
CrsrVBLTask.setMouse:
        MOVE.L    D0,Mouse
        ; Draw the cursor at the new position: hide, then show. After ObscureCursor the cursor is
        ; hidden, thus the routine does not hide it again. If a program called ShowCursor after
        ; ObscureCursor, the cursor is on the screen. Then it stays at its old position until the
        ; subsequent tick with a movement.
CrsrVBLTask.redraw:
        TST.B     CrsrObscure
        BNE.S     CrsrVBLTask.show
        _HideCursor
CrsrVBLTask.show:
        CLR.B     CrsrNew
        CLR.B     CrsrObscure
        _ShowCursor
        RTS
CrsrVBLTask.noMove:
        MOVEA.L   MickeyBytes,A0
        MOVE.W    #1,(A0)                       ; the subsequent movement starts with a new average
        CLR.W     mckError(A0)
        RTS
CrsrVBLTask.noSpeed:
        MOVEA.L   MickeyBytes,A0
        MOVE.W    #1,(A0)
        CLR.W     mckError(A0)
        BRA.S     CrsrVBLTask.redraw

;---------------------------------------------------------------------------------------------------
; PinGuts                                                                                   $019110
;
; Moves a point into a rectangle. The right and bottom edges are not a part of the rectangle, thus
; the largest values are right - 1 and bottom - 1. In the patch of Apple for the SE, the 2 BLT are
; BLE
; (Patches/PatchSEROM.a:2018-2034). Thus the cursor can also be on the edge there.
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
; PinRect                                                                                   $01913E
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
