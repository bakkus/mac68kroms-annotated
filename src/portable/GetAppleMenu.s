; GetAppleMenu.s
; Gets the Apple menu: the first menu of the menu bar, if its title is one apple character
; $015E9C-$015EEC
;
; The start of GetPID.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GetAppleMenu                                                                              $015E9C
;
; Gets the Apple menu: the first menu of the menu bar, if its title is one apple character.
;
; Name:  Apple. The later source has GetApplicationMenu in its place (NotificationMgr.c:271)
; In:    MenuList  the menu list
; Out:   D0.L  the menu handle, or 0
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
GetAppleMenu:
        LINK.W    A6,#-4
        MOVEM.L   A3-A4,-(SP)
        MOVEQ     #0,D0
        MOVEA.L   D0,A3                         ; A3 = the result, 0
        MOVE.L    MenuList,-4(A6)
        BEQ.S     GetAppleMenu.done             ; no menu list
        MOVEA.L   -4(A6),A0
        MOVEA.L   (A0),A4
        MOVE.L    A4,D0
        BEQ.S     GetAppleMenu.done
        TST.W     lastMenu(A4)                  ; the offset of the last menu
        BEQ.S     GetAppleMenu.done             ; no menu in the list
        MOVEA.L   6(A4),A3                      ; the handle in the first entry
        MOVEA.L   (A3),A0
        CMPI.W    #$0100+appleMark,menuData(A0) ; the title: length 1, then the apple
        BEQ.S     GetAppleMenu.done
        MOVEQ     #0,D0                         ; a different title: no Apple menu
        MOVEA.L   D0,A3
GetAppleMenu.done:
        MOVE.L    A3,D0
        MOVEM.L   -$C(A6),A3-A4
        UNLK      A6
        RTS
        DC.B      $80+12,'GetAppleMenu',0       ; the name of the routine for MacsBug
        DC.W      0                             ; the size of the constants after the name
