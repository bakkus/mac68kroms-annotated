; The ROM of the Macintosh SE (1987), 256K, checksum $B2E362A8. This file includes all modules in
; address order. The file name of a module starts with its offset in the ROM.
;
; WHERE TO START. The start of a file with a * is about a full group of modules.
;
;     from power-on to the disk     000048-StartInit.s *, and then the modules in its list
;     how a call gets to the ROM    002CB6-TrapDispatcher.s, 01AA9C-TrapTable.s
;     memory                        00A352-MemoryMgr.s
;     interrupts                    002B24-Interrupts.s
;     drivers                       002DBA-DeviceMgr.s, 034678-SonyDriver.s, 031BA6-SerialDriver.s,
;                                   036C88-SoundDriver.s
;     files                         0044AE-TFS.s *, and then the modules in its table
;     SCSI disks                    00404C-SCSIBoot.s, 01A19C-SCSIMgr.s
;     keys and mouse                003306-ADBMgr.s, 03824C-Keyboard.s, 003EE6-OSEventMgr.s,
;                                   018DCC-Cursor.s
;     windows, menus, controls      00B4FC-EventMgr.s *, and then the modules in its 2 tables
;     resources                     00D958-ResourceMgr.s, 01AF1C-ResourceMap.s
;     the start of a program        009896-SegmentLoader.s
;     drawing                       0129FC-QDUtil.s *, and then the modules in its list
;     text                          0131EC-QDText.s, 019150-FontMgr.s, 0106E4-TextEdit.s
;     AppleTalk                     033122-MPP.s, 0324A2-ATP.s, 037020-XPP.s
;     numbers                       01C180-PACK4.s, 01B11A-PACK5.s, 01D340-PACK7.s, and
;                                   00FBB6-Munger.s for fixed-point numbers
;     clock, parameter RAM          009BD8-SysUtil.s
;     errors                        001284-StartErr.s, 001092-StartFail.s
;
; HOW TO READ THE SOURCE. The syntax is that of Motorola and of Apple's MPW Assembler, for the MRI
; mode of the GNU assembler.
;
;     Name:            a routine or a table
;     Name.exit:       a label inside the routine Name. A comment calls it `.exit`
;     $004664          in a comment: an offset in the ROM. The ROM is at $400000 when the SE runs
;     _Name            a trap. The macros are in include/traps.inc
;     Name:  ours      in a description: no official name known - a name was inferred from the code
;                      and created for this project
;     Name:  Apple     the name comes from Apple's source: the file and line
;     Map:             the names of this address in Apple's ROM map (MPW 3.5), from
;                      github.com/cy384/68k-mac-rom-maps. Each one is a label
;     In: Out: Uses:   the arguments, the results, and the registers that the routine changes
;     Apple:           the same routine in Apple's source of 1994: file and lines, below
;                      base/SuperMarioProj.1994-02-09/ in github.com/elliotnunn/supermario
;     Doc:             the chapter of Apple's documents
;
; The constants are in include/. apple.inc has Apple's names, lowmem.inc has the low-memory
; variables, and ours.inc has the names that are not from Apple.

        INCLUDE   se800k/SonyVars.inc
        INCLUDE   include/apple.inc
        INCLUDE   include/ours.inc
        INCLUDE   include/lowmem.inc
        INCLUDE   include/traps.inc

        INCLUDE   se800k/000000-Header.s         ; ROM header: checksum, reset vectors, the jumps at fixed addresses
        INCLUDE   se800k/000048-StartInit.s      ; Start-up: chips, RAM, low memory, managers (Apple: OS/StartMgr/StartInit.a)
        INCLUDE   se800k/000666-BootSetup.s      ; Set-up of time, trap dispatcher, memory, resources and files at start-up
        INCLUDE   se800k/000C8E-StartSearch.s    ; Search for a start-up disk, boot blocks, happy Mac and question mark (OS/StartMgr/StartSearch.a)
        INCLUDE   se800k/001092-StartFail.s      ; Critical error screen (OS/StartMgr/StartFail.a)
        INCLUDE   se800k/001284-StartErr.s       ; Exception vectors and the system error handler (OS/StartMgr/StartErr.a, StartAlert.a)
        INCLUDE   se800k/001BDE-SelfTest.s       ; Power-on self-test and the test monitor (OS/StartMgr/USTStartUp.a, USTTestMgr.a)
        INCLUDE   se800k/0025CC-ClockPRAM.s      ; Tests of the RAM and the ROM for the self-test, and _SysBeep (OS/StartMgr/STCritTests.a)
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
        INCLUDE   se800k/01D91C-Pictures.s       ; bbmc 0: 4 photographs of groups of persons
        INCLUDE   se800k/031BA6-SerialDriver.s   ; SERD 0: the serial drivers .AIn, .AOut, .BIn, .BOut
        INCLUDE   se800k/0324A2-ATP.s            ; DRVR 10: the AppleTalk driver .ATP
        INCLUDE   se800k/033122-MPP.s            ; DRVR 9: the AppleTalk driver .MPP
        INCLUDE   se800k/034678-SonyDriver.s     ; DRVR 4: the disk driver .Sony, for floppy disks and the HD20 (Drivers/Sony)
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
        INCLUDE   se800k/03CBA8-Filler.s         ; Unused space: the initials of the ROM team, repeated, and the date of the ROM
