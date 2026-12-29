; _mitq_0_.s
; mitq 0: the size of the queue for an inverse table
; $0283BC-$0283D0
;
; The start of _clut_1_1BitStd.s also tells about this file.

        DC.L      $C0000014,$00000084
_mitq_0_:
        DC.L      $12A0                         ; bytes of the queue for 3 bits of each color
        DC.L      $2200                         ; for 4 bits
        DC.L      $3C00                         ; for 5 bits
