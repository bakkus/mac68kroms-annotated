; The ROM of the Macintosh SE (1987), 256K, checksum $B2E362A8. This file includes all modules in
; address order, with the offset of each.
;
; WHERE TO START. The start of a file with a * is about a full group of modules.
;
;     from power-on to the disk     StartInit.s *, and then the modules in its list
;     how a call gets to the ROM    TrapDispatcher.s, TrapTable.s
;     memory                        MemoryMgr.s
;     interrupts                    Interrupts.s
;     drivers                       DeviceMgr.s, SonyDriver.s, SerialDriver.s,
;                                   SoundDriver.s
;     files                         TFS.s *, and then the modules in its table
;     SCSI disks                    SCSIBoot.s, SCSIMgr.s
;     keys and mouse                ADBMgr.s, Keyboard.s, OSEventMgr.s,
;                                   Cursor.s
;     windows, menus, controls      EventMgr.s *, and then the modules in its 2 tables
;     resources                     ResourceMgr.s, ResourceMap.s
;     the start of a program        SegmentLoader.s
;     drawing                       QDUtil.s *, and then the modules in its list
;     text                          QDText.s, FontMgr.s, TextEdit.s
;     AppleTalk                     MPP.s, ATP.s, XPP.s
;     numbers                       PACK4.s, PACK5.s, PACK7.s, and
;                                   Munger.s for fixed-point numbers
;     clock, parameter RAM          SysUtil.s
;     errors                        StartErr.s, StartFail.s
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

        INCLUDE   se800k/Header.s                ; $000000 ROM header: checksum, reset vectors, the jumps at constant addresses
        INCLUDE   se800k/StartInit.s             ; $000048 Start-up: chips, RAM, low memory, managers (Apple: OS/StartMgr/StartInit.a)
        INCLUDE   se800k/BootSetup.s             ; $000666 Set-up of time, trap dispatcher, memory, resources and files at start-up
        INCLUDE   se800k/StartSearch.s           ; $000C8E Search for a start-up disk, boot blocks, Happy Mac and question mark (OS/StartMgr/StartSearch.a)
        INCLUDE   se800k/StartFail.s             ; $001092 Critical error screen (OS/StartMgr/StartFail.a)
        INCLUDE   se800k/StartErr.s              ; $001284 Exception vectors and the system error handler (OS/StartMgr/StartErr.a, StartAlert.a)
        INCLUDE   se800k/SelfTest.s              ; $001BDE The power-on tests and the test monitor (OS/StartMgr/USTStartUp.a, USTTestMgr.a)
        INCLUDE   se800k/ClockPRAM.s             ; $0025CC Tests of the RAM and the ROM at power-on, and _SysBeep (OS/StartMgr/STCritTests.a)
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
        INCLUDE   se800k/Pictures.s              ; $01D91C bbmc 0: 4 photographs of groups of persons
        INCLUDE   se800k/SerialDriver.s          ; $031BA6 SERD 0: the serial drivers .AIn, .AOut, .BIn, .BOut
        INCLUDE   se800k/ATP.s                   ; $0324A2 DRVR 10: the AppleTalk driver .ATP
        INCLUDE   se800k/MPP.s                   ; $033122 DRVR 9: the AppleTalk driver .MPP
        INCLUDE   se800k/SonyDriver.s            ; $034678 DRVR 4: the disk driver .Sony, for floppy disks and the HD20 (Drivers/Sony)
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
        INCLUDE   se800k/Filler.s                ; $03CBA8 Unused space: the initials of the ROM team, repeated, and the date of the ROM
