; 03F920-Filler2.s
; Unused space: the initials of the ROM team, repeated, and the date of the ROM
; $03F920-$040000
;
; This is the second area with initials, up to the end of the first 256 KB. The ROM disk is after
; it. 03CBA8-Filler.s tells about the initials.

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
        DC.B      'SWC GMR GGD'
; A date, with the number of its characters before it.
        DC.B      17,'Fri, Mar 23, 1990'
        DC.B      $10,$18,$14                   ; not known. Possibly a time: 10:18:14, or 16:24:20 as binary numbers
