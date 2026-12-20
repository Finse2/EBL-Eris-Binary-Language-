extern GetStdHandle
extern WriteFile


section .data
    source db "SUB R15, R8", 0
    newline db 13, 10
    
    msg_mov db "MOV RECOGNIZED", 13, 10
    msg_mov_length equ $ - msg_mov
    
    msg_error db "Unknown instruction", 13,10
    msg_error_length equ $ - msg_error 
    
    HEX_DIGITS db "0123456789ABCDEF"
   
section .bss
    TOKEN_EOF       equ 0
    TOKEN_WORD      equ 1
    TOKEN_NUMBER    equ 2
    TOKEN_COMMA     equ 3
   
    TOKEN_SIZE      equ 24
    MAX_TOKENS      equ 16
    
    tokens resb TOKEN_SIZE * MAX_TOKENS
    bytes_written resd 1
    stdout_handle resq 1
    
    destination_register resb 1
    immediate_value resq 1
    
    machine_code resb 15
    machine_code_size resq 1
    hex_output resb 45
    
    source_register resb 1
    
    instruction_opcode resb 1

    
section .text
global main

main:
    mov rbp, rsp; for correct debugging
    push rsi
    push rdi
    sub rsp, 40
    
    lea RSI, [rel source]      ;Load initial Address of instruction
    lea RDI, [rel tokens]      ;Load initial Address of Token Storage
    mov r10, RSI               ;Copy initial address of instruction for Tokenization
    mov r9, 0                  ;Token Counter
    
    READER:
        cmp byte [rsi], 0
        jz END_OF_FILE
        
        CALL CHECK_UPPER_LETTER
        cmp eax, 1
        je READ_WORD
        
        CALL CHECK_LOWER_LETTER
        cmp eax, 1
        je READ_WORD
        
        
        CALL CHECK_DIGIT
        cmp eax, 1
        je READ_NUMBER
        
        
        CALL CHECK_SPACE
        cmp eax, 1
        je SKIP_SPACE
        
        
        CALL CHECK_COMMA
        cmp eax, 1
        je READ_COMMA
        
                                        
        jmp LEXER_ERROR 
                    
    CHECK_DIGIT:
        cmp byte [rsi], '0'
        jb .NOT_DIGIT
        
        cmp byte [rsi], '9'
        ja .NOT_DIGIT
        
        mov eax, 1
        ret
        
        .NOT_DIGIT:
            mov eax, 0
            ret           
            
    CHECK_SPACE:
        cmp byte[rsi], 32
        jnz .NOT_SPACE
        
        
        mov eax, 1
        ret
        
        .NOT_SPACE:
            mov eax, 0
            ret
            
    CHECK_COMMA:
        cmp byte[rsi], 44
        jnz .NOT_COMMA
        
        
        mov eax, 1
        ret
        
        .NOT_COMMA:
            mov eax, 0
            ret
            
    CHECK_UPPER_LETTER:
        cmp byte[rsi], 'A'
        jb .NOT_UPPER_LETTER
        
        cmp byte[rsi], 'Z'
        ja .NOT_UPPER_LETTER   
        
        mov eax, 1
        ret
        
        .NOT_UPPER_LETTER:
        
            mov eax, 0
            ret
    
    CHECK_LOWER_LETTER:
    
        cmp byte[rsi], 'a'
        jb .NOT_LOWER_LETTER
            
        cmp byte[rsi], 'z'
        ja .NOT_LOWER_LETTER
            
            
        mov eax, 1
        ret
        
        .NOT_LOWER_LETTER:
            mov eax, 0
            ret
            
    
    READ_WORD:
        mov r10, RSI
        
    WORD_LOOP:
        add RSI, 1
        
        CALL CHECK_UPPER_LETTER
        cmp eax, 1
        je WORD_LOOP
        
        CALL CHECK_LOWER_LETTER
        cmp eax, 1
        je WORD_LOOP
        
        CALL CHECK_DIGIT
        cmp eax, 1
        je WORD_LOOP
        
        mov r11, RSI
        sub r11, r10
        
        mov r8, TOKEN_WORD
        CALL STORE_TOKEN
        cmp eax, 0
        je LEXER_ERROR
   
        jmp READER
        
    
    READ_NUMBER:
        mov r10, RSI

    NUMBER_LOOP:
        add RSI, 1
        
        CALL CHECK_DIGIT
        cmp eax, 1
        je NUMBER_LOOP
        
        mov r11, RSI
        sub r11, r10
        
        mov r8, TOKEN_NUMBER
        CALL STORE_TOKEN
        cmp eax, 0
        je LEXER_ERROR
       
       
        jmp READER
    
    READ_COMMA:
        mov r10, RSI
        add RSI, 1
        mov r11, 1
        mov r8, TOKEN_COMMA
        
        CALL STORE_TOKEN
        cmp eax, 0
        je LEXER_ERROR
        
        jmp READER
        
    SKIP_SPACE:
        add RSI, 1
        jmp READER
        
    END_OF_FILE:
        mov r10, RSI
        mov r11, 0
        mov r8, TOKEN_EOF
        
        CALL STORE_TOKEN
        cmp eax, 0
        je LEXER_ERROR
        
        jmp PRINT_TOKENS
        
    STORE_TOKEN:
        cmp r9, MAX_TOKENS
        jae .BUFFER_FULL
        
        mov [rdi], r10
        mov [rdi + 8], r11
        mov [rdi + 16], r8
        
        
        add rdi, TOKEN_SIZE
        add r9, 1
        
        
        mov eax, 1
        ret
    
        .BUFFER_FULL:
            mov eax, 0
            ret
    
        
    LEXER_ERROR:
        mov eax, 1
        jmp TERMINATE_PROGRAM 
                        

PRINT_TOKENS:
mov ecx, -11
CALL GetStdHandle
mov [rel stdout_handle], rax
lea rsi, [rel tokens]

PRINT_LOOP:
    cmp qword [rsi + 16], TOKEN_EOF
    je PARSER
    
    mov rdx, [rsi]
    mov r8d, [rsi + 8]
    CALL PRINT_BYTES
    
    lea rdx, [rel newline]
    mov r8d, 2
    CALL PRINT_BYTES
    
    add rsi, TOKEN_SIZE
    jmp PRINT_LOOP


jmp PARSER


PRINT_BYTES:
    sub rsp, 40
    
    mov rcx, [rel stdout_handle]
    lea r9, [rel bytes_written]
    mov qword [rsp + 32], 0
    
    CALL WriteFile
    
    add rsp, 40
    ret
    
    
PARSER:
    lea rsi, [rel tokens]
    
    cmp qword [rsi + 16], TOKEN_WORD
    jne PARSER_ERROR
    
    CALL RESOLVE_MNEMONIC
    
    test rax, rax
    jz PARSER_ERROR
    
    mov dl, [rax + 5]
    mov [rel instruction_opcode], dl
    
    cmp byte[rax + 6], 0
    je PARSE_ZERO_OPERANDS
    
    cmp byte [rax + 6], 2
    je PARSE_TWO_OPERANDS
    
    jmp PARSER_ERROR

    COMPARE_TOKEN:
        cmp qword [rsi + 8], r8
        jne .NOT_EQUAL
        
        mov r10, [rsi]
        mov rcx, 0
        
        .COMPARE_LOOP:
            cmp rcx, r8
            je .EQUAL
            
            mov al, [r10 + rcx]
            CALL TO_UPPER
            
            mov r11b, [rdx + rcx]
            
            cmp al, r11b
            jne .NOT_EQUAL
            
            add rcx, 1
            jmp .COMPARE_LOOP
                
        .EQUAL:
            mov eax, 1
            ret
        
        .NOT_EQUAL:
            mov eax, 0
            ret

    PARSE_TEST:
        mov byte [rel instruction_opcode], 0x85
        jmp PARSE_TWO_OPERANDS

    PARSE_CMP:
        mov byte [rel instruction_opcode], 0x39
        jmp PARSE_TWO_OPERANDS
            
    PARSE_XOR:
        mov byte [rel instruction_opcode], 0x31
        jmp PARSE_TWO_OPERANDS
            
    PARSE_OR:
        mov byte [rel instruction_opcode], 0x09
        jmp PARSE_TWO_OPERANDS
            
    PARSE_AND:
        mov byte [rel instruction_opcode], 0x21
        jmp PARSE_TWO_OPERANDS
            
    PARSE_SUB:
        mov byte [rel instruction_opcode], 0x29
        jmp PARSE_TWO_OPERANDS
    
    PARSE_ADD:
        mov byte [rel instruction_opcode], 0x01
        jmp PARSE_TWO_OPERANDS
    
    PARSE_MOV:
        mov byte [rel instruction_opcode], 0x89
        jmp PARSE_TWO_OPERANDS
        

    PARSE_ZERO_OPERANDS:
        add rsi, TOKEN_SIZE
        
        cmp qword [rsi + 16], TOKEN_EOF
        jne PARSER_ERROR
        
        CALL ENCODE_ZERO_OPERANDS
        CALL PRINT_MACHINE_CODE
        
        mov eax, 0
        jmp TERMINATE_PROGRAM
    
        
    
    PARSE_TWO_OPERANDS:
        add rsi, TOKEN_SIZE
        
        cmp qword [rsi + 16], TOKEN_WORD
        jne PARSER_ERROR
        
        CALL RESOLVE_REGISTER
        
        cmp eax, -1
        je PARSER_ERROR
        
        mov [rel destination_register], al
        
        add rsi, TOKEN_SIZE
        cmp qword [rsi + 16], TOKEN_COMMA
        jne PARSER_ERROR
        
        add rsi, TOKEN_SIZE
        
        cmp qword [rsi + TOKEN_SIZE + 16], TOKEN_EOF
        jne PARSER_ERROR
       
        cmp qword [rsi + 16], TOKEN_NUMBER
        je PARSE_IMMEDIATE_OPERAND
        
        cmp qword [rsi + 16], TOKEN_WORD
        je PARSE_REGISTER_OPERAND
        
        jmp PARSER_ERROR
        
    
    PARSE_IMMEDIATE_OPERAND:
        
        cmp byte [rel instruction_opcode], 0x89
        jne PARSER_ERROR
        
        CALL PARSE_IMMEDIATE
        jc PARSER_ERROR
        
        mov [rel immediate_value], rax
        
        CALL ENCODE_MOV
        CALL PRINT_MACHINE_CODE
        
        mov eax, 0
        jmp TERMINATE_PROGRAM
        
    PARSE_REGISTER_OPERAND:
        CALL RESOLVE_REGISTER
        
        cmp eax, -1
        je PARSER_ERROR
        
        mov [rel source_register], al
        
        mov r8b, [rel instruction_opcode]
        
        CALL ENCODE_REG_REG
        CALL PRINT_MACHINE_CODE
        
        mov eax, 0
        jmp TERMINATE_PROGRAM
        
    PARSE_MOV_IMMEDIATE:
    
        CALL PARSE_IMMEDIATE
        jc PARSER_ERROR
        
        mov [rel immediate_value], rax
        
        CALL ENCODE_MOV
        CALL PRINT_MACHINE_CODE
        
        mov eax, 0
        jmp TERMINATE_PROGRAM
        
        
    PARSE_NOP:
        add rsi, TOKEN_SIZE
        
        cmp qword [rsi + 16], TOKEN_EOF
        jne PARSER_ERROR
        
        CALL ENCODE_NOP
        CALL PRINT_MACHINE_CODE
        
        mov eax, 0
        jmp TERMINATE_PROGRAM
        
    PARSE_RET:
        add rsi, TOKEN_SIZE
        
        cmp qword [rsi + 16], TOKEN_EOF
        jne PARSER_ERROR
        
        CALL ENCODE_RET
        CALL PRINT_MACHINE_CODE
        
        mov eax, 0
        jmp TERMINATE_PROGRAM
        
        
    PARSE_IMMEDIATE:
        mov r10, [RSI]
        mov rcx, [RSI + 8]
        mov r9, 0
        mov r8, 10
        mov rax, 0
        
        
        PARSE_IMMEDIATE_LOOP:
            cmp r9, rcx
            je .STOP_PARSE_IMMEDIATE_LOOP
            
            movzx r11, byte[r10 + r9]
            sub r11, '0'
            mul r8
            jc .OVERFLOW
            add rax, r11
            jc .OVERFLOW
            
            add r9,1
            jmp PARSE_IMMEDIATE_LOOP
            
            .STOP_PARSE_IMMEDIATE_LOOP:
                clc
                ret
                
            .OVERFLOW:
                stc
                ret
        
        
    PARSER_ERROR:
        lea rdx, [rel msg_error]
        mov r8d, msg_error_length
        
        CALL PRINT_BYTES
        
        mov eax, 1
        jmp TERMINATE_PROGRAM

 
ENCODE_MOV:
    
    mov qword [rel machine_code_size], 10
    
    lea rdi, [rel machine_code]
    movzx eax, byte [rel destination_register]
    
    shr eax, 3
    or eax, 0x48
    mov [rdi], al
    
    movzx eax, byte [rel destination_register]
    and eax, 7
    or eax, 0xB8
    mov [rdi + 1], al
    
    mov rax, [rel immediate_value]
    mov [rdi + 2], rax
 
    ret

ENCODE_REG_REG:
    mov qword [rel machine_code_size], 3
    lea rdi, [rel machine_code]
    
    mov eax, 0x48
    movzx ecx, byte [rel source_register]
    shr ecx, 3
    shl ecx, 2
    or eax, ecx
    
    movzx ecx, byte [rel destination_register]
    shr ecx, 3
    or eax, ecx
    
    mov [rdi], al
    
    mov [rdi + 1], r8b
    
    mov eax, 0xC0
    
    movzx ecx, byte [rel source_register]
    and ecx, 7
    shl ecx, 3
    or eax, ecx
    
    movzx ecx, byte [rel destination_register]
    and ecx, 7
    or eax, ecx
    
    mov [rdi + 2], al
    
    ret
    
ENCODE_ZERO_OPERANDS:
    mov al, [rel instruction_opcode]
    mov [rel machine_code], al
    
    mov qword [rel machine_code_size], 1
    ret
        
        
ENCODE_MOV_REGISTER:
    mov r8b, 0x89
    jmp ENCODE_REG_REG

ENCODE_ADD_REGISTER:
    mov r8b, 0x01
    jmp ENCODE_REG_REG


ENCODE_NOP:
    mov byte[rel machine_code], 0x90
    mov qword [rel machine_code_size], 1
    ret
    
ENCODE_RET:
    mov byte [rel machine_code], 0xC3
    mov qword [rel machine_code_size], 1
    ret

PRINT_MACHINE_CODE:
    sub rsp, 40
    
    lea r10, [rel machine_code]
    lea r11, [rel hex_output]
    lea r8, [rel HEX_DIGITS]
    
    mov rcx, 0
    
    .PRINT_LOOP:
    
        cmp rcx, [rel machine_code_size]
        je .DONE
        
        movzx eax, byte [r10 + rcx]
        mov edx, eax
        
        shr eax, 4
        and edx, 0x0F
        
        mov al , [r8 + rax]
        mov dl , [r8 + rdx]
        
        mov [r11], al
        mov [r11 + 1], dl
        mov byte [r11 + 2], ' '
        
        
        add r11, 3
        add rcx, 1
        jmp .PRINT_LOOP
    
    
    
    .DONE:
        lea rdx, [rel hex_output]
        mov r8d, [rel machine_code_size]
        imul r8d, 3
        dec r8d
        CALL PRINT_BYTES
        
        lea rdx, [rel newline]
        mov r8d, 2
        CALL PRINT_BYTES
        
        add rsp, 40
        ret


TO_UPPER:
    cmp al , 'a'
    jb .DONE
        
    cmp al, 'z'
    ja .DONE
    
    sub al, 32
        
    .DONE:
        ret

        
INSTRUCTION_TABLE:

    db 3, "MOV", 0,    0x89, 2, 0
    db 3, "ADD", 0,    0x01, 2, 0
    db 3, "SUB", 0,    0x29, 2, 0
    db 3, "AND", 0,    0x21, 2, 0
    db 2, "OR",  0, 0, 0x09, 2, 0
    db 3, "XOR", 0,    0x31, 2, 0
    db 3, "CMP", 0,    0x39, 2, 0
    db 4, "TEST",      0x85, 2, 0
    db 3, "NOP", 0,    0x90, 0, 0
    db 3, "RET", 0,    0xC3, 0, 0

    INSTRUCTION_SIZE equ 8
    INSTRUCTION_COUNT equ ($ - INSTRUCTION_TABLE) / INSTRUCTION_SIZE
    
RESOLVE_MNEMONIC:
   
    mov r9, 0
    
    .RESOLVE_LOOP:
        lea rdi, [rel INSTRUCTION_TABLE]
        lea rdi, [rdi + r9 * 8]
        
        cmp r9, INSTRUCTION_COUNT
        jae .NOT_FOUND
        
        movzx r8, byte[rdi]
        lea rdx, [rdi + 1]
        
        CALL COMPARE_TOKEN
        
        cmp eax, 1
        je .RETURN_INDEX
        
        add r9, 1
        jmp .RESOLVE_LOOP
        
        .RETURN_INDEX:
         mov rax, rdi
         ret
         
        .NOT_FOUND:
         mov eax, 0
         ret
        

REGISTER_TABLE:
    db 3, "RAX"
    db 3, "RCX"
    db 3, "RDX"
    db 3, "RBX"
    db 3, "RSP"
    db 3, "RBP"
    db 3, "RSI"
    db 3, "RDI"
    db 2, "R8",0
    db 2, "R9",0
    db 3, "R10"
    db 3, "R11"
    db 3, "R12"
    db 3, "R13"
    db 3, "R14"
    db 3, "R15"
    
    REGISTER_COUNT equ 16
    REGISTER_SIZE  equ 4
    
RESOLVE_REGISTER:
    mov r9, 0
    
    RESOLVE_REGISTER_LOOP:
        lea rdx, [rel REGISTER_TABLE]
        lea rdx, [rdx + r9 * 4]
        
        movzx r8, byte[rdx]
        inc rdx
        
        CALL COMPARE_TOKEN
        
        cmp eax, 1
        je .RETURN_INDEX
        
        add r9, 1
        
        cmp r9, 16
        jb RESOLVE_REGISTER_LOOP
        
        jmp .RESOLVE_REGISTER_ERROR
        
        .RETURN_INDEX:
            mov eax, r9d
            ret
            
            
        .RESOLVE_REGISTER_ERROR:
            mov eax, -1
            ret
    
        

TERMINATE_PROGRAM:
    add rsp, 40
    pop rdi
    pop rsi
    ret

    
    
    