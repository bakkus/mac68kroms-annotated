; _cctb_0_.s
; cctb 0: the colors of a control
; $028408-$028438
;
; The start of _clut_1_1BitStd.s also tells about this file.

        DC.L      $C0000030,$00000094
_cctb_0_:
        DC.L      $00000000                     ; ctSeed: the ID of the resource
        DC.W      $0000                         ; ctFlags: each value field has the number of its entry
        DC.W      3                             ; ctSize: the last index, thus 4 entries
        ; The entries: value, red, green, blue
        DC.W      cFrameColor,$0000,$0000,$0000 ; the frame: black
        DC.W      cBodyColor,$FFFF,$FFFF,$FFFF  ; the body: white
        DC.W      cTextColor,$0000,$0000,$0000  ; the text: black
        DC.W      cThumbColor,$FFFF,$FFFF,$FFFF ; the indicator: white
