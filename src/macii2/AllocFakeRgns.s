; AllocFakeRgns.s
; The box of a system error: DSErrorHandler with its routines, and MicroBug
; $002186-$002806
;
; The start of SysErrInit.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; AllocFakeRgns                                                                             $002186
;
; Gives a port on the stack a visRgn and a clipRgn without the Memory Manager. The 2 handles point
; to 2 long words after the port. Those point to the same region in low memory, at `Scratch20`. The
; routine continues in `OpenClip`, which writes the data of the region.
;
; In:    A6    the port, with 8 free bytes after it
; Out:   none
; Uses:  D0, A0, A1
; Apple: OS/StartMgr/StartAlert.a:121-131
;---------------------------------------------------------------------------------------------------
AllocFakeRgns:
        LEA       visRgn(A6),A1
        LEA       portRec(A6),A0                ; A0 = the first simulated master pointer
        MOVE.L    A0,(A1)+                      ; visRgn
        ADDQ.W    #4,A0
        MOVE.L    A0,(A1)+                      ; clipRgn
        LEA       Scratch20,A1
        MOVE.L    A1,(A0)                       ; the same data for the 2 handles
        SUBQ.W    #4,A0
        MOVE.L    A1,(A0)

;---------------------------------------------------------------------------------------------------
; OpenClip                                                                                  $00219E
;
; Writes the largest possible region to `Scratch20`. Thus QuickDraw can draw on the full screen.
;
; In:    none
; Out:   none
; Uses:  D0, A0, A1
; Name:  Apple, StartAlert.a:132
;---------------------------------------------------------------------------------------------------
OpenClip:
        LEA       Scratch20,A1
        LEA       OpenClip.wideOpen(PC),A0
        MOVEQ     #$A,D0
        _BlockMove
        RTS
OpenClip.wideOpen:
        DC.W      $000A,$8001,$8001,$7FFF,$7FFF ; size 10, then the rectangle

;---------------------------------------------------------------------------------------------------
; ClipBox                                                                                   $0021B6
;
; Sets the clip region to the rectangle of the alert, in the coordinates of the port.
;
; In:    A5    as for QuickDraw
;        DSAlertRect  rectangle of the alert, with a flag in bit 7 of its first byte
; Out:   none
; Uses:  D0, D1, A0, A1
; Name:  Apple, StartAlert.a:149
; Apple: OS/StartMgr/StartAlert.a:144-159
;---------------------------------------------------------------------------------------------------
ClipBox:
        LEA       DSAlertRect,A0
        LEA       Scratch20+2,A1                ; after the size word of the region
        MOVEQ     #8,D0
        _BlockMove
        MOVE.L    A1,-(SP)                      ; for OffsetRect
        BCLR      #7,(A1)                       ; remove the flag
        MOVEA.L   (A5),A0                       ; A0 = the address of thePort
        MOVEA.L   (A0),A0
        MOVE.L    portBounds(A0),-(SP)          ; its corner: screen to port coordinates
        _OffsetRect
        RTS

;---------------------------------------------------------------------------------------------------
; DSErrorHandler                                                                            $0021D4
;
; Selects between the box with the bomb and the Sad Mac. Without a table of alerts no message
; is possible.
;
; In:    DSErrCode.W   error number
;        DSAlertTab.L  the table, or 0
; Out:   D0    0: the program can continue. Without the table, the routine does not return
; Uses:  D0-D7, A0-A6, SR
;---------------------------------------------------------------------------------------------------
DSErrorHandler:
        MOVE.W    #$2500,SR                     ; only the power switch and the programmer's button can interrupt
        MOVE.L    DSAlertTab,D7                 ; the table
        BNE.S     ShowErrorAlert                ; there is a table: show the box
        ; No table, thus no message is possible: the start-up code read no table. Show the Sad Mac.
        MOVEQ     #0,D6
        MOVE.W    DSErrCode,D6                  ; the other number on the screen = error number
        MOVEQ     #0,D7
        MOVE.W    #$F,D7                        ; the first number on the screen = $F
        JMP       CritErr.L

;---------------------------------------------------------------------------------------------------
; ShowErrorAlert                                                                            $0021F0
;
; Shows the system error alert: an icon, a message and buttons. It uses only a small part of the
; system. QuickDraw gets its variables and its port from the stack, not from the Memory Manager.
;
; The alert comes from a table, the 'DSAT' data at `DSAlertTab`. An alert has 5 words, each the ID
; of an entry: 2 texts, an icon, a procedure, a list of buttons. An ID of 0 is "none".
;
; In:    DSErrCode.W  error number. A negative number draws no new box. 19 starts `MicroBug`
;        DSAlertTab.L  the table
; Out:   D0    0: the program can continue. Some buttons do not return
; Uses:  D0-D7, A0-A6, SR
; Name:  ours (Apple: ShowErrorAlert)
; Apple: OS/StartMgr/StartAlert.a:178-318
;---------------------------------------------------------------------------------------------------
ShowErrorAlert:
        MOVE.W    #$2000,SR                     ; interrupts on, for the mouse and the keys
        MOVE.W    CurMap,-(SP)
        MOVE.W    SysMap,CurMap                 ; the system font must come from the System file
        ; Get space for the QuickDraw variables and a port. (A5) is the pointer to the variables, as
        ; in an application.
        LEA       -4(SP),A5
        SUBA.W    #alertFrame,SP
        MOVEA.L   SP,A6                         ; A6 = the port
        PEA       -4(A5)
        MOVE.B    QDExist,D3                    ; InitGraf must not change QDExist
        _InitGraf
        MOVE.B    D3,QDExist
        BSR.W     AllocFakeRgns
        MOVE.L    A6,-(SP)
        _InitPort
        MOVE.W    DSErrCode,-(SP)               ; the error number stays on the stack
        MOVE.L    DSAlertTab,D7                 ; D7 = the table, for FindObject
        BNE.S     ShowErrorAlert.table
        ; No table. DSErrorHandler tests this first, thus the code does not come here.
        MOVEQ     #0,D6
        MOVE.W    (SP)+,D6                      ; second number on the screen = error number
        MOVEQ     #0,D7
        MOVE.W    #$F,D7                        ; first number on the screen = $F
        JMP       CritErr.L
ShowErrorAlert.table:
        MOVE.W    (SP),D0
        BMI.S     ShowErrorAlert.SkipDBox       ; negative: the box is there
        CMPI.W    #$13,D0
        BEQ.W     MicroBug                      ; the programmer's button, and no debugger
        BSR.W     DrawBox
ShowErrorAlert.SkipDBox:
        BTST      #7,DSAlertRect                ; the box is on the screen
        BEQ.S     ShowErrorAlert.IsSysAlert
        MOVE.L    DSCtrAdj,-(SP)                ; the box has its usual place in the middle of the screen: move the port there
        _MovePortTo
ShowErrorAlert.IsSysAlert:
        BSR.W     ClipBox
        MOVE.W    (SP)+,D0
        BSR.W     FindObject
        ; If the table has no alert for this error, use the first alert of the table. That is the
        ; general system error alert in 'DSAT' 2. In 'DSAT' 0 it is the start message.
        BNE.S     ShowErrorAlert.GotAlert
        MOVEA.L   D7,A0
        ADDQ.L    #6,A0                         ; after the entry count, the ID and the size
ShowErrorAlert.GotAlert:
        MOVEA.L   A0,A3                         ; A3 goes through the 5 IDs
        BSR.W     DrawText_AllocFakeRgns        ; message text
        BSR.W     DrawText_AllocFakeRgns        ; next text
        MOVE.W    (A3)+,D0
        BEQ.S     ShowErrorAlert.NoIcon         ; no icon
        BSR.S     FindObject
        BEQ.S     ShowErrorAlert.NoIcon
        ; For numbers below 0 or above 29, for example disk alert 30, try a color icon first.
        ; Its resource 'cicn' has the ID of the entry in the table.
        CMPI.W    #$1E,DSErrCode
        BCS.S     ShowErrorAlert.FatalError     ; 0 to 29: do not use the Resource Manager
        MOVEA.L   A0,A2                         ; A2 = the entry: the rectangle is first
        CLR.L     -(SP)                         ; space for the handle
        MOVE.W    -4(A2),-(SP)                  ; the ID of the entry. It is 4 bytes before the data
        _GetCIcon
        TST.L     (SP)
        BEQ.S     ShowErrorAlert.NoColor        ; no such resource
        MOVE.L    A2,-(SP)                      ; arguments: the rectangle and the handle
        MOVE.L    4(SP),-(SP)
        _PlotCIcon
        _DisposCIcon                            ; the first copy of the handle is the argument
        BRA.S     ShowErrorAlert.NoIcon
ShowErrorAlert.NoColor:
        ADDQ.W    #4,SP                         ; removes the handle, which is 0
        MOVEA.L   A2,A0
        ; The entry of an icon is a rectangle, then the dots. PlotIcon must have a handle, thus the
        ; address of the pointer on the stack is the handle.
ShowErrorAlert.FatalError:
        PEA       icnDots(A0)                   ; pointer to the dots
        MOVE.L    A0,-(SP)                      ; rectangle
        PEA       4(SP)                         ; simulated handle to the dots
        _PlotIcon
        ADDQ.W    #4,SP                         ; remove the pointer
ShowErrorAlert.NoIcon:
        MOVE.W    (A3)+,D0                      ; the procedure of the alert, 0 = none
        BEQ.S     ShowErrorAlert.NoProc         ; no procedure
        BSR.S     FindObject
        BEQ.S     ShowErrorAlert.NoProc
        JSR       (A0)
ShowErrorAlert.NoProc:
        MOVE.W    (A3)+,D0                      ; the buttons of the alert, 0 = none
        BEQ.S     RTS2SysErr                    ; no buttons: return
        TST.L     RestProc
        BEQ.S     ShowErrorAlert.NoRestart      ; no procedure to continue the program
        ADDQ.W    #1,D0                         ; the next entry has one more button: Resume
ShowErrorAlert.NoRestart:
        BSR.W     DoButtons
        BNE.S     RunButtonProc                 ; the button has a procedure
RTS2SysErr:
        BSR.W     OpenClip
        ADDA.W    #alertFrame,SP
        MOVE.W    (SP)+,CurMap
        MOVEQ     #0,D0
        RTS
RunButtonProc:
        ; A button with a procedure. The RTS jumps to the procedure, not to the caller. The data of
        ; ShowErrorAlert stays on the stack. The procedure does not go back to SysErr2, thus bit 7
        ; of MacJmp stays set. The Resume procedure is in 'DSAT' 2 of the System file. It loads A5,
        ; SP and A0 from CurrentA5, CurStackBase and ResumeProc, and jumps to A0.
        MOVE.L    A0,-(SP)
        BSR.W     OpenClip
        RTS

;---------------------------------------------------------------------------------------------------
; FindObject                                                                                $0022E0
;
; Finds an entry in the alert table. An entry is an ID word, a size word and the data. The first
; word of the table is the number of entries.
;
; In:    D0.W  ID
;        D7.L  the table
; Out:   D0    -1 if found, 0 if not. The Z flag is the same
;        A0    data of the entry, or 0
; Uses:  D0, D1, A0
; Name:  Apple, StartAlert.a:328
;---------------------------------------------------------------------------------------------------
FindObject:
        MOVEA.L   D7,A0
        MOVE.W    (A0)+,D1
        BRA.S     FindObject.GoFindIt
FindObject.NextObject:
        CMP.W     (A0)+,D0
        BEQ.S     FindObject.FoundObj
        ADDA.W    (A0)+,A0                      ; to the next entry
FindObject.GoFindIt:
        DBF       D1,FindObject.NextObject
        MOVEQ     #0,D0
        SUBA.L    A0,A0
        RTS
FindObject.FoundObj:
        MOVEQ     #-1,D0
        ADDQ.W    #2,A0                         ; after the size word
        RTS

;---------------------------------------------------------------------------------------------------
; DrawText_AllocFakeRgns                                                                    $0022FC
;
; Draws one text of the alert. The entry has the position of the first row and then the text. A `/`
; starts a new row, and a zero byte ends the text.
;
; In:    A3    pointer to the ID word of the text
; Out:   A3    after the ID word
; Uses:  D0-D3, A0-A3
; Name:  Apple, StartAlert.a:350 (DrawText)
;---------------------------------------------------------------------------------------------------
DrawText_AllocFakeRgns:
        MOVE.W    (A3)+,D0
        BEQ.S     DrawText_AllocFakeRgns.NoText ; no text
        BSR.S     FindObject
        BEQ.S     DrawText_AllocFakeRgns.NoText ; not in the table
        MOVE.L    (A0)+,D3                      ; D3 = position: vertical, horizontal
        MOVEA.L   A0,A2                         ; A2 = start of the row
DrawText_AllocFakeRgns.ScanForEOL:
        MOVE.B    (A0)+,D0
        BEQ.S     DrawText_AllocFakeRgns.DrawTxLine ; end of the text
        CMPI.B    #'/',D0
        BNE.S     DrawText_AllocFakeRgns.ScanForEOL
DrawText_AllocFakeRgns.DrawTxLine:
        MOVE.B    D0,-(SP)                      ; keep `/` or zero
        ; Push the arguments of DrawText first, then those of MoveTo.
        MOVE.L    A2,-(SP)
        CLR.W     -(SP)
        MOVE.L    A0,D0
        SUB.L     A2,D0
        SUBQ.W    #1,D0                         ; without the `/`
        MOVEA.L   A0,A2                         ; start of the next row
        MOVE.W    D0,-(SP)
        MOVE.L    D3,-(SP)
        _MoveTo
        _DrawText
        ADDI.L    #$E0000,D3                    ; 14 pixels down
        MOVEA.L   A2,A0
        MOVE.B    (SP)+,D0
        BNE.S     DrawText_AllocFakeRgns.ScanForEOL ; it was a `/`: next row
DrawText_AllocFakeRgns.NoText:
        RTS

;---------------------------------------------------------------------------------------------------
; DrawBox                                                                                   $002336
;
; Draws the empty box of the alert. If a program put a procedure into `DSDrawProc`, that procedure
; draws the box, but only one time.
;
; In:    DSDrawProc.L  procedure. 0 or negative = none
;        DSAlertRect   rectangle. If bit 7 of its first byte is 1, the routine uses the standard
;                      rectangle
; Out:   none
; Uses:  D0-D2, A0, A1, and what the procedure in DSDrawProc changes
; Name:  Apple, StartAlert.a:393
;---------------------------------------------------------------------------------------------------
DrawBox:
        MOVE.L    DSDrawProc,D0
        BLE.S     DrawBox.StdProc               ; none, or used before
        MOVE.L    D0,-(SP)                      ; the RTS jumps to the procedure
        BSET      #7,DSDrawProc                 ; now negative: do not use it again
        RTS
DrawBox.StdProc:
        LEA       DSAlertRect,A0
        BTST      #7,DSAlertRect
        BEQ.S     DrawSysAlert                  ; a caller gave the rectangle (the Disk Switch alert)

;---------------------------------------------------------------------------------------------------
; DrawSysErr                                                                                $002352
;
; Draws the box of a system error in the middle of the screen, and above the center. It calculates
; the rectangle from the size of the main screen, writes it to `DSAlertRect` and sets the flag
; "standard rectangle" in it. On a screen of 512 * 342 pixels the result is 64, 32, 190, 480.
;
; In:    A0    must be `DSAlertRect`
;        A5    as for QuickDraw
; Out:   DSCtrAdj  the distance of the box from its place on a screen of 512 * 342 pixels
; Uses:  D0, D2, A0
; Apple: OS/StartMgr/StartAlert.a:405
;---------------------------------------------------------------------------------------------------
DrawSysErr:
        MOVEM.L   D1/A1,-(SP)
        MOVEA.L   (A5),A1
        LEA       screenBits+bounds(A1),A1      ; the rectangle of the main screen
        MOVE.W    bottom(A1),D0                 ; the height
        MULU.W    #$64,D0                       ; top = height * 100 / 534: 64 for a height of 342
        DIVU.W    #$216,D0
        MOVE.W    D0,top(A0)
        ADDI.W    #$7E,D0                       ; the box is 126 pixels high
        MOVE.W    D0,bottom(A0)
        MOVE.W    right(A1),D0                  ; the width
        LSR.W     #1,D0                         ; the middle
        MOVE.W    D0,D1
        SUBI.W    #$E0,D0                       ; 224 pixels to the left and to the right of it
        MOVE.W    D0,left(A0)
        ADDI.W    #$E0,D1
        MOVE.W    D1,right(A0)
        MOVE.W    top(A0),D0                    ; the texts in the table have positions for a box at 64, 32
        SUBI.W    #$40,D0
        MOVE.W    D0,DSCtrAdj
        MOVE.W    left(A0),D0
        SUBI.W    #$20,D0
        MOVE.W    D0,DSCtrAdj+2
        BSR.S     DrawBox2
        BSET      #7,DSAlertRect                ; the flag "standard rectangle"
        MOVEM.L   (SP)+,D1/A1
        RTS
DrawSysAlert:
        ; The box of a caller. Move the port to its corner: the text positions are relative to the
        ; box.
        BSR.S     DrawBox2
        MOVE.L    DSAlertRect,-(SP)
        _MovePortTo
        RTS

;---------------------------------------------------------------------------------------------------
; DrawBox2                                                                                  $0023B8
;
; Draws a box as the Dialog Manager does: a thin line, 2 empty pixels, then a thick line.
;
; In:    A0    the rectangle. The routine changes it, then puts the same values back
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: OS/StartMgr/StartAlert.a:450-465
;---------------------------------------------------------------------------------------------------
DrawBox2:
        MOVE.L    A0,-(SP)                      ; 5 times the argument of the 5 calls below
        MOVE.L    A0,-(SP)
        MOVE.L    A0,-(SP)
        MOVE.L    A0,-(SP)
        MOVE.L    A0,-(SP)
        _EraseRect
        _FrameRect
        MOVE.L    #$20002,-(SP)                 ; pen of 2 * 2 pixels
        _PenSize
        MOVE.L    #$30003,-(SP)                 ; 3 pixels smaller on each side
        _InsetRect
        _FrameRect
        MOVE.L    #$FFFDFFFD,-(SP)              ; -3, -3: the first size again
        _InsetRect
        _PenNormal
NoButtons:
        RTS

;---------------------------------------------------------------------------------------------------
; DoButtons                                                                                 $0023E4
;
; Draws the buttons of the alert and waits until the user clicks one of them. Then it finds the
; procedure of that button.
;
; A list of buttons is a count and 12 bytes for each button: ID of the text, rectangle, ID of the
; procedure.
;
; In:    D0.W  ID of the list
;        D7.L  the alert table
;        A5    as for QuickDraw
; Out:   A0    procedure of the button, or 0
;        Z     1: no list or no procedure
; Uses:  D0-D3, A0-A3, SR
; Name:  Apple, StartAlert.a:475
; Apple: OS/StartMgr/StartAlert.a:468-560
;---------------------------------------------------------------------------------------------------
DoButtons:
        BSR.W     FindObject
        BEQ.S     NoButtons                     ; not in the table
        MOVEA.L   A0,A2                         ; A2 = the list
        MOVE.W    (A0)+,D3                      ; D3 = number of buttons
        MOVEA.L   A0,A3                         ; A3 = the first button
DoButtons.DrawBtnLp:
        MOVE.L    btnRect(A3),-(SP)
        ADDI.L    #$E0004,(SP)                  ; 14 pixels down, 4 to the right
        _MoveTo
        MOVE.W    (A3),D0                       ; ID of the text
        BSR.W     FindObject
        ; A trick: the size word is directly before the text. Its low byte is the length byte of a
        ; Pascal string.
        SUBQ.W    #1,A0
        MOVE.L    A0,-(SP)
        _DrawString
        PEA       btnRect(A3)
        MOVE.L    #$100010,-(SP)                ; the corners are 16 * 16 pixels
        _FrameRoundRect
        ADDA.W    #btnSize,A3
        SUBQ.W    #1,D3
        BNE.S     DoButtons.DrawBtnLp
        MOVEA.L   (A5),A0
        PEA       arrow(A0)                     ; the arrow in the QuickDraw variables
        _SetCursor
        _ShowCursor
        MOVE.W    #$2000,SR                     ; interrupts on: they move the cursor
        ST        CrsrCouple                    ; the cursor follows the mouse
        CLR.B     VBLQueue                      ; remove the flag "VBL tasks in operation". An error in a VBL task does not remove it
        ; Wait until the user pushes the mouse button, and find the button of the alert below the
        ; mouse.
DoButtons.Wait4Click:
        TST.B     MBState                       ; 0 = the mouse button is down
        BNE.S     DoButtons.Wait4Click
        MOVEA.L   A2,A3
        MOVE.W    (A3)+,D3
        ADDQ.W    #btnRect,A3                   ; A3 = rectangle of the first button
DoButtons.FindBtnHit:
        BSR.S     myPtInRect
        BNE.S     DoButtons.track               ; the mouse is in this button
        ADDA.W    #btnSize,A3
        SUBQ.W    #1,D3
        BNE.S     DoButtons.FindBtnHit
        BRA.S     DoButtons.Wait4Click          ; in none of them: wait again
        ; Show the button in black while the mouse is in it, until the user releases the mouse
        ; button. D3 = 1: it is black.
DoButtons.track:
        BSR.S     InvertBut
        MOVEQ     #1,D3
DoButtons.TrackLoop:
        BSR.S     myPtInRect
        CMP.B     D0,D3
        BEQ.S     DoButtons.NoChange            ; no change
        EORI.W    #1,D3                         ; the mouse went in or out
        BSR.S     InvertBut
DoButtons.NoChange:
        TST.B     MBState
        BEQ.S     DoButtons.TrackLoop           ; the mouse button is down: continue
        TST.B     D3
        BEQ.S     DoButtons.Wait4Click          ; not in the button: no click
        MOVE.W    btnProc(A3),D0                ; ID of the procedure
        BSR.W     FindObject
        RTS

;---------------------------------------------------------------------------------------------------
; myPtInRect                                                                                $002470
;
; Tests if the mouse is in a button.
;
; In:    A3    the rectangle, in the coordinates of the port
; Out:   D0.B  1 = the mouse is in it, 0 = not. The Z flag is the same
; Uses:  D0, D1, A0
; Name:  Apple, StartAlert.a:565
;---------------------------------------------------------------------------------------------------
myPtInRect:
        SUBQ.W    #2,SP                         ; space for the result
        MOVE.L    Mouse,-(SP)                   ; the position in the coordinates of the screen. It is also the first argument of _PtInRect
        PEA       (SP)
        _GlobalToLocal                          ; to the coordinates of the port
        MOVE.L    A3,-(SP)
        _PtInRect
        MOVE.B    (SP)+,D0
        RTS

;---------------------------------------------------------------------------------------------------
; InvertBut                                                                                 $002482
;
; Changes the colors of a button: black to white, white to black.
;
; In:    A3    the rectangle of the button
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Name:  Apple, StartAlert.a:576
;---------------------------------------------------------------------------------------------------
InvertBut:
        MOVE.L    A3,-(SP)
        MOVE.L    #$100010,-(SP)
        _InverRoundRect
        RTS
MicroBug:
        ; MicroBug, the small debugger in the ROM. ShowErrorAlert comes here when the user pushes
        ; the programmer's button and no debugger is in memory.
        ; It uses the alert box as its window. The first row is the command line. The other rows
        ; show the result.
        ; D7 = last command, D6 = free bytes, A4 = start of the command text, A6 = its end, SP =
        ; event record.
        ADDQ.L    #2,SP                         ; remove the error number
        LEA       DSAlertRect,A0
        BSR.W     DrawSysErr                    ; an empty box
        MOVE.L    DSCtrAdj,-(SP)                ; how far the box is from 64, 32
        ADDI.L    #$400020,(SP)                 ; the corner of the box
        ADDI.L    #$60006,(SP)                  ; 6 pixels inside it
        _MovePortTo
        BSR.W     ClipBox
        SUBA.W    #evtBlkSize,SP
        CLR.W     D7                            ; no last command
        CLR.L     mbDotAddr
        CLR.L     mBlocAddr
        ; Start a new command: erase the row and fill the 34 bytes with the word $0020. Thus each
        ; odd byte is a space, and a command of 1 letter, such as G, reads as 'G '.
InvertBut.CmdReset:
        MOVE.L    #$1101B0,-(SP)                ; 17 rows, 432 columns
        CLR.L     -(SP)
        BSR.W     MBDoErase
        LEA       mbSign,A6
        MOVEQ     #0,D6
InvertBut.space:
        MOVE.W    #$20,-(A6)
        ADDQ.W    #2,D6
        CMPI.W    #mbBufSize,D6
        BNE.S     InvertBut.space
        MOVEA.L   A6,A4                         ; A4 = A6 = start of the text
        MOVE.L    #$F000A,-(SP)                 ; row 15, column 10
        _MoveTo
        MOVEQ     #'>',D0
        MOVE.W    D0,-(SP)
        _DrawChar
InvertBut.CmdLoop:
        MOVEA.L   SP,A0                         ; event record
        MOVEQ     #8,D0                         ; mask: key-down events only
        _GetOSEvent
        BNE.S     InvertBut.CmdLoop             ; no key
        BCLR      #7,NMIFlag                    ; the programmer's button operates again
        MOVE.L    evtMessage(SP),D0             ; low byte = ASCII code
        BCLR      #7,D0                         ; only 7 bits
        CMPI.B    #'a',D0
        BLT.S     InvertBut.upper
        BCLR      #5,D0                         ; small letter to capital letter
InvertBut.upper:
        CMPI.B    #$D,D0                        ; Return: do the command
        BEQ.S     InvertBut.GotCommand
        CMPI.B    #8,D0                         ; Backspace
        BNE.S     InvertBut.RegChar
        CMPA.L    A6,A4
        BEQ.S     InvertBut.CmdLoop             ; no text
        ; Backspace. The letter stays in memory after the new end. Return always reads 2 letters.
        ; Thus it can read a letter that the user removed.
        ADDQ.W    #1,D6
        SUBQ.L    #1,A6
        SUBQ.L    #4,SP                         ; space for the pen position
        MOVE.L    SP,-(SP)
        _GetPen
        MOVE.L    (SP),-(SP)                    ; 2 copies of the pen position = an empty rectangle
        SUBQ.L    #2,SP
        MOVE.B    (A6),D0
        MOVE.W    D0,-(SP)
        _CharWidth
        MOVE.W    (SP)+,D3
        SUB.W     D3,2(SP)                      ; left side = pen - width of the letter
        CLR.W     (SP)                          ; top = 0
        MOVE.L    SP,-(SP)                      ; move it 2 down
        CLR.W     -(SP)
        MOVE.W    #2,-(SP)
        _OffsetRect
        BSR.W     MBDoErase
        MOVE.W    D3,-(SP)                      ; move the pen to the left
        NEG.W     (SP)
        CLR.W     -(SP)
        _Move
        BRA.S     InvertBut.CmdLoop
InvertBut.RegChar:
        TST.W     D6
        BEQ.S     InvertBut.CmdLoop             ; no free bytes
        SUBQ.W    #1,D6
        MOVE.B    D0,(A6)+
        MOVE.W    D0,-(SP)
        _DrawChar
        BRA.S     InvertBut.CmdLoop
        ; Return. Without text, the last command starts again. Thus DM shows the next part of the
        ; memory.
InvertBut.GotCommand:
        CMPA.L    A4,A6
        BNE.S     InvertBut.search
        MOVE.W    D7,(A6)+
InvertBut.search:
        MOVE.W    (A4)+,D7                      ; the first 2 letters are the command
        LEA       InvertBut.commands(PC),A0
InvertBut.next:
        MOVE.W    (A0)+,D0
        BMI.S     InvertBut.lineDone            ; end of the table: not a command
        MOVE.W    (A0)+,D2                      ; D2 = offset of the routine
        CMPI.B    #'@',D0                       ; `@` is for all digits 0-7
        BNE.S     InvertBut.compare
        MOVE.B    D7,D0                         ; the digit from the user
        CMPI.B    #'0',D0
        BMI.S     InvertBut.next
        CMPI.B    #'7',D0
        BGT.S     InvertBut.next
InvertBut.compare:
        CMP.W     D0,D7
        BNE.S     InvertBut.next
        LEA       InvertBut.commands(PC),A0
        JSR       0(A0,D2.W)
InvertBut.lineDone:
        BRA.W     InvertBut.CmdReset
InvertBut.commands:
        DC.W      'G ',GCmd-InvertBut.commands  ; G [address]: go
        DC.W      'DM',DMCmd-InvertBut.commands ; DM [address]: show memory
        DC.W      'SM',SMCmd-InvertBut.commands ; SM address values: change memory
        DC.W      'TD',TDCmd-InvertBut.commands ; TD: show the saved registers
        DC.W      'D@',DCmd-InvertBut.commands  ; D0-D7 [value]: show or change a data register
        DC.W      'A@',ACmd-InvertBut.commands  ; A0-A7 [value]: an address register
        DC.W      'PC',PCCmd-InvertBut.commands ; PC [value]
        DC.W      'SR',SRCmd-InvertBut.commands ; SR [value]
        DC.W      -1                            ; the end of the table

;---------------------------------------------------------------------------------------------------
; GCmd                                                                                      $0025B4
;
; Command G. Without an address, the program continues: the registers, PC and SR come from the save
; area, with the changes that the user made there. With an address, the routine jumps to it with the
; registers and the stack of MicroBug.
;
; In:    A4, A6  start and end of the text after the command
;        4(SP)   the event record of MicroBug, 16 bytes. The data of ShowErrorAlert is above it.
;                Without an address, the routine removes the two
; Out:   does not return to MicroBug. But if the code at the address ends with an RTS, MicroBug
;        continues at $00258E
; Uses:  D0-D6, A0, A1, A4, and what the program at the address changes
; Apple: OS/StartMgr/StartAlert.a:737-747
;---------------------------------------------------------------------------------------------------
GCmd:
        BSR.W     ReadToken
        BEQ.S     GCmd.GotResume                ; no address
        MOVE.L    D0,-(SP)
        BSR.W     OpenClip
        RTS                                     ; jump to the address
GCmd.GotResume:
        ADDA.W    #$14,SP                       ; remove the return address and the event record
        CLR.B     DSWndUpdate                   ; GetNextEvent then draws the windows behind the box again
        BRA.W     RTS2SysErr

;---------------------------------------------------------------------------------------------------
; MBDoErase                                                                                 $0025CE
;
; Erases a rectangle that the caller pushed on the stack, and removes it from the stack.
;
; In:    4(SP)   rectangle, 8 bytes
; Out:   the rectangle is off the stack
; Uses:  D0-D2, A0-A2, and what the grafProcs of the port change
; Name:  Apple, StartAlert.a:752
;---------------------------------------------------------------------------------------------------
MBDoErase:
        MOVEA.L   (SP)+,A2
        MOVE.L    SP,-(SP)                      ; SP points to the rectangle
        _EraseRect
        ADDQ.L    #8,SP
        JMP       (A2)

;---------------------------------------------------------------------------------------------------
; DMCmd                                                                                     $0025D8
;
; Command DM. Shows 96 bytes of memory in 6 rows, each an address and 8 words.
;
; In:    A4, A6  start and end of the text after the command. Without an address, the routine starts
;                at `mBlocAddr`
; Out:   mbDotAddr   first address
;        mBlocAddr   address after the last word
; Uses:  D0-D6, A0-A4, and what the grafProcs of the port change
; Apple: OS/StartMgr/StartAlert.a:758-791
;---------------------------------------------------------------------------------------------------
DMCmd:
        MOVE.L    #$7001B0,-(SP)                ; erase the command row and the result rows
        CLR.L     -(SP)
        BSR.S     MBDoErase
        BSR.W     ReadXToken                    ; D0 = the address
        BCLR      #0,D0                         ; only even addresses. A 68020 can also read a word at an odd address
        MOVEA.L   D0,A3
        MOVE.L    D0,mbDotAddr
        MOVEQ     #5,D6                         ; 6 rows
        MOVEQ     #$F,D5
DMCmd.row:
        ADDI.W    #$F,D5                        ; 15 pixels down
        MOVE.W    #$A,-(SP)
        MOVE.W    D5,-(SP)
        _MoveTo
        MOVE.L    A3,D0
        BSR.S     Print6Hx
        MOVEQ     #7,D4                         ; 8 words
        MOVEQ     #$23,D3
DMCmd.word:
        ADDI.W    #$2D,D3                       ; 45 pixels to the right
        MOVE.W    D3,-(SP)
        MOVE.W    D5,-(SP)
        _MoveTo
        MOVE.W    (A3)+,D0
        BSR.S     Print4Hx
        DBF       D4,DMCmd.word
        DBF       D6,DMCmd.row
        MOVE.L    A3,mBlocAddr
        RTS

;---------------------------------------------------------------------------------------------------
; Print6Hx                                                                                  $002624
;
; Draws D0 as 6 hexadecimal digits, for an address of 24 bits. Each of the 4 routines continues in
; the next: 6, 4, 2 and 1 digits.
;
; In:    D0.L  number
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Name:  Apple, StartAlert.a:793
;---------------------------------------------------------------------------------------------------
Print6Hx:
        SWAP      D0                            ; bits 16-23 first
        BSR.S     Print2Hx
        SWAP      D0

;---------------------------------------------------------------------------------------------------
; Print4Hx                                                                                  $00262A
;
; Draws the low word of D0 as 4 hexadecimal digits.
;
; In:    D0.W  number
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Name:  Apple, StartAlert.a:797
;---------------------------------------------------------------------------------------------------
Print4Hx:
        MOVE.W    D0,-(SP)
        ROXR.W    #8,D0                         ; high byte first
        BSR.S     Print2Hx
        MOVE.W    (SP)+,D0

;---------------------------------------------------------------------------------------------------
; Print2Hx                                                                                  $002632
;
; Draws the low byte of D0 as 2 hexadecimal digits.
;
; In:    D0.B  number
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: OS/StartMgr/StartAlert.a:802-805
;---------------------------------------------------------------------------------------------------
Print2Hx:
        MOVE.W    D0,-(SP)
        ROR.W     #4,D0                         ; high digit first
        BSR.S     PUTHEX
        MOVE.W    (SP)+,D0

;---------------------------------------------------------------------------------------------------
; PUTHEX                                                                                    $00263A
;
; Draws the low 4 bits of D0 as one hexadecimal digit.
;
; In:    D0    number, in bits 0-3
; Out:   D0.B  the digit in ASCII
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: OS/StartMgr/StartAlert.a:807-817
;---------------------------------------------------------------------------------------------------
PUTHEX:
        ANDI.B    #$F,D0
        ORI.B     #'0',D0
        CMPI.B    #'9',D0
        BLE.S     PUTHEX.draw
        ADDQ.W    #7,D0                         ; from `:` to `A`
PUTHEX.draw:
        MOVE.L    D0,-(SP)
        MOVE.W    D0,-(SP)
        _DrawChar
        MOVE.L    (SP)+,D0
        RTS

;---------------------------------------------------------------------------------------------------
; SMCmd                                                                                     $002654
;
; Command SM. Writes values to memory, one after the other, and then shows the memory. The number of
; digits of a value gives its size: 1-2 digits are 1 byte, 3-4 are 2 bytes, 5-6 are 3 bytes, more
; are 4 bytes.
;
; In:    A4, A6  start and end of the text after the command: an address, then values
; Out:   mbDotAddr  the address, even. mBlocAddr  the address 96 bytes after it
; Uses:  D0-D7, A0-A4, and what the grafProcs of the port change
; Apple: OS/StartMgr/StartAlert.a:819-838
;---------------------------------------------------------------------------------------------------
SMCmd:
        BSR.W     ReadXToken                    ; the address
        MOVEA.L   D0,A1
        LEA       mbDotAddr,A0
        MOVE.L    D0,(A0)+
        MOVE.L    D0,(A0)+                      ; mBlocAddr too: DMCmd starts there
        MOVE.W    #'DM',D7                      ; then Return shows the next memory
SMCmd.value:
        BSR.W     ReadToken
        BEQ.W     DMCmd                         ; no more values: show the memory
        MOVEA.L   A1,A2                         ; A2 = start of this value
        ; Write the bytes from the last to the first. Thus an odd address is correct too.
SMCmd.byte:
        MOVE.B    D0,-1(A2,D1.W)
        ASR.L     #8,D0
        ADDQ.L    #1,A1
        SUBQ.L    #1,D1
        BNE.S     SMCmd.byte
        BRA.S     SMCmd.value

;---------------------------------------------------------------------------------------------------
; TDCmd                                                                                     $00267E
;
; Command TD. Shows the save area as memory: D0-D7, A0-A7, PC, SR and the data after them.
;
; In:    A4, A6  start and end of the text after the command. With a value there, the routine
;                shows that address and not the save area
; Out:   as DMCmd
; Uses:  D0-D6, A0-A4, and what the grafProcs of the port change
; Name:  Apple, StartAlert.a:842
;---------------------------------------------------------------------------------------------------
TDCmd:
        MOVE.L    #SEVarBase,mBlocAddr
        BRA.W     DMCmd

;---------------------------------------------------------------------------------------------------
; DCmd                                                                                      $00268A
;
; The commands D0 to D7. Each shows the saved value of a data register, or writes a new value.
;
; In:    D0.B  digit of the register, in ASCII
;        A4, A6  start and end of the text after the command
; Out:   none
; Uses:  D0-D6, A0-A4, and what the grafProcs of the port change
; Name:  Apple, StartAlert.a:731
;---------------------------------------------------------------------------------------------------
DCmd:
        LEA       SEVarBase,A3                  ; D0 in the save area
        BRA.S     SetR

;---------------------------------------------------------------------------------------------------
; ACmd                                                                                      $002690
;
; The commands A0 to A7, for the address registers.
;
; In:    as DCmd
; Out:   none
; Uses:  D0-D6, A0-A4, and what the grafProcs of the port change
; Name:  Apple, StartAlert.a:732
;---------------------------------------------------------------------------------------------------
ACmd:
        LEA       seA0,A3
        BRA.S     SetR

;---------------------------------------------------------------------------------------------------
; PCCmd                                                                                     $002696
;
; Command PC. Shows the saved PC, or writes a new value.
;
; In:    A4, A6  start and end of the text after the command
; Out:   none
; Uses:  D0-D6, A0-A4, and what the grafProcs of the port change
; Name:  Apple, StartAlert.a:733
;---------------------------------------------------------------------------------------------------
PCCmd:
        LEA       sePC,A3
        BRA.S     SetR0

;---------------------------------------------------------------------------------------------------
; SRCmd                                                                                     $00269C
;
; Command SR. Shows the saved SR, or writes a new value.
;
; SetR is the part that the other register commands use. It shows or changes one long word in the
; save area. The entry `SetR0` is for a known address, and `SetR2` shows only a word.
;
; In:    A4, A6  start and end of the text after the command
;        SetR: D0.B = digit of the register, in ASCII, and A3 = address of register 0
; Out:   none
; Uses:  D0-D6, A0-A4, and what the grafProcs of the port change
; Name:  Apple, StartAlert.a:734
; Apple: OS/StartMgr/StartAlert.a:856-883
;---------------------------------------------------------------------------------------------------
SRCmd:
        LEA       seSR,A3
        BSR.S     ReadToken
        BEQ.S     SetR2                         ; no value: show it
        MOVE.W    D0,(A3)
        RTS
SetR:
        BSR.S     GetHex
        LSL.L     #2,D0                         ; 4 bytes for a register
        ADDA.L    D0,A3
SetR0:
        BSR.S     ReadToken
        BEQ.S     SRCmd.SetR1                   ; no value: show it. ReadToken gave D6 = 0
        MOVE.L    D0,(A3)
        RTS
SetR2:
        MOVEQ     #-1,D6                        ; D6 not 0 = only a word
SRCmd.SetR1:
        MOVE.L    #$7001B0,-(SP)
        CLR.L     -(SP)
        BSR.W     MBDoErase
        MOVE.L    #$300010,-(SP)                ; row 48, column 16
        _MoveTo
        MOVE.W    (A3)+,D0
        TST.W     D6
        BNE.S     SRCmd.lastWord                ; SR: one word
        BSR.W     Print4Hx
        MOVE.W    (A3)+,D0
SRCmd.lastWord:
        BSR.W     Print4Hx
        RTS

;---------------------------------------------------------------------------------------------------
; GetHex                                                                                    $0026DE
;
; Changes an ASCII digit to its value. The routine does not find incorrect digits.
;
; In:    D0.B  digit in ASCII
; Out:   D0.L  0-15
; Uses:  D0
; Name:  Apple, StartAlert.a:885
;---------------------------------------------------------------------------------------------------
GetHex:
        ANDI.L    #$FF,D0
        CMPI.B    #'9',D0
        BLE.S     GetHex.digit
        SUBQ.B    #7,D0                         ; `A`-`F` to the codes after `9`
GetHex.digit:
        ANDI.B    #$F,D0
        RTS

;---------------------------------------------------------------------------------------------------
; ReadXToken                                                                                $0026F2
;
; Reads a value from the command text. If there are no more values, it gives the address in
; `mBlocAddr`.
;
; In:    A4, A6  start and end of the text after the command
; Out:   D0.L  the value
; Uses:  D0-D6, A0, A4
; Name:  Apple, StartAlert.a:898
;---------------------------------------------------------------------------------------------------
ReadXToken:
        BSR.S     ReadToken
        BNE.S     ReadXToken.haveValue
        MOVE.L    mBlocAddr,D0
ReadXToken.haveValue:
        RTS

;---------------------------------------------------------------------------------------------------
; ReadToken                                                                                 $0026FC
;
; Reads one value from the command text. A value is a hexadecimal number, `.` (`mbDotAddr`),
; `PC`, or a saved register, `RD0` to `RA7`. A minus sign before a number changes its sign, and each
; `@` before a number gives the long word at that address. A value can also be a sum, for example
; `RA7+10` or `@RA0-4`.
;
; In:    A4    next letter
;        A6    end of the text
; Out:   D0.L  the value
;        D1    size in bytes, from the number of digits: 0-4
;        Z     1: no value
;        A4    after the value
; Uses:  D0-D6, A0, A4
; Apple: OS/StartMgr/StartAlert.a:903-1040
;---------------------------------------------------------------------------------------------------
ReadToken:
        MOVEQ     #0,D4
        MOVEQ     #0,D6
ReadToken.ReadMore:
        MOVEQ     #0,D5
        CLR.W     mbSign
        MOVEQ     #0,D3
        MOVEQ     #0,D0
        MOVEQ     #0,D1
ReadToken.blanks:
        CMPA.L    A6,A4                         ; end of the text
        BGE.W     ReadToken.ReadExit
ReadToken.leadSP:
        MOVE.B    (A4)+,D0                      ; read the prefix of the number
        CMPI.B    #$20,D0                       ; a space, or a code below it
        BLE.S     ReadToken.blanks
        CMPI.B    #'@',D0
        BNE.S     ReadToken.notAt
        ADDQ.W    #1,D3
        BRA.S     ReadToken.leadSP
ReadToken.notAt:
        CMPI.B    #'+',D0
        BEQ.S     ReadToken.leadSP
        CMPI.B    #'-',D0
        BNE.S     ReadToken.getBase
        NOT.B     mbSign
        BRA.S     ReadToken.leadSP
ReadToken.getBase:
        CMPI.B    #'$',D0
        BNE.W     ReadToken.getLabel
        MOVEQ     #0,D0
        MOVE.B    (A4)+,D0                      ; the digit after `$`
ReadToken.getNumber:
        BSR.S     GetHex
        ADDQ.W    #1,D5
        LSL.L     #4,D1                         ; number = number * 16 + digit
        ADD.L     D0,D1
        CMPA.L    A6,A4
        BGE.S     ReadToken.ReadExit
        MOVE.B    (A4)+,D0                      ; a code below `0` is the end of the number, for example a space or `+`
        CMPI.B    #'0',D0
        BGE.S     ReadToken.getNumber
ReadToken.ReadExit:
        TST.W     D3
        BEQ.S     ReadToken.sign
        MOVEQ     #8,D5                         ; a long word
ReadToken.indirect:
        BCLR      #0,D1                         ; only even addresses
        MOVEA.L   D1,A0
        MOVE.L    (A0),D1
        SUBQ.W    #1,D3
        BNE.S     ReadToken.indirect
ReadToken.sign:
        TST.B     mbSign
        BEQ.S     ReadToken.add
        NEG.L     D1
ReadToken.add:
        ADD.L     D1,D4
        ; Size of the number: (digits + 1) / 2 bytes, 4 at the most. The largest size of the sum is
        ; the size of the value.
        ADDQ.W    #1,D5
        LSR.W     #1,D5
        CMPI.W    #4,D5
        BLE.S     ReadToken.size
        MOVEQ     #4,D5
ReadToken.size:
        CMP.W     D6,D5
        BLE.S     ReadToken.next
        MOVE.W    D5,D6
ReadToken.next:
        CMPI.B    #'+',D0
        BEQ.S     ReadToken.again
        CMPI.B    #'-',D0
        BNE.S     ReadToken.return
ReadToken.again:
        MOVE.B    D0,-(A4)                      ; read the sign again as part of the next number
        BRA.W     ReadToken.ReadMore
ReadToken.return:
        MOVE.L    D4,D0
        MOVE.L    D6,D1                         ; also sets Z
        RTS
        ; Not `$`: a name or a number. D2 = number of letters to read: the letters of the
        ; name after the first one, and one more for the next letter.
ReadToken.getLabel:
        CMPI.B    #'.',D0
        BNE.S     ReadToken.notDot
        MOVE.L    mbDotAddr,D1
        MOVEQ     #1,D2
ReadToken.goLabel:
        MOVEQ     #8,D5                         ; 8 digits: a long word
ReadToken.cleanExit:
        MOVE.B    (A4)+,D0
        SUBQ.W    #1,D2
        BNE.S     ReadToken.cleanExit
        BRA.S     ReadToken.ReadExit
ReadToken.notDot:
        MOVE.W    D0,D2
        LSL.W     #8,D2
        MOVE.B    (A4),D2
        CMPI.W    #'PC',D2                      ; first 2 letters
        BNE.S     ReadToken.notPC
        MOVE.L    sePC,D1
        MOVEQ     #2,D2
        BRA.S     ReadToken.goLabel
ReadToken.notPC:
        CMPI.B    #'R',D0
        BNE.W     ReadToken.getNumber           ; no name: a number
        CMPI.B    #'A',D2
        BNE.S     ReadToken.notAs
        LEA       seA0,A0
ReadToken.doReg:
        MOVEQ     #0,D2                         ; the name of a register
        MOVE.B    1(A4),D2                      ; number of the register
        SUBI.W    #'0',D2
        BMI.W     ReadToken.getNumber           ; not 0-7: no register
        CMPI.W    #7,D2
        BGT.W     ReadToken.getNumber
        LSL.W     #2,D2
        MOVE.L    0(A0,D2.W),D1                 ; the register from the save area
        MOVEQ     #3,D2
        BRA.S     ReadToken.goLabel
ReadToken.notAs:
        CMPI.B    #'D',D2
        BNE.W     ReadToken.getNumber
        LEA       SEVarBase,A0
        BRA.S     ReadToken.doReg
