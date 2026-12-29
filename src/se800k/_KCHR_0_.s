; _KCHR_0_.s
; KCHR 0: the keyboard layout
;
; This introduction is about the 2 files _KCHR_0_.s and _KMAP_0_.s.
;
; These 2 tables convert a key to a character. The code that reads them is in KBDMNGR.s.
; KbdInstall gives each keyboard a pointer to each table. The work has 2 steps:
;
;     1. KbdKeyIn converts the key code of the hardware to a virtual key code, with the KMAP.
;     2. KeyTrans converts the virtual key code and the modifier keys to a character, with the KCHR.
;
; For example, the left arrow key sends $3B. The KMAP changes this to $7B, and table 0 of the KCHR
; then gives the character $1C.
;
; The first 256 bytes of the KCHR, after the version, give a table number for each combination of
; the modifier keys. It has 8 tables, from 0 for no modifier key to 7 for the Control key.
;
; A character of 0 in a table of the KCHR can have 2 causes. If the key is in the list after the
; tables, it is a dead key, for example an accent. KeyTrans then waits for the next key. If the
; key is not in the list, it gives no character.

        ; The header of a heap block: $C0 = the tag, $0572 + blkPad = the length with this header.
        ; The long after it is the relative handle.
        DC.L      $C0000572+blkPad,mpKCHR0
_KCHR_0_:
        ; Resource 'KCHR' 0, the keyboard layout of the United States. KeyTrans uses it to convert a
        ; key code to a character.
        ; Its parts are a table number for each combination of modifier keys, 8 tables of
        ; characters, and a list of dead keys.
        ; In the comments, "a: a ring" means that the key with the letter a gives the character "a
        ; with a ring". "Empty" is a code from $D9 to $FF.
        ; The first Macintosh character set has no character there.
        ; No key and no dead key gives the codes $CC (A tilde) and $CD (O tilde).
        ; Doc: Inside Macintosh: Text, "Keyboard-Layout Resource", "The Standard Roman Character
        ;      Set". Apple: OS/Keyboard/Kbd.r:105-602, a newer version.
        DC.W      0                             ; version
        ; The table number for each combination of modifier keys. The index is the high byte of the
        ; modifiers:
        ; bit 0 = Command, bit 1 = Shift, bit 2 = Caps Lock, bit 3 = Option, bit 4 = Control, bit 5
        ; = right Shift, bit 6 = right Option, bit 7 = right Control. A row has the 16 combinations
        ; of the first 4 keys: Command adds 1 to the column, Shift 2, Caps Lock 4 and Option 8. The
        ; comment to the right of a row gives the other keys.
        DC.B      0,0,1,0,2,2,1,0,3,6,4,4,5,5,4,4 ; no other key
        DC.B      7,7,7,7,7,7,7,7,7,7,7,7,7,7,7,7 ; Control
        DC.B      1,0,1,0,1,0,1,0,4,4,4,4,4,4,4,4 ; right Shift
        DC.B      7,7,7,7,7,7,7,7,7,7,7,7,7,7,7,7 ; right Shift, Control
        DC.B      3,6,4,4,5,5,4,4,3,6,4,4,5,5,4,4 ; right Option
        DC.B      7,7,7,7,7,7,7,7,7,7,7,7,7,7,7,7 ; right Option, Control
        DC.B      4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4 ; right Option, right Shift
        DC.B      7,7,7,7,7,7,7,7,7,7,7,7,7,7,7,7 ; the same with Control
        DC.B      7,7,7,7,7,7,7,7,7,7,7,7,7,7,7,7 ; right Control: always table 7
        DC.B      7,7,7,7,7,7,7,7,7,7,7,7,7,7,7,7 ; right Control, Control
        DC.B      7,7,7,7,7,7,7,7,7,7,7,7,7,7,7,7 ; right Control, right Shift
        DC.B      7,7,7,7,7,7,7,7,7,7,7,7,7,7,7,7 ; right Control, right Shift, Control
        DC.B      7,7,7,7,7,7,7,7,7,7,7,7,7,7,7,7 ; right Control, right Option
        DC.B      7,7,7,7,7,7,7,7,7,7,7,7,7,7,7,7 ; right Control, right Option, Control
        DC.B      7,7,7,7,7,7,7,7,7,7,7,7,7,7,7,7 ; right Control, right Option, right Shift
        DC.B      7,7,7,7,7,7,7,7,7,7,7,7,7,7,7,7 ; right Control, right Option, right Shift, Control
        DC.W      8                             ; the number of tables

        ; Table 0: no modifier key.
        DC.B      'asdfhgzxcv',$00,'bqwer'      ; keys $00-$0F
        DC.B      'yt123465=97-80]o'            ; keys $10-$1F
        DC.B      'u[ip',$0D,'lj',$27,'k;\,/nm.' ; keys $20-$2F, $24 = Return
        DC.B      $09,' `'                      ; $30 = Tab, $31 = space bar, $32 = `
        DC.B      $08,$03,$1B,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $33 = Backspace, $34 = Enter, $35 = Escape, $36-$3F = no character
        DC.B      $00,$2E,$1D,$2A,$00,$2B,$1C,$1B ; keypad: . and *, +, Clear. $42 and $46 = right and left arrow
        DC.B      $1F,$00,$00,$2F,$03,$1E,$2D,$00 ; keypad: /, Enter, -. $48 and $4D = down and up arrow
        DC.B      $00,$3D,$30,$31,$32,$33,$34,$35 ; keypad: = 0 1 2 3 4 5
        DC.B      $36,$37,$00,$38,$39,$00,$00,$00 ; keypad: 6 7 8 9
        DC.B      $10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10 ; function keys: all give $10
        DC.B      $10,$10,$05,$01,$0B,$7F,$10,$04 ; $72 = Help, $73 = Home, $74 = page up, $75 = Del, $77 = End
        DC.B      $10,$0C,$10,$1C,$1D,$1F,$1E,$00 ; $79 = page down, $7B-$7E = left, right, down and up arrow

        ; Table 1: Shift.
        DC.B      'ASDFHGZXCV',$00,'BQWER'      ; keys $00-$0F
        DC.B      'YT!@#$^%+(&_*)}O'            ; keys $10-$1F
        DC.B      'U{IP',$0D,'LJ"K:|<?NM>'      ; keys $20-$2F, $24 = Return
        DC.B      $09,' ~'                      ; $30 = Tab, $31 = space bar, $32 = `
        DC.B      $08,$03,$1B,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $33 = Backspace, $34 = Enter, $35 = Escape, $36-$3F = no character
        DC.B      $00,$2E,$2A,$2A,$00,$2B,$2B,$1B ; keypad: . and *, +, Clear. $42 and $46 = * and + and not the arrows
        DC.B      $3D,$00,$00,$2F,$03,$2F,$2D,$00 ; keypad: /, Enter, -. $48 and $4D = = and / and not the arrows
        DC.B      $00,$3D,$30,$31,$32,$33,$34,$35 ; keypad: = 0 1 2 3 4 5
        DC.B      $36,$37,$00,$38,$39,$00,$00,$00 ; keypad: 6 7 8 9
        DC.B      $10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10 ; function keys: all give $10
        DC.B      $10,$10,$05,$01,$0B,$7F,$10,$04 ; $72 = Help, $73 = Home, $74 = page up, $75 = Del, $77 = End
        DC.B      $10,$0C,$10,$1C,$1D,$1F,$1E,$00 ; $79 = page down, $7B-$7E = left, right, down and up arrow

        ; Table 2: Caps Lock. Only the letters change.
        DC.B      'ASDFHGZXCV',$00,'BQWER'      ; keys $00-$0F
        DC.B      'YT123465=97-80]O'            ; keys $10-$1F
        DC.B      'U[IP',$0D,'LJ',$27,'K;\,/NM.' ; keys $20-$2F, $24 = Return
        DC.B      $09,' `'                      ; $30 = Tab, $31 = space bar, $32 = `
        DC.B      $08,$03,$1B,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; from here on the same as table 0
        DC.B      $00,$2E,$1D,$2A,$00,$2B,$1C,$1B,$1F,$00,$00,$2F,$03,$1E,$2D,$00 ; keys $40-$4F: . right * + left Clear down / Enter up -
        DC.B      $00,$3D,$30,$31,$32,$33,$34,$35,$36,$37,$00,$38,$39,$00,$00,$00 ; keys $50-$5F, the keypad: = 0 1 2 3 4 5 6 7 8 9
        DC.B      $10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10 ; keys $60-$6F, function keys: all give $10
        DC.B      $10,$10,$05,$01,$0B,$7F,$10,$04,$10,$0C,$10,$1C,$1D,$1F,$1E,$00 ; keys $70-$7F: Help, Home, page up, Del, End, page down, arrows

        ; Table 3: Option.
        DC.B      $8C,$A7,$B6,$C4               ; a: a ring, s: sharp s, d: partial d, f: florin
        DC.B      $FA,$A9,$BD,$C5               ; h: empty, g: copyright, z: Omega, x: almost equal
        DC.B      $8D,$C3,$00,$BA               ; c: c cedilla, v: root, key $0A: none, b: integral
        DC.B      $CF,$B7,$00,$A8               ; q: oe, w: sum, e: dead key, r: registered
        DC.B      $B4,$A0,$C1,$AA               ; y: yen, t: dagger, 1: inverted !, 2: trademark
        DC.B      $A3,$A2,$A4,$B0               ; 3: pound, 4: cent, 6: section, 5: infinity
        DC.B      $AD,$BB,$A6,$D0               ; =: not equal, 9: a ordinal, 7: paragraph, -: en dash
        DC.B      $A5,$BC,$D4,$BF               ; 8: bullet, 0: o ordinal, ]: left quote, o: o slash
        DC.B      $00,$D2,$00,$B9               ; u: dead key, [: left double quote, i: dead key, p: pi
        DC.B      $0D,$C2,$C6,$BE               ; return, l: not, j: delta, ': ae
        DC.B      $FB,$C9,$C7,$B2               ; k: empty, ;: ellipsis, \: <<, ,: less or equal
        DC.B      $D6,$00,$B5,$B3               ; /: divide, n: dead key, m: mu, .: greater or equal
        DC.B      $09,$CA,$00                   ; tab, space: no-break space, `: dead key
        DC.B      $08,$03,$1B,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; from here on the same as table 0
        DC.B      $00,$2E,$1D,$2A,$00,$2B,$1C,$1B,$1F,$00,$00,$2F,$03,$1E,$2D,$00 ; keys $40-$4F: . right * + left Clear down / Enter up -
        DC.B      $00,$3D,$30,$31,$32,$33,$34,$35,$36,$37,$00,$38,$39,$00,$00,$00 ; keys $50-$5F, the keypad: = 0 1 2 3 4 5 6 7 8 9
        DC.B      $10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10 ; keys $60-$6F, function keys: all give $10
        DC.B      $10,$10,$05,$01,$0B,$7F,$10,$04,$10,$0C,$10,$1C,$1D,$1F,$1E,$00 ; keys $70-$7F: Help, Home, page up, Del, End, page down, arrows

        ; Table 4: Option and Shift.
        DC.B      $81,$EA,$EB,$EC               ; a: A ring, s: empty, d: empty, f: empty
        DC.B      $EE,$ED,$F3,$F4               ; h: empty, g: empty, z: empty, x: empty
        DC.B      $82,$D7,$00,$F5               ; c: C cedilla, v: lozenge, key $0A: none, b: empty
        DC.B      $CE,$E3,$E4,$E5               ; q: OE, w: empty, e: empty, r: empty
        DC.B      $E7,$E6,$DA,$DB               ; y: empty, t: empty, 1: empty, 2: empty
        DC.B      $DC,$DD,$DF,$DE               ; 3: empty, 4: empty, 6: empty, 5: empty
        DC.B      $B1,$E1,$E0,$D1               ; =: plus-minus, 9: empty, 7: empty, -: em dash
        DC.B      $A1,$E2,$D5,$AF               ; 8: degree, 0: empty, ]: right quote, o: O slash
        DC.B      $E8,$D3,$E9,$B8               ; u: empty, [: right double quote, i: empty, p: product
        DC.B      $0D,$F1,$EF,$AE               ; return, l: empty, j: empty, ': AE
        DC.B      $F0,$F2,$C8,$F8               ; k: empty, ;: empty, \: >>, ,: empty
        DC.B      $C0,$F6,$F7,$F9               ; /: inverted ?, n: empty, m: empty, .: empty
        DC.B      $09,$CA,$D9                   ; tab, space: no-break space, `: empty
        DC.B      $08,$03,$1B,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; from here on the same as table 1
        DC.B      $00,$2E,$2A,$2A,$00,$2B,$2B,$1B,$3D,$00,$00,$2F,$03,$2F,$2D,$00 ; keys $40-$4F: . * * + + Clear = / Enter / -
        DC.B      $00,$3D,$30,$31,$32,$33,$34,$35,$36,$37,$00,$38,$39,$00,$00,$00 ; keys $50-$5F, the keypad: = 0 1 2 3 4 5 6 7 8 9
        DC.B      $10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10 ; keys $60-$6F, function keys: all give $10
        DC.B      $10,$10,$05,$01,$0B,$7F,$10,$04,$10,$0C,$10,$1C,$1D,$1F,$1E,$00 ; keys $70-$7F: Help, Home, page up, Del, End, page down, arrows

        ; Table 5: Option and Caps Lock.
        DC.B      $81,$EA,$EB,$EC               ; a: A ring, s: empty, d: empty, f: empty
        DC.B      $EE,$ED,$F3,$F4               ; h: empty, g: empty, z: empty, x: empty
        DC.B      $82,$D7,$00,$F5               ; c: C cedilla, v: lozenge, key $0A: none, b: empty
        DC.B      $CE,$E3,$E4,$E5               ; q: OE, w: empty, e: empty, r: empty
        DC.B      $E7,$E6,$C1,$AA               ; y: empty, t: empty, 1: inverted !, 2: trademark
        DC.B      $A3,$A2,$A4,$B0               ; 3: pound, 4: cent, 6: section, 5: infinity
        DC.B      $AD,$BB,$A6,$D0               ; =: not equal, 9: a ordinal, 7: paragraph, -: en dash
        DC.B      $A5,$BC,$D4,$AF               ; 8: bullet, 0: o ordinal, ]: left quote, o: O slash
        DC.B      $E8,$D2,$E9,$B8               ; u: empty, [: left double quote, i: empty, p: product
        DC.B      $0D,$F1,$EF,$AE               ; return, l: empty, j: empty, ': AE
        DC.B      $F0,$C9,$C7,$B2               ; k: empty, ;: ellipsis, \: <<, ,: less or equal
        DC.B      $D6,$F6,$F7,$B3               ; /: divide, n: empty, m: empty, .: greater or equal
        DC.B      $09,$CA,$60                   ; tab, space: no-break space, `: `
        DC.B      $08,$03,$1B,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; from here on the same as table 0
        DC.B      $00,$2E,$1D,$2A,$00,$2B,$1C,$1B,$1F,$00,$00,$2F,$03,$1E,$2D,$00 ; keys $40-$4F: . right * + left Clear down / Enter up -
        DC.B      $00,$3D,$30,$31,$32,$33,$34,$35,$36,$37,$00,$38,$39,$00,$00,$00 ; keys $50-$5F, the keypad: = 0 1 2 3 4 5 6 7 8 9
        DC.B      $10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10 ; keys $60-$6F, function keys: all give $10
        DC.B      $10,$10,$05,$01,$0B,$7F,$10,$04,$10,$0C,$10,$1C,$1D,$1F,$1E,$00 ; keys $70-$7F: Help, Home, page up, Del, End, page down, arrows

        ; Table 6: Option and Command.
        DC.B      $8C,$A7,$B6,$C4               ; a: a ring, s: sharp s, d: partial d, f: florin
        DC.B      $FA,$A9,$BD,$C5               ; h: empty, g: copyright, z: Omega, x: almost equal
        DC.B      $8D,$C3,$00,$BA               ; c: c cedilla, v: root, key $0A: none, b: integral
        DC.B      $CF,$B7,$AB,$A8               ; q: oe, w: sum, e: acute, r: registered
        DC.B      $B4,$A0,$C1,$AA               ; y: yen, t: dagger, 1: inverted !, 2: trademark
        DC.B      $A3,$A2,$A4,$B0               ; 3: pound, 4: cent, 6: section, 5: infinity
        DC.B      $AD,$BB,$A6,$D0               ; =: not equal, 9: a ordinal, 7: paragraph, -: en dash
        DC.B      $A5,$BC,$D4,$BF               ; 8: bullet, 0: o ordinal, ]: left quote, o: o slash
        DC.B      $AC,$D2,$5E,$B9               ; u: umlaut, [: left double quote, i: ^, p: pi
        DC.B      $0D,$C2,$C6,$BE               ; return, l: not, j: delta, ': ae
        DC.B      $FB,$C9,$C7,$B2               ; k: empty, ;: ellipsis, \: <<, ,: less or equal
        DC.B      $D6,$7E,$B5,$B3               ; /: divide, n: ~, m: mu, .: greater or equal
        DC.B      $09,$CA,$60                   ; tab, space: no-break space, `: `
        DC.B      $08,$03,$1B,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; from here on the same as table 0
        DC.B      $00,$2E,$1D,$2A,$00,$2B,$1C,$1B,$1F,$00,$00,$2F,$03,$1E,$2D,$00 ; keys $40-$4F: . right * + left Clear down / Enter up -
        DC.B      $00,$3D,$30,$31,$32,$33,$34,$35,$36,$37,$00,$38,$39,$00,$00,$00 ; keys $50-$5F, the keypad: = 0 1 2 3 4 5 6 7 8 9
        DC.B      $10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10 ; keys $60-$6F, function keys: all give $10
        DC.B      $10,$10,$05,$01,$0B,$7F,$10,$04,$10,$0C,$10,$1C,$1D,$1F,$1E,$00 ; keys $70-$7F: Help, Home, page up, Del, End, page down, arrows

        ; Table 7: Control.
        ; A letter gives its code less $60. The key $0A has no character in the other tables, but
        ; gives 0 ($30) here.
        DC.B      $01,$13,$04,$06,$08,$07,$1A,$18,$03,$16,$30,$02,$11,$17,$05,$12 ; keys $00-$0F
        DC.B      $19,$14,$31,$32,$33,$34,$36,$35,$2B,$39,$37,$1F,$38,$30,$1D,$0F ; keys $10-$1F
        DC.B      $15,$1B,$09,$10,$0D,$0C,$0A,$22,$0B,$3A,$1C,$2C,$2F,$0E,$0D,$2E ; keys $20-$2F, $24 = Return
        DC.B      $09,$20,$60                   ; $30 = Tab, $31 = space bar, $32 = `
        DC.B      $08,$03,$1B,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; from here on the same as table 0
        DC.B      $00,$2E,$1D,$2A,$00,$2B,$1C,$1B,$1F,$00,$00,$2F,$03,$1E,$2D,$00 ; keys $40-$4F: . right * + left Clear down / Enter up -
        DC.B      $00,$3D,$30,$31,$32,$33,$34,$35,$36,$37,$00,$38,$39,$00,$00,$00 ; keys $50-$5F, the keypad: = 0 1 2 3 4 5 6 7 8 9
        DC.B      $10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10 ; keys $60-$6F, function keys: all give $10
        DC.B      $10,$10,$05,$01,$0B,$7F,$10,$04,$10,$0C,$10,$1C,$1D,$1F,$1E,$00 ; keys $70-$7F: Help, Home, page up, Del, End, page down, arrows

        ; The dead keys. Each has its table number and key code, the number of pairs, and the pairs:
        ; the next character and the character that replaces it. The last word is only the accent,
        ; for a next character that has no pair. KeyTrans then gives the 2 characters.
        DC.W      5                             ; the number of dead keys
        DC.B      3,$0E                         ; the keys Option and e: acute accent
        DC.W      7                             ; the number of pairs
        DC.B      ' ',$AB,'E',$83,'a',$87,'e',$8E ; the accent, E acute, a acute, e acute
        DC.B      'i',$92,'o',$97,'u',$9C       ; i acute, o acute, u acute
        DC.W      $00AB                         ; the accent
        DC.B      3,$32                         ; the keys Option and `: grave accent
        DC.W      7                             ; the number of pairs
        DC.B      ' ',$60,'A',$CB,'a',$88,'e',$8F ; the accent, A grave, a grave, e grave
        DC.B      'i',$93,'o',$98,'u',$9D       ; i grave, o grave, u grave
        DC.W      $0060                         ; the accent
        DC.B      3,$22                         ; the keys Option and i: circumflex
        DC.W      6                             ; the number of pairs
        DC.B      ' ',$5E,'a',$89,'e',$90,'i',$94 ; the accent, a circumflex, e circumflex, i circumflex
        DC.B      'o',$99,'u',$9E               ; o circumflex, u circumflex
        DC.W      $005E                         ; the accent
        DC.B      3,$20                         ; the keys Option and u: umlaut
        DC.W      10                            ; the number of pairs
        DC.B      ' ',$AC,'A',$80,'O',$85,'U',$86 ; the accent, A umlaut, O umlaut, U umlaut
        DC.B      'a',$8A,'e',$91,'i',$95,'o',$9A ; a umlaut, e umlaut, i umlaut, o umlaut
        DC.B      'u',$9F,'y',$D8               ; u umlaut, y umlaut
        DC.W      $00AC                         ; the accent
        DC.B      3,$2D                         ; the keys Option and n: tilde
        DC.W      5                             ; the number of pairs
        DC.B      ' ',$7E,'N',$84,'a',$8B,'n',$96 ; the accent, N tilde, a tilde, n tilde
        DC.B      'o',$9B                       ; o tilde
        DC.W      $007E                         ; the accent
        DCB.B     blkPad,0                      ; the block has a multiple of 4 bytes in some ROMs (Values.inc)
