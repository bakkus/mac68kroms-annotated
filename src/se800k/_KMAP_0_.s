; _KMAP_0_.s
; KMAP 0: the key code map
;
; The start of _KCHR_0_.s also tells about this file.

        ; The header of a heap block: $C0 = the tag, $8E + blkPad = the length with this header. The
        ; long after it is the relative handle.
        DC.L      $C000008E+blkPad,mpKMAP0
_KMAP_0_:
        ; Resource 'KMAP' 0: converts the key codes of the hardware to virtual key codes. KbdInstall
        ; gives it to all the keyboards, and KbdKeyIn reads it. Only 9 codes change. The table has
        ; no effect on the other codes. The modifier keys get the codes from $37 to $3E in sequence.
        ; FillRecord makes the modifier byte of an event from the bits of these codes in KeyMap.
        ; Doc: Inside Macintosh: Text, "Key-Map Resource". Apple: OS/Keyboard/Kbd.r:612-624, the
        ;      same table.
        DC.W      0                             ; keyboard type 0
        DC.W      0                             ; version
        DC.B      $00,$01,$02,$03,$04,$05,$06,$07,$08,$09,$0A,$0B,$0C,$0D,$0E,$0F ; $00 to $0F: no change
        DC.B      $10,$11,$12,$13,$14,$15,$16,$17,$18,$19,$1A,$1B,$1C,$1D,$1E,$1F ; $10 to $1F: no change
        DC.B      $20,$21,$22,$23,$24,$25,$26,$27,$28,$29,$2A,$2B,$2C,$2D,$2E,$2F ; $20 to $2F: no change
        DC.B      $30,$31,$32,$33,$34,$35,$3B,$37,$38,$39,$3A,$7B,$7C,$7D,$7E,$3F ; $36 is Control ($3B), and $3B-$3E are the arrows ($7B-$7E)
        DC.B      $40,$41,$42,$43,$44,$45,$46,$47,$48,$49,$4A,$4B,$4C,$4D,$4E,$4F ; $40 to $4F: no change
        DC.B      $50,$51,$52,$53,$54,$55,$56,$57,$58,$59,$5A,$5B,$5C,$5D,$5E,$5F ; $50 to $5F: no change
        DC.B      $60,$61,$62,$63,$64,$65,$66,$67,$68,$69,$6A,$6B,$6C,$6D,$6E,$6F ; $60 to $6F: no change
        DC.B      $70,$71,$72,$73,$74,$75,$76,$77,$78,$79,$7A,$3C,$3D,$3E,$36,$7F ; $7B-$7D are right Shift, right Option and right Control ($3C-$3E)
        DC.W      0                             ; the number of exceptions
        DCB.B     blkPad,0                      ; the block has a multiple of 4 bytes in some ROMs (Values.inc)
