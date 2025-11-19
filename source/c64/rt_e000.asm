
;///////////////////////////////////////////////////////////////////////////////////
; Second code section $E000->
;///////////////////////////////////////////////////////////////////////////////////

_EXTRACODE_
!pseudopc $E000{
EXTRACODE:

;!src "c64/rt_com_rs232.asm"
!src "c64/rt_com_userport.asm"
!src "c64/rt_com_ml_up.asm"
!src "c64/rt_com_ml_iec.asm"
!src "c64/rt_audio.asm"
!src "c64/rt_graphics.asm"

EXTRAEND
}
_EXTRAEND_
