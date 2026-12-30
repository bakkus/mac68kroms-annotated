; FORMATORDER.s
; Gives the order in which a program draws the formats of a line, from left to right
; $0193C6-$019474
;
; The start of STYLEDLINEBREAK.s also tells about this file.
;
; FAULTS. FORMATORDER has faults.

;---------------------------------------------------------------------------------------------------
; FORMATORDER                                                                               $0193C6
;
; Gives the order in which a program draws the formats of a line, from left to right. A line can
; have text of the two directions, for example Roman and Hebrew. Formats next to each other with the
; direction that the line does not have change their order.
;
; If the line has only one format, the routine does not write into the array. It also does not keep
; D3, which a Toolbox call must keep. A patch of Apple for this ROM replaces
; the routine to correct this (ScriptMgrROMPatch.a:1886-1918).
;
; PROCEDURE GetFormatOrder(ordering: FormatOrderPtr; firstFormat, lastFormat: INTEGER; lineRight:
; BOOLEAN; rlDirProc: Ptr; dirParam: Ptr)
;
; In:    22(SP).L  the array for the result, a word for each format
;        20(SP).W  number of the first format, 0 or more
;        18(SP).W  number of the last format
;        16(SP).B  1 if the line goes from right to left
;        12(SP).L  a function: its argument is a format, its result is 1 if this goes from right to
;                  left
;        8(SP).L  one more argument for this function
; Out:   the array: the numbers of the formats in the order of the screen
; Uses:  D0-D3, A0, A1, and what the function changes
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilText.a:465-579
; Doc:   Inside Macintosh: Text, chapter 3, GetFormatOrder
;---------------------------------------------------------------------------------------------------
FORMATORDER:
        LINK.W    A6,#0
        MOVEM.L   D4-D6/A2-A3,-(SP)
        MOVEA.L   gfoOrder(A6),A2
        MOVE.W    gfoFirst(A6),D3
        MOVE.W    gfoLast(A6),D4
        CMP.W     D3,D4
        BLE.S     FORMATORDER.exit              ; only one format: the array does not change
        MOVEA.L   gfoProc(A6),A3
        ; Fill the array in the direction of the line. A format with the other direction gets the
        ; inverted number, which is negative.
        MOVEQ     #2,D5                         ; the step in the array
        MOVE.B    gfoRight(A6),D6
        BEQ.S     FORMATORDER.InvertLoop
        MOVE.W    D4,D0                         ; from right to left: start at the last word and go back
        SUB.W     D3,D0
        ADD.W     D0,D0
        ADDA.W    D0,A2
        NEG.W     D5
FORMATORDER.InvertLoop:
        CLR.B     -(SP)
        MOVE.W    D3,-(SP)
        MOVE.L    gfoParam(A6),-(SP)
        JSR       (A3)
        MOVE.W    D3,D1
        CMP.B     (SP)+,D6                      ; the bytes must be equal, thus the function must give 1, not $FF
        BEQ.S     FORMATORDER.store
        NOT.W     D1
FORMATORDER.store:
        MOVE.W    D1,(A2)
        ADDA.W    D5,A2
        ADDQ.W    #1,D3
        CMP.W     D3,D4
        BGE.S     FORMATORDER.InvertLoop
        ; Look for groups of negative numbers. D5 = start of a group, or -1.
        SUB.W     gfoFirst(A6),D4               ; D4 = index of the last word
        MOVEQ     #-1,D5
        CLR.W     D3
        MOVEA.L   gfoOrder(A6),A2
        MOVEA.L   A2,A3
FORMATORDER.RevLoop:
        TST.W     (A3)+
        BGE.S     FORMATORDER.BadOrder
        TST.W     D5
        BGE.S     FORMATORDER.RevContinue       ; in a group
        MOVE.W    D3,D5
        BRA.S     FORMATORDER.RevContinue
FORMATORDER.BadOrder:
        TST.W     D5
        BLT.S     FORMATORDER.RevContinue       ; no group before this word
        BSR.S     ReverseCluster
        MOVEQ     #-1,D5
FORMATORDER.RevContinue:
        ADDQ.W    #1,D3
        CMP.W     D3,D4
        BGE.S     FORMATORDER.RevLoop
        TST.W     D5
        BLT.S     FORMATORDER.exit
        BSR.S     ReverseCluster                ; the last word is also the end of a group
FORMATORDER.exit:
        MOVEM.L   (SP)+,D4-D6/A2-A3             ; D3 is not in the list
        MOVE.W    #$16,D0                       ; the arguments and the selector
        BRA.W     STDUNLINK

;---------------------------------------------------------------------------------------------------
; ReverseCluster                                                                            $01944A
;
; Changes the order of a group of words in the array of GetFormatOrder, and inverts each word again.
; The numbers are then positive.
;
; In:    A2    the array
;        D5.W  index of the first word of the group
;        D3.W  index of the word after the group
; Out:   none
; Uses:  D0-D2, A0, A1
; Name:  Apple, ScriptMgrUtilText.a:554
;---------------------------------------------------------------------------------------------------
ReverseCluster:
        MOVE.W    D3,D2
        SUB.W     D5,D2
        SUBQ.W    #1,D2
        ASR.W     #1,D2                         ; half of the words. The middle word of an odd number only gets inverted
        MOVE.W    D5,D0
        ADD.W     D0,D0
        LEA       0(A2,D0.W),A0
        MOVE.W    D3,D0
        ADD.W     D0,D0
        LEA       0(A2,D0.W),A1
ReverseCluster.RevClusLoop:
        MOVE.W    (A0),D0
        NOT.W     D0
        MOVE.W    -(A1),D1
        NOT.W     D1
        MOVE.W    D0,(A1)
        MOVE.W    D1,(A0)+
        DBF       D2,ReverseCluster.RevClusLoop
        RTS
