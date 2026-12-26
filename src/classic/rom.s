; The ROM of the Macintosh Classic (1990), 512K, checksum $A49F9914. This file includes all modules in
; address order. `src/se800k/rom.s` tells how to read the source.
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
; The disk driver has 2 files here, SonyDriver.s and SonyDriver2.s. The parameter RAM
; of the new parts is in the table of SysUtil.s. SonyVars.inc has the constants of the disk
; driver with a different value here.

        INCLUDE   classic/SonyVars.inc
        INCLUDE   include/apple.inc
        INCLUDE   include/ours.inc
        INCLUDE   include/lowmem.inc
        INCLUDE   include/traps.inc

        INCLUDE   classic/Header.s               ; $000000 ROM header: checksum, reset vectors, the jumps at constant addresses
        INCLUDE   classic/StartInit.s            ; $000048 Start-up: chips, RAM, low memory, managers (Apple: OS/StartMgr/StartInit.a)
        INCLUDE   classic/BootSetup.s            ; $000666 Set-up of time, trap dispatcher, memory, resources and files at start-up
        INCLUDE   se800k/StartSearch.s           ; $000C8E Search for a start-up disk, boot blocks, Happy Mac and question mark (OS/StartMgr/StartSearch.a)
        INCLUDE   se800k/StartFail.s             ; $001092 Critical error screen (OS/StartMgr/StartFail.a)
        INCLUDE   se800k/StartErr.s              ; $001284 Exception vectors and the system error handler (OS/StartMgr/StartErr.a, StartAlert.a)
        INCLUDE   classic/SelfTest.s             ; $001BDE The power-on tests and the test monitor (OS/StartMgr/USTStartUp.a, USTTestMgr.a)
        INCLUDE   classic/ClockPRAM.s            ; $0025CC Tests of the RAM and the ROM at power-on, and _SysBeep (OS/StartMgr/STCritTests.a)
        INCLUDE   se800k/BootBeep.s              ; $0029EA Start-up beep, and the traps _Enqueue and _Dequeue (OS/Queue.a)
        INCLUDE   se800k/Interrupts.s            ; $002B24 Interrupt handlers and VBL tasks (OS/InterruptHandlers.a, VerticalRetraceMgr.a)
        INCLUDE   se800k/TrapDispatcher.s        ; $002CB6 A-trap dispatcher (OS/TrapDispatcher/Dispatch.a)
        INCLUDE   se800k/DeviceMgr.s             ; $002DBA Device Manager (OS/DeviceMgr.a)
        INCLUDE   se800k/ADBMgr.s                ; $003306 Apple Desktop Bus Manager, keyboard and mouse (OS/ADBMgr/ADBMgr.a)
        INCLUDE   se800k/OSEventMgr.s            ; $003EE6 Operating System Event Manager (OS/OSEventMgr.a)
        INCLUDE   se800k/SCSIBoot.s              ; $00404C Start-up from SCSI disks, and the queue of the file calls (OS/SCSIMgr/SCSIBoot.a, OS/HFS/TFS.a)
        INCLUDE   se800k/TFS.s                   ; $0044AE File system: Disk Switch alert, eject and common code (OS/HFS/TFS.a, TFSCOMMON.a)
        INCLUDE   se800k/TFSVOL.s                ; $004838 File system: volumes and working directories (OS/HFS/TFSVOL.a, MFSVOL.a)
        INCLUDE   se800k/TFSDIR.s                ; $005A8C File system: open, create, delete, move, file information, names (OS/HFS/TFSDIR1-3.a, MFSDIR1-2.a)
        INCLUDE   se800k/TFSRFN.s                ; $006968 File system: read, write, size and close of an open file (OS/HFS/TFSRFN1-3.a, MFSRFN1-3.a)
        INCLUDE   se800k/Extents.s               ; $007262 File system: volume space and file extents (OS/HFS/VSM.a, FXM.a)
        INCLUDE   se800k/Catalog.s               ; $007B12 File system: the catalog (OS/HFS/CMSVCS.a, CMMAINT.a)
        INCLUDE   se800k/BTree.s                 ; $0081AC File system: B*-trees (OS/HFS/BTSVCS.a, BTALLOC.a, BTMAINT1-2.a)
        INCLUDE   se800k/Cache.s                 ; $0091EE File system: block cache and disk access (OS/HFS/Cache.a, CacheIO.a)
        INCLUDE   se800k/SegmentLoader.s         ; $009896 Segment Loader (Toolbox/SegmentLoader/SegmentLoader.a)
        INCLUDE   se800k/SysUtil.s               ; $009BD8 Strings, parameter RAM, date and other utilities (OS/SysUtil.a, Clock.a)
        INCLUDE   se800k/MemoryMgr.s             ; $00A352 Memory Manager (OS/MemoryMgr/MemoryMgr.a, MemoryMgrInternal.a)
        INCLUDE   se800k/EventMgr.s              ; $00B4FC Toolbox Event Manager (Toolbox/ToolboxEventMgr/ToolboxEventMgr.a)
        INCLUDE   se800k/WindowMgr.s             ; $00B7E6 Window Manager (Toolbox/WindowMgr/WindowMgr.a)
        INCLUDE   se800k/MenuMgr.s               ; $00C94A Menu Manager (Toolbox/MenuMgr/MenuMgr.a)
        INCLUDE   se800k/ControlMgr.s            ; $00D382 Control Manager (Toolbox/ControlMgr/ControlMgr.a)
        INCLUDE   se800k/ResourceMgr.s           ; $00D958 Resource Manager (Toolbox/ResourceMgr/ResourceMgr.a)
        INCLUDE   se800k/DialogMgr.s             ; $00EECA Dialog Manager (Toolbox/DialogMgr/DialogMgr.a)
        INCLUDE   se800k/Munger.s                ; $00FBB6 Munger, copies of handles, MacApp method calls and fixed-point numbers (Toolbox/Munger/Munger.a)
        INCLUDE   se800k/DeskMgr.s               ; $01021C Desk Manager, and calls that get objects from resources (Toolbox/DeskMgr/DeskMgr.a, GetMgr.a)
        INCLUDE   se800k/TextEdit.s              ; $0106E4 TextEdit (Toolbox/TextEdit/TextEdit.a, StyledTextEdit.a)
        INCLUDE   se800k/ScrapPrint.s            ; $0125F6 Scrap Manager and printing glue (Toolbox/ScrapMgr/ScrapMgr.a, Toolbox/Printing/PrintGlue.a)
        INCLUDE   se800k/QDUtil.s                ; $0129FC QuickDraw: cursor calls, utilities, globals, ports (LCursor.a, Util.a, GrafAsm.a)
        INCLUDE   se800k/QDText.s                ; $0131EC QuickDraw: text (Text.a, DrawText.a)
        INCLUDE   se800k/QDLines.s               ; $013DD8 QuickDraw: lines (Lines.a, DrawLine.a, PutLine.a)
        INCLUDE   se800k/QDRects.s               ; $0145EE QuickDraw: rectangles (Rects.a)
        INCLUDE   se800k/QDBitBlt.s              ; $0149F4 QuickDraw: bit transfer, standard routine for round rectangles (BitBlt.a, RgnBlt.a, RRects.a)
        INCLUDE   se800k/QDOvals.s               ; $015472 QuickDraw: round rectangles, ovals, arcs and angles (RRects.a, Ovals.a, Arcs.a, Angles.a)
        INCLUDE   se800k/QDRegions.s             ; $0160F2 QuickDraw: polygons, regions and StdBits (Polygons.a, Regions.a, RgnOp.a, SeekRgn.a, Bitmaps.a)
        INCLUDE   se800k/QDBitmaps.s             ; $0171C6 QuickDraw: bitmaps and stretch (Bitmaps.a, Stretch.a)
        INCLUDE   se800k/QDPictures.s            ; $01804C QuickDraw: pictures, table of the cursor routines (Pictures.a)
        INCLUDE   se800k/Cursor.s                ; $018DCC Cursor: its image and mouse movement (QuickDraw/Classic/CrsrCore.a)
        INCLUDE   se800k/FontMgr.s               ; $019150 Font Manager (Toolbox/FontMgr/FontMgr.a, FontMgrPatch.a)
        INCLUDE   se800k/PackageMgr.s            ; $019FFE Package Manager and date conversion (Toolbox/PackageMgr.a, SexyDate.a)
        INCLUDE   se800k/SCSIMgr.s               ; $01A19C SCSI Manager and Time Manager (OS/SCSIMgr/SCSIMgrOld.a, OS/TimeMgr/TimeMgr.a)
        INCLUDE   se800k/TrapTable.s             ; $01AA9C The packed trap dispatch table (OS/DispTable.a)
        INCLUDE   se800k/ResourceMap.s           ; $01AF1C The map of the resources in ROM
        INCLUDE   se800k/PACK5.s                 ; $01B11A PACK 5: elementary functions (Toolbox/SANE/Elems68K1.a, Elems68K2.a, Elems68K3.a)
        INCLUDE   se800k/PACK4.s                 ; $01C180 PACK 4: floating-point arithmetic (Toolbox/SANE/FPCtrl.a, FPOps.a, FPBD.a)
        INCLUDE   se800k/PACK7.s                 ; $01D340 PACK 7: binary and decimal conversion (Toolbox/SANE/BinDec.a, Str2Dec.a, Dec2Str.a)
        INCLUDE   se800k/tcsl.s                  ; $01D88E tcsl 0: the slide show of the pictures
        INCLUDE   classic/NetBoot.s              ; $01D91C The start over the network: the driver .netBOOT (OS/NetBoot/forXO.a, NetBoot.a, NetBoot.c, BootUtils.a)
        INCLUDE   classic/ATBoot.s               ; $01E30A The driver .ATBOOT: the search for a server and the load of the image (OS/NetBoot/ATBoot.a, GetServer.c, NewProto.a)
        INCLUDE   classic/Hash.s                 ; $01EECE The hash function Snefru, for the check of a boot image (OS/NetBoot/Hash/Hash.c, Hash.a)
        INCLUDE   classic/ATBootLoad.s           ; $0218A2 Control calls of .ATBOOT, and the start of the LAP Manager (OS/NetBoot/ATBoot.c, NetBootlmgr.a)
        INCLUDE   classic/BootGlue.s             ; $021DF0 Library code: long arithmetic, glue for the traps, AppleTalk (Libs/InterfaceSrcs/OSTraps.a, pi*.a)
        INCLUDE   classic/ROMDisk2.s             ; $022924 The ROM disk: its last 151 blocks, and old bytes of the pictures of the SE
        INCLUDE   se800k/SerialDriver.s          ; $031BA6 SERD 0: the serial drivers .AIn, .AOut, .BIn, .BOut
        INCLUDE   se800k/ATP.s                   ; $0324A2 DRVR 10: the AppleTalk driver .ATP
        INCLUDE   se800k/MPP.s                   ; $033122 DRVR 9: the AppleTalk driver .MPP
        INCLUDE   classic/SonyDriver.s           ; $034678 DRVR 4: the disk driver .Sony, for floppy disks and the HD20 (Drivers/Sony)
        INCLUDE   se800k/SoundDriver.s           ; $036C88 DRVR 3: the sound driver .Sound
        INCLUDE   se800k/XPP.s                   ; $037020 DRVR 40: the AppleTalk driver .XPP
        INCLUDE   se800k/ButtonCDEF.s            ; $037A28 CDEF 0: buttons, check boxes and radio buttons (Toolbox/ControlMgr/ButtonCDEF.a)
        INCLUDE   se800k/ScrollBarCDEF.s         ; $037D52 CDEF 1: scroll bars (Toolbox/ControlMgr/ScrollBarCDEF.a)
        INCLUDE   se800k/Keyboard.s              ; $03824C KCHR 0 and KMAP 0: the keyboard layout and the key code map
        INCLUDE   se800k/MBDF.s                  ; $03884C MBDF 0: the menu bar (Toolbox/MenuMgr/StandardMBDF.a)
        INCLUDE   se800k/MDEF.s                  ; $038DFA MDEF 0: the standard menu
        INCLUDE   se800k/WDEF1.s                 ; $03920A WDEF 1: windows with round corners (Toolbox/WindowMgr/RoundedWDEF.a)
        INCLUDE   se800k/WDEF0.s                 ; $0395A4 WDEF 0: standard windows
        INCLUDE   se800k/CursFont.s              ; $039C40 CURS 1 to 4 and the fonts: Chicago 12, Geneva 9, Geneva 12, Monaco 9
        INCLUDE   classic/Filler.s               ; $03CBA8 Unused space: the initials of the ROM team, repeated
        INCLUDE   classic/SonyDriver2.s          ; $03D000 The second part of the disk driver .Sony, and a routine for the power-on tests
        INCLUDE   classic/Screen.s               ; $03E000 The driver .Screen for the brightness, and the jumps to the code that is new in this ROM
        INCLUDE   classic/EDisk.s                ; $03E1BE The driver .EDisk for the ROM disk (Drivers/EDisk/EDiskDriver.a)
        INCLUDE   classic/BurnIn.s               ; $03E9F6 The burn-in: tests of a new logic board in the factory (OS/StartMgr/USTPram.a, USTNonCritTsts.a)
        INCLUDE   classic/XOPatches.s            ; $03F65A The description of the machine, and the changes for the start and the disk driver
        INCLUDE   classic/Filler2.s              ; $03F920 Unused space, and the date of the ROM
        INCLUDE   classic/ROMDisk.s              ; $040000 The ROM disk: its header, the table of its blocks, and the first 591 blocks
