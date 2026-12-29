; SMACBOOT.s
; Calls of the Slot Manager that use a different address mode
; $00408E-$0040FC
;
; The start of SREADBYTE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SMACBOOT                                                                                  $00408E
;
; SGETCSTRING for the callers of _SlotManager: 32-bit addresses first. The name is that of a
; different routine. In version 1 of this ROM, sMacBoot was in this place. Version 2 has no
; sMacBoot, and 6 short routines are in its space.
;
; SLOTMANAGER starts each call with 24-bit addresses. A declaration ROM is at the end of the 16 MB
; of its slot, and only a 32-bit address can get there. Thus each call that reads a card directly
; goes through one of these routines. INITSDECLMGR is different: it gets 32-bit addresses from
; SetSInfo32.
;
; In:    A0           the parameter block (SpBlock)
; Out:   as SGETCSTRING
; Uses:  D0-D2, A1
;---------------------------------------------------------------------------------------------------
SMACBOOT:
        JSR       JSlotTo32Bit.L                ; 32-bit addresses. SLOTMANAGER sets the old mode again at the end
        JMP       SGETCSTRING(PC)

;---------------------------------------------------------------------------------------------------
; ReadStruct32                                                                              $004098
;
; SREADSTRUCT for the callers of _SlotManager: 32-bit addresses first. See SMACBOOT.
;
; In:    A0           the parameter block (SpBlock)
; Out:   as SREADSTRUCT
; Uses:  D0-D2, A1
; Name:  ours
;---------------------------------------------------------------------------------------------------
ReadStruct32:
        JSR       JSlotTo32Bit.L
        JMP       SREADSTRUCT(PC)

;---------------------------------------------------------------------------------------------------
; OffsetData32                                                                              $0040A2
;
; SOFFSETDATA for the callers of _SlotManager: 32-bit addresses first. See SMACBOOT.
;
; In:    A0           the parameter block (SpBlock)
; Out:   as SOFFSETDATA
; Uses:  D0-D2, A1
; Name:  ours
;---------------------------------------------------------------------------------------------------
OffsetData32:
        JSR       JSlotTo32Bit.L
        JMP       SOFFSETDATA(PC)

;---------------------------------------------------------------------------------------------------
; ReadPBSize32                                                                              $0040AC
;
; SREADPBSIZE for the callers of _SlotManager: 32-bit addresses first. See SMACBOOT.
;
; In:    A0           the parameter block (SpBlock)
; Out:   as SREADPBSIZE
; Uses:  D0-D2, A1
; Name:  ours
;---------------------------------------------------------------------------------------------------
ReadPBSize32:
        JSR       JSlotTo32Bit.L
        JMP       SREADPBSIZE(PC)

;---------------------------------------------------------------------------------------------------
; InitSRT32                                                                                 $0040B6
;
; INITSRSRCTABLE for the callers of _SlotManager: 32-bit addresses first. See SMACBOOT.
;
; In:    A0           the parameter block (SpBlock)
; Out:   as INITSRSRCTABLE
; Uses:  D0-D2, A1
; Name:  ours
;---------------------------------------------------------------------------------------------------
InitSRT32:
        JSR       JSlotTo32Bit.L
        JMP       INITSRSRCTABLE(PC)

;---------------------------------------------------------------------------------------------------
; FindBigDevBase                                                                            $0040C0
;
; The call sFindBigDevBase. As SFINDDEVBASE, but the address for an entry minorBaseOS is $Fs000000 +
; the offset. It is a 32-bit address, and it can be in all 16 MB of the slot. Version 1 of this ROM
; does not have this call.
;
; In:    A0           the parameter block (SpBlock)
;        spSlot, spId the sResource
; Out:   D0           0, or an error
;        spResult     the address of the device, 0 after an error
; Uses:  D0-D2
; Name:  ours, from the name of the call (SlotEqu.a:210)
; Doc:   Inside Macintosh: Devices, SFindBigDevBase
;---------------------------------------------------------------------------------------------------
FindBigDevBase:
        JMP       JSlotBigDevBase.L
        DCB.W     27,0                          ; no code: the remaining space of the old sMacBoot
