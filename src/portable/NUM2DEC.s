; NUM2DEC.s
; Changes the number of CONVERTTOSTRING into a decimal record, with SANE
; $01ACE0-$01ACF4
;
; The start of CHARCOMP.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; NUM2DEC                                                                                   $01ACE0
;
; Changes the number of CONVERTTOSTRING into a decimal record, with SANE.
;
; In:    A6    the frame of CONVERTTOSTRING, with the DecForm
; Out:   ctsDecimal of CONVERTTOSTRING  the record
; Uses:  none
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:3468-3477
;---------------------------------------------------------------------------------------------------
NUM2DEC:
        PEA       -ctsStyle(A6)
        MOVE.L    ctsNumber(A6),-(SP)
        PEA       -ctsDecimal(A6)
        MOVE.W    #FFEXT+FOB2D,-(SP)
        _FP68K
        RTS
