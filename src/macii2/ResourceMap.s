; ResourceMap.s
; The map of the resources in ROM
; $027658-$027968
;
; This table tells the Resource Manager which resources are in the ROM. Their data is in the files
; from _clut_1_1BitStd.s to _snd_1_Brass_Horn.s, in the same order as here. The header of the ROM
; has the offset of the table at ROMRsrcStart ($1A). ROZInit and ReDoMap in RMGR.s copy the map to
; RAM and give each resource a handle.
;
; THE FORM. A word has the number of resources, 41, and the next word has the size of the map, $30C.
; Then comes the map, in the form of the map at the end of a resource file. It has a list of 18
; types, the 41 resources, and 15 names. The first 16 bytes have no use here. An entry of a resource
; has 12 bytes:
;
;     0     the ID
;     2     the offset of the name in the names, or -1
;     4     the attributes. All have $58: resSysHeap, resLocked and resProtected
;     5     the offset of the data in the ROM, 3 bytes. In a file, a length comes before the data
;     8     the handle. It is 0 here, and DoRomEntry writes it in RAM
;
; The 8 bytes before the data of each resource are a block header of the Memory Manager. Its second
; long gives the place of the master pointer in the zone of ROZInit, from $54 to $194. DoRomEntry
; writes the address of the data into this master pointer, thus the handle points into the ROM.
;
;     clut  1, 2, 4, 8, 127    _clut_1_1BitStd.s         KCHR  0         _KCHR_0_.s
;     gama  0                  _gama_0_StdGamma.s        KMAP  0         _KMAP_0_.s
;     mitq  0                  _mitq_0_.s                MBDF  0         _MBDF_0_.s
;     wctb  0                  _wctb_0_.s                MDEF  0         _MDEF_0_.s
;     cctb  0                  _cctb_0_.s                WDEF  1         _WDEF_1_.s
;     PACK  5, 4, 7            028438, 029508, 02A600    WDEF  0         _WDEF_0_.s
;     SERD  0                  _SERD_0_.s                CURS  4, 1, 3, 2     _CURS_4_.s
;     DRVR  10, 9, 4           02B478, 02C194, 02D724    FONT  7 resources    _FONT_0_Chicago.s
;     DRVR  3, 40              02F008, 02F470            NFNT  34, 3, 2       _NFNT_34_.s
;     CDEF  0, 1               02FE8C, 030354            snd   1         _snd_1_Brass_Horn.s
;
; FONT 0, 384 and 512 have only the names of the families Chicago, Geneva and Monaco. The fonts are
; FONT 12, 393, 396 and 521.
;
; After the System file is open, a usual _GetResource does not find these resources. The caller must
; set RomMapInsert before the call, or use _RGetResource. The System file can also remove entries
; from the copy in RAM (RomOverRide). Then the resources of the System file take their place.

        DC.B      $00,$29,$03,$0C,$00,$00,$01,$00,$00,$01,$7C,$6A,$00,$01,$7B,$6A
        DC.B      $00,$00,$03,$0C,$00,$00,$00,$00,$00,$02,$80,$00,$00,$1C,$02,$9A
        DC.B      $00,$11,$63,$6C,$75,$74,$00,$04,$00,$92,$67,$61,$6D,$61,$00,$00
        DC.B      $00,$CE,$6D,$69,$74,$71,$00,$00,$00,$DA,$77,$63,$74,$62,$00,$00
        DC.B      $00,$E6,$63,$63,$74,$62,$00,$00,$00,$F2,$50,$41,$43,$4B,$00,$02
        DC.B      $00,$FE,$53,$45,$52,$44,$00,$00,$01,$22,$44,$52,$56,$52,$00,$04
        DC.B      $01,$2E,$43,$44,$45,$46,$00,$01,$01,$6A,$4B,$43,$48,$52,$00,$00
        DC.B      $01,$82,$4B,$4D,$41,$50,$00,$00,$01,$8E,$4D,$42,$44,$46,$00,$00
        DC.B      $01,$9A,$4D,$44,$45,$46,$00,$00,$01,$A6,$57,$44,$45,$46,$00,$01
        DC.B      $01,$B2,$43,$55,$52,$53,$00,$03,$01,$CA,$46,$4F,$4E,$54,$00,$06
        DC.B      $01,$FA,$4E,$46,$4E,$54,$00,$02,$02,$4E,$73,$6E,$64,$20,$00,$00
        DC.B      $02,$72,$00,$01,$00,$00,$58,$02,$79,$70,$00,$00,$00,$00,$00,$02
        DC.B      $00,$08,$58,$02,$79,$90,$00,$00,$00,$00,$00,$04,$00,$10,$58,$02
        DC.B      $79,$C0,$00,$00,$00,$00,$00,$08,$00,$18,$58,$02,$7A,$50,$00,$00
        DC.B      $00,$00,$00,$7F,$00,$20,$58,$02,$82,$60,$00,$00,$00,$00,$00,$00
        DC.B      $00,$2C,$58,$02,$82,$B0,$00,$00,$00,$00,$00,$00,$FF,$FF,$58,$02
        DC.B      $83,$C4,$00,$00,$00,$00,$00,$00,$FF,$FF,$58,$02,$83,$D8,$00,$00
        DC.B      $00,$00,$00,$00,$FF,$FF,$58,$02,$84,$10,$00,$00,$00,$00,$00,$05
        DC.B      $FF,$FF,$58,$02,$84,$40,$00,$00,$00,$00,$00,$04,$FF,$FF,$58,$02
        DC.B      $95,$10,$00,$00,$00,$00,$00,$07,$FF,$FF,$58,$02,$A6,$08,$00,$00
        DC.B      $00,$00,$00,$00,$FF,$FF,$58,$02,$AB,$58,$00,$00,$00,$00,$00,$0A
        DC.B      $00,$35,$58,$02,$B4,$80,$00,$00,$00,$00,$00,$09,$00,$3A,$58,$02
        DC.B      $C1,$9C,$00,$00,$00,$00,$00,$04,$00,$60,$58,$02,$D7,$2C,$00,$00
        DC.B      $00,$00,$00,$03,$00,$66,$58,$02,$F0,$10,$00,$00,$00,$00,$00,$28
        DC.B      $00,$6D,$58,$02,$F4,$78,$00,$00,$00,$00,$00,$00,$FF,$FF,$58,$02
        DC.B      $FE,$94,$00,$00,$00,$00,$00,$01,$FF,$FF,$58,$03,$03,$5C,$00,$00
        DC.B      $00,$00,$00,$00,$FF,$FF,$58,$03,$09,$08,$00,$00,$00,$00,$00,$00
        DC.B      $FF,$FF,$58,$03,$0E,$7C,$00,$00,$00,$00,$00,$00,$FF,$FF,$58,$03
        DC.B      $0F,$0C,$00,$00,$00,$00,$00,$00,$FF,$FF,$58,$03,$1B,$20,$00,$00
        DC.B      $00,$00,$00,$01,$FF,$FF,$58,$03,$25,$5C,$00,$00,$00,$00,$00,$00
        DC.B      $FF,$FF,$58,$03,$2A,$5C,$00,$00,$00,$00,$00,$04,$FF,$FF,$58,$03
        DC.B      $32,$C4,$00,$00,$00,$00,$00,$01,$FF,$FF,$58,$03,$33,$10,$00,$00
        DC.B      $00,$00,$00,$03,$FF,$FF,$58,$03,$33,$5C,$00,$00,$00,$00,$00,$02
        DC.B      $FF,$FF,$58,$03,$33,$A8,$00,$00,$00,$00,$00,$00,$00,$3F,$58,$03
        DC.B      $33,$F4,$00,$00,$00,$00,$01,$89,$FF,$FF,$58,$03,$33,$FC,$00,$00
        DC.B      $00,$00,$01,$8C,$FF,$FF,$58,$03,$3E,$28,$00,$00,$00,$00,$02,$09
        DC.B      $FF,$FF,$58,$03,$4A,$98,$00,$00,$00,$00,$01,$80,$00,$47,$58,$03
        DC.B      $54,$44,$00,$00,$00,$00,$02,$00,$00,$4E,$58,$03,$54,$4C,$00,$00
        DC.B      $00,$00,$00,$0C,$FF,$FF,$58,$03,$54,$54,$00,$00,$00,$00,$00,$22
        DC.B      $FF,$FF,$58,$03,$62,$7C,$00,$00,$00,$00,$00,$03,$FF,$FF,$58,$03
        DC.B      $7B,$48,$00,$00,$00,$00,$00,$02,$FF,$FF,$58,$03,$C3,$AC,$00,$00
        DC.B      $00,$00,$00,$01,$00,$55,$58,$03,$EA,$C8,$00,$00,$00,$00,$07,$31
        DC.B      $42,$69,$74,$53,$74,$64,$07,$32,$42,$69,$74,$53,$74,$64,$07,$34 ; BitStd.2BitStd.4
        DC.B      $42,$69,$74,$53,$74,$64,$07,$38,$42,$69,$74,$53,$74,$64,$0B,$44 ; BitStd.8BitStd.D
        DC.B      $65,$66,$51,$44,$43,$6F,$6C,$6F,$72,$73,$08,$53,$74,$64,$47,$61 ; efQDColors.StdGa
        DC.B      $6D,$6D,$61,$04,$2E,$41,$54,$50,$04,$2E,$4D,$50,$50,$07,$43,$68 ; mma..ATP..MPP.Ch
        DC.B      $69,$63,$61,$67,$6F,$06,$47,$65,$6E,$65,$76,$61,$06,$4D,$6F,$6E ; icago.Geneva.Mon
        DC.B      $61,$63,$6F,$0A,$42,$72,$61,$73,$73,$20,$48,$6F,$72,$6E,$05,$2E ; aco.Brass Horn..
        DC.B      $53,$6F,$6E,$79,$06,$2E,$53,$6F,$75,$6E,$64,$04,$2E,$58,$50,$50 ; Sony..Sound..XPP
