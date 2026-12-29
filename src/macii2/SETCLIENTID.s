; SETCLIENTID.s
; Writes the ID of a program into TheGDevice
; $025C0A-$025C1A
;
; The start of UPDATEPIXMAP.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SETCLIENTID                                                                               $025C0A
;
; Writes the ID of a program into TheGDevice. SETENTRIES and RESERVEENTRY use it as the owner of a
; color. The routines from ADDSEARCH and ADDCOMP can read it.
;
; PROCEDURE SetClientID(id: INTEGER)
;
; In:    4(SP).W  the ID
; Out:   gdID of the device
; Uses:  A0
; Apple: QuickDraw/ColorMgr.a:2190-2193
;---------------------------------------------------------------------------------------------------
SETCLIENTID:
        MOVEA.L   ([TheGDevice.W,ZA0,ZA0.W]),A0
        MOVE.W    4(SP),gdID(A0)
        RTD       #2
