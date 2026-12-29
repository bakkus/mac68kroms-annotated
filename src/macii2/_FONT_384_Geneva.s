; _FONT_384_Geneva.s
; FONT 384: the name of the font family Geneva
;
; The start of _CURS_4_.s also tells about this file.

        ; FONT 384 = 3 * 128 has no data. The name of the resource is Geneva.
        DC.L      $C0000008,mpFONT384           ; header of a heap block: its length with this header, then the relative handle
