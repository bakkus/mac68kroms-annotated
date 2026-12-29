; _clut_127_DefQDColors.s
; clut 127: the 8 colors of the first QuickDraw
; $028258-$0282A8
;
; The start of _clut_1_1BitStd.s also tells about this file.

        DC.L      $C0000050,$00000074
_clut_127_DefQDColors:
        DC.L      $0000007F                     ; ctSeed: the ID of the resource
        DC.W      $0000                         ; ctFlags: each value field has the number of its entry
        DC.W      7                             ; ctSize: the last index, thus 8 entries
        ; The entries: value, red, green, blue
        DC.W      0,$0000,$0000,$0000           ; black
        DC.W      1,$FC00,$F37D,$052F           ; yellow
        DC.W      2,$F2D7,$0856,$84EC           ; magenta
        DC.W      3,$DD6B,$08C2,$06A2           ; red
        DC.W      4,$0241,$AB54,$EAFF           ; cyan
        DC.W      5,$0000,$64AF,$11B0           ; green
        DC.W      6,$0000,$0000,$D400           ; blue
        DC.W      7,$FFFF,$FFFF,$FFFF           ; white
