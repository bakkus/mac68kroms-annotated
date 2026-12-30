; ResourceMap.s
; The map of the resources in ROM
; $027250-$0274C0
;
; This table tells the Resource Manager which resources are in the ROM. It has 34 resources of 14
; types. Their data is in the files from _PACK_5_.s to _EASE_0_.s, in the same order as here. The
; header of the ROM has the offset of the table at ROMRsrcStart ($1A). ROZInit and ReDoMap in RMGR.s
; copy the map to RAM and give each resource a handle. The data stays in the ROM.
;
; After the System file is open, a usual _GetResource does not find these resources. The caller must
; set RomMapInsert before the call, or use _RGetResource. The System file can also remove entries
; from the copy in RAM (RomOverRide). Then the resources of the System file take their place.

        ; The map of the resources in the ROM, in the form of the map at the end of a resource file.
        ; At the start, ReDoMap copies it to RAM and gives each resource a handle. The 8 bytes
        ; before the data of a resource are a block header of the Memory Manager. An entry of a
        ; resource is 12 bytes: the ID, the offset of the name (-1 = no name), the attributes $58
        ; (resSysHeap, resLocked, resProtected) with the offset of the data in the ROM, and 4 bytes
        ; for the handle.
        DC.W      34                            ; number of resources, and of their master pointers
        DC.W      $26C                          ; size of the map
        DC.L      $100                          ; offset of the data in the file. The first 16 bytes have no use here
        DC.L      $11B92                        ; offset of the map in the file
        DC.L      $11A92                        ; size of the data
        DC.L      $26A                          ; size of the map
        DC.L      0                             ; mNext: handle of the next map
        DC.W      2                             ; mRefNum: ReDoMap writes 1 here
        DC.W      $8000                         ; mAttr: mapReadOnly
        DC.W      $1C                           ; offset of the list of types, from $027254
        DC.W      $226                          ; offset of the list of names, from $027254
        DC.W      14-1                          ; number of types less 1. A type has its name, the number of its resources less 1, and the offset of its first entry
        DC.L      'PACK'
        DC.W      3-1,$72                       ; 3 resources
        DC.L      'DRVR'
        DC.W      6-1,$96                       ; 6 resources
        DC.L      'SERD'
        DC.W      1-1,$DE                       ; 1 resource
        DC.L      'CDEF'
        DC.W      2-1,$EA                       ; 2 resources
        DC.L      'KCHR'
        DC.W      1-1,$102                      ; 1 resource
        DC.L      'KMAP'
        DC.W      2-1,$10E                      ; 2 resources
        DC.L      'KCAP'
        DC.W      2-1,$126                      ; 2 resources
        DC.L      'MBDF'
        DC.W      1-1,$13E                      ; 1 resource
        DC.L      'MDEF'
        DC.W      1-1,$14A                      ; 1 resource
        DC.L      'WDEF'
        DC.W      2-1,$156                      ; 2 resources
        DC.L      'CURS'
        DC.W      4-1,$16E                      ; 4 resources
        DC.L      'FONT'
        DC.W      7-1,$19E                      ; 7 resources
        DC.L      'snd '
        DC.W      1-1,$1F2                      ; 1 resource
        DC.L      'EASE'
        DC.W      1-1,$1FE                      ; 1 resource
        DC.W      5,-1                          ; PACK 5: the elementary functions
        DC.L      $580274C8,0                   ; _PACK_5_.s
        DC.W      4,-1                          ; PACK 4: floating-point arithmetic
        DC.L      $5802851C,0                   ; _PACK_4_.s
        DC.W      7,-1                          ; PACK 7: conversion of binary and decimal numbers
        DC.L      $580296DC,0                   ; _PACK_7_.s
        DC.W      48,0                          ; DRVR 48: .EDisk
        DC.L      $58029C2C,0                   ; _DRVR_48_.EDisk.s
        DC.W      10,7                          ; DRVR 10: .ATP
        DC.L      $5802A944,0                   ; _DRVR_10_.ATP.s
        DC.W      9,12                          ; DRVR 9: .MPP
        DC.L      $5802B610,0                   ; _DRVR_9_.MPP.s
        DC.W      4,50                          ; DRVR 4: .Sony
        DC.L      $5802CC94,0                   ; _DRVR_4_.Sony.s
        DC.W      3,56                          ; DRVR 3: .Sound
        DC.L      $5802FD04,0                   ; _DRVR_3_.Sound.s
        DC.W      40,63                         ; DRVR 40: .XPP
        DC.L      $58030260,0                   ; _DRVR_40_.XPP.s
        DC.W      0,-1                          ; SERD 0: the serial drivers
        DC.L      $58030C7C,0                   ; _SERD_0_.s
        DC.W      0,-1                          ; CDEF 0: buttons, check boxes and radio buttons
        DC.L      $58031634,0                   ; _CDEF_0_.s
        DC.W      1,-1                          ; CDEF 1: scroll bars
        DC.L      $58031B2C,0                   ; _CDEF_1_.s
        DC.W      0,-1                          ; KCHR 0
        DC.L      $580320FC,0                   ; _KCHR_0_.s
        DC.W      0,-1                          ; KMAP 0
        DC.L      $58032694,0                   ; _KMAP_0_.s
        DC.W      2,-1                          ; KMAP 2
        DC.L      $58032724,0                   ; _KMAP_2_.s
        DC.W      6,-1                          ; KCAP 6
        DC.L      $580327BC,0                   ; _KCAP_6_.s
        DC.W      7,-1                          ; KCAP 7
        DC.L      $580329F4,0                   ; _KCAP_7_.s
        DC.W      0,-1                          ; MBDF 0: the menu bar
        DC.L      $58032C38,0                   ; _MBDF_0_.s
        DC.W      0,-1                          ; MDEF 0: the usual menus
        DC.L      $580339F8,0                   ; _MDEF_0_.s
        DC.W      1,-1                          ; WDEF 1: windows with round corners
        DC.L      $58034800,0                   ; _WDEF_1_.s
        DC.W      0,-1                          ; WDEF 0: the usual windows
        DC.L      $58034D00,0                   ; _WDEF_0_.s
        DC.W      4,-1                          ; CURS 4: the watch
        DC.L      $58035568,0                   ; _CURS_4_.s
        DC.W      1,-1                          ; CURS 1: the I-beam
        DC.L      $580355B4,0                   ; _CURS_1_.s
        DC.W      3,-1                          ; CURS 3: the thick cross
        DC.L      $58035600,0                   ; _CURS_3_.s
        DC.W      2,-1                          ; CURS 2: the cross
        DC.L      $5803564C,0                   ; _CURS_2_.s
        DC.W      0,17                          ; FONT 0: only the name of family 0, Chicago
        DC.L      $58035698,0                   ; _FONT_0_Chicago.s
        DC.W      393,-1                        ; FONT 393: Geneva 9
        DC.L      $580356A0,0                   ; _FONT_393_.s
        DC.W      396,-1                        ; FONT 396: Geneva 12
        DC.L      $580360CC,0                   ; _FONT_396_.s
        DC.W      521,-1                        ; FONT 521: Monaco 9
        DC.L      $58036D3C,0                   ; _FONT_521_.s
        DC.W      384,25                        ; FONT 384: only the name of family 3, Geneva
        DC.L      $580376E8,0                   ; _FONT_384_Geneva.s
        DC.W      512,32                        ; FONT 512: only the name of family 4, Monaco
        DC.L      $580376F0,0                   ; _FONT_512_Monaco.s
        DC.W      12,-1                         ; FONT 12: Chicago 12
        DC.L      $580376F8,0                   ; _FONT_12_.s
        DC.W      1,39                          ; snd  1: Brass Horn
        DC.L      $58038520,0                   ; _snd_1_Brass_Horn.s
        DC.W      0,-1                          ; EASE 0
        DC.L      $58038FF4,0                   ; _EASE_0_.s
        ; The names, each with a length byte.
        DC.B      6,'.EDisk'
        DC.B      4,'.ATP'
        DC.B      4,'.MPP'
        DC.B      7,'Chicago'
        DC.B      6,'Geneva'
        DC.B      6,'Monaco'
        DC.B      10,'Brass Horn'
        DC.B      5,'.Sony'
        DC.B      6,'.Sound'
        DC.B      4,'.XPP'
        DC.B      $FF,$E0                       ; not used: makes the length a multiple of 4
