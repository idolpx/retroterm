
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
} else {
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
