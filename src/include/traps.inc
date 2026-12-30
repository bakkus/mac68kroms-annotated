_Open MACRO
        DC.W    $A000\1
        ENDM
_Close MACRO
        DC.W    $A001\1
        ENDM
_Read MACRO
        DC.W    $A002\1
        ENDM
_Write MACRO
        DC.W    $A003\1
        ENDM
_Control MACRO
        DC.W    $A004\1
        ENDM
_Status MACRO
        DC.W    $A005\1
        ENDM
_KillIO MACRO
        DC.W    $A006\1
        ENDM
_GetVolInfo MACRO
        DC.W    $A007\1
        ENDM
_Create MACRO
        DC.W    $A008\1
        ENDM
_Delete MACRO
        DC.W    $A009\1
        ENDM
_OpenRF MACRO
        DC.W    $A00A\1
        ENDM
_Rename MACRO
        DC.W    $A00B\1
        ENDM
_GetFileInfo MACRO
        DC.W    $A00C\1
        ENDM
_SetFileInfo MACRO
        DC.W    $A00D\1
        ENDM
_UnmountVol MACRO
        DC.W    $A00E\1
        ENDM
_MountVol MACRO
        DC.W    $A00F\1
        ENDM
_Allocate MACRO
        DC.W    $A010\1
        ENDM
_GetEOF MACRO
        DC.W    $A011\1
        ENDM
_SetEOF MACRO
        DC.W    $A012\1
        ENDM
_FlushVol MACRO
        DC.W    $A013\1
        ENDM
_GetVol MACRO
        DC.W    $A014\1
        ENDM
_SetVol MACRO
        DC.W    $A015\1
        ENDM
_FInitQueue MACRO
        DC.W    $A016\1
        ENDM
_Eject MACRO
        DC.W    $A017\1
        ENDM
_GetFPos MACRO
        DC.W    $A018\1
        ENDM
_InitZone MACRO
        DC.W    $A019\1
        ENDM
_SetZone MACRO
        DC.W    $A01B\1
        ENDM
_FreeMem MACRO
        DC.W    $A01C\1
        ENDM
_DisposPtr MACRO
        DC.W    $A01F\1
        ENDM
_SetPtrSize MACRO
        DC.W    $A020\1
        ENDM
_GetPtrSize MACRO
        DC.W    $A021\1
        ENDM
_DisposHandle MACRO
        DC.W    $A023\1
        ENDM
_SetHandleSize MACRO
        DC.W    $A024\1
        ENDM
_GetHandleSize MACRO
        DC.W    $A025\1
        ENDM
_ReallocHandle MACRO
        DC.W    $A027\1
        ENDM
_HLock MACRO
        DC.W    $A029\1
        ENDM
_HUnlock MACRO
        DC.W    $A02A\1
        ENDM
_EmptyHandle MACRO
        DC.W    $A02B\1
        ENDM
_InitApplZone MACRO
        DC.W    $A02C\1
        ENDM
_SetApplLimit MACRO
        DC.W    $A02D\1
        ENDM
_BlockMove MACRO
        DC.W    $A02E\1
        ENDM
_PostEvent MACRO
        DC.W    $A02F\1
        ENDM
_OSEventAvail MACRO
        DC.W    $A030\1
        ENDM
_GetOSEvent MACRO
        DC.W    $A031\1
        ENDM
_FlushEvents MACRO
        DC.W    $A032\1
        ENDM
_VInstall MACRO
        DC.W    $A033\1
        ENDM
_VRemove MACRO
        DC.W    $A034\1
        ENDM
_OffLine MACRO
        DC.W    $A035\1
        ENDM
_MoreMasters MACRO
        DC.W    $A036\1
        ENDM
_WriteParam MACRO
        DC.W    $A038\1
        ENDM
_ReadDateTime MACRO
        DC.W    $A039\1
        ENDM
_SetDateTime MACRO
        DC.W    $A03A\1
        ENDM
_Delay MACRO
        DC.W    $A03B\1
        ENDM
_CmpString MACRO
        DC.W    $A03C\1
        ENDM
_DrvrInstall MACRO
        DC.W    $A03D\1
        ENDM
_DrvrRemove MACRO
        DC.W    $A03E\1
        ENDM
_InitUtil MACRO
        DC.W    $A03F\1
        ENDM
_ResrvMem MACRO
        DC.W    $A040\1
        ENDM
_SetFilLock MACRO
        DC.W    $A041\1
        ENDM
_RstFilLock MACRO
        DC.W    $A042\1
        ENDM
_SetFilType MACRO
        DC.W    $A043\1
        ENDM
_SetFPos MACRO
        DC.W    $A044\1
        ENDM
_FlushFile MACRO
        DC.W    $A045\1
        ENDM
_SetTrapAddress MACRO
        DC.W    $A047\1
        ENDM
_HPurge MACRO
        DC.W    $A049\1
        ENDM
_HNoPurge MACRO
        DC.W    $A04A\1
        ENDM
_SetGrowZone MACRO
        DC.W    $A04B\1
        ENDM
_CompactMem MACRO
        DC.W    $A04C\1
        ENDM
_PurgeMem MACRO
        DC.W    $A04D\1
        ENDM
_AddDrive MACRO
        DC.W    $A04E\1
        ENDM
_RDrvrInstall MACRO
        DC.W    $A04F\1
        ENDM
_RelString MACRO
        DC.W    $A050\1
        ENDM
_ReadXPRam MACRO
        DC.W    $A051\1
        ENDM
_WriteXPRam MACRO
        DC.W    $A052\1
        ENDM
_UprString MACRO
        DC.W    $A054\1
        ENDM
_StripAddress MACRO
        DC.W    $A055\1
        ENDM
_LwrString MACRO
        DC.W    $A056\1
        ENDM
_SetApplBase MACRO
        DC.W    $A057\1
        ENDM
_InsTime MACRO
        DC.W    $A058\1
        ENDM
_RmvTime MACRO
        DC.W    $A059\1
        ENDM
_PrimeTime MACRO
        DC.W    $A05A\1
        ENDM
_PowerOff MACRO
        DC.W    $A05B\1
        ENDM
_MemoryDispatch MACRO
        DC.W    $A05C\1
        ENDM
_SwapMMUMode MACRO
        DC.W    $A05D\1
        ENDM
_NMInstall MACRO
        DC.W    $A05E\1
        ENDM
_NMRemove MACRO
        DC.W    $A05F\1
        ENDM
_FSDispatch MACRO
        DC.W    $A060\1
        ENDM
_MaxBlock MACRO
        DC.W    $A061\1
        ENDM
_MaxApplZone MACRO
        DC.W    $A063\1
        ENDM
_MoveHHi MACRO
        DC.W    $A064\1
        ENDM
_StackSpace MACRO
        DC.W    $A065\1
        ENDM
_HSetRBit MACRO
        DC.W    $A067\1
        ENDM
_HClrRBit MACRO
        DC.W    $A068\1
        ENDM
_HGetState MACRO
        DC.W    $A069\1
        ENDM
_HSetState MACRO
        DC.W    $A06A\1
        ENDM
_InitFS MACRO
        DC.W    $A06C\1
        ENDM
_InitEvents MACRO
        DC.W    $A06D\1
        ENDM
_SlotManager MACRO
        DC.W    $A06E\1
        ENDM
_SlotVInstall MACRO
        DC.W    $A06F\1
        ENDM
_SlotVRemove MACRO
        DC.W    $A070\1
        ENDM
_AttachVBL MACRO
        DC.W    $A071\1
        ENDM
_DoVBLTask MACRO
        DC.W    $A072\1
        ENDM
_SIntInstall MACRO
        DC.W    $A075\1
        ENDM
_SIntRemove MACRO
        DC.W    $A076\1
        ENDM
_CountADBs MACRO
        DC.W    $A077\1
        ENDM
_GetIndADB MACRO
        DC.W    $A078\1
        ENDM
_GetADBInfo MACRO
        DC.W    $A079\1
        ENDM
_SetADBInfo MACRO
        DC.W    $A07A\1
        ENDM
_ADBReInit MACRO
        DC.W    $A07B\1
        ENDM
_ADBOp MACRO
        DC.W    $A07C\1
        ENDM
_GetDefaultStartup MACRO
        DC.W    $A07D\1
        ENDM
_SetDefaultStartup MACRO
        DC.W    $A07E\1
        ENDM
_InternalWait MACRO
        DC.W    $A07F\1
        ENDM
_GetVideoDefault MACRO
        DC.W    $A080\1
        ENDM
_SetVideoDefault MACRO
        DC.W    $A081\1
        ENDM
_DTInstall MACRO
        DC.W    $A082\1
        ENDM
_SetOSDefault MACRO
        DC.W    $A083\1
        ENDM
_GetOSDefault MACRO
        DC.W    $A084\1
        ENDM
_PMgrOp MACRO
        DC.W    $A085\1
        ENDM
_IOPInfoAccess MACRO
        DC.W    $A086\1
        ENDM
_IOPMsgRequest MACRO
        DC.W    $A087\1
        ENDM
_IOPMoveData MACRO
        DC.W    $A088\1
        ENDM
_Sleep MACRO
        DC.W    $A08A\1
        ENDM
_CommToolboxDispatch MACRO
        DC.W    $A08B\1
        ENDM
_DebugUtil MACRO
        DC.W    $A08D\1
        ENDM
_DeferUserFn MACRO
        DC.W    $A08F\1
        ENDM
_SysEnvirons MACRO
        DC.W    $A090\1
        ENDM
_Translate24To32 MACRO
        DC.W    $A091\1
        ENDM
_EgretDispatch MACRO
        DC.W    $A092\1
        ENDM
_PPC MACRO
        DC.W    $A0DD\1
        ENDM
_GetZone MACRO
        DC.W    $A11A\1
        ENDM
_MaxMem MACRO
        DC.W    $A11D\1
        ENDM
_NewPtr MACRO
        DC.W    $A11E\1
        ENDM
_NewHandle MACRO
        DC.W    $A122\1
        ENDM
_HandleZone MACRO
        DC.W    $A126\1
        ENDM
_RecoverHandle MACRO
        DC.W    $A128\1
        ENDM
_PPostEvent MACRO
        DC.W    $A12F\1
        ENDM
_GetTrapAddress MACRO
        DC.W    $A146\1
        ENDM
_PtrZone MACRO
        DC.W    $A148\1
        ENDM
_PurgeSpace MACRO
        DC.W    $A162\1
        ENDM
_NewEmptyHandle MACRO
        DC.W    $A166\1
        ENDM
_Gestalt MACRO
        DC.W    $A1AD\1
        ENDM
_HOpen MACRO
        DC.W    $A200\1
        ENDM
_HGetVInfo MACRO
        DC.W    $A207\1
        ENDM
_HUnmountVol MACRO
        DC.W    $A20E\1
        ENDM
_AllocContig MACRO
        DC.W    $A210\1
        ENDM
_HSetVol MACRO
        DC.W    $A215\1
        ENDM
_SetOSTrapAddress MACRO
        DC.W    $A247\1
        ENDM
_StripText MACRO
        DC.W    $A256\1
        ENDM
_HFSDispatch MACRO
        DC.W    $A260\1
        ENDM
_IdleUpdate MACRO
        DC.W    $A285\1
        ENDM
_SleepQInstall MACRO
        DC.W    $A28A\1
        ENDM
_NewPtrClear MACRO
        DC.W    $A31E\1
        ENDM
_NewHandleClear MACRO
        DC.W    $A322\1
        ENDM
_GetOSTrapAddress MACRO
        DC.W    $A346\1
        ENDM
_NewGestalt MACRO
        DC.W    $A3AD\1
        ENDM
_UpperText MACRO
        DC.W    $A456\1
        ENDM
_InsXTime MACRO
        DC.W    $A458\1
        ENDM
_IdleState MACRO
        DC.W    $A485\1
        ENDM
_SleepQRemove MACRO
        DC.W    $A48A\1
        ENDM
_NewPtrSys MACRO
        DC.W    $A51E\1
        ENDM
_ReplaceGestalt MACRO
        DC.W    $A5AD\1
        ENDM
_StripUpperText MACRO
        DC.W    $A656\1
        ENDM
_SerialPower MACRO
        DC.W    $A685\1
        ENDM
_NewPtrSysClear MACRO
        DC.W    $A71E\1
        ENDM
_GetToolTrapAddress MACRO
        DC.W    $A746\1
        ENDM
_SoundDispatch MACRO
        DC.W    $A800\1
        ENDM
_SndDisposeChannel MACRO
        DC.W    $A801\1
        ENDM
_SndAddModifier MACRO
        DC.W    $A802\1
        ENDM
_SndDoCommand MACRO
        DC.W    $A803\1
        ENDM
_SndDoImmediate MACRO
        DC.W    $A804\1
        ENDM
_SndPlay MACRO
        DC.W    $A805\1
        ENDM
_SndControl MACRO
        DC.W    $A806\1
        ENDM
_SndNewChannel MACRO
        DC.W    $A807\1
        ENDM
_InitProcMenu MACRO
        DC.W    $A808\1
        ENDM
_GetCVariant MACRO
        DC.W    $A809\1
        ENDM
_GetWVariant MACRO
        DC.W    $A80A\1
        ENDM
_PopUpMenuSelect MACRO
        DC.W    $A80B\1
        ENDM
_RGetResource MACRO
        DC.W    $A80C\1
        ENDM
_Count1Resources MACRO
        DC.W    $A80D\1
        ENDM
_Get1IxResource MACRO
        DC.W    $A80E\1
        ENDM
_Get1IxType MACRO
        DC.W    $A80F\1
        ENDM
_Unique1ID MACRO
        DC.W    $A810\1
        ENDM
_TESelView MACRO
        DC.W    $A811\1
        ENDM
_TEPinScroll MACRO
        DC.W    $A812\1
        ENDM
_TEAutoView MACRO
        DC.W    $A813\1
        ENDM
_SetFractEnable MACRO
        DC.W    $A814\1
        ENDM
_SCSIDispatch MACRO
        DC.W    $A815\1
        ENDM
_Pack8 MACRO
        DC.W    $A816\1
        ENDM
_CopyMask MACRO
        DC.W    $A817\1
        ENDM
_FixATan2 MACRO
        DC.W    $A818\1
        ENDM
_XMunger MACRO
        DC.W    $A819\1
        ENDM
_HOpenResFile MACRO
        DC.W    $A81A\1
        ENDM
_HCreateResFile MACRO
        DC.W    $A81B\1
        ENDM
_Count1Types MACRO
        DC.W    $A81C\1
        ENDM
_InvalMenuBar MACRO
        DC.W    $A81D\1
        ENDM
_Get1Resource MACRO
        DC.W    $A81F\1
        ENDM
_Get1NamedResource MACRO
        DC.W    $A820\1
        ENDM
_MaxSizeRsrc MACRO
        DC.W    $A821\1
        ENDM
_ResourceDispatch MACRO
        DC.W    $A822\1
        ENDM
_AliasDispatch MACRO
        DC.W    $A823\1
        ENDM
_InsMenuItem MACRO
        DC.W    $A826\1
        ENDM
_HideDItem MACRO
        DC.W    $A827\1
        ENDM
_ShowDItem MACRO
        DC.W    $A828\1
        ENDM
_LayerDispatch MACRO
        DC.W    $A829\1
        ENDM
_ComponentDispatch MACRO
        DC.W    $A82A\1
        ENDM
_Pack9 MACRO
        DC.W    $A82B\1
        ENDM
_Pack10 MACRO
        DC.W    $A82C\1
        ENDM
_Pack11 MACRO
        DC.W    $A82D\1
        ENDM
_Pack12 MACRO
        DC.W    $A82E\1
        ENDM
_Pack13 MACRO
        DC.W    $A82F\1
        ENDM
_Pack14 MACRO
        DC.W    $A830\1
        ENDM
_Pack15 MACRO
        DC.W    $A831\1
        ENDM
_ScrnBitMap MACRO
        DC.W    $A833\1
        ENDM
_SetFScaleDisable MACRO
        DC.W    $A834\1
        ENDM
_FontMetrics MACRO
        DC.W    $A835\1
        ENDM
_GetMaskTable MACRO
        DC.W    $A836\1
        ENDM
_MeasureText MACRO
        DC.W    $A837\1
        ENDM
_CalcMask MACRO
        DC.W    $A838\1
        ENDM
_SeedFill MACRO
        DC.W    $A839\1
        ENDM
_ZoomWindow MACRO
        DC.W    $A83A\1
        ENDM
_TrackBox MACRO
        DC.W    $A83B\1
        ENDM
_TEGetOffset MACRO
        DC.W    $A83C\1
        ENDM
_TEDispatch MACRO
        DC.W    $A83D\1
        ENDM
_TEStyleNew MACRO
        DC.W    $A83E\1
        ENDM
_Long2Fix MACRO
        DC.W    $A83F\1
        ENDM
_Fix2Long MACRO
        DC.W    $A840\1
        ENDM
_Fix2Frac MACRO
        DC.W    $A841\1
        ENDM
_Frac2Fix MACRO
        DC.W    $A842\1
        ENDM
_Fix2X MACRO
        DC.W    $A843\1
        ENDM
_X2Fix MACRO
        DC.W    $A844\1
        ENDM
_Frac2X MACRO
        DC.W    $A845\1
        ENDM
_X2Frac MACRO
        DC.W    $A846\1
        ENDM
_UserDelay MACRO
        DC.W    $A84C\1
        ENDM
_GetItemCmd MACRO
        DC.W    $A84E\1
        ENDM
_SetItemCmd MACRO
        DC.W    $A84F\1
        ENDM
_InitCursor MACRO
        DC.W    $A850\1
        ENDM
_SetCursor MACRO
        DC.W    $A851\1
        ENDM
_HideCursor MACRO
        DC.W    $A852\1
        ENDM
_ShowCursor MACRO
        DC.W    $A853\1
        ENDM
_FontDispatch MACRO
        DC.W    $A854\1
        ENDM
_ShieldCursor MACRO
        DC.W    $A855\1
        ENDM
_ObscureCursor MACRO
        DC.W    $A856\1
        ENDM
_BitAnd MACRO
        DC.W    $A858\1
        ENDM
_BitXOr MACRO
        DC.W    $A859\1
        ENDM
_BitNot MACRO
        DC.W    $A85A\1
        ENDM
_BitOr MACRO
        DC.W    $A85B\1
        ENDM
_BitShift MACRO
        DC.W    $A85C\1
        ENDM
_BitTst MACRO
        DC.W    $A85D\1
        ENDM
_BitSet MACRO
        DC.W    $A85E\1
        ENDM
_BitClr MACRO
        DC.W    $A85F\1
        ENDM
_WaitNextEvent MACRO
        DC.W    $A860\1
        ENDM
_Random MACRO
        DC.W    $A861\1
        ENDM
_ForeColor MACRO
        DC.W    $A862\1
        ENDM
_BackColor MACRO
        DC.W    $A863\1
        ENDM
_ColorBit MACRO
        DC.W    $A864\1
        ENDM
_GetPixel MACRO
        DC.W    $A865\1
        ENDM
_StuffHex MACRO
        DC.W    $A866\1
        ENDM
_LongMul MACRO
        DC.W    $A867\1
        ENDM
_FixMul MACRO
        DC.W    $A868\1
        ENDM
_FixRatio MACRO
        DC.W    $A869\1
        ENDM
_HiWord MACRO
        DC.W    $A86A\1
        ENDM
_LoWord MACRO
        DC.W    $A86B\1
        ENDM
_FixRound MACRO
        DC.W    $A86C\1
        ENDM
_InitPort MACRO
        DC.W    $A86D\1
        ENDM
_InitGraf MACRO
        DC.W    $A86E\1
        ENDM
_OpenPort MACRO
        DC.W    $A86F\1
        ENDM
_LocalToGlobal MACRO
        DC.W    $A870\1
        ENDM
_GlobalToLocal MACRO
        DC.W    $A871\1
        ENDM
_GrafDevice MACRO
        DC.W    $A872\1
        ENDM
_SetPort MACRO
        DC.W    $A873\1
        ENDM
_GetPort MACRO
        DC.W    $A874\1
        ENDM
_SetPBits MACRO
        DC.W    $A875\1
        ENDM
_PortSize MACRO
        DC.W    $A876\1
        ENDM
_MovePortTo MACRO
        DC.W    $A877\1
        ENDM
_SetOrigin MACRO
        DC.W    $A878\1
        ENDM
_SetClip MACRO
        DC.W    $A879\1
        ENDM
_GetClip MACRO
        DC.W    $A87A\1
        ENDM
_ClipRect MACRO
        DC.W    $A87B\1
        ENDM
_BackPat MACRO
        DC.W    $A87C\1
        ENDM
_ClosePort MACRO
        DC.W    $A87D\1
        ENDM
_AddPt MACRO
        DC.W    $A87E\1
        ENDM
_SubPt MACRO
        DC.W    $A87F\1
        ENDM
_SetPt MACRO
        DC.W    $A880\1
        ENDM
_EqualPt MACRO
        DC.W    $A881\1
        ENDM
_StdText MACRO
        DC.W    $A882\1
        ENDM
_DrawChar MACRO
        DC.W    $A883\1
        ENDM
_DrawString MACRO
        DC.W    $A884\1
        ENDM
_DrawText MACRO
        DC.W    $A885\1
        ENDM
_TextWidth MACRO
        DC.W    $A886\1
        ENDM
_TextFont MACRO
        DC.W    $A887\1
        ENDM
_TextFace MACRO
        DC.W    $A888\1
        ENDM
_TextMode MACRO
        DC.W    $A889\1
        ENDM
_TextSize MACRO
        DC.W    $A88A\1
        ENDM
_GetFontInfo MACRO
        DC.W    $A88B\1
        ENDM
_StringWidth MACRO
        DC.W    $A88C\1
        ENDM
_CharWidth MACRO
        DC.W    $A88D\1
        ENDM
_SpaceExtra MACRO
        DC.W    $A88E\1
        ENDM
_OSDispatch MACRO
        DC.W    $A88F\1
        ENDM
_StdLine MACRO
        DC.W    $A890\1
        ENDM
_LineTo MACRO
        DC.W    $A891\1
        ENDM
_Line MACRO
        DC.W    $A892\1
        ENDM
_MoveTo MACRO
        DC.W    $A893\1
        ENDM
_Move MACRO
        DC.W    $A894\1
        ENDM
_ShutDown MACRO
        DC.W    $A895\1
        ENDM
_HidePen MACRO
        DC.W    $A896\1
        ENDM
_ShowPen MACRO
        DC.W    $A897\1
        ENDM
_GetPenState MACRO
        DC.W    $A898\1
        ENDM
_SetPenState MACRO
        DC.W    $A899\1
        ENDM
_GetPen MACRO
        DC.W    $A89A\1
        ENDM
_PenSize MACRO
        DC.W    $A89B\1
        ENDM
_PenMode MACRO
        DC.W    $A89C\1
        ENDM
_PenPat MACRO
        DC.W    $A89D\1
        ENDM
_PenNormal MACRO
        DC.W    $A89E\1
        ENDM
_Unimplemented MACRO
        DC.W    $A89F\1
        ENDM
_StdRect MACRO
        DC.W    $A8A0\1
        ENDM
_FrameRect MACRO
        DC.W    $A8A1\1
        ENDM
_PaintRect MACRO
        DC.W    $A8A2\1
        ENDM
_EraseRect MACRO
        DC.W    $A8A3\1
        ENDM
_InverRect MACRO
        DC.W    $A8A4\1
        ENDM
_FillRect MACRO
        DC.W    $A8A5\1
        ENDM
_EqualRect MACRO
        DC.W    $A8A6\1
        ENDM
_SetRect MACRO
        DC.W    $A8A7\1
        ENDM
_OffsetRect MACRO
        DC.W    $A8A8\1
        ENDM
_InsetRect MACRO
        DC.W    $A8A9\1
        ENDM
_SectRect MACRO
        DC.W    $A8AA\1
        ENDM
_UnionRect MACRO
        DC.W    $A8AB\1
        ENDM
_Pt2Rect MACRO
        DC.W    $A8AC\1
        ENDM
_PtInRect MACRO
        DC.W    $A8AD\1
        ENDM
_EmptyRect MACRO
        DC.W    $A8AE\1
        ENDM
_StdRRect MACRO
        DC.W    $A8AF\1
        ENDM
_FrameRoundRect MACRO
        DC.W    $A8B0\1
        ENDM
_PaintRoundRect MACRO
        DC.W    $A8B1\1
        ENDM
_EraseRoundRect MACRO
        DC.W    $A8B2\1
        ENDM
_InverRoundRect MACRO
        DC.W    $A8B3\1
        ENDM
_FillRoundRect MACRO
        DC.W    $A8B4\1
        ENDM
_ScriptUtil MACRO
        DC.W    $A8B5\1
        ENDM
_StdOval MACRO
        DC.W    $A8B6\1
        ENDM
_FrameOval MACRO
        DC.W    $A8B7\1
        ENDM
_PaintOval MACRO
        DC.W    $A8B8\1
        ENDM
_EraseOval MACRO
        DC.W    $A8B9\1
        ENDM
_InvertOval MACRO
        DC.W    $A8BA\1
        ENDM
_FillOval MACRO
        DC.W    $A8BB\1
        ENDM
_SlopeFromAngle MACRO
        DC.W    $A8BC\1
        ENDM
_StdArc MACRO
        DC.W    $A8BD\1
        ENDM
_FrameArc MACRO
        DC.W    $A8BE\1
        ENDM
_PaintArc MACRO
        DC.W    $A8BF\1
        ENDM
_EraseArc MACRO
        DC.W    $A8C0\1
        ENDM
_InvertArc MACRO
        DC.W    $A8C1\1
        ENDM
_FillArc MACRO
        DC.W    $A8C2\1
        ENDM
_PtToAngle MACRO
        DC.W    $A8C3\1
        ENDM
_AngleFromSlope MACRO
        DC.W    $A8C4\1
        ENDM
_StdPoly MACRO
        DC.W    $A8C5\1
        ENDM
_FramePoly MACRO
        DC.W    $A8C6\1
        ENDM
_PaintPoly MACRO
        DC.W    $A8C7\1
        ENDM
_ErasePoly MACRO
        DC.W    $A8C8\1
        ENDM
_InvertPoly MACRO
        DC.W    $A8C9\1
        ENDM
_FillPoly MACRO
        DC.W    $A8CA\1
        ENDM
_OpenPoly MACRO
        DC.W    $A8CB\1
        ENDM
_ClosePgon MACRO
        DC.W    $A8CC\1
        ENDM
_KillPoly MACRO
        DC.W    $A8CD\1
        ENDM
_OffsetPoly MACRO
        DC.W    $A8CE\1
        ENDM
_PackBits MACRO
        DC.W    $A8CF\1
        ENDM
_UnpackBits MACRO
        DC.W    $A8D0\1
        ENDM
_StdRgn MACRO
        DC.W    $A8D1\1
        ENDM
_FrameRgn MACRO
        DC.W    $A8D2\1
        ENDM
_PaintRgn MACRO
        DC.W    $A8D3\1
        ENDM
_EraseRgn MACRO
        DC.W    $A8D4\1
        ENDM
_InverRgn MACRO
        DC.W    $A8D5\1
        ENDM
_FillRgn MACRO
        DC.W    $A8D6\1
        ENDM
_BitMapRgn MACRO
        DC.W    $A8D7\1
        ENDM
_NewRgn MACRO
        DC.W    $A8D8\1
        ENDM
_DisposRgn MACRO
        DC.W    $A8D9\1
        ENDM
_OpenRgn MACRO
        DC.W    $A8DA\1
        ENDM
_CloseRgn MACRO
        DC.W    $A8DB\1
        ENDM
_CopyRgn MACRO
        DC.W    $A8DC\1
        ENDM
_SetEmptyRgn MACRO
        DC.W    $A8DD\1
        ENDM
_SetRecRgn MACRO
        DC.W    $A8DE\1
        ENDM
_RectRgn MACRO
        DC.W    $A8DF\1
        ENDM
_OfsetRgn MACRO
        DC.W    $A8E0\1
        ENDM
_InsetRgn MACRO
        DC.W    $A8E1\1
        ENDM
_EmptyRgn MACRO
        DC.W    $A8E2\1
        ENDM
_EqualRgn MACRO
        DC.W    $A8E3\1
        ENDM
_SectRgn MACRO
        DC.W    $A8E4\1
        ENDM
_UnionRgn MACRO
        DC.W    $A8E5\1
        ENDM
_DiffRgn MACRO
        DC.W    $A8E6\1
        ENDM
_XOrRgn MACRO
        DC.W    $A8E7\1
        ENDM
_PtInRgn MACRO
        DC.W    $A8E8\1
        ENDM
_RectInRgn MACRO
        DC.W    $A8E9\1
        ENDM
_SetStdProcs MACRO
        DC.W    $A8EA\1
        ENDM
_StdBits MACRO
        DC.W    $A8EB\1
        ENDM
_CopyBits MACRO
        DC.W    $A8EC\1
        ENDM
_StdTxMeas MACRO
        DC.W    $A8ED\1
        ENDM
_StdGetPic MACRO
        DC.W    $A8EE\1
        ENDM
_ScrollRect MACRO
        DC.W    $A8EF\1
        ENDM
_StdPutPic MACRO
        DC.W    $A8F0\1
        ENDM
_StdComment MACRO
        DC.W    $A8F1\1
        ENDM
_PicComment MACRO
        DC.W    $A8F2\1
        ENDM
_OpenPicture MACRO
        DC.W    $A8F3\1
        ENDM
_ClosePicture MACRO
        DC.W    $A8F4\1
        ENDM
_KillPicture MACRO
        DC.W    $A8F5\1
        ENDM
_DrawPicture MACRO
        DC.W    $A8F6\1
        ENDM
_Layout MACRO
        DC.W    $A8F7\1
        ENDM
_ScalePt MACRO
        DC.W    $A8F8\1
        ENDM
_MapPt MACRO
        DC.W    $A8F9\1
        ENDM
_MapRect MACRO
        DC.W    $A8FA\1
        ENDM
_MapRgn MACRO
        DC.W    $A8FB\1
        ENDM
_MapPoly MACRO
        DC.W    $A8FC\1
        ENDM
_PrGlue MACRO
        DC.W    $A8FD\1
        ENDM
_InitFonts MACRO
        DC.W    $A8FE\1
        ENDM
_GetFName MACRO
        DC.W    $A8FF\1
        ENDM
_GetFNum MACRO
        DC.W    $A900\1
        ENDM
_FMSwapFont MACRO
        DC.W    $A901\1
        ENDM
_RealFont MACRO
        DC.W    $A902\1
        ENDM
_SetFontLock MACRO
        DC.W    $A903\1
        ENDM
_DrawGrowIcon MACRO
        DC.W    $A904\1
        ENDM
_DragGrayRgn MACRO
        DC.W    $A905\1
        ENDM
_NewString MACRO
        DC.W    $A906\1
        ENDM
_SetString MACRO
        DC.W    $A907\1
        ENDM
_ShowHide MACRO
        DC.W    $A908\1
        ENDM
_CalcVis MACRO
        DC.W    $A909\1
        ENDM
_CalcVBehind MACRO
        DC.W    $A90A\1
        ENDM
_ClipAbove MACRO
        DC.W    $A90B\1
        ENDM
_PaintOne MACRO
        DC.W    $A90C\1
        ENDM
_PaintBehind MACRO
        DC.W    $A90D\1
        ENDM
_SaveOld MACRO
        DC.W    $A90E\1
        ENDM
_DrawNew MACRO
        DC.W    $A90F\1
        ENDM
_GetWMgrPort MACRO
        DC.W    $A910\1
        ENDM
_CheckUpDate MACRO
        DC.W    $A911\1
        ENDM
_InitWindows MACRO
        DC.W    $A912\1
        ENDM
_NewWindow MACRO
        DC.W    $A913\1
        ENDM
_DisposWindow MACRO
        DC.W    $A914\1
        ENDM
_ShowWindow MACRO
        DC.W    $A915\1
        ENDM
_HideWindow MACRO
        DC.W    $A916\1
        ENDM
_GetWRefCon MACRO
        DC.W    $A917\1
        ENDM
_SetWRefCon MACRO
        DC.W    $A918\1
        ENDM
_GetWTitle MACRO
        DC.W    $A919\1
        ENDM
_SetWTitle MACRO
        DC.W    $A91A\1
        ENDM
_MoveWindow MACRO
        DC.W    $A91B\1
        ENDM
_HiliteWindow MACRO
        DC.W    $A91C\1
        ENDM
_SizeWindow MACRO
        DC.W    $A91D\1
        ENDM
_TrackGoAway MACRO
        DC.W    $A91E\1
        ENDM
_SelectWindow MACRO
        DC.W    $A91F\1
        ENDM
_BringToFront MACRO
        DC.W    $A920\1
        ENDM
_SendBehind MACRO
        DC.W    $A921\1
        ENDM
_BeginUpDate MACRO
        DC.W    $A922\1
        ENDM
_EndUpDate MACRO
        DC.W    $A923\1
        ENDM
_FrontWindow MACRO
        DC.W    $A924\1
        ENDM
_DragWindow MACRO
        DC.W    $A925\1
        ENDM
_DragTheRgn MACRO
        DC.W    $A926\1
        ENDM
_InvalRgn MACRO
        DC.W    $A927\1
        ENDM
_InvalRect MACRO
        DC.W    $A928\1
        ENDM
_ValidRgn MACRO
        DC.W    $A929\1
        ENDM
_ValidRect MACRO
        DC.W    $A92A\1
        ENDM
_GrowWindow MACRO
        DC.W    $A92B\1
        ENDM
_FindWindow MACRO
        DC.W    $A92C\1
        ENDM
_CloseWindow MACRO
        DC.W    $A92D\1
        ENDM
_SetWindowPic MACRO
        DC.W    $A92E\1
        ENDM
_GetWindowPic MACRO
        DC.W    $A92F\1
        ENDM
_InitMenus MACRO
        DC.W    $A930\1
        ENDM
_NewMenu MACRO
        DC.W    $A931\1
        ENDM
_DisposMenu MACRO
        DC.W    $A932\1
        ENDM
_AppendMenu MACRO
        DC.W    $A933\1
        ENDM
_ClearMenuBar MACRO
        DC.W    $A934\1
        ENDM
_InsertMenu MACRO
        DC.W    $A935\1
        ENDM
_DeleteMenu MACRO
        DC.W    $A936\1
        ENDM
_DrawMenuBar MACRO
        DC.W    $A937\1
        ENDM
_HiliteMenu MACRO
        DC.W    $A938\1
        ENDM
_EnableItem MACRO
        DC.W    $A939\1
        ENDM
_DisableItem MACRO
        DC.W    $A93A\1
        ENDM
_GetMenuBar MACRO
        DC.W    $A93B\1
        ENDM
_SetMenuBar MACRO
        DC.W    $A93C\1
        ENDM
_MenuSelect MACRO
        DC.W    $A93D\1
        ENDM
_MenuKey MACRO
        DC.W    $A93E\1
        ENDM
_GetItmIcon MACRO
        DC.W    $A93F\1
        ENDM
_SetItmIcon MACRO
        DC.W    $A940\1
        ENDM
_GetItmStyle MACRO
        DC.W    $A941\1
        ENDM
_SetItmStyle MACRO
        DC.W    $A942\1
        ENDM
_GetItmMark MACRO
        DC.W    $A943\1
        ENDM
_SetItmMark MACRO
        DC.W    $A944\1
        ENDM
_CheckItem MACRO
        DC.W    $A945\1
        ENDM
_GetItem MACRO
        DC.W    $A946\1
        ENDM
_SetItem MACRO
        DC.W    $A947\1
        ENDM
_CalcMenuSize MACRO
        DC.W    $A948\1
        ENDM
_GetMHandle MACRO
        DC.W    $A949\1
        ENDM
_SetMFlash MACRO
        DC.W    $A94A\1
        ENDM
_PlotIcon MACRO
        DC.W    $A94B\1
        ENDM
_FlashMenuBar MACRO
        DC.W    $A94C\1
        ENDM
_AddResMenu MACRO
        DC.W    $A94D\1
        ENDM
_PinRect MACRO
        DC.W    $A94E\1
        ENDM
_DeltaPoint MACRO
        DC.W    $A94F\1
        ENDM
_CountMItems MACRO
        DC.W    $A950\1
        ENDM
_InsertResMenu MACRO
        DC.W    $A951\1
        ENDM
_DelMenuItem MACRO
        DC.W    $A952\1
        ENDM
_UpdtControl MACRO
        DC.W    $A953\1
        ENDM
_NewControl MACRO
        DC.W    $A954\1
        ENDM
_DisposControl MACRO
        DC.W    $A955\1
        ENDM
_KillControls MACRO
        DC.W    $A956\1
        ENDM
_ShowControl MACRO
        DC.W    $A957\1
        ENDM
_HideControl MACRO
        DC.W    $A958\1
        ENDM
_MoveControl MACRO
        DC.W    $A959\1
        ENDM
_GetCRefCon MACRO
        DC.W    $A95A\1
        ENDM
_SetCRefCon MACRO
        DC.W    $A95B\1
        ENDM
_SizeControl MACRO
        DC.W    $A95C\1
        ENDM
_HiliteControl MACRO
        DC.W    $A95D\1
        ENDM
_GetCTitle MACRO
        DC.W    $A95E\1
        ENDM
_SetCTitle MACRO
        DC.W    $A95F\1
        ENDM
_GetCtlValue MACRO
        DC.W    $A960\1
        ENDM
_GetMinCtl MACRO
        DC.W    $A961\1
        ENDM
_GetMaxCtl MACRO
        DC.W    $A962\1
        ENDM
_SetCtlValue MACRO
        DC.W    $A963\1
        ENDM
_SetMinCtl MACRO
        DC.W    $A964\1
        ENDM
_SetMaxCtl MACRO
        DC.W    $A965\1
        ENDM
_TestControl MACRO
        DC.W    $A966\1
        ENDM
_DragControl MACRO
        DC.W    $A967\1
        ENDM
_TrackControl MACRO
        DC.W    $A968\1
        ENDM
_DrawControls MACRO
        DC.W    $A969\1
        ENDM
_GetCtlAction MACRO
        DC.W    $A96A\1
        ENDM
_SetCtlAction MACRO
        DC.W    $A96B\1
        ENDM
_FindControl MACRO
        DC.W    $A96C\1
        ENDM
_Draw1Control MACRO
        DC.W    $A96D\1
        ENDM
_Dequeue MACRO
        DC.W    $A96E\1
        ENDM
_Enqueue MACRO
        DC.W    $A96F\1
        ENDM
_GetNextEvent MACRO
        DC.W    $A970\1
        ENDM
_EventAvail MACRO
        DC.W    $A971\1
        ENDM
_GetMouse MACRO
        DC.W    $A972\1
        ENDM
_StillDown MACRO
        DC.W    $A973\1
        ENDM
_Button MACRO
        DC.W    $A974\1
        ENDM
_TickCount MACRO
        DC.W    $A975\1
        ENDM
_GetKeys MACRO
        DC.W    $A976\1
        ENDM
_WaitMouseUp MACRO
        DC.W    $A977\1
        ENDM
_UpdtDialog MACRO
        DC.W    $A978\1
        ENDM
_CouldDialog MACRO
        DC.W    $A979\1
        ENDM
_FreeDialog MACRO
        DC.W    $A97A\1
        ENDM
_InitDialogs MACRO
        DC.W    $A97B\1
        ENDM
_GetNewDialog MACRO
        DC.W    $A97C\1
        ENDM
_NewDialog MACRO
        DC.W    $A97D\1
        ENDM
_SelIText MACRO
        DC.W    $A97E\1
        ENDM
_IsDialogEvent MACRO
        DC.W    $A97F\1
        ENDM
_DialogSelect MACRO
        DC.W    $A980\1
        ENDM
_DrawDialog MACRO
        DC.W    $A981\1
        ENDM
_CloseDialog MACRO
        DC.W    $A982\1
        ENDM
_DisposDialog MACRO
        DC.W    $A983\1
        ENDM
_FindDItem MACRO
        DC.W    $A984\1
        ENDM
_Alert MACRO
        DC.W    $A985\1
        ENDM
_StopAlert MACRO
        DC.W    $A986\1
        ENDM
_NoteAlert MACRO
        DC.W    $A987\1
        ENDM
_CautionAlert MACRO
        DC.W    $A988\1
        ENDM
_CouldAlert MACRO
        DC.W    $A989\1
        ENDM
_FreeAlert MACRO
        DC.W    $A98A\1
        ENDM
_ParamText MACRO
        DC.W    $A98B\1
        ENDM
_ErrorSound MACRO
        DC.W    $A98C\1
        ENDM
_GetDItem MACRO
        DC.W    $A98D\1
        ENDM
_SetDItem MACRO
        DC.W    $A98E\1
        ENDM
_SetIText MACRO
        DC.W    $A98F\1
        ENDM
_GetIText MACRO
        DC.W    $A990\1
        ENDM
_ModalDialog MACRO
        DC.W    $A991\1
        ENDM
_DetachResource MACRO
        DC.W    $A992\1
        ENDM
_SetResPurge MACRO
        DC.W    $A993\1
        ENDM
_CurResFile MACRO
        DC.W    $A994\1
        ENDM
_InitResources MACRO
        DC.W    $A995\1
        ENDM
_RsrcZoneInit MACRO
        DC.W    $A996\1
        ENDM
_OpenResFile MACRO
        DC.W    $A997\1
        ENDM
_UseResFile MACRO
        DC.W    $A998\1
        ENDM
_UpdateResFile MACRO
        DC.W    $A999\1
        ENDM
_CloseResFile MACRO
        DC.W    $A99A\1
        ENDM
_SetResLoad MACRO
        DC.W    $A99B\1
        ENDM
_CountResources MACRO
        DC.W    $A99C\1
        ENDM
_GetIndResource MACRO
        DC.W    $A99D\1
        ENDM
_CountTypes MACRO
        DC.W    $A99E\1
        ENDM
_GetIndType MACRO
        DC.W    $A99F\1
        ENDM
_GetResource MACRO
        DC.W    $A9A0\1
        ENDM
_GetNamedResource MACRO
        DC.W    $A9A1\1
        ENDM
_LoadResource MACRO
        DC.W    $A9A2\1
        ENDM
_ReleaseResource MACRO
        DC.W    $A9A3\1
        ENDM
_HomeResFile MACRO
        DC.W    $A9A4\1
        ENDM
_SizeRsrc MACRO
        DC.W    $A9A5\1
        ENDM
_GetResAttrs MACRO
        DC.W    $A9A6\1
        ENDM
_SetResAttrs MACRO
        DC.W    $A9A7\1
        ENDM
_GetResInfo MACRO
        DC.W    $A9A8\1
        ENDM
_SetResInfo MACRO
        DC.W    $A9A9\1
        ENDM
_ChangedResource MACRO
        DC.W    $A9AA\1
        ENDM
_AddResource MACRO
        DC.W    $A9AB\1
        ENDM
_AddReference MACRO
        DC.W    $A9AC\1
        ENDM
_RmveResource MACRO
        DC.W    $A9AD\1
        ENDM
_RmveReference MACRO
        DC.W    $A9AE\1
        ENDM
_ResError MACRO
        DC.W    $A9AF\1
        ENDM
_WriteResource MACRO
        DC.W    $A9B0\1
        ENDM
_CreateResFile MACRO
        DC.W    $A9B1\1
        ENDM
_SystemEvent MACRO
        DC.W    $A9B2\1
        ENDM
_SystemClick MACRO
        DC.W    $A9B3\1
        ENDM
_SystemTask MACRO
        DC.W    $A9B4\1
        ENDM
_SystemMenu MACRO
        DC.W    $A9B5\1
        ENDM
_OpenDeskAcc MACRO
        DC.W    $A9B6\1
        ENDM
_CloseDeskAcc MACRO
        DC.W    $A9B7\1
        ENDM
_GetPattern MACRO
        DC.W    $A9B8\1
        ENDM
_GetCursor MACRO
        DC.W    $A9B9\1
        ENDM
_GetString MACRO
        DC.W    $A9BA\1
        ENDM
_GetIcon MACRO
        DC.W    $A9BB\1
        ENDM
_GetPicture MACRO
        DC.W    $A9BC\1
        ENDM
_GetNewWindow MACRO
        DC.W    $A9BD\1
        ENDM
_GetNewControl MACRO
        DC.W    $A9BE\1
        ENDM
_GetRMenu MACRO
        DC.W    $A9BF\1
        ENDM
_GetNewMBar MACRO
        DC.W    $A9C0\1
        ENDM
_UniqueID MACRO
        DC.W    $A9C1\1
        ENDM
_SysEdit MACRO
        DC.W    $A9C2\1
        ENDM
_KeyTrans MACRO
        DC.W    $A9C3\1
        ENDM
_OpenRFPerm MACRO
        DC.W    $A9C4\1
        ENDM
_RsrcMapEntry MACRO
        DC.W    $A9C5\1
        ENDM
_Secs2Date MACRO
        DC.W    $A9C6\1
        ENDM
_Date2Secs MACRO
        DC.W    $A9C7\1
        ENDM
_SysBeep MACRO
        DC.W    $A9C8\1
        ENDM
_SysError MACRO
        DC.W    $A9C9\1
        ENDM
_PutIcon MACRO
        DC.W    $A9CA\1
        ENDM
_TEGetText MACRO
        DC.W    $A9CB\1
        ENDM
_TEInit MACRO
        DC.W    $A9CC\1
        ENDM
_TEDispose MACRO
        DC.W    $A9CD\1
        ENDM
_TextBox MACRO
        DC.W    $A9CE\1
        ENDM
_TESetText MACRO
        DC.W    $A9CF\1
        ENDM
_TECalText MACRO
        DC.W    $A9D0\1
        ENDM
_TESetSelect MACRO
        DC.W    $A9D1\1
        ENDM
_TENew MACRO
        DC.W    $A9D2\1
        ENDM
_TEUpdate MACRO
        DC.W    $A9D3\1
        ENDM
_TEClick MACRO
        DC.W    $A9D4\1
        ENDM
_TECopy MACRO
        DC.W    $A9D5\1
        ENDM
_TECut MACRO
        DC.W    $A9D6\1
        ENDM
_TEDelete MACRO
        DC.W    $A9D7\1
        ENDM
_TEActivate MACRO
        DC.W    $A9D8\1
        ENDM
_TEDeactivate MACRO
        DC.W    $A9D9\1
        ENDM
_TEIdle MACRO
        DC.W    $A9DA\1
        ENDM
_TEPaste MACRO
        DC.W    $A9DB\1
        ENDM
_TEKey MACRO
        DC.W    $A9DC\1
        ENDM
_TEScroll MACRO
        DC.W    $A9DD\1
        ENDM
_TEInsert MACRO
        DC.W    $A9DE\1
        ENDM
_TESetJust MACRO
        DC.W    $A9DF\1
        ENDM
_Munger MACRO
        DC.W    $A9E0\1
        ENDM
_HandToHand MACRO
        DC.W    $A9E1\1
        ENDM
_PtrToXHand MACRO
        DC.W    $A9E2\1
        ENDM
_PtrToHand MACRO
        DC.W    $A9E3\1
        ENDM
_HandAndHand MACRO
        DC.W    $A9E4\1
        ENDM
_InitPack MACRO
        DC.W    $A9E5\1
        ENDM
_InitAllPacks MACRO
        DC.W    $A9E6\1
        ENDM
_Pack0 MACRO
        DC.W    $A9E7\1
        ENDM
_Pack1 MACRO
        DC.W    $A9E8\1
        ENDM
_Pack2 MACRO
        DC.W    $A9E9\1
        ENDM
_Pack3 MACRO
        DC.W    $A9EA\1
        ENDM
_FP68K MACRO
        DC.W    $A9EB\1
        ENDM
_Elems68K MACRO
        DC.W    $A9EC\1
        ENDM
_Pack6 MACRO
        DC.W    $A9ED\1
        ENDM
_DECSTR68K MACRO
        DC.W    $A9EE\1
        ENDM
_PtrAndHand MACRO
        DC.W    $A9EF\1
        ENDM
_LoadSeg MACRO
        DC.W    $A9F0\1
        ENDM
_UnLoadSeg MACRO
        DC.W    $A9F1\1
        ENDM
_Launch MACRO
        DC.W    $A9F2\1
        ENDM
_Chain MACRO
        DC.W    $A9F3\1
        ENDM
_ExitToShell MACRO
        DC.W    $A9F4\1
        ENDM
_GetAppParms MACRO
        DC.W    $A9F5\1
        ENDM
_GetResFileAttrs MACRO
        DC.W    $A9F6\1
        ENDM
_SetResFileAttrs MACRO
        DC.W    $A9F7\1
        ENDM
_MethodDispatch MACRO
        DC.W    $A9F8\1
        ENDM
_InfoScrap MACRO
        DC.W    $A9F9\1
        ENDM
_UnlodeScrap MACRO
        DC.W    $A9FA\1
        ENDM
_LodeScrap MACRO
        DC.W    $A9FB\1
        ENDM
_ZeroScrap MACRO
        DC.W    $A9FC\1
        ENDM
_GetScrap MACRO
        DC.W    $A9FD\1
        ENDM
_PutScrap MACRO
        DC.W    $A9FE\1
        ENDM
_Debugger MACRO
        DC.W    $A9FF\1
        ENDM
_OpenCPort MACRO
        DC.W    $AA00\1
        ENDM
_InitCPort MACRO
        DC.W    $AA01\1
        ENDM
_NewPixMap MACRO
        DC.W    $AA03\1
        ENDM
_DisposPixMap MACRO
        DC.W    $AA04\1
        ENDM
_CopyPixMap MACRO
        DC.W    $AA05\1
        ENDM
_SetPortPix MACRO
        DC.W    $AA06\1
        ENDM
_NewPixPat MACRO
        DC.W    $AA07\1
        ENDM
_DisposPixPat MACRO
        DC.W    $AA08\1
        ENDM
_CopyPixPat MACRO
        DC.W    $AA09\1
        ENDM
_PenPixPat MACRO
        DC.W    $AA0A\1
        ENDM
_BackPixPat MACRO
        DC.W    $AA0B\1
        ENDM
_GetPixPat MACRO
        DC.W    $AA0C\1
        ENDM
_MakeRGBPat MACRO
        DC.W    $AA0D\1
        ENDM
_FillCRect MACRO
        DC.W    $AA0E\1
        ENDM
_FillCOval MACRO
        DC.W    $AA0F\1
        ENDM
_FillCRoundRect MACRO
        DC.W    $AA10\1
        ENDM
_FillCArc MACRO
        DC.W    $AA11\1
        ENDM
_FillCRgn MACRO
        DC.W    $AA12\1
        ENDM
_FillCPoly MACRO
        DC.W    $AA13\1
        ENDM
_RGBForeColor MACRO
        DC.W    $AA14\1
        ENDM
_RGBBackColor MACRO
        DC.W    $AA15\1
        ENDM
_SetCPixel MACRO
        DC.W    $AA16\1
        ENDM
_GetCPixel MACRO
        DC.W    $AA17\1
        ENDM
_GetCTable MACRO
        DC.W    $AA18\1
        ENDM
_GetForeColor MACRO
        DC.W    $AA19\1
        ENDM
_GetBackColor MACRO
        DC.W    $AA1A\1
        ENDM
_GetCCursor MACRO
        DC.W    $AA1B\1
        ENDM
_SetCCursor MACRO
        DC.W    $AA1C\1
        ENDM
_AllocCursor MACRO
        DC.W    $AA1D\1
        ENDM
_GetCIcon MACRO
        DC.W    $AA1E\1
        ENDM
_PlotCIcon MACRO
        DC.W    $AA1F\1
        ENDM
_OpenCPicture MACRO
        DC.W    $AA20\1
        ENDM
_OpColor MACRO
        DC.W    $AA21\1
        ENDM
_HiliteColor MACRO
        DC.W    $AA22\1
        ENDM
_CharExtra MACRO
        DC.W    $AA23\1
        ENDM
_DisposCTable MACRO
        DC.W    $AA24\1
        ENDM
_DisposCIcon MACRO
        DC.W    $AA25\1
        ENDM
_DisposCCursor MACRO
        DC.W    $AA26\1
        ENDM
_GetMaxDevice MACRO
        DC.W    $AA27\1
        ENDM
_GetCTSeed MACRO
        DC.W    $AA28\1
        ENDM
_GetDeviceList MACRO
        DC.W    $AA29\1
        ENDM
_GetMainDevice MACRO
        DC.W    $AA2A\1
        ENDM
_GetNextDevice MACRO
        DC.W    $AA2B\1
        ENDM
_TestDeviceAttribute MACRO
        DC.W    $AA2C\1
        ENDM
_SetDeviceAttribute MACRO
        DC.W    $AA2D\1
        ENDM
_InitGDevice MACRO
        DC.W    $AA2E\1
        ENDM
_NewGDevice MACRO
        DC.W    $AA2F\1
        ENDM
_DisposGDevice MACRO
        DC.W    $AA30\1
        ENDM
_SetGDevice MACRO
        DC.W    $AA31\1
        ENDM
_GetGDevice MACRO
        DC.W    $AA32\1
        ENDM
_Color2Index MACRO
        DC.W    $AA33\1
        ENDM
_Index2Color MACRO
        DC.W    $AA34\1
        ENDM
_InvertColor MACRO
        DC.W    $AA35\1
        ENDM
_RealColor MACRO
        DC.W    $AA36\1
        ENDM
_GetSubTable MACRO
        DC.W    $AA37\1
        ENDM
_UpdatePixMap MACRO
        DC.W    $AA38\1
        ENDM
_MakeITable MACRO
        DC.W    $AA39\1
        ENDM
_AddSearch MACRO
        DC.W    $AA3A\1
        ENDM
_AddComp MACRO
        DC.W    $AA3B\1
        ENDM
_SetClientID MACRO
        DC.W    $AA3C\1
        ENDM
_ProtectEntry MACRO
        DC.W    $AA3D\1
        ENDM
_ReserveEntry MACRO
        DC.W    $AA3E\1
        ENDM
_SetEntries MACRO
        DC.W    $AA3F\1
        ENDM
_QDError MACRO
        DC.W    $AA40\1
        ENDM
_SetWinColor MACRO
        DC.W    $AA41\1
        ENDM
_GetAuxWin MACRO
        DC.W    $AA42\1
        ENDM
_SetCtlColor MACRO
        DC.W    $AA43\1
        ENDM
_GetAuxCtl MACRO
        DC.W    $AA44\1
        ENDM
_NewCWindow MACRO
        DC.W    $AA45\1
        ENDM
_GetNewCWindow MACRO
        DC.W    $AA46\1
        ENDM
_SetDeskCPat MACRO
        DC.W    $AA47\1
        ENDM
_GetCWMgrPort MACRO
        DC.W    $AA48\1
        ENDM
_SaveEntries MACRO
        DC.W    $AA49\1
        ENDM
_RestoreEntries MACRO
        DC.W    $AA4A\1
        ENDM
_NewCDialog MACRO
        DC.W    $AA4B\1
        ENDM
_DelSearch MACRO
        DC.W    $AA4C\1
        ENDM
_DelComp MACRO
        DC.W    $AA4D\1
        ENDM
_SetStdCProcs MACRO
        DC.W    $AA4E\1
        ENDM
_CalcCMask MACRO
        DC.W    $AA4F\1
        ENDM
_SeedCFill MACRO
        DC.W    $AA50\1
        ENDM
_CopyDeepMask MACRO
        DC.W    $AA51\1
        ENDM
_HighLevelFSDispatch MACRO
        DC.W    $AA52\1
        ENDM
_DelMCEntries MACRO
        DC.W    $AA60\1
        ENDM
_GetMCInfo MACRO
        DC.W    $AA61\1
        ENDM
_SetMCInfo MACRO
        DC.W    $AA62\1
        ENDM
_DispMCInfo MACRO
        DC.W    $AA63\1
        ENDM
_GetMCEntry MACRO
        DC.W    $AA64\1
        ENDM
_SetMCEntries MACRO
        DC.W    $AA65\1
        ENDM
_MenuChoice MACRO
        DC.W    $AA66\1
        ENDM
_ModalDialogMenuSetup MACRO
        DC.W    $AA67\1
        ENDM
_DialogDispatch MACRO
        DC.W    $AA68\1
        ENDM
_InitPalettes MACRO
        DC.W    $AA90\1
        ENDM
_NewPalette MACRO
        DC.W    $AA91\1
        ENDM
_GetNewPalette MACRO
        DC.W    $AA92\1
        ENDM
_DisposePalette MACRO
        DC.W    $AA93\1
        ENDM
_ActivatePalette MACRO
        DC.W    $AA94\1
        ENDM
_SetPalette MACRO
        DC.W    $AA95\1
        ENDM
_GetPalette MACRO
        DC.W    $AA96\1
        ENDM
_PmForeColor MACRO
        DC.W    $AA97\1
        ENDM
_PmBackColor MACRO
        DC.W    $AA98\1
        ENDM
_AnimateEntry MACRO
        DC.W    $AA99\1
        ENDM
_AnimatePalette MACRO
        DC.W    $AA9A\1
        ENDM
_GetEntryColor MACRO
        DC.W    $AA9B\1
        ENDM
_SetEntryColor MACRO
        DC.W    $AA9C\1
        ENDM
_GetEntryUsage MACRO
        DC.W    $AA9D\1
        ENDM
_SetEntryUsage MACRO
        DC.W    $AA9E\1
        ENDM
_CTab2Palette MACRO
        DC.W    $AA9F\1
        ENDM
_Palette2CTab MACRO
        DC.W    $AAA0\1
        ENDM
_CopyPalette MACRO
        DC.W    $AAA1\1
        ENDM
_PaletteDispatch MACRO
        DC.W    $AAA2\1
        ENDM
_QDExtensions MACRO
        DC.W    $AB1D\1
        ENDM
_IconDispatch MACRO
        DC.W    $ABC9\1
        ENDM
_DeviceLoop MACRO
        DC.W    $ABCA\1
        ENDM
_StdOpcodeProc MACRO
        DC.W    $ABF8\1
        ENDM
_DebugStr MACRO
        DC.W    $ABFF\1
        ENDM
_SaveRestoreBits MACRO
        DC.W    $A81E\1
        ENDM
_MenuDispatch MACRO
        DC.W    $A825\1
        ENDM
_FracCos MACRO
        DC.W    $A847\1
        ENDM
_FracSin MACRO
        DC.W    $A848\1
        ENDM
_FracSqrt MACRO
        DC.W    $A849\1
        ENDM
_FracMul MACRO
        DC.W    $A84A\1
        ENDM
_FracDiv MACRO
        DC.W    $A84B\1
        ENDM
_FixDiv MACRO
        DC.W    $A84D\1
        ENDM
_TestManager MACRO
        DC.W    $A06B\1
        ENDM
_SndAppDead MACRO
        DC.W    $A0B8\1
        ENDM
_CacheFlush MACRO
        DC.W    $A0BD\1
        ENDM
