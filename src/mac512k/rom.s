; The ROM of the Macintosh 512K (October 1984), 64K, checksum $28BA4E50.
; This file includes every module in address order, with the offset of each.
;
; WHERE TO START.
;
;     from power-on to the disk     MYROM.s, BootData.s, MEMTEST.s
;     how a call gets to the ROM    DSPATCH.s, DSPTABLE.s
;     memory                        HEAP.s
;     interrupts                    IntHnd.s, VBLCORE.s
;     drivers                       IOCORE.s, Sony.s, Serial.s, Sound.s
;     files                         MFSQueue.s, MFSVol.s, MFSDir.s, MFSIO.s
;     keys, mouse, cursor           KBDMNGR.s, Events.s, CRSRCORE.s
;     drawing                       InitGraf.s and the QuickDraw files that follow it
;     text                          StdText.s, DrText.s, FontManager.s, TEXTEDIT.s
;     windows, menus, controls      WMGR.s, MMGR.s, CMGR.s, DMGR.s
;     resources                     RMGR.s
;     the start of a program        LOADER.s
;     clock, parameter RAM          SYSUTIL.s, CLOCK.s, Date.s
;     errors                        SystemError.s, CritErr.s
;
; HOW TO READ THE SOURCE. The syntax is Motorola and MPW syntax, for the MRI
; mode of the GNU assembler. A label ends with a colon. A trap is _Name, from
; include/traps.inc, and only when that macro is the same 16-bit word as the ROM.
; A low-memory global is the name from include/lowmem.inc. L_00xxxx is a local
; target with no name in the ROM map. DC.W is data, or a rare instruction whose
; bytes GNU as -m68020 would not reproduce. The comment on such a DC.W says why.
;
; The ROM is at $400000 while the Macintosh runs. Offsets below are from the
; start of the ROM. The checksum at $000000 is the sum of the 16-bit words from
; $000004 through $00FFFE.
;
; Build:
;     rom=mac512k base=0x400000
;     m68k-linux-gnu-as -M -m68020 --register-prefix-optional -I src -o $rom.o src/$rom/rom.s
;     m68k-linux-gnu-ld -e 0 -Ttext $base --oformat binary -o $rom.rom $rom.o

        INCLUDE   include/apple.inc
        INCLUDE   include/ours.inc
        INCLUDE   include/lowmem.inc
        INCLUDE   include/traps.inc

        INCLUDE   mac512k/MYROM.s           ; $000000 ROM header, reset entry, and hardware init (VIA, SCC, IWM, screen)
        INCLUDE   mac512k/BootData.s        ; $00059A Tables copied into RAM during start-up
        INCLUDE   mac512k/MEMTEST.s         ; $00067A ROM checksum and the RAM address-line test
        INCLUDE   mac512k/CritErr.s         ; $00078E Sad Mac icon and the boot-time error screen
        INCLUDE   mac512k/SystemError.s     ; $000904 System error handler and exception entry points
        INCLUDE   mac512k/QSTUFF.s          ; $000B20 Enqueue and Dequeue
        INCLUDE   mac512k/IntHnd.s          ; $000B94 VIA and SCC interrupt handlers
        INCLUDE   mac512k/VBLCORE.s         ; $000CEA Vertical retrace tasks, VInstall and VRemove
        INCLUDE   mac512k/CRSRCORE.s        ; $000D38 Cursor state, shield, and the arrow
        INCLUDE   mac512k/DSPATCH.s         ; $001018 A-line trap dispatcher, GetTrapAddress and SetTrapAddress
        INCLUDE   mac512k/IOCORE.s          ; $0010C4 Device Manager
        INCLUDE   mac512k/KBDMNGR.s         ; $001522 Keyboard and mouse
        INCLUDE   mac512k/Sony.s            ; $001690 Sony 400K floppy driver
        INCLUDE   mac512k/Serial.s          ; $002552 SCC serial drivers .AIn, .AOut, .BIn and .BOut
        INCLUDE   mac512k/HEAP.s            ; $002AB0 Memory Manager
        INCLUDE   mac512k/Sound.s           ; $0034AE Sound driver and the square-wave generator
        INCLUDE   mac512k/Events.s          ; $00377C Operating System Event Manager
        INCLUDE   mac512k/MFSQueue.s        ; $0038D4 File system queue
        INCLUDE   mac512k/MFSVol.s          ; $0039B8 MFS volumes: mount, unmount, flush, get/set vol
        INCLUDE   mac512k/MFSDir.s          ; $003F04 MFS catalog: create, delete, rename, file info
        INCLUDE   mac512k/MFSIO.s           ; $00448C MFS file I/O: open, close, read, write, allocate
        INCLUDE   mac512k/LOADER.s          ; $004B44 Segment Loader
        INCLUDE   mac512k/SYSUTIL.s         ; $004DA8 Parameter RAM, dates, and OS utilities
        INCLUDE   mac512k/CLOCK.s           ; $005032 Real-time clock chip
        INCLUDE   mac512k/DSPTABLE.s        ; $00509A Packed trap dispatch table
        INCLUDE   mac512k/InitCursor.s      ; $00533A InitCursor, SetCursor, HideCursor, ShowCursor, ObscureCursor
        INCLUDE   mac512k/QDUtil.s          ; $0053B4 QuickDraw bit ops, shields, and small utilities
        INCLUDE   mac512k/FixMath.s         ; $005776 Fixed-point multiply
        INCLUDE   mac512k/InitGraf.s        ; $005870 InitGraf, ports, points, and rectangles
        INCLUDE   mac512k/StdText.s         ; $005C06 QuickDraw text state: font, face, mode, size
        INCLUDE   mac512k/DrText.s          ; $0060AC QuickDraw text drawing and measuring
        INCLUDE   mac512k/StdLine.s         ; $006710 StdLine
        INCLUDE   mac512k/DrawLine.s        ; $0068FE Line drawing
        INCLUDE   mac512k/PutLine.s         ; $006E1C PutLine
        INCLUDE   mac512k/StdRect.s         ; $006F1C Rectangles, ovals' frames, and round-rect setup
        INCLUDE   mac512k/BitBlt.s          ; $007342 BitBlt
        INCLUDE   mac512k/RgnBlt.s          ; $0076E0 Region bit transfer
        INCLUDE   mac512k/StdRRect.s        ; $007C8A Round rectangles
        INCLUDE   mac512k/StdOval.s         ; $007D76 Ovals
        INCLUDE   mac512k/PutOval.s         ; $007E50 PutOval
        INCLUDE   mac512k/StdArc.s          ; $007F86 Arcs
        INCLUDE   mac512k/DrawArc.s         ; $00805C Arc drawing
        INCLUDE   mac512k/Angles.s          ; $008830 Angles and slopes
        INCLUDE   mac512k/StdPoly.s         ; $008A94 Polygons
        INCLUDE   mac512k/StdRgn.s          ; $008D18 Regions: frame, paint, and geometry
        INCLUDE   mac512k/SeekRgn.s         ; $00944A Region scan
        INCLUDE   mac512k/RgnOp.s           ; $00954E Region union, intersection, difference, and xor
        INCLUDE   mac512k/SortPoints.s      ; $0097EC SortPoints
        INCLUDE   mac512k/PackRgn.s         ; $0098D6 PackRgn
        INCLUDE   mac512k/PutRgn.s          ; $0099A8 PutRgn
        INCLUDE   mac512k/StdBits.s         ; $009A1E CopyBits
        INCLUDE   mac512k/StretchBits.s     ; $009E2C StretchBits
        INCLUDE   mac512k/Pictures.s        ; $00A4DC Pictures
        INCLUDE   mac512k/QuickGlue.s       ; $00B208 QuickDraw glue and small helpers
        INCLUDE   mac512k/FontManager.s     ; $00B280 Font Manager
        INCLUDE   mac512k/TBEvents.s        ; $00B690 Toolbox Event Manager
        INCLUDE   mac512k/WMGR.s            ; $00B868 Window Manager
        INCLUDE   mac512k/MMGR.s            ; $00C764 Menu Manager
        INCLUDE   mac512k/CMGR.s            ; $00D19A Control Manager
        INCLUDE   mac512k/RMGR.s            ; $00D724 Resource Manager
        INCLUDE   mac512k/DMGR.s            ; $00E436 Dialog Manager
        INCLUDE   mac512k/ToolboxUtil.s     ; $00EE32 Munger and Toolbox utilities
        INCLUDE   mac512k/DESKMGR.s         ; $00EF2A Desk Manager
        INCLUDE   mac512k/GetMgr.s          ; $00F20E GetPattern, GetCursor, GetString, GetIcon, GetPicture
        INCLUDE   mac512k/TEXTEDIT.s        ; $00F390 TextEdit
        INCLUDE   mac512k/SCRAPMGR.s        ; $00FCE2 Scrap Manager
        INCLUDE   mac512k/PackageMgr.s      ; $00FE82 Package Manager
        INCLUDE   mac512k/Date.s            ; $00FF1E Seconds to date and date to seconds
