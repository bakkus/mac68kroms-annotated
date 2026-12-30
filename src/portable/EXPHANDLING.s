; EXPHANDLING.s
; Puts the text of the exponent, such as 'E+', into the text of FormatX2Str
; $01AE56-$01AEB0
;
; The start of CHARCOMP.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; EXPHANDLING                                                                               $01AE56
;
; Puts the text of the exponent, such as 'E+', into the text of FormatX2Str. A negative exponent has
; npPeMinus. Then the loop for the digits after the decimal character ends.
;
; In:    8(SP).L  the text for a positive exponent, a WideCharArr
;        4(SP).L  the frame of APPENDSYMBOL
; Out:   none. The routine removes the arguments
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:3737-3811
;---------------------------------------------------------------------------------------------------
EXPHANDLING:
        LINK.W    A6,#-8
        MOVEM.L   D5-D7/A2-A4,-(SP)
        MOVEA.L   8(A6),A2
        MOVEA.L   8(A2),A4                      ; A4 = the frame of XFORMX2STR
        MOVEA.L   apsText(A2),A2
        MOVEA.L   x2sParts(A4),A0
        SF        -x2sMantissa(A4)
        MOVE.B    -x2sNegExp(A4),D0
        BEQ.S     EXPHANDLING.needEPlus
        LEA       npPeMinus(A0),A3
        BRA.S     EXPHANDLING.EMerge
EXPHANDLING.needEPlus:
        MOVEA.L   exhText(A6),A3
EXPHANDLING.EMerge:
        MOVE.W    (A3),D5                       ; the index of the last character
        CLR.W     D7
        BRA.S     EXPHANDLING.loopTest
EXPHANDLING.loopStart:
        CLR.W     -(SP)
        MOVE.W    D7,D0
        ADD.W     D0,D0
        MOVE.W    wcaData(A3,D0.W),-(SP)
        MOVE.L    A2,-(SP)
        PEA       -x2sDest(A4)
        JSR       SENDCHAR(PC)
        MOVE.W    (SP)+,D6                      ; no instruction reads this result
        ADDQ.W    #1,D7
EXPHANDLING.loopTest:
        CMP.W     D5,D7
        BLE.S     EXPHANDLING.loopStart
        MOVEM.L   (SP)+,D5-D7/A2-A4
        MOVE.W    #8,D0
        BRA.W     STDUNLINK
