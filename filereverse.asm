section .data
    SYS_EXIT           equ 60
    SYS_OPEN           equ 2
    SYS_CLOSE          equ 3
    SYS_FSTAT          equ 5
    SYS_MMAP           equ 9
    SYS_MUNMAP         equ 11
    SYS_MSYNC          equ 26
    OPEN_READWRITE     equ 2
    PROT_READWRITE     equ 3
    MMAP_SHARED        equ 1
    MSYNC_SYNC         equ 4

section .bss
    bufor_do_fstat resb 144

section .text
global _start

_start:
        mov rdi, [rsp]                  ; rdi = argc
        lea rsi, [rsp+8]                ; rsi = &argv[0]
        ; sprawdza czy wywolano program z tylko jednym plikiem
        cmp rdi, 2
        jne _wyjdz_blad                 ; jesli nie, wyjdz

        mov rdi, [rsi + 8]              ; rdi = plik
        mov rsi, OPEN_READWRITE         ; otwieramy plik z trybem odczytu i zapisu
        xor rdx, rdx                    ; brak mozliwosci stworzenia pliku
        mov rax, SYS_OPEN
        syscall                         ; otwracie pliku

        test rax, rax                   ; otwarto poprawnie?
        js _wyjdz_blad                  ; jesli rax < 0, blad - wyjdz

        push r12
        push r13
        mov r12, rax                    ; r12 = deskryptor pliku

        mov rdi, rax                    ; rdi = deskryptor pliku
        lea rsi, [rel bufor_do_fstat]   ; miejsce zapisu fstat
        mov rax, SYS_FSTAT
        syscall                         ; wywolujemy sys_fstat
        test rax, rax
        js _wyjdz_blad_pop

        mov r13, [bufor_do_fstat + 48]  ; r13 = rozmiar pliku w bajtach

        cmp r13, 2
        jl _wyjdz_sukces                ; jesli rozmiar pliku < 2, wyjdz z sukcesem

        ; MMAP
        xor rdi, rdi                    ; preferowany adres = NULL
        mov rsi, r13                    ; rozmiar pliku
        mov rdx, PROT_READWRITE         ; ochrona pamieci 
        mov r10, MMAP_SHARED            ; r10 = flaga (mapowanie publiczne)
        mov r8, r12                     ; r8 = deskryptor pliku
        xor r9, r9                      ; r9 = offset pliku
        mov rax, SYS_MMAP
        syscall

        test rax, rax                   ; rax < 0?
        js _wyjdz_blad_pop              ; jesli tak, wyjdz
        mov r11, rax                    ; r11 = zmapowany adres
        xor r8, r8                      ; r8 = 0 (lewy wskaznik na bajty w pliku)
        mov r9, r13
        dec r9                          ; r9 = rozmiar_pliku - 1
        
        cmp r13, 16
        jl _petla_odwroc_bajty_pojedynczo ; jesli rozmiar pliku jest mniejszy niz 16 bajty czyli dwa slowa 64 bitowe, to nie mozemy zastosowac algorytmu zamieniajacego bajty calymi slowami 8-mio bajtowymi
        ; wpp stosujemy algorytm zamieniajacy slowa 64 bitowe, zatem zaczynamy od prawego wskzanika == rozmiar_pliku - 8
        sub r9, 7                       ; r9 = rozmiar pliku - 8 (prawy wskaznik na bajty w pliku)

    _petla_odwroc_bajty_slowami:
        ; bierze całe słowa 8 bajtowe, odwraca je wzgledem samych siebie, a nastepnie zamienia lewy z prawym
        ; r8 - lewy wskazanik | r9 - prawy wskaznik | r11 - adres zmapowanego pliku |
        mov rax, [r11 + r8]             ; rax = lewe qsłowo
        mov rcx, [r11 + r9]             ; rcx = prawe qsłowo
        bswap rax                       ; odwraca względem siebie
        bswap rcx
        mov [r11 + r8], rcx             ; zamienia miejscami
        mov [r11 + r9], rax
        
        add r8, 8                       ; lewy wskaznik += 8
        sub r9, 8                       ; prawy wskaznik -= 8

        mov rax, r9
        sub rax, r8                     ; rax = prawy wskaznik - lewy wskaznik
        cmp rax, 8                      ; jesli rax >= 8 (bajty), to kontynnuj algorytm zamiany slowami
        jge _petla_odwroc_bajty_slowami

        add r9, 7                       ; prawy wskaznik += 7

    _petla_odwroc_bajty_pojedynczo:
        ; bierze pojedyczne bajty z lewego i prawego konca, a nastepnie zamienia je
        ; r8 - lewy wskazanik | r9 - prawy wskaznik | r11 - adres zmapowanego pliku | 
        cmp r8, r9
        jge _msync_i_munmap             ; jesli wskazniki sie spotkaly, koniec

        mov al, [r11 + r8]
        mov cl, [r11 + r9]
        mov [r11 + r8], cl
        mov [r11 + r9], al

        inc r8
        dec r9
        jmp _petla_odwroc_bajty_pojedynczo

   _msync_i_munmap:
        push r11                        ; zapisz adres
        ; --- synchronizacja pamieci ---
        mov rdi, r11                    ; rdi = adres poczatku mapowania pliku
        mov rsi, r13                    ; rsi = rozmiar pliku
        mov rdx, MSYNC_SYNC
        mov rax, SYS_MSYNC
        syscall
        test rax, rax
        js _wyjdz_blad_pop              ; jesli blad, przejdz do obslugi bledu

        pop r11                         

        ; --- zwolnij pamiec ---
        mov rdi, r11                    ; rdi = adres poczatku mapowania pliku
        mov rsi, r13                    ; rsi = rozmiar pliku
        mov rax, SYS_MUNMAP
        syscall
        test rax, rax
        js _wyjdz_blad_pop              ; jesli blad, przejdz do obslugi bledu

    _wyjdz_sukces:
        mov rdi, r12                    ; rdi = deskryptor pliku
        mov rax, SYS_CLOSE              ; zamkniecie pliku
        syscall
        pop r13
        pop r12
        mov rdi, 0                      ; sukces 0
        mov rax, SYS_EXIT
        syscall

    _wyjdz_blad_pop:
        mov rdi, r12                    ; rdi = deskryptor pliku
        mov rax, SYS_CLOSE              ; zamkniecie pliku
        syscall
        pop r13
        pop r12
    
    _wyjdz_blad:
        mov rdi, 1                      ; kod bledu 1
        mov rax, SYS_EXIT
        syscall