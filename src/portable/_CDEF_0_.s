; _CDEF_0_.s
; CDEF 0: buttons, check boxes and radio buttons (Toolbox/ControlMgr/ButtonCDEF.a)
; $03162C-$031B24
;
; This resource draws 3 types of control, finds a click in them, and calculates their region. The
; Control Manager calls it. The control record and the messages are in CMGR.s. CDEF0 puts
; the arguments into registers for the routine of the message. D3 has the parameter and D7 the
; variant. D6 has the type of the control: 0 = button, 1 = check box, 2 = radio button. A3 has the
; control and A0 the record.
;
; THE STATE. The CDEF does not keep data. The control record has the full state:
;
;     contrlValue     an odd number puts a cross into a check box, or a disk into a radio button
;     contrlHilite    0            the usual look
;                     1 to 253     the user holds it down: DrawPBut inverts a button, and
;                                  PlotCheck draws the box or the circle with a thick line
;                     254, 255     not active: DisableText makes the control gray
;
; The hit test gives 0 for a control with 255, and 254 for a click in a control with 254.
;
; COLOR. The same code is in the ROM of a machine with Color QuickDraw. CDEF0 compares ROM85
; with $3FFF and puts the result into cdIsColor. ROM85 is $7FFF here, thus cdIsColor is 0, and all
; code that uses a color table does not run.
;
; THE SYSTEM. RomOverRide in RMGR.s lets the System remove a resource of the ROM. System
; 6.0.8 removes this CDEF 0.
;
; HOW DRAWPBUT WORKS. It limits the clip region to the rectangle of the control, and draws the
; title. A title can have more than one line. Thus the routine counts the lines, and draws from the
; last one up. Then it draws the frame of a button. For the other 2 types it continues in
; PlotCheckColor, at the end of the file. The box or the circle is at the left of the title, or at
; the right if TESysJust is not 0. The font is the system font, or that of the window if the variant
; has bit 3.
;
; FAULTS. DrawPBut has faults.

        DC.L      $C00004F8,$000000A4           ; header of a heap block: its length with this header, then the relative handle

;---------------------------------------------------------------------------------------------------
; CDEF0                                                                                     $031634
;
; The start of resource 'CDEF' 0, the definition of buttons, check boxes and radio buttons. It does
; one message of the Control Manager. It has routines for 5 messages: draw, hit test, and 3 that
; calculate a region. For all others it returns immediately, and the result does not change.
;
; The messages 10 and 11 are for a Control Manager with 32-bit addresses. Message 2 tells with the
; high bit of a handle that it asks for the indicator, and such a handle has no free bit. The
; Control Manager of this ROM sends 2, and not 10 or 11. For these two the result is 1, which tells
; that the definition knows them.
;
; A part of the routine uses the color table of the control. It is for a ROM with Color QuickDraw
; (ROM85 = $3FFF or less). ROM85 is $7FFF in this machine, thus cdIsColor is 0 and that part does
; not run.
;
; Name:  Apple, ButtonCDEF.a:101
; In:    $E(SP).W  variant: 0 = button, 1 = check box, 2 = radio button. Plus 8: use the font of the
;                  window, not the system font
;        $A(SP).L  control handle
;        8(SP).W  message
;        4(SP).L  parameter of the message
; Out:   $10(SP).L  result: the part code of the hit test, 1 for the messages 10 and 11, 0 for draw
;                   and for message 2. No change for a message that the routine does not know
; Uses:  D0-D2, A0, and what the grafProcs of the port change, but not D3-D7 and A1-A4
; Apple: Toolbox/ControlMgr/ButtonCDEF.a:126-291 (a later version)
;---------------------------------------------------------------------------------------------------
CDEF0:
        BRA.S     CDEF0.begin
        DC.W      0                             ; flags
        DC.B      'CDEF'                        ; the type of this resource
        DC.W      0                             ; its ID
        DC.B      $00,$0A                       ; version 10: one routine for color and for black and white (note C700 in ButtonCDEF.a:54)
CDEF0.begin:
        LINK.W    A6,#cdSaveBack
        MOVEM.L   D3-D7/A1-A4,-(SP)
        CMPI.W    #calcCtlMsg,cdMessage(A6)
        BLS.S     CDEF0.MsgOK                   ; message 0, 1 or 2
        CMPI.W    #calcWholeCtlMsg,cdMessage(A6)
        BEQ.S     CDEF0.MsgOK
        CMPI.W    #calcThumbCtlMsg,cdMessage(A6)
        BNE.W     CDEF0.DoneP1                  ; not a known message
CDEF0.MsgOK:
        PEA       SavePen(A6)
        _GetPenState
        _PenNormal                              ; 1 by 1, black, copy mode
        CMPI.W    #$3FFF,ROM85                  ; $3FFF = the first ROM with Color QuickDraw
        SLS       cdIsColor(A6)
        BHI.S     CDEF0.BWSys                   ; no color: always so in this machine
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.W    txMode(A0),-(SP)              ; the text mode of the caller. It stays on the stack, for _TextMode at the end
        MOVE.W    #srcOr,-(SP)
        _TextMode
        PEA       cdSaveFore(A6)
        _GetForeColor
        PEA       cdSaveBack(A6)
        _GetBackColor
        ; Get the auxiliary record of the control, with its color table. _GetAuxCtl puts its handle
        ; into the long below the Boolean result.
        CLR.L     -(SP)
        CLR.B     -(SP)
        MOVE.L    cdControl(A6),-(SP)
        PEA       6(SP)
        _GetAuxCtl
        ADDQ.W    #2,SP                         ; the Boolean has no function here: there is always a record
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A0),A0
        MOVEA.L   acCTable(A0),A0
        MOVE.L    A0,cdColorTblH(A6)
        _HLock                                  ; locked, because the next line keeps its address
        MOVE.L    (A0),cdColorTbl(A6)
        ; Get the content color of the window from the auxiliary record of the window. A check box
        ; and a radio button use it as their background.
        CLR.L     -(SP)
        CLR.B     -(SP)
        MOVEA.L   cdControl(A6),A0
        MOVEA.L   (A0),A0
        MOVE.L    contrlOwner(A0),-(SP)
        PEA       6(SP)
        _GetAuxWin
        ADDQ.W    #2,SP
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A0),A0
        MOVEA.L   awCTable(A0),A0
        MOVEA.L   (A0),A0
        MOVE.W    ctSize(A0),D0                 ; the index of the last entry
        MULU.W    #8,D0                         ; 8 bytes in an entry: the part code and the color
CDEF0.nextEntry:
        TST.W     ctTable(A0,D0.W)              ; is the part code 0, wContentColor?
        BEQ.S     CDEF0.content
        SUBQ.W    #8,D0
        BGE.S     CDEF0.nextEntry
        MOVEQ     #0,D0                         ; not in the table: use the first entry
CDEF0.content:
        MOVE.L    ctTable+2(A0,D0.W),cdContentRGB(A6) ; red and green
        MOVE.W    ctTable+6(A0,D0.W),cdContentRGB+4(A6) ; blue
        ; Get the arguments. They are in the registers for all the handlers.
CDEF0.BWSys:
        LEA       cdParam(A6),A0
        MOVE.L    (A0)+,D3                      ; D3 = the parameter
        MOVE.W    (A0)+,D0                      ; the message
        MOVEA.L   (A0)+,A3                      ; A3 = the control
        MOVE.W    (A0)+,D6
        MOVE.W    D6,D7                         ; D7 = the full variant, with the font bit
        ANDI.W    #7,D6                         ; D6 = the type: 0, 1 or 2
        CLR.L     (A0)                          ; the result
        MOVEA.L   (A3),A0                       ; A0 = the control record
        ; The table has no place for the messages 3 to 9. Thus 10 and 11 become the indexes 3 and 4.
        CMPI.W    #calcCtlMsg,D0
        BLS.W     CDEF0.LoMsg
        SUBQ.W    #7,D0
CDEF0.LoMsg:
        ADD.W     D0,D0
        LEA       CDEF0.GoPushBut(PC),A1
        ADDA.W    0(A1,D0.W),A1
        JSR       (A1)                          ; with A0, A3, D3, D6, D7
        TST.B     cdIsColor(A6)
        BEQ.S     CDEF0.noColor1
        MOVEA.L   cdColorTblH(A6),A0
        _HUnlock                                ; this clears a lock from before too
        PEA       cdSaveFore(A6)
        _RGBForeColor
        PEA       cdSaveBack(A6)
        _RGBBackColor
        _TextMode                               ; the text mode from the start of the routine
CDEF0.noColor1:
        PEA       SavePen(A6)
        _SetPenState
CDEF0.DoneP1:
        MOVEM.L   (SP)+,D3-D7/A1-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDA.W    #$C,SP                        ; remove the 12 bytes of arguments
        JMP       (A0)
CDEF0.GoPushBut:
        DC.W      DrawPBut-CDEF0.GoPushBut      ; 0, drawCtlMsg
        DC.W      HitPBut-CDEF0.GoPushBut       ; 1, hitCtlMsg
        DC.W      CalcPBut-CDEF0.GoPushBut      ; 2, calcCtlMsg
        DC.W      CalcWholePBut-CDEF0.GoPushBut ; 10, calcWholeCtlMsg
        DC.W      CalcWholePBut-CDEF0.GoPushBut ; 11, calcThumbCtlMsg: these controls have no indicator, the same region
ButStub:
        RTS                                     ; a hidden control: nothing to draw

;---------------------------------------------------------------------------------------------------
; SetUpColor_CDEF0                                                                          $031758
;
; Finds the color of a part of the control in its color table, and puts the address of the color on
; the stack. The caller then calls _RGBForeColor or _RGBBackColor, and the address is the argument.
; If the table does not have the part, the routine gives the first color.
;
; The result goes below the return address, thus the routine removes that address first and jumps to
; it.
;
; Name:  Apple, ButtonCDEF.a:302 (SetUpColor)
; In:    D0.W  the part code: cFrameColor, cBodyColor or cTextColor
;        cdColorTbl(A6)  the color table
; Out:   (SP).L  the address of the color, for the caller
; Uses:  D0, A0
; Apple: Toolbox/ControlMgr/ButtonCDEF.a:302-319
;---------------------------------------------------------------------------------------------------
SetUpColor_CDEF0:
        MOVE.L    D1,-(SP)
        MOVEA.L   cdColorTbl(A6),A0
        MOVE.W    ctSize(A0),D1                 ; the index of the last entry
        MULU.W    #8,D1                         ; 8 bytes in an entry
SetUpColor_CDEF0.LegalIndex:
        CMP.W     ctTable(A0,D1.W),D0
        BEQ.S     SetUpColor_CDEF0.FoundIt
        SUBQ.W    #8,D1
        BGE.S     SetUpColor_CDEF0.LegalIndex
        MOVEQ     #0,D1                         ; not in the table: the first entry
SetUpColor_CDEF0.FoundIt:
        LEA       ctTable+2(A0,D1.W),A0
        MOVE.L    A0,D0
        MOVE.L    (SP)+,D1
        MOVEA.L   (SP)+,A0                      ; the return address
        MOVE.L    D0,-(SP)                      ; the address of the color goes into its place
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; DrawPBut                                                                                  $031780
;
; Draws the control: first the title, then the round frame of a button or the small box of a check
; box or radio button. A title can have more than one line, with a carriage return between the
; lines. The routine draws the last line first and goes up.
;
; In color, the text, the frame and the body of a button use the color table of the control. While
; the user holds a button down, the body gets the text color, and the text gets the body color. In
; black and white the routine inverts the button.
;
; Name:  Apple, ButtonCDEF.a:325
; In:    A0.L  control record
;        A3.L  control handle
;        D3.B  0 = draw all. With another part code the routine does not erase a check box or a
;              radio button
;        D6.W  type: 0 = button, 1 = check box, 2 = radio button
;        D7.W  variant
;        A6.L  frame of CDEF0, with the color fields
;        (A5).L  address of the QuickDraw globals
; Out:   none
; Uses:  D0-D5, D7, A0-A2, A4, and what the grafProcs of the port change
; Apple: Toolbox/ControlMgr/ButtonCDEF.a:325-656
; Doc:   Spinside, The Control Manager, "The Draw Routine"
;---------------------------------------------------------------------------------------------------
DrawPBut:
        TST.B     contrlVis(A0)
        BEQ.S     ButStub                       ; hidden
        BSR.W     RoundCalc
        TST.B     cdIsColor(A6)
        BEQ.S     DrawPBut.NoColor2
        ; The background: the content color of the window for a check box or a radio button. For a
        ; button, its body color, or its text color if the user holds it down.
        TST.B     D6
        BEQ.S     DrawPBut.button
        PEA       cdContentRGB(A6)
        BRA.S     DrawPBut.setBack
DrawPBut.button:
        MOVEA.L   (A3),A0
        MOVE.B    contrlHilite(A0),D0
        SUBQ.B    #1,D0                         ; 0 becomes $FF
        CMPI.B    #$FD,D0                       ; 1 to 253 = the user holds it down
        BCC.S     DrawPBut.body                 ; no
        MOVEQ     #cTextColor,D0
        BRA.S     DrawPBut.part
DrawPBut.body:
        MOVEQ     #cBodyColor,D0
DrawPBut.part:
        BSR.S     SetUpColor_CDEF0
DrawPBut.setBack:
        _RGBBackColor
        MOVEA.L   (A3),A0
DrawPBut.NoColor2:
        LEA       contrlRect(A0),A4             ; the rectangle of the control
        TST.B     D6
        BEQ.S     DrawPBut.EraseCBound          ; a button: always erase
        TST.B     D3
        BNE.S     DrawPBut.SkipCErase           ; a check box with a part code: do not erase
DrawPBut.EraseCBound:
        MOVE.L    A4,-(SP)
        MOVE.L    D4,-(SP)
        _EraseRoundRect
        ; Put the system font into the port. The code writes the fields of the port directly, and
        ; not through _TextFont.
DrawPBut.SkipCErase:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; A0 = the current port
        MOVE.L    txFont(A0),-(SP)              ; keep the font and the style
        MOVE.W    txSize(A0),-(SP)
        SUBQ.W    #useWFont,D7
        BGE.S     DrawPBut.gotFont              ; the variant asks for the font of the window
        CLR.L     txFont(A0)                    ; font 0 = the system font, plain
        MOVE.W    #$C,D0                        ; 12 points
        TST.W     ROM85
        BMI.S     DrawPBut.gotSize              ; a ROM of 64K does not have SysFontSize
        MOVE.W    SysFontSize,D0
        BNE.S     DrawPBut.gotSize
        MOVE.B    FMDefaultSize,D0              ; SysFontSize is 0: use the standard size
DrawPBut.gotSize:
        MOVE.W    D0,txSize(A0)
        ; Clip to the rectangle of the control and to the initial clip region. A2 = a copy of the
        ; initial region.
DrawPBut.gotFont:
        MOVE.L    clipRgn(A0),-(SP)             ; the first region for _SectRgn below
        CLR.L     -(SP)                         ; space for the result
        _NewRgn
        MOVEA.L   (SP),A2                       ; the result stays on the stack: the argument of _GetClip
        _GetClip
        MOVEA.L   (A3),A0
        PEA       contrlRect(A0)
        _ClipRect
        MOVE.L    A2,-(SP)                      ; the second region for _SectRgn
        MOVE.L    4(SP),-(SP)                   ; the result goes directly into the clip region of the port
        _SectRgn
        ; A2 and A4 point into the control record. The record is not locked, and the text calls
        ; below can move memory. Then these addresses are wrong. Apple's version of 1994 locks the
        ; record here (ButtonCDEF.a:413-420).
        MOVEM.L   D4/A2-A3,-(SP)
        MOVEA.L   (A3),A0
        LEA       contrlTitle(A0),A2
        LEA       contrlRect(A0),A4
        MOVEQ     #0,D7
        MOVE.B    (A2),D7                       ; the length of the title
        BEQ.W     DrawPBut.notitle              ; no title
        ; Count the lines into D4. The test below is for a negative byte. Thus a carriage return at
        ; index 129 or more also ends the loop, and the routine does not draw the lines before it.
        MOVEQ     #0,D4
DrawPBut.count:
        ADDQ.W    #1,D4
        BSR.W     Pt2Next
        TST.B     D7                            ; $FF = this was the first line of the title
        BPL.S     DrawPBut.count
        MOVE.B    (A2),D7                       ; back to the end of the title
        SUBQ.W    #8,SP                         ; space for the FontInfo record
        MOVEA.L   SP,A3                         ; A3 = the FontInfo record
        MOVE.L    A3,-(SP)
        _GetFontInfo
        BSR.W     GetHeight
        ; Find the baseline of the last line, so that the block of lines is in the middle of the
        ; rectangle.
        MULU.W    D4,D0                         ; D0 = the height of all lines
        MOVE.W    bottom(A4),D1
        MOVE.W    D1,D5
        SUB.W     top(A4),D1
        SUB.W     D0,D1
        ASR.W     #1,D1                         ; half of the free space
        SUB.W     D1,D5
        SUB.W     leading(A3),D5
        SUB.W     descent(A3),D5                ; D5 = the baseline
        ; Draw one line. D3 = its length, and the line starts at index D7 + 2.
DrawPBut.DoNextLine:
        BSR.W     Pt2Next
        CLR.W     -(SP)                         ; space for the width
        MOVE.L    A2,-(SP)                      ; the text
        MOVE.W    D7,D0
        ADDQ.B    #2,D0                         ; a byte: $FF + 2 = 1, the first character
        MOVE.W    D0,-(SP)
        MOVE.W    D3,-(SP)
        _TextWidth
        MOVE.W    (SP)+,D0
        TST.B     D6
        BEQ.S     DrawPBut.ElCentro             ; a button
        ; The code can also run with a ROM of 64K (ROM85 = $FFFF). That ROM does not have TESysJust.
        TST.W     ROM85
        BMI.S     DrawPBut.leftBox              ; a ROM of 64K: the box is at the left
        ; A check box or a radio button. If the text goes from right to left (TESysJust), the box is
        ; at the right, and the title ends 18 points from the right side.
        TST.W     TESysJust
        BEQ.S     DrawPBut.leftBox
        MOVE.W    right(A4),D1
        SUB.W     left(A4),D1
        SUB.W     D0,D1
        SUBI.W    #18,D1                        ; the space for the box
        ADD.W     left(A4),D1
        BRA.S     DrawPBut.DrawBTitle
DrawPBut.leftBox:
        MOVE.W    left(A4),D1
        ADDI.W    #$12,D1                       ; the box is at the left of the title
        BRA.S     DrawPBut.DrawBTitle
DrawPBut.ElCentro:
        MOVE.W    right(A4),D1
        SUB.W     left(A4),D1
        SUB.W     D0,D1
        ASR.W     #1,D1
        ADD.W     left(A4),D1
DrawPBut.DrawBTitle:
        MOVE.W    D1,-(SP)
        MOVE.W    D5,-(SP)
        _MoveTo
        TST.B     cdIsColor(A6)
        BEQ.S     DrawPBut.NoColor4
        TST.B     D6
        BNE.S     DrawPBut.textColor            ; a check box or a radio button: always the text color
        MOVEA.L   cdControl(A6),A0              ; A3 has the FontInfo record here
        MOVEA.L   (A0),A0
        MOVE.B    contrlHilite(A0),D0
        SUBQ.W    #1,D0
        CMPI.B    #$FD,D0
        BCC.S     DrawPBut.textColor            ; the user does not hold it down
        MOVE.W    #cBodyColor,D0
        BRA.S     DrawPBut.setFore
DrawPBut.textColor:
        MOVE.W    #cTextColor,D0
DrawPBut.setFore:
        BSR.W     SetUpColor_CDEF0
        _RGBForeColor
DrawPBut.NoColor4:
        MOVE.L    A2,-(SP)                      ; the text
        MOVE.W    D7,D0
        ADDQ.B    #2,D0
        MOVE.W    D0,-(SP)
        MOVE.W    D3,-(SP)
        _DrawText
        BSR.W     GetHeight                     ; D0 = the height of one line
        SUB.W     D0,D5                         ; the line above
        TST.B     D7
        BPL.W     DrawPBut.DoNextLine           ; there is one more line
        ADDQ.W    #8,SP                         ; remove the FontInfo record
        ; Put the font back and draw the rest.
DrawPBut.notitle:
        MOVEM.L   (SP)+,D4/A2-A3
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.W    (SP)+,txSize(A0)
        MOVE.L    (SP)+,txFont(A0)
        TST.B     cdIsColor(A6)
        BEQ.S     DrawPBut.NoColor5
        MOVEQ     #cFrameColor,D0
        BSR.W     SetUpColor_CDEF0
        _RGBForeColor
DrawPBut.NoColor5:
        TST.B     D6                            ; is it a button?
        BNE.W     PlotCheckColor                ; a check box or radio button
        MOVE.L    A4,-(SP)
        MOVE.L    D4,-(SP)
        _FrameRoundRect
        TST.B     cdIsColor(A6)
        BEQ.S     DrawPBut.NoColor6
        ; In color, the body has its color. Only a button that is not active has one more step.
        MOVEA.L   (A3),A0
        CMPI.B    #$FE,contrlHilite(A0)
        BCC.S     SpecialHilite
        BRA.S     DoneDrwBut
DrawPBut.NoColor6:
        MOVEA.L   (A3),A0
        MOVE.B    contrlHilite(A0),D0
        BEQ.S     DoneDrwBut                    ; no highlight
        CMPI.B    #$FE,D0
        BCC.S     SpecialHilite                 ; 254 or 255: not active
        MOVE.L    A4,-(SP)
        MOVE.L    D4,-(SP)
        _InverRoundRect                         ; highlight: the user holds the button down
DoneDrwBut:
        _PenNormal
        MOVE.L    A2,-(SP)
        _SetClip                                ; the initial clip region
        MOVE.L    A2,-(SP)
        _DisposRgn
        RTS

;---------------------------------------------------------------------------------------------------
; Pt2Next                                                                                   $031950
;
; Finds one line of the title. It goes back from the end of the line to the carriage return before
; it, or to the start of the title.
;
; In:    A2.L  title, a Pascal string
;        D7.W  index of the last character of the line
; Out:   D3.W  length of the line
;        D7.B  index of the last character of the line before it, or $FF if there is none
; Uses:  D3, D7
; Apple: Toolbox/ControlMgr/ButtonCDEF.a:667-679
;---------------------------------------------------------------------------------------------------
Pt2Next:
        MOVEQ     #0,D3
        TST.B     D7
        BEQ.S     Pt2Next.end                   ; index 0 is the length byte: an empty first line
Pt2Next.char:
        CMPI.B    #13,0(A2,D7.W)                ; carriage return
        BEQ.S     Pt2Next.end
        ADDQ.W    #1,D3
        SUBQ.B    #1,D7
        BNE.S     Pt2Next.char
Pt2Next.end:
        SUBQ.B    #1,D7
        RTS

;---------------------------------------------------------------------------------------------------
; GetHeight                                                                                 $031968
;
; Gives the height of one line of text.
;
; Name:  Apple, ButtonCDEF.a:686
; In:    A3.L  FontInfo record
; Out:   D0.L  ascent + descent + leading
; Uses:  D0
; Apple: Toolbox/ControlMgr/ButtonCDEF.a:686-691
;---------------------------------------------------------------------------------------------------
GetHeight:
        MOVEQ     #0,D0
        ADD.W     (A3),D0                       ; the ascent
        ADD.W     descent(A3),D0
        ADD.W     leading(A3),D0
        RTS
SpecialHilite:
        BSR.S     DisableText                   ; a button that is not active
        BRA.S     DoneDrwBut

;---------------------------------------------------------------------------------------------------
; DisableText                                                                               $03197A
;
; Makes the control gray. For a button in color, it first sets the text color and the body color.
; Then it clears half of the points. A check box and a radio button have their colors from
; DrawPBut.
;
; Name:  Apple, ButtonCDEF.a:698
; In:    A4.L  rectangle of the control, in the control record. It has its initial value again at
;              the end
;        D6.B  type: 0 = button
;        (A5).L  address of the QuickDraw globals
;        A6.L  frame of CDEF0, with the color fields
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
;---------------------------------------------------------------------------------------------------
DisableText:
        TST.B     cdIsColor(A6)
        BEQ.S     DisableText.noColor
        TST.B     D6
        BNE.S     DisableText.noColor
        MOVEQ     #cTextColor,D0
        BSR.W     SetUpColor_CDEF0
        _RGBForeColor
        MOVEQ     #cBodyColor,D0
        BSR.W     SetUpColor_CDEF0
        _RGBBackColor
DisableText.noColor:
        ; Clear half of the points of the rectangle, but not at its sides.
        MOVE.L    A4,-(SP)
        MOVE.L    #$10003,-(SP)                 ; 3 points at the left and right, 1 at the top and bottom
        _InsetRect
        MOVE.L    A4,-(SP)                      ; for _PaintRect
        MOVEA.L   (A5),A0
        PEA       gray(A0)
        _PenPat
        MOVE.W    #patBic,-(SP)                 ; clear the points where the pattern is black
        _PenMode
        _PaintRect
        _PenNormal
        MOVE.L    A4,-(SP)
        MOVE.L    #-3,-(SP)                     ; -1 and -3: the long -3 is $FFFFFFFD
        _InsetRect
        RTS

;---------------------------------------------------------------------------------------------------
; RoundCalc                                                                                 $0319BE
;
; Calculates the size of the round corners: half the height for a button, 0 for the others.
;
; In:    A0.L  control record
;        D6.B  type: 0 = button
; Out:   D4.L  the size, the same in the high and the low word, for _FrameRoundRect
; Uses:  D0, D4
; Apple: Toolbox/ControlMgr/ButtonCDEF.a:741-754
;---------------------------------------------------------------------------------------------------
RoundCalc:
        TST.B     D6
        BNE.S     RoundCalc.CheckRound          ; a check box or radio button
        MOVE.W    contrlRect+bottom(A0),D4
        SUB.W     contrlRect+top(A0),D4
        LSR.W     #1,D4
        MOVE.W    D4,D0
        SWAP      D4
        MOVE.W    D0,D4
        RTS
RoundCalc.CheckRound:
        MOVEQ     #0,D4
        RTS

;---------------------------------------------------------------------------------------------------
; HitPBut                                                                                   $0319D8
;
; The hit test: tells the Control Manager if the point is in the control. If the control has the
; highlight state 254, a point in it gives 254. The caller can then see a click in a control that is
; not active.
;
; In:    A0.L  control record
;        D3.L  point, in window coordinates
;        D6.B  type
; Out:   cdResult+2(A6).W  inButton, inCheckBox (also for a radio button), 254, or no change (0) if
;                          there is no hit
; Uses:  D0, D1, D4, A0
; Apple: Toolbox/ControlMgr/ButtonCDEF.a:758-781
;---------------------------------------------------------------------------------------------------
HitPBut:
        MOVE.B    contrlHilite(A0),D4
        ADDQ.B    #1,D4
        BEQ.S     HitPBut.exit                  ; 255: not active, no hit
        CLR.W     -(SP)                         ; space for the result
        MOVE.L    D3,-(SP)
        PEA       contrlRect(A0)
        _PtInRect
        TST.B     (SP)+
        BEQ.S     HitPBut.exit                  ; not in the control
        ADDQ.B    #1,D4
        BEQ.S     HitPBut.Return254             ; 254
        MOVE.W    #inButton,cdResult+2(A6)
        TST.B     D6
        BEQ.S     HitPBut.exit                  ; a button
        ADDQ.W    #1,cdResult+2(A6)             ; inCheckBox
HitPBut.exit:
        RTS
HitPBut.Return254:
        MOVE.W    #$FE,cdResult+2(A6)
        RTS

;---------------------------------------------------------------------------------------------------
; CalcWholePBut                                                                             $031A0A
;
; Does the messages 10 and 11: it sets the result to 1, and continues in CalcPBut. The 1 tells the
; caller that this definition knows the message. The Control Manager of this ROM does not send them.
;
; Name:  Apple, ButtonCDEF.a:783, where CalcThumbPBut is a second name for it
; In:    as for CalcPBut
; Out:   cdResult(A6).L  1
;        and what CalcPBut gives
; Uses:  D0-D2, D4, A0, A1, and what the grafProcs of the port change
;---------------------------------------------------------------------------------------------------
CalcWholePBut:
        MOVE.B    #1,cdResult+3(A6)             ; the low byte of the long, which is 0 before this

;---------------------------------------------------------------------------------------------------
; CalcPBut                                                                                  $031A10
;
; Calculates the region of the control: a rectangle with round corners for a button, a rectangle for
; the others. It also sets the gray pattern that the Control Manager uses to drag an outline.
;
; Name:  Apple, ButtonCDEF.a:789
; In:    A0.L  control record
;        A3.L  control handle
;        D3.L  region that gets the result
;        D6.B  type
;        (A5).L  address of the QuickDraw globals
;        A6.L  frame of CDEF0, with the color fields, for PlotCheckColor
; Out:   DragPattern  gray
; Uses:  D0-D2, D4, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/ControlMgr/ButtonCDEF.a:789-826
; Doc:   Spinside, The Control Manager, "The Routine to Calculate Regions"
;---------------------------------------------------------------------------------------------------
CalcPBut:
        TST.B     D6
        BNE.S     CalcPBut.CalcSquare           ; a check box or radio button
        BSR.S     RoundCalc
        ; Draw the frame into a region, not on the screen.
        _HidePen
        _OpenRgn
        MOVEA.L   A3,A0
        _HLock                                  ; lock the control: the argument below points into it
        MOVEA.L   (A3),A0
        PEA       contrlRect(A0)
        MOVE.L    D4,-(SP)
        _FrameRoundRect
        MOVE.L    D3,-(SP)
        _CloseRgn
        _ShowPen
        MOVEA.L   A3,A0
        _HUnlock                                ; this clears a lock from before too
CalcPBut.DragGray:
        MOVEA.L   (A5),A0
        LEA       gray(A0),A0
        MOVE.L    (A0)+,DragPattern
        MOVE.L    (A0),DragPattern+4
        RTS
CalcPBut.CalcSquare:
        MOVE.L    D3,-(SP)
        PEA       contrlRect(A0)
        _RectRgn
        BRA.S     CalcPBut.DragGray
PlotCheckColor:
        TST.B     cdIsColor(A6)
        BEQ.S     PlotCheck
        PEA       cdContentRGB(A6)              ; the box and the title have the background of the window
        _RGBBackColor
PlotCheck:
        ; PlotCheck draws the box of 12 by 12 points of a check box, or the circle of a radio
        ; button, next to the title. DrawPBut jumps here after the title, with A3 = the
        ; control, A4 = its rectangle and A2 = the initial clip region. An odd value of the control
        ; puts a cross into the box, or a disk into the circle (Apple: ButtonCDEF.a:832-951).
        SUBQ.W    #8,SP                         ; space for the rectangle of the box
        ; Put the box 2 points from the left or right side, in the middle of the height.
        MOVE.W    bottom(A4),D0
        MOVE.W    D0,D1
        SUB.W     top(A4),D0
        SUBI.W    #$C,D0                        ; the height of the box
        ASR.W     #1,D0
        SUB.W     D0,D1
        MOVE.W    D1,bottom(SP)
        SUBI.W    #$C,D1
        MOVE.W    D1,top(SP)
        TST.W     ROM85
        BMI.S     CalcPBut.LeftBoxTitle         ; a ROM of 64K has no TESysJust: the box is at the left
        TST.W     TESysJust                     ; does the text go from right to left?
        BEQ.S     CalcPBut.LeftBoxTitle
        MOVE.W    right(A4),D1                  ; the box is 2 points from the right side
        SUBQ.W    #2,D1
        MOVE.W    D1,right(SP)
        SUBI.W    #$C,D1
        MOVE.W    D1,left(SP)
        BRA.S     CalcPBut.EraseCheck
CalcPBut.LeftBoxTitle:
        MOVE.W    left(A4),D1                   ; the box is on the left side
        ADDQ.W    #2,D1
        MOVE.W    D1,left(SP)
        ADDI.W    #$C,D1
        MOVE.W    D1,right(SP)
CalcPBut.EraseCheck:
        MOVE.L    SP,-(SP)                      ; erase the box
        _EraseRect
        MOVEA.L   (A3),A0
        MOVE.W    contrlValue(A0),D5
        MOVE.B    contrlHilite(A0),D0
        BEQ.S     CalcPBut.FrameCheck           ; no highlight
        CMPI.B    #$FE,D0
        BCS.S     CalcPBut.SkipDis              ; the user holds it down
        BSR.W     DisableText                   ; not active. The frame comes after this, thus it does not become gray
        BRA.S     CalcPBut.FrameCheck
CalcPBut.SkipDis:
        MOVE.L    #$20002,-(SP)                 ; a thick frame
        _PenSize
CalcPBut.FrameCheck:
        MOVE.L    SP,-(SP)
        CMPI.B    #2,D6
        BEQ.S     CalcPBut.circle               ; a radio button
        _FrameRect
        BRA.S     CalcPBut.value
CalcPBut.circle:
        _FrameOval
CalcPBut.value:
        _PenNormal
        LSR.W     #1,D5                         ; bit 0 of the value
        BCC.S     CalcPBut.DonePCheck           ; off
        CMPI.W    #2,D6
        BEQ.S     CalcPBut.DrawRButton          ; a radio button
        ; The cross: two lines, in the frame. A point on the stack is the same as the two arguments
        ; of _MoveTo.
        MOVE.L    SP,-(SP)
        MOVE.L    OneOne,-(SP)
        _InsetRect
        MOVE.L    (SP),-(SP)                    ; from the top left
        _MoveTo
        MOVE.L    4(SP),-(SP)                   ; to the bottom right
        _LineTo
        MOVE.W    right(SP),-(SP)
        MOVE.W    2(SP),-(SP)                   ; top: the push before it moved SP
        SUBQ.W    #1,(SP)                       ; one point up: this line must also end in the corners of the box
        _MoveTo
        MOVE.W    2(SP),-(SP)                   ; left
        SUBQ.W    #1,(SP)
        MOVE.W    6(SP),-(SP)                   ; bottom
        _LineTo
        BRA.S     CalcPBut.DonePCheck
CalcPBut.DrawRButton:
        MOVE.L    SP,-(SP)
        MOVE.L    #$30003,-(SP)                 ; 3 points smaller on each side
        _InsetRect
        MOVE.L    SP,-(SP)
        _PaintOval
CalcPBut.DonePCheck:
        ADDQ.W    #8,SP                         ; remove the rectangle
        BRA.W     DoneDrwBut
