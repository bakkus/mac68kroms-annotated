; ROMANTABLE.s
; The vectors of the ScriptRecord for Roman
; $01B5FE-$01B60E
;
; The start of SMGRINITIALIZE.s also tells about this file.

ROMANTABLE:
        ; The vectors of the ScriptRecord for Roman. The vector for the print action is the RTS at
        ; ROMANPRINT.
         DC.W      scriptPrint,0
         DC.W      scriptTrap,ROMANSCRIPT-ROMANPRINT
         DC.W      scriptName,ROMANNAME-ROMANPRINT
         DC.L      0                            ; the end
