; GETDEVPIXMAP.s
; Fills in a pixel map for a video mode, with the data in the declaration ROM of the card
; $018FC0-$019142
;
; The start of BLOCKHEAD.s also tells about this file.
;
; FAULTS. GETDEVPIXMAP has faults.

;---------------------------------------------------------------------------------------------------
; GETDEVPIXMAP                                                                              $018FC0
;
; Fills in a pixel map for a video mode, with the data in the declaration ROM of the card. The card
; does not have to be in this mode. If the Slot Manager gives an error for the card, the mode or the
; entry mVidParams, the pixel map stays as it was. The caller does not get the error.
;
; The color table comes from the resource 'clut' whose ID is the number of bits for each pixel. A
; card with a fixed table has the table in its declaration ROM, but the code for it has 2 faults.
; sFindStruct moves spSPointer to the table. sGetBlock then uses this table as a list and looks for
; entry 2 in it. That gives an error, except if the table has the form of a list by chance. Thus
; such a card gets the standard 'clut' too. If sGetBlock finds an entry, the second fault has its
; effect: the size is the high word of the long spSize, thus 0. The color table then has ctSize -1
; and no entries. Apple's later source calls sReadPBSize and reads the long.
;
; In:    4(SP).L  the address for the type of the device: clutType, fixedType or directType
;        8(SP).L  the handle of the pixel map, which has a color table
;        12(SP).L  the video mode. Only its low byte counts
;        16(SP).W  the reference number of the driver
; Out:   none. The routine removes the arguments
; Uses:  D0-D2, A0, A1, and what ResErrProc changes
; Apple: QuickDraw/GDevice.a:608-830
;---------------------------------------------------------------------------------------------------
GETDEVPIXMAP:
        LINK.W    A6,#-$3A
        MOVEM.L   D3-D5/A2-A4,-(SP)
        MOVEA.L   gpmPixMap(A6),A0
        _HGetState
        MOVE.W    D0,gpmMapState(A6)
        _HLock
        MOVEA.L   (A0),A2                       ; A2 = the pixel map, field after field
        MOVE.W    gpmRefNum(A6),D0
        NOT.W     D0                            ; the reference number becomes the number in the unit table
        ASL.W     #2,D0                         ; 4 bytes for each driver
        MOVEA.L   UTableBase,A1
        MOVEA.L   0(A1,D0.W),A3                 ; A3 = the handle of the DCE
        MOVEA.L   (A3),A1                       ; A1 = the DCE
        LEA       gpmSlotBlock(A6),A0           ; A0 = the block for the Slot Manager
        MOVE.B    dCtlSlot(A1),spSlot(A0)
        MOVE.B    dCtlSlotId(A1),spId(A0)
        MOVE.B    dCtlExtDev(A1),spExtDev(A0)
        MOVEQ     #sRsrcInfo,D0                 ; spSPointer = the sResource list of the card
        _SlotManager                            ; its result goes to D0, and A1 stays
        BNE.W     GETDEVPIXMAP.BadSlot          ; no such card
        MOVE.L    dCtlDevBase(A1),D3            ; D3 = the address of the card
        ; Version 1 of this ROM has different code here. It reads the entry MinorBaseOS ($0A) of
        ; the card and calculates the 24-bit address from it. Version 2 uses the address in the DCE.
        ; The 20 bytes of zeros keep the code after them at the same address.
        BRA.S     GETDEVPIXMAP.mode
        DC.W      $0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000 ; not used
        DC.W      $0000,$0000                   ; not used
GETDEVPIXMAP.mode:
        MOVE.L    gpmMode(A6),D0
        MOVE.B    D0,spId(A0)                   ; the entry in the list has the number of the mode
        MOVEQ     #sFindStruct,D0               ; spSPointer = the list of this mode
        _SlotManager
        BNE.W     GETDEVPIXMAP.BadSlot          ; the card does not have this mode
        MOVEA.L   spSPointer(A0),A4             ; A4 = the list of the mode
        CLR.W     D4                            ; without an entry the type is 0, clutType
        MOVE.B    #mDevType,spId(A0)
        MOVEQ     #sReadWord,D0
        _SlotManager
        BNE.S     GETDEVPIXMAP.CLUT
        MOVE.W    spResult+2(A0),D4
GETDEVPIXMAP.CLUT:
        MOVEA.L   gpmDevType(A6),A1             ; if the read fails, the type is 0
        MOVE.W    D4,(A1)
        ; The entry mVidParams has almost the form of a pixel map. Copy it.
        MOVE.B    #mVidParams,spId(A0)
        MOVEQ     #sGetBlock,D0                 ; copies the entry to a new block
        _SlotManager
        BNE.W     GETDEVPIXMAP.BadSlot
        MOVEA.L   spResult(A0),A1               ; A1 = the block
        ADD.L     vpBaseOffset(A1),D3           ; from the start of the card to the pixels
        MOVE.L    D3,(A2)+                      ; pmBaseAddr
        MOVE.W    vpRowBytes(A1),D0
        ORI.W     #PMFlag,D0                    ; this is a pixel map, not a bitmap
        MOVE.W    D0,(A2)+                      ; pmRowBytes
        MOVE.L    vpBounds(A1),(A2)+            ; pmBounds: top and left
        MOVE.L    vpBounds+4(A1),(A2)+          ; bottom and right
        MOVE.W    vpVersion(A1),(A2)+           ; pmVersion
        CLR.W     (A2)+                         ; pmPackType: not packed
        CLR.L     (A2)+                         ; pmPackSize
        MOVE.L    vpHRes(A1),(A2)+              ; pmHRes
        MOVE.L    vpVRes(A1),(A2)+              ; pmVRes
        MOVE.W    vpPixelType(A1),(A2)+         ; pmPixelType
        MOVE.W    vpPixelSize(A1),D5            ; D5 = bits for each pixel
        MOVE.W    D5,(A2)+                      ; pmPixelSize
        MOVE.W    vpCmpCount(A1),(A2)+          ; pmCmpCount
        MOVE.W    vpCmpSize(A1),(A2)+           ; pmCmpSize
        MOVE.L    vpPlaneBytes(A1),(A2)+        ; pmPlaneBytes. A2 is now at pmTable
        MOVE.L    A1,spSPointer(A0)             ; release the block
        MOVEQ     #sDisposePtr,D0
        _SlotManager
        MOVE.L    A4,spSPointer(A0)             ; the list of the mode again
        ; Fill in the color table.
        CMPI.W    #fixedType,D4
        BEQ.S     GETDEVPIXMAP.GetFromSlot      ; the card has the table
        CMPI.W    #clutType,D4
        BNE.S     GETDEVPIXMAP.TableOK          ; a direct device: the table stays as it is
GETDEVPIXMAP.GetClut:
        CLR.L     -(SP)                         ; space for the result
        MOVE.W    D5,-(SP)                      ; the resource ID = bits for each pixel
        JSR       ([$1660.W,ZA0,ZA0.W])         ; _GetCTable, a new copy of the 'clut'
        MOVE.L    (SP)+,D0
        BEQ.S     GETDEVPIXMAP.TableOK          ; no such resource, or no memory
        MOVE.L    D0,-(SP)                      ; argument for _DisposCTable
        MOVE.L    D0,-(SP)                      ; from the new table
        MOVE.L    (A2),-(SP)                    ; to the table of the pixel map
        JSR       ([$1A14.W,ZA0,ZA0.W])         ; trap $AB05: COPYHANDLE
        JSR       ([$1690.W,ZA0,ZA0.W])         ; _DisposCTable
        BRA.S     GETDEVPIXMAP.TableOK
GETDEVPIXMAP.GetFromSlot:
        MOVE.B    #mTable,spId(A0)
        MOVEQ     #sFindStruct,D0               ; spSPointer = the table, not the list
        _SlotManager
        BNE.S     GETDEVPIXMAP.GetClut
        MOVEQ     #sGetBlock,D0                 ; fault: it looks for the entry mTable in the table itself
        _SlotManager
        BNE.S     GETDEVPIXMAP.GetClut          ; the usual way for a fixed device
        MOVEQ     #8,D0                         ; only the header of a color table
        MOVEA.L   (A2),A0
        JSR       RSETHSIZE(PC)
        CLR.L     -(SP)                         ; space for the result
        JSR       GETCTSEED(PC)                 ; a number that no other table has
        MOVEA.L   (A0),A1
        MOVE.L    (SP)+,(A1)+                   ; ctSeed
        CLR.W     (A1)+                         ; ctFlags
        LEA       gpmSlotBlock(A6),A0
        MOVEQ     #0,D0
        MOVE.W    spSize(A0),D0                 ; fault: the high word of a long
        MOVE.W    D0,D1
        LSR.W     #3,D1                         ; 8 bytes for each entry
        SUBQ.W    #1,D1                         ; ctSize is the number of entries - 1
        MOVE.W    D1,(A1)+
        MOVEA.L   spResult(A0),A0               ; from the block
        MOVEA.L   (A2),A1                       ; to the end of the color table
        JSR       ([$15BC.W,ZA0,ZA0.W])         ; _PtrAndHand
        LEA       gpmSlotBlock(A6),A0
        MOVE.L    spResult(A0),spSPointer(A0)   ; release the block
        MOVEQ     #sDisposePtr,D0
        _SlotManager
        MOVE.L    A4,spSPointer(A0)
GETDEVPIXMAP.TableOK:
        ADDQ.W    #4,A2                         ; after pmTable
        CLR.L     (A2)+                         ; pmReserved
        NOP                                     ; no effect. The assembler makes a NOP of a short branch to the next instruction
GETDEVPIXMAP.BadSlot:
        MOVEA.L   gpmPixMap(A6),A0              ; also the usual end
        MOVE.W    gpmMapState(A6),D0
        _HSetState
        MOVEM.L   (SP)+,D3-D5/A2-A4
        UNLK      A6
        RTD       #$E
        ; No branch or address of the ROM leads here. Apple's source has these 2 instructions too,
        ; with the name GoBadSlot: an exit for code with a pointer on the stack.
        ADDQ.W    #4,SP                         ; remove the pointer
        BRA.S     GETDEVPIXMAP.BadSlot
