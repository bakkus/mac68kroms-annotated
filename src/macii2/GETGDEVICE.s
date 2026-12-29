; GETGDEVICE.s
; The trap _GetGDevice: gives the current graphics device
; $01943E-$019446
;
; The start of BLOCKHEAD.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GETGDEVICE                                                                                $01943E
;
; The trap _GetGDevice: gives the current graphics device.
;
; FUNCTION GetGDevice: GDHandle
;
; In:    none
; Out:   (SP).L  the handle of the device
; Uses:  A0
; Apple: QuickDraw/GDevice.a:1344-1353
; Doc:   Inside Macintosh V-123
;---------------------------------------------------------------------------------------------------
GETGDEVICE:
        MOVEA.L   (SP)+,A0
        MOVE.L    TheGDevice,(SP)
        JMP       (A0)
