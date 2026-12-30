; _WDEF_1_.s
; WDEF 1: windows with round corners (Toolbox/WindowMgr/RoundedWDEF.a)
;
; This resource draws the frame of a window with round corners and a title bar that is dark in the
; active window. It calculates the regions of the window, and finds the part of the window at a
; point. The Window Manager calls it. WMGR.s has the window record, and in the Mac II also the
; records with the colors. The code ignores the messages from 3 up. It never draws a grow box or a
; zoom box.
;
; THE SIZES. At each call, the code calculates the height of the title bar from the font of the port
; of the Window Manager. The minimum is 19 rows. The caller selects one of 8 sizes for the corners
; with the variation code. The sizes are in the table of GetRadPoint.
;
; THE REGIONS. CalcDoc_WDEF1 calculates the 2 regions from the portRect of the window:
;
;     contRgn      The portRect in global coordinates. The 2 corners at the top are square.
;     structRgn    The title bar and the contents, with a frame of 1 pixel. It has no square corner.
;
; MakeRoundRegion calls _FrameRoundRect while a region is open. This makes all 4 corners round. If 2
; corners must be square, the routine adds a strip of 8 rows on that side.
;
; THE COLORS. The Mac II has Color QuickDraw, and the Portable does not have it. The code tests
; ROM85 for that at each call. With colors, UpdateCPort makes WMgrCPort the current port, and
; copies the state of the pen and of the text from WMgrPort into it. The colors come from the color
; table of the window, or from the default table. This WDEF uses only 2 parts of the table:
;
;     window        title bar         title             outline
;     active        wFrameColor       wTitleBarColor    wFrameColor
;     not active    wTitleBarColor    wFrameColor       wFrameColor
;
; HOW DRAWRDOC WORKS. With colors, it paints the title bar in the foreground color. Then it draws
; the title with the text mode notSrcCopy: the letters get the background color. If the window is
; active, it adds the close box, if there is one. If the window is not active, the title bar shows
; no close box. Without colors (rwfColor = 0), it draws in black on white, and then inverts the
; title bar of an active window.
;
; The Window Manager follows the mouse after a click in the close box. When the mouse goes into the
; box or out of it, a draw message with the part 4 comes. The code then draws a second picture with
; an XOR. The first call shows the box as pushed, and the next call removes this.
;
; FAULTS. PlotSymbol, DoTitleString and MakeRoundRegion have faults.

        ; The header of a heap block: $C0 = the tag, $0500 = the length with this header. The long
        ; after it is the relative handle.
        DC.L      $C0000500,mpWDEF1

;---------------------------------------------------------------------------------------------------
; _WDEF_1_
;
; The start of resource 'WDEF' 1. It draws the windows with round corners: a dark title bar and no
; grow box or zoom box. It measures the title font in the port of the Window Manager, and calls the
; routine for the message.
;
; The colors come from the color table of the window (see SetUpColor_WDEF1). The frame -rwfColor(A6)
; tells if the ROM has Color QuickDraw. The Mac II always has it, thus the code for black and white
; does not run there. The Portable does not have it (ROM85 is $7FFF), thus the code for colors does
; not run there.
;
; The variation code selects the round corners. The routine ignores bit 0, thus the codes 0 and 1
; give the same corners.
;
; Name:  _WDEF_1_ is the name of the map
; In:    $E(SP).W  variation code, 0 to 15
;        $A(SP).L  the window
;        8(SP).W  message: 0 = draw, 1 = hit test, 2 = calculate the regions. The routine ignores
;                 the other messages
;        4(SP).L  parameter: a part number for draw, a point for hit test
; Out:   $10(SP).L  result, 0 if the message has none. For an ignored message the routine does not
;                 write it
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change, but not D3-D5, A3 and A4
; Apple: Toolbox/WindowMgr/RoundedWDEF.a:141-274
; Map:   _WDEF_1_
;---------------------------------------------------------------------------------------------------
_WDEF_1_:
        BRA.S     _WDEF_1_.start
        DC.W      0                             ; flags
        DC.B      'WDEF'                        ; the type of this resource
        DC.W      1                             ; its ID
        DC.W      10                            ; version 10
_WDEF_1_.start:
        LINK.W    A6,#-rwfColor
        MOVEM.L   D3-D5/A3-A4,-(SP)
        CMPI.W    #wCalcRgnMsg,wfMessage(A6)
        BGT.W     _WDEF_1_.OORange              ; the messages for new, dispose and grow have no work
        CMPI.W    #wDrawMsg,wfMessage(A6)
        BMI.W     _WDEF_1_.OORange
        MOVEA.L   (A5),A0
        MOVE.L    (A0),-(SP)                    ; thePort stays on the stack for the _SetPort at the end
        CMPI.W    #$3FFF,ROM85                  ; $3FFF or less: a ROM with Color QuickDraw
        SLS       -rwfColor(A6)                 ; not 0 = Color QuickDraw
        BHI.S     _WDEF_1_.BWSys                ; no colors
        BSR.W     UpdateCPort                   ; also makes the color port the current port
        PEA       -rwfSaveFore(A6)
        _GetForeColor
        PEA       -rwfSaveBack(A6)
        _GetBackColor
        ; Find the color table of the window. A window without its own table gets the one of the
        ; system.
        CLR.L     -(SP)                         ; space for the auxiliary record of the window, a handle
        CLR.W     -(SP)                         ; space for the result
        MOVE.L    wfWindow(A6),-(SP)
        PEA       6(SP)                         ; the address of the first space
        _GetAuxWin
        ADDQ.W    #2,SP                         ; ignore the result
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A0),A0
        MOVEA.L   awCTable(A0),A0
        MOVE.L    A0,-rwfColorTblH(A6)
        _HLock                                  ; the address must stay correct during the calls below
        MOVE.L    (A0),-rwfColorTbl(A6)
        BRA.S     _WDEF_1_.CommonSys
_WDEF_1_.BWSys:
        MOVE.L    WMgrPort,-(SP)                ; for a ROM without colors
        _SetPort
        ; The height of the title bar is ascent + descent + 4, and the routine makes it odd. Only
        ; the source of Apple gives the cause: the text must be in the center.
_WDEF_1_.CommonSys:
        LEA       WAscent(A6),A3
        MOVE.L    A3,-(SP)
        _GetFontInfo
        MOVE.W    (A3)+,D0                      ; ascent
        ADD.W     (A3)+,D0                      ; descent
        ADDQ.W    #4,D0
        BSET      #0,D0
        MOVEQ     #19,D1                        ; the minimum height
        CMP.W     D1,D0
        BGE.S     _WDEF_1_.setHeight
        ; This is a small font. Put half of the rows that are not there above the text.
        SUB.W     D0,D1
        LSR.W     #1,D1
        ADD.W     D1,WAscent(A6)
        MOVEQ     #19,D0
_WDEF_1_.setHeight:
        MOVE.W    D0,(A3)+                      ; WHeight
        SUBI.W    #13,D0                        ; the close box and the rows around it need 13
        LSR.W     #1,D0
        MOVE.W    D0,(A3)                       ; WBoxDelta: 3 for a title bar of 19 rows
        ; Put the arguments into registers.
        LEA       wdfArgs(A6),A0
        MOVE.L    (A0)+,D3                      ; D3 = parameter
        MOVE.W    (A0)+,D0                      ; D0 = message
        MOVEA.L   (A0)+,A3                      ; A3 = window
        MOVE.W    (A0)+,D5
        LSR.W     #1,D5                         ; ignore bit 0 of the variation code
        ASL.W     #2,D5                         ; D5 = offset of a long in the table of GetRadPoint
        CLR.L     (A0)                          ; result = 0
        CMPI.W    #3,D0
        BGE.S     _WDEF_1_.colors               ; the branch never occurs, because the test at the start removes these messages
        ASL.W     #2,D0                         ; each entry of the branch table has 4 bytes
        JSR       GoDocProc(PC,D0.W)
_WDEF_1_.colors:
        TST.B     -rwfColor(A6)
        BEQ.S     _WDEF_1_.NoColor2
        PEA       -rwfSaveFore(A6)
        _RGBForeColor
        PEA       -rwfSaveBack(A6)
        _RGBBackColor
        MOVEA.L   -rwfColorTblH(A6),A0
        _HUnlock
_WDEF_1_.NoColor2:
        _SetPort                                ; the port from the start
_WDEF_1_.OORange:
        MOVEM.L   (SP)+,D3-D5/A3-A4             ; leave without a change
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$C,SP                        ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; GoDocProc
;
; The branch table for the messages. Message 0 is draw.
;
; In, Out: as DrawDoc_WDEF1
; Uses:  D0-D3, A0, A1, A4, and what the grafProcs of the port change
; Name:  Apple, RoundedWDEF.a:278
; Apple: Toolbox/WindowMgr/RoundedWDEF.a:278-283
;---------------------------------------------------------------------------------------------------
GoDocProc:
        BRA.W     DrawDoc_WDEF1

;---------------------------------------------------------------------------------------------------
; RDocHitEntry
;
; The entry of the branch table for message 1, hit test.
;
; In, Out: as HitDoc_WDEF1
; Uses:  D0-D2, D4, A0, A4
; Name:  ours
;---------------------------------------------------------------------------------------------------
RDocHitEntry:
        BRA.W     HitDoc_WDEF1

;---------------------------------------------------------------------------------------------------
; RDocCalcEntry
;
; The entry of the branch table for message 2, calculate the regions.
;
; In, Out: as CalcDoc_WDEF1
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change, but not A3
; Name:  ours
;---------------------------------------------------------------------------------------------------
RDocCalcEntry:
        BRA.W     CalcDoc_WDEF1

;---------------------------------------------------------------------------------------------------
; DoneDoc
;
; The end of DrawDoc_WDEF1 for a window that is not visible. The messages without work do not come
; here.
;
; In:    none
; Out:   none
; Uses:  none
; Name:  Apple, RoundedWDEF.a:283
; Apple: Toolbox/WindowMgr/RoundedWDEF.a:283 (DoneDoc)
;---------------------------------------------------------------------------------------------------
DoneDoc:
        RTS                                     ; also the exit of DrawDoc_WDEF1 for a window that is not visible

;---------------------------------------------------------------------------------------------------
; UpdateCPort
;
; Makes the color port of the Window Manager the current port, and copies the state of the old port
; into it. A program that draws in the old port can change its pen or its font. The frame must use
; the same ones.
;
; The fields before pnLoc stay: the PixMap, the regions and the colors of a color port are there.
; The patterns have a different form in a color port, thus _PenPat and _BackPat copy them. WDEF 0
; has the same routine.
;
; Name:  Apple, RoundedWDEF.a:290
; In:    WMgrPort, WMgrCPort  the 2 ports
; Out:   thePort  the color port
; Uses:  D0-D2, A0, A1 in the Mac II. D0, A0, A1 in the Portable
; Apple: Toolbox/WindowMgr/RoundedWDEF.a:290-320
;---------------------------------------------------------------------------------------------------
UpdateCPort:
        MOVE.L    WMgrCPort,-(SP)
        _SetPort
        MOVEA.L   WMgrPort,A0
        MOVEA.L   WMgrCPort,A1
        PEA       bkPat(A0)                     ; for _BackPat
        PEA       pnPat(A0)                     ; for _PenPat
        LEA       pnLoc(A0),A0
        LEA       pnLoc(A1),A1
        MOVE.L    (A0)+,(A1)+                   ; pnLoc
        MOVE.L    (A0)+,(A1)+                   ; pnSize
        MOVE.W    (A0)+,(A1)+                   ; pnMode
        ADDQ.W    #8,A0                         ; not pnPat, 8 bytes. In a color port, 2 handles are there
        ADDQ.W    #8,A1
        MOVE.W    #(portRec-pnVis)/2-1,D0       ; all words from pnVis to the end of the port
UpdateCPort.copy:
        MOVE.W    (A0)+,(A1)+
        DBF       D0,UpdateCPort.copy
        _PenPat
        _BackPat
        RTS

;---------------------------------------------------------------------------------------------------
; SetUpColor_WDEF1
;
; Finds a color in the color table of the window. The address of the color stays on the stack as the
; argument of _RGBForeColor or _RGBBackColor. If the table does not have the part, the result is the
; first color of the table.
;
; Name:  Apple, RoundedWDEF.a:329 (SetUpColor)
; In:    D0.W  the part: wFrameColor, wTitleBarColor or an other one
;        -rwfColorTbl(A6).L  address of the color table
; Out:   (SP).L  address of the color. The routine adds it below the return address
; Uses:  D0, A0
; Apple: Toolbox/WindowMgr/RoundedWDEF.a:329-346
;---------------------------------------------------------------------------------------------------
SetUpColor_WDEF1:
        MOVE.L    D1,-(SP)
        MOVEA.L   -rwfColorTbl(A6),A0
        MOVE.W    ctSize(A0),D1                 ; the number of the last entry
        MULU.W    #ctEntrySize,D1
SetUpColor_WDEF1.LegalIndex:
        CMP.W     ctTable+value(A0,D1.W),D0
        BEQ.S     SetUpColor_WDEF1.FoundIt      ; this is the part
        SUBQ.W    #ctEntrySize,D1
        BGE.S     SetUpColor_WDEF1.LegalIndex
        MOVEQ     #0,D1                         ; not there: the first entry
SetUpColor_WDEF1.FoundIt:
        LEA       ctTable+rgb(A0,D1.W),A0
        MOVE.L    A0,D0
        MOVE.L    (SP)+,D1
        MOVEA.L   (SP)+,A0                      ; the return address
        MOVE.L    D0,-(SP)
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; PortToMap_WDEF1
;
; Gives the address of the bit map of a port. In a standard GrafPort the BitMap is a part of the
; record. In a color port the same position has a handle to a PixMap.
;
; Name:  Apple, RoundedWDEF.a:349 (PortToMap)
; In:    A0.L  the port or window
;        A6.L  frame of _WDEF_1_, with WHeight and -rwfColor, for DrawDoc_WDEF1
; Out:   A0.L  its BitMap or PixMap. The field `bounds` is at the same offset in each record
; Uses:  A0
; Apple: Toolbox/WindowMgr/RoundedWDEF.a:349-359
;---------------------------------------------------------------------------------------------------
PortToMap_WDEF1:
        ADDQ.W    #portBits,A0
        TST.W     rowBytes(A0)                  ; bit 15 = 1: a color port
        BPL.S     PortToMap_WDEF1.GOTBITMAP     ; a port without colors
        MOVEA.L   (A0),A0                       ; the handle to the PixMap
        MOVEA.L   (A0),A0                       ; its address
PortToMap_WDEF1.GOTBITMAP:
        RTS
DrawDoc_WDEF1:
        ; DrawDoc_WDEF1 (RoundedWDEF.a:364) is the routine for message 0. It draws the
        ; window frame and the title bar. If the part in D3 is the close box, it only inverts the
        ; picture in that box. With colors, the title bar of an active window has the frame color,
        ; and its text has the title bar color. For the other windows, the 2 colors change places,
        ; and there is no close box.
        TST.B     wVisible(A3)
        BEQ.S     DoneDoc                       ; not visible: no work
        CMPI.W    #wInGoAway,D3
        BEQ.W     EorGoAway_WDEF1
        ; TempRect = the top part of the window with the height of the title bar.
        LEA       TempRect,A0
        MOVEA.L   structRgn(A3),A1
        MOVEA.L   (A1),A1
        ADDQ.W    #rgnBBox,A1
        MOVE.L    (A1)+,(A0)+                   ; topLeft
        MOVE.L    (A1),(A0)                     ; botRight
        MOVE.W    top-bottom(A0),D0             ; A0 points to the field bottom: this is top
        ADD.W     WHeight(A6),D0
        MOVE.W    D0,(A0)
        ; Make a region from this rectangle, with round corners only at the top. The handle stays on
        ; the stack as the first argument of MakeRoundRegion.
        CLR.L     -(SP)
        _NewRgn
        MOVEA.L   (SP),A4                       ; A4 = the region
        PEA       TempRect
        BSR.W     GetRadPoint
        MOVE.L    D0,-(SP)
        ST        -(SP)                         ; round at the top
        CLR.W     -(SP)                         ; not round at the bottom
        BSR.W     MakeRoundRegion
        TST.B     -rwfColor(A6)
        BEQ.S     PortToMap_WDEF1.NoColor3
        MOVE.W    #wFrameColor,D0
        BSR.W     SetUpColor_WDEF1
        _RGBForeColor
        _PenNormal                              ; the pen paints the title bar below: it must be solid
PortToMap_WDEF1.NoColor3:
        MOVE.L    A4,-(SP)                      ; the outline of the title bar
        _FrameRgn                               ; the outline of the title bar
        TST.B     -rwfColor(A6)
        BEQ.S     PortToMap_WDEF1.NoColor4
        TST.B     wHilited(A3)
        BNE.S     PortToMap_WDEF1.active
        MOVEQ     #wTitleBarColor,D0            ; not active: the bar in the title bar color
        BSR.W     SetUpColor_WDEF1
        _RGBForeColor
        MOVEQ     #wFrameColor,D0               ; and the text in the frame color
        BSR.W     SetUpColor_WDEF1
        BRA.S     PortToMap_WDEF1.back
PortToMap_WDEF1.active:
        MOVEQ     #wTitleBarColor,D0            ; active: the bar in the frame color, the text in this color
        BSR.W     SetUpColor_WDEF1
PortToMap_WDEF1.back:
        _RGBBackColor
PortToMap_WDEF1.NoColor4:
        MOVE.L    A4,-(SP)                      ; the inside of the title bar
        MOVE.L    OneOne,-(SP)                  ; 1 pixel smaller: the outline stays
        _InsetRgn
        MOVE.L    A4,-(SP)
        TST.B     -rwfColor(A6)
        BEQ.S     PortToMap_WDEF1.NoColor5
        _PaintRgn
        BRA.S     PortToMap_WDEF1.Common5
PortToMap_WDEF1.NoColor5:
        _EraseRgn                               ; no lines: an empty title bar
PortToMap_WDEF1.Common5:
        BSR.W     DoTitleString                 ; without colors: black on white
        TST.B     wHilited(A3)
        BEQ.S     PortToMap_WDEF1.DisposIt      ; not active: no close box
        TST.B     wGoAway(A3)
        BEQ.S     PortToMap_WDEF1.DoHilite      ; no close box
        TST.B     -rwfColor(A6)
        BEQ.S     PortToMap_WDEF1.NoColor6
        MOVEQ     #notSrcCopy,D1                ; the picture has the color of the text
        BRA.S     PortToMap_WDEF1.Common6
PortToMap_WDEF1.NoColor6:
        MOVEQ     #srcCopy,D1
PortToMap_WDEF1.Common6:
        LEA       GoAwaySymbol(PC),A1           ; its picture: an empty box
        BSR.S     PlotGoAway
PortToMap_WDEF1.DoHilite:
        TST.B     -rwfColor(A6)                 ; is there a color port?
        BNE.S     PortToMap_WDEF1.DisposIt      ; the colors are correct
        SUBQ.W    #1,TempRect+bottom            ; the last row is the line between the title bar and the contents
        PEA       TempRect
        _InverRect                              ; now the title bar is black, with a white title and close box
PortToMap_WDEF1.DisposIt:
        MOVE.L    A4,-(SP)
        _DisposRgn
        TST.B     -rwfColor(A6)
        BEQ.S     PortToMap_WDEF1.NoColor8
        MOVEQ     #wFrameColor,D0
        BSR.W     SetUpColor_WDEF1
        _RGBForeColor
PortToMap_WDEF1.NoColor8:
        MOVE.L    structRgn(A3),-(SP)           ; the outline of the full window
        _FrameRgn                               ; the outline of the full window. It also repairs the outline after the inversion
        RTS

;---------------------------------------------------------------------------------------------------
; BuildTBarRect
;
; Calculates the rectangle of the title bar of a window of WDEF 1, from the bounding box of its
; structure region.
;
; In:    A3  the window
;        WHeight(A6).W  height of the title bar
; Out:   TempRect  the rectangle. Its right edge is 1 less than that of the window.
;        A0  the address of TempRect
; Uses:  D0, A0, A1
; Apple: Toolbox/WindowMgr/RoundedWDEF.a:508-522
;---------------------------------------------------------------------------------------------------
BuildTBarRect:
        LEA       TempRect,A0
        MOVEA.L   structRgn(A3),A1
        MOVEA.L   (A1),A1
        ADDQ.W    #rgnBBox,A1
        MOVE.L    (A1)+,(A0)
        MOVE.L    (A1),botRight(A0)
        MOVE.W    (A0),D0
        ADD.W     WHeight(A6),D0
        MOVE.W    D0,bottom(A0)
        SUBQ.W    #1,right(A0)
        RTS
EorGoAway_WDEF1:
        ; DrawDoc_WDEF1 continues here to invert the close box. The second picture has only the
        ; pixels that change.
        ; An XOR with it draws the hit close box, and one more XOR removes it.
        BSR.S     BuildTBarRect
        LEA       GoAwaySymbol(PC),A1
        ADDA.W    #$20,A1                       ; the second picture: 32 bytes after the first
        MOVEQ     #srcXor,D1

;---------------------------------------------------------------------------------------------------
; PlotGoAway
;
; Draws a picture of 16 by 16 pixels in the position of the close box. EorGoAway_WDEF1 also continues
; into it.
;
; In:    D1.W  transfer mode for CopyBits
;        A1  the picture
;        A3  the window
;        TempRect  the rectangle of the title bar
;        WBoxDelta(A6).W  position of the close box below the top
; Out:   TempRect  the rectangle of the title bar again
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/WindowMgr/RoundedWDEF.a:534-549
;---------------------------------------------------------------------------------------------------
PlotGoAway:
        LEA       TempRect,A0
        MOVE.W    WBoxDelta(A6),D0
        ADD.W     D0,(A0)
        SUBQ.W    #1,(A0)                       ; the first 2 rows of the picture are empty
        ADDQ.W    #8,left(A0)                   ; 8 pixels from the left edge
        MOVE.L    (A0)+,(A0)                    ; botRight = topLeft
        MOVEQ     #16,D0                        ; height and width of the picture
        ADD.W     D0,(A0)+                      ; bottom
        ADD.W     D0,(A0)                       ; right
        MOVE.W    D1,D0                         ; PlotSymbol takes the mode in D0
        MOVE.L    #$00100010,D1                 ; not used: PlotSymbol writes this size itself
        BSR.S     PlotSymbol
        BSR.S     BuildTBarRect
        RTS

;---------------------------------------------------------------------------------------------------
; PlotSymbol
;
; Copies a picture of 16 by 16 pixels to TempRect in the current port.
;
; In:    D0.W  transfer mode for CopyBits
;        A1  the picture: 16 words
;        TempRect  the destination
;        (A5).L  address of the QuickDraw globals
; Out:   none. It writes a BitMap to IconBitmap.
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/WindowMgr/RoundedWDEF.a:555-576
;---------------------------------------------------------------------------------------------------
PlotSymbol:
        LEA       IconBitmap,A0
        MOVE.L    A1,(A0)                       ; baseAddr
        MOVE.W    #2,rowBytes(A0)               ; each row has 2 bytes
        MOVE.L    #$00100010,bounds+botRight(A0) ; the code does not write topLeft. The other users of IconBitmap write 0 there, but the start of the machine fills it with -1
        MOVE.L    A0,-(SP)                      ; the source BitMap
        MOVEA.L   (A5),A1
        MOVEA.L   (A1),A1                       ; thePort
        PEA       portBits(A1)                  ; the destination BitMap. A color port has the handle of its PixMap here
        PEA       bounds(A0)                    ; all of the source
        PEA       TempRect
        MOVE.W    D0,-(SP)
        CLR.L     -(SP)                         ; no mask region
        _CopyBits
        RTS

;---------------------------------------------------------------------------------------------------
; DoTitleString
;
; Draws the window title in the center of the title bar. If the window has a close box, the title
; starts a minimum of 28 pixels from the left edge.
;
; With colors, the text mode is notSrcCopy. It draws the letters in the background color and the
; points around them in the foreground color. The caller painted the bar in the foreground color.
;
; A fault in the code for colors, which does not run in the Portable: at the end, the color port
; gets the text mode of the window, and not its own old mode.
;          The code reads txMode from the record in A3, which is the window.
;
; In:    A3  the window
;        WAscent(A6).W  ascent of the font
;        WHeight(A6).W  height of the title bar
; Out:   TempRect  the rectangle of the title bar
; Uses:  D0-D3, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/WindowMgr/RoundedWDEF.a:580-635
;---------------------------------------------------------------------------------------------------
DoTitleString:
        BSR.W     BuildTBarRect
        MOVE.W    TempRect+right,D3
        SUB.W     TempRect+left,D3
        SUB.W     wTitleWidth(A3),D3
        ASR.W     #1,D3                         ; D3 = free space at each side. It is negative if the title is too long
        TST.B     wGoAway(A3)
        BEQ.S     DoTitleString.position        ; no close box: no minimum
        TST.W     D3
        BMI.S     DoTitleString.minimum
        CMPI.W    #28,D3                        ; a minimum of 28 pixels, for the close box
        BGT.S     DoTitleString.position
DoTitleString.minimum:
        MOVEQ     #28,D3
DoTitleString.position:
        ADD.W     TempRect+left,D3
        MOVE.W    D3,-(SP)                      ; the horizontal position for MoveTo
        MOVE.W    TempRect,D0
        ADD.W     WAscent(A6),D0                ; the baseline
        ADDQ.W    #2,D0
        MOVE.W    D0,-(SP)
        _MoveTo
        TST.B     -rwfColor(A6)
        BEQ.S     DoTitleString.NoColor9
        MOVE.W    txMode(A3),-(SP)              ; the argument of the last _TextMode
        MOVE.W    #notSrcCopy,-(SP)
        _TextMode
DoTitleString.NoColor9:
        MOVEA.L   wTitleHandle(A3),A0           ; the text of the title
        _HLock                                  ; _DrawString can load a font, and then a block without a lock can move
        MOVE.L    (A0),-(SP)
        _DrawString
        MOVEA.L   wTitleHandle(A3),A0
        _HUnlock
        TST.B     -rwfColor(A6)
        BEQ.S     DoTitleString.NoColor10
        _TextMode
DoTitleString.NoColor10:
        RTS

;---------------------------------------------------------------------------------------------------
; GetRadPoint
;
; Gets the size of the corner oval from a table.
;
; In:    D5.W  offset in the table of GetRadPoint
; Out:   D0.L  height and width of the oval
; Uses:  D0
; Name:  Apple, RoundedWDEF.a:641
; Apple: Toolbox/WindowMgr/RoundedWDEF.a:641-653
;---------------------------------------------------------------------------------------------------
GetRadPoint:
        MOVE.L    GetRadPoint.radiusTable(PC,D5.W),D0
        RTS
GetRadPoint.radiusTable:
        DC.W      16,16                         ; variation codes 0 and 1: rDocProc
        DC.W      4,4                           ; 2 and 3
        DC.W      6,6                           ; 4 and 5
        DC.W      8,8                           ; 6 and 7
        DC.W      10,10                         ; 8 and 9
        DC.W      12,12                         ; 10 and 11
        DC.W      20,20                         ; 12 and 13
        DC.W      24,24                         ; 14 and 15

;---------------------------------------------------------------------------------------------------
; MakeRoundRegion
;
; Makes a region from a rectangle. The corners at the top, at the bottom, or at both are round.
;
; FrameRoundRect makes all 4 corners round. If 2 of them must be square, the routine adds a strip of
; 8 rows at that side. If the rectangle has fewer than 8 rows, the strip goes past its other side.
;
; PROCEDURE MakeRoundRegion(theRgn: RgnHandle; theRect: Rect; corner: Point; topRound, botRound:
; BOOLEAN)
;
; In:    $10(SP).L  handle of the region
;        $C(SP).L  pointer to the rectangle
;        8(SP).L  height and width of the corner oval, 0 = square corners
;        6(SP).W  not 0: round at the top
;        4(SP).W  not 0: round at the bottom
; Out:   the region. The routine removes the arguments.
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change, but not A3. It can change
;        ToolScratch.
; Apple: Toolbox/WindowMgr/RoundedWDEF.a:659-746
;---------------------------------------------------------------------------------------------------
MakeRoundRegion:
        LINK.W    A6,#0
        MOVE.L    A3,-(SP)
        TST.L     rrBotRound(A6)                ; tests topRound and botRound at the same time
        BEQ.S     MakeRoundRegion.PlainRect     ; no round corners: a rectangle is sufficient
        TST.L     rrCorner(A6)
        BNE.S     MakeRoundRegion.ComplexRect
MakeRoundRegion.PlainRect:
        MOVE.L    rrRgn(A6),-(SP)
        MOVE.L    rrRect(A6),-(SP)
        _RectRgn
        BRA.S     MakeRoundRegion.MMRDone
        ; Record the outline of the rectangle as a region. The pen is off, thus the screen does not
        ; change.
MakeRoundRegion.ComplexRect:
        _HidePen
        _OpenRgn
        MOVE.L    rrRect(A6),-(SP)
        MOVE.L    rrCorner(A6),-(SP)
        _FrameRoundRect
        MOVE.L    rrRgn(A6),-(SP)
        _CloseRgn
        _ShowPen
        ; Make the strip that covers the corners that must be square. The strip has 8 rows, but the
        ; ovals 20 and 24 (the codes 12 to 15) have a curve of 10 and 12 rows. The effect is small.
        ; For the oval 24 in the contents, the strip does not include 1 pixel at each side, in the
        ; first row after it. In a title bar of 19 rows, it covers all pixels.
        ; For the oval 20, it covers all pixels.
        MOVEA.L   rrRect(A6),A0
        TST.W     rrBotRound(A6)
        BNE.S     MakeRoundRegion.CheckTRound   ; round at the bottom: look at the top
        MOVE.W    bottom(A0),D1
        MOVE.W    D1,D0
        SUBQ.W    #8,D0                         ; the strip is the last 8 rows
        BRA.S     MakeRoundRegion.SquareIt
MakeRoundRegion.CheckTRound:
        TST.W     rrTopRound(A6)
        BNE.S     MakeRoundRegion.MMRDone       ; round at the two sides: no strip
        MOVE.W    (A0),D0
        MOVE.W    D0,D1
        ADDQ.W    #8,D1                         ; the strip is the first 8 rows
MakeRoundRegion.SquareIt:
        LEA       ToolScratch,A1
        MOVE.W    D0,(A1)+                      ; top
        MOVE.W    left(A0),(A1)+
        MOVE.W    D1,(A1)+                      ; bottom
        MOVE.W    right(A0),(A1)
        CLR.L     -(SP)
        _NewRgn
        MOVEA.L   (SP),A3                       ; A3 = region for the strip. Its handle stays on the stack as an argument
        PEA       ToolScratch
        _RectRgn
        ; Add the strip to the region.
        MOVE.L    rrRgn(A6),-(SP)
        MOVE.L    A3,-(SP)
        MOVE.L    rrRgn(A6),-(SP)               ; the result
        _UnionRgn
        MOVE.L    A3,-(SP)
        _DisposRgn
MakeRoundRegion.MMRDone:
        MOVEA.L   (SP)+,A3
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$10,SP                       ; remove the arguments
        JMP       (A0)
HitDoc_WDEF1:
        ; HitDoc_WDEF1 (RoundedWDEF.a:751) is the routine for message 1. It finds the part
        ; of the window at the point in D3: the contents, the title bar or the close box.
        ; The test for the close box is 1 row too low. The rows below are for a title bar of 19
        ; rows, and count up from the contents. The picture has the rows 5 to 15, and the test
        ; accepts the rows 4 to 14.
        ; At the 2 round corners at the bottom, some points of the frame are in the rectangle of the
        ; contents, but not in their region. For these points the result is the title bar.
        MOVEQ     #$10,D4                       ; not used
        CLR.W     -(SP)
        MOVE.L    D3,-(SP)
        MOVE.L    contRgn(A3),-(SP)
        _PtInRgn
        TST.B     (SP)+
        BEQ.S     MakeRoundRegion.NotInContent
        MOVEQ     #wInContent,D0
        BRA.S     MakeRoundRegion.DoneHitDoc
MakeRoundRegion.NotInContent:
        CLR.W     -(SP)
        MOVE.L    D3,-(SP)
        MOVE.L    structRgn(A3),-(SP)
        _PtInRgn
        TST.B     (SP)+
        BEQ.S     MakeRoundRegion.DoneHit1      ; not in the window: no part
        ; Is the point in the title bar? Move the top of the rectangle in the content region up, and
        ; test the point. Then put the correct top back.
        ; The code changes the region data for this time.
        CLR.W     -(SP)
        MOVE.L    D3,-(SP)
        MOVEA.L   contRgn(A3),A4
        MOVEA.L   (A4),A4
        ADDQ.W    #rgnBBox,A4
        MOVE.W    WHeight(A6),D0
        SUB.W     D0,(A4)                       ; top
        MOVE.L    A4,-(SP)
        _PtInRect
        MOVE.W    WHeight(A6),D0
        ADD.W     D0,(A4)                       ; the correct top again
        TST.B     (SP)+
        BEQ.S     MakeRoundRegion.DoneHit1      ; on the frame, but not at a round corner: no part
        TST.B     wGoAway(A3)
        BEQ.S     MakeRoundRegion.ItsInDrag
        TST.B     wHilited(A3)
        BEQ.S     MakeRoundRegion.ItsInDrag     ; the close box operates only in the active window
        ; Horizontal: the box has the columns 8 to 18 from the left edge of the contents.
        MOVE.W    D3,D0
        MOVEA.L   A3,A0
        BSR.W     PortToMap_WDEF1
        ADD.W     bounds+left(A0),D0
        SUB.W     portRect+left(A3),D0          ; relative to the left edge, also after SetOrigin
        CMPI.W    #18,D0
        BGT.S     MakeRoundRegion.ItsInDrag     ; too far right
        SUBQ.W    #8,D0
        BMI.S     MakeRoundRegion.ItsInDrag     ; too far left
        ; Vertical: 0 is the top of the contents, and the title bar has negative values.
        MOVE.L    D3,D0
        SWAP      D0                            ; the vertical part
        ADD.W     bounds(A0),D0
        SUB.W     portRect+top(A3),D0
        ADD.W     WBoxDelta(A6),D0
        BPL.S     MakeRoundRegion.ItsInDrag     ; below the box
        ADDI.W    #11,D0                        ; the box has 11 rows
        BMI.S     MakeRoundRegion.ItsInDrag     ; above the box
        MOVEQ     #wInGoAway,D0
        BRA.S     MakeRoundRegion.DoneHitDoc
MakeRoundRegion.ItsInDrag:
        MOVEQ     #wInDrag,D0                   ; the mouse is in the title bar
MakeRoundRegion.DoneHitDoc:
        MOVE.L    D0,WResult(A6)
MakeRoundRegion.DoneHit1:
        RTS
CalcDoc_WDEF1:
        ; CalcDoc_WDEF1 (RoundedWDEF.a:836) is the routine for message 2. It calculates
        ; contRgn and structRgn of the window from its portRect. The contents have round corners
        ; only at the bottom. The full window has 4 round corners.
        LEA       TempRect,A0
        MOVE.L    A0,-(SP)                      ; the rectangle for _OffsetRect
        MOVE.L    portRect+topLeft(A3),(A0)+
        MOVE.L    portRect+botRight(A3),(A0)
        MOVEA.L   A3,A0
        BSR.W     PortToMap_WDEF1
        MOVE.L    bounds(A0),-(SP)              ; with the sign changed, this is the distance to global coordinates
        NEG.W     2(SP)
        NEG.W     (SP)
        _OffsetRect
        MOVEA.L   contRgn(A3),A0
        CLR.W     D1                            ; square at the top
        BSR.S     GoMakeRgn
        PEA       TempRect
        MOVE.L    MinusOne,-(SP)                ; 1 pixel larger on each side, for the frame
        _InsetRect
        MOVE.W    WHeight(A6),D0
        SUBQ.W    #1,D0                         ; the frame includes 1 of these rows
        SUB.W     D0,TempRect                   ; add the title bar
        MOVEQ     #1,D1                         ; round at the top
        MOVEA.L   structRgn(A3),A0

;---------------------------------------------------------------------------------------------------
; GoMakeRgn
;
; Makes a region from TempRect, with round corners at the bottom. CalcDoc_WDEF1 calls it for the
; contents, and then continues into it for the full window.
;
; In:    D1.W  not 0: round corners also at the top
;        D5.W  offset in the table of GetRadPoint
;        A0  handle of the region
;        TempRect  the rectangle
; Out:   the region
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change, but not A3
; Apple: Toolbox/WindowMgr/RoundedWDEF.a:871-882
;---------------------------------------------------------------------------------------------------
GoMakeRgn:
        MOVE.L    A0,-(SP)
        PEA       TempRect
        BSR.W     GetRadPoint
        MOVE.L    D0,-(SP)
        MOVE.W    D1,-(SP)
        ST        -(SP)                         ; round at the bottom
        BSR.W     MakeRoundRegion
        RTS
GoAwaySymbol:
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $7FF0                         ; .###########....
        DC.W      $4010                         ; .#.........#....
        DC.W      $4010                         ; .#.........#....
        DC.W      $4010                         ; .#.........#....
        DC.W      $4010                         ; .#.........#....
        DC.W      $4010                         ; .#.........#....
        DC.W      $4010                         ; .#.........#....
        DC.W      $4010                         ; .#.........#....
        DC.W      $4010                         ; .#.........#....
        DC.W      $4010                         ; .#.........#....
        DC.W      $7FF0                         ; .###########....
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $7FF0                         ; .###########....
        DC.W      $4210                         ; .#....#....#....
        DC.W      $5250                         ; .#.#..#..#.#....
        DC.W      $4A90                         ; .#..#.#.#..#....
        DC.W      $4010                         ; .#.........#....
        DC.W      $5DD0                         ; .#.###.###.#....
        DC.W      $4010                         ; .#.........#....
        DC.W      $4A90                         ; .#..#.#.#..#....
        DC.W      $5250                         ; .#.#..#..#.#....
        DC.W      $4210                         ; .#....#....#....
        DC.W      $7FF0                         ; .###########....
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; fills the block to a multiple of 4
        DC.W      $0000                         ; ................
