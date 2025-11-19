;////////////////////////////////////////////////////////////////////////////////////////////
; BBS PETSCII compatible terminal, RS232 with tcpser/BBSServer or wifi with zimodem firmware
; Supports TURBO56K v0.7 protocol at 57600 bps, using TX, RX and RTS
;////////////////////////////////////////////////////////////////////////////////////////////
; 
; Versions / corrections
; ========================
; 02-02-2020	First version
; 12-02-2021	ACIA & 56K Userport source codes unified
; 16-08-2021	Version 0.13 Released
; 25-08-2021	Started translation of all code comments to English
; 29-08-2021	Comment translation complete, fixed visual bug on split screen
; 01-09-2021	More robust exit to BASIC. Now gives compile error if _HARDTYPE_ is set
;				wrong - Exomize with SFX BASIC option.
; 03-10-2021	Split screen visual bug gone for good now(?), disabled interrupts on
;				command $A2, prevents crash if ie reconnecting to bbs with split screen
;				active.
; 04-10-2021	Command $A3 implemented, CmdParTable slightly reworked
; 20-12-2021	Command $85 implemented
; 11-04-2022	Fixed text output bug when the C64 has an old Kernal revision, Turbo56K
;				version changed to 0.6
; 12-04-2022	Command $85 tested working, further tests to find improved register write
;				sequences for specific SID play routines are needed.
;				Intro screen exits after ~2seconds.
;				Full digi-boost for 8580
;========================================================================================

!ifndef _INTRO_{
    _INTRO_ = 1 		;Compile with intro screen
}


!ifndef _HARDTYPE_{
    _HARDTYPE_ = 56     ;Hardware type to compile for:
                        ; 3348 = Meatloaf Userport
                        ; 3347 = Meatloaf IEC
                        ; 1541 = Ultimate Swiftlink
                        ; 232 = Turbo232
                        ; 38  = Swiftlink
                        ; 56 = Userport 56K
}

!if _HARDTYPE_ != 56 {
    !if _HARDTYPE_ != 232 {
        !if _HARDTYPE_ != 38 {
            !if _HARDTYPE_ != 1541 {
                !if _HARDTYPE_ != 3347 {
                    !if _HARDTYPE_ != 3348 {
                        !serious "UNKNOWN HARDWARE TYPE"
                    }
                }
            }
        }
    }

}



;	_SYNTH_		= 1		; Uncomment to add speech synth (Microsint) hard support

; Variables
!addr {
    TXBYTE		= $C003	; Byte to be transmitted
    RXBYTE		= $C004	; Last received byte
    CMDFlags	= $C005	; Command flags
                        ; Bit 7 (N): 1 = Last received byte is CMDON ($ff); 0 = Normal operation
                        ; Bit 6 (V): 1 = Receive N bytes as parameters and wait for the command to complete; 0 = Normal operation
                        ; Bits 3-0: Parameter counter for bit-6
    TEMPCNT1	= $C006	; Temporal counter 1
    BYTECNT		= $61	;$C007	; 16-bit block transfer remaining bytes to receive counter
                        ; --$C008
    BORDERCLR	= $C009	; Current screen border color backup
    FLAGS1		= $C00A	; Status flags
                        ; Bit 7 (N): 1 = Command mode; 0 = Normal mode
                        ; Bit 6 (V): 1 = Last byte should be redirected to the voice synth; 0 = Last byte is meant for the terminal
                        ; Bit 5	   : -----
                        ; Bit 4	   : 1 = Split screen enabled
                        ; Bit 3    : 1 = Cursor blink enabled; 0 = Cursor blink disabled
                        ; Bit 2    : 1 = Microsint enabled; 0 = Microsint disabled / not found 
                        ; Bit 1    : 1 = Terminal is starting up; 0 = Normal operation
                        ; Bit 0    : 1 = RUN/STOP pressed, returning to BASIC
    SPBUFFERCNT = $C00B	; Voice buffer byte counter
    PRBUFFERCNT = $C00C	; Print buffer byte counter
    STREAMFLAG	= $C00D	; SID streaming state flag 
    ; -----
    SPINDEXOUT	= $C00E	; Index to the voice buffer byte to send next
    SPINDEXIN	= $C00F	; Index to the first free byte in the voice buffer
    ; ------
    PRINDEXOUT	= $C010	; Index to the print buffer byte to output next
    PRINDEXIN	= $C011	; Index to the first free byte in the print buffer
    ; ------
    RXINDEXOUT	= $C012	; |UNUSED| Index to the reception buffer byte to process next
    RXINDEXIN	= $C013	; |UNUSED| Index to the first free byte in the reception buffer
    ; ------
    SPBYTE		= $C014	; Byte to be sent to the voice synth
    ; ------
    PRBYTE		= $C015	; |UNUSED| Byte to be printed on screen
    ; ------
    TIMER1		= $C016	; Timer decremented on each interrupt call
    CRSRTIMER	= $C017	; Cursor blink timer, decremented on each interrupt call
    PRSPEED		= $C018	; Text print delay (0:no delay)
    CRSRCHAR	= $C019	; Character currently under the cursor
    STREAMBM	= $C01A	; 4 bytes containing a bitmap of used SID registers used in the current frame (streaming)
                        ; -- $C01B
                        ; -- $C01C
                        ; -- $C01D
    STREAMCNT	= $C01E	; Size of the SID streaming packet received
    CRSRCOLOR   = $C01F ; Color of the character under the cursor
    SNDSTATUS	= $C020	; Key beep status:
                        ; 0 = Normal
                        ; 1 = Mute
                        ; 128 = Newlines only
    WTOP		= $C021	; Text window top limit
    WBOTTOM		= $C022 ; Text window bottom limit
    TEMPCNT2	= $C023	; Temporal counter 2
    BLOCKPTR	= $C024	; Memory pointer for the block transfer command
                        ; $C025
    SPLITRST	= $C026	; Split creen raster line
    VERSION		= $C027	; 6 byte buffer for the voice synth version ($C027-$C02C)

; Constants

    SIDREG = $D400			; SID Base
    VICREG = $D000			; VIC II Base
    PLOT   = $FFF0			; PLOT Kernal routine
    CHROUT = $FFD2			; CHROUT Kernal routine
    STROUT = $AB1E			; STROUT BASIC ROM routine
    COLORMEM = $D800		; Color RAM
    BUFFER = $0801			; Dummy constant for self-modifying code
    CURRLINEPTR = $D1		; Current screen line pointer (zero page)
    CURRCOLUMN = $D3		; Current screen column (zero page)
    CURRLINE = $D6		    ; Current screen line (zero page)
    PrBuffer = ENDOFCODE	; Print buffer address
    SpBuffer = PrBuffer+256	; Speach buffer address
    T232BASE = $DE00		; Turbo232 base
    T232DATA = T232BASE+0	; Turbo232 data register
    T232STATUS = T232BASE+1	; Turbo232 status register
    T232COMMAND = T232BASE+2; Turbo232 command register
    T232CONTROL = T232BASE+3; Turbo232 control register
    T232ENSPEED = T232BASE+7; Turbo232 high speed register

; Buffers
    SIDREGS = $02A7			; SID streaming register buffer 

;---- Drawing Variables
    XPOS	= $2AD	; Current X coordinate (16)
    YPOS	= $2AF	; Current Y coordinate (16)
    XDES	= $2B1	; Destination X coordinate (16)
    YDES	= $2B3	; Destination Y coordinate (16)
    BMPTR	= $8C	; Pointer to current bitmap cell
    CCOL	= $9E	; Current selected color pen
}
    MAXCMD = $B7			; Highest command implemented


; Output file names
!ifndef _MAKE_{
!if _HARDTYPE_ = 232 {
    !to "rt_232_v0.21.prg", cbm
    !sl "labels_232.txt"
}
!if _HARDTYPE_ = 38 {
    !to "rt_sl_v0.21.prg", cbm
    !sl "labels_sl.txt"
}
!if _HARDTYPE_ = 1541 {
    !to "rt_ulti_v0.21.prg", cbm
    !sl "labels_ulti.txt"
}
!if _HARDTYPE_ = 56 {
    !to "rt_u_v0.21.prg", cbm
    !sl "labels_u.txt"
}
}

;!if _HARDTYPE_ = 232 {
;    !sl "labels_232.txt"
;}
;!if _HARDTYPE_ = 38 {
;    !sl "labels_sl.txt"
;}
;!if _HARDTYPE_ = 1541 {
;    !sl "labels_ulti.txt"
;}
;!if _HARDTYPE_ = 56 {
;    !sl "labels_u.txt"
;}

!src "c64/rt_macros.asm"

* = $0801

;2021 SYS 2062
!byte	$0c, $08, $e5, $07, $9e, $20, $32, $30, $36, $32, $00, $00, $00

_START

!src "c64/rt_intro.asm"
!src "c64/rt_utils.asm"

device:		!byte $08
cmd:		!text "UI",$0d          ; command string
cmd_end:
match		!byte $ff               ; string matched $00 or not $ff

result:		!fill $40, $00          ; Drive response tmp string
DRVlst:		!fill $08, $ff          ; Available Drive list ($FF = not found)

; Expected ID substrings
IDMEATLOAF:	!text "MEATLOAF",$00	; #ID 10
ID1541:		!text "1541",$00		; #ID 9
ID1570:		!text "1570",$00		; #ID 8
ID1571:		!text "1571",$00		; #ID 7
ID1581:		!text "1581",$00		; #ID 6
IDCMDFD:	!text "CMD FD",$00		; #ID 5
IDSD2IEC:	!text "SD2IEC",$00		; #ID 4
IDULTI:		!text "ULTIMATE",$00	; #ID 3
IDVICEFS:	!text "VICE",$00		; #ID 2
IDVICE:		!text "VIRTUAL",$00		; #ID 1
IDPI1541:	!text "PI1541",$00		; #ID 0

IDQTY = 11-1

IDptr: !word IDPI1541,IDVICE,IDVICEFS,IDULTI, IDSD2IEC, IDCMDFD, ID1581, ID1571, ID1570, ID1541, IDMEATLOAF
IDtmp: !byte IDQTY


;Intro screen
!if _INTRO_ > 0 {
!src "intro_sc.asm"
; Uncomment the next lines for auto update version number on the intro screen
;_tmp = *	; save PC
;* = screen_001+2+(22*40)+24	; Line 22, column 24
;+_Version_	; Overwrite version string in Intro Screen -- Triggers Warning!
;* = _tmp	; recover PC
}

_DATA1					; Memory move parameters

!word	ENDOFCODE, _ENDOFCODE_
!byte	$00, $00, $00
!word	_CODESTART_

!word	EXTRAEND, _EXTRAEND_
!byte	$00, $00, $00
!word	_EXTRACODE_

!word	ENDSHADOW, _ENDSHADOW_
!byte	$00, $00, $00
!word	_SHADOWCODE_

!src "c64/rt_c000.asm"
!src "c64/rt_d000.asm"
!src "c64/rt_0b00.asm"
!src "c64/rt_preferences.asm"
!src "c64/rt_e000.asm"
!src "c64/rt_pal.asm"

!src "c64/rt_setup.asm"
