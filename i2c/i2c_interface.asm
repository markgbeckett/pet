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
	;; Timing:
	;;  Including 'jsr', take 999 cycles ~ 1ms at 1MHz:
	;;   8 + 2 + 5(Y-1) + 4 + 14 = 994 (allowing 6 cycles for 'jsr')
	;;   => Y=194 (0xC2)
pause_1ms:	
	;; Save registers (8)
	pha			; (3)
	tya			; (2)
	pha			; (3)

	ldy #$0xC2		; (2)

	;; Initialise loop (5*(Y-1)+4)
d1_loop:
	dey			; (2)
	bne d1_loop		; (3/2) +1 if branch across page

	;; Restore registers (8)
	pla			; (3)
	tay			; (2)
	pla			; (3)

	rts			; (6)

	;; Create a delay of ~A milliseconds
	;;
	;; On entry:
	;;  Y - delay required
	;;
	;; On exit:
	;;  Y - 0
pause:	jsr pause_1ms		; (6)
	dey			; (2)
	bne pause		; (2/3)

	rts			; (6)

pause200:
	ldy #200

	jmp pause
	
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
	lda I2C_BANK		; Retrieve current value
	and #($FF - I2C_SCL)	; Set SCL bit to 0

	jmp i2c_wr_port		; Write new value

	;; Set SCL line hi
	;;
	;; On entry:
	;;
	;; On exit:
	;;   A - undefined
i2c_scl_hi:
	lda I2C_BANK		; Retrieve current value
	ora I2C_SCL		; Set SCL bit to 1

	jmp i2c_wr_port		; Write to interface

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
	;;   Carry = SCL status
i2c_sda_hi:
	lda I2C_BANK
	ora I2C_SDA

	jsr i2c_wr_port

	;; Check if succeeded
	jsr i2c_rd_port
	ror			; Move SCL into Carry

	rts

	;; Reset I2C interface to quiescent value
	;; On entry:
	;;
	;; On exit:
	;; 
i2c_init:
	lda #I2C_QUIES

	jmp i2c_wr_port

	;; Send start sequence to I2C devices
i2c_start:
	jsr i2c_sda_hi
	jsr pause200
	jsr i2c_scl_hi
	jsr pause200
	jsr i2c_sda_lo
	jsr pause200
	jsr i2c_scl_lo
	jsr pause200

	rts

	;; Send stop sequence to I2C devices
i2c_stop:	
	jsr i2c_sda_lo
	jsr pause200
	jsr i2c_scl_hi
	jsr pause200
	jsr i2c_sda_hi
	jsr pause200

	rts

	;; Wait for clock signal to revert to high
i2c_wait:
	jsr uport_read
	and I2C_SCL
	beq i2c_wait

	rts

	
i2c_read:	

i2c_write:	
