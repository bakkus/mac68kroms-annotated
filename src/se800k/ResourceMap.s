; ResourceMap.s
; The map of the resources in ROM
; $01AF1C-$01B11A
;
; This table tells the Resource Manager which resources are in the ROM. Their data is in the files
; from _PACK_5_.s to _FONT_521_.s, in the same order as here. The header of the ROM has the offset
; of the table at ROMRsrcStart ($1A). ROZInit and ReDoMap in RMGR.s copy the map to RAM and give
; each resource a handle. In the Classic, the entry of bbmc 0 has no data: the code of NetBoot.s is
; at its address.
;
; After the System file is open, a usual _GetResource does not find these resources. The caller must
; set RomMapInsert before the call. The System file can also remove entries from the copy in RAM
; (RomOverRide). Then the resources of the System file take their place.

ROMResourceMap:
; The map of the resources in ROM. It has the form of the map at the end of a resource file. At
; startup, ReDoMap copies it to RAM, with the reference number 1. The Resource Manager then finds
; these resources in the same way as those of a file, if RomMapInsert is on.
;
; The map has 3 lists: the types, the resources of each type, and the names. The offsets are from
; the start of the map, or from the start of the list of types or names.
;
; An entry of a resource is 12 bytes: the ID, the offset of the name (-1 = no name), the attributes
; (1 byte), the offset of the data in the ROM (3 bytes), and 4 bytes for the handle. All resources
; have the attributes $58: resSysHeap, resLocked and resProtected. In a file, the offset is to a
; length and then the data. Here it is to the data. The 8 bytes before the data are a block header
; of the Memory Manager, and its second long gives the position of the master pointer. Thus a handle
; can point into the ROM.
        DC.W      28                            ; number of resources, and of their master pointers
        DC.W      rom.end-rom.map               ; size of the map
; The start of the map: 16 bytes as at the start of a resource file. They have no use here, because
; there is no such file.
rom.map:
        DC.L      $100                          ; offset of the data in the file
        DC.L      $21B1D                        ; offset of the map in the file
        DC.L      $21A1D                        ; size of the data
        DC.L      rom.end-rom.map               ; size of the map
        DC.L      0                             ; mNext: handle of the next map
        DC.W      2                             ; mRefNum: ReDoMap writes 1 here
        DC.W      $8000                         ; mAttr: mapReadOnly
        DC.W      rom.types-rom.map             ; offset of the list of types
        DC.W      rom.names-rom.map             ; offset of the list of names
; The types: the type, the number of its resources less 1, and the offset of its first resource.
rom.types:
        DC.W      13-1                          ; number of types less 1
        DC.L      'PACK'
        DC.W      3-1,rom.PACK-rom.types
        DC.L      'tcsl'
        DC.W      1-1,rom.tcsl-rom.types
        DC.L      'bbmc'
        DC.W      1-1,rom.bbmc-rom.types
        DC.L      'SERD'
        DC.W      1-1,rom.SERD-rom.types
        DC.L      'DRVR'
        DC.W      5-1,rom.DRVR-rom.types
        DC.L      'CDEF'
        DC.W      2-1,rom.CDEF-rom.types
        DC.L      'KCHR'
        DC.W      1-1,rom.KCHR-rom.types
        DC.L      'KMAP'
        DC.W      1-1,rom.KMAP-rom.types
        DC.L      'MBDF'
        DC.W      1-1,rom.MBDF-rom.types
        DC.L      'MDEF'
        DC.W      1-1,rom.MDEF-rom.types
        DC.L      'WDEF'
        DC.W      2-1,rom.WDEF-rom.types
        DC.L      'CURS'
        DC.W      4-1,rom.CURS-rom.types
        DC.L      'FONT'
        DC.W      5-1,rom.FONT-rom.types
; The resources: the ID, the name, the attributes with the offset of the data, and the handle.
; ReDoMap writes the handle in RAM.
rom.PACK:
        DC.W      5,-1                          ; PACK 5: the elementary functions
        DC.L      _PACK_5_+romResAttr,0
        DC.W      4,-1                          ; PACK 4: floating-point arithmetic
        DC.L      _PACK_4_+romResAttr,0
        DC.W      7,-1                          ; PACK 7: conversion of binary and decimal numbers
        DC.L      _PACK_7_+romResAttr,0
rom.tcsl:
        DC.W      0,-1                          ; tcsl 0: the slide show
        DC.L      _tcsl_0_+romResAttr,0
rom.bbmc:
        DC.W      0,-1                          ; bbmc 0: the pictures for tcsl. In the Classic, the code of InstallNetBoot is at this address
        DC.L      _bbmc_0_+romResAttr,0
rom.SERD:
        DC.W      0,-1                          ; SERD 0: installs the serial drivers
        DC.L      _SERD_0_+romResAttr,0
rom.DRVR:
        DC.W      10,rom.nATP-rom.names         ; DRVR 10: the AppleTalk driver .ATP
        DC.L      _DRVR_10_.ATP+romResAttr,0
        DC.W      9,rom.nMPP-rom.names          ; DRVR 9: the AppleTalk driver .MPP
        DC.L      _DRVR_9_.MPP+romResAttr,0
        DC.W      4,rom.nSony-rom.names         ; DRVR 4: the disk driver .Sony
        DC.L      _DRVR_4_.Sony+romResAttr,0
        DC.W      3,rom.nSound-rom.names        ; DRVR 3: the sound driver .Sound
        DC.L      _DRVR_3_.Sound+romResAttr,0
        DC.W      40,rom.nXPP-rom.names         ; DRVR 40: the AppleTalk driver .XPP
        DC.L      _DRVR_40_.XPP+romResAttr,0
rom.CDEF:
        DC.W      0,-1                          ; CDEF 0: buttons and check boxes
        DC.L      _CDEF_0_+romResAttr,0
        DC.W      1,-1                          ; CDEF 1: scroll bars
        DC.L      _CDEF_1_+romResAttr,0
rom.KCHR:
        DC.W      0,-1                          ; KCHR 0: the keyboard layout
        DC.L      _KCHR_0_+romResAttr,0
rom.KMAP:
        DC.W      0,-1                          ; KMAP 0: the key code map
        DC.L      _KMAP_0_+romResAttr,0
rom.MBDF:
        DC.W      0,-1                          ; MBDF 0: the menu bar
        DC.L      _MBDF_0_+romResAttr,0
rom.MDEF:
        DC.W      0,-1                          ; MDEF 0: the standard menu
        DC.L      _MDEF_0_+romResAttr,0
rom.WDEF:
        DC.W      1,-1                          ; WDEF 1: windows with round corners
        DC.L      _WDEF_1_+romResAttr,0
        DC.W      0,-1                          ; WDEF 0: standard windows
        DC.L      _WDEF_0_+romResAttr,0
rom.CURS:
        DC.W      4,-1                          ; CURS 4: the watch
        DC.L      _CURS_4_+romResAttr,0
        DC.W      1,-1                          ; CURS 1: the I-beam
        DC.L      _CURS_1_+romResAttr,0
        DC.W      3,-1                          ; CURS 3: the thick cross
        DC.L      _CURS_3_+romResAttr,0
        DC.W      2,-1                          ; CURS 2: the cross
        DC.L      _CURS_2_+romResAttr,0
rom.FONT:
        DC.W      12,-1                         ; FONT 12: Chicago 12
        DC.L      _FONT_12_+romResAttr,0
        DC.W      0,rom.nChicago-rom.names      ; FONT 0: only the name of family 0, Chicago
        DC.L      _FONT_0_Chicago+romResAttr,0
        DC.W      393,-1                        ; FONT 393: Geneva 9
        DC.L      _FONT_393_+romResAttr,0
        DC.W      396,-1                        ; FONT 396: Geneva 12
        DC.L      _FONT_396_+romResAttr,0
        DC.W      521,-1                        ; FONT 521: Monaco 9
        DC.L      _FONT_521_+romResAttr,0
; The names, each with a length byte.
rom.names:
rom.nATP:
        DC.B      4,'.ATP'
rom.nMPP:
        DC.B      4,'.MPP'
rom.nChicago:
        DC.B      7,'Chicago'
rom.nSony:
        DC.B      5,'.Sony'
rom.nSound:
        DC.B      6,'.Sound'
rom.nXPP:
        DC.B      4,'.XPP'
