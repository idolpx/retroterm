
;////////////////////////////////////////////////
; SID streaming interrupt routine
;////////////////////////////////////////////////

c84_irq1:
    ;---
    PHA
    TXA
    PHA
    TYA
    PHA
    ;---

    SEI

    LDX #$FF
    STX $D019			; Clear interrupt flags
    INX
    STX $D01A			; Disable raster interrupts

c84start
    INC $D020
    
    ; Receive packet size
!if _HARDTYPE_ = 56 {
-	JSR ReadByteLong	; Receive a character from RS232 using a longer RTS pulse
} else {
-	JSR ReadByte
}
    BCC -	;ci1end2	; No character received, wait until the next frame
    LDA RXBYTE
    BEQ ci1exit			; Packet size = 0: exit streaming mode
    CMP #$FF
    BEQ -				; Check for sync character and retries to receive the packet size if found


    SEC
    SBC #$05			; substract register bitmap + 1
    STA STREAMCNT

    ; Receive SID register bitmap
    LDX #$03
-	JSR ReadByte
    BCC -
    LDA RXBYTE
    STA STREAMBM,X		; Save
    DEX
    BPL -

    ; Receive register values
    LDX STREAMCNT
    BMI +				; branch if there's no register data to receive

-	JSR ReadByte
    BCC -

    LDA RXBYTE
    STA SIDREGS,X		; Store in the buffer

    DEX
    BPL -

    ; LDA #00
    ; STA $D020
    ; Reply with STREAMCNT
    ;LDA #$05
    ;CLC
    ;ADC STREAMCNT
    ;+	JSR	SendByte
;---------------<<<
    ;BPL +
    ;LDA #$02
    ;STA STREAMFLAG

    ;<<<< SID Stuff here
    ; Check if any of the 'Hardrestart' flags is set
+	LDA STREAMBM+3
    AND #$FE			
    BEQ .srw
    LDY #$00
    ASL					; C = Voice 3 Gate HR
    BCC +
    STY $D412
+	ASL					; C = Voice 2 Gate HR
    BCC +
    STY $D40B
+	ASL					; C = Voice 1 Gate HR
    BCC +
    STY $D404
+	ASL					; C = Voice 3 ADSR HR
    BCC +
    STY $D413
    STY $D414
+	ASL					; C = Voice 2 ADSR HR
    BCC +
    STY $D40C
    STY $D40D
+	ASL					; C = Voice 1 ADSR HR
    BCC .srw
    STY $D405
    STY $D406
    BCS .srw

; SID IRQ Exit, here to save space
ci1exit
    STA STREAMFLAG		; Clear the streaming flag, exit streaming mode
    DEC $D020
ci1end2
    LDA #$01
    STA $D01A			; Enable raster interrupts
    CLI
    PLA
    TAY
    PLA
    TAX
    PLA
    RTI
;-------------------

; Write SID registers
.srw
    INC $D020
    LDA #$00			; Current register
    LDY STREAMCNT		; Number of registers to write-1
    BMI ci1end			; Exit loop if there's no registers to write
--	LDX #$03
    CLC
-	ROR STREAMBM,X
    DEX
    BPL -
    ; C contains the current register bit from the bitmap
    TAX
    BCS +				; Carry set, search and write the SID register
    ; Carry clear, skip to the next SID register, without reading value
    INX
    TXA
    BNE --				; Get the next bit from the bitmap

; Here .X = .A register/table index
; .Y register buffer index
+	PHA					; Save table index
    LDA regtable,X		; Get register from translation table
    TAX
    LDA SIDREGS,Y		; Get register value
sidwrite
    STA $D400,X			; And write it
    PLA					; Retreive table index
    TAX
    INX					; Increment the register number to be written
    TXA
    DEY					; Decrement the number of registers left to write
    BPL --
    ;BMI ci1end
;---------------------

ci1end
    DEC $D020
    DEC $D020

+	DEC SIDSTREAM_SYNC
    BNE ci1end2	;+		; If it is not time to send the sync character yet, go to the irq exit
    LDA #100			; Wait a 100 frames until next sync character
    STA SIDSTREAM_SYNC

    LDA STREAMFLAG		; Send the sync character
    ;CMP #$02
    ;BEQ +
!if _HARDTYPE_ = 56 {
    JSR _SendByte
} else {
_adata6
    STA	T232DATA
}
    JMP ci1end2			;c84start

    ;JMP $EA31

;-----------------------------------------
;Register translation table
;Specifies write order for SID registers
regtable:
    !for i, 0, 24 {!byte i}
    ;!fill 24,0

; Reset Register translation table
RTTReset:
    LDX #24
-	TXA
    STA regtable,x
    DEX
    BPL -
    RTS
