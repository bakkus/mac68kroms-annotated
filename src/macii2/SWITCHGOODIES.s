; SWITCHGOODIES.s
; The list for Switcher, and InitSwitcherTable, which copies it to RAM
; $0003F4-$000478
;
; The start of MYROM.s also tells about this file.

SWITCHGOODIES:
        ; The list for Switcher: the low-memory areas that belong to one application. Switcher
        ; exchanges these areas when it goes to a different application. Each entry is an address
        ; and a length in bytes (Apple: StartInit.a:3002-3060).
        DC.W      OSTable,$0400                 ; the table of the OS traps
        DC.W      ToolTable,$1000               ; the table of the Toolbox traps
        DC.W      $0B80,$0026                   ; Toolbox variables
        DC.W      $0BAE,$0052                   ; Toolbox variables. The 8 bytes from $0BA6 to $0BAD stay
        DC.W      HFSFlags,2                    ; flags of the file system
        DC.W      DefVRefNum,2                  ; the default volume or working directory
        DC.W      DefVCBPtr,4                   ; the default volume
        DC.W      ScrDmpEnb,2                   ; the flags for the function keys
        DC.W      CurDirStore,4                 ; the folder of the last Standard File dialog
        DC.W      $0D54,4                       ; MBProcHndl, the menu bar definition procedure
        DC.W      MonkeyLives,2
        DC.W      MemTop,$0014                  ; MemTop, BufPtr, StkLowPt, HeapEnd and TheZone
        DC.W      SEvtEnb,4                     ; SEvtEnb, DSWndUpdate, FontFlag and IntFlag
        DC.W      MinStack,$0022                ; MinStack to IAZNotify
        DC.W      $0800,$02FC                   ; the variables of the Toolbox
        DC.W      ApplLimit,4
        DC.W      ApplZone,4
        DC.W      AuxWinHead,4                  ; the colors of the windows
        DC.W      AuxCtlHead,4                  ; the colors of the controls
        DC.W      $0B50,4                       ; BNMQHd. Apple's equates had $0B50, an error, until 1990: its value is $0B60
        DC.W      MenuCInfo,4                   ; the colors of the menus
        DC.W      MenuDisable,8                 ; MenuDisable and the 4 bytes after it
        DC.W      TheGDevice,4                  ; the current graphics device
        DC.W      0,0,0                         ; the table of working directories. InitFS writes this entry
        DC.W      0,0,4                         ; the search path of the file system (PMSP). InitFS writes this entry
        DC.W      0,0                           ; the end
WDCBSWOS:
        DC.W      92                            ; the offset of the entry for the working directories
PMSPSWOS:
        DC.W      98                            ; the offset of the entry for the PMSP

;---------------------------------------------------------------------------------------------------
; InitSwitcherTable                                                                         $000464
;
; Copies the list for Switcher to the system heap. The list must be in RAM, because InitFS adds
; entries to it.
;
; Out:   SwitcherTPtr  the list
; Uses:  D0, A0, A1
; Apple: OS/StartMgr/StartInit.a:3063-3072
;---------------------------------------------------------------------------------------------------
InitSwitcherTable:
        MOVEQ     #$6C,D0                       ; the length of the list
        _NewPtrSysClear
        MOVEA.L   A0,A1
        LEA       SWITCHGOODIES(PC),A0
        MOVEQ     #$6C,D0
        _BlockMove
        MOVE.L    A1,SwitcherTPtr
        RTS
