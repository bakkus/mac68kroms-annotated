; The ROM of the Macintosh II (1987), version 2, 256K, checksum $9779D2C4. This file includes all
; modules in address order, with the offset of each. The ROM is at $40800000 when the Mac II runs.
;
; WHERE TO START. The start of a file with a * is about a full group of modules.
;
;     from power-on to the disk     MYROM.s *, and then the modules in its list
;     how a call gets to the ROM    DSPATCH.s, DSPTABLE.s
;     memory                        HEAP.s
;     24 and 32 bits of address     SWAPMMUMODE.s
;     interrupts                    IntHnd.s
;     cards in the NuBus slots      SREADBYTE.s, SINTCORE.s, SlotExtras.s
;     screens                       InitVidGlobals.s, BLOCKHEAD.s
;     drivers                       IOCORE.s, _DRVR_4_.Sony.s, _SERD_0_.s,
;                                   _DRVR_3_.Sound.s
;     files                         TURBOFS.s *, and then the modules in its table
;     SCSI disks                    SCSIBoots.s, SCSISTUFF.s
;     keys and mouse                KBDMNGR.s, _KCHR_0_.s, Events.s,
;                                   CRSRCORE.s
;     windows, menus, controls      MISCMGR.s *, and then the modules in its 2 tables
;     resources                     RMGR.s, ResourceMap.s
;     the start of a program        LOADER.s
;     drawing                       InitCursor.s *, and then the modules in its list
;     color                         InitCursor.s, OPENCPORT.s, UPDATEPIXMAP.s,
;                                   GETCCURSOR.s, _clut_1_1BitStd.s
;     text                          StdText.s, DrText.s, FontManager.s,
;                                   TEXTEDIT.s
;     sound                         CallPascal.s, _DRVR_3_.Sound.s, SystemBeep.s
;     AppleTalk                     _DRVR_9_.MPP.s, _DRVR_10_.ATP.s, _DRVR_40_.XPP.s
;     numbers                       _PACK_4_.s, _PACK_5_.s, _PACK_7_.s, and
;                                   BYTES.s for fixed-point numbers
;     clock, parameter RAM          CLOCK.s
;     errors                        SysErrInit.s, CritErr.s
;
; THE FILES. Each file is a module of Apple's map of this ROM, and has its name. A file of `se800k/`
; has the same code in the SE. The first file of this folder in a group has the introduction for the
; group, but where all files of a group are those of the SE, the SE has it. Above each group, the
; list below has its subject.
;
; HOW TO READ THE SOURCE. `src/se800k/rom.s` tells about the syntax and the descriptions. This ROM
; also has instructions of the 68020:
;
;     0(A3,D6.W*2)                the short form of an address with an index
;     (-qfWeight.W,A6,D1.W*2)     the long form. The source has the form that is in the ROM
;     ([TheGDevice.W,ZA0,ZA0.W])  an address from memory. ZA0 is a register that the address does
;                                 not use. The code of the instruction has the number of A0 there
;     (A3){D6:D7}                 a bit field: the first bit, and the number of bits
;
; ADDRESSES. The comments of a file have no ROM address if it is at another address in another ROM.
; After the assembler wrote the file .o, this gives the address of each label in this ROM:
;
;     m68k-linux-gnu-nm -n macii2.o

        INCLUDE   include/apple.inc
        INCLUDE   include/ours.inc
        INCLUDE   include/lowmem.inc
        INCLUDE   include/traps.inc
        INCLUDE   macii2/Values.inc

        INCLUDE   macii2/MYROM.s                 ; $000000 ROM header, and the start up to BootRetry (OS/StartMgr/StartInit.a)

; Start-up: chips, RAM, low memory, managers (OS/StartMgr/StartInit.a)
        INCLUDE   se800k/JmpTblInit.s            ; $000210 Fills a table of addresses in RAM from a table of 16-bit offsets in ROM
        INCLUDE   se800k/FillWithOnes.s          ; $000220 Fills memory with $FF. StartInit1 uses it for the low-memory variables
        INCLUDE   se800k/CompBootStack.s         ; $000230 Gives the address of the stack during the boot
        INCLUDE   se800k/SetUpSysAppZone.s       ; $00023E Makes the first heap
        INCLUDE   macii2/DrawBeepScreen.s        ; $00027C Draws the gray screen with its black corners, and the arrow
        INCLUDE   se800k/InitADBVars.s           ; $0002CA Makes the block of variables for the ADB Manager
        INCLUDE   macii2/InitHiMemGlobals.s      ; $0002DE Divides the top of RAM. The last $300 bytes stay free: in the older machines they are the sound buffer
        INCLUDE   macii2/InitGlobalVars.s        ; $000300 Gives the low-memory variables their initial values
        INCLUDE   macii2/SWITCHGOODIES.s         ; $0003F4 The list for Switcher, and InitSwitcherTable, which copies it to RAM
        INCLUDE   se800k/GetPRAM.s               ; $000478 Reads the parameter RAM, and gets the times for the keys, the mouse button and the caret
        INCLUDE   macii2/InitXVectTables.s       ; $0004B6 Fills the tables for the interrupts, and the interrupt vectors
        INCLUDE   se800k/WhichCPU.s              ; $000532 Finds the type of the processor
        INCLUDE   macii2/SetUpTimeK.s            ; $000560 Measures the speed of the machine
        INCLUDE   macii2/InitSCSIGlobals.s       ; $000634 Writes the addresses of the SCSI chip into low memory
        INCLUDE   macii2/InitSCSI.s              ; $00066C Prepares the SCSI chip: it drives no signal and starts no transfer
        INCLUDE   macii2/InitIWMGlobals.s        ; $000692 Writes the address of the disk chip (IWM) into low memory
        INCLUDE   macii2/InitIWM.s               ; $0006AA Prepares the disk chip (IWM)
        INCLUDE   se800k/InitVIAGlobals.s        ; $0006E8 Puts the address of the VIA into low memory
        INCLUDE   macii2/InitVIA.s               ; $0006F2 Prepares VIA1 and VIA2
        INCLUDE   macii2/REV8CHK.s               ; $00073E Finds the type of the main board
        INCLUDE   macii2/VIATimerEnables.s       ; $00074C Starts the 60 Hz signal and enables the interrupts of the clock and of the 60 Hz signal
        INCLUDE   se800k/InitSCCGlobals.s        ; $000780 Puts the addresses of the serial chip (SCC) into low memory
        INCLUDE   macii2/SCCInitTable.s          ; $000796 Resets the serial chip (SCC), and sets its channels from SCCInitTable (not in Apple's map)
        INCLUDE   se800k/WriteSCC.s              ; $0007D6 Writes a table of bytes to the control register of one SCC channel

; Start-up: video cards, first graphics devices, gamma table, cursor (OS/StartMgr/StartInit.a)
        INCLUDE   macii2/InitVidGlobals.s        ; $0007E6 Does nothing
        INCLUDE   macii2/RDVIDPARAM.s            ; $0007E8 Reads the data of a video card and writes them into the low-memory variables of the screen
        INCLUDE   macii2/OPENSDRVR.s             ; $0008D0 Opens the driver of a card
        INCLUDE   macii2/OPNVIDDEFLT.s           ; $000928 Tries to start the video card that the user selected as the main screen
        INCLUDE   macii2/INITVIDDEFLT.s          ; $000974 Makes the graphics device of the main screen
        INCLUDE   macii2/ADDVIDDEVICE.s          ; $0009B0 Makes a graphics device for one more video card, and puts it at the end of the device list
        INCLUDE   macii2/GETDEFVIDMODE.s         ; $0009F6 Gives the video mode that the user selected for a card
        INCLUDE   macii2/INITDEFGAMMA.s          ; $000A4E Gives the gamma table of the ROM to the driver of a screen
        INCLUDE   macii2/INITDUMMYSCREEN.s       ; $000AA0 Makes a screen of 32 x 32 pixels in RAM, and a graphics device for it
        INCLUDE   macii2/FROVIDEO.s              ; $000B58 Starts the main screen
        INCLUDE   se800k/InitCrsrVars.s          ; $000BA8 Clears the low-memory variables of the cursor, from $0800 to $08F1
        INCLUDE   macii2/InitCrsrMgr.s           ; $000BB8 Starts the cursor

; Set-up of traps, memory, resources, slots and files, and the boot (OS/StartMgr/StartBoot.a)
        INCLUDE   macii2/GNEFilter.s             ; $000C3E Flashes the apple in the menu bar after the alarm
        INCLUDE   se800k/InitDispatcher.s        ; $000D0A Unpacks the trap table from ROM to RAM. BadTrap, for a trap without a routine
        INCLUDE   macii2/InitIOMgr.s             ; $000D9E Starts the Device Manager
        INCLUDE   se800k/InitMemMgr.s            ; $000E04 Sets the constants of the Memory Manager
        INCLUDE   se800k/InitRSRCMgr.s           ; $000E22 Starts the Resource Manager with the map of the ROM
        INCLUDE   macii2/INITSLOTS.s             ; $000E32 Starts the queues for the slots, the Deferred Task Manager and the Slot Manager
        INCLUDE   se800k/InitTimerMgr.s          ; $000E80 Makes the variables of the Time Manager
        INCLUDE   macii2/GOOFYDOEJECT.s          ; $000E92 A jump to DoEject
        INCLUDE   macii2/MYBOOT.s                ; $000E96 BootMe: boots the system from a disk
        INCLUDE   macii2/centerRect.s            ; $001298 Moves a rectangle to the middle of another one
        INCLUDE   se800k/MouseInit.s             ; $0012CA Sets the speed of the mouse
        INCLUDE   macii2/OPENBDRVRS.s            ; $001310 Executes the boot code of a card, from its sResource sBoot
        INCLUDE   macii2/OPENSLOTS.s             ; $001370 Opens the drivers of all cards
        INCLUDE   se800k/InitFS.s                ; $001408 Starts the file system
        INCLUDE   se800k/InitEvents.s            ; $0014F2 Makes the event queue

; Search for a start-up device, Happy Mac and disk icons (OS/StartMgr/StartSearch.a)
        INCLUDE   macii2/FindStartupDevice.s     ; $00151C Looks for a disk with boot blocks
        INCLUDE   se800k/GetDefaultStartup.s     ; $00155A The trap _GetDefaultStartup: reads the default startup disk from the parameter RAM
        INCLUDE   se800k/SetDefaultStartup.s     ; $001564 The trap _SetDefaultStartup: writes the default startup disk to the parameter RAM
        INCLUDE   macii2/GETOSDEFAULT.s          ; $00156E The trap _GetOSDefault: reads the type of the operating system from the parameter RAM
        INCLUDE   macii2/SETOSDEFAULT.s          ; $001578 The trap _SetOSDefault: writes the type of the operating system to the parameter RAM
        INCLUDE   macii2/GETVIDEODEFAULT.s       ; $001582 The trap _GetVideoDefault: reads the main screen from the parameter RAM
        INCLUDE   macii2/SETVIDEODEFAULT.s       ; $00158C The trap _SetVideoDefault: writes the main screen to the parameter RAM
        INCLUDE   se800k/InternalWait.s          ; $001596 The trap _InternalWait: controls the wait for the internal hard disk
        INCLUDE   macii2/EmbarkOnSearch.s        ; $0015BE Sets the registers for the search in FindStartupDevice
        INCLUDE   macii2/WaitForInternal.s       ; $0015EA Waits for the internal hard disk
        INCLUDE   macii2/LOADSLOTDRVRS.s         ; $00166C If the default startup disk is on a card, executes the boot code of this card
        INCLUDE   macii2/LoadDrivers.s           ; $0016D6 Loads the drivers from the SCSI disks
        INCLUDE   se800k/PlanStrategy.s          ; $0016F4 Accepts more drives after the first search
        INCLUDE   se800k/FindNextCandidate.s     ; $001700 Finds the next drive that the search can use
        INCLUDE   se800k/NextDQEntry.s           ; $001714 Goes to the next element of the drive queue
        INCLUDE   se800k/SelectDevice.s          ; $001724 Makes a drive the startup drive
        INCLUDE   se800k/CheckMouseEject.s       ; $001742 Ejects the disk if the mouse button is down
        INCLUDE   se800k/GetStartupInfo.s        ; $00174E Reads the boot blocks of a disk, and examines their signature
        INCLUDE   se800k/ReactToFailure.s        ; $00176E Selects what to do with a drive that has no good boot blocks
        INCLUDE   se800k/VisualUpdate.s          ; $00178A Changes the disk icon in the center of the screen. EnableXFlash tells it to show the X (not in Apple's map)
        INCLUDE   se800k/ShowSuccess.s           ; $0017CC Draws the Happy Mac, after the search finds a good disk
        INCLUDE   se800k/EjectMe.s               ; $0017E0 Ejects the disk of the drive in the parameter block
        INCLUDE   se800k/IsReject.s              ; $0017EE Looks in BootMask for a drive that is not permitted
        INCLUDE   macii2/IsItFlopOrDef.s         ; $001800 The test for the first search
        INCLUDE   se800k/IsItFloppy.s            ; $001816 Examines if a drive is a floppy drive
        INCLUDE   se800k/IsItHD20.s              ; $00181E Examines if a drive is an HD20 hard disk
        INCLUDE   se800k/IsItSCSI.s              ; $001826 Examines if a drive is a SCSI disk
        INCLUDE   se800k/IsItAnything.s          ; $00183A The test that accepts each drive
        INCLUDE   macii2/NeverAgain.s            ; $00183E Removes a drive from the search: it clears the bit of the drive in BootMask
        INCLUDE   se800k/InBootMask.s            ; $001854 Examines if BootMask has a bit for a drive
        INCLUDE   se800k/ShowDeviceFail.s        ; $001872 Tells VisualUpdate to show the X, if the bad drive is a floppy drive
        INCLUDE   macii2/HappyMac.s              ; $00187E Draws one of the 4 icons of the start in the middle of the screen (not in Apple's map)
        INCLUDE   macii2/ERASEMYICON.s           ; $0018A4 Fills the place of the icon in the middle of the screen with the gray of the desktop
        INCLUDE   macii2/PLOTMYICON.s            ; $0018BE Draws an icon in the middle of the main screen
        INCLUDE   macii2/PLOTICNN.s              ; $0018D4 Draws an icon with its mask into a rectangle of the current port
        INCLUDE   macii2/PSHICNRECT.s            ; $001924 Puts a rectangle of 32 x 32 pixels in the middle of the main screen on the stack
        INCLUDE   macii2/HAPPYICON.s             ; $001948 The picture of the Happy Mac, and the disk icons (not in Apple's map)
        INCLUDE   se800k/GetTimeout.s            ; $001D48 Selector 0 of _InternalWait: gives the maximum wait
        INCLUDE   se800k/SetTimeout.s            ; $001D52 Selector 1 of _InternalWait: sets the maximum wait
        INCLUDE   se800k/GetWaitFlags.s          ; $001D6E Selector 2 of _InternalWait: gives the wait flags
        INCLUDE   se800k/SetWaitFlags.s          ; $001D78 Selector 3 of _InternalWait: sets the wait flags
        INCLUDE   se800k/DisableDynWait.s        ; $001D8E Selector 4 of _InternalWait: the start does not wait
        INCLUDE   se800k/EnableDynWait.s         ; $001DA0 Selector 5 of _InternalWait: the start waits
        INCLUDE   se800k/DisablePermWait.s       ; $001DB2 Selector 6 of _InternalWait: sets the mark for a crash of the disk driver
        INCLUDE   se800k/EnablePermWait.s        ; $001DC4 Selector 7 of _InternalWait: clears the mark of DisablePermWait
        INCLUDE   se800k/GetRawTimeOut.s         ; $001DD6 Reads the byte with the time and the wait flags from the parameter RAM
        INCLUDE   se800k/SetRawTimeOut.s         ; $001DE8 Writes the byte with the time and the wait flags to the parameter RAM

        INCLUDE   macii2/CritErr.s               ; $001DF8 Critical error screen (OS/StartMgr/StartFail.a) (not in Apple's map)

; Exception vectors and the system error handler (OS/StartMgr/StartErr.a, StartAlert.a)
        INCLUDE   macii2/SysErrInit.s            ; $00201C Puts the ROM's exception handlers into vectors 2-63
        INCLUDE   macii2/Debugger.s              ; $002066 A routine for the trap _Debugger, and DebugProlog
        INCLUDE   macii2/ToDeepShit.s            ; $0020B8 The CPU exceptions that have no other handler come here from the table GenExcps
        INCLUDE   macii2/GenExcps.s              ; $0020FA The entry points of the exception vectors, one BSR for each error
        INCLUDE   macii2/SystemError.s           ; $002120 The trap _SysError
        INCLUDE   macii2/AllocFakeRgns.s         ; $002186 The box with the bomb: DSErrorHandler with its routines, and MicroBug (not in Apple's map)

        INCLUDE   macii2/MEMTEST.s               ; $002806 The power-on tests, the test monitor, and the tests of the RAM and the ROM (OS/StartMgr/USTStartUp.a, USTTestMgr.a, STCritTests.a)
        INCLUDE   macii2/SWAPMMUMODE.s           ; $003A8A _SwapMMUMode, and the set-up of the address translation: 68851 or the 24-bit mode chip (not in Apple's map)

; Slot Manager: declaration ROMs, start-up, dispatcher (OS/SlotMgr/SlotMgr.a, SlotMgrInit.a)
        INCLUDE   macii2/SREADBYTE.s             ; $003BAA Reads a byte from an entry of an sResource list
        INCLUDE   macii2/SREADWORD.s             ; $003BC6 Reads a word from an entry of an sResource list
        INCLUDE   macii2/SREADLONG.s             ; $003BE2 Reads a long from the declaration ROM
        INCLUDE   macii2/SGETCSTRING.s           ; $003C00 Copies a string from the declaration ROM to a new block in RAM
        INCLUDE   macii2/SGETBLOCK.s             ; $003CA4 Copies an sBlock from the declaration ROM to a new block in RAM. An sBlock starts with its size, a long that counts itself
        INCLUDE   macii2/SFINDSTRUCT.s           ; $003CE8 Finds the data of an entry of an sResource list
        INCLUDE   macii2/SREADSTRUCT.s           ; $003CFA Copies a number of bytes from the declaration ROM to RAM
        INCLUDE   macii2/SREADINFO.s             ; $003D92 Copies the sInfo record of a slot to a buffer of the caller
        INCLUDE   macii2/SREADPRAMREC.s          ; $003DB6 Reads the 8 bytes of a slot in the parameter RAM of the clock chip
        INCLUDE   macii2/SPUTPRAMREC.s           ; $003DF8 Writes the bytes of a slot into the parameter RAM of the clock chip
        INCLUDE   macii2/SREADFHEADER.s          ; $003E3E Copies the format block of a card to a buffer
        INCLUDE   macii2/SNEXTSRSRC.s            ; $003E9A Finds the next sResource after a given one, in all slots
        INCLUDE   macii2/SNEXTTYPESRSRC.s        ; $003F10 Finds the next sResource of a given type, for example the next video device
        INCLUDE   macii2/SRSRCINFO.s             ; $003F82 Gives the data of one sResource, for example the reference number of its driver
        INCLUDE   macii2/SDISPOSEPTR.s           ; $003FE4 Disposes of a block that a call of the Slot Manager made
        INCLUDE   macii2/SCKCARDSTAT.s           ; $003FFC Tests if the card in a slot is good
        INCLUDE   macii2/SREADDRVRNAME.s         ; $004020 Makes the name of the driver of an sResource
        INCLUDE   macii2/SMACBOOT.s              ; $00408E Calls of the Slot Manager that use a different address mode
        INCLUDE   macii2/SFINDDEVBASE.s          ; $0040FC Calculates the address of a device on a card
        INCLUDE   macii2/STARTSDECLMGR.s         ; $004152 Starts the Slot Manager
        INCLUDE   macii2/INITSDECLMGR.s          ; $0041DC The call sInitSDeclMgr: makes the data of the Slot Manager
        INCLUDE   macii2/SPRIMARYINIT.s          ; $0044B4 Executes the start code (PrimaryInit) of each good card
        INCLUDE   macii2/SCARDCHANGED.s          ; $004564 Tells if a different card is in a slot since the last start
        INCLUDE   macii2/SEXEC.s                 ; $004580 Copies an SExecBlock from the declaration ROM of a card to RAM, executes it, and disposes of the copy
        INCLUDE   macii2/SOFFSETDATA.s           ; $0045E6 Finds an entry in an sResource list, and reads it
        INCLUDE   macii2/SREADPBSIZE.s           ; $004708 Finds an entry of an sResource list, and reads the first long of its data
        INCLUDE   macii2/SNEWPTR.s               ; $0047AA Makes a block that does not move
        INCLUDE   macii2/SCALCSTEP.s             ; $004808 Calculates the step register, 4 distances from a byte of a declaration ROM to the next
        INCLUDE   macii2/INITSRSRCTABLE.s        ; $0048D6 Makes the Slot Resource Table, with one record for each sResource of each good card
        INCLUDE   macii2/INITPRAMRECS.s          ; $004A78 Compares the card in each slot with its record in the parameter RAM
        INCLUDE   macii2/SSEARCHSRT.s            ; $004B86 Searches the Slot Resource Table for an sResource, or for the next one after it
        INCLUDE   macii2/SUPDATESRT.s            ; $004C00 Puts the reference number of a driver into the record of its sResource
        INCLUDE   macii2/SCALCSPOINTER.s         ; $004CF4 Adds an offset to an address in a declaration ROM
        INCLUDE   macii2/SGETDRIVER.s            ; $004D84 Loads the driver of an sResource into the system heap
        INCLUDE   macii2/SPTRTOSLOT.s            ; $004E4C Gets the number of the slot from an address in the declaration ROM of a card
        INCLUDE   macii2/SFINDSINFORECPTR.s      ; $004E9C Finds the sInfo record of a slot, in the block of INITSDECLMGR
        INCLUDE   macii2/SFINDSRSRCPTR.s         ; $004EC4 Finds the list of an sResource in the declaration ROM. It searches the directory of the card, and not the table in RAM
        INCLUDE   macii2/SDELETESRTREC.s         ; $004EDA Removes the record of an sResource from the Slot Resource Table
        INCLUDE   macii2/SBUSERRPROC.s           ; $004F28 The bus error routine of the Slot Manager
        INCLUDE   macii2/SLOTMANAGER.s           ; $004F44 The trap _SlotManager: finds the routine for a selector, and calls it with 24-bit addresses

; Sound Manager: queues, commands, modifiers, channels, _SndPlay (not in the SE)
        INCLUDE   macii2/CallPascal.s            ; $004FCE Lets the C code of the Sound Manager call a routine that has the Pascal form
        INCLUDE   macii2/TimerCode.s             ; $004FD6 The timer of the Sound Manager (not in Apple's map)
        INCLUDE   macii2/NewPtr.s                ; $0050C0 Glue for the C code of the Sound Manager: calls _NewPtr for a block of zeros in the current heap zone
        INCLUDE   macii2/NewSysPtr.s             ; $0050CA Glue for C: calls _NewPtr for a block of zeros in the system heap
        INCLUDE   macii2/DisposPtr.s             ; $0050D4 Glue for C: calls _DisposPtr
        INCLUDE   macii2/HLock.s                 ; $0050DC Glue for C: calls _HLock
        INCLUDE   macii2/HGetState.s             ; $0050E4 Glue for C: calls _HGetState
        INCLUDE   macii2/HSetState.s             ; $0050EC Glue for C: calls _HSetState
        INCLUDE   macii2/MemError.s              ; $0050F8 Glue for C: gives the error of the last call of the Memory Manager
        INCLUDE   macii2/StripAddress.s          ; $005100 Glue for C: calls _StripAddress, which removes the high byte
        INCLUDE   macii2/RecoverHandle.s         ; $005108 Glue for C: calls _RecoverHandle
        INCLUDE   macii2/WaitBit.s               ; $005112 Waits until a flag of a word is 1
        INCLUDE   macii2/inAppHeap.s             ; $005122 Tells if an address is in the heap of the application
        INCLUDE   macii2/SndAllOff.s             ; $00514C Sets bit 7 of port B of the VIA (VIA1 in the Mac II)
        INCLUDE   macii2/initGlobals.s           ; $005156 Makes the globals of the Sound Manager in the system heap, without a channel and with the timer off
        INCLUDE   macii2/insertInQueue.s         ; $005182 Puts a command at the end of the queue of a channel
        INCLUDE   macii2/nextFromQueue.s         ; $0051DA Takes the next command from the queue of a channel
        INCLUDE   macii2/ChannelModifier.s       ; $005232 Does the commands that control a channel
        INCLUDE   macii2/processCommandFrom.s    ; $00538C Sends a command through a list of modifiers, and at the end to ChannelModifier
        INCLUDE   macii2/processCommand.s        ; $0053F4 Sends a command to all modifiers, to the synthesizer and to ChannelModifier
        INCLUDE   macii2/processNextCommand.s    ; $00541A Takes the next command from the queue of a channel and sends it
        INCLUDE   macii2/sendEmptyCommand.s      ; $005452 Tells the synthesizer with an emptyCmd that the queue of the channel is empty
        INCLUDE   macii2/tickleModifier.s        ; $005484 Sends a tickleCmd to a modifier, because its time is over
        INCLUDE   macii2/findModifier.s          ; $0054AA Looks in all channels for a modifier stub with this code
        INCLUDE   macii2/disposChannel.s         ; $0054F6 Takes a channel out of the list and releases its stubs, and also its record if sfMade is 1
        INCLUDE   macii2/checkChannel.s          ; $0055AC Tests if a channel is usable: its address is not NIL, and its queue has a length
        INCLUDE   macii2/pumpResource.s          ; $0055C8 Plays the list in an 'snd ' resource: it adds each modifier to the channel, and then puts each command into the queue
        INCLUDE   macii2/OnTimeInterrupt.s       ; $00565C Does the work of the Sound Manager at interrupt level
        INCLUDE   macii2/SNDAPPDEAD.s            ; $005746 Releases each sound channel that has its record in the heap of the application
        INCLUDE   macii2/SNDDOCOMMAND.s          ; $005782 _SndDoCommand: puts a command at the end of the queue of a channel
        INCLUDE   macii2/SNDDOIMMEDIATE.s        ; $005808 _SndDoImmediate: sends a command to the modifiers and the synthesizer now, before all commands in the queue
        INCLUDE   macii2/SNDADDMODIFIER.s        ; $005850 _SndAddModifier: puts a modifier before all other modifiers of a channel, and sends it an initCmd
        INCLUDE   macii2/SNDNEWCHANNEL.s         ; $005984 _SndNewChannel: prepares a channel and puts it at the start of the list
        INCLUDE   macii2/SNDDISPOSECHANNEL.s     ; $005A5E _SndDisposeChannel: sends a quietCmd to a channel, waits until it went through all modifiers, and then releases the channel
        INCLUDE   macii2/SNDPLAY.s               ; $005AEE _SndPlay: plays an 'snd ' resource
        INCLUDE   macii2/SNDCONTROL.s            ; $005C00 The trap _SndControl: sends a command to a 'snth' resource without a channel

; Queues of slot interrupts and deferred tasks (OS/SlotMgr/SlotInterrupts.a, DeferredTaskMgr.a)
        INCLUDE   macii2/SINTCORE.s              ; $005CAC The queues for the slot interrupts, and the traps _SIntInstall and _SIntRemove
        INCLUDE   macii2/DTCORE.s                ; $005DB2 The trap _DTInstall: puts a deferred task into the queue DTQueue

; The traps _SysBeep, _Enqueue and _Dequeue, and the start-up beep (OS/Beep/BootBeep.a, OS/Queue.a)
        INCLUDE   macii2/SystemBeep.s            ; $005DCA The trap _SysBeep, and the sounds of the start-up (not in Apple's map)
        INCLUDE   se800k/QSTUFF.s                ; $006004 The traps _Enqueue and _Dequeue, and InitQueue (OS/Queue.a)

; Interrupt handlers, VBL tasks, deferred tasks (OS/InterruptHandlers.a, VerticalRetraceMgr.a)
        INCLUDE   macii2/IntHnd.s                ; $00607C Interrupt handlers, _PowerOff, and VDISPTCH for the deferred tasks (OS/InterruptHandlers.a)
        INCLUDE   macii2/VBLCORE.s               ; $006344 The traps _VInstall and _VRemove, and the VBL tasks of the slots (OS/VerticalRetraceMgr.a)

        INCLUDE   macii2/DSPATCH.s               ; $0064BA A-trap dispatcher, trap addresses, cache flush (OS/TrapDispatcher/Dispatch.a)
        INCLUDE   macii2/IOCORE.s                ; $006600 Device Manager (OS/DeviceMgr.a)
        INCLUDE   macii2/KBDMNGR.s               ; $006D80 Apple Desktop Bus Manager, keyboard and mouse (OS/ADBMgr/ADBMgr.a)
        INCLUDE   macii2/Events.s                ; $00796C Operating System Event Manager (OS/OSEventMgr.a)
        INCLUDE   macii2/SCSIBoots.s             ; $007AD4 Start-up from SCSI disks (OS/SCSIMgr/SCSIBoot.a)
        INCLUDE   macii2/TURBOFS.s               ; $007D3C File system: the calls, the Disk Switch alert, volumes and files (OS/HFS/TFS*.a, MFS*.a)

; File system: volume space and file extents (OS/HFS/VSM.a, FXM.a)
        INCLUDE   se800k/VSM.s                   ; $00AD46 File system: volume space (OS/HFS/VSM.a)
        INCLUDE   se800k/FXM.s                   ; $00B014 File system: file extents (OS/HFS/FXM.a)

; File system: the catalog (OS/HFS/CMSvcs.a, CMMaint.a)
        INCLUDE   se800k/CMSVCS.s                ; $00B5D6 File system: the calls of the catalog (OS/HFS/CMSVCS.a)
        INCLUDE   se800k/CMMAINT.s               ; $00BB64 File system: keys and searches of the catalog (OS/HFS/CMMAINT.a)
        INCLUDE   se800k/BTSVCS.s                ; $00BC6A File system: the calls of the B*-trees (OS/HFS/BTSVCS.a)

; File system: B*-trees (OS/HFS/BTSvcs.a, BTAlloc.a, BTMaint1-2.a)
        INCLUDE   se800k/BTALLOC.s               ; $00C3BC File system: used and free nodes of a B*-tree (OS/HFS/BTALLOC.a)
        INCLUDE   se800k/BTMAINT1.s              ; $00C68C File system: search in a B*-tree, and moves of records between nodes (OS/HFS/BTMAINT1.a)
        INCLUDE   se800k/BTMAINT2.s              ; $00C8C4 File system: small routines for one node of a B*-tree (OS/HFS/BTMAINT2.a)

; File system: block cache and disk access (OS/HFS/Cache.a, CacheIO.a)
        INCLUDE   macii2/CACHE.s                 ; $00CCB2 File system: block cache (OS/HFS/Cache.a)
        INCLUDE   se800k/CacheIO.s               ; $00D1C2 File system: disk access (OS/HFS/CacheIO.a)

        INCLUDE   macii2/LOADER.s                ; $00D356 Segment Loader (Toolbox/SegmentLoader/SegmentLoader.a)

; Strings, parameter RAM, date and other utilities (OS/SysUtil.a, Clock.a)
        INCLUDE   macii2/SYSUTIL.s               ; $00D6B4 Strings, parameter RAM, date and other utilities (OS/SysUtil.a)
        INCLUDE   se800k/CLOCK.s                 ; $00DD52 The clock chip and its parameter RAM (OS/Clock.a)

; Memory Manager (OS/MemoryMgr/MemoryMgr.a, MemoryMgrInternal.a)
        INCLUDE   macii2/HEAP.s                  ; $00DE68 Memory Manager: the traps (OS/MemoryMgr/MemoryMgr.a)
        INCLUDE   macii2/HEAPGUTS.s              ; $00E590 Memory Manager: the internal routines (OS/MemoryMgr/MemoryMgrInternal.a)
        INCLUDE   macii2/BLOCK2.s                ; $00EEA2 The trap _BlockMove: copies a block of memory

        INCLUDE   macii2/MISCMGR.s               ; $00F0BE Toolbox Event Manager (Toolbox/ToolboxEventMgr/ToolboxEventMgr.a)
        INCLUDE   macii2/WMGR.s                  ; $00F3B0 Window Manager, with color windows (Toolbox/WindowMgr/WindowMgr.a)
        INCLUDE   macii2/MMGR.s                  ; $0109BE Menu Manager, with submenus and color tables of menus, and _PlotIcon (Toolbox/MenuMgr/MenuMgr.a)
        INCLUDE   macii2/CMGR.s                  ; $011C36 Control Manager (Toolbox/ControlMgr/ControlMgr.a)
        INCLUDE   macii2/RMGR.s                  ; $012296 Resource Manager (Toolbox/ResourceMgr/ResourceMgr.a)
        INCLUDE   macii2/DMGR.s                  ; $01382E Dialog Manager (Toolbox/DialogMgr/DialogMgr.a)
        INCLUDE   macii2/BYTES.s                 ; $014902 Munger, copies of handles, MacApp method calls and fixed-point numbers (Toolbox/Munger/Munger.a)

; Desk Manager, and calls that get objects from resources (Toolbox/DeskMgr/DeskMgr.a,
; Toolbox/GetMgr/GetMgr.a)
        INCLUDE   macii2/DESKMGR.s               ; $014F94 Desk Manager (Toolbox/DeskMgr/DeskMgr.a)
        INCLUDE   macii2/GMGR.s                  ; $015298 Calls that get objects from resources (Toolbox/GetMgr/GetMgr.a)

        INCLUDE   macii2/TEXTEDIT.s              ; $015518 TextEdit (Toolbox/TextEdit/TextEdit.a, StyledTextEdit.a)

; Scrap Manager and printing glue (Toolbox/ScrapMgr/ScrapMgr.a, Toolbox/Printing/PrintGlue.a)
        INCLUDE   macii2/SCRAPMGR.s              ; $0175A8 Scrap Manager (Toolbox/ScrapMgr/ScrapMgr.a)
        INCLUDE   macii2/PrGlue.s                ; $01778E Printing glue (Toolbox/Printing/PrintGlue.a)

        INCLUDE   macii2/FontManager.s           ; $017A0C Font Manager (Toolbox/FontMgr/FontMgr.a)

; Color QuickDraw: graphics devices (QuickDraw/GDevice.a)
        INCLUDE   macii2/BLOCKHEAD.s             ; $018DA2 The trap _NewGDevice: makes a graphics device with all its blocks in the system heap
        INCLUDE   macii2/DISPOSGDEVICE.s         ; $018E3C The trap _DisposGDevice: disposes of a graphics device and all its blocks
        INCLUDE   macii2/INITGDEVICE.s           ; $018E84 The trap _InitGDevice: puts a video device into a mode, and fills in its record for this mode
        INCLUDE   macii2/GETDEVPIXMAP.s          ; $018FC0 Fills in a pixel map for a video mode, with the data in the declaration ROM of the card
        INCLUDE   macii2/CHECKDEVICES.s          ; $019142 Puts all screens in the state that the user selected in the Control Panel
        INCLUDE   macii2/GETGDEVICE.s            ; $01943E The trap _GetGDevice: gives the current graphics device
        INCLUDE   macii2/SETGDEVICE.s            ; $019446 The trap _SetGDevice: makes a graphics device the current one
        INCLUDE   macii2/GETDEVICELIST.s         ; $01944E The trap _GetDeviceList: gives the first graphics device of the list
        INCLUDE   macii2/GETMAINDEVICE.s         ; $019456 The trap _GetMainDevice: gives the graphics device of the screen with the menu bar
        INCLUDE   macii2/GETNEXTDEVICE.s         ; $01945E The trap _GetNextDevice: gives the device after another one in the list
        INCLUDE   macii2/TESTDEVICEATTRIBUTE.s   ; $01946A The trap _TestDeviceAttribute: tests one bit of gdFlags
        INCLUDE   macii2/SETDEVICEATTRIBUTE.s    ; $019480 The trap _SetDeviceAttribute: sets or clears one bit of gdFlags
        INCLUDE   macii2/GETMAXDEVICE.s          ; $01949E The trap _GetMaxDevice: finds the active screen with the most bits for each pixel that a rectangle touches
        INCLUDE   macii2/GETDEVPIX.s             ; $0194FA Gives the pixel map of the current graphics device

; QuickDraw: text calls and measurement of text (QuickDraw/Text.a)
        INCLUDE   macii2/StdText.s               ; $019508 The standard routine for text
        INCLUDE   se800k/CallText.s              ; $019794 Draws text with the text routine of the current port
        INCLUDE   macii2/TextFace.s              ; $0197B4 Sets the style of the text. DrawChar and CharWidth
        INCLUDE   macii2/TextFont.s              ; $0197E8 Sets the font number, the mode and the size of the text
        INCLUDE   se800k/SpaceExtra.s            ; $019804 Sets the extra width of each space character. DrawString and DrawText
        INCLUDE   se800k/StringWidth.s           ; $01983A Gives the width of a Pascal string in pixels
        INCLUDE   macii2/TextWidth.s             ; $01984A Gives the width of some characters in pixels
        INCLUDE   macii2/StdTxMeas.s             ; $0198B0 The trap _StdTxMeas, the standard routine to measure text
        INCLUDE   macii2/MeasureText.s           ; $019978 The trap _MeasureText: gives the position of each character in a text, from the start of the text
        INCLUDE   macii2/GetFontInfo.s           ; $019A74 Gives the ascent, descent, maximum width and leading of the current font
        INCLUDE   macii2/CALCCHAREXTRA.s         ; $019B16 Calculates the extra width of each character
        INCLUDE   macii2/CHAREXTRA.s             ; $019B6C The trap _CharExtra: sets the extra width of each character but the space, in the current port

; QuickDraw: lines and the pen (QuickDraw/Lines.a, PutLine.a)
        INCLUDE   macii2/StdLine.s               ; $019B98 The standard routine for lines
        INCLUDE   se800k/LineTo.s                ; $019C6E Draws a line from the pen to a point and moves the pen there
        INCLUDE   se800k/Line.s                  ; $019C84 Draws a line from the pen
        INCLUDE   macii2/MoveTo.s                ; $019C9C Moves the pen to a point
        INCLUDE   macii2/MOVE.s                  ; $019CB4 Moves the pen by a distance
        INCLUDE   macii2/DoLine.s                ; $019CC8 Draws one line for StdLine and for the lines of a polygon, and moves the pen to its end
        INCLUDE   se800k/HidePen.s               ; $019D50 Hides the pen. ShowPen shows it again
        INCLUDE   macii2/GetPenState.s           ; $019D60 Gives the location, size, mode and pattern of the pen. SetPenState sets them
        INCLUDE   se800k/GetPen.s                ; $019DD4 Gives the location of the pen, in the local coordinates of the port
        INCLUDE   se800k/PenSize.s               ; $019DE4 Sets the width and the height of the pen
        INCLUDE   se800k/PenMode.s               ; $019DF2 Sets the transfer mode of the pen
        INCLUDE   macii2/PenPat.s                ; $019DF8 Sets the pattern of the pen. PenNormal sets the pen to its usual state
        INCLUDE   macii2/PutLine.s               ; $019E3A Changes a line into inversion points and adds them to the points of an open region

        INCLUDE   macii2/DrText.s                ; $019F28 QuickDraw: code that draws characters (QuickDraw/DrawText.a)

; Cursor in black and white and in color, mouse movement (QuickDraw/CCrsrCore.a)
        INCLUDE   macii2/CRSRCORE.s              ; $01AB94 Cursor: its image and mouse movement, screen calls, PinRect (QuickDraw/CCrsrCore.a)
        INCLUDE   macii2/SETCRSRDATA.s           ; $01B2F6 Puts the data of a screen into low memory for the cursor routines
        INCLUDE   macii2/ALLOCCRSR.s             ; $01B352 Makes the cursor record at the first call, and the memory for the expanded cursor of each active screen

        INCLUDE   macii2/BitBlt.s                ; $01B4BA QuickDraw: bit transfer of rectangles with its loops for each mode (QuickDraw/BitBlt.a)
        INCLUDE   macii2/DrawLine.s              ; $01C13E QuickDraw: code that draws lines (QuickDraw/DrawLine.a)
        INCLUDE   macii2/RgnBlt.s                ; $01C76C QuickDraw: bit transfer through regions with its loops for each mode (QuickDraw/RgnBlt.a)

; QuickDraw: rectangles (QuickDraw/Rects.a)
        INCLUDE   macii2/StdRect.s               ; $01D0DA The standard routine for rectangles
        INCLUDE   macii2/STDDEVLOOP.s            ; $01D15C Draws a shape on each screen that it touches
        INCLUDE   macii2/PINIT.s                 ; $01D312 Corrects a coordinate after a subtraction with overflow
        INCLUDE   macii2/PushVerb.s              ; $01D328 Pushes the transfer mode and the pattern for a verb
        INCLUDE   macii2/FillRect.s              ; $01D37C The calls that draw rectangles
        INCLUDE   macii2/DrawRect.s              ; $01D3C2 Fills a rectangle with a pattern, in the clip region and the visible region of the port
        INCLUDE   macii2/FRMRECT.s               ; $01D406 Draws the outline of a rectangle with the pen of the port
        INCLUDE   se800k/SetRect.s               ; $01D500 Makes a rectangle from its 4 sides
        INCLUDE   se800k/EqualRect.s             ; $01D50E Tells if 2 rectangles have the same 4 coordinates
        INCLUDE   se800k/EmptyRect.s             ; $01D528 Tells if a rectangle contains no pixels
        INCLUDE   se800k/OffsetRect.s            ; $01D542 Moves a rectangle
        INCLUDE   se800k/InsetRect.s             ; $01D554 Moves each side of a rectangle to its center
        INCLUDE   macii2/SectRect.s              ; $01D566 Calculates the rectangle that 2 or more rectangles have in common
        INCLUDE   se800k/UnionRect.s             ; $01D5FE Calculates the smallest rectangle that contains 2 rectangles or 2 points
        INCLUDE   macii2/PtInRect.s              ; $01D672 Tells if a point is in a rectangle
        INCLUDE   macii2/PutRect.s               ; $01D6A0 Adds the 4 corners of a rectangle to the points of an open region

; QuickDraw: cursor calls, bits, random numbers, modes, pixels (QuickDraw/LCursor.a, QDUtil.a)
        INCLUDE   macii2/ALLOCCURSOR.s           ; $01D6F8 Makes the data of the color cursor for each screen, in the depth that the screen has at this time
        INCLUDE   macii2/InitCursor.s            ; $01D706 Sets the cursor to the arrow of QuickDraw and makes it visible, with level 0
        INCLUDE   se800k/SetCursor.s             ; $01D718 Changes the image of the cursor
        INCLUDE   macii2/SETCCURSOR.s            ; $01D734 Sets the cursor to a color cursor
        INCLUDE   se800k/HideCursor.s            ; $01D742 Hides the cursor and subtracts 1 from its level
        INCLUDE   se800k/ShowCursor.s            ; $01D748 Adds 1 to the level of the cursor, and shows the cursor when the level gets to 0
        INCLUDE   se800k/ShieldCursor.s          ; $01D74E Hides the cursor if it is in a rectangle
        INCLUDE   se800k/ObscureCursor.s         ; $01D77E Hides the cursor until the mouse moves
        INCLUDE   se800k/BitNot.s                ; $01D784 Gives the value with each bit inverted
        INCLUDE   se800k/BitAnd.s                ; $01D78C Logical operations with long words: BitAnd, BitXor, BitOr and BitShift
        INCLUDE   se800k/BitTst.s                ; $01D7BC Calls for one bit in memory: BitTst, BitSet and BitClr
        INCLUDE   se800k/Random.s                ; $01D7EC Gives a pseudorandom integer from -32767 to 32767
        INCLUDE   macii2/ForeColor.s             ; $01D83E Sets the colors and the color plane of the current port. PortLong and PortWord write one field
        INCLUDE   se800k/GetMaskTab.s            ; $01D8A8 The masks for the left and the right edge of a row
        INCLUDE   macii2/ARITHMODE.s             ; $01D932 The transfer modes for 1 bit that replace the arithmetic modes
        INCLUDE   macii2/ColorMap.s              ; $01D93A Prepares the mode, the pattern and the colors for a transfer
        INCLUDE   macii2/GETCPIXEL.s             ; $01DBD2 Gets the color of a pixel of the current port. GetPixel tells if a pixel is black
        INCLUDE   se800k/StuffHex.s              ; $01DCA6 Writes the bytes that a string of hexadecimal digits gives into memory

; QuickDraw: loops that fill one row of pixels, for each mode (QuickDraw/QDUtil.a)
        INCLUDE   macii2/XorSlab.s               ; $01DCE0 Inverts the pixels from a left to a right coordinate in one row of a mask
        INCLUDE   macii2/DrawSlab.s              ; $01DD26 Draws one row between 2 coordinates. SlabMode and FastSlabMode select its loop

; QuickDraw: globals, ports, coordinates, clip (QuickDraw/GrafAsm.a)
        INCLUDE   macii2/COPYHANDLE.s            ; $01E3F0 Copies the data of one handle into another handle
        INCLUDE   macii2/NewHandle.s             ; $01E41A Gets a relocatable block for QuickDraw. SetHSize changes the size of a block
        INCLUDE   macii2/InitGraf.s              ; $01E450 Starts QuickDraw for a program
        INCLUDE   macii2/NEWPORT.s               ; $01E5BC Gives a new port its 2 regions, visRgn and clipRgn
        INCLUDE   macii2/OpenPort.s              ; $01E5DC Opens a port of the old kind, with a bitmap
        INCLUDE   macii2/InitPort.s              ; $01E5EA Gives each field of an old port its start value, and makes the port the current one
        INCLUDE   macii2/INITSHARED.s            ; $01E634 Makes a port the current one, and fills the fields that the 2 types of port share
        INCLUDE   se800k/SetStdProcs.s           ; $01E692 Fills a QDProcs record with the standard drawing routines
        INCLUDE   macii2/SETSTDCPROCS.s          ; $01E6CC Fills a CQDProcs record, the list of drawing routines for a color port
        INCLUDE   macii2/LocalToGlobal.s         ; $01E6EC Local and global coordinates, AddPt, SubPt, SetPort and GetPort
        INCLUDE   se800k/GrafDevice.s            ; $01E75E Sets the device number of the current port
        INCLUDE   macii2/SetPortBits.s           ; $01E764 Gives the current port a different bitmap. BackPat sets the background pattern
        INCLUDE   se800k/PortSize.s              ; $01E7A6 Changes the size of portRect in the current port
        INCLUDE   macii2/MovePortTo.s            ; $01E7C6 Moves portRect of the current port. SetOrigin and ClipRect
        INCLUDE   se800k/SetClip.s               ; $01E84A Copies a region into the clip region of the current port. GetClip does the opposite
        INCLUDE   se800k/SetPt.s                 ; $01E86A Makes a point from 2 coordinates
        INCLUDE   se800k/EqualPt.s               ; $01E874 Tells if 2 points are equal
        INCLUDE   macii2/INSPORTLIST.s           ; $01E880 Adds a port to PortList, the list of all open ports
        INCLUDE   macii2/DELPORTLIST.s           ; $01E8AA Takes a port out of PortList
        INCLUDE   macii2/ONEBITCTABLE.s          ; $01E8DA Makes a color table for pixels of 1 bit: 0 is white and 1 is black
        INCLUDE   macii2/PORTTOMAP.s             ; $01E8FC Finds the bitmap or the pixel map of a port. BITSTOMAP does this for the address of a bitmap

; Color QuickDraw: color ports, color tables, pixel maps (QuickDraw/ColorAsm.a, ColorMgr.a)
        INCLUDE   macii2/OPENCPORT.s             ; $01E912 Opens a color port
        INCLUDE   macii2/INITCPORT.s             ; $01E948 Gives each field of a color port its start value, and makes the port the current one
        INCLUDE   macii2/INITCOLORSTUFF.s        ; $01E982 Gives the fields that only a color port has their start values
        INCLUDE   macii2/CLOSECPORT.s            ; $01EA00 Closes a port
        INCLUDE   macii2/SETCPORTPIX.s           ; $01EA64 Gives the current color port a different pixel map
        INCLUDE   macii2/GETCTABLE.s             ; $01EA78 Gets a copy of a color table from a resource 'clut'
        INCLUDE   macii2/NEWCTAB.s               ; $01EAC0 Makes a block for a color table with 2 entries
        INCLUDE   macii2/DISPOSCTABLE.s          ; $01EAD0 The trap _DisposCTable: releases the memory of a color table
        INCLUDE   macii2/GETCTSEED.s             ; $01EAD8 Gives a new seed for a color table
        INCLUDE   macii2/OPENPIXMAP.s            ; $01EAFE Makes the blocks for a pixel map and its color table
        INCLUDE   macii2/NEWPIXMAP.s             ; $01EB1E Makes a new pixel map with the fields of the current device
        INCLUDE   macii2/DISPOSPIXMAP.s          ; $01EB2E Frees a pixel map and its color table
        INCLUDE   macii2/INITPIXMAP.s            ; $01EB48 Copies the pixel map of the current device into a pixel map
        INCLUDE   macii2/COPYPIXMAP.s            ; $01EB78 Copies a pixel map into another pixel map
        INCLUDE   macii2/BITSTOPIX.s             ; $01EBA2 Makes a PixMap record from what a program gives as a bitmap. COPYPMAP copies a PixMap record
        INCLUDE   macii2/SETCPIXEL.s             ; $01ECB4 Gives one pixel a color
        INCLUDE   macii2/HILITECOLOR.s           ; $01ED08 Sets the highlight color of the current port
        INCLUDE   macii2/OPCOLOR.s               ; $01ED0C Sets the operand of the arithmetic transfer modes for the current port

; Color QuickDraw: color cursors, pixel patterns, dithering, color icons (QuickDraw/Patterns.a)
        INCLUDE   macii2/GETCCURSOR.s            ; $01ED2C Gets a color cursor from a resource 'crsr'
        INCLUDE   macii2/GETPIXPAT.s             ; $01ED3A Gets a pixel pattern from a resource 'ppat'
        INCLUDE   macii2/NEWPIXPAT.s             ; $01EE44 Makes a new pixel pattern with patType 1, a color pattern
        INCLUDE   macii2/DISPOSCCURSOR.s         ; $01EEAC Frees a pixel pattern or a color cursor with all its blocks
        INCLUDE   macii2/SETFILLPAT.s            ; $01EF16 Puts a pattern into the current port as the fill pattern
        INCLUDE   macii2/PENPIXPAT.s             ; $01EF4A Sets the pen, fill or background pattern of the current port to a pixel pattern
        INCLUDE   macii2/COPYPIXPAT.s            ; $01EFC0 Copies a pixel pattern into another one
        INCLUDE   macii2/OLDPATTONEW.s           ; $01F004 Puts a pattern of the old kind, 8 bytes, into a field that has the handle of a PixPat
        INCLUDE   macii2/PatExpand.s             ; $01F08A Makes the pattern for a drawing operation at the depth of the destination
        INCLUDE   macii2/PATCONVERT.s            ; $01F36A Changes the pixels of a color pattern or a color cursor to the depth and the color table of the current device
        INCLUDE   macii2/MAKESCALETBL.s          ; $01F49E Makes a table that gives the pixel for the current device for each pixel of a pixel map with a different depth or other colors
        INCLUDE   macii2/PATDITHER.s             ; $01F5BA Selects the 4 colors of a pattern from MAKERGBPAT for the current device
        INCLUDE   macii2/MAKERGBPAT.s            ; $01F710 Makes a pixel pattern that looks like one RGB color
        INCLUDE   macii2/GETCICON.s              ; $01F7C4 Gets a color icon from a resource 'cicn'
        INCLUDE   macii2/PLOTCICON.s             ; $01F886 Draws a color icon in a rectangle of the current port
        INCLUDE   macii2/DISPOSCICON.s           ; $01F914 Frees a color icon: the block of the icon, its color table and its pixels

; QuickDraw: pictures, opening, closing and drawing (QuickDraw/Pictures.a)
        INCLUDE   macii2/StdComment.s            ; $01F92E The standard routine for picture comments
        INCLUDE   macii2/StdGetPic.s             ; $01F98C The standard routine that reads data from a picture
        INCLUDE   macii2/StdPutPic.s             ; $01F9AC The standard routine that adds data to the open picture
        INCLUDE   macii2/STDOPCODEPROC.s         ; $01FA2A The standard routine for the opcodes that this QuickDraw does not know, $0100 to $FFFF. It skips the data of the opcode
        INCLUDE   se800k/PicComment.s            ; $01FA74 Puts a comment into the open picture
        INCLUDE   macii2/OPENCPICTURE.s          ; $01FA8A Starts the record of a picture of version 2, also if the current port is an old one
        INCLUDE   macii2/OpenPicture.s           ; $01FA98 Starts the record of a picture
        INCLUDE   macii2/ClosePicture.s          ; $01FBF8 Ends the record of a picture
        INCLUDE   se800k/KillPicture.s           ; $01FC60 Releases the memory of a picture
        INCLUDE   macii2/DrawPicture.s           ; $01FC68 Draws a picture into the current port, and scales it from its frame to a rectangle
        INCLUDE   macii2/PICITEM1.s              ; $01FDFE Plays one opcode of a picture

; QuickDraw: data of pictures, mapping of points (QuickDraw/Pictures.a, GetPmData.a)
        INCLUDE   macii2/GetUByte.s              ; $020790 Reads one byte of the picture as a number from 0 to 255
        INCLUDE   macii2/GetWord.s               ; $0207A2 Reads the next word of the picture
        INCLUDE   macii2/GetLong.s               ; $0207B2 Reads the next long of the picture
        INCLUDE   macii2/GetPicData.s            ; $0207C2 Reads the next bytes of the picture that DrawPicture plays
        INCLUDE   se800k/PutPicData.s            ; $0207F0 Adds bytes to the open picture
        INCLUDE   se800k/DPutPicByte.s           ; $020806 Adds one byte to the open picture
        INCLUDE   se800k/PutPicWord.s            ; $02081E Adds a word to the open picture
        INCLUDE   se800k/PutPicLong.s            ; $020830 Adds a long to the open picture
        INCLUDE   macii2/PutPicRect.s            ; $020840 Adds an opcode and a rectangle to the open picture
        INCLUDE   macii2/DPUTPICOP.s             ; $020884 Adds an opcode to the open picture
        INCLUDE   macii2/PutPicRgn.s             ; $0208B8 Adds a region or a polygon to the open picture
        INCLUDE   macii2/PUTPICPAD.s             ; $0208D2 Adds a byte 0 to the open picture if its size is odd
        INCLUDE   se800k/PutPicPat.s             ; $0208F8 Adds a pattern to the open picture
        INCLUDE   macii2/PutPicVerb.s            ; $020904 Records the fields of the port that a verb uses, if they are different from the last state in the picture
        INCLUDE   macii2/UPDATEPAT.s             ; $0209F4 Records a pattern of the port in the open picture, if it is different from the last one
        INCLUDE   macii2/EQUALPAT.s              ; $020A9C Compares two color patterns: their pixels, type, 8 bytes, PixMap and colors
        INCLUDE   macii2/GETPICTABLE.s           ; $020B38 Reads a color table from the picture into a block and sets the size of the block
        INCLUDE   macii2/PUTPICTABLE.s           ; $020B74 Adds a color table to the open picture, with its seed, its flags and its size
        INCLUDE   macii2/GETPICPIXMAP.s          ; $020B9A Reads a PixMap and its color table from the picture
        INCLUDE   macii2/PUTPICPIXMAP.s          ; $020BCE Adds a PixMap and its color table to the open picture
        INCLUDE   macii2/GETPICPIXPAT.s          ; $020BFE Reads a color pattern from the picture. PUTGRAY makes a gray pattern for an RGB color
        INCLUDE   macii2/PUTPICPIXPAT.s          ; $020D2A Adds a color pattern to the open picture
        INCLUDE   macii2/GETPMDATA.s             ; $020DB0 Reads the pixels of a PixMap or BitMap from the picture
        INCLUDE   macii2/PUTPMDATA.s             ; $020E48 Adds the pixels of a PixMap or BitMap to the open picture, row by row
        INCLUDE   macii2/CheckPic.s              ; $020EF2 The start of each standard drawing routine
        INCLUDE   macii2/ScalePt.s               ; $02110C Scales a width and a height from one rectangle to a different one
        INCLUDE   macii2/MapPt.s                 ; $021160 Maps a point from one rectangle to a different one
        INCLUDE   macii2/MAPFIXPT.s              ; $0211BE Maps a point with Fixed coordinates from one rectangle to a different one
        INCLUDE   macii2/MapRect.s               ; $021214 Maps a rectangle from one rectangle to a different one
        INCLUDE   macii2/MapRatio.s              ; $02122C Changes the fraction of a text scale to an equal one that has the size of a rectangle as its denominator

; QuickDraw: round rectangles and polygons (QuickDraw/RRects.a, Polygons.a, QuickPolys.a)
        INCLUDE   macii2/StdRRect.s              ; $021274 The standard routine for round rectangles
        INCLUDE   macii2/FrameRoundRect.s        ; $021328 The calls that draw round rectangles
        INCLUDE   macii2/StdPoly.s               ; $021372 The standard routine that draws a polygon with a verb
        INCLUDE   macii2/FramePoly.s             ; $021428 The calls that draw polygons
        INCLUDE   macii2/OpenPoly.s              ; $02146E Starts to record a polygon
        INCLUDE   macii2/ClosePoly.s             ; $0214A4 Ends the record of a polygon
        INCLUDE   se800k/KillPoly.s              ; $021514 Releases the memory of a polygon
        INCLUDE   se800k/OffsetPoly.s            ; $02151C Moves a polygon by a distance
        INCLUDE   macii2/MapPoly.s               ; $021538 Changes a polygon from the coordinates of one rectangle to those of a different rectangle
        INCLUDE   macii2/FrPoly.s                ; $021594 Draws the lines of a polygon with the pen: MoveTo to the first point, then DoLine to each subsequent point
        INCLUDE   macii2/DrawPoly.s              ; $0215D6 Fills a polygon

; QuickDraw: code that draws arcs, the steps of an oval (QuickDraw/DrawArc.a)
        INCLUDE   macii2/DrawArc.s               ; $02162E Draws all shapes of QuickDraw that have curves
        INCLUDE   macii2/InitOval.s              ; $021D7C Prepares the state record of an oval for its top row
        INCLUDE   se800k/BumpOval.s              ; $021E26 Calculates the left and the right edge of an oval for one row

        INCLUDE   macii2/StretchBits.s           ; $021E68 QuickDraw: bit transfer with a change of size or depth, and its loops (QuickDraw/Stretch.a)
        INCLUDE   macii2/SCALERTN.s              ; $023516 QuickDraw: gives a row of pixels a different depth or color table (QuickDraw/Stretch.a)

; QuickDraw: regions (QuickDraw/SeekRgn.a, Regions.a, SeekMask.a)
        INCLUDE   macii2/InitRgn.s               ; $023548 Prepares a region for SeekRgn, which gives the region one row at a time as bits
        INCLUDE   macii2/SeekRgn.s               ; $023582 Puts one row of a region into the buffer as bits
        INCLUDE   macii2/StdRgn.s                ; $0236AC The standard routine that draws a region with a verb
        INCLUDE   macii2/FrameRgn.s              ; $02373A The calls that draw regions
        INCLUDE   macii2/DrawRgn.s               ; $023780 Draws the area of a region with a mode and a pattern
        INCLUDE   macii2/FrRgn.s                 ; $0237DA Draws the edge of a region
        INCLUDE   se800k/NewRgn.s                ; $02384E Makes a new region that is empty
        INCLUDE   se800k/DisposeRgn.s            ; $023872 Releases the memory of a region
        INCLUDE   macii2/OpenRgn.s               ; $02387A Starts to record a region
        INCLUDE   macii2/CloseRgn.s              ; $0238AA Ends the record of a region
        INCLUDE   macii2/CopyRgn.s               ; $023908 Copies the data of a region into a different region
        INCLUDE   se800k/SetEmptyRgn.s           ; $023954 Makes a region empty
        INCLUDE   macii2/SetRectRgn.s            ; $023960 Makes a region that is a rectangle
        INCLUDE   se800k/RectRgn.s               ; $0239B8 Makes a region from a Rect
        INCLUDE   se800k/OffsetRgn.s             ; $0239C6 Moves a region by a distance
        INCLUDE   macii2/InsetRgn.s              ; $0239F8 Makes a region smaller or larger
        INCLUDE   se800k/EmptyRgn.s              ; $023A9A Tells if a region is empty
        INCLUDE   se800k/EqualRgn.s              ; $023AAA Tells if two regions are the same
        INCLUDE   macii2/SectRgn.s               ; $023AE8 Operations with 2 regions: SectRgn, UnionRgn, DiffRgn and XorRgn
        INCLUDE   macii2/PtInRgn.s               ; $023BE6 Tells if a pixel is in a region
        INCLUDE   macii2/RectInRgn.s             ; $023C44 Tells if a rectangle touches a region
        INCLUDE   macii2/TrimRect.s              ; $023CCE Tells if the intersection of a region and a rectangle is a rectangle, and gives this rectangle
        INCLUDE   macii2/MapRgn.s                ; $023D2E Changes a region from the coordinates of one rectangle to those of a different rectangle
        INCLUDE   macii2/GETSEEK.s               ; $023DE4 Selects the routine that makes the mask for a row of a drawing

; QuickDraw: _CopyBits, _CopyMask, _SeedFill, _ScrollRect, _PackBits (QuickDraw/BitMaps.a)
        INCLUDE   macii2/StdBits.s               ; $024320 The standard routine for CopyBits into the current port. DEVLOOP copies for each screen
        INCLUDE   macii2/CopyBits.s              ; $024A1E Copies a rectangle of pixels from one bitmap to a different one
        INCLUDE   macii2/GODEVLOOP.s             ; $024B08 Calls DEVLOOP for CopyBits
        INCLUDE   macii2/CopyMask.s              ; $024B36 Copies the pixels of a bitmap for which a second bitmap, the mask, has a 1
        INCLUDE   macii2/CMDEVLOOP.s             ; $024BA8 Calls DEVLOOP for CopyMask
        INCLUDE   macii2/SeedFill.s              ; $024BCA Makes a mask from a bitmap: SeedFill and CalcMask
        INCLUDE   macii2/ScrollRect.s            ; $024D22 Moves the dots of a rectangle in the current port, and gives the area that the application must draw again
        INCLUDE   macii2/PackBits.s              ; $024E5C Packs a row of bytes. UnpackBits does the opposite

; QuickDraw: ovals, arcs, sort of points (QuickDraw/Ovals.a, Arcs.a, SortPoints.a, PutRgn.a)
        INCLUDE   macii2/StdOval.s               ; $024F56 The standard routine for ovals
        INCLUDE   macii2/FrameOval.s             ; $025002 The calls that draw ovals
        INCLUDE   macii2/StdArc.s                ; $025048 The standard routine for arcs and wedges
        INCLUDE   macii2/FrameArc.s              ; $0250E6 The calls that draw arcs
        INCLUDE   macii2/SortPoints.s            ; $025130 Sorts a list of points by v, and by h for equal v
        INCLUDE   macii2/CullPoints.s            ; $0251C0 Removes pairs of equal points from a sorted list
        INCLUDE   macii2/PutRgn.s                ; $02520E Adds the inversion points of a region to a buffer

; Color Manager: inverse tables, search of colors, color table entries (QuickDraw/ColorMgr.a)
        INCLUDE   macii2/UPDATEPIXMAP.s          ; $02528C This routine has no function
        INCLUDE   macii2/MAKEITABLE.s            ; $02528E Makes the inverse table for a color table
        INCLUDE   macii2/ITABMATCH.s             ; $0255BE Finds the index of a near color in the color table of TheGDevice, with the inverse table
        INCLUDE   macii2/COLOR2INDEX.s           ; $0256C6 Changes a color to the pixel value for TheGDevice: the index of a near color in its color table
        INCLUDE   macii2/INDEX2COLOR.s           ; $02573E Gives the color for a pixel value, from the color table of TheGDevice
        INCLUDE   macii2/INVERTCOLOR.s           ; $02577A Gives the opposite of a color
        INCLUDE   macii2/RGBForeColor.s          ; $0257BC Sets the foreground color of the current port. RGBBACKCOLOR sets the background color
        INCLUDE   macii2/GetForeColor.s          ; $025832 Gives the foreground color of the current port. GETBACKCOLOR gives the background color
        INCLUDE   macii2/REALCOLOR.s             ; $02587A Tells if a color is in the color table of TheGDevice
        INCLUDE   macii2/SETENTRIES.s            ; $0258EE Changes colors in the color table of TheGDevice and in its video card
        INCLUDE   macii2/RESTOREENTRIES.s        ; $025A14 Copies colors into some entries of a color table
        INCLUDE   macii2/SAVEENTRIES.s           ; $025B04 Copies some entries of a color table into a new table
        INCLUDE   macii2/PROTECTENTRY.s          ; $025B92 Sets or clears the protect bit or the reserve bit of a color in the color table of TheGDevice
        INCLUDE   macii2/SETCLIENTID.s           ; $025C0A Writes the ID of a program into TheGDevice
        INCLUDE   macii2/ADDSEARCH.s             ; $025C1A Adds a search routine of a program to TheGDevice. ADDCOMP adds one for the opposite of a color
        INCLUDE   macii2/DELSEARCH.s             ; $025C76 Removes a routine that ADDSEARCH added to TheGDevice
        INCLUDE   macii2/DELCOMP.s               ; $025CA2 Removes a routine that ADDCOMP added to TheGDevice
        INCLUDE   macii2/GETSUBTABLE.s           ; $025CCE Writes the index of a near color of a target table into each entry of a table
        INCLUDE   macii2/QDERROR.s               ; $025D82 Gives the last error of Color QuickDraw or the Color Manager, and clears it

; QuickDraw: angles, region operations (QuickDraw/Angles.a, PutOval.a, PackRgn.a, RgnOp.a)
        INCLUDE   se800k/AngleFromSlope.s        ; $025D8E Changes a slope into an angle. SlopeFromAngle does the opposite
        INCLUDE   macii2/PtToAngle.s             ; $025EF0 Gives the angle of a point, seen from the center of a rectangle
        INCLUDE   macii2/PutOval.s               ; $025F8A Adds the outline of a round rectangle to the open region, as inversion points
        INCLUDE   macii2/PackRgn.s               ; $0260B4 Makes a region from a sorted list of inversion points
        INCLUDE   macii2/RgnOp.s                 ; $026178 The center of all region operations
        INCLUDE   se800k/SectScan.s              ; $0263AA Operations with 2 rows: SectScan, DiffScan and UnionScan
        INCLUDE   se800k/InsetScan.s             ; $0263F6 Operations with rows: InsetScan and XorScan

; Package Manager and date conversion (Toolbox/PackageMgr.a, SexyDate.a)
        INCLUDE   macii2/PACKDISPATCHER.s        ; $026456 Package Manager (Toolbox/PackageMgr.a)
        INCLUDE   se800k/SEXYDATE.s              ; $02655C Date conversion (Toolbox/SexyDate.a)

; SCSI Manager and Time Manager (OS/SCSIMgr/SCSIMgrInit.a, SCSIMgrOld.a, OS/TimeMgr/TimeMgr.a)
        INCLUDE   macii2/SCSISTUFF.s             ; $026636 SCSI Manager (OS/SCSIMgr/SCSIMgrOld.a)
        INCLUDE   macii2/TIMEMGR.s               ; $026D98 Time Manager (OS/TimeMgr/TimeMgr.a)

        INCLUDE   macii2/DSPTABLE.s              ; $026EE2 The packed trap dispatch table (OS/DispTable.a)
        INCLUDE   macii2/ResourceMap.s           ; $027658 The map of the resources in ROM (not in Apple's map)

; clut 1, 2, 4, 8 and 127, gama 0, mitq 0, wctb 0, cctb 0: color tables and gamma table
        INCLUDE   macii2/_clut_1_1BitStd.s       ; $027968 clut 1: the standard color table for 1 bit
        INCLUDE   macii2/_clut_2_2BitStd.s       ; $027988 clut 2: the standard color table for 2 bits
        INCLUDE   macii2/_clut_4_4BitStd.s       ; $0279B8 clut 4: the standard color table for 4 bits
        INCLUDE   macii2/_clut_8_8BitStd.s       ; $027A48 clut 8: the standard color table for 8 bits
        INCLUDE   macii2/_clut_127_DefQDColors.s ; $028258 clut 127: the 8 colors of the first QuickDraw
        INCLUDE   macii2/_gama_0_StdGamma.s      ; $0282A8 gama 0: the standard gamma table
        INCLUDE   macii2/_mitq_0_.s              ; $0283BC mitq 0: the size of the queue for an inverse table
        INCLUDE   macii2/_wctb_0_.s              ; $0283D0 wctb 0: the colors of a window
        INCLUDE   macii2/_cctb_0_.s              ; $028408 cctb 0: the colors of a control

        INCLUDE   macii2/_PACK_5_.s              ; $028438 PACK 5: elementary functions
        INCLUDE   macii2/_PACK_4_.s              ; $029508 PACK 4: floating-point arithmetic with the 68881
        INCLUDE   se800k/_PACK_7_.s              ; $02A600 PACK 7: binary and decimal conversion (Toolbox/SANE/BinDec.a, Str2Dec.a, Dec2Str.a)
        INCLUDE   macii2/_SERD_0_.s              ; $02AB50 SERD 0: the serial drivers .AIn, .AOut, .BIn, .BOut
        INCLUDE   macii2/_DRVR_10_.ATP.s         ; $02B478 DRVR 10: the AppleTalk driver .ATP
        INCLUDE   macii2/_DRVR_9_.MPP.s          ; $02C194 DRVR 9: the AppleTalk driver .MPP
        INCLUDE   macii2/_DRVR_4_.Sony.s         ; $02D724 DRVR 4: the disk driver .Sony, for the internal 800 KB floppy disk drives (Drivers/Sony)
        INCLUDE   macii2/_DRVR_3_.Sound.s        ; $02F008 DRVR 3: the sound driver .Sound
        INCLUDE   macii2/_DRVR_40_.XPP.s         ; $02F470 DRVR 40: the AppleTalk driver .XPP
        INCLUDE   macii2/_CDEF_0_.s              ; $02FE8C CDEF 0: buttons, check boxes and radio buttons (Toolbox/ControlMgr/ButtonCDEF.a)
        INCLUDE   macii2/_CDEF_1_.s              ; $030354 CDEF 1: scroll bars (Toolbox/ControlMgr/ScrollBarCDEF.a)

; KCHR 0 and KMAP 0: the keyboard layout and the key code map
        INCLUDE   se800k/_KCHR_0_.s              ; $030900 KCHR 0: the keyboard layout
        INCLUDE   se800k/_KMAP_0_.s              ; $030E74 KMAP 0: the key code map

        INCLUDE   macii2/_MBDF_0_.s              ; $030F04 MBDF 0: the menu bar (Toolbox/MenuMgr/StandardMBDF.a)
        INCLUDE   macii2/_MDEF_0_.s              ; $031B18 MDEF 0: the standard menu (Toolbox/MenuMgr/StandardMDEF.a)
        INCLUDE   macii2/_WDEF_1_.s              ; $032554 WDEF 1: windows with round corners (Toolbox/WindowMgr/RoundedWDEF.a)
        INCLUDE   macii2/_WDEF_0_.s              ; $032A54 WDEF 0: standard windows (Toolbox/WindowMgr/StandardWDEF.a)

; CURS 1 to 4 and the fonts: Chicago 12, Geneva 9, Geneva 12, Monaco 9, NFNT 2, 3 and 34
        INCLUDE   se800k/_CURS_4_.s              ; $0332BC CURS 4: the watch
        INCLUDE   se800k/_CURS_1_.s              ; $033308 CURS 1: the I-beam
        INCLUDE   se800k/_CURS_3_.s              ; $033354 CURS 3: the thick plus
        INCLUDE   se800k/_CURS_2_.s              ; $0333A0 CURS 2: the thin cross
        INCLUDE   se800k/_FONT_0_Chicago.s       ; $0333EC FONT 0: the name of the font family Chicago
        INCLUDE   se800k/_FONT_393_.s            ; $0333F4 FONT 393: Geneva 9
        INCLUDE   se800k/_FONT_396_.s            ; $033E20 FONT 396: Geneva 12
        INCLUDE   se800k/_FONT_521_.s            ; $034A90 FONT 521: Monaco 9
        INCLUDE   macii2/_FONT_384_Geneva.s      ; $03543C FONT 384: the name of the font family Geneva
        INCLUDE   macii2/_FONT_512_Monaco.s      ; $035444 FONT 512: the name of the font family Monaco
        INCLUDE   macii2/_FONT_12_.s             ; $03544C FONT 12: Chicago 12
        INCLUDE   macii2/_NFNT_34_.s             ; $036274 NFNT 34: Geneva 9 with 4 bits for each pixel
        INCLUDE   macii2/_NFNT_3_.s              ; $037B40 NFNT 3: Chicago 12 with 8 bits for each pixel
        INCLUDE   macii2/_NFNT_2_.s              ; $03C3A4 NFNT 2: Chicago 12 with 4 bits for each pixel

        INCLUDE   macii2/_snd_1_Brass_Horn.s     ; $03EAC0 snd 1: the sound Brass Horn
        INCLUDE   macii2/SlotExtras.s            ; $03F594 Free space with initials, routines for the Slot Manager, the declaration of slot 0 (not in Apple's map)
