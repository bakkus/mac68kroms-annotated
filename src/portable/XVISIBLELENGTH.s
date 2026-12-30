; XVISIBLELENGTH.s
; Script Manager: the trap _ScriptUtil, the state of each writing system, the keyboard, tables
; $01790E-$018260
;
; The start of CODEENTRY.s also tells about this file.
;
; FAULTS. XVISIBLELENGTH, ResetKCHR, KeyScript and GetScript have faults.

;---------------------------------------------------------------------------------------------------
; XVISIBLELENGTH                                                                            $01790E
;
; Gives the length of a text without the white characters at its end (_VisibleLength). These are the
; space, the tab, the return and the character 0. The end of a line has them, but nobody sees them.
;
; There is a fault: the test for the start of the text compares only the low words of the 2
; addresses. A text of more than 65,536 bytes can be white from byte 65,536 (or n * 65,536)
; to its end. The result is then 0, also if there is a visible character before that byte.
;
; In:    8(A6).L    the selector
;        $C(A6).L   length of the text
;        $10(A6).L  address of the text
; Out:   $14(A6).L  the length. 0 if all characters are white or the length is 0 or less
; Uses:  D0-D2, A0
; Apple: Toolbox/ScriptMgr/RomanUtil.a:871-907 (VisibleLength)
;---------------------------------------------------------------------------------------------------
XVISIBLELENGTH:
        LINK.W    A6,#0
        MOVEA.L   $10(A6),A0
        MOVE.L    A0,D2                         ; D2 = the start
        MOVE.L    $C(A6),D0
        BLE.S     XVISIBLELENGTH.StripDone0     ; no text: D2 - A0 is 0
        ADDA.L    D0,A0                         ; A0 = the end
XVISIBLELENGTH.StripLoop:
        MOVE.B    -(A0),D1
        BEQ.S     XVISIBLELENGTH.StripContinue
        CMPI.B    #$20,D1                       ; a space
        BHI.S     XVISIBLELENGTH.StripDone      ; visible
        BEQ.S     XVISIBLELENGTH.StripContinue
        CMPI.B    #$0D,D1                       ; return
        BEQ.S     XVISIBLELENGTH.StripContinue
        CMPI.B    #9,D1                         ; tab
        BNE.S     XVISIBLELENGTH.StripDone      ; other control characters are visible too
XVISIBLELENGTH.StripContinue:
        CMP.W     A0,D2                         ; a word: a fault
        BNE.S     XVISIBLELENGTH.StripLoop
        MOVEQ     #0,D2                         ; all is white
        BRA.S     XVISIBLELENGTH.StripExit
XVISIBLELENGTH.StripDone:
        ADDQ.L    #1,A0                         ; the end of the visible part
XVISIBLELENGTH.StripDone0:
        SUB.L     A0,D2                         ; -(start - end)
        NEG.L     D2
XVISIBLELENGTH.StripExit:
        MOVE.L    D2,$14(A6)
        MOVE.W    #$C,D0                        ; size of the arguments with the selector
        BRA.W     STDUNLINK

;---------------------------------------------------------------------------------------------------
; PRINTACTION                                                                               $017952
;
; Calls the printer action routine of each script that is on. smgrPrint has the address of this
; routine. No code of this module calls it.
;
; Each script routine gets D0 to D2 of the caller. It can change all registers but A7, because the
; code saves them. The next script routine then gets the changed D5 to D7, A0 to A2, A5 and A6.
;
; In:    D0-D2, D5-D7, A0-A2, A5, A6  for the routines of the scripts. In Apple's source, D0.L is
;                                     the port of the printer and D1.W the number of the printer
; Out:   none
; Uses:  none
; Apple: Toolbox/ScriptMgr/ScriptMgrExtensions.a:169-198. There the routine also gets the script
;        record in A0
;---------------------------------------------------------------------------------------------------
PRINTACTION:
        MOVEM.L   D0-A6,-(SP)
        MOVEA.L   IntlSpec,A4
        LEA       smgrEntry(A4),A4              ; the 65 script records
        MOVE.W    #smgrCount,D4
        BRA.S     PRINTACTION.next
PRINTACTION.script:
        MOVE.L    (A4)+,D3
        BEQ.S     PRINTACTION.next              ; no such script
        MOVEA.L   D3,A3
        TST.B     scriptEnabled(A3)
        BEQ.S     PRINTACTION.next              ; it is off
        MOVE.L    scriptPrint(A3),D3
        BEQ.S     PRINTACTION.next              ; it has no routine
        MOVEA.L   D3,A3
        MOVEM.L   D0-D4/A4,-(SP)
        JSR       (A3)
        MOVEM.L   (SP)+,D0-D4/A4
PRINTACTION.next:
        DBF       D4,PRINTACTION.script
        MOVEM.L   (SP)+,D0-A6
        RTS

;---------------------------------------------------------------------------------------------------
; SWAPICON                                                                                  $01798C
;
; Shows the icon of the keyboard script in the menu bar. The routine only jumps to the address in
; the Script Manager globals (sVectSwapIcon), which is XSWAPICON at the start. A System can put a
; different routine there.
;
; In:    none
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrMisc.a:138-143
;---------------------------------------------------------------------------------------------------
SWAPICON:
        MOVEA.L   IntlSpec,A0
        MOVEA.L   sVectSwapIcon(A0),A0
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; XSWAPICON                                                                                 $017996
;
; Shows the icon of the keyboard script in the menu bar. The icon is the resource 'SICN' with the ID
; that the 'itlb' of the script gives. SMGRCALCRECT calculated its position.
;
; The routine shows no icon if there is no menu list or if MBarHeight is 0 or less. It also shows no
; icon if only 1 script is on, but smfShowIcon in smgrGenFlags cancels this rule.
;
; In:    none
; Out:   none
; Uses:  D0-D2, A0, A1
;---------------------------------------------------------------------------------------------------
XSWAPICON:
        LINK.W    A6,#-8
        MOVEM.L   A2-A3,-(SP)
        MOVE.L    MenuList,D0                   ; no menu list
        BEQ.W     XSWAPICON.done
        TST.W     MBarHeight
        BLE.W     XSWAPICON.done                ; no menu bar
        MOVEA.L   IntlSpec,A3
        MOVE.L    smgrGenFlags(A3),D0
        BTST      #smfShowIcon,D0
        BNE.S     XSWAPICON.show                ; always show it
        CMPI.B    #1,smgrEnabled(A3)
        BLE.S     XSWAPICON.done                ; only 1 script
        ; Draw in the Window Manager port, without its clip region.
XSWAPICON.show:
        PEA       siOldPort(A6)
        _GetPort
        MOVEA.L   WMgrPort,A2
        MOVE.L    A2,-(SP)
        _SetPort
        MOVE.L    clipRgn(A2),siOldClip(A6)
        MOVEA.L   (A5),A0
        MOVE.L    wideOpen(A0),clipRgn(A2)      ; the region without a limit
        ; Get the 'SICN' of the keyboard script.
        SUBQ.W    #4,SP
        MOVE.L    #$5349434E,-(SP)
        MOVE.W    smgrKeyScript(A3),D0
        LSL.W     #2,D0
        MOVEA.L   smgrEntry(A3,D0.W),A0         ; its script record
        MOVE.W    scriptBundle+itlbIcon(A0),-(SP)
        _GetResource
        MOVE.L    (SP)+,D0
        BEQ.S     XSWAPICON.noIcon              ; no 'SICN'
        MOVE.L    D0,-(SP)                      ; for the _HUnlock
        MOVEA.L   D0,A0
        _HLock
        ; Make a bit map of 16 by 16 bits from the first icon of the list.
        LEA       IconBitmap,A1
        MOVE.L    (A0),(A1)                     ; baseAddr = the first icon
        MOVE.W    #2,rowBytes(A1)
        CLR.L     bounds(A1)
        MOVE.L    #16<<16+16,bounds+bottom(A1)
        MOVE.L    A1,-(SP)
        PEA       portBits(A2)                  ; to the screen
        PEA       bounds(A1)
        PEA       smgrRect(A3)
        CLR.W     -(SP)                         ; srcCopy
        CLR.L     -(SP)                         ; no mask region
        _CopyBits
        MOVEA.L   (SP)+,A0
        _HUnlock
XSWAPICON.noIcon:
        MOVE.L    siOldClip(A6),clipRgn(A2)
        MOVE.L    siOldPort(A6),-(SP)
        _SetPort
XSWAPICON.done:
        MOVEM.L   (SP)+,A2-A3
        UNLK      A6
        RTS

;---------------------------------------------------------------------------------------------------
; SWAPKYBD                                                                                  $017A46
;
; Loads the key table of the keyboard script. The routine only jumps to the address in the Script
; Manager globals (sVectSwapKybd), which is XSWAPKYBD at the start.
;
; In:    none
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrMisc.a:168-173
;---------------------------------------------------------------------------------------------------
SWAPKYBD:
        MOVEA.L   IntlSpec,A0
        MOVEA.L   sVectSwapKybd(A0),A0
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; XSWAPKYBD                                                                                 $017A50
;
; Makes the 'KCHR' of the keyboard script the key table for the keyboards. The 'itlb' of the script
; gives its ID. The routine also looks for the 'KCHR' in the ROM.
;
; The table for the keyboards is a copy in the system heap (emKeyCache), and the resource can go
; away. If the new table is not smaller than the copy, the routine makes a new block with its size.
; During the copy, the keyboards use the resource itself. The key events that are in the queue go
; away, because they come from the previous table.
;
; If there is no such 'KCHR', there is no change. If the system heap has no space, the previous
; table stays.
;
; In:    none
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrMisc.a:175-297. There the routine also loads the 'itlk'
;---------------------------------------------------------------------------------------------------
XSWAPKYBD:
        LINK.W    A6,#0
        MOVEM.L   D4/A2-A3,-(SP)
        MOVEA.L   ExpandMem,A3
        MOVEA.L   emKeyCache(A3),A3             ; A3 = the copy
        ; Get the 'KCHR' of the keyboard script.
        SUBQ.L    #4,SP
        MOVE.L    #$4B434852,-(SP)
        MOVEA.L   IntlSpec,A0
        MOVE.W    smgrKeyScript(A0),D0
        LSL.W     #2,D0
        MOVEA.L   smgrEntry(A0,D0.W),A0         ; its script record
        MOVE.W    scriptBundle+itlbKeys(A0),-(SP)
        MOVE.W    #-1,RomMapInsert              ; look in the ROM too, and load the data
        _GetResource
        MOVEA.L   (SP)+,A2
        MOVE.L    A2,D0
        BEQ.S     XSWAPKYBD.DoneKybd            ; no such 'KCHR'
        ; During the copy, the keyboards use the resource.
        MOVEA.L   A2,A0
        _HLock                                  ; the keyboard interrupt uses its address
        MOVE.L    (A2),-(SP)
        JSR       ResetKCHR(PC)
        ; Is the new table smaller than the block for the copy?
        MOVEA.L   A2,A0
        _GetHandleSize
        MOVE.L    D0,D4                         ; D4 = the size of the new table
        MOVEA.L   A3,A0
        _GetPtrSize
        CMP.L     D0,D4
        BLT.S     XSWAPKYBD.SkipResize          ; yes
        ; Test the space with a handle first, because the previous block goes away before the new
        ; one comes.
        MOVE.L    D4,D0
        _NewHandle +$400
        BNE.S     XSWAPKYBD.ResetKybd           ; no space: keep the previous table
        _DisposHandle
        MOVEA.L   A3,A0
        _DisposPtr
        MOVE.L    D4,D0
        _NewPtrSysClear                         ; no test of the result
        MOVEA.L   A0,A3
XSWAPKYBD.SkipResize:
        MOVEA.L   (A2),A0
        MOVEA.L   A3,A1
        MOVE.L    D4,D0
        _BlockMove
        ; Give the copy to the keyboards.
XSWAPKYBD.ResetKybd:
        MOVE.L    A3,-(SP)
        JSR       ResetKCHR(PC)
        MOVEA.L   A2,A0
        _HUnlock
        MOVEQ     #$38,D0                       ; the events keyDown, keyUp and autoKey
        _FlushEvents
XSWAPKYBD.DoneKybd:
        MOVEM.L   (SP)+,D4/A2-A3
        UNLK      A6
        RTS

;---------------------------------------------------------------------------------------------------
; ResetKCHR                                                                                 $017AD0
;
; Gives a new key table to emKeyCache in ExpandMem and to the data of each ADB keyboard. A device
; is a keyboard if its original address is 2.
;
; At the first call after the start, the routine also releases the previous table of the keyboard
; with the lowest number, if it is in a handle. KbdInstall gives the keyboards the 'KCHR' 0 of the
; ROM, which is not in a handle.
;
; There are 2 faults. (1) DeadKey is a long, but the routine clears only its high word. For
; _KeyTrans, the value is an offset in the 'KCHR', and it is in the low word. If the last key was a
; dead key, _KeyTrans uses that offset in the new table. (2) If no device has the original address 2
; at the first call, the address for _RecoverHandle has no value.
;
; Name:  Apple, ScriptMgrMisc.a:322
; In:    8(A6).L  address of the new table
; Out:   none. The argument goes away
; Uses:  D0, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrMisc.a:322-385. PatchPortableROM.a:1766-1812 corrects the first
;        fault
;---------------------------------------------------------------------------------------------------
ResetKCHR:
        LINK.W    A6,#-$E
        MOVEM.L   D3,-(SP)
        MOVEA.L   ExpandMem,A0
        CLR.L     emKeyDeadState(A0)
        MOVE.L    8(A6),emKeyCache(A0)
        ; The ADB is there if the ROM version is 256 or more and bit 10 of HWCfgFlags is 1.
        MOVEA.L   ROMBase,A0
        TST.B     8(A0)
        BEQ.S     ResetKCHR.ResetDone
        MOVE.W    HWCfgFlags,D0
        BTST      #hwCbADB,D0
        BEQ.S     ResetKCHR.ResetDone
        ; Go through the ADB devices, from the last one.
        _CountADBs
        MOVE.W    D0,D3
        BRA.S     ResetKCHR.next
ResetKCHR.device:
        MOVE.W    D3,D0
        ADDQ.W    #1,D0                         ; the numbers start at 1
        LEA       rkADB(A6),A0
        _GetIndADB
        CMPI.B    #kybdADBAddr,rkADB+origADBAddr(A6)
        BNE.S     ResetKCHR.next                ; not a keyboard
        MOVEA.L   rkADB+dbDataAreaAddr(A6),A0   ; the data of the keyboard driver
        CLR.W     DeadKey(A0)                   ; only the high word of a long: a fault
        LEA       KCHRPtr(A0),A0
        MOVE.L    (A0),rkOldKCHR(A6)
        MOVE.L    8(A6),(A0)
ResetKCHR.next:
        DBF       D3,ResetKCHR.device
        ; At the first call, release the previous table.
        MOVEA.L   ExpandMem,A1
        LEA       emFirstKeyboard(A1),A1
        TST.B     (A1)
        BNE.S     ResetKCHR.ResetDone           ; not the first call
        ST        (A1)
        MOVEA.L   rkOldKCHR(A6),A0
        _RecoverHandle
        TST.W     MemErr
        BNE.S     ResetKCHR.ResetDone           ; it is not in a handle
        _DisposHandle
ResetKCHR.ResetDone:
        MOVEM.L   (SP)+,D3
        MOVE.W    #4,D0                         ; size of the argument
        BRA.W     STDUNLINK

;---------------------------------------------------------------------------------------------------
; FIXSMGRWORLD                                                                              $017B52
;
; Sets the scripts to on or off from the resources. _InitWindows calls it if no script is on, and
; InitResources calls it if the SMgrRecord is there before. The routine only jumps to the address in
; the Script Manager globals (sVectFixSMgrWorld), which is XFIXSMGRWORLD at the start.
;
; In:    none
; Out:   none
; Uses:  D0-D2, A0, A1
;---------------------------------------------------------------------------------------------------
FIXSMGRWORLD:
        MOVEA.L   IntlSpec,A0
        MOVEA.L   sVectFixSMgrWorld(A0),A0
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; XFIXSMGRWORLD                                                                             $017B5C
;
; Sets the scripts from the resources of the System file. A script is on if it has a script record
; and an 'itlb' resource. The 'itlc' gives the number of the system script. If this script is not
; on, Roman becomes the system script.
;
; Then the routine makes sure that SysFontFam and ApFontID are fonts of the system script, and
; changes the keyboard to it.
;
; In:    none
; Out:   smgrKeySwap    the handle of 'KSWP' 0, or 0
;        smgrSysScript, smgrKeyScript  the system script
;        smgrEnabled    the number of scripts that are on
;        scriptEnabled, scriptBundle   of each script record
;        scriptSysFond  of the Roman script record: $3FFF or 0
;        smgrSysRef     the startup volume
;        SysFontFam, ApFontID          fonts of the system script
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrExtensions.a:419-715 (a later form, in InitScripts)
;---------------------------------------------------------------------------------------------------
XFIXSMGRWORLD:
        MOVEM.L   D3/A2-A4,-(SP)
        MOVEA.L   IntlSpec,A4
        ; Get the table of the keys that change the script. If it is not there, no key changes the
        ; script.
        SUBQ.L    #4,SP
        MOVE.L    #$4B535750,-(SP)
        CLR.W     -(SP)
        _GetResource
        MOVE.L    (SP)+,smgrKeySwap(A4)
        ; The system font of the Roman script is font $3FFF (Chicago) if it is there, or else font
        ; 0.
        MOVE.W    #$3FFF,D3
        SUBQ.W    #4,SP
        MOVE.L    #$464F4E44,-(SP)
        MOVE.W    D3,-(SP)
        _GetResource
        TST.L     (SP)+
        BNE.S     XFIXSMGRWORLD.roman
        CLR.W     D3
XFIXSMGRWORLD.roman:
        MOVEA.L   smgrEntry(A4),A0              ; the Roman script record
        MOVE.W    D3,scriptSysFond(A0)
SMgrGetConfig:
        ; Get the number of the system script.
        SUBQ.W    #4,SP
        MOVE.L    #$69746C63,-(SP)
        CLR.W     -(SP)
        _GetResource
        MOVE.L    (SP)+,D0
        BEQ.S     XFIXSMGRWORLD.doneItlc        ; no 'itlc': no change
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0
        MOVE.W    (A0),D1                       ; itlcSystem
        MOVE.W    D1,smgrSysScript(A4)
        MOVE.W    D1,smgrKeyScript(A4)
        MOVE.L    D0,-(SP)
        _ReleaseResource
        ; Go through the 65 script records from the last one. Set each script to on or off.
XFIXSMGRWORLD.doneItlc:
        SF        smgrEnabled(A4)
        MOVE.W    #smgrCount-1,D3
XFIXSMGRWORLD.scriptLoop:
        MOVE.W    D3,D0
        LSL.W     #2,D0
        MOVE.L    smgrEntry(A4,D0.W),D0
        BEQ.S     XFIXSMGRWORLD.nextScript      ; no such script
        MOVEA.L   D0,A3
        SF        scriptEnabled(A3)             ; off
        SUBQ.L    #4,SP
        MOVE.L    #$69746C62,-(SP)
        MOVE.W    D3,-(SP)
        _GetResource
        MOVE.L    (SP)+,D0
        BEQ.S     XFIXSMGRWORLD.nextScript      ; no 'itlb': it stays off
        MOVEA.L   D0,A2
        MOVEA.L   (A2),A0
        LEA       scriptBundle(A3),A1
        MOVEQ     #$14,D0                       ; the size of an itlb record
        _BlockMove
        MOVE.L    A2,-(SP)
        _ReleaseResource
        ST        scriptEnabled(A3)             ; on
        ADDQ.B    #1,smgrEnabled(A4)
XFIXSMGRWORLD.nextScript:
        DBF       D3,XFIXSMGRWORLD.scriptLoop
        ; Is the system script on?
        MOVE.W    smgrSysScript(A4),D3
        MOVE.W    D3,D0
        LSL.W     #2,D0
        MOVE.L    smgrEntry(A4,D0.W),D0
        BEQ.S     XFIXSMGRWORLD.useRoman        ; no such script
        MOVEA.L   D0,A3
        TST.B     scriptEnabled(A3)
        BNE.S     XFIXSMGRWORLD.doneCheckSysScript
XFIXSMGRWORLD.useRoman:
        MOVEQ     #smRoman,D3
        MOVEA.L   smgrEntry(A4),A3
        MOVE.W    D3,smgrSysScript(A4)
        MOVE.W    D3,smgrKeyScript(A4)
        ; D3 = the system script, A3 = its record. Test the 2 fonts. smgrFontForce must be off,
        ; because it can change the result of _Font2Script.
XFIXSMGRWORLD.doneCheckSysScript:
        MOVEA.L   IntlSpec,A0
        MOVE.B    smgrFontForce(A0),-(SP)       ; keep it on the stack
        SF        smgrFontForce(A0)
        CLR.W     -(SP)
        MOVE.W    SysFontFam,-(SP)
        MOVE.L    #smSelFont2Script,-(SP)
        _ScriptUtil
        CMP.W     (SP)+,D3
        BEQ.S     XFIXSMGRWORLD.SkipSFontSet    ; the system font is of this script
        MOVE.W    scriptSysFond(A3),SysFontFam
        MOVE.W    #-2,CurFMInput                ; the Font Manager must not use its last answer
XFIXSMGRWORLD.SkipSFontSet:
        CLR.W     -(SP)
        MOVE.W    ApFontID,-(SP)
        MOVE.L    #smSelFont2Script,-(SP)
        _ScriptUtil
        CMP.W     (SP)+,D3
        BEQ.S     XFIXSMGRWORLD.SkipAFontSet    ; the application font is of this script
        MOVE.W    scriptAppFond(A3),ApFontID
        MOVE.W    #-2,CurFMInput                ; the Font Manager must not use its last answer
XFIXSMGRWORLD.SkipAFontSet:
        MOVEA.L   IntlSpec,A0
        MOVE.B    (SP)+,smgrFontForce(A0)
        ; Load the key table of the script, and show its icon.
        MOVE.W    smgrKeyScript(A4),-(SP)
        MOVE.L    #smSelKybdScript,-(SP)
        _ScriptUtil
        MOVE.W    BootDrive,smgrSysRef(A4)
        MOVEM.L   (SP)+,D3/A2-A4
        RTS

;---------------------------------------------------------------------------------------------------
; SMGRCALCRECT                                                                              $017C84
;
; Calculates the position in the menu bar for the icon of the keyboard script. It is 16 by 16
; pixels, and its center is at half of the height of the menu bar. _InitMenus calls the routine.
;
; In:    smgrIconSideFlag  0 = at the right side of the screen, other = at the left side
;        smgrIconOffset    the distance to that side
; Out:   smgrRect          the rectangle, also for a click with the mouse
; Uses:  D0, A0, A1
;---------------------------------------------------------------------------------------------------
SMGRCALCRECT:
        MOVEM.L   A2,-(SP)
        MOVEA.L   IntlSpec,A2
        ; Top and bottom.
        MOVE.W    MBarHeight,D0
        LSR.W     #1,D0
        SUBQ.W    #8,D0                         ; half of the height - 8
        MOVE.W    D0,smgrRect+top(A2)
        ADDI.W    #16,D0
        MOVE.W    D0,smgrRect+bottom(A2)
        SUBQ.W    #4,SP                         ; space for the port
        MOVE.L    SP,-(SP)                      ; and its address, as the argument
        _GetWMgrPort
        MOVEA.L   (SP)+,A0
        TST.B     smgrIconSideFlag(A2)
        BNE.S     SMGRCALCRECT.left             ; left side
        ; The right side of the screen.
        MOVE.W    portRect+right(A0),D0
        SUB.W     smgrIconOffset(A2),D0
        MOVE.W    D0,smgrRect+right(A2)
        SUBI.W    #16,D0
        MOVE.W    D0,smgrRect+left(A2)
        BRA.S     SMGRCALCRECT.done
        ; The left side of the screen.
SMGRCALCRECT.left:
        MOVE.W    portRect+left(A0),D0
        ADD.W     smgrIconOffset(A2),D0
        MOVE.W    D0,smgrRect+left(A2)
        ADDI.W    #16,D0
        MOVE.W    D0,smgrRect+right(A2)
SMGRCALCRECT.done:
        MOVEM.L   (SP)+,A2
        RTS

;---------------------------------------------------------------------------------------------------
; SMGRINITFONTS                                                                             $017CDE
;
; Makes sure that SysFontFam and ApFontID are fonts of the system script. _InitFonts calls it. If a
; font is of a different script, the routine uses the font of the system script. It does the same if
; _Font2Script used Roman because the script of the font is not on (smgrDefault).
;
; If the Script Manager is not there, or no script is on, there is no change.
;
; In:    none
; Out:   SysFontFam, ApFontID
; Uses:  D1, D2, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrMisc.a:489-546
;---------------------------------------------------------------------------------------------------
SMGRINITFONTS:
        MOVEM.L   D0/D3/A0/A2-A3,-(SP)
        MOVEA.L   IntlSpec,A2
        CMPA.W    #-1,A2                        ; no Script Manager
        BEQ.W     SMGRINITFONTS.skipInitFonts
        MOVE.B    smgrFontForce(A2),-(SP)       ; keep it on the stack
        SF        smgrFontForce(A2)             ; off, because it can change the result of _Font2Script
        TST.B     smgrEnabled(A2)
        BEQ.S     SMGRINITFONTS.noFonts         ; no script is on
        MOVE.W    smgrSysScript(A2),D3          ; D3 = the system script
        MOVE.W    D3,D0
        LSL.W     #2,D0
        MOVEA.L   smgrEntry(A2,D0.W),A3         ; A3 = its record
        CLR.W     -(SP)
        MOVE.W    SysFontFam,-(SP)
        MOVE.L    #smSelFont2Script,-(SP)
        _ScriptUtil
        CMP.W     (SP)+,D3
        BNE.S     SMGRINITFONTS.remapSysFont    ; the system font is of a different script
        TST.B     smgrDefault(A2)
        BEQ.S     SMGRINITFONTS.noSysFont       ; the font is good
SMGRINITFONTS.remapSysFont:
        MOVE.W    scriptSysFond(A3),SysFontFam
        MOVE.W    #-2,CurFMInput                ; the Font Manager must not use its last answer
SMGRINITFONTS.noSysFont:
        CLR.W     -(SP)
        MOVE.W    ApFontID,-(SP)
        MOVE.L    #smSelFont2Script,-(SP)
        _ScriptUtil
        CMP.W     (SP)+,D3
        BNE.S     SMGRINITFONTS.remapAppFont    ; the application font is of a different script
        TST.B     smgrDefault(A2)
        BEQ.S     SMGRINITFONTS.noFonts         ; the font is good
SMGRINITFONTS.remapAppFont:
        MOVE.W    scriptAppFond(A3),ApFontID
        MOVE.W    #-2,CurFMInput                ; the Font Manager must not use its last answer
SMGRINITFONTS.noFonts:
        MOVE.B    (SP)+,smgrFontForce(A2)       ; the value from before
SMGRINITFONTS.skipInitFonts:
        MOVEM.L   (SP)+,D0/D3/A0/A2-A3
        RTS

;---------------------------------------------------------------------------------------------------
; SMGRPOSTMUNGING                                                                           $017D5A
;
; Looks at each event that _GetOSEvent gives. It changes the keyboard script for a click on the icon
; of the script, and for a key of the 'KSWP' table. The program does not get such an event: for the
; caller, there is no event. _OSEventAvail does not come here, thus it can show these events to a
; program.
;
; The table has a long for each key: the high word is the argument for _KeyScript, for example
; smKeyNextScript. The low word is the key code and the modifier keys. A long of 0 is the end. The
; Caps Lock key has no effect on the comparison.
;
; If only 1 script is on, the routine does nothing.
;
; In:    A0  the event record
;        D0  the result of _GetOSEvent
; Out:   D0  -1 = no event, if the event was for the script. Then evtNum of the record is nullEvt
; Uses:  D0
; Apple: Toolbox/ScriptMgr/ScriptMgrMisc.a:404-456. There the click on the icon has no effect
;---------------------------------------------------------------------------------------------------
SMGRPOSTMUNGING:
        MOVEM.L   D0-D2/A0-A4,-(SP)
        MOVEA.L   IntlSpec,A4                   ; A4 = the globals
        MOVEA.L   A0,A2
        MOVE.B    smgrEnabled(A4),D0
        CMPI.B    #1,D0
        BLE.S     SMGRPOSTMUNGING.DoneEvent     ; only 1 script: nothing to do
        ; Is it a click on the icon?
        CMPI.W    #mButDwnEvt,evtNum(A2)
        BNE.S     SMGRPOSTMUNGING.FilterKey
        SUBQ.W    #2,SP
        MOVE.L    evtMouse(A2),-(SP)
        PEA       smgrRect(A4)
        _PtInRect
        TST.B     (SP)+
        BEQ.S     SMGRPOSTMUNGING.DoneEvent     ; no
        MOVEQ     #smKeyNextScript,D0
        BRA.S     SMGRPOSTMUNGING.ScriptEvent
        ; Is it a key of the table?
SMGRPOSTMUNGING.FilterKey:
        CMPI.W    #keyDwnEvt,evtNum(A2)         ; not a click: a key
        BEQ.S     SMGRPOSTMUNGING.key
        CMPI.W    #autoKeyEvt,evtNum(A2)
        BNE.S     SMGRPOSTMUNGING.DoneEvent
SMGRPOSTMUNGING.key:
        MOVE.L    evtMessage(A2),D1             ; the high byte of the low word is the key code
        MOVE.B    evtMeta(A2),D1                ; its low byte becomes the modifier keys
        ANDI.W    #$FFFB,D1                     ; without Caps Lock
        MOVE.L    smgrKeySwap(A4),D0
        BEQ.S     SMGRPOSTMUNGING.DoneEvent     ; no table
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0
SMGRPOSTMUNGING.entry:
        MOVE.L    (A0)+,D0
        BEQ.S     SMGRPOSTMUNGING.DoneEvent     ; the end of the table
        CMP.W     D0,D1
        BNE.S     SMGRPOSTMUNGING.entry
        SWAP      D0                            ; the argument for _KeyScript
        ; Change the script, and take the event away.
SMGRPOSTMUNGING.ScriptEvent:
        MOVE.W    D0,-(SP)                      ; D0 = the new script
        MOVE.L    #smSelKybdScript,-(SP)
        _ScriptUtil
        CLR.W     evtNum(A2)                    ; nullEvt
        MOVE.L    MinusOne,(SP)                 ; the D0 of the caller on the stack = -1: no event
SMGRPOSTMUNGING.DoneEvent:
        MOVEM.L   (SP)+,D0-D2/A0-A4
        RTS

;---------------------------------------------------------------------------------------------------
; STDUNLINK                                                                                 $017DCA
;
; The end of the routines of the Script Manager: it removes the stack frame and the arguments, and
; returns. STDEXIT is the entry for a routine without a frame.
;
; In:    D0.W  the number of bytes to remove. For a _ScriptUtil routine, the 4 bytes of the selector
;              are a part of it
;        A6    the frame
; Out:   (SP)  the function result, if there is one
; Uses:  A0, A6
; Apple: Toolbox/ScriptMgr/ScriptMgrUtil.a:168-173
;---------------------------------------------------------------------------------------------------
STDUNLINK:
        UNLK      A6
STDEXIT:
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDA.W    D0,SP
        JMP       (A0)                          ; D0 still has the number of bytes

;---------------------------------------------------------------------------------------------------
; XSCRIPTUTIL                                                                               $017DD2
;
; The trap _ScriptUtil: the dispatcher of the Script Manager. The low word of the selector is the
; number of the routine, always even. The high word has the size of the result (bits 24 to 30) and
; of the arguments (bits 16 to 23). Bit 31 is 1.
;
; The numbers -$1C to $0E are routines of the Script Manager. SMGRINITIALIZE makes their table in
; RAM (smgrDispTable) from UTILTABLEBASE. A lower number gives the result 0. A number above $0E goes
; to the dispatcher of a script: the script of the font in the current port.
;
; If bit 31 is 0, the selector is only a word, with a different number: a previous format. The
; routine changes it into a new selector.
;
; In:    4(SP).L  the selector, and above it the arguments
; Out:   none: the routine of the selector returns to the caller
; Uses:  D0-D2, A0, A1, and what the routine of the selector changes
; Apple: Toolbox/ScriptMgr/ScriptMgrDispatch.a:161-213 and 384-419
;---------------------------------------------------------------------------------------------------
XSCRIPTUTIL:
        MOVE.L    4(SP),D0
        BCLR      #31,D0
        BNE.S     XSCRIPTUTIL.newForm
        ; A word as the selector: put the new number and the sizes on the stack.
        MOVEA.L   (SP)+,A0                      ; the return address
        SWAP      D0                            ; the previous number: 0, 2, 4 ...
        LSR.W     #1,D0
        MOVE.B    XSCRIPTUTIL.NewSelectTable(PC,D0.W),D0
        MOVE.W    D0,(SP)                       ; the new number replaces the previous one
        MOVE.W    XSCRIPTUTIL.OldParamTable(PC,D0.W),-(SP) ; and the sizes below it
        MOVE.L    A0,-(SP)
XSCRIPTUTIL.newForm:
        MOVEA.L   IntlSpec,A0                   ; D0.W = the number
        CMP.W     smgrDispHigh(A0),D0
        BGT.S     XSCRIPTUTIL.CallInterface     ; a routine of a script
        CMP.W     smgrDispLow(A0),D0
        BLT.S     BITBUCKET                     ; no such routine: result 0
        ADD.W     D0,D0                         ; 2 * the number is the offset of a long
        MOVEA.L   smgrDispTable(A0),A0          ; the entry of number 0
        MOVEA.L   0(A0,D0.W),A0
        JMP       (A0)
UTILTABLEBASE:
        ; The table of offsets, from which SMGRINITIALIZE makes the table in RAM. The numbers -$1C
        ; to -2 come first.
        DC.W      VALIDDATE-UTILTABLE           ; -$1C _ValidDate
        DC.W      XFORMSTR2X-UTILTABLE          ; -$1A _FormatStr2X
        DC.W      XFORMX2STR-UTILTABLE          ; -$18 _FormatX2Str
        DC.W      XFORM2STR-UTILTABLE           ; -$16 _Format2Str
        DC.W      XSTR2FORM-UTILTABLE           ; -$14 _Str2Format
        DC.W      TOGGLEDATE-UTILTABLE          ; -$12 _ToggleDate
        DC.W      LONGSECS2DATE-UTILTABLE       ; -$10 _LongSecs2Date
        DC.W      LONGDATE2SECS-UTILTABLE       ; -$0E _LongDate2Secs
        DC.W      STRING2TIME-UTILTABLE         ; -$0C _String2Time
        DC.W      STRING2DATE-UTILTABLE         ; -$0A _String2Date
        DC.W      INITDATECACHE-UTILTABLE       ; -8 _InitDateCache
        DC.W      INTLTOKENIZE-UTILTABLE        ; -6 _IntlTokenize
        DC.W      FORMATORDER-UTILTABLE         ; -4 _GetFormatOrder
        DC.W      STYLEDLINEBREAK-UTILTABLE     ; -2 _StyledLineBreak
UTILTABLE:
        ; All offsets are from here. The entries from here are the numbers 0 to $0E.
        DC.W      FontScript-UTILTABLE          ; 0 _FontScript
        DC.W      IntlScript-UTILTABLE          ; 2 _IntlScript
        DC.W      KeyScript-UTILTABLE           ; 4 _KeyScript
        DC.W      Font2Script-UTILTABLE         ; 6 _Font2Script
        DC.W      GetEnvirons-UTILTABLE         ; 8 _GetEnvirons
        DC.W      SetEnvirons-UTILTABLE         ; $0A _SetEnvirons
        DC.W      GetScript-UTILTABLE           ; $0C _GetScript
        DC.W      SetScript-UTILTABLE           ; $0E _SetScript
XSCRIPTUTIL.NewSelectTable:
        DC.B    smCharByte,smCharType           ; the new number for the previous numbers 0, 2
        DC.B      smPixel2Char,smChar2Pixel     ; 4, 6
        DC.B      smTranslit,smFindWord         ; 8, $0A
        DC.B      smHiliteText,smDrawJust       ; $0C, $0E
        DC.B      smMeasureJust,smGetScript     ; $10, $12
        DC.B      smSetScript,smGetEnvirons     ; $14, $16
        DC.B      smSetEnvirons,smFontScript    ; $18, $1A
        DC.B      smIntlScript,smKybdScript     ; $1C, $1E
        DC.B      smFont2Script,0               ; $20, and a byte that is not in use
XSCRIPTUTIL.OldParamTable:
        DC.B      2,0                           ; bytes of the result and of the arguments: 0 FontScript
        DC.B      2,0                           ; 2 IntlScript
        DC.B      0,2                           ; 4 KeyScript
        DC.B      2,2                           ; 6 Font2Script
        DC.B      4,2                           ; 8 GetEnvirons
        DC.B      2,6                           ; $0A SetEnvirons
        DC.B      4,4                           ; $0C GetScript
        DC.B      2,8                           ; $0E SetScript
        DC.B      2,6                           ; $10 CharByte
        DC.B      2,6                           ; $12 CharType
        DC.B      2,14                          ; $14 Pixel2Char
        DC.B      2,12                          ; $16 Char2Pixel
        DC.B      2,14                          ; $18 Transliterate
        DC.B      0,18                          ; $1A FindWord
        DC.B      0,14                          ; $1C HiliteText
        DC.B      0,8                           ; $1E DrawJust
        DC.B      0,12                          ; $20 MeasureJust
        ; A routine of a script. FontScript also gives the script record in A0.
XSCRIPTUTIL.CallInterface:
        SUBQ.W    #6,SP                         ; a selector and a result for FontScript
        BSR.S     FontScript                    ; it removes the selector
        ADDQ.W    #2,SP                         ; the number of the script is not necessary
        MOVEA.L   scriptTrap(A0),A0
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; BITBUCKET                                                                                 $017E76
;
; The end of a call of _ScriptUtil for a routine that is not there. It removes the arguments and
; clears the result. The selector gives their sizes. BITBUCKETREG is the entry with the arguments in
; registers. No code of the ROM uses that entry.
;
; In:    (SP).L   the return address
;        4(SP).L  the selector, and above it the arguments
; Out:   (SP)     the result: 0
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrUtil.a:188-211
;---------------------------------------------------------------------------------------------------
BITBUCKET:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D0                      ; A0 = the return address, D0 = the selector
BITBUCKETREG:
        SWAP      D0
        MOVEQ     #0,D1
        MOVE.B    D0,D1                         ; the bytes of the arguments
        LSR.W     #8,D0                         ; the bytes of the result
        ANDI.W    #$7F,D0                       ; without bit 31 of the selector
        ADDA.W    D1,SP
        MOVEA.L   SP,A1
        BRA.S     BITBUCKET.next
BITBUCKET.clear:
        CLR.B     (A1)+
BITBUCKET.next:
        DBF       D0,BITBUCKET.clear
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; FontScript                                                                                $017E94
;
; Gives the script of the font in the current port (_FontScript). If smgrFontForce is not 0, the
; system script replaces Roman. If QuickDraw is not there, the font is the system font.
;
; For the dispatcher, the routine also gives the script record in A0.
;
; Name:  Apple, ScriptMgrDispatch.a:464
; In:    4(SP).L  the selector
;        (A5).L  address of the QuickDraw globals, if QDExist is 0
; Out:   8(SP).W  the script
;        A0       its script record
;        smgrForced, smgrDefault  see CommonMapping
; Uses:  D0-D2, A0, A1
; Doc:   Script Manager, FontScript (SpInside Macintosh, The Script Manager)
;---------------------------------------------------------------------------------------------------
FontScript:
        TST.B     QDExist
        BEQ.S     FontScript.haveQD             ; 0: QuickDraw is there
FontScript.systemFont:
        MOVEQ     #0,D0                         ; font 0
        BRA.S     FontScript.mapFont
FontScript.haveQD:
        MOVE.L    (A5),D0                       ; the QuickDraw globals of the program
        BLE.S     FontScript.systemFont         ; A5 is not good: the system font
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0                       ; the port
        MOVE.W    txFont(A0),D0
        ; D1.B = smgrFontForce, and bit 31 = 0: not a call of _IntlScript.
FontScript.mapFont:
        MOVEA.L   IntlSpec,A1
        MOVEQ     #0,D1
        MOVE.B    smgrFontForce(A1),D1
        MOVE.L    (SP)+,D2                      ; the return address
        ADDQ.L    #4,SP
        BRA.S     CommonMapping

;---------------------------------------------------------------------------------------------------
; IntlScript                                                                                $017EBA
;
; Gives the script for the formats of dates, numbers and sorts (_IntlScript). It is the script of
; the font in the current port. If smgrFontForce or smgrIntlForce is not 0, the system script
; replaces Roman. If bit 7 of smgrIntlForce is 1, the result is always smgrSysScript.
;
; Name:  Apple, ScriptMgrDispatch.a:485
; In:    4(SP).L  the selector
;        (A5).L  address of the QuickDraw globals, if QDExist is 0
; Out:   8(SP).W  the script
;        A0       its script record
;        smgrForced, smgrDefault  see CommonMapping
; Uses:  D0-D2, A0, A1
; Doc:   Script Manager, IntlScript (SpInside Macintosh, The Script Manager)
;---------------------------------------------------------------------------------------------------
IntlScript:
        TST.B     QDExist
        BEQ.S     IntlScript.haveQD             ; 0: QuickDraw is there
IntlScript.systemFont:
        MOVEQ     #0,D0                         ; font 0
        BRA.S     IntlScript.mapFont
IntlScript.haveQD:
        MOVE.L    (A5),D0                       ; the QuickDraw globals of the program
        BLE.S     IntlScript.systemFont         ; A5 is not good: the system font
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0                       ; the port
        MOVE.W    txFont(A0),D0
        ; Bit 31 of D1 = smgrIntlForce, and D1.B = smgrIntlForce or smgrFontForce.
IntlScript.mapFont:
        MOVEA.L   IntlSpec,A1
        MOVE.B    smgrIntlForce(A1),D1
        EXT.W     D1
        EXT.L     D1
        OR.B      smgrFontForce(A1),D1
        MOVE.L    (SP)+,D2                      ; the return address
        ADDQ.L    #4,SP
        BRA.S     CommonMapping

;---------------------------------------------------------------------------------------------------
; Font2Script                                                                               $017EE6
;
; Gives the script of a font number (_Font2Script). If smgrFontForce is not 0, the system script
; replaces Roman.
;
; The fonts from $4000 to $BFFF are for the scripts 1 to 64, with 512 numbers for each. All other
; fonts are Roman. Font 0 is SysFontFam, and font 1 is ApFontID. FontScript and IntlScript use the
; part from CommonMapping too. If the script that it finds is not on, the result is Roman.
;
; Name:  Apple, ScriptMgrDispatch.a:508
; In:    4(SP).L  the selector
;        8(SP).W  the font number
; Out:   $A(SP).W the script
;        A0       its script record
;        smgrForced   not 0 if the system script replaced the script of the font
;        smgrDefault  not 0 if Roman replaced a script that is not on
; Uses:  D0-D2, A0, A1
; Doc:   Script Manager, Font2Script (SpInside Macintosh, The Script Manager)
;---------------------------------------------------------------------------------------------------
Font2Script:
        MOVE.L    (SP)+,D2                      ; the return address
        ADDQ.L    #4,SP
        MOVEA.L   IntlSpec,A1
        MOVEQ     #0,D1
        MOVE.B    smgrFontForce(A1),D1
        MOVE.W    (SP)+,D0                      ; the font
CommonMapping:
        ; FontScript and IntlScript come here too. D0.W = the font, D2 = the return address, A1 =
        ; the globals. If D1.B is not 0, the system script replaces Roman. If bit 31 of D1 is 1, the
        ; result is always the system script.
        CLR.W     smgrForced(A1)                ; and smgrDefault
        CMPI.W    #1,D0
        BHI.S     Font2Script.realFont          ; not font 0 or 1
        BCS.S     Font2Script.fontZero
        MOVE.W    ApFontID,D0                   ; font 1: the application font
        BRA.S     Font2Script.realFont
Font2Script.fontZero:
        MOVE.W    SysFontFam,D0                 ; font 0: the system font
Font2Script.realFont:
        SUBI.W    #smFondStart,D0
        BMI.S     Font2Script.CheckForce        ; not from $4000 to $BFFF: Roman
        MOVE.W    #9,D1                         ; bit 31 of D1 does not change
        LSR.W     D1,D0                         ; 512 fonts for each script
        ADDQ.W    #1,D0
        TST.L     D1                            ; bit 31: always the system script?
        BPL.S     Font2Script.CheckSys
        CMP.W     smgrSysScript(A1),D0
        BNE.S     Font2Script.SetForced
        BRA.S     Font2Script.CheckSys
Font2Script.CheckForce:
        MOVEQ     #smRoman,D0
        TST.B     D1
        BEQ.S     Font2Script.CheckSys          ; Roman is good
Font2Script.SetForced:
        ST        smgrForced(A1)
        MOVE.W    smgrSysScript(A1),D0
        ; Is the script on?
Font2Script.CheckSys:
        MOVE.W    D0,D1
        LSL.W     #2,D1
        MOVE.L    smgrEntry(A1,D1.W),D1
        BEQ.S     Font2Script.RomanScript       ; no such script
        MOVEA.L   D1,A0
        TST.B     scriptEnabled(A0)
        BNE.S     Font2Script.DoneScript
Font2Script.RomanScript:
        MOVE.W    #$FF,smgrForced(A1)           ; smgrForced = 0, smgrDefault = $FF
        CLR.W     D0                            ; smRoman
        MOVEA.L   smgrEntry(A1),A0
Font2Script.DoneScript:
        MOVE.W    D0,(SP)                       ; result
        MOVEA.L   D2,A1                         ; the return address
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; KeyScript                                                                                 $017F58
;
; Changes the keyboard to a different script (_KeyScript). The argument is the number of a script or
; a command. smKeyNextScript goes to the next script, and smKeySysScript to the system script.
; smKeySwapScript goes to the previous keyboard script. The key table and the icon in the menu bar
; change too.
;
; If the script is not on, the keyboard script does not change. There is also no change for an
; argument below -3 or above 64.
;
; There is a fault. Before it looks at the argument, the routine gets the 'itlk' resource, which
; corrects some keys for _KeyTrans. It uses the argument as the number of a script. For a command,
; and for a script that is not on, _GetScript gives 0. The routine then loads the 'itlk' 0 (Roman),
; also if the new keyboard script is a different one.
;
; Name:  Apple, ScriptMgrKeyGetSet.a:354
; In:    8(A6).L   the selector
;        $C(A6).W  the script or the command
; Out:   none
; Uses:  D0-D2, A0, A1
; Doc:   Script Manager, KeyScript (SpInside Macintosh, The Script Manager)
;---------------------------------------------------------------------------------------------------
KeyScript:
        LINK.W    A6,#0
        MOVE.L    A2,-(SP)
        MOVEA.L   IntlSpec,A2
        TST.B     smgrEnabled(A2)
        BEQ.W     KeyScript.done                ; no script is on
        ; Release the 'itlk' in use, and get the one with the ID of the 'KCHR'.
        MOVE.L    smgrCurITLK(A2),D0
        BEQ.S     KeyScript.getItlk             ; there is none
        MOVEA.L   D0,A0
        _DisposHandle
        LEA       smgrCurITLK(A2),A0
        CLR.L     (A0)
KeyScript.getItlk:
        CLR.L     -(SP)
        MOVE.W    ksCode(A6),-(SP)              ; also for a command: a fault
        MOVE.W    #smScriptKeys,-(SP)
        MOVE.L    #smSelGetScript,-(SP)
        _ScriptUtil
        MOVE.L    (SP)+,D0
        BLT.S     KeyScript.whichScript
        CLR.L     -(SP)
        MOVE.L    #$69746C6B,-(SP)
        MOVE.W    D0,-(SP)
        _GetResource
        MOVE.L    (SP)+,D0
        BEQ.S     KeyScript.whichScript         ; there is no 'itlk'
        LEA       smgrCurITLK(A2),A0
        MOVE.L    D0,(A0)
        MOVE.L    D0,-(SP)
        _DetachResource                         ; it must stay when the System file closes
        ; D0 = the new script.
KeyScript.whichScript:
        MOVE.W    ksCode(A6),D1
        CMPI.W    #smgrCount,D1
        BGE.S     KeyScript.done                ; no such script
        ADDQ.W    #1,D1
        BEQ.S     KeyScript.nextScript          ; -1 = smKeyNextScript
        MOVE.W    smgrSysScript(A2),D0
        ADDQ.W    #1,D1
        BEQ.S     KeyScript.test                ; -2 = smKeySysScript
        MOVE.W    smgrLastScript(A2),D0
        ADDQ.W    #1,D1
        BLT.S     KeyScript.done                ; below -3: no such command
        BNE.S     KeyScript.direct              ; a script
        CMP.W     smgrKeyScript(A2),D0          ; -3 = smKeySwapScript
        BEQ.S     KeyScript.nextScript          ; the previous script is also the current one: the next script
        BRA.S     KeyScript.test
KeyScript.direct:
        MOVE.W    ksCode(A6),D0
        ; The script must be on.
KeyScript.test:
        MOVE.W    D0,D1
        LSL.W     #2,D1
        MOVE.L    smgrEntry(A2,D1.W),D1
        BEQ.S     KeyScript.done                ; no such script
        MOVEA.L   D1,A0
        TST.B     scriptEnabled(A0)
        BEQ.S     KeyScript.done                ; it is off
        BRA.S     KeyScript.change
        ; Look for the next script that is on. After the last number comes 0.
KeyScript.nextScript:
        MOVE.W    smgrKeyScript(A2),D0
KeyScript.tryNext:
        ADDQ.W    #1,D0
        CMPI.W    #smgrCount,D0
        BLT.S     KeyScript.inRange
        MOVEQ     #0,D0
KeyScript.inRange:
        MOVE.W    D0,D1
        LSL.W     #2,D1
        MOVE.L    smgrEntry(A2,D1.W),D1
        BEQ.S     KeyScript.tryNext
        MOVEA.L   D1,A0
        TST.B     scriptEnabled(A0)
        BEQ.S     KeyScript.tryNext
        ; Change to the script D0.
KeyScript.change:
        MOVE.W    smgrKeyScript(A2),D1
        MOVE.W    D1,smgrLastScript(A2)
        MOVE.W    D0,smgrKeyScript(A2)
        ADDQ.W    #1,smgrMunged(A2)
        BSR.W     SWAPKYBD                      ; the key table
        BSR.W     SWAPICON                      ; the icon
KeyScript.done:
        MOVEA.L   (SP)+,A2
        MOVE.W    #6,D0                         ; size of the argument with the selector
        BRA.W     STDUNLINK

;---------------------------------------------------------------------------------------------------
; GetEnvirons                                                                               $01802C
;
; Gives a variable of the Script Manager (_GetEnvirons). envTable has the position and the size
; of each variable. If the number is above the table, the result is 0.
;
; smKeyCache gives the long at smgrReservedB. The address of the key table is in emKeyCache.
;
; Name:  Apple, ScriptMgrKeyGetSet.a:1658
; In:    8(A6).L   the selector
;        $C(A6).W  the number of the variable (smVersion to smCharPortion), always even
; Out:   $E(A6).L  the value. A byte or a word becomes a long without its sign
; Uses:  D0-D2, A0, A1
; Doc:   Script Manager, GetEnvirons (SpInside Macintosh, The Script Manager)
;---------------------------------------------------------------------------------------------------
GetEnvirons:
        LINK.W    A6,#0
        MOVEQ     #0,D0                         ; result 0
        MOVEA.L   IntlSpec,A1
        MOVE.W    geVerb(A6),D2
        CMPI.W    #smCharPortion,D2             ; the last variable
        BHI.S     GetEnvirons.GetDone           ; above it: 0
        LEA       envTable(PC),A0               ; 2 bytes for each variable
        MOVEQ     #0,D1
        ADDA.W    D2,A0
        MOVE.B    (A0)+,D1                      ; its position
        LEA       0(A1,D1.W),A1
        MOVE.B    (A0),D1                       ; its size
        SUBQ.W    #2,D1
        BMI.S     GetEnvirons.GetByte           ; a byte
        BEQ.S     GetEnvirons.GetWord           ; a word
        MOVE.L    (A1),D0
        BRA.S     GetEnvirons.GetDone
GetEnvirons.GetByte:
        MOVE.B    (A1),D0
        BRA.S     GetEnvirons.GetDone
GetEnvirons.GetWord:
        MOVE.W    (A1),D0
GetEnvirons.GetDone:
        MOVE.L    D0,geResult(A6)
        MOVE.W    #6,D0                         ; size of the argument with the selector
        BRA.W     STDUNLINK

;---------------------------------------------------------------------------------------------------
; SetEnvirons                                                                               $01806C
;
; Changes a variable of the Script Manager (_SetEnvirons), and counts the change in smgrMunged. All
; variables of envTable can change, also smgrVersion.
;
; envTable, after the routine, is also the table of GetEnvirons. Each entry has the position of
; the variable and its size, 1 byte each.
;
; Name:  Apple, ScriptMgrKeyGetSet.a:1752
; In:    8(A6).L    the selector
;        $C(A6).L   the new value
;        $10(A6).W  the number of the variable (smVersion to smCharPortion), always even
; Out:   $12(A6).W  0, or smBadVerb if the number is above the table
; Uses:  D0-D2, A0, A1
; Doc:   Script Manager, SetEnvirons (SpInside Macintosh, The Script Manager)
;---------------------------------------------------------------------------------------------------
SetEnvirons:
        LINK.W    A6,#0
        MOVE.W    #smBadVerb,senResult(A6)
        MOVEA.L   IntlSpec,A1
        MOVE.W    seVerb(A6),D2
        CMPI.W    #smCharPortion,D2
        BHI.S     SetEnvirons.SetDone
        ADDQ.W    #1,smgrMunged(A1)
        LEA       envTable(PC),A0
        MOVEQ     #0,D1
        ADDA.W    D2,A0
        MOVE.B    (A0)+,D1                      ; its position
        LEA       0(A1,D1.W),A1
        MOVE.B    (A0),D1                       ; its size
        MOVE.L    seParam(A6),D0
        SUBQ.W    #2,D1
        BMI.S     SetEnvirons.SetByte           ; a byte
        BEQ.S     SetEnvirons.SetWord           ; a word
        MOVE.L    D0,(A1)
        BRA.S     SetEnvirons.SetVerb
SetEnvirons.SetByte:
        MOVE.B    D0,(A1)
        BRA.S     SetEnvirons.SetVerb
SetEnvirons.SetWord:
        MOVE.W    D0,(A1)
SetEnvirons.SetVerb:
        CLR.W     senResult(A6)
SetEnvirons.SetDone:
        MOVE.W    #$A,D0                        ; size of the arguments with the selector
        BRA.W     STDUNLINK
envTable:
        DC.B      smgrVersion,2                 ; smVersion
        DC.B      smgrMunged,2                  ; smMunged
        DC.B      smgrEnabled,1                 ; smEnabled
        DC.B      smgrBidirect,1                ; smBidirect
        DC.B      smgrFontForce,1               ; smFontForce
        DC.B      smgrIntlForce,1               ; smIntlForce
        DC.B      smgrForced,1                  ; smForced
        DC.B      smgrDefault,1                 ; smDefault
        DC.B      smgrPrint,4                   ; smPrint
        DC.B      smgrSysScript,2               ; smSysScript
        DC.B      smgrLastScript,2              ; smLastScript
        DC.B      smgrKeyScript,2               ; smKeyScript
        DC.B      smgrSysRef,2                  ; smSysRef
        DC.B      smgrReservedB,4               ; smKeyCache
        DC.B      smgrKeySwap,4                 ; smKeySwap
        DC.B      smgrGenFlags,4                ; smGenFlags
        DC.B      smgrOverride,4                ; smOverride
        DC.B      smgrCharPortion,2             ; smCharPortion

;---------------------------------------------------------------------------------------------------
; GetScript                                                                                 $0180DC
;
; Gives a variable of a script (_GetScript). scrTable has the position and the size of each
; variable in the script record. If the script is not on, the result is 0.
;
; The numbers below 0 and from $2E to $4C are variables that only the script knows. For these, the
; call goes to the dispatcher of the script. The dispatcher of the Roman script gives 0.
;
; There is a fault: for a number above $4C, the result is the address of the script record, and not
; 0. The script must be on for this. An example is smScriptMonoFondSize, which the record of this
; version does not have.
;
; Name:  Apple, ScriptMgrKeyGetSet.a:1897
; In:    8(A6).L    the selector
;        $C(A6).W   the number of the variable (smScriptVersion to smScriptName), always even
;        $E(A6).W   the script, 0 to 64. smSystemScript and smCurrentScript are not permitted
; Out:   $10(A6).L  the value. A byte or a word becomes a long without its sign
; Uses:  D0-D2, A0, A1, and what scriptTrap changes
; Doc:   Script Manager, GetScript (SpInside Macintosh, The Script Manager)
;---------------------------------------------------------------------------------------------------
GetScript:
        LINK.W    A6,#0
        MOVE.W    gsScript(A6),D0
        CMPI.W    #smgrCount-1,D0
        BHI.S     GetScript.zero                ; no such script: 0
        MOVEA.L   IntlSpec,A0
        LSL.W     #2,D0
        MOVE.L    smgrEntry(A0,D0.W),D0
        BEQ.S     GetScript.zero                ; no such script: 0
        MOVEA.L   D0,A1                         ; A1 and D0 = the script record
        TST.B     scriptEnabled(A1)
        BEQ.S     GetScript.zero                ; it is off: 0
        MOVE.W    gsVerb(A6),D2
        BGE.S     GetScript.GetCheckKanji
GetScript.GetPrivate:
        MOVEA.L   scriptTrap(A1),A0
        UNLK      A6                            ; the dispatcher gets the stack as it was at the call
        JMP       (A0)
GetScript.zero:
        MOVEQ     #0,D0
        BRA.S     GetScript.GetDone
GetScript.GetCheckKanji:
        CMPI.W    #firstKanjiVerb,D2
        BLT.S     GetScript.GetPublic
        CMPI.W    #lastKanjiVerb,D2
        BLE.S     GetScript.GetPrivate          ; a variable of the Japanese system
GetScript.GetPublic:
        CMPI.W    #smScriptName,D2              ; the last variable
        BHI.S     GetScript.GetDone             ; above the table: D0 has the address of the script record, a fault
        LEA       scrTable(PC),A0               ; 2 bytes for each variable
        MOVEQ     #0,D1
        ADDA.W    D2,A0
        MOVE.B    (A0)+,D1                      ; its position
        LEA       0(A1,D1.W),A1
        MOVE.B    (A0),D1                       ; its size
        MOVEQ     #0,D0
        SUBQ.W    #2,D1
        BMI.S     GetScript.GetByte             ; a byte
        BEQ.S     GetScript.GetWord             ; a word
        MOVE.L    (A1),D0
        BRA.S     GetScript.GetDone
GetScript.GetByte:
        MOVE.B    (A1),D0
        BRA.S     GetScript.GetDone
GetScript.GetWord:
        MOVE.W    (A1),D0
GetScript.GetDone:
        MOVE.L    D0,gscResult(A6)
        MOVE.W    #8,D0                         ; size of the arguments with the selector
        BRA.W     STDUNLINK

;---------------------------------------------------------------------------------------------------
; SetScript                                                                                 $018150
;
; Changes a variable of a script (_SetScript), and counts the change in scriptMunged.
; scrTable has the position and the size of each variable in the script record.
;
; The numbers below 0 and from $2E to $4C are variables that only the script knows. For these, the
; call goes to the dispatcher of the script. The dispatcher of the Roman script does nothing and
; gives the result 0.
;
; Name:  Apple, ScriptMgrKeyGetSet.a:2006
; In:    8(A6).L    the selector
;        $C(A6).L   the new value
;        $10(A6).W  the number of the variable (smScriptVersion to smScriptName), always even
;        $12(A6).W  the script, 0 to 64. smSystemScript and smCurrentScript are not permitted
; Out:   $14(A6).W  0, smBadScript if the script is not on, or smBadVerb if there is no such
;                   variable
; Uses:  D0-D2, A0, A1, and what scriptTrap changes
; Doc:   Script Manager, SetScript (SpInside Macintosh, The Script Manager)
;---------------------------------------------------------------------------------------------------
SetScript:
        LINK.W    A6,#0
        MOVE.W    ssScript(A6),D0
        CMPI.W    #smgrCount-1,D0
        BHI.S     SetScript.SetBadScript        ; no such script
        MOVEA.L   IntlSpec,A0
        LSL.W     #2,D0
        MOVE.L    smgrEntry(A0,D0.W),D0
        BEQ.S     SetScript.SetBadScript        ; no such script
        MOVEA.L   D0,A1                         ; A1 = the script record
        TST.B     scriptEnabled(A1)
        BEQ.S     SetScript.SetBadScript        ; it is off
        MOVE.W    ssVerb(A6),D2
        BGE.S     SetScript.SetCheckKanji
SetScript.SetPrivate:
        MOVEA.L   scriptTrap(A1),A0
        UNLK      A6                            ; the dispatcher gets the stack as it was at the call
        JMP       (A0)
SetScript.SetCheckKanji:
        CMPI.W    #firstKanjiVerb,D2
        BLT.S     SetScript.SetPublic
        CMPI.W    #lastKanjiVerb,D2
        BLE.S     SetScript.SetPrivate          ; a variable of the Japanese system
SetScript.SetPublic:
        CMPI.W    #smScriptName,D2              ; the last variable
        BHI.S     SetScript.SetBadVerb          ; above the table
        ADDQ.W    #1,scriptMunged(A1)
        LEA       scrTable(PC),A0
        MOVEQ     #0,D1
        ADDA.W    D2,A0
        MOVE.B    (A0)+,D1                      ; its position
        LEA       0(A1,D1.W),A1
        MOVE.B    (A0),D1                       ; its size
        MOVE.L    ssParam(A6),D0
        SUBQ.W    #2,D1
        BMI.S     SetScript.SetByte             ; a byte
        BEQ.S     SetScript.SetWord             ; a word
        MOVE.L    D0,(A1)
        BRA.S     SetScript.SetVerb
SetScript.SetByte:
        MOVE.B    D0,(A1)
        BRA.S     SetScript.SetVerb
SetScript.SetWord:
        MOVE.W    D0,(A1)
SetScript.SetVerb:
        MOVEQ     #0,D0                         ; the variable is set: no error
SetScript.SetDone:
        MOVE.W    D0,ssResult(A6)
        MOVE.W    #$C,D0                        ; size of the arguments with the selector
        BRA.W     STDUNLINK
SetScript.SetBadScript:
        MOVE.W    #smBadScript,D0
        BRA.S     SetScript.SetDone
SetScript.SetBadVerb:
        MOVEQ     #smBadVerb,D0
        BRA.S     SetScript.SetDone

scrTable:
        ; The table of GetScript and SetScript: the position of each variable in the script record,
        ; and its size.
        DC.B      scriptVersion,2               ; smScriptVersion
        DC.B      scriptMunged,2                ; smScriptMunged
        DC.B      scriptEnabled,1               ; smScriptEnabled
        DC.B      scriptRight,1                 ; smScriptRight
        DC.B      scriptJust,1                  ; smScriptJust
        DC.B      scriptRedraw,1                ; smScriptRedraw
        DC.B      scriptSysFond,2               ; smScriptSysFond
        DC.B      scriptAppFond,2               ; smScriptAppFond
        DC.B      scriptBundle+itlbNumber,2     ; smScriptNumber
        DC.B      scriptBundle+itlbDate,2       ; smScriptDate
        DC.B      scriptBundle+itlbSort,2       ; smScriptSort
        DC.B      scriptBundle+itlbFlags,2      ; smScriptFlags
        DC.B      scriptBundle+itlbToken,2      ; smScriptToken
        DC.B      scriptBundle+itlbEncoding,2   ; smScriptEncoding
        DC.B      scriptBundle+itlbLang,2       ; smScriptLang
        DC.B      scriptBundle+itlbNumRep,2     ; smScriptNumDate: itlbNumRep and itlbDateRep
        DC.B      scriptBundle+itlbKeys,2       ; smScriptKeys
        DC.B      scriptBundle+itlbIcon,2       ; smScriptIcon
        DC.B      scriptPrint,4                 ; smScriptPrint
        DC.B      scriptTrap,4                  ; smScriptTrap
        DC.B      scriptCreator,4               ; smScriptCreator
        DC.B      scriptFile,4                  ; smScriptFile
        DC.B      scriptName,4                  ; smScriptName
MONTHSTARTS:
        ; Tables for LONGDATE2SECS and LONGSECS2DATE: the number of days in the year before each
        ; month. The entry of 1,000 days stops each search.
        DC.W      0,31,59,90,120,151            ; January to June of a year with 365 days
        DC.W      181,212,243,273,304,334       ; July to December
        DC.W      1000                          ; the end of a search
LEAPSTARTS: DC.W 0,31,60,91,121,152             ; January to June of a year with 366 days
        DC.W      182,213,244,274,305,335       ; July to December
        DC.W      1000                          ; the end of a search
        ; Two numbers of the SANE type extended, 10 bytes. No code of this ROM uses them. Apple's
        ; assembler made 12 bytes for each, thus there is one more word before each number.
        DC.W      $400F
SECSINDAYX: DC.W $400F,$A8C0,0,0,0              ; 86,400: the seconds of a day
        DC.W      $401E                         ; the additional word
MAXOLDDATE: DC.W $401E,$FFFF,$FFFF,0,0          ; 4,294,967,295: the last time that a long can have
        ; For TOGGLEDATE: how many steps can be necessary to go through all values of a field. The
        ; numbers are a little too high, or exact. For the year, this is correct only if
        ; smallDateBit is 1.
MAXVAL: DC.W     0                              ; era: ToggleDate cannot change it
        DC.W      150                           ; year
        DC.W      13                            ; month
        DC.W      35                            ; day
        DC.W      24                            ; hour
        DC.W      60                            ; minute
        DC.W      60                            ; second
        DC.W      7                             ; day of the week
        DC.W      400                           ; day of the year
        DC.W      60                            ; week of the year
