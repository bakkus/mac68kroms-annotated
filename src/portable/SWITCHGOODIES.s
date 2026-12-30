; SWITCHGOODIES.s
; The list for Switcher, and InitSwitcherTable, which copies it to RAM
; $000524-$000574
;
; The start of MYROM.s also tells about this file.

SWITCHGOODIES:
        ; The list for Switcher. Switcher runs more than one application, and it keeps a copy of
        ; these variables for each of them. Each entry has an address and a length.
        ; InitSwitcherTable copies the list to RAM.
        DC.W      $0400,$0400                   ; the table of the OS traps
        DC.W      $0E00,$1000                   ; the table of the Toolbox traps, 1024 entries
        DC.W      $0B80,$26                     ; Toolbox variables
        DC.W      $0BAE,$52                     ; more Toolbox variables. The 8 bytes at $0BA6 are not in the list
        DC.W      $0376,2                       ; HFSFlags
        DC.W      $0384,2                       ; DefVRefNum
        DC.W      $0352,4                       ; DefVCBPtr
        DC.W      $02F8,2                       ; ScrDmpEnb
        DC.W      $0398,4                       ; CurDirStore
        DC.W      $0D54,4                       ; MBProcHndl
        DC.W      0,0,0                         ; the table of working directories. InitFS writes this entry
        DC.W      0,0,4                         ; the search path of the file system (PMSP). InitFS writes this entry
        DC.W      0,0                           ; the end
WDCBSWOS: DC.W   40                             ; the offset of the entry for the working directories
PMSPSWOS: DC.W   46                             ; the offset of the entry for the PMSP

;---------------------------------------------------------------------------------------------------
; InitSwitcherTable                                                                         $000560
;
; Copies the list for Switcher to the system heap. The list must be in RAM, because InitFS adds
; entries to it.
;
; Out:   SwitcherTPtr  the list
; Uses:  D0, A0, A1
; Apple: OS/StartMgr/StartInit.a:3063-3072
;---------------------------------------------------------------------------------------------------
InitSwitcherTable:
        MOVEQ     #$38,D0                       ; the length of the list
        _NewPtrSysClear
        MOVEA.L   A0,A1
        LEA       SWITCHGOODIES(PC),A0
        MOVEQ     #$38,D0
        _BlockMove
        MOVE.L    A1,SwitcherTPtr
        RTS
