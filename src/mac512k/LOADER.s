; LOADER.s
; Segment Loader
; $004B44-$004DA8
;
; Loads code segments, starts an application, and returns to the Finder. The traps are _LoadSeg,
; _UnLoadSeg, _Launch, _Chain, _ExitToShell, and _GetAppParms. _RDrvrInstall is here because Launch
; calls it. Launch opens the resource file with _OpenResFile on the name in CurApName and loads
; CODE 0 with _GetResource. LoadSeg loads the other 'CODE' resources the same way.
;
; A CODE resource other than CODE 0 starts with two words: the offset of its first jump-table entry
; from the base of the jump table, and the number of entries. The code begins at byte 4. CODE 0 is
; the launch record SegStack reads: the size above A5, the size below A5, the length of the jump
; table, the offset of the jump table from A5, then the jump table.
;
; JUMP TABLE. CurJTOffset is the distance from A5 to the jump table. CurrentA5 is the A5 SegStack
; stored. Each entry is 8 bytes. The program calls the instruction at byte 2.
;
;     byte    segment not loaded                 segment loaded
;     0       offset of the routine in the       segment number
;             segment, not counting the 4-byte
;             header
;     2       MOVE.W #segment,-(SP)  ($3F3C)     JMP.L ($4EF9)
;     4       segment number                     address of the routine
;     6       _LoadSeg ($A9F0)                   (low half of that address)
;
; LoadSeg rewrites every entry of one segment, then returns to byte 2 of the entry that was called.
; UnloadSeg rebuilds the unloaded form and clears the lock bit of the CODE handle.
;
; LAUNCH PARAMETER BLOCK. A0 points at two fields. The long at 0 is the address of a Pascal name,
; which is copied into CurApName (32 bytes). The word at 4 is stored in CurPageOption and chooses
; how far below MemTop the stack may start. ExitToShell builds this block at LoaderPBlock: the name
; is FinderName, and the word at 4 is 0.
;
; ABOVE A5. SegStack clears the long at A5+8 and the long at A5+12, copies AppParmHandle to A5+16,
; and clears the word at A5+20. GetAppParms returns the long at A5+16.
;
; Doc:   Inside Macintosh Vol II, the Segment Loader
; Apple: SegmentLoader.a. The 1994 source differs: it can move a segment high before locking it,
;        and its Launch is not this routine
;

;---------------------------------------------------------------------------------------------------
; LoadSeg                                                                                   $004B44
;
; _LoadSeg. A jump-table entry that is not loaded is MOVE.W #segment,-(SP) and _LoadSeg. This
; routine loads that 'CODE' resource, locks it, and writes a JMP over every entry of the segment.
;
; The return address is the address after the entry. Six bytes before that is byte 2 of the entry,
; which is the JMP once the loop has run. That address is written two bytes higher on the stack,
; over the segment number. ADDQ drops those two bytes and RTS goes to the JMP.
;
; The word at offset 4 of the first entry is compared with $4EF9 before the loop. The loop stores
; the JMP opcode at offset 2, not at offset 4. If the word at offset 4 is $4EF9, the entries are
; left unchanged and the return still goes to byte 2 of the entry that called.
;
; In:    4(SP).W  segment number, the 'CODE' resource ID
;        0(SP).L  return address, the address after the jump-table entry
;        A5       the application's A5. CurJTOffset is the distance from A5 to the jump table
; Out:   does not return to the instruction after the entry. RTS goes to byte 2 of that entry
; Uses:  D0-D2 and A0-A1 are saved and restored. _GetResource may call ResErrProc
; Doc:   Inside Macintosh Vol II, the Segment Loader
; Apple: SegmentLoader.a. The later source tests the opcode at offset 2 and can call _MoveHHi
;---------------------------------------------------------------------------------------------------
LoadSeg:
        MOVEM.L   D0-D2/A0-A1,-(SP)             ; the called routine must see the registers it expects
        MOVE.W    $18(SP),D0                    ; segment number: 20 bytes of registers, then the argument
        BSR.S     LOADSEG_CONT
        BEQ.S     LOADSEG_ERR                    ; no such 'CODE' resource
        BSET.B    #7,(A0)                       ; lock bit in the master pointer
        MOVE.L    (A0),-(SP)
        CLR.B     (SP)                          ; the flag byte is not part of the address
        MOVEA.L   (SP)+,A0                      ; A0 = segment. Word 0 is the jump-table offset
        MOVEA.L   A5,A1
        ADDA.W    CurJTOffset,A1                ; base of the jump table
        ADDA.W    (A0),A1                       ; first entry of this segment
        CMPI.W    #$4EF9,jtRoutine(A1)          ; word at offset 4. The JMP opcode is written at offset 2
        BEQ.S     LOADSEG_EMPTY
        MOVE.W    SegJTEntries(A0),D0           ; how many entries
        BEQ.S     LOADSEG_EMPTY
        MOVE.W    $18(SP),D1                    ; segment number, stored into each entry for UnloadSeg
        MOVEQ     #0,D2                         ; the offset is a word
LOADSEG_LOOP:
        MOVE.W    (A1)+,D2                      ; offset of this routine in the segment
        MOVE.W    D1,-2(A1)                     ; segment number replaces that offset
        MOVE.W    #$4EF9,(A1)+                  ; JMP.L
        PEA       SegHdrSize(A0,D2.L)           ; code starts 4 bytes into the resource
        MOVE.L    (SP)+,(A1)+                   ; address of the routine
        SUBQ.W    #1,D0
        BNE.S     LOADSEG_LOOP
LOADSEG_EMPTY:
        MOVEA.L   $14(SP),A1                    ; address after the entry
        SUBQ.L    #6,A1                         ; byte 2 of the entry, the JMP
        MOVE.L    A1,$16(SP)                    ; slide it up by 2, over the segment number
        MOVEM.L   (SP)+,D0-D2/A0-A1
        ADDQ.W    #2,SP                         ; drop the word the slide left behind
        TST.B     LoadTrap                      ; non-zero: break on every segment load
        BEQ.S     LOADSEG_EXIT
        _Debugger
LOADSEG_EXIT:
        RTS
LOADSEG_ERR:
        MOVEQ     #15,D0                        ; dsLoadErr
        _SysError
        _Debugger

;---------------------------------------------------------------------------------------------------
; LOADSEG_CONT                                                                              $004BAA
;
; Loads one 'CODE' resource. ResLoad is not changed here.
;
; In:    D0.W  resource ID, the segment number
; Out:   A0.L, D0.L  the handle, or 0. Z follows D0
; Uses:  D0, A0
; Doc:   Inside Macintosh Vol II, the Segment Loader
;---------------------------------------------------------------------------------------------------
LOADSEG_CONT:
        SUBQ.W    #4,SP
        MOVE.L    #$434F4445,-(SP)              ; 'CODE'
        MOVE.W    D0,-(SP)
        _GetResource
        MOVEA.L   (SP)+,A0
        MOVE.L    A0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; UnloadSeg                                                                                 $004BBC
;
; _UnLoadSeg. The argument is the address of a routine, which is byte 2 of its jump-table entry.
; If that word is a JMP, the segment is loaded: the CODE handle is unlocked and every entry of the
; segment is turned back into MOVE.W #segment,-(SP) / _LoadSeg. The offset stored at byte 0 is the
; routine address minus the segment address minus 4, the header size.
;
; In:    4(SP).L  address of a routine in the segment (byte 2 of the entry)
; Out:   the jump table, if the segment was loaded. The argument is removed
; Uses:  D0-D2, A0, A1
; Doc:   Inside Macintosh Vol II, the Segment Loader
; Apple: SegmentLoader.a, UnloadSeg. The later source saves more registers around the loop
;---------------------------------------------------------------------------------------------------
UnloadSeg:
UnLoadSeg:
        MOVEA.L   4(SP),A0
        CMPI.W    #$4EF9,(A0)                   ; byte 2 of a loaded entry is JMP.L
        BNE.S     UNLOADSEG_EMPTY
        MOVE.W    -2(A0),D0                     ; segment number, the word before the JMP
        BSR.S     LOADSEG_CONT
        BCLR.B    #7,(A0)                       ; unlock the master pointer
        MOVEA.L   (A0),A0
        MOVEA.L   A5,A1
        ADDA.W    CurJTOffset,A1
        ADDA.W    (A0),A1                       ; first entry
        MOVE.W    SegJTEntries(A0),D0
        BEQ.S     UNLOADSEG_EMPTY
UNLOADSEG_LOOP:
        MOVE.W    (A1),D1                       ; segment number
        MOVE.L    jtRoutine(A1),D2              ; address the loaded entry jumps to
        SUB.L     A0,D2
        SUBQ.L    #4,D2                         ; the 4-byte header is not part of the offset
        MOVE.W    D2,(A1)+
        MOVE.W    #$3F3C,(A1)+                  ; MOVE.W #imm,-(SP)
        MOVE.W    D1,(A1)+                      ; segment number
        MOVE.W    #$A9F0,(A1)+                  ; _LoadSeg
        SUBQ.W    #1,D0
        BNE.S     UNLOADSEG_LOOP
UNLOADSEG_EMPTY:
        MOVE.L    (SP)+,(SP)                    ; remove the routine address
        RTS

;---------------------------------------------------------------------------------------------------
; LAUNCH_RESERVE_LIMIT                                                                      $004BFE
;
; CurPageOption was greater than 0. The stack may not start above MemTop-$5F00 (24320 bytes).
; LAUNCH_CLAMP_STACK applies the same test to MemTop-$D900 when CurPageOption is negative.
;
; In:    SP  BufPtr, set by Launch before the page-option test
; Out:   SP  the lower of SP and MemTop-$5F00
; Uses:  D0
;---------------------------------------------------------------------------------------------------
LAUNCH_RESERVE_LIMIT:
        MOVE.L    MemTop,D0
        SUBI.L    #$5F00,D0                     ; 24320 bytes below MemTop
        BRA.W     LAUNCH_CLAMP_STACK

;---------------------------------------------------------------------------------------------------
; Chain                                                                                     $004C0C
;
; _Chain. Same path as Launch, but LaunchFlag is left 0, so the heap is not reinitialized and
; _RDrvrInstall is not called. The stack is still reset to BufPtr.
;
; In:    A0.L  launch parameter block. Long at 0: address of the Pascal name. Word at 4: page option
; Out:   does not return. SegStack calls the new program
; Uses:  the registers Launch uses
; Doc:   Inside Macintosh Vol II, the Segment Loader
;---------------------------------------------------------------------------------------------------
Chain:
        CLR.W     LaunchFlag                    ; not a full launch
        BRA.S     LAUNCH_COPY_APNAME

;---------------------------------------------------------------------------------------------------
; Launch                                                                                    $004C12
;
; _Launch. Starts the named application and does not return.
;
; The name is copied to CurApName. A positive CurApRefNum is closed. SP becomes BufPtr and
; StkLowPt is cleared. A full launch (LaunchFlag non-zero) then saves the desk scrap on the stack
; if ScrapHandle is greater than 0, calls _InitApplZone, copies the scrap into a new handle, and
; calls _RDrvrInstall. Chain skips that group.
;
; The hooks cleared for both paths are DragHook, DeskHook, the three longs at CloseOrnHook
; (CloseOrnHook, RestProc, and the long at $0A90), TaskLock, and ResErrProc. _OpenResFile opens
; CurApName. CODE 0 is loaded and SegStack builds the A5 world from it. A refNum of 0 or less, or
; a missing CODE 0, is system error 26 (dsBadLaunch).
;
; CurPageOption, the word at 4 of the parameter block: 0 leaves SP at BufPtr. Greater than 0 clamps
; SP to MemTop-$5F00. Less than 0 clamps SP to MemTop-$D900 (55552). The clamp never raises SP.
;
; In:    A0.L  launch parameter block, as for Chain
; Out:   does not return
; Uses:  D0, D1, A0, A1, and the stack and heap, as the steps above change them
; Doc:   Inside Macintosh Vol II, the Segment Loader
; Apple: SegmentLoader.a. The 1994 Launch is a different routine
;---------------------------------------------------------------------------------------------------
Launch:
        ST.B      LaunchFlag                    ; full launch: heap and drivers are redone
LAUNCH_COPY_APNAME:
        MOVE.W    4(A0),CurPageOption           ; 0, positive, or negative: see the clamp below
        MOVEA.L   (A0)+,A0                      ; address of the Pascal name
        LEA       CurApName,A1
        MOVEQ     #32,D0                        ; length byte and 31 characters
        _BlockMove
        MOVE.W    CurApRefNum,D0
        BLE.S     Launch_RestoreScrap           ; 0 or negative: no application file was open
        MOVE.W    D0,-(SP)
        _CloseResFile
        CLR.W     CurApRefNum
Launch_RestoreScrap:
        MOVEA.L   BufPtr,SP
        CLR.L     StkLowPt
        TST.W     LaunchFlag
        BEQ.S     LAUNCH_CLEAR_HOOKS            ; Chain: keep the heap
        MOVE.L    ScrapHandle,D0
        BLE.S     LAUNCH_INIT_APPLZONE          ; no scrap handle
        MOVEA.L   D0,A0
        _GetHandleSize
        SUBA.L    D0,SP                         ; hold the scrap above the heap that is about to go
        MOVEA.L   SP,A1
        MOVEA.L   (A0),A0
        MOVE.L    D0,-(SP)                      ; size, popped after the new heap exists
        _BlockMove
LAUNCH_INIT_APPLZONE:
        _InitApplZone
        CLR.W     CurApRefNum
        TST.L     ScrapHandle
        BLE.S     LAUNCH_REINSTALL_DRVRS
        MOVE.L    (SP)+,D1                      ; the size pushed with the scrap
        MOVE.L    D1,D0
        _NewHandle
        MOVE.L    A0,ScrapHandle
        MOVE.L    D1,D0
        MOVEA.L   (A0),A1
        MOVEA.L   SP,A0
        _BlockMove
        ADDA.L    D1,SP
LAUNCH_REINSTALL_DRVRS:
        _RDrvrInstall
LAUNCH_CLEAR_HOOKS:
        CLR.L     DragHook
        CLR.L     DeskHook
        LEA       CloseOrnHook,A0
        CLR.L     (A0)+                         ; CloseOrnHook
        CLR.L     (A0)+                         ; RestProc
        CLR.L     (A0)+                         ; the long at $0A90
        CLR.W     TaskLock
        CLR.L     ResErrProc
        SUBQ.W    #2,SP
        PEA       CurApName
        _OpenResFile
        MOVE.W    (SP)+,CurApRefNum
        BLE.W     SEGSTACK_ERR
        MOVEQ     #0,D0                         ; CODE 0
        BSR.W     LOADSEG_CONT
        BEQ.W     SEGSTACK_ERR
        MOVE.L    A0,SaveSegHandle
        MOVEA.L   (A0),A0
        TST.W     CurPageOption
        BEQ.S     SegStack                      ; 0: SP stays at BufPtr
        BPL.W     LAUNCH_RESERVE_LIMIT          ; >0: MemTop-$5F00
        MOVE.L    MemTop,D0
        SUBI.L    #$D900,D0                     ; <0: 55552 bytes below MemTop
LAUNCH_CLAMP_STACK:
        CMP.L     SP,D0
        BGE.S     SegStack                      ; the limit is above SP: keep BufPtr
        MOVEA.L   D0,SP

;---------------------------------------------------------------------------------------------------
; SegStack                                                                                  $004CCC
;
; Builds the application area from CODE 0 and calls the first jump-table instruction.
;
; The first long is the number of bytes above A5. SP moves down by that much and A5 is set there;
; CurrentA5 receives that A5. The next long is the number of bytes below A5. SP moves down again,
; and that SP is CurStackBase and StkLowPt. The next long is the jump-table length. The long after
; it is the offset of the jump table from A5; its low word is CurJTOffset. _BlockMove copies the
; bytes that follow into the jump table. The call is two bytes into that copy, which is byte 2 of
; the first entry. CODE 0 is then released.
;
; A5+8 and A5+12 are cleared. A5+16 receives AppParmHandle. The word at A5+20 is cleared.
; _SetApplLimit is given SP minus DefltStack. D7 is cleared. When the program returns, its resource
; file is closed and ExitToShell runs.
;
; In:    A0.L  CODE 0 data. SP is the top of the area the program may use
; Out:   does not return to Launch. The application runs, then ExitToShell
; Uses:  D0, D7, A0, A1, A3, A5, SP
; Doc:   Inside Macintosh Vol II, the Segment Loader
;---------------------------------------------------------------------------------------------------
SegStack:
        SUBA.L    (A0)+,SP                      ; bytes above A5
        MOVEA.L   SP,A5
        SUBA.L    (A0)+,SP                      ; bytes below A5, the application globals
        MOVE.L    A5,CurrentA5
        MOVE.L    SP,CurStackBase
        MOVE.L    SP,StkLowPt
        MOVE.L    (A0)+,D0                      ; length of the jump table
        MOVEA.L   (A0)+,A1                      ; offset from A5
        MOVE.W    A1,CurJTOffset
        ADDA.L    A5,A1                         ; where the jump table is copied
        LEA       jtCode(A1),A3                 ; byte 2 of the first entry
        _BlockMove
        MOVE.L    SaveSegHandle,-(SP)
        _ReleaseResource
        LEA       8(A5),A0
        CLR.L     (A0)+                         ; A5+8
        CLR.L     (A0)+                         ; A5+12
        MOVE.L    AppParmHandle,(A0)+          ; A5+16, the value GetAppParms returns
        CLR.W     (A0)+                         ; A5+20
        MOVEA.L   SP,A0
        SUBA.L    DefltStack,A0
        _SetApplLimit
        MOVEQ     #0,D7
        JSR       (A3)                          ; the application. Its return comes back here
        MOVE.W    CurApRefNum,-(SP)
        _CloseResFile
        CLR.W     CurApRefNum

;---------------------------------------------------------------------------------------------------
; ExitToShell                                                                               $004D18
;
; _ExitToShell, and the path after the application returns. Fills LoaderPBlock and launches it.
; The long at 0 becomes the address of FinderName. The long at 4 is cleared, so CurPageOption is 0
; and Launch leaves the stack at BufPtr. LaunchFlag is set again because the branch enters Launch,
; not Chain.
;
; In:    none
; Out:   does not return
; Uses:  A0, A1
; Doc:   Inside Macintosh Vol II, the Segment Loader
;---------------------------------------------------------------------------------------------------
ExitToShell:
        LEA       LoaderPBlock,A0
        MOVEA.L   A0,A1
        PEA       FinderName                    ; Pascal name at $02E0
        MOVE.L    (SP)+,(A1)+                   ; LoaderPBlock+0
        CLR.L     (A1)+                         ; LoaderPBlock+4, including CurPageOption's word
        BRA.W     Launch
SEGSTACK_ERR:
        MOVEQ     #26,D0                        ; dsBadLaunch
        _SysError
        _Debugger

;---------------------------------------------------------------------------------------------------
; GetAppParms                                                                               $004D30
;
; _GetAppParms. Copies CurApName (32 bytes, the same size Launch stored), writes CurApRefNum, and
; writes the long SegStack stored at A5+16. That long is AppParmHandle as it was at launch.
;
; In:    4(SP).L   VAR apParam, a pointer to a handle. Last Pascal argument, so it is nearest SP
;        8(SP).L   VAR apRefNum
;        12(SP).L  VAR apName
;        A5        the application A5
; Out:   those three variables. The arguments are removed
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol II, the Segment Loader
;---------------------------------------------------------------------------------------------------
GetAppParms:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEA.L   (SP)+,A1                      ; VAR apParam
        MOVE.L    $10(A5),(A1)                  ; A5+16
        MOVEA.L   (SP)+,A1                      ; VAR apRefNum
        MOVE.W    CurApRefNum,(A1)
        MOVEA.L   (SP)+,A1                      ; VAR apName
        MOVE.L    A0,-(SP)
        LEA       CurApName,A0
        MOVEQ     #32,D0
        _BlockMove
        RTS

;---------------------------------------------------------------------------------------------------
; RDrvrInstall                                                                              $004D4C
;
; _RDrvrInstall. Walks the unit table at UTableBase for UnitNtryCnt entries. D4 starts at -1 and
; steps down, which is the driver reference number of each slot.
;
; An empty slot is skipped. Bit 6 of the byte at offset 5 of the DCE is the RAM-based flag
; (dRAMBased). A driver whose flag is clear is left alone. A nil driver pointer is skipped.
;
; If the driver pointer is below ApplZone, the driver is not in the application heap. dCtlWindow
; is cleared. dCtlStorage is cleared only when it is at or above ApplZone. If the driver pointer
; is at or above ApplZone, 40 bytes of the DCE are cleared, the RAM-based flag is set again, and
; dCtlRefNum is set to the reference number in D4.
;
; In:    UTableBase, UnitNtryCnt, ApplZone
; Out:   DCEs changed as above
; Uses:  none. D0-D4 and A0-A3 are saved
; Doc:   Inside Macintosh Vol II, the Device Manager (the device control entry)
; Apple: SegmentLoader.a, InstallRDrivers. The later source is larger
;---------------------------------------------------------------------------------------------------
RDrvrInstall:
        MOVEM.L   D0-D4/A0-A3,-(SP)
        MOVEA.L   UTableBase,A3
        MOVE.W    UnitNtryCnt,D3
        MOVEQ     #-1,D4                        ; refNum of unit 0
RDRVRINSTALL_CONT:
        MOVE.L    (A3)+,D0                      ; DCE handle, or 0
        BEQ.S     RDRVRINSTALL_SKIP
        MOVEA.L   D0,A1
        MOVEA.L   (A1),A1                       ; the DCE
        BTST.B    #6,5(A1)                      ; dRAMBased, in the byte after dCtlFlags
        BEQ.S     RDRVRINSTALL_SKIP
        MOVE.L    (A1),D0                       ; dCtlDriver
        BEQ.S     RDRVRINSTALL_SKIP
        CMP.L     ApplZone,D0
        BLT.S     RDRVRINSTALL_NO               ; below the application heap
        MOVEQ     #39,D0                        ; 40 bytes
        MOVEA.L   A1,A0
RDRVRINSTALL_LOOP:
        CLR.B     (A0)+
        DBF       D0,RDRVRINSTALL_LOOP
        BSET.B    #6,5(A1)                      ; dRAMBased again, after the clear
        MOVE.W    D4,dCtlRefNum(A1)
RDRVRINSTALL_SKIP:
        SUBQ.W    #1,D4
        SUBQ.W    #1,D3
        BNE.S     RDRVRINSTALL_CONT
        MOVEM.L   (SP)+,D0-D4/A0-A3
        RTS
RDRVRINSTALL_NO:
        CLR.L     dCtlWindow(A1)
        MOVE.L    dCtlStorage(A1),D0
        CMP.L     ApplZone,D0
        BLT.S     RDRVRINSTALL_SKIP
        CLR.L     dCtlStorage(A1)
        BRA.S     RDRVRINSTALL_SKIP
