; Fields of SonyVars that are 6 bytes further than in the first SE, because drvTblPtr, isSWIM and mfmMode are before them.
stsRtnAddr              EQU     $1D2      ; SonyEqu.a:396  SonyVars, HD20: the routine to call after a status command
dcdCmd                  EQU     $1D6      ; SonyEqu.a:397  SonyVars, HD20: the command, then the response = command + $80
seqNum                  EQU     $1D7      ; SonyEqu.a:399  SonyVars, HD20: number of blocks that are not complete, as a sequence number
dcdStatus               EQU     $1D8      ; SonyVars, HD20: first block in a command, 4 status bytes in a reply (startBlock and status, SonyEqu.a:400) (our name)
tagBytes                EQU     $1DC      ; SonyEqu.a:404  SonyVars, HD20: 20 bytes of file tags, or the start of the drive status
devBlks                 EQU     $1E0      ; SonyEqu.a:408  SonyVars, HD20: drive status: properties in the first byte, then the size in blocks
bufSize                 EQU     $1F0      ; SonyEqu.a:412  SonyVars, HD20: number of data bytes in a packet
lastStatus              EQU     $1F4      ; SonyEqu.a:413  SonyVars, HD20: the last error, code in the first byte
lastResult              EQU     $1F8      ; SonyEqu.a:414  SonyVars, HD20: type of the last error, nonZerStat or comErr
dcdFlags                EQU     $1F9      ; SonyEqu.a:415  SonyVars, HD20: not 0 = the driver did a reset of the HD20 for this request, or a new try
chkTime                 EQU     $1FA      ; SonyEqu.a:416  SonyVars, HD20: time between 2 tests for a reply, in 0.1 ms
maxTime                 EQU     $1FC      ; SonyEqu.a:417  SonyVars, HD20: how many times to look
stsBuffer               EQU     $1FE      ; SonyEqu.a:418  SonyVars: 332 bytes for the status of the hard disk
devIcon                 EQU     $22A      ; SonyEqu.a:420  SonyVars: the icon in that status
sonyVarsSize            EQU     $34A      ; size of SonyVars in this ROM (DiskVarLth of Apple, with 3 floppy drives and the DCD variables) (our name)
