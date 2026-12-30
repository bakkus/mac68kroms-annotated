; MYBOOT.s
; BootMe: boots the system from a disk
; $003060-$003494
;
; The start of FindStartupDevice.s also tells about this file.
;
; FAULTS. BootMe has faults, and LoadBelowBufPtrCommon has a fault.

;---------------------------------------------------------------------------------------------------
; BootMe                                                                                    $003060
;
; Boots the system from a disk. The boot blocks of the disk contain the names of all files and the
; sizes of all tables. This code has no constants for them. After an error it ejects the disk and
; goes back to BootRetry. At the end it starts the startup application or the Finder.
;
; Map:   BOOTME and MYBOOT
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
;---------------------------------------------------------------------------------------------------
BootMe:
MYBOOT:
        BSR.W     FindStartupDevice             ; waits for a disk with boot blocks, and reads them
        ; The driver of a SCSI disk can divide the heap into a system heap and an application heap,
        ; with _SetApplBase. From here there is one heap again (Apple: StartBoot.a:171, 304).
        MOVEA.L   SysZone,A0
        MOVE.L    A0,TheZone
        MOVE.L    A0,ApplZone                   ; the application heap is the system heap
        MOVE.L    (A0),HeapEnd
        ; Step 1: the boot blocks can contain code. The first mark for this is version $44. The
        ;         newer mark is bits 7 and 6 of the version.
        MOVE.B    bbVersion(A6),D1
        CMPI.B    #bbOldExecVers,D1
        BEQ.S     BootMe.ExecBB
        ANDI.B    #$C0,D1
        CMPI.B    #$C0,D1
        BNE.S     BootMe.NoExec                 ; no code
BootMe.ExecBB:
        JSR       bbEntry(A6)
        ; Step 2: the event queue and the file system. The boot blocks give the number of events and
        ;         of open files.
BootMe.NoExec:
        MOVE.W    bbCntEvts(A6),D0
        _InitEvents
        MOVE.W    bbCntFCBs(A6),D0
        _InitFS
        ; Step 3: mount the startup volume.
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
        BSR.W     SetBootFolder                 ; the folder of the System file is the default folder
BootMe.noFolders:
        LEA       SysResName,A1
        LEA       bbSysName(A6),A0              ; the name of the System file, 16 bytes
        MOVEQ     #$10,D0
        _BlockMove
        ; Step 4: open the System file.
        SUBQ.W    #2,SP                         ; space for the result
        CLR.L     ResErrProc
        _InitResources
        TST.W     (SP)+
        BPL.S     BootMe.haveSystem             ; the file number is not negative: open
        LEA       MyIOPBA6(A6),A0               ; no System file: release the volume
        CLR.L     ioNamePtr(A0)
        _UnmountVol
        JMP       BootMe.ReBoot(PC)
        ; Step 5: the alerts and the startup screen. The resource 'DSAT' 0 has the alerts of the
        ;         start.
BootMe.haveSystem:
        MOVEQ     #0,D0                         ; ID 0
        BSR.W     LoadDSAT
        MOVE.L    D0,D5                         ; D5 = the table, for step 7
        BNE.S     BootMe.haveTable              ; found
        MOVEQ     #0,D7                         ; it has no effect: each path below writes D7 again
        BRA.S     BootMe.welcome
BootMe.haveTable:
        MOVEA.L   D5,A0
        MOVE.L    (A0),DSAlertTab               ; the address of the table
BootMe.welcome:
        _InitFonts
        ; The file StartupScreen can have a picture, the resource 'PICT' 0.
        CLR.W     -(SP)                         ; space for the result
        PEA       bbScreenName(A6)              ; the name of the file, from the boot blocks
        _OpenResFile
        MOVE.W    (SP)+,D3                      ; D3 = the number of the open file
        CMPI.W    #-1,D3
        BEQ.S     BootMe.noResourceFork         ; no file, or no resources in it
        CLR.L     -(SP)                         ; space for the result
        CLR.W     -(SP)                         ; ID 0
        _GetPicture
        MOVE.L    (SP)+,D0
        BEQ.S     BootMe.noPICTResource         ; no picture in this file or in the System file
        MOVEA.L   D0,A2                         ; A2 = the handle of the picture
        MOVEA.L   D0,A0
        _HLock
        MOVEA.L   (A0),A0
        MOVE.L    picFrame+bottom(A0),-(SP)     ; a copy of the frame on the stack: right and bottom
        MOVE.L    picFrame+top(A0),-(SP)        ; left and top
        LEA       MyPortA6+portBits(A6),A0
        TST.W     rowBytes(A0)                  ; negative: a color port. Then this place has the handle of its pixel map
        BPL.S     BootMe.haveBounds
        MOVEA.L   (A0),A0
        MOVEA.L   (A0),A0
BootMe.haveBounds:
        PEA       bounds(A0)                    ; the rectangle of the screen
        PEA       4(SP)                         ; the copy of the frame
        BSR.W     centerRect                    ; moves the copy to the middle of the screen
        BSR.W     ERASEMYICON                   ; the Happy Mac
        MOVE.L    A2,-(SP)                      ; arguments: the picture and its rectangle
        PEA       4(SP)
        _DrawPicture
        ADDQ.L    #8,SP                         ; removes the rectangle
        MOVE.W    D3,-(SP)
        _CloseResFile
        SF        D7                            ; D7 = 0 stops the alerts of BootAlert, because they hide the picture
        BRA.S     BootMe.greeting
BootMe.noPICTResource:
        MOVE.W    D3,-(SP)
        _CloseResFile
        ; Without a picture: the file is only a bitmap of 512 by 342 pixels, the screen of the older
        ; machines.
BootMe.noResourceFork:
        LEA       bbScreenName(A6),A1
        MOVEQ     #1,D3                         ; read the file to $800(A6)
        BSR.W     LoadBelowBufPtrCommon
        SNE       D7                            ; D7 = 0 stops the alerts of BootAlert
        BNE.S     BootMe.greeting               ; no such file, or an error
        ; Make a BitMap on the stack, and copy it to the middle of the screen.
        MOVE.L    #$01560200,-(SP)              ; bottom 342, right 512
        CLR.L     -(SP)                         ; top 0, left 0
        MOVE.W    #$40,-(SP)                    ; rowBytes: 64
        PEA       MyScrnImA6(A6)                ; baseAddr
        LEA       portBits+MyPortA6(A6),A2      ; portBits of the port of the boot
        TST.W     rowBytes(A2)                  ; negative: a color port, with the handle of its pixel map here
        BPL.S     BootMe.haveBits
        MOVEA.L   (A2),A2
        MOVEA.L   (A2),A2
BootMe.haveBits:
        MOVE.L    #$1560200,-(SP)               ; a rectangle of 342 by 512 on the stack
        CLR.L     -(SP)
        PEA       bounds(A2)                    ; the rectangle of the screen
        PEA       4(SP)
        BSR.W     centerRect                    ; moves the other rectangle to the middle of the screen
        PEA       8(SP)                         ; the source: the BitMap
        MOVE.L    A2,-(SP)                      ; the destination: the screen
        PEA       $16(SP)                       ; the source rectangle: the bounds of the BitMap
        PEA       $C(SP)                        ; the destination rectangle
        CLR.W     -(SP)                         ; srcCopy
        CLR.L     -(SP)                         ; no mask
        _CopyBits
        ADDA.W    #$16,SP                       ; remove the BitMap and the rectangle
BootMe.greeting:
        TST.B     D7
        BEQ.S     BootMe.welcomeAlert           ; there is a startup screen: ERASEMYICON is not necessary
        BSR.W     ERASEMYICON                   ; the Happy Mac
BootMe.welcomeAlert:
        MOVEQ     #dsGreeting,D0                ; "Welcome to Macintosh"
        BSR.W     BootAlert
        ; Step 6: the debugger, below BufPtr. It can be in 2 files. Without the first file, the code
        ;         ignores the other one.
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
        ; Step 7: code from the System file, and the devices. First the data fork, which is one
        ;         block of code without a name: the patches.
BootMe.systemCode:
        LEA       SysResName,A1
        MOVEQ     #-1,D3                        ; read the file to the system heap
        BSR.W     LoadBelowBufPtrCommon
        BNE.S     BootMe.devices                ; no code
        JSR       (A1)
BootMe.devices:
        BSR.W     InitADBDrvr                   ; the drivers of the ADB devices
        BSR.W     MouseInit                     ; the mouse speed from the parameter RAM
        ; Now the alert table for the time after the start: 'DSAT' 2. The table 0 goes away.
        MOVEQ     #2,D0                         ; ID 2
        BSR.W     LoadDSAT
        BEQ.S     BootMe.releaseDSAT            ; there is no such table: DSAlertTab continues to point to the table 0
        MOVEA.L   D0,A0
        MOVE.L    (A0),DSAlertTab               ; its address
        MOVE.L    A0,-(SP)
        _DetachResource
        ; This releases the table 0. If the System file has no 'DSAT' 2, DSAlertTab points to memory
        ; that can contain other data.
BootMe.releaseDSAT:
        MOVE.L    D5,-(SP)
        _ReleaseResource
        MOVEQ     #$C,D0                        ; the parameters for the next application
        _NewHandle +$0600                       ; SYS and CLEAR
        MOVE.L    A0,AppParmHandle
        ; Enable the track cache of the floppy disk driver (control code 9).
        LEA       MyIOPBA6(A6),A0
        MOVE.W    #-5,ioRefNum(A0)              ; the .Sony driver
        MOVE.W    #9,csCode(A0)
        MOVE.W    #-$FF,csParam(A0)             ; enable the cache, and install it
        _Control
        _InitApplZone                           ; an empty application heap after the system heap
        _RDrvrInstall                           ; repairs the entries of drivers that were in the old application heap
        ; Step 8: the code of the INIT resources 0 to 35. BootTmp8 keeps A5 and A6, thus an INIT can
        ;         change them. It must not change D6, the counter, and A4, the folder for step 10.
        MOVEQ     #0,D6
BootMe.nextINIT:
        MOVEM.L   A5-A6,BootTmp8
        ; Each INIT gets a system heap with 16 KB of free space. If the space is less, the heap
        ; becomes larger, by a number of full KB.
        _FreeMem  +$400                         ; the free space of the system heap
        SUBI.L    #16*1024,D0
        NEG.L     D0
        BLE.S     BootMe.loadINIT               ; there is sufficient space
        ADDI.L    #$3FF,D0                      ; round up to 1024 bytes
        ANDI.L    #$FFFFFC00,D0
        MOVEA.L   SysZone,A0
        MOVEA.L   bkLim(A0),A0                  ; the end of the system heap
        ADDA.L    D0,A0
        _SetApplBase                            ; the application heap starts at the new end
        _InitApplZone
BootMe.loadINIT:
        SUBQ.W    #4,SP
        MOVE.L    #'INIT',-(SP)
        MOVE.W    D6,-(SP)
        _GetResource
        MOVE.L    (SP)+,D7
        BEQ.S     BootMe.afterINIT              ; no INIT with this number
        MOVE.L    D7,-(SP)
        _DetachResource                         ; the code stays after its file closes
        MOVEA.L   D7,A0
        MOVEA.L   (A0),A0
        JSR       (A0)
BootMe.afterINIT:
        MOVEM.L   BootTmp8,A5-A6
        ADDQ.W    #1,D6
        CMPI.W    #36,D6
        BLT.S     BootMe.nextINIT
        PEA       MyPortA6(A6)
        _ClosePort                              ; the GrafPort of the boot
        MOVEQ     #$40,D0                       ; D0 = $400000: the full heap
        SWAP      D0
        _PurgeMem +$400                         ; make free space in the system heap
        ; Step 9: the end of the system heap. Boot blocks of version $14 or less get 96 KB.
        MOVE.L    #$18000,D0
        MOVE.W    bbVersion(A6),D1
        CMPI.W    #bbOldVers,D1
        BLS.S     BootMe.fromStart
        ; New boot blocks (bit 15) can give a relative size (bit 13): a fraction of the RAM below
        ; BufPtr, plus a constant. The code adds it to the current end. The RAM disk above BufPtr
        ; thus does not make the heap larger.
        BTST      #$F,D1
        BEQ.S     BootMe.absolute
        BTST      #$D,D1
        BEQ.S     BootMe.absolute
        SUBQ.W    #4,SP                         ; space for the result
        MOVE.L    BufPtr,-(SP)
        MOVE.L    bbSysHeapFract(A6),-(SP)
        DC.W      $A84A                         ; _FracMul: BufPtr times the fraction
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
        ; The system heap must have 16 KB of free space. If the new end is too low for this, move it
        ; up.
BootMe.limit:
        _FreeMem  +$400                         ; the free space of the system heap now
        SUBI.L    #$4000,D0
        NEG.L     D0
        BPL.S     BootMe.haveMinimum            ; it is less than 16 KB: D0 = the number of bytes to add
        MOVEQ     #0,D0                         ; there is sufficient space
BootMe.haveMinimum:
        MOVEA.L   SysZone,A1
        ADD.L     bkLim(A1),D0                  ; the lowest permitted end
        CMPA.L    D0,A0                         ; is A0, the new end, below the lowest permitted end?
        BCC.S     BootMe.highEnough
        MOVEA.L   D0,A0
BootMe.highEnough:
        MOVEA.L   BufPtr,A1                     ; it must also stay $2000 bytes below BufPtr
        SUBA.W    #$2000,A1
        CMPA.L    A1,A0
        BLS.S     BootMe.setHeap
        MOVEA.L   A1,A0
BootMe.setHeap:
        _SetApplBase                            ; the system heap expands to A0
        _InitApplZone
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
        BSR.W     FindBootFile
        BEQ.S     BootMe.launch                 ; found
        LEA       bbShellName(A6),A3            ; if not, the Finder
        BSR.W     FindBootFile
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
        _Debugger                               ; never here, if the alert works
        ; The boot is not possible. Look for the type of the drive first. A drive with the code 8
        ; has a disk that cannot come out.
BootMe.ReBoot:
        MOVE.W    BootDrive,D3                  ; D3 = the drive
        MOVE.W    BtDskRfn,D1                   ; D1 = its driver
        BSR.S     getDiskInPlace
        CMPI.B    #8,D0                         ; 8 = the disk is fixed
        BEQ.S     BootMe.DisableNextTime
        MOVE.B    D0,-(SP)                      ; keep the code. After an error of the eject it stays on the stack, but BootRetry makes a new stack
        ; Eject the disk, and look for a different one. If the code comes from .noFinder, BootDrive
        ; is a volume or a folder. Then the eject and the bit in BootMask are not for the startup
        ; drive. This occurs only if the alert and `_Debugger` return.
        LEA       MyIOPBA6(A6),A0
        MOVE.W    BtDskRfn,ioRefNum(A0)         ; the driver of the startup disk
        MOVE.W    #ejectCode,csCode(A0)
        MOVE.W    D3,ioDrvNum(A0)
        _Control
        BNE.S     BootMe.DisableNextTime        ; the drive cannot eject
        MOVE.B    (SP)+,D0
        CMPI.B    #8,D0
        BGE.W     BootMe.DisableNextTime        ; 8 or more: a fixed disk
        CMPI.W    #-2,BtDskRfn                  ; the HD20 driver: a hard disk that accepts an eject
        BNE.S     BootMe.retry
        ; A hard disk stays in its drive. Remove the drive from BootMask, or the same boot starts
        ; again without end.
BootMe.DisableNextTime:
        MOVE.W    BootMask,D0
        BCLR      D3,D0
        MOVE.W    D0,BootMask
BootMe.retry:
        BRA.W     BootRetry

;---------------------------------------------------------------------------------------------------
; getDiskInPlace                                                                            $0033B8
;
; Finds a drive in the drive queue and gets the code of its disk. The code is in the 4 bytes of
; flags before the element.
;
; In:    D3.W  drive number
;        D1.W  the reference number of the driver
; Out:   D0.B  the code: 0 = no disk, 1 or 2 = a disk that can come out, 8 = a fixed disk, $48 = the
;              RAM disk. D0.L is 0 if there is no such drive
; Uses:  D0, A0
; Name:  Apple, StartBoot.a:497
;---------------------------------------------------------------------------------------------------
getDiskInPlace:
        LEA       DrvQHdr+qHead,A0
getDiskInPlace.search:
        MOVE.L    (A0),D0                       ; the next element
        BEQ.S     getDiskInPlace.done           ; the end of the queue
        MOVEA.L   D0,A0
        CMP.W     dQDrive(A0),D3
        BNE.S     getDiskInPlace.search
        CMP.W     dQRefNum(A0),D1
        BNE.S     getDiskInPlace.search
        MOVE.B    -3(A0),D0
getDiskInPlace.done:
        RTS

;---------------------------------------------------------------------------------------------------
; BootAlert                                                                                 $0033D4
;
; Shows one of the boot alerts with SysError. It shows no alert when there is a startup screen. A
; System file without the table 'DSAT' 0 does not stop it. Then _SysError shows the Sad Mac.
;
; In:    D0.W  the alert number
;        D7.B  0 = no alerts
; Out:   none
; Uses:  none
; Name:  Apple, Boot3.a:2661
;---------------------------------------------------------------------------------------------------
BootAlert:
        TST.B     D7
        BEQ.S     BootAlert.skip
        _SysError
BootAlert.skip:
        RTS

;---------------------------------------------------------------------------------------------------
; LoadDSAT                                                                                  $0033DC
;
; Loads a table of system alerts, a resource 'DSAT'.
;
; In:    D0.W  the ID: 0 = the alerts of the start, 2 = the alerts for the time after the start
; Out:   D0.L  the handle, or 0. The condition codes agree with it
; Uses:  D0-D2, A0, A1
; Name:  Apple, Boot3.a:1849. There it also sets DSAlertTab
;---------------------------------------------------------------------------------------------------
LoadDSAT:
        CLR.L     -(SP)                         ; space for the result
        MOVE.L    #'DSAT',-(SP)
        MOVE.W    D0,-(SP)                      ; the ID
        _GetResource
        MOVE.L    (SP)+,D0
        RTS

;---------------------------------------------------------------------------------------------------
; FindBootFile                                                                              $0033EC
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
; LoadBelowBufPtr                                                                           $003400
;
; Reads a debugger file to the memory directly below BufPtr. It sets D3 and continues in
; LoadBelowBufPtrCommon.
;
; In:    A1.L  the name
;        A6.L  as in BootMe
; Out:   as LoadBelowBufPtrCommon
; Uses:  D0, D2-D4, D6, A0-A2
; Name:  Apple, Boot3.a:2695
;---------------------------------------------------------------------------------------------------
LoadBelowBufPtr:
        MOVEQ     #0,D3

;---------------------------------------------------------------------------------------------------
; LoadBelowBufPtrCommon                                                                     $003402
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
; SetBootFolder                                                                             $003472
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
