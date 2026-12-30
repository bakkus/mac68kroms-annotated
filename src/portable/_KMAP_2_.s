; _KMAP_2_.s
; KMAP 2: the key code map for the extended keyboard
; $03271C-$0327B4
;
; The start of _KCHR_0_.s also tells about this file.

        DC.L      $C0000098,$000000C4           ; header of a heap block
        ; Resource 'KMAP' 2, for the extended keyboard. The codes are those of KMAP 0, but Caps Lock
        ; ($39) has bit 7, which tells KeyIn to look into the list of exceptions. For each change
        ; of the key, the ADB Manager then reads register 2 of the keyboard, and changes the bit of
        ; the mask, $0002: the light of Caps Lock.
        ; No instruction of this ROM reads KMAP 2: KbdInstall takes the ID 0 for each keyboard.
        ; Apple's later installer of the keyboard driver takes the KMAP with the number of the
        ; keyboard type (OS/Keyboard/KbdInstall.a:130-136).
        ; Apple: OS/Keyboard/Kbd.r:628-643, the same table.
        DC.W      2                             ; keyboard type
        DC.W      0                             ; version
        DC.B      $00,$01,$02,$03,$04,$05,$06,$07,$08,$09,$0A,$0B,$0C,$0D,$0E,$0F ; $00 to $0F: no change
        DC.B      $10,$11,$12,$13,$14,$15,$16,$17,$18,$19,$1A,$1B,$1C,$1D,$1E,$1F ; $10 to $1F: no change
        DC.B      $20,$21,$22,$23,$24,$25,$26,$27,$28,$29,$2A,$2B,$2C,$2D,$2E,$2F ; $20 to $2F: no change
        DC.B      $30,$31,$32,$33,$34,$35,$3B,$37,$38,$B9,$3A,$7B,$7C,$7D,$7E,$3F ; $36 is Control ($3B), and $3B-$3E are the arrows ($7B-$7E). $39: $80 = an exception
        DC.B      $40,$41,$42,$43,$44,$45,$46,$47,$48,$49,$4A,$4B,$4C,$4D,$4E,$4F ; $40 to $4F: no change
        DC.B      $50,$51,$52,$53,$54,$55,$56,$57,$58,$59,$5A,$5B,$5C,$5D,$5E,$5F ; $50 to $5F: no change
        DC.B      $60,$61,$62,$63,$64,$65,$66,$67,$68,$69,$6A,$6B,$6C,$6D,$6E,$6F ; $60 to $6F: no change
        DC.B      $70,$71,$72,$73,$74,$75,$76,$77,$78,$79,$7A,$3C,$3D,$3E,$36,$7F ; $7B-$7D are right Shift, right Option and right Control ($3C-$3E)
        DC.W      2                             ; the number of exceptions
        DC.B      $39,$0E,2,$00,$02             ; Caps Lock down: the command Talk register 2, a string of 2 bytes, the mask
        DC.B      $B9,$0E,2,$00,$02             ; Caps Lock up: the command Talk register 2, a string of 2 bytes, the mask
