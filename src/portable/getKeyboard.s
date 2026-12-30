; getKeyboard.s
; Selector 'kbd ': the type of the keyboard that sent data last, from KbdType
; $0168F4-$01692E
;
; The start of _FC2X.s also tells about this file.
;
; FAULTS. getKeyboard has a fault.

;---------------------------------------------------------------------------------------------------
; getKeyboard                                                                               $0168F4
;
; Selector 'kbd ': the type of the keyboard that sent data last, from KbdType. The answer is the
; position in the table at the end, from 1 on. The internal keyboard of this machine has type 6 or
; 7, and the answers are also 6 and 7.
;
; FAULT: for a keyboard that is not in the table, the answer is gestaltUnknownErr, but the error is
;        0. The program then gets -5550 as the type of the keyboard. The 1994 source gives an error.
;
; Name:  Apple, GestaltFunction.a:548
; In:    4(SP).L  address of the answer
;        8(SP).L  the selector
; Out:   $C(SP).W  0
; Uses:  D0, D1, A0, A1
; Apple: OS/Gestalt/GestaltFunction.a:548-575
;---------------------------------------------------------------------------------------------------
getKeyboard:
        MOVE.B    KbdType,D0
        LEA       getKeyboard.keyBdTable(PC),A0
getKeyboard.keyBdLoop:
        MOVE.B    (A0)+,D1                      ; each type of keyboard in the table
        BEQ.S     getKeyboard.unknown           ; the end of the table
        CMP.B     D0,D1
        BNE.S     getKeyboard.keyBdLoop
        LEA       getKeyboard.keyBdTable(PC),A1
        SUBA.L    A1,A0
        MOVE.L    A0,D0                         ; the position: A0 is after the entry, thus the first is 1
        BRA.S     getKeyboard.keyBdDone
getKeyboard.unknown:
        MOVE.L    #gestaltUnknownErr,D0         ; FAULT: this becomes the answer
getKeyboard.keyBdDone:
        MOVEA.L   4(SP),A0
        MOVE.L    D0,(A0)
        CLR.W     $C(SP)                        ; no error, also for an unknown keyboard
        MOVEA.L   (SP)+,A0
        ADDQ.L    #8,SP
        JMP       (A0)
getKeyboard.keyBdTable:
        DC.B      $03                           ; answer 1: Macintosh keyboard
        DC.B      $13                           ; 2: Macintosh keyboard and keypad
        DC.B      $0B                           ; 3: Macintosh Plus
        DC.B      $02                           ; 4: Apple Extended Keyboard
        DC.B      $01                           ; 5: Apple Standard Keyboard
        DC.B      $06                           ; 6: Portable
        DC.B      $07                           ; 7: Portable, ISO
        DC.B      $04                           ; 8: Standard, ISO
        DC.B      $05                           ; 9: Extended, ISO
        DC.B      0                             ; the end
