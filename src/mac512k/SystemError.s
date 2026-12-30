; SystemError.s
; System error handler and exception entry points
; $000904-$000B20
;
; _SysError saves the registers and draws the system-error alert from DSAlertTab. With no table,
; the error falls through to the Sad Mac in CritErr. _SysBeep plays the boot tone. A button
; procedure, or the RTS in SysErr2, returns from the alert.
;
; Doc:   Inside Macintosh Vol II, The System Error Handler
; Apple: the 1994 StartErr.a is the later handler and differs

;---------------------------------------------------------------------------------------------------
; INSTALL_DSERR_TRAMP                                                                       $000904
;
; Points the port's visRgn and clipRgn at two longs just past the port. Both longs point at
; SysErrTrampoline, a 10-byte rectangular region. The region size is $000A. The top and left are
; $8AD0, which is -30000. The bottom and right are the bytes 'u0u0', the word $7530, which is 30000.
;
; In:    A6  the GrafPort
; Out:   visRgn and clipRgn set. The two handles sit at A6+$6C and A6+$70
; Uses:  A0, A1
;---------------------------------------------------------------------------------------------------
INSTALL_DSERR_TRAMP:
        LEA       visRgn(A6),A1
        LEA       $6C(A6),A0                   ; first long after the port: visRgn's master pointer
        MOVE.L    A0,(A1)+                     ; visRgn, then clipRgn at the next long
        ADDQ.W    #4,A0
        MOVE.L    A0,(A1)+
        LEA       SysErrTrampoline(PC),A1
        MOVE.L    A1,(A0)                      ; clipRgn's master pointer
        SUBQ.W    #4,A0
        MOVE.L    A1,(A0)                      ; visRgn's master pointer
        RTS
SysErrTrampoline:
        DC.W      $000A,$8AD0,$8AD0            ; size 10, top -30000, left -30000
        DC.B      'u0u0'                       ; bottom 30000, right 30000

;---------------------------------------------------------------------------------------------------
; SysBeep                                                                                   $000928
;
; The trap _SysBeep. The duration word sits above the saved registers and the return address:
; D0-D7 and A1-A6 are 56 bytes, the return is next, and the word at $3C(SP) is the duration.
; A3 is cleared so BootBeep addresses the sound buffer at $7FD00. BootBeep returns through A6.
;
; In:    duration word on the stack, above the return address
; Out:   registers restored, duration word removed
; Uses:  the registers BootBeep uses, restored before the return
; Doc:   Inside Macintosh Vol II, The System Error Handler
;---------------------------------------------------------------------------------------------------
SysBeep:
        MOVEM.L   D0-D7/A1-A6,-(SP)
        MOVE.W    $3C(SP),D3                   ; duration
        SUBA.L    A3,A3
        LEA       SYSBEEP_EPILOG(PC),A6
        BRA.W     BootBeep
SYSBEEP_EPILOG:
        MOVEM.L   (SP)+,D0-D7/A1-A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #2,SP                        ; the duration word
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SysError                                                                                  $000944
;
; The trap _SysError, and the entry from ToDeepShit. The sixteen registers go to $7FC80. The long
; at $7FCC0, just after those registers, receives the return address on the stack.
;
; A nil DSAlertTab takes the Sad Mac path: D1 is the error, A4 is $000F, A3 is 0, and CritErr draws
; it. Otherwise a GrafPort is built in a $15A-byte stack block. _InitGraf is given a thePort slot
; under the saved frame. INSTALL_DSERR_TRAMP fills visRgn and clipRgn, and _InitPort opens the port.
; A negative error code skips the frame.
;
; The alert words, in order, are two text ids, an icon id, a procedure id and a button id.
; LOOKUP_ALERT_ID finds each one. A missing error id uses the bytes six into DSAlertTab. An id of
; 0 skips that part. When RestProc is set, the button id is one greater before it is looked up.
; SHOW_ALERT_BTNS returns Z set when the chosen button has no procedure: the port is dropped and
; the registers come back. Z clear jumps to the procedure LOOKUP left in A0.
;
; In:    D0.W  system error number
; Out:   on the RTS path, the caller's registers, including the error in D0
; Uses:  the draw path uses the QuickDraw traps and the registers saved around it
; Doc:   Inside Macintosh Vol II, The System Error Handler
;---------------------------------------------------------------------------------------------------
SysError:
        MOVEM.L   D0-D7/A0-A7,($0007FC80).L
SysErr2:
        MOVE.L    (SP),($0007FCC0).L           ; return address, the long after the sixteen registers
        MOVEM.L   D0-D7/A0-A6,-(SP)
        MOVE.W    D0,DSErrCode
        TST.L     DSAlertTab
        BEQ.S     DSERR_SKIP_PROC_CONT
        LEA       -4(SP),A5
        SUBA.W    #$015A,SP                    ; port, the two handles after it, and the alert scratch
        MOVEA.L   SP,A6
        MOVE.W    D0,-(SP)                     ; the error, tested after the port is open
        PEA       -4(A5)
        _InitGraf
        BSR.S     INSTALL_DSERR_TRAMP
        MOVE.L    A6,-(SP)
        _InitPort
        TST.W     (SP)
        BMI.S     SysErrAfterFrame             ; a negative code skips the frame
        BSR.W     DRAW_ALERT_FRAME
SysErrAfterFrame:
        MOVE.W    (SP)+,D0
        BSR.S     LOOKUP_ALERT_ID
        BNE.S     DSERR_DRAW_ALERT
        MOVEA.L   DSAlertTab,A0
        ADDQ.W    #6,A0                        ; the error id was missing: definition at DSAlertTab+6
DSERR_DRAW_ALERT:
        MOVEA.L   A0,A3
        BSR.S     DRAW_ALERT_TEXT
        BSR.S     DRAW_ALERT_TEXT
        MOVE.W    (A3)+,D0                     ; icon id
        BEQ.S     DSERR_SKIP_ICON
        BSR.S     LOOKUP_ALERT_ID
        BEQ.S     DSERR_SKIP_ICON
        PEA       8(A0)                        ; rect in the icon entry
        MOVE.L    A0,-(SP)                     ; icon bits
        PEA       4(SP)
        _PlotIcon
        ADDQ.W    #4,SP
DSERR_SKIP_ICON:
        MOVE.W    (A3)+,D0                     ; procedure id
        BEQ.S     DSERR_SKIP_PROC
        BSR.S     LOOKUP_ALERT_ID
        BEQ.S     DSERR_SKIP_PROC
        JSR       (A0)
DSERR_SKIP_PROC:
        MOVE.W    (A3)+,D0                     ; button id
        BEQ.S     DSERR_SKIP_PROC_NO
        TST.L     RestProc
        BEQ.S     DSERR_SKIP_PROC_OK
        ADDQ.W    #1,D0                        ; RestProc set: look up the next id
DSERR_SKIP_PROC_OK:
        BSR.W     SHOW_ALERT_BTNS
        BNE.S     DSERR_SKIP_PROC_NO_2         ; A0 is the button procedure
DSERR_SKIP_PROC_NO:
        ADDA.W    #$015A,SP
        MOVEM.L   (SP)+,D0-D7/A0-A6
        RTS
DSERR_SKIP_PROC_NO_2:
        JMP       (A0)
DSERR_SKIP_PROC_CONT:
        MOVE.W    D0,D1
        MOVEA.W   #$000F,A4                    ; phase code on the Sad Mac
        SUBA.L    A3,A3
        BRA.W     CritErr

;---------------------------------------------------------------------------------------------------
; LOOKUP_ALERT_ID                                                                           $0009DC
;
; DSAlertTab begins with a DBF count. Each entry is an id word, a skip word, and the bytes the
; caller uses. A match leaves A0 on the first of those bytes. A miss adds the skip word to A0.
;
; In:    D0.W  id
; Out:   found: D0 = -1, Z clear, A0 at the entry bytes
;        missing: D0 = 0, Z set, A0 = 0
; Uses:  D1
;---------------------------------------------------------------------------------------------------
LOOKUP_ALERT_ID:
        MOVEA.L   DSAlertTab,A0
        MOVE.W    (A0)+,D1
        BRA.S     LOOKUP_NEXT
LOOKUP_LOOP:
        CMP.W     (A0)+,D0
        BEQ.S     LOOKUP_FOUND
        ADDA.W    (A0)+,A0
LOOKUP_NEXT:
        DBF       D1,LOOKUP_LOOP
        MOVEQ     #0,D0
        SUBA.L    A0,A0
        RTS
LOOKUP_FOUND:
        MOVEQ     #-1,D0
        ADDQ.W    #2,A0                        ; past the skip word
        RTS

;---------------------------------------------------------------------------------------------------
; DRAW_ALERT_TEXT                                                                           $0009FA
;
; Looks up the next text id. The entry starts with a pen position, a long, then the characters.
; A '/' ($2F) or a zero ends a run. The run is drawn without that ending byte. $E0000 adds 14 to
; the vertical half of the position before the next run.
;
; In:    A3  next id word. D0  preserved only as the scan character
; Out:   A3 past the id. The text drawn
; Uses:  D0, D3, A0, A2
;---------------------------------------------------------------------------------------------------
DRAW_ALERT_TEXT:
        MOVE.W    (A3)+,D0
        BEQ.S     DRAWTEXT_DONE
        BSR.S     LOOKUP_ALERT_ID
        BEQ.S     DRAWTEXT_DONE
        MOVE.L    (A0)+,D3                     ; v and h packed in one long
        MOVEA.L   A0,A2
DRAWTEXT_SCAN:
        MOVE.B    (A0)+,D0
        BEQ.S     DRAWTEXT_SEGMENT
        CMPI.B    #$2F,D0                      ; '/'
        BNE.S     DRAWTEXT_SCAN
DRAWTEXT_SEGMENT:
        MOVE.B    D0,-(SP)
        MOVE.L    A2,-(SP)
        CLR.W     -(SP)                        ; firstByte
        MOVE.L    A0,D0
        SUB.L     A2,D0
        SUBQ.W    #1,D0                        ; exclude the '/' or the zero
        MOVEA.L   A0,A2
        MOVE.W    D0,-(SP)
        MOVE.L    D3,-(SP)
        _MoveTo
        _DrawText
        ADDI.L    #$E0000,D3                   ; 14 pixels down
        MOVEA.L   A2,A0
        MOVE.B    (SP)+,D0
        BNE.S     DRAWTEXT_SCAN
DRAWTEXT_DONE:
        RTS

;---------------------------------------------------------------------------------------------------
; DRAW_ALERT_FRAME                                                                          $000A34
;
; Erases and frames DT_ALERT_RECT, then draws a 3-pixel shadow on the bottom from left+3 and up
; the right side to top+3. The rect is top 64, left 32, bottom 190, right 480.
;
; Uses:  A2
;---------------------------------------------------------------------------------------------------
DRAW_ALERT_FRAME:
        LEA       DT_ALERT_RECT(PC),A2
        MOVE.L    A2,-(SP)
        _EraseRect
        MOVE.L    A2,-(SP)
        _FrameRect
        MOVE.L    #$30003,-(SP)                ; pen 3 by 3
        _PenSize
        MOVE.W    left(A2),-(SP)
        ADDQ.W    #3,(SP)
        MOVE.W    bottom(A2),-(SP)
        _MoveTo
        MOVE.W    right(A2),-(SP)
        MOVE.W    (SP),-(SP)
        MOVE.W    bottom(A2),-(SP)
        _LineTo                                ; bottom edge, from left+3 to right
        MOVE.W    (A2),-(SP)                   ; top
        ADDQ.W    #3,(SP)
        _LineTo                                ; right edge, up to top+3
        _PenNormal
DRAW_ALERT_FRAME_EXIT:
        RTS
DT_ALERT_RECT:
        DC.W      $0040,$0020,$00BE,$01E0      ; top, left, bottom, right

;---------------------------------------------------------------------------------------------------
; SHOW_ALERT_BTNS                                                                           $000A72
;
; Looks up D0 as a button list. The list is a count word and then 12-byte buttons: a text id, an
; 8-byte rect, and a procedure id. Each label is drawn 14 pixels below and 4 pixels to the right
; of the rect's top-left, and the rect is framed with oval diameters of 16.
;
; (A5) is thePort. The cursor pointer passed to _SetCursor is $6C bytes below that port. Interrupts
; are turned on ($2000 keeps the supervisor state) and CrsrCouple is set so the vertical-blanking
; tasks move the cursor. The flag byte of VBLQueue is cleared.
;
; The mouse button is VIA port B bit 3 at $EFE1FE, active low. The wait loop runs while the bit is
; 1. Tracking runs while the bit is 0. A press outside every rect goes back to the wait. Inside a
; rect, the button is inverted and D3 follows the hit: leaving the rect inverts it again. A release
; with D3 clear is a cancelled press. A release with D3 set looks up the procedure id at 8(A3),
; which is the last word of the button once A3 has been stepped onto the rect.
;
; In:    D0.W  button-list id. A5  QuickDraw globals
; Out:   the Z flag and A0 from LOOKUP_ALERT_ID of the procedure id
; Uses:  D0, D3, A0, A2, A3
; Doc:   Inside Macintosh Vol II, The System Error Handler
;---------------------------------------------------------------------------------------------------
SHOW_ALERT_BTNS:
        BSR.W     LOOKUP_ALERT_ID
        BEQ.S     DRAW_ALERT_FRAME_EXIT
        MOVEA.L   A0,A2
        MOVE.W    (A0)+,D3                     ; count
        MOVEA.L   A0,A3
DRAW_BTN_LOOP:
        MOVE.L    2(A3),-(SP)                  ; top-left of this button's rect
        ADDI.L    #$E0004,(SP)                 ; +14 vertical, +4 horizontal
        _MoveTo
        MOVE.W    (A3),D0                      ; label id
        BSR.W     LOOKUP_ALERT_ID
        SUBQ.W    #1,A0                        ; the length byte of the Pascal string
        MOVE.L    A0,-(SP)
        _DrawString
        PEA       2(A3)                        ; the rect
        MOVE.L    #$100010,-(SP)               ; oval 16 by 16
        _FrameRoundRect
        ADDA.W    #$000C,A3
        SUBQ.W    #1,D3
        BNE.S     DRAW_BTN_LOOP
        MOVEA.L   (A5),A0                      ; thePort
        PEA       -$6C(A0)                     ; $6C bytes below that port
        _SetCursor
        _ShowCursor
        MOVE.W    #$2000,SR                    ; supervisor, interrupts enabled
        ST.B      CrsrCouple
        CLR.B     VBLQueue
WAIT_MOUSE_DOWN:
        BTST.B    #3,($00EFE1FE).L             ; port B bit 3: 1 while the button is up
        BNE.S     WAIT_MOUSE_DOWN
        MOVEA.L   A2,A3
        MOVE.W    (A3)+,D3
        ADDQ.W    #2,A3                        ; the first rect
HITTEST_BTN_LOOP:
        BSR.S     BTN_PT_IN_RECT
        BNE.S     HITTEST_BTN_LOOP_OK
        ADDA.W    #$000C,A3
        SUBQ.W    #1,D3
        BNE.S     HITTEST_BTN_LOOP
        BRA.S     WAIT_MOUSE_DOWN
HITTEST_BTN_LOOP_OK:
        BSR.S     BTN_INVERT
        MOVEQ     #1,D3                        ; highlighted
TRACK_BTN_POLL:
        BSR.S     BTN_PT_IN_RECT
        CMP.B     D0,D3
        BEQ.S     TRACK_BTN_CHECK
        EORI.W    #1,D3
        BSR.S     BTN_INVERT
TRACK_BTN_CHECK:
        BTST.B    #3,($00EFE1FE).L             ; 0 while the button stays down
        BEQ.S     TRACK_BTN_POLL
        TST.B     D3
        BEQ.S     WAIT_MOUSE_DOWN              ; released outside the rect
        MOVE.W    8(A3),D0                     ; procedure id, 8 bytes into the rect field
        BSR.W     LOOKUP_ALERT_ID
        RTS

;---------------------------------------------------------------------------------------------------
; BTN_PT_IN_RECT                                                                            $000B06
;
; In:    A3  rect
; Out:   D0.B  nonzero when Mouse is inside the rect
;---------------------------------------------------------------------------------------------------
BTN_PT_IN_RECT:
        SUBQ.W    #2,SP
        MOVE.L    Mouse,-(SP)
        MOVE.L    A3,-(SP)
        _PtInRect
        MOVE.B    (SP)+,D0
        RTS

;---------------------------------------------------------------------------------------------------
; BTN_INVERT                                                                                $000B14
;
; Inverts the round rect at A3, with oval diameters of 16.
;---------------------------------------------------------------------------------------------------
BTN_INVERT:
        MOVE.L    A3,-(SP)
        MOVE.L    #$100010,-(SP)
        _InverRoundRect
        RTS
