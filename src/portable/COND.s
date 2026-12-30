; COND.s
; Looks for one of two exponents in the text of FormatStr2X
; $01A6EE-$01A74E
;
; The start of CHARCOMP.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; COND                                                                                      $01A6EE
;
; Looks for one of two exponents in the text of FormatStr2X. If one is there, it puts 'E' and the
; sign into s2xReal.
;
; In:    16(SP).L  the first exponent, a WideCharArr
;        12(SP).L  the second one
;        10(SP).W  the sign for the first one, '+' or '-'
;        8(SP).W  the sign for the second one
;        4(SP).L  the frame of EXPMATCHING
; Out:   the result of EXPMATCHING. The routine removes the arguments
; Uses:  D0-D2, A0
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:2500-2571
;---------------------------------------------------------------------------------------------------
COND:
        LINK.W    A6,#0
        MOVEM.L   D3-D5/A2-A4,-(SP)
        MOVEA.L   8(A6),A4                      ; A4 = the frame of EXPMATCHING
        MOVEA.L   8(A4),A3                      ; A3 = the frame of XFORMSTR2X
        SF        cndResult(A4)
        LEA       -s2xReal(A3),A2
        ADDA.W    -s2xRealIdx(A3),A2
        MOVE.B    $F(A6),D3                     ; the sign for the first one, the low byte of the word
        MOVE.L    $14(A6),D4                    ; the first one
        MOVEQ     #1,D5                         ; D5 = 1: the second one is not compared
COND.compare:
        CLR.W     -(SP)
        MOVE.L    D4,-(SP)
        MOVE.L    A3,-(SP)
        JSR       MATCHINGBLOCKS(PC)
        MOVE.B    (SP)+,D0
        BNE.S     COND.matched
        TST.L     D5
        BEQ.W     COND.out
        MOVE.B    $D(A6),D3                     ; the sign for the second one
        MOVE.L    $10(A6),D4                    ; the second one
        MOVEQ     #0,D5
        BRA.S     COND.compare
COND.matched:
        MOVE.B    #'E',(A2)+                    ; found: write the 'E' and the sign
        MOVE.B    D3,(A2)
        ADDQ.W    #2,-s2xRealIdx(A3)
        ST        cndResult(A4)
COND.out:
        MOVEM.L   (SP)+,D3-D5/A2-A4
        MOVE.W    #$10,D0
        BRA.W     STDUNLINK
