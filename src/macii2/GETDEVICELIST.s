; GETDEVICELIST.s
; The trap _GetDeviceList: gives the first graphics device of the list
; $01944E-$019456
;
; The start of BLOCKHEAD.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GETDEVICELIST                                                                             $01944E
;
; The trap _GetDeviceList: gives the first graphics device of the list.
;
; FUNCTION GetDeviceList: GDHandle
;
; In:    none
; Out:   (SP).L  the handle of the device
; Uses:  A0
; Apple: QuickDraw/GDevice.a:1375-1384
; Doc:   Inside Macintosh V-124
;---------------------------------------------------------------------------------------------------
GETDEVICELIST:
        MOVEA.L   (SP)+,A0
        MOVE.L    DeviceList,(SP)
        JMP       (A0)
