; SlotExtras.s
; Free space with initials, routines for the Slot Manager, the declaration of slot 0
; $03F594-$040000
;
; These are the last 2.6 KB of the ROM, after the last resource. The initials of 19 persons fill the
; free space. Two parts of this space have a use: code for the Slot Manager, and the declaration of
; slot 0. Version 1 of this ROM does not have these two parts.
;
; CODE FOR THE SLOT MANAGER, $03F600-$03F736. Version 1 reads the cards with 24-bit addresses, and
; gets only the first 1 MB of each slot. Version 2 reads the declaration ROM at the end of the 16 MB
; of the slot, and this is only possible with 32-bit addresses. The Memory Manager operates with
; 24-bit addresses. Thus the Slot Manager must change the mode. There was not sufficient space
; between the routines of the Slot Manager for the new code. It is here, and the routines there keep
; their addresses. The code starts with 9 branches, one for each entry, and the callers use only
; these branches.
;
; Each call of _SlotManager with a good selector goes through SlotDispatch. It saves the address
; mode, calls the routine in 24-bit mode, and then sets the first mode again. The other routines are
; parts of the calls of the Slot Manager. Only GetDevBase is for OPEN of the Device Manager.
;
; THE DECLARATION OF SLOT 0, $03FF38-$040000. The last 200 bytes are the declaration ROM of the
; computer. SREADBYTE.s has the description of such a ROM. For a card on NuBus, the computer is
; slot 0, and a card can read here where the RAM and the ROM are. The Slot Manager of this ROM does
; not read this declaration.

        ; No code or data uses these bytes. The initials of 19 persons fill the free space of the
        ; ROM:
        ;     GWN CSL EHB DAF FJL JTC SAB EMT TAJ DAH MBK MGL JSP CRC RWH RDC BBM WRL SHF
        ; The SE has 13 of these groups in the same place. The introduction of Filler.s there gives
        ; the names. GWN can be George Norman: TFBDepVideoEqu.a has this name in line 6 and GWN in
        ; lines 29-34. MGL can be Mark Lentczner. A sound patch has this name (PatchPlusROM.a:1331),
        ; and a change of the sound traps has MGL (DispTable.a:222).
        ; SAB, TAJ, JSP and RWH are not known.
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBM'

;---------------------------------------------------------------------------------------------------
; JSlotTo32Bit                                                                              $03F600
;
; The first of 9 entries to the code below. The Slot Manager jumps to these entries, and the Device
; Manager to one of them.
;
; Version 1 of this ROM has only free space here. Its Slot Manager reads the declaration ROMs with
; 24-bit addresses, in the first 1 MB of each slot. Version 2 reads them at the end of the 16 MB of
; the slot, and this needs 32-bit addresses. The new code did not fit into the module. It is here,
; and each routine of the module keeps the address that it had.
;
; In:    none
; Out:   32-bit addresses: see SlotTo32Bit
; Uses:  none
; Name:  ours
;---------------------------------------------------------------------------------------------------
JSlotTo32Bit:
        BRA.W     SlotTo32Bit

;---------------------------------------------------------------------------------------------------
; JSlotTo24Bit                                                                              $03F604
;
; The entry of SlotTo24Bit, which nothing uses. JSlotDispatch comes after it.
;
; In:    none
; Out:   24-bit addresses: see SlotTo24Bit
; Uses:  none
; Name:  ours
;---------------------------------------------------------------------------------------------------
JSlotTo24Bit:
        BRA.W     SlotTo24Bit
JSlotDispatch:
        BRA.W     SlotDispatch                  ; for SLOTMANAGER

;---------------------------------------------------------------------------------------------------
; JSlotSetSInfo                                                                             $03F60C
;
; The entry for INITSDECLMGR. JSlotNewSRT comes after it.
;
; In:    see SetSInfo32
; Out:   as SetSInfo32
; Uses:  A3
; Name:  ours
;---------------------------------------------------------------------------------------------------
JSlotSetSInfo:
        BRA.W     SetSInfo32
JSlotNewSRT:
        BRA.W     NewSRTBlock                   ; for INITSRSRCTABLE

;---------------------------------------------------------------------------------------------------
; JSlotDrvrBlock                                                                            $03F614
;
; The entry for StatLoadDrvr.
;
; In:    see DrvrBlockPtr
; Out:   as DrvrBlockPtr
; Uses:  D0, A0, A3
; Name:  ours
;---------------------------------------------------------------------------------------------------
JSlotDrvrBlock:
        BRA.W     DrvrBlockPtr

;---------------------------------------------------------------------------------------------------
; JSlotDevBase                                                                              $03F618
;
; The entry for OPEN of the Device Manager. JSlotBigDevBase comes after it.
;
; In:    see GetDevBase
; Out:   as GetDevBase
; Uses:  D0, A0
; Name:  ours
;---------------------------------------------------------------------------------------------------
JSlotDevBase:
        BRA.W     GetDevBase
JSlotBigDevBase:
        BRA.W     BigDevBase                    ; for FindBigDevBase

;---------------------------------------------------------------------------------------------------
; JSlotReadSetup                                                                            $03F620
;
; The entry for SREADSTRUCT.
;
; In:    see ReadStructSetup
; Out:   as ReadStructSetup
; Uses:  D0, A1, A3
; Name:  ours
;---------------------------------------------------------------------------------------------------
JSlotReadSetup:
        BRA.W     ReadStructSetup

;---------------------------------------------------------------------------------------------------
; SlotTo32Bit                                                                               $03F624
;
; Sets 32-bit addresses, if they are not on now.
;
; In:    none
; Out:   MMU32bit     1. The condition codes are those of D0.L
; Uses:  none
; Name:  ours
;---------------------------------------------------------------------------------------------------
SlotTo32Bit:
        MOVE.L    D0,-(SP)
        MOVEQ     #1,D0
        CMP.B     MMU32bit,D0
        BEQ.S     SlotTo32Bit.done
        _SwapMMUMode
SlotTo32Bit.done:
        MOVE.L    (SP)+,D0
        RTS

;---------------------------------------------------------------------------------------------------
; SlotTo24Bit                                                                               $03F634
;
; Sets 24-bit addresses, if they are not on now. The other routines of this part come after it.
;
; In:    none
; Out:   MMU32bit     0. The condition codes are those of D0.L
; Uses:  none
; Name:  ours
;---------------------------------------------------------------------------------------------------
SlotTo24Bit:
        MOVE.L    D0,-(SP)
        MOVEQ     #0,D0
        CMP.B     MMU32bit,D0
        BEQ.S     SlotTo24Bit.done
        _SwapMMUMode
SlotTo24Bit.done:
        MOVE.L    (SP)+,D0
        RTS
SlotDispatch:
        ; SlotDispatch: the end of SLOTMANAGER. It calls the routine of a selector with 24-bit
        ; addresses, and then sets the mode of the caller again. In: A1 = the table of the routines,
        ; D0.W = 4 * the selector, A0 = the parameter block.
        MOVE.L    D3,-(SP)
        MOVE.B    MMU32bit,D3                   ; D3 = the mode of the caller
        BSR.S     SlotTo24Bit
        MOVE.L    D0,-(SP)                      ; _StripAddress works on D0
        MOVE.L    A0,D0
        _StripAddress                           ; A0 without its high byte: the routine can change to 32-bit addresses
        MOVEA.L   D0,A0
        MOVE.L    (SP)+,D0
        MOVEA.L   0(A1,D0.W),A1
        JSR       (A1)                          ; the routine: D0 = its result
        TST.B     D3                            ; the mode of the caller again
        BNE.S     SlotTo24Bit.to32
        BSR.W     SlotTo24Bit
        BRA.S     SlotTo24Bit.restored
SlotTo24Bit.to32:
        BSR.W     SlotTo32Bit
SlotTo24Bit.restored:
        MOVE.L    (SP)+,D3
        RTS
SetSInfo32:
        ; SetSInfo32: for INITSDECLMGR. In: A0 = the new block for the sInfo records. Out: A3 = the
        ;             block.
        MOVEA.L   A0,A3
        MOVE.L    A3,SInfoPtr
        BSR.W     SlotTo32Bit                   ; INITSDECLMGR reads the cards after this
        RTS
NewSRTBlock:
        ; NewSRTBlock: a part of INITSRSRCTABLE. It makes the Slot Resource Table with 24-bit
        ; addresses, because it calls the Memory Manager. In: D1 = the old table, or 0. D2.W = how
        ; many sResources there are. Out: A0 = the table.
        BSR.W     SlotTo24Bit
        TST.L     D1
        BLE.S     SlotTo24Bit.newTable          ; no old table
        MOVEA.L   D1,A0
        _DisposPtr
SlotTo24Bit.newTable:
        ADDI.W    #$1E,D2                       ; 29 more records, and one for the end mark
        MOVE.W    D2,D0
        MULU.W    #srtRecSize,D0
        _NewPtrSysClear
        BSR.W     SlotTo32Bit                   ; the condition codes are those of D0: the result of _NewPtr
        JMP       InitSRTFill.L
DrvrBlockPtr:
        ; DrvrBlockPtr: for StatLoadDrvr. SREADSTRUCT copies the driver with 32-bit addresses, and
        ; the high byte of a master pointer has flags. In: A0 = the handle, A1 = the parameter
        ; block. Out: A3 = the handle, A0 = the parameter block.
        MOVEA.L   A0,A3
        MOVEA.L   (A0),A0
        MOVE.L    A0,D0
        _StripAddress
        MOVE.L    D0,(A1)                       ; spResult = the address of the block, without the flags
        MOVEA.L   A1,A0
        RTS
GetDevBase:
        ; GetDevBase: for OPEN. It finds the address of a device for dCtlDevBase. The flag
        ;             f32BitMode in the entry sRsrcFlags selects the form of the address. In: A4 =
        ;             the parameter block, with spSlot and spId.
        ; Out: A0 = the parameter block, spResult = the address, D0 = 0 or an error. The condition
        ;      codes agree with D0.
        MOVEA.L   A4,A0
        MOVEQ     #sFindSRsrcPtr,D0
        _SlotManager
        BNE.S     SlotTo24Bit.gotBase
        MOVE.B    spId(A0),-(SP)
        MOVE.B    #sRsrcFlags,spId(A0)
        MOVEQ     #sReadWord,D0
        _SlotManager
        BNE.S     SlotTo24Bit.usual             ; no flags, or an error of the read: the usual form
        MOVE.W    spResult+2(A0),D0
        BTST      #f32BitMode,D0
        BEQ.S     SlotTo24Bit.usual
        MOVE.B    (SP)+,spId(A0)
        MOVEQ     #sFindBigDevBase,D0           ; $Fs000000 + the offset, or $s0000000 for majorBaseOS
        _SlotManager
        BRA.S     SlotTo24Bit.gotBase
SlotTo24Bit.usual:
        MOVE.B    (SP)+,spId(A0)
        MOVEQ     #sFindDevBase,D0              ; $Fss00000 + the offset, or $s0000000 for majorBaseOS
        _SlotManager
SlotTo24Bit.gotBase:
        RTS
ReadStructSetup:
        ; ReadStructSetup: for SREADSTRUCT. In: A0 = the parameter block, A5 = the buffer. Out: A1 =
        ; the first byte to read, A3 = the buffer without the high byte, because the copy uses
        ; 32-bit addresses.
        MOVEA.L   spSPointer(A0),A1
        MOVE.L    A5,D0
        _StripAddress
        MOVEA.L   D0,A3
        RTS
BigDevBase:
        ; BigDevBase: the code of FindBigDevBase. It uses the end of SFINDDEVBASE, which takes spId
        ;             from the stack.
        MOVE.B    spId(A0),-(SP)
        MOVEQ     #sFindSRsrcPtr,D0
        _SlotManager
        BEQ.S     SlotTo24Bit.gotList
        JMP       FindDevBaseFail.L
SlotTo24Bit.gotList:
        MOVE.B    #minorBaseOS,spId(A0)
        MOVEQ     #sReadLong,D0
        _SlotManager
        BEQ.S     SlotTo24Bit.minor
        MOVE.B    #majorBaseOS,spId(A0)
        MOVEQ     #sReadLong,D0
        _SlotManager
        BEQ.S     SlotTo24Bit.major
        JMP       FindDevBaseFail.L             ; an error, for example no such entry
SlotTo24Bit.major:
        JMP       FindDevBaseMajor.L            ; $s0000000 + the offset
SlotTo24Bit.minor:
        MOVEQ     #0,D1
        MOVE.B    spSlot(A0),D1
        ORI.B     #$F0,D1                       ; $Fs
        LSL.W     #8,D1
        SWAP      D1                            ; $Fs000000
        ADD.L     (A0),D1
        JMP       FindDevBaseSet.L
        ; Free space again, with the same 19 groups.
        DC.B      'ABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJTCSABEMTTAJDAHMBKMGLJSPCRCRWHRDCBBMWRLSHF'
        DC.B      'GWNCSLEHBDAFFJLJT'
        ; The declaration of slot 0: the main board describes itself, in the same form as the
        ; declaration ROM of a card. The Slot Manager of this ROM does not read it, because it knows
        ; only the slots $9 to $E. Other cards on NuBus see the ROM at $F0800000 to $F0FFFFFF
        ; (Designing Cards and Drivers, page 4-5), thus the format block is at the end of slot 0,
        ; where each card has it. Version 1 of this ROM has only free space here.
        ;
        ; An entry of a list has its ID in the high byte. The other 3 bytes are a value, or the
        ; offset from this entry to its data. The ID $FF ends the list.
        ;
        ; The directory of the sResources.
        DC.L      $0100000C                     ; ID 1, the board sResource: at $03FF44
        DC.L      $80000070                     ; ID $80, the processor: at $03FFAC
        DC.L      endOfList<<24
        ; The board sResource, at $03FF44.
        DC.L      sRsrcType<<24+$14             ; at $03FF58
        DC.L      sRsrcName<<24+$18             ; at $03FF60
        DC.L      boardId<<24+$10               ; a value: the ID of this board is $0010
        DC.L      vendorInfo<<24+$20            ; at $03FF70
        DC.L      endOfList<<24
        DC.W      catBoard,typBoard,0,0         ; its type
        DC.B      'Macintosh II',0,0,0,0
        ; The list vendorInfo, at $03FF70.
        DC.L      vendorId<<24+$10              ; at $03FF80
        DC.L      revLevel<<24+$1C              ; at $03FF90
        DC.L      Date<<24+$20                  ; at $03FF98
        DC.L      endOfList<<24
        DC.B      'Apple Computer',0,0
        DC.B      'Rev 1.2',0                   ; the revision level
        DC.B      'September 1, 1987',0,0,0
        ; The sResource of the processor, at $03FFAC. It tells a card where the RAM and the ROM are.
        DC.L      sRsrcType<<24+$14             ; at $03FFC0
        DC.L      sRsrcName<<24+$18             ; at $03FFC8
        DC.L      MajRAMSp<<24+$28              ; at $03FFDC
        DC.L      MinROMSp<<24+$2C              ; at $03FFE4
        DC.L      endOfList<<24
        DC.W      CatCPU,Typ68020,DrSwMacCPU,1  ; its type
        DC.B      'CPU_68020_\_MacII',0,0,0
        DC.L      $00000000,$3FFFFFFF           ; the first and the last address of the RAM on NuBus
        DC.L      $F0800000,$F0FFFFFF           ; the first and the last address of the ROM on NuBus
        ; The format block (FHeaderRec).
        DC.L      $00FFFF4C                     ; fhDirOffset: -$B4, to the directory at $03FF38
        DC.L      $000000C8                     ; fhLength: 200 bytes
        DC.L      $5701A76F                     ; fhCRC: correct for these bytes
        DC.B      romRevision                   ; fhROMRev
        DC.B      appleFormat                   ; fhFormat
        DC.L      testPattern                   ; fhTstPat
        DC.B      0                             ; fhReserved
        DC.B      $0F                           ; fhByteLanes: the ROM uses all 4 byte lanes
