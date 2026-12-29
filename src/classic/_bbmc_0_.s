; _bbmc_0_.s
; bbmc 0: only the block header. The pictures of the SE are not in this ROM
; $01D91C-$01D924
;
; In the SE, resource 'bbmc' 0 has 4 pictures. The Classic does not have them, and NetBoot.s starts
; at the address of their data. These parts of the resource are in this ROM:
;
;     the block header of the resource, here, with the length that it has in the SE
;     its entry in ResourceMap.s, with the address $01D924
;     some bytes of the pictures, in BootGlue.s (OldPictures1) and ROMDisk2.s (OldPictures2)
;
; DoRomEntry ($00E70C) reads the relative handle in the header, and gives the entry its handle. Thus
; the handle of 'bbmc' 0 points to the code of InstallNetBoot. Only the program in _tcsl_0_.s reads
; the resource, and no code in this ROM starts it.

        ; The header of a heap block: $C0 = the tag, $01428A = the length with this header. The long
        ; after it is the relative handle: the offset of the master pointer in the zone.
        DC.L      $C001428A,$00000064
_bbmc_0_:
