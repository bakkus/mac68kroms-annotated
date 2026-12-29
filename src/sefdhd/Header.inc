; The values in the ROM header (MYROM.s) that are not the same in the SE, the SE FDHD and the Classic.
romCheckSum             EQU     $B306E171 ; the sum of the 16-bit words from $000004 to $03FFFE (our name)
romWord14               EQU     0         ; the word at $000014 (our name)
romSumEven              EQU     $00B247B1 ; the sum of all bytes at even addresses (our name)
romSumOdd               EQU     $00BE73A8 ; the sum of all bytes at odd addresses (our name)
