
_sudata
    !word _sustart,$0B00,_suend-_sustart

;----
_sustart:
!pseudopc $0B00{
dosetup:
    +EnKernal a
    ; LDA #%00011011	;2 Text mode
    ; STA $D011			;4

    LDA	#%00000001		; Enable raster interrupt signals from VIC
    STA	$D01A
    LDA	$D011			; Enable VIC II screen in text mode
    AND	#%00011111
    ORA	#$10
    STA	$D011
    LDA #%11001000		;
    STA $D016			; Disable multicolor
_dosetup	; alternative entry point
    LDA $D020		;Save screen colors
    PHA
    LDA $D021
    PHA
    LDA $0286
    PHA
_dosetup2	; reentry point from phonebook
    LDA #$02
    STA $D020
    STA $D021
    LDA #22
    STA $D018			; Upper/Lowercase text

    LDA #<rate_offs
    STA $FD
    LDA #>rate_offs
    STA $FE

    JSR set_prefs
    JSR bck_data		; copy prefs to tmp

    ; CLI
;...
    ; Print message
    +StringOut sut1
    +SetCursor $00,$16
    +StringOut sut3
    LDA _load_drive
    BMI +
    +StringOut sut3_
+	LDA #$80
    STA $028A			; Repeat all keys
!if _HARDTYPE_ != 56{
    
    ; Get current ACIA base address
    LDA _adata1+2
    SEC
    SBC #$D7
    LSR
    ROR			;.A = $00 for D7, $81 for DE, $BE for DF
    JSR udbase	; update base display
    +SetCursor $17,$09
    LDA #<sut4			; Disabled
    LDY #>sut4
    LDX C82enable+1
    BPL +
    LDA #<sut5			; Enabled
    LDY #>sut5
+	JSR STROUT
}
!if _HARDTYPE_ = 56{
    +EnKernal a
    CLI
}
    JSR refresh_init	; Show modem init string
    JSR show_rate		; Show modem init baud rate
--
!if _HARDTYPE_ = 56{
    +EnKernal a
    CLI
}
    +SetCursor $14,$02
    +StringOut sut2
!if _HARDTYPE_ = 56{
    SEI
    +DisKernal x
}
    LDX rb1l+1
    LDA rb1h+1

!if _HARDTYPE_ = 56{
    +EnKernal y
    CLI
}
    JSR $BDCD			; Print RTS delay

-	JSR $F142			; Read keyboard buffer
    BEQ -
!if _HARDTYPE_ = 56{
    SEI
    +DisKernal x
}
    CMP	#$2B			; (+)
    BNE +
    INC rb1l+1
    BNE --
    INC rb1h+1
    JMP --
+	CMP	#$2D			; (-)
    BNE ++
    LDA rb1l+1
    BNE +
    DEC rb1h+1
+	DEC rb1l+1
    JMP --
++
!if _HARDTYPE_ != 56{
    CMP #$31			; (1)
    BNE +
    LDA #$00
    JSR udbase
    LDY #$D7
    JSR rebase_acia
    JSR ACIAinit
    BNE -
+	CMP #$32			; (2)
    BNE +
    LDA #$81
    JSR udbase
    LDY #$DE
    JSR rebase_acia
    JSR ACIAinit
    BNE -
+	CMP #$33			; (3)
    BNE +
    LDA #$02
    JSR udbase
    LDY #$DF
    JSR rebase_acia
    JSR ACIAinit
    BNE -
+
    CMP #$42			; (B)
    BNE++
    +SetCursor $17,$09
    LDX #$FF
    LDA C82enable+1
    BPL +
    LDA #<sut4
    LDY #>sut4
    LDX #%01101111		;Disable
+	STX C82enable+1
    CPX #$FF
    BNE +
    LDA #<sut5			;Enable
    LDY #>sut5
+	JSR STROUT
    JMP -

++
}
    CMP #$49			; (I)
    BNE +
    JSR edit_init
    JMP --

+	CMP #$52			; (R)
    BNE +
    JSR cycle_rates
    JMP --

+	CMP #$50			; (P)
    BNE +
    JMP phone_book

+	CMP #$87			; (F5)
    BNE ++
    LDA _load_drive
    BMI +
    JSR psave
+	JMP --

++	CMP #$85			; (F1)
    BEQ +
    JMP --

+
dsexit:	; Exit setup

!if _HARDTYPE_ = 56{
    +EnKernal a
}

;....
    SEI
    +DisRoms a
    LDX #$EA
-	LDA _sudtmp+4,X
    STA setupdata+4,X
    DEX
    BPL -
    JSR data_bck
    JSR _resp		; copy new prefs to setupdata

    LDA #$00
    STA $028A		; Default key repeat
    LDA #$00		; Disable raster interrupts
    STA $D01A
    SEI

    PLA
    STA $0286
    PLA
    STA $D021		;Restore screen colors
    PLA
    STA $D020

    JSR $E544		;Clear screen
    +DisRoms a
    RTS

!if _HARDTYPE_ != 56{
; --- Update ACIA base display
udbase:
    TAX
    CMP #$00
    BEQ +
    LDA #$80
+	EOR #$80
    ORA #$31		;"1"
    STA $0400+(6*40)+1		;Screen position for 1
    TXA
    CMP #$81
    BEQ +
    LDA #$01
+	EOR #$01
    ORA #$32		;"2"
    STA $0400+(7*40)+1		;Screen position for 2
    TXA
    CMP #$02
    BEQ +
    LDA #$82
+	EOR #$80
    ORA #$31		;"3"
    STA $0400+(8*40)+1		;Screen position for 3
    RTS

; --- Change ACIA base address
rebase_acia
!if _HARDTYPE_ = 232{
    LDX #37
} else {
    LDX #35
}
-	LDA _ACIA_ADDR,X
    STA .ac1+2
    DEX
    LDA _ACIA_ADDR,X
    STA .ac1+1
.ac1
    STY _adata1		;self modifying
    DEX
    BPL -
    RTS
}
; --- Minimal IRQ
suIRQ:
    LDA	#$FF			; Clear the interrupt flags
    STA	$D019
    JMP $EA31			; Jump to Kernal IRQ routine

; --- Refresh modem init string
refresh_init:
!if _HARDTYPE_ = 56{
    +SetCursor $00,$06
} else {
    +SetCursor $00,$0D
}
    ;Delete whole line
    LDY #40
-	LDA #$14
    JSR $FFD2
    DEY
    BNE -
    LDA #<(_sudtmp+5)
    LDY #>(_sudtmp+5)
    JSR printstring
;	+StringOut _sudtmp+5
    RTS

; --- Edit modem init string
edit_init:
!if _HARDTYPE_ = 56{
    +EnKernal x
}
    LDA #$00
    STA _sudtmp+5		; Remove the previous string
    JSR refresh_init	; Clear previous string on screen
    LDA #>_filter
    LDX #<_filter
    LDY #38
    JSR FILTERED_INPUT
    LDY #$00			; Copy new init string
-	LDA fibuffer,Y
    STA _sudtmp+5,Y
    BEQ +
    INY
    CPY #38
    BNE -
    DEY
    LDA #$00			; safeguard for long/unterminated string
    STA _sudtmp+5,Y
+	JSR refresh_init	; Refresh init string on screen
!if _HARDTYPE_ = 56{
    SEI
    +DisKernal x
}
    RTS

; --- cycle modem init baudrates
cycle_rates:
!if _HARDTYPE_ = 56{
    +EnKernal x
    +SetCursor $19,$07
} else {
    +SetCursor $19,$0E
}
    LDX _sudtmp+4
    INX
    TXA
    AND #$03
    STA _sudtmp+4
    TAY
_cr1:
    LDA ($FD),Y
    CLC
    ADC #<rates
    TAX
    LDA #$00
    ADC #>rates
    TAY
    TXA
    JSR STROUT
!if _HARDTYPE_ = 56{
    SEI
    +DisKernal x
}
    RTS

; --- display modem init baudrate
show_rate:
!if _HARDTYPE_ = 56{
    +SetCursor $19,$07
} else {
    +SetCursor $19,$0E
}
    LDY _sudtmp+4
    BPL _cr1

; --- Display phone book
phone_book:
!if _HARDTYPE_ = 56{
    +EnKernal x
}
    +StringOut pbook0
    +SetCursor $02,$02
    LDA #<(_sudtmp+$2B)
    LDY #>(_sudtmp+$2B)
    JSR printstring
;	+StringOut _sudtmp+$2B
    +SetCursor $02,$04
    LDA #<(_sudtmp+$52)
    LDY #>(_sudtmp+$52)
    JSR printstring
;	+StringOut _sudtmp+$52
    +SetCursor $02,$06
    LDA #<(_sudtmp+$79)
    LDY #>(_sudtmp+$79)
    JSR printstring
;	+StringOut _sudtmp+$79
    +SetCursor $02,$08
    LDA #<(_sudtmp+$A0)
    LDY #>(_sudtmp+$A0)
    JSR printstring
;	+StringOut _sudtmp+$A0
    +SetCursor $02,$0A
    LDA #<(_sudtmp+$C7)
    LDY #>(_sudtmp+$C7)
    JSR printstring
;	+StringOut _sudtmp+$C7

    CLI
-	JSR $F142			; Read keyboard buffer
    BEQ -

    CMP #$5f			; <- back key
    BNE +
    JMP +++
+	CMP #$31			; 1
    BCC -				; less ->
    CMP #$36			; 6
    BCS -				; more or equal ->
    PHA
    +SetCursor $0D,$0E
    PLA
    PHA
    JSR CHROUT
    +StringOut pbook1
    ;JMP -

    PLA
    SEC
    SBC #$31			; .A = preset-1
    ASL
    TAX
    LDA pstable,X
    STA .ph0+1
    STA .ph1+1
    LDA pstable+1,X
    STA .ph0+2
    STA .ph1+2

--	JSR $F142			; Read keyboard buffer
    BEQ --

    CMP #$5f			; <- back key
    BNE +
    JMP phone_book
+	CMP #$45			; Edit
    BNE ++
    LDA #>_filter
    LDX #<_filter
    LDY #38
    JSR FILTERED_INPUT

    LDY #$00
-	LDA fibuffer,Y
.ph0
    STA _sudtmp+$2B,Y
    BEQ +
    INY
    CPY #38
    BNE -
    DEY
    LDA #$00			; safeguard for long/unterminated string
    BEQ .ph0
+	JMP phone_book

++	CMP #$44			; "Dial"
    BNE --
    LDA FLAGS1
    AND #$02
    BNE --				; Only dial if terminal already started up

!if _HARDTYPE_ =56{
    SEI
    +DisKernal a
}

    LDY #$00
.ph1
    LDA _sudtmp+$2B,Y
    BEQ +
!if _HARDTYPE_ !=56{
    JSR SendID
} else {
    JSR SendByte
}
    INY
    CPY #38
    BNE .ph1
+	LDA #$0D
!if _HARDTYPE_ !=56{
    JSR SendID
} else {
    JSR SendByte
}
    JMP dsexit

; !if _HARDTYPE_ = 56{
; 	+DisKernal x
; }

+++
    JSR data_bck
    JMP _dosetup2

pstable:
!word _sudtmp+$2B,_sudtmp+$52,_sudtmp+$79,_sudtmp+$A0,_sudtmp+$C7


; --- Copy setupdata to _sudtmp
bck_data:
    SEI
    +DisRoms a
    LDX #_sudend-setupdata+1;$EE
-	LDA setupdata-1,X
    STA _sudtmp-1,X
    DEX
    BNE -
    +EnKernal a
    CLI
    RTS

; --- Copy _sudtmp to setupdata
data_bck:
    SEI
    +DisRoms a
    LDX #_sudend-setupdata+1
-	LDA _sudtmp-1,X
    STA setupdata-1,X
    DEX
    BNE -
    +EnKernal a
    CLI
    RTS

delfname:	!text "S0:"
pfname:		!text "RT.PREF"
pfname_n:	!text ",S,W"
pfname_e:
_load_drive: !byte $FF

; Set/Reset setupdata from in-code values
res_prefs:
    SEI
    +DisRoms a
_resp:
    LDA rb1l+1		; RTS Delay
    STA setupdata
    LDA rb1h+1
    STA setupdata+1
!if _HARDTYPE_ = 56{
    LDA #$00
    STA setupdata+2	; ACIA base
    STA setupdata+3	; Screen enable
} else {
    LDA _adata1+2	; ACIA base
    STA setupdata+2
    LDX #$00
    LDA C82enable+1
    BPL +
    INX
+	STX setupdata+3	; Screen enable
}
    +EnKernal a
    CLI
    RTS

; Set pref values from setupdata
set_prefs:
    SEI
    +DisRoms a
    LDA setupdata		; RTS delay
    STA rb1l+1
    LDA setupdata+1
    STA rb1h+1
!if _HARDTYPE_ != 56{
    LDY setupdata+2		; ACIA Base
    JSR rebase_acia
    LDX #$FF
    LDA setupdata+3		; Flags
    BNE +
    LDX #%01101111
+	STX C82enable+1
}
    +EnKernal a
    CLI
    RTS

;======================================================================
; Adapted from codebase64, original by Schema
; Input a string and store it in fibuffer, terminated with a null byte.
; x:a is a pointer to the allowed list of characters, null-terminated.
; max # of chars in y
; returns num of chars entered in y.
;======================================================================

GETIN = $FFE4

; Example usage
; FILTERED_TEXT
;   lda #>_filter
;   ldx #<_filter
;   ldy #38
    ;Drop through

; Main entry
FILTERED_INPUT:
    STY _fimax
    STX .ficheck+1
    STA .ficheck+2

    ;Zero characters received.
    LDA #$00
    STA _ficount
    +StringOut _cursor+1	; Print cursor

;Wait for a character.
.figet
    JSR GETIN
    BEQ .figet

    STA _filast

    CMP #$14               ;Delete
    BEQ .fidel

    CMP #$0D               ;Return
    BEQ .fidone

    ;Check the allowed list of characters.
    LDX #$00
.ficheck
    LDA $FFFF,x           ;Overwritten
    BEQ .figet         ;Reached end of list (0)
    
    CMP _filast
    BEQ .fiok           ;Match found
    
    ;Not end or match, keep checking
    INX
    BNE .ficheck
    
.fiok
    LDA _filast          ;Get the char back
    LDY _ficount
    STA fibuffer,y        ;Add it to string
    STA _cursor
    ;+StringOut _cursor
    LDA #<_cursor
    LDY #>_cursor
    JSR printstring
    ;JSR $FFD2             ;Print it

    INC _ficount           ;Next character

    ;End reached?
    LDA _ficount
    CMP _fimax
    BEQ .fidone
    ;Not yet.
    BNE .figet

.fidone
    LDY _ficount
    LDA #$00
    STA fibuffer,y   ;Zero-terminate
    RTS

; Delete last character.
.fidel
    ;First, check if we're at the beginning.  If so, just exit.
    LDA _ficount
    BNE +
    JMP .figet

    ;At least one character entered.
    ;Move pointer back.
+	DEC _ficount

    ;Store a zero over top of last character, just in case no other characters are entered.
    LDY _ficount
    LDA #$00
    STA fibuffer,y

    ;Print the delete char
    LDA #$14
    STA _cursor
    +StringOut _cursor
    ; JSR $FFD2

    ;Wait for next char
    JMP .figet

; Needed because BASIC Stringout doesn't play nice with quotes
printstring:
    STA $6F
    STY $70
    LDY #$00
-	LDA ($6F),Y
    BEQ +
    TAX
    TYA
    PHA
    TXA
    JSR CharOut
    PLA
    TAY
    INY
    BNE -
+	RTS


_cursor
    !byte $A6,$A6,$9D,$00	; Hash, hash, crsr left, null
_filter
    !text " ABCDEFGHIJKLMNOPQRSTUVWXYZ1234567890.,-+!?%&'()*:",$22,$00
_fimax
    !byte $00

_filast
    !byte $00

_ficount
    !byte $00

; --- Open file
channel:	!byte $00
fdrive: 	!byte $08

; A: Name length
; X/Y: Name pointer
; channel: Secodary address
; fdrive: drive
; File number same as channel, only one file open at a time anyways
fopen:
    JSR	$FFBD	; SETNAM
    LDX fdrive
    LDY channel
    TYA			; file number
    JSR $FFBA	; SETLFS
    JMP $FFC0	; Open (Carry clear if ok)
    ;RTS

; --- File close
fclose:
    LDA channel	; file number
    JSR $FFC3	; CLOSE
    JMP $FFCC	; CLRCHN

; --- Read error channel
; - CLOSE OTHER FILES BEFORE CALLING -
rechan:
    LDA #<errbuf
    STA $AE
    LDA #>errbuf
    STA $AF
    LDA #$0F
    STA channel
    LDA #$00
    TAX
    TAY
_rc1:
    JSR fopen
    BCS +		; error ->
    LDX channel
    JSR $FFC6	; CHKIN
    LDA #$00
-	JSR $FFB7	; READST
    BNE +		; EOF or read error ->
    JSR $FFCF	; CHRIN
    STA ($AE),Y
    INC $AE
    BNE -
    INC $AF
    BNE -
+
    JMP fclose

; --- Save pref file
psave:
    ; First update preferences data
    JSR res_prefs
    JSR set_prefs
    ; then, try to delete existing file
    LDA #<errbuf
    STA $AE
    LDA #>errbuf
    STA $AF
    LDA #$0F
    STA channel
    LDA _load_drive
    STA fdrive
    LDA #pfname_n-delfname
    LDX #<delfname
    LDY #>delfname
    JSR _rc1				; Send command
    ; Save data
    LDA #$02
    STA channel
    LDA _load_drive
    STA fdrive
    LDA #pfname_e-pfname
    LDX #<pfname
    LDY #>pfname
    JSR fopen
    BCS .ser				; if carry set, an open error has happened
    LDX channel
    JSR $FFC9				; CHKOUT
    LDA #<_sudtmp
    STA $AE
    LDA #>_sudtmp
    STA $AF
    LDY #$00
-	JSR $FFB7				; READST
    BNE .ser				; error ->
    LDA ($AE),Y
    JSR $FFD2				; CHROUT
    INY
    CPY #_sudend-setupdata	;45
    BNE -
.ser
    JSR fclose
    RTS


; --- Setup Texts
sut1:
    ;Clear, Lower/upper, yellow
    !text $93,$0E,$9E,"    --== rETROTERM sETUP SCREEN ==--"
    !text $0D,$0D,"rts PULSE TIMING: ",$12,"+",$92,"       ",$12,"-",$92," Us"
!if _HARDTYPE_ != 56{
    !byte $0D,$0D
!if _HARDTYPE_ = 232{
    !text "tURBO232 "
} else {
    !text "sWIFTLINK "
}
    !text "BASE ADDRESS:",$0D,$0D
    !text " 1> $d700",$0D
    !text " 2> $de00",$0D
    !text " 3> $df00",$0D
    !text $12,"b",$92,"LOCK TRANSFER SCREEN: disabled"
}
    !text $0D,$0D,"mODEM ",$12,"i",$92,"NIT STRING:",$0D,$0D,$0D
    !text "iNITIAL MODEM BAUD ",$12,"r",$92,"ATE:"
    !byte $00
sut2:
    !text "     "
    !fill $05,$9D
    !byte $00
sut3:
    !text $12," p ",$92," pHONE BOOK",$0D,$0D
    !text $12," f1 ",$92," tERMINAL        ",$00
sut3_:
    !text $12," f5 ",$92," sAVE SETTINGS",$00
sut4:
    !text "dis",$00
sut5:
    !text " en",$00

; Phonebook screen
pbook0:
    !text $93,$0E,$9E,$12,"               pHONE BOOK               ",$92
    !byte $60,$B2
    !fill $26,$60
    !text $12,"1",$92,$7D,$0D
    !byte $1D,$7D,$0D
    !text $12,"2",$92,$7D,$0D
    !byte $1D,$7D,$0D
    !text $12,"3",$92,$7D,$0D
    !byte $1D,$7D,$0D
    !text $12,"4",$92,$7D,$0D
    !byte $1D,$7D,$0D
    !text $12,"5",$92,$7D,$0D
    !byte $1D,$7D,$0D
    !byte $60,$B1
    !fill $26,$60
    !text $0D,"sELECT ENTRY:"
    !fill $09,$11
    !text $12," ",$5F," ",$92," back",$00

pbook1:
    !text $0D,$12,"e",$92,"DIT/",$12,"d",$92,"IAL",$0D,$00

; Baud rates
rates:
    !text "skip",$00
    !text " 300",$00
    !text "1200",$00
    !text "2400",$00
rate_offs:
    !byte 0,5,10,15

!if _HARDTYPE_ != 56{
; addresses where ACIA registers are accessed
_ACIA_ADDR:
!word	_adata1+2,_adata2+2,_adata3+2,_adata4+2,_adata5+2,_adata6+2
!word	_astat1+2,_astat2+2,_astat3+2
!word	_acomm1+2,_acomm2+2,_acomm3+2,_acomm4+2,_acomm5+2,_acomm6+2,_acomm7+2,_acomm8+2
!word	_actrl1+2
!if _HARDTYPE_ = 232{
!word	_aspd1+2
}
}
; temporal setup data
_sudtmp:


fibuffer = _sudtmp+$EE	; String input buffer
errbuf = fibuffer
suend
}
_suend

