; CheckMouseEject.s
; Ejects the disk if the mouse button is down
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; CheckMouseEject
;
; Ejects the disk if the mouse button is down. This is the method to get a disk out of the drive at
; the start.
;
; In:    A6.L  as in BootMe, with the drive in the parameter block
; Out:   Z     set: Control gave no error. The disk can still be in the drive: an empty drive also
;        gives 0, and in the SE family and the Portable an HD20 and a drive of .EDisk
; Uses:  D0, A0
; Apple: OS/StartMgr/StartSearch.a:853-874
;---------------------------------------------------------------------------------------------------
CheckMouseEject:
        TST.B     MBState
        BMI.S     CheckMouseEject.DontEject     ; the button is up: Z is clear
        BSR.W     EjectMe
CheckMouseEject.DontEject:
        RTS
