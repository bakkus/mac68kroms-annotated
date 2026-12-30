; FontManager.s
; Font Manager
; $00B280-$00B690

; The Font Manager chooses a font for a family, a size, a style and a
; device, and fills an FMOutput record. It does not draw. QuickDraw
; reaches it through JSwapFont, which InitFonts points at SwapFont.
;
; An FMInput is 16 bytes. fmInFamily 0 is the system font and 1 means
; ApFontID, copied from SPFont. fmInSize 0 means FMDefaultSize, which
; InitFonts sets to 12. fmInFace holds the style bits, from bold in
; bit 0 through extend in bit 6. fmInNeedBits selects an FWID ahead of
; a FONT when it is 0. fmInDevice 0 is the screen. Its high byte is a
; driver refNum, and the driver is called with csCode 8. fmInNumer and
; fmInDenom are points, vertical then horizontal.
;
; The answer is FOutRec. FOutFontHandle is the font. The bytes from
; FOutBold through FOutExtra are the styles, and FOutAscent begins the
; four metric bytes: ascent, descent, widMax and leading. FOutNumer
; and FOutDenom are the scale QuickDraw still applies. A resource id
; is the family times 128 plus a size of 7 bits.
;
; The search tries that size, then twice the size when it is below 64,
; then half the size when it is even, then every other size of the
; family. If none exists, the family becomes ApFontID and the search
; runs again. CurFMInput remembers the last request. The byte at
; $0986 records whether the last lookup was an FWID or a FONT, and
; that byte is what the cache compares with fmInNeedBits.
;
; Doc:   Inside Macintosh Vol I, The Font Manager
; Apple: Toolbox/FontMgr/FontMgr.a


;---------------------------------------------------------------------------------------------------
; InitFonts                                                                                 $00B280
;
; Trap $A8FE. Clears the scale flag, copies SPFont to ApFontID, and
; plants the default size 12. The word at $0986 holds both: the high
; byte is the FWID flag and the low byte is FMDefaultSize. The default
; table is copied to FMDotsPerInch. FONT 12 is remembered in RomFont0.
; CurFMFamily is set to $FFFF so the first SwapFont misses the cache.
; JSwapFont receives SwapFont, which is where FMSwapFont jumps.
;
; In:    none
; Out:   the Font Manager globals, as above
; Uses:  D0, A0, A1. D3 is restored
; Doc:   Inside Macintosh Vol I, The Font Manager, InitFonts
; Apple: Toolbox/FontMgr/FontMgr.a
;---------------------------------------------------------------------------------------------------
InitFonts:
        MOVE.L    D3,-(SP)
        MOVEQ     #-1,D0
        MOVE.W    D0,CurFMFamily                ; family $FFFF, so the cache misses
        BSR.W     FM_INSTALL_DEFAULTS
        CLR.W     CurFMDevice
        CLR.B     FScaleDisable
        MOVE.W    SPFont,ApFontID
        MOVEQ     #12,D3
        MOVE.W    D3,($0986).W                  ; high byte 0, FMDefaultSize 12
        BSR.W     SWAPFONT_CONT_27              ; FONT 12
        MOVE.L    A0,RomFont0                   ; Chicago 12, for a failed load
        MOVE.L    (SP)+,D3
        LEA       SwapFont(PC),A0
        MOVE.L    A0,JSwapFont
        RTS
; Same family and size. NeedBits differs from the flag in the cache.
SWAPFONT_RETRY:
        TST.B     fmInNeedBits(A3)
        BEQ.S     SWAPFONT_CONT                 ; 0: the rest of the record can still match
SWAPFONT_OK:
        BRA.W     FM_SWAPFONT_MID
;---------------------------------------------------------------------------------------------------
; SwapFont                                                                                  $00B2BE
;
; The routine InitFonts stores in JSwapFont. FMSwapFont and QuickDraw
; both arrive here. The FMOutPtr result is the address of FOutRec.
; FOutError is cleared and this file never stores another value.
;
; CurFMInput is the last FMInput, except its needBits byte, which is
; the flag from the last FM_FINDFONT: 0 for an FWID and $FF for a FONT.
; A call that matches family, size, device, numer and denom reuses the
; font. NeedBits is allowed to differ when the new one is 0. A face
; that differs rebuilds the style bytes and leaves the font handle.
; Anything else searches again.
;
; The style bits run from bold in bit 0 through extend in bit 6. Each
; set bit consumes one triple from FMStyleTab. Underline also copies
; the three bytes after the triples to FOutULOffset. A device whose
; high byte is not 0 is passed to that driver with _Control, csCode 8,
; before the new FMInput is saved. The parameter block points csParam
; at the FMInput.
;
; A font whose master pointer is nil is loaded. ResErr then selects
; RomFont0.
;
; In:    4(SP).L  the FMInput
;        8(SP).L  the FMOutPtr result
; Out:   FOutRec describes the font. The FMInput is removed
; Uses:  D0-D2, A0, A1. A3 is restored, and so are D3-D7
; Doc:   Inside Macintosh Vol I, The Font Manager, FMSwapFont
; Apple: Toolbox/FontMgr/FontMgr.a
;---------------------------------------------------------------------------------------------------
SwapFont:
        LEA       FOutRec,A0
        MOVE.L    A0,8(SP)                      ; FMOutPtr, the result at 8(SP)
        MOVE.L    A3,-(SP)
        MOVEA.L   8(SP),A3                      ; FMInput, the caller's 4(SP)
        CLR.W     FOutError
        MOVEA.L   A3,A0
        LEA       CurFMInput,A1
        CMPM.L    (A0)+,(A1)+                   ; family and size
        BNE.S     SWAPFONT_OK
        MOVE.B    (A0)+,D0                      ; the requested face
        MOVE.B    (A1)+,D1                      ; the cached face
        CMPM.B    (A0)+,(A1)+                   ; needBits against the FWID flag
        BNE.S     SWAPFONT_RETRY
SWAPFONT_CONT:
        CMPM.W    (A0)+,(A1)+                   ; device
        BNE.S     SWAPFONT_OK
        CMPM.L    (A0)+,(A1)+                   ; numer
        BNE.S     SWAPFONT_OK
        CMPM.L    (A0)+,(A1)+                   ; denom
        BNE.S     SWAPFONT_OK
        CMP.B     D1,D0
        BNE.S     FM_SAVEREGS_TAIL              ; only the face differs
FM_LOADFONTRES:
        MOVEA.L   FOutFontHandle,A0
        TST.L     (A0)
        BNE.S     FM_EPILOGUE                   ; the font is already in memory
        MOVE.L    A0,-(SP)
        _LoadResource
        TST.W     ResErr
        BEQ.S     FM_EPILOGUE
        MOVE.L    RomFont0,FOutFontHandle       ; LoadResource failed
FM_EPILOGUE:
        MOVEA.L   (SP)+,A3
        MOVE.L    (SP)+,(SP)                    ; drop the FMInput
        RTS
FM_SAVEREGS_TAIL:
        MOVEM.L   D3-D7,-(SP)
FM_APPLY_STYLE:
        LEA       FOutBold,A0
        CLR.L     (A0)+
        CLR.W     (A0)+
        CLR.B     (A0)+                         ; through FOutExtra
        MOVE.B    fmInFace(A3),D1
        BEQ.S     FM_SWAPFONT_NOCTL             ; no style bits
        MOVEQ     #0,D2
        LEA       FMStyleTab,A1
        MOVEQ     #6,D0                         ; seven style bits, low bit first
        LEA       FOutBold,A0
SWAPFONT_LOOP:
        MOVE.B    (A1)+,D2                      ; offset from FOutBold
        MOVE.B    (A1)+,D3
        MOVE.B    (A1)+,D4                      ; added to FOutExtra
        LSR.W     #1,D1
        BCC.S     SWAPFONT_SKIP
        ADD.B     D3,0(A0,D2.W)
        ADD.B     D4,FOutExtra
SWAPFONT_SKIP:
        DBF       D0,SWAPFONT_LOOP
        BTST.B    #2,fmInFace(A3)               ; underline
        BEQ.S     FM_SWAPFONT_NOCTL
        LEA       FOutULOffset,A0
        MOVE.B    (A1)+,(A0)+
        MOVE.B    (A1)+,(A0)+
        MOVE.B    (A1)+,(A0)+                   ; offset, shadow and thickness
FM_SWAPFONT_NOCTL:
        MOVEQ     #-1,D0
        MOVE.B    fmInDevice(A3),D0             ; high byte, sign-extended
        BEQ.S     FM_COPY_INPUT                 ; high byte 0: the screen
        MOVEQ     #50,D1
        SUBA.L    D1,SP                         ; 50 bytes for the parameter block
        MOVEA.L   SP,A0
        MOVE.W    D0,ioRefNum(A0)
        MOVE.W    #8,csCode(A0)
        MOVE.L    A3,csParam(A0)                ; the FMInput
        MOVE.W    fmInDevice(A3),csParam+4(A0)  ; the device word
        _Control
        ADDA.L    D1,SP
FM_COPY_INPUT:
        MOVEA.L   A3,A0
        LEA       CurFMInput,A1
        MOVE.L    (A0)+,(A1)+                   ; copy all 16 bytes of FMInput
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.B    ($0986).W,CurFMInput+fmInNeedBits  ; 0 an FWID, $FF a FONT
        MOVEM.L   (SP)+,D3-D7
        BRA.W     FM_LOADFONTRES
; The cache missed.
FM_SWAPFONT_MID:
        MOVEM.L   D3-D7,-(SP)
        MOVE.W    fmInDevice(A3),D0
        CMP.W     CurFMDevice,D0
        BEQ.S     FM_LOAD_METRICS               ; same device: the table is already set
        BSR.W     SWAPFONT_CONT_39
FM_LOAD_METRICS:
        BSR.S     SWAPFONT_CONT_27_CONT_3
        MOVEA.L   FOutFontHandle,A0
        MOVE.L    A0,-(SP)
        _LoadResource
        MOVEA.L   (A0),A0                       ; the font. ResErr is not tested
        LEA       FOutAscent,A1
        MOVE.B    fAscent+1(A0),(A1)+
        MOVE.B    fDescent+1(A0),(A1)+
        MOVE.B    fWidMax+1(A0),(A1)+
        MOVE.B    fLeading+1(A0),(A1)           ; low bytes of those words
        BRA.W     FM_APPLY_STYLE
;---------------------------------------------------------------------------------------------------
; FM_GET_SIZE                                                                               $00B3D0
;
; The requested size. A word of 0 uses FMDefaultSize, and only the low
; byte of D5 is written in that case.
;
; In:    A3  the FMInput
; Out:   D5.W  the size
; Uses:  D5
;---------------------------------------------------------------------------------------------------
FM_GET_SIZE:
        MOVE.W    fmInSize(A3),D5
        BNE.S     FM_GET_SIZE_RTS
        MOVE.B    FMDefaultSize,D5              ; the low byte. The high byte stays
FM_GET_SIZE_RTS:
        RTS
;---------------------------------------------------------------------------------------------------
; FM_FINDFONT                                                                               $00B3DC
;
; Looks up the resource id in D3. When fmInNeedBits is 0, an FWID of
; that id is taken if it exists, and the byte at $0986 stays 0. Any
; other case looks up a FONT and sets the byte to $FF. ResLoad is not
; changed here, so the caller's value decides whether the data loads.
;
; In:    D3.W  the resource id
;        A3    the FMInput
; Out:   A0 and D0  the handle, or nil. The flag byte at $0986
; Uses:  D0, A0, A1
;---------------------------------------------------------------------------------------------------
FM_FINDFONT:
        TST.B     fmInNeedBits(A3)
        BNE.S     SWAPFONT_CONT_27              ; nonzero: do not look for an FWID
        SUBQ.W    #4,SP
        CLR.B     ($0986).W                     ; 0 marks an FWID
        MOVE.L    #$46574944,-(SP)              ; 'FWID'
        MOVE.W    D3,-(SP)
        _GetResource
        MOVE.L    (SP)+,D0
        BNE.S     SWAPFONT_CONT_27_CONT
SWAPFONT_CONT_27:
        SUBQ.W    #4,SP
        MOVE.L    #$464F4E54,-(SP)              ; 'FONT'
        MOVE.W    D3,-(SP)
        _GetResource
        ST.B      ($0986).W                     ; $FF marks a FONT
        MOVE.L    (SP)+,D0
SWAPFONT_CONT_27_CONT:
        MOVEA.L   D0,A0
        RTS
;---------------------------------------------------------------------------------------------------
; SWAPFONT_CONT_27_CONT_2                                                                   $00B40C
;
; Replaces the size in the resource id and keeps the family.
;
; In:    D3.W  the old id
;        D0.W  the new size, in the low 7 bits
; Out:   D3.W  the new id
; Uses:  D3
;---------------------------------------------------------------------------------------------------
SWAPFONT_CONT_27_CONT_2:
        ANDI.W    #$FF80,D3                     ; keep the family
        OR.W      D0,D3                         ; install this size
        RTS
;---------------------------------------------------------------------------------------------------
; SWAPFONT_CONT_27_CONT_3                                                                   $00B414
;
; Chooses the FONT and the scale QuickDraw still has to apply. Family
; 1 is replaced by ApFontID. The lookup size is the request, or
; FMDefaultSize, times numer.h/denom.h, times FMDotsPerInch+h/80,
; rounded, and then cut to 7 bits. The id is the family times 128
; plus that size.
;
; A miss below size 64 tries twice the size. A miss on an even size
; tries half. A miss then walks the other sizes of the family, first
; upward and then downward. When the size passes 0 the second time,
; the family becomes ApFontID and the search starts over.
;
; A hit stores the handle in FOutFontHandle. Both words of FOutDenom
; become $0100. Each word of FOutNumer is the caller's scale on that
; axis, times the resolution over 80, times the requested size over
; the size that was found. The Fixed is shifted right 8 and rounded
; to a multiple of 16. FScaleDisable stores $0100 over FOutNumer, so
; the scale QuickDraw sees is 1.
;
; In:    A3  the FMInput
; Out:   FOutFontHandle, FOutNumer, FOutDenom. D6 holds requested/found
; Uses:  D0, D3-D7, A0, A1
;---------------------------------------------------------------------------------------------------
SWAPFONT_CONT_27_CONT_3:
        BSR.S     FM_GET_SIZE
        MOVE.W    (A3),D3                       ; fmInFamily
        CMPI.W    #1,D3                         ; family 1 is the application font
        BNE.S     SWAPFONT_CONT_27_NO
SWAPFONT_CONT_27_CONT_4:
        MOVE.W    ApFontID,D3
SWAPFONT_CONT_27_NO:
        SUBA.W    #$000E,SP                     ; space for the scale and the size
        MOVE.W    FMDotsPerInch+h,-(SP)
        MOVE.W    #$0050,-(SP)                  ; 80, the screen
        _FixRatio
        SUBQ.W    #4,SP
        MOVE.W    fmInNumer+h(A3),-(SP)
        MOVE.W    fmInDenom+h(A3),-(SP)
        _FixRatio
        _FixMul
        CLR.W     -(SP)                         ; fraction 0, integer in the next word
        MOVE.W    fmInSize(A3),-(SP)
        BNE.S     SWAPFONT_CONT_27_NO_2
        MOVE.B    FMDefaultSize,1(SP)           ; a size of 0
SWAPFONT_CONT_27_NO_2:
        _FixMul
        _FixRound
        MOVE.W    (SP)+,D0                      ; the rounded size
        ANDI.W    #$007F,D0                     ; 7 bits
        ASL.W     #7,D3                         ; family * 128 + size
        OR.W      D0,D3
        MOVE.W    D0,D7
        BSR.W     FM_FINDFONT
        BNE.S     SWAPFONT_CONT_27_CONT_8       ; found
        MOVE.W    D3,D4                         ; the id, kept while the size changes
        MOVE.W    D7,D0                         ; the size that missed
        CMPI.W    #$0040,D0
        BGE.S     SWAPFONT_CONT_27_CONT_5       ; 64 and above are not doubled
        ADD.W     D0,D0                         ; twice the size
        BSR.S     SWAPFONT_CONT_27_CONT_2
        BSR.W     FM_FINDFONT
        BNE.S     SWAPFONT_CONT_27_CONT_8
SWAPFONT_CONT_27_CONT_5:
        MOVE.W    D7,D0
        LSR.W     #1,D0                         ; half the size
        BCS.S     SWAPFONT_CONT_27_CONT_6       ; odd: there is no integer half
        BSR.S     SWAPFONT_CONT_27_CONT_2
        BSR.W     FM_FINDFONT
        BNE.S     SWAPFONT_CONT_27_CONT_8
SWAPFONT_CONT_27_CONT_6:
        MOVE.W    D4,D3
        MOVEQ     #1,D6
SWAPFONT_CONT_27_CONT_7:
        ADD.W     D6,D3                         ; the next size. 0 ends this direction
        ANDI.W    #$007F,D3
        BEQ.S     SWAPFONT_CONT_27_CONT_11
        MOVE.W    D4,D0
        ANDI.W    #$FF80,D0
        OR.W      D0,D3
        BSR.W     FM_FINDFONT
        BEQ.S     SWAPFONT_CONT_27_CONT_7
SWAPFONT_CONT_27_CONT_8:
        MOVE.L    A0,FOutFontHandle             ; the font
        BSR.W     FM_GET_SIZE                   ; the size the caller asked for
        SUBQ.W    #4,SP
        MOVE.W    D5,-(SP)
        MOVE.W    D3,-(SP)                      ; the size that was found
        ANDI.W    #$007F,(SP)                   ; in the low 7 bits
        _FixRatio                               ; requested / found
        MOVE.L    (SP)+,D6
        MOVEQ     #0,D5                         ; vertical
        BSR.S     SWAPFONT_CONT_27_CONT_9
        MOVEQ     #2,D5                         ; horizontal
SWAPFONT_CONT_27_CONT_9:
        SUBA.W    #$000C,SP                     ; space for the ratios and the products
        MOVE.W    fmInNumer(A3,D5.W),-(SP)
        MOVE.W    fmInDenom(A3,D5.W),-(SP)
        _FixRatio
        SUBQ.W    #4,SP
        LEA       FMDotsPerInch,A0
        MOVE.W    0(A0,D5.W),-(SP)              ; this axis, 80 by default
        MOVE.W    #$0050,-(SP)                  ; 80
        _FixRatio
        _FixMul
        MOVE.L    D6,-(SP)                      ; times requested / found
        _FixMul
        LEA       FOutNumer,A0
        MOVE.L    (SP)+,D0
        LSR.L     #$8,D0                        ; the Fixed, shifted to 8.8
        ADDQ.W    #8,D0
        ANDI.W    #$FFF0,D0                     ; nearest multiple of 16
        MOVE.W    D0,0(A0,D5.W)
        MOVE.W    #$0100,4(A0,D5.W)             ; FOutDenom for this axis
        TST.B     FScaleDisable
        BEQ.S     SWAPFONT_CONT_27_CONT_10
        MOVE.W    #$0100,0(A0,D5.W)             ; scaling off: numer = denom
SWAPFONT_CONT_27_CONT_10:
        RTS
SWAPFONT_CONT_27_CONT_11:
        NEG.W     D6                            ; the other direction
        BPL.W     SWAPFONT_CONT_27_CONT_4       ; both missed: family becomes ApFontID
        MOVE.W    D4,D3
        BRA.W     SWAPFONT_CONT_27_CONT_7
;---------------------------------------------------------------------------------------------------
; SWAPFONT_CONT_39                                                                          $00B510
;
; A device of 0 copies the default resolutions and the style table
; back. Any other device is a _Status call, csCode 8, to the driver
; in the high byte of fmInDevice. csParam points at FMDotsPerInch.
;
; In:    D0.W  the device word from the FMInput
;        A3    the FMInput
; Out:   FMDotsPerInch and FMStyleTab, when the driver or the default
;        copy writes them
; Uses:  D0, D1, A0, A1
;---------------------------------------------------------------------------------------------------
SWAPFONT_CONT_39:
        TST.W     D0
        BEQ.S     FM_INSTALL_DEFAULTS           ; device 0 restores the default table
        MOVEQ     #-1,D0
        MOVE.B    fmInDevice(A3),D0             ; the driver refNum
        MOVEQ     #50,D1
        SUBA.L    D1,SP
        LEA       ioRefNum(SP),A0
        MOVE.W    D0,(A0)+
        MOVE.W    #8,(A0)+                      ; csCode 8
        LEA       FMDotsPerInch,A1
        MOVE.L    A1,(A0)+                      ; csParam: resolutions and the style table
        MOVE.W    fmInDevice(A3),(A0)+
        MOVEA.L   SP,A0
        _Status
        ADDA.L    D1,SP
        RTS
;---------------------------------------------------------------------------------------------------
; FM_INSTALL_DEFAULTS                                                                       $00B53A
;
; Copies 28 bytes onto FMDotsPerInch. The first two words are 80 and
; 80. The other 24 are FMStyleTab.
;
; A triple is an offset from FOutBold, the byte added there, and the
; byte added to FOutExtra. The seven triples are bold (0, 1, 1),
; italic (1, 8, 1), underline (0, 0, 0), outline (5, 1, 1), shadow
; (5, 2, 2), condense (0, 0, -1) and extend (0, 0, 1). Offset 0 is
; FOutBold, offset 1 is the italic byte, and offset 5 is FOutShadow.
; The three bytes after the triples are the underline record, each 1.
; The words past these 28 bytes are not read.
;
; In:    none
; Out:   FMDotsPerInch and FMStyleTab
; Uses:  D0, A0, A1
;---------------------------------------------------------------------------------------------------
FM_INSTALL_DEFAULTS:
        LEA       FMDotsPerInch,A1
        LEA       FM_DEFAULTS_DATA(PC),A0
        MOVEQ     #28,D0                        ; 28 bytes: the two resolutions and FMStyleTab
        _BlockMove
        RTS
FM_DEFAULTS_DATA:
        DC.W      $0050,$0050,$0001,$0101,$0801,$0000,$0005,$0101  ; 80 and 80, then bold through the start of italic
        DC.W      $0502,$0200,$00FF,$0000,$0101,$0101,$0077,$7A3B
        DC.W      $C935,$3019,$80AF,$3018,$7A60,$1809,$0060,$3198
        DC.W      $0972,$7BBA,$49BF,$E09D,$0102,$20BF,$4088,$01F1
        DC.W      $FE02,$0A81,$BC04,$0703,$9A08,$040F
FM_DEFAULTS_DATA_CONT:
        DC.W      $8099,$1FC0,$3760,$B90F,$0403,$DF0F,$9808,$3760
        DC.W      $1FC1,$A804
FM_DEFAULTS_DATA_CONT_2:
        DC.W      $0F80,$0202,$9A01,$0487,$0800
;---------------------------------------------------------------------------------------------------
; GetFName                                                                                  $00B5B2
;
; Trap $A8FF. The family times 128, with a size of 0, is looked up as
; a FONT. Family 1 uses ApFontID. ResLoad is cleared so GetResource
; does not bring the data in, and restored to $FF on the way out.
; GetResInfo writes the name over the caller's string. Scratch8 is
; the dummy id and the dummy type. A missing FONT stores an empty
; string.
;
; In:    4(SP).L  theName
;        8(SP).W  the family
; Out:   the Pascal string. The arguments are removed
; Uses:  D0, A0, A1. D3 is restored
; Doc:   Inside Macintosh Vol I, The Font Manager, GetFontName
; Apple: Toolbox/FontMgr/FontMgr.a
;---------------------------------------------------------------------------------------------------
GetFName:
        MOVE.L    D3,-(SP)
        CLR.W     ResLoad                       ; also the byte at $A5F
        MOVE.W    $C(SP),D3                     ; the family. Saved D3 puts it at $C(SP)
        CMPI.W    #1,D3
        BNE.S     GETFNAME_CONT_2
        MOVE.W    ApFontID,D3                   ; family 1
GETFNAME_CONT_2:
        ASL.W     #7,D3                         ; family * 128, size 0
        BSR.W     SWAPFONT_CONT_27
        BEQ.S     GETFNAME_FOUND_2
        MOVE.L    A0,-(SP)
        PEA       Scratch8                      ; the id
        MOVE.L    (SP),-(SP)                    ; the type, the same scratch
        MOVE.L    $14(SP),-(SP)                 ; the caller's string, at 8(SP) under the saved D3
        _GetResInfo
GETFNAME_EXIT:
        ST.B      ResLoad
        MOVE.L    (SP)+,D3
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP                         ; theName and the family
        JMP       (A0)
GETFNAME_FOUND_2:
        MOVEA.L   8(SP),A0                      ; theName
        CLR.W     (A0)                          ; an empty string
        BRA.S     GETFNAME_EXIT
;---------------------------------------------------------------------------------------------------
; GetFNum                                                                                   $00B5F0
;
; Trap $A900. The name is looked up as a FONT. The family result is
; the resource id divided by 128. A missing name stores 0. ResLoad is
; cleared around the lookup and restored to $FF. The local string is
; $100 bytes; GetResInfo writes the resource name there and it is
; discarded.
;
; In:    8(A6).L   the family result
;        $C(A6).L  the name
; Out:   the family, or 0. The arguments are removed
; Uses:  D0, A0
; Doc:   Inside Macintosh Vol I, The Font Manager, GetFNum
; Apple: Toolbox/FontMgr/FontMgr.a
;---------------------------------------------------------------------------------------------------
GetFNum:
        LINK.W    A6,#-$10E
        CLR.W     ResLoad
        SUBQ.W    #4,SP
        MOVE.L    #$464F4E54,-(SP)              ; 'FONT'
        MOVE.L    $C(A6),-(SP)                  ; the name
        _GetNamedResource
        MOVE.L    (SP)+,D0
        BEQ.S     SWAPFONT_CONT_45_CONT_4
        MOVE.L    D0,-(SP)
        PEA       -4(A6)
        PEA       -8(A6)
        PEA       -$10E(A6)                     ; a Str255
        _GetResInfo
        MOVEA.L   8(A6),A0
        MOVE.W    -4(A6),D0                     ; the resource id
        LSR.W     #7,D0
        MOVE.W    D0,(A0)                       ; id / 128
SWAPFONT_CONT_45_CONT_3:
        ST.B      ResLoad
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP                         ; the name and the result pointer
        JMP       (A0)
SWAPFONT_CONT_45_CONT_4:
        MOVEA.L   8(A6),A0
        CLR.W     (A0)
        BRA.S     SWAPFONT_CONT_45_CONT_3
;---------------------------------------------------------------------------------------------------
; SetFontLock                                                                               $00B63A
;
; Trap $A903. The font is FOutFontHandle. A nonzero flag loads it and
; clears bit 6 of the master pointer, the purgeable bit. A zero flag
; sets that bit and calls _ReleaseResource.
;
; In:    4(SP).W  the flag. Its high byte is the value tested
; Out:   the flag is removed
; Uses:  A0, A1
; Doc:   Inside Macintosh Vol I, The Font Manager, SetFontLock
; Apple: Toolbox/FontMgr/FontMgr.a
;---------------------------------------------------------------------------------------------------
SetFontLock:
        MOVEA.L   FOutFontHandle,A1
        MOVE.L    A1,-(SP)
        TST.B     8(SP)                         ; the flag byte
        BNE.S     SWAPFONT_CONT_45_NO
        BSET.B    #6,(A1)                       ; purgeable
        _ReleaseResource
SWAPFONT_CONT_45_CONT_5:
        MOVEA.L   (SP)+,A0
        ADDQ.W    #2,SP                         ; drop the flag word
        JMP       (A0)
SWAPFONT_CONT_45_NO:
        _LoadResource
        BCLR.B    #6,(A1)                       ; clear purgeable
        BRA.S     SWAPFONT_CONT_45_CONT_5
;---------------------------------------------------------------------------------------------------
; RealFont                                                                                  $00B65A
;
; Trap $A902. True when a FONT exists for the family times 128 plus
; the size. The size is cut to 7 bits, and a result of 0 is false
; without a lookup. The boolean is the high byte of the result word.
; ResLoad is cleared around GetResource and restored to $FF.
;
; In:    4(SP).W  the size
;        6(SP).W  the family
;        8(SP).W  the boolean result
; Out:   the high byte is 1 when the FONT exists. The two words are removed
; Uses:  D0, D1, A0
; Doc:   Inside Macintosh Vol I, The Font Manager, RealFont
; Apple: Toolbox/FontMgr/FontMgr.a
;---------------------------------------------------------------------------------------------------
RealFont:
        CLR.W     8(SP)
        CLR.W     ResLoad
        MOVE.W    6(SP),D0
        ASL.W     #7,D0                         ; the family
        MOVE.W    4(SP),D1                      ; the size
        ANDI.W    #$007F,D1
        BEQ.S     SWAPFONT_CONT_45_CONT_6       ; a size of 0 is false
        OR.W      D1,D0
        SUBQ.W    #4,SP
        MOVE.L    #$464F4E54,-(SP)              ; 'FONT'
        MOVE.W    D0,-(SP)
        _GetResource
        TST.L     (SP)+
        BEQ.S     SWAPFONT_CONT_45_CONT_6
        ADDQ.B    #1,8(SP)                      ; true, in the high byte
SWAPFONT_CONT_45_CONT_6:
        ST.B      ResLoad
        MOVE.L    (SP)+,(SP)                    ; drop the family and the size
        RTS
