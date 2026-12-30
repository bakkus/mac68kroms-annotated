; _EASE_0_.s
; EASE 0: the text 1.0
; $038FEC-$038FF8
;
; 'EASE' 0 has only the text 1.0. No instruction of the ROM has this type. Its purpose is not known.

        DC.L      $C000000C,$0000015C           ; header of a heap block
        ; Resource 'EASE' 0: the text 1.0, with its length before it. No instruction of this ROM has
        ; the type 'EASE': these 4 characters are only in the map of the resources ($0272DA). The
        ; purpose is not known. EASE is a word in the change notes of Apple's source, for the system
        ; that kept the files of the source (ButtonCDEF.a:47).
        DC.B      3,'1.0'
