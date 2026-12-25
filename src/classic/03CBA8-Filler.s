; 03CBA8-Filler.s
; Unused space: the initials of the ROM team, repeated
; $03CBA8-$03D000
;
; This is the first of 2 areas with initials in the first 256 KB. Between them are the second part
; of the disk driver and the new code from 03E000-Screen.s to 03F65A-XOPatches.s.

; 3 groups of initials fill it again and again: SWC, GMR and GGD. A list in the source of Apple has
; 2 of them with names (SuperMarioSources/Names:27 and 69). GMR is Gary M Rensberger. SWC is Steve W
; Christensen. The name for GGD is Gary G. Davidian (Drivers/EDisk/EDiskDriver.a:6). The ROM disk
; has folders with the names of the 2 persons Gary (040000-ROMDisk.s).
        DC.B      'SWC GMR GGD SWC GMR GGD SWC GMR GGD SWC GMR GGD '
        DC.B      'SWC GMR GGD SWC GMR GGD SWC GMR GGD SWC GMR GGD '
        DC.B      'SWC GMR GGD SWC GMR GGD SWC GMR GGD SWC GMR GGD '
        DC.B      'SWC GMR GGD SWC GMR GGD SWC GMR GGD SWC GMR GGD '
        DC.B      'SWC GMR GGD SWC GMR GGD SWC GMR GGD SWC GMR GGD '
        DC.B      'SWC GMR GGD SWC GMR GGD SWC GMR GGD SWC GMR GGD '
        DC.B      'SWC GMR GGD SWC GMR GGD SWC GMR GGD SWC GMR GGD '
        DC.B      'SWC GMR GGD SWC GMR GGD SWC GMR GGD SWC GMR GGD '
        DC.B      'SWC GMR GGD SWC GMR GGD SWC GMR GGD SWC GMR GGD '
        DC.B      'SWC GMR GGD SWC GMR GGD SWC GMR GGD SWC GMR GGD '
        DC.B      'SWC GMR GGD SWC GMR GGD SWC GMR GGD SWC GMR GGD '
        DC.B      'SWC GMR GGD SWC GMR GGD SWC GMR GGD SWC GMR GGD '
        DC.B      'SWC GMR GGD SWC GMR GGD SWC GMR GGD SWC GMR GGD '
        DC.B      'SWC GMR GGD SWC GMR GGD SWC GMR GGD SWC GMR GGD '
        DC.B      'SWC GMR GGD SWC GMR GGD SWC GMR GGD SWC GMR GGD '
        DC.B      'SWC GMR GGD SWC GMR GGD SWC GMR GGD SWC GMR GGD '
        DC.B      'SWC GMR GGD SWC GMR GGD SWC GMR GGD SWC GMR GGD '
        DC.B      'SWC GMR GGD SWC GMR GGD SWC GMR GGD SWC GMR GGD '
        DC.B      'SWC GMR GGD SWC GMR GGD SWC GMR GGD SWC GMR GGD '
        DC.B      'SWC GMR GGD SWC GMR GGD SWC GMR GGD SWC GMR GGD '
        DC.B      'SWC GMR GGD SWC GMR GGD SWC GMR GGD SWC GMR GGD '
        DC.B      'SWC GMR GGD SWC GMR GGD SWC GMR GGD SWC GMR GGD '
        DC.B      'SWC GMR GGD SWC GMR GGD SWC GMR GGD SWC GMR GGD '
        DC.B      'SWC GMR '
