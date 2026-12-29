; _wctb_0_.s
; wctb 0: the colors of a window
; $0283D0-$028408
;
; The start of _clut_1_1BitStd.s also tells about this file.

        DC.L      $C0000038,$0000008C
_wctb_0_:
        DC.L      $00000000                     ; ctSeed: the ID of the resource
        DC.W      $0000                         ; ctFlags: each value field has the number of its entry
        DC.W      4                             ; ctSize: the last index, thus 5 entries
        ; The entries: value, red, green, blue
        DC.W      wContentColor,$FFFF,$FFFF,$FFFF ; the content: white
        DC.W      wFrameColor,$0000,$0000,$0000 ; the frame: black
        DC.W      wTextColor,$0000,$0000,$0000  ; the text: black
        DC.W      wHiliteColor,$0000,$0000,$0000 ; the highlight: black
        DC.W      wTitleBarColor,$FFFF,$FFFF,$FFFF ; the title bar: white
