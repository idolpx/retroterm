
!if _INTRO_ > 0 {
        LDA $D018
        ORA #$02
        STA $D018
        LDX screen_001	;#$01
        STX $D020
        LDX screen_001+1
        STX $D021
        DEX
-       LDA screen_001+2,X
        STA $0400,X
        LDA screen_001+2+1000,X			;color_001,X
        STA $D800,X
        LDA screen_001+$102,X
        STA $0500,X
        LDA screen_001+2+1000+$100,X	;color_001+$100,X
        STA $D900,X
        LDA screen_001+$202,X
        STA $0600,X
        LDA screen_001+2+1000+$200,X	;color_001+$200,X
        STA $DA00,X
        LDA screen_001+$302,X
        STA $0700,X
        LDA screen_001+2+1000+$300,X	;color_001+$300,X
        STA $DB00,X
        INX
        BNE -
!ifdef _SPACE_{
        JSR $F142
        BEQ -
} else {
Delay16
        LDA #$24
        STA	DELAYTIME
        LDA	#$08		; Set CIA2 for One-shot mode
        STA	$DD0E
DlyStart2
        LDA	#$F4		; Set Timer A to $F424 (62500 us)
        STA	$DD05
        LDA	#$24
        STA	$DD04
        LDA	#$09		; Start Timer A
        STA	$DD0E
DlyLoop2
        LDA	$DD0D
        AND	#$01
        BEQ	DlyLoop2
DlyNext2
        DEC	DELAYTIME	; If 500 us have ellapsed, decrement DELAYTIME
        BNE	DlyStart2	; Loop to DlyStart2 if DELAYTIME hasnt reach 0
}
}