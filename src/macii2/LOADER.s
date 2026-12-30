; LOADER.s
; Segment Loader (Toolbox/SegmentLoader/SegmentLoader.a)
; $00D356-$00D6B4
;
; This module starts and ends programs, and loads their code. BootMe in MYBOOT.s starts the first
; program with _Launch. After that, programs call the traps.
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
; its first entry in the jump table, and the number of its entries. LoadSeg, the trap _LoadSeg,
; changes all these entries, then goes to the JMP. UnloadSeg changes them back and unlocks the
; segment.
;
; An entry of the jump table is code that changes. The 68020 has an instruction cache, which can
; keep the instructions from before the change. Thus LoadSeg and UnloadSeg clear this cache through
; JCacheFlush (DSPATCH.s).
;
; THE START OF A PROGRAM. LAUNCH does not return, because it removes the stack and the heap of the
; program before. If the new file is bad, only a system error is possible. The steps are:
;
;     1. tell the drivers that want it that the heap goes away (goodBye)
;     2. copy the parameters to low memory, and close the file of the program before
;     3. make the stack empty
;     4. make a new application heap (_InitApplZone), and move the clipboard into it if it is in
;        memory
;     5. open the resource file of the new program
;     6. read CODE 0
;     7. for a program with alternate buffers: make its memory smaller (see below)
;     8. make the memory around A5 (VSEGSTACK)
;     9. set the first values of the registers (VLAUNCHINIT), and call the first entry of the jump
;        table
;
; _Chain does not do steps 1 and 4, thus the heap stays.
;
; THE DATA OF THE PROGRAM BEFORE. The system has addresses of code and data in the heap of a
; program: hooks, VBL tasks, ports, drivers. After step 4 they are not correct. InitApplZone in
; HEAP.s clears or corrects them, for each caller of _InitApplZone. It calls 2 routines of this
; module. FlushApplVBLs removes the VBL tasks, and InstallRDrivers corrects the unit table for the
; drivers that were in the heap. AppZoneAddr tells them if an address is in the memory of the
; program, from ApplZone to BufPtr. The queues of the slots do not change: a task of _SlotVInstall
; stays in its queue.
;
; THE MEMORY OF A PROGRAM. This list goes down from BufPtr:
;
;     A5 + CurJTOffset    the jump table
;     A5 + 8              the program parameters. The handle AppParmHandle is at A5 + 16
;     below A5            the global variables
;     CurStackBase        the start of the stack, which goes down from here
;     ApplLimit           the limit of the heap, a minimum of DefltStack bytes lower
;
; VSEGSTACK makes A5 a multiple of 4, because the 68020 gets a long at such an address in one access
; to the RAM. A program can tell LAUNCH that it uses the alternate buffers of the older machines for
; the sound and the screen. This machine has no such buffers in its RAM. But the memory of the
; program then does not go above their places, $5F00 or $D900 bytes below MemTop.
;
; THE FIRST VALUES. VLAUNCHINIT resets the 68881 and clears D0 to D7. A0 to A2 and the long at
; address 0 get an address in the ROM. If a program uses a NIL handle by error, it then writes to
; the ROM, and this changes nothing.
;
; VECTORS. LAUNCH calls VSEGSTACK through JSegStack, the entry of trap $A0F8 in the trap table.
; VSEGSTACK calls VLAUNCHINIT through JLaunchInit, the entry of trap $A0BC. Thus a patch can replace
; these steps.
;
; THE END OF A PROGRAM. VSEGSTACK calls the program with a JSR, and ExitToShell is directly after
; it. Thus a program that returns comes to ExitToShell too. This routine starts the Finder from the
; startup volume or folder in BootDrive.
;
; FAULTS. UnloadSeg and LAUNCH have faults.

;---------------------------------------------------------------------------------------------------
; LoadSeg                                                                                   $00D356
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
; Apple: Toolbox/SegmentLoader/SegmentLoader.a:228-305
;---------------------------------------------------------------------------------------------------
LoadSeg:
LOADER:
        MOVEM.L   D0-D2/A0-A1,-(SP)             ; the program does not know that a trap comes before its routine
        MOVE.L    D1,-(SP)                      ; the next routine changes D1
        JSR       ([JCacheFlush.W,ZA0,ZA0.W])   ; VCACHEFLUSH: the code below changes instructions in the jump table
        MOVE.L    (SP)+,D1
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
; LoadCode                                                                                  $00D3D4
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
; UnloadSeg                                                                                 $00D3EA
;
; The _UnloadSeg trap: unlocks a code segment, and the Memory Manager can then move it.
; It can also remove the segment if the resource is purgeable.
; The routine changes the jump table entries of the segment back to "load the segment". Thus the
; next call loads the segment again.
; In:    4(SP).L  the address of a routine of the segment. This must be its address in the jump
;                 table
; Out:   none. The routine removes the parameter from the stack
; Uses:  D0-D2, A0, A1, and what ResErrProc changes
; Apple: Toolbox/SegmentLoader/SegmentLoader.a:345-391
;---------------------------------------------------------------------------------------------------
UnloadSeg:
        MOVEA.L   4(SP),A0
        CMPI.W    #$4EF9,(A0)                   ; is there a JMP at the address?
        BNE.S     UnloadSeg.DoneUnload          ; no: the segment is not loaded, or the address is not in the jump table
        MOVE.L    D1,-(SP)                      ; the next routine changes D1
        JSR       ([JCacheFlush.W,ZA0,ZA0.W])   ; VCACHEFLUSH: the code below changes instructions in the jump table
        MOVE.L    (SP)+,D1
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
; AppZoneAddr                                                                               $00D434
;
; Tells if an address is in the memory of the program. This is the memory from ApplZone to BufPtr,
; with the application heap, the stack and the globals. It gets new contents when a program starts.
; If the application heap is the system heap, the answer is always no. This is so at the start of
; the machine. There is no program, and the data of the system must stay.
;
; In:    D0.L  the address. Flags in its high byte have no effect
; Out:   Z flag  set = in the memory of the program
;        D0.L  0 = in the memory of the program, -1 = not
; Uses:  D0
; Apple: Toolbox/SegmentLoader/SegmentLoader.a:404-419
;---------------------------------------------------------------------------------------------------
AppZoneAddr:
        _StripAddress
        MOVE.L    ApplZone,-(SP)                ; compare the 2 zones on the stack, because CMPM uses no data register
        MOVE.L    SysZone,-(SP)
        CMPM.L    (SP)+,(SP)+
        BEQ.S     AppZoneAddr.notInApplZone     ; the same: there is no application heap
        CMP.L     ApplZone,D0
        BCS.S     AppZoneAddr.notInApplZone     ; below: the system heap
        CMP.L     BufPtr,D0
        BCC.S     AppZoneAddr.notInApplZone     ; above: memory that the system keeps
        MOVEQ     #0,D0                         ; in the memory of the program
        RTS                                     ; Z = 1
AppZoneAddr.notInApplZone:
        MOVEQ     #-1,D0                        ; Z = 0
        RTS

;---------------------------------------------------------------------------------------------------
; FlushApplVBLs                                                                             $00D456
;
; Removes the vertical retrace tasks of the program before from the VBL queue. The code of these
; tasks is in the application heap, which goes away. After that, the interrupt must not call them.
; The tasks in the queues of the slots (_SlotVInstall) stay.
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
        ; This is a part of LAUNCH, for a program that uses the alternate sound buffer of the older
        ; machines. There is no such buffer in the RAM of the Mac II, but the stack starts below its
        ; place.
        MOVE.L    MemTop,D0
        SUBI.L    #$5F00,D0
        BRA.W     SetNewStack

;---------------------------------------------------------------------------------------------------
; Chain                                                                                     $00D47E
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
; LAUNCH                                                                                    $00D484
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
; Apple: Toolbox/SegmentLoader/SegmentLoader.a:478-670
;---------------------------------------------------------------------------------------------------
LAUNCH:
        ST        LaunchFlag                    ; not 0 = make a new heap
        ; Step 1: tell each driver that wants it that the heap goes away. The call is _Control with
        ; csCode = -1 (goodBye).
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
        MOVEA.L   BufPtr,SP                     ; the end of the memory that a program can use
        CLR.L     StkLowPt                      ; 0 = the check for a crash of heap and stack is off
        TST.W     LaunchFlag
        BEQ.S     LAUNCH.OpenApp                ; _Chain: keep the heap
        ; Step 4: make a new application heap. The scrap (clipboard) is in the heap, thus keep a
        ; copy of it on the stack.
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
LAUNCH.GoInitAZone:
        _InitApplZone                           ; the new, empty heap
        TST.L     ScrapHandle                   ; is there a copy of the scrap on the stack?
        BLE.S     LAUNCH.OpenApp
        MOVE.L    (SP)+,D1                      ; D1 = its size
        MOVE.L    D1,D0
        _NewHandle                              ; no check for an error. Without space, the copy goes to the address in the long word at 0
        MOVE.L    A0,ScrapHandle
        MOVE.L    D1,D0
        MOVEA.L   (A0),A1
        MOVEA.L   SP,A0                         ; from the stack
        _BlockMove
        ADDA.L    D1,SP                         ; remove the copy
        ; Step 5: open the file of the new program. RMGRPerm gives the permission to the Resource
        ; Manager, because _OpenResFile has no parameter for it.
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
        ; table.
        MOVEQ     #0,D0
        BSR.W     LoadCode
        BEQ.W     BadOpen                       ; the file has no CODE 0, or it did not load
        MOVE.L    A0,SaveSegHandle              ; VSEGSTACK releases it
        MOVEA.L   (A0),A0                       ; A0 = the data of CODE 0, for VSEGSTACK
        ; Step 7: the alternate buffers for the sound and the screen. The Mac II has none in its RAM,
        ; but the code is as in the SE: the stack starts below their places.
        TST.W     CurPageOption
        BEQ.S     LAUNCH.SetA5                  ; no
        BPL.W     SoundPage2                    ; only the sound buffer
        MOVE.L    MemTop,D0                     ; the screen buffer also: $D900 bytes below the end of the memory
        SUBI.L    #$D900,D0
SetNewStack:
        CMP.L     SP,D0
        BGE.S     LAUNCH.SetA5                  ; the stack is below the buffer
        MOVEA.L   D0,SP
LAUNCH.SetA5:
        MOVEA.L   JSegStack,A3                  ; a vector: a patch can change the stack before the program gets it
        JMP       (A3)

;---------------------------------------------------------------------------------------------------
; VSEGSTACK                                                                                 $00D580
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
; Out:   the routine does not return. For the program: A5 and SP. VLAUNCHINIT sets D0-D7 and A0-A2
; Uses:  all registers
; Apple: Toolbox/SegmentLoader/SegmentLoader.a:671-716
;---------------------------------------------------------------------------------------------------
VSEGSTACK:
        SUBA.L    (A0)+,SP
        MOVE.L    SP,D0                         ; make A5 a multiple of 4. The 68020 reads a long at such an address in one access to RAM
        ANDI.W    #$FFFC,D0                     ; the 2 low bits
        MOVEA.L   D0,SP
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
        MOVEA.L   JLaunchInit,A0                ; the address of VLAUNCHINIT (trap $A0BC), or of a patch
        JSR       (A0)
        JSR       (A3)                          ; call the program. If it returns, ExitToShell comes next

;---------------------------------------------------------------------------------------------------
; ExitToShell                                                                               $00D5CE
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
; VLAUNCHINIT                                                                               $00D604
;
; Sets the registers for a new program, immediately before its first instruction. The Segment Loader
; calls it through the vector JLaunchInit.
;
; Address 0 gets an address in the ROM. If a program has a NIL handle by error, the handle then
; points to the ROM, and a write through it changes nothing.
;
; In:    A5    the A5 of the program
; Out:   D0-D7 = 0. A0-A2 and the long at address 0 = ROMBase + $10000
;        (A5)  0: the pointer to the QuickDraw globals has no value before _InitGraf
; Uses:  D0-D7, A0-A2, and all registers of the 68881
; Apple: Toolbox/SegmentLoader/SegmentLoader.a:776-809
;---------------------------------------------------------------------------------------------------
VLAUNCHINIT:
        ; BTST uses bits 0 to 7 of a byte, thus bit 12 is bit 4 of the first byte. This is bit 12 of
        ; the word HWCfgFlags.
        BTST      #hwCbFPU,HWCfgFlags           ; is there a 68881?
        BEQ.S     VLAUNCHINIT.registers         ; no
        CLR.L     -(SP)                         ; a state frame with the version 0 (a null frame)
        FRESTORE  (SP)+                         ; it resets the 68881: its registers get their initial values
VLAUNCHINIT.registers:
        MOVEQ     #0,D7
        MOVEQ     #0,D6
        MOVEQ     #0,D5
        MOVEQ     #0,D4
        MOVEQ     #0,D3
        MOVEQ     #0,D2
        MOVEQ     #0,D1
        MOVEQ     #0,D0
        MOVEA.L   ROMBase,A2                    ; A2 = an address in the ROM
        ADDA.L    #$10000,A2
        MOVEA.L   A2,A1
        MOVEA.L   A2,A0
        MOVE.L    A2,$0000
        CLR.L     (A5)
        RTS

;---------------------------------------------------------------------------------------------------
; GetAppParms                                                                               $00D636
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
; InstallRDrivers                                                                           $00D652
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
        MOVEQ     #$33,D0                       ; 52 bytes, the size of a DCE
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
