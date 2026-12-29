; The ROM of the Macintosh Classic (1990), 512K, checksum $A49F9914. This file includes all modules
; in address order. `src/se800k/rom.s` tells how to read the source.
; Most files are those of the first SE, because their bytes are the same at the same addresses.
;
; WHERE TO START. The list in `se800k/rom.s` is also for this ROM. The files without
; `se800k/` are those of this ROM. The Classic has these new parts:
;
;     jumps to the new code         Screen.s
;     type of the machine           XOPatches.s
;     brightness of the screen      Screen.s
;     ROM disk                      EDisk.s for the driver, ROMDisk.s and
;                                   ROMDisk2.s for the data
;     start from the network        NetBoot.s, and then ATBoot.s,
;                                   ATBootLoad.s, Hash.s, BootGlue.s
;     burn-in tests in the factory  BurnIn.s
;
; The ROM disk has a System file, a Finder and more programs. 'No code in this ROM' in a comment
; tells about the code of the ROM, and not about these files. For example, System calls PACK 4, 5
; and 7, and Finder calls the Dialog Manager. They also have resources, for example fonts.
;
; The disk driver has 2 files here, _DRVR_4_.Sony.s and SonyDriver2.s. The parameter RAM of the new
; parts is in the table of SYSUTIL.s. Header.inc has the values of the ROM header. SonyVars.inc, the
; same as in the SE FDHD, has the constants of the disk driver with a different value here.
;
; ADDRESSES. The comments of a file have no ROM address if it is at another address in another ROM.
; After the assembler wrote the file .o, this gives the address of each label in this ROM:
;
;     m68k-linux-gnu-nm -n classic.o

        INCLUDE   classic/Header.inc
        INCLUDE   sefdhd/SonyVars.inc
        INCLUDE   include/apple.inc
        INCLUDE   include/ours.inc
        INCLUDE   include/lowmem.inc
        INCLUDE   include/traps.inc
        INCLUDE   se800k/Values.inc

        INCLUDE   se800k/MYROM.s             ; $000000 ROM header, and the start up to BootRetry (OS/StartMgr/StartInit.a)

; Start-up: chips, RAM, low memory, managers (Apple: OS/StartMgr/StartInit.a)
        INCLUDE   se800k/JmpTblInit.s         ; $00016E Fills a table of addresses in RAM from a table of 16-bit offsets in ROM
        INCLUDE   se800k/FillWithOnes.s       ; $00017E Fills memory with $FF. StartInit1 uses it for the low-memory variables
        INCLUDE   se800k/CompBootStack.s      ; $00018E Gives the address of the stack during the boot
        INCLUDE   se800k/SetUpSysAppZone.s    ; $00019C Makes the first heap
        INCLUDE   se800k/DrawBeepScreen.s     ; $0001DA Draws the gray screen with its black corners, and the arrow
        INCLUDE   se800k/InitADBVars.s        ; $000228 Makes the block of variables for the ADB Manager
        INCLUDE   se800k/InitHiMemGlobals.s   ; $00023C Divides the top of RAM between the sound buffer and the screen
        INCLUDE   classic/InitGlobalVars.s    ; $000262 Gives the system variables their first values
        INCLUDE   se800k/SWITCHGOODIES.s      ; $00030C The list for Switcher, and InitSwitcherTable, which copies it to RAM
        INCLUDE   se800k/GetPRAM.s            ; $000358 Reads the parameter RAM, and gets the times for the keys, the mouse button and the caret
        INCLUDE   se800k/InitXVectTables.s    ; $000396 Fills the tables for the interrupts, and the interrupt vectors
        INCLUDE   se800k/WhichCPU.s           ; $0003EE Finds the type of the processor
        INCLUDE   se800k/SetUpTimeK.s         ; $00041C Measures the speed of the processor
        INCLUDE   se800k/InitSCSIGlobals.s    ; $0004B4 Puts the addresses of the SCSI chip into low memory
        INCLUDE   se800k/InitSCSI.s           ; $0004CE Clears the control registers of the SCSI chip
        INCLUDE   se800k/InitIWMGlobals.s     ; $0004E6 Puts the address of the floppy disk chip into low memory
        INCLUDE   se800k/InitIWM.s            ; $0004F0 Sets the mode of the floppy disk chip
        INCLUDE   se800k/InitVIAGlobals.s     ; $000520 Puts the address of the VIA into low memory
        INCLUDE   se800k/InitVIA.s            ; $00052A Gives the VIA its first port values and stops all its interrupts
        INCLUDE   se800k/VIATimerEnables.s    ; $00054E Enables the interrupts of the clock and of the vertical retrace
        INCLUDE   se800k/InitSCCGlobals.s     ; $000562 Puts the addresses of the serial chip (SCC) into low memory
        INCLUDE   se800k/InitSCC.s            ; $000578 Resets the serial chip (SCC), and sets its channels from SCCInitTable (not in Apple's map)
        INCLUDE   se800k/WriteSCC.s           ; $0005BA Writes a table of bytes to the control register of one SCC channel
        INCLUDE   se800k/InitVidGlobals.s     ; $0005CA Puts the data of the screen into low memory
        INCLUDE   se800k/InitCrsrVars.s       ; $0005E6 Clears the low-memory variables of the cursor, from $0800 to $08F1
        INCLUDE   se800k/InitCrsrMgr.s        ; $0005F6 Starts the cursor

; Set-up of time, trap dispatcher, memory, resources and files at start-up
        INCLUDE   se800k/GNEFilter.s          ; $000666 Flashes the apple in the menu bar after the alarm
        INCLUDE   se800k/InitDispatcher.s     ; $0006DA Unpacks the trap table from ROM to RAM. BadTrap, for a trap without a routine
        INCLUDE   classic/InitIOMgr.s         ; $00076E Starts the Device Manager
        INCLUDE   se800k/InitMemMgr.s         ; $0007CA Sets the constants of the Memory Manager
        INCLUDE   se800k/InitRSRCMgr.s        ; $0007E8 Starts the Resource Manager with the map of the ROM
        INCLUDE   se800k/InitTimerMgr.s       ; $0007F8 Makes the variables of the Time Manager
        INCLUDE   se800k/MYBOOT.s             ; $00080A BootMe: boots the system from a disk
        INCLUDE   se800k/MouseInit.s          ; $000B34 Sets the speed of the mouse
        INCLUDE   se800k/InitFS.s             ; $000B7A Starts the file system
        INCLUDE   se800k/InitEvents.s         ; $000C64 Makes the event queue

; Search for a start-up disk, boot blocks, Happy Mac and question mark (OS/StartMgr/StartSearch.a)
        INCLUDE   se800k/FindStartupDevice.s  ; $000C8E Looks for a disk with boot blocks
        INCLUDE   se800k/GetDefaultStartup.s  ; $000CC8 The trap _GetDefaultStartup: reads the default startup disk from the parameter RAM
        INCLUDE   se800k/SetDefaultStartup.s  ; $000CD2 The trap _SetDefaultStartup: writes the default startup disk to the parameter RAM
        INCLUDE   se800k/InternalWait.s       ; $000CDC The trap _InternalWait: controls the wait for the internal hard disk
        INCLUDE   se800k/EmbarkOnSearch.s     ; $000D04 Sets the registers for the search in FindStartupDevice
        INCLUDE   se800k/WaitForInternal.s    ; $000D24 Waits for the internal hard disk (SCSI ID 0)
        INCLUDE   se800k/LoadDrivers.s        ; $000D86 Loads the drivers of all SCSI disks
        INCLUDE   se800k/PlanStrategy.s       ; $000D9A Accepts more drives after the first search
        INCLUDE   se800k/FindNextCandidate.s  ; $000DA6 Finds the next drive that the search can use
        INCLUDE   se800k/NextDQEntry.s        ; $000DBA Goes to the next element of the drive queue
        INCLUDE   se800k/SelectDevice.s       ; $000DCA Makes a drive the startup drive
        INCLUDE   se800k/CheckMouseEject.s    ; $000DE8 Ejects the disk if the mouse button is down
        INCLUDE   se800k/GetStartupInfo.s     ; $000DF4 Reads the boot blocks of a disk, and examines their signature
        INCLUDE   se800k/ReactToFailure.s     ; $000E14 Selects what to do with a drive that has no good boot blocks
        INCLUDE   se800k/VisualUpdate.s       ; $000E30 Changes the disk icon in the center of the screen. EnableXFlash tells it to show the X (not in Apple's map)
        INCLUDE   se800k/ShowSuccess.s        ; $000E72 Draws the Happy Mac, after the search finds a good disk
        INCLUDE   se800k/EjectMe.s            ; $000E86 Ejects the disk of the drive in the parameter block
        INCLUDE   se800k/IsReject.s           ; $000E94 Looks in BootMask for a drive that is not permitted
        INCLUDE   se800k/IsItFlopOrDef.s      ; $000EA6 The test for the first search, if there is a default startup disk
        INCLUDE   se800k/IsItFloppy.s         ; $000EBA Examines if a drive is a floppy drive
        INCLUDE   se800k/IsItHD20.s           ; $000EC2 Examines if a drive is an HD20 hard disk
        INCLUDE   se800k/IsItSCSI.s           ; $000ECA Examines if a drive is a SCSI disk
        INCLUDE   se800k/IsItAnything.s       ; $000EDE The test that accepts each drive
        INCLUDE   se800k/NeverAgain.s         ; $000EE2 Must remove a drive from the search, but has an error and no effect
        INCLUDE   se800k/InBootMask.s         ; $000EF4 Examines if BootMask has a bit for a drive
        INCLUDE   se800k/ShowDeviceFail.s     ; $000F12 Tells VisualUpdate to show the X, if the bad drive is a floppy drive
        INCLUDE   se800k/ShowPlainDisk.s      ; $000F1E Draws the disk icon: without a mark, with a question mark, or with an X (not in Apple's map)
        INCLUDE   se800k/PlotDisk.s           ; $000F34 Draws the disk icon in the center of the screen, and then the mark on it
        INCLUDE   se800k/GetTimeout.s         ; $000FE2 Selector 0 of _InternalWait: gives the maximum wait
        INCLUDE   se800k/SetTimeout.s         ; $000FEC Selector 1 of _InternalWait: sets the maximum wait
        INCLUDE   se800k/GetWaitFlags.s       ; $001008 Selector 2 of _InternalWait: gives the wait flags
        INCLUDE   se800k/SetWaitFlags.s       ; $001012 Selector 3 of _InternalWait: sets the wait flags
        INCLUDE   se800k/DisableDynWait.s     ; $001028 Selector 4 of _InternalWait: the start does not wait
        INCLUDE   se800k/EnableDynWait.s      ; $00103A Selector 5 of _InternalWait: the start waits
        INCLUDE   se800k/DisablePermWait.s    ; $00104C Selector 6 of _InternalWait: sets the mark for a crash of the disk driver
        INCLUDE   se800k/EnablePermWait.s     ; $00105E Selector 7 of _InternalWait: clears the mark of DisablePermWait
        INCLUDE   se800k/GetRawTimeOut.s      ; $001070 Reads the byte with the time and the wait flags from the parameter RAM
        INCLUDE   se800k/SetRawTimeOut.s      ; $001082 Writes the byte with the time and the wait flags to the parameter RAM

        INCLUDE   se800k/CritErr.s            ; $001092 Critical error screen, Happy Mac, and the routines for the disk icon (OS/StartMgr/StartFail.a) (not in Apple's map)

; Exception vectors and the system error handler (OS/StartMgr/StartErr.a, StartAlert.a)
        INCLUDE   se800k/SysErrInit.s         ; $001284 Puts the exception handlers of the ROM into vectors 2-63
        INCLUDE   se800k/Debugger.s           ; $0012C6 A routine for the trap _Debugger, and DebugProlog
        INCLUDE   se800k/ToDeepShit.s         ; $001320 The CPU exceptions that have no other handler
        INCLUDE   se800k/GenExcps.s           ; $00136C The entry points of the exception vectors, one BSR for each error
        INCLUDE   se800k/SystemError.s        ; $001386 The trap _SysError, and SysErr2 for all errors
        INCLUDE   se800k/AllocFakeRgns.s      ; $0013F4 The box with the bomb: DSErrorHandler with its routines, and MicroBug (not in Apple's map)

        INCLUDE   classic/MEMTEST.s           ; $0019E8 The power-on tests, the Test Manager, and the tests of the RAM and the ROM (OS/StartMgr/USTStartUp.a, USTTestMgr.a, STCritTests.a)

; The traps _SysBeep, _Enqueue and _Dequeue, and the start-up beep (OS/Queue.a)
        INCLUDE   se800k/SystemBeep.s         ; $0029B4 The trap _SysBeep, and the start-up beep (not in Apple's map)
        INCLUDE   se800k/QSTUFF.s             ; $002AB6 The traps _Enqueue and _Dequeue, and InitQueue (OS/Queue.a)

; Interrupt handlers and VBL tasks (OS/InterruptHandlers.a, VerticalRetraceMgr.a)
        INCLUDE   se800k/IntHnd.s             ; $002B2E Interrupt handlers (OS/InterruptHandlers.a)
        INCLUDE   se800k/VBLCORE.s            ; $002C50 The traps _VInstall and _VRemove (OS/VerticalRetraceMgr.a)

        INCLUDE   se800k/DSPATCH.s            ; $002CB6 A-trap dispatcher (OS/TrapDispatcher/Dispatch.a)
        INCLUDE   se800k/IOCORE.s             ; $002DB4 Device Manager (OS/DeviceMgr.a)
        INCLUDE   se800k/KBDMNGR.s            ; $003306 Apple Desktop Bus Manager, keyboard and mouse (OS/ADBMgr/ADBMgr.a)
        INCLUDE   se800k/Events.s             ; $003EE6 Operating System Event Manager (OS/OSEventMgr.a)
        INCLUDE   se800k/SCSIBoots.s          ; $00404C Start-up from SCSI disks (OS/SCSIMgr/SCSIBoot.a)
        INCLUDE   se800k/TURBOFS.s            ; $004294 File system: the calls, the Disk Switch alert, volumes and files (OS/HFS/TFS*.a, MFS*.a)

; File system: volume space and file extents (OS/HFS/VSM.a, FXM.a)
        INCLUDE   se800k/VSM.s                ; $007282 File system: volume space (OS/HFS/VSM.a)
        INCLUDE   se800k/FXM.s                ; $007550 File system: file extents (OS/HFS/FXM.a)

; File system: the catalog (OS/HFS/CMSVCS.a, CMMAINT.a)
        INCLUDE   se800k/CMSVCS.s             ; $007B12 File system: the calls of the catalog (OS/HFS/CMSVCS.a)
        INCLUDE   se800k/CMMAINT.s            ; $0080A0 File system: keys and searches of the catalog (OS/HFS/CMMAINT.a)

; File system: B*-trees (OS/HFS/BTSVCS.a, BTALLOC.a, BTMAINT1-2.a)
        INCLUDE   se800k/BTSVCS.s             ; $0081A6 File system: the calls of the B*-trees (OS/HFS/BTSVCS.a)
        INCLUDE   se800k/BTALLOC.s            ; $0088F8 File system: used and free nodes of a B*-tree (OS/HFS/BTALLOC.a)
        INCLUDE   se800k/BTMAINT1.s           ; $008BC8 File system: search in a B*-tree, and moves of records between nodes (OS/HFS/BTMAINT1.a)
        INCLUDE   se800k/BTMAINT2.s           ; $008E00 File system: small routines for one node of a B*-tree (OS/HFS/BTMAINT2.a)

; File system: block cache and disk access (OS/HFS/Cache.a, CacheIO.a)
        INCLUDE   se800k/CACHE.s              ; $0091EE File system: block cache (OS/HFS/Cache.a)
        INCLUDE   se800k/CacheIO.s            ; $009702 File system: disk access (OS/HFS/CacheIO.a)

        INCLUDE   se800k/LOADER.s             ; $009896 Segment Loader (Toolbox/SegmentLoader/SegmentLoader.a)

; Strings, parameter RAM, date and other utilities (OS/SysUtil.a, Clock.a)
        INCLUDE   se800k/SYSUTIL.s            ; $009BD8 Strings, parameter RAM, date and other utilities (OS/SysUtil.a)
        INCLUDE   se800k/CLOCK.s              ; $00A23C The clock chip and its parameter RAM (OS/Clock.a)

; Memory Manager (OS/MemoryMgr/MemoryMgr.a, MemoryMgrInternal.a)
        INCLUDE   se800k/HEAP.s               ; $00A352 Memory Manager: the traps (OS/MemoryMgr/MemoryMgr.a)
        INCLUDE   se800k/HEAPGUTS.s           ; $00A9B8 Memory Manager: the internal routines (OS/MemoryMgr/MemoryMgrInternal.a)
        INCLUDE   se800k/BLOCK2.s             ; $00B28C The trap _BlockMove: copies a block of memory

        INCLUDE   se800k/MISCMGR.s            ; $00B4FC Toolbox Event Manager (Toolbox/ToolboxEventMgr/ToolboxEventMgr.a)
        INCLUDE   se800k/WMGR.s               ; $00B7E6 Window Manager (Toolbox/WindowMgr/WindowMgr.a)
        INCLUDE   se800k/MMGR.s               ; $00C94A Menu Manager, and _PlotIcon (Toolbox/MenuMgr/MenuMgr.a)
        INCLUDE   se800k/CMGR.s               ; $00D382 Control Manager (Toolbox/ControlMgr/ControlMgr.a)
        INCLUDE   se800k/RMGR.s               ; $00D958 Resource Manager (Toolbox/ResourceMgr/ResourceMgr.a)
        INCLUDE   se800k/DMGR.s               ; $00EECA Dialog Manager (Toolbox/DialogMgr/DialogMgr.a)
        INCLUDE   se800k/BYTES.s              ; $00FBB6 Munger, copies of handles, MacApp method calls and fixed-point numbers (Toolbox/Munger/Munger.a)

; Desk Manager, and calls that get objects from resources (Toolbox/DeskMgr/DeskMgr.a,
; Toolbox/GetMgr/GetMgr.a)
        INCLUDE   se800k/DESKMGR.s            ; $01021C Desk Manager (Toolbox/DeskMgr/DeskMgr.a)
        INCLUDE   se800k/GMGR.s               ; $010520 Calls that get objects from resources (Toolbox/GetMgr/GetMgr.a)

        INCLUDE   se800k/TEXTEDIT.s           ; $0106E4 TextEdit (Toolbox/TextEdit/TextEdit.a, StyledTextEdit.a)

; Scrap Manager and printing glue (Toolbox/ScrapMgr/ScrapMgr.a, Toolbox/Printing/PrintGlue.a)
        INCLUDE   se800k/SCRAPMGR.s           ; $0125F6 Scrap Manager (Toolbox/ScrapMgr/ScrapMgr.a)
        INCLUDE   se800k/PrGlue.s             ; $0127DA Printing glue (Toolbox/Printing/PrintGlue.a)

; QuickDraw: cursor calls, utilities, globals, ports (LCursor.a, Util.a, GrafAsm.a)
        INCLUDE   se800k/InitCursor.s         ; $0129FC Makes the standard arrow the cursor and shows it
        INCLUDE   se800k/SetCursor.s          ; $012A0C Changes the image of the cursor
        INCLUDE   se800k/HideCursor.s         ; $012A28 Hides the cursor and subtracts 1 from its level
        INCLUDE   se800k/ShowCursor.s         ; $012A2E Adds 1 to the level of the cursor, and shows the cursor when the level gets to 0
        INCLUDE   se800k/ShieldCursor.s       ; $012A34 Hides the cursor if it is in a rectangle
        INCLUDE   se800k/ObscureCursor.s      ; $012A64 Hides the cursor until the mouse moves
        INCLUDE   se800k/BitNot.s             ; $012A6A Gives the value with each bit inverted
        INCLUDE   se800k/BitAnd.s             ; $012A72 Logical operations with long words: BitAnd, BitXor, BitOr and BitShift
        INCLUDE   se800k/BitTst.s             ; $012AA2 Calls for one bit in memory: BitTst, BitSet and BitClr
        INCLUDE   se800k/Random.s             ; $012AD2 Gives a pseudorandom integer from -32767 to 32767
        INCLUDE   se800k/ForeColor.s          ; $012B24 Sets the colors and the color plane of the current port. PortLong and PortWord write one field
        INCLUDE   se800k/GetMaskTab.s         ; $012B44 The masks for the left and the right edge of a row
        INCLUDE   se800k/PatExpand.s          ; $012BCE Makes a buffer of 16 rows of 32 pixels from a pattern of 8 by 8 pixels
        INCLUDE   se800k/ColorMap.s           ; $012C96 Changes a transfer mode and a pattern for one color plane
        INCLUDE   se800k/GetPixel.s           ; $012D0A Tells if a pixel of the current port is black
        INCLUDE   se800k/StuffHex.s           ; $012D3E Writes the bytes that a string of hexadecimal digits gives into memory
        INCLUDE   se800k/XorSlab.s            ; $012D78 Inverts the pixels from a left to a right coordinate in one row of a buffer
        INCLUDE   se800k/DrawSlab.s           ; $012DBC Draws one row between 2 coordinates. SlabMode and FastSlabMode select its loop
        INCLUDE   se800k/NewHandle.s          ; $012EBA Gets a relocatable block for QuickDraw. SetHSize changes the size of a block
        INCLUDE   se800k/InitGraf.s           ; $012EDC Prepares QuickDraw for a program
        INCLUDE   se800k/OpenPort.s           ; $012FA2 Makes a new port
        INCLUDE   se800k/InitPort.s           ; $012FBA Gives all fields of a port their standard values and makes it the current port
        INCLUDE   se800k/ClosePort.s          ; $01303A Releases the 2 regions of a port
        INCLUDE   se800k/SetStdProcs.s        ; $013052 Fills a QDProcs record with the standard drawing routines
        INCLUDE   se800k/LocalToGlobal.s      ; $01308C Local and global coordinates, AddPt, SubPt, SetPort and GetPort
        INCLUDE   se800k/GrafDevice.s         ; $0130F8 Sets the device number of the current port
        INCLUDE   se800k/SetPortBits.s        ; $0130FE Gives the current port a different bitmap. BackPat sets the background pattern
        INCLUDE   se800k/PortSize.s           ; $013124 Changes the size of portRect in the current port
        INCLUDE   se800k/MovePortTo.s         ; $013144 Moves portRect of the current port. SetOrigin and ClipRect
        INCLUDE   se800k/SetClip.s            ; $0131B6 Copies a region into the clip region of the current port. GetClip does the opposite
        INCLUDE   se800k/SetPt.s              ; $0131D6 Makes a point from 2 coordinates
        INCLUDE   se800k/EqualPt.s            ; $0131E0 Tells if 2 points are equal

; QuickDraw: text (Text.a, DrawText.a)
        INCLUDE   se800k/StdText.s            ; $0131EC The standard routine for text
        INCLUDE   se800k/CallText.s           ; $013378 Draws text with the text routine of the current port
        INCLUDE   se800k/TextFace.s           ; $013398 Sets the style of the text. DrawChar and CharWidth
        INCLUDE   se800k/TextFont.s           ; $0133CA Sets the font number, the mode and the size of the text
        INCLUDE   se800k/SpaceExtra.s         ; $0133D8 Sets the extra width of each space character. DrawString and DrawText
        INCLUDE   se800k/StringWidth.s        ; $01340E Gives the width of a Pascal string in pixels
        INCLUDE   se800k/TextWidth.s          ; $01341E Gives the width of some characters in pixels
        INCLUDE   se800k/StdTxMeas.s          ; $013486 The standard routine that measures text
        INCLUDE   se800k/MeasureText.s        ; $01352C Gives the position of each character of a text
        INCLUDE   se800k/GetFontInfo.s        ; $0135F4 Gives the ascent, descent, maximum width and leading of the current font
        INCLUDE   se800k/DrText.s             ; $013696 Draws text at the pen and moves the pen

; QuickDraw: lines (Lines.a, DrawLine.a, PutLine.a)
        INCLUDE   se800k/StdLine.s            ; $013DD8 The standard routine for lines
        INCLUDE   se800k/LineTo.s             ; $013E6A Draws a line from the pen to a point and moves the pen there
        INCLUDE   se800k/Line.s               ; $013E80 Draws a line from the pen
        INCLUDE   se800k/MoveTo.s             ; $013E98 Moves the pen to a point
        INCLUDE   se800k/MOVE.s               ; $013EA4 Moves the pen by a distance
        INCLUDE   se800k/DoLine.s             ; $013EB8 Draws one line for StdLine and for the lines of a polygon, and moves the pen to its end
        INCLUDE   se800k/HidePen.s            ; $013F30 Hides the pen. ShowPen shows it again
        INCLUDE   se800k/GetPenState.s        ; $013F40 Gives the location, size, mode and pattern of the pen. SetPenState sets them
        INCLUDE   se800k/GetPen.s             ; $013F66 Gives the location of the pen, in the local coordinates of the port
        INCLUDE   se800k/PenSize.s            ; $013F76 Sets the width and the height of the pen
        INCLUDE   se800k/PenMode.s            ; $013F84 Sets the transfer mode of the pen
        INCLUDE   se800k/PenPat.s             ; $013F8A Sets the pattern of the pen
        INCLUDE   se800k/PenNormal.s          ; $013F9E Sets the pen to its usual state
        INCLUDE   se800k/DrawLine.s           ; $013FBC Draws a line with the size, mode and pattern of the pen
        INCLUDE   se800k/PutLine.s            ; $014504 Adds a line to the points of an open region

; QuickDraw: rectangles (Rects.a)
        INCLUDE   se800k/StdRect.s            ; $0145EE The standard routine for rectangles
        INCLUDE   se800k/PushVerb.s           ; $014650 Pushes the transfer mode and the pattern for a verb
        INCLUDE   se800k/FillRect.s           ; $014682 The calls that draw rectangles
        INCLUDE   se800k/DrawRect.s           ; $0146C8 Fills a rectangle with a pattern
        INCLUDE   se800k/FrRect.s             ; $014704 Draws the outline of a rectangle with the pen of the port
        INCLUDE   se800k/SetRect.s            ; $0147F2 Makes a rectangle from its 4 sides
        INCLUDE   se800k/EqualRect.s          ; $014800 Tells if 2 rectangles have the same 4 coordinates
        INCLUDE   se800k/EmptyRect.s          ; $01481A Tells if a rectangle contains no pixels
        INCLUDE   se800k/OffsetRect.s         ; $014834 Moves a rectangle
        INCLUDE   se800k/InsetRect.s          ; $014846 Moves each side of a rectangle to its center
        INCLUDE   se800k/SectRect.s           ; $014858 Calculates the rectangle that 2 or more rectangles have in common
        INCLUDE   se800k/UnionRect.s          ; $0148F4 Calculates the smallest rectangle that contains 2 rectangles or 2 points
        INCLUDE   se800k/PtInRect.s           ; $014968 Tells if a point is in a rectangle
        INCLUDE   se800k/PutRect.s            ; $014998 Adds the 4 corners of a rectangle to the points of an open region

; QuickDraw: bit transfer, standard routine for round rectangles (BitBlt.a, RgnBlt.a, RRects.a)
        INCLUDE   se800k/BitBlt.s             ; $0149F4 Copies a rectangle of pixels, or fills it with a pattern
        INCLUDE   se800k/RgnBlt.s             ; $014EA2 Copies a rectangle of pixels, or fills it with a pattern, only in 3 regions
        INCLUDE   se800k/StdRRect.s           ; $0153E0 The standard routine for round rectangles

; QuickDraw: round rectangles, ovals, arcs and angles (RRects.a, Ovals.a, Arcs.a, Angles.a)
        INCLUDE   se800k/FrameRoundRect.s     ; $015472 The calls that draw round rectangles
        INCLUDE   se800k/StdOval.s            ; $0154BC The standard routine for ovals
        INCLUDE   se800k/FrameOval.s          ; $015544 The calls that draw ovals
        INCLUDE   se800k/PutOval.s            ; $01558A Adds the outline of a round rectangle to the open region, as inversion points
        INCLUDE   se800k/StdArc.s             ; $0156C8 The standard routine for arcs and wedges
        INCLUDE   se800k/FrameArc.s           ; $015746 The calls that draw arcs
        INCLUDE   se800k/DrawArc.s            ; $015790 Draws all shapes of QuickDraw that have curves
        INCLUDE   se800k/InitOval.s           ; $015E1C Prepares the state record of an oval for its top row
        INCLUDE   se800k/BumpOval.s           ; $015EBE Calculates the left and the right edge of an oval for one row
        INCLUDE   se800k/AngleFromSlope.s     ; $015F00 Changes a slope into an angle. SlopeFromAngle does the opposite
        INCLUDE   se800k/PtToAngle.s          ; $016062 Gives the angle of a point, seen from the center of a rectangle

; QuickDraw: polygons, regions and StdBits (Polygons.a, Regions.a, RgnOp.a, SeekRgn.a, Bitmaps.a)
        INCLUDE   se800k/StdPoly.s            ; $0160F2 The standard routine that draws a polygon with a verb
        INCLUDE   se800k/FramePoly.s          ; $016168 The calls that draw polygons
        INCLUDE   se800k/OpenPoly.s           ; $0161AE Starts to record a polygon
        INCLUDE   se800k/ClosePoly.s          ; $0161E2 Ends the record of a polygon
        INCLUDE   se800k/KillPoly.s           ; $016250 Releases the memory of a polygon
        INCLUDE   se800k/OffsetPoly.s         ; $016258 Moves a polygon by a distance
        INCLUDE   se800k/MapPoly.s            ; $016274 Maps a polygon from one rectangle to a different one
        INCLUDE   se800k/FrPoly.s             ; $0162D0 Draws the lines of a polygon with the pen
        INCLUDE   se800k/DrawPoly.s           ; $016310 Fills a polygon
        INCLUDE   se800k/StdRgn.s             ; $016366 The standard routine that draws a region with a verb
        INCLUDE   se800k/FrameRgn.s           ; $0163CC The calls that draw regions
        INCLUDE   se800k/DrawRgn.s            ; $016412 Fills a region with a pattern in the port
        INCLUDE   se800k/FrRgn.s              ; $01644E Draws the edge of a region
        INCLUDE   se800k/NewRgn.s             ; $0164BE Makes a new region that is empty
        INCLUDE   se800k/DisposeRgn.s         ; $0164E2 Releases the memory of a region
        INCLUDE   se800k/OpenRgn.s            ; $0164EA Starts to record a region
        INCLUDE   se800k/CloseRgn.s           ; $016518 Ends the record of a region
        INCLUDE   se800k/CopyRgn.s            ; $01656E Copies the data of a region into a different region
        INCLUDE   se800k/SetEmptyRgn.s        ; $0165BC Makes a region empty
        INCLUDE   se800k/SetRectRgn.s         ; $0165C8 Makes a region that is a rectangle
        INCLUDE   se800k/RectRgn.s            ; $016624 Makes a region from a Rect
        INCLUDE   se800k/OffsetRgn.s          ; $016632 Moves a region by a distance
        INCLUDE   se800k/InsetRgn.s           ; $016664 Makes a region smaller or larger
        INCLUDE   se800k/EmptyRgn.s           ; $016700 Tells if a region is empty
        INCLUDE   se800k/EqualRgn.s           ; $016710 Tells if two regions are the same
        INCLUDE   se800k/SectRgn.s            ; $01674E Operations with 2 regions: SectRgn, UnionRgn, DiffRgn and XorRgn
        INCLUDE   se800k/PtInRgn.s            ; $016844 Tells if a pixel is in a region
        INCLUDE   se800k/RectInRgn.s          ; $0168A4 Tells if a rectangle touches a region
        INCLUDE   se800k/TrimRect.s           ; $01692A Tells if the part of a region in a rectangle is also a rectangle
        INCLUDE   se800k/MapRgn.s             ; $016988 Maps a region from one rectangle to a different one
        INCLUDE   se800k/InitRgn.s            ; $016A36 Prepares a region for SeekRgn
        INCLUDE   se800k/SeekRgn.s            ; $016A6E Puts one row of a region into the buffer as bits
        INCLUDE   se800k/RgnOp.s              ; $016B46 The center of all region operations
        INCLUDE   se800k/SectScan.s           ; $016D6C Operations with 2 rows: SectScan, DiffScan and UnionScan
        INCLUDE   se800k/InsetScan.s          ; $016DB8 Operations with rows: InsetScan and XorScan
        INCLUDE   se800k/SortPoints.s         ; $016E18 Sorts a list of points by v, and by h for equal v
        INCLUDE   se800k/CullPoints.s         ; $016EAC Removes pairs of equal points from a sorted list
        INCLUDE   se800k/PutRgn.s             ; $016EFE Adds the inversion points of a region to a buffer
        INCLUDE   se800k/PackRgn.s            ; $016F80 Makes a region from a sorted list of inversion points
        INCLUDE   se800k/StdBits.s            ; $017048 The standard routine for CopyBits into the current port

; QuickDraw: bitmaps and stretch (Bitmaps.a, Stretch.a)
        INCLUDE   se800k/CopyBits.s           ; $0171C6 Copies a rectangle of a bitmap to a rectangle of the same or a different bitmap
        INCLUDE   se800k/CopyMask.s           ; $01726C Copies the dots of a bitmap through a mask bitmap
        INCLUDE   se800k/SeedFill.s           ; $0174AC Makes a mask from a bitmap: SeedFill and CalcMask
        INCLUDE   se800k/ScrollRect.s         ; $01760A Moves the dots of a rectangle in the current port
        INCLUDE   se800k/PackBits.s           ; $017708 Packs a row of bytes. UnpackBits does the opposite
        INCLUDE   se800k/StretchBits.s        ; $0177DE Copies a rectangle of dots to a rectangle of a different size
        INCLUDE   se800k/SetupStretch.s       ; $017CAA Selects the loop that changes the width of a row

; QuickDraw: pictures (Pictures.a)
        INCLUDE   se800k/StdComment.s         ; $01804C The standard routine for picture comments
        INCLUDE   se800k/StdGetPic.s          ; $0180AC The standard routine that reads data from a picture
        INCLUDE   se800k/StdPutPic.s          ; $0180D2 The standard routine that adds data to the open picture
        INCLUDE   se800k/PicComment.s         ; $018152 Puts a comment into the open picture
        INCLUDE   se800k/OpenPicture.s        ; $018168 Starts the record of a picture
        INCLUDE   se800k/ClosePicture.s       ; $018224 Ends the record of a picture
        INCLUDE   se800k/KillPicture.s        ; $018260 Releases the memory of a picture
        INCLUDE   se800k/DrawPicture.s        ; $018268 Draws a picture into the current port
        INCLUDE   se800k/PicItem.s            ; $018394 Plays one opcode of a picture
        INCLUDE   se800k/GetPicData.s         ; $018A04 Reads the next bytes of the picture that DrawPicture plays
        INCLUDE   se800k/PutPicData.s         ; $018A1A Adds bytes to the open picture
        INCLUDE   se800k/DPutPicByte.s        ; $018A30 Adds one byte to the open picture
        INCLUDE   se800k/PutPicWord.s         ; $018A48 Adds a word to the open picture
        INCLUDE   se800k/PutPicLong.s         ; $018A5A Adds a long to the open picture
        INCLUDE   se800k/PutPicPat.s          ; $018A6A Adds a pattern to the open picture
        INCLUDE   se800k/PutPicRect.s         ; $018A76 Adds an opcode and a rectangle to the open picture
        INCLUDE   se800k/PutPicRgn.s          ; $018AB8 Adds a region or a polygon to the open picture
        INCLUDE   se800k/PutPicVerb.s         ; $018AD6 Records the fields of the port that a verb uses
        INCLUDE   se800k/CheckPic.s           ; $018BD4 The start of each standard drawing routine
        INCLUDE   se800k/ScalePt.s            ; $018C9E Scales a width and a height from one rectangle to a different one
        INCLUDE   se800k/MapPt.s              ; $018CF6 Maps a point from one rectangle to a different one
        INCLUDE   se800k/MapRect.s            ; $018D58 Maps a rectangle from one rectangle to a different one
        INCLUDE   se800k/MapRatio.s           ; $018D70 Changes the fraction of a text scale to an equal one

        INCLUDE   se800k/CRSRCORE.s           ; $018DBC Cursor: its image and mouse movement, screen calls, PinRect (QuickDraw/Classic/CrsrCore.a)
        INCLUDE   se800k/FontManager.s        ; $019150 Font Manager (Toolbox/FontMgr/FontMgr.a, FontMgrPatch.a)

; Package Manager and date conversion (Toolbox/PackageMgr.a, SexyDate.a)
        INCLUDE   se800k/PACKDISPATCHER.s     ; $019FFE Package Manager (Toolbox/PackageMgr.a)
        INCLUDE   se800k/SEXYDATE.s           ; $01A0C2 Date conversion (Toolbox/SexyDate.a)

; SCSI Manager and Time Manager (OS/SCSIMgr/SCSIMgrOld.a, OS/TimeMgr/TimeMgr.a)
        INCLUDE   se800k/SCSISTUFF.s          ; $01A19C SCSI Manager (OS/SCSIMgr/SCSIMgrOld.a)
        INCLUDE   se800k/TIMEMGR.s            ; $01A95C Time Manager (OS/TimeMgr/TimeMgr.a)

        INCLUDE   se800k/DSPTABLE.s           ; $01AA9C The packed trap dispatch table (OS/DispTable.a)
        INCLUDE   se800k/ResourceMap.s        ; $01AF1C The map of the resources in ROM (not in Apple's map)
        INCLUDE   se800k/_PACK_5_.s           ; $01B11A PACK 5: elementary functions (Toolbox/SANE/Elems68K1.a, Elems68K2.a, Elems68K3.a)
        INCLUDE   se800k/_PACK_4_.s           ; $01C180 PACK 4: floating-point arithmetic (Toolbox/SANE/FPCtrl.a, FPOps.a, FPBD.a)
        INCLUDE   se800k/_PACK_7_.s           ; $01D340 PACK 7: binary and decimal conversion (Toolbox/SANE/BinDec.a, Str2Dec.a, Dec2Str.a)
        INCLUDE   se800k/_tcsl_0_.s           ; $01D88E tcsl 0: the slide show of the pictures
        INCLUDE   classic/_bbmc_0_.s          ; $01D91C bbmc 0: only the block header. The pictures of the SE are not in this ROM
        INCLUDE   classic/NetBoot.s           ; $01D924 The start from the network: the driver .netBOOT (OS/NetBoot/forXO.a, NetBoot.a, NetBoot.c, BootUtils.a) (not in Apple's map)
        INCLUDE   classic/ATBoot.s            ; $01E30A The driver .ATBOOT: the search for a server and the load of the image (OS/NetBoot/ATBoot.a, GetServer.c, NewProto.a) (not in Apple's map)
        INCLUDE   classic/Hash.s              ; $01EECE The hash function Snefru, for the check of a boot image (OS/NetBoot/Hash/Hash.c, Hash.a) (not in Apple's map)
        INCLUDE   classic/ATBootLoad.s        ; $0218A2 Control calls of .ATBOOT, and the start of the LAP Manager (OS/NetBoot/ATBoot.c, NetBootlmgr.a) (not in Apple's map)
        INCLUDE   classic/BootGlue.s          ; $021DF0 Library code: long arithmetic, glue for the traps, AppleTalk, old bytes of a picture (Libs/InterfaceSrcs/OSTraps.a, pi*.a) (not in Apple's map)
        INCLUDE   classic/ROMDisk2.s          ; $022924 The ROM disk: its last 151 blocks, and old bytes of the pictures of the SE (not in Apple's map)
        INCLUDE   se800k/_SERD_0_.s           ; $031BA6 SERD 0: the serial drivers .AIn, .AOut, .BIn, .BOut
        INCLUDE   se800k/_DRVR_10_.ATP.s      ; $0324A2 DRVR 10: the AppleTalk driver .ATP
        INCLUDE   se800k/_DRVR_9_.MPP.s       ; $033122 DRVR 9: the AppleTalk driver .MPP
        INCLUDE   classic/_DRVR_4_.Sony.s     ; $034678 DRVR 4: the disk driver .Sony, for floppy disks and the HD20 (Drivers/Sony)
        INCLUDE   se800k/_DRVR_3_.Sound.s     ; $036C88 DRVR 3: the sound driver .Sound
        INCLUDE   se800k/_DRVR_40_.XPP.s      ; $037020 DRVR 40: the AppleTalk driver .XPP
        INCLUDE   se800k/_CDEF_0_.s           ; $037A28 CDEF 0: buttons, check boxes and radio buttons (Toolbox/ControlMgr/ButtonCDEF.a)
        INCLUDE   se800k/_CDEF_1_.s           ; $037D52 CDEF 1: scroll bars (Toolbox/ControlMgr/ScrollBarCDEF.a)

; KCHR 0 and KMAP 0: the keyboard layout and the key code map
        INCLUDE   se800k/_KCHR_0_.s           ; $03824C KCHR 0: the keyboard layout
        INCLUDE   se800k/_KMAP_0_.s           ; $0387BE KMAP 0: the key code map

        INCLUDE   se800k/_MBDF_0_.s           ; $03884C MBDF 0: the menu bar (Toolbox/MenuMgr/StandardMBDF.a)
        INCLUDE   se800k/_MDEF_0_.s           ; $038DFA MDEF 0: the standard menu
        INCLUDE   se800k/_WDEF_1_.s           ; $03920A WDEF 1: windows with round corners (Toolbox/WindowMgr/RoundedWDEF.a)
        INCLUDE   se800k/_WDEF_0_.s           ; $0395A4 WDEF 0: standard windows

; CURS 1 to 4 and the fonts: Chicago 12, Geneva 9, Geneva 12, Monaco 9
        INCLUDE   se800k/_CURS_4_.s           ; $039C40 CURS 4: the watch
        INCLUDE   se800k/_CURS_1_.s           ; $039C8C CURS 1: the I-beam
        INCLUDE   se800k/_CURS_3_.s           ; $039CD8 CURS 3: the thick plus
        INCLUDE   se800k/_CURS_2_.s           ; $039D24 CURS 2: the thin cross
        INCLUDE   se800k/_FONT_12_.s          ; $039D70 FONT 12: Chicago 12
        INCLUDE   se800k/_FONT_0_Chicago.s    ; $03AB5A FONT 0: the name of the font family Chicago
        INCLUDE   se800k/_FONT_393_.s         ; $03AB62 FONT 393: Geneva 9
        INCLUDE   se800k/_FONT_396_.s         ; $03B58C FONT 396: Geneva 12
        INCLUDE   se800k/_FONT_521_.s         ; $03C1FC FONT 521: Monaco 9

        INCLUDE   classic/Filler.s            ; $03CBA8 Unused space: the initials of the ROM team, repeated (not in Apple's map)
        INCLUDE   classic/SonyDriver2.s       ; $03D000 The second part of the disk driver .Sony, and a routine for the power-on tests (Drivers/Sony) (not in Apple's map)
        INCLUDE   classic/Screen.s            ; $03E000 The driver .Screen for the brightness, and the jumps to the code that is new in this ROM (not in Apple's map)
        INCLUDE   classic/EDisk.s             ; $03E1BE The driver .EDisk for the ROM disk (Drivers/EDisk/EDiskDriver.a) (not in Apple's map)
        INCLUDE   classic/BurnIn.s            ; $03E9F6 The burn-in: tests of a new logic board in the factory (OS/StartMgr/USTPram.a, USTNonCritTsts.a) (not in Apple's map)
        INCLUDE   classic/XOPatches.s         ; $03F65A The description of the machine, and the changes for the start and the disk driver (not in Apple's map)
        INCLUDE   classic/Filler2.s           ; $03F920 Unused space: the initials of the ROM team, repeated, and the date of the ROM (not in Apple's map)
        INCLUDE   classic/ROMDisk.s           ; $040000 The ROM disk: its header, the table of its blocks, and the first 591 blocks (not in Apple's map)
