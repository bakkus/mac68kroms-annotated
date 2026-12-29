; _clut_4_4BitStd.s
; clut 4: the standard color table for 4 bits
; $0279B8-$027A48
;
; The start of _clut_1_1BitStd.s also tells about this file.

        DC.L      $C0000090,$00000064
_clut_4_4BitStd:
        DC.L      $00000004                     ; ctSeed: the ID of the resource
        DC.W      $8000                         ; ctFlags: the table of a device. The value fields have no index
        DC.W      15                            ; ctSize: the last index, thus 16 entries
        ; The entries: value, red, green, blue
        DC.W      0,$FFFF,$FFFF,$FFFF           ; 0: white
        DC.W      0,$FC00,$F37D,$052F           ; 1: yellow
        DC.W      0,$FFFF,$648A,$028C           ; 2: orange
        DC.W      0,$DD6B,$08C2,$06A2           ; 3: red
        DC.W      0,$F2D7,$0856,$84EC           ; 4: magenta
        DC.W      0,$46E3,$0000,$A53E           ; 5: purple
        DC.W      0,$0000,$0000,$D400           ; 6: blue
        DC.W      0,$0241,$AB54,$EAFF           ; 7: cyan
        DC.W      0,$1F21,$B793,$1431           ; 8: green
        DC.W      0,$0000,$64AF,$11B0           ; 9: dark green
        DC.W      0,$5600,$2C9D,$0524           ; 10: brown
        DC.W      0,$90D7,$7160,$3A34           ; 11: tan
        DC.W      0,$C000,$C000,$C000           ; 12: light gray
        DC.W      0,$8000,$8000,$8000           ; 13: gray
        DC.W      0,$4000,$4000,$4000           ; 14: dark gray
        DC.W      0,$0000,$0000,$0000           ; 15: black
