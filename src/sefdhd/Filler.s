; Filler.s
; Unused space: the initials of the ROM team, repeated
; $03CBA8-$03D000
;
; This is the first of 2 unused areas in the ROM of the SE FDHD. The second part of the disk
; driver (SonyDriver2.s) is between them. The SE has one area here, up to the end of its ROM, with
; the initials of 16 persons.

; 3 groups of initials fill it again and again. Persons with these initials in Apple's source:
;     SWC  Steve Christensen      Drivers/Sony/SonyMFM.a:6 has the name, and
;                                 Drivers/Sony/Sony.a:125 names the person for this work.
;     GGD  Gary G. Davidian       Drivers/EDisk/EDiskDriver.a:6 has the name.
;     JSP  not known              Change notes of 1986 and 1987 have these initials, for example
;                                 OS/DispTable.a:211 (the trap SwapMMUMode) and
;                                 Patches/PatchSEROM.a:255 (the patches of the disk driver).
; The same initials and LAK are at the end of the jump table of the disk driver ($036C14).
        DC.B      'SWC JSP GGD SWC JSP GGD SWC JSP GGD SWC JSP GGD '
        DC.B      'SWC JSP GGD SWC JSP GGD SWC JSP GGD SWC JSP GGD '
        DC.B      'SWC JSP GGD SWC JSP GGD SWC JSP GGD SWC JSP GGD '
        DC.B      'SWC JSP GGD SWC JSP GGD SWC JSP GGD SWC JSP GGD '
        DC.B      'SWC JSP GGD SWC JSP GGD SWC JSP GGD SWC JSP GGD '
        DC.B      'SWC JSP GGD SWC JSP GGD SWC JSP GGD SWC JSP GGD '
        DC.B      'SWC JSP GGD SWC JSP GGD SWC JSP GGD SWC JSP GGD '
        DC.B      'SWC JSP GGD SWC JSP GGD SWC JSP GGD SWC JSP GGD '
        DC.B      'SWC JSP GGD SWC JSP GGD SWC JSP GGD SWC JSP GGD '
        DC.B      'SWC JSP GGD SWC JSP GGD SWC JSP GGD SWC JSP GGD '
        DC.B      'SWC JSP GGD SWC JSP GGD SWC JSP GGD SWC JSP GGD '
        DC.B      'SWC JSP GGD SWC JSP GGD SWC JSP GGD SWC JSP GGD '
        DC.B      'SWC JSP GGD SWC JSP GGD SWC JSP GGD SWC JSP GGD '
        DC.B      'SWC JSP GGD SWC JSP GGD SWC JSP GGD SWC JSP GGD '
        DC.B      'SWC JSP GGD SWC JSP GGD SWC JSP GGD SWC JSP GGD '
        DC.B      'SWC JSP GGD SWC JSP GGD SWC JSP GGD SWC JSP GGD '
        DC.B      'SWC JSP GGD SWC JSP GGD SWC JSP GGD SWC JSP GGD '
        DC.B      'SWC JSP GGD SWC JSP GGD SWC JSP GGD SWC JSP GGD '
        DC.B      'SWC JSP GGD SWC JSP GGD SWC JSP GGD SWC JSP GGD '
        DC.B      'SWC JSP GGD SWC JSP GGD SWC JSP GGD SWC JSP GGD '
        DC.B      'SWC JSP GGD SWC JSP GGD SWC JSP GGD SWC JSP GGD '
        DC.B      'SWC JSP GGD SWC JSP GGD SWC JSP GGD SWC JSP GGD '
        DC.B      'SWC JSP GGD SWC JSP GGD SWC JSP GGD SWC JSP GGD '
        DC.B      'SWC JSP '
