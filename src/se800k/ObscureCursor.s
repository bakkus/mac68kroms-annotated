; ObscureCursor.s
; Hides the cursor until the mouse moves
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; ObscureCursor
;
; Hides the cursor until the mouse moves. The work is in the cursor code, at the address in
; JCrsrObscure.
;
; In:    none
; Out:   none
; Uses:  A0
; Apple: QuickDraw/Classic/LCursor.m.a:122-130
;---------------------------------------------------------------------------------------------------
ObscureCursor:
        MOVEA.L   JCrsrObscure,A0
        JMP       (A0)                          ; ObscureCursor_CRSRCORE
