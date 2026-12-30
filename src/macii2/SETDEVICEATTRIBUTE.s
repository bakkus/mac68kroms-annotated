; SETDEVICEATTRIBUTE.s
; The trap _SetDeviceAttribute: sets or clears one bit of gdFlags
; $019480-$01949E
;
; The start of BLOCKHEAD.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SETDEVICEATTRIBUTE                                                                        $019480
;
; The trap _SetDeviceAttribute: sets or clears one bit of gdFlags.
;
; PROCEDURE SetDeviceAttribute(gdh: GDHandle; attribute: INTEGER; value: BOOLEAN)
;
; In:    4(SP).B  the new value of the bit
;        6(SP).W  the number of the bit
;        8(SP).L  the handle of a device
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/GDevice.a:1436-1455
; Doc:   Inside Macintosh V-124
;---------------------------------------------------------------------------------------------------
SETDEVICEATTRIBUTE:
        MOVEA.L   (SP)+,A1                      ; the return address
        MOVE.B    (SP)+,D0                      ; the value: a byte on the stack takes 2 bytes
        MOVE.W    (SP)+,D1                      ; the bit
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A0),A0
        MOVE.W    gdFlags(A0),D2
        TST.B     D0
        BNE.S     SETDEVICEATTRIBUTE.SetIt
        BCLR      D1,D2
        BRA.S     SETDEVICEATTRIBUTE.SDAShare
SETDEVICEATTRIBUTE.SetIt:
        BSET      D1,D2
SETDEVICEATTRIBUTE.SDAShare:
        MOVE.W    D2,gdFlags(A0)
        JMP       (A1)
