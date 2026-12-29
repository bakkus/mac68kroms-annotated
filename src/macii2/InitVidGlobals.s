; InitVidGlobals.s
; Does nothing
; $0007E6-$0007E8
;
; This introduction is about the 12 files from InitVidGlobals.s to InitCrsrMgr.s.
;
; The Macintosh II has no circuit for a screen. A NuBus card has the memory of the screen, the video
; driver, and a ROM with data about the card. These files find a video card and write the data of
; its screen into the low-memory variables. They open the driver of the card, and make a GDevice for
; it. InitCrsrVars and InitCrsrMgr, the last 2 routines, prepare the cursor.
;
; NEW IDEAS. The Macintoshes before this one do not have these:
;
;     declaration ROM    the ROM on a card. It has a list of sResources.
;     sResource          the description of one function of a card: type, name and driver. For a
;                        screen it also has the video modes. A slot and an ID select it.
;     Slot Manager       the trap _SlotManager reads the declaration ROMs (SLOTMANAGER.s). D0
;                        selects the call, and A0 points to its parameter block, an spBlock.
;     video mode         a number of bits for each pixel. Mode $80 has 1 bit.
;     GDevice            the record of QuickDraw for one screen: its driver, its mode, its pixel map
;                        and its rectangle (BLOCKHEAD.s).
;
; THE MAIN SCREEN. InitIOMgr calls FROVIDEO, which uses the first good card:
;
;     1. The card that the user selected. Its slot and its ID come from the parameter RAM.
;     2. All video cards with the driver calls of Apple (drSwApple), from slot 0 up.
;     3. No card operates: a screen of 32 by 32 pixels in RAM. It is not possible to see it.
;
; Because of number 3, the Macintosh starts and operates without a video card. For each card,
; FROVIDEO calls 3 routines. After an error in one of them it tries the next card.
;
;     RDVIDPARAM      writes ScrnBase, ScreenRow, RowBits, ColLines and the resolution. After its
;                     call of _AttachVBL, the cursor moves at the vertical blank of this card.
;     OPENSDRVR       opens the driver of the card.
;     INITVIDDEFLT    makes the GDevice. It is TheGDevice, MainDevice and the first one of
;                     DeviceList, the list of all screens.
;
; RDVIDPARAM also calculates IconTLAddr, the address of a picture in the middle of the screen. Then
; it writes videoMagic into VideoInfoOK. CritErr draws only if this value is there.
;
; THE OTHER SCREENS. OPENSLOTS opens the drivers of all cards after the System file is open. For a
; video card without boot code it calls ADDVIDDEVICE. If the list has no GDevice for this driver,
; ADDVIDDEVICE puts a new one at the end. The next _InitGraf calls CHECKDEVICES. It gives each
; screen its mode, its colors and its position, from the resource 'scrn' 0 of the System file
; (CHECKDEVICES.s).
;
; THE VIDEO MODE. Each slot has a record of 8 bytes in the parameter RAM. Byte 2 is the mode that
; the user selected for the card. GETDEFVIDMODE makes sure that the card has this mode. If not, it
; uses mode $80 and writes this into the record.
;
; GAMMA. The brightness of a screen is not in proportion to the number of a color. A gamma table
; corrects this. INITDEFGAMMA gives the table 'gama' 0 of the ROM (_gama_0_StdGamma.s) to each video
; driver.

;---------------------------------------------------------------------------------------------------
; InitVidGlobals                                                                            $0007E6
;
; Does nothing. In the older machines it writes the address and the size of the screen into low
; memory. Here a card has the screen, and RDVIDPARAM does this work when FROVIDEO selects a card.
;
; Out:   none
; Uses:  none
;---------------------------------------------------------------------------------------------------
InitVidGlobals:
        RTS
