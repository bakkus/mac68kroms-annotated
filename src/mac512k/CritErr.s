; CritErr.s
; Sad Mac icon and the boot-time error screen
; $00078E-$000904
;
; PutIcon unpacks a 32-wide icon into the screen buffer. ShowSadMac and ShowHappyMac draw the
; Macintosh outline and a face. PutSymbol copies a small bitmap, used for the face and for the
; question mark and the X that PlotDisk lays on the disk icon.
;
; The screen row is 64 bytes. A3 is the RAM base added to the offsets in this file: $600000 during
; the early boot, and 0 once the overlay is off.
;
; Doc:   Inside Macintosh Vol I, QuickDraw, for the icon size. The boot icons themselves are local to this ROM
; Apple: the 1994 icon routine is later code and differs

;---------------------------------------------------------------------------------------------------
; PutIcon                                                                                   $00078E
;
; PUTICON_REBASE adds A3 to A2 and falls into PutIcon. A4 points at the packed icon. The packed
; form is flag bytes. Each flag byte is placed in the low half of D4 under the constant $0100.
; LSR.W #1 shifts the next flag into the carry, low bit first. When the $0100 bit itself shifts
; out, D4 is 0 and the eight flags are used up.
;
; Carry set stores a zero byte. Carry clear copies the next data byte from (A4). D2 counts four
; output bytes, then A2 skips $3C bytes to the next screen row and D2 is set to 3 again, so one
; flag byte covers two rows. D3 counts 16 flag bytes.
;
; ICON_XOR_PROPAGATE then XORs the first long of each of the next 31 rows with the first long of
; the row above. The stride is $40. Only those four bytes, the 32 pixels of the icon, are combined.
;
; In:    A2  screen address of the top-left byte, before A3 is added at PUTICON_REBASE
;        A4  packed bytes. A6  return
; Out:   returns through A6. A4 past the packed bytes
; Uses:  D2-D4, A0-A2
;---------------------------------------------------------------------------------------------------
PUTICON_REBASE:
        ADDA.L    A3,A2
PutIcon:
        MOVEQ     #15,D3                       ; 16 flag bytes
        MOVEA.L   A2,A0
        MOVEQ     #3,D2                        ; 4 bytes, then the row skip
ICON_ROW_LOOP:
        MOVE.W    #$0100,D4                    ; sentinel bit, above the eight flag bits
        MOVE.B    (A4)+,D4
ICON_BIT_LOOP:
        LSR.W     #1,D4
        BEQ.S     ICON_NEXT_ROW                ; the sentinel shifted out
        BCC.S     ICON_COPY_BYTE               ; flag bit clear: take a data byte
        CLR.B     (A2)+                        ; flag bit set: a zero byte
        BRA.S     ICON_BYTE_COUNT
ICON_COPY_BYTE:
        MOVE.B    (A4)+,(A2)+
ICON_BYTE_COUNT:
        DBF       D2,ICON_BIT_LOOP
        ADDA.W    #$003C,A2                    ; 4 bytes written, 60 to the next row
        MOVEQ     #3,D2
        BRA.S     ICON_BIT_LOOP
ICON_NEXT_ROW:
        DBF       D3,ICON_ROW_LOOP
        MOVEA.L   A0,A1
        MOVEQ     #30,D3                       ; 31 rows under the first
ICON_XOR_PROPAGATE:
        ADDA.W    #$0040,A1
        MOVE.L    (A0),D4
        EOR.L     D4,(A1)
        MOVEA.L   A1,A0
        DBF       D3,ICON_XOR_PROPAGATE
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; ShowSadMac                                                                                $0007CC
;
; Draws the outline at screen offset $7CB5E and the face bitmap at $7CCDF. A0 on entry to
; DRAW_MAC_ICON is the face. ShowHappyMac enters there with the happy face. A5 is the caller's
; return. The outline is packed for PutIcon. The face is a raw bitmap for PutSymbol.
;
; In:    A5  return. A3  RAM base, added inside PutIcon and PutSymbol
; Out:   returns through A5
; Uses:  D2-D4, D7, A0-A2, A4, A6
;---------------------------------------------------------------------------------------------------
ShowSadMac:
        LEA       DT_mSadMac(PC),A0
DRAW_MAC_ICON:
        LEA       ICON_MAC_OUTLINE(PC),A4
        MOVE.L    A0,D7
        MOVEA.L   #$7CB5E,A2
        LEA       DRAW_FACE_OVERLAY(PC),A6
        BRA.S     PUTICON_REBASE
DRAW_FACE_OVERLAY:
        MOVEA.L   #$7CCDF,A2
        MOVEA.L   D7,A4
        LEA       ICON_DRAW_RETURN(PC),A6
        BRA.W     PutSymbol
ICON_DRAW_RETURN:
        JMP       (A5)
ShowHappyMac:
        LEA       DT_mHappyMac(PC),A0
        BRA.S     DRAW_MAC_ICON

;---------------------------------------------------------------------------------------------------
; PutSymbol                                                                                 $0007FA
;
; Copies D2+1 rows of two bytes to the screen. PutSymbol itself draws 10 rows. PlotDisk enters
; PUTSYMBOL_LOOP with D2 = 14 and draws 15 rows. $3E is the distance from the second byte of a row
; to the first byte of the next row.
;
; In:    A2  screen address. A3  added here. A4  source bytes. A6  return
;        D2  row count minus one, when the caller enters PUTSYMBOL_LOOP
; Out:   returns through A6
; Uses:  D2, A2, A4
;---------------------------------------------------------------------------------------------------
PutSymbol:
        ADDA.L    A3,A2
        MOVEQ     #9,D2
PUTSYMBOL_LOOP:
        MOVE.B    (A4)+,(A2)+
        MOVE.B    (A4)+,(A2)+
        ADDA.W    #$003E,A2
        DBF       D2,PUTSYMBOL_LOOP
PUTSYMBOL_EXIT:
        JMP       (A6)

; Packed outline, 100 bytes, for PutIcon. The disk icon below it is 48 packed bytes. The four
; bitmaps are raw rows of two bytes: happy and sad are 10 rows, the question mark and the X are
; 15 rows. PlotDisk uses the disk, the question mark and the X.
ICON_MAC_OUTLINE:
        DC.W      $0057,$FFFF,$D5FF,$FFFF,$FF06,$F83F,$E1FF,$FF0F
        DC.W      $60E3,$FFFF,$8FE0,$0F66,$E00F,$E00F,$66E0,$0FE0
        DC.W      $0F66,$E00F,$E00F,$66E0,$0FE0,$0F66,$E00F,$E00F
        DC.W      $06E0,$0FE3,$FFFF,$8F60,$E1FF,$FF0F,$E00F,$66E0
        DC.W      $0FE0,$0F22,$E33F,$0FE3,$3F0F,$66E0,$0FE0,$0F06
        DC.W      $E00F,$FFFF,$FFFF,$60F7,$FFFF,$DFF0,$1F06,$F01F
        DC.W      $F7FF,$FFDF
ICON_DISK:
        DC.W      $007F,$FFFF,$F5FE,$FFFE,$FF33,$700F,$F807,$F703
        DC.W      $FFBB,$F870,$9801,$FFFF,$FFFE,$FF00,$07FF,$FFE0
        DC.W      $0FFF,$FFF0,$FFFF,$FFFF,$FFFF,$FF0F,$77FF,$FFEF
DT_mHappyMac:
        DC.W      $0000,$1110,$1110,$0100,$0100,$0300,$0000,$0840
        DC.W      $0780,$0000
DT_mSadMac:
        DC.W      $2828,$1010,$2828,$0000,$0480,$0300,$0000,$0FC0
        DC.W      $1030,$0008
DT_mQMark:
        DC.W      $0000,$0000,$07E0,$0FF0,$0C30,$0C30,$0070,$00E0
        DC.W      $01C0,$0180,$0180,$0000,$0180,$0180,$0000
DT_mXMark:
        DC.W      $0000,$0000,$1008,$381C,$1C38,$0E70,$07E0,$03C0
        DC.W      $03C0,$07E0,$0E70,$1C38,$381C,$1008,$0000
