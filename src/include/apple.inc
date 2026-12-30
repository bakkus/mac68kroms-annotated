ABAction                EQU     8         ; DialogMgr.a:514
abbrLen                 EQU     $133      ; PackMacs.a:100
abortOS                 EQU     $F8       ; ATalkEqu.a:437
abortSCBPtr             EQU     $1C       ; ATalkEqu.a:463
ABResult                EQU     $E        ; DialogMgr.a:516
accCursor               EQU     $42       ; SysEqu.a:932
AccessBase              EQU     $FC0200   ; HardwarePrivateEqu.a:3286
accEvent                EQU     $40       ; SysEqu.a:930
accMenu                 EQU     $43       ; SysEqu.a:933
accRun                  EQU     $41       ; SysEqu.a:931
acCTable                EQU     $8        ; ToolEqu.a:767
accUndo                 EQU     $44       ; SysEqu.a:934
ACount                  EQU     $A9A      ; ToolEqu.a:454
acReserved              EQU     $E        ; ToolEqu.a:769
acSize                  EQU     $16       ; ToolEqu.a:771
activateEvt             EQU     $8        ; SysEqu.a:330
active                  EQU     $19       ; SonyEqu.a:227
activeFlag              EQU     $0        ; SysEqu.a:357
aCtl                    EQU     $2        ; HardwareEqu.a:193
aCtlCmd                 EQU     $4        ; SysEqu.a:1263
aData                   EQU     $6        ; HardwareEqu.a:192
ADBBase                 EQU     $CF8      ; InternalOnlyEqu.a:598
adbIntFlag              EQU     $0        ; Private.a:447
addrBlock               EQU     $1E       ; ATalkEqu.a:267
addRefFailed            EQU     -$C3      ; SysErr.a:218
addResFailed            EQU     -$C2      ; SysErr.a:217
addResponse             EQU     $FB       ; ATalkEqu.a:250
AddrMapFlags            EQU     $DD0      ; InternalOnlyEqu.a:610
addSize                 EQU     $10       ; ToolEqu.a:848
addSizeBit              EQU     $4        ; ToolEqu.a:840  add the size to the old one. The flags of an item in an 'ictb' have the same bit
aDefItem                EQU     $A8       ; ToolEqu.a:441
afpAddrBlock            EQU     $2C       ; ATalkEqu.a:467
afpAttnRoutine          EQU     $34       ; ATalkEqu.a:469
afpAuthContinue         EQU     -$1389    ; SysErr.a:471
afpCall                 EQU     $FA       ; ATalkEqu.a:435
afpContLogin            EQU     $13       ; ATalkEqu.a:535
afpGetSInfo             EQU     $F        ; ATalkEqu.a:531
afpLogin                EQU     $12       ; ATalkEqu.a:534
afpLogout               EQU     $14       ; ATalkEqu.a:536
afpParmErr              EQU     -$139B    ; SysErr.a:489
afpRead                 EQU     $1B       ; ATalkEqu.a:543
afpSCBPtr               EQU     $30       ; ATalkEqu.a:468
afpWrite                EQU     $21       ; ATalkEqu.a:549
agbSize                 EQU     $10       ; AtalkPrivateEQU.a:107  size of the AppleTalk global block
AInstall                EQU     $1        ; LAPEqu.a:50
aIO                     EQU     $4        ; HardwareEqu.a:262
aItems                  EQU     $8        ; ToolEqu.a:431
aKillQEl                EQU     $2C       ; ATalkEqu.a:302
AlBlkLim                EQU     $7C00     ; FSEqu.a:447
allInit                 EQU     $C        ; QuickEqu.a:411
allocPtr                EQU     $30       ; SysEqu.a:1117
altDBoxProc             EQU     $3        ; ToolEqu.a:147
altMenuCmd1             EQU     $1D       ; Private.a:520
altMenuCmd2             EQU     $1E       ; Private.a:521
amChars                 EQU     $4        ; ScriptEqu.a:753
aNode                   EQU     2         ; mxwt_103_appletalk_types.txt:8  an AppleTalk address: the node, with the socket after it
ANumber                 EQU     $A98      ; ToolEqu.a:453
ApFontID                EQU     $984      ; ToolEqu.a:91
App2Packs               EQU     $BC8      ; ToolEqu.a:704
app4Evt                 EQU     $F        ; SysEqu.a:386
appleFormat             EQU     $1        ; ROMEqu.a:29
appleMark               EQU     $14       ; ToolEqu.a:204
applFont                EQU     $1        ; ToolEqu.a:72
ApplScratch             EQU     $A78      ; ToolEqu.a:476
AppPacks                EQU     $AB8      ; ToolEqu.a:463
AppParmHandle           EQU     $AEC      ; ToolEqu.a:470
arcProc                 EQU     $14       ; QuickEqu.a:142
aRdCmd                  EQU     $2        ; SysEqu.a:1261
arrow                   EQU     -$6C      ; QuickEqu.a:193
ascent                  EQU     $0        ; QuickEqu.a:72
aSEL                    EQU     $2        ; HardwareEqu.a:264
AShutdown               EQU     $2        ; LAPEqu.a:51
aspAttention            EQU     $8        ; ATalkEqu.a:418
aspAttnCode             EQU     $2        ; ATalkEqu.a:402
aspBufTooSmall          EQU     -$42B     ; SysErr.a:436
aspCloseSess            EQU     $1        ; ATalkEqu.a:411
aspCommand              EQU     $2        ; ATalkEqu.a:412
aspDataWrite            EQU     $7        ; ATalkEqu.a:417
aspGetStat              EQU     $3        ; ATalkEqu.a:413
aspMaxCmdSize           EQU     $1C       ; ATalkEqu.a:459
aspNoMoreSess           EQU     -$42C     ; SysErr.a:437
aspNoServers            EQU     -$42D     ; SysErr.a:438
aspOpenSess             EQU     $4        ; ATalkEqu.a:414
aspParamErr             EQU     -$42E     ; SysErr.a:439
aspQuantumSize          EQU     $1E       ; ATalkEqu.a:460
aspRetry                EQU     $1F       ; ATalkEqu.a:446
aspSeqNum               EQU     $2        ; ATalkEqu.a:401
aspSessClosed           EQU     -$430     ; SysErr.a:441
aspSessID               EQU     $1        ; ATalkEqu.a:398
aspSizeErr              EQU     -$431     ; SysErr.a:442
aspTickle               EQU     $5        ; ATalkEqu.a:415
aspTimeout              EQU     $1E       ; ATalkEqu.a:445
aspVersion              EQU     $100      ; ATalkEqu.a:422
aspWrite                EQU     $6        ; ATalkEqu.a:416
aStages                 EQU     $A        ; ToolEqu.a:432
aStsCmd                 EQU     $5        ; SysEqu.a:1264
asyncTrpBit             EQU     $A        ; SysEqu.a:1247
AtalkHk1                EQU     $B14      ; Private.a:176
AtalkHk2                EQU     $B18      ; Private.a:177
atDrvrVersNum           EQU     $C        ; SysEqu.a:866
atlkCall                EQU     $2        ; LAPEqu.a:71
AtMenuBottom            EQU     $A0C      ; ToolEqu.a:790
atp                     EQU     $3        ; ATalkEqu.a:218
atpControl              EQU     $0        ; ATalkEqu.a:222
atpEOMBit               EQU     $4        ; ATalkEqu.a:235
atpFlags                EQU     $1D       ; ATalkEqu.a:266
atpHdSz                 EQU     $8        ; ATalkEqu.a:227
atpHook                 EQU     $8        ; AtalkPrivateEQU.a:106  AppleTalk global block: a routine that .ATP calls first for a Control call, or 0
atpLoadedBit            EQU     $4        ; ATalkEqu.a:24
atpMaxData              EQU     $242      ; ATalkEqu.a:243
atpMaxNum               EQU     $8        ; ATalkEqu.a:242
atpRefNum               EQU     -$B       ; AppleTalk.h:67  driver reference number of .ATP: the complement of atpUnitNum
atpRelCode              EQU     $C0       ; ATalkEqu.a:233
atpReqCode              EQU     $40       ; ATalkEqu.a:231
atpRespNo               EQU     $1        ; ATalkEqu.a:224
atpRspCode              EQU     $80       ; ATalkEqu.a:232
atpSocket               EQU     $1C       ; ATalkEqu.a:265
atpSTSBit               EQU     $3        ; ATalkEqu.a:236
atpTransID              EQU     $2        ; ATalkEqu.a:225
atpUnitNum              EQU     $A        ; ATalkEqu.a:21
atpUserData             EQU     $4        ; ATalkEqu.a:226
atpVars                 EQU     $1E       ; ATalkEqu.a:190
atpXOBit                EQU     $5        ; ATalkEqu.a:234
attachPH                EQU     $F5       ; ATalkEqu.a:128
attnRoutine             EQU     $28       ; ATalkEqu.a:449
AutoInt1                EQU     $64       ; SysEqu.a:178
AutoInt2                EQU     $68       ; SysEqu.a:179
autoKeyEvt              EQU     $5        ; SysEqu.a:327
AuxCtlHead              EQU     $CD4      ; ToolEqu.a:772
AuxWinHead              EQU     $CD0      ; ToolEqu.a:748
auxWinSize              EQU     $1C       ; ToolEqu.a:747
AVBufA                  EQU     $EFFFFE   ; HardwareEqu.a:392
awCTable                EQU     $8        ; ToolEqu.a:742
awFlags                 EQU     $10       ; ToolEqu.a:744
awOwner                 EQU     $4        ; ToolEqu.a:741
aWrCmd                  EQU     $3        ; SysEqu.a:1262
backoff                 EQU     $2C1      ; LAPvars2.a:60  .MPP variables: the backoff mask that a new packet starts with
badATPSkt               EQU     -$44B     ; SysErr.a:451
badBtSlpErr             EQU     -$46      ; SysErr.a:149
badBuffNum              EQU     -$44C     ; SysErr.a:452
badChannel              EQU     -$CD      ; SysErr.a:265
badCksmErr              EQU     -$45      ; SysErr.a:148
BadCount                EQU     $33A      ; LAPvars2.a:168  .MPP counter: control frames with a type above $85
badDBtSlp               EQU     -$49      ; SysErr.a:152
badDCksum               EQU     -$48      ; SysErr.a:151
BadDDP                  EQU     $34A      ; LAPvars2.a:172  .MPP counter: datagrams to socket 0
badDelim                EQU     $3        ; ScriptEqu.a:904
badFormat               EQU     -$CE      ; SysErr.a:266
badMDBErr               EQU     -$3C      ; SysErr.a:98
badSpdCnt               EQU     $31       ; SonyEqu.a:241
badSpdInit              EQU     $30       ; SonyEqu.a:240
badUnitErr              EQU     -$15      ; SysErr.a:50
bAIP                    EQU     $6        ; HardwareEqu.a:228
baseAddr                EQU     $0        ; QuickEqu.a:88
BasesValid              EQU     $18       ; UniversalEqu.a:532  description of the machine: one bit for each address of DecoderInfo that is valid
BatAvg                  EQU     $52       ; PowerPrivEqu.a:640
BatFreq                 EQU     $3C       ; PowerPrivEqu.a:1045
batIntFlag              EQU     $1        ; Private.a:448
BatQ                    EQU     $48       ; PowerPrivEqu.a:637
BatQIndex               EQU     $5F       ; PowerPrivEqu.a:647
batteryNow              EQU     $69       ; Private.a:410
batteryRead             EQU     $68       ; Private.a:409
BatVBLTask              EQU     $82       ; PowerPrivEqu.a:658
bbCntEvts               EQU     $7C       ; Private.a:339
bbCntFCBs               EQU     $7A       ; Private.a:338
bbDbg1Name              EQU     $2A       ; Private.a:333
bbDbg2Name              EQU     $3A       ; Private.a:334
bbEntry                 EQU     $2        ; Private.a:328
bbHelloName             EQU     $5A       ; Private.a:336
bbOldExecVers           EQU     $44       ; Private.a:369
bbOldVers               EQU     $14       ; Private.a:368
bbPageFlags             EQU     $8        ; Private.a:330
bbScrapName             EQU     $6A       ; Private.a:337
bbScreenName            EQU     $4A       ; Private.a:335
bbShellName             EQU     $1A       ; Private.a:332
bBSY                    EQU     $6        ; HardwareEqu.a:255
bbSysHeapExtra          EQU     $8C       ; Private.a:345
bbSysHeapFract          EQU     $90       ; Private.a:346
bbSysHeapSize           EQU     $86       ; Private.a:343
bbSysName               EQU     $A        ; Private.a:331
bbVersion               EQU     $6        ; Private.a:329
bChksum                 EQU     $1E       ; SonyEqu.a:543
bCtrlItem               EQU     2         ; DialogMgr.a:392  the bit number of ctrlItem in itmType
bData                   EQU     $4        ; HardwareEqu.a:194
bDMAR                   EQU     $6        ; HardwareEqu.a:272
bdNamErr                EQU     -$25      ; SysErr.a:74
bDocLoop                EQU     $2        ; PrPrivate.a:173
bdsBuffSz               EQU     $0        ; ATalkEqu.a:319
bdsDataSz               EQU     $6        ; ATalkEqu.a:321
bdsEntrySz              EQU     $C        ; ATalkEqu.a:323
bdsPointer              EQU     $28       ; ATalkEqu.a:270
bdsSize                 EQU     $2D       ; ATalkEqu.a:296
bdsUserData             EQU     $8        ; ATalkEqu.a:322
bEditText               EQU     4         ; DialogMgr.a:400  the bit number of editText in itmType
bgnSlotRef              EQU     -$31      ; SysEqu.a:45
bgnSlotUnit             EQU     $30       ; SysEqu.a:44
BigSktListen            EQU     $8C       ; vardefs2.a:93  .MPP variables: the listeners of the dynamic sockets $80 to $FE. 0 = not open
bIO                     EQU     $2        ; HardwareEqu.a:263
bItemDisable            EQU     7         ; DialogMgr.a:404  the bit number of itemDisable in itmType
bitmap                  EQU     $2C       ; ATalkEqu.a:291
bitmapRec               EQU     $E        ; QuickEqu.a:91
bitsProc                EQU     $20       ; QuickEqu.a:145
bJDocLoop               EQU     $6        ; PrEqu.a:70
bkColor                 EQU     $54       ; QuickEqu.a:173
bkLim                   EQU     $0        ; SysEqu.a:1102
bkPat                   EQU     $20       ; QuickEqu.a:160
bkPixPat                EQU     $20       ; QuickEqu.a:367
bLA                     EQU     $5        ; HardwareEqu.a:231
black                   EQU     -$10      ; QuickEqu.a:189
blackBit                EQU     $5        ; QuickEqu.a:230
blackColor              EQU     $21       ; QuickEqu.a:231
blkData                 EQU     $8        ; SysEqu.a:1098
blkData24               EQU     $8        ; InternalOnlyEqu.a:170
blkSize                 EQU     $200      ; SonyEqu.a:519
blue                    EQU     $4        ; QuickEqu.a:203
blueColor               EQU     $199      ; QuickEqu.a:235
BNmQEntry               EQU     $24       ; PowerPrivEqu.a:636
boardId                 EQU     $20       ; ROMEqu.a:123
BootMask                EQU     $B0E      ; Private.a:175
BootTmp8                EQU     $B36      ; Private.a:188
botRight                EQU     $4        ; QuickEqu.a:80
bottom                  EQU     $4        ; QuickEqu.a:83
bounds                  EQU     $6        ; QuickEqu.a:90
BoxFlag                 EQU     $CB3      ; InternalOnlyEqu.a:623
boxMacClassic           EQU     $B        ; InternalOnlyEqu.a:639
boxPortable             EQU     $4        ; InternalOnlyEqu.a:632
bPM                     EQU     $3        ; HardwareEqu.a:277
breakRecd               EQU     -$5A      ; SysErr.a:177
bREQ                    EQU     $5        ; HardwareEqu.a:257
BridgeTime              EQU     $2C6      ; LAPvars2.a:65  .MPP variables: counts down to 0, then .MPP ignores the bridge
brRq                    EQU     $1        ; ATalkEqu.a:47
bSEL                    EQU     $1        ; HardwareEqu.a:265
btbadHdr                EQU     $25       ; FSPrivate.a:176
btbadNode               EQU     $24       ; FSPrivate.a:175
btcCQPtr                EQU     $8        ; FSPrivate.a:349
btcDelIRec              EQU     $4        ; FSPrivate.a:345
btcDepth                EQU     $18       ; FSPrivate.a:357
btcDirty                EQU     $7        ; FSPrivate.a:342
btcFNode                EQU     $22       ; FSPrivate.a:360
btcFree                 EQU     $32       ; FSPrivate.a:365
btcIndexM               EQU     $16       ; FSPrivate.a:353
btcKeyCR                EQU     $4        ; FSPrivate.a:348
btcKeyLen               EQU     $2C       ; FSPrivate.a:363
btcKeyUpd               EQU     $6        ; FSPrivate.a:343
btcLevel                EQU     $10       ; FSPrivate.a:351
btcLNode                EQU     $26       ; FSPrivate.a:361
btcNewIRec              EQU     $5        ; FSPrivate.a:344
btcNNodes               EQU     $2E       ; FSPrivate.a:364
btcNodeM                EQU     $12       ; FSPrivate.a:352
btcNodeSize             EQU     $2A       ; FSPrivate.a:362
btcNRecs                EQU     $1E       ; FSPrivate.a:359
btcRefNum               EQU     $2        ; FSPrivate.a:347
btcRoot                 EQU     $1A       ; FSPrivate.a:358
btcVarPtr               EQU     $C        ; FSPrivate.a:350
BtDskRfn                EQU     $B34      ; Private.a:187
btexists                EQU     $21       ; FSPrivate.a:172
bthFNode                EQU     $A        ; FSPrivate.a:328
bthFree                 EQU     $1A       ; FSPrivate.a:333
bthLNode                EQU     $E        ; FSPrivate.a:329
bthNNodes               EQU     $16       ; FSPrivate.a:332
bthNodeSize             EQU     $12       ; FSPrivate.a:330
bthRoot                 EQU     $2        ; FSPrivate.a:326
btMaxDepth              EQU     $8        ; FSPrivate.a:297
btnCtrl                 EQU     $0        ; ToolEqu.a:396
btnoFit                 EQU     $23       ; FSPrivate.a:174
btnospace               EQU     $22       ; FSPrivate.a:173
btnotfound              EQU     $20       ; FSPrivate.a:171
btsPrBlk                EQU     $C        ; FSPrivate.a:47
btVRecord               EQU     $30       ; FSPrivate.a:372
btVTPTable              EQU     $0        ; FSPrivate.a:371
buf2SmallErr            EQU     -$C1D     ; SysErr.a:458
bufferCmd               EQU     $51       ; Sound.a:120
bufSiz                  EQU     $200      ; FSPrivate.a:80
BusErrVct               EQU     $8        ; SysEqu.a:165
BypassModem             EQU     $0        ; Private.a:466
CacheConfig             EQU     $20A      ; DiskCachePriv.a:80
CacheEnable             EQU     $20B      ; DiskCachePriv.a:81
CacheFlag               EQU     $377      ; FSPrivate.a:120
CacheMinZn              EQU     $20       ; DiskCachePriv.a:103
CacheVars               EQU     $394      ; FSPrivate.a:121
calcCtlMsg              EQU     $2        ; ToolEqu.a:667
calcThumbCtlMsg         EQU     $B        ; ToolEqu.a:675
calcWholeCtlMsg         EQU     $A        ; ToolEqu.a:674
callBack                EQU     $8        ; Sound.a:218
callBackCmd             EQU     $D        ; Sound.a:94
cantStepErr             EQU     -$4B      ; SysErr.a:154
catBoard                EQU     $1        ; ROMEqu.a:59
CatCPU                  EQU     $A        ; ROMEqu.a:63
catDisplay              EQU     $3        ; ROMEqu.a:61
cautionIcon             EQU     $2        ; ToolEqu.a:416
cbhBlink                EQU     $4        ; FSPrivate.a:240
cbhData                 EQU     $1C       ; FSPrivate.a:253
cbhDBlk                 EQU     $12       ; FSPrivate.a:244
cbhdirty                EQU     $7        ; FSPrivate.a:247
cbhempty                EQU     $5        ; FSPrivate.a:249
cbhFkType               EQU     $1B       ; FSPrivate.a:250
cbhFlags                EQU     $1A       ; FSPrivate.a:246
cbhFlBlk                EQU     $16       ; FSPrivate.a:245
cbhFlNum                EQU     $C        ; FSPrivate.a:242
cbhFRefNum              EQU     $10       ; FSPrivate.a:243
cbhinuse                EQU     $6        ; FSPrivate.a:248
cbhVCBPtr               EQU     $8        ; FSPrivate.a:241
cbNotFound              EQU     -$44E     ; SysErr.a:454
cBodyColor              EQU     $1        ; ToolEqu.a:777
cbPtr                   EQU     $22       ; ATalkEqu.a:452
cbSize                  EQU     $20       ; ATalkEqu.a:451
ccbStart                EQU     $32       ; ATalkEqu.a:457
CCBYTES                 EQU     $4C       ; ColorEqu.a:376
CCDATA                  EQU     $6        ; ColorEqu.a:368
CCDEPTH                 EQU     $3A       ; ColorEqu.a:374
CCID                    EQU     $36       ; ColorEqu.a:373
CCLASTCRSR              EQU     $16       ; ColorEqu.a:372
CCMAP                   EQU     $2        ; ColorEqu.a:367
cCrsrPat                EQU     $8001     ; QuickEqu.a:356
CCSAVE                  EQU     $12       ; ColorEqu.a:371
CCSAVEREC               EQU     $50       ; ColorEqu.a:379
CCSTATEREGS             EQU     $3C       ; ColorEqu.a:375
CCXDATA                 EQU     $A        ; ColorEqu.a:369
CCXMASK                 EQU     $E        ; ColorEqu.a:370
cDevErr                 EQU     -$9B      ; SysErr.a:243
cdrDirRec               EQU     $1        ; FSPrivate.a:406
cdrFilRec               EQU     $2        ; FSPrivate.a:407
cdrOff                  EQU     $26       ; FSPrivate.a:465
cdrThdRec               EQU     $3        ; FSPrivate.a:408
cFrameColor             EQU     $0        ; ToolEqu.a:776
Charger                 EQU     $F        ; PowerPrivEqu.a:627
ChargeSleep             EQU     $1        ; PowerPrivEqu.a:721
checkMark               EQU     $12       ; ToolEqu.a:202
checkSumFlag            EQU     $1D       ; ATalkEqu.a:149
chExtra                 EQU     $C        ; QuickEqu.a:365
chInUse                 EQU     $2        ; FSPrivate.a:156
chNoBuf                 EQU     $1        ; FSPrivate.a:155
chnotfound              EQU     $3        ; FSPrivate.a:157
ChooserBits             EQU     $946      ; Private.a:69
ChrgState               EQU     $5        ; Private.a:454
ckDelta                 EQU     $44       ; SonyEqu.a:251
ckrCName                EQU     $6        ; FSPrivate.a:393
ckrParID                EQU     $2        ; FSPrivate.a:392
ckrResrv1               EQU     $1        ; FSPrivate.a:391
ckSumErr                EQU     -$C1F     ; SysErr.a:460
classArrayOffset        EQU     $E        ; ScriptEqu.a:546
clearBit                EQU     $9        ; SysEqu.a:956
ClearedChsr             EQU     $4        ; PowerPrivEqu.a:790
clipRgn                 EQU     $1C       ; QuickEqu.a:159
clkRdErr                EQU     -$55      ; SysErr.a:168
clkWrErr                EQU     -$56      ; SysErr.a:169
Clock16M                EQU     $FE0000   ; HardwarePrivateEqu.a:2749
Clock1M                 EQU     $FE0002   ; HardwarePrivateEqu.a:2750
closeAll                EQU     $F7       ; ATalkEqu.a:438
closeATPSkt             EQU     $FA       ; ATalkEqu.a:249
ClosedMPP               EQU     $1        ; PowerPrivEqu.a:787
ClosedSvr               EQU     $3        ; PowerPrivEqu.a:789
ClosedXPP               EQU     $2        ; PowerPrivEqu.a:788
CloseOrnHook            EQU     $A88      ; ToolEqu.a:718
closErr                 EQU     -$18      ; SysErr.a:53
closeSess               EQU     $FE       ; ATalkEqu.a:431
closeSkt                EQU     $F7       ; ATalkEqu.a:130
clrBit                  EQU     $3        ; ToolEqu.a:839
clutType                EQU     $0        ; QuickEqu.a:399
cMatchErr               EQU     -$96      ; SysErr.a:238
cmd                     EQU     $0        ; Sound.a:209
cmDirCN                 EQU     $1        ; FSPrivate.a:385
cmdKey                  EQU     $8        ; SysEqu.a:359
cmdResult               EQU     $12       ; ATalkEqu.a:465
CmdShiftOptDel          EQU     $8805     ; StartSearch.a:195  word at KeyMap+6 with the keys Command, Shift, Option and Delete down
cmexists                EQU     $31       ; FSPrivate.a:182
cmFilCN                 EQU     $2        ; FSPrivate.a:386
cmMaxCName              EQU     $1F       ; FSPrivate.a:380
cmnotempty              EQU     $32       ; FSPrivate.a:183
cmnotfound              EQU     $30       ; FSPrivate.a:181
cmRootCN                EQU     $33       ; FSPrivate.a:184
cNoMemErr               EQU     -$98      ; SysErr.a:240
cobDBlk                 EQU     $12       ; FSPrivate.a:258
cobFlags                EQU     $1A       ; FSPrivate.a:260
cobFlBlk                EQU     $16       ; FSPrivate.a:259
CollsnCount             EQU     $33E      ; LAPvars2.a:169  .MPP counter: collisions: no answer to a lapRTS or lapENQ of this node
collsnHistory           EQU     $2C2      ; LAPvars2.a:61  .MPP variables: one bit for each of the last 8 packets: there was a collision
collsnTries             EQU     $2C5      ; LAPvars2.a:64  .MPP variables: the number of collisions that this packet can have
colorSpecSize           EQU     $8        ; QuickEqu.a:210
colrBit                 EQU     $58       ; QuickEqu.a:174
comErr                  EQU     $2        ; SonyEqu.a:522
command                 EQU     $32       ; SonyEqu.a:242
commandMark             EQU     $11       ; ToolEqu.a:201
commentProc             EQU     $24       ; QuickEqu.a:146
compProc                EQU     $4        ; QuickEqu.a:498
confirmAddr             EQU     $22       ; ATalkEqu.a:161
confirmName             EQU     $FA       ; ATalkEqu.a:134
contRgn                 EQU     $76       ; ToolEqu.a:163
contrlAction            EQU     $20       ; ToolEqu.a:308
contrlData              EQU     $1C       ; ToolEqu.a:307
contrlDefHandle         EQU     $18       ; ToolEqu.a:306
contrlHilite            EQU     $11       ; ToolEqu.a:302
contrlMax               EQU     $16       ; ToolEqu.a:305
contrlMin               EQU     $14       ; ToolEqu.a:304
contrlOwner             EQU     $4        ; ToolEqu.a:299
contrlRect              EQU     $8        ; ToolEqu.a:300
contrlRFcon             EQU     $24       ; ToolEqu.a:309
contrlSize              EQU     $28       ; ToolEqu.a:311
contrlTitle             EQU     $28       ; ToolEqu.a:310
contrlValue             EQU     $12       ; ToolEqu.a:303
contrlVis               EQU     $10       ; ToolEqu.a:301
controlErr              EQU     -$11      ; SysErr.a:46
controlMask             EQU     $F8       ; ATalkEqu.a:238
ControlPatch            EQU     8         ; BrightnessPatches.a:59  .Screen variables: 6 bytes of code before each control call: RTS, or a JMP of a patch
count                   EQU     $1D       ; ATalkEqu.a:158
cProtectErr             EQU     -$9A      ; SysErr.a:242
cpu68020                EQU     $2        ; SysEqu.a:964
CPUSpeed16MHz           EQU     $10       ; PowerPrivEqu.a:1022
cqhBlink                EQU     $4        ; FSPrivate.a:232
cqhBufSize              EQU     $A        ; FSPrivate.a:234
cqhNumBuf               EQU     $8        ; FSPrivate.a:233
cRangeErr               EQU     -$99      ; SysErr.a:241
crash                   EQU     $5        ; ScriptEqu.a:906
CRCCount                EQU     $326      ; LAPvars2.a:163  .MPP counter: frames with an incorrect check sequence
crcErr                  EQU     -$2       ; ATalkEqu.a:114
cResErr                 EQU     -$9C      ; SysErr.a:244
crsr1Data               EQU     $14       ; QuickEqu.a:428
crsrData                EQU     $6        ; QuickEqu.a:424
crsrID                  EQU     $5C       ; QuickEqu.a:432
crsrMap                 EQU     $2        ; QuickEqu.a:423
crsrRec                 EQU     $60       ; QuickEqu.a:433
CrsrSave                EQU     $88C      ; SysEqu.a:1010
crsrXData               EQU     $A        ; QuickEqu.a:425
crsrXValid              EQU     $E        ; QuickEqu.a:426
cscGrayPage             EQU     $5        ; VideoEqu.a:70
csCode                  EQU     $1A       ; SysEqu.a:737
csCount                 EQU     $6        ; VideoEqu.a:96
cscSetEntries           EQU     $3        ; VideoEqu.a:68
cscSetGamma             EQU     $4        ; VideoEqu.a:69
cscSetGray              EQU     $6        ; VideoEqu.a:72
cscSetMode              EQU     $2        ; VideoEqu.a:67
csData                  EQU     $2        ; VideoEqu.a:129
csGTable                EQU     $0        ; VideoEqu.a:93
csMode                  EQU     $0        ; VideoEqu.a:128
csPage                  EQU     $6        ; VideoEqu.a:130
csParam                 EQU     $1C       ; SysEqu.a:738
csStart                 EQU     $4        ; VideoEqu.a:95
csTable                 EQU     $0        ; VideoEqu.a:94
cTempMemErr             EQU     -$97      ; SysErr.a:239
ctEntrySize             EQU     $8        ; QuickEqu.a:489
cTextColor              EQU     $2        ; ToolEqu.a:778
ctFlags                 EQU     $4        ; QuickEqu.a:485
cThumbColor             EQU     $3        ; ToolEqu.a:779
ctRec                   EQU     $8        ; QuickEqu.a:488
ctrlItem                EQU     $4        ; ToolEqu.a:395
ctSeed                  EQU     $0        ; QuickEqu.a:483
ctSize                  EQU     $6        ; QuickEqu.a:486
ctTable                 EQU     $8        ; QuickEqu.a:487
CurActivate             EQU     $A64      ; ToolEqu.a:187
CurDB                   EQU     $340      ; FSPrivate.a:134
CurDeactive             EQU     $A68      ; ToolEqu.a:188
CurDeKind               EQU     $A22      ; ToolEqu.a:640
CurDirStore             EQU     $398      ; SysEqu.a:793
CurDragAction           EQU     $A46      ; ToolEqu.a:317
CurFMDenom              EQU     $994      ; ToolEqu.a:618
CurFMDevice             EQU     $98E      ; ToolEqu.a:616
CurFMFamily             EQU     $988      ; ToolEqu.a:612
CurFMInput              EQU     $988      ; ToolEqu.a:93
CurFMNumer              EQU     $990      ; ToolEqu.a:617
CurMap                  EQU     $A5A      ; ToolEqu.a:48
CurMapBlk               EQU     -$10      ; SCSIBoot.a:213
curNumberPartsVersion   EQU     $1        ; ScriptEqu.a:1021
currBitmap              EQU     $1C       ; ATalkEqu.a:287
curSector               EQU     $140      ; SonyEqu.a:324
curSysEnvVers           EQU     $2        ; SysEqu.a:873
Cutoff                  EQU     $23       ; PowerPrivEqu.a:635
cyanColor               EQU     $111      ; QuickEqu.a:236
DABeeper                EQU     $A9C      ; ToolEqu.a:455
dACKRd                  EQU     $200      ; HardwarePrivateEqu.a:3065
dataOffsetFlag          EQU     $8000     ; Sound.a:130
dataPtr                 EQU     $4        ; ColorEqu.a:122
dataSize                EQU     $8        ; ResourceMgrPriv.a:184
dataVerErr              EQU     -$44      ; SysErr.a:147
Date                    EQU     $5        ; ROMEqu.a:147
dateOrder               EQU     $7        ; PackMacs.a:79
dateSep                 EQU     $9        ; PackMacs.a:81
dateStdMask             EQU     $7F       ; ScriptEqu.a:740
dateTimeInvalid         EQU     $8800     ; ScriptEqu.a:793
dateTimeNotFound        EQU     $8400     ; ScriptEqu.a:792
dayMask                 EQU     $8        ; ScriptEqu.a:731
dayOfWeekMask           EQU     $80       ; ScriptEqu.a:735
dayOfYear               EQU     $10       ; ScriptEqu.a:696
dbDataAreaAddr          EQU     $6        ; ApplDeskBus.a:28
dBoxProc                EQU     $1        ; ToolEqu.a:145
dbServiceRtPtr          EQU     $2        ; ApplDeskBus.a:27
dcInit                  EQU     $19       ; SysEqu.a:1231  command to the hard disk: format
dcScan                  EQU     $1A       ; SysEqu.a:1232  command to the hard disk: verify
dcStatus                EQU     $3        ; SysEqu.a:1230
dCtlCurTicks            EQU     $1A       ; SysEqu.a:468
dCtlDelay               EQU     $22       ; SysEqu.a:470
dCtlDevBase             EQU     $2A       ; SysEqu.a:475
dCtlDriver              EQU     $0        ; SysEqu.a:460
dCtlEMask               EQU     $24       ; SysEqu.a:471
dCtlEnable              EQU     $2        ; SysEqu.a:428
dCtlExtDev              EQU     $32       ; SysEqu.a:477
dCtlFlags               EQU     $4        ; SysEqu.a:461
dCtlMenu                EQU     $26       ; SysEqu.a:472
dCtlPosition            EQU     $10       ; SysEqu.a:465
dCtlQHead               EQU     $8        ; SysEqu.a:463
dCtlQTail               EQU     $C        ; SysEqu.a:464
dCtlQueue               EQU     $6        ; SysEqu.a:462
dCtlRefNum              EQU     $18       ; SysEqu.a:467
dCtlSlot                EQU     $28       ; SysEqu.a:473
dCtlSlotId              EQU     $29       ; SysEqu.a:474
dCtlStorage             EQU     $14       ; SysEqu.a:466
dCtlWindow              EQU     $1E       ; SysEqu.a:469
ddLen                   EQU     $8        ; SCSIEqu.a:101
ddpChecksum             EQU     $2        ; ATalkEqu.a:78
ddpDstNet               EQU     $4        ; ATalkEqu.a:79
ddpDstNode              EQU     $8        ; ATalkEqu.a:81
ddpDstSkt               EQU     $A        ; ATalkEqu.a:83
ddphSzLong              EQU     $D        ; ATalkEqu.a:91
ddphSzShort             EQU     $5        ; ATalkEqu.a:92
ddpLenErr               EQU     -$5C      ; SysErr.a:417
ddpLength               EQU     $0        ; ATalkEqu.a:77
ddpLenMask              EQU     $3FF      ; ATalkEqu.a:101
ddpMaxData              EQU     $24A      ; ATalkEqu.a:100
ddpSktErr               EQU     -$5B      ; SysErr.a:416
ddpSrcNet               EQU     $6        ; ATalkEqu.a:80
ddpSrcNode              EQU     $9        ; ATalkEqu.a:82
ddpSrcSkt               EQU     $B        ; ATalkEqu.a:84
ddpType                 EQU     $C        ; ATalkEqu.a:85
ddSize                  EQU     $4        ; SCSIEqu.a:99
ddType                  EQU     $6        ; SCSIEqu.a:100
DeadKey                 EQU     $18       ; ADBMgr.a:1252  keyboard data: the dead key state of KeyTrans
decimalCode             EQU     $3E       ; ScriptEqu.a:927
decLocs                 EQU     $2        ; ScriptPriv.a:1176
defaultTO               EQU     $64       ; ROMEqu.a:25
defBufSize              EQU     $100      ; TextEditPriv.a:195
DeferCount              EQU     $342      ; LAPvars2.a:170  .MPP counter: times that a packet waited because the line was busy
deferHistory            EQU     $2C3      ; LAPvars2.a:62  .MPP variables: one bit for each of the last 8 packets: the line was busy
deferTries              EQU     $2C4      ; LAPvars2.a:63  .MPP variables: the number of times that this packet can wait for the line
defQDColors             EQU     $7F       ; QuickEqu.a:301
DefVCBPtr               EQU     $352      ; FSEqu.a:25
DefVRefNum              EQU     $384      ; FSPrivate.a:109
delimMap                EQU     $17C      ; ScriptPriv.a:886
descent                 EQU     $2        ; QuickEqu.a:73
DeskHook                EQU     $A6C      ; ToolEqu.a:191
deskPatID               EQU     $10       ; ToolEqu.a:143
DeskPattern             EQU     $A3C      ; ToolEqu.a:190
DestNode                EQU     $2BA      ; LAPvars2.a:53  .MPP variables: the destination node of the packet that goes out
detachPH                EQU     $F4       ; ATalkEqu.a:127
devChEject              EQU     $4        ; SonyEqu.a:431
devChIcon               EQU     $2        ; SonyEqu.a:433
devChWP                 EQU     $3        ; SonyEqu.a:432
device                  EQU     $0        ; QuickEqu.a:154
devMap                  EQU     $14E      ; AppleDeskBusPriv.a:128  ADB variables: the same map, changed while devices move
devTOffset              EQU     $161      ; AppleDeskBusPriv.a:170  ADB variables: an offset into the device table
DfltHDTime              EQU     $10       ; PowerPrivEqu.a:1009
dfltMasters             EQU     $20       ; InternalOnlyEqu.a:181
DfltSlpTime             EQU     $20       ; PowerPrivEqu.a:1010
DiagROM                 EQU     $F80000   ; HardwarePrivateEqu.a:2824
dialogCItem             EQU     $C        ; ToolEqu.a:743
dialogKind              EQU     $2        ; ToolEqu.a:116
diamondMark             EQU     $13       ; ToolEqu.a:203
dipAdr                  EQU     $2        ; SonyEqu.a:485
dirCN                   EQU     $1        ; FSPrivate.a:115
dirCrDat                EQU     $A        ; FSPrivate.a:417
dirDirID                EQU     $6        ; FSPrivate.a:416
directType              EQU     $2        ; QuickEqu.a:401
dirFlags                EQU     $2        ; FSPrivate.a:414
dirFndrInfo             EQU     $26       ; FSPrivate.a:421
dirFulErr               EQU     -$21      ; SysErr.a:70
dirHAdr                 EQU     $1        ; SonyEqu.a:472
dirLAdr                 EQU     $0        ; SonyEqu.a:471
dirMdDat                EQU     $E        ; FSPrivate.a:418
dirNFErr                EQU     -$78      ; SysErr.a:103
dirUsrInfo              EQU     $16       ; FSPrivate.a:420
dirVal                  EQU     $4        ; FSPrivate.a:415
diskBuffer              EQU     $1C       ; SonyEqu.a:229
diskErrs                EQU     $13C      ; SonyEqu.a:320
diskInPlace             EQU     $3        ; SonyEqu.a:281
diskInsertEvt           EQU     $7        ; SysEqu.a:329
diskQVE                 EQU     $4        ; SonyEqu.a:222
dispCtlMsg              EQU     $4        ; ToolEqu.a:669
DispSw                  EQU     2         ; DialogMgr.a:327  ScanAD: release the items
DispTableOff            EQU     $22       ; HardwarePrivateEqu.a:2866
dItems                  EQU     $12       ; ToolEqu.a:425
ditherPat               EQU     $2        ; QuickEqu.a:354
DlgFont                 EQU     $AFA      ; ToolEqu.a:457
dmy                     EQU     $1        ; ScriptEqu.a:798
dNeedGoodBye            EQU     $4        ; SysEqu.a:430
dNeedLock               EQU     $6        ; SysEqu.a:432
doAll                   EQU     $F        ; ToolEqu.a:847
doAll2                  EQU     $1F       ; TextEditPriv.a:79
doAll3                  EQU     $3F       ; TextEditPriv.a:80
doAlphanumeric          EQU     $22       ; ScriptEqu.a:920
doAppend                EQU     $21       ; ScriptEqu.a:919
doFace                  EQU     $2        ; ToolEqu.a:844
doNest                  EQU     $23       ; ScriptEqu.a:921
dOpened                 EQU     $5        ; SysEqu.a:436
doString                EQU     $20       ; ScriptEqu.a:918
doToggle                EQU     $20       ; ToolEqu.a:849
downArrowChar           EQU     $1F       ; TextEditPriv.a:85
dqDIP                   EQU     -$3       ; SonyEqu.a:444
dQDrive                 EQU     $6        ; SysEqu.a:442
dQDrvSz                 EQU     $C        ; SysEqu.a:445
dQDrvSz2                EQU     $E        ; SysEqu.a:446
dqel                    EQU     $6        ; SonyEqu.a:285
dQFSID                  EQU     $A        ; SysEqu.a:444
dQRefNum                EQU     $8        ; SysEqu.a:443
dragCtlMsg              EQU     $7        ; ToolEqu.a:672
DragFlag                EQU     $A44      ; ToolEqu.a:316
DragHook                EQU     $9F6      ; ToolEqu.a:189
DragPattern             EQU     $A34      ; ToolEqu.a:315
drAlBlkSiz              EQU     $14       ; FSEqu.a:363
dRAMBased               EQU     $6        ; SysEqu.a:437
drawCtlMsg              EQU     $0        ; ToolEqu.a:665
DRAWHook                EQU     $4        ; ToolEqu.a:853
DrawSw                  EQU     1         ; DialogMgr.a:326  ScanAD: draw all items
drCTExtRec              EQU     $96       ; FSEqu.a:398
drCTFlSize              EQU     $92       ; FSEqu.a:397
dReadEnable             EQU     $0        ; SysEqu.a:426
drive                   EQU     $12       ; SonyEqu.a:223
drive1                  EQU     $4A       ; SonyEqu.a:267
drive2                  EQU     $8C       ; SonyEqu.a:268
drive3                  EQU     $CE       ; SonyEqu.a:275
drive4                  EQU     $17E      ; SonyEqu.a:388  SonyVars with a SuperDrive: the variables of the first DCD
drive5                  EQU     $19A      ; SonyEqu.a:389  SonyVars with a SuperDrive: the variables of the second DCD
driveChar               EQU     $1A       ; SonyEqu.a:295
driveErrs               EQU     $14       ; SonyEqu.a:291
DriverBlks              EQU     -8        ; SCSIBoot.a:208
DriverStart             EQU     -4        ; SCSIBoot.a:207
driveS1                 EQU     $14       ; SonyEqu.a:292
driveSize               EQU     $12       ; SonyEqu.a:288
driveType               EQU     $16       ; SonyEqu.a:293
driveXlat               EQU     $16C      ; SonyEqu.a:349  SonyVars: a word for each drive number 0-5, the number of the physical drive
drLsMod                 EQU     $6        ; FSEqu.a:355
DrMstrBlk               EQU     $34C      ; FSPrivate.a:138
drSwApple               EQU     $1        ; ROMEqu.a:78
DrSwMacCPU              EQU     $0        ; ROMEqu.a:77
drTInfoSt               EQU     $40       ; FSEqu.a:375
drvExstAdr              EQU     $D        ; SonyEqu.a:491
drvrActive              EQU     $7        ; SysEqu.a:438
drvrClose               EQU     $10       ; SysEqu.a:1195
drvrCtl                 EQU     $C        ; SysEqu.a:1193
drvrDelay               EQU     $2        ; SysEqu.a:1188
drvrEMask               EQU     $4        ; SysEqu.a:1189
drvrFlags               EQU     $0        ; SysEqu.a:1187
drvrName                EQU     $12       ; SysEqu.a:1196
drvrOpen                EQU     $8        ; SysEqu.a:1191
drvrPrime               EQU     $A        ; SysEqu.a:1192
drvrStatus              EQU     $E        ; SysEqu.a:1194
drvStsCode              EQU     $8        ; SysEqu.a:420
drvTblPtr               EQU     $178      ; SonyEqu.a:350  SonyVars: the address of the table with the icons of the drives
drXTExtRec              EQU     $86       ; FSEqu.a:396
drXTFlSize              EQU     $82       ; FSEqu.a:395
dsBadLaunch             EQU     $1A       ; SysErr.a:607
dsBadRotate             EQU     $40       ; FSPrivate.a:177
dsBadSlotInt            EQU     $33       ; SysErr.a:612
dsCDEFNotFound          EQU     $58       ; SysErr.a:619
dsCoreErr               EQU     $C        ; SysErr.a:593
dsDisassemblerInstalled EQU     -$B       ; SysErr.a:653
DSEvent                 EQU     $10       ; DialogMgr.a:1071
dsFinderErr             EQU     $29       ; SysErr.a:611
dsFPErr                 EQU     $10       ; SysErr.a:597
dsFSErr                 EQU     $1B       ; SysErr.a:608
dsGreeting              EQU     $28       ; SysErr.a:661
dsHMenuFindErr          EQU     $56       ; SysErr.a:617
dsIOCoreErr             EQU     $E        ; SysErr.a:595
dsIrqErr                EQU     $D        ; SysErr.a:594
DSItemHit               EQU     8         ; DialogMgr.a:1069
dskFulErr               EQU     -$22      ; SysErr.a:71
dskRfN                  EQU     -$5       ; SysEqu.a:1148
DskRtnAdr               EQU     $124      ; Private.a:82
DskSwtchHook            EQU     $3EA      ; FSPrivate.a:144
dskVBLTime              EQU     $40       ; SonyEqu.a:249
dsLoadErr               EQU     $F        ; SysErr.a:596
dsMacsBugInstalled      EQU     -$A       ; SysErr.a:652
dsMBarNFnd              EQU     $55       ; SysErr.a:616
dsMemFullErr            EQU     $19       ; SysErr.a:606
dsNoPackErr             EQU     $11       ; SysErr.a:598
dsRectBR                EQU     $BE01E0   ; HardwareEqu.a:1018
dsRectTL                EQU     $400020   ; HardwareEqu.a:1017
dsReinsert              EQU     $1E       ; SysErr.a:640
DSResult                EQU     $14       ; DialogMgr.a:1072
dsStknHeap              EQU     $1C       ; SysErr.a:609
dsSysErr                EQU     $7FFF     ; SysErr.a:667
dStatEnable             EQU     $3        ; SysEqu.a:429
dsWDEFNotFound          EQU     $57       ; SysErr.a:618
DSWindow                EQU     $C        ; DialogMgr.a:1070
dtAddr                  EQU     $8        ; SysEqu.a:220
dTitle                  EQU     $14       ; ToolEqu.a:426
dtLink                  EQU     $0        ; SysEqu.a:217
dtParm                  EQU     $C        ; SysEqu.a:221
dtQType                 EQU     $7        ; SysEqu.a:215
dtType                  EQU     $4        ; SysEqu.a:218
dupFNErr                EQU     -$30      ; SysErr.a:85
dWindLen                EQU     $AA       ; ToolEqu.a:442
dWindProc               EQU     $8        ; ToolEqu.a:421
dWritEnable             EQU     $1        ; SysEqu.a:427
dy1                     EQU     $16D      ; ScriptMgrUtilDate.a:928  365: the days of a year
dy100                   EQU     $8EAC     ; ScriptMgrUtilDate.a:926  36,524: the days of 100 years, if the last one is not a leap year
dy2001                  EQU     $8A66     ; ScriptMgrUtilDate.a:929  35,430: the days from 1904-01-01 to 2001-01-01
dy4                     EQU     $5B5      ; ScriptMgrUtilDate.a:927  1,461: the days of 4 years
dy400                   EQU     $23AB1    ; ScriptMgrUtilDate.a:925  146,097: the days of 400 years
dym                     EQU     $4        ; ScriptEqu.a:801
DynWaitBit              EQU     $7        ; StartSearch.a:190  bit of the wait flags: do not wait for the internal disk
EchoSkt                 EQU     4         ; nw_14.txt:156  the socket of the AppleTalk Echo Protocol
editField               EQU     $A4       ; ToolEqu.a:439
ejectCode               EQU     $7        ; SysEqu.a:421
ejectHAdr               EQU     $D        ; SonyEqu.a:484
ejectLAdr               EQU     $C        ; SonyEqu.a:483
ejectTime               EQU     $42       ; SonyEqu.a:250
ejectWait               EQU     $48       ; SonyEqu.a:252
emFirstKeyboard         EQU     $16       ; SysPrivateEqu.a:223
emGestalt               EQU     $5C       ; SysPrivateEqu.a:244
emIntlGlobals           EQU     $6        ; SysPrivateEqu.a:219
emItlCache              EQU     $18       ; SysPrivateEqu.a:226
emItlCacheSize          EQU     $10       ; SysPrivateEqu.a:225
emKeyCache              EQU     $E        ; SysPrivateEqu.a:221
emKeyDeadState          EQU     $A        ; SysPrivateEqu.a:220
emLMgrGlobals           EQU     $74       ; SysPrivateEqu.a:250
emptyCmd                EQU     $F        ; Sound.a:96
endCQ                   EQU     $130      ; AppleDeskBusPriv.a:112  ADB variables: the end of the command queue
endOfList               EQU     $FF       ; ROMEqu.a:92
entityPtr               EQU     $1E       ; ATalkEqu.a:159
envBadVers              EQU     -$157D    ; SysErr.a:127
envIntFlag              EQU     $2        ; Private.a:449
environsVersion         EQU     $0        ; SysEqu.a:859
envVersTooBig           EQU     -$157E    ; SysErr.a:128
eofErr                  EQU     -$27      ; SysErr.a:76
EOLHook                 EQU     $0        ; ToolEqu.a:852
EPBufPtr                EQU     $88       ; vardefs2.a:82  .MPP variables: the parameter block and the buffer of the echo socket, or 0
EPReq                   EQU     1         ; nw_14.txt:158  echo function: a request. A reply is 2
equals                  EQU     $3D       ; ATalkEqu.a:55
era                     EQU     $0        ; ScriptEqu.a:688
erase                   EQU     $2        ; QuickEqu.a:250
error                   EQU     $20       ; Sound.a:402
ERRWXO                  EQU     $1400     ; FPEqus.a:87  SANE exception flags: inexact and overflow
ERRWXU                  EQU     $1200     ; FPEqus.a:88  SANE exception flags: inexact and underflow
escapeCode              EQU     $3C       ; ScriptEqu.a:926
eveStr                  EQU     $10       ; PackMacs.a:85
evtBlkSize              EQU     $10       ; SysEqu.a:373
evtMBut                 EQU     $F        ; SysEqu.a:372
evtMessage              EQU     $2        ; SysEqu.a:368
evtMeta                 EQU     $E        ; SysEqu.a:371
evtMouse                EQU     $A        ; SysEqu.a:370
evtNotEnb               EQU     $1        ; SysErr.a:229
evtNum                  EQU     $0        ; SysEqu.a:367
evtQBlkSize             EQU     $16       ; SysEqu.a:1075
evtQWhat                EQU     $6        ; SysEqu.a:1069
evtTicks                EQU     $6        ; SysEqu.a:369
evType                  EQU     $4        ; SysEqu.a:317
excessCollsns           EQU     -$5F      ; SysErr.a:420
extDrive                EQU     $1600     ; HardwareEqu.a:157
extFSErr                EQU     -$3A      ; SysErr.a:94
ExtFSHook               EQU     $3E6      ; FSPrivate.a:143
extractErr              EQU     -$C20     ; SysErr.a:461
extraneousStrings       EQU     $10       ; ScriptEqu.a:787
f32BitMode              EQU     $2        ; SlotEqu.a:43
faceBit                 EQU     $1        ; ToolEqu.a:837
fAdrInUse               EQU     $2BD      ; LAPvars2.a:56  .MPP variables: $FF = a different node has the same node number
fAscent                 EQU     $12       ; ToolEqu.a:521
FAssocSiz               EQU     $6        ; fontPrivate.a:424
fatalDateTime           EQU     -$8000    ; ScriptEqu.a:782
fBadPartsTable          EQU     $A        ; ScriptEqu.a:969
FBDIVZER                EQU     $3        ; SANEMacs.a:1215
fBestGuess              EQU     $1        ; ScriptEqu.a:960
FBINEXACT               EQU     $4        ; SANEMacs.a:1216
FBINVALID               EQU     $0        ; SANEMacs.a:1212
fBlksDone               EQU     $28       ; SonyEqu.a:233
FBLSTRND                EQU     $7        ; SANEMacs.a:1219
FBOFLOW                 EQU     $2        ; SANEMacs.a:1214
FBRNDHI                 EQU     $6        ; SANEMacs.a:1218
FBRNDLO                 EQU     $5        ; SANEMacs.a:1217
fBsyErr                 EQU     -$2F      ; SysErr.a:84
FBUFLOW                 EQU     $1        ; SANEMacs.a:1213
fcbBfAdr                EQU     $18       ; FSEqu.a:335
fcbBTCBPtr              EQU     $22       ; FSEqu.a:342
fcbCatPos               EQU     $36       ; FSEqu.a:345
fcbClmpSize             EQU     $1E       ; FSEqu.a:341
fcbCName                EQU     $3E       ; FSEqu.a:347
fcbCrPs                 EQU     $10       ; FSEqu.a:332
fcbDirID                EQU     $3A       ; FSEqu.a:346
fcbEntLen               EQU     $5E       ; FSEqu.a:348
fcbEOF                  EQU     $8        ; FSEqu.a:330
fcbExtRec               EQU     $26       ; FSEqu.a:343
fcbFlags                EQU     $4        ; FSEqu.a:326
fcbFlgPBit              EQU     $D        ; FSEqu.a:318
fcbFlgRBit              EQU     $9        ; FSEqu.a:321
fcbFlgSBit              EQU     $C        ; FSEqu.a:319
fcbFlgWBit              EQU     $8        ; FSEqu.a:322
fcbFlNm                 EQU     $0        ; FSEqu.a:325
fcbFlPos                EQU     $1C       ; FSEqu.a:336
fcbFType                EQU     $32       ; FSEqu.a:344
fcbMdRByt               EQU     $4        ; FSEqu.a:327
fcbModBit               EQU     $7        ; FSEqu.a:309
fcbOwnClp               EQU     $6        ; FSEqu.a:310
fcbPLen                 EQU     $C        ; FSEqu.a:331
fcbRscBit               EQU     $1        ; FSEqu.a:314
fcbSBlk                 EQU     $6        ; FSEqu.a:329
fcbShrWrt               EQU     $4        ; FSEqu.a:312
FCBSPtr                 EQU     $34E      ; FSEqu.a:24
fcbVPtr                 EQU     $14       ; FSEqu.a:334
fcbWrtBit               EQU     $0        ; FSEqu.a:315
FCDENORM                EQU     $6        ; SANEMacs.a:1175
FCINF                   EQU     $3        ; SANEMacs.a:1172
fCkForNext              EQU     $0        ; SlotEqu.a:27
fCkReserved             EQU     $1        ; SlotEqu.a:28
fClear                  EQU     $3        ; SlotEqu.a:30
FCNORM                  EQU     $5        ; SANEMacs.a:1174
fConsecBytes            EQU     $5        ; SlotEqu.a:32
FCQNAN                  EQU     $2        ; SANEMacs.a:1171
FCSNAN                  EQU     $1        ; SANEMacs.a:1170
fCtrash                 EQU     $0        ; FSPrivate.a:264
FCZERO                  EQU     $4        ; SANEMacs.a:1173
fDBAddr                 EQU     $2        ; AppleDeskBusPriv.a:89
fDBAuFlag               EQU     $15E      ; AppleDeskBusPriv.a:143  ADB variables: the flags of the current command
fDBByte1                EQU     $165      ; AppleDeskBusPriv.a:178  ADB variables: the second byte of that buffer
fDBCmd                  EQU     $15C      ; AppleDeskBusPriv.a:134  ADB variables: the current command
fDBCnt                  EQU     $163      ; AppleDeskBusPriv.a:175  ADB variables: the number of data bytes to send
fDBCRA                  EQU     $4        ; AppleDeskBusPriv.a:91
fDBDevTy                EQU     $0        ; AppleDeskBusPriv.a:87
fDBFlag                 EQU     $15D      ; AppleDeskBusPriv.a:136  ADB variables: the flags of the manager
fDBInit                 EQU     $5        ; AppleDeskBusPriv.a:141
fDBMvCnt                EQU     $162      ; AppleDeskBusPriv.a:171  ADB variables: the number of cycles that moved devices
fDBOAddr                EQU     $1        ; AppleDeskBusPriv.a:88
fDBOpData               EQU     $8        ; AppleDeskBusPriv.a:92
fDBPBuff                EQU     $164      ; AppleDeskBusPriv.a:176  ADB variables: the data buffer of the manager, 8 bytes
fDBQEmpty               EQU     $2        ; AppleDeskBusPriv.a:140
fdCreator               EQU     $4        ; SysEqu.a:743
fDEMEP                  EQU     $1600     ; ScriptPriv.a:1155
fDescent                EQU     $14       ; ToolEqu.a:522
FDevDisable             EQU     $BB3      ; ToolEqu.a:105
fdFlags                 EQU     $8        ; SysEqu.a:744
fDPEMEP                 EQU     $1E00     ; ScriptPriv.a:1159
fdType                  EQU     $0        ; SysEqu.a:742
FEMask                  EQU     $1FF      ; DialogMgr.a:331  event mask: events 0 to 8
fEMEP                   EQU     $600      ; ScriptPriv.a:1156
fEmptyFormatString      EQU     $D        ; ScriptEqu.a:972
fExAlF                  EQU     $2100     ; ScriptPriv.a:1158
fEXISTF                 EQU     $100      ; ScriptPriv.a:1157
fExists                 EQU     $0        ; ScriptPriv.a:1146
fExtraDecimal           EQU     $5        ; ScriptEqu.a:964
fExtraExp               EQU     $7        ; ScriptEqu.a:966
fExtraPercent           EQU     $B        ; ScriptEqu.a:970
fExtraSeparator         EQU     $C        ; ScriptEqu.a:971
FFCOMP                  EQU     $3000     ; SANEMacs.a:60
FFEXT                   EQU     $0        ; SANEMacs.a:54
ffFirst                 EQU     $4        ; ToolEqu.a:583
FFINT                   EQU     $2000     ; SANEMacs.a:58
fFirstChar              EQU     $2        ; ToolEqu.a:513
ffLast                  EQU     $6        ; ToolEqu.a:584
FFLNG                   EQU     $2800     ; SANEMacs.a:59
fFontType               EQU     $0        ; ToolEqu.a:512
fFormatOK               EQU     $0        ; ScriptEqu.a:959
fFormatOverflow         EQU     $8        ; ScriptEqu.a:967
fFormStrIsNAN           EQU     $9        ; ScriptEqu.a:968
ffProperty              EQU     $1C       ; ToolEqu.a:593
fFRectHeight            EQU     $E        ; ToolEqu.a:519
ffWTabOff               EQU     $10       ; ToolEqu.a:589
fgColor                 EQU     $50       ; QuickEqu.a:172
fGoodCTS                EQU     $2BC      ; LAPvars2.a:55  .MPP variables: 0 = we wait for a lapCTS. $FF = it came, or we do not wait
fhCRC                   EQU     $8        ; SlotEqu.a:146
fhFormat                EQU     $D        ; SlotEqu.a:148
fhLength                EQU     $4        ; SlotEqu.a:145
fhReserved              EQU     $12       ; SlotEqu.a:150
fhROMRev                EQU     $C        ; SlotEqu.a:147
fhTstPat                EQU     $E        ; SlotEqu.a:149
fieldOrderNotIntl       EQU     $8        ; ScriptEqu.a:786
filBkDat                EQU     $34       ; FSPrivate.a:452
filClpSize              EQU     $48       ; FSPrivate.a:454
filCrDat                EQU     $2C       ; FSPrivate.a:450
FileVars                EQU     $340      ; Private.a:120
filExtRec               EQU     $4A       ; FSPrivate.a:455
filFlags                EQU     $2        ; FSPrivate.a:440
filFlNum                EQU     $14       ; FSPrivate.a:443
filFndrInfo             EQU     $38       ; FSPrivate.a:453
fill                    EQU     $4        ; QuickEqu.a:252
filLgLen                EQU     $1A       ; FSPrivate.a:445
fillPat                 EQU     $28       ; QuickEqu.a:161
fillPixPat              EQU     $3E       ; QuickEqu.a:371
filMdDat                EQU     $30       ; FSPrivate.a:451
filRExtRec              EQU     $56       ; FSPrivate.a:456
filRLgLen               EQU     $24       ; FSPrivate.a:448
filStBlk                EQU     $18       ; FSPrivate.a:444
filTyp                  EQU     $3        ; FSPrivate.a:441
filUsrWds               EQU     $4        ; FSPrivate.a:442
filWrtFlag              EQU     $0        ; FSPrivate.a:438
FinderName              EQU     $2E0      ; ToolEqu.a:469
FirstDAS                EQU     $80       ; vardefs2.a:90  the first dynamic socket
firstFSeq               EQU     $26       ; SonyEqu.a:232
firstKanjiVerb          EQU     $2E       ; ScriptMgrKeyGetSet.a:1924  GetScript and SetScript: first number of the private variables of the Japanese system
firstMod                EQU     $4        ; Sound.a:217
firstSect               EQU     $20       ; SonyEqu.a:230
firstSoundFormat        EQU     $1        ; Sound.a:184
fIsAltNum               EQU     $5        ; ScriptPriv.a:1151
fIsDecimal              EQU     $4        ; ScriptPriv.a:1150
fIsEMinus               EQU     $2        ; ScriptPriv.a:1148
fIsEPlus                EQU     $1        ; ScriptPriv.a:1147
fIsPercent              EQU     $3        ; ScriptPriv.a:1149
fixedType               EQU     $1        ; QuickEqu.a:400
fKernMax                EQU     $8        ; ToolEqu.a:516
flagMask                EQU     $3F       ; ATalkEqu.a:237
flags                   EQU     $16       ; SysEqu.a:1108
fLAPAdrValid            EQU     $2BB      ; LAPvars2.a:54  .MPP variables: $FF = no other node has the same node number
fLastChar               EQU     $4        ; ToolEqu.a:514
fLckdErr                EQU     -$2D      ; SysErr.a:82
FLckUnlck               EQU     $348      ; FSPrivate.a:501
flCrDat                 EQU     $2A       ; FSEqu.a:417  MFS directory entry: the date when a program made the file, then the date of its last change
fLeading                EQU     $16       ; ToolEqu.a:523
fLength                 EQU     $0        ; ScriptEqu.a:988
FlEvtMask               EQU     $25E      ; Private.a:172
flFlags                 EQU     $0        ; FSEqu.a:407  MFS directory entry: bit 7 = the entry is in use, bit 0 = the file has a lock
flFlNum                 EQU     $12       ; FSEqu.a:410
flMdDat                 EQU     $2E       ; FSEqu.a:418
flNam                   EQU     $32       ; FSEqu.a:419  MFS directory entry: the file name, with its length byte
flNTLen                 EQU     $32       ; FSEqu.a:420  MFS directory entry: length without the name
flRStBlk                EQU     $20       ; FSEqu.a:414
flStBlk                 EQU     $16       ; FSEqu.a:411
flTyp                   EQU     $1        ; FSEqu.a:408  MFS directory entry: file type (version), a byte
flushCmd                EQU     $4        ; Sound.a:88
FlushOnly               EQU     $346      ; FSPrivate.a:499
flUsrWds                EQU     $2        ; FSEqu.a:409  MFS directory entry: 16 bytes of the Finder
FMDefaultSize           EQU     $987      ; ToolEqu.a:92
FMDotsPerInch           EQU     $9B2      ; ToolEqu.a:620
FMExist                 EQU     $D42      ; ColorEqu.a:114
fMgrCtl1                EQU     $8        ; ToolEqu.a:508
fmInDenom               EQU     $C        ; ToolEqu.a:534
fmInDevice              EQU     $6        ; ToolEqu.a:532
fmInFace                EQU     $4        ; ToolEqu.a:530
fmInFamily              EQU     $0        ; ToolEqu.a:528
fmInNeedBits            EQU     $5        ; ToolEqu.a:531
fmInNumer               EQU     $8        ; ToolEqu.a:533
fmInSize                EQU     $2        ; ToolEqu.a:529
fMissingDelimiter       EQU     $4        ; ScriptEqu.a:963
fMissingLiteral         EQU     $6        ; ScriptEqu.a:965
fmOutAscent             EQU     $D        ; ToolEqu.a:548
fmOutBold               EQU     $6        ; ToolEqu.a:541
fmOutCurStyle           EQU     $11       ; ToolEqu.a:732
fmOutDenom              EQU     $16       ; ToolEqu.a:553
fmOutDescent            EQU     $E        ; ToolEqu.a:549
fmOutExtra              EQU     $C        ; ToolEqu.a:547
fmOutFontH              EQU     $2        ; ToolEqu.a:540
fmOutItalic             EQU     $7        ; ToolEqu.a:542
fmOutLeading            EQU     $10       ; ToolEqu.a:551
fmOutNumer              EQU     $12       ; ToolEqu.a:552
fmOutShadow             EQU     $B        ; ToolEqu.a:546
fmOutULThick            EQU     $A        ; ToolEqu.a:545
fmOutWidMax             EQU     $F        ; ToolEqu.a:550
FMStyleTab              EQU     $9B6      ; ToolEqu.a:621
fmt1Err                 EQU     -$52      ; SysErr.a:161
fmt2Byte                EQU     $22       ; SonyEqu.a:503
fmt2Err                 EQU     -$53      ; SysErr.a:162
fmtByte                 EQU     $2        ; SonyEqu.a:502
fmtLstCode              EQU     6         ; SonyEqu.a:593  status call: the list of formats for the disk
fMulti                  EQU     $0        ; SysEqu.a:733
fNDescent               EQU     $A        ; ToolEqu.a:517
fNegative               EQU     $1        ; ScriptEqu.a:954
fnfErr                  EQU     -$2B      ; SysErr.a:80
fnOpnErr                EQU     -$26      ; SysErr.a:75
fNoRvrAlloc             EQU     $5        ; SysEqu.a:1082
fNSelCompct             EQU     $4        ; SysEqu.a:1081
fNSelPurge              EQU     $6        ; SysEqu.a:1083
FOB2D                   EQU     $B        ; SANEMacs.a:38
FOCLASS                 EQU     $1C       ; SANEMacs.a:30
FOCMP                   EQU     $8        ; SANEMacs.a:20
FOD2B                   EQU     $9        ; SANEMacs.a:37
FODIV                   EQU     $6        ; SANEMacs.a:19
FOEXP1X                 EQU     $C        ; SANEMacs.a:1295
FOEXP21X                EQU     $E        ; SANEMacs.a:1296
FOEXP2X                 EQU     $A        ; SANEMacs.a:1294
FOEXPX                  EQU     $8        ; SANEMacs.a:1293
FOGETENV                EQU     $3        ; SANEMacs.a:34
FOLOG21X                EQU     $6        ; SANEMacs.a:1292
FOLOG2X                 EQU     $2        ; SANEMacs.a:1290
FOLOGB                  EQU     $1A       ; SANEMacs.a:29
FOMUL                   EQU     $4        ; SANEMacs.a:18
FONDID                  EQU     $BC6      ; ToolEqu.a:107
FondState               EQU     $903      ; ColorEqu.a:106
FONEXT                  EQU     $13       ; SANEMacs.a:42
fontAdj                 EQU     -$AC      ; QuickEqu.a:267
fontBit                 EQU     $0        ; ToolEqu.a:836
FontFlag                EQU     $15E      ; ColorEqu.a:383
fontPtr                 EQU     -$B0      ; QuickEqu.a:268
fOpenAtStart            EQU     $1        ; SlotEqu.a:42
FOPROCENTRY             EQU     $17       ; SANEMacs.a:44
FOPROCEXIT              EQU     $19       ; SANEMacs.a:45
FOPSTR2DEC              EQU     $2        ; SANEMacs.a:1520
FOREM                   EQU     $C        ; SANEMacs.a:22
formatCC                EQU     $6        ; SonyEqu.a:580
formString              EQU     $2C       ; ScriptPriv.a:1183
FORTI                   EQU     $14       ; SANEMacs.a:26
FOSCALB                 EQU     $18       ; SANEMacs.a:28
FOSETENV                EQU     $1        ; SANEMacs.a:33
FOSETXCP                EQU     $15       ; SANEMacs.a:43
FOSQRT                  EQU     $12       ; SANEMacs.a:25
FOSUB                   EQU     $2        ; SANEMacs.a:17
FOTESTXCP               EQU     $1B       ; SANEMacs.a:46
FOutAscent              EQU     $9A5      ; ColorEqu.a:394
FOutBold                EQU     $99E      ; ColorEqu.a:387
FOutDenom               EQU     $9AE      ; ColorEqu.a:400
FOutError               EQU     $998      ; ColorEqu.a:385
FOutExtra               EQU     $9A4      ; ColorEqu.a:393
FOutFontHandle          EQU     $99A      ; ColorEqu.a:386
FOutNumer               EQU     $9AA      ; ColorEqu.a:399
fOutOfSynch             EQU     $2        ; ScriptEqu.a:961
FOutRec                 EQU     $998      ; ToolEqu.a:619
FOutShadow              EQU     $9A3      ; ColorEqu.a:392
FOutULOffset            EQU     $9A0      ; ColorEqu.a:389
FOutUnused              EQU     $9A9      ; ColorEqu.a:398
fOWTLoc                 EQU     $10       ; ToolEqu.a:520
FOX2Z                   EQU     $10       ; SANEMacs.a:24
FOZ2X                   EQU     $E        ; SANEMacs.a:23
fPositive               EQU     $0        ; ScriptEqu.a:953
FPState                 EQU     $A4A      ; ToolEqu.a:703
fQBegPtr                EQU     $13C      ; AppleDeskBusPriv.a:121  ADB variables: the start of the command queue
fQBuff                  EQU     $2        ; AppleDeskBusPriv.a:101
fQComp                  EQU     $6        ; AppleDeskBusPriv.a:102
fQData                  EQU     $A        ; AppleDeskBusPriv.a:103
fQEndPtr                EQU     $140      ; AppleDeskBusPriv.a:122  ADB variables: the end of the command queue
fQEntPtr                EQU     $148      ; AppleDeskBusPriv.a:124  ADB variables: the next free entry of the queue
fQHeadPtr               EQU     $144      ; AppleDeskBusPriv.a:123  ADB variables: the first entry of the queue
fQSize                  EQU     14        ; AppleDeskBusPriv.a:104  size of an entry of the command queue
FractEnable             EQU     $BF4      ; ToolEqu.a:108
frame                   EQU     $0        ; QuickEqu.a:248
FrcSync                 EQU     $349      ; FSPrivate.a:502
fRecSize                EQU     12        ; AppleDeskBusPriv.a:93  size of an entry of the ADB device table
freeCmd                 EQU     $2        ; Sound.a:86
FreeSw                  EQU     -1        ; DialogMgr.a:324  ScanAD: permit a purge of the resources of the items
fRowWords               EQU     $18       ; ToolEqu.a:524
FSBusy                  EQU     $360      ; FSEqu.a:28
FScaleDisable           EQU     $A63      ; ToolEqu.a:95
FScaleHFact             EQU     $BF6      ; ToolEqu.a:110
FScaleVFact             EQU     $BFA      ; ToolEqu.a:111
FSCallAsync             EQU     $342      ; FSPrivate.a:135
fsCTCNID                EQU     $4        ; SysEqu.a:597
fsDSIntErr              EQU     -$7F      ; FSPrivate.a:167
fSendENQ                EQU     $2BE      ; LAPvars2.a:57  .MPP variables: not 0 = send a lapENQ and no data. .MPP also uses it as a flag that a write is complete
FSFCBLen                EQU     $3F6      ; FSEqu.a:20
fsFromStart             EQU     $1        ; SysEqu.a:497
FSIOErr                 EQU     $3DE      ; FSPrivate.a:141
fSpuriousChars          EQU     $3        ; ScriptEqu.a:962
FSQHdr                  EQU     $360      ; FSEqu.a:27
FSQHead                 EQU     $362      ; FSEqu.a:29
FSQTail                 EQU     $366      ; FSEqu.a:30
fsQType                 EQU     $5        ; SysEqu.a:452
FSQueueHook             EQU     $3E2      ; FSPrivate.a:142
fsRdPerm                EQU     $1        ; SysEqu.a:505
fsRnErr                 EQU     -$3B      ; SysErr.a:95
fsRtDirID               EQU     $2        ; SysEqu.a:595
fsRtParID               EQU     $1        ; SysEqu.a:594
FSTemp8                 EQU     $3D6      ; FSPrivate.a:505
fsUsrCNID               EQU     $10       ; SysEqu.a:599
fsXTCNID                EQU     $3        ; SysEqu.a:596
fSys                    EQU     $4        ; SlotEqu.a:31
fVersion                EQU     $1        ; ScriptEqu.a:989
fWarmStart              EQU     $2        ; SlotEqu.a:29
fWidMax                 EQU     $6        ; ToolEqu.a:515
fxOvFlErr               EQU     $11       ; FSPrivate.a:163
fxRangeErr              EQU     $10       ; FSPrivate.a:162
fxvFContig              EQU     $7        ; FSPrivate.a:220
fxvTContig              EQU     $6        ; FSPrivate.a:219
fxvxdrOff               EQU     $A        ; FSPrivate.a:223
fxvxkrOff               EQU     $2        ; FSPrivate.a:222
fZero                   EQU     $2        ; ScriptEqu.a:955
G_ID                    EQU     $60       ; SCSIPriv.a:301  SCSI Manager globals: bit mask of the SCSI ID of this Macintosh
G_State                 EQU     $61       ; SCSIPriv.a:302  SCSI Manager globals: 1 = a program has the SCSI bus, from SCSIGet to SCSIComplete
gapSync                 EQU     $22       ; SonyEqu.a:256
gbexist                 EQU     $1        ; FSPrivate.a:273
gbnoRead                EQU     $2        ; FSPrivate.a:272
gbRead                  EQU     $0        ; FSPrivate.a:274
gbrelease               EQU     $3        ; FSPrivate.a:271
gcrModeAdr              EQU     7         ; SonyEqu.a:479  drive command: go to the speeds for GCR disks. As a signal: 1 = the drive is in MFM mode
gcrOnMFMErr             EQU     -$190     ; SysErr.a:65  a 2 MB disk has the GCR format
gdCCBytes               EQU     $2E       ; QuickEqu.a:390
gdCCDepth               EQU     $30       ; QuickEqu.a:391
gdCCXData               EQU     $32       ; QuickEqu.a:392
gdCCXMask               EQU     $36       ; QuickEqu.a:393
gdCompProc              EQU     $10       ; QuickEqu.a:383
gdDevType               EQU     $0        ; QuickEqu.a:405
gdFlags                 EQU     $14       ; QuickEqu.a:384
gdID                    EQU     $2        ; QuickEqu.a:378
gdITable                EQU     $6        ; QuickEqu.a:380
gdMode                  EQU     $2A       ; QuickEqu.a:389
gdNextGD                EQU     $1E       ; QuickEqu.a:387
gdPMap                  EQU     $16       ; QuickEqu.a:385
gdRec                   EQU     $3E       ; QuickEqu.a:395
gdRect                  EQU     $22       ; QuickEqu.a:388
gdRefNum                EQU     $0        ; QuickEqu.a:377
gdResPref               EQU     $A        ; QuickEqu.a:381
gdSearchProc            EQU     $C        ; QuickEqu.a:382
gdType                  EQU     $4        ; QuickEqu.a:379
genCdevRangeBit         EQU     $1B       ; ScriptEqu.a:747
genCdevRangeHi          EQU     $DA319179 ; ScriptMgrUtilDate.a:231  seconds from 1904 to 2019-12-31T23:59:53
genCdevRangeLo          EQU     $1E187E00 ; ScriptMgrUtilDate.a:230  seconds from 1904 to 1920-01-01T00:00:00
gestaltDupSelectorErr   EQU     -$15B0    ; _NewGestalt: the selector has a function (GestaltEqu.a:185)
gestaltMacII            EQU     6         ; machine type: Macintosh II (GestaltEqu.a:540). Also the difference between BoxFlag and the machine type
gestaltMacIIci          EQU     $B        ; machine type: Macintosh IIci (GestaltEqu.a:545)
gestaltMacSE30          EQU     9         ; machine type: Macintosh SE/30 (GestaltEqu.a:543)
gestaltPortable         EQU     $A        ; machine type: Macintosh Portable (GestaltEqu.a:544)
gestaltUndefSelectorErr EQU     -$15AF    ; there is no function for the selector (GestaltEqu.a:184)
gestaltUnknownErr       EQU     -$15AE    ; Gestalt knows the selector, but not the answer (GestaltEqu.a:183)
getNetInfo              EQU     1         ; ATalkEqu.a:384  RTMP function: a request
GetParam                EQU     $1E4      ; SysEqu.a:998
getParms                EQU     $F9       ; ATalkEqu.a:436
getPicProc              EQU     $2C       ; QuickEqu.a:148
getRequest              EQU     $FD       ; ATalkEqu.a:252
getStatus               EQU     $FB       ; ATalkEqu.a:434
GhostWindow             EQU     $A84      ; ToolEqu.a:192
GIRIndex                EQU     $0B9C     ; ResourceMgrPriv.a:408  word: the next index for GetIndResource
GIROneDeep              EQU     $0B9B     ; ResourceMgrPriv.a:407  byte: ResOneDeep at the last GetIndResource
good                    EQU     $0        ; StandardFile.a:33
GrafBegin               EQU     $800      ; Private.a:321
GrafEnd                 EQU     $8F2      ; Private.a:322
GrafGlobals             EQU     $0        ; QuickEqu.a:186
grafProcs               EQU     $68       ; QuickEqu.a:179
grafVarRec              EQU     $1A       ; QuickEqu.a:479
grafVars                EQU     $8        ; QuickEqu.a:364
gray                    EQU     -$18      ; QuickEqu.a:190
GrayRgn                 EQU     $9EE      ; ToolEqu.a:186
green                   EQU     $2        ; QuickEqu.a:202
greenColor              EQU     $155      ; QuickEqu.a:234
gsHDest                 EQU     $10       ; ScrapMgr.a:427  frame of GetScrap: handle for the data, or 0
gsOffset                EQU     $8        ; ScrapMgr.a:425  frame of GetScrap: address of the variable for the offset
gsResult                EQU     $14       ; ScrapMgr.a:428  frame of GetScrap and PutScrap: the function result
gsType                  EQU     $C        ; ScrapMgr.a:426  frame of GetScrap: the type to look for
gzProc                  EQU     $10       ; SysEqu.a:1106
h                       EQU     $2        ; QuickEqu.a:515
handle                  EQU     $4        ; SysEqu.a:1097
handle24                EQU     $4        ; InternalOnlyEqu.a:169
Handlers                EQU     $2C       ; vardefs2.a:62  .MPP variables: the 8 protocol handlers
HasCharger              EQU     $0        ; Private.a:452
hasColorQD              EQU     $9        ; SysEqu.a:864
hasDev                  EQU     $14C      ; AppleDeskBusPriv.a:126  ADB variables: one bit for each address that has a device
hasFPU                  EQU     $8        ; SysEqu.a:863
hasSuperDrives          EQU     $13F      ; SonyEqu.a:323  SonyVars: $FF if there is a SuperDrive
HcVideoEnd              EQU     $FB0000   ; HardwareEqu.a:608
hcVideoSize             EQU     $8000     ; HardwareEqu.a:606
HcVideoStart            EQU     $FA8000   ; HardwareEqu.a:607
hdOff                   EQU     $4        ; Private.a:430
hdOn                    EQU     $84       ; Private.a:429
HdrBlockSize            EQU     $80       ; EDiskEqu.a:18  header of a ROM disk: size of the header, 512. Then the version, 1, and the 12 characters 'EDisk Gary D'
HdrDeviceSize           EQU     $90       ; EDiskEqu.a:21  header of a ROM disk: size of the disk with its header
HdrDriveInfo            EQU     $B4       ; EDiskEqu.a:30  header of a ROM disk: the type for control call 23
HdrFormatTicks          EQU     $98       ; EDiskEqu.a:23  header of a ROM disk: ticks at the format
HdrFormatTime           EQU     $94       ; EDiskEqu.a:22  header of a ROM disk: time of the format
hdrSize                 EQU     $10       ; ResourceMgrPriv.a:187
HDTime                  EQU     $1        ; PowerPrivEqu.a:619
HDvector                EQU     $16       ; PowerPrivEqu.a:631
headSettle              EQU     $34       ; SonyEqu.a:243
heapData                EQU     $34       ; SysEqu.a:1118
HFSBit                  EQU     $9        ; FSEqu.a:17
hfsContd                EQU     $7        ; FSPrivate.a:116
HFSDSErr                EQU     $392      ; FSPrivate.a:131
HFSFlags                EQU     $376      ; FSPrivate.a:108
hfsReq                  EQU     $0        ; FSPrivate.a:114
HFSStkPtr               EQU     $36E      ; FSPrivate.a:106
HFSStkTop               EQU     $36A      ; FSPrivate.a:105
HFSTagData              EQU     $38A      ; FSEqu.a:23
hFstFree                EQU     $8        ; SysEqu.a:1104
highLong                EQU     $0        ; ScriptEqu.a:704
hiliteBit               EQU     $7        ; QuickEqu.a:297
hitCtlMsg               EQU     $1        ; ToolEqu.a:666
HITTESTHook             EQU     $C        ; ToolEqu.a:855
hMenuCmd                EQU     $1B       ; ToolEqu.a:808
hMenuFindErr            EQU     -$7F      ; SysErr.a:683
hotSpot                 EQU     $40       ; QuickEqu.a:97
hourField               EQU     $4        ; ScriptEqu.a:715
hourMask                EQU     $10       ; ScriptEqu.a:732
HSCache                 EQU     $B80      ; ResourceMgrPriv.a:396  low memory: the first key of the preload format, or the size that SuperLoad reads
HSCEntryCnt             EQU     $0B94     ; ResourceMgrPriv.a:402  cache: number of entries of this type after this one
HSCHandle               EQU     $B84      ; ResourceMgrPriv.a:398  low memory: handle in the cache of HandleScan, 0 = the cache is empty
HSCMapRNum              EQU     $0B98     ; ResourceMgrPriv.a:404  cache: the reference number of the map
HSCRType                EQU     $0B80     ; ResourceMgrPriv.a:397  cache of the last resource found: its type
hwCbADB                 EQU     $A        ; HardwareEqu.a:96
hwCbAUX                 EQU     $9        ; HardwareEqu.a:97
hwCbClock               EQU     $E        ; HardwareEqu.a:92
hwCbExPRAM              EQU     $D        ; HardwareEqu.a:93
hwCbFPU                 EQU     $C        ; HardwareEqu.a:94
hwCbPwrMgr              EQU     $8        ; HardwareEqu.a:98
hwCbSCSI                EQU     $F        ; HardwareEqu.a:91
HWCfgFlags              EQU     $B22      ; Private.a:182
hwCmADB                 EQU     $400      ; HardwareEqu.a:104
hwCmClock               EQU     $4000     ; HardwareEqu.a:100
hwCmPwrMgr              EQU     $100      ; HardwareEqu.a:106
hwCmSCSI                EQU     $8000     ; HardwareEqu.a:99
iACK                    EQU     $10       ; HardwareEqu.a:233
iARB                    EQU     $1        ; HardwareEqu.a:246
iATN                    EQU     $2        ; HardwareEqu.a:236
iBSY                    EQU     $8        ; HardwareEqu.a:234
iCD                     EQU     $2        ; HardwareEqu.a:250
IconBitmap              EQU     $A0E      ; ToolEqu.a:716
iconBMap                EQU     $40       ; QuickEqu.a:441
iconCC                  EQU     $15       ; SonyEqu.a:584
iconData                EQU     $4E       ; QuickEqu.a:442
iconLogCC               EQU     $16       ; SonyEqu.a:585
iconMask                EQU     $32       ; QuickEqu.a:440
iconPMap                EQU     $0        ; QuickEqu.a:439
iconRec                 EQU     $52       ; QuickEqu.a:444
iDB                     EQU     $1        ; HardwareEqu.a:237
IDEvent                 EQU     8         ; DialogMgr.a:960
IdleBit                 EQU     $0        ; PowerPrivEqu.a:720
IdleFlagCnt             EQU     $51       ; PowerPrivEqu.a:639
idlespeed               EQU     $1        ; PowerPrivEqu.a:1020
IdleTOCount             EQU     $346      ; LAPvars2.a:171  .MPP counter: times that the timer task started a packet that waited
iDMA                    EQU     $2        ; HardwareEqu.a:245
IDNumber                EQU     $C        ; DialogMgr.a:515
IDResult                EQU     $C        ; DialogMgr.a:961
ifCA1                   EQU     $1        ; HardwareEqu.a:133
ifCA2                   EQU     $0        ; HardwareEqu.a:132
ifCB1                   EQU     $4        ; HardwareEqu.a:136
ifIRQ                   EQU     $7        ; HardwareEqu.a:139
ifSR                    EQU     $2        ; HardwareEqu.a:134  VIA: the bit of the shift register interrupt
ifT1                    EQU     $6        ; HardwareEqu.a:138
ifT2                    EQU     $5        ; HardwareEqu.a:137
iIO                     EQU     $1        ; HardwareEqu.a:251
iMSG                    EQU     $4        ; HardwareEqu.a:249
inButton                EQU     $A        ; ToolEqu.a:248
inContent               EQU     $3        ; ToolEqu.a:134
IndicatorRect           EQU     -$1E      ; sbarcdef_a.txt:73  stack frame of CDEF 1: the rectangle of the thumb. CDEF 0 has the same space and does not use it
inDownButton            EQU     $15       ; ToolEqu.a:251
inDrag                  EQU     $4        ; ToolEqu.a:135
inDTQ                   EQU     $6        ; SysEqu.a:216
infoCC                  EQU     $17       ; SonyEqu.a:586
inGoAway                EQU     $6        ; ToolEqu.a:137
inHandle                EQU     $8        ; TextEditPriv.a:97
initCmd                 EQU     $1        ; Sound.a:85
initIWMErr              EQU     -$4D      ; SysErr.a:156
initSDeclMgr            EQU     $20       ; SlotEqu.a:214
InitSw                  EQU     0         ; DialogMgr.a:325  ScanAD: make each item ready for use
inMenuBar               EQU     $1        ; ToolEqu.a:132
inPageDown              EQU     $17       ; ToolEqu.a:253
inPageUp                EQU     $16       ; ToolEqu.a:252
installed               EQU     $4        ; SonyEqu.a:283
inSysWindow             EQU     $2        ; ToolEqu.a:133
IntCount                EQU     $31A      ; LAPvars2.a:160  .MPP counter: frames that started (receive interrupts)
intDrive                EQU     $1400     ; HardwareEqu.a:156
interval                EQU     $1C       ; ATalkEqu.a:157
inThumb                 EQU     $81       ; ToolEqu.a:254
inUpButton              EQU     $14       ; ToolEqu.a:250
invalColReq             EQU     -$1       ; QuickEqu.a:493
invalidResp             EQU     $30       ; SonyEqu.a:535
inVbl                   EQU     $6        ; SysEqu.a:1045
invert                  EQU     $3        ; QuickEqu.a:251
inZoomIn                EQU     $7        ; ToolEqu.a:138
ioActCount              EQU     $28       ; SysEqu.a:536
ioBuffer                EQU     $20       ; SysEqu.a:527
ioByteCount             EQU     $24       ; SysEqu.a:528
ioCmdAddr               EQU     $8        ; SysEqu.a:516
ioCompletion            EQU     $C        ; SysEqu.a:517
ioDirFlg                EQU     $4        ; SysEqu.a:615
ioDirID                 EQU     $30       ; SysEqu.a:603
ioDrCrDat               EQU     $48       ; SysEqu.a:619
ioDrDirID               EQU     $30       ; SysEqu.a:617
ioDrFndrInfo            EQU     $54       ; SysEqu.a:622
ioDrMdDat               EQU     $4C       ; SysEqu.a:620
ioDrNmFls               EQU     $34       ; SysEqu.a:618
ioDrParID               EQU     $64       ; SysEqu.a:623
ioDrUsrWds              EQU     $20       ; SysEqu.a:616
ioDrvNum                EQU     $16       ; SysEqu.a:521
ioDrvrEvt               EQU     $B        ; SysEqu.a:382
ioErr                   EQU     -$24      ; SysErr.a:73
ioFCBClpSiz             EQU     $36       ; SysEqu.a:654
ioFCBFlNm               EQU     $20       ; SysEqu.a:647
ioFCBIndx               EQU     $1C       ; SysEqu.a:645
ioFCBParID              EQU     $3A       ; SysEqu.a:655
ioFCBVRefNum            EQU     $34       ; SysEqu.a:653
ioFDirIndex             EQU     $1C       ; SysEqu.a:550
ioFileName              EQU     $12       ; SysEqu.a:519
ioFileType              EQU     $1A       ; SysEqu.a:523
ioFIStILen              EQU     $14       ; FSEqu.a:333
ioFlags                 EQU     $20       ; SysEqu.a:727
ioFlAttrib              EQU     $1E       ; SysEqu.a:551
ioFlBkDat               EQU     $50       ; SysEqu.a:608
ioFlClpSiz              EQU     $68       ; SysEqu.a:611
ioFlCrDat               EQU     $48       ; SysEqu.a:561
ioFlParID               EQU     $64       ; SysEqu.a:610
ioFlStBlk               EQU     $34       ; SysEqu.a:555
ioFlUsrWds              EQU     $20       ; SysEqu.a:553
ioFlxFndrInfo           EQU     $54       ; SysEqu.a:609
ioFSVrsn                EQU     $20       ; SysEqu.a:667
ioId                    EQU     $23       ; SysEqu.a:729
ioLEOF                  EQU     $1C       ; SysEqu.a:566
ioMix                   EQU     $1C       ; SysEqu.a:726
ioNamePtr               EQU     $12       ; SysEqu.a:709
ioNewDirID              EQU     $24       ; SysEqu.a:671
ioNewName               EQU     $1C       ; SysEqu.a:545
ioNewType               EQU     $1C       ; SysEqu.a:570
ioNumDone               EQU     $28       ; SysEqu.a:529
ioOwnBuf                EQU     $1C       ; SysEqu.a:541
ioPermssn               EQU     $1B       ; SysEqu.a:540
ioPMSPFlg               EQU     $1A       ; SysEqu.a:1268
ioPMSPHook              EQU     $1C       ; SysEqu.a:1269
ioPosMode               EQU     $2C       ; SysEqu.a:530
ioPosOffset             EQU     $2E       ; SysEqu.a:531
ioQElSize               EQU     $32       ; SysEqu.a:512
ioQType                 EQU     $2        ; SysEqu.a:450
ioRefNum                EQU     $18       ; SysEqu.a:522
ioReqCount              EQU     $24       ; SysEqu.a:535
ioResult                EQU     $10       ; SysEqu.a:518
ioSEBlkPtr              EQU     $22       ; SysEqu.a:730
ioSlot                  EQU     $22       ; SysEqu.a:728
ioTrap                  EQU     $6        ; SysEqu.a:515
ioVAtrb                 EQU     $26       ; SysEqu.a:581
ioVBkup                 EQU     $48       ; SysEqu.a:635
ioVClpSiz               EQU     $34       ; SysEqu.a:587
ioVCrDate               EQU     $1E       ; SysEqu.a:579
ioVDirCnt               EQU     $56       ; SysEqu.a:639
ioVDRefNum              EQU     $44       ; SysEqu.a:633
ioVDrvInfo              EQU     $42       ; SysEqu.a:632
ioVDrvNum               EQU     $16       ; SysEqu.a:576
ioVFilCnt               EQU     $52       ; SysEqu.a:638
ioVFndrInfo             EQU     $5A       ; SysEqu.a:640
ioVFrBlk                EQU     $3E       ; SysEqu.a:590
ioVFSID                 EQU     $46       ; SysEqu.a:634
ioVLsMod                EQU     $22       ; SysEqu.a:628
ioVNmAlBlks             EQU     $2E       ; SysEqu.a:585
ioVNmFls                EQU     $28       ; SysEqu.a:582
ioVNPtr                 EQU     $12       ; SysEqu.a:577
ioVolIndex              EQU     $1C       ; SysEqu.a:578
ioVQElSize              EQU     $40       ; SysEqu.a:575
ioVRefNum               EQU     $16       ; SysEqu.a:520
ioVSeqNum               EQU     $4C       ; SysEqu.a:636
ioVSigWord              EQU     $40       ; SysEqu.a:629
ioVWrCnt                EQU     $4E       ; SysEqu.a:637
ioWDDirID               EQU     $30       ; SysEqu.a:663
ioWDIndex               EQU     $1A       ; SysEqu.a:660
ioWDProcID              EQU     $1C       ; SysEqu.a:661
ioWDVRefNum             EQU     $20       ; SysEqu.a:662
iPrRefNum               EQU     $952      ; PrPrivate.a:187
iRST                    EQU     $80       ; HardwareEqu.a:226
isCPort                 EQU     $E        ; ColorEqu.a:272
iSEL                    EQU     $4        ; HardwareEqu.a:235
isPixMap                EQU     $F        ; ColorEqu.a:271
isSWIM                  EQU     $17C      ; SonyEqu.a:356  SonyVars: $FF = the disk chip is a SWIM, 0 = an IWM
ITabHidden              EQU     $0        ; ColorEqu.a:352
ITabInfo                EQU     $6        ; ColorEqu.a:355
iTabRes                 EQU     $4        ; ColorEqu.a:349
ITabSeed                EQU     $0        ; ColorEqu.a:348
itemCmd                 EQU     $1        ; ToolEqu.a:228
itemIcon                EQU     $0        ; ToolEqu.a:227
itemMark                EQU     $2        ; ToolEqu.a:229
items                   EQU     $9C       ; ToolEqu.a:437
itemStyle               EQU     $3        ; ToolEqu.a:230
itl2FlagsOffset         EQU     $8        ; ScriptEqu.a:542
itl2Id                  EQU     $2        ; ScriptPriv.a:1611
itlbDate                EQU     $2        ; ScriptEqu.a:489
itlbEncoding            EQU     $A        ; ScriptEqu.a:493
itlbFlags               EQU     $6        ; ScriptEqu.a:491
itlbIcon                EQU     $12       ; ScriptEqu.a:498
itlbKeys                EQU     $10       ; ScriptEqu.a:497
itlbLang                EQU     $C        ; ScriptEqu.a:494
itlbNumber              EQU     $0        ; ScriptEqu.a:488
itlbNumRep              EQU     $E        ; ScriptEqu.a:495
itlbSort                EQU     $4        ; ScriptEqu.a:490
itlbToken               EQU     $8        ; ScriptEqu.a:492
itlcFlags               EQU     $7        ; ScriptEqu.a:476
itlcFontForce           EQU     $4        ; ScriptEqu.a:473
itlcIconOffset          EQU     $8        ; ScriptEqu.a:477
itlcIntlForce           EQU     $5        ; ScriptEqu.a:474
itlcSystem              EQU     $0        ; ScriptEqu.a:471
itlResource             EQU     $40       ; ScriptEqu.a:928
itmData                 EQU     $D        ; ToolEqu.a:449
itmRect                 EQU     $4        ; ToolEqu.a:447
itmType                 EQU     $C        ; ToolEqu.a:448
iTTable                 EQU     $6        ; ColorEqu.a:350
iuGetIntl               EQU     $6        ; PackMacs.a:51
iuMagString             EQU     $A        ; PackMacs.a:58
IWMInitMode             EQU     $17       ; HardwarePrivateEqu.a:282
iwmMode                 EQU     $17       ; SonyEqu.a:85
iwmOff                  EQU     $1        ; Private.a:426
iwmOn                   EQU     $81       ; Private.a:425
JADBProc                EQU     $6B8      ; SysEqu.a:55
JAdjEOF                 EQU     $794      ; Private.a:245
JAllocNode              EQU     $758      ; Private.a:231
JBasicIO                EQU     $720      ; Private.a:217
JBlkAlloc               EQU     $77C      ; Private.a:239
JBlkDeAlloc             EQU     $780      ; Private.a:240
JBlockMove              EQU     $4B8      ; Private.a:200
JBMChk                  EQU     $7C0      ; Private.a:312
JBTClose                EQU     $730      ; Private.a:221
JBTDelete               EQU     $734      ; Private.a:222
JBTFlush                EQU     $738      ; Private.a:223
JBTGetRecord            EQU     $73C      ; Private.a:224
JBTInsert               EQU     $740      ; Private.a:225
JBTOpen                 EQU     $744      ; Private.a:226
JBTSearch               EQU     $748      ; Private.a:227
JBTUpdate               EQU     $74C      ; Private.a:228
JCacheFlush             EQU     $6F4      ; Private.a:291
JCacheRdIP              EQU     $71C      ; Private.a:214
JCacheWrIP              EQU     $718      ; Private.a:213
jcButton                EQU     $2        ; SysEqu.a:1059
jcEvent                 EQU     $4        ; SysEqu.a:1061
jcGetKeys               EQU     $3        ; SysEqu.a:1060
jcGetMouse              EQU     $1        ; SysEqu.a:1058
JChar2Pixel             EQU     $79C      ; Private.a:302
JCheckLoad              EQU     $7F0      ; Private.a:260
JCheckReMount           EQU     $6C0      ; Private.a:277
JCkExtFS                EQU     $7B8      ; Private.a:310
JClkNoMem               EQU     $54C      ; Private.a:251
JCmpFrm                 EQU     $7E8      ; Private.a:258
JCMSetUp                EQU     $770      ; Private.a:237
jControl                EQU     $242      ; SonyEqu.a:620  RAM vector to jtControl
JCrsrObscure            EQU     $81C      ; Private.a:101
jcTickCount             EQU     $0        ; SysEqu.a:1057
jDCDReset               EQU     $B48      ; SonyEqu.a:629
JDDPWrite               EQU     $2A2      ; vardefs2.a:114  .MPP variables: address of the routine that sends a DDP packet
JDeallocFile            EQU     $764      ; Private.a:234
jDiskPrime              EQU     $226      ; SonyEqu.a:613  RAM vector to jtDiskPrime
jDiskSel                EQU     $B40      ; SonyEqu.a:627
JDisptch                EQU     $6E4      ; Private.a:286
JDoEject                EQU     $7DC      ; SysEqu.a:1385
JDtrmV1                 EQU     $778      ; Private.a:238
JDtrmV2                 EQU     $6C4      ; Private.a:278
JDTrmV3                 EQU     $7BC      ; Private.a:311
JExtBTFile              EQU     $760      ; Private.a:233
JExtendFile             EQU     $768      ; Private.a:235
JFClose                 EQU     $6CC      ; Private.a:280
jFigTrkSpd              EQU     $222      ; SonyEqu.a:612  RAM vector to jtFigTrkSpd
JFileClose              EQU     $7A4      ; Private.a:247
JFileOpen               EQU     $784      ; Private.a:241
JFileRead               EQU     $7A8      ; Private.a:248
JFileWrite              EQU     $7AC      ; Private.a:249
JFindDrive              EQU     $6C8      ; Private.a:279
JFlushCache             EQU     $700      ; Private.a:207
JFlushMDB               EQU     $6D0      ; Private.a:281
JFndFilName             EQU     $78C      ; Private.a:243
JFreeNode               EQU     $75C      ; Private.a:232
JGetBlock               EQU     $704      ; Private.a:208
JGetNode                EQU     $750      ; Private.a:229
JGoDriver               EQU     $6D4      ; Private.a:282
JHideCursor             EQU     $800      ; Private.a:94
JIAZInit                EQU     $6E8      ; Private.a:288
JIAZPostInit            EQU     $6EC      ; Private.a:289
JInitCrsr               EQU     $814      ; Private.a:99
JLaunchInit             EQU     $6F0      ; Private.a:290
JLg2Phys                EQU     $6FC      ; Private.a:206
JLocCRec                EQU     $7C8      ; Private.a:314
jMakeSpdTbl             EQU     $24E      ; SonyEqu.a:623  RAM vector to jtMakeSpdTbl
JMapFBlock              EQU     $7D0      ; Private.a:316
JMarkBlock              EQU     $708      ; Private.a:209
jMRdAddr                EQU     $680      ; SonyEqu.a:632  the vector of mRdAddr
jMRdData                EQU     $684      ; SonyEqu.a:633  the vector of mRdData
JMtCheck                EQU     $6BC      ; Private.a:276
jMWrData                EQU     $688      ; SonyEqu.a:634  the vector of mWrData
JNewMap                 EQU     $7EC      ; Private.a:259
JPermssnChk             EQU     $788      ; Private.a:242
JPixel2Char             EQU     $798      ; Private.a:301
jPlayCtl                EQU     $10       ; SysEqu.a:1055
JPrimeTime              EQU     $568      ; Private.a:203
jRdAddr                 EQU     $22A      ; SonyEqu.a:614  RAM vector to jtRdAddr
JRdBlocks               EQU     $724      ; Private.a:218
jRdData                 EQU     $22E      ; SonyEqu.a:615  RAM vector to jtRdData
JReadBM                 EQU     $7D8      ; Private.a:318
jRecal                  EQU     $23E      ; SonyEqu.a:619  RAM vector to jtRecal
jRecordCtl              EQU     $11       ; SysEqu.a:1056
JRelBlock               EQU     $70C      ; Private.a:210
JRelNode                EQU     $754      ; Private.a:230
jReSeek                 EQU     $24A      ; SonyEqu.a:622  RAM vector to jtReSeek
JRfNCall                EQU     $790      ; Private.a:244
jSeek                   EQU     $236      ; SonyEqu.a:617  RAM vector to jtSeek
JSegStack               EQU     $7E0      ; Private.a:254
jSendCmd                EQU     $B44      ; SonyEqu.a:628
JSetCrsr                EQU     $818      ; Private.a:100
jSetUpPoll              EQU     $23A      ; SonyEqu.a:618  RAM vector to jtSetUpPoll
JSetUpTags              EQU     $72C      ; Private.a:220
JShieldCursor           EQU     $808      ; Private.a:96
JShowCursor             EQU     $804      ; Private.a:95
JSoundDead              EQU     $6E0      ; Private.a:285
JStdArc                 EQU     $10F4     ; ColorEqu.a:414
JStdBits                EQU     $11AC     ; ColorEqu.a:415
JStdComment             EQU     $11C4     ; ColorEqu.a:416
JStdGetPic              EQU     $11B8     ; ColorEqu.a:417
JStdLine                EQU     $1040     ; ColorEqu.a:418
JStdOpcode              EQU     $1DE0     ; ColorEqu.a:430
JStdOval                EQU     $10D8     ; ColorEqu.a:419
JStdPoly                EQU     $1114     ; ColorEqu.a:420
JStdPutPic              EQU     $11C0     ; ColorEqu.a:421
JStdRect                EQU     $1080     ; ColorEqu.a:422
JStdRgn                 EQU     $1144     ; ColorEqu.a:423
JStdRRect               EQU     $10BC     ; ColorEqu.a:424
JStdText                EQU     $1008     ; ColorEqu.a:425
JStdTxMeas              EQU     $11B4     ; ColorEqu.a:427
JSuperLoad              EQU     $7E4      ; Private.a:257
JSwapFont               EQU     $8E0      ; Private.a:104
JSyncWait               EQU     $6DC      ; Private.a:284
JTrashBlocks            EQU     $710      ; Private.a:211
JTrashVBlks             EQU     $714      ; Private.a:212
JTreeSearch             EQU     $7CC      ; Private.a:315
JTruncateFile           EQU     $76C      ; Private.a:236
JTstMod                 EQU     $7C4      ; Private.a:313
JUpdAltMDB              EQU     $7B4      ; Private.a:309
JWaitUntil              EQU     $6D8      ; Private.a:283
jWakeUp                 EQU     $246      ; SonyEqu.a:621  RAM vector to jtWakeUp
JWrBlocks               EQU     $728      ; Private.a:219
jWrData                 EQU     $232      ; SonyEqu.a:616  RAM vector to jtWrData
JXFSearch               EQU     $7D4      ; Private.a:317
kbdAddr                 EQU     $2        ; AppleDeskBusPriv.a:53
KbdDSize                EQU     $32       ; ADBMgr.a:1256  size of the keyboard data
KBufLen                 EQU     10        ; ADBMgr.a:1247  size of a command buffer: a busy byte, a length byte, 8 data bytes
KCHRPtr                 EQU     $14       ; ADBMgr.a:1251  keyboard data: the pointer to the KCHR, the table of characters
kCkDelta                EQU     $3840     ; SonyEqu.a:464
kDskVBLTime             EQU     $1E       ; SonyEqu.a:462
kEFAll                  EQU     $1        ; FSPrivate.a:53
kEFContig               EQU     $2        ; FSPrivate.a:52
kEjectTime              EQU     $1D4C     ; SonyEqu.a:457
kEjectWait              EQU     -$4       ; SonyEqu.a:458
KeyBits                 EQU     $4        ; ADBMgr.a:1250  keyboard data: one bit for each key that is down, 16 bytes
keyBoardType            EQU     $A        ; SysEqu.a:865
keyCacheMin             EQU     $800      ; ScriptPriv.a:1660
keyCacheSlop            EQU     $200      ; ScriptPriv.a:1661
keyDwnEvt               EQU     $3        ; SysEqu.a:325
keyUpEvt                EQU     $4        ; SysEqu.a:326
kFCtrash                EQU     $1        ; FSPrivate.a:267
kGBexist                EQU     $2        ; FSPrivate.a:277
kGBnoRead               EQU     $4        ; FSPrivate.a:276
kGBRead                 EQU     $1        ; FSPrivate.a:278
kGBrelease              EQU     $8        ; FSPrivate.a:275
kHdSetTime              EQU     $12C      ; SonyEqu.a:456
KI1ADRS                 EQU     6         ; Elems68K1.a:93  PACK 5: bytes to remove from the stack for 1 operand
KI2ADRS                 EQU     10        ; Elems68K1.a:94  PACK 5: bytes to remove from the stack for 2 operands
KI3ADRS                 EQU     14        ; Elems68K1.a:95  PACK 5: bytes to remove from the stack for 3 operands
killCode                EQU     $1        ; SysEqu.a:419
killGetReq              EQU     $101      ; ATalkEqu.a:256
killNBP                 EQU     $FE       ; ATalkEqu.a:138
killSendReq             EQU     $102      ; ATalkEqu.a:257
KMnumEx                 EQU     $84       ; ADBMgr.a:1263  KMAP: the number of exceptions, with the exceptions after it
KMstart                 EQU     $4        ; ADBMgr.a:1262  KMAP: the table of 128 virtual key codes
KNoADBOp                EQU     $1C       ; ADBMgr.a:1253  keyboard data: if not 0, do not send commands to the keyboard
KNumBufs                EQU     $1D       ; ADBMgr.a:1254  keyboard data: the number of command buffers that follow
kPowerOn                EQU     $FA0      ; SonyEqu.a:460
kRBdirty                EQU     $4        ; FSPrivate.a:287
kRBtrash                EQU     $2        ; FSPrivate.a:288
kRBwrite                EQU     $1        ; FSPrivate.a:289
kROMMapRefNum           EQU     $1        ; ResourceMgrPriv.a:376
kRWPOff                 EQU     $5        ; SonyEqu.a:461
kSectTime               EQU     $64       ; SonyEqu.a:459
kSeekTime               EQU     $78       ; SonyEqu.a:455
kSpdChgTime             EQU     $5DC      ; SonyEqu.a:463
kTFTrunExt              EQU     $1        ; FSPrivate.a:58
kybdADBAddr             EQU     $2        ; ScriptPriv.a:1662
lapDstAdr               EQU     $0        ; ATalkEqu.a:106
lapHdSz                 EQU     $3        ; ATalkEqu.a:109
LAPMgrCall              EQU     $2        ; LAPEqu.a:70
lapProtErr              EQU     -$5E      ; SysErr.a:419
lapSrcAdr               EQU     $1        ; ATalkEqu.a:107
lapType                 EQU     $2        ; ATalkEqu.a:108
LAPWrtRtn               EQU     $2B4      ; LAPvars2.a:51  .MPP variables: the address at which the caller of the write routine continues
LastAct                 EQU     $1A       ; PowerPrivEqu.a:632
LastCTable              EQU     $6        ; ColorEqu.a:336
LastDepth               EQU     $D40      ; ColorEqu.a:113
lastDrive               EQU     $154      ; SonyEqu.a:338
LastFOND                EQU     $BC2      ; ToolEqu.a:106
LastFore                EQU     $D36      ; ColorEqu.a:111
lastGrafGlob            EQU     -$CA      ; QuickEqu.a:274
LastHd                  EQU     $1E       ; PowerPrivEqu.a:633
LastInvert              EQU     $C        ; ColorEqu.a:338
lastKanjiVerb           EQU     $4C       ; ScriptMgrKeyGetSet.a:1926  GetScript and SetScript: last number of the private variables of the Japanese system
LastLevel               EQU     $D        ; PowerPrivEqu.a:625
lastMBSave              EQU     $0        ; Private.a:495
lastMenu                EQU     $0        ; ToolEqu.a:209
LastMode                EQU     $D3E      ; ColorEqu.a:112
LastOfst                EQU     $A        ; ColorEqu.a:337
lastRight               EQU     $2        ; ToolEqu.a:210
LastSPExtra             EQU     $B4C      ; ToolEqu.a:102
lbackOff                EQU     $2C0      ; LAPvars2.a:59  .MPP variables: the backoff mask of this packet
leading                 EQU     $6        ; QuickEqu.a:75
left                    EQU     $2        ; QuickEqu.a:82
leftComment             EQU     $2C       ; ScriptEqu.a:924
leftDelims              EQU     $24       ; ScriptEqu.a:922
leftH                   EQU     $16       ; ColorEqu.a:129
LEFTMOSTEDGE            EQU     $22       ; ColorEqu.a:144
leftOverChars           EQU     $2        ; ScriptEqu.a:784
LenBTCB                 EQU     $36       ; FSPrivate.a:366
lenCBH                  EQU     $1C       ; FSPrivate.a:254
lenCMVars               EQU     $8C       ; FSPrivate.a:466
LenCQH                  EQU     $C        ; FSPrivate.a:235
lendir                  EQU     $46       ; FSPrivate.a:423
LenErrCnt               EQU     $336      ; LAPvars2.a:167  .MPP counter: frames with an incorrect length
lenExt                  EQU     $4        ; FSPrivate.a:209
lenfil                  EQU     $66       ; FSPrivate.a:458
lenFXVars               EQU     $16       ; FSPrivate.a:224
lengthErr               EQU     -$4       ; ATalkEqu.a:116
lenND                   EQU     $E        ; FSPrivate.a:320
lenthd                  EQU     $2E       ; FSPrivate.a:431
lenTPR                  EQU     $6        ; FSPrivate.a:304
lenWdLen                EQU     $4        ; ResourceMgrPriv.a:371
lenxdr                  EQU     $C        ; FSPrivate.a:213
lenxkr                  EQU     $8        ; FSPrivate.a:203
Level4Cnt               EQU     $6D       ; PowerPrivEqu.a:652
lhTab                   EQU     $8        ; ToolEqu.a:875
Line1010                EQU     $28       ; SysEqu.a:173
lineProc                EQU     $4        ; QuickEqu.a:138
LInit                   EQU     $10       ; LAPEqu.a:27
listener                EQU     $1E       ; ATalkEqu.a:150
LKADR1                  EQU     $A        ; FPEqus.a:59  FP68K frame: the first address on the stack, the DST operand
LKADR2                  EQU     $E        ; FPEqus.a:60  FP68K frame: the second address on the stack, the SRC operand
LKADR3                  EQU     $12       ; FPEqus.a:61  FP68K frame: the third address on the stack, the decform of FOB2D
lkUp                    EQU     $2        ; ATalkEqu.a:48
lkUpReply               EQU     $3        ; ATalkEqu.a:49
lngDateFmt              EQU     $131      ; PackMacs.a:98
LoadLockSw              EQU     -2        ; DialogMgr.a:323  ScanAD: read the resources of the items and prevent a purge
loadNBP                 EQU     $F9       ; ATalkEqu.a:132
lock                    EQU     $7        ; SysEqu.a:392
longDateFound           EQU     $1        ; ScriptEqu.a:783
LongDateRecSize         EQU     $1C       ; ScriptEqu.a:700  size of a LongDateRec: 14 words
longDay                 EQU     $0        ; PackMacs.a:130
longDDP                 EQU     $2        ; ATalkEqu.a:95
longYear                EQU     $3        ; PackMacs.a:133
lookupName              EQU     $FB       ; ATalkEqu.a:135
LookupPtr               EQU     $29A      ; vardefs2.a:112  .MPP variables: the code of the names information socket. Bit 31 = 1 if the socket is open
lookupReply             EQU     $F2       ; ATalkEqu.a:125
lowerListOffset         EQU     $12       ; ScriptEqu.a:548
lowLong                 EQU     $4        ; ScriptEqu.a:705
LowWarn                 EQU     $22       ; PowerPrivEqu.a:634
lpMSGvalid              EQU     $50       ; PowerPrivEqu.a:638
lpSICNHndl              EQU     $6E       ; PowerPrivEqu.a:653
lpSTR0Ptr               EQU     $72       ; PowerPrivEqu.a:654
LUQElPtr                EQU     $2AA      ; vardefs2.a:116  .MPP variables: pointer to csCode of the block that answers lookups
LUQElSize               EQU     $98       ; vardefs2.a:135  size of the block that answers a lookup
LWSrvrWks               EQU     $5        ; LAPEqu.a:43
macClock                EQU     -$709D    ; HardwareEqu.a:205
macConst                EQU     $1C015    ; HardwareEqu.a:211
MachineNumber           EQU     $8        ; HardwarePrivateEqu.a:2856
machineType             EQU     $2        ; SysEqu.a:860
MacJmp                  EQU     $120      ; Private.a:118
MacSCSIBase             EQU     $5FF000   ; HardwareEqu.a:503
MAErrProc               EQU     $BE8      ; ToolEqu.a:722
magentaColor            EQU     $89       ; QuickEqu.a:237
mainScreen              EQU     $B        ; QuickEqu.a:410
majorBaseOS             EQU     $C        ; ROMEqu.a:109
MajRAMSp                EQU     $81       ; ROMEqu.a:135
mAllocCnt               EQU     $14       ; SysEqu.a:1107
mapChanged              EQU     $5        ; ToolEqu.a:41
MapCnt                  EQU     -$C       ; SCSIBoot.a:211
mapCompact              EQU     $6        ; ToolEqu.a:40
mapEmergOffset          EQU     -$8       ; IntlTokenize: a long before the class table in 'itl4', the address for an exit with an error (IntlResourcesPriv.a:279)
mapExtendOffset         EQU     -$4       ; IntlTokenize: a long before the class table in 'itl4', the offset of the code for 2-byte characters (IntlResourcesPriv.a:280)
mapOffset               EQU     $14       ; ScriptEqu.a:639
MapperBase              EQU     $FC0000   ; HardwareEqu.a:598
mapReadErr              EQU     -$C7      ; SysErr.a:222
mapReadOnly             EQU     $7        ; ToolEqu.a:39
mapSize                 EQU     $C        ; ResourceMgrPriv.a:185
MapTrue                 EQU     -$1       ; ToolEqu.a:63
MAscent                 EQU     -$8       ; StandardMDEF.a:351  stack frame of MDEF 0: FontInfo record, the ascent
mask                    EQU     $20       ; QuickEqu.a:96
maskADBCmd              EQU     $C        ; AppleDeskBusPriv.a:49
MASuperTab              EQU     $BEC      ; ToolEqu.a:723
mAttr                   EQU     $16       ; ResourceMgrPriv.a:269
MaxBigSkt               EQU     $FE       ; vardefs2.a:91  the last dynamic socket
maxCmdSize              EQU     $242      ; ATalkEqu.a:423
MaxDB                   EQU     $344      ; FSPrivate.a:498
maxExtOff               EQU     $8        ; FSPrivate.a:210
maxGCRSectors           EQU     $C        ; SonyEqu.a:220
maxH                    EQU     $14       ; ColorEqu.a:128
MAXINT                  EQU     32767     ; Elems68K1.a:116  PACK 5: the largest step for the function Scalb
maxMFMSectors           EQU     $12       ; SonyEqu.a:217
maxSize                 EQU     $800000   ; SysEqu.a:406  a block size that is larger than a heap in 8 MB of RAM
maxToGet                EQU     $28       ; ATalkEqu.a:168
maxTries                EQU     $4        ; SonyEqu.a:549
maxUTEntries            EQU     $80       ; SysEqu.a:43
MBarEnable              EQU     $A20      ; ToolEqu.a:237
MBarHeight              EQU     $BAA      ; ToolEqu.a:242
MBarHook                EQU     $A2C      ; ToolEqu.a:238
mBarNFnd                EQU     -$7E      ; SysErr.a:682
mbBitsSave              EQU     $8        ; Private.a:508
mbBotScroll             EQU     $16       ; Private.a:515
mbBufSize               EQU     $22       ; HardwareEqu.a:1061
MBDFHndl                EQU     $B58      ; ToolEqu.a:786
mbDotAddr               EQU     $CA8      ; HardwareEqu.a:1064
mbEntrySize             EQU     $1C       ; Private.a:517
mbIconState             EQU     $12       ; Private.a:502
mbItemRect              EQU     $6        ; Private.a:497
mbLeftDir               EQU     $1        ; Private.a:525
mBlocAddr               EQU     $CAC      ; HardwareEqu.a:1065
mbMenu1Loc              EQU     $A        ; ToolEqu.a:821
mbMenuDelay             EQU     $E        ; Private.a:498
mbMenuDir               EQU     $C        ; Private.a:509
mbMenuDrag              EQU     $F        ; Private.a:499
mbMLHandle              EQU     $10       ; Private.a:513
mbMLOffset              EQU     $E        ; Private.a:512
mbRectSave              EQU     $0        ; Private.a:507
mbResID                 EQU     $4        ; Private.a:481
MBSaveLoc               EQU     $B5C      ; ToolEqu.a:787
mbSaveSize              EQU     $A8       ; Private.a:518
mbSign                  EQU     $CA6      ; HardwareEqu.a:1063
mbTopScroll             EQU     $14       ; Private.a:514
mbUglyScroll            EQU     $10       ; Private.a:500
mButDwnEvt              EQU     $1        ; SysEqu.a:323
mButUpEvt               EQU     $2        ; SysEqu.a:324
mCCMask                 EQU     $60       ; ToolEqu.a:488
mChooseMsg              EQU     $1        ; ToolEqu.a:648
mctAllIds               EQU     -$61      ; ToolEqu.a:822
mctAllItems             EQU     -$62      ; ToolEqu.a:827
mctEntrySize            EQU     $1E       ; ToolEqu.a:802
mctID                   EQU     $0        ; ToolEqu.a:795
mctItem                 EQU     $2        ; ToolEqu.a:796
mctLastIDIndic          EQU     -$63      ; ToolEqu.a:828
mctReserved             EQU     $1C       ; ToolEqu.a:801
mctRGB1                 EQU     $4        ; ToolEqu.a:797
mctRGB2                 EQU     $A        ; ToolEqu.a:798
mctRGB3                 EQU     $10       ; ToolEqu.a:799
mctRGB4                 EQU     $16       ; ToolEqu.a:800
MDescent                EQU     -$6       ; StandardMDEF.a:350  stack frame of MDEF 0: the descent
mDevType                EQU     $4        ; VideoEqu.a:37
MDfilterProc            EQU     $C        ; DialogMgr.a:1176
MDitemAdd               EQU     8         ; DialogMgr.a:1175
mdy                     EQU     $0        ; ScriptEqu.a:797
memAZErr                EQU     -$71      ; SysErr.a:206
memBCErr                EQU     -$73      ; SysErr.a:208
memFullErr              EQU     -$6C      ; SysErr.a:201
memLockedErr            EQU     -$75      ; SysErr.a:210
memPurErr               EQU     -$70      ; SysErr.a:204
memROZErr               EQU     -$63      ; SysErr.a:200
memROZWarn              EQU     -$63      ; SysErr.a:198
memWZErr                EQU     -$6F      ; SysErr.a:203
menu1Size               EQU     $6        ; Private.a:482  the menu list: the size of its header, before the first menu
menu2Size               EQU     $6        ; Private.a:487
menuBlkSize             EQU     $E        ; ToolEqu.a:223
MenuCInfo               EQU     $D50      ; ToolEqu.a:788
menuData                EQU     $E        ; ToolEqu.a:222
menuDefHandle           EQU     $6        ; ToolEqu.a:220
menuDelay               EQU     $7E       ; Private.a:526
MenuDisable             EQU     $B54      ; ToolEqu.a:785
menuDrag                EQU     $7F       ; Private.a:527
menuEnable              EQU     $A        ; ToolEqu.a:221
MenuFlash               EQU     $A24      ; ToolEqu.a:235
menuHeight              EQU     $4        ; ToolEqu.a:219
menuHoH                 EQU     $0        ; Private.a:488
MenuHook                EQU     $A30      ; ToolEqu.a:236
menuID                  EQU     $0        ; ToolEqu.a:217
menuLeft                EQU     $4        ; ToolEqu.a:213
MenuList                EQU     $A1C      ; ToolEqu.a:234
menuoH                  EQU     $0        ; ToolEqu.a:212  entry of the menu list: the handle of the menu
menuPrgErr              EQU     $54       ; SysErr.a:615
menuTitleSave           EQU     $2        ; Private.a:486
menuWidth               EQU     $2        ; ToolEqu.a:218
MFHeight                EQU     -$2       ; StandardMDEF.a:348  stack frame of MDEF 0: the height of a menu item. It replaces the leading in the FontInfo record
mfmDisk                 EQU     $17       ; SonyEqu.a:299  variables of a drive: $FF = an MFM disk
mfmDrive                EQU     $16       ; SonyEqu.a:298  variables of a drive: $FF = a SuperDrive
mfmDrvAdr               EQU     5         ; SonyEqu.a:486  drive signal: 1 = a SuperDrive
mfmMode                 EQU     $17D      ; SonyEqu.a:357  SonyVars: $FF = the SWIM uses its own registers, 0 = it operates as an IWM
mfmModeAdr              EQU     6         ; SonyEqu.a:478  drive command: go to the constant speed for MFM disks
mfmSectTime             EQU     $4B       ; SonyEqu.a:216  the time of one MFM sector, 7.5 ms, in units of 0.1 ms
mfmStsCode              EQU     $A        ; SonyEqu.a:595  status call: SuperDrive, MFM disk, 1440K, SWIM
MFSVCBLen               EQU     $5E       ; FSEqu.a:280
minFree                 EQU     $C        ; InternalOnlyEqu.a:172
minFree24               EQU     $C        ; InternalOnlyEqu.a:173
minH                    EQU     $12       ; ColorEqu.a:127
minorBaseOS             EQU     $A        ; ROMEqu.a:107
minorLength             EQU     $B        ; ROMEqu.a:108
minorStep               EQU     $1000000  ; SlotEqu.a:72
MinROMSp                EQU     $82       ; ROMEqu.a:136
minSeed                 EQU     $3FF      ; QuickEqu.a:490
minSync                 EQU     $4        ; SonyEqu.a:505
minus5Off               EQU     $40       ; PowerPrivEqu.a:918
minute                  EQU     $8        ; SysEqu.a:803
minuteMask              EQU     $20       ; ScriptEqu.a:733
MMENUHANDLE             EQU     $14       ; StandardMDEF.a:339  stack frame of MDEF 0: the menu handle
MMENURECT               EQU     $10       ; StandardMDEF.a:340  stack frame of MDEF 0: address of the menu rectangle
MMESSAGE                EQU     $18       ; StandardMDEF.a:338  stack frame of MDEF 0: the message
mNames                  EQU     $1A       ; ResourceMgrPriv.a:272
mNext                   EQU     $10       ; ResourceMgrPriv.a:267
ModemAorB               EQU     $1        ; Private.a:459
ModemInstalled          EQU     $3        ; Private.a:461
modemOff                EQU     $8        ; Private.a:432
modemOn                 EQU     $88       ; Private.a:431
ModemPwr                EQU     $0        ; Private.a:458
modemRead               EQU     $58       ; Private.a:408
monthMask               EQU     $4        ; ScriptEqu.a:730
months                  EQU     $70       ; PackMacs.a:96
mornStr                 EQU     $C        ; PackMacs.a:84
mouseAddr               EQU     $3        ; AppleDeskBusPriv.a:54
mouseMovedMessage       EQU     $FA       ; SysEqu.a:349
moveTime                EQU     $32       ; AppleDeskBusPriv.a:56
MPOINT                  EQU     $C        ; StandardMDEF.a:341  stack frame of MDEF 0: the mouse position
mPopUpMsg               EQU     $3        ; ToolEqu.a:813
mppUnitNum              EQU     $9        ; ATalkEqu.a:20
MpTblStr                EQU     $40       ; FSEqu.a:370
mRefNum                 EQU     $14       ; ResourceMgrPriv.a:268
mSizeMsg                EQU     $2        ; ToolEqu.a:649
MSQueue                 EQU     $8        ; InternalOnlyEqu.a:589  Time Manager globals: queue header of the tasks
mTable                  EQU     $2        ; VideoEqu.a:35
mTitleSpace             EQU     13        ; StandardMBDF.a:312  MBDF 0: the space between two titles
mtrOff                  EQU     $1000     ; HardwareEqu.a:154
mtrOffAdr               EQU     $9        ; SonyEqu.a:482
mtrOn                   EQU     $1200     ; HardwareEqu.a:155
mtrOnAdr                EQU     $8        ; SonyEqu.a:481
mTypes                  EQU     $18       ; ResourceMgrPriv.a:271
mustFindCt              EQU     $5DC      ; SonyEqu.a:504
mVidParams              EQU     $1        ; VideoEqu.a:34
MWHICHITEM              EQU     $8        ; StandardMDEF.a:342  stack frame of MDEF 0: address of the selected item number
MWidMax                 EQU     -$4       ; StandardMDEF.a:349  stack frame of MDEF 0: the maximum width of a character, 2 less for Chicago (the SE looks for the width 14)
myd                     EQU     $3        ; ScriptEqu.a:800
MyIOPBA6                EQU     -$400     ; StartBoot.a:251
MyOwnBufA6              EQU     $400      ; StartBoot.a:253  the memory of BootMe (MYBOOT in the Portable): the buffer for an open file
MyPortA6                EQU     -$200     ; StartBoot.a:252  the memory of BootMe (MYBOOT in the Portable): the GrafPort of DrawBeepScreen
MyScrnImA6              EQU     $800      ; StartBoot.a:254  the memory of BootMe (MYBOOT in the Portable): the image of the startup screen
NANADD                  EQU     $2        ; SANEMacs.a:1558
NANCOMP                 EQU     $14       ; SANEMacs.a:1563
NANDIV                  EQU     $4        ; SANEMacs.a:1559
NANFINAN                EQU     $26       ; SANEMacs.a:1569
NANLOG                  EQU     $24       ; SANEMacs.a:1567
NANMUL                  EQU     $8        ; SANEMacs.a:1560
NANPOWER                EQU     $25       ; SANEMacs.a:1568
NANREM                  EQU     $9        ; SANEMacs.a:1561
NANSQRT                 EQU     $1        ; SANEMacs.a:1557
NANTRIG                 EQU     $21       ; SANEMacs.a:1565
NANZERO                 EQU     $15       ; SANEMacs.a:1564
nbp                     EQU     $2        ; ATalkEqu.a:29
nbpConfDiff             EQU     -$402     ; SysErr.a:428
nbpControl              EQU     $0        ; ATalkEqu.a:31
nbpDuplicate            EQU     -$403     ; SysErr.a:429
nbpID                   EQU     $1        ; ATalkEqu.a:33
nbpNISErr               EQU     -$405     ; SysErr.a:431
nbpNoConfirm            EQU     -$401     ; SysErr.a:427
nbpNotFound             EQU     -$404     ; SysErr.a:430
nbpTuple                EQU     $2        ; ATalkEqu.a:34
ndBlink                 EQU     $4        ; FSPrivate.a:311
ndHdrNode               EQU     $1        ; FSPrivate.a:313
ndLeafNode              EQU     $FF       ; FSPrivate.a:316
ndMapNode               EQU     $2        ; FSPrivate.a:314
ndNHeight               EQU     $9        ; FSPrivate.a:317
ndNRecs                 EQU     $A        ; FSPrivate.a:318
ndType                  EQU     $8        ; FSPrivate.a:312
negZcbFreeErr           EQU     $21       ; SysErr.a:610
netWorkEvt              EQU     $A        ; SysEqu.a:381
newAddr                 EQU     $16D      ; AppleDeskBusPriv.a:181  ADB variables: the new address of a device that moves
NewBufPtr               EQU     $8        ; DiskCachePriv.a:95
newCtlMsg               EQU     $3        ; ToolEqu.a:668
newIntf                 EQU     $13       ; SonyEqu.a:290
newIntfAdr              EQU     $F        ; SonyEqu.a:493
newLineChar             EQU     $D        ; ATalkEqu.a:575  command block of an AFP read: this character
newLineFlag             EQU     $C        ; ATalkEqu.a:574  command block of an AFP read: bit 7 = stop at the character newLineChar
NewMount                EQU     $34A      ; FSPrivate.a:136
newPat                  EQU     $1        ; QuickEqu.a:353
newSelfFlag             EQU     $1C       ; ATalkEqu.a:171
newSocket               EQU     $26       ; ATalkEqu.a:162
newTEFlags              EQU     $10       ; TextEditPriv.a:66
nextChan                EQU     $0        ; Sound.a:216
nextV                   EQU     $10       ; ColorEqu.a:126
nextWindow              EQU     $90       ; ToolEqu.a:170
ngHeaderOp              EQU     $C00      ; ColorEqu.a:256
niblTbl                 EQU     $25A      ; SonyEqu.a:626  RAM vector: the address of the table Nibl
nilHandleErr            EQU     -$6D      ; SysErr.a:202
nis                     EQU     $2        ; ATalkEqu.a:53
nKillQEl                EQU     $1C       ; ATalkEqu.a:173
nmFlags                 EQU     $6        ; Notification.a:18
nmIcon                  EQU     $10       ; Notification.a:22
nmMark                  EQU     $E        ; Notification.a:21
nmPrivate               EQU     $8        ; Notification.a:19
nmRefCon                EQU     $20       ; Notification.a:26
nmReserved              EQU     $C        ; Notification.a:20
nmResp                  EQU     $1C       ; Notification.a:25
nmSound                 EQU     $14       ; Notification.a:23
nmStr                   EQU     $18       ; Notification.a:24
nmType                  EQU     $8        ; Notification.a:13
nmTypErr                EQU     -$12B     ; SysErr.a:290
noAdrMkErr              EQU     -$43      ; SysErr.a:146
noATChg                 EQU     $6        ; PowerPrivEqu.a:784
noBridgeErr             EQU     -$5D      ; SysErr.a:418
noDataArea              EQU     -$450     ; SysErr.a:456
noDriveErr              EQU     -$40      ; SysErr.a:143
NoDtaCount              EQU     $34E      ; LAPvars2.a:173  .MPP counter: lapRTS frames with no data after them
noDtaMkErr              EQU     -$47      ; SysErr.a:150
NoEject                 EQU     $34B      ; FSPrivate.a:137
noErr                   EQU     $0        ; SysErr.a:23
NoHandCnt               EQU     $332      ; LAPvars2.a:166  .MPP counter: frames with a LAP type that has no handler
noMacDskErr             EQU     -$39      ; SysErr.a:93
noMark                  EQU     $0        ; ToolEqu.a:200
noMarkListOffset        EQU     $1A       ; ScriptEqu.a:552
noNybErr                EQU     -$42      ; SysErr.a:145
nonZerStat              EQU     $1        ; SonyEqu.a:521
noPMSP                  EQU     $6        ; FSPrivate.a:117
noQueueBit              EQU     $9        ; SysEqu.a:1246
noRelErr                EQU     -$44D     ; SysErr.a:453
noResp                  EQU     $40       ; SonyEqu.a:538
noSendResp              EQU     -$44F     ; SysErr.a:455
noteIcon                EQU     $1        ; ToolEqu.a:415
notOpenErr              EQU     -$1C      ; SysErr.a:58
notPatCopy              EQU     $C        ; QuickEqu.a:27
notPatXor               EQU     $E        ; QuickEqu.a:29
notSrcCopy              EQU     $4        ; QuickEqu.a:19
notSrcXor               EQU     $6        ; QuickEqu.a:21
noTypeErr               EQU     -$66      ; SysErr.a:193
npicVersion             EQU     $2FF      ; ColorEqu.a:197
nRelTag                 EQU     $40000000 ; InternalOnlyEqu.a:176
NRPtr                   EQU     $296      ; vardefs2.a:111  .MPP variables: the NBP code, NBPControl. Bit 31 = 1 if it is active
NRVars                  EQU     $29E      ; vardefs2.a:113  .MPP variables: pointer to the variables of NBP
nsDrvErr                EQU     -$38      ; SysErr.a:92
nSendRequest            EQU     $F8       ; ATalkEqu.a:247
nStyles                 EQU     $2        ; ToolEqu.a:873
nsvErr                  EQU     -$23      ; SysErr.a:72
ntEntity                EQU     $9        ; ATalkEqu.a:181
ntQElPtr                EQU     $1E       ; ATalkEqu.a:160
NTQueueHd               EQU     $2A6      ; vardefs2.a:115  .MPP variables: first element of the names table
NTSCcopy                EQU     $53       ; PowerPrivEqu.a:641
NTSCMaxX                EQU     $200      ; HardwareEqu.a:609
NTSCmode                EQU     $2        ; HardwareEqu.a:613
NTSCOffset              EQU     $8        ; HardwareEqu.a:610
ntSocket                EQU     $7        ; ATalkEqu.a:180
ntTuple                 EQU     $4        ; ATalkEqu.a:179
nullScrap               EQU     $4        ; ToolEqu.a:883
nullStSize              EQU     $8        ; ToolEqu.a:884
nullStyle               EQU     $10       ; ToolEqu.a:877
nuMacClock              EQU     -$7000    ; HardwareEqu.a:208
nuMacConst              EQU     $1C200    ; HardwareEqu.a:214
numFDBAdr               EQU     $10       ; AppleDeskBusPriv.a:55
numGotten               EQU     $2A       ; ATalkEqu.a:169
numOfBuffs              EQU     $2C       ; ATalkEqu.a:281
NumOfPHs                EQU     $22       ; vardefs2.a:48  .MPP variables: the bytes 8 and 12, the sizes of the first 2 tables below. The ROM does not read them
numOfResps              EQU     $2E       ; ATalkEqu.a:283
numSesss                EQU     $20       ; ATalkEqu.a:461
NumTables               EQU     $C        ; fontPrivate.a:401
numTrapMask             EQU     $3FF      ; HardwarePrivateEqu.a:2348
nxtComp                 EQU     $0        ; QuickEqu.a:497
nxtSrch                 EQU     $0        ; QuickEqu.a:502
ODDBUMP                 EQU     $1A       ; ColorEqu.a:143
ODDNUM                  EQU     $12       ; ColorEqu.a:142
offLinErr               EQU     -$41      ; SysErr.a:144
OldBufPtr               EQU     $4        ; DiskCachePriv.a:94
oldCrsrPat              EQU     $8000     ; QuickEqu.a:355
oldDisp                 EQU     $9        ; Private.a:113
oldNLines               EQU     -$E       ; TextEditPriv.a:192
oldPat                  EQU     $0        ; QuickEqu.a:352
oldSelfFlag             EQU     $1D       ; ATalkEqu.a:172
OldStructure            EQU     $9E6      ; ToolEqu.a:637
oneBitMode              EQU     $80       ; VideoEqu.a:44
ONEHALF                 EQU     $2A       ; ColorEqu.a:146
oneSecTicks             EQU     $3C       ; HardwareEqu.a:1073
oneToOne                EQU     $18       ; SonyEqu.a:226
OP3ADRS                 EQU     14        ; Elems68K1.a:106  PACK 5, bit of the operation code: 3 operands
opBitsRect              EQU     $90       ; ColorEqu.a:249
opBkColor               EQU     $F        ; ColorEqu.a:219
opBkPat                 EQU     $2        ; ColorEqu.a:206
opBkPixPat              EQU     $12       ; ColorEqu.a:222
opChExtra               EQU     $16       ; ColorEqu.a:226
opClip                  EQU     $1        ; ColorEqu.a:205
opcodeProc              EQU     $34       ; QuickEqu.a:461
opDataAreaPtr           EQU     $8        ; ApplDeskBus.a:18
opDefHilite             EQU     $1E       ; ColorEqu.a:236
opDHDVText              EQU     $2B       ; ColorEqu.a:245
opDHText                EQU     $29       ; ColorEqu.a:243
opDVText                EQU     $2A       ; ColorEqu.a:244
openATPSkt              EQU     $FE       ; ATalkEqu.a:253
opEndPic                EQU     $FF       ; ColorEqu.a:255
openErr                 EQU     -$17      ; SysErr.a:52
openSess                EQU     $FF       ; ATalkEqu.a:430
openSkt                 EQU     $F8       ; ATalkEqu.a:131
opFailed                EQU     $18       ; SonyEqu.a:542
opFgColor               EQU     $E        ; ColorEqu.a:218
opFillPat               EQU     $A        ; ColorEqu.a:214
opFillPixPat            EQU     $14       ; ColorEqu.a:224
OPFOMASK                EQU     $3800     ; FPEqus.a:132  SANE opword: the bits of the number format
opHiliteColor           EQU     $1D       ; ColorEqu.a:235
opHiliteMode            EQU     $1C       ; ColorEqu.a:234
opLongComment           EQU     $A1       ; ColorEqu.a:254
opLongText              EQU     $28       ; ColorEqu.a:242
OPMASK                  EQU     $FE       ; Elems68K1.a:107  PACK 5: the bits of the operation code that are the index into the jump table
opOpColor               EQU     $1F       ; ColorEqu.a:237
opOrigin                EQU     $C        ; ColorEqu.a:216
opOvSize                EQU     $B        ; ColorEqu.a:215
opPnLocHFrac            EQU     $15       ; ColorEqu.a:225
opPnMode                EQU     $8        ; ColorEqu.a:212
opPnPat                 EQU     $9        ; ColorEqu.a:213
opPnPixPat              EQU     $13       ; ColorEqu.a:223
opPnSize                EQU     $7        ; ColorEqu.a:211
opRGBBkCol              EQU     $1B       ; ColorEqu.a:233
opRGBFgCol              EQU     $1A       ; ColorEqu.a:232
opServiceRtPtr          EQU     $4        ; ApplDeskBus.a:17
opShortComment          EQU     $A0       ; ColorEqu.a:253
opSpExtra               EQU     $6        ; ColorEqu.a:210
opTxFace                EQU     $4        ; ColorEqu.a:208
opTxFont                EQU     $3        ; ColorEqu.a:207
opTxMode                EQU     $5        ; ColorEqu.a:209
opTxRatio               EQU     $10       ; ColorEqu.a:220
opTxSize                EQU     $D        ; ColorEqu.a:217
opVersion               EQU     $11       ; ColorEqu.a:221
opWrErr                 EQU     -$31      ; SysErr.a:86
OPXPWRI                 EQU     $8010     ; Elems68K1.a:108  PACK 5: the operation code of x^i, where the source is an integer
origADBAddr             EQU     $1        ; ApplDeskBus.a:26
OSTable                 EQU     $400      ; Private.a:111
OVALBOT                 EQU     $2        ; ColorEqu.a:138
ovalProc                EQU     $10       ; QuickEqu.a:141
OVALTOP                 EQU     $0        ; ColorEqu.a:137
OVALY                   EQU     $4        ; ColorEqu.a:139
overrunErr              EQU     -$1       ; ATalkEqu.a:113
OVRCount                EQU     $32A      ; LAPvars2.a:164  .MPP counter: frames that came faster than the code could read
paint                   EQU     $1        ; QuickEqu.a:249
PaintWhite              EQU     $9DC      ; ToolEqu.a:184
param1                  EQU     $2        ; Sound.a:210
param2                  EQU     $4        ; Sound.a:211
paramErr                EQU     -$32      ; SysErr.a:28
Params                  EQU     $3A4      ; FSPrivate.a:504
passThru                EQU     $13E      ; SonyEqu.a:321
pat1Data                EQU     $14       ; QuickEqu.a:345
patAlign                EQU     -$A8      ; QuickEqu.a:266
patBic                  EQU     $B        ; QuickEqu.a:26
patCopy                 EQU     $8        ; QuickEqu.a:23
patData                 EQU     $6        ; QuickEqu.a:341
patMap                  EQU     $2        ; QuickEqu.a:340
patStretch              EQU     $5A       ; QuickEqu.a:175
patType                 EQU     $0        ; QuickEqu.a:339
patXData                EQU     $A        ; QuickEqu.a:342
patXHMask               EQU     $2        ; ColorEqu.a:334
patXMap                 EQU     $10       ; QuickEqu.a:344
patXor                  EQU     $A        ; QuickEqu.a:25
patXRow                 EQU     $0        ; ColorEqu.a:333
patXValid               EQU     $E        ; QuickEqu.a:343
patXVMask               EQU     $4        ; ColorEqu.a:335
pdSigWord               EQU     $5453     ; SCSIEqu.a:107
permErr                 EQU     -$36      ; SysErr.a:90
PermWaitBit             EQU     $6        ; StartSearch.a:191  bit of the wait flags: the wait for the internal disk did not end correctly
ph0H                    EQU     $200      ; HardwareEqu.a:147
ph0L                    EQU     $0        ; HardwareEqu.a:146
ph1H                    EQU     $600      ; HardwareEqu.a:149
ph1L                    EQU     $400      ; HardwareEqu.a:148
ph2H                    EQU     $A00      ; HardwareEqu.a:151
ph2L                    EQU     $800      ; HardwareEqu.a:150
ph3H                    EQU     $E00      ; HardwareEqu.a:153
ph3L                    EQU     $C00      ; HardwareEqu.a:152
PHs                     EQU     8         ; mppflags2.a:27  .MPP: number of entries in the table of protocol handlers
picBkColor              EQU     $5E       ; ColorEqu.a:176
picBkPat                EQU     $10       ; ColorEqu.a:158
picBkPP                 EQU     $88       ; ColorEqu.a:188
picChExtra              EQU     $70       ; ColorEqu.a:182
picClipRgn              EQU     $C        ; ColorEqu.a:157
picData                 EQU     $A        ; QuickEqu.a:124
picFgColor              EQU     $5A       ; ColorEqu.a:175
picFillPat              EQU     $42       ; ColorEqu.a:171
picFillPP               EQU     $80       ; ColorEqu.a:186
picFrame                EQU     $2        ; QuickEqu.a:123
picIndex                EQU     $8        ; ColorEqu.a:156
picLocHFrac             EQU     $72       ; ColorEqu.a:183
picMax                  EQU     $4        ; ColorEqu.a:155
picOrigin               EQU     $56       ; ColorEqu.a:174
picOvSize               EQU     $52       ; ColorEqu.a:173
picPnLoc                EQU     $30       ; ColorEqu.a:167
picPnMode               EQU     $38       ; ColorEqu.a:169
picPnPat                EQU     $3A       ; ColorEqu.a:170
picPnPP                 EQU     $84       ; ColorEqu.a:187
picPnSize               EQU     $34       ; ColorEqu.a:168
picRGBBkCol             EQU     $6A       ; ColorEqu.a:181
picRGBFgCol             EQU     $64       ; ColorEqu.a:180
picRGBHiColor           EQU     $7A       ; ColorEqu.a:185
picRGBOpColor           EQU     $74       ; ColorEqu.a:184
picSave                 EQU     $5C       ; QuickEqu.a:176
picSaveRec              EQU     $62       ; ColorEqu.a:177
picSpExtra              EQU     $20       ; ColorEqu.a:163
picTheRect              EQU     $4A       ; ColorEqu.a:172
pictVersion             EQU     $1        ; ColorEqu.a:196
picTxDenom              EQU     $28       ; ColorEqu.a:165
picTxFace               EQU     $1A       ; ColorEqu.a:160
picTxFont               EQU     $18       ; ColorEqu.a:159
picTxLoc                EQU     $2C       ; ColorEqu.a:166
picTxMode               EQU     $1C       ; ColorEqu.a:161
picTxNumer              EQU     $24       ; ColorEqu.a:164
picTxSize               EQU     $1E       ; ColorEqu.a:162
picVersion              EQU     $62       ; ColorEqu.a:179
pixelSize               EQU     $20       ; ColorEqu.a:294
playIndex               EQU     -$B4      ; QuickEqu.a:269
playPic                 EQU     -$9C      ; QuickEqu.a:262
pm                      EQU     $14       ; ScriptEqu.a:698
pmBaseAddr              EQU     $0        ; QuickEqu.a:306
pmBlkSize               EQU     $10       ; Private.a:390
pmBootCksum             EQU     $74       ; SCSIEqu.a:124
pmBootSize              EQU     $60       ; SCSIEqu.a:119
pmBounds                EQU     $6        ; QuickEqu.a:309
pmBusyErr               EQU     -$32C8    ; SysErr.a:182
pmChars                 EQU     $8        ; ScriptEqu.a:754
pmCmpCount              EQU     $22       ; QuickEqu.a:317
pmCmpSize               EQU     $24       ; QuickEqu.a:318
pmCommand               EQU     $0        ; Private.a:385
pmData                  EQU     $C        ; Private.a:389
pmField                 EQU     $A        ; ScriptEqu.a:721
PMFlag                  EQU     $8000     ; ColorEqu.a:265
pMgrADB                 EQU     $20       ; Private.a:396
pMgrADBoff              EQU     $21       ; Private.a:397
pMgrAutoPoll            EQU     $2        ; AppleDeskBusPriv.a:155
pMgrSRQ                 EQU     $3        ; AppleDeskBusPriv.a:156
pmHRes                  EQU     $16       ; QuickEqu.a:313
pmLength                EQU     $2        ; Private.a:386
pmMapBlkCnt             EQU     $4        ; SCSIEqu.a:110
pmMask                  EQU     $400      ; ScriptEqu.a:738
pmPartBlkCnt            EQU     $C        ; SCSIEqu.a:112
pmPartName              EQU     $10       ; SCSIEqu.a:113
pmParType               EQU     $30       ; SCSIEqu.a:114
pmPixelSize             EQU     $20       ; QuickEqu.a:316
pmPyPartStart           EQU     $8        ; SCSIEqu.a:111
pmRBuffer               EQU     $8        ; Private.a:388
pmRec                   EQU     $32       ; QuickEqu.a:322
pmRecvEndErr            EQU     -$32CD    ; SysErr.a:187
pmRecvStartErr          EQU     -$32CC    ; SysErr.a:186
pmReplyTOErr            EQU     -$32C9    ; SysErr.a:183
pmRowBytes              EQU     $4        ; QuickEqu.a:308
pmSBuffer               EQU     $4        ; Private.a:387
pmSendEndErr            EQU     -$32CB    ; SysErr.a:185
pmSendStartErr          EQU     -$32CA    ; SysErr.a:184
PMSigWord               EQU     $504D     ; SCSIBoot.a:101  the signature of a partition map entry: 'PM'
PMSPHook                EQU     -$6       ; FSEqu.a:434
PMSPIndx                EQU     -$2       ; FSEqu.a:435
PMSPPtr                 EQU     $386      ; FSPrivate.a:130
PMSPSize                EQU     $38       ; FSEqu.a:441
pmTable                 EQU     $2A       ; QuickEqu.a:320
pmVersion               EQU     $E        ; QuickEqu.a:310
pmVRes                  EQU     $1A       ; QuickEqu.a:314
pnLoc                   EQU     $30       ; QuickEqu.a:162
pnLocHFrac              EQU     $E        ; QuickEqu.a:366
pnMode                  EQU     $38       ; QuickEqu.a:164
pnPat                   EQU     $3A       ; QuickEqu.a:165
pnPixPat                EQU     $3A       ; QuickEqu.a:370
pnSize                  EQU     $34       ; QuickEqu.a:163
pnVis                   EQU     $42       ; QuickEqu.a:166
pollCmd                 EQU     $16E      ; AppleDeskBusPriv.a:182  ADB variables: the poll command
PollProc                EQU     $13E      ; Private.a:86
PollRtnAddr             EQU     $128      ; Private.a:83
PollStack               EQU     $13A      ; Private.a:85
polyBBox                EQU     $2        ; QuickEqu.a:111
polyMax                 EQU     -$A4      ; QuickEqu.a:265
polyPoints              EQU     $A        ; QuickEqu.a:112
polyProc                EQU     $18       ; QuickEqu.a:143
polySave                EQU     $64       ; QuickEqu.a:178
PortAorB                EQU     $2        ; Private.a:467
portBits                EQU     $2        ; QuickEqu.a:155
portBounds              EQU     $8        ; QuickEqu.a:156
portInUse               EQU     -$61      ; SysErr.a:421
portNotCf               EQU     -$62      ; SysErr.a:422
portPixMap              EQU     $2        ; QuickEqu.a:362
portRec                 EQU     $6C       ; QuickEqu.a:180
portRect                EQU     $10       ; QuickEqu.a:157
portVersion             EQU     $6        ; QuickEqu.a:363
posCtlMsg               EQU     $5        ; ToolEqu.a:670
posErr                  EQU     -$28      ; SysErr.a:77
position                EQU     $2        ; ScriptEqu.a:934
postDig                 EQU     $14       ; ScriptPriv.a:1179
powerCntl               EQU     $10       ; Private.a:394
powerRead               EQU     $18       ; Private.a:395
ppRec                   EQU     $1C       ; QuickEqu.a:346
ppXInfo                 EQU     $16       ; ColorEqu.a:342
pram2ticks              EQU     $384      ; PowerPrivEqu.a:1048
pRAMInitData            EQU     $21       ; ROMEqu.a:124
pramRead                EQU     $39       ; Private.a:404
pramWrite               EQU     $31       ; Private.a:401
PRECMSK                 EQU     $60       ; FPEqus.a:156  SANE environment, low byte: the 2 bits of the precision
preDig                  EQU     $E        ; ScriptPriv.a:1178
preKey                  EQU     $20B7A185 ; ResourceMgrPriv.a:387
preSize                 EQU     $14       ; ResourceMgrPriv.a:394
primaryInit             EQU     $22       ; ROMEqu.a:125
prInitErr               EQU     -$58      ; SysErr.a:171
PrintErr                EQU     $944      ; PrPrivate.a:170
PrintVars               EQU     $944      ; PrPrivate.a:169
prJob                   EQU     $3E       ; PrEqu.a:87
processor               EQU     $6        ; SysEqu.a:862
protectBit              EQU     $7        ; QuickEqu.a:491
Protocols               EQU     $24       ; vardefs2.a:61  .MPP variables: 8 LAP types that have a handler. A negative byte = free
prpFntH                 EQU     $9001     ; ToolEqu.a:497
prWrErr                 EQU     -$57      ; SysErr.a:170
psLength                EQU     $10       ; ScrapMgr.a:572  frame of PutScrap: the length
psMode                  EQU     $8        ; QuickEqu.a:104
psPat                   EQU     $A        ; QuickEqu.a:105
psRec                   EQU     $12       ; QuickEqu.a:106
psSource                EQU     $8        ; ScrapMgr.a:570  frame of PutScrap: address of the data
psType                  EQU     $C        ; ScrapMgr.a:571  frame of PutScrap: the type
purge                   EQU     $6        ; SysEqu.a:393
purgeProc               EQU     $28       ; SysEqu.a:1116
purgePtr                EQU     $4        ; SysEqu.a:1103
putPicProc              EQU     $30       ; QuickEqu.a:149
PWMBuf1                 EQU     $B0A      ; Private.a:174
PWMBuffer               EQU     $3FFD01   ; HardwareEqu.a:407  the first low byte in the sound buffer
PWMValue                EQU     $138      ; Private.a:84
pwrOffTime              EQU     $3A       ; SonyEqu.a:246
pwrOnTime               EQU     $38       ; SonyEqu.a:245
q6H                     EQU     $1A00     ; HardwareEqu.a:159
q6L                     EQU     $1800     ; HardwareEqu.a:158
q7H                     EQU     $1E00     ; HardwareEqu.a:161
q7L                     EQU     $1C00     ; HardwareEqu.a:160
qErr                    EQU     -$1       ; SysErr.a:36
qFlags                  EQU     $0        ; SysEqu.a:305
qHead                   EQU     $2        ; SysEqu.a:306
qLink                   EQU     $0        ; SysEqu.a:311
QNANBIT                 EQU     $1E       ; FPEqus.a:162  high 32 bits of a NaN's significand: 1 = quiet, 0 = signaling
qTail                   EQU     $6        ; SysEqu.a:307
qType                   EQU     $4        ; SysEqu.a:312
quantumSize             EQU     $1210     ; ATalkEqu.a:424
queueFull               EQU     -$CB      ; SysErr.a:263
quietCmd                EQU     $3        ; Sound.a:87
RAMconfigBase           EQU     $FE0200   ; HardwareEqu.a:600
ramInit                 EQU     $A        ; QuickEqu.a:409
RAMwatchPtr             EQU     $56       ; PowerPrivEqu.a:644
RandomCTS               EQU     $352      ; LAPvars2.a:174  .MPP counter: lapCTS or lapACK frames for which .MPP did not wait
RandomSeed              EQU     $2B8      ; LAPvars2.a:52  .MPP variables: the last random number
randSeed                EQU     -$7E      ; QuickEqu.a:195
rAttr                   EQU     $4        ; ResourceMgrPriv.a:307
rbdirty                 EQU     $2        ; FSPrivate.a:282
rbMask                  EQU     $1FFF     ; ColorEqu.a:264
rbPtr                   EQU     $28       ; ATalkEqu.a:454
rbSize                  EQU     $26       ; ATalkEqu.a:453
rbtrash                 EQU     $1        ; FSPrivate.a:283
rbwrite                 EQU     $0        ; FSPrivate.a:284
rcbMask                 EQU     $FD       ; ToolEqu.a:35
RcvCount                EQU     $31E      ; LAPvars2.a:161  .MPP counter: frames received without an error
rcvrErr                 EQU     -$59      ; SysErr.a:176
rdChksumErr             EQU     $26       ; SonyEqu.a:534
rdDta1Adr               EQU     $3        ; SonyEqu.a:474
rdDtaAdr                EQU     $1        ; SonyEqu.a:473
rdGroupTO               EQU     $22       ; SonyEqu.a:531
rdHoffSyncTO            EQU     $24       ; SonyEqu.a:532
rdHsHi                  EQU     $20       ; SonyEqu.a:529
rdHsHiTO                EQU     $25       ; SonyEqu.a:533
rdSyncTO                EQU     $21       ; SonyEqu.a:530
rdVerify                EQU     $40       ; SysEqu.a:500
readADB                 EQU     $28       ; Private.a:398
readErr                 EQU     -$13      ; SysErr.a:48
readErrCnt              EQU     $2B       ; SonyEqu.a:235
readErrInit             EQU     $2A       ; SonyEqu.a:234
readINT                 EQU     $78       ; Private.a:413
readyAdr                EQU     $B        ; SonyEqu.a:490
recalCnt                EQU     $2D       ; SonyEqu.a:237
recalInit               EQU     $2C       ; SonyEqu.a:236
RecalLink               EQU     -$E       ; TextEditPriv.a:193
rectProc                EQU     $8        ; QuickEqu.a:139
red                     EQU     $0        ; QuickEqu.a:201
redColor                EQU     $CD       ; QuickEqu.a:233
registerName            EQU     $FD       ; ATalkEqu.a:137
RegRsrc                 EQU     $347      ; FSPrivate.a:500
releaseTime             EQU     $1E       ; ATalkEqu.a:309
relRspCB                EQU     $F9       ; ATalkEqu.a:248
relTCB                  EQU     $100      ; ATalkEqu.a:255
removeName              EQU     $FC       ; ATalkEqu.a:136
reqAborted              EQU     -$451     ; SysErr.a:457
reqCount                EQU     $8        ; ATalkEqu.a:573  command block of an AFP read or write: number of bytes
reqFailed               EQU     -$448     ; SysErr.a:448
reqLData                EQU     $2        ; QuickEqu.a:509
reqLength               EQU     $22       ; ATalkEqu.a:268
reqLSize                EQU     $0        ; QuickEqu.a:508
reqPointer              EQU     $24       ; ATalkEqu.a:269
ReqstVol                EQU     $3EE      ; FSPrivate.a:145
reqTID                  EQU     $16       ; ATalkEqu.a:286
requestNextCmd          EQU     $15       ; Sound.a:99
rError                  EQU     $1400     ; HardwareEqu.a:180  SWIM: the error register. A read clears it
resAttrErr              EQU     -$C6      ; SysErr.a:221
resChanged              EQU     $1        ; ToolEqu.a:34
resCtrl                 EQU     $3        ; ToolEqu.a:399
ResErr                  EQU     $A60      ; ToolEqu.a:51
ResErrProc              EQU     $AF2      ; ToolEqu.a:52
reserveBit              EQU     $6        ; QuickEqu.a:492
resetonce               EQU     $0        ; SonyEqu.a:547
resFNotFound            EQU     -$C1      ; SysErr.a:216
reSize                  EQU     $C        ; ResourceMgrPriv.a:314
ResLoad                 EQU     $A5E      ; ToolEqu.a:50
resLocked               EQU     $4        ; ToolEqu.a:31
resMapOffset            EQU     $4        ; ResourceMgrPriv.a:183
resNotFound             EQU     -$C0      ; SysErr.a:215
ResOneDeep              EQU     $0B9A     ; ResourceMgrPriv.a:406  byte: not 0 = look only in the current map
resource                EQU     $5        ; SysEqu.a:394
resPreload              EQU     $2        ; ToolEqu.a:33
resProblem              EQU     -$CC      ; SysErr.a:264
resProtected            EQU     $3        ; ToolEqu.a:32
resPurgeable            EQU     $5        ; ToolEqu.a:30
resSysHeap              EQU     $6        ; ToolEqu.a:29
retBuffPtr              EQU     $22       ; ATalkEqu.a:166
retBuffSize             EQU     $26       ; ATalkEqu.a:167
retryCount              EQU     $2F       ; ATalkEqu.a:284
retryonce               EQU     $1        ; SonyEqu.a:548
returnChar              EQU     $D        ; TextEditPriv.a:90
revLevel                EQU     $3        ; ROMEqu.a:145
rfNumErr                EQU     -$33      ; SysErr.a:87
rgb                     EQU     $2        ; QuickEqu.a:209
rgbBkColor              EQU     $2A       ; QuickEqu.a:369
rgbFgColor              EQU     $24       ; QuickEqu.a:368
rgbHiliteColor          EQU     $6        ; QuickEqu.a:473
rgbOpColor              EQU     $0        ; QuickEqu.a:472
rgnBBox                 EQU     $2        ; QuickEqu.a:117
rgnBuf                  EQU     -$94      ; QuickEqu.a:259
rgnData                 EQU     $A        ; QuickEqu.a:118
rgnIndex                EQU     -$96      ; QuickEqu.a:260
rgnMax                  EQU     -$98      ; QuickEqu.a:261
rgnProc                 EQU     $1C       ; QuickEqu.a:144
rgnSave                 EQU     $60       ; QuickEqu.a:177
rgnSize                 EQU     $0        ; QuickEqu.a:116
rgnTooBigErr            EQU     -$1F4     ; SysErr.a:245  error of BitMapRgn: the region is larger than 32767 bytes (Regions.m.a:1211)
rHandshake              EQU     $1E00     ; HardwareEqu.a:185  SWIM: bit 7 = the FIFO can take or give a byte, 5 = error, 3 = the sense line, 1 = CRC error
rHndl                   EQU     $8        ; ResourceMgrPriv.a:310
right                   EQU     $6        ; QuickEqu.a:84
rightComment            EQU     $34       ; ScriptEqu.a:925
rightDelims             EQU     $28       ; ScriptEqu.a:923
RIGHTMOSTEDGE           EQU     $26       ; ColorEqu.a:145
RingDetect              EQU     $4        ; Private.a:462
RingWakeEnable          EQU     $2        ; Private.a:460
rLocn                   EQU     $4        ; ResourceMgrPriv.a:308
rMark                   EQU     $1200     ; HardwareEqu.a:179  SWIM: read a mark byte or a data byte from the FIFO
RMGRPerm                EQU     $BA4      ; ToolEqu.a:708
rmvRefFailed            EQU     -$C5      ; SysErr.a:220
rmvResFailed            EQU     -$C4      ; SysErr.a:219
rNameOff                EQU     $2        ; ResourceMgrPriv.a:305
RND0                    EQU     $60       ; FPEqus.a:147  SANE rounding direction: to zero
RNDDN                   EQU     $40       ; FPEqus.a:146  SANE rounding direction: down, to minus infinity
RNDMSK                  EQU     $60       ; FPEqus.a:144  SANE environment, high byte: the 2 bits of the rounding direction
RNDUP                   EQU     $20       ; FPEqus.a:145  SANE rounding direction: up, to plus infinity. 0 is to the nearest
romanAppFond            EQU     $3        ; ScriptEqu.a:384
romanSysFond            EQU     $3FFF     ; ScriptEqu.a:383
RomDiskAlign            EQU     $10000    ; EDiskEqu.a:39  a ROM disk starts at a multiple of 64 KB
RomFont0                EQU     $980      ; ToolEqu.a:622
RomMapInsert            EQU     $B9E      ; ToolEqu.a:57
romRevision             EQU     $1        ; ROMEqu.a:30
romRevRange             EQU     $9        ; ROMEqu.a:31
ROMRsrcStart            EQU     $1A       ; ResourceMgrPriv.a:385
ROMVersion              EQU     $9        ; HardwarePrivateEqu.a:2857
ROMwatchPtr             EQU     $5A       ; PowerPrivEqu.a:645
rowBytes                EQU     $4        ; QuickEqu.a:89
ROZ                     EQU     $0        ; SysEqu.a:1085
rParams                 EQU     $1600     ; HardwareEqu.a:181  SWIM: read the next of the 16 parameters
rPhase                  EQU     $1800     ; HardwareEqu.a:182  SWIM: read the 4 control lines
rRectProc               EQU     $C        ; QuickEqu.a:140
rSetup                  EQU     $1A00     ; HardwareEqu.a:183  SWIM: read the setup register
rspNum                  EQU     $2C       ; ATalkEqu.a:300
RSQYSQ                  EQU     $6        ; ColorEqu.a:140
rStatus                 EQU     $1C00     ; HardwareEqu.a:184
rtmp                    EQU     $1        ; ATalkEqu.a:61
rtmpID                  EQU     $3        ; ATalkEqu.a:67
rtmpPlus                EQU     5         ; ATalkEqu.a:383  DDP type of an RTMP request
rtmpSkt                 EQU     $1        ; ATalkEqu.a:71
runs                    EQU     $14       ; ToolEqu.a:878
rwOffset                EQU     $4        ; ATalkEqu.a:572  command block of an AFP read or write: offset in the file
rxBF                    EQU     $0        ; HardwareEqu.a:197
sampledSynth            EQU     $5        ; Sound.a:80
SaveA45                 EQU     $2D8      ; LAPvars2.a:80  .MPP variables: A4 and A5 while .MPP receives a frame
SaveBIn                 EQU     $2E8      ; LAPvars2.a:83  .MPP variables: the unit table entry of .BIn, or 0
SaveBOut                EQU     $2EC      ; LAPvars2.a:84  .MPP variables: the unit table entry of .BOut, or 0
saveClip                EQU     -$A       ; TextEditPriv.a:100
saveColor               EQU     -$18      ; TextEditPriv.a:105
savedD2                 EQU     -$4       ; TextEditPriv.a:189
savedD4                 EQU     -$2       ; TextEditPriv.a:188
SavedHandle             EQU     $A28      ; ToolEqu.a:655
SaveDskRtn              EQU     $2E0      ; LAPvars2.a:81  .MPP variables: DskRtnAdr while .MPP receives a frame
saveFace                EQU     -$10      ; TextEditPriv.a:103
SaveFondFlags           EQU     $986      ; ColorEqu.a:105
saveFont                EQU     -$E       ; TextEditPriv.a:102
saveHandle              EQU     -$2       ; TextEditPriv.a:98
SavePen                 EQU     -$14      ; sbarcdef_a.txt:70  stack frame of CDEF 0 and CDEF 1: the pen state of the caller
savePort                EQU     -$6       ; TextEditPriv.a:99
SavePS                  EQU     $2E4      ; LAPvars2.a:82  .MPP variables: PollStack while .MPP receives a frame
savePtr                 EQU     -$C       ; TextEditPriv.a:191
saveRegs                EQU     $112      ; SonyEqu.a:316
saveSize                EQU     -$12      ; TextEditPriv.a:104
SaveSpeedo              EQU     $E        ; PowerPrivEqu.a:626
saveTH                  EQU     -$C       ; TextEditPriv.a:101
SaveUpdate              EQU     $9DA      ; ToolEqu.a:641
SaveVects               EQU     $2F0      ; LAPvars2.a:85  .MPP variables: the 3 interrupt handlers of SCC channel B that were there before
SaveVisRgn              EQU     $9F2      ; ToolEqu.a:639
sBarPatID               EQU     $11       ; ToolEqu.a:269
sbBlkSize               EQU     $2        ; SCSIEqu.a:88
sbData                  EQU     $C        ; SCSIEqu.a:92
sbDrvCount              EQU     $10       ; SCSIEqu.a:93
sbDrvrs                 EQU     $12       ; SCSIEqu.a:94
sbMac                   EQU     $1        ; SCSIEqu.a:102
sbSigWord               EQU     $4552     ; SCSIEqu.a:86
sBSR                    EQU     $50       ; HardwareEqu.a:268
sbState0                EQU     $0        ; SysEqu.a:48
sbState1                EQU     $1        ; SysEqu.a:49
sCalcSPointer           EQU     $2C       ; SlotEqu.a:226
sCalcStep               EQU     $28       ; SlotEqu.a:222
scanBuf                 EQU     $8        ; ColorEqu.a:123
scanSize                EQU     $C        ; ColorEqu.a:124
scArbNBErr              EQU     $3        ; SCSIEqu.a:29
scBadparmsErr           EQU     $4        ; SCSIEqu.a:30
scbPointer              EQU     $24       ; ATalkEqu.a:448
scBusTOErr              EQU     $9        ; SCSIEqu.a:41
scBusy                  EQU     $0        ; SCSIPriv.a:265
SCCARWOFF               EQU     2         ; PatchSEROM.a:3063  offset of the registers of SCC channel A
SCCBRWOFF               EQU     0         ; PatchSEROM.a:3064  offset of the registers of SCC channel B
sccData                 EQU     $4        ; HardwareEqu.a:196
sccLockout              EQU     $2600     ; ATalkEqu.a:120
sccOff                  EQU     $2        ; Private.a:428
scCommErr               EQU     $2        ; SCSIEqu.a:28
scComp                  EQU     $8        ; SCSIEqu.a:80
scCompareErr            EQU     $6        ; SCSIEqu.a:32
scComplPhaseErr         EQU     $A        ; SCSIEqu.a:46
scDefaultID             EQU     $7        ; SCSIEqu.a:57
sCDR                    EQU     $0        ; HardwareEqu.a:223
scInc                   EQU     $1        ; SCSIEqu.a:73
sCkCardStat             EQU     $18       ; SlotEqu.a:206
scMgrBusyErr            EQU     $7        ; SCSIEqu.a:33
scOpcode                EQU     $0        ; SCSIEqu.a:67
scParam1                EQU     $2        ; SCSIEqu.a:68
scParam2                EQU     $6        ; SCSIEqu.a:69
scPhaseErr              EQU     $5        ; SCSIEqu.a:31
sCPU68020               EQU     $2        ; ROMEqu.a:41
ScrapVars               EQU     $960      ; SysEqu.a:1278
screenBits              EQU     -$7A      ; QuickEqu.a:194
screenDevice            EQU     $D        ; QuickEqu.a:412
ScreenGlobSize          EQU     14        ; BrightnessPatches.a:60  size of the .Screen variables
ScreenLow               EQU     $3FA700   ; HardwareEqu.a:412
screenRadius            EQU     $100010   ; ToolEqu.a:712
scriptAppFond           EQU     $A        ; ScriptPriv.a:988
scriptBundle            EQU     $C        ; ScriptPriv.a:990  the script record: the itlb record of the script, with the IDs of its resources
scriptCreator           EQU     $28       ; ScriptPriv.a:995  the script record: the creator of the file of the script
scriptDispHigh          EQU     $46       ; ScriptPriv.a:1006  the script record: highest selector of the table
scriptDispLow           EQU     $44       ; ScriptPriv.a:1005  the script record: lowest selector of the table
scriptDispTable         EQU     $40       ; ScriptPriv.a:1004  the script record: address of the table of routines
scriptEnabled           EQU     $4        ; ScriptPriv.a:982
scriptFile              EQU     $2C       ; ScriptPriv.a:996  the script record: address of the name of the file of the script
scriptJust              EQU     $6        ; ScriptPriv.a:984
scriptMenuCmd           EQU     $1C       ; ToolEqu.a:809
scriptMunged            EQU     $2        ; ScriptPriv.a:981
scriptName              EQU     $30       ; ScriptPriv.a:997  the script record: address of the name of the script
scriptPrint             EQU     $20       ; ScriptPriv.a:992  the script record: the printer action routine of the script
scriptRedraw            EQU     $7        ; ScriptPriv.a:985
scriptRight             EQU     $5        ; ScriptPriv.a:983
scriptSysFond           EQU     $8        ; ScriptPriv.a:987
scriptTrap              EQU     $24       ; ScriptPriv.a:993  the script record: the dispatcher of the script for _ScriptUtil
scriptVersion           EQU     $0        ; ScriptPriv.a:980
ScrnVBLPtr              EQU     $D10      ; InternalOnlyEqu.a:606
scrpAscent              EQU     $6        ; ToolEqu.a:920
scrpColor               EQU     $E        ; ToolEqu.a:924
scrpFace                EQU     $A        ; ToolEqu.a:922
scrpFont                EQU     $8        ; ToolEqu.a:921
scrpHeight              EQU     $4        ; ToolEqu.a:919
scrpNStyles             EQU     $0        ; ToolEqu.a:913
scrpRecSize             EQU     $14       ; ToolEqu.a:925
scrpSize                EQU     $C        ; ToolEqu.a:923
scrpStartChar           EQU     $0        ; ToolEqu.a:918
scrpStyleTab            EQU     $2        ; ToolEqu.a:914
scsiCmd                 EQU     $3        ; SCSIEqu.a:136
scsiComplete            EQU     $4        ; SCSIEqu.a:137
SCSIDrvrs               EQU     $B2E      ; SCSIEqu.a:24
scsiGet                 EQU     $1        ; SCSIEqu.a:134
scsiMsgOut              EQU     $D        ; SCSIEqu.a:146
scsiRBlind              EQU     $8        ; SCSIEqu.a:141
scsiRead                EQU     $5        ; SCSIEqu.a:138
scsiSelAtn              EQU     $B        ; SCSIEqu.a:144
scsiSelect              EQU     $2        ; SCSIEqu.a:135
scSize                  EQU     $A        ; SCSIEqu.a:70
sCSR                    EQU     $40       ; HardwareEqu.a:252
scStop                  EQU     $7        ; SCSIEqu.a:79
sd1                     EQU     $15180    ; ScriptMgrUtilDate.a:930  86,400: the seconds of a day
sddpSrcSkt              EQU     $3        ; ATalkEqu.a:88
sdInstall               EQU     $3        ; ShutDownEqu.a:28
sDisposePtr             EQU     $17       ; SlotEqu.a:205
sDMAtx                  EQU     $50       ; HardwareEqu.a:282
sdmInitErr              EQU     $B        ; SysErr.a:299
sdmJTInitErr            EQU     $A        ; SysErr.a:298
sdmPRAMInitErr          EQU     $D        ; SysErr.a:301
sdmPriInitErr           EQU     $E        ; SysErr.a:302
sdmSRTInitErr           EQU     $C        ; SysErr.a:300
sdOnUnmount             EQU     $4        ; ShutDownEqu.a:20
sdPowerOff              EQU     $1        ; ShutDownEqu.a:26
sdRemove                EQU     $4        ; ShutDownEqu.a:29
sdRestartOrPower        EQU     $3        ; ShutDownEqu.a:22
se000BE                 EQU     $C7C      ; HardwareEqu.a:1038
seA0                    EQU     $C50      ; HardwareEqu.a:1032
seA7                    EQU     $C6C      ; HardwareEqu.a:1033
seBootState             EQU     $16       ; SlotEqu.a:175
seCmdSize               EQU     $C7A      ; HardwareEqu.a:1037
secondField             EQU     $6        ; ScriptEqu.a:717
secondMask              EQU     $40       ; ScriptEqu.a:734
secondSoundFormat       EQU     $2        ; Sound.a:185
sectCnt                 EQU     $20       ; SonyEqu.a:260
sectMap                 EQU     $22       ; SonyEqu.a:231
sectMapSave             EQU     $22       ; SonyEqu.a:259
sectNFErr               EQU     -$51      ; SysErr.a:160
sectSave                EQU     $20       ; SonyEqu.a:258
sectTime                EQU     $3E       ; SonyEqu.a:248
seDevice                EQU     $10       ; SlotEqu.a:168
seekErr                 EQU     -$50      ; SysErr.a:159
seekTime                EQU     $3C       ; SonyEqu.a:247
seFlags                 EQU     $4        ; SlotEqu.a:163
SegHdrSize              EQU     4         ; SegmentLoader.a:207  size of the header of a CODE resource: the code starts here
SegJTEntries            EQU     2         ; SegmentLoader.a:206  a CODE resource: the number of its entries in the jump table
seIOFileName            EQU     $C        ; SlotEqu.a:167
SelfSend                EQU     $2AE      ; vardefs2.a:117  .MPP variables: byte, not 0 = a node can send packets to itself
sendCHK                 EQU     $0        ; ATalkEqu.a:276
sendRequest             EQU     $FF       ; ATalkEqu.a:254
sendResponse            EQU     $FC       ; ATalkEqu.a:251
seNoDB                  EQU     -$8       ; SysErr.a:41
seOSType                EQU     $12       ; SlotEqu.a:170
sePartition             EQU     $11       ; SlotEqu.a:169
sePC                    EQU     $C70      ; HardwareEqu.a:1034
sepNotConsistent        EQU     $40       ; ScriptEqu.a:789
sepNotIntlSep           EQU     $4        ; ScriptEqu.a:785
seRefNum                EQU     $14       ; SlotEqu.a:172
seRegs                  EQU     $3FFC80   ; HardwareEqu.a:418
seReserved              EQU     $13       ; SlotEqu.a:171
seResult                EQU     $8        ; SlotEqu.a:166
SerialOff               EQU     $7        ; Private.a:468
serOff                  EQU     $10       ; PowerPrivEqu.a:914
serOn                   EQU     $90       ; Private.a:433
serverAddr              EQU     $20       ; ATalkEqu.a:447
seSlot                  EQU     $0        ; SlotEqu.a:160
seSR                    EQU     $C74      ; HardwareEqu.a:1035
seSRsrcId               EQU     $1        ; SlotEqu.a:161
sessRefnum              EQU     $1C       ; ATalkEqu.a:444
seStatus                EQU     $2        ; SlotEqu.a:162
setSelfSend             EQU     $100      ; ATalkEqu.a:140
setValue                EQU     0         ; BrightnessPatches.a:57  .Screen variables: the brightness, 0 to 255
sExec                   EQU     $23       ; SlotEqu.a:217
sExec2                  EQU     $2        ; ROMEqu.a:36
sFindBigDevBase         EQU     $1C       ; SlotEqu.a:210
sFindDevBase            EQU     $1B       ; SlotEqu.a:209
sFindSInfoRecPtr        EQU     $2F       ; SlotEqu.a:229
sFindSRsrcPtr           EQU     $30       ; SlotEqu.a:230
sFindStruct             EQU     $6        ; SlotEqu.a:189
sFirstSlot              EQU     $9        ; SlotEqu.a:70
sGetBlock               EQU     $5        ; SlotEqu.a:188
sGetCString             EQU     $3        ; SlotEqu.a:187
sGetDriver              EQU     $2D       ; SlotEqu.a:227
shNull                  EQU     $7        ; SysEqu.a:1172
shortDDP                EQU     $1        ; ATalkEqu.a:94
siCPUByteLanes          EQU     $9        ; SlotEqu.a:131
sICR                    EQU     $10       ; HardwareEqu.a:225
sides                   EQU     $5        ; SonyEqu.a:284
sidesAdr                EQU     $9        ; SonyEqu.a:488
sideTrack               EQU     $16       ; SonyEqu.a:225
sIDMArx                 EQU     $70       ; HardwareEqu.a:286
sIDR                    EQU     $60       ; HardwareEqu.a:283
SigWord                 EQU     -$2D29    ; FSEqu.a:15
siInitStatusA           EQU     $4        ; SlotEqu.a:128
siInitStatusV           EQU     $6        ; SlotEqu.a:129
sInitPRAMRecs           EQU     $25       ; SlotEqu.a:219
sInitSRsrcTable         EQU     $29       ; SlotEqu.a:223
sIQType                 EQU     $6        ; SysEqu.a:204
siState                 EQU     $8        ; SlotEqu.a:130
siStatusFlags           EQU     $B        ; SlotEqu.a:133
SITDialog               EQU     $E        ; DialogMgr.a:1940
SITEnd                  EQU     8         ; DialogMgr.a:1937
SITitem                 EQU     $C        ; DialogMgr.a:1939
siTOConst               EQU     $C        ; SlotEqu.a:134
siTopOfROM              EQU     $A        ; SlotEqu.a:132
size                    EQU     $0        ; ScriptEqu.a:981
sizeBit                 EQU     $2        ; ToolEqu.a:838
sizeSPRAMRec            EQU     $8        ; SlotEqu.a:62
skipPMSP                EQU     $5        ; FSPrivate.a:118
SktLstnr                EQU     $58       ; vardefs2.a:80  .MPP variables: the 12 listeners of these sockets
sLastSlot               EQU     $E        ; SlotEqu.a:71
sleepAck                EQU     $70       ; Private.a:414
sleepConst              EQU     $53415241 ; SysEqu.a:110
SleepDemand             EQU     $2        ; Power.a:61  the sleep queue: the machine goes to sleep
SleepDeny               EQU     5         ; the result of a request that an element of the sleep queue refused (Power.a:65)
SleepFlags              EQU     $10       ; PowerPrivEqu.a:628
SleepNetHook            EQU     $60       ; PowerPrivEqu.a:648
SleepNow                EQU     $6        ; Power.a:66  the sleep queue: the machine goes to sleep, without a question
SleepqFlags             EQU     $A        ; sleep queue element: flags. This ROM does not read them (Power.a:77)
SleepQHdr               EQU     $2        ; PowerPrivEqu.a:620
SleepqProc              EQU     $6        ; sleep queue element: address of its routine (Power.a:76)
SleepqSize              EQU     $C        ; size of a sleep queue element (Power.a:78)
sleepReq                EQU     $7F       ; Private.a:412
SleepRequest            EQU     $1        ; Power.a:60  the sleep queue: does the routine permit sleep?
sleepSig                EQU     $4D415454 ; Private.a:420
SleepTime               EQU     $0        ; PowerPrivEqu.a:618
SleepUnlock             EQU     $4        ; Power.a:63  the sleep queue: a request came before, but the computer does not sleep
SleepWait               EQU     $A        ; PowerPrivEqu.a:1047
SleepWakeUp             EQU     $3        ; Power.a:62  the sleep queue: the computer is awake again
slim0RamBase            EQU     $500000   ; the memory of the card in the upper SLIM drive (EDiskEqu.a:191)
slim0RegBase            EQU     $F00000   ; registers of the upper SLIM drive (EDiskEqu.a:202)
slim1RamBase            EQU     $700000   ; the memory of the card in the lower SLIM drive (EDiskEqu.a:192)
slim1RegBase            EQU     $F00030   ; registers of the lower SLIM drive (EDiskEqu.a:203)
slimAdapterInfo         EQU     $FC0200   ; a word of the address mapper of the Portable. Bit 3 = 1: an adapter for memory cards (SLIM) is there (EDiskEqu.a:199)
slimAdapterROM          EQU     $E00000   ; the ROM of the SLIM adapter, in the slot of the Portable (EDiskEqu.a:197)
slimEjectReg            EQU     $10       ; SLIM drive: register for the eject. Bit 3 = 0 starts it (EDiskEqu.a:209)
SLIMinserted            EQU     $3        ; HardwarePrivateEqu.a:3287
slimProtectReg          EQU     $20       ; SLIM drive: register for the write protection. Bit 3 = 1: no writes (EDiskEqu.a:215)
slotNumErr              EQU     -$168     ; SysErr.a:64
SlotPrTbl               EQU     $D08      ; InternalOnlyEqu.a:604
SlotQDT                 EQU     $D04      ; InternalOnlyEqu.a:603
SlotTICKS               EQU     $D14      ; InternalOnlyEqu.a:607
SlotVBLQ                EQU     $D0C      ; InternalOnlyEqu.a:605
SlpQHead                EQU     $4        ; PowerPrivEqu.a:622
SlpQTail                EQU     $8        ; PowerPrivEqu.a:623
slpQType                EQU     $10       ; SysEqu.a:453
SlpTypeErr              EQU     -$5       ; SysErr.a:40
sMacOS68000             EQU     $1        ; ROMEqu.a:48
sMacOS68020             EQU     $2        ; ROMEqu.a:49
smallDateBit            EQU     $1F       ; ScriptEqu.a:743
smBadBoardId            EQU     -$13F     ; SysErr.a:333
smBadRefId              EQU     -$14A     ; SysErr.a:346
smBadScript             EQU     -$2       ; ScriptEqu.a:249
smBadsList              EQU     -$14B     ; SysErr.a:347
smBadsPtrErr            EQU     -$15A     ; SysErr.a:362
smBadVerb               EQU     -$1       ; ScriptEqu.a:248
smBLFieldBad            EQU     -$135     ; SysErr.a:323
smBreakChar             EQU     $1        ; ScriptEqu.a:260
smBreakOverflow         EQU     $2        ; ScriptEqu.a:261
smBreakWord             EQU     $0        ; ScriptEqu.a:259
smByteLanesErr          EQU     -$15B     ; SysErr.a:363
smcClassMask            EQU     $F00      ; ScriptEqu.a:110
smChar2Pixel            EQU     $16       ; ScriptEqu.a:1069
smCharByte              EQU     $10       ; ScriptEqu.a:1066
smCharPortion           EQU     $22       ; ScriptEqu.a:284
smCharPunct             EQU     $0        ; ScriptEqu.a:118
smCharType              EQU     $12       ; ScriptEqu.a:1067
smCkStatusErr           EQU     -$155     ; SysErr.a:357
smCodeRevErr            EQU     -$14D     ; SysErr.a:349
smCPUErr                EQU     -$14E     ; SysErr.a:350
smCRCFail               EQU     -$12D     ; SysErr.a:315
smcTypeMask             EQU     $F        ; ScriptEqu.a:108
smDisposePErr           EQU     -$138     ; SysErr.a:326
smDrawJust              EQU     $1E       ; ScriptEqu.a:1073
smEmptySlot             EQU     -$12C     ; SysErr.a:314
smFindWord              EQU     $1A       ; ScriptEqu.a:1071
smFondStart             EQU     $4000     ; ScriptEqu.a:389
smFont2Script           EQU     $6        ; ScriptEqu.a:1060
smFontScript            EQU     $0        ; ScriptEqu.a:1057
smFormatErr             EQU     -$12E     ; SysErr.a:316
smfShowIcon             EQU     $1F       ; ScriptEqu.a:373
smGetDrvrNamErr         EQU     -$156     ; SysErr.a:358
smGetEnvirons           EQU     $8        ; ScriptEqu.a:1061
smGetPRErr              EQU     -$13A     ; SysErr.a:328
smGetScript             EQU     $C        ; ScriptEqu.a:1063
smgrBidirect            EQU     $5        ; ScriptPriv.a:821
smgrCharPortion         EQU     $3A       ; ScriptPriv.a:848
smgrCount               EQU     $41       ; ScriptPriv.a:815
smgrCurITLK             EQU     $176      ; ScriptPriv.a:882
smgrDefault             EQU     $9        ; ScriptPriv.a:829
smgrDispHigh            EQU     $58       ; ScriptPriv.a:859
smgrDispLow             EQU     $56       ; ScriptPriv.a:858
smgrDispTable           EQU     $52       ; ScriptPriv.a:857
smgrEnabled             EQU     $4        ; ScriptPriv.a:820
smgrEntry               EQU     $72       ; ScriptPriv.a:876
smgrFontForce           EQU     $6        ; ScriptPriv.a:824
smgrForced              EQU     $8        ; ScriptPriv.a:828
smgrGenFlags            EQU     $A        ; ScriptPriv.a:831
smgrIconOffset          EQU     $18C      ; ScriptPriv.a:889
smgrIconSideFlag        EQU     $18E      ; ScriptPriv.a:890
smgrIntlForce           EQU     $7        ; ScriptPriv.a:825
smgrKeyScript           EQU     $2A       ; ScriptPriv.a:843
smgrKeySwap             EQU     $36       ; ScriptPriv.a:847
smgrLastScript          EQU     $28       ; ScriptPriv.a:842
smgrMunged              EQU     $2        ; ScriptPriv.a:819
smgrOverride            EQU     $E        ; ScriptPriv.a:832
smgrPrint               EQU     $16       ; ScriptPriv.a:836
smgrRect                EQU     $2C       ; ScriptPriv.a:845
smgrReservedB           EQU     $3C       ; ScriptPriv.a:849
smgrSize                EQU     $220      ; ScriptPriv.a:951  size of the SMgrRecord in this ROM
smgrSysRef              EQU     $34       ; ScriptPriv.a:846
smgrSysScript           EQU     $26       ; ScriptPriv.a:841
smgrVersion             EQU     $0        ; ScriptPriv.a:818
smHiliteText            EQU     $1C       ; ScriptEqu.a:1072
smInitStatVErr          EQU     -$13C     ; SysErr.a:330
smInitTblVErr           EQU     -$13D     ; SysErr.a:331
smIntlScript            EQU     $2        ; ScriptEqu.a:1058
smKeyNextScript         EQU     -$1       ; ScriptEqu.a:336
smKybdScript            EQU     $4        ; ScriptEqu.a:1059
smMaskAscii             EQU     $1        ; ScriptEqu.a:231
smMaskNative            EQU     $2        ; ScriptEqu.a:232
smMeasureJust           EQU     $20       ; ScriptEqu.a:1074
smNewPErr               EQU     -$153     ; SysErr.a:355
smNilsBlockErr          EQU     -$150     ; SysErr.a:352
smNoBoardId             EQU     -$13B     ; SysErr.a:329
smNoBoardSRsrc          EQU     -$139     ; SysErr.a:327
smNoDir                 EQU     -$130     ; SysErr.a:318
smNoJmpTbl              EQU     -$13E     ; SysErr.a:332
smNoMoresRsrcs          EQU     -$158     ; SysErr.a:360
smNosInfoArray          EQU     -$132     ; SysErr.a:320
smPixel2Char            EQU     $14       ; ScriptEqu.a:1068
smPRAMTop               EQU     $46       ; SlotEqu.a:63
smPunctBlank            EQU     $300      ; ScriptEqu.a:145
sMR                     EQU     $20       ; HardwareEqu.a:238
smRecNotFnd             EQU     -$15F     ; SysErr.a:367
smReservedErr           EQU     -$14C     ; SysErr.a:348
smResrvErr              EQU     -$133     ; SysErr.a:321
smRevisionErr           EQU     -$12F     ; SysErr.a:317
smRoman                 EQU     $0        ; ScriptEqu.a:34
smScriptKeys            EQU     $20       ; ScriptEqu.a:313
smScriptName            EQU     $2C       ; ScriptEqu.a:319
smScriptRight           EQU     $6        ; ScriptEqu.a:299
smScriptSysFond         EQU     $C        ; ScriptEqu.a:302
smSelCharByte           EQU     $82060010 ; ScriptEqu.a:1089
smSelCharType           EQU     $82060012 ; ScriptEqu.a:1088
smSelFindWord           EQU     $8012001A ; ScriptEqu.a:1093
smSelFont2Script        EQU     $82020006 ; ScriptEqu.a:1083  the selector of _Font2Script for _ScriptUtil
smSelFontScript         EQU     $82000000 ; ScriptEqu.a:1080
smSelGetScript          EQU     $8404000C ; ScriptEqu.a:1086  the selector of _GetScript for _ScriptUtil
smSelIntlScript         EQU     $82000002 ; ScriptEqu.a:1081  the selector of _IntlScript for _ScriptUtil
smSelIntlTokenize       EQU     $8204FFFA ; ScriptEqu.a:1103  the selector of _IntlTokenize for _ScriptUtil
smSelKybdScript         EQU     $80020004 ; ScriptEqu.a:1082  the selector of _KeyScript for _ScriptUtil
smSelLongDate2Secs      EQU     $8008FFF2 ; ScriptEqu.a:1109  the selector of _LongDate2Secs for _ScriptUtil
smSelLongSecs2Date      EQU     $8008FFF0 ; ScriptEqu.a:1110  the selector of _LongSecs2Date for _ScriptUtil
smSelOOBErr             EQU     -$152     ; SysErr.a:354
smSelPixel2Char         EQU     $820E0014 ; ScriptEqu.a:1090
smSelValidDate          EQU     $820CFFE4 ; ScriptEqu.a:1117  the selector of _ValidDate for _ScriptUtil
smSetEnvirons           EQU     $A        ; ScriptEqu.a:1062
smSetScript             EQU     $E        ; ScriptEqu.a:1064
smsfReverse             EQU     $F        ; ScriptEqu.a:368
smsGetDrvrErr           EQU     -$159     ; SysErr.a:361
smSlotOOBErr            EQU     -$151     ; SysErr.a:353
smsPointerNil           EQU     -$14F     ; SysErr.a:351
smSRTOvrFlErr           EQU     -$15E     ; SysErr.a:366
smTranslit              EQU     $18       ; ScriptEqu.a:1070
smTransLower            EQU     $4000     ; ScriptEqu.a:222
smTransUpper            EQU     $8000     ; ScriptEqu.a:223
smUnExBusErr            EQU     -$134     ; SysErr.a:322
SndBase                 EQU     $FB0000   ; HardwareEqu.a:596
sndOnClrLtch            EQU     $3        ; Private.a:444
SndWFreq                EQU     $258      ; PowerPrivEqu.a:1044
sNextSRsrc              EQU     $14       ; SlotEqu.a:202
sNextTypeSRsrc          EQU     $15       ; SlotEqu.a:203
sNumSlots               EQU     $6        ; SlotEqu.a:69
socket                  EQU     $1C       ; ATalkEqu.a:148
SocketNum               EQU     $4C       ; vardefs2.a:79  .MPP variables: the numbers of 12 static sockets, 1 to 127. 0 = free
sODR                    EQU     $0        ; HardwareEqu.a:224
sOffsetData             EQU     $24       ; SlotEqu.a:218
SoftOR                  EQU     0         ; PatchSEROM.a:3095  bit of svAsyncErr: the input buffer had no space
SonyVars                EQU     $134      ; Private.a:81
soundListRsrc           EQU     $736E6420 ; Sound.a:71
SoundLow                EQU     $3FFD00   ; HardwareEqu.a:404
soundRead               EQU     $98       ; Private.a:418
soundSet                EQU     $90       ; Private.a:417
source                  EQU     $0        ; ScriptEqu.a:910
sourceLength            EQU     $4        ; ScriptEqu.a:911
spByteLanes             EQU     $35       ; SlotEqu.a:116
spCategory              EQU     $28       ; SlotEqu.a:107
spCType                 EQU     $2A       ; SlotEqu.a:108
spdAdjCnt               EQU     $18       ; SonyEqu.a:304
spdAdjErr               EQU     -$4F      ; SysErr.a:158
spdChgTime              EQU     $36       ; SonyEqu.a:244
SPDirID                 EQU     $2        ; FSEqu.a:438
spDrvrHW                EQU     $2E       ; SlotEqu.a:110
spDrvrSW                EQU     $2C       ; SlotEqu.a:109
SPEntLen                EQU     $6        ; FSEqu.a:439
spExtDev                EQU     $33       ; SlotEqu.a:114
spExtra                 EQU     $4C       ; QuickEqu.a:171
spFlags                 EQU     $36       ; SlotEqu.a:117
SPHdrSize               EQU     $6        ; FSEqu.a:436
spId                    EQU     $32       ; SlotEqu.a:113
spIOFileName            EQU     $10       ; SlotEqu.a:100
spIOReserved            EQU     $24       ; SlotEqu.a:105
spOffsetData            EQU     $C        ; SlotEqu.a:99
spRefNum                EQU     $26       ; SlotEqu.a:106
spResult                EQU     $0        ; SlotEqu.a:96
sPrimaryInit            EQU     $21       ; SlotEqu.a:215
spSExecPBlk             EQU     $14       ; SlotEqu.a:101
spSize                  EQU     $8        ; SlotEqu.a:98
spSlot                  EQU     $31       ; SlotEqu.a:112
spSPointer              EQU     $4        ; SlotEqu.a:97
spTBMask                EQU     $30       ; SlotEqu.a:111
sPtrToSlot              EQU     $2E       ; SlotEqu.a:228
sPutPRAMRec             EQU     $12       ; SlotEqu.a:200
SPVRefNum               EQU     $0        ; FSEqu.a:437
sqAddr                  EQU     $8        ; SlotEqu.a:85
sqLink                  EQU     $0        ; SlotEqu.a:82
sqncNumErr              EQU     $31       ; SonyEqu.a:536
sqParm                  EQU     $C        ; SlotEqu.a:86
sqPrio                  EQU     $6        ; SlotEqu.a:84
sqType                  EQU     $4        ; SlotEqu.a:83
SQUARE                  EQU     $A        ; ColorEqu.a:141
srcBic                  EQU     $3        ; QuickEqu.a:18
srcCopy                 EQU     $0        ; QuickEqu.a:15
srchproc                EQU     $4        ; QuickEqu.a:503
SRCLO                   EQU     $B        ; FPEqus.a:119  SANE opword: the format bit that is 1 for double
SRCMD                   EQU     $C        ; FPEqus.a:120  SANE opword: the format bit that is 1 for single
srcOr                   EQU     $1        ; QuickEqu.a:16
srcXor                  EQU     $2        ; QuickEqu.a:17
sReadByte               EQU     $0        ; SlotEqu.a:184
sReadDrvrName           EQU     $19       ; SlotEqu.a:207
sReadFHeader            EQU     $13       ; SlotEqu.a:201
sReadInfo               EQU     $10       ; SlotEqu.a:198
sReadLong               EQU     $2        ; SlotEqu.a:186
sReadPBSize             EQU     $26       ; SlotEqu.a:220
sReadPRAMRec            EQU     $11       ; SlotEqu.a:199
sReadStruct             EQU     $7        ; SlotEqu.a:190
sReadWord               EQU     $1        ; SlotEqu.a:185
SRect                   EQU     $8        ; ScrollBarCDEF.a:1238  record of thumbCtlMsg: slopRect, where the outline stays visible. It comes after limitRect
sRESET                  EQU     $70       ; HardwareEqu.a:285
sRsrcBootRec            EQU     $6        ; ROMEqu.a:104
sRsrcDrvrDir            EQU     $4        ; ROMEqu.a:102
sRsrcFlags              EQU     $7        ; ROMEqu.a:105
sRsrcHWDevId            EQU     $8        ; ROMEqu.a:106
sRsrcInfo               EQU     $16       ; SlotEqu.a:204
sRsrcLoadRec            EQU     $5        ; ROMEqu.a:103
sRsrcName               EQU     $2        ; ROMEqu.a:100
sRsrcType               EQU     $1        ; ROMEqu.a:99
sSearchSRT              EQU     $2A       ; SlotEqu.a:224
sSER                    EQU     $40       ; HardwareEqu.a:267
star                    EQU     $2A       ; ATalkEqu.a:56
start                   EQU     $0        ; ScriptEqu.a:1026
startChar               EQU     $0        ; ToolEqu.a:888
startCQ                 EQU     $C0       ; AppleDeskBusPriv.a:111  ADB variables: the command queue, 8 entries of 14 bytes
startEndFlag            EQU     $1        ; ATalkEqu.a:571  command block of an AFP read or write: bit 7 = the offset is from the end of the file
startHndl               EQU     -$8       ; TextEditPriv.a:190
startLocs               EQU     $8        ; ScriptPriv.a:1177
stAscent                EQU     $4        ; ToolEqu.a:896
statePInit              EQU     $3        ; SlotEqu.a:50
statePRAMInit           EQU     $2        ; SlotEqu.a:49
stateSDMInit            EQU     $1        ; SlotEqu.a:48
StatsStart              EQU     $31A      ; LAPvars2.a:159  .MPP variables: 15 counters, for Status call 400
statusErr               EQU     -$12      ; SysErr.a:47
StatusPatch             EQU     2         ; BrightnessPatches.a:58  .Screen variables: 6 bytes of code before each status call: RTS, or a JMP of a patch
stBaseSize              EQU     $14       ; TextEditPriv.a:76
stColor                 EQU     $C        ; ToolEqu.a:900
stCount                 EQU     $0        ; ToolEqu.a:894
sTCR                    EQU     $30       ; HardwareEqu.a:247
stdLink                 EQU     -$18      ; TextEditPriv.a:106
stdQLength              EQU     $80       ; Sound.a:129
stdState                EQU     $8        ; ToolEqu.a:176
stepLAdr                EQU     $4        ; SonyEqu.a:475
stFace                  EQU     $8        ; ToolEqu.a:898
stFont                  EQU     $6        ; ToolEqu.a:897
stHeight                EQU     $2        ; ToolEqu.a:895
STKREM1                 EQU     12        ; FPEqus.a:73  FP68K: bytes to remove from the stack for 1 address
STKREM2                 EQU     16        ; FPEqus.a:74  FP68K: bytes to remove from the stack for 2 addresses
STKREM3                 EQU     20        ; FPEqus.a:75  FP68K: bytes to remove from the stack for 3 addresses
stopIcon                EQU     $0        ; ToolEqu.a:414
stRecSize               EQU     $12       ; ToolEqu.a:901
stringLength            EQU     $18       ; ScriptEqu.a:916
stringList              EQU     $14       ; ScriptEqu.a:915
stringPosition          EQU     $A        ; ScriptEqu.a:936
strOffset               EQU     $18       ; ScriptEqu.a:640
structRgn               EQU     $72       ; ToolEqu.a:162
stSize                  EQU     $A        ; ToolEqu.a:899
stStartSize             EQU     $4        ; ToolEqu.a:890
styleIndex              EQU     $2        ; ToolEqu.a:889
styleSize               EQU     $C        ; ToolEqu.a:909
styleTab                EQU     $4        ; ToolEqu.a:874
sUpdateSRT              EQU     $2B       ; SlotEqu.a:225
sVectAppendSymbol       EQU     $1C0      ; ScriptPriv.a:918
sVectCheckForDigits     EQU     $1D0      ; ScriptPriv.a:922
sVectCheckForm          EQU     $1DC      ; ScriptPriv.a:925
sVectCond               EQU     $1D8      ; ScriptPriv.a:924
sVectConvertToString    EQU     $1C4      ; ScriptPriv.a:919
sVectExpHandling        EQU     $1C8      ; ScriptPriv.a:920
sVectExpMatching        EQU     $1CC      ; ScriptPriv.a:921
sVectFixSMgrWorld       EQU     $1FC      ; ScriptPriv.a:936
sVectIsSubstring        EQU     $1F0      ; ScriptPriv.a:930
sVectMakeExp            EQU     $1E4      ; ScriptPriv.a:927
sVectMatchingSubstring  EQU     $1D4      ; ScriptPriv.a:923
sVectRetrieveChar       EQU     $1EC      ; ScriptPriv.a:929
sVectSwapIcon           EQU     $1F4      ; ScriptPriv.a:934
sVectSwapKybd           EQU     $1F8      ; ScriptPriv.a:935
sVectTackOnExp          EQU     $1E0      ; ScriptPriv.a:926
SwitchVars              EQU     $282      ; DiskCachePriv.a:78
SwVBLTask               EQU     $90       ; PowerPrivEqu.a:659
syncByte                EQU     $AA       ; SonyEqu.a:520
synFGColor              EQU     $8        ; fontPrivate.a:433
SynListHandle           EQU     $D32      ; ColorEqu.a:110
synNFNT                 EQU     $4        ; fontPrivate.a:431
synthCodeRsrc           EQU     $736E7468 ; Sound.a:70
sysABridge              EQU     $19       ; ATalkEqu.a:187
SysBMCPtr               EQU     $378      ; FSPrivate.a:127
SysCtlCPtr              EQU     $380      ; FSPrivate.a:129
SysFontFam              EQU     $BA6      ; ToolEqu.a:103
SysFontSize             EQU     $BA8      ; ToolEqu.a:104
SysMap                  EQU     $A58      ; ToolEqu.a:47
SysMapHndl              EQU     $A54      ; ToolEqu.a:46
sysNetNum               EQU     $1A       ; ATalkEqu.a:188
SysParam                EQU     $1F8      ; SysEqu.a:999
SysResName              EQU     $AD8      ; ToolEqu.a:53
SysTaskFlag             EQU     $C        ; PowerPrivEqu.a:624
SystemInfo              EQU     $B73      ; InternalOnlyEqu.a:196
systemVersion           EQU     $4        ; SysEqu.a:861
SysVolCPtr              EQU     $37C      ; FSPrivate.a:128
sysVRefNum              EQU     $E        ; SysEqu.a:867
SysZoneSize             EQU     $1800     ; MemoryMgrPriv.a:89  the length of the first heap
T1Arbitrate             EQU     $B3F      ; Private.a:189
TAB10SZ                 EQU     9         ; FPBD.a:450  number of rows in the table of the powers of 10
tachAdr                 EQU     $E        ; SonyEqu.a:492
tagBC                   EQU     $0        ; SysEqu.a:1096
tagBufCC                EQU     $8        ; SonyEqu.a:581
tagBufOS                EQU     $13A      ; SonyEqu.a:319
tagBufPtr               EQU     $136      ; SonyEqu.a:317
tagSize                 EQU     $14       ; SonyEqu.a:372
talkCmd                 EQU     $C        ; KbdInstall.a:66  ADB command bits: Talk register 0
TaskLock                EQU     $A62      ; ToolEqu.a:717
TAxis                   EQU     $10       ; ScrollBarCDEF.a:1239  record of thumbCtlMsg: the axis in which the indicator can move
TBBox                   EQU     $A        ; TextEditPriv.a:280  TextBox's frame, above A6: address of the rectangle
TBJust                  EQU     8         ; TextEditPriv.a:279  TextBox's frame, above A6: the justification
TBLength                EQU     $E        ; TextEditPriv.a:281  TextBox's frame, above A6: number of bytes, a long
TBText                  EQU     $12       ; TextEditPriv.a:282  TextBox's frame, above A6: address of the text
tCacheCC                EQU     $9        ; SonyEqu.a:582
TCBE                    EQU     12        ; PatchSEROM.a:2933  number of active SendRequests in .ATP
tcBuffer                EQU     $14C      ; SonyEqu.a:335
tcDrive                 EQU     $144      ; SonyEqu.a:332
tcInstalled             EQU     $143      ; SonyEqu.a:331
tcNumCached             EQU     $150      ; SonyEqu.a:336
tcNumUsed               EQU     $152      ; SonyEqu.a:337
tCount                  EQU     $4        ; ResourceMgrPriv.a:295
tcRdEnable              EQU     $142      ; SonyEqu.a:330
tcSectMap               EQU     $148      ; SonyEqu.a:334
tcSideTrack             EQU     $146      ; SonyEqu.a:333
teActive                EQU     $24       ; ToolEqu.a:346
teAscent                EQU     $1A       ; ToolEqu.a:342
teCarAct                EQU     $39       ; ToolEqu.a:353
teCarHook               EQU     $5A       ; ToolEqu.a:369
teCarOn                 EQU     $38       ; ToolEqu.a:352
teCarTime               EQU     $34       ; ToolEqu.a:351
teClikLoc               EQU     $32       ; ToolEqu.a:350
teClikProc              EQU     $2A       ; ToolEqu.a:348
teClikTime              EQU     $2E       ; ToolEqu.a:349
teCROnly                EQU     $48       ; ToolEqu.a:361
teDestRect              EQU     $0        ; ToolEqu.a:338
teDispatchH             EQU     $42       ; ToolEqu.a:865
TEDoText                EQU     $A70      ; ToolEqu.a:376
teFace                  EQU     $4C       ; ToolEqu.a:364
teFAutoPos              EQU     $6        ; ToolEqu.a:388
TEFindLine              EQU     $7FC      ; Private.a:199
TEFindWord              EQU     $7F8      ; ToolEqu.a:381
TEFlags                 EQU     $42       ; ToolEqu.a:387
teFont                  EQU     $4A       ; ToolEqu.a:363
teForceLeft             EQU     -$2       ; ToolEqu.a:328
teFromFind              EQU     $C        ; ToolEqu.a:942
teFromRecal             EQU     $10       ; ToolEqu.a:943
teGrafPort              EQU     $52       ; ToolEqu.a:367
teHandle                EQU     $A0       ; ToolEqu.a:438
teHiHook                EQU     $56       ; ToolEqu.a:368
teJust                  EQU     $3A       ; ToolEqu.a:354
teLength                EQU     $3C       ; ToolEqu.a:355
teLftCaret              EQU     $47       ; ToolEqu.a:360
teLftClick              EQU     $46       ; ToolEqu.a:359
teLineHite              EQU     $18       ; ToolEqu.a:341
teLines                 EQU     $60       ; ToolEqu.a:371
teMode                  EQU     $4E       ; ToolEqu.a:365
tempoCmd                EQU     $1F       ; Sound.a:108
TempRect                EQU     $9FA      ; ToolEqu.a:478
TempRgn                 EQU     -$C       ; wprocasm_a.txt:113  frame of WDEF 0: handle of an empty region, for temporary use
teNLines                EQU     $5E       ; ToolEqu.a:370
TERecal                 EQU     $A74      ; ToolEqu.a:377
teRecSize               EQU     $68       ; ToolEqu.a:372
TEScrpHandle            EQU     $AB4      ; ToolEqu.a:379
TEScrpLength            EQU     $AB0      ; ToolEqu.a:378
teSelEnd                EQU     $22       ; ToolEqu.a:345
teSelPoint              EQU     $1C       ; ToolEqu.a:343
teSelRect               EQU     $10       ; ToolEqu.a:340
teSelStart              EQU     $20       ; ToolEqu.a:344
teSize                  EQU     $50       ; ToolEqu.a:366
testPattern             EQU     $5A932BC7 ; ROMEqu.a:32
teStylesH               EQU     $4A       ; ToolEqu.a:868
teStylSize              EQU     $1C       ; TextEditPriv.a:75
TESysJust               EQU     $BAC      ; ToolEqu.a:386
teTextH                 EQU     $3E       ; ToolEqu.a:356
TETrimMeasure           EQU     $7F4      ; Private.a:198
teViewRect              EQU     $8        ; ToolEqu.a:339
TEWdBreak               EQU     $AF6      ; ToolEqu.a:380
teWordBreak             EQU     $26       ; ToolEqu.a:347
teWordDrag              EQU     $8        ; ToolEqu.a:941
teWordSelect            EQU     $4        ; ToolEqu.a:940
textProc                EQU     $0        ; QuickEqu.a:137
thdCName                EQU     $E        ; FSPrivate.a:430
thdParID                EQU     $A        ; FSPrivate.a:429
TheMenu                 EQU     $A26      ; ToolEqu.a:654
thePoly                 EQU     -$A2      ; QuickEqu.a:264
thePort                 EQU     $0        ; QuickEqu.a:187
theToken                EQU     $0        ; ScriptEqu.a:933
thisV                   EQU     $E        ; ColorEqu.a:125
thumbCtlMsg             EQU     $6        ; ToolEqu.a:671
tickleCmd               EQU     $14       ; Sound.a:98
tickleInt               EQU     $1E       ; ATalkEqu.a:425
tickleTime              EQU     $1C20     ; ATalkEqu.a:426
tidValid                EQU     $1        ; ATalkEqu.a:277
timeOut                 EQU     $1A       ; SonyEqu.a:228
timeOutConst            EQU     $23       ; ROMEqu.a:126
timeOutDrive            EQU     $158      ; SonyEqu.a:339
timeoutVal              EQU     $2D       ; ATalkEqu.a:282
timeQEl                 EQU     $15A      ; SonyEqu.a:341
timeRead                EQU     $38       ; Private.a:403
TimeSCSIDB              EQU     $DA6      ; Inside Macintosh V, page 606 of the file. HardwareEqu.a:1316 of 1994 has $0B24
timeSep                 EQU     $14       ; PackMacs.a:86
timeSuff                EQU     $15       ; PackMacs.a:87
TimeVars                EQU     $B30      ; InternalOnlyEqu.a:584
timeWrite               EQU     $30       ; Private.a:400
tk0Adr                  EQU     $A        ; SonyEqu.a:489
tk0BadErr               EQU     -$4C      ; SysErr.a:155
tmAddr                  EQU     $6        ; TimeEqu.a:20
tmCount                 EQU     $A        ; TimeEqu.a:21
tmfoErr                 EQU     -$2A      ; SysErr.a:79
TmpResLoad              EQU     $B9F      ; ToolEqu.a:58
tmQSize                 EQU     $E        ; TimeEqu.a:22
tmWakeUp                EQU     $E        ; TimeEqu.a:26
tmwdoErr                EQU     -$79      ; SysErr.a:104
tNextChk                EQU     $7        ; SonyEqu.a:555
tNextMax                EQU     $2710     ; SonyEqu.a:556
TOdirtyFlag             EQU     $11       ; PowerPrivEqu.a:629
tOffset                 EQU     $6        ; ResourceMgrPriv.a:296
togChar12HourBit        EQU     $1E       ; ScriptEqu.a:744
togCharZCycleBit        EQU     $1D       ; ScriptEqu.a:745
togDelta12HourBit       EQU     $1C       ; ScriptEqu.a:746
togFlags                EQU     $0        ; ScriptEqu.a:752
toggleBadChar           EQU     $4        ; ScriptEqu.a:763
toggleBadDelta          EQU     $3        ; ScriptEqu.a:762
toggleBadField          EQU     $2        ; ScriptEqu.a:761
toggleBadNum            EQU     $6        ; ScriptEqu.a:765
toggleErr3              EQU     $7        ; ScriptEqu.a:767
toggleOk                EQU     $1        ; ScriptEqu.a:760
toggleUnknown           EQU     $5        ; ScriptEqu.a:764
toglBit                 EQU     $5        ; ToolEqu.a:841
tokDecPoint             EQU     $E        ; ScriptEqu.a:1007
tokEMinus               EQU     $10       ; ScriptEqu.a:1009
token2Equal             EQU     $26       ; ScriptEqu.a:850
tokenAlpha              EQU     $4        ; ScriptEqu.a:816
tokenAltNum             EQU     $B        ; ScriptEqu.a:823
tokenAltReal            EQU     $D        ; ScriptEqu.a:825
tokenColon              EQU     $44       ; ScriptEqu.a:880
tokenColonEqual         EQU     $27       ; ScriptEqu.a:851
tokenCount              EQU     $10       ; ScriptEqu.a:914
tokenEqual              EQU     $21       ; ScriptEqu.a:845
tokenEscape             EQU     $A        ; ScriptEqu.a:822
tokenExclam             EQU     $2B       ; ScriptEqu.a:855
tokenExclamEqual        EQU     $2A       ; ScriptEqu.a:854
tokenGreat              EQU     $20       ; ScriptEqu.a:844
tokenGreatEqual2        EQU     $24       ; ScriptEqu.a:848
tokenLeftComment        EQU     $7        ; ScriptEqu.a:819
tokenLeftLit            EQU     $2        ; ScriptEqu.a:814
tokenLeftParen          EQU     $10       ; ScriptEqu.a:828
tokenLength             EQU     $C        ; ScriptEqu.a:913
tokenLess               EQU     $1F       ; ScriptEqu.a:843
tokenLessEqual2         EQU     $22       ; ScriptEqu.a:846
tokenLessGreat          EQU     $29       ; ScriptEqu.a:853
tokenList               EQU     $8        ; ScriptEqu.a:912
tokenLiteral            EQU     $9        ; ScriptEqu.a:821
tokenNewLine            EQU     $6        ; ScriptEqu.a:818
tokenNil                EQU     $7F       ; ScriptEqu.a:891
tokenNumeric            EQU     $5        ; ScriptEqu.a:817
tokenOK                 EQU     $0        ; ScriptEqu.a:901
tokenOverflow           EQU     $1        ; ScriptEqu.a:902
tokenRealNum            EQU     $C        ; ScriptEqu.a:824
tokenRecSize            EQU     $E        ; ScriptEqu.a:937  size of a TokenRec
tokenRightComment       EQU     $8        ; ScriptEqu.a:820
tokenRightLit           EQU     $3        ; ScriptEqu.a:815
tokenWhite              EQU     $1        ; ScriptEqu.a:813
tokEPlus                EQU     $F        ; ScriptEqu.a:1008
tokEscape               EQU     $D        ; ScriptEqu.a:1006
tokLeader               EQU     $4        ; ScriptEqu.a:998
tokLeadPlacer           EQU     $3        ; ScriptEqu.a:997
tokLeftQuote            EQU     $1        ; ScriptEqu.a:995
tokMaxSymbols           EQU     $1F       ; ScriptEqu.a:1010
tokMinusSign            EQU     $9        ; ScriptEqu.a:1003
tokNonLeader            EQU     $5        ; ScriptEqu.a:999
tokPercent              EQU     $7        ; ScriptEqu.a:1001
tokRightQuote           EQU     $2        ; ScriptEqu.a:996
tokSeparator            EQU     $C        ; ScriptEqu.a:1005
tokZeroLead             EQU     $6        ; ScriptEqu.a:1000
toolDisp                EQU     $A        ; Private.a:112
ToolScratch             EQU     $9CE      ; ToolEqu.a:477
ToolTable               EQU     $E00      ; HardwarePrivateEqu.a:2346
tooManyReqs             EQU     -$449     ; SysErr.a:449
tooManySeps             EQU     $20       ; ScriptEqu.a:788
tooManySkts             EQU     -$44A     ; SysErr.a:450
top                     EQU     $0        ; QuickEqu.a:81
topLeft                 EQU     $0        ; QuickEqu.a:79
TopMapHndl              EQU     $A50      ; ToolEqu.a:45
TopMenuItem             EQU     $A0A      ; ToolEqu.a:789
toRHA                   EQU     $1        ; ATalkEqu.a:186
tprRIndx                EQU     $4        ; FSPrivate.a:303
track                   EQU     $0        ; SonyEqu.a:279
trackCtlMsg             EQU     $8        ; ToolEqu.a:673
transID                 EQU     $2E       ; ATalkEqu.a:292
transIndex              EQU     $4        ; QuickEqu.a:484
transparent             EQU     $24       ; QuickEqu.a:61
TrapAgain               EQU     $B00      ; Private.a:173
trkSpeedTbl             EQU     $1A       ; SonyEqu.a:305
tsColor                 EQU     $6        ; ToolEqu.a:908
tSeekChk                EQU     $A        ; SonyEqu.a:550
tSeekMax                EQU     $2710     ; SonyEqu.a:551
tsFace                  EQU     $2        ; ToolEqu.a:906
tsFont                  EQU     $0        ; ToolEqu.a:905
TSigWord                EQU     $4244     ; FSEqu.a:16
tSize                   EQU     $8        ; ResourceMgrPriv.a:297
tsSize                  EQU     $4        ; ToolEqu.a:907
tSTblTicks              EQU     $4        ; SonyEqu.a:308
tSysOrCurZone           EQU     $A        ; SysEqu.a:954
TTAppoint               EQU     $4        ; InternalOnlyEqu.a:588  Time Manager globals: the task with the shortest time, or 0 = the timer does not operate
TTInt                   EQU     $0        ; InternalOnlyEqu.a:587  Time Manager globals: the time in ms that VIA timer 2 got at its start. PrimeTime changes it into the time since that start
tType                   EQU     $0        ; ResourceMgrPriv.a:294
tupleAddrSz             EQU     $5        ; ATalkEqu.a:43
tupleEnum               EQU     $4        ; ATalkEqu.a:41
tupleMax                EQU     $F        ; ATalkEqu.a:54
tupleName               EQU     $5        ; ATalkEqu.a:42
tupleNet                EQU     $0        ; ATalkEqu.a:38
tupleNode               EQU     $2        ; ATalkEqu.a:39
twoMegAdr               EQU     $F        ; SonyEqu.a:495  drive signal: 0 = a 2 MB disk, 1 = a 1 MB disk. The comment of Apple has the opposite
twoMegFmt               EQU     $18       ; SonyEqu.a:300  variables of a drive: $FF = 1440K, 0 = 720K
twoSided                EQU     $32       ; SonyEqu.a:257
twoSideErr              EQU     -$4E      ; SysErr.a:157
twoSideFmt              EQU     $12       ; SonyEqu.a:289
txBE                    EQU     $2        ; HardwareEqu.a:198
txFace                  EQU     $46       ; QuickEqu.a:168
txFont                  EQU     $44       ; QuickEqu.a:167
txMeasProc              EQU     $28       ; QuickEqu.a:147
txMode                  EQU     $48       ; QuickEqu.a:169
txSize                  EQU     $4A       ; QuickEqu.a:170
Typ68020                EQU     $3        ; ROMEqu.a:72
typBoard                EQU     $0        ; ROMEqu.a:66
typeListOffset          EQU     $C        ; ScriptEqu.a:545
typVideo                EQU     $1        ; ROMEqu.a:68
ulineBit                EQU     $2        ; QuickEqu.a:63
UnboundLeft             EQU     -$7FFE    ; TextEditPriv.a:109  a left side that is far to the left of all text ($8002)
UnboundRight            EQU     $7FFE     ; TextEditPriv.a:110
UNDCount                EQU     $32E      ; LAPvars2.a:165  .MPP counter: frames that stopped before their end
underrunErr             EQU     -$3       ; ATalkEqu.a:115
unitTblFullErr          EQU     -$1D      ; SysErr.a:59
UnivInfoPtr             EQU     $DD8      ; InternalOnlyEqu.a:616
UnivROMFlags            EQU     $DD4      ; InternalOnlyEqu.a:613
updateRgn               EQU     $7A       ; ToolEqu.a:164
UpdateSw                EQU     3         ; DialogMgr.a:328  ScanAD: draw the items in the update region
updatEvt                EQU     $6        ; SysEqu.a:328
upperListOffset         EQU     $10       ; ScriptEqu.a:547
upperNoMarkListOffset   EQU     $14       ; ScriptEqu.a:549
useAsync                EQU     $2        ; SysEqu.a:266
useATalk                EQU     $1        ; SysEqu.a:265
UsedFWidths             EQU     $BF5      ; ToolEqu.a:109
UseIntrnlModem          EQU     $2        ; PowerPrivEqu.a:722
userCommand             EQU     $FD       ; ATalkEqu.a:432
userData                EQU     $12       ; ATalkEqu.a:272
userInfo                EQU     $C        ; Sound.a:219
userKind                EQU     $8        ; ToolEqu.a:117
userWrite               EQU     $FC       ; ATalkEqu.a:433
useWFont                EQU     $8        ; ToolEqu.a:268
v                       EQU     $0        ; QuickEqu.a:514
v2PowerOff              EQU     $2        ; HardwareEqu.a:307
v2VBL                   EQU     $7        ; HardwareEqu.a:312
VAbortWait              EQU     $2C8      ; LAPvars2.a:68  .MPP variables: loop count: the abort bits after a frame
vACR                    EQU     $1600     ; HardwareEqu.a:125
validDateFields         EQU     -$1       ; ScriptEqu.a:748
value                   EQU     $0        ; QuickEqu.a:208
vAsyncPatch             EQU     $6F8      ; SerialHALEqu.h:292. Address of trap $A0BE in the trap table. 6 parts of the serial driver call it. In this ROM it is an empty routine
VAVBufA                 EQU     $310      ; LAPvars2.a:91  .MPP variables: the address of VIA register A. Bit 7 = 0 if the modem port has a byte
vBatInt                 EQU     $64       ; PowerPrivEqu.a:649
VBL20                   EQU     20        ; vardefs2.a:102  .MPP: ticks between two passes of its timer task
VBL60                   EQU     60        ; PatchPlusROM.a:1382  .ATP: ticks between two passes of its timer task
vblAddr                 EQU     $6        ; SysEqu.a:1048
vblCount                EQU     $A        ; SysEqu.a:1049
VBLDeferCnt             EQU     $2BF      ; LAPvars2.a:58  .MPP variables: not 0 = a write waits until the line is free
vblink                  EQU     $0        ; SysEqu.a:1046
vblPhase                EQU     $C        ; SysEqu.a:1050
VBLQEl                  EQU     $288      ; vardefs2.a:100  .MPP variables: the VBL task VBLHnd
vblType                 EQU     $4        ; SysEqu.a:1047
vBufA                   EQU     $1E00     ; HardwareEqu.a:129
vBufB                   EQU     $0        ; HardwareEqu.a:114
vBufD                   EQU     $1E00     ; HardwareEqu.a:353
vcbAlBlkSiz             EQU     $1C       ; FSEqu.a:259
vcbAlBlSt               EQU     $24       ; FSEqu.a:261
vcbAllocPtr             EQU     $18       ; FSEqu.a:256
vcbAtrb                 EQU     $12       ; FSEqu.a:236
vcbAtVOK                EQU     $8        ; FSEqu.a:247
vcbBlLn                 EQU     $18       ; FSEqu.a:255
vcbBufAdr               EQU     $54       ; FSEqu.a:276
vcbClpSiz               EQU     $20       ; FSEqu.a:260
vcbCrDate               EQU     $A        ; FSEqu.a:233
vcbCTAlBks              EQU     $A2       ; FSEqu.a:301
vcbCTClpSiz             EQU     $6C       ; FSEqu.a:289
vcbCtlBuf               EQU     $A8       ; FSEqu.a:304
vcbCTRef                EQU     $A6       ; FSEqu.a:303
vcbDILen                EQU     $40       ; FSEqu.a:231
vcbDInfoSt              EQU     $8        ; FSEqu.a:230
vcbDirBlk               EQU     $5C       ; FSEqu.a:279
vcbDirCnt               EQU     $76       ; FSEqu.a:292
vcbDirIDM               EQU     $AC       ; FSEqu.a:305
vcbDirIndex             EQU     $5A       ; FSEqu.a:278
vcbDirSt                EQU     $16       ; FSEqu.a:253
vcbDRefNum              EQU     $4A       ; FSEqu.a:272
vcbDrvNum               EQU     $48       ; FSEqu.a:271
vcbFilCnt               EQU     $72       ; FSEqu.a:291
vcbFlags                EQU     $6        ; FSEqu.a:227
vcbFndrInfo             EQU     $7A       ; FSEqu.a:293
vcbFreeBks              EQU     $2A       ; FSEqu.a:264
vcbFSID                 EQU     $4C       ; FSEqu.a:273
vcbLength               EQU     $B2       ; FSEqu.a:307
vcbLsMod                EQU     $E        ; FSEqu.a:235
vcbMAdr                 EQU     $50       ; FSEqu.a:275
vcbMaxNam               EQU     $1B       ; FSEqu.a:266
vcbMLen                 EQU     $58       ; FSEqu.a:277
vcbNmAlBlks             EQU     $1A       ; FSEqu.a:258
vcbNmFls                EQU     $14       ; FSEqu.a:251
vcbNmRtDirs             EQU     $70       ; FSEqu.a:290
vcbNxtCNID              EQU     $26       ; FSEqu.a:262
vcbNxtFNum              EQU     $26       ; FSEqu.a:263
vcbOffsM                EQU     $B0       ; FSEqu.a:306
VCBQHdr                 EQU     $356      ; FSEqu.a:26
vcbSigWord              EQU     $8        ; FSEqu.a:232
vcbTDILen               EQU     $42       ; FSEqu.a:391
vcbTDInfoSt             EQU     $5E       ; FSEqu.a:284
vcbVBMSt                EQU     $16       ; FSEqu.a:254
vcbVN                   EQU     $2C       ; FSEqu.a:265
vcbVolBkUp              EQU     $5E       ; FSEqu.a:285
vcbVRefNum              EQU     $4E       ; FSEqu.a:274
vcbVSeqNum              EQU     $62       ; FSEqu.a:286
vcbWrCnt                EQU     $64       ; FSEqu.a:287
vcbWrProt               EQU     $7        ; FSEqu.a:250
vcbXTAlBks              EQU     $A0       ; FSEqu.a:300
vcbXTClpSiz             EQU     $68       ; FSEqu.a:288
vcbXTRef                EQU     $A4       ; FSEqu.a:302
VDataTO                 EQU     $2CE      ; LAPvars2.a:71  .MPP variables: loop count: the longest time from the lapCTS of this node to the data
vDIRA                   EQU     $600      ; HardwareEqu.a:117
vDIRB                   EQU     $400      ; HardwareEqu.a:116
vDriveSel               EQU     $4        ; HardwareEqu.a:439
vendorId                EQU     $1        ; ROMEqu.a:143
vendorInfo              EQU     $24       ; ROMEqu.a:127
vEnvInt                 EQU     $68       ; PowerPrivEqu.a:650
verErr                  EQU     -$54      ; SysErr.a:163
verifyCC                EQU     $5        ; SonyEqu.a:579
verifyFlag              EQU     $22       ; ATalkEqu.a:164
vFC3                    EQU     $3        ; HardwareEqu.a:308
vFDBInt                 EQU     $3        ; HardwareEqu.a:465
vFDesk1                 EQU     $4        ; HardwareEqu.a:466  VIA port B: ADB state line 0
vFDesk2                 EQU     $5        ; HardwareEqu.a:467  VIA port B: ADB state line 1
VGetXXX                 EQU     $2D0      ; LAPvars2.a:72  .MPP variables: loop count: the longest time from the lapRTS of this node to the lapCTS
vHeadSel                EQU     $5        ; HardwareEqu.a:335
viaIntMask              EQU     $100      ; HardwareEqu.a:328
videoMagic              EQU     $5A932BC7 ; SysEqu.a:39
vIER                    EQU     $1C00     ; HardwareEqu.a:128
vIFR                    EQU     $1A00     ; HardwareEqu.a:127
visRgn                  EQU     $18       ; QuickEqu.a:158
vLckdErr                EQU     -$2E      ; SysErr.a:83
volOffLinErr            EQU     -$35      ; SysErr.a:89
volOnLinErr             EQU     -$37      ; SysErr.a:91
vOverlay                EQU     $4        ; HardwareEqu.a:334
vpBaseOffset            EQU     $0        ; VideoEqu.a:103
vpBounds                EQU     $6        ; VideoEqu.a:105
vpCmpCount              EQU     $22       ; VideoEqu.a:113
vpCmpSize               EQU     $24       ; VideoEqu.a:114
vPCR                    EQU     $1800     ; HardwareEqu.a:126
vpHRes                  EQU     $16       ; VideoEqu.a:109
vPMack                  EQU     $1        ; HardwareEqu.a:549
vPMreq                  EQU     $0        ; HardwareEqu.a:548
vpPixelSize             EQU     $20       ; VideoEqu.a:112
vpPixelType             EQU     $1E       ; VideoEqu.a:111
vpPlaneBytes            EQU     $26       ; VideoEqu.a:115
vpRowBytes              EQU     $4        ; VideoEqu.a:104
vpVersion               EQU     $E        ; VideoEqu.a:106
vpVRes                  EQU     $1A       ; VideoEqu.a:110
vRev8Bd                 EQU     $6        ; HardwareEqu.a:707
vRTCClk                 EQU     $1        ; HardwareEqu.a:358
vRTCData                EQU     $0        ; HardwareEqu.a:357
vRTCEnb                 EQU     $2        ; HardwareEqu.a:359
VRTimeout               EQU     $2CA      ; LAPvars2.a:69  .MPP variables: loop count: the longest time until the next byte comes in
VRTStoCTS               EQU     $2D4      ; LAPvars2.a:74  .MPP variables: loop count: the time that this node waits before its lapCTS
vSCCEnable              EQU     $1C       ; ATalkEqu.a:189
vSCCWrReq               EQU     $7        ; HardwareEqu.a:337
vSndEnb                 EQU     $7        ; HardwareEqu.a:364
vSound                  EQU     $7        ; HardwareEqu.a:332
vSR                     EQU     $1400     ; HardwareEqu.a:124
VSTData                 EQU     $314      ; LAPvars2.a:94  .MPP variables: 6 bytes for the SCC that start the receiver
VSTimeout               EQU     $2CC      ; LAPvars2.a:70  .MPP variables: loop count: the longest time until the SCC accepts a byte
vSync                   EQU     $3        ; HardwareEqu.a:438
vT1C                    EQU     $800      ; HardwareEqu.a:118
vT1CH                   EQU     $A00      ; HardwareEqu.a:119
vT1L                    EQU     $C00      ; HardwareEqu.a:120
vT1LH                   EQU     $E00      ; HardwareEqu.a:121
vT2C                    EQU     $1000     ; HardwareEqu.a:122
vT2CH                   EQU     $1200     ; HardwareEqu.a:123
vType                   EQU     $1        ; SysEqu.a:1044
vTypErr                 EQU     -$2       ; SysErr.a:37
VWait100                EQU     $2D6      ; LAPvars2.a:75  .MPP variables: loop count: one slot, approximately 100 microseconds
VXmitOn                 EQU     $2D2      ; LAPvars2.a:73  .MPP variables: loop count: the flags before a frame
wait                    EQU     $14       ; SonyEqu.a:224
WakeVector              EQU     $12       ; PowerPrivEqu.a:630
WakeWarn                EQU     $6C       ; PowerPrivEqu.a:651
WAscent                 EQU     -8        ; RoundedWDEF.a:130  frame of the WDEFs: ascent of the title font. A FontInfo record starts here
watchCrsr               EQU     $5E       ; PowerPrivEqu.a:646
WBoxDelta               EQU     -2        ; RoundedWDEF.a:133  frame of the WDEFs: rows from the top of the title bar to the close box, less 1, at the position of FontInfo.leading
wCalcRgnMsg             EQU     $2        ; ToolEqu.a:632
wContentColor           EQU     $0        ; ToolEqu.a:752
wControlList            EQU     $8C       ; ToolEqu.a:169
wCRC                    EQU     $400      ; HardwareEqu.a:170  SWIM: a write makes the chip write the 2 CRC bytes
wDataHandle             EQU     $82       ; ToolEqu.a:166
WDCatHint               EQU     $8        ; FSEqu.a:427
WDCBLen                 EQU     $10       ; FSEqu.a:429
WDCBsPtr                EQU     $372      ; FSPrivate.a:107
WDDirID                 EQU     $4        ; FSEqu.a:426
wDisposeMsg             EQU     $4        ; ToolEqu.a:634
WDProcID                EQU     $C        ; FSEqu.a:428
wDrawMsg                EQU     $0        ; ToolEqu.a:630
WDRfnMax                EQU     -$1000    ; FSEqu.a:22
WDRfnMin                EQU     -$7FFF    ; FSEqu.a:21
wdsEntrySz              EQU     $6        ; ATalkEqu.a:196
wdSize                  EQU     $2C       ; ATalkEqu.a:455
wdsPointer              EQU     $1E       ; ATalkEqu.a:152
WDSPtr                  EQU     $2B0      ; LAPvars2.a:46  .MPP variables: the write data structure of the packet that goes out
WDVCBPtr                EQU     $0        ; FSEqu.a:425
weekOfYear              EQU     $12       ; ScriptEqu.a:697
wFrameColor             EQU     $1        ; ToolEqu.a:753
wGIconMsg               EQU     $6        ; ToolEqu.a:636
wGoAway                 EQU     $70       ; ToolEqu.a:160
WHeight                 EQU     -4        ; RoundedWDEF.a:132  frame of the WDEFs: height of the title bar, at the position of FontInfo.widMax
wHiliteColor            EQU     $3        ; ToolEqu.a:755
wHilited                EQU     $6F       ; ToolEqu.a:159
white                   EQU     -$8       ; QuickEqu.a:188
whiteColor              EQU     $1E       ; QuickEqu.a:232
wHitMsg                 EQU     $1        ; ToolEqu.a:631
wideData                EQU     -$90      ; QuickEqu.a:258
wideOpen                EQU     -$82      ; QuickEqu.a:256
WidListSize             EQU     $30       ; fontPrivate.a:404
widMax                  EQU     $4        ; QuickEqu.a:74
widTabFont              EQU     $400      ; ToolEqu.a:559
widthAFace              EQU     $423      ; ToolEqu.a:571
widthAFID               EQU     $41C      ; ToolEqu.a:568
widthASize              EQU     $42C      ; ToolEqu.a:576
widthFID                EQU     $40C      ; ToolEqu.a:562
widthFSize              EQU     $40E      ; ToolEqu.a:563
WIDTHHook               EQU     $8        ; ToolEqu.a:854
widthHOutput            EQU     $426      ; ToolEqu.a:573
WidthListHand           EQU     $8E4      ; ToolEqu.a:99
WidthNFNT               EQU     $42E      ; fontPrivate.a:381  width table: $8000 = the font is an 'NFNT', 0 = a 'FONT', and then the ID of the font
WidthPtr                EQU     $B10      ; ToolEqu.a:100
widthSExtra             EQU     $404      ; ToolEqu.a:560
widthStyle              EQU     $408      ; ToolEqu.a:561
WidthTabHandle          EQU     $B2A      ; ToolEqu.a:101
widthUsedFam            EQU     $422      ; ToolEqu.a:570
widthVFactor            EQU     $428      ; ToolEqu.a:574
widthVOutput            EQU     $424      ; ToolEqu.a:572
wInContent              EQU     $1        ; ToolEqu.a:122
windowDef               EQU     $7E       ; ToolEqu.a:165
windowKind              EQU     $6C       ; ToolEqu.a:157
WindowList              EQU     $9D6      ; ToolEqu.a:183
windowPic               EQU     $94       ; ToolEqu.a:171
windowSize              EQU     $9C       ; ToolEqu.a:173
wInDrag                 EQU     $2        ; ToolEqu.a:123
wInGoAway               EQU     $4        ; ToolEqu.a:125
wInGrow                 EQU     $3        ; ToolEqu.a:124
wInitMsg                EQU     $3        ; ToolEqu.a:633
wInZoomIn               EQU     $5        ; ToolEqu.a:126
wInZoomOut              EQU     $6        ; ToolEqu.a:127
wIWMConfig              EQU     $400      ; HardwareEqu.a:171  SWIM, while ACTION = 0: how the chip operates as an IWM
wMark                   EQU     $200      ; HardwareEqu.a:169  SWIM: write a mark byte into the FIFO
WMgrPort                EQU     $9DE      ; ToolEqu.a:185
wmStConst               EQU     $574C5343 ; SysEqu.a:109
wOnes                   EQU     $E00      ; HardwareEqu.a:176  SWIM: set the bits of the mode register that are 1 here
WordRedraw              EQU     $BA5      ; ToolEqu.a:385
wordTableOffset         EQU     $16       ; ScriptEqu.a:550
wParams                 EQU     $600      ; HardwareEqu.a:172  SWIM: write the next of the 16 parameters
wPhase                  EQU     $800      ; HardwareEqu.a:173  SWIM: the 4 control lines of the drive, bits 0-3 = the state, bits 4-7 = output
wPrErr                  EQU     -$2C      ; SysErr.a:81
wrapTableOffset         EQU     $18       ; ScriptEqu.a:551
wRefCon                 EQU     $98       ; ToolEqu.a:172
wrgSectCnt              EQU     $2F       ; SonyEqu.a:239
wrgSectInit             EQU     $2E       ; SonyEqu.a:238
wrgVolTypErr            EQU     -$7B      ; SysErr.a:106
writeDDP                EQU     $F6       ; ATalkEqu.a:129
writeLAP                EQU     $F3       ; ATalkEqu.a:126
writeProt               EQU     $2        ; SonyEqu.a:280
writErr                 EQU     -$14      ; SysErr.a:49
wrPermErr               EQU     -$3D      ; SysErr.a:99
wrProtAdr               EQU     $6        ; SonyEqu.a:487
WrRsMask                EQU     $300      ; FSEqu.a:323
wrtHSHighTO             EQU     $13       ; SonyEqu.a:528
wrtHsLw                 EQU     $10       ; SonyEqu.a:526
wrtHSLwTO               EQU     $11       ; SonyEqu.a:527
wrUnderrun              EQU     -$4A      ; SysErr.a:153
wSetup                  EQU     $A00      ; HardwareEqu.a:174  SWIM: the setup register
wTextColor              EQU     $2        ; ToolEqu.a:754
wTitleBarColor          EQU     $4        ; ToolEqu.a:756
wTitleHandle            EQU     $86       ; ToolEqu.a:167
wTitleWidth             EQU     $8A       ; ToolEqu.a:168
wVisible                EQU     $6E       ; ToolEqu.a:158
wZeroes                 EQU     $C00      ; HardwareEqu.a:175  SWIM: clear the bits of the mode register that are 1 here
wZoom                   EQU     $71       ; ToolEqu.a:161
xdrNumABlks             EQU     $2        ; FSPrivate.a:212
xdrStABN                EQU     $0        ; FSPrivate.a:211
xkrFABN                 EQU     $6        ; FSPrivate.a:202
xkrFkType               EQU     $1        ; FSPrivate.a:200
xkrFNum                 EQU     $2        ; FSPrivate.a:201
XmitCount               EQU     $322      ; LAPvars2.a:162  .MPP counter: packets sent
xppHook                 EQU     $4        ; AtalkPrivateEQU.a:105  AppleTalk global block: a routine that .XPP calls first, or 0
xppLoadedBit            EQU     $5        ; ATalkEqu.a:25
xppUnitNum              EQU     $28       ; ATalkEqu.a:22
xPramRead               EQU     $3A       ; Private.a:405
xPramWrite              EQU     $32       ; Private.a:402
ydm                     EQU     $5        ; ScriptEqu.a:802
yearField               EQU     $1        ; ScriptEqu.a:712
yearMask                EQU     $2        ; ScriptEqu.a:729
yellowColor             EQU     $45       ; QuickEqu.a:238
ymd                     EQU     $2        ; ScriptEqu.a:799
zcbFree                 EQU     $C        ; SysEqu.a:1105
