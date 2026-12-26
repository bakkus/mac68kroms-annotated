; 000000-Header.s
; ROM header: checksum, reset vectors, the jumps at fixed addresses
; $000000-$000048
;
; This is the start of the ROM, and the first code after a reset. Its data and its jumps have
; constant addresses, for code that is not in this ROM.
;
; RESET. The 68000 reads SP from address 0 and PC from address 4. At a reset, the hardware shows
; the ROM at address 0. Thus the 68000 gets the first 2 longs of this file. The first long is the
; checksum of the ROM, not an address. StartTest1 loads SP again before it uses it. The other long
; is $40002A, the address of ROMResetEntry. The first access to $400000-$5FFFFF puts the RAM at
; address 0 (Guide to the Macintosh Family Hardware, 2nd edition, chapter 3).
;
; JUMPS. ROMResetEntry, StBoot and BadDiskEntry do the same: they go to StartBoot at the end of this
; file, and the Macintosh starts. StartBoot goes to the power-on tests in 001BDE-SelfTest.s.
; EjectEntry and Critical do not start the Macintosh. They are entries to DoEject and CritErr.
;
; THE CLASSIC. This file has the same code as the file of the SE in src/se800k/. The checksum, the 2
; sums in ROMByteSums and the word at $000014 are different. The machine type and the version are
; the same as in the SE, thus these 2 bytes do not show which machine it is. BoxFlag does (SetXOBox
; in 03F65A-XOPatches.s).
;
; The checksum and the 2 sums are only for the first 256 KB. The last 151 blocks of the ROM disk are
; in this part (022924-ROMDisk2.s). The start does not examine the part of the disk from $040000.
;
; DATA. InitDispatcher finds the packed trap table with DISPOFF. The Resource Manager finds the map
; of the ROM resources with the long at $00001A. The AppleTalk drivers examine the version, the byte
; at $000009. StartUpROMTest compares the ROM with the checksum at each start. The 2 sums in
; ROMByteSums are for RomTest, a test of the Test Manager.

BASEOFROM:
MYROM:
MYFIRSTPROC:
        DC.L      $A49F9914                     ; the sum of the 16-bit words from $000004 to $03FFFE. RESET loads it into SP
        DC.L      ROMResetEntry                 ; RESET loads this into PC
        DC.B      2                             ; the number of the machine type
        DC.B      $76                           ; the version of the ROM. AppleTalk examines it to know if TimeDBRA exists (StartInit.a:1167)

;---------------------------------------------------------------------------------------------------
; StBoot                                                                                    $00000A
;
; The entry to boot the machine again, at a constant address in the ROM header. StBoot, BadDiskEntry
; and ROMResetEntry are equal jumps in the ROM header. Each jump starts the full boot.
;
; Out:   does not return
; Uses:  all
; Name:  Apple, StartInit.a:1175
; Apple: OS/StartMgr/StartInit.a:1175
;
;---------------------------------------------------------------------------------------------------
StBoot:
        JMP       StartBoot(PC)

;---------------------------------------------------------------------------------------------------
; BadDiskEntry                                                                              $00000E
;
; The entry to boot again after a bad startup disk. In this ROM it does the same as StBoot. It does
; not eject the disk, although the comment in the 1994 source tells this.
;
; Out:   does not return
; Uses:  all
; Name:  ours (Apple: BadDisk, StartInit.a:1176)
; Apple: OS/StartMgr/StartInit.a:1176
;---------------------------------------------------------------------------------------------------
BadDiskEntry:
        JMP       StartBoot(PC)
        DC.W      0                             ; the release number of the ROM: none
        DC.W      $12F1                         ; probably the release number, 1.2f1. Later ROMs have it at $000012 (HardwarePrivateEqu.a:2860)
        DC.L      0                             ; the table for other operating systems in later ROMs
        DC.L      ROMResourceMap-MYFIRSTPROC    ; the offset of the map of the ROM resources

;---------------------------------------------------------------------------------------------------
; EjectEntry                                                                                $00001E
;
; The header entry to DoEject. With it, code in RAM can eject a disk at an address that is the same
; in each ROM.
;
; In:    D1.W  drive number
;        D2.W  who calls: 1 = the eject key or button, 2 = the Disk Switch hook
; Out:   none
; Uses:  D0, A0, and what the routine in EjectNotify changes
; Name:  ours (Apple: Eject, StartInit.a:1182)
; Apple: OS/StartMgr/StartInit.a:1182
;---------------------------------------------------------------------------------------------------
EjectEntry:
        JMP       DoEject(PC)
DISPOFF:
        DC.L      RESTOP-MYFIRSTPROC            ; the offset of the packed trap table, for InitDispatcher

;---------------------------------------------------------------------------------------------------
; Critical                                                                                  $000026
;
; The header entry to CritErr. CritErr shows the sad Macintosh with its error codes.
;
; In:    D7.L  the first error code, for the group
;        D6.L  the other error code, for the detail
; Out:   does not return
; Uses:  all
; Apple: OS/StartMgr/StartInit.a:1184
;
;---------------------------------------------------------------------------------------------------
Critical:
        JMP       CritErr(PC)

;---------------------------------------------------------------------------------------------------
; ROMResetEntry                                                                             $00002A
;
; The first instruction after a hardware reset. The long at $000004 points to it.
;
; Out:   does not return
; Uses:  all
; Name:  ours (Apple: ResetEntry, StartInit.a:1185)
; Apple: OS/StartMgr/StartInit.a:1185
;---------------------------------------------------------------------------------------------------
ROMResetEntry:
        JMP       StartBoot(PC)
        DC.B      0                             ; the location of this code: 0 = in ROM
        DC.B      0                             ; not used
ROMByteSums:
        ; Two checks of the first 256 KB. The SE has a ROM chip for each sum. The Classic has 1
        ; chip. The sums do not include the long at $000000 or this table.
        DC.L      $00A3E7C4                     ; the sum of all bytes at even addresses
        DC.L      $00B5F5FC                     ; the sum of all bytes at odd addresses
        DC.L      0,0                           ; for a machine with 4 ROM chips

;---------------------------------------------------------------------------------------------------
; StartBoot                                                                                 $000040
;
; The start of all boots. It stops the interrupts and starts the test of the machine, StartTest1.
; StartTest1 continues at StartInit1.
;
; Out:   does not return
; Uses:  all
; Name:  Apple, StartInit.a:1229
; Apple: OS/StartMgr/StartInit.a:1229-1293 (the SE has only the first and the last step)
;---------------------------------------------------------------------------------------------------
StartBoot:
        MOVE.W    #$2700,SR                     ; supervisor state, no interrupts
        JMP       StartTest1(PC)
