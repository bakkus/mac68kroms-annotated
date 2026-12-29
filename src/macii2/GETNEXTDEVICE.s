; GETNEXTDEVICE.s
; The trap _GetNextDevice: gives the device after another one in the list
; $01945E-$01946A
;
; The start of BLOCKHEAD.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GETNEXTDEVICE                                                                             $01945E
;
; The trap _GetNextDevice: gives the device after another one in the list.
;
; FUNCTION GetNextDevice(gdh: GDHandle): GDHandle
;
; In:    4(SP).L  the handle of a device
; Out:   (SP).L  the handle of the next device, 0 = there is none
; Uses:  A0, A1
; Apple: QuickDraw/GDevice.a:1401-1413
; Doc:   Inside Macintosh V-124
;---------------------------------------------------------------------------------------------------
GETNEXTDEVICE:
        MOVEA.L   (SP)+,A0                      ; the return address
        MOVEA.L   (SP)+,A1                      ; the argument
        MOVEA.L   (A1),A1
        MOVE.L    gdNextGD(A1),(SP)
        JMP       (A0)
