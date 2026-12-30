; TEXTEDIT.s
; TextEdit
; $00F390-$00FCE2
;
; TextEdit keeps text the user can change. The record is a
; handle. teDestRect places the lines and sets their width.
; teViewRect is the part of the port that shows. teTextH holds
; the bytes, teLength their number, and teLines the word at
; which each line starts. The table is the end of the record,
; and the record grows with it. One more word after the last
; line is the end of the text.
;
; TEInit makes an empty scrap and installs three routines
; another program may replace. TEDoText draws, highlights, or
; finds a character. TERecal rebuilds teLines. TEWdBreak says
; whether a byte is a break between words. TENew copies that
; routine into the record. The record also has teClikProc,
; teHiHook and teCarHook.
;
; TEInit, TENew, TEDispose and TextBox do their own entry. The
; other calls start at XTRIMMEASURE_CONT_12. It locks the
; record, makes teGrafPort current and clips to teViewRect.
; A3 is then the record, A4 its handle and A2 the arguments
; above the handle. The exit puts back the lock, the clip and
; the port. D0 is the number of argument bytes to drop.
;
; There is one font for the whole record.
;
; Doc:   Inside Macintosh Vol I, TextEdit
; Apple: Toolbox/TextEdit/TextEdit.a
;---------------------------------------------------------------------------------------------------
; TEGetText                                                                                 $00F390
;
; FUNCTION TEGetText (hTE: TEHandle): CharsHandle. The handle of
; the text, not a copy.
;
; In:    4(SP).L  the record
; Out:   8(SP).L  teTextH. The record is removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, TextEdit, TEGetText
; Apple: Toolbox/TextEdit/TextEdit.a
;---------------------------------------------------------------------------------------------------
TEGetText:
        BSR.W     XTRIMMEASURE_CONT_12      ; lock the record, set the port, clip to the view
        MOVE.L    teTextH(A3),(A2)          ; the result is the slot above the handle
        BRA.W     TECALTEXT_EXIT
;---------------------------------------------------------------------------------------------------
; TEInit                                                                                    $00F39C
;
; PROCEDURE TEInit. An empty scrap, and the three routines another
; program may replace.
;
; In:    none
; Out:   TEScrpLength 0. TEScrpHandle an empty handle
;        TEDoText, TERecal, TEWdBreak
; Uses:  D0, A0
; Doc:   Inside Macintosh Vol I, TextEdit, TEInit
; Apple: Toolbox/TextEdit/TextEdit.a
;---------------------------------------------------------------------------------------------------
TEInit:
        MOVEQ     #0,D0
        MOVE.W    D0,TEScrpLength           ; no scrap yet
        _NewHandle                          ; an empty handle
        MOVE.L    A0,TEScrpHandle           ; the scrap
        LEA       XTRIMMEASURE_OK_CONT_3(PC),A0
        MOVE.L    A0,TEDoText               ; draw, highlight, or find a character
        LEA       TEFINDWORD_CONT_4_CONT_9(PC),A0
        MOVE.L    A0,TERecal                ; rebuild teLines
        LEA       TEFINDWORD_CONT_4_CONT(PC),A0
        MOVE.L    A0,TEWdBreak              ; a character is a break when it is a space or below
        RTS
;---------------------------------------------------------------------------------------------------
; TEDispose                                                                                 $00F3C2
;
; PROCEDURE TEDispose (hTE: TEHandle). Disposes the text, then the
; record. It does not take the common entry.
;
; In:    4(SP).L  the record
; Out:   both handles freed. 4 bytes are removed
; Uses:  D0, A0
; Doc:   Inside Macintosh Vol I, TextEdit, TEDispose
; Apple: Toolbox/TextEdit/TextEdit.a
;---------------------------------------------------------------------------------------------------
TEDispose:
        MOVEM.L   D2-D7/A2-A4,-(SP)
        MOVEA.L   $28(SP),A4                ; the record
        MOVEA.L   (A4),A3
        MOVEA.L   teTextH(A3),A0
        _DisposHandle                       ; the text
        MOVEA.L   A4,A0
        _DisposHandle                       ; the record
        MOVEQ     #4,D0                     ; the handle
        BRA.S     TEXTBOX_EXIT              ; registers only: the port was not changed
;---------------------------------------------------------------------------------------------------
; TextBox                                                                                   $00F3DA
;
; PROCEDURE TextBox (text: Ptr; length: LONGINT; box: Rect;
; just: INTEGER). Erases the box, draws into a temporary record
; and disposes it. The box is both rectangles of that record.
;
; In:    4(SP).W  0 left, positive center, negative right
;        6(SP).L  the box
;        10(SP).L  the length
;        14(SP).L  the text
; Out:   the box is drawn. 14 bytes are removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, TextEdit, TextBox
; Apple: Toolbox/TextEdit/TextEdit.a
;---------------------------------------------------------------------------------------------------
TextBox:
        MOVEM.L   D2-D7/A2-A4,-(SP)
        SUBQ.W    #4,SP                     ; the handle _TENew returns
        MOVE.L    $2E(SP),-(SP)             ; the box, for _EraseRect and both rectangles
        MOVE.L    (SP),-(SP)
        MOVE.L    (SP),-(SP)
        _EraseRect
        _TENew
        MOVEA.L   (SP)+,A4                  ; the new record
        MOVEA.L   (A4),A0
        MOVE.W    $28(SP),teJust(A0)        ; just. Popping the handle moved this word to $28
        MOVE.L    $2E(SP),D0                ; the length
        BEQ.S     TEXTBOX_NO                ; nothing to put in the record
        MOVE.L    $32(SP),-(SP)             ; the text
        MOVE.L    D0,-(SP)
        MOVE.L    A4,-(SP)
        _TESetText
        MOVE.L    $2A(SP),-(SP)             ; the box
        MOVE.L    A4,-(SP)
        _TEUpdate
TEXTBOX_NO:
        MOVE.L    A4,-(SP)
        _TEDispose
        MOVEQ     #14,D0                    ; text, length, box and just
TEXTBOX_EXIT:
        BRA.S     TECALTEXT_EXIT_3
;---------------------------------------------------------------------------------------------------
; TESetText                                                                                 $00F416
;
; PROCEDURE TESetText (text: Ptr; length: LONGINT; hTE: TEHandle).
; Replaces the text and selects all of it. TECalText rebuilds the
; line table.
;
; In:    4(SP).L  the record
;        8(SP).L  the length
;        12(SP).L  the text
; Out:   the text, the selection and teLines. 12 bytes are removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, TextEdit, TESetText
; Apple: Toolbox/TextEdit/TextEdit.a
;---------------------------------------------------------------------------------------------------
TESetText:
        BSR.W     XTRIMMEASURE_CONT_12
        MOVE.L    (A2)+,D0                  ; the length
        MOVE.W    D0,teSelStart(A3)
        MOVE.W    D0,teSelEnd(A3)           ; selEnd as well: the whole text is selected
        MOVE.W    D0,teLength(A3)           ; teLength
        MOVEA.L   (A2)+,A0                  ; the text
        MOVEA.L   teTextH(A3),A1
        BCLR.B    #7,(A1)                   ; unlock it. PtrToXHand may move the block
        _PtrToXHand                         ; D0 is the length, A0 the text, A1 the handle
        MOVE.L    A4,-(SP)
        _TECalText
TESETTEXT_EXIT:
        BRA.W     TEINSERT_EXIT
;---------------------------------------------------------------------------------------------------
; TECalText                                                                                 $00F43C
;
; PROCEDURE TECalText (hTE: TEHandle). Measures every line. The
; selection is saved, selStart is cleared, and the first two line
; starts are cleared. D7 is $8002, so the compare in the recal
; routine does not take an old start as already correct.
;
; In:    4(SP).L  the record
; Out:   teLines and teNLines. The selection is put back
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, TextEdit, TECalText
; Apple: Toolbox/TextEdit/TextEdit.a
;---------------------------------------------------------------------------------------------------
TECalText:
        BSR.W     XTRIMMEASURE_CONT_12
        MOVE.L    teSelStart(A3),-(SP)      ; both ends of the selection
        CLR.W     teSelStart(A3)            ; the measure starts at the first character
        MOVE.W    #$8002,D7                 ; a change of length the line-start compare does not hit
        CLR.L     teLines(A3)               ; the first two line starts
        BSR.W     TEFINDWORD_CONT_4_CONT_8
        MOVE.L    (SP)+,teSelStart(A3)      ; the selection
;---------------------------------------------------------------------------------------------------
; TECALTEXT_EXIT                                                                            $00F458
;
; The common exit. D0 is how many argument bytes to drop. The
; record is read again, the text is unlocked, and the clip, the
; record's flag byte and the port are put back. The font written
; into the record's port stays there.
;
; TECALTEXT_EXIT removes 4 bytes. TECALTEXT_EXIT_2 uses the D0 of
; the caller. TECALTEXT_EXIT_3 is only the registers and the
; arguments. TENew, TEDispose and TextBox join there.
;
; In:    D0.W  argument bytes, at TECALTEXT_EXIT_2 and _3
; Out:   the caller's stack, with those bytes removed
; Uses:  D0, A0, A3, A4
;---------------------------------------------------------------------------------------------------
TECALTEXT_EXIT:
        MOVEQ     #4,D0
TECALTEXT_EXIT_2:
        MOVEA.L   $32(SP),A4                ; read the handle again: the record may have moved
        MOVEA.L   (A4),A3
        MOVE.W    D0,D4
        MOVEA.L   teTextH(A3),A0
        BCLR.B    #7,(A0)                   ; unlock the text
        MOVE.L    (SP),-(SP)                ; the clip saved on entry
        _SetClip
        _DisposRgn
        MOVE.B    (SP)+,(A4)                ; the record's flag byte. A byte pop adds 2 to SP
        _SetPort                            ; the port saved on entry
        MOVE.W    D4,D0
TECALTEXT_EXIT_3:
        MOVEM.L   (SP)+,D2-D7/A2-A4
        MOVEA.L   (SP)+,A0                  ; the return address
        ADDA.W    D0,SP                     ; drop that many argument bytes
        JMP       (A0)
;---------------------------------------------------------------------------------------------------
; TESetSelect                                                                               $00F480
;
; PROCEDURE TESetSelect (selStart, selEnd: LONGINT; hTE: TEHandle).
; Each bound is a long. The low word is the offset that is kept.
;
; The long above the handle is written at teSelStart, so its low
; word lands in teSelEnd. The next long is written at
; teSelPoint+h, so its low word lands in teSelStart and its high
; word is left in teSelPoint.h.
;
; In:    4(SP).L  the record
;        8(SP).L  selEnd
;        12(SP).L  selStart
; Out:   the selection, the highlight and the caret
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, TextEdit, TESetSelect
; Apple: Toolbox/TextEdit/TextEdit.a
;---------------------------------------------------------------------------------------------------
TESetSelect:
        BSR.W     XTRIMMEASURE_CONT_12
        BSR.W     P_TERECAL_CONT_3          ; take the caret off the screen
        BSR.W     TEUPDATE_CONT_2           ; invert the old highlight away
        MOVE.L    (A2)+,teSelStart(A3)      ; selEnd. The low word lands in teSelEnd
        MOVE.L    (A2)+,teSelPoint+h(A3)    ; selStart. The low word lands in teSelStart
        BSR.W     TETEXTHAND_LOCK_LEN
        BSR.W     P_TERECAL_NO_3            ; show a caret when the new selection is empty
        BSR.W     TEUPDATE_CONT_2           ; highlight the new selection
        BRA.S     TESETTEXT_EXIT
;---------------------------------------------------------------------------------------------------
; TENew                                                                                     $00F4A2
;
; FUNCTION TENew (destRect, viewRect: Rect): TEHandle. A cleared
; record of 104 bytes, an empty text, and the font of the current
; port. teLineHite is ascent plus descent plus leading. The word
; break is the routine in TEWdBreak.
;
; In:    4(SP).L  viewRect
;        8(SP).L  destRect
; Out:   12(SP).L  the record. 8 bytes are removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, TextEdit, TENew
; Apple: Toolbox/TextEdit/TextEdit.a
;---------------------------------------------------------------------------------------------------
TENew:
        MOVEM.L   D2-D7/A2-A4,-(SP)
        MOVEQ     #104,D0                   ; teRecSize, 104 bytes
        _NewHandleClear
        MOVEA.L   A0,A4
        BSET.B    #7,(A4)                   ; lock the record
        MOVEA.L   (A4),A3
        MOVEQ     #0,D0                     ; no text
        _NewHandle
        MOVE.L    A0,teTextH(A3)
        LEA       (A3),A0                   ; teDestRect, then teViewRect
        MOVEA.L   $2C(SP),A2                ; destRect
        MOVE.L    (A2)+,(A0)+
        MOVE.L    (A2)+,(A0)+
        MOVEA.L   $28(SP),A2                ; viewRect
        MOVE.L    (A2)+,(A0)+
        MOVE.L    (A2)+,(A0)+
        SUBQ.W    #8,SP                     ; a FontInfo
        MOVE.L    SP,-(SP)
        _GetFontInfo
        MOVE.W    (SP)+,D0                  ; ascent
        MOVE.W    D0,teAscent(A3)
        ADD.W     (SP)+,D0                  ; plus descent
        ADDQ.W    #2,SP                     ; skip widMax
        ADD.W     (SP)+,D0                  ; plus leading
        MOVE.W    D0,teLineHite(A3)
        MOVEA.L   (A5),A2
        MOVEA.L   (A2),A2                   ; the current port
        MOVE.L    A2,teGrafPort(A3)
        MOVE.L    txFont(A2),teFont(A3)     ; font and face
        MOVE.L    txMode(A2),teMode(A3)     ; mode and size
        MOVE.L    TEWdBreak,teWordBreak(A3)
        BCLR.B    #7,(A4)                   ; unlock the record
        MOVE.L    A4,$30(SP)                ; the result
        MOVEQ     #8,D0                     ; the two rectangles
        BRA.W     TECALTEXT_EXIT_3
;---------------------------------------------------------------------------------------------------
; TEUpdate                                                                                  $00F50A
;
; PROCEDURE TEUpdate (rUpdate: Rect; hTE: TEHandle). Draws the
; lines that meet the rectangle, then the highlight and the caret
; if they are showing.
;
; In:    4(SP).L  the record
;        8(SP).L  the rectangle
; Out:   those lines. 8 bytes are removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, TextEdit, TEUpdate
; Apple: Toolbox/TextEdit/TextEdit.a
;---------------------------------------------------------------------------------------------------
TEUpdate:
        BSR.W     XTRIMMEASURE_CONT_12
        MOVEA.L   (A2)+,A0                  ; the rectangle to redraw
        MOVE.W    (A0),D0                   ; its top
        MOVE.W    bottom(A0),D1             ; its bottom
        BSR.W     XTRIMMEASURE_CONT_6_CONT
        BRA.W     TESCROLL_EXIT             ; the rectangle and the handle
;---------------------------------------------------------------------------------------------------
; TEUPDATE_CONT                                                                             $00F51E
;
; Turns the click offset in D6 into the two ends of a selection.
; They are both D6, unless D2 marks a double click. Then the ends
; are the word around D6.
;
; TEUPDATE_CONT_2 inverts the highlight when the record is active.
; D7 is 1.
;
; In:    D6.W  the character. D2.B  the double-click flag
;        A3.L  the record, for TEUPDATE_CONT_2
; Out:   D0.W and D1.W  the two ends
; Uses:  D0, D1, D7, A0, A1
;---------------------------------------------------------------------------------------------------
TEUPDATE_CONT:
        MOVE.W    D6,D0                     ; both ends are the click, unless this is a double click
        MOVE.W    D6,D1
        TST.B     D2
        BEQ.S     TEUPDATE_EXIT             ; not a double click: both ends stay on this character
        BSR.W     TEDELETE_CONT_CONT_3
TEUPDATE_EXIT:
        RTS
TEUPDATE_CONT_2:
        TST.B     teActive(A3)              ; an inactive record has nothing highlighted
        BEQ.S     TEUPDATE_EXIT
        MOVEM.W   teSelStart(A3),D3-D4      ; the selection
        MOVEQ     #1,D7                     ; highlight
        BRA.W     XTRIMMEASURE_OK_CONT_2
;---------------------------------------------------------------------------------------------------
; TEClick                                                                                   $00F53E
;
; PROCEDURE TEClick (pt: Point; extend: BOOLEAN; hTE: TEHandle).
; A click selects a character, or the word when the same character
; is hit again inside DoubleTime. Extend keeps the far end of the
; old selection as the anchor.
;
; The mouse is tracked until it is released or teClikProc returns
; with Z set. A move inverts the old range and the new range, one
; call for each arrangement of D3 and D4, so the overlap comes
; back and the change stays inverted.
;
; In:    4(SP).L  the record
;        8(SP).W  extend, tested at its high byte
;        10(SP).L  the point
; Out:   the selection, the highlight and the caret
; Uses:  D0, D1, A0, A1, and teClikProc
; Doc:   Inside Macintosh Vol I, TextEdit, TEClick
; Apple: Toolbox/TextEdit/TextEdit.a
;---------------------------------------------------------------------------------------------------
TEClick:
        BSR.W     XTRIMMEASURE_CONT_12
        MOVE.L    $38(SP),teSelPoint(A3)    ; the click, v then h
        BSR.W     TECLICK_CONT_5            ; D6 = the character
        BSR.W     P_TERECAL_CONT_3
        SUBQ.W    #4,SP
        _TickCount
        MOVE.L    (SP),D0
        SUB.L     teClikTime(A3),D0         ; ticks since the previous click
        CMP.L     DoubleTime,D0
        SLE.B     D2                        ; D2 is set when the two clicks are close enough
        CMP.W     teClikLoc(A3),D6
        SEQ.B     D1                        ; D1 is set when the character is the same
        AND.B     D1,D2                     ; D2 marks a double click
        MOVE.W    D6,teClikLoc(A3)
        MOVE.L    (SP)+,teClikTime(A3)
        TST.B     $36(SP)                   ; extend, in the high byte of the word
        BEQ.S     TECLICK_NO_2              ; extend is clear: the old selection is replaced
        MOVEM.W   teSelStart(A3),D0-D1
        CMP.W     D6,D0                     ; the click is at or before selStart
        BCC.S     TECLICK_NO                ; anchor the far end, which is selEnd
        MOVEA.W   D0,A2                     ; anchor selStart
        MOVEA.W   D0,A4
        BRA.S     TECLICK_CONT
TECLICK_NO:
        MOVEA.W   D1,A2                     ; anchor selEnd
        MOVEA.W   D1,A4
TECLICK_CONT:
        MOVE.W    D6,D5                     ; the offset the mouse is on
        BRA.S     TECLICK_CONT_2
TECLICK_NO_2:
        BSR.S     TEUPDATE_CONT_2           ; remove the old highlight
        BSR.S     TEUPDATE_CONT
        MOVEM.W   D0-D1,teSelStart(A3)      ; the caret, or the word on a double click
        MOVEA.W   D0,A2
        MOVEA.W   D1,A4
        MOVE.W    D6,D5
        MOVE.B    teLftClick(A3),teLftCaret(A3)  ; a later caret uses the side this click chose
        BSR.W     P_TERECAL_NO_3
        BSR.S     TEUPDATE_CONT_2
TECLICK_LOOP:
        MOVE.L    teClikProc(A3),D0         ; teClikProc, or 0
        BEQ.S     TECLICK_EMPTY             ; no teClikProc
        MOVEA.L   D0,A0
        JSR       (A0)
        BEQ.S     TECLICK_CONT_4            ; the proc returned Z: stop tracking
TECLICK_EMPTY:
        CLR.W     -(SP)
        _WaitMouseUp
        TST.W     (SP)+
        BEQ.S     TECLICK_CONT_4            ; the button is up
        PEA       teSelPoint(A3)            ; teSelPoint
        _GetMouse
        BSR.S     TECLICK_CONT_5
        CMP.W     D6,D5
        BEQ.S     TECLICK_LOOP              ; the character did not change
        BSR.W     P_TERECAL_CONT_3
TECLICK_CONT_2:
        BSR.W     TEUPDATE_CONT
        LEA       teSelEnd(A3),A0
        CMPA.W    D6,A4                     ; the anchor against the new character
        BCS.S     TECLICK_OK
        MOVE.W    -(A0),D3
        MOVE.W    D0,(A0)+
        MOVE.W    D0,D4
        SWAP      D3
        SWAP      D4
        MOVE.W    A4,D3
        MOVE.W    (A0)+,D4
        MOVE.W    A4,-(A0)
        BRA.S     TECLICK_CONT_3
TECLICK_OK:
        CMPA.W    D6,A2                     ; the click is still inside the anchored end
        BHI.S     TECLICK_OK_2              ; no change to invert
        MOVE.W    (A0)+,D3
        MOVE.W    D1,-(A0)
        MOVE.W    D1,D4
        SWAP      D3
        SWAP      D4
        MOVE.W    -(A0),D3
        MOVE.W    A2,D4
        MOVE.W    A2,(A0)+
TECLICK_CONT_3:
        MOVEQ     #1,D7                     ; highlight
        BSR.W     XTRIMMEASURE_OK_CONT_2
        SWAP      D3                        ; the other arrangement of the two ranges
        SWAP      D4
        BSR.W     XTRIMMEASURE_OK_CONT_2
TECLICK_OK_2:
        MOVE.W    D6,D5
        BRA.S     TECLICK_LOOP
TECLICK_CONT_4:
        BSR.W     P_TERECAL_NO_3
        MOVEQ     #10,D0                    ; the point, the extend word and the handle
        BRA.W     TECALTEXT_EXIT_2
;---------------------------------------------------------------------------------------------------
; TECLICK_CONT_5                                                                            $00F61C
;
; The character at teSelPoint. The vertical position is a line
; index. On that line, TEDoText with D7 = 0 walks until the point
; is inside the line rectangle.
;
; In:    A3.L  the record. teSelPoint is the point
; Out:   D6.W  the character. 0 above the text, teLength below it
; Uses:  D0, D1, D3, D4, D7, A0, A1
;---------------------------------------------------------------------------------------------------
TECLICK_CONT_5:
        MOVE.W    teSelPoint(A3),D0         ; v of the click
        BSR.W     XTRIMMEASURE_CONT_6
        BGE.S     TECLICK_CONT_6            ; past the last line
        ADD.W     D0,D0                     ; line index to a word offset
        BLT.S     TECLICK_CONT_5_CONT_2     ; above the first line
        MOVEM.W   teLines(A3,D0.W),D3-D4    ; the start of this line and of the next
        MOVEQ     #0,D7                     ; find the character
        BSR.S     XTRIMMEASURE_OK_CONT_2
        MOVE.W    D0,D6                     ; the character offset
        RTS
TECLICK_CONT_6:
        MOVE.W    teLength(A3),D6           ; the point is below the text
        RTS
TECLICK_CONT_5_CONT_2:
        MOVEQ     #0,D6                     ; the point is above the text
        RTS
TECLICK_CONT_5_CONT_3:
        MOVE.W    teLineHite(A3),D0         ; one line lower: the line rectangle and the pen
        ADD.W     D0,teSelRect(A3)
        ADD.W     D0,teSelRect+bottom(A3)
        ADD.W     D0,pnLoc(A2)
        RTS
TECLICK_CONT_5_CONT_4:
        MOVE.W    D3,-(SP)
        MOVE.W    (A4),D3
        BSR.S     TECLICK_CONT_5_CONT_7
        MOVE.W    (SP)+,D3
        MOVE.W    teDestRect+right(A3),D1
        SUB.W     teDestRect+left(A3),D1    ; right minus left
        SUB.W     D0,D1                     ; minus the text width
        SUBQ.W    #1,D1                     ; one pixel less than the destination
        TST.W     teJust(A3)
        BEQ.S     TECLICK_CONT_5_CONT_6     ; teJust 0: leave the pen at the left
        BMI.S     TECLICK_CONT_5_CONT_5     ; negative: the whole free run, so the line sits at the right
        ASR.W     #1,D1                     ; positive: half of it, so the line is centered
TECLICK_CONT_5_CONT_5:
        ADD.W     D1,pnLoc+h(A2)
TECLICK_CONT_5_CONT_6:
        ADDQ.W    #1,pnLoc+h(A2)            ; then one pixel in from that edge
        RTS
TECLICK_CONT_5_CONT_7:
        MOVE.W    D3,-(SP)
;---------------------------------------------------------------------------------------------------
; XTRIMMEASURE_OK                                                                           $00F67E
;
; The width from D6 to D3, after trailing breaks are dropped.
; D3 is restored. TECLICK_CONT_5_CONT_4 uses the full line, then
; moves the pen for teJust: 0 stays left, a negative value goes
; right, and a positive value is centered. One pixel is added
; after that.
;
; In:    D6.W  the start. D3.W  the end. A3.L  the record
;        A4.L  the next line start, for the justification
; Out:   D0.W  the width. The pen moves when justifying
; Uses:  D0, D1, A0, A1
;---------------------------------------------------------------------------------------------------
XTRIMMEASURE_OK:
        SUBQ.W    #1,D3                     ; step back while the character is a break
        CMP.W     D3,D6
        BEQ.S     XTRIMMEASURE_OK_CONT      ; back at the start of the span
        MOVEA.W   D3,A1
        BSR.W     TEFINDWORD_CONT_4
        BNE.S     XTRIMMEASURE_OK           ; a break: keep going. A word character stops the walk
XTRIMMEASURE_OK_CONT:
        ADDQ.W    #1,D3                     ; the first character after the trimmed tail
        BSR.S     XTRIMMEASURE_OK_OK
        MOVE.W    (SP)+,D3
        RTS
XTRIMMEASURE_OK_OK:
        SUBQ.W    #2,SP
        MOVEA.L   teTextH(A3),A0
        MOVE.L    (A0),-(SP)
        MOVE.W    D6,-(SP)
        MOVE.W    D3,-(SP)
        SUB.W     D6,(SP)
        _TextWidth                          ; width from D6 up to D3
        MOVE.W    (SP)+,D0
        RTS
XTRIMMEASURE_OK_CONT_2:
        MOVE.L    TEDoText,-(SP)            ; the routine TEInit stored
        RTS
;---------------------------------------------------------------------------------------------------
; XTRIMMEASURE_OK_CONT_3                                                                    $00F6AE
;
; The routine TEInit stores in TEDoText. D3 and D4 are a range of
; characters and D7 chooses the work:
;
;     0       the character at teSelPoint. D6 returns it
;     1       invert the range, or call teHiHook
;     -1      erase each line of the range and draw it
;     -2      put the pen and the line rectangle at a caret
;
; An offset that is both the end of a line and the start of the
; next belongs to the next line. A caret with teLftCaret clear
; stays on the line above. teSelRect is the line being worked on.
; A piece that starts a line sets the left edge to $8002, and a
; piece that ends a line sets the right edge to $7FFE, so the
; hit test covers the line.
;
; In:    D3.W and D4.W  the range. D7.W  the action
;        A3.L  the record
; Out:   D0.W  the character when D7 is 0. A0.L  the port
; Uses:  D0-D7, A0, A1, A4 are saved and restored. A0 returns
;        the port
; Apple: Toolbox/TextEdit/TextEdit.a
;---------------------------------------------------------------------------------------------------
XTRIMMEASURE_OK_CONT_3:
        MOVEM.L   D2-D7/A2-A4,-(SP)
        MOVEA.L   (A5),A2
        MOVEA.L   (A2),A2
        MOVE.W    (A3),D0                   ; teDestRect.top
        MOVE.W    D0,teSelRect(A3)
        ADD.W     teLineHite(A3),D0
        MOVE.W    D0,teSelRect+bottom(A3)
        MOVE.L    (A3),pnLoc(A2)            ; the pen starts at the top left of teDestRect
        MOVE.W    teAscent(A3),D0
        ADD.W     D0,pnLoc(A2)              ; then down by the ascent
        CMP.W     D3,D4
        BCC.S     XTRIMMEASURE_OK_CONT_4    ; D3 is already the low end
        EXG       D4,D3                     ; put the low end in D3
XTRIMMEASURE_OK_CONT_4:
        LEA       teLines(A3),A4
XTRIMMEASURE_OK_CONT_5:
        MOVE.W    (A4)+,D6                  ; D6 = the start of this line
        MOVE.W    (A4),D0
        CMP.W     teLength(A3),D0           ; the next start is past the text: this is the last line
        BCC.S     XTRIMMEASURE_OK_CONT_7
        CMP.W     D0,D3
        BCS.S     XTRIMMEASURE_OK_NO        ; the range begins on this line
        BNE.S     XTRIMMEASURE_OK_CONT_6    ; the range begins later
        CMPI.W    #$FFFE,D7                 ; D7 = -2: a caret may stay on this line
        BNE.S     XTRIMMEASURE_OK_CONT_6
        TST.B     teLftCaret(A3)
        BEQ.S     XTRIMMEASURE_OK_NO        ; teLftCaret clear: the caret stays at the right of this line
XTRIMMEASURE_OK_CONT_6:
        BSR.W     TECLICK_CONT_5_CONT_3
        BRA.S     XTRIMMEASURE_OK_CONT_5
XTRIMMEASURE_OK_CONT_7:
        CMPI.B    #$FE,D7                   ; the low byte of -2: the caret, on the last line
        BNE.S     XTRIMMEASURE_OK_NO
        MOVEA.L   teTextH(A3),A0
        MOVEA.L   (A0),A0
        MOVE.B    -1(A0,D0.W),D1
        CMPI.B    #$0D,D1                   ; the byte before the end of the line, against a return
        BNE.S     XTRIMMEASURE_OK_NO
        CMP.W     D3,D0                     ; the caret offset is this line's end
        BNE.S     XTRIMMEASURE_OK_NO        ; the caret is not on that return
        BSR.W     TECLICK_CONT_5_CONT_3
        MOVE.W    (A4),D6
        BRA.S     XTRIMMEASURE_OK_CONT_8    ; the caret moves to the line after the return
XTRIMMEASURE_OK_NO:
        BSR.W     XTRIMMEASURE_OK_OK        ; width from the line start up to the range
        ADD.W     D0,pnLoc+h(A2)
XTRIMMEASURE_OK_CONT_8:
        BSR.W     TECLICK_CONT_5_CONT_4
        MOVE.W    D3,D6
        BRA.W     XTRIMMEASURE_OK_CONT_16   ; drawing starts at the low end of the range
XTRIMMEASURE_OK_CONT_9:
        CMP.W     (A4),D6
        BCS.S     XTRIMMEASURE_OK_CONT_10   ; still before the end of this line
        ADDQ.W    #2,A4
        MOVE.W    pnLoc(A2),D0
        CMP.W     teViewRect+bottom(A3),D0
        BGT.W     XTRIMMEASURE_OK_OK_2      ; the pen has gone below teViewRect
        BSR.W     TECLICK_CONT_5_CONT_3
        MOVE.W    teDestRect+left(A3),pnLoc+h(A2)  ; the next line starts at the left of teDestRect
        BSR.W     TECLICK_CONT_5_CONT_4
XTRIMMEASURE_OK_CONT_10:
        MOVE.W    pnLoc+h(A2),teSelRect+left(A3)
        MOVE.W    pnLoc+h(A2),Scratch8
        TST.W     D7                        ; D7 = 0: find the character under the point
        BNE.S     XTRIMMEASURE_OK_NO_2
        MOVE.W    D6,D3
        ADDQ.W    #1,D3
        BRA.S     XTRIMMEASURE_OK_CONT_12
XTRIMMEASURE_OK_NO_2:
        CMP.W     (A4),D4
        BCC.S     XTRIMMEASURE_OK_CONT_11   ; this piece runs to the end of the line
        MOVE.W    D4,D3
        BRA.S     XTRIMMEASURE_OK_CONT_12
XTRIMMEASURE_OK_CONT_11:
        MOVE.W    (A4),D3
XTRIMMEASURE_OK_CONT_12:
        BSR.W     XTRIMMEASURE_OK_OK        ; the width of this piece
        MOVE.W    D0,D2
        ADD.W     pnLoc+h(A2),D0
        MOVE.W    D0,D5
        MOVE.W    D0,-(SP)
        MOVE.W    D0,teSelRect+right(A3)
        CMP.W     -2(A4),D6                 ; this piece still starts at the line start
        BNE.S     XTRIMMEASURE_OK_NO_3
        MOVE.W    #$8002,teSelRect+left(A3) ; this piece starts the line, so the hit rectangle covers it
        ADD.W     D5,D5
        SUB.W     Scratch8,D5
        SUB.W     D2,D5
XTRIMMEASURE_OK_NO_3:
        CMP.W     (A4),D3
        BNE.S     XTRIMMEASURE_OK_CONT_13
        MOVE.W    #$7FFE,teSelRect+right(A3)  ; the piece runs to the line end
        MOVEA.L   teTextH(A3),A0
        MOVEA.L   (A0),A0
        CMPI.B    #$0D,0(A0,D6.W)           ; a return
        BNE.S     XTRIMMEASURE_OK_CONT_13
        MOVE.W    #$7000,D5                 ; treat the click as the left half of that return
XTRIMMEASURE_OK_CONT_13:
        TST.W     D7
        BPL.S     XTRIMMEASURE_OK_CONT_14   ; D7 is not negative, so this piece is not drawn
        PEA       teSelRect(A3)
        _EraseRect                          ; the line rectangle
        MOVEA.L   teTextH(A3),A0
        MOVE.L    (A0),-(SP)
        MOVE.W    D6,-(SP)
        MOVE.W    D3,-(SP)
        SUB.W     D6,(SP)
        _DrawText
XTRIMMEASURE_OK_CONT_14:
        MOVE.W    D3,D6
        MOVE.W    (SP)+,pnLoc+h(A2)
        TST.W     D7
        BLE.S     XTRIMMEASURE_OK_CONT_15   ; D7 is not positive, so this piece is not highlighted
        MOVE.L    teHiHook(A3),D0
        BSR.S     XTRIMMEASURE_CONT_7
XTRIMMEASURE_OK_CONT_15:
        TST.W     D7
        BNE.S     XTRIMMEASURE_OK_CONT_16
        CLR.W     -(SP)
        MOVE.L    teSelPoint(A3),-(SP)
        PEA       teSelRect(A3)
        _PtInRect                           ; the point against the line rectangle
        TST.B     (SP)+
        BEQ.S     XTRIMMEASURE_OK_CONT_16   ; try the next line
        SF.B      teLftClick(A3)            ; teLftClick clear
        SUB.W     teSelPoint+h(A3),D5
        SUB.W     teSelPoint+h(A3),D5
        ADD.W     Scratch8,D5
        BLT.S     XTRIMMEASURE_OK_OK_2      ; the point is on the right half: keep the offset after it
        SUBQ.W    #1,D6                     ; the left half: the offset before this character
        ST.B      teLftClick(A3)            ; teLftClick set
        BRA.S     XTRIMMEASURE_OK_OK_2
XTRIMMEASURE_OK_CONT_16:
        CMP.W     D4,D6
        BCC.S     XTRIMMEASURE_OK_CONT_17   ; the range is finished
        CMP.W     teLength(A3),D6
        BCS.W     XTRIMMEASURE_OK_CONT_9    ; another line still holds part of the range
XTRIMMEASURE_OK_CONT_17:
        MOVEQ     #0,D6
XTRIMMEASURE_OK_OK_2:
        MOVE.W    D6,D0                     ; D0 returns the character when D7 was 0
        MOVEA.L   A2,A0                     ; A0 returns the port. The pen is where the walk left it
        MOVEM.L   (SP)+,D2-D7/A2-A4
        RTS
XTRIMMEASURE_CONT_7:
        PEA       teSelRect(A3)
        BEQ.S     XTRIMMEASURE_NO_5         ; no hook: invert the rectangle already pushed
        MOVEA.L   D0,A0
        JMP       (A0)                      ; teHiHook or teCarHook, with the rectangle on the stack
XTRIMMEASURE_NO_5:
        _InverRect
        RTS
;---------------------------------------------------------------------------------------------------
; XTRIMMEASURE_CONT_12                                                                      $00F82E
;
; The common entry. Saves D2-D7/A2-A4 and ten bytes of local
; state, locks the record, and makes teGrafPort current. The clip
; is saved, replaced by teViewRect, then intersected with the
; clip that was saved. The record's font, face, mode and size are
; copied into that port.
;
; The RTS returns to the trap. A3 is the record, A4 its handle
; and A2 the arguments above the handle.
;
; In:    the handle is the long above the trap's return
; Out:   A2 arguments, A3 record, A4 handle
; Uses:  D0, D1, A0, A1. D2-D7 and A2-A4 are on the stack
;---------------------------------------------------------------------------------------------------
XTRIMMEASURE_CONT_12:
        MOVEA.L   (SP)+,A0
        MOVEM.L   D2-D7/A2-A4,-(SP)
        SUBA.W    #$000A,SP                 ; ten bytes: the clip, the flag byte and the port
        MOVE.L    A0,-(SP)
        MOVEA.L   $36(SP),A4                ; the handle
        MOVEA.L   (A4),A3
        MOVE.B    (A4),8(SP)                ; its flag byte, lock bit included
        PEA       $A(SP)                    ; the saved port goes in the local area
        _GetPort
        BSET.B    #7,(A4)                   ; lock the record
        MOVEA.L   teGrafPort(A3),A2
        MOVE.L    A2,-(SP)
        _SetPort
        SUBQ.W    #4,SP
        _NewRgn
        MOVE.L    (SP),8(SP)                ; the region stays in the local area
        MOVE.L    (SP),-(SP)
        _GetClip                            ; that region receives the clip
        PEA       teViewRect(A3)
        _ClipRect                           ; the port clip becomes teViewRect
        MOVE.L    clipRgn(A2),-(SP)
        MOVE.L    (SP),-(SP)
        _SectRgn                            ; old clip intersected with that, stored back in the port
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.L    teFont(A3),txFont(A0)     ; font and face from the record
        MOVE.L    teMode(A3),txMode(A0)     ; mode and size
;---------------------------------------------------------------------------------------------------
; TETEXTHAND_LOCK_LEN                                                                       $00F880
;
; Locks the text and sets teLength from its size. selEnd is cut
; back to the length. If selStart is past selEnd, it is cut back
; too. The two ends are then ordered.
;
; In:    A3.L  the record
; Out:   teLength and the selection. A2.L  the arguments
; Uses:  D0, D1, A0
;---------------------------------------------------------------------------------------------------
TETEXTHAND_LOCK_LEN:
        MOVEA.L   teTextH(A3),A0
        _HLock                              ; lock the text
        _GetHandleSize
        MOVE.W    D0,teLength(A3)           ; teLength from the handle, not from the field
        MOVE.W    teSelEnd(A3),D1
        SUB.W     D0,D1
        BLS.S     XTRIMMEASURE_CONT_7_OK    ; selEnd is inside the text
        MOVE.W    D0,teSelEnd(A3)           ; pull selEnd back to the length
XTRIMMEASURE_CONT_7_OK:
        MOVE.W    teSelStart(A3),D1
        SUB.W     teSelEnd(A3),D1
        BLS.S     XTRIMMEASURE_CONT_7_OK_2  ; selStart is at or before selEnd
        SUB.W     D1,teSelStart(A3)         ; pull selStart back to selEnd
XTRIMMEASURE_CONT_7_OK_2:
        BSR.S     XTRIMMEASURE_CONT_15
        LEA       $3A(SP),A2                ; A2 = the arguments above the handle. The RTS drops 4
        RTS
;---------------------------------------------------------------------------------------------------
; XTRIMMEASURE_CONT_15                                                                      $00F8AE
;
; Orders teSelStart and teSelEnd. On return the low word of D0 is
; the high end, and A2 points at teSelStart.
;
; In:    A3.L  the record
; Out:   the two words, in order. D0 holds them. A2.L  teSelStart
; Uses:  D0, A2
;---------------------------------------------------------------------------------------------------
XTRIMMEASURE_CONT_15:
        LEA       teSelStart(A3),A2
        MOVE.L    (A2),D0
        CMP.W     (A2),D0                   ; compare selEnd with selStart
        BCC.S     XTRIMMEASURE_OK_6         ; already in order
        SWAP      D0                        ; exchange the two words
        MOVE.L    D0,(A2)
XTRIMMEASURE_OK_6:
        RTS
;---------------------------------------------------------------------------------------------------
; TECopy                                                                                    $00F8BE
;
; PROCEDURE TECopy (hTE: TEHandle). The selected bytes are copied
; into the TextEdit scrap.
;
; In:    4(SP).L  the record
; Out:   TEScrpLength and TEScrpHandle. 4 bytes are removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, TextEdit, TECopy
; Apple: Toolbox/TextEdit/TextEdit.a
;---------------------------------------------------------------------------------------------------
TECopy:
        BSR.W     XTRIMMEASURE_CONT_12
        BSR.S     XTRIMMEASURE_CONT_15
        SUB.W     (A2),D0                   ; selEnd minus selStart
        MOVE.W    D0,TEScrpLength
        MOVEA.L   teTextH(A3),A0
        MOVEA.L   (A0),A0
        ADDA.W    (A2),A0                   ; the first selected byte
        MOVEA.L   TEScrpHandle,A1
        MOVEQ     #0,D0
        MOVE.W    TEScrpLength,D0
        _PtrToXHand                         ; into the scrap handle
TECOPY_EXIT:
        BRA.W     TECALTEXT_EXIT
;---------------------------------------------------------------------------------------------------
; TECut                                                                                     $00F8E2
;
; PROCEDURE TECut (hTE: TEHandle). Copies the selection, then
; deletes it.
;
; In:    4(SP).L  the record
; Out:   the scrap, the text and the lines. 4 bytes are removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, TextEdit, TECut
; Apple: Toolbox/TextEdit/TextEdit.a
;---------------------------------------------------------------------------------------------------
TECut:
        BSR.W     XTRIMMEASURE_CONT_12
        MOVE.L    A4,-(SP)
        MOVE.L    A4,-(SP)
        _TECopy
        _TEDelete
        BRA.S     TECOPY_EXIT
;---------------------------------------------------------------------------------------------------
; TEDelete                                                                                  $00F8F0
;
; PROCEDURE TEDelete (hTE: TEHandle). Deletes the selection. The
; text is unlocked and _Munger removes the bytes at selStart.
; The result from _Munger is not tested. teLines is rebuilt and
; the lines are drawn. Left alignment starts at the word around
; the selection. Any other alignment starts at the first
; character.
;
; In:    4(SP).L  the record
; Out:   the text, teLines and the screen. 4 bytes are removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, TextEdit, TEDelete
; Apple: Toolbox/TextEdit/TextEdit.a
;---------------------------------------------------------------------------------------------------
TEDelete:
        BSR.W     XTRIMMEASURE_CONT_12
        BSR.W     P_TERECAL_CONT_3
        BSR.S     TEDELETE_CONT
        BSR.S     TEDELETE_CONT_CONT_2
        BSR.W     P_TERECAL_NO_3
        BRA.S     TECOPY_EXIT
TEDELETE_CONT:
        BSR.S     XTRIMMEASURE_CONT_15
        MOVE.W    D0,D7
        SUB.W     (A2),D7                   ; D7 = the number of selected bytes
        BEQ.S     TEDELETE_EMPTY            ; nothing selected
        SUBQ.L    #4,SP
        MOVEA.L   teTextH(A3),A0
        MOVE.L    A0,-(SP)
        _HUnlock                            ; Munger may resize the text
        MOVE.W    (A2),-(SP)                ; the offset
        CLR.W     -(SP)                     ; the high word of the long offset
        CLR.L     -(SP)                     ; ptr1 = 0: do not search
        MOVE.W    D7,-(SP)
        CLR.W     -(SP)
        CLR.L     -(SP)                     ; ptr2 = 0
        CLR.L     -(SP)                     ; len2 = 0: delete, and insert nothing
        _Munger                             ; the result is dropped
        ADDQ.L    #4,SP
        SUB.W     D7,teLength(A3)
        MOVE.W    (A2)+,(A2)                ; selEnd = selStart
TEDELETE_EMPTY:
        RTS
TEDELETE_CONT_CONT_2:
        MOVEQ     #0,D2
        MOVE.W    teLength(A3),D4
        BSR.W     TEFINDWORD_CONT_4_CONT_8
        MOVE.W    D2,D3                     ; D3 = 0: draw from the first character
        MOVE.W    teNLines(A3),D0
        MULU.W    teLineHite(A3),D0         ; the height of the whole text
        LEA       teSelRect+bottom(A3),A0
        MOVE.L    #$7FF07FF0,(A0)           ; bottom and right, past any view
        MOVE.L    (A3),-(A0)                ; top and left from teDestRect
        ADD.W     D0,(A0)                   ; the top moves down by the height of the text
        MOVE.L    A0,-(SP)
        _EraseRect
        TST.W     teJust(A3)
        BNE.S     TEDELETE_CONT_NO          ; not left alignment: the draw stays at offset 0
        BSR.S     TEDELETE_CONT_OK
        MOVE.W    D0,D3
        BEQ.S     TEDELETE_CONT_NO          ; the word starts at offset 0
        SUBQ.W    #1,D3                     ; draw starts one byte before that word
TEDELETE_CONT_NO:
        MOVEQ     #-1,D7                    ; draw
        BRA.W     XTRIMMEASURE_OK_CONT_2
TEDELETE_CONT_OK:
        MOVE.W    teSelStart(A3),D0
TEDELETE_CONT_CONT_3:
        MOVE.W    D0,D1
        BEQ.S     TEFINDWORD_CONT           ; offset 0 has no previous character
TEDELETE_CONT_CONT_4:
        SUBQ.W    #1,D0
        BLS.S     TEFINDWORD_CONT           ; stepped back to the first byte
        MOVEA.W   D0,A1
        BSR.S     TEFINDWORD_CONT_4
        BEQ.S     TEDELETE_CONT_CONT_4      ; not a break: this character is still in the word
        ADDQ.W    #1,D0                     ; the first character of the word
TEFINDWORD_CONT:
        CMP.W     teLength(A3),D1
        BCC.S     TEFINDWORD_DONE
        MOVEA.W   D1,A1
        BSR.S     TEFINDWORD_CONT_4
        BNE.S     TEFINDWORD_DONE           ; a break: D1 is the end of the word
        ADDQ.W    #1,D1
        BRA.S     TEFINDWORD_CONT
TEFINDWORD_DONE:
        RTS
;---------------------------------------------------------------------------------------------------
; TEFINDWORD_CONT_4                                                                         $00F98E
;
; Calls the record's word break. The character is at offset A1
; in the text. Z is clear when that byte is a break.
;
; TEDELETE_CONT_CONT_3 uses it to find both ends of the word
; around an offset. The end is the break, and the start is the
; character after the previous break.
;
; In:    A1.W  the offset. A3.L  the record
; Out:   Z clear when the character is a break
; Uses:  D0, A0, A1 are saved
;---------------------------------------------------------------------------------------------------
TEFINDWORD_CONT_4:
        MOVEM.L   D0/A0-A1,-(SP)
        MOVE.W    A1,D0
        MOVEA.L   teTextH(A3),A0
        MOVEA.L   (A0),A0
        MOVEA.L   teWordBreak(A3),A1        ; the record's word break, copied from TEWdBreak
        JSR       (A1)
        MOVEM.L   (SP)+,D0/A0-A1
        RTS
;---------------------------------------------------------------------------------------------------
; TEFINDWORD_CONT_4_CONT                                                                    $00F9A6
;
; The routine TEInit stores in TEWdBreak. A space or any byte
; below it is a break.
;
; In:    A0.L  the text. D0.W  the offset
; Out:   D0.B  nonzero, and Z clear, when the byte is a break
; Uses:  D0
;---------------------------------------------------------------------------------------------------
TEFINDWORD_CONT_4_CONT:
        CMPI.B    #$20,0(A0,D0.W)
        SLS.B     D0                        ; set when the byte is a space or below
        TST.B     D0
        RTS
;---------------------------------------------------------------------------------------------------
; TEFINDWORD_CONT_4_NEXT                                                                    $00F9B2
;
; The end of the line that starts at D6. The limit is one pixel
; less than the destination width. The first pass stops on word
; breaks. If even the first word is too wide, a second pass stops
; on characters. A return always ends the line. teCROnly skips
; the width test, so only a return ends the line.
;
; The offset returned is one past the last piece that fit, so the
; break that ended the line stays on it.
;
; In:    D6.W  the line start. A3.L  the record
; Out:   D0.W  the next line's start
; Uses:  D0, D1, D3, D5, D7, A0, A1. D1-D7, A1 and A2 are saved
;---------------------------------------------------------------------------------------------------
TEFINDWORD_CONT_4_NEXT:
        MOVEM.L   D1-D7/A1-A2,-(SP)
        MOVEA.W   teDestRect+right(A3),A2   ; teDestRect.right
        SUBA.W    teDestRect+left(A3),A2
        SUBQ.W    #1,A2                     ; one less than the destination width
        MOVEQ     #-2,D5                    ; no piece has fit
        MOVEQ     #-1,D7                    ; first pass: break on words
TEFINDWORD_CONT_4_CONT_2:
        MOVE.W    D6,D3
TEFINDWORD_CONT_4_CONT_3:
        CMP.W     teLength(A3),D3
        BCC.S     TEFINDWORD_CONT_4_CONT_6  ; the rest of the text fits on this line
        TST.B     teCROnly(A3)              ; nonzero: only a return ends a line
        BNE.S     TEFINDWORD_CONT_4_NO
        TST.W     D7
        BEQ.S     TEFINDWORD_CONT_4_CONT_4  ; second pass: one character at a time
        MOVE.W    D3,D0
        BSR.S     TEDELETE_CONT_CONT_3
        BRA.S     TEFINDWORD_CONT_4_CONT_5
TEFINDWORD_CONT_4_CONT_4:
        MOVE.W    D3,D1
        ADDQ.W    #1,D1
TEFINDWORD_CONT_4_CONT_5:
        MOVE.W    D1,D3
        BSR.W     TECLICK_CONT_5_CONT_7
        CMP.W     A2,D0
        BGE.S     TEFINDWORD_CONT_4_CONT_7  ; this piece does not fit
TEFINDWORD_CONT_4_NO:
        MOVE.W    D3,D5                     ; the last end that did fit
        MOVEA.L   teTextH(A3),A0
        MOVEA.L   (A0),A0
        CMPI.B    #$0D,0(A0,D3.W)
        BEQ.S     TEFINDWORD_CONT_4_CONT_7  ; a return ends the line
        ADDQ.W    #1,D3
        BRA.S     TEFINDWORD_CONT_4_CONT_3
TEFINDWORD_CONT_4_CONT_6:
        MOVE.W    teLength(A3),D5
        SUBQ.W    #1,D5
TEFINDWORD_CONT_4_CONT_7:
        MOVEQ     #0,D7                     ; the restart measures by characters
        ADDQ.W    #1,D5                     ; one past the last piece that fit
        BMI.S     TEFINDWORD_CONT_4_CONT_2  ; nothing fit: D5 was -2
        MOVE.W    D5,D0
        MOVEM.L   (SP)+,D1-D7/A1-A2
        RTS
TEFINDWORD_CONT_4_CONT_8:
        MOVE.L    TERecal,-(SP)             ; the routine TEInit stored
        RTS
;---------------------------------------------------------------------------------------------------
; TEFINDWORD_CONT_4_CONT_9                                                                  $00FA18
;
; The routine TEInit stores in TERecal. Line starts before the
; edit are kept. From the edited line, new ends are measured.
; When an old start minus a new end equals D7, that start and
; the ones after it are shifted by -D7 instead of being measured.
; D7 is the number of bytes removed, so it is negative when text
; was inserted.
;
; An empty text gets teNLines 0. Otherwise the extra word after
; the last line holds the end of the text, and teNLines does not
; count a line past that end.
;
; In:    A3.L  the record. A4.L  its handle. D7.W  the byte change
; Out:   teLines and teNLines
; Uses:  D0-D6, A0-A2
;---------------------------------------------------------------------------------------------------
TEFINDWORD_CONT_4_CONT_9:
        LINK.W    A6,#0
        MOVEM.L   D2-D6/A2,-(SP)
        LEA       teNLines(A3),A2
        CLR.W     (A2)+                     ; teNLines = 0, and A2 moves to teLines
        BSR.W     TEDELETE_CONT_OK          ; the word at or before the selection
        MOVE.W    D0,D3
        BEQ.S     TEFINDWORD_CONT_4_CONT_11
        SUBQ.W    #1,D3                     ; the character before that word
TEFINDWORD_CONT_4_CONT_10:
        MOVE.W    (A2)+,D6
        MOVE.W    D6,-$16(A6)               ; stored below A6 and not read again
        MOVE.W    (A2),D0
        CMP.W     teLength(A3),D0
        BCC.S     TEFINDWORD_CONT_4_CONT_13 ; this line holds the edit
        CMP.W     D0,D3
        BCS.S     TEFINDWORD_CONT_4_CONT_13 ; this line holds the edit
        ADDQ.W    #1,teNLines(A3)           ; keep this old start
        BRA.S     TEFINDWORD_CONT_4_CONT_10
TEFINDWORD_CONT_4_CONT_11:
        MOVE.W    (A2)+,D6
        BRA.S     TEFINDWORD_CONT_4_CONT_13
TEFINDWORD_CONT_4_CONT_12:
        CMP.W     teLength(A3),D6
        BCC.S     P_TERECAL_DONE_2          ; no text is left to measure
TEFINDWORD_CONT_4_CONT_13:
        BSR.W     TEFINDWORD_CONT_4_NEXT    ; D0 = the end of a new line
        MOVE.W    D0,D3
        CMP.W     teSelEnd(A3),D3
        BLS.S     TEFINDWORD_CONT_4_NO_2    ; still before the old selEnd: keep measuring
        SUB.W     D3,(A2)
        CMP.W     (A2),D7                   ; old start minus the new end
        BEQ.S     TEFINDWORD_CONT_4_OK      ; equal to D7: the starts after this only shift
TEFINDWORD_CONT_4_NO_2:
        BSR.S     P_TERECAL_NEXT_3
        MOVE.W    D3,(A2)+
        MOVE.W    D3,D6
        BRA.S     TEFINDWORD_CONT_4_CONT_12
TEFINDWORD_CONT_4_OK:
        MOVE.W    D3,-$E(A6)                ; stored below A6 and not read again
        ADD.W     D3,(A2)
P_TERECAL_NO_2:
        BSR.S     P_TERECAL_NEXT_3
        SUB.W     D7,(A2)                   ; this old start moves by -D7
        MOVE.W    (A2)+,D6
        CMP.W     teLength(A3),D6
        BCS.S     P_TERECAL_NO_2            ; this shifted start is still inside the text
P_TERECAL_DONE_2:
        BSR.S     P_TERECAL_NEXT_3
        MOVE.W    D6,-(A2)                  ; the extra entry: the end of the text
        SUBQ.W    #1,teNLines(A3)           ; the extra start stored above is not a line
        TST.W     teLength(A3)
        BNE.S     P_TERECAL_DONE_3
        CLR.W     teNLines(A3)              ; no text: no lines
P_TERECAL_DONE_3:
        MOVEM.L   (SP)+,D2-D6/A2
        UNLK      A6
        RTS
;---------------------------------------------------------------------------------------------------
; P_TERECAL_NEXT_3                                                                          $00FA98
;
; Makes room for one more line start. The record needs 104 bytes
; plus two per line. Eight more are added when it has to grow.
; The record is unlocked for the resize and locked again. A2 is
; rebuilt if the block moves.
;
; In:    A3.L  the record. A4.L  its handle. A2 points into it
; Out:   teNLines is one greater. A3 may be a new address
; Uses:  D0, D1, A0
;---------------------------------------------------------------------------------------------------
P_TERECAL_NEXT_3:
        ADDQ.W    #1,teNLines(A3)
        MOVEA.L   A4,A0
        _GetHandleSize
        MOVE.L    D0,D1
        MOVEQ     #104,D0
        ADD.W     teNLines(A3),D0           ; 104, plus two bytes for every line
        ADD.W     teNLines(A3),D0
        CMP.L     D0,D1
        BGE.S     P_TERECAL_DONE_4          ; the record is already large enough
        SUBA.L    A3,A2                     ; A2 becomes an offset in case the block moves
        ADDQ.W    #8,D0                     ; eight bytes to spare
        BCLR.B    #7,(A4)                   ; unlock while the size changes
        _SetHandleSize
        _HLock
        MOVEA.L   (A4),A3
        ADDA.L    A3,A2                     ; A2 points into the line table again
P_TERECAL_DONE_4:
        RTS
;---------------------------------------------------------------------------------------------------
; P_TERECAL_NO_3                                                                            $00FAC2
;
; The caret. P_TERECAL_NO_3 shows it when the record is active
; and the selection is empty. P_TERECAL_CONT_3 takes it away.
; Each of them changes teCarAct and, if teCarOn says the pixels
; need changing, falls through.
;
; P_TERECAL_CONT_4 asks TEDoText for the caret, with D7 = -2.
; The rectangle is then one pixel wide at the pen. teCarHook is
; called when it is not 0. Otherwise the rectangle is inverted.
;
; In:    A3.L  the record
; Out:   teCarAct, teCarOn and the caret pixels
; Uses:  D0, D1, A0, A1
;---------------------------------------------------------------------------------------------------
P_TERECAL_NO_3:
        TST.B     teActive(A3)
        BEQ.S     P_TERECAL_DONE_4          ; inactive: no caret
        MOVE.W    teSelStart(A3),D0
        CMP.W     teSelEnd(A3),D0
        BNE.S     P_TERECAL_DONE_4          ; a range is highlighted, not a caret
        LEA       teCarAct(A3),A0
        ST.B      (A0)                      ; TEIdle may blink it
        TST.B     -(A0)
        BNE.S     P_TERECAL_DONE_4          ; already on the screen
        ST.B      (A0)                      ; mark it drawn, then invert it
P_TERECAL_OK_3:
        BRA.S     P_TERECAL_CONT_4
P_TERECAL_CONT_3:
        TST.B     teActive(A3)
        BEQ.S     P_TERECAL_DONE_4          ; inactive
        LEA       teCarAct(A3),A0
        SF.B      (A0)                      ; TEIdle stops blinking it
        TST.B     -(A0)
        BEQ.S     P_TERECAL_DONE_4          ; it is not on the screen
        SF.B      (A0)                      ; mark it gone, then invert it away
P_TERECAL_CONT_4:
        MOVEM.L   D0-D7,-(SP)
        MOVE.W    teSelStart(A3),D3
        MOVE.W    D3,D4
        MOVEQ     #-2,D7                    ; the caret
        BSR.W     XTRIMMEASURE_OK_CONT_2
        MOVE.W    pnLoc+h(A0),D0            ; the pen is at the caret
        MOVE.W    D0,teSelRect+right(A3)
        SUBQ.W    #1,D0                     ; the rectangle is one pixel wide
        MOVE.W    D0,teSelRect+left(A3)
        MOVE.L    teCarHook(A3),D0
        BSR.W     XTRIMMEASURE_CONT_7
        MOVEM.L   (SP)+,D0-D7
        RTS
;---------------------------------------------------------------------------------------------------
; TEActivate                                                                                $00FB1E
;
; PROCEDURE TEActivate (hTE: TEHandle). Marks the record active
; and highlights the selection. An empty selection may blink.
;
; In:    4(SP).L  the record
; Out:   teActive, the highlight, and teCarAct if the selection
;        is empty. 4 bytes are removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, TextEdit, TEActivate
; Apple: Toolbox/TextEdit/TextEdit.a
;---------------------------------------------------------------------------------------------------
TEActivate:
        BSR.W     XTRIMMEASURE_CONT_12
        TST.B     teActive(A3)
        BNE.S     TEACTIVATE_OK             ; already active
        MOVE.W    teSelStart(A3),D0
        CMP.W     teSelEnd(A3),D0
        BNE.S     TEACTIVATE_NO             ; a range: the highlight is enough
        ST.B      teCarAct(A3)              ; an empty selection gets a caret
TEACTIVATE_NO:
        ST.B      teActive(A3)              ; active
        BSR.W     TEUPDATE_CONT_2
TEACTIVATE_OK:
        BRA.S     TEIDLE_EXIT
;---------------------------------------------------------------------------------------------------
; TEDeactivate                                                                              $00FB40
;
; PROCEDURE TEDeactivate (hTE: TEHandle). Takes the caret away,
; removes the highlight and clears teActive.
;
; In:    4(SP).L  the record
; Out:   teActive clear, and the screen. 4 bytes are removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, TextEdit, TEDeactivate
; Apple: Toolbox/TextEdit/TextEdit.a
;---------------------------------------------------------------------------------------------------
TEDeactivate:
        BSR.W     XTRIMMEASURE_CONT_12
        TST.B     teActive(A3)
        BEQ.S     TEIDLE_EXIT               ; already inactive
        BSR.S     P_TERECAL_CONT_3
        BSR.W     TEUPDATE_CONT_2
        SF.B      teActive(A3)              ; inactive
        BRA.S     TEIDLE_EXIT
;---------------------------------------------------------------------------------------------------
; TEIdle                                                                                    $00FB56
;
; PROCEDURE TEIdle (hTE: TEHandle). If the caret is allowed to
; blink and TickCount has reached teCarTime, adds CaretTime and
; inverts the caret.
;
; In:    4(SP).L  the record
; Out:   teCarTime, teCarOn and the caret. 4 bytes are removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, TextEdit, TEIdle
; Apple: Toolbox/TextEdit/TextEdit.a
;---------------------------------------------------------------------------------------------------
TEIdle:
        BSR.W     XTRIMMEASURE_CONT_12
        TST.B     teCarAct(A3)
        BEQ.S     TEIDLE_EXIT               ; the caret is not blinking
        SUBQ.W    #4,SP
        _TickCount
        MOVEA.L   (SP)+,A0
        CMPA.L    teCarTime(A3),A0
        BCS.S     TEIDLE_EXIT               ; not time yet
        ADDA.L    CaretTime,A0              ; the next blink
        MOVE.L    A0,teCarTime(A3)
        BSR.W     P_TERECAL_CONT_4
        NOT.B     teCarOn(A3)               ; the other state
TEIDLE_EXIT:
        BRA.W     TECALTEXT_EXIT
;---------------------------------------------------------------------------------------------------
; TEPaste                                                                                   $00FB80
;
; PROCEDURE TEPaste (hTE: TEHandle). Replaces the selection with
; the TextEdit scrap. The scrap is locked while its pointer is
; used. After the insert, both ends of the selection are the
; caret after the new bytes.
;
; In:    4(SP).L  the record
; Out:   the text, teLines and the caret. 4 bytes are removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, TextEdit, TEPaste
; Apple: Toolbox/TextEdit/TextEdit.a
;---------------------------------------------------------------------------------------------------
TEPaste:
        BSR.W     XTRIMMEASURE_CONT_12
        MOVEA.L   TEScrpHandle,A1
        BSET.B    #7,(A1)                   ; lock the scrap while its pointer is in D6
        MOVE.L    (A1),D6
        MOVEQ     #0,D5
        MOVE.W    TEScrpLength,D5           ; the scrap length
        BSR.S     P_TERECAL_CONT_4_CONT
        MOVEA.L   TEScrpHandle,A1
        BCLR.B    #7,(A1)
        BRA.S     TEIDLE_EXIT
;---------------------------------------------------------------------------------------------------
; P_TERECAL_CONT_4_CONT                                                                     $00FBA0
;
; Replaces the selection with D5 bytes at D6. The old bytes are
; deleted first, so D7 enters the redraw as the deleted count
; minus the inserted count. The caret is left after the new text.
;
; P_TERECAL_CONT_4_CONT_2 does only the insert. ptr1 and len1 are
; 0, so _Munger inserts. Its result is not tested.
;
; In:    D5.L  the length. D6.L  the bytes. A3.L  the record
; Out:   the text, teLength and D7
; Uses:  D0, D1, D7, A0, A1
;---------------------------------------------------------------------------------------------------
P_TERECAL_CONT_4_CONT:
        BSR.W     P_TERECAL_CONT_3
        BSR.W     TEUPDATE_CONT_2
        BSR.W     TEDELETE_CONT
        BSR.S     P_TERECAL_CONT_4_CONT_2
        BSR.W     TEDELETE_CONT_CONT_2
        LEA       teSelStart(A3),A0
        ADD.W     D5,(A0)                   ; the caret moves past the inserted bytes
        MOVE.W    (A0)+,(A0)                ; selEnd follows, so the selection is a caret
        BSR.W     P_TERECAL_NO_3
        RTS
P_TERECAL_CONT_4_CONT_2:
        SUBQ.L    #4,SP
        MOVEA.L   teTextH(A3),A0
        MOVE.L    A0,-(SP)
        _HUnlock                            ; Munger may resize the text
        MOVE.W    teSelStart(A3),-(SP)
        CLR.W     -(SP)
        CLR.L     -(SP)                     ; ptr1 = 0: do not search
        CLR.L     -(SP)                     ; len1 = 0: insert, and delete nothing
        MOVE.L    D6,-(SP)                  ; the new bytes
        MOVE.L    D5,-(SP)
        _Munger                             ; the result is dropped
        ADDQ.L    #4,SP
        MOVEA.L   teTextH(A3),A0
        _HLock
        ADD.W     D5,teLength(A3)
        SUB.W     D5,D7                     ; D7 becomes the deleted count minus the inserted count
        RTS
;---------------------------------------------------------------------------------------------------
; TEInsert                                                                                  $00FBEA
;
; PROCEDURE TEInsert (text: Ptr; length: LONGINT; hTE: TEHandle).
; Inserts at selStart and does not delete the selection. Both
; ends then move by the length, so the selection stays on the
; same characters.
;
; In:    4(SP).L  the record
;        8(SP).L  the length
;        12(SP).L  the text
; Out:   the text, teLines and the selection. 12 bytes removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, TextEdit, TEInsert
; Apple: Toolbox/TextEdit/TextEdit.a
;---------------------------------------------------------------------------------------------------
TEInsert:
        BSR.W     XTRIMMEASURE_CONT_12
        BSR.W     P_TERECAL_CONT_3
        BSR.W     TEUPDATE_CONT_2
        MOVEQ     #0,D7                     ; nothing is deleted first
        MOVEM.L   (A2)+,D5-D6               ; D5 = the length, D6 = the text
        BSR.S     P_TERECAL_CONT_4_CONT_2
        BSR.W     TEDELETE_CONT_CONT_2
        ADD.W     D5,teSelStart(A3)
        ADD.W     D5,teSelEnd(A3)           ; both ends move, so the same characters stay selected
        BSR.W     P_TERECAL_NO_3
        BSR.W     TEUPDATE_CONT_2
TEINSERT_EXIT:
        MOVEQ     #12,D0                    ; the text, the length and the handle
        BRA.W     TECALTEXT_EXIT_2
;---------------------------------------------------------------------------------------------------
; TEKey                                                                                     $00FC18
;
; PROCEDURE TEKey (key: CHAR; hTE: TEHandle). A backspace deletes
; the selection, or the one byte before the caret. Any other key
; replaces the selection with that byte. teLftCaret is set first.
;
; In:    4(SP).L  the record
;        8(SP).W  the key, in the low byte
; Out:   the text, teLines and the caret. 6 bytes are removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, TextEdit, TEKey
; Apple: Toolbox/TextEdit/TextEdit.a
;---------------------------------------------------------------------------------------------------
TEKey:
        BSR.W     XTRIMMEASURE_CONT_12
        ST.B      teLftCaret(A3)            ; a caret on a line boundary is drawn on the next line
        _ObscureCursor
        MOVE.W    (A2),D1
        CMPI.B    #8,D1                     ; backspace
        BEQ.S     TEKEY_OK
        MOVE.L    A2,D6
        ADDQ.W    #1,D6                     ; the low byte of the key word
        MOVEQ     #1,D5                     ; one byte
        BSR.W     P_TERECAL_CONT_4_CONT
        BRA.S     TEKEY_DONE
TEKEY_OK:
        MOVE.W    teSelStart(A3),D0
        CMP.W     teSelEnd(A3),D0
        BNE.S     TEKEY_CONT                ; a selection: delete it
        TST.W     D0
        BEQ.S     TEKEY_DONE                ; already at the start
        BSR.W     P_TERECAL_CONT_3
        SUBQ.W    #1,teSelStart(A3)         ; the caret moves onto the previous byte
TEKEY_CONT:
        MOVE.L    A4,-(SP)
        _TEDelete
TEKEY_DONE:
        MOVEQ     #6,D0                     ; the key or the justification, and the handle
        BRA.W     TECALTEXT_EXIT_2
;---------------------------------------------------------------------------------------------------
; TEScroll                                                                                  $00FC56
;
; PROCEDURE TEScroll (dh, dv: INTEGER; hTE: TEHandle). Moves
; teDestRect and the pixels in teViewRect by dh and dv. The band
; the scroll uncovers is clipped to and drawn. The caret is
; taken down before the move and put back after it.
;
; In:    4(SP).L  the record
;        8(SP).L  dv and dh, as one long
; Out:   teDestRect and the screen. 8 bytes are removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, TextEdit, TEScroll
; Apple: Toolbox/TextEdit/TextEdit.a
;---------------------------------------------------------------------------------------------------
TEScroll:
        BSR.W     XTRIMMEASURE_CONT_12
        BSR.W     P_TERECAL_CONT_3
        MOVE.L    (A2)+,D2                  ; dh and dv
        PEA       (A3)                      ; teDestRect. The field is at offset 0
        MOVE.L    D2,-(SP)
        _OffsetRect
        SUBQ.W    #4,SP
        _NewRgn
        MOVEA.L   (SP)+,A2                  ; the region _ScrollRect fills
        PEA       teViewRect(A3)
        MOVE.L    D2,-(SP)
        MOVE.L    A2,-(SP)
        _ScrollRect
        BSR.W     P_TERECAL_NO_3
        MOVE.L    A2,-(SP)
        _SetClip                            ; draw only where scrolling uncovered the view
        MOVEA.L   (A2),A0
        MOVE.W    rgnBBox(A0),D0            ; top of that region
        MOVE.W    rgnBBox+bottom(A0),D1     ; bottom of that region
        BSR.S     XTRIMMEASURE_CONT_6_CONT
        MOVE.L    A2,-(SP)
        _DisposRgn
TESCROLL_EXIT:
        MOVEQ     #8,D0                     ; dh, dv and the handle
        BRA.W     TECALTEXT_EXIT_2
;---------------------------------------------------------------------------------------------------
; TESetJust                                                                                 $00FC94
;
; PROCEDURE TESetJust (just: INTEGER; hTE: TEHandle). Stores the
; word in teJust. The screen is left as it is.
;
; In:    4(SP).L  the record
;        8(SP).W  0 left, positive center, negative right
; Out:   teJust. 6 bytes are removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, TextEdit, TESetJust
; Apple: Toolbox/TextEdit/TextEdit.a
;---------------------------------------------------------------------------------------------------
TESetJust:
        BSR.W     XTRIMMEASURE_CONT_12
        MOVE.W    (A2),teJust(A3)
        BRA.S     TEKEY_DONE
;---------------------------------------------------------------------------------------------------
; XTRIMMEASURE_CONT_6                                                                       $00FC9E
;
; The line index of a vertical position. The top of teDestRect
; is subtracted from D0, and the distance is divided by
; teLineHite. The flags compare the index with teNLines.
;
; XTRIMMEASURE_CONT_6_CONT turns the top in D0 and the bottom in
; D1 into a character range and draws it. D4 stays -1 when the
; bottom is past the last line, and that value reaches the end
; of the text. The highlight and a showing caret are drawn after
; the text.
;
; In:    D0.W  a vertical position. A3.L  the record
;        D1.W  the bottom, for the range
; Out:   D0.W  the line index, and the flags against teNLines
; Uses:  D0, and D3, D4, D7, A0, A1 for the range
;---------------------------------------------------------------------------------------------------
XTRIMMEASURE_CONT_6:
        SUB.W     (A3),D0                   ; D0 becomes the distance below teDestRect.top
        EXT.L     D0
        DIVS.W    teLineHite(A3),D0         ; the line index
        CMP.W     teNLines(A3),D0           ; compared with teNLines. The flags return to the caller
XTRIMMEASURE_CONT_6_RTS:
        RTS
XTRIMMEASURE_CONT_6_CONT:
        MOVEQ     #0,D3
        BSR.S     XTRIMMEASURE_CONT_6
        BGE.S     XTRIMMEASURE_CONT_6_CONT_2  ; the top is past the last line
        ADD.W     D0,D0
        BLT.S     XTRIM_CBMLOAD_NEG1        ; above the first line: D3 stays 0
        MOVE.W    teLines(A3,D0.W),D3
XTRIM_CBMLOAD_NEG1:
        MOVEQ     #-1,D4                    ; through the end of the text, unless a line start replaces it
        ADD.W     teLineHite(A3),D1
        SUBQ.W    #1,D1                     ; include the line that holds the pixel above the bottom
        MOVE.W    D1,D0
        BSR.S     XTRIMMEASURE_CONT_6
        BGE.S     XTRIM_CBMLOAD_LAST_D7NEG1 ; the bottom is past the last line
        ADD.W     D0,D0
        MOVE.W    teLines(A3,D0.W),D4
XTRIM_CBMLOAD_LAST_D7NEG1:
        MOVEQ     #-1,D7                    ; draw
        BSR.W     XTRIMMEASURE_OK_CONT_2
XTRIMMEASURE_CONT_6_CONT_2:
        BSR.W     TEUPDATE_CONT_2
        TST.B     teCarOn(A3)
        BEQ.S     XTRIMMEASURE_CONT_6_RTS   ; no caret to put back
        BRA.W     P_TERECAL_OK_3
