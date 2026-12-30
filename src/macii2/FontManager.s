; FontManager.s
; Font Manager (Toolbox/FontMgr/FontMgr.a)
; $017A0C-$018DA2
;
; The Font Manager finds a font for a family, a size, a style and a device. It also gives the width
; of each character, and a font with the depth of the screen. It does not draw. The routines of
; QuickDraw that measure text (StdTxMeas.s, MeasureText.s) call FMSwapFont, and DrText draws with
; the same answer. The other traps are small. They start the Font Manager, tell which fonts there
; are, give the measures of a font, keep it in memory (SetFontLock), or change a variable.
;
; THE REQUEST. FMSwapFont gets the address of a record with 16 bytes:
;
;     0     the family: 0 = the system font, 1 = the application font
;     2     the size, 0 = the default size
;     4     the style bits, 1 byte
;     5     needBits, which this code ignores
;     6     the device, 0 = the screen. For a printer, the high byte gives the driver
;     8     the numerators of the scale: vertical, horizontal
;     $C    the denominators of the scale
;
; THE ANSWER. The result is always the address of FOutRec, a record in low memory. Its fields are
; the variables from FOutError to FOutDenom. They have the handle of the font, its measures, how to
; make each style, and the scale that QuickDraw must apply. FOutUnused has the styles that the font
; does not have. WidthPtr gives the address of the width table. It has 256 Fixed numbers, one for
; each character code, and then a description of the font and the request.
;
; WHERE A FONT COMES FROM. There are 2 types of family. MapFont looks for a FOND first. If the
; family has no FOND, or if its FOND gives no font, it looks for a FONT.
;
;     FONT    A resource with one size. The ID is family * 128 + size, thus the family is less than
;             512. QuickDraw makes all styles.
;     FOND    A resource for a full family, and its ID is the family. At $34 it has the number of
;             its fonts - 1, and then the size, the style and the resource ID of each font. The font
;             is an NFNT or a FONT. A FOND can also have width tables for a font of 1 point.
;
; The ROM has 4 fonts of type FONT and 3 of type NFNT (_CURS_4_.s), but no FOND. It also has
; 3 resources 'FONT' of size 0, which only give the names of the families. Only a FOND from a file,
; for example the System file, can lead to an NFNT.
;
; HOW A REQUEST GOES THROUGH THE CODE.
;
;     1. FMSwapFont compares the request with the last one (CurFMInput). If they are equal, the
;        answer is there, but the font must load again if the Memory Manager purged it. If only
;        spExtra changed, FMSwapFont corrects the width of the space character. If the text mode,
;        a color or the depth of the port changed, step 5 looks for a different font.
;     2. If not, DifFont does the full work. It looks in a list of a maximum of 12 previous width
;        tables. A table also has the handle of its font and the scale, thus a search is not
;        necessary.
;     3. If the list does not have the request, MapFont looks for a font. It tries the same size
;        first. Then it usually tries the double size, half the size, and the other sizes.
;     4. DifFont writes the measures into the output record.
;     5. DoStyle looks for the same font with the depth of the port, or makes it.
;     6. NoColors writes the styles into the output record. It makes the width table, if the table
;        does not come from the list.
;     7. The driver of a printer can then change the record and the widths (_Control).
;
; FONTS WITH MORE DEPTH. In a usual font, each pixel has 1 bit. On a screen with 2, 4 or 8 bits for
; each pixel, QuickDraw must expand these bits each time. This is slow. Thus the Font Manager keeps
; a copy of the font in which each pixel has the depth of the port. The flags in the first word of a
; font tell its type:
;
;     bits 2-3    the depth: 0 = 1 bit for each pixel, 1 = 2 bits, 2 = 4 bits, 3 = 8 bits
;     bit 7       a resource 'fctb' with the ID of the NFNT has the colors of the font
;     bit 8       the Font Manager made this font. It is not a resource
;     bit 9       the font has colors, and not only black and white
;     bit 14      do not make a copy with a different depth
;
; DoStyle looks in 3 places:
;
;     1. The FOND. An entry for a font with more depth has the depth in the high byte of its style
;        word. If there is none with the correct depth, one with less depth, but more than 1 bit,
;        becomes the source for places 2 and 3. A font with colors (bit 9) also does.
;     2. The list at SynListHandle, with the fonts that the Font Manager made before. An entry has
;        20 bytes: the handle, the type and ID of the source, the foreground and background color.
;     3. If the list has no such font, DoStyle makes a copy of the source and changes each pixel.
;        MAKESCALETBL in MAKESCALETBL.s gives the new value for each value of a pixel.
;
; The new font is usually black on white, and QuickDraw adds the color. It has the colors of the
; port if the text mode is an arithmetic mode. The same is true if the source is a font with more
; depth from the FOND, but not in the modes srcXor and addOver. The font keeps 1 bit for each pixel
; if one of these conditions is true:
;
;     - The port has a depth of 1. A black and white port that does not draw on the screen also has
;       a depth of 1.
;     - QuickDraw must make a style, but condense and extend are permitted.
;     - The text mode is srcBic, the highlight mode ($32), or a mode with 'not' such as notSrcCopy.
;     - The stack has less than 3 KB, bit 14 of the flags is 1, or there is no memory for the copy.
;
; NO FONT. If a family gives no font, Pop4SubFont selects a different one, and DifFont starts again.
; The sequence is: the application font, if it is for the same script, the first family of the
; script (3, Geneva, for Roman), and then Chicago. The last step uses only the System file and the
; ROM. FontFlag counts these steps. Some routines, such as DerefResource, do not return if the
; data does not load. They go to Pop4SubFont, which removes the return address. While a font
; loads, an alert can ask for a disk, and its text calls FMSwapFont again. FontFlag also tells the
; outer call about this.
;
; THE SCALE. The code takes the screen as 80 dots per inch. FScaleDisable selects one of 2 methods:
;
;     off    QuickDraw scales the pixels to the size of the request. The width table is for the font
;            before the scale.
;     on     QuickDraw scales only by a power of 2, or by 3/4 of it. The remaining factor changes
;            the widths and the measures. Thus the characters can have an incorrect size, but their
;            positions are those of the correct size.
;
; THE WIDTHS. If FractEnable is on, the code uses a table with fractions, from the font or from the
; FOND. If there is none, or if FractEnable is off, it uses the integers in the font. Then it adds
; the width for the styles. If FScaleDisable is on, it also multiplies by the remaining factor.
;
; WHEN THE TABLES ARE NOT CORRECT. The value -1 in LastSPExtra makes the next call of FMSwapFont
; release all fonts that the Font Manager made, and mark all width tables as not valid. These
; routines write it:
;
;     SetFScaleDisable, SetFractEnable, and InitFonts in its first call for a program
;     the Resource Manager, when it opens or closes a file, or releases or detaches a FONT
;     VIAZINIT (HEAP.s), for the new heap of a program
;     SETENTRIES (SETENTRIES.s), because the colors of a device changed
;     FlushEvents (Events.s)
;
; MEMORY. The Memory Manager can purge the previous width tables, and also a font or a FOND that is
; purgeable. The current width table stays in memory. A font that the Font Manager made stays until
; a request for a different font, because it cannot load again. A call of FMSwapFont can load data,
; thus it can move memory. BuildCharTable adds a table to a font in memory. It tells QuickDraw the
; first row of each character that is not empty, and the number of rows.
;
; WHAT IS STRANGE. InitFonts copies the address of FMSwapFont from the trap table to JSwapFont, and
; QuickDraw uses this copy. Thus a patch of the trap has no effect on QuickDraw before the next
; InitFonts. InitGraf also calls InitFonts. Before GetFontName there is a hidden picture (Theft). No
; code that uses it is known.
;
; FAULTS. FontManager, FMSwapFont, LoadPurgedFont, PurgeOnTheFly, GetPixDepth, NoColors,
; OrInSize, GotTheFont, MapScale, tryApFontID, TrySysFontFam, TryChicago, LoadNoROM,
; GetFontHandle and FindSize have faults. RealFont and BuildCharTable have faults too.

;---------------------------------------------------------------------------------------------------
; FontManager                                                                               $017A0C
;
; Trap _InitFonts. Prepares the Font Manager: the variables, the current width table, a list for 12
; more tables, and a list for the fonts that the Font Manager makes for a screen with color. Then it
; loads the system font. A second call sets the variables again, but it does not load the system
; font again.
;
; There is a fault. ShowErrorAlert calls _InitGraf, and thus this routine. After the Disk Switch
; alert (DSHook), the program continues, but its FractEnable and FScaleDisable are 0.
;
; Name:  Apple calls it InitFonts in FontMgr.a:749
; Map:   FONTMANAGER and INITFONTS
; In:    none
; Out:   none
; Uses:  D0-D2, A0, A1, and what ResErrProc changes
; Apple: Toolbox/FontMgr/FontMgr.a:749-857
;---------------------------------------------------------------------------------------------------
FontManager:
INITFONTS:
        MOVEQ     #-1,D2                        ; the mark of an entry that is not in use
        CLR.W     FOutRec                       ; FOutError
        BSR.W     SetScreenDevice               ; 80 dots per inch, the styles of QuickDraw
        CLR.W     CurFMDevice                   ; the screen
        CLR.B     FScaleDisable                 ; QuickDraw can scale fonts
        CLR.B     FractEnable                   ; only integer widths
        ST        FontFlag                      ; no call is active
        MOVE.W    SPFont,ApFontID               ; parameter RAM holds the application font - 1
        ADDQ.W    #1,ApFontID
        MOVE.B    #12,FMDefaultSize
        MOVE.L    WidthTabHandle,D0
        BNE.S     FontManager.doneAlloc         ; not the first call
        MOVE.L    #fmWidTabSize,D0
        _NewHandle +$400                        ; _NewHandle ,SYS
        BNE.S     FontManager.CantAllocWTab
        MOVE.L    A0,WidthTabHandle
        MOVEQ     #WidListSize,D0
        _NewHandle +$600                        ; _NewHandle ,SYS,CLEAR
        BNE.S     FontManager.doneAlloc         ; no memory for the list
        MOVE.L    A0,WidthListHand
        ; QuickDraw calls FMSwapFont through JSwapFont, not with the trap. This is faster. $1204 is
        ; the position of trap $A901 in the trap table in RAM. Thus a patch from before this call
        ; also gets these calls.
FontManager.doneAlloc:
        MOVE.L    $1204,JSwapFont               ; _FMSwapFont
        MOVEQ     #fmSynEntry,D0                ; one entry
        MOVE.L    SynListHandle,D1
        BLE.S     FontManager.createSynList     ; not made yet
        MOVEA.L   D1,A0
        _SetHandleSize
        BRA.S     FontManager.inval1stRecord    ; an old list: only its first entry stays
FontManager.createSynList:
        _NewHandle +$400                        ; _NewHandle ,SYS
        BNE.S     FontManager.CantAllocWTab
        MOVE.L    A0,SynListHandle
FontManager.inval1stRecord:
        MOVEA.L   (A0),A0
        MOVE.L    D2,synNFNT(A0)                ; the first entry is not in use
        ; FMExist is 0 after the first call.
        TST.B     FMExist
        BPL.S     FontManager.skipRest          ; the system font is there
        CLR.B     FMExist
        CLR.L     FOutFontHandle
        CLR.L     LastFOND                      ; no FOND
        BSR.S     InvalWidths
        ; A font input record on the stack: system font, default size, plain, the screen, scale 1 to
        ; 1.
        MOVE.L    OneOne,-(SP)                  ; fmInDenom
        MOVE.L    OneOne,-(SP)                  ; fmInNumer
        CLR.L     -(SP)                         ; face, needBits, device
        CLR.L     -(SP)                         ; family, size
        SUBQ.W    #4,SP                         ; space for the result
        PEA       4(SP)                         ; the record
        _FMSwapFont
        ADDA.W    #20,SP                        ; the record and the result
        MOVE.L    FOutFontHandle,RomFont0       ; the system font, for programs that use RomFont0
FontManager.skipRest:
        RTS
FontManager.CantAllocWTab:
        MOVEQ     #dsMemFullErr,D0
        _SysError                               ; there is no RTS: SysError does not return

;---------------------------------------------------------------------------------------------------
; InvalWidths                                                                               $017AAE
;
; Makes all width tables and all fonts for color not valid. The next request then does the full
; work.
;
; Name:  Apple, FontMgr.a:862
; In:    none
; Out:   D2.L  -1
;        LastSPExtra, FONDID, CurFMFamily  -1
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/FontMgr/FontMgr.a:862-944
;---------------------------------------------------------------------------------------------------
InvalWidths:
        MOVEA.L   LastFOND,A0                   ; the Memory Manager can purge the last FOND again
        MOVE.B    FondState,D0
        _HSetState
        MOVEQ     #-1,D2
        MOVE.L    D2,LastSPExtra                ; no request can be equal to the last one
        MOVE.W    D2,FONDID
        ; Release each font that the Font Manager made for a screen with color.
        MOVEA.L   SynListHandle,A0
        _GetHandleSize
        MOVEA.L   (A0),A1
        MOVE.L    D0,D1
        DIVU.W    #fmSynEntry,D1
        SUBQ.W    #1,D1                         ; number of entries - 1
InvalWidths.topOfLoop:
        MOVEA.L   (A1)+,A0                      ; synStrike: its handle
        CMP.L     (A1),D2                       ; synNFNT
        BEQ.S     InvalWidths.nextEntry         ; the entry is not in use
        _DisposHandle
        MOVE.L    D2,(A1)                       ; not in use now
InvalWidths.nextEntry:
        ADDA.W    #fmSynEntry-synNFNT,A1        ; to the next entry
        DBF       D1,InvalWidths.topOfLoop
        MOVEA.L   SynListHandle,A0
        MOVEQ     #fmSynEntry,D0                ; the list has only its first entry again
        _SetHandleSize
        ; Mark all tables in the list as not valid.
        MOVE.L    WidthListHand,D0
        BEQ.S     InvalWidthTab                 ; no list
        MOVEA.L   D0,A1
        MOVEA.L   (A1),A1
        MOVEQ     #NumTables-1,D1
InvalWidths.table:
        MOVE.L    (A1)+,D0
        BEQ.S     InvalWidthTab                 ; end of the list
        MOVEA.L   D0,A0
        MOVE.L    (A0),D0
        BEQ.S     InvalWidths.next              ; the Memory Manager purged this table
        MOVEA.L   (A0),A0
        MOVE.L    D2,widTabFont(A0)
        MOVE.W    D2,widthFID(A0)               ; -1 is the mark of a table that is not valid
InvalWidths.next:
        DBF       D1,InvalWidths.table

;---------------------------------------------------------------------------------------------------
; InvalWidthTab                                                                             $017B10
;
; Invalidates the current width table.
;
; In:    none
; Out:   D2.L  -1
; Uses:  D2, A0
; Apple: Toolbox/FontMgr/FontMgrPatch.a:317-323
; Name:  Apple, FontMgrPatch.a:317
;---------------------------------------------------------------------------------------------------
InvalWidthTab:
        MOVEQ     #-1,D2
        BSR.S     DerefWidthTab
        MOVE.L    D2,widTabFont(A0)
        MOVE.W    D2,widthFID(A0)
        MOVE.W    D2,CurFMFamily                ; the next request cannot be equal to the last one
        RTS

;---------------------------------------------------------------------------------------------------
; DerefWidthTab                                                                             $017B22
;
; Gets the address of the current width table.
;
; In:    none
; Out:   A0    the table. It is correct only until a block moves
; Uses:  A0
; Apple: Toolbox/FontMgr/FontMgrPatch.a:326-329
; Name:  Apple, FontMgrPatch.a:326
;---------------------------------------------------------------------------------------------------
DerefWidthTab:
        MOVEA.L   WidthTabHandle,A0
        MOVEA.L   (A0),A0
        RTS

;---------------------------------------------------------------------------------------------------
; FamSizeInD0                                                                               $017B2A
;
; Finds the correct family and size of a request. Family 0 is the system font, family 1 is the
; application font, and size 0 is the default size. For the system font, SysFontSize is the
; default size, if it is not 0.
;
; In:    A3    font input record
; Out:   D0.L  family in the high word, size in the low word
; Uses:  D0, D1
; Apple: Toolbox/FontMgr/FontMgrPatch.a:334-355
;---------------------------------------------------------------------------------------------------
FamSizeInD0:
        MOVEQ     #0,D1
        MOVE.W    (A3),D0
        BNE.S     FamSizeInD0.notSystem         ; not the system font
        MOVE.W    SysFontFam,D0
        MOVE.W    SysFontSize,D1
        BNE.S     FamSizeInD0.sysSizeOK
FamSizeInD0.notSystem:
        MOVE.B    FMDefaultSize,D1              ; D1 = the size if the request has none
        BNE.S     FamSizeInD0.sizeNonZero
        MOVEQ     #12,D1
FamSizeInD0.sizeNonZero:
        CMPI.W    #1,D0                         ; the application font?
        BNE.S     FamSizeInD0.sysSizeOK
        MOVE.W    ApFontID,D0
FamSizeInD0.sysSizeOK:
        SWAP      D0
        MOVE.W    fmInSize(A3),D0
        BNE.S     FamSizeInD0.notSizeZero
        MOVE.W    D1,D0                         ; size 0
FamSizeInD0.notSizeZero:
        RTS

;---------------------------------------------------------------------------------------------------
; FMSwapFont                                                                                $017B58
;
; Finds the bitmap font for a request of QuickDraw, and loads it. It fills the output record with
; the font, its measures, the changes for the style, and the scale factors. It also makes the width
; table, 256 Fixed widths. QuickDraw calls this routine before it measures or draws text. Thus the
; first part only finds out if the request is the same as the last one. DifFont does the full work.
;
; FUNCTION FMSwapFont(inRec: FMInput): FMOutPtr
;
; In:    4(SP).L  address of the font input record
;        A5    the globals of the caller. The high bit of QDExist tells if QuickDraw has no globals
; Out:   8(SP).L  address of the output record, always FOutRec
;        WidthPtr  address of the width table
; Uses:  D0-D2, A0, A1, and what ResErrProc changes
; Apple: Toolbox/FontMgr/FontMgrPatch.a:384-516
;
; FontFlag has 2 functions. It is -1 when no call is active. During a call it is the number of the
; next font replacement: 0, 2, 4, 6 or 8 (see Pop4SubFont). 9 or 10 is after the last one. It is -2
; if the request was not new. A call in a call is possible: when a font loads, the system can show
; an alert that asks for a disk, and the alert draws text. The inner call ends with -1 in FontFlag.
; When the outer call sees this -1, it knows that its data is incorrect, and starts again.
;---------------------------------------------------------------------------------------------------
FMSwapFont:
        LEA       FOutRec,A0
        MOVE.L    A0,8(SP)
        MOVEQ     #-1,D2
        CMP.L     LastSPExtra,D2                ; no table is valid
        BEQ.W     FMSwapFont.GoDifFont
        ADDQ.B    #1,FontFlag
        BEQ.S     FMSwapFont.notReentrant       ; it was -1: the usual condition
        ; A call in a call. The data of the outer call is not complete.
        BSR.S     InvalWidthTab
        CMPI.B    #9,FontFlag
        BEQ.W     GoTryChicago                  ; it was 8: the outer call looks for Chicago
        BGT.W     FMSwapFont.FMSwapDone         ; no replacement loaded: give the last font
        MOVE.B    #8,FontFlag                   ; DifFont uses font 0, Chicago, from 6 up
        ; Compare the request with the last one.
FMSwapFont.notReentrant:
        MOVEA.L   4(SP),A0
        LEA       CurFMInput,A1
        CMPM.L    (A0)+,(A1)+                   ; family and size
        BEQ.S     FMSwapFont.okFamSize
        ; The numbers are different, but the font can be the same. For example, 0 and the number of
        ; the system font.
        MOVE.L    A3,-(SP)
        MOVEA.L   8(SP),A3                      ; the input record: A3 is on the stack
        BSR.S     FamSizeInD0
        MOVE.L    D0,D2
        LEA       CurFMInput,A3
        BSR.S     FamSizeInD0
        MOVEA.L   (SP)+,A3
        CMP.L     D2,D0
        BNE.W     DifFont
        MOVE.L    fmInFamily-fmInFace(A0),fmInFamily-fmInFace(A1) ; the next compare is faster
FMSwapFont.okFamSize:
        CMPM.L    (A0)+,(A1)+                   ; face, needBits, device
        BEQ.S     FMSwapFont.okFaceBitsDev
        MOVE.L    -(A0),D0
        MOVE.L    -(A1),D1
        EOR.L     D0,D1
        ANDI.L    #$FF00FFFF,D1                 ; all bits but needBits
        BNE.S     FMSwapFont.GoDifFont
        MOVE.L    (A0)+,(A1)+
FMSwapFont.okFaceBitsDev:
        CMPM.L    (A0)+,(A1)+                   ; numerators
        BNE.S     FMSwapFont.GoDifFont
        CMPM.L    (A0)+,(A1)+                   ; denominators
        BNE.S     FMSwapFont.GoDifFont
        ; The same font. But spExtra of the port changes the width of the space character, thus it
        ; must also be the same.
        TST.B     QDExist
        BMI.S     FMSwapFont.StraightLineCP     ; there is no QuickDraw
        MOVEA.L   (A5),A0
        MOVE.L    (A0),D0                       ; thePort
        BEQ.S     FMSwapFont.StraightLineCP     ; no port
        MOVEA.L   D0,A0
        MOVE.W    txMode(A0),D1                 ; the text mode: the font for color can be different for each mode
        CMP.W     LastMode,D1
        BNE.S     FMSwapFont.GoDifStyle
        LEA       fgColor(A0),A1                ; the foreground and the background color
        LEA       LastFore,A0                   ; the colors of the last request
        CMPM.L    (A0)+,(A1)+
        BNE.S     FMSwapFont.GoDifStyle
        CMPM.L    (A0)+,(A1)+
        BNE.S     FMSwapFont.GoDifStyle
        MOVEA.L   D0,A0
        BSR.W     GetPixDepth                   ; D0 = the depth of the port. The colors are also important if the depth is 1
        CMP.W     LastDepth,D0
FMSwapFont.GoDifStyle:
        BNE.W     DifStyle                      ; the font is the same, but its bits for the screen can be different
        MOVEA.L   ([A5,ZA0.W]),A0               ; thePort
        MOVE.L    LastSPExtra,D0
        CMP.L     spExtra(A0),D0
        BEQ.S     FMSwapFont.StraightLineCP
        LINK.W    A6,#-fmTextMode               ; the frame of DifFont
        CLR.W     -fmSaveMap(A6)
        CLR.W     -fmWidStyle(A6)
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVEA.L   fmRequest(A6),A3
        SUBQ.B    #2,FontFlag                   ; -2
        BRA.W     AdjustSpace                   ; only the width of the space changes
FMSwapFont.GoDifFont:
        BRA.W     DifFont
FMSwapFont.StraightLineCP:
        SUBQ.B    #2,FontFlag                   ; -2
CheckPurged:
        ; DifFont also ends here. The Memory Manager can purge the font, thus make sure that it is
        ; in memory.
        MOVEA.L   FOutFontHandle,A0
        TST.L     (A0)
        BNE.S     FMSwapFont.FMSwapDone
        ; There is a bug here. If the font does not load, LoadPurgedFont does not return. It goes to
        ; Pop4SubFont, which must have the frame of DifFont. There is no frame here. A3 and A6 are
        ; registers of the caller.
        ; Thus Pop4SubFont writes a family and a size to an incorrect address, and continues with
        ; incorrect data. If A3 is the port, this changes the address of its bitmap, and QuickDraw
        ; then draws in incorrect memory.
        ; The BEQ is for this condition, but it does not branch at any time. The newer source loads
        ; the font here and goes to DifFont after an error (FontMgr.a:1207-1215).
        BSR.S     LoadPurgedFont
        BEQ.S     FMSwapFont.GoDifFont
        MOVEA.L   FOutFontHandle,A0
        BSR.W     BuildCharTable                ; make a height table, if the font has none
FMSwapFont.FMSwapDone:
        MOVEA.L   WidthTabHandle,A0
        MOVE.L    (A0),WidthPtr                 ; again for each call: the table can move
        ST        FontFlag                      ; no call is active
        MOVEA.L   (SP)+,A0
        ADDQ.W    #4,SP                         ; remove the argument
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SetUpScale                                                                                $017C5A
;
; Copies the scale factors of one direction from a width table to the output record and to low
; memory. DifFont uses it when the cache has the font.
;
; In:    A1    widthVOutput of the width table, or widthHOutput for the horizontal direction
;        D1.W  0 = vertical, 2 = horizontal
; Out:   A1    2 more
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/FontMgr/FontMgrPatch.a:532-542
;---------------------------------------------------------------------------------------------------
SetUpScale:
        LEA       FOutNumer,A0
        MOVE.W    (A1)+,0(A0,D1.W)              ; the denominator is always 256
        LEA       FScaleVFact,A0
        MOVEQ     #0,D0
        MOVE.W    widthVFactor-widthHOutput(A1),D0 ; the factor, 8 bits of fraction
        ASL.L     #8,D0                         ; 16 bits of fraction
        ; The horizontal factor is below the vertical one in low memory, but after it in the table.
        ; Thus 0 and 2 become 0 and -4.
        ADD.W     D1,D1
        NEG.W     D1
        MOVE.L    D0,0(A0,D1.W)
        RTS

;---------------------------------------------------------------------------------------------------
; DerefResource                                                                             $017C78
;
; Gets the address of the data of a font or a FOND, and loads it if it is not in memory. If it does
; not load, the routine does not return: it starts to look for a replacement font. Only code that
; has the frame of DifFont can call it, and only if its stack has no other data.
;
; In:    A0    the handle
; Out:   A0    the data
; Uses:  A0, and what ResErrProc changes
; Name:  Apple, FontMgrPatch.a:551 (DeRefResource)
; Apple: Toolbox/FontMgr/FontMgrPatch.a:551-565
;---------------------------------------------------------------------------------------------------
DerefResource:
        TST.L     (A0)
        BNE.S     alreadyLoaded

;---------------------------------------------------------------------------------------------------
; LoadPurgedFont                                                                            $017C7C
;
; Loads the data of a font or a FOND. It is the last part of DerefResource. FMSwapFont also calls
; it, which is a bug if the load has an error.
;
; In:    A0    the handle
; Out:   A0    the data. The Z flag is always 0
; Uses:  A0, and what ResErrProc changes
; Name:  ours, in DeRefResource, FontMgr.a:1287
; Apple: Toolbox/FontMgr/FontMgrPatch.a:554-565
;---------------------------------------------------------------------------------------------------
LoadPurgedFont:
        MOVE.L    A0,-(SP)
        MOVE.W    #$FFFF,RomMapInsert           ; MapTrue: look also in the resources in ROM, and load the data
        _LoadResource
        CMPI.B    #fmIdle,FontFlag              ; did an alert draw text?
        BEQ.S     LoadPurgedFont.badLoad        ; the data of this call is incorrect: start again
        TST.L     (A0)
        BEQ.S     LoadPurgedFont.badLoad        ; no data. ResErr is not tested: after a read error the data is incorrect
alreadyLoaded:
        MOVEA.L   (A0),A0
        RTS
LoadPurgedFont.badLoad:
        BRA.W     Pop4SubFont                   ; it removes the return address

;---------------------------------------------------------------------------------------------------
; PurgeOnTheFly                                                                             $017C9A
;
; Lets the Memory Manager purge the last font, if the Font Manager made it for a screen with color.
; It cannot do this before: such a font is not a resource, thus LoadResource cannot load it again
; while QuickDraw uses it.
;
; After the RTS, DifFont starts: the full work of FMSwapFont for a new request.
;
; Name:  Apple, FontMgr.a:1305
; In:    FOutFontHandle  the last font
; Out:   none
; Uses:  D0, A0, A1
;---------------------------------------------------------------------------------------------------
PurgeOnTheFly:
        CMPI.W    #-1,FONDID                    ; InvalWidths released the fonts for color
        BEQ.S     PurgeOnTheFly.nothingToDo
        MOVE.L    FOutFontHandle,D0
        BEQ.S     PurgeOnTheFly.nothingToDo     ; no font
        MOVEA.L   D0,A0
        MOVE.L    (A0),D0                       ; its address
        BEQ.S     PurgeOnTheFly.nothingToDo     ; purged
        MOVEA.L   D0,A1
        BTST      #0,(A1)                       ; bit 8 of the flags: a font that the Font Manager made
        BEQ.S     PurgeOnTheFly.nothingToDo     ; a resource
        _HPurge
PurgeOnTheFly.nothingToDo:
        RTS
DifFont:
        ; The full work of FMSwapFont for a new request. The stack is that of FMSwapFont. The code
        ; gets the data of the device. Then it looks for a width table in the cache, or finds the
        ; font with MapFont.
        ; It fills the output record and the width table. It is long: its code continues after
        ; ByteHScale, after GetPixelDepth_FontManager and after AddD6ScaleD0, up to the branch to
        ; CheckPurged.
        ; The registers while the code looks in the list. D2-D7 hold offsets in the list, -1 = none.
        ; D2 = a purged table, D3 = a table that is not valid, D5 = this table, D7 = a table in
        ; memory.
        ; D4.B = the list is full, D6.B = the cache has the widths.
        LINK.W    A6,#-fmTextMode
        CLR.W     -fmSaveMap(A6)                ; CurMap did not change
        CLR.W     -fmWidStyle(A6)               ; no width table for a style
        MOVEM.L   D3-D7/A2-A4,-(SP)
MoreDifFont:
        BSR.S     PurgeOnTheFly
        MOVEA.L   fmRequest(A6),A0
        LEA       -fmCopyInput(A6),A1           ; A3 = the copy: a replacement changes the family in it
        MOVEQ     #16,D0
        _BlockMove
        MOVEA.L   A1,A3
        MOVE.B    fmInFace(A3),FOutUnused       ; the style that QuickDraw must make
        MOVE.W    fmInDevice(A3),D0
        CMP.W     CurFMDevice,D0
        BEQ.S     TryAgain_FontManager          ; same device
        BSR.W     SetNewDevice
TryAgain_FontManager:
        ; Each replacement starts here again, with a new family in the copy.
        BSR.W     FamSizeInD0
        MOVE.L    D0,(A3)                       ; the correct family and size
        CLR.B     fmInNeedBits(A3)              ; not important for the compare below
        LEA       FontFlag,A4                   ; A4 = address of FontFlag
        CMPI.B    #6,(A4)                       ; is it time for font 0?
        BLT.S     PurgeOnTheFly.skipROMFamily
        ; From 6 up, always use family 0, Chicago. Pop4SubFont adds 2 to FontFlag before it calls
        ; TrySysFontFam. Thus this instruction also removes the family from TrySysFontFam, and that
        ; step also gets Chicago.
        CLR.W     (A3)
PurgeOnTheFly.skipROMFamily:
        TST.B     (A4)
        BPL.S     PurgeOnTheFly.DoMapFont
        ; FontFlag is negative only if FMSwapFont found -1 in LastSPExtra: no table is correct. Do
        ; the full work.
        BSR.W     InvalWidthTab
        CLR.B     (A4)
PurgeOnTheFly.DoMapFont:
        MOVE.L    WidthListHand,D0
        BEQ.S     PurgeOnTheFly.shortSkip       ; no list: only one table
        MOVEQ     #-1,D2
        CMP.L     LastSPExtra,D2
        BEQ.S     PurgeOnTheFly.invalAll
        CMP.W     CurFMFamily,D2                ; the current table is not valid: use it for the new font
        BNE.S     PurgeOnTheFly.notInvalid
        BRA.S     PurgeOnTheFly.shortSkip
PurgeOnTheFly.invalAll:
        BSR.W     InvalWidths
PurgeOnTheFly.shortSkip:
        BRA.W     PurgeOnTheFly.skipCache
        ; Look in the list for a width table for this request. The table from the most recent
        ; request is first.
PurgeOnTheFly.notInvalid:
        MOVEA.L   D0,A4
        MOVEA.L   (A4),A4
        MOVEQ     #-1,D2
        MOVEQ     #-1,D3
        SF        D4
        MOVEQ     #-4,D5
        SF        D6
        MOVEQ     #-1,D7
PurgeOnTheFly.loopTop:
        ADDQ.W    #4,D5                         ; the next width table
        MOVE.L    (A4),D1
        BEQ.W     PurgeOnTheFly.outOfLoop       ; no more tables
        MOVEA.L   D1,A0
        MOVE.L    (A0),D0
        BEQ.S     PurgeOnTheFly.rememberPurge
        MOVE.W    D5,D7                         ; a table in memory
        MOVEA.L   D0,A1
        MOVEQ     #3,D1                         ; 4 longs: family and size, face and device, numerators, denominators
        MOVEA.L   A3,A0
        LEA       widthFID(A1),A1
        CMPI.W    #-1,(A1)                      ; not valid?
        BNE.S     PurgeOnTheFly.valid
        MOVE.W    D5,D3
PurgeOnTheFly.valid:
        CMPM.L    (A0)+,(A1)+                   ; compare the fields
        DBNE      D1,PurgeOnTheFly.valid
        BNE.S     PurgeOnTheFly.loopBottom
        ; Found. The table also has all that MapFont finds: the FOND, the font, the remaining style
        ; and the scale factors.
        ST        D6
        MOVE.W    (A1),D0
        CMP.W     FONDID,D0
        BEQ.S     PurgeOnTheFly.sameFOND
        ; A different FOND: the Memory Manager can purge the previous one again.
        MOVE.B    FondState,D0
        MOVEA.L   LastFOND,A0                   ; the previous FOND
        _HSetState
        MOVE.W    (A1)+,D0
        MOVE.W    D0,FONDID
        MOVEA.L   (A1)+,A0                      ; widthFHand
        MOVE.L    A0,LastFOND
        BEQ.S     PurgeOnTheFly.noFOND
        ; There is a bug here. If the FOND must load, the width tables can move, but A1 and A4 keep
        ; the previous addresses. The newer source corrects this (FontMgrPatch.a:731-759).
        BSR.W     DerefResource
        MOVE.B    (A0),SaveFondFlags
        MOVEA.L   LastFOND,A0
        _HGetState
        MOVE.B    D0,FondState
        _HNoPurge
        BRA.S     PurgeOnTheFly.noFOND
PurgeOnTheFly.sameFOND:
        ADDQ.W    #6,A1                         ; to widthUsedFam
PurgeOnTheFly.noFOND:
        MOVE.B    (A1)+,UsedFWidths
        MOVE.B    (A1)+,FOutUnused              ; widthAFace: the style that the font does not have
        MOVEQ     #0,D1                         ; vertical
        BSR.W     SetUpScale
        MOVEQ     #2,D1                         ; horizontal
        BSR.W     SetUpScale
        MOVEA.L   (A4),A0                       ; A0 = the handle of the table, for .newWidthTable
        MOVEA.L   (A0),A1
        MOVEA.L   widTabFont(A1),A1
        MOVE.L    A1,FOutFontHandle
        BRA.S     PurgeOnTheFly.newWidthTable
PurgeOnTheFly.rememberPurge:
        MOVE.W    D5,D2
PurgeOnTheFly.loopBottom:
        ADDQ.W    #4,A4
        CMPI.W    #WidListSize-4,D5
        BCS.W     PurgeOnTheFly.loopTop
        ST        D4                            ; all 12 positions are in use
        SUBQ.W    #4,A4                         ; back to the last position
        ; Not found. Find a position for the current table in the list, and a table for the new
        ; font.
PurgeOnTheFly.outOfLoop:
        MOVEA.L   WidthTabHandle,A1
        MOVEA.L   (A1),A1
        CMPI.W    #-1,widthFID(A1)
        BEQ.S     PurgeOnTheFly.skipCache       ; the current table is not valid: use it
        EXG       D3,D5                         ; 1: a table of the list that is not valid
        TST.W     D5
        BPL.S     PurgeOnTheFly.reuseIt
        MOVE.L    #fmWidTabSize,D1
        _MaxBlock +$400
        CMP.L     D1,D0
        BLE.S     PurgeOnTheFly.useNonpurged    ; the system heap is full
        MOVE.L    D1,D0
        MOVE.W    D2,D5                         ; 2: a purged table gets a new block
        BPL.S     PurgeOnTheFly.reuseIt
        TST.B     D4                            ; 3: a new table at the end of the list
        BNE.S     PurgeOnTheFly.useNonpurged
        MOVE.W    D3,D5                         ; D5 = end of the list
        _NewHandle +$400                        ; _NewHandle ,SYS
        BNE.S     PurgeOnTheFly.skipCache       ; no memory: continue without the cache
        BRA.S     PurgeOnTheFly.reuseIt
PurgeOnTheFly.useNonpurged:
        MOVE.W    D7,D5                         ; 4: the last table that is in memory
        BMI.S     PurgeOnTheFly.skipCache       ; there is none
PurgeOnTheFly.reuseIt:
        MOVEA.L   WidthListHand,A4              ; again: the list can move
        MOVEA.L   (A4),A4
        LEA       0(A4,D5.W),A4
        MOVE.L    (A4),D1
        BEQ.S     PurgeOnTheFly.newWidthTable   ; a new table, A0 = its handle
        MOVEA.L   D1,A0
        TST.L     (A0)
        BNE.S     PurgeOnTheFly.newWidthTable   ; it has its block
        _ReallocHandle                          ; D0 = size
        BNE.S     PurgeOnTheFly.skipCache
        BRA.S     PurgeOnTheFly.reuseIt         ; the list can move: calculate A4 again
        ; Put the table in use. The tables before its position move one position down, and the table
        ; that was current gets the first position.
PurgeOnTheFly.newWidthTable:
        BRA.S     PurgeOnTheFly.skipNew
PurgeOnTheFly.skipNext:
        MOVE.L    -(A4),4(A4)
PurgeOnTheFly.skipNew:
        SUBQ.W    #4,D5                         ; is there one more table to move?
        BPL.S     PurgeOnTheFly.skipNext
        MOVE.L    WidthTabHandle,D1
        MOVE.L    A0,WidthTabHandle
        _HNoPurge                               ; the current table must stay
        MOVE.L    D1,(A4)
        MOVEA.L   D1,A0
        _HPurge                                 ; the Memory Manager can purge the previous one
        TST.B     D6
        BNE.S     PurgeOnTheFly.GotFontHandle   ; the cache has all data
PurgeOnTheFly.skipCache:
        BSR.W     InvalWidthTab
        BSR.W     MapFont                       ; the result is in FOutFontHandle
        ; The measures of the font go to the output record. If QuickDraw must not scale the font,
        ; the code below scales the measures.
PurgeOnTheFly.GotFontHandle:
        MOVEA.L   FOutFontHandle,A0
        BSR.W     DerefResource
        TST.B     FScaleDisable
        BNE.S     NewSetupHeight
        LEA       FOutAscent,A1
        MOVE.B    fAscent+1(A0),(A1)+           ; low bytes of words
        MOVE.B    fDescent+1(A0),(A1)+
        MOVE.B    fWidMax+1(A0),(A1)+
        MOVE.B    fLeading+1(A0),(A1)
        BRA.W     DoStyle

;---------------------------------------------------------------------------------------------------
; ByteScale                                                                                 $017E6E
;
; Multiplies a measure of the font by the vertical scale factor. The code continues in ByteHScale.
;
; In:    D0.B  the measure, with a sign
;        A1    destination in the output record
; Out:   A1    1 more
; Uses:  D0, D1, A1
; Apple: Toolbox/FontMgr/FontMgrPatch.a:910-924
;---------------------------------------------------------------------------------------------------
ByteScale:
        MOVE.L    FScaleVFact,D1

;---------------------------------------------------------------------------------------------------
; ByteHScale                                                                                $017E72
;
; Multiplies a measure by the factor in D1, rounds it, and writes the byte. The code of DifFont
; continues after the RTS.
;
; In:    D0.B  the measure, with a sign
;        D1.L  the factor, a Fixed number
;        A1    destination in the output record
; Out:   A1    1 more
; Uses:  D0, D1, A1
; Apple: Toolbox/FontMgr/FontMgrPatch.a:912-924
;---------------------------------------------------------------------------------------------------
ByteHScale:
        EXT.W     D0                            ; make the byte a Fixed number
        SWAP      D0
        CLR.W     D0
        ; One MOVEM makes the full stack for the 2 calls. D0 and D1 are the arguments of FixMul. D2
        ; and D3 only make space for the results: the product, and the integer from FixRound. Thus
        ; their values are not important.
        MOVEM.L   D0-D3/A0-A1,-(SP)
        _FixMul                                 ; the product is in the position of D2
        _FixRound                               ; the integer is in the position of D3
        MOVE.W    (SP)+,D0
        ADDQ.W    #2,SP                         ; the low word of D3
        MOVEM.L   (SP)+,A0-A1
        MOVE.B    D0,(A1)+
        RTS
NewSetupHeight:
        ; DifFont continues here if FScaleDisable is on. QuickDraw scales the bits only by an easy
        ; factor, thus the measures get the remaining factor.
        LEA       FOutAscent,A1
        MOVE.B    fAscent+1(A0),D0
        BSR.S     ByteScale
        MOVE.B    fDescent+1(A0),D0
        BSR.S     ByteScale
        MOVE.B    fWidMax+1(A0),D0
        MOVE.L    FScaleHFact,D1                ; a width: the horizontal factor
        BSR.S     ByteHScale
        MOVE.B    fLeading+1(A0),D0
        BSR.S     ByteScale
        BRA.S     DoStyle

;---------------------------------------------------------------------------------------------------
; GetPixelDepth_FontManager                                                                 $017EAE
;
; Gives the depth of the current port, for a font in the same depth. A font in another depth is
; slower to draw. If the port draws on the screen, this is the depth of the current device. If not,
; it is the depth of the pixel map of the port. A black and white port that is not on the screen has
; a depth of 1.
;
; After the last RTS, DifFont continues: it finds or makes a font in this depth.
;
; Name:  Apple, FontMgr.a:1730 (GetPixelDepth)
; In:    A5  the globals of the caller
; Out:   D0.L  number of bits for each pixel, 1 without QuickDraw or without a port
; Uses:  D0, A0, A1
; Apple: Toolbox/FontMgr/FontMgr.a:1730-1760
;---------------------------------------------------------------------------------------------------
GetPixelDepth_FontManager:
        TST.B     QDExist                       ; there is no QuickDraw: the depth is 1
        BMI.S     useDefault

;---------------------------------------------------------------------------------------------------
; GetPixDepth                                                                               $017EB4
;
; Gives the depth of the current port. It is GetPixelDepth_FontManager without the test for
; QuickDraw.
;
; After it, DifFont continues with the font for color. If the screen has more than 1 bit for each
; pixel, the code looks for a font with the same depth in 3 places: the FOND, the list of
; SynListHandle, and a font with less depth. From the last one it makes a new font. QuickDraw draws
; such a font faster.
;
; The registers while the code makes a font:
;        D3 = the depth of the source: 0 = 1 bit, 1 = 2 bits, 2 = 4 bits, 3 = 8 bits
;        D6 = the depth of the screen, in the same form
;        D7 = the state of the source font, for HSetState
;        A2 = handle of the new font, A3 = SP before the color table
;
; Name:  Apple, FontMgr.a:1733
; In:    A5  the globals of QuickDraw
; Out:   D0.L  number of bits for each pixel, 1 without a port
; Uses:  D0, A0, A1
; Apple: Toolbox/FontMgr/FontMgr.a:1733-1760, and 1763-2285 for the code after it
;---------------------------------------------------------------------------------------------------
GetPixDepth:
        MOVEA.L   (A5),A1
        MOVE.L    (A1),D0                       ; thePort
        BEQ.S     useDefault
        MOVEA.L   D0,A0
        MOVE.L    screenBits(A1),D0             ; the address of the screen
        TST.W     portBits+rowBytes(A0)
        BPL.S     GetPixDepth.doBits            ; a port with a bit map
        MOVEA.L   ([2.W,A0,ZA0.W]),A0           ; the pixel map of the port
        CMP.L     (A0),D0                       ; pmBaseAddr
        BEQ.S     GetPixDepth.useDevDepth
        BRA.S     GetPixDepth.usePixDepth       ; not on the screen: its own depth
GetPixDepth.doBits:
        CMP.L     portBits(A0),D0
        BNE.S     useDefault                    ; not on the screen: 1 bit
GetPixDepth.useDevDepth:
        JSR       GETDEVPIX(PC)                 ; A0 = the pixel map of the current device
GetPixDepth.usePixDepth:
        MOVEQ     #0,D0
        MOVE.W    pmPixelSize(A0),D0
        RTS
useDefault:
        MOVEQ     #1,D0
        RTS
DifStyle:
        ; FMSwapFont comes here if the font is the same as before, but the text mode, a color or the
        ; depth is different. The width table and the measures stay. Only the font for the screen
        ; changes.
        LINK.W    A6,#-fmTextMode               ; the frame of DifFont
        CLR.W     -fmSaveMap(A6)
        CLR.W     -fmWidStyle(A6)
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVEA.L   fmRequest(A6),A3
        SUBQ.B    #2,FontFlag                   ; -2: the request is not new
        BSR.W     PurgeOnTheFly                 ; the last font for color is not necessary now
        BSR.W     DerefWidthTab
        MOVEA.L   widTabFont(A0),A0             ; the font with 1 bit from MapFont
        MOVE.L    A0,FOutFontHandle
DoStyle:
        ; Find out if a font with more depth is useful. If not, go to NoColors with the font that
        ; MapFont found.
        BSR.S     GetPixelDepth_FontManager
        MOVE.L    D0,D6
        CMPI.W    #1,D6
        BEQ.S     GetPixDepth.noColors          ; black and white
        MOVE.B    FOutUnused,D0                 ; the styles that QuickDraw must make
        ANDI.B    #$9F,D0                       ; condense and extend do not change the bits
        BNE.S     GetPixDepth.noColors          ; QuickDraw makes a style only from a font with 1 bit
        _StackSpace
        CMPI.L    #$C00,D0                      ; less than 3 KB of stack: too little for MAKESCALETBL
        BLT.S     GetPixDepth.noColors
        MOVEA.L   FOutFontHandle,A0
        BSR.W     DerefResource
        BTST      #6,(A0)                       ; bit 14 of the flags: do not change the depth, for example a font for Kanji
        BEQ.S     GetPixDepth.LookForColor
GetPixDepth.noColors:
        BRA.W     NoColors
        ; D6 = 0, 1, 2 or 3 for a depth of 1, 2, 4 or 8. BFFFO gives the number of the first bit
        ; that is 1: 31, 30, 29 or 28.
GetPixDepth.LookForColor:
        BFFFO     D6{28:4},D6
        NOT.W     D6
        ANDI.W    #3,D6
        ; The usual font has the mode srcOr and is black on white.
        MOVE.W    #1,-fmTextMode(A6)            ; srcOr
        LEA       -fmColors(A6),A1
        CLR.L     (A1)+                         ; black
        CLR.W     (A1)+
        MOVEQ     #-1,D0
        MOVE.L    D0,(A1)+                      ; white
        MOVE.W    D0,(A1)
        TST.B     QDExist
        BMI.S     GetPixDepth.colorsReady       ; no QuickDraw
        MOVE.L    ([A5,ZA0.W]),D0
        BEQ.S     GetPixDepth.colorsReady       ; no port
        MOVEA.L   D0,A0
        MOVE.W    txMode(A0),D0
        ANDI.W    #$FFF7,D0                     ; without the pattern bit, which is an error for text
        MOVE.W    D0,-fmTextMode(A6)
        CMPI.W    #$32,D0                       ; the highlight mode uses a font with 1 bit
        BEQ.S     GetPixDepth.noColors
        BCLR      #5,D0                         ; an arithmetic mode?
        BNE.S     GetPixDepth.portColors        ; yes: the font gets the colors of the port
        BCLR      #2,D0                         ; a mode with "not": also 1 bit
        BNE.S     GetPixDepth.noColors
        SUBQ.W    #srcBic,D0
        BEQ.S     GetPixDepth.noColors          ; srcBic: also 1 bit
        BRA.S     GetPixDepth.colorsReady       ; the other modes: a black font, and QuickDraw adds the color
GetPixDepth.portColors:
        PEA       -fmColors(A6)
        _GetForeColor
        PEA       -fmColors+6(A6)
        _GetBackColor
        ; Look in the FOND for a font of the same size with more depth. Its style word has the depth
        ; in the high byte, in the form of D6. D0 = the style word for the request.
GetPixDepth.colorsReady:
        MOVE.L    A3,-(SP)                      ; A3 of DifFont, the copy of the request. It stays on the stack up to $018224
        MOVEQ     #0,D3                         ; the depth of the font from MapFont: 1 bit
        MOVEQ     #0,D5                         ; no second choice
        MOVE.W    D6,D7                         ; D7 = the depth of the font from the FOND
        MOVE.W    D6,D0
        ASL.W     #8,D0
        OR.B      fmInFace(A3),D0
        MOVE.B    FOutUnused,D1
        EOR.B     D1,D0                         ; without the styles that the font does not have
        BSR.W     DerefWidthTab
        MOVE.W    widthASize(A0),D2             ; the size of the font from MapFont
        MOVE.L    LastFOND,D1
        BEQ.W     GetPixDepth.noEntry           ; no FOND
        MOVEA.L   D1,A0
        MOVEA.L   (A0),A0
        LEA       fmAssoc(A0),A0
        MOVE.W    (A0)+,D1                      ; number of entries - 1
GetPixDepth.FTSLoop:
        CMP.W     (A0)+,D2                      ; the sizes are in order
        BLT.S     GetPixDepth.secondBest
        BNE.S     GetPixDepth.skipStyle
        CMP.W     (A0),D0
        BEQ.S     GetPixDepth.foundEntry        ; the same style and depth
        ; A font with less depth but more than 1 bit is the second choice, if the style is the same.
        ; The last such font in the FOND is the one that counts.
        MOVE.W    (A0),D4
        CMPI.W    #$100,D4                      ; 1 bit: MapFont has this font
        BLT.S     GetPixDepth.skipStyle
GetPixDepth.moreDepth:
        CMPI.W    #$300,D4                      ; 8 bits is the maximum
        BGE.S     GetPixDepth.skipStyle
        ADDI.W    #$100,D4                      ; the next depth, with the same style
        CMP.W     D4,D0
        BNE.S     GetPixDepth.moreDepth
        MOVE.L    A0,D5                         ; the second choice
GetPixDepth.skipStyle:
        ADDQ.W    #4,A0                         ; the next entry
        DBF       D1,GetPixDepth.FTSLoop
GetPixDepth.secondBest:
        TST.L     D5
        BEQ.S     GetPixDepth.noEntry           ; the FOND has no such font
        MOVEA.L   D5,A0
        MOVE.B    (A0),D7                       ; its depth
GetPixDepth.foundEntry:
        MOVE.W    2(A0),D0                      ; the ID
        MOVE.W    D0,D5
        BSR.W     LoadNoROM                     ; look for an 'NFNT' only in the files, and then for a 'FONT'
        BNE.S     GetPixDepth.haveDeep
        ; The font is not in a file. Look in the ROM only if the font from MapFont is also in the
        ; ROM. If not, a file has its own version of the family, and the font in the ROM can be
        ; different.
        MOVEA.L   FOutFontHandle,A0
        BSR.W     DerefResource
        MOVE.L    A0,D0
        _StripAddress
        MOVEA.L   D0,A0
        MOVE.L    ROMBase,D0
        _StripAddress
        CMPA.L    D0,A0
        BLT.S     GetPixDepth.noEntry           ; below the ROM: it is in RAM
        MOVE.W    D5,D0
        BSR.W     LoadNewStrike                 ; look in the ROM too
        BEQ.S     GetPixDepth.noEntry           ; it is not there
        ; There is a font with more depth in the FOND. If it has the correct depth and only black
        ; and white, use it as it is.
GetPixDepth.haveDeep:
        MOVE.W    D7,D3
        MOVE.L    A0,FOutFontHandle
        MOVEA.L   A0,A2
        BSR.W     BuildCharTable                ; make a height table, if the font has none
        MOVEA.L   (A2),A0
        CMP.W     D6,D7
        BNE.S     GetPixDepth.expand            ; not the correct depth
        BTST      #1,(A0)                       ; bit 9 of the flags: the font has colors
        BEQ.W     GetPixDepth.SaveFont
        ; The font has colors, or it needs a change of its depth. It gets the colors of the port,
        ; but not in the modes srcXor and addOver.
GetPixDepth.expand:
        BCLR      #5,-fmTextMode+1(A6)
        CMPI.W    #srcXor,-fmTextMode(A6)
        BEQ.S     GetPixDepth.noEntry
        PEA       -fmColors(A6)
        _GetForeColor
        PEA       -fmColors+6(A6)
        _GetBackColor
        BSET      #5,-fmTextMode+1(A6)          ; tells MAKESCALETBL to use the colors
        ; Look in the list of the fonts that this code made before. The type and ID of the font, the
        ; depth and the 2 colors must be the same.
GetPixDepth.noEntry:
        BSR.W     DerefWidthTab
        MOVE.L    WidthNFNT(A0),D5              ; the type and ID of the source font
        MOVEA.L   SynListHandle,A0
        _GetHandleSize
        DIVU.W    #fmSynEntry,D0
        SUBQ.W    #1,D0                         ; number of entries - 1
        MOVEA.L   (A0),A0
GetPixDepth.nextCEntry:
        MOVEA.L   (A0)+,A2                      ; synStrike
        MOVE.L    (A0)+,D2                      ; synNFNT, or -1 if the entry is not in use
        CMP.L     D5,D2
        BNE.S     GetPixDepth.skipToNext
        TST.L     (A2)
        BEQ.S     GetPixDepth.skipToNext        ; purged
        MOVEA.L   (A2),A3
        MOVE.W    (A3),D2                       ; the flags of the font
        LSR.W     #2,D2
        ANDI.W    #3,D2                         ; bits 2 and 3: its depth
        CMP.W     D6,D2
        BNE.S     GetPixDepth.skipToNext
        MOVEA.L   A0,A3                         ; synFGColor and synBKColor
        LEA       -fmColors(A6),A1
        MOVEQ     #2,D4                         ; 3 longs: 2 colors with 6 bytes each
GetPixDepth.checkNext:
        CMPM.L    (A3)+,(A1)+
        DBNE      D4,GetPixDepth.checkNext
        BNE.S     GetPixDepth.skipToNext
        MOVEA.L   (A2),A0
        BTST      #0,(A0)                       ; a font that this code made, or a resource?
        BEQ.S     GetPixDepth.skipNoPurge
        MOVEA.L   A2,A0
        _HNoPurge                               ; it cannot load again, thus keep it until the next change of the font
GetPixDepth.skipNoPurge:
        BRA.W     GetPixDepth.SaveFont
GetPixDepth.skipToNext:
        ADDA.W    #fmSynEntry-synFGColor,A0     ; to the next font of the list
        DBF       D0,GetPixDepth.nextCEntry
        ; Nothing found: make a new font. First get the color table of the source, if it has one.
        MOVEA.L   FOutFontHandle,A0
        _HGetState
        MOVE.W    D0,D7                         ; the state for the end
        _HNoPurge                               ; the source must stay in memory
        MOVEA.L   (A0),A0
        MOVEQ     #0,D5
        TST.B     1(A0)                         ; bit 7 of the flags: the font has a color table
        BPL.S     GetPixDepth.haveTable
        BSR.W     DerefWidthTab
        MOVE.L    WidthNFNT(A0),D0              ; the ID
        BPL.S     GetPixDepth.haveTable         ; a FONT: its ID can be that of a different NFNT, thus no color table
        SUBQ.W    #4,SP
        MOVE.L    #'fctb',-(SP)
        MOVE.W    D0,-(SP)
        _GetResource
        MOVE.L    (SP)+,D5                      ; the color table with the ID of the font, or 0
GetPixDepth.haveTable:
        MOVE.L    D5,-fmPixMap+pmTable(A6)
        MOVEA.L   SP,A3                         ; MAKESCALETBL leaves its table on the stack
        ; Make a copy of the font, and give it the size for the new depth.
        MOVEA.L   FOutFontHandle,A0
        _HandToHand                             ; the copy has the header, the bits and the tables
        TST.W     D0
        BNE.W     GetPixDepth.giveUp1           ; no memory
        _GetHandleSize
        MOVEA.L   (A0),A1
        MOVE.W    fRowWords(A1),D1
        ADD.W     D1,D1                         ; bytes in a row
        MULU.W    fFRectHeight(A1),D1
        MOVE.L    D1,D5                         ; D5 = bytes of the bits, for a depth of 1
        ASL.L     D3,D1                         ; for the depth of the source
        MOVE.L    D1,D4                         ; D4 = bytes of the bits in the source
        SUB.L     D1,D0                         ; the size without the bits
        MOVE.L    D0,D2                         ; D2 = the header and the tables after the bits
        LSL.L     D6,D5                         ; D5 = bytes of the bits in the new font
        ADD.L     D5,D0                         ; D0 = size of the new font
        _SetHandleSize
        BNE.W     GetPixDepth.giveUp            ; no memory
        MOVEA.L   A0,A2                         ; A2 = the new font
        MOVEA.L   FOutFontHandle,A0
        MOVE.W    D7,D0
        _HSetState                              ; the source gets its state again
        MOVEA.L   (A2),A1
        ; The flags of the new font: its depth in bits 2 and 3, bit 8 = made by the Font Manager,
        ; bit 9 = it has colors.
        MOVE.W    D6,D0
        ASL.W     #2,D0
        BSET      #8,D0
        MOVE.W    -fmTextMode(A6),D1
        ANDI.W    #$20,D1                       ; an arithmetic mode has colors
        LSL.W     #4,D1                         ; bit 5 becomes bit 9
        OR.W      D1,D0
        ANDI.W    #$FFF3,(A1)                   ; clear the depth of the source
        OR.W      D0,(A1)
        ; The offset of the offset/width table changes, because the bits need more space. It can be
        ; larger than a word. The high word goes to fNDescent, which has no other use.
        ; There is a fault: the code does not read the high word of the source. A large font has it
        ; in fNDescent. For such a font, the new offset is too small.
        MOVEQ     #0,D0
        MOVE.W    fOWTLoc(A1),D0                ; in words
        ADD.L     D0,D0                         ; in bytes
        SUB.L     D4,D0                         ; without the bits of the source
        ADD.L     D5,D0                         ; with the bits of the new font
        ASR.L     #1,D0                         ; in words again
        MOVE.W    D0,fOWTLoc(A1)
        SWAP      D0
        MOVE.W    D0,fNDescent(A1)              ; the high word
        ; Copy the tables of the source to the end of the new bits.
        MOVEQ     #fmFontHeader,D0
        MOVEA.L   (A0),A0                       ; the source
        ADDA.L    D4,A0
        ADDA.L    D0,A0
        ADDA.L    D5,A1                         ; the new font
        ADDA.L    D0,A1
        SUB.L     D0,D2                         ; D2 = size of the tables
        MOVE.L    D2,D0
        _BlockMove
        ; Get a table on the stack that has a word for each pixel value of the source: the value for
        ; the screen.
        MOVEQ     #1,D4
        LSL.W     D3,D4                         ; D4 = bits for each pixel of the source
        MOVE.W    D4,-fmPixMap+pmPixelSize(A6)
        PEA       -fmPixMap(A6)
        MOVE.W    -fmTextMode(A6),-(SP)         ; with the bit for the colors
        JSR       ([$1A38.W,ZA0,ZA0.W])         ; trap $AB0E: MAKESCALETBL. After it, SP is the address of the table
        MOVEA.L   FOutFontHandle,A0
        ; There is a fault: if the source was purged and does not load, DerefResource goes to
        ; Pop4SubFont. The color table and the saved A3 are still on the stack, and A3 is not the
        ; request. The exit then gives the program incorrect registers. The call at $01800C also
        ; leaves the saved A3 on the stack.
        BSR.W     DerefResource
        MOVE.W    fRowWords(A0),D2
        MULU.W    fFRectHeight(A0),D2
        ASL.L     #4,D2                         ; D2 = number of pixels in the bits
        ADDA.W    #fmFontHeader,A0              ; the bits of the source
        MOVEA.L   (A2),A1
        ADDA.W    #fmFontHeader,A1              ; the bits of the new font
        MOVEQ     #1,D5
        LSL.W     D6,D5                         ; D5 = bits for each pixel of the new font
        MOVEQ     #0,D6                         ; D6 = position in the source, in bits
        MOVEQ     #0,D3                         ; D3 = position in the new font, in bits
GetPixDepth.pixel:
        BFEXTU    (A0){D6:D4},D0                ; a pixel of the source
        MOVE.W    0(SP,D0.W*2),D0               ; its value for the screen
        BFINS     D0,(A1){D3:D5}                ; into the new font
        ADD.L     D4,D6
        ADD.L     D5,D3
        SUBQ.L    #1,D2
        BHI.S     GetPixDepth.pixel
        MOVEA.L   A3,SP                         ; remove the color table
        ; Put the new font into the list. Use the first entry that is not in use or that has a
        ; purged font. If there is none, make the list longer.
        MOVEA.L   SynListHandle,A0
        _GetHandleSize
        MOVE.L    D0,D1
        DIVU.W    #fmSynEntry,D1
        SUBQ.W    #1,D1
        MOVEA.L   (A0),A1
        MOVEQ     #-1,D2
        BRA.S     GetPixDepth.skipAdvance
GetPixDepth.nextOne:
        ADDA.W    #fmSynEntry,A1
GetPixDepth.skipAdvance:
        MOVEA.L   (A1),A3                       ; synStrike
        CMP.L     synNFNT(A1),D2
        BEQ.S     GetPixDepth.neverUsed         ; not in use: it has no handle
        TST.L     (A3)
        DBEQ      D1,GetPixDepth.nextOne
        BEQ.S     GetPixDepth.entryPurged       ; a purged font
        MOVE.W    D0,D3                         ; the size of the list = the offset of the new entry
        ADDI.W    #fmSynEntry,D0
        _SetHandleSize
        BNE.S     GetPixDepth.entryPurged       ; no memory: use the last entry again
        MOVEA.L   (A0),A1
        ADDA.W    D3,A1
        BRA.S     GetPixDepth.neverUsed
GetPixDepth.entryPurged:
        MOVEA.L   (A1),A0
        _DisposHandle                           ; release the font that was there
GetPixDepth.neverUsed:
        MOVE.L    A2,(A1)+                      ; synStrike
        BSR.W     DerefWidthTab
        MOVE.L    WidthNFNT(A0),(A1)+           ; synNFNT
        LEA       -fmColors(A6),A0
        MOVEQ     #$C,D0                        ; synFGColor and synBKColor
        _BlockMove
GetPixDepth.SaveFont:
        MOVE.L    A2,FOutFontHandle
        BRA.S     GetPixDepth.ready
        ; No memory for a new font: use the font with 1 bit.
GetPixDepth.giveUp:
        _DisposHandle                           ; the copy
GetPixDepth.giveUp1:
        MOVEA.L   FOutFontHandle,A0             ; the source gets its state again
        MOVE.W    D7,D0
        _HSetState
        BSR.W     DerefWidthTab
        MOVEA.L   widTabFont(A0),A0             ; the font with 1 bit from MapFont
        MOVE.L    A0,FOutFontHandle
GetPixDepth.ready:
        MOVEA.L   (SP)+,A3                      ; the copy of the request
NoColors:
        ; Tell QuickDraw how to make the styles that the font does not have. The table of the device
        ; has 3 bytes for each style: which field of the output record, what to add to it, and what
        ; to add to the width of each character.
        MOVE.B    FOutUnused,D1                 ; D1 = the styles
        LEA       FOutBold,A0
        CLR.L     (A0)+                         ; clear 7 bytes, to FOutExtra
        CLR.W     (A0)+
        CLR.B     (A0)+
        TST.B     D1
        BEQ.S     GetPixDepth.CheckWTable       ; plain
        MOVEQ     #0,D2
        LEA       FMStyleTab,A1
        MOVEQ     #6,D0                         ; 7 styles
        LEA       FOutBold,A0
GetPixDepth.fmStyloop:
        MOVE.B    (A1)+,D2                      ; field, from FOutBold
        MOVE.B    (A1)+,D3                      ; number to add
        MOVE.B    (A1)+,D4                      ; more width
        LSR.W     #1,D1                         ; bit 0 = bold
        BCC.S     GetPixDepth.nextSBit
        ADD.B     D3,0(A0,D2.W)
        ADD.B     D4,FOutExtra
GetPixDepth.nextSBit:
        DBF       D0,GetPixDepth.fmStyloop      ; the next style bit
        ; An underline has 3 fields of its own. Its screen row is all zero, and the correct 3
        ; bytes are at the end of the table.
        BTST      #ulineBit,FOutUnused
        BEQ.S     GetPixDepth.CheckWTable
        LEA       FOutULOffset,A0               ; offset, shadow, thickness
        MOVE.B    (A1)+,(A0)+
        MOVE.B    (A1)+,(A0)+
        MOVE.B    (A1)+,(A0)+
        ; Find the additional width for the styles, D6, a Fixed number. It comes from the FOND (a
        ; fraction for 1 point) or from the table of the device (FOutExtra, an integer). The FOND is
        ; correct only if all these conditions are true.
GetPixDepth.CheckWTable:
        MOVE.L    LastFOND,D0
        BEQ.W     GetPixDepth.MakeITab          ; there is no FOND
        TST.B     FDevDisable                   ; on: the width from the device is not important
        BNE.S     GetPixDepth.skipDevice
        TST.B     fmInDevice(A3)                ; a printer gives its own widths
        BNE.W     GetPixDepth.MakeITab
GetPixDepth.skipDevice:
        BTST      #fmIntExtra,SaveFondFlags
        BNE.S     GetPixDepth.MakeITab
        BTST      #fmIgnoreFract,SaveFondFlags
        BNE.S     GetPixDepth.computeFractExtra
        TST.B     FractEnable                   ; does the program permit fractions?
        BEQ.S     GetPixDepth.MakeITab
GetPixDepth.computeFractExtra:
        MOVEA.L   D0,A0                         ; A0 = the FOND, for DerefResource
        BSR.W     DerefResource
        TST.W     ffLast(A0)                    ; last character 0: the FOND has no data, only the list of fonts
        BEQ.S     GetPixDepth.MakeITab
        LEA       ffProperty(A0),A0             ; 9 words: plain, and then 1 for each style
        MOVE.W    (A0)+,D6                      ; 4.12 format: 12 bits of fraction
        EXT.L     D6
        MOVE.B    FOutUnused,D1
        BEQ.S     GetPixDepth.gotFractExtra     ; plain
        ; If the widths come from a width table for a style, they include the additional width of
        ; that style. Remove those styles. There is an error if each width table of the FOND has a
        ; style that FindSize does not want. After the bug at the end of FindSize, fmWidStyle then
        ; comes from an incorrect address. The code can then remove a correct style. There is also
        ; an error if the FOND has such a table, the font has accurate widths (fmHasWidths), and
        ; FractEnable is on: the widths then come from the font, and bold characters are too near to
        ; each other.
        BTST      #fmNoWidthTab,SaveFondFlags
        BNE.S     GetPixDepth.noStyleInWidths
        MOVE.W    -fmWidStyle(A6),D0
        NOT.W     D0
        AND.W     D0,D1
GetPixDepth.noStyleInWidths:
        MOVEQ     #7,D0                         ; 8 styles
GetPixDepth.exStyloop:
        MOVE.W    (A0)+,D2
        LSR.W     #1,D1                         ; bit 0 = bold
        BCC.S     GetPixDepth.nextExBit
        ; Some fonts have a negative number as a sign bit and a magnitude. A value from $8000 to
        ; $8FFF is less than -7 as a usual number, which is not possible for a width. Change it to a
        ; usual negative number.
        CMPI.W    #$8FFF,D2
        BGT.S     GetPixDepth.doNormalAdd
        BCLR      #$F,D2
        NEG.W     D2
GetPixDepth.doNormalAdd:
        EXT.L     D2
        ADD.L     D2,D6
GetPixDepth.nextExBit:
        DBF       D0,GetPixDepth.exStyloop      ; the next style bit
        ; Multiply by the size of the font. 4.12 becomes 16.16.
GetPixDepth.gotFractExtra:
        ASL.L     #4,D6
        SUBQ.W    #6,SP                         ; space for the 2 results
        CLR.W     -(SP)
        BSR.W     DerefWidthTab
        MOVE.W    widthASize(A0),-(SP)
        MOVE.L    D6,-(SP)
        _FixMul
        MOVE.L    (SP),D6                       ; D6 = the accurate value
        _FixRound
        MOVE.W    (SP)+,D0
        MOVE.B    D0,FOutExtra                  ; QuickDraw gets the integer
        ; A fault if FractEnable is on: the integer can be larger than the width in D6. Then
        ; DrText can cut the last pixel column of a bold text. The patch of Apple keeps the width
        ; of the device here.
        TST.B     FractEnable
        BNE.S     GetPixDepth.MakeWTab
GetPixDepth.MakeITab:
        MOVEQ     #0,D6
        MOVE.B    FOutExtra,D6                  ; no fractions: D6 = the integer
        EXT.W     D6
        SWAP      D6
        ; Make the width table. First write its description.
GetPixDepth.MakeWTab:
        BSR.W     DerefWidthTab
        CMPI.W    #-1,widthFID(A0)
        BNE.W     AdjustSpace
        LEA       widthSExtra(A0),A1
        CLR.L     (A1)+                         ; no space extra in the table
        MOVE.L    D6,(A1)                       ; widthStyle
        ADDA.W    #widthAFID-widthStyle,A1
        MOVE.W    FONDID,(A1)+
        MOVE.L    LastFOND,(A1)
        MOVEA.L   FOutFontHandle,A0
        BSR.W     DerefResource
        MOVEM.W   (A0),D2-D4                    ; D2 = flags, D3 = first character, D4 = last character
        MOVE.W    D4,D5
        SUB.W     D3,D5
        MOVE.W    D5,D1                         ; D1 = number of characters - 1
        ADDQ.W    #3,D5                         ; and the missing character, and the end
        ADD.W     D5,D5
        EXT.L     D5                            ; D5 = size of the offset/width table
        MOVE.W    fNDescent(A0),D0              ; the high word of the offset, if this code made the font or the font is large
        SWAP      D0
        BPL.S     GetPixDepth.notNegative
        MOVEQ     #0,D0                         ; negative: a font from a file, with the usual value in this field
GetPixDepth.notNegative:
        MOVE.W    fOWTLoc(A0),D0                ; the low word, in words, from this field
        ADD.L     D0,D0
        LEA       fOWTLoc(A0,D0.L),A1           ; A1 = the offset/width table
        ; Select the source of the widths, and get D7, the width of the missing character. There are
        ; 3 sources: the accurate table in the font, the width table in the FOND, and the integers
        ; in the font.
        MOVEQ     #0,D7
        TST.B     FractEnable
        BEQ.S     GetPixDepth.noExWidth
        BTST      #fmHasWidths,D2
        BNE.S     GetPixDepth.gotExWidth
        BTST      #fmNoWidthTab,SaveFondFlags
        BNE.S     GetPixDepth.noExWidth
        MOVE.L    A4,D0                         ; MapFont found no table in the FOND
        BEQ.S     GetPixDepth.noExWidth
        MOVEA.L   LastFOND,A1                   ; A4 = offset of the width table in the FOND
        MOVEA.L   (A1),A1
        ADDA.L    A4,A1
        BSR.W     DerefWidthTab
        MOVE.W    widthASize(A0),D0
        MOVE.W    -4(A1,D5.W),D7
        MULS.W    D0,D7                         ; 4.12 for 1 point
        ASL.L     #4,D7                         ; 16.16
        BRA.S     GetPixDepth.DoWTable
GetPixDepth.noExWidth:
        MOVE.B    -3(A1,D5.W),D7                ; the low byte of each entry is the width
        SWAP      D7
        BRA.S     GetPixDepth.DoWTable
GetPixDepth.gotExWidth:
        ADDA.L    D5,A1                         ; this table is after the offset/width table
        MOVE.W    -4(A1,D5.W),D7
        ASL.L     #8,D7                         ; 8.8 becomes 16.16
        ; D5 tells AddD6ScaleD0 to scale each width. This is necessary if QuickDraw must not scale,
        ; and the factor is not 1.
GetPixDepth.DoWTable:
        CMPI.L    #$10000,FScaleHFact
        SNE       D5
        AND.B     FScaleDisable,D5
        MOVE.L    D7,D0                         ; D7 = the final width of a missing character
        BSR.S     AddD6ScaleD0
        MOVE.L    D0,D7
        ; The characters before the first one of the font get the width of the missing character.
        BSR.W     DerefWidthTab
        BRA.S     GetPixDepth.minCharSkip
GetPixDepth.minCharLoop:
        MOVE.L    D7,(A0)+
GetPixDepth.minCharSkip:
        DBF       D3,GetPixDepth.minCharLoop
        CLR.B     UsedFWidths
        TST.B     FractEnable
        BEQ.W     CalcOldWLoop
        BTST      #fmHasWidths,D2
        BEQ.S     GetPixDepth.CheckFracWidths
        ; Source 1: the accurate widths in the font.
GetPixDepth.gotXWid1:
        MOVEQ     #0,D0
        MOVE.W    (A1)+,D3
        CMPI.W    #$FFFF,D3                     ; $FFFF = the font does not have this character
        BNE.S     GetPixDepth.notMissing
        MOVE.L    D7,D0
        BRA.S     GetPixDepth.stuffWidth
GetPixDepth.notMissing:
        MOVE.W    D3,D0
        ASL.L     #8,D0
        BSR.S     AddD6ScaleD0
GetPixDepth.stuffWidth:
        MOVE.L    D0,(A0)+
        DBF       D1,GetPixDepth.gotXWid1
        ST        UsedFWidths
        BRA.S     FillTheRest
        ; Source 2: the width table of the FOND, for a font of 1 point.
GetPixDepth.CheckFracWidths:
        BTST      #fmNoWidthTab,SaveFondFlags
        BNE.S     CalcOldWLoop
        MOVE.L    A4,D0
        BEQ.S     CalcOldWLoop
        MOVEA.L   WidthTabHandle,A4
        MOVEA.L   (A4),A4
        MOVE.W    widthASize(A4),-(SP)
        MOVEA.L   D0,A4
GetPixDepth.fxWidLoop:
        MOVEQ     #0,D0
        MOVE.W    (A1)+,D3
        CMPI.W    #$FFFF,D3
        BNE.S     GetPixDepth.inFond
        MOVE.L    D7,D0
        BRA.S     GetPixDepth.storeFond
GetPixDepth.inFond:
        MOVE.W    D3,D0                         ; multiply by the size
        MULU.W    (SP),D0
        ASL.L     #4,D0
        BSR.S     AddD6ScaleD0
GetPixDepth.storeFond:
        MOVE.L    D0,(A0)+
        DBF       D1,GetPixDepth.fxWidLoop
        ADDQ.W    #2,SP                         ; remove the size
        ST        UsedFWidths
        BRA.S     FillTheRest

;---------------------------------------------------------------------------------------------------
; AddD6ScaleD0                                                                              $01842A
;
; Adds the width for the styles to the width of a character. If D5 is set, it also multiplies the
; result by the horizontal scale factor. The code of DifFont continues after the RTS.
;
; In:    D0.L  width, Fixed. 0 stays 0
;        D5.B  not 0: multiply
;        D6.L  width for the styles, Fixed
;        A5.L  the globals of the caller, for AdjustSpace, if the high bit of QDExist is 0
;        A6.L  frame of DifFont, with -fmParamBlk, fmRequest and -fmSaveMap, for AdjustSpace
; Out:   D0.L  the new width
; Uses:  D0
; Apple: Toolbox/FontMgr/FontMgrPatch.a:1297-1321
;---------------------------------------------------------------------------------------------------
AddD6ScaleD0:
        TST.L     D0
        BEQ.S     AddD6ScaleD0.exit             ; a character with no width does not move the pen
        ADD.L     D6,D0
        TST.B     D5
        BEQ.S     AddD6ScaleD0.exit
        MOVEM.L   D1/A0-A1,-(SP)                ; 3 registers that _FixMul can change
        SUBQ.W    #4,SP                         ; space for the product
        MOVE.L    D0,-(SP)
        MOVE.L    FScaleHFact,-(SP)
        _FixMul
        MOVEM.L   (SP)+,D0-D1/A0-A1             ; D0 = the product
AddD6ScaleD0.exit:
        RTS
CalcOldWLoop:
        ; Source 3: the integer widths in the offset/width table.
        MOVEQ     #0,D0
        MOVE.W    (A1)+,D3
        CMPI.W    #$FFFF,D3                     ; $FFFF = the font does not have this character
        BNE.S     AddD6ScaleD0.skipMiss
        MOVE.L    D7,D0
        BRA.S     AddD6ScaleD0.stuffIt
AddD6ScaleD0.skipMiss:
        MOVE.B    D3,D0                         ; the high byte is the offset, the low byte is the width
        SWAP      D0
        BSR.S     AddD6ScaleD0
AddD6ScaleD0.stuffIt:
        MOVE.L    D0,(A0)+
        DBF       D1,CalcOldWLoop
FillTheRest:
        ; The characters after the last one of the font.
        MOVE.W    #255,D0
        SUB.W     D4,D0
        BRA.S     AddD6ScaleD0.whileStart
AddD6ScaleD0.maxCharLoop:
        MOVE.L    D7,(A0)+                      ; a character after the last one of the font
AddD6ScaleD0.whileStart:
        DBF       D0,AddD6ScaleD0.maxCharLoop
AdjustSpace:
        ; Correct the width of the space character, if spExtra of the port is different from the
        ; value in the table. FMSwapFont also comes here directly.
        BSR.W     DerefWidthTab
        LEA       widthSExtra(A0),A1
        MOVE.L    (A1),D7                       ; without a port: no change
        TST.B     QDExist
        BMI.S     AddD6ScaleD0.noQuickDraw
        MOVEA.L   (A5),A0                       ; thePort
        MOVE.L    (A0),D0
        BEQ.S     AddD6ScaleD0.noQuickDraw
        MOVEA.L   D0,A0
        MOVE.L    spExtra(A0),D7
        MOVE.W    txMode(A0),LastMode           ; FMSwapFont compares the next request with these 4 values
        LEA       fgColor(A0),A0
        LEA       LastFore,A2
        MOVE.L    (A0)+,(A2)+                   ; the foreground color
        MOVE.L    (A0),(A2)                     ; the background color
        MOVE.L    A1,-(SP)
        BSR.W     GetPixelDepth_FontManager
        MOVEA.L   (SP)+,A1
        MOVE.W    D0,LastDepth                  ; the depth of the port
AddD6ScaleD0.noQuickDraw:
        MOVE.L    D7,LastSPExtra
        SUB.L     (A1),D7                       ; D7 = the difference
        BEQ.S     AddD6ScaleD0.checkDevice      ; none
        ADD.L     D7,(A1)                       ; the table has the new value
        ; spExtra is a width before the scale of the request. The table is for the font before
        ; QuickDraw scales it. Thus multiply by (request: numerator / denominator) * (output:
        ; denominator / numerator).
        SUBA.W    #$C,SP
        MOVE.W    fmInNumer+2(A3),-(SP)         ; horizontal
        MOVE.W    fmInDenom+2(A3),-(SP)
        _FixRatio
        SUBQ.W    #4,SP
        MOVE.W    FOutDenom+2,-(SP)
        MOVE.W    FOutNumer+2,-(SP)
        _FixRatio                               ; the 2 results stay on the stack for _FixMul
        _FixMul
        MOVE.L    D7,-(SP)
        _FixMul
        BSR.W     DerefWidthTab
        MOVE.L    (SP)+,D0
        ADD.L     D0,4*32(A0)                   ; the space character
        ; Let the driver of a printer change the output record and the widths.
AddD6ScaleD0.checkDevice:
        MOVEQ     #-1,D0                        ; the high byte of a driver number is $FF
        MOVE.B    fmInDevice(A3),D0             ; high byte = driver number, low byte = for the driver
        BEQ.S     AddD6ScaleD0.doneStyle        ; 0 = the screen
        LEA       -fmParamBlk(A6),A0
        MOVE.W    D0,ioRefNum(A0)
        MOVE.W    #fMgrCtl1,csCode(A0)
        MOVE.L    A3,csParam(A0)                ; address of the request, or of its copy
        MOVE.W    fmInDevice(A3),csParam+4(A0)
        _Control
        ; Keep the request. FMSwapFont compares the next one with it.
AddD6ScaleD0.doneStyle:
        MOVEA.L   fmRequest(A6),A3              ; the request of the caller, without our changes
        MOVEA.L   A3,A0
        LEA       CurFMInput,A1
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        BSR.W     DerefWidthTab
        CMPI.W    #-1,widthFID(A0)
        BNE.S     AddD6ScaleD0.skipFill         ; the table is from the cache: it has its description
        MOVE.B    UsedFWidths,widthUsedFam(A0)
        MOVE.B    FOutUnused,widthAFace(A0)
        LEA       widthFID(A0),A1
        BSR.W     FamSizeInD0
        MOVE.L    D0,(A1)+                      ; the correct family and size
        ADDQ.W    #4,A3
        MOVE.L    (A3)+,(A1)+                   ; face and device
        CLR.B     fmInNeedBits-fmInNumer(A1)    ; this byte is not important for a compare
        MOVE.L    (A3)+,(A1)+                   ; numerators, denominators
        MOVE.L    (A3),(A1)
AddD6ScaleD0.skipFill:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        MOVE.W    -fmSaveMap(A6),D0
        BEQ.S     AddD6ScaleD0.skipSave
        MOVE.W    D0,CurMap                     ; TryChicago changed it
AddD6ScaleD0.skipSave:
        UNLK      A6
        BRA.W     CheckPurged                   ; back to FMSwapFont

;---------------------------------------------------------------------------------------------------
; MapFont                                                                                   $018554
;
; Finds the font for a request, loads it, and calculates the scale factors. It looks first in the
; FOND of the family. If there is no FOND, or if it gives no font, the routine looks for a FONT. The
; resource ID of a FONT is family * 128 + size. If there is no font of the family at all,
; Pop4SubFont tries a different family. The routine is long: it goes through OldFontLookUp or
; NewFontLookUp, then GotTheFont, and ends with the RTS of MapScale.
;
; In:    A3    copy of the request, with the correct family and size
;        A6    frame of DifFont
; Out:   FOutFontHandle  the font, in memory
;        A4.L  offset of the width table in the FOND, or 0
;        FOutUnused  the styles that the font does not have
;        FOutNumer, FScaleHFact, FScaleVFact, widthASize, widTabFont
; Uses:  D0-D7, A0-A2, A4, and what ResErrProc changes
; Apple: Toolbox/FontMgr/FontMgrPatch.a:1470-1541
;---------------------------------------------------------------------------------------------------
MapFont:
        SUBA.L    A4,A4                         ; no width table of a FOND
        MOVE.W    fmInSize(A3),D5
        MOVE.W    (A3),D3
        ; Calculate the size in dots of this device: size * (horizontal numerator / denominator) *
        ; (dots per inch / 80). The nominal screen has 80 dots per inch. The result stays on the
        ; stack.
        SUBA.W    #14,SP                        ; space for the result and 3 steps
        MOVE.W    FMDotsPerInch+2,-(SP)
        MOVE.W    #80,-(SP)
        _FixRatio
        SUBQ.W    #4,SP
        MOVE.W    fmInNumer+2(A3),-(SP)
        MOVE.W    fmInDenom+2(A3),-(SP)
        _FixRatio
        _FixMul
        CLR.W     -(SP)
        MOVE.W    D5,-(SP)
        _FixMul
        _FixRound
        CMP.W     FONDID,D3
        BEQ.S     MapFont.sameFDef              ; the same family as last time: LastFOND has its FOND, or 0
        ; The FOND in use must stay in memory. Give the previous FOND its state back, and prevent a
        ; purge of the new one.
        MOVEA.L   LastFOND,A0
        MOVE.B    FondState,D0
        _HSetState                              ; LastFOND can be 0 here
        MOVE.W    D3,D1
        MOVE.W    #$FFFF,RomMapInsert           ; MapTrue: look also in the resources in ROM, for the next call only
        BSR.W     GetFOND
        BEQ.S     MapFont.doneFDEFGet           ; no FOND
        MOVEA.L   (A0),A1
        MOVE.B    (A1),SaveFondFlags            ; the high byte of ffFlags
        _HGetState
        MOVE.B    D0,FondState
        _HNoPurge
MapFont.doneFDEFGet:
        CMPI.B    #fmIdle,FontFlag              ; an inner call sets it
        BEQ.W     Pop6SubFont                   ; an alert drew text: start again
        MOVE.W    D3,FONDID
        MOVE.L    A0,LastFOND                   ; 0 if there is none
MapFont.sameFDef:
        MOVE.L    LastFOND,D0
        BNE.W     NewFontLookUp
        CMPI.W    #512,D3                       ; a FONT has only 9 bits for the family
        BCS.S     OldFontLookUp
        BRA.W     Pop6SubFont                   ; no font: try a different family

;---------------------------------------------------------------------------------------------------
; OrInSize                                                                                  $0185D0
;
; Loads the FONT of the same family in a different size. After it, the code of MapFont continues.
;
; In:    D0.W  the size
;        D3.W  resource ID with a different size
; Out:   A0    the font
;        D3.W  the new resource ID
;        Z     1 = there is no such font, or its data did not load.
; Uses:  D0, D3, A0, and what ResErrProc changes
; Name:  Apple, FontMgrPatch.a:1545
; Apple: Toolbox/FontMgr/FontMgrPatch.a:1545-1550
;---------------------------------------------------------------------------------------------------
OrInSize:
        ANDI.W    #$FF80,D3                     ; keep the family
        OR.W      D0,D3
        BSR.W     GetFontHandle
        BVS.W     Pop8SubFont                   ; an alert drew text: remove also the return address of this routine
        RTS
OldFontLookUp:
        ; The family has no FOND, or its FOND gave no font (FindSize). D3 = the family.
        MOVE.W    (SP)+,D0
        BNE.S     OrInSize.notZero              ; a size of 0 becomes 1
        MOVEQ     #1,D0
OrInSize.notZero:
        ANDI.W    #127,D0                       ; an error: 128 becomes 0, and the scan below then starts at 0
        ASL.W     #7,D3
        OR.W      D0,D3
        MOVE.W    D0,D7                         ; D7 = the size
        BSR.W     GetFontHandle
        BVS.W     Pop4SubFont                   ; an alert drew text
        BNE.S     GotTheFont                    ; the same size
        ; Try the double size, and then half the size. QuickDraw scales these easily.
        MOVE.W    D3,D4                         ; D4 = the ID that we want
        MOVE.W    D7,D0
        CMPI.W    #64,D0                        ; the double size must fit in 7 bits
        BGE.S     OrInSize.SkipDouble
        ADD.W     D0,D0
        BSR.S     OrInSize
        BNE.S     GotTheFont
OrInSize.SkipDouble:
        MOVE.W    D7,D0                         ; try half of the size
        LSR.W     #1,D0
        BCS.S     OrInSize.SkipHalf             ; an odd size has no half
        BSR.S     OrInSize
        BNE.S     GotTheFont
        ; Try each size, 1 more or 1 less each time. The first direction is up. But if QuickDraw
        ; must not scale, the first direction is down, thus the characters are smaller than the
        ; request and not larger.
OrInSize.SkipHalf:
        MOVE.W    D4,D3
        MOVEQ     #1,D6
        TST.B     FScaleDisable
        BEQ.S     ScanFontLoop
        MOVEQ     #-1,D6
ScanFontLoop:
        ADD.W     D6,D3
        ANDI.W    #$7F,D3
        BEQ.W     ScanDone                      ; 0 or 128: the end of this direction
        MOVE.W    D4,D0
        ANDI.W    #$FF80,D0
        OR.W      D0,D3
        BSR.W     GetFontHandle
        BVS.W     Pop4SubFont
        BEQ.S     ScanFontLoop
GotTheFont:
        ; The font is in memory. Keep it, and calculate the scale.
        MOVE.L    A0,FOutFontHandle
        BSR.W     BuildCharTable
        SUBQ.W    #4,SP
        MOVE.W    fmInSize(A3),-(SP)
        MOVE.W    D3,-(SP)
        ; For a FONT, this gets the size from the resource ID. But for a font from a FOND, D3 is the
        ; size, and a size of more than 127 becomes incorrect. Thus a 144 point font gets the size
        ; 16, and the scale is 9 times too large. A size of 128 becomes 0, and FixRatio gives
        ; $7FFFFFFF.
        ANDI.W    #127,(SP)
        _FixRatio
        MOVE.L    (SP)+,D6                      ; D6 = size of the request / size of the font
        BSR.W     DerefWidthTab
        MOVE.W    D3,widthASize(A0)             ; for a FONT this is the full resource ID. A fault if the family also has a FOND: NoColors uses it as the size
        MOVE.L    FOutFontHandle,widTabFont(A0)
        ; MapScale runs 2 times: first the call, for the vertical direction, and then the code goes
        ; into it for the horizontal direction.
        MOVEQ     #0,D5
        BSR.S     MapScale
        MOVEQ     #2,D5

;---------------------------------------------------------------------------------------------------
; MapScale                                                                                  $018668
;
; Calculates the scale of the font in one direction. QuickDraw can do it all, or, if FScaleDisable
; is on, only an easy part: a power of 2, or 3/4 of it. The remaining factor goes to FScaleHFact or
; FScaleVFact, and changes the widths and the measures, not the bits.
;
; In:    D5.W  0 = vertical, 2 = horizontal
;        D6.L  size of the request / size of the font, Fixed
;        A3    the request
;        A6    frame of DifFont, with fmRequest, for Pop4SubFont
; Out:   FOutNumer, FOutDenom  the scale for QuickDraw, with the denominator 256
;        FScaleVFact, FScaleHFact  the remaining factor, Fixed. It is 1 if QuickDraw does all
;        the same values in the current width table
; Uses:  D0-D2, A0, A1
; Name:  Apple, FontMgrPatch.a:1647
; Apple: Toolbox/FontMgr/FontMgrPatch.a:1647-1728
;---------------------------------------------------------------------------------------------------
MapScale:
        ; Scale = (numerator / denominator of the request) * (dots per inch / 80) * D6.
        SUBA.W    #$C,SP
        MOVE.W    fmInNumer(A3,D5.W),-(SP)
        MOVE.W    fmInDenom(A3,D5.W),-(SP)
        _FixRatio
        SUBQ.W    #4,SP
        LEA       FMDotsPerInch,A0
        MOVE.W    0(A0,D5.W),-(SP)
        MOVE.W    #80,-(SP)
        _FixRatio
        _FixMul
        MOVE.L    D6,-(SP)
        _FixMul
        LEA       FOutNumer,A0
        MOVE.L    (SP)+,D0
        ADDI.L    #$80,D0                       ; one half of the last bit: the nearest value, not a cut
        LSR.L     #8,D0                         ; 8 bits of fraction
        MOVE.W    D0,0(A0,D5.W)
        MOVE.W    #256,FOutDenom-FOutNumer(A0,D5.W)
        MOVE.L    FPOINTONE(PC),D1              ; factor 1: QuickDraw does all
        TST.B     FScaleDisable
        BEQ.S     MapScale.GoScaleLess          ; scaling is on
        ; Scaling is off. D0 = the scale for QuickDraw, D1 = the remaining factor, both with 256 as
        ; 1. Move powers of 2 from D1 to D0 until D1 is from 3/4 to 2.
        ; If D1 is 0, or $8000 and more, this has no end: the routine does not return.
        MOVEQ     #0,D1
        MOVE.W    D0,D1
        MOVE.W    #256,D0
MapScale.large:
        CMPI.W    #512,D1                       ; 2 or more
        BCS.S     MapScale.small
        ASL.W     #1,D0
        ASR.W     #1,D1
        BRA.S     MapScale.large
MapScale.small:
        CMPI.W    #192,D1                       ; less than 3/4
        BCC.S     MapScale.middle
        ASR.W     #1,D0
        ASL.W     #1,D1
        BRA.S     MapScale.small
MapScale.middle:
        CMPI.W    #256,D1                       ; from 1 to 2: good
        BCC.S     MapScale.doneScale
        ; From 3/4 to 1: move a factor 3/4 to D0. Then D1 is from 1 to 4/3.
        MOVE.W    D0,D2
        ADD.W     D0,D0
        ADD.W     D2,D0
        ASR.W     #2,D0
        ASL.W     #2,D1
        DIVU.W    #3,D1
        EXT.L     D1                            ; remove the remainder
MapScale.doneScale:
        MOVE.W    D0,0(A0,D5.W)
        ASL.L     #8,D1                         ; Fixed
MapScale.GoScaleLess:
        TST.W     D5                            ; which direction?
        BEQ.S     MapScale.didVChange
        MOVE.L    D1,FScaleHFact
        BRA.S     MapScale.scaleless
MapScale.didVChange:
        MOVE.L    D1,FScaleVFact
MapScale.scaleless:
        MOVEA.L   WidthTabHandle,A1             ; the cache also keeps the scale
        MOVEA.L   (A1),A1
        LEA       widthVOutput(A1),A1
        MOVE.W    D0,0(A1,D5.W)
        ASR.L     #8,D1                         ; 8 bits of fraction
        MOVE.W    D1,widthVFactor-widthVOutput(A1,D5.W)
        RTS                                     ; after the horizontal direction, this is the end of MapFont
ScanDone:
        ; ScanFontLoop came to the end of the sizes. Go in the other direction, if this was the
        ; first one.
        TST.B     FScaleDisable
        BEQ.S     MapScale.scaleOn
        NEG.W     D6
        BMI.S     Pop4SubFont                   ; we looked up and down: no font
        BRA.S     MapScale.otherWay
MapScale.scaleOn:
        NEG.W     D6
        BPL.S     Pop4SubFont                   ; we looked up and down: no font
MapScale.otherWay:
        MOVE.W    D4,D3                         ; start again from the size that we want
        BRA.W     ScanFontLoop
Pop8SubFont:
        ; The replacement of a font. There is no font for the request, or its data did not load.
        ; Each of these 3 entries removes a number of bytes from the stack, up to the frame of
        ; DifFont. Then DifFont starts again with a different family, or after an alert with the
        ; same.
        ADDQ.W    #2,SP                         ; 2 return addresses
Pop6SubFont:
        ADDQ.W    #2,SP                         ; a size and a return address
Pop4SubFont:
        ADDQ.W    #4,SP                         ; a return address
        MOVE.W    (A3),D3                       ; the family of the last try
        MOVEQ     #0,D0
        MOVE.B    FontFlag,D0
        BPL.S     MapScale.nextStep
        ; FontFlag is negative. It is -1 if an alert drew text while the font loaded. It is -2
        ; after DifStyle, or after the bug at CheckPurged. The family can be good: try it again.
        BSR.W     InvalWidthTab
        CLR.B     FontFlag
        BRA.S     MapScale.skipDispatch
        ; There is no test for the end of the table. If FontFlag is 10, the routine reads the first
        ; instruction after the table as an offset, and the JSR goes to $01B992, in the code of
        ; BitBlt.
        ; This is possible only if Chicago also gives no font, from the system file and from the
        ; ROM. FontFlag can also be 9, because FMSwapFont adds 1 to 8 for a call in a call. The
        ; offset then comes from an odd address, and the JSR goes to $01DF8C.
MapScale.nextStep:
        ADDQ.B    #2,FontFlag
        MOVE.W    MapScale.subTable(PC,D0.W),D0
        JSR       MapScale.subTable(PC,D0.W)    ; D3 = the new family
MapScale.skipDispatch:
        MOVEA.L   fmRequest(A6),A1              ; the request of the caller
        MOVE.W    D3,fmInFamily(A3)
        MOVE.W    fmInSize(A1),fmInSize(A3)
        BRA.W     TryAgain_FontManager
        ; The routines for each value of FontFlag.
MapScale.subTable:
        DC.W      tryApFontID-MapScale.subTable ; 0  the application font
        DC.W      TryNeighborhoodBase-MapScale.subTable ; 2  the first family of the script
        DC.W      TrySysFontFam-MapScale.subTable ; 4  the system font
        DC.W      TryChicago-MapScale.subTable  ; 6  Chicago, from the system file or from the ROM
        DC.W      TryChicago-MapScale.subTable  ; 8  Chicago again, or after an alert

;---------------------------------------------------------------------------------------------------
; tryApFontID                                                                               $018764
;
; Replacement 0: the application font, if it is for the same script as the family that did not load.
; If not, the routine goes directly to the next replacement. Each script has 512 family numbers, and
; Roman has all numbers below $4000.
;
; In:    D3.W  the family that did not load
; Out:   D3.W  the application font
; Uses:  D0-D3
; Apple: Toolbox/FontMgr/FontMgrPatch.a:1810-1828
;---------------------------------------------------------------------------------------------------
tryApFontID:
        MOVE.W    ApFontID,D1
CheckNeighborhood:
        MOVEQ     #9,D2                         ; divide by 512
        LSR.W     D2,D1
        SUBI.W    #31,D1                        ; $4000 becomes 1
        BPL.S     tryApFontID.apForiegn
        MOVEQ     #0,D1                         ; Roman = 0
tryApFontID.apForiegn:
        MOVE.W    D3,D0
        LSR.W     D2,D0
        SUBI.W    #31,D0
        BPL.S     tryApFontID.notRoman
        MOVEQ     #0,D0
tryApFontID.notRoman:
        CMP.W     D0,D1
        BNE.S     Pop4SubFont                   ; a different script: try the next replacement
        ; There is a bug here. TrySysFontFam also comes here, and also gets the application font.
        ; The bug has no effect, because DifFont changes the family to 0 for that replacement.
        MOVE.W    ApFontID,D3
        RTS

;---------------------------------------------------------------------------------------------------
; TryNeighborhoodBase                                                                       $01878A
;
; Replacement 2: the first family of the script. For Roman it is Geneva.
;
; In:    D3.W  the family that did not load
; Out:   D3.W  the new family
; Uses:  D3
; Name:  Apple, FontMgrPatch.a:1831
; Apple: Toolbox/FontMgr/FontMgrPatch.a:1831-1838
;---------------------------------------------------------------------------------------------------
TryNeighborhoodBase:
        CMPI.W    #$4000,D3
        BCS.S     TryNeighborhoodBase.mustBeRoman
        ANDI.W    #$FE00,D3                     ; 512 families for each script
        RTS
TryNeighborhoodBase.mustBeRoman:
        MOVEQ     #3,D3                         ; Geneva
        RTS

;---------------------------------------------------------------------------------------------------
; TrySysFontFam                                                                             $01879A
;
; Replacement 4: the system font, if it is for the same script. But the code that it goes to gives
; the application font, and DifFont then changes the family to 0, Chicago.
;
; In:    D3.W  the family that did not load
; Out:   D3.W  the application font
; Uses:  D0-D3
; Name:  Apple, FontMgrPatch.a:1841
; Apple: Toolbox/FontMgr/FontMgrPatch.a:1841-1843
;---------------------------------------------------------------------------------------------------
TrySysFontFam:
        MOVE.W    SysFontFam,D1
        BRA.S     CheckNeighborhood
GoTryChicago:
        LINK.W    A6,#-fmTextMode               ; the frame of DifFont. A fault: the code does not clear fmWidStyle, thus NoColors can use old data
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVEA.L   fmRequest(A6),A3
        BSR.S     TryChicago
        BRA.W     MoreDifFont                   ; DifFont, with family 0

;---------------------------------------------------------------------------------------------------
; TryChicago                                                                                $0187B2
;
; Replacements 6 and 8: Chicago, family 0. The Resource Manager must look only in the system file
; and the ROM, not in the files of the application. DifFont puts CurMap back at its end.
; There is a fault if the routine operates 2 times in one request, for replacement 6 and then for 8.
; The second time, it saves SysMap, which it wrote the first time. CurMap then stays SysMap at the
; end. The same occurs if an alert draws text during replacement 6, and the
; replacements then come to 6 again.
;
; In:    A6    frame of DifFont
; Out:   D3.W  0
; Uses:  D3
; Name:  Apple, FontMgrPatch.a:1855 (TryChicago)
; Apple: Toolbox/FontMgr/FontMgrPatch.a:1855-1859
;---------------------------------------------------------------------------------------------------
TryChicago:
        MOVE.W    CurMap,-fmSaveMap(A6)
        MOVE.W    SysMap,CurMap
        MOVEQ     #0,D3
        RTS

;---------------------------------------------------------------------------------------------------
; SetNewDevice                                                                              $0187C2
;
; Gets the dots per inch and the style table of a new device. For a printer, the driver writes them
; directly to low memory.
;
; In:    D0.W  the device, 0 = the screen
;        A3    the request
; Out:   FMDotsPerInch, FMStyleTab
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/FontMgr/FontMgrPatch.a:1876-1895
;---------------------------------------------------------------------------------------------------
SetNewDevice:
        TST.W     D0
        BEQ.S     SetScreenDevice
        MOVEQ     #-1,D0                        ; the high byte of a driver number is $FF
        MOVE.B    fmInDevice(A3),D0
        MOVEQ     #ioQElSize,D1
        SUBA.L    D1,SP                         ; a parameter block on the stack
        LEA       ioRefNum(SP),A0
        MOVE.W    D0,(A0)+
        MOVE.W    #fMgrCtl1,(A0)+               ; csCode
        LEA       FMDotsPerInch,A1              ; csParam: address for the 28 bytes
        MOVE.L    A1,(A0)+
        MOVE.W    fmInDevice(A3),(A0)+          ; the low byte is for the driver
        MOVEA.L   SP,A0
        _Status
        ADDA.L    D1,SP
        RTS

;---------------------------------------------------------------------------------------------------
; SetScreenDevice                                                                           $0187EC
;
; Copies the data of the screen to FMDotsPerInch and FMStyleTab.
;
; In:    A6    frame of DifFont, with -fmStyleID, only for GoLoadStrike
; Out:   FMDotsPerInch, FMStyleTab
; Uses:  D0, A0, A1
; Name:  Apple, FontMgrPatch.a:1900
; Apple: Toolbox/FontMgr/FontMgrPatch.a:1908-1912
;---------------------------------------------------------------------------------------------------
SetScreenDevice:
        LEA       FMDotsPerInch,A1
        LEA       ScreenStyleTab(PC),A0
        MOVEQ     #28,D0
        _BlockMove
        RTS
GoLoadStrike:
        ; FindSize comes here with the address of the style and the ID of a font in the FOND.
        MOVE.L    (A0),D0
        MOVE.L    D0,-fmStyleID(A6)             ; FindSize.foundMatch0 compares the ID later

;---------------------------------------------------------------------------------------------------
; LoadNewStrike                                                                             $018800
;
; Loads a font with a given ID, from the files or from the ROM. The code continues in LoadNoROM.
;
; Name:  Apple, FontMgr.a:3425
; In:    D0.W  the ID
; Out:   as GetFontHandle
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/FontMgr/FontMgr.a:3425-3426
;---------------------------------------------------------------------------------------------------
LoadNewStrike:
        MOVE.W    #-1,RomMapInsert              ; MapTrue: look also in the resources in ROM, and load the data

;---------------------------------------------------------------------------------------------------
; LoadNoROM                                                                                 $018806
;
; Loads a font with a given ID, and writes its type and ID in the width table. It looks for an
; 'NFNT' first. If there is none, it goes to FontOnlyLoad, which looks for a 'FONT'. Called
; directly, it looks for an 'NFNT' only in the files. But FontOnlyLoad looks for a 'FONT' in the ROM
; too.
;
; Name:  Apple, FontMgr.a:3428
; In:    D0.W  the ID
; Out:   as GetFontHandle
;        WidthNFNT of the width table  the type and ID of the font
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/FontMgr/FontMgr.a:3428-3480
;---------------------------------------------------------------------------------------------------
LoadNoROM:
        MOVE.W    D0,-(SP)                      ; the ID, for the width table or for FontOnlyLoad
        SUBQ.W    #4,SP
        MOVE.L    #'NFNT',-(SP)
        MOVE.W    D0,-(SP)
        _GetResource
        MOVE.L    (SP)+,D0
        BEQ.S     FontOnlyLoad                  ; the ID is still on the stack
        BSR.W     DerefWidthTab
        MOVE.W    #-$8000,WidthNFNT(A0)         ; an 'NFNT'
        MOVE.W    (SP)+,WidthNFNT+2(A0)         ; its ID
        TST.W     D0                            ; Z for WeGotIt, but only from the low word of the handle
        BRA.S     WeGotIt

;---------------------------------------------------------------------------------------------------
; GetStrike                                                                                 $01882A
;
; Gets the handle of a FONT, but does not load its data. The caller only must know if the font is
; there. If the data is not in memory, the result is "no such font", see GetFontHandle.
;
; In:    D1.W  resource ID
; Out:   the same as GetFontHandle, but do not use V. It is 1 if no call of FMSwapFont is active
; Uses:  D0, A0
; Name:  Apple, FontMgrPatch.a:1946
; Apple: Toolbox/FontMgr/FontMgrPatch.a:1946-1953
;---------------------------------------------------------------------------------------------------
GetStrike:
        MOVE.W    #$FF00,RomMapInsert           ; MapFalse: look also in the resources in ROM, but do not load
        MOVE.W    D1,-(SP)
        BRA.S     fontOnlyNoLoad

;---------------------------------------------------------------------------------------------------
; GetFontHandle                                                                             $018834
;
; Loads a FONT. It gives 2 answers at the same time in the condition codes, thus the caller can use
; BVS and then BEQ or BNE. A FONT with less than $24 bytes is not a font, and the result is the same
; as for no font. The smallest font has the header, 1 word of bits, 2 words of the
; location table, and 2 of the offset/width table.
;
; There is a fault for GetStrike, which does not load the FONT. If the data is not in memory,
; _GetHandleSize gives a value that is not above 0. Thus RealFont tells that there is no such font.
; The newer source asks the Resource Manager for the size (FontMgr.a:3519-3527, 1987-07-01).
;
; In:    D3.W  resource ID
; Out:   A0    the handle, also of a FONT that is too small. 0 if there is no such FONT
;        D0.W  the condition codes
;        Z     1 = there is no such font, or its data did not load.
;        V     1 = an alert drew text during the load, thus the data of this call is incorrect
; Uses:  D0, A0, and what ResErrProc changes
; Name:  Apple, FontMgr.a:3492
; Apple: Toolbox/FontMgr/FontMgr.a:3492-3542
;---------------------------------------------------------------------------------------------------
GetFontHandle:
        MOVE.W    D3,-(SP)
FontOnlyLoad:
        MOVE.W    #$FFFF,RomMapInsert           ; MapTrue
        MOVEQ     #0,D0
        MOVE.W    (SP),D0                       ; the ID, with the high word 0: a 'FONT'
        BSR.W     DerefWidthTab
        MOVE.L    D0,WidthNFNT(A0)
fontOnlyNoLoad:
        MOVE.W    (SP)+,D0                      ; the ID
        SUBQ.W    #4,SP
        MOVE.L    #'FONT',-(SP)
        MOVE.W    D0,-(SP)
        _GetResource
        MOVE.L    (SP)+,D0
        BEQ.S     WeGotIt                       ; no such FONT: D0 is 0
        MOVEA.L   D0,A0
        _GetHandleSize
        CMPI.L    #$24,D0
        SLT       D0                            ; $FF = too small for a font
        BRA.S     GetFontHandle.setZBit
WeGotIt:
        MOVEA.L   D0,A0
        SEQ       D0                            ; D0 = $FF if there is no font
GetFontHandle.setZBit:
        ANDI.W    #4,D0                         ; bit 2 = Z
        CMPI.B    #fmIdle,FontFlag              ; an inner call sets it
        BNE.S     GetFontHandle.noDskSwitch
        BSET      #1,D0                         ; bit 1 = V
GetFontHandle.noDskSwitch:
        MOVE.W    D0,CCR
        RTS

;---------------------------------------------------------------------------------------------------
; FindSize                                                                                  $018880
;
; Looks for a size in the FOND, and loads the first font of that size. The entries are in the order
; of their sizes. The code after this routine is the part of MapFont for a family with a FOND.
;
; In:    A2    handle of the FOND
;        D3.W  the size
;        A6    frame of DifFont, with -fmStyleID and -fmWidStyle
; Out:   the same as GetFontHandle. Without an entry of this size only Z = 1 and V = 0 are correct.
;        fmStyleID of the frame  style and ID of the entry, if there is one
; Uses:  D0, D1, A0, and what ResErrProc changes
; Name:  Apple, FontMgrPatch.a:2002
; Apple: Toolbox/FontMgr/FontMgrPatch.a:2002-2015
;---------------------------------------------------------------------------------------------------
FindSize:
        MOVEA.L   (A2),A0
        LEA       fmAssoc(A0),A0
        MOVE.W    (A0)+,D1                      ; number of entries - 1
FindSize.fSizeLoop:
        CMP.W     (A0)+,D3
        BEQ.W     GoLoadStrike                  ; found: load it. GoLoadStrike returns to the caller
        BLT.S     FindSize.cantFind             ; the next entries are all larger
        ADDQ.W    #4,A0                         ; style and ID
        DBF       D1,FindSize.fSizeLoop
FindSize.cantFind:
        MOVEQ     #0,D0                         ; Z = 1, V = 0
        RTS
NewFontLookUp:
        ; MapFont continues here if the family has a FOND: D0 = the FOND. First find a size, and
        ; then the best style of that size.
        MOVE.W    (SP)+,D5                      ; D5 = the size that we want
        MOVEA.L   D0,A2
        MOVE.W    D5,D3
        BSR.S     FindSize                      ; the same size
        BVS.S     FindSize.NewFailed
        BNE.S     FindSize.GoFoundTheSize
        TST.B     FScaleDisable                 ; on: QuickDraw must not scale
        BNE.S     FindSize.FindClosest
        ADD.W     D3,D3                         ; the double size
        BSR.S     FindSize
        BVS.S     FindSize.NewFailed
        BNE.S     FindSize.GoFoundTheSize
        MOVE.W    D5,D3
        LSR.W     #1,D3
        BCS.S     FindSize.FindClosest          ; an odd size has no half
        BSR.S     FindSize                      ; half the size
        BVS.S     FindSize.NewFailed
FindSize.GoFoundTheSize:
        BNE.S     FindSize.FoundTheSize         ; from the half size: is there a font?
        ; Find the nearest size. If QuickDraw must not scale, use the nearest size below, if there
        ; is one.
FindSize.FindClosest:
        MOVEA.L   (A2),A0
        LEA       fmAssoc(A0),A0
        MOVE.W    (A0)+,D4
        MOVEQ     #0,D1                         ; D1 = the nearest size
        MOVE.W    #$7FFF,D2                     ; the nearest difference: larger than each possible one
FindSize.Scan4SizeLoop:
        MOVE.W    D5,D0
        SUB.W     (A0),D0
        BPL.S     FindSize.compare
        TST.B     FScaleDisable
        BEQ.S     FindSize.negate
        TST.W     D1                            ; this one is too large: is there a smaller one?
        BNE.S     FindSize.sizeFound
FindSize.negate:
        NEG.W     D0
FindSize.compare:
        CMP.W     D2,D0
        BGT.S     FindSize.NxtSizeLoop          ; not nearer. For equal differences, the larger size, or the smaller one with FScaleDisable on
        MOVE.W    D0,D2
        MOVE.W    (A0),D1
FindSize.NxtSizeLoop:
        ADDQ.W    #FAssocSiz,A0
        DBF       D4,FindSize.Scan4SizeLoop
FindSize.sizeFound:
        MOVE.W    D1,D3
        BSR.S     FindSize
        BVS.S     FindSize.NewFailed
        BEQ.S     FindSize.NewFailed            ; the font did not load
        ; The size is there, D0 = its first font. Find the first entry of this size again.
FindSize.FoundTheSize:
        MOVE.L    A0,D0
        MOVEA.L   (A2),A0
        LEA       fmAssoc(A0),A0
        MOVE.W    (A0)+,D1
FindSize.FTSLoop:
        CMP.W     (A0),D3
        BEQ.S     FindSize.gotEntry
        ADDQ.W    #FAssocSiz,A0
        DBF       D1,FindSize.FTSLoop
        ; The FOND gives no font, or an alert drew text. Look for a FONT with this family, as for a
        ; family without a FOND. A fault: here is no test that the family is less than 512.
FindSize.NewFailed:
        MOVE.W    D5,-(SP)                      ; the size that we want. From $01896E it can be a sum of styles, but then FontFlag is -1 and the request starts again
        MOVE.W    (A3),D3                       ; the family
        BRA.W     OldFontLookUp
        ; The value of each style when the code compares 2 fonts. The entry with the largest sum is
        ; the best.
FindSize.styleWeights:
        DC.B      4                             ; bold
        DC.B      8                             ; italic
        DC.B      1                             ; underline
        DC.B      3                             ; outline
        DC.B      3                             ; shadow
        DC.B      2                             ; condense
        DC.B      1                             ; extend
        DC.B      0                             ; no style
        ; Find the best style of this size. A font can have some styles in its bits, and QuickDraw
        ; makes the others. But QuickDraw cannot remove a style. Thus a font with a style that is
        ; not in the request gets -1.
FindSize.gotEntry:
        MOVEQ     #0,D2
        ADDQ.W    #2,A0
        MOVEQ     #-2,D4                        ; D4 = the best sum, less than -1: the first entry is always good
        MOVE.B    fmInFace(A3),D2
FindSize.selectStyleLoop:
        MOVE.W    (A0),D6
        CMP.W     D6,D2
        BNE.S     FindSize.noStyleMatch         ; the same styles as in the request
        MOVEA.L   A0,A1
        BRA.S     FindSize.foundMatch0
FindSize.noStyleMatch:
        MOVEQ     #-1,D5
        MOVE.W    D2,D7
        NOT.W     D7
        AND.W     D6,D7
        BNE.S     FindSize.nextStyle            ; it has a style that we do not want, or more depth
        MOVEQ     #0,D5
        MOVEQ     #7,D7
        AND.W     D2,D6                         ; the styles that the font gives
FindSize.styMagLoop:
        ASL.B     #1,D6
        BCC.S     FindSize.nextStyMag
        ADD.B     FindSize.styleWeights(PC,D7.W),D5 ; bit 7 first
FindSize.nextStyMag:
        DBF       D7,FindSize.styMagLoop
FindSize.nextStyle:
        CMP.W     D5,D4
        BGE.S     FindSize.loopBottom
        MOVE.W    D5,D4
        MOVEA.L   A0,A1
FindSize.loopBottom:
        ADDQ.W    #4,A0                         ; the next font of this size
        CMP.W     (A0)+,D3                      ; is there one more font of this size?
        DBNE      D1,FindSize.selectStyleLoop
        ; A1 = the best entry. If it is not the one that FindSize loaded, load it.
FindSize.foundMatch0:
        MOVE.W    (A1)+,D6
        MOVE.W    -fmStyleID+2(A6),D1
        CMP.W     (A1),D1
        MOVEA.L   D0,A0
        BEQ.S     FindSize.foundItAll
        MOVE.L    A0,D4
        MOVE.W    (A1),D0
        BSR.W     LoadNewStrike
        BVS.S     FindSize.NewFailed            ; an alert drew text
        BNE.S     FindSize.foundItAll
        MOVEA.L   D4,A0                         ; it did not load: use the first one
        MOVE.W    -fmStyleID(A6),D6
FindSize.foundItAll:
        NOT.W     D6                            ; the styles that the font does not have
        AND.B     D6,FOutUnused                 ; QuickDraw must not make these styles again
        ; Find the best width table in the FOND. Each table has a style word, and then a 4.12 width
        ; for each character, for a font of 1 point.
        MOVEA.L   (A2),A1
        MOVE.W    ffLast(A1),D1
        BEQ.S     FindSize.noFamWidths          ; a FOND with only a list of fonts
        SUB.W     ffFirst(A1),D1
        ADDQ.W    #4,D1                         ; and: 1, the missing character, the end, the style word
        ADD.W     D1,D1                         ; D1 = size of a table
        MOVE.L    ffWTabOff(A1),D0
        BEQ.S     FindSize.noFamWidths          ; no width tables
        ADDA.L    D0,A1
        MOVE.W    (A1)+,D2                      ; number of tables - 1
        BMI.S     FindSize.noFamWidths
        MOVEQ     #-1,D4
        ; With fractions, the table can have only styles of the request. Without them, only the
        ; styles that are in the bits of the font. D6 has the opposite of these styles.
        TST.B     FractEnable
        BNE.S     FindSize.useBestStyle
        NOT.W     D6                            ; the styles of the font. The high byte is its depth, which is 0 for 1 bit
        MOVE.W    D6,-(SP)
        BRA.S     FindSize.nextFamWTab
FindSize.useBestStyle:
        MOVEQ     #0,D0
        MOVE.B    fmInFace(A3),D0               ; the styles of the request
        MOVE.W    D0,-(SP)
FindSize.nextFamWTab:
        MOVE.W    (SP),D0
        CMP.W     (A1),D0
        BEQ.S     FindSize.figureWidthPos       ; the same styles as at (SP)
        NOT.W     D0
        AND.W     (A1),D0
        BNE.S     FindSize.wrongFamWidths       ; it has a style that we do not want
        MOVEQ     #0,D5
        MOVE.W    (SP),D0                       ; the styles that the table and (SP) have
        AND.W     (A1),D0
        MOVEQ     #7,D7
FindSize.nextBit:
        ASL.B     #1,D0
        BCC.S     FindSize.skipWeight
        ADD.B     FindSize.widthWeights(PC,D7.W),D5
FindSize.skipWeight:
        DBF       D7,FindSize.nextBit
        CMP.W     D5,D4
        BGE.S     FindSize.wrongFamWidths       ; not better
        MOVE.W    D5,D4
        MOVE.L    A1,D6
FindSize.wrongFamWidths:
        ADDA.W    D1,A1                         ; the next table
        DBF       D2,FindSize.nextFamWTab
        ; There is a bug here. The test must be BMI, as in the newer source (FontMgrPatch.a:2321).
        ; D4 is 0 for the table without styles. Thus no request with a style uses that table. If
        ; there is no better one, the widths come from the font. Also, if there is no good table, D4
        ; is -1, and A1 gets an incorrect address. Its low word is a style mask, and its high word
        ; comes from the caller of the Font Manager.
        TST.W     D4
        BEQ.S     FindSize.tossStackSpace
        MOVEA.L   D6,A1
FindSize.figureWidthPos:
        MOVE.W    (A1)+,-fmWidStyle(A6)
        SUBA.L    (A2),A1                       ; A4 = offset in the FOND: the FOND can move
        MOVEA.L   A1,A4
FindSize.tossStackSpace:
        ADDQ.W    #2,SP
FindSize.noFamWidths:
        BRA.W     GotTheFont
        ; The value of each style when the code compares 2 width tables.
FindSize.widthWeights:
        DC.B      1                             ; bold
        DC.B      3                             ; italic
        DC.B      5                             ; underline
        DC.B      4                             ; outline
        DC.B      4                             ; shadow
        DC.B      2                             ; condense
        DC.B      2                             ; extend
        DC.B      0                             ; no style
FPOINTONE:
        DC.L      $00010000                     ; 1.0, Fixed
ScreenStyleTab:
        ; The data of the screen, 28 bytes for FMDotsPerInch and FMStyleTab. Each style has a field
        ; of the output record (from FOutBold), a number to add to it, and the width to add to each
        ; character.
        DC.W      80,80                         ; dots per inch: vertical, horizontal
        DC.B      0,1,1                         ; bold: FOutBold + 1, 1 pixel wider
        DC.B      1,8,0                         ; italic: FOutItalic + 8
        DC.B      0,0,0                         ; underline: see the last row
        DC.B      5,1,1                         ; outline: FOutShadow + 1, 1 pixel wider
        DC.B      5,2,2                         ; shadow: FOutShadow + 2, 2 pixels wider
        DC.B      0,0,-1                        ; condense: 1 pixel narrower
        DC.B      0,0,1                         ; extend: 1 pixel wider
        DC.B      1,1,1                         ; underline: offset, shadow, thickness
        ; A hidden picture: "STOLEN!!" above an apple with a copyright sign in it. Its name in
        ; Apple's source is Theft (FontMgr.a:4641). It has the same compressed format as the icons
        ; that PutIcon draws, 32 by 32 pixels. The first byte of each row below has the 8 flags for
        ; PutIcon.
        ; Its purpose is possibly to show that a ROM is a copy of Apple's. Andy Hertzfeld tells of
        ; such a picture in the ROM of the first Macintosh, compressed with the method of Steve
        ; Capps and hidden between data tables: "Stolen From Apple", August 1983,
        ; https://folklore.org/Stolen_From_Apple.html. His picture has prison bars, so it is
        ; possibly not this one. The 9 ROMs that we have, from the Plus to the Classic II, all have
        ; these 77 bytes. We found no code in them that refers to the picture.
        ; A person can show the picture with a debugger and the trap _PutIcon.
        ;
        ; .###.###.####.#...###.####..#..#
        ; .#....#..#..#.#...#...#..#..#..#
        ; .#....#..#..#.#...#...#..#..#..#
        ; .###..#..#..#.#...###.#..#..#..#
        ; ...#..#..#..#.#...#...#..#..#..#
        ; ...#..#..#..#.#...#...#..#......
        ; .###..#..####.###.###.#..#..#..#
        ; ................................
        ; ................................
        ; ................###.............
        ; ...............####.............
        ; ..............####..............
        ; ..............####..............
        ; ..............###...............
        ; .......#####..#..######.........
        ; ......#######...########........
        ; .....###################........
        ; .....#################..........
        ; ....#################...........
        ; ....########.....####...........
        ; ....#######.#####.###...........
        ; ....######.##...##.##...........
        ; ....######.#.#####.###..........
        ; ....######.#.#####.#####........
        ; ....######.#.#####.#####........
        ; ....######.##...##.#####........
        ; .....######.#####.######........
        ; .....#######.....######.........
        ; ......#################.........
        ; .......###############..........
        ; ........#############...........
        ; .........####...####............
        DC.B      $00,$77,$7A,$3B,$C9,$35,$30,$19,$80 ; rows 0 and 1
        DC.B      $AF,$30,$18                   ; rows 2 and 3
        DC.B      $7A,$60,$18,$09               ; rows 4 and 5
        DC.B      $00,$60,$31,$98,$09,$72,$7B,$BA,$49 ; rows 6 and 7
        DC.B      $BF,$E0                       ; rows 8 and 9
        DC.B      $9D,$01,$02,$20               ; rows 10 and 11
        DC.B      $BF,$40                       ; rows 12 and 13
        DC.B      $88,$01,$F1,$FE,$02,$0A,$81   ; rows 14 and 15
        DC.B      $BC,$04,$07,$03               ; rows 16 and 17
        DC.B      $9A,$08,$04,$0F,$80           ; rows 18 and 19
        DC.B      $99,$1F,$C0,$37,$60           ; rows 20 and 21
        DC.B      $B9,$0F,$04,$03               ; rows 22 and 23
        DC.B      $DF,$0F                       ; rows 24 and 25
        DC.B      $98,$08,$37,$60,$1F,$C1       ; rows 26 and 27
        DC.B      $A8,$04,$0F,$80,$02,$02       ; rows 28 and 29
        DC.B      $9A,$01,$04,$87,$08           ; rows 30 and 31
        DC.B      $18                           ; not used: makes the length even

;---------------------------------------------------------------------------------------------------
; GetFontName                                                                               $018A68
;
; Gives the name of a font family. This is the name of the FOND, or, without a FOND, of the FONT
; with the size 0.
;
; PROCEDURE GetFontName(familyID: INTEGER; VAR theName: Str255)
;
; In:    8(SP).W  the family. 0 is the system font, 1 is the application font
;        4(SP).L  address of the string
; Out:   the name, or an empty string if there is no FOND and no FONT with the size 0
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/FontMgr/FontMgrPatch.a:2369-2403
;---------------------------------------------------------------------------------------------------
GetFontName:
        MOVEA.L   (SP)+,A1
        MOVE.L    (SP)+,D2                      ; D2 = the string
        MOVE.W    (SP)+,D1
        MOVE.W    #$FF00,RomMapInsert           ; MapFalse: look also in the resources in ROM, but do not load
        BSR.S     GetFONDMap
        BNE.S     GetFontName.askForName        ; there is a FOND
        CMPI.W    #512,D1                       ; a FONT has only 9 bits for the family
        BCC.S     GetFontName.returnNilString
        ASL.W     #7,D1                         ; resource ID for size 0
        ; Get the FONT of size 0, which has only a name. GetStrike cannot do this, because its test
        ; of the size removes a FONT without data.
        MOVE.W    #-$100,RomMapInsert           ; MapFalse: look also in the resources in ROM, but do not load
        SUBQ.W    #4,SP
        MOVE.L    #'FONT',-(SP)
        MOVE.W    D1,-(SP)
        _GetResource
        MOVE.L    (SP)+,D0
        MOVEA.L   D0,A0                         ; MOVEA does not change the condition codes
        BEQ.S     GetFontName.returnNilString
GetFontName.askForName:
        MOVE.L    A0,-(SP)                      ; theResource
        CLR.L     -(SP)                         ; the ID is not necessary
        CLR.L     -(SP)                         ; the type is not necessary
        MOVE.L    D2,-(SP)                      ; the name
        MOVE.W    #$FF00,RomMapInsert
        _GetResInfo
        BRA.S     GetFontName.doneGetFName
GetFontName.returnNilString:
        MOVEA.L   D2,A0
        CLR.B     (A0)                          ; length 0
GetFontName.doneGetFName:
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; GetFONDMap                                                                                $018AB0
;
; Gets the FOND of a family, after it changes family 0 or 1 to its correct number.
;
; In:    D1.W  the family
;        RomMapInsert  MapTrue or MapFalse, from the caller
; Out:   A0, D0.L  handle of the FOND, or 0
;        Z     1 = there is no FOND
;        D1.W  the correct family
; Uses:  D0, D1, A0, and what ResErrProc changes
; Apple: Toolbox/FontMgr/FontMgrPatch.a:2413-2421
;---------------------------------------------------------------------------------------------------
GetFONDMap:
        TST.W     D1
        BNE.S     GetFONDMap.notSysFont
        MOVE.W    SysFontFam,D1
        BRA.S     GetFOND
GetFONDMap.notSysFont:
        CMPI.W    #1,D1
        BNE.S     GetFOND
        MOVE.W    ApFontID,D1

;---------------------------------------------------------------------------------------------------
; GetFOND                                                                                   $018AC4
;
; Gets the FOND with the number in D1. MapFont calls this entry, because it has the correct family.
;
; In:    D1.W  the family
;        RomMapInsert  MapTrue or MapFalse, from the caller
; Out:   A0, D0.L  handle of the FOND, or 0
;        Z     1 = there is no FOND
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/FontMgr/FontMgrPatch.a:2422-2429
;---------------------------------------------------------------------------------------------------
GetFOND:
        SUBQ.W    #4,SP
        MOVE.L    #'FOND',-(SP)
        MOVE.W    D1,-(SP)
        _GetResource
        MOVE.L    (SP)+,D0
        MOVEA.L   D0,A0                         ; MOVEA keeps the Z flag
        RTS

;---------------------------------------------------------------------------------------------------
; RealFont                                                                                  $018AD6
;
; Tells if there is a font of the accurate size. If not, the Font Manager uses a different size or a
; different family. For a family without a FOND, the result is 1 only if the FONT is in memory: this
; is the fault of GetFontHandle.
;
; FUNCTION RealFont(famID: INTEGER; size: INTEGER): BOOLEAN
;
; In:    6(SP).W  the family
;        4(SP).W  the size in points, 0 = the default size
; Out:   8(SP).B  1 = there is such a font. If the family has a FOND, only the sizes in it count
; Uses:  D0-D2, A0, A1, and what ResErrProc changes
; Apple: Toolbox/FontMgr/FontMgrPatch.a:2445-2499
;---------------------------------------------------------------------------------------------------
RealFont:
        MOVEA.L   (SP)+,A1
        MOVE.W    (SP)+,D2
        BNE.S     RealFont.notSizeZero
        TST.W     (SP)                          ; the family
        BNE.S     RealFont.notSysFont
        MOVE.W    SysFontSize,D2                ; size 0 of the system font
        BNE.S     RealFont.notSizeZero
RealFont.notSysFont:
        MOVEQ     #0,D2
        MOVE.B    FMDefaultSize,D2
        BNE.S     RealFont.notSizeZero
        MOVEQ     #12,D2
RealFont.notSizeZero:
        MOVE.W    (SP)+,D1
        CLR.W     (SP)                          ; the result: false
        MOVE.W    #$FFFF,RomMapInsert           ; MapTrue
        BSR.S     GetFONDMap
        BEQ.S     RealFont.oldKindOfFont
        ; Look for the size in the list of the FOND. The sizes are in order.
        MOVEA.L   (A0),A0
        LEA       fmAssoc(A0),A0
        MOVE.W    (A0)+,D0
        BMI.S     RealFont.notReal              ; number of entries - 1: the list is empty
RealFont.nrfLoop:
        CMP.W     (A0),D2                       ; the next entry
        BEQ.S     RealFont.itsReal
        BLT.S     RealFont.notReal              ; the next sizes are all larger
        ADDQ.W    #FAssocSiz,A0
        DBF       D0,RealFont.nrfLoop
        BRA.S     RealFont.notReal
        ; No FOND: make the resource ID of a FONT from the family and the low 7 bits
        ; of the size. Thus size 140 gives the answer for size 12.
RealFont.oldKindOfFont:
        CMPI.W    #512,D1
        BCC.S     RealFont.notReal
        ASL.W     #7,D1
        ANDI.W    #127,D2
        OR.W      D2,D1
        BSR.W     GetStrike
        BEQ.S     RealFont.notReal
RealFont.itsReal:
        ADDQ.B    #1,(SP)
RealFont.notReal:
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; TryForName                                                                                $018B2E
;
; Gets the handle of a resource from its name, but does not load the data.
;
; In:    D0.L  the type
;        D1.L  address of the name
; Out:   D0.L  the handle, or 0. The Z flag tells which
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/FontMgr/FontMgr.a:4874-4883
;---------------------------------------------------------------------------------------------------
TryForName:
        SUBQ.W    #4,SP
        MOVE.L    D0,-(SP)
        MOVE.L    D1,-(SP)
        MOVE.W    #$FF00,RomMapInsert           ; MapFalse: look also in the resources in ROM, but do not load
        _GetNamedResource
        MOVE.L    (SP)+,D0
        RTS

;---------------------------------------------------------------------------------------------------
; GetFNum                                                                                   $018B40
;
; Finds the number of a font family from its name. The result is 0 if there is no such family, which
; is also the number of the system font. The routine does not use D2.
; The cause is in FontMgr.a:4893: an initial version of the program MacAuthor uses D2 after the call.
;
; PROCEDURE GetFNum(fontName: Str255; VAR theNum: INTEGER)
;
; In:    8(SP).L  address of the name
;        4(SP).L  address of the result
; Out:   the word at that address is the family
; Uses:  D0, D1, A0, A1, and what ResErrProc changes
; Apple: Toolbox/FontMgr/FontMgr.a:4886-4941
;---------------------------------------------------------------------------------------------------
GetFNum:
        MOVE.L    8(SP),D1
        ; The return address goes to the position of the name, and the next line removes the last
        ; argument. Thus a usual RTS is sufficient at the end.
        MOVE.L    (SP)+,4(SP)
        MOVEA.L   (SP)+,A1                      ; A1 = address of the result
        MOVE.L    #'FOND',D0
        BSR.S     TryForName
        BNE.S     GetFNum.gotFondFID
        MOVE.L    #'FONT',D0
        BSR.S     TryForName
        BNE.S     GetFNum.gotFontFID
        CLR.W     (A1)                          ; no such family
        BRA.S     GetFNum.doneGFID
GetFNum.gotFondFID:
        ST        D1                            ; D1.B tells how to read the resource ID
        BRA.S     GetFNum.gotFID
GetFNum.gotFontFID:
        SF        D1
GetFNum.gotFID:
        MOVE.L    D0,-(SP)
        MOVE.L    A1,-(SP)                      ; the ID goes directly to the result
        CLR.L     -(SP)                         ; the type is not necessary
        CLR.L     -(SP)                         ; the name is not necessary
        MOVE.W    #$FF00,RomMapInsert
        _GetResInfo
        TST.B     D1
        BNE.S     GetFNum.doneGFID              ; FOND: the ID is the family
        MOVE.W    (A1),D0
        LSR.W     #7,D0                         ; FONT: the family is in the high 9 bits
        MOVE.W    D0,(A1)
GetFNum.doneGFID:
        RTS

;---------------------------------------------------------------------------------------------------
; SetFontLock                                                                               $018B84
;
; Keeps the font of the last FMSwapFont in memory, or lets the Memory Manager purge it again. It
; does not lock the block. It sets the purge bit, or clears it and loads a purged font.
;
; PROCEDURE SetFontLock(lockFlag: BOOLEAN)
;
; In:    4(SP).B  not 0: keep the font in memory
; Out:   none
; Uses:  D0, A0, A1, and what ResErrProc changes
; Apple: Toolbox/FontMgr/FontMgrPatch.a:2505-2526
;---------------------------------------------------------------------------------------------------
SetFontLock:
        MOVEA.L   FOutFontHandle,A0
        MOVEA.L   (SP)+,A1
        TST.B     (SP)+
        BEQ.S     SetFontLock.unlockFont
        MOVE.L    A0,-(SP)
        MOVE.W    #$FFFF,RomMapInsert           ; MapTrue
        _LoadResource                           ; it keeps A0
        _HNoPurge
        ; FondState is the state that the FOND gets back when a different family comes. Thus the
        ; FOND also stays in memory, or not, after that.
        BCLR      #purge,FondState
        BRA.S     SetFontLock.doneSFL
SetFontLock.unlockFont:
        _HPurge
        BSET      #purge,FondState
SetFontLock.doneSFL:
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; SetFScaleDisable                                                                          $018BAC
;
; Sets FScaleDisable. If it is on, QuickDraw scales a font only by an easy factor, but the widths
; are those of the size in the request.
;
; PROCEDURE SetFScaleDisable(scaleDisable: BOOLEAN)
;
; In:    4(SP).B  the new value
; Out:   none
; Uses:  A0
; Apple: Toolbox/FontMgr/FontMgrPatch.a:2533-2538
;---------------------------------------------------------------------------------------------------
SetFScaleDisable:
        MOVEA.L   (SP)+,A0
        MOVE.B    (SP)+,FScaleDisable
SetFScaleTail:
        ; The change makes all width tables incorrect. The value -1 tells this to FMSwapFont.
        MOVE.L    MinusOne,LastSPExtra
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SetFractEnable                                                                            $018BBA
;
; Sets FractEnable. If it is on, the widths of the characters can have fractions.
;
; PROCEDURE SetFractEnable(fractEnable: BOOLEAN)
;
; In:    4(SP).B  the new value
; Out:   none
; Uses:  A0
; Apple: Toolbox/FontMgr/FontMgrPatch.a:2545-2548
; Doc:   Inside Macintosh V, The Font Manager
;---------------------------------------------------------------------------------------------------
SetFractEnable:
        MOVEA.L   (SP)+,A0
        MOVE.B    (SP)+,FractEnable
        BRA.S     SetFScaleTail                 ; the width tables are incorrect after this change

;---------------------------------------------------------------------------------------------------
; FontMetrics                                                                               $018BC2
;
; Gives the measures of the font of the current port as Fixed numbers, and the handle of its width
; table. The measures include the scale and the effect of the styles.
;
; PROCEDURE FontMetrics(VAR theMetrics: FMetricRec)
;
; In:    4(SP).L  address of the record
; Out:   the record: ascent, descent, leading, widMax, and the handle wTabHandle
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port and ResErrProc change
; Apple: Toolbox/FontMgr/FontMgrPatch.a:2569-2616
;---------------------------------------------------------------------------------------------------
FontMetrics:
        ; Measure a character. This is only to make QuickDraw call FMSwapFont for the port.
        SUBQ.W    #2,SP
        MOVE.W    #32,-(SP)                     ; a space
        _CharWidth
        ADDQ.W    #2,SP                         ; the width is not necessary
        MOVE.L    A2,-(SP)
        MOVEA.L   8(SP),A2                      ; A2 = the record
        MOVEA.L   FOutFontHandle,A1
        MOVEA.L   (A1),A1
        LEA       fAscent(A1),A0                ; then fDescent and fLeading
        PEA       fWidMax(A1)
        BSR.S     ScaleVFVal
        BSR.S     ScaleVFVal
        BSR.S     ScaleVFVal
        MOVEA.L   (SP)+,A0
        MOVE.L    FScaleHFact,D1
        LEA       FOutNumer+2,A1                ; the horizontal scale
        BSR.S     ScaleFVal
        MOVEA.L   WidthTabHandle,A0
        MOVE.L    A0,(A2)
        ; Add the effect of the styles.
        MOVEA.L   8(SP),A2
        MOVEQ     #0,D0
        MOVE.B    FOutShadow,D0
        BEQ.S     FontMetrics.noShadow
        ADDQ.W    #1,(A2)                       ; an outline is also 1 pixel above the character
        ADD.W     D0,fmrDescent(A2)             ; and 1 or more below it
FontMetrics.noShadow:
        MOVEA.L   (A0),A0
        MOVE.L    widthStyle(A0),D0
        ADD.L     D0,fmrWidMax(A2)
        MOVEA.L   (SP)+,A2
        MOVE.L    (SP)+,(SP)                    ; the return address goes to the position of the argument
        RTS

;---------------------------------------------------------------------------------------------------
; ScaleVFVal                                                                                $018C1A
;
; Multiplies a vertical measure by the vertical scale. The code continues in ScaleFVal.
;
; In:    A0    the measure, a word
;        A2    destination
; Out:   A0    2 more
;        A2    4 more
; Uses:  D0, D1, A0-A2
; Name:  Apple, FontMgrPatch.a:2623
; Apple: Toolbox/FontMgr/FontMgrPatch.a:2623-2652
;---------------------------------------------------------------------------------------------------
ScaleVFVal:
        MOVE.L    FScaleVFact,D1
        LEA       FOutNumer,A1

;---------------------------------------------------------------------------------------------------
; ScaleFVal                                                                                 $018C22
;
; Multiplies a measure by the scale of QuickDraw and by the remaining factor, and writes it as a
; Fixed number.
;
; In:    A0    the measure, a word
;        A1    numerator in the output record. The denominator is 4 bytes after it
;        A2    destination
;        D1.L  FScaleHFact or FScaleVFact
; Out:   A0    2 more
;        A2    4 more
; Uses:  D0, D1, A0, A2
; Apple: Toolbox/FontMgr/FontMgrPatch.a:2626-2652
;---------------------------------------------------------------------------------------------------
ScaleFVal:
        MOVE.W    (A0)+,D0
        MOVE.L    A0,-(SP)
        TST.B     FScaleDisable
        BNE.S     ScaleFVal.haveFactor
        MOVE.L    FPOINTONE(PC),D1              ; QuickDraw does all: use 1
        ; The stack gets the space for 3 results and all arguments first. Then each call leaves its
        ; result as an argument for the next one.
ScaleFVal.haveFactor:
        SUBQ.W    #4,SP
        MOVE.L    D1,-(SP)
        SUBQ.W    #4,SP
        CLR.W     -(SP)                         ; the measure, Fixed
        MOVE.W    D0,-(SP)
        SUBQ.W    #4,SP
        MOVE.W    (A1),-(SP)
        MOVE.W    FOutDenom-FOutNumer(A1),-(SP)
        _FixRatio
        _FixMul
        _FixMul
        MOVE.L    (SP)+,(A2)+
        MOVEA.L   (SP)+,A0
        RTS

;---------------------------------------------------------------------------------------------------
; BuildCharTable                                                                            $018C4E
;
; Adds a height table to a font in memory. The table has a word for each character: the first row
; that is not empty, and the number of rows from there. QuickDraw then draws only these rows, which
; is faster. The font can have more than 1 bit for each pixel.
;
; The Font Manager calls the routine for a font that MapFont finds, for a font with more depth from
; a FOND, and for a purged font that CheckPurged loads again. A purged font that DifFont loads for a
; width table from the cache gets no table. If the block cannot become larger, the font stays
; without a table, and QuickDraw draws all rows. If a program then saves the font, the table goes to
; the disk with it (Technical Note 30).
;
; The routine does not write the last word of the table. Thus this word has no function: it is the
; data that was in the heap before.
;
; In:    A0    the font, in memory
; Out:   the table is at the end of the font, and bit 0 of fFontType is 1
; Uses:  D0-D2, A0, A1
; Name:  Apple, FontMgr.a:5166
; Apple: Toolbox/FontMgr/FontMgr.a:5166-5472
; Doc:   Inside Macintosh: Text, "The Bitmapped Font ('NFNT') Resource"
;---------------------------------------------------------------------------------------------------
BuildCharTable:
        LINK.W    A6,#-bctDepth
fmBuildBody:
        MOVEM.L   D3-D7/A2-A5,-(SP)
        MOVEA.L   A0,A3                         ; A3 = the font
        _GetMaskTable                           ; A5 = the masks
        MOVEA.L   A0,A5
        MOVEA.L   (A3),A1
        MOVE.W    (A1)+,D0                      ; fFontType
        LSR.W     #1,D0                         ; bit 0: it has the table
        BCS.S     BuildCharTable.DoneBCT
        ; Calculate the new size. The block starts with 13 words, the bits, and the location table.
        ; Then it has the offset/width table, the accurate widths if the font has them, and the
        ; height table. Each table has D5 bytes.
        MOVE.W    (A1)+,D0                      ; fFirstChar
        MOVEQ     #0,D5
        MOVE.W    (A1),D5                       ; fLastChar
        SUB.W     D0,D5
        ADDQ.W    #3,D5                         ; also the missing character and the end
        ADD.W     D5,D5
        MOVEA.L   (A3),A1
        MOVE.W    (A1),D0
        ASR.W     #2,D0                         ; bits 2 and 3 of the flags: the depth
        ANDI.W    #3,D0
        MOVE.W    D0,-bctDepth(A6)              ; 0 = 1 bit, 1 = 2 bits, 2 = 4 bits, 3 = 8 bits
        MOVE.W    fNDescent(A1),D0              ; the high word of the offset, if the font is large
        SWAP      D0
        BPL.S     BuildCharTable.notNegative
        MOVEQ     #0,D0                         ; negative: the usual value of this field, the offset is a word
BuildCharTable.notNegative:
        MOVE.W    fOWTLoc(A1),D0                ; the low word, in words, from this field
        ADDQ.L    #8,D0                         ; the 8 words before fOWTLoc
        ADD.L     D0,D0
        MOVE.L    D0,D1
        SUB.L     D5,D1                         ; D1 = offset of the location table
        ADD.L     D5,D0
        MOVE.L    D0,D2                         ; D2 = offset of the height table
        ADD.L     D5,D0                         ; D0 = the new size
        BTST      #fmHasWidths,fFontType+1(A1)
        BEQ.S     BuildCharTable.growTheFont
        ADD.L     D5,D0                         ; a table of accurate widths
        ADD.L     D5,D2
BuildCharTable.growTheFont:
        MOVEA.L   A3,A0
        _SetHandleSize
        BEQ.S     BuildCharTable.MakeCTable
BuildCharTable.DoneBCT:
        MOVEM.L   (SP)+,D3-D7/A2-A5
        UNLK      A6
        RTS
BuildCharTable.MakeCTable:
        MOVEA.L   (A3),A2
        ORI.W     #1,(A2)                       ; the font has a height table
        MOVE.W    fFRectHeight(A2),D3           ; D3 = number of rows
        ADDA.L    D1,A2
        MOVEA.L   (A3),A4
        ADDA.L    D2,A4
        SUBQ.W    #2,D5                         ; the last word of the table gets no value
        ; For each character: D7 = its first column in the bits, D6 = its width. During the work,
        ; the 2 bytes of the table are the first row and the row after the last one.
BuildCharTable.CTabLoop0:
        MOVE.W    #$FF00,(A4)                   ; first row = 255, last row = 0
        MOVE.W    (A2)+,D7
        MOVE.W    (A2),D6
        SUB.W     D7,D6
        BEQ.W     BuildCharTable.EmptyChar      ; no pixels
        ; The location table counts pixels. Change them to bits: 1 pixel can have 1, 2, 4 or 8.
        MOVE.W    -bctDepth(A6),D0
        LSL.W     D0,D7                         ; the first bit of the character
        LSL.W     D0,D6                         ; the number of its bits
        ; A long word of each row can hold 17 to 32 bits, thus a wide character needs more than
        ; one step. First make a mask in D0 for the columns of the character. A1 = the word with the
        ; first column, in row 0.
BuildCharTable.CTab1Loop:
        MOVE.W    D7,D2
        MOVE.W    D7,D0
        LSR.W     #4,D0                         ; column / 16 = word
        ADD.W     D0,D0
        MOVEA.L   (A3),A1
        ADDA.W    #fRowWords+2,A1               ; the bits
        ADDA.W    D0,A1
        ANDI.W    #15,D2
        MOVE.W    D2,D1
        ADD.W     D1,D1
        MOVEQ     #0,D0
        MOVE.W    maskTabLeft(A5,D1.W),D0       ; remove the columns before the character
        SWAP      D0                            ; in the high word
        MOVEQ     #16,D4
        MOVE.W    D4,D1
        SUB.W     D2,D1                         ; number of columns in this word
        ADD.W     D1,D7
        SUB.W     D1,D6                         ; D6 = number of columns after it
        BEQ.S     BuildCharTable.MaskBuilt
        BPL.S     BuildCharTable.moreMask       ; the character also needs the next word
        MOVE.W    D6,D1
        ADD.W     D4,D1
        ADD.W     D1,D1
        MOVE.L    fmRightMasks(A5,D1.W),D2      ; it ends in this word: remove the columns after it
        AND.L     D2,D0
        BRA.S     BuildCharTable.MaskBuilt
BuildCharTable.moreMask:
        MOVE.W    D6,D1
        CMP.W     D4,D1
        BLE.S     BuildCharTable.notTopEnd
        MOVE.W    D4,D1                         ; 16 at most. For 16, the mask comes from the next table: it is $FFFF
BuildCharTable.notTopEnd:
        ADD.W     D1,D1                         ; the part in the low word
        MOVE.W    fmRightMasks(A5,D1.W),D2
        OR.W      D2,D0
        SUB.W     D4,D6
        ADD.W     D4,D7
        ; Find the first row with a pixel, from the top.
BuildCharTable.MaskBuilt:
        MOVE.L    A1,-(SP)
        MOVE.W    D3,D1
        SUBQ.W    #1,D1
        MOVEA.L   (A3),A0
        MOVE.W    fRowWords(A0),D4              ; words in a row for a depth of 1
        MOVE.W    -bctDepth(A6),D2
        LSL.W     D2,D4                         ; words in a row for this depth
        ADD.W     D4,D4
        MOVEA.W   D4,A0                         ; A0 = bytes in a row
        MOVEQ     #0,D4                         ; D4 = the row
BuildCharTable.TopMaskLoop:
        MOVE.L    (A1),D2
        AND.L     D0,D2
        BNE.S     BuildCharTable.MergeInTop
        ADDQ.W    #1,D4
        ADDA.W    A0,A1
        DBF       D1,BuildCharTable.TopMaskLoop
        ; No pixels in these columns. A bug: this writes a height of 0, and D6 = 0 stops the work on
        ; this character. A character can have a space between 2 parts, for example the 2
        ; marks of ". If a step has no pixel, the routine ignores the parts of the
        ; character. QuickDraw ignores a character with the height 0, and does not draw it.
        ADDQ.L    #4,SP                         ; remove the saved A1
        MOVEQ     #0,D6
BuildCharTable.EmptyChar:
        CLR.W     (A4)+                         ; row 0, height 0
        BRA.S     BuildCharTable.NextChar
BuildCharTable.MergeInTop:
        CMP.B     (A4),D4                       ; compare with the steps before
        BCC.S     BuildCharTable.findBottom
        MOVE.B    D4,(A4)                       ; this one is higher
        ; Find the last row with a pixel, from the bottom. A bug: the table has only the low byte of
        ; the row number. The first row is 0. If a character ends at row 255 or lower, its number of
        ; rows can be too small.
BuildCharTable.findBottom:
        MOVEA.L   (SP)+,A1
        MOVE.W    D3,D2
        SUBQ.W    #1,D2
        MOVE.W    A0,D4
        MULU.W    D4,D2                         ; offset of the last row
        ADDA.L    D2,A1
        MOVE.W    D3,D4                         ; D4 = the row after it
        MOVE.W    D3,D1
        SUBQ.W    #1,D1
BuildCharTable.BotMaskLoop:
        MOVE.L    (A1),D2
        AND.L     D0,D2
        BNE.S     BuildCharTable.MergeInBot
        SUBQ.W    #1,D4
        SUBA.W    A0,A1
        DBF       D1,BuildCharTable.BotMaskLoop
        BRA.S     BuildCharTable.EmptyChar      ; not possible: there is a pixel
BuildCharTable.MergeInBot:
        ADDQ.L    #1,A4
        CMP.B     (A4)+,D4
        BCS.S     BuildCharTable.NextChar       ; the other steps came lower
        MOVE.B    D4,-1(A4)
BuildCharTable.NextChar:
        SUBQ.L    #2,A4                         ; back to the word of this character
        TST.W     D6                            ; more columns
        BGT.W     BuildCharTable.CTab1Loop
        ; The character is complete. Change the row after the last one to the number of rows.
        MOVE.B    (A4)+,D0
        SUB.B     D0,(A4)+                      ; minus the first row
        SUBQ.W    #2,D5                         ; 2 bytes for each character
        BGT.W     BuildCharTable.CTabLoop0
        BRA.W     BuildCharTable.DoneBCT
FMGREND:
