; MYBOOT.s
; BootMe: boots the system from a disk
; $00080A-$000B34
;
; The start of GNEFilter.s also tells about this file.
;
; FAULTS. BootMe has faults, and LoadBelowBufPtrCommon has a fault.

;---------------------------------------------------------------------------------------------------
; BootMe                                                                                    $00080A
;
; Boots the system from a disk. The boot blocks of the disk contain the names of all files and the
; sizes of all tables. This code has no constants for them. After an error it ejects the disk and
; goes back to BootRetry. At the end it starts the startup application or the Finder.
;
; In:    A5.L  the address for the QuickDraw globals
;        A6.L  $400 bytes above SP. The memory around it has these parts:
;              -$400(A6)  SP, also the parameter block for all file calls
;              -$200(A6)  the GrafPort of DrawBeepScreen
;              0(A6)      the boot blocks, 1024 bytes
;              $400(A6)   the buffer for an open file
;              $800(A6)   the image of the startup screen
; Out:   does not return
; Uses:  all
; Apple: OS/StartMgr/StartBoot.a:292-399 (only the first and the last part. The 1994 ROM does the
;        other steps from the disk)
; Map:   MYBOOT and BOOTME
;---------------------------------------------------------------------------------------------------
BootMe:
MYBOOT:
        BSR.W     FindStartupDevice             ; waits for a disk with boot blocks, and reads them
        ; Step 1: the boot blocks can contain code. The first mark for this is version $44. The
        ;         newer mark is bits 7 and 6 of the version.
        MOVE.B    bbVersion(A6),D1
        CMPI.B    #bbOldExecVers,D1
        BEQ.S     BootMe.ExecBB
        ANDI.B    #$C0,D1
        CMPI.B    #$C0,D1
        BNE.S     BootMe.NoExec
BootMe.ExecBB:
        JSR       bbEntry(A6)
        ; Step 2: the end of the system heap. Boot blocks of version $14 or less get 96 KB.
BootMe.NoExec:
        MOVE.L    #$18000,D0
        MOVE.W    bbVersion(A6),D1
        CMPI.W    #bbOldVers,D1
        BLS.S     BootMe.fromStart
        ; New boot blocks (bit 15) can give a relative size (bit 13): a fraction of MemTop, plus a
        ; constant. The code adds it to the current end.
        BTST      #$F,D1
        BEQ.S     BootMe.absolute
        BTST      #$D,D1
        BEQ.S     BootMe.absolute
        SUBQ.W    #4,SP                         ; space for the result
        MOVE.L    MemTop,-(SP)
        MOVE.L    bbSysHeapFract(A6),-(SP)
        DC.W      $A84A                         ; _FracMul: MemTop * the fraction
        MOVE.L    (SP)+,D0
        ADD.L     bbSysHeapExtra(A6),D0
        MOVEA.L   SysZone,A0
        MOVEA.L   bkLim(A0),A0                  ; the current end
        ADDA.L    D0,A0
        BRA.S     BootMe.limit
        ; All other boot blocks give the full size of the heap.
BootMe.absolute:
        MOVE.L    bbSysHeapSize(A6),D0
BootMe.fromStart:
        MOVEA.L   SysZone,A0
        ADDA.L    D0,A0
        ; The heap must stay $2000 bytes below the stack.
BootMe.limit:
        MOVEA.L   SP,A1
        SUBA.W    #$2000,A1
        CMPA.L    A1,A0
        BLS.S     BootMe.setHeap
        MOVEA.L   A1,A0
BootMe.setHeap:
        _SetApplBase                            ; the system heap expands to A0
        MOVE.L    SysZone,TheZone
        ; Step 3: the event queue and the file system. The boot blocks give the number of events and
        ;         of open files.
        MOVE.W    bbCntEvts(A6),D0
        _InitEvents
        MOVE.W    bbCntFCBs(A6),D0
        _InitFS
        ; Step 4: mount the startup volume.
        LEA       MyIOPBA6(A6),A0
        MOVE.W    BootDrive,ioDrvNum(A0)
        _MountVol
        BNE.W     BootMe.ReBoot                 ; eject, and try again
        ; The Finder data of the volume contains 2 folder numbers: the folder of the System file,
        ; and the folder of the startup application.
        CLR.L     ioNamePtr(A0)
        CLR.W     ioVolIndex(A0)
        ; An MFS volume has no folders, but HGetVInfo gives no error for it, and it does not write
        ; ioVFndrInfo. Then the 2 numbers are data that was on the stack before. This has no effect:
        ; OpenWD ignores the number for an MFS volume and gives the volume.
        _HGetVInfo
        BNE.S     BootMe.noFolders              ; an error: no folders
        MOVEA.L   ioVFndrInfo+4(A0),A4          ; the folder of the startup application, for step 10
        MOVE.L    ioVFndrInfo(A0),D0            ; the folder of the System file
        BSR.W     SetBootFolder
BootMe.noFolders:
        LEA       SysResName,A1
        LEA       bbSysName(A6),A0
        MOVEQ     #$10,D0
        _BlockMove
        ; Step 5: the startup screen. The file is only a bitmap of the screen, 512 by 342 pixels.
        LEA       bbScreenName(A6),A1
        MOVEQ     #1,D3                         ; read the file to $800(A6)
        BSR.W     LoadBelowBufPtrCommon
        SNE       D7                            ; D7 = 0 stops the alerts of BootAlert, because they hide the picture
        BNE.S     BootMe.openSystem             ; no such file, or an error
        ; Make a BitMap on the stack, and copy it to the screen.
        MOVE.L    #$01560200,-(SP)              ; bottom 342, right 512
        CLR.L     -(SP)                         ; top 0, left 0
        MOVE.W    ScreenRow,-(SP)               ; rowBytes
        PEA       MyScrnImA6(A6)                ; baseAddr
        LEA       portBits+MyPortA6(A6),A2      ; portBits of the GrafPort
        MOVE.L    SP,-(SP)                      ; from this BitMap
        PEA       (A2)                          ; to the screen
        PEA       $E(SP)                        ; bounds of the first BitMap
        PEA       bounds(A2)                    ; bounds of the screen
        CLR.W     -(SP)                         ; srcCopy
        CLR.L     -(SP)                         ; no mask
        _CopyBits
        ADDA.W    #$E,SP                        ; remove the BitMap
        ; Step 6: open the System file.
BootMe.openSystem:
        SUBQ.W    #2,SP                         ; space for the result
        CLR.L     ResErrProc
        _InitResources
        TST.W     (SP)+
        BPL.S     BootMe.haveSystem             ; the file number is not negative: open
        LEA       MyIOPBA6(A6),A0
        CLR.L     ioNamePtr(A0)
        _UnmountVol
        JMP       BootMe.ReBoot(PC)
        ; Keep the table of the system alerts. SysError uses it for each alert.
BootMe.haveSystem:
        SUBQ.W    #4,SP
        MOVE.L    #'DSAT',-(SP)
        CLR.W     -(SP)
        _GetResource
        MOVE.L    (SP)+,D5
        BNE.S     BootMe.haveTable              ; found
        MOVEQ     #0,D7                         ; no table: no alerts
        BRA.S     BootMe.welcome
BootMe.haveTable:
        MOVEA.L   D5,A0
        MOVE.L    (A0),DSAlertTab
BootMe.welcome:
        _InitFonts
        MOVEQ     #dsGreeting,D0                ; "Welcome to Macintosh"
        BSR.W     BootAlert
        ; Step 7: the memory above BufPtr. A flag in the boot blocks can keep this memory for the
        ;         alternative sound buffer ($600 bytes), or for that and the alternative screen
        ;         buffer (32 KB in all).
        MOVE.L    #$600,D0
        MOVE.W    bbPageFlags(A6),D1
        BEQ.S     BootMe.debugger               ; 0: none of them
        BPL.S     BootMe.takePage2              ; positive: only the sound buffer
        MOVEQ     #1,D0                         ; D0 = $8000 with short instructions
        ROR.W     #1,D0
BootMe.takePage2:
        SUB.L     D0,BufPtr
        ; Step 8: the debugger, below BufPtr. It can be in 2 files. Without the first file, the code
        ;         ignores the other one.
BootMe.debugger:
        SUBI.L    #$400,BufPtr                  ; space for the debugger
        LEA       bbDbg1Name(A6),A1
        BSR.W     LoadBelowBufPtr
        BEQ.S     BootMe.haveDebugger
        ADDI.L    #$400,BufPtr                  ; no debugger: give the space back
        BRA.S     BootMe.systemCode
BootMe.haveDebugger:
        JSR       (A1)                          ; the debugger must move BufPtr below its own code
        MOVEQ     #dsMacsBugInstalled,D0
        BSR.W     BootAlert
        LEA       bbDbg2Name(A6),A1
        BSR.W     LoadBelowBufPtr
        BNE.S     BootMe.systemCode
        JSR       (A1)
        MOVEQ     #dsDisassemblerInstalled,D0
        BSR.W     BootAlert
        ; Step 9: code from the System file. First the data fork, which is one block of code without
        ;         a name.
BootMe.systemCode:
        LEA       SysResName,A1
        MOVEQ     #-1,D3                        ; read the file to the system heap
        BSR.W     LoadBelowBufPtrCommon
        BNE.S     BootMe.devices
        JSR       (A1)
BootMe.devices:
        BSR.W     InitADBDrvr
        BSR.W     MouseInit                     ; the mouse speed from the parameter RAM
        ; This releases the alert table, but DSAlertTab continues to point to it. If SysError uses
        ; it after this, the memory can contain other data.
        MOVE.L    D5,-(SP)
        _ReleaseResource
        MOVEQ     #$C,D0                        ; the parameters for the next application
        _NewHandle +$0600                       ; SYS and CLEAR
        MOVE.L    A0,AppParmHandle
        _InitApplZone
        _RDrvrInstall
        ; The code of the INIT resources 0 to 35. BootTmp8 keeps A5 and A6, thus an INIT can change
        ; them. It must not change D6, the counter, and A4, the folder for step 10.
        MOVEQ     #0,D6
BootMe.nextINIT:
        MOVEM.L   A5-A6,BootTmp8
        SUBQ.W    #4,SP
        MOVE.L    #'INIT',-(SP)
        MOVE.W    D6,-(SP)
        _GetResource
        MOVE.L    (SP)+,D7
        BEQ.S     BootMe.afterINIT              ; no INIT with this number
        MOVE.L    D7,-(SP)
        _DetachResource                         ; the code stays after its file closes
        MOVEA.L   D7,A0
        MOVE.L    (A0),D0
        AND.L     Lo3Bytes,D0                   ; remove the flags from the address
        MOVEA.L   D0,A0
        JSR       (A0)
BootMe.afterINIT:
        MOVEM.L   BootTmp8,A5-A6
        ADDQ.W    #1,D6
        CMPI.W    #36,D6
        BLT.S     BootMe.nextINIT
        PEA       MyPortA6(A6)
        _ClosePort                              ; the GrafPort of the boot
        MOVEQ     #2,D0                         ; D0 = $20000, 128 KB
        SWAP      D0
        _PurgeMem +$0400                        ; SYS: make free space in the system heap
        ; Enable the track cache of the floppy disk driver (control code 9).
        LEA       MyIOPBA6(A6),A0
        ; This instruction uses SP, and the others use A0. SP and A0 are equal here only if all code
        ; from the disk kept SP correct.
        MOVE.W    #-5,ioRefNum(SP)              ; the .Sony driver
        MOVE.W    #9,csCode(A0)
        MOVE.W    #$FF01,csParam(A0)            ; enable the cache, and install it
        _Control
        ; Step 10: start the first application. The names of the clipboard file and of the Finder
        ;          come from the boot blocks.
        LEA       bbScrapName(A6),A0
        LEA       ScrapTag,A1
        MOVE.L    A1,ScrapName
        MOVEQ     #$10,D0
        _BlockMove
        LEA       bbShellName(A6),A0
        LEA       FinderName,A1
        MOVEQ     #$10,D0
        _BlockMove
        CLR.W     CurApRefNum                   ; no application is open
        LEA       MyIOPBA6(A6),A0
        CLR.L     ioNamePtr(A0)
        _GetVol
        MOVE.W    ioVRefNum(A0),BootDrive       ; from here BootDrive is a volume or a folder, not a drive
        MOVE.L    A4,D0                         ; the folder of the startup application
        BSR.W     SetBootFolder
        LEA       bbHelloName(A6),A3
        BSR.S     FindBootFile
        BEQ.S     BootMe.launch                 ; found
        LEA       bbShellName(A6),A3            ; if not, the Finder
        BSR.S     FindBootFile
        BNE.S     BootMe.noFinder
        ; Put the parameters for Launch on the stack: the address of the name, and zeros for all
        ; others.
BootMe.launch:
        CLR.W     -(SP)
        CLR.L     -(SP)
        MOVE.L    A3,-(SP)
        MOVEA.L   SP,A0
        _Launch
BootMe.noFinder:
        MOVEQ     #dsFinderErr,D0
        _SysError
        _Debugger
        ; The boot is not possible. Eject the disk, and look for a different one. If the code comes
        ; from .noFinder, BootDrive is a volume or a folder and not a drive. Then the eject and the
        ; bit in BootMask are not for the startup drive. This occurs only if _SysError and _Debugger
        ; return.
BootMe.ReBoot:
        LEA       MyIOPBA6(A6),A0
        MOVE.W    BtDskRfn,ioRefNum(A0)         ; the driver of the startup disk
        MOVE.W    #ejectCode,csCode(A0)
        MOVE.W    BootDrive,D3
        MOVE.W    D3,ioDrvNum(A0)
        _Control
        BNE.S     BootMe.DisableNextTime        ; the drive cannot eject
        CMPI.W    #-2,BtDskRfn                  ; the HD20 driver: a hard disk that accepts an eject
        BNE.S     BootMe.retry
        ; A hard disk stays in its drive. Remove the drive from BootMask, or the same boot starts
        ; again without end.
BootMe.DisableNextTime:
        MOVE.W    BootMask,D0                   ; do not start from this drive again
        BCLR      D3,D0
        MOVE.W    D0,BootMask
BootMe.retry:
        BRA.W     BootRetry

;---------------------------------------------------------------------------------------------------
; BootAlert                                                                                 $000A84
;
; Shows one of the boot alerts with SysError. It shows no alert when there is a startup screen, or
; when there is no alert table.
;
; In:    D0.W  the alert number
;        D7.B  0 = no alerts
; Out:   none
; Uses:  none
; Name:  Apple, Boot3.a:2661
;---------------------------------------------------------------------------------------------------
BootAlert:
        TST.B     D7
        BEQ.S     BootAlert.exit
        _SysError
BootAlert.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; FindBootFile                                                                              $000A8C
;
; Looks for a file in the current folder.
;
; In:    A3.L  the name
;        A6.L  as in BootMe
; Out:   Z     set: the file is there
;        D0.W  the result of GetFileInfo
; Uses:  D0, A0, and what the routines in FSQueueHook and DskSwtchHook change
; Name:  ours
;---------------------------------------------------------------------------------------------------
FindBootFile:
        LEA       MyIOPBA6(A6),A0
        CLR.W     ioVRefNum(A0)                 ; the default volume
        CLR.L     ioFileType(A0)                ; ioVersNum has this offset too. It also clears ioFDirIndex: look for the name
        MOVE.L    A3,ioNamePtr(A0)
        _GetFileInfo
        RTS

;---------------------------------------------------------------------------------------------------
; LoadBelowBufPtr                                                                           $000AA0
;
; Reads a debugger file to the memory directly below BufPtr. It sets D3 and continues in
; LoadBelowBufPtrCommon.
;
; In:    A1.L  the name
;        A6.L  as in BootMe
; Out:   as LoadBelowBufPtrCommon
; Uses:  D0, D2-D4, D6, A0-A2
; Name:  Apple, Boot3.a:2695
;
;---------------------------------------------------------------------------------------------------
LoadBelowBufPtr:
        MOVEQ     #0,D3

;---------------------------------------------------------------------------------------------------
; LoadBelowBufPtrCommon                                                                     $000AA2
;
; Reads the data fork of a file for the boot. D3 selects the memory for it. If the file contains
; code, the routine ignores its first 512 bytes. The cause is the Lisa Workshop, the system that
; Apple used before (MPW 2.0 Reference, page 11-3, about MacsBug). It reads all bytes of a startup
; screen.
;
; In:    A1.L  the name
;        A6.L  as in BootMe
;        D3.W  0 = to the memory directly below BufPtr
;              positive = all bytes to $800(A6)
;              negative = to a new block in the system heap
; Out:   Z     set: good
;        D0.W  0, -1 for a file error, or the error of NewPtr. If D3 is negative, a
;              read error gives 0 and sets Z
;        A1.L  the address of the data
; Uses:  D0, D2, D4, D6, A0-A2
; Name:  Apple, Boot3.a:2698
;---------------------------------------------------------------------------------------------------
LoadBelowBufPtrCommon:
        LEA       MyIOPBA6(A6),A0
        MOVEQ     #-1,D2                        ; the result, if an error occurs
        ; Fill the parameter block from ioNamePtr up.
        LEA       ioNamePtr(A0),A2
        MOVE.L    A1,(A2)+
        CLR.L     (A2)+                         ; ioVRefNum and ioRefNum: the default folder
        CLR.B     (A2)+                         ; ioVersNum
        MOVE.B    #fsRdPerm,(A2)+               ; ioPermssn
        PEA       MyOwnBufA6(A6)                ; the file buffer. With it, Open does not use the heap
        MOVE.L    (SP)+,(A2)
        _Open
        BNE.S     LoadBelowBufPtrCommon.fail    ; no such file, or an error
        _GetEOF
        BNE.S     LoadBelowBufPtrCommon.close
        MOVE.L    (A2)+,D4                      ; A2 is at ioLEOF, the same field as the file buffer
        MOVEQ     #2,D6                         ; D6 = 512 with short instructions
        ASL.W     #8,D6
        SUB.L     D6,D4                         ; the length without the first 512 bytes
        TST.W     D3
        BMI.S     LoadBelowBufPtrCommon.toHeap
        BNE.S     LoadBelowBufPtrCommon.toScreenBuffer
        MOVEA.L   BufPtr,A1                     ; A1 = BufPtr - the length
        SUBA.L    D4,A1
LoadBelowBufPtrCommon.read:
        LEA       MyIOPBA6(A6),A0
        LEA       ioBuffer(A0),A2
        MOVE.L    A1,(A2)+
        MOVE.L    D4,(A2)+                      ; ioReqCount
        ADDQ.W    #4,A2                         ; ignore ioActCount
        MOVE.W    #fsFromStart,(A2)+            ; ioPosMode
        MOVE.L    D6,(A2)                       ; ioPosOffset
        _Read
        BNE.S     LoadBelowBufPtrCommon.close
        MOVEQ     #0,D2                         ; good
LoadBelowBufPtrCommon.close:
        LEA       MyIOPBA6(A6),A0
        _Close
LoadBelowBufPtrCommon.fail:
        MOVE.W    D2,D0                         ; also sets the flags
        RTS
        ; The startup screen: put the 512 bytes back, and read from 0.
LoadBelowBufPtrCommon.toScreenBuffer:
        LEA       MyScrnImA6(A6),A1
        ADD.L     D6,D4
        MOVEQ     #0,D6
        BRA.S     LoadBelowBufPtrCommon.read
        ; The System file: make a block of the correct length.
LoadBelowBufPtrCommon.toHeap:
        MOVE.L    D4,D0
        _NewPtrSys
        MOVE.W    D0,D2                         ; 0, or the error. A read error then also gives 0
        BNE.S     LoadBelowBufPtrCommon.close
        MOVEA.L   A0,A1
        BRA.S     LoadBelowBufPtrCommon.read

;---------------------------------------------------------------------------------------------------
; SetBootFolder                                                                             $000B12
;
; Makes a folder the default folder. It opens a working directory for the folder, with the name of
; the Finder ('ERIK') as its owner. Without a folder it has no effect.
;
; In:    D0.L  the number of the folder, or 0
;        A6.L  as in BootMe, with the volume in ioVRefNum of the parameter block
; Out:   none
; Uses:  D0, A0
; Name:  ours. FindBlessedFolder of Apple (Boot1.a:294) ends with the same calls
;---------------------------------------------------------------------------------------------------
SetBootFolder:
        TST.L     D0
        BEQ.S     SetBootFolder.exit
        LEA       MyIOPBA6(A6),A0
        MOVE.L    D0,ioWDDirID(A0)
        CLR.L     ioNamePtr(A0)
        MOVE.L    #'ERIK',ioWDProcID(A0)
        MOVEQ     #1,D0                         ; selector 1: OpenWD
        _HFSDispatch
        BNE.S     SetBootFolder.exit
        _SetVol
SetBootFolder.exit:
        RTS
