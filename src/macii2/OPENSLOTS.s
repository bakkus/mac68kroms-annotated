; OPENSLOTS.s
; Opens the drivers of all cards
; $001370-$001408
;
; The start of GNEFilter.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; OPENSLOTS                                                                                 $001370
;
; Opens the drivers of all cards. It looks at each sResource of each slot. A card can prevent this
; with a flag, or have its own boot code. If not, a video card with drSwApple gets a GDevice.
;
; Out:   none
; Uses:  none
; Apple: OS/StartMgr/StartBoot.a:744-817
;---------------------------------------------------------------------------------------------------
OPENSLOTS:
        MOVEM.L   D0-D4/A0-A1,-(SP)
        SUBA.W    #$32,SP                       ; space for the parameter block of _Open
        MOVEA.L   SP,A1
        CLR.B     ioPermssn(A1)                 ; 0: no request for read or write
        SUBA.W    #$38,SP                       ; space for the Slot Manager block (spBlock)
        MOVEA.L   SP,A0
        CLR.B     spSlot(A0)                    ; start at slot 0
        CLR.B     spExtDev(A0)
        CLR.B     D3                            ; D3 = the ID of the last sResource
OPENSLOTS.Repeat:
        MOVE.B    D3,spId(A0)
        MOVEQ     #sNextSRsrc,D0
        _SlotManager
        BNE.S     OPENSLOTS.done                ; no more sResources
        MOVE.B    spId(A0),D3
        MOVE.L    spSPointer(A0),D4             ; D4 = the address of its list
        MOVE.B    #sRsrcFlags,spId(A0)
        MOVEQ     #sReadWord,D0
        _SlotManager
        BNE.S     OPENSLOTS.open                ; no flags: open the driver
        MOVE.W    spResult+2(A0),D0
        BTST      #fOpenAtStart,D0
        BEQ.S     OPENSLOTS.Repeat              ; the card does not want a driver at the start
OPENSLOTS.open:
        MOVE.B    #sRsrcBootRec,spId(A0)        ; is there boot code?
        MOVEQ     #sFindStruct,D0
        _SlotManager
        BNE.S     OPENSLOTS.noBootCode          ; no
        MOVE.B    D3,spId(A0)                   ; back to the sResource
        MOVE.L    D4,spSPointer(A0)
        BSR.W     OPENBDRVRS                    ; the boot code opens the drivers
        BRA.S     OPENSLOTS.Repeat
OPENSLOTS.noBootCode:
        MOVE.B    D3,spId(A0)
        BSR.W     OPENSDRVR
        BNE.S     OPENSLOTS.Repeat              ; no driver, or an error
        CMPI.L    #catDisplay<<16+typVideo,spCategory(A0) ; is it a video card
        BNE.S     OPENSLOTS.Repeat
        CMPI.W    #drSwApple,spDrvrSW(A0)       ; with the driver calls of Apple?
        BNE.S     OPENSLOTS.Repeat
        BSR.W     ADDVIDDEVICE                  ; the graphics device
        BRA.S     OPENSLOTS.Repeat
        ; INITVIDDEFLT set the flag allInit, so that QuickDraw did not start the devices before all
        ; drivers are open. Now InitGraf can load the screen data from the System file (Apple:
        ; StartBoot.a:808-809).
OPENSLOTS.done:
        ADDA.W    #$6A,SP
        MOVEA.L   DeviceList,A0
        MOVEA.L   (A0),A0
        BCLR      #allInit,gdFlags(A0)
        MOVEM.L   (SP)+,D0-D4/A0-A1
        RTS
