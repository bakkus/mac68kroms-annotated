; _KCHR_0_.s
; KCHR 0: the keyboard layout
; $0320F4-$03268C
;
; This introduction is about the 5 files from _KCHR_0_.s to _KCAP_7_.s.
;
; These files have only data: 5 resources for the keyboards. KCHR 0 and KMAP 0 convert a key to a
; character. The code that reads them is in KBDMNGR.s. SMGRINITIALIZE also makes a copy of the KCHR.
; KbdInstall gives each keyboard a pointer to each of the 2 tables. The work has 2 steps:
;
;     1. KeyIn converts the key code of the hardware to a virtual key code, with the KMAP.
;     2. KeyTrans converts the virtual key code and the modifier keys to a character, with the KCHR.
;
; For example, the left arrow key sends $3B. The KMAP changes this to $7B, and table 0 of the KCHR
; then gives the character $1C.
;
; The first 256 bytes of the KCHR, after the version, give a table number for each combination of
; the modifier keys. It has 8 tables, from 0 for no modifier key to 7 for the Control key.
;
; A character of 0 in a table of the KCHR can have 2 causes. If the key is in the list after the
; tables, it is a dead key, for example an accent. KeyTrans then waits for the next key. If the key
; is not in the list, it gives no character.
;
; No instruction of the ROM reads the other 3 resources. KMAP 2 is for the extended keyboard, and
; has a list of ADB commands for the light of Caps Lock. KCAP 6 and KCAP 7 are pictures of the
; keyboards of this machine, for the desk accessory Key Caps. KCAP 6 is the keyboard of the United
; States, and KCAP 7 is the ISO keyboard.
;
; RomOverRide in RMGR.s lets the System remove a resource of the ROM. System 6.0.8 removes
; KCHR 0.

        DC.L      $C0000598,$000000B4           ; header of a heap block: its length with this header, then the relative handle
        ; Resource 'KCHR' 0, the keyboard layout of the United States. KeyTrans uses it to convert a
        ; key code to a character. KbdInstall gives its address to each keyboard.
        ; Its parts are a table number for each combination of modifier keys, 8 tables of characters,
        ; and a list of dead keys.
        ; In the comments, "a: a ring" means that the key with the letter a gives the character "a
        ; with a ring". The codes from $D9 to $FF have characters of the larger, later character
        ; set, for example capital letters with accents. Tables 3 to 6 and the dead keys give them.
        ; Doc: Inside Macintosh: Text, "Keyboard-Layout Resource", "The Standard Roman Character
        ;      Set". Apple: OS/Keyboard/Kbd.r:105-602. That version is newer: its tables of the
        ;      modifier keys select table 6 in place of 5 for Caps Lock, Option and Command.
        ;      For Caps Lock and Command they select table 0 in place of 2.
        DC.W      0                             ; version
        ; The table number for each combination of modifier keys. The index is the high byte of the
        ; modifiers: bit 0 = Command, bit 1 = Shift, bit 2 = Caps Lock, bit 3 = Option, bit 4 =
        ; Control, bit 5 = right Shift, bit 6 = right Option, bit 7 = right Control. A row has the
        ; 16 combinations of the first 4 keys: Command adds 1 to the column, Shift 2, Caps Lock 4
        ; and Option 8. The comment to the right of a row gives the other keys.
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
        DC.B      $FA,$A9,$BD,$C5               ; h: dot, g: copyright, z: Omega, x: almost equal
        DC.B      $8D,$C3,$00,$BA               ; c: c cedilla, v: root, key $0A: none, b: integral
        DC.B      $CF,$B7,$00,$A8               ; q: oe, w: sum, e: dead key, r: registered
        DC.B      $B4,$A0,$C1,$AA               ; y: yen, t: dagger, 1: inverted !, 2: trademark
        DC.B      $A3,$A2,$A4,$B0               ; 3: pound, 4: cent, 6: section, 5: infinity
        DC.B      $AD,$BB,$A6,$D0               ; =: not equal, 9: a ordinal, 7: paragraph, -: en dash
        DC.B      $A5,$BC,$D4,$BF               ; 8: bullet, 0: o ordinal, ]: left quote, o: o slash
        DC.B      $00,$D2,$00,$B9               ; u: dead key, [: left double quote, i: dead key, p: pi
        DC.B      $0D,$C2,$C6,$BE               ; return, l: not, j: delta, ': ae
        DC.B      $FB,$C9,$C7,$B2               ; k: ring, ;: ellipsis, \: <<, ,: less or equal
        DC.B      $D6,$00,$B5,$B3               ; /: divide, n: dead key, m: mu, .: greater or equal
        DC.B      $09,$CA,$00                   ; tab, space: no-break space, `: dead key
        DC.B      $08,$03,$1B,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; from here on the same as table 0
        DC.B      $00,$2E,$1D,$2A,$00,$2B,$1C,$1B,$1F,$00,$00,$2F,$03,$1E,$2D,$00 ; keys $40-$4F: . right * + left Clear down / Enter up -
        DC.B      $00,$3D,$30,$31,$32,$33,$34,$35,$36,$37,$00,$38,$39,$00,$00,$00 ; keys $50-$5F, the keypad: = 0 1 2 3 4 5 6 7 8 9
        DC.B      $10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10 ; keys $60-$6F, function keys: all give $10
        DC.B      $10,$10,$05,$01,$0B,$7F,$10,$04,$10,$0C,$10,$1C,$1D,$1F,$1E,$00 ; keys $70-$7F: Help, Home, page up, Del, End, page down, arrows

        ; Table 4: Option and Shift.
        DC.B      $81,$EA,$EB,$EC               ; a: A ring, s: I acute, d: I circumflex, f: I umlaut
        DC.B      $EE,$FD,$FC,$FE               ; h: O acute, g: double acute, z: cedilla, x: ogonek
        DC.B      $82,$D7,$00,$F5               ; c: C cedilla, v: lozenge, key $0A: none, b: i without dot
        DC.B      $CE,$E3,$E4,$E5               ; q: OE, w: low double quote, e: per mille, r: A circumflex
        DC.B      $E7,$E6,$DA,$DB               ; y: A acute, t: E circumflex, 1: fraction bar, 2: currency
        DC.B      $DC,$DD,$DF,$DE               ; 3: <, 4: >, 6: fl, 5: fi
        DC.B      $B1,$E1,$E0,$D1               ; =: plus-minus, 9: middle dot, 7: double dagger, -: em dash
        DC.B      $A1,$E2,$D5,$AF               ; 8: degree, 0: low quote, ]: right quote, o: O slash
        DC.B      $E8,$D3,$E9,$B8               ; u: E umlaut, [: right double quote, i: E grave, p: product
        DC.B      $0D,$F1,$EF,$AE               ; return, l: O grave, j: O circumflex, ': AE
        DC.B      $F0,$F2,$C8,$F8               ; k: apple, ;: U acute, \: >>, ,: macron
        DC.B      $C0,$F6,$F7,$F9               ; /: inverted ?, n: circumflex, m: tilde, .: breve
        DC.B      $09,$CA,$FF                   ; tab, space: no-break space, `: hacek
        DC.B      $08,$03,$1B,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; from here on the same as table 1
        DC.B      $00,$2E,$2A,$2A,$00,$2B,$2B,$1B,$3D,$00,$00,$2F,$03,$2F,$2D,$00 ; keys $40-$4F: . * * + + Clear = / Enter / -
        DC.B      $00,$3D,$30,$31,$32,$33,$34,$35,$36,$37,$00,$38,$39,$00,$00,$00 ; keys $50-$5F, the keypad: = 0 1 2 3 4 5 6 7 8 9
        DC.B      $10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10 ; keys $60-$6F, function keys: all give $10
        DC.B      $10,$10,$05,$01,$0B,$7F,$10,$04,$10,$0C,$10,$1C,$1D,$1F,$1E,$00 ; keys $70-$7F: Help, Home, page up, Del, End, page down, arrows

        ; Table 5: Option and Caps Lock.
        DC.B      $81,$EA,$EB,$EC               ; a: A ring, s: I acute, d: I circumflex, f: I umlaut
        DC.B      $EE,$FD,$FC,$FE               ; h: O acute, g: double acute, z: cedilla, x: ogonek
        DC.B      $82,$D7,$00,$F5               ; c: C cedilla, v: lozenge, key $0A: none, b: i without dot
        DC.B      $CE,$E3,$E4,$E5               ; q: OE, w: low double quote, e: per mille, r: A circumflex
        DC.B      $E7,$E6,$C1,$AA               ; y: A acute, t: E circumflex, 1: inverted !, 2: trademark
        DC.B      $A3,$A2,$A4,$B0               ; 3: pound, 4: cent, 6: section, 5: infinity
        DC.B      $AD,$BB,$A6,$D0               ; =: not equal, 9: a ordinal, 7: paragraph, -: en dash
        DC.B      $A5,$BC,$D4,$AF               ; 8: bullet, 0: o ordinal, ]: left quote, o: O slash
        DC.B      $E8,$D2,$E9,$B8               ; u: E umlaut, [: left double quote, i: E grave, p: product
        DC.B      $0D,$F1,$EF,$AE               ; return, l: O grave, j: O circumflex, ': AE
        DC.B      $F0,$C9,$C7,$B2               ; k: apple, ;: ellipsis, \: <<, ,: less or equal
        DC.B      $D6,$F6,$F7,$B3               ; /: divide, n: circumflex, m: tilde, .: greater or equal
        DC.B      $09,$CA,$60                   ; tab, space: no-break space, `: `
        DC.B      $08,$03,$1B,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; from here on the same as table 0
        DC.B      $00,$2E,$1D,$2A,$00,$2B,$1C,$1B,$1F,$00,$00,$2F,$03,$1E,$2D,$00 ; keys $40-$4F: . right * + left Clear down / Enter up -
        DC.B      $00,$3D,$30,$31,$32,$33,$34,$35,$36,$37,$00,$38,$39,$00,$00,$00 ; keys $50-$5F, the keypad: = 0 1 2 3 4 5 6 7 8 9
        DC.B      $10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10 ; keys $60-$6F, function keys: all give $10
        DC.B      $10,$10,$05,$01,$0B,$7F,$10,$04,$10,$0C,$10,$1C,$1D,$1F,$1E,$00 ; keys $70-$7F: Help, Home, page up, Del, End, page down, arrows

        ; Table 6: Option and Command.
        DC.B      $8C,$A7,$B6,$C4               ; a: a ring, s: sharp s, d: partial d, f: florin
        DC.B      $FA,$A9,$BD,$C5               ; h: dot, g: copyright, z: Omega, x: almost equal
        DC.B      $8D,$C3,$00,$BA               ; c: c cedilla, v: root, key $0A: none, b: integral
        DC.B      $CF,$B7,$AB,$A8               ; q: oe, w: sum, e: acute, r: registered
        DC.B      $B4,$A0,$C1,$AA               ; y: yen, t: dagger, 1: inverted !, 2: trademark
        DC.B      $A3,$A2,$A4,$B0               ; 3: pound, 4: cent, 6: section, 5: infinity
        DC.B      $AD,$BB,$A6,$D0               ; =: not equal, 9: a ordinal, 7: paragraph, -: en dash
        DC.B      $A5,$BC,$D4,$BF               ; 8: bullet, 0: o ordinal, ]: left quote, o: o slash
        DC.B      $AC,$D2,$5E,$B9               ; u: umlaut, [: left double quote, i: ^, p: pi
        DC.B      $0D,$C2,$C6,$BE               ; return, l: not, j: delta, ': ae
        DC.B      $FB,$C9,$C7,$B2               ; k: ring, ;: ellipsis, \: <<, ,: less or equal
        DC.B      $D6,$7E,$B5,$B3               ; /: divide, n: ~, m: mu, .: greater or equal
        DC.B      $09,$CA,$60                   ; tab, space: no-break space, `: `
        DC.B      $08,$03,$1B,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; from here on the same as table 0
        DC.B      $00,$2E,$1D,$2A,$00,$2B,$1C,$1B,$1F,$00,$00,$2F,$03,$1E,$2D,$00 ; keys $40-$4F: . right * + left Clear down / Enter up -
        DC.B      $00,$3D,$30,$31,$32,$33,$34,$35,$36,$37,$00,$38,$39,$00,$00,$00 ; keys $50-$5F, the keypad: = 0 1 2 3 4 5 6 7 8 9
        DC.B      $10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10 ; keys $60-$6F, function keys: all give $10
        DC.B      $10,$10,$05,$01,$0B,$7F,$10,$04,$10,$0C,$10,$1C,$1D,$1F,$1E,$00 ; keys $70-$7F: Help, Home, page up, Del, End, page down, arrows

        ; Table 7: Control. A letter gives its code less $60. The key $0A has no character in the
        ; other tables, but gives 0 ($30) here.
        DC.B      $01,$13,$04,$06,$08,$07,$1A,$18,$03,$16,$30,$02,$11,$17,$05,$12 ; keys $00-$0F
        DC.B      $19,$14,$31,$32,$33,$34,$36,$35,$3D,$39,$37,$1F,$38,$30,$1D,$0F ; keys $10-$1F
        DC.B      $15,$1B,$09,$10,$0D,$0C,$0A,$27,$0B,$3B,$1C,$2C,$2F,$0E,$0D,$2E ; keys $20-$2F, $24 = Return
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
        DC.W      11                            ; the number of pairs
        DC.B      ' ',$AB,'A',$E7,'E',$83,'I',$EA ; the accent, A acute, E acute, I acute
        DC.B      'O',$EE,'U',$F2,'a',$87,'e',$8E ; O acute, U acute, a acute, e acute
        DC.B      'i',$92,'o',$97,'u',$9C       ; i acute, o acute, u acute
        DC.W      $00AB                         ; the accent
        DC.B      3,$32                         ; the keys Option and `: grave accent
        DC.W      11                            ; the number of pairs
        DC.B      ' ',$60,'A',$CB,'E',$E9,'I',$ED ; the accent, A grave, E grave, I grave
        DC.B      'O',$F1,'U',$F4,'a',$88,'e',$8F ; O grave, U grave, a grave, e grave
        DC.B      'i',$93,'o',$98,'u',$9D       ; i grave, o grave, u grave
        DC.W      $0060                         ; the accent
        DC.B      3,$22                         ; the keys Option and i: circumflex
        DC.W      11                            ; the number of pairs
        DC.B      ' ',$5E,'A',$E5,'E',$E6,'I',$EB ; the accent, A circumflex, E circumflex, I circumflex
        DC.B      'O',$EF,'U',$F3,'a',$89,'e',$90 ; O circumflex, U circumflex, a circumflex, e circumflex
        DC.B      'i',$94,'o',$99,'u',$9E       ; i circumflex, o circumflex, u circumflex
        DC.W      $005E                         ; the accent
        DC.B      3,$20                         ; the keys Option and u: umlaut
        DC.W      13                            ; the number of pairs
        DC.B      ' ',$AC,'A',$80,'E',$E8,'I',$EC ; the accent, A umlaut, E umlaut, I umlaut
        DC.B      'O',$85,'U',$86,'Y',$D9,'a',$8A ; O umlaut, U umlaut, Y umlaut, a umlaut
        DC.B      'e',$91,'i',$95,'o',$9A,'u',$9F ; e umlaut, i umlaut, o umlaut, u umlaut
        DC.B      'y',$D8                       ; y umlaut
        DC.W      $00AC                         ; the accent
        DC.B      3,$2D                         ; the keys Option and n: tilde
        DC.W      7                             ; the number of pairs
        DC.B      ' ',$7E,'A',$CC,'N',$84,'O',$CD ; the accent, A tilde, N tilde, O tilde
        DC.B      'a',$8B,'n',$96,'o',$9B       ; a tilde, n tilde, o tilde
        DC.W      $007E                         ; the accent
        DC.W      0                             ; makes the length a multiple of 4
