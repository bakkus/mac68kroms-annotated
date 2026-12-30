; RMGR.s
; Resource Manager (Toolbox/ResourceMgr/ResourceMgr.a)
; $00D958-$00EECA
;
; The Resource Manager finds the resources of a program, of the System file and of the ROM, and
; reads their data into the heap. Programs and the other managers call it through traps.
;
; THE LIST OF MAPS. For each open resource file, the map of the file is in memory as a relocatable
; block. The maps are a list: TopMapHndl is the first one, and mNext has the handle of the next one.
; OpenResFile puts a new map at the start. The map of the System file (SysMapHndl) is the last one.
; CurMap has the reference number of the current file. Not all traps start at the same map:
;
;     GetResource, GetNamedResource                 from the current file to the end of the list
;     by index, by handle, the counts, UniqueID     from the first file to the end of the list
;     the traps with a "1", such as Get1Resource    only the current file
;
; THE MAP. A resource file has a header of 16 bytes, the data and the map. In the data, each
; resource has its size (a long) before it. The map in memory:
;
;     0     the start of the data in the file, the start of the map, and the 2 lengths: 4 longs
;     $10   mNext      handle of the next map
;     $14   mRefNum    reference number of the file
;     $16   mAttr      byte: mapReadOnly, mapCompact, mapChanged
;     $18   mTypes     offset of the type list from the start of the map
;     $1A   mNames     offset of the names from the start of the map
;
; The type list starts with the number of types - 1. Then come the entries of 8 bytes. Each has the
; type, the number of its resources - 1, and the offset of its first resource entry from the type
; list. The entries of all resources are one block, in the order of the types. Each has 12 bytes:
;
;     0     ID
;     2     offset of the name in the names, or -1
;     4     attributes, 1 byte
;     5     position from the start of the data, 3 bytes
;     8     the handle, or 0
;
; The code keeps the handle of the map in A4, and A2 and A3 point into the map. The map of a file
; has no lock. Thus the code changes A2 and A3 into offsets before a call that can move the map. In
; most positions, SaveRegs_RMGR does this.
;
; HOW A TRAP WORKS. Most traps start with StdEntry_RMGR, or with an entry that continues there. It
; clears ResErr, saves the registers and makes a frame with a parameter block for the File Manager.
; StdMapEntry and StdResEntry also find the map or the resource of the argument. If there is none,
; they end the trap. StdExit_RMGR puts ResErr into D0. If there is an error, it goes to the procedure
; in ResErrProc, if the program has one.
;
; HOW DATA COMES INTO MEMORY. CheckLoad gives the handle for an entry. If the data is not in memory
; and ResLoad is on, it reads the data. If ResLoad is off, a new handle is empty. A new handle is in
; the current heap zone, or in the system heap if the resource has the attribute resSysHeap.
; HandleScan finds the entry again from the handle. The last entry stays in a cache (HSCRType).
;
; THE RESOURCES IN ROM. ResourceMap.s has their map. ROZInit makes a small zone in the system
; heap for a copy of the map and for the master pointers. These point into the ROM, thus there is no
; copy of the data. The first _InitResources puts only this map into the list. The next one opens
; the System file, and its map takes the place of the ROM map. From then on, a caller that wants the
; ROM resources sets the word RomMapInsert before the trap:
;
;     $FFFF    use the ROM map, and load the data
;     $FF00    use the ROM map, but do not load the data
;
; SwapRomMap then puts the ROM map directly before the map of the System file, and StdExit_RMGR
; removes it. The exit also clears the word, thus it is good for one trap. The traps that start with
; StdZEntry, such as _OpenResFile, clear it first and do not use it. In the list, the ROM map is
; after the maps of the other files. The code in 'ROvr' 0 of the System file can remove resources
; from the ROM map (RomOverRide).
;
; CHANGES. ChangedResource and AddResource mark the entry and get space in the file, but they do not
; write the data. A resource that is too large for its space gets a new position at the end of the
; file, and a hole stays (AllocRes). If the map has changes, UpdateResFile writes the changed
; resources and then the map. If mapCompact is on, it also looks for a hole. VCMPFRM then moves the
; data after the hole down, through one buffer.
;
; PATCHES. NewMap, CheckLoad, SuperLoad and the loop of UpdateResFile go through the vectors
; JNewMap, JCheckLoad, JSuperLoad and JCmpFrm. These are the entries $A0F9 to $A0FC of the trap
; table. Thus a patch can replace each of the 4 routines.
;
; WHERE TO START. Read GetResource with StdEntry_RMGR, TypeScan, IDScan, VCHECKLOAD and StdExit_RMGR
; first. Then read VNEWMAP and SwapRomMap. VSUPERLOAD is a fast load for files with a special
; format.
;
; FAULTS. InitResources, RsrcZoneInit, SetResFileAttrs, VSUPERLOAD, UpdateResFile, VCMPFRM,
; CmpFrmDsk, CloseResFile, GetIndResource, NameResource, RmveResource, VCHECKLOAD, CheckGrow,
; RmveName, MaxSizeRsrc and AddResource have faults. PrepHandle, RdRsrc, LoadResource and AddNewRef
; have faults too.

RMGR:
; The ROM map of Apple names this address CMGREND, the end label of the Control Manager,
; and RMGR, the start of the Resource Manager. Only the Resource Manager uses these bytes.
; The start of an empty resource file. The 16 bytes of the file header are also the first 16 bytes
; of the map, because a map starts with a copy of the header. Thus CreateResFile writes these bytes
; 2 times: first 16 bytes as the header, then all 30 bytes as the map. NameResource uses the first
; byte, 0, as an empty string.
        DC.L      $00000100                     ; offset of the data in the file
        DC.L      $00000100                     ; offset of the map: the data has no bytes
        DC.L      0                             ; length of the data
        DC.L      $0000001E                     ; length of the map
        DC.L      0                             ; map: next map
        DC.W      0                             ; map: reference number of the file
        DC.W      0                             ; map: attributes of the file
        DC.W      $001C                         ; map: offset of the type list
        DC.W      $001E                         ; map: offset of the name list
        DC.W      $FFFF                         ; type list: number of types, less 1
        DC.W      $0000                         ; the name list: an empty string
        DC.W      $0001                         ; the version of the Resource Manager (RMGRVersion, ResourceMgr.a:995). No instruction of this ROM reads it

;---------------------------------------------------------------------------------------------------
; InitResources                                                                             $00D97A
;
; _InitResources: starts the Resource Manager. The system calls it 2 times at startup. Call 1 makes
; the map of the ROM resources, and this map is then the only one. Call 2 opens the System file, and
; its map becomes the only one in the list. The ROM map then comes before it only for a call that
; sets RomMapInsert. At the end, the routine executes the code of resource 'ROvr' 0 of the System
; file, if this resource is there. Thus the System file can replace ROM resources. The exit restores
; D1-D7 and A1-A4 after this code.
;
; In:    TopMapHndl  0 or negative for the first call
; Out:   4(SP).W  for call 2 only, the reference number of the System file, or -1
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:1050-1108
;---------------------------------------------------------------------------------------------------
InitResources:
        CLR.L     HSCHandle                     ; empty the cache
        BSR.W     StdZEntry                     ; make the frame
        TST.L     TopMapHndl
        BGT.S     InitResources.skipROM         ; call 2
        CLR.L     ResErrProc
        BSR.S     ROZInit                       ; make the ROM zone, A0 = map handle
        MOVE.L    A0,TopMapHndl
        MOVE.L    A0,SysMapHndl
        MOVE.L    OneOne,SysMap                 ; the ROM map has number 1, in SysMap and in CurMap
        BSR.W     ReDoMap                       ; copy the map from the ROM, A1 = the map
        CLR.L     mNext(A1)                     ; there is no next map
        BRA.S     InitResources.exit
        ; Call 2. The map of the System file must be in the system heap. There is a fault here, as
        ; in VCMPFRM: A3 is not a pointer into the map. If the new map moves in a read, the MOVE.L
        ; after the call writes to an incorrect address, and TheZone does not get its value again.
InitResources.skipROM:
        LEA       TheZone,A3
        MOVE.L    (A3),-(SP)
        MOVE.L    SysZone,(A3)
        LEA       SysResName,A1
        BSR.W     NewMap                        ; open the file: D6 = number, A4 = map handle, D0 = 1 for a new map
        MOVE.L    (SP)+,(A3)
        MOVE.W    D6,irsResult(A6)
        TST.L     D0
        BLE.S     InitResources.exit            ; an error, or the file was open
        MOVE.L    A4,TopMapHndl
        MOVE.L    A4,SysMapHndl
        MOVE.W    D6,CurMap
        MOVE.W    D6,SysMap
        BSR.W     Preload                       ; load its resPreload resources
        BSR.W     ReDoMap                       ; make the ROM map new, A1 = the map
        MOVE.L    SysMapHndl,mNext(A1)          ; after the ROM map comes the map of the System file
        MOVEA.L   SysMapHndl,A1
        MOVEA.L   (A1),A1
        CLR.L     mNext(A1)                     ; and this is the last map
        BSR.S     RomOverRide                   ; let the System file replace ROM resources
InitResources.exit:
        BRA.W     StdZeroExit                   ; no arguments to remove

;---------------------------------------------------------------------------------------------------
; RomOverRide                                                                               $00D9F0
;
; Executes the resource 'ROvr' 0, if there is one. With it, a System file can put its own resources
; in place of those in the ROM.
;
; An example is the 'ROvr' 0 of System 6.0.8 (1991). It gets the resource 'ROv#' with the version of
; the ROM as its ID, 630 for the SE. This is a list of resources. The code removes each of them from
; the ROM map with _RmveResource. For the SE, the list has MBDF 0, MDEF 0, CDEF 0 and KCHR 0.
; It has only MDEF 0 in System 4.1, and MDEF 0 and KCHR 0 in 4.2 and 4.3.
;
; In:    none
; Out:   none
; Uses:  D0, A0, and what the resource and ResErrProc change
; Name:  Apple, ResourceMgr.a:1127
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:1127-1138
;---------------------------------------------------------------------------------------------------
RomOverRide:
        SUBQ.W    #4,SP                         ; space for the handle
        MOVE.L    #'ROvr',-(SP)
        CLR.W     -(SP)                         ; ID 0
        _GetResource
        MOVE.L    (SP)+,D0
        BEQ.S     RomOverRide.ROvrOut           ; there is none
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0
        JSR       (A0)
RomOverRide.ROvrOut:
        RTS

;---------------------------------------------------------------------------------------------------
; ROZInit                                                                                   $00DA08
;
; Makes a special heap zone in the system heap for the ROM resources. The resource data stays in the
; ROM. The zone contains only the map and one master pointer for each resource. Thus each ROM
; resource has a usual handle. Its data is not in RAM.
;
; In:    none
; Out:   A0.L  handle of the map, also in ROMMapHndl
; Uses:  D0, A0-A2
; Name:  Apple, ResourceMgr.a:1215
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:1215-1254
;---------------------------------------------------------------------------------------------------
ROZInit:
        ; At this position, the ROM has the number of resources (a word), the size of the map (a
        ; word), and the map.
        MOVEA.L   ROMBase,A0
        ADDA.L    ROMRsrcStart(A0),A0
        MOVEA.L   A0,A2
        ; Size of the zone: 4 bytes for each master pointer, the size of the map, and 4 * $1C = 112
        ; bytes more. By our count, these are for the zone header, the block headers and the 4
        ; first master pointers.
        MOVEQ     #$1C,D0
        ADD.W     (A0)+,D0
        ASL.L     #2,D0                         ; 4 bytes for each
        ADD.W     (A0)+,D0                      ; size of the map
        MOVEA.L   D0,A1
        _NewPtrSys
        MOVE.L    TheZone,-(SP)                 ; keep the current zone
        ; Arguments of _InitZone: GrowZone procedure, number of new master pointers, end, start.
        CLR.L     -(SP)                         ; none
        MOVE.W    #4,-(SP)
        ADDA.L    A0,A1                         ; A1 = end of the zone
        MOVE.L    A1,-(SP)
        MOVE.L    A0,-(SP)
        MOVEA.L   A0,A1                         ; A1 = the zone
        MOVEA.L   SP,A0
        _InitZone
        BSET      #ROZ,flags(A1)                ; mark the zone as read-only
        MOVE.L    A1,TheZone
        ADDA.W    #$E,SP                        ; remove the arguments of _InitZone
        ; The block for the master pointers must be the first one after the initial master pointers.
        ; The ROM has the offset of each master pointer from the start of the zone. The first one is
        ; at $54. Before it are the zone header ($34 bytes), the block with the 4 first master
        ; pointers ($18) and the header of this block (8). The 28 resources use $54 to $C0, in the
        ; order of their data in the ROM.
        MOVEQ     #0,D0
        MOVE.W    (A2)+,D0                      ; number of entries
        ASL.L     #2,D0
        _NewPtr
        MOVEQ     #0,D0
        MOVE.W    (A2)+,D0                      ; size of the map
        _NewHandle
        _HLock                                  ; it must not move
        MOVE.L    A0,ROMMapHndl
        MOVE.L    (SP)+,TheZone                 ; the zone from before
        RTS

;---------------------------------------------------------------------------------------------------
; ReDoMap                                                                                   $00DA5C
;
; Copies the map of the ROM resources from the ROM to RAM and puts a correct handle in each entry.
; The routine does not use the data that the map in RAM had before.
;
; In:    ROMMapHndl  handle of the map in the ROM zone
;        ResLoad  not 0 = the master pointers also get their addresses in the ROM
; Out:   A1.L  pointer to the map
;        A4.L  handle of the map
; Uses:  D0-D5, A0-A4
; Name:  Apple, ResourceMgr.a:1273
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:1259-1385. The ROM there has a list of resources
;        and no map. The routine adds each resource to an empty map
;---------------------------------------------------------------------------------------------------
ReDoMap:
        MOVEA.L   ROMBase,A2
        ADDA.L    ROMRsrcStart(A2),A2
        MOVE.W    (A2)+,D1                      ; number of entries, not used
        MOVEQ     #0,D2
        MOVE.W    (A2)+,D2                      ; D2 = size of the map
        MOVE.L    D2,D0
        MOVEA.L   ROMMapHndl,A0
        MOVEA.L   A0,A4
        _SetHandleSize                          ; the size from before can be different
        MOVE.L    D2,D0
        MOVEA.L   (A4),A1
        MOVEA.L   A2,A0
        _BlockMove
        MOVE.W    #kROMMapRefNum,mRefNum(A1)
        BSR.W     GetRsrcCnt                    ; A2 = first entry, D4 = number of entries less 1
ReDoMap.entry:
        MOVE.B    rAttr(A2),D1
        BSR.W     DoRomEntry                    ; make its handle
        ADDA.W    #reSize,A2                    ; next entry
        DBF       D4,ReDoMap.entry
        RTS

;---------------------------------------------------------------------------------------------------
; Preload                                                                                   $00DA98
;
; Loads the resPreload resources of a file, as Preload2 does. This entry sets ResLoad first, for
; the System file at startup.
;
; In:    D6.W  reference number of the file
;        A6.L  frame of StdEntry_RMGR
; Out:   none
; Uses:  D0-D7, A0-A4
; Name:  Apple, ResourceMgr.a:1503
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:1503-1527
;---------------------------------------------------------------------------------------------------
Preload:
        ST        ResLoad                       ; only its high byte

;---------------------------------------------------------------------------------------------------
; Preload2                                                                                  $00DA9C
;
; Prepares a new map: it clears the handle in each entry, because the values from the file are not
; correct in memory. If ResLoad is not 0, the routine then loads the resPreload resources. SuperLoad
; tries to do this with one read. If it cannot, the routine loads the resources one at a time, in
; the sequence of their file positions. With little memory, SuperLoad loads only the locked ones.
;
; In:    D6.W  reference number of the file
;        A6.L  frame of StdEntry_RMGR
; Out:   none
; Uses:  D0-D7, A0-A4
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:1505-1527
;---------------------------------------------------------------------------------------------------
Preload2:
        BSR.W     GetMap_RMGR                   ; A4 = map handle
        BMI.S     Preload2.done                 ; no such map
        BSR.W     GetRsrcCnt                    ; A2 = first entry, D4 = number of entries less 1
        BMI.S     Preload2.done                 ; no entries
Preload2.clear:
        ADDQ.W    #rHndl,A2
        CLR.L     (A2)+                         ; A2 is then at the next entry
        DBF       D4,Preload2.clear
        TST.B     ResLoad
        BEQ.S     Preload2.done                 ; do not load
        BSR.S     SuperLoad
        BEQ.S     Preload2.done                 ; SuperLoad loaded its resources: end
        MOVEQ     #resPreload,D1
        BSR.W     FirstRes                      ; first resPreload resource in the file
        BMI.S     Preload2.done                 ; none
Preload2.load:
        BSR.W     CheckLoad                     ; load it
        MOVEQ     #resPreload,D1
        BSR.W     NextRes
        BEQ.S     Preload2.load                 ; there is one more
Preload2.done:
        RTS

;---------------------------------------------------------------------------------------------------
; SuperLoad                                                                                 $00DAD0
;
; Goes to the routine at JSuperLoad. This is VSUPERLOAD in the ROM, if no patch changed it.
;
; In:    A4.L  map handle
;        D6.W  reference number of the file
;        A6.L  frame of StdEntry_RMGR
; Out:   as VSUPERLOAD
; Uses:  D0-D5, D7, A0-A3
; Name:  Apple, ResourceMgr.a:1551
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:1551-1553
;---------------------------------------------------------------------------------------------------
SuperLoad:
        MOVEA.L   JSuperLoad,A0
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; VSUPERLOAD                                                                                $00DAD6
;
; Reads the start of the data of a resource file into memory with one read, and makes all resources
; from this buffer. This is much faster than one read for each resource. It is only possible for a
; file in the SuperLoad format. Such a file has its resPreload resources at the start. NewMap finds
; the format.
;
; In:    A4.L  map handle
;        D6.W  reference number of the file
;        A6.L  frame of StdEntry_RMGR
;        HSCache  0 if the file does not have the SuperLoad format
; Out:   D0.L  0 = the resources of the buffer are in memory, -1 = the caller must load one
;        resource at a time. The condition codes agree with D0
; Uses:  D0-D5, D7, A0-A3
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:1555-1616
;---------------------------------------------------------------------------------------------------
VSUPERLOAD:
        BSR.W     GetMaxLoad                    ; D7 = handle of the buffer with the data
        BMI.W     NotFound                      ; no buffer
        BSR.W     GetEntries                    ; A2 = first entry
        MOVEA.L   (A4),A1
        ; For each entry of the map: make a resource, if its data starts in the buffer.
VSUPERLOAD.entry:
        MOVE.L    rLocn(A2),D0
        AND.L     Lo3Bytes,D0
        CMP.L     HSCache,D0                    ; size of the buffer
        BGE.S     VSUPERLOAD.next               ; not in the buffer
        MOVE.L    TheZone,-(SP)
        BTST      #resSysHeap,rAttr(A2)
        BEQ.S     VSUPERLOAD.zone
        MOVE.L    SysZone,TheZone
VSUPERLOAD.zone:
        MOVE.L    rLocn(A2),D2
        AND.L     Lo3Bytes,D2                   ; D2 = offset in the buffer
        BSR.S     SetupInBuff                   ; D0 = size
        ; The map can move, thus make offsets from the pointers. SUBA does not change the condition
        ; codes: the branch after the 2 SUBAs uses the result of BTST.
        BTST      #resLocked,rAttr(A2)
        SUBA.L    (A4),A2
        SUBA.L    (A4),A3
        BEQ.S     VSUPERLOAD.movable            ; not locked
        ; A locked resource must be as low as possible in the heap. Then it does not divide the free
        ; space. _NewPtr gives such a block, but it is nonrelocatable. Thus the code changes the
        ; block header and makes a relocatable block of it. It changes the type bits in the tag
        ; byte, and puts the offset of the master pointer into the header, where the zone pointer
        ; was (reason: ResourceMgr.a:1576).
        _NewPtr
        BMI.S     VSUPERLOAD.error
        MOVEA.L   A0,A1                         ; A1 = the block
        _NewEmptyHandle                         ; a master pointer without a block. A fault: no test for an error
        MOVE.L    A0,D1
        MOVE.L    A1,(A0)                       ; it points to the block
        MOVE.L    A0,D0
        SUB.L     -(A1),D0                      ; the header has the zone pointer here: D0 = handle - zone
        BSET      #7,tagBC-handle(A1)           ; type bits 10 = relocatable
        BCLR      #6,tagBC-handle(A1)           ; they were 01 = nonrelocatable
        MOVE.L    D0,(A1)+                      ; the zone pointer becomes this offset
        BRA.S     VSUPERLOAD.copy
VSUPERLOAD.movable:
        _NewHandle
        BMI.S     VSUPERLOAD.error
        MOVE.L    A0,D1                         ; D1 = handle
        MOVEA.L   (A0),A1
        ; Copy the data. The buffer can be at a new address, thus calculate its address again.
VSUPERLOAD.copy:
        BSR.S     SetupInBuff
        _BlockMove
        ADDA.L    (A4),A2                       ; pointers again
        ADDA.L    (A4),A3
        MOVE.L    D1,rHndl(A2)                  ; put the handle into the map
        MOVEA.L   D1,A0
        MOVE.B    rAttr(A2),D1
        BSR.W     SetPL                         ; set the lock and purge bits of the handle as the attributes tell
        MOVE.L    (SP)+,TheZone                 ; the zone from before
VSUPERLOAD.next:
        BSR.W     NextEntry
        BPL.S     VSUPERLOAD.entry              ; there is one more
        MOVEA.L   D7,A0                         ; release the buffer
        _DisposHandle
        MOVEQ     #0,D0                         ; no error
        RTS
        ; No memory. The resources that are in memory stay.
VSUPERLOAD.error:
        MOVE.L    (SP)+,TheZone
        MOVEA.L   D7,A0
        _DisposHandle
        BRA.W     NotFound

;---------------------------------------------------------------------------------------------------
; SetupInBuff                                                                               $00DB76
;
; Finds a resource in the buffer of SuperLoad. The data has its size before it, as in the file.
;
; In:    D2.L  offset of the resource in the buffer
;        D7.L  handle of the buffer
; Out:   A0.L  pointer to the data
;        D0.L  size of the data
; Uses:  D0, A0
; Name:  Apple, ResourceMgr.a:1618
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:1618-1621
;
;---------------------------------------------------------------------------------------------------
SetupInBuff:
        MOVEA.L   D7,A0
        MOVEA.L   (A0),A0
        ADDA.L    D2,A0

;---------------------------------------------------------------------------------------------------
; OddSize                                                                                   $00DB7C
;
; Reads a long from an address that can be odd. The 68000 cannot do this with one MOVE.L.
;
; In:    A0.L  address
; Out:   D0.L  the long
;        A0.L  address after the long
; Uses:  D0, A0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:1622-1630
;
;---------------------------------------------------------------------------------------------------
OddSize:
        MOVE.B    (A0)+,D0
        LSL.W     #8,D0
        MOVE.B    (A0)+,D0
        SWAP      D0
        MOVE.B    (A0)+,D0
        LSL.W     #8,D0
        MOVE.B    (A0)+,D0
        RTS

;---------------------------------------------------------------------------------------------------
; GetMaxLoad                                                                                $00DB8C
;
; Reads as much as possible of the data for SuperLoad into a new buffer. The buffer and the
; resources are in memory at the same time, thus the routine must have space for 2 times the data.
; It tries 3 sizes from the file, from the largest to the smallest.
;
; In:    A4.L  map handle
;        D6.W  reference number of the file
;        A6.L  frame of StdEntry_RMGR
;        HSCache  0 if the file does not have the SuperLoad format
; Out:   D0.L  size of the data and EQ, or -1 and MI for an error
;        D7.L  handle of the buffer
;        HSCache  size of the data in the buffer
; Uses:  D0-D2, D7, A0, A2, A3. A2 and A3 change only if the map moves
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:1654-1702
;---------------------------------------------------------------------------------------------------
GetMaxLoad:
        TST.L     HSCache
        BEQ.S     GetMaxLoad.error              ; not in the SuperLoad format
        ; D7 = the largest block that is possible: the increase that is possible for the heap, or
        ; the largest free block after a compaction.
        MOVEQ     #0,D7
        MOVE.L    SP,D0
        _StripAddress                           ; remove flags from the high byte
        SUB.L     MinStack,D0                   ; keep space for the stack
        CMP.L     ApplLimit,D0
        BCS.S     GetMaxLoad.limit
        MOVE.L    ApplLimit,D0
GetMaxLoad.limit:
        SUB.L     HeapEnd,D0                    ; the possible increase of the heap
        BLE.S     GetMaxLoad.block              ; not at all
        CMPI.L    #minFree,D0
        BLS.S     GetMaxLoad.block              ; too small for a block
        MOVE.L    D0,D7
GetMaxLoad.block:
        _MaxBlock
        CMP.L     D7,D0
        BLE.S     GetMaxLoad.trysizes
        MOVE.L    D0,D7
        ; Is there space for all 3 parts, or for all the resPreload resources, or only for the
        ; locked ones?
GetMaxLoad.trysizes:
        MOVE.L    preExtraEnd,D0
        BSR.S     SizeFits
        BPL.S     GetMaxLoad.fits
        MOVE.L    preUnlockEnd,D0
        BSR.S     SizeFits
        BPL.S     GetMaxLoad.fits
        MOVE.L    preLockEnd,D0
        BSR.S     SizeFits
        BMI.S     GetMaxLoad.error              ; the memory is not sufficient
        ; D0 = the space for the buffer and the resources, D1 = the size of the data. Get the full
        ; space one time and release it. This makes the heap larger in one step.
GetMaxLoad.fits:
        _NewHandle
        BMI.S     GetMaxLoad.error
        _DisposHandle
        MOVE.L    D1,D0
        _NewHandle                              ; the buffer
        BMI.S     GetMaxLoad.error
        MOVE.L    D1,D0
        MOVE.L    A0,D7                         ; D7 = handle of the buffer
        MOVE.L    (A0),D1                       ; address for the data
        MOVEA.L   (A4),A0
        MOVE.L    (A0),D2                       ; resDataOffset: position in the file
        BSR.W     RdData_RMGR                   ; read it
        BEQ.S     GetMaxLoad.done               ; no error
        MOVEA.L   D7,A0
        _DisposHandle
GetMaxLoad.error:
        MOVEQ     #-1,D0
GetMaxLoad.done:
        RTS

;---------------------------------------------------------------------------------------------------
; SizeFits                                                                                  $00DBFA
;
; Tests if there is memory for a buffer of a given size, the resources from it, and the map. The
; size goes into HSCache.
;
; In:    D0.L  size of the data
;        D7.L  largest possible block
;        A4.L  map handle
; Out:   N flag  clear if it fits
;        D0.L  2 times the size, plus the size of the map
;        D1.L  size of the data
;        HSCache  size of the data
; Uses:  D0, D1, A0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:1704-1713
;---------------------------------------------------------------------------------------------------
SizeFits:
        MOVE.L    D0,HSCache
        BEQ.W     NotFound                      ; no data: the result is negative
        BMI.S     SizeFits.done                 ; not a correct size
        MOVE.L    D0,D1
        ADD.L     D0,D0
        MOVEA.L   (A4),A0
        ADD.L     mapSize(A0),D0
        CMP.L     D0,D7
SizeFits.done:
        RTS

;---------------------------------------------------------------------------------------------------
; NewMap                                                                                    $00DC12
;
; Goes to the routine at JNewMap. This is VNEWMAP in the ROM, if no patch changed it.
;
; In:    A1.L  pointer to the file name
;        A6.L  frame of StdEntry_RMGR, with ioVRefNum and ioPermssn
; Out:   as VNEWMAP
; Uses:  D0-D2, D4, D6, A0-A4, and what ResErrProc changes. A2 and A3 change only if the map moves
; Name:  Apple, ResourceMgr.a:1737
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:1737-1739
;---------------------------------------------------------------------------------------------------
NewMap:
        MOVEA.L   JNewMap,A0
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; VNEWMAP                                                                                   $00DC18
;
; Opens a resource file and reads its map into memory. If _OpenRF gives opWrErr and the list
; has the map, the routine gives the number of that file. It also finds if the file is in SuperLoad
; format. Such a file has preKey in 2 positions: directly after the file header, and in the map at
; mapSize. In the file, the header at the start of the map is only a copy, thus there is space for a
; key.
;
; In:    A1.L  pointer to the file name
;        A6.L  frame of StdEntry_RMGR, with ioVRefNum and ioPermssn
; Out:   D0.L  1 = new map, 0 = the map was in memory before, -1 = error
;        D6.W  reference number of the file, or -1
;        A4.L  handle of the new map
;        A1.L  pointer to the new map
;        HSCache  preKey if the file has the SuperLoad format, or 0
;        ResErr
; Uses:  D0-D2, D4, D6, A0-A4, and what ResErrProc changes. A2 and A3 change only if the map moves
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:1741-1850
;---------------------------------------------------------------------------------------------------
VNEWMAP:
        CLR.L     HSCache
        CLR.L     HSCHandle
        ; First the block is only as large as the file header and the SuperLoad data after it. Then
        ; it becomes the map.
        MOVEQ     #hdrSize+preSize,D0
        _NewHandle
        MOVE.W    D0,ResErr
        BMI.W     VNEWMAP.NMNoHandle
        MOVEA.L   A0,A4                         ; A4 = map handle
        BSR.W     SetFileIO                     ; A0 = parameter block
        BSR.W     ORFCommon                     ; open the resource fork, D6 = number
        BEQ.S     VNEWMAP.open                  ; no error
        CMPI.W    #opWrErr,D0                   ; is the fork open for write?
        BNE.W     VNEWMAP.NMNoFile              ; no, a different error
        MOVEM.L   D6/A2-A4,-(SP)
        BSR.W     GetMap_RMGR                   ; look for its map
        MOVEM.L   (SP)+,D6/A2-A4
        BNE.W     VNEWMAP.NMNoFile              ; no map in this list
        CLR.W     ResErr                        ; not an error
        MOVEA.L   A4,A0
        _DisposHandle                           ; this also sets D0 to 0
        RTS
VNEWMAP.open:
        _GetEOF
        MOVE.W    #eofErr,ResErr                ; the error, if the fork is empty
        TST.L     ioLEOF(A0)
        BEQ.S     VNEWMAP.NMFail
        ; Read the header and the SuperLoad data. The low-memory area at HSCache gets the key, the
        ; version, and the 3 sizes for GetMaxLoad.
        MOVEQ     #hdrSize+preSize,D0
        MOVEA.L   (A4),A1
        MOVE.L    A1,D1
        MOVEQ     #0,D2                         ; from the start of the file
        BSR.W     RdData_RMGR
        BMI.S     VNEWMAP.NMFail
        MOVEA.L   A1,A0
        ADDA.W    #hdrSize,A0
        LEA       HSCache,A1
        MOVEQ     #preSize,D0
        _BlockMove
        MOVEA.L   A0,A1
        SUBA.W    #hdrSize,A1                   ; A1 = the header again
        BSR.S     PreFormat                     ; is the first key correct?
        ; Read the map, but without its first 12 bytes. The 12 bytes of the file header stay there.
        MOVEQ     #mapSize,D1
        MOVE.L    resMapOffset(A1),D2
        ADD.L     D1,D2                         ; position in the file
        MOVE.L    mapSize(A1),D4                ; D4 = size of the map
        MOVE.L    D4,D0
        MOVEA.L   A4,A0
        _SetHandleSize
        MOVE.W    D0,ResErr
        BNE.S     VNEWMAP.NMFail                ; no memory
        MOVEA.L   (A4),A1                       ; the block can be at a new address
        MOVE.L    D4,D0
        SUB.L     D1,D0                         ; number of bytes
        ADD.L     A1,D1                         ; address
        BSR.W     RdData_RMGR
        BMI.S     VNEWMAP.NMFail
        TST.L     HSCache
        BEQ.S     VNEWMAP.oldformat
        MOVE.L    mapSize(A1),HSCache           ; key 2 is here, where other files have the size
        BSR.S     PreFormat
VNEWMAP.oldformat:
        MOVE.L    D4,mapSize(A1)                ; the correct size
        BSR.W     CheckMap                      ; is the map correct?
        BMI.S     VNEWMAP.NMFail
        CLR.L     mNext(A1)
        MOVE.W    D6,mRefNum(A1)
        MOVEQ     #1,D0                         ; a new map
        RTS
        ; An error: close the file, release the block, and clear the cache.
VNEWMAP.NMFail:
        BSR.W     SetFileIO
        _Close
VNEWMAP.NMNoFile:
        MOVEA.L   A4,A0
        _DisposHandle
VNEWMAP.NMNoHandle:
        CLR.L     HSCache
        CLR.L     HSCHandle
        MOVEQ     #-1,D6
        MOVEQ     #-1,D0
        RTS

;---------------------------------------------------------------------------------------------------
; PreFormat                                                                                 $00DCEE
;
; Tests one key of the SuperLoad format in HSCache, and clears HSCache if the key is not correct. It
; also clears HSCHandle: these 4 bytes were the version number from the file.
;
; In:    HSCache  the key from the file
; Out:   HSCache  preKey or 0
; Uses:  D0
; Name:  Apple, ResourceMgr.a:1869
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:1869-1875
;---------------------------------------------------------------------------------------------------
PreFormat:
        MOVE.L    HSCache,D0
        SUBI.L    #preKey,D0
        BEQ.S     PreFormat.ok
        CLR.L     HSCache                       ; not in the SuperLoad format
PreFormat.ok:
        CLR.L     HSCHandle
        RTS

;---------------------------------------------------------------------------------------------------
; RsrcZoneInit                                                                              $00DD04
;
; _RsrcZoneInit: prepares the Resource Manager for a new application heap. It closes all resource
; files but not the System file. The resources of the System file that were in the application heap
; are not in memory then, thus the routine clears their handles.
;
; There is an error: only the attribute resSysHeap tells which handles go. A resource without it can
; also be in the system heap, if TheZone was the system heap when it loaded. Its handle goes, but its
; block stays in the system heap. No call can find this block again.
;
; In:    none
; Out:   none
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:1892-1939
;---------------------------------------------------------------------------------------------------
RsrcZoneInit:
        BSR.W     StdZEntry
        TST.W     SysMap
        BMI.S     RsrcZoneInit.done             ; the Resource Manager has no map
        BSR.S     CloseFiles
        MOVEA.L   SysMapHndl,A4
        BSR.W     GetRsrcCnt                    ; A2 = first entry, D4 = number of entries less 1
        BMI.S     RsrcZoneInit.done             ; no entries
RsrcZoneInit.unloadLoop:
        BTST      #resSysHeap,rAttr(A2)
        BNE.S     RsrcZoneInit.entryInSysHeap   ; in the system heap: it stays
        CLR.L     rHndl(A2)
RsrcZoneInit.entryInSysHeap:
        ADDA.W    #reSize,A2                    ; also after a CLR of the handle
        DBF       D4,RsrcZoneInit.unloadLoop
RsrcZoneInit.done:
        BRA.W     StdZeroExit                   ; no arguments to remove

;---------------------------------------------------------------------------------------------------
; CloseFiles                                                                                $00DD32
;
; Closes all resource files that are before the System file in the list of maps. The ROM map is not
; in this list.
;
; In:    none
; Out:   none
; Uses:  D0, A0, and what ResErrProc changes
; Name:  Apple, ResourceMgr.a:1953
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:1953-1964
;---------------------------------------------------------------------------------------------------
CloseFiles:
        MOVEA.L   TopMapHndl,A0                 ; the first map
        CMPA.L    SysMapHndl,A0
        BEQ.S     CloseFiles.done               ; the next one is the System file
        MOVEA.L   (A0),A0
        MOVE.W    mRefNum(A0),-(SP)
        _CloseResFile
        BRA.S     CloseFiles                    ; _CloseResFile removed this map, thus a new one is first
CloseFiles.done:
        RTS

;---------------------------------------------------------------------------------------------------
; ORFCommon                                                                                 $00DD48
;
; Opens the resource fork of a file. There is a special test for the printer driver. Its name comes
; from resource 'STR ' $E000. If the caller uses the pointer to this resource as the file name, the
; routine looks for the file on the startup disk.
;
; In:    A0.L  parameter block in the frame, with ioVRefNum and ioPermssn
;        A1.L  pointer to the file name
;        A6.L  frame of StdEntry_RMGR
; Out:   D0.W  error code, also in ResErr, and the condition codes
;        D6.W  reference number of the file
; Uses:  D0, D6, and what ResErrProc changes, but not A0 and A1
; Name:  Apple, ResourceMgr.a:1986
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:1986-2035 (a different test for the printer driver)
;---------------------------------------------------------------------------------------------------
ORFCommon:
        ; A master pointer has flags in its high byte, and bit 5 is for a block that is a resource.
        ; If the caller read the name pointer from a handle, the pointer has this flag too. Thus the
        ; flag tells that the name can be a resource.
        MOVE.L    A1,D0
        BTST      #0,D0                         ; a block always has an even address
        BNE.S     ORFCommon.notPrint
        BTST      #$1D,D0                       ; bit 5 of the high byte, the resource flag
        BEQ.S     ORFCommon.notPrint            ; a usual name
        MOVEM.L   A0-A1,-(SP)
        MOVEA.L   A1,A0
        _RecoverHandle                          ; A0 = handle of the block
        LINK.W    A2,#-$E                       ; space for ID and type
        MOVE.L    A0,-(SP)
        PEA       -opfResID(A2)                 ; address for the ID
        PEA       -opfResType(A2)               ; address for the type
        CLR.L     -(SP)                         ; the name is not necessary
        _GetResInfo
        CMPI.W    #$E000,-opfResID(A2)
        BNE.S     ORFCommon.notprinter
        CMPI.L    #$53545220,-opfResType(A2)    ; type 'STR '
        BNE.S     ORFCommon.notprinter
        MOVE.W    BootDrive,ioVRefNum-rmPB(A6)  ; the printer driver is on the startup disk
ORFCommon.notprinter:
        UNLK      A2
        MOVEM.L   (SP)+,A0-A1
ORFCommon.notPrint:
        MOVE.L    A1,ioFileName(A0)
        CLR.L     ioOwnBuf(A0)                  ; the usual buffer of the volume
        _OpenRF
        MOVE.W    ioRefNum(A0),D6
        MOVE.W    D0,ResErr
        RTS

;---------------------------------------------------------------------------------------------------
; CreateResFile                                                                             $00DDA2
;
; _CreateResFile: makes an empty resource fork for a file. If there is no such file, it also makes
; the file. If the resource fork is not empty, the routine makes no changes and gives the error
; dupFNErr.
;
; In:    4(SP).L  pointer to the file name
; Out:   ResErr
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:2122-2156
;---------------------------------------------------------------------------------------------------
CreateResFile:
        BSR.W     StdZEntry
        MOVEA.L   (A0),A1                       ; file name
        BSR.W     SetFileIO                     ; A0 = parameter block
        BSR.S     ORFCommon                     ; open the resource fork
        BEQ.S     CreateResFile.open
        CMPI.W    #fnfErr,D0
        BNE.S     CreateResFile.done            ; a different error
        _Create                                 ; there is no such file: make it
        MOVE.W    D0,ResErr
        BMI.S     CreateResFile.done
        BSR.S     ORFCommon                     ; open the new file
        BMI.S     CreateResFile.done
CreateResFile.open:
        _GetEOF
        MOVE.W    #dupFNErr,ResErr              ; the error, if the fork is not empty
        TST.L     ioLEOF(A0)
        BNE.S     CreateResFile.close           ; not empty
        MOVEQ     #hdrSize,D0
        LEA       RMGR(PC),A1                   ; the constant empty resource file before InitResources
        MOVE.L    A1,D1
        BSR.W     WrDataSt                      ; write the header at 0
        MOVEQ     #$1E,D0                       ; length of the empty map. Its first 16 bytes are the same header again
        MOVEQ     #$40,D2                       ; position $100 in the file, in 2 instructions and 4 bytes
        ASL.W     #2,D2
        BSR.W     WrData                        ; write the map
CreateResFile.close:
        _Close
CreateResFile.done:
        BRA.W     StdFourExit                   ; remove the 4 bytes of arguments

;---------------------------------------------------------------------------------------------------
; OpenResFile                                                                               $00DDEC
;
; _OpenResFile: opens a resource file and makes it current. If the file is open for write and its
; map is in the list, the routine only makes it current and gives its number.
;
; In:    4(SP).L  pointer to the file name
; Out:   8(SP).W  reference number of the file, or -1
;        ResErr
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:2209-2250
;---------------------------------------------------------------------------------------------------
OpenResFile:
        BSR.W     StdZEntry
OPResFileCommon:
        ; OpenRFPerm also comes here, with the volume and the permission in the parameter block.
        MOVE.L    MinusOne,LastSPExtra          ; the file can have fonts: the font cache is not correct
        MOVEA.L   (A0),A1                       ; file name
        BSR.W     NewMap                        ; D6 = number, A4 = map handle, A1 = map, D0 = 1 for a new map
        MOVE.W    D6,orfResult(A6)
        BMI.S     OpenResFile.done              ; an error
        MOVE.W    D6,CurMap
        TST.W     D0
        BEQ.S     OpenResFile.done              ; the map was in memory before
        MOVE.L    TopMapHndl,mNext(A1)          ; the new map is the first one in the list
        MOVE.L    A4,TopMapHndl
        BSR.W     Preload2                      ; load its resPreload resources
OpenResFile.done:
        BRA.W     StdFourExit                   ; remove the 4 bytes of arguments

;---------------------------------------------------------------------------------------------------
; OpenRFPerm                                                                                $00DE1C
;
; _OpenRFPerm: opens a resource file on a given volume and with a given permission. The routine
; removes these 2 arguments from the stack. Then the stack is as for _OpenResFile, and the code at
; OPResFileCommon does all other work.
;
; In:    4(SP).B  permission, in the high byte of a word
;        6(SP).W  volume
;        8(SP).L  pointer to the file name
; Out:   $C(SP).W  reference number of the file, or -1
;        ResErr
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:2268-2280 (the 1994 code does not use RMGRPerm)
;---------------------------------------------------------------------------------------------------
OpenRFPerm:
        MOVEA.L   (SP)+,A0
        MOVE.B    (SP)+,RMGRPerm                ; the next routine copies it to the parameter block
        MOVE.W    (SP)+,D0                      ; volume
        MOVE.L    A0,-(SP)
        BSR.W     StdZEntry                     ; make the frame. D0 does not change
        MOVE.W    D0,ioVRefNum-rmPB(A6)
        BRA.S     OPResFileCommon

;---------------------------------------------------------------------------------------------------
; UseResFile                                                                                $00DE30
;
; _UseResFile: makes a resource file the current one. GetResource and GetNamedResource start
; with this file when they look for a resource.
;
; In:    4(SP).W  reference number of the file, or 0 for the System file
; Out:   ResErr
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:2327-2350
;---------------------------------------------------------------------------------------------------
UseResFile:
        BSR.S     StdMapEntry                   ; an error does not come back here
        MOVE.W    D6,CurMap
        BRA.W     StdTwoExit

;---------------------------------------------------------------------------------------------------
; GetResFileAttrs                                                                           $00DE3A
;
; _GetResFileAttrs: gets the attributes of a resource file from its map. The routine sets only the
; low byte of the result. The high byte has the value that the caller had on the stack.
;
; In:    4(SP).W  reference number of the file, or 0 for the System file
; Out:   6(SP).W  attributes
;        ResErr
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:2368-2371
;---------------------------------------------------------------------------------------------------
GetResFileAttrs:
        BSR.S     StdMapEntry                   ; an error does not come back here
        MOVE.B    mAttr(A3),gfaResult+1(A6)     ; low byte of the result
        BRA.W     StdTwoExit

;---------------------------------------------------------------------------------------------------
; SetResFileAttrs                                                                           $00DE46
;
; _SetResFileAttrs: sets the attributes of a resource file in its map. There is no test of the
; value. If the file is not open, the routine does no work, and ResErr does not tell this.
;
; In:    4(SP).W  attributes
;        6(SP).W  reference number of the file, or 0 for the System file
; Out:   ResErr  0
; Uses:  D0, A0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:2389-2395
;---------------------------------------------------------------------------------------------------
SetResFileAttrs:
        BSR.W     StdZEntry
        MOVE.W    sfaRefNum(A6),D6              ; number of the file
        BSR.W     GetMap_RMGR                   ; A3 = its map
        BMI.S     SetResFileAttrs.done          ; not open
        MOVE.B    sfaAttrs+1(A6),mAttr(A3)
SetResFileAttrs.done:
        BRA.W     StdFourExit                   ; remove the 4 bytes of arguments

;---------------------------------------------------------------------------------------------------
; StdMapEntry                                                                               $00DE5E
;
; The start of a Resource Manager routine with one argument, the reference number of a file. It
; makes the frame and finds the map. If there is no such map, the routine does not go back to its
; caller. It ends the full trap with the error resFNotFound.
;
; In:    (SP).L  return address into the trap routine
;        4(SP).L  return address to the program
;        8(SP).W  reference number of the file
; Out:   D6.W  reference number of the file
;        A3.L  pointer to the map, also in A2
;        A4.L  map handle
; Uses:  D0, D6, A0, A2-A4, A6, SP
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:2412-2423
;---------------------------------------------------------------------------------------------------
StdMapEntry:
        MOVE.L    (SP)+,D0                      ; return address, because the frame goes on the stack here
        BSR.W     StdZEntry
        MOVE.L    D0,-(SP)
        MOVE.W    (A0),D6                       ; the argument
        BSR.W     GetMap_RMGR
        BMI.S     StdMapEntry.error
        RTS
StdMapEntry.error:
        ADDQ.W    #4,SP                         ; remove the return address
        MOVE.W    #resFNotFound,ResErr
        BRA.W     StdTwoExit                    ; remove the 2 bytes of arguments and return from the trap

;---------------------------------------------------------------------------------------------------
; ZFirstRes                                                                                 $00DE7C
;
; Finds the resource that is the first one in the file. Its attributes are not important. The method
; is the same as in NextRes.
;
; In:    A4.L  map handle
; Out:   as NextRes, and D1 = 0
; Uses:  D0, D1, A2
; Name:  Apple, ResourceMgr.a:2454
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:2454-2455
;---------------------------------------------------------------------------------------------------
ZFirstRes:
        MOVEQ     #0,D1                         ; no attribute is necessary

;---------------------------------------------------------------------------------------------------
; FirstRes                                                                                  $00DE7E
;
; Finds the first resource in the file that has a given attribute.
;
; In:    D1.W  bit number of the attribute, or 0 for all resources
;        A4.L  map handle
; Out:   as NextRes
; Uses:  D0, A2
; Name:  Apple, ResourceMgr.a:2456
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:2456-2458
;---------------------------------------------------------------------------------------------------
FirstRes:
        MOVEQ     #-1,D0                        ; a position before all others
        BRA.S     FNCmn

;---------------------------------------------------------------------------------------------------
; ZNextRes                                                                                  $00DE82
;
; Finds the next resource in the file. Its attributes are not important.
;
; In:    A2.L  pointer to the entry of the current resource
;        A4.L  map handle
; Out:   as NextRes, and D1 = 0
; Uses:  D0, D1, A2
; Name:  Apple, ResourceMgr.a:2459
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:2459-2460
;---------------------------------------------------------------------------------------------------
ZNextRes:
        MOVEQ     #0,D1                         ; no attribute is necessary

;---------------------------------------------------------------------------------------------------
; NextRes                                                                                   $00DE84
;
; Finds the resource that comes after a given resource in the file. The map has no such sequence,
; thus the routine looks at all entries and finds the lowest position above the current one. If 2
; resources have the same position, only the first one in the map counts.
;
; In:    D1.W  bit number of an attribute that the resource must have, or 0 for all resources
;        A2.L  pointer to the entry of the current resource
;        A4.L  map handle
; Out:   Z flag  1 if there is one. If there is none, the N flag is 1
;        A2.L  pointer to its entry. If there is none, not a correct pointer
;        D0.L  its position in the data of the file
; Uses:  D0, A2
; Name:  Apple, ResourceMgr.a:2461
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:2461-2508
;---------------------------------------------------------------------------------------------------
NextRes:
        MOVE.L    rLocn(A2),D0
        AND.L     Lo3Bytes,D0                   ; without the attributes in the high byte
FNCmn:
        ; FirstRes comes here with D0 = -1.
        MOVEM.L   D2-D7/A3,-(SP)
        MOVE.L    D0,D2                         ; D2 = position of the current resource
        BSR.W     GetRsrcCnt                    ; A2 = first entry, D4 = number of entries less 1
        BMI.S     NextRes.none
        ; D6 = nearest entry that the loop found, D7 = its position. At the start, D6 is not an
        ; entry: it is 4 less than the address of MinusOne. Thus the rLocn of this dummy entry is
        ; -1, and the last compare finds that there is no resource.
        LEA       MinusOne,A3
        SUBQ.L    #rLocn,A3
        MOVE.L    A3,D6
        MOVEQ     #-1,D7
        LSR.L     #1,D7                         ; D7 = $7FFFFFFF
        TST.W     D1                            ; must the resource have an attribute?
        BEQ.S     NextRes.anyentry              ; no
NextRes.entry:
        BTST      D1,rAttr(A2)
        BEQ.S     NextRes.next                  ; it does not have the attribute
        MOVE.L    rLocn(A2),D0
        AND.L     Lo3Bytes,D0
        CMP.L     D0,D2
        BGE.S     NextRes.next                  ; not after the current one
        CMP.L     D0,D7
        BLE.S     NextRes.next                  ; the other one is nearer
        MOVE.L    D0,D7
        MOVE.L    A2,D6
NextRes.next:
        ADDA.W    #reSize,A2
        DBF       D4,NextRes.entry
        BRA.S     NextRes.end
        ; The same loop without the test of the attribute.
NextRes.anyentry:
        MOVE.L    rLocn(A2),D0
        AND.L     Lo3Bytes,D0
        CMP.L     D0,D2
        BGE.S     NextRes.anynext               ; not after the current one
        CMP.L     D0,D7
        BLE.S     NextRes.anynext               ; the other one is nearer
        MOVE.L    D0,D7
        MOVE.L    A2,D6
NextRes.anynext:
        ADDA.W    #reSize,A2
        DBF       D4,NextRes.anyentry
        ; Compare the position in the entry with D7. They are the same for an entry of the map. The
        ; dummy entry gives $FFFFFF, which is less than $7FFFFFFF. Then N is 1. MOVEM does not
        ; change the condition codes.
NextRes.end:
        MOVEA.L   D6,A2
        MOVE.L    D7,D0
        MOVE.L    rLocn(A2),D7
        AND.L     Lo3Bytes,D7
        CMP.L     D0,D7
NextRes.none:
        MOVEM.L   (SP)+,D2-D7/A3
        RTS

;---------------------------------------------------------------------------------------------------
; UpdateResFile                                                                             $00DEFC
;
; _UpdateResFile: writes the changed resources and the map of a resource file to the disk. If the
; map has mapCompact, the routine also removes the empty spaces between the resources. For this it
; moves the data down in the file, through one buffer. The buffer is as large as the file, if there
; is memory for it. If not, it is as large as possible, but not less than 1K. A buffer of 1K is on
; the stack. The loop is in VCMPFRM.
;
; There are 2 faults. A changed resource can have an empty handle after a purge. If one is before
; the first empty space, the routine writes the size 0 for it. It then uses the error code of
; _GetHandleSize as the size. D7 is then 105 bytes before its position, and the next write goes into
; the end of the resource before it. For a resource at position 0, D7 is near 16 MB. If the map is
; before the data, MaxRFEOF is too small after the data gets its new start. A resource that goes
; across this end has no last part in the file.
;
; In:    4(SP).W  reference number of the file, or 0 for the System file
; Out:   ResErr  resFNotFound, mapReadErr for a read-only file, or the result of SetRFEOF. An error
;        of a write goes away
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:2540-2763. There the code ignores
;        the override maps to find the file, and FlushResourceCache empties a cache at the end
;---------------------------------------------------------------------------------------------------
UpdateResFile:
        BSR.W     StdMapEntry                   ; A3 = map, A4 = map handle, D6 = number
        BSR.W     ResRW                         ; is the map read-only?
        BEQ.S     UpdateResFile.canwrite
        MOVE.W    #mapReadErr,ResErr
        BRA.W     StdTwoExit
UpdateResFile.canwrite:
        BTST      #mapChanged,mAttr(A0)
        BEQ.W     StdTwoExit                    ; no changes
        BSR.W     SetRFEOF                      ; make the file as large as necessary: is the disk full?
        BMI.W     StdTwoExit                    ; yes, or a different error of _SetEOF
        BCLR      #mapCompact,mAttr(A3)
        BNE.S     UpdateResFile.UpDateCompact   ; there are empty spaces in the file
        ; No empty spaces: write each changed resource to its position.
        MOVEQ     #resChanged,D1
        BSR.W     FirstRes
        BMI.S     UpdateResFile.writemap        ; none
UpdateResFile.writenext:
        BSR.W     WrRsrc
        BSR.W     NextRes
        BEQ.S     UpdateResFile.writenext       ; there is one more
UpdateResFile.writemap:
        BRA.W     WriteMap
        ; Empty spaces: make the file smaller. First look at the positions of the data and the map.
        ; If the map is before the data, the data moves down to the position of the map. Each
        ; position in the map is relative to the start of the data, thus all of them must change.
UpdateResFile.UpDateCompact:
        BSR.W     ZFirstRes
        BMI.W     WriteMap                      ; no resources
        MOVEA.L   (A4),A0
        MOVE.L    (A0),D7                       ; resDataOffset
        SUB.L     resMapOffset(A0),D7
        BCS.S     UpdateResFile.findFirst       ; usual file: the map is after the data
        BSR.W     GetRsrcCnt                    ; A2 = first entry, D4 = number of entries less 1
UpdateResFile.moveentry:
        ADD.L     D7,rLocn(A2)                  ; the attributes in the high byte do not change
        ADDA.W    #reSize,A2
        DBF       D4,UpdateResFile.moveentry
        MOVE.L    resMapOffset(A0),(A0)         ; this is the new start of the data
        BSR.W     ZFirstRes                     ; first resource again
        ; Find the first empty space. D7 = end of the data that is correct to this point. A resource
        ; before this space does not move.
UpdateResFile.findFirst:
        MOVEQ     #0,D7
        BRA.S     UpdateResFile.stFindGap
UpdateResFile.findGap:
        BTST      #resChanged,rAttr(A2)
        BEQ.S     UpdateResFile.onlysize
        BSR.W     WrRsrc                        ; write the changed resource
        MOVEA.L   rHndl(A2),A0
        _GetHandleSize
        BRA.S     UpdateResFile.end
UpdateResFile.onlysize:
        BSR.W     SizeRsrc                      ; D0 = size from the file. No test for an error
UpdateResFile.end:
        ADDQ.L    #lenWdLen,D0                  ; the size long is before the data
        MOVE.L    rLocn(A2),D7
        ADD.L     D0,D7
        AND.L     Lo3Bytes,D7                   ; D7 = end of this resource
        BSR.W     ZNextRes
        BMI.W     wrDtSize                      ; no empty space: only the map can move
UpdateResFile.stFindGap:
        MOVE.L    D7,D0                         ; is there an empty space?
        SUB.L     rLocn(A2),D0
        AND.L     Lo3Bytes,D0                   ; compare 24 bits: the high byte has the attributes
        BEQ.S     UpdateResFile.findGap         ; this resource starts at the end of the one before it
        ; Empty space is before resource A2. Get the buffer. A2 is an offset while the map can move.
        SUBA.L    (A4),A2
        BSR.W     MaxRFEOF                      ; size of the file
        MOVE.L    D0,D3
        _MaxBlock
        CMP.L     D3,D0                         ; largest free block
        BGE.S     UpdateResFile.size
        EXG       D3,D0                         ; D3 = the smaller one of the 2
UpdateResFile.size:
        MOVEQ     #$40,D0                       ; $400 in D0
        ASL.W     #4,D0
        CMP.L     D0,D3
        BGE.S     UpdateResFile.inheap
        MOVE.L    D0,D3
        ; The buffer on the stack. A3 must be a handle in the code below. LINK makes A3 the address
        ; of a long on the stack, and this long then gets the address of the buffer. Thus A3 is the
        ; same as a handle.
        LINK.W    A3,#-$400
        MOVE.L    SP,(A3)                       ; a dummy master pointer
        BRA.S     UpdateResFile.start
UpdateResFile.inheap:
        MOVE.L    D3,D0
        _NewHandle
        _HLock                                  ; it must not move: there are pointers into it
        MOVEA.L   A0,A3                         ; A3 = handle of the buffer
        ; The registers for VCMPFRM. The buffer is empty, and the read position and the write
        ; position are the same.
UpdateResFile.start:
        ADDA.L    (A4),A2
        MOVE.L    (A3),D0
        AND.L     Lo3Bytes,D0                   ; the flags of the master pointer go away
        ADD.L     D0,D3                         ; end of the buffer
        MOVEA.L   D0,A1                         ; end of the data to write
        MOVE.L    A1,D4                         ; end of the data from the file
        MOVE.L    D7,D5                         ; file position for A1
        MOVEA.L   JCmpFrm,A0                    ; VCMPFRM, if no patch changed it
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; VCMPFRM                                                                                   $00DFE6
;
; Removes the empty spaces from a resource file, and then writes the map. It puts one resource after
; the other into the buffer, without space between them. PartWrite writes the full blocks of 512
; bytes to the file. A changed resource that is in memory comes from there, the others from the
; file. This is the last part of UpdateResFile. A patch can replace it through the vector JCmpFrm.
;
; There is a fault here. A3 is the handle of the buffer, not a pointer into the map. But RestRegs
; adds the movement of the map to A3 after each read and write. If the map moves in a call, A3 is
; incorrect. PartWrite can then move a very large number of bytes from an incorrect address, and
; UpdateResFile does not return. The map can move when the disk is not in the drive: the Disk Switch
; alert draws text, and the Font Manager can then load a font.
;
; In:    A1.L  in the buffer: end of the data to write
;        A2.L  entry of the current resource
;        A3.L  handle of the buffer, or a dummy handle if the buffer is on the stack
;        A4.L  map handle
;        A6.L  frame of StdEntry_RMGR
;        D3.L  end of the buffer
;        D4.L  in the buffer: end of the bytes from the file. The bytes from A1 to D4 come next
;        D5.L  position in the file of the byte that is at A1
;        D6.W  reference number of the file
;        D7.L  position in the file for the start of the buffer
;        All positions are relative to the start of the data
; Out:   none
; Uses:  D0-D7, A0-A4, A6, SP, and what ResErrProc changes. D1-D7, A1-A4 and A6 get the values of
;        the program
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:2712-2763
;---------------------------------------------------------------------------------------------------
VCMPFRM:
        BTST      #resChanged,rAttr(A2)
        BEQ.S     VCMPFRM.fromdisk
        BSR.S     CmpFrmMem                     ; from memory
        BPL.S     VCMPFRM.next                  ; a purged resource must come from the file
VCMPFRM.fromdisk:
        BSR.W     CmpFrmDsk
VCMPFRM.next:
        BSR.W     ZNextRes
        BEQ.S     VCMPFRM
        ; Write the last part of the buffer.
        MOVE.L    A1,D0
        SUB.L     (A3),D0                       ; number of bytes
        AND.L     Lo3Bytes,D0
        MOVE.L    (A3),D1                       ; start of the buffer
        MOVEA.L   (A4),A0
        MOVE.L    D7,D2
        ADD.L     (A0),D2                       ; resDataOffset: position in the file
        BSR.W     WrData
        ADD.L     D0,D7                         ; D7 = size of all the data
        ; Release the buffer. An address above SP is the dummy handle on the stack.
        CMPA.L    SP,A3
        BHI.S     VCMPFRM.onstack
        MOVEA.L   A3,A0
        _DisposHandle
        BRA.S     VCMPFRM.setsize
VCMPFRM.onstack:
        UNLK      A3
VCMPFRM.setsize:
        MOVEA.L   (A4),A3                       ; A3 = the map
wrDtSize:
        MOVE.L    D7,dataSize(A3)
WriteMap:
        ; Write the map after the data, and a new header, if the map has changes.
        BCLR      #mapChanged,mAttr(A3)
        BEQ.S     VCMPFRM.UpdateResExit
        MOVE.L    dataSize(A3),D2
        ADD.L     (A3),D2                       ; resDataOffset
        MOVE.L    D2,resMapOffset(A3)           ; the map starts at the end of the data
        MOVE.L    mapSize(A3),D0
        MOVE.L    A3,D1
        BSR.W     WrData
        ; A bug: D1 is the address of the map before the write. If the map moved in that write, the
        ;        header comes from the initial position.
        MOVEQ     #hdrSize,D0                   ; the first 16 bytes of the map are the header of the file
        BSR.W     WrDataSt                      ; write it at position 0
        BSR.W     SetRFEOF                      ; the file can become smaller
VCMPFRM.UpdateResExit:
        BRA.W     StdTwoExit                    ; remove the 2 bytes of arguments and return from the trap

;---------------------------------------------------------------------------------------------------
; CmpFrmMem                                                                                 $00E04E
;
; Copies a changed resource from memory into the buffer of VCMPFRM, with its size before it. If the
; resource is larger than the space in the buffer, the routine writes the buffer and copies the next
; part, until the last byte.
;
; In:    the registers of VCMPFRM
; Out:   N flag  1 if the resource is not in memory. Then the routine adds nothing to the buffer
;        A1, D4, D5, D7  changed
; Uses:  D0-D2, D4, D5, D7, A0-A3. A2 and A3 change only if the map moves
; Name:  Apple, ResourceMgr.a:2792
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:2792-2822
;---------------------------------------------------------------------------------------------------
CmpFrmMem:
        BSR.W     PartWrite                     ; make space in the buffer
        MOVEA.L   rHndl(A2),A0
        _GetHandleSize
        TST.L     D0
        BMI.W     NotFound                      ; purged
        BSR.S     RLocnNew                      ; its new position goes into the map
        BSR.S     WriteSize                     ; the size long
        MOVE.L    D0,D2                         ; D2 = end of the resource, if it goes to A1
        ADD.L     A1,D2
        CMP.L     D2,D4
        MOVEA.L   (A0),A0                       ; A0 = the data
        BGE.S     Ptr1Exit                      ; it ends before D4: one copy
        ; The resource ends after the bytes from the file. Copy it in parts. D1 = offset in the
        ; resource, D2 = remaining bytes.
        MOVE.L    D0,D2
        MOVEQ     #0,D1
CmpFrmMem.part:
        MOVEA.L   rHndl(A2),A0                  ; the address again, because memory can move
        MOVEA.L   (A0),A0
        ADDA.L    D1,A0
        MOVE.L    D3,D0                         ; end of the buffer
        SUB.L     A1,D0                         ; D0 = free space
        CMP.L     D2,D0
        BGE.S     CmpFrmMem.last                ; the last part
        ADD.L     D0,D1
        SUB.L     D0,D2
        BSR.S     CopyOverReadAhead             ; copy D0 bytes
        BSR.W     PartWrite                     ; write the buffer
        BRA.S     CmpFrmMem.part
CmpFrmMem.last:
        MOVE.L    D2,D0

;---------------------------------------------------------------------------------------------------
; CopyOverReadAhead                                                                         $00E08E
;
; Copies bytes to the end of the data to write in the buffer. The bytes from the file that were
; after it are then not correct, thus D4 becomes A1. The NOP is the remainder of a branch to the
; next instruction. In a subsequent source of Apple this branch is a comment (ResourceMgr.a:2823).
;
; In:    A0.L  address of the bytes
;        D0.L  number of bytes
;        the registers of VCMPFRM
; Out:   A1, D4, D5  changed
; Uses:  D4, D5, A1
; Name:  ours, @8 in ResourceMgr.a:2822
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:2822-2823
;
;---------------------------------------------------------------------------------------------------
CopyOverReadAhead:
        MOVE.L    A1,D4
        NOP

;---------------------------------------------------------------------------------------------------
; Ptr1Exit                                                                                  $00E092
;
; Copies bytes to the end of the data to write in the buffer, if they are not there, and moves the
; pointers after them.
;
; In:    A0.L  address of the bytes
;        D0.L  number of bytes
;        the registers of VCMPFRM
; Out:   A1, D4, D5  changed
; Uses:  D4, D5, A1
; Name:  Apple, ResourceMgr.a:2848
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:2848-2853
;---------------------------------------------------------------------------------------------------
Ptr1Exit:
        CMPA.L    A0,A1
        BEQ.S     Ptr2Exit                      ; they are at the correct address
        MOVE.L    D0,-(SP)
        _BlockMove
        MOVE.L    (SP)+,D0

;---------------------------------------------------------------------------------------------------
; Ptr2Exit                                                                                  $00E09C
;
; Moves the pointers of the buffer after D0 new bytes. Here A1 and D5 change together, thus D5
; stays the file position of the byte at A1.
;
; In:    D0.L  number of bytes
;        the registers of VCMPFRM
; Out:   A1, D4, D5  changed
; Uses:  D4, D5, A1
; Name:  Apple, ResourceMgr.a:2854
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:2854-2861
;---------------------------------------------------------------------------------------------------
Ptr2Exit:
        ADD.L     D0,D5
        ADDA.L    D0,A1
Ptr3Exit:
        ; The end of the bytes from the file is never before A1.
        CMP.L     A1,D4
        BGE.S     Ptr2Exit.done
        MOVE.L    A1,D4
Ptr2Exit.done:
        RTS                                     ; N is clear here, because an address is positive

;---------------------------------------------------------------------------------------------------
; RLocnNew                                                                                  $00E0A8
;
; Sets the position of a resource in its map entry to its position in the smaller file. It also
; clears resChanged, because the resource goes to the file now.
;
; In:    A1.L  in the buffer: where the resource goes
;        A2.L  its entry
;        A3.L  handle of the buffer
;        D7.L  position in the file for the start of the buffer
; Out:   the entry
; Uses:  none
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:2881-2892
;---------------------------------------------------------------------------------------------------
RLocnNew:
        MOVEM.L   D0-D1/A0,-(SP)
        MOVEQ     #-3,D1                        ; all bits but resChanged
        LEA       rAttr(A2),A0
        AND.B     (A0),D1                       ; D1 = the attributes
        MOVE.L    A1,D0
        SUB.L     (A3),D0                       ; offset in the buffer
        ADD.L     D7,D0                         ; position in the file
        MOVE.L    D0,(A0)                       ; this also writes the high byte
        MOVE.B    D1,(A0)                       ; the attributes again
        MOVEM.L   (SP)+,D0-D1/A0
        RTS

;---------------------------------------------------------------------------------------------------
; WriteZero                                                                                 $00E0C4
;
; Writes the size 0 into the buffer: a resource without data.
;
; In:    the registers of VCMPFRM
; Out:   D0.L  0
;        A1, D4, D5  changed
; Uses:  D0, D4, D5, A1
; Name:  Apple, ResourceMgr.a:2912
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:2912-2913
;
;---------------------------------------------------------------------------------------------------
WriteZero:
        MOVEQ     #0,D0

;---------------------------------------------------------------------------------------------------
; WriteSize                                                                                 $00E0C6
;
; Writes the size of a resource into the buffer, one byte at a time, because the address can be odd.
; The 4 ROLs bring D0 back to its value.
;
; In:    D0.L  size
;        the registers of VCMPFRM
; Out:   A1, D4, D5  changed
; Uses:  D4, D5, A1
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:2914-2922
;---------------------------------------------------------------------------------------------------
WriteSize:
        MOVE.L    D1,-(SP)
        MOVEQ     #3,D1
WriteSize.byte:
        ROL.L     #8,D0
        MOVE.B    D0,(A1)+
        DBF       D1,WriteSize.byte
        ADDQ.L    #4,D5                         ; D5 moves with A1
        MOVE.L    (SP)+,D1
        BRA.S     Ptr3Exit

;---------------------------------------------------------------------------------------------------
; CmpFrmDsk                                                                                 $00E0D8
;
; Copies a resource from its position in the file into the data to write in the buffer. This is for
; a resource without changes, or a purged one. The routine reads more if the buffer has only a part.
;
; There is a bug. If the file ends in the resource, the routine sets ResErr to mapReadErr. But each
; write after that sets ResErr again, to the result of the write. An error of a read also goes away.
; Thus UpdateResFile gives no error, and the file has a damaged resource.
;
; In:    the registers of VCMPFRM
; Out:   A1, D4, D5, D7  changed
;        ResErr  mapReadErr if the file ends in the resource, or the last result of a read or write
; Uses:  D0, D2, D4, D5, D7, A0-A3. A2 and A3 change only if the map moves
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:2953-3012
;---------------------------------------------------------------------------------------------------
CmpFrmDsk:
        MOVE.L    rLocn(A2),D0
        AND.L     Lo3Bytes,D0
        SUB.L     D5,D0                         ; D0 = distance from the byte at A1 to the resource
        BGE.S     CmpFrmDsk.ahead
        ; The resource starts before the read position, thus the map is not correct: 2 resources use
        ; the same bytes. Give this one no data.
        BSR.W     PartWrite
        BSR.S     RLocnNew
        BRA.S     WriteZero
        ; Is the size long in the buffer? If not, write the buffer and read from the position of the
        ; resource.
CmpFrmDsk.ahead:
        ADD.L     A1,D0
        ADDQ.L    #lenWdLen,D0                  ; D0 = address after the size long
        CMP.L     D0,D4
        BGE.S     CmpFrmDsk.havesize            ; it is in the buffer
        BSR.W     PartWrite
        MOVE.L    rLocn(A2),D0
        AND.L     Lo3Bytes,D0
        MOVE.L    D0,D5                         ; the read position
        BSR.S     PartRead
        ; A0 = address of the resource in the buffer.
CmpFrmDsk.havesize:
        MOVE.L    rLocn(A2),D0
        BSR.S     RLocnNew                      ; the new position goes into the map. D0 does not change
        SUB.L     D5,D0
        AND.L     Lo3Bytes,D0                   ; the attributes go away
        MOVEA.L   A1,A0
        ADDA.L    D0,A0
        BSR.W     OddSize                       ; D0 = size, A0 = after the size long
        ADDQ.L    #lenWdLen,D0                  ; copy the size long also
        SUBQ.L    #lenWdLen,A0
        MOVE.L    D0,D2
        ADD.L     A0,D2                         ; end of the resource
        CMP.L     D2,D4
        BGE.W     Ptr1Exit                      ; all of it is in the buffer: one copy
        ; Only a part is in the buffer. D5 moves across the empty space. Then copy the part that is
        ; there. D2 = remaining bytes.
        ADD.L     A0,D5
        SUB.L     A1,D5
        AND.L     Lo3Bytes,D5
        MOVE.L    D0,D2
        MOVE.L    D4,D0
        SUB.L     A0,D0                         ; number of bytes in the buffer
        BSR.W     Ptr1Exit
        MOVE.L    A1,D4                         ; the buffer has no more bytes from the file
CmpFrmDsk.more:
        BSR.S     PartWrite                     ; make space
        BSR.S     PartRead                      ; read the next part to A1
        BEQ.S     CmpFrmDsk.short               ; end of the file
        SUB.L     D0,D2                         ; less the bytes of the part before
        MOVEA.L   A1,A0                         ; A0 = end of the resource
        ADDA.L    D2,A0
        CMP.L     A0,D4
        BGE.S     CmpFrmDsk.rest                ; all of the rest is in the buffer
        MOVE.L    D4,D0
        SUB.L     A1,D0
        BSR.W     Ptr2Exit                      ; the bytes are at the correct address: only move the pointers
        BRA.S     CmpFrmDsk.more
CmpFrmDsk.rest:
        MOVE.L    A0,D0
        SUB.L     A1,D0
        BRA.W     Ptr2Exit
CmpFrmDsk.short:
        MOVE.W    #mapReadErr,ResErr
        BRA.W     Ptr3Exit

;---------------------------------------------------------------------------------------------------
; PartRead                                                                                  $00E166
;
; Reads from the file into the buffer after the data to write, until the buffer is full or the file
; ends.
;
; In:    the registers of VCMPFRM
; Out:   D4.L  in the buffer: end of the bytes from the file
;        Z flag  set if there are no more bytes in the file
;        ResErr
; Uses:  D4, A2, A3. A2 and A3 change only if the map moves
; Name:  Apple, ResourceMgr.a:3038
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:3038-3060
;---------------------------------------------------------------------------------------------------
PartRead:
        MOVEM.L   D0-D2/A0,-(SP)
        BSR.W     MaxRFEOF                      ; D0 = size of the fork
        MOVEA.L   (A4),A0
        SUB.L     D5,D0
        SUB.L     (A0),D0                       ; less the start of the data: D0 = bytes after the read position
        AND.L     Lo3Bytes,D0
        MOVE.L    D3,D1
        SUB.L     A1,D1                         ; D1 = free space in the buffer
        CMP.L     D1,D0
        BLE.S     PartRead.size
        MOVE.L    D1,D0
PartRead.size:
        MOVE.L    A1,D1                         ; address for the bytes
        MOVE.L    D5,D2
        ADD.L     (A0),D2                       ; position in the file
        MOVE.L    A1,D4
        ADD.L     D0,D4                         ; end of the new bytes
        AND.L     Lo3Bytes,D4
        BSR.W     RdData_RMGR
        TST.L     D0                            ; the number of bytes
        MOVEM.L   (SP)+,D0-D2/A0                ; the condition codes do not change
        RTS

;---------------------------------------------------------------------------------------------------
; PartWrite                                                                                 $00E19C
;
; Writes the full part of the compaction buffer to the resource file. The write stops at a 512-byte
; boundary of the file. Thus the next write starts on a block. The bytes that stay move to the start
; of the buffer. The routine does not write if the data ends before the next boundary. It does not
; look at the error of the write.
;
; In:    A1.L  end of the compacted data in the buffer
;        A3.L  address of the buffer pointer: the buffer is a locked handle or a stack frame
;        A4.L  handle of the resource map
;        A6.L  frame of StdEntry_RMGR
;        D4.L  end of all data in the buffer
;        D6.W  reference number of the resource file
;        D7.L  offset of the buffer start in the resource data of the file
; Out:   A1, D4  less by the number of bytes that it writes
;        D7.L  more by the same number
;        ResErr  the result of the write, if there was a write
; Uses:  D4, D7, A0-A3. A2 and A3 change only if the map moves
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:3083-3114
;---------------------------------------------------------------------------------------------------
PartWrite:
        MOVEM.L   D0-D2,-(SP)
        MOVE.L    A1,D0
        SUB.L     (A3),D0                       ; D0 = number of bytes before the end of the compacted data
        AND.L     Lo3Bytes,D0                   ; without the flag bits of the master pointer
        BEQ.S     PartWrite.done                ; the buffer is empty
        ; D0 becomes the number of bytes up to the last block boundary.
        MOVEA.L   (A4),A0                       ; the map starts with resDataOffset
        MOVE.L    D7,D2
        ADD.L     (A0),D2                       ; D2 = file position of the buffer start
        ADD.L     D2,D0                         ; file position of the data end
        ANDI.W    #$FE00,D0                     ; back to a 512-byte boundary
        SUB.L     D2,D0                         ; D0 = number of bytes to write
        BLE.S     PartWrite.done                ; no boundary in the data: keep it for the next write
        MOVE.L    (A3),D1
        BSR.W     WrData                        ; keeps D0
        ADD.L     D0,D7                         ; the buffer starts after these bytes in the file
        SUBA.L    D0,A1
        SUB.L     D0,D4
        ; Move the bytes that stay to the start of the buffer.
        MOVE.L    A1,-(SP)
        MOVEA.L   (A3),A1
        MOVEA.L   (A3),A0
        ADDA.L    D0,A0                         ; source: the first byte that is not in the file
        ADD.L     D4,D0
        SUB.L     A0,D0                         ; D0 = initial end of all data - source
        AND.L     Lo3Bytes,D0
        _BlockMove
        MOVEA.L   (SP)+,A1
PartWrite.done:
        MOVEM.L   (SP)+,D0-D2
        RTS

;---------------------------------------------------------------------------------------------------
; CloseResFile                                                                              $00E1E0
;
; Closes a resource file. The routine writes the changes to the file, releases its resources,
; removes its map from the chain of maps, and closes the file. Number 0 is the System file: all
; other resource files close first. With the real number of the System file, they do not close, but
; their maps go out of the chain. If the System file closes, the map of the ROM is the only map in
; the chain.
;
; In:    4(SP).W  reference number of the file, 0 = the System file
; Out:   ResErr  resFNotFound, or an error from UpdateResFile or Close
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:3135-3229. The SE has no test for files that must stay
;        open
;---------------------------------------------------------------------------------------------------
CloseResFile:
        ; A font can go away with the file. LastSPExtra = -1 makes the Font Manager find its font
        ; again at the next call.
        MOVE.L    MinusOne,LastSPExtra
        MOVE.W    HSCMapRNum,D0
        CMP.W     4(SP),D0
        ; A bug: the cache stays if a different file closes. If that file is above this one, the
        ; index
        ;        of each resource in this file changes. GIRIndex is then not correct.
        ;        For the argument 0 the cache also stays, because the number of the System file is
        ;        not 0.
        BNE.S     CloseResFile.cacheOK          ; the cached resource is in a different file
        CLR.L     HSCHandle                     ; empty the cache
CloseResFile.cacheOK:
        TST.W     4(SP)
        BNE.S     CloseResFile.ClsRFile         ; a file number, not 0
        BSR.W     CloseFiles                    ; close all files but the System file
CloseResFile.ClsRFile:
        BSR.W     StdMapEntry                   ; A4 = the map, D6 = its number. If there is no such map, this call does not come back
        MOVE.W    D6,-(SP)
        _UpdateResFile                          ; write the changes
        ; Dispose of each resource in memory. The loop calls DisposHandle directly and not through
        ; the trap, because a file can have many resources.
        MOVEQ     #$23,D0                       ; the number of the trap _DisposHandle
        _GetTrapAddress                         ; A0 = its address
        BSR.W     GetRsrcCnt                    ; A2 = first entry, D4 = number of entries - 1
        BMI.S     CloseResFile.unlink           ; no resources
        MOVEA.L   A0,A4                         ; GetMap_RMGR gives A4 the map again
        ADDQ.W    #rHndl,A2                     ; A2 = the handle field of the entry
CloseResFile.nextRes:
        MOVE.L    (A2)+,D0
        BEQ.S     CloseResFile.noHandle         ; not in memory
        MOVEA.L   D0,A0
        JSR       (A4)
CloseResFile.noHandle:
        ADDQ.W    #reSize-4,A2                  ; to the handle of the next entry
        DBF       D4,CloseResFile.nextRes
        ; Remove the map from the chain.
CloseResFile.unlink:
        BSR.W     GetMap_RMGR                   ; D0 = handle of the map before this one, or 0
        MOVEA.L   mNext(A3),A0                  ; A0 = the map after this one
        TST.L     D0
        BNE.S     CloseResFile.notTop           ; there is a map before this one
        MOVE.L    A0,TopMapHndl
        BRA.S     CloseResFile.curMap
CloseResFile.notTop:
        MOVEA.L   D0,A1
        MOVEA.L   (A1),A1
        MOVE.L    A0,mNext(A1)
CloseResFile.curMap:
        CMPA.L    SysMapHndl,A4
        BNE.S     CloseResFile.notSys           ; not the System map
        ; The System file closes. The map of the ROM becomes the only map. One pointer sets
        ; TopMapHndl, SysMapHndl, SysMap and CurMap.
        LEA       TopMapHndl,A0
        MOVE.L    ROMMapHndl,(A0)+              ; TopMapHndl
        MOVE.L    ROMMapHndl,(A0)+              ; SysMapHndl
        MOVE.L    OneOne,(A0)+                  ; SysMap = 1 and CurMap = 1, the number of the ROM map
        MOVEA.L   ROMMapHndl,A0
        MOVEA.L   (A0),A0
        CLR.L     mNext(A0)
        BRA.S     CloseResFile.closeIt
CloseResFile.notSys:
        CMP.W     CurMap,D6
        BNE.S     CloseResFile.closeIt          ; not the current map
        ; The next map in the chain becomes the current map. There is always one, because the System
        ; map is the last.
        MOVEA.L   (A0),A0
        MOVE.W    mRefNum(A0),CurMap
CloseResFile.closeIt:
        BSR.W     SetFileIO                     ; A0 = parameter block with the number from D6
        _Close
        BEQ.S     CloseResFile.freeMap          ; no error: keep the result of the update
        MOVE.W    D0,ResErr
CloseResFile.freeMap:
        MOVEA.L   A4,A0                         ; the map goes away also after an error
        _DisposHandle
        BRA.W     StdTwoExit

;---------------------------------------------------------------------------------------------------
; Count1Resources                                                                           $00E280
;
; The same as CountResources, but only for the current resource file. The flag is good for one call:
; each exit clears it.
;
; In:    4(SP).L  resource type
; Out:   8(SP).W  number of resources
;        ResErr  0
; Uses:  D0, A0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:3245-3246
;---------------------------------------------------------------------------------------------------
Count1Resources:
        ST        ResOneDeep                    ; continue in CountResources

;---------------------------------------------------------------------------------------------------
; CountResources                                                                            $00E284
;
; Counts the resources of one type in all open resource files. If 2 files have the same resource, it
; counts 2 times.
;
; In:    4(SP).L  resource type
; Out:   8(SP).W  number of resources
;        ResErr  0
; Uses:  D0, A0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:3247-3262. That source uses a resource cache that the SE
;        does not have
;---------------------------------------------------------------------------------------------------
CountResources:
        BSR.W     StdEntry_RMGR                 ; A0 = the arguments
        MOVE.L    (A0),D3                       ; D3 = type, for TypeScan
        MOVEQ     #0,D1                         ; the count
        BSR.W     GetTopMap
CountResources.nextMap:
        BSR.W     TypeScan                      ; A2 = the entry of the type
        BMI.S     CountResources.endMap         ; this file does not have the type
        ADD.W     tCount(A2),D1
        ADDQ.W    #1,D1                         ; tCount is the number - 1
CountResources.endMap:
        BSR.W     NextMap
        BEQ.S     CountResources.nextMap        ; there is one more map
        MOVE.W    D1,crsResult(A6)
        BRA.W     StdFourExit

;---------------------------------------------------------------------------------------------------
; Get1IndResource                                                                           $00E2AA
;
; The same as GetIndResource, but only for the current resource file.
;
; In:    4(SP).W  index, 1 = the first resource
;        6(SP).L  resource type
; Out:   $A(SP).L  handle of the resource, or 0. For an index of 0 or less, the value of the caller
;        ResErr  resNotFound if the index is not correct, or an error of the load
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:3280-3281
;---------------------------------------------------------------------------------------------------
Get1IndResource:
        ST        ResOneDeep                    ; continue in GetIndResource

;---------------------------------------------------------------------------------------------------
; GetIndResource                                                                            $00E2AE
;
; Gives the resource of a type by its index, from 1 to the result of CountResources. The index
; counts through all open files, the top file first. A program usually calls this in a loop: 1, 2,
; 3. Thus the routine keeps the next index. If that index comes, it uses the entry after the cached
; one and does not start again at the top map.
; The fast path has a fault. A call with an index that is too
; large sets GIRIndex, but the cache stays at a resource from before. If the next index is 1 more,
; and the cached resource has this type, that call gets the resource after it, if there is one, and
; no error. For an
; index of 0 or less, the
; routine does not clear the result. The 1994 source clears it first.
;
; In:    4(SP).W  index, 1 = the first resource
;        6(SP).L  resource type
; Out:   $A(SP).L  handle of the resource, or 0. For an index of 0 or less, the value of the caller
;        ResErr  resNotFound if the index is not correct, or an error of the load
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:3282-3352 has the same arguments, but a different search
;---------------------------------------------------------------------------------------------------
GetIndResource:
        BSR.W     StdEntry_RMGR
        MOVE.W    (A0)+,D7
        BLE.W     GetIndResource.get1IndErrExit ; 0 or negative: no such resource, and the result is not cleared
        MOVE.L    (A0)+,D3
        CLR.L     (A0)+                         ; the result if there is no such resource
        ; Is this the next step of a loop? The flag for one file, the type and the index must be the
        ; same, and the cache must hold a resource.
        ; A bug: the code does not compare the current file. After UseResFile, Get1IndResource with
        ;        the next index gives a resource of the file before. The same occurs if RomMapInsert
        ;        changes between the calls.
        MOVE.B    ResOneDeep,D0
        CMP.B     GIROneDeep,D0                 ; one file or all files
        BNE.S     GetIndResource.search
        TST.L     HSCHandle                     ; 0: the cache is empty
        BEQ.S     GetIndResource.search
        CMP.L     HSCRType,D3
        BNE.S     GetIndResource.search
        CMP.W     GIRIndex,D7
        BNE.S     GetIndResource.search
        ; Yes. Use the entry after the cached one.
        ADDQ.W    #1,GIRIndex
        ; RestoreCache gives an error if the cached handle is in no map. This code does not look at
        ; the error.
        BSR.W     RestoreCache                  ; A2 = the cached entry, D4 = number of entries after it
        TST.W     D4
        BEQ.S     GetIndResource.nextFile       ; it was the last of its type in this map
        SUBQ.W    #1,D4
        ADDA.W    #reSize,A2                    ; the entry after it
        BRA.S     GetIndResource.found
GetIndResource.nextFile:
        MOVEQ     #0,D7                         ; the first of this type in one of the next maps
        BRA.S     GetIndResource.endMap
        ; No. Find the resource from the top map.
GetIndResource.search:
        MOVE.B    D0,GIROneDeep
        MOVE.W    D7,GIRIndex
        ADDQ.W    #1,GIRIndex                   ; the index that the fast path accepts
        SUBQ.W    #1,D7                         ; D7 counts from 0
        BSR.W     GetTopMap
GetIndResource.nextMap:
        BSR.W     TypeScan
        BMI.S     GetIndResource.endMap         ; this map does not have the type
        BSR.W     SkipToEntry                   ; A2 = first entry, D4 = number of entries - 1
        CMP.W     D7,D4
        BMI.S     GetIndResource.skipMap        ; the resource is in one of the next maps
        SUB.W     D7,D4                         ; D4 = number of entries after this one
        ADD.W     D7,D7                         ; A2 = A2 + 12 * D7, the size of an entry
        ADD.W     D7,D7
        ADDA.W    D7,A2                         ; 4 * D7
        ADD.W     D7,D7
        ADDA.W    D7,A2                         ; 8 * D7
        BRA.S     GetIndResource.found
GetIndResource.skipMap:
        SUB.W     D4,D7                         ; subtract the entries of this map from the index
        SUBQ.W    #1,D7
GetIndResource.endMap:
        BSR.W     NextMap
        BEQ.S     GetIndResource.nextMap
        BMI.S     GetIndResource.get1IndErrExit ; no more maps. This branch always goes
GetIndResource.found:
        BSR.W     SaveIndCache                  ; keep the position for the next call, and keep GIRIndex
        BSR.W     CheckLoad                     ; A0 = the handle. Load the data if ResLoad is on
        MOVE.L    A0,grsResult(A6)
        MOVE.L    A0,HSCHandle                  ; the cache is correct from here
        BRA.S     GetIndResource.get1IndOut
GetIndResource.get1IndErrExit:
        MOVE.W    #resNotFound,ResErr           ; the index is too large, 0 or negative
GetIndResource.get1IndOut:
        BRA.W     StdSixExit

;---------------------------------------------------------------------------------------------------
; Count1Types                                                                               $00E346
;
; The same as CountTypes, but only for the current resource file.
;
; In:    none
; Out:   4(SP).W  number of types
;        ResErr  0
; Uses:  D0, A0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:3369-3370
;---------------------------------------------------------------------------------------------------
Count1Types:
        ST        ResOneDeep                    ; continue in CountTypes

;---------------------------------------------------------------------------------------------------
; CountTypes                                                                                $00E34A
;
; Counts the different resource types in all open resource files.
;
; In:    none
; Out:   4(SP).W  number of types
;        ResErr  0
; Uses:  D0, A0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:3371-3376
;---------------------------------------------------------------------------------------------------
CountTypes:
        BSR.W     StdEntry_RMGR
        BSR.S     CountITypes                   ; D7 = number, and the types are on the stack
        UNLK      A6                            ; remove the types. A6 is the first frame again
        MOVE.W    D7,ctyResult(A6)
        BRA.W     StdZeroExit

;---------------------------------------------------------------------------------------------------
; CountITypes                                                                               $00E35A
;
; Makes a list of the different resource types on the stack. It comes back with the list there: 4
; bytes for each type, and the type that it found last is at (SP). The trick is one more LINK,
; without local space. The caller does UNLK A6 to remove the list, and does not have to know its
; size.
;
; In:    ResOneDeep  not 0 = only the current map
; Out:   D7.W  number of types
;        (SP).L  the list of types
;        A6.L  frame of the list. The frame of the caller is its link
; Uses:  D0, D3, D5, D6, D7, A0, A1, A2, A3, A4, A6, SP
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:3391-3416
;---------------------------------------------------------------------------------------------------
CountITypes:
        MOVEA.L   (SP)+,A0                      ; return address: the list goes to its position
        LINK.W    A6,#0
        MOVEQ     #0,D7                         ; the list is empty
        BSR.W     GetTopMap
CountITypes.nextMap:
        BSR.W     GetTypes                      ; A2 = first type, D5 = number of types - 1
        BMI.S     CountITypes.endMap            ; the map is empty
CountITypes.nextType:
        MOVE.L    (A2),D3
        ; Is the type in the list?
        MOVEA.L   SP,A1
        MOVE.W    D7,D0
        SUBQ.W    #1,D0
        BMI.S     CountITypes.new               ; the list is empty
CountITypes.compare:
        CMP.L     (A1)+,D3
        DBEQ      D0,CountITypes.compare
        BEQ.S     CountITypes.known             ; yes
CountITypes.new:
        MOVE.L    D3,-(SP)                      ; add it to the list
        ADDQ.W    #1,D7
CountITypes.known:
        ADDQ.L    #tSize,A2
        DBF       D5,CountITypes.nextType
CountITypes.endMap:
        BSR.W     NextMap
        BEQ.S     CountITypes.nextMap
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; Get1IndType                                                                               $00E390
;
; The same as GetIndType, but only for the current resource file.
;
; In:    4(SP).W  index, 1 to the result of Count1Types
;        6(SP).L  address of a long for the type
; Out:   the long at that address: the type, or 0
;        ResErr  0
; Uses:  D0, A0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:3433-3434
;---------------------------------------------------------------------------------------------------
Get1IndType:
        ST        ResOneDeep                    ; continue in GetIndType

;---------------------------------------------------------------------------------------------------
; GetIndType                                                                                $00E394
;
; Gives a resource type by its index. The list is in opposite order: index 1 is the last new type in
; the maps. Each call makes the list again. If the index is not correct, the type is 0 and ResErr
; stays 0.
;
; In:    4(SP).W  index, 1 to the result of CountTypes
;        6(SP).L  address of a long for the type
; Out:   the long at that address: the type, or 0
;        ResErr  0
; Uses:  D0, A0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:3435-3449
;---------------------------------------------------------------------------------------------------
GetIndType:
        BSR.W     StdEntry_RMGR
        MOVE.W    (A0)+,D2                      ; index
        MOVE.L    (A0),D1                       ; address of the result. CountITypes keeps D1 and D2
        BSR.S     CountITypes                   ; the list is at (SP), D7 = number of types
        MOVEA.L   D1,A0
        CLR.L     (A0)                          ; the result, if the index is not correct
        SUBQ.W    #1,D2
        BMI.S     GetIndType.done               ; index 0 or negative
        CMP.W     D2,D7
        BLE.S     GetIndType.done               ; more than the number of types
        ASL.W     #2,D2                         ; 4 bytes for each type
        MOVE.L    0(SP,D2.W),(A0)
GetIndType.done:
        UNLK      A6                            ; remove the list
        BRA.W     StdSixExit

;---------------------------------------------------------------------------------------------------
; Unique1ID                                                                                 $00E3B6
;
; The same as UniqueID, but the ID is unique only in the current resource file.
;
; In:    4(SP).L  resource type
;        A5.L  pointer to the pointer to the QuickDraw variables: Random has its seed there
; Out:   8(SP).W  the ID
;        ResErr  0
; Uses:  D0, A0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:3466-3467
;---------------------------------------------------------------------------------------------------
Unique1ID:
        ST        ResOneDeep                    ; continue in UniqueID

;---------------------------------------------------------------------------------------------------
; UniqueID                                                                                  $00E3BA
;
; Gives a resource ID that no resource of this type has in an open file. The routine tries random
; numbers from 0 to 32767 until one is free. The result can be less than 128, and also 0. Inside
; Macintosh tells the program to call again for such a result. A patch and the source of 1994 give
; only 128 or more (ResourceMgrPatches.a:446-465).
;
; In:    4(SP).L  resource type
;        A5.L  pointer to the pointer to the QuickDraw variables: Random has its seed there
; Out:   8(SP).W  the ID
;        ResErr  0
; Uses:  D0, A0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:3468-3493
;---------------------------------------------------------------------------------------------------
UniqueID:
        BSR.W     StdEntry_RMGR
        MOVE.W    Ticks+2,D7                    ; the low word of the time
UniqueID.nextTry:
        BSR.W     GetTopMap
        SUBQ.W    #2,SP                         ; space for the result of Random
        _Random
        ADD.W     (SP)+,D7
        ANDI.W    #$7FFF,D7                     ; not negative
        MOVE.L    uidType(A6),D3
        MOVE.W    D7,D2                         ; D2 = the ID to look for
UniqueID.nextMap:
        BSR.W     TypeScan
        BMI.S     UniqueID.endMap               ; this map does not have the type
        BSR.W     SkipToEntry
        BSR.W     IDScan
        BEQ.S     UniqueID.nextTry              ; the ID is in use: try a different one
UniqueID.endMap:
        BSR.W     NextMap
        BEQ.S     UniqueID.nextMap
        MOVE.W    D2,uidResult(A6)              ; the ID is free in all maps
        BRA.W     StdFourExit

;---------------------------------------------------------------------------------------------------
; Get1Resource                                                                              $00E3F4
;
; The same as GetResource, but only for the current resource file.
;
; In:    4(SP).W  resource ID
;        6(SP).L  resource type
; Out:   $A(SP).L  handle of the resource, or 0
;        ResErr  an error of the load. It stays 0 if there is no such resource
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:3514-3519
;---------------------------------------------------------------------------------------------------
Get1Resource:
        ST        ResOneDeep                    ; continue in GetResource

;---------------------------------------------------------------------------------------------------
; GetResource                                                                               $00E3F8
;
; Finds a resource by type and ID, and loads it if ResLoad is on. The search starts at the current
; file, not at the top file, and goes down to the System file. If there is no such resource, the
; handle is 0 but ResErr stays 0. GetNamedResource and GetIndResource do give resNotFound. A
; patch in the source of 1994 gives the error here too, but it is not active. The comment there says
; that the program MultiPlan did not operate with the error (ResourceMgrPatches.a:735-777).
;
; In:    4(SP).W  resource ID
;        6(SP).L  resource type
; Out:   $A(SP).L  handle of the resource, or 0
;        ResErr  an error of the load. It stays 0 if there is no such resource
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:3590-3612
;---------------------------------------------------------------------------------------------------
GetResource:
        BSR.W     StdEntry_RMGR
        ; If CurMap is not the number of an open file, the search starts at the top map. Apple's
        ; source says that this is for a fault in an old Finder. For Get1Resource and a
        ; positive number, this is only the last map, the System map.
        BSR.W     GetCurMap
        BPL.S     GetResource.haveMap           ; the current map is there
        BSR.W     GetTopMap
GetResource.haveMap:
        MOVE.W    (A0)+,D2                      ; D2 = ID
        MOVE.L    (A0)+,D3                      ; D3 = type
        CLR.L     (A0)                          ; the result if there is no such resource
GetResource.nextMap:
        BSR.W     TypeScan
        BMI.S     GetResource.endMap            ; this map does not have the type
        BSR.W     SkipToEntry
        BSR.W     IDScan                        ; find the ID in D2
        BEQ.S     GetResource.found
GetResource.endMap:
        BSR.W     NextMap
        BEQ.S     GetResource.nextMap
        BRA.S     GetResource.exit
GetResource.found:
        BSR.W     SaveCache                     ; the next GetIndResource must do a full search
        BSR.W     CheckLoad                     ; A0 = the handle. Load the data if ResLoad is on
        MOVE.L    A0,grsResult(A6)
        MOVE.L    A0,HSCHandle                  ; the cache is correct from here
GetResource.exit:
        BRA.W     StdSixExit

;---------------------------------------------------------------------------------------------------
; Get1NamedResource                                                                         $00E438
;
; The same as GetNamedResource, but only for the current resource file.
;
; In:    4(SP).L  address of the name, a Pascal string
;        8(SP).L  resource type
; Out:   $C(SP).L  handle of the resource, or 0
;        ResErr  resNotFound, or an error of the load
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:3633-3634
;---------------------------------------------------------------------------------------------------
Get1NamedResource:
        ST        ResOneDeep                    ; continue in GetNamedResource

;---------------------------------------------------------------------------------------------------
; GetNamedResource                                                                          $00E43C
;
; Finds a resource by type and name, and loads it if ResLoad is on. The search starts at the current
; file and goes down to the System file. It compares the names with CmpString, without the flags for
; case and diacritical marks.
;
; In:    4(SP).L  address of the name, a Pascal string
;        8(SP).L  resource type
; Out:   $C(SP).L  handle of the resource, or 0
;        ResErr  resNotFound, or an error of the load
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:3635-3668
;---------------------------------------------------------------------------------------------------
GetNamedResource:
        BSR.W     StdEntry_RMGR
        BSR.S     GetCurMap                     ; no test for an incorrect CurMap: a positive one gives the last map, and D6 stays incorrect
        MOVEA.L   (A0),A1                       ; A1 = the name to find
        CLR.L     gnrResult(A6)                 ; the result if there is no such resource
GetNamedResource.nextMap:
        MOVE.L    gnrType(A6),D3                ; the type again: NextEntry can change D3
        BSR.W     TypeScan
        BMI.S     GetNamedResource.endMap       ; this map does not have the type
        BSR.W     SkipToEntry
GetNamedResource.nextRes:
        BSR.W     NameResource                  ; A0 = name of this resource
        BMI.S     GetNamedResource.notThis      ; it has no name
        ; CmpString gets the two lengths in one register. A0 and A1 point to the first letters.
        MOVEQ     #0,D0
        MOVE.B    (A0)+,D0
        SWAP      D0                            ; high word = length at A0
        MOVE.B    (A1)+,D0                      ; low word = length at A1
        _CmpString
        SUBQ.W    #1,A1                         ; back to the length byte. This does not change the condition codes
        BEQ.S     GetNamedResource.found        ; the names are equal
GetNamedResource.notThis:
        BSR.W     NextEntry
        BEQ.S     GetNamedResource.nextRes      ; one more resource of the same type
GetNamedResource.endMap:
        BSR.S     NextMap
        BEQ.S     GetNamedResource.nextMap
        MOVE.W    #resNotFound,ResErr
        BRA.S     GetNamedResource.exit
GetNamedResource.found:
        BSR.W     SaveCache                     ; the next GetIndResource must do a full search
        BSR.W     CheckLoad                     ; A0 = the handle. Load the data if ResLoad is on
        MOVE.L    A0,gnrResult(A6)
        MOVE.L    A0,HSCHandle                  ; the cache is correct from here
GetNamedResource.exit:
        MOVEQ     #8,D0                         ; the size of the arguments
        BRA.W     StdExit_RMGR

;---------------------------------------------------------------------------------------------------
; GetTopMap                                                                                 $00E492
;
; Gives the first map in the chain of maps. From there, a routine can look at all files. If
; ResOneDeep is on, it gives the current map. Thus each routine of the "1" group, for example
; Get1Resource, can use the code for all files.
;
; Name:  Apple, ResourceMgr.a:3696
; In:    ResOneDeep  not 0 = give the current map
; Out:   A4.L  handle of the map
;        A2.L, A3.L  pointer to the map
;        D6.W  reference number of the file
; Uses:  A2, A3, A4, D6. With ResOneDeep also D0, and the condition codes of GetMap_RMGR
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:3696-3707
;---------------------------------------------------------------------------------------------------
GetTopMap:
        TST.B     ResOneDeep
        BNE.S     GetCurMap
        MOVEA.L   TopMapHndl,A4
        MOVEA.L   (A4),A3
        MOVE.W    mRefNum(A3),D6
        MOVEA.L   A3,A2
        RTS

;---------------------------------------------------------------------------------------------------
; GetCurMap                                                                                 $00E4A6
;
; Gives the current map: the map with the number in CurMap.
;
; Name:  Apple, ResourceMgr.a:3729
; In:    CurMap  reference number of the current file
; Out:   the same as GetMap_RMGR
; Uses:  D0, D6, A2, A3, A4
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:3729-3730
;---------------------------------------------------------------------------------------------------
GetCurMap:
        MOVE.W    CurMap,D6                     ; continue in GetMap_RMGR

;---------------------------------------------------------------------------------------------------
; GetMap_RMGR                                                                               $00E4AA
;
; Finds the map of a resource file from its reference number. It goes through the chain from the top
; map. Number 0 is the System file.
;
; Name:  Apple, ResourceMgr.a:3731 (GetMap)
; In:    D6.W  reference number, 0 = the System file
; Out:   EQ  found. MI = there is no such map, or the number is negative
;        A4.L  handle of the map
;        A2.L, A3.L  pointer to the map
;        D6.W  reference number, not 0
;        D0.L  handle of the map before this one in the chain, 0 = this is the top map
; Uses:  D0, D6, A2, A3, A4
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:3731-3750
;---------------------------------------------------------------------------------------------------
GetMap_RMGR:
        TST.W     D6
        BMI.W     NotFound                      ; negative: no file has this number
        BNE.S     GetMap_RMGR.start
        MOVE.W    SysMap,D6
GetMap_RMGR.start:
        MOVEA.L   TopMapHndl,A4
        MOVEQ     #0,D0                         ; no map before the top map
        BRA.S     GetMap_RMGR.compare
GetMap_RMGR.nextMap:
        MOVE.L    mNext(A3),D0
        BEQ.W     NotFound                      ; end of the chain
        EXG       D0,A4                         ; D0 = the map before, A4 = this map
GetMap_RMGR.compare:
        MOVEA.L   (A4),A3
        CMP.W     mRefNum(A3),D6
        BNE.S     GetMap_RMGR.nextMap
        MOVEA.L   A3,A2
        RTS

;---------------------------------------------------------------------------------------------------
; NextMap                                                                                   $00E4D4
;
; Goes to the next map in the chain. If ResOneDeep is on, there is no next map, and the loop of the
; caller stops after one file.
;
; Name:  Apple, ResourceMgr.a:3769
; In:    A4.L  handle of the map
;        ResOneDeep  not 0 = stop here
; Out:   EQ  there is a next map. MI = no more maps, and A4 is 0
;        A4.L  handle of the next map
;        A3.L  pointer to it
;        D6.W  its reference number
; Uses:  D0, D6, A3, A4
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:3769-3796
;---------------------------------------------------------------------------------------------------
NextMap:
        TST.B     ResOneDeep
        BEQ.S     NextMap.follow
        SUBA.L    A4,A4                         ; one file only: the same as the end of the chain
        BRA.S     NextMap.test
NextMap.follow:
        MOVEA.L   (A4),A3
        MOVEA.L   mNext(A3),A4
NextMap.test:
        MOVE.L    A4,D0
        BEQ.S     NotFound
        MOVEA.L   (A4),A3
        MOVE.W    mRefNum(A3),D6
        BRA.S     Found_RMGR

;---------------------------------------------------------------------------------------------------
; GetTypes                                                                                  $00E4F0
;
; Points to the list of resource types in a map. The list starts with the number of types - 1. An
; empty map has -1 there.
;
; Name:  Apple, ResourceMgr.a:3817
; In:    A4.L  handle of the map
; Out:   A3.L  pointer to the type list. The offsets in the type entries are from here
;        A2.L  first type entry
;        D5.W  number of types - 1. MI = the map is empty
; Uses:  D5, A2, A3
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:3817-3822
;---------------------------------------------------------------------------------------------------
GetTypes:
        MOVEA.L   (A4),A3
        ADDA.W    mTypes(A3),A3                 ; the offset has a sign here: 32K is the limit
        MOVEA.L   A3,A2
        MOVE.W    (A2)+,D5
        RTS

;---------------------------------------------------------------------------------------------------
; GetRsrcCnt                                                                                $00E4FC
;
; Counts all resources in a map, for a loop through all entries. The entries of all types are one
; block, thus the caller only adds reSize for the next one.
;
; Name:  Apple, ResourceMgr.a:3851
; In:    A4.L  handle of the map
; Out:   A2.L  first resource entry
;        D4.W  number of entries - 1, for DBF
;        MI = the map is empty
; Uses:  D3, D4, D5, A2, A3
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:3851-3860
;---------------------------------------------------------------------------------------------------
GetRsrcCnt:
        BSR.S     GetEntries                    ; D4 = entries of the first type - 1, D5 = types - 1
        BMI.S     GetRsrcCnt.exit
        ADDQ.W    #tCount+2,A3                  ; A3 = the count in the first type entry
        ; Each tCount is 1 too small. The sum of the counts plus D5 is thus the full number - 1.
        ADD.W     D5,D4
        BRA.S     GetRsrcCnt.test               ; the first count is in D4
GetRsrcCnt.nextType:
        ADDQ.W    #tSize,A3
        ADD.W     (A3),D4
GetRsrcCnt.test:
        DBF       D5,GetRsrcCnt.nextType
GetRsrcCnt.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; GetEntries                                                                                $00E510
;
; Points to the first type and to the first resource of that type. If the map is empty, A2, D3 and
; D4 are not correct.
;
; Name:  Apple, ResourceMgr.a:3882
; In:    A4.L  handle of the map
; Out:   A2.L  first resource entry
;        A3.L  pointer to the type list
;        D3.L  the first type
;        D4.W  number of its resources - 1
;        D5.W  number of types - 1. MI = the map is empty
; Uses:  D3, D4, D5, A2, A3
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:3882-3887
;
;---------------------------------------------------------------------------------------------------
GetEntries:
        BSR.S     GetTypes
        MOVE.L    (A2),D3
        BSR.S     SkipToEntry
        TST.W     D5
        RTS

;---------------------------------------------------------------------------------------------------
; IDScan                                                                                    $00E51A
;
; Looks for a resource ID in the entries of one type.
;
; Name:  Apple, ResourceMgr.a:3915
; In:    A2.L  first entry of the type
;        D2.W  ID
;        D4.W  number of entries - 1
; Out:   EQ  found. MI = not found
;        A2.L  the entry
;        D4.W  number of entries after it
; Uses:  D0, D4, A2
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:3915-3922
;---------------------------------------------------------------------------------------------------
IDScan:
        MOVEQ     #reSize,D0
        ; ADDA does not change the condition codes. Thus DBEQ sees the result of the CMP, although
        ; A2 is at the next entry.
IDScan.nextRes:
        CMP.W     (A2),D2
        ADDA.W    D0,A2
        DBEQ      D4,IDScan.nextRes
        BEQ.S     SubA2Found                    ; SubA2Found subtracts D0 again
        BRA.S     NotFound

;---------------------------------------------------------------------------------------------------
; TypeScan                                                                                  $00E528
;
; Looks for a resource type in a map.
;
; Name:  Apple, ResourceMgr.a:3943
; In:    A4.L  handle of the map
;        D3.L  type
; Out:   EQ  found. MI = the map does not have the type
;        A2.L  the type entry
;        A3.L  pointer to the type list
;        D5.W  number of types after it
; Uses:  D0, D5, A2, A3
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:3943-3952
;---------------------------------------------------------------------------------------------------
TypeScan:
        BSR.S     GetTypes
        BMI.S     NotFound                      ; the map is empty
        MOVEQ     #tSize,D0
TypeScan.nextType:
        CMP.L     (A2),D3                       ; the same loop as in IDScan
        ADDA.W    D0,A2
        DBEQ      D5,TypeScan.nextType
        BEQ.S     SubA2Found
        BRA.S     NotFound

;---------------------------------------------------------------------------------------------------
; SkipToEntry                                                                               $00E53A
;
; Goes from a type entry to the first resource of that type. The offset has no sign in this routine,
; thus it can go up to 64K.
;
; Name:  Apple, ResourceMgr.a:3973
; In:    A2.L  type entry
;        A3.L  pointer to the type list
; Out:   A2.L  first resource entry of the type
;        D4.W  number of resources of the type - 1
; Uses:  D4, A2
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:3973-3981, 3999-4003
;---------------------------------------------------------------------------------------------------
SkipToEntry:
        MOVE.W    tCount(A2),D4
        MOVE.L    D0,-(SP)
        MOVEQ     #0,D0
        MOVE.W    tOffset(A2),D0
        MOVEA.L   D0,A2
        MOVE.L    (SP)+,D0
        ADDA.L    A3,A2
        RTS
SubA2Found:
        ; These ends set D0 and the condition codes: EQ = found, MI = not found.
        SUBA.W    D0,A2                         ; go back to the entry that agrees
Found_RMGR:
        MOVEQ     #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; NotFound                                                                                  $00E554
;
; The end for a routine that finds no map, type or entry.
;
; Name:  Apple, ResourceMgr.a:4005
; In:    none
; Out:   D0.L  -1, and MI
; Uses:  D0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:4005-4007
;
;---------------------------------------------------------------------------------------------------
NotFound:
        MOVEQ     #-1,D0
        RTS

;---------------------------------------------------------------------------------------------------
; StdZEntry                                                                                 $00E558
;
; The start of each trap that must not use the map of the ROM. It clears RomMapInsert and
; TmpResLoad, and continues in Std1Entry.
;
; Name:  Apple, ResourceMgr.a:4026
; In:    the same as StdEntry_RMGR
; Out:   the same as StdEntry_RMGR
; Uses:  A0, A4, A6, SP
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:4026-4027
;---------------------------------------------------------------------------------------------------
StdZEntry:
        CLR.W     RomMapInsert                  ; a word: TmpResLoad is the low byte

;---------------------------------------------------------------------------------------------------
; Std1Entry                                                                                 $00E55C
;
; The start of each trap that cannot work on one file only. It clears ResOneDeep and continues in
; StdEntry_RMGR.
;
; Name:  Apple, ResourceMgr.a:4028
; In:    the same as StdEntry_RMGR
; Out:   the same as StdEntry_RMGR
; Uses:  A0, A4, A6, SP, and D1 if RomMapInsert is on
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:4028-4029
;---------------------------------------------------------------------------------------------------
Std1Entry:
        CLR.B     ResOneDeep

;---------------------------------------------------------------------------------------------------
; StdEntry_RMGR                                                                             $00E560
;
; The start of almost all Resource Manager traps. It clears ResErr, makes a stack frame with a
; parameter block for the File Manager, and saves the registers. If RomMapInsert is on, it also puts
; the map of the ROM into the chain. StdExit_RMGR does the opposite. D0 does not change, and
; OpenRFPerm, StdMapEntry and StdResEntry use that.
;
; Name:  Apple, ResourceMgr.a:4030 (StdEntry)
; In:    (SP).L  return address to the trap routine
;        4(SP).L  return address to the program
;        8(SP)  last argument of the trap
; Out:   A0.L  address of the last argument, 8(A6)
;        A4.L  0
;        A6.L  frame: the parameter block is at -ioQElSize(A6)
;        SP  points to the saved registers D1-D7 and A1-A4
; Uses:  A0, A4, A6, SP, and D1 if RomMapInsert is on
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:4030-4132. The SE has no vector here and no override maps
;---------------------------------------------------------------------------------------------------
StdEntry_RMGR:
        CLR.W     ResErr
        MOVEA.L   (SP)+,A0                      ; the return address moves below the saved registers
        LINK.W    A6,#-ioQElSize
        CLR.W     ioVRefNum-ioQElSize(A6)       ; the default volume
        CLR.W     ioFileType-ioQElSize(A6)      ; and ioPermssn, the byte after it
        MOVE.B    RMGRPerm,ioPermssn-ioQElSize(A6) ; OpenRFPerm puts its permission here
        MOVEM.L   D1-D7/A1-A4,-(SP)
        ; SaveRegs_RMGR subtracts (A4) from A2 and A3. A4 = 0 gives it an even address to read when
        ; there is no map.
        SUBA.L    A4,A4
        MOVE.L    A0,-(SP)
        LEA       rmLastArg(A6),A0              ; the last argument
        TST.B     RomMapInsert
        BEQ.S     StdEntry_RMGR.done
        MOVEQ     #0,D1                         ; 0 = put the map of the ROM in
        BSR.S     SwapRomMap
StdEntry_RMGR.done:
        RTS

;---------------------------------------------------------------------------------------------------
; SwapRomMap                                                                                $00E590
;
; Puts the map of the ROM into the chain, directly before the System map, or removes it. A resource
; in the ROM then comes before a resource of the same type and ID in the System file. One loop is
; sufficient for this. It looks for the link to map A1 and changes it into a link to map A2. The
; routine also puts TmpResLoad into ResLoad, and ResLoad into TmpResLoad. Thus TmpResLoad is good
; for one trap. If the System map is the ROM map, the routine makes no change.
;
; Name:  Apple, ResourceMgr.a:4155
; In:    D1.L  0 = put the map in, -1 = remove it
; Out:   the chain, CurMap, ResLoad and TmpResLoad
; Uses:  none
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:4155-4234
;---------------------------------------------------------------------------------------------------
SwapRomMap:
        MOVEM.L   D0/A0-A2,-(SP)
        MOVEA.L   SysMapHndl,A1
        MOVEA.L   ROMMapHndl,A2
        CMPA.L    A1,A2
        BEQ.S     SwapRomMap.exit               ; only the map of the ROM is there
        MOVE.W    CurMap,D0
        TST.L     D1
        BEQ.S     SwapRomMap.insert             ; put it in
        ; Remove: look for the ROM map and link the System map. If the ROM map is the current map,
        ;         the System map becomes the current map.
        EXG       A1,A2
        CMPI.W    #1,D0                         ; 1 = the number of the ROM map
        BNE.S     SwapRomMap.begin
        MOVE.W    SysMap,CurMap
        BRA.S     SwapRomMap.begin
        ; If the System map is the current map, the ROM map becomes the current map. Thus
        ; GetResource starts there.
SwapRomMap.insert:
        CMP.W     SysMap,D0
        BNE.S     SwapRomMap.begin
        MOVE.W    #1,CurMap
SwapRomMap.begin:
        MOVEA.L   TopMapHndl,A0                 ; find the map before the ROM map
SwapRomMap.loop:
        MOVEA.L   (A0),A0                       ; the next map
        MOVE.L    mNext(A0),D0
        BEQ.S     SwapRomMap.noLink             ; end of the chain
        CMP.L     A1,D0
        BEQ.S     SwapRomMap.link               ; A0 = the map before A1
        MOVEA.L   D0,A0
        BRA.S     SwapRomMap.loop
SwapRomMap.link:
        MOVE.L    A2,mNext(A0)
        BRA.S     SwapRomMap.swapLoad
SwapRomMap.noLink:
        CMPA.L    TopMapHndl,A1                 ; no map has a link to the top map
        BNE.S     SwapRomMap.swapLoad           ; A1 is not in the chain
        MOVE.L    A2,TopMapHndl
        ; The map of the ROM always points to the System map, also when it is not in the chain.
SwapRomMap.swapLoad:
        MOVEA.L   ROMMapHndl,A0
        MOVEA.L   (A0),A0
        MOVE.L    SysMapHndl,mNext(A0)
        MOVE.B    ResLoad,D0
        MOVE.B    TmpResLoad,ResLoad
        MOVE.B    D0,TmpResLoad
SwapRomMap.exit:
        MOVEM.L   (SP)+,D0/A0-A2
        RTS

;---------------------------------------------------------------------------------------------------
; StdSixExit                                                                                $00E608
;
; Ends a trap that has 6 bytes of arguments.
;
; Name:  Apple, ResourceMgr.a:4261
; In:    the same as StdExit_RMGR, but not D0
; Out:   the same as StdExit_RMGR
; Uses:  D0-D7, A0-A4, A6, SP, and what ResErrProc changes. D1-D7, A1-A4 and A6 get the values of
;        the program
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:4261-4263
;
;---------------------------------------------------------------------------------------------------
StdSixExit:
        MOVEQ     #6,D0
        BRA.S     StdExit_RMGR

;---------------------------------------------------------------------------------------------------
; StdFourExit                                                                               $00E60C
;
; Ends a trap that has 4 bytes of arguments.
;
; Name:  Apple, ResourceMgr.a:4264
; In:    the same as StdExit_RMGR, but not D0
; Out:   the same as StdExit_RMGR
; Uses:  D0-D7, A0-A4, A6, SP, and what ResErrProc changes. D1-D7, A1-A4 and A6 get the values of
;        the program
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:4264-4266
;
;---------------------------------------------------------------------------------------------------
StdFourExit:
        MOVEQ     #4,D0
        BRA.S     StdExit_RMGR

;---------------------------------------------------------------------------------------------------
; StdTwoExit                                                                                $00E610
;
; Ends a trap that has 2 bytes of arguments.
;
; Name:  Apple, ResourceMgr.a:4267
; In:    the same as StdExit_RMGR, but not D0
; Out:   the same as StdExit_RMGR
; Uses:  D0-D7, A0-A4, A6, SP, and what ResErrProc changes. D1-D7, A1-A4 and A6 get the values of
;        the program
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:4267-4269
;
;---------------------------------------------------------------------------------------------------
StdTwoExit:
        MOVEQ     #2,D0
        BRA.S     StdExit_RMGR

;---------------------------------------------------------------------------------------------------
; StdZeroExit                                                                               $00E614
;
; Ends a trap that has no arguments.
;
; Name:  Apple, ResourceMgr.a:4270
; In:    the same as StdExit_RMGR, but not D0
; Out:   the same as StdExit_RMGR
; Uses:  D0-D7, A0-A4, A6, SP, and what ResErrProc changes. D1-D7, A1-A4 and A6 get the values of
;        the program
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:4270-4271
;
;---------------------------------------------------------------------------------------------------
StdZeroExit:
        MOVEQ     #0,D0

;---------------------------------------------------------------------------------------------------
; StdExit_RMGR                                                                              $00E616
;
; The end of almost all Resource Manager traps. It removes the map of the ROM from the chain, and
; loads the registers again. Then it removes the frame and the arguments, and goes back to the
; program. If there is an error and the program has a procedure in ResErrProc, the RTS goes to that
; procedure. The procedure has the error in D0, and its RTS goes to the program.
;
; Name:  Apple, ResourceMgr.a:4273 (StdExit)
; In:    D0.L  number of bytes of arguments
;        A6.L  the frame of StdEntry_RMGR
;        SP  points to the saved registers
; Out:   D0.W  ResErr
;        A0.L  0
;        RomMapInsert, TmpResLoad, ResOneDeep, RMGRPerm  0: they are good for one trap
; Uses:  D0-D7, A0-A4, A6, SP, and what ResErrProc changes. D1-D7, A1-A4 and A6 get the values of
;        the program
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:4273-4309
;---------------------------------------------------------------------------------------------------
StdExit_RMGR:
        TST.B     RomMapInsert
        BEQ.S     StdExit_RMGR.clear
        MOVEQ     #-1,D1                        ; -1 = remove the map of the ROM
        BSR.W     SwapRomMap
StdExit_RMGR.clear:
        CLR.B     ResOneDeep
        CLR.W     RomMapInsert                  ; and TmpResLoad
        CLR.B     RMGRPerm
        MOVEM.L   (SP)+,D1-D7/A1-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0                      ; return address to the program
        ADDA.L    D0,SP                         ; remove the arguments
        MOVE.L    A0,-(SP)
        SUBA.L    A0,A0                         ; Apple names the program "Duvall's Edit" as the cause, with a question mark
        MOVE.W    ResErr,D0
        BEQ.S     StdExit_RMGR.StdExitOut       ; no error
        ; Push the address of the procedure for the RTS. The MOVE also tests it.
        MOVE.L    ResErrProc,-(SP)
        BNE.S     StdExit_RMGR.StdExitOut       ; call it
        ADDQ.W    #4,SP                         ; there is no procedure: remove the 0
StdExit_RMGR.StdExitOut:
        RTS

;---------------------------------------------------------------------------------------------------
; HandleScan                                                                                $00E64C
;
; Finds the entry of a resource from its handle. The routine first tries the cache. If the handle is
; not there, it looks at all entries of all maps, from the top map.
;
; Name:  Apple, ResourceMgr.a:4328
; In:    A1.L  handle of the resource
; Out:   EQ  found. MI = the handle is 0 or is not a resource
;        A2.L  the resource entry
;        A3.L  pointer to the type list
;        A4.L  handle of the map
;        D3.L  type
;        D4.W  number of entries of this type after this one
;        D5.W  number of types after this one
;        D6.W  reference number of the file
; Uses:  D0, D3, D4, D5, D6, A2, A3, A4
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:4328-4359
;---------------------------------------------------------------------------------------------------
HandleScan:
        MOVE.L    A1,D0
        BEQ.W     NotFound                      ; 0 is not a resource
        CMPA.L    HSCHandle,A1
        BEQ.S     RestoreCache                  ; it is in the cache
HndlScan:
        BSR.W     GetTopMap                     ; RestoreCache comes here if the cache is not correct
        MOVE.L    A0,-(SP)
HandleScan.nextMap:
        BSR.W     GetEntries                    ; A2 = first entry, D3 = first type
        BMI.S     HandleScan.endMap             ; the map is empty
        MOVEA.L   A3,A0                         ; A0 goes through the type entries
        ADDQ.W    #tSize,A0
        ; A0 goes to the type entry after that. The first time, the step of 2 is for the word before
        ; the first entry. After that it is for tOffset.
HandleScan.nextType:
        ADDQ.W    #2,A0
        ; The entries of all types are one block in the order of the types. Thus A2 continues
        ; without a look at tOffset.
HandleScan.nextRes:
        ADDQ.W    #rHndl,A2
        CMPA.L    (A2)+,A1                      ; A2 = the next entry
        DBEQ      D4,HandleScan.nextRes
        BEQ.S     HandleScan.found              ; found
        MOVE.L    (A0)+,D3                      ; tType of the next type
        MOVE.W    (A0)+,D4                      ; tCount
        DBF       D5,HandleScan.nextType
HandleScan.endMap:
        BSR.W     NextMap
        BEQ.S     HandleScan.nextMap
        MOVEA.L   (SP)+,A0
        BRA.W     NotFound                      ; the handle is in no map
HandleScan.found:
        SUBA.W    #reSize,A2                    ; back to the entry
        BSR.S     SaveCache                     ; the next call with this handle is fast
        MOVEA.L   (SP)+,A0
        BRA.W     Found_RMGR

;---------------------------------------------------------------------------------------------------
; RestoreCache                                                                              $00E694
;
; Gets the last resource entry from the cache. The cache has offsets and not pointers, because the
; map can move. The routine makes sure that the entry has the handle. If not, it empties the cache
; and looks at all maps, as HandleScan does. For Get1IndResource, this is only the current map.
;
; Name:  Apple, ResourceMgr.a:4361
; In:    the cache at HSCRType
; Out:   A1.L  the handle in the cache
;        the other registers and the condition codes are the same as from HandleScan
; Uses:  D0, D3, D4, D5, D6, A1, A2, A3, A4
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:4361-4369
;---------------------------------------------------------------------------------------------------
RestoreCache:
        MOVEM.L   HSCRType,D3/A1-A4             ; type, handle, entry, type list, map
        MOVEM.W   HSCEntryCnt,D4-D6             ; and the type count and the file number
        ADDA.L    (A4),A2                       ; offsets to pointers
        ADDA.L    (A4),A3
        CMPA.L    rHndl(A2),A1
        BEQ.W     Found_RMGR
        CLR.L     HSCHandle                     ; not correct: empty the cache
        BRA.S     HndlScan

;---------------------------------------------------------------------------------------------------
; SaveCache                                                                                 $00E6B2
;
; Puts a resource entry into the cache for the next call. GIRIndex becomes -1. Thus the fast path of
; GetIndResource does not start from this entry.
;
; Name:  Apple, ResourceMgr.a:4392
; In:    the same as SaveIndCache
; Out:   the cache, and GIRIndex = -1
; Uses:  D0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:4392-4393
;---------------------------------------------------------------------------------------------------
SaveCache:
        MOVE.W    MinusOne,GIRIndex

;---------------------------------------------------------------------------------------------------
; SaveIndCache                                                                              $00E6B8
;
; Puts a resource entry into the cache, and keeps GIRIndex.
;
; Name:  Apple, ResourceMgr.a:4394
; In:    A1.L  handle of the resource. Some callers do not know it here, and write HSCHandle after
;        CheckLoad
;        A2.L  the resource entry
;        A3.L  pointer to the type list
;        A4.L  handle of the map
;        D3.L  type
;        D4.W, D5.W  entries and types after this one
;        D6.W  reference number of the file
; Out:   the cache at HSCRType
; Uses:  D0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:4394-4402
;---------------------------------------------------------------------------------------------------
SaveIndCache:
        MOVE.L    (A4),D0
        SUBA.L    D0,A2                         ; offsets, because the map can move
        SUBA.L    D0,A3
        MOVEM.L   D3/A1-A4,HSCRType
        MOVEM.W   D4-D6,HSCEntryCnt
        ADDA.L    D0,A2                         ; pointers again
        ADDA.L    D0,A3
        RTS

;---------------------------------------------------------------------------------------------------
; NameResource                                                                              $00E6D0
;
; Points to the name of a resource. There is a fault: ADDA.W reads mNames with its sign. If the
; names start at offset 32768 or higher, the address is 65536 too low.
;
; Name:  Apple, ResourceMgr.a:4417
; In:    A2.L  the resource entry
;        A4.L  handle of the map. The routine does not use it if there is no name
; Out:   A0.L  the name, a Pascal string. It is an empty string if there is no name
;        EQ  there is a name. MI = there is no name
; Uses:  D0, A0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:4417-4428
;---------------------------------------------------------------------------------------------------
NameResource:
        MOVE.W    rNameOff(A2),D0
        BMI.S     NameResource.noName           ; -1: no name
        MOVEA.L   (A4),A0
        ADDA.W    mNames(A0),A0
        ADDA.W    D0,A0
        BRA.W     Found_RMGR
NameResource.noName:
        LEA       RMGR(PC),A0                   ; its first byte is 0: an empty name
        BRA.W     NotFound

;---------------------------------------------------------------------------------------------------
; NextEntry                                                                                 $00E6EA
;
; Goes to the next resource entry in a map. When the entries of one type end, it gives the next type
; and its count.
;
; Name:  Apple, ResourceMgr.a:4449
; In:    A2.L  resource entry
;        A3.L  pointer to the type list
;        D4.W, D5.W  entries of this type and types after this one
; Out:   EQ  the next entry has the same type. GT = it has a new type. MI = end of the map
;        A2.L  the next entry
;        D3.L, D4.W  the new type, and the number of its entries - 1
;        D5.W  one less if the type is new
; Uses:  D0, D3, D4, D5, A2
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:4449-4463
;---------------------------------------------------------------------------------------------------
NextEntry:
        ADDA.W    #reSize,A2
        SUBQ.W    #1,D4
        BPL.W     Found_RMGR                    ; more entries of this type
        SUBQ.W    #1,D5
        BMI.W     NotFound                      ; that was the last type
        MOVE.W    (A3),D0                       ; number of types - 1
        SUB.W     D5,D0                         ; D0 = index of the new type, from 0
        ASL.W     #3,D0                         ; 8 bytes for each type entry
        MOVE.L    tType+2(A3,D0.W),D3           ; the 2 is for the count before the entries
        MOVE.W    tCount+2(A3,D0.W),D4
        MOVEQ     #1,D0                         ; GT
        RTS

;---------------------------------------------------------------------------------------------------
; DoRomEntry                                                                                $00E70C
;
; Gives a resource in the ROM its handle again. The data is always in the ROM, and the routine does
; not read it. But a program can release the handle, and then the map has 0 there. The data in the
; ROM has the header of a heap block before it. The relative handle in that header tells where the
; master pointer is. Thus the resource always gets the same master pointer.
;
; Name:  Apple, ResourceMgr.a:4481
; In:    A2.L  entry in the map of the ROM
;        D1.B  attributes of the resource
; Out:   A0.L  handle, also in the entry
; Uses:  D0, D1, A0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:4481-4499
;---------------------------------------------------------------------------------------------------
DoRomEntry:
        MOVE.L    A1,-(SP)
        MOVE.L    rLocn(A2),D0
        AND.L     Lo3Bytes,D0                   ; remove the attributes: D0 = offset in the ROM
        ADD.L     ROMBase,D0
        MOVEA.L   D0,A1                         ; A1 = the data in the ROM
        MOVEA.L   ROMMapHndl,A0                 ; the map of the ROM is in the same heap zone as the master pointers
        _HandleZone                             ; A0 = that zone
        MOVE.L    handle-blkData(A1),D0         ; the relative handle: offset of the master pointer in the zone
        AND.L     Lo3Bytes,D0
        ADDA.L    D0,A0
        MOVE.L    A0,rHndl(A2)
        TST.B     ResLoad
        BEQ.S     DoRomEntry.exit               ; only the handle, the master pointer does not change
        MOVE.L    A1,(A0)                       ; the master pointer points into the ROM
        BSR.W     SetPL                         ; the lock, purge and resource flags
DoRomEntry.exit:
        MOVEA.L   (SP)+,A1
        RTS

;---------------------------------------------------------------------------------------------------
; CheckLoad                                                                                 $00E740
;
; Makes sure that a resource has a handle, and loads its data if ResLoad is on. The jump goes
; through a vector in low memory, thus a patch can replace the routine. VCHECKLOAD is the routine in
; the ROM.
;
; Name:  Apple, ResourceMgr.a:4562
; In:    the same as VCHECKLOAD
; Out:   the same as VCHECKLOAD
; Uses:  D0-D2, A0, A2, A3. A2 and A3 change only if the map moves
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:4562-4564
;---------------------------------------------------------------------------------------------------
CheckLoad:
        MOVEA.L   JCheckLoad,A0
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; VCHECKLOAD                                                                                $00E746
;
; The part of CheckLoad that is in the ROM. A resource of the ROM goes to DoRomEntry. A resource
; with data in memory does not change. If ResLoad is off, a new resource gets an empty handle. If
; not, the routine makes memory for the data and reads it. After a read error the result is 0, but
; the entry in the map keeps the handle with the incorrect data. The next call finds this handle,
; sees that it is not empty, and gives it without an error.
;
; In:    A2.L  the resource entry
;        A3.L  pointer into the map
;        A4.L  handle of the map
;        A6.L  frame of StdEntry_RMGR
;        D6.W  reference number of the file
;        ResLoad  not 0 = load the data
; Out:   A0.L  handle, or 0 after an error
;        ResErr  the error. It stays 0 if there is no memory for an empty handle
;        A2  correct, also if the map moved. If it moved in a read, A3 is not correct
; Uses:  D0-D2, A0, A2, A3. A2 and A3 change only if the map moves
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:4991-5062, where the name is PlainOldCheckLoad
;---------------------------------------------------------------------------------------------------
VCHECKLOAD:
        MOVE.B    rAttr(A2),D1                  ; D1 keeps the attributes up to SetPL
        CMPA.L    ROMMapHndl,A4                 ; is it in the map of the ROM?
        BEQ.S     DoRomEntry
        ; A new handle with the attribute resSysHeap is in the system heap. All others are in the
        ; current heap zone. For an empty handle, _ReallocHandle uses the heap that contains it, if
        ; TheZone is the application heap or the system heap.
        MOVE.L    TheZone,-(SP)
        BTST      #resSysHeap,D1
        BEQ.S     VCHECKLOAD.zoneOK
        MOVE.L    SysZone,TheZone
VCHECKLOAD.zoneOK:
        MOVEA.L   rHndl(A2),A0
        SUBA.L    (A4),A3                       ; an offset, because the map can move
        TST.B     ResLoad
        BEQ.S     NoResLoad
        MOVE.L    A0,D0
        BNE.S     GotHandle_RMGR                ; it has a handle
        ; There is no handle: make one with the full size.
        BSR.S     PrepHandle                    ; D0 = size, D2 = size, A2 = offset
        _NewHandle
        BEQ.S     LoadRes                       ; continue in LoadRes
        BRA.S     ErrLoad

;---------------------------------------------------------------------------------------------------
; PrepHandle                                                                                $00E778
;
; Prepares the memory for a resource. It reads the size from the file. If the resource is locked, it
; also makes space at the low end of the heap. The code after it is the remaining part of
; VCHECKLOAD. The routine is between the parts, where a short BSR can get to it from each side.
;
; Name:  Apple, ResourceMgr.a:5012
; In:    A2.L  the resource entry
;        A4.L  handle of the map
;        A6.L  frame of StdEntry_RMGR
;        D1.B  attributes
;        D6.W  reference number of the file
; Out:   D0.L, D2.L  size of the data
;        A2.L  offset of the entry in the map
; Uses:  D0, D2, A2, A3. A3 changes only if the map moves
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:5012-5021
;---------------------------------------------------------------------------------------------------
PrepHandle:
        BSR.S     SizeRsrc
        MOVE.L    D0,D2
        SUBA.L    (A4),A2
        BTST      #resLocked,D1
        BEQ.S     PrepHandle.sizeOK
        _ResrvMem                               ; a locked block in the middle divides the heap. The code does not look at an error
PrepHandle.sizeOK:
        MOVE.L    D2,D0
        RTS
GotHandle_RMGR:
        ; There is a handle. If it is empty, it gets memory again. This occurs after a purge, or
        ; after a call with ResLoad off.
        TST.L     (A0)
        BNE.S     PrepHandle.EndLoad            ; the data is in memory
        BSR.S     PrepHandle
        _ReallocHandle
        BMI.S     ErrLoad
LoadRes:
        ; Read the data into the block, and set the flags of the master pointer.
        ADDA.L    (A4),A2                       ; a pointer again
        MOVE.L    A0,rHndl(A2)                  ; RdRsrc uses the handle in the entry
        BSR.S     RdRsrc                        ; the size is in D2
        BSR.S     SetPL
        MOVE.W    ResErr,D0
        BEQ.S     PrepHandle.EndLoad            ; no read error
        SUBA.L    (A4),A2
ErrLoad:
        MOVE.W    D0,ResErr
        SUBA.L    A0,A0                         ; the result is 0. The handle stays in the entry
        BRA.S     PrepHandle.EndLoadA2
NoResLoad:
        ; ResLoad is off. The caller gets the handle that is there, or a new empty one.
        MOVE.L    A0,D0
        BNE.S     PrepHandle.EndLoad
        SUBA.L    (A4),A2
        _NewEmptyHandle
PrepHandle.EndLoadA2:
        ADDA.L    (A4),A2                       ; a pointer again
PrepHandle.EndLoad:
        MOVE.L    A0,D0
        BEQ.S     PrepHandle.exit               ; an error: do not change the entry
        MOVE.L    A0,rHndl(A2)
PrepHandle.exit:
        ADDA.L    (A4),A3
        MOVE.L    (SP)+,TheZone                 ; the heap zone of the caller
        RTS

;---------------------------------------------------------------------------------------------------
; SetPL                                                                                     $00E7C8
;
; Sets the flags of a master pointer from the attributes of the resource: locked, resPurgeable, and
; the flag that the block is a resource. The bits get their new positions with only one branch. X
; keeps the purge bit, and the constant in D1 has the lock bit in bit 0 and the resource flag in bit
; 7. ROXR by 2 then puts the bits together.
;
; Name:  Apple, ResourceMgr.a:5079
; In:    A0.L  handle
;        D1.B  attributes
; Out:   the flags of the master pointer
; Uses:  D0, D1
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:5079-5091 has a different sequence with the same result
;---------------------------------------------------------------------------------------------------
SetPL:
        LSL.B     #3,D1                         ; N = resLocked, X = resPurgeable
        BPL.S     SetPL.unlocked
        MOVEQ     #-$7F,D1                      ; $81: locked. MOVEQ does not change X
        BRA.S     SetPL.join
SetPL.unlocked:
        MOVEQ     #-$80,D1                      ; $80: not locked
SetPL.join:
        ROXR.B    #2,D1                         ; bit 7 = lock, bit 6 = purge, bit 5 = resource
        _HGetState
        ANDI.B    #$1F,D0                       ; keep the other bits
        OR.B      D1,D0
        _HSetState                              ; the Memory Manager writes the flags
        RTS

;---------------------------------------------------------------------------------------------------
; SizeRsrc                                                                                  $00E7E0
;
; Reads the size of a resource from the file. The size is the long before the data. The routine also
; clears resChanged in the entry, because it uses RREntry. SizeResource saves the attributes because
; of this.
;
; Name:  Apple, ResourceMgr.a:5166
; In:    A2.L  the resource entry
;        A4.L  handle of the map
;        A6.L  frame of StdEntry_RMGR
;        D6.W  reference number of the file
; Out:   D0.L  size of the data. It is not correct after an error
;        ResErr  the result of the read
; Uses:  D0, A2, A3. A2 and A3 change only if the map moves
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:5166-5176
;---------------------------------------------------------------------------------------------------
SizeRsrc:
        MOVEM.L   D1-D2/A0-A1,-(SP)
        BSR.S     RREntry
        SUBQ.L    #4,SP                         ; the long on the stack is the buffer
        MOVE.L    SP,D1
        MOVEQ     #lenWdLen,D0
        BSR.S     RdData_RMGR
        MOVE.L    (SP)+,D0                      ; the size
        MOVEM.L   (SP)+,D1-D2/A0-A1
        RTS

;---------------------------------------------------------------------------------------------------
; RdRsrc                                                                                    $00E7F6
;
; Reads the data of a resource into its handle.
;
; There is a fault. The block has no lock during the read. If it moves in the call, for example in
; the Disk Switch alert, the data goes to the old address.
;
; Name:  Apple, ResourceMgr.a:5238
; In:    A2.L  the resource entry. Its handle has a block of the correct size
;        A4.L  handle of the map
;        A6.L  frame of StdEntry_RMGR
;        D2.L  size of the data
;        D6.W  reference number of the file
; Out:   ResErr  the result of the read
; Uses:  A2, A3. They change only if the map moves
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:5238-5247
;---------------------------------------------------------------------------------------------------
RdRsrc:
        MOVEM.L   D0-D2/A0-A1,-(SP)
        MOVE.L    D2,D0
        BSR.S     RREntry                       ; D2 = position of the size in the file, A1 = handle
        ADDQ.L    #lenWdLen,D2                  ; the data is after the size
        MOVE.L    (A1),D1                       ; D1 = address of the buffer
        BSR.S     RdData_RMGR
RRExit:
        MOVEM.L   (SP)+,D0-D2/A0-A1
        RTS

;---------------------------------------------------------------------------------------------------
; RREntry                                                                                   $00E80A
;
; Prepares the registers to read or write a resource. It also clears resChanged: after the read or
; the write, the data in memory and in the file is the same.
;
; Name:  Apple, ResourceMgr.a:5265
; In:    A2.L  the resource entry
;        A4.L  handle of the map
; Out:   D2.L  position of the resource in the file. The size comes first
;        A0.L  pointer to the map
;        A1.L  handle of the resource
; Uses:  D2, A0, A1
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:5265-5273
;---------------------------------------------------------------------------------------------------
RREntry:
        ANDI.B    #rcbMask,rAttr(A2)            ; clear resChanged
        MOVEA.L   (A4),A0
        MOVE.L    rLocn(A2),D2
        AND.L     Lo3Bytes,D2                   ; remove the attributes
        ADD.L     (A0),D2                       ; resDataOffset: the start of all data in the file
        MOVEA.L   rHndl(A2),A1
        RTS

;---------------------------------------------------------------------------------------------------
; WrRsrc                                                                                    $00E822
;
; Writes the size and the data of a resource to the file. If the block of the handle is empty, the
; size is 0. The resource in the file then has no data.
;
; Name:  Apple, ResourceMgr.a:5289
; In:    A2.L  the resource entry
;        A4.L  handle of the map
;        A6.L  frame of StdEntry_RMGR
;        D6.W  reference number of the file
; Out:   ResErr  the result of the last write. The result of the first one goes away
;        resChanged is clear in the entry
; Uses:  A2, A3. They change only if the map moves
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:5289-5306
;---------------------------------------------------------------------------------------------------
WrRsrc:
        MOVEM.L   D0-D2/A0-A1,-(SP)
        BSR.S     RREntry                       ; D2 = position of the size in the file, A1 = handle
        MOVEA.L   A1,A0
        _GetHandleSize
        TST.L     D0
        BPL.S     WrRsrc.writeSize              ; a size
        MOVEQ     #0,D0                         ; an error, for example an empty handle
WrRsrc.writeSize:
        MOVE.L    D0,-(SP)                      ; the long on the stack is the buffer
        MOVE.L    SP,D1
        MOVEQ     #lenWdLen,D0
        BSR.S     WrData
        ADDQ.L    #lenWdLen,D2                  ; the data is after the size
        MOVE.L    (A1),D1                       ; D1 = address of the data
        MOVE.L    (SP)+,D0                      ; number of bytes
        BSR.S     WrData
        BRA.S     RRExit

;---------------------------------------------------------------------------------------------------
; SetFileIO                                                                                 $00E844
;
; Fills the parameter block in the frame of StdEntry_RMGR for a File Manager call. If the call does
; not use a buffer, D0-D2 have no function.
;
; Name:  Apple, ResourceMgr.a:5327
; In:    A6.L  frame of StdEntry_RMGR
;        D6.W  reference number of the file
;        D0.L  number of bytes
;        D1.L  address of the buffer
;        D2.L  position in the file, from the start
; Out:   A0.L  the parameter block
; Uses:  A0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:5327-5338
;---------------------------------------------------------------------------------------------------
SetFileIO:
        LEA       ioRefNum-ioQElSize(A6),A0
        MOVE.W    D6,(A0)+
        ADDQ.W    #6,A0                         ; to ioBuffer
        MOVE.L    D1,(A0)+
        MOVE.L    D0,(A0)+                      ; ioReqCount
        ADDQ.W    #4,A0                         ; go across ioActCount
        MOVE.W    #fsFromStart,(A0)+            ; ioPosMode
        MOVE.L    D2,(A0)+                      ; ioPosOffset
        LEA       -ioQElSize(A6),A0
        RTS

;---------------------------------------------------------------------------------------------------
; RdData_RMGR                                                                               $00E85E
;
; Reads bytes from a resource file. The map can move during the call, and A2 and A3 stay correct.
;
; Name:  Apple, ResourceMgr.a:5388 (RdData)
; In:    the same as SetFileIO
;        A2.L, A3.L  pointers into the map
;        A4.L  handle of the map
; Out:   ResErr and the condition codes  the result: MI = error
; Uses:  A2, A3. They change only if the map moves
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:5388-5393
;
;---------------------------------------------------------------------------------------------------
RdData_RMGR:
        BSR.S     SaveRegs_RMGR
        BSR.S     SetFileIO
        _Read
        BRA.S     IOExit

;---------------------------------------------------------------------------------------------------
; WrDataSt                                                                                  $00E866
;
; Writes bytes at the start of a resource file. It sets the position to 0 and continues in WrData.
;
; Name:  Apple, ResourceMgr.a:5422
; In:    the same as SetFileIO, but not D2
;        A2.L, A3.L  pointers into the map
;        A4.L  handle of the map
; Out:   D2.L  0
;        ResErr and the condition codes  the result: MI = error
; Uses:  D2, A2, A3. A2 and A3 change only if the map moves
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:5422-5423
;
;---------------------------------------------------------------------------------------------------
WrDataSt:
        MOVEQ     #0,D2

;---------------------------------------------------------------------------------------------------
; WrData                                                                                    $00E868
;
; Writes bytes to a resource file. The map can move during the call, and A2 and A3 stay correct.
;
; Name:  Apple, ResourceMgr.a:5424
; In:    the same as SetFileIO
;        A2.L, A3.L  pointers into the map
;        A4.L  handle of the map
; Out:   ResErr and the condition codes  the result: MI = error
; Uses:  A2, A3. They change only if the map moves
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:5424-5434
;---------------------------------------------------------------------------------------------------
WrData:
        BSR.S     SaveRegs_RMGR
        BSR.S     SetFileIO
        _Write
IOExit:
        ; The end of the routines that start with SaveRegs_RMGR. ResizeMap goes to RestRegs and
        ; does not change ResErr. SetRFEOF does the same for a read-only file. No instruction after
        ; the MOVE changes the condition codes. Thus the caller can test the error with BMI.
        MOVE.W    D0,ResErr
RestRegs:
        ADDA.L    (A4),A3                       ; pointers again, from the new address of the map
        ADDA.L    (A4),A2
        MOVEM.L   (SP)+,D0-D1/A0-A1
        RTS

;---------------------------------------------------------------------------------------------------
; SaveRegs_RMGR                                                                             $00E87C
;
; Saves D0, D1, A0 and A1, and changes A2 and A3 from pointers into offsets in the map. After this
; the map can move. RestRegs does the opposite. There is a trick with the stack. The routine comes
; in with BSR, but the registers must stay on the stack. Thus it puts A1 in the position of its
; return address, and goes back with a JMP.
;
; This is correct only if A2 and A3 point into the map, or if the map does not move. InitResources
; and VCMPFRM have a different address in A3, and VCHECKLOAD has an offset. After VCHECKLOAD no
; caller uses A3. For the effect in VCMPFRM, see there.
;
; Name:  Apple, ResourceMgr.a:5450 (SaveRegs)
; In:    A2.L, A3.L  pointers into the map
;        A4.L  handle of the map
; Out:   A2.L, A3.L  offsets in the map
;        (SP)  D0, D1, A0, A1
; Uses:  A0, A2, A3, SP
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:5450-5456
;---------------------------------------------------------------------------------------------------
SaveRegs_RMGR:
        MOVEM.L   D0-D1/A0,-(SP)
        MOVEA.L   $C(SP),A0                     ; the return address
        MOVE.L    A1,$C(SP)                     ; A1 goes to its position
        SUBA.L    (A4),A3
        SUBA.L    (A4),A2
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SetRFEOF                                                                                  $00E88E
;
; Sets the length of the resource file to the length that the map gives. If the file is read-only,
; the length does not change.
;
; Name:  Apple, ResourceMgr.a:5471
; In:    A4.L  handle of the map
;        A6.L  frame of StdEntry_RMGR
;        D6.W  reference number of the file
; Out:   ResErr and the condition codes  the result: MI = error. For a read-only file ResErr does
;        not change, and the result is NE
; Uses:  A2, A3. They change only if the map moves
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:5471-5480
;---------------------------------------------------------------------------------------------------
SetRFEOF:
        BSR.S     SaveRegs_RMGR
        BSR.W     ResRW
        BNE.S     RestRegs                      ; read-only
        BSR.S     SetFileIO
        BSR.S     MaxRFEOF
        MOVE.L    D0,ioLEOF(A0)
        _SetEOF
        BRA.S     IOExit

;---------------------------------------------------------------------------------------------------
; MaxRFEOF                                                                                  $00E8A2
;
; Calculates the length of the resource file. The map can be before or after the data, thus the
; routine uses the larger end.
;
; Name:  Apple, ResourceMgr.a:5482
; In:    A4.L  handle of the map
; Out:   D0.L  length of the file
; Uses:  D0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:5482-5493
;---------------------------------------------------------------------------------------------------
MaxRFEOF:
        MOVEM.L   D1/A1,-(SP)
        MOVEA.L   (A4),A1
        MOVE.L    (A1)+,D0                      ; resDataOffset
        MOVE.L    (A1)+,D1                      ; resMapOffset
        ADD.L     (A1)+,D0                      ; + dataSize = end of the data
        ADD.L     (A1)+,D1                      ; + mapSize = end of the map
        CMP.L     D1,D0
        BPL.S     MaxRFEOF.exit
        MOVE.L    D1,D0
MaxRFEOF.exit:
        MOVEM.L   (SP)+,D1/A1
        RTS

;---------------------------------------------------------------------------------------------------
; GetHS                                                                                     $00E8BC
;
; Calculates the space for a resource in the file: the data and its size long.
;
; Name:  Apple, ResourceMgr.a:5508
; In:    A2.L  the resource entry. The data must be in memory
; Out:   D0.L, D1.L  number of bytes
; Uses:  D0, D1, A0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:5508-5513
;---------------------------------------------------------------------------------------------------
GetHS:
        MOVEA.L   rHndl(A2),A0
        _GetHandleSize
        ADDQ.L    #lenWdLen,D0
        MOVE.L    D0,D1
        RTS

;---------------------------------------------------------------------------------------------------
; SpaceAt                                                                                   $00E8C8
;
; Calculates the space that a resource has in the file: up to the next resource, the map or the end
; of the file. The space includes the size long of the resource.
;
; Name:  Apple, ResourceMgr.a:5534
; In:    A2.L  the resource entry
;        A4.L  handle of the map
; Out:   D0.L  number of bytes
;        MI = the map or the end of the file comes next. PL = a resource comes next
; Uses:  D0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:5534-5574
;---------------------------------------------------------------------------------------------------
SpaceAt:
        MOVEM.L   D1/D7-A2,-(SP)
        MOVE.L    rLocn(A2),D7                  ; D7 = offset of the resource in the data
        AND.L     Lo3Bytes,D7
        MOVEA.L   (A4),A0
        ; A1 = offset of the map, from the same start as D7.
        MOVE.L    resMapOffset(A0),D0
        SUB.L     (A0),D0
        MOVEA.L   D0,A1
        BMI.S     SpaceAt.afterMap              ; the map is before all data
        CMPA.L    D7,A1
        BMI.S     SpaceAt.afterMap              ; this resource is after the map
        ; The resource is before the map. The space goes to the next resource or to the map.
        BSR.W     ZNextRes                      ; D0 = offset of the next resource in the file
        BMI.S     SpaceAt.toMap                 ; there is none
        CMPA.L    D0,A1
        BPL.S     SpaceAt.satNotLast            ; it is before the map
SpaceAt.toMap:
        MOVE.L    A1,D0
        BRA.S     SpaceAt.satLast
        ; The resource is after the map. The space goes to the next resource or to the end of the
        ; file.
SpaceAt.afterMap:
        BSR.W     ZNextRes
        BPL.S     SpaceAt.satNotLast
        BSR.S     MaxRFEOF
        SUB.L     (A0),D0                       ; an offset from the start of the data
SpaceAt.satLast:
        SUB.L     D7,D0
        MOVEQ     #-1,D7                        ; this sets MI. The MOVEM does not change it
        BRA.S     SpaceAt.satReturn
SpaceAt.satNotLast:
        SUB.L     D7,D0                         ; PL
SpaceAt.satReturn:
        MOVEM.L   (SP)+,D1/D7-A2
        RTS

;---------------------------------------------------------------------------------------------------
; ReallocRes                                                                                $00E90A
;
; Finds space in the file for a changed resource. If the new size is not larger than its space, the
; resource stays there. If not, AllocRes gives it space at the end of the file. The next
; UpdateResFile removes the hole.
;
; Name:  Apple, ResourceMgr.a:5600
; In:    A2.L  the resource entry. The data must be in memory
;        A4.L  handle of the map
;        A6.L  frame of StdEntry_RMGR
;        D6.W  reference number of the file
; Out:   the same as AllocRes
; Uses:  D0, D1, A0, A2, A3. A2 and A3 change only if the map moves
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:5600-5604
;---------------------------------------------------------------------------------------------------
ReallocRes:
        BSR.S     GetHS                         ; D1 = the necessary space
        BSR.S     SpaceAt                       ; D0 = the space that it has
        CMP.L     D0,D1
        BLE.W     SetRFEOF                      ; sufficient: the location stays

;---------------------------------------------------------------------------------------------------
; AllocRes                                                                                  $00E914
;
; Gives a resource new space at the end of the file. It also sets mapCompact. Then UpdateResFile
; removes the hole that stays.
;
; Name:  Apple, ResourceMgr.a:5605
; In:    A2.L  the resource entry. The data must be in memory
;        A4.L  handle of the map
;        A6.L  frame of StdEntry_RMGR
;        D6.W  reference number of the file
; Out:   the new location in the entry, and the new dataSize in the map
;        ResErr and the condition codes  the result of SetRFEOF
; Uses:  D0, D1, A0, A2, A3. A2 and A3 change only if the map moves
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:5605-5618
;---------------------------------------------------------------------------------------------------
AllocRes:
        BSR.S     GetHS
        BSR.S     MaxRFEOF
        MOVEA.L   (A4),A0
        SUB.L     (A0),D0                       ; D0 = offset of the end from the start of the data
        ; The attributes are the high byte of the location long. They stay the same.
        MOVE.B    rAttr(A2),-(SP)
        MOVE.L    D0,rLocn(A2)
        MOVE.B    (SP)+,rAttr(A2)
        ADD.L     D1,D0
        MOVE.L    D0,dataSize(A0)               ; the data ends after this resource
        ORI.B     #mCCMask,mAttr(A0)            ; mapChanged and mapCompact
        BRA.W     SetRFEOF

;---------------------------------------------------------------------------------------------------
; ResRW                                                                                     $00E938
;
; Tests if the program can write to a resource file.
;
; Name:  Apple, ResourceMgr.a:5632
; In:    A4.L  handle of the map
; Out:   EQ  yes. NE = the map is read-only
;        A0.L  pointer to the map
; Uses:  A0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:5632-5635
;---------------------------------------------------------------------------------------------------
ResRW:
        MOVEA.L   (A4),A0
        BTST      #mapReadOnly,mAttr(A0)
        RTS

;---------------------------------------------------------------------------------------------------
; CheckGrow                                                                                 $00E942
;
; Makes sure that there is space for a change, before the change starts. It tries the largest
; possible sizes. The map handle becomes larger and then gets its initial size again. The file gets
; a longer length. Thus the routines after it do not have to test for a full heap or disk. The map
; can become 276 bytes larger: a name of 256, a resource entry and a type entry. The code tries 280.
; The file keeps its new length until SetRFEOF sets the correct one. For a read-only file there is
; no disk test and no error.
;
; A bug: there is no test for a file of 16 MB or more. A position in the map has only 24 bits. Above
; that, a new resource gets a position near the start of the file, and its write goes into other
; resources. CheckMap then gives an error at the next open. A patch gives eofErr here
; (ResourceMgrPatches.a:1007-1015).
;
; Name:  Apple, ResourceMgr.a:5672
; In:    A1.L  handle of the resource that gets space in the file, or 0
;        A2.L, A3.L  pointers into the map
;        A4.L  handle of the map
;        A6.L  frame of StdEntry_RMGR
;        D6.W  reference number of the file
; Out:   ResErr and the condition codes  the result: MI = there is not sufficient space,
;        the handle in A1 is empty, or _SetEOF gives a different error
;        A2, A3  correct, also if the map moved
; Uses:  A2, A3. They change only if the map moves
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:5672-5714
;---------------------------------------------------------------------------------------------------
CheckGrow:
        BSR.W     SaveRegs_RMGR
        MOVE.L    D2,-(SP)
        ; Try the heap.
        MOVEQ     #$46,D1                       ; 70 * 4 = 280, because MOVEQ only goes up to 127
        ASL.W     #2,D1
        MOVEA.L   A4,A0
        _GetHandleSize
        MOVE.L    D0,D2                         ; D2 = size of the map handle
        ADD.L     D1,D0
        _SetHandleSize
        EXG       D0,D2                         ; D2 = the error, D0 = the initial size
        _SetHandleSize
        MOVE.W    D2,D0
        BMI.S     CheckGrow.CG9                 ; not sufficient memory
        BSR.S     ResRW
        BNE.S     CheckGrow.CG9                 ; read-only: no error
        ; Try the disk: 280 bytes and the size of the resource.
        MOVE.L    A1,D0
        BEQ.S     CheckGrow.CG1                 ; the size of the data does not change
        MOVEA.L   A1,A0
        _GetHandleSize
        MOVE.L    D0,D2
        BMI.S     CheckGrow.CG9                 ; an error: the handle has no data
        ADD.L     D0,D1
CheckGrow.CG1:
        BSR.W     SetFileIO
        LEA       ioLEOF(A0),A1                 ; A1 = the field for the length of the file
        _GetEOF
        MOVE.L    (A1),D2                       ; no code uses this D2
        ADD.L     D1,(A1)                       ; the longer length, with no test for 16 MB
        _SetEOF                                 ; an error if the disk is full
CheckGrow.CG9:
        MOVE.L    (SP)+,D2                      ; the end for each case
        BRA.W     IOExit

;---------------------------------------------------------------------------------------------------
; CheckMap                                                                                  $00E986
;
; Tests if the map of a file that opens is possible. The length of the file must be less than
; $FFFFFF. The offset of the type list must be even. And the names must not start before the end of
; the resource entries.
;
; Name:  Apple, ResourceMgr.a:5738
; In:    A4.L  handle of the map
; Out:   ResErr  mapReadErr if the map is bad. It does not change if the map is good
;        MI  the map is bad
; Uses:  none
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:5738-5777
;---------------------------------------------------------------------------------------------------
CheckMap:
        MOVEM.L   D0-D1/A0-A1,-(SP)
        MOVEA.L   (A4),A0
        BSR.W     MaxRFEOF
        CMP.L     Lo3Bytes,D0                   ; Lo3Bytes = $FFFFFF
        BGE.S     CheckMap.bad
        BTST      #0,mTypes+1(A0)
        BNE.S     CheckMap.bad                  ; an odd offset
        ; Calculate the end of the entries: the type entries, and then 12 bytes for each resource.
        MOVEA.L   A0,A1
        ADDA.W    mTypes(A0),A1
        MOVE.W    (A1)+,D0                      ; number of types - 1
        BMI.S     CheckMap.endKnown             ; the map is empty
        MOVEQ     #0,D1                         ; number of resources
CheckMap.nextType:
        ADD.W     tCount(A1),D1
        ADDQ.W    #1,D1                         ; tCount is the number - 1
        ADDQ.W    #tSize,A1
        DBF       D0,CheckMap.nextType
        MULU.W    #reSize,D1
        ADDA.L    D1,A1                         ; A1 = end of the entries
CheckMap.endKnown:
        MOVE.W    mNames(A0),D1
        BGT.S     CheckMap.haveNames
        ; The offset of the names is 0 or has a sign. Then the entries must end in the map.
        SUBA.L    A0,A1
        MOVE.L    A1,D1
        AND.L     Lo3Bytes,D1
        CMP.L     mapSize(A0),D1
        BGT.S     CheckMap.bad                  ; the map is too short
        BRA.S     CheckMap.good
CheckMap.haveNames:
        ADDA.W    D1,A0                         ; A0 = start of the names
        CMPA.L    A1,A0
        BMI.S     CheckMap.bad                  ; the names start in the entries
CheckMap.good:
        MOVEQ     #0,D0
        BRA.S     CheckMap.exit
CheckMap.bad:
        MOVE.W    #mapReadErr,ResErr
CheckMap.exit:
        MOVEM.L   (SP)+,D0-D1/A0-A1
        RTS

;---------------------------------------------------------------------------------------------------
; LoadResource                                                                              $00E9E8
;
; Loads the data of a resource, also when ResLoad is off. If the data is in memory, it does not read
; it again. This trap keeps all registers of the program, also D0 and A0. Other code can thus call
; it at almost all points. For this, there is one more return address on the stack. StdZeroExit
; goes back to this routine, and this routine goes back to the program. There is no test for a
; handle of 0. For 0, the routine looks at the long at address 0. The caller must also clear the high
; byte of the handle of a definition procedure, which can have a variant. If not, HandleScan
; does not find a purged resource. SystemClick ($01032C) does not clear it.
;
; In:    4(SP).L  handle of the resource
; Out:   ResErr  resNotFound, or an error of the load. It is 0 for a handle that is not a
;        resource, if its master pointer is not 0
; Uses:  none, and what ResErrProc changes, but not D0 and A0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:5795-5839. The SE has no test for a resource in the ROM
;---------------------------------------------------------------------------------------------------
LoadResource:
        MOVEM.L   D0/A0,-(SP)
        PEA       LoadResource.backHere(PC)     ; StdZeroExit goes there
        BSR.W     Std1Entry
        ; The frame has the saved D0 at 8(A6), A0 at $C(A6) and the return address at $10(A6).
        MOVEA.L   lrsHandle(A6),A1              ; A1 = the handle
        TST.L     (A1)
        BNE.S     LoadResource.exit             ; the data is in memory
        BSR.W     HandleScan
        BEQ.S     LoadResource.load             ; it is a resource
        MOVE.W    #resNotFound,ResErr
        BRA.S     LoadResource.exit
LoadResource.load:
        MOVE.B    ResLoad,-(SP)
        ST        ResLoad                       ; on for this call
        BSR.W     CheckLoad
        MOVE.B    (SP)+,ResLoad
LoadResource.exit:
        BRA.W     StdZeroExit
LoadResource.backHere:
        MOVEM.L   (SP)+,D0/A0
        MOVE.L    (SP)+,(SP)                    ; the return address goes to the position of the argument
        RTS

;---------------------------------------------------------------------------------------------------
; ReleaseResource                                                                           $00EA26
;
; Releases a resource: it disposes of the handle and makes the entry in the map empty. The next
; GetResource reads the data from the file again. A changed resource stays in memory until it is in
; the file. The program gets no error for this.
;
; In:    4(SP).L  handle of the resource
; Out:   ResErr  resNotFound, or 0
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:5858-5875. The SE has no test for a resource in the ROM
;---------------------------------------------------------------------------------------------------
ReleaseResource:
        BSR.W     StdResEntry                   ; does not come back if the handle is not a resource
        BTST      #resChanged,rAttr(A2)
        BNE.S     RelExt2                       ; a change is not in the file
        MOVEA.L   A1,A0
        _DisposHandle
RelExit:
        ; DetachResource also ends here. If the type is 'FONT', LastSPExtra = -1 makes the Font
        ; Manager find its font again.
        CMPI.L    #'FONT',D3
        BNE.S     ReleaseResource.notFont
        MOVE.L    MinusOne,LastSPExtra
ReleaseResource.notFont:
        CLR.L     rHndl(A2)
        CLR.L     HSCHandle                     ; empty the cache
RelExt2:
        BRA.W     StdFourExit

;---------------------------------------------------------------------------------------------------
; DetachResource                                                                            $00EA50
;
; Makes a resource into a usual block of memory. The program keeps the handle, and the next
; GetResource makes a new one. A changed resource must first go to the file. If not, the result is
; resAttrErr.
;
; In:    4(SP).L  handle of the resource
; Out:   ResErr  resNotFound, resAttrErr or 0
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:5894-5906. The SE has no test for a resource in the ROM
;---------------------------------------------------------------------------------------------------
DetachResource:
        BSR.S     StdResEntry                   ; does not come back if the handle is not a resource
        BTST      #resChanged,rAttr(A2)
        BNE.S     DetachResource.changed
        MOVEA.L   A1,A0
        _HClrRBit                               ; the block is not a resource after this
        BRA.S     RelExit
DetachResource.changed:
        MOVE.W    #resAttrErr,ResErr
        BRA.S     RelExt2

;---------------------------------------------------------------------------------------------------
; ChangedResource                                                                           $00EA68
;
; Tells the Resource Manager that the program changed the data of a resource. UpdateResFile or
; WriteResource writes it to the file. The routine also makes sure that there is space in the file.
; Thus a program knows about a full disk before UpdateResFile. If the data is larger than its
; space in the file, the resource gets a new position.
;
; In:    4(SP).L  handle of the resource
; Out:   ResErr  resNotFound, resAttrErr if the resource is protected, or an error of CheckGrow or
;        SetRFEOF: not sufficient space, an empty handle, or a different error of _SetEOF
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:5925-5949
;---------------------------------------------------------------------------------------------------
ChangedResource:
        BSR.S     StdResEntry                   ; does not come back if the handle is not a resource
        MOVEA.L   A1,A0
        _HGetState
        MOVE.B    D0,D7                         ; the flags of the handle
        _HNoPurge                               ; the calls below can move memory, and a purge must not remove the changed data
        BTST      #resProtected,rAttr(A2)
        BNE.S     ChangedResource.protected
        BSR.W     CheckGrow
        BMI.S     ChangedResource.exit          ; an error: the resource does not become changed
        BSET      #resChanged,rAttr(A2)
        BSR.W     ReallocRes                    ; a new position, if its space is too small
        MOVEA.L   (A4),A0
        BSET      #mapChanged,mAttr(A0)         ; the map must also go to the file
        BRA.S     ChangedResource.exit
ChangedResource.protected:
        MOVE.W    #resAttrErr,ResErr
ChangedResource.exit:
        MOVEA.L   A1,A0                         ; the flags of the handle again
        MOVE.B    D7,D0
        _HSetState
        BRA.W     StdFourExit

;---------------------------------------------------------------------------------------------------
; WriteResource                                                                             $00EAA4
;
; Writes a changed resource to its file. If the resource has no change or the file is read-only,
; there is no write and no error.
;
; In:    4(SP).L  handle of the resource
; Out:   ResErr  resNotFound, or the result of the write
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:5965-5975
;---------------------------------------------------------------------------------------------------
WriteResource:
        BSR.S     StdResEntry                   ; does not come back if the handle is not a resource
        BSR.W     ResRW
        BNE.S     WriteResource.exit            ; read-only
        BTST      #resChanged,rAttr(A2)
        BEQ.S     WriteResource.exit
        BSR.W     WrRsrc                        ; this also clears resChanged
WriteResource.exit:
        BRA.W     StdFourExit

;---------------------------------------------------------------------------------------------------
; Std2ResEntry                                                                              $00EABC
;
; The start of the traps that give a long for a resource handle: SizeResource, MaxSizeRsrc and
; RsrcMapEntry. It first sets the result to -1. It continues in StdResEntry.
;
; Name:  Apple, ResourceMgr.a:5993
; In:    the same as StdResEntry
; Out:   $C(SP).L  -1, the result of the trap
;        the others are the same as from StdResEntry
; Uses:  D0, D1, D3-D6, A0-A4, A6, SP. D1 changes only if RomMapInsert is on
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:5993-5994
;---------------------------------------------------------------------------------------------------
Std2ResEntry:
        MOVE.L    MinusOne,$C(SP)               ; above 2 return addresses and the handle

;---------------------------------------------------------------------------------------------------
; StdResEntry                                                                               $00EAC2
;
; The start of 8 traps that have a resource handle as their only argument. It does Std1Entry and
; finds the resource entry. If the handle is not a resource, the trap ends here with resNotFound,
; and the trap routine does not continue.
;
; In:    (SP).L  return address to the trap routine
;        4(SP).L  return address to the program
;        8(SP).L  handle of the resource
; Out:   A1.L  handle of the resource
;        A2-A4, D3-D6  the entry and its map, as from HandleScan
;        A6.L  frame of StdEntry_RMGR
; Uses:  D0, D1, D3-D6, A0-A4, A6, SP. D1 changes only if RomMapInsert is on
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:5995-6006
;---------------------------------------------------------------------------------------------------
StdResEntry:
        MOVE.L    (SP)+,D0                      ; StdEntry_RMGR keeps D0
        BSR.W     Std1Entry
        MOVE.L    D0,-(SP)
        ; This test for a handle of 0 has no effect. A0 is the address of the argument, not the
        ; handle. HandleScan does the correct test.
        MOVE.L    A0,D0
        BEQ.S     StdResEntry.noResource
        MOVEA.L   (A0),A1                       ; the handle
        BSR.W     RefHandle
        BEQ.S     StdResEntry.return            ; it is a resource
StdResEntry.noResource:
        ADDQ.W    #4,SP                         ; end the trap: remove the address of the trap routine
        BRA.W     StdFourExit
StdResEntry.return:
        RTS

;---------------------------------------------------------------------------------------------------
; HomeResFile                                                                               $00EADE
;
; Gives the reference number of the file that a resource comes from. For the System file the result
; is 0, and for the ROM it is 1, or 0 if the System file is not open. If the System file is open,
; the routine finds a ROM resource only with RomMapInsert on, or if the resource is in the cache.
;
; In:    4(SP).L  handle of the resource
; Out:   8(SP).W  reference number, or -1 if the handle is not a resource
;        ResErr  resNotFound, or 0
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:6023-6031
;---------------------------------------------------------------------------------------------------
HomeResFile:
        MOVE.W    #-1,8(SP)                     ; the result if StdResEntry does not come back
        BSR.S     StdResEntry
        CMP.W     SysMap,D6
        BNE.S     HomeResFile.haveNum
        MOVEQ     #0,D6
HomeResFile.haveNum:
        MOVE.W    D6,hrfResult(A6)
        BRA.W     StdFourExit

;---------------------------------------------------------------------------------------------------
; RPHook                                                                                    $00EAF6
;
; The purge procedure that SetResPurge puts into a heap zone. The Memory Manager calls it before it
; purges a block. If the block is a resource, WriteResource writes its changes to the file.
;
; Name:  Apple, ResourceMgr.a:6056
; In:    4(SP).L  handle of the block
; Out:   none. The routine removes the argument
; Uses:  D0, A0, A1, and what ResErrProc changes
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:6056-6068
;---------------------------------------------------------------------------------------------------
RPHook:
        MOVEA.L   (SP)+,A1                      ; return address
        MOVEA.L   (SP)+,A0
        _HGetState
        BTST      #resource,D0
        BEQ.S     RPHook.return                 ; not a resource
        MOVE.L    A0,-(SP)
        _WriteResource                          ; writes only if resChanged is on
RPHook.return:
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; SetResPurge                                                                               $00EB08
;
; Installs RPHook as the purge procedure of the current heap zone, or removes the purge procedure.
; With RPHook, a program can make changed resources purgeable. The routine replaces a purge
; procedure that is there. Also, FALSE removes each procedure, not only RPHook.
;
; In:    4(SP).B  TRUE = install, FALSE = remove
; Out:   purgeProc  in the heap zone at TheZone
; Uses:  D0, A0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:6071-6090
;---------------------------------------------------------------------------------------------------
SetResPurge:
        MOVEA.L   TheZone,A0
        MOVE.L    (SP)+,D0                      ; return address
        TST.B     (SP)+                         ; the argument. PEA does not change the condition codes
        PEA       RPHook(PC)
        BNE.S     SetResPurge.install
        CLR.L     (SP)                          ; FALSE: no procedure
SetResPurge.install:
        MOVE.L    (SP)+,purgeProc(A0)
        MOVE.L    D0,-(SP)
RsClrEx:
        ; The end of the small traps that do not use StdExit_RMGR. The flags for one call become 0
        ; here too.
        CLR.B     ResOneDeep
        CLR.W     RomMapInsert                  ; and TmpResLoad
        RTS

;---------------------------------------------------------------------------------------------------
; SetResLoad                                                                                $00EB28
;
; Sets ResLoad. If it is off, GetResource and the traps of that type do not read data. If the data
; is not in memory, they give an empty handle.
;
; In:    4(SP).B  TRUE = load the data
; Out:   ResLoad  the argument
; Uses:  A0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:6106-6110
;---------------------------------------------------------------------------------------------------
SetResLoad:
        MOVEA.L   (SP)+,A0
        MOVE.B    (SP)+,ResLoad
        MOVE.L    A0,-(SP)
        BRA.S     RsClrEx

;---------------------------------------------------------------------------------------------------
; CurResFile                                                                                $00EB32
;
; Gives the reference number of the current resource file.
;
; In:    none
; Out:   4(SP).W  CurMap
; Uses:  none
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:6124-6126
;---------------------------------------------------------------------------------------------------
CurResFile:
        MOVE.W    CurMap,4(SP)
        BRA.S     RsClrEx

;---------------------------------------------------------------------------------------------------
; ResError                                                                                  $00EB3A
;
; Gives the error of the last Resource Manager trap. It does not clear the error.
;
; In:    none
; Out:   4(SP).W  ResErr
; Uses:  none
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:6143-6145
;---------------------------------------------------------------------------------------------------
ResError:
        MOVE.W    ResErr,4(SP)
        BRA.S     RsClrEx

;---------------------------------------------------------------------------------------------------
; AddReference                                                                              $00EB42
;
; An old trap for references to resources in the System file. The SE does not have references. The
; routine removes the arguments and gives an error.
;
; In:    4(SP)  10 bytes of arguments. The routine does not use them
; Out:   ResErr  addRefFailed
; Uses:  A0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:6160-6165
;---------------------------------------------------------------------------------------------------
AddReference:
        MOVEA.L   (SP)+,A0
        ADDA.W    #$A,SP                        ; the arguments
        MOVE.L    A0,-(SP)
        MOVE.W    #addRefFailed,ResErr
        BRA.S     RsClrEx

;---------------------------------------------------------------------------------------------------
; RmveReference                                                                             $00EB52
;
; An old trap that removes a reference to a resource. The SE does not have references, and the
; result is always an error.
;
; In:    4(SP).L  handle. The routine does not use it
; Out:   ResErr  rmvRefFailed
; Uses:  none
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:6178-6181
;---------------------------------------------------------------------------------------------------
RmveReference:
        MOVE.L    (SP)+,(SP)                    ; the return address goes to the position of the argument
        MOVE.W    #rmvRefFailed,ResErr
        BRA.S     RsClrEx

;---------------------------------------------------------------------------------------------------
; GetResAttrs                                                                               $00EB5C
;
; Gives the attributes of a resource, as they are in the map in memory. The routine writes only the
; low byte of the result. The high byte keeps the value that the program had on the stack. If there
; is an error, the high byte and the low byte do not change.
;
; In:    4(SP).L  handle of the resource
; Out:   9(SP).B  attributes, the low byte of the result word
;        ResErr  resNotFound, or 0
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:6199-6207
;---------------------------------------------------------------------------------------------------
GetResAttrs:
        BSR.W     Std1Entry
        MOVEA.L   (A0),A1
        BSR.S     RefHandle
        BMI.S     GetResAttrs.exit              ; not a resource
        MOVE.B    rAttr(A2),graResult+1(A6)
GetResAttrs.exit:
        BRA.W     StdFourExit

;---------------------------------------------------------------------------------------------------
; SetResAttrs                                                                               $00EB70
;
; Sets the attributes of a resource in the map in memory, and makes the map changed. For a resource
; in the ROM that HandleScan finds, there is no change and no error. The routine writes the full
; byte, also resChanged, and also for a protected resource.
;
; In:    4(SP).W  attributes, in the low byte
;        6(SP).L  handle of the resource
; Out:   ResErr  resNotFound, or 0
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:6227-6239
;---------------------------------------------------------------------------------------------------
SetResAttrs:
        BSR.W     Std1Entry
        MOVEA.L   sraHandle(A6),A1
        BSR.S     RefHandle
        BMI.S     SetResAttrs.exit              ; not a resource
        CMPA.L    ROMMapHndl,A4                 ; a resource in the ROM
        BEQ.S     SetResAttrs.exit
        MOVE.B    sraAttrs+1(A6),rAttr(A2)
        MOVEA.L   (A4),A0
        BSET      #mapChanged,mAttr(A0)
SetResAttrs.exit:
        BRA.W     StdSixExit

;---------------------------------------------------------------------------------------------------
; RefHandle                                                                                 $00EB94
;
; Does HandleScan and sets ResErr if the handle is not a resource.
;
; Name:  Apple, ResourceMgr.a:6255
; In:    A1.L  handle
; Out:   the same as from HandleScan
;        ResErr  resNotFound if the handle is not a resource
; Uses:  D0, D3-D6, A2-A4
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:6255-6259
;---------------------------------------------------------------------------------------------------
RefHandle:
        BSR.W     HandleScan
        BEQ.S     RefHandle.return
        MOVE.W    #resNotFound,ResErr           ; this also sets MI
RefHandle.return:
        RTS

;---------------------------------------------------------------------------------------------------
; GetResInfo                                                                                $00EBA2
;
; Gives the ID, the type and the name of a resource. If an address in the arguments is 0, the
; routine does not write that result. If the handle is not a resource, the routine uses an entry
; that is not correct: the bytes at MinusOne. Thus the ID is -1 and there is no name, without more
; code for this condition. The type is 0.
;
; In:    4(SP).L  address for the name, a Str255, or 0
;        8(SP).L  address for the type, a long, or 0
;        $C(SP).L  address for the ID, a word, or 0
;        $10(SP).L  handle of the resource
; Out:   the variables at the 3 addresses
;        ResErr  resNotFound, or 0
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:6280-6307
;---------------------------------------------------------------------------------------------------
GetResInfo:
        BSR.W     Std1Entry
        MOVEA.L   rgiHandle(A6),A1
        BSR.S     RefHandle
        BEQ.S     GetResInfo.haveEntry          ; A2 = the entry, D3 = type
        LEA       MinusOne,A2                   ; not an entry: $FFFFFFFF
        MOVEQ     #0,D3
GetResInfo.haveEntry:
        LEA       rgiIDAddr(A6),A0              ; A0 goes down through the 3 addresses
        MOVEA.L   (A0),A1
        MOVE.L    A1,D0
        BEQ.S     GetResInfo.type               ; no address for the ID
        MOVE.W    (A2),(A1)
GetResInfo.type:
        MOVEA.L   -(A0),A1
        MOVE.L    A1,D0
        BEQ.S     GetResInfo.name               ; no address for the type
        MOVE.L    D3,(A1)
GetResInfo.name:
        MOVEA.L   -(A0),A1
        MOVE.L    A1,D0
        BEQ.S     GetResInfo.exit               ; no address for the name
        CLR.B     (A1)                          ; an empty string
        BSR.W     NameResource                  ; A0 = the name in the map
        BMI.S     GetResInfo.exit               ; the resource has no name
        BSR.S     CopyStr
GetResInfo.exit:
        MOVEQ     #$10,D0                       ; the size of the arguments
        BRA.W     StdExit_RMGR

;---------------------------------------------------------------------------------------------------
; CopyStr                                                                                   $00EBDE
;
; Copies a Pascal string.
;
; Name:  Apple, ResourceMgr.a:6323
; In:    A0.L  the string
;        A1.L  address for the copy
; Out:   none
; Uses:  D0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:6323-6328
;---------------------------------------------------------------------------------------------------
CopyStr:
        MOVEQ     #0,D0
        MOVE.B    (A0),D0
        ADDQ.W    #1,D0                         ; with the length byte
        _BlockMove
        RTS

;---------------------------------------------------------------------------------------------------
; SetResInfo                                                                                $00EBE8
;
; Changes the ID and the name of a resource in the map in memory. The routine does not look for a
; different resource with the same ID. If the address of the name is 0, the name stays. An empty
; string removes the name.
;
; In:    4(SP).L  the new name, a Pascal string, or 0
;        8(SP).W  the new ID
;        $A(SP).L  handle of the resource
; Out:   ResErr  resNotFound, resAttrErr if the resource is protected, or an error of CheckGrow or
;        SetRFEOF: not sufficient space, or a different error of _SetEOF
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:6349-6375
;---------------------------------------------------------------------------------------------------
SetResInfo:
        BSR.W     Std1Entry
        MOVEA.L   rsiHandle(A6),A1
        BSR.S     RefHandle
        BMI.S     SetResInfo.exit               ; not a resource
        BTST      #resProtected,rAttr(A2)
        BNE.S     SetResInfo.protected
        MOVE.L    rsiName(A6),D0
        BEQ.S     SetResInfo.setID              ; keep the name
        SUBA.L    A1,A1                         ; space for the map only, not for data
        BSR.W     CheckGrow
        BMI.S     SetResInfo.exit               ; an error: no change
        MOVEA.L   D0,A0                         ; the new name
        BSR.W     RmveName                      ; remove the initial name
        BSR.W     AddName
        BSR.W     SetRFEOF                      ; the map has a different size
SetResInfo.setID:
        MOVEA.L   (A4),A0
        BSET      #mapChanged,mAttr(A0)
        MOVE.W    rsiID(A6),(A2)                ; rID. A2 is correct, also if the map moved
        BRA.S     SetResInfo.exit
SetResInfo.protected:
        MOVE.W    #resAttrErr,ResErr
SetResInfo.exit:
        MOVEQ     #$A,D0                        ; the size of the arguments
        BRA.W     StdExit_RMGR

;---------------------------------------------------------------------------------------------------
; AddResource                                                                               $00EC32
;
; Makes a block of memory into a resource of the current file. The map gets a new entry, and the
; file gets space for the data. UpdateResFile writes the data. The routine does not look for a
; resource that has the same type and ID. It also has no test for an incorrect CurMap, or for a name
; address of 0. With 0, the bytes at address 0 become the name, if the first byte there is not 0. A
; patch makes this an empty name (ResourceMgrPatches.a:482-490).
;
; In:    4(SP).L  name, a Pascal string. Empty = no name
;        8(SP).W  ID
;        $A(SP).L  type
;        $E(SP).L  handle of the data
; Out:   ResErr  addResFailed if the handle is 0 or is a resource, or an error of CheckGrow or
;        SetRFEOF: not sufficient space, an empty handle, or a different error of _SetEOF
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:6396-6437
;---------------------------------------------------------------------------------------------------
AddResource:
        BSR.W     StdZEntry
        MOVE.W    #addResFailed,ResErr          ; until CheckGrow sets ResErr
        MOVEA.L   adrData(A6),A1
        MOVE.L    A1,D0
        BEQ.S     AddResource.exit              ; no handle
        BSR.W     HandleScan
        BEQ.S     AddResource.exit              ; the handle is already a resource
        BSR.W     GetCurMap                     ; A4 = the map of the current file
        BSR.W     CheckGrow
        BMI.S     AddResource.exit              ; an error: no change in the map
        MOVE.L    adrType(A6),D3
        BSR.S     AddNewRef                     ; A2 = the new entry
        ; Fill the entry: ID, no name, the attributes and the handle.
        MOVE.W    adrID(A6),(A2)+
        MOVE.W    #-1,(A2)+                     ; rNameOff
        MOVE.L    #$2000000,(A2)+               ; rLocn: only the attribute resChanged
        MOVEA.L   adrData(A6),A0
        _HSetRBit                               ; the block is a resource from here
        MOVE.L    A0,(A2)                       ; rHndl
        SUBQ.L    #rHndl,A2                     ; the start of the entry again
        MOVEA.L   adrName(A6),A0
        BSR.W     AddName
        BSR.W     AllocRes                      ; a position at the end of the file
AddResource.exit:
        MOVEQ     #$E,D0                        ; the size of the arguments
        BRA.W     StdExit_RMGR

;---------------------------------------------------------------------------------------------------
; AddNewRef                                                                                 $00EC84
;
; Makes space for one resource entry in a map. If the map does not have the type, it also adds a
; type entry. The parts of the map are in this order: the type entries, the resource entries of all
; types, and the names. All offsets to the parts after the new bytes must become larger.
;
; Name:  Apple, ResourceMgr.a:6455
; In:    A3.L  pointer to the map
;        A4.L  handle of the map. CheckGrow made sure that there is memory
;        D3.L  type
; Out:   A2.L  the new resource entry. The caller must fill it
; Uses:  D0, D5, A0, A1, A2, A3, and D4 for a new type
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:6455-6523
;---------------------------------------------------------------------------------------------------
AddNewRef:
        BSET      #mapChanged,mAttr(A3)
AddNewRef.AddNewRefWithoutUpdate:
        BSR.W     TypeScan
        BEQ.S     AddNewRef.haveType            ; the map has the type
        ; A new type. Move the names up by one resource entry and one type entry.
        MOVEQ     #reSize+tSize,D0
        BSR.W     MoveNames
        BSR.W     GetTypes
        BMI.S     AddNewRef.haveEnd             ; the map is empty: A2 is at the correct position
        BSR.W     SkipToEntry                   ; the resource entries start at the end of the type entries
        ; A3 = the new type entry. A2 = the initial end of the resource entries. Move the resource
        ; entries up by one type entry.
AddNewRef.haveEnd:
        MOVEA.L   A2,A3
        MOVEA.L   (A4),A2
        ADDA.W    mNames(A2),A2
        SUBA.W    #reSize+tSize,A2              ; the names moved before
        MOVEQ     #tSize,D0
        MOVEA.L   A3,A0
        MOVEA.L   A2,A1
        BSR.W     ShiftBlock
        ; Fill the type entry. The new resource entry is the last one.
        MOVEA.L   (A4),A0
        ADDA.W    mTypes(A0),A0
        ADDQ.W    #1,(A0)                       ; one more type
        MOVE.L    D3,(A3)+                      ; tType
        CLR.W     (A3)+                         ; tCount: one resource
        SUBA.L    A0,A1                         ; the initial end, as an offset from the type list
        MOVE.W    A1,(A3)                       ; tOffset. UTOffsets adds tSize to it, as to all others
        ADDQ.L    #tSize,A2                     ; the new resource entry
        MOVE.W    (A0)+,D5                      ; number of types - 1
        BRA.S     UTOffsets                     ; D0 = tSize
        ; The map has the type. Move the names up by one resource entry. A1 = the initial end of the
        ; resource entries. A fault: ADDA.W reads mNames with its sign. If the names start
        ; at offset 32768 or higher, the end of the entries is 65536 too low, and ShiftBlock moves
        ; incorrect bytes.
AddNewRef.haveType:
        MOVEQ     #reSize,D0
        BSR.W     MoveNames
        MOVEA.L   (A4),A1
        ADDA.W    mNames(A1),A1
        SUBA.W    D0,A1
        BSR.W     TypeScan                      ; the same result as before: MoveNames keeps A2 and A3 correct
        MOVE.L    A2,-(SP)
        ADDQ.W    #1,tCount(A2)                 ; one more resource
        ; The new entry goes after the last entry of the type. The offset has a sign here, but not
        ; in SkipToEntry. Thus 32K is the limit.
        MOVEQ     #reSize,D0
        MULU.W    tCount(A2),D0                 ; offset of the new entry in the entries of this type
        MOVEA.W   tOffset(A2),A2
        ADDA.L    A3,A2
        ADDA.W    D0,A2                         ; A2 = the new entry
        MOVEA.L   A2,A0
        MOVEQ     #reSize,D0
        BSR.W     ShiftBlock
        MOVEA.L   (SP)+,A0                      ; the type entry: its tOffset stays, the ones after it change
        BRA.S     UTInLoop

;---------------------------------------------------------------------------------------------------
; UTOffsets                                                                                 $00ECFE
;
; Adds a number to tOffset in a sequence of type entries. UTInLoop is the entry that does not change
; the first one.
;
; Name:  Apple, ResourceMgr.a:6540
; In:    A0.L  first type entry
;        D0.W  number to add. It can be negative
;        D5.W  number of type entries - 1
; Out:   none
; Uses:  D5, A0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:6540-6545
;---------------------------------------------------------------------------------------------------
UTOffsets:
        ADD.W     D0,tOffset(A0)
UTInLoop:
        ADDQ.W    #tSize,A0
        DBF       D5,UTOffsets
        RTS

;---------------------------------------------------------------------------------------------------
; RmveResource                                                                              $00ED0A
;
; Removes a resource from the map of the current file. The handle stays, as a usual block of memory.
; UpdateResFile removes the data from the file, but only if the file has a different resource. The
; resource must be in the current file and must not be protected. An error of SetRFEOF goes away,
; because the routine clears ResErr at the end.
;
; In:    4(SP).L  handle of the resource
; Out:   ResErr  rmvResFailed, or 0
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:6566-6682. The SE has no override maps
;---------------------------------------------------------------------------------------------------
RmveResource:
        BSR.W     Std1Entry
        MOVE.W    #rmvResFailed,ResErr          ; until the end
        MOVEA.L   (A0),A1
        BSR.W     HandleScan
        BMI.S     RmveResource.RmveExit         ; not a resource
        BTST      #resProtected,rAttr(A2)
        BNE.S     RmveResource.RmveExit
        CMP.W     CurMap,D6
        BNE.S     RmveResource.RmveExit         ; in a different file
        MOVEA.L   A1,A0
        _HClrRBit                               ; the block is not a resource after this
        MOVEQ     #mCCMask,D0
        CLR.L     HSCHandle
        MOVEA.L   (A4),A0
        OR.B      D0,mAttr(A0)                  ; mapChanged and mapCompact
        BSR.W     RmveName
        ; Move the resource entries after this one down by one entry. D7 collects the number of
        ; bytes for the names.
        MOVEQ     #-reSize,D7
        MOVEA.L   A2,A0
        SUBA.W    D7,A0                         ; A0 = the next entry
        BSR.W     TypeScan                      ; A2 = the type entry, D5 = number of types after it
        MOVEA.L   (A4),A1
        ADDA.W    mNames(A1),A1                 ; A1 = end of the entries. A fault: 65536 too low if mNames is 32768 or higher
        MOVE.L    D7,D0
        BSR.W     ShiftBlock
        MOVEA.L   A2,A0                         ; change tOffset in the types after this one
        ADDQ.W    #tSize,A0
        SUBQ.W    #1,D5
        BMI.S     RmveResource.count            ; it is the last type
        BSR.S     UTOffsets
RmveResource.count:
        SUBQ.W    #1,tCount(A2)
        BPL.S     RmveResource.moveNames        ; the type has more resources
        ; It was the last resource of the type. Move all after the type entry down by 8 bytes, and
        ; change tOffset in all types.
        ADDQ.W    #tSize,A2
        MOVEA.L   A2,A0
        ADDA.W    D0,A1                         ; the new end of the entries
        MOVEQ     #-tSize,D0
        ADD.L     D0,D7                         ; -20 bytes for the names
        BSR.W     ShiftBlock
        MOVEA.L   (A4),A0
        ADDA.W    mTypes(A0),A0
        SUBQ.W    #1,(A0)                       ; one type less
        MOVE.W    (A0)+,D5
        BMI.S     RmveResource.moveNames        ; the map is empty
        BSR.W     UTOffsets
        ; Move the names down, and make the map and the file shorter.
RmveResource.moveNames:
        MOVE.L    D7,D0
        BSR.S     MoveNames
        CMPI.W    #1,D6                         ; the map of the ROM has no file
        BEQ.S     RmveResource.good
        BSR.W     SetRFEOF
RmveResource.good:
        CLR.W     ResErr
RmveResource.RmveExit:
        CLR.L     HSCHandle
        BRA.W     StdFourExit

;---------------------------------------------------------------------------------------------------
; AddName                                                                                   $00ED9C
;
; Adds a name at the end of the map, and puts its offset into a resource entry. For an empty string
; the offset is -1. The caller must remove the initial name before this.
;
; Name:  Apple, ResourceMgr.a:6698
; In:    A0.L  the name, a Pascal string
;        A2.L  the resource entry
;        A4.L  handle of the map
; Out:   rNameOff  in the entry
;        A2.L  correct, also if the map moved
; Uses:  A2, A3. They change only if the map moves
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:6698-6726
;---------------------------------------------------------------------------------------------------
AddName:
        CLR.L     HSCHandle
        MOVEM.L   D0-D2/A0-A1,-(SP)
        MOVEQ     #-1,D2                        ; no name
        TST.B     (A0)
        BEQ.S     AddName.setOffset
        MOVEA.L   (A4),A1
        MOVE.L    mapSize(A1),D1
        MOVE.L    D1,D2                         ; D1, D2 = initial size of the map. The name goes there
        MOVEQ     #0,D0
        MOVE.B    (A0),D0
        ADDQ.L    #1,D0                         ; with the length byte
        BSR.S     ResizeMap                     ; the map can move here
        MOVEQ     #0,D0
        MOVEA.L   (A4),A1
        MOVE.W    mNames(A1),D0
        SUB.L     D0,D2                         ; D2 = offset of the name in the names
        ADDA.L    D1,A1                         ; the initial end of the map
        BSR.W     CopyStr
AddName.setOffset:
        MOVE.W    D2,rNameOff(A2)
        MOVEM.L   (SP)+,D0-D2/A0-A1
        RTS

;---------------------------------------------------------------------------------------------------
; MoveNames                                                                                 $00EDD4
;
; Moves the names in a map up or down, and changes the size of the map by the same number of bytes.
; The map must be large before the names go up. When they go down, the map becomes small only after
; the move.
;
; Name:  Apple, ResourceMgr.a:6746
; In:    D0.L  number of bytes, negative = down
;        A2.L, A3.L  pointers into the map
;        A4.L  handle of the map
; Out:   A2, A3  correct, also if the map moved
; Uses:  A2, A3. They change only if the map moves
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:6746-6767
;---------------------------------------------------------------------------------------------------
MoveNames:
        MOVEM.L   D0-D1/D7-A1,-(SP)
        MOVEA.L   (A4),A0
        MOVE.L    mapSize(A0),D1                ; D1 = initial size
        TST.L     D0
        BMI.S     MoveNames.move                ; down: move first
        BSR.S     ResizeMap
        MOVEA.L   (A4),A0                       ; the map can move in ResizeMap
MoveNames.move:
        MOVEA.L   A0,A1
        MOVEQ     #0,D7
        MOVE.W    mNames(A0),D7
        ADDA.L    D7,A0                         ; A0 = start of the names
        ADD.W     D0,mNames(A1)
        ADDA.L    D1,A1                         ; A1 = initial end of the map
        BSR.S     ShiftBlock
        TST.L     D0
        BPL.S     MoveNames.exit                ; up: the size is correct
        BSR.S     ResizeMap
MoveNames.exit:
        MOVEM.L   (SP)+,D0-D1/D7-A1
        RTS

;---------------------------------------------------------------------------------------------------
; ResizeMap                                                                                 $00EE04
;
; Changes the size of a map, in mapSize and in the handle. There is no test for an error, because
; CheckGrow tries the size before the change.
;
; Name:  Apple, ResourceMgr.a:6789
; In:    D0.L  number of bytes to add. It can be negative
;        A2.L, A3.L  pointers into the map
;        A4.L  handle of the map
; Out:   A2, A3  correct, also if the map moved
; Uses:  A2, A3. They change only if the map moves
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:6789-6796
;---------------------------------------------------------------------------------------------------
ResizeMap:
        BSR.W     SaveRegs_RMGR
        MOVEA.L   (A4),A0
        ADD.L     mapSize(A0),D0
        MOVE.L    D0,mapSize(A0)
        MOVEA.L   A4,A0
        _SetHandleSize
        BRA.W     RestRegs

;---------------------------------------------------------------------------------------------------
; ShiftBlock                                                                                $00EE1A
;
; Moves the bytes between A0 and A1 up or down.
;
; Name:  Apple, ResourceMgr.a:6813
; In:    A0.L  start of the bytes
;        A1.L  end of the bytes
;        D0.L  distance in bytes, negative = down
; Out:   none
; Uses:  none
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:6813-6821
;---------------------------------------------------------------------------------------------------
ShiftBlock:
        MOVEM.L   D0/A0-A1,-(SP)
        EXG       D0,A1                         ; D0 = end, A1 = distance
        SUB.L     A0,D0                         ; D0 = number of bytes
        AND.L     Lo3Bytes,D0
        ADDA.L    A0,A1                         ; A1 = destination
        _BlockMove
        MOVEM.L   (SP)+,D0/A0-A1
        RTS

;---------------------------------------------------------------------------------------------------
; RmveName                                                                                  $00EE30
;
; Removes the name of a resource from the map. The names after it move down, and the entries of
; these names get a smaller offset. The routine has a fault if 2 entries use the same name. The
; other entry keeps its offset, and then has the name that comes after the removed one. If the
; removed name is the last one, the offset is then the end of the map. A patch gives the other entry
; no name (ResourceMgrPatches.a:671-733). Its comment names a font file of Adobe in which the
; entries use one empty name.
;
; Name:  Apple, ResourceMgr.a:6881
; In:    A2.L  the resource entry
;        A3.L  pointer into the map
;        A4.L  handle of the map
; Out:   rNameOff  -1 in the entry
; Uses:  A2, A3. They change only if the map moves
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:6881-6918
;---------------------------------------------------------------------------------------------------
RmveName:
        MOVEM.L   D0-D2/A0-A1,-(SP)
        MOVE.W    rNameOff(A2),D2
        BMI.S     RmveName.done                 ; no name
        MOVEA.L   (A4),A0
        MOVEA.L   A0,A1
        MOVEQ     #0,D0
        MOVE.W    mNames(A0),D0
        ADDA.L    D0,A0
        ADDA.W    D2,A0                         ; A0 = the name
        ADDA.L    mapSize(A1),A1                ; A1 = end of the map
        MOVEQ     #0,D0
        MOVE.B    (A0),D0
        ADDQ.L    #1,D0                         ; with the length byte
        ADDA.L    D0,A0                         ; A0 = the next name
        NEG.L     D0                            ; down
        MOVE.L    D0,D1                         ; the change for the offsets
        BSR.S     ShiftBlock
        BSR.S     ResizeMap
        ; Change the offsets of all names that moved.
        MOVEM.L   D3-D5/A2-A3,-(SP)
        BSR.W     GetRsrcCnt                    ; A2 = first entry, D4 = number of entries - 1
RmveName.nextRes:
        CMP.W     rNameOff(A2),D2
        BGE.S     RmveName.skip                 ; this name is not after the removed one, or there is no name
        ADD.W     D1,rNameOff(A2)
RmveName.skip:
        ADDA.W    #reSize,A2
        DBF       D4,RmveName.nextRes
        MOVEM.L   (SP)+,D3-D5/A2-A3
RmveName.done:
        MOVEM.L   (SP)+,D0-D2/A0-A1
        MOVE.W    MinusOne,rNameOff(A2)
        RTS

;---------------------------------------------------------------------------------------------------
; SizeResource                                                                              $00EE86
;
; Gives the size of a resource. If the data is not in memory, the routine reads the size from the
; file.
;
; In:    4(SP).L  handle of the resource
; Out:   8(SP).L  size in bytes, or -1 if the handle is not a resource
;                 After an error of the read, the size is not correct
;        ResErr  resNotFound, or the result of the read
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:6938-6952
;---------------------------------------------------------------------------------------------------
SizeResource:
        BSR.W     Std2ResEntry                  ; does not come back if the handle is not a resource
        TST.L     (A1)
        BEQ.S     SizeResource.fromFile         ; the data is not in memory
        MOVEA.L   A1,A0
        _GetHandleSize
        BRA.S     SizeRExit
SizeResource.fromFile:
        MOVE.B    rAttr(A2),-(SP)               ; SizeRsrc clears resChanged
        BSR.W     SizeRsrc
        MOVE.B    (SP)+,rAttr(A2)
SizeRExit:
        MOVE.L    D0,srsResult(A6)
        BRA.W     StdFourExit

;---------------------------------------------------------------------------------------------------
; MaxSizeRsrc                                                                               $00EEA8
;
; Gives a size that is not smaller than the size of the resource, without a read from the file. If
; the data is in memory, this is the size of the handle. If not, it is the space in the file up to
; the next resource, the map or the end of the file. That space includes the 4 bytes of the size
; long, thus the result is at least 4 bytes too large. Inside Macintosh (IV-16) tells that the
; result is correct after UpdateResFile.
;
; In:    4(SP).L  handle of the resource
; Out:   8(SP).L  size in bytes, or -1 if the handle is not a resource
;        ResErr  resNotFound, or 0
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:6969-6977
;---------------------------------------------------------------------------------------------------
MaxSizeRsrc:
        BSR.W     Std2ResEntry                  ; does not come back if the handle is not a resource
        TST.L     (A1)
        BNE.S     MaxSizeRsrc.inMemory          ; the data is in memory
        BSR.W     SpaceAt
        BRA.S     MaxSizeRsrc.exit
MaxSizeRsrc.inMemory:
        MOVEA.L   A1,A0
        _GetHandleSize
MaxSizeRsrc.exit:
        BRA.S     SizeRExit

;---------------------------------------------------------------------------------------------------
; RsrcMapEntry                                                                              $00EEBC
;
; Gives the offset of the resource entry in the map. With it, a program can find the entry in the
; copy of the map in the file.
;
; In:    4(SP).L  handle of the resource
; Out:   8(SP).L  offset of the entry from the start of the map, or -1 if the handle is not a
;        resource
;        ResErr  resNotFound, or 0
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/ResourceMgr/ResourceMgr.a:6993-6998
;---------------------------------------------------------------------------------------------------
RsrcMapEntry:
        BSR.W     Std2ResEntry                  ; does not come back if the handle is not a resource
        MOVE.L    A2,D0                         ; the entry
        SUB.L     (A4),D0                       ; the start of the map
        AND.L     Lo3Bytes,D0
        BRA.S     SizeRExit                     ; D0 = the result
IAPPEND:
