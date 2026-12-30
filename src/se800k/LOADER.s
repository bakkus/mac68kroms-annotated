; LOADER.s
; Segment Loader (Toolbox/SegmentLoader/SegmentLoader.a)
; $009896-$009BD8
;
; This module starts and ends programs, and loads their code. The start-up code in
; MYBOOT.s starts the first program with _Launch. After that, programs call the traps.
;
; SEGMENTS. The code of a program is in 'CODE' resources, the segments. The resource ID is the
; number of the segment. CODE 0 is different: it has the sizes of the memory around A5, and the jump
; table. A call from one segment to a different one goes through an entry of this table. The program
; calls byte 2 of the entry.
;
;     byte    segment not loaded              segment loaded
;     0       offset of the routine           number of the segment
;     2       MOVE.W #segment,-(SP)           JMP to the routine, 6 bytes
;     6       _LoadSeg
;
; The offset does not include the first 4 bytes of the resource. These are 2 words: the position of
; its first entry in the jump table, and the number of its entries. LoadSeg changes all these
; entries, then goes to the JMP. UnloadSeg changes them back and unlocks the segment.
;
; THE START OF A PROGRAM. LAUNCH does not return, because it removes the stack and the heap of the
; program before. If the new file is bad, only a system error is possible. The steps are:
;
;     1. tell the drivers that want it that the heap goes away (goodBye)
;     2. copy the parameters to low memory, and close the file of the program before
;     3. make the stack empty
;     4. make a new application heap, and move the clipboard into it if it is in memory
;     5. open the new file and read CODE 0
;     6. make the memory around A5 and call the first entry of the jump table (VSEGSTACK)
;
; _Chain does only steps 2, 3, 5 and 6, thus the heap stays. In step 4, LAUNCH also clears hooks,
; and FlushApplVBLs removes the VBL tasks with code in the memory of the program before. If not, the
; system can call code that is not there. InstallRDrivers corrects the unit table for drivers that
; were in the heap.
;
; THE MEMORY OF A PROGRAM. This list goes down from BufPtr, or from the alternate buffers for the
; sound and the screen:
;
;     A5 + CurJTOffset    the jump table
;     A5 + 8              the program parameters. The handle AppParmHandle is at A5 + 16
;     below A5            the global variables
;     CurStackBase        the start of the stack, which goes down from here
;     ApplLimit           the limit of the heap. VSEGSTACK puts it DefltStack bytes lower
;
; LAUNCH calls VSEGSTACK through the vector JSegStack, which is the entry of trap $A0F8 in the trap
; table. Thus a patch can replace this step.
;
; THE END OF A PROGRAM. The return address of the program is ExitToShell, which starts the Finder
; from the startup volume or folder in BootDrive.
;
; FAULTS. UnloadSeg and LAUNCH have faults.

;---------------------------------------------------------------------------------------------------
; LoadSeg                                                                                   $009896
;
; The _LoadSeg trap: loads a code segment of a program, and then continues in the routine that the
; program wanted to call.
;
; A program calls a routine of a different segment through the jump table, which is above A5. An
; entry has 8 bytes. Before the load, an entry is "DC.W offset in the segment", "MOVE.W
; #segment,-(SP)" and "_LoadSeg". After the load, it is "DC.W segment" and "JMP address of the
; routine". The program always calls the address 2 bytes after the start of the entry. _LoadSeg
; changes all entries of the segment, and then goes to the changed entry.
; In:    4(SP).W  the number of the segment, thus the ID of the CODE resource
;        0(SP).L  the return address: the first byte after the entry in the jump table
;        A5  the A5 of the program
; Out:   the routine does not return. It jumps to the JMP in the entry, with the stack as at the
;        call of the entry
; Uses:  none, and what ResErrProc changes
; Name:  Apple, SegmentLoader.a:228
; Map:   LOADSEG and LOADER
; Apple: Toolbox/SegmentLoader/SegmentLoader.a:228-305, without the cache flush
;---------------------------------------------------------------------------------------------------
LoadSeg:
LOADER:
        MOVEM.L   D0-D2/A0-A1,-(SP)             ; the program does not know that a trap comes before its routine
        MOVE.W    $18(SP),D0                    ; the segment: after 20 bytes of registers and the return address
        BSR.S     LoadCode
        BEQ.S     LoadSeg.SegError              ; there is no such segment, or it did not load
        _HGetState
        BTST      #lock,D0
        BNE.S     LoadSeg.NoMoveHHi             ; locked: it must not move
        TST.B     SegHiEnable                   ; 0 = do not use _MoveHHi
        BEQ.S     LoadSeg.lock
        _MoveHHi                                ; move it to the top of the heap, where it does not divide the free space
LoadSeg.lock:
        _HLock
LoadSeg.NoMoveHHi:
        MOVE.L    (A0),D0
        _StripAddress
        ; A CODE resource starts with 2 words: the position of its first entry in the jump table,
        ; and the number of its entries.
        MOVEA.L   D0,A0
        MOVEA.L   A5,A1
        ADDA.W    CurJTOffset,A1
        ADDA.W    (A0),A1                       ; A1 = the first entry of this segment
        CMPI.W    #$4EF9,jtCode(A1)             ; is there a JMP in it?
        BEQ.S     LoadSeg.GoLaunch              ; yes: change nothing
        MOVE.W    SegJTEntries(A0),D0
        BEQ.S     LoadSeg.GoLaunch              ; no entries
        MOVE.W    $18(SP),D1
        MOVEQ     #0,D2
        ; Change each entry from "load the segment" to "jump to the routine".
LoadSeg.PatchJTLoop:
        MOVE.W    (A1)+,D2                      ; D2 = offset of the routine
        MOVE.W    D1,-jtCode(A1)                ; the segment number goes there for UnloadSeg
        MOVE.W    #$4EF9,(A1)+                  ; a JMP with a long address
        PEA       SegHdrSize(A0,D2.L)           ; the code starts after the 2 words
        MOVE.L    (SP)+,(A1)+
        SUBQ.W    #1,D0
        BNE.S     LoadSeg.PatchJTLoop
        ; Go back 6 bytes, from the end of the entry to its JMP. The new return address goes 2 bytes
        ; higher on the stack and replaces the segment number. Thus the ADDQ removes the parameter,
        ; and the RTS jumps to the entry.
LoadSeg.GoLaunch:
        MOVEA.L   $14(SP),A1
        SUBQ.L    #6,A1
        MOVE.L    A1,$16(SP)
        MOVEM.L   (SP)+,D0-D2/A0-A1
        ADDQ.W    #2,SP
        TST.B     LoadTrap                      ; LoadTrap: stop at each segment load?
        BEQ.S     LoadSeg.run
        _Debugger                               ; yes
LoadSeg.run:
        RTS
LoadSeg.SegError:
        MOVEQ     #dsLoadErr,D0
        _SysError
        _Debugger

;---------------------------------------------------------------------------------------------------
; LoadCode                                                                                  $00990A
;
; Gets a CODE resource into memory. It sets ResLoad, and ResLoad stays on.
; In:    D0.W  the number of the segment
; Out:   A0.L, D0.L  the handle, 0 = there is no such resource, or it did not load. Z agrees
; Uses:  D0, A0, and what ResErrProc changes
; Name:  Apple, SegmentLoader.a:309
; Apple: Toolbox/SegmentLoader/SegmentLoader.a:309-332, without the 'scod' resources
;---------------------------------------------------------------------------------------------------
LoadCode:
        ST        ResLoad                       ; the code must come into memory, also if the program has set ResLoad to 0
        SUBQ.W    #4,SP
        MOVE.L    #'CODE',-(SP)
        MOVE.W    D0,-(SP)
        _GetResource
        MOVEA.L   (SP)+,A0
        MOVE.L    A0,D0                         ; set the Z flag
        RTS

;---------------------------------------------------------------------------------------------------
; UnloadSeg                                                                                 $009920
;
; The _UnloadSeg trap: unlocks a code segment, and the Memory Manager can then move it.
; It can also remove the segment if the resource is purgeable.
; The routine changes the jump table entries of the segment back to "load the segment". Thus the
; next call loads the segment again.
; In:    4(SP).L  the address of a routine of the segment. This must be its address in the jump
;        table
; Out:   none. The routine removes the parameter from the stack
; Uses:  D0-D2, A0, A1, and what ResErrProc changes
; Apple: Toolbox/SegmentLoader/SegmentLoader.a:345-391, without the cache flush
;---------------------------------------------------------------------------------------------------
UnloadSeg:
        MOVEA.L   4(SP),A0
        CMPI.W    #$4EF9,(A0)                   ; is there a JMP at the address?
        BNE.S     UnloadSeg.DoneUnload          ; no: the segment is not loaded, or the address is not in the jump table
        MOVE.W    -jtCode(A0),D0                ; the segment number is the word before the JMP
        BSR.S     LoadCode                      ; no check for an error. Without the resource, the next steps use the address in the long word at 0
        _HUnlock                                ; the code can move from here on
        MOVEA.L   (A0),A0
        MOVEA.L   A5,A1
        ADDA.W    CurJTOffset,A1
        ADDA.W    (A0),A1                       ; A1 = the first entry of the segment
        MOVE.W    SegJTEntries(A0),D0
        BEQ.S     UnloadSeg.DoneUnload          ; no entries
UnloadSeg.UnpatchLoop:
        MOVE.W    (A1),D1                       ; the segment
        MOVE.L    jtRoutine(A1),D2              ; the address of the routine
        SUB.L     A0,D2
        SUBQ.L    #4,D2                         ; D2 = its offset after the 2 words at the start of the resource
        MOVE.W    D2,(A1)+
        MOVE.W    #$3F3C,(A1)+                  ; MOVE.W #segment,-(SP)
        MOVE.W    D1,(A1)+
        MOVE.W    #$A9F0,(A1)+                  ; _LoadSeg, as a number
        SUBQ.W    #1,D0
        BNE.S     UnloadSeg.UnpatchLoop
UnloadSeg.DoneUnload:
        MOVE.L    (SP)+,(SP)                    ; the return address replaces the parameter
        RTS

;---------------------------------------------------------------------------------------------------
; AppZoneAddr                                                                               $009960
;
; Tells if an address is in the memory of the program. This is the memory from ApplZone to BufPtr,
; with the application heap, the stack and the globals. It gets new contents when a program starts.
; In:    D0.L  the address, with or without flags in the high byte
; Out:   Z flag  set = in the memory of the program
;        D0.L  0 = in the memory of the program, other = the address without flags
; Uses:  D0
; Name:  Apple, SegmentLoader.a:404
; Apple: Toolbox/SegmentLoader/SegmentLoader.a:404-419, without the test for ApplZone = SysZone
;---------------------------------------------------------------------------------------------------
AppZoneAddr:
        _StripAddress
        CMP.L     ApplZone,D0
        BCS.S     AppZoneAddr.exit              ; below: the system heap
        CMP.L     BufPtr,D0
        BCC.S     AppZoneAddr.exit              ; above: the screen, or memory that the system keeps
        MOVEQ     #0,D0                         ; in the memory of the program
AppZoneAddr.exit:
        TST.L     D0                            ; address 0 thus also gives "in the memory of the program"
        RTS

;---------------------------------------------------------------------------------------------------
; FlushApplVBLs                                                                             $009974
;
; Removes the vertical retrace tasks of the program before from the VBL queue. The code of these
; tasks is in the application heap, which goes away. After that, the interrupt must not call them.
; In:    none
; Out:   none
; Uses:  D0, A0, A1
; Apple: Toolbox/SegmentLoader/SegmentLoader.a:430-445
;---------------------------------------------------------------------------------------------------
FlushApplVBLs:
        MOVEA.L   VBLQueue+2,A1                 ; qHead, the first task
FlushApplVBLs.fAVLoop:
        MOVE.L    A1,D0
        BEQ.S     FlushApplVBLs.fAVDone         ; end of the queue
        MOVEA.L   A1,A0
        MOVEA.L   (A0),A1                       ; get the next one before the removal
        MOVE.L    vblAddr(A0),D0                ; the code of the task
        BSR.S     AppZoneAddr
        BNE.S     FlushApplVBLs.fAVLoop         ; not in the memory of the program: keep it
        _VRemove
        BRA.S     FlushApplVBLs.fAVLoop
FlushApplVBLs.fAVDone:
        RTS
SoundPage2:
        ; This is a part of LAUNCH. The program uses the alternate sound buffer, thus its stack must
        ; start below that buffer.
        MOVE.L    MemTop,D0
        SUBI.L    #$5F00,D0
        BRA.W     SetNewStack

;---------------------------------------------------------------------------------------------------
; Chain                                                                                     $00999C
;
; The _Chain trap: starts a program, but keeps the application heap as it is. Thus it does not call
; the drivers with goodBye, clear the hooks, remove VBL tasks or correct the unit table. The other
; steps are the same as for _Launch.
; In:    A0.L  the parameters, as for LAUNCH
; Out:   the routine does not return
; Uses:  all registers
; Apple: Toolbox/SegmentLoader/SegmentLoader.a:487-489
;---------------------------------------------------------------------------------------------------
Chain:
        CLR.W     LaunchFlag                    ; 0 = keep the heap
        BRA.S     LaunchCom

;---------------------------------------------------------------------------------------------------
; LAUNCH                                                                                    $0099A2
;
; The _Launch trap: ends the current program and starts a different one. It makes the application
; heap empty, opens the resource file of the new program, and reads CODE resource 0. VSEGSTACK
; continues from there and calls the program.
;
; The routine cannot go back. The application heap is empty before the new file is open. If the file
; is bad, the routine can only stop the system.
; In:    A0.L  the parameters:
;              .L  the address of the file name
;              .W  > 0: the program uses the alternate sound buffer, < 0: also the alternate screen
;              buffer, 0 = none
;              .W  'LC' = 2 more fields follow
;              .L  the length of these fields. The routine does not use it
;              .W  Finder flags. Bit 6 = open the file only for reads
; Out:   the routine does not return
; Uses:  all registers
; Apple: Toolbox/SegmentLoader/SegmentLoader.a:478-670. ROM and source do the same steps, but the
;        source moved some of them to InitApplZone
;---------------------------------------------------------------------------------------------------
LAUNCH:
        ST        LaunchFlag                    ; not 0 = make a new heap
        ; Step 1: tell each driver that wants it that the heap goes away. The call is _Control with
        ;         csCode = -1 (goodBye).
        MOVEM.L   D0-D1/A0-A1,-(SP)             ; A0 = the parameters of _Launch
        SUBA.W    #ioQElSize,SP
        MOVE.W    #-1,csCode(SP)                ; goodBye = -1
        MOVEA.L   UTableBase,A1
        MOVE.W    UnitNtryCnt,D1
LAUNCH.GoodByeLoop:
        MOVE.L    (A1)+,D0                      ; the handle of a device control entry (DCE)
        BEQ.S     LAUNCH.NextGoodBye            ; no driver for this unit
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0                       ; no check for an empty handle. InstallRDrivers has one
        BTST      #dNeedGoodBye,dCtlFlags(A0)
        BEQ.S     LAUNCH.NextGoodBye            ; the driver does not want the call
        MOVE.W    dCtlRefNum(A0),ioRefNum(SP)
        MOVEA.L   SP,A0
        _Control
LAUNCH.NextGoodBye:
        SUBQ.W    #1,D1
        BNE.S     LAUNCH.GoodByeLoop
        ADDA.W    #ioQElSize,SP
        MOVEM.L   (SP)+,D0-D1/A0-A1
LaunchCom:
        ; Step 2: keep the parameters. They can be in the heap, which goes away.
        MOVEA.L   A0,A3                         ; A3 = the parameters
        MOVEA.L   (A3)+,A0                      ; the file name
        MOVE.W    (A3)+,CurPageOption
        LEA       CurApName,A1
        MOVEQ     #$20,D0                       ; 32 bytes: a length byte and 31 characters
        _BlockMove
        MOVEQ     #0,D3                         ; D3 = the Finder flags, 0 if there are none
        CMPI.W    #'LC',(A3)+
        BNE.S     LAUNCH.closeOld               ; the short form
        ADDQ.W    #4,A3                         ; the length
        MOVE.W    (A3)+,D3
LAUNCH.closeOld:
        MOVE.W    CurApRefNum,D0
        BLE.S     LAUNCH.SkipClose              ; no program is open
        MOVE.W    D0,-(SP)
        _CloseResFile
        CLR.W     CurApRefNum                   ; 0 = none
        ; Step 3: an empty stack. The program before ends here.
LAUNCH.SkipClose:
        MOVEA.L   BufPtr,SP                     ; directly below the screen, or below memory that the system keeps
        CLR.L     StkLowPt                      ; 0 = the check for a crash of heap and stack is off
        TST.W     LaunchFlag
        BEQ.S     LAUNCH.OpenApp                ; _Chain: keep the heap
        ; Step 4: make a new application heap. The scrap (clipboard) is in the heap, thus keep a
        ;         copy of it on the stack.
        MOVE.L    ScrapHandle,D0
        BLE.S     LAUNCH.GoInitAZone            ; the scrap is not in memory
        MOVEA.L   D0,A0
        _GetHandleSize
        ADDQ.L    #1,D0                         ; make the size even, because it is for the stack
        BCLR      #0,D0
        SUBA.L    D0,SP
        MOVEA.L   SP,A1
        MOVEA.L   (A0),A0                       ; from the scrap in the heap
        MOVE.L    D0,-(SP)                      ; the size, for after the new heap
        _BlockMove
        ; The hooks and procedures here can point into the heap of the program before.
LAUNCH.GoInitAZone:
        CLR.L     DragHook                      ; clear the hooks
        CLR.L     DeskHook
        LEA       CloseOrnHook,A0
        CLR.L     (A0)+                         ; CloseOrnHook
        CLR.L     (A0)+                         ; RestProc, which is also ResumeProc
        CLR.L     (A0)+                         ; SaveProc
        CLR.W     TaskLock                      ; also FScaleDisable
        CLR.L     ResErrProc
        CLR.L     EjectNotify
        BSR.W     FlushApplVBLs                 ; the VBL tasks of the program before
        _InitApplZone                           ; the new, empty heap
        CLR.W     CurApRefNum
        TST.L     ScrapHandle                   ; is there a copy of the scrap on the stack?
        BLE.S     LAUNCH.SkipScrap
        MOVE.L    (SP)+,D1                      ; D1 = its size
        MOVE.L    D1,D0
        _NewHandle                              ; no check for an error. Without space, the copy goes to the address in the long word at 0
        MOVE.L    A0,ScrapHandle
        MOVE.L    D1,D0
        MOVEA.L   (A0),A1
        MOVEA.L   SP,A0                         ; from the stack
        _BlockMove
        ADDA.L    D1,SP                         ; remove the copy
LAUNCH.SkipScrap:
        _RDrvrInstall                           ; InstallRDrivers: correct the DCEs of the drivers
        ; Step 5: open the file of the new program. RMGRPerm gives the permission to the Resource
        ;         Manager, because _OpenResFile has no parameter for it.
LAUNCH.OpenApp:
        SUBQ.W    #2,SP
        PEA       CurApName
        MOVEQ     #0,D0                         ; 0 = the usual permission
        BTST      #6,D3                         ; bit 6 of the Finder flags
        BEQ.S     LAUNCH.setPerm
        MOVEQ     #1,D0                         ; 1 = only reads
LAUNCH.setPerm:
        MOVE.B    D0,RMGRPerm
        _OpenResFile
        MOVE.W    (SP)+,CurApRefNum
        BLE.W     BadOpen                       ; the file did not open
        ; Step 6: read CODE 0. It is not code: it has the sizes of the memory around A5 and the jump
        ;         table.
        MOVEQ     #0,D0
        BSR.W     LoadCode
        BEQ.W     BadOpen                       ; the file has no CODE 0, or it did not load
        MOVE.L    A0,SaveSegHandle              ; VSEGSTACK releases it
        MOVEA.L   (A0),A0                       ; A0 = the data of CODE 0, for VSEGSTACK
        ; Step 7: if the program uses an alternate buffer for the sound or the screen, its stack
        ;         must start below that buffer.
        TST.W     CurPageOption
        BEQ.S     LAUNCH.SetA5                  ; no
        BPL.W     SoundPage2                    ; only the sound buffer
        MOVE.L    MemTop,D0                     ; the screen buffer also: it is $D900 bytes below the end of the memory
        SUBI.L    #$D900,D0
SetNewStack:
        CMP.L     SP,D0
        BGE.S     LAUNCH.SetA5                  ; the stack is below the buffer
        MOVEA.L   D0,SP
LAUNCH.SetA5:
        MOVEA.L   JSegStack,A3                  ; a vector: a patch can change the stack before the program gets it
        JMP       (A3)

;---------------------------------------------------------------------------------------------------
; VSEGSTACK                                                                                 $009AC6
;
; The last part of LAUNCH: makes the memory around A5, calls the program, and starts the Finder
; again when the program returns.
;
; From the top: the jump table and the program parameters (above A5), the global variables (below
; A5), and then the stack.
; In:    A0.L  the data of CODE 0:
;              .L  the number of bytes above A5
;              .L  the number of bytes below A5
;              .L  the size of the jump table in bytes
;              .L  the offset of the jump table from A5
;              then the jump table
;        SP  the top of the memory for the program
;        SaveSegHandle  the handle of CODE 0
; Out:   the routine does not return. For the program: D0-D7 = 0, A0-A2 = DiagROM, A5 and SP
; Uses:  all registers
; Apple: Toolbox/SegmentLoader/SegmentLoader.a:671-716, 790-807. That version also clears the 2 low
;        bits of SP, and calls the vector jLaunchInit
;---------------------------------------------------------------------------------------------------
VSEGSTACK:
        SUBA.L    (A0)+,SP
        MOVEA.L   SP,A5                         ; A5 = the limit between the globals and the area above
        SUBA.L    (A0)+,SP
        MOVE.L    A5,CurrentA5
        MOVE.L    SP,CurStackBase
        MOVE.L    SP,StkLowPt                   ; not 0: the check for a crash of heap and stack is on again
        MOVE.L    (A0)+,D0
        MOVEA.L   (A0)+,A1
        MOVE.W    A1,CurJTOffset                ; the offset as a word, for LoadSeg
        ADDA.L    A5,A1
        LEA       jtCode(A1),A3                 ; A3 = the code in the first entry: the program starts there
        _BlockMove                              ; the jump table, with no segment loaded
        MOVE.L    SaveSegHandle,-(SP)
        _ReleaseResource
        ; The program parameters, from 8(A5). The long word at 16(A5) is the handle with the Finder
        ; information.
        LEA       a5Params(A5),A0
        CLR.L     (A0)+                         ; standard input, for Pascal
        CLR.L     (A0)+                         ; standard output
        MOVE.L    AppParmHandle,(A0)+
        CLR.W     (A0)+                         ; a flag for the Pascal of the Lisa
        ; The limit of the heap keeps free space for a stack of the default size.
        MOVEA.L   SP,A0
        SUBA.L    DefltStack,A0
        _SetApplLimit
        ; Give all programs the same start values. If a program uses a handle of 0, which is an
        ; error, it finds DiagROM at address 0. That address is not in RAM, thus a write to it does
        ; not damage data.
        MOVEQ     #0,D7
        MOVEQ     #0,D6
        MOVEQ     #0,D5
        MOVEQ     #0,D4
        MOVEQ     #0,D3
        MOVEQ     #0,D2
        MOVEQ     #0,D1
        MOVEQ     #0,D0
        MOVEA.L   #DiagROM,A2
        MOVEA.L   A2,A1
        MOVEA.L   A2,A0
        MOVE.L    A2,$0000
        JSR       (A3)                          ; call the program. If it returns, ExitToShell comes next

;---------------------------------------------------------------------------------------------------
; ExitToShell                                                                               $009B24
;
; The _ExitToShell trap: ends the program and starts the Finder. A program that returns from its
; main routine also comes here.
; In:    none
; Out:   the routine does not return
; Uses:  all registers
; Apple: Toolbox/SegmentLoader/SegmentLoader.a:725-761, without _PMgrExit
;---------------------------------------------------------------------------------------------------
ExitToShell:
        SUBA.L    A0,A0
        _SetGrowZone                            ; 0 = no grow zone routine
        SUBQ.W    #4,SP
        _LodeScrap
        ADDQ.W    #4,SP                         ; _LodeScrap reads the scrap into memory. Its result is not used
        MOVEQ     #$1F,D0
        ; Make an empty parameter block on the stack, and make the startup volume the default
        ; volume. LAUNCH finds the Finder there.
ExitToShell.clearBlock:
        CLR.W     -(SP)
        DBF       D0,ExitToShell.clearBlock
        MOVEA.L   SP,A0
        MOVE.W    BootDrive,ioVRefNum(A0)
        _SetVol
        ADDA.W    #ioVQElSize,SP
        ; The parameters for _Launch are in low memory, because the stack and the heap go away.
        LEA       LoaderPBlock,A0
        MOVEA.L   A0,A1
        PEA       FinderName
        MOVE.L    (SP)+,(A1)+
        CLR.L     (A1)+                         ; no alternate buffers, no 'LC' fields
        _Launch
BadOpen:
        MOVEQ     #dsBadLaunch,D0               ; LAUNCH comes here if the file is bad
        _SysError
        _Debugger

;---------------------------------------------------------------------------------------------------
; GetAppParms                                                                               $009B5A
;
; The _GetAppParms trap: gives a program its name, the reference number of its resource file, and
; the handle of the Finder information.
; In:    4(SP).L  where the handle goes (VAR apParam)
;        8(SP).L  where the reference number goes (VAR apRefNum)
;        12(SP).L  where the name goes, 32 bytes (VAR apName)
;        A5  the A5 of the program
; Out:   the 3 variables. The routine removes the parameters from the stack
; Uses:  D0, A0, A1
; Apple: Toolbox/SegmentLoader/SegmentLoader.a:826-841
;---------------------------------------------------------------------------------------------------
GetAppParms:
        MOVEA.L   (SP)+,A0                      ; the return address
        MOVEA.L   (SP)+,A1
        MOVE.L    a5AppParm(A5),(A1)            ; the handle: VSEGSTACK put it there
        MOVEA.L   (SP)+,A1
        MOVE.W    CurApRefNum,(A1)
        MOVEA.L   (SP)+,A1
        MOVE.L    A0,-(SP)                      ; no parameters stay on the stack
        LEA       CurApName,A0
        MOVEQ     #$20,D0                       ; 32 bytes: a length byte and 31 characters
        _BlockMove
        RTS

;---------------------------------------------------------------------------------------------------
; InstallRDrivers                                                                           $009B76
;
; The _RDrvrInstall trap: corrects the unit table after a new application heap. If a driver was in
; the application heap, the routine makes its device control entry (DCE) empty. If a driver is in
; the system heap, the routine removes only its window from the DCE. In both cases the routine also
; clears the storage handle of the driver if that handle is in the application heap.
; In:    none
; Out:   none
; Uses:  none
; Apple: Toolbox/SegmentLoader/SegmentLoader.a:850-922
;---------------------------------------------------------------------------------------------------
InstallRDrivers:
        MOVEM.L   D0-D4/A0-A3,-(SP)
        MOVEA.L   UTableBase,A3
        MOVE.W    UnitNtryCnt,D3
        MOVEQ     #-1,D4                        ; the reference number of the first unit
InstallRDrivers.IRDLoop:
        MOVE.L    (A3)+,D0
        BEQ.S     InstallRDrivers.NextIRD       ; no DCE
        MOVEA.L   D0,A1
        MOVE.L    (A1),D0
        BEQ.S     InstallRDrivers.NextIRD       ; the DCE is not in memory
        MOVEA.L   D0,A1
        BTST      #dRAMBased,dCtlFlags+1(A1)
        BEQ.S     InstallRDrivers.NextIRD       ; dCtlDriver is a pointer, as for a driver in the ROM: no change
        MOVE.L    (A1),D0                       ; dCtlDriver: for a driver in RAM this is a handle
        BEQ.S     InstallRDrivers.NextIRD       ; no driver
        MOVE.L    dCtlStorage(A1),D1            ; D1 = the storage of the driver
        BSR.W     AppZoneAddr
        BNE.S     InstallRDrivers.DoSysZDriver  ; the driver is in the system heap
        ; The driver was in the application heap. Clear the DCE, and write only the 2 fields that a
        ; new driver in this unit must have.
        MOVEQ     #$31,D0
        MOVEA.L   A1,A0
InstallRDrivers.clearDCE:
        CLR.B     (A0)+
        DBF       D0,InstallRDrivers.clearDCE
        BSET      #dRAMBased,dCtlFlags+1(A1)
        MOVE.W    D4,dCtlRefNum(A1)
InstallRDrivers.DoSysZDriver:
        CLR.L     dCtlWindow(A1)
        MOVE.L    D1,D0
        BSR.W     AppZoneAddr
        BNE.S     InstallRDrivers.storage       ; the storage is in the system heap: keep it
        MOVEQ     #0,D1
InstallRDrivers.storage:
        MOVE.L    D1,dCtlStorage(A1)
InstallRDrivers.NextIRD:
        SUBQ.W    #1,D4                         ; the next reference number
        SUBQ.W    #1,D3
        BNE.S     InstallRDrivers.IRDLoop
        MOVEM.L   (SP)+,D0-D4/A0-A3
        RTS
SGLDREND:
