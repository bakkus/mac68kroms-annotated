; SETGDEVICE.s
; The trap _SetGDevice: makes a graphics device the current one
; $019446-$01944E
;
; The start of BLOCKHEAD.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SETGDEVICE                                                                                $019446
;
; The trap _SetGDevice: makes a graphics device the current one. QuickDraw uses its color tables,
; also for a drawing outside the screens.
;
; PROCEDURE SetGDevice(gdh: GDHandle)
;
; In:    4(SP).L  the handle of the device
; Out:   TheGDevice  the device
; Uses:  A0
; Apple: QuickDraw/GDevice.a:1357-1371
; Doc:   Inside Macintosh V-123
;---------------------------------------------------------------------------------------------------
SETGDEVICE:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,TheGDevice
        JMP       (A0)
