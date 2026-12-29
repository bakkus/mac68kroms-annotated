; _clut_2_2BitStd.s
; clut 2: the standard color table for 2 bits
; $027988-$0279B8
;
; The start of _clut_1_1BitStd.s also tells about this file.

        DC.L      $C0000030,$0000005C
_clut_2_2BitStd:
        DC.L      $00000002                     ; ctSeed: the ID of the resource
        DC.W      $8000                         ; ctFlags: the table of a device. The value fields have no index
        DC.W      3                             ; ctSize: the last index, thus 4 entries
        ; The entries: value, red, green, blue
        DC.W      0,$FFFF,$FFFF,$FFFF           ; 0: white
        DC.W      0,$ACAC,$ACAC,$ACAC           ; 1: gray
        DC.W      0,$5555,$5555,$5555           ; 2: gray
        DC.W      0,$0000,$0000,$0000           ; 3: black
