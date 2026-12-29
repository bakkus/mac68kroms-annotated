; _gama_0_StdGamma.s
; gama 0: the standard gamma table
; $0282A8-$0283BC
;
; The start of _clut_1_1BitStd.s also tells about this file.

        DC.L      $C0000114,$0000007C
_gama_0_StdGamma:
        DC.W      0                             ; gVersion
        DC.W      0                             ; gType
        DC.W      0                             ; gFormulaSize: no other data before the levels
        DC.W      1                             ; gChanCnt: 1 table for red, green and blue
        DC.W      256                           ; gDataCnt: the number of levels
        DC.W      8                             ; gDataWidth: the bits of a level
        ; The new level for each of the levels 0 to $FF.
        DC.B      $00,$05,$09,$0B,$0E,$10,$13,$15,$17,$19,$1B,$1D,$1E,$20,$22,$24 ; $00 to $0F
        DC.B      $25,$27,$28,$2A,$2C,$2D,$2F,$30,$31,$33,$34,$36,$37,$38,$3A,$3B ; $10 to $1F
        DC.B      $3C,$3E,$3F,$40,$42,$43,$44,$45,$47,$48,$49,$4A,$4B,$4D,$4E,$4F ; $20 to $2F
        DC.B      $50,$51,$52,$54,$55,$56,$57,$58,$59,$5A,$5B,$5C,$5E,$5F,$60,$61 ; $30 to $3F
        DC.B      $62,$63,$64,$65,$66,$67,$68,$69,$6A,$6B,$6C,$6D,$6E,$6F,$70,$71 ; $40 to $4F
        DC.B      $72,$73,$74,$75,$76,$77,$78,$79,$7A,$7B,$7C,$7D,$7E,$7F,$80,$81 ; $50 to $5F
        DC.B      $81,$82,$83,$84,$85,$86,$87,$88,$89,$8A,$8B,$8C,$8C,$8D,$8E,$8F ; $60 to $6F
        DC.B      $90,$91,$92,$93,$94,$95,$95,$96,$97,$98,$99,$9A,$9B,$9B,$9C,$9D ; $70 to $7F
        DC.B      $9E,$9F,$A0,$A1,$A1,$A2,$A3,$A4,$A5,$A6,$A6,$A7,$A8,$A9,$AA,$AB ; $80 to $8F
        DC.B      $AB,$AC,$AD,$AE,$AF,$B0,$B0,$B1,$B2,$B3,$B4,$B4,$B5,$B6,$B7,$B8 ; $90 to $9F
        DC.B      $B8,$B9,$BA,$BB,$BC,$BC,$BD,$BE,$BF,$C0,$C0,$C1,$C2,$C3,$C3,$C4 ; $A0 to $AF
        DC.B      $C5,$C6,$C7,$C7,$C8,$C9,$CA,$CA,$CB,$CC,$CD,$CD,$CE,$CF,$D0,$D0 ; $B0 to $BF
        DC.B      $D1,$D2,$D3,$D3,$D4,$D5,$D6,$D6,$D7,$D8,$D9,$D9,$DA,$DB,$DC,$DC ; $C0 to $CF
        DC.B      $DD,$DE,$DF,$DF,$E0,$E1,$E1,$E2,$E3,$E4,$E4,$E5,$E6,$E7,$E7,$E8 ; $D0 to $DF
        DC.B      $E9,$E9,$EA,$EB,$EC,$EC,$ED,$EE,$EE,$EF,$F0,$F1,$F1,$F2,$F3,$F3 ; $E0 to $EF
        DC.B      $F4,$F5,$F5,$F6,$F7,$F8,$F8,$F9,$FA,$FA,$FB,$FC,$FC,$FD,$FE,$FF ; $F0 to $FF
