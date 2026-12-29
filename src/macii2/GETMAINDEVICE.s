; GETMAINDEVICE.s
; The trap _GetMainDevice: gives the graphics device of the screen with the menu bar
; $019456-$01945E
;
; The start of BLOCKHEAD.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GETMAINDEVICE                                                                             $019456
;
; The trap _GetMainDevice: gives the graphics device of the screen with the menu bar.
;
; FUNCTION GetMainDevice: GDHandle
;
; In:    none
; Out:   (SP).L  the handle of the device
; Uses:  A0
; Apple: QuickDraw/GDevice.a:1388-1397
; Doc:   Inside Macintosh V-124
;---------------------------------------------------------------------------------------------------
GETMAINDEVICE:
        MOVEA.L   (SP)+,A0
        MOVE.L    MainDevice,(SP)
        JMP       (A0)
