; SMGRINITIALIZE.s
; Makes the data of the Script Manager in the system heap
; $01B404-$01B5AE
;
; This introduction is about the 6 files from SMGRINITIALIZE.s to spl.s.
;
; SMGRINITIALIZE makes the records of the Script Manager in the system heap. InitResources calls it
; when it opens the System file, if IntlSpec is -1.
;
; RECORDS. The routine makes 4 blocks: the SMgrRecord, the ScriptRecord for Roman, and for each of
; the 2 a table with the addresses of its routines. IntlSpec has the address of the SMgrRecord ($220
; bytes). These are its most important fields:
;
;     $004  number of ScriptRecords that are on
;     $026  number of the system script
;     $052  address of the entry of selector 0 in the table of routines
;     $072  65 addresses of ScriptRecords, 0 = there is none
;     $17C  delimMap, for _IntlTokenize
;     $1C0  16 vectors of internal routines
;
; The tables in the ROM have offsets. The routine changes them into addresses in RAM, thus a System
; file can replace a routine. SMGRTABLE has the vectors of the SMgrRecord, and ROMANTABLE those of
; the ScriptRecord.
;
; The routine also makes a copy of the 'KCHR' resource, if emKeyCache is 0.
;
; After this routine, all ScriptRecords are off. FIXSMGRWORLD (XVISIBLELENGTH.s) reads the 'itlb'
; resources and sets them on. INITWINDOWS calls it if they are all off.
;
; The 2 last files, disable.s and spl.s, change the interrupt level for the Notification Manager.

;---------------------------------------------------------------------------------------------------
; SMGRINITIALIZE                                                                            $01B404
;
; Makes the data of the Script Manager in the system heap. InitResources calls it when the System
; file is open, if IntlSpec is -1.
;
; The SMgrRecord, at IntlSpec, has the state of the Script Manager, the table of its routines and
; the vectors of some internal routines. It also has the address of a ScriptRecord for each language
; system. The routine makes only the record for Roman. The software of the other systems must add
; theirs.
;
; If a block or the resource 'itlc' or 'KCHR' is not available, the machine stops with the system
; error dsSysErr.
;
; In:    ExpandMem  the record of more system variables
;        ROM85      if it is negative, the routine makes no record
; Out:   IntlSpec, and emIntlGlobals in ExpandMem  the SMgrRecord
;        emKeyCache in ExpandMem  a copy of the 'KCHR' resource, if the field was 0
; Uses:  none
; Apple: Toolbox/ScriptMgr/ScriptMgrInit.a:388-846 (the later source also installs other scripts)
;---------------------------------------------------------------------------------------------------
SMGRINITIALIZE:
        LINK.W    A6,#0
        MOVEM.L   D0-A4,-(SP)
        MOVEA.L   ExpandMem,A4
        TST.W     ROM85                         ; negative: a ROM of 64 KB, without the Resource Manager of this ROM
        BLT.W     SMGRINITIALIZE.RomanDone
        ; The SMgrRecord.
        MOVE.L    #smgrSize,D0
        BSR.W     NewBufPtr_SMGRINITIALIZE
        LEA       CODEENTRY(PC),A1
        MOVE.W    (A1),smgrVersion(A0)          ; the version is the word $0215
        MOVE.L    A0,emIntlGlobals(A4)
        MOVE.L    A0,IntlSpec
        MOVEA.L   A0,A4
        ; The table of the routines of the Script Manager: 22 addresses, for the selectors -$1C to
        ; $0E. The table in the ROM has only offsets. The dispatcher XSCRIPTUTIL doubles the
        ; selector and adds it to smgrDispTable, thus the address in this field is that of selector
        ; 0.
        MOVEQ     #$58,D0                       ; 22 * 4 bytes
        BSR.W     NewBufPtr_SMGRINITIALIZE
        LEA       $38(A0),A1                    ; 14 selectors are negative
        MOVE.L    A1,smgrDispTable(A4)
        MOVE.W    #-$1C,smgrDispLow(A4)
        MOVE.W    #$E,smgrDispHigh(A4)
        LEA       UTILTABLEBASE(PC),A1
        LEA       UTILTABLE(PC),A3
        MOVE.W    #$15,D0                       ; 22 entries, for DBF
SMGRINITIALIZE.dispTabLoop:
        MOVE.W    (A1)+,D1                      ; the offset from UTILTABLE
        LEA       0(A3,D1.W),A2
        MOVE.L    A2,(A0)+
        DBF       D0,SMGRINITIALIZE.dispTabLoop
        ; The vectors of the internal routines. An entry of SMGRTABLE has an offset in the record
        ; and the offset of a routine from ROMANPRINT.
        LEA       ROMANPRINT(PC),A3
        LEA       SMGRTABLE(PC),A2
SMGRINITIALIZE.SMgrLoop:
        MOVE.L    (A2)+,D0
        BEQ.S     SMGRINITIALIZE.SMgrDone       ; 0 ends the table
        LEA       0(A3,D0.W),A0
        SWAP      D0                            ; the offset in the record
        MOVE.L    A0,0(A4,D0.W)
        BRA.S     SMGRINITIALIZE.SMgrLoop
        ; The configuration: resource 'itlc' 0 of the System file.
SMGRINITIALIZE.SMgrDone:
        SUBQ.W    #4,SP
        MOVE.L    #'itlc',-(SP)
        CLR.W     -(SP)
        _GetResource
        MOVE.L    (SP),D0                       ; the handle stays on the stack for _ReleaseResource
        BEQ.W     SMGRINITIALIZE.BadError
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0
        MOVE.B    itlcFontForce(A0),D0
        MOVE.B    D0,smgrFontForce(A4)
        MOVE.B    itlcIntlForce(A0),D0
        MOVE.B    D0,smgrIntlForce(A4)
        MOVE.B    itlcFlags(A0),D0
        MOVE.B    D0,smgrGenFlags(A4)           ; the first byte of the long
        MOVE.L    itlcIconOffset(A0),D0         ; with the side of the icon in the next word
        MOVE.L    D0,smgrIconOffset(A4)
        MOVE.W    itlcSystem(A0),D0             ; the language system of the machine
        MOVE.W    D0,smgrSysScript(A4)
        MOVE.W    #tenPercent,smgrCharPortion(A4) ; the part of the added space of a line that goes between characters
        _ReleaseResource
        ; The copy of the keyboard table. Its block has a minimum size, thus a different 'KCHR' also
        ; has space in it.
        MOVEA.L   ExpandMem,A2
        MOVE.L    emKeyCache(A2),D0
        BNE.S     SMGRINITIALIZE.doneKeyCacheAlloc ; a copy is there
        CLR.L     -(SP)
        MOVE.L    #'KCHR',-(SP)
        CLR.W     -(SP)
        MOVE.W    #MapTrue,RomMapInsert         ; look in the ROM resources also
        _GetResource
        MOVEA.L   (SP)+,A0
        MOVE.L    A0,D4                         ; D4 = the handle
        BEQ.W     SMGRINITIALIZE.BadError
        _GetHandleSize
        CMPI.L    #keyCacheMin,D0
        BGE.S     SMGRINITIALIZE.size
        MOVE.L    #keyCacheMin,D0
SMGRINITIALIZE.size:
        ADDI.L    #keyCacheSlop,D0
        MOVE.L    D0,D3                         ; D3 = size of the block
        _NewPtrSysClear
        BNE.W     SMGRINITIALIZE.BadError
        MOVE.L    A0,emKeyCache(A2)
        MOVEA.L   A0,A1
        MOVEA.L   D4,A0
        MOVEA.L   (A0),A0
        MOVE.L    D3,D0                         ; the size of the block, not of the resource: the copy also gets the bytes after the resource
        _BlockMove
        ; The ScriptRecord for Roman.
SMGRINITIALIZE.doneKeyCacheAlloc:
        MOVEQ     #$74,D0                       ; size of a ScriptRecord
        BSR.W     NewBufPtr_SMGRINITIALIZE
        MOVEA.L   A0,A2
        MOVE.L    A2,smgrEntry+smRoman*4(A4)
        MOVE.W    #$101,scriptVersion(A2)
        MOVE.L    #'ZSYS',scriptCreator(A2)     ; 'ZSYS' is the type of the System file
        LEA       SysResName,A0
        MOVE.L    A0,scriptFile(A2)
        MOVE.W    #romanAppFond,scriptAppFond(A2) ; Geneva
        ; The table of the routines for Roman: 15 addresses, for the selectors $0C to $28.
        MOVEQ     #$3C,D0                       ; 15 * 4 bytes
        BSR.W     NewBufPtr_SMGRINITIALIZE
        MOVE.L    A0,scriptDispTable(A2)
        MOVE.W    #smSelGetScript&$FFFF,scriptDispLow(A2)
        MOVE.W    #$28,scriptDispHigh(A2)       ; VisibleLength
        LEA       ROMANDISPTABLE(PC),A1
        MOVEA.L   A1,A4
        MOVE.W    #$E,D0                        ; 15 entries, for DBF
        MOVE.L    A2,-(SP)
SMGRINITIALIZE.romanTabLoop:
        MOVE.W    (A1)+,D1
        LEA       0(A4,D1.W),A2
        MOVE.L    A2,(A0)+
        DBF       D0,SMGRINITIALIZE.romanTabLoop
        MOVEA.L   (SP)+,A2
        ; The system font for Roman. If the font family $3FFF is not there, it is font 0, Chicago.
        MOVE.W    #romanSysFond,D4
        SUBQ.W    #4,SP
        MOVE.L    #'FOND',-(SP)
        MOVE.W    D4,-(SP)
        _GetResource
        TST.L     (SP)+
        BNE.S     SMGRINITIALIZE.SkipResetFond
        CLR.W     D4
SMGRINITIALIZE.SkipResetFond:
        MOVE.W    D4,scriptSysFond(A2)
        ; The vectors for Roman. The table has the structure of SMGRTABLE.
        LEA       ROMANTABLE(PC),A1
SMGRINITIALIZE.RomanLoop:
        MOVE.L    (A1)+,D0
        BEQ.S     SMGRINITIALIZE.RomanDone      ; 0 ends the table
        LEA       0(A3,D0.W),A0
        SWAP      D0
        MOVE.L    A0,0(A2,D0.W)
        BRA.S     SMGRINITIALIZE.RomanLoop
SMGRINITIALIZE.BadError:
        MOVE.W    #dsSysErr,D0
        _SysError
SMGRINITIALIZE.RomanDone:
        MOVEM.L   (SP)+,D0-A4                   ; put the registers back and return
        UNLK      A6
        RTS

;---------------------------------------------------------------------------------------------------
; NewBufPtr_SMGRINITIALIZE                                                                  $01B5A2
;
; Makes a block in the system heap for the Script Manager and clears it. If there is no memory, the
; machine stops with the system error dsSysErr.
;
; In:    D0.L  size of the block
; Out:   A0.L  the block
; Uses:  D0, A0
; Name:  Apple, ScriptMgrInit.a:873 (NewBufPtr)
; Apple: Toolbox/ScriptMgr/ScriptMgrInit.a:873-879
;---------------------------------------------------------------------------------------------------
NewBufPtr_SMGRINITIALIZE:
        _NewPtrSysClear
        BEQ.S     NewBufPtr_SMGRINITIALIZE.done
        MOVE.W    #dsSysErr,D0
        _SysError
NewBufPtr_SMGRINITIALIZE.done:
        RTS
