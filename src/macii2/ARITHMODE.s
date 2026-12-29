; ARITHMODE.s
; The transfer modes for 1 bit that replace the arithmetic modes
; $01D932-$01D93A
;
; The start of InitCursor.s also tells about this file.

ARITHMODE:
        ; The old modes that replace the arithmetic modes on a destination with 1 bit for each
        ; pixel. Hiliting (mode 50) finds srcXor here.
        DC.B      srcCopy,srcBic                ; 32 blend, 33 addPin
        DC.B      srcXor,srcOr                  ; 34 addOver, 35 subPin
        DC.B      srcOr,srcBic                  ; 36 transparent, 37 adMax
        DC.B      srcXor,srcOr                  ; 38 subOver, 39 adMin
