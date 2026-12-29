; DSPTABLE.s
; The packed trap dispatch table (OS/DispTable.a)
; $01AA9C-$01AF1C
;
; This table gives the routine in the ROM for each A-trap. The header of the ROM has its offset at
; DISPOFF. At startup, InitDispatcher unpacks it to ToolTable and OSTable in RAM. The dispatcher
; (DSPATCH.s) uses only these 2 tables. Thus a patch can change an entry there. Of the 768 traps,
; 108 have no routine here, and go to BadTrap.
;
; AN EXAMPLE. The routine of $A8FF, GetFontName, is at $019D02. The entry of the next trap is $E3.
; The low 7 bits are $63, thus GetFNum is $63 * 2 = $C6 bytes after it, at $019DC8. The next entry
; is $7A,$43. As a number of 15 bits, $7A43 is negative. Thus FMSwapFont is $B7A bytes before
; GetFNum, at $01924E.
;
; VECTORS. Most entries from $A0BF to the end are vectors for the File Manager, the Resource
; Manager and TextEdit. The entry in OSTable is at $0400 + 4 * number. For example, the entry of
; $A0C1 is also the variable JGetBlock ($0704). The Cache routines jump through this address
; without a trap, and a patch can replace the routine.

DSPTABLE:
DISPTABLE:
RESTOP:
; The packed table of the trap routines. The first 512 entries are the Toolbox traps $A800-$A9FF,
; for ToolTable at $0E00. The next 256 entries are the OS traps $A000-$A0FF, for OSTable at $0400.
;
; An entry gives the address of the routine, usually as the distance from the routine of the entry
; before it. An entry without a routine does not change that address. The first byte shows the type
; of the entry:
;
;   $80         the trap has no routine. InitDispatcher keeps the address of the error routine in
;               the table in RAM.
;   $81-$FE     1 byte. The low 7 bits * 2 = the distance, only forward: 2 to 252 bytes.
;   $FF         5 bytes. The next 4 bytes are the offset of the routine in the ROM. The code uses
;               this for large distances.
;   $00-$7F     2 bytes. This is a number of 15 bits with a sign. The number * 2 = the distance:
;               -32768 to 32766 bytes.
;   $00,$00     the end of the table. Thus the distance 0 is not possible.
;
; This makes the 768 addresses (3072 bytes) fit into 1152 bytes. But if one routine moves,
; the distance in the next entry also changes.
;
; The 4 bytes of an offset are DC.B here: DC.L starts at an even address, and most offsets do not.
;
; Each row below has the trap, its name, and the name of its routine. Some traps have no name in
; Apple's files.
;
; 13 Toolbox traps from $A81A to $A854 go to a routine of the operating system, for example $A81A to
; GetZone. The trap with the same low byte from $A000 goes to the same routine: $A01A also goes to
; GetZone. The names in these rows are from later ROMs, which use the numbers for other routines.
; The source of 1994 gives the reason for them: some applications, such as OverVue, used the
; incorrect number, thus the Macintosh Plus kept these traps (Patches/ToolboxCastration.a:19-40). A
; patch of 1988 removes 12 of them from the table in RAM. It keeps $A832, because OverVue uses it.
;
; Apple: OS/TrapDispatcher/Dispatch.a:507-521 (the form of the table)

; The Toolbox traps.
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $A800 to $A807: no routine
        DC.B      $FF                           ; $A808 _InitProcMenu: InitProcMenu
        DC.B      0,(InitProcMenu-MYFIRSTPROC)>>16,(InitProcMenu-MYFIRSTPROC)>>8&$FF,(InitProcMenu-MYFIRSTPROC)&$FF
        DC.B      $80,$80,$80,$80               ; $A809 to $A80C: no routine
        DC.B      $0C,$9B                       ; $A80D _Count1Resources: Count1Resources
        DC.B      $95                           ; $A80E _Get1IxResource: Get1IndResource
        DC.B      $F3                           ; $A80F _Get1IxType: Get1IndType
        DC.B      $93                           ; $A810 _Unique1ID: Unique1ID
        DC.B      $1E,$62                       ; $A811 _TESelView: TESelView
        DC.B      $7F,$BB                       ; $A812 _TEPinScroll: TEPinScroll
        DC.B      $FC                           ; $A813 _TEAutoView: TEAutoView
        DC.B      $80                           ; $A814 _SetFractEnable: no routine. A bug: the code is at $019E42
        DC.B      $FF                           ; $A815 _SCSIDispatch: SCSIMgr
        DC.B      0,(SCSIMgr-MYFIRSTPROC)>>16,(SCSIMgr-MYFIRSTPROC)>>8&$FF,(SCSIMgr-MYFIRSTPROC)&$FF
        DC.B      $7F,$56                       ; $A816 _Pack8: Pack8
        DC.B      $68,$DD                       ; $A817 _CopyMask: CopyMask
        DC.B      $47,$15                       ; $A818 _FixATan2: FixATan2
        DC.B      $7D,$A7                       ; $A819 _XMunger: XMunger
        DC.B      $54,$68                       ; $A81A _HOpenResFile: GetZone
        DC.B      $83                           ; $A81B _HCreateResFile: SetZone
        DC.B      $1F,$46                       ; $A81C _Count1Types: Count1Types
        DC.B      $61,$03                       ; $A81D _InvalMenuBar: MaxMem
        DC.B      $D1                           ; $A81E _SaveRestoreBits: NewPtr
        DC.B      $1F,$03                       ; $A81F _Get1Resource: Get1Resource
        DC.B      $A2                           ; $A820 _Get1NamedResource: Get1NamedResource
        DC.B      $05,$38                       ; $A821 _MaxSizeRsrc: MaxSizeRsrc
        DC.B      $5B,$DF                       ; $A822 _ResourceDispatch: NwHandle
        DC.B      $91                           ; $A823 _AliasDispatch: DsposeHandle
        DC.B      $96                           ; $A824: SetHandleSize
        DC.B      $7F,$FA                       ; $A825 _MenuDispatch: GetHandleSize
        DC.B      $14,$D3                       ; $A826 _InsMenuItem: InsMenuItem
        DC.B      $12,$BA                       ; $A827 _HideDItem: HideDItem
        DC.B      $AF                           ; $A828 _ShowDItem: ShowDItem
        DC.B      $58,$94                       ; $A829 _LayerDispatch: HLock
        DC.B      $85                           ; $A82A _ComponentDispatch: HUnlock
        DC.B      $FF                           ; $A82B _Pack9: Pack9
        DC.B      0,(Pack9-MYFIRSTPROC)>>16,(Pack9-MYFIRSTPROC)>>8&$FF,(Pack9-MYFIRSTPROC)&$FF
        DC.B      $81                           ; $A82C _Pack10: Pack10
        DC.B      $81                           ; $A82D _Pack11: Pack11
        DC.B      $81                           ; $A82E _Pack12: Pack12
        DC.B      $81                           ; $A82F _Pack13: Pack13
        DC.B      $81                           ; $A830 _Pack14: Pack14
        DC.B      $81                           ; $A831 _Pack15: Pack15
        DC.B      $FF                           ; $A832: FlushEvents
        DC.B      0,(FlushEvents-MYFIRSTPROC)>>16,(FlushEvents-MYFIRSTPROC)>>8&$FF,(FlushEvents-MYFIRSTPROC)&$FF
        DC.B      $FF                           ; $A833 _ScrnBitMap: ScrnBitMap
        DC.B      0,(ScrnBitMap-MYFIRSTPROC)>>16,(ScrnBitMap-MYFIRSTPROC)>>8&$FF,(ScrnBitMap-MYFIRSTPROC)&$FF
        DC.B      $07,$48                       ; $A834 _SetFScaleDisable: SetFScaleDisable
        DC.B      $8B                           ; $A835 _FontMetrics: FontMetrics
        DC.B      $46,$7D                       ; $A836 _GetMaskTable: GetMaskTab
        DC.B      $04,$F4                       ; $A837 _MeasureText: MeasureText
        DC.B      $1F,$C4                       ; $A838 _CalcMask: CalcMask
        DC.B      $7F,$FC                       ; $A839 _SeedFill: SeedFill
        DC.B      $FF                           ; $A83A _ZoomWindow: ZoomWindow
        DC.B      0,(ZoomWindow-MYFIRSTPROC)>>16,(ZoomWindow-MYFIRSTPROC)>>8&$FF,(ZoomWindow-MYFIRSTPROC)&$FF
        DC.B      $B7                           ; $A83B _TrackBox: TrackBox
        DC.B      $31,$97                       ; $A83C _TEGetOffset: TEGetOffset
        DC.B      $77,$70                       ; $A83D _TEDispatch: TEDISPATCH
        DC.B      $7B,$00                       ; $A83E _TEStyleNew: TEStylNew
        DC.B      $7B,$ED                       ; $A83F _Long2Fix: Long2Fix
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
        DC.B      $52,$EE                       ; $A84C _UserDelay: CompactMem
        DC.B      $2D,$15                       ; $A84D _FixDiv: FixDiv
        DC.B      $80,$80                       ; $A84E to $A84F: no routine
        DC.B      $15,$82                       ; $A850 _InitCursor: InitCursor
        DC.B      $88                           ; $A851 _SetCursor: SetCursor
        DC.B      $8E                           ; $A852 _HideCursor: HideCursor
        DC.B      $83                           ; $A853 _ShowCursor: ShowCursor
        DC.B      $FF                           ; $A854 _FontDispatch: UprString
        DC.B      0,(UprString-MYFIRSTPROC)>>16,(UprString-MYFIRSTPROC)>>8&$FF,(UprString-MYFIRSTPROC)&$FF
        DC.B      $FF                           ; $A855 _ShieldCursor: ShieldCursor
        DC.B      0,(ShieldCursor-MYFIRSTPROC)>>16,(ShieldCursor-MYFIRSTPROC)>>8&$FF,(ShieldCursor-MYFIRSTPROC)&$FF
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
        DC.B      $80                           ; $A860 _WaitNextEvent: no routine
        DC.B      $8C                           ; $A861 _Random: Random
        DC.B      $A9                           ; $A862 _ForeColor: ForeColor
        DC.B      $82                           ; $A863 _BackColor: BackColor
        DC.B      $87                           ; $A864 _ColorBit: ColorBit
        DC.B      $00,$EA                       ; $A865 _GetPixel: GetPixel
        DC.B      $9A                           ; $A866 _StuffHex: StuffHex
        DC.B      $68,$5B                       ; $A867 _LongMul: LongMul
        DC.B      $9A                           ; $A868 _FixMul: FixMul
        DC.B      $00,$AD                       ; $A869 _FixRatio: FixRatio
        DC.B      $A1                           ; $A86A _HiWord: HiWord
        DC.B      $7F,$FC                       ; $A86B _LoWord: LoWord
        DC.B      $89                           ; $A86C _FixRound: FixRound
        DC.B      $17,$F6                       ; $A86D _InitPort: InitPort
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
        DC.B      $05,$00                       ; $A890 _StdLine: StdLine
        DC.B      $C9                           ; $A891 _LineTo: LineTo
        DC.B      $8B                           ; $A892 _Line: Line
        DC.B      $8C                           ; $A893 _MoveTo: MoveTo
        DC.B      $86                           ; $A894 _Move: MOVE
        DC.B      $80                           ; $A895 _ShutDown: no routine
        DC.B      $C6                           ; $A896 _HidePen: HidePen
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
        DC.B      $80                           ; $A8B5 _ScriptUtil: no routine
        DC.B      $9D                           ; $A8B6 _StdOval: StdOval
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
        DC.B      $0A,$58                       ; $A8CF _PackBits: PackBits
        DC.B      $C8                           ; $A8D0 _UnpackBits: UnpackBits
        DC.B      $75,$E7                       ; $A8D1 _StdRgn: StdRgn
        DC.B      $B3                           ; $A8D2 _FrameRgn: FrameRgn
        DC.B      $82                           ; $A8D3 _PaintRgn: PaintRgn
        DC.B      $82                           ; $A8D4 _EraseRgn: EraseRgn
        DC.B      $82                           ; $A8D5 _InverRgn: InvertRgn
        DC.B      $82                           ; $A8D6 _FillRgn: FillRgn
        DC.B      $80                           ; $A8D7 _BitMapRgn: no routine
        DC.B      $F1                           ; $A8D8 _NewRgn: NewRgn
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
        DC.B      $63,$D7                       ; $A8EA _SetStdProcs: SetStdProcs
        DC.B      $1F,$FB                       ; $A8EB _StdBits: StdBits
        DC.B      $00,$BF                       ; $A8EC _CopyBits: CopyBits
        DC.B      $61,$60                       ; $A8ED _StdTxMeas: StdTxMeas
        DC.B      $26,$13                       ; $A8EE _StdGetPic: StdGetPic
        DC.B      $7A,$AF                       ; $A8EF _ScrollRect: ScrollRect
        DC.B      $05,$64                       ; $A8F0 _StdPutPic: StdPutPic
        DC.B      $7F,$BD                       ; $A8F1 _StdComment: StdComment
        DC.B      $00,$83                       ; $A8F2 _PicComment: PicComment
        DC.B      $8B                           ; $A8F3 _OpenPicture: OpenPicture
        DC.B      $DE                           ; $A8F4 _ClosePicture: ClosePicture
        DC.B      $9E                           ; $A8F5 _KillPicture: KillPicture
        DC.B      $84                           ; $A8F6 _DrawPicture: DrawPicture
        DC.B      $80                           ; $A8F7 _Layout: no routine
        DC.B      $05,$1B                       ; $A8F8 _ScalePt: ScalePt
        DC.B      $AC                           ; $A8F9 _MapPt: MapPt
        DC.B      $B1                           ; $A8FA _MapRect: MapRect
        DC.B      $6E,$18                       ; $A8FB _MapRgn: MapRgn
        DC.B      $7C,$76                       ; $A8FC _MapPoly: MapPoly
        DC.B      $62,$B3                       ; $A8FD _PrGlue: PrGlue
        DC.B      $34,$BB                       ; $A8FE _InitFonts: FontManager
        DC.B      $05,$D9                       ; $A8FF _GetFName: GetFontName
        DC.B      $E3                           ; $A900 _GetFNum: GetFNum
        DC.B      $7A,$43                       ; $A901 _FMSwapFont: FMSwapFont
        DC.B      $05,$88                       ; $A902 _RealFont: RealFont
        DC.B      $D7                           ; $A903 _SetFontLock: SetFontLock
        DC.B      $FF                           ; $A904 _DrawGrowIcon: DrawGrowIcon
        DC.B      0,(DrawGrowIcon-MYFIRSTPROC)>>16,(DrawGrowIcon-MYFIRSTPROC)>>8&$FF,(DrawGrowIcon-MYFIRSTPROC)&$FF
        DC.B      $7E,$6A                       ; $A905 _DragGrayRgn: DragGrayRgn
        DC.B      $79,$75                       ; $A906 _NewString: NewString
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
        DC.B      $CA                           ; $A912 _InitWindows: InitWindows
        DC.B      $E7                           ; $A913 _NewWindow: NewWindow
        DC.B      $00,$E1                       ; $A914 _DisposWindow: DisposeWindow
        DC.B      $87                           ; $A915 _ShowWindow: ShowWindow
        DC.B      $94                           ; $A916 _HideWindow: HideWindow
        DC.B      $95                           ; $A917 _GetWRefCon: GetWRefCon
        DC.B      $87                           ; $A918 _SetWRefCon: SetWRefCon
        DC.B      $8E                           ; $A919 _GetWTitle: GetWTitle
        DC.B      $8C                           ; $A91A _SetWTitle: SetWTitle
        DC.B      $ED                           ; $A91B _MoveWindow: MoveWindow
        DC.B      $00,$9C                       ; $A91C _HiliteWindow: HiliteWindow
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
        DC.B      $00,$94                       ; $A927 _InvalRgn: InvalRgn
        DC.B      $A3                           ; $A928 _InvalRect: InvalRect
        DC.B      $8F                           ; $A929 _ValidRgn: ValidRgn
        DC.B      $82                           ; $A92A _ValidRect: ValidRect
        DC.B      $82                           ; $A92B _GrowWindow: GrowWindow
        DC.B      $00,$84                       ; $A92C _FindWindow: FindWindow
        DC.B      $7B,$15                       ; $A92D _CloseWindow: CloseWindow
        DC.B      $00,$86                       ; $A92E _SetWindowPic: SetWindowPic
        DC.B      $83                           ; $A92F _GetWindowPic: GetWindowPic
        DC.B      $05,$47                       ; $A930 _InitMenus: InitMenus
        DC.B      $03,$3D                       ; $A931 _NewMenu: NewMenu
        DC.B      $7E,$E1                       ; $A932 _DisposMenu: DisposeMenu
        DC.B      $01,$47                       ; $A933 _AppendMenu: AppendMenu
        DC.B      $7C,$E8                       ; $A934 _ClearMenuBar: ClearMenuBar
        DC.B      $88                           ; $A935 _InsertMenu: InsertMenu
        DC.B      $BE                           ; $A936 _DeleteMenu: DeleteMenu
        DC.B      $A6                           ; $A937 _DrawMenuBar: DrawMenuBar
        DC.B      $88                           ; $A938 _HiliteMenu: HiliteMenu
        DC.B      $A6                           ; $A939 _EnableItem: EnableItem
        DC.B      $8E                           ; $A93A _DisableItem: DisableItem
        DC.B      $01,$17                       ; $A93B _GetMenuBar: GetMenuBar
        DC.B      $8A                           ; $A93C _SetMenuBar: SetMenuBar
        DC.B      $7F,$01                       ; $A93D _MenuSelect: MenuSelect
        DC.B      $01,$B3                       ; $A93E _MenuKey: MenuKey
        DC.B      $7F,$E4                       ; $A93F _GetItmIcon: GetItemIcon
        DC.B      $82                           ; $A940 _SetItmIcon: SetItemIcon
        DC.B      $82                           ; $A941 _GetItmStyle: GetItemStyle
        DC.B      $82                           ; $A942 _SetItmStyle: SetItemStyle
        DC.B      $82                           ; $A943 _GetItmMark: GetItemMark
        DC.B      $82                           ; $A944 _SetItmMark: SetItemMark
        DC.B      $82                           ; $A945 _CheckItem: CheckItem
        DC.B      $CE                           ; $A946 _GetItem: GetItem
        DC.B      $01,$38                       ; $A947 _SetItem: SETITEM
        DC.B      $7E,$E2                       ; $A948 _CalcMenuSize: CalcMenuSize
        DC.B      $00,$F5                       ; $A949 _GetMHandle: GETMHANDLE
        DC.B      $CC                           ; $A94A _SetMFlash: SETMENUFLASH
        DC.B      $00,$82                       ; $A94B _PlotIcon: PlotIcon
        DC.B      $7D,$44                       ; $A94C _FlashMenuBar: FlashMenuBar
        DC.B      $02,$3F                       ; $A94D _AddResMenu: AddResMenu
        DC.B      $FF                           ; $A94E _PinRect: PinRect
        DC.B      0,(PinRect-MYFIRSTPROC)>>16,(PinRect-MYFIRSTPROC)>>8&$FF,(PinRect-MYFIRSTPROC)&$FF
        DC.B      $FF                           ; $A94F _DeltaPoint: DeltaPoint
        DC.B      0,(DeltaPoint-MYFIRSTPROC)>>16,(DeltaPoint-MYFIRSTPROC)>>8&$FF,(DeltaPoint-MYFIRSTPROC)&$FF
        DC.B      $09,$D0                       ; $A950 _CountMItems: CountMItems
        DC.B      $7F,$95                       ; $A951 _InsertResMenu: InsrtResMenu
        DC.B      $7F,$BB                       ; $A952 _DelMenuItem: DELMENUITEM
        DC.B      $03,$44                       ; $A953 _UpdtControl: UpdtControls
        DC.B      $7D,$98                       ; $A954 _NewControl: NewControl
        DC.B      $00,$8C                       ; $A955 _DisposControl: DisposeControl
        DC.B      $92                           ; $A956 _KillControls: KillControls
        DC.B      $8E                           ; $A957 _ShowControl: ShowControl
        DC.B      $8F                           ; $A958 _HideControl: HIDECONTROL
        DC.B      $8D                           ; $A959 _MoveControl: MoveControl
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
        DC.B      $FF                           ; $A96E _Dequeue: Dequeue
        DC.B      0,(Dequeue-MYFIRSTPROC)>>16,(Dequeue-MYFIRSTPROC)>>8&$FF,(Dequeue-MYFIRSTPROC)&$FF
        DC.B      $7F,$ED                       ; $A96F _Enqueue: Enqueue
        DC.B      $FF                           ; $A970 _GetNextEvent: GetNextEvent
        DC.B      0,(GetNextEvent-MYFIRSTPROC)>>16,(GetNextEvent-MYFIRSTPROC)>>8&$FF,(GetNextEvent-MYFIRSTPROC)&$FF
        DC.B      $7F,$FE                       ; $A971 _EventAvail: EventAvail
        DC.B      $7F,$D2                       ; $A972 _GetMouse: GetMouse
        DC.B      $8B                           ; $A973 _StillDown: StillDown
        DC.B      $7F,$CB                       ; $A974 _Button: Button
        DC.B      $89                           ; $A975 _TickCount: TickCount
        DC.B      $7F,$E9                       ; $A976 _GetKeys: GetKeys
        DC.B      $D7                           ; $A977 _WaitMouseUp: WaitMouseUp
        DC.B      $1E,$7C                       ; $A978 _UpdtDialog: UpdtDialog
        DC.B      $ED                           ; $A979 _CouldDialog: CouldDialog
        DC.B      $B1                           ; $A97A _FreeDialog: FreeDialog
        DC.B      $7D,$7B                       ; $A97B _InitDialogs: InitDialogs
        DC.B      $00,$EF                       ; $A97C _GetNewDialog: GetNewDialog
        DC.B      $9C                           ; $A97D _NewDialog: NewDialog
        DC.B      $02,$3F                       ; $A97E _SelIText: SelIText
        DC.B      $7E,$0D                       ; $A97F _IsDialogEvent: IsDialogEvent
        DC.B      $9D                           ; $A980 _DialogSelect: DialogSelect
        DC.B      $E7                           ; $A981 _DrawDialog: DrawDialog
        DC.B      $9B                           ; $A982 _CloseDialog: CloseDialog
        DC.B      $C3                           ; $A983 _DisposDialog: DisposDialog
        DC.B      $01,$A7                       ; $A984 _FindDItem: FindDItem
        DC.B      $7C,$81                       ; $A985 _Alert: Alert
        DC.B      $7F,$FA                       ; $A986 _StopAlert: StopAlert
        DC.B      $82                           ; $A987 _NoteAlert: NoteAlert
        DC.B      $82                           ; $A988 _CautionAlert: CautionAlert
        DC.B      $01,$FC                       ; $A989 _CouldAlert: CouldAlert
        DC.B      $B1                           ; $A98A _FreeAlert: FreeAlert
        DC.B      $A9                           ; $A98B _ParamText: ParamText
        DC.B      $92                           ; $A98C _ErrorSound: ErrorSound
        DC.B      $84                           ; $A98D _GetDItem: GetDItem
        DC.B      $A3                           ; $A98E _SetDItem: SetDItem
        DC.B      $AB                           ; $A98F _SetIText: SetIText
        DC.B      $7F,$F0                       ; $A990 _GetIText: GetIText
        DC.B      $7E,$8B                       ; $A991 _ModalDialog: ModalDialog
        DC.B      $7C,$2A                       ; $A992 _DetachResource: DetachResource
        DC.B      $DC                           ; $A993 _SetResPurge: SetResPurge
        DC.B      $95                           ; $A994 _CurResFile: CurResFile
        DC.B      $77,$24                       ; $A995 _InitResources: InitResources
        DC.B      $01,$C5                       ; $A996 _RsrcZoneInit: RsrcZoneInit
        DC.B      $F4                           ; $A997 _OpenResFile: OpenResFile
        DC.B      $A2                           ; $A998 _UseResFile: UseResFile
        DC.B      $E6                           ; $A999 _UpdateResFile: UpdateResFile
        DC.B      $01,$72                       ; $A99A _CloseResFile: CloseResFile
        DC.B      $04,$A4                       ; $A99B _SetResLoad: SetResLoad
        DC.B      $7B,$AE                       ; $A99C _CountResources: CountResources
        DC.B      $95                           ; $A99D _GetIndResource: GetIndResource
        DC.B      $CE                           ; $A99E _CountTypes: CountTypes
        DC.B      $A5                           ; $A99F _GetIndType: GetIndType
        DC.B      $B2                           ; $A9A0 _GetResource: GetResource
        DC.B      $A2                           ; $A9A1 _GetNamedResource: GetNamedResource
        DC.B      $02,$D6                       ; $A9A2 _LoadResource: LoadResource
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
        DC.B      $79,$7F                       ; $A9B1 _CreateResFile: CreateResFile
        DC.B      $12,$3D                       ; $A9B2 _SystemEvent: SystemEvent
        DC.B      $EB                           ; $A9B3 _SystemClick: SystemClick
        DC.B      $EA                           ; $A9B4 _SystemTask: SystemTask
        DC.B      $BE                           ; $A9B5 _SystemMenu: SystemMenu
        DC.B      $BB                           ; $A9B6 _OpenDeskAcc: OpenDeskAcc
        DC.B      $A7                           ; $A9B7 _CloseDeskAcc: CloseDeskAcc
        DC.B      $8D                           ; $A9B8 _GetPattern: GetPattern
        DC.B      $8D                           ; $A9B9 _GetCursor: GetCursor
        DC.B      $84                           ; $A9BA _GetString: GetString
        DC.B      $84                           ; $A9BB _GetIcon: GetIcon
        DC.B      $84                           ; $A9BC _GetPicture: GetPicture
        DC.B      $84                           ; $A9BD _GetNewWindow: GetNewWindow
        DC.B      $AD                           ; $A9BE _GetNewControl: GetNewControl
        DC.B      $A8                           ; $A9BF _GetRMenu: GetMenu
        DC.B      $BF                           ; $A9C0 _GetNewMBar: GetNewMBar
        DC.B      $6E,$9C                       ; $A9C1 _UniqueID: UniqueID
        DC.B      $10,$68                       ; $A9C2 _SysEdit: SystemEdit
        DC.B      $FF                           ; $A9C3 _KeyTrans: KeyTrans
        DC.B      0,(KeyTrans-MYFIRSTPROC)>>16,(KeyTrans-MYFIRSTPROC)>>8&$FF,(KeyTrans-MYFIRSTPROC)&$FF
        DC.B      $FF                           ; $A9C4 _OpenRFPerm: OpenRFPerm
        DC.B      0,(OpenRFPerm-MYFIRSTPROC)>>16,(OpenRFPerm-MYFIRSTPROC)>>8&$FF,(OpenRFPerm-MYFIRSTPROC)&$FF
        DC.B      $08,$50                       ; $A9C5 _RsrcMapEntry: RsrcMapEntry
        DC.B      $FF                           ; $A9C6 _Secs2Date: Secs2Date
        DC.B      0,(Secs2Date-MYFIRSTPROC)>>16,(Secs2Date-MYFIRSTPROC)>>8&$FF,(Secs2Date-MYFIRSTPROC)&$FF
        DC.B      $BC                           ; $A9C7 _Date2Secs: Date2Secs
        DC.B      $FF                           ; $A9C8 _SysBeep: SystemBeep
        DC.B      0,(SystemBeep-MYFIRSTPROC)>>16,(SystemBeep-MYFIRSTPROC)>>8&$FF,(SystemBeep-MYFIRSTPROC)&$FF
        DC.B      $74,$E9                       ; $A9C9 _SysError: SystemError
        DC.B      $7F,$1A                       ; $A9CA _PutIcon: PutIcon
        DC.B      $FF                           ; $A9CB _TEGetText: TEGetText
        DC.B      0,(TEGetText-MYFIRSTPROC)>>16,(TEGetText-MYFIRSTPROC)>>8&$FF,(TEGetText-MYFIRSTPROC)&$FF
        DC.B      $86                           ; $A9CC _TEInit: TEInit
        DC.B      $93                           ; $A9CD _TEDispose: TEDispose
        DC.B      $9E                           ; $A9CE _TextBox: TextBox
        DC.B      $E5                           ; $A9CF _TESetText: TESetText
        DC.B      $00,$81                       ; $A9D0 _TECalText: TECalText
        DC.B      $B2                           ; $A9D1 _TESetSelect: TESetSelect
        DC.B      $96                           ; $A9D2 _TENew: TENew
        DC.B      $00,$A3                       ; $A9D3 _TEUpdate: TEUpdate
        DC.B      $97                           ; $A9D4 _TEClick: TEClick
        DC.B      $04,$8C                       ; $A9D5 _TECopy: TECopy
        DC.B      $E7                           ; $A9D6 _TECut: TECut
        DC.B      $88                           ; $A9D7 _TEDelete: TEDELETE
        DC.B      $02,$F2                       ; $A9D8 _TEActivate: TEActivate
        DC.B      $91                           ; $A9D9 _TEDeactivate: TEDeactivate
        DC.B      $8B                           ; $A9DA _TEIdle: TEIdle
        DC.B      $94                           ; $A9DB _TEPaste: TEPASTE
        DC.B      $01,$8F                       ; $A9DC _TEKey: TEKey
        DC.B      $00,$88                       ; $A9DD _TEScroll: TEScroll
        DC.B      $7F,$61                       ; $A9DE _TEInsert: TEInsert
        DC.B      $00,$8C                       ; $A9DF _TESetJust: TESetJust
        DC.B      $6E,$23                       ; $A9E0 _Munger: Munger
        DC.B      $00,$B2                       ; $A9E1 _HandToHand: HandToHand
        DC.B      $94                           ; $A9E2 _PtrToXHand: PtrToXHand
        DC.B      $84                           ; $A9E3 _PtrToHand: PtrToHand
        DC.B      $8D                           ; $A9E4 _HandAndHand: HandAndHand
        DC.B      $FF                           ; $A9E5 _InitPack: InitPack
        DC.B      0,(InitPack-MYFIRSTPROC)>>16,(InitPack-MYFIRSTPROC)>>8&$FF,(InitPack-MYFIRSTPROC)&$FF
        DC.B      $91                           ; $A9E6 _InitAllPacks: InitAllPacks
        DC.B      $C1                           ; $A9E7 _Pack0: Pack0
        DC.B      $81                           ; $A9E8 _Pack1: Pack1
        DC.B      $81                           ; $A9E9 _Pack2: Pack2
        DC.B      $81                           ; $A9EA _Pack3: Pack3
        DC.B      $81                           ; $A9EB _FP68K: PACK4
        DC.B      $81                           ; $A9EC _Elems68K: PACK5
        DC.B      $81                           ; $A9ED _Pack6: Pack6
        DC.B      $81                           ; $A9EE _DECSTR68K: Pack7
        DC.B      $FF                           ; $A9EF _PtrAndHand: PtrAndHand
        DC.B      0,(PtrAndHand-MYFIRSTPROC)>>16,(PtrAndHand-MYFIRSTPROC)>>8&$FF,(PtrAndHand-MYFIRSTPROC)&$FF
        DC.B      $4D,$87                       ; $A9F0 _LoadSeg: LoadSeg
        DC.B      $C5                           ; $A9F1 _UnLoadSeg: UnloadSeg
        DC.B      $C1                           ; $A9F2 _Launch: LAUNCH
        DC.B      $7F,$FD                       ; $A9F3 _Chain: Chain
        DC.B      $00,$C4                       ; $A9F4 _ExitToShell: ExitToShell
        DC.B      $9B                           ; $A9F5 _GetAppParms: GetAppParms
        DC.B      $21,$70                       ; $A9F6 _GetResFileAttrs: GetResFileAttrs
        DC.B      $86                           ; $A9F7 _SetResFileAttrs: SetResFileAttrs
        DC.B      $0F,$A9                       ; $A9F8 _MethodDispatch: MethodDispatch
        DC.B      $14,$2F                       ; $A9F9 _InfoScrap: InfoScrap
        DC.B      $BD                           ; $A9FA _UnlodeScrap: UnloadScrap
        DC.B      $9A                           ; $A9FB _LodeScrap: LoadScrap
        DC.B      $9A                           ; $A9FC _ZeroScrap: ZeroScrap
        DC.B      $A6                           ; $A9FD _GetScrap: GetScrap
        DC.B      $B8                           ; $A9FE _PutScrap: PutScrap
        DC.B      $80                           ; $A9FF _Debugger: no routine

; The OS traps. The flags of the trap word are not in these numbers.
        DC.B      $FF                           ; $A000 _Open: OPEN
        DC.B      0,(OPEN-MYFIRSTPROC)>>16,(OPEN-MYFIRSTPROC)>>8&$FF,(OPEN-MYFIRSTPROC)&$FF
        DC.B      $00,$D1                       ; $A001 _Close: CLOSE
        DC.B      $9C                           ; $A002 _Read: Read
        DC.B      $B8                           ; $A003 _Write: WRITE
        DC.B      $8A                           ; $A004 _Control: Control
        DC.B      $87                           ; $A005 _Status: Status
        DC.B      $93                           ; $A006 _KillIO: KillIO
        DC.B      $10,$4F                       ; $A007 _GetVolInfo: GETVOLINFO
        DC.B      $04,$E5                       ; $A008 _Create: FILECREATE
        DC.B      $01,$15                       ; $A009 _Delete: FILEDELETE
        DC.B      $7E,$07                       ; $A00A _OpenRF: OpenRF
        DC.B      $02,$34                       ; $A00B _Rename: RENAME
        DC.B      $03,$36                       ; $A00C _GetFileInfo: GETFILEINFO
        DC.B      $7E,$FA                       ; $A00D _SetFileInfo: SETFILEINFO
        DC.B      $76,$5F                       ; $A00E _UnmountVol: UnMountVol
        DC.B      $7C,$08                       ; $A00F _MountVol: MOUNTVOL
        DC.B      $13,$7F                       ; $A010 _Allocate: FILEALLOC
        DC.B      $7F,$55                       ; $A011 _GetEOF: GetEOF
        DC.B      $00,$C3                       ; $A012 _SetEOF: SETEOF
        DC.B      $70,$85                       ; $A013 _FlushVol: FLUSHVOL
        DC.B      $02,$4A                       ; $A014 _GetVol: GetVol
        DC.B      $A8                           ; $A015 _SetVol: SETVOL
        DC.B      $77,$A4                       ; $A016 _FInitQueue: FInitQueue
        DC.B      $05,$5C                       ; $A017 _Eject: EJECT
        DC.B      $0D,$26                       ; $A018 _GetFPos: GetFPos
        DC.B      $1D,$34                       ; $A019 _InitZone: InitZone
        DC.B      $CD                           ; $A01A _GetZone: GetZone
        DC.B      $83                           ; $A01B _SetZone: SetZone
        DC.B      $B5                           ; $A01C _FreeMem: FreeMem
        DC.B      $94                           ; $A01D _MaxMem: MaxMem
        DC.B      $D1                           ; $A01E _NewPtr: NewPtr
        DC.B      $8E                           ; $A01F _DisposPtr: DisposePtr
        DC.B      $90                           ; $A020 _SetPtrSize: SetPtrSize
        DC.B      $7F,$FB                       ; $A021 _GetPtrSize: GetPtrSize
        DC.B      $A3                           ; $A022 _NewHandle: NwHandle
        DC.B      $91                           ; $A023 _DisposHandle: DsposeHandle
        DC.B      $96                           ; $A024 _SetHandleSize: SetHandleSize
        DC.B      $7F,$FA                       ; $A025 _GetHandleSize: GetHandleSize
        DC.B      $8F                           ; $A026 _HandleZone: HandleZone
        DC.B      $9F                           ; $A027 _ReallocHandle: ReallocHandle
        DC.B      $7F,$E5                       ; $A028 _RecoverHandle: RecoverHandle
        DC.B      $BD                           ; $A029 _HLock: HLock
        DC.B      $85                           ; $A02A _HUnlock: HUnlock
        DC.B      $7F,$D1                       ; $A02B _EmptyHandle: EmptyHandle
        DC.B      $7E,$6B                       ; $A02C _InitApplZone: InitApplZone
        DC.B      $00,$E0                       ; $A02D _SetApplLimit: SetApplLimit
        DC.B      $06,$81                       ; $A02E _BlockMove: BlockMove
        DC.B      $46,$2D                       ; $A02F _PostEvent: Events
        DC.B      $BC                           ; $A030 _OSEventAvail: OSEventAvail
        DC.B      $C4                           ; $A031 _GetOSEvent: GetOSEvent
        DC.B      $8F                           ; $A032 _FlushEvents: FlushEvents
        DC.B      $76,$26                       ; $A033 _VInstall: VInstall
        DC.B      $A8                           ; $A034 _VRemove: VRemove
        DC.B      $11,$10                       ; $A035 _OffLine: OFFLINE
        DC.B      $2C,$7C                       ; $A036 _MoreMasters: MoreMasters
        DC.B      $7A,$11                       ; $A037: ReadParam
        DC.B      $8D                           ; $A038 _WriteParam: WriteParam
        DC.B      $90                           ; $A039 _ReadDateTime: ReadDateTime
        DC.B      $85                           ; $A03A _SetDateTime: SetDateTime
        DC.B      $84                           ; $A03B _Delay: Delay
        DC.B      $89                           ; $A03C _CmpString: CmpString
        DC.B      $4B,$18                       ; $A03D _DrvrInstall: DrvrInstall
        DC.B      $AF                           ; $A03E _DrvrRemove: DrvrRemove
        DC.B      $37,$23                       ; $A03F _InitUtil: InitUtil
        DC.B      $02,$11                       ; $A040 _ResrvMem: ResrvMem
        DC.B      $5F,$01                       ; $A041 _SetFilLock: SetFilLock
        DC.B      $85                           ; $A042 _RstFilLock: RSTFILLOCK
        DC.B      $7F,$DF                       ; $A043 _SetFilType: SETFILTYPE
        DC.B      $03,$5F                       ; $A044 _SetFPos: SetFPos
        DC.B      $01,$1A                       ; $A045 _FlushFile: FlushFile
        DC.B      $60,$D2                       ; $A046 _GetTrapAddress: GetTrapAddress
        DC.B      $7F,$D8                       ; $A047 _SetTrapAddress: SetTrapAddress
        DC.B      $3C,$7B                       ; $A048 _PtrZone: PtrZone
        DC.B      $00,$94                       ; $A049 _HPurge: HPurge
        DC.B      $85                           ; $A04A _HNoPurge: HNoPurge
        DC.B      $7F,$0D                       ; $A04B _SetGrowZone: SetGrowZone
        DC.B      $7F,$A7                       ; $A04C _CompactMem: CompactMem
        DC.B      $98                           ; $A04D _PurgeMem: PurgeMem
        DC.B      $46,$FC                       ; $A04E _AddDrive: AddDrive
        DC.B      $34,$40                       ; $A04F _RDrvrInstall: InstallRDrivers
        DC.B      $EC                           ; $A050 _RelString: RelString
        DC.B      $03,$0A                       ; $A051 _ReadXPRam: ReadXPRAM
        DC.B      $85                           ; $A052 _WriteXPRam: WriteXPRAM
        DC.B      $AA                           ; $A053: ClkNoMem
        DC.B      $7D,$01                       ; $A054 _UprString: UprString
        DC.B      $05,$87                       ; $A055 _StripAddress: StripAddress
        DC.B      $80                           ; $A056 _LwrString: no routine
        DC.B      $7D,$C1                       ; $A057 _SetApplBase: SetApplBase
        DC.B      $FF                           ; $A058 _InsTime: InsTime
        DC.B      0,(InsTime-MYFIRSTPROC)>>16,(InsTime-MYFIRSTPROC)>>8&$FF,(InsTime-MYFIRSTPROC)&$FF
        DC.B      $87                           ; $A059 _RmvTime: RmvTime
        DC.B      $8D                           ; $A05A _PrimeTime: PrimeTime
        DC.B      $80,$80,$80,$80,$80           ; $A05B to $A05F: no routine
        DC.B      $FF                           ; $A060 _FSDispatch: TURBOFS
        DC.B      0,(TURBOFS-MYFIRSTPROC)>>16,(TURBOFS-MYFIRSTPROC)>>8&$FF,(TURBOFS-MYFIRSTPROC)&$FF
        DC.B      $31,$16                       ; $A061 _MaxBlock: MaxBlock
        DC.B      $AD                           ; $A062 _PurgeSpace: PurgeSpace
        DC.B      $D4                           ; $A063 _MaxApplZone: MaxApplZone
        DC.B      $01,$0A                       ; $A064 _MoveHHi: MoveHHi
        DC.B      $7E,$EC                       ; $A065 _StackSpace: StackSpace
        DC.B      $D2                           ; $A066 _NewEmptyHandle: NewEmptyHandle
        DC.B      $00,$94                       ; $A067 _HSetRBit: HRSRC
        DC.B      $85                           ; $A068 _HClrRBit: HNoRSRC
        DC.B      $8E                           ; $A069 _HGetState: HGetFlags
        DC.B      $87                           ; $A06A _HSetState: HSetFlags
        DC.B      $FF                           ; $A06B _TestManager: TestManager
        DC.B      0,(TestManager-MYFIRSTPROC)>>16,(TestManager-MYFIRSTPROC)>>8&$FF,(TestManager-MYFIRSTPROC)&$FF
        DC.B      $76,$E5                       ; $A06C _InitFS: InitFS
        DC.B      $F5                           ; $A06D _InitEvents: InitEvents
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $A06E to $A075: no routine
        DC.B      $80                           ; $A076 _SIntRemove: no routine
        DC.B      $18,$47                       ; $A077 _CountADBs: CountADBs
        DC.B      $8D                           ; $A078 _GetIndADB: GetIndADB
        DC.B      $96                           ; $A079 _GetADBInfo: GetADBInfo
        DC.B      $83                           ; $A07A _SetADBInfo: SetADBInfo
        DC.B      $7F,$A0                       ; $A07B _ADBReInit: ADBReinit
        DC.B      $7E,$01                       ; $A07C _ADBOp: ADBOp
        DC.B      $6A,$24                       ; $A07D _GetDefaultStartup: GetDefaultStartup
        DC.B      $85                           ; $A07E _SetDefaultStartup: SetDefaultStartup
        DC.B      $85                           ; $A07F _InternalWait: InternalWait
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $A080 to $A087: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $A088 to $A08F: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $A090 to $A097: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $A098 to $A09F: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $A0A0 to $A0A7: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $A0A8 to $A0AF: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $A0B0 to $A0B7: no routine
        DC.B      $80,$80,$80,$80,$80,$80       ; $A0B8 to $A0BD: no routine
        DC.B      $FF                           ; $A0BE _AsyncPatch: AsyncPatch
        DC.B      0,(AsyncPatch-MYFIRSTPROC)>>16,(AsyncPatch-MYFIRSTPROC)>>8&$FF,(AsyncPatch-MYFIRSTPROC)&$FF
        DC.B      $6A,$5D                       ; $A0BF: VLG2PHYS
        DC.B      $10,$C7                       ; $A0C0: VFLUSHCACHE
        DC.B      $F5                           ; $A0C1: VGETBLOCK
        DC.B      $01,$22                       ; $A0C2: VMARKBLOCK
        DC.B      $8B                           ; $A0C3: VRELBLOCK
        DC.B      $EC                           ; $A0C4: VTRASHBLOCKS
        DC.B      $7F,$BD                       ; $A0C5: VTRASHVBLKS
        DC.B      $FD                           ; $A0C6: VCACHEWRIP
        DC.B      $7F,$EA                       ; $A0C7: VCACHERDIP
        DC.B      $F5                           ; $A0C8: VBASICIO
        DC.B      $BD                           ; $A0C9: VRDBLOCKS
        DC.B      $A7                           ; $A0CA: VWRBLOCKS
        DC.B      $89                           ; $A0CB: VSETUPTAGS
        DC.B      $74,$B2                       ; $A0CC: VBTCLOSE
        DC.B      $A0                           ; $A0CD: VBTDELETE
        DC.B      $00,$D9                       ; $A0CE: VBTFLUSH
        DC.B      $B2                           ; $A0CF: VBTGETRECORD
        DC.B      $DC                           ; $A0D0: VBTINSERT
        DC.B      $01,$50                       ; $A0D1: VBTOPEN
        DC.B      $DC                           ; $A0D2: VBTSEARCH
        DC.B      $C5                           ; $A0D3: VBTUPDATE
        DC.B      $03,$61                       ; $A0D4: VGETNODE
        DC.B      $00,$E6                       ; $A0D5: VRELNODE
        DC.B      $7B,$EA                       ; $A0D6: VALLOCNODE
        DC.B      $00,$C2                       ; $A0D7: VFREENODE
        DC.B      $7F,$89                       ; $A0D8: VEXTBTFILE
        DC.B      $75,$E1                       ; $A0D9: VDEALLOCFILE
        DC.B      $EA                           ; $A0DA: VEXTENDFILE
        DC.B      $01,$1E                       ; $A0DB: VTRUNCATEFILE
        DC.B      $04,$04                       ; $A0DC: VCMSETUP
        DC.B      $80                           ; $A0DD _PPC: no routine
        DC.B      $68,$3D                       ; $A0DE: VDTRMV1
        DC.B      $10,$D0                       ; $A0DF: VBLKALLOC
        DC.B      $00,$AD                       ; $A0E0: VBLKDEALLOC
        DC.B      $73,$71                       ; $A0E1: VFILEOPEN
        DC.B      $00,$A4                       ; $A0E2: VPERMSSNCHK
        DC.B      $04,$18                       ; $A0E3: VFNDFILNAME
        DC.B      $04,$E7                       ; $A0E4: VRFNCALL
        DC.B      $00,$EF                       ; $A0E5: VADJEOF
        DC.B      $FF                           ; $A0E6: VPIXEL2CHAR
        DC.B      0,(VPIXEL2CHAR-MYFIRSTPROC)>>16,(VPIXEL2CHAR-MYFIRSTPROC)>>8&$FF,(VPIXEL2CHAR-MYFIRSTPROC)&$FF
        DC.B      $02,$D6                       ; $A0E7: VCHAR2PIXEL
        DC.B      $80,$80,$80,$80,$80,$80       ; $A0E8 to $A0ED: no routine
        DC.B      $FF                           ; $A0EE: VCKEXTFS
        DC.B      0,(VCKEXTFS-MYFIRSTPROC)>>16,(VCKEXTFS-MYFIRSTPROC)>>8&$FF,(VCKEXTFS-MYFIRSTPROC)&$FF
        DC.B      $88                           ; $A0EF: VDTRMV3
        DC.B      $7E,$72                       ; $A0F0: VBMCHK
        DC.B      $10,$4E                       ; $A0F1: VTSTMOD
        DC.B      $09,$88                       ; $A0F2: VLOCCREC
        DC.B      $05,$F2                       ; $A0F3: VTREESEARCH
        DC.B      $75,$4E                       ; $A0F4: VMAPFBLOCK
        DC.B      $00,$F8                       ; $A0F5: VXFSEARCH
        DC.B      $7D,$6E                       ; $A0F6: VREADBM
        DC.B      $68,$DA                       ; $A0F7: DoEject
        DC.B      $2A,$31                       ; $A0F8: VSEGSTACK
        DC.B      $20,$08                       ; $A0F9: VSUPERLOAD
        DC.B      $02,$88                       ; $A0FA: VCMPFRM
        DC.B      $7E,$19                       ; $A0FB: VNEWMAP
        DC.B      $05,$97                       ; $A0FC: VCHECKLOAD
        DC.B      $15,$09                       ; $A0FD: XTrimMeasure
        DC.B      $02,$76                       ; $A0FE: XFindWord
        DC.B      $F4                           ; $A0FF: XFindLine
        DC.B      $00,$00                       ; the end
