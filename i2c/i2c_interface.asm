	;; I2C bitmask
	I2C_SCL 	= %00000001	; PA0
	I2C_SDA 	= %00000010	; PA1  
	I2C_QUIES       = I2C_SCL | I2C_SDA
	
	;; PET user port addresses
	UPORT_CTRL	= $E843
	UPORT_DATA	= $E841	
	UPORT_RD_MASK	= %00000000
	UPORT_WR_MASK	= %11111111
	
	;;  Variables (zero-page)
	I2C_BANK	=$50 		; Previously written I2C port output
	TIC_L		=$51
	TIC_H		=$52
	
!to "i2c_interface.prg",cbm
	;; BASIC loader
	;; 6502 SYS (1037)
	*=$0401
	!word end_of_stub
	!word 100
	!byte $9e
	!text "1037"
	!byte 0
end_of_stub:	
	!word 0

start:
	brk

	;; Pause for 1ms (based on 1MHz clock)
	;;
	;; On entry:
	;;
	;; On exit:
	;;

	;; Save registers
	pha			; (3)
	txa			; (2)
	pha			; (3)
	tya			; (2)
	pha			; (3)
	
delay_1ms:
	ldx #$09
d1_oloop:
	ldy #$10

d1_iloop:
	dey
	bne d1_iloop

	dex
	bne d1_oloop

	;; Restore registers
	pla			; (3)
	tay			; (2)
	pla			; (3)
	tax			; (2)
	pla			; (3)
	
	rts
	

	;; Read I2C lines
	;;
	;; On entry:
	;;
	;; On exit:
	;;   A - value read
uport_read:
	lda #UPORT_RD_MASK
	sta UPORT_CTRL

	lda UPORT_DATA

	rts
	
	;; Write I2C lines
	;;
	;; On entry:
	;;   A - value to write
	;; On exit:
	;;   A - value to write
uport_write:
	pha
	lda #UPORT_WR_MASK
	sta UPORT_CRTL
	pla
	
	sta UPORT_DATA
	sta I2C_BANK		; Record value written
	rts

	;; Set SCL line low
	;;
	;; On entry:
	;;
	;; On exit:
	;;   A - undefined
i2c_scl_lo:
	lda I2C_BANK
	and #($FF - I2C_SCL)

	jmp i2c_wr_port

	;; Set SCL line hi
	;;
	;; On entry:
	;;
	;; On exit:
	;;   A - undefined
i2c_scl_hi:
	lda I2C_BANK
	ora I2C_SCL

	jmp i2c_wr_port

	;; Set SDA line low
	;;
	;; On entry:
	;;
	;; On exit:
	;;   A - undefined
i2c_sda_lo:
	lda I2C_BANK
	and #($FF - I2C_SDA)

	jmp i2c_wr_port

	;; Set SDA line high
	;;
	;; On entry:
	;;
	;; On exit:
	;;   A - undefined
i2c_sda_hi:
	lda I2C_BANK
	ora I2C_SDA

	jmp i2c_wr_port

	
	
	
	
