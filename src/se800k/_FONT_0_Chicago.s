; _FONT_0_Chicago.s
; FONT 0: the name of the font family Chicago
;
; The start of _CURS_4_.s also tells about this file.

        DC.L      $C0000008                     ; header of a heap block: its length
        DC.L      mpFONT0                       ; the relative handle
; FONT 0 has no data. Its name in the map of the ROM resources, Chicago, is the name of the font
; family 0.
_FONT_0_Chicago:
