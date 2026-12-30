; InitFS.s
; Starts the file system
;
; The start of GNEFilter.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitFS
;
; Starts the file system. It makes the tables for open files and for working directories, a stack,
; the default search path and 3 disk caches. The first error stops it, and it does not release the
; memory.
;
; In:    D0.W  the number of open files, from the boot blocks. A machine with more than 128 KB gets
;        4 times this number
; Out:   D0.W  0 = good, -1 = not sufficient memory
; Uses:  D0-D2, A0-A2
; Apple: OS/HFS/TFS.a:1304-1432
;---------------------------------------------------------------------------------------------------
InitFS:
        TST.W     FSFCBLen
        BPL.W     InitFS.FSInitOK               ; not negative: the file system is there
        MOVE.W    #$5E,FSFCBLen                 ; the length of one entry for an open file, 94 bytes
        LEA       FileVars,A0
        MOVEQ     #$50,D1
InitFS.clear:
        CLR.W     (A0)+                         ; 81 words
        DBF       D1,InitFS.clear
        MOVE.W    #2,DrMstrBlk
        CMPI.W    #2,MemTop                     ; the high word of MemTop: 2 = 128 KB
        BLE.S     InitFS.haveCount
        LSL.W     #2,D0
InitFS.haveCount:
        MOVE.W    D0,D2
        ; The table of open files (FCBs). Its first word is its length.
        MULU.W    #94,D0
        ADDQ.W    #2,D0
        MOVE.W    D0,D1
        _NewPtrSysClear
        BNE.W     InitFS.FSInitErr
        MOVE.W    D1,(A0)
        MOVE.L    A0,FCBSPtr
        ; The table of working directories, with the same number of entries.
        MULU.W    #WDCBLen,D2
        MOVE.L    D2,D0
        ADDQ.W    #2,D0
        MOVE.W    D0,D1
        _NewPtrSysClear
        BNE.W     InitFS.FSInitErr
        MOVE.W    D1,(A0)
        MOVE.L    A0,WDCBsPtr
        ; Switcher must change this table with each application. The list for Switcher has 16-bit
        ; addresses. An entry with a 32-bit address has the address inverted: it is negative, and
        ; this shows the difference.
        MOVEA.L   SwitcherTPtr,A2
        MOVE.W    WDCBSWOS(PC),D0
        MOVE.L    A0,0(A2,D0.W)
        NOT.L     0(A2,D0.W)
        MOVE.W    D1,swLength(A2,D0.W)          ; the length
        ; The stack of the file system: $500 bytes, and $10 bytes above it. HFSStkTop points to the
        ; end of the $500 bytes.
        MOVE.L    #$510,D0
        _NewPtrSysClear
        BNE.S     InitFS.FSInitErr
        ADDA.W    #$500,A0
        MOVE.L    A0,HFSStkTop
        ; The search path (PMSP): a header of 6 bytes, then the length, then the entries.
        MOVEQ     #PMSPSize,D0
        _NewPtrSysClear
        BNE.S     InitFS.FSInitErr
        MOVE.W    PMSPSWOS(PC),D0
        MOVE.L    A0,0(A2,D0.W)
        NOT.L     0(A2,D0.W)
        ADDQ.L    #SPHdrSize,A0
        MOVEQ     #50,D0
        MOVE.W    D0,(A0)
        MOVE.L    A0,PMSPPtr
        ; The 3 caches. Each InitCache gets the number of blocks in D0 and the size of a block in
        ; D1.
        MOVE.W    #512,D1
        MOVEQ     #1,D0                         ; the volume bitmaps: 1 block
        JSR       InitCache.L
        BNE.S     InitFS.FSInitErr
        MOVE.L    A1,SysBMCPtr
        MOVEQ     #1,D0                         ; the volume data: 2 blocks, or 1 in a 128 KB machine
        CMPI.W    #2,MemTop
        BLE.S     InitFS.volumeCache
        MOVEQ     #2,D0
InitFS.volumeCache:
        JSR       InitCache.L
        BNE.S     InitFS.FSInitErr
        MOVE.L    A1,SysVolCPtr
        MOVEQ     #4,D0                         ; the catalogs: 16 blocks, or 4 in a 128 KB machine
        CMPI.W    #2,MemTop
        BLE.S     InitFS.catalogCache
        MOVEQ     #$10,D0
InitFS.catalogCache:
        JSR       InitCache.L
        BNE.S     InitFS.FSInitErr
        MOVE.L    A1,SysCtlCPtr
        LEA       DSHook(PC),A0
        MOVE.L    A0,DskSwtchHook               ; tells the user to put a disk into the drive
InitFS.FSInitOK:
        MOVEQ     #0,D0
        RTS
InitFS.FSInitErr:
        MOVEQ     #-1,D0
        RTS
