; RMGR.s
; Resource Manager
; $00D724-$00E436
;
; The traps that open a resource file, find a resource in the open
; files, and read or write its data. Each open file has its map in a
; relocatable block. The blocks are a list.
;
; THE LIST. TopMapHndl is the first map, and mNext is the handle of
; the next one. OpenResFile puts a new map at the head. SysMapHndl,
; the map of the System file, is the last. CurMap holds the reference
; number of the current file. A number of 0 means the System file,
; whose number is in SysMap. SysMap is negative when no file is open.
;
; Where a search starts depends on the trap. GetResource and
; GetNamedResource start at the current file and follow the list.
; The counts, the indexes, UniqueID, and a search by handle start at
; the first file.
;
; THE MAP. The block begins with the 16 bytes that are also the
; header of the resource fork: the file position of the data, the
; file position of the map, the length of the data, and the length
; of the map. Above that header:
;
;     $10   mNext, the next map
;     $14   mRefNum
;     $16   mAttr. Bit 7 is mapReadOnly, bit 6 is mapCompact, bit 5
;           is mapChanged
;     $18   mTypes, the offset of the type list from the start
;     $1A   mNames, the offset of the names
;
; The type list starts with the number of types, less 1. A type is
; 8 bytes: the type, the number of its resources less 1, and the
; offset of its first resource from the start of the type list. The
; resources of every type are one run of 12-byte entries:
;
;     0     the ID
;     2     offset of the name in the names, or -1
;     4     attributes in the high byte, then the position in the
;           data as 3 bytes. The position is the long in front of
;           the resource
;     8     the handle, or 0. A reference keeps a word ID here
;
; Bit 7 of the attributes means the entry is a reference to a
; resource in the System file, not data of its own. The System
; resource's ID is the word at offset 8, and the offset of its name
; is the word at offset 10. The other bits are resSysHeap (6),
; resPurgeable (5), resLocked (4), resProtected (3), resPreload (2)
; and resChanged (1).
;
; HOW A TRAP WORKS. Most traps go through RESMGR_PROLOG. It clears
; ResErr, saves D1-D7 and A1-A4, and opens a frame that holds one
; File Manager parameter block. RESMGR_EPILOG puts the registers
; back, drops the arguments, and leaves ResErr in D0. A result that
; is not 0, with a procedure in ResErrProc, is passed to that
; procedure.
;
; A4 is the map handle. A2 and A3 point into the map. A call that
; can move memory turns A2 and A3 into offsets from the master
; pointer and adds the new address on the way back.
;
; Doc:   Inside Macintosh Vol I, The Resource Manager
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
; RESOURCE_MAP                                                                              $00D724
;
; An empty resource fork, and also an empty Pascal string. The first
; byte is 0, so a resource with no name uses this address as its
; string. CreateResFile writes the first 16 bytes at the start of a
; new fork and the first 30 bytes at file position 256.
;
;     0     data and map both at $100, no data, map length 30
;     $10   no next map, no reference number, attributes 0
;     $18   type list at $1C, names at $1E
;     $1C   number of types, less 1, is -1
;---------------------------------------------------------------------------------------------------
RESOURCE_MAP:
        DC.W      $0000,$0100,$0000,$0100,$0000,$0000,$0000,$001E  ; header of an empty fork
        DC.W      $0000,$0000,$0000,$0000,$001C,$001E,$FFFF,$0000  ; map: no types, then a zero word
;---------------------------------------------------------------------------------------------------
; InitResources                                                                             $00D744
;
; Opens the System file named by SysResName and makes its map the
; only map. The map is allocated in the system heap. Its reference
; number is stored in SysMap and CurMap, and the resources with
; resPreload are read. The result word receives that number, or -1
; when the open fails.
;
; In:    none. The result word is at irsResult(A6)
; Out:   irsResult(A6).W  the reference number, or -1
;        TopMapHndl, SysMapHndl, SysMap, CurMap
; Uses:  D0, A0, and what ResErrProc changes
; Doc:   Inside Macintosh Vol I, The Resource Manager, InitResources
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
InitResources:
        BSR.W     RESMGR_PROLOG
        LEA       TheZone,A3
        MOVE.L    (A3),-(SP)
        MOVE.L    SysZone,(A3)                      ; the map belongs in the system heap
        LEA       SysResName,A1
        BSR.S     NewMap
        MOVE.L    (SP)+,(A3)                        ; TheZone again
        MOVE.W    D6,irsResult(A6)
        TST.L     D0
        BLE.S     INITRESOURCES_EXIT                ; error, or the fork was already open
        LEA       TopMapHndl,A0
        MOVE.L    A2,(A0)+                          ; TopMapHndl
        MOVE.L    A2,(A0)+                          ; SysMapHndl, the same map
        MOVE.W    D6,(A0)+                          ; SysMap
        MOVE.W    D6,(A0)                           ; CurMap
        BSR.S     INITRES_LOADALL
INITRESOURCES_EXIT:
        BRA.W     CMP_WRITE_MAP_CONT_15             ; no arguments to remove
;---------------------------------------------------------------------------------------------------
; INITRES_LOADALL                                                                           $00D774
;
; Clears the handle in every entry of the current file. A value from
; the file is not a handle. An entry with resPreload is then loaded.
; ResLoad is turned on first, so the load reads the data.
;
; In:    D6.W  the reference number. A6.L  the frame
; Out:   the handles in the map. Preload resources are in memory
; Uses:  D0-D7, A0-A4
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
INITRES_LOADALL:
        ST.B      ResLoad
        BSR.W     RETURNS_21                        ; the map of D6
        BSR.W     STDMAPENTRY_CONT_2                ; the first resource in the file
        BMI.S     INITRES_LOADALL_DONE
INITRES_LOADALL_LOOP:
        CLR.L     rHndl(A2)
        BTST.B    #2,rAttr(A2)                      ; resPreload
        BEQ.S     INITRES_LOADALL_NEXT
        BSR.W     RETURNS_28_CONT
INITRES_LOADALL_NEXT:
        BSR.W     STDMAPENTRY_CONT_3                ; the next resource in the file
        BEQ.S     INITRES_LOADALL_LOOP
INITRES_LOADALL_DONE:
        RTS
;---------------------------------------------------------------------------------------------------
; NewMap                                                                                    $00D79A
;
; Opens the resource fork of the file named by A1 and reads its map.
; The handle comes back in A2. D0 is 1 when the map is new. An open
; that returns opWrErr means the fork is already open: ResErr is
; cleared, the new handle is disposed, and D0 is 0. Any other open
; error, or a bad read, closes the fork and returns -1 in D0 and D6.
;
; The handle is 16 bytes for the header. It then grows to the length
; of the map, and the rest of the map is read at offset 16. The copy
; of the header at the start of the map in the file is skipped.
;
; In:    A1.L  the file name. A6.L  the frame. TheZone  where the map goes
; Out:   D0.L  1, 0, or -1. D6.W  the reference number, or -1
;        A2.L  the map handle on success. ResErr
; Uses:  D0-D2, D4, D6, A0-A2
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
NewMap:
        MOVEQ     #16,D0
        _NewHandle
        BMI.S     NEWMAP_ERR_3
        MOVEA.L   A0,A2
        BSR.W     CHECKLOAD_CONT_9
        BSR.W     OPENRES_FORK
        BEQ.S     NEWMAP_GETEOF
        CMPI.W    #$FFCF,D0                         ; opWrErr: the fork is already open
        BNE.S     NEWMAP_ERR_2
        CLR.W     ResErr
        MOVEA.L   A2,A0
        _DisposHandle                               ; D0 comes back 0
        RTS
NEWMAP_GETEOF:
        _GetEOF
        MOVE.W    #$FFD9,ResErr                     ; eofErr if the fork is empty
        TST.L     ioLEOF(A0)
        BEQ.S     NEWMAP_ERR
        MOVEQ     #16,D0
        MOVEA.L   (A2),A1
        MOVE.L    A1,D1                             ; read the header into the handle
        MOVEQ     #0,D2
        BSR.W     CHECKLOAD_CONT_10
        BMI.S     NEWMAP_ERR
        MOVEQ     #16,D1
        MOVE.L    resMapOffset(A1),D2
        ADD.L     D1,D2                             ; the map body starts 16 bytes into the map
        MOVE.L    mapSize(A1),D4
        MOVE.L    D4,D0
        MOVEA.L   A2,A0
        _SetHandleSize
        MOVE.W    D0,ResErr
        BNE.S     NEWMAP_ERR
        MOVEA.L   (A2),A1                           ; the block may have moved
        MOVE.L    D4,D0
        SUB.L     D1,D0                             ; bytes still to read
        ADD.L     A1,D1                             ; into the handle, after the header
        BSR.W     CHECKLOAD_CONT_10
        BMI.S     NEWMAP_ERR
        CLR.L     mNext(A1)
        MOVE.W    D6,mRefNum(A1)
        MOVEQ     #1,D0
        RTS
NEWMAP_ERR:
        BSR.W     CHECKLOAD_CONT_9
        _Close
NEWMAP_ERR_2:
        MOVEA.L   A2,A0
        _DisposHandle
NEWMAP_ERR_3:
        MOVEQ     #-1,D6
        MOVEQ     #-1,D0
        RTS
;---------------------------------------------------------------------------------------------------
; RsrcZoneInit                                                                              $00D81A
;
; Prepares for a new application heap. Every resource file in front
; of the System file is closed. In the System file, a resource that
; does not have resSysHeap loses its handle: the application heap
; is about to go away. A negative SysMap means there is no file.
;
; In:    none
; Out:   none
; Uses:  D0, A0, and what ResErrProc changes
; Doc:   Inside Macintosh Vol I, The Resource Manager, RsrcZoneInit
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
RsrcZoneInit:
        BSR.W     RESMGR_PROLOG
        TST.W     SysMap
        BMI.S     RSRCZONEINIT_EXIT
        BSR.S     RSRCZONEINIT_NEXT
        BSR.W     RETURNS_21                        ; the System file, now the current number
        BSR.W     RETURNS_24
        BMI.S     RSRCZONEINIT_EXIT
RSRCZONEINIT_HANDLE_LOOP:
        BTST.B    #6,rAttr(A2)                      ; resSysHeap: the handle stays
        BNE.S     RSRCZONEINIT_HANDLE_NEXT
        CLR.L     rHndl(A2)
RSRCZONEINIT_HANDLE_NEXT:
        BSR.W     RETURNS_28
        BPL.S     RSRCZONEINIT_HANDLE_LOOP
RSRCZONEINIT_EXIT:
        BRA.W     CMP_WRITE_MAP_CONT_15
;---------------------------------------------------------------------------------------------------
; RSRCZONEINIT_NEXT                                                                         $00D846
;
; Closes every resource file in front of the System file. Each
; _CloseResFile takes the head map off the list, so the loop starts
; again at the new head.
;
; In:    TopMapHndl, SysMapHndl
; Out:   only the System file remains open
; Uses:  D0, A0, and what CloseResFile changes
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
RSRCZONEINIT_NEXT:
        MOVEA.L   TopMapHndl,A0
        CMPA.L    SysMapHndl,A0
        BEQ.S     OPENRES_FORK_EXIT
        MOVEA.L   (A0),A0
        MOVE.W    mRefNum(A0),-(SP)
        _CloseResFile
        BRA.S     RSRCZONEINIT_NEXT
;---------------------------------------------------------------------------------------------------
; OPENRES_FORK                                                                              $00D85A
;
; Opens the resource fork named by A1. The volume is 0, and the
; file-type word and the buffer pointer in the parameter block are
; cleared. D6 receives ioRefNum. D0 and ResErr receive the result.
;
; In:    A0.L  the parameter block. A1.L  the file name
; Out:   D0.W, ResErr  the result of _OpenRF. D6.W  ioRefNum
;        Z is set when the open succeeds
; Uses:  D0, D6
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
OPENRES_FORK:
        MOVE.L    A1,ioNamePtr(A0)
        CLR.W     ioFileType(A0)                    ; and the permission byte after it
        CLR.L     ioOwnBuf(A0)
        CLR.W     ioVRefNum(A0)
        _OpenRF
        MOVE.W    ioRefNum(A0),D6
        MOVE.W    D0,ResErr
OPENRES_FORK_EXIT:
        RTS
;---------------------------------------------------------------------------------------------------
; CreateResFile                                                                             $00D876
;
; Creates a file and gives it an empty resource fork. The fork is
; opened first. fnfErr means the file is not there, so _Create makes
; it and the fork is opened again. An empty fork is $100 bytes of
; zeros with the 16-byte header at the start and 30 bytes of
; RESOURCE_MAP at position 256. A fork that already has bytes leaves
; dupFNErr. The fork is closed either way.
;
; In:    8(A6).L  the file name
; Out:   ResErr  0, dupFNErr, or the result of the open
; Uses:  D0, A0, and what ResErrProc changes
; Doc:   Inside Macintosh Vol I, The Resource Manager, CreateResFile
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
CreateResFile:
        BSR.W     RESMGR_PROLOG
        MOVEA.L   (A0),A1
        BSR.W     CHECKLOAD_CONT_9
        BSR.S     OPENRES_FORK
        BEQ.S     CREATERES_CHKEOF
        CMPI.W    #$FFD5,D0                         ; fnfErr
        BNE.S     CREATERES_CHKEOF_CONT
        _Create
        BSR.S     OPENRES_FORK
        BMI.S     CREATERES_CHKEOF_CONT
CREATERES_CHKEOF:
        _GetEOF
        MOVE.W    #$FFD0,ResErr                     ; dupFNErr when the fork is not empty
        TST.L     ioLEOF(A0)
        BNE.S     CREATERES_CHKEOF_SKIP
        MOVEQ     #16,D0
        LEA       RESOURCE_MAP(PC),A1
        MOVE.L    A1,D1
        BSR.W     CHECKLOAD_CONT_11                 ; the header, at the start of the fork
        MOVEQ     #30,D0
        MOVEQ     #64,D2
        ASL.W     #2,D2                             ; file position 256
        BSR.W     CHECKLOAD_EMPTY_2                 ; the empty map
CREATERES_CHKEOF_SKIP:
        _Close
CREATERES_CHKEOF_CONT:
        BRA.S     CREATERES_CHKEOF_ERR              ; one pointer to remove
;---------------------------------------------------------------------------------------------------
; OpenResFile                                                                               $00D8B8
;
; Opens a resource file and puts its map at the head of the list.
; The result is the reference number, or -1. A file that is already
; open returns its number and does not get a second map. A new map
; becomes the current file, and its preload resources are read.
;
; In:    8(A6).L  the file name. The result word is at orfResult(A6)
; Out:   orfResult(A6).W  the reference number, or -1
;        CurMap, TopMapHndl  on a new file
; Uses:  D0, A0, and what ResErrProc changes
; Doc:   Inside Macintosh Vol I, The Resource Manager, OpenResFile
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
OpenResFile:
        BSR.W     RESMGR_PROLOG
        MOVEA.L   (A0),A1
        BSR.W     NewMap
        MOVE.W    D6,orfResult(A6)
        BMI.S     CREATERES_CHKEOF_ERR
        MOVE.W    D6,CurMap
        TST.W     D0
        BEQ.S     CREATERES_CHKEOF_ERR              ; already open: D0 is 0
        MOVE.L    TopMapHndl,mNext(A1)              ; the old head follows this map
        MOVE.L    A2,TopMapHndl
        BSR.W     INITRES_LOADALL
CREATERES_CHKEOF_ERR:
        BRA.W     RESMGR_EXIT_5                     ; remove the pointer
;---------------------------------------------------------------------------------------------------
; UseResFile                                                                                $00D8E2
;
; Makes the file the current one. The number 0 selects the System
; file. A number that is not open leaves resFNotFound.
;
; In:    8(A6).W  the reference number
; Out:   CurMap
; Uses:  D0, A0, and what ResErrProc changes
; Doc:   Inside Macintosh Vol I, The Resource Manager, UseResFile
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
UseResFile:
        BSR.S     STDMAPENTRY
        MOVE.W    D6,CurMap
        BRA.S     STDMAPENTRY_CONT
;---------------------------------------------------------------------------------------------------
; GetResFileAttrs                                                                           $00D8EA
;
; Returns the attribute byte of a resource file, in the low byte of
; the result word. The high byte is left as the caller had it.
;
; In:    8(A6).W  the reference number, or 0 for the System file
; Out:   gfaResult+1(A6).B  mAttr
; Uses:  D0, A0, and what ResErrProc changes
; Doc:   Inside Macintosh Vol I, The Resource Manager, GetResFileAttrs
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
GetResFileAttrs:
        BSR.S     STDMAPENTRY
        MOVE.B    mAttr(A3),gfaResult+1(A6)
        BRA.S     STDMAPENTRY_CONT
;---------------------------------------------------------------------------------------------------
; SetResFileAttrs                                                                           $00D8F4
;
; Stores the low byte of the attribute word into mAttr. The whole
; byte is written, including mapReadOnly, mapCompact and mapChanged.
;
; In:    sfaAttrs(A6).W  the new attributes, in the low byte
;        sfaRefNum(A6).W  the reference number
; Out:   mAttr of that file
; Uses:  D0, A0, and what ResErrProc changes
; Doc:   Inside Macintosh Vol I, The Resource Manager, SetResFileAttrs
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
SetResFileAttrs:
        BSR.W     RESMGR_PROLOG
        MOVE.W    sfaRefNum(A6),D6
        BSR.W     RESMGR_CONT
        BMI.S     CREATERES_CHKEOF_SKIP_2
        MOVE.B    sfaAttrs+1(A6),mAttr(A3)
CREATERES_CHKEOF_SKIP_2:
        BRA.S     CREATERES_CHKEOF_ERR
;---------------------------------------------------------------------------------------------------
; STDMAPENTRY                                                                               $00D90A
;
; The common entry of the traps that take one reference number.
; The number is the word at 8(A6). The map comes back in A3 and A4,
; and D6 is the number, with 0 replaced by SysMap. A missing file
; sets resFNotFound and leaves through the epilog. The caller's
; return address is pushed, so a found map returns to the caller
; with the frame still in place.
;
; In:    8(A6).W  the reference number. The return address is on the stack
; Out:   A3.L  the map. A4.L  its handle. D6.W  the number
;        On an error, the trap exits and ResErr is resFNotFound
; Uses:  D0, A0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
STDMAPENTRY:
        MOVE.L    (SP)+,D0                          ; the caller of this entry
        BSR.W     RESMGR_PROLOG
        MOVE.L    D0,-(SP)
        MOVE.W    (A0),D6
        BSR.W     RESMGR_CONT
        BMI.S     STDMAPENTRY_ERR_2
        RTS
STDMAPENTRY_ERR_2:
        ADDQ.W    #4,SP                             ; drop the caller, and exit the trap
        MOVE.W    #$FF3F,ResErr                     ; resFNotFound
STDMAPENTRY_CONT:
        BRA.W     CMP_WRITE_MAP_SKIP                ; the argument is one word
;---------------------------------------------------------------------------------------------------
; STDMAPENTRY_CONT_2                                                                        $00D928
;
; The first resource in the file, in order of its position in the
; data. A reference, bit 7 of the attributes, is skipped: it has no
; data. D0 comes back as that position. N means there is no resource.
;
; In:    A4.L  the map handle
; Out:   the same as STDMAPENTRY_CONT_3, for a position before every resource
; Uses:  D0, D2-D7, A0, A2-A4
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
STDMAPENTRY_CONT_2:
        MOVEQ     #-1,D0
        BRA.S     FINDNEXT_ENTER
;---------------------------------------------------------------------------------------------------
; STDMAPENTRY_CONT_3                                                                        $00D92C
;
; The resource with the next higher position in the data. Two
; resources at the same position: the earlier one in the map is
; kept, because a later one is not greater. Z means one was found.
; N means this was the last.
;
; In:    A2.L  the current entry. A4.L  the map handle
; Out:   Z  set when there is a next resource. N set when there is not
;        A2.L  that entry. D0.L  its position, the attributes removed
; Uses:  D0, D2-D7, A0, A2-A4 during the search. A3 is restored
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
STDMAPENTRY_CONT_3:
        MOVE.L    rLocn(A2),D0
        AND.L     Lo3Bytes,D0
FINDNEXT_ENTER:
        MOVEM.L   D2-D7/A3-A4,-(SP)
        MOVE.L    D0,D2                             ; the position to pass
        BSR.W     RETURNS_24
        BMI.S     FINDNEXT_RTS
        LEA       MinusOne,A0
        SUBQ.L    #4,A0                             ; rLocn of this dummy is the long at MinusOne
        MOVE.L    A0,D6
        MOVEQ     #-1,D7
        LSR.L     #$1,D7                            ; $7FFFFFFF, above every 24-bit position
FINDNEXT_LOOP:
        TST.B     rAttr(A2)
        BMI.S     STDMAPENTRY_SKIP                  ; bit 7: a reference, no position
        MOVE.L    rLocn(A2),D0
        AND.L     Lo3Bytes,D0
        CMP.L     D0,D2
        BGE.S     STDMAPENTRY_SKIP                  ; not after the current one
        CMP.L     D0,D7
        BLE.S     STDMAPENTRY_SKIP                  ; a closer one is already saved
        MOVE.L    D0,D7
        MOVE.L    A2,D6
STDMAPENTRY_SKIP:
        BSR.W     RETURNS_28
        BPL.S     FINDNEXT_LOOP
FINDNEXT_DONE:
        MOVEA.L   D6,A2
        MOVE.L    D7,D0
        MOVE.L    rLocn(A2),D7
        AND.L     Lo3Bytes,D7
        CMP.L     D0,D7                             ; the dummy is $FFFFFF against $7FFFFFFF, so N
FINDNEXT_RTS:
        MOVEM.L   (SP)+,D2-D7/A3-A4
        RTS
;---------------------------------------------------------------------------------------------------
; FINDNEXT_OFS                                                                              $00D980
;
; How many bytes lie between this resource and the next one, counting
; from the long that holds the size. With no next resource, D0 is the
; distance from this resource to the map: the map's file position,
; less the data's file position, less this position. N is set then,
; and the caller's D7 is kept.
;
; In:    A2.L  the entry. A4.L  the map handle
; Out:   D0.L  the distance. N set when this is the last resource
; Uses:  D0, A0. A2 is restored
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
FINDNEXT_OFS:
        MOVEM.L   D7/A0-A2,-(SP)
        MOVE.L    rLocn(A2),D0
        AND.L     Lo3Bytes,D0
        MOVE.L    D0,D7
        BSR.S     STDMAPENTRY_CONT_3
        BPL.S     FINDNEXT_OFS_LO
        MOVEA.L   (A4),A0
        MOVE.L    resMapOffset(A0),D0
        SUB.L     D7,D0
        SUB.L     (A0),D0                           ; data file position: bytes from here to the map
        MOVEQ     #-1,D7                            ; N, and the caller's D7 is restored below
        BRA.S     FINDNEXT_OFS_RTS
FINDNEXT_OFS_LO:
        SUB.L     D7,D0
FINDNEXT_OFS_RTS:
        MOVEM.L   (SP)+,D7/A0-A2
        RTS
;---------------------------------------------------------------------------------------------------
; UpdateResFile                                                                             $00D9A8
;
; Writes a resource file. A read-only map is left untouched. Each
; resource with resChanged is written at its position. If mapCompact
; is set, the holes between resources are closed: every resource is
; loaded, its position moves down by the hole in front of it, and it
; is written there. The length of the data shrinks by the same amount.
; A changed map is then written after the data, the 16-byte header is
; written at the start of the fork, and the fork is cut off at the
; end of the map.
;
; In:    8(A6).W  the reference number, or 0 for the System file
; Out:   ResErr  the result of the last file call, or 0
; Uses:  D0, A0, and what ResErrProc changes
; Doc:   Inside Macintosh Vol I, The Resource Manager, UpdateResFile
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
UpdateResFIle:
UpdateResFile:
        BSR.W     STDMAPENTRY
        BSR.W     CHECKLOAD_OK_4
        BNE.W     CMP_WRITE_MAP_SKIP                ; mapReadOnly
        BSR.W     STDMAPENTRY_CONT_2
        BMI.S     UPDRES_CHECK_COMPACT
UPDRES_WRITE_LOOP:
        BTST.B    #1,rAttr(A2)                      ; resChanged
        BEQ.S     UPDRES_WRITE_NEXT
        BSR.W     CHECKLOAD_CONT_8
UPDRES_WRITE_NEXT:
        BSR.W     STDMAPENTRY_CONT_3
        BEQ.S     UPDRES_WRITE_LOOP
UPDRES_CHECK_COMPACT:
        BCLR.B    #6,mAttr(A3)                      ; mapCompact
        BEQ.S     CMP_WRITE_MAP
        ST.B      ResLoad
        BSR.W     STDMAPENTRY_CONT_2
        BNE.S     UPDRES_FIXUP                      ; no resource
        MOVE.L    D0,D7
        NEG.L     D7                                ; minus the first position: the hole at the start
UPDRES_ADJ_LOOP:
        TST.L     D7
        BEQ.S     UPDRES_ADJ_NEXT                   ; this resource already starts where it should
        BSR.W     RETURNS_28_CONT                   ; the data has to be in memory to be rewritten
        LEA       rLocn(A2),A0
        MOVE.B    (A0),D0                           ; the attributes share the long with the position
        CLR.B     (A0)
        ADD.L     D7,(A0)
        MOVE.B    D0,(A0)
        BSR.W     CHECKLOAD_CONT_8
UPDRES_ADJ_NEXT:
        BSR.S     FINDNEXT_OFS
        BMI.S     UPDRES_FIXUP
        MOVE.L    D0,D7
        NEG.L     D7                                ; minus the span up to the next resource
        BSR.W     CHECKLOAD_CONT_5                  ; D0 = the size of the data
        ADDQ.L    #4,D0                             ; and the size long
        ADD.L     D0,D7                             ; what remains is the hole after this resource
        BSR.W     STDMAPENTRY_CONT_3
        BRA.S     UPDRES_ADJ_LOOP
UPDRES_FIXUP:
        ADD.L     D7,dataSize(A3)                   ; D7 is zero or the holes, as a negative length
;---------------------------------------------------------------------------------------------------
; CMP_WRITE_MAP                                                                             $00DA14
;
; Writes the map when mapChanged is set, then the 16-byte header at
; the start of the fork. The map is placed just after the data, and
; SetEOF cuts the fork off at the end of the map. mapChanged is
; cleared before the write. A map that was not changed skips the write.
;
; In:    A3.L  the map. A4.L  its handle. D6.W  the reference number
; Out:   the fork. ResErr  the result of the last call
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
CMP_WRITE_MAP:
        BCLR.B    #5,mAttr(A3)                      ; mapChanged
        BEQ.S     CMP_WRITE_MAP_SKIP
        MOVE.L    dataSize(A3),D2
        ADD.L     (A3),D2                           ; file position of the byte after the data
        MOVE.L    D2,resMapOffset(A3)
        MOVE.L    mapSize(A3),D0
        MOVE.L    A3,D1
        BSR.W     CHECKLOAD_EMPTY_2                 ; the map, at that position
        MOVEQ     #16,D0
        BSR.W     CHECKLOAD_CONT_11                 ; the header, at position 0
        BSR.W     CHECKLOAD_OK_3
CMP_WRITE_MAP_SKIP:
        MOVEQ     #2,D0
        BRA.W     RESMGR_EPILOG
;---------------------------------------------------------------------------------------------------
; CloseResFile                                                                              $00DA40
;
; Closes one resource file. A reference number of 0 first closes
; every file in front of the System file, and the System file is
; then closed as well. The file is updated, and every loaded
; resource that is not a reference is released. The map is unlinked.
; Closing the System file clears TopMapHndl and SysMapHndl and sets
; SysMap to -1. Closing the current file makes the following file
; current. The fork is closed and the map handle is disposed.
;
; In:    4(SP).W  the reference number, or 0
; Out:   the list of maps, CurMap, and ResErr
; Uses:  D0, A0, and what ResErrProc changes
; Doc:   Inside Macintosh Vol I, The Resource Manager, CloseResFile
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
CloseResFile:
        TST.W     4(SP)
        BNE.S     CMP_WRITE_MAP_CONT
        BSR.W     RSRCZONEINIT_NEXT                 ; every file before the System file
CMP_WRITE_MAP_CONT:
        BSR.W     STDMAPENTRY
        MOVE.W    D6,-(SP)
        _UpdateResFile
        BSR.W     RETURNS_24
CMP_WRITE_MAP_CONT_2:
        TST.B     rAttr(A2)
        BMI.S     CMP_WRITE_MAP_CONT_3              ; a reference has no handle of its own
        MOVE.L    rHndl(A2),D0
        BEQ.S     CMP_WRITE_MAP_CONT_3
        MOVE.L    D0,-(SP)
        _ReleaseResource
CMP_WRITE_MAP_CONT_3:
        BSR.W     RETURNS_28
        BPL.S     CMP_WRITE_MAP_CONT_2
        BSR.W     RESMGR_CONT                       ; D0 is 0 for the head map, else the map before it
        MOVEA.L   mNext(A3),A0
        TST.L     D0
        BNE.S     CMP_WRITE_MAP_OK
        MOVE.L    A0,TopMapHndl                     ; the following map becomes the head
        BRA.S     CMP_WRITE_MAP_CONT_4
CMP_WRITE_MAP_OK:
        MOVEA.L   D0,A1
        MOVEA.L   (A1),A1
        MOVE.L    A0,mNext(A1)                      ; the previous map skips this one
CMP_WRITE_MAP_CONT_4:
        CMPA.L    SysMapHndl,A4
        BNE.S     CMP_WRITE_MAP_CONT_5
        LEA       TopMapHndl,A0
        CLR.L     (A0)+                             ; TopMapHndl
        CLR.L     (A0)+                             ; SysMapHndl
        ST.B      (A0)+                             ; SysMap = -1
        ST.B      (A0)+
        BRA.S     CMP_WRITE_MAP_NO
CMP_WRITE_MAP_CONT_5:
        CMP.W     CurMap,D6
        BNE.S     CMP_WRITE_MAP_NO
        MOVEA.L   (A0),A0                           ; A0 is still the following map
        MOVE.W    mRefNum(A0),CurMap
CMP_WRITE_MAP_NO:
        BSR.W     CHECKLOAD_CONT_9
        _Close
        MOVE.W    D0,ResErr
        MOVEA.L   A4,A0
        _DisposHandle
        BRA.S     CMP_WRITE_MAP_SKIP
;---------------------------------------------------------------------------------------------------
; SetResPurge                                                                               $00DAB8
;
; Installs CMP_WRITE_MAP_CONT_7 as the purge procedure of the
; application heap, or clears that procedure. The boolean is the
; high byte of the word on the stack. FALSE removes whatever
; procedure is there.
;
; In:    4(SP).B  TRUE installs the procedure
; Out:   purgeProc of ApplZone
; Uses:  D0, A0
; Doc:   Inside Macintosh Vol I, The Resource Manager, SetResPurge
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
SetResPurge:
        MOVEA.L   ApplZone,A0
        MOVE.L    (SP)+,D0                          ; return address
        TST.B     (SP)+                             ; the boolean. PEA does not change the flags
        PEA       CMP_WRITE_MAP_CONT_7(PC)
        BNE.S     CMP_WRITE_MAP_CONT_6
        CLR.L     (SP)
CMP_WRITE_MAP_CONT_6:
        MOVE.L    (SP)+,purgeProc(A0)
        MOVE.L    D0,-(SP)
        RTS
;---------------------------------------------------------------------------------------------------
; CMP_WRITE_MAP_CONT_7                                                                      $00DAD0
;
; The purge procedure. The Memory Manager calls it with the handle
; on the stack, and the procedure pops that handle. Bit 5 of the
; master pointer is the resource flag. Such a handle is passed to
; _WriteResource, which writes it when resChanged is set.
;
; In:    4(SP).L  the handle. 0(SP).L  the return address
; Out:   the resource is written when it was changed
; Uses:  A0, A1
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
CMP_WRITE_MAP_CONT_7:
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0
        BTST.B    #5,(A0)                           ; the resource flag of the master pointer
        BEQ.S     CMP_WRITE_MAP_CONT_8
        MOVE.L    A0,-(SP)
        _WriteResource
CMP_WRITE_MAP_CONT_8:
        JMP       (A1)
;---------------------------------------------------------------------------------------------------
; SetResLoad                                                                                $00DAE0
;
; Sets ResLoad. While it is 0, a resource that is not in memory
; comes back as an empty handle.
;
; In:    4(SP).B  0 stops the loads. Any other byte allows them
; Out:   ResLoad
; Uses:  A0
; Doc:   Inside Macintosh Vol I, The Resource Manager, SetResLoad
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
SetResLoad:
        MOVEA.L   (SP)+,A0
        MOVE.B    (SP)+,ResLoad
        JMP       (A0)
;---------------------------------------------------------------------------------------------------
; CountResources                                                                            $00DAE8
;
; Counts the resources of one type in every open file. The walk
; subtracts one from D7 for each resource, and the negation is the
; count.
;
; In:    8(A6).L  the type
; Out:   crsResult(A6).W  the count
; Uses:  D0, A0, and what ResErrProc changes
; Doc:   Inside Macintosh Vol I, The Resource Manager, CountResources
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
CountResources:
        BSR.W     RESMGR_PROLOG
        MOVE.L    (A0),D1
        MOVEQ     #0,D7
        BSR.S     CMP_WRITE_MAP_CONT_9
        NEG.W     D7
        MOVE.W    D7,crsResult(A6)
        BRA.W     RESMGR_EXIT_5
;---------------------------------------------------------------------------------------------------
; CMP_WRITE_MAP_CONT_9                                                                      $00DAFC
;
; Walks every map from the head. D1 is the type. For each resource of
; that type that is not a reference, D7 is reduced by one. The walk
; stops when D7 reaches 0, which is how GetIndResource finds an index.
; N on return means the resources ran out first.
;
; In:    D1.L  the type. D7.W  the count so far, or the index
; Out:   D7.W  reduced once per resource. N when the type is exhausted
;        A2.L  the entry where the walk stopped
; Uses:  D0, D3-D6, A0, A2-A4
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
CMP_WRITE_MAP_CONT_9:
        BSR.W     RETURNS_20
CMP_WRITE_MAP_CONT_10:
        MOVE.L    D1,D3
        BSR.W     RETURNS_26
        BMI.S     CMP_WRITE_MAP_CONT_12             ; this map has no such type
        BSR.W     RETURNS_27
CMP_WRITE_MAP_CONT_11:
        TST.B     rAttr(A2)
        BMI.S     GETINDRES_SCAN_SKIP               ; a reference is not counted
        SUBQ.W    #1,D7
        BEQ.S     CMP_WRITE_MAP_CONT_13
GETINDRES_SCAN_SKIP:
        BSR.W     RETURNS_28
        BEQ.S     CMP_WRITE_MAP_CONT_11             ; another resource of this type
CMP_WRITE_MAP_CONT_12:
        BSR.W     RESMGR_NEXT_2
        BEQ.S     CMP_WRITE_MAP_CONT_10
CMP_WRITE_MAP_CONT_13:
        RTS
;---------------------------------------------------------------------------------------------------
; GetIndResource                                                                            $00DB24
;
; The resource of a type by index, counting from 1 through every open
; file. The index is counted down by CMP_WRITE_MAP_CONT_9, so D7
; reaching 0 is the entry. An index below 1, or past the last
; resource, returns 0.
;
; In:    8(A6).W  the index. $A(A6).L  the type
; Out:   grsResult(A6).L  the handle, or 0
; Uses:  D0, A0, and what ResErrProc changes
; Doc:   Inside Macintosh Vol I, The Resource Manager, GetIndResource
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
GetIndResource:
        BSR.W     RESMGR_PROLOG
        MOVE.W    (A0)+,D7
        BLE.S     CMP_WRITE_MAP_OK_2
        MOVE.L    (A0)+,D1
        CLR.L     (A0)+                             ; grsResult
        BSR.S     CMP_WRITE_MAP_CONT_9
        BMI.S     CMP_WRITE_MAP_OK_2
CMP_WRITE_MAP_CONT_14:
        BSR.W     RETURNS_28_CONT
        MOVE.L    A0,grsResult(A6)
CMP_WRITE_MAP_OK_2:
        MOVEQ     #6,D0                             ; the index word and the type
        BRA.S     CMP_WRITE_MAP_CONT_16
;---------------------------------------------------------------------------------------------------
; CountTypes                                                                                $00DB40
;
; How many distinct types the open files contain. The list built on
; the stack is removed by the UNLK, and the count is the result.
;
; In:    none
; Out:   ctyResult(A6).W  the count
; Uses:  D0, A0, and what ResErrProc changes
; Doc:   Inside Macintosh Vol I, The Resource Manager, CountTypes
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
CountTypes:
        BSR.W     RESMGR_PROLOG
        BSR.S     CMP_WRITE_MAP_CONT_17
        UNLK      A6                                ; drops the list of types
        MOVE.W    D7,ctyResult(A6)
CMP_WRITE_MAP_CONT_15:
        MOVEQ     #0,D0
CMP_WRITE_MAP_CONT_16:
        BRA.W     RESMGR_EPILOG
;---------------------------------------------------------------------------------------------------
; CMP_WRITE_MAP_CONT_17                                                                     $00DB52
;
; Builds the list of distinct types on the stack, one long each. A
; second LINK, with no local space, owns the list: the caller's UNLK
; removes it without knowing its length. The search starts at the
; head map. A type already on the list is not pushed again, so the
; last new type is the long at (SP).
;
; In:    the return address on the stack
; Out:   D7.W  how many types. (SP) the list. A6.L  the frame of the list
; Uses:  D0, D3, D5, D6, A0-A4, A6, SP
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
CMP_WRITE_MAP_CONT_17:
        MOVEA.L   (SP)+,A0
        LINK.W    A6,#0
        MOVEQ     #0,D7
        BSR.W     RETURNS_20
CMP_WRITE_MAP_FOUND:
        BSR.W     RETURNS_23
        BMI.S     CNTTYPE_NEXT_MAP
CNTTYPE_ENTRY_LP:
        MOVE.L    (A2),D3
        MOVEA.L   SP,A1
        MOVE.W    D7,D0
        SUBQ.W    #1,D0
        BMI.S     CNTTYPE_ENTRY_LP_NO               ; the list is empty
CNTTYPE_ENTRY_LP_LOOP:
        CMP.L     (A1)+,D3
        BEQ.S     CNTTYPE_ENTRY_LP_CONT
        DBF       D0,CNTTYPE_ENTRY_LP_LOOP
CNTTYPE_ENTRY_LP_NO:
        MOVE.L    D3,-(SP)
        ADDQ.W    #1,D7
CNTTYPE_ENTRY_LP_CONT:
        ADDQ.L    #8,A2                             ; the next type
        DBF       D5,CNTTYPE_ENTRY_LP
CNTTYPE_NEXT_MAP:
        BSR.W     RESMGR_NEXT_2
        BEQ.S     CMP_WRITE_MAP_FOUND
        JMP       (A0)
;---------------------------------------------------------------------------------------------------
; GetIndType                                                                                $00DB88
;
; Returns one type by index, from 1. The list is the reverse of the
; search: index 1 is the last new type, at (SP), and a higher index
; is further down the stack. An index that is not in the list stores
; 0. ResErr stays 0.
;
; In:    8(A6).W  the index. $A(A6).L  the address of the long
; Out:   the long at that address
; Uses:  D0, A0, and what ResErrProc changes
; Doc:   Inside Macintosh Vol I, The Resource Manager, GetIndType
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
GetIndType:
        BSR.W     RESMGR_PROLOG
        MOVE.W    (A0)+,D2
        MOVE.L    (A0),D1
        BSR.S     CMP_WRITE_MAP_CONT_17
        MOVEA.L   D1,A0
        CLR.L     (A0)
        SUBQ.W    #1,D2
        BMI.S     CNTTYPE_ENTRY_LP_EXIT
        CMP.W     D2,D7
        BLE.S     CNTTYPE_ENTRY_LP_EXIT             ; the index is past the last type
        ASL.W     #2,D2
        MOVE.L    0(SP,D2.W),(A0)
CNTTYPE_ENTRY_LP_EXIT:
        UNLK      A6
        BRA.S     CMP_WRITE_MAP_OK_2                ; the index word and the pointer
;---------------------------------------------------------------------------------------------------
; UniqueID                                                                                  $00DBA8
;
; An ID from 0 through 32767 that no open file uses for this type.
; The low word of Ticks is combined with _Random, and the search
; repeats while some file already has that ID.
;
; In:    uidType(A6).L  the type
; Out:   uidResult(A6).W  the ID
; Uses:  D0, A0, and what ResErrProc changes
; Doc:   Inside Macintosh Vol I, The Resource Manager, UniqueID
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
UniqueID:
        BSR.W     RESMGR_PROLOG
        MOVE.W    ($016C).W,D7                      ; the low word of Ticks
UNIQID_RETRY:
        BSR.W     RETURNS_20
        SUBQ.W    #2,SP
        _Random
        ADD.W     (SP)+,D7
        ANDI.W    #$7FFF,D7
        MOVE.L    uidType(A6),D3
        MOVE.W    D7,D2
UNIQID_CHECK:
        BSR.W     RETURNS_26
        BMI.S     UNIQID_NEXTMAP
        BSR.W     RETURNS_27
        BSR.W     RESMGR_LOOP_4
        BEQ.S     UNIQID_RETRY                      ; this file already has the ID
UNIQID_NEXTMAP:
        BSR.W     RESMGR_NEXT_2
        BEQ.S     UNIQID_CHECK
        MOVE.W    D2,uidResult(A6)
        BRA.W     RESMGR_EXIT_5
;---------------------------------------------------------------------------------------------------
; GetResource                                                                               $00DBE2
;
; Finds a resource by type and ID, from the current file to the end
; of the list. The handle is loaded according to ResLoad. Nothing
; found leaves 0.
;
; In:    8(A6).W  the ID. $A(A6).L  the type
; Out:   grsResult(A6).L  the handle, or 0
; Uses:  D0, A0, and what ResErrProc changes
; Doc:   Inside Macintosh Vol I, The Resource Manager, GetResource
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
GetResource:
        BSR.W     RESMGR_PROLOG
        BSR.W     RETURNS_21                        ; start at the current file
        MOVE.W    (A0)+,D2
        MOVE.L    (A0)+,D3
        CLR.L     (A0)                              ; grsResult
GETRES_FIND_TYPE:
        BSR.W     RETURNS_26
        BMI.S     GETRES_NEXTMAP
        BSR.W     RETURNS_27
        BSR.W     RESMGR_LOOP_4
        BEQ.W     CMP_WRITE_MAP_CONT_14             ; found: load it and store the handle
GETRES_NEXTMAP:
        BSR.W     RESMGR_NEXT_2
        BEQ.S     GETRES_FIND_TYPE
        BRA.W     CMP_WRITE_MAP_OK_2
;---------------------------------------------------------------------------------------------------
; GetNamedResource                                                                          $00DC0C
;
; Finds a resource by type and name, from the current file on. The
; name in the map and the caller's string are compared with
; _CmpString, lengths in the two halves of D0. An entry with no name
; is skipped. The result is cleared first, so a miss leaves 0.
;
; In:    8(A6).L  the name. gnrType(A6).L  the type
; Out:   gnrResult(A6).L  the handle, or 0
; Uses:  D0, A0, and what ResErrProc changes
; Doc:   Inside Macintosh Vol I, The Resource Manager, GetNamedResource
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
GetNamedResource:
        BSR.W     RESMGR_PROLOG
        BSR.S     RETURNS_21
        MOVEA.L   (A0),A1
        CLR.L     gnrResult(A6)
GETNAMED_LOOP:
        MOVE.L    gnrType(A6),D3
        BSR.W     RETURNS_26
        BMI.S     RESMGR_NEXT
        BSR.W     RETURNS_27
GETNAMED_CMP_NAME:
        BSR.W     RESMGR_CONT_16
        BMI.S     RESMGR_SKIP                       ; this entry has no name
        MOVEQ     #0,D0
        MOVE.B    (A0)+,D0                          ; length of the name in the map
        SWAP      D0
        MOVE.B    (A1)+,D0                          ; length of the caller's string
        _CmpString
        SUBQ.W    #1,A1                             ; back to the length byte, for the next entry
        BEQ.S     GETNAMED_FOUND
RESMGR_SKIP:
        BSR.W     RETURNS_28
        BEQ.S     GETNAMED_CMP_NAME
RESMGR_NEXT:
        BSR.S     RESMGR_NEXT_2
        BEQ.S     GETNAMED_LOOP
        BRA.S     GETNAMED_EXIT
GETNAMED_FOUND:
        BSR.W     RETURNS_28_CONT
        MOVE.L    A0,gnrResult(A6)
GETNAMED_EXIT:
        MOVEQ     #8,D0                             ; the name pointer and the type
        BRA.W     RESMGR_EPILOG
;---------------------------------------------------------------------------------------------------
; RETURNS_20                                                                                $00DC54
;
; The head of the list. A4 is TopMapHndl, A3 is the map, and D6 is
; its reference number. A2 is set to the map as well.
;
; In:    TopMapHndl
; Out:   A2.L, A3.L  the map. A4.L  the handle. D6.W  mRefNum
; Uses:  A2, A3, A4, D6
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
RETURNS_20:
        MOVEA.L   TopMapHndl,A4
        MOVEA.L   (A4),A3
        MOVE.W    mRefNum(A3),D6
        BRA.S     RESMGR_LOOP_CONT
;---------------------------------------------------------------------------------------------------
; RETURNS_21                                                                                $00DC60
;
; The current file. D6 is CurMap, and 0 is replaced by SysMap.
; RESMGR_CONT then finds that map.
;
; In:    CurMap, SysMap
; Out:   the same as RESMGR_CONT
; Uses:  D0, D6, A2-A4
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
RETURNS_21:
        MOVE.W    CurMap,D6
;---------------------------------------------------------------------------------------------------
; RESMGR_CONT                                                                               $00DC64
;
; Finds the map whose reference number is D6. Zero means SysMap. A
; negative number is an error. D0 comes back 0 when the map is the
; head, and otherwise D0 is the handle of the map in front of it.
;
; In:    D6.W  the reference number, or 0 for the System file
; Out:   A3.L  the map. A4.L  its handle. A2.L  the map
;        D0.L  0, or the previous map's handle. N on failure
; Uses:  D0, D6, A2-A4
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
RESMGR_CONT:
        TST.W     D6
        BMI.W     RESMGR_ERR
        BNE.S     RESMGR_CONT_2
        MOVE.W    SysMap,D6
RESMGR_CONT_2:
        MOVEA.L   TopMapHndl,A4
        MOVEQ     #0,D0
        BRA.S     RESMGR_LOOP
RESMGR_FOUND_2:
        MOVE.L    mNext(A3),D0
        BEQ.W     RESMGR_ERR                        ; the number is not in the list
        EXG       D0,A4                             ; A4 advances, D0 keeps the map it left
RESMGR_LOOP:
        MOVEA.L   (A4),A3
        CMP.W     mRefNum(A3),D6
        BNE.S     RESMGR_FOUND_2
RESMGR_LOOP_CONT:
        MOVEA.L   A3,A2
        RTS
;---------------------------------------------------------------------------------------------------
; RESMGR_NEXT_2                                                                             $00DC8E
;
; The map after the one in A4. Z is clear, and D0 is -1, at the end
; of the list. D6 becomes the new file's reference number.
;
; In:    A4.L  the current map handle
; Out:   A3.L, A4.L, A2.L  the next map. D6.W  its number
;        Z clear and N set when there is no next map
; Uses:  D0, D6, A2-A4
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
RESMGR_NEXT_2:
        MOVEA.L   (A4),A3
        MOVEA.L   mNext(A3),A4
        MOVE.L    A4,D0
        BEQ.S     RESMGR_ERR
        MOVEA.L   (A4),A3
        MOVE.W    mRefNum(A3),D6
        BRA.S     RESMGR_EXIT_3
;---------------------------------------------------------------------------------------------------
; RETURNS_23                                                                                $00DCA0
;
; The type list of the map in A4. D5 is the number of types, less 1,
; so -1 means the map has no types and N is set. A2 points at the
; first type entry. A3 stays at the count word.
;
; In:    A4.L  the map handle
; Out:   A3.L  the type list. A2.L  the first type. D5.W  the count, less 1
; Uses:  A2, A3, D5
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
RETURNS_23:
        MOVEA.L   (A4),A3
        ADDA.W    mTypes(A3),A3
        MOVEA.L   A3,A2
        MOVE.W    (A2)+,D5
        RTS
;---------------------------------------------------------------------------------------------------
; RETURNS_24                                                                                $00DCAC
;
; The first resource in the map, in the order of the type list. D3
; is the first type. N means the map has no types. D4 is the number
; of resources of that type, less 1.
;
; In:    A4.L  the map handle
; Out:   A2.L  the first resource entry. D3.L  its type. D4.W  how many follow
;        D5.W  how many types follow the first. N when there are no types
; Uses:  D3-D5, A2, A3
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
RETURNS_24:
        BSR.S     RETURNS_23
        MOVE.L    (A2),D3
        BSR.S     RETURNS_27
        TST.W     D5
        RTS
;---------------------------------------------------------------------------------------------------
; RESMGR_LOOP_4                                                                             $00DCB6
;
; Finds the ID in D2 among the resources of the current type. Z means
; it was found. D4 is the number of resources left to try, less 1.
;
; In:    A2.L  the first resource of the type. D2.W  the ID. D4.W  the count, less 1
; Out:   A2.L  the entry, when Z is set. N when the ID is not here
; Uses:  D4, A2
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
RESMGR_LOOP_4:
        CMP.W     (A2),D2
        BEQ.S     RESMGR_EXIT_3
        ADDA.W    #$000C,A2                         ; the next resource, 12 bytes
        DBF       D4,RESMGR_LOOP_4
        BRA.S     RESMGR_ERR
;---------------------------------------------------------------------------------------------------
; RETURNS_26                                                                                $00DCC4
;
; Finds the type in D3. Z means the type is in this map, and A2 is
; its type entry. N means it is not.
;
; In:    A4.L  the map handle. D3.L  the type
; Out:   A2.L  the type entry. A3.L  the type list. D5.W  the types after it
; Uses:  D5, A2, A3
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
RETURNS_26:
        BSR.S     RETURNS_23
        BMI.S     RESMGR_ERR
RESMGR_LOOP_5:
        CMP.L     (A2),D3
        BEQ.S     RESMGR_EXIT_3
        ADDQ.W    #8,A2
        DBF       D5,RESMGR_LOOP_5
        BRA.S     RESMGR_ERR
;---------------------------------------------------------------------------------------------------
; RETURNS_27                                                                                $00DCD4
;
; From a type entry, the first resource of that type. D4 is the
; number of resources, less 1. The resource list is reached by the
; word offset in the type entry, added to the type list in A3.
;
; In:    A2.L  the type entry. A3.L  the type list
; Out:   A2.L  the first resource. D4.W  the count, less 1
; Uses:  D4, A2
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
RETURNS_27:
        MOVE.W    tCount(A2),D4
        MOVEA.W   tOffset(A2),A2
        ADDA.L    A3,A2
        RTS
;---------------------------------------------------------------------------------------------------
; RESMGR_EXIT_3                                                                             $00DCE0
;
; A found entry. D0 is 0, so Z is set and N is clear.
;---------------------------------------------------------------------------------------------------
RESMGR_EXIT_3:
        MOVEQ     #0,D0
        RTS
;---------------------------------------------------------------------------------------------------
; RESMGR_PROLOG                                                                             $00DCE4
;
; The entry of a trap. ResErr is cleared. D1-D7 and A1-A4 are saved,
; and the frame has $32 bytes for one parameter block. The return
; from the BSR is taken off the stack and used as the return from
; this routine, so the trap continues with A0 at its last argument.
;
; In:    the return address of the BSR, then the trap's stack
; Out:   A0.L  rmLastArg(A6). A6.L  the frame. ResErr  0
; Uses:  A0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
RESMGR_PROLOG:
        CLR.W     ResErr
        MOVEA.L   (SP)+,A0
        LINK.W    A6,#-$32                          ; rmPB bytes for the parameter block
        MOVEM.L   D1-D7/A1-A4,-(SP)
        MOVE.L    A0,-(SP)
        LEA       rmLastArg(A6),A0
        RTS
;---------------------------------------------------------------------------------------------------
; RESMGR_EPILOG                                                                             $00DCFA
;
; The exit of a trap. D0 is how many bytes of arguments to drop. The
; saved registers come back. ResErr is returned in D0. When that is
; not 0 and ResErrProc is not NIL, the return is into ResErrProc,
; which then returns to the caller of the trap.
;
; In:    D0.L  the size of the arguments. A6.L  the frame
; Out:   D0.W  ResErr
; Uses:  A0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
RESMGR_EPILOG:
        MOVEM.L   (SP)+,D1-D7/A1-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.L    D0,SP
        MOVE.L    A0,-(SP)
        MOVE.W    ResErr,D0
        BEQ.S     RESMGR_EPILOG_RTS
        MOVE.L    ResErrProc,-(SP)
        BNE.S     RESMGR_EPILOG_RTS                 ; RTS will enter the procedure
        ADDQ.W    #4,SP
RESMGR_EPILOG_RTS:
        RTS
;---------------------------------------------------------------------------------------------------
; RESMGR_ERR                                                                                $00DD16
;
; A search that failed. D0 is -1, so N is set.
;---------------------------------------------------------------------------------------------------
RESMGR_ERR:
        MOVEQ     #-1,D0
        RTS
;---------------------------------------------------------------------------------------------------
; RETURNS_24_CONT_4                                                                         $00DD1A
;
; Used by AddReference. The handle must be a resource in the System
; file. The current file is then searched for a reference to it: an
; entry of the same type, with bit 7 set, whose word at offset 8 is
; the System resource's ID. Z means that reference is already there.
;
; In:    A1.L  the handle
; Out:   Z when the current file already refers to it. N when it does not,
;        or when the handle is not a System resource
;        D2.W  the System resource's ID. D3.L  its type
; Uses:  D0, D2-D6, A0, A2-A4
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
RETURNS_24_CONT_4:
        BSR.S     RESMGR_CONT_12
        BMI.S     RESMGR_ERR
        CMP.W     SysMap,D6
        BNE.S     RESMGR_ERR
        MOVE.W    (A2),D2
        BSR.W     RETURNS_21                        ; back to the current file
        BSR.S     RETURNS_26
        BMI.S     RESMGR_ERR
        BSR.S     RETURNS_27
RETURNS_24_CONT_5:
        TST.B     rAttr(A2)
        BPL.S     RETURNS_24_CONT_6                 ; not a reference
        CMP.W     8(A2),D2                          ; the System ID stored in the reference
        BEQ.S     RESMGR_EXIT_3
RETURNS_24_CONT_6:
        BSR.S     RETURNS_28
        BEQ.S     RETURNS_24_CONT_5
        BRA.S     RESMGR_ERR
;---------------------------------------------------------------------------------------------------
; RESMGR_CONT_12                                                                            $00DD42
;
; Finds the entry whose handle is A1, starting at the head of the
; list. A NIL handle fails. On success D3 is the type, D6 is the
; file, and A2 is the entry.
;
; In:    A1.L  the handle
; Out:   Z on success. N when no map contains the handle
;        A2.L  the entry. D3.L  the type. D6.W  the file. A4.L  the map
; Uses:  D0, D3-D6, A2-A4
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
RESMGR_CONT_12:
        MOVE.L    A1,D0
        BEQ.S     RESMGR_ERR
        BSR.W     RETURNS_20
RESMGR_CONT_13:
        BSR.W     RETURNS_24
        BMI.S     RESMGR_EMPTY
FINDRES_HANDLE_LOOP:
        TST.B     rAttr(A2)
        BMI.S     FINDRES_HANDLE_NEXT               ; a reference's word is not a handle
        CMPA.L    rHndl(A2),A1
        BEQ.S     RESMGR_EXIT_3
FINDRES_HANDLE_NEXT:
        BSR.S     RETURNS_28
        BPL.S     FINDRES_HANDLE_LOOP
RESMGR_EMPTY:
        BSR.W     RESMGR_NEXT_2
        BEQ.S     RESMGR_CONT_13
        BRA.S     RESMGR_ERR
;---------------------------------------------------------------------------------------------------
; RESMGR_CONT_16                                                                            $00DD68
;
; The name of the entry in A2. The word at rNameOff is -1 when the
; resource has no name: D0 is then -1 and A0 points at RESOURCE_MAP,
; whose first byte is an empty string. Otherwise A0 points at the
; Pascal string in the map and D0 is 0.
;
; In:    A2.L  the entry. A4.L  the map handle
; Out:   A0.L  the string. N set when there is no name
; Uses:  D0, A0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
RESMGR_CONT_16:
        MOVE.W    rNameOff(A2),D0
        BMI.S     RESMGR_CONT_16_EXIT
        MOVEA.L   (A4),A0
        ADDA.W    mNames(A0),A0
        ADDA.W    D0,A0
        BRA.W     RESMGR_EXIT_3
RESMGR_CONT_16_EXIT:
        LEA       RESOURCE_MAP(PC),A0
        BRA.S     RESMGR_ERR
;---------------------------------------------------------------------------------------------------
; RETURNS_28                                                                                $00DD80
;
; The next resource after A2. Within a type, D0 is 0. At the end of
; a type, D4 and D3 are reloaded from the next type entry and D0 is
; 1, so a caller that wants only this type can see the difference.
; N means there is no further resource in the map.
;
; The entries of every type are contiguous, so advancing 12 bytes
; lands on the next type's first resource. The new D4 is that type's
; count, less 1.
;
; In:    A2.L  the current entry. A3.L  the type list
;        D4.W  resources still after this one in the type
;        D5.W  types still after this one
; Out:   A2.L  the next entry. D0.L  0 in the same type, 1 in the next, -1 at the end
;        D3.L  the type, once it changes. D4.W  the new count, less 1
; Uses:  D0, D3, D4, D5, A2
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
RETURNS_28:
        ADDA.W    #$000C,A2
        SUBQ.W    #1,D4
        BPL.W     RESMGR_EXIT_3
        SUBQ.W    #1,D5
        BMI.S     RESMGR_ERR
        MOVE.W    (A3),D0                           ; number of types, less 1
        SUB.W     D5,D0                             ; the index of the next type
        ASL.W     #3,D0                             ; 8 bytes each
        MOVE.L    2(A3,D0.W),D3                     ; the type, past the count word
        MOVE.W    6(A3,D0.W),D4                     ; tCount of that type
        MOVEQ     #1,D0
        RTS
;---------------------------------------------------------------------------------------------------
; RETURNS_28_CONT                                                                           $00DDA0
;
; The handle for the entry in A2, in A0. Bit 7 is a reference: CurMap
; and SysMap are exchanged, so a nested GetResource starts at the
; System file, and they are exchanged again on the way out. The
; reference is resolved by name when it has one, and by its stored
; ID otherwise. A named lookup that returns NIL tries the ID too.
;
; A clear bit 7 continues in RETURNS_28_CONT_3 and loads the data.
;
; In:    A2.L  the entry. A4.L  the map. D3.L  the type. D6.W  the file
;        ResLoad  for a real resource
; Out:   A0.L  the handle, or 0. CurMap and SysMap are as they were
; Uses:  D0, D1, A0-A3
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
RETURNS_28_CONT:
        MOVE.B    rAttr(A2),D1
        BPL.S     RETURNS_28_CONT_3
        BSR.S     RETURNS_28_NO                     ; CurMap becomes the System file
        ADDQ.W    #8,A2
        MOVE.W    (A2),D1                           ; the System resource's ID
        BSR.S     RESMGR_CONT_16                    ; its name, at offset 10 of the entry
        BMI.S     RETURNS_28_CONT_2
        SUBQ.W    #4,SP
        MOVE.L    D3,-(SP)
        MOVE.L    A0,-(SP)
        _GetNamedResource
        MOVEA.L   (SP)+,A0
        MOVE.L    A0,D0
        BNE.S     RETURNS_28_NO                     ; found: swap the maps back
RETURNS_28_CONT_2:
        SUBQ.W    #4,SP
        MOVE.L    D3,-(SP)
        MOVE.W    D1,-(SP)
        _GetResource
        MOVEA.L   (SP)+,A0
RETURNS_28_NO:
        MOVE.W    CurMap,D0
        MOVE.W    SysMap,CurMap
        MOVE.W    D0,SysMap
        RTS
;---------------------------------------------------------------------------------------------------
; RETURNS_28_CONT_3                                                                         $00DDD8
;
; Loads the resource in A2, or makes a handle for it. resSysHeap
; selects the system heap; every other new handle is in the current
; zone. TheZone is restored on every exit.
;
; ResLoad clear: an existing handle is returned as it is, and a
; missing one is an empty handle. ResLoad set: a missing handle is
; created at the size in the file, and an empty handle is given
; memory again. The size long is read first. A locked resource
; reserves that many bytes low in the heap before the handle is made.
; The data is then read, and the master pointer receives the lock,
; the purge bit and the resource flag.
;
; A2 is turned into an offset while the map can move. A read error
; returns A0 as 0 and leaves ResErr set. The handle, if one was
; made, stays in the entry.
;
; In:    A2.L  the entry. A4.L  the map. D1.B  the attributes. D6.W  the file
;        ResLoad, TheZone
; Out:   A0.L  the handle, or 0. The entry's handle. TheZone restored
; Uses:  D0-D2, A0-A3
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
RETURNS_28_CONT_3:
        MOVE.L    TheZone,-(SP)
        BTST.B    #6,D1                             ; resSysHeap
        BEQ.S     CHECKLOAD_NO
        MOVE.L    SysZone,TheZone
CHECKLOAD_NO:
        MOVEA.L   rHndl(A2),A0
        SUBA.L    (A4),A3                           ; an offset, in case the map moves
        TST.B     ResLoad
        BEQ.S     CHECKLOAD_CONT_2_EMPTY
        MOVE.L    A0,D0
        BNE.S     CHECKLOAD_OK
        BSR.S     CHECKLOAD_NO_CONT                 ; D0 = the size
        _NewHandle
        BEQ.S     CHECKLOAD_CONT_2
        BRA.S     CHECKLOAD_CONT_2_ERR
;---------------------------------------------------------------------------------------------------
; CHECKLOAD_NO_CONT                                                                         $00DE00
;
; The size of the resource, from the long in front of its data. A2
; becomes an offset. A locked resource asks _ResrvMem for that many
; bytes before the caller allocates the handle.
;
; In:    A2.L  the entry. D1.B  the attributes. D6.W  the file
; Out:   D0.L  the size. A2.L  an offset into the map
; Uses:  D0, D2, A2
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
CHECKLOAD_NO_CONT:
        BSR.S     CHECKLOAD_CONT_5
        SUBA.L    (A4),A2
        BTST.B    #4,D1                             ; resLocked
        BEQ.S     CHECKLOAD_NO_CONT_2
        MOVE.L    D0,D2
        _ResrvMem
        MOVE.L    D2,D0
CHECKLOAD_NO_CONT_2:
        RTS
CHECKLOAD_OK:
        TST.L     (A0)
        BNE.S     CHECKLOAD_CONT_2_NO               ; the data is already in memory
        BSR.S     CHECKLOAD_NO_CONT
        _ReallocHandle
        BMI.S     CHECKLOAD_CONT_2_ERR
CHECKLOAD_CONT_2:
        ADDA.L    (A4),A2
        MOVE.L    A0,rHndl(A2)
        BSR.S     CHECKLOAD_CONT_6                  ; read the data
        BSR.S     CHECKLOAD_SKIP_2_CONT             ; the flags of the master pointer
        MOVE.W    ResErr,D0
        BEQ.S     CHECKLOAD_CONT_2_NO
        SUBA.L    (A4),A2
CHECKLOAD_CONT_2_ERR:
        MOVE.W    D0,ResErr
        SUBA.L    A0,A0
        BRA.S     CHECKLOAD_CONT_2_CONT
CHECKLOAD_CONT_2_EMPTY:
        MOVE.L    A0,D0
        BNE.S     CHECKLOAD_CONT_2_NO
        SUBA.L    (A4),A2
        MOVEQ     #4,D0
        _NewHandle
        _EmptyHandle                                ; a handle with no data
CHECKLOAD_CONT_2_CONT:
        ADDA.L    (A4),A2
CHECKLOAD_CONT_2_NO:
        MOVE.L    A0,D0
        BEQ.S     CHECKLOAD_SKIP_2
        MOVE.L    A0,rHndl(A2)
CHECKLOAD_SKIP_2:
        ADDA.L    (A4),A3
        MOVE.L    (SP)+,TheZone
        RTS
;---------------------------------------------------------------------------------------------------
; CHECKLOAD_SKIP_2_CONT                                                                     $00DE54
;
; Copies lock, purge and the resource flag into the master pointer.
; LSL by 3 makes resLocked the sign bit and leaves resPurgeable in
; X. MOVEQ does not change X: $81 is locked and $80 is not. ROXR by
; 2 then puts the lock in bit 7, the purge bit in bit 6, and a 1 in
; bit 5, which marks the block as a resource. The low 5 bits of the
; flag byte are kept.
;
; In:    A0.L  the handle. D1.B  the attributes
; Out:   the flag byte of the master pointer
; Uses:  D1
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
CHECKLOAD_SKIP_2_CONT:
        LSL.B     #3,D1
        BPL.S     CHECKLOAD_SKIP_2_NO
        MOVEQ     #-127,D1                          ; $81
        BRA.S     CHECKLOAD_CONT_4
CHECKLOAD_SKIP_2_NO:
        MOVEQ     #-128,D1                          ; $80
CHECKLOAD_CONT_4:
        ROXR.B    #2,D1
        ANDI.B    #$1F,(A0)
        OR.B      D1,(A0)
        RTS
;---------------------------------------------------------------------------------------------------
; CHECKLOAD_CONT_5                                                                          $00DE68
;
; Reads the size long that sits in front of the resource. resChanged
; is cleared, because the read goes through CHECKLOAD_CONT_7.
;
; In:    A2.L  the entry. A4.L  the map. D6.W  the file
; Out:   D0.L  the size. ResErr  the result of the read
; Uses:  D0, A0, A1. A2 and A3 change only when the map moves
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
CHECKLOAD_CONT_5:
        MOVEM.L   D1-D2/A0-A1,-(SP)
        BSR.S     CHECKLOAD_CONT_7
        SUBQ.L    #4,SP                             ; the buffer is this long
        MOVE.L    SP,D1
        MOVEQ     #4,D0
        BSR.S     CHECKLOAD_CONT_10
        MOVE.L    (SP)+,D0
        MOVEM.L   (SP)+,D1-D2/A0-A1
        RTS
;---------------------------------------------------------------------------------------------------
; CHECKLOAD_CONT_6                                                                          $00DE7E
;
; Reads the resource into its handle. D2 is the size from the size
; long, and the read starts 4 bytes after that long.
;
; In:    A2.L  the entry, with a handle of the right size. D2.L  the size
;        D6.W  the file. A4.L  the map
; Out:   ResErr
; Uses:  A2, A3 when the map moves
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
CHECKLOAD_CONT_6:
        MOVEM.L   D0-D2/A0-A1,-(SP)
        BSR.S     CHECKLOAD_CONT_7
        BSR.S     CHECKLOAD_CONT_5
        ADDQ.L    #4,D2                             ; the data follows the size
        MOVE.L    (A1),D1
        BSR.S     CHECKLOAD_CONT_10
CHECKLOAD_EXIT_2:
        MOVEM.L   (SP)+,D0-D2/A0-A1
        RTS
;---------------------------------------------------------------------------------------------------
; CHECKLOAD_CONT_7                                                                          $00DE92
;
; Clears resChanged and computes where the size long sits in the
; file: the 24-bit position plus the file position of the data. A1
; is the resource handle.
;
; In:    A2.L  the entry. A4.L  the map handle
; Out:   D2.L  the file position. A0.L  the map. A1.L  the handle
;        resChanged is clear
; Uses:  D2, A0, A1
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
CHECKLOAD_CONT_7:
        ANDI.B    #$FD,rAttr(A2)                    ; clear resChanged
        MOVEA.L   (A4),A0
        MOVE.L    rLocn(A2),D2
        AND.L     Lo3Bytes,D2
        ADD.L     (A0),D2                           ; the file position of the data
        MOVEA.L   rHndl(A2),A1
        RTS
;---------------------------------------------------------------------------------------------------
; CHECKLOAD_CONT_8                                                                          $00DEAA
;
; Writes one resource: the size long, then the bytes. An empty handle
; is written as a size of 0. resChanged is cleared first.
;
; In:    A2.L  the entry. A4.L  the map. D6.W  the file
; Out:   ResErr  the result of the last write
; Uses:  A2, A3 when the map moves
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
CHECKLOAD_CONT_8:
        MOVEM.L   D0-D2/A0-A1,-(SP)
        BSR.S     CHECKLOAD_CONT_7
        MOVEA.L   A1,A0
        _GetHandleSize
        BPL.S     CHECKLOAD_OK_2
        MOVEQ     #0,D0
CHECKLOAD_OK_2:
        MOVE.L    D0,-(SP)
        MOVE.L    SP,D1
        MOVEQ     #4,D0
        BSR.S     CHECKLOAD_EMPTY_2
        ADDQ.L    #4,D2
        MOVE.L    (A1),D1
        MOVE.L    (SP)+,D0
        BSR.S     CHECKLOAD_EMPTY_2
        BRA.S     CHECKLOAD_EXIT_2
;---------------------------------------------------------------------------------------------------
; CHECKLOAD_CONT_9                                                                          $00DECA
;
; Fills the parameter block in the frame. D6 is ioRefNum, D1 is the
; buffer, D0 is the count, and D2 is the file position from the start.
;
; In:    A6.L  the frame. D0.L, D1.L, D2.L, D6.W  as a positioned read or write
; Out:   A0.L  the parameter block
; Uses:  A0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
CHECKLOAD_CONT_9:
        LEA       ioRefNum-rmPB(A6),A0
        MOVE.W    D6,(A0)+
        ADDQ.W    #6,A0                             ; to ioBuffer
        MOVE.L    D1,(A0)+
        MOVE.L    D0,(A0)+                          ; ioReqCount
        ADDQ.W    #4,A0                             ; across ioActCount
        MOVE.W    #1,(A0)+                          ; ioPosMode = fsFromStart
        MOVE.L    D2,(A0)+                          ; ioPosOffset
        LEA       -rmPB(A6),A0
        RTS
;---------------------------------------------------------------------------------------------------
; CHECKLOAD_CONT_10                                                                         $00DEE4
;
; Reads D0 bytes from file position D2 into the buffer D1. The caller
; turns A2 and A3 into offsets before the call, when the map can move.
;
; In:    the same as CHECKLOAD_CONT_9
; Out:   ResErr, and N on an error
; Uses:  A0, A1
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
CHECKLOAD_CONT_10:
        MOVEM.L   D0/A0-A1,-(SP)
        BSR.S     CHECKLOAD_CONT_9
        _Read
        BRA.S     CHECKLOAD_ERR_3
;---------------------------------------------------------------------------------------------------
; CHECKLOAD_CONT_11                                                                         $00DEEE
;
; Writes at the start of the fork. D2 is forced to 0.
;---------------------------------------------------------------------------------------------------
CHECKLOAD_CONT_11:
        MOVEQ     #0,D2
;---------------------------------------------------------------------------------------------------
; CHECKLOAD_EMPTY_2                                                                         $00DEF0
;
; Writes D0 bytes from buffer D1 at file position D2.
;
; In:    the same as CHECKLOAD_CONT_9
; Out:   ResErr, and N on an error
; Uses:  A0, A1
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
CHECKLOAD_EMPTY_2:
        MOVEM.L   D0/A0-A1,-(SP)
        BSR.S     CHECKLOAD_CONT_9
        _Write
CHECKLOAD_ERR_3:
        MOVE.W    D0,ResErr
CHECKLOAD_EXIT_3:
        MOVEM.L   (SP)+,D0/A0-A1
        RTS
;---------------------------------------------------------------------------------------------------
; CHECKLOAD_OK_3                                                                            $00DF02
;
; Sets the end of the fork to the end of the map, when the map is
; not read-only. The end is resMapOffset plus mapSize.
;
; In:    A4.L  the map handle. D6.W  the file. A6.L  the frame
; Out:   ResErr  the result of _SetEOF, or left alone when the map is read-only
; Uses:  D0, A0, A1
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
CHECKLOAD_OK_3:
        MOVEM.L   D0/A0-A1,-(SP)
        BSR.S     CHECKLOAD_OK_4
        BNE.S     CHECKLOAD_EXIT_3
        BSR.S     CHECKLOAD_CONT_9
        MOVEA.L   (A4),A1
        MOVE.L    resMapOffset(A1),D0
        ADD.L     mapSize(A1),D0
        MOVE.L    D0,ioLEOF(A0)
        _SetEOF
        BRA.S     CHECKLOAD_ERR_3
;---------------------------------------------------------------------------------------------------
; CHECKLOAD_CONT_9_CONT_5                                                                   $00DF1E
;
; Makes room for a resource whose data has grown, or for a new one.
; The last resource grows in place when it needs more bytes than the
; gap in front of the map. A resource with another one after it, and
; not enough bytes before that neighbor, is moved to the end of the
; data and mapCompact is set, so the hole is closed on the next
; update. The map's file position and the data length both grow, and
; mapChanged is set. SetEOF then extends the fork.
;
; AddResource enters at CHECKLOAD_CONT_9_CONT_9, which always places
; the data at the old end of the data.
;
; In:    A2.L  the entry. A4.L  the map. D6.W  the file
; Out:   the position in the entry, the header longs, mapChanged, and the fork
; Uses:  D0, D1, A0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
CHECKLOAD_CONT_9_CONT_5:
        BSR.S     CHECKLOAD_CONT_14
        BSR.W     FINDNEXT_OFS
        BPL.S     CHECKLOAD_CONT_9_CONT_8
        SUB.L     D0,D1                             ; how many more bytes the last resource needs
        BLE.S     CHECKLOAD_CONT_9_CONT_11
        BSR.S     CHECKLOAD_CONT_9_CONT_7
        BRA.S     CHECKLOAD_CONT_9_CONT_10
;---------------------------------------------------------------------------------------------------
; CHECKLOAD_CONT_14                                                                         $00DF2E
;
; The handle's size plus 4, for the size long in the file. D0 and D1
; both receive it.
;
; In:    A2.L  the entry, with a handle
; Out:   D0.L, D1.L  the size plus 4
; Uses:  D0, D1, A0
;---------------------------------------------------------------------------------------------------
CHECKLOAD_CONT_14:
        MOVEA.L   rHndl(A2),A0
        _GetHandleSize
        ADDQ.W    #4,D0
        MOVE.L    D0,D1
        RTS
;---------------------------------------------------------------------------------------------------
; CHECKLOAD_CONT_9_CONT_7                                                                   $00DF3A
;
; Adds D1 to the map's file position and to the data length. D0
; comes back as the data length from before the add, which is the
; position where new data can start.
;
; In:    A4.L  the map handle. D1.L  how many bytes to add
; Out:   D0.L  the old data length. The two header longs are larger
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
CHECKLOAD_CONT_9_CONT_7:
        MOVEA.L   (A4),A0
        ADDQ.L    #4,A0                             ; resMapOffset
        ADD.L     D1,(A0)+
        MOVE.L    (A0),D0                           ; dataSize, before it grows
        ADD.L     D1,(A0)
        SUBQ.L    #8,A0
        RTS
CHECKLOAD_CONT_9_CONT_8:
        CMP.L     D0,D1
        BLE.S     CHECKLOAD_CONT_9_CONT_11          ; the bytes before the next resource are enough
        MOVEA.L   (A4),A0
        BSET.B    #6,mAttr(A0)                      ; mapCompact: a hole is left behind
CHECKLOAD_CONT_9_CONT_9:
        BSR.S     CHECKLOAD_CONT_14
        BSR.S     CHECKLOAD_CONT_9_CONT_7
        MOVE.B    rAttr(A2),-(SP)
        MOVE.L    D0,rLocn(A2)                      ; the position is the old end of the data
        MOVE.B    (SP)+,rAttr(A2)
CHECKLOAD_CONT_9_CONT_10:
        BSET.B    #5,mAttr(A0)                      ; mapChanged
CHECKLOAD_CONT_9_CONT_11:
        BRA.S     CHECKLOAD_OK_3
;---------------------------------------------------------------------------------------------------
; CHECKLOAD_OK_4                                                                            $00DF6C
;
; Tests mapReadOnly. Z is set when the file may be written.
;
; In:    A4.L  the map handle
; Out:   Z from bit 7 of mAttr. A0.L  the map
; Uses:  A0
;---------------------------------------------------------------------------------------------------
CHECKLOAD_OK_4:
        MOVEA.L   (A4),A0
        BTST.B    #7,mAttr(A0)
        RTS
;---------------------------------------------------------------------------------------------------
; CHECKLOAD_OK_4_CONT                                                                       $00DF76
;
; Checks that a change will fit, then puts the sizes back. The map
; handle is grown by 280 bytes and returned to its old size. The
; fork is extended by 280 bytes plus the size of the handle in A1,
; when A1 is not NIL, and SetEOF puts the old end back. A negative
; result in D2 means there is no room. A read-only map fails the
; same way. A2 and A3 are offsets across the calls.
;
; In:    A4.L  the map. A1.L  the resource handle, or NIL. D6.W  the file
; Out:   D2.W  negative when the grow fails. ResErr
;        Z from that test, for the callers that BEQ
; Uses:  D0-D2, A0, A1. A2 and A3 are restored as pointers
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
CHECKLOAD_OK_4_CONT:
        MOVEM.L   D0-D2/A0-A1,-(SP)
        SUBA.L    (A4),A3
        SUBA.L    (A4),A2
        MOVEQ     #70,D1
        ASL.W     #2,D1                             ; 280 bytes of room in the map
        MOVEA.L   A4,A0
        _GetHandleSize
        MOVE.L    D0,D2
        ADD.L     D1,D0
        _SetHandleSize
        EXG       D0,D2
        _SetHandleSize                              ; back to the old size
        TST.W     D2
        BMI.S     CHECKLOAD_SKIP_3_CONT
        BSR.S     CHECKLOAD_OK_4
        BNE.S     CHECKLOAD_SKIP_3_CONT
        MOVE.L    A1,D0
        BEQ.S     CHECKLOAD_SKIP_3                  ; no resource data to allow for
        MOVEA.L   A1,A0
        _GetHandleSize
        MOVE.L    D0,D2
        BMI.S     CHECKLOAD_SKIP_3_CONT
        ADD.L     D0,D1
CHECKLOAD_SKIP_3:
        BSR.W     CHECKLOAD_CONT_9
        LEA       ioLEOF(A0),A1
        _GetEOF
        MOVE.L    (A1),D2
        ADD.L     D1,(A1)
        _SetEOF
        EXG       D0,D2
        MOVE.L    D0,(A1)                           ; the old end
        _SetEOF
CHECKLOAD_SKIP_3_CONT:
        MOVE.W    D2,ResErr
        ADDA.L    (A4),A3
        ADDA.L    (A4),A2
        MOVEM.L   (SP)+,D0-D2/A0-A1
        RTS
;---------------------------------------------------------------------------------------------------
; LoadResource                                                                              $00DFCA
;
; Reads a resource into its handle when the master pointer is NIL.
; ResLoad is forced on for the load and then restored. A handle that
; already has data is left alone. A handle that is not a resource
; sets resNotFound. D0 and A0 of the caller are preserved, and the
; argument is removed by the exit past the epilog.
;
; In:    the handle on the stack
; Out:   the data, when the handle was empty. ResErr
; Uses:  the registers the load uses. D0 and A0 come back
; Doc:   Inside Macintosh Vol I, The Resource Manager, LoadResource
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
LoadResource:
        MOVEM.L   D0/A0,-(SP)
        PEA       LOADRESOURCE_EXIT(PC)
        BSR.W     RESMGR_PROLOG
        MOVEA.L   lrsHandle(A6),A1
        TST.L     (A1)
        BNE.S     LOADRESOURCE_SKIP                 ; the data is already there
        BSR.W     RESMGR_CONT_12
        BEQ.S     LOADRESOURCE_FOUND
        MOVE.W    #$FF40,ResErr                     ; resNotFound
        BRA.S     LOADRESOURCE_SKIP
LOADRESOURCE_FOUND:
        MOVE.B    ResLoad,-(SP)
        ST.B      ResLoad
        BSR.W     RETURNS_28_CONT
        MOVE.B    (SP)+,ResLoad
LOADRESOURCE_SKIP:
        BRA.W     CMP_WRITE_MAP_CONT_15             ; the epilog drops nothing; the exit does
LOADRESOURCE_EXIT:
        MOVEM.L   (SP)+,D0/A0
        MOVE.L    (SP)+,(SP)                        ; the return address takes the place of the handle
        RTS
;---------------------------------------------------------------------------------------------------
; ReleaseResource                                                                           $00E008
;
; Disposes the handle and clears it in the map. A resource with
; resChanged is left in the map. A handle that is not a resource
; sets resNotFound.
;
; In:    8(A6).L  the handle
; Out:   the entry's handle is 0, and the block is freed
; Uses:  D0, A0, and what ResErrProc changes
; Doc:   Inside Macintosh Vol I, The Resource Manager, ReleaseResource
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
ReleaseResource:
        BSR.S     WRITERESOURCE_CONT_2
        BTST.B    #1,rAttr(A2)                      ; resChanged: keep it
        BNE.S     RELEASERESOURCE_SKIP_2
        MOVEA.L   A1,A0
        _DisposHandle
        BRA.S     RELEASERESOURCE_SKIP
;---------------------------------------------------------------------------------------------------
; DetachResource                                                                            $00E018
;
; Forgets the handle without disposing it. Bit 5 of the master
; pointer, the resource flag, is cleared, and the map no longer
; points at the handle. resChanged keeps the resource in the map.
;
; In:    8(A6).L  the handle
; Out:   the entry's handle is 0. The caller's handle is still valid
; Uses:  D0, A0, and what ResErrProc changes
; Doc:   Inside Macintosh Vol I, The Resource Manager, DetachResource
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
DetachResource:
        BSR.S     WRITERESOURCE_CONT_2
        BTST.B    #1,rAttr(A2)
        BNE.S     RELEASERESOURCE_SKIP_2
        BCLR.B    #5,(A1)                           ; no longer a resource block
RELEASERESOURCE_SKIP:
        CLR.L     rHndl(A2)
RELEASERESOURCE_SKIP_2:
        BRA.S     CHANGEDRESOURCE_EPILOG
;---------------------------------------------------------------------------------------------------
; ChangedResource                                                                           $00E02C
;
; Marks a resource changed and makes room for its data in the file.
; The purge bit of the master pointer is cleared for the call and
; restored afterwards, so the block cannot be purged while the file
; is updated. A protected resource, or a file with no room, leaves
; the entry unchanged. The data is not written here.
;
; In:    8(A6).L  the handle
; Out:   resChanged, and space in the fork. ResErr
; Uses:  D0, A0, and what ResErrProc changes
; Doc:   Inside Macintosh Vol I, The Resource Manager, ChangedResource
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
ChangedResource:
        BSR.S     WRITERESOURCE_CONT_2
        MOVE.B    (A1),D7                           ; the flag byte, to put back
        BCLR.B    #6,(A1)                           ; not purgeable during the update
        BTST.B    #3,rAttr(A2)                      ; resProtected
        BNE.S     CHANGEDRESOURCE_ERR
        BSR.W     CHECKLOAD_OK_4_CONT
        BMI.S     CHANGEDRESOURCE_ERR
        BSET.B    #1,rAttr(A2)                      ; resChanged
        BSR.W     CHECKLOAD_CONT_9_CONT_5
CHANGEDRESOURCE_ERR:
        MOVE.B    D7,(A1)
CHANGEDRESOURCE_EPILOG:
        BRA.S     RESMGR_EXIT_5
;---------------------------------------------------------------------------------------------------
; WriteResource                                                                             $00E050
;
; Writes one changed resource. A read-only file, or a resource that
; is not marked changed, is skipped.
;
; In:    8(A6).L  the handle
; Out:   the bytes in the fork, and resChanged clear after a write
; Uses:  D0, A0, and what ResErrProc changes
; Doc:   Inside Macintosh Vol I, The Resource Manager, WriteResource
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
WriteResource:
        BSR.S     WRITERESOURCE_CONT_2
        BSR.W     CHECKLOAD_OK_4
        BNE.S     WRITERESOURCE_SKIP
        BTST.B    #1,rAttr(A2)
        BEQ.S     WRITERESOURCE_SKIP
        BSR.W     CHECKLOAD_CONT_8
WRITERESOURCE_SKIP:
        BRA.S     RESMGR_EXIT_5
;---------------------------------------------------------------------------------------------------
; WRITERESOURCE_CONT_2                                                                      $00E066
;
; The common entry of the traps that take a handle. The entry is
; found from the handle. A miss sets resNotFound and exits the trap,
; dropping the return into the caller of this routine.
;
; In:    8(A6).L  the handle, once the frame exists. The caller's return is on the stack
; Out:   A1.L  the handle. A2.L  the entry. D6.W  the file. A4.L  the map
;        On a miss, the trap has already exited
; Uses:  D0, A0
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
WRITERESOURCE_CONT_2:
        MOVE.L    (SP)+,D0
        BSR.W     RESMGR_PROLOG
        MOVE.L    D0,-(SP)
        MOVEA.L   (A0),A1
        BSR.W     RESMGR_CONT_12
        BEQ.S     WRITERESOURCE_EXIT
        ADDQ.W    #4,SP
        MOVE.W    #$FF40,ResErr                     ; resNotFound
        BRA.S     RESMGR_EXIT_5
;---------------------------------------------------------------------------------------------------
; HomeResFile                                                                               $00E080
;
; The reference number of the file that contains the handle. The
; result is set to -1 first, and it stays -1 when the handle is not
; a resource. The System file is returned as 0.
;
; In:    8(A6).L  the handle
; Out:   hrfResult(A6).W  the number, 0 for the System file, or -1
; Uses:  D0, A0, and what ResErrProc changes
; Doc:   Inside Macintosh Vol I, The Resource Manager, HomeResFile
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
HomeResFile:
        MOVE.W    MinusOne,8(SP)                    ; the result, until a file is found
        BSR.S     WRITERESOURCE_CONT_2
        CMP.W     SysMap,D6
        BNE.S     HOMERESFILE_EXIT
        MOVEQ     #0,D6
HOMERESFILE_EXIT:
        MOVE.W    D6,hrfResult(A6)
        BRA.S     RESMGR_EXIT_5
;---------------------------------------------------------------------------------------------------
; CurResFile                                                                                $00E096
;
; The reference number of the current resource file. This trap does
; not use the frame, and it does not change ResErr.
;
; In:    none. The result word is at 4(SP)
; Out:   4(SP).W  CurMap
; Uses:  none
; Doc:   Inside Macintosh Vol I, The Resource Manager, CurResFile
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
CurResFile:
        MOVE.W    CurMap,4(SP)
WRITERESOURCE_EXIT:
        RTS
;---------------------------------------------------------------------------------------------------
; GetResAttrs                                                                               $00E09E
;
; The attribute byte from the map, written into the low byte of the
; result. The high byte is left as it was. A missing resource leaves
; both bytes alone and sets resNotFound.
;
; In:    8(A6).L  the handle
; Out:   graResult+1(A6).B  the attributes
; Uses:  D0, A0, and what ResErrProc changes
; Doc:   Inside Macintosh Vol I, The Resource Manager, GetResAttrs
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
GetResAttrs:
        BSR.W     RESMGR_PROLOG
        MOVEA.L   (A0),A1
        BSR.S     SETRESATTRS_CONT
        BMI.S     RESMGR_EXIT_5
        MOVE.B    rAttr(A2),graResult+1(A6)
RESMGR_EXIT_5:
        MOVEQ     #4,D0
        BRA.S     RESMGR_EXIT_TRAMP
;---------------------------------------------------------------------------------------------------
; SetResAttrs                                                                               $00E0B2
;
; Stores the low byte of the attribute word into the entry. The whole
; byte is written, including resChanged and resProtected. The map is
; not marked changed by this trap.
;
; In:    sraAttrs(A6).W  the attributes, in the low byte
;        sraHandle(A6).L  the handle
; Out:   the attribute byte in the entry. ResErr
; Uses:  D0, A0, and what ResErrProc changes
; Doc:   Inside Macintosh Vol I, The Resource Manager, SetResAttrs
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
SetResAttrs:
        BSR.W     RESMGR_PROLOG
        MOVEA.L   sraHandle(A6),A1
        BSR.S     SETRESATTRS_CONT
        BMI.S     SETRESATTRS_SKIP
        MOVE.B    sraAttrs+1(A6),rAttr(A2)
SETRESATTRS_SKIP:
        BRA.W     CMP_WRITE_MAP_OK_2                ; the attribute word and the handle
;---------------------------------------------------------------------------------------------------
; SETRESATTRS_CONT                                                                          $00E0C8
;
; Finds a handle, including one that is only a reference in the
; current file. RETURNS_24_CONT_4 succeeds when the handle is a
; System resource that the current file already names. Otherwise the
; ordinary handle search is used. A miss sets resNotFound.
;
; In:    A1.L  the handle
; Out:   A2.L  the entry. N when it is not a resource
; Uses:  D0, D2-D6, A0, A2-A4
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
SETRESATTRS_CONT:
        BSR.W     RETURNS_24_CONT_4
        BEQ.S     SETRESATTRS_CONT_EXIT
        BSR.W     RESMGR_CONT_12
        BEQ.S     SETRESATTRS_CONT_EXIT
        MOVE.W    #$FF40,ResErr                     ; resNotFound
SETRESATTRS_CONT_EXIT:
        RTS
;---------------------------------------------------------------------------------------------------
; GetResInfo                                                                                $00E0DC
;
; Returns the ID, the type and the name. The three addresses are the
; ID, then the type, then the name, so the code walks them backwards
; from rgiIDAddr. A handle that is not a resource uses the bytes at
; MinusOne: the ID is -1, the type is 0, and there is no name.
;
; In:    8(A6).L  address for the name. $C(A6).L  address for the type
;        rgiIDAddr(A6).L  address for the ID. rgiHandle(A6).L  the handle
; Out:   those three variables. ResErr
; Uses:  D0, A0, and what ResErrProc changes
; Doc:   Inside Macintosh Vol I, The Resource Manager, GetResInfo
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
GetResInfo:
        BSR.W     RESMGR_PROLOG
        MOVEA.L   rgiHandle(A6),A1
        BSR.S     SETRESATTRS_CONT
        BEQ.S     GETRESINFO_EXIT
        LEA       MinusOne,A2
        MOVEQ     #0,D3
GETRESINFO_EXIT:
        LEA       rgiIDAddr(A6),A0
        MOVEA.L   (A0),A1
        MOVE.W    (A2),(A1)                         ; the ID
        MOVEA.L   -(A0),A1
        MOVE.L    D3,(A1)                           ; the type
        MOVEA.L   -(A0),A1
        CLR.B     (A1)                              ; an empty name, until one is copied
        BSR.W     RESMGR_CONT_16
        BMI.S     GETRESINFO_DONE
        BSR.S     GETRESINFO_CONT
GETRESINFO_DONE:
        MOVEQ     #16,D0                            ; the handle and the three pointers
RESMGR_EXIT_TRAMP:
        BRA.W     RESMGR_EPILOG
;---------------------------------------------------------------------------------------------------
; GETRESINFO_CONT                                                                           $00E10C
;
; Copies the Pascal string at A0, including its length byte, to the
; address already in A1.
;
; In:    A0.L  the name in the map. A1.L  the caller's string
; Out:   the string at A1
; Uses:  D0, A0, A1
;---------------------------------------------------------------------------------------------------
GETRESINFO_CONT:
        MOVEQ     #0,D0
        MOVE.B    (A0),D0
        ADDQ.L    #1,D0
        _BlockMove
        RTS
;---------------------------------------------------------------------------------------------------
; SetResInfo                                                                                $00E116
;
; Gives a resource a new ID and, when the name pointer is not 0, a
; new name. The old name is removed first. A protected resource is
; refused. A zero name pointer leaves the old name and the new ID.
; The call checks that the map and the fork can grow, then puts the
; sizes back, before it edits the map.
;
; In:    rsiName(A6).L  the new name, or 0. rsiID(A6).W  the new ID
;        rsiHandle(A6).L  the handle
; Out:   the entry. ResErr
; Uses:  D0, A0, and what ResErrProc changes
; Doc:   Inside Macintosh Vol I, The Resource Manager, SetResInfo
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
SetResInfo:
        BSR.W     RESMGR_PROLOG
        MOVEA.L   rsiHandle(A6),A1
        BSR.S     SETRESATTRS_CONT
        BMI.S     SETRESINFO_ERR
        BTST.B    #3,rAttr(A2)                      ; resProtected
        BNE.S     SETRESINFO_ERR
        SUBA.L    A1,A1                             ; no resource data to make room for
        BSR.W     CHECKLOAD_OK_4_CONT
        BMI.S     SETRESINFO_ERR
        MOVE.W    rsiID(A6),(A2)
        MOVE.L    rsiName(A6),D0
        BEQ.S     SETRESINFO_ERR                    ; a zero pointer keeps the old name
        MOVEA.L   D0,A0
        BSR.W     RMVERESOURCE_CONT_4_CONT          ; remove the old name
        BSR.W     RMVERESOURCE_EMPTY                ; install the new one
SETRESINFO_ERR:
        MOVEQ     #10,D0                            ; name, ID, handle
        BRA.S     RESMGR_EXIT_TRAMP
;---------------------------------------------------------------------------------------------------
; AddResource                                                                               $00E14A
;
; Adds a handle to the current file. addResFailed is stored first
; and stays if the handle is NIL, if it is already a resource, or if
; the file cannot grow. The new entry is marked resChanged, with the
; data placed at the end of the file. Bit 5 of the master pointer is
; set, so the block is a resource. The name is installed after the
; entry exists.
;
; In:    adrName(A6).L  the name. adrID(A6).W  the ID
;        adrType(A6).L  the type. adrData(A6).L  the handle
; Out:   the new entry. ResErr  0 after SetEOF, or addResFailed
; Uses:  D0, A0, and what ResErrProc changes
; Doc:   Inside Macintosh Vol I, The Resource Manager, AddResource
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
AddResource:
        BSR.W     RESMGR_PROLOG
        MOVE.W    #$FF3E,ResErr                     ; addResFailed
        MOVEA.L   adrData(A6),A1
        MOVE.L    A1,D0
        BEQ.S     ADDRESOURCE_ERR
        BSR.W     RESMGR_CONT_12
        BEQ.S     ADDRESOURCE_ERR                   ; this handle is already a resource
        BSR.W     RETURNS_21
        BSR.W     CHECKLOAD_OK_4_CONT
        BMI.S     ADDRESOURCE_ERR
        MOVE.L    adrType(A6),D3
        BSR.S     ADDRESOURCE_CONT
        MOVE.W    adrID(A6),(A2)+
        MOVE.W    MinusOne,(A2)+                    ; no name yet
        MOVE.L    #$2000000,(A2)+                   ; resChanged, position 0 until it is placed
        MOVEA.L   adrData(A6),A0
        BSET.B    #5,(A0)                           ; the resource flag
        MOVE.L    A0,(A2)
        SUBQ.L    #8,A2                             ; back to the ID
        MOVEA.L   adrName(A6),A0
        BSR.W     RMVERESOURCE_EMPTY
        BSR.W     CHECKLOAD_CONT_9_CONT_9           ; the data goes at the end of the file
ADDRESOURCE_ERR:
        MOVEQ     #14,D0                            ; name, ID, type, handle
        BRA.W     RESMGR_EXIT_TRAMP
;---------------------------------------------------------------------------------------------------
; ADDRESOURCE_CONT                                                                          $00E19E
;
; Makes an entry for the type in D3. mapChanged is set. A type that
; is new gets a 20-byte hole in front of the names: 8 for the type
; and 12 for the resource. The type count grows, and every type
; offset grows by 8 because the type entry was inserted at the front
; of the list. A type that already exists gets a 12-byte hole in
; front of its resource list, and its count grows.
;
; In:    D3.L  the type. A4.L  the current map. A3.L  the map
; Out:   A2.L  the new resource entry, still to be filled in
;        D5.W  is consumed by the offset fixup
; Uses:  D0, D5, A0-A3
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
ADDRESOURCE_CONT:
        BSET.B    #5,mAttr(A3)                      ; mapChanged
        BSR.W     RETURNS_26
        BEQ.S     ADDRESOURCE_CONT_2
        MOVEQ     #20,D0
        BSR.W     RMVERESOURCE_CONT                 ; open 20 bytes in front of the names
        BSR.W     RETURNS_23
        BMI.S     ADDRESOURCE_EMPTY
        BSR.W     RETURNS_27
ADDRESOURCE_EMPTY:
        MOVEA.L   A2,A3
        MOVEA.L   (A4),A2
        ADDA.W    mNames(A2),A2
        SUBA.W    #$0014,A2                         ; the hole, 20 bytes before the names
        MOVEQ     #8,D0
        MOVEA.L   A3,A0
        MOVEA.L   A2,A1
        BSR.W     RMVERESOURCE_CONT_4               ; slide 8 bytes, so the type entry has a gap
        MOVEA.L   (A4),A0
        ADDA.W    mTypes(A0),A0
        ADDQ.W    #1,(A0)                           ; one more type
        MOVE.L    D3,(A3)+
        CLR.W     (A3)+                             ; one resource: the count, less 1, is 0
        SUBA.L    A0,A1
        MOVE.W    A1,(A3)                           ; offset of the new resource list
        ADDQ.L    #8,A2
        MOVE.W    (A0)+,D5
        BRA.S     ADDRESOURCE_LOOP                  ; every type offset moves by 8
ADDRESOURCE_CONT_2:
        MOVEQ     #12,D0
        BSR.W     RMVERESOURCE_CONT
        MOVEA.L   (A4),A1
        ADDA.W    mNames(A1),A1
        SUBA.W    D0,A1
        BSR.W     RETURNS_26
        MOVE.L    A2,-(SP)                          ; the type entry
        ADDQ.W    #1,tCount(A2)
        MOVEA.W   tOffset(A2),A2
        ADDA.L    A3,A2                             ; the first resource of this type
        MOVEA.L   A2,A0
        MOVEQ     #12,D0
        BSR.W     RMVERESOURCE_CONT_4               ; a gap for the new entry, in front of the others
        MOVEA.L   (SP)+,A0
        BRA.S     ADDRESOURCE_CONT_3                ; the later types, not this one
ADDRESOURCE_LOOP:
        ADD.W     D0,tOffset(A0)
ADDRESOURCE_CONT_3:
        ADDQ.W    #8,A0
        DBF       D5,ADDRESOURCE_LOOP
        RTS
;---------------------------------------------------------------------------------------------------
; AddReference                                                                              $00E21C
;
; Adds, in the current file, a reference to a resource of the System
; file. The arguments are the handle, the ID the current file will
; use, and the name. The type is taken from the System resource.
; addRefFailed is stored first. The current file must not be the
; System file, the handle must be a System resource, and the current
; file must not already refer to it. The entry has bit 7 set, no
; data position, the System ID at offset 8, and the System name at
; offset 10. Only the map needs room: A1 is NIL for the space check.
;
; In:    8(A6).L  the name. $C(A6).W  the new ID. $E(A6).L  the handle
; Out:   the reference entry. ResErr
; Uses:  D0, A0, and what ResErrProc changes
; Doc:   Inside Macintosh Vol I, The Resource Manager, AddReference
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
AddReference:
        BSR.W     RESMGR_PROLOG
        MOVE.W    #$FF3D,ResErr                     ; addRefFailed
        MOVE.W    CurMap,D0
        CMP.W     SysMap,D0
        BEQ.S     ADDREFERENCE_ERR
        MOVEA.L   $E(A6),A1
        BSR.W     RETURNS_24_CONT_4
        BEQ.S     ADDREFERENCE_ERR                  ; the reference is already there
        BSR.W     RESMGR_CONT_12
        BMI.S     ADDREFERENCE_ERR
        CMP.W     SysMap,D6
        BNE.S     ADDREFERENCE_ERR
        BSR.W     RESMGR_CONT_16
        MOVE.L    A0,-(SP)                          ; the System resource's name
        MOVE.W    (A2),-(SP)                        ; and its ID
        BSR.W     RETURNS_21
        SUBA.L    A1,A1
        BSR.W     CHECKLOAD_OK_4_CONT
        BEQ.S     ADDRESOURCE_EMPTY_CONT_3
        ADDQ.W    #6,SP
        BRA.W     ADDREFERENCE_ERR
ADDRESOURCE_EMPTY_CONT_3:
        BSR.W     ADDRESOURCE_CONT
        MOVEA.L   8(A6),A0
        BSR.W     RMVERESOURCE_EMPTY                ; the name in the current file
        MOVE.W    $C(A6),(A2)
        CLR.L     rLocn(A2)
        BSET.B    #7,rAttr(A2)                      ; this entry is a reference
        ADDQ.W    #8,A2
        MOVE.W    (SP)+,(A2)                        ; the System ID
        MOVEA.L   (SP)+,A0
        BSR.W     RMVERESOURCE_EMPTY                ; the System name, at offset 10
ADDREFERENCE_ERR:
        BRA.W     SETRESINFO_ERR                    ; name, ID and handle: 10 bytes
;---------------------------------------------------------------------------------------------------
; RmveResource                                                                              $00E288
;
; Removes a resource from the current file. rmvResFailed is stored
; first. A protected resource, or one that is not in the current
; file, is left in the map. The name is deleted, the 12-byte entry
; is closed up, and a type with no resources left loses its type
; entry too. mapCompact and mapChanged are both set, so the data
; hole is removed on the next update. The handle is not disposed.
; ResErr is cleared when the removal finishes.
;
; In:    8(A6).L  the handle
; Out:   the map without the entry. ResErr  0, or rmvResFailed
; Uses:  D0, A0, and what ResErrProc changes
; Doc:   Inside Macintosh Vol I, The Resource Manager, RmveResource
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
RmveResource:
        BSR.W     RESMGR_PROLOG
        MOVE.W    #$FF3C,ResErr                     ; rmvResFailed
        MOVEA.L   (A0),A1
        BSR.W     RESMGR_CONT_12
        BMI.S     RMVERESOURCE_EXIT
        BTST.B    #3,rAttr(A2)                      ; resProtected
        BNE.S     RMVERESOURCE_EXIT
        CMP.W     CurMap,D6
        BNE.S     RMVERESOURCE_EXIT
        BCLR.B    #5,(A1)                           ; the handle is no longer a resource
        MOVEQ     #96,D0                            ; mapCompact and mapChanged
RMVERESOURCE_MARK:
        MOVEA.L   (A4),A0
        OR.B      D0,mAttr(A0)
        BSR.W     RMVERESOURCE_CONT_4_CONT          ; the name
        MOVEQ     #-12,D7
        MOVEA.L   A2,A0
        SUBA.W    D7,A0                             ; the byte after this entry
        BSR.W     RETURNS_26                        ; the type entry
        MOVEA.L   (A4),A1
        ADDA.W    mNames(A1),A1
        MOVE.L    D7,D0
        BSR.W     RMVERESOURCE_CONT_4               ; close the 12-byte hole
        MOVEA.L   A2,A0
        ADDQ.W    #8,A0                             ; the types after this one
        SUBQ.W    #1,D5
        BMI.S     RMVERESOURCE_TYPE_DEC
        BSR.W     ADDRESOURCE_LOOP                  ; their offsets shrink by 12
RMVERESOURCE_TYPE_DEC:
        SUBQ.W    #1,tCount(A2)
        BPL.S     RMVERESOURCE_KEEP_TYPE
        ADDQ.W    #8,A2
        MOVEA.L   A2,A0
        ADDA.W    D0,A1
        MOVEQ     #-8,D0
        ADD.L     D0,D7                             ; -20: the type entry as well
        BSR.W     RMVERESOURCE_CONT_4
        MOVEA.L   (A4),A0
        ADDA.W    mTypes(A0),A0
        SUBQ.W    #1,(A0)
        MOVE.W    (A0)+,D5
        BMI.S     RMVERESOURCE_KEEP_TYPE
        BSR.W     ADDRESOURCE_LOOP
RMVERESOURCE_KEEP_TYPE:
        MOVE.L    D7,D0
        BSR.W     RMVERESOURCE_CONT                 ; the map length and the fork
        CLR.W     ResErr
RMVERESOURCE_EXIT:
        BRA.W     RESMGR_EXIT_5
;---------------------------------------------------------------------------------------------------
; RmveReference                                                                             $00E30C
;
; Removes a reference from the current file. The System name, at
; offset 10, is deleted first, then the entry is removed like a
; resource. Only mapChanged is set: a reference has no data to compact.
; A protected entry is left alone.
;
; In:    8(A6).L  the handle of the reference, as the current file knows it
; Out:   the map without the entry. ResErr  0, or rmvRefFailed
; Uses:  D0, A0, and what ResErrProc changes
; Doc:   Inside Macintosh Vol I, The Resource Manager, RmveReference
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
RmveReference:
        BSR.W     RESMGR_PROLOG
        MOVE.W    #$FF3B,ResErr                     ; rmvRefFailed
        MOVEA.L   (A0),A1
        BSR.W     RETURNS_24_CONT_4
        BMI.S     RMVERESOURCE_EXIT
        BTST.B    #3,rAttr(A2)
        BNE.S     RMVERESOURCE_EXIT
        ADDQ.W    #8,A2                             ; the System name sits at offset 10
        BSR.W     RMVERESOURCE_CONT_4_CONT
        SUBQ.W    #8,A2
        MOVEQ     #32,D0                            ; mapChanged only
        BRA.W     RMVERESOURCE_MARK
;---------------------------------------------------------------------------------------------------
; ResError                                                                                  $00E334
;
; The last Resource Manager error, or 0. The word is copied to the
; result. ResErr itself is not cleared.
;
; In:    none. The result word is at 4(SP)
; Out:   4(SP).W  ResErr
; Uses:  none
; Doc:   Inside Macintosh Vol I, The Resource Manager, ResError
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
ResError:
        MOVE.W    ResErr,4(SP)
        RTS
;---------------------------------------------------------------------------------------------------
; RMVERESOURCE_EMPTY                                                                        $00E33C
;
; Installs the Pascal string at A0 as the name of the entry in A2.
; An empty string stores -1. Any other string is appended to the
; names: the map grows by the length plus one, and the name's offset
; from mNames is the old map length minus mNames. That offset is
; written into rNameOff.
;
; In:    A0.L  the string. A2.L  the entry. A4.L  the map
; Out:   rNameOff(A2).W  the offset, or -1
; Uses:  D0-D2, A0, A1. A2 and A3 are restored
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
RMVERESOURCE_EMPTY:
        MOVEM.L   D0-D2/A0-A1,-(SP)
        MOVEQ     #-1,D2
        TST.B     (A0)
        BEQ.S     RMVERESOURCE_OK
        MOVEA.L   (A4),A1
        MOVE.L    mapSize(A1),D1
        MOVE.L    D1,D2
        MOVEQ     #0,D0
        MOVE.B    (A0),D0
        ADDQ.L    #1,D0
        BSR.W     RMVERESOURCE_CONT_OK              ; grow the map by the string
        MOVEA.L   (A4),A1
        MOVE.W    mNames(A1),D0
        SUB.W     D0,D2                             ; offset of the new name within the names
        ADDA.L    D1,A1                             ; the old end of the map
        BSR.W     GETRESINFO_CONT
RMVERESOURCE_OK:
        MOVE.W    D2,rNameOff(A2)
        MOVEM.L   (SP)+,D0-D2/A0-A1
        RTS
;---------------------------------------------------------------------------------------------------
; RMVERESOURCE_CONT                                                                         $00E370
;
; Opens or closes D0 bytes in front of the name list. A positive D0
; grows the handle first. The names, and everything after the
; insertion point, are moved by BlockMove. mNames moves by D0. A
; negative D0 shrinks the handle after the move. The fork is then
; set to the new end of the map.
;
; In:    D0.L  the number of bytes, negative to delete
;        A4.L  the map. A2.L, A3.L  pointers into it
; Out:   the map and the fork. A2 and A3 still point at the same bytes
; Uses:  D0, D1, A0, A1 during the call
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
RMVERESOURCE_CONT:
        MOVEM.L   D0-D1/A0-A1,-(SP)
        MOVEA.L   (A4),A0
        MOVE.L    mapSize(A0),D1
        TST.L     D0
        BMI.S     RMVERESOURCE_CONT_CONT
        BSR.S     RMVERESOURCE_CONT_OK
        MOVEA.L   (A4),A0
RMVERESOURCE_CONT_CONT:
        MOVEA.L   A0,A1
        ADDA.W    mNames(A0),A0                     ; the tail starts at the names
        ADD.W     D0,mNames(A1)
        ADDA.L    D1,A1                             ; the old end of the map
        BSR.S     RMVERESOURCE_CONT_4
        TST.L     D0
        BPL.S     RMVERESOURCE_CONT_CONT_2
        BSR.S     RMVERESOURCE_CONT_OK              ; a deletion shrinks the handle now
RMVERESOURCE_CONT_CONT_2:
        MOVEM.L   (SP)+,D0-D1/A0-A1
        RTS
;---------------------------------------------------------------------------------------------------
; RMVERESOURCE_CONT_OK                                                                      $00E39C
;
; Grows the map handle by D0 and adds D0 to the map length. A2 and
; A3 are offsets while SetHandleSize and SetEOF run. D0 may be negative.
;
; In:    D0.L  the change in length. A4.L  the map. A2.L, A3.L  pointers
; Out:   mapSize includes D0. The fork ends at the new end of the map
; Uses:  A0. A2 and A3 are restored
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
RMVERESOURCE_CONT_OK:
        SUBA.L    (A4),A3
        SUBA.L    (A4),A2
        MOVEM.L   D0/A0,-(SP)
        MOVEA.L   (A4),A0
        ADD.L     mapSize(A0),D0
        MOVE.L    D0,mapSize(A0)
        MOVEA.L   A4,A0
        _SetHandleSize
        BSR.W     CHECKLOAD_OK_3
        MOVEM.L   (SP)+,D0/A0
        ADDA.L    (A4),A3
        ADDA.L    (A4),A2
        RTS
;---------------------------------------------------------------------------------------------------
; RMVERESOURCE_CONT_4                                                                       $00E3C0
;
; Moves a block up or down by the signed distance in D0. On entry A0
; is the source and A1 is the end address used to find the length:
; the length is that end minus A0. The destination is A0 plus D0, so
; a positive D0 opens a hole at A0 and a negative D0 closes one.
; Lo3Bytes clears the flag byte, because a handle may be the address.
;
; In:    A0.L  the source. A1.L  the old end. D0.L  the signed distance
; Out:   the bytes are moved. D0, A0 and A1 are restored
; Uses:  none past the call
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
RMVERESOURCE_CONT_4:
        MOVEM.L   D0/A0-A1,-(SP)
        EXG       D0,A1
        SUB.L     A0,D0
        AND.L     Lo3Bytes,D0
        ADDA.L    A0,A1
        _BlockMove
        MOVEM.L   (SP)+,D0/A0-A1
        RTS
;---------------------------------------------------------------------------------------------------
; RMVERESOURCE_CONT_4_CONT                                                                  $00E3D6
;
; Removes the name of the entry in A2. A name offset of -1 does
; nothing except store -1 again. The string is closed up, and every
; later name offset in this file is reduced by the length of the
; string. A reference has a second name 8 bytes after the first, and
; bit 7 of the attribute byte selects it: the same test is repeated
; with A1 advanced. The entry's own rNameOff becomes -1.
;
; In:    A2.L  the entry. A4.L  the map
; Out:   the name is gone from the map. rNameOff is -1
; Uses:  D0-D2, A0, A1. The other work registers are saved
; Apple: Toolbox/ResourceMgr/ResourceMgr.a
;---------------------------------------------------------------------------------------------------
RMVERESOURCE_CONT_4_CONT:
        MOVEM.L   D0-D2/A0-A1,-(SP)
        MOVE.W    rNameOff(A2),D2
        BMI.S     RMVERESOURCE_CONT_4_CONT_4
        MOVEA.L   (A4),A0
        MOVEA.L   A0,A1
        ADDA.W    mNames(A0),A0
        ADDA.W    D2,A0                             ; the string
        ADDA.L    mapSize(A1),A1                    ; the end of the map
        MOVEQ     #0,D0
        MOVE.B    (A0),D0
        ADDQ.L    #1,D0
        ADDA.L    D0,A0                             ; the byte after the string
        NEG.L     D0
        MOVE.L    D0,D1                             ; the later offsets shrink by this
        BSR.S     RMVERESOURCE_CONT_4
        BSR.S     RMVERESOURCE_CONT_OK
        MOVEM.L   D3-D7/A2-A4,-(SP)
        BSR.W     RETURNS_24
RMVERESOURCE_CONT_4_CONT_2:
        LEA       rNameOff(A2),A1
        MOVE.B    rAttr(A2),D0
RMVERESOURCE_CONT_4_NO:
        TST.W     (A1)
        BMI.S     RMVERESOURCE_CONT_4_CONT_3        ; this one has no name
        CMP.W     (A1),D2
        BGE.S     RMVERESOURCE_CONT_4_CONT_3        ; a name in front of the one removed
        ADD.W     D1,(A1)
RMVERESOURCE_CONT_4_CONT_3:
        ADDQ.W    #8,A1                             ; a reference's second name
        BCLR.B    #7,D0
        BNE.S     RMVERESOURCE_CONT_4_NO
        BSR.W     RETURNS_28
        BPL.S     RMVERESOURCE_CONT_4_CONT_2
        MOVEM.L   (SP)+,D3-D7/A2-A4
RMVERESOURCE_CONT_4_CONT_4:
        MOVEM.L   (SP)+,D0-D2/A0-A1
        MOVE.W    MinusOne,rNameOff(A2)
        RTS
