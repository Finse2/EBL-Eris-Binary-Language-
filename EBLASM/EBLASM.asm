extern GetStdHandle
extern WriteFile


section .data
    source db "mov R15, 25", 0
    newline db 13, 10
   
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

    
section .text
global main

main:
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
        jmp TERMINATE_PROGRAM 
                        

PRINT_TOKENS:
mov ecx, -11
CALL GetStdHandle
mov [rel stdout_handle], rax
lea rsi, [rel tokens]

PRINT_LOOP:
    cmp qword [rsi + 16], TOKEN_EOF
    je TERMINATE_PROGRAM
    
    mov rdx, [rsi]
    mov r8d, [rsi + 8]
    CALL PRINT_BYTES
    
    lea rdx, [rel newline]
    mov r8d, 2
    CALL PRINT_BYTES
    
    add rsi, TOKEN_SIZE
    jmp PRINT_LOOP


jmp TERMINATE_PROGRAM


PRINT_BYTES:
    sub rsp, 40
    
    mov rcx, [rel stdout_handle]
    lea r9, [rel bytes_written]
    mov qword [rsp + 32], 0
    
    CALL WriteFile
    
    add rsp, 40
    ret

TERMINATE_PROGRAM:
    add rsp, 40
    pop rdi
    pop rsi
    xor eax, eax
    ret
    
    
    
    