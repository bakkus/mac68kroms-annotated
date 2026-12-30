; SystemError.s
; System error handler and exception entry points
; $000904-$000B20

INSTALL_DSERR_TRAMP:
        LEA       $18(A6),A1
        LEA       $6C(A6),A0
        MOVE.L    A0,(A1)+
        ADDQ.W    #4,A0
        MOVE.L    A0,(A1)+
        LEA       SysErrTrampoline(PC),A1
        MOVE.L    A1,(A0)
        SUBQ.W    #4,A0
        MOVE.L    A1,(A0)
        RTS
SysErrTrampoline:
        DC.W      $000A,$8AD0,$8AD0
        DC.B      'u0u0'
SysBeep:
        MOVEM.L   D0-D7/A1-A6,-(SP)
        MOVE.W    $3C(SP),D3
        SUBA.L    A3,A3
        LEA       SYSBEEP_EPILOG(PC),A6
        BRA.W     BootBeep
SYSBEEP_EPILOG:
        MOVEM.L   (SP)+,D0-D7/A1-A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #2,SP
        JMP       (A0)
SysError:
        MOVEM.L   D0-D7/A0-A7,($0007FC80).L
SysErr2:
        MOVE.L    (SP),($0007FCC0).L
        MOVEM.L   D0-D7/A0-A6,-(SP)
        MOVE.W    D0,DSErrCode
        TST.L     DSAlertTab
        BEQ.S     DSERR_SKIP_PROC_CONT
        LEA       -4(SP),A5
        SUBA.W    #$015A,SP
        MOVEA.L   SP,A6
        MOVE.W    D0,-(SP)
        PEA       -4(A5)
        _InitGraf
        BSR.S     INSTALL_DSERR_TRAMP
        MOVE.L    A6,-(SP)
        _InitPort
        TST.W     (SP)
        BMI.S     SysErrAfterFrame
        BSR.W     DRAW_ALERT_FRAME
SysErrAfterFrame:
        MOVE.W    (SP)+,D0
        BSR.S     LOOKUP_ALERT_ID
        BNE.S     DSERR_DRAW_ALERT
        MOVEA.L   DSAlertTab,A0
        ADDQ.W    #6,A0
DSERR_DRAW_ALERT:
        MOVEA.L   A0,A3
        BSR.S     DRAW_ALERT_TEXT
        BSR.S     DRAW_ALERT_TEXT
        MOVE.W    (A3)+,D0
        BEQ.S     DSERR_SKIP_ICON
        BSR.S     LOOKUP_ALERT_ID
        BEQ.S     DSERR_SKIP_ICON
        PEA       8(A0)
        MOVE.L    A0,-(SP)
        PEA       4(SP)
        _PlotIcon
        ADDQ.W    #4,SP
DSERR_SKIP_ICON:
        MOVE.W    (A3)+,D0
        BEQ.S     DSERR_SKIP_PROC
        BSR.S     LOOKUP_ALERT_ID
        BEQ.S     DSERR_SKIP_PROC
        JSR       (A0)
DSERR_SKIP_PROC:
        MOVE.W    (A3)+,D0
        BEQ.S     DSERR_SKIP_PROC_NO
        TST.L     RestProc
        BEQ.S     DSERR_SKIP_PROC_OK
        ADDQ.W    #1,D0
DSERR_SKIP_PROC_OK:
        BSR.W     SHOW_ALERT_BTNS
        BNE.S     DSERR_SKIP_PROC_NO_2
DSERR_SKIP_PROC_NO:
        ADDA.W    #$015A,SP
        MOVEM.L   (SP)+,D0-D7/A0-A6
        RTS
DSERR_SKIP_PROC_NO_2:
        JMP       (A0)
DSERR_SKIP_PROC_CONT:
        MOVE.W    D0,D1
        MOVEA.W   #$000F,A4
        SUBA.L    A3,A3
        BRA.W     CritErr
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
        ADDQ.W    #2,A0
        RTS
DRAW_ALERT_TEXT:
        MOVE.W    (A3)+,D0
        BEQ.S     DRAWTEXT_DONE
        BSR.S     LOOKUP_ALERT_ID
        BEQ.S     DRAWTEXT_DONE
        MOVE.L    (A0)+,D3
        MOVEA.L   A0,A2
DRAWTEXT_SCAN:
        MOVE.B    (A0)+,D0
        BEQ.S     DRAWTEXT_SEGMENT
        CMPI.B    #$2F,D0
        BNE.S     DRAWTEXT_SCAN
DRAWTEXT_SEGMENT:
        MOVE.B    D0,-(SP)
        MOVE.L    A2,-(SP)
        CLR.W     -(SP)
        MOVE.L    A0,D0
        SUB.L     A2,D0
        SUBQ.W    #1,D0
        MOVEA.L   A0,A2
        MOVE.W    D0,-(SP)
        MOVE.L    D3,-(SP)
        _MoveTo
        _DrawText
        ADDI.L    #$E0000,D3
        MOVEA.L   A2,A0
        MOVE.B    (SP)+,D0
        BNE.S     DRAWTEXT_SCAN
DRAWTEXT_DONE:
        RTS
DRAW_ALERT_FRAME:
        LEA       DT_ALERT_RECT(PC),A2
        MOVE.L    A2,-(SP)
        _EraseRect
        MOVE.L    A2,-(SP)
        _FrameRect
        MOVE.L    #$30003,-(SP)
        _PenSize
        MOVE.W    2(A2),-(SP)
        ADDQ.W    #3,(SP)
        MOVE.W    4(A2),-(SP)
        _MoveTo
        MOVE.W    6(A2),-(SP)
        MOVE.W    (SP),-(SP)
        MOVE.W    4(A2),-(SP)
        _LineTo
        MOVE.W    (A2),-(SP)
        ADDQ.W    #3,(SP)
        _LineTo
        _PenNormal
DRAW_ALERT_FRAME_EXIT:
        RTS
DT_ALERT_RECT:
        DC.W      $0040,$0020,$00BE,$01E0
SHOW_ALERT_BTNS:
        BSR.W     LOOKUP_ALERT_ID
        BEQ.S     DRAW_ALERT_FRAME_EXIT
        MOVEA.L   A0,A2
        MOVE.W    (A0)+,D3
        MOVEA.L   A0,A3
DRAW_BTN_LOOP:
        MOVE.L    2(A3),-(SP)
        ADDI.L    #$E0004,(SP)
        _MoveTo
        MOVE.W    (A3),D0
        BSR.W     LOOKUP_ALERT_ID
        SUBQ.W    #1,A0
        MOVE.L    A0,-(SP)
        _DrawString
        PEA       2(A3)
        MOVE.L    #$100010,-(SP)
        _FrameRoundRect
        ADDA.W    #$000C,A3
        SUBQ.W    #1,D3
        BNE.S     DRAW_BTN_LOOP
        MOVEA.L   (A5),A0
        PEA       -$6C(A0)
        _SetCursor
        _ShowCursor
        MOVE.W    #$2000,SR
        ST.B      CrsrCouple
        CLR.B     VBLQueue
WAIT_MOUSE_DOWN:
        BTST.B    #3,($00EFE1FE).L
        BNE.S     WAIT_MOUSE_DOWN
        MOVEA.L   A2,A3
        MOVE.W    (A3)+,D3
        ADDQ.W    #2,A3
HITTEST_BTN_LOOP:
        BSR.S     BTN_PT_IN_RECT
        BNE.S     HITTEST_BTN_LOOP_OK
        ADDA.W    #$000C,A3
        SUBQ.W    #1,D3
        BNE.S     HITTEST_BTN_LOOP
        BRA.S     WAIT_MOUSE_DOWN
HITTEST_BTN_LOOP_OK:
        BSR.S     BTN_INVERT
        MOVEQ     #1,D3
TRACK_BTN_POLL:
        BSR.S     BTN_PT_IN_RECT
        CMP.B     D0,D3
        BEQ.S     TRACK_BTN_CHECK
        EORI.W    #1,D3
        BSR.S     BTN_INVERT
TRACK_BTN_CHECK:
        BTST.B    #3,($00EFE1FE).L
        BEQ.S     TRACK_BTN_POLL
        TST.B     D3
        BEQ.S     WAIT_MOUSE_DOWN
        MOVE.W    8(A3),D0
        BSR.W     LOOKUP_ALERT_ID
        RTS
BTN_PT_IN_RECT:
        SUBQ.W    #2,SP
        MOVE.L    Mouse,-(SP)
        MOVE.L    A3,-(SP)
        _PtInRect
        MOVE.B    (SP)+,D0
        RTS
BTN_INVERT:
        MOVE.L    A3,-(SP)
        MOVE.L    #$100010,-(SP)
        _InverRoundRect
        RTS
