; NEXTFORMATCLASS.s
; Gives the index of the next format, in the circle fPositive, fNegative, fZero, fPositive
; $019B88-$019B96
;
; The start of CHARCOMP.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; NEXTFORMATCLASS                                                                           $019B88
;
; Gives the index of the next format, in the circle fPositive, fNegative, fZero, fPositive.
;
; In:    D0.B  the index, 0 to 2
; Out:   D0.W  the next one
; Uses:  D0
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:280-290
;---------------------------------------------------------------------------------------------------
NEXTFORMATCLASS:
        EXT.W     D0
        ADDQ.W    #1,D0
        CMPI.W    #fZero+1,D0
        BNE.S     NEXTFORMATCLASS.done
        MOVEQ     #0,D0
NEXTFORMATCLASS.done:
        RTS
