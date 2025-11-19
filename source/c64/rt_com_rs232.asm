
!if _HARDTYPE_ != 56 {
;///////////////////////////////////////////////////////////////////////////////////
; SendByte, .A: byte to be sent

SendByte
    RTS			; 2


;///////////////////////////////////////////////////////////////////////////////////
; ReadByte, receives a byte from rs232 and stores it in RXBYTE
;---------------------------------------------------------------------------------------

!if _HARDTYPE_ = 232{
    _RBdelay = $0056	; 86uS
}
!if _HARDTYPE_  = 1541{
    _RBdelay = $0137	; 311uS
}
!if _HARDTYPE_ = 38{
    _RBdelay = $0078	; 120uS
}

ReadByte
    LDA	FLAGS1		; Ignore reception if the terminal is starting up
    AND	#%00000010
    BNE	CancelRX
readbytef
rb1h:
    LDA #>_RBdelay
    STA $DD05
rb1l:
    LDA #<_RBdelay
    STA $DD04
    LDA	$DD0D		; 4 Clear interrupt bits(CIA2: NMI)
    LDA	#$19		; 2 Force load and start Timer A
    STA	$DD0E		; 4
EnRTS
    LDA	#%00001011	; no parity, no echo, no tx irq (rts=0, enables reception), no rx irq, rx enabled (dtr=0)
_acomm1
    STA	T232COMMAND
WaitRX1
    LDA	$DD0D		; 4 Timer A not elapsed yet
    AND	#$01		; 2
    BEQ	WaitRX1		; 2 back to WaitRX1 and waits to disable RTS at half a character

DisRTS
    LDA	#%00000011	; no parity, no echo, no tx irq (rts=1, disables reception), no rx irq, rx enabled (dtr=0)
_acomm2
    STA	T232COMMAND
!if _HARDTYPE_ = 232{
    LDY #$64		; 2
}
!if _HARDTYPE_ = 1541{
    LDY #$13
}
!if _HARDTYPE_ = 38{
    LDY #$64		; 2
}
WaitRX2				; wait for at least 1mS
_astat1
    LDA	T232STATUS	; 4 Byte received?
    AND	#%00001000	; 2
    BNE	Received	; 3 
    DEY				; 2
    BNE WaitRX2		; 3
;	LDA	$DD0D		; 4 if Timer A not elapsed
;	AND	#$01		; 2
;	BEQ	WaitRX2		; 2 back to WaitRX2
CancelRX
    LDA	#$00		; 2 Store 0 in RXBYTE
    STA	RXBYTE		; 4
    CLC			; 2 CARRY = 0 (no byte received)
    RTS			; 6
Received
_adata1
    LDA	T232DATA	; 4 .A= Received byte
    STA	RXBYTE		; stored in RXBYTE
    SEC			; 2 CARRY = 1 (byte received)
    RTS			; 6


;//////////////////////////////////////////////////////////////////////////////////////////
; TurboRX, receives a byte stream and plays it as nibbles through the SID volume register
;------------------------------------------------------------------------------------------

TurboRX
    LDA	#$00		; Set keyboard matrix for direct read
    STA	$DC03		; port b ddr (input)
    LDX	#$FF
    STX	$DC02		; port a ddr (output)
    STA	$DC00

    LDA	#%00001011	; no parity, no echo, no tx irq (rts=0, enable reception), no rx irq, rx enabled (dtr=0)
_acomm3
    STA	T232COMMAND
TurboLoop
    TXA				; 2 
    AND	#$0F		; 2
    STA	SIDREG + 24	; 4 Write the first sample to the SID
    STA	$D020		; 4 <-
;	LDA	#$00		; 2 Set Timer A to  75 ($004B) microseconds
;	STA	$DD05		; 4
;!if _HARDTYPE_ = 232 {
;	LDA	#$4B		; 2
;}
;!if _HARDTYPE_ = 38 {
;DD04_1:
;    LDA #$60
;}
;	STA	$DD04		; 4
;	LDA	$DD0D		; 4 Clear interrupt register (CIA2: NMI)
;	LDA	#$19		; 2 Force load and start Timer A
;	STA	$DD0E		; 4 <-26 total cycles

    TXA				; 2 Prepare second sample
    ROR				; 2
    ROR				; 2
    ROR				; 2
    ROR				; 2
    AND	#$0F		; 2
    TAX				; 2	<-18 cycles until here
TRXWait1
; Wait 86 - 16 - 18 cycles for 11520Khz
; Wait 130 - 16 - 18 cycles for 7680KHz
!if _HARDTYPE_ = 232 {
    LDY #$0A	; 2
}
!if (_HARDTYPE_ = 38) OR (_HARDTYPE_ = 1541) {
    LDY #$12
}
-	DEY			; 2
    BNE -		

;	LDA	$DD0D		; 4 If Timer A didnt elapse
;	AND	#$01		; 2
;	BEQ	TRXWait1	; 2 go back to TRXWait1 and wiat
    STX	SIDREG + 24	; 4 Write second sample
    STX	$D020		; 4
TRXWait2
-
_astat2
    LDA	T232STATUS	; 4 Wait for a character
    AND	#%00001000	; 2
    BEQ	-			; 3
_adata2
    LDA	T232DATA	; 4 .A = Received character
    TAX				; 2

    BIT $DC01		; 4 Key press?
    BMI +			; 3
    LDA #$FF		; Yes, send $FF
_adata3
    STA T232DATA
+	BNE	TurboLoop	; 3

TurboExit
    LDA	#%00000011	; no parity, no echo, no tx irq (rts=1, reception disabled), no rx irq, rx enabled (dtr=0)
_acomm4
    STA	T232COMMAND
    RTS

;////////////////////////////
; Init ACIA
;////////////////////////////
ACIAinit:
    LDA	#%00000010	; no parity, no echo, no tx irq (rts=1), no rx irq, rx disabled (dtr=1)
_acomm5
    STA	T232COMMAND
!if _HARDTYPE_ = 232 {
    LDA	#%00010000	; 1 stop bit, 8 data bits, enhanced speed
}
!if (_HARDTYPE_ = 38) OR (_HARDTYPE_ = 1541) {
    LDA #%00011111	; 1 stop bit, 8 data bits, baud rate generator, 38400 bps
}
_actrl1
    STA	T232CONTROL
!if _HARDTYPE_ = 232 {
    LDA	#%00000010	; 57600 bps
_aspd1
    STA	T232ENSPEED
}
    RTS
}