	;; Check the coverage of an 8-bit pseudo-random number
	;; generator.
	;;
	;; At the end of the program, the `brk` instruction
	;; automatically triggers the built-in PET monitor. From
	;; there, you can check the contents of memory page 5 with `m
	;; 0500 05FF` and, if the RNG works, each memory location
	;; should contain a '1'.
	
!to "rnd.prg",cbm
	;; BASIC loader
	;; 6502 SYS (1037)
	*=$0401
	!word end_of_stub
	!word 100
	!byte $9e
	!text "1037"
	!byte 0
end_of_stub
	!word 0

	;; Page 0 temporary storage
	SEED=$50		; (2) Seed for random-number generator
	TEMP=$51		; (2) Temp store for RND generator
	TMP2=$52		; (1) Temp store for RND generator

TEST:
	lda #01
	sta SEED
	
	;; Zero memory block used to check values
	ldx #00			; 256 bytes to be zeroed
	lda #00
CL_MEM:	sta CHECK,x
	dex
	bne CL_MEM

	;; Run 256 iterations of RND
	ldy #00
LOOP2:	jsr RND			; Get next random number

	tax
	inc CHECK,x		; Record random number

	dey
	bne LOOP2
	
	brk
	
; returns pseudo random 8-bit number in A. Affects A. (SEED) is the
; byte from which the number is generated and MUST be initialised to a
; non zero value or this function will always return zero. Also SEED		
; must be in RAM, you can see why......

RND:	lda SEED		; get seed
	asl			; shift byte
	bcc NO_EOR		; branch if no carry

	eor #$CF		; else EOR with $CF
NO_EOR:	
	sta SEED		; save number as next seed
	rts			; done

;; RND:	lda SEED
;; 	sta TEMP
;; 	clc
;; 	jsr RRCA
;; 	jsr RRCA
;; 	jsr RRCA
;; 	eor #$1F

;; 	clc
;; 	adc TEMP
;; 	bcs CONT
;; 	adc #$01		; Adjust for no carry

;; CONT:	sta SEED

;; 	rts

;; RRCA:	sta TMP2
;; 	lsr
;; 	lda TMP2
;; 	ror
;; 	rts
	
	;; Seed random-number generator using low byte of jiffy clock
	;; to provide some level of randomness, if using PRG file with
	;; auto-start
	;; 
	;; On entry:
	;;
	;; On exit:
	;;   SEED - set pseudo-randomly
	;;   A - corrupted
RAND0:
	lda $008F		; Retrieve low byte of 
	sta SEED		; seed from jiffy clock
	
	lda #01			; Set high byte to non-zero
	sta SEED+1		; to avoid risk of zero starting seed

	rts			; Done
	
	*=$0500
CHECK:	
	
END:
