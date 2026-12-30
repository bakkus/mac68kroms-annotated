; SLOTMANAGER.s
; The trap _SlotManager: finds the routine for a selector, and calls it with 24-bit addresses
; $004F44-$004FCE
;
; The start of SREADBYTE.s also tells about this file.
;
; FAULTS. SLOTMANAGER has a fault.

;---------------------------------------------------------------------------------------------------
; SLOTMANAGER                                                                               $004F44
;
; The trap _SlotManager: finds the routine for a selector, and calls it with 24-bit addresses. The
; table of the routines is in RAM, and InitJmpTbl makes it from SDMJUMPTABLE.
;
; In:    D0.W         the selector
;        A0           the parameter block (SpBlock)
; Out:   D0           0, or an error. smSelOOBErr = no such selector
; Uses:  D0-D2, A0, A1
; Apple: OS/SlotMgr/SlotMgr.a:184-213
; Doc:   Inside Macintosh V-437 and V-438
;---------------------------------------------------------------------------------------------------
SLOTMANAGER:
        CMPI.W    #$34,D0                       ; the table has $33 as its last selector: for $34 the test below reads after its end
        BHI.S     SLOTMANAGER.SlotEmpty
        LSL.W     #2,D0
        MOVEA.L   SDMJmpTblPtr,A1
        TST.L     0(A1,D0.W)
        BEQ.S     SLOTMANAGER.SlotEmpty         ; the selector has no routine
        JMP       JSlotDispatch.L               ; version 1 of this ROM jumped to the routine from here, and did not change the address mode
SDMJUMPTABLE:
        ; The offsets of the routines, from the start of this table. 0 = no routine. The names in
        ; the comments are those of the selectors. Where a routine has 32 in its name, or is
        ; SMACBOOT, it sets 32-bit addresses first.
        DC.W      SREADBYTE-SDMJUMPTABLE        ; $00 sReadByte
        DC.W      SREADWORD-SDMJUMPTABLE        ; $01 sReadWord
        DC.W      SREADLONG-SDMJUMPTABLE        ; $02 sReadLong
        DC.W      SMACBOOT-SDMJUMPTABLE         ; $03 sGetCString
        DC.W      0                             ; $04, no routine
        DC.W      SGETBLOCK-SDMJUMPTABLE        ; $05 sGetBlock
        DC.W      SFINDSTRUCT-SDMJUMPTABLE      ; $06 sFindStruct
        DC.W      ReadStruct32-SDMJUMPTABLE     ; $07 sReadStruct
        DC.W      0,0,0,0,0,0,0,0               ; $08 to $0F, no routine
        DC.W      SREADINFO-SDMJUMPTABLE        ; $10 sReadInfo
        DC.W      SREADPRAMREC-SDMJUMPTABLE     ; $11 sReadPRAMRec
        DC.W      SPUTPRAMREC-SDMJUMPTABLE      ; $12 sPutPRAMRec
        DC.W      SREADFHEADER-SDMJUMPTABLE     ; $13 sReadFHeader
        DC.W      SNEXTSRSRC-SDMJUMPTABLE       ; $14 sNextSRsrc
        DC.W      SNEXTTYPESRSRC-SDMJUMPTABLE   ; $15 sNextTypeSRsrc
        DC.W      SRSRCINFO-SDMJUMPTABLE        ; $16 sRsrcInfo
        DC.W      SDISPOSEPTR-SDMJUMPTABLE      ; $17 sDisposePtr
        DC.W      SCKCARDSTAT-SDMJUMPTABLE      ; $18 sCkCardStat
        DC.W      SREADDRVRNAME-SDMJUMPTABLE    ; $19 sReadDrvrName
        DC.W      0                             ; $1A, no routine: sMacBoot in version 1 of this ROM
        DC.W      SFINDDEVBASE-SDMJUMPTABLE     ; $1B sFindDevBase
        DC.W      FindBigDevBase-SDMJUMPTABLE   ; $1C sFindBigDevBase
        DC.W      0,0,0                         ; $1D to $1F, no routine
        DC.W      INITSDECLMGR-SDMJUMPTABLE     ; $20 initSDeclMgr
        DC.W      SPRIMARYINIT-SDMJUMPTABLE     ; $21 sPrimaryInit
        DC.W      SCARDCHANGED-SDMJUMPTABLE     ; $22 sCardChanged
        DC.W      SEXEC-SDMJUMPTABLE            ; $23 sExec
        DC.W      OffsetData32-SDMJUMPTABLE     ; $24 sOffsetData
        DC.W      INITPRAMRECS-SDMJUMPTABLE     ; $25 sInitPRAMRecs
        DC.W      ReadPBSize32-SDMJUMPTABLE     ; $26 sReadPBSize
        DC.W      SNEWPTR-SDMJUMPTABLE          ; $27 sNewPtr
        DC.W      SCALCSTEP-SDMJUMPTABLE        ; $28 sCalcStep
        DC.W      InitSRT32-SDMJUMPTABLE        ; $29 sInitSRsrcTable
        DC.W      SSEARCHSRT-SDMJUMPTABLE       ; $2A sSearchSRT
        DC.W      SUPDATESRT-SDMJUMPTABLE       ; $2B sUpdateSRT
        DC.W      SCALCSPOINTER-SDMJUMPTABLE    ; $2C sCalcSPointer
        DC.W      SGETDRIVER-SDMJUMPTABLE       ; $2D sGetDriver
        DC.W      SPTRTOSLOT-SDMJUMPTABLE       ; $2E sPtrToSlot
        DC.W      SFINDSINFORECPTR-SDMJUMPTABLE ; $2F sFindSInfoRecPtr
        DC.W      SFINDSRSRCPTR-SDMJUMPTABLE    ; $30 sFindSRsrcPtr
        DC.W      SDELETESRTREC-SDMJUMPTABLE    ; $31 sDeleteSRTRec
        DC.W      0,0,0                         ; $32 to $34, no routine
SLOTMANAGER.SlotEmpty:
        MOVE.W    #smSelOOBErr,D0               ; there is no such selector
        EXT.L     D0
        RTS
