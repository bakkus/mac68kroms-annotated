; DSPTABLE.s
; The packed trap dispatch table (OS/DispTable.a)
; $026B6E-$027250
;
; This table gives the routine in the ROM for each A-trap. The header of the ROM has its offset at
; DISPOFF. At the start, InitDispatcher unpacks it to ToolTable and OSTable in RAM. The dispatcher
; uses only these 2 tables (DISPATCHER.s). Thus a patch can change an entry there. The packed
; table has 1,760 bytes, and the tables in RAM have 5,120 bytes.
;
; AN EXAMPLE. The comment at RESTOP describes the 4 forms of an entry. The routine of $A8FF,
; GetFontName, is at $01F124. The entry of the next trap is $EC. The low 7 bits are $6C, thus
; GetFNum is $6C * 2 = $D8 bytes after it, at $01F1FC. The next entry is $79,$F9. As a number of 15
; bits, $79F9 is negative. Thus FMSwapFont is $C0E bytes before GetFNum, at $01E5EE.
;
; TRAPS WITHOUT A ROUTINE. 531 Toolbox traps and 54 OS traps have the entry $80. InitDispatcher
; writes the address of BadTrap for them. 512 of the 531 are $AA00 to $ABFF. The Macintosh II uses
; many of these for color QuickDraw. The other 19 are below $AA00.
;
; VECTORS. Most entries from $A0AF to $A0FF are vectors for the File Manager, the Resource Manager
; and TextEdit. The entry in OSTable is at $0400 + 4 * number. For example, the entry of $A0C1 is
; also the variable JGetBlock ($0704). The Cache routines jump through this address without a trap,
; and a patch can replace the routine.

DSPTABLE:
DISPTABLE:
RESTOP:
        ; This table gives the routine in the ROM for each A-trap. The header of the ROM has its
        ; offset at DISPOFF. At the start, InitDispatcher unpacks it into ToolTable and OSTable in
        ; RAM, and a patch can change an entry there. The first 1024 entries are the Toolbox traps
        ; $A800 to $ABFF. The next 256 entries are the OS traps $A000 to $A0FF. Of the 1280 traps,
        ; 585 have no routine.
        ; An entry gives the address of the routine, usually as the distance from the routine of the
        ; last entry that has one. The first byte shows the type of the entry.
        ; $80: no routine.
        ; $81 to $FE: 1 byte. The low 7 bits * 2 are the distance, 2 to 252 bytes forward.
        ; $FF: 5 bytes. The next 4 bytes are the offset of the routine in the ROM.
        ; $00 to $7F: 2 bytes. They are a number of 15 bits with a sign, and the number * 2 is the
        ; distance.
        ; $00,$00: the end of the table.
        ; Most OS traps from $A0AF up are vectors: other routines of the ROM jump through their
        ; entries in OSTable.
        ; The Toolbox traps. No trap from $AA00 to $ABFF has a routine.
        DC.B      $80                           ; $A800 _SoundDispatch: no routine
        DC.B      $FF                           ; $A801 _SndDisposeChannel: SNDDISPOSECHANNEL
        DC.B      0,(SNDDISPOSECHANNEL-MYFIRSTPROC)>>16,(SNDDISPOSECHANNEL-MYFIRSTPROC)>>8&$FF,(SNDDISPOSECHANNEL-MYFIRSTPROC)&$FF
        DC.B      $7E,$BB                       ; $A802 _SndAddModifier: SNDADDMODIFIER
        DC.B      $7F,$81                       ; $A803 _SndDoCommand: SNDDOCOMMAND
        DC.B      $D0                           ; $A804 _SndDoImmediate: SNDDOIMMEDIATE
        DC.B      $01,$C4                       ; $A805 _SndPlay: SNDPLAY
        DC.B      $01,$1D                       ; $A806 _SndControl: SNDCONTROL
        DC.B      $7E,$15                       ; $A807 _SndNewChannel: SNDNEWCHANNEL
        DC.B      $0C,$6F                       ; $A808 _InitProcMenu: InitProcMenu
        DC.B      $09,$58                       ; $A809 _GetCVariant: GETCVARIANT
        DC.B      $72,$B6                       ; $A80A _GetWVariant: GETWVARIANT
        DC.B      $06,$5F                       ; $A80B _PopUpMenuSelect: POPUPMENUSELECT
        DC.B      $1A,$B6                       ; $A80C _RGetResource: RGETRESOURCE
        DC.B      $79,$DB                       ; $A80D _Count1Resources: Count1Resources
        DC.B      $95                           ; $A80E _Get1IxResource: Get1IndResource
        DC.B      $F3                           ; $A80F _Get1IxType: Get1IndType
        DC.B      $93                           ; $A810 _Unique1ID: Unique1ID
        DC.B      $FF                           ; $A811 _TESelView: TESelView
        DC.B      0,(TESelView-MYFIRSTPROC)>>16,(TESelView-MYFIRSTPROC)>>8&$FF,(TESelView-MYFIRSTPROC)&$FF
        DC.B      $7F,$BC                       ; $A812 _TEPinScroll: TEPinScroll
        DC.B      $00,$7F                       ; $A813 _TEAutoView: TEAutoView
        DC.B      $0F,$13                       ; $A814 _SetFractEnable: SetFractEnable
        DC.B      $FF                           ; $A815 _SCSIDispatch: SCSIMgr
        DC.B      0,(SCSIMgr-MYFIRSTPROC)>>16,(SCSIMgr-MYFIRSTPROC)>>8&$FF,(SCSIMgr-MYFIRSTPROC)&$FF
        DC.B      $FF                           ; $A816 _Pack8: Pack8
        DC.B      0,(Pack8-MYFIRSTPROC)>>16,(Pack8-MYFIRSTPROC)>>8&$FF,(Pack8-MYFIRSTPROC)&$FF
        DC.B      $31,$01                       ; $A817 _CopyMask: CopyMask
        DC.B      $FF                           ; $A818 _FixATan2: FixATan2
        DC.B      0,(FixATan2-MYFIRSTPROC)>>16,(FixATan2-MYFIRSTPROC)>>8&$FF,(FixATan2-MYFIRSTPROC)&$FF
        DC.B      $7D,$A7                       ; $A819 _XMunger: XMunger
        DC.B      $80,$80                       ; $A81A to $A81B: no routine
        DC.B      $7A,$11                       ; $A81C _Count1Types: Count1Types
        DC.B      $80,$80                       ; $A81D to $A81E: no routine
        DC.B      $D7                           ; $A81F _Get1Resource: Get1Resource
        DC.B      $A2                           ; $A820 _Get1NamedResource: Get1NamedResource
        DC.B      $05,$39                       ; $A821 _MaxSizeRsrc: MaxSizeRsrc
        DC.B      $80,$80,$80,$80               ; $A822 to $A825: no routine
        DC.B      $69,$C7                       ; $A826 _InsMenuItem: InsMenuItem
        DC.B      $08,$8A                       ; $A827 _HideDItem: HideDItem
        DC.B      $AF                           ; $A828 _ShowDItem: ShowDItem
        DC.B      $80,$80                       ; $A829 to $A82A: no routine
        DC.B      $FF                           ; $A82B _Pack9: Pack9
        DC.B      0,(Pack9-MYFIRSTPROC)>>16,(Pack9-MYFIRSTPROC)>>8&$FF,(Pack9-MYFIRSTPROC)&$FF
        DC.B      $81                           ; $A82C _Pack10: Pack10
        DC.B      $81                           ; $A82D _Pack11: Pack11
        DC.B      $81                           ; $A82E _Pack12: Pack12
        DC.B      $81                           ; $A82F _Pack13: Pack13
        DC.B      $81                           ; $A830 _Pack14: Pack14
        DC.B      $81                           ; $A831 _Pack15: Pack15
        DC.B      $80                           ; $A832: no routine
        DC.B      $FF                           ; $A833 _ScrnBitMap: ScrnBitMap
        DC.B      0,(ScrnBitMap-MYFIRSTPROC)>>16,(ScrnBitMap-MYFIRSTPROC)>>8&$FF,(ScrnBitMap-MYFIRSTPROC)&$FF
        DC.B      $44,$58                       ; $A834 _SetFScaleDisable: SetFScaleDisable
        DC.B      $8B                           ; $A835 _FontMetrics: FontMetrics
        DC.B      $01,$82                       ; $A836 _GetMaskTable: GetMaskTab
        DC.B      $04,$F4                       ; $A837 _MeasureText: MeasureText
        DC.B      $24,$6C                       ; $A838 _CalcMask: CalcMask
        DC.B      $7F,$FC                       ; $A839 _SeedFill: SeedFill
        DC.B      $FF                           ; $A83A _ZoomWindow: ZoomWindow
        DC.B      0,(ZoomWindow-MYFIRSTPROC)>>16,(ZoomWindow-MYFIRSTPROC)>>8&$FF,(ZoomWindow-MYFIRSTPROC)&$FF
        DC.B      $B7                           ; $A83B _TrackBox: TrackBox
        DC.B      $FF                           ; $A83C _TEGetOffset: TEGetOffset
        DC.B      0,(TEGetOffset-MYFIRSTPROC)>>16,(TEGetOffset-MYFIRSTPROC)>>8&$FF,(TEGetOffset-MYFIRSTPROC)&$FF
        DC.B      $76,$50                       ; $A83D _TEDispatch: TEDISPATCH
        DC.B      $7A,$9C                       ; $A83E _TEStyleNew: TEStylNew
        DC.B      $4C,$62                       ; $A83F _Long2Fix: Long2Fix
        DC.B      $7F,$F0                       ; $A840 _Fix2Long: Fix2Long
        DC.B      $92                           ; $A841 _Fix2Frac: Fix2Frac
        DC.B      $7F,$F0                       ; $A842 _Frac2Fix: Frac2Fix
        DC.B      $7F,$B4                       ; $A843 _Fix2X: Fix2X
        DC.B      $99                           ; $A844 _X2Fix: X2Fix
        DC.B      $7F,$EA                       ; $A845 _Frac2X: Frac2X
        DC.B      $99                           ; $A846 _X2Frac: X2Frac
        DC.B      $7F,$2E                       ; $A847 _FracCos: FracCos
        DC.B      $84                           ; $A848 _FracSin: FracSin
        DC.B      $7F,$AC                       ; $A849 _FracSqrt: FracSqrt
        DC.B      $7F,$6C                       ; $A84A _FracMul: FracMul
        DC.B      $E9                           ; $A84B _FracDiv: FracDiv
        DC.B      $80                           ; $A84C _UserDelay: no routine
        DC.B      $83                           ; $A84D _FixDiv: FixDiv
        DC.B      $66,$C9                       ; $A84E _GetItemCmd: GETITEMCMD
        DC.B      $82                           ; $A84F _SetItemCmd: SETITEMCMD
        DC.B      $FF                           ; $A850 _InitCursor: InitCursor
        DC.B      0,(InitCursor-MYFIRSTPROC)>>16,(InitCursor-MYFIRSTPROC)>>8&$FF,(InitCursor-MYFIRSTPROC)&$FF
        DC.B      $88                           ; $A851 _SetCursor: SetCursor
        DC.B      $8E                           ; $A852 _HideCursor: HideCursor
        DC.B      $83                           ; $A853 _ShowCursor: ShowCursor
        DC.B      $80                           ; $A854 _FontDispatch: no routine
        DC.B      $83                           ; $A855 _ShieldCursor: ShieldCursor
        DC.B      $98                           ; $A856 _ObscureCursor: ObscureCursor
        DC.B      $80                           ; $A857: no routine
        DC.B      $87                           ; $A858 _BitAnd: BitAnd
        DC.B      $84                           ; $A859 _BitXOr: BitXor
        DC.B      $7F,$F8                       ; $A85A _BitNot: BitNot
        DC.B      $8D                           ; $A85B _BitOr: BitOr
        DC.B      $84                           ; $A85C _BitShift: BitShift
        DC.B      $8B                           ; $A85D _BitTst: BitTst
        DC.B      $87                           ; $A85E _BitSet: BitSet
        DC.B      $85                           ; $A85F _BitClr: BitClr
        DC.B      $FF                           ; $A860 _WaitNextEvent: WAITNEXTEVENT
        DC.B      0,(WAITNEXTEVENT-MYFIRSTPROC)>>16,(WAITNEXTEVENT-MYFIRSTPROC)>>8&$FF,(WAITNEXTEVENT-MYFIRSTPROC)&$FF
        DC.B      $FF                           ; $A861 _Random: Random
        DC.B      0,(Random-MYFIRSTPROC)>>16,(Random-MYFIRSTPROC)>>8&$FF,(Random-MYFIRSTPROC)&$FF
        DC.B      $A9                           ; $A862 _ForeColor: ForeColor
        DC.B      $82                           ; $A863 _BackColor: BackColor
        DC.B      $87                           ; $A864 _ColorBit: ColorBit
        DC.B      $00,$EA                       ; $A865 _GetPixel: GetPixel
        DC.B      $9A                           ; $A866 _StuffHex: StuffHex
        DC.B      $FF                           ; $A867 _LongMul: LongMul
        DC.B      0,(LongMul-MYFIRSTPROC)>>16,(LongMul-MYFIRSTPROC)>>8&$FF,(LongMul-MYFIRSTPROC)&$FF
        DC.B      $9A                           ; $A868 _FixMul: FixMul
        DC.B      $00,$AD                       ; $A869 _FixRatio: FixRatio
        DC.B      $A1                           ; $A86A _HiWord: HiWord
        DC.B      $7F,$FC                       ; $A86B _LoWord: LoWord
        DC.B      $89                           ; $A86C _FixRound: FixRound
        DC.B      $FF                           ; $A86D _InitPort: InitPort
        DC.B      0,(InitPort-MYFIRSTPROC)>>16,(InitPort-MYFIRSTPROC)>>8&$FF,(InitPort-MYFIRSTPROC)&$FF
        DC.B      $7F,$91                       ; $A86E _InitGraf: InitGraf
        DC.B      $E3                           ; $A86F _OpenPort: OpenPort
        DC.B      $F5                           ; $A870 _LocalToGlobal: LocalToGlobal
        DC.B      $84                           ; $A871 _GlobalToLocal: GlobalToLocal
        DC.B      $B2                           ; $A872 _GrafDevice: GrafDevice
        DC.B      $7F,$F7                       ; $A873 _SetPort: SetPort
        DC.B      $84                           ; $A874 _GetPort: GetPort
        DC.B      $88                           ; $A875 _SetPBits: SetPortBits
        DC.B      $93                           ; $A876 _PortSize: PortSize
        DC.B      $90                           ; $A877 _MovePortTo: MovePortTo
        DC.B      $96                           ; $A878 _SetOrigin: SetOrigin
        DC.B      $A3                           ; $A879 _SetClip: SetClip
        DC.B      $86                           ; $A87A _GetClip: GetClip
        DC.B      $7F,$F1                       ; $A87B _ClipRect: ClipRect
        DC.B      $7F,$B9                       ; $A87C _BackPat: BackPat
        DC.B      $7F,$92                       ; $A87D _ClosePort: ClosePort
        DC.B      $C3                           ; $A87E _AddPt: AddPt
        DC.B      $84                           ; $A87F _SubPt: SubPt
        DC.B      $00,$87                       ; $A880 _SetPt: SetPt
        DC.B      $85                           ; $A881 _EqualPt: EqualPt
        DC.B      $86                           ; $A882 _StdText: StdText
        DC.B      $00,$DC                       ; $A883 _DrawChar: DrawChar
        DC.B      $A0                           ; $A884 _DrawString: DrawString
        DC.B      $89                           ; $A885 _DrawText: DrawText
        DC.B      $94                           ; $A886 _TextWidth: TextWidth
        DC.B      $7F,$D6                       ; $A887 _TextFont: TextFont
        DC.B      $7F,$E7                       ; $A888 _TextFace: TextFace
        DC.B      $9B                           ; $A889 _TextMode: TextMode
        DC.B      $82                           ; $A88A _TextSize: TextSize
        DC.B      $01,$11                       ; $A88B _GetFontInfo: GetFontInfo
        DC.B      $7F,$0D                       ; $A88C _StringWidth: StringWidth
        DC.B      $7F,$D2                       ; $A88D _CharWidth: CharWidth
        DC.B      $93                           ; $A88E _SpaceExtra: SpaceExtra
        DC.B      $80                           ; $A88F _OSDispatch: no routine
        DC.B      $05,$04                       ; $A890 _StdLine: StdLine
        DC.B      $C9                           ; $A891 _LineTo: LineTo
        DC.B      $8B                           ; $A892 _Line: Line
        DC.B      $8C                           ; $A893 _MoveTo: MoveTo
        DC.B      $86                           ; $A894 _Move: MOVE
        DC.B      $FF                           ; $A895 _ShutDown: SHUTDOWNDISP
        DC.B      0,(SHUTDOWNDISP-MYFIRSTPROC)>>16,(SHUTDOWNDISP-MYFIRSTPROC)>>8&$FF,(SHUTDOWNDISP-MYFIRSTPROC)&$FF
        DC.B      $FF                           ; $A896 _HidePen: HidePen
        DC.B      0,(HidePen-MYFIRSTPROC)>>16,(HidePen-MYFIRSTPROC)>>8&$FF,(HidePen-MYFIRSTPROC)&$FF
        DC.B      $82                           ; $A897 _ShowPen: ShowPen
        DC.B      $86                           ; $A898 _GetPenState: GetPenState
        DC.B      $82                           ; $A899 _SetPenState: SetPenState
        DC.B      $91                           ; $A89A _GetPen: GetPen
        DC.B      $88                           ; $A89B _PenSize: PenSize
        DC.B      $87                           ; $A89C _PenMode: PenMode
        DC.B      $83                           ; $A89D _PenPat: PenPat
        DC.B      $8A                           ; $A89E _PenNormal: PenNormal
        DC.B      $80                           ; $A89F _Unimplemented: no routine
        DC.B      $03,$28                       ; $A8A0 _StdRect: StdRect
        DC.B      $D5                           ; $A8A1 _FrameRect: FrameRect
        DC.B      $82                           ; $A8A2 _PaintRect: PaintRect
        DC.B      $82                           ; $A8A3 _EraseRect: EraseRect
        DC.B      $82                           ; $A8A4 _InverRect: InvertRect
        DC.B      $7F,$EF                       ; $A8A5 _FillRect: FillRect
        DC.B      $00,$BF                       ; $A8A6 _EqualRect: EqualRect
        DC.B      $7F,$F9                       ; $A8A7 _SetRect: SetRect
        DC.B      $A1                           ; $A8A8 _OffsetRect: OffsetRect
        DC.B      $89                           ; $A8A9 _InsetRect: InsetRect
        DC.B      $89                           ; $A8AA _SectRect: SectRect
        DC.B      $CE                           ; $A8AB _UnionRect: UnionRect
        DC.B      $9F                           ; $A8AC _Pt2Rect: Pt2Rect
        DC.B      $9B                           ; $A8AD _PtInRect: PtInRect
        DC.B      $7F,$59                       ; $A8AE _EmptyRect: EmptyRect
        DC.B      $05,$E3                       ; $A8AF _StdRRect: StdRRect
        DC.B      $C9                           ; $A8B0 _FrameRoundRect: FrameRoundRect
        DC.B      $82                           ; $A8B1 _PaintRoundRect: PaintRoundRect
        DC.B      $82                           ; $A8B2 _EraseRoundRect: EraseRoundRect
        DC.B      $82                           ; $A8B3 _InverRoundRect: InvertRoundRect
        DC.B      $82                           ; $A8B4 _FillRoundRect: FillRoundRect
        DC.B      $FF                           ; $A8B5 _ScriptUtil: XSCRIPTUTIL
        DC.B      0,(XSCRIPTUTIL-MYFIRSTPROC)>>16,(XSCRIPTUTIL-MYFIRSTPROC)>>8&$FF,(XSCRIPTUTIL-MYFIRSTPROC)&$FF
        DC.B      $FF                           ; $A8B6 _StdOval: StdOval
        DC.B      0,(StdOval-MYFIRSTPROC)>>16,(StdOval-MYFIRSTPROC)>>8&$FF,(StdOval-MYFIRSTPROC)&$FF
        DC.B      $C4                           ; $A8B7 _FrameOval: FrameOval
        DC.B      $82                           ; $A8B8 _PaintOval: PaintOval
        DC.B      $82                           ; $A8B9 _EraseOval: EraseOval
        DC.B      $82                           ; $A8BA _InvertOval: InvertOval
        DC.B      $82                           ; $A8BB _FillOval: FillOval
        DC.B      $04,$F5                       ; $A8BC _SlopeFromAngle: SlopeFromAngle
        DC.B      $7B,$C5                       ; $A8BD _StdArc: StdArc
        DC.B      $BF                           ; $A8BE _FrameArc: FrameArc
        DC.B      $82                           ; $A8BF _PaintArc: PaintArc
        DC.B      $82                           ; $A8C0 _EraseArc: EraseArc
        DC.B      $82                           ; $A8C1 _InvertArc: InvertArc
        DC.B      $82                           ; $A8C2 _FillArc: FillArc
        DC.B      $04,$86                       ; $A8C3 _PtToAngle: PtToAngle
        DC.B      $7F,$4F                       ; $A8C4 _AngleFromSlope: AngleFromSlope
        DC.B      $00,$F9                       ; $A8C5 _StdPoly: StdPoly
        DC.B      $BB                           ; $A8C6 _FramePoly: FramePoly
        DC.B      $82                           ; $A8C7 _PaintPoly: PaintPoly
        DC.B      $82                           ; $A8C8 _ErasePoly: ErasePoly
        DC.B      $82                           ; $A8C9 _InvertPoly: InvertPoly
        DC.B      $82                           ; $A8CA _FillPoly: FillPoly
        DC.B      $9B                           ; $A8CB _OpenPoly: OpenPoly
        DC.B      $9A                           ; $A8CC _ClosePgon: ClosePoly
        DC.B      $B7                           ; $A8CD _KillPoly: KillPoly
        DC.B      $84                           ; $A8CE _OffsetPoly: OffsetPoly
        DC.B      $0E,$FC                       ; $A8CF _PackBits: PACKBITS
        DC.B      $E0                           ; $A8D0 _UnpackBits: UnpackBits
        DC.B      $74,$7B                       ; $A8D1 _StdRgn: StdRgn
        DC.B      $B3                           ; $A8D2 _FrameRgn: FrameRgn
        DC.B      $82                           ; $A8D3 _PaintRgn: PaintRgn
        DC.B      $82                           ; $A8D4 _EraseRgn: EraseRgn
        DC.B      $82                           ; $A8D5 _InverRgn: InvertRgn
        DC.B      $82                           ; $A8D6 _FillRgn: FillRgn
        DC.B      $03,$2D                       ; $A8D7 _BitMapRgn: BITMAPRGN
        DC.B      $7D,$44                       ; $A8D8 _NewRgn: NewRgn
        DC.B      $92                           ; $A8D9 _DisposRgn: DisposeRgn
        DC.B      $84                           ; $A8DA _OpenRgn: OpenRgn
        DC.B      $97                           ; $A8DB _CloseRgn: CloseRgn
        DC.B      $AB                           ; $A8DC _CopyRgn: CopyRgn
        DC.B      $A7                           ; $A8DD _SetEmptyRgn: SetEmptyRgn
        DC.B      $86                           ; $A8DE _SetRecRgn: SetRectRgn
        DC.B      $AE                           ; $A8DF _RectRgn: RectRgn
        DC.B      $87                           ; $A8E0 _OfsetRgn: OffsetRgn
        DC.B      $99                           ; $A8E1 _InsetRgn: InsetRgn
        DC.B      $CE                           ; $A8E2 _EmptyRgn: EmptyRgn
        DC.B      $88                           ; $A8E3 _EqualRgn: EqualRgn
        DC.B      $9F                           ; $A8E4 _SectRgn: SectRgn
        DC.B      $82                           ; $A8E5 _UnionRgn: UnionRgn
        DC.B      $82                           ; $A8E6 _DiffRgn: DiffRgn
        DC.B      $82                           ; $A8E7 _XOrRgn: XorRgn
        DC.B      $F5                           ; $A8E8 _PtInRgn: PtInRgn
        DC.B      $B0                           ; $A8E9 _RectInRgn: RectInRgn
        DC.B      $60,$83                       ; $A8EA _SetStdProcs: SetStdProcs
        DC.B      $24,$A4                       ; $A8EB _StdBits: StdBits
        DC.B      $00,$BE                       ; $A8EC _CopyBits: CopyBits
        DC.B      $5C,$B8                       ; $A8ED _StdTxMeas: StdTxMeas
        DC.B      $2A,$F5                       ; $A8EE _StdGetPic: StdGetPic
        DC.B      $7A,$75                       ; $A8EF _ScrollRect: ScrollRect
        DC.B      $05,$9B                       ; $A8F0 _StdPutPic: StdPutPic
        DC.B      $7F,$C0                       ; $A8F1 _StdComment: StdComment
        DC.B      $00,$80                       ; $A8F2 _PicComment: PicComment
        DC.B      $8B                           ; $A8F3 _OpenPicture: OpenPicture
        DC.B      $DE                           ; $A8F4 _ClosePicture: ClosePicture
        DC.B      $9E                           ; $A8F5 _KillPicture: KillPicture
        DC.B      $84                           ; $A8F6 _DrawPicture: DrawPicture
        DC.B      $80                           ; $A8F7 _Layout: no routine
        DC.B      $08,$0D                       ; $A8F8 _ScalePt: ScalePt
        DC.B      $AC                           ; $A8F9 _MapPt: MapPt
        DC.B      $B1                           ; $A8FA _MapRect: MapRect
        DC.B      $69,$9B                       ; $A8FB _MapRgn: MapRgn
        DC.B      $79,$26                       ; $A8FC _MapPoly: MapPoly
        DC.B      $59,$E5                       ; $A8FD _PrGlue: PrGlue
        DC.B      $02,$2F                       ; $A8FE _InitFonts: FontManager
        DC.B      $06,$21                       ; $A8FF _GetFName: GetFontName
        DC.B      $EC                           ; $A900 _GetFNum: GetFNum
        DC.B      $79,$F9                       ; $A901 _FMSwapFont: FMSwapFont
        DC.B      $05,$D2                       ; $A902 _RealFont: RealFont
        DC.B      $D7                           ; $A903 _SetFontLock: SetFontLock
        DC.B      $FF                           ; $A904 _DrawGrowIcon: DrawGrowIcon
        DC.B      0,(DrawGrowIcon-MYFIRSTPROC)>>16,(DrawGrowIcon-MYFIRSTPROC)>>8&$FF,(DrawGrowIcon-MYFIRSTPROC)&$FF
        DC.B      $7E,$67                       ; $A905 _DragGrayRgn: DragGrayRgn
        DC.B      $79,$59                       ; $A906 _NewString: NewString
        DC.B      $8C                           ; $A907 _SetString: SetString
        DC.B      $01,$72                       ; $A908 _ShowHide: ShowHide
        DC.B      $7E,$C8                       ; $A909 _CalcVis: CalcVis
        DC.B      $AF                           ; $A90A _CalcVBehind: CalcVisBehind
        DC.B      $A2                           ; $A90B _ClipAbove: ClipAbove
        DC.B      $92                           ; $A90C _PaintOne: PaintOne
        DC.B      $D8                           ; $A90D _PaintBehind: PaintBehind
        DC.B      $B6                           ; $A90E _SaveOld: SaveOld
        DC.B      $97                           ; $A90F _DrawNew: DrawNew
        DC.B      $D1                           ; $A910 _GetWMgrPort: GetWMgrPort
        DC.B      $8A                           ; $A911 _CheckUpDate: CheckUpdate
        DC.B      $CA                           ; $A912 _InitWindows: INITWINDOWS
        DC.B      $F5                           ; $A913 _NewWindow: NewWindow
        DC.B      $00,$E1                       ; $A914 _DisposWindow: DisposeWindow
        DC.B      $87                           ; $A915 _ShowWindow: ShowWindow
        DC.B      $94                           ; $A916 _HideWindow: HideWindow
        DC.B      $95                           ; $A917 _GetWRefCon: GetWRefCon
        DC.B      $87                           ; $A918 _SetWRefCon: SetWRefCon
        DC.B      $8E                           ; $A919 _GetWTitle: GetWTitle
        DC.B      $8C                           ; $A91A _SetWTitle: SetWTitle
        DC.B      $ED                           ; $A91B _MoveWindow: MoveWindow
        DC.B      $00,$AA                       ; $A91C _HiliteWindow: HiliteWindow
        DC.B      $A0                           ; $A91D _SizeWindow: SizeWindow
        DC.B      $DD                           ; $A91E _TrackGoAway: TrackGoAway
        DC.B      $BB                           ; $A91F _SelectWindow: SelectWindow
        DC.B      $98                           ; $A920 _BringToFront: BringToFront
        DC.B      $D1                           ; $A921 _SendBehind: SendBehind
        DC.B      $AB                           ; $A922 _BeginUpDate: BeginUpdate
        DC.B      $A0                           ; $A923 _EndUpDate: EndUpdate
        DC.B      $94                           ; $A924 _FrontWindow: FrontWindow
        DC.B      $95                           ; $A925 _DragWindow: DragWindow
        DC.B      $E7                           ; $A926 _DragTheRgn: DragTheRgn
        DC.B      $00,$96                       ; $A927 _InvalRgn: InvalRgn
        DC.B      $A3                           ; $A928 _InvalRect: InvalRect
        DC.B      $8F                           ; $A929 _ValidRgn: ValidRgn
        DC.B      $82                           ; $A92A _ValidRect: ValidRect
        DC.B      $82                           ; $A92B _GrowWindow: GrowWindow
        DC.B      $00,$85                       ; $A92C _FindWindow: FindWindow
        DC.B      $7B,$04                       ; $A92D _CloseWindow: CloseWindow
        DC.B      $00,$86                       ; $A92E _SetWindowPic: SetWindowPic
        DC.B      $83                           ; $A92F _GetWindowPic: GetWindowPic
        DC.B      $04,$DC                       ; $A930 _InitMenus: InitMenus
        DC.B      $06,$95                       ; $A931 _NewMenu: NewMenu
        DC.B      $7E,$60                       ; $A932 _DisposMenu: DisposeMenu
        DC.B      $01,$C9                       ; $A933 _AppendMenu: AppendMenu
        DC.B      $79,$C3                       ; $A934 _ClearMenuBar: ClearMenuBar
        DC.B      $8C                           ; $A935 _InsertMenu: InsertMenu
        DC.B      $FE                           ; $A936 _DeleteMenu: DeleteMenu
        DC.B      $B8                           ; $A937 _DrawMenuBar: DrawMenuBar
        DC.B      $8F                           ; $A938 _HiliteMenu: HILITEMENU
        DC.B      $A9                           ; $A939 _EnableItem: EnableItem
        DC.B      $91                           ; $A93A _DisableItem: DisableItem
        DC.B      $03,$50                       ; $A93B _GetMenuBar: GetMenuBar
        DC.B      $8D                           ; $A93C _SetMenuBar: SetMenuBar
        DC.B      $7C,$C6                       ; $A93D _MenuSelect: MenuSelect
        DC.B      $03,$F8                       ; $A93E _MenuKey: MenuKey
        DC.B      $7F,$E0                       ; $A93F _GetItmIcon: GetItemIcon
        DC.B      $82                           ; $A940 _SetItmIcon: SetItemIcon
        DC.B      $86                           ; $A941 _GetItmStyle: GetItemStyle
        DC.B      $82                           ; $A942 _SetItmStyle: SetItemStyle
        DC.B      $82                           ; $A943 _GetItmMark: GetItemMark
        DC.B      $82                           ; $A944 _SetItmMark: SetItemMark
        DC.B      $82                           ; $A945 _CheckItem: CheckItem
        DC.B      $00,$B6                       ; $A946 _GetItem: GetItem
        DC.B      $01,$6E                       ; $A947 _SetItem: SETITEM
        DC.B      $7E,$BD                       ; $A948 _CalcMenuSize: CALCMENUSIZE
        DC.B      $01,$13                       ; $A949 _GetMHandle: GETMHANDLE
        DC.B      $D3                           ; $A94A _SetMFlash: SETMENUFLASH
        DC.B      $00,$C6                       ; $A94B _PlotIcon: PlotIcon
        DC.B      $7C,$5D                       ; $A94C _FlashMenuBar: FlashMenuBar
        DC.B      $02,$E2                       ; $A94D _AddResMenu: AddResMenu
        DC.B      $FF                           ; $A94E _PinRect: PinRect
        DC.B      0,(PinRect-MYFIRSTPROC)>>16,(PinRect-MYFIRSTPROC)>>8&$FF,(PinRect-MYFIRSTPROC)&$FF
        DC.B      $FF                           ; $A94F _DeltaPoint: DeltaPoint
        DC.B      0,(DeltaPoint-MYFIRSTPROC)>>16,(DeltaPoint-MYFIRSTPROC)>>8&$FF,(DeltaPoint-MYFIRSTPROC)&$FF
        DC.B      $0D,$24                       ; $A950 _CountMItems: CountMItems
        DC.B      $7F,$51                       ; $A951 _InsertResMenu: InsrtResMenu
        DC.B      $7F,$B8                       ; $A952 _DelMenuItem: DELMENUITEM
        DC.B      $03,$9F                       ; $A953 _UpdtControl: UpdtControls
        DC.B      $7D,$84                       ; $A954 _NewControl: NewControl
        DC.B      $00,$A0                       ; $A955 _DisposControl: DisposeControl
        DC.B      $92                           ; $A956 _KillControls: KillControls
        DC.B      $91                           ; $A957 _ShowControl: ShowControl
        DC.B      $8F                           ; $A958 _HideControl: HIDECONTROL
        DC.B      $8A                           ; $A959 _MoveControl: MoveControl
        DC.B      $9F                           ; $A95A _GetCRefCon: GetCRefCon
        DC.B      $87                           ; $A95B _SetCRefCon: SetCRefCon
        DC.B      $8C                           ; $A95C _SizeControl: SizeControl
        DC.B      $94                           ; $A95D _HiliteControl: HiliteControl
        DC.B      $96                           ; $A95E _GetCTitle: GetCTitle
        DC.B      $8C                           ; $A95F _SetCTitle: SetCTitle
        DC.B      $A1                           ; $A960 _GetCtlValue: GetCtlValue
        DC.B      $87                           ; $A961 _GetMinCtl: GetCtlMin
        DC.B      $82                           ; $A962 _GetMaxCtl: GetCtlMax
        DC.B      $82                           ; $A963 _SetCtlValue: SetCtlValue
        DC.B      $A1                           ; $A964 _SetMinCtl: SetCtlMin
        DC.B      $82                           ; $A965 _SetMaxCtl: SetCtlMax
        DC.B      $82                           ; $A966 _TestControl: TestControl
        DC.B      $97                           ; $A967 _DragControl: DragControl
        DC.B      $D9                           ; $A968 _TrackControl: TrackControl
        DC.B      $00,$7F                       ; $A969 _DrawControls: DrawControls
        DC.B      $7E,$86                       ; $A96A _GetCtlAction: GetCtlAction
        DC.B      $82                           ; $A96B _SetCtlAction: SetCtlAction
        DC.B      $01,$BC                       ; $A96C _FindControl: FindControl
        DC.B      $7D,$F3                       ; $A96D _Draw1Control: DRAWONECONTROL
        DC.B      $FF                           ; $A96E _Dequeue: DEQUEUE
        DC.B      0,(DEQUEUE-MYFIRSTPROC)>>16,(DEQUEUE-MYFIRSTPROC)>>8&$FF,(DEQUEUE-MYFIRSTPROC)&$FF
        DC.B      $7F,$ED                       ; $A96F _Enqueue: ENQUEUE
        DC.B      $FF                           ; $A970 _GetNextEvent: GetNextEvent
        DC.B      0,(GetNextEvent-MYFIRSTPROC)>>16,(GetNextEvent-MYFIRSTPROC)>>8&$FF,(GetNextEvent-MYFIRSTPROC)&$FF
        DC.B      $7F,$FE                       ; $A971 _EventAvail: EventAvail
        DC.B      $7F,$D2                       ; $A972 _GetMouse: GetMouse
        DC.B      $8B                           ; $A973 _StillDown: StillDown
        DC.B      $7F,$CB                       ; $A974 _Button: Button
        DC.B      $89                           ; $A975 _TickCount: TickCount
        DC.B      $7F,$E9                       ; $A976 _GetKeys: GetKeys
        DC.B      $D7                           ; $A977 _WaitMouseUp: WaitMouseUp
        DC.B      $17,$88                       ; $A978 _UpdtDialog: UpdtDialog
        DC.B      $F1                           ; $A979 _CouldDialog: CouldDialog
        DC.B      $B4                           ; $A97A _FreeDialog: FreeDialog
        DC.B      $7D,$6F                       ; $A97B _InitDialogs: InitDialogs
        DC.B      $00,$F0                       ; $A97C _GetNewDialog: GetNewDialog
        DC.B      $9D                           ; $A97D _NewDialog: NewDialog
        DC.B      $02,$4B                       ; $A97E _SelIText: SelIText
        DC.B      $7E,$02                       ; $A97F _IsDialogEvent: IsDialogEvent
        DC.B      $9E                           ; $A980 _DialogSelect: DialogSelect
        DC.B      $E8                           ; $A981 _DrawDialog: DrawDialog
        DC.B      $A0                           ; $A982 _CloseDialog: CloseDialog
        DC.B      $C2                           ; $A983 _DisposDialog: DisposDialog
        DC.B      $01,$AD                       ; $A984 _FindDItem: FindDItem
        DC.B      $7C,$72                       ; $A985 _Alert: Alert
        DC.B      $7F,$FA                       ; $A986 _StopAlert: StopAlert
        DC.B      $82                           ; $A987 _NoteAlert: NoteAlert
        DC.B      $82                           ; $A988 _CautionAlert: CautionAlert
        DC.B      $02,$05                       ; $A989 _CouldAlert: CouldAlert
        DC.B      $B4                           ; $A98A _FreeAlert: FreeAlert
        DC.B      $A9                           ; $A98B _ParamText: ParamText
        DC.B      $92                           ; $A98C _ErrorSound: ErrorSound
        DC.B      $84                           ; $A98D _GetDItem: GetDItem
        DC.B      $A3                           ; $A98E _SetDItem: SetDItem
        DC.B      $AC                           ; $A98F _SetIText: SetIText
        DC.B      $7F,$F0                       ; $A990 _GetIText: GetIText
        DC.B      $7E,$83                       ; $A991 _ModalDialog: ModalDialog
        DC.B      $0D,$70                       ; $A992 _DetachResource: DetachResource
        DC.B      $DC                           ; $A993 _SetResPurge: SetResPurge
        DC.B      $95                           ; $A994 _CurResFile: CurResFile
        DC.B      $77,$28                       ; $A995 _InitResources: InitResources
        DC.B      $01,$CA                       ; $A996 _RsrcZoneInit: RsrcZoneInit
        DC.B      $EF                           ; $A997 _OpenResFile: OpenResFile
        DC.B      $A2                           ; $A998 _UseResFile: UseResFile
        DC.B      $E6                           ; $A999 _UpdateResFile: UpdateResFile
        DC.B      $01,$6D                       ; $A99A _CloseResFile: CloseResFile
        DC.B      $04,$A5                       ; $A99B _SetResLoad: SetResLoad
        DC.B      $7B,$AD                       ; $A99C _CountResources: CountResources
        DC.B      $95                           ; $A99D _GetIndResource: GetIndResource
        DC.B      $CE                           ; $A99E _CountTypes: CountTypes
        DC.B      $A5                           ; $A99F _GetIndType: GetIndType
        DC.B      $B2                           ; $A9A0 _GetResource: GetResource
        DC.B      $A2                           ; $A9A1 _GetNamedResource: GetNamedResource
        DC.B      $02,$D7                       ; $A9A2 _LoadResource: LoadResource
        DC.B      $9F                           ; $A9A3 _ReleaseResource: ReleaseResource
        DC.B      $DC                           ; $A9A4 _HomeResFile: HomeResFile
        DC.B      $01,$D4                       ; $A9A5 _SizeRsrc: SizeResource
        DC.B      $7E,$6B                       ; $A9A6 _GetResAttrs: GetResAttrs
        DC.B      $8A                           ; $A9A7 _SetResAttrs: SetResAttrs
        DC.B      $99                           ; $A9A8 _GetResInfo: GetResInfo
        DC.B      $A3                           ; $A9A9 _SetResInfo: SetResInfo
        DC.B      $7F,$40                       ; $A9AA _ChangedResource: ChangedResource
        DC.B      $00,$E5                       ; $A9AB _AddResource: AddResource
        DC.B      $7F,$88                       ; $A9AC _AddReference: AddReference
        DC.B      $00,$E4                       ; $A9AD _RmveResource: RmveResource
        DC.B      $7F,$24                       ; $A9AE _RmveReference: RmveReference
        DC.B      $7F,$F4                       ; $A9AF _ResError: ResError
        DC.B      $7F,$B5                       ; $A9B0 _WriteResource: WriteResource
        DC.B      $79,$83                       ; $A9B1 _CreateResFile: CreateResFile
        DC.B      $0B,$D8                       ; $A9B2 _SystemEvent: SystemEvent
        DC.B      $EE                           ; $A9B3 _SystemClick: SystemClick
        DC.B      $EA                           ; $A9B4 _SystemTask: SYSTEMTASK
        DC.B      $C2                           ; $A9B5 _SystemMenu: SystemMenu
        DC.B      $BB                           ; $A9B6 _OpenDeskAcc: OpenDeskAcc
        DC.B      $A7                           ; $A9B7 _CloseDeskAcc: CloseDeskAcc
        DC.B      $2F,$26                       ; $A9B8 _GetPattern: GetPattern
        DC.B      $8D                           ; $A9B9 _GetCursor: GetCursor
        DC.B      $87                           ; $A9BA _GetString: GetString
        DC.B      $84                           ; $A9BB _GetIcon: GetIcon
        DC.B      $84                           ; $A9BC _GetPicture: GetPicture
        DC.B      $84                           ; $A9BD _GetNewWindow: GetNewWindow
        DC.B      $AF                           ; $A9BE _GetNewControl: GetNewControl
        DC.B      $A9                           ; $A9BF _GetRMenu: GetMenu
        DC.B      $C3                           ; $A9C0 _GetNewMBar: GetNewMBar
        DC.B      $45,$D2                       ; $A9C1 _UniqueID: UniqueID
        DC.B      $0A,$0F                       ; $A9C2 _SysEdit: SystemEdit
        DC.B      $FF                           ; $A9C3 _KeyTrans: KEYTRANS
        DC.B      0,(KEYTRANS-MYFIRSTPROC)>>16,(KEYTRANS-MYFIRSTPROC)>>8&$FF,(KEYTRANS-MYFIRSTPROC)&$FF
        DC.B      $FF                           ; $A9C4 _OpenRFPerm: OpenRFPerm
        DC.B      0,(OpenRFPerm-MYFIRSTPROC)>>16,(OpenRFPerm-MYFIRSTPROC)>>8&$FF,(OpenRFPerm-MYFIRSTPROC)&$FF
        DC.B      $08,$4C                       ; $A9C5 _RsrcMapEntry: RsrcMapEntry
        DC.B      $FF                           ; $A9C6 _Secs2Date: Secs2Date
        DC.B      0,(Secs2Date-MYFIRSTPROC)>>16,(Secs2Date-MYFIRSTPROC)>>8&$FF,(Secs2Date-MYFIRSTPROC)&$FF
        DC.B      $BC                           ; $A9C7 _Date2Secs: Date2Secs
        DC.B      $FF                           ; $A9C8 _SysBeep: SystemBeep
        DC.B      0,(SystemBeep-MYFIRSTPROC)>>16,(SystemBeep-MYFIRSTPROC)>>8&$FF,(SystemBeep-MYFIRSTPROC)&$FF
        DC.B      $76,$FA                       ; $A9C9 _SysError: SystemError
        DC.B      $7F,$24                       ; $A9CA _PutIcon: PutIcon
        DC.B      $FF                           ; $A9CB _TEGetText: TEGetText
        DC.B      0,(TEGetText-MYFIRSTPROC)>>16,(TEGetText-MYFIRSTPROC)>>8&$FF,(TEGetText-MYFIRSTPROC)&$FF
        DC.B      $86                           ; $A9CC _TEInit: TEInit
        DC.B      $A3                           ; $A9CD _TEDispose: TEDispose
        DC.B      $AF                           ; $A9CE _TextBox: TextBox
        DC.B      $F0                           ; $A9CF _TESetText: TESetText
        DC.B      $00,$84                       ; $A9D0 _TECalText: TECalText
        DC.B      $B2                           ; $A9D1 _TESetSelect: TESetSelect
        DC.B      $98                           ; $A9D2 _TENew: TENew
        DC.B      $00,$F1                       ; $A9D3 _TEUpdate: TEUpdate
        DC.B      $97                           ; $A9D4 _TEClick: TECLICK
        DC.B      $04,$CC                       ; $A9D5 _TECopy: TECopy
        DC.B      $EC                           ; $A9D6 _TECut: TECut
        DC.B      $88                           ; $A9D7 _TEDelete: TEDELETE
        DC.B      $03,$0D                       ; $A9D8 _TEActivate: TEActivate
        DC.B      $91                           ; $A9D9 _TEDeactivate: TEDeactivate
        DC.B      $8B                           ; $A9DA _TEIdle: TEIdle
        DC.B      $94                           ; $A9DB _TEPaste: TEPASTE
        DC.B      $01,$CB                       ; $A9DC _TEKey: TEKey
        DC.B      $00,$88                       ; $A9DD _TEScroll: TEScroll
        DC.B      $7F,$61                       ; $A9DE _TEInsert: TEInsert
        DC.B      $00,$8C                       ; $A9DF _TESetJust: TESetJust
        DC.B      $FF                           ; $A9E0 _Munger: Munger
        DC.B      0,(Munger-MYFIRSTPROC)>>16,(Munger-MYFIRSTPROC)>>8&$FF,(Munger-MYFIRSTPROC)&$FF
        DC.B      $00,$B2                       ; $A9E1 _HandToHand: HandToHand
        DC.B      $94                           ; $A9E2 _PtrToXHand: PtrToXHand
        DC.B      $84                           ; $A9E3 _PtrToHand: PtrToHand
        DC.B      $8D                           ; $A9E4 _HandAndHand: HandAndHand
        DC.B      $FF                           ; $A9E5 _InitPack: InitPack
        DC.B      0,(InitPack-MYFIRSTPROC)>>16,(InitPack-MYFIRSTPROC)>>8&$FF,(InitPack-MYFIRSTPROC)&$FF
        DC.B      $91                           ; $A9E6 _InitAllPacks: InitAllPacks
        DC.B      $E2                           ; $A9E7 _Pack0: Pack0
        DC.B      $81                           ; $A9E8 _Pack1: Pack1
        DC.B      $81                           ; $A9E9 _Pack2: Pack2
        DC.B      $81                           ; $A9EA _Pack3: Pack3
        DC.B      $7F,$AD                       ; $A9EB _FP68K: PACK4
        DC.B      $91                           ; $A9EC _Elems68K: PACK5
        DC.B      $C5                           ; $A9ED _Pack6: Pack6
        DC.B      $81                           ; $A9EE _DECSTR68K: Pack7
        DC.B      $FF                           ; $A9EF _PtrAndHand: PtrAndHand
        DC.B      0,(PtrAndHand-MYFIRSTPROC)>>16,(PtrAndHand-MYFIRSTPROC)>>8&$FF,(PtrAndHand-MYFIRSTPROC)&$FF
        DC.B      $FF                           ; $A9F0 _LoadSeg: LoadSeg
        DC.B      0,(LoadSeg-MYFIRSTPROC)>>16,(LoadSeg-MYFIRSTPROC)>>8&$FF,(LoadSeg-MYFIRSTPROC)&$FF
        DC.B      $C9                           ; $A9F1 _UnLoadSeg: UnloadSeg
        DC.B      $CC                           ; $A9F2 _Launch: LAUNCH
        DC.B      $7F,$FD                       ; $A9F3 _Chain: Chain
        DC.B      $00,$A8                       ; $A9F4 _ExitToShell: ExitToShell
        DC.B      $AE                           ; $A9F5 _GetAppParms: GetAppParms
        DC.B      $FF                           ; $A9F6 _GetResFileAttrs: GetResFileAttrs
        DC.B      0,(GetResFileAttrs-MYFIRSTPROC)>>16,(GetResFileAttrs-MYFIRSTPROC)>>8&$FF,(GetResFileAttrs-MYFIRSTPROC)&$FF
        DC.B      $86                           ; $A9F7 _SetResFileAttrs: SetResFileAttrs
        DC.B      $09,$44                       ; $A9F8 _MethodDispatch: MethodDispatch
        DC.B      $FF                           ; $A9F9 _InfoScrap: InfoScrap
        DC.B      0,(InfoScrap-MYFIRSTPROC)>>16,(InfoScrap-MYFIRSTPROC)>>8&$FF,(InfoScrap-MYFIRSTPROC)&$FF
        DC.B      $BD                           ; $A9FA _UnlodeScrap: UnloadScrap
        DC.B      $9B                           ; $A9FB _LodeScrap: LoadScrap
        DC.B      $9A                           ; $A9FC _ZeroScrap: ZeroScrap
        DC.B      $A6                           ; $A9FD _GetScrap: GetScrap
        DC.B      $B8                           ; $A9FE _PutScrap: PutScrap
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $A9FF to $AA06: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AA07 to $AA0E: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AA0F to $AA16: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AA17 to $AA1E: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AA1F to $AA26: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AA27 to $AA2E: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AA2F to $AA36: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AA37 to $AA3E: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AA3F to $AA46: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AA47 to $AA4E: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AA4F to $AA56: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AA57 to $AA5E: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AA5F to $AA66: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AA67 to $AA6E: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AA6F to $AA76: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AA77 to $AA7E: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AA7F to $AA86: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AA87 to $AA8E: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AA8F to $AA96: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AA97 to $AA9E: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AA9F to $AAA6: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AAA7 to $AAAE: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AAAF to $AAB6: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AAB7 to $AABE: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AABF to $AAC6: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AAC7 to $AACE: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AACF to $AAD6: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AAD7 to $AADE: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AADF to $AAE6: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AAE7 to $AAEE: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AAEF to $AAF6: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AAF7 to $AAFE: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AAFF to $AB06: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AB07 to $AB0E: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AB0F to $AB16: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AB17 to $AB1E: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AB1F to $AB26: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AB27 to $AB2E: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AB2F to $AB36: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AB37 to $AB3E: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AB3F to $AB46: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AB47 to $AB4E: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AB4F to $AB56: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AB57 to $AB5E: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AB5F to $AB66: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AB67 to $AB6E: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AB6F to $AB76: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AB77 to $AB7E: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AB7F to $AB86: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AB87 to $AB8E: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AB8F to $AB96: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AB97 to $AB9E: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AB9F to $ABA6: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $ABA7 to $ABAE: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $ABAF to $ABB6: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $ABB7 to $ABBE: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $ABBF to $ABC6: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $ABC7 to $ABCE: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $ABCF to $ABD6: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $ABD7 to $ABDE: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $ABDF to $ABE6: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $ABE7 to $ABEE: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $ABEF to $ABF6: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $ABF7 to $ABFE: no routine
        DC.B      $80                           ; $ABFF _DebugStr: no routine
        ; The OS traps. The flags of the trap word are not in these numbers.
        DC.B      $FF                           ; $A000 _Open: OPEN
        DC.B      0,(OPEN-MYFIRSTPROC)>>16,(OPEN-MYFIRSTPROC)>>8&$FF,(OPEN-MYFIRSTPROC)&$FF
        DC.B      $00,$D4                       ; $A001 _Close: CLOSE
        DC.B      $9F                           ; $A002 _Read: READ
        DC.B      $C0                           ; $A003 _Write: WRITE
        DC.B      $8B                           ; $A004 _Control: Control
        DC.B      $88                           ; $A005 _Status: Status
        DC.B      $93                           ; $A006 _KillIO: KillIO
        DC.B      $1E,$9C                       ; $A007 _GetVolInfo: GETVOLINFO
        DC.B      $04,$FB                       ; $A008 _Create: FILECREATE
        DC.B      $01,$15                       ; $A009 _Delete: FILEDELETE
        DC.B      $7D,$ED                       ; $A00A _OpenRF: OpenRF
        DC.B      $02,$53                       ; $A00B _Rename: RENAME
        DC.B      $03,$36                       ; $A00C _GetFileInfo: GETFILEINFO
        DC.B      $7E,$FA                       ; $A00D _SetFileInfo: SETFILEINFO
        DC.B      $76,$12                       ; $A00E _UnmountVol: UnMountVol
        DC.B      $7B,$FD                       ; $A00F _MountVol: MOUNTVOL
        DC.B      $13,$DC                       ; $A010 _Allocate: FILEALLOC
        DC.B      $7F,$55                       ; $A011 _GetEOF: GetEOF
        DC.B      $00,$C3                       ; $A012 _SetEOF: SETEOF
        DC.B      $70,$62                       ; $A013 _FlushVol: FLUSHVOL
        DC.B      $02,$4D                       ; $A014 _GetVol: GetVol
        DC.B      $A4                           ; $A015 _SetVol: SETVOL
        DC.B      $76,$EF                       ; $A016 _FInitQueue: FInitQueue
        DC.B      $05,$E2                       ; $A017 _Eject: EJECT
        DC.B      $0D,$79                       ; $A018 _GetFPos: GetFPos
        DC.B      $63,$66                       ; $A019 _InitZone: InitZone
        DC.B      $CD                           ; $A01A _GetZone: GetZone
        DC.B      $83                           ; $A01B _SetZone: SetZone
        DC.B      $B5                           ; $A01C _FreeMem: FreeMem
        DC.B      $94                           ; $A01D _MaxMem: MaxMem
        DC.B      $DD                           ; $A01E _NewPtr: NEWPTR
        DC.B      $8E                           ; $A01F _DisposPtr: DisposePtr
        DC.B      $90                           ; $A020 _SetPtrSize: SetPtrSize
        DC.B      $7F,$FB                       ; $A021 _GetPtrSize: GetPtrSize
        DC.B      $A3                           ; $A022 _NewHandle: NwHandle
        DC.B      $91                           ; $A023 _DisposHandle: DsposeHandle
        DC.B      $96                           ; $A024 _SetHandleSize: SETHANDLESIZE
        DC.B      $7F,$FA                       ; $A025 _GetHandleSize: GETHANDLESIZE
        DC.B      $8F                           ; $A026 _HandleZone: HandleZone
        DC.B      $9F                           ; $A027 _ReallocHandle: ReallocHandle
        DC.B      $7F,$E5                       ; $A028 _RecoverHandle: RECOVERHANDLE
        DC.B      $BD                           ; $A029 _HLock: HLOCK
        DC.B      $85                           ; $A02A _HUnlock: HUNLOCK
        DC.B      $7F,$D1                       ; $A02B _EmptyHandle: EmptyHandle
        DC.B      $7E,$0A                       ; $A02C _InitApplZone: InitApplZone
        DC.B      $01,$35                       ; $A02D _SetApplLimit: SetApplLimit
        DC.B      $7D,$3C                       ; $A02E _BlockMove: BLOCKMOVE
        DC.B      $71,$69                       ; $A02F _PostEvent: EVENTS
        DC.B      $BF                           ; $A030 _OSEventAvail: OSEventAvail
        DC.B      $C6                           ; $A031 _GetOSEvent: GetOSEvent
        DC.B      $95                           ; $A032 _FlushEvents: FlushEvents
        DC.B      $77,$07                       ; $A033 _VInstall: VInstall
        DC.B      $A8                           ; $A034 _VRemove: VRemove
        DC.B      $27,$A8                       ; $A035 _OffLine: OFFLINE
        DC.B      $73,$0D                       ; $A036 _MoreMasters: MoreMasters
        DC.B      $78,$34                       ; $A037: ReadParam
        DC.B      $8D                           ; $A038 _WriteParam: WRITEPARAM
        DC.B      $92                           ; $A039 _ReadDateTime: ReadDateTime
        DC.B      $85                           ; $A03A _SetDateTime: SetDateTime
        DC.B      $84                           ; $A03B _Delay: DELAY
        DC.B      $C8                           ; $A03C _CmpString: CmpString
        DC.B      $78,$09                       ; $A03D _DrvrInstall: DrvrInstall
        DC.B      $AF                           ; $A03E _DrvrRemove: DrvrRemove
        DC.B      $0A,$28                       ; $A03F _InitUtil: InitUtil
        DC.B      $03,$AB                       ; $A040 _ResrvMem: ResrvMem
        DC.B      $18,$CA                       ; $A041 _SetFilLock: SetFilLock
        DC.B      $85                           ; $A042 _RstFilLock: RSTFILLOCK
        DC.B      $7F,$DF                       ; $A043 _SetFilType: SETFILTYPE
        DC.B      $03,$64                       ; $A044 _SetFPos: SetFPos
        DC.B      $01,$20                       ; $A045 _FlushFile: FlushFile
        DC.B      $47,$57                       ; $A046 _GetTrapAddress: GetTrapAddress
        DC.B      $84                           ; $A047 _SetTrapAddress: SetTrapAddress
        DC.B      $1C,$02                       ; $A048 _PtrZone: PtrZone
        DC.B      $00,$94                       ; $A049 _HPurge: HPurge
        DC.B      $85                           ; $A04A _HNoPurge: HNoPurge
        DC.B      $7F,$01                       ; $A04B _SetGrowZone: SetGrowZone
        DC.B      $7F,$A7                       ; $A04C _CompactMem: CompactMem
        DC.B      $98                           ; $A04D _PurgeMem: PurgeMem
        DC.B      $72,$5D                       ; $A04E _AddDrive: AddDrive
        DC.B      $07,$0E                       ; $A04F _RDrvrInstall: InstallRDrivers
        DC.B      $00,$AD                       ; $A050 _RelString: RelString
        DC.B      $74,$8F                       ; $A051 _ReadXPRam: ReadXPRAM
        DC.B      $9B                           ; $A052 _WriteXPRam: WriteXPRAM
        DC.B      $A8                           ; $A053: ClkNoMem
        DC.B      $0B,$18                       ; $A054 _UprString: UprString
        DC.B      $07,$73                       ; $A055 _StripAddress: STRIPADDRESS
        DC.B      $78,$59                       ; $A056 _LwrString: LWRSTRING
        DC.B      $05,$30                       ; $A057 _SetApplBase: SetApplBase
        DC.B      $6D,$AB                       ; $A058 _InsTime: InsTime
        DC.B      $7F,$D2                       ; $A059 _RmvTime: RmvTime
        DC.B      $DA                           ; $A05A _PrimeTime: PrimeTime
        DC.B      $75,$2D                       ; $A05B _PowerOff: POWEROFF
        DC.B      $80,$80                       ; $A05C to $A05D: no routine
        DC.B      $FF                           ; $A05E _NMInstall: __NMINSTALL
        DC.B      0,(__NMINSTALL-MYFIRSTPROC)>>16,(__NMINSTALL-MYFIRSTPROC)>>8&$FF,(__NMINSTALL-MYFIRSTPROC)&$FF
        DC.B      $86                           ; $A05F _NMRemove: __NMREMOVE
        DC.B      $FF                           ; $A060 _FSDispatch: TURBOFS
        DC.B      0,(TURBOFS-MYFIRSTPROC)>>16,(TURBOFS-MYFIRSTPROC)>>8&$FF,(TURBOFS-MYFIRSTPROC)&$FF
        DC.B      $78,$27                       ; $A061 _MaxBlock: MaxBlock
        DC.B      $AD                           ; $A062 _PurgeSpace: PurgeSpace
        DC.B      $DB                           ; $A063 _MaxApplZone: MaxApplZone
        DC.B      $01,$0F                       ; $A064 _MoveHHi: MOVEHHI
        DC.B      $7E,$E8                       ; $A065 _StackSpace: StackSpace
        DC.B      $D6                           ; $A066 _NewEmptyHandle: NewEmptyHandle
        DC.B      $00,$94                       ; $A067 _HSetRBit: HRSRC
        DC.B      $85                           ; $A068 _HClrRBit: HNoRSRC
        DC.B      $8E                           ; $A069 _HGetState: HGetFlags
        DC.B      $87                           ; $A06A _HSetState: HSetFlags
        DC.B      $43,$8E                       ; $A06B _TestManager: TestManager
        DC.B      $FF                           ; $A06C _InitFS: InitFS
        DC.B      0,(InitFS-MYFIRSTPROC)>>16,(InitFS-MYFIRSTPROC)>>8&$FF,(InitFS-MYFIRSTPROC)&$FF
        DC.B      $4D,$DE                       ; $A06D _InitEvents: InitEvents
        DC.B      $80,$80,$80,$80,$80,$80       ; $A06E to $A073: no routine
        DC.B      $0B,$A4                       ; $A074: CACHETRAP
        DC.B      $80,$80                       ; $A075 to $A076: no routine
        DC.B      $08,$12                       ; $A077 _CountADBs: CountADBs
        DC.B      $8D                           ; $A078 _GetIndADB: GetIndADB
        DC.B      $96                           ; $A079 _GetADBInfo: GetADBInfo
        DC.B      $83                           ; $A07A _SetADBInfo: SetADBInfo
        DC.B      $7F,$78                       ; $A07B _ADBReInit: ADBREINIT
        DC.B      $7E,$14                       ; $A07C _ADBOp: ADBOp
        DC.B      $68,$4B                       ; $A07D _GetDefaultStartup: GetDefaultStartup
        DC.B      $85                           ; $A07E _SetDefaultStartup: SetDefaultStartup
        DC.B      $85                           ; $A07F _InternalWait: InternalWait
        DC.B      $80,$80                       ; $A080 to $A081: no routine
        DC.B      $15,$00                       ; $A082 _DTInstall: DTINSTALL
        DC.B      $80,$80                       ; $A083 to $A084: no routine
        DC.B      $77,$F5                       ; $A085 _PMgrOp: PMGROP
        DC.B      $80,$80,$80,$80               ; $A086 to $A089: no routine
        DC.B      $01,$B1                       ; $A08A _Sleep: GOTOSLEEP
        DC.B      $80,$80                       ; $A08B to $A08C: no routine
        DC.B      $06,$30                       ; $A08D _DebugUtil: DEBUGUTIL
        DC.B      $80,$80                       ; $A08E to $A08F: no routine
        DC.B      $16,$C9                       ; $A090 _SysEnvirons: SYSENVIRONS
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $A091 to $A098: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $A099 to $A0A0: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $A0A1 to $A0A8: no routine
        DC.B      $80,$80,$80,$80               ; $A0A9 to $A0AC: no routine
        DC.B      $FF                           ; $A0AD: GESTALTTRAP
        DC.B      0,(GESTALTTRAP-MYFIRSTPROC)>>16,(GESTALTTRAP-MYFIRSTPROC)>>8&$FF,(GESTALTTRAP-MYFIRSTPROC)&$FF
        DC.B      $80                           ; $A0AE: no routine
        DC.B      $FF                           ; $A0AF: VMTCHECK
        DC.B      0,(VMTCHECK-MYFIRSTPROC)>>16,(VMTCHECK-MYFIRSTPROC)>>8&$FF,(VMTCHECK-MYFIRSTPROC)&$FF
        DC.B      $7F,$3B                       ; $A0B0: VCHECKREMOUNT
        DC.B      $04,$1A                       ; $A0B1: VDTRMV2
        DC.B      $7E,$0D                       ; $A0B2: VFINDDRIVE
        DC.B      $0F,$19                       ; $A0B3: VFCLOSE
        DC.B      $6D,$4B                       ; $A0B4: VFLUSHMDB
        DC.B      $65,$94                       ; $A0B5: VGODRIVER
        DC.B      $01,$37                       ; $A0B6: VWAITUNTIL
        DC.B      $C7                           ; $A0B7: VSYNCWAIT
        DC.B      $FF                           ; $A0B8 _SndAppDead: SNDAPPDEAD
        DC.B      0,(SNDAPPDEAD-MYFIRSTPROC)>>16,(SNDAPPDEAD-MYFIRSTPROC)>>8&$FF,(SNDAPPDEAD-MYFIRSTPROC)&$FF
        DC.B      $FF                           ; $A0B9: VDISPTCH
        DC.B      0,(VDISPTCH-MYFIRSTPROC)>>16,(VDISPTCH-MYFIRSTPROC)>>8&$FF,(VDISPTCH-MYFIRSTPROC)&$FF
        DC.B      $18,$E0                       ; $A0BA: VIAZINIT
        DC.B      $BB                           ; $A0BB: VIAZPOSTINIT
        DC.B      $79,$C1                       ; $A0BC: VLAUNCHINIT
        DC.B      $6B,$68                       ; $A0BD _CacheFlush: VCACHEFLUSH
        DC.B      $14,$EA                       ; $A0BE _AsyncPatch: AsyncPatch
        DC.B      $25,$FC                       ; $A0BF: VLG2PHYS
        DC.B      $10,$F6                       ; $A0C0: VFLUSHCACHE
        DC.B      $F5                           ; $A0C1: VGETBLOCK
        DC.B      $01,$21                       ; $A0C2: VMARKBLOCK
        DC.B      $8B                           ; $A0C3: VRELBLOCK
        DC.B      $EC                           ; $A0C4: VTRASHBLOCKS
        DC.B      $7F,$BD                       ; $A0C5: VTRASHVBLKS
        DC.B      $FD                           ; $A0C6: VCACHEWRIP
        DC.B      $7F,$EA                       ; $A0C7: VCACHERDIP
        DC.B      $F5                           ; $A0C8: VBASICIO
        DC.B      $BD                           ; $A0C9: VRDBLOCKS
        DC.B      $A7                           ; $A0CA: VWRBLOCKS
        DC.B      $89                           ; $A0CB: VSETUPTAGS
        DC.B      $74,$84                       ; $A0CC: VBTCLOSE
        DC.B      $A0                           ; $A0CD: VBTDELETE
        DC.B      $00,$D9                       ; $A0CE: VBTFLUSH
        DC.B      $B2                           ; $A0CF: VBTGETRECORD
        DC.B      $DC                           ; $A0D0: VBTINSERT
        DC.B      $01,$50                       ; $A0D1: VBTOPEN
        DC.B      $DC                           ; $A0D2: VBTSEARCH
        DC.B      $C5                           ; $A0D3: VBTUPDATE
        DC.B      $03,$91                       ; $A0D4: VGETNODE
        DC.B      $00,$E6                       ; $A0D5: VRELNODE
        DC.B      $7B,$BA                       ; $A0D6: VALLOCNODE
        DC.B      $00,$C2                       ; $A0D7: VFREENODE
        DC.B      $7F,$89                       ; $A0D8: VEXTBTFILE
        DC.B      $75,$E1                       ; $A0D9: VDEALLOCFILE
        DC.B      $EA                           ; $A0DA: VEXTENDFILE
        DC.B      $01,$1E                       ; $A0DB: VTRUNCATEFILE
        DC.B      $04,$04                       ; $A0DC: VCMSETUP
        DC.B      $80                           ; $A0DD _PPC: no routine
        DC.B      $68,$1A                       ; $A0DE: VDTRMV1
        DC.B      $10,$F3                       ; $A0DF: VBLKALLOC
        DC.B      $00,$AD                       ; $A0E0: VBLKDEALLOC
        DC.B      $73,$4D                       ; $A0E1: VFILEOPEN
        DC.B      $00,$BE                       ; $A0E2: VPERMSSNCHK
        DC.B      $04,$1D                       ; $A0E3: VFNDFILNAME
        DC.B      $04,$EC                       ; $A0E4: VRFNCALL
        DC.B      $00,$EF                       ; $A0E5: VADJEOF
        DC.B      $FF                           ; $A0E6: VPIXEL2CHAR
        DC.B      0,(VPIXEL2CHAR-MYFIRSTPROC)>>16,(VPIXEL2CHAR-MYFIRSTPROC)>>8&$FF,(VPIXEL2CHAR-MYFIRSTPROC)&$FF
        DC.B      $03,$0B                       ; $A0E7: VCHAR2PIXEL
        DC.B      $80                           ; $A0E8: no routine
        DC.B      $FF                           ; $A0E9: VFILECLOSE
        DC.B      0,(VFILECLOSE-MYFIRSTPROC)>>16,(VFILECLOSE-MYFIRSTPROC)>>8&$FF,(VFILECLOSE-MYFIRSTPROC)&$FF
        DC.B      $7E,$DD                       ; $A0EA: VFILEREAD
        DC.B      $00,$8E                       ; $A0EB: VFILEWRITE
        DC.B      $80                           ; $A0EC: no routine
        DC.B      $10,$2C                       ; $A0ED: VUPDALTMDB
        DC.B      $62,$A5                       ; $A0EE: VCKEXTFS
        DC.B      $88                           ; $A0EF: VDTRMV3
        DC.B      $7E,$3F                       ; $A0F0: VBMCHK
        DC.B      $10,$A4                       ; $A0F1: VTSTMOD
        DC.B      $09,$88                       ; $A0F2: VLOCCREC
        DC.B      $06,$22                       ; $A0F3: VTREESEARCH
        DC.B      $75,$1E                       ; $A0F4: VMAPFBLOCK
        DC.B      $00,$F8                       ; $A0F5: VXFSEARCH
        DC.B      $7D,$6E                       ; $A0F6: VREADBM
        DC.B      $68,$03                       ; $A0F7: DoEject
        DC.B      $6F,$5E                       ; $A0F8: VSEGSTACK
        DC.B      $FF                           ; $A0F9: VSUPERLOAD
        DC.B      0,(VSUPERLOAD-MYFIRSTPROC)>>16,(VSUPERLOAD-MYFIRSTPROC)>>8&$FF,(VSUPERLOAD-MYFIRSTPROC)&$FF
        DC.B      $02,$7D                       ; $A0FA: VCMPFRM
        DC.B      $7E,$1F                       ; $A0FB: VNEWMAP
        DC.B      $05,$8D                       ; $A0FC: VCHECKLOAD
        DC.B      $3E,$87                       ; $A0FD: XTrimMeasure
        DC.B      $02,$AC                       ; $A0FE: XFindWord
        DC.B      $F9                           ; $A0FF: XFindLine
        DC.B      $00,$00                       ; the end
        DC.B      $00,$00                       ; not used: makes the length a multiple of 4
