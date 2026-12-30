; TEXTEDIT.s
; TextEdit (Toolbox/TextEdit/TextEdit.a, StyledTextEdit.a)
; $015518-$0175A8
;
; TextEdit shows text that the user can change. It divides the text into lines, draws them, and
; follows the mouse and the keys. The Dialog Manager calls it for the text in dialogs. TextBox,
; which only draws a text, is here too. The menu definition (_MDEF_0_.s) also uses TextBox.
;
; THE RECORD. A program has a handle to a TextEdit record. These fields are important here:
;
;     $0     teDestRect, the rectangle that sets the position and the width of the lines
;     $8     teViewRect, the part of the port in which the text shows
;     $10    teSelRect, a work area: the rectangle of the line, the caret or the highlight
;     $18    teLineHite and teAscent, for all lines. Negative: each line has its own values
;     $20    teSelStart and teSelEnd, the selection. They are equal if there is only a caret
;     $3C    teLength, the size of the text in bytes, a word
;     $3E    teTextH, the handle of the text
;     $4A    teFont and teFace, or the handle teStylesH in a record with styles
;     $50    teSize. Negative: a record with styles
;     $5E    teNLines, the number of lines
;     $60    teLines, a table of words: the text offset at which each line starts
;
; If there is text, teLines has one more entry after the last line, the text length. Thus an entry
; and the next one are the limits of a line. The table is the end of the record, and the record
; becomes larger for more lines. If the text ends with a return, teNLines does not count the empty
; line after it. No routine examines if the length of a new text is too large for a word.
;
; STYLES. TENew makes a record with one font for all the text. TEStylNew makes a record with styles.
; Many routines test teSize, because the work is different. The block of teStylesH has:
;
;     0      nRuns, the number of StyleRuns
;     2      nStyles, the number of entries in the style table
;     4      styleTab, the handle of the style table
;     8      lhTab, the handle of the line heights: 4 bytes for each line, height and ascent
;     $14    runs, the StyleRuns: the text offset at which a style starts, and the style number
;
; One more StyleRun after the last one marks the end. An entry of the style table is an STElement of
; 18 bytes: stCount, height, ascent, font, face, size and color. More than one StyleRun can use the
; same STElement. stCount is the number of its users, and 0 makes it free. GetCurStyle finds the
; StyleRun of a character. SetStyle puts its font, face, size and color into the port, before the
; routine measures or draws the text. The color is an RGB color.
;
; A typed character gets the style of the first selected character. If there is only a caret, it
; gets the style of the character before the caret. At offset 0, it gets the first style.
; TESetStyle changes nothing if there is only a caret. Inside Macintosh V has a null style, which
; keeps a style for the next character. This ROM does not have it.
;
; HOW A CALL WORKS. TEInit, TENew, TEStylNew, TEDispose and TextBox start without the common entry.
; The other traps, but not TEDispatch, start with StdEntry_TEXTEDIT. It locks the record and the
; text, makes the port of the record the current port, and cuts its clip region to teViewRect. It
; also reads the size of the text again, because the program can change the text. Then these
; registers are ready:
;
;     A2     the address of the arguments before the handle
;     A3     the address of the record
;     A4     the handle of the record
;     A6     the stack frame
;
; The call ends at StdExit_TEXTEDIT, which puts back the locks, the clip region and the current
; port. The port of the record also gets its text color again. For a record with styles, it gets its
; font, face and size too. A TENew record leaves its own font, face and size in the port. The text mode of
; the record also stays there.
;
; The trap TEDispatch has 10 more calls, most of them for styles. The selector is the index in the
; table TEXTEDIT. StdEntry2 finds the routine there and does not examine the selector. The call
; ends at StdExit2. The names of these routines start with iTE, iGet or iSet.
;
; MyNewHandle and MySetHandleSize unlock the text, because the Memory Manager can then move it. If
; there is no memory, they stop the system with an error. No routine here examines the result of
; _Munger, which changes the text.
;
; VECTORS. Other software can replace these routines through low memory:
;
;     TEDoText         XDoText         find, highlight, draw, or calculate the caret
;     TERecal          XReCalLines     calculate teLines after a change
;     TEWdBreak        DefWordBrk      tell if a character is a break between words
;     TEFindWord       XFindWord       find the 2 ends of a word
;     TEFindLine       XFindLine       find the end of a line
;     TETrimMeasure    XTrimMeasure    measure a line without the spaces at its end
;     JPixel2Char      VPIXEL2CHAR     find the character at a distance
;     JChar2Pixel      VCHAR2PIXEL     measure a text
;
; TEInit writes the first 3. TENew and TEStylNew copy TEWdBreak into teWordBreak of the record. The
; last 5 are entries of the OS trap table, and InitDispatcher fills them. A record also has hooks:
; teClikProc for the loop of TEClick, teHiHook for the highlight, and teCarHook for the caret. TENew
; and TEStylNew put DefClikProc into teClikProc. If TEAutoView set the flag for this, it can scroll
; the text while the mouse is not in the view.
;
; HOW THE TEXT CHANGES. The paste routines call PasteGuts, and TEKey calls it for a typed
; character. For a Backspace, TEKey calls _TEDelete. TEDelete, TEInsert and TEStylInsert do almost
; the same work:
;
;     1. HideCaret removes the caret. Then the StyleRuns and the text change.
;     2. RecalDraw calls XReCalLines with D7 = the last length - the new length. The work starts at
;        the line of the word at the selection, or one line before it. XFindLine finds new line
;        starts until one agrees with an initial start. The starts after it only move by D7.
;     3. If the record has styles, SetLineHite calculates the height of each line.
;     4. RecalDraw erases the area below a text that has less height. XDoText draws the range that
;        XReCalLines gives.
;     5. ShowCaret shows the caret. SelView scrolls to it, if TEAutoView set the flag for this.
;        TEInsert and TEStylInsert do not scroll.
;
; In step 2, DeleteRecal writes the new starts directly into teLines if the text becomes shorter.
; For all other changes, InsertRecal collects them in a block, and _Munger puts them into teLines.
; TESetStyle and TEReplaceStyle also do steps 2 to 5, if the argument redraw is not 0.
;
; THE SCREEN. XDoText has 4 tasks. The code in D7 selects one:
;
;     0      find the text offset at a point (DoSearch)
;     1      show or remove the highlight
;     -1     draw a range of the text (DoDraw)
;     -2     calculate the rectangle of the caret
;
; The highlight and the caret use _InverRect: one call shows them, and the next call removes them.
; For the highlight, InvertHook first clears bit 7 of HiliteMode. Then _InverRect uses the highlight
; color for this one call. The caret does not use this color: it inverts all pixels. If the program
; has a hook, the hook replaces all of this.
;
; teCarOn tells that the caret is on the screen. teCarAct lets TEIdle flash it. The end of a line
; and the start of the next line are the same text offset. For a caret there, teLftCaret selects the
; line.
;
; If TESysJust is not 0, the text goes from right to left. Then the last StyleRun of a line is at
; the left side of the screen. If teJust is 0, TESysJust also gives the alignment. The start-up code
; sets TESysJust to 0.
;
; THE SCRAP. TECopy writes the selected text to the TextEdit scrap (TEScrpHandle). For a record with
; styles, it also clears the desk scrap and writes 'TEXT' there, and 'styl' if there is a selection.
; TEPaste uses the text of the desk scrap for such a record, and TEStylPaste uses its styles too.
; For a TENew record, the two use the TextEdit scrap. CopyGuts makes the 'styl' data.
;
; FAULTS. TextBox, TESetText, CalText, TEStylNew, VPIXEL2CHAR, XDoText, GetLineHites, RangeRect,
; PtToLine, StdEntry2, TECopy, CallBreak, XFindLine and XReCalLines have faults. DeleteRecal,
; InsertRecal, SetLineHite, DoPaste, PasteGuts, PasteStyle, PstStylGuts, DupStyle, InsGuts, TEKey,
; Refresh, Scroll, TEPinScroll, DefClikProc and GetCurStyle have faults too. SetGuts_TEXTEDIT,
; StyleGuts, iTEGetPoint, iTEStylInsert and iTEGetHeight have faults too.

TEXTEDIT:
        ; This table is for TEDispatch. Each word is the offset of a routine from the start of the
        ; table. The selector of the call is the index (names: ToolEqu.a:947-961).
        DC.W      iTEStylPaste-TEXTEDIT         ; 0: TEStylPaste
        DC.W      iTESetStyle-TEXTEDIT          ; 1: TESetStyle
        DC.W      iTEReplaceStyle-TEXTEDIT      ; 2: TEReplaceStyle
        DC.W      iTEGetStyle-TEXTEDIT          ; 3: TEGetStyle
        DC.W      iGetStylHandle-TEXTEDIT       ; 4: GetStylHandle
        DC.W      iSetStylHandle-TEXTEDIT       ; 5: SetStylHandle
        DC.W      iGetStylScrap-TEXTEDIT        ; 6: GetStylScrap
        DC.W      iTEStylInsert-TEXTEDIT        ; 7: TEStylInsert
        DC.W      iTEGetPoint-TEXTEDIT          ; 8: TEGetPoint
        DC.W      iTEGetHeight-TEXTEDIT         ; 9: TEGetHeight

;---------------------------------------------------------------------------------------------------
; TEGetText                                                                                 $01552C
;
; Gives the handle of the text of a TextEdit record. The text is not a copy.
;
; FUNCTION TEGetText(hTE: TEHandle): CharsHandle
;
; In:    4(SP).L  the TextEdit record
; Out:   8(SP).L  handle of the text
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:569-574
;---------------------------------------------------------------------------------------------------
TEGetText:
        BSR.W     StdEntry_TEXTEDIT             ; A3 = the record, A2 = the other arguments
        MOVE.L    teTextH(A3),(A2)              ; here A2 is the position of the result
        BRA.W     epilog4

;---------------------------------------------------------------------------------------------------
; TEInit                                                                                    $015538
;
; Prepares TextEdit. It makes an empty scrap and sets 3 of the 8 procedures that other software can
; replace. InitDispatcher sets the others.
;
; PROCEDURE TEInit
;
; In:    none
; Out:   TEScrpLength, TEScrpHandle  the empty scrap
;        TEDoText  the procedure that measures, draws and highlights a line
;        TERecal   the procedure that calculates teLines
;        TEWdBreak  the procedure that tells if a character is a break between words
; Uses:  D0, A0
; Apple: Toolbox/TextEdit/StyledTextEdit.a:581-609
;---------------------------------------------------------------------------------------------------
TEInit:
        MOVEQ     #0,D0
        MOVE.W    D0,TEScrpLength
        _NewHandle                              ; 0 bytes
        MOVE.L    A0,TEScrpHandle
        LEA       XDoText(PC),A0
        MOVE.L    A0,TEDoText
        LEA       XReCalLines(PC),A0
        MOVE.L    A0,TERecal
        LEA       DefWordBrk(PC),A0
        MOVE.L    A0,TEWdBreak
        RTS

;---------------------------------------------------------------------------------------------------
; TEDispose                                                                                 $01555E
;
; Removes a TextEdit record and its text from memory. A TEStylNew record has 3 more blocks.
;
; PROCEDURE TEDispose(hTE: TEHandle)
;
; In:    4(SP).L  the TextEdit record
; Out:   none
; Uses:  D0, A0
; Apple: Toolbox/TextEdit/StyledTextEdit.a:619-652
;---------------------------------------------------------------------------------------------------
TEDispose:
        LINK.W    A6,#0                         ; no standard entry: there is no port to select
        MOVEM.L   D2-D7/A2-A4,-(SP)
        MOVEA.L   tdpRecord(A6),A4
        MOVEA.L   (A4),A3
        MOVEA.L   teTextH(A3),A0
        _DisposHandle
        TST.W     teSize(A3)                    ; negative: a TEStylNew record
        BPL.S     TEDispose.noStyles
        MOVEA.L   teStylesH(A3),A2
        MOVEA.L   (A2),A2
        MOVEA.L   styleTab(A2),A0
        _DisposHandle
        MOVEA.L   lhTab(A2),A0                  ; the LHElement table
        _DisposHandle
        MOVEA.L   teStylesH(A3),A0              ; the TEStyleRec
        _DisposHandle
TEDispose.noStyles:
        MOVEA.L   A4,A0
        _DisposHandle
        MOVEQ     #4,D0                         ; bytes of arguments
        BRA.W     Std2Exit

;---------------------------------------------------------------------------------------------------
; TextBox                                                                                   $01559A
;
; Draws text in a rectangle, on one or more lines. Usually one line is sufficient. Then the routine
; calls QuickDraw directly and makes no TextEdit record. If the text has a Return character or is
; too wide, it makes a temporary record and lets TextEdit draw.
;
; There is a fault for text from right to left, with the alignment 0 and a negative TESysJust. One
; line goes to the left side, because this routine does not read TESysJust. More lines go to the
; right side, because TextEdit reads it.
;
; There is also a fault for a long text without a Return character. _TextWidth gives a word. From
; 32768 to 65535 pixels the word is negative, and the routine draws all the text on one line.
;
; PROCEDURE TextBox(text: Ptr; length: LONGINT; box: Rect; just: INTEGER)
;
; In:    14(SP).L  address of the text
;        10(SP).L  number of bytes
;        6(SP).L  address of the rectangle
;        4(SP).W  0 = left, 1 = center, -1 = right
; Out:   none
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change, but not D2-D7 and A2-A4
; Apple: Toolbox/TextEdit/TextEdit.a:1584-1780
;---------------------------------------------------------------------------------------------------
TextBox:
        LINK.W    A6,#0
        MOVEM.L   D2-D7/A2-A4,-(SP)
        MOVEA.L   TBText(A6),A0
        MOVE.L    TBLength(A6),D0
        BLT.W     TextBox.tbExit                ; negative length: no work
        BEQ.S     TextBox.NoZeroScan            ; no text: only erase the box
        ; Look for a Return character.
TextBox.findCR:
        CMPI.B    #$D,(A0)+
        BEQ.S     TextBox.UseRealOne            ; use TextEdit
        SUBQ.L    #1,D0
        BNE.S     TextBox.findCR
TextBox.NoZeroScan:
        SUBQ.W    #2,SP                         ; D3 = width of the text
        MOVE.L    TBText(A6),-(SP)
        CLR.W     -(SP)
        MOVE.W    TBLength+2(A6),-(SP)
        _TextWidth
        MOVE.W    (SP)+,D3
        MOVEA.L   TBBox(A6),A0
        MOVE.W    right(A0),D0
        SUB.W     left(A0),D0
        SUBQ.W    #2,D0                         ; 1 pixel free on each side
        CMP.W     D3,D0
        BLE.S     TextBox.UseRealOne            ; as wide as this space, or wider: use TextEdit
        MOVE.L    A0,-(SP)
        _EraseRect
        ; Put the pen at the start of the text: 1 pixel from the left, and the ascent below the top.
        SUBQ.W    #8,SP                         ; space for a FontInfo record
        MOVE.L    SP,-(SP)
        _GetFontInfo
        MOVE.W    (SP)+,D0                      ; the ascent
        ADDQ.W    #6,SP
        MOVEA.L   TBBox(A6),A0
        MOVE.L    (A0),-(SP)                    ; the top left point: v is first, then h
        ADD.W     D0,(SP)                       ; v + ascent
        ADDQ.W    #1,2(SP)                      ; h + 1
        _MoveTo
        TST.W     TBJust(A6)
        BEQ.S     TextBox.draw                  ; left: the pen is correct
        MOVEA.L   TBBox(A6),A0
        MOVE.W    right(A0),D0
        SUB.W     left(A0),D0
        SUB.W     D3,D0
        SUBQ.W    #1,D0                         ; D0 = free space on the right
        TST.W     TBJust(A6)
        BMI.S     TextBox.movePen               ; all negative values: right
        ASR.W     #1,D0                         ; center: divide it by 2
TextBox.movePen:
        MOVE.W    D0,-(SP)
        CLR.W     -(SP)
        _Move
TextBox.draw:
        MOVE.L    TBText(A6),-(SP)
        CLR.W     -(SP)
        MOVE.W    TBLength+2(A6),-(SP)
        _DrawText
TextBox.tbExit:
        BRA.S     TextBox.Go14Exit
        ; The long procedure, with a temporary TextEdit record.
TextBox.UseRealOne:
        SUBQ.W    #4,SP                         ; space for the handle
        MOVE.L    TBBox(A6),-(SP)               ; the box 3 times: the 2 rectangles for _TENew, then 1 for _EraseRect
        MOVE.L    (SP),-(SP)
        MOVE.L    (SP),-(SP)
        _EraseRect
        _TENew
        MOVEA.L   (SP)+,A4                      ; A4 = the record
        MOVEA.L   (A4),A0
        MOVE.W    TBJust(A6),teJust(A0)
        MOVE.L    TBLength(A6),D0
        BEQ.S     TextBox.noTextBox             ; no text
        MOVE.L    TBText(A6),-(SP)
        MOVE.L    D0,-(SP)
        MOVE.L    A4,-(SP)
        _TESetText
        MOVE.L    TBBox(A6),-(SP)
        MOVE.L    A4,-(SP)
        _TEUpdate
TextBox.noTextBox:
        MOVE.L    A4,-(SP)
        _TEDispose
TextBox.Go14Exit:
        MOVEQ     #$E,D0                        ; bytes of arguments
        BRA.W     Std2Exit

;---------------------------------------------------------------------------------------------------
; TESetText                                                                                 $015664
;
; Puts a copy of new text into a TextEdit record. It calculates the lines, but does not draw. The
; caret goes to the end of the text. In a TEStylNew record, all the text gets the style of the port.
;
; The record has only a word for the length. The routine saves the low word and does not examine the
; high word.
;
; PROCEDURE TESetText(text: Ptr; length: LONGINT; hTE: TEHandle)
;
; In:    12(SP).L  address of the text
;        8(SP).L  number of bytes
;        4(SP).L  the TextEdit record
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:822-847
;---------------------------------------------------------------------------------------------------
TESetText:
        BSR.W     StdEntry_TEXTEDIT             ; A3 = the record, A2 = the other arguments
        MOVE.L    (A2)+,D0
        MOVE.W    D0,teSelStart(A3)             ; the caret at the end
        MOVE.W    D0,teSelEnd(A3)
        MOVE.W    D0,teLength(A3)
        MOVEA.L   teTextH(A3),A0
        MOVE.L    D0,-(SP)
        _HUnlock                                ; its size must change
        MOVE.L    (SP)+,D0
        MOVEA.L   (A2)+,A0                      ; address of the text
        MOVEA.L   teTextH(A3),A1
        _PtrToXHand                             ; no test for an error. The block then keeps its last text, but teLength is for the new one
        MOVEA.L   teTextH(A3),A0
        _HLock
        BSR.W     SetOneStyle
        BSR.W     CalText
go12:
        BRA.W     epilog12                      ; 12 bytes of arguments

;---------------------------------------------------------------------------------------------------
; SetOneStyle                                                                               $01569A
;
; Gives all the text of a TEStylNew record one style, the style of the port. The TEStyleRec
; and the STElement table get their smallest size. The LHElement table stays.
;
; In:    A3.L  the TextEdit record
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/TextEdit/StyledTextEdit.a:861-882
;---------------------------------------------------------------------------------------------------
SetOneStyle:
        TST.W     teSize(A3)                    ; not negative: a TENew record
        BPL.S     SetOneStyle.done
        MOVEA.L   teStylesH(A3),A0
        MOVEQ     #teStylSize,D0                ; space for 1 entry in runs and the end mark
        BSR.W     MySetHandleSize
        MOVEA.L   (A0),A0
        MOVEA.L   styleTab(A0),A0
        MOVEQ     #stRecSize,D0                 ; space for 1 entry
        BSR.W     MySetHandleSize
        MOVEA.L   teStylesH(A3),A0
        MOVEA.L   (A0),A0
        MOVE.W    teLength(A3),D0
        BSR.W     GetDefStyle
SetOneStyle.done:
        RTS

;---------------------------------------------------------------------------------------------------
; MySetHandleSize                                                                           $0156C6
;
; Changes the size of a block for TextEdit. The text is not locked during the call, thus the Memory
; Manager can move it to make space. If there is no memory, the system stops with an error. The
; callers do not look for an error.
;
; In:    D0.L  the new size
;        A0.L  the handle
;        A3.L  the TextEdit record
; Out:   A0.L  the handle
; Uses:  D0
; Name:  Apple, StyledTextEdit.a:905
; Apple: Toolbox/TextEdit/StyledTextEdit.a:905-924
;---------------------------------------------------------------------------------------------------
MySetHandleSize:
        MOVEM.L   D0/A0,-(SP)
        MOVEA.L   teTextH(A3),A0
        _HUnlock
        MOVEM.L   (SP)+,D0/A0
        _SetHandleSize
        BNE.S     badExit                       ; an error, for example no memory
        MOVEM.L   D0/A0,-(SP)
        MOVEA.L   teTextH(A3),A0
        _HLock
        MOVEM.L   (SP)+,D0/A0
        RTS
badExit:
        MOVE.W    #dsMemFullErr,D0
teBadExit:
        ; MySetHandleSize, MyNewHandle, TENew and TEStylNew come here if there is no memory.
        ; VPIXEL2CHAR has a different _SysError. D0 is dsMemFullErr, not the code from the Memory
        ; Manager. There is no return after it.
        _SysError

;---------------------------------------------------------------------------------------------------
; GetDefStyle                                                                               $0156EE
;
; Fills the blocks of a TEStylNew record for text with only one style. This is the font, face, size
; and color of the port of the record.
;
; In:    D0.W  text offset for the end mark in runs
;        A0.L  address of the TEStyleRec
;        A3.L  the TextEdit record. Its port must be the current port, because the font height and
;              the color come from the current port
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/TextEdit/StyledTextEdit.a:943-989
;---------------------------------------------------------------------------------------------------
GetDefStyle:
        MOVE.W    #1,(A0)                       ; nRuns
        MOVE.W    #1,nStyles(A0)
        LEA       runs(A0),A1
        CLR.L     (A1)+                         ; entry 0: text offset 0, style number 0
        MOVE.W    D0,(A1)+                      ; the end mark: its text offset
        MOVE.W    #-1,(A1)                      ; and its style number
        MOVEA.L   styleTab(A0),A0
        MOVEA.L   (A0),A0
        MOVE.W    #1,(A0)                       ; stCount
        BSR.W     TEGetFontSize                 ; it loads the font if necessary, thus the memory can move
        MOVEA.L   teStylesH(A3),A0              ; read the address of the STElement table again
        MOVEA.L   (A0),A0
        MOVEA.L   styleTab(A0),A0
        MOVEA.L   (A0),A0
        MOVE.W    D0,stAscent(A0)
        MOVE.W    D1,stHeight(A0)
        MOVEA.L   teGrafPort(A3),A1
        MOVE.W    txFont(A1),stFont(A0)
        MOVE.W    txFace(A1),stFace(A0)
        MOVE.W    txSize(A1),stSize(A0)
        PEA       stColor(A0)                   ; the text color of the port
        _GetForeColor
        RTS

;---------------------------------------------------------------------------------------------------
; TEGetFontSize                                                                             $015744
;
; Gets the height of the font of the port.
;
; In:    the current port
; Out:   D0.W  ascent
;        D1.W  height of a line
; Uses:  D0-D2, A1, and what the grafProcs of the port change, but not A0
; Name:  Apple, StyledTextEdit.a:1005 (GetSize)
; Apple: Toolbox/TextEdit/StyledTextEdit.a:1005-1020
;---------------------------------------------------------------------------------------------------
TEGetFontSize:
        MOVE.L    A0,-(SP)
        SUBQ.W    #8,SP                         ; space for a FontInfo record
        MOVE.L    SP,-(SP)
        _GetFontInfo
        MOVE.W    (SP)+,D0
        MOVE.W    D0,D1
        ADD.W     (SP)+,D1                      ; + descent
        ADDQ.W    #2,SP                         ; the maximum width is not necessary
        ADD.W     (SP)+,D1                      ; + leading
        MOVEA.L   (SP)+,A0
        RTS

;---------------------------------------------------------------------------------------------------
; CalText                                                                                   $01575A
;
; Calculates the full teLines table of a record again.
;
; The procedure in TERecal starts at the selection, and stops when the new entries agree with the
; initial ones. Thus this routine puts teSelStart at 0, clears the first 2 entries, and gives a
; very large change of length. Then no entry can agree.
;
; There is a fault for a text of 32767 characters that ends with a carriage return, if teSelEnd is 0.
; The change of length must be -32767, but it is -32766. InsertRecal then finds an entry of the
; initial table, and the entry after the last line is not the text length.
;
; In:    A3.L  the TextEdit record
; Out:   none
; Uses:  D0-D2, D4, D7, A0, A1, A3, and what teWordBreak and the grafProcs of the port change, but
;        not D3, D5, D6 and A2
; Name:  Apple, StyledTextEdit.a:1032
; Apple: Toolbox/TextEdit/StyledTextEdit.a:1032-1047
;---------------------------------------------------------------------------------------------------
CalText:
        MOVE.L    teSelStart(A3),-(SP)          ; the selection, 2 words
        CLR.W     teSelStart(A3)
        MOVE.W    #-$7FFE,D7                    ; change of length: a large negative number
        CLR.L     teLines(A3)
        BSR.W     ReCalLines                    ; calls the procedure in TERecal
        MOVE.L    (SP)+,teSelStart(A3)
        RTS

;---------------------------------------------------------------------------------------------------
; TECalText                                                                                 $015774
;
; Calculates the teLines table of a record again. An application calls it after it changes the text
; or the rectangle without TextEdit.
;
; After it are the exits of the TextEdit calls, but not of TEInit. D0 is the number of argument
; bytes.
;
; PROCEDURE TECalText(hTE: TEHandle)
;
; In:    4(SP).L  the TextEdit record
;        D0.W  the number of argument bytes, for StdExit_TEXTEDIT and StdExit2
;        A6    the frame of StdEntry2, for StdExit2
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:1049-1063
;---------------------------------------------------------------------------------------------------
TECalText:
        BSR.W     StdEntry_TEXTEDIT
        BSR.S     CalText
epilog4:
        MOVEQ     #4,D0
StdExit_TEXTEDIT:
        MOVEA.L   inHandle(A6),A4               ; the TextEdit record
        BRA.S     RealExit
StdExit2:
        MOVEA.L   inHandle+2(A6),A4             ; the TextEdit record
RealExit:
        MOVEA.L   (A4),A3                       ; read the address again: the record can be at a new position
        MOVE.W    D0,D4                         ; D4 = number of argument bytes
        MOVEA.L   teTextH(A3),A0
        MOVE.B    saveTH(A6),D0                 ; state flags of the text
        _HSetState
        MOVE.L    saveClip(A6),-(SP)            ; the clip region from the entry, for the 2 calls
        MOVE.L    (SP),-(SP)
        _SetClip
        _DisposRgn                              ; its copy has no more use
        MOVEA.L   A4,A0
        MOVE.B    saveHandle(A6),D0             ; state flags of the record
        _HSetState
        PEA       saveColor(A6)                 ; the text color of the port from the entry
        _RGBForeColor
        MOVEA.L   (A4),A3
        MOVEA.L   teGrafPort(A3),A0
        MOVE.W    saveSize(A6),txSize(A0)       ; and its font, face and size
        MOVE.W    saveFace(A6),txFace(A0)
        MOVE.W    saveFont(A6),txFont(A0)
        MOVE.L    savePort(A6),-(SP)            ; the port of the application
        _SetPort
        MOVE.W    D4,D0
Std2Exit:
        MOVEM.L   (SP)+,D2-D7/A2-A4             ; TENew, TEStylNew, TEDispose and TextBox come here
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    D0,SP                         ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; TESetSelect                                                                               $0157D8
;
; Selects a part of the text. In an active record, it highlights the selection or shows the caret.
; The routine also scrolls to the selection if bit 6 of TEFlags is set.
;
; PROCEDURE TESetSelect(selStart, selEnd: LONGINT; hTE: TEHandle)
;
; In:    12(SP).L  start of the selection
;        8(SP).L  end of the selection
;        4(SP).L  the TextEdit record
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:1130-1147
;---------------------------------------------------------------------------------------------------
TESetSelect:
        BSR.W     StdEntry_TEXTEDIT
        BSR.W     HideCaret                     ; removes the caret
        BSR.W     HiLite                        ; removes the highlight of the initial selection
        MOVE.W    tssSelEnd+2(A6),teSelEnd(A3)  ; only the low words
        MOVE.W    tssSelStart+2(A6),teSelStart(A3)
        BSR.W     CleanUpSel                    ; keeps the values in the text and in the correct order
        BSR.W     ShowCaret                     ; shows the caret if the selection is empty
        BSR.W     HiLite                        ; highlights the new selection
        BSR.W     SelView                       ; scrolls to the selection, if TEAutoView permits it
        BRA.W     go12

;---------------------------------------------------------------------------------------------------
; TENew                                                                                     $015804
;
; Makes a TextEdit record for the current port, with one style for all text. It has the font, face,
; mode and size of the port, and no text.
;
; FUNCTION TENew(destRect, viewRect: Rect): TEHandle
;
; In:    8(SP).L  address of the destination rectangle for the text
;        4(SP).L  address of the view rectangle, the part that shows
; Out:   12(SP).L  the TextEdit record
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:1154-1210
;---------------------------------------------------------------------------------------------------
TENew:
        LINK.W    A6,#0
        MOVEM.L   D2-D7/A2-A4,-(SP)
        CLR.L     tnwResult(A6)                 ; result: 0
        MOVEQ     #teRecSize,D0
        _NewHandleClear
        BNE.W     badExit                       ; no memory: the system stops
        MOVEA.L   A0,A4
        _HLock
        MOVEA.L   (A4),A3
        MOVEQ     #0,D0                         ; the text: 0 bytes
        _NewHandle
        BNE.W     badExit
        MOVE.L    A0,teTextH(A3)
        LEA       (A3),A0                       ; teDestRect and then teViewRect
        MOVEA.L   tnwDestRect(A6),A2
        MOVE.L    (A2)+,(A0)+
        MOVE.L    (A2)+,(A0)+
        MOVEA.L   tnwViewRect(A6),A2
        MOVE.L    (A2)+,(A0)+
        MOVE.L    (A2)+,(A0)+
        BSR.W     TEGetFontSize
        MOVE.W    D0,teAscent(A3)
        MOVE.W    D1,teLineHite(A3)
        MOVEA.L   (A5),A2                       ; the current port
        MOVEA.L   (A2),A2
        MOVE.L    A2,teGrafPort(A3)
        MOVE.L    txFont(A2),teFont(A3)         ; font and face
        MOVE.L    txMode(A2),teMode(A3)         ; mode and size
        MOVE.L    TEWdBreak,teWordBreak(A3)
        LEA       DefClikProc(PC),A0
        MOVE.L    A0,teClikProc(A3)             ; the usual click procedure: it can scroll
        MOVEA.L   A4,A0
        _HUnlock
        MOVE.L    A4,tnwResult(A6)
        MOVEQ     #8,D0
        BRA.W     Std2Exit

;---------------------------------------------------------------------------------------------------
; TEStylNew                                                                                 $015878
;
; Makes a TextEdit record for text with more than one style. Its teSize is -1: this is the mark of
; such a record. The font fields hold the handle of a TEStyleRec. The teLineHite and teAscent fields
; are -1, because they are different for each line.
;
; The TEStyleRec has the list runs: where each style starts in the text. It has handles to the
; STElement table, 1 entry for each different style, and to the LHElement table, 1 entry for each
; line and 1 more after the last line.
;
; There is a fault here. The LHElement table has 0 bytes until SetLineHite makes its entries.
; GetHite then reads the word after its data. Thus the height of the caret in a new, empty record
; comes from a word that the heap had before. If the word is 0, the caret has no height.
;
; FUNCTION TEStylNew(destRect, viewRect: Rect): TEHandle
;
; In:    8(SP).L  address of the destination rectangle
;        4(SP).L  address of the view rectangle
; Out:   12(SP).L  the TextEdit record
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:1284-1375
;---------------------------------------------------------------------------------------------------
TEStylNew:
        LINK.W    A6,#0
        MOVEM.L   D2-D7/A2-A4,-(SP)
        CLR.L     tnwResult(A6)                 ; result: 0
        MOVEQ     #teRecSize,D0
        _NewHandleClear
        BNE.W     badExit                       ; no memory: the system stops
        MOVEA.L   A0,A4
        _HLock
        MOVEA.L   (A4),A3
        MOVEQ     #0,D0                         ; the text: 0 bytes
        _NewHandle
        BNE.W     badExit
        MOVE.L    A0,teTextH(A3)
        LEA       (A3),A0                       ; teDestRect and then teViewRect
        MOVEA.L   tnwDestRect(A6),A2
        MOVE.L    (A2)+,(A0)+
        MOVE.L    (A2)+,(A0)+
        MOVEA.L   tnwViewRect(A6),A2
        MOVE.L    (A2)+,(A0)+
        MOVE.L    (A2)+,(A0)+
        MOVE.W    #-1,teSize(A3)                ; the mark of a TEStylNew record
        MOVEQ     #teStylSize,D0                ; the TEStyleRec: 1 entry in runs, and the end mark
        BSR.W     MyNewHandle
        MOVE.L    A0,teStylesH(A3)
        MOVEQ     #stRecSize,D0                 ; the STElement table: 1 entry
        BSR.W     MyNewHandle
        MOVEA.L   teStylesH(A3),A2
        MOVEA.L   (A2),A2
        MOVE.L    A0,styleTab(A2)
        MOVEQ     #0,D0                         ; the LHElement table: 0 bytes
        BSR.W     MyNewHandle
        MOVEA.L   A0,A1
        MOVEA.L   teStylesH(A3),A0
        MOVEA.L   (A0),A0
        MOVE.L    A1,lhTab(A0)
        MOVEA.L   (A5),A1                       ; the current port
        MOVEA.L   (A1),A1
        MOVE.L    A1,teGrafPort(A3)
        MOVE.W    txMode(A1),teMode(A3)
        MOVEQ     #1,D0                         ; the end mark is at 1
        BSR.W     GetDefStyle
        MOVE.W    #-1,teAscent(A3)              ; negative: each line has its own ascent
        MOVE.W    #-1,teLineHite(A3)
        MOVE.L    TEWdBreak,teWordBreak(A3)
        LEA       DefClikProc(PC),A0
        MOVE.L    A0,teClikProc(A3)             ; the usual click procedure: it can scroll
        MOVEA.L   teTextH(A3),A0
        _HUnlock
        MOVEA.L   A4,A0
        _HUnlock
        MOVE.L    A4,tnwResult(A6)
        MOVEQ     #8,D0
        BRA.W     Std2Exit

;---------------------------------------------------------------------------------------------------
; MyNewHandle                                                                               $015924
;
; Gets a new block for TextEdit. During the call the record and its text are not locked, thus the
; Memory Manager can move them to make space. If there is no memory, the system stops with an error.
;
; In:    D0.L  the size
;        A3.L  address of the TextEdit record
;        A4.L  handle of the TextEdit record
; Out:   A0.L  the new handle
;        A3.L  the new address of the TextEdit record
; Uses:  D0, A0, A3
; Apple: Toolbox/TextEdit/StyledTextEdit.a:1439-1457
;---------------------------------------------------------------------------------------------------
MyNewHandle:
        MOVE.L    D0,-(SP)
        MOVEA.L   teTextH(A3),A0
        _HUnlock
        MOVEA.L   A4,A0
        _HUnlock
        MOVE.L    (SP)+,D0
        _NewHandle
        BNE.W     badExit                       ; no memory
        MOVE.L    A0,-(SP)
        MOVEA.L   A4,A0
        _HLock
        MOVEA.L   (A4),A3                       ; the record can be at a new position
        MOVEA.L   teTextH(A3),A0
        _HLock
        MOVEA.L   (SP)+,A0
        RTS

;---------------------------------------------------------------------------------------------------
; TEUpdate                                                                                  $01594A
;
; Draws the part of the text that is in a rectangle.
;
; PROCEDURE TEUpdate(rUpdate: Rect; hTE: TEHandle)
;
; In:    8(SP).L  address of the rectangle
;        4(SP).L  the TextEdit record
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:1466-1472
;---------------------------------------------------------------------------------------------------
TEUpdate:
        BSR.W     StdEntry_TEXTEDIT
        MOVEA.L   (A2)+,A0                      ; the rectangle
        BSR.W     Refresh
        BRA.W     epilog8                       ; 8 bytes of arguments

;---------------------------------------------------------------------------------------------------
; ClickExpand                                                                               $015958
;
; Gives the range that a click selects: only the position of the click, or the full word around it
; after a double click.
;
; In:    D2.W  4 = click without Shift, 8 = click with Shift, or the mouse moves with the button
;              down. The word procedure gets it.
;        D5.L  negative: select words
;        D6.W  text offset of the click
; Out:   D0.W  start of the range
;        D1.W  end of the range
; Uses:  D0, D1, for words also D2, A1, and what teWordBreak changes, but not A0
; Name:  Apple, StyledTextEdit.a:1487
; Apple: Toolbox/TextEdit/StyledTextEdit.a:1487-1494
;---------------------------------------------------------------------------------------------------
ClickExpand:
        MOVE.W    D6,D0
        MOVE.W    D6,D1
        TST.L     D5
        BPL.S     byebye                        ; no words
        BSR.W     FindWord                      ; calls the procedure in TEFindWord
byebye:
        RTS

;---------------------------------------------------------------------------------------------------
; HiLite                                                                                    $015966
;
; Inverts the highlight of the selection: one call shows it, and the subsequent call removes it. It
; does this only for an active record.
;
; In:    A3.L  the TextEdit record
; Out:   none
; Uses:  D0, D1, D3, D4, D7, A0, A1
; Name:  Apple, StyledTextEdit.a:1505
; Apple: Toolbox/TextEdit/StyledTextEdit.a:1505-1512
;---------------------------------------------------------------------------------------------------
HiLite:
        TST.B     teActive(A3)
        BEQ.S     byebye
        MOVEM.W   teSelStart(A3),D3-D4          ; D3 = start, D4 = end
        MOVEQ     #1,D7                         ; 1: the highlight code of the procedure in TEDoText
        BRA.W     DoText

;---------------------------------------------------------------------------------------------------
; TEClick                                                                                   $015978
;
; Follows the mouse from a click to the release of the button, and selects the text between. A
; double click selects words. With the Shift key, the click extends the selection.
;
; One end of the selection is fixed. A2 and A4 are the text offsets of this fixed end, left and
; right. They are equal after one click. After a double click without the Shift key they are the 2
; ends of the word. At each new position, the routine inverts only the 2 parts that change. Thus the
; selection does not flash.
;
; PROCEDURE TEClick(pt: Point; extend: BOOLEAN; h: TEHandle)
;
; In:    10(SP).L  the mouse position, in the coordinates of the port
;        8(SP).B  not 0: extend the selection
;        4(SP).L  the TextEdit record
; Out:   none
; Uses:  D0, D1, A0, A1, and what teClikProc changes, but not D2-D7 and A2-A4
; Apple: Toolbox/TextEdit/StyledTextEdit.a:1531-1678
;---------------------------------------------------------------------------------------------------
TEClick:
        BSR.W     StdEntry_TEXTEDIT
        MOVE.L    tckPoint(A6),teSelPoint(A3)
        BSR.W     DoFind                        ; D6 = text offset of the click
        BSR.W     HideCaret                     ; removes the caret
        ; A double click is a click at the same text offset, in the time DoubleTime from the end of
        ; the last click.
        SUBQ.W    #4,SP
        _TickCount
        MOVE.L    (SP)+,D0
        SUB.L     teClikTime(A3),D0
        CMP.L     DoubleTime,D0
        SLE       D5                            ; D5 = $FF: in time
        CMP.W     teClikLoc(A3),D6
        SEQ       D1                            ; D1 = $FF: the same text offset
        AND.B     D1,D5
        ; The flag goes to the high byte of D5. Thus the sign of D5 is the word flag, and the low
        ; word is free for the last text offset.
        ROR.L     #8,D5
        MOVE.W    D6,teClikLoc(A3)              ; for the next click
        TST.B     tckExtend(A6)
        BEQ.S     TEClick.notExtended           ; a usual click
        ; Extend. If the click is at or before the start of the selection, the end is fixed. If not,
        ; the start is fixed.
        MOVEM.W   teSelStart(A3),D0-D1          ; D0 = start, D1 = end
        CMP.W     D6,D0
        BCC.S     TEClick.useRight              ; the click is not after the start
        MOVEA.W   D0,A2                         ; fixed: the start
        MOVEA.W   D0,A4
        BRA.S     TEClick.goToIt
TEClick.useRight:
        MOVEA.W   D1,A2                         ; fixed: the end
        MOVEA.W   D1,A4
TEClick.goToIt:
        MOVE.W    D6,D5                         ; extend the selection
        BRA.S     TEClick.goSelect
        ; A usual click. Remove the highlight of the initial selection, and select the position or
        ; the word.
TEClick.notExtended:
        BSR.S     HiLite
        MOVEQ     #teWordSelect,D2
        BSR.S     ClickExpand
        MOVEM.W   D0-D1,teSelStart(A3)
        MOVEA.W   D0,A2                         ; the fixed end
        MOVEA.W   D1,A4
        MOVE.W    D6,D5                         ; D5.W = the last text offset
        MOVE.B    teLftClick(A3),teLftCaret(A3) ; tells on which line the caret is, if the offset is at the start of a line
        BSR.W     ShowCaret                     ; shows the caret if the selection is empty
        BSR.S     HiLite                        ; shows the highlight
        ; The loop while the button is down. First the click procedure of the record. If it
        ; comes back with Z set, the loop stops.
TEClick.waitLoop:
        MOVE.L    teClikProc(A3),D0
        BEQ.S     TEClick.noClikProc            ; no click procedure
        MOVEA.L   D0,A0
        JSR       (A0)
        BEQ.S     TEClick.done1                 ; it stops the selection
TEClick.noClikProc:
        CLR.W     -(SP)
        _WaitMouseUp
        TST.W     (SP)+
        BEQ.S     TEClick.done1                 ; the button is up
        PEA       teSelPoint(A3)
        _GetMouse
        BSR.S     DoFind                        ; D6 = the new text offset
        CMP.W     D6,D5
        BEQ.S     TEClick.waitLoop              ; no change
        BSR.W     HideCaret                     ; removes the caret
        ; Calculate the 2 parts that change. The high words of D3 and D4 hold part 1: from the last
        ; start or end on the side of the mouse to the new one. The low words hold part 2: from the
        ; fixed end to the last end on its other side. Part 2 is empty if the mouse stays on the
        ; same side.
TEClick.goSelect:
        MOVEQ     #teWordDrag,D2
        BSR.W     ClickExpand
        LEA       teSelEnd(A3),A0               ; A0 is between the start and the end in the record
        CMPA.W    D6,A4
        BCS.S     TEClick.notToLeft             ; the mouse is to the right of the fixed end
        MOVE.W    -(A0),D3                      ; D3 = the last start
        MOVE.W    D0,(A0)+                      ; the new start
        MOVE.W    D0,D4
        SWAP      D3
        SWAP      D4
        MOVE.W    A4,D3                         ; part 2: from the right fixed end
        MOVE.W    (A0)+,D4                      ; to the last end
        MOVE.W    A4,-(A0)                      ; the new end is the right fixed end
        BRA.S     TEClick.hiliteIt
TEClick.notToLeft:
        CMPA.W    D6,A2
        BHI.S     TEClick.keepWaiting           ; not possible: here A2 <= A4 < D6. The 1994 source has it also.
        MOVE.W    (A0)+,D3                      ; D3 = the last end
        MOVE.W    D1,-(A0)                      ; the new end
        MOVE.W    D1,D4
        SWAP      D3
        SWAP      D4
        MOVE.W    -(A0),D3                      ; part 2: from the last start
        MOVE.W    A2,D4                         ; to the left fixed end
        MOVE.W    A2,(A0)+                      ; the new start is the left fixed end
TEClick.hiliteIt:
        MOVEQ     #1,D7                         ; 1: the highlight code of the procedure in TEDoText
        BSR.W     DoText                        ; part 2
        SWAP      D3                            ; part 1
        SWAP      D4
        BSR.W     DoText
TEClick.keepWaiting:
        MOVE.W    D6,D5
        BRA.S     TEClick.waitLoop
TEClick.done1:
        BSR.W     ShowCaret                     ; shows the caret if the selection is empty
        ; Take the time now, at the end. Thus the time of the work in TEClick does not count for a
        ; double click.
        SUBQ.W    #4,SP
        _TickCount
        MOVE.L    (SP)+,teClikTime(A3)
        MOVEQ     #$A,D0                        ; bytes of arguments
        BRA.W     StdExit_TEXTEDIT

;---------------------------------------------------------------------------------------------------
; DoFind                                                                                    $015A60
;
; Finds the text offset at the point in teSelPoint.
;
; In:    A3.L  the TextEdit record
; Out:   D6.W  the text offset. It is 0 if PtToLine gives a negative number, and the text length
;              below the last line.
; Uses:  D0, D1, D3, D4, D6, D7, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:1693-1714
;---------------------------------------------------------------------------------------------------
DoFind:
        MOVE.W    teSelPoint(A3),D0             ; the vertical coordinate
        BSR.W     PtToLine                      ; D0 = line number
        BGE.S     DoFind.southPole              ; below the last line
        ADD.W     D0,D0                         ; 2 bytes for each line start
        BPL.S     DoFind.noPole                 ; in a line
        MOVEQ     #0,D6
        RTS
DoFind.southPole:
        MOVE.W    teLength(A3),D6               ; below the last line
        RTS
DoFind.noPole:
        MOVEM.W   teLines(A3,D0.W),D3-D4        ; D3 = start of this line, D4 = start of the next line
        MOVEQ     #0,D7                         ; 0: the find code of the procedure in TEDoText
        BSR.W     DoText
        MOVE.W    D0,D6
        RTS

;---------------------------------------------------------------------------------------------------
; Pixel2Char                                                                                $015A88
;
; Calls the procedure in JPixel2Char. The procedure finds the character at a horizontal distance
; from the start of a text. Other software can replace it. VPIXEL2CHAR is the procedure of this ROM.
;
; In:    A0.L  address of the text
;        D0.W  number of characters
;        D1.W  distance in pixels
;        D2.L  0, not used in this ROM
; Out:   the results of VPIXEL2CHAR
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change, but not D3, D4 and A4
; Name:  Apple, StyledTextEdit.a:1736
; Apple: Toolbox/TextEdit/StyledTextEdit.a:1736-1738
;---------------------------------------------------------------------------------------------------
Pixel2Char:
        MOVE.L    JPixel2Char,-(SP)             ; a jump that changes no register
        RTS

;---------------------------------------------------------------------------------------------------
; VPIXEL2CHAR                                                                               $015A8E
;
; Finds the character of a text at a horizontal distance from its start, in the font of the port. It
; tells also in which half of the character the point is.
;
; The routine gets the position of each character from _MeasureText. Then it goes from the last
; position to the first. The list of positions goes on the stack if 1024 bytes stay free there. If
; not, the routine gets a block for it.
;
; There is a fault for a text of 0 characters with a distance below 0. The loop has no first
; position to stop at, and it reads the words before the list.
;
; There is also a fault for 32767 characters. The number of positions is then $8000, and EXT.L makes
; it negative. SP goes up by 65536 and not down, and _MeasureText writes the list there.
;
; The positions are words with a sign. If the width is from 32768 to 65535 pixels, the last position
; is negative, and the routine gives the result "too short". XFindLine then keeps a word of this
; width on one line.
;
; A list in a block gives 1 more fault. _DisposPtr gets A4, but A4 is then a position in the list
; and not its start. The 1994 source keeps the start (StyledTextEdit.a:1773, 1831).
;
; In:    A0.L  address of the text
;        D0.W  number of characters
;        D1.W  distance in pixels
;        (A5).L  address of the QuickDraw globals, for doBye
;        A6    the frame of XDoText, for DoSearch, DoDraw and doBye
; Out:   D0    high word: 1 = a character is at this distance, 0 = the text is too short
;              low word: width of the text before the character, or of the full text
;        D1.W  offset after the character, or the number of characters if the text is too short
;        D2.W  1 = the point is in the left half of the character, 0 = it is not
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change, but not D3, D4 and A4
; Apple: Toolbox/TextEdit/StyledTextEdit.a:1740-1840, a later version
;---------------------------------------------------------------------------------------------------
VPIXEL2CHAR:
        MOVEM.L   D3-D4/A4,-(SP)
        MOVE.W    D1,D3                         ; D3 = the distance
        MOVEQ     #0,D4
        MOVE.W    D0,D4                         ; D4 = number of characters
        ADDQ.W    #1,D0                         ; one position more than characters
        EXT.L     D0
        ADD.L     D0,D0                         ; 2 bytes for each position
        MOVE.L    D0,D1                         ; D1 = size of the list
        _StackSpace
        SUB.L     D1,D0
        CMPI.L    #1024,D0
        BLT.S     VPIXEL2CHAR.tryHeap           ; too little stack: use a block
        SUBA.L    D1,SP
        MOVEA.L   SP,A4                         ; A4 = the list, on the stack
        BRA.S     VPIXEL2CHAR.onStack
VPIXEL2CHAR.tryHeap:
        MOVE.L    D1,D0                         ; the size of the list
        MOVE.L    A0,-(SP)
        _NewPtr
        MOVEA.L   A0,A4
        MOVEA.L   (SP)+,A0
        MOVEQ     #0,D1                         ; 0: the list is not on the stack
        TST.W     D0
        BEQ.S     VPIXEL2CHAR.onStack
        MOVE.W    #dsMemFullErr,D0
        _SysError                               ; no memory: the system stops
VPIXEL2CHAR.onStack:
        MOVE.L    D1,-(SP)                      ; keeps the size of the list, or 0
        MOVE.W    D4,-(SP)
        MOVE.L    A0,-(SP)
        MOVE.L    A4,-(SP)
        _MeasureText                            ; MeasureText(count, textAddr, charLocs)
        MOVE.W    D4,D1
        ADD.L     D4,D4
        ADDA.L    D4,A4                         ; A4 = the last position, the width of the full text
        CMP.W     (A4),D3
        BGE.S     VPIXEL2CHAR.tooShort
        ; Go back through the positions to the character that starts at or before the point.
VPIXEL2CHAR.previous:
        CMP.W     -(A4),D3
        BGE.S     VPIXEL2CHAR.found
        SUBQ.W    #1,D1                         ; D1 = offset after the character at A4
        BNE.S     VPIXEL2CHAR.previous
        ADDQ.W    #1,D1                         ; before the first character: use the first one
VPIXEL2CHAR.found:
        MOVE.W    2(A4),D2                      ; right side of the character
        MOVE.W    (A4),D4                       ; left side
        SUB.W     D4,D2
        ASR.W     #1,D2                         ; half of the width
        ADD.W     D2,D4                         ; D4 = the middle of the character
        MOVEQ     #1,D0
        SWAP      D0                            ; high word = 1: found
        MOVEQ     #0,D2
        CMP.W     D4,D3
        BGE.S     VPIXEL2CHAR.result            ; right half
        MOVEQ     #1,D2                         ; left half
        BRA.S     VPIXEL2CHAR.result
VPIXEL2CHAR.tooShort:
        MOVEQ     #0,D0
        MOVEQ     #0,D2
VPIXEL2CHAR.result:
        MOVE.W    (A4),D0                       ; low word = the width before the character
        MOVE.L    (SP)+,D3
        BEQ.S     VPIXEL2CHAR.freeBlock         ; 0: the list is in a block
        ADDA.L    D3,SP                         ; removes the list from the stack
        BRA.S     VPIXEL2CHAR.exit
VPIXEL2CHAR.freeBlock:
        MOVEM.L   D0-D2,-(SP)
        MOVEA.L   A4,A0                         ; the fault: not the start of the block
        _DisposPtr
        MOVEM.L   (SP)+,D0-D2
VPIXEL2CHAR.exit:
        MOVEM.L   (SP)+,D3-D4/A4
        RTS
DoSearch:
        ; XDoText goes to the next 3 parts. This one is the find code: which text offset is at
        ; teSelPoint? D3 is an offset in the line. The result is in D0, and teLftClick tells if the
        ; point is in the left half of a character or to the right of a return.
        BSR.W     Preamble
        MOVE.W    (A2),D3                       ; D3 = start of the line
        MOVE.W    D3,D4                         ; D4 = start of the text to measure
        BSR.W     LineRect                      ; teSelRect = the line, its left side = start of the text
        MOVE.W    (A2),D7                       ; D7 = the same start, for the result
        MOVE.W    teSelPoint+h(A3),D5
        SUB.W     teSelRect+left(A3),D5         ; D5 = distance from the start of the text to the point
        MOVE.W    teSelRect+left(A3),teSelRect+right(A3)
        MOVE.W    #UnboundLeft,teSelRect+left(A3)
        MOVE.W    nextLnStart(A2),D6            ; D6 = start of the next line
        TST.W     teSize(A3)
        BMI.S     VPIXEL2CHAR.styled
        MOVEQ     #1,D2                         ; a TENew record: one part
        MOVE.W    D3,D1
        MOVE.W    D6,D0
        BRA.S     VPIXEL2CHAR.DoMeasure
VPIXEL2CHAR.styled:
        MOVE.W    D3,D0
        MOVE.W    D6,D1
        BSR.W     Get1stStyle                   ; A0 = first StyleRun to measure, D0 = number of StyleRuns in the line
        MOVEA.L   A0,A2
        MOVE.W    D0,D2                         ; D2 = number of StyleRuns
        MOVEA.L   teStylesH(A3),A0              ; the loop below keeps addresses in this block
        _HLock
        MOVEA.L   A2,A0
        ; Measure one StyleRun after the other, until the point is in a StyleRun or the line ends.
VPIXEL2CHAR.StyleLoop:
        MOVEA.L   A0,A2
        BSR.W     SetStyle                      ; the port gets the font of this StyleRun
        MOVE.W    (A0),D1                       ; start of the StyleRun
        ADDQ.L    #4,A0
        MOVE.W    (A0),D0                       ; start of the next StyleRun = end of this one
        CMP.W     D3,D1
        BCC.S     VPIXEL2CHAR.OnSameLine
        MOVE.W    D3,D1                         ; the StyleRun starts before the line
VPIXEL2CHAR.OnSameLine:
        MOVE.W    D1,D7                         ; D7 = start of the part
        CMP.W     D0,D6
        BCC.S     VPIXEL2CHAR.DoMeasure
        MOVE.W    D6,D0                         ; the StyleRun continues after the line
VPIXEL2CHAR.DoMeasure:
        MOVE.W    D2,-(SP)
        SUB.W     D1,D0                         ; D0 = number of characters
        MOVEA.L   teTextH(A3),A0
        MOVEA.L   (A0),A0
        ADDA.W    D1,A0                         ; A0 = the text of the part
        MOVE.W    D5,D1                         ; D1 = the remaining distance
        MOVEQ     #0,D2                         ; no extra width
        BSR.W     Pixel2Char
        ADD.W     D0,teSelRect+right(A3)
        SUB.W     D0,D5
        ADD.W     D1,D7                         ; D7 = offset after the character, or after the StyleRun
        SWAP      D0                            ; the high word: 1 = found
        TST.W     D0
        BNE.S     VPIXEL2CHAR.hitIt
        ADD.W     D1,D4                         ; D4 = end of the measured text
        CMP.W     D4,D6
        BLS.S     VPIXEL2CHAR.afterLine         ; the point is after the last character
        MOVEA.L   A2,A0
        MOVE.W    (SP)+,D2
        BSR.W     GetNextStyle                  ; the next StyleRun from left to right
        SUBQ.W    #1,D2
        BNE.S     VPIXEL2CHAR.StyleLoop
        MOVEQ     #1,D7                         ; not possible if the StyleRuns fill the line: the result is 0
        BRA.S     VPIXEL2CHAR.findLeft
        ; The point is to the right of the last character. The result is the end of the line.
        ; But from right to left, it is the end of the first StyleRun in the line. If the
        ; line ends with a carriage return, the result is the offset before it. Thus the caret stays
        ; in this line.
VPIXEL2CHAR.afterLine:
        MOVE.W    #UnboundRight,teSelRect+right(A3)
        MOVEQ     #0,D2
        MOVEA.L   teTextH(A3),A0
        MOVEA.L   (A0),A0
        CMPI.B    #returnChar,-1(A0,D7.W)
        BNE.S     VPIXEL2CHAR.hitIt
        MOVEQ     #1,D2                         ; go back 1 character, see below
VPIXEL2CHAR.hitIt:
        ADDQ.L    #2,SP                         ; removes the number of StyleRuns
        SF        teLftClick(A3)
        TST.W     D2
        BEQ.S     VPIXEL2CHAR.findDone          ; right half: the offset after the character
VPIXEL2CHAR.findLeft:
        SUBQ.W    #1,D7                         ; left half: the offset before the character
        ST        teLftClick(A3)
VPIXEL2CHAR.findDone:
        TST.W     teSize(A3)
        BPL.S     VPIXEL2CHAR.done
        MOVEA.L   teStylesH(A3),A0
        _HUnlock
VPIXEL2CHAR.done:
        MOVE.W    D7,D0                         ; D0 = the text offset
        BRA.W     doBye
DoDraw:
        ; The draw code. It erases and draws the lines from D3 to D4, but only lines in teViewRect.
        BSR.W     PinDisplay                    ; cuts D3 and D4 to the visible lines
        BSR.W     Preamble                      ; A2 = line of D3, D5 = end of the range
        BSR.W     LineRect                      ; teSelRect = this line
        ; For each line: calculate its rectangle, erase it, and draw it.
VPIXEL2CHAR.nextLine:
        BSR.W     PrepLine
        BLS.W     doBye                         ; D3 is at the end: ready
        BSR.W     ChkBounds                     ; a full line goes to the far sides
        TST.W     TESysJust
        BEQ.S     VPIXEL2CHAR.LROrientation
        MOVE.W    #UnboundLeft,teSelRect+left(A3) ; right to left: erase from the far left
VPIXEL2CHAR.LROrientation:
        MOVE.W    D4,D6                         ; D6 = end of the text in this line
        BSR.W     DoErase
        MOVE.W    teSaveLeft(A6),-(SP)          ; horizontal position of the pen
        MOVE.W    teSelRect+top(A3),-(SP)
        MOVE.W    teAscent(A3),D0
        TST.W     teSize(A3)
        BMI.S     VPIXEL2CHAR.styledRecord
        ADD.W     D0,(SP)                       ; vertical position = top + ascent
        _MoveTo
        MOVEA.L   teTextH(A3),A0
        MOVEA.L   (A0),A0
        ADDA.L    D3,A0
        MOVE.L    A0,-(SP)
        CLR.W     -(SP)                         ; offset 0
        MOVE.W    D4,-(SP)
        SUB.W     D3,(SP)                       ; number of characters
        _DrawText
        BRA.W     VPIXEL2CHAR.lineDone
VPIXEL2CHAR.styledRecord:
        TST.W     D0
        BPL.S     VPIXEL2CHAR.ascentSet         ; the program set one ascent for all lines
        BSR.W     PtrToLine                     ; D0 = line number
        EXT.L     D0
        LSL.L     #2,D0                         ; 4 bytes for each line
        MOVEA.L   teStylesH(A3),A0
        MOVEA.L   (A0),A0
        MOVEA.L   lhTab(A0),A0
        MOVEA.L   (A0),A0
        MOVE.W    lhAscent(A0,D0.L),D0
VPIXEL2CHAR.ascentSet:
        ADD.W     D0,(SP)
        _MoveTo
        MOVE.W    D3,D0
        MOVE.W    D4,D1
        BSR.W     Get1stStyle                   ; A0 = first StyleRun to draw, D0 = number of StyleRuns
        MOVE.W    D0,D2                         ; D2 = number of StyleRuns
        ; Draw one StyleRun after the other. The pen stays at the end of the last one. _DrawText can
        ; move the styles block, thus A4 is an offset in the block during the call.
VPIXEL2CHAR.drawRun:
        MOVEA.L   A0,A4
        BSR.W     SetStyle                      ; the port gets the font of the StyleRun
        MOVE.W    (A0),D0                       ; start of the StyleRun
        ADDQ.W    #4,A0                         ; A0 = the next StyleRun
        MOVE.W    D6,D4                         ; end of the line
        CMP.W     (A0),D6
        BCS.S     VPIXEL2CHAR.endOK
        MOVE.W    (A0),D4                       ; the StyleRun ends before the line
VPIXEL2CHAR.endOK:
        MOVE.W    D2,-(SP)
        MOVEA.L   teTextH(A3),A0
        MOVEA.L   (A0),A0
        CMP.W     D3,D0
        BCC.S     VPIXEL2CHAR.drawPart
        MOVE.W    D3,D0                         ; the StyleRun starts before the range
VPIXEL2CHAR.drawPart:
        ADDA.W    D0,A0
        MOVE.L    A0,-(SP)
        CLR.W     -(SP)
        MOVE.W    D4,-(SP)
        SUB.W     D0,(SP)                       ; number of characters
        MOVEA.L   teStylesH(A3),A1
        MOVEA.L   (A1),A1
        SUBA.L    A1,A4                         ; the offset of the StyleRun
        _DrawText
        MOVEA.L   teStylesH(A3),A1
        MOVEA.L   (A1),A1
        ADDA.L    A1,A4                         ; its address again
        MOVEA.L   A4,A0                         ; the StyleRun of this part
        MOVE.W    (SP)+,D2
        BSR.W     GetNextStyle                  ; goes 1 StyleRun back for text from right to left
        SUBQ.W    #1,D2
        BNE.S     VPIXEL2CHAR.drawRun
VPIXEL2CHAR.lineDone:
        BSR.W     PtrToLine
        ADDQ.W    #1,D0                         ; the next line
        BSR.W     NextLineRect
        MOVE.W    (A2),D3                       ; D3 = its start
        BRA.W     VPIXEL2CHAR.nextLine
doBye:
        ; The exit of all 4 codes. It removes the registers that Preamble saved. A0 is the port:
        ; Inside Macintosh I, chapter 12, gives this as a result of the procedure in TEDoText.
        MOVEM.L   (SP)+,D2-D7/A2-A4
        UNLK      A6
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        RTS

;---------------------------------------------------------------------------------------------------
; DoErase                                                                                   $015CD8
;
; Erases the part of a line that DoDraw draws again. If the part does not start at the start of the
; line, the first character of the part stays on the screen. XReCalLines starts the part 1 character
; before the change in the text or before its word, thus this character is there already.
;
; If the routine erased it, a part of the character before it could go away too: an italic character
; goes over the right side of its width. The last pixel column of the character is an exception,
; because a program can have a caret there (StyledTextEdit.a:2282-2287).
;
; For the text mode srcXor, the routine erases this character too. If not, the second draw removes
; it from the screen. The character also goes away if TESysJust is not 0, because DoDraw then puts
; the left side far to the left.
;
; In:    A2.L  entry of the line in teLines
;        A3.L  the TextEdit record
;        D3.W  first text offset that DoDraw draws
;        teSelRect  rectangle of the part
; Out:   none. teSelRect has its initial value again.
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Name:  Apple, StyledTextEdit.a:2254
; Apple: Toolbox/TextEdit/StyledTextEdit.a:2254-2295
;---------------------------------------------------------------------------------------------------
DoErase:
        MOVE.W    teSelRect+left(A3),-(SP)
        CMP.W     (A2),D3
        BEQ.S     DoErase.GoErase               ; the part starts with the line
        CMPI.W    #srcXor,teMode(A3)
        BEQ.S     DoErase.GoErase               ; erase the full part
        TST.W     teSize(A3)
        BPL.S     DoErase.measure
        MOVE.W    D3,D0
        MOVE.W    D0,D1
        BSR.W     Get1stStyle                   ; A0 = the StyleRun of the character
        BSR.W     SetStyle                      ; the port gets its font
DoErase.measure:
        SUBQ.L    #2,SP                         ; space for the result
        MOVEA.L   teTextH(A3),A0
        MOVE.L    (A0),-(SP)
        MOVE.W    D3,-(SP)
        MOVE.W    #1,-(SP)                      ; 1 character
        _TextWidth
        MOVE.W    (SP)+,D0                      ; its width
        TST.W     D0
        BEQ.S     DoErase.ZeroWidth             ; a character without width
        SUBQ.W    #1,D0                         ; erase its last column, which can have a caret
DoErase.ZeroWidth:
        ADD.W     D0,teSelRect+left(A3)         ; erase after this character
DoErase.GoErase:
        PEA       teSelRect(A3)
        _EraseRect
        MOVE.W    (SP)+,teSelRect+left(A3)
        RTS

;---------------------------------------------------------------------------------------------------
; Get1stStyle                                                                               $015D22
;
; Finds the StyleRun that is first from left to right on the screen, for a range of text. TESysJust
; selects the direction of the system. If it is not 0, the last StyleRun of the range is at the left
; side.
;
; In:    A3.L  the TextEdit record
;        D0.W  start of the range
;        D1.W  end of the range
; Out:   A0.L  address of the StyleRun
;        D0.W  number of StyleRuns in the range
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:2319-2331
;---------------------------------------------------------------------------------------------------
Get1stStyle:
        BSR.W     GetCurStyle                   ; A0 = StyleRun at the start of the range
        BSR.W     GetNumStyles
        TST.W     TESysJust
        BEQ.S     Get1stStyle.exit              ; left to right
        MOVEQ     #0,D1
        MOVE.W    D0,D1
        SUBQ.W    #1,D1
        LSL.L     #2,D1                         ; 4 bytes for each StyleRun
        ADDA.L    D1,A0                         ; the last StyleRun of the range
Get1stStyle.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; GetNextStyle                                                                              $015D3C
;
; Goes to the next StyleRun from left to right. For a system with text from right to left, this is
; the StyleRun before in the text.
;
; In:    A0.L  a StyleRun
; Out:   A0.L  the next StyleRun on the screen
; Uses:  A0
; Name:  Apple, StyledTextEdit.a:2352
; Apple: Toolbox/TextEdit/StyledTextEdit.a:2352-2361
;---------------------------------------------------------------------------------------------------
GetNextStyle:
        TST.W     TESysJust
        BEQ.S     GetNextStyle.forward
        SUBQ.L    #stStartSize,A0
        BRA.S     GetNextStyle.exit
GetNextStyle.forward:
        ADDQ.L    #stStartSize,A0
GetNextStyle.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; PrepLine                                                                                  $015D4A
;
; Calculates the rectangle of the part of a range that is in one line.
;
; In:    A2.L  entry of the line in teLines
;        A3.L  the TextEdit record
;        A6    the frame of XDoText
;        D3.W  start of the part
;        D5.W  end of the range
;        teSelRect  top and bottom of the line, left and right = start of its text
; Out:   D4.W  end of the part: the end of the range or of the line
;        teSelRect  the rectangle of the part
;        teSaveLeft(A6).W  its left side
;        flags  BLS = D3 is at or after the end of the range: no work
; Uses:  D0-D2, D4, D6, D7, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/TextEdit/StyledTextEdit.a:2380-2389
;---------------------------------------------------------------------------------------------------
PrepLine:
        MOVE.W    D5,D4
        CMP.W     nextLnStart(A2),D4
        BCS.S     PrepLine.measure              ; the range ends in this line
        MOVE.W    nextLnStart(A2),D4
PrepLine.measure:
        BSR.W     RangeRect
        CMP.W     D3,D5
        RTS

;---------------------------------------------------------------------------------------------------
; Preamble                                                                                  $015D5E
;
; Starts each part of XDoText. It saves the registers of the caller, puts the range in order, and
; finds the line where it starts.
;
; The routine takes its return address from the stack, saves the registers, and puts the address
; back. Thus the registers stay on the stack for doBye.
;
; In:    A3.L  the TextEdit record
;        D3.W, D4.W  the 2 ends of the range, in any order
; Out:   A2.L  entry of the line of D3 in teLines
;        D3.L  start of the range
;        D4.L  end of the range, not more than teLength
;        D5.W  the same as D4
; Uses:  D0, D3-D5, A0, A2. The stack has the registers that doBye gives back.
; Apple: Toolbox/TextEdit/StyledTextEdit.a:2405-2430
;---------------------------------------------------------------------------------------------------
Preamble:
        MOVEA.L   (SP)+,A0                      ; the return address
        MOVEM.L   D2-D7/A2-A4,-(SP)
        MOVE.L    A0,-(SP)
        CMP.W     D3,D4
        BCC.S     Preamble.inOrder
        EXG       D4,D3
Preamble.inOrder:
        CMP.W     teLength(A3),D4
        BCS.S     Preamble.endOK
        MOVE.W    teLength(A3),D4
        ; The operand of the AND instructions is $0000FFFF. It is the data of the first instruction
        ; in DefWordBrk. That saves 2 bytes for each AND.
Preamble.endOK:
        LEA       teLines(A3),A2
        AND.L     DefWordBrk+2(PC),D4           ; high word = 0
        MOVE.W    D4,D5
        AND.L     DefWordBrk+2(PC),D3
        BEQ.S     Preamble.exit                 ; offset 0: the first line
        MOVE.W    D3,D0
        BSR.W     GetLine
Preamble.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; GetLine                                                                                   $015D8E
;
; Finds the line that contains a text offset. An offset at the start of a line belongs to that line,
; not to the line before. There is no test for the end of teLines, thus the offset must not be more
; than teLength.
;
; In:    A2.L  entry in teLines where the search starts
;        D0.W  the text offset
; Out:   A2.L  entry of the line. For teLength it is the entry after the last line.
; Uses:  A2
; Apple: Toolbox/TextEdit/StyledTextEdit.a:2446-2456
;---------------------------------------------------------------------------------------------------
GetLine:
        CMP.W     nextLnStart(A2),D0
        BLS.S     GetLine.stop
        ADDQ.W    #2,A2
        BRA.S     GetLine
GetLine.stop:
        BNE.S     GetLine.exit
        ADDQ.W    #2,A2                         ; at the start of the next line: use that line
GetLine.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; DoText                                                                                    $015D9E
;
; Calls the procedure in TEDoText. All work with lines on the screen goes through it: find,
; highlight, draw, caret. Other software can replace it. XDoText is the procedure of this ROM.
;
; In:    the same as for XDoText
; Out:   the results of XDoText
; Uses:  D0, D1, D3, D4, A0, A1. D3 and D4 change only for the draw and the highlight.
; Name:  Apple, StyledTextEdit.a:2463
; Apple: Toolbox/TextEdit/StyledTextEdit.a:2463-2465
;---------------------------------------------------------------------------------------------------
DoText:
        MOVE.L    TEDoText,-(SP)                ; a jump that changes no register
        RTS

;---------------------------------------------------------------------------------------------------
; XDoText                                                                                   $015DA4
;
; Does 1 of 4 tasks for a range of text. The code in D7 selects the task. TEInit puts the address of
; this routine in TEDoText.
;
; The tasks find (DoSearch) and draw (DoDraw) are above in the ROM. The code for the caret
; and the highlight is here.
;
; In:    D3.W, D4.W  the 2 ends of the range
;        D7.W  0 = find the text offset at teSelPoint, positive = invert the highlight,
;              -1 = draw, other negative values = calculate the rectangle of the caret
;        A3.L  the TextEdit record
; Out:   D0.W  find: the text offset
;        teSelRect  caret: its rectangle, 1 pixel wide
;        teLftClick  find: not 0 = in the left half of a character, or to the right of a return
; Uses:  D0, D1, D3, D4, A0, A1. A0 is the port at the exit. D3 and D4 change only for the draw and
;        the highlight.
; Name:  Apple, StyledTextEdit.a:2466
; Apple: Toolbox/TextEdit/StyledTextEdit.a:2466-2582
;---------------------------------------------------------------------------------------------------
XDoText:
        LINK.W    A6,#teSaveJust                ; 2 words
        TST.W     D7
        BEQ.W     DoSearch                      ; 0: find
        BGT.S     XDoText.RomanDoHilite         ; 1: highlight
        CMPI.W    #teDrawCode,D7
        BEQ.W     DoDraw                        ; -1: draw
        ; The caret code. A text offset at the start of a line has 2 positions. One is before the
        ; first character of this line, the other is after the last character of the line before.
        ; The next tests select one of them.
        BSR.S     Preamble                      ; A2 = line of D3
        TST.W     D3
        BEQ.S     XDoText.GetSelRect            ; offset 0: the first line
        CMP.W     (A2),D3
        BNE.S     XDoText.GetSelRect            ; not at the start of a line
        MOVE.W    teLength(A3),D0
        BEQ.S     XDoText.GetSelRect            ; no text
        CMP.W     D0,D3
        BCS.S     XDoText.LeftCaret
        MOVEA.L   teTextH(A3),A0
        MOVEA.L   (A0),A0
        CMPI.B    #returnChar,-1(A0,D3.W)
        BEQ.S     XDoText.GetSelRect            ; a carriage return ends the text: the caret goes to the empty line after it
        BRA.S     XDoText.PrevLine              ; the last character is not a carriage return: stay after it
XDoText.LeftCaret:
        TST.B     teLftCaret(A3)
        BNE.S     XDoText.GetSelRect            ; not 0: stay at the start of this line
XDoText.PrevLine:
        SUBQ.W    #2,A2
XDoText.GetSelRect:
        BSR.W     LineRect                      ; teSelRect = the line
        BSR.W     PrepLine                      ; measures the text before the caret
        ; A fault: the code does not compare the caret with teViewRect. After spaces at the end of a
        ; line, the caret can go past the right side of the view. The user then does not see it.
        MOVE.W    teSaveLeft(A6),D0
        MOVE.W    D0,teSelRect+right(A3)
        SUBQ.W    #1,D0                         ; 1 pixel wide
        MOVE.W    D0,teSelRect+left(A3)
        BRA.W     doBye
        ; The highlight code. A range has at most 3 rectangles: the first line, all full lines
        ; between, and the last line.
XDoText.RomanDoHilite:
        BSR.W     PinDisplay                    ; cuts D3 and D4 to the visible lines
        BSR.W     Preamble
        BSR.W     LineRect
        BSR.W     PrepLine
        BLS.W     XDoText.done                  ; an empty range
        BSR.W     ChkBounds                     ; a full line goes to the far sides
        MOVE.L    teHiHook(A3),D0               ; the flags of this MOVE tell InvertHook if there is a hook
        BSR.W     InvertHook                    ; the first line
        CMP.W     nextLnStart(A2),D5
        BLS.S     XDoText.done                  ; the range ends in this line
        BSR.W     PtrToLine
        MOVE.W    D0,D1                         ; D1 = number of the first line
        MOVE.W    D5,D0
        BSR.W     GetLine                       ; A2 = line of the end
        BSR.W     PtrToLine                     ; D0 = number of the last line
        ADDQ.W    #1,D1
        CMP.W     D0,D1
        BEQ.S     XDoText.LastLine              ; no lines between
        MOVE.W    D0,-(SP)                      ; keeps the number of the last line
        EXG       D0,D1
        MOVE.W    teSelRect+bottom(A3),teSelRect+top(A3) ; starts below the first line
        BSR.W     GetLineHites                  ; height of all lines between
        ADD.W     D0,teSelRect+bottom(A3)
        MOVE.W    #UnboundLeft,teSelRect+left(A3) ; the full width
        MOVE.W    #UnboundRight,teSelRect+right(A3)
        MOVE.L    teHiHook(A3),D0
        BSR.W     InvertHook                    ; the lines between, as 1 rectangle
        MOVE.W    (SP)+,D0
XDoText.LastLine:
        BSR.W     NextLineRect
        MOVE.W    (A2),D3                       ; from the start of the last line
        BSR.W     PrepLine
        BLS.S     XDoText.done                  ; the range has no text in it
        BSR.W     ChkBounds
        MOVE.L    teHiHook(A3),D0
        BSR.W     InvertHook                    ; the last line
XDoText.done:
        BRA.W     doBye

;---------------------------------------------------------------------------------------------------
; ChkBounds                                                                                 $015E7E
;
; Makes the rectangle of a range wider where the range goes to an end of the line. If the range
; starts with the line, the left side goes far to the left. If it ends with the line, the right side
; goes far to the right. Thus the highlight and the erased area fill the full width of the view.
;
; For a TEStylNew record with text from right to left, the left end on the screen is the start of
; the last StyleRun. The right end is the end of the first StyleRun. If the line has only one, these
; are the ends of the line.
;
; In:    A2.L  entry of the line in teLines
;        A3.L  the TextEdit record
;        D3.W  start of the range
;        D4.W  end of the range
; Out:   teSelRect  the left and right sides can change
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:2600-2639
;---------------------------------------------------------------------------------------------------
ChkBounds:
        MOVE.W    (A2),D0                       ; left end of the line
        MOVE.W    nextLnStart(A2),D1            ; right end of the line
        TST.W     teSize(A3)
        BPL.S     ChkBounds.TestLineStart       ; a TENew record
        TST.W     TESysJust
        BEQ.S     ChkBounds.TestLineStart       ; left to right
        BSR.W     Get1stStyle                   ; A0 = the last StyleRun of the line, D0 = number of StyleRuns
        SUBQ.W    #1,D0
        BNE.S     ChkBounds.ManyStyles
        MOVE.W    (A2),D0                       ; one StyleRun: D0 and D1 have the limits of the line again
        MOVE.W    nextLnStart(A2),D1
        BRA.S     ChkBounds.TestLineStart
        ; The last StyleRun is at A0. The second StyleRun of the line is (number of StyleRuns - 2)
        ; entries before it. Its start is the end of the first one.
ChkBounds.ManyStyles:
        SUBQ.W    #1,D0
        LSL.W     #2,D0
        NEG.W     D0
        MOVE.W    0(A0,D0.W),D1                 ; end of the first StyleRun = right end on the screen
        MOVE.W    (A2),D0
        CMP.W     (A0),D0                       ; left end = start of the last StyleRun, but not before the line
        BCC.S     ChkBounds.TestLineStart
        MOVE.W    (A0),D0
ChkBounds.TestLineStart:
        CMP.W     D0,D3
        BNE.S     ChkBounds.checkRight
        MOVE.W    #UnboundLeft,teSelRect+left(A3)
ChkBounds.checkRight:
        CMP.W     D1,D4
        BNE.S     ChkBounds.EdgesSet
        MOVE.W    #UnboundRight,teSelRect+right(A3)
ChkBounds.EdgesSet:
        RTS

;---------------------------------------------------------------------------------------------------
; NextLineRect                                                                              $015EC8
;
; Moves teSelRect down to a line that is below it. This is faster than LineRect, because LineRect
; adds the heights of all lines from the first one, if the record has styles.
;
; In:    A3.L  the TextEdit record
;        A6    the frame of XDoText
;        D0.W  number of the line
;        teSelRect  its bottom is the top of the line
; Out:   A2.L  entry of the line in teLines
;        teSelRect  the line, left side = right side = start of its text
; Uses:  D0, D1, D6, D7, A0-A2, and what the grafProcs of the port change, but not D2 and D4
; Apple: Toolbox/TextEdit/StyledTextEdit.a:2663-2676
;---------------------------------------------------------------------------------------------------
NextLineRect:
        MOVE.W    teSelRect+bottom(A3),teSelRect+top(A3)
        BSR.W     GetHite                       ; D1 = height of the line
        ADD.W     D1,teSelRect+bottom(A3)
        ADD.W     D0,D0                         ; 2 bytes for each entry
        LEA       teLines(A3,D0.W),A2
        MOVE.W    teDestRect+left(A3),teSelRect+left(A3)
        BSR.W     DoJust                        ; moves the left side for text in the center or at the right side
        RTS

;---------------------------------------------------------------------------------------------------
; PtrToLine                                                                                 $015EE8
;
; Calculates the number of a line from its entry in teLines.
;
; In:    A2.L  entry of the line
;        A3.L  the TextEdit record
;        A6    the frame of XDoText, or of StdEntry2 from iTEGetPoint
; Out:   D0.L  number of the line, 0 = first
; Uses:  D0, A0
; Name:  Apple, StyledTextEdit.a:2694
; Apple: Toolbox/TextEdit/StyledTextEdit.a:2694-2700
;---------------------------------------------------------------------------------------------------
PtrToLine:
        LEA       teLines(A3),A0
        MOVE.L    A2,D0
        SUB.L     A0,D0
        ASR.L     #1,D0                         ; 2 bytes for each entry
        RTS

;---------------------------------------------------------------------------------------------------
; LineRect                                                                                  $015EF4
;
; Calculates the rectangle of a line. The left and right sides are at the start of its text. The
; routine continues into DoJust.
;
; In:    A2.L  entry of the line in teLines
;        A3.L  the TextEdit record
; Out:   teSelRect  the rectangle
; Uses:  D0, D1, D6, D7, A0, A1, and what the grafProcs of the port change, but not D2 and D4
; Name:  Apple, StyledTextEdit.a:2715
; Apple: Toolbox/TextEdit/StyledTextEdit.a:2715-2731
;---------------------------------------------------------------------------------------------------
LineRect:
        BSR.S     PtrToLine
        MOVE.W    D0,D1                         ; D1 = number of the line
        MOVEQ     #0,D0
        BSR.W     GetLineHites                  ; D0 = height of all lines before it
        LEA       teDestRect+8(A3),A0           ; the copy goes from the end to the start
        LEA       teSelRect+8(A3),A1
        MOVE.L    -(A0),-(A1)                   ; teSelRect = teDestRect
        MOVE.L    -(A0),-(A1)
        ADD.W     D0,(A1)                       ; A1 = teSelRect: top of the line
        MOVE.W    (A1),bottom(A1)
        MOVE.W    D1,D0
        BSR.W     GetHite                       ; D1 = height of the line
        ADD.W     D1,bottom(A1)

;---------------------------------------------------------------------------------------------------
; DoJust                                                                                    $015F1A
;
; Moves the left side of teSelRect to the start of the text of a line. The position is different for
; text at the left side, in the center, or at the right side.
;
; If teJust is 0, the routine uses TESysJust. This value is not 0 for a system with text from right
; to left. Thus such text is at the right side. There is no value for "always left". The Apple
; source of 1994 has one, teForceLeft.
;
; In:    A2.L  entry of the line in teLines
;        A3.L  the TextEdit record
;        A6    the frame of XDoText, or of StdEntry2 from iTEGetPoint
;        teSelRect+left  left side of teDestRect
; Out:   teSelRect  left side = right side = start of the text
; Uses:  D0, D1, D6, D7, A0, A1, and what the grafProcs of the port change, but not D2 and D4
; Name:  Apple, StyledTextEdit.a:2736
; Apple: Toolbox/TextEdit/StyledTextEdit.a:2736-2767
;---------------------------------------------------------------------------------------------------
DoJust:
        MOVE.W    teJust(A3),-(SP)
        BNE.S     DoJust.moveRight
        MOVE.W    TESysJust,(SP)                ; teJust is 0: the direction of the system
        BEQ.S     DoJust.LRFLow
DoJust.moveRight:
        BSR.W     LineWidth                     ; D0 = width of the text in the line
        MOVE.W    teDestRect+right(A3),D1
        SUB.W     teDestRect+left(A3),D1
        SUB.W     D0,D1                         ; D1 = free width
        SUBQ.W    #1,D1                         ; 1 pixel for the caret
        TST.W     (SP)                          ; negative: text at the right side
        BMI.S     DoJust.RLFlow
        ASR.W     #1,D1                         ; positive: center
DoJust.RLFlow:
        ADD.W     D1,teSelRect+left(A3)
DoJust.LRFLow:
        ADDQ.W    #1,teSelRect+left(A3)         ; space for the caret before the first character
        MOVE.W    teSelRect+left(A3),teSelRect+right(A3)
        MOVE.W    teSelRect+left(A3),teSaveJust(A6) ; no code in this ROM reads it
        ADDQ.L    #2,SP
        RTS

;---------------------------------------------------------------------------------------------------
; GetLineHites                                                                              $015F54
;
; Adds the heights of a number of lines. The sum of the table is only a word. If the lines have
; 65,536 pixels or more, it is too small.
;
; There is a fault for a TEStylNew record where the program sets one height for all lines
; (teLineHite not negative). GetHite and PtToLine use this height. This routine does not: it uses
; the table. Thus LineRect calculates an incorrect top for a line. The Apple source of 1994 has the
; test correct (StyledTextEdit.a:2797-2802).
;
; In:    A3.L  the TextEdit record
;        D0.W  number of the first line
;        D1.W  number of the line after the last one
; Out:   D0.L  height from the top of the first line to the top of the line in D1, in pixels
; Uses:  D0, A0
; Name:  Apple, StyledTextEdit.a:2790
; Apple: Toolbox/TextEdit/StyledTextEdit.a:2790-2827
;---------------------------------------------------------------------------------------------------
GetLineHites:
        MOVEM.L   D1-D2,-(SP)
        SUB.W     D0,D1                         ; D1 = number of lines
        BEQ.S     GetLineHites.multiply         ; 0 lines: the product is 0, D2 has no effect
        MOVE.W    teLineHite(A3),D2
        BMI.S     GetLineHites.table            ; negative: each line has its height
        TST.W     teSize(A3)
        BMI.S     GetLineHites.table            ; a TEStylNew record: see the fault above
GetLineHites.multiply:
        MULU.W    D1,D2                         ; all lines have the same height
        BRA.W     GetLineHites.done
GetLineHites.table:
        MOVEA.L   teStylesH(A3),A0
        MOVEA.L   (A0),A0
        MOVEA.L   lhTab(A0),A0
        MOVEA.L   (A0),A0
        LSL.W     #2,D0                         ; 4 bytes for each line
        ADDA.W    D0,A0
        MOVEQ     #0,D2
GetLineHites.nextLine:
        MOVE.W    (A0),D0
        ANDI.W    #$7FFF,D0                     ; bit 15 is a flag, see SetLineHite
        ADD.W     D0,D2
        ADDQ.W    #4,A0
        SUBQ.W    #1,D1
        BNE.S     GetLineHites.nextLine
GetLineHites.done:
        MOVE.L    D2,D0
        MOVEM.L   (SP)+,D1-D2
        RTS

;---------------------------------------------------------------------------------------------------
; GetHite                                                                                   $015F96
;
; Gives the height of a line.
;
; In:    A3.L  the TextEdit record
;        D0.W  number of the line
; Out:   D1.W  its height in pixels
; Uses:  D1, A0
; Apple: Toolbox/TextEdit/StyledTextEdit.a:2844-2862
;---------------------------------------------------------------------------------------------------
GetHite:
        MOVE.W    teLineHite(A3),D1
        BPL.S     GetHite.exit                  ; one height for all lines
        TST.W     teSize(A3)
        BPL.S     GetHite.exit                  ; a TENew record
        MOVEA.L   teStylesH(A3),A0
        MOVEA.L   (A0),A0
        MOVEA.L   lhTab(A0),A0
        MOVEA.L   (A0),A0
        MOVE.W    D0,D1
        LSL.W     #2,D1                         ; 4 bytes for each line
        MOVE.W    0(A0,D1.W),D1
        ANDI.W    #$7FFF,D1                     ; bit 15 is a flag, see SetLineHite
GetHite.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; LineWidth                                                                                 $015FBC
;
; Measures the text of a line, without the spaces at its end. It continues into MeasD6D7.
;
; In:    A2.L  entry of the line in teLines
;        A3.L  the TextEdit record
; Out:   D0.W  width in pixels
; Uses:  D0, D1, D6, D7, A0, A1, and what the grafProcs of the port change, but not D2 and D4
; Name:  Apple, StyledTextEdit.a:2880
; Apple: Toolbox/TextEdit/StyledTextEdit.a:2880-2882
;---------------------------------------------------------------------------------------------------
LineWidth:
        MOVE.W    (A2),D6                       ; start of the line
        MOVE.W    nextLnStart(A2),D7

;---------------------------------------------------------------------------------------------------
; MeasD6D7                                                                                  $015FC2
;
; Calls the procedure in TETrimMeasure. Other software can replace it. XTrimMeasure is the procedure
; of this ROM.
;
; In:    A3.L  the TextEdit record
;        D6.W  start of the text
;        D7.W  end of the text
; Out:   D0.W  width in pixels
; Uses:  D0, D1, D7, A0, A1, and what the grafProcs of the port change, but not D2, D4 and D6
; Name:  Apple, StyledTextEdit.a:2884
; Apple: Toolbox/TextEdit/StyledTextEdit.a:2884-2886
;---------------------------------------------------------------------------------------------------
MeasD6D7:
        MOVE.L    TETrimMeasure,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; XTrimMeasure                                                                              $015FC8
;
; Measures a text, but not the spaces at its end. All characters from 0 to $20 are spaces here, also
; a carriage return. DoJust uses the width to put a line in the center or at the right side.
;
; If the text has only spaces, the routine measures the first one. It then continues into MeasureIt.
;
; In:    A3.L  the TextEdit record
;        D6.W  start of the text
;        D7.W  end of the text
; Out:   D0.W  width in pixels
;        D7.W  end of the text without the spaces
; Uses:  D0, D1, D7, A0, A1, and what the grafProcs of the port change, but not D2, D4 and D6
; Apple: Toolbox/TextEdit/StyledTextEdit.a:2888-2905
;---------------------------------------------------------------------------------------------------
XTrimMeasure:
        CMP.W     teLength(A3),D6
        BEQ.W     zeroExit                      ; at the end of all text: width 0
        CMP.W     D6,D7
        BLS.W     zeroExit                      ; no text: width 0
        MOVEA.L   teTextH(A3),A0
        MOVEA.L   (A0),A0
XTrimMeasure.TrimLoop:
        SUBQ.W    #1,D7
        CMP.W     D6,D7
        BEQ.S     XTrimMeasure.measure          ; only the first character stays
        CMPI.B    #$20,0(A0,D7.W)               ; a space or a control character
        BLS.S     XTrimMeasure.TrimLoop
XTrimMeasure.measure:
        ADDQ.W    #1,D7                         ; D7 = after the last character that is not a space

;---------------------------------------------------------------------------------------------------
; MeasureIt                                                                                 $015FEC
;
; Measures a range of text. For a TEStylNew record, it measures one StyleRun after the other and
; adds the widths. The range can have text from more than one line.
;
; In:    A3.L  the TextEdit record
;        D6.W  start of the range
;        D7.W  end of the range
; Out:   D0.W  width in pixels
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change, but not D2, D4 and D6
; Apple: Toolbox/TextEdit/StyledTextEdit.a:2923-2974
;---------------------------------------------------------------------------------------------------
MeasureIt:
        CMP.W     D6,D7
        BLS.W     zeroExit                      ; no text: width 0
        MOVEM.L   D2/D4/D6,-(SP)
        ; The operand is $0000FFFF, the data of the first instruction in DefWordBrk.
        AND.L     DefWordBrk+2(PC),D6           ; high word = 0
        TST.W     teSize(A3)
        BMI.S     MeasureIt.styled
        MOVE.W    D7,D0                         ; a TENew record: one part
        BSR.W     GetWidth
        MOVE.W    D1,D0
        BRA.S     MeasureIt.exit
MeasureIt.styled:
        MOVEQ     #0,D4                         ; D4 = total width
        MOVE.W    D6,D0
        BSR.W     GetCurStyle                   ; A0 = StyleRun at the start of the range
        MOVE.W    D7,D1
        BSR.W     GetNumStyles                  ; number of StyleRuns in the range
        MOVE.W    D0,D2
MeasureIt.nextRun:
        BSR.W     SetStyle                      ; the port gets the font of the StyleRun
        ADDQ.W    #stStartSize,A0
        MOVE.W    (A0),D0                       ; end of this StyleRun = start of the next
        CMP.W     D0,D7
        BCC.S     MeasureIt.measure
        MOVE.W    D7,D0                         ; the range ends in this StyleRun
MeasureIt.measure:
        MOVE.W    D2,-(SP)                      ; GetWidth changes D2
        BSR.W     GetWidth
        ADD.W     D1,D4
        MOVE.W    (SP)+,D2
        MOVE.W    (A0),D6                       ; the next part starts here
        SUBQ.W    #1,D2
        BNE.S     MeasureIt.nextRun
        MOVE.W    D4,D0
MeasureIt.exit:
        MOVEM.L   (SP)+,D2/D4/D6
        RTS
zeroExit:
        MOVEQ     #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; GetWidth                                                                                  $016044
;
; Measures a part of the text, for the 2 measure routines of TextEdit. For a TEStylNew record, A0 is
; an address in the styles block, and the measurement can move this block. Thus the routine keeps an
; offset during the call, and gives the new address back.
;
; Name:  Apple, StyledTextEdit.a:2977
; In:    A3.L  the TextEdit record
;        A0.L  for a TEStylNew record, an address in the styles block
;        D0.W  end of the part, an offset in the text
;        D6.W  start of the part
; Out:   D1.W  width in pixels
;        A0.L  the same place in the styles block
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/TextEdit/StyledTextEdit.a:2977-3006
;---------------------------------------------------------------------------------------------------
GetWidth:
        TST.W     teSize(A3)
        BPL.S     GetWidth.Unstyled             ; a TENew record: A0 is not in a block
        MOVEA.L   teStylesH(A3),A1
        MOVEA.L   (A1),A1
        SUBA.L    A1,A0                         ; the offset in the block
GetWidth.Unstyled:
        MOVE.L    A0,-(SP)                      ; an offset, or the address if the record has no styles
        MOVEA.L   teTextH(A3),A0
        MOVEA.L   (A0),A0
        MOVE.W    D6,D1                         ; the offset of the first character
        SUB.W     D1,D0                         ; number of characters
        MOVEQ     #0,D2                         ; no extra width
        BSR.W     Char2Pixel
        MOVEA.L   (SP)+,A0                      ; the offset from the start
        TST.W     teSize(A3)
        BPL.S     GetWidth.exit
        MOVEA.L   teStylesH(A3),A1
        MOVEA.L   (A1),A1
        ADDA.L    A1,A0                         ; the address again
GetWidth.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; Char2Pixel                                                                                $016076
;
; Calls the procedure in JChar2Pixel, which measures a text. Other software can replace it.
; VCHAR2PIXEL is the procedure of this ROM.
;
; In:    A0.L  address of the text
;        D0.W  number of characters
;        D1.W  offset of the first character
;        D2.L  0, not used in this ROM
; Out:   D1.W  width in pixels
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Name:  Apple, StyledTextEdit.a:3025
; Apple: Toolbox/TextEdit/StyledTextEdit.a:3025-3027
;---------------------------------------------------------------------------------------------------
Char2Pixel:
        MOVE.L    JChar2Pixel,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; VCHAR2PIXEL                                                                               $01607C
;
; Measures a text in the font of the port, with _TextWidth.
;
; In:    A0.L  address of the text
;        D0.W  number of characters
;        D1.W  offset of the first character
; Out:   D1.W  width in pixels
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/TextEdit/StyledTextEdit.a:3029-3037
;---------------------------------------------------------------------------------------------------
VCHAR2PIXEL:
        SUBQ.W    #2,SP                         ; space for the result
        MOVE.L    A0,-(SP)
        MOVE.W    D1,-(SP)
        MOVE.W    D0,-(SP)
        _TextWidth                              ; TextWidth(textBuf, firstByte, byteCount)
        MOVE.W    (SP)+,D1
        RTS

;---------------------------------------------------------------------------------------------------
; RangeRect                                                                                 $01608A
;
; Sets the left and right sides of teSelRect for a range in one line. It adds the widths of the text
; before the 2 ends of the range. For a full line it makes only one measurement.
;
; In:    A2.L  entry of the line in teLines
;        A3.L  the TextEdit record
;        A6    the frame of XDoText
;        D3.W  start of the range
;        D4.W  end of the range
;        teSelRect  the line, left side = right side = start of the text
; Out:   teSelRect  the rectangle of the range
;        teSaveLeft(A6).W  its left side
; Uses:  D0-D2, D6, D7, A0, A1, and what the grafProcs of the port change
; Name:  Apple, StyledTextEdit.a:3050
; Apple: Toolbox/TextEdit/StyledTextEdit.a:3050-3102
;---------------------------------------------------------------------------------------------------
RangeRect:
        CMP.W     (A2),D3
        BHI.S     RangeRect.partOfLine
        CMP.W     nextLnStart(A2),D4
        BCS.S     RangeRect.partOfLine
        MOVE.W    (A2),D6                       ; start of the line
        MOVE.W    D4,D7
        BSR.W     MeasureIt                     ; the full line
        ADD.W     D0,teSelRect+right(A3)
        BRA.S     RangeRect.done
RangeRect.partOfLine:
        MOVE.W    D3,D7                         ; text before the range
        BSR.W     DoMeasure
        ADD.W     D0,teSelRect+left(A3)
        MOVE.W    D4,D7                         ; text before the end of the range
        BSR.W     DoMeasure
        ADD.W     D0,teSelRect+right(A3)
RangeRect.done:
        LEA       teSelRect(A3),A1
        MOVE.W    left(A1),teSaveLeft(A6)
        ; The next instructions have no use in this ROM. Programs can find the left side in the low
        ; memory, and the pen at the right end of the range. The Apple source gives compatibility as
        ; the reason (StyledTextEdit.a:3076-3082).
        MOVE.W    left(A1),TempRect
        ; For a TENew record, the pen goes to the base line of the text, as in the ROM before the
        ; Macintosh Plus. For a TEStylNew record, it goes to the bottom of the line.
        MOVE.L    botRight(A1),-(SP)
        TST.W     teSize(A3)
        BMI.S     RangeRect.movePen             ; a TEStylNew record
        MOVE.W    teLineHite(A3),D0
        SUB.W     teAscent(A3),D0               ; the distance from the base line to the bottom
        SUB.W     D0,(SP)
RangeRect.movePen:
        _MoveTo
        RTS

;---------------------------------------------------------------------------------------------------
; DoMeasure                                                                                 $0160DE
;
; Measures the distance on the screen from the left end of a line to a text offset. For text from
; left to right, this is the width of the text before the offset. For text from right to left, the
; StyleRuns are in the opposite sequence. The routine then starts with the last StyleRun of the
; line, and goes back to the StyleRun that contains the offset.
;
; In:    A2.L  entry of the line in teLines
;        A3.L  the TextEdit record
;        D7.W  the text offset
; Out:   D0.W  the distance in pixels
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change, but not D3, D5 and D6
; Apple: Toolbox/TextEdit/StyledTextEdit.a:3117-3170
;---------------------------------------------------------------------------------------------------
DoMeasure:
        MOVEM.L   D3/D5-D6,-(SP)
        MOVEQ     #0,D5                         ; D5 = total width
        MOVE.W    (A2),D6                       ; start of the line
        CMP.W     D6,D7
        BCS.S     DoMeasure.exit                ; the offset is before the line
        TST.W     teSize(A3)
        BPL.S     DoMeasure.lastPart            ; a TENew record
        TST.W     TESysJust
        BEQ.S     DoMeasure.lastPart            ; left to right
        MOVE.W    D6,D3                         ; D3 = start of the line
        MOVE.W    (A2),D0
        MOVE.W    nextLnStart(A2),D1
        BSR.W     Get1stStyle                   ; A0 = the last StyleRun of the line
        MOVE.W    D7,D0
DoMeasure.nextRun:
        MOVE.W    (A0),D6                       ; D6 = start of this StyleRun
        CMP.W     D6,D3
        BLS.S     DoMeasure.startOK
        MOVE.W    D3,D6                         ; it starts before the line
DoMeasure.startOK:
        CMP.W     D6,D7
        BCS.S     DoMeasure.fullRun             ; the offset is before this StyleRun
        MOVE.W    D7,D0
        CMP.W     stStartSize(A0),D7
        BLS.S     DoMeasure.lastPart            ; the offset is in this StyleRun
DoMeasure.fullRun:
        MOVE.W    stStartSize(A0),D0            ; end of the StyleRun
        CMP.W     nextLnStart(A2),D0
        BLS.S     DoMeasure.endOK
        MOVE.W    nextLnStart(A2),D0            ; it ends after the line
DoMeasure.endOK:
        MOVE.W    D0,-(SP)                      ; the call changes D0
        BSR.W     SetStyle                      ; the port gets the font of the StyleRun
        MOVE.W    (SP)+,D0
        BSR.W     GetWidth
        ADD.W     D1,D5
        SUBQ.L    #stStartSize,A0               ; the StyleRun before this one
        BRA.S     DoMeasure.nextRun
DoMeasure.lastPart:
        BSR.W     MeasureIt                     ; from the start of the line or StyleRun to the offset
        ADD.W     D0,D5
DoMeasure.exit:
        MOVE.W    D5,D0
        MOVEM.L   (SP)+,D3/D5-D6
        RTS

;---------------------------------------------------------------------------------------------------
; PinDisplay                                                                                $016146
;
; Cuts a range to the lines that are in teViewRect. It continues into PinA0Rect. This makes the work
; shorter: the routines then measure only visible text.
;
; In:    A3.L  the TextEdit record
;        D3.W  start of the range
;        D4.W  end of the range
; Out:   D3.W, D4.W  the range in the visible lines
; Uses:  D0, D1, D3, D4, A0
; Name:  Apple, StyledTextEdit.a:3183
; Apple: Toolbox/TextEdit/StyledTextEdit.a:3183-3184
;---------------------------------------------------------------------------------------------------
PinDisplay:
        LEA       teViewRect(A3),A0

;---------------------------------------------------------------------------------------------------
; PinA0Rect                                                                                 $01614A
;
; Cuts a range to the lines that are in a rectangle.
;
; In:    A0.L  address of the rectangle
;        A3.L  the TextEdit record
;        D3.W  start of the range
;        D4.W  end of the range
; Out:   D3.W, D4.W  the range in the lines of the rectangle. Equal without text, but see .bottom.
; Uses:  D0, D1, D3, D4
; Apple: Toolbox/TextEdit/StyledTextEdit.a:3185-3220
;---------------------------------------------------------------------------------------------------
PinA0Rect:
        MOVE.W    (A0),D0                       ; top of the rectangle
        BSR.S     PtToLine                      ; D0 = number of the line there
        BGE.S     PinA0Rect.noText              ; below the last line
        ADD.W     D0,D0                         ; 2 bytes for each entry in teLines
        BLT.S     PinA0Rect.bottom              ; above the first line
        CMP.W     teLines(A3,D0.W),D3
        BCC.S     PinA0Rect.startOK
        MOVE.W    teLines(A3,D0.W),D3           ; not before the first visible line
PinA0Rect.startOK:
        CMP.W     teLines(A3,D0.W),D4
        BCC.S     PinA0Rect.bottom
        MOVE.W    teLines(A3,D0.W),D4
PinA0Rect.bottom:
        MOVE.W    bottom(A0),D0
        SUBQ.W    #1,D0                         ; the last pixel in the rectangle
        BSR.S     PtToLine
        ADDQ.W    #1,D0                         ; the line after the last visible line
        CMP.W     teNLines(A3),D0
        ; BHI has no sign. If the rectangle ends 2 lines or more above the text, D0 is negative.
        ; Then the branch also goes, and the range does not change. This is possible only if all
        ; lines have the same height, because the table in PtToLine gives no negative number.
        BHI.S     PinA0Rect.exit                ; the text ends in the rectangle
        ADD.W     D0,D0
        CMP.W     teLines(A3,D0.W),D3
        BCS.S     PinA0Rect.checkEnd
        MOVE.W    teLines(A3,D0.W),D3
PinA0Rect.checkEnd:
        CMP.W     teLines(A3,D0.W),D4
        BCS.S     PinA0Rect.exit
        MOVE.W    teLines(A3,D0.W),D4           ; not after the last visible line
PinA0Rect.exit:
        RTS
PinA0Rect.noText:
        MOVE.W    D3,D4                         ; an empty range
        RTS

;---------------------------------------------------------------------------------------------------
; PtToLine                                                                                  $016194
;
; Finds the line at a vertical position. If all lines have the same height, this is a division. If
; not, the routine adds the heights in the table until the sum is more than the distance.
;
; If there is no text, D0 is not a line number but the distance in pixels. The flags are correct for
; it also.
;
; In:    A3.L  the TextEdit record
;        D0.W  the vertical position, in the coordinates of the port
; Out:   D0.W  number of the line, and teNLines or more below the text. Above the text it is
;              negative or 0 if all lines have the same height. If the heights are different, it is
;              0. This is an error: the up arrow in the first line then does not go to the start of
;              the text.
;        flags  the result of the comparison of D0 with teNLines: BGE = below the text
; Uses:  D0, D1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:3237-3281
;---------------------------------------------------------------------------------------------------
PtToLine:
        MOVEM.L   D2/D6-A0,-(SP)
        SUB.W     (A3),D0                       ; distance from the top of teDestRect
        EXT.L     D0
        MOVE.W    teNLines(A3),D7
        BEQ.S     PtToLine.done                 ; no text
        MOVE.W    teLineHite(A3),D1
        TST.W     teSize(A3)
        BPL.S     PtToLine.divide               ; a TENew record
        TST.W     D1
        BMI.S     PtToLine.table                ; negative: each line has its height
PtToLine.divide:
        DIVS.W    D1,D0
        BRA.S     PtToLine.done
PtToLine.table:
        MOVEA.L   teStylesH(A3),A0
        MOVEA.L   (A0),A0
        MOVEA.L   lhTab(A0),A0
        MOVEA.L   (A0),A0
        MOVEQ     #0,D1                         ; D1 = sum of the heights
        MOVE.W    D7,D2                         ; D2 = number of lines to examine
PtToLine.nextLine:
        MOVE.W    (A0),D6
        ANDI.W    #$7FFF,D6                     ; bit 15 is a flag, see SetLineHite
        ADD.W     D6,D1
        ADDQ.W    #4,A0                         ; 4 bytes for each line
        CMP.W     D1,D0
        BLT.S     PtToLine.found                ; the position is in this line
        SUBQ.W    #1,D2
        BNE.S     PtToLine.nextLine
PtToLine.found:
        MOVE.W    D7,D0
        SUB.W     D2,D0                         ; D0 = number of the line, or teNLines if not found
PtToLine.done:
        CMP.W     D7,D0                         ; the MOVEM does not change the flags
        MOVEM.L   (SP)+,D2/D6-A0
        RTS

;---------------------------------------------------------------------------------------------------
; InvertHook                                                                                $0161E2
;
; Shows or removes the highlight: it inverts teSelRect. Without a procedure of the program in
; teHiHook, the highlight has the highlight color of the system. For the caret, DrawIt calls
; CaretHook, which does not use this color.
;
; The routine does not test D0. It uses the flags of the MOVE in the caller that gets the hook. BSR
; and PEA do not change them.
;
; In:    A3.L  the TextEdit record
;        D0.L  address of the procedure, or 0
;        Z     set: no procedure
;        teSelRect  the rectangle
; Out:   none
; Uses:  D0-D2, A0, A1, and what teHiHook, teCarHook and the grafProcs of the port change
; Name:  Apple, StyledTextEdit.a:3298
; Apple: Toolbox/TextEdit/StyledTextEdit.a:3298-3335
;---------------------------------------------------------------------------------------------------
InvertHook:
        PEA       teSelRect(A3)                 ; the argument for both ways
        BNE.S     InvertHook.hook               ; there is a procedure
        LEA       HiliteMode,A0
        BCLR      #7,(A0)                       ; bit 7 = 0: the next _InverRect uses the highlight color
        BRA.S     defHilite
InvertHook.hook:
        MOVEA.L   D0,A0
        JMP       (A0)                          ; the procedure of the program. It removes the argument.
defHilite:
        _InverRect
        RTS

;---------------------------------------------------------------------------------------------------
; CaretHook                                                                                 $0161FA
;
; Shows or removes the caret: it inverts teSelRect. If the program has its own procedure for this in
; teCarHook, the routine jumps to that procedure. The highlight has InvertHook, a copy of this code,
; because the caret does not use the highlight color.
;
; The routine does not test D0. It uses the flags of the MOVE in the caller that gets the hook. BSR
; and PEA do not change them.
;
; In:    A3.L  the TextEdit record
;        D0.L  address of the procedure, or 0
;        Z     set: no procedure
;        teSelRect  the rectangle
; Out:   none
; Uses:  D0-D2, A0, A1, and what teCarHook and the grafProcs of the port change
; Name:  Apple, StyledTextEdit.a:3343
; Apple: Toolbox/TextEdit/StyledTextEdit.a:3343-3348
;---------------------------------------------------------------------------------------------------
CaretHook:
        PEA       teSelRect(A3)                 ; the argument for both ways
        BEQ.S     defHilite
        MOVEA.L   D0,A0
        JMP       (A0)                          ; the procedure of the program. It removes the argument.

;---------------------------------------------------------------------------------------------------
; StdEntry_TEXTEDIT                                                                         $016204
;
; Starts most TextEdit routines. It continues into StdEntry2 with D0 = 0: the handle is the last
; argument.
;
; In:    as for StdEntry2
; Out:   as for StdEntry2
; Uses:  D0-D3, A0-A4, A6. The values of the caller are on the stack.
; Name:  Apple, StyledTextEdit.a:3357 (StdEntry)
; Apple: Toolbox/TextEdit/StyledTextEdit.a:3357-3358
;---------------------------------------------------------------------------------------------------
StdEntry_TEXTEDIT:
        MOVEQ     #0,D0

;---------------------------------------------------------------------------------------------------
; StdEntry2                                                                                 $016206
;
; Prepares the work of a TextEdit routine. It makes a stack frame, saves the registers, and locks
; the record and its text. It sets the port of the record, cuts the clip region of this port to
; teViewRect, and corrects the selection. The routines at StdExit_TEXTEDIT and StdExit2 put all of
; this back, but not the text mode (txMode) and the selection.
;
; The frame stays on the stack after the return, thus the routine moves its return address. A call
; through TEDispatch has a selector word above the return address of the trap. The routine then also
; finds the address of the selected routine. It does not examine the selector: a number after the
; end of the table gives a jump to an unknown address.
;
; For a TENew record, the routine writes the font of the record into the port, and only then saves
; the font of the port. Thus the exit does not put back the font that the port had. The port keeps
; the font of the record.
;
; In:    D0.W  0 = usual call, 1 = call through TEDispatch
;        4(SP)  return address of the trap, then the arguments
; Out:   A2.L  address of the argument before the handle
;        A3.L  address of the TextEdit record
;        A4.L  its handle
;        A6    the frame: saveHandle to saveColor
;        D0.L  the selection: start in the high word, end in the low word
;        D3.L  for TEDispatch: address of the selected routine, also in A0. If not: 0.
; Uses:  D0-D3, A0-A4, A6. The values of the caller are on the stack.
; Name:  Apple, StyledTextEdit.a:3359
; Apple: Toolbox/TextEdit/StyledTextEdit.a:3359-3452
;---------------------------------------------------------------------------------------------------
StdEntry2:
        MOVEA.L   (SP)+,A0                      ; the return address
        LINK.W    A6,#stdLink
        MOVEM.L   D2-D7/A2-A4,-(SP)
        MOVE.L    A0,-(SP)
        TST.W     D0
        BEQ.S     StdEntry2.NotStyleTrap
        ; A call through TEDispatch. Entry n of the table is the offset of routine n from the start
        ; of the table.
        MOVE.W    inHandle(A6),D0               ; the selector
        LEA       TEXTEDIT(PC),A0               ; the start of the table of TEDispatch
        ADD.W     D0,D0                         ; 2 bytes for each entry
        MOVE.W    0(A0,D0.W),D0
        LEA       0(A0,D0.W),A0
        MOVE.L    A0,D3                         ; D3 = address of the selected routine
        MOVEA.L   inHandle+2(A6),A4             ; the handle is after the selector
        BRA.S     StdEntry2.StyleTrap
StdEntry2.NotStyleTrap:
        MOVEQ     #0,D3                         ; no routine
        MOVEA.L   inHandle(A6),A4
StdEntry2.StyleTrap:
        MOVEA.L   A4,A0
        _HGetState
        MOVE.B    D0,saveHandle(A6)             ; flags of the handle for the exit
        PEA       savePort(A6)
        _GetPort
        MOVEA.L   A4,A0
        _HLock                                  ; MyNewHandle and InsertRecal unlock it for a time
        MOVEA.L   (A4),A3                       ; A3 = the record
        MOVEA.L   teGrafPort(A3),A2
        MOVE.L    A2,-(SP)
        _SetPort
        SUBQ.W    #4,SP
        _NewRgn
        MOVE.L    (SP),saveClip(A6)             ; keeps the clip region of the program
        MOVE.L    (SP),-(SP)                    ; one copy for GetClip, one stays for SectRgn
        _GetClip
        PEA       teViewRect(A3)
        _ClipRect                               ; makes a new clip region for the port
        MOVE.L    clipRgn(A2),-(SP)             ; second source
        MOVE.L    (SP),-(SP)                    ; destination: the same region
        _SectRgn                                ; clip region = teViewRect and the saved region
        MOVEA.L   teGrafPort(A3),A0
        ; For a TENew record, the port gets the font, the face, the mode and the size of the record.
        TST.W     teSize(A3)
        BMI.S     StdEntry2.DontSet             ; a TEStylNew record: each StyleRun sets its font
        MOVE.L    teFont(A3),txFont(A0)         ; font and face
        MOVE.L    teMode(A3),txMode(A0)         ; mode and size
        ; This is a bug: the save comes after the 2 writes above. For a TENew record the exit thus
        ; puts the font of the record into the port. The program does not get its font again.
StdEntry2.DontSet:
        MOVE.W    txFont(A0),saveFont(A6)
        MOVE.W    txFace(A0),saveFace(A6)
        MOVE.W    txSize(A0),saveSize(A6)
        PEA       saveColor(A6)
        MOVE.W    teMode(A3),txMode(A0)         ; the mode, also for a TEStylNew record: a StyleRun has no mode
        _GetForeColor
        MOVEA.L   teTextH(A3),A0
        _HGetState
        MOVE.B    D0,saveTH(A6)                 ; flags of the text handle for the exit
        _HLock
        _GetHandleSize
        MOVE.W    D0,teLength(A3)               ; the program can change the text directly, thus read its size again

;---------------------------------------------------------------------------------------------------
; CleanUpSel                                                                                $0162B2
;
; Makes the selection correct: not after the end of the text, and the start not after the end. It is
; the last part of StdEntry2. TESetSelect also calls it, but does not use the results in A0 and
; A2.
;
; In:    A3.L  the TextEdit record
;        A6    the frame of StdEntry2
;        D3.L  address of a selected routine, or 0
; Out:   A0.L  D3, if it is not 0
;        A2.L  address of the argument before the handle
;        D0.L  the selection: start in the high word, end in the low word
; Uses:  D0, D1, A0, A2
; Apple: Toolbox/TextEdit/StyledTextEdit.a:3456-3482
;---------------------------------------------------------------------------------------------------
CleanUpSel:
        MOVE.W    teLength(A3),D0
        MOVE.W    teSelEnd(A3),D1
        SUB.W     D0,D1
        BLS.S     CleanUpSel.okSelEnd
        MOVE.W    D0,teSelEnd(A3)               ; end = text length
CleanUpSel.okSelEnd:
        MOVE.W    teSelStart(A3),D1
        SUB.W     teSelEnd(A3),D1
        BLS.S     CleanUpSel.okSelStart
        SUB.W     D1,teSelStart(A3)             ; start = end
CleanUpSel.okSelStart:
        BSR.S     SelSort
        TST.L     D3
        BEQ.S     CleanUpSel.usual              ; not a call through TEDispatch
        MOVEA.L   D3,A0
        LEA       inHandle+6(A6),A2             ; after the selector and the handle
        BRA.S     CleanUpSel.endEntry
CleanUpSel.usual:
        LEA       inHandle+4(A6),A2
CleanUpSel.endEntry:
        RTS

;---------------------------------------------------------------------------------------------------
; TEDISPATCH                                                                                $0162E4
;
; Starts the newer TextEdit routines, most of them for styles. They use one trap with a selector
; word. StdEntry2 finds the routine in the table TEXTEDIT, and this routine jumps to it.
;
; PROCEDURE TEDispatch(...; hTE: TEHandle; selector: INTEGER)
;
; In:    4(SP).W  selector
;        6(SP).L  the TextEdit record
; Out:   as for the selected routine
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:3500-3503
;---------------------------------------------------------------------------------------------------
TEDISPATCH:
        MOVEQ     #1,D0                         ; there is a selector
        BSR.W     StdEntry2
teDispJump:
        JMP       (A0)                          ; the routine ends with StdExit2

;---------------------------------------------------------------------------------------------------
; SelSort                                                                                   $0162EC
;
; Puts the 2 ends of the selection in order.
;
; In:    A3.L  the TextEdit record
; Out:   D0.L  the selection: start in the high word, end in the low word
;        A2.L  address of teSelStart
; Uses:  D0, A2
; Apple: Toolbox/TextEdit/StyledTextEdit.a:3557-3564
;---------------------------------------------------------------------------------------------------
SelSort:
        LEA       teSelStart(A3),A2
        MOVE.L    (A2),D0                       ; start and end
        CMP.W     (A2),D0
        BCC.S     SelSort.exit
        SWAP      D0                            ; interchange them
        MOVE.L    D0,(A2)
SelSort.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; TECopy                                                                                    $0162FC
;
; Copies the selected text into the TextEdit scrap. For a TEStylNew record, it also clears the desk
; scrap and puts 'TEXT' there, and 'styl' with the styles if the selection is not empty.
;
; A TENew record does not change the desk scrap. The Apple source gives the cause: a program can use
; that scrap for its Undo command.
;
; There is a fault for a TEStylNew record. CopyStyle makes a new block, and then the TextEdit record
; can move. A3 gets the new address. But A2 has the address of teSelStart in the initial position.
; Thus the start of the text for the desk scrap can be incorrect. The source of 1994 calculates A2
; again (StyledTextEdit.a:3606-3608).
;
; PROCEDURE TECopy(hTE: TEHandle)
;
; In:    4(SP).L  the TextEdit record
; Out:   TEScrpHandle, TEScrpLength  the copy
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:3573-3620
;---------------------------------------------------------------------------------------------------
TECopy:
        BSR.W     StdEntry_TEXTEDIT
        BSR.S     SelSort
        SUB.W     (A2),D0                       ; length = end - start
        MOVE.W    D0,TEScrpLength
        MOVEA.L   teTextH(A3),A0
        MOVEA.L   (A0),A0
        MOVEQ     #0,D0
        MOVE.W    (A2),D0                       ; start of the selection
        ADDA.L    D0,A0
        MOVEA.L   TEScrpHandle,A1
        MOVE.W    TEScrpLength,D0
        _PtrToXHand                             ; replaces the data of the scrap. The routine does not examine the result.
        TST.W     teSize(A3)
        BPL.S     goEpilog4                     ; a TENew record: go to the exit
        ; A TEStylNew record. Write the styles and the text to the desk scrap.
        SUBQ.W    #4,SP                         ; space for the result
        _ZeroScrap
        ADDQ.L    #4,SP                         ; the routine ignores the result
        BSR.S     SelSort
        BSR.W     CopyStyle                     ; writes 'styl'
        MOVEA.L   teTextH(A3),A0
        MOVEA.L   (A0),A0
        MOVEQ     #0,D0
        MOVE.W    (A2),D0                       ; start of the selection, see the fault above
        ADDA.W    D0,A0                         ; a sign extension: correct only for offsets below 32768
        SUBQ.W    #4,SP                         ; space for the result
        MOVE.W    TEScrpLength,D0
        MOVE.L    D0,-(SP)
        MOVE.L    #'TEXT',-(SP)
        MOVE.L    A0,-(SP)
        _PutScrap                               ; PutScrap(length, theType, source)
        ADDQ.L    #4,SP
goEpilog4:
        BRA.W     epilog4                       ; 4 bytes of arguments

;---------------------------------------------------------------------------------------------------
; CopyStyle                                                                                 $016354
;
; Writes the styles of the selected text to the desk scrap as 'styl' data.
;
; The routine changes A4, but it saves A5 and not A4. A5 does not change here. This does no damage,
; because the exit of TECopy gets A4 from the frame.
;
; In:    D0.L  the selection: start in the high word, end in the low word
;        A3.L, A4.L  the TextEdit record and its handle
; Out:   A3.L  the address of the record, which can move
;        A4  changed
; Uses:  D1, D6, D7, A0, A1, A3, A4. D6 and D7 change only if ZeroScrap gives an error in FailSafe
; Name:  Apple, StyledTextEdit.a:3637
; Apple: Toolbox/TextEdit/StyledTextEdit.a:3637-3727
;---------------------------------------------------------------------------------------------------
CopyStyle:
        MOVEM.L   D0/D2-D5/A2/A5,-(SP)
        MOVE.W    D0,D1                         ; D1 = end
        SWAP      D0                            ; D0 = start
        CMP.W     D0,D1
        BEQ.S     CopyStyle.exit                ; no text selected
        BSR.S     CopyGuts                      ; A4 = a new block with the 'styl' data, D4 = its size
        MOVEA.L   A4,A0
        _HLock                                  ; the scrap gets an address in the block
        SUBQ.L    #4,SP                         ; space for the result
        MOVE.L    D4,-(SP)
        MOVE.L    #'styl',-(SP)
        MOVE.L    (A4),-(SP)
        _PutScrap                               ; PutScrap(length, theType, source)
        ADDQ.L    #4,SP
        MOVEA.L   A4,A0                         ; the scrap has its copy
        _DisposHandle
CopyStyle.exit:
        MOVEM.L   (SP)+,D0/D2-D5/A2/A5
        RTS

;---------------------------------------------------------------------------------------------------
; CopyGuts                                                                                  $016380
;
; Makes a block with the styles of a part of the text, in the format of the 'styl' data: a word with
; the number of StyleRuns, and then 20 bytes for each one. These are the offset in the copied text,
; height, ascent, font, face, size and color. CopyStyle and GetStylScrap use it.
;
; Name:  Apple, StyledTextEdit.a:3684
; In:    D0.W  start of the part
;        D1.W  end of the part
;        A3.L, A4.L  the TextEdit record and its handle
; Out:   A4.L  handle of the block
;        D4.L  its size
;        A3.L  the address of the record, which can move
; Uses:  D0, D2, D4, D5, A0-A4
; Apple: Toolbox/TextEdit/StyledTextEdit.a:3684-3727
;---------------------------------------------------------------------------------------------------
CopyGuts:
        MOVE.W    D0,D5                         ; D5 = start
        BSR.W     GetCurStyle
        BSR.W     GetNumStyles                  ; D0 = number of StyleRuns in the selection
        MOVE.W    D0,D2
        MULU.W    #scrpRecSize,D0
        ADDQ.L    #2,D0                         ; and the word with the number
        MOVE.L    D0,D4                         ; D4 = size of the data
        BSR.W     MyNewHandle
        MOVEA.L   A0,A4                         ; A4 = the new block
        MOVEA.L   (A0),A0
        MOVE.W    D2,(A0)                       ; scrpNStyles
        LEA       scrpStyleTab(A0),A1           ; A1 = the first scrap record
        MOVE.W    D5,D0                         ; find the StyleRun again: the memory can have moved
        BSR.W     GetCurStyle
        MOVEA.L   A0,A2                         ; A2 = the StyleRun
        ; For each StyleRun: copy its style without the count, and then put the offset before it.
CopyGuts.nextRun:
        ADDQ.L    #4,A1                         ; space for scrpStartChar
        MOVE.W    styleIndex(A2),D0
        BSR.W     GetStyle                      ; A0 = the style in styleTab
        ADDQ.L    #stHeight,A0                  ; not stCount
        MOVEQ     #stRecSize-stHeight,D0
        _BlockMove
        MOVEQ     #0,D0
        MOVE.W    (A2),D0                       ; startChar
        SUB.W     D5,D0                         ; offset in the copied text
        BCC.S     CopyGuts.offsetOK
        MOVEQ     #0,D0                         ; the StyleRun starts before the selection
CopyGuts.offsetOK:
        MOVE.L    D0,-(A1)                      ; scrpStartChar
        ADDA.W    #scrpRecSize,A1               ; the next scrap record
        ADDQ.L    #stStartSize,A2
        SUBQ.W    #1,D2
        BNE.S     CopyGuts.nextRun
        RTS

;---------------------------------------------------------------------------------------------------
; TECut                                                                                     $0163D2
;
; Copies the selected text to the scrap, and then removes it from the record. It calls the 2 traps,
; thus a patch of these traps has an effect here also.
;
; PROCEDURE TECut(hTE: TEHandle)
;
; In:    4(SP).L  the TextEdit record
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:3735-3743
;---------------------------------------------------------------------------------------------------
TECut:
        BSR.W     StdEntry_TEXTEDIT
        MOVE.L    A4,-(SP)
        _TECopy
        MOVE.L    A4,-(SP)
        _TEDelete
        BRA.W     goEpilog4

;---------------------------------------------------------------------------------------------------
; TEDELETE                                                                                  $0163E2
;
; Removes the selected text and draws the changed part again. The scrap does not change.
;
; PROCEDURE TEDelete(hTE: TEHandle)
;
; In:    4(SP).L  the TextEdit record
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:3750-3762
;---------------------------------------------------------------------------------------------------
TEDELETE:
        BSR.W     StdEntry_TEXTEDIT
        BSR.W     HideCaret
        BSR.S     DelGuts                       ; D7 = number of characters that go
        BSR.W     RecalDraw                     ; calculates the lines again and draws
        BSR.W     ShowCaret
        BSR.W     SelView                       ; scrolls to the selection, if TEAutoView permits it
        BRA.W     goEpilog4

;---------------------------------------------------------------------------------------------------
; DelGuts                                                                                   $0163FC
;
; Removes the selected text and its StyleRuns, but does not draw. MungeSetup unlocks the text for
; Munger, and this routine locks it again.
;
; In:    A3.L  the TextEdit record
; Out:   D7.W  number of characters that the routine removed
;        teSelEnd  the same as teSelStart
;        teLength  the new length
; Uses:  D0, D1, D7, A0-A2
; Name:  Apple, StyledTextEdit.a:3778
; Apple: Toolbox/TextEdit/StyledTextEdit.a:3778-3834
;---------------------------------------------------------------------------------------------------
DelGuts:
        BSR.W     SelSort
        MOVE.W    D0,D7
        SUB.W     (A2),D7                       ; D7 = end - start
        BEQ.S     DelGuts.outGuts               ; no text selected
        MOVE.W    D0,D1                         ; D1 = end
        SWAP      D0                            ; D0 = start
        BSR.W     DeleteStyle
        BSR.W     MungeSetup                    ; puts the first Munger arguments on the stack
        MOVE.W    D7,-(SP)                      ; length of the text to remove. The 2 words are one long word.
        CLR.W     -(SP)
        CLR.L     -(SP)                         ; no new text
        CLR.L     -(SP)
        _Munger
        ADDQ.L    #4,SP                         ; removes the result
        MOVEA.L   teTextH(A3),A0
        _HLock                                  ; DeleteRecal keeps an address in the text
        SUB.W     D7,teLength(A3)
        MOVE.W    (A2)+,(A2)                    ; end = start
DelGuts.outGuts:
        RTS

;---------------------------------------------------------------------------------------------------
; DeleteStyle                                                                               $01642C
;
; Removes the StyleRuns of a text that goes out of the record, and moves the starts of all StyleRuns
; after it. The caller removes the text.
;
; The last StyleRun that starts in the range also has the text after the range. It stays, but its
; new start is the start of the range. All StyleRuns between it and the one before the range go
; away.
;
; In:    A3.L  the TextEdit record
;        D0.W  start of the range
;        D1.W  end of the range
; Out:   none. The counts in styleTab are correct.
; Uses:  D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:3853-3918
;---------------------------------------------------------------------------------------------------
DeleteStyle:
        MOVEM.L   D0/D2-D6/A2,-(SP)
        TST.W     teSize(A3)
        BPL.S     DeleteStyle.exit              ; a TENew record
        MOVE.W    D0,D5
        SUB.W     D1,D5                         ; D5 = - number of characters
        BEQ.S     DeleteStyle.exit              ; an empty range
        MOVE.W    D0,D3                         ; D3 = start of the range
        SUBQ.W    #1,D0                         ; the character before the range
        BSR.W     GetCurStyle
        MOVEA.L   A0,A2                         ; A2 = its StyleRun
        MOVE.W    D0,D6                         ; D6 = the number of this StyleRun
        ADDQ.W    #1,D1                         ; include a StyleRun that starts at the end of the range
        BSR.W     GetNumStyles
        SUBQ.W    #1,D0                         ; the one at A2 does not count
        MOVE.W    D0,D2                         ; D2 = number of StyleRuns that start in the range
        ADD.W     D6,D0
        MOVE.W    D0,D6                         ; D6 = number of the last one
        MOVEQ     #0,D4
        MOVE.W    D2,D4
        LSL.L     #2,D4                         ; 4 bytes for each StyleRun
        ADDA.L    D4,A0                         ; A0 = the last one
        TST.W     D2
        BNE.S     DeleteStyle.remove
        BSR.W     RecalStStarts                 ; none: only move the starts after A0 by D5
        BRA.S     DeleteStyle.exit
DeleteStyle.remove:
        MOVE.W    D3,(A0)                       ; startChar: the last one starts at the range
        BSR.W     RecalStStarts                 ; moves the starts after it by D5
        CMP.W     (A2),D3                       ; startChar
        BEQ.S     DeleteStyle.closeGap          ; only at offset 0: the StyleRun at A2 has no text
        ADDQ.L    #stStartSize,A2               ; the StyleRun at A2 stays
        SUBQ.W    #stStartSize,D4
        SUBQ.W    #1,D2                         ; the last one stays also
        BEQ.S     DeleteStyle.exit              ; none between them
DeleteStyle.closeGap:
        MOVEA.L   A2,A0                         ; A2 = first StyleRun to remove, D2 = number, D4 = bytes
        MOVE.W    D2,D0
        BSR.W     DecStylCount
        MOVEA.L   teStylesH(A3),A0
        MOVEA.L   (A0),A0
        MOVEQ     #0,D0
        MOVE.W    (A0),D0                       ; nRuns
        ADDQ.W    #1,D0                         ; and the entry after the last StyleRun
        SUB.W     D6,D0
        LSL.L     #2,D0                         ; D0 = number of bytes after the removed ones
        SUB.W     D2,(A0)                       ; nRuns is smaller
        MOVEA.L   A2,A1
        MOVEA.L   A2,A0
        ADDA.L    D4,A0                         ; source: the StyleRun after the removed ones
        _BlockMove                              ; moves the other entries down
DeleteStyle.exit:
        MOVEM.L   (SP)+,D0/D2-D6/A2
        RTS

;---------------------------------------------------------------------------------------------------
; DecStylCount                                                                              $0164A2
;
; Counts down the use of styles after StyleRuns go away. A style with count 0 in styleTab is free
; for a new style.
;
; In:    A0.L  the first StyleRun
;        A3.L  the TextEdit record
;        D0.W  number of StyleRuns, not 0
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:3936-3954
;---------------------------------------------------------------------------------------------------
DecStylCount:
        MOVEA.L   A0,A1
        MOVE.W    D0,D1
DecStylCount.nextRun:
        MOVE.W    styleIndex(A1),D0
        BSR.W     GetStyle                      ; A0 = the style in styleTab
        TST.W     (A0)                          ; stCount
        BEQ.S     DecStylCount.isFree           ; it is 0: do not go below it
        SUBQ.W    #1,(A0)
DecStylCount.isFree:
        ADDQ.L    #stStartSize,A1
        SUBQ.W    #1,D1
        BNE.S     DecStylCount.nextRun
        RTS

;---------------------------------------------------------------------------------------------------
; RecalDraw                                                                                 $0164BC
;
; Calculates the line starts after a change of the text, and draws the changed lines. If the text
; has less height than before, it erases the area below the new end.
;
; In:    A3.L, A4.L  the TextEdit record and its handle
;        D7.W  last text length - new text length
; Out:   A3.L  the address of the record, which can move
; Uses:  D0-D4, D7, A0, A1, A3, and what teWordBreak and the grafProcs of the port change
; Apple: Toolbox/TextEdit/StyledTextEdit.a:3978-4010
;---------------------------------------------------------------------------------------------------
RecalDraw:
        MOVEQ     #0,D0                         ; first line
        MOVE.W    teNLines(A3),D1               ; line after the last one
        BSR.W     GetLineHites
        MOVE.W    D0,-(SP)                      ; keeps the last height
        BSR.W     ReCalLines                    ; D2, D4 = the range to draw
        MOVE.W    D2,D3                         ; D3 = its start, for DoText
        MOVEQ     #0,D0
        MOVE.W    teNLines(A3),D1
        BSR.W     GetLineHites                  ; D0 = new height
        MOVE.W    (SP)+,D1                      ; D1 = last height
        CMP.W     D0,D1
        BCS.S     RecalDraw.noErase             ; the new height is larger
        LEA       teSelRect(A3),A0
        ADD.W     (A3),D1                       ; teDestRect: its top
        MOVE.W    D1,bottom(A0)                 ; from the new end of the text to the last end
        ADD.W     (A3),D0
        MOVE.W    D0,(A0)
        MOVE.W    #UnboundLeft,left(A0)
        MOVE.W    #$7FF0,right(A0)              ; far to the right
        MOVE.L    A0,-(SP)
        _EraseRect
RecalDraw.noErase:
        MOVEQ     #teDrawCode,D7
        BRA.W     DoText                        ; also the return to the caller

;---------------------------------------------------------------------------------------------------
; FindWord                                                                                  $016502
;
; Calls the procedure in TEFindWord. Other software can replace it. XFindWord is the procedure of
; this ROM. TEFindWord is the entry $A0FE of the OS trap table, and InitDispatcher fills it.
;
; In:    A3.L  the TextEdit record
;        D0.W  a text offset
;        D2.W  number of the caller: teWordSelect, teWordDrag, teFromFind or teFromRecal
; Out:   D0.W  start of the word
;        D1.W  end of the word
; Uses:  D0-D2, A1, and what teWordBreak changes, but not A0
; Name:  Apple, StyledTextEdit.a:4030
; Apple: Toolbox/TextEdit/StyledTextEdit.a:4030-4032
;---------------------------------------------------------------------------------------------------
FindWord:
        MOVE.L    TEFindWord,-(SP)              ; a jump that changes no register
        RTS

;---------------------------------------------------------------------------------------------------
; XFindWord                                                                                 $016508
;
; Finds the word at a text offset. It goes to the left, and then to the right, until the procedure
; in teWordBreak finds a break.
;
; The high word of D2 tells the break procedure who the caller is, and bit 17 tells it the
; direction. DefWordBrk does not use them.
;
; In:    A3.L  the TextEdit record
;        D0.W  the text offset
;        D2.W  number of the caller
; Out:   D0.W  start of the word: after the break at the left
;        D1.W  end of the word: offset of the break at the right, or teLength
; Uses:  D0-D2, A1, and what teWordBreak changes, but not A0
; Apple: Toolbox/TextEdit/StyledTextEdit.a:4034-4056
;---------------------------------------------------------------------------------------------------
XFindWord:
        SWAP      D2                            ; number of the caller
        MOVE.W    D0,D2                         ; the text offset
        MOVE.W    D0,D1
        BEQ.S     XFindWord.RightScan           ; offset 0: there is no text to the left
        BSR.S     LeftScan
XFindWord.RightScan:
        BCLR      #17,D2                        ; direction: right
XFindWord.RS1:
        CMP.W     teLength(A3),D1
        BCC.S     XFindWord.exit                ; the end of the text ends the word
        MOVEA.W   D1,A1                         ; the offset for CallBreak
        BSR.S     CallBreak
        BNE.S     XFindWord.exit                ; a break
        ADDQ.W    #1,D1
        BRA.S     XFindWord.RS1
XFindWord.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; LeftScan                                                                                  $016528
;
; Goes to the left from a text offset until it finds a break. It does not examine the character at
; the offset.
;
; In:    A3.L  the TextEdit record
;        D0.W  the text offset, not 0
; Out:   D0.W  the offset after the break, or 0
; Uses:  D0, D2, A1, and what teWordBreak changes, but not A0
; Apple: Toolbox/TextEdit/StyledTextEdit.a:4060-4074
;---------------------------------------------------------------------------------------------------
LeftScan:
        BSET      #17,D2                        ; direction: left
LeftScan.LS1:
        SUBQ.W    #1,D0
        MOVEA.W   D0,A1                         ; the offset for CallBreak
        BSR.S     CallBreak
        BNE.S     LeftScan.isBreak
        TST.W     D0                            ; the start of the text?
        BEQ.S     LeftScan.exit
        BRA.S     LeftScan.LS1
LeftScan.isBreak:
        ADDQ.W    #1,D0                         ; the word starts after the break
LeftScan.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; CallBreak                                                                                 $01653E
;
; Calls the procedure in teWordBreak for one character.
;
; In:    A1.W  offset of the character
;        A3.L  the TextEdit record
;        D2    caller and direction, see XFindWord
; Out:   Z     clear: the character is a break
; Uses:  none, and what teWordBreak changes, but not D0, A0 and A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:4076-4084
;---------------------------------------------------------------------------------------------------
CallBreak:
        ; This is a bug: D1 and D2 are not in this list, and XFindWord uses them after the call.
        ; Inside Macintosh does not tell the procedure to keep them.
        MOVEM.L   D0/A0-A1,-(SP)
        MOVE.W    A1,D0
        MOVEA.L   teTextH(A3),A0
        MOVEA.L   (A0),A0                       ; A0 = the text, D0 = the offset
        MOVEA.L   teWordBreak(A3),A1
        JSR       (A1)
        MOVEM.L   (SP)+,D0/A0-A1                ; this does not change the flags
        RTS

;---------------------------------------------------------------------------------------------------
; DefWordBrk                                                                                $016556
;
; Tells if a character is a break between words: a space, or a character with a smaller code. TEInit
; puts the address of this routine in TEWdBreak.
;
; The long word $0000FFFF in the first instruction has one more use. Other TextEdit routines use it
; as the operand of their AND instructions.
;
; In:    A0.L  address of the text
;        D0.W  offset of the character
; Out:   Z     clear: the character is a break
;        D0.B  $FF = a break, 0 = not a break
; Uses:  D0
; Name:  Apple, StyledTextEdit.a:4086
; Apple: Toolbox/TextEdit/StyledTextEdit.a:4086-4093
;---------------------------------------------------------------------------------------------------
DefWordBrk:
        ANDI.L    #$FFFF,D0                     ; high word = 0
        CMPI.B    #$20,0(A0,D0.L)               ; a space
        SLS       D0
        TST.B     D0                            ; the result as a flag
        RTS

;---------------------------------------------------------------------------------------------------
; TrimMeasure                                                                               $016568
;
; Measures a text without the spaces at its end, and keeps D6 and D7. No code in this ROM calls it.
;
; In:    A3.L  the TextEdit record
;        D6.W  start of the text
;        D7.W  end of the text
; Out:   D0.W  width in pixels
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change, but not D2, D4, D6 and D7
; Name:  Apple, StyledTextEdit.a:4097
; Apple: Toolbox/TextEdit/StyledTextEdit.a:4097-4101
;---------------------------------------------------------------------------------------------------
TrimMeasure:
        MOVEM.L   D6-D7,-(SP)
        BSR.W     MeasD6D7
        MOVEM.L   (SP)+,D6-D7
        RTS

;---------------------------------------------------------------------------------------------------
; StylMeasure                                                                               $016576
;
; Examines if a piece of text goes into the free width of a line, and subtracts its width. For a
; TEStylNew record, the routine does this for one StyleRun after the other.
;
; In:    A3.L  the TextEdit record
;        D4.W  free width in pixels
;        D6.W  start of the piece
;        D7.W  end of the piece
; Out:   D0.W  0 = the piece goes into the line, 1 = it is too long
;        D1.W  if it is too long: the offset after the character that goes across the limit
;        D4.W  the new free width
; Uses:  D0, D1, D4, A0, A1, and what the grafProcs of the port change, but not D2, D3, D5, A2 and
;        A4
; Name:  Apple, StyledTextEdit.a:4121
; Apple: Toolbox/TextEdit/StyledTextEdit.a:4121-4181
;---------------------------------------------------------------------------------------------------
StylMeasure:
        MOVEM.L   D2-D3/D5/A2,-(SP)
        TST.W     teSize(A3)
        BMI.S     StylMeasure.styled
        MOVE.W    D7,D0
        MOVE.W    D6,D1
        BSR.W     SetUp
        ADD.W     D6,D1                         ; D1 = offset in the full text
        BRA.W     StylMeasure.exit
StylMeasure.styled:
        MOVE.W    D6,D5                         ; D5 = offset after the measured text
        MOVE.W    D6,D3                         ; D3 = start of the next part
        MOVE.W    D3,D0
        BSR.W     GetCurStyle
        MOVEA.L   A0,A2                         ; A2 = the StyleRun at the start of the piece
        MOVE.W    D7,D1
        BSR.W     GetNumStyles
        MOVE.W    D0,D2                         ; D2 = number of StyleRuns in the piece
StylMeasure.nextRun:
        MOVEA.L   A2,A0
        BSR.W     SetStyle                      ; the port gets the font of the StyleRun
        ADDQ.L    #stStartSize,A2
        MOVEA.L   A2,A0
        MOVE.W    (A0),D0                       ; end of this StyleRun = start of the next
        CMP.W     D0,D7
        BCC.S     StylMeasure.measure
        MOVE.W    D7,D0                         ; the piece ends in this StyleRun
StylMeasure.measure:
        MOVE.W    D3,D1                         ; start of the part
        MOVE.W    D0,D3                         ; its end is the start of the next part
        MOVEA.L   teStylesH(A3),A0              ; the measurement can move the styles block: keep an offset
        MOVEA.L   (A0),A0
        SUBA.L    A0,A2                         ; the offset of the next StyleRun
        BSR.W     SetUp
        MOVEA.L   teStylesH(A3),A0
        MOVEA.L   (A0),A0
        ADDA.L    A0,A2                         ; its address again
        ADD.W     D1,D5
        TST.W     D0
        BNE.S     StylMeasure.tooLong
        SUBQ.W    #1,D2
        BNE.S     StylMeasure.nextRun
StylMeasure.tooLong:
        MOVE.W    D5,D1
StylMeasure.exit:
        MOVEM.L   (SP)+,D2-D3/D5/A2
        RTS

;---------------------------------------------------------------------------------------------------
; SetUp                                                                                     $0165DE
;
; Measures a part of the text that has one font, for StylMeasure. It calls Pixel2Char with the free
; width as the distance.
;
; In:    A3.L  the TextEdit record
;        D0.W  end of the part
;        D1.W  start of the part
;        D4.W  free width in pixels
; Out:   D0.W  1 = the part is wider than the free width, 0 = it is not
;        D1.W  number of characters: up to the one at the limit, or all
;        D4.W  the new free width
; Uses:  D0, D1, the high word of D2, D4, A0, A1, and what the grafProcs of the port change, but not
;        D3 and A4
; Apple: Toolbox/TextEdit/StyledTextEdit.a:4184-4198
;---------------------------------------------------------------------------------------------------
SetUp:
        MOVE.W    D2,-(SP)                      ; Pixel2Char changes D2
        SUB.W     D1,D0                         ; number of characters
        MOVEA.L   teTextH(A3),A0
        MOVEA.L   (A0),A0
        ADDA.W    D1,A0                         ; A0 = the text of the part
        MOVE.W    D4,D1                         ; the distance
        MOVEQ     #0,D2                         ; no more width
        BSR.W     Pixel2Char
        SUB.W     D0,D4                         ; subtract the width before the character at the limit
        SWAP      D0                            ; the high word tells if a character is at the limit
        MOVE.W    (SP)+,D2
        RTS

;---------------------------------------------------------------------------------------------------
; FindLine                                                                                  $0165FA
;
; Calls the procedure in TEFindLine. Other software can replace it. XFindLine is the procedure of
; this ROM.
;
; In:    A3.L  the TextEdit record
;        D6.W  start of a line
; Out:   D0.W  start of the next line
; Uses:  D0, A0, and what teWordBreak and the grafProcs of the port change, but not D1-D7, A1 and A2
; Name:  Apple, StyledTextEdit.a:4220
; Apple: Toolbox/TextEdit/StyledTextEdit.a:4220-4221
;---------------------------------------------------------------------------------------------------
FindLine:
        MOVE.L    TEFindLine,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; XFindLine                                                                                 $016600
;
; Finds the end of a line. It adds one word after the other until a word is too long for teDestRect,
; or until a carriage return or the text end. The spaces and the carriage return at the end stay in
; the line. If the line starts with a word that is too long, it ends in this word.
;
; The routine measures one word at a time, and each result is an integer without its fraction. With
; a scaled font, a line of many words can be wider than teDestRect. System 7 corrects this
; (TextEditPatchIIciROM.a:236-241).
;
; If the line starts with a word and its first character is too wide for teDestRect, the result is
; D6: the line has no characters. The same occurs for a teDestRect of 32769 pixels or more, because
; the width is then a negative word. DeleteRecal and InsertRecal then move the start of the next
; line 1 character forward.
;
; In:    A3.L  the TextEdit record
;        D6.W  start of the line
; Out:   D0.W  start of the next line
; Uses:  D0, A0, and what teWordBreak and the grafProcs of the port change, but not D1-D7, A1 and A2
; Apple: Toolbox/TextEdit/StyledTextEdit.a:4223-4319
;---------------------------------------------------------------------------------------------------
XFindLine:
        MOVEM.L   D1-D7/A1-A2,-(SP)
        MOVE.W    teDestRect+right(A3),D4
        SUB.W     teDestRect+left(A3),D4
        SUBQ.W    #1,D4                         ; D4 = width of the line, 1 pixel less for the caret
        SUBA.L    A2,A2                         ; A2 = number of words that are in the line
        MOVE.W    D6,D7                         ; D6 = start of the next piece, D7 = its end
        MOVEQ     #0,D3                         ; D3 has no use here
        MOVEQ     #0,D5                         ; D5 = end of the last word that goes into the line
XFindLine.wordLoop:
        MOVE.W    D7,D0
        MOVEQ     #teFromFind,D2
        BSR.W     FindWord                      ; D1 = end of the word
        MOVE.W    D1,D7
        TST.B     teCROnly(A3)
        BNE.S     XFindLine.wordFits            ; lines end only at a carriage return: do not measure
        BSR.W     StylMeasure                   ; subtracts the width of the piece from D4
        TST.W     D0
        BNE.S     XFindLine.spilled
XFindLine.wordFits:
        MOVE.W    D7,D5
        ADDQ.W    #1,A2
        CMP.W     teLength(A3),D7
        BEQ.S     XFindLine.foundLine           ; end of the text
        MOVEA.L   teTextH(A3),A0
        MOVEA.L   (A0),A0
        AND.L     DefWordBrk+2(PC),D7           ; high word = 0
        CMPI.B    #returnChar,0(A0,D7.L)
        BNE.S     XFindLine.notCR
        ADDQ.W    #1,D5                         ; the next line starts after the carriage return
        BRA.S     XFindLine.foundLine
XFindLine.notCR:
        MOVE.W    D7,D6                         ; the next piece starts with this space
        ADDQ.W    #1,D7                         ; find the word after it
        BRA.S     XFindLine.wordLoop
XFindLine.spilled:
        MOVE.W    A2,D0
        BEQ.S     XFindLine.cutWord             ; no word is in the line
        MOVEA.L   teTextH(A3),A0
        MOVEA.L   (A0),A0
        ; The line ends after the last word and its spaces. Spaces that are too much for the width
        ; stay in this line, and also a carriage return after them.
XFindLine.nextSpace:
        ADDQ.W    #1,D5
        CMP.W     teLength(A3),D5
        BCC.S     XFindLine.foundLine
        CMPI.B    #$D,0(A0,D5.W)
        BNE.S     XFindLine.space
        ADDQ.W    #1,D5                         ; the next line starts after the carriage return
        BRA.S     XFindLine.foundLine
XFindLine.space:
        CMPI.B    #$20,0(A0,D5.W)
        BEQ.S     XFindLine.nextSpace           ; one more space
        BRA.S     XFindLine.foundLine
XFindLine.cutWord:
        SUBQ.W    #1,D1                         ; the character at D1 - 1 does not go into the line: the next line starts with it
        MOVE.W    D1,D5
XFindLine.foundLine:
        MOVE.W    D5,D0
        MOVEM.L   (SP)+,D1-D7/A1-A2
        RTS

;---------------------------------------------------------------------------------------------------
; ReCalLines                                                                                $016688
;
; Calls the procedure in TERecal. It calculates the line starts after a change of the text. Other
; software can replace it. XReCalLines is the procedure of this ROM.
;
; In:    the same as for XReCalLines
; Out:   the results of XReCalLines
; Uses:  D0-D2, D4, A0, A1, A3, and what teWordBreak and the grafProcs of the port change, but not
;        D3, D5, D6 and A2
; Name:  Apple, StyledTextEdit.a:4352
; Apple: Toolbox/TextEdit/StyledTextEdit.a:4352-4354
;---------------------------------------------------------------------------------------------------
ReCalLines:
        MOVE.L    TERecal,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; XReCalLines                                                                               $01668E
;
; Calculates teLines again after a change of the text, and finds the range that the caller must
; draw. TEInit puts the address of this routine in TERecal.
;
; The work has 3 steps. Step 1 copies no lines: it finds the line of the selection, because the
; lines before it stay the same. Step 2 finds new line starts until a new start agrees with an
; initial one. Step 3 moves all starts after it by D7. Steps 2 and 3 are in DeleteRecal for a
; shorter text, and in InsertRecal for all other changes.
;
; The word at the selection can possibly go into the line before. FindLine tells this in step 1.
; Then the caller must draw from that word.
;
; There is a fault for text with characters of 2 bytes. The range starts 1 byte before the change or
; the word. This can be the second byte of a character. The draw code then gives this byte to
; _DrawText as the first one. TextEdit.a:9702-9711 corrects this.
;
; In:    A3.L, A4.L  the TextEdit record and its handle
;        D7.W  last text length - new text length
;        teSelStart, teSelEnd  the selection before the change. After DelGuts the 2 are equal: the
;                              position of the removed text
;        WordRedraw  0 = draw from the change, positive = from the start of the word, negative = the
;                    full line
; Out:   D2.W  start of the range to draw
;        D4.W  end of the range to draw
;        teLines, teNLines  the new lines. Without text teNLines is 0, and teLines does not change
;        A3.L  the address of the record, which can move
; Uses:  D0-D2, D4, A0, A1, A3, and what teWordBreak and the grafProcs of the port change, but not
;        D3, D5, D6 and A2
; Name:  Apple, StyledTextEdit.a:4355
; Apple: Toolbox/TextEdit/StyledTextEdit.a:4355-4483. The cut of the record size (4452-4478) is not
;        in this ROM.
;---------------------------------------------------------------------------------------------------
XReCalLines:
        LINK.W    A6,#RecalLink
        MOVEM.L   D3/D5-D6/A2,-(SP)
        MOVE.W    teNLines(A3),oldNLines(A6)
        CLR.W     teNLines(A3)
        CLR.W     savedD2(A6)                   ; first value: draw all
        MOVE.W    teLength(A3),savedD4(A6)
        TST.W     teLength(A3)
        BEQ.W     XReCalLines.reCalDone         ; no text
        ; Step 1. D3 is the start of the word at the selection. Count the lines until the line that
        ; contains it.
        LEA       teLines(A3),A2
        MOVEQ     #teFromRecal,D2
        MOVE.W    teSelStart(A3),D0
        BSR.W     FindWord
        MOVE.W    D0,D3
XReCalLines.stage1:
        MOVE.W    (A2)+,D6                      ; D6 = start of the line
        MOVE.W    D6,savedD2(A6)                ; first value: draw from the start of the line
        CMP.W     (A2),D3                       ; start of the next line
        BCS.S     XReCalLines.stage2x           ; the word is in this line
        BEQ.S     XReCalLines.stage2y           ; the word starts the next line
        ADDQ.W    #1,teNLines(A3)
        BRA.S     XReCalLines.stage1
XReCalLines.stage2x:
        BSR.W     FindLine                      ; D0 = new end of the line
        CMP.W     D0,D3
        BCC.S     XReCalLines.stageBad          ; the word goes out of this line
XReCalLines.stageGood:
        TST.B     WordRedraw                    ; the line ends at the same position
        BGT.S     XReCalLines.stageBad          ; the program wants the full word
        BLT.S     XReCalLines.stage2A           ; it wants the full line
        MOVE.W    teSelStart(A3),D3             ; draw only from the change
        ; If the text is not at the left side, each change moves the full line. Then the start of
        ; the line stays in savedD2. The same is true if the program wants the full line.
XReCalLines.stageBad:
        TST.W     teJust(A3)
        BNE.S     XReCalLines.stage2A
        TST.W     TESysJust
        BNE.S     XReCalLines.stage2A
        TST.B     WordRedraw
        BLT.S     XReCalLines.stage2A           ; it wants the full line
        MOVE.W    D3,savedD2(A6)
        BEQ.S     XReCalLines.stage2A
        SUBQ.W    #1,savedD2(A6)                ; 1 character before, see DoErase
        BRA.S     XReCalLines.stage2A
XReCalLines.stage2y:
        BSR.W     FindLine                      ; does the line before the word change?
        CMP.W     D0,D3
        BNE.S     XReCalLines.stageBad          ; the word goes into that line, or the break moves
        MOVE.W    D3,savedD2(A6)                ; no change: draw from the word
        BRA.S     XReCalLines.stageGood
XReCalLines.stage2A:
        MOVE.W    D0,D3                         ; D3 = start of the next line
        TST.W     D7                            ; a shorter text?
        BLE.S     XReCalLines.insert
        BSR.S     DeleteRecal                   ; steps 2 and 3 for a shorter text
        BRA.S     XReCalLines.reCalDone
XReCalLines.insert:
        BSR.W     InsertRecal                   ; steps 2 and 3 for a longer text, or the same length
XReCalLines.reCalDone:
        BSR.W     SetLineHite                   ; calculates the line heights, and can make the range larger
        MOVE.W    savedD4(A6),D4
        MOVE.W    savedD2(A6),D2
        MOVEM.L   (SP)+,D3/D5-D6/A2
        UNLK      A6
        RTS

;---------------------------------------------------------------------------------------------------
; DeleteRecal                                                                               $016736
;
; Does steps 2 and 3 of XReCalLines for a text that is shorter than before. It writes the new starts
; into teLines while it reads the initial ones from the same table. This is correct only if there
; are not more lines than before.
;
; There is a fault: a paste can replace a long text with a shorter one that has more carriage
; returns. Then the routine destroys initial starts that it did not read, and can write after the
; end of the record. TEKey also has this effect: Return replaces 2 or more characters in one line. A
; Backspace can also do it. If it connects 2 words, the text before a carriage return can become one
; line longer. The routine then does not find the start after that return, and 2 lines become one.
; The comment in the Apple source of 1994 tells this (StyledTextEdit.a:4427-4435). That source
; assembles DeleteRecal only for a test version (RWWDebug). The usual version uses InsertRecal for
; all changes.
;
; In:    A2.L  entry in teLines that the next start goes to
;        A3.L  the TextEdit record
;        A6    the frame of XReCalLines
;        D3.W  the start of the line for this entry
;        D6.W  the start of the line before it
;        D7.W  last text length - new text length, more than 0
; Out:   savedD4(A6).W  end of the range to draw
;        teLines, teNLines  the new lines
; Uses:  D0, D3, D6, A0-A2, and what teWordBreak and the grafProcs of the port change, but not D1,
;        D2, D4, D5 and D7
; Name:  Apple, StyledTextEdit.a:4488
; Apple: Toolbox/TextEdit/StyledTextEdit.a:4488-4566
;---------------------------------------------------------------------------------------------------
DeleteRecal:
        MOVEA.L   teTextH(A3),A0
        MOVEA.L   (A0),A1                       ; A1 = the text
DeleteRecal.dStage2:
        CMP.W     D6,D3                         ; D6 = start of the line before
        BNE.S     DeleteRecal.nextLine          ; that line has characters
        ADDQ.W    #1,D3                         ; no character fits in it: give it one, or the loop has no end
        ; Step 2. A new start agrees with an initial one if the difference is D7. This is possible
        ; only after the selection.
DeleteRecal.nextLine:
        CMP.W     teSelEnd(A3),D3
        BLS.S     DeleteRecal.dSkip3            ; in the changed text
        MOVE.L    A2,savePtr(A6)
        MOVE.W    (A2),D0                       ; the initial start
        SUB.W     D3,D0
        CMP.W     D0,D7
        BEQ.S     DeleteRecal.dStage3           ; it agrees
        CMPI.B    #returnChar,-1(A1,D3.W)
        BNE.S     DeleteRecal.dSkip3            ; no carriage return before this line
        ; After a carriage return the start is always the same as an initial one. Find that entry.
        ; The entries between are lines that go away.
        MOVEA.L   A2,A0
        MOVE.W    D3,D0
        ADD.W     D7,D0                         ; D0 = the initial value of this start
DeleteRecal.findOld:
        CMP.W     (A0)+,D0
        BHI.S     DeleteRecal.findOld
        SUBQ.W    #2,A0                         ; back to the entry
        MOVE.L    A0,savePtr(A6)
        BRA.S     DeleteRecal.dStage3
DeleteRecal.dSkip3:
        ADDQ.W    #1,teNLines(A3)               ; put the new start of a line in the list
        MOVE.W    D3,(A2)+
        MOVE.W    D3,D6
        CMP.W     teLength(A3),D6
        BCC.S     DeleteRecal.endDRecal         ; that was the last line
        BSR.W     FindLine
        MOVE.W    D0,D3                         ; D3 = start of the next line
        BRA.S     DeleteRecal.dStage2
        ; Step 3. Copy the other entries down and subtract D7 from each. If the number of lines is
        ; the same, the range to draw ends at D3. If not, the range goes to the end of the text.
DeleteRecal.dStage3:
        MOVEA.L   A2,A0                         ; no effect: the next instruction writes A0 also
        MOVEA.L   savePtr(A6),A0
        CMPA.L    A2,A0
        BEQ.S     DeleteRecal.sameCount
        MOVE.W    teLength(A3),D3
DeleteRecal.sameCount:
        MOVE.W    D3,savedD4(A6)
DeleteRecal.dStage3A:
        ADDQ.W    #1,teNLines(A3)
        MOVE.W    (A0)+,D0
        SUB.W     D7,D0
        MOVE.W    D0,(A2)
        MOVE.W    (A2)+,D6
        CMP.W     teLength(A3),D6               ; the entry after the last line has the text length
        BCS.S     DeleteRecal.dStage3A
DeleteRecal.endDRecal:
        RTS

;---------------------------------------------------------------------------------------------------
; InsertRecal                                                                               $0167AA
;
; Does steps 2 and 3 of XReCalLines for a text that is longer, or that has the same length. It
; writes the new starts into a temporary block. Then _Munger puts them into teLines, in the position
; of the starts of the changed lines.
;
; There is a fault: the comparison at A2 + D5 does not examine if this entry is in the table. After
; many new lines it reads memory after the table. If this word agrees by chance, the lines are
; incorrect. The source of 1994 has a test (StyledTextEdit.a:4637-4644).
;
; There is also a fault: the routine ignores the result of _Munger. If there is no memory for a
; larger record, teLines keeps the initial entries, but teNLines counts the new ones. Step 3 can
; then change words after the end of the record.
;
; In:    A2.L  entry in teLines that the next start goes to
;        A3.L, A4.L  the TextEdit record and its handle
;        A6    the frame of XReCalLines
;        D3.W  the start of the line for this entry
;        D6.W  the start of the line before it
;        D7.W  last text length - new text length, 0 or negative
; Out:   savedD4(A6).W  end of the range to draw
;        teLines, teNLines  the new lines
;        A3.L  the address of the record, which can move
; Uses:  D0, D1, D3, D5, D6, A0-A3, and what teWordBreak and the grafProcs of the port change, but
;        not D2, D4 and D7
; Apple: Toolbox/TextEdit/StyledTextEdit.a:4574-4742
;---------------------------------------------------------------------------------------------------
InsertRecal:
        MOVEM.L   D2/D4,-(SP)
        MOVEQ     #0,D5                         ; D5 = number of bytes in the temporary block
        MOVE.W    teSelEnd(A3),D4
        SUB.W     D7,D4                         ; D4 = end of the new text
        SUBA.L    A3,A2                         ; the record can move: keep an offset
        MOVE.L    #defBufSize,D0                ; space for 128 lines
        MOVE.L    D0,D2                         ; D2 = size of the block
        BSR.W     MyNewHandle
        _HLock
        MOVEA.L   (A0),A1                       ; A1 = the position for the next start
        MOVE.L    A0,startHndl(A6)
        ADDA.L    A3,A2                         ; A2 = an address again
        MOVE.L    A2,savePtr(A6)                ; the end of the entries that _Munger replaces: none until now
InsertRecal.iStage2:
        CMP.W     D6,D3                         ; D6 = start of the line before
        BNE.S     InsertRecal.CharWidthOK       ; that line has characters
        ADDQ.W    #1,D3                         ; no character fits in it: give it one, or the loop has no end
        ; Step 2. Find new starts until one agrees with an initial start. This is possible only
        ; after the new text.
InsertRecal.CharWidthOK:
        CMP.W     D4,D3
        BLS.S     InsertRecal.SaveLineSt        ; in the new text
        MOVEA.L   teTextH(A3),A0
        MOVEA.L   (A0),A0
        CMPI.B    #returnChar,-1(A0,D3.W)
        BNE.S     InsertRecal.compare
        MOVEA.L   A2,A0                         ; after a carriage return: find the entry with the same start
        MOVE.W    D3,D0
        ADD.W     D7,D0                         ; D0 = the initial value of this start
InsertRecal.OldLineStLoop:
        CMP.W     (A0)+,D0
        BHI.S     InsertRecal.OldLineStLoop
        SUBQ.W    #2,A0                         ; back to the entry
        MOVE.L    A0,savePtr(A6)                ; _Munger replaces the entries before this one
        BRA.S     InsertRecal.iStage3
InsertRecal.compare:
        MOVE.W    0(A2,D5.L),D0                 ; the initial start with the same line number
        SUB.W     D3,D0
        CMP.W     D0,D7
        BNE.S     InsertRecal.SaveLineSt
        ADD.L     D5,savePtr(A6)                ; as many initial entries as new ones
        BRA.S     InsertRecal.iStage3
        ; Put the new start into the block. Make the block 256 bytes larger if it is full.
InsertRecal.SaveLineSt:
        CMP.L     D5,D2
        BGT.S     InsertRecal.haveSpace
        MOVEA.L   startHndl(A6),A0
        _HUnlock
        ADDI.L    #defBufSize,D2
        MOVE.L    D2,D0
        SUBA.L    (A0),A1                       ; A1 = an offset for a short time
        BSR.W     MySetHandleSize
        _HLock
        ADDA.L    (A0),A1
InsertRecal.haveSpace:
        MOVE.W    D3,(A1)+
        MOVE.W    D3,D6                         ; the next line starts here
        ADDQ.W    #1,teNLines(A3)
        ADDQ.L    #2,D5
        CMP.W     teLength(A3),D6
        BCS.S     InsertRecal.FindNextLine
        MOVE.W    oldNLines(A6),D0              ; the end of the text: replace all remaining entries
        ADDQ.W    #1,D0                         ; also the entry after the last line
        ADD.W     D0,D0
        LEA       teLines(A3,D0.W),A0
        MOVE.L    A0,savePtr(A6)
        BRA.S     InsertRecal.iStage3A
InsertRecal.FindNextLine:
        BSR.W     FindLine
        MOVE.W    D0,D3                         ; D3 = start of the next line
        BRA.S     InsertRecal.iStage2
InsertRecal.iStage3:
        MOVE.W    D3,savedD4(A6)                ; the lines from here stay the same: draw to here
        MOVE.L    savePtr(A6),D0
        SUB.L     A2,D0
        SUB.L     D5,D0
        BEQ.S     InsertRecal.iStage3A          ; the same number of lines
        MOVE.W    teLength(A3),D3               ; a different number: draw to the end of the text
InsertRecal.iStage3A:
        MOVE.W    D3,savedD4(A6)
        MOVEA.L   A4,A0
        _HUnlock                                ; the record can change its size
        SUBQ.L    #4,SP                         ; space for the result
        MOVE.L    A4,-(SP)                      ; the record
        MOVE.L    A2,D0
        SUB.L     A3,D0
        MOVE.L    D0,-(SP)                      ; offset of the first entry to replace
        CLR.L     -(SP)                         ; no pattern
        MOVE.L    savePtr(A6),D0
        SUB.L     A2,D0
        MOVE.L    D0,-(SP)                      ; number of bytes to replace
        MOVEA.L   startHndl(A6),A0
        MOVE.L    (A0),-(SP)                    ; the new starts
        MOVE.L    D5,-(SP)                      ; number of bytes. With 0, _Munger only removes entries: lines went away
        SUBA.L    A3,A2
        _Munger
        ADDQ.L    #4,SP
        MOVEA.L   A4,A0
        _HLock
        MOVEA.L   (A4),A3                       ; the record can be at a new position
        ADDA.L    A3,A2
        ADDA.L    D5,A2                         ; A2 = the entry after the new ones
InsertRecal.sameLine:
        MOVEA.L   startHndl(A6),A0              ; release the list of the initial starts
        _DisposHandle
        CMP.W     teLength(A3),D6
        BCC.S     InsertRecal.endIRecal         ; the new starts go to the end of the text
        ; Step 3. Add the number of new characters to the starts that follow. D7 is 0 or negative.
InsertRecal.iStage3B:
        ADDQ.W    #1,teNLines(A3)
        SUB.W     D7,(A2)
        MOVE.W    (A2)+,D6
        CMP.W     teLength(A3),D6
        BCS.S     InsertRecal.iStage3B
InsertRecal.endIRecal:
        MOVEM.L   (SP)+,D2/D4
        RTS

;---------------------------------------------------------------------------------------------------
; SetLineHite                                                                               $0168B8
;
; Calculates the line height table of a TEStylNew record, and makes the range to draw larger if a
; height changes. Each entry of the table has the height and the ascent of a line. They come from
; the StyleRun with the largest height in the line.
;
; If there is text and bit 15 of a height is 1, this routine keeps the entry. Others remove it from
; the height. A program sets this bit to give its own height and ascent for a line.
;
; There is 1 strange result. Apple's book says that the ascent is the largest one in the line. But
; it is the one of the StyleRun with the largest height.
;
; The routine compares only the height of a line with its last value, not the ascent. If a new style
; changes only the ascent, the text before the selection stays at its position on the screen. The
; new text is then on a different base line. The source of 1994 has the same
; (StyledTextEdit.a:4833).
;
; In:    A3.L  the TextEdit record
;        A6    the frame of XReCalLines
; Out:   the table in lhTab
;        savedD2(A6).W, savedD4(A6).W  the range to draw, which can become larger
; Uses:  D0, D1, A0, A1
; Name:  Apple, StyledTextEdit.a:4762
; Apple: Toolbox/TextEdit/StyledTextEdit.a:4762-4861
; Doc:   SpInside Macintosh, TextEdit, lhHeight and lhAscent (card 11236)
;---------------------------------------------------------------------------------------------------
SetLineHite:
        MOVEM.L   D2-D5/A2/A4,-(SP)
        TST.W     teSize(A3)
        BPL.W     SetLineHite.endSetLH          ; a TENew record
        MOVEA.L   teStylesH(A3),A0
        MOVEA.L   (A0),A0
        MOVEA.L   lhTab(A0),A0
        _GetHandleSize
        MOVE.W    D0,D3
        ASR.W     #2,D3                         ; D3 = number of entries before this call
        MOVEQ     #0,D0
        MOVE.W    teNLines(A3),D0
        ADDQ.L    #1,D0                         ; one more entry after the last line
        LSL.L     #2,D0                         ; 4 bytes for each entry
        BSR.W     MySetHandleSize
        MOVEA.L   teStylesH(A3),A1
        MOVEA.L   (A1),A1
        MOVEA.L   lhTab(A1),A4
        MOVEA.L   (A4),A4                       ; A4 = the first entry
        TST.W     teLength(A3)
        BNE.S     SetLineHite.GetStyles
        ; No text: the table has one line, with the height and the ascent of the first StyleRun.
        MOVE.W    runs+styleIndex(A1),D0        ; the style number of the first StyleRun
        BSR.W     GetStyle                      ; A0 = the style
        MOVE.W    stHeight(A0),(A4)+
        MOVE.W    stAscent(A0),(A4)
        BRA.W     SetLineHite.endSetLH
        ; Go through the lines and the StyleRuns together. A1 is the StyleRun, A2 the line, A4 the
        ; entry in the table. D1 is the largest height in the line, D2 the line number. D4 is the
        ; first line with a new height, or negative.
SetLineHite.GetStyles:
        MOVEA.L   styleTab(A1),A0
        MOVEA.L   (A0),A0                       ; A0 = the first style
        LEA       runs(A1),A1
        LEA       teLines(A3),A2
        MOVEQ     #0,D1
        MOVEQ     #0,D2
        MOVEQ     #-1,D4
        MOVE.W    (A4),D5                       ; D5 = the last height of this line
SetLineHite.setLoop:
        MOVE.W    styleIndex(A1),D0             ; the next StyleRun
        MULU.W    #stRecSize,D0                 ; D0 = offset of the style
        CMP.W     stHeight(A0,D0.L),D1
        BGE.S     SetLineHite.CmpStarts         ; not larger than the maximum
        MOVE.W    stHeight(A0,D0.L),D1
        CMP.W     D2,D3
        BLE.S     SetLineHite.setEntry          ; a new entry: it has no flag
        TST.W     (A4)
        BMI.S     SetLineHite.CmpStarts         ; bit 15 is 1: keep the entry
SetLineHite.setEntry:
        MOVE.W    D1,(A4)
        MOVE.W    stAscent(A0,D0.L),lhAscent(A4)
SetLineHite.CmpStarts:
        MOVE.W    nextLnStart(A2),D0
        CMP.W     stStartSize(A1),D0            ; start of the next StyleRun
        BCS.S     SetLineHite.GetNxtLine        ; the StyleRun continues in the next line
        BEQ.S     SetLineHite.GetNxtStyle
        ADDQ.L    #stStartSize,A1               ; the line has one more StyleRun
        BRA.S     SetLineHite.setLoop
SetLineHite.GetNxtStyle:
        ADDQ.L    #stStartSize,A1               ; the style and the line end at the same position
SetLineHite.GetNxtLine:
        ADDQ.L    #2,A2
        TST.L     D4
        BPL.S     SetLineHite.noChange          ; there is a changed line before this one
        CMP.W     (A4),D5
        BEQ.S     SetLineHite.noChange          ; the same height as before
        MOVEQ     #0,D4
        MOVE.W    D2,D4                         ; D4 = the first line with a new height
SetLineHite.noChange:
        ADDQ.L    #4,A4                         ; the next entry
        MOVE.W    (A4),D5
        MOVEQ     #0,D1
        ADDQ.W    #1,D2
        CMP.W     teNLines(A3),D2
        BCS.S     SetLineHite.setLoop
        MOVE.L    -4(A4),(A4)                   ; the entry after the last line is a copy of the last one
        TST.L     D4
        BMI.S     SetLineHite.endSetLH          ; all heights are the same as before
        ; A line has a new height, thus all lines below it move. Draw from this line to the end of
        ; the text.
        MOVE.W    teLength(A3),savedD4(A6)
        ADD.W     D4,D4                         ; 2 bytes for each line start
        MOVE.W    teLines(A3,D4.W),D0
        CMP.W     savedD2(A6),D0
        BCC.S     SetLineHite.endSetLH          ; the range starts at this line or before it
        MOVE.W    D0,savedD2(A6)
SetLineHite.endSetLH:
        MOVEM.L   (SP)+,D2-D5/A2/A4
        RTS

;---------------------------------------------------------------------------------------------------
; ShowCaret                                                                                 $016992
;
; Starts the caret: it draws it and permits TEIdle to flash it. This occurs only if the record is
; active and the selection is empty. It continues into DrawCaret.
;
; In:    A3.L  the TextEdit record
; Out:   teCarAct  not 0: the caret flashes
; Uses:  D0, A0, A1, and what teCarHook and the grafProcs of the port change, but not D1-D7
; Name:  Apple, StyledTextEdit.a:4874
; Apple: Toolbox/TextEdit/StyledTextEdit.a:4874-4881
;---------------------------------------------------------------------------------------------------
ShowCaret:
        TST.B     teActive(A3)
        BEQ.W     noDrawIt
        MOVE.W    teSelStart(A3),D0
        CMP.W     teSelEnd(A3),D0
        BNE.S     noDrawIt                      ; there is a selection: no caret
        ST        teCarAct(A3)

;---------------------------------------------------------------------------------------------------
; DrawCaret                                                                                 $0169A8
;
; Draws the caret, if it is not on the screen.
;
; In:    A3.L  the TextEdit record
; Out:   teCarOn  $FF: the caret is on the screen
; Uses:  A0, A1, and what teCarHook and the grafProcs of the port change, but not D0-D7
; Name:  Apple, StyledTextEdit.a:4883
; Apple: Toolbox/TextEdit/StyledTextEdit.a:4883-4888
;---------------------------------------------------------------------------------------------------
DrawCaret:
        TST.B     teCarOn(A3)
        BNE.S     noDrawIt
        ST        teCarOn(A3)
ForceCaret:
        BRA.S     DrawIt                        ; draws it always

;---------------------------------------------------------------------------------------------------
; HideCaret                                                                                 $0169B4
;
; Stops the caret: TEIdle does not flash it, and the routine removes it from the screen. If the
; record is not active, the routine does nothing.
;
; In:    A3.L  the TextEdit record
; Out:   teCarAct  0
;        teCarOn  0
; Uses:  A0, A1, and what teCarHook and the grafProcs of the port change, but not D0-D7
; Name:  Apple, StyledTextEdit.a:4890
; Apple: Toolbox/TextEdit/StyledTextEdit.a:4890-4899
;---------------------------------------------------------------------------------------------------
HideCaret:
        TST.B     teActive(A3)
        BEQ.W     noDrawIt
        SF        teCarAct(A3)
        TST.B     teCarOn(A3)
        BEQ.S     noDrawIt                      ; it is not on the screen
        SF        teCarOn(A3)

;---------------------------------------------------------------------------------------------------
; DrawIt                                                                                    $0169CA
;
; Inverts the caret at the start of the selection: one call draws it, and the next call removes it.
;
; In:    A3.L  the TextEdit record
; Out:   none
; Uses:  A0, A1, and what teCarHook and the grafProcs of the port change, but not D0-D7
; Name:  Apple, StyledTextEdit.a:4902
; Apple: Toolbox/TextEdit/StyledTextEdit.a:4902-4933
;---------------------------------------------------------------------------------------------------
DrawIt:
        MOVEM.L   D0-D7,-(SP)
        MOVE.W    teSelStart(A3),D3
        MOVE.W    D3,D4
        MOVEQ     #teCaretCode,D7
        BSR.W     DoText                        ; teSelRect = the rectangle of the caret
        MOVE.L    teCarHook(A3),D0              ; the flags of this MOVE tell CaretHook if there is a hook
        BSR.W     CaretHook
        MOVEM.L   (SP)+,D0-D7
noDrawIt:
        RTS

;---------------------------------------------------------------------------------------------------
; TEActivate                                                                                $0169E8
;
; Makes a record active: it highlights the selection. If the selection is empty, it permits the
; caret. TEIdle then draws the caret.
;
; PROCEDURE TEActivate(hTE: TEHandle)
;
; In:    4(SP).L  the TextEdit record
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:4940-4956
;---------------------------------------------------------------------------------------------------
TEActivate:
        BSR.W     StdEntry_TEXTEDIT
        TST.B     teActive(A3)
        BNE.S     TEActivate.goGoHome           ; it is active
        MOVE.W    teSelStart(A3),D0
        CMP.W     teSelEnd(A3),D0
        BNE.S     TEActivate.active             ; a selection: no caret
        ST        teCarAct(A3)
TEActivate.active:
        ST        teActive(A3)                  ; HiLite works only for an active record
        BSR.W     HiLite                        ; draws the highlight
TEActivate.goGoHome:
        BRA.S     goHome_TEXTEDIT

;---------------------------------------------------------------------------------------------------
; TEDeactivate                                                                              $016A0A
;
; Makes a record not active: it removes the caret or the highlight from the screen. The selection
; does not change.
;
; PROCEDURE TEDeactivate(hTE: TEHandle)
;
; In:    4(SP).L  the TextEdit record
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:4958-4968
;---------------------------------------------------------------------------------------------------
TEDeactivate:
        BSR.W     StdEntry_TEXTEDIT
        TST.B     teActive(A3)
        BEQ.S     goHome_TEXTEDIT               ; it is not active
        BSR.S     HideCaret
        BSR.W     HiLite                        ; removes the highlight, while the record is active
        SF        teActive(A3)
        BRA.S     goHome_TEXTEDIT

;---------------------------------------------------------------------------------------------------
; TEIdle                                                                                    $016A20
;
; Flashes the caret. A program calls it frequently. If the time in CaretTime is not over, the
; routine does nothing.
;
; PROCEDURE TEIdle(hTE: TEHandle)
;
; In:    4(SP).L  the TextEdit record
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:4975-4999
;---------------------------------------------------------------------------------------------------
TEIdle:
        BSR.W     StdEntry_TEXTEDIT
        TST.B     teCarAct(A3)
        BEQ.S     goHome_TEXTEDIT               ; no caret
        SUBQ.W    #4,SP
        _TickCount
        MOVEA.L   (SP)+,A0                      ; A0 = the time now, in ticks
        CMPA.L    teCarTime(A3),A0
        BCS.S     goHome_TEXTEDIT               ; too early
        ADDA.L    CaretTime,A0
        MOVE.L    A0,teCarTime(A3)              ; time of the next change
        BSR.S     DrawIt                        ; inverts the caret
        NOT.B     teCarOn(A3)
goHome_TEXTEDIT:
        BRA.W     epilog4

;---------------------------------------------------------------------------------------------------
; TEPASTE                                                                                   $016A48
;
; Replaces the selection with the text of the scrap. The new text gets the style that is at the
; selection. To paste the styles also, a program calls iTEStylPaste.
;
; PROCEDURE TEPaste(hTE: TEHandle)
;
; In:    4(SP).L  the TextEdit record
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:5006-5012
;---------------------------------------------------------------------------------------------------
TEPASTE:
        BSR.W     StdEntry_TEXTEDIT
        MOVEQ     #0,D7                         ; without the styles of the scrap
        BSR.W     DoPaste
        BRA.S     goHome_TEXTEDIT

;---------------------------------------------------------------------------------------------------
; DoPaste                                                                                   $016A54
;
; Gets the text of the scrap and puts it into the record. For a TEStylNew record, the text comes
; from the desk scrap ('TEXT'). For a TENew record, it comes from the TextEdit scrap. TECopy writes
; to the same places.
;
; The routine does not compare the new length with the limit of 32767 characters. A longer text
; makes teLength incorrect, from the desk scrap and also from the TextEdit scrap.
;
; There is a fault for a TEStylNew record if the desk scrap has no text. The routine then keeps the
; selection. For a TENew record, it removes the selected text. The source of 1994 has the same
; (TextEdit.a:10562-10563).
;
; In:    A3.L, A4.L  the TextEdit record and its handle
;        D7.W  not 0: paste the styles of the desk scrap also
; Out:   A3.L  the address of the record, which can move
; Uses:  D0-D7, A0-A4, and what teWordBreak, teCarHook and the grafProcs of the port change. A4
;        changes only if ZeroScrap gives an error in FailSafe
; Name:  Apple, StyledTextEdit.a:5015
; Apple: Toolbox/TextEdit/StyledTextEdit.a:5015-5065
;---------------------------------------------------------------------------------------------------
DoPaste:
        TST.W     teSize(A3)
        BPL.S     DoPaste.textEditScrap
        ; A TEStylNew record. Get the text of the desk scrap into a temporary block.
        MOVEQ     #0,D0
        BSR.W     MyNewHandle                   ; 0 bytes
        MOVE.L    A0,D6                         ; D6 = the block
        MOVE.L    A0,-(SP)                      ; keeps it for the release
        SUBQ.L    #4,SP                         ; space for the offset from _GetScrap
        MOVEA.L   SP,A1
        SUBQ.L    #4,SP                         ; space for the result
        MOVE.L    A0,-(SP)
        MOVE.L    #'TEXT',-(SP)
        MOVE.L    A1,-(SP)
        ; If there is no scrap and no memory for one, _GetScrap gives incorrect values in D2-D7 and
        ; A2-A4 (see FailSafe). The exit of TextEdit loads A3 and A4 again, thus there is no damage.
        _GetScrap                               ; GetScrap(hDest, theType, offset)
        MOVE.L    (SP)+,D0                      ; D0 = length of the text, or an error
        ADDQ.L    #4,SP                         ; the offset has no use
        TST.L     D0
        BLE.S     DoPaste.release               ; no text: go to the exit
        MOVE.L    D0,D5                         ; D5 = length
        MOVEA.L   D6,A0
        _HLock
        MOVE.L    (A0),D6                       ; D6 = address of the text
        BSR.W     PasteGuts
DoPaste.release:
        MOVEA.L   (SP)+,A0
        _DisposHandle
        BRA.S     DoPaste.exit
DoPaste.textEditScrap:
        MOVEA.L   TEScrpHandle,A0
        _HLock
        MOVE.L    (A0),D6                       ; D6 = address of the text
        MOVEQ     #0,D5
        MOVE.W    TEScrpLength,D5               ; D5 = length
        BSR.S     PasteGuts
        MOVEA.L   TEScrpHandle,A0
        _HUnlock
DoPaste.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; iTEStylPaste                                                                              $016AA8
;
; TEDispatch, selector 0. Replaces the selection with the text and the styles of the desk scrap. For
; a TENew record, it does the same as TEPaste.
;
; PROCEDURE TEStylPaste(hTE: TEHandle)
;
; Name:  Apple, StyledTextEdit.a:5080
; In:    A3.L, A4.L  the TextEdit record and its handle
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:5080-5085
; Doc:   Inside Macintosh V, TextEdit, TEStylPaste
;---------------------------------------------------------------------------------------------------
iTEStylPaste:
        MOVEQ     #1,D7                         ; with the styles of the scrap
        BSR.S     DoPaste
        MOVEQ     #6,D0                         ; bytes of arguments: the handle and the selector
        BRA.W     StdExit2

;---------------------------------------------------------------------------------------------------
; PasteGuts                                                                                 $016AB2
;
; Replaces the selected text with other text, and draws the result. The paste routines use it, and
; TEKey uses it for each character that it puts into the text.
;
; The routine ignores the result of _Munger. If there is no memory for the text, teLength and the
; selection are for the new text, and do not agree with the block. The next
; TextEdit call corrects these, but not teLines.
;
; In:    A3.L, A4.L  the TextEdit record and its handle
;        D5.L  number of new characters
;        D6.L  address of the new text
;        D7.W  not 0: use the styles of the desk scrap
; Out:   teSelStart, teSelEnd  the 2 are after the new text
;        A3.L  the address of the record, which can move
; Uses:  D0-D4, D7, A0-A3, and what teWordBreak, teCarHook and the grafProcs of the port change
; Name:  Apple, StyledTextEdit.a:5151
; Apple: Toolbox/TextEdit/StyledTextEdit.a:5151-5199
;---------------------------------------------------------------------------------------------------
PasteGuts:
        MOVE.W    D7,-(SP)                      ; keeps the flag
        BSR.W     HideCaret
        BSR.W     HiLite                        ; removes the highlight
        ; Change the StyleRuns first, while teSelStart and teSelEnd have the initial selection.
        TST.W     teSize(A3)
        BPL.S     PasteGuts.text
        TST.W     (SP)
        BEQ.S     PasteGuts.sameStyle
        BSR.W     PasteStyle
        BRA.S     PasteGuts.text
PasteGuts.sameStyle:
        BSR.W     ExtendStyle                   ; the style at the selection is for the new text also
        ; Replace the text.
PasteGuts.text:
        BSR.W     SelSort
        MOVE.W    D0,D7
        SUB.W     (A2),D7                       ; D7 = length of the selection
        BSR.W     MungeSetup                    ; puts the first Munger arguments on the stack
        MOVE.W    D7,-(SP)                      ; length of the text to replace. The 2 words are one long word.
        CLR.W     -(SP)
        MOVE.L    D6,-(SP)                      ; the new text
        MOVE.L    D5,-(SP)                      ; its length
        _Munger
        ADDQ.L    #4,SP                         ; removes the result
        MOVEA.L   teTextH(A3),A0
        _HLock
        SUB.W     D7,teLength(A3)
        ADD.W     D5,teLength(A3)
        SUB.W     D5,D7                         ; D7 = last length - new length, for XReCalLines
        BSR.W     RecalDraw                     ; the selection is the initial one: XReCalLines uses it
        LEA       teSelStart(A3),A0
        ADD.W     D5,(A0)                       ; after the new text
        MOVE.W    (A0)+,(A0)                    ; the end is the same: an empty selection
        BSR.W     ShowCaret
        BSR.W     SelView                       ; scrolls to the selection, if TEAutoView permits it
        ADDQ.L    #2,SP                         ; removes the flag
        RTS

;---------------------------------------------------------------------------------------------------
; PasteStyle                                                                                $016B10
;
; Puts the styles of the desk scrap ('styl') into the StyleRuns of a record, for a text that
; replaces the selection. If the scrap has no 'styl' data, the new text gets the style that is at
; the selection.
;
; There is a fault when the routine looks for an equal style. FindStyle ($016C4E) compares from
; offset 6 of a style, the font. But this routine gives it the address of a scrap record, where
; offset 6 is the ascent (see CopyGuts). Thus it finds no equal style, and each paste
; adds its styles to styleTab again. With the address + 2, as for the new style below, the
; comparison is correct.
;
; A paste at offset 0 keeps the first StyleRun, but it has no text. SetLineHite uses its height for
; the first line.
;
; There is also a fault for 'styl' data with 0 records. The loop has its test at the end, thus it
; goes 65536 times. It reads after the block of the scrap and writes after the block of the
; StyleRuns. TECopy does not make such data. The source of 1994 has the same loop
; (TextEdit.a:10845-10877).
;
; In:    A3.L, A4.L  the TextEdit record and its handle
;        D5.W  number of new characters
; Out:   A3.L  the address of the record, which can move
; Uses:  D0, D1, D7, A0, A1, A3. D7 changes only if ZeroScrap gives an error in FailSafe
; Name:  Apple, StyledTextEdit.a:5218. In this form, the code of PstStylGuts (:5288) is in it
; Apple: Toolbox/TextEdit/StyledTextEdit.a:5218-5267 and 5288-5360, a later version
;---------------------------------------------------------------------------------------------------
PasteStyle:
        TST.W     teSize(A3)
        BPL.W     PasteStyle.EndPStyl
        MOVEM.L   D2-D6/A2/A4,-(SP)
        BSR.W     SelSort
        MOVE.W    D0,D4                         ; D4 = end of the selection
        SWAP      D0
        MOVEQ     #0,D3
        MOVE.W    D0,D3                         ; D3 = its start
        MOVEQ     #0,D0                         ; 0 bytes
        BSR.W     MyNewHandle
        MOVEA.L   A0,A4                         ; A4 = the block
        MOVE.L    A0,-(SP)                      ; keeps it for the release
        SUBQ.L    #4,SP                         ; space for the offset from _GetScrap
        MOVEA.L   SP,A1
        SUBQ.L    #4,SP                         ; space for the result
        MOVE.L    A0,-(SP)
        MOVE.L    #'styl',-(SP)
        MOVE.L    A1,-(SP)
        _GetScrap                               ; GetScrap(hDest, theType, offset)
        MOVE.L    (SP)+,D0                      ; D0 = length of the data, or an error
        ADDQ.L    #4,SP                         ; the offset has no use
        TST.L     D0
        BPL.S     PasteStyle.haveStyles
        BSR.W     ExtendStyle                   ; no 'styl' data
        BRA.W     PasteStyle.release
        ; Remove the StyleRuns of the selection. Then make space for the new ones, between the
        ; StyleRun before the selection and the next one. If none starts at D3, copy the first one.
PasteStyle.haveStyles:
        MOVEA.L   A4,A0
        _HLock
        MOVE.W    D3,D0
        MOVE.W    D4,D1
        BSR.W     DeleteStyle                   ; D3 = start, D4 = end
        BSR.S     PstStylGuts                   ; puts the StyleRuns of the scrap in
PasteStyle.release:
        MOVEA.L   (SP)+,A0
        _DisposHandle
        MOVEM.L   (SP)+,D2-D6/A2/A4
PasteStyle.EndPStyl:
        RTS

;---------------------------------------------------------------------------------------------------
; PstStylGuts                                                                               $016B6C
;
; Puts the StyleRuns of 'styl' data into the record, at a text offset. PasteStyle and TEStylInsert
; use it. The caller puts the text in.
;
; There is a fault: the routine writes stCount into the 'styl' data. The position is the low word of
; scrpStartChar. If FindStyle does not find the style of a record, the offset in the record thus
; becomes 1. This usually occurs for all records (see PasteStyle). A program that uses the same
; data for a second TEStylInsert gets incorrect StyleRuns. The Portable writes stCount into the
; table.
;
; Name:  Apple, StyledTextEdit.a:5288
; In:    A4.L  handle of the 'styl' data, locked
;        D3.L  the text offset. The code adds the full long, thus the high word must be 0
;        D5.W  change of the text length, for the StyleRuns after it
;        A3.L  the TextEdit record
; Out:   none
;---------------------------------------------------------------------------------------------------
PstStylGuts:
        MOVE.W    D3,D0
        SUBQ.W    #1,D0                         ; the character before the selection
        BSR.W     GetCurStyle                   ; A0 = its StyleRun
        MOVE.W    D0,D4                         ; D4 = the number of this StyleRun
        MOVEA.L   (A4),A4
        MOVE.W    (A4),D2                       ; D2 = scrpNStyles
        LEA       scrpStyleTab(A4),A4           ; A4 = the first scrap record
        MOVE.W    D3,D0
        BSR.W     DupStyle                      ; makes a StyleRun at D3 with the same style, if none starts there
        ADD.W     D2,D4                         ; D4 = the number of the last new StyleRun
        ADDQ.L    #stStartSize,A0
        BSR.W     MakeRoom                      ; space for D2 StyleRuns
        MOVEA.L   A0,A2                         ; A2 = the first one
        MOVEA.L   teStylesH(A3),A0              ; A2 is an address in this block
        _HLock
        ; For each scrap record: find its style in styleTab, or add it. Then write the StyleRun.
PstStylGuts.nextRecord:
        MOVE.L    (A4),D1                       ; scrpStartChar
        ADD.L     D3,D1                         ; D1 = offset in the text of the record
        CMPI.L    #$FFFF,D1
        BHI.S     PstStylGuts.skip              ; too large for a text offset
        MOVE.W    D1,-(SP)
        MOVEA.L   A4,A0                         ; FindStyle gets the start of the scrap record: see PasteStyle
        BSR.W     FindStyle                     ; D0 = style number, high word 1 = found
        TST.L     D0
        BNE.S     PstStylGuts.haveStyle
        MOVEA.L   A4,A0
        ADDQ.L    #2,A0                         ; from here the scrap record has the format of stCount and its style
        MOVE.W    #1,(A0)                       ; stCount = 1
        BSR.W     AddStyle                      ; D0 = number of the new style
PstStylGuts.haveStyle:
        MOVE.W    (SP)+,D1
        MOVE.W    D1,(A2)+                      ; startChar
        MOVE.W    D0,(A2)+                      ; styleIndex
PstStylGuts.skip:
        ADDA.W    #scrpRecSize,A4
        SUBQ.W    #1,D2
        BNE.S     PstStylGuts.nextRecord
        SUBQ.W    #stStartSize,A2               ; A2 = the last new StyleRun
        MOVEA.L   teStylesH(A3),A0
        _HUnlock
        MOVEA.L   A2,A0
        MOVE.W    D4,D0
        BSR.W     RecalStStarts                 ; moves the starts after it by D5
        BSR.W     ConcatStyles                  ; makes one StyleRun from neighbors with the same style
        RTS

;---------------------------------------------------------------------------------------------------
; MakeRoom                                                                                  $016BDC
;
; Makes space for more StyleRuns in the block of teStylesH. The block starts with a header of
; stBaseSize bytes. Then comes the array of StyleRuns. Each has a start offset (startChar) and the
; number of a style (styleIndex). One more StyleRun at the end is not real: its startChar is the end
; of the text, or the text length + 1 (see DupStyle).
;
; In:    D2.W  number of new StyleRuns
;        A0  address in the array where the space starts
;        A3  the TextEdit record
; Out:   A0  the same position in the array, at its new address
;        nRuns  increased by D2. The block has a lock.
; Uses:  D0, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:5379-5414
;---------------------------------------------------------------------------------------------------
MakeRoom:
        MOVEM.L   D2-D3/A2,-(SP)
        MOVEA.L   A0,A2
        MOVEA.L   teStylesH(A3),A0
        _HUnlock
        MOVEA.L   (A0),A1
        MOVEQ     #1,D0                         ; 1 more for the StyleRun at the end
        ADD.W     (A1),D0
        ADD.W     D2,(A1)
        LSL.L     #2,D0                         ; 4 bytes for each StyleRun
        MOVE.L    D0,D3                         ; D3 = size of the array before the change
        ADDI.L    #stBaseSize,D0                ; add the header
        LEA       runs(A1),A1
        SUBA.L    A1,A2                         ; A2 = offset in the array: the block can move
        SUB.L     A2,D3                         ; D3 = bytes after that offset
        EXT.L     D2
        LSL.L     #2,D2                         ; D2 = size of the new space
        ADD.L     D2,D0
        BSR.W     MySetHandleSize               ; changes the size. There is no return if the memory is full
        MOVEA.L   (A0),A1
        LEA       runs(A1),A1
        ADDA.L    A2,A1                         ; the position at its new address
        _HLock
        MOVEA.L   A1,A0
        ADDA.L    D2,A1                         ; the destination is after the new space
        MOVE.L    D3,D0
        _BlockMove
        MOVEM.L   (SP)+,D2-D3/A2
        RTS

;---------------------------------------------------------------------------------------------------
; DupStyle                                                                                  $016C24
;
; Divides a StyleRun at a text offset. The last part becomes a new StyleRun with the same style. If
; the next StyleRun starts at that offset, the routine makes no change. If the StyleRun at A0 starts
; at the offset, its first part has no text.
;
; There is a fault if the end mark of the StyleRuns is at the text length + 1. TEStylNew puts it
; there, and TESetText puts it at the text length. At the end of the text, the routine then makes a
; StyleRun with the last style and without text. This style is the one that TEGetStyle gives at the
; end. After TEDelete of all the text, the next characters get it.
;
; In:    D0.W  text offset
;        A0  the StyleRun that has this offset
;        A3  the TextEdit record
; Out:   A0  the StyleRun before the offset, at its new address. The StyleRun at 4(A0) starts at the
;            offset.
; Uses:  D0, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:5433-5458
;---------------------------------------------------------------------------------------------------
DupStyle:
        MOVE.L    D2,-(SP)
        MOVEA.L   A0,A1
        ADDQ.L    #stStartSize,A0               ; the next StyleRun
        CMP.W     (A0),D0
        BEQ.S     DupStyle.done                 ; a StyleRun starts here: do not divide
        MOVE.W    D0,-(SP)
        MOVEQ     #1,D2                         ; 1 new StyleRun
        BSR.S     MakeRoom
        MOVEA.L   A0,A1                         ; the block can move: calculate the address of the first part again
        SUBQ.W    #stStartSize,A1
        MOVE.W    (SP)+,(A0)                    ; the new StyleRun starts at the offset
        MOVE.W    styleIndex(A1),D0
        MOVE.W    D0,styleIndex(A0)
        BSR.W     GetStyle                      ; A0 = the STElement
        ADDQ.W    #1,(A0)                       ; stCount: one more StyleRun uses this STElement
DupStyle.done:
        MOVE.L    (SP)+,D2
        MOVEA.L   A1,A0
        RTS

;---------------------------------------------------------------------------------------------------
; FindStyle                                                                                 $016C4E
;
; Looks for a style in styleTab. This table has one STElement for each different style, and each
; StyleRun gives its number. If the routine finds the style, it also counts the new user.
;
; Name:  Apple, StyledTextEdit.a:5480
; In:    A0  an STElement with the style
;        A3  the TextEdit record
; Out:   D0.L  $10000 + the number of the STElement, or 0 if the table does not have it
;        A0  the STElement in the table, if D0 is not 0. If D0 is 0, A0 is not the input value.
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:5480-5517. The comment there says that A0 does not
;        change. This is not true.
;---------------------------------------------------------------------------------------------------
FindStyle:
        MOVE.L    D2,-(SP)
        MOVEA.L   teStylesH(A3),A1
        MOVEA.L   (A1),A1
        MOVE.W    nStyles(A1),D2
        MOVEA.L   styleTab(A1),A1
        MOVEA.L   (A1),A1
        LEA       stFont(A0),A0                 ; compare only font, face, size and color
        MOVE.W    D2,D1                         ; D1 = counter
FindStyle.next:
        TST.W     (A1)                          ; stCount = 0: the STElement is free
        BEQ.S     FindStyle.different
        BSR.W     CompareStyles
        TST.W     D0
        BEQ.S     FindStyle.found               ; the same style
FindStyle.different:
        ADDA.W    #stRecSize,A1
        SUBQ.W    #1,D1
        BNE.S     FindStyle.next
        MOVEQ     #0,D0                         ; not found
        BRA.S     FindStyle.done
        ; The high word of D0 is the flag. Thus STElement 0 is also different from "not found".
FindStyle.found:
        MOVEQ     #1,D0
        SWAP      D0
        SUB.W     D1,D2                         ; number = total - counter
        MOVE.W    D2,D0
        ADDQ.W    #1,(A1)                       ; stCount
        MOVEA.L   A1,A0
FindStyle.done:
        MOVE.L    (SP)+,D2
        RTS

;---------------------------------------------------------------------------------------------------
; CompareStyles                                                                             $016C8E
;
; Compares the font, face, size and color of 2 STElements.
;
; In:    A0  the address of stFont in one STElement
;        A1  the start of the other STElement
; Out:   D0.W  0 = the same
;        Z     set: the same
; Uses:  D0
; Apple: Toolbox/TextEdit/StyledTextEdit.a:5535-5547
;---------------------------------------------------------------------------------------------------
CompareStyles:
        MOVEM.L   A0-A1,-(SP)
        LEA       stFont(A1),A1
        MOVEQ     #styleSize,D0                 ; also the counter: it is 0 only if all bytes are the same
CompareStyles.next:
        CMPM.B    (A0)+,(A1)+
        BNE.S     CompareStyles.done
        SUBQ.W    #1,D0
        BNE.S     CompareStyles.next
CompareStyles.done:
        MOVEM.L   (SP)+,A0-A1
        RTS

;---------------------------------------------------------------------------------------------------
; AddStyle                                                                                  $016CA6
;
; Puts a new STElement in styleTab. It uses the first free STElement, or makes the table larger. The
; caller sets stCount before the call.
;
; Name:  Apple, StyledTextEdit.a:5565
; In:    A0  the new STElement
;        A3  the TextEdit record
; Out:   D0.W  its number
; Uses:  D0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:5565-5609
;---------------------------------------------------------------------------------------------------
AddStyle:
        MOVEM.L   D2-D3/A2,-(SP)
        MOVEA.L   teStylesH(A3),A1
        MOVEA.L   (A1),A2
        MOVE.W    nStyles(A2),D0
        MOVE.W    D0,D3                         ; D3 = number of elements
        MOVEA.L   styleTab(A2),A1
        MOVEA.L   (A1),A1
AddStyle.next:
        TST.W     (A1)
        BEQ.S     AddStyle.haveSpace            ; stCount = 0: use this element again
        ADDA.W    #stRecSize,A1
        SUBQ.W    #1,D0
        BNE.S     AddStyle.next
        ; No free element: add one at the end.
        MOVE.L    A0,-(SP)
        ADDQ.W    #1,nStyles(A2)
        MOVEA.L   styleTab(A2),A0
        _GetHandleSize
        MOVE.L    D0,D2                         ; D2 = offset of the new element
        ADDI.L    #stRecSize,D0
        MOVEA.L   A0,A2
        BSR.W     MySetHandleSize               ; changes the size
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A2),A1
        ADDA.L    D2,A1                         ; A1 = the new element
        MOVEQ     #0,D0                         ; 0: the number is the total
AddStyle.haveSpace:
        SUB.W     D0,D3                         ; number = total - counter
        MOVEQ     #stRecSize,D0
        _BlockMove
        MOVE.W    D3,D0
        MOVEM.L   (SP)+,D2-D3/A2
        RTS

;---------------------------------------------------------------------------------------------------
; MungeSetup                                                                                $016CF8
;
; Puts the first arguments for _Munger on the stack. They select the text of the record, from the
; start of the selection. The caller adds the last 3 arguments: the length to replace, and the
; address and length of the new text.
;
; In:    A3  the TextEdit record
; Out:   on the stack: 4 bytes for the result, the text handle, the offset teSelStart, and 0 for the
;        pattern
;        The text has no lock.
; Uses:  D0, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:5616-5628
;---------------------------------------------------------------------------------------------------
MungeSetup:
        MOVEA.L   (SP)+,A1                      ; remove the return address: the arguments stay on the stack
        MOVEA.L   teTextH(A3),A0
        _HUnlock
        SUBQ.L    #4,SP
        MOVE.L    A0,-(SP)
        MOVE.W    teSelStart(A3),-(SP)          ; low word of the offset
        CLR.W     -(SP)                         ; high word of the offset
        CLR.L     -(SP)                         ; no pattern: replace at the offset
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; InsGuts                                                                                   $016D0E
;
; Puts new text in the record before the selection. It corrects the StyleRuns after it, but it does
; not calculate teLines. The new text gets the style of the character before it.
; At offset 0, it gets the style of the first StyleRun.
;
; Name:  Apple, StyledTextEdit.a:5693
; In:    D5.L  length of the new text
;        D6.L  address of the new text
;        D7.W  change in the text length, for RecalDraw
;        A3  the TextEdit record
; Out:   D7.W  decreased by the length
;        teLength  increased by the length. There is no check for the limit of 32767 characters.
; Uses:  D0, D1, D7, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:5693-5713. The later InsRsrved, with the style for an
;        empty selection, is not in this ROM.
;---------------------------------------------------------------------------------------------------
InsGuts:
        BSR.S     MungeSetup
        CLR.L     -(SP)                         ; replace 0 characters
        MOVE.L    D6,-(SP)
        MOVE.L    D5,-(SP)
        _Munger
        ADDQ.L    #4,SP                         ; the result is not necessary. A fault: no test for an error, but teLength changes below
        MOVEA.L   teTextH(A3),A0
        _HLock
        ADD.W     D5,teLength(A3)
        SUB.W     D5,D7
        TST.W     teSize(A3)                    ; negative: the record uses StyleRuns
        BPL.S     InsGuts.done                  ; no StyleRuns
        MOVE.W    teSelStart(A3),D0
        SUBQ.W    #1,D0                         ; the character before the selection
        BSR.W     GetCurStyle
        BSR.W     RecalStStarts                 ; add D5 to the start of each StyleRun after it
InsGuts.done:
        RTS

;---------------------------------------------------------------------------------------------------
; TEInsert                                                                                  $016D3C
;
; Puts text before the selection. The selection stays on the same characters as before.
;
; In:    4(SP).L  the TextEdit handle
;        8(SP).L  length of the text
;        12(SP).L  address of the text
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:5727-5746
;---------------------------------------------------------------------------------------------------
TEInsert:
        BSR.W     StdEntry_TEXTEDIT             ; A2 = the arguments, A3 = the record, A4 = its handle
        BSR.W     HideCaret                     ; removes the caret
        BSR.W     HiLite                        ; removes the highlight
        MOVEQ     #0,D7                         ; no text removed
        MOVEM.L   (A2)+,D5-D6                   ; D5 = length, D6 = address
        BSR.S     InsGuts
        BSR.W     RecalDraw                     ; calculate teLines, and draw
        ADD.W     D5,teSelStart(A3)             ; move the selection after the new text
        ADD.W     D5,teSelEnd(A3)
        BSR.W     ShowCaret                     ; shows the caret again
        BSR.W     HiLite                        ; shows the highlight again
epilog12:
        MOVEQ     #$C,D0                        ; bytes of arguments
        BRA.W     StdExit_TEXTEDIT

;---------------------------------------------------------------------------------------------------
; TEKey                                                                                     $016D6A
;
; Gives a character from the keyboard to the text. The character replaces the selection. Backspace
; removes the selection, or the character before it. The 4 arrow keys move the selection and make it
; empty.
;
; In:    4(SP).L  the TextEdit handle
;        8(SP).W  the character, in the low byte
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:5755-5860
;---------------------------------------------------------------------------------------------------
TEKey:
        BSR.W     StdEntry_TEXTEDIT
        ; This is an error: .downArrow and HideCaret use this value. With the caret at the end of a line,
        ; the up and down arrows start from the next line. The down arrow then goes 2 lines down.
        ; The caret at the end of the line stays on the
        ; screen.
        ST        teLftCaret(A3)
        _ObscureCursor                          ; no pointer until the mouse moves
        MOVE.W    (A2),D1
        CMPI.B    #8,D1                         ; backspace
        BEQ.S     TEKey.backspace
        ; Find the arrow keys. $1C = left, $1D = right, $1E = up, $1F = down.
        MOVEQ     #1,D2                         ; down
        MOVEQ     #downArrowChar,D0
        SUB.B     D1,D0
        BLT.S     TEKey.other                   ; not an arrow key
        BEQ.S     TEKey.downArrow               ; $1F: down
        SUBQ.B    #1,D0
        BEQ.S     TEKey.upArrow                 ; $1E: up
        SUBQ.B    #1,D0
        BEQ.S     TEKey.rightArrow              ; $1D: right
        SUBQ.B    #1,D0
        BEQ.S     TEKey.leftArrow               ; $1C: left
TEKey.other:
        BRA.S     TEKey.PasteChar               ; also the other control characters
TEKey.upArrow:
        MOVEQ     #-1,D2                        ; -1 = up
        ; Up and down have the effect of a click above or below the caret. The distance is the
        ; height of the line of the caret. For the up arrow this is incorrect if the heights are
        ; different. From a high line, the caret can go above more than one low line.
TEKey.downArrow:
        MOVE.W    D2,-(SP)
        MOVE.W    teSelStart(A3),D3
        MOVE.W    D3,D4
        MOVEQ     #-2,D7                        ; -2: find the position of the caret only
        BSR.W     DoText                        ; teSelRect = the caret
        MOVE.W    (SP)+,D2
        BSR.W     FindLineHite                  ; D1 = the height of its line
        MULS.W    D1,D2                         ; with the direction
        MOVE.L    teSelRect(A3),teSelPoint(A3)
        ADD.W     D2,teSelPoint(A3)             ; the vertical coordinate
        BSR.W     DoFind                        ; D6 = the offset at that point
        ST        teLftCaret(A3)
        BRA.S     TEKey.leftRight
TEKey.rightArrow:
        MOVE.W    teSelEnd(A3),D6
        ADDQ.W    #1,D6
        BRA.S     TEKey.leftRight
TEKey.leftArrow:
        MOVE.W    teSelStart(A3),D6
        BEQ.S     TEKey.leftRight               ; at the start of the text: no move
        SUBQ.W    #1,D6
TEKey.leftRight:
        EXT.L     D6                            ; start and end are the same offset
        MOVE.L    D6,-(SP)
        MOVE.L    D6,-(SP)
        MOVE.L    A4,-(SP)
        _TESetSelect                            ; also scrolls to the selection, if TEAutoView permits it
        BSR.W     DrawCaret                     ; show the caret before the next TEIdle, also in a record that is not active
        BRA.S     epilog6
TEKey.PasteChar:
        MOVE.L    A2,D6
        ADDQ.W    #1,D6                         ; D6 = address of the character: the low byte of the argument
        MOVEQ     #1,D5                         ; length 1
        MOVEQ     #0,D7                         ; 0: do not use the 'styl' data of the scrap
        BSR.W     PasteGuts                     ; replaces the selection
        BRA.S     epilog6
TEKey.backspace:
        MOVE.W    teSelStart(A3),D0
        CMP.W     teSelEnd(A3),D0
        BNE.S     TEKey.cutit                   ; not empty: remove the selection
        TST.W     D0
        BEQ.S     epilog6                       ; at the start of the text: no operation
        BSR.W     HideCaret                     ; removes the caret
        SUBQ.W    #1,teSelStart(A3)             ; select the character before the caret
TEKey.cutit:
        MOVE.L    A4,-(SP)
        _TEDelete
epilog6:
        MOVEQ     #6,D0                         ; bytes of arguments
        BRA.W     StdExit_TEXTEDIT

;---------------------------------------------------------------------------------------------------
; ExtendStyle                                                                               $016E0E
;
; Corrects the StyleRuns for text that replaces the selection. The new text gets the style of the
; first character of the selection. If the selection is empty, it gets the style of the character
; before it, or at offset 0 the style of the first StyleRun.
;
; In:    D5.W  length of the new text
;        A3  the TextEdit record
; Out:   none
; Uses:  D0, D1, A0, A1, A2
; Apple: Toolbox/TextEdit/StyledTextEdit.a:5875-5907
;---------------------------------------------------------------------------------------------------
ExtendStyle:
        MOVE.W    D5,-(SP)
        TST.W     teSize(A3)                    ; negative: the record uses StyleRuns
        BPL.S     ExtendStyle.done
        BSR.W     SelSort                       ; D0 = start and end of the selection
        MOVE.W    D0,D1                         ; D1 = end
        SWAP      D0                            ; D0 = start
        CMP.W     D0,D1
        BEQ.S     ExtendStyle.insert            ; empty: no StyleRuns to remove
        ; Keep the first character of the selection, because the new text must get its style. Thus
        ; one character of the new text is already in the StyleRuns.
        SUBQ.W    #1,D5
        ADDQ.W    #1,D0
        BSR.W     DeleteStyle                   ; removes the StyleRuns from D0 to D1
ExtendStyle.insert:
        TST.W     D5
        BEQ.S     ExtendStyle.done              ; no more change in length
        SUBQ.W    #1,D0                         ; the first character of the selection, or the one before it
        BSR.W     GetCurStyle
        BSR.W     RecalStStarts                 ; add D5 to the start of each StyleRun after it
ExtendStyle.done:
        MOVE.W    (SP)+,D5
        RTS

;---------------------------------------------------------------------------------------------------
; FindLineHite                                                                              $016E3C
;
; Gives the height of the line that has a text offset.
;
; In:    D3.W  text offset
;        A3  the TextEdit record
; Out:   D1.W  height of the line
; Uses:  D0, D1, A0
; Apple: Toolbox/TextEdit/StyledTextEdit.a:5924-5937
;---------------------------------------------------------------------------------------------------
FindLineHite:
        MOVE.L    A2,-(SP)
        LEA       teLines(A3),A2
        MOVE.W    D3,D0
        BSR.W     GetLine                       ; A2 = the line start in teLines
        BSR.W     PtrToLine                     ; D0 = line number
        BSR.W     GetHite
        MOVEA.L   (SP)+,A2
        RTS

;---------------------------------------------------------------------------------------------------
; TESetJust                                                                                 $016E54
;
; Sets the alignment of the text. It does not draw. The program must do this.
;
; In:    4(SP).L  the TextEdit handle
;        8(SP).W  the alignment: 0 = left or the direction of TESysJust, positive = center, negative
;                 = right. This ROM has no teForceLeft, see DoJust.
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:5947-5952
;---------------------------------------------------------------------------------------------------
TESetJust:
        BSR.W     StdEntry_TEXTEDIT
        MOVE.W    (A2),teJust(A3)
        BRA.S     epilog6

;---------------------------------------------------------------------------------------------------
; Refresh                                                                                   $016E5E
;
; Draws all lines that touch a rectangle, and then inverts the highlight and the caret. If they are
; in other lines and the clip region or the visible region does not prevent it, they go away.
;
; In:    A0  the rectangle, in local coordinates
;        A3  the TextEdit record
; Out:   none
; Uses:  D0, D1, D3, D4, D7, A0, A1, and what teCarHook and the grafProcs of the port change, but
;        not D2, D5 and D6
; Apple: Toolbox/TextEdit/StyledTextEdit.a:5963-5975
;---------------------------------------------------------------------------------------------------
Refresh:
        MOVEQ     #0,D3                         ; D3 and D4 = all the text: 0 to $FFFF
        MOVEQ     #-1,D4
        BSR.W     PinA0Rect                     ; makes D3 and D4 smaller: only the lines in the rectangle
        MOVEQ     #-1,D7                        ; -1: draw
        BSR.W     DoText
        BSR.W     HiLite                        ; highlight
        TST.B     teCarOn(A3)                   ; did the screen have the caret?
        BEQ.S     handyReturn
        BRA.W     ForceCaret                    ; draws it again

;---------------------------------------------------------------------------------------------------
; TEScroll                                                                                  $016E7A
;
; Moves the text in the view rectangle and draws the new part. It does not check for the end of the
; text. TEPinScroll does.
;
; In:    4(SP).L  the TextEdit handle
;        8(SP).W  vertical distance, positive = down
;        10(SP).W  horizontal distance, positive = to the right
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:5988-5998
;---------------------------------------------------------------------------------------------------
TEScroll:
        BSR.W     StdEntry_TEXTEDIT
        ; This clears teCarAct, and only Scroll sets it again. If both distances are 0, Scroll
        ; returns immediately. Then the caret is gone until the next call that shows it. Apple
        ; corrected this later.
        BSR.W     HideCaret                     ; removes the caret
        MOVE.L    (A2)+,D3                      ; D3 = vertical and horizontal distance
        BSR.S     Scroll
epilog8:
        MOVEQ     #8,D0                         ; bytes of arguments
        BRA.W     StdExit_TEXTEDIT

;---------------------------------------------------------------------------------------------------
; Scroll                                                                                    $016E8C
;
; Moves the destination rectangle and the bits in the view rectangle, and draws the new part.
;
; In:    D3.L  vertical distance in the high word, horizontal distance in the low word
;        A3  the TextEdit record
; Out:   none. The clip region of the port stays at the new part until the exit of the trap.
; Uses:  D0-D4, D7, A0-A2, and what teCarHook and the grafProcs of the port change, but not D5 and
;        D6
; Apple: Toolbox/TextEdit/StyledTextEdit.a:6001-6031. The branch for distance 0 goes to ActCaret
;        there.
;---------------------------------------------------------------------------------------------------
Scroll:
        TST.L     D3
        BEQ.S     handyReturn                   ; no move
        PEA       (A3)                          ; teDestRect
        MOVE.L    D3,-(SP)
        _OffsetRect
        SUBQ.W    #4,SP
        _NewRgn
        MOVEA.L   (SP)+,A2                      ; A2 = region for the part to draw
        PEA       teViewRect(A3)
        MOVE.L    D3,-(SP)
        MOVE.L    A2,-(SP)
        _ScrollRect
        BSR.W     ActCaret                      ; let the caret blink again
        MOVE.L    A2,-(SP)
        _SetClip                                ; draw only in the new part
        MOVEA.L   (A2),A0
        LEA       rgnBBox(A0),A0
        BSR.S     Refresh
        MOVE.L    A2,-(SP)
        _DisposRgn
handyReturn:
        RTS

;---------------------------------------------------------------------------------------------------
; ActCaret                                                                                  $016EBC
;
; Lets TEIdle show the caret again, if the record is active and the selection is empty. It does not
; draw.
;
; In:    A3  the TextEdit record
; Out:   teCarAct
; Uses:  D0
; Apple: Toolbox/TextEdit/StyledTextEdit.a:6035-6043
;---------------------------------------------------------------------------------------------------
ActCaret:
        TST.B     teActive(A3)
        BEQ.W     ActCaret.done
        MOVE.W    teSelStart(A3),D0
        CMP.W     teSelEnd(A3),D0
        BNE.S     ActCaret.done
        ST        teCarAct(A3)
ActCaret.done:
        RTS

;---------------------------------------------------------------------------------------------------
; TEPinScroll                                                                               $016ED4
;
; Scrolls as TEScroll, but stops at the edges of the text. The routine first makes the distances
; smaller, if necessary. A scroll up stops when the last line is at the bottom of the view. A scroll
; down stops when the first line is at the top. The same rule applies to the left and right edges of
; the destination rectangle. A fault can make a scroll up or to the left go too far (see below).
;
; In:    4(SP).L  the TextEdit handle
;        8(SP).W  vertical distance, positive = down
;        10(SP).W  horizontal distance, positive = to the right
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:6059-6127
;---------------------------------------------------------------------------------------------------
TEPinScroll:
        BSR.W     StdEntry_TEXTEDIT
        BSR.W     HideCaret                     ; removes the caret
        MOVE.W    (A2),D0                       ; D0 = vertical distance
        BPL.S     TEPinScroll.PinTop            ; the text goes down
        ; The text goes up. Find the bottom of the text. If the text ends with a return, there is
        ; one more line, which is empty.
        MOVE.W    teNLines(A3),D1
        MOVE.W    teLength(A3),D0
        TST.W     D0
        BEQ.S     TEPinScroll.lines             ; no text
        MOVEA.L   teTextH(A3),A0
        MOVEA.L   (A0),A0
        CMPI.B    #returnChar,-1(A0,D0.W)
        BNE.S     TEPinScroll.lines
        ADDQ.W    #1,D1
TEPinScroll.lines:
        MOVEQ     #0,D0                         ; from line 0
        BSR.W     GetLineHites                  ; D0 = the height of all the lines
        MOVE.W    D0,D1
        MOVE.W    (A2),D0
        ADD.W     (A3),D1                       ; teDestRect+top: D1 = bottom of the text
        SUB.W     teViewRect+bottom(A3),D1      ; D1 = the height that is below the view
        BLE.S     TEPinScroll.subtract          ; nothing is below: no scroll
        ADD.W     D1,D0
        BPL.S     TEPinScroll.pinH              ; sufficient text: keep the distance
        ; This is a bug: D0 is negative here, and it is the part of the distance that is too much.
        ; The code must subtract it. With ADD, the scroll goes farther than without the limit.
        ; Example: 5 pixels are below and the distance is -12. The result is -19, not -5. Apple
        ; corrected the vertical part later.
        ADD.W     D0,(A2)                       ; incorrect
        BRA.S     TEPinScroll.pinH
TEPinScroll.PinTop:
        MOVE.W    (A3),D1                       ; teDestRect+top
        SUB.W     teViewRect(A3),D1
        BPL.S     TEPinScroll.subtract          ; the first line is at the top or below it: no scroll
        ADD.W     D1,D0
        BMI.S     TEPinScroll.pinH              ; it stays above the top: keep the distance
TEPinScroll.subtract:
        SUB.W     D0,(A2)                       ; remove the part that is too much, or all
TEPinScroll.pinH:
        MOVE.W    h(A2),D0                      ; horizontal distance
        BPL.S     TEPinScroll.toRight           ; the text goes to the right
        MOVE.W    teDestRect+right(A3),D1
        SUB.W     teViewRect+right(A3),D1       ; D1 = the width that is outside the view
        BLE.S     TEPinScroll.subtractH         ; nothing: no scroll
        ADD.W     D1,D0
        BPL.S     TEPinScroll.pinDone           ; sufficient: keep the distance
        ADD.W     D0,h(A2)                      ; the same bug. TextEdit.a:13184-13185 corrects it
        BRA.S     TEPinScroll.pinDone
TEPinScroll.toRight:
        MOVE.W    teDestRect+left(A3),D1
        SUB.W     teViewRect+left(A3),D1
        BPL.S     TEPinScroll.subtractH         ; the left edge is in the view: no scroll
        ADD.W     D1,D0
        BMI.S     TEPinScroll.pinDone           ; it stays outside: keep the distance
TEPinScroll.subtractH:
        SUB.W     D0,h(A2)
TEPinScroll.pinDone:
        MOVE.L    (A2)+,D3                      ; D3 = both distances, with the limits
        BSR.W     Scroll
        BSR.W     ActCaret                      ; necessary if both are 0: then Scroll does nothing
        BRA.W     epilog8

;---------------------------------------------------------------------------------------------------
; TESelView                                                                                 $016F5E
;
; Scrolls the text to make the selection visible, if TEAutoView permits it.
;
; In:    4(SP).L  the TextEdit handle
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:6141-6146
;---------------------------------------------------------------------------------------------------
TESelView:
        BSR.W     StdEntry_TEXTEDIT
        BSR.S     SelView
        BRA.W     epilog4

;---------------------------------------------------------------------------------------------------
; SelView                                                                                   $016F68
;
; Scrolls the text if TEAutoView permits it and the start of the selection is not in the view. The
; start then goes to the
; bottom right corner of the view, or as near as TEPinScroll permits.
;
; Name:  Apple, StyledTextEdit.a:6149
; In:    A3  the TextEdit record
;        A4  its handle
; Out:   none
; Uses:  D0, D1, D3, D4, D7, A0-A2
; Apple: Toolbox/TextEdit/StyledTextEdit.a:6149-6202. The flag is in a different place there.
;---------------------------------------------------------------------------------------------------
SelView:
        BTST      #teFAutoPos,TEFlags(A3)
        BEQ.S     SelView.Exit                  ; no automatic scroll
        BSR.W     SelSort
        MOVE.W    teSelStart(A3),D3
        MOVE.W    D3,D4
        MOVEQ     #-2,D7                        ; -2: find the position of the caret only
        BSR.W     DoText
        MOVE.L    teSelRect(A3),D7              ; D7 = its top left point
        ; Make a copy of the view rectangle in TempRect. Its bottom goes up by one line, and its
        ; right side goes left by 1 pixel for the caret. If the caret point is in this smaller
        ; rectangle, the full caret is visible.
        LEA       TempRect+8,A2
        LEA       teViewRect+8(A3),A0
        MOVE.L    -(A0),-(A2)
        MOVE.L    -(A0),-(A2)
        MOVE.W    teSelStart(A3),D3             ; not necessary: XDoText gives D3 back
        BSR.W     FindLineHite                  ; D1 = the height of the line of D3. The caret can be on the line before
        SUB.W     D1,bottom(A2)
        SUBQ.W    #1,right(A2)
        SUBQ.W    #2,SP
        MOVE.L    D7,-(SP)
        MOVE.L    A2,-(SP)
        _PtInRect
        TST.B     (SP)+
        BNE.S     SelView.Exit                  ; visible: no scroll
        ; Calculate (bottom right - top left) + top left - caret. The first two steps cancel: the
        ; sum is the bottom right corner again. Apple's comment says that this centers the caret,
        ; but the code does not divide by 2.
        MOVE.L    (A2)+,-(SP)                   ; top left
        MOVE.L    (A2),-(SP)                    ; bottom right
        MOVE.L    -(A2),-(SP)                   ; top left
        PEA       4(SP)
        _SubPt                                  ; the size
        PEA       4(SP)
        _AddPt                                  ; bottom right again
        MOVE.L    D7,-(SP)                      ; the caret
        PEA       4(SP)
        _SubPt                                  ; the distance from the caret to the corner
        MOVE.L    A4,-(SP)                      ; the 2 distances on the stack are the first arguments
        _TEPinScroll
SelView.Exit:
        RTS

;---------------------------------------------------------------------------------------------------
; TEAutoView                                                                                $016FCC
;
; Permits or prevents the automatic scroll of a TextEdit record.
;
; In:    4(SP).L  the TextEdit handle
;        8(SP).B  Boolean: true = permit
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:6213-6231. The flag is in a different place there.
;---------------------------------------------------------------------------------------------------
TEAutoView:
        BSR.W     StdEntry_TEXTEDIT
        TST.B     (A2)+
        BEQ.S     TEAutoView.off
        BSET      #teFAutoPos,TEFlags(A3)
        BRA.S     TEAutoView.set
TEAutoView.off:
        BCLR      #teFAutoPos,TEFlags(A3)
TEAutoView.set:
        BRA.W     epilog6

;---------------------------------------------------------------------------------------------------
; DefClikProc                                                                               $016FE6
;
; The usual routine in teClikProc. TEClick calls it again and again while the user drags. If the
; mouse is outside the view, the routine scrolls the text by one line height, also for a horizontal
; scroll. The flag of TEAutoView must be 1. TENew and TEStylNew put its address in each record.
;
; Name:  Apple, StyledTextEdit.a:6250
; In:    A3  the TextEdit record
;        A6  the stack frame of the trap: 8(A6) = the TextEdit handle
;        thePort  the port of the record
; Out:   condition code NE: TEClick continues
; Uses:  none
; Apple: Toolbox/TextEdit/StyledTextEdit.a:6250-6322
;---------------------------------------------------------------------------------------------------
DefClikProc:
        MOVEM.L   D0-A4,-(SP)
        BTST      #teFAutoPos,TEFlags(A3)
        BEQ.S     DefClikProc.doneAuto          ; no automatic scroll
        LEA       teViewRect+8(A3),A0
        LEA       TempRect+8,A2
        MOVE.L    -(A0),-(A2)                   ; TempRect = the view rectangle
        MOVE.L    -(A0),-(A2)
        SUBQ.W    #4,SP
        MOVE.L    SP,-(SP)
        _GetMouse
        MOVE.W    (SP)+,D6                      ; vertical
        MOVE.W    (SP)+,D7                      ; horizontal
        MOVEQ     #0,D4                         ; D4 = horizontal distance
        MOVE.W    teLineHite(A3),D1             ; D1 = vertical distance
        BPL.S     DefClikProc.compare           ; all lines have this height
        ; A negative teLineHite: each line has its own height. Use the height of the line at
        ; the mouse, but not below teDestRect. If that is below the last line, there is no scroll.
        MOVE.W    D6,D0
        CMP.W     teDestRect+bottom(A3),D0
        BLE.S     DefClikProc.find
        MOVE.W    teDestRect+bottom(A3),D0
DefClikProc.find:
        BSR.W     PtToLine                      ; D0 = line number
        BGE.S     DefClikProc.doneAuto          ; below the last line
        BSR.W     GetHite                       ; D1 = its height
DefClikProc.compare:
        CMP.W     (A2)+,D6                      ; top
        BLT.S     DefClikProc.scrollUp          ; above the view: the text goes down
        CMP.W     (A2)+,D7                      ; left
        BLT.S     DefClikProc.scrollLeft
        CMP.W     (A2)+,D6                      ; bottom
        BGT.S     DefClikProc.scrollDown
        CMP.W     (A2)+,D7                      ; right
        BGT.S     DefClikProc.scrollRight
        ; MOVEM does not change the condition codes. The caller gets its D0 back and also the NE
        ; from the MOVEQ.
DefClikProc.doneAuto:
        MOVEQ     #1,D0
        MOVEM.L   (SP)+,D0-A4
        RTS
DefClikProc.scrollDown:
        NEG.W     D1                            ; the text goes up
DefClikProc.scrollUp:
        BRA.S     DefClikProc.scrollEm
DefClikProc.scrollRight:
        NEG.W     D1                            ; the text goes to the left
DefClikProc.scrollLeft:
        EXG       D4,D1                         ; the distance is horizontal, the vertical distance is 0
DefClikProc.scrollEm:
        MOVE.W    D4,-(SP)                      ; horizontal
        MOVE.W    D1,-(SP)                      ; vertical
        ; A bug: this is the frame of the trap only if TEClick calls the routine directly. A click
        ; procedure of a program can make a new frame and then call this routine. Then this
        ; long is not the handle, but _TEPinScroll uses it as the handle.
        MOVE.L    inHandle(A6),-(SP)            ; the TextEdit handle
        _TEPinScroll
        BRA.S     DefClikProc.doneAuto

;---------------------------------------------------------------------------------------------------
; GetCurStyle                                                                               $017052
;
; Finds the StyleRun that has a character. It uses a binary search in the array of StyleRuns. Before
; the call, many callers subtract 1 from the start of the selection, to get the style of the
; character before it.
; There is a fault for more than 8,192 StyleRuns. The index in the array is D4.W, a word with sign.
; Thus it is negative for the StyleRuns 8,192 to 16,383. The routine then reads memory before the
; array, and can give an incorrect StyleRun.
;
; In:    D0.W  text offset of the character. $FFFF (before the start of the text) gives the first
;              StyleRun.
;        A3  the TextEdit record
; Out:   D0.W  number of the StyleRun
;        A0  its address
; Uses:  D0, A0
; Apple: Toolbox/TextEdit/StyledTextEdit.a:6342-6392
;---------------------------------------------------------------------------------------------------
GetCurStyle:
        MOVEM.L   D1-D4,-(SP)
        ; Look for the first StyleRun that starts after the character. The StyleRun before it is the
        ; result.
        ADDQ.W    #1,D0
        MOVE.W    D0,D2                         ; D2 = the offset to look for
        MOVEA.L   teStylesH(A3),A0
        MOVEA.L   (A0),A0
        MOVE.W    (A0),D1                       ; nRuns: D1 = high limit
        LEA       runs(A0),A0
        MOVEQ     #0,D0                         ; D0 = low limit
GetCurStyle.search:
        CMP.W     D0,D1
        BEQ.S     GetCurStyle.found             ; the limits are equal: D0 is the result of the search
        MOVE.W    D1,D3
        ADD.W     D0,D3
        LSR.W     #1,D3                         ; D3 = the middle
        MOVEQ     #0,D4
        MOVE.W    D3,D4                         ; the long has no use: the CMP below uses only D4.W
        LSL.L     #2,D4
        CMP.W     0(A0,D4.W),D2                 ; startChar
        BEQ.S     GetCurStyle.equal
        BLS.S     GetCurStyle.lowHalf           ; the StyleRun starts after the offset: use the low half
        MOVE.W    D3,D0                         ; use the high half, without the middle
        ADDQ.W    #1,D0
        BRA.S     GetCurStyle.search
GetCurStyle.lowHalf:
        MOVE.W    D3,D1
        BRA.S     GetCurStyle.search
GetCurStyle.equal:
        MOVE.W    D3,D0
GetCurStyle.found:
        TST.W     D0
        BEQ.S     GetCurStyle.address           ; the first StyleRun has none before it
        SUBQ.W    #1,D0                         ; the StyleRun before
GetCurStyle.address:
        MOVEQ     #0,D1
        MOVE.W    D0,D1
        LSL.L     #2,D1
        ADDA.L    D1,A0
        MOVEM.L   (SP)+,D1-D4
        RTS

;---------------------------------------------------------------------------------------------------
; GetNumStyles                                                                              $0170A0
;
; Counts the StyleRuns that have characters of a part of the text.
;
; In:    A0  the StyleRun that has the first character
;        D1.W  text offset of the end
;        A3  the TextEdit record
; Out:   D0.W  number of StyleRuns, 1 or more
; Uses:  D0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:6412-6436
;---------------------------------------------------------------------------------------------------
GetNumStyles:
        MOVE.L    A0,-(SP)
        MOVEA.L   teStylesH(A3),A1
        MOVEA.L   (A1),A1
        MOVEQ     #0,D0
        MOVE.W    (A1),D0                       ; nRuns
        LEA       runs(A1),A1
        LSL.L     #2,D0
        ADDA.L    D0,A1                         ; A1 = the StyleRun at the end, which is not real
        MOVEQ     #0,D0
GetNumStyles.count:
        ADDQ.L    #stStartSize,A0
        ADDQ.W    #1,D0
        CMPA.L    A0,A1
        BEQ.S     GetNumStyles.done             ; the end of the array
        CMP.W     (A0),D1
        BHI.S     GetNumStyles.count            ; it starts before the end of the part: count it
GetNumStyles.done:
        MOVEA.L   (SP)+,A0
        RTS

;---------------------------------------------------------------------------------------------------
; GetStyle                                                                                  $0170C6
;
; Gives the address of an STElement in the table of styles.
;
; In:    D0.W  its number
;        A3  the TextEdit record
; Out:   A0  its address. It is correct only until the memory moves.
; Uses:  D0, A0
; Apple: Toolbox/TextEdit/StyledTextEdit.a:6455-6463
;---------------------------------------------------------------------------------------------------
GetStyle:
        MULU.W    #stRecSize,D0
        MOVEA.L   teStylesH(A3),A0
        MOVEA.L   (A0),A0
        MOVEA.L   styleTab(A0),A0
        MOVEA.L   (A0),A0
        ADDA.L    D0,A0
        RTS

;---------------------------------------------------------------------------------------------------
; RecalStStarts                                                                             $0170DA
;
; Moves the start of all StyleRuns after a given StyleRun, because the length of the text changed.
; This includes the StyleRun at the end of the array, thus its start moves with the end of the text.
;
; In:    D0.W  number of the given StyleRun
;        A0  its address
;        D5.W  change of the length
;        A3  the TextEdit record
; Out:   none
; Uses:  D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:6482-6496
;---------------------------------------------------------------------------------------------------
RecalStStarts:
        MOVEA.L   teStylesH(A3),A1
        MOVEA.L   (A1),A1
        MOVE.W    (A1),D1                       ; nRuns
        SUB.W     D0,D1                         ; the number of StyleRuns after it, with the one at the end
        BLS.S     RecalStStarts.done
RecalStStarts.next:
        ADDQ.L    #stStartSize,A0
        ADD.W     D5,(A0)                       ; startChar
        SUBQ.W    #1,D1
        BNE.S     RecalStStarts.next
RecalStStarts.done:
        RTS

;---------------------------------------------------------------------------------------------------
; iTESetStyle                                                                               $0170F0
;
; TEDispatch, selector 1. Changes the style of the selected text. The mode tells which attributes to
; change: doFont, doFace, doSize, doColor. If the mode is only addSize, the routine adds tsSize to
; each size. If redraw is not 0, it also calculates the lines again, and draws.
;
; An empty selection or a TENew record gives no change. Inside Macintosh V tells that TextEdit keeps
; the style for an empty selection and gives it to the next text. This ROM does not do this.
;
; PROCEDURE TESetStyle(mode: INTEGER; newStyle: TextStyle; redraw: BOOLEAN; hTE: TEHandle)
;
; Name:  Apple, StyledTextEdit.a:6633
; In:    A2  the arguments: redraw.B and an empty byte, the address of newStyle, mode.W
;        A3  the TextEdit record
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:6633-6667. The later SetRsrved, with the style for an
;        empty selection, is not in this ROM.
; Doc:   Inside Macintosh V, TextEdit, TESetStyle and The Null-Style Record
;---------------------------------------------------------------------------------------------------
iTESetStyle:
        TST.W     teSize(A3)
        BPL.S     iTESetStyle.DontSet           ; no StyleRuns: no operation
        MOVE.W    (A2)+,D0
        ANDI.W    #$FF00,D0                     ; a Boolean is in the high byte of the word
        BNE.S     iTESetStyle.drawSet
        BSR.S     SetGuts_TEXTEDIT              ; redraw is false: only change the style
        BRA.S     iTESetStyle.DontSet
iTESetStyle.drawSet:
        MOVE.L    A2,-(SP)                      ; a procedure in teCarHook can change A2
        BSR.W     HideCaret                     ; removes the caret
        BSR.W     HiLite                        ; removes the highlight
        MOVEA.L   (SP)+,A2
        BSR.S     SetGuts_TEXTEDIT
        MOVEQ     #0,D7                         ; the text length does not change
        BSR.W     RecalDraw                     ; calculates teLines, and draws
        BSR.W     ShowCaret                     ; shows the caret again
        BSR.W     HiLite                        ; shows the highlight again
        BSR.W     SelView                       ; scrolls to the selection, if TEAutoView permits it
iTESetStyle.DontSet:
        MOVEQ     #$E,D0                        ; bytes of arguments
        BRA.W     StdExit2

;---------------------------------------------------------------------------------------------------
; SetGuts_TEXTEDIT                                                                          $017128
;
; Does the work of TESetStyle without the screen.
;
; Name:  Apple, StyledTextEdit.a:6672 (SetGuts)
; In:    A2  the arguments: the address of newStyle, mode.W
;        A3  the TextEdit record
; Out:   none
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change, but not D2-D7, A2, A4 and A6
; Apple: Toolbox/TextEdit/StyledTextEdit.a:6672-6714. The mode doToggle is not in this ROM.
;---------------------------------------------------------------------------------------------------
SetGuts_TEXTEDIT:
        MOVEM.L   D2-D7/A2/A4/A6,-(SP)
        MOVEA.L   (A2)+,A4
        MOVE.W    (A2)+,D7
        ; A6 is not a stack frame in the routines that this one calls. It has the style to look for.
        ; 0 = change all styles.
        SUBA.L    A6,A6
        ; A mode above 16 does nothing. Thus addSize must be the only bit in the mode.
        CMPI.W    #addSize,D7
        BHI.S     SetGuts_TEXTEDIT.done
        BSR.S     StyleGuts
SetGuts_TEXTEDIT.done:
        MOVEM.L   (SP)+,D2-D7/A2/A4/A6
        RTS

;---------------------------------------------------------------------------------------------------
; StyleGuts                                                                                 $017140
;
; Changes the attributes of the selection, for TESetStyle and TEReplaceStyle. The routine divides
; the StyleRuns at the start and the end of the selection. For each StyleRun between, it makes the
; new STElement on the stack. Then it finds or adds this STElement in styleTab, and puts the number
; in the StyleRun. For TEReplaceStyle, the routine does not divide or change a StyleRun that has a
; different style.
;
; There is a fault with the face. It is the high byte of a word, and the low byte is not a part of
; it. The code uses the full word. If the low byte is not 0, a face of 0 does not remove the
; attributes. TEReplaceStyle finds a style by its face only if the 2 low bytes are also equal.
;
; If the selection is empty, the routine does not change a style.
;
; Name:  Apple, StyledTextEdit.a:6718
; In:    A4  the new TextStyle
;        A6  the TextStyle to replace, or 0 = replace all
;        D7.W  the mode
;        A3  the TextEdit record
; Out:   none
; Uses:  D0-D7, A0-A2, A4, and what the grafProcs of the port change
; Apple: Toolbox/TextEdit/StyledTextEdit.a:6718-6900
;---------------------------------------------------------------------------------------------------
StyleGuts:
        TST.W     D7
        BEQ.W     StyleGuts.EndStyle            ; mode 0
        BSR.W     SelSort
        MOVE.W    D0,D5                         ; D5 and D4 = end of the selection
        MOVE.W    D0,D4
        SWAP      D0
        MOVE.W    D0,D3                         ; D3 = start
        SUB.W     D3,D5
        BEQ.W     StyleGuts.EndStyle            ; empty
        ; Put all the data in registers, because A4 gets a different use below. Some registers have
        ; 2 values, the high word first.
        ; D2 = number of StyleRuns. D3 = start and end of the selection. D4 = face and font. D5 =
        ; size.
        ; D6 = red and green. D7 = blue and mode. A2 = the StyleRun. A4 = a temporary STElement on
        ; the stack.
        SUBA.W    #stRecSize,SP
        MOVEA.L   SP,A2
        MOVE.W    D3,D0
        BSR.W     GetCurStyle                   ; A0 = the first StyleRun of the selection
        MOVE.W    D4,D1
        BSR.W     GetNumStyles
        MOVE.W    D0,D2
        SWAP      D3
        MOVE.W    D4,D3
        MOVE.W    tsFace(A4),D4
        SWAP      D4
        MOVE.W    (A4),D4                       ; tsFont
        MOVE.W    tsSize(A4),D5
        MOVE.L    tsColor(A4),D6
        SWAP      D7
        MOVE.W    tsColor+4(A4),D7
        SWAP      D7
        MOVEA.L   A2,A4
        MOVEA.L   A0,A2
        MOVEA.L   teStylesH(A3),A0
        _HLock
StyleGuts.styleLoop:
        MOVE.W    styleIndex(A2),D0
        BSR.W     GetStyle                      ; A0 = its STElement
        BSR.W     CheckMatch                    ; D0 = 0 if TEReplaceStyle looks for a different style
        TST.W     D0
        BEQ.W     StyleGuts.NoMatch
        MOVEQ     #stRecSize,D0
        MOVEA.L   A4,A1                         ; copy it to the temporary STElement
        _BlockMove
        ; If the selection starts in the middle of the first StyleRun, divide it.
        MOVEA.L   A2,A0
        MOVE.L    D3,D0
        SWAP      D0                            ; start of the selection
        CMP.W     (A2),D0                       ; startChar
        BLS.S     StyleGuts.checkEnd            ; it starts in the selection
        BSR.W     DupStyle
        ADDQ.W    #stStartSize,A0               ; change the new StyleRun
        MOVEA.L   A0,A2
        ; If the selection ends in the middle of the last StyleRun, divide it.
StyleGuts.checkEnd:
        CMPI.W    #1,D2
        BNE.S     StyleGuts.newStyle            ; not the last one
        ADDQ.W    #stStartSize,A0
        CMP.W     (A0),D3                       ; does the next one start at the end of the selection?
        BEQ.S     StyleGuts.newStyle
        MOVE.W    D3,D0                         ; end of the selection
        MOVEA.L   A2,A0
        BSR.W     DupStyle
        MOVEA.L   A0,A2                         ; A2 = the part in the selection
StyleGuts.newStyle:
        MOVEQ     #1,D0                         ; 1 StyleRun
        MOVEA.L   A2,A0
        BSR.W     DecStylCount                  ; the old STElement has one user less
        ; Put the new attributes in the temporary STElement.
        BTST      #fontBit,D7
        BEQ.S     StyleGuts.face
        MOVE.W    D4,stFont(A4)
StyleGuts.face:
        BTST      #faceBit,D7
        BEQ.S     StyleGuts.size
        MOVE.L    D4,D0
        SWAP      D0                            ; D0 = face
        CMPA.W    #0,A6                         ; TEReplaceStyle?
        BEQ.S     StyleGuts.setFace             ; no: TESetStyle
        MOVE.W    D0,stFace(A4)
        BRA.S     StyleGuts.size
StyleGuts.setFace:
        TST.W     D0                            ; plain text?
        BNE.S     StyleGuts.addFace
        CLR.W     stFace(A4)                    ; plain: remove all the attributes
StyleGuts.addFace:
        OR.W      D0,stFace(A4)                 ; other: add them to the attributes that are there
StyleGuts.size:
        BTST      #sizeBit,D7
        BEQ.S     StyleGuts.color
        ; This test is not necessary: the callers do not permit a mode with both bits.
        BTST      #addSizeBit,D7
        BNE.S     StyleGuts.color
        MOVE.W    D5,stSize(A4)
StyleGuts.color:
        BTST      #clrBit,D7
        BEQ.S     StyleGuts.addSize
        MOVE.L    D6,stColor(A4)                ; red and green
        SWAP      D7                            ; blue into the low word
        MOVE.W    D7,stColor+4(A4)
        SWAP      D7                            ; the mode into the low word again
StyleGuts.addSize:
        BTST      #addSizeBit,D7
        BEQ.S     StyleGuts.findStyle
        ; Add the change to the size. Size 0 is the default size of the font. The new size is 1 or
        ; more.
        MOVE.W    stSize(A4),D0
        BNE.S     StyleGuts.notZero             ; not 0
        MOVE.B    FMDefaultSize,D0              ; the high byte of D0.W is 0
        MOVE.W    D0,stSize(A4)                 ; not necessary: the code writes the size again below
StyleGuts.notZero:
        ADD.W     D5,D0
        BGT.S     StyleGuts.storeSize
        MOVE.W    #1,D0                         ; 0 or negative
StyleGuts.storeSize:
        MOVE.W    D0,stSize(A4)
StyleGuts.findStyle:
        MOVEA.L   A4,A0
        BSR.W     FindStyle                     ; D0 = its number, if it is in the table
        TST.L     D0
        BNE.S     StyleGuts.store
        MOVEA.L   A4,A0
        BSR.W     SetHiteAscent                 ; calculates the line height
        MOVE.W    #1,(A0)                       ; stCount: 1 user
        BSR.W     AddStyle
StyleGuts.store:
        MOVE.W    D0,styleIndex(A2)
StyleGuts.NoMatch:
        ADDQ.W    #stStartSize,A2
        SUBQ.W    #1,D2
        BNE.W     StyleGuts.styleLoop
        MOVEA.L   teStylesH(A3),A0
        _HUnlock
        BSR.W     ConcatStyles                  ; 2 adjacent StyleRuns can have the same style now
        ADDA.W    #stRecSize,SP                 ; remove the temporary STElement
StyleGuts.EndStyle:
        RTS

;---------------------------------------------------------------------------------------------------
; SetHiteAscent                                                                             $01727C
;
; Calculates the line height and the ascent of a style, and puts them in its STElement. For this it
; changes the font, face and size of the port.
;
; In:    A0  the STElement
;        A3  the TextEdit record
; Out:   stAscent, stHeight
; Uses:  D0, D1, A1, and what the grafProcs of the port change, but not D2 and A0
; Apple: Toolbox/TextEdit/StyledTextEdit.a:6917-6934
;---------------------------------------------------------------------------------------------------
SetHiteAscent:
        MOVE.L    D2,-(SP)
        MOVEA.L   teGrafPort(A3),A1
        MOVE.W    stFont(A0),txFont(A1)
        MOVE.W    stFace(A0),txFace(A1)
        MOVE.W    stSize(A0),txSize(A1)
        BSR.W     TEGetFontSize                 ; D0 = ascent, D1 = height
        MOVE.W    D0,stAscent(A0)
        MOVE.W    D1,stHeight(A0)
        MOVE.L    (SP)+,D2
        RTS

;---------------------------------------------------------------------------------------------------
; iTEGetStyle                                                                               $0172A4
;
; TEDispatch, selector 3. Gives the style, the line height and the ascent of the character at a text
; offset. If the record does not use StyleRuns, the values are those of the port.
;
; PROCEDURE TEGetStyle(offset: INTEGER; VAR theStyle: TextStyle; VAR lineHeight, fontAscent:
; INTEGER; hTE: TEHandle)
;
; Name:  Apple, StyledTextEdit.a:7025
; In:    A2  the arguments: the addresses of fontAscent, lineHeight and theStyle, then offset.W
;        A3  the TextEdit record
; Out:   the 3 VAR arguments
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:7025-7086
;---------------------------------------------------------------------------------------------------
iTEGetStyle:
        TST.W     teSize(A3)
        BPL.S     iTEGetStyle.noStyles
        MOVE.L    (A2)+,-(SP)                   ; fontAscent
        MOVE.L    (A2)+,-(SP)                   ; lineHeight
        MOVE.L    (A2)+,-(SP)                   ; theStyle
        MOVE.W    (A2),D0                       ; offset
        BSR.W     GetCurStyle
        MOVE.W    styleIndex(A0),D0
        BSR.W     GetStyle                      ; A0 = the STElement
        MOVEA.L   (SP)+,A1                      ; theStyle
        MOVE.W    stFont(A0),(A1)+
        MOVE.W    stFace(A0),(A1)+
        MOVE.W    stSize(A0),(A1)+
        MOVEA.L   A0,A2
        LEA       stColor(A0),A0
        MOVE.W    (A0)+,(A1)+                   ; red
        MOVE.W    (A0)+,(A1)+                   ; green
        MOVE.W    (A0),(A1)                     ; blue
        MOVEA.L   (SP)+,A1                      ; lineHeight
        MOVE.W    stHeight(A2),(A1)
        MOVEA.L   (SP)+,A1                      ; fontAscent
        MOVE.W    stAscent(A2),(A1)
        BRA.S     iTEGetStyle.done
iTEGetStyle.noStyles:
        BSR.W     TEGetFontSize                 ; from the port: D0 = ascent, D1 = height
        MOVEA.L   (A2)+,A0                      ; fontAscent
        MOVE.W    D0,(A0)
        MOVEA.L   (A2)+,A0                      ; lineHeight
        MOVE.W    D1,(A0)
        MOVEA.L   (A2),A0                       ; theStyle
        MOVEA.L   teGrafPort(A3),A1
        MOVE.W    txFont(A1),(A0)+
        MOVE.W    txFace(A1),(A0)+
        MOVE.W    txSize(A1),(A0)+
        PEA       (A0)                          ; the color, 6 bytes
        _GetForeColor
iTEGetStyle.done:
        MOVEQ     #$14,D0                       ; bytes of arguments
        BRA.W     StdExit2

;---------------------------------------------------------------------------------------------------
; SetStyle                                                                                  $01730E
;
; Sets the font, face, size and color of the port to those of a StyleRun. The callers then measure
; or draw its text.
;
; Name:  Apple, StyledTextEdit.a:7094
; In:    A0  the StyleRun
;        A3  the TextEdit record. Its port must be the current port, because the color goes to the
;            current port.
; Out:   A0  the same StyleRun, at its new address if the styles block moves
; Uses:  D0, D1, the high word of D2, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:7094-7152
;---------------------------------------------------------------------------------------------------
SetStyle:
        MOVE.L    A0,-(SP)
        MOVE.W    styleIndex(A0),D0
        BSR.W     GetStyle                      ; A0 = its STElement
        MOVEA.L   teGrafPort(A3),A1
        MOVE.W    stFont(A0),txFont(A1)
        MOVE.W    stFace(A0),txFace(A1)
        MOVE.W    stSize(A0),txSize(A1)
        MOVEA.L   teStylesH(A3),A1              ; RGBForeColor can move the styles block: keep an offset
        MOVE.L    (A1),D0
        SUB.L     D0,(SP)                       ; the A0 on the stack is now an offset
        MOVE.W    D2,-(SP)                      ; some callers count the StyleRuns in D2
        PEA       stColor(A0)
        _RGBForeColor
        MOVE.W    (SP)+,D2
        MOVEA.L   teStylesH(A3),A1
        MOVE.L    (A1),D0
        ADD.L     D0,(SP)                       ; the address again
        MOVEA.L   (SP)+,A0
        RTS

;---------------------------------------------------------------------------------------------------
; ConcatStyles                                                                              $01734C
;
; Joins adjacent StyleRuns that have the same style. It corrects stCount of the style and nRuns. The
; block of teStylesH does not become smaller.
;
; In:    A3  the TextEdit record
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:7165-7210
;---------------------------------------------------------------------------------------------------
ConcatStyles:
        MOVEM.L   D2/A2,-(SP)
        MOVEA.L   teStylesH(A3),A0
        MOVEA.L   (A0),A0
        MOVEA.L   styleTab(A0),A2
        MOVEA.L   (A2),A2
        MOVE.W    (A0),D0                       ; nRuns
        ADDQ.W    #1,D0                         ; with the StyleRun at the end
        LEA       runs(A0),A0                   ; A0 = the last StyleRun that stays
        MOVEA.L   A0,A1                         ; A1 = the StyleRun to compare
        MOVEQ     #0,D2                         ; D2 = number of equal StyleRuns
        MOVE.W    styleIndex(A0),D1
ConcatStyles.next:
        SUBQ.W    #1,D0
        BEQ.S     ConcatStyles.done             ; no more
        ADDQ.W    #1,D2
        ADDQ.L    #stStartSize,A1
        CMP.W     styleIndex(A1),D1
        BEQ.S     ConcatStyles.next             ; the same: do not keep it
        SUBQ.W    #1,D2
        BEQ.S     ConcatStyles.keep             ; none were equal
        MULU.W    #stRecSize,D1
        SUB.W     D2,0(A2,D1.L)                 ; stCount: less users
        MOVEQ     #0,D2
ConcatStyles.keep:
        ADDQ.L    #stStartSize,A0
        MOVE.L    (A1),(A0)                     ; move it down to its new position
        MOVE.W    styleIndex(A0),D1
        BRA.S     ConcatStyles.next
ConcatStyles.done:
        SUBA.L    A0,A1                         ; the distance = the size of the removed StyleRuns
        MOVE.L    A1,D0
        MOVEA.L   teStylesH(A3),A0
        MOVEA.L   (A0),A1
        ASR.L     #2,D0                         ; 4 bytes for each
        SUB.W     D0,(A1)                       ; nRuns
        MOVEM.L   (SP)+,D2/A2
        RTS

;---------------------------------------------------------------------------------------------------
; CheckMatch                                                                                $0173A6
;
; Compares a style with the one that TEReplaceStyle must replace. It compares only the attributes in
; the mode. For TESetStyle, the result is always 1.
;
; Name:  Apple, StyledTextEdit.a:7234
; In:    A0  the STElement
;        A6  the TextStyle to look for, or 0 = all
;        D7.W  the mode
; Out:   D0.W  1 = equal, 0 = different. Z is 1 for each result.
; Uses:  D0, D1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:7234-7279
;---------------------------------------------------------------------------------------------------
CheckMatch:
        MOVEQ     #1,D0
        CMPA.W    #0,A6
        BEQ.S     CheckMatch.exit               ; TESetStyle
        BTST      #fontBit,D7
        BEQ.S     CheckMatch.face
        MOVE.W    (A6),D1                       ; tsFont
        CMP.W     stFont(A0),D1
        BNE.S     CheckMatch.noMatch
CheckMatch.face:
        BTST      #faceBit,D7
        BEQ.S     CheckMatch.size
        MOVE.W    tsFace(A6),D1
        CMP.W     stFace(A0),D1
        BNE.S     CheckMatch.noMatch
CheckMatch.size:
        BTST      #sizeBit,D7
        BEQ.S     CheckMatch.color
        MOVE.W    tsSize(A6),D1
        CMP.W     stSize(A0),D1
        BNE.S     CheckMatch.noMatch
CheckMatch.color:
        BTST      #clrBit,D7
        BEQ.S     CheckMatch.exit
        MOVE.L    tsColor(A6),D1
        CMP.L     stColor(A0),D1                ; red and green
        BNE.S     CheckMatch.noMatch
        MOVE.W    tsColor+4(A6),D1
        CMP.W     stColor+4(A0),D1              ; blue
        BEQ.S     CheckMatch.exit
CheckMatch.noMatch:
        MOVEQ     #0,D0
CheckMatch.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; iTEReplaceStyle                                                                           $0173FA
;
; TEDispatch, selector 2. Changes the style of those parts of the selected text that have the style
; oldStyle. The mode tells which attributes to compare and to change: doFont, doFace, doSize,
; doColor. If redraw is not 0, the routine also calculates the lines again, and draws.
;
; A mode of 16 or more, an empty selection or a TENew record gives no change.
;
; PROCEDURE TEReplaceStyle(mode: INTEGER; oldStyle, newStyle: TextStyle; redraw: BOOLEAN; hTE:
; TEHandle)
;
; Name:  Apple, StyledTextEdit.a:7302
; In:    A2  the arguments: redraw.B and an empty byte, the addresses of newStyle and oldStyle,
;            mode.W
;        A3  the TextEdit record
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:7302-7334
; Doc:   Inside Macintosh V, TextEdit, TEReplaceStyle
;---------------------------------------------------------------------------------------------------
iTEReplaceStyle:
        TST.W     teSize(A3)
        BPL.S     iTEReplaceStyle.exitReplace   ; no StyleRuns: no operation
        MOVE.W    (A2)+,D0
        ANDI.W    #$FF00,D0                     ; a Boolean is in the high byte of the word
        BNE.S     iTEReplaceStyle.drawReplace
        BSR.S     ReplaceGuts                   ; redraw is false: only change the style
        BRA.S     iTEReplaceStyle.exitReplace
iTEReplaceStyle.drawReplace:
        MOVE.L    A2,-(SP)                      ; a procedure in teCarHook can change A2
        BSR.W     HideCaret                     ; removes the caret
        BSR.W     HiLite                        ; removes the highlight
        MOVEA.L   (SP)+,A2
        BSR.S     ReplaceGuts
        MOVEQ     #0,D7                         ; the text length does not change
        BSR.W     RecalDraw                     ; calculates teLines, and draws
        BSR.W     ShowCaret                     ; shows the caret again
        BSR.W     HiLite                        ; shows the highlight again
        BSR.W     SelView                       ; scrolls to the selection, if TEAutoView permits it
iTEReplaceStyle.exitReplace:
        MOVEQ     #$12,D0                       ; bytes of arguments
        BRA.W     StdExit2

;---------------------------------------------------------------------------------------------------
; ReplaceGuts                                                                               $017432
;
; Does the work of TEReplaceStyle without the screen.
;
; Name:  Apple, StyledTextEdit.a:7339
; In:    A2  the arguments: the addresses of newStyle and oldStyle, mode.W
;        A3  the TextEdit record
; Out:   none
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change, but not D2-D7, A2, A4 and A6
; Apple: Toolbox/TextEdit/StyledTextEdit.a:7339-7350. The check of the mode is different there.
;---------------------------------------------------------------------------------------------------
ReplaceGuts:
        MOVEM.L   D2-D7/A2/A4/A6,-(SP)
        MOVEA.L   (A2)+,A4                      ; newStyle
        MOVEA.L   (A2)+,A6                      ; oldStyle
        MOVE.W    (A2)+,D7
        CMPI.W    #addSize,D7                   ; only the first 4 bits are permitted
        BCC.S     ReplaceGuts.done
        BSR.W     StyleGuts
ReplaceGuts.done:
        MOVEM.L   (SP)+,D2-D7/A2/A4/A6
        RTS

;---------------------------------------------------------------------------------------------------
; TEGetOffset                                                                               $01744C
;
; Gives the text offset at a point. In the right half of a character, it is the offset after it.
;
; FUNCTION TEGetOffset(pt: Point; hTE: TEHandle): INTEGER
;
; In:    4(SP).L  the TextEdit handle
;        8(SP).L  the point, in local coordinates
; Out:   12(SP).W  the text offset
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:7363-7374
;---------------------------------------------------------------------------------------------------
TEGetOffset:
        BSR.W     StdEntry_TEXTEDIT
        MOVE.L    teSelPoint(A3),-(SP)          ; keep the point of the last click
        MOVE.L    (A2)+,teSelPoint(A3)
        BSR.W     DoFind                        ; D6 = the offset at that point
        MOVE.W    D6,(A2)                       ; the result
        MOVE.L    (SP)+,teSelPoint(A3)
        BRA.W     epilog8

;---------------------------------------------------------------------------------------------------
; iGetStylHandle                                                                            $017466
;
; TEDispatch, selector 4. Gives the handle of the styles of a record, teStylesH. The handle is not a
; copy.
;
; FUNCTION GetStylHandle(hTE: TEHandle): TEStyleHandle
;
; Name:  Apple, StyledTextEdit.a:7386
; In:    A2  the position of the result
;        A3  the TextEdit record
; Out:   the result: the handle, or 0 for a TENew record
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:7386-7395
; Doc:   Inside Macintosh V, TextEdit, GetStylHandle
;---------------------------------------------------------------------------------------------------
iGetStylHandle:
        CLR.L     (A2)
        TST.W     teSize(A3)
        BPL.S     iGetStylHandle.exitGet
        MOVE.L    teStylesH(A3),(A2)
iGetStylHandle.exitGet:
        MOVEQ     #6,D0                         ; bytes of arguments
        BRA.W     StdExit2

;---------------------------------------------------------------------------------------------------
; iSetStylHandle                                                                            $017478
;
; TEDispatch, selector 5. Gives a record a new handle for its styles, and releases the old one. It
; releases only the block of the handle, not the blocks of its 2 tables, styleTab and lhTab.
;
; PROCEDURE SetStylHandle(theHandle: TEStyleHandle; hTE: TEHandle)
;
; Name:  Apple, StyledTextEdit.a:7407
; In:    A2  the argument: theHandle
;        A3  the TextEdit record
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:7407-7418
;---------------------------------------------------------------------------------------------------
iSetStylHandle:
        TST.W     teSize(A3)
        BPL.S     iSetStylHandle.exitSet        ; the record does not use StyleRuns: no operation
        MOVEA.L   teStylesH(A3),A0              ; the old handle
        _DisposHandle
        MOVE.L    (A2),teStylesH(A3)
iSetStylHandle.exitSet:
        MOVEQ     #$A,D0                        ; bytes of arguments
        BRA.W     StdExit2

;---------------------------------------------------------------------------------------------------
; iTEGetPoint                                                                               $01748E
;
; TEDispatch, selector 8. Gives the point at the bottom left of the character at a text offset. For
; an offset at the end of the text, or after it, this is the right end of the last line.
;
; There are 2 faults. For a record without text, the offset for GetLine is $FFFF. GetLine then reads
; the memory after teLines until it finds a word of $FFFF, and the point has no meaning. A change
; of 1990 corrects it (TextEdit.a:14805-14822).
; The other fault: if the text ends with a carriage return, the caret is in
; the empty line after it. The point is in the line before. The source of 1994 corrects this
; (StyledTextEdit.a:7537-7565).
;
; FUNCTION TEGetPoint(offset: INTEGER; hTE: TEHandle): Point
;
; Name:  Apple, StyledTextEdit.a:7513
; In:    A2  the arguments: offset.W, then the position of the result
;        A3  the TextEdit record
;        A6  the frame of StdEntry2
; Out:   the result: a point in local coordinates
;        teSelRect  the rectangle of the line
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:7513-7575
; Doc:   Inside Macintosh V, TextEdit, TEGetPoint
;---------------------------------------------------------------------------------------------------
iTEGetPoint:
        MOVE.W    (A2)+,D0                      ; the offset
        MOVE.L    A2,-(SP)                      ; the position of the result
        MOVE.W    D0,-(SP)                      ; the offset, for the measurement
        CMP.W     teLength(A3),D0
        BCS.S     iTEGetPoint.findLine          ; in the text
        MOVE.W    teLength(A3),D0               ; at the end or after it: use the end
        MOVE.W    D0,(SP)
        SUBQ.W    #1,D0                         ; GetLine must stop in the last line
iTEGetPoint.findLine:
        LEA       teLines(A3),A2
        BSR.W     GetLine                       ; A2 = the line
        ; LineRect writes a word at teSaveJust of the frame of XDoText. In the frame here, this is
        ; the low word of savePort. Thus keep it.
        MOVE.W    teSaveJust(A6),-(SP)
        BSR.W     LineRect                      ; teSelRect = the line, its left side = the start of the text
        MOVE.W    (SP)+,teSaveJust(A6)
        MOVE.W    (A2),D6                       ; start of the line
        MOVE.W    (SP)+,D7                      ; the offset
        BSR.W     MeasureIt                     ; D0 = the width of the text before the offset
        ADD.W     teSelRect+left(A3),D0
        MOVEA.L   (SP)+,A2
        MOVE.W    teSelRect+bottom(A3),(A2)+    ; the vertical coordinate
        MOVE.W    D0,(A2)                       ; the horizontal coordinate
        MOVEQ     #8,D0                         ; bytes of arguments, with the selector
        BRA.W     StdExit2

;---------------------------------------------------------------------------------------------------
; iGetStylScrap                                                                             $0174D0
;
; TEDispatch, selector 6. Makes a block with the styles of the selected text, in the format of the
; 'styl' data of the scrap. The program must release the block.
;
; FUNCTION GetStylScrap(hTE: TEHandle): StScrpHandle
;
; Name:  Apple, StyledTextEdit.a:7589
; In:    A2  the position of the result
;        A3  the TextEdit record
; Out:   the result: the handle, or 0 if the selection is empty or if the record does not use
;        StyleRuns
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:7589-7626
; Doc:   Inside Macintosh V, TextEdit, GetStylScrap
;---------------------------------------------------------------------------------------------------
iGetStylScrap:
        CLR.L     (A2)                          ; the result if there are no styles
        TST.W     teSize(A3)
        BPL.S     iGetStylScrap.EndGet          ; a TENew record
        MOVE.W    teSelStart(A3),D0
        MOVE.W    teSelEnd(A3),D1
        CMP.W     D0,D1
        BEQ.S     iGetStylScrap.EndGet          ; empty
        BCC.S     iGetStylScrap.inOrder
        EXG       D0,D1
iGetStylScrap.inOrder:
        MOVEM.L   D2-D5/A2/A5,-(SP)
        BSR.W     CopyGuts                      ; A4 = the new block
        MOVEM.L   (SP)+,D2-D5/A2/A5
        MOVE.L    A4,(A2)
iGetStylScrap.EndGet:
        MOVEQ     #6,D0                         ; bytes of arguments, with the selector
        BRA.W     StdExit2

;---------------------------------------------------------------------------------------------------
; iTEStylInsert                                                                             $0174FC
;
; TEDispatch, selector 7. Puts text and its styles in the record before the selection. The selection
; stays on the same characters. Without a handle of styles, or for a TENew record, it is the same as
; TEInsert.
;
; There is a fault: the styles go into the text only if the record is active. The code sets only the
; low word of D3, but PstStylGuts adds the full long to each offset in the style data. HiLite
; sets the full D3, but only for an active record. If not, the high word is that of the address of
; this routine, from StdEntry2. Each offset is then above $FFFF, and PstStylGuts ignores all
; the styles. It does not write the StyleRuns that it made space for, thus these have the bytes that
; were there before. The source of 1994 clears D3 first, with a date of 1987-04-23
; (StyledTextEdit.a:7811-7812).
;
; There is also a fault in an active record, if the length is 0 and there are styles. The routine
; adds their StyleRuns without text. Their starts can be after the end of the text, and the
; StyleRuns are then not in order. The Portable adds no StyleRuns. The routine also changes the
; style data: see PstStylGuts.
;
; PROCEDURE TEStylInsert(text: Ptr; length: LONGINT; hST: StScrpHandle; hTE: TEHandle)
;
; Name:  Apple, StyledTextEdit.a:7772
; In:    A2  the arguments: hST, length.L and the address of the text
;        A3  the TextEdit record
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:7772-7835
; Doc:   Inside Macintosh V, TextEdit, TEStylInsert
;---------------------------------------------------------------------------------------------------
iTEStylInsert:
        BSR.W     HideCaret
        BSR.W     HiLite                        ; removes the highlight. For an active record it also sets D3
        MOVE.L    (A2)+,D0                      ; the style data
        MOVEQ     #0,D7                         ; D7 = last text length - new text length
        MOVEM.L   (A2)+,D5-D6                   ; D5 = length, D6 = address of the text
        TST.L     D0
        BEQ.S     iTEStylInsert.onlyText        ; no styles
        MOVEA.L   D0,A2
        TST.W     teSize(A3)
        BPL.S     iTEStylInsert.onlyText        ; a TENew record
teStylInsText:
        ; Put the text in, before the selection.
        BSR.W     MungeSetup
        CLR.L     -(SP)                         ; replace 0 bytes
        MOVE.L    D6,-(SP)                      ; the new text
        MOVE.L    D5,-(SP)                      ; its length
        _Munger
        ADDQ.L    #4,SP
        ADD.W     D5,teLength(A3)
        MOVEA.L   teTextH(A3),A0                ; MungeSetup unlocked the text
        _HLock
        ; Put the styles in. The style data must not move, because the code keeps an address in it.
        MOVEA.L   A2,A0
        _HGetState
        MOVE.B    D0,-(SP)                      ; its initial state
        _HLock
        MOVEM.L   D2-D6/A2/A4,-(SP)
        MOVEA.L   A2,A4                         ; the style data
        MOVE.W    teSelStart(A3),D3             ; the fault: the high word of D3 stays
        BSR.W     PstStylGuts
        MOVEM.L   (SP)+,D2-D6/A2/A4
        MOVE.B    (SP)+,D0
        MOVEA.L   A2,A0
        _HSetState                              ; its initial state again
        SUB.W     D5,D7                         ; the text is longer: a negative change
        BRA.S     iTEStylInsert.draw
iTEStylInsert.onlyText:
        BSR.W     InsGuts                       ; the text gets the style of the character before it
iTEStylInsert.draw:
        BSR.W     RecalDraw                     ; calculates the lines again, and draws
        ADD.W     D5,teSelStart(A3)             ; the selection moves with its characters
        ADD.W     D5,teSelEnd(A3)
        BSR.W     ShowCaret
        BSR.W     HiLite                        ; shows the highlight again
        MOVEQ     #$12,D0                       ; bytes of arguments, with the selector
        BRA.W     StdExit2

;---------------------------------------------------------------------------------------------------
; iTEGetHeight                                                                              $017572
;
; TEDispatch, selector 9. Gives the height of the lines from startLine to endLine, with the 2 lines.
; The first line is 1.
;
; There is a fault if startLine is after endLine. The code subtracts 1 from startLine before it puts
; the 2 in order. For the lines 5 to 2, it adds the heights of the lines 3 and 4 only. The source of
; 1994 puts them in order first (StyledTextEdit.a:7849-7853). The result is a long. The declaration
; in Inside Macintosh V has an INTEGER.
;
; There is also a fault for a record without text. teNLines is 0, thus the result is 0. The Portable
; gives the height of 1 line.
;
; There is a third fault for a TEStylNew record: GetLineHites adds the heights in a word. If the
; lines have 65,536 pixels or more, the result is too small.
;
; FUNCTION TEGetHeight(endLine, startLine: LONGINT; hTE: TEHandle): LONGINT
;
; Name:  Apple, StyledTextEdit.a:7848
; In:    A2  the arguments: startLine.L, endLine.L, then the position of the result
;        A3  the TextEdit record
; Out:   the result, in pixels
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/TextEdit/StyledTextEdit.a:7848-7888
; Doc:   Inside Macintosh V, TextEdit, TEGetHeight
;---------------------------------------------------------------------------------------------------
iTEGetHeight:
        MOVE.L    (A2)+,D0                      ; startLine
        TST.L     D0
        BNE.S     iTEGetHeight.fromZero
        MOVEQ     #1,D0                         ; 0 is the same as 1
iTEGetHeight.fromZero:
        SUBQ.L    #1,D0                         ; the lines count from 0 here
        MOVE.L    (A2)+,D1                      ; endLine: the line after the last one, from 0
        TST.L     D1
        BNE.S     iTEGetHeight.limits
        MOVEQ     #1,D1
iTEGetHeight.limits:
        MOVEQ     #0,D2                         ; no line after the last line of the text
        MOVE.W    teNLines(A3),D2
        CMP.L     D2,D0
        BLS.S     iTEGetHeight.startOK
        MOVE.L    D2,D0
iTEGetHeight.startOK:
        CMP.L     D2,D1
        BLS.S     iTEGetHeight.endOK
        MOVE.L    D2,D1
iTEGetHeight.endOK:
        CMP.L     D1,D0
        BLS.S     iTEGetHeight.add              ; the first line is before the end
        EXG       D1,D0                         ; the wrong order, see the fault above
iTEGetHeight.add:
        BSR.W     GetLineHites                  ; D0 = the sum of the heights
        MOVE.L    D0,(A2)
        MOVEQ     #$E,D0                        ; bytes of arguments, with the selector
        BRA.W     StdExit2
TE68KEND:
