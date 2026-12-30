; TESTDEVICEATTRIBUTE.s
; The trap _TestDeviceAttribute: tests one bit of gdFlags
; $01946A-$019480
;
; The start of BLOCKHEAD.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; TESTDEVICEATTRIBUTE                                                                       $01946A
;
; The trap _TestDeviceAttribute: tests one bit of gdFlags.
;
; FUNCTION TestDeviceAttribute(gdh: GDHandle; attribute: INTEGER): BOOLEAN
;
; In:    4(SP).W  the number of the bit, for example screenActive
;        6(SP).L  the handle of a device
; Out:   (SP).B  1 = the bit is set
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/GDevice.a:1416-1432
; Doc:   Inside Macintosh V-124
;---------------------------------------------------------------------------------------------------
TESTDEVICEATTRIBUTE:
        MOVEA.L   (SP)+,A1                      ; the return address
        MOVE.W    (SP)+,D0                      ; the bit
        MOVEA.L   (SP)+,A0
        CLR.B     (SP)                          ; the result: false
        MOVEA.L   (A0),A0
        MOVE.W    gdFlags(A0),D1
        BTST      D0,D1
        BEQ.S     TESTDEVICEATTRIBUTE.IsFalse
        ADDQ.B    #1,(SP)
TESTDEVICEATTRIBUTE.IsFalse:
        JMP       (A1)
