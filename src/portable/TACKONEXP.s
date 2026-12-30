; TACKONEXP.s
; Puts the text of an exponent, such as 'E+', into the text for one code
; $01A25E-$01A2A6
;
; The start of CHARCOMP.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; TACKONEXP                                                                                 $01A25E
;
; Puts the text of an exponent, such as 'E+', into the text for one code.
;
; In:    8(SP).L  the text of the exponent, a WideCharArr
;        4(SP).L  the frame of TRANSLATETOTEXT
; Out:   tttText of TRANSLATETOTEXT  the text. The routine removes the arguments
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:1471-1523
;---------------------------------------------------------------------------------------------------
TACKONEXP:
        LINK.W    A6,#-4
        MOVEM.L   D7/A2-A4,-(SP)
        MOVEA.L   8(A6),A3                      ; A3 = the frame of TRANSLATETOTEXT
        MOVEA.L   8(A3),A4                      ; A4 = the frame of XFORM2STR
        MOVEA.L   $C(A6),A2
        MOVE.W    (A2),-toeLast(A6)             ; the first word is the index of the last character
        LEA       wcaData(A2),A2
        CLR.W     D7
        BRA.S     TACKONEXP.test
TACKONEXP.L451:
        CLR.W     -(SP)                         ; the next character
        MOVE.W    (A2)+,-(SP)
        PEA       -tttText(A3)
        PEA       -tttIdx(A3)
        JSR       SENDCHAR(PC)
        MOVE.W    (SP)+,-f2sStatus(A4)
        ADDQ.W    #1,D7
TACKONEXP.test:
        CMP.W     -toeLast(A6),D7
        BLE.S     TACKONEXP.L451
        MOVEM.L   (SP)+,D7/A2-A4
        MOVE.W    #8,D0
        BRA.W     STDUNLINK
