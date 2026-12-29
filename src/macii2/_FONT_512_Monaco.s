; _FONT_512_Monaco.s
; FONT 512: the name of the font family Monaco
;
; The start of _CURS_4_.s also tells about this file.

_FONT_384_Geneva:
        ; FONT 512 = 4 * 128 has no data. The name of the resource is Monaco.
        DC.L      $C0000008,mpFONT512           ; header of a heap block: its length with this header, then the relative handle
