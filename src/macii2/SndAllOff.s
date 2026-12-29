; SndAllOff.s
; Sets bit 7 of port B of the VIA (VIA1 in the Mac II)
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SndAllOff
;
; Sets bit 7 of port B of the VIA (VIA1 in the Mac II). In the SE and the Portable, 1 stops the
; sound. In the Mac II the bit has no function, and the sound chip continues.
;
; In:    none
; Out:   none
; Uses:  A0
; Doc:   Guide to the Macintosh Family Hardware, chapter 4, VIA1 data register B
;---------------------------------------------------------------------------------------------------
SndAllOff:
        MOVEA.L   VIA,A0
        BSET      #vSndEnb,vBufB(A0)
        RTS
