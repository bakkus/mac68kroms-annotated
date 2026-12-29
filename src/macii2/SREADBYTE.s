; SREADBYTE.s
; Reads a byte from an entry of an sResource list
; $003BAA-$003BC6
;
; This introduction is about the 40 files from SREADBYTE.s to SLOTMANAGER.s.
;
; The Slot Manager finds the cards in the NuBus slots and reads their ROMs. Each card has a
; declaration ROM. It contains the data about the card: its name, its devices, its drivers and its
; start code. All calls go through one trap, _SlotManager, with a selector in D0. The start-up, the
; Device Manager and the code for the graphics devices (BLOCKHEAD.s) use this trap.
;
; SLOTS. The slots have the numbers $9 to $E. Slot s has the 16 MB of addresses from $Fs000000 to
; $FsFFFFFF, and the declaration ROM is at the end of them. Only a 32-bit address gets there. A read
; of an empty slot gives a bus error.
;
; BYTE LANES. NuBus has a width of 4 bytes, and each of these bytes is a byte lane. The low 2 bits
; of an address are the number of its lane. A declaration ROM can use 1 to 4 lanes. If it uses only
; one, it has a byte at one address in 4. Thus the next byte of the ROM is not always at the next
; address. An offset in the ROM counts only the bytes that are there. The call sCalcSPointer adds
; such an offset to an address. The call sCalcStep calculates the distances from byte to byte for a
; loop.
;
; FORMAT BLOCK. The last 20 bytes of the declaration ROM are the format block:
;
;     $00  fhDirOffset   offset from this field to the directory
;     $04  fhLength      how many bytes the declaration ROM has
;     $08  fhCRC         checksum of these bytes, without fhCRC itself
;     $0C  fhROMRev      revision, 9 or lower
;     $0D  fhFormat      1 = the format of Apple
;     $0E  fhTstPat      $5A932BC7, the sign that this is a format block
;     $12  fhReserved    0
;     $13  fhByteLanes   the lanes in bits 3-0, and their opposite in bits 7-4
;
; LISTS. An sResource is the data for one part of the card, for example a video device. It is a list
; with entries of 4 bytes: an ID, and a value of 24 bits. The IDs go up, and the ID $FF ends the
; list. The value is a small number, or the offset from the entry to its data. The directory is also
; a list. There, the ID is that of an sResource, and the offset goes to its list. The board
; sResource has the data for the full card. Each type of entry has its call:
;
;     sReadByte, sReadWord   the value is in the entry
;     sReadLong              a long
;     sGetCString            a string that ends with 0. The call copies it to a new block
;     sGetBlock              an sBlock: its size in a long, then the data. The call copies the data
;     sExec                  an sBlock with code. The call copies it to RAM and executes it
;     sFindStruct            one more list, or a structure. The call gives its address
;
; RECORDS IN RAM. SInfoPtr points to a block. Its first 16 bytes are for the bus errors. Then it has
; an sInfo record of 16 bytes for each slot:
;
;     $00  siDirPtr        address of the directory, 0 = no good declaration ROM
;     $04  siInitStatusA   0 = the card is good, or the error, for example smEmptySlot
;     $06  siInitStatusV   the result that the start code of the card gave
;     $08  siState         the last step of the start-up for this slot
;     $09  siCPUByteLanes  the byte lanes
;     $0A  siTopOfROM      the low byte of the last address of the declaration ROM
;     $0B  siStatusFlags   bit 0 = the ID of the board changed, or the slot has no good card
;     $0C  siTOConst       how many times to try a read
;
; The Slot Resource Table (SRsrcTblPtr) has a record of 20 bytes for each sResource of the good
; cards. The records are in the order of slot, ID and external device. A record has the type of the
; sResource, the address of its list and the reference number of its driver. The calls sNextSRsrc,
; sNextTypeSRsrc and sRsrcInfo use this table and do not read the card. The offsets are at
; INITSRSRCTABLE.
;
; PARAMETER BLOCK. A0 points to a block of 56 bytes, the SpBlock. The fields spSlot, spId and
; spExtDev select an sResource. A call that reads a list has the address of the list in spSPointer.
; Then spId is the ID of an entry in this list. The result is in spResult or spSPointer.
;
; HOW A CALL WORKS. SLOTMANAGER gets the address of the routine from a table in RAM (SDMJmpTblPtr).
; InitJmpTbl makes this table from the offsets in SDMJUMPTABLE. SlotDispatch in SlotExtras.s
; sets 24-bit addresses, calls the routine, and sets the mode of the caller again. The calls that
; read a card first go to a short routine that sets 32-bit addresses. These are SMACBOOT, and the
; routines with 32 in their names. INITSDECLMGR also sets 32-bit addresses. The routines call each
; other through the trap. Thus a patch in the table has an effect on these calls too.
;
; BUS ERRORS. While the code reads a card, the bus error vector points to SBUSERRPROC. This routine
; makes the processor do the read again. The field siTOConst has the maximum number of reads. It is
; 100, or a number from the board sResource. After the last bus error, the code continues at the
; address in smBusErrExit.
;
; START-UP. INITSLOTS calls STARTSDECLMGR, which has 5 steps:
;
;     1  InitJmpTbl       makes the table of the routines
;     2  initSDeclMgr     looks for a format block in each slot, does a test of it and of the
;                         checksum, and makes the sInfo records
;     3  sInitSRsrcTable  makes the Slot Resource Table
;     4  sInitPRAMRecs    compares the ID of each board with the parameter RAM, which has 8 bytes
;                         for each slot. For a different card, it writes the first values
;     5  sPrimaryInit     executes the start code (PrimaryInit) of each good card. If its result is
;                         negative, the card gets an error
;
; A bad card does not stop the start-up. Its error goes into siInitStatusA, and sNextSRsrc does not
; give its sResources. STARTSDECLMGR gives an error only if there is not sufficient memory.
; INITSLOTS then goes to CritErr.

;---------------------------------------------------------------------------------------------------
; SREADBYTE                                                                                 $003BAA
;
; Reads a byte from an entry of an sResource list. The byte is in the entry, in the low byte of its
; offset field.
;
; In:    A0           the parameter block (SpBlock)
;        spSPointer   the list
;        spId         the ID of the entry
; Out:   D0           0, or an error
;        spResult     the byte, in the last byte of this long. The 3 other bytes are not correct
; Uses:  D0
; Apple: OS/SlotMgr/SlotMgr.a:220-266 (ReadSlotByte)
; Doc:   Inside Macintosh V-444
;---------------------------------------------------------------------------------------------------
SREADBYTE:
        MOVE.L    spSPointer(A0),-(SP)          ; sOffsetData moves it to the entry
        CLR.B     spResult+3(A0)
        MOVEQ     #sOffsetData,D0
        _SlotManager
        BNE.S     SREADBYTE.done                ; an error, for example no such entry
        MOVE.B    spOffsetData+3(A0),spResult+3(A0)
        MOVEQ     #0,D0
SREADBYTE.done:
        MOVE.L    (SP)+,spSPointer(A0)          ; the list again
        RTS
