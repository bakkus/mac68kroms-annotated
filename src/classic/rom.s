; The ROM of the Macintosh Classic (1990), 512K, checksum $A49F9914. This file includes all modules in
; address order. `src/se800k/rom.s` tells how to read the source.
; Most files are those of the first SE, because their bytes are the same at the same addresses.
;
; WHERE TO START. The list in `se800k/rom.s` is also for this ROM. The files without
; `se800k/` are those of this ROM. The Classic has these new parts:
;
;     jumps to the new code         03E000-Screen.s
;     type of the machine           03F65A-XOPatches.s
;     brightness of the screen      03E000-Screen.s
;     ROM disk                      03E1BE-EDisk.s for the driver, 040000-ROMDisk.s and
;                                   022924-ROMDisk2.s for the data
;     start from the network        01D91C-NetBoot.s, and then 01E30A-ATBoot.s,
;                                   0218A2-ATBootLoad.s, 01EECE-Hash.s, 021DF0-BootGlue.s
;     burn-in tests in the factory  03E9F6-BurnIn.s
;
; The disk driver has 2 files here, 034678-SonyDriver.s and 03D000-SonyDriver2.s. The parameter RAM
; of the new parts is in the table of 009BD8-SysUtil.s. SonyVars.inc has the constants of the disk
; driver with a different value here.

        INCLUDE   classic/SonyVars.inc
        INCLUDE   include/apple.inc
        INCLUDE   include/ours.inc
        INCLUDE   include/lowmem.inc
        INCLUDE   include/traps.inc

        INCLUDE   classic/000000-Header.s        ; ROM header: checksum, reset vectors, the jumps at fixed addresses
        INCLUDE   classic/000048-StartInit.s     ; Start-up: chips, RAM, low memory, managers (Apple: OS/StartMgr/StartInit.a)
        INCLUDE   classic/000666-BootSetup.s     ; Set-up of time, trap dispatcher, memory, resources and files at start-up
        INCLUDE   se800k/000C8E-StartSearch.s    ; Search for a start-up disk, boot blocks, happy Mac and question mark (OS/StartMgr/StartSearch.a)
        INCLUDE   se800k/001092-StartFail.s      ; Critical error screen (OS/StartMgr/StartFail.a)
        INCLUDE   se800k/001284-StartErr.s       ; Exception vectors and the system error handler (OS/StartMgr/StartErr.a, StartAlert.a)
        INCLUDE   classic/001BDE-SelfTest.s      ; Power-on self-test and the test monitor (OS/StartMgr/USTStartUp.a, USTTestMgr.a)
        INCLUDE   classic/0025CC-ClockPRAM.s     ; Tests of the RAM and the ROM for the self-test, and _SysBeep (OS/StartMgr/STCritTests.a)
        INCLUDE   se800k/0029EA-BootBeep.s       ; Start-up beep, and the traps _Enqueue and _Dequeue (OS/Queue.a)
        INCLUDE   se800k/002B24-Interrupts.s     ; Interrupt handlers and VBL tasks (OS/InterruptHandlers.a, VerticalRetraceMgr.a)
        INCLUDE   se800k/002CB6-TrapDispatcher.s ; A-trap dispatcher (OS/TrapDispatcher/Dispatch.a)
        INCLUDE   se800k/002DBA-DeviceMgr.s      ; Device Manager (OS/DeviceMgr.a)
        INCLUDE   se800k/003306-ADBMgr.s         ; Apple Desktop Bus Manager, keyboard and mouse (OS/ADBMgr/ADBMgr.a)
        INCLUDE   se800k/003EE6-OSEventMgr.s     ; Operating System Event Manager (OS/OSEventMgr.a)
        INCLUDE   se800k/00404C-SCSIBoot.s       ; Start-up from SCSI disks, and the queue of the file calls (OS/SCSIMgr/SCSIBoot.a, OS/HFS/TFS.a)
        INCLUDE   se800k/0044AE-TFS.s            ; File system: Disk Switch alert, eject and common code (OS/HFS/TFS.a, TFSCOMMON.a)
        INCLUDE   se800k/004838-TFSVOL.s         ; File system: volumes and working directories (OS/HFS/TFSVOL.a, MFSVOL.a)
        INCLUDE   se800k/005A8C-TFSDIR.s         ; File system: open, create, delete, move, file information, names (OS/HFS/TFSDIR1-3.a, MFSDIR1-2.a)
        INCLUDE   se800k/006968-TFSRFN.s         ; File system: read, write, size and close of an open file (OS/HFS/TFSRFN1-3.a, MFSRFN1-3.a)
        INCLUDE   se800k/007262-Extents.s        ; File system: volume space and file extents (OS/HFS/VSM.a, FXM.a)
        INCLUDE   se800k/007B12-Catalog.s        ; File system: the catalog (OS/HFS/CMSVCS.a, CMMAINT.a)
        INCLUDE   se800k/0081AC-BTree.s          ; File system: B*-trees (OS/HFS/BTSVCS.a, BTALLOC.a, BTMAINT1-2.a)
        INCLUDE   se800k/0091EE-Cache.s          ; File system: block cache and disk access (OS/HFS/Cache.a, CacheIO.a)
        INCLUDE   se800k/009896-SegmentLoader.s  ; Segment Loader (Toolbox/SegmentLoader/SegmentLoader.a)
        INCLUDE   se800k/009BD8-SysUtil.s        ; Strings, parameter RAM, date and other utilities (OS/SysUtil.a, Clock.a)
        INCLUDE   se800k/00A352-MemoryMgr.s      ; Memory Manager (OS/MemoryMgr/MemoryMgr.a, MemoryMgrInternal.a)
        INCLUDE   se800k/00B4FC-EventMgr.s       ; Toolbox Event Manager (Toolbox/ToolboxEventMgr/ToolboxEventMgr.a)
        INCLUDE   se800k/00B7E6-WindowMgr.s      ; Window Manager (Toolbox/WindowMgr/WindowMgr.a)
        INCLUDE   se800k/00C94A-MenuMgr.s        ; Menu Manager (Toolbox/MenuMgr/MenuMgr.a)
        INCLUDE   se800k/00D382-ControlMgr.s     ; Control Manager (Toolbox/ControlMgr/ControlMgr.a)
        INCLUDE   se800k/00D958-ResourceMgr.s    ; Resource Manager (Toolbox/ResourceMgr/ResourceMgr.a)
        INCLUDE   se800k/00EECA-DialogMgr.s      ; Dialog Manager (Toolbox/DialogMgr/DialogMgr.a)
        INCLUDE   se800k/00FBB6-Munger.s         ; Munger, copies of handles, MacApp method calls and fixed-point numbers (Toolbox/Munger/Munger.a)
        INCLUDE   se800k/01021C-DeskMgr.s        ; Desk Manager, and calls that get objects from resources (Toolbox/DeskMgr/DeskMgr.a, GetMgr.a)
        INCLUDE   se800k/0106E4-TextEdit.s       ; TextEdit (Toolbox/TextEdit/TextEdit.a, StyledTextEdit.a)
        INCLUDE   se800k/0125F6-ScrapPrint.s     ; Scrap Manager and printing glue (Toolbox/ScrapMgr/ScrapMgr.a, Toolbox/Printing/PrintGlue.a)
        INCLUDE   se800k/0129FC-QDUtil.s         ; QuickDraw: cursor calls, utilities, globals, ports (LCursor.a, Util.a, GrafAsm.a)
        INCLUDE   se800k/0131EC-QDText.s         ; QuickDraw: text (Text.a, DrawText.a)
        INCLUDE   se800k/013DD8-QDLines.s        ; QuickDraw: lines (Lines.a, DrawLine.a, PutLine.a)
        INCLUDE   se800k/0145EE-QDRects.s        ; QuickDraw: rectangles (Rects.a)
        INCLUDE   se800k/0149F4-QDBitBlt.s       ; QuickDraw: bit transfer, standard routine for round rectangles (BitBlt.a, RgnBlt.a, RRects.a)
        INCLUDE   se800k/015472-QDOvals.s        ; QuickDraw: round rectangles, ovals, arcs and angles (RRects.a, Ovals.a, Arcs.a, Angles.a)
        INCLUDE   se800k/0160F2-QDRegions.s      ; QuickDraw: polygons, regions and StdBits (Polygons.a, Regions.a, RgnOp.a, SeekRgn.a, Bitmaps.a)
        INCLUDE   se800k/0171C6-QDBitmaps.s      ; QuickDraw: bitmaps and stretch (Bitmaps.a, Stretch.a)
        INCLUDE   se800k/01804C-QDPictures.s     ; QuickDraw: pictures, table of the cursor routines (Pictures.a)
        INCLUDE   se800k/018DCC-Cursor.s         ; Cursor: drawing and mouse movement (QuickDraw/Classic/CrsrCore.a)
        INCLUDE   se800k/019150-FontMgr.s        ; Font Manager (Toolbox/FontMgr/FontMgr.a, FontMgrPatch.a)
        INCLUDE   se800k/019FFE-PackageMgr.s     ; Package Manager and date conversion (Toolbox/PackageMgr.a, SexyDate.a)
        INCLUDE   se800k/01A19C-SCSIMgr.s        ; SCSI Manager and Time Manager (OS/SCSIMgr/SCSIMgrOld.a, OS/TimeMgr/TimeMgr.a)
        INCLUDE   se800k/01AA9C-TrapTable.s      ; The packed trap dispatch table (OS/DispTable.a)
        INCLUDE   se800k/01AF1C-ResourceMap.s    ; The map of the resources in ROM
        INCLUDE   se800k/01B11A-PACK5.s          ; PACK 5: elementary functions (Toolbox/SANE/Elems68K1.a, Elems68K2.a, Elems68K3.a)
        INCLUDE   se800k/01C180-PACK4.s          ; PACK 4: floating-point arithmetic (Toolbox/SANE/FPCtrl.a, FPOps.a, FPBD.a)
        INCLUDE   se800k/01D340-PACK7.s          ; PACK 7: binary and decimal conversion (Toolbox/SANE/BinDec.a, Str2Dec.a, Dec2Str.a)
        INCLUDE   se800k/01D88E-tcsl.s           ; tcsl 0: the slide show of the pictures
        INCLUDE   classic/01D91C-NetBoot.s       ; The start over the network: the driver .netBOOT (OS/NetBoot/forXO.a, NetBoot.a, NetBoot.c, BootUtils.a)
        INCLUDE   classic/01E30A-ATBoot.s        ; The driver .ATBOOT: the search for a server and the load of the image (OS/NetBoot/ATBoot.a, GetServer.c, NewProto.a)
        INCLUDE   classic/01EECE-Hash.s          ; The hash function Snefru, for the check of a boot image (OS/NetBoot/Hash/Hash.c, Hash.a)
        INCLUDE   classic/0218A2-ATBootLoad.s    ; Control calls of .ATBOOT, and the start of the LAP Manager (OS/NetBoot/ATBoot.c, NetBootlmgr.a)
        INCLUDE   classic/021DF0-BootGlue.s      ; Library code: long arithmetic, glue for the traps, AppleTalk (Libs/InterfaceSrcs/OSTraps.a, pi*.a)
        INCLUDE   classic/022924-ROMDisk2.s      ; The ROM disk: its last 151 blocks, and old bytes of the pictures of the SE
        INCLUDE   se800k/031BA6-SerialDriver.s   ; SERD 0: the serial drivers .AIn, .AOut, .BIn, .BOut
        INCLUDE   se800k/0324A2-ATP.s            ; DRVR 10: the AppleTalk driver .ATP
        INCLUDE   se800k/033122-MPP.s            ; DRVR 9: the AppleTalk driver .MPP
        INCLUDE   classic/034678-SonyDriver.s    ; DRVR 4: the disk driver .Sony, for floppy disks and the HD20 (Drivers/Sony)
        INCLUDE   se800k/036C88-SoundDriver.s    ; DRVR 3: the sound driver .Sound
        INCLUDE   se800k/037020-XPP.s            ; DRVR 40: the AppleTalk driver .XPP
        INCLUDE   se800k/037A28-ButtonCDEF.s     ; CDEF 0: buttons, check boxes and radio buttons (Toolbox/ControlMgr/ButtonCDEF.a)
        INCLUDE   se800k/037D52-ScrollBarCDEF.s  ; CDEF 1: scroll bars (Toolbox/ControlMgr/ScrollBarCDEF.a)
        INCLUDE   se800k/03824C-Keyboard.s       ; KCHR 0 and KMAP 0: the keyboard layout and the key code map
        INCLUDE   se800k/03884C-MBDF.s           ; MBDF 0: the menu bar (Toolbox/MenuMgr/StandardMBDF.a)
        INCLUDE   se800k/038DFA-MDEF.s           ; MDEF 0: the standard menu
        INCLUDE   se800k/03920A-WDEF1.s          ; WDEF 1: windows with round corners (Toolbox/WindowMgr/RoundedWDEF.a)
        INCLUDE   se800k/0395A4-WDEF0.s          ; WDEF 0: standard windows
        INCLUDE   se800k/039C40-CursFont.s       ; CURS 1 to 4 and the fonts: Chicago 12, Geneva 9, Geneva 12, Monaco 9
        INCLUDE   classic/03CBA8-Filler.s        ; Unused space: the initials of the ROM team, repeated
        INCLUDE   classic/03D000-SonyDriver2.s   ; The second part of the disk driver .Sony, and a routine for the self-test
        INCLUDE   classic/03E000-Screen.s        ; The driver .Screen for the brightness, and the jumps to the code that is new in this ROM
        INCLUDE   classic/03E1BE-EDisk.s         ; The driver .EDisk for the ROM disk (Drivers/EDisk/EDiskDriver.a)
        INCLUDE   classic/03E9F6-BurnIn.s        ; The burn-in: tests of a new logic board in the factory (OS/StartMgr/USTPram.a, USTNonCritTsts.a)
        INCLUDE   classic/03F65A-XOPatches.s     ; The description of the machine, and the changes for the start and the disk driver
        INCLUDE   classic/03F920-Filler2.s       ; Unused space, and the date of the ROM
        INCLUDE   classic/040000-ROMDisk.s       ; The ROM disk: its header, the table of its blocks, and the first 591 blocks
