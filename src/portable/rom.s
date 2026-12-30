; The ROM of the Macintosh Portable (1989), 256K, checksum $96CA3846. This file includes all modules
; in address order, with the offset of each. The ROM is at $900000 when the Portable runs.
;
; WHERE TO START. The start of a file with a * is about a full group of modules.
;
;     from power-on to the disk     MYROM.s *, and then the modules in its list
;     how a call gets to the ROM    DISPATCHER.s, DSPTABLE.s
;     memory                        HEAP.s
;     interrupts                    IntHnd.s
;     battery, sleep, idle speed    POWERMNGR.s, IdleMind.s
;     the machine and its parts     _FC2X.s for Gestalt, SYSENVIRONS.s
;     drivers                       IOCORE.s, _DRVR_4_.Sony.s, _SERD_0_.s,
;                                   _DRVR_3_.Sound.s, _DRVR_48_.EDisk.s
;     files                         TURBOFS.s *, and then the modules in its table
;     SCSI disks                    SCSIBoots.s, SCSISTUFF.s
;     keys and mouse                KBDMNGR.s, _KCHR_0_.s, EVENTS.s,
;                                   CRSRCORE.s
;     windows, menus, controls      MISCMGR.s *, and then the modules in its 2 tables
;     messages of programs          GetPID.s
;     resources                     RMGR.s, ResourceMap.s
;     the start of a program        LOADER.s
;     drawing                       InitCursor.s *, and then the modules in its list
;     pictures with color           GetUByte.s
;     text                          StdText.s, DrText.s, FontManager.s,
;                                   TEXTEDIT.s
;     scripts, dates, numbers       CODEENTRY.s, VALIDDATE.s, STYLEDLINEBREAK.s,
;                                   CHARCOMP.s
;     sound                         CallPascal.s, _DRVR_3_.Sound.s, SystemBeep.s
;     AppleTalk                     _DRVR_9_.MPP.s, _DRVR_10_.ATP.s, _DRVR_40_.XPP.s
;     floating-point numbers        _PACK_4_.s, _PACK_5_.s, _PACK_7_.s, and
;                                   BYTES.s for fixed-point numbers
;     clock, parameter RAM          CLOCK.s
;     errors                        SysErrInit.s, CritErr.s
;
; THE FILES. Each file is a module of Apple's map of this ROM, and has its name. A file of `se800k/`
; or `macii2/` has the same code in the SE or in the Mac II. Apple's map ends before the resources.
; Their files have names in the form of the maps of the other ROMs. Above each group, the list below
; has its subject.
;
; HOW TO READ THE SOURCE. `src/se800k/rom.s` tells about the syntax and the descriptions. This ROM
; also has code for a 68020, which the Portable does not use. `src/macii2/rom.s` tells about the
; addresses in it.
;
; ADDRESSES. The comments of a file have no ROM address if it is at another address in another ROM.
; After the assembler wrote the file .o, this gives the address of each label in this ROM:
;
;     m68k-linux-gnu-nm -n portable.o

        INCLUDE   include/apple.inc
        INCLUDE   include/ours.inc
        INCLUDE   include/lowmem.inc
        INCLUDE   include/traps.inc
        INCLUDE   portable/Values.inc

        INCLUDE   portable/SonyVars.inc

        INCLUDE   portable/MYROM.s               ; $000000 ROM header, and the start up to BootRetry (OS/StartMgr/StartInit.a)

; Start-up: chips, RAM, low memory, managers, screen, cursor (OS/StartMgr/StartInit.a)
        INCLUDE   se800k/JmpTblInit.s            ; $000224 Fills a table of addresses in RAM from a table of 16-bit offsets in ROM
        INCLUDE   se800k/FillWithOnes.s          ; $000234 Fills memory with $FF. StartInit1 uses it for the low-memory variables
        INCLUDE   se800k/CompBootStack.s         ; $000244 Gives the address of the stack during the boot
        INCLUDE   se800k/SetUpSysAppZone.s       ; $000252 Makes the first heap
        INCLUDE   portable/DrawBeepScreen.s      ; $000290 Draws the arrow and the gray screen of the boot
        INCLUDE   portable/INITSHUTDOWNMGR.s     ; $00031C Starts the Shutdown Manager with its selector 0, which makes its queue
        INCLUDE   portable/INITPMGRVARS.s        ; $000322 Makes the variables of the Power Manager, and connects the interrupt of the power chip
        INCLUDE   portable/InitADBVars.s         ; $000416 Makes the variables of the ADB Manager, and puts the addresses of 2 of its routines into low memory
        INCLUDE   portable/InitHiMemGlobals.s    ; $000440 Divides the top of the RAM for programs
        INCLUDE   portable/InitGlobalVars.s      ; $000460 Gives the low-memory variables their initial values
        INCLUDE   portable/SWITCHGOODIES.s       ; $000524 The list for Switcher, and InitSwitcherTable, which copies it to RAM
        INCLUDE   se800k/GetPRAM.s               ; $000574 Reads the parameter RAM, and gets the times for the keys, the mouse button and the caret
        INCLUDE   portable/WhichCPU.s            ; $0005B2 Finds the type of the processor
        INCLUDE   portable/WHICHBOARD.s          ; $0005F0 Puts the type of the machine into the high word of D7
        INCLUDE   portable/SetUpTimeK.s          ; $00060C Measures the speed of the machine
        INCLUDE   se800k/InitSCSIGlobals.s       ; $000718 Puts the addresses of the SCSI chip into low memory
        INCLUDE   se800k/InitSCSI.s              ; $000732 Clears the control registers of the SCSI chip
        INCLUDE   se800k/InitIWMGlobals.s        ; $00074A Puts the address of the floppy disk chip into low memory
        INCLUDE   portable/InitIWM.s             ; $000754 Sets the mode of the disk chip
        INCLUDE   se800k/InitVIAGlobals.s        ; $000794 Puts the address of the VIA into low memory
        INCLUDE   portable/InitVIA.s             ; $00079E Prepares the VIA, and disables all interrupts of the chip
        INCLUDE   portable/VIATimerEnables.s     ; $0007C0 Enables the 2 interrupts of the VIA that count time
        INCLUDE   se800k/InitSCCGlobals.s        ; $0007D4 Puts the addresses of the serial chip (SCC) into low memory
        INCLUDE   portable/GARY.s                ; $0007EA The table for InitSCC, and InitSCC, which resets the serial chip (SCC)
        INCLUDE   se800k/WriteSCC.s              ; $000826 Writes a table of bytes to the control register of one SCC channel
        INCLUDE   portable/InitVidGlobals.s      ; $000836 Writes the address and the size of the screen into low memory
        INCLUDE   se800k/InitCrsrVars.s          ; $00087A Clears the low-memory variables of the cursor, from $0800 to $08F1
        INCLUDE   portable/InitCrsrMgr.s         ; $00088A Starts the cursor

; Set-up of drivers, memory and resources at start-up (OS/StartMgr/StartInit.a)
        INCLUDE   portable/InitIOMgr.s           ; $000902 Starts the Device Manager
        INCLUDE   se800k/InitMemMgr.s            ; $000970 Sets the constants of the Memory Manager
        INCLUDE   se800k/InitRSRCMgr.s           ; $00098E Starts the Resource Manager with the map of the ROM
        INCLUDE   portable/INITDTQUEUE.s         ; $00099E Makes an empty queue for the Deferred Task Manager
        INCLUDE   portable/GOOFYDOEJECT.s        ; $0009B0 A jump to DoEject

; The power-on tests and the Test Manager (OS/StartMgr/USTStartUp.a, USTTestMgr.a)
        INCLUDE   portable/STARTTEST.s           ; $0009BA The exception vectors of the tests, and StartTest1, which does the power-on tests (OS/StartMgr/USTStartUp.a)
        INCLUDE   portable/POSTPROC.s            ; $000E88 RamTest, the end of the power-on tests, and what comes after an error
        INCLUDE   portable/TMPROC.s              ; $000FB0 The Test Manager (OS/StartMgr/USTTestMgr.a)

; Tests of ROM, RAM, screen, SCC, VIA, SCSI and sound chip
        INCLUDE   portable/CRITPROC.s            ; $001CD6 Tests of the data bus, the ROM and the RAM
        INCLUDE   portable/NONCRITPROC.s         ; $002068 Tests of the screen memory, the address map, the SCC, the VIA, the SCSI chip and the sound chip

; Search for a startup disk, disk icons, and the boot (OS/StartMgr/StartSearch.a, StartBoot.a)
        INCLUDE   portable/FindStartupDevice.s   ; $0027E2 Finds the startup disk and reads its boot blocks
        INCLUDE   se800k/GetDefaultStartup.s     ; $002876 The trap _GetDefaultStartup: reads the default startup disk from the parameter RAM
        INCLUDE   se800k/SetDefaultStartup.s     ; $002880 The trap _SetDefaultStartup: writes the default startup disk to the parameter RAM
        INCLUDE   portable/InternalWait.s        ; $00288A The trap _InternalWait
        INCLUDE   se800k/EmbarkOnSearch.s        ; $0028B2 Sets the registers for the search in FindStartupDevice
        INCLUDE   portable/WaitForInternal.s     ; $0028D2 Waits for the internal hard disk
        INCLUDE   portable/LoadDrivers.s         ; $00295E Loads the drivers from the SCSI disks
        INCLUDE   se800k/PlanStrategy.s          ; $002986 Accepts more drives after the first search
        INCLUDE   se800k/FindNextCandidate.s     ; $002992 Finds the next drive that the search can use
        INCLUDE   se800k/NextDQEntry.s           ; $0029A6 Goes to the next element of the drive queue
        INCLUDE   se800k/SelectDevice.s          ; $0029B6 Makes a drive the startup drive
        INCLUDE   se800k/CheckMouseEject.s       ; $0029D4 Ejects the disk if the mouse button is down
        INCLUDE   se800k/GetStartupInfo.s        ; $0029E0 Reads the boot blocks of a disk, and examines their signature
        INCLUDE   se800k/ReactToFailure.s        ; $002A00 Selects what to do with a drive that has no good boot blocks
        INCLUDE   se800k/VisualUpdate.s          ; $002A1C Changes the disk icon in the center of the screen. EnableXFlash tells it to show the X (not in Apple's map)
        INCLUDE   se800k/ShowSuccess.s           ; $002A5E Draws the Happy Mac, after the search finds a good disk
        INCLUDE   se800k/EjectMe.s               ; $002A72 Ejects the disk of the drive in the parameter block
        INCLUDE   se800k/IsReject.s              ; $002A80 Looks in BootMask for a drive that is not permitted
        INCLUDE   se800k/IsItFlopOrDef.s         ; $002A92 The test for the first search, if there is a default startup disk
        INCLUDE   se800k/IsItFloppy.s            ; $002AA6 Examines if a drive is a floppy drive
        INCLUDE   se800k/IsItAnything.s          ; $002AAE The test that accepts each drive
        INCLUDE   macii2/NeverAgain.s            ; $002AB2 Removes a drive from the search: it clears the bit of the drive in BootMask
        INCLUDE   portable/InBootMask.s          ; $002AC8 Tests if a drive has a bit in the boot mask
        INCLUDE   se800k/ShowDeviceFail.s        ; $002ADA Tells VisualUpdate to show the X, if the bad drive is a floppy drive
        INCLUDE   macii2/HappyMac.s              ; $002AE6 Draws one of the 4 icons of the start in the middle of the screen (not in Apple's map)
        INCLUDE   macii2/ERASEMYICON.s           ; $002B0C Fills the place of the icon in the middle of the screen with the gray of the desktop
        INCLUDE   macii2/PLOTMYICON.s            ; $002B26 Draws an icon in the middle of the main screen
        INCLUDE   macii2/PLOTICNN.s              ; $002B3C Draws an icon with its mask into a rectangle of the current port
        INCLUDE   macii2/PSHICNRECT.s            ; $002B8C Puts a rectangle of 32 x 32 pixels in the middle of the main screen on the stack
        INCLUDE   macii2/HAPPYICON.s             ; $002BB0 The picture of the Happy Mac, and the disk icons (not in Apple's map)
        INCLUDE   portable/IGETTIMEOUT.s         ; $002FB0 Selector 0 of _InternalWait
        INCLUDE   portable/ISETTIMEOUT.s         ; $002FBA Selector 1 of _InternalWait
        INCLUDE   portable/IGETWAITFLAGS.s       ; $002FD6 Selector 2 of _InternalWait
        INCLUDE   portable/ISETWAITFLAGS.s       ; $002FE0 Selector 3 of _InternalWait
        INCLUDE   portable/IDISABLEDYNWAIT.s     ; $002FF6 Selector 4 of _InternalWait
        INCLUDE   portable/IENABLEDYNWAIT.s      ; $003008 Selector 5 of _InternalWait
        INCLUDE   portable/IDISABLEPERMWAIT.s    ; $00301A Selector 6 of _InternalWait
        INCLUDE   portable/IENABLEPERMWAIT.s     ; $00302C Selector 7 of _InternalWait
        INCLUDE   se800k/GetRawTimeOut.s         ; $00303E Reads the byte with the time and the wait flags from the parameter RAM
        INCLUDE   se800k/SetRawTimeOut.s         ; $003050 Writes the byte with the time and the wait flags to the parameter RAM
        INCLUDE   portable/MYBOOT.s              ; $003060 BootMe: boots the system from a disk
        INCLUDE   macii2/centerRect.s            ; $003494 Moves a rectangle to the middle of another one
        INCLUDE   portable/MouseInit.s           ; $0034C6 Sets the speed of the mouse
        INCLUDE   se800k/InitEvents.s            ; $003510 Makes the event queue

        INCLUDE   portable/CritErr.s             ; $00353A Critical error screen (OS/StartMgr/StartFail.a) (not in Apple's map)

; Exception vectors and the system error handler (OS/StartMgr/StartErr.a, StartAlert.a)
        INCLUDE   portable/SysErrInit.s          ; $00371E Puts the ROM's exception handlers into vectors 2-63
        INCLUDE   macii2/Debugger.s              ; $00375E A routine for the trap _Debugger, and DebugProlog
        INCLUDE   macii2/ToDeepShit.s            ; $0037B0 The CPU exceptions that have no other handler come here from the table GenExcps
        INCLUDE   se800k/GenExcps.s              ; $0037F2 The entry points of the exception vectors, one BSR for each error
        INCLUDE   portable/SystemError.s         ; $00380C The trap _SysError
        INCLUDE   portable/AllocFakeRgns.s       ; $00386C The box of a system error: DSErrorHandler with its routines, and MicroBug (not in Apple's map)

        INCLUDE   portable/SIZEMEMORY.s          ; $003EA6 Size of the RAM (OS/StartMgr/SizeMem.a) (not in Apple's map)
        INCLUDE   portable/POWERMNGR.s           ; $004014 Power Manager: the power chip, battery, idle, sleep and wake-up (OS/PowerMgr/PowerMgr.a)
        INCLUDE   portable/SystemBeep.s          ; $004A18 _SysBeep and the sounds of the start-up (not in Apple's map)
        INCLUDE   portable/CACHEPROC.s           ; $004C48 The trap $A074: calls for the disk cache (OS/HFS/Cache/CacheControl.a)
        INCLUDE   portable/QSTUFF.s              ; $004D3E The traps _Enqueue and _Dequeue, and InitQueue (OS/Queue.a)
        INCLUDE   portable/DISPATCHER.s          ; $004DB6 A-trap dispatcher (OS/TrapDispatcher/Dispatch.a)

; Interrupt handlers, deferred tasks and VBL tasks (OS/InterruptHandlers.a, VerticalRetraceMgr.a)
        INCLUDE   portable/IntHnd.s              ; $004FC6 Interrupt handlers, and the trap _DebugUtil (OS/InterruptHandlers.a)
        INCLUDE   portable/DTCORE.s              ; $00528A The trap _DTInstall, and VDISPTCH, which does the tasks in the queue DTQueue
        INCLUDE   portable/VBLCORE.s             ; $0052E4 The traps _VInstall and _VRemove, and the 60 Hz interrupt (OS/VerticalRetraceMgr.a)

        INCLUDE   portable/KBDMNGR.s             ; $0053B8 Apple Desktop Bus Manager, keyboard and mouse (OS/ADBMgr/ADBMgr.a)
        INCLUDE   portable/TIMEMGR.s             ; $005EC2 Time Manager (OS/TimeMgr/TimeMgr.a)
        INCLUDE   portable/CLOCK.s               ; $0061AE Clock and parameter RAM (OS/Clock.a)
        INCLUDE   portable/EVENTS.s              ; $0063A2 Operating System Event Manager (OS/OSEventMgr.a)
        INCLUDE   portable/IOCORE.s              ; $00651E Device Manager (OS/DeviceMgr.a)
        INCLUDE   portable/SCSISTUFF.s           ; $006A96 SCSI Manager (OS/SCSIMgr/SCSIMgrOld.a)
        INCLUDE   portable/SCSIBoots.s           ; $007316 Start-up from SCSI disks (OS/SCSIMgr/SCSIBoot.a)
        INCLUDE   portable/LOADER.s              ; $0075B6 Segment Loader (Toolbox/SegmentLoader/SegmentLoader.a)

; Strings, parameter RAM, date and other utilities, _SysEnvirons (OS/SysUtil.a)
        INCLUDE   portable/SYSUTIL.s             ; $007904 Strings, parameter RAM, date and other utilities (OS/SysUtil.a)
        INCLUDE   portable/SYSENVIRONS.s         ; $007FC8 The trap _SysEnvirons

        INCLUDE   portable/BLOCKMOVES.s          ; $0080C2 _BlockMove (OS/MemoryMgr/BlockMove.a)

; Memory Manager (OS/MemoryMgr/MemoryMgr.a, MemoryMgrInternal.a)
        INCLUDE   portable/HEAP.s                ; $0083C8 Memory Manager: the traps (OS/MemoryMgr/MemoryMgr.a)
        INCLUDE   portable/HEAPGUTS.s            ; $008A9E Memory Manager: the internal routines (OS/MemoryMgr/MemoryMgrInternal.a)

        INCLUDE   portable/SHUTDOWN.s            ; $009374 Shutdown Manager (Toolbox/ShutDownMgr/ShutDownMgr.a)
        INCLUDE   portable/TURBOFS.s             ; $009540 File system: the calls, the Disk Switch alert, volumes and files (OS/HFS/TFS*.a, MFS*.a)

; File system: volume space and file extents (OS/HFS/VSM.a, FXM.a)
        INCLUDE   se800k/VSM.s                   ; $00C6EC File system: volume space (OS/HFS/VSM.a)
        INCLUDE   portable/FXM.s                 ; $00C9BA File system: file extents (OS/HFS/FXM.a)

; File system: the catalog (OS/HFS/CMSVCS.a, CMMAINT.a)
        INCLUDE   se800k/CMSVCS.s                ; $00CF7C File system: the calls of the catalog (OS/HFS/CMSVCS.a)
        INCLUDE   se800k/CMMAINT.s               ; $00D50A File system: keys and searches of the catalog (OS/HFS/CMMAINT.a)

; File system: B*-trees (OS/HFS/BTSVCS.a, BTALLOC.a, BTMAINT1-2.a)
        INCLUDE   portable/BTSVCS.s              ; $00D610 File system: the calls of the B*-trees (OS/HFS/BTSVCS.a)
        INCLUDE   portable/BTALLOC.s             ; $00DD62 File system: used and free nodes of a B*-tree (OS/HFS/BTALLOC.a)
        INCLUDE   se800k/BTMAINT1.s              ; $00E092 File system: search in a B*-tree, and moves of records between nodes (OS/HFS/BTMAINT1.a)
        INCLUDE   portable/BTMAINT2.s            ; $00E2CA File system: small routines for one node of a B*-tree (OS/HFS/BTMAINT2.a)

; File system: block cache and disk access (OS/HFS/Cache.a, CacheIO.a)
        INCLUDE   macii2/CACHE.s                 ; $00E6B8 File system: block cache (OS/HFS/Cache.a)
        INCLUDE   se800k/CacheIO.s               ; $00EBC8 File system: disk access (OS/HFS/CacheIO.a)

; Sound Manager: queues, commands, modifiers, channels, _SndPlay
        INCLUDE   portable/CallPascal.s          ; $00ED5C Lets the C code of the Sound Manager call a Pascal routine, and gives it the address of SMGlobals
        INCLUDE   portable/TimerCode.s           ; $00ED70 The timer of the Sound Manager (not in Apple's map)
        INCLUDE   macii2/NewPtr.s                ; $00EED6 Glue for the C code of the Sound Manager: calls _NewPtr for a block of zeros in the current heap zone
        INCLUDE   macii2/NewSysPtr.s             ; $00EEE0 Glue for C: calls _NewPtr for a block of zeros in the system heap
        INCLUDE   macii2/DisposPtr.s             ; $00EEEA Glue for C: calls _DisposPtr
        INCLUDE   macii2/HLock.s                 ; $00EEF2 Glue for C: calls _HLock
        INCLUDE   portable/MoveHHi.s             ; $00EEFA Glue for C: calls _MoveHHi, which moves a relocatable block to the top of its heap zone
        INCLUDE   macii2/HGetState.s             ; $00EF02 Glue for C: calls _HGetState
        INCLUDE   macii2/HSetState.s             ; $00EF0A Glue for C: calls _HSetState
        INCLUDE   macii2/MemError.s              ; $00EF16 Glue for C: gives the error of the last call of the Memory Manager
        INCLUDE   macii2/StripAddress.s          ; $00EF1E Glue for C: calls _StripAddress, which removes the high byte
        INCLUDE   macii2/RecoverHandle.s         ; $00EF26 Glue for C: calls _RecoverHandle
        INCLUDE   portable/IsNuMac.s             ; $00EF30 Does nothing
        INCLUDE   macii2/WaitBit.s               ; $00EF32 Waits until a flag of a word is 1
        INCLUDE   macii2/inAppHeap.s             ; $00EF42 Tells if an address is in the heap of the application
        INCLUDE   macii2/SndAllOff.s             ; $00EF6C Sets bit 7 of port B of the VIA (VIA1 in the Mac II)
        INCLUDE   portable/BlockInts.s           ; $00EF76 Sets the interrupt level to 1, and gives the old status register
        INCLUDE   portable/UnBlockInts.s         ; $00EF82 Puts the status register back that BlockInts gave
        INCLUDE   portable/GestaltCall.s         ; $00EF88 Glue for C, but with the Pascal form: the routine removes its arguments
        INCLUDE   portable/MYGETRESOURCE.s       ; $00EF9C Gets a resource for _SndAddModifier and _SndControl with _RGetResource
        INCLUDE   portable/IsAscMac.s            ; $00F026 Asks _Gestalt if the machine has the sound chip (ASC)
        INCLUDE   portable/initGlobals.s         ; $00F064 Makes the globals of the Sound Manager in the system heap, without a channel and with the timer off
        INCLUDE   portable/insertInQueue.s       ; $00F0BE Puts a command at the end of the queue of a channel
        INCLUDE   portable/nextFromQueue.s       ; $00F14E Takes the next command from the queue of a channel
        INCLUDE   portable/ChannelModifier.s     ; $00F1C4 Does the commands that control a channel
        INCLUDE   portable/processCommandFrom.s  ; $00F35C Sends a command through a list of modifiers, and at the end to ChannelModifier
        INCLUDE   portable/processCommand.s      ; $00F3D8 Sends a command to all modifiers, to the synthesizer and to ChannelModifier
        INCLUDE   portable/processNextCommand.s  ; $00F41C Takes the next command from the queue of a channel and sends it
        INCLUDE   portable/sendEmptyCommand.s    ; $00F466 Tells the synthesizer with an emptyCmd that the queue of the channel is empty
        INCLUDE   portable/tickleModifier.s      ; $00F4AC Sends a tickleCmd to a modifier, because its time is over
        INCLUDE   portable/findModifier.s        ; $00F4EA Looks in all channels for a modifier stub with this code
        INCLUDE   portable/disposChannel.s       ; $00F54E Takes a channel out of the list and releases its stubs, and also its record if sfMade is 1
        INCLUDE   portable/checkChannel.s        ; $00F620 Tests if a channel is usable: its address is not NIL, and its queue has a length
        INCLUDE   portable/pumpResource.s        ; $00F652 Plays the list in an 'snd ' resource of format 1: it adds each modifier to the channel, and then puts each command into the queue
        INCLUDE   portable/OnTimeInterrupt.s     ; $00F6FA Does the work of the Sound Manager at interrupt level
        INCLUDE   portable/SNDAPPDEAD.s          ; $00F806 Releases each sound channel that has its record in the heap of the application, and then turns the sound off
        INCLUDE   portable/ASYNCHCALLBACK.s      ; $00F85E The call-back routine of a channel that _SndPlay makes
        INCLUDE   portable/SNDDOCOMMAND.s        ; $00F8AA _SndDoCommand: puts a command at the end of the queue of a channel
        INCLUDE   portable/SNDDOIMMEDIATE.s      ; $00F94A _SndDoImmediate: sends a command to the modifiers and the synthesizer now, before all commands in the queue
        INCLUDE   portable/SNDADDMODIFIER.s      ; $00F9A8 _SndAddModifier: puts a modifier before all other modifiers of a channel, and sends it an initCmd
        INCLUDE   portable/SNDNEWCHANNEL.s       ; $00FB36 _SndNewChannel: prepares a channel and puts it at the start of the list
        INCLUDE   portable/SNDDISPOSECHANNEL.s   ; $00FC32 _SndDisposeChannel: sends a quietCmd to a channel, waits until it went through all modifiers, and then releases the channel
        INCLUDE   portable/SNDPLAY.s             ; $00FCD2 _SndPlay: plays an 'snd ' resource of format 1 or 2
        INCLUDE   portable/SNDCONTROL.s          ; $00FF0C _SndControl: sends a command to a 'snth' resource without a channel, for example an availableCmd

; Toolbox Event Manager (Toolbox/ToolboxEventMgr/ToolboxEventMgr.a)
        INCLUDE   portable/MISCMGR.s             ; $00FFEA Toolbox Event Manager (Toolbox/ToolboxEventMgr/ToolboxEventMgr.a)
        INCLUDE   portable/WAITNEXTEVENT.s       ; $0102F0 Gives the next event, or waits for it until a time is over or the mouse leaves a region

        INCLUDE   portable/WMGR.s                ; $010368 Window Manager (Toolbox/WindowMgr/WindowMgr.a)
        INCLUDE   portable/MMGR.s                ; $011414 Menu Manager, and _PlotIcon (Toolbox/MenuMgr/MenuMgr.a)
        INCLUDE   portable/CMGR.s                ; $0125C8 Control Manager (Toolbox/ControlMgr/ControlMgr.a)
        INCLUDE   portable/DMGR.s                ; $012BC6 Dialog Manager (Toolbox/DialogMgr/DialogMgr.a)
        INCLUDE   portable/RMGR.s                ; $0138F2 Resource Manager (Toolbox/ResourceMgr/ResourceMgr.a)
        INCLUDE   se800k/BYTES.s                 ; $014E86 Munger, copies of handles, MacApp method calls and fixed-point numbers (Toolbox/Munger/Munger.a)
        INCLUDE   portable/DESKMGR.s             ; $0154EC Desk Manager (Toolbox/DeskMgr/DeskMgr.a)
        INCLUDE   portable/IdleMind.s            ; $0157FE IdleMind of the Power Manager: starts sleep, and sets the idle speed (OS/PowerMgr/PowerMgr.a) (not in Apple's map)

; Notification Manager (NotificationMgr.c, NotificationMgr.a)
        INCLUDE   portable/GetPID.s              ; $015902 Gets the number of the current program from MultiFinder
        INCLUDE   portable/GetFreeAux.s          ; $015944 Gets the free record at the end of a queue of mark records or icon records
        INCLUDE   portable/AddAuxRec.s           ; $01597C Makes sure that a queue of mark records or icon records has a free record at its end
        INCLUDE   portable/LinkAuxRec.s          ; $0159C0 Gives a mark record or an icon record to a request
        INCLUDE   portable/UnLinkAuxRecs.s       ; $0159FC Takes all mark records and icon records away from a request
        INCLUDE   portable/InsertMarkRec.s       ; $015A3A Finds or makes the mark record for a request, and links the two
        INCLUDE   portable/InsertIconRec.s       ; $015AB6 Puts the icon of a request into the queue of icons that take turns with the apple in the menu bar
        INCLUDE   portable/ValidIconRec.s        ; $015B02 Finds the first icon record with a request, from a given record to the end of the queue
        INCLUDE   portable/NMINIT.s              ; $015B58 Makes the globals of the Notification Manager in the system heap
        INCLUDE   portable/_NMInstall.s          ; $015B90 The body of the trap _NMInstall ($A05E): puts a request at the end of the queue
        INCLUDE   portable/_NMRemove.s           ; $015BDE The body of the trap _NMRemove ($A05F): removes a request from the queue
        INCLUDE   portable/AddrInRange.s         ; $015C3E Tests if an address is in a range
        INCLUDE   portable/COPYSTRING.s          ; $015C98 Copies a Pascal string
        INCLUDE   portable/FLUSHAPPLNM.s         ; $015CD4 Removes the requests that are in the memory of the program: from ApplZone to BufPtr, thus also in its stack and its global variables
        INCLUDE   portable/NMFILTER.s            ; $015D3C The filter procedure for the alert of DoDialog
        INCLUDE   portable/DEFBUTPROC.s          ; $015DE8 Draws the thick frame of the default button
        INCLUDE   portable/FindItem.s            ; $015E40 Finds a menu item by its text, from the last item to the first
        INCLUDE   portable/GetAppleMenu.s        ; $015E9C Gets the Apple menu: the first menu of the menu bar, if its title is one apple character
        INCLUDE   portable/CallMBarProc.s        ; $015EEC Calls the definition routine of the menu bar (MBDF)
        INCLUDE   portable/SWAPITEMMARKS.s       ; $015F7A Gives a menu item a new mark, but only if it has a specified old mark
        INCLUDE   portable/ClearMarks.s          ; $015FC8 Removes the diamond mark from all items of a menu
        INCLUDE   portable/SWAPDAMARK.s          ; $01600C Changes the mark of the item in the Apple menu that a mark record tells
        INCLUDE   portable/MarkItem.s            ; $016100 Step 1 of a request: the diamond mark in the Apple menu
        INCLUDE   portable/RotateIcon.s          ; $01615C Step 2 of a request: puts its icon into the queue of icons for the menu bar
        INCLUDE   portable/DoSound.s             ; $01619C Step 3 of a request: the sound
        INCLUDE   portable/DoDialog.s            ; $0161F4 Step 4 of a request: an alert with its text and an OK button
        INCLUDE   portable/DoRespProc.s          ; $0163DC Step 5, the last step of a request: its response procedure
        INCLUDE   portable/NMGNEFILTER.s         ; $01642E Makes a notification from the alarm of the clock
        INCLUDE   portable/NMTASK.s              ; $0164F4 The work of the Notification Manager
        INCLUDE   portable/__NMINSTALL.s         ; $0166F6 The trap _NMInstall ($A05E)
        INCLUDE   portable/__NMREMOVE.s          ; $016702 The trap _NMRemove ($A05F)
        INCLUDE   portable/NMInstall.s           ; $01670E Glue for C: calls the trap _NMInstall
        INCLUDE   portable/NMRemove.s            ; $016716 Glue for C: calls the trap _NMRemove

; Gestalt, with library code of the C compiler and its glue (OS/Gestalt/GestaltFunction.a)
        INCLUDE   portable/_FC2X.s               ; $01671E Library code for a program with a 68881: changes a number of type comp (a 64-bit integer) to extended
        INCLUDE   portable/_fprocENTRYsp.s       ; $01676A Library code for a program with a 68881: the start of a routine that uses _FP68K for one operation
        INCLUDE   portable/_fprocEXITsp.s        ; $016794 Library code for a program with a 68881: the end of a routine that started with _fprocENTRYsp
        INCLUDE   portable/GESTALTTRAP.s         ; $0167DC The trap for the 3 calls of Gestalt
        INCLUDE   portable/getGestalt.s          ; $016824 Finds the function of a selector and calls it
        INCLUDE   portable/getSysVersion.s       ; $01686E Selector 'sysv': the version of the System file, from SysVersion
        INCLUDE   portable/getRomVersion.s       ; $016882 Selector 'romv': the version of the ROM, the word at 8 in the ROM
        INCLUDE   portable/getAuxVersion.s       ; $01689A Selector 'a/ux': the version of A/UX, if A/UX runs
        INCLUDE   portable/getMachineType.s      ; $0168C0 Selector 'mach': the type of the machine, from the variables of Gestalt
        INCLUDE   portable/getProcessor.s        ; $0168DC Selector 'proc': the processor, CPUFlag plus 1
        INCLUDE   portable/getKeyboard.s         ; $0168F4 Selector 'kbd ': the type of the keyboard that sent data last, from KbdType
        INCLUDE   portable/getFPUType.s          ; $01692E Selector 'fpu ': the type of the floating-point chip: 0 = none, 1 = 68881, 2 = 68882
        INCLUDE   portable/getMMUType.s          ; $01697C Selector 'mmu ': the type of the memory unit: 0 = none, 1 = 68851 or more by MMUType
        INCLUDE   portable/getPageSize.s         ; $0169B0 Selector 'pgsz': the size of a page of memory
        INCLUDE   portable/getRAMSize.s          ; $0169FE Selectors 'ram ' and 'lram': the size of the RAM
        INCLUDE   portable/getROMSize.s          ; $016A40 Selector 'rom ': the size of the ROM
        INCLUDE   portable/qdVersion.s           ; $016A8C Selector 'qd  ': the version of QuickDraw: 0 = QuickDraw without color, 1 = Color QuickDraw, 2 = 32-Bit QuickDraw
        INCLUDE   portable/getATalkVersion.s     ; $016AC0 Selector 'atlk': the version of AppleTalk, from the driver .MPP
        INCLUDE   portable/PowerMgr.s            ; $016AEE Selector 'powr': the parts of the Power Manager
        INCLUDE   portable/getAddrMode.s         ; $016B2A Selector 'addr': the mode of the addresses
        INCLUDE   portable/getSoundAttr.s        ; $016B46 Selector 'snd ': the parts of the sound hardware
        INCLUDE   portable/getTimeMgrType.s      ; $016BC0 Selector 'tmgr': the version of the Time Manager
        INCLUDE   portable/getSCCRd.s            ; $016BF8 Selector 'sccr': the address to read the SCC, from SCCRd
        INCLUDE   portable/getSCCWr.s            ; $016C0A Selector 'sccw': the address to write to the SCC, from SCCWr
        INCLUDE   portable/getRBV.s              ; $016C1C Selector 'rbv ': the address of the RBV chip
        INCLUDE   portable/getVIA1.s             ; $016C4A Selector 'via1': the address of the VIA, from the variable VIA
        INCLUDE   portable/getVIA2.s             ; $016C5C Selector 'via2': the address of the second VIA
        INCLUDE   portable/VMInfo.s              ; $016C8A Selector 'vm  ': virtual memory
        INCLUDE   portable/getFirstSlot.s        ; $016C9A Selector 'slt1': the number that the first slot has on the case of a machine with NuBus slots
        INCLUDE   portable/getMachSpecific.s     ; $016CEA Selectors 'hdwr', 'nubs' and 'slot': the hardware of the machine, from a table with a row for each type
        INCLUDE   portable/Internal.s            ; $016DFA Selectors 'vers', 'tabl', $D and 7 of Gestalt: its version, its table and 2 signatures
        INCLUDE   portable/INITGESTALT.s         ; $016E4C Makes the variables of Gestalt in the system heap and the table with the functions of the ROM
        INCLUDE   portable/newGestalt.s          ; $016FEC Adds a function to the table of Gestalt, or replaces one
        INCLUDE   portable/removeLong.s          ; $017118 Removes a selector from the table of Gestalt, and gives its function
        INCLUDE   portable/findLong.s            ; $0171F2 Finds a selector in the table of Gestalt
        INCLUDE   portable/NewSPtr.s             ; $0172A2 Glue for C: makes a block in the system heap that does not move
        INCLUDE   portable/NewCPtr.s             ; $0172B0 Glue for C: makes a block in the current heap that does not move
        INCLUDE   portable/NewSCPtr.s            ; $0172BE Glue for C: makes a block in the system heap that does not move
        INCLUDE   portable/NewSHandle.s          ; $0172CC Glue for C: makes a relocatable block in the system heap
        INCLUDE   portable/NewCHandle.s          ; $0172DA Glue for C: makes a relocatable block in the current heap
        INCLUDE   portable/NewSCHandle.s         ; $0172E8 Glue for C: makes a relocatable block in the system heap
        INCLUDE   portable/EQUALSTRING.s         ; $0172F6 Compares two Pascal strings with the trap _CmpString
        INCLUDE   portable/NGETTRAPADDRESS.s     ; $01733C Gets the address of a trap routine from the table for the Toolbox or for the operating system
        INCLUDE   portable/DisposPtr_2.s         ; $017354 Glue for C: calls _DisposPtr
        INCLUDE   portable/DisposHandle.s        ; $017360 Glue for C: calls _DisposHandle
        INCLUDE   portable/HLock_2.s             ; $01736C Glue for C: calls _HLock
        INCLUDE   portable/HUnlock.s             ; $017378 Glue for C: calls _HUnlock
        INCLUDE   portable/SetHandleSize.s       ; $017384 Glue for C: calls _SetHandleSize
        INCLUDE   portable/GetHandleSize.s       ; $017394 Glue for C: calls _GetHandleSize
        INCLUDE   portable/BlockMove.s           ; $01739C Glue for C: calls _BlockMove
        INCLUDE   portable/HGetState_2.s         ; $0173B0 Glue for C: calls _HGetState
        INCLUDE   portable/HSetState_2.s         ; $0173B8 Glue for C: calls _HSetState
        INCLUDE   portable/StripAddress_2.s      ; $0173C8 Glue for C: calls _StripAddress, which removes the high byte
        INCLUDE   portable/Enqueue.s             ; $0173D0 Glue for C: calls _Enqueue
        INCLUDE   portable/Dequeue.s             ; $0173DC Glue for C: calls _Dequeue
        INCLUDE   portable/Delay.s               ; $0173E8 Glue for C: calls _Delay

; Script Manager: dispatcher, the Roman script, icon and keyboard, _ScriptUtil (Toolbox/ScriptMgr)
        INCLUDE   portable/CODEENTRY.s           ; $0173F4 Script Manager: the dispatcher and the routines of the Roman script
        INCLUDE   portable/XVISIBLELENGTH.s      ; $01790E Script Manager: the trap _ScriptUtil, the state of each writing system, the keyboard, tables

; Script Manager: long dates, text to date and time (Toolbox/ScriptMgr/ScriptMgrUtilDate.a)
        INCLUDE   portable/VALIDDATE.s           ; $018260 Tells if a date is possible (_ValidDate)
        INCLUDE   portable/TOGGLEDATE.s          ; $0182F8 Changes one field of a time, for a control panel that sets the clock (_ToggleDate)
        INCLUDE   portable/LONGDATE2SECS.s       ; $018604 Changes a date into seconds from 1904-01-01T00:00:00 (_LongDate2Secs)
        INCLUDE   portable/LONGDIV.s             ; $018764 Divides a number of 64 bits by a long
        INCLUDE   portable/LONGSECS2DATE.s       ; $0187BA Changes seconds from 1904-01-01T00:00:00 into a date (_LongSecs2Date)
        INCLUDE   portable/VALIDLONG.s           ; $01895A Changes a string of digits into a number
        INCLUDE   portable/BLOCK2STRING.s        ; $018996 Makes a string from a field of characters: up to the length of the field, or up to a character 0
        INCLUDE   portable/COMPARE.s             ; $0189EE Compares a text with the start of a second text
        INCLUDE   portable/MATCHSTRING.s         ; $018A02 Finds a text in an array of strings
        INCLUDE   portable/INITDATECACHE.s       ; $018A60 Prepares the record that _String2Date and _String2Time need (_InitDateCache)
        INCLUDE   portable/STRING2DATE.s         ; $018C6E Finds a date or a time in a text (_String2Date, _String2Time)

; Script Manager: line breaks, order of formats, tokens (Toolbox/ScriptMgr/ScriptMgrUtilText.a)
        INCLUDE   portable/STYLEDLINEBREAK.s     ; $01920C Finds the position for the end of a line of text
        INCLUDE   portable/FINDCARRIAGE.s        ; $0193AC Looks for the first CR in a text
        INCLUDE   portable/FORMATORDER.s         ; $0193C6 Gives the order in which a program draws the formats of a line, from left to right
        INCLUDE   portable/INTLTOKENIZE.s        ; $019474 Divides a text into tokens: words, numbers, symbols, literals and comments

; Script Manager: number formats (Toolbox/ScriptMgr/ScriptMgrUtilNum.a)
        INCLUDE   portable/CHARCOMP.s            ; $019B60 Compares two characters
        INCLUDE   portable/NEXTFORMATCLASS.s     ; $019B88 Gives the index of the next format, in the circle fPositive, fNegative, fZero, fPositive
        INCLUDE   portable/GETSANECLASS.s        ; $019B96 Asks SANE for the class of a number
        INCLUDE   portable/SENDBYTE.s            ; $019BA8 Puts a byte at the end of a string
        INCLUDE   portable/SENDCHARREV0.s        ; $019BBE Puts a character of 1 or 2 bytes at the end of a string. SENDCHARREV0 puts its last byte first
        INCLUDE   portable/SENDCHARREV.s         ; $019BCC Puts a character at the end of a string. SENDCHARREV puts its last byte first
        INCLUDE   portable/INUNQUOTEDS.s         ; $019BEC Gets the next character of the text of Str2Format and advances the index
        INCLUDE   portable/CHECKEXP.s            ; $019C5E Makes sure that the text of an exponent does not start with a character that has a different use in the NumberParts
        INCLUDE   portable/CHECKPARTSINTEGRITY.s ; $019C9E Tests the NumberParts, the table of characters for number formats
        INCLUDE   portable/ISSUBSTRING.s         ; $019D4A Compares the text of Str2Format with the text of an exponent, after the first character
        INCLUDE   portable/MAKEEXP.s             ; $019DC0 Puts an exponent into the format, if the text of Str2Format has one at this position
        INCLUDE   portable/PROCESSLEAD.s         ; $019E3A Puts the code for a digit into formString, and counts it: before or after the decimal character
        INCLUDE   portable/GETC.s                ; $019E72 Reads the next character of the text into s2fChar
        INCLUDE   portable/XSTR2FORM.s           ; $019E8A Str2Format: changes the text of a number format into a record, the NumFormatString
        INCLUDE   portable/TACKONEXP.s           ; $01A25E Puts the text of an exponent, such as 'E+', into the text for one code
        INCLUDE   portable/TRANSLATETOTEXT.s     ; $01A2A6 Changes one code of a format into text and puts this at the end of the string of Format2Str
        INCLUDE   portable/CHECKFORM.s           ; $01A3FC Changes one of the 3 formats into text, for Format2Str
        INCLUDE   portable/XFORM2STR.s           ; $01A4D8 Format2Str: makes the text of a number format from the record of Str2Format, a NumFormatString
        INCLUDE   portable/MATCHINGSUBSTRING.s   ; $01A57E Compares one character with the text of FormatStr2X
        INCLUDE   portable/MATCHINGBLOCKS.s      ; $01A5EC Compares a text of the NumberParts, such as 'E+', with the text of FormatStr2X
        INCLUDE   portable/CHECKFORDIGITS.s      ; $01A644 Looks for a digit in the text of FormatStr2X, and puts it into s2xReal as an ASCII digit
        INCLUDE   portable/COND.s                ; $01A6EE Looks for one of two exponents in the text of FormatStr2X
        INCLUDE   portable/EXPMATCHING.s         ; $01A74E Looks for an exponent in the text of FormatStr2X: for a positive or a negative one
        INCLUDE   portable/XFORMSTR2X.s          ; $01A79E FormatStr2X: reads a number from a text, for example '(1,234.50)', with a NumFormatString of Str2Format
        INCLUDE   portable/NUM2DEC.s             ; $01ACE0 Changes the number of CONVERTTOSTRING into a decimal record, with SANE
        INCLUDE   portable/INT2STRING.s          ; $01ACF4 Makes a string of the digits of an integer, the last digit first
        INCLUDE   portable/CONVERTTOSTRING.s     ; $01AD18 Makes the digits of a number for FormatX2Str: before the decimal character (last digit first), after it, and of the exponent (last digit first)
        INCLUDE   portable/EXPHANDLING.s         ; $01AE56 Puts the text of the exponent, such as 'E+', into the text of FormatX2Str
        INCLUDE   portable/APPENDSYMBOL.s        ; $01AEB0 Puts the text for one code of the format at the end of a text of FormatX2Str
        INCLUDE   portable/XFORMX2STR.s          ; $01B016 FormatX2Str: makes the text of a number with a NumFormatString of Str2Format, for example '(1,234.50)'

; Script Manager: set-up (Toolbox/ScriptMgr/ScriptMgrInit.a)
        INCLUDE   portable/SMGRINITIALIZE.s      ; $01B404 Makes the data of the Script Manager in the system heap
        INCLUDE   portable/SMGRTABLE.s           ; $01B5AE The vectors of the SMgrRecord
        INCLUDE   portable/PATCHTABLE.s          ; $01B5F6 A patch table for a Script Manager in RAM. No instruction of the ROM reads it
        INCLUDE   portable/ROMANTABLE.s          ; $01B5FE The vectors of the ScriptRecord for Roman
        INCLUDE   portable/disable.s             ; $01B60E Turns off all interrupts and gives the level that they had
        INCLUDE   portable/spl.s                 ; $01B61E Sets the interrupt level

        INCLUDE   portable/GMGR.s                ; $01B630 Calls that get objects from resources (Toolbox/GetMgr/GetMgr.a)
        INCLUDE   portable/TEXTEDIT.s            ; $01B804 TextEdit (Toolbox/TextEdit/TextEdit.a, StyledTextEdit.a)

; Scrap Manager and printing glue (Toolbox/ScrapMgr/ScrapMgr.a, Toolbox/Printing/PrintGlue.a)
        INCLUDE   macii2/SCRAPMGR.s              ; $01DE9E Scrap Manager (Toolbox/ScrapMgr/ScrapMgr.a)
        INCLUDE   macii2/PrGlue.s                ; $01E084 Printing glue (Toolbox/Printing/PrintGlue.a)

; Package Manager and date conversion (Toolbox/PackageMgr.a, SexyDate.a)
        INCLUDE   macii2/PACKDISPATCHER.s        ; $01E302 Package Manager (Toolbox/PackageMgr.a)
        INCLUDE   se800k/SEXYDATE.s              ; $01E408 Date conversion (Toolbox/SexyDate.a)

        INCLUDE   portable/FontManager.s         ; $01E4E2 Font Manager (Toolbox/FontMgr/FontMgr.a, FontMgrPatch.a)

; QuickDraw: cursor calls, utilities, globals, ports (LCursor.a, Util.a, GrafAsm.a)
        INCLUDE   se800k/InitCursor.s            ; $01F43A Makes the standard arrow the cursor and shows it
        INCLUDE   se800k/SetCursor.s             ; $01F44A Changes the image of the cursor
        INCLUDE   se800k/HideCursor.s            ; $01F466 Hides the cursor and subtracts 1 from its level
        INCLUDE   se800k/ShowCursor.s            ; $01F46C Adds 1 to the level of the cursor, and shows the cursor when the level gets to 0
        INCLUDE   se800k/ShieldCursor.s          ; $01F472 Hides the cursor if it is in a rectangle
        INCLUDE   se800k/ObscureCursor.s         ; $01F4A2 Hides the cursor until the mouse moves
        INCLUDE   se800k/BitNot.s                ; $01F4A8 Gives the value with each bit inverted
        INCLUDE   se800k/BitAnd.s                ; $01F4B0 Logical operations with long words: BitAnd, BitXor, BitOr and BitShift
        INCLUDE   se800k/BitTst.s                ; $01F4E0 Calls for one bit in memory: BitTst, BitSet and BitClr
        INCLUDE   se800k/Random.s                ; $01F510 Gives a pseudorandom integer from -32767 to 32767
        INCLUDE   se800k/ForeColor.s             ; $01F562 Sets the colors and the color plane of the current port. PortLong and PortWord write one field
        INCLUDE   se800k/GetMaskTab.s            ; $01F582 The masks for the left and the right edge of a row
        INCLUDE   se800k/PatExpand.s             ; $01F60C Makes a buffer of 16 rows of 32 pixels from a pattern of 8 by 8 pixels
        INCLUDE   se800k/ColorMap.s              ; $01F6D4 Changes a transfer mode and a pattern for one color plane
        INCLUDE   se800k/GetPixel.s              ; $01F748 Tells if a pixel of the current port is black
        INCLUDE   se800k/StuffHex.s              ; $01F77C Writes the bytes that a string of hexadecimal digits gives into memory
        INCLUDE   se800k/XorSlab.s               ; $01F7B6 Inverts the pixels from a left to a right coordinate in one row of a buffer
        INCLUDE   se800k/DrawSlab.s              ; $01F7FA Draws one row between 2 coordinates. SlabMode and FastSlabMode select its loop
        INCLUDE   se800k/NewHandle.s             ; $01F8F8 Gets a relocatable block for QuickDraw. SetHSize changes the size of a block
        INCLUDE   se800k/InitGraf.s              ; $01F91A Prepares QuickDraw for a program
        INCLUDE   se800k/OpenPort.s              ; $01F9E0 Makes a new port
        INCLUDE   se800k/InitPort.s              ; $01F9F8 Gives all fields of a port their standard values and makes it the current port
        INCLUDE   se800k/ClosePort.s             ; $01FA78 Releases the 2 regions of a port
        INCLUDE   se800k/SetStdProcs.s           ; $01FA90 Fills a QDProcs record with the standard drawing routines
        INCLUDE   se800k/LocalToGlobal.s         ; $01FACA Local and global coordinates, AddPt, SubPt, SetPort and GetPort
        INCLUDE   se800k/GrafDevice.s            ; $01FB36 Sets the device number of the current port
        INCLUDE   se800k/SetPortBits.s           ; $01FB3C Gives the current port a different bitmap. BackPat sets the background pattern
        INCLUDE   se800k/PortSize.s              ; $01FB62 Changes the size of portRect in the current port
        INCLUDE   se800k/MovePortTo.s            ; $01FB82 Moves portRect of the current port. SetOrigin and ClipRect
        INCLUDE   se800k/SetClip.s               ; $01FBF4 Copies a region into the clip region of the current port. GetClip does the opposite
        INCLUDE   se800k/SetPt.s                 ; $01FC14 Makes a point from 2 coordinates
        INCLUDE   se800k/EqualPt.s               ; $01FC1E Tells if 2 points are equal

; QuickDraw: text (Text.a, DrawText.a)
        INCLUDE   se800k/StdText.s               ; $01FC2A The standard routine for text
        INCLUDE   se800k/CallText.s              ; $01FDB6 Draws text with the text routine of the current port
        INCLUDE   se800k/TextFace.s              ; $01FDD6 Sets the style of the text. DrawChar and CharWidth
        INCLUDE   se800k/TextFont.s              ; $01FE08 Sets the font number, the mode and the size of the text
        INCLUDE   se800k/SpaceExtra.s            ; $01FE16 Sets the extra width of each space character. DrawString and DrawText
        INCLUDE   se800k/StringWidth.s           ; $01FE4C Gives the width of a Pascal string in pixels
        INCLUDE   se800k/TextWidth.s             ; $01FE5C Gives the width of some characters in pixels
        INCLUDE   se800k/StdTxMeas.s             ; $01FEC4 The standard routine that measures text
        INCLUDE   se800k/MeasureText.s           ; $01FF6A Gives the position of each character of a text
        INCLUDE   se800k/GetFontInfo.s           ; $020032 Gives the ascent, descent, maximum width and leading of the current font
        INCLUDE   portable/DrText.s              ; $0200D4 Draws text at the pen and moves the pen

; QuickDraw: lines (Lines.a, DrawLine.a, PutLine.a)
        INCLUDE   se800k/StdLine.s               ; $02081E The standard routine for lines
        INCLUDE   se800k/LineTo.s                ; $0208B0 Draws a line from the pen to a point and moves the pen there
        INCLUDE   se800k/Line.s                  ; $0208C6 Draws a line from the pen
        INCLUDE   se800k/MoveTo.s                ; $0208DE Moves the pen to a point
        INCLUDE   se800k/MOVE.s                  ; $0208EA Moves the pen by a distance
        INCLUDE   se800k/DoLine.s                ; $0208FE Draws one line for StdLine and for the lines of a polygon, and moves the pen to its end
        INCLUDE   se800k/HidePen.s               ; $020976 Hides the pen. ShowPen shows it again
        INCLUDE   se800k/GetPenState.s           ; $020986 Gives the location, size, mode and pattern of the pen. SetPenState sets them
        INCLUDE   se800k/GetPen.s                ; $0209AC Gives the location of the pen, in the local coordinates of the port
        INCLUDE   se800k/PenSize.s               ; $0209BC Sets the width and the height of the pen
        INCLUDE   se800k/PenMode.s               ; $0209CA Sets the transfer mode of the pen
        INCLUDE   se800k/PenPat.s                ; $0209D0 Sets the pattern of the pen
        INCLUDE   se800k/PenNormal.s             ; $0209E4 Sets the pen to its usual state
        INCLUDE   se800k/DrawLine.s              ; $020A02 Draws a line with the size, mode and pattern of the pen
        INCLUDE   se800k/PutLine.s               ; $020F4A Adds a line to the points of an open region

; QuickDraw: rectangles (Rects.a)
        INCLUDE   se800k/StdRect.s               ; $021034 The standard routine for rectangles
        INCLUDE   se800k/PushVerb.s              ; $021096 Pushes the transfer mode and the pattern for a verb
        INCLUDE   se800k/FillRect.s              ; $0210C8 The calls that draw rectangles
        INCLUDE   se800k/DrawRect.s              ; $02110E Fills a rectangle with a pattern
        INCLUDE   se800k/FrRect.s                ; $02114A Draws the outline of a rectangle with the pen of the port
        INCLUDE   se800k/SetRect.s               ; $021238 Makes a rectangle from its 4 sides
        INCLUDE   se800k/EqualRect.s             ; $021246 Tells if 2 rectangles have the same 4 coordinates
        INCLUDE   se800k/EmptyRect.s             ; $021260 Tells if a rectangle contains no pixels
        INCLUDE   se800k/OffsetRect.s            ; $02127A Moves a rectangle
        INCLUDE   se800k/InsetRect.s             ; $02128C Moves each side of a rectangle to its center
        INCLUDE   se800k/SectRect.s              ; $02129E Calculates the rectangle that 2 or more rectangles have in common
        INCLUDE   se800k/UnionRect.s             ; $02133A Calculates the smallest rectangle that contains 2 rectangles or 2 points
        INCLUDE   se800k/PtInRect.s              ; $0213AE Tells if a point is in a rectangle
        INCLUDE   se800k/PutRect.s               ; $0213DE Adds the 4 corners of a rectangle to the points of an open region

; QuickDraw: bit transfer, standard routine for round rectangles (BitBlt.a, RgnBlt.a, RRects.a)
        INCLUDE   se800k/BitBlt.s                ; $02143A Copies a rectangle of pixels, or fills it with a pattern
        INCLUDE   se800k/RgnBlt.s                ; $0218E8 Copies a rectangle of pixels, or fills it with a pattern, only in 3 regions
        INCLUDE   se800k/StdRRect.s              ; $021E26 The standard routine for round rectangles

; QuickDraw: round rectangles, ovals, arcs and angles (RRects.a, Ovals.a, Arcs.a, Angles.a)
        INCLUDE   se800k/FrameRoundRect.s        ; $021EB8 The calls that draw round rectangles
        INCLUDE   se800k/StdOval.s               ; $021F02 The standard routine for ovals
        INCLUDE   se800k/FrameOval.s             ; $021F8A The calls that draw ovals
        INCLUDE   se800k/PutOval.s               ; $021FD0 Adds the outline of a round rectangle to the open region, as inversion points
        INCLUDE   se800k/StdArc.s                ; $02210E The standard routine for arcs and wedges
        INCLUDE   se800k/FrameArc.s              ; $02218C The calls that draw arcs
        INCLUDE   se800k/DrawArc.s               ; $0221D6 Draws all shapes of QuickDraw that have curves
        INCLUDE   se800k/InitOval.s              ; $022862 Prepares the state record of an oval for its top row
        INCLUDE   se800k/BumpOval.s              ; $022904 Calculates the left and the right edge of an oval for one row
        INCLUDE   se800k/AngleFromSlope.s        ; $022946 Changes a slope into an angle. SlopeFromAngle does the opposite
        INCLUDE   se800k/PtToAngle.s             ; $022AA8 Gives the angle of a point, seen from the center of a rectangle

; QuickDraw: polygons, regions, bitmap to region (Polygons.a, Regions.a, RgnOp.a, SeekRgn.a)
        INCLUDE   se800k/StdPoly.s               ; $022B38 The standard routine that draws a polygon with a verb
        INCLUDE   se800k/FramePoly.s             ; $022BAE The calls that draw polygons
        INCLUDE   se800k/OpenPoly.s              ; $022BF4 Starts to record a polygon
        INCLUDE   se800k/ClosePoly.s             ; $022C28 Ends the record of a polygon
        INCLUDE   se800k/KillPoly.s              ; $022C96 Releases the memory of a polygon
        INCLUDE   se800k/OffsetPoly.s            ; $022C9E Moves a polygon by a distance
        INCLUDE   se800k/MapPoly.s               ; $022CBA Maps a polygon from one rectangle to a different one
        INCLUDE   se800k/FrPoly.s                ; $022D16 Draws the lines of a polygon with the pen
        INCLUDE   portable/SORTVECTORS.s         ; $022D56 Sorts the lines of a polygon for PAINTVECTOR: from top to bottom, and from left to right for the same top
        INCLUDE   portable/PAINTVECTOR.s         ; $022DF8 Fills a polygon, one row after the other, without a region
        INCLUDE   portable/DrawPoly.s            ; $0232F2 Fills a polygon
        INCLUDE   se800k/StdRgn.s                ; $02344C The standard routine that draws a region with a verb
        INCLUDE   se800k/FrameRgn.s              ; $0234B2 The calls that draw regions
        INCLUDE   se800k/DrawRgn.s               ; $0234F8 Fills a region with a pattern in the port
        INCLUDE   se800k/FrRgn.s                 ; $023534 Draws the edge of a region
        INCLUDE   se800k/NewRgn.s                ; $0235A4 Makes a new region that is empty
        INCLUDE   se800k/DisposeRgn.s            ; $0235C8 Releases the memory of a region
        INCLUDE   se800k/OpenRgn.s               ; $0235D0 Starts to record a region
        INCLUDE   se800k/CloseRgn.s              ; $0235FE Ends the record of a region
        INCLUDE   se800k/CopyRgn.s               ; $023654 Copies the data of a region into a different region
        INCLUDE   se800k/SetEmptyRgn.s           ; $0236A2 Makes a region empty
        INCLUDE   se800k/SetRectRgn.s            ; $0236AE Makes a region that is a rectangle
        INCLUDE   se800k/RectRgn.s               ; $02370A Makes a region from a Rect
        INCLUDE   se800k/OffsetRgn.s             ; $023718 Moves a region by a distance
        INCLUDE   se800k/InsetRgn.s              ; $02374A Makes a region smaller or larger
        INCLUDE   se800k/EmptyRgn.s              ; $0237E6 Tells if a region is empty
        INCLUDE   se800k/EqualRgn.s              ; $0237F6 Tells if two regions are the same
        INCLUDE   se800k/SectRgn.s               ; $023834 Operations with 2 regions: SectRgn, UnionRgn, DiffRgn and XorRgn
        INCLUDE   se800k/PtInRgn.s               ; $02392A Tells if a pixel is in a region
        INCLUDE   se800k/RectInRgn.s             ; $02398A Tells if a rectangle touches a region
        INCLUDE   se800k/TrimRect.s              ; $023A10 Tells if the part of a region in a rectangle is also a rectangle
        INCLUDE   se800k/MapRgn.s                ; $023A6E Maps a region from one rectangle to a different one
        INCLUDE   portable/BITMAPRGN.s           ; $023B1C The trap _BitMapToRegion: makes a region from a bitmap
        INCLUDE   se800k/InitRgn.s               ; $023DC2 Prepares a region for SeekRgn
        INCLUDE   se800k/SeekRgn.s               ; $023DFA Puts one row of a region into the buffer as bits
        INCLUDE   portable/RgnOp.s               ; $023ED2 The center of all region operations
        INCLUDE   se800k/SectScan.s              ; $0240FC Operations with 2 rows: SectScan, DiffScan and UnionScan
        INCLUDE   se800k/InsetScan.s             ; $024148 Operations with rows: InsetScan and XorScan
        INCLUDE   se800k/SortPoints.s            ; $0241A8 Sorts a list of points by v, and by h for equal v
        INCLUDE   se800k/CullPoints.s            ; $02423C Removes pairs of equal points from a sorted list
        INCLUDE   se800k/PutRgn.s                ; $02428E Adds the inversion points of a region to a buffer
        INCLUDE   se800k/PackRgn.s               ; $024310 Makes a region from a sorted list of inversion points

; QuickDraw: StdBits, bitmaps, fill, scroll, stretch and fast stretch (Bitmaps.a, Stretch.a)
        INCLUDE   portable/StdBits.s             ; $0243D8 The standard routine for CopyBits with the current port as the destination
        INCLUDE   se800k/CopyBits.s              ; $024554 Copies a rectangle of a bitmap to a rectangle of the same or a different bitmap
        INCLUDE   se800k/CopyMask.s              ; $0245FA Copies the dots of a bitmap through a mask bitmap
        INCLUDE   se800k/SeedFill.s              ; $02483A Makes a mask from a bitmap: SeedFill and CalcMask
        INCLUDE   se800k/ScrollRect.s            ; $024998 Moves the dots of a rectangle in the current port
        INCLUDE   portable/PACKBITS.s            ; $024A96 The trap _PackBits: packs a row of bytes. UnpackBits does the opposite
        INCLUDE   se800k/StretchBits.s           ; $024B9C Copies a rectangle of dots to a rectangle of a different size
        INCLUDE   se800k/SetupStretch.s          ; $025068 Selects the loop that changes the width of a row

; QuickDraw: pictures, table of the cursor routines (Pictures.a)
        INCLUDE   portable/GetUByte.s            ; $02540A Reads one byte of the picture as a number from 0 to 255
        INCLUDE   portable/GETSBYTE.s            ; $02541C Reads one byte of the picture as a number from -128 to 127
        INCLUDE   portable/GetWord.s             ; $02542E Reads the next word of the picture
        INCLUDE   portable/GetLong.s             ; $02543E Reads the next long of the picture
        INCLUDE   se800k/StdComment.s            ; $02544E The standard routine for picture comments
        INCLUDE   macii2/StdGetPic.s             ; $0254AE The standard routine that reads data from a picture
        INCLUDE   se800k/StdPutPic.s             ; $0254CE The standard routine that adds data to the open picture
        INCLUDE   se800k/PicComment.s            ; $02554E Puts a comment into the open picture
        INCLUDE   se800k/OpenPicture.s           ; $025564 Starts the record of a picture
        INCLUDE   se800k/ClosePicture.s          ; $025620 Ends the record of a picture
        INCLUDE   se800k/KillPicture.s           ; $02565C Releases the memory of a picture
        INCLUDE   portable/DrawPicture.s         ; $025664 Draws a picture in the current port
        INCLUDE   portable/STDOPCODEPROC.s       ; $0257B2 The standard routine for the opcodes that this QuickDraw does not know, $0100 to $FFFF
        INCLUDE   portable/PicItem.s             ; $025800 Plays one opcode of a picture
        INCLUDE   portable/MAPMODE.s             ; $02606C Changes a transfer mode of Color QuickDraw to an old one
        INCLUDE   portable/SKIPPICDATA.s         ; $026096 Reads bytes of the picture and does not use them
        INCLUDE   portable/GETPICDATA.s          ; $0260C2 Reads data of the picture that DrawPicture plays
        INCLUDE   portable/GETPICTABLE.s         ; $0260F2 Reads a color table from the picture into a block and sets the size of the block
        INCLUDE   portable/GETPICPIXPAT.s        ; $02614C Reads a color pattern from the picture, for the opcodes $12 to $14, and gives a pattern of 8 bytes in black and white
        INCLUDE   portable/GETPM1DEEP.s          ; $0261FA Reads the pixels of a BitMap or a PixMap from the picture and makes a bitmap with 1 bit for each pixel
        INCLUDE   portable/RGB2OLD.s             ; $026376 Changes an RGB color to the nearest of the 8 colors of the old QuickDraw
        INCLUDE   portable/RGB2PAT.s             ; $0263A0 Makes a gray pattern from an RGB color. RGB2PIXEL tells if a color is black or white
        INCLUDE   se800k/PutPicData.s            ; $0263FA Adds bytes to the open picture
        INCLUDE   se800k/DPutPicByte.s           ; $026410 Adds one byte to the open picture
        INCLUDE   se800k/PutPicWord.s            ; $026428 Adds a word to the open picture
        INCLUDE   se800k/PutPicLong.s            ; $02643A Adds a long to the open picture
        INCLUDE   se800k/PutPicPat.s             ; $02644A Adds a pattern to the open picture
        INCLUDE   se800k/PutPicRect.s            ; $026456 Adds an opcode and a rectangle to the open picture
        INCLUDE   se800k/PutPicRgn.s             ; $026498 Adds a region or a polygon to the open picture
        INCLUDE   se800k/PutPicVerb.s            ; $0264B6 Records the fields of the port that a verb uses
        INCLUDE   se800k/CheckPic.s              ; $0265B4 The start of each standard drawing routine
        INCLUDE   se800k/ScalePt.s               ; $02667E Scales a width and a height from one rectangle to a different one
        INCLUDE   se800k/MapPt.s                 ; $0266D6 Maps a point from one rectangle to a different one
        INCLUDE   se800k/MapRect.s               ; $026738 Maps a rectangle from one rectangle to a different one
        INCLUDE   se800k/MapRatio.s              ; $026750 Changes the fraction of a text scale to an equal one

        INCLUDE   portable/CRSRCORE.s            ; $02679C Cursor: its image and mouse movement, screen calls, PinRect (QuickDraw/Classic/CrsrCore.a)
        INCLUDE   portable/DSPTABLE.s            ; $026B6E The packed trap dispatch table (OS/DispTable.a)
        INCLUDE   portable/ResourceMap.s         ; $027250 The map of the resources in ROM (not in Apple's map)
        INCLUDE   portable/_PACK_5_.s            ; $0274C0 PACK 5: elementary functions (Toolbox/SANE/Elems68K1.a, Elems68K2.a, Elems68K3.a) (not in Apple's map)
        INCLUDE   se800k/_PACK_4_.s              ; $028514 PACK 4: floating-point arithmetic (Toolbox/SANE/FPCtrl.a, FPOps.a, FPBD.a) (not in Apple's map)
        INCLUDE   portable/_PACK_7_.s            ; $0296D4 PACK 7: binary and decimal conversion (Toolbox/SANE/BinDec.a, Str2Dec.a, Dec2Str.a) (not in Apple's map)
        INCLUDE   portable/_DRVR_48_.EDisk.s     ; $029C24 DRVR 48: the driver .EDisk for RAM disks and ROM disks (Drivers/EDisk/EDiskDriver.a) (not in Apple's map)
        INCLUDE   portable/_DRVR_10_.ATP.s       ; $02A93C DRVR 10: the AppleTalk driver .ATP (not in Apple's map)
        INCLUDE   portable/_DRVR_9_.MPP.s        ; $02B608 DRVR 9: the AppleTalk driver .MPP (not in Apple's map)
        INCLUDE   portable/_DRVR_4_.Sony.s       ; $02CC8C DRVR 4: the disk driver .Sony, for floppy disks and the HD20 (Drivers/Sony) (not in Apple's map)
        INCLUDE   portable/_DRVR_3_.Sound.s      ; $02FCFC DRVR 3: the sound driver .Sound (not in Apple's map)
        INCLUDE   macii2/_DRVR_40_.XPP.s         ; $030258 DRVR 40: the AppleTalk driver .XPP (not in Apple's map)
        INCLUDE   portable/_SERD_0_.s            ; $030C74 SERD 0: the serial drivers .AIn, .AOut, .BIn, .BOut (not in Apple's map)
        INCLUDE   portable/_CDEF_0_.s            ; $03162C CDEF 0: buttons, check boxes and radio buttons (Toolbox/ControlMgr/ButtonCDEF.a) (not in Apple's map)
        INCLUDE   portable/_CDEF_1_.s            ; $031B24 CDEF 1: scroll bars (Toolbox/ControlMgr/ScrollBarCDEF.a) (not in Apple's map)

; KCHR 0, KMAP 0 and 2, KCAP 6 and 7: keyboard layout, key code maps, pictures of the keyboards
        INCLUDE   portable/_KCHR_0_.s            ; $0320F4 KCHR 0: the keyboard layout (not in Apple's map)
        INCLUDE   se800k/_KMAP_0_.s              ; $03268C KMAP 0: the key code map (not in Apple's map)
        INCLUDE   portable/_KMAP_2_.s            ; $03271C KMAP 2: the key code map for the extended keyboard (not in Apple's map)
        INCLUDE   portable/_KCAP_6_.s            ; $0327B4 KCAP 6: the picture of the keyboard of the United States (not in Apple's map)
        INCLUDE   portable/_KCAP_7_.s            ; $0329EC KCAP 7: the picture of the ISO keyboard (not in Apple's map)

        INCLUDE   portable/_MBDF_0_.s            ; $032C30 MBDF 0: the menu bar (Toolbox/MenuMgr/StandardMBDF.a) (not in Apple's map)
        INCLUDE   portable/_MDEF_0_.s            ; $0339F0 MDEF 0: the standard menu (not in Apple's map)
        INCLUDE   macii2/_WDEF_1_.s              ; $0347F8 WDEF 1: windows with round corners (Toolbox/WindowMgr/RoundedWDEF.a) (not in Apple's map)
        INCLUDE   macii2/_WDEF_0_.s              ; $034CF8 WDEF 0: standard windows (Toolbox/WindowMgr/StandardWDEF.a) (not in Apple's map)

; CURS 1 to 4 and the fonts: Chicago 12, Geneva 9, Geneva 12, Monaco 9
        INCLUDE   se800k/_CURS_4_.s              ; $035560 CURS 4: the watch (not in Apple's map)
        INCLUDE   se800k/_CURS_1_.s              ; $0355AC CURS 1: the I-beam (not in Apple's map)
        INCLUDE   se800k/_CURS_3_.s              ; $0355F8 CURS 3: the thick plus (not in Apple's map)
        INCLUDE   se800k/_CURS_2_.s              ; $035644 CURS 2: the thin cross (not in Apple's map)
        INCLUDE   se800k/_FONT_0_Chicago.s       ; $035690 FONT 0: the name of the font family Chicago (not in Apple's map)
        INCLUDE   se800k/_FONT_393_.s            ; $035698 FONT 393: Geneva 9 (not in Apple's map)
        INCLUDE   se800k/_FONT_396_.s            ; $0360C4 FONT 396: Geneva 12 (not in Apple's map)
        INCLUDE   se800k/_FONT_521_.s            ; $036D34 FONT 521: Monaco 9 (not in Apple's map)
        INCLUDE   macii2/_FONT_384_Geneva.s      ; $0376E0 FONT 384: the name of the font family Geneva (not in Apple's map)
        INCLUDE   macii2/_FONT_512_Monaco.s      ; $0376E8 FONT 512: the name of the font family Monaco (not in Apple's map)
        INCLUDE   macii2/_FONT_12_.s             ; $0376F0 FONT 12: Chicago 12 (not in Apple's map)

; snd 1: the sound Brass Horn, and a resource EASE 0
        INCLUDE   macii2/_snd_1_Brass_Horn.s     ; $038518 snd 1: the sound Brass Horn (not in Apple's map)
        INCLUDE   portable/_EASE_0_.s            ; $038FEC EASE 0: the text 1.0 (not in Apple's map)

        INCLUDE   portable/Filler.s              ; $038FF8 Unused space: the initials of the ROM team, repeated, and the date of the ROM (not in Apple's map)
