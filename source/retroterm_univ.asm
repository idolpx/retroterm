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
                        ; 1541 = Ultimate Swiftlink
                        ; 232 = Turbo232
                        ; 38  = Swiftlink
                        ; 56 = Userport 56K
}

!if _HARDTYPE_ != 56 {
    !if _HARDTYPE_ != 232 {
        !if _HARDTYPE_ != 38 {
            !if _HARDTYPE_ != 1541{
                !serious "UNKNOWN HARDWARE TYPE"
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


* = $0801

;///// Macros /////

a = 0
x = 1
y = 2

!macro DisKernal .r{	; Disable Kernal (X)
    !if .r = a{
        LDA #$35
        STA $01
    }
    !if .r = x{
        LDX #$35
        STX $01
    }
    !if .r = y{
        LDY #$35
        STY $01
    }
}

!macro DisRoms .r{	; Disable all ROMs (A)
    !if .r = a{
        LDA #$34
        STA $01
    }
    !if .r = x{
        LDX #$34
        STX $01
    }
    !if .r = y{
        LDY #$34
        STY $01
    }
}

!macro EnKernal .r{	; Enable Kernal (A)
    !if .r = a{
        LDA #$37
        STA $01
    }
    !if .r = x{
        LDX #$37
        STX $01
    }
    !if .r = y{
        LDY #$37
        STY $01
    }
}

!macro SetCursor .col, .row {
    CLC
    LDY #.col
    LDX #.row
    JSR PLOT
}

; .Y contains number of characters printed on exit
!macro StringOut .addr {
    LDA #<.addr
    LDY #>.addr
    JSR STROUT
}

!macro _Version_{	; Insert version number string
    !src "version.asm"
}

;2021 SYS 2062
!byte	$0c, $08, $e5, $07, $9e, $20, $32, $30, $36, $32, $00, $00, $00

_START

!src "rt_intro.asm"


; Copy ROM mem move to RAM below
        LDX #$3B
-       LDA $A3BF,X
        STA $A3BF,X
        DEX
        BPL -

; Use ROM mem move
; First loop:	move second section to $E000-
; Second loop:	move first section to $C000-

        SEI
        +DisRoms a

        LDX #$1A
.c0		LDY #$08		;<-
.c2		LDA _DATA1,X	;<-
        ;BEQ .c1
        STA $0058,Y
.c1		DEX				;<-
        DEY
        BPL .c2
        TXA
        PHA
        TYA
        PHA
        JSR $A3BF		; >>Open space in memory
        PLA
        TAY
        PLA
        TAX
        BPL .c0
        +EnKernal a
        CLI
!if _HARDTYPE_ = 56{
        JSR udetect
}
        JSR DrvDetect
        LDA #$00
        STA $0801
        STA $0802
        JSR earlysetup
        JMP CODESTART

!if _HARDTYPE_ = 56{
; Detect C64 model
udetect:
    SEI
    LDA #$FE
    AND $DC0E
    STA $DC0E
    LDA #$38
    STA $DC04
    LDA #$4F
    STA $DC05
    LDA $0314
    STA TIRQ
    LDA #<MIRQ
    STA $0314
    LDA $0315
    STA TIRQ+1
    LDA #>MIRQ
    STA $0315
;Wait for raster line zero
.z1	LDA $D012
    BNE .z1
    LDA $D011
    AND #$80
    BNE .z1
    STA Flg		;Clear test flag
    INC $DC0E	;Start timer
    CLI
.f1	LDY Flg
    BEQ .f1		;Wait for test flag
    LDA Ras
.s1	CMP #$0B	;PAL-B/G?
    BNE .n0
    ;yes, copy PAL-B TurboRX routine
    ;INC $D020
    ;LDX #$08

--	LDY #$08		;<-
-	LDA _DATA2,Y	;<-
    BEQ +
    STA $0058,Y
+	;DEX				;<-
    DEY
    BPL -
    ;TXA
    ;PHA
    JSR $A3BF		; >>Open space in memory
    ;PLA
    ;TAX
    ;BPL --
;
.n0	SEI
    LDA TIRQ	;Back to normal
    STA $0314
    LDA TIRQ+1
    STA $0315
    LDA #$FE
    AND $DC0E
    STA $DC0E
    LDA $02A6
    BEQ .n1
    LDA #$25
    STA $DC04
    LDA #$40
    BNE .n2
.n1	LDA #$95
    STA $DC04
    LDA #$42
.n2	STA $DC05
    INC $DC0E
    CLI
    RTS

MIRQ
    LDA $DC0D
    CMP #$81
    BNE .p1
    LDX Flg
    BNE .p1
    INC Flg
    LDA $D012
    STA Ras
    ;INC V_BORDER
.p1	JMP $ea81

TIRQ	!byte 00,00
Flg	!byte 00
Ras	!byte 00	;PALG 11 NTSC 50 NTSCold 56 PALN 1

_DATA2		;Memory move parameters
!word	PALEND, _PALEND_
!byte	$00, $00, $00
!word	_PALSTART_
}
DELAYTIME !byte 00

;Detect present drives for devices 8-15
DrvDetect:
--      JSR chdrive
        LDA result
        BEQ ++            ; Not found? continue with next device
        LDA #IDQTY
        STA IDtmp
-       LDA IDtmp
        ASL
        TAY
        LDA IDptr,Y
        LDX IDptr+1,Y
        JSR cmpstr
        BPL +           ;If found ->
        DEC IDtmp       ;not found, try next ID string
        BPL -
        ; found or out of ID strings
+       LDA device
        SEC
        SBC #$08
        TAX
        LDA IDtmp
        STA DRVlst,X

++      INC device
        LDA #$10
        CMP device
        BNE --

        ;Copy drive list
        SEI
        +DisKernal a
        LDX #$07
-		LDA DRVlst,X
        STA DRIVES,X
        DEX
        BPL -
        +EnKernal a
        CLI
        RTS

chdrive:
;first check if device present
        LDA #$00
        STA $90			; clear STATUS flags

        LDA device		; device number
        JSR $FFB1		; call LISTEN
        LDA #$6F		; secondary address 15 (command channel)
        JSR $FF93		; call SECLSN (SECOND)
        JSR $FFAE		; call UNLSN
        LDA $90		; get STATUS flags
        BNE .devnp		; device not present

        LDA #cmd_end-cmd
        LDX #<cmd
        LDY #>cmd
        JSR $FFBD		; call SETNAM

        LDA #$0F		; file number 15
        LDX device       ; last used device number
        BNE +
        LDX #$08		; default to device 8
+  		LDY #$0F		; secondary address 15
        JSR $FFBA		; call SETLFS

        JSR $FFC0		; call OPEN
        BCS ++			; if carry set, the file could not be opened
        LDX #$0F		; filenumber 15
        JSR $FFC6		; CHKIN file now used as input
        LDY #$03
-		JSR $FFB7		; call READST (read status byte)
        BNE +			; either EOF or read error
        JSR $FFCF		; call CHRIN (get a byte from file)
        DEY				; skip first 3 chars
        BNE -
-	    JSR $FFB7		; call READST
        BNE +
        JSR $FFCF		; call CHRIN
        STA result,Y
        INY
        JMP -			; next byte
+
-       LDA #$00
        STA result,Y	; Null terminate result string
        LDA #$0F
        JSR $FFC3		; call CLOSE

        JMP $FFCC		; call CLRCHN
;        RTS
++
        ;... error handling for open errors ...
        LDY #$00
        BEQ -			; even if OPEN failed, the file has to be closed
.devnp
        LDY #$00
        STY result      ; 'clear' result string
        RTS

cmpstr: ;Find substring, ID string addr in .a/.x. Return .x :$00 if found, $FF otherwise
        STA $FC
        STX $FD
        LDX #$FF
        STX match
        ; Iterate ID string until finding the 1st character of the substing
        LDY #$FF
--      INY
-       INX
        LDA ($FC),Y
        BEQ ++			; If null, exit
        CMP result,X
        BNE +
        ; match
        LDA #$00
        STA match
        BEQ --			; continue with the next character in both strings
        ; no match
+       LDA #$FF
        STA match
        LDA result,X
        BEQ ++			; end of ID string?
        LDY #$00		; reset substring index
        BEQ -
++      LDX match
        RTS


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

!src "rt_c000.asm"
!src "rt_d000.asm"
!src "rt_0b00.asm"
!src "rt_preferences.asm"
!src "rt_e000.asm"
!src "rt_pal.asm"

;/////////////////////////
;  Early setup code
;/////////////////////////
; Executed before starting up retroterm
; Try to load setup file, if none if found, show setup screen
; if setup file is found, setup and start retroterm
earlysetup:
    SEI
    +DisRoms a
    LDA #$02	; Set startup flag bit
    STA FLAGS1
    ; Copy routines to lower RAM ($0B00)
    LDX #$01
-	LDA _sudata,X
    STA SOURCEPTR,X
    LDA _sudata+2,X
    STA DESTPTR,X
    LDA _sudata+4,X
    STA CSIZE,X
    DEX
    BPL -
    JSR _MemCpy		;Do mem copy
    JSR res_prefs	; Reset preferences
    JSR bck_data	; And init _sudtmp
    LDA $BA			; Check last used device
    CMP #$08
    BCS ++
    ; retroterm was not loaded from disk
    ; use first detected IEC device
    LDX #$00
-	CPX #$08
    BNE +
    +EnKernal a
    ; JSR res_prefs	; Reset preferences
    ; JSR bck_data	; And init _sudtmp
    JMP .esq		; No available drive found > show setup
+	LDA DRIVES,X
    BPL +			; Available drive
    INX
    BNE -
+	TXA
++	+DisRoms x
    STA load_drive
    STA _load_drive
    +EnKernal a
    ; CLI
    ; JSR res_prefs	; Reset preferences
    ; JSR bck_data	; And init _sudtmp
    JSR loadsetup	; Get preferences from disk, if any
    BCC +			; prefs ok run retroterm
.esq
    ; LDA #$00
    JSR _dosetup	; prefs error, run setup, alternative entry point
+	+EnKernal a
    LDA _sudtmp+4
    BEQ +			; Skip init string
    JSR _init_modem
+	RTS

; Send init string
_init_modem:
!if _HARDTYPE_ !=56{
    ; rebase ACIA from preferences
    LDA _sudtmp+2
    STA _im00+2
    STA _im01+2
    TAY
    JSR rebase_acia
    LDA	#%00001011	; no parity, no echo, no tx irq (rts=0, receive enable), no rx irq, rx enabled (dtr=0)
_im00
    STA T232COMMAND
    LDX _sudtmp+4	; get baud rate
    DEX
    LDA _bauds,x
_im01
    STA T232CONTROL
} else {
    JSR setup
    ;
}
    LDX #$00
-	LDA _sudtmp+5,x
    BEQ +
!if _HARDTYPE_ !=56{
    JSR SendID
} else {
    JSR putbyte
}
    INX
    CPX #38
    BNE -
+	LDA #$0D
!if _HARDTYPE_ !=56{
    JSR SendID
} else {
    JSR putbyte
    LDA $A2			; TI LSB
-	CMP $A2			; Delay until next frame <- doesn't work sending at full speed
    BEQ -
    JSR uninstall
}
    RTS

!if _HARDTYPE_ !=56{
_bauds:
    !byte %00010101, %00010111, %00011000
} else{
; 300/1200/2400 bauds routine adapted from Commlib2
; Original by İlker Fıçıcılar (http://cbm.ficicilar.name.tr/program/7/rs232-communication-library)
; Source at: https://github.com/barryw/commlib2

setup:
    SEI
    LDA #<usr_irq
    STA $0318	; NMI vector
    LDA #>usr_irq
    STA $0319

    LDX _sudtmp+4	; Baud rate
    DEX
    TXA
    ASL

    LDX Ras			; PAL/NTSC?
    CPX #$0B
    BNE +			; NTSC or DREAN ->
    CLC
    ADC #$06
+	TAY

    LDA _bauds,Y
    STA $DD04
    INY
    LDA _bauds,Y
    STA $DD05
    LDA #$7F
    STA $DD0D			; Clear CIA 2 interrupts
    ; LDA #$90
    ; STA $DD0D			; Enable FLAG NMI
    LDY #$00
    STY busy
    LDA $DD00
    AND #$FB
    STA loc02
    ORA #$04
    STA loc10
    STA $DD00
    LDA $DD03
    AND #$be
    ORA #$06			; Both RTS and DTR as outputs
    STA $DD03
    LDA #$04
    STA $DD01			; DTR = 1
    CLI
    RTS

uninstall:
    SEI
    LDA #$7F
    STA $DD0D
    LDA #$47
    STA $0318	; Restore NMI
    LDA #>$FE
    STA $0319
    LDA $DD00
    ORA #$04
    STA $DD00
    CLI
    CLC
    RTS

; Send the byte in the A register
putbyte:
    PHP
    PHA
_pb2:
    LDA busy
    BMI _pb2
    LDA $A2			; TI LSB
-	CMP $A2			; Delay until next frame <- doesn't work sending at full speed
    BEQ -
    SEI
    LDA #$81
    STA $DD0D		; Enable Timer A NMI
    LDA #$11
    STA $DD0E		; Start Timer A
    LDA #$08
    STA outidx
    LDA #$80
    STA busy
    PLA
    STA tempout
    LDA loc02		; Start bit
    STA $DD00
    LSR tempout
    BCC +
    LDA loc10
+	STA loc01
    PLP
    RTS

    SEI
usr_irq:
    PHA
    LDA $DD0D
    BPL _ir4		; -> RESTORE key
    ; AND #$03
    ; BEQ _ir5		; -> FLAG
    ; AND #$02
    ; BNE _ir6		; -> Timer B
    ; Timer A
    ; Send bit
    LDA loc01
    STA $DD00
    LDA loc10
    LSR tempout
    BCS +
    LDA loc02

+	STA loc01
    DEC outidx
    BMI ++
    BEQ +
    PLA
    RTI

    ; stop bit
+	LDA loc10
    STA loc01
    PLA
    RTI

    ; end tx
++	LDA #$10
    STA $DD0E
    LDA #$01
    STA $DD0D
    STA busy
    PLA
    RTI

; RESTORE
_ir4
    TXA
    PHA
    TYA
    PHA
    LDY #$00
    JMP $fe43 + $13

loc01:
    !byte $c3
loc02:
    !byte $c3
loc10:
    !byte $c7
busy:
    !byte $00
outidx:
    !byte $ff
tempout:
    !byte $00

_bauds
; NTSC
    !word $0d00	;300
    !word $0334 ;1200
    !word $0197 ;2400
_bauds_p
; PAL
    !word $0c86	;300
    !word $0315 ;1200
    !word $0188	;2400

}

