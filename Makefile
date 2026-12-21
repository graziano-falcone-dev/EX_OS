# ! CIO' CHE LA COSTRUZIONE PRODUCE STA FUORI DAL PROGETTO, in <home
# dell'utente>/ex_os: build, build-64, dischi, cross_build, i risultati delle
# prove di carico (22/11/2026, l'utente: in MEGA solo i sorgenti, le ISO finite
# e i netinst; niente collegamenti, MEGA li da' per errore). tools/fuori.sh
# trova l'utente (anche sotto sudo) e crea le cartelle; EXOS_FUORI=/altrove le
# manda altrove. Prima di ogni altra riga: tutto il resto la usa.
# Si chiama con sh: MEGA toglie il +x.
EXOS_FUORI  := $(shell sh tools/fuori.sh)
export EXOS_FUORI

# stage2 of the 64-bit build refuses a CPU without long mode, on screen
STAGE2_64 = $(if $(filter x86_64,$(ARCH)),-DRICHIEDE64)
# =============================================================================
# Makefile
# EX-OS — Extensible Operating System
#
# Copyright (C) 2025 Graziano Falcone <exagonx@hotmail.com>
#
# SPDX-License-Identifier: GPL-2.0-or-later
# This file is part of EX-OS, distributed under the GNU GPL v2.
# See the LICENSE file in the project root for the full license text.
#
# FIX BUG #1: Il kernel è linkato come ELF32 (necessario per GDB, simboli,
# e relocation) ma Stage 2 lo carica come flat binary a 0x100000.
# Aggiunto step objcopy: kernel.elf → kernel.bin (binario flat).
# Stage 2 salta a KERNEL_LOAD_ADDR = 0x100000 che ora è il primo byte
# eseguibile (kernel_entry in entry.asm), non l'header ELF.
# =============================================================================

# --- Toolchain ----------------------------------------------------------------
# CROSS := i686-linux-gnu  # cross-compiler (opzionale)
CROSS_LD_EMU := elf_i386

CC      := gcc
LD      := ld
OBJCOPY := objcopy
OBJDUMP := objdump
NM      := nm
AS      := nasm

# --- Flag di compilazione -----------------------------------------------------
# =============================================================================
# ! LA CPU DI BASE E' IL PENTIUM 133 MMX, E IL COMPILATORE DEVE SAPERLO.
#
# Senza -march, GCC usa il suo default — i686 — ed emette `cmov`, che e' del
# Pentium PRO. Misurato il 17 agosto 2026: 591 cmov sparse nei binari. Su un
# Pentium MMX quelle istruzioni non esistono, e il sistema si sarebbe fermato
# con un'eccezione di istruzione non valida al primo programma.
#
# ! ERA UNA SCELTA DICHIARATA E NON APPLICATA. La CPU di base si era decisa;
# il compilatore continuava a produrre per un'altra. Un requisito che nessuno
# verifica non e' un requisito — per questo c'e' anche il bersaglio
# `verifica-cpu`, che rilegge i binari e ferma la costruzione se ci ritrova
# istruzioni oltre la base.
#
# -mtune=pentium-mmx e non solo -march: `march` dice COSA si puo' usare,
# `mtune` dice PER CHI ordinare le istruzioni. Sulla stessa CPU la seconda si
# paga in prestazioni, non in compatibilita'.
# =============================================================================
CPU_BASE := -march=pentium-mmx -mtune=pentium-mmx

CFLAGS := -m32 $(CPU_BASE) \
           -ffreestanding \
           -fno-builtin \
           -fno-stack-protector \
           -fno-pic \
           -Wall \
           -Wextra \
           -O2 \
           -g \
           -std=c11

CFLAGS += -fno-pie -fno-PIE

# -I drivers/kbd serve al TTY in-kernel: include kbd_proto.h, il protocollo
# IPC condiviso con il driver tastiera ring3 (drivers/kbd/kbd.c).
CFLAGS += -I kernel/include \
          -I lib/include \
          -I drivers/tty \
          -I drivers/kbd

LDFLAGS := -m $(CROSS_LD_EMU) \
            -nostdlib \
            --orphan-handling=discard

ASFLAGS_BIN   := -f bin
ASFLAGS_ELF   := -f elf32 -g

# --- Directory ----------------------------------------------------------------
# =============================================================================
# ! ARCH: PER QUALE MACCHINA SI COSTRUISCE (10 ottobre 2026)
#
# i386 (di serie) e' il sistema di sempre, e senza dire niente NON CAMBIA
# NULLA: stesse directory, stessi comandi, stessi binari. x86_64 e' la
# versione a 64 bit che nasce accanto, dallo stesso sorgente: avra' le sue
# directory (build-64, dist/netinst_64) per non mescolare binari che non sono
# intercambiabili. Oggi a 64 bit si costruisce solo cio' che e' gia' stato
# portato: un bersaglio che non lo e' si ferma e lo dice (vedi `solo-i386`).
# =============================================================================
ARCH ?= i386
ifeq ($(filter $(ARCH),i386 x86_64),)
$(error ARCH=$(ARCH) non la conosco: i386 oppure x86_64)
endif
ifeq ($(ARCH),x86_64)
ifneq ($(filter-out arch-dice kernel64-prova kernel64-sondaggio kernel64 utente64 iso64 usb64 chiave64 tools64 netinst64 netinst-src pulisci64 ambiente-stato psl-tabella acpi-mod64,$(or $(MAKECMDGOALS),all)),)
$(error ARCH=x86_64: questo bersaglio non e' ancora portato a 64 bit. Quelli che ci sono: iso64 netinst64 tools64 kernel64 kernel64-prova kernel64-sondaggio arch-dice psl-tabella)
endif
endif
# psl-tabella: host-made headers in build/generati, the same for both widths;
# tools/costruisci-utente64.sh asks for it with ARCH=x86_64 in the environment

# ! `make` DA SOLO DEVE RESTARE `make all`. I bersagli qui sotto stanno in cima
# al file, e make prende come predefinito il PRIMO che incontra: senza questa
# riga un `make` senza argomenti stamperebbe «ARCH=i386» e basta (successo
# davvero, il 10 ottobre 2026, per dieci minuti).
.DEFAULT_GOAL := all

# ! WHAT IS MISSING IS SAID BEFORE STARTING, WITH THE COMMAND THAT FIXES IT
# (25 October 2026, the user: «make sure the Makefile warns about every
# missing part, suggesting which command or script to run»). The list of
# parts, their tests and their remedies is ONE: tools/ambiente.sh. Here it is
# asked about the targets on the command line (`make` alone is `make all`):
# an indispensable part missing stops make before the first compilation
# instead of an hour later; an optional one is a warning, and the target goes
# on as before. Once per command: the sub-makes inherit AMBIENTE_VISTO.
# `make ambiente-stato` lists every part, present or not.
AMBIENTE_BERSAGLI := all iso iso-exos iso64 utente64 kernel64 tools64 netinst netinst64 usb usb64
# ! QUICKJS SI SCARICA DA SOLO, MA CHIEDENDO (19 December 2026, the user: «who
# downloads the repository from scratch must be able to rebuild everything»).
# Its sources are not in the repository (.gitignore): when the tree is missing
# or not adapted, tools/quickjs-exos/prendi.sh asks for confirmation, clones
# the official quickjs-ng at a fixed tag and runs applica.py. Before the check
# of ambiente.sh, so that a "yes" lets that check pass. Same targets as the
# QuickJS entries of tools/ambiente.sh. `make quickjs-prendi` does it alone.
QUICKJS_DIR       ?= quickjs
QUICKJS_BERSAGLI  := all iso iso-exos iso64 utente64 netinst netinst64
ifndef AMBIENTE_VISTO
ifneq ($(filter $(QUICKJS_BERSAGLI),$(or $(MAKECMDGOALS),all)),)
ifneq ($(shell grep -qs __EXOS__ $(QUICKJS_DIR)/cutils.h && [ -f $(QUICKJS_DIR)/quickjs.c ] && echo pronto),pronto)
$(if $(filter 0,$(shell bash tools/quickjs-exos/prendi.sh $(QUICKJS_DIR) >&2; echo $$?)),,\
  $(error QuickJS non e' pronto in '$(QUICKJS_DIR)': vedi i messaggi qui sopra (o tools/quickjs-exos/leggimi.md)))
endif
endif
# ! I CLONI DEI SORGENTI DI TERZI SI PRENDONO CHIEDENDO (19 December 2026, the
# user: «make iso e make iso64 dovrebbero chiedere se procedere al clone dei
# sorgenti di terzi mesa, php ecc»). The git clones at the root (mesa/,
# php-src/, httpd/... tools/sorgenti-terzi.txt and tools/cloni.txt) are not in
# the repository: when one is missing or lost its .git, tools/ripara-cloni.sh
# -chiedi lists what it would do and asks (s all, u one by one, N none). They
# are optional: a "no" or no terminal, and make goes on. CLONI_SI=1 answers
# yes in advance, CLONI_NO=1 does not ask.
# ! EVERY TARGET THAT REPORTS THEM ASKS (the user, the same day: «make deve
# chiedere se puo eseguirlo automaticamente» - make tools64 only printed the
# remedy): the same targets as the clones' entry of tools/ambiente.sh.
# ! AND EVERY MAKE, `make` ALONE TOO (21 December 2026, the user: «quando
# viene eseguito make [...] lo clona se e' un sorgente», answer "Tutti").
CLONI_BERSAGLI    := $(AMBIENTE_BERSAGLI)
ifneq ($(filter $(CLONI_BERSAGLI),$(or $(MAKECMDGOALS),all)),)
$(shell bash tools/ripara-cloni.sh -chiedi >&2)
endif
# ! OPENSSL SI COSTRUISCE DAL SUO CLONE (19 December 2026, the user: «da make
# manca OpenSSL anche questo deve clonarlo metterlo in git ignore e
# costruirlo per compilare le iso»; built from the clone openssl/, for both
# CDs). After the clones' question: when the libraries the CD takes are
# missing, tools/openssl-exos/costruisci.sh 32 for make iso, 64 for make
# iso64. A failure is a warning: the CD is made without OpenSSL, as before.
# Without make's variables: OpenSSL's own make would take -n from them
# (seen: `make -n iso` left no library) and the jobserver of the outer one.
ifneq ($(filter iso,$(MAKECMDGOALS)),)
ifeq ($(wildcard $(EXOS_FUORI)/cross_build/openssl-build-exos/libcrypto.a),)
$(shell echo "OpenSSL a 32 bit: manca, lo costruisco dal clone openssl/ (tools/openssl-exos/costruisci.sh 32)" >&2; env -u MAKEFLAGS -u MFLAGS -u MAKELEVEL -u MAKEOVERRIDES bash tools/openssl-exos/costruisci.sh 32 >&2 || echo "! OpenSSL a 32 bit non costruito: il CD si fa senza" >&2)
endif
endif
ifneq ($(filter iso64,$(MAKECMDGOALS)),)
ifeq ($(wildcard $(EXOS_FUORI)/cross_build/openssl-build-exos64/libcrypto.a),)
$(shell echo "OpenSSL a 64 bit: manca, lo costruisco dal clone openssl/ (tools/openssl-exos/costruisci.sh 64)" >&2; env -u MAKEFLAGS -u MFLAGS -u MAKELEVEL -u MAKEOVERRIDES bash tools/openssl-exos/costruisci.sh 64 >&2 || echo "! OpenSSL a 64 bit non costruito" >&2)
endif
endif
# ! FREEBASIC'S SOURCES ARE FETCHED BY THEMSELVES, ASKING (19 December 2026,
# the user: «manca il sorgente di freebasic sembra che non ha scaricato
# l'ultima versione 1.10.1»). Only `make iso` uses the tree (the 64-bit side
# builds from cross_build/fb64/albero): when freebasic/FreeBASIC-VER-source-
# bootstrap is missing, tools/freebasic-exos/prendi.sh asks, downloads the
# official package, checks its SHA-256 and unpacks it. Here, before
# tools/ambiente.sh looks for it and before FB_SORGENTI's $(wildcard) first
# runs, so that a "yes" is found; a tree there but without EX-OS's port
# (applica.py, bersaglio-exos-110.py) is adapted by the same script. The version is FB_VERSIONE's line further
# down, read from this file: still written in one place only. A "no": the
# CD's rule stops as before, with its message. FREEBASIC_SI=1 answers yes.
FB_VERSIONE_QUI   := $(or $(FB_VERSIONE),$(shell sed -n 's/^FB_VERSIONE *?= *//p' $(firstword $(MAKEFILE_LIST)) | head -1))
ifneq ($(filter iso,$(MAKECMDGOALS)),)
ifneq ($(shell grep -qs FB_COMPTARGET_EXOS freebasic/FreeBASIC-$(FB_VERSIONE_QUI)-source-bootstrap/src/compiler/fbc.bas FreeBASIC-$(FB_VERSIONE_QUI)-source-bootstrap/src/compiler/fbc.bas && echo pronto),pronto)
$(shell bash tools/freebasic-exos/prendi.sh $(FB_VERSIONE_QUI) >&2)
endif
endif
# ! WHAT IS MISSING IS MADE, ASKING (21 December 2026, the user: «se non
# trova un componente lo dichiara se e' installabile o lo clona se e' un
# sorgente cosi che possa costruire tutti gli strumenti per la creazione
# definitiva», «make deve fare tutto in autonomia e dire all'utente come
# risolvere delle mancanze tipo software mancanti»). tools/ambiente.sh
# -chiedi, for each target: the toolchain's sources (tools/prendi-sorgenti.sh,
# at the versions EX-OS's changes are for; a tree of another version is
# said, never forced), then the missing parts our scripts build (one question,
# then each in order), then the host's packages to install with sudo, in one
# line. It never stops make: the check after it does.
$(foreach b,$(filter $(AMBIENTE_BERSAGLI),$(or $(MAKECMDGOALS),all)),\
  $(shell $(if $(filter $(b),$(firstword $(filter $(AMBIENTE_BERSAGLI),$(or $(MAKECMDGOALS),all)))),,SORGENTI_NO=1) bash tools/ambiente.sh -chiedi $(b) >&2))
$(foreach b,$(filter $(AMBIENTE_BERSAGLI),$(or $(MAKECMDGOALS),all)),\
  $(if $(filter 0,$(shell bash tools/ambiente.sh -per $(b) >&2; echo $$?)),,\
    $(error 'make $(b)': mancano parti indispensabili, i rimedi sono qui sopra (tutto l'elenco: make ambiente-stato))))
export AMBIENTE_VISTO := 1
endif

.PHONY: arch-dice
arch-dice:
	@echo "ARCH=$(ARCH)"

# ==============================================================================
# @EXOS-64 — I SUPPORTI DELLA VERSIONE A 64 BIT
#
#     make iso64        dist/exos64.iso     il CD del sistema, avviabile
#     make tools64      (non ancora)        il CD degli strumenti
#     make netinst64    dist/netinst_64/    il repository per netupdate
#
# Sono i tre gemelli di iso-exos, iso e netinst. Si chiamano senza ARCH: il
# nome dice gia' per quale macchina, e ognuno rilancia make con ARCH=x86_64.
# exagonx/repo-update.sh -64 chiama questi.
#
# ! NIENTE DISCHETTI A 64 BIT (l'utente, 10 ottobre 2026: sui PC nuovi il
# lettore non c'e' piu'). I supporti sono il CD e la chiavetta; la chiavetta
# si fa installando da dentro EX-OS (come tools/mkusb.sh a 32 bit), quindi
# arriva quando a 64 bit ci sono la shell e `install`.
#
# ! iso64 FA UN CD CHE SI AVVIA FINO ALLA SHELL, con i comandi, i driver e la
# rete; non ha ancora la scrivania (ExWin) ne' i compilatori. Si riempie tappa
# per tappa (@EXOS-64), e le voci restano queste.
# ==============================================================================
.PHONY: iso64 tools64 netinst64
iso64:
	@[ -d $(EXOS_FUORI)/build/iso-exos ] || echo "! manca $(EXOS_FUORI)/build/iso-exos: senza 'make iso-exos' il CD a 64 bit non avra' kernel.cfg, manuali e caratteri"
	@$(MAKE) --no-print-directory ARCH=x86_64 utente64
	@$(MAKE) --no-print-directory ARCH=x86_64 kernel64
	@ls -la dist/exos64.iso

# La libc, i comandi di /bin e i driver a 64 bit: gli stessi sorgenti del
# 32 bit, in build-64/bin e build-64/drivers. Lo script dice quanti ne ha
# costruiti e quali no (vedi tools/costruisci-utente64.sh).
# LA CHIAVETTA USB, a 32 e a 64 bit: `make usb` e `make usb64`.
#
#     make usb                                   dist/exos-usb.img    (32 bit)
#     make usb64                                 dist/exos64-usb.img  (64 bit)
#     sudo make usb[64] DISPOSITIVO=/dev/sdX     e la scrive (chiede «confirm»)
#
# ! E' UN'IMMAGINE DI DISCHETTO DA 2,88 MB CARICATA TUTTA IN RAM, per tutte e
# due (l'utente, 10 ottobre 2026). L'avvio da USB di un disco installato non
# procede su una macchina vera: il BIOS carica il kernel, e il kernel non sa
# leggere la chiavetta finche' i driver USB non girano - e i driver stanno
# sulla chiavetta. Il BIOS invece una chiavetta con dentro un dischetto la
# avvia come un floppy, Stage 2 la copia in RAM, e da li' non serve piu'.
# Dentro: installazione minimale, rete, netupdate, driver e supporto USB.
# Provata dall'utente sul PC vero a 64 bit: si avvia e la shell funziona.
#
# I due caricatori si assemblano qui con DISCHETTO=288 (36 settori per traccia)
# e RAMDISCO=1; quelli di serie in build/ non cambiano. A scrivere e'
# tools/mkusb.sh, con i suoi controlli sul dispositivo.
# ! REGOLA DELL'UTENTE (14 ottobre 2026): LE CHIAVETTE CARICANO L'IMMAGINE
# TUTTA IN RAM, sempre. mkchiave.sh controlla il risultato e mkusb.sh rifiuta
# di scrivere qualunque altra cosa (tools/verifica-chiave.sh: misura da
# dischetto, settore di avvio, Stage 2 con RAMDISCO=1). La vecchia
# chiavetta-disco installata da QEMU, quella che sul PC vero non partiva,
# e' stata tolta da mkusb.sh.
USB_AVVIO = $(EXOS_FUORI)/build-64/avvio
define usb_caricatori
	@mkdir -p $(USB_AVVIO)
	$(AS) -f bin -DDISCHETTO=288 -DGEOMETRIA_BIOS bootloader/stage1/boot.asm -o $(USB_AVVIO)/stage1-288.bin
	$(AS) -f bin $(STAGE2_64) -DSVGAMODO=$(SVGA_MODO) -DRAMDISCO=1 -DDISCHETTO=288 -DGEOMETRIA_BIOS $(STAGE2_ASM_SRC) -o $(USB_AVVIO)/stage2-rd1-288.bin
	@chmod +x $(TOOLS_DIR)/mkchiave.sh $(TOOLS_DIR)/mkusb.sh
endef

.PHONY: usb64 chiave64 usb-caricatori
usb-caricatori:
	$(usb_caricatori)

chiave64: usb64
# ! DAL 14 OTTOBRE 2026 `make usb64` RICOSTRUISCE da se' kernel e programmi
# a 64 bit (make iso64) prima di comporre il dischetto: l'immagine e' sempre
# nuova. iso64 prende i file di dati da build/iso-exos: se manca, si fa prima.
# ! SOTTO sudo LA COSTRUZIONE GIRA COME L'UTENTE (COME_UTENTE), e solo la
# scrittura sulla chiavetta come root: `sudo make usb64 DISPOSITIVO=...`
# lasciava in build-64/ file di root, e la costruzione dopo, senza sudo, non
# poteva piu' riscriverli (14 ottobre 2026).
COME_UTENTE = $(if $(SUDO_USER),sudo -u $(SUDO_USER) -H env PATH="$(PATH)")
usb64:
	@[ -d $(EXOS_FUORI)/build/iso-exos ] || $(COME_UTENTE) $(MAKE) --no-print-directory iso-exos
	@echo "=== make usb64: ricostruisco kernel e programmi a 64 bit ==="
	@$(COME_UTENTE) $(MAKE) --no-print-directory iso64
	@$(COME_UTENTE) $(MAKE) --no-print-directory usb-caricatori
	@$(COME_UTENTE) env EXOS_ARCH=x86_64 $(TOOLS_DIR)/mkchiave.sh
	@if [ -n "$(DISPOSITIVO)" ]; then \
	    EXOS_ARCH=x86_64 EXOS_USB_IMMAGINE=dist/exos64-usb.img $(TOOLS_DIR)/mkusb.sh "$(DISPOSITIVO)"; \
	else \
	    echo "Per scriverla:  sudo make usb64 DISPOSITIVO=/dev/sdX"; \
	fi

.PHONY: utente64
utente64:
	@echo "=== EX-OS a 64 bit: libc, comandi, driver ==="
	@chmod +x $(TOOLS_DIR)/costruisci-utente64.sh
	@$(TOOLS_DIR)/costruisci-utente64.sh

netinst64: iso64
	@chmod +x $(TOOLS_DIR)/mknetinst.sh
	@ARCH=x86_64 $(TOOLS_DIR)/mknetinst.sh
	@[ ! -f $(EXOS_FUORI)/build-64/NON-ANCORA-UN-SISTEMA.txt ] || { echo ""; \
	    echo "! dist/netinst_64 c'e', ma NON e' da pubblicare:"; \
	    echo "  $$(cat $(EXOS_FUORI)/build-64/NON-ANCORA-UN-SISTEMA.txt)"; }

# tools64: the native gcc, g++, binutils, make and nasm for EX-OS 64-bit, on
# dist/exos64-tools.iso with the layout of the 32-bit tools CD (toolinst
# installs it). They are built by tools/gcc-exos/cross64.sh - more than an
# hour, so this target does not start it: it says so if they are missing.
tools64:
	@chmod +x $(TOOLS_DIR)/mktools64.sh
	@$(TOOLS_DIR)/mktools64.sh || { \
	    echo "tools64: build the toolchain first:"; \
	    echo "    nohup tools/gcc-exos/cross64.sh > $(EXOS_FUORI)/cross_build/cross64.log 2>&1 &"; exit 1; }

# --- @EXOS-64, tappa 1: il kernel arriva in modo a 64 bit --------------------
#
# ! SI COMPILA COL gcc DELL'HOST, in -m64, come il kernel a 32 bit si compila
# con -m32: non serve un compilatore incrociato. -mno-red-zone perche' un
# interrupt scrive sotto la pila senza chiedere; -mgeneral-regs-only perche'
# nel kernel i registri SSE non sono ancora salvati da nessuno.
#
# Il caricatore e' quello a 32 bit, tale e quale (build/stage1.bin e
# build/stage2.bin): vedi kernel/arch/x86_64/entry.asm.
#
#     make ARCH=x86_64 kernel64-prova     costruisce e fa dist/exos64-prove.iso
#     tools/prova_kernel64.sh             lo avvia in QEMU e guarda la seriale
K64_DIR := kernel/arch/x86_64
K64_OUT := $(EXOS_FUORI)/build-64
K64_CFLAGS := -m64 -ffreestanding -fno-pic -fno-pie -mno-red-zone -mgeneral-regs-only \
              -mcmodel=small -fno-stack-protector -fno-asynchronous-unwind-tables \
              -O2 -Wall -Wextra -Wpointer-to-int-cast -Wint-to-pointer-cast

K64_INC    := -Ikernel/include -Idrivers/tty -Idrivers/kbd -Idrivers/net
K64_COMUNI := kernel/arch/x86/kprintf.c kernel/arch/x86/memfun.c kernel/mm/pmm.c kernel/mm/kmalloc.c

.PHONY: kernel64-prova pulisci64
kernel64-prova:
	@echo "=== EX-OS a 64 bit, tappa 1: l'ingresso in long mode ==="
	@[ -f $(EXOS_FUORI)/build/stage1.bin ] && [ -f $(EXOS_FUORI)/build/stage2.bin ] || \
	    { echo "mancano $(EXOS_FUORI)/build/stage1.bin e $(EXOS_FUORI)/build/stage2.bin: prima 'make' (la versione a 32 bit)"; exit 1; }
	@mkdir -p $(K64_OUT)
	nasm -f elf64 $(K64_DIR)/entry.asm -o $(K64_OUT)/entry.o
	nasm -f elf64 $(K64_DIR)/isr64.asm -o $(K64_OUT)/isr64.o
	for f in main64 gdt64 idt64 colla64 paging64; do \
	    gcc $(K64_CFLAGS) $(K64_INC) -c $(K64_DIR)/$$f.c -o $(K64_OUT)/$$f.o || exit 1; \
	done
	@# I file COMUNI, gli stessi del kernel a 32 bit: man mano che la versione
	@# a 64 bit cresce, questa lista si allunga e colla64.c si accorcia.
	for f in $(K64_COMUNI); do \
	    gcc $(K64_CFLAGS) $(K64_INC) -c $$f -o $(K64_OUT)/$$(basename $$f .c).o || exit 1; \
	done
	ld -m elf_x86_64 -nostdlib -z max-page-size=4096 -T $(K64_DIR)/kernel64.ld \
	    $(K64_OUT)/entry.o $(K64_OUT)/main64.o $(K64_OUT)/gdt64.o $(K64_OUT)/idt64.o \
	    $(K64_OUT)/colla64.o $(K64_OUT)/paging64.o $(K64_OUT)/isr64.o \
	    $(patsubst %.c,$(K64_OUT)/%.o,$(notdir $(K64_COMUNI))) -o $(K64_OUT)/kernel.elf
	objcopy -O binary $(K64_OUT)/kernel.elf $(K64_OUT)/kernel.bin
	@# ! NIENTE DISCHETTI A 64 BIT: il supporto e' il CD (tools/mkiso64.sh)
	@chmod +x tools/mkiso64.sh
	@tools/mkiso64.sh prove
	@echo "[OK] $(K64_OUT)/kernel.bin ($$(stat -c%s $(K64_OUT)/kernel.bin) byte)"

pulisci64:
	rm -rf $(K64_OUT) dist/exos64.iso dist/exos64-prove.iso

# --- @EXOS-64, tappa 2: quanto manca al kernel comune per compilare a 64 bit --
#
# Non costruisce niente: compila ogni sorgente del kernel a 64 bit SOLO per
# sentire che cosa dice il compilatore, e fa il conto file per file. «errori»
# sono le cose che non compilano; «indirizzi» sono i punti in cui un puntatore
# passa per un intero di un'altra misura - a 32 bit innocui, a 64 un indirizzo
# tagliato a meta'. La tappa e' finita quando le due colonne sono a zero per
# tutto cio' che non sta in kernel/arch/x86 (quello si riscrive, non si pulisce).
#
#     make ARCH=x86_64 kernel64-sondaggio
# ! I REGISTRI DEL CONTEGGIO NON STANNO IN build-64/, che va in git: stanno in
# /tmp. Sono carta da buttare, si rifanno a ogni giro.
K64_SONDA := /tmp/exos-sondaggio64
# ! QUESTI NON SI PULISCONO, SI RISCRIVONO: sono il processore a 32 bit messo
# per iscritto - le tabelle dei segmenti e degli interrupt, la paginazione a
# due livelli, l'avvio degli altri processori. La versione a 64 bit avra' i
# suoi in kernel/arch/x86_64, dietro le stesse interfacce (paging.h, idt.h...).
K64_RISCRIVERE := kernel/arch/x86/gdt.c kernel/arch/x86/idt.c
.PHONY: kernel64-sondaggio
kernel64-sondaggio:
	@mkdir -p $(K64_SONDA)
	@te=0; ti=0; fe=0; \
	for f in $$(find kernel -name '*.c' | grep -v arch/x86_64 | grep -v -x -F "$$(printf '%s\n' $(K64_RISCRIVERE))" | sort); do \
	    o=$(K64_SONDA)/$$(echo $$f | tr '/' '_').log; \
	    gcc $(K64_CFLAGS) -Ikernel/include -Ikernel -Idrivers/net -Idrivers -Idrivers/tty -Idrivers/kbd -Ilib/include \
	        -c -o /dev/null $$f > $$o 2>&1; \
	    e=$$(grep -c ' error: \| Error: ' $$o); \
	    i=$$(grep -c 'pointer-to-int-cast\|int-to-pointer-cast\|incompatible-pointer-types' $$o); \
	    [ $$e -gt 0 ] || [ $$i -gt 0 ] && printf '  %-34s errori %3d  indirizzi %3d\n' $$f $$e $$i; \
	    te=$$((te + e)); ti=$$((ti + i)); [ $$e -gt 0 ] || [ $$i -gt 0 ] && fe=$$((fe + 1)); \
	done; \
	echo "  ---"; \
	echo "  $$fe file da sistemare: $$te errori, $$ti indirizzi"; \
	echo "  (fuori dal conto, da riscrivere per i 64 bit: $(K64_RISCRIVERE))"; \
	echo "  (i particolari: $(K64_SONDA)/)"

BUILD_DIR   := $(EXOS_FUORI)/build
DIST_DIR    := dist
BOOT_DIR    := bootloader
KERNEL_DIR  := kernel
DRIVER_DIR  := drivers
LIB_DIR     := lib
BIN_DIR     := bin
TOOLS_DIR   := tools
BOOT_DIR2   := bootloader

BUILD_STAGE1  := $(BUILD_DIR)/stage1
BUILD_STAGE2  := $(BUILD_DIR)/stage2
BUILD_KERNEL  := $(BUILD_DIR)/kernel
BUILD_DRIVERS := $(BUILD_DIR)/drivers
# Driver che NON vanno sul floppy ma solo sul CD EX-OS. La separazione è
# una directory e non un filtro nella regola del floppy perché
# tools/mkfloppy.sh prende tutto quello che trova in build/drivers/: un
# elenco di esclusioni lì dentro sarebbe una lista da ricordarsi di
# aggiornare ogni volta, e il floppy si riempirebbe il giorno che
# qualcuno se ne dimentica.
BUILD_DRIVERS_CD := $(BUILD_DIR)/drivers-cd
BUILD_BIN     := $(BUILD_DIR)/bin
# Programmi che vanno solo sul CD, stessa ragione di BUILD_DRIVERS_CD.
BUILD_BIN_CD  := $(BUILD_DIR)/bin-cd

# --- Header di protocollo condivisi -------------------------------------------
# ! DEFINITI QUI E NON ACCANTO ALLA REGOLA CHE LI PRODUCE. Le prerequisite
# di una regola vengono espanse quando make LEGGE la riga: una variabile
# definita piu' sotto risulta vuota, la dipendenza sparisce senza un
# errore, e modificare il protocollo smette di ricompilare i client. Ci
# sono gia' cascato con questi due — netdetect e nettest includono
# pci_proto.h e net_proto.h ma le loro regole stanno prima di quelle dei
# driver che li definivano.
# Tutto cio' che finisce dentro l'immagine floppy. Serve come PREREQUISITA
# della regola `floppy`, quindi va definita QUI e non accanto a quella
# regola: le prerequisite si espandono quando make legge la riga, e una
# variabile definita piu' sotto risulterebbe vuota — che e' esattamente il
# difetto che questa riga esiste per chiudere.
#
# =============================================================================
# ! COSA VA SUL FLOPPY, E COSA NO
#
# Il floppy porta il SISTEMA: avviarsi, preparare un disco, installarsi,
# leggere e scrivere file. Partizionatore (fdisk), formattatore (mkfs),
# controllore (chkdsk), montaggio, installatore, editor. Il driver del
# floppy e quello della tastiera, che servono a partire.
#
# ! I DRIVER AGGIUNTIVI NON CI VANNO — vanno sul CD di EX-OS. Rete
# (pci, ne2k, pcnet, ip) e tutto cio' che verra' dopo si costruiscono in
# $(BUILD_DRIVERS_CD), che il floppy non guarda nemmeno.
#
# Non e' una preferenza: in 1.44 MB non ci stanno, e il modo in cui non ci
# stanno e' il peggiore. mcopy fallisce a meta' dell'elenco, l'immagine
# resta priva di qualche file scelto dall'ordine alfabetico, e il sistema
# si avvia fino al punto in cui gli serve quello che manca. Per questo
# `make verify` controlla la regola invece di fidarsi.
#
# Il CD-ROM non ha un driver in /dev: ATAPI e ISO 9660 stanno DENTRO il
# kernel (kernel/block/atapi.c, kernel/fs/iso9660.c), perche' il kernel
# deve poterci montare la radice prima che esista un processo.
# =============================================================================
PROGRAMMI_FLOPPY := shell id date_prog chmod shutdown ls mem stack ps_prog kill_prog usb_prog system_prog disk fdisk mkfs mkswap trunc chkdsk rename rm_prog mv_prog uname_prog mount_prog cp_prog install_prog textline mkdir_prog rmdir_prog delete_prog hwconfig hwinfo cmp_prog toolinst login sudo keymap libc testo fdprova mouse_prog kbd_drv svga_drv vgaprova_drv \
                    pci_drv mouseser_drv uhci_drv xhci_drv

# =============================================================================
# ! DOVE VA OGNI PROGRAMMA — SI DICHIARA QUI, E NON C'E' UN ALTROVE
#
# Tre destinazioni, e ognuna risponde a una domanda diversa:
#
#   PROGRAMMI_FLOPPY   il SISTEMA DI BASE. Ci sta in 1.44 MB e serve a
#                      partire, preparare un disco, installarsi, leggere e
#                      scrivere file. Finisce sul floppy E sul CD di EX-OS:
#                      il CD e' un superinsieme del floppy, non un'altra
#                      cosa.
#
#   PROGRAMMI_CD       il resto del SISTEMA OPERATIVO: rete (netdetect,
#                      ping, ftp, telnet, dhcp, host...) e utilita' che sul
#                      floppy non ci stanno o non avrebbero senso senza i
#                      driver che sul floppy non ci stanno. Solo su
#                      dist/exos.iso.
#
#   il CD degli strumenti  i LINGUAGGI: gcc, g++, cpp, cc1, fbc, as, ld,
#                      libstdc++, OpenSSL. Non si dichiarano qui perche'
#                      non si costruiscono qui — sono binari per i386-exos
#                      prodotti fuori da questo Makefile, e la loro regola
#                      sta nel blocco di dist/exos-tools.iso.
#
# ! UN PROGRAMMA NUOVO VA AGGIUNTO A UNA DELLE DUE LISTE, SEMPRE. Non
# esiste la terza possibilita' «per adesso lo lascio fuori»: un sorgente
# sotto bin/ che non e' in nessuna lista non viene compilato e non finisce
# su nessuna immagine, e nessuno se ne accorge finche' non lo cerca sulla
# macchina. E' successo con bin/xcp/, rimasto fuori da tutto per mesi.
# `make verifica-programmi` — che le due ISO eseguono da sole — confronta
# le liste con il contenuto di bin/ e si ferma dicendo quali mancano.
# =============================================================================
PROGRAMMI_CD := sync_prog guardia polltest modulo wifid extaskbar prova64 sha256sum cattura grep readlink aggiungi dmesg smpprova cpu ahci cdinstall swaptest libctest filiprova hello netdetect nettest ping ipcfg dhcp host tcptest tcpserv crypttest ftp ftpswap soccorso scarica telnet telnetd sshd senderror netspeed xcp winprova exwincmd audio netupdate wifi blkscan automount eject gpm fbprova memprova gfedit zip_prog tar_prog runbas_prog shmtest help_prog kbprova nice_prog renice_prog traccia_prog ln_prog
# Le applicazioni grafiche non stanno in PROGRAMMI_CD: hanno un albero loro.
PROGRAMMI_EXWIN := exwin_so exdlg_so excodice_so exsuono_so exzip_so exdb_so eximg_so exfont_so exhttp_so exhtml_so excss_so exjs_so exdom_so wserver pm filemgr exeditor term fontprova finestreprova orologio accesso exbrowser exide archivi calctor pennello immagini exklondike exspider excell exmajong exgo explayer exvolume exwifi risorse exirc expackage exilla exbird exoffice vlcapri scegli salvaschermo

# I driver, con la stessa regola dei programmi. Quelli di base stanno gia'
# dentro PROGRAMMI_FLOPPY (floppy_drv, kbd_drv): sul floppy servono a
# partire. Gli altri sono il resto del sistema e vanno solo sul CD.
#
# ! pcnet_drv NON ERA IN NESSUNA LISTA fino ad agosto 2026: si costruiva
# solo di rimbalzo, perche' la ricetta di exos.iso lo nominava fra le
# proprie prerequisite. `make all` non lo faceva, e chi costruiva senza
# passare dalla ISO si ritrovava un driver in meno senza un messaggio.
DRIVER_CD := ar5k_drv wifisim_drv fetta_drv ne2k_drv pcnet_drv sis900_drv cardbus_drv e1000_drv nforce_drv nv50_drv nv40_drv bga_drv vmsvga_drv cpufreq_drv dpms_drv lpt_drv rtl8169_drv ip_drv sb_drv es1371_drv ac97_drv hdaudio_drv sonda_drv mappa_drv ramdisk_drv ehci_drv ohci_drv floppy_drv sis_drv

# I driver che sul floppy NON devono comparire. Serve a `make verify`.
DRIVER_SOLO_CD := ar5k.drv pci.drv ne2k.drv pcnet.drv nforce.drv nv50.drv nv40.drv bga.drv vmsvga.drv cpufreq.drv dpms.drv lpt.drv rtl8169.drv ip.drv sb.drv es1371.drv ac97.drv hdaudio.drv sonda.drv ramdisk.drv ehci.drv ohci.drv floppy.drv sis.drv

# Directory di drivers/ che NON producono un .drv, con il perche'. Serve a
# verifica-programmi, che senza le segnalerebbe come driver dimenticati.
#
#   net   sono solo header di protocollo (net_proto.h, ip_proto.h): li
#         includono i client, non c'e' niente da caricare.
#   tty   e' compilato DENTRO il kernel ($(BUILD_KERNEL)/tty.o) e
#         inizializzato al PASSO 14; non e' mai stato un modulo ring3.
#   usb   e' la META' COMUNE dello stack USB — descrittori, configurazioni,
#         HID «boot», hub — compilata dentro uhci.drv e xhci.drv. Non e' un
#         driver e non lo diventera': non guida nessun hardware, e infatti
#         non nomina nessun controller.
#   wserver  il server a finestre, che driver non e' MAI stato: si chiamava
#         .drv solo per ottenere mmio_map, e dal 17 agosto 2026 usa fb_map,
#         che non chiede privilegi. Dal 19 agosto sta in /exwin/bin/wserver
#         come un programma qualunque — vedi il blocco della sua regola. Il
#         sorgente resta qui perche' qui sta win_proto.h, cioe' il protocollo
#         delle finestre, che includono tutti i programmi grafici.
#   audio e' la META' COMUNE di ogni driver audio — anello, protocollo IPC,
#         prove di collaudo, main() — compilata DENTRO sb.drv e dentro i
#         driver delle schede PCI. Qui sta anche audio_proto.h, cioe' il
#         protocollo che includono i programmi che suonano. Non guida
#         nessun hardware e non nomina nessuna scheda.
#   accel e' SOLO il protocollo dell'acceleratore 2D (accel_proto.h): lo
#         includono sis.drv, che il servizio lo OFFRE, e wserver, che lo
#         CHIEDE. Non guida nessun hardware e non lo guidera' mai — e' il
#         contratto fra chi ha i privilegi da driver e chi disegna senza.
# x86emu (voce 184 step D): X.Org's emulator that svga.drv carries inside.
NON_DRIVER := net tty usb wserver audio accel x86emu

# L'archivio degli utenti e le password: un modulo compilato dentro, non una
# .so. Il perche' sta in cima a lib/exuser/exuser.h — login, install e su
# devono partire anche quando /lib/libc.so non c'e'.
#
# ! DICHIARATO QUI, PRIMA DI CHIUNQUE LO USI, per la stessa ragione di
# EXINFO_SRC dieci righe piu' giu': con `:=` make espande subito.
EXUSER_SRC    := lib/exuser/exuser.c
EXUSER_HDR    := lib/exuser/exuser.h

# «Informazioni su»: un modulo compilato dentro, non una .so. Il perche' sta in
# cima a lib/exinfo/exinfo.h.
#
# ! DICHIARATO QUI, PRIMA DI CHIUNQUE LO USI. Con `:=` make espande subito:
# messo piu' in basso, la regola della shell — che viene prima — lo trovava
# VUOTO, cioe' senza prerequisito e senza ricostruirsi. E' la stessa trappola
# di exwin.so e del blocco di wserver, terza volta in questo Makefile.
EXINFO_SRC    := lib/exinfo/exinfo.c
EXINFO_HDR    := lib/exinfo/exinfo.h

PCI_DRV_PROTO := drivers/pci/pci_proto.h
NET_PROTO     := drivers/net/net_proto.h
IP_PROTO      := drivers/net/ip_proto.h
# Risolutore DNS: e' un MODULO compilato dentro i programmi, non un
# servizio — DNS sta sopra UDP come DHCP, e un errore li' dentro deve far
# fallire un comando, non spegnere la rete. Vedi lib/include/dns.h.
DNS_SRC       := lib/dns.c
DNS_HDR       := lib/include/dns.h
# «Cosa manca per accendere la rete», in un posto solo: prima ogni comando
# se n'era scritta una versione, e chi si fermava a meta' leggeva
# istruzioni diverse a seconda del comando con cui ci aveva provato.
RETE_SRC      := lib/rete.c
RETE_HDR      := lib/include/rete.h
# Il protocollo del servizio "audio" e la meta' comune dei driver audio.
# ! DICHIARATI QUI, PRIMA DI CHIUNQUE LI USI, per la stessa ragione scritta
# venti righe piu' su: con `:=` make espande subito, e una variabile definita
# sotto la regola che la nomina risulta VUOTA — la dipendenza sparisce senza
# un errore e modificare il protocollo smette di ricompilare i client.
AUDIO_PROTO   := drivers/audio/audio_proto.h
AUDIO_DORSO   := drivers/audio/audio_dorso.h
AUDIO_COMUNE  := drivers/audio/audio_comune.c
# La tabella «quale driver vuole questa scheda audio», stessa forma e stessa
# ragione di RETE_SRC: la leggono `audio` e, un giorno, `hwconfig`.
AUDIO_SRC     := lib/audio.c
AUDIO_HDR     := lib/include/audio.h
BUILD_OBJ     := $(BUILD_DIR)/obj
BUILD_LIB     := $(BUILD_DIR)/lib

# --- File output --------------------------------------------------------------
STAGE1_BIN  := $(BUILD_DIR)/stage1.bin
STAGE2_BIN  := $(BUILD_DIR)/stage2.bin

# FIX BUG #1: distinguiamo kernel ELF (per debug/simboli) da kernel flat binary
# (per il boot). Stage 2 carica e salta al flat binary.
KERNEL_ELF  := $(BUILD_DIR)/kernel.elf
KERNEL_BIN  := $(BUILD_DIR)/kernel.bin

FLOPPY_IMG  := $(DIST_DIR)/floppy.img
FLOPPY_SERIE := $(DIST_DIR)/floppy-1.img     # the first of the set (D46)
# Il dischetto della sonda: si avvia, scrive il referto della macchina e si
# ferma. Vedi tools/mksonda.sh.
SONDA_IMG   := $(DIST_DIR)/sonda.img

# --- Colori output ------------------------------------------------------------
RED    := \033[0;31m
GREEN  := \033[0;32m
YELLOW := \033[1;33m
BLUE   := \033[0;34m
CYAN   := \033[0;36m
NC     := \033[0m

define log_phase
	@printf "%s=== %s ===%s\n" "" "$(1)" ""
endef

define log_ok
	@echo "[OK] $(1)"
endef

define log_info
	@echo "[..] $(1)"
endef

# =============================================================================
# TARGET PRINCIPALE
# =============================================================================

# --- Shell utente (/bin/sh) ---------------------------------------------------
SHELL_SRC   := bin/sh/shell.c
SHELL_START := bin/sh/start.S
SHELL_BIN   := $(BUILD_BIN)/sh
SHELL_LD    := bin/sh/shell.ld

# -ffunction-sections / -fdata-sections mettono ogni funzione e ogni dato
# nella propria sezione, e il link con --gc-sections butta quelle che
# nessuno raggiunge. Serve da quando la libc ha stdio, allocatore e
# conversioni: senza, OGNI programma di /bin si porta dentro l'intera
# libreria — `ls` cresceva da 12 a 25 KB per funzioni che non chiama, e su
# un floppy da 1.44 MB quel raddoppio si sente. I linker script
# raccoglievano gia' .text.* / .rodata.* / .data.* / .bss.*, quindi non e'
# servito toccarli.
# ! IL CANARINO E' ACCESO NEI PROGRAMMI UTENTE dal 17 agosto 2026, e nel
# kernel no: il kernel non ha ancora un __stack_chk_fail suo, e accenderlo
# senza darebbe un simbolo mancante al collegamento — o peggio, uno preso dalla
# libc utente, che nel kernel non c'e'.
#
# -fstack-protector-strong e non -all: «all» protegge OGNI funzione, comprese
# quelle senza un solo array locale, e su un floppy da 1.44 MB si paga in
# spazio quello che non si guadagna in difesa. «strong» protegge quelle che un
# overflow puo' davvero toccare. Vedi lib/libc_avvio.c per il perche' serve.
# ! -mstack-protector-guard=global, E SENZA NON PARTE NIENTE. Su i386 GCC
# cerca il canarino in %gs:0x14 — lo slot TLS di Linux — non nella variabile
# __stack_chk_guard. Su EX-OS quel segmento non e' impostato per i programmi, e
# ogni funzione protetta faceva
#
#     [FAULT] PID 6 'sh2': page fault a 0x00000014 (lettura)
#
# cioe' l'offset 0x14 letto da un segmento che non c'e'. Il numero lo diceva.
#
# ! E NON ERA UN PROBLEMA DI CPU, benche' fosse arrivato insieme al cambio di
# architettura: era la CONVENZIONE su dove sta il canarino. Le due cose si
# somigliano solo perche' capitano nello stesso momento — ed e' proprio per
# questo che conviene guardare l'indirizzo prima della teoria.
# =============================================================================
# TOOLCHAIN E COSTRUZIONI DI TERZI STANNO DENTRO QUESTO ALBERO (27 set 2026)
#
# ! LA REGOLA: sorgenti e strumenti restano in questa directory, anche quando
# git li ignora. Fino a oggi la toolchain incrociata (~/exos-cross), i binutils
# e i make nativi (~/exos-native), OpenSSL, FreeBASIC e GCC costruiti stavano
# nella HOME: la cartella del progetto si copia fra le macchine, la home no, e
# su un PC nuovo mancavano senza che niente lo dicesse fino al primo errore.
#
# Il posto e' cross_build/ (ignorata da git). `dentro` sceglie lui se c'e',
# altrimenti il vecchio posto nella home: una macchina che non ha ancora
# spostato le sue cartelle continua a compilare. Vedi SVILUPPO.md, sezione 1.
# =============================================================================
TOOLCHAIN_DIR := $(EXOS_FUORI)/cross_build
dentro = $(if $(wildcard $(TOOLCHAIN_DIR)/$(1)/.),$(TOOLCHAIN_DIR)/$(1),$(HOME)/$(1))

CFLAGS_USER := -m32 $(CPU_BASE) -ffreestanding -fno-builtin \
               -fstack-protector-strong -mstack-protector-guard=global \
               -fno-pic -fno-pie -Wall -O2 -std=c11 -nostdlib \
               -ffunction-sections -fdata-sections

# =============================================================================
# ! IL SEGNAPOSTO DEI FLAG — un'uscita che sa di essere scaduta
#
# Cambiare CFLAGS_USER non ricostruisce niente: i programmi non dipendono dal
# Makefile, e make non ha modo di sapere che le OPZIONI sono cambiate. Il 17
# agosto 2026 e' costato mezz'ora: la CPU di base era stata portata a
# pentium-mmx, la costruzione era passata senza errori, e nei binari restavano
# 273 `cmov` — istruzioni che su quella CPU non esistono.
#
# Il nome del segnaposto contiene l'IMPRONTA dei flag: cambiandoli, il file
# cambia nome, non esiste, e tutto cio' che ci dipende si rifa'. E' lo stesso
# schema del segnaposto della risoluzione SVGA, e per la stessa ragione.
#
# ! E' LA SETTIMA VOLTA CON QUESTA FORMA in questo progetto. Le altre sei sono
# elencate in RIPRENDERE.md. Ogni volta il sintomo e' lo stesso: una
# costruzione che riesce e non fa quello che si e' chiesto.
# =============================================================================
# ! I DRIVER SI COLLEGANO DA SOLI, SENZA LA libc, quindi non hanno
# __stack_chk_fail e il canarino li' non si puo' accendere. Non e' una
# dimenticanza: un driver e' un modulo ET_DYN collegato per conto suo, e dargli
# il canarino vuol dire dargli anche chi lo definisce — cioe' una copia di quel
# codice per ogni driver. Vale la pena il giorno che un driver leggera' dati da
# fuori; oggi leggono registri.
CFLAGS_DRV := $(CFLAGS_USER) -fno-stack-protector

IMPRONTA_FLAG := $(shell echo "$(CFLAGS_USER) $(CFLAGS)" | md5sum | cut -c1-10)
SEGNO_FLAG    := $(BUILD_DIR)/.flag-$(IMPRONTA_FLAG)

$(SEGNO_FLAG):
	@mkdir -p $(BUILD_DIR) $(BUILD_OBJ)
	@rm -f $(BUILD_DIR)/.flag-*
	@# ! GLI OGGETTI SI BUTTANO, non basta il segnaposto. Il segnaposto viene
	@# creato PRIMA che i suoi dipendenti si ricostruiscano: se la costruzione
	@# fallisce a meta', al giro dopo il segnaposto c'e' gia' e make considera
	@# tutto in ordine — con meta' dei binari fatti coi flag vecchi. E'
	@# successo il 17 agosto 2026, e il sintomo era 272 `cmov` rimaste in
	@# binari che nessuno aveva ricompilato.
	@#
	@# Buttando gli oggetti la ricostruzione riparte comunque, perche' cio'
	@# che manca non torna a esistere da solo.
	@# ! ANCHE GLI OGGETTI DEL KERNEL, che non stanno in build/obj. Dimenticarli
	@# ha lasciato 207 `cmov` dentro kernel.elf mentre tutti i programmi erano
	@# gia' a posto — e il kernel e' proprio quello che non puo' permettersi
	@# un'istruzione che la CPU non ha.
	@rm -f $(BUILD_OBJ)/*.o
	@find $(BUILD_DIR)/kernel -name '*.o' -delete 2>/dev/null || true
	@rm -f $(BUILD_DIR)/kernel.elf $(BUILD_DIR)/kernel.bin
	@touch $@
	@echo "[flag] opzioni del compilatore cambiate: oggetti buttati, si rifa' tutto"


# ! start.S NON E' OPZIONALE E NON E' lib/start.S. La shell non collega
# la libc — parla col kernel attraverso i propri involucri sh_* — quindi
# non puo' usare l'ingresso comune, che chiama _libc_start. Questo prende
# argc e argv dallo stack e li passa a shell_main: senza, `sh -c` non
# esiste, e senza quello non esistono system() e popen() nella libc.
$(SHELL_BIN): $(SHELL_SRC) $(SHELL_START) $(SHELL_LD) lib/include/spawn_abi.h \
              $(EXINFO_HDR) $(SEGNO_FLAG)
	@echo "=== Compilazione Shell utente /bin/sh ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exinfo -I drivers/kbd -I drivers/pci -I drivers/net -c $(SHELL_SRC) -o $(BUILD_OBJ)/shell.o
	$(CC) -m32 -c $(SHELL_START) -o $(BUILD_OBJ)/sh_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(SHELL_LD) $(BUILD_OBJ)/sh_start.o $(BUILD_OBJ)/shell.o -o $@
	@echo "[OK] Shell compilata: $@"

.PHONY: shell
shell: dirs $(SHELL_BIN)

# --- Programma utente di esempio (/bin/hello) ---------------------------------
HELLO_SRC := bin/hello/hello.c
# ! HELLO NON STA PIU' SUL FLOPPY, dal 26 agosto 2026. Stampa una riga: e' il
# programma con cui si e' provato per la prima volta che un ELF girasse in ring
# 3, e da allora non serve a nessuno che non stia provando proprio quello. Su un
# supporto d'avvio da 1,44 MB ogni kilobyte e' spazio che manchera' al kernel il
# giorno che cresce — ed e' esattamente cio' che sta per succedere.
HELLO_BIN := $(BUILD_BIN_CD)/hello
HELLO_LD  := bin/hello/hello.ld

# ! hello NON COLLEGA LA libc — ha un _start suo — quindi non ha
# __stack_chk_guard, e il canarino li' non si puo' accendere senza dargli anche
# chi lo definisce. E' un programma dimostrativo che non legge niente da fuori:
# non e' il posto dove serve. La shell, che invece legge righe scritte da una
# persona, il canarino se lo definisce da se'.
$(HELLO_BIN): $(HELLO_SRC) $(HELLO_LD) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/hello ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -fno-stack-protector -c $(HELLO_SRC) -o $(BUILD_OBJ)/hello.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(HELLO_LD) $(BUILD_OBJ)/hello.o -o $@
	@echo "[OK] hello compilato: $@"

.PHONY: hello
hello: dirs $(HELLO_BIN)

# --- Sorgenti libc ------------------------------------------------------------
# ATTENZIONE: queste variabili devono restare definite PRIMA di qualunque
# regola che le usi come prerequisito. I prerequisiti sono espansi da make nel
# momento in cui legge la regola: fino a luglio 2026 LIBC_SRC era definita
# più in basso, dopo la regola di $(LS_BIN), quindi $(LIBC_SRC) in quella
# lista si espandeva a stringa vuota. Risultato: /bin/ls NON veniva
# ricompilato quando si modificava lib/libc.c, e sul floppy finiva un
# binario vecchio (un fix a printf() sembrava "non avere effetto").
LIBC_SRC   := lib/libc.c
# Gli header sono una dipendenza vera: modificarli cambia i prototipi e i
# tipi visti da ogni programma. Senza questa riga, cambiare libc.h non
# ricompilava niente — la stessa trappola gia' documentata per version.h.
#
# E' un wildcard e non l'elenco di libc.h soltanto, perche' da agosto 2026
# in lib/include ci sono anche gli header con i nomi standard (<stdio.h>,
# <stdint.h>...). Il CD degli strumenti li copia TUTTI con lib/include/*.h:
# nominarne uno solo qui vorrebbe dire un CD che non si rifa' quando cambia
# uno degli altri, cioe' header vecchi consegnati a chi compila su EX-OS.
# ! E VA MESSA FRA LE DIPENDENZE DI OGNI PROGRAMMA, non solo dichiarata.
#
# Fino al 9 settembre 2026 la citavano in due regole su centodieci: tutte le
# altre dipendevano da lib/libc.c e non dagli header. Aggiungere un campo a
# BlkInfo quel giorno ha ricostruito il kernel e non `mkfs`, che ha continuato
# a leggere voci da 40 byte in un elenco che ne aveva 44 — e il sintomo era
# «'ram0' non esiste» su un dispositivo perfettamente registrato.
#
# E' lo stesso modo di sbagliare dell'ISO che non si rifaceva (vedi
# DRIVER_SOLO_CD_OUT): un'uscita che dipende da qualcosa che non le si e'
# dichiarato. L'impronta ABI di tools/abi-bersaglio.c copre i binari del
# BERSAGLIO, che make non ricostruisce mai; questa riga copre i nostri, che
# make ricostruirebbe volentieri se solo sapesse di doverlo fare.
# ! THE KERNEL MUST FIT BETWEEN 1 MB AND RBDEST (4 December 2026, kernel
# 0.382): Stage 2 copies it to KDEST (1 MB) piece by piece while it reads it
# (kcopia), and at RBDEST (10 MB) it puts the base system next. 9 MB. Until
# 0.381 it was read to 0x10000 and the ceiling was 512 KB (the bounce at
# RDSEG ate the tail of a bigger one: dead after "J"); the 64-bit kernel had
# reached 530 KB. See KDEST and RBDEST in bootloader/stage2/loader.asm.
KERNEL_STA = if [ "$$KSIZE" -gt 9437184 ]; then \
	    echo "[ERRORE] il kernel e' $$KSIZE byte: oltre 9 MB tocca il sistema di base che lo stage 2 mette a 10 MB (RBDEST in bootloader/stage2/loader.asm)"; \
	    exit 1; fi
LIBC_HDR   := $(wildcard lib/include/*.h) $(wildcard lib/include/sys/*.h)
LIBC_START := lib/start.S

# =============================================================================
# I NOMI DELLA LIBC CONDIVISA — dichiarati QUI, prima di ogni regola che li usa
#
# ! STAVANO ACCANTO ALLE LORO REGOLE, seicento righe piu' in basso, e per
# questo il primo tentativo su /bin/libctest E' PASSATO SENZA RICOLLEGARE
# NIENTE: make espande l'elenco dei prerequisiti mentre LEGGE il file, quindi
# li' `$(LIBC_HDR) $(LIBC_DIN)` valeva stringa vuota. La ricetta era giusta e non e'
# mai stata eseguita — il binario vecchio e' rimasto, e le 294 prove che
# credevo di aver fatto sulla libc condivisa le avevo fatte su quella statica.
#
# ! E' LA QUINTA VOLTA CHE UN'USCITA NON SA DI ESSERE SCADUTA. Le altre
# quattro: le dipendenze finte del bersaglio floppy, uhci.drv mancante fra
# quelle dell'ISO, SVGA non prerequisito di Stage 2, e le immagini che non
# dipendevano dal Makefile. Un prerequisito scritto con una variabile vuota non
# e' un prerequisito debole: non esiste, e nessuno lo dice.
# =============================================================================
LD_EXOS_DIR   := $(BUILD_DIR)/ld
LD_EXOS_SO    := $(BUILD_LIB)/ld-exos.so
LD_EXOS_AVVIO := $(LD_EXOS_DIR)/libexos_avvio.a

# What a program links instead of the static libc: its start (main and its
# own constructors cannot live in a library) and /lib/ld-exos.so.
LIBC_DIN := $(LD_EXOS_AVVIO) $(LD_EXOS_SO)

# ! THE DEFAULT LINK SCRIPT OF ld, NOT THE PROGRAM'S .ld: those threw away
# .gnu* and .rel*, that is .gnu.hash, .rel.plt and .rel.dyn, which a dynamic
# program cannot live without. Same base (0x08000000), and -z separate-code
# keeps the code in pages of its own, as the ALIGN(4096) of the .ld did.
LD_DIN := -Ttext-segment=0x08000000 -z separate-code -z noexecstack \
          --hash-style=both -dynamic-linker /lib/ld-exos.so

# The EX-OS libraries (exwin.so, eximg.so...): ET_DYN on ld-exos.so, with a
# version script (lib/<name>/<name>.ver) saying what they offer.
# -Bsymbolic-functions: their calls to themselves stay inside, as the libc's.
CFLAGS_SO := $(CFLAGS_USER) -fPIC
# ! ld-exos.so BEFORE libexos_avvio.a: the library takes only the hidden
# __stack_chk_fail_local from the archive (lib/libc_chk_locale.c); with the
# archive first the guard would pull in the program's start too.
LIBC_SO_DIN := $(LD_EXOS_SO) $(LD_EXOS_AVVIO)

# ! THE EX-OS LIBRARIES' NAMES ARE HERE, BEFORE EVERY RULE THAT NAMES THEM
# (19 November 2026): a program links exzip.so now, and the rule of /bin/zip
# comes before the library's. Declared next to their rules, they expanded to
# nothing in the prerequisites of zip, netupdate... (make expands those while
# it reads), zip was linked before exzip.so existed, and "ld: cannot find".
BUILD_EXWIN_LIB_PRIMA := $(BUILD_DIR)/exwin/lib
EXTTF_SO   := $(BUILD_EXWIN_LIB_PRIMA)/exfont.so
EXHTTP_SO  := $(BUILD_EXWIN_LIB_PRIMA)/exhttp.so
EXSUONO_SO := $(BUILD_EXWIN_LIB_PRIMA)/exsuono.so
EXHTML_SO  := $(BUILD_EXWIN_LIB_PRIMA)/exhtml.so
EXCSS_SO   := $(BUILD_EXWIN_LIB_PRIMA)/excss.so
EXJS_SO    := $(BUILD_EXWIN_LIB_PRIMA)/exjs.so
EXQJS_SO   := $(BUILD_EXWIN_LIB_PRIMA)/quickjs.so
EXDOM_SO   := $(BUILD_EXWIN_LIB_PRIMA)/exdom.so
EXWIN_SO   := $(BUILD_EXWIN_LIB_PRIMA)/exwin.so
EXDLG_SO   := $(BUILD_EXWIN_LIB_PRIMA)/exdlg.so
EXCODICE_SO := $(BUILD_EXWIN_LIB_PRIMA)/excodice.so
EXZIP_SO   := $(BUILD_EXWIN_LIB_PRIMA)/exzip.so
EXDB_SO    := $(BUILD_EXWIN_LIB_PRIMA)/exdb.so
EXIMG_SO   := $(BUILD_EXWIN_LIB_PRIMA)/eximg.so
LD_SO     := -shared --gc-sections --hash-style=both -z noexecstack -z separate-code \
             -Bsymbolic-functions -z defs -z text
# -z defs: a name nobody defines stops the link, not the program on EX-OS.
# -z text: no relocation in the code, or the kernel could not share it.

# --- Programma utente /bin/ls --------------------------------------------------
# A differenza di hello e shell, ls usa la libc del progetto invece di
# reimplementare le syscall a mano. Il loader ELF del kernel non supporta
# ancora il link dinamico per programmi normali (solo per i driver, via
# dynlink.c/drvmgr.c) — quindi qui compiliamo ls.c E lib/libc.c insieme,
# senza -shared/-fPIC, e li linkiamo in un unico binario statico
# autosufficiente, come hello e shell. Stesso schema andrà riusato per
# qualunque futuro programma in /bin che voglia usare la libc senza
# attendere il vero link dinamico runtime.
LS_SRC    := bin/ls/ls.c
LS_BIN    := $(BUILD_BIN)/ls
LS_LD     := bin/ls/ls.ld
LS_START  := $(LIBC_START)

$(LS_BIN): $(LS_SRC) $(LS_LD) $(LIBC_SRC) $(LS_START) $(LIBC_HDR) $(LIBC_DIN) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/ls ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(LS_SRC)   -o $(BUILD_OBJ)/ls_main.o
	$(CC) -m32 -c $(LS_START)                          -o $(BUILD_OBJ)/ls_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/ls_start.o \
	    $(BUILD_OBJ)/ls_main.o  \
	    $(LIBC_DIN)  \
	    -o $@
	@echo "[OK] ls compilato: $@"

.PHONY: ls
ls: dirs $(LS_BIN)

# --- Programma utente /bin/blkscan -------------------------------------------
# Rilegge la tabella delle partizioni di un dispositivo servito da un driver
# (una chiavetta USB, un disco in RAM). Non lo puo' fare il driver stesso:
# leggerebbe il proprio disco e si aspetterebbe da solo. Vedi blkr3.h.
BLKSCAN_SRC := bin/blkscan/blkscan.c
# ! IN bin-cd, NON IN bin. mkfloppy.sh copia sul dischetto tutto quel che
# trova in build/bin/, e li' restano ventiseimila byte liberi: un programma in
# piu' lo riempie. Sta sul CD, come gli altri strumenti.
BLKSCAN_BIN := $(BUILD_BIN_CD)/blkscan
BLKSCAN_LD  := bin/blkscan/blkscan.ld

$(BLKSCAN_BIN): $(BLKSCAN_SRC) $(BLKSCAN_LD) $(LIBC_SRC) $(LIBC_START) $(LIBC_HDR) $(LIBC_DIN) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/blkscan ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(BLKSCAN_SRC) -o $(BUILD_OBJ)/blkscan_main.o
	$(CC) -m32 -c $(LIBC_START)                           -o $(BUILD_OBJ)/blkscan_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/blkscan_start.o \
	    $(BUILD_OBJ)/blkscan_main.o  \
	    $(LIBC_DIN)  \
	    -o $@
	@echo "[OK] blkscan compilato: $@"

.PHONY: blkscan
blkscan: dirs $(BLKSCAN_BIN)

# --- Programma utente /bin/blkprova ------------------------------------------
# Fin dove un disco risponde, cercandolo per dimezzamenti. ! VA ANCHE SUL
# DISCHETTO DI SOCCORSO (vedi fixsys): e' li' che serve, perche' blkread
# rifiuta una partizione montata e il disco da esaminare e' quello di sistema.
BLKPROVA_SRC := bin/blkprova/blkprova.c
BLKPROVA_BIN := $(BUILD_BIN_CD)/blkprova
BLKPROVA_LD  := bin/blkprova/blkprova.ld

$(BLKPROVA_BIN): $(BLKPROVA_SRC) $(BLKPROVA_LD) $(LIBC_SRC) $(LIBC_START) $(LIBC_HDR) $(LIBC_DIN) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/blkprova ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(BLKPROVA_SRC) -o $(BUILD_OBJ)/blkprova_main.o
	$(CC) -m32 -c $(LIBC_START)                           -o $(BUILD_OBJ)/blkprova_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/blkprova_start.o \
	    $(BUILD_OBJ)/blkprova_main.o  \
	    $(LIBC_DIN)  \
	    -o $@
	@echo "[OK] blkprova compilato: $@"

.PHONY: blkprova
blkprova: dirs $(BLKPROVA_BIN)

# --- Programma utente /bin/automount -----------------------------------------
# Guarda i dispositivi a blocchi e monta da solo quelli serviti da un driver:
# le chiavette finiscono in /USB/DRIVE0, i dischi in /USB/HDD0p1. Non sorveglia
# l'USB ma i DISPOSITIVI, cosi' vale anche per quel che verra' dopo.
AUTOMOUNT_SRC := bin/automount/automount.c
AUTOMOUNT_BIN := $(BUILD_BIN_CD)/automount
AUTOMOUNT_LD  := bin/automount/automount.ld

$(AUTOMOUNT_BIN): $(AUTOMOUNT_SRC) $(AUTOMOUNT_LD) $(LIBC_SRC) $(LIBC_START) $(LIBC_HDR) $(LIBC_DIN) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/automount ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(AUTOMOUNT_SRC) -o $(BUILD_OBJ)/automount_main.o
	$(CC) -m32 -c $(LIBC_START)                             -o $(BUILD_OBJ)/automount_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/automount_start.o \
	    $(BUILD_OBJ)/automount_main.o  \
	    $(LIBC_DIN)  \
	    -o $@
	@echo "[OK] automount compilato: $@"

.PHONY: automount
automount: dirs $(AUTOMOUNT_BIN)

# --- Programma utente /bin/mem ------------------------------------------------
# Stato della memoria fisica per fascia (convenzionale/superiore/estesa).
# Stesso schema di /bin/ls: mem.c + lib/libc.c + lib/start.S in un unico
# binario statico. tools/mkfloppy.sh copia da solo tutto build/bin/*, quindi
# non serve aggiungerlo altrove: basta che compaia in "all".
MEM_SRC   := bin/mem/mem.c
MEM_BIN   := $(BUILD_BIN)/mem
MEM_LD    := bin/mem/mem.ld
MEM_START := $(LIBC_START)

$(MEM_BIN): $(MEM_SRC) $(MEM_LD) $(LIBC_SRC) $(MEM_START) $(LIBC_HDR) $(LIBC_DIN) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/mem ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(MEM_SRC)  -o $(BUILD_OBJ)/mem_main.o
	$(CC) -m32 -c $(MEM_START)                         -o $(BUILD_OBJ)/mem_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/mem_start.o \
	    $(BUILD_OBJ)/mem_main.o  \
	    $(LIBC_DIN)  \
	    -o $@
	@echo "[OK] mem compilato: $@"

# --- Programma utente /bin/stack ----------------------------------------------
# Mostra come sono allocati gli stack di ogni processo: impegnato (RAM reale)
# contro riservato (solo spazio di indirizzamento). Stesso schema di /bin/ls.
STACK_SRC   := bin/stack/stack.c
STACK_BIN   := $(BUILD_BIN)/stack
STACK_LD    := bin/stack/stack.ld

$(STACK_BIN): $(STACK_SRC) $(STACK_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/stack ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(STACK_SRC) -o $(BUILD_OBJ)/stack_main.o
	$(CC) -m32 -c $(LIBC_START)                         -o $(BUILD_OBJ)/stack_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/stack_start.o \
	    $(BUILD_OBJ)/stack_main.o  \
	    $(LIBC_DIN)  \
	    -o $@
	@echo "[OK] stack compilato: $@"

# --- Programmi utente /bin/ps e /bin/kill (@RDBOOT passo 4) ----------------------
# I processi e chi usa un montaggio (sys_proc_uso), e i segnali. Stanno nel
# sistema di base: servono quando il disco sta per essere smontato.
PS_SRC   := bin/ps/ps.c
PS_BIN   := $(BUILD_BIN)/ps
PS_LD    := bin/ps/ps.ld
KILL_SRC := bin/kill/kill.c
KILL_BIN := $(BUILD_BIN)/kill
KILL_LD  := bin/kill/kill.ld

$(PS_BIN): $(PS_SRC) $(PS_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/ps ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(PS_SRC) -o $(BUILD_OBJ)/ps_main.o
	$(CC) -m32 -c $(LIBC_START)                      -o $(BUILD_OBJ)/ps_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/ps_start.o $(BUILD_OBJ)/ps_main.o $(LIBC_DIN) -o $@
	@echo "[OK] ps compilato: $@"

$(KILL_BIN): $(KILL_SRC) $(KILL_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/kill ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(KILL_SRC) -o $(BUILD_OBJ)/kill_main.o
	$(CC) -m32 -c $(LIBC_START)                        -o $(BUILD_OBJ)/kill_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/kill_start.o $(BUILD_OBJ)/kill_main.o $(LIBC_DIN) -o $@
	@echo "[OK] kill compilato: $@"

# --- Programma utente /bin/system (@RDBOOT passo 5) -----------------------------
# Toglie e rimette il disco di sistema a macchina accesa (-unload, -load). Sta
# nel sistema di base: dal disco si chiuderebbe da solo.
SYSTEM_SRC := bin/system/system.c
SYSTEM_BIN := $(BUILD_BIN)/system
SYSTEM_LD  := bin/system/system.ld

$(SYSTEM_BIN): $(SYSTEM_SRC) $(SYSTEM_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/system ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(SYSTEM_SRC) -o $(BUILD_OBJ)/system_main.o
	$(CC) -m32 -c $(LIBC_START)                          -o $(BUILD_OBJ)/system_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/system_start.o $(BUILD_OBJ)/system_main.o $(LIBC_DIN) -o $@
	@echo "[OK] system compilato: $@"

.PHONY: system_prog
system_prog: dirs $(SYSTEM_BIN)

# --- Programma utente /bin/usb ------------------------------------------------
# Le porte USB chieste ai driver (sportelli usb.*), togliere e riprendere una
# chiavetta. Nel sistema di base, accanto a ps e kill.
USB_SRC := bin/usb/usb.c
USB_BIN := $(BUILD_BIN)/usb
USB_LD  := bin/usb/usb.ld

$(USB_BIN): $(USB_SRC) $(USB_LD) drivers/usb/usb_sportello.h $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/usb ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(USB_SRC) -o $(BUILD_OBJ)/usb_main.o
	$(CC) -m32 -c $(LIBC_START)                       -o $(BUILD_OBJ)/usb_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/usb_start.o $(BUILD_OBJ)/usb_main.o $(LIBC_DIN) -o $@
	@echo "[OK] usb compilato: $@"

# --- Programma utente /bin/libctest -------------------------------------------
# Prova la libc DENTRO EX-OS: allocatore, flussi bufferizzati, printf,
# setjmp/longjmp, conversioni. Esce con 0 se tutto passa, quindi vale anche
# come prova automatica e non solo come stampa da guardare.
#
# Perche' sta nel floppy e non fra gli strumenti opzionali: e' la rete di
# sicurezza della libreria su cui verranno costruiti gli altri programmi,
# e deve poter girare sulla macchina che ha il problema — che magari e'
# proprio quella senza lettore CD.
LIBCTEST_SRC := bin/libctest/libctest.c
# ! LIBCTEST STA SUL CD, NON SUL FLOPPY, dal 26 agosto 2026. Sono cinquanta
# kilobyte di sole PROVE — nessun sistema ne ha bisogno per funzionare — su
# un supporto da un megabyte e mezzo che era arrivato a quattromila byte
# liberi. La regola e' la stessa di swaptest: chi PREPARA una macchina la
# avvia dal floppy e ha bisogno di fdisk, mkfs, mkswap, install; chi PROVA
# che le cose funzionano ha il CD.
#
# ! E tools/mkfloppy.sh COPIA TUTTO CIO' CHE TROVA in build/bin/ senza
# consultare nessun elenco, quindi l'unico modo di tenere fuori un programma
# e' non costruirlo li' dentro.
LIBCTEST_BIN := $(BUILD_BIN_CD)/libctest
LIBCTEST_LD  := bin/libctest/libctest.ld

# ! COLLEGATO ALLA LIBC CONDIVISA, ed e' la prova che conta piu' di tutte: 294
# prove che toccano stringhe, stdio, allocatore, directory, pipe e conversioni.
# Se i ponti sbagliassero anche un solo argomento, qui si vedrebbe — e si
# vedrebbe COME, invece che come un fault in un programma qualunque.
#
# ! E NON SI COLLEGA --gc-sections IN MODO DIVERSO dagli altri: libctest chiama
# quasi tutta la libc, quindi tiene quasi tutti i ponti. E' il caso peggiore
# per la dimensione, ed e' giusto misurarlo su di lui.
$(LIBCTEST_BIN): $(LIBCTEST_SRC) $(LIBCTEST_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) \
                 $(LIBC_HDR) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/libctest (libc CONDIVISA) ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(LIBCTEST_SRC) -o $(BUILD_OBJ)/libctest_main.o
	$(CC) -m32 -c $(LIBC_START)                            -o $(BUILD_OBJ)/libctest_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/libctest_start.o $(BUILD_OBJ)/libctest_main.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] libctest compilato: $@"

.PHONY: libctest
libctest: dirs $(LIBCTEST_BIN)

# --- Programma utente /bin/disk -----------------------------------------------
# Mostra dischi e partizioni. SOLA LETTURA. Stesso schema di /bin/ls.
DISK_SRC   := bin/disk/disk.c
DISK_BIN   := $(BUILD_BIN)/disk
DISK_LD    := bin/disk/disk.ld

$(DISK_BIN): $(DISK_SRC) $(DISK_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/disk ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(DISK_SRC) -o $(BUILD_OBJ)/disk_main.o
	$(CC) -m32 -c $(LIBC_START)                        -o $(BUILD_OBJ)/disk_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/disk_start.o $(BUILD_OBJ)/disk_main.o $(LIBC_DIN) -o $@
	@echo "[OK] disk compilato: $@"

.PHONY: disk
disk: dirs $(DISK_BIN)

# --- Programma utente /bin/fdisk ----------------------------------------------
# Partizionatore MBR interattivo. SCRIVE: a differenza di /bin/disk, che
# resta in sola lettura di proposito. Stesso schema di /bin/ls.
FDISK_SRC  := bin/fdisk/fdisk.c
FDISK_BIN  := $(BUILD_BIN)/fdisk
FDISK_LD   := bin/fdisk/fdisk.ld

$(FDISK_BIN): $(FDISK_SRC) drivers/kbd/kbd_proto.h $(FDISK_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/fdisk ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/kbd -c $(FDISK_SRC) -o $(BUILD_OBJ)/fdisk_main.o
	$(CC) -m32 -c $(LIBC_START)                         -o $(BUILD_OBJ)/fdisk_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/fdisk_start.o $(BUILD_OBJ)/fdisk_main.o $(LIBC_DIN) -o $@
	@echo "[OK] fdisk compilato: $@"

.PHONY: fdisk
fdisk: dirs $(FDISK_BIN)

# --- Programma utente /bin/mkfs -----------------------------------------------
# Formattatore FAT16/FAT32. Scrive dentro una partizione tramite
# SYS_BLKWRITE, che accetta solo dispositivi di tipo partizione: la tabella
# delle partizioni resta irraggiungibile da qui. Stesso schema di /bin/ls.
# Due sorgenti: mkfs.c (contorno + ramo FAT) e ext2.c (ramo ext2). Sono
# separati perche' i due formati non hanno niente in comune, non per
# dimensione del file.
MKFS_SRC   := bin/mkfs/mkfs.c
MKFS_EXT2  := bin/mkfs/ext2.c
MKFS_HDR   := bin/mkfs/ext2.h bin/mkfs/crc32c.h
MKFS_BIN   := $(BUILD_BIN)/mkfs
MKFS_LD    := bin/mkfs/mkfs.ld

$(MKFS_BIN): $(MKFS_SRC) $(MKFS_EXT2) $(MKFS_HDR) $(MKFS_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/mkfs ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I bin/mkfs -c $(MKFS_SRC)  -o $(BUILD_OBJ)/mkfs_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I bin/mkfs -c $(MKFS_EXT2) -o $(BUILD_OBJ)/mkfs_ext2.o
	$(CC) -m32 -c $(LIBC_START)                                     -o $(BUILD_OBJ)/mkfs_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/mkfs_start.o $(BUILD_OBJ)/mkfs_main.o \
	    $(BUILD_OBJ)/mkfs_ext2.o  $(LIBC_DIN) -o $@
	@echo "[OK] mkfs compilato: $@"

# --- /bin/hwconfig: guarda la macchina e scrive la configurazione ------------
# Sta sul FLOPPY perche' e' uno strumento di sistema come fdisk e install:
# serve proprio quando si prepara una macchina, cioe' quando il CD magari
# non c'e' ancora. Senza /dev/pci.drv (che sta sul CD) configura montaggi e
# moduli e dice che la parte di rete non ha potuto verificarla.
HWCONFIG_SRC := bin/hwconfig/hwconfig.c
HWCONFIG_BIN := $(BUILD_BIN)/hwconfig
HWCONFIG_LD  := bin/hwconfig/hwconfig.ld

# ! COLLEGA ANCHE lib/rete.c, dal 24 agosto 2026: e' li' che sta la tabella
# «scheda -> driver», e hwconfig deve scrivere il driver giusto in [modules] di
# kernel.cfg. --gc-sections butta il resto di quel file, che hwconfig non
# chiama: della catena di rete gli serve solo l'elenco dei modelli.
$(HWCONFIG_BIN): $(HWCONFIG_SRC) $(RETE_SRC) $(PCI_DRV_PROTO) $(HWCONFIG_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/hwconfig ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/pci -I drivers/kbd -I drivers/net -c $(HWCONFIG_SRC) -o $(BUILD_OBJ)/hwconfig_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(RETE_SRC) -o $(BUILD_OBJ)/hwconfig_rete.o
	$(CC) -m32 -c $(LIBC_START)          -o $(BUILD_OBJ)/hwconfig_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/hwconfig_start.o $(BUILD_OBJ)/hwconfig_main.o \
	    $(BUILD_OBJ)/hwconfig_rete.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] hwconfig compilato: $@"

.PHONY: hwconfig
hwconfig: dirs $(HWCONFIG_BIN)

# --- /bin/hwinfo: inventario dell'hardware, per chi scrive un driver ---------
#
# ! NON E' UN DOPPIONE DI hwconfig, e la differenza sta nella domanda a cui
# rispondono. hwconfig chiede «come accendo questa macchina» e per deciderlo
# gli basta sapere SE una scheda c'e'. hwinfo chiede «cosa devo scrivere per
# pilotarla», e allora servono gli identificatori su cui agganciarsi, la
# classe, i BAR con lo spazio in cui rispondono, l'IRQ e il registro comando.
# Sono dati diversi, e metterli nello stesso programma vorrebbe dire un
# hwconfig che stampa mezza scheda tecnica mentre chiede se scrivere
# kernel.cfg.
#
# Sta sul FLOPPY come hwconfig: serve quando si prepara una macchina nuova,
# che e' esattamente quando il CD magari non c'e' ancora e ci si accorge che
# una scheda non ha driver.
HWINFO_SRC := bin/hwinfo/hwinfo.c
HWINFO_BIN := $(BUILD_BIN)/hwinfo
HWINFO_LD  := bin/hwinfo/hwinfo.ld

$(HWINFO_BIN): $(HWINFO_SRC) $(PCI_DRV_PROTO) $(HWINFO_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/hwinfo ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/pci -c $(HWINFO_SRC) -o $(BUILD_OBJ)/hwinfo_main.o
	$(CC) -m32 -c $(LIBC_START)          -o $(BUILD_OBJ)/hwinfo_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/hwinfo_start.o $(BUILD_OBJ)/hwinfo_main.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] hwinfo compilato: $@"

.PHONY: hwinfo
hwinfo: dirs $(HWINFO_BIN)

# --- /bin/cmp: confronto byte per byte --------------------------------------
#
# ! NON E' UN DOPPIONE DI NIENTE: EX-OS non aveva nessun modo di dire se due
# file sono uguali. E' servito per chiudere il PUNTO FISSO di fbc — costruire
# il compilatore con se' stesso finche' due generazioni non danno lo stesso
# binario — e confrontare le DIMENSIONI non basta: due binari possono pesare
# uguale e differire, ed e' proprio il caso che il punto fisso deve escludere.
#
# Serve anche ai makefile: `cmp -s nuovo vecchio || cp nuovo vecchio` e' il
# modo classico di non ritoccare la data di un file che non e' cambiato.
#
# Sta sul floppy perche' e' minuscolo e perche' serve quando si verifica una
# costruzione, cioe' quando il CD magari non c'e'.
CMP_SRC := bin/cmp/cmp.c
CMP_BIN := $(BUILD_BIN)/cmp
CMP_LD  := bin/cmp/cmp.ld

$(CMP_BIN): $(CMP_SRC) $(CMP_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/cmp ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(CMP_SRC) -o $(BUILD_OBJ)/cmp_main.o
	$(CC) -m32 -c $(LIBC_START)          -o $(BUILD_OBJ)/cmp_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/cmp_start.o $(BUILD_OBJ)/cmp_main.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] cmp compilato: $@"

.PHONY: cmp_prog
cmp_prog: dirs $(CMP_BIN)

# --- /bin/shmtest: la prova della memoria condivisa fra processi -------------
#
# Si rilancia da solo con -f per avere un secondo processo: senza fork() e'
# l'unico modo di averne due che si conoscono. I valori attesi sono funzioni
# dei soli indici, quindi ogni byte ha una risposta giusta nota in anticipo.
SHMTEST_SRC := bin/shmtest/shmtest.c
SHMTEST_BIN := $(BUILD_BIN_CD)/shmtest
SHMTEST_LD  := bin/shmtest/shmtest.ld

$(SHMTEST_BIN): $(SHMTEST_SRC) $(SHMTEST_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/shmtest ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(SHMTEST_SRC) -o $(BUILD_OBJ)/shmtest_main.o
	$(CC) -m32 -c $(LIBC_START)          -o $(BUILD_OBJ)/shmtest_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/shmtest_start.o $(BUILD_OBJ)/shmtest_main.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] shmtest compilato: $@"

.PHONY: shmtest
shmtest: dirs $(SHMTEST_BIN)

# --- /bin/polltest: la prova di poll() e select() ----------------------------
#
# Si rilancia da solo con -f per avere un secondo processo che lo svegli. La
# prova che conta e' che il figlio veda il padre BLOCKED: senza quella, ogni
# altra riga passerebbe identica anche con un'attesa attiva.
POLLTEST_SRC := bin/polltest/polltest.c
# CD only since 17 October 2026: the 32-bit floppy was full (svga.drv and
# install grew), and a test of poll() is not needed to install.
POLLTEST_BIN := $(BUILD_BIN_CD)/polltest
POLLTEST_LD  := bin/polltest/polltest.ld

$(POLLTEST_BIN): $(POLLTEST_SRC) $(POLLTEST_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/polltest ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(POLLTEST_SRC) -o $(BUILD_OBJ)/polltest_main.o
	$(CC) -m32 -c $(LIBC_START)          -o $(BUILD_OBJ)/polltest_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/polltest_start.o $(BUILD_OBJ)/polltest_main.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] polltest compilato: $@"

.PHONY: polltest
polltest: dirs $(POLLTEST_BIN)

# --- /bin/modulo: i moduli del kernel (0.263) ---------------------------------
#
# Elenca i moduli caricati e ne carica uno (SYS_MODULO). Solo CD: il kernel
# carica /dev/ext4.mod da solo all'avvio, e per installare non serve.
MODULO_SRC := bin/modulo/modulo.c
MODULO_BIN := $(BUILD_BIN_CD)/modulo
MODULO_LD  := bin/modulo/modulo.ld

$(MODULO_BIN): $(MODULO_SRC) $(MODULO_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/modulo ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(MODULO_SRC) -o $(BUILD_OBJ)/modulo_main.o
	$(CC) -m32 -c $(LIBC_START)          -o $(BUILD_OBJ)/modulo_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/modulo_start.o $(BUILD_OBJ)/modulo_main.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] modulo compilato: $@"

.PHONY: modulo
modulo: dirs $(MODULO_BIN)

# --- /bin/toolinst: installa gli strumenti del CD tools ----------------------
#
# ! STA QUI E NON SUL CD TOOLS. Il CD degli strumenti non e' avviabile: e'
# un contenitore di binari per i386-exos. Chi lo installa ha gia' un EX-OS
# acceso — da floppy, dal CD di sistema o da un disco — e il programma che
# fa l'installazione deve stare LI'. Sul CD tools sarebbe un eseguibile che
# nessuno puo' raggiungere finche' non ha gia' fatto a mano il lavoro che
# serviva a lui.
TOOLINST_SRC := bin/toolinst/toolinst.c
TOOLINST_BIN := $(BUILD_BIN)/toolinst
TOOLINST_LD  := bin/toolinst/toolinst.ld

$(TOOLINST_BIN): $(TOOLINST_SRC) $(TOOLINST_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/toolinst ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(TOOLINST_SRC) -o $(BUILD_OBJ)/toolinst_main.o
	$(CC) -m32 -c $(LIBC_START)          -o $(BUILD_OBJ)/toolinst_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/toolinst_start.o $(BUILD_OBJ)/toolinst_main.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] toolinst compilato: $@"

.PHONY: toolinst
toolinst: dirs $(TOOLINST_BIN)

# --- /bin/netupdate: il sistema si aggiorna dalla rete ------------------------
#
# ! STA SUL CD DI SISTEMA E NON SUL FLOPPY. Il floppy e' 1,44 MB che non
# crescono mai, e netupdate non serve ad avviare niente: serve a una macchina
# gia' installata e gia' collegata. E' la stessa divisione di `toolinst`.
#
# Dall'altra parte c'e' `make netinst`, che prepara dist/netinst/ — la
# directory da appoggiare su un server perche' questo programma la legga.
NETUPDATE_SRC := bin/netupdate/netupdate.c
NETUPDATE_BIN := $(BUILD_BIN_CD)/netupdate
NETUPDATE_LD  := bin/netupdate/netupdate.ld
# ! ed25519.c SOLO QUI (0.053, debug/bug_NETUPD001): versione.txt e' firmato,
# e la chiave pubblica e' chiave_netupdate.h (tools/netinst/firma.py pubblica).
NETUPDATE_FIRMA := lib/excrypt/ed25519.c
NETUPDATE_CHIAVE := bin/netupdate/chiave_netupdate.h

# ! COLLEGA LO STUB DI exhttp, come /bin/scarica. La libreria vera e'
# /exwin/lib/exhttp.so e si carica quando serve: `-check` parla HTTP, e non c'e'
# ragione di avere due client HTTP in un sistema che ne ha gia' uno provato.
# ! inflate.c SI COMPILA QUI DENTRO, e non e' un doppione: e' lo stesso file
# che sta in eximg.so, compilato una seconda volta dentro un programma che non
# carica la libreria grafica per srotolare un tar.gz. Trecento righe senza
# dipendenze — nessun include oltre al proprio — e nessuna copia del sorgente.
# ! STATICO, exhttp e il TLS compilati dentro (20 novembre 2026): netupdate
# gira ANCHE a meta' di un aggiornamento, con /lib/ld-exos.so gia' nuovo e il
# kernel ancora vecchio, e quel giorno un programma dinamico cade a EIP 0
# (il salto 0.346 -> 0.351 del PC di prova). Vedi STATICI_OBBLIGATI.
$(NETUPDATE_BIN): $(NETUPDATE_SRC) $(NETUPDATE_LD) $(EXHTTP_SRC) $(EXHTTP_HTTP) $(EXHTTP_HDR) \
                  $(DNS_SRC) $(RETE_SRC) $(IP_PROTO) $(EXTLS_CLIENT) lib/programma.ld \
                  $(AUDIO_SRC) $(AUDIO_HDR) lib/schede_video.c lib/include/schede_video.h \
                  $(EXIMG_INFLATE) $(LIBC_HDR) $(LIBC_SRC) $(LIBC_START) $(SEGNO_FLAG) \
                  $(NETUPDATE_FIRMA) $(NETUPDATE_CHIAVE) lib/exwin/appmenu.c lib/exwin/appmenu.h
	@echo "=== Compilazione /bin/netupdate ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exhttp -I lib/eximg -I lib/excrypt -I drivers/pci -I drivers/net -c $(NETUPDATE_SRC) -o $(BUILD_OBJ)/netupdate_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/audio -c $(AUDIO_SRC) -o $(BUILD_OBJ)/netupdate_audio.o
	$(CC) $(CFLAGS_USER) -I lib/include -c lib/schede_video.c -o $(BUILD_OBJ)/netupdate_video.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/excrypt -c $(NETUPDATE_FIRMA) -o $(BUILD_OBJ)/netupdate_ed25519.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/eximg -c $(EXIMG_INFLATE) -o $(BUILD_OBJ)/netupdate_inflate.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exhttp $(EXTLS_INC) -I drivers/net -c $(EXHTTP_SRC) -o $(BUILD_OBJ)/netupdate_http_main.o
	$(CC) $(CFLAGS_USER) -I lib/exhttp -c $(EXHTTP_HTTP) -o $(BUILD_OBJ)/netupdate_http_http.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(DNS_SRC)  -o $(BUILD_OBJ)/netupdate_dns.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(RETE_SRC) -o $(BUILD_OBJ)/netupdate_rete.o
	@for f in $(EXTLS_CLIENT); do \
	    $(CC) $(CFLAGS_USER) -I lib/include $(EXTLS_INC) -c $$f \
	        -o $(BUILD_OBJ)/netupdate_tls_$$(basename $$f .c).o || exit 1; \
	done
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)  -o $(BUILD_OBJ)/netupdate_libc.o
	$(CC) -m32 -c $(LIBC_START)          -o $(BUILD_OBJ)/netupdate_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T lib/programma.ld \
	    $(BUILD_OBJ)/netupdate_start.o $(BUILD_OBJ)/netupdate_main.o \
	    $(BUILD_OBJ)/netupdate_http_main.o $(BUILD_OBJ)/netupdate_http_http.o \
	    $(BUILD_OBJ)/netupdate_dns.o $(BUILD_OBJ)/netupdate_rete.o \
	    $(BUILD_OBJ)/netupdate_audio.o $(BUILD_OBJ)/netupdate_video.o \
	    $(foreach f,$(EXTLS_CLIENT),$(BUILD_OBJ)/netupdate_tls_$(basename $(notdir $(f))).o) \
	    $(BUILD_OBJ)/netupdate_ed25519.o \
	    $(BUILD_OBJ)/netupdate_inflate.o $(BUILD_OBJ)/netupdate_libc.o -o $@
	@echo "[OK] netupdate compilato: $@"

.PHONY: netupdate
netupdate: dirs $(NETUPDATE_BIN)

# --- /bin/login: chiede chi sei e lancia la shell -----------------------------
# Sistema di base: senza, una macchina con l'autenticazione accesa non si
# avvia. Va quindi sul floppy insieme alla shell.
# --- /bin/sudo: fare una cosa da root avendone il diritto --------------------
#
# ! NON HA NESSUN PRIVILEGIO, e non deve averne: la porta non e' in questo
# programma, e' nel kernel (SYS_SU). Sostituire questo file non fa guadagnare
# niente a nessuno.
SU_SRC := bin/sudo/sudo.c
SU_LD  := bin/sudo/sudo.ld
SU_BIN := $(BUILD_BIN)/sudo

$(SU_BIN): $(SU_SRC) $(EXUSER_SRC) $(EXUSER_HDR) $(SU_LD) \
           $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/sudo ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exuser -I drivers/kbd -c $(SU_SRC) -o $(BUILD_OBJ)/sudo_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exuser -I drivers/kbd -c $(EXUSER_SRC) -o $(BUILD_OBJ)/sudo_user.o
	$(CC) -m32 -c $(LIBC_START) -o $(BUILD_OBJ)/sudo_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/sudo_start.o $(BUILD_OBJ)/sudo_main.o \
	    $(BUILD_OBJ)/sudo_user.o $(LIBC_DIN) -o $@
	@echo "[OK] sudo compilato: $@"

.PHONY: sudo
sudo: dirs $(SU_BIN)

LOGIN_SRC := bin/login/login.c
LOGIN_BIN := $(BUILD_BIN)/login
LOGIN_LD  := bin/login/login.ld

$(LOGIN_BIN): $(LOGIN_SRC) $(EXUSER_SRC) $(EXUSER_HDR) $(KBD_DRV_PROTO) \
              $(LOGIN_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/login ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exuser -I drivers/kbd -c $(LOGIN_SRC) -o $(BUILD_OBJ)/login_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exuser -I drivers/kbd -c $(EXUSER_SRC) -o $(BUILD_OBJ)/login_user.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)  -o $(BUILD_OBJ)/login_libc.o
	$(CC) -m32 -c $(LIBC_START)          -o $(BUILD_OBJ)/login_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(LOGIN_LD) \
	    $(BUILD_OBJ)/login_start.o $(BUILD_OBJ)/login_main.o \
	    $(BUILD_OBJ)/login_user.o $(BUILD_OBJ)/login_libc.o -o $@
	@echo "[OK] login compilato: $@"

.PHONY: login
login: dirs $(LOGIN_BIN)

# --- /bin/help: l'aiuto, sfogliato da /boot/help.txt --------------------------
# ! SOLO SUL CD dal 2 ottobre 2026 (decisione dell'utente): il floppy aveva
# 512 byte liberi, e help con il suo testo ne occupava 50 KB. Senza /bin/help
# la shell mostra il suo aiuto di riserva (cmd_help in bin/sh/shell.c); il CD
# ha /bin/help e /boot/help.txt.
HELP_SRC := bin/help/help.c
HELP_BIN := $(BUILD_BIN_CD)/help
HELP_LD  := bin/help/help.ld

$(HELP_BIN): $(HELP_SRC) $(KBD_DRV_PROTO) $(HELP_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/help ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/kbd -c $(HELP_SRC) -o $(BUILD_OBJ)/help_main.o
	$(CC) -m32 -c $(LIBC_START)          -o $(BUILD_OBJ)/help_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/help_start.o $(BUILD_OBJ)/help_main.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] help compilato: $@"

.PHONY: help_prog
help_prog: dirs $(HELP_BIN)

# --- /dev/svga.drv: sceglie la risoluzione della console ----------------------
#
# ! E' UN DRIVER, E STA FRA I DRIVER. Il nome e la collocazione non sono
# un'etichetta: entrando nel catalogo /drivers viene sondato con `-i` come
# tutti gli altri, e `hwconfig -d` lo installa da solo sul disco insieme a
# kbd.drv. Tenerlo in /bin avrebbe voluto dire ricordarsi di copiarlo a
# mano su ogni sistema installato.
#
# Sul floppy e sul CD: la risoluzione si cambia da una macchina appena
# installata, che il CD degli strumenti potrebbe non averlo.
SVGA_DRV_SRC := drivers/svga/svga.c
SVGA_DRV_OUT := $(BUILD_DRIVERS)/svga.drv
SVGA_DRV_LD  := drivers/svga/svga.ld

# (voce 184 step D) bios.c runs the video BIOS in X.Org's x86emu
# (drivers/x86emu, kept as X.Org has it: GNU C, its own warnings off)
X86EMU_SRC := $(addprefix drivers/x86emu/,debug.c decode.c fpu.c ops.c ops2.c prim_ops.c sys.c)

$(SVGA_DRV_OUT): $(SVGA_DRV_SRC) drivers/svga/bios.c drivers/svga/bios.h $(X86EMU_SRC) drivers/accel/video_proto.h drivers/accel/video_ferma.h drivers/wserver/win_proto.h $(SVGA_DRV_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione driver ring3 svga.drv ==="
	@mkdir -p $(BUILD_DRIVERS)/x86emu
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/accel -I drivers/pci -I drivers/x86emu -c $(SVGA_DRV_SRC) -o $(BUILD_DRIVERS)/svga_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/pci -I drivers/x86emu -c drivers/svga/bios.c -o $(BUILD_DRIVERS)/svga_bios.o
	for f in $(X86EMU_SRC); do $(CC) $(subst -std=c11,-std=gnu11,$(CFLAGS_USER)) -w -I lib/include -I drivers/x86emu -c $$f -o $(BUILD_DRIVERS)/x86emu/$$(basename $$f .c).o || exit 1; done
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)   -o $(BUILD_DRIVERS)/svga_libc.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_DRIVERS)/svga_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(SVGA_DRV_LD) \
	    $(BUILD_DRIVERS)/svga_start.o \
	    $(BUILD_DRIVERS)/svga_main.o  \
	    $(BUILD_DRIVERS)/svga_bios.o  \
	    $(patsubst drivers/x86emu/%.c,$(BUILD_DRIVERS)/x86emu/%.o,$(X86EMU_SRC)) \
	    $(BUILD_DRIVERS)/svga_libc.o  \
	    -o $@
	@echo "[OK] svga.drv compilato: $@"

.PHONY: svga_drv
svga_drv: dirs $(SVGA_DRV_OUT)

# --- /dev/vgaprova.drv: rompe lo schermo APPOSTA -----------------------------
#
# Non e' un driver: e' lo strumento di misura della rete di sicurezza. Si
# chiama .drv perche' dal 13 agosto 2026 e' l'unico modo di ottenere le porte
# I/O, e senza quelle non puo' mettere la scheda in modalita' grafica.
#
# Serve perche' vga_ripristina_testo() nel kernel e' codice di emergenza, e un
# codice di emergenza mai eseguito e' un codice che non si sa se funziona.
VGAPROVA_SRC := drivers/vgaprova/vgaprova.c
VGAPROVA_OUT := $(BUILD_DRIVERS)/vgaprova.drv
VGAPROVA_LD  := drivers/vgaprova/vgaprova.ld

$(VGAPROVA_OUT): $(VGAPROVA_SRC) $(VGAPROVA_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione strumento di prova vgaprova.drv ==="
	@mkdir -p $(BUILD_DRIVERS)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(VGAPROVA_SRC) -o $(BUILD_DRIVERS)/vgaprova_main.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)   -o $(BUILD_DRIVERS)/vgaprova_libc.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_DRIVERS)/vgaprova_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(VGAPROVA_LD) \
	    $(BUILD_DRIVERS)/vgaprova_start.o \
	    $(BUILD_DRIVERS)/vgaprova_main.o  \
	    $(BUILD_DRIVERS)/vgaprova_libc.o  \
	    -o $@
	@echo "[OK] vgaprova.drv compilato: $@"

.PHONY: vgaprova_drv
vgaprova_drv: dirs $(VGAPROVA_OUT)

# --- /dev/sonda.drv: il referto della macchina -------------------------------
#
# Non e' un driver nemmeno lei, ed e' .drv per la stessa ragione di vgaprova:
# le porte I/O passano da quel varco, e senza porte non si legge ne' il bus PCI
# ne' un registro VGA.
#
# Serve a scrivere driver per macchine che non si hanno sotto mano: si avvia
# dal dischetto, guarda dentro la macchina e lascia il referto su un file. La
# prima e' la SiS M760GX di un portatile Acer, che nessun emulatore sa fare.
SONDA_SRC := drivers/sonda/sonda.c
# ! IN drivers-cd, NON IN drivers. mkfloppy.sh copia sul dischetto TUTTO quel
# che trova in build/drivers/, e sul floppy restano ventiseimila byte liberi
# contro i ventisettemila di questo file: ci finirebbe dentro a forza,
# lasciando fuori qualcos'altro. Sta sul CD e sul dischetto suo — dist/sonda.img
# — che se lo prende dove sta.
SONDA_OUT := $(BUILD_DRIVERS_CD)/sonda.drv
SONDA_LD  := drivers/sonda/sonda.ld

$(SONDA_OUT): $(SONDA_SRC) $(SONDA_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione strumento di diagnosi sonda.drv ==="
	@mkdir -p $(BUILD_DRIVERS_CD)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(SONDA_SRC) -o $(BUILD_DRIVERS_CD)/sonda_main.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)   -o $(BUILD_DRIVERS_CD)/sonda_libc.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_DRIVERS_CD)/sonda_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(SONDA_LD) \
	    $(BUILD_DRIVERS_CD)/sonda_start.o \
	    $(BUILD_DRIVERS_CD)/sonda_main.o  \
	    $(BUILD_DRIVERS_CD)/sonda_libc.o  \
	    -o $@
	@echo "[OK] sonda.drv compilato: $@"

.PHONY: sonda_drv
sonda_drv: dirs $(SONDA_OUT)

# --- /dev/mappa.drv: il ritratto di un dispositivo PCI ----------------------
# ! NON E' UN DOPPIONE DELLA SONDA. sonda.drv fotografa una MACCHINA — che
# chipset ha, come il BIOS ha lasciato la scheda video — e serve una volta,
# quando una macchina nuova arriva sul tavolo. Questo guarda UN DISPOSITIVO, e
# serve tutte le volte che se ne deve scrivere il driver.
MAPPA_SRC := drivers/mappa/mappa.c
MAPPA_LD  := drivers/mappa/mappa.ld
MAPPA_OUT := $(BUILD_DRIVERS_CD)/mappa.drv

$(MAPPA_OUT): $(MAPPA_SRC) $(MAPPA_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione mappa.drv ==="
	@mkdir -p $(BUILD_DRIVERS_CD)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(MAPPA_SRC) -o $(BUILD_DRIVERS_CD)/mappa_main.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC) -o $(BUILD_DRIVERS_CD)/mappa_libc.o
	$(CC) -m32 -c $(LIBC_START)          -o $(BUILD_DRIVERS_CD)/mappa_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(MAPPA_LD) \
	    $(BUILD_DRIVERS_CD)/mappa_start.o \
	    $(BUILD_DRIVERS_CD)/mappa_main.o  \
	    $(BUILD_DRIVERS_CD)/mappa_libc.o  \
	    -o $@
	@echo "[OK] mappa.drv compilato: $@"

.PHONY: mappa_drv
mappa_drv: dirs $(MAPPA_OUT)

# --- Three programs born for the 64-bit work, built at 32 bit too ------------
# (2026-10-14) `make verifica-programmi` wants every source in bin/ and
# drivers/ to produce something, and that is right: a program that exists in
# one architecture only is a program nobody remembers to build. They use the
# generic link script, lib/programma.ld.
#   /bin/prova64    the libc self-test (bin/prova64): says the same at 32 bit
#   /bin/sha256sum  the SHA-256 of files, in the format of GNU coreutils
#   /dev/fetta.drv  a block device that is a slice of another one
PROVA64_BIN   := $(BUILD_BIN_CD)/prova64
SHA256SUM_BIN := $(BUILD_BIN_CD)/sha256sum
CATTURA_BIN := $(BUILD_BIN_CD)/cattura
GREP_BIN := $(BUILD_BIN_CD)/grep
READLINK_BIN := $(BUILD_BIN_CD)/readlink
FETTA_OUT     := $(BUILD_DRIVERS_CD)/fetta.drv

# The fourth argument, when given, is "statica": the libc is compiled into
# the program instead of reached through libc.so. prova64 needs it, because
# signals live only in the static libc (see the signals section of
# lib/libc.c) and that is half of what it tests.
define PROGRAMMA_GENERICO_32
$(1): $(2) lib/programma.ld $$(LIBC_HDR) $$(LIBC_SRC) $$(LIBC_DIN) $$(LIBC_START) $$(SEGNO_FLAG)
	@echo "=== Compilazione $$@ ==="
	@mkdir -p $$(dir $(1)) $$(BUILD_OBJ)
	$$(CC) $$(CFLAGS_USER) -I lib/include -I $$(dir $(2)) -c $(2) -o $$(BUILD_OBJ)/$(3)_main.o
	$$(CC) -m32 -c $$(LIBC_START) -o $$(BUILD_OBJ)/$(3)_start.o
	$(if $(4),$$(CC) $$(CFLAGS_USER) -c $$(LIBC_SRC) -o $$(BUILD_OBJ)/$(3)_libc.o)
	$$(LD) -m $$(CROSS_LD_EMU) -nostdlib --gc-sections $$(LD_DIN) \
	    $$(BUILD_OBJ)/$(3)_start.o $$(BUILD_OBJ)/$(3)_main.o \
	    $(if $(4),$$(BUILD_OBJ)/$(3)_libc.o,$$(LIBC_DIN)) -o $$@
	@echo "[OK] $$@"
endef
$(eval $(call PROGRAMMA_GENERICO_32,$(PROVA64_BIN),bin/prova64/prova64.c,prova64,statica))
$(eval $(call PROGRAMMA_GENERICO_32,$(SHA256SUM_BIN),bin/sha256sum/sha256sum.c,sha256sum))
$(eval $(call PROGRAMMA_GENERICO_32,$(GREP_BIN),bin/grep/grep.c,grep))
$(eval $(call PROGRAMMA_GENERICO_32,$(READLINK_BIN),bin/readlink/readlink.c,readlink,statica))
# /bin/cattura: the screen to a PNG; the PNG writer needs deflate, as in pennello
$(CATTURA_BIN): bin/cattura/cattura.c lib/eximg/scrivi.c lib/exzip/deflate.c drivers/wserver/win_proto.h lib/programma.ld $(LIBC_HDR) $(LIBC_SRC) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione $@ ==="
	@mkdir -p $(dir $@) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/eximg -I drivers/wserver -c bin/cattura/cattura.c -o $(BUILD_OBJ)/cattura_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/eximg -I lib/exzip -c lib/eximg/scrivi.c -o $(BUILD_OBJ)/cattura_scrivi.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exzip -c lib/exzip/deflate.c -o $(BUILD_OBJ)/cattura_deflate.o
	$(CC) -m32 -c $(LIBC_START) -o $(BUILD_OBJ)/cattura_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/cattura_start.o $(BUILD_OBJ)/cattura_main.o \
	    $(BUILD_OBJ)/cattura_scrivi.o $(BUILD_OBJ)/cattura_deflate.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] $@"
# ! STATICA come ogni .drv (verifica-statici): un driver di blocchi deve
# partire anche quando libc.so non si legge.
$(eval $(call PROGRAMMA_GENERICO_32,$(FETTA_OUT),drivers/fetta/fetta.c,fetta,statica))

.PHONY: prova64 sha256sum cattura grep readlink fetta_drv
prova64:   dirs $(PROVA64_BIN)
sha256sum: dirs $(SHA256SUM_BIN)
cattura: dirs $(CATTURA_BIN)
grep: dirs $(GREP_BIN)
readlink: dirs $(READLINK_BIN)
fetta_drv: dirs $(FETTA_OUT)

# --- /dev/ramdisk.drv: un disco a blocchi tenuto in memoria ------------------
#
# La prova della cucitura di kernel/block/blkr3.c: se mkfs, mount e cp
# funzionano su un disco servito da un processo in ring 3, la strada per le
# chiavette USB e' aperta e tutto il resto e' driver. Sta sul CD, non sul
# floppy: e' uno strumento, e sul dischetto non ci sono 27 KB da regalare.
RAMDISK_SRC := drivers/ramdisk/ramdisk.c
RAMDISK_OUT := $(BUILD_DRIVERS_CD)/ramdisk.drv
RAMDISK_LD  := drivers/ramdisk/ramdisk.ld

$(RAMDISK_OUT): $(RAMDISK_SRC) $(RAMDISK_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione ramdisk.drv ==="
	@mkdir -p $(BUILD_DRIVERS_CD)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(RAMDISK_SRC) -o $(BUILD_DRIVERS_CD)/ramdisk_main.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)   -o $(BUILD_DRIVERS_CD)/ramdisk_libc.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_DRIVERS_CD)/ramdisk_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(RAMDISK_LD) \
	    $(BUILD_DRIVERS_CD)/ramdisk_start.o \
	    $(BUILD_DRIVERS_CD)/ramdisk_main.o  \
	    $(BUILD_DRIVERS_CD)/ramdisk_libc.o  \
	    -o $@
	@echo "[OK] ramdisk.drv compilato: $@"

.PHONY: ramdisk_drv
ramdisk_drv: dirs $(RAMDISK_OUT)

# --- /dev/mouseser.drv: mouse seriale, protocollo Microsoft ------------------
#
# Hardware separato dalla tastiera, quindi driver separato — al contrario del
# mouse PS/2, che condivide l'8042 con la tastiera e sta dentro kbd.drv.
# Registra il servizio "mouse" e parla lo stesso protocollo (kbd_proto.h).
#
# Sul CD e non sul floppy: un mouse seriale e' raro, e il floppy e' pieno.
MOUSESER_SRC := drivers/mouseser/mouseser.c
MOUSESER_OUT := $(BUILD_DRIVERS)/mouseser.drv
MOUSESER_LD  := drivers/mouseser/mouseser.ld

$(MOUSESER_OUT): $(MOUSESER_SRC) $(KBD_DRV_PROTO) $(MOUSESER_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione driver ring3 mouseser.drv ==="
	@mkdir -p $(BUILD_DRIVERS)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/kbd -c $(MOUSESER_SRC) -o $(BUILD_DRIVERS)/mouseser_main.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)   -o $(BUILD_DRIVERS)/mouseser_libc.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_DRIVERS)/mouseser_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(MOUSESER_LD) \
	    $(BUILD_DRIVERS)/mouseser_start.o \
	    $(BUILD_DRIVERS)/mouseser_main.o  \
	    $(BUILD_DRIVERS)/mouseser_libc.o  \
	    -o $@
	@echo "[OK] mouseser.drv compilato: $@"

.PHONY: mouseser_drv
mouseser_drv: dirs $(MOUSESER_OUT)

# --- /dev/uhci.drv: USB (controller UHCI + enumerazione + HID «boot») -------
#
# Una scheda madre senza supporto legacy non ha l'8042: tastiera e mouse sono
# USB e basta. UHCI e' il controller piu' semplice, ed e' il posto giusto dove
# far nascere lo stack — enumerazione, descrittori e HID sono identici su
# qualunque controller, e cambieranno solo di casa quando arrivera' xHCI.
# ! LA META' COMUNE DELLO STACK USB, COMPILATA DENTRO TUTT'E DUE I DRIVER.
# Non e' una libreria e non c'e' un .a: ogni driver e' un eseguibile statico a
# se', quindi il file si compila una volta per driver con un nome di oggetto
# diverso. E' lo stesso trattamento che ha gia' libc.c, per la stessa ragione.
USB_MASSA_SRC  := drivers/usb/usb_massa.c
USB_MASSA_HDR  := drivers/usb/usb_massa.h
USB_COMUNE_SRC := drivers/usb/usb_comune.c
USB_COMUNE_HDR := drivers/usb/usb_comune.h

UHCI_SRC := drivers/uhci/uhci.c
UHCI_OUT := $(BUILD_DRIVERS)/uhci.drv
UHCI_LD  := drivers/uhci/uhci.ld

$(UHCI_OUT): $(UHCI_SRC) $(USB_COMUNE_SRC) $(USB_COMUNE_HDR) $(USB_MASSA_SRC) $(USB_MASSA_HDR) $(PCI_DRV_PROTO) $(KBD_DRV_PROTO) $(UHCI_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione driver ring3 uhci.drv ==="
	@mkdir -p $(BUILD_DRIVERS)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/pci -I drivers/kbd -I drivers/usb -c $(UHCI_SRC) -o $(BUILD_DRIVERS)/uhci_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/kbd -I drivers/usb -c $(USB_COMUNE_SRC) -o $(BUILD_DRIVERS)/uhci_usb.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/usb -c $(USB_MASSA_SRC) -o $(BUILD_DRIVERS)/uhci_massa.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)   -o $(BUILD_DRIVERS)/uhci_libc.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_DRIVERS)/uhci_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(UHCI_LD) \
	    $(BUILD_DRIVERS)/uhci_start.o \
	    $(BUILD_DRIVERS)/uhci_main.o  \
	    $(BUILD_DRIVERS)/uhci_usb.o   \
	    $(BUILD_DRIVERS)/uhci_massa.o \
	    $(BUILD_DRIVERS)/uhci_libc.o  \
	    -o $@
	@echo "[OK] uhci.drv compilato: $@"

.PHONY: uhci_drv
uhci_drv: dirs $(UHCI_OUT)

# --- /dev/xhci.drv: il controller di una macchina senza legacy ---------------
#
# ! VA SUL FLOPPY ACCANTO A pci E uhci, e per la stessa ragione: una macchina
# senza 8042 deve trovare sul supporto di avvio tutto cio' che le serve per
# avere una tastiera. Su quelle macchine il controller e' questo, non l'UHCI.
XHCI_SRC := drivers/xhci/xhci.c
XHCI_OUT := $(BUILD_DRIVERS)/xhci.drv
XHCI_LD  := drivers/xhci/xhci.ld

$(XHCI_OUT): $(XHCI_SRC) $(USB_COMUNE_SRC) $(USB_COMUNE_HDR) $(USB_MASSA_SRC) $(USB_MASSA_HDR) $(PCI_DRV_PROTO) $(KBD_DRV_PROTO) $(XHCI_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione driver ring3 xhci.drv ==="
	@mkdir -p $(BUILD_DRIVERS)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/pci -I drivers/kbd -I drivers/usb -c $(XHCI_SRC) -o $(BUILD_DRIVERS)/xhci_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/kbd -I drivers/usb -c $(USB_COMUNE_SRC) -o $(BUILD_DRIVERS)/xhci_usb.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/usb -c $(USB_MASSA_SRC) -o $(BUILD_DRIVERS)/xhci_massa.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)   -o $(BUILD_DRIVERS)/xhci_libc.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_DRIVERS)/xhci_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(XHCI_LD) \
	    $(BUILD_DRIVERS)/xhci_start.o \
	    $(BUILD_DRIVERS)/xhci_main.o  \
	    $(BUILD_DRIVERS)/xhci_usb.o   \
	    $(BUILD_DRIVERS)/xhci_massa.o \
	    $(BUILD_DRIVERS)/xhci_libc.o  \
	    -o $@
	@echo "[OK] xhci.drv compilato: $@"

.PHONY: xhci_drv
xhci_drv: dirs $(XHCI_OUT)

# --- /dev/ehci.drv: USB 2.0 --------------------------------------------------
#
# Il controller che serve alle macchine vere di quell'epoca: il SiS 964
# dell'Acer ha tre OHCI e un EHCI, cioe' nessuno dei due che sapevamo guidare.
# Serve solo memorie di massa: mouse e tastiere restano di uhci/xhci.
EHCI_SRC := drivers/ehci/ehci.c
EHCI_OUT := $(BUILD_DRIVERS_CD)/ehci.drv
EHCI_LD  := drivers/ehci/ehci.ld

$(EHCI_OUT): $(EHCI_SRC) $(USB_COMUNE_SRC) $(USB_COMUNE_HDR) $(USB_MASSA_SRC) $(USB_MASSA_HDR) $(PCI_DRV_PROTO) $(EHCI_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione driver ring3 ehci.drv ==="
	@mkdir -p $(BUILD_DRIVERS_CD)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/pci -I drivers/usb -c $(EHCI_SRC) -o $(BUILD_DRIVERS_CD)/ehci_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/kbd -I drivers/usb -c $(USB_COMUNE_SRC) -o $(BUILD_DRIVERS_CD)/ehci_usb.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/usb -c $(USB_MASSA_SRC) -o $(BUILD_DRIVERS_CD)/ehci_massa.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)   -o $(BUILD_DRIVERS_CD)/ehci_libc.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_DRIVERS_CD)/ehci_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(EHCI_LD) \
	    $(BUILD_DRIVERS_CD)/ehci_start.o \
	    $(BUILD_DRIVERS_CD)/ehci_main.o  \
	    $(BUILD_DRIVERS_CD)/ehci_usb.o   \
	    $(BUILD_DRIVERS_CD)/ehci_massa.o \
	    $(BUILD_DRIVERS_CD)/ehci_libc.o  \
	    -o $@
	@echo "[OK] ehci.drv compilato: $@"

.PHONY: ehci_drv
ehci_drv: dirs $(EHCI_OUT)

# --- /dev/ohci.drv: USB 1.1 su tutto cio' che non e' Intel -------------------
#
# UHCI e OHCI fanno la stessa cosa in due modi: Intel e VIA hanno messo il
# primo, tutti gli altri — SiS, ALi, NVIDIA, ATI, Apple — il secondo. Senza
# questo, su quelle macchine l'EHCI cede le porte USB 1.1 a un compagno che
# non ha driver, cioe' le butta via.
OHCI_SRC := drivers/ohci/ohci.c
OHCI_OUT := $(BUILD_DRIVERS_CD)/ohci.drv
OHCI_LD  := drivers/ohci/ohci.ld

$(OHCI_OUT): $(OHCI_SRC) $(USB_COMUNE_SRC) $(USB_COMUNE_HDR) $(USB_MASSA_SRC) $(USB_MASSA_HDR) $(PCI_DRV_PROTO) $(KBD_DRV_PROTO) $(OHCI_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione driver ring3 ohci.drv ==="
	@mkdir -p $(BUILD_DRIVERS_CD)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/pci -I drivers/usb -I drivers/kbd -c $(OHCI_SRC) -o $(BUILD_DRIVERS_CD)/ohci_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/kbd -I drivers/usb -c $(USB_COMUNE_SRC) -o $(BUILD_DRIVERS_CD)/ohci_usb.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/usb -c $(USB_MASSA_SRC) -o $(BUILD_DRIVERS_CD)/ohci_massa.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)   -o $(BUILD_DRIVERS_CD)/ohci_libc.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_DRIVERS_CD)/ohci_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(OHCI_LD) \
	    $(BUILD_DRIVERS_CD)/ohci_start.o \
	    $(BUILD_DRIVERS_CD)/ohci_main.o  \
	    $(BUILD_DRIVERS_CD)/ohci_usb.o   \
	    $(BUILD_DRIVERS_CD)/ohci_massa.o \
	    $(BUILD_DRIVERS_CD)/ohci_libc.o  \
	    -o $@
	@echo "[OK] ohci.drv compilato: $@"

.PHONY: ohci_drv
ohci_drv: dirs $(OHCI_OUT)

# --- /dev/sis.drv: cambiare modalita' senza il BIOS, su una SiS M760GX -------
#
# Non serve a scegliere la risoluzione — quella la mette Stage 2 — ma a
# RIMETTERE IL TESTO quando il server grafico e' morto: il pezzo che
# DIREZIONE.md chiede dal 12 agosto 2026 e che vga_modo3.c dichiara di non
# poter fare da solo su ferro vero con una VESA attiva.
#
# ! LE TABELLE SONO GENERATE dai referti in sonda/ con tools/sonda2tab.py, e
# valgono per QUELLA scheda e QUEL pannello.
SIS_SRC := drivers/sis/sis.c
# ! IL MOTORE 2D STA IN UN FILE SUO, e non e' per lunghezza: sis.c riscrive i
# registri del CRTC per cambiare MODALITA', sis_2d.c ordina disegni a un motore
# che con la modalita' non c'entra. Sono due periferiche dentro lo stesso chip,
# e i loro valori vengono da due posti diversi — sis.c dalla sonda su una
# macchina vera, sis_2d.c dalla mappa di sisfb. Tenerli separati e' quel che
# permette di dire, di ogni numero, da dove viene.
SIS_2D_SRC := drivers/sis/sis_2d.c
SIS_HDR := drivers/sis/sis_tab.h drivers/sis/sis_2d.h
SIS_OUT := $(BUILD_DRIVERS_CD)/sis.drv
SIS_LD  := drivers/sis/sis.ld

# ! -I drivers/accel PERCHE' IL PROTOCOLLO DELL'ACCELERATORE E' CONDIVISO:
# accel_proto.h lo includono sis.drv (che offre il servizio) e wserver (che lo
# chiede). Sta in una directory sua, come win_proto.h e audio_proto.h, perche'
# un protocollo che vive dentro una delle due parti e' un protocollo che quella
# parte cambia senza accorgersi dell'altra.
$(SIS_OUT): $(SIS_SRC) $(SIS_2D_SRC) $(SIS_HDR) drivers/sis/ponte_tab.h drivers/accel/accel_proto.h $(SIS_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione sis.drv ==="
	@mkdir -p $(BUILD_DRIVERS_CD)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/sis -I drivers/accel -c $(SIS_SRC) -o $(BUILD_DRIVERS_CD)/sis_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/sis -I drivers/accel -c $(SIS_2D_SRC) -o $(BUILD_DRIVERS_CD)/sis_2d.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)   -o $(BUILD_DRIVERS_CD)/sis_libc.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_DRIVERS_CD)/sis_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(SIS_LD) \
	    $(BUILD_DRIVERS_CD)/sis_start.o \
	    $(BUILD_DRIVERS_CD)/sis_main.o  \
	    $(BUILD_DRIVERS_CD)/sis_2d.o    \
	    $(BUILD_DRIVERS_CD)/sis_libc.o  \
	    -o $@
	@echo "[OK] sis.drv compilato: $@"

.PHONY: sis_drv
sis_drv: dirs $(SIS_OUT)

# --- /bin/winprova: la prova del toolkit ExWin -------------------------------
EXWIN_SRC := lib/exwin/exwin.c
# included by exwin.c at its end (the grid, exwin.so 0.034)
EXWIN_PEZZI := lib/exwin/griglia.c lib/exwin/albero.c lib/exwin/appmenu.c
# the themes (debug/implementazione_TEMA001): the engine and the ten themes,
# compiled into exwin.so (and later into wserver for the window frames)
EXTEMA_SRC := lib/exwin/extema.c $(sort $(wildcard lib/exwin/temi/*.c))
EXTEMA_HDR := lib/exwin/extema.h
# ! TRE HEADER PER TRE LINGUAGGI, UNA LIBRERIA SOLA. exwin.hpp e exwin.bi non
# sono due toolkit in piu': avvolgono le stesse funzioni C. Se ex_crea()
# cambia, il C++ non compila piu' e lo si scopre subito.
EXWIN_HDR := lib/exwin/exwin.h lib/exwin/exwin.hpp lib/exwin/exwin.bi lib/exwin/appmenu.h

# ! LE DIRECTORY DI /exwin SI DICHIARANO QUI, PRIMA DI CHI LE USA. Stavano piu'
# in basso, accanto alle applicazioni, e la libreria condivisa — che viene
# prima — le trovava VUOTE: con `:=` make espande subito, quindi il link
# scriveva in «/exwin.so», cioe' nella radice del disco. Non un errore di
# sintassi: un percorso sbagliato, e il permesso negato come unico indizio.
BUILD_EXWIN     := $(BUILD_DIR)/exwin
BUILD_EXWIN_BIN := $(BUILD_EXWIN)/bin
BUILD_EXWIN_LIB := $(BUILD_EXWIN)/lib

# ! IL BLOCCO DEL SERVER STA QUI SOTTO E NON PIU' IN ALTO, per la stessa
# ragione scritta qui sopra: usa $(BUILD_EXWIN_BIN), e con `:=` make espande
# subito. Messo prima di questa riga, WSERVER_OUT diventava «/wserver» — la
# radice del disco — e il link falliva con un permesso negato che non diceva
# niente. E' lo stesso inciampo di exwin.so, due mesi dopo.

# --- /exwin/bin/wserver: il server a finestre, gradino 1 ---------------------
#
# ! NON E' PIU' UN DRIVER, E NON DEVE ESSERLO. Si chiamava wserver.drv per una
# ragione sola — mmio_map() e' riservata agli eseguibili caricati da un *.drv —
# e dal 17 agosto 2026 quella ragione non c'e' piu': mappa il framebuffer con
# fb_map(), che non prende argomenti, non da' nessuna porta e non chiede di
# essere un driver.
#
# ! ED E' CIO' CHE RENDE LA GRAFICA MULTIUTENTE DAVVERO. Finche' stava in /dev
# — che e' di root — un utente normale non poteva eseguirlo, quindi non poteva
# avere un server: e il nome di servizio PER UTENTE che win_proto.h descrive
# dal 17 agosto («root registra wserver, chiunque altro <uid>:wserver») era una
# regola per una situazione che non si poteva verificare. Provato il 19 agosto:
# «/dev/wserver.drv non eseguibile da questo utente (err=-13)».
#
# Restare in /dev con un nome che promette privilegi era anche il rischio
# opposto: il giorno che qualcuno avesse allargato quei permessi per far
# funzionare la scrivania, avrebbe dato ioport_bind e dma_alloc a tutti.
#
# ! E VA SUL CD, NON SUL FLOPPY, ed e' una scelta di spazio dichiarata: il
# floppy e' il supporto che deve bastare da solo per AVERE UNA TASTIERA, e li'
# ci stanno kbd, pci, uhci, xhci e mouseser. Un server grafico non serve a
# far ripartire una macchina muta — serve dopo.
WSERVER_SRC := drivers/wserver/wserver.c
WSERVER_OUT := $(BUILD_EXWIN_BIN)/wserver
WSERVER_LD  := drivers/wserver/wserver.ld
WIN_PROTO   := drivers/wserver/win_proto.h
FONT_SRC    := kernel/arch/x86/font8x16.c
# the crystal pointers (voce 139): the user's module and its data
WSERVER_CURSORI := drivers/wserver/cursori/ex_cursor.c drivers/wserver/cursori/ex_cursor_data.c

$(WSERVER_OUT): $(WSERVER_SRC) $(WIN_PROTO) $(KBD_DRV_PROTO) $(WSERVER_LD) \
                drivers/accel/accel_proto.h drivers/accel/video_proto.h \
                $(FONT_SRC) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG) \
                $(WSERVER_CURSORI) drivers/wserver/cursori/ex_cursor.h
	@echo "=== Compilazione /exwin/bin/wserver ==="
	@mkdir -p $(BUILD_EXWIN_BIN) $(BUILD_OBJ)
	@# ! -I drivers/accel: il protocollo dell'acceleratore 2D. wserver lo
	@# CHIEDE, sis.drv lo OFFRE, e nessuno dei due lo possiede — per la
	@# stessa ragione per cui win_proto.h non sta dentro le applicazioni.
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/kbd -I drivers/wserver -I drivers/accel -c $(WSERVER_SRC) -o $(BUILD_OBJ)/wserver_main.o
	@# ! LO STESSO CARATTERE DELLA CONSOLE, non una copia sua. Cosi' una
	@# scritta dentro una finestra e una sulla console di testo hanno la
	@# stessa forma, ed e' la stessa ragione per cui vga_modo3.c ricarica
	@# proprio font8x16 quando rimette il modo testo.
	$(CC) $(CFLAGS_USER) -I lib/include -I kernel/include -c $(FONT_SRC) -o $(BUILD_OBJ)/wserver_font.o
	$(CC) $(CFLAGS_USER) -I drivers/wserver/cursori -c drivers/wserver/cursori/ex_cursor.c -o $(BUILD_OBJ)/wserver_cursore.o
	$(CC) $(CFLAGS_USER) -I drivers/wserver/cursori -c drivers/wserver/cursori/ex_cursor_data.c -o $(BUILD_OBJ)/wserver_cursori.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)   -o $(BUILD_OBJ)/wserver_libc.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_OBJ)/wserver_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(WSERVER_LD) \
	    $(BUILD_OBJ)/wserver_start.o \
	    $(BUILD_OBJ)/wserver_main.o  \
	    $(BUILD_OBJ)/wserver_font.o  \
	    $(BUILD_OBJ)/wserver_cursore.o $(BUILD_OBJ)/wserver_cursori.o \
	    $(BUILD_OBJ)/wserver_libc.o  \
	    -o $@
	@echo "[OK] wserver compilato: $@"

.PHONY: wserver
wserver: dirs $(WSERVER_OUT)


# =============================================================================
# LA LIBRERIA CONDIVISA — /exwin/lib/exwin.so
#
# ! IL TOOLKIT NON SI COLLEGA PIU' DENTRO OGNI APPLICAZIONE. Prima ogni
# programma grafico si portava 13 KB di exwin.c piu' 4 KB di font: tre
# applicazioni erano tre copie identiche. Adesso c'e' una libreria sola,
# caricata una volta dal kernel e mappata in tutti (kernel/loader/lib.c), e
# nell'applicazione entra soltanto exwin_stub.c — i ponti verso di lei.
#
# ! LA LIBRERIA SI PORTA DENTRO LA PROPRIA libc, come una DLL con il CRT
# statico. Non e' spreco: quella copia sta in un posto solo, mentre prima ce
# n'era una per applicazione. La libc condivisa e' il passo dopo.
#
# ! NIENTE start.S QUI. Una libreria non parte: non ha un _start, il suo punto
# d'ingresso e' la TABELLA dei nomi. Vedi lib/exwin/exwin.ld.
# =============================================================================
# ! IL LETTORE DEI FONT E' UN FILE A PARTE MA NON UNA LIBRERIA A PARTE. Ogni
# programma grafico scrive del testo e carica gia' exwin.so: farne un .so
# obbligherebbe tutti ad aprirne uno in piu' per centocinquanta righe. Il file
# resta separato perche' il giorno che arriva qualcosa che COSTA — contorni da
# rasterizzare, antialiasing, una cache dei glifi — quello andra' fuori, aperto
# quando serve come eximg. Vedi lib/exfont/exfont.h.
# I file dei font, che vanno sull'ISO sotto /exwin/font. Sono dati, non
# sorgenti: il perche' stiano nel repository gia' costruiti sta in
# exwin/font/leggimi.md.
FONT_TTF_DIR  := exwin/font
FONT_TTF      := $(wildcard $(FONT_TTF_DIR)/*.ttf)

# ! LA DOCUMENTAZIONE DELLE APPLICAZIONI GRAFICHE E' FATTA DI PAGINE HTML, e
# sta accanto a loro invece che in /doc: la voce «Aiuto» del navigatore apre
# /exwin/doc/exbrowser.html con il navigatore stesso. Metterla in /doc l'avrebbe
# legata a un componente diverso da quello dell'applicazione che la mostra —
# cioe' un sistema dove il browser c'e' e la sua guida no.
EXWIN_DOC_DIR := exwin/doc
# ! IL FOGLIO DI STILE STA NELL'ELENCO COME LE PAGINE, e non e' pignoleria:
# e' l'unico file non-HTML della directory, quindi un wildcard sui soli .html
# lo lascerebbe fuori — e le otto pagine finirebbero sul CD senza colori e
# senza titoli grandi, senza che nessun errore lo dica.
EXWIN_DOC     := $(wildcard $(EXWIN_DOC_DIR)/*.html) \
                 $(wildcard $(EXWIN_DOC_DIR)/*.css)

EXFONT_SRC    := lib/exfont/exfont.c
EXFONT_HDR    := lib/exfont/exfont.h

# =============================================================================
# /exwin/lib/exfont.so — il TrueType, che e' l'altra meta'
#
# ! QUESTA VOLTA LA LIBRERIA A PARTE E' GIUSTIFICATA, ed e' utile dire in cosa
# e' diversa da exfont.c qui sopra. Quello sono centocinquanta righe che ogni
# programma grafico usa, quindi sta DENTRO exwin.so. Questo e' il contenitore
# TrueType, l'appiattimento delle curve, un rasterizzatore e una cache — cioe'
# esattamente «qualcosa che costa», che era la condizione scritta in exfont.h
# il giorno che quel file e' nato. Un orologio non apre un TrueType mai.
# =============================================================================
EXTTF_SRC     := lib/exfont/exfont_ttf.c lib/exfont/ttf.c lib/exfont/raster.c
EXTTF_HDR     := lib/exfont/exfont_ttf.h lib/exfont/ttf.h lib/exfont/raster.h

$(EXTTF_SO): $(EXTTF_SRC) $(EXTTF_HDR) \
             $(EXLIB_HDR) $(LIBC_HDR) lib/exfont/exfont.ver $(LD_EXOS_SO) $(SEGNO_FLAG)
	@echo "=== Compilazione libreria condivisa /exwin/lib/exfont.so ==="
	@mkdir -p $(BUILD_EXWIN_LIB) $(BUILD_OBJ)
	$(CC) $(CFLAGS_SO) -I lib/include -I lib/exfont -c lib/exfont/exfont_ttf.c -o $(BUILD_OBJ)/sottf_main.o
	$(CC) $(CFLAGS_SO) -I lib/exfont -c lib/exfont/ttf.c    -o $(BUILD_OBJ)/sottf_ttf.o
	$(CC) $(CFLAGS_SO) -I lib/exfont -c lib/exfont/raster.c -o $(BUILD_OBJ)/sottf_raster.o
	$(LD) -m $(CROSS_LD_EMU) $(LD_SO) -soname exfont.so --version-script lib/exfont/exfont.ver \
	    $(BUILD_OBJ)/sottf_main.o \
	    $(BUILD_OBJ)/sottf_ttf.o $(BUILD_OBJ)/sottf_raster.o \
	    $(LIBC_SO_DIN) -o $@
	@echo "[OK] exfont.so compilata: $@"

.PHONY: exfont_so
exfont_so: dirs $(EXTTF_SO)

# =============================================================================
# /exwin/lib/exhttp.so — la rete, quando gli utenti sono due
#
# ! IL CRITERIO E' SEMPRE LO STESSO: una libreria condivisa conviene quando due
# programmi la usano. Finche' c'era solo `scarica` sarebbe stata macchinario per
# niente; con il browser sono due, e ognuno si portava la propria copia di
# http.c, exhttp.c, dns.c e rete.c. Chi non apre un URL — un editor, un
# orologio, un file manager — non la carica mai.
# =============================================================================
# ! IL TLS ENTRA DENTRO exhttp.so, NON ACCANTO, e il criterio e' quello di
# sempre: chi apre un URL lo carica, chi non lo apre no. Sono cinque librerie —
# i grandi numeri, il DER, la catena, le chiavi e i cifrari — e nessuna di loro
# ha senso da sola per un programma che non parla in rete.
EXTLS_CLIENT := lib/extls/extls_client.c lib/extls/extls_pem.c \
                lib/extls/extls_kdf.c lib/extls/extls_pss.c \
                lib/excert/excert.c lib/exasn1/exasn1.c lib/exbig/exbig.c \
                lib/excurva/excurva.c \
                lib/excrypt/chacha20.c lib/excrypt/poly1305.c \
                lib/excrypt/x25519.c lib/excrypt/fe25519.c \
                lib/excrypt/sha512.c \
                lib/excrypt/aes.c lib/excrypt/gcm.c lib/excrypt/p256.c \
                lib/excrypt/sha1.c
# ! sha1.c NEL TLS DAL 4 OTTOBRE 2026: il MAC dei record in AES-CBC, per i
# siti che in TLS 1.2 non hanno altro (www.tiscali.it).
# ! p256.c NEL TLS DAL 23 SETTEMBRE 2026, sera: lo scambio di chiavi su
# secp256r1, a tempo costante, per chi lo chiede con una HelloRetryRequest.
# ! aes.c E gcm.c NEL TLS DAL 23 SETTEMBRE 2026: il secondo cifrario,
# TLS_AES_128_GCM_SHA256, per i server che non hanno ChaCha20 (eBay).
EXTLS_INC    := -I lib/extls -I lib/excert -I lib/exasn1 -I lib/exbig \
                -I lib/excrypt -I lib/excurva

# ! QUESTE TRE RIGHE STANNO QUI E NON PIU' IN BASSO, ED E' UN DIFETTO CHE HA
# FATTO PERDERE MEZZ'ORA. Erano definite accanto alla regola di /bin/scarica,
# duecento righe DOPO la regola di exhttp.so — e make espande le dipendenze di
# una regola quando la LEGGE, non quando la esegue. Quindi `$(EXHTTP_SRC)` era
# vuoto: exhttp.so non dipendeva da exhttp.c, e cambiare quel file non
# ricostruiva niente. Non dava errori — ricostruiva lo stesso ogni volta che
# cambiava uno degli altri prerequisiti, quindi quasi sempre. Si e' visto solo
# il giorno che si e' toccato SOLO exhttp.c: il CD conteneva ancora la
# libreria di prima, e la modifica «non aveva effetto».
EXHTTP_SRC  := lib/exhttp/exhttp.c
EXHTTP_HTTP := lib/exhttp/http.c
EXHTTP_HDR  := lib/exhttp/exhttp.h lib/exhttp/http.h
# ! srotola.c ONLY IN exhttp.so (25 November 2026, BROWSER002 P2): the
# compressed pages, through libz/libzstd/libbrotlidec opened with dlopen.
# netupdate compiles exhttp.c without it: exhttp.c names it as weak symbols.
EXHTTP_SROT := lib/exhttp/srotola.c
# ! h2.c THE SAME WAY (25 November 2026, BROWSER002 P4): HTTP/2 through
# libnghttp2.so.14 opened with dlopen, weak symbols in exhttp.c.
EXHTTP_H2   := lib/exhttp/h2.c


$(EXHTTP_SO): $(EXHTTP_SRC) $(EXHTTP_HTTP) $(EXHTTP_HDR) \
              $(EXLIB_HDR) $(IP_PROTO) $(DNS_SRC) $(RETE_SRC) \
              $(EXTLS_CLIENT) $(LIBC_HDR) lib/exhttp/exhttp.ver $(LD_EXOS_SO) $(SEGNO_FLAG) \
              $(EXHTTP_SROT) lib/exhttp/srotola.h $(EXHTTP_H2) lib/exhttp/h2.h
	@echo "=== Compilazione libreria condivisa /exwin/lib/exhttp.so ==="
	@mkdir -p $(BUILD_EXWIN_LIB) $(BUILD_OBJ)
	$(CC) $(CFLAGS_SO) -I lib/include -I lib/exhttp $(EXTLS_INC) -I drivers/net -c $(EXHTTP_SRC) -o $(BUILD_OBJ)/sohttp_main.o
	$(CC) $(CFLAGS_SO) -I lib/exhttp -c $(EXHTTP_HTTP) -o $(BUILD_OBJ)/sohttp_http.o
	$(CC) $(CFLAGS_SO) -I lib/include -I lib/exhttp -c $(EXHTTP_SROT) -o $(BUILD_OBJ)/sohttp_srotola.o
	$(CC) $(CFLAGS_SO) -I lib/include -I lib/exhttp -c $(EXHTTP_H2) -o $(BUILD_OBJ)/sohttp_h2.o
	$(CC) $(CFLAGS_SO) -I lib/include -I drivers/net -I drivers/pci -c $(DNS_SRC)  -o $(BUILD_OBJ)/sohttp_dns.o
	$(CC) $(CFLAGS_SO) -I lib/include -I drivers/net -I drivers/pci -c $(RETE_SRC) -o $(BUILD_OBJ)/sohttp_rete.o
	@# I mattoni dell'https: non toccano la libc, e si compilano da soli.
	@for f in $(EXTLS_CLIENT); do \
	    n=$$(basename $$f .c); \
	    $(CC) $(CFLAGS_SO) -I lib/include $(EXTLS_INC) -c $$f \
	        -o $(BUILD_OBJ)/sohttp_$$n.o || exit 1; \
	done
	$(LD) -m $(CROSS_LD_EMU) $(LD_SO) -soname exhttp.so --version-script lib/exhttp/exhttp.ver \
	    $(BUILD_OBJ)/sohttp_main.o \
	    $(BUILD_OBJ)/sohttp_http.o $(BUILD_OBJ)/sohttp_dns.o \
	    $(BUILD_OBJ)/sohttp_rete.o $(BUILD_OBJ)/sohttp_srotola.o $(BUILD_OBJ)/sohttp_h2.o \
	    $(foreach f,$(EXTLS_CLIENT),$(BUILD_OBJ)/sohttp_$(basename $(notdir $(f))).o) \
	    $(LIBC_SO_DIN) -o $@
	@echo "[OK] exhttp.so compilata: $@"

.PHONY: exhttp_so
exhttp_so: dirs $(EXHTTP_SO)

# =============================================================================
# /exwin/lib/exsuono.so — suonare un WAV o un MP3 da un programma (9 ottobre 2026)
#
# La libreria del lettore (exwin/bin/explayer) e di chiunque voglia fare un
# suono: la scrivania per l'intro, un programma dopo un'azione. Dentro c'e'
# minimp3 (lib/terze/minimp3, CC0), compilato senza SIMD. Vedi exsuono.h.
# =============================================================================
EXSUONO_SRC     := lib/exsuono/exsuono.c
EXSUONO_HDR     := lib/exsuono/exsuono.h
EXSUONO_STUB    := lib/exsuono/exsuono_stub.c

$(EXSUONO_SO): $(EXSUONO_SRC) $(EXSUONO_HDR) \
               $(EXLIB_HDR) $(AUDIO_PROTO) lib/terze/minimp3/minimp3.h \
               $(LIBC_HDR) lib/exsuono/exsuono.ver $(LD_EXOS_SO) $(SEGNO_FLAG)
	@echo "=== Compilazione libreria condivisa /exwin/lib/exsuono.so ==="
	@mkdir -p $(BUILD_EXWIN_LIB) $(BUILD_OBJ)
	$(CC) $(CFLAGS_SO) -w -I lib/include -I lib/exsuono -I lib/terze/minimp3 -I drivers/audio -c $(EXSUONO_SRC) -o $(BUILD_OBJ)/sosuono_main.o
	$(LD) -m $(CROSS_LD_EMU) $(LD_SO) -soname exsuono.so --version-script lib/exsuono/exsuono.ver \
	    $(BUILD_OBJ)/sosuono_main.o \
	    $(LIBC_SO_DIN) -o $@
	@echo "[OK] exsuono.so compilata: $@"

.PHONY: exsuono_so
exsuono_so: dirs $(EXSUONO_SO)

# =============================================================================
# /exwin/lib/exhtml.so — l'albero del marcatore, a disposizione di tutti
#
# ! QUI IL CRITERIO DEI «DUE UTENTI» E' STATO SCAVALCATO DI PROPOSITO. La
# regola di questo sistema e' che una .so conviene quando due programmi la
# usano, e il lettore di HTML ne aveva uno solo: il browser — c'e' scritto
# nella regola del browser stesso, due schermate piu' giu'. La si fa condivisa
# lo stesso perche' un albero HTML non serve solo a impaginare una pagina, e
# tenerlo dentro un eseguibile vuol dire che il secondo utente non nasce
# perche' e' scomodo, non perche' non serve.
#
# ! E LA FORMA ERA GIA' QUELLA GIUSTA: html_prepara() riceve i buffer da chi
# chiama, quindi la libreria non tiene stato e due programmi che analizzano due
# documenti insieme non si toccano. Non c'e' stato niente da rendere
# rientrante.
# =============================================================================
EXHTML_SRC     := lib/exhtml/html.c
EXHTML_HDR     := lib/exhtml/html.h

$(EXHTML_SO): $(EXHTML_SRC) $(EXHTML_HDR) \
              $(EXLIB_HDR) \
              $(LIBC_HDR) lib/exhtml/exhtml.ver $(LD_EXOS_SO) $(SEGNO_FLAG)
	@echo "=== Compilazione libreria condivisa /exwin/lib/exhtml.so ==="
	@mkdir -p $(BUILD_EXWIN_LIB) $(BUILD_OBJ)
	$(CC) $(CFLAGS_SO) -I lib/include -I lib/exhtml -c $(EXHTML_SRC) -o $(BUILD_OBJ)/sohtml_main.o
	$(LD) -m $(CROSS_LD_EMU) $(LD_SO) -soname exhtml.so --version-script lib/exhtml/exhtml.ver \
	    $(BUILD_OBJ)/sohtml_main.o \
	    $(LIBC_SO_DIN) -o $@
	@echo "[OK] exhtml.so compilata: $@"

.PHONY: exhtml_so
exhtml_so: dirs $(EXHTML_SO)

# =============================================================================
# /exwin/lib/excss.so — i fogli di stile
#
# ! E' LA PRIMA LIBRERIA DI EX-OS CHE NE USA UN'ALTRA: css.c chiama html_nome e
# html_attr, quindi qui dentro si collega lo STUB di exhtml, esattamente come
# farebbe un programma. L'alternativa era collegarsi dentro una seconda copia di
# html.c — cioe' il difetto che le librerie condivise esistono per togliere.
#
# ! CHI APRE excss APRE ANCHE exhtml, e va tenuto a mente per il tetto del
# kernel (LIB_MAX in kernel/loader/lib.c, sessantaquattro). Col browser, da
# quando c'e' il motore JavaScript, siamo a nove.
# =============================================================================
EXCSS_SRC     := lib/excss/css.c
EXCSS_HDR     := lib/excss/css.h
EXCSS_STUB    := lib/excss/excss_stub.c

$(EXCSS_SO): $(EXCSS_SRC) $(EXCSS_HDR) \
             $(EXHTML_SO) $(EXHTML_HDR) $(EXLIB_HDR) \
             $(LIBC_HDR) lib/excss/excss.ver $(LD_EXOS_SO) $(SEGNO_FLAG)
	@echo "=== Compilazione libreria condivisa /exwin/lib/excss.so ==="
	@mkdir -p $(BUILD_EXWIN_LIB) $(BUILD_OBJ)
	$(CC) $(CFLAGS_SO) -I lib/include -I lib/exhtml -I lib/excss -c $(EXCSS_SRC) -o $(BUILD_OBJ)/socss_main.o
	$(LD) -m $(CROSS_LD_EMU) $(LD_SO) -soname excss.so --version-script lib/excss/excss.ver \
	    $(BUILD_OBJ)/socss_main.o \
	    $(EXHTML_SO) $(LIBC_SO_DIN) -o $@
	@echo "[OK] excss.so compilata: $@"

.PHONY: excss_so
excss_so: dirs $(EXCSS_SO)

# =============================================================================
# /exwin/lib/exjs.so — il motore JavaScript
#
# ! CINQUE SORGENTI IN UNA LIBRERIA SOLA, e nessuno di loro e' un modulo a se':
# il lessicale, l'analizzatore, i valori, l'interprete e la libreria di base
# sono un linguaggio, e un linguaggio meta' non serve a niente. Sono file
# separati perche' mille righe per file si leggono, non perche' si possano
# staccare.
#
# ! E QUESTA E' LA LIBRERIA CHE exwin.ld AVEVA PREVISTO PER NOME quando ha
# spiegato perche' le fette sono da un megabyte: «il controllo che comincera' a
# contare da solo il giorno che arrivera' un motore JavaScript». A dire se ci
# sta e' tools/fette.py, che le misure le legge dagli ELF veri.
# =============================================================================
EXJS_SRC     := lib/exjs/lex.c lib/exjs/parse.c lib/exjs/val.c                 lib/exjs/run.c lib/exjs/base.c lib/exjs/libreria.c lib/exjs/regexp.c
EXJS_HDR     := lib/exjs/exjs.h lib/exjs/exjs_int.h
EXJS_STUB    := lib/exjs/exjs_stub.c

EXJS_OBJ     := $(BUILD_OBJ)/sojs_lex.o $(BUILD_OBJ)/sojs_parse.o                 $(BUILD_OBJ)/sojs_val.o $(BUILD_OBJ)/sojs_run.o                 $(BUILD_OBJ)/sojs_base.o $(BUILD_OBJ)/sojs_libreria.o $(BUILD_OBJ)/sojs_regexp.o

$(EXJS_SO): $(EXJS_SRC) $(EXJS_HDR)             $(EXLIB_HDR) $(LIBC_HDR) lib/exjs/exjs.ver $(LD_EXOS_SO) $(SEGNO_FLAG)
	@echo "=== Compilazione libreria condivisa /exwin/lib/exjs.so ==="
	@mkdir -p $(BUILD_EXWIN_LIB) $(BUILD_OBJ)
	@for f in $(EXJS_SRC); do 	    n=$$(basename $$f .c); 	    $(CC) $(CFLAGS_SO) -I lib/include -I lib/exjs -c $$f 	        -o $(BUILD_OBJ)/sojs_$${n}.o || exit 1; 	done
	$(LD) -m $(CROSS_LD_EMU) $(LD_SO) -soname exjs.so --version-script lib/exjs/exjs.ver 	    $(EXJS_OBJ) 	    $(LIBC_SO_DIN) -o $@
	@echo "[OK] exjs.so compilata: $@"

.PHONY: exjs_so
exjs_so: dirs $(EXJS_SO)

# =============================================================================
# /exwin/lib/quickjs.so — LO STESSO MOTORE, MA GRANDE
#
# ! DUE LIBRERIE, UNA SOLA INTERFACCIA. exjs.so e' l'ES3 scritto qui dentro,
# 66 KB; quickjs.so e' QuickJS, 648. Esportano gli STESSI NOMI — la tabella e'
# lo stesso file, $(EXJS_ESPORTA) — quindi lo stub in ogni programma e'
# identico e chi le apre non sa quale delle due ha davanti.
#
# ! I SORGENTI DI QUICKJS NON STANNO NEL REPOSITORY. Vale la regola di GCC e
# della userland: /quickjs/ e' in .gitignore. Questa regola non e' fra le
# dipendenze dell'ISO apposta — chi non ha l'albero costruisce tutto il resto
# senza accorgersene, e chi ce l'ha lancia `make quickjs_so` e basta.
#
# ! E VUOLE openlibm E QUATTRO NOMI DI libgcc, che i programmi di EX-OS non
# hanno mai chiesto: le funzioni trigonometriche per Math, e la divisione a 64
# bit che l'i386 non ha in hardware. Il perche' per esteso sta in
# tools/quickjs-exos/leggimi.md.
# =============================================================================
QUICKJS_DIR   ?= quickjs
EXQJS_SRC     := lib/exqjs/exqjs.c

QJS_SRC       := $(QUICKJS_DIR)/quickjs.c $(QUICKJS_DIR)/libregexp.c \
                 $(QUICKJS_DIR)/libunicode.c $(QUICKJS_DIR)/dtoa.c
QJS_OBJ       := $(BUILD_OBJ)/soqjs_quickjs.o $(BUILD_OBJ)/soqjs_libregexp.o \
                 $(BUILD_OBJ)/soqjs_libunicode.o $(BUILD_OBJ)/soqjs_dtoa.o

# ! -nostdinc E -D__EXOS__ NON SONO OPZIONALI. Il primo impedisce a QuickJS di
# pescare gli header del sistema OSPITE — compilerebbe contro promesse che
# dentro EX-OS nessuno mantiene; il secondo accende le cinque modifiche di
# tools/quickjs-exos/. E -Os al posto di -O2 e' cio' che fa stare il motore in
# una fetta: 648 KB invece di 946.
QJS_CFLAGS    := $(CFLAGS_USER) -Os -nostdinc -D__EXOS__ \
                 -I $(shell $(CC) -m32 -print-file-name=include) \
                 -I lib/include -I $(QUICKJS_DIR)

# ! openlibm SHARED (libm.so.4, in /lib on the CD): a third-party library as a
# .so, and the static one is not -fPIC (19 November 2026)
EXQJS_LIBM    ?= $(call dentro,exos-cross)/i386-exos/lib/libm.so
EXQJS_LIBGCC  ?= $(firstword $(wildcard $(call dentro,exos-cross)/lib/gcc/i386-exos/*/libgcc.a))

$(EXQJS_SO): $(EXQJS_SRC) $(EXJS_HDR) \
             $(EXLIB_HDR) $(LIBC_HDR) lib/exjs/exjs.ver $(LD_EXOS_SO) $(SEGNO_FLAG)
	@echo "=== Compilazione libreria condivisa /exwin/lib/quickjs.so ==="
	@bash tools/quickjs-exos/prendi.sh $(QUICKJS_DIR)
	@if [ ! -f "$(EXQJS_LIBM)" ]; then \
	    echo "   manca openlibm per il bersaglio ($(EXQJS_LIBM)):"; \
	    echo "   rimedio: tools/ricostruisci-bersaglio.sh libm"; exit 1; fi
	@if [ ! -f "$(EXQJS_LIBGCC)" ]; then \
	    echo "   manca libgcc del cross-compilatore i386-exos"; \
	    echo "   rimedio: tools/ricostruisci-bersaglio.sh libgcc"; exit 1; fi
	@mkdir -p $(BUILD_EXWIN_LIB) $(BUILD_OBJ)
	@for f in $(QJS_SRC); do \
	    n=$$(basename $$f .c); \
	    echo "   $$n.c"; \
	    $(CC) $(QJS_CFLAGS) -fPIC -c $$f -o $(BUILD_OBJ)/soqjs_$${n}.o || exit 1; \
	done
	$(CC) $(CFLAGS_SO) -Os -I lib/include -I lib/exjs -I $(QUICKJS_DIR) \
	    -c $(EXQJS_SRC) -o $(BUILD_OBJ)/soqjs_exqjs.o
	$(LD) -m $(CROSS_LD_EMU) $(LD_SO) -soname quickjs.so --version-script lib/exjs/exjs.ver \
	    $(BUILD_OBJ)/soqjs_exqjs.o $(QJS_OBJ) \
	    $(LIBC_SO_DIN) $(EXQJS_LIBM) $(EXQJS_LIBGCC) -o $@
	@echo "[OK] quickjs.so compilata: $@ ($$(du -h $@ | cut -f1))"

.PHONY: quickjs_so
quickjs_so: dirs $(EXQJS_SO)

# scarica (chiedendo) e adatta l'albero di QuickJS, e nient'altro
.PHONY: quickjs-prendi
quickjs-prendi:
	@bash tools/quickjs-exos/prendi.sh $(QUICKJS_DIR) && echo "[OK] QuickJS pronto in '$(QUICKJS_DIR)'"

# =============================================================================
# /exwin/lib/exdom.so — il ponte fra l'albero e il motore
#
# ! E' LA PRIMA LIBRERIA CHE NE APRE DUE, non una: dentro ci sono lo stub di
# exjs e quello di exhtml, come excss ha quello di exhtml. Chi apre exdom si
# ritrova tre fette occupate, e va saputo — ma l'alternativa era una copia del
# motore dentro il ponte, cioe' due interpreti nello stesso processo che non si
# vedono. Non e' spreco di spazio: e' un guasto.
# =============================================================================
EXDOM_SRC     := lib/exdom/exdom.c
EXDOM_HDR     := lib/exdom/exdom.h

$(EXDOM_SO): $(EXDOM_SRC) $(EXDOM_HDR)              $(EXJS_STUB) $(EXJS_HDR) $(EXHTML_SO) $(EXHTML_HDR)              $(EXLIB_HDR) $(LIBC_HDR) lib/exdom/exdom.ver $(LD_EXOS_SO) $(SEGNO_FLAG)
	@echo "=== Compilazione libreria condivisa /exwin/lib/exdom.so ==="
	@mkdir -p $(BUILD_EXWIN_LIB) $(BUILD_OBJ)
	$(CC) $(CFLAGS_SO) -I lib/include -I lib/exdom -I lib/exjs -I lib/exhtml -c $(EXDOM_SRC) -o $(BUILD_OBJ)/sodom_main.o
	$(CC) $(CFLAGS_SO) -I lib/include -I lib/exjs -c $(EXJS_STUB) -o $(BUILD_OBJ)/sodom_js.o
	$(LD) -m $(CROSS_LD_EMU) $(LD_SO) -soname exdom.so --version-script lib/exdom/exdom.ver 	    $(BUILD_OBJ)/sodom_main.o 	    $(BUILD_OBJ)/sodom_js.o $(EXHTML_SO) 	    $(LIBC_SO_DIN) -o $@
	@echo "[OK] exdom.so compilata: $@"

.PHONY: exdom_so
exdom_so: dirs $(EXDOM_SO)

EXLIB_HDR     := lib/include/exlib.h


$(EXWIN_SO): $(EXWIN_SRC) $(EXWIN_PEZZI) $(EXWIN_HDR) $(EXTEMA_SRC) $(EXTEMA_HDR) \
             $(EXLIB_HDR) $(WIN_PROTO) $(FONT_SRC) $(EXIMG_HDR) \
             $(EXFONT_SRC) $(EXFONT_HDR) \
             $(LIBC_HDR) lib/exwin/exwin.ver $(LD_EXOS_SO) $(SEGNO_FLAG)
	@echo "=== Compilazione libreria condivisa /exwin/lib/exwin.so ==="
	@mkdir -p $(BUILD_EXWIN_LIB) $(BUILD_OBJ)
	$(CC) $(CFLAGS_SO) -I lib/include -I lib/exwin -I lib/exfont -I lib/eximg -I drivers/wserver -I drivers/kbd -c $(EXWIN_SRC) -o $(BUILD_OBJ)/so_exwin.o
	$(CC) $(CFLAGS_SO) -I lib/include -I lib/exfont -c $(EXFONT_SRC) -o $(BUILD_OBJ)/so_exfont.o
	$(CC) $(CFLAGS_SO) -I lib/include -I kernel/include -c $(FONT_SRC) -o $(BUILD_OBJ)/so_font.o
	@for f in $(EXTEMA_SRC); do \
	    echo "  tema: $$f"; \
	    $(CC) $(CFLAGS_SO) -I lib/include -I lib/exwin -c $$f -o $(BUILD_OBJ)/so_$$(basename $$f .c).o || exit 1; \
	done
	$(LD) -m $(CROSS_LD_EMU) $(LD_SO) -soname exwin.so --version-script lib/exwin/exwin.ver \
	    $(BUILD_OBJ)/so_exwin.o \
	    $(foreach f,$(EXTEMA_SRC),$(BUILD_OBJ)/so_$(basename $(notdir $(f))).o) \
	    $(BUILD_OBJ)/so_exfont.o \
	    $(BUILD_OBJ)/so_font.o $(LIBC_SO_DIN) -o $@
	@echo "[OK] exwin.so compilata: $@"

.PHONY: exwin_so
exwin_so: dirs $(EXWIN_SO)

# --- /exwin/lib/exdlg.so: i dialoghi, in una libreria a parte ----------------
#
# ! SEPARATA DA exwin.so PERCHE' NON TUTTI LA VOGLIONO. La barra delle
# applicazioni, un orologio, un pannello non aprono file mai: tenerli separati
# vuol dire che chi non apre file non paga il dialogo. Ed e' la prova che il
# meccanismo regge con PIU' di una libreria — che era il vero dubbio.
#
# ! exdlg USA exwin, e la usa come un'applicazione qualunque: si collega lo
# STUB, non il toolkit. Portarsene dentro una copia darebbe due tabelle di
# finestre nello stesso processo, e una finestra creata dall'una sarebbe
# invisibile all'altra.
EXDLG_SRC     := lib/exdlg/exdlg.c
EXDLG_HDR     := lib/exdlg/exdlg.h


$(EXDLG_SO): $(EXDLG_SRC) $(EXDLG_HDR) lib/exdlg/scarichi.c \
             $(EXWIN_SO) $(EXWIN_HDR) $(EXLIB_HDR) \
             $(LIBC_HDR) lib/exdlg/exdlg.ver $(LD_EXOS_SO) $(SEGNO_FLAG)
	@echo "=== Compilazione libreria condivisa /exwin/lib/exdlg.so ==="
	@mkdir -p $(BUILD_EXWIN_LIB) $(BUILD_OBJ)
	$(CC) $(CFLAGS_SO) -I lib/include -I lib/exwin -I lib/exdlg -I drivers/kbd -c $(EXDLG_SRC) -o $(BUILD_OBJ)/sodlg_main.o
	$(CC) $(CFLAGS_SO) -I lib/include -I lib/exwin -I lib/exdlg -c lib/exdlg/scarichi.c -o $(BUILD_OBJ)/sodlg_scarichi.o
	$(LD) -m $(CROSS_LD_EMU) $(LD_SO) -soname exdlg.so --version-script lib/exdlg/exdlg.ver \
	    $(BUILD_OBJ)/sodlg_main.o \
	    $(BUILD_OBJ)/sodlg_scarichi.o \
	    $(EXWIN_SO) $(LIBC_SO_DIN) -o $@
	@echo "[OK] exdlg.so compilata: $@"

.PHONY: exdlg_so
exdlg_so: dirs $(EXDLG_SO)

# --- /exwin/lib/excodice.so: what the code editors know of a language --------
#
# (voce 185) The colours, the index of the names (with the included files),
# the box of names and the parameters while typing, the tree of the names:
# for C, C++, FreeBASIC, Java, Rust, PHP and HTML. exeditor and exide use it,
# so the two editors know the same things. It uses exwin as exdlg does: the
# stub, not a copy of the toolkit.
EXCODICE_SRC := lib/excodice/lingue.c lib/excodice/html.c lib/excodice/indice.c lib/excodice/aiuto.c lib/excodice/guida.c
EXCODICE_HDR := lib/excodice/excodice.h lib/excodice/interno.h
EXCODICE_OBJ := $(patsubst lib/excodice/%.c,$(BUILD_OBJ)/socod_%.o,$(EXCODICE_SRC))

$(BUILD_OBJ)/socod_%.o: lib/excodice/%.c $(EXCODICE_HDR) $(EXWIN_HDR) $(LIBC_HDR) $(SEGNO_FLAG)
	@mkdir -p $(BUILD_OBJ)
	$(CC) $(CFLAGS_SO) -I lib/include -I lib/exwin -I lib/excodice -I drivers/kbd -c $< -o $@

$(EXCODICE_SO): $(EXCODICE_OBJ) $(EXWIN_SO) lib/excodice/excodice.ver $(LD_EXOS_SO)
	@echo "=== Compilazione libreria condivisa /exwin/lib/excodice.so ==="
	@mkdir -p $(BUILD_EXWIN_LIB)
	$(LD) -m $(CROSS_LD_EMU) $(LD_SO) -soname excodice.so --version-script lib/excodice/excodice.ver \
	    $(EXCODICE_OBJ) $(EXWIN_SO) $(LIBC_SO_DIN) -o $@
	@echo "[OK] excodice.so compilata: $@"

.PHONY: excodice_so
excodice_so: dirs $(EXCODICE_SO)

# --- /bin/zip: gli archivi dalla riga di comando -----------------------------
#
# ! IL FORMATO NON STA QUI, sta in exzip.so: questo programma conosce argomenti,
# nomi e messaggi. E' la stessa divisione di eximg e dei programmi che
# disegnano, ed e' cio' che impedisce all'archiviatore di ExWin di riscriversi
# un secondo lettore di ZIP.
#
# ! COLLEGA LO STUB, non la libreria: chi tratta archivi lo sa gia' quando lo
# si compila. Vedi lib/exzip/exzip_stub.c.
ZIP_SRC := bin/zip/zip.c
# ! STA IN bin-cd E NON IN bin, cioe' SUL CD E NON SUL FLOPPY, e non e' una
# questione di spazio: `zip` apre exzip.so, e la libreria condivisa sta in
# /exwin/lib, che sul dischetto non c'e'. Sul floppy il programma partirebbe
# per dire «non trovo la libreria condivisa degli archivi» — cioe' sarebbe un
# binario che occupa 18 KB per non funzionare mai. Vedi gfedit, tolto dal
# floppy il 16 settembre 2026 per la ragione gemella.
ZIP_BIN := $(BUILD_BIN_CD)/zip
ZIP_LD  := bin/zip/zip.ld

$(ZIP_BIN): $(ZIP_SRC) $(ZIP_LD) $(EXZIP_SO) $(EXZIP_HDR) $(EXZIP_SO) \
 $(EXLIB_HDR) \
            $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/zip ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exzip -c $(ZIP_SRC) -o $(BUILD_OBJ)/zip_main.o
	$(CC) -m32 -c $(LIBC_START)          -o $(BUILD_OBJ)/zip_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/zip_start.o $(BUILD_OBJ)/zip_main.o \
	    $(EXZIP_SO) $(LIBC_DIN) -o $@
	@echo "[OK] zip compilato: $@"

.PHONY: zip_prog
zip_prog: dirs $(ZIP_BIN)

# --- /bin/tar, /bin/gzip, /bin/gunzip: @TAR-GZ, la strada 2 ------------------
#
# Un programma solo, tre nomi: argv[0] sceglie. E' statico: inflate.c e
# deflate.c ci sono compilati dentro, niente exzip.so. Vedi bin/tar/tar.c.
TAR_SRC := bin/tar/tar.c
TAR_BIN := $(BUILD_BIN_CD)/tar
TAR_LD  := bin/tar/tar.ld

$(TAR_BIN): $(TAR_SRC) $(TAR_LD) lib/eximg/inflate.c lib/eximg/inflate.h \
            lib/exzip/deflate.c lib/exzip/deflate.h lib/extar/extar.c lib/extar/extar.h \
            $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/tar ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/extar -c $(TAR_SRC) -o $(BUILD_OBJ)/tar_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/eximg -I lib/exzip -I lib/extar -c lib/extar/extar.c -o $(BUILD_OBJ)/tar_extar.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/eximg -c lib/eximg/inflate.c -o $(BUILD_OBJ)/tar_inflate.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exzip -c lib/exzip/deflate.c -o $(BUILD_OBJ)/tar_deflate.o
	$(CC) -m32 -c $(LIBC_START)          -o $(BUILD_OBJ)/tar_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/tar_start.o $(BUILD_OBJ)/tar_main.o $(BUILD_OBJ)/tar_extar.o $(BUILD_OBJ)/tar_inflate.o \
	    $(BUILD_OBJ)/tar_deflate.o $(LIBC_DIN) -o $@
	@echo "[OK] tar compilato: $@"

# gzip and gunzip are copies of tar (argv[0] chooses). They are targets of
# their own so that BINARI_SOLO_CD can name them: verifica-dipendenze-cd
# stops the build for any file in build/bin-cd that the ISO does not list.
GZIP_BIN   := $(BUILD_BIN_CD)/gzip
GUNZIP_BIN := $(BUILD_BIN_CD)/gunzip

$(GZIP_BIN) $(GUNZIP_BIN): $(TAR_BIN)
	cp $< $@

.PHONY: tar_prog
tar_prog: dirs $(TAR_BIN) $(GZIP_BIN) $(GUNZIP_BIN)

# --- /bin/runbas: esegue un programma QBASIC (@RUNBAS) ------------------------
#
# L'interprete e' gfbasic/gf_basic.c, compilato dentro: niente libreria
# condivisa, e cosi' gfedit resta un editor anche dove runbas non c'e'.
# bin/runbas/include porta i quattro mutex finti (un filo solo) e
# lib/exmat/exmat.c le funzioni di math.h che la libc non ha, con l'x87 —
# senza la libm della toolchain incrociata, che non tutte le macchine hanno.
RUNBAS_SRC := bin/runbas/runbas.c
RUNBAS_BIN := $(BUILD_BIN_CD)/runbas
RUNBAS_LD  := bin/runbas/runbas.ld

$(RUNBAS_BIN): $(RUNBAS_SRC) $(RUNBAS_LD) lib/exmat/exmat.c bin/runbas/runbas_tasto.c \
               bin/runbas/include/pthread.h gfbasic/gf_basic.c gfbasic/gf_basic.h \
               $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/runbas ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I gfbasic -c $(RUNBAS_SRC) -o $(BUILD_OBJ)/runbas_main.o
	$(CC) $(CFLAGS_USER) -Wno-misleading-indentation -DGFB_EXOS -I bin/runbas/include -I lib/include -I gfbasic \
	    -c gfbasic/gf_basic.c -o $(BUILD_OBJ)/runbas_gfb.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/kbd -c bin/runbas/runbas_tasto.c -o $(BUILD_OBJ)/runbas_tasto.o
	$(CC) $(CFLAGS_USER) -I lib/include -c lib/exmat/exmat.c -o $(BUILD_OBJ)/runbas_mat.o
	$(CC) -m32 -c $(LIBC_START)          -o $(BUILD_OBJ)/runbas_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/runbas_start.o $(BUILD_OBJ)/runbas_main.o $(BUILD_OBJ)/runbas_gfb.o \
	    $(BUILD_OBJ)/runbas_mat.o $(BUILD_OBJ)/runbas_tasto.o $(LIBC_DIN) -o $@
	@echo "[OK] runbas compilato: $@"

.PHONY: runbas_prog
runbas_prog: dirs $(RUNBAS_BIN)

# --- /exwin/lib/exzip.so: il formato ZIP, e nient'altro ----------------------
#
# ! SERVE A DUE PROGRAMMI, ed e' per questo che e' una libreria e non due
# copie: `zip` dalla riga di comando e quello di ExWin devono leggere e
# scrivere LO STESSO formato. Scritto dentro le applicazioni, il secondo che
# nasce lo riscrive, e da quel giorno i due divergono.
#
# ! NON DIPENDE DA exwin.so, come eximg e per la stessa ragione: un archivio e'
# byte, non finestre. Se dipendesse, non si potrebbe aprirne uno senza avere lo
# schermo — cioe' proprio dalla riga di comando.
#
# ! E SI PORTA DENTRO inflate.c INVECE DI CHIEDERLO A eximg.so. Quel file
# decodifica DEFLATE da mesi (PNG, GIF, i font) e lo usa gia' anche netupdate:
# e' il TERZO utente, e nessun sorgente di terzi e' entrato nel sistema per
# avere unzip. Farsi aprire eximg.so solo per quello vorrebbe dire tirarsi
# dentro i decodificatori d'immagine per leggere un archivio di testo.
EXZIP_SRC     := lib/exzip/exzip.c
EXZIP_HDR     := lib/exzip/exzip.h


# ! IL COMPRESSORE E' UN FILE A PARTE (23 settembre 2026), per la stessa ragione
# dei biscotti del navigatore: si prova da solo sull'host, contro zlib di
# Python e contro il nostro inflate — vedi tools/prova_deflate.sh.
EXZIP_DEFL    := lib/exzip/deflate.c lib/exzip/deflate.h

$(EXZIP_SO): $(EXZIP_SRC) $(EXZIP_HDR) \
             $(EXZIP_DEFL) $(EXIMG_INFLATE) lib/eximg/inflate.h \
             $(EXLIB_HDR) \
             $(LIBC_HDR) lib/exzip/exzip.ver $(LD_EXOS_SO) $(SEGNO_FLAG)
	@echo "=== Compilazione libreria condivisa /exwin/lib/exzip.so ==="
	@mkdir -p $(BUILD_EXWIN_LIB) $(BUILD_OBJ)
	$(CC) $(CFLAGS_SO) -I lib/include -I lib/exzip -I lib/eximg -c $(EXZIP_SRC) -o $(BUILD_OBJ)/sozip_main.o
	$(CC) $(CFLAGS_SO) -I lib/include -I lib/eximg -c $(EXIMG_INFLATE) -o $(BUILD_OBJ)/sozip_inflate.o
	$(CC) $(CFLAGS_SO) -I lib/include -I lib/exzip -c lib/exzip/deflate.c -o $(BUILD_OBJ)/sozip_deflate.o
	$(LD) -m $(CROSS_LD_EMU) $(LD_SO) -soname exzip.so --version-script lib/exzip/exzip.ver \
	    $(BUILD_OBJ)/sozip_main.o \
	    $(BUILD_OBJ)/sozip_inflate.o $(BUILD_OBJ)/sozip_deflate.o \
	    $(LIBC_SO_DIN) -o $@
	@echo "[OK] exzip.so compilata: $@"

.PHONY: exzip_so
exzip_so: dirs $(EXZIP_SO)

# --- /exwin/lib/exdb.so: rows for the grid from MariaDB, CSV... (voce 141) ---
# libmariadb.so.3 is opened with dlopen when a program first asks for a
# mariadb:// source: only its header is needed here (Connector/C,
# tools/mariadb-connector-c-exos/costruisci.sh).
EXDB_SRC   := lib/exdb/exdb.c
EXDB_HDR   := lib/exdb/exdb.h
EXDB_MYSQL := $(EXOS_FUORI)/cross_build/mariadb-connector-c-exos32/exos/include/mysql

$(EXDB_SO): $(EXDB_SRC) $(EXDB_HDR) lib/exdb/exdb.ver $(EXWIN_SO) $(EXWIN_HDR) \
            $(LIBC_HDR) $(LD_EXOS_SO) $(SEGNO_FLAG)
	@echo "=== Compilazione libreria condivisa /exwin/lib/exdb.so ==="
	@[ -f $(EXDB_MYSQL)/mysql.h ] || { echo "manca $(EXDB_MYSQL)/mysql.h: bash tools/mariadb-connector-c-exos/costruisci.sh 32"; exit 1; }
	@mkdir -p $(BUILD_EXWIN_LIB) $(BUILD_OBJ)
	$(CC) $(CFLAGS_SO) -I lib/include -I lib/exdb -I lib/exwin -I drivers/wserver -I drivers/kbd -I $(EXDB_MYSQL) -c $(EXDB_SRC) -o $(BUILD_OBJ)/sodb_main.o
	$(LD) -m $(CROSS_LD_EMU) $(LD_SO) -soname exdb.so --version-script lib/exdb/exdb.ver \
	    $(BUILD_OBJ)/sodb_main.o $(EXWIN_SO) $(LIBC_SO_DIN) -o $@
	@echo "[OK] exdb.so compilata: $@"

.PHONY: exdb_so
exdb_so: dirs $(EXDB_SO)

# --- verifica-testi: niente UTF-8 in cio' che va a schermo -------------------
#
# ! IL FONT DEL SERVER E' A 256 CARATTERI, UNO PER BYTE. Una stringa scritta in
# UTF-8 non viene «resa male»: esce come i suoi byte, e un trattino lungo
# diventa tre caratteri accentati. E' successo nel titolo del terminale, dove
# «Terminale — /bin/sh» si leggeva «Terminale ZCO /bin/sh» — trovato guardando
# una fotografia, non compilando.
#
# ! SI CONTROLLANO LE STRINGHE, NON I FILE. Nei commenti si scrive in italiano
# vero, con le virgolette basse e gli accenti, e cosi' dev'essere: sono per chi
# legge il codice. La regola vale solo per cio' che finisce dentro le
# virgolette, che e' cio' che finisce a schermo.
#
# ! E VALE PER LE APPLICAZIONI GRAFICHE, NON PER TUTTO IL SISTEMA. I messaggi
# che vanno sulla console di testo e sulla seriale usano «» e i trattini lunghi
# in 45 file: e' la convenzione del progetto, e la seriale la rende bene. Qui
# si guarda dove il font e' quello del server a finestre, che di caratteri ne
# ha 256 e non sa niente di UTF-8 — cioe' dove il difetto si e' visto.
.PHONY: verifica-testi
verifica-testi:
	@fuori=""; \
	for f in $$(find lib/exwin lib/exdlg lib/eximg exwin/bin \
	              -name '*.c' -o -name '*.h' 2>/dev/null); do \
	    if LC_ALL=C grep -nP '^[^*/]*"[^"]*[^\x00-\x7F][^"]*"' $$f >/dev/null 2>&1; then \
	        fuori="$$fuori $$f"; \
	    fi; \
	done; \
	if [ -n "$$fuori" ]; then \
	    echo "[ERRORE] stringhe non ASCII in cio' che va a schermo:$$fuori"; \
	    for f in $$fuori; do LC_ALL=C grep -nP '^[^*/]*"[^"]*[^\x00-\x7F][^"]*"' $$f | head -3; done; \
	    exit 1; \
	fi; \
	echo "[OK] nessuna stringa non ASCII nelle applicazioni grafiche"

# --- L'immagine con cui si prova il lettore PNG ------------------------------
#
# ! SENZA UN'IMMAGINE SUL SUPPORTO IL LETTORE NON E' PROVABILE DA DENTRO, e
# `winprova -s` e' un'opzione che non e' mai stata eseguita per mancanza di un
# file da darle. 1,6 KB sul CD contro un decodificatore che nessuno ha mai
# visto lavorare sulla macchina vera: e' un buon cambio.
#
# ! IL FILE SI GENERA, NON SI TIENE NEL REPOSITORY. Un PNG committato e' un
# blob di cui nessuno sa piu' com'e' fatto; questo lo produce tools/mkimg.py da
# una formula, che dice a chi legge sia il pattern sia quali filtri esercita —
# e accanto scrive i pixel attesi, con cui la foto si confronta byte per byte.
PROVA_IMG_GEN := tools/mkimg.py
PROVE_IMG_DIR := $(BUILD_DIR)/prove-img
PROVA_PNG     := $(PROVE_IMG_DIR)/rgb.png
PROVA_ICO     := $(PROVE_IMG_DIR)/icona.ico
PROVA_JPG     := $(PROVE_IMG_DIR)/jpg444.jpg

# ! UNA SENTINELLA PERCHE' UN COLPO SOLO PRODUCE OTTO FILE. Scrivere una regola
# per ciascuno vorrebbe dire lanciare il generatore otto volte, e con `make -j`
# significa otto processi che scrivono gli stessi file insieme.
$(PROVE_IMG_DIR)/.fatte: $(PROVA_IMG_GEN)
	@mkdir -p $(PROVE_IMG_DIR)
	@python3 $(PROVA_IMG_GEN) $(PROVE_IMG_DIR) >/dev/null
	@touch $@
	@echo "[OK] immagini di prova (PNG e ICO) in $(PROVE_IMG_DIR)"

$(PROVA_PNG) $(PROVA_ICO) $(PROVA_JPG): $(PROVE_IMG_DIR)/.fatte

# --- I due file con cui si prova il suono ------------------------------------
#
# ! SENZA UN FILE SUL SUPPORTO IL PERCORSO DEI GIOCHI NON LO ESEGUE NESSUNO.
# Il collaudo di `audio -i` prova la SCHEDA: e' il driver a generare i
# campioni, e non passa mai dal lettore RIFF ne' dall'anello riempito da un
# processo diverso da quello che lo svuota. `audio /cdrom/suono/prova.wav` fa
# esattamente cio' che fa un gioco, e senza un .wav a bordo quella strada
# resta non percorsa fino al primo utente. 44 KB su un CD da dieci megabyte.
#
# Stessa scelta di PROVA_PNG venti righe piu' su, e stesso motivo per cui i
# file si GENERANO invece di stare nel repository: la formula sta in
# tools/mksuono.py e dice cosa si sente e cosa si mette alla prova.
PROVA_SUONO_GEN := tools/mksuono.py
PROVE_SUONO_DIR := $(BUILD_DIR)/prove-suono
PROVA_WAV       := $(PROVE_SUONO_DIR)/prova.wav
PROVA_MID       := $(PROVE_SUONO_DIR)/prova.mid

$(PROVE_SUONO_DIR)/.fatte: $(PROVA_SUONO_GEN)
	@mkdir -p $(PROVE_SUONO_DIR)
	@python3 $(PROVA_SUONO_GEN) $(PROVE_SUONO_DIR) >/dev/null
	@touch $@
	@echo "[OK] file di prova del suono (WAV e MIDI) in $(PROVE_SUONO_DIR)"

$(PROVA_WAV) $(PROVA_MID): $(PROVE_SUONO_DIR)/.fatte

# --- /exwin/lib/eximg.so: i formati d'immagine che costano -------------------
#
# ! NON SI COLLEGA A NESSUNO, SI APRE QUANDO SERVE. exdlg ha uno stub perche'
# chi apre file lo sa gia' quando lo si compila; qui no: e' ex_immagine() del
# toolkit che se ne accorge davanti ai byte di un file, e apre la libreria con
# exlib_apri_fra(). Per questo non c'e' un eximg_stub.c — non ci sarebbe
# nessuno a cui darlo.
#
# ! E NON DIPENDE DA exwin.so. Un decodificatore prende byte e rende pixel: non
# sa cosa sia una finestra. Se dipendesse, non si potrebbe usarlo per leggere
# un'immagine senza avere lo schermo — per esempio in un programma che converte
# un file dalla riga di comando.
EXIMG_SRC     := lib/eximg/eximg.c
EXIMG_PNG     := lib/eximg/png.c
EXIMG_ICO     := lib/eximg/ico.c
EXIMG_JPG     := lib/eximg/jpg.c
EXIMG_GIF     := lib/eximg/gif.c
EXIMG_BMP     := lib/eximg/bmp.c
EXIMG_INFLATE := lib/eximg/inflate.c
EXIMG_WEBP    := lib/eximg/webp.c lib/eximg/vp8.c
EXIMG_HDR     := lib/eximg/eximg.h lib/eximg/eximg_interno.h lib/eximg/inflate.h \
                 lib/eximg/webp_interno.h lib/eximg/webp_tabelle.h


$(EXIMG_SO): $(EXIMG_SRC) $(EXIMG_PNG) $(EXIMG_ICO) $(EXIMG_JPG) $(EXIMG_GIF) $(EXIMG_BMP) \
             $(EXIMG_INFLATE) $(EXIMG_WEBP) \
             $(EXIMG_HDR) $(EXLIB_HDR) \
             $(LIBC_HDR) lib/eximg/eximg.ver $(LD_EXOS_SO) $(SEGNO_FLAG)
	@echo "=== Compilazione libreria condivisa /exwin/lib/eximg.so ==="
	@mkdir -p $(BUILD_EXWIN_LIB) $(BUILD_OBJ)
	$(CC) $(CFLAGS_SO) -I lib/include -I lib/eximg -c $(EXIMG_SRC) -o $(BUILD_OBJ)/soimg_main.o
	$(CC) $(CFLAGS_SO) -I lib/include -I lib/eximg -c $(EXIMG_PNG) -o $(BUILD_OBJ)/soimg_png.o
	$(CC) $(CFLAGS_SO) -I lib/include -I lib/eximg -c $(EXIMG_ICO) -o $(BUILD_OBJ)/soimg_ico.o
	$(CC) $(CFLAGS_SO) -I lib/include -I lib/eximg -c $(EXIMG_JPG) -o $(BUILD_OBJ)/soimg_jpg.o
	$(CC) $(CFLAGS_SO) -I lib/include -I lib/eximg -c $(EXIMG_GIF) -o $(BUILD_OBJ)/soimg_gif.o
	$(CC) $(CFLAGS_SO) -I lib/include -I lib/eximg -c $(EXIMG_BMP) -o $(BUILD_OBJ)/soimg_bmp.o
	$(CC) $(CFLAGS_SO) -I lib/include -I lib/eximg -c $(EXIMG_INFLATE) -o $(BUILD_OBJ)/soimg_inflate.o
	$(CC) $(CFLAGS_SO) -I lib/include -I lib/eximg -c lib/eximg/webp.c -o $(BUILD_OBJ)/soimg_webp.o
	$(CC) $(CFLAGS_SO) -I lib/include -I lib/eximg -c lib/eximg/vp8.c -o $(BUILD_OBJ)/soimg_vp8.o
	$(LD) -m $(CROSS_LD_EMU) $(LD_SO) -soname eximg.so --version-script lib/eximg/eximg.ver \
	    $(BUILD_OBJ)/soimg_main.o \
	    $(BUILD_OBJ)/soimg_png.o $(BUILD_OBJ)/soimg_ico.o \
	    $(BUILD_OBJ)/soimg_jpg.o $(BUILD_OBJ)/soimg_gif.o $(BUILD_OBJ)/soimg_bmp.o \
	    $(BUILD_OBJ)/soimg_inflate.o $(BUILD_OBJ)/soimg_webp.o $(BUILD_OBJ)/soimg_vp8.o \
	    $(LIBC_SO_DIN) -o $@
	@echo "[OK] eximg.so compilata: $@"

.PHONY: eximg_so
eximg_so: dirs $(EXIMG_SO)

# =============================================================================
# LA LIBC CONDIVISA — /lib/ld-exos.so (voce 105, 19 novembre 2026)
#
# La libc compilata -fPIC, che e' anche l'interprete (PT_INTERP) di ogni
# programma collegato senza -static: il kernel la mappa dalla sua cache degli
# oggetti condivisi (kernel/loader/condivise.c), lei si riloca e riloca il
# programma e le sue librerie. La costruisce tools/costruisci-ld.sh, la stessa
# per i porting (il sysroot) e per i programmi di questo Makefile.
#
# ! AL POSTO DI libc.so E DEI PONTI. Fino al 19 novembre 2026 i programmi di
# EX-OS si collegavano a /lib/libc.so, un ET_EXEC a indirizzo fisso con una
# tabella di nomi, attraverso quattro oggetti (i ponti generati da
# tools/genlibc.py, il risolutore, l'avvio, exlib), e i porting a ld-exos.so:
# due libc in una macchina, e due in un processo quando un porting apriva
# exwin.so. Adesso e' una.
#
# ! STA IN build/lib, cosi' finisce da sola in /lib sul CD e in /rdboot/lib
# sul dischetto (tools/mkrdboot.sh), dove prima stava libc.so.
# =============================================================================
$(LD_EXOS_SO) $(LD_EXOS_AVVIO) &: $(LIBC_SRC) $(wildcard lib/libc_*.c) $(LIBC_HDR) \
                                 tools/costruisci-ld.sh $(SEGNO_FLAG)
	@echo "=== Compilazione libc condivisa /lib/ld-exos.so ==="
	@mkdir -p $(BUILD_LIB) $(LD_EXOS_DIR)
	bash tools/costruisci-ld.sh 32 $(LD_EXOS_DIR)
	cp $(LD_EXOS_DIR)/ld-exos.so $(LD_EXOS_SO)

.PHONY: libc_so libc
libc_so: dirs $(LD_EXOS_SO)

# ! `libc` RESTA UN BERSAGLIO, e non e' cortesia verso chi lo digita: `all`
# dipende da lui. Toglierlo insieme alla regola vecchia ha fermato la
# costruzione con «Nessuna regola per generare l'obiettivo libc» — un
# messaggio che parla di make e non dice che cosa e' stato tolto.
libc: dirs $(LD_EXOS_SO)

WINPROVA_SRC := bin/winprova/winprova.c
WINPROVA_BIN := $(BUILD_BIN_CD)/winprova
WINPROVA_LD  := bin/winprova/winprova.ld

$(WINPROVA_BIN): $(WINPROVA_SRC) $(WINPROVA_LD) $(EXWIN_SO) $(EXLIB_HDR) $(EXWIN_HDR) \
                 $(WIN_PROTO) $(FONT_SRC) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/winprova ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I drivers/wserver -I drivers/kbd -c $(WINPROVA_SRC) -o $(BUILD_OBJ)/winprova_main.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_OBJ)/winprova_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/winprova_start.o $(BUILD_OBJ)/winprova_main.o \
	    $(EXWIN_SO) \
	    $(LIBC_DIN) -o $@
	@echo "[OK] winprova compilato: $@"

.PHONY: winprova
winprova: dirs $(WINPROVA_BIN)

# =============================================================================
# /exwin — LE APPLICAZIONI GRAFICHE, SEPARATE DA QUELLE DA SHELL
#
# ! NON STANNO IN /bin, ED E' UNA DECISIONE. I programmi di /bin si lanciano da
# una shell e parlano con un terminale; questi vogliono il server a finestre, e
# lanciati da una shell senza server non fanno niente. Mescolarli vorrebbe dire
# un `ls /bin` in cui meta' dei nomi non si puo' usare li' dove si sta
# guardando. E' la stessa ragione per cui i driver stanno in /dev.
#
#   /exwin/bin    le applicazioni
#   /exwin/lib    l'elenco delle applicazioni, e cio' che condividono
#   /exwin/dev    i pezzi grafici che vogliono il varco dei driver
# =============================================================================
EXWIN_APPLIST := exwin/lib/applicazioni.cfg
# Con che cosa si apre un file, per estensione: lo legge il file manager
# (@IMMAGINI). Si copia accanto all'elenco delle applicazioni.
EXWIN_TIPI    := exwin/lib/tipi.txt
# (voce 145) the icon of every type, read by exwin.so (ex_file_icon); the
# icons themselves are in exwin/icon/tipi (tools/tipi-icone.py)
EXWIN_TIPI    += exwin/lib/tipi-icone.txt

# ! LE ICONE SONO DATI, E L'ISO DEVE DIPENDERNE. Il comando che le copia c'era
# gia'; la dipendenza no, e la differenza si vede il giorno che si cambia
# SOLTANTO un'icona: make non ha niente da rifare, l'immagine resta quella di
# prima e si guarda il codice per capire perche' la modifica «non si vede». E'
# lo stesso difetto trovato oggi nelle dipendenze di browser verso exdlg.
#
# ! CON wildcard, NON CON UN ELENCO: le icone le aggiunge chi le disegna, e un
# elenco scritto qui sarebbe un elenco da aggiornare a ogni file nuovo.
EXWIN_ICONE := $(wildcard exwin/icon/*/*)
# I suoni di ExWin (8 ottobre 2026): l'intro dell'avvio, in WAV e in MP3.
# Vanno sull'ISO sotto /exwin/sound, come le icone.
EXWIN_SUONI := $(wildcard exwin/sound/*)

PM_SRC := exwin/bin/pm/pm.c
PM_BIN := $(BUILD_EXWIN_BIN)/pm
PM_LD  := exwin/bin/pm/pm.ld

$(PM_BIN): $(EXINFO_SRC) $(EXINFO_HDR) $(EXUSER_SRC) $(PM_SRC) drivers/accel/video_proto.h $(PM_LD) $(EXWIN_SO) $(EXDLG_SO) $(EXSUONO_STUB) $(EXSUONO_HDR) $(EXLIB_HDR) \
           $(EXWIN_HDR) $(WIN_PROTO) drivers/net/wifid_proto.h drivers/net/wifi_proto.h \
           $(FONT_SRC) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /exwin/bin/pm ==="
	@mkdir -p $(BUILD_EXWIN_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/exdlg -I lib/exinfo -I lib/exsuono -I lib/exuser -I drivers/wserver -I drivers/kbd -I drivers/net -I drivers/accel -c $(PM_SRC) -o $(BUILD_OBJ)/pm_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exuser -I drivers/kbd -c $(EXUSER_SRC) -o $(BUILD_OBJ)/pm_user.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exinfo -c $(EXINFO_SRC) -o $(BUILD_OBJ)/pm_info.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exsuono -c $(EXSUONO_STUB) -o $(BUILD_OBJ)/pm_suono.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_OBJ)/pm_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/pm_start.o $(BUILD_OBJ)/pm_main.o \
	    $(EXWIN_SO) $(EXDLG_SO) \
	    $(BUILD_OBJ)/pm_info.o $(BUILD_OBJ)/pm_suono.o $(BUILD_OBJ)/pm_user.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] pm compilato: $@"

.PHONY: pm
pm: dirs $(PM_BIN)

# --- /bin/exwin: accende la grafica -----------------------------------------
#
# ! STA IN /bin E NON IN /exwin/bin. Lo si digita da una shell, PRIMA che la
# grafica esista: metterlo insieme alle applicazioni grafiche vorrebbe dire
# cercarlo dove si arriva solo dopo averlo eseguito.
EXWINCMD_SRC := bin/exwin/exwin.c
EXWINCMD_BIN := $(BUILD_BIN_CD)/exwin
EXWINCMD_LD  := bin/exwin/exwin.ld

$(EXWINCMD_BIN): $(EXWINCMD_SRC) $(EXWINCMD_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/exwin ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(EXWINCMD_SRC) -o $(BUILD_OBJ)/exwincmd_main.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_OBJ)/exwincmd_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/exwincmd_start.o $(BUILD_OBJ)/exwincmd_main.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] exwin compilato: $@"

.PHONY: exwincmd
exwincmd: dirs $(EXWINCMD_BIN)


# --- /exwin/bin/filemgr: la prima applicazione grafica ----------------------
FILEMGR_SRC := exwin/bin/filemgr/filemgr.c
FILEMGR_BIN := $(BUILD_EXWIN_BIN)/filemgr
FILEMGR_LD  := exwin/bin/filemgr/filemgr.ld

$(FILEMGR_BIN): $(EXINFO_SRC) $(EXINFO_HDR) $(FILEMGR_SRC) $(FILEMGR_LD) $(EXWIN_SO) $(EXLIB_HDR) $(EXWIN_HDR) \
                $(EXDLG_SO) $(EXDLG_HDR) \
                $(WIN_PROTO) $(FONT_SRC) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /exwin/bin/filemgr ==="
	@mkdir -p $(BUILD_EXWIN_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/exdlg -I lib/exinfo -I drivers/wserver -I drivers/kbd -c $(FILEMGR_SRC) -o $(BUILD_OBJ)/filemgr_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exinfo -c $(EXINFO_SRC) -o $(BUILD_OBJ)/filemgr_info.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_OBJ)/filemgr_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/filemgr_start.o $(BUILD_OBJ)/filemgr_main.o \
	    $(EXWIN_SO) \
	    $(EXDLG_SO) $(BUILD_OBJ)/filemgr_info.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] filemgr compilato: $@"

.PHONY: filemgr
filemgr: dirs $(FILEMGR_BIN)

# --- /exwin/bin/exeditor: l'editor di testo grafico (era /exwin/bin/edit fino al 30 settembre 2026)---------------------------
# --- /exwin/bin/archivi: l'archiviatore grafico ------------------------------
#
# ! E' LA META' DI ExWin DI @ZIP, e non contiene una riga di formato ZIP: il
# formato sta in exzip.so, la stessa libreria che usa /bin/zip. Scritto al
# contrario, il secondo programma riscriverebbe il formato e da quel giorno i
# due non sarebbero piu' d'accordo su cosa sia un archivio.
#
# ! COLLEGA TRE STUB: exwin per le finestre, exdlg per i dialoghi (fra cui
# ex_dlg_percorso, che porta dentro «Nuova cartella») ed exzip per gli archivi.
# Sono tre librerie condivise e nessuna copia: e' tutto il punto del
# meccanismo.
# ! E UNA COPIA SI', DAL 27 SETTEMBRE 2026: lib/extar (tar e tar.gz) con
# inflate.c e deflate.c, compilati dentro come in /bin/tar — che deve restare
# statico per stare sul dischetto. Vedi lib/extar/extar.h (@ARCHIVI-TAR).
ARCHIVI_SRC := exwin/bin/archivi/archivi.c
ARCHIVI_BIN := $(BUILD_EXWIN_BIN)/archivi
ARCHIVI_LD  := exwin/bin/archivi/archivi.ld

$(ARCHIVI_BIN): $(EXINFO_SRC) $(EXINFO_HDR) $(ARCHIVI_SRC) $(ARCHIVI_LD) \
             $(EXWIN_SO) $(EXLIB_HDR) $(EXWIN_HDR) \
             $(EXDLG_SO) $(EXDLG_HDR) $(EXZIP_SO) $(EXZIP_HDR) $(EXZIP_SO) \
             lib/extar/extar.c lib/extar/extar.h lib/eximg/inflate.c lib/exzip/deflate.c \
             $(WIN_PROTO) $(FONT_SRC) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /exwin/bin/archivi ==="
	@mkdir -p $(BUILD_EXWIN_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/exdlg -I lib/exzip -I lib/extar -I lib/exinfo -I drivers/wserver -I drivers/kbd -c $(ARCHIVI_SRC) -o $(BUILD_OBJ)/archivi_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/eximg -I lib/exzip -I lib/extar -c lib/extar/extar.c -o $(BUILD_OBJ)/archivi_extar.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/eximg -c lib/eximg/inflate.c -o $(BUILD_OBJ)/archivi_inflate.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exzip -c lib/exzip/deflate.c -o $(BUILD_OBJ)/archivi_deflate.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exinfo -c $(EXINFO_SRC) -o $(BUILD_OBJ)/archivi_info.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_OBJ)/archivi_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/archivi_start.o $(BUILD_OBJ)/archivi_main.o \
	    $(EXWIN_SO) $(EXDLG_SO) \
	    $(EXZIP_SO) $(BUILD_OBJ)/archivi_info.o \
	    $(BUILD_OBJ)/archivi_extar.o $(BUILD_OBJ)/archivi_inflate.o $(BUILD_OBJ)/archivi_deflate.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] archivi compilato: $@"

.PHONY: archivi
archivi: dirs $(ARCHIVI_BIN)

# --- /exwin/bin/calctor: la calcolatrice (@CALCTOR, 27 settembre 2026) -----
#
# Due stub (exwin, exdlg) e due pezzi compilati dentro: exinfo e lib/exmat,
# le funzioni di math.h con l'x87 — la libc non ha sin ne' log.
CALCTOR_SRC := exwin/bin/calctor/calctor.c
CALCTOR_BIN := $(BUILD_EXWIN_BIN)/calctor
CALCTOR_LD  := exwin/bin/calctor/calctor.ld

$(CALCTOR_BIN): $(EXINFO_SRC) $(EXINFO_HDR) $(CALCTOR_SRC) $(CALCTOR_LD) lib/exmat/exmat.c \
             $(EXWIN_SO) $(EXLIB_HDR) $(EXWIN_HDR) $(EXDLG_SO) $(EXDLG_HDR) \
             $(WIN_PROTO) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /exwin/bin/calctor ==="
	@mkdir -p $(BUILD_EXWIN_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/exdlg -I lib/exinfo -I drivers/wserver -I drivers/kbd -c $(CALCTOR_SRC) -o $(BUILD_OBJ)/calctor_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -c lib/exmat/exmat.c -o $(BUILD_OBJ)/calctor_mat.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exinfo -c $(EXINFO_SRC) -o $(BUILD_OBJ)/calctor_info.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_OBJ)/calctor_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/calctor_start.o $(BUILD_OBJ)/calctor_main.o $(BUILD_OBJ)/calctor_mat.o \
	    $(EXWIN_SO) $(EXDLG_SO) $(BUILD_OBJ)/calctor_info.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] calctor compilato: $@"

.PHONY: calctor
calctor: dirs $(CALCTOR_BIN)

# --- /exwin/bin/pennello: il programma di disegno (@PAINT, 28 settembre 2026) --
#
# Due stub (exwin, exdlg) e tre pezzi compilati dentro: exinfo, i codificatori
# BMP e PNG (lib/eximg/scrivi.c) e il DEFLATE che serve al PNG. Per LEGGERE le
# immagini apre eximg.so quando serve, come il toolkit: non ci si collega.
PENNELLO_SRC := exwin/bin/pennello/pennello.c
PENNELLO_BIN := $(BUILD_EXWIN_BIN)/pennello
PENNELLO_LD  := exwin/bin/pennello/pennello.ld

$(PENNELLO_BIN): $(EXINFO_SRC) $(EXINFO_HDR) $(PENNELLO_SRC) $(PENNELLO_LD) \
             lib/eximg/scrivi.c lib/eximg/scrivi.h lib/eximg/eximg.h lib/exzip/deflate.c lib/exzip/deflate.h \
             $(EXWIN_SO) $(EXLIB_HDR) $(EXWIN_HDR) $(EXDLG_SO) $(EXDLG_HDR) \
             $(WIN_PROTO) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /exwin/bin/pennello ==="
	@mkdir -p $(BUILD_EXWIN_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/exdlg -I lib/exinfo -I lib/eximg -I drivers/wserver -I drivers/kbd -c $(PENNELLO_SRC) -o $(BUILD_OBJ)/pennello_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/eximg -I lib/exzip -c lib/eximg/scrivi.c -o $(BUILD_OBJ)/pennello_scrivi.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exzip -c lib/exzip/deflate.c -o $(BUILD_OBJ)/pennello_deflate.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exinfo -c $(EXINFO_SRC) -o $(BUILD_OBJ)/pennello_info.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_OBJ)/pennello_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/pennello_start.o $(BUILD_OBJ)/pennello_main.o \
	    $(BUILD_OBJ)/pennello_scrivi.o $(BUILD_OBJ)/pennello_deflate.o \
	    $(EXWIN_SO) $(EXDLG_SO) $(BUILD_OBJ)/pennello_info.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] pennello compilato: $@"

.PHONY: pennello
pennello: dirs $(PENNELLO_BIN)

# --- /exwin/bin/immagini: il visualizzatore di immagini (@IMMAGINI, 28 settembre 2026)
#
# Due stub (exwin, exdlg) ed exinfo compilato dentro. Le immagini le legge
# eximg.so, aperta quando serve come fa il toolkit.
IMMAGINI_SRC := exwin/bin/immagini/immagini.c
IMMAGINI_BIN := $(BUILD_EXWIN_BIN)/immagini
IMMAGINI_LD  := exwin/bin/immagini/immagini.ld

$(IMMAGINI_BIN): $(EXINFO_SRC) $(EXINFO_HDR) $(IMMAGINI_SRC) $(IMMAGINI_LD) lib/eximg/eximg.h \
             $(EXWIN_SO) $(EXLIB_HDR) $(EXWIN_HDR) $(EXDLG_SO) $(EXDLG_HDR) \
             $(WIN_PROTO) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /exwin/bin/immagini ==="
	@mkdir -p $(BUILD_EXWIN_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/exdlg -I lib/exinfo -I lib/eximg -I drivers/wserver -I drivers/kbd -c $(IMMAGINI_SRC) -o $(BUILD_OBJ)/immagini_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exinfo -c $(EXINFO_SRC) -o $(BUILD_OBJ)/immagini_info.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_OBJ)/immagini_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/immagini_start.o $(BUILD_OBJ)/immagini_main.o \
	    $(EXWIN_SO) $(EXDLG_SO) $(BUILD_OBJ)/immagini_info.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] immagini compilato: $@"

.PHONY: immagini
immagini: dirs $(IMMAGINI_BIN)

# --- /exwin/bin/explayer: il lettore audio (9 ottobre 2026) --- vedi exsuono (@EXPLAYER, 28 settembre 2026)
#
# Due stub (exwin, exdlg) ed exinfo compilato dentro. Le explayer le legge
# eximg.so, aperta quando serve come fa il toolkit.
EXPLAYER_SRC := exwin/bin/explayer/explayer.c
EXPLAYER_BIN := $(BUILD_EXWIN_BIN)/explayer
EXPLAYER_LD  := exwin/bin/explayer/explayer.ld

$(EXPLAYER_BIN): $(EXINFO_SRC) $(EXINFO_HDR) $(EXPLAYER_SRC) $(EXPLAYER_LD) $(EXSUONO_STUB) $(EXSUONO_HDR) $(EXSUONO_SO) \
             $(EXWIN_SO) $(EXLIB_HDR) $(EXWIN_HDR) $(EXDLG_SO) $(EXDLG_HDR) \
             $(WIN_PROTO) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /exwin/bin/explayer ==="
	@mkdir -p $(BUILD_EXWIN_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/exdlg -I lib/exinfo -I lib/exsuono -I drivers/wserver -I drivers/kbd -c $(EXPLAYER_SRC) -o $(BUILD_OBJ)/explayer_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exinfo -c $(EXINFO_SRC) -o $(BUILD_OBJ)/explayer_info.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exsuono -c $(EXSUONO_STUB) -o $(BUILD_OBJ)/explayer_suono.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_OBJ)/explayer_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/explayer_start.o $(BUILD_OBJ)/explayer_main.o \
	    $(EXWIN_SO) $(EXDLG_SO) $(BUILD_OBJ)/explayer_info.o $(BUILD_OBJ)/explayer_suono.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] explayer compilato: $@"

.PHONY: explayer
explayer: dirs $(EXPLAYER_BIN)

# --- /exwin/bin/exvolume: il pannello dei volumi (10 ottobre 2026) ---
#
# Lo apre l'icona accanto all'orologio; `exvolume -applica` rimette i volumi
# salvati, e lo lancia la scrivania. Due stub: exwin ed exsuono.
EXVOLUME_SRC := exwin/bin/exvolume/exvolume.c
EXVOLUME_BIN := $(BUILD_EXWIN_BIN)/exvolume
EXVOLUME_LD  := exwin/bin/exvolume/exvolume.ld

$(EXVOLUME_BIN): $(EXVOLUME_SRC) $(EXVOLUME_LD) $(EXSUONO_STUB) $(EXSUONO_HDR) $(EXSUONO_SO) \
             $(EXWIN_SO) $(EXLIB_HDR) $(EXWIN_HDR) \
             $(WIN_PROTO) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /exwin/bin/exvolume ==="
	@mkdir -p $(BUILD_EXWIN_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/exsuono -I drivers/wserver -I drivers/kbd -c $(EXVOLUME_SRC) -o $(BUILD_OBJ)/exvolume_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exsuono -c $(EXSUONO_STUB) -o $(BUILD_OBJ)/exvolume_suono.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_OBJ)/exvolume_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/exvolume_start.o $(BUILD_OBJ)/exvolume_main.o \
	    $(EXWIN_SO) $(BUILD_OBJ)/exvolume_suono.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] exvolume compilato: $@"

.PHONY: exvolume
exvolume: dirs $(EXVOLUME_BIN)

# --- /exwin/bin/risorse: Gestione risorse (voce 143, 6 December 2026) ---------
# Processes, graphs of CPU/RAM/swap/disk/network/GPU, users; Avvio >
# Strumenti, and the taskbar clock's menu (risorse -prestazioni).
RISORSE_SRC := exwin/bin/risorse/risorse.c
RISORSE_BIN := $(BUILD_EXWIN_BIN)/risorse
RISORSE_LD  := exwin/bin/risorse/risorse.ld

$(RISORSE_BIN): $(RISORSE_SRC) $(RISORSE_LD) $(EXWIN_SO) $(EXLIB_HDR) $(EXWIN_HDR) \
             drivers/net/ip_proto.h drivers/accel/accel_proto.h \
             $(WIN_PROTO) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /exwin/bin/risorse ==="
	@mkdir -p $(BUILD_EXWIN_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I drivers/wserver -I drivers/kbd -I drivers/net -I drivers/accel -c $(RISORSE_SRC) -o $(BUILD_OBJ)/risorse_main.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_OBJ)/risorse_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/risorse_start.o $(BUILD_OBJ)/risorse_main.o \
	    $(EXWIN_SO) $(LIBC_DIN) -o $@
	@echo "[OK] risorse compilato: $@"

.PHONY: risorse
risorse: dirs $(RISORSE_BIN)

# --- /exwin/bin/exirc: the IRC client (voce 166, 9 December 2026) ---------------
# mIRC's way for ExWin: servers, channels, private windows, colours, nick
# list, DCC. TLS with lib/extls compiled in, as telnet and netupdate.
EXIRC_SRC := exwin/bin/exirc/exirc.c exwin/bin/exirc/vista.c exwin/bin/exirc/rete.c \
             exwin/bin/exirc/irc.c exwin/bin/exirc/comandi.c exwin/bin/exirc/config.c \
             exwin/bin/exirc/dialoghi.c exwin/bin/exirc/dcc.c
EXIRC_HDR := exwin/bin/exirc/exirc.h
EXIRC_BIN := $(BUILD_EXWIN_BIN)/exirc

$(EXIRC_BIN): $(EXIRC_SRC) $(EXIRC_HDR) $(EXTLS_CLIENT) $(EXWIN_SO) $(EXDLG_SO) $(EXLIB_HDR) $(EXWIN_HDR) \
             $(EXDLG_HDR) $(WIN_PROTO) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /exwin/bin/exirc ==="
	@mkdir -p $(BUILD_EXWIN_BIN) $(BUILD_OBJ)
	@for f in $(EXIRC_SRC); do \
	    $(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/exdlg -I drivers/wserver -I drivers/kbd $(EXTLS_INC) -c $$f \
	        -o $(BUILD_OBJ)/exirc_$$(basename $$f .c).o || exit 1; \
	done
	@for f in $(EXTLS_CLIENT); do \
	    $(CC) $(CFLAGS_USER) -I lib/include $(EXTLS_INC) -c $$f \
	        -o $(BUILD_OBJ)/exirc_tls_$$(basename $$f .c).o || exit 1; \
	done
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_OBJ)/exirc_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/exirc_start.o \
	    $(foreach f,$(EXIRC_SRC),$(BUILD_OBJ)/exirc_$(basename $(notdir $(f))).o) \
	    $(foreach f,$(EXTLS_CLIENT),$(BUILD_OBJ)/exirc_tls_$(basename $(notdir $(f))).o) \
	    $(EXWIN_SO) $(EXDLG_SO) $(LIBC_DIN) -o $@
	@echo "[OK] exirc compilato: $@"

.PHONY: exirc
exirc: dirs $(EXIRC_BIN)

# --- /exwin/bin/exwifi: the WiFi panel (@WIFI, 2026-10-14) ---------------------
# Opened by the WiFi icon of the bar, like exvolume.
EXWIFI_SRC := exwin/bin/exwifi/exwifi.c
EXWIFI_BIN := $(BUILD_EXWIN_BIN)/exwifi

$(EXWIFI_BIN): $(EXWIFI_SRC) lib/programma.ld $(WIFI_PROTO) $(WIFI_LIB) \
             $(EXWIN_SO) $(EXLIB_HDR) $(EXWIN_HDR) \
             $(WIN_PROTO) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /exwin/bin/exwifi ==="
	@mkdir -p $(BUILD_EXWIN_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I drivers/wserver -I drivers/kbd -I drivers/net -c $(EXWIFI_SRC) -o $(BUILD_OBJ)/exwifi_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -c $(WIFI_LIB) -o $(BUILD_OBJ)/exwifi_nomi.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_OBJ)/exwifi_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/exwifi_start.o $(BUILD_OBJ)/exwifi_main.o $(BUILD_OBJ)/exwifi_nomi.o \
	    $(EXWIN_SO) $(LIBC_DIN) -o $@
	@echo "[OK] exwifi compilato: $@"

.PHONY: exwifi
exwifi: dirs $(EXWIFI_BIN)

# --- /exwin/bin/expackage: applications from the repository (3 November 2026) --
# The graphical face of netupdate -install / -remove: it runs /bin/netupdate,
# so nothing of the catalogue is compiled in. exinfo inside, exwin and exdlg
# through their stubs.
EXPACKAGE_SRC := exwin/bin/expackage/expackage.c
EXPACKAGE_BIN := $(BUILD_EXWIN_BIN)/expackage
EXPACKAGE_LD  := exwin/bin/expackage/expackage.ld

$(EXPACKAGE_BIN): $(EXINFO_SRC) $(EXINFO_HDR) $(EXPACKAGE_SRC) $(EXPACKAGE_LD) \
             $(EXWIN_SO) $(EXLIB_HDR) $(EXWIN_HDR) $(EXDLG_SO) $(EXDLG_HDR) \
             $(WIN_PROTO) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /exwin/bin/expackage ==="
	@mkdir -p $(BUILD_EXWIN_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/exdlg -I lib/exinfo -I drivers/wserver -I drivers/kbd -c $(EXPACKAGE_SRC) -o $(BUILD_OBJ)/expackage_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exinfo -c $(EXINFO_SRC) -o $(BUILD_OBJ)/expackage_info.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_OBJ)/expackage_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/expackage_start.o $(BUILD_OBJ)/expackage_main.o \
	    $(EXWIN_SO) $(EXDLG_SO) $(BUILD_OBJ)/expackage_info.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] expackage compilato: $@"

.PHONY: expackage
expackage: dirs $(EXPACKAGE_BIN)

# --- exilla: il lanciatore di Exilla, Firefox per EX-OS -----------------------
#
# ! NON VA IN /exwin/bin E NON VA SUL CD. Exilla e' un pacchetto del
# repository (netupdate -install:exilla) e sta tutta in /exwin/app/exilla:
# il lanciatore si costruisce in build/exilla, da dove tools/mknetinst.sh lo
# prende insieme al navigatore e alle icone. Due stub: exwin ed exdlg.
EXILLA_SRC := exwin/bin/exilla/exilla.c
EXILLA_BIN := $(BUILD_DIR)/exilla/exilla
EXILLA_LD  := exwin/bin/exilla/exilla.ld

$(EXILLA_BIN): $(EXILLA_SRC) $(EXILLA_LD) $(EXWIN_SO) $(EXLIB_HDR) $(EXWIN_HDR) \
             $(EXDLG_SO) $(EXDLG_HDR) $(WIN_PROTO) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione exilla (lanciatore, per il pacchetto) ==="
	@mkdir -p $(dir $(EXILLA_BIN)) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/exdlg -I drivers/wserver -I drivers/kbd -c $(EXILLA_SRC) -o $(BUILD_OBJ)/exilla_main.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_OBJ)/exilla_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/exilla_start.o $(BUILD_OBJ)/exilla_main.o \
	    $(EXWIN_SO) $(EXDLG_SO) \
	    $(LIBC_DIN) -o $@
	@echo "[OK] exilla compilato: $@"

.PHONY: exilla
exilla: dirs $(EXILLA_BIN)

# --- exbird: il lanciatore di Exbird, la posta (Thunderbird per EX-OS) -------
# Like exilla: package exbird (/exwin/app/exbird), never on the system CD.
EXBIRD_SRC := exwin/bin/exbird/exbird.c
EXBIRD_BIN := $(BUILD_DIR)/exbird/exbird
EXBIRD_LD  := exwin/bin/exbird/exbird.ld

$(EXBIRD_BIN): $(EXBIRD_SRC) $(EXBIRD_LD) $(EXWIN_SO) $(EXLIB_HDR) $(EXWIN_HDR) \
             $(EXDLG_SO) $(EXDLG_HDR) $(WIN_PROTO) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione exbird (lanciatore, per il pacchetto) ==="
	@mkdir -p $(dir $(EXBIRD_BIN)) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/exdlg -I drivers/wserver -I drivers/kbd -c $(EXBIRD_SRC) -o $(BUILD_OBJ)/exbird_main.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_OBJ)/exbird_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/exbird_start.o $(BUILD_OBJ)/exbird_main.o \
	    $(EXWIN_SO) $(EXDLG_SO) \
	    $(LIBC_DIN) -o $@
	@echo "[OK] exbird compilato: $@"

.PHONY: exbird
exbird: dirs $(EXBIRD_BIN)

# --- exoffice: il lanciatore di ExOffice (LibreOffice per EX-OS) -------------
# Like exbird: package exoffice (/exwin/app/exoffice), never on the system CD.
# Also writer, calc, impress, draw, base and math: copies of it, the
# component taken from the name (the Ufficio entries of the menu).
EXOFFICE_SRC := exwin/bin/exoffice/exoffice.c
EXOFFICE_BIN := $(BUILD_DIR)/exoffice/exoffice
EXOFFICE_LD  := exwin/bin/exoffice/exoffice.ld

$(EXOFFICE_BIN): $(EXOFFICE_SRC) $(EXOFFICE_LD) $(EXWIN_SO) $(EXLIB_HDR) $(EXWIN_HDR) \
             $(EXDLG_SO) $(EXDLG_HDR) $(WIN_PROTO) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione exoffice (lanciatore, per il pacchetto) ==="
	@mkdir -p $(dir $(EXOFFICE_BIN)) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/exdlg -I drivers/wserver -I drivers/kbd -c $(EXOFFICE_SRC) -o $(BUILD_OBJ)/exoffice_main.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_OBJ)/exoffice_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/exoffice_start.o $(BUILD_OBJ)/exoffice_main.o \
	    $(EXWIN_SO) $(EXDLG_SO) \
	    $(LIBC_DIN) -o $@
	@echo "[OK] exoffice compilato: $@"

.PHONY: exoffice
exoffice: dirs $(EXOFFICE_BIN)

# --- vlcapri: VLC dalla scrivania (voce 79) -----------------------------------
#
# ! COME exilla, NON VA SUL CD DEL SISTEMA: e' del pacchetto vlc. La voce del
# menu (Multimedia/VLC) avvia questo, che fa scegliere il file e lancia
# vlc -I dummy --play-and-exit. tools/librerie-exos/su-cd.sh lo mette in
# /exos/bin del CD degli strumenti quando VLC e' costruito.
VLCAPRI_SRC := exwin/bin/vlcapri/vlcapri.c
VLCAPRI_BIN := $(BUILD_DIR)/vlcapri/vlcapri
VLCAPRI_LD  := exwin/bin/vlcapri/vlcapri.ld

$(VLCAPRI_BIN): $(VLCAPRI_SRC) $(VLCAPRI_LD) $(EXWIN_SO) $(EXLIB_HDR) $(EXWIN_HDR) \
             $(EXDLG_SO) $(EXDLG_HDR) $(WIN_PROTO) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione vlcapri (lanciatore, per il pacchetto vlc) ==="
	@mkdir -p $(dir $(VLCAPRI_BIN)) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/exdlg -I drivers/wserver -I drivers/kbd -c $(VLCAPRI_SRC) -o $(BUILD_OBJ)/vlcapri_main.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_OBJ)/vlcapri_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/vlcapri_start.o $(BUILD_OBJ)/vlcapri_main.o \
	    $(EXWIN_SO) $(EXDLG_SO) \
	    $(LIBC_DIN) -o $@
	@echo "[OK] vlcapri compilato: $@"

.PHONY: vlcapri
vlcapri: dirs $(VLCAPRI_BIN)

# --- /exwin/bin/scegli: the file dialog for Firefox (voce 118) ---------------
# Firefox's file picker (widget/exos) starts it and reads the path chosen on
# its stdout: a process of its own, because exwin.so inside Firefox would
# share Firefox's mailbox. See the top of the source.
SCEGLI_SRC := exwin/bin/scegli/scegli.c
SCEGLI_BIN := $(BUILD_EXWIN_BIN)/scegli
SCEGLI_LD  := exwin/bin/scegli/scegli.ld

$(SCEGLI_BIN): $(SCEGLI_SRC) $(SCEGLI_LD) $(EXWIN_SO) $(EXLIB_HDR) $(EXWIN_HDR) \
             $(EXDLG_SO) $(EXDLG_HDR) $(WIN_PROTO) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /exwin/bin/scegli ==="
	@mkdir -p $(BUILD_EXWIN_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/exdlg -I drivers/wserver -I drivers/kbd -c $(SCEGLI_SRC) -o $(BUILD_OBJ)/scegli_main.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_OBJ)/scegli_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/scegli_start.o $(BUILD_OBJ)/scegli_main.o \
	    $(EXWIN_SO) $(EXDLG_SO) \
	    $(LIBC_DIN) -o $@
	@echo "[OK] scegli compilato: $@"

.PHONY: scegli
scegli: dirs $(SCEGLI_BIN)

# --- /exwin/bin/salvaschermo: the screen savers (voce 116) -------------------
# pm starts it after the minutes of Impostazioni > Scrivania without keys or
# mouse; it ends by itself at the first one. See the top of the source.
SALVASCH_SRC := exwin/bin/salvaschermo/salvaschermo.c
SALVASCH_BIN := $(BUILD_EXWIN_BIN)/salvaschermo
SALVASCH_LD  := exwin/bin/salvaschermo/salvaschermo.ld

$(SALVASCH_BIN): $(SALVASCH_SRC) $(SALVASCH_LD) $(EXWIN_SO) $(EXLIB_HDR) $(EXWIN_HDR) \
             $(WIN_PROTO) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /exwin/bin/salvaschermo ==="
	@mkdir -p $(BUILD_EXWIN_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I drivers/wserver -I drivers/kbd -c $(SALVASCH_SRC) -o $(BUILD_OBJ)/salvaschermo_main.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_OBJ)/salvaschermo_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/salvaschermo_start.o $(BUILD_OBJ)/salvaschermo_main.o \
	    $(EXWIN_SO) $(LIBC_DIN) -o $@
	@echo "[OK] salvaschermo compilato: $@"

.PHONY: salvaschermo
salvaschermo: dirs $(SALVASCH_BIN)

# --- /exwin/bin/exklondike, exspider, exmajong, exgo: i giochi (@GIOCHI, 3 ottobre 2026)
#
# Quattro programmi con la stessa forma, e quindi una regola sola. Dentro
# ciascuno: lib/exgioco (la tela, le carte, il caso, il profilo), exinfo e i
# due stub. Il linker script e' uno per tutti: sono programmi normali.
GIOCHI      := exklondike exspider excell exmajong exgo
GIOCHI_BIN  := $(addprefix $(BUILD_EXWIN_BIN)/,$(GIOCHI))
GIOCO_LIB   := lib/exgioco/tela.c lib/exgioco/carte.c lib/exgioco/festa.c lib/exgioco/exgioco.h
GIOCO_LD    := lib/exgioco/gioco.ld

define GIOCO_REGOLA
$(BUILD_EXWIN_BIN)/$(1): exwin/bin/$(1)/$(1).c $(GIOCO_LIB) $(GIOCO_LD) $(EXINFO_SRC) $(EXINFO_HDR) \
             $(EXWIN_SO) $(EXLIB_HDR) $(EXWIN_HDR) $(EXDLG_SO) $(EXDLG_HDR) \
             $(WIN_PROTO) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /exwin/bin/$(1) ==="
	@mkdir -p $(BUILD_EXWIN_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/exdlg -I lib/exinfo -I lib/exgioco -I drivers/wserver -I drivers/kbd -c exwin/bin/$(1)/$(1).c -o $(BUILD_OBJ)/$(1)_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/exgioco -I drivers/wserver -I drivers/kbd -c lib/exgioco/tela.c -o $(BUILD_OBJ)/$(1)_tela.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/exgioco -I drivers/wserver -I drivers/kbd -c lib/exgioco/carte.c -o $(BUILD_OBJ)/$(1)_carte.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/exgioco -I drivers/wserver -I drivers/kbd -c lib/exgioco/festa.c -o $(BUILD_OBJ)/$(1)_festa.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exinfo -c $(EXINFO_SRC) -o $(BUILD_OBJ)/$(1)_info.o
	$(CC) -m32 -c $(LIBC_START) -o $(BUILD_OBJ)/$(1)_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/$(1)_start.o $(BUILD_OBJ)/$(1)_main.o \
	    $(BUILD_OBJ)/$(1)_tela.o $(BUILD_OBJ)/$(1)_carte.o $(BUILD_OBJ)/$(1)_festa.o \
	    $(EXWIN_SO) $(EXDLG_SO) $(BUILD_OBJ)/$(1)_info.o \
	    $(LIBC_DIN) -o $$@
	@echo "[OK] $(1) compilato: $$@"

.PHONY: $(1)
$(1): dirs $(BUILD_EXWIN_BIN)/$(1)
endef
$(foreach g,$(GIOCHI),$(eval $(call GIOCO_REGOLA,$(g))))

EDIT_SRC := exwin/bin/exeditor/exeditor.c
EDIT_BIN := $(BUILD_EXWIN_BIN)/exeditor
EDIT_LD  := exwin/bin/exeditor/exeditor.ld
# The RTF mode (@RTF, 30 September 2026): the model and the view, linked in
# for now; they become a shared library when a second program wants them.
EXRTF_SRC := lib/exrtf/rtf.c lib/exrtf/vista.c lib/exrtf/doc95.c
EXRTF_HDR := lib/exrtf/exrtf.h lib/exrtf/exrtf_vista.h

$(EDIT_BIN): $(EXINFO_SRC) $(EXINFO_HDR) $(EDIT_SRC) $(EDIT_LD) $(EXWIN_SO) $(EXLIB_HDR) $(EXWIN_HDR) \
             $(EXDLG_SO) $(EXDLG_HDR) $(EXRTF_SRC) $(EXRTF_HDR) $(EXCODICE_SO) $(EXCODICE_HDR) \
             $(WIN_PROTO) $(FONT_SRC) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /exwin/bin/exeditor ==="
	@mkdir -p $(BUILD_EXWIN_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/exdlg -I lib/exinfo -I lib/exrtf -I lib/excodice -I drivers/wserver -I drivers/kbd -c $(EDIT_SRC) -o $(BUILD_OBJ)/edit_main.o
	$(CC) $(CFLAGS_USER) -I lib/exrtf -c lib/exrtf/rtf.c -o $(BUILD_OBJ)/edit_rtf.o
	$(CC) $(CFLAGS_USER) -I lib/exrtf -I lib/exwin -I drivers/kbd -c lib/exrtf/vista.c -o $(BUILD_OBJ)/edit_vista.o
	$(CC) $(CFLAGS_USER) -I lib/exrtf -c lib/exrtf/doc95.c -o $(BUILD_OBJ)/edit_doc95.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exinfo -c $(EXINFO_SRC) -o $(BUILD_OBJ)/edit_info.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_OBJ)/edit_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/edit_start.o $(BUILD_OBJ)/edit_main.o \
	    $(BUILD_OBJ)/edit_rtf.o $(BUILD_OBJ)/edit_vista.o $(BUILD_OBJ)/edit_doc95.o \
	    $(EXWIN_SO) \
	    $(EXDLG_SO) $(EXCODICE_SO) $(BUILD_OBJ)/edit_info.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] exeditor compilato: $@"

.PHONY: exeditor
exeditor: dirs $(EDIT_BIN)

# --- /exwin/bin/exide: l'ambiente di sviluppo visuale ------------------------
#
# ! STESSI PEZZI DELL'EDITOR, e non e' un caso: exide e' un editor con davanti
# un disegnatore. exwin per le finestre, exdlg per i dialoghi (apri, salva, una
# riga, conferma), exinfo per «Informazioni su». Non apre URL e non decodifica
# immagini, quindi non si porta dietro ne' exhttp ne' eximg.
EXIDE_SRC := exwin/bin/exide/exide.c
EXIDE_BIN := $(BUILD_EXWIN_BIN)/exide
EXIDE_LD  := exwin/bin/exide/exide.ld

$(EXIDE_BIN): $(EXINFO_SRC) $(EXINFO_HDR) $(EXIDE_SRC) $(EXIDE_LD) \
              $(EXWIN_SO) $(EXLIB_HDR) $(EXWIN_HDR) \
              $(EXDLG_SO) $(EXDLG_HDR) $(EXCODICE_SO) $(EXCODICE_HDR) \
              $(WIN_PROTO) $(FONT_SRC) $(LIBC_HDR) $(LIBC_DIN) \
              $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /exwin/bin/exide ==="
	@mkdir -p $(BUILD_EXWIN_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/exdlg -I lib/exinfo -I lib/excodice -I drivers/wserver -I drivers/kbd -c $(EXIDE_SRC) -o $(BUILD_OBJ)/exide_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exinfo -c $(EXINFO_SRC) -o $(BUILD_OBJ)/exide_info.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_OBJ)/exide_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/exide_start.o $(BUILD_OBJ)/exide_main.o \
	    $(EXWIN_SO) \
	    $(EXDLG_SO) $(EXCODICE_SO) $(BUILD_OBJ)/exide_info.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] exide compilato: $@"

.PHONY: exide
exide: dirs $(EXIDE_BIN)

# --- /exwin/bin/term: il terminale in finestra -------------------------------
#
# ! E' QUASI TUTTO NEL TOOLKIT. Il controllo «terminale» apre le due pipe,
# avvia il programma e disegna la griglia: questo binario e' la finestra che ci
# sta intorno. Per questo non si collega a exdlg — non apre file.
TERM_SRC := exwin/bin/term/term.c
TERM_BIN := $(BUILD_EXWIN_BIN)/term
TERM_LD  := exwin/bin/term/term.ld

$(TERM_BIN): $(EXINFO_SRC) $(EXINFO_HDR) $(TERM_SRC) $(TERM_LD) $(EXWIN_SO) $(EXLIB_HDR) \
             $(EXWIN_HDR) $(WIN_PROTO) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /exwin/bin/term ==="
	@mkdir -p $(BUILD_EXWIN_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/exdlg -I lib/exinfo -I drivers/wserver -I drivers/kbd -c $(TERM_SRC) -o $(BUILD_OBJ)/term_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exinfo -c $(EXINFO_SRC) -o $(BUILD_OBJ)/term_info.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_OBJ)/term_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/term_start.o $(BUILD_OBJ)/term_main.o \
	    $(EXWIN_SO) $(EXDLG_SO) $(BUILD_OBJ)/term_info.o $(LIBC_DIN) -o $@
	@echo "[OK] term compilato: $@"

.PHONY: term
term: dirs $(TERM_BIN)

# --- /exwin/bin/fontprova: la prova dei font, che si guarda -------------------
#
# ! IL RASTERIZZATORE E' GIA' PROVATO CONTRO FreeType, MA SULL'HOST. Quel
# confronto dice che i glifi vengono giusti e non dice niente su exfont.so
# caricata a caldo, sulla cache, sulla fusione col fondo o sul fatto che i file
# dei font siano leggibili dal CD. Questa finestra prova il giro intero, ed e'
# fatta per essere fotografata.
FONTPROVA_SRC := exwin/bin/fontprova/fontprova.c
FONTPROVA_BIN := $(BUILD_EXWIN_BIN)/fontprova
FONTPROVA_LD  := exwin/bin/fontprova/fontprova.ld

$(FONTPROVA_BIN): $(EXINFO_SRC) $(EXINFO_HDR) $(FONTPROVA_SRC) $(FONTPROVA_LD) $(EXWIN_SO) \
             $(EXLIB_HDR) $(EXWIN_HDR) $(WIN_PROTO) $(LIBC_HDR) $(LIBC_DIN) \
 $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /exwin/bin/fontprova ==="
	@mkdir -p $(BUILD_EXWIN_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/exdlg -I lib/exinfo -I drivers/wserver -I drivers/kbd -c $(FONTPROVA_SRC) -o $(BUILD_OBJ)/fontprova_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exinfo -c $(EXINFO_SRC) -o $(BUILD_OBJ)/fontprova_info.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_OBJ)/fontprova_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/fontprova_start.o $(BUILD_OBJ)/fontprova_main.o \
	    $(EXWIN_SO) $(EXDLG_SO) $(BUILD_OBJ)/fontprova_info.o $(LIBC_DIN) -o $@
	@echo "[OK] fontprova compilato: $@"

.PHONY: fontprova
fontprova: dirs $(FONTPROVA_BIN)

# --- /exwin/bin/finestreprova: molte finestre insieme (voce 42) -------------
# La prova di wserver 0.013 ed exwin.so 0.020: N finestre con un titolo piu'
# lungo di 48 byte e l'elenco a pezzi. Vedi tools/prova_finestre.sh.
FINPROVA_SRC := exwin/bin/finestreprova/finestreprova.c
FINPROVA_BIN := $(BUILD_EXWIN_BIN)/finestreprova
FINPROVA_LD  := exwin/bin/finestreprova/finestreprova.ld

$(FINPROVA_BIN): $(FINPROVA_SRC) $(FINPROVA_LD) $(EXWIN_SO) $(EXWIN_HDR) $(WIN_PROTO) \
             $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /exwin/bin/finestreprova ==="
	@mkdir -p $(BUILD_EXWIN_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I drivers/wserver -I drivers/kbd -c $(FINPROVA_SRC) -o $(BUILD_OBJ)/finprova_main.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_OBJ)/finprova_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/finprova_start.o $(BUILD_OBJ)/finprova_main.o \
	    $(EXWIN_SO) $(LIBC_DIN) -o $@
	@echo "[OK] finestreprova compilato: $@"

.PHONY: finestreprova
finestreprova: dirs $(FINPROVA_BIN)

# --- /exwin/bin/orologio: la data e l'ora nella barra ------------------------
#
# ! E' UN PROCESSO A PARTE E NON UN THREAD, perche' i thread in EX-OS non
# esistono — e anche se ci fossero, un thread dentro il program manager
# condividerebbe con lui la coda dei messaggi: un pm occupato sarebbe un
# orologio fermo. Vedi il commento in cima al sorgente.
OROLOGIO_SRC := exwin/bin/orologio/orologio.c
OROLOGIO_BIN := $(BUILD_EXWIN_BIN)/orologio
OROLOGIO_LD  := exwin/bin/orologio/orologio.ld

$(OROLOGIO_BIN): $(EXINFO_SRC) $(EXINFO_HDR) $(OROLOGIO_SRC) $(OROLOGIO_LD) $(EXWIN_SO) \
             $(EXLIB_HDR) $(EXWIN_HDR) $(WIN_PROTO) $(LIBC_HDR) $(LIBC_DIN) \
 $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /exwin/bin/orologio ==="
	@mkdir -p $(BUILD_EXWIN_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/exdlg -I lib/exinfo -I drivers/wserver -I drivers/kbd -c $(OROLOGIO_SRC) -o $(BUILD_OBJ)/orologio_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exinfo -c $(EXINFO_SRC) -o $(BUILD_OBJ)/orologio_info.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_OBJ)/orologio_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/orologio_start.o $(BUILD_OBJ)/orologio_main.o \
	    $(EXWIN_SO) $(EXDLG_SO) $(BUILD_OBJ)/orologio_info.o $(LIBC_DIN) -o $@
	@echo "[OK] orologio compilato: $@"

.PHONY: orologio
orologio: dirs $(OROLOGIO_BIN)

# --- /exwin/bin/accesso: the graphical login (voce 150) ---------------------
# login runs it after /boot/avvio.sh when kernel.cfg says logo = 1: root's
# wserver with the login screen, then the session as the user (its own
# wserver and pm). See the head of the source.
ACCESSO_SRC := exwin/bin/accesso/accesso.c
ACCESSO_BIN := $(BUILD_EXWIN_BIN)/accesso
ACCESSO_LD  := exwin/bin/accesso/accesso.ld

$(ACCESSO_BIN): $(ACCESSO_SRC) $(ACCESSO_LD) $(EXUSER_SRC) $(EXUSER_HDR) $(EXWIN_SO) drivers/net/ip_proto.h \
             $(EXLIB_HDR) $(EXWIN_HDR) $(WIN_PROTO) $(LIBC_HDR) $(LIBC_DIN) \
             $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /exwin/bin/accesso ==="
	@mkdir -p $(BUILD_EXWIN_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/exuser -I drivers/wserver -I drivers/kbd -I drivers/net -c $(ACCESSO_SRC) -o $(BUILD_OBJ)/accesso_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exuser -I drivers/kbd -c $(EXUSER_SRC) -o $(BUILD_OBJ)/accesso_user.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_OBJ)/accesso_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/accesso_start.o $(BUILD_OBJ)/accesso_main.o \
	    $(EXWIN_SO) $(BUILD_OBJ)/accesso_user.o $(LIBC_DIN) -o $@
	@echo "[OK] accesso compilato: $@"

.PHONY: accesso
accesso: dirs $(ACCESSO_BIN)

# --- /exwin/bin/attesa: "loading, please wait" for big programs -------------
# (17 October 2026, @ATTESA-CARICAMENTO) ex_spawn_program sends every program
# file of 8 MB or more through it: a box with an animated hourglass that
# starts the program and closes when its first window appears.
ATTESA_SRC := exwin/bin/attesa/attesa.c
ATTESA_BIN := $(BUILD_EXWIN_BIN)/attesa
ATTESA_LD  := exwin/bin/attesa/attesa.ld

$(ATTESA_BIN): $(ATTESA_SRC) $(ATTESA_LD) $(EXWIN_SO) $(EXLIB_HDR) $(EXWIN_HDR) \
               $(WIN_PROTO) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /exwin/bin/attesa ==="
	@mkdir -p $(BUILD_EXWIN_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I drivers/wserver -I drivers/kbd -c $(ATTESA_SRC) -o $(BUILD_OBJ)/attesa_main.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_OBJ)/attesa_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/attesa_start.o $(BUILD_OBJ)/attesa_main.o \
	    $(EXWIN_SO) $(LIBC_DIN) -o $@
	@echo "[OK] attesa compilato: $@"

.PHONY: attesa
attesa: dirs $(ATTESA_BIN)

# --- /exwin/bin/exbrowser: mette insieme tutto -------------------------------
#
# ! SI CHIAMAVA /exwin/bin/browser FINO AL 23 SETTEMBRE 2026, e il nome l'ha
# cambiato chi lo usa (EXBrowser). Cambiano il programma, la directory dei
# sorgenti, i dati in $HOME/.app/exbrowser/ (quelli vecchi si spostano da soli
# al primo avvio), l'icona e il manuale. I moduli interni — browser_*.c e gli
# oggetti browser_*.o — tengono il nome: sono pezzi del navigatore, e il loro
# nome non arriva a nessuno.
#
# ! E' L'UNICO PROGRAMMA CHE USA CINQUE PEZZI INSIEME: exhttp per la rete,
# exhtml per l'albero, i font per misurare e disegnare il testo, exwin per la
# finestra, ed eximg per le immagini della pagina. Di questi solo exhtml resta
# collegato dentro — gli altri quattro sono librerie condivise, e eximg il
# browser se la apre da se' come fa il toolkit.
BROWSER_SRC := exwin/bin/exbrowser/exbrowser.c

# ! L'IMPAGINATO E' USCITO DA browser.c IL 3 SETTEMBRE 2026, e l'8 settembre ha
# perso i tre legami che gli impedivano di essere una libreria: i moduli, le
# immagini e gli script. Adesso chiede a un CLIENTE — browser_estranei.c — che
# cosa siano i pezzi che non sa misurare, e le due domande stanno in
# browser_vista.h. Resta un file dello stesso programma perche' restano da
# passare le variabili condivise (browser_priv.h), non perche' resti da
# decidere qualcosa.
BROWSER_IMP := exwin/bin/exbrowser/browser_impagina.c
BROWSER_EST := exwin/bin/exbrowser/browser_estranei.c
BROWSER_PRE := exwin/bin/exbrowser/browser_preludio.c
BROWSER_CAR := exwin/bin/exbrowser/browser_caratteri.c
BROWSER_DIS := exwin/bin/exbrowser/browser_disegno.c
BROWSER_CRI := exwin/bin/exbrowser/browser_cripto.c
BROWSER_WS := exwin/bin/exbrowser/browser_ws.c
BROWSER_LAV := exwin/bin/exbrowser/browser_lavoratori.c
BROWSER_IDB := exwin/bin/exbrowser/browser_idb.c
BROWSER_IDBJS := exwin/bin/exbrowser/browser_idb.js
BROWSER_INTL := exwin/bin/exbrowser/browser_intl.c
BROWSER_INTLJS := exwin/bin/exbrowser/browser_intl.js
BROWSER_WASM := exwin/bin/exbrowser/browser_wasm.c
BROWSER_MEDIA := exwin/bin/exbrowser/browser_media.c
BROWSER_ESTH := exwin/bin/exbrowser/browser_estranei.h
BROWSER_VISTA := exwin/bin/exbrowser/browser_vista.h
BROWSER_PRIV := exwin/bin/exbrowser/browser_priv.h
BROWSER_BIN := $(BUILD_EXWIN_BIN)/exbrowser
BROWSER_LD  := exwin/bin/exbrowser/exbrowser.ld

# ! LA DISPENSA DEI BISCOTTI E' UN FILE A PARTE, ed e' l'unico pezzo del
# browser che lo sia. Il motivo e' che si prova da sola (make prova-biscotti):
# le sue regole — quale biscotto vale per quale dominio e per quale percorso —
# si sbagliano in silenzio, e non hanno bisogno ne' di uno schermo ne' di una
# rete per essere messe alla prova.
BROWSER_BIS := exwin/bin/exbrowser/biscotti.c
# ! THE PUBLIC SUFFIX TABLE IS MADE HERE, NOT KEPT IN THE REPOSITORY (25
# November 2026, the user): the list has domains with names the repository
# keeps out. tools/psl-scarica.sh fetches the list once (publicsuffix.org,
# the only address its authors allow), tools/psl-tabella.py turns it into
# build/generati/psl_tabella.h. A newer list (psl-scarica.sh -nuova) makes
# a new table at the next build.
PSL_DAT := $(EXOS_FUORI)/cross_build/terze-parti/publicsuffix/public_suffix_list.dat
PSL_DIR := $(BUILD_DIR)/generati
PSL_H   := $(PSL_DIR)/psl_tabella.h
BROWSER_BISH := exwin/bin/exbrowser/biscotti.h $(PSL_H)

$(PSL_DAT):
	@bash tools/psl-scarica.sh

$(PSL_H): $(PSL_DAT) tools/psl-tabella.py
	@bash tools/psl-scarica.sh
	@mkdir -p $(PSL_DIR)
	@python3 -I tools/psl-tabella.py $(PSL_DAT) $@

# ! EXBrowser's JavaScript files as C strings (P11: IndexedDB, Intl), made
# here next to the PSL table: the 64-bit build (tools/costruisci-utente64.sh)
# asks for psl-tabella and has build/generati in its include path.
BROWSER_JS_H := $(PSL_DIR)/browser_idb_js.h $(PSL_DIR)/browser_intl_js.h $(PSL_DIR)/browser_wasm_js.h \
                $(PSL_DIR)/browser_media_js.h

$(PSL_DIR)/browser_idb_js.h: exwin/bin/exbrowser/browser_idb.js tools/js-in-c.py
	@mkdir -p $(PSL_DIR)
	@python3 -I tools/js-in-c.py $< $@ IDB_JS

$(PSL_DIR)/browser_intl_js.h: exwin/bin/exbrowser/browser_intl.js tools/js-in-c.py
	@mkdir -p $(PSL_DIR)
	@python3 -I tools/js-in-c.py $< $@ INTL_JS

$(PSL_DIR)/browser_wasm_js.h: exwin/bin/exbrowser/browser_wasm.js tools/js-in-c.py
	@mkdir -p $(PSL_DIR)
	@python3 -I tools/js-in-c.py $< $@ WASM_JS

$(PSL_DIR)/browser_media_js.h: exwin/bin/exbrowser/browser_media.js tools/js-in-c.py
	@mkdir -p $(PSL_DIR)
	@python3 -I tools/js-in-c.py $< $@ MEDIA_JS

.PHONY: psl-tabella
psl-tabella: $(PSL_H) $(BROWSER_JS_H)

$(BROWSER_BIN): $(EXINFO_SRC) $(EXINFO_HDR) $(BROWSER_SRC) $(BROWSER_LD) \
             $(BROWSER_IMP) $(BROWSER_PRIV) \
             $(BROWSER_EST) $(BROWSER_ESTH) $(BROWSER_VISTA) $(BROWSER_PRE) \
             $(BROWSER_CAR) $(BROWSER_DIS) $(BROWSER_CRI) $(BROWSER_WS) $(BROWSER_LAV) $(BROWSER_IDB) $(BROWSER_INTL) $(BROWSER_WASM) $(BROWSER_MEDIA) $(BROWSER_JS_H) $(BROWSER_BIS) $(BROWSER_BISH) $(EXWIN_SO) \
             $(EXIMG_INFLATE) lib/eximg/inflate.h \
             $(EXLIB_HDR) $(EXWIN_HDR) $(WIN_PROTO) $(EXHTTP_SRC) \
             $(EXHTTP_HTTP) $(EXHTTP_HDR) lib/eximg/eximg.h \
             $(EXHTML_SO) $(EXHTML_HDR) $(EXHTML_SO) \
             $(EXCSS_STUB) $(EXCSS_HDR) $(EXCSS_SO) \
             $(EXJS_STUB) $(EXJS_HDR) $(EXJS_SO) \
             $(EXDOM_SO) $(EXDOM_HDR) $(EXDOM_SO) \
             $(EXDLG_SO) $(EXDLG_HDR) $(EXDLG_SO) \
             $(IP_PROTO) $(DNS_SRC) $(RETE_SRC) \
             $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /exwin/bin/exbrowser ==="
	@mkdir -p $(BUILD_EXWIN_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/eximg -I lib/exhttp -I lib/exhtml -I lib/excss -I lib/exjs -I lib/exdom -I lib/exdlg -I lib/exinfo -I exwin/bin/exbrowser -I drivers/net -I drivers/wserver -I drivers/kbd -c $(BROWSER_SRC) -o $(BUILD_OBJ)/browser_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/eximg -I lib/exhttp -I lib/exhtml -I lib/excss -I lib/exjs -I lib/exdom -I lib/exdlg -I lib/exinfo -I exwin/bin/exbrowser -I drivers/net -I drivers/wserver -I drivers/kbd -c $(BROWSER_IMP) -o $(BUILD_OBJ)/browser_imp.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/eximg -I lib/exhttp -I lib/exhtml -I lib/excss -I lib/exjs -I lib/exdom -I lib/exdlg -I lib/exinfo -I exwin/bin/exbrowser -I drivers/net -I drivers/wserver -I drivers/kbd -c $(BROWSER_EST) -o $(BUILD_OBJ)/browser_est.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/eximg -I lib/exhttp -I lib/exhtml -I lib/excss -I lib/exjs -I lib/exdom -I lib/exdlg -I lib/exinfo -I exwin/bin/exbrowser -I drivers/net -I drivers/wserver -I drivers/kbd -c $(BROWSER_PRE) -o $(BUILD_OBJ)/browser_pre.o
	@# the page's own fonts (P6): FreeType, HarfBuzz and woff2 with dlopen
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/eximg -I lib/exhttp -I lib/exhtml -I lib/excss -I lib/exjs -I lib/exdom -I lib/exdlg -I lib/exinfo -I exwin/bin/exbrowser -I drivers/net -I drivers/wserver -I drivers/kbd -c $(BROWSER_CAR) -o $(BUILD_OBJ)/browser_car.o
	@# corners, shadows, gradients, canvas, SVG (P10): plutovg with dlopen
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/eximg -I lib/exhttp -I lib/exhtml -I lib/excss -I lib/exjs -I lib/exdom -I lib/exdlg -I lib/exinfo -I exwin/bin/exbrowser -I drivers/net -I drivers/wserver -I drivers/kbd -c $(BROWSER_DIS) -o $(BUILD_OBJ)/browser_dis.o
	@# crypto.subtle (P11): the hashes of lib/excrypt compiled in, SHA-256 from the libc
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/eximg -I lib/exhttp -I lib/exhtml -I lib/excss -I lib/exjs -I lib/exdom -I lib/exdlg -I lib/exinfo -I lib/excrypt -I exwin/bin/exbrowser -I drivers/net -I drivers/wserver -I drivers/kbd -c $(BROWSER_CRI) -o $(BUILD_OBJ)/browser_cri.o
	@# WebSocket (P11): RFC 6455 over exhttp's TCP and TLS
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/eximg -I lib/exhttp -I lib/exhtml -I lib/excss -I lib/exjs -I lib/exdom -I lib/exdlg -I lib/exinfo -I exwin/bin/exbrowser -I drivers/net -I drivers/wserver -I drivers/kbd -c $(BROWSER_WS) -o $(BUILD_OBJ)/browser_ws.o
	@# Web Workers (P11): a context of their own, in the browser's loop
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/eximg -I lib/exhttp -I lib/exhtml -I lib/excss -I lib/exjs -I lib/exdom -I lib/exdlg -I lib/exinfo -I exwin/bin/exbrowser -I drivers/net -I drivers/wserver -I drivers/kbd -c $(BROWSER_LAV) -o $(BUILD_OBJ)/browser_lav.o
	@# IndexedDB (P11): SQLite with dlopen; the JavaScript as a C string
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/eximg -I lib/exhttp -I lib/exhtml -I lib/excss -I lib/exjs -I lib/exdom -I lib/exdlg -I lib/exinfo -I exwin/bin/exbrowser -I $(PSL_DIR) -I drivers/net -I drivers/wserver -I drivers/kbd -c $(BROWSER_IDB) -o $(BUILD_OBJ)/browser_idb.o
	@# Intl (P11): ICU4C with dlopen
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/eximg -I lib/exhttp -I lib/exhtml -I lib/excss -I lib/exjs -I lib/exdom -I lib/exdlg -I lib/exinfo -I exwin/bin/exbrowser -I $(PSL_DIR) -I drivers/net -I drivers/wserver -I drivers/kbd -c $(BROWSER_INTL) -o $(BUILD_OBJ)/browser_intl.o
	@# WebAssembly (P12): WAMR with dlopen
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/eximg -I lib/exhttp -I lib/exhtml -I lib/excss -I lib/exjs -I lib/exdom -I lib/exdlg -I lib/exinfo -I exwin/bin/exbrowser -I $(PSL_DIR) -I drivers/net -I drivers/wserver -I drivers/kbd -c $(BROWSER_WASM) -o $(BUILD_OBJ)/browser_wasm.o
	@# <video>, <audio>, MSE (P13): libexmedia (FFmpeg) with dlopen, the audio ring
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exwin -I lib/eximg -I lib/exhttp -I lib/exhtml -I lib/excss -I lib/exjs -I lib/exdom -I lib/exdlg -I lib/exinfo -I exwin/bin/exbrowser -I $(PSL_DIR) -I drivers/audio -I drivers/net -I drivers/wserver -I drivers/kbd -c $(BROWSER_MEDIA) -o $(BUILD_OBJ)/browser_media.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/excrypt -c lib/excrypt/sha1.c -o $(BUILD_OBJ)/browser_sha1.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/excrypt -c lib/excrypt/sha512.c -o $(BUILD_OBJ)/browser_sha512.o
	$(CC) $(CFLAGS_USER) -I lib/include -I exwin/bin/exbrowser -I $(PSL_DIR) -c $(BROWSER_BIS) -o $(BUILD_OBJ)/browser_bis.o
	@# ! inflate.c COMPILED IN, as netupdate and exzip do: some servers
	@# (amazon.com, 23 Sept 2026) send a gzip body without Content-Encoding.
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/eximg -c $(EXIMG_INFLATE) -o $(BUILD_OBJ)/browser_inflate.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exinfo -c $(EXINFO_SRC) -o $(BUILD_OBJ)/browser_info.o
	@# ! html.c NON E' PIU' COLLEGATO DENTRO, dal 19 agosto 2026: qui c'era
	@# scritto che l'utente era uno solo e che il criterio vale in tutt'e due i
	@# versi. Resta vero come criterio; la decisione e' stata di renderlo
	@# comunque disponibile agli altri programmi — vedi il blocco di exhtml.so.
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exhtml -I lib/excss -c $(EXCSS_STUB) -o $(BUILD_OBJ)/browser_css.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exjs -c $(EXJS_STUB) -o $(BUILD_OBJ)/browser_js.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_OBJ)/browser_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/browser_start.o $(BUILD_OBJ)/browser_main.o \
	    $(BUILD_OBJ)/browser_imp.o \
	    $(BUILD_OBJ)/browser_est.o $(BUILD_OBJ)/browser_pre.o \
	    $(BUILD_OBJ)/browser_car.o $(BUILD_OBJ)/browser_dis.o \
	    $(BUILD_OBJ)/browser_cri.o $(BUILD_OBJ)/browser_sha1.o $(BUILD_OBJ)/browser_sha512.o \
	    $(BUILD_OBJ)/browser_ws.o $(BUILD_OBJ)/browser_lav.o $(BUILD_OBJ)/browser_idb.o $(BUILD_OBJ)/browser_intl.o $(BUILD_OBJ)/browser_wasm.o $(BUILD_OBJ)/browser_media.o \
	    $(BUILD_OBJ)/browser_bis.o $(BUILD_OBJ)/browser_inflate.o \
	    $(EXWIN_SO) $(EXHTTP_SO) \
	    $(EXHTML_SO) $(BUILD_OBJ)/browser_css.o \
	    $(BUILD_OBJ)/browser_js.o $(EXDOM_SO) \
	    $(EXDLG_SO) $(BUILD_OBJ)/browser_info.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] exbrowser compilato: $@"

.PHONY: exbrowser browser
exbrowser browser: dirs $(BROWSER_BIN)

# ! L'ELENCO E' UN FILE E VA COPIATO, non compilato dentro: aggiungere
# un'applicazione dev'essere una riga, non una ricostruzione.
# ! LA LIBRERIA CONDIVISA FA PARTE DI CIO' CHE SI INSTALLA, e va messa qui
# dentro: senza, le applicazioni finirebbero sull'immagine e la libreria no —
# tre programmi che partono e si fermano subito dicendo che non la trovano.
# ! scegli E salvaschermo MANCAVANO (3/12/2026): il CD a 32 bit copiava il
# salvaschermo 0.001 del 25/11 - mai ricostruito, prova_salvaschermo diceva
# che il puntatore restava sopra (a 64 bit li fa costruisci-utente64.sh).
EXWIN_OUT := $(PM_BIN) $(FILEMGR_BIN) $(EDIT_BIN) $(TERM_BIN) $(FONTPROVA_BIN) $(FINPROVA_BIN) \
             $(OROLOGIO_BIN) $(ACCESSO_BIN) $(ATTESA_BIN) $(BROWSER_BIN) $(EXIDE_BIN) $(ARCHIVI_BIN) $(CALCTOR_BIN) \
             $(PENNELLO_BIN) $(IMMAGINI_BIN) $(EXPLAYER_BIN) $(EXVOLUME_BIN) $(EXWIFI_BIN) $(EXPACKAGE_BIN) $(GIOCHI_BIN) \
             $(SCEGLI_BIN) $(SALVASCH_BIN) \
             $(EXHTTP_SO) \
             $(EXWIN_SO) $(EXDLG_SO) $(EXZIP_SO) $(EXSUONO_SO) $(EXDB_SO) \
             $(EXTTF_SO) \
             $(EXIMG_SO)

# --- /bin/testo: rimette lo schermo, si digita alla cieca --------------------
#
# Sul FLOPPY e non e' negoziabile, per la stessa ragione di keymap: chi ne ha
# bisogno ha lo schermo illeggibile, e il comando che rimedia deve esserci
# sempre e chiamarsi in un modo che si batta senza vederlo.
TESTO_SRC := bin/testo/testo.c
TESTO_BIN := $(BUILD_BIN)/testo
TESTO_LD  := bin/testo/testo.ld

$(TESTO_BIN): $(TESTO_SRC) $(TESTO_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/testo ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(TESTO_SRC) -o $(BUILD_OBJ)/testo_main.o
	$(CC) -m32 -c $(LIBC_START)          -o $(BUILD_OBJ)/testo_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/testo_start.o $(BUILD_OBJ)/testo_main.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] testo compilato: $@"

.PHONY: testo
testo: dirs $(TESTO_BIN)

# --- /bin/mouse: segue il mouse PS/2 -----------------------------------------
#
# Il mouse lo serve /dev/kbd.drv, perche' e' la seconda porta dello stesso
# 8042: due processi che leggono 0x60 si rubano i byte. Vedi kbd_proto.h.
MOUSE_SRC := bin/mouse/mouse.c
MOUSE_BIN := $(BUILD_BIN)/mouse
MOUSE_LD  := bin/mouse/mouse.ld

$(MOUSE_BIN): $(MOUSE_SRC) $(KBD_DRV_PROTO) $(MOUSE_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/mouse ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/kbd -c $(MOUSE_SRC) -o $(BUILD_OBJ)/mouse_main.o
	$(CC) -m32 -c $(LIBC_START)          -o $(BUILD_OBJ)/mouse_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/mouse_start.o $(BUILD_OBJ)/mouse_main.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] mouse compilato: $@"

.PHONY: mouse_prog
mouse_prog: dirs $(MOUSE_BIN)

# --- /bin/keymap: sceglie la disposizione della tastiera ---------------------
# Sul FLOPPY, e non e' negoziabile: chi ha la disposizione sbagliata se ne
# accorge digitando, e in quel momento ha una tastiera che scrive i
# caratteri sbagliati. Il comando che rimedia deve esserci sempre.
KEYMAP_BIN := $(BUILD_BIN)/keymap
KEYMAP_LD  := bin/keymap/keymap.ld

$(KEYMAP_BIN): bin/keymap/keymap.c drivers/kbd/kbd_proto.h $(KEYMAP_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/keymap ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/kbd -c bin/keymap/keymap.c -o $(BUILD_OBJ)/keymap_main.o
	$(CC) -m32 -c $(LIBC_START)          -o $(BUILD_OBJ)/keymap_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/keymap_start.o $(BUILD_OBJ)/keymap_main.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] keymap compilato: $@"

.PHONY: keymap
keymap: dirs $(KEYMAP_BIN)

.PHONY: mkfs
mkfs: dirs $(MKFS_BIN)

# --- Programma utente /bin/trunc ----------------------------------------------
# Cambia la dimensione di un file (SYS_TRUNCATE). Stesso schema di /bin/ls.
TRUNC_SRC  := bin/trunc/trunc.c
TRUNC_BIN  := $(BUILD_BIN)/trunc
TRUNC_LD   := bin/trunc/trunc.ld

$(TRUNC_BIN): $(TRUNC_SRC) $(TRUNC_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/trunc ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(TRUNC_SRC) -o $(BUILD_OBJ)/trunc_main.o
	$(CC) -m32 -c $(LIBC_START)                         -o $(BUILD_OBJ)/trunc_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/trunc_start.o $(BUILD_OBJ)/trunc_main.o $(LIBC_DIN) -o $@
	@echo "[OK] trunc compilato: $@"

.PHONY: trunc
trunc: dirs $(TRUNC_BIN)

# --- Programma utente /bin/swaptest -------------------------------------------
# Chiede piu' memoria di quanta ce ne sia e controlla che i byte tornino: e' la
# prova della memoria virtuale, perche' un meccanismo del kernel senza un
# programma che lo eserciti e' un meccanismo di cui non si sa se funziona.
#
# ! VA IN BUILD_BIN_CD E NON IN BUILD_BIN, cioe' sul CD e non sul floppy, e la
# ragione e' fisica: il floppy era gia' a 17 KB liberi e due programmi nuovi
# non ci stavano. tools/mkfloppy.sh copia TUTTO cio' che trova in build/bin —
# non consulta nessun elenco — quindi l'unico modo di tenere un programma
# fuori dal floppy e' non costruirlo li' dentro.
#
# ! E LA SCELTA DI CHI RESTA FUORI NON E' CASUALE: mkswap serve a PREPARARE una
# macchina, e una macchina la si prepara avviandola dal floppy; swaptest serve
# a PROVARE che il meccanismo funziona, e chi prova ha il CD.
SWAPTEST_SRC := bin/swaptest/swaptest.c
SWAPTEST_BIN := $(BUILD_BIN_CD)/swaptest
SWAPTEST_LD  := bin/swaptest/swaptest.ld

$(SWAPTEST_BIN): $(SWAPTEST_SRC) $(SWAPTEST_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/swaptest ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(SWAPTEST_SRC) -o $(BUILD_OBJ)/swaptest_main.o
	$(CC) -m32 -c $(LIBC_START)                            -o $(BUILD_OBJ)/swaptest_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/swaptest_start.o $(BUILD_OBJ)/swaptest_main.o $(LIBC_DIN) -o $@
	@echo "[OK] swaptest compilato: $@"

.PHONY: swaptest
swaptest: dirs $(SWAPTEST_BIN)

# --- Programma utente /bin/cdinstall (SOLO CD) --------------------------------
# L'installatore a schermo intero. Sta in BUILD_BIN_CD e non su BUILD_BIN, e
# quella riga e' la decisione piu' importante di questo blocco: /bin/install sul
# floppy resta congelato, e tutto cio' che l'installazione imparera' da qui in
# avanti cresce QUI, dove lo spazio non manca. Il perche' per esteso sta in
# testa a bin/cdinstall/cdinstall.c.
CDINSTALL_SRC := bin/cdinstall/cdinstall.c
CDINSTALL_BIN := $(BUILD_BIN_CD)/cdinstall
CDINSTALL_LD  := bin/cdinstall/cdinstall.ld

$(CDINSTALL_BIN): $(CDINSTALL_SRC) $(CDINSTALL_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/cdinstall ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/kbd -c $(CDINSTALL_SRC) \
	    -o $(BUILD_OBJ)/cdinstall_main.o
	$(CC) -m32 -c $(LIBC_START) -o $(BUILD_OBJ)/cdinstall_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/cdinstall_start.o $(BUILD_OBJ)/cdinstall_main.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] cdinstall compilato: $@"

.PHONY: cdinstall
cdinstall: dirs $(CDINSTALL_BIN)

# --- Programma utente /bin/mkswap ---------------------------------------------
# Prepara una partizione per la memoria virtuale: ci scrive l'intestazione che
# il kernel cerca all'avvio. Sta in userspace per la stessa ragione di mkfs —
# scrive solo DENTRO una finestra che il livello a blocchi controlla gia'.
# Stesso schema di /bin/trunc.
MKSWAP_SRC := bin/mkswap/mkswap.c
MKSWAP_BIN := $(BUILD_BIN)/mkswap
MKSWAP_LD  := bin/mkswap/mkswap.ld

$(MKSWAP_BIN): $(MKSWAP_SRC) $(MKSWAP_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/mkswap ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(MKSWAP_SRC) -o $(BUILD_OBJ)/mkswap_main.o
	$(CC) -m32 -c $(LIBC_START)                          -o $(BUILD_OBJ)/mkswap_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/mkswap_start.o $(BUILD_OBJ)/mkswap_main.o $(LIBC_DIN) -o $@
	@echo "[OK] mkswap compilato: $@"

.PHONY: mkswap
mkswap: dirs $(MKSWAP_BIN)

# --- Programma utente /bin/chkdsk ---------------------------------------------
# Controllo e riparazione di un volume FAT12/16/32. Lavora sui SETTORI
# GREZZI di una partizione NON montata (blkread/blkwrite): sopra un volume
# montato c'e' una cache write-back, e un controllo li' non direbbe niente
# di vero. Stesso schema di /bin/trunc.
CHKDSK_SRC := bin/chkdsk/chkdsk.c
CHKDSK_BIN := $(BUILD_BIN)/chkdsk
CHKDSK_LD  := bin/chkdsk/chkdsk.ld

$(CHKDSK_BIN): $(CHKDSK_SRC) bin/mkfs/crc32c.h $(CHKDSK_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/chkdsk ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(CHKDSK_SRC) -o $(BUILD_OBJ)/chkdsk_main.o
	$(CC) -m32 -c $(LIBC_START)                          -o $(BUILD_OBJ)/chkdsk_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/chkdsk_start.o $(BUILD_OBJ)/chkdsk_main.o $(LIBC_DIN) -o $@
	@echo "[OK] chkdsk compilato: $@"

.PHONY: chkdsk
chkdsk: dirs $(CHKDSK_BIN)

# --- Programma utente /bin/rename ---------------------------------------------
# Cambia il nome di un file (SYS_RENAME). ! NON si chiama `mv` di
# proposito: mv su Unix sposta anche fra filesystem, copiando e
# cancellando; qui i dati non si muovono mai. Il nome dice cosa fa.
RENAME_SRC := bin/rename/rename.c
RENAME_BIN := $(BUILD_BIN)/rename
RENAME_LD  := bin/rename/rename.ld

$(RENAME_BIN): $(RENAME_SRC) $(RENAME_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/rename ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(RENAME_SRC) -o $(BUILD_OBJ)/rename_main.o
	$(CC) -m32 -c $(LIBC_START)                          -o $(BUILD_OBJ)/rename_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/rename_start.o $(BUILD_OBJ)/rename_main.o $(LIBC_DIN) -o $@
	@echo "[OK] rename compilato: $@"

.PHONY: rename
rename: dirs $(RENAME_BIN)

# --- Programmi utente /bin/rm e /bin/mv ---------------------------------------
#
# ! SONO I GEMELLI POSIX DI `delete` E `rename`, E NON SONO DOPPIONI. La
# differenza sta in chi scrive il comando:
#
#   delete / rename   li scrive una PERSONA al prompt. `delete` espande i
#                     jolly e dice quanti file ha preso; `rename` dichiara
#                     di non attraversare directory. Sono i modi giusti per
#                     chi guarda lo schermo.
#
#   rm / mv           li scrive un MAKEFILE, e devono comportarsi come su
#                     ogni altro sistema: `rm -f` che TACE su un file che
#                     non c'e' (centoquarantasei volte nel makefile di
#                     FreeBASIC, e una sola lamentela ferma la costruzione),
#                     `rm -r` che scende, `mv` che sposta davvero fra
#                     directory copiando e cancellando.
#
# Rinominare i primi due avrebbe voluto dire promettere flag che non hanno;
# dare ai secondi i modi dei primi avrebbe voluto dire ricette che si
# fermano. Il perche' per esteso sta in testa ai due sorgenti.
#
# Sul FLOPPY e non solo sul CD: `make` sta sul CD degli strumenti, ma i
# comandi che le sue ricette chiamano devono esserci sul sistema di base —
# altrimenti si potrebbe costruire solo con il CD inserito.
RM_SRC := bin/rm/rm.c
RM_BIN := $(BUILD_BIN)/rm
RM_LD  := bin/rm/rm.ld

$(RM_BIN): $(RM_SRC) $(RM_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/rm ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(RM_SRC) -o $(BUILD_OBJ)/rm_main.o
	$(CC) -m32 -c $(LIBC_START)                      -o $(BUILD_OBJ)/rm_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/rm_start.o $(BUILD_OBJ)/rm_main.o $(LIBC_DIN) -o $@
	@echo "[OK] rm compilato: $@"

.PHONY: rm_prog
rm_prog: dirs $(RM_BIN)

# --- Programma utente /bin/uname ----------------------------------------------
#
# ! C'ERA GIA' COME BUILT-IN DELLA SHELL, e non bastava per due motivi. Il
# primo: stampava una frase per una persona («EX-OS version 0.176 ...»),
# mentre un makefile fa `ifeq ($(shell uname),Linux)` e confronta con UNA
# PAROLA. Il secondo, che si e' visto solo eseguendo: GNU make NON passa
# dalla shell per un comando senza metacaratteri — lo lancia diretto — quindi
# cercava un PROGRAMMA di nome `uname` e rispondeva «fork: file o directory
# inesistente», un errore che parla di fork mentre a mancare e' un eseguibile.
#
# Il built-in e' stato tolto dalla shell: due risposte diverse sotto lo stesso
# nome, a seconda di chi chiama, sono peggio di una risposta scomoda. La frase
# per le persone si chiama `ver`, e c'era gia'.
UNAME_SRC := bin/uname/uname.c
UNAME_BIN := $(BUILD_BIN)/uname
UNAME_LD  := bin/uname/uname.ld

# ! IL PRIMO PROGRAMMA COLLEGATO ALLA LIBC CONDIVISA (17 agosto 2026), ed e'
# stato scelto piccolo apposta: stampa una riga e finisce. Se l'aggancio a
# libc.so avesse un difetto, si vedrebbe qui invece che dentro qualcosa di
# complicato. Dal 19 novembre 2026 e' collegato a /lib/ld-exos.so ($(LIBC_DIN)),
# come tutti.
$(UNAME_BIN): $(UNAME_SRC) $(UNAME_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/uname (libc CONDIVISA) ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(UNAME_SRC) -o $(BUILD_OBJ)/uname_main.o
	$(CC) -m32 -c $(LIBC_START)                         -o $(BUILD_OBJ)/uname_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/uname_start.o $(BUILD_OBJ)/uname_main.o $(LIBC_DIN) -o $@
	@echo "[OK] uname compilato: $@"

# --- /bin/id e /bin/whoami: guardare la propria identita' --------------------
#
# ! DUE NOMI, UN BINARIO, come su Unix: whoami e' id che guarda argv[0]. E
# whoami e' un COLLEGAMENTO fatto copiando il file — EX-OS non ha i link — che
# costa 5 KB e vale la chiarezza di poter battere il nome che tutti conoscono.
ID_SRC := bin/id/id.c
ID_BIN := $(BUILD_BIN)/id
ID_LD  := bin/id/id.ld

$(ID_BIN): $(ID_SRC) $(ID_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/id (e /bin/whoami) ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(ID_SRC) -o $(BUILD_OBJ)/id_main.o
	$(CC) -m32 -c $(LIBC_START)                      -o $(BUILD_OBJ)/id_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/id_start.o $(BUILD_OBJ)/id_main.o $(LIBC_DIN) -o $@
	@cp $@ $(BUILD_BIN)/whoami
	@echo "[OK] id compilato: $@ (e whoami)"

# ! IL SECONDO NOME HA UNA REGOLA SUA (28 settembre 2026), come gzip/gunzip.
# La copia qui sopra si fa come effetto collaterale, ma il floppy chiede
# $(BUILD_BIN)/whoami come file: in un albero gia' costruito c'e' e nessuno se
# ne accorge, in uno pulito (un clone nuovo, BUILD_DIR altrove) make si ferma
# con «nessuna regola per generare whoami».
$(BUILD_BIN)/whoami: $(ID_BIN)
	@cp $< $@

.PHONY: id
id: dirs $(ID_BIN)

# --- /bin/date: che ore sono, e rimetterle ------------------------------------
#
# ! UN BINARIO SOLO, non `date` piu' `time`. Le due ragioni stanno in testa a
# bin/date/date.c: il floppy (13,5 KB per binario, e ne restavano 63488 liberi)
# e il fatto che su Unix `time comando` MISURA una durata — un nome che non si
# spende per stampare l'ora.
#
# ! E VA SUL FLOPPY, non sul CD. Rimettere l'orologio e' parte del preparare una
# macchina, non un'utilita' in piu': un sistema installato da floppy con l'ora
# sbagliata data male ogni file che scrive, e non c'e' modo di accorgersene
# guardando i file.
DATE_SRC := bin/date/date.c
DATE_BIN := $(BUILD_BIN)/date
DATE_LD  := bin/date/date.ld

# ! DAL 21 OTTOBRE 2026 ANCHE lib/dns.c, per `date -ntp`: il nome del server e
# la domanda UDP passano dallo stack per IPC come in host e dhcp (i socket BSD
# non sono nella libc.so, apposta). Sul floppy la rete non c'e' e -ntp lo dice.
$(DATE_BIN): $(DATE_SRC) $(DATE_LD) $(IP_PROTO) $(DNS_SRC) $(DNS_HDR) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/date ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -c $(DATE_SRC) -o $(BUILD_OBJ)/date_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -c $(DNS_SRC)  -o $(BUILD_OBJ)/date_dns.o
	$(CC) -m32 -c $(LIBC_START)                        -o $(BUILD_OBJ)/date_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/date_start.o $(BUILD_OBJ)/date_main.o $(BUILD_OBJ)/date_dns.o $(LIBC_DIN) -o $@
	@echo "[OK] date compilato: $@"

# ! `date_prog` E NON `date`, per la stessa ragione di `uname_prog`: un bersaglio
# di nome `date` sarebbe un file che make crede di dover costruire ogni volta che
# qualcuno nomina il comando.
.PHONY: date_prog
date_prog: dirs $(DATE_BIN)

# --- /bin/shutdown (e poweroff, reboot, halt) --------------------------------
#
# ! UN BUILTIN NON SI PUO' PASSARE A `sudo`, ed e' tutto il motivo per cui
# questo binario esiste. La shell ha gia' i quattro comandi e funzionano; ma
# `sudo shutdown` diceva «comando non trovato», perche' sudo fa uno spawn e di
# un builtin non c'e' nessun file da eseguire.
#
# ! QUATTRO NOMI, UN BINARIO, come id/whoami: la differenza la fa argv[0].
SHUTDOWN_SRC := bin/shutdown/shutdown.c
SHUTDOWN_BIN := $(BUILD_BIN)/shutdown
SHUTDOWN_LD  := bin/shutdown/shutdown.ld

$(SHUTDOWN_BIN): $(SHUTDOWN_SRC) $(SHUTDOWN_LD) $(LIBC_HDR) $(LIBC_DIN) \
                 $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/shutdown (e poweroff, reboot, halt) ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(SHUTDOWN_SRC) -o $(BUILD_OBJ)/shutdown_main.o
	$(CC) -m32 -c $(LIBC_START)                            -o $(BUILD_OBJ)/shutdown_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/shutdown_start.o $(BUILD_OBJ)/shutdown_main.o \
	    $(LIBC_DIN) -o $@
	@cp $@ $(BUILD_BIN)/poweroff
	@cp $@ $(BUILD_BIN)/reboot
	@cp $@ $(BUILD_BIN)/halt
	@echo "[OK] shutdown compilato: $@ (e poweroff, reboot, halt)"

# Gli altri tre nomi: una regola ciascuno, per lo stesso motivo di whoami.
$(BUILD_BIN)/poweroff $(BUILD_BIN)/reboot $(BUILD_BIN)/halt: $(SHUTDOWN_BIN)
	@cp $< $@

.PHONY: shutdown
shutdown: dirs $(SHUTDOWN_BIN)

# --- /bin/chmod e /bin/chown: governare i permessi ---------------------------
#
# ! UN BINARIO CON DUE NOMI, come id/whoami. Le due funzioni condividono la
# lettura di /boot/utenti e il ciclo sui file: separarle vorrebbe dire due
# copie che divergono al primo cambiamento.
PERM_SRC := bin/chmod/chmod.c
PERM_BIN := $(BUILD_BIN)/chmod
PERM_LD  := bin/chmod/chmod.ld

$(PERM_BIN): $(PERM_SRC) $(PERM_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/chmod (e /bin/chown) ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(PERM_SRC) -o $(BUILD_OBJ)/perm_main.o
	$(CC) -m32 -c $(LIBC_START)                        -o $(BUILD_OBJ)/perm_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/perm_start.o $(BUILD_OBJ)/perm_main.o $(LIBC_DIN) -o $@
	@cp $@ $(BUILD_BIN)/chown
	@echo "[OK] chmod compilato: $@ (e chown)"

# chown: una regola sua, per lo stesso motivo di whoami.
$(BUILD_BIN)/chown: $(PERM_BIN)
	@cp $< $@

.PHONY: chmod
chmod: dirs $(PERM_BIN)

.PHONY: uname_prog
uname_prog: dirs $(UNAME_BIN)

MV_SRC := bin/mv/mv.c
MV_BIN := $(BUILD_BIN)/mv
MV_LD  := bin/mv/mv.ld

$(MV_BIN): $(MV_SRC) $(MV_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/mv ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(MV_SRC) -o $(BUILD_OBJ)/mv_main.o
	$(CC) -m32 -c $(LIBC_START)                      -o $(BUILD_OBJ)/mv_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/mv_start.o $(BUILD_OBJ)/mv_main.o $(LIBC_DIN) -o $@
	@echo "[OK] mv compilato: $@"

.PHONY: mv_prog
mv_prog: dirs $(MV_BIN)

# --- Programma /bin/xcp (solo CD) ---------------------------------------------
# Copia ricorsiva di un albero. Fino ad agosto 2026 questo programma NON
# aveva una regola: il sorgente stava in bin/xcp/ e non veniva compilato
# ne' messo su nessuna immagine. E' il buco che si chiude dichiarando ogni
# programma qui dentro — vedi PROGRAMMI_CD e `make verifica-programmi`.
#
# Sul CD e non sul floppy perche' `cp -r` fa gia' lo stesso lavoro e sul
# floppy c'e' gia': xcp resta per gli alberi profondi, dove ha una
# ricorsione sua invece di appoggiarsi alle opzioni di cp.
XCP_SRC := bin/xcp/xcp.c
XCP_BIN := $(BUILD_BIN_CD)/xcp
XCP_LD  := bin/xcp/xcp.ld

$(XCP_BIN): $(XCP_SRC) $(XCP_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/xcp ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(XCP_SRC) -o $(BUILD_OBJ)/xcp_main.o
	$(CC) -m32 -c $(LIBC_START)                      -o $(BUILD_OBJ)/xcp_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/xcp_start.o $(BUILD_OBJ)/xcp_main.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] xcp compilato: $@"

.PHONY: xcp
xcp: dirs $(XCP_BIN)

# --- /bin/sync (solo CD e supporto): tutto sui dischi, giornali compresi ------
SYNC_SRC := bin/sync/sync.c
SYNC_BIN := $(BUILD_BIN_CD)/sync
SYNC_LD  := bin/sync/sync.ld

$(SYNC_BIN): $(SYNC_SRC) $(SYNC_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START)
	@echo "=== Compilazione /bin/sync ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(SYNC_SRC) -o $(BUILD_OBJ)/sync_main.o
	$(CC) -m32 -c $(LIBC_START)                      -o $(BUILD_OBJ)/sync_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/sync_start.o $(BUILD_OBJ)/sync_main.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] sync compilato: $@"

.PHONY: sync_prog
sync_prog: dirs $(SYNC_BIN)

# --- /bin/guardia (solo CD e supporto): riavvio se nessuno richiama in tempo --
GUARDIA_SRC := bin/guardia/guardia.c
GUARDIA_BIN := $(BUILD_BIN_CD)/guardia
GUARDIA_LD  := bin/guardia/guardia.ld

$(GUARDIA_BIN): $(GUARDIA_SRC) $(GUARDIA_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START)
	@echo "=== Compilazione /bin/guardia ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(GUARDIA_SRC) -o $(BUILD_OBJ)/guardia_main.o
	$(CC) -m32 -c $(LIBC_START)                      -o $(BUILD_OBJ)/guardia_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/guardia_start.o $(BUILD_OBJ)/guardia_main.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] guardia compilato: $@"

.PHONY: guardia
guardia: dirs $(GUARDIA_BIN)

# --- /bin/ahci (solo CD e supporto): i dischi all'AHCI, e una misura --------
AHCI_CMD_SRC := bin/ahci/ahci.c
AHCI_CMD_BIN := $(BUILD_BIN_CD)/ahci
AHCI_CMD_LD  := bin/ahci/ahci.ld

$(AHCI_CMD_BIN): $(AHCI_CMD_SRC) $(AHCI_CMD_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/ahci ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(AHCI_CMD_SRC) -o $(BUILD_OBJ)/ahci_main.o
	$(CC) -m32 -c $(LIBC_START)                      -o $(BUILD_OBJ)/ahci_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/ahci_start.o $(BUILD_OBJ)/ahci_main.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] ahci compilato: $@"

.PHONY: ahci
ahci: dirs $(AHCI_CMD_BIN)

# --- /bin/dmesg (solo CD e supporto): il registro dei messaggi del kernel ----
DMESG_SRC := bin/dmesg/dmesg.c
DMESG_BIN := $(BUILD_BIN_CD)/dmesg
DMESG_LD  := bin/dmesg/dmesg.ld

$(DMESG_BIN): $(DMESG_SRC) $(DMESG_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/dmesg ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(DMESG_SRC) -o $(BUILD_OBJ)/dmesg_main.o
	$(CC) -m32 -c $(LIBC_START)                      -o $(BUILD_OBJ)/dmesg_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/dmesg_start.o $(BUILD_OBJ)/dmesg_main.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] dmesg compilato: $@"

.PHONY: dmesg
dmesg: dirs $(DMESG_BIN)

# --- /bin/smpprova (solo CD e supporto): i processori in piu' lavorano? ------
SMPPROVA_SRC := bin/smpprova/smpprova.c
SMPPROVA_BIN := $(BUILD_BIN_CD)/smpprova
SMPPROVA_LD  := bin/smpprova/smpprova.ld

$(SMPPROVA_BIN): $(SMPPROVA_SRC) $(SMPPROVA_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/smpprova ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(SMPPROVA_SRC) -o $(BUILD_OBJ)/smpprova_main.o
	$(CC) -m32 -c $(LIBC_START)                         -o $(BUILD_OBJ)/smpprova_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/smpprova_start.o $(BUILD_OBJ)/smpprova_main.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] smpprova compilato: $@"

.PHONY: smpprova
smpprova: dirs $(SMPPROVA_BIN)

# --- /bin/cpu (CD): i processori, e quale processo gira dove (kernel 0.319) --
CPU_SRC := bin/cpu/cpu.c
CPU_BIN := $(BUILD_BIN_CD)/cpu
CPU_LD  := bin/cpu/cpu.ld

$(CPU_BIN): $(CPU_SRC) $(CPU_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/cpu ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(CPU_SRC) -o $(BUILD_OBJ)/cpu_main.o
	$(CC) -m32 -c $(LIBC_START)                         -o $(BUILD_OBJ)/cpu_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/cpu_start.o $(BUILD_OBJ)/cpu_main.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] cpu compilato: $@"

.PHONY: cpu
cpu: dirs $(CPU_BIN)

# --- /bin/aggiungi (solo CD e supporto): copia driver e programmi dal --------
# supporto fatto con `make support` al sistema installato. Vedi bin/aggiungi.
AGGIUNGI_SRC := bin/aggiungi/aggiungi.c
AGGIUNGI_BIN := $(BUILD_BIN_CD)/aggiungi
AGGIUNGI_LD  := bin/aggiungi/aggiungi.ld

$(AGGIUNGI_BIN): $(AGGIUNGI_SRC) $(AGGIUNGI_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/aggiungi ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(AGGIUNGI_SRC) -o $(BUILD_OBJ)/aggiungi_main.o
	$(CC) -m32 -c $(LIBC_START)                      -o $(BUILD_OBJ)/aggiungi_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/aggiungi_start.o $(BUILD_OBJ)/aggiungi_main.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] aggiungi compilato: $@"

.PHONY: aggiungi
aggiungi: dirs $(AGGIUNGI_BIN)

# --- Programma /bin/netdetect (solo CD) ---------------------------------------
# Riconosce le schede di rete chiedendo al server PCI e dice quale driver
# serve. Va in $(BUILD_BIN_CD) e non in $(BUILD_BIN): sul floppy ci
# starebbe (ce ne sono 731 KB liberi), ma il floppy serve ad avviare e a
# installare, e uno strumento di rete senza i driver di rete — che sul
# floppy non ci stanno — non servirebbe a niente una volta li'.
NETDETECT_SRC := bin/netdetect/netdetect.c
NETDETECT_BIN := $(BUILD_BIN_CD)/netdetect
NETDETECT_LD  := bin/netdetect/netdetect.ld

$(NETDETECT_BIN): $(NETDETECT_SRC) $(NETDETECT_LD) $(PCI_DRV_PROTO) $(NET_PROTO) $(RETE_SRC) $(RETE_HDR) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/netdetect ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(NETDETECT_SRC) -o $(BUILD_OBJ)/netdetect_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(RETE_SRC) -o $(BUILD_OBJ)/netdetect_rete.o
	$(CC) -m32 -c $(LIBC_START)                          -o $(BUILD_OBJ)/netdetect_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/netdetect_start.o $(BUILD_OBJ)/netdetect_main.o $(BUILD_OBJ)/netdetect_rete.o $(LIBC_DIN) -o $@
	@echo "[OK] netdetect compilato: $@"

# --- Programma /bin/fdprova (floppy) -----------------------------------------
# La prova passo passo del drive: reset, motore, ricalibratura, spostamenti
# della testina, letture. Sta SUL FLOPPY e non sul CD perche' e' li' che
# serve — su una macchina che si avvia da floppy e da errori di lettura, il
# CD potrebbe non esserci nemmeno.
#
# ! IL LAVORO LO FA IL KERNEL (SYS_FDPROVA): il controller e' suo, e l'IRQ6 ha
# un gestore kernel-space che un programma ring3 non vedrebbe mai. Vedi il
# commento in testa al sorgente.
FDPROVA_SRC := bin/fdprova/fdprova.c
FDPROVA_BIN := $(BUILD_BIN)/fdprova
FDPROVA_LD  := bin/fdprova/fdprova.ld

$(FDPROVA_BIN): $(FDPROVA_SRC) $(FDPROVA_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/fdprova ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(FDPROVA_SRC) -o $(BUILD_OBJ)/fdprova_main.o
	$(CC) -m32 -c $(LIBC_START)                          -o $(BUILD_OBJ)/fdprova_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/fdprova_start.o $(BUILD_OBJ)/fdprova_main.o $(LIBC_DIN) -o $@
	@echo "[OK] fdprova compilato: $@"

# --- Programma /bin/kbprova (CD, e i floppy di diagnostica) --------------------
# La prova passo passo della tastiera. ! DAL 2 OTTOBRE 2026 NON STA PIU' SUL
# FLOPPY NORMALE (decisione dell'utente, per fare spazio): sta sul CD, e i due
# floppy che la usano — diagnostic.img e floppy-verboso.img — se la copiano
# dentro da soli (vedi le loro regole). Li' serve davvero: su una macchina
# che non parte bene, dove il CD potrebbe non esserci. Il lavoro lo fa il kernel (SYS_KBPROVA), che legge l'8042 a tappeto
# e insieme conta gli IRQ1 — due misure diverse, e la differenza fra le due
# dice dove si ferma la catena fra il tasto e il programma.
KBPROVA_SRC := bin/kbprova/kbprova.c
KBPROVA_BIN := $(BUILD_BIN_CD)/kbprova
KBPROVA_LD  := bin/kbprova/kbprova.ld

$(KBPROVA_BIN): $(KBPROVA_SRC) $(KBPROVA_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/kbprova ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(KBPROVA_SRC) -o $(BUILD_OBJ)/kbprova_main.o
	$(CC) -m32 -c $(LIBC_START)                          -o $(BUILD_OBJ)/kbprova_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/kbprova_start.o $(BUILD_OBJ)/kbprova_main.o $(LIBC_DIN) -o $@
	@echo "[OK] kbprova compilato: $@"

.PHONY: kbprova
kbprova: dirs $(KBPROVA_BIN)

# --- /bin/nice: un comando con un'altra priorita' (kernel 0.377, voce 143 D8) ---
NICE_SRC := bin/nice/nice.c
NICE_BIN := $(BUILD_BIN_CD)/nice
NICE_LD  := bin/nice/nice.ld

$(NICE_BIN): $(NICE_SRC) $(NICE_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/nice ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(NICE_SRC) -o $(BUILD_OBJ)/nice_main.o
	$(CC) -m32 -c $(LIBC_START)                          -o $(BUILD_OBJ)/nice_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/nice_start.o $(BUILD_OBJ)/nice_main.o $(LIBC_DIN) -o $@
	@echo "[OK] nice compilato: $@"

.PHONY: nice_prog
nice_prog: dirs $(NICE_BIN)

# --- /bin/renice: la priorita' di un processo che gira (kernel 0.377, voce 143 D8) ---
RENICE_SRC := bin/renice/renice.c
RENICE_BIN := $(BUILD_BIN_CD)/renice
RENICE_LD  := bin/renice/renice.ld

$(RENICE_BIN): $(RENICE_SRC) $(RENICE_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/renice ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(RENICE_SRC) -o $(BUILD_OBJ)/renice_main.o
	$(CC) -m32 -c $(LIBC_START)                          -o $(BUILD_OBJ)/renice_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/renice_start.o $(BUILD_OBJ)/renice_main.o $(LIBC_DIN) -o $@
	@echo "[OK] renice compilato: $@"

.PHONY: renice_prog
renice_prog: dirs $(RENICE_BIN)

# --- /bin/traccia: the syscalls of a command on the serial line (kernel 0.382, voce 144) ---
TRACCIA_SRC := bin/traccia/traccia.c
TRACCIA_BIN := $(BUILD_BIN_CD)/traccia
TRACCIA_LD  := bin/traccia/traccia.ld

$(TRACCIA_BIN): $(TRACCIA_SRC) $(TRACCIA_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/traccia ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(TRACCIA_SRC) -o $(BUILD_OBJ)/traccia_main.o
	$(CC) -m32 -c $(LIBC_START)                          -o $(BUILD_OBJ)/traccia_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/traccia_start.o $(BUILD_OBJ)/traccia_main.o $(LIBC_DIN) -o $@
	@echo "[OK] traccia compilato: $@"

.PHONY: traccia_prog
traccia_prog: dirs $(TRACCIA_BIN)

# --- /bin/ln: hard and symbolic links (kernel 0.382, voce 144) ---
LN_SRC := bin/ln/ln.c
LN_BIN := $(BUILD_BIN_CD)/ln
LN_LD  := bin/ln/ln.ld

$(LN_BIN): $(LN_SRC) $(LN_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/ln ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(LN_SRC) -o $(BUILD_OBJ)/ln_main.o
	$(CC) -m32 -c $(LIBC_START)                          -o $(BUILD_OBJ)/ln_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/ln_start.o $(BUILD_OBJ)/ln_main.o $(LIBC_DIN) -o $@
	@echo "[OK] ln compilato: $@"

.PHONY: ln_prog
ln_prog: dirs $(LN_BIN)

# ! IL BERSAGLIO STA DOPO LE VARIABILI, e ci sono gia' cascato tre volte in
# questo file: con `:=` make espande quando LEGGE la riga, quindi un
# `fdprova: dirs $(FDPROVA_BIN)` scritto piu' su avrebbe $(FDPROVA_BIN) VUOTO —
# il bersaglio esiste, non dipende da niente, e `make fdprova` non compila
# niente senza dare errore.
.PHONY: fdprova
fdprova: dirs $(FDPROVA_BIN)

# =============================================================================
# dist/diagnostic.img — il floppy che si avvia e si esamina da solo
#
# ! ESISTE PERCHE' LA MACCHINA MALATA NON SI PUO' COMANDARE. Il caso per cui
# serve e' quello vero: un drive che sbaglia, una tastiera che non risponde,
# uno schermo e basta. Un'immagine su cui bisogna DIGITARE `fdprova` e' inutile
# proprio li'. Questa parte, esegue la prova da sola e lascia il risultato a
# schermo.
#
# Tre differenze dal floppy normale, e nessuna e' cosmetica:
#
#   verboseboot = 1     il log d'avvio si vede: se il blocco arriva PRIMA
#                       della prova, si legge dove
#   loglevel = 2        ma solo avvisi ed errori. ! CON loglevel 3 LA
#                       DIAGNOSTICA NON SI LEGGE: le righe [INFO] degli altri
#                       processi che continuano ad avviarsi si infilano in
#                       mezzo ai passi, e il testo che si vuole leggere esce
#                       spezzato a meta' riga. Quello che serve qui e' vedere
#                       cosa VA STORTO, e gli errori a livello 2 ci sono tutti
#   autoexec.sh         una riga, `fdprova -s`: la prova parte da sola
#   login spento        `login` chiederebbe una password su una macchina la
#                       cui tastiera potrebbe essere proprio il guasto
#   modules vuoto       ! NIENTE kbd.drv, ed e' necessario: `kbprova` legge il
#                       buffer dell'8042 a tappeto, e due lettori si rubano i
#                       byte a vicenda. Con il driver caricato la prova della
#                       tastiera vedrebbe la meta' dei codici, cioe'
#                       misurerebbe male proprio cio' che deve misurare. Su
#                       questa immagine la tastiera non si usa: le prove
#                       partono da sole
#
# ! SI COSTRUISCE COPIANDO IL FLOPPY, NON RIFACENDOLO. Deve contenere gli
# STESSI file dell'immagine normale: se fosse un'immagine costruita a parte,
# una diagnostica che passa non direbbe niente sull'immagine che poi si usa.
# Cambiano due file di configurazione, e si vede quali.
DIAGNOSTIC_IMG := $(DIST_DIR)/diagnostic.img

$(DIAGNOSTIC_IMG): $(FLOPPY_IMG) $(KBPROVA_BIN)
	@echo "=== Creazione floppy di diagnostica: $@ ==="
	@cp $(FLOPPY_IMG) $@
	@# kbprova non sta sul floppy normale (2 ottobre 2026): qui si'. E il
	@# floppy normale /bin non ce l'ha piu' (@RDBOOT): la si crea.
	@mmd -i $@ ::/bin 2>/dev/null || true
	@mcopy -o -i $@ $(KBPROVA_BIN) ::/bin/kbprova
	@rm -rf $(BUILD_DIR)/diag && mkdir -p $(BUILD_DIR)/diag
	@mtype -i $@ ::/boot/kernel.cfg > $(BUILD_DIR)/diag/kernel.cfg
	@sed -i -e 's/^verboseboot = 0/verboseboot = 1/' \
	        -e 's/^loglevel    = 3/loglevel    = 2/' \
	        -e 's|^login     = \(.*\)/bin/login|# login spento: la tastiera puo essere il guasto\n# login   = \1/bin/login|' \
	        -e 's|^modules     = kbd.*|modules     =|' \
	        -e 's|^kbd         = \(.*\)/dev/kbd.drv|# kbd non si carica: kbprova legge l'"'"'8042 a tappeto\n# kbd       = \1/dev/kbd.drv|' \
	        $(BUILD_DIR)/diag/kernel.cfg
	@mcopy -o -i $@ $(BUILD_DIR)/diag/kernel.cfg ::/boot/kernel.cfg
	@printf 'fdprova -s\nkbprova -s\n' > $(BUILD_DIR)/diag/autoexec.sh
	@mcopy -o -i $@ $(BUILD_DIR)/diag/autoexec.sh ::/boot/autoexec.sh
	@echo "[OK] floppy di diagnostica: $@"
	@echo "     Si avvia ed esegue da solo la prova del DRIVE e quella"
	@echo "     della TASTIERA. Se il log non si scrive, mostra le venti"
	@echo "     righe che contano. Verso la fine chiede di premere dei tasti."

.PHONY: diagnostic
diagnostic: $(DIAGNOSTIC_IMG)

# =============================================================================
# dist/floppy-verboso.img — il floppy NORMALE, che pero' racconta l'avvio
#
# ! DIVERSO DA diagnostic.img, E LE DUE NON SI SOSTITUISCONO. diagnostic.img
# toglie i moduli per poter provare l'hardware senza nessuno di mezzo: e'
# perfetto per chiedere all'8042 come sta, e inutile per capire perche' il
# SISTEMA non funziona — perche' quel sistema li' non e' quello che si usa.
#
# Questo invece e' il floppy vero, con /dev/kbd.drv caricato, e cambia solo
# quanto racconta: il log d'avvio acceso e `kbprova -stato` in coda
# all'autoexec. Serve a rispondere alla domanda che viene prima di tutte le
# altre quando la tastiera non risponde: SU QUALE DELLE DUE STRADE si e'
# finiti. Il TTY e il driver ring3 si escludono a vicenda, e quale delle due
# sia attiva lo si legge solo qui.
FLOPPY_VERBOSO_IMG := $(DIST_DIR)/floppy-verboso.img

$(FLOPPY_VERBOSO_IMG): $(FLOPPY_IMG) $(KBPROVA_BIN)
	@echo "=== Creazione floppy verboso: $@ ==="
	@cp $(FLOPPY_IMG) $@
	@mmd -i $@ ::/bin 2>/dev/null || true
	@mcopy -o -i $@ $(KBPROVA_BIN) ::/bin/kbprova
	@rm -rf $(BUILD_DIR)/verboso && mkdir -p $(BUILD_DIR)/verboso
	@mtype -i $@ ::/boot/kernel.cfg > $(BUILD_DIR)/verboso/kernel.cfg
	@sed -i -e 's/^verboseboot = 0/verboseboot = 1/' $(BUILD_DIR)/verboso/kernel.cfg
	@mcopy -o -i $@ $(BUILD_DIR)/verboso/kernel.cfg ::/boot/kernel.cfg
	@printf 'kbprova -stato\n' > $(BUILD_DIR)/verboso/autoexec.sh
	@mcopy -o -i $@ $(BUILD_DIR)/verboso/autoexec.sh ::/boot/autoexec.sh
	@echo "[OK] floppy verboso: $@"
	@echo "     Il sistema NORMALE, con il log d'avvio acceso e lo stato"
	@echo "     della tastiera stampato in coda: dice su quale delle due"
	@echo "     strade — driver ring3 o ripiego interno — si e' finiti."

.PHONY: floppy-verboso
floppy-verboso: $(FLOPPY_VERBOSO_IMG)

.PHONY: netdetect
netdetect: dirs $(NETDETECT_BIN)

# --- Programma /bin/audio (solo CD) ------------------------------------------
# Trova la scheda audio, la COLLAUDA e scrive il driver in kernel.cfg. Il
# collaudo non e' un abbellimento: un driver audio che si carica senza suonare
# e' il guasto normale, non quello raro. Vedi il commento in testa al file.
AUDIO_BIN_SRC := bin/audio/audio.c
AUDIO_BIN     := $(BUILD_BIN_CD)/audio
AUDIO_BIN_LD  := bin/audio/audio.ld

AUDIO_MP3_SRC := bin/audio/mp3.c
AUDIO_MP3_DIP := bin/audio/mp3.h lib/terze/minimp3/minimp3.h

$(AUDIO_BIN): $(AUDIO_BIN_SRC) $(AUDIO_MP3_SRC) $(AUDIO_MP3_DIP) $(AUDIO_BIN_LD) $(AUDIO_PROTO) $(AUDIO_SRC) $(AUDIO_HDR) $(PCI_DRV_PROTO) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/audio ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/audio -I drivers/pci -c $(AUDIO_BIN_SRC) -o $(BUILD_OBJ)/audio_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/audio -c $(AUDIO_SRC) -o $(BUILD_OBJ)/audio_tab.o
	$(CC) $(CFLAGS_USER) -w -I lib/include -I lib/terze/minimp3 -I bin/audio -c $(AUDIO_MP3_SRC) -o $(BUILD_OBJ)/audio_mp3.o
	$(CC) -m32 -c $(LIBC_START)                          -o $(BUILD_OBJ)/audio_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/audio_start.o $(BUILD_OBJ)/audio_main.o $(BUILD_OBJ)/audio_tab.o $(BUILD_OBJ)/audio_mp3.o $(LIBC_DIN) -o $@
	@echo "[OK] audio compilato: $@"

.PHONY: audio
audio: dirs $(AUDIO_BIN)

# --- Programma /bin/nettest (solo CD) -----------------------------------------
# Prova un driver di rete mandando un frame vero. Usa ARP e non ping
# perche' ARP e' il primo scambio possibile senza avere uno stack: se
# arriva la risposta, scheda, driver e IPC funzionano in entrambi i sensi.
NETTEST_SRC := bin/nettest/nettest.c
NETTEST_BIN := $(BUILD_BIN_CD)/nettest
NETTEST_LD  := bin/nettest/nettest.ld

$(NETTEST_BIN): $(NETTEST_SRC) $(NETTEST_LD) $(NET_PROTO) $(DNS_SRC) $(DNS_HDR) $(RETE_SRC) $(RETE_HDR) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/nettest ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(NETTEST_SRC) -o $(BUILD_OBJ)/nettest_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(RETE_SRC) -o $(BUILD_OBJ)/nettest_rete.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(DNS_SRC)     -o $(BUILD_OBJ)/nettest_dns.o
	$(CC) -m32 -c $(LIBC_START)                         -o $(BUILD_OBJ)/nettest_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/nettest_start.o $(BUILD_OBJ)/nettest_main.o $(BUILD_OBJ)/nettest_dns.o $(BUILD_OBJ)/nettest_rete.o $(LIBC_DIN) -o $@
	@echo "[OK] nettest compilato: $@"

.PHONY: nettest
nettest: dirs $(NETTEST_BIN)

# --- /bin/wifi (solo CD) ------------------------------------------------------
# Le reti senza fili: quali si sentono, a quale attaccarsi, come va.
#
# ! NON CONOSCE NESSUNA SCHEDA, ed e' il punto. Parla il protocollo di
# drivers/net/wifi_proto.h con il servizio 'wifi0', e chi risponde puo' essere
# qualunque driver wireless. La stessa divisione che c'e' fra ip.drv e le
# schede Ethernet: il comando si scrive una volta sola.
#
# ! E SI COLLEGA A exuser PER UNA COSA SOLA: chiedere la password senza
# mostrarla. Quella funzione sta li' perche' la usano login, su e install, e
# rifarla qui vorrebbe dire una seconda implementazione di una cosa che, se
# sbagliata, mostra una password a schermo.
WIFI_SRC := bin/wifi/wifi.c
WIFI_BIN := $(BUILD_BIN_CD)/wifi
WIFI_LD  := bin/wifi/wifi.ld
WIFI_PROTO := drivers/net/wifi_proto.h drivers/net/wifid_proto.h
WIFI_LIB   := lib/wifi.c

$(WIFI_BIN): $(WIFI_SRC) $(WIFI_LD) $(WIFI_PROTO) $(WIFI_LIB) \
             $(EXUSER_SRC) $(EXUSER_HDR) \
             $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/wifi ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I lib/exuser -c $(WIFI_SRC) -o $(BUILD_OBJ)/wifi_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -c $(WIFI_LIB) -o $(BUILD_OBJ)/wifi_nomi.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exuser -I drivers/kbd -c $(EXUSER_SRC) -o $(BUILD_OBJ)/wifi_exuser.o
	$(CC) -m32 -c $(LIBC_START) -o $(BUILD_OBJ)/wifi_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/wifi_start.o $(BUILD_OBJ)/wifi_main.o \
	    $(BUILD_OBJ)/wifi_nomi.o $(BUILD_OBJ)/wifi_exuser.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] wifi compilato: $@"

.PHONY: wifi
wifi: dirs $(WIFI_BIN)

# --- @WIFI (2026-10-14): wifid, the simulated card, the desktop panel ---------
# wifid keeps the saved networks encrypted (AES-GCM) and derives the WPA key
# (PBKDF2-SHA1): lib/excrypt goes in, as in the programs that do TLS.
WIFID_SRC := bin/wifid/wifid.c
WIFID_BIN := $(BUILD_BIN_CD)/wifid
WIFI_CRYPT := lib/excrypt/aes.c lib/excrypt/gcm.c lib/excrypt/sha1.c

# The libc is compiled in (static), not reached through libc.so: wifid stops
# a stale `dhcp &` with kill(), and signals live only in the static libc.
$(WIFID_BIN): $(WIFID_SRC) $(WIFI_PROTO) $(WIFI_LIB) $(WIFI_CRYPT) lib/programma.ld \
              $(LIBC_HDR) $(LIBC_SRC) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/wifid ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I lib/excrypt -c $(WIFID_SRC) -o $(BUILD_OBJ)/wifid_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -c $(WIFI_LIB) -o $(BUILD_OBJ)/wifid_nomi.o
	for f in $(WIFI_CRYPT); do $(CC) $(CFLAGS_USER) -I lib/include -I lib/excrypt -c $$f -o $(BUILD_OBJ)/wifid_$$(basename $$f .c).o || exit 1; done
	$(CC) -m32 -c $(LIBC_START) -o $(BUILD_OBJ)/wifid_start.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC) -o $(BUILD_OBJ)/wifid_libc.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T lib/programma.ld \
	    $(BUILD_OBJ)/wifid_start.o $(BUILD_OBJ)/wifid_main.o $(BUILD_OBJ)/wifid_nomi.o \
	    $(BUILD_OBJ)/wifid_aes.o $(BUILD_OBJ)/wifid_gcm.o $(BUILD_OBJ)/wifid_sha1.o \
	    $(BUILD_OBJ)/wifid_libc.o -o $@
	@echo "[OK] wifid compilato: $@"

.PHONY: wifid
wifid: dirs $(WIFID_BIN)

# --- @EXTASKBAR (2026-10-16): the text status bar and the services' logs -------
EXTASKBAR_SRC := bin/extaskbar/extaskbar.c
EXTASKBAR_BIN := $(BUILD_BIN_CD)/extaskbar

$(EXTASKBAR_BIN): $(EXTASKBAR_SRC) lib/include/extaskbar_abi.h lib/programma.ld \
              $(LIBC_HDR) $(LIBC_SRC) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/extaskbar ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/kbd -c $(EXTASKBAR_SRC) -o $(BUILD_OBJ)/extaskbar_main.o
	$(CC) -m32 -c $(LIBC_START) -o $(BUILD_OBJ)/extaskbar_start.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC) -o $(BUILD_OBJ)/extaskbar_libc.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T lib/programma.ld \
	    $(BUILD_OBJ)/extaskbar_start.o $(BUILD_OBJ)/extaskbar_main.o $(BUILD_OBJ)/extaskbar_libc.o -o $@
	@echo "[OK] extaskbar compilato: $@"

.PHONY: extaskbar
extaskbar: dirs $(EXTASKBAR_BIN)

# The simulated WiFi card for tests (drivers/wifisim): not started by anything.
WIFISIM_SRC := drivers/wifisim/wifisim.c
WIFISIM_OUT := $(BUILD_DRIVERS_CD)/wifisim.drv

$(WIFISIM_OUT): $(WIFISIM_SRC) $(WIFI_PROTO) $(WIFI_LIB) lib/excrypt/sha1.c lib/programma.ld \
                $(LIBC_HDR) $(LIBC_SRC) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione wifisim.drv ==="
	@mkdir -p $(BUILD_DRIVERS_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I lib/excrypt -c $(WIFISIM_SRC) -o $(BUILD_OBJ)/wifisim_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -c $(WIFI_LIB) -o $(BUILD_OBJ)/wifisim_nomi.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/excrypt -c lib/excrypt/sha1.c -o $(BUILD_OBJ)/wifisim_sha1.o
	$(CC) -m32 -c $(LIBC_START) -o $(BUILD_OBJ)/wifisim_start.o
	@# ! STATICO come ogni .drv (verifica-statici): la libc compilata dentro.
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC) -o $(BUILD_OBJ)/wifisim_libc.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T lib/programma.ld \
	    $(BUILD_OBJ)/wifisim_start.o $(BUILD_OBJ)/wifisim_main.o $(BUILD_OBJ)/wifisim_nomi.o \
	    $(BUILD_OBJ)/wifisim_sha1.o $(BUILD_OBJ)/wifisim_libc.o -o $@
	@echo "[OK] wifisim.drv compilato: $@"

.PHONY: wifisim_drv
wifisim_drv: dirs $(WIFISIM_OUT)

# --- /bin/ping e /bin/ipcfg (solo CD) -----------------------------------------
# Client sottili dello stack IP: non conoscono ICMP ne' ARP, mandano un
# messaggio a /dev/ip.drv e stampano la risposta. Il protocollo sta tutto
# nello stack, che e' un processo a se'.
PING_SRC  := bin/ping/ping.c
PING_BIN  := $(BUILD_BIN_CD)/ping
PING_LD   := bin/ping/ping.ld

$(PING_BIN): $(PING_SRC) $(PING_LD) $(IP_PROTO) $(DNS_SRC) $(DNS_HDR) $(RETE_SRC) $(RETE_HDR) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/ping ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(PING_SRC) -o $(BUILD_OBJ)/ping_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(RETE_SRC) -o $(BUILD_OBJ)/ping_rete.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(DNS_SRC)  -o $(BUILD_OBJ)/ping_dns.o
	$(CC) -m32 -c $(LIBC_START)                        -o $(BUILD_OBJ)/ping_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/ping_start.o $(BUILD_OBJ)/ping_main.o $(BUILD_OBJ)/ping_dns.o $(BUILD_OBJ)/ping_rete.o $(LIBC_DIN) -o $@
	@echo "[OK] ping compilato: $@"

.PHONY: ping
ping: dirs $(PING_BIN)

IPCFG_SRC := bin/ipcfg/ipcfg.c
IPCFG_BIN := $(BUILD_BIN_CD)/ipcfg
IPCFG_LD  := bin/ipcfg/ipcfg.ld

$(IPCFG_BIN): $(IPCFG_SRC) $(IPCFG_LD) $(IP_PROTO) $(DNS_SRC) $(DNS_HDR) $(RETE_SRC) $(RETE_HDR) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/ipcfg ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(IPCFG_SRC) -o $(BUILD_OBJ)/ipcfg_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(RETE_SRC) -o $(BUILD_OBJ)/ipcfg_rete.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(DNS_SRC)   -o $(BUILD_OBJ)/ipcfg_dns.o
	$(CC) -m32 -c $(LIBC_START)                         -o $(BUILD_OBJ)/ipcfg_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/ipcfg_start.o $(BUILD_OBJ)/ipcfg_main.o $(BUILD_OBJ)/ipcfg_dns.o $(BUILD_OBJ)/ipcfg_rete.o $(LIBC_DIN) -o $@
	@echo "[OK] ipcfg compilato: $@"

.PHONY: ipcfg
ipcfg: dirs $(IPCFG_BIN)

# --- /bin/dhcp (solo CD) ------------------------------------------------------
# Client DHCP. E' un PROGRAMMA e non un pezzo dello stack: DHCP sta sopra
# UDP come un client DNS, e un errore qui fa fallire un comando invece di
# spegnere la rete.
DHCP_SRC := bin/dhcp/dhcp.c
DHCP_BIN := $(BUILD_BIN_CD)/dhcp
DHCP_LD  := bin/dhcp/dhcp.ld

$(DHCP_BIN): $(DHCP_SRC) $(DHCP_LD) $(IP_PROTO) $(RETE_SRC) $(RETE_HDR) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/dhcp ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(DHCP_SRC) -o $(BUILD_OBJ)/dhcp_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(RETE_SRC) -o $(BUILD_OBJ)/dhcp_rete.o
	$(CC) -m32 -c $(LIBC_START)                        -o $(BUILD_OBJ)/dhcp_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/dhcp_start.o $(BUILD_OBJ)/dhcp_main.o $(BUILD_OBJ)/dhcp_rete.o $(LIBC_DIN) -o $@
	@echo "[OK] dhcp compilato: $@"

.PHONY: dhcp
dhcp: dirs $(DHCP_BIN)

# --- /bin/host (solo CD) ------------------------------------------------------
# Interroga il DNS. Esiste per poter provare il risolutore DA SOLO: quando
# `ping nome` non funziona, la domanda e' se sia rotto il ping o il DNS.
HOST_SRC := bin/host/host.c
HOST_BIN := $(BUILD_BIN_CD)/host
HOST_LD  := bin/host/host.ld

$(HOST_BIN): $(HOST_SRC) $(HOST_LD) $(IP_PROTO) $(DNS_SRC) $(DNS_HDR) $(RETE_SRC) $(RETE_HDR) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/host ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(HOST_SRC) -o $(BUILD_OBJ)/host_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(RETE_SRC) -o $(BUILD_OBJ)/host_rete.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(DNS_SRC)  -o $(BUILD_OBJ)/host_dns.o
	$(CC) -m32 -c $(LIBC_START)                        -o $(BUILD_OBJ)/host_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/host_start.o $(BUILD_OBJ)/host_main.o $(BUILD_OBJ)/host_dns.o $(BUILD_OBJ)/host_rete.o $(LIBC_DIN) -o $@
	@echo "[OK] host compilato: $@"

.PHONY: host
host: dirs $(HOST_BIN)

# --- /bin/tcptest (solo CD) ---------------------------------------------------
# Sta a TCP come nettest sta al driver: prova UN livello per volta. Quando
# il client FTP non funzionera', la domanda sara' se sia rotto FTP o TCP.
TCPTEST_SRC := bin/tcptest/tcptest.c
TCPTEST_BIN := $(BUILD_BIN_CD)/tcptest
TCPTEST_LD  := bin/tcptest/tcptest.ld

$(TCPTEST_BIN): $(TCPTEST_SRC) $(TCPTEST_LD) $(IP_PROTO) $(DNS_SRC) $(DNS_HDR) $(RETE_SRC) $(RETE_HDR) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/tcptest ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(TCPTEST_SRC) -o $(BUILD_OBJ)/tcptest_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(DNS_SRC)  -o $(BUILD_OBJ)/tcptest_dns.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(RETE_SRC) -o $(BUILD_OBJ)/tcptest_rete.o
	$(CC) -m32 -c $(LIBC_START)                        -o $(BUILD_OBJ)/tcptest_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/tcptest_start.o $(BUILD_OBJ)/tcptest_main.o $(BUILD_OBJ)/tcptest_dns.o \
	    $(BUILD_OBJ)/tcptest_rete.o $(LIBC_DIN) -o $@
	@echo "[OK] tcptest compilato: $@"

.PHONY: tcptest
tcptest: dirs $(TCPTEST_BIN)

# --- /bin/tcpserv (solo CD) ---------------------------------------------------
# Sta a listen/accept come tcptest sta a connect: prova il lato che ASPETTA.
# Rimanda indietro quello che riceve, e un'eco prova in un colpo solo che la
# stretta di mano passiva e' finita, che i dati arrivano nel verso giusto e che
# la risposta esce dalla connessione giusta.
TCPSERV_SRC := bin/tcpserv/tcpserv.c
TCPSERV_BIN := $(BUILD_BIN_CD)/tcpserv
TCPSERV_LD  := bin/tcpserv/tcpserv.ld

$(TCPSERV_BIN): $(TCPSERV_SRC) $(TCPSERV_LD) $(IP_PROTO) $(RETE_SRC) $(RETE_HDR) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/tcpserv ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(TCPSERV_SRC) -o $(BUILD_OBJ)/tcpserv_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(RETE_SRC) -o $(BUILD_OBJ)/tcpserv_rete.o
	$(CC) -m32 -c $(LIBC_START)                        -o $(BUILD_OBJ)/tcpserv_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/tcpserv_start.o $(BUILD_OBJ)/tcpserv_main.o \
	    $(BUILD_OBJ)/tcpserv_rete.o $(LIBC_DIN) -o $@
	@echo "[OK] tcpserv compilato: $@"

.PHONY: tcpserv
tcpserv: dirs $(TCPSERV_BIN)

# --- /bin/telnetd (solo CD) ---------------------------------------------------
# Il servitore: accetta una connessione, apre un pty, ci mette login o la
# shell, e fa passare i byte. Non e' un pezzo nuovo — e' l'assemblaggio di
# listen/accept, del pty e di login, che esistono gia' e sono gia' provati.
TELNETD_SRC := bin/telnetd/telnetd.c
TELNETD_BIN := $(BUILD_BIN_CD)/telnetd
TELNETD_LD  := bin/telnetd/telnetd.ld

# ! STATICO (20 novembre 2026): per ogni connessione si rilancia /bin/telnetd,
# e fra un aggiornamento e il riavvio ld-exos.so e' gia' nuovo col kernel
# vecchio: telnetd dinamico cadeva a EIP 0 e nessuno entrava piu' da fuori.
$(TELNETD_BIN): $(TELNETD_SRC) $(TELNETD_LD) $(IP_PROTO) $(RETE_SRC) $(RETE_HDR) lib/programma.ld $(LIBC_HDR) $(LIBC_SRC) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/telnetd ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(TELNETD_SRC) -o $(BUILD_OBJ)/telnetd_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(RETE_SRC) -o $(BUILD_OBJ)/telnetd_rete.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)                -o $(BUILD_OBJ)/telnetd_libc.o
	$(CC) -m32 -c $(LIBC_START)                        -o $(BUILD_OBJ)/telnetd_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T lib/programma.ld \
	    $(BUILD_OBJ)/telnetd_start.o $(BUILD_OBJ)/telnetd_main.o \
	    $(BUILD_OBJ)/telnetd_rete.o $(BUILD_OBJ)/telnetd_libc.o -o $@
	@echo "[OK] telnetd compilato: $@"

.PHONY: telnetd
telnetd: dirs $(TELNETD_BIN)

# --- ExCrypt: la matematica di una sessione cifrata ----------------------------
#
# ! NON E' UNA LIBRERIA CONDIVISA, E NON PER PIGRIZIA: la usano due programmi
# (crypttest e il servitore ssh), e sono i due che devono funzionare quando il
# resto non funziona. Una .so in piu' vuol dire un file in piu' da avere al
# posto giusto perche' una connessione cifrata parta — e il giorno che manca,
# il messaggio parla di simboli, non di crittografia.
# ! L'ORDINE NON CONTA MA IL NUMERO SI': le regole che collegano questi file
# li nominano uno per uno (crypttest_c1..cN, sshd_c1..cN), e aggiungerne uno
# qui senza aggiungere la riga la' da' un simbolo mancante al collegamento —
# rumoroso, per fortuna, e non silenzioso.
#
# ! aes.c E sha1.c SONO ARRIVATI COL Wi-Fi. WPA2 e' AES-CCM e le chiavi si
# derivano con PBKDF2-HMAC-SHA1: senza quei due non esiste una rete senza fili
# protetta. SHA-1 e' rotto e lo si scrive lo stesso — il perche', e perche' non
# contraddice il rifiuto di SHA-1 nei certificati, sta in sha1.c.
EXCRYPT_SRC := lib/excrypt/chacha20.c lib/excrypt/poly1305.c \
               lib/excrypt/fe25519.c lib/excrypt/x25519.c \
               lib/excrypt/sha512.c lib/excrypt/ed25519.c \
               lib/excrypt/aes.c lib/excrypt/sha1.c lib/excrypt/gcm.c \
               lib/excrypt/p256.c
EXCRYPT_HDR := lib/excrypt/excrypt.h lib/excrypt/fe25519.h

# --- /bin/crypttest (solo CD) -------------------------------------------------
# I vettori degli RFC girati sulla macchina vera: a terra la stessa matematica
# gira su x86-64, qui su i386 con gli interi a 64 bit emulati.
# --- /bin/filiprova: la prova dei fili ---------------------------------------
#
# ! NON PROVA SOLO CHE IL CONTO TORNI, e la differenza conta: un contatore
# protetto viene giusto anche se i fili fossero finti — cioe' se thread_crea
# eseguisse la funzione nel chiamante. Percio' il programma conta anche quante
# volte il testimone passa di mano, che senza concorrenza vera sarebbe zero.
FILIPROVA_SRC := bin/filiprova/filiprova.c
FILIPROVA_BIN := $(BUILD_BIN_CD)/filiprova
FILIPROVA_LD  := bin/filiprova/filiprova.ld

$(FILIPROVA_BIN): $(FILIPROVA_SRC) $(FILIPROVA_LD) \
                  $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/filiprova ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(FILIPROVA_SRC) -o $(BUILD_OBJ)/filiprova_main.o
	$(CC) -m32 -c $(LIBC_START) -o $(BUILD_OBJ)/filiprova_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/filiprova_start.o $(BUILD_OBJ)/filiprova_main.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] filiprova compilato: $@"

.PHONY: filiprova
filiprova: dirs $(FILIPROVA_BIN)

CRYPTTEST_SRC := bin/crypttest/crypttest.c
CRYPTTEST_BIN := $(BUILD_BIN_CD)/crypttest
CRYPTTEST_LD  := bin/crypttest/crypttest.ld

$(CRYPTTEST_BIN): $(CRYPTTEST_SRC) $(CRYPTTEST_LD) $(EXCRYPT_SRC) $(EXCRYPT_HDR) \
                  $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/crypttest ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/excrypt -c $(CRYPTTEST_SRC) -o $(BUILD_OBJ)/crypttest_main.o
	@n=0; for f in $(EXCRYPT_SRC); do \
	    n=$$((n+1)); \
	    $(CC) $(CFLAGS_USER) -I lib/include -I lib/excrypt -c $$f -o $(BUILD_OBJ)/crypttest_c$$n.o || exit 1; \
	 done
	$(CC) -m32 -c $(LIBC_START) -o $(BUILD_OBJ)/crypttest_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/crypttest_start.o $(BUILD_OBJ)/crypttest_main.o \
	    $(BUILD_OBJ)/crypttest_c1.o $(BUILD_OBJ)/crypttest_c2.o \
	    $(BUILD_OBJ)/crypttest_c3.o $(BUILD_OBJ)/crypttest_c4.o \
	    $(BUILD_OBJ)/crypttest_c5.o $(BUILD_OBJ)/crypttest_c6.o \
	    $(BUILD_OBJ)/crypttest_c7.o $(BUILD_OBJ)/crypttest_c8.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] crypttest compilato: $@"

.PHONY: crypttest
crypttest: dirs $(CRYPTTEST_BIN)

# --- /bin/sshd (solo CD) ------------------------------------------------------
# telnetd con la crittografia in mezzo: accettare, aprire un pty, avviare login
# e far passare i byte e' lo stesso lavoro gia' provato in chiaro. Quello che
# cambia sta fra la connessione e i byte, ed e' ExCrypt.
SSHD_SRC := bin/sshd/sshd.c
SSHD_BIN := $(BUILD_BIN_CD)/sshd
SSHD_LD  := bin/sshd/sshd.ld

$(SSHD_BIN): $(SSHD_SRC) $(SSHD_LD) $(IP_PROTO) $(RETE_SRC) $(RETE_HDR) \
             $(EXCRYPT_SRC) $(EXCRYPT_HDR) \
             lib/programma.ld $(LIBC_HDR) $(LIBC_SRC) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/sshd ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/excrypt -I drivers/net -I drivers/pci -c $(SSHD_SRC) -o $(BUILD_OBJ)/sshd_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(RETE_SRC) -o $(BUILD_OBJ)/sshd_rete.o
	@n=0; for f in $(EXCRYPT_SRC); do \
	    n=$$((n+1)); \
	    $(CC) $(CFLAGS_USER) -I lib/include -I lib/excrypt -c $$f -o $(BUILD_OBJ)/sshd_c$$n.o || exit 1; \
	 done
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC) -o $(BUILD_OBJ)/sshd_libc.o
	$(CC) -m32 -c $(LIBC_START) -o $(BUILD_OBJ)/sshd_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T lib/programma.ld \
	    $(BUILD_OBJ)/sshd_start.o $(BUILD_OBJ)/sshd_main.o $(BUILD_OBJ)/sshd_rete.o \
	    $(BUILD_OBJ)/sshd_c1.o $(BUILD_OBJ)/sshd_c2.o $(BUILD_OBJ)/sshd_c3.o \
	    $(BUILD_OBJ)/sshd_c4.o $(BUILD_OBJ)/sshd_c5.o $(BUILD_OBJ)/sshd_c6.o \
	    $(BUILD_OBJ)/sshd_c7.o $(BUILD_OBJ)/sshd_c8.o \
	    $(BUILD_OBJ)/sshd_libc.o -o $@
	@echo "[OK] sshd compilato: $@"

.PHONY: sshd
sshd: dirs $(SSHD_BIN)

# --- /bin/ftp (solo CD) -------------------------------------------------------
# The ftp shell, FTP and FTPS (17 October 2026). The client is lib/exftp,
# shared with ftpswap and netspeed; FTPS is exhttp's TLS, through the stub
# (exhttp.so is loaded only when FTPS is used); exuser asks the password
# without echo.
EXFTP_SRC := lib/exftp/exftp.c
EXFTP_HDR := lib/exftp/exftp.h

FTP_SRC := bin/ftp/ftp.c
FTP_BIN := $(BUILD_BIN_CD)/ftp
FTP_LD  := bin/ftp/ftp.ld

$(FTP_BIN): $(FTP_SRC) $(FTP_LD) $(EXFTP_SRC) $(EXFTP_HDR) $(EXHTTP_SO) $(EXHTTP_HDR) \
            $(EXUSER_SRC) $(EXUSER_HDR) $(IP_PROTO) $(DNS_SRC) $(DNS_HDR) $(RETE_SRC) $(RETE_HDR) \
            $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/ftp ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exftp -I lib/exhttp -I lib/exuser -I drivers/net -I drivers/pci -c $(FTP_SRC)  -o $(BUILD_OBJ)/ftp_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exftp -I lib/exhttp -I drivers/net -I drivers/pci -c $(EXFTP_SRC) -o $(BUILD_OBJ)/ftp_exftp.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exuser -I drivers/kbd -c $(EXUSER_SRC) -o $(BUILD_OBJ)/ftp_exuser.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(DNS_SRC)  -o $(BUILD_OBJ)/ftp_dns.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(RETE_SRC) -o $(BUILD_OBJ)/ftp_rete.o
	$(CC) -m32 -c $(LIBC_START)                        -o $(BUILD_OBJ)/ftp_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/ftp_start.o $(BUILD_OBJ)/ftp_main.o $(BUILD_OBJ)/ftp_exftp.o \
	    $(EXHTTP_SO) $(BUILD_OBJ)/ftp_exuser.o $(BUILD_OBJ)/ftp_dns.o \
	    $(BUILD_OBJ)/ftp_rete.o $(LIBC_DIN) -o $@
	@echo "[OK] ftp compilato: $@"

.PHONY: ftp
ftp: dirs $(FTP_BIN)

# --- /bin/ftpswap (solo CD) ---------------------------------------------------
# Tiene allineata una directory con un server FTP. Usa lib/exftp, il client
# FTP condiviso (con /bin/ftp e netspeed). Plain FTP only: no TLS function is
# passed, so exhttp is not linked (exhttp.h is read for the transport type).

FTPSWAP_SRC := bin/ftpswap/ftpswap.c
FTPSWAP_BIN := $(BUILD_BIN_CD)/ftpswap
FTPSWAP_LD  := bin/ftpswap/ftpswap.ld

$(FTPSWAP_BIN): $(FTPSWAP_SRC) $(FTPSWAP_LD) $(EXFTP_SRC) $(EXFTP_HDR) $(IP_PROTO) \
                $(DNS_SRC) $(DNS_HDR) $(RETE_SRC) $(RETE_HDR) $(LIBC_HDR) \
                $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/ftpswap ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exftp -I lib/exhttp -I drivers/net -I drivers/pci -c $(FTPSWAP_SRC) -o $(BUILD_OBJ)/ftpswap_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exftp -I lib/exhttp -I drivers/net -I drivers/pci -c $(EXFTP_SRC)   -o $(BUILD_OBJ)/ftpswap_exftp.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(DNS_SRC)  -o $(BUILD_OBJ)/ftpswap_dns.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(RETE_SRC) -o $(BUILD_OBJ)/ftpswap_rete.o
	$(CC) -m32 -c $(LIBC_START)                        -o $(BUILD_OBJ)/ftpswap_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/ftpswap_start.o $(BUILD_OBJ)/ftpswap_main.o \
	    $(BUILD_OBJ)/ftpswap_exftp.o $(BUILD_OBJ)/ftpswap_dns.o \
	    $(BUILD_OBJ)/ftpswap_rete.o $(LIBC_DIN) -o $@
	@echo "[OK] ftpswap compilato: $@"

.PHONY: ftpswap
ftpswap: dirs $(FTPSWAP_BIN)

# --- /bin/soccorso (solo CD) --------------------------------------------------
# ! QUESTO SI COLLEGA CON LA libc DENTRO, NON CON I PONTI, e non e' una svista:
# e' l'unico programma che deve partire quando /lib/libc.so e' sbagliata o non
# c'e'. Vedi la testa di bin/soccorso/soccorso.c: se dipendesse dalla libreria
# condivisa dipenderebbe proprio da cio' che deve riparare. Stessa forma dei
# driver, che per la stessa ragione compilano lib/libc.c dentro di se'.
SOCCORSO_SRC := bin/soccorso/soccorso.c
SOCCORSO_BIN := $(BUILD_BIN_CD)/soccorso
SOCCORSO_LD  := bin/soccorso/soccorso.ld

$(SOCCORSO_BIN): $(SOCCORSO_SRC) $(SOCCORSO_LD) $(LIBC_SRC) $(LIBC_HDR) $(IP_PROTO) \
                 $(DNS_SRC) $(DNS_HDR) $(RETE_SRC) $(RETE_HDR) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/soccorso (statico) ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(SOCCORSO_SRC) -o $(BUILD_OBJ)/soccorso_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(DNS_SRC)  -o $(BUILD_OBJ)/soccorso_dns.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(RETE_SRC) -o $(BUILD_OBJ)/soccorso_rete.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)                -o $(BUILD_OBJ)/soccorso_libc.o
	$(CC) -m32 -c $(LIBC_START)                        -o $(BUILD_OBJ)/soccorso_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(SOCCORSO_LD) \
	    $(BUILD_OBJ)/soccorso_start.o $(BUILD_OBJ)/soccorso_main.o \
	    $(BUILD_OBJ)/soccorso_dns.o $(BUILD_OBJ)/soccorso_rete.o \
	    $(BUILD_OBJ)/soccorso_libc.o -o $@
	@echo "[OK] soccorso compilato: $@"

.PHONY: soccorso
soccorso: dirs $(SOCCORSO_BIN)

# --- /bin/scarica: prende una pagina da un URL (solo CD) ---------------------
#
# ! ESISTE PER PROVARE L'HTTP PRIMA CHE CI SIA UN BROWSER. Fra «i conti sulle
# intestazioni tornano» e «si vede una pagina» ci sono l'impaginazione e il
# disegno: un difetto dell'HTTP li' dentro si confonderebbe con un difetto loro.
#
# ! exhttp NON E' ANCORA UNA LIBRERIA CONDIVISA, e il criterio e' sempre lo
# stesso: una .so conviene quando gli utenti sono due. Oggi e' uno. L'indirizzo
# 0x05400000 e' riservato, e la divisione del codice e' gia' quella giusta —
# http.c non tocca la rete, exhttp.c non conosce il trasporto — quindi il
# giorno del browser e' una regola di Makefile, non una riscrittura.
SCARICA_SRC := bin/scarica/scarica.c
# --- /bin/senderror (solo CD) -------------------------------------------------
#
# ! PORTARE VIA UN FILE DA UNA MACCHINA DI PROVA E' LA PARTE DIFFICILE, ed e'
# il motivo per cui questo programma esiste. `sis900.drv -debug` scrive un
# referto di duecento righe; farlo arrivare a chi deve leggerlo voleva dire
# una chiavetta e un viaggio. La rete invece attraversa le stanze: un POST e
# venti righe di PHP dall'altra parte. Vedi tools/netinst/report/.
SENDERROR_SRC := bin/senderror/senderror.c
SENDERROR_BIN := $(BUILD_BIN_CD)/senderror
SENDERROR_LD  := bin/senderror/senderror.ld

$(SENDERROR_BIN): $(SENDERROR_SRC) $(SENDERROR_LD) $(EXHTTP_SO) $(EXHTTP_HDR) \
                  $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/senderror ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exhttp -I drivers/net -c $(SENDERROR_SRC) -o $(BUILD_OBJ)/senderror_main.o
	$(CC) -m32 -c $(LIBC_START)                        -o $(BUILD_OBJ)/senderror_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/senderror_start.o $(BUILD_OBJ)/senderror_main.o \
	    $(EXHTTP_SO) \
	    $(LIBC_DIN) -o $@
	@echo "[OK] senderror compilato: $@"

.PHONY: senderror
senderror: dirs $(SENDERROR_BIN)

# --- /bin/netspeed (solo CD) -------------------------------------------------
# The network measured both ways (16-17 October 2026): -makeserver puts a
# generated index.php on a web site by FTP/FTPS, -test measures against it.
# Built as senderror, with the same exhttp stub, plus exuser for the hidden
# FTP password.
NETSPEED_SRC := bin/netspeed/netspeed.c
NETSPEED_BIN := $(BUILD_BIN_CD)/netspeed
NETSPEED_LD  := bin/netspeed/netspeed.ld

$(NETSPEED_BIN): $(NETSPEED_SRC) $(NETSPEED_LD) $(EXHTTP_SO) $(EXHTTP_HDR) $(EXUSER_SRC) $(EXUSER_HDR) \
                 $(EXFTP_SRC) $(EXFTP_HDR) $(IP_PROTO) $(DNS_SRC) $(DNS_HDR) $(RETE_SRC) $(RETE_HDR) \
                 $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/netspeed ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exhttp -I lib/exftp -I lib/exuser -I drivers/net -c $(NETSPEED_SRC) -o $(BUILD_OBJ)/netspeed_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exftp -I lib/exhttp -I drivers/net -I drivers/pci -c $(EXFTP_SRC) -o $(BUILD_OBJ)/netspeed_exftp.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exuser -I drivers/kbd -c $(EXUSER_SRC) -o $(BUILD_OBJ)/netspeed_exuser.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(DNS_SRC)  -o $(BUILD_OBJ)/netspeed_dns.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -I drivers/pci -c $(RETE_SRC) -o $(BUILD_OBJ)/netspeed_rete.o
	$(CC) -m32 -c $(LIBC_START)                        -o $(BUILD_OBJ)/netspeed_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/netspeed_start.o $(BUILD_OBJ)/netspeed_main.o \
	    $(BUILD_OBJ)/netspeed_exftp.o $(EXHTTP_SO) $(BUILD_OBJ)/netspeed_exuser.o \
	    $(BUILD_OBJ)/netspeed_dns.o $(BUILD_OBJ)/netspeed_rete.o \
	    $(LIBC_DIN) -o $@
	@echo "[OK] netspeed compilato: $@"

.PHONY: netspeed
netspeed: dirs $(NETSPEED_BIN)

SCARICA_BIN := $(BUILD_BIN_CD)/scarica
SCARICA_LD  := bin/scarica/scarica.ld

$(SCARICA_BIN): $(SCARICA_SRC) $(SCARICA_LD) $(EXHTTP_SO) $(EXHTTP_HDR) \
 $(EXLIB_HDR) \
                $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/scarica ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exhttp -I drivers/net -c $(SCARICA_SRC)  -o $(BUILD_OBJ)/scarica_main.o
	$(CC) -m32 -c $(LIBC_START)                        -o $(BUILD_OBJ)/scarica_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/scarica_start.o $(BUILD_OBJ)/scarica_main.o \
	    $(EXHTTP_SO) \
	    $(LIBC_DIN) -o $@
	@echo "[OK] scarica compilato: $@"

.PHONY: scarica
scarica: dirs $(SCARICA_BIN)

# --- /bin/telnet: sessione interattiva su TCP (solo CD) ----------------------
# 0.002 (voce 167): termios, poll() and a socket - it works in any terminal,
# the console, the ExWin terminal, a telnetd or sshd session - and TLS
# (telnets) with the same client as netupdate, compiled in as there. Four
# files: telnet.c (options, address book, cache, loop, menu), protocollo.c,
# schermo.c (code pages, ANSI, BBS), cifrato.c (TLS).
TELNET_SRC := bin/telnet/telnet.c bin/telnet/protocollo.c bin/telnet/schermo.c bin/telnet/zmodem.c bin/telnet/xmodem.c bin/telnet/cifrato.c
TELNET_HDR := bin/telnet/telnet.h
TELNET_BIN := $(BUILD_BIN_CD)/telnet
TELNET_LD  := bin/telnet/telnet.ld

$(TELNET_BIN): $(TELNET_SRC) $(TELNET_HDR) $(TELNET_LD) $(EXTLS_CLIENT) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/telnet ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	@for f in $(TELNET_SRC); do \
	    $(CC) $(CFLAGS_USER) -I lib/include $(EXTLS_INC) -c $$f \
	        -o $(BUILD_OBJ)/telnet_$$(basename $$f .c).o || exit 1; \
	done
	@for f in $(EXTLS_CLIENT); do \
	    $(CC) $(CFLAGS_USER) -I lib/include $(EXTLS_INC) -c $$f \
	        -o $(BUILD_OBJ)/telnet_tls_$$(basename $$f .c).o || exit 1; \
	done
	$(CC) -m32 -c $(LIBC_START)                        -o $(BUILD_OBJ)/telnet_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/telnet_start.o \
	    $(foreach f,$(TELNET_SRC),$(BUILD_OBJ)/telnet_$(basename $(notdir $(f))).o) \
	    $(foreach f,$(EXTLS_CLIENT),$(BUILD_OBJ)/telnet_tls_$(basename $(notdir $(f))).o) \
	    $(LIBC_DIN) -o $@
	@echo "[OK] telnet compilato: $@"

.PHONY: telnet
telnet: dirs $(TELNET_BIN)

.PHONY: stack
stack: dirs $(STACK_BIN)

.PHONY: ps_prog kill_prog
ps_prog: dirs $(PS_BIN)
kill_prog: dirs $(KILL_BIN)

.PHONY: usb_prog
usb_prog: dirs $(USB_BIN)

.PHONY: mem
mem: dirs $(MEM_BIN)

# --- Programma utente /bin/textline -------------------------------------------
# Editor di testo lineare (stile edlin). Stesso schema di /bin/ls: usa la
# libc del progetto, compilata e linkata insieme al sorgente.
TEXTLINE_SRC := bin/textline/textline.c
TEXTLINE_BIN := $(BUILD_BIN)/textline
TEXTLINE_LD  := bin/textline/textline.ld

$(TEXTLINE_BIN): $(TEXTLINE_SRC) $(TEXTLINE_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/textline ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(TEXTLINE_SRC) -o $(BUILD_OBJ)/textline_main.o
	$(CC) -m32 -c $(LIBC_START)                            -o $(BUILD_OBJ)/textline_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/textline_start.o \
	    $(BUILD_OBJ)/textline_main.o  \
	    $(LIBC_DIN)  \
	    -o $@
	@echo "[OK] textline compilato: $@"

.PHONY: textline
textline: dirs $(TEXTLINE_BIN)

# --- Programma utente /bin/gfedit ---------------------------------------------
# Editor di testo a schermo intero, riscrittura per EX-OS di GF_TEXTEDITOR.
#
# Unico programma utente compilato da PIU' unita' di traduzione: sono 3000
# righe divise per compito (terminale, buffer, disco, sintassi, interfaccia,
# editing, avvio) e tenerle in un file solo renderebbe illeggibile ognuna.
# Lo schema di link resta quello di tutti gli altri — start.S, gli oggetti
# del programma, la libc del progetto — solo con piu' oggetti in mezzo.
#
# -I drivers/kbd serve per kbd_proto.h: l'editor parla DIRETTAMENTE al
# servizio tastiera via IPC per avere i tasti uno per uno invece che una
# riga alla volta, ed e' quell'header il contratto fra le due parti. E' lo
# stesso motivo per cui la stessa -I sta gia' nelle CFLAGS del kernel (la
# usa il TTY, che di quel servizio e' l'altro cliente).
GFEDIT_DIR  := bin/gfedit
GFEDIT_SRC  := $(GFEDIT_DIR)/gf_main.c   \
               $(GFEDIT_DIR)/gf_term.c   \
               $(GFEDIT_DIR)/gf_buffer.c \
               $(GFEDIT_DIR)/gf_fileio.c \
               $(GFEDIT_DIR)/gf_syntax.c \
               $(GFEDIT_DIR)/gf_ui.c     \
               $(GFEDIT_DIR)/gf_edit.c
GFEDIT_HDR  := $(GFEDIT_DIR)/gfedit.h drivers/kbd/kbd_proto.h lib/include/libc.h
GFEDIT_OBJ  := $(patsubst $(GFEDIT_DIR)/%.c,$(BUILD_OBJ)/gfedit_%.o,$(GFEDIT_SRC))
# ! gfedit NON STA PIU' SUL FLOPPY, DAL 16 SETTEMBRE 2026, ed e' una questione
# di spazio misurata e non di gusto. L'immagine FAT12 da 1,44 MB era scesa a
# 3072 byte liberi, e gfedit ne occupa 60236 — piu' del doppio di quanto
# lasciassero liberi tutti gli altri messi insieme.
#
# ! E SI E' TOLTO LUI E NON textline, benche' textline sia piu' povero: gfedit
# ha bisogno di /dev/kbd.drv per avere i tasti uno per uno, e quando quel
# servizio non c'e' RIMANDA GIA' A textline da solo. Togliere il pavimento per
# tenere il piano di sopra avrebbe lasciato un floppy su cui, in soccorso,
# certe volte non si puo' correggere una riga di kernel.cfg. E textline sono
# 18184 byte contro 60236: si sarebbe pagato tre volte tanto per averne un
# terzo.
#
# Sul CD e su ogni sistema installato gfedit c'e' come prima: cambia soltanto
# la directory di uscita, che e' cio' che mkfloppy.sh guarda (copia tutto
# build/bin/*, e build/bin-cd/ non lo tocca).
GFEDIT_BIN  := $(BUILD_BIN_CD)/gfedit
GFEDIT_LD   := $(GFEDIT_DIR)/gfedit.ld

$(BUILD_OBJ)/gfedit_%.o: $(GFEDIT_DIR)/%.c $(GFEDIT_HDR)
	@mkdir -p $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I $(GFEDIT_DIR) -I drivers/kbd -c $< -o $@

$(GFEDIT_BIN): $(GFEDIT_OBJ) $(GFEDIT_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/gfedit ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) -m32 -c $(LIBC_START)         -o $(BUILD_OBJ)/gfedit_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/gfedit_start.o \
	    $(GFEDIT_OBJ)               \
	    $(LIBC_DIN)  \
	    -o $@
	@echo "[OK] gfedit compilato: $@"

.PHONY: gfedit
gfedit: dirs $(GFEDIT_BIN)

# --- Programma utente /bin/install --------------------------------------------
INSTALL_SRC := bin/install/install.c
INSTALL_BIN := $(BUILD_BIN)/install
INSTALL_LD  := bin/install/install.ld

$(INSTALL_BIN): $(INSTALL_SRC) $(EXUSER_SRC) $(EXUSER_HDR) $(INSTALL_LD) \
                $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/install ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exuser -I drivers/kbd -c $(INSTALL_SRC) -o $(BUILD_OBJ)/install_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I lib/exuser -I drivers/kbd -c $(EXUSER_SRC) -o $(BUILD_OBJ)/install_user.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)                   -o $(BUILD_OBJ)/install_libc.o
	$(CC) -m32 -c $(LIBC_START)                           -o $(BUILD_OBJ)/install_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(INSTALL_LD) \
	    $(BUILD_OBJ)/install_start.o \
	    $(BUILD_OBJ)/install_main.o  \
	    $(BUILD_OBJ)/install_user.o  \
	    $(BUILD_OBJ)/install_libc.o  \
	    -o $@
	@echo "[OK] install compilato: $@"

.PHONY: install_prog
install_prog: dirs $(INSTALL_BIN)

# --- Programma utente /bin/cp -------------------------------------------------
CP_SRC := bin/cp/cp.c
CP_BIN := $(BUILD_BIN)/cp
CP_LD  := bin/cp/cp.ld

$(CP_BIN): $(CP_SRC) $(CP_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/cp ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(CP_SRC) -o $(BUILD_OBJ)/cp_main.o
	$(CC) -m32 -c $(LIBC_START)                      -o $(BUILD_OBJ)/cp_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/cp_start.o \
	    $(BUILD_OBJ)/cp_main.o  \
	    $(LIBC_DIN)  \
	    -o $@
	@echo "[OK] cp compilato: $@"

.PHONY: cp_prog
cp_prog: dirs $(CP_BIN)
# --- Programma utente /bin/mount ----------------------------------------------
# Un solo binario per mount e umount: il comportamento dipende da argv[0],
# e su un floppy da 1.44 MB due binari che condividono tutto tranne tre
# righe non valgono i ~12 KB in piu'. mkfloppy.sh copia lo stesso file
# come /bin/mount e /bin/umount.
MOUNT_SRC := bin/mount/mount.c
MOUNT_BIN := $(BUILD_BIN)/mount
MOUNT_LD  := bin/mount/mount.ld

$(MOUNT_BIN): $(MOUNT_SRC) $(MOUNT_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/mount ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(MOUNT_SRC) -o $(BUILD_OBJ)/mount_main.o
	$(CC) -m32 -c $(LIBC_START)                         -o $(BUILD_OBJ)/mount_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/mount_start.o \
	    $(BUILD_OBJ)/mount_main.o  \
	    $(LIBC_DIN)  \
	    -o $@
	@echo "[OK] mount compilato: $@"

.PHONY: mount_prog
mount_prog: dirs $(MOUNT_BIN)

# --- Programma utente /bin/eject (solo CD) ------------------------------------
# Toglie una chiavetta invece di strapparla: smonta quel che ci sta sopra e poi
# la RITIRA dallo strato a blocchi, cosi' il driver torna a guardare le porte e
# la stessa chiavetta rimessa viene ripresa. Vedi bin/eject/eject.c in testa.
EJECT_SRC := bin/eject/eject.c
EJECT_BIN := $(BUILD_BIN_CD)/eject
EJECT_LD  := bin/eject/eject.ld

$(EJECT_BIN): $(EJECT_SRC) $(EJECT_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/eject ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(EJECT_SRC) -o $(BUILD_OBJ)/eject_main.o
	$(CC) -m32 -c $(LIBC_START)                         -o $(BUILD_OBJ)/eject_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/eject_start.o \
	    $(BUILD_OBJ)/eject_main.o  \
	    $(LIBC_DIN)  \
	    -o $@
	@echo "[OK] eject compilato: $@"

.PHONY: eject
eject: dirs $(EJECT_BIN)

# --- /bin/gpm (solo CD): il mouse alla console per i programmi (voce 173) -----
# Il servizio di gpm su /dev/gpmctl; il lato dei programmi e' /lib/libgpm.so.2
# (lib/libgpm.c, tools/costruisci-ld.sh). Vedi bin/gpm/gpm.c in testa.
GPM_SRC := bin/gpm/gpm.c
GPM_BIN := $(BUILD_BIN_CD)/gpm
GPM_LD  := bin/gpm/gpm.ld

$(GPM_BIN): $(GPM_SRC) $(GPM_LD) $(KBD_DRV_PROTO) lib/include/gpm.h $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/gpm ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/kbd -c $(GPM_SRC) -o $(BUILD_OBJ)/gpm_main.o
	$(CC) -m32 -c $(LIBC_START)                         -o $(BUILD_OBJ)/gpm_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/gpm_start.o \
	    $(BUILD_OBJ)/gpm_main.o  \
	    $(LIBC_DIN)  \
	    -o $@
	@echo "[OK] gpm compilato: $@"

.PHONY: gpm
gpm: dirs $(GPM_BIN)

# --- Programma utente /bin/fbprova (solo CD) ----------------------------------
# Misura quanto costa scrivere nel framebuffer, e lo confronta con la stessa
# scrittura in RAM: il RAPPORTO fra i due numeri dice se la lentezza sta nel
# bus della scheda o nel compositore. Vedi bin/fbprova/fbprova.c in testa.
FBPROVA_SRC := bin/fbprova/fbprova.c
FBPROVA_BIN := $(BUILD_BIN_CD)/fbprova
FBPROVA_LD  := bin/fbprova/fbprova.ld

$(FBPROVA_BIN): $(FBPROVA_SRC) $(FBPROVA_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/fbprova ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(FBPROVA_SRC) -o $(BUILD_OBJ)/fbprova_main.o
	$(CC) -m32 -c $(LIBC_START)                           -o $(BUILD_OBJ)/fbprova_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/fbprova_start.o \
	    $(BUILD_OBJ)/fbprova_main.o  \
	    $(LIBC_DIN)  \
	    -o $@
	@echo "[OK] fbprova compilato: $@"

.PHONY: fbprova
fbprova: dirs $(FBPROVA_BIN)

# --- Programma utente /bin/memprova (solo CD) ---------------------------------
# Controlla e misura le funzioni memoria e strlen della libc: la versione nuova
# contro quella a un byte per volta, che si porta dentro come metro. Vedi
# bin/memprova/memprova.c in testa.
MEMPROVA_SRC := bin/memprova/memprova.c
MEMPROVA_BIN := $(BUILD_BIN_CD)/memprova
MEMPROVA_LD  := bin/memprova/memprova.ld

$(MEMPROVA_BIN): $(MEMPROVA_SRC) $(MEMPROVA_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/memprova ==="
	@mkdir -p $(BUILD_BIN_CD) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(MEMPROVA_SRC) -o $(BUILD_OBJ)/memprova_main.o
	$(CC) -m32 -c $(LIBC_START)                            -o $(BUILD_OBJ)/memprova_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/memprova_start.o \
	    $(BUILD_OBJ)/memprova_main.o  \
	    $(LIBC_DIN)  \
	    -o $@
	@echo "[OK] memprova compilato: $@"

.PHONY: memprova
memprova: dirs $(MEMPROVA_BIN)

# --- Programma utente /bin/mkdir ----------------------------------------------
MKDIR_SRC := bin/mkdir/mkdir.c
MKDIR_BIN := $(BUILD_BIN)/mkdir
MKDIR_LD  := bin/mkdir/mkdir.ld

$(MKDIR_BIN): $(MKDIR_SRC) $(MKDIR_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/mkdir ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(MKDIR_SRC) -o $(BUILD_OBJ)/mkdir_main.o
	$(CC) -m32 -c $(LIBC_START)                         -o $(BUILD_OBJ)/mkdir_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/mkdir_start.o \
	    $(BUILD_OBJ)/mkdir_main.o  \
	    $(LIBC_DIN)  \
	    -o $@
	@echo "[OK] mkdir compilato: $@"

.PHONY: mkdir_prog
mkdir_prog: dirs $(MKDIR_BIN)

# --- Programma utente /bin/rmdir ----------------------------------------------
RMDIR_SRC := bin/rmdir/rmdir.c
RMDIR_BIN := $(BUILD_BIN)/rmdir
RMDIR_LD  := bin/rmdir/rmdir.ld

$(RMDIR_BIN): $(RMDIR_SRC) $(RMDIR_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/rmdir ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(RMDIR_SRC) -o $(BUILD_OBJ)/rmdir_main.o
	$(CC) -m32 -c $(LIBC_START)                         -o $(BUILD_OBJ)/rmdir_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/rmdir_start.o \
	    $(BUILD_OBJ)/rmdir_main.o  \
	    $(LIBC_DIN)  \
	    -o $@
	@echo "[OK] rmdir compilato: $@"

.PHONY: rmdir_prog
rmdir_prog: dirs $(RMDIR_BIN)

# --- Programma utente /bin/delete ---------------------------------------------
DELETE_SRC := bin/delete/delete.c
DELETE_BIN := $(BUILD_BIN)/delete
DELETE_LD  := bin/delete/delete.ld

$(DELETE_BIN): $(DELETE_SRC) $(DELETE_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione /bin/delete ==="
	@mkdir -p $(BUILD_BIN) $(BUILD_OBJ)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(DELETE_SRC) -o $(BUILD_OBJ)/delete_main.o
	$(CC) -m32 -c $(LIBC_START)                          -o $(BUILD_OBJ)/delete_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections $(LD_DIN) \
	    $(BUILD_OBJ)/delete_start.o \
	    $(BUILD_OBJ)/delete_main.o  \
	    $(LIBC_DIN)  \
	    -o $@
	@echo "[OK] delete compilato: $@"

.PHONY: delete_prog
delete_prog: dirs $(DELETE_BIN)

# --- libc.so: la regola sta piu' in alto ---------------------------------------
#
# ! QUI C'ERA UN TENTATIVO MORTO, tolto il 17 agosto 2026: costruiva libc.so
# con -shared -fPIC, cioe' un ET_DYN. Il caricatore ELF del kernel accetta solo
# ET_EXEC (kernel/loader/elf.c), quindi quella libreria non e' mai stata
# caricata da nessuno: si costruiva, finiva sul floppy, e occupava spazio.
# Adesso al suo posto c'e' la libc condivisa vera — ET_EXEC a base fissa, con
# risoluzione per nome — e la regola sta accanto a quelle di exwin.so ed
# exdlg.so.


# --- Driver ELF: floppy.drv --------------------------------------------------
FLOPPY_DRV_SRC := drivers/floppy/floppy.c
# ! NON STA PIU' SUL DISCHETTO, dal 9 settembre 2026, e non e' una scelta di
# spazio soltanto: floppy.drv e' ancora un modulo ET_DYN scritto contro i
# simboli del kernel, e spawn() lo RIFIUTA — lo dice gia' hwconfig, che si
# rifiuta di installarlo. Erano quattordicimila byte su 1,44 MB occupati da un
# file che nessuno puo' caricare, sull'unica immagine dove lo spazio conta. Il
# dischetto lo legge il kernel da se' (kernel/fs/fat12.c), come sempre.
FLOPPY_DRV_OUT := $(BUILD_DRIVERS_CD)/floppy.drv
FLOPPY_DRV_LD  := drivers/floppy/floppy.ld

$(FLOPPY_DRV_OUT): $(FLOPPY_DRV_SRC) $(FLOPPY_DRV_LD) $(SEGNO_FLAG)
	@echo "=== Compilazione driver floppy.drv ==="
	@mkdir -p $(BUILD_DRIVERS_CD)
	$(CC) $(CFLAGS_DRV) -shared -fPIC -c $(FLOPPY_DRV_SRC) -o $(BUILD_DRIVERS_CD)/floppy.o
	$(LD) -m $(CROSS_LD_EMU) -shared --allow-shlib-undefined --hash-style=sysv -T $(FLOPPY_DRV_LD) $(BUILD_DRIVERS_CD)/floppy.o -o $@
	@echo "[OK] floppy.drv compilato: $@"

.PHONY: floppy_drv
floppy_drv: dirs $(FLOPPY_DRV_OUT)

# --- Driver ring3: kbd.drv ---------------------------------------------------
# ATTENZIONE: questo NON è più un modulo condiviso.
#
# Fino a luglio 2026 kbd.drv era compilato con -shared -fPIC e linkato
# ET_DYN, per essere mappato nello spazio del kernel da drvmgr.c/dynlink.c.
# elf_load(), che carica i processi ring3, accetta solo ET_EXEC e lo
# rifiutava con "tipo non supportato (type=3)".
#
# Ora è un normale eseguibile utente statico, costruito con lo stesso
# schema di /bin/ls: kbd.c + lib/libc.c + lib/start.S linkati insieme,
# senza -shared e senza -fPIC. L'unica differenza rispetto a un programma
# di /bin è la destinazione sul floppy (/dev invece di /bin), decisa da
# tools/mkfloppy.sh in base alla directory build/drivers/.
KBD_DRV_SRC   := drivers/kbd/kbd.c
KBD_DRV_PROTO := drivers/kbd/kbd_proto.h drivers/kbd/mouse_lettori.h
KBD_DRV_OUT   := $(BUILD_DRIVERS)/kbd.drv
KBD_DRV_LD    := drivers/kbd/kbd.ld

$(KBD_DRV_OUT): $(KBD_DRV_SRC) $(KBD_DRV_PROTO) $(KBD_DRV_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione driver ring3 kbd.drv ==="
	@mkdir -p $(BUILD_DRIVERS)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/kbd -c $(KBD_DRV_SRC) -o $(BUILD_DRIVERS)/kbd_main.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)   -o $(BUILD_DRIVERS)/kbd_libc.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_DRIVERS)/kbd_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(KBD_DRV_LD) \
	    $(BUILD_DRIVERS)/kbd_start.o \
	    $(BUILD_DRIVERS)/kbd_main.o  \
	    $(BUILD_DRIVERS)/kbd_libc.o  \
	    -o $@
	@echo "[OK] kbd.drv compilato: $@"

.PHONY: kbd_drv
kbd_drv: dirs $(KBD_DRV_OUT)

# --- Server ring3: pci.drv ---------------------------------------------------
# Enumerazione del bus PCI in userspace. Stesso schema di kbd.drv.
#
# NON entra nel floppy: ci sta, ma il floppy serve ad avviare e a
# installare, e il PCI serve alla rete — che sul floppy non ci starebbe
# comunque. Va sul CD EX-OS (target iso-exos), che è la sua destinazione
# dichiarata. Vedi la regola $(ISOX_ROOT) più sotto.
PCI_DRV_SRC   := drivers/pci/pci.c
PCI_DRV_OUT   := $(BUILD_DRIVERS)/pci.drv
PCI_DRV_LD    := drivers/pci/pci.ld

$(PCI_DRV_OUT): $(PCI_DRV_SRC) $(PCI_DRV_PROTO) $(PCI_DRV_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione server ring3 pci.drv ==="
	@mkdir -p $(BUILD_DRIVERS_CD)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/pci -c $(PCI_DRV_SRC) -o $(BUILD_DRIVERS)/pci_main.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)   -o $(BUILD_DRIVERS)/pci_libc.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_DRIVERS)/pci_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(PCI_DRV_LD) \
	    $(BUILD_DRIVERS)/pci_start.o \
	    $(BUILD_DRIVERS)/pci_main.o  \
	    $(BUILD_DRIVERS)/pci_libc.o  \
	    -o $@
	@echo "[OK] pci.drv compilato: $@"

.PHONY: pci_drv
pci_drv: dirs $(PCI_DRV_OUT)

# --- Driver ring3: ne2k.drv (solo CD) ----------------------------------------
# NE2000/DP8390. Sta in userspace perche' la RAM dei pacchetti e' SULLA
# scheda e ci si arriva da una porta di I/O: nessun DMA verso la memoria
# di sistema, quindi nessuna necessita' che il kernel sappia di indirizzi
# fisici o pagine bloccate.
NE2K_DRV_SRC   := drivers/ne2k/ne2k.c
NE2K_DRV_OUT   := $(BUILD_DRIVERS_CD)/ne2k.drv
NE2K_DRV_LD    := drivers/ne2k/ne2k.ld

$(NE2K_DRV_OUT): $(NE2K_DRV_SRC) $(NET_PROTO) $(PCI_DRV_PROTO) $(NE2K_DRV_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione driver ring3 ne2k.drv ==="
	@mkdir -p $(BUILD_DRIVERS_CD)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/pci -I drivers/net -c $(NE2K_DRV_SRC) -o $(BUILD_DRIVERS_CD)/ne2k_main.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)   -o $(BUILD_DRIVERS_CD)/ne2k_libc.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_DRIVERS_CD)/ne2k_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(NE2K_DRV_LD) \
	    $(BUILD_DRIVERS_CD)/ne2k_start.o \
	    $(BUILD_DRIVERS_CD)/ne2k_main.o  \
	    $(BUILD_DRIVERS_CD)/ne2k_libc.o  \
	    -o $@
	@echo "[OK] ne2k.drv compilato: $@"

.PHONY: ne2k_drv
ne2k_drv: dirs $(NE2K_DRV_OUT)

# --- Driver ring3: sb.drv (solo CD) ------------------------------------------
# Sound Blaster ISA, dalla 1.0 alla AWE64. E' il primo driver del sistema che
# usa il DMA DELLA SCHEDA MADRE — l'8237 — invece di essere lui un bus master:
# la scheda non sa niente di indirizzi, e' il chip della piastra a leggere la
# memoria e a passargliela. Da qui le due cose che nessun altro driver ha:
# sei finestre di porte I/O (vedi IO_FINESTRE_MAX in kernel/include/sched.h) e
# un buffer allineato a mano dentro una zona doppia (vedi in testa a sb.c).
#
# ! SI COMPILA CON audio_comune.c DENTRO. Il main() sta li', non qui: sb.c e'
# soltanto i registri di questa scheda. Il perche' sta in audio_dorso.h.
SB_DRV_SRC   := drivers/sb/sb.c
SB_DRV_OUT   := $(BUILD_DRIVERS_CD)/sb.drv
SB_DRV_LD    := drivers/sb/sb.ld

$(SB_DRV_OUT): $(SB_DRV_SRC) $(AUDIO_COMUNE) $(AUDIO_PROTO) $(AUDIO_DORSO) $(SB_DRV_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione driver ring3 sb.drv ==="
	@mkdir -p $(BUILD_DRIVERS_CD)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/audio -c $(SB_DRV_SRC) -o $(BUILD_DRIVERS_CD)/sb_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/audio -c $(AUDIO_COMUNE) -o $(BUILD_DRIVERS_CD)/sb_comune.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)   -o $(BUILD_DRIVERS_CD)/sb_libc.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_DRIVERS_CD)/sb_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(SB_DRV_LD) \
	    $(BUILD_DRIVERS_CD)/sb_start.o  \
	    $(BUILD_DRIVERS_CD)/sb_main.o   \
	    $(BUILD_DRIVERS_CD)/sb_comune.o \
	    $(BUILD_DRIVERS_CD)/sb_libc.o   \
	    -o $@
	@echo "[OK] sb.drv compilato: $@"

.PHONY: sb_drv
sb_drv: dirs $(SB_DRV_OUT)

# --- Driver ring3: es1371.drv (solo CD) --------------------------------------
# Ensoniq ES1370/ES1371 e CT5880, cioe' le «Sound Blaster PCI 64/128». Del DSP
# della Sound Blaster non hanno niente: e' un altro silicio con un altro nome
# sulla scatola, e il perche' sta in testa al file.
#
# A differenza della SB ISA questa scheda e' un BUS MASTER: legge la RAM da
# sola sul bus PCI, quindi niente 8237, niente confine dei 64 KB, ma serve il
# bit bus master nella configurazione PCI — senza, suona il silenzio con tutti
# i contatori a posto.
ES1371_DRV_SRC := drivers/es1371/es1371.c
ES1371_DRV_OUT := $(BUILD_DRIVERS_CD)/es1371.drv
ES1371_DRV_LD  := drivers/es1371/es1371.ld

$(ES1371_DRV_OUT): $(ES1371_DRV_SRC) $(AUDIO_COMUNE) $(AUDIO_PROTO) $(AUDIO_DORSO) $(PCI_DRV_PROTO) $(ES1371_DRV_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione driver ring3 es1371.drv ==="
	@mkdir -p $(BUILD_DRIVERS_CD)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/audio -I drivers/pci -c $(ES1371_DRV_SRC) -o $(BUILD_DRIVERS_CD)/es1371_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/audio -c $(AUDIO_COMUNE) -o $(BUILD_DRIVERS_CD)/es1371_comune.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)   -o $(BUILD_DRIVERS_CD)/es1371_libc.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_DRIVERS_CD)/es1371_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(ES1371_DRV_LD) \
	    $(BUILD_DRIVERS_CD)/es1371_start.o  \
	    $(BUILD_DRIVERS_CD)/es1371_main.o   \
	    $(BUILD_DRIVERS_CD)/es1371_comune.o \
	    $(BUILD_DRIVERS_CD)/es1371_libc.o   \
	    -o $@
	@echo "[OK] es1371.drv compilato: $@"

.PHONY: es1371_drv
es1371_drv: dirs $(ES1371_DRV_OUT)

# --- Driver ring3: ac97.drv (solo CD) ----------------------------------------
# Controller AC'97 (Intel ICH, VIA, nVidia). E' il posto dove sta un codec
# Realtek delle schede madri fino al 2004 circa — «scheda audio Realtek» e'
# un codec, non una scheda, e il perche' sta in testa al file.
AC97_DRV_SRC := drivers/ac97/ac97.c
AC97_DRV_OUT := $(BUILD_DRIVERS_CD)/ac97.drv
AC97_DRV_LD  := drivers/ac97/ac97.ld

$(AC97_DRV_OUT): $(AC97_DRV_SRC) $(AUDIO_COMUNE) $(AUDIO_PROTO) $(AUDIO_DORSO) $(PCI_DRV_PROTO) $(AC97_DRV_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione driver ring3 ac97.drv ==="
	@mkdir -p $(BUILD_DRIVERS_CD)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/audio -I drivers/pci -c $(AC97_DRV_SRC) -o $(BUILD_DRIVERS_CD)/ac97_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/audio -c $(AUDIO_COMUNE) -o $(BUILD_DRIVERS_CD)/ac97_comune.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)   -o $(BUILD_DRIVERS_CD)/ac97_libc.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_DRIVERS_CD)/ac97_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(AC97_DRV_LD) \
	    $(BUILD_DRIVERS_CD)/ac97_start.o  \
	    $(BUILD_DRIVERS_CD)/ac97_main.o   \
	    $(BUILD_DRIVERS_CD)/ac97_comune.o \
	    $(BUILD_DRIVERS_CD)/ac97_libc.o   \
	    -o $@
	@echo "[OK] ac97.drv compilato: $@"

.PHONY: ac97_drv
ac97_drv: dirs $(AC97_DRV_OUT)

# --- Driver ring3: hdaudio.drv (solo CD) -------------------------------------
# Intel HD Audio: il bus dove sta il Realtek ALC di qualunque scheda madre dal
# 2004 in poi. E' il driver di un BUS, non di una scheda — la topologia se la
# fa dire dal codec invece di saperla — e per questo lo stesso file guida un
# ALC887, un ALC1220 e il codec Analog Devices della stessa piastra.
#
# ! UNICO DRIVER AUDIO CHE USA mmio_map E NON ioport_bind: i suoi registri
# stanno nello spazio di MEMORIA.
HDAUDIO_DRV_SRC := drivers/hdaudio/hdaudio.c
HDAUDIO_DRV_OUT := $(BUILD_DRIVERS_CD)/hdaudio.drv
HDAUDIO_DRV_LD  := drivers/hdaudio/hdaudio.ld

$(HDAUDIO_DRV_OUT): $(HDAUDIO_DRV_SRC) $(AUDIO_COMUNE) $(AUDIO_PROTO) $(AUDIO_DORSO) $(PCI_DRV_PROTO) $(HDAUDIO_DRV_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione driver ring3 hdaudio.drv ==="
	@mkdir -p $(BUILD_DRIVERS_CD)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/audio -I drivers/pci -c $(HDAUDIO_DRV_SRC) -o $(BUILD_DRIVERS_CD)/hdaudio_main.o
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/audio -c $(AUDIO_COMUNE) -o $(BUILD_DRIVERS_CD)/hdaudio_comune.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)   -o $(BUILD_DRIVERS_CD)/hdaudio_libc.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_DRIVERS_CD)/hdaudio_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(HDAUDIO_DRV_LD) \
	    $(BUILD_DRIVERS_CD)/hdaudio_start.o  \
	    $(BUILD_DRIVERS_CD)/hdaudio_main.o   \
	    $(BUILD_DRIVERS_CD)/hdaudio_comune.o \
	    $(BUILD_DRIVERS_CD)/hdaudio_libc.o   \
	    -o $@
	@echo "[OK] hdaudio.drv compilato: $@"

.PHONY: hdaudio_drv
hdaudio_drv: dirs $(HDAUDIO_DRV_OUT)

# --- Driver ring3: pcnet.drv (solo CD) ---------------------------------------
# AMD PCnet-PCI II / FAST III (Am79C970/C973). A differenza del ne2k questa
# scheda e' un BUS MASTER: legge e scrive la RAM di sistema da sola, agli
# indirizzi FISICI che le si danno. Da qui le due cose che il ne2k non
# chiedeva — il bit bus master nel comando PCI (via /dev/pci.drv) e
# SYS_DMA_ALLOC nel kernel, che e' l'unico modo di avere memoria
# fisicamente contigua di cui si conosca l'indirizzo fisico.
PCNET_DRV_SRC  := drivers/pcnet/pcnet.c
PCNET_DRV_OUT  := $(BUILD_DRIVERS_CD)/pcnet.drv
PCNET_DRV_LD   := drivers/pcnet/pcnet.ld

$(PCNET_DRV_OUT): $(PCNET_DRV_SRC) $(NET_PROTO) $(PCI_DRV_PROTO) $(PCNET_DRV_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione driver ring3 pcnet.drv ==="
	@mkdir -p $(BUILD_DRIVERS_CD)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/pci -I drivers/net -c $(PCNET_DRV_SRC) -o $(BUILD_DRIVERS_CD)/pcnet_main.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)   -o $(BUILD_DRIVERS_CD)/pcnet_libc.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_DRIVERS_CD)/pcnet_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(PCNET_DRV_LD) \
	    $(BUILD_DRIVERS_CD)/pcnet_start.o \
	    $(BUILD_DRIVERS_CD)/pcnet_main.o  \
	    $(BUILD_DRIVERS_CD)/pcnet_libc.o  \
	    -o $@
	@echo "[OK] pcnet.drv compilato: $@"

.PHONY: pcnet_drv
pcnet_drv: dirs $(PCNET_DRV_OUT)

# --- Driver ring3: sis900.drv (solo CD) --------------------------------------
# La scheda di rete integrata dell'Acer Aspire 3000 (1039:0900). Bus master
# come la PCnet, quindi stesse due richieste: il bit bus master nel comando
# PCI e SYS_DMA_ALLOC per gli anelli di descrittori.
#
# ! LA MAPPA DEI REGISTRI E' MISURATA, NON DOCUMENTATA. SiS non ha mai
# pubblicato le specifiche di questa scheda: gli offset vengono dal driver
# Windows del portatile, letto con tools/scava.py cercando le chiamate a
# WRITE_PORT_ULONG e l'offset sommato alla base prima di ognuna. Il perche'
# sia legittimo, e cosa si e' preso e cosa no, stanno in drv_prop/leggimi.md.
SIS900_DRV_SRC := drivers/sis900/sis900.c
SIS900_DRV_OUT := $(BUILD_DRIVERS_CD)/sis900.drv
SIS900_DRV_LD  := drivers/sis900/sis900.ld

$(SIS900_DRV_OUT): $(SIS900_DRV_SRC) $(NET_PROTO) $(PCI_DRV_PROTO) $(SIS900_DRV_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione driver ring3 sis900.drv ==="
	@mkdir -p $(BUILD_DRIVERS_CD)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/pci -I drivers/net -c $(SIS900_DRV_SRC) -o $(BUILD_DRIVERS_CD)/sis900_main.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)   -o $(BUILD_DRIVERS_CD)/sis900_libc.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_DRIVERS_CD)/sis900_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(SIS900_DRV_LD) \
	    $(BUILD_DRIVERS_CD)/sis900_start.o \
	    $(BUILD_DRIVERS_CD)/sis900_main.o  \
	    $(BUILD_DRIVERS_CD)/sis900_libc.o  \
	    -o $@
	@echo "[OK] sis900.drv compilato: $@"

.PHONY: sis900_drv
sis900_drv: dirs $(SIS900_DRV_OUT)

# --- Driver ring3: cardbus.drv (solo CD) -------------------------------------
# Il ponte CardBus, cioe' lo slot PCMCIA di un portatile. A differenza di
# sis900.drv questo NON e' nato da un reverse engineering: la specifica Yenta
# e' pubblica, e l'intestazione PCI di tipo 2 e' definita dal PCI stesso.
#
# ! SUL PORTATILE DELLA SiS IL BIOS NON LO CONFIGURA: comando a zero, base dei
# registri di socket a zero, numeri di bus a zero. Lo slot c'e' e non lo vede
# nessuno finche' qualcuno non gli assegna le risorse.
CARDBUS_DRV_SRC := drivers/cardbus/cardbus.c
CARDBUS_DRV_OUT := $(BUILD_DRIVERS_CD)/cardbus.drv
CARDBUS_DRV_LD  := drivers/cardbus/cardbus.ld

$(CARDBUS_DRV_OUT): $(CARDBUS_DRV_SRC) $(PCI_DRV_PROTO) $(CARDBUS_DRV_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione driver ring3 cardbus.drv ==="
	@mkdir -p $(BUILD_DRIVERS_CD)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/pci -c $(CARDBUS_DRV_SRC) -o $(BUILD_DRIVERS_CD)/cardbus_main.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)   -o $(BUILD_DRIVERS_CD)/cardbus_libc.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_DRIVERS_CD)/cardbus_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(CARDBUS_DRV_LD) \
	    $(BUILD_DRIVERS_CD)/cardbus_start.o \
	    $(BUILD_DRIVERS_CD)/cardbus_main.o  \
	    $(BUILD_DRIVERS_CD)/cardbus_libc.o  \
	    -o $@
	@echo "[OK] cardbus.drv compilato: $@"

.PHONY: cardbus_drv
cardbus_drv: dirs $(CARDBUS_DRV_OUT)

# --- Driver ring3 e1000.drv: la scheda PREDEFINITA di QEMU (solo CD) ---------
#
# ! QUESTA SCHEDA NON SI GUIDA COME LE ALTRE DUE. NE2000 e PCnet rispondono
# nello spazio I/O; l'e1000 ha i registri in MEMORIA (BAR0), e mappare
# memoria fisica in spazio utente e' una syscall che EX-OS non ha ancora —
# punto 1 del gradino 0 di DIREZIONE.md.
#
# Si usa la FINESTRA A PORTE della BAR1 (IOADDR/IODATA): l'intero spazio dei
# registri raggiunto due accessi per volta. E' documentata dal costruttore,
# non e' un trucco, ed e' l'unica strada finche' non c'e' la mappatura MMIO.
E1000_DRV_SRC  := drivers/e1000/e1000.c
E1000_DRV_OUT  := $(BUILD_DRIVERS_CD)/e1000.drv
E1000_DRV_LD   := drivers/e1000/e1000.ld

$(E1000_DRV_OUT): $(E1000_DRV_SRC) $(NET_PROTO) $(PCI_DRV_PROTO) $(E1000_DRV_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione driver ring3 e1000.drv ==="
	@mkdir -p $(BUILD_DRIVERS_CD)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/pci -I drivers/net -c $(E1000_DRV_SRC) -o $(BUILD_DRIVERS_CD)/e1000_main.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)   -o $(BUILD_DRIVERS_CD)/e1000_libc.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_DRIVERS_CD)/e1000_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(E1000_DRV_LD) \
	    $(BUILD_DRIVERS_CD)/e1000_start.o \
	    $(BUILD_DRIVERS_CD)/e1000_main.o  \
	    $(BUILD_DRIVERS_CD)/e1000_libc.o  \
	    -o $@
	@echo "[OK] e1000.drv compilato: $@"

.PHONY: e1000_drv
e1000_drv: dirs $(E1000_DRV_OUT)

# --- Driver ring3 nforce.drv: l'Ethernet dei chipset NVIDIA nForce (solo CD) --
#
# Registri in memoria (BAR0) come l'e1000, senza interrupt: guarda la scheda a
# intervalli. QEMU non la emula: si prova solo sul ferro (sonda/mb_oem_000).
NFORCE_DRV_SRC  := drivers/nforce/nforce.c
NFORCE_DRV_OUT  := $(BUILD_DRIVERS_CD)/nforce.drv
NFORCE_DRV_LD   := drivers/nforce/nforce.ld

$(NFORCE_DRV_OUT): $(NFORCE_DRV_SRC) $(NET_PROTO) $(PCI_DRV_PROTO) $(NFORCE_DRV_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione driver ring3 nforce.drv ==="
	@mkdir -p $(BUILD_DRIVERS_CD)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/pci -I drivers/net -c $(NFORCE_DRV_SRC) -o $(BUILD_DRIVERS_CD)/nforce_main.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)   -o $(BUILD_DRIVERS_CD)/nforce_libc.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_DRIVERS_CD)/nforce_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(NFORCE_DRV_LD) \
	    $(BUILD_DRIVERS_CD)/nforce_start.o \
	    $(BUILD_DRIVERS_CD)/nforce_main.o  \
	    $(BUILD_DRIVERS_CD)/nforce_libc.o  \
	    -o $@
	@echo "[OK] nforce.drv compilato: $@"

.PHONY: nforce_drv
nforce_drv: dirs $(NFORCE_DRV_OUT)

# --- nv50.drv: il display delle NVIDIA G80 e seguenti (voce 23, solo CD) --------
# Passo 1 (23 ottobre 2026): -stato legge come il BIOS ha lasciato il display
# (teste, pannello, framebuffer, scala). QEMU non ha NVIDIA: solo sul ferro.
NV50_DRV_SRC  := drivers/nv50/nv50.c
NV50_DRV_OUT  := $(BUILD_DRIVERS_CD)/nv50.drv
NV50_DRV_LD   := drivers/nv50/nv50.ld

$(NV50_DRV_OUT): $(NV50_DRV_SRC) drivers/accel/video_proto.h $(PCI_DRV_PROTO) drivers/accel/accel_proto.h $(NV50_DRV_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione driver ring3 nv50.drv ==="
	@mkdir -p $(BUILD_DRIVERS_CD)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/pci -I drivers/accel -c $(NV50_DRV_SRC) -o $(BUILD_DRIVERS_CD)/nv50_main.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)   -o $(BUILD_DRIVERS_CD)/nv50_libc.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_DRIVERS_CD)/nv50_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(NV50_DRV_LD) \
	    $(BUILD_DRIVERS_CD)/nv50_start.o \
	    $(BUILD_DRIVERS_CD)/nv50_main.o  \
	    $(BUILD_DRIVERS_CD)/nv50_libc.o  \
	    -o $@
	@echo "[OK] nv50.drv compilato: $@"

.PHONY: nv50_drv
nv50_drv: dirs $(NV50_DRV_OUT)

# --- bga.drv: the Bochs/BGA display of QEMU and VirtualBox VGA (voce 155, CD) --
BGA_DRV_SRC   := drivers/bga/bga.c
BGA_DRV_OUT   := $(BUILD_DRIVERS_CD)/bga.drv
BGA_DRV_LD    := drivers/bga/bga.ld

$(BGA_DRV_OUT): $(BGA_DRV_SRC) $(PCI_DRV_PROTO) drivers/accel/video_proto.h drivers/accel/video_ferma.h drivers/wserver/win_proto.h $(BGA_DRV_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione driver ring3 bga.drv ==="
	@mkdir -p $(BUILD_DRIVERS_CD)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/pci -I drivers/accel -c $(BGA_DRV_SRC) -o $(BUILD_DRIVERS_CD)/bga_main.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)   -o $(BUILD_DRIVERS_CD)/bga_libc.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_DRIVERS_CD)/bga_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(BGA_DRV_LD) \
	    $(BUILD_DRIVERS_CD)/bga_start.o \
	    $(BUILD_DRIVERS_CD)/bga_main.o  \
	    $(BUILD_DRIVERS_CD)/bga_libc.o  \
	    -o $@
	@echo "[OK] bga.drv compilato: $@"

.PHONY: bga_drv
bga_drv: dirs $(BGA_DRV_OUT)

# --- vmsvga.drv: VMware SVGA II, VirtualBox VMSVGA (voce 155, CD) -----------
VMSVGA_DRV_SRC := drivers/vmsvga/vmsvga.c
VMSVGA_DRV_OUT := $(BUILD_DRIVERS_CD)/vmsvga.drv
VMSVGA_DRV_LD  := drivers/vmsvga/vmsvga.ld

$(VMSVGA_DRV_OUT): $(VMSVGA_DRV_SRC) $(PCI_DRV_PROTO) drivers/accel/accel_proto.h drivers/accel/video_proto.h drivers/accel/video_ferma.h drivers/wserver/win_proto.h $(VMSVGA_DRV_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione driver ring3 vmsvga.drv ==="
	@mkdir -p $(BUILD_DRIVERS_CD)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/pci -I drivers/accel -c $(VMSVGA_DRV_SRC) -o $(BUILD_DRIVERS_CD)/vmsvga_main.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)   -o $(BUILD_DRIVERS_CD)/vmsvga_libc.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_DRIVERS_CD)/vmsvga_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(VMSVGA_DRV_LD) \
	    $(BUILD_DRIVERS_CD)/vmsvga_start.o \
	    $(BUILD_DRIVERS_CD)/vmsvga_main.o  \
	    $(BUILD_DRIVERS_CD)/vmsvga_libc.o  \
	    -o $@
	@echo "[OK] vmsvga.drv compilato: $@"

.PHONY: vmsvga_drv
vmsvga_drv: dirs $(VMSVGA_DRV_OUT)

# --- nv40.drv: NVIDIA NV4x, GeForce 6/7 e le integrate C51/C61/C73 (voce 99) -
# Passo 1 (11 novembre 2026): -stato e -edid leggono. Nato sul .247 (C73).
# QEMU non ha NVIDIA: solo sul ferro.
NV40_DRV_SRC  := drivers/nv40/nv40.c
NV40_DRV_OUT  := $(BUILD_DRIVERS_CD)/nv40.drv
NV40_DRV_LD   := drivers/nv40/nv40.ld

$(NV40_DRV_OUT): $(NV40_DRV_SRC) $(PCI_DRV_PROTO) drivers/accel/accel_proto.h $(NV40_DRV_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione driver ring3 nv40.drv ==="
	@mkdir -p $(BUILD_DRIVERS_CD)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/pci -I drivers/accel -c $(NV40_DRV_SRC) -o $(BUILD_DRIVERS_CD)/nv40_main.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)   -o $(BUILD_DRIVERS_CD)/nv40_libc.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_DRIVERS_CD)/nv40_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(NV40_DRV_LD) \
	    $(BUILD_DRIVERS_CD)/nv40_start.o \
	    $(BUILD_DRIVERS_CD)/nv40_main.o  \
	    $(BUILD_DRIVERS_CD)/nv40_libc.o  \
	    -o $@
	@echo "[OK] nv40.drv compilato: $@"

.PHONY: nv40_drv
nv40_drv: dirs $(NV40_DRV_OUT)

# --- cpufreq.drv: the CPU frequency (voce 78, kernel 0.311, solo CD) ----------
# The governor is in the kernel (kernel/arch/x86/cpufreq.c); this program shows
# and sets the mode with SYS_CPUFREQ and has -install/-remove.
CPUFREQ_DRV_SRC := drivers/cpufreq/cpufreq.c
CPUFREQ_DRV_OUT := $(BUILD_DRIVERS_CD)/cpufreq.drv
CPUFREQ_DRV_LD  := drivers/cpufreq/cpufreq.ld

$(CPUFREQ_DRV_OUT): $(CPUFREQ_DRV_SRC) $(CPUFREQ_DRV_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione driver ring3 cpufreq.drv ==="
	@mkdir -p $(BUILD_DRIVERS_CD)
	$(CC) $(CFLAGS_USER) -I lib/include -c $(CPUFREQ_DRV_SRC) -o $(BUILD_DRIVERS_CD)/cpufreq_main.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)   -o $(BUILD_DRIVERS_CD)/cpufreq_libc.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_DRIVERS_CD)/cpufreq_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(CPUFREQ_DRV_LD) \
	    $(BUILD_DRIVERS_CD)/cpufreq_start.o \
	    $(BUILD_DRIVERS_CD)/cpufreq_main.o  \
	    $(BUILD_DRIVERS_CD)/cpufreq_libc.o  \
	    -o $@
	@echo "[OK] cpufreq.drv compilato: $@"

.PHONY: cpufreq_drv
cpufreq_drv: dirs $(CPUFREQ_DRV_OUT)

# --- dpms.drv: the screen switches off when nobody uses it (voce 78 b) --------
# The time of the last key or movement comes from the kernel (0.312,
# SYS_ATTIVITA); the panel goes off through the SOR on NVIDIA G80+, through
# SR01 on every other card.
DPMS_DRV_SRC := drivers/dpms/dpms.c
DPMS_DRV_OUT := $(BUILD_DRIVERS_CD)/dpms.drv
DPMS_DRV_LD  := drivers/dpms/dpms.ld

$(DPMS_DRV_OUT): $(DPMS_DRV_SRC) $(PCI_DRV_PROTO) $(DPMS_DRV_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione driver ring3 dpms.drv ==="
	@mkdir -p $(BUILD_DRIVERS_CD)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/pci -c $(DPMS_DRV_SRC) -o $(BUILD_DRIVERS_CD)/dpms_main.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)   -o $(BUILD_DRIVERS_CD)/dpms_libc.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_DRIVERS_CD)/dpms_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(DPMS_DRV_LD) \
	    $(BUILD_DRIVERS_CD)/dpms_start.o \
	    $(BUILD_DRIVERS_CD)/dpms_main.o  \
	    $(BUILD_DRIVERS_CD)/dpms_libc.o  \
	    -o $@
	@echo "[OK] dpms.drv compilato: $@"

.PHONY: dpms_drv
dpms_drv: dirs $(DPMS_DRV_OUT)

# --- lpt.drv: the parallel port, one driver for every device on it (voce 98) -
# Printers, ZIP, scanners, the datasette, prototype boards: the edges of nACK
# with their instant come from the kernel (0.323, SYS_IRQ_FRONTI).
LPT_DRV_SRC := drivers/lpt/lpt.c
LPT_DRV_OUT := $(BUILD_DRIVERS_CD)/lpt.drv
LPT_DRV_LD  := drivers/lpt/lpt.ld

$(LPT_DRV_OUT): $(LPT_DRV_SRC) drivers/lpt/lpt_proto.h $(PCI_DRV_PROTO) $(LPT_DRV_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione driver ring3 lpt.drv ==="
	@mkdir -p $(BUILD_DRIVERS_CD)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/pci -c $(LPT_DRV_SRC) -o $(BUILD_DRIVERS_CD)/lpt_main.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)   -o $(BUILD_DRIVERS_CD)/lpt_libc.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_DRIVERS_CD)/lpt_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(LPT_DRV_LD) \
	    $(BUILD_DRIVERS_CD)/lpt_start.o \
	    $(BUILD_DRIVERS_CD)/lpt_main.o  \
	    $(BUILD_DRIVERS_CD)/lpt_libc.o  \
	    -o $@
	@echo "[OK] lpt.drv compilato: $@"

.PHONY: lpt_drv
lpt_drv: dirs $(LPT_DRV_OUT)

# --- ar5k.drv: the Atheros AR5xxx WiFi chips (AR5212 family), @WIFI W7 --------
# First stage (15 October 2026): `ar5k.drv -i` wakes the chip, reads radio and
# EEPROM and puts it back as found. Sequences from Linux's ath5k (ISC), see
# the head of drivers/ar5k/ar5k.c. Tried on the user's laptop (AR2425).
# Stage 2 adds ath5k's hardware code (drivers/ar5k/ath5k, Linux's files as
# they are, GNU C, no warnings) with the compatibility headers of
# drivers/ar5k/compat; the same list as tools/costruisci-utente64.sh.
AR5K_DRV_SRC  := drivers/ar5k/ar5k.c
# Stages 3-4 (16 October 2026): ar5k_conn.c joins open, WPA and WPA2 networks
# with lib/exwifi (and the AES and SHA-1 of lib/excrypt) - at 64 bit those
# come from libexos.a.
AR5K_PIU_SRC  := drivers/ar5k/ar5k_scan.c drivers/ar5k/ar5k_radio.c drivers/ar5k/ar5k_servizio.c drivers/ar5k/ar5k_conn.c \
                 drivers/ar5k/glue.c drivers/ar5k/glue_libero.c \
                 lib/exwifi/exwifi.c lib/excrypt/aes.c lib/excrypt/sha1.c \
                 $(wildcard drivers/ar5k/ath5k/*.c)
AR5K_PIU_HDR  := lib/exwifi/exwifi.h lib/excrypt/excrypt.h $(wildcard drivers/ar5k/*.h drivers/ar5k/ath5k/*.h drivers/ar5k/compat/*.h drivers/ar5k/compat/*/*.h)
AR5K_DRV_OUT  := $(BUILD_DRIVERS_CD)/ar5k.drv
AR5K_DRV_LD   := drivers/ar5k/ar5k.ld

$(AR5K_DRV_OUT): $(AR5K_DRV_SRC) $(AR5K_PIU_SRC) $(AR5K_PIU_HDR) $(PCI_DRV_PROTO) $(AR5K_DRV_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione driver ring3 ar5k.drv ==="
	@mkdir -p $(BUILD_DRIVERS_CD)/ar5k
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/pci -I drivers/net -c $(AR5K_DRV_SRC) -o $(BUILD_DRIVERS_CD)/ar5k_main.o
	for f in $(AR5K_PIU_SRC); do \
	    $(CC) $(subst -std=c11,-std=gnu11,$(CFLAGS_USER)) -w -I drivers/ar5k/compat -I drivers/ar5k \
	        -I drivers/ar5k/ath5k -I lib/include -I drivers/net -I lib/exwifi -I lib/excrypt \
	        -c $$f -o $(BUILD_DRIVERS_CD)/ar5k/$$(basename $$f .c).o || exit 1; \
	done
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)   -o $(BUILD_DRIVERS_CD)/ar5k_libc.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_DRIVERS_CD)/ar5k_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(AR5K_DRV_LD) \
	    $(BUILD_DRIVERS_CD)/ar5k_start.o \
	    $(BUILD_DRIVERS_CD)/ar5k_main.o  \
	    $(BUILD_DRIVERS_CD)/ar5k/*.o     \
	    $(BUILD_DRIVERS_CD)/ar5k_libc.o  \
	    -o $@
	@echo "[OK] ar5k.drv compilato: $@"

.PHONY: ar5k_drv
ar5k_drv: dirs $(AR5K_DRV_OUT)

# --- Driver ring3 rtl8169.drv: le Gigabit PCI Realtek RTL8169 (solo CD) -------
#
# Registri in memoria (BAR0) come l'e1000, senza interrupt: guarda la scheda a
# intervalli. QEMU non la emula: si prova solo sul ferro (sonda/mb_oem_000).
RTL8169_DRV_SRC  := drivers/rtl8169/rtl8169.c
RTL8169_DRV_OUT  := $(BUILD_DRIVERS_CD)/rtl8169.drv
RTL8169_DRV_LD   := drivers/rtl8169/rtl8169.ld

$(RTL8169_DRV_OUT): $(RTL8169_DRV_SRC) $(NET_PROTO) $(PCI_DRV_PROTO) $(RTL8169_DRV_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione driver ring3 rtl8169.drv ==="
	@mkdir -p $(BUILD_DRIVERS_CD)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/pci -I drivers/net -c $(RTL8169_DRV_SRC) -o $(BUILD_DRIVERS_CD)/rtl8169_main.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)   -o $(BUILD_DRIVERS_CD)/rtl8169_libc.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_DRIVERS_CD)/rtl8169_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(RTL8169_DRV_LD) \
	    $(BUILD_DRIVERS_CD)/rtl8169_start.o \
	    $(BUILD_DRIVERS_CD)/rtl8169_main.o  \
	    $(BUILD_DRIVERS_CD)/rtl8169_libc.o  \
	    -o $@
	@echo "[OK] rtl8169.drv compilato: $@"

.PHONY: rtl8169_drv
rtl8169_drv: dirs $(RTL8169_DRV_OUT)

# --- Stack IPv4 ring3: ip.drv (solo CD) ---------------------------------------
# ARP + IPv4 + ICMP in un PROCESSO A SE'. Non tocca porte: parla col driver
# di scheda via IPC come qualunque altro programma. Sta fuori dal driver
# perche' questi protocolli sono uguali su ogni scheda, hanno tempi propri
# (scadenze ARP, attese di risposta) che il driver non deve gestire, e
# perche' se sbaglia lo stack si riavvia lo stack — la scheda resta accesa.
IP_DRV_SRC := drivers/ip/ip.c
IP_DRV_OUT := $(BUILD_DRIVERS_CD)/ip.drv
IP_DRV_LD  := drivers/ip/ip.ld

$(IP_DRV_OUT): $(IP_DRV_SRC) drivers/ip/tcp_rx.inc $(NET_PROTO) $(IP_PROTO) $(IP_DRV_LD) $(LIBC_HDR) $(LIBC_DIN) $(LIBC_START) $(SEGNO_FLAG)
	@echo "=== Compilazione stack ring3 ip.drv ==="
	@mkdir -p $(BUILD_DRIVERS_CD)
	$(CC) $(CFLAGS_USER) -I lib/include -I drivers/net -c $(IP_DRV_SRC) -o $(BUILD_DRIVERS_CD)/ip_main.o
	$(CC) $(CFLAGS_USER) -c $(LIBC_SRC)   -o $(BUILD_DRIVERS_CD)/ip_libc.o
	$(CC) -m32 -c $(LIBC_START)            -o $(BUILD_DRIVERS_CD)/ip_start.o
	$(LD) -m $(CROSS_LD_EMU) -nostdlib --gc-sections -T $(IP_DRV_LD) \
	    $(BUILD_DRIVERS_CD)/ip_start.o \
	    $(BUILD_DRIVERS_CD)/ip_main.o  \
	    $(BUILD_DRIVERS_CD)/ip_libc.o  \
	    -o $@
	@echo "[OK] ip.drv compilato: $@"

.PHONY: ip_drv
ip_drv: dirs $(IP_DRV_OUT)

.PHONY: all
# ! SI COSTRUISCE DALLE LISTE, non da un elenco scritto qui. Fino ad
# agosto 2026 questa riga ripeteva a mano i nomi dei programmi di rete e
# dei driver, e mancavano pcnet_drv e xcp: due elenchi della stessa cosa
# divergono al primo che si dimentica di aggiornarne uno.
# ! `diagnostic` STA IN `all`, e non e' un bersaglio da ricordarsi. Il floppy
# di diagnostica serve quando una macchina non parte: se lo si dovesse
# costruire apposta in quel momento, si costruirebbe da un albero diverso da
# quello che ha prodotto il floppy che non parte — cioe' si proverebbe
# un'altra cosa. Costa una copia di 1.4 MB e due mcopy.
all: dirs stage1 stage2 kernel moduli $(PROGRAMMI_FLOPPY) $(PROGRAMMI_CD) $(PROGRAMMI_EXWIN) $(DRIVER_CD) verifica-programmi verifica-ascii verifica-statici verifica-versioni verifica-exbig verifica-exasn1 verifica-excert verifica-excurva verifica-extls floppy diagnostic floppy-verboso
	@echo ""
	@echo "============================================"
	@echo " EX-OS build completata!"
	@echo " Immagine:     $(FLOPPY_IMG)"
	@echo " Diagnostica:  $(DIAGNOSTIC_IMG)"
	@echo " Verboso:      $(FLOPPY_VERBOSO_IMG)"
	@echo "============================================"
	@echo ""
	@echo "Test con QEMU:"
	@echo "  make run"
	@echo "Debug con GDB:"
	@echo "  make debug"

# =============================================================================
# FASE 1a — BOOTLOADER
# =============================================================================

.PHONY: stage1
stage1: dirs $(STAGE1_BIN)
	@echo "[OK] Stage 1 compilato: $(STAGE1_BIN)"

$(STAGE1_BIN): $(BOOT_DIR)/stage1/boot.asm $(SEGNO_FLAG)
	@echo "=== FASE 1a — Stage 1 Boot Sector ==="
	@echo "[..] Assemblo Stage 1: $<"
	@mkdir -p $(BUILD_STAGE1)
	$(AS) $(ASFLAGS_BIN) $< -o $@
	@SIZE=$$(stat -c%s $@); \
	if [ "$$SIZE" -ne 512 ]; then \
		echo "[ERRORE] Stage 1 deve essere 512 byte, trovato: $$SIZE byte"; \
		exit 1; \
	fi
	@SIG=$$(dd if=$@ bs=2 skip=255 count=1 status=none | od -A n -t x2 | tr -d " \n"); \
	if [ "$$SIG" != "aa55" ]; then \
		echo "[ERRORE] Firma 0x55AA mancante (trovato: $$SIG)!"; \
		exit 1; \
	fi
	@echo "[OK] Stage 1: 512 byte, firma 0x55AA verificata"

.PHONY: stage2
stage2: dirs stage1 $(STAGE2_BIN)
	@echo "[OK] Stage 2 compilato: $(STAGE2_BIN)"

# Stage2 e' interamente in assembly puro (loader.asm), compilato come
# flat binary a 16 bit con NASM. NON usa piu' i vecchi file C
# (fat12.c/loader.c/print.c), che producevano codice 32-bit ELF non
# eseguibile in Real Mode 16-bit.
STAGE2_ASM_SRC := $(BOOT_DIR)/stage2/loader.asm

# ! LA RISOLUZIONE SI PUO' SCEGLIERE A COSTRUZIONE: `make SVGA=800x600`.
#
# Serve perche' l'impostazione vive DENTRO l'immagine — la scrive
# /dev/svga.drv dentro LOADER.BIN — quindi ogni floppy ricostruito ripartiva
# in modo testo, e chi stava provando il server grafico se ne accorgeva solo
# dal messaggio «lo schermo e' in modo TESTO».
#
# ! IL PREDEFINITO RESTA IL TESTO, e non e' pigrizia: chi costruisce EX-OS
# non deve ritrovarsi in grafica senza averlo chiesto, e chi lavora sulla
# seriale non se ne accorgerebbe nemmeno.
# ! LA SCELTA SI RICORDA, NON SI RIPETE A OGNI COMANDO. Alla prima stesura
# bisognava passare SVGA= a ogni invocazione, e bastava un `make iso-exos`
# senza per ricostruire Stage 2 in modo testo e disfare tutto — in silenzio,
# perche' nessuno dei due comandi sbagliava. Adesso `make SVGA=800x600` la
# scrive in .svga e da li' in poi vale per tutti.
#
# ! FUORI DA build/, o un `make clean` se la porterebbe via: e' una scelta di
# chi costruisce, non un prodotto della costruzione. Stessa ragione per cui i
# dischi non stanno in dist/.
SVGA_FILE := .svga
SVGA ?= $(strip $(shell cat $(SVGA_FILE) 2>/dev/null))
SVGA_MODO := $(strip \
  $(if $(filter 640x480,$(SVGA)),1, \
  $(if $(filter 800x600,$(SVGA)),2, \
  $(if $(filter 1024x768,$(SVGA)),3, \
  $(if $(SVGA),ERRORE,0)))))

# ! E LA MODALITA' DEVE STARE FRA LE PREREQUISITE, O NON SI RICOSTRUISCE.
# Alla prima stesura no, e il difetto e' venuto fuori subito: `make
# SVGA=800x600` e poi `make` da' ancora l'800x600, perche' loader.asm non e'
# cambiato e make non ha modo di sapere che e' cambiata una VARIABILE. E' lo
# stesso modo di sbagliare del floppy e delle due ISO — un'uscita che dipende
# da qualcosa che non le si e' dichiarato.
#
# Il segno sta nel NOME del file: cambiando la modalita' cambia il nome, il
# file non c'e', e Stage 2 si rifa'. I vecchi si tolgono, o resterebbero li'
# a dire che un tempo si era costruito in un altro modo.
STAGE2_SVGA_SEGNO := $(BUILD_STAGE2)/.svga-$(SVGA_MODO)

# =============================================================================
# IL VOLUME IN RAM — `make RAMDISCO=1`
#
# Stage 2 copia in memoria l'intero supporto da cui si e' partiti, e il kernel
# ci monta sopra la radice. Serve alle macchine il cui lettore sta sull'USB: il
# BIOS lo sa usare, il kernel no (il perche' per esteso sta accanto a
# `ramdisco` in bootloader/stage2/loader.asm).
#
# ! SPENTO DI SUO, e non per prudenza: costa 1,44 MB di memoria e qualche
# secondo a ogni avvio, e su una macchina che il suo lettore ce l'ha davvero
# non serve a niente. Chi non lo accende non si accorge che esiste.
#
# ! E IL SEGNO STA NEL NOME DEL FILE, come per SVGA: cambiando il valore cambia
# il nome, il segno non c'e' e Stage 2 si riassembla. Senza, `make RAMDISCO=1`
# dopo un `make` normale non ricostruirebbe niente — make non ha modo di
# sapere che e' cambiata una variabile.
RAMDISCO ?= 0
STAGE2_RD_SEGNO := $(BUILD_STAGE2)/.ramdisco-$(RAMDISCO)

$(STAGE2_RD_SEGNO):
	@mkdir -p $(BUILD_STAGE2)
	@rm -f $(BUILD_STAGE2)/.ramdisco-*
	@touch $@

$(STAGE2_SVGA_SEGNO):
	@mkdir -p $(BUILD_STAGE2)
	@rm -f $(BUILD_STAGE2)/.svga-*
	@touch $@
	@printf '%s\n' "$(SVGA)" > $(SVGA_FILE)

$(STAGE2_BIN): $(STAGE2_ASM_SRC) $(STAGE2_SVGA_SEGNO) $(STAGE2_RD_SEGNO) $(SEGNO_FLAG)
	@echo "=== Assemblo Stage 2 (flat binary 16-bit) ==="
	@mkdir -p $(BUILD_STAGE2)
	@if [ "$(SVGA_MODO)" = "ERRORE" ]; then \
	    echo "[ERRORE] SVGA=$(SVGA) non e' una risoluzione nota."; \
	    echo "         Ammesse: 640x480, 800x600, 1024x768, oppure niente"; \
	    echo "         (niente = console di testo 80x25, il predefinito)."; \
	    exit 1; \
	fi
	$(AS) -f bin $(STAGE2_64) -DSVGAMODO=$(SVGA_MODO) -DRAMDISCO=$(RAMDISCO) $(STAGE2_ASM_SRC) -o $@
	@if [ "$(SVGA_MODO)" != "0" ]; then \
	    echo "     risoluzione all'avvio: $(SVGA) (modo $(SVGA_MODO))"; \
	fi
	@SIZE=$$(stat -c%s $@); echo "[..] Stage 2: $$SIZE byte"

# =============================================================================
# I MODULI DEL KERNEL (kernel 0.263) — /dev/ext4.mod
#
# Codice che gira DENTRO il kernel ma sta in un file: kernel/loader/modulo.c
# lo carica all'avvio, subito dopo la radice. Il primo e' la scrittura di
# ext2/ext3/ext4 (kernel/moduli/ext4/). Un modulo e' un oggetto condiviso
# ELF con sole rilocazioni RELATIVE (-fPIC, -Bsymbolic, --no-undefined: un
# nome del kernel chiamato direttamente fa fallire QUI il collegamento, non
# l'avvio). tools/modulo-coda.py controlla le rilocazioni e aggiunge la coda
# con la versione del kernel e lo SHA-256: il modulo vale solo per il kernel
# costruito con lui, e i due si rifanno insieme.
#
# -z max-page-size=16 e -z noseparate-code: il caricatore mette il modulo in
# memoria sua, di seguito; i segmenti allineati alla pagina facevano 22 KB
# invece di 15, cioe' 7 KB del floppy in zeri.
# =============================================================================
BUILD_MODULI  := $(BUILD_DIR)/moduli
MOD_EXT4_SRC  := kernel/moduli/ext4/ext4.c kernel/moduli/ext4/scrittura.c \
                 kernel/moduli/ext4/giornale.c kernel/moduli/ext4/somme.c \
                 kernel/moduli/ext4/estesi.c
MOD_EXT4_DEP  := $(MOD_EXT4_SRC) kernel/moduli/ext4/ext4.h kernel/include/ext2_interno.h \
                 kernel/include/ext2.h kernel/include/modulo.h kernel/include/kernel.h \
                 kernel/include/version.h tools/modulo-coda.py
MOD_EXT4_OUT  := $(BUILD_MODULI)/ext4.mod
MOD_CFLAGS    := -ffreestanding -fno-builtin -fno-stack-protector -fPIC -fvisibility=hidden \
                 -fno-tree-loop-distribute-patterns -fno-asynchronous-unwind-tables \
                 -Wall -Wextra -O2 -std=c11 -I kernel/include -I lib/include
MOD_LDFLAGS   := -shared -Bsymbolic --no-undefined -z text -z norelro -z noseparate-code \
                 -z max-page-size=16 -z noexecstack --hash-style=sysv --build-id=none -s \
                 -e modulo_ingresso -nostdlib
MOD_VERSIONE   = $(shell sed -n 's/^#define EXOS_VERSION *"\(.*\)".*/\1/p' kernel/include/version.h)

$(MOD_EXT4_OUT): $(MOD_EXT4_DEP) $(SEGNO_FLAG)
	@echo "=== Modulo del kernel: ext4.mod (32 bit) ==="
	@mkdir -p $(BUILD_MODULI)/ext4
	@for f in $(MOD_EXT4_SRC); do \
	    $(CC) -m32 $(CPU_BASE) $(MOD_CFLAGS) -c $$f -o $(BUILD_MODULI)/ext4/$$(basename $$f .c).o || exit 1; \
	done
	$(LD) -m $(CROSS_LD_EMU) $(MOD_LDFLAGS) $(BUILD_MODULI)/ext4/*.o -o $(BUILD_MODULI)/ext4/ext4.so
	@strip -R .comment $(BUILD_MODULI)/ext4/ext4.so
	@python3 tools/modulo-coda.py $(BUILD_MODULI)/ext4/ext4.so $@ $(MOD_VERSIONE) i386

# /dev/acpi.mod (voce 149, kernel 0.381): ACPICA, the AML interpreter, so that
# power off runs _PTS and _S5 as the firmware wants. Built by
# tools/acpica-exos/costruisci-mod.sh (it clones acpica/ when missing). Not on
# the floppy (230 KB): on the CDs and the disks; without it the kernel powers
# off the old way.
MOD_ACPI_COMP := dispatcher events executer hardware namespace parser resources tables utilities
MOD_ACPI_DEP  := $(filter-out %/rsdump.c,$(foreach d,$(MOD_ACPI_COMP),$(wildcard acpica/source/components/$(d)/*.c))) \
                 $(wildcard acpica/source/include/*.h acpica/source/include/platform/*.h) \
                 $(wildcard kernel/moduli/acpi/*.c kernel/moduli/acpi/*.h) \
                 kernel/include/acpi.h kernel/include/modulo.h kernel/include/kernel.h \
                 kernel/include/version.h tools/modulo-coda.py tools/acpica-exos/costruisci-mod.sh
MOD_ACPI_OUT  := $(BUILD_MODULI)/acpi.mod

$(MOD_ACPI_OUT): $(MOD_ACPI_DEP)
	@echo "=== Modulo del kernel: acpi.mod (32 bit) ==="
	@sh tools/acpica-exos/costruisci-mod.sh i386 $(BUILD_MODULI)/acpi $@ $(MOD_VERSIONE)

.PHONY: moduli
moduli: dirs $(MOD_EXT4_OUT) $(MOD_ACPI_OUT)

# =============================================================================
# FASE 1b — KERNEL BASE
# =============================================================================

.PHONY: kernel
kernel: dirs stage2 $(KERNEL_BIN)
	@echo "[OK] Kernel compilato: $(KERNEL_BIN) (flat binary per boot)"
	@echo "[OK] Kernel ELF debug: $(KERNEL_ELF)"

KERNEL_ASM_SRC := $(KERNEL_DIR)/arch/x86/entry.asm \
                  $(KERNEL_DIR)/arch/x86/isr_stubs.asm \
                  $(KERNEL_DIR)/arch/x86/smp_tramp.asm \
                  $(KERNEL_DIR)/sched/context_switch.asm

# --- Settori di avvio per disco rigido ----------------------------------------
# MBR e settore di avvio della partizione. Vengono assemblati con NASM e poi
# INCORPORATI nel kernel come array C (tools/bin2c.py): l'installazione non
# deve dipendere dalla presenza di due file sul supporto di avvio, o un
# floppy incompleto darebbe un errore a meta' installazione, con il disco
# gia' modificato.
BOOTHD_DIR   := $(BUILD_DIR)/boot
MBR_ASM      := $(BOOT_DIR2)/mbr/mbr.asm
BOOTHD_ASM   := $(BOOT_DIR2)/stage1hd/boothd.asm
MBR_BIN      := $(BOOTHD_DIR)/mbr.bin
BOOTHD_BIN   := $(BOOTHD_DIR)/boothd.bin
MBR_C        := $(BOOTHD_DIR)/mbr_bin.c
BOOTHD_C     := $(BOOTHD_DIR)/boothd_bin.c

$(MBR_BIN): $(MBR_ASM) $(SEGNO_FLAG)
	@mkdir -p $(BOOTHD_DIR)
	@echo "[..] Assemblo MBR: $<"
	$(AS) $(ASFLAGS_BIN) $< -o $@

$(BOOTHD_BIN): $(BOOTHD_ASM) $(SEGNO_FLAG)
	@mkdir -p $(BOOTHD_DIR)
	@echo "[..] Assemblo settore di avvio partizione: $<"
	$(AS) $(ASFLAGS_BIN) $< -o $@

$(MBR_C): $(MBR_BIN) $(TOOLS_DIR)/bin2c.py
	@python3 $(TOOLS_DIR)/bin2c.py $< $@ boot_mbr_bin

$(BOOTHD_C): $(BOOTHD_BIN) $(TOOLS_DIR)/bin2c.py
	@python3 $(TOOLS_DIR)/bin2c.py $< $@ boot_hd_bin

$(BUILD_KERNEL)/mbr_bin.o: $(MBR_C)
	@mkdir -p $(BUILD_KERNEL)
	$(CC) $(CFLAGS) -c $< -o $@

$(BUILD_KERNEL)/boothd_bin.o: $(BOOTHD_C)
	@mkdir -p $(BUILD_KERNEL)
	$(CC) $(CFLAGS) -c $< -o $@

KERNEL_C_SRC   := $(KERNEL_DIR)/arch/x86/gdt.c \
                  $(KERNEL_DIR)/arch/x86/idt.c \
                  $(KERNEL_DIR)/arch/x86/pic.c \
                  $(KERNEL_DIR)/arch/x86/isr.c \
                  $(KERNEL_DIR)/arch/x86/fpu.c \
                  $(KERNEL_DIR)/arch/x86/entropia.c \
                  $(KERNEL_DIR)/arch/x86/vga.c \
                  $(KERNEL_DIR)/arch/x86/vga_modo3.c \
                  $(KERNEL_DIR)/arch/x86/font8x16.c \
                  $(KERNEL_DIR)/arch/x86/rtc.c \
                  $(KERNEL_DIR)/arch/x86/kprintf.c \
                  $(KERNEL_DIR)/arch/x86/kbdprova.c \
                  $(KERNEL_DIR)/arch/x86/memfun.c \
                  $(KERNEL_DIR)/arch/x86/tsc.c \
                  $(KERNEL_DIR)/arch/x86/smp.c \
                  $(KERNEL_DIR)/arch/x86/mtrr.c \
                  $(KERNEL_DIR)/arch/x86/testo.c \
                  $(KERNEL_DIR)/mm/pmm.c \
                  $(KERNEL_DIR)/mm/paging.c \
                  $(KERNEL_DIR)/mm/kmalloc.c \
                  $(KERNEL_DIR)/mm/shm.c \
                  $(KERNEL_DIR)/mm/shmfd.c \
                  $(KERNEL_DIR)/mm/swap.c \
                  $(KERNEL_DIR)/mm/filecache.c \
                  $(KERNEL_DIR)/mm/zone.c \
                  $(KERNEL_DIR)/mm/filemap.c \
                  $(KERNEL_DIR)/sched/sched.c \
                  $(KERNEL_DIR)/sched/segnali.c \
                  $(KERNEL_DIR)/ipc/ipc.c \
                  $(KERNEL_DIR)/ipc/pipe.c \
                  $(KERNEL_DIR)/ipc/unixnome.c \
                  $(KERNEL_DIR)/ipc/eventfd.c \
                  $(KERNEL_DIR)/ipc/pty.c \
                  $(KERNEL_DIR)/syscall/syscall.c \
                  $(KERNEL_DIR)/syscall/syscall_impl.c \
                  $(KERNEL_DIR)/syscall/seccomp.c \
                  $(KERNEL_DIR)/syscall/seccomp_linux.c \
                  $(KERNEL_DIR)/fs/fat12.c \
                  $(KERNEL_DIR)/fs/fat.c \
                  $(KERNEL_DIR)/fs/ext2.c \
                  $(KERNEL_DIR)/fs/iso9660.c \
                  $(KERNEL_DIR)/fs/procfs.c \
                  $(KERNEL_DIR)/fs/inotify.c \
                  $(KERNEL_DIR)/fs/vfs.c \
                  $(KERNEL_DIR)/boot/bootinst.c \
                  $(KERNEL_DIR)/boot/rdlz4.c \
                  $(KERNEL_DIR)/block/ata.c \
                  $(KERNEL_DIR)/block/ahci.c \
                  $(KERNEL_DIR)/block/atapi.c \
                  $(KERNEL_DIR)/block/mbr.c \
                  $(KERNEL_DIR)/block/vol.c \
                  $(KERNEL_DIR)/block/blk.c \
                  $(KERNEL_DIR)/block/blkr3.c \
                  $(KERNEL_DIR)/fs/cfg.c \
                  $(KERNEL_DIR)/crypto/sha256.c \
                  $(KERNEL_DIR)/loader/elf.c \
                  $(KERNEL_DIR)/loader/condivise.c \
                  $(KERNEL_DIR)/loader/modulo.c \
                  $(KERNEL_DIR)/arch/x86/power.c \
                  $(KERNEL_DIR)/arch/x86/acpi.c \
                  $(KERNEL_DIR)/arch/x86/cpufreq.c \
                  $(KERNEL_DIR)/version.c \
                  $(KERNEL_DIR)/kernel_main.c

KERNEL_ASM_OBJ := $(patsubst $(KERNEL_DIR)/%.asm, $(BUILD_KERNEL)/%.o, $(KERNEL_ASM_SRC))
KERNEL_C_OBJ   := $(patsubst $(KERNEL_DIR)/%.c,   $(BUILD_KERNEL)/%.o, $(KERNEL_C_SRC))
KERNEL_OBJS    := $(KERNEL_ASM_OBJ) $(KERNEL_C_OBJ) $(BUILD_KERNEL)/tty.o \
                  $(BUILD_KERNEL)/mbr_bin.o $(BUILD_KERNEL)/boothd_bin.o

$(BUILD_KERNEL)/%.o: $(KERNEL_DIR)/%.asm
	@echo "[..] Assemblo: $<"
	@mkdir -p $(dir $@)
	$(AS) $(ASFLAGS_ELF) $< -o $@

$(BUILD_KERNEL)/%.o: $(KERNEL_DIR)/%.c
	@echo "[..] Compilo: $<"
	@mkdir -p $(dir $@)
	$(CC) $(CFLAGS) -MMD -MP -c $< -o $@

# Dipendenze dagli header, generate da GCC (-MMD -MP).
#
# TRAPPOLA CORRETTA (luglio 2026): senza queste, modificare un header NON
# ricompilava nulla. Il caso concreto: dopo aver incrementato
# EXOS_VERSION in kernel/include/version.h il sistema continuava a
# mostrare la versione precedente, e sembrava che l'incremento "non
# avesse effetto" — esattamente il sintomo, e la perdita di tempo, gia'
# documentati per LIBC_SRC. Ora ogni .o dipende dagli header che include.
#
# -MP aggiunge target fasulli per gli header: senza, cancellare o
# rinominare un header fa fallire make con "No rule to make target".
-include $(KERNEL_C_OBJ:.o=.d)

# ! IL TTY AVEVA LA REGOLA MA NON LE DIPENDENZE (corretto 0.149)
#
# Questa regola nomina il solo .c, e tty.o non fa parte di KERNEL_C_OBJ:
# la -include qui sopra non lo copriva. Modificare un header non lo
# ricompilava — ed e' la stessa trappola gia' documentata per version.h,
# ricomparsa in un posto che l'elenco non toccava.
#
# Il guasto che ne e' seguito e' istruttivo perche' non assomiglia a un
# problema di build: aggiungendo campi a `struct Process` in sched.h,
# tty.o ha continuato a leggere `console` all'OFFSET VECCHIO. Tutte e
# quattro le shell chiedevano la riga sulla console 0, il driver tastiera
# annunciava «la richiesta di PID 5 sostituisce quella di PID 4», e i
# comandi digitati sparivano senza errori. Sembrava un difetto delle
# console virtuali; era un oggetto compilato contro un'altra struttura.
$(BUILD_KERNEL)/tty.o: drivers/tty/tty.c
	@echo "[..] Compilo TTY inline: $<"
	@mkdir -p $(BUILD_KERNEL)
	$(CC) $(CFLAGS) -I drivers/tty -MMD -MP -c $< -o $@

-include $(BUILD_KERNEL)/tty.d

# ==============================================================================
# @EXOS-64, tappa 3d — IL KERNEL INTERO A 64 BIT
#
#     make ARCH=x86_64 kernel64
#
# Gli STESSI sorgenti del kernel a 32 bit (KERNEL_C_SRC, qui sopra) meno i tre
# che sono il processore a 32 bit messo per iscritto (K64_RISCRIVERE), piu' i
# file di kernel/arch/x86_64 che ne prendono il posto. tty.c e i due settori di
# avvio incorporati come nel kernel a 32 bit.
#
# Esce in build-64/kernel-intero.* e nel CD dist/exos64.iso (tools/mkiso64.sh);
# kernel64-prova (main64.c, le prove delle tappe) resta col suo kernel.bin e il
# suo CD, dist/exos64-prove.iso. A 64 bit non ci sono dischetti.
# ==============================================================================
K64I_OUT   := $(K64_OUT)/kernel
K64I_INC   := -Ikernel/include -Ilib/include -Idrivers/tty -Idrivers/kbd
K64I_C     := $(filter-out $(K64_RISCRIVERE),$(KERNEL_C_SRC))
K64I_ARCH  := gdt64 idt64 paging64 pagine64 cpu64 avvio64
K64I_ASM   := entry isr64 cambio64 tramp64
K64I_OBJ   := $(patsubst %,$(K64I_OUT)/arch64/%.o,$(K64I_ASM) $(K64I_ARCH)) \
              $(patsubst $(KERNEL_DIR)/%.c,$(K64I_OUT)/%.o,$(K64I_C)) \
              $(K64I_OUT)/tty.o $(K64I_OUT)/mbr_bin.o $(K64I_OUT)/boothd_bin.o

.PHONY: acpi-mod64
acpi-mod64: $(K64_OUT)/moduli/acpi.mod
$(K64_OUT)/moduli/acpi.mod: $(MOD_ACPI_DEP)
	@echo "=== Modulo del kernel: acpi.mod (64 bit) ==="
	@sh tools/acpica-exos/costruisci-mod.sh x86_64 $(K64_OUT)/moduli/acpi $@ $(MOD_VERSIONE)

.PHONY: kernel64
kernel64:
	@echo "=== EX-OS a 64 bit: il kernel intero ==="
	@[ -f $(EXOS_FUORI)/build/boot/mbr_bin.c ] && [ -f $(EXOS_FUORI)/build/boot/boothd_bin.c ] || \
	    { echo "mancano i settori di avvio in $(EXOS_FUORI)/build/boot: prima 'make' (la versione a 32 bit)"; exit 1; }
	@mkdir -p $(K64I_OUT)/arch64
	@for f in $(K64I_ASM); do \
	    nasm -f elf64 $(K64_DIR)/$$f.asm -o $(K64I_OUT)/arch64/$$f.o || exit 1; \
	done
	@for f in $(K64I_ARCH); do \
	    gcc $(K64_CFLAGS) -DK64_INTERO $(K64I_INC) -c $(K64_DIR)/$$f.c -o $(K64I_OUT)/arch64/$$f.o || exit 1; \
	done
	@for f in $(K64I_C); do \
	    o=$(K64I_OUT)/$${f#$(KERNEL_DIR)/}; o=$${o%.c}.o; mkdir -p $$(dirname $$o); \
	    gcc $(K64_CFLAGS) $(K64I_INC) -c $$f -o $$o || exit 1; \
	done
	@gcc $(K64_CFLAGS) $(K64I_INC) -c drivers/tty/tty.c -o $(K64I_OUT)/tty.o
	@gcc $(K64_CFLAGS) $(K64I_INC) -c $(EXOS_FUORI)/build/boot/mbr_bin.c -o $(K64I_OUT)/mbr_bin.o
	@gcc $(K64_CFLAGS) $(K64I_INC) -c $(EXOS_FUORI)/build/boot/boothd_bin.c -o $(K64I_OUT)/boothd_bin.o
	ld -m elf_x86_64 -nostdlib -z max-page-size=4096 -z noexecstack -T $(K64_DIR)/kernel64.ld \
	    $(K64I_OBJ) -o $(K64_OUT)/kernel-intero.elf
	objcopy -O binary $(K64_OUT)/kernel-intero.elf $(K64_OUT)/kernel-intero.bin
	@KSIZE=$$(stat -c%s $(K64_OUT)/kernel-intero.bin); $(KERNEL_STA)
	@# Il modulo che scrive ext2/3/4, per QUESTO kernel (vedi «I MODULI DEL KERNEL»).
	@mkdir -p $(K64_OUT)/moduli/ext4
	@for f in $(MOD_EXT4_SRC); do \
	    gcc -m64 -mno-red-zone -mgeneral-regs-only -mcmodel=small $(MOD_CFLAGS) \
	        -c $$f -o $(K64_OUT)/moduli/ext4/$$(basename $$f .c).o || exit 1; \
	done
	ld -m elf_x86_64 $(MOD_LDFLAGS) $(K64_OUT)/moduli/ext4/*.o -o $(K64_OUT)/moduli/ext4/ext4.so
	@strip -R .comment $(K64_OUT)/moduli/ext4/ext4.so
	@python3 tools/modulo-coda.py $(K64_OUT)/moduli/ext4/ext4.so $(K64_OUT)/moduli/ext4.mod $(MOD_VERSIONE) x86_64
	@# ACPICA (voce 149), rebuilt only when its sources or the version change
	@$(MAKE) --no-print-directory ARCH=x86_64 acpi-mod64
	@# Il primo programma a 64 bit (tools/prove64/primo.c): senza libc, che a
	@# 64 bit non c'e' ancora. Sul dischetto di prova fa da /bin/sh.
	@mkdir -p $(K64_OUT)/prove
	gcc -m64 -ffreestanding -fno-pic -fno-pie -mgeneral-regs-only -fno-stack-protector \
	    -fno-asynchronous-unwind-tables -O2 -Wall -Wextra -c tools/prove64/primo.c -o $(K64_OUT)/prove/primo.o
	ld -m elf_x86_64 -nostdlib -z max-page-size=4096 -z noexecstack -T tools/prove64/primo.ld \
	    $(K64_OUT)/prove/primo.o -o $(K64_OUT)/prove/primo
	@# ! IL CD HA IL SUO STAGE 2, assemblato qui senza volume in RAM: quello in
	@# build/ cambia con cio' che si e' costruito per ultimo (`make installa` lo
	@# lascia con RAMDISCO=1, e un CD avviato cosi' monta come radice la sua
	@# immagine di avvio, dove /bin non c'e'. Successo il 10 ottobre 2026).
	@# ! A 2,88 MB DAL 7 DICEMBRE 2026 (kernel 0.386, the user: "il 2.88 e'
	@# idoneo per la partenza da cdrom con emulazione floppy"): loader, kernel
	@# and RDBOOT.LZ4 went past 1,44 MB by 2 KB, "Disk full". The same
	@# numbers as the USB key (boot.asm and loader.asm with DISCHETTO=288);
	@# El Torito media type 3 (tools/mkiso.py).
	@mkdir -p $(EXOS_FUORI)/build-64/avvio
	$(AS) -f bin -DDISCHETTO=288 bootloader/stage1/boot.asm -o $(EXOS_FUORI)/build-64/avvio/stage1-cd.bin
	$(AS) -f bin $(STAGE2_64) -DSVGAMODO=$(SVGA_MODO) -DRAMDISCO=0 -DRICHIEDE64 -DDISCHETTO=288 $(STAGE2_ASM_SRC) -o $(EXOS_FUORI)/build-64/avvio/stage2-cd.bin
	@# Il sistema di base a 64 bit (@RDBOOT): i comandi di build-64/bin.
	@chmod +x $(TOOLS_DIR)/mkrdboot.sh
	@$(TOOLS_DIR)/mkrdboot.sh x86_64 $(EXOS_FUORI)/build-64/rdboot.img
	@chmod +x tools/mkiso64.sh
	@tools/mkiso64.sh intero
	@echo "[OK] $(K64_OUT)/kernel-intero.bin ($$(stat -c%s $(K64_OUT)/kernel-intero.bin) byte)"

# FIX BUG #1: Due step distinti:
#   1. Link ELF32 (kernel.elf) — per GDB, simboli di debug, analisi
#   2. objcopy --output-target binary (kernel.bin) — flat binary per il boot
#
# Stage 2 carica kernel.bin a 0x100000. Il primo byte di kernel.bin corrisponde
# a kernel_entry (grazie a *(.text.kernel_entry) per primo nel linker script).
# In precedenza kernel.bin era in formato ELF: a 0x100000 c'era l'header ELF
# (0x7F 'E' 'L' 'F') e la CPU andava in triple fault cercando di eseguirlo.

$(KERNEL_ELF): $(KERNEL_OBJS) $(KERNEL_DIR)/kernel.ld
	@echo "=== Link Kernel ELF ==="
	@echo "[..] Link Kernel → $@"
	$(LD) $(LDFLAGS) -T $(KERNEL_DIR)/kernel.ld $(KERNEL_OBJS) -o $@
	@echo "Sezioni kernel ELF:"
	@size $@ || true

$(KERNEL_BIN): $(KERNEL_ELF) $(SEGNO_FLAG)
	@echo "=== Conversione Kernel ELF → flat binary ==="
	@echo "[..] objcopy: $< → $@"
	$(OBJCOPY) -O binary $< $@
	@KSIZE=$$(stat -c%s $@); \
	printf "  kernel.bin: %s byte\n" "$$KSIZE"; \
	$(KERNEL_STA)
	@echo "[OK] kernel.bin pronto per il boot (flat binary a 0x100000)"

# =============================================================================
# FLOPPY IMAGE
# =============================================================================

# ! IL FLOPPY DIPENDE DA TUTTO CIO' CHE CI FINISCE DENTRO, e fino ad
# agosto 2026 dipendeva solo da stage1, stage2 e kernel.
#
# mkfloppy.sh copia quello che TROVA in build/bin nel momento in cui parte.
# Con `make -j` niente impediva a questa regola di partire mentre i
# programmi si stavano ancora compilando: l'immagine veniva costruita con i
# binari VECCHI, e la prova successiva girava su codice che non era quello
# appena scritto. Non dava nessun errore — dava un risultato sbagliato che
# sembrava giusto, e l'ho scoperto solo confrontando le date di
# dist/floppy.img e build/bin/ls: l'immagine era piu' VECCHIA del binario.
#
# Con -j1 funzionava per l'ordine in cui stanno scritte le prerequisite di
# `all`, cioe' per caso.
#
# ! MA DIPENDERE DAI BERSAGLI FINTI NON BASTAVA, ed e' il difetto chiuso il
# 13 agosto 2026. `shell`, `ls`, `kbd_drv` sono .PHONY: non hanno una data,
# quindi make li considera SEMPRE piu' recenti dell'immagine e la ricetta
# girava a ogni invocazione. Non e' pericoloso come il caso dell'ISO — un
# floppy rifatto senza motivo e' corretto, solo lento — ma vuol dire anche
# che l'immagine NON si sa dire scaduta: era `make` a non poter rispondere
# alla domanda, non la risposta a essere «sempre si'».
#
# Adesso il bersaglio e' IL FILE, e dipende dai file veri. `floppy` resta
# come nome comodo da digitare.
#
# ! E LE DUE LISTE VANNO TENUTE INSIEME. PROGRAMMI_FLOPPY dice COSA
# COSTRUIRE (nomi finti), PROGRAMMI_FLOPPY_OUT dice DA COSA DIPENDE
# L'IMMAGINE (nomi di file). E' la stessa coppia di DRIVER_CD e
# DRIVER_SOLO_CD_OUT, ed e' lo stesso modo di sbagliare: un programma
# aggiunto solo alla prima si costruisce e non entra mai in un floppy nuovo.
# La guardia `verifica-dipendenze-floppy` qui sotto confronta le due.
PROGRAMMI_FLOPPY_OUT := $(SHELL_BIN) $(LS_BIN) $(MEM_BIN) \
                        $(STACK_BIN) $(PS_BIN) $(KILL_BIN) $(USB_BIN) $(SYSTEM_BIN) $(DISK_BIN) $(FDISK_BIN) \
                        $(MKFS_BIN) $(MKSWAP_BIN) $(TRUNC_BIN) $(CHKDSK_BIN) $(RENAME_BIN) \
                        $(RM_BIN) $(MV_BIN) $(UNAME_BIN) $(MOUNT_BIN) \
                        $(CP_BIN) $(INSTALL_BIN) $(TEXTLINE_BIN) \
                        $(MKDIR_BIN) $(RMDIR_BIN) $(DELETE_BIN) $(HWCONFIG_BIN) \
                        $(HWINFO_BIN) $(CMP_BIN) \
                        $(TOOLINST_BIN) $(LOGIN_BIN) $(SU_BIN) $(KEYMAP_BIN) \
                        $(TESTO_BIN) $(FDPROVA_BIN) $(MOUSE_BIN) $(ID_BIN) $(DATE_BIN) $(BUILD_BIN)/whoami $(PERM_BIN) $(BUILD_BIN)/chown $(LD_EXOS_SO) \
                        $(SHUTDOWN_BIN) $(BUILD_BIN)/poweroff $(BUILD_BIN)/reboot $(BUILD_BIN)/halt \
                        $(FLOPPY_DRV_OUT) $(KBD_DRV_OUT) $(SVGA_DRV_OUT) \
                        $(VGAPROVA_OUT) $(PCI_DRV_OUT) $(MOUSESER_OUT) \
                        $(UHCI_OUT) $(XHCI_OUT)

# ! LA GUARDIA GEMELLA DI QUELLA DEL CD. Guarda cosa mkfloppy.sh COPIEREBBE
# — tutto cio' che trova in build/bin, build/drivers/*.drv e build/lib/*.so —
# e si ferma se qualcosa di quello non e' fra le dipendenze dell'immagine.
# ! LA SCELTA E' LA STESSA DI mkfloppy.sh, riga per riga: un ELF (non il bit
# di esecuzione, che MEGA non porta) e non un alias di ALIAS_SOLO_CD, letto
# dallo script stesso perche' l'elenco sia uno solo (@FLOPPY-PIENO).
#
# ! CONTROLLA IL PRODOTTO, NON L'ELENCO DEI SORGENTI, e qui sta la
# differenza con `verifica-programmi`. Quella parte dai sorgenti e chiede
# «finisce da qualche parte?»; questa parte da cio' che finira' DAVVERO
# sul floppy e chiede «l'immagine sa di dipenderne?». Un programma
# costruito da una regola che nessuno ha dichiarato passa la prima e cade
# qui.
.PHONY: verifica-dipendenze-floppy
verifica-dipendenze-floppy:
	@dichiarati=""; \
	for f in $(PROGRAMMI_FLOPPY_OUT); do \
	    dichiarati="$$dichiarati $$(basename $$f)"; \
	done; \
	manca=""; \
	copiati=""; \
	alias=$$(sed -n 's/^ALIAS_SOLO_CD="\(.*\)"/\1/p' $(TOOLS_DIR)/mkfloppy.sh); \
	for f in $(BUILD_BIN)/*; do \
	    [ -f "$$f" ] || continue; \
	    n=$$(basename $$f); \
	    case "$$n" in *.o|*.d|*.a|*.so) continue ;; esac; \
	    [ "$$(head -c 4 "$$f" | od -An -c | tr -d ' ')" = '177ELF' ] || continue; \
	    case " $$alias " in *" $$n "*) continue ;; esac; \
	    copiati="$$copiati $$n"; \
	done; \
	for f in $(BUILD_DRIVERS)/*.drv $(BUILD_LIB)/*.so; do \
	    [ -f "$$f" ] || continue; \
	    copiati="$$copiati $$(basename $$f)"; \
	done; \
	for n in $$copiati; do \
	    case " $$dichiarati " in *" $$n "*) ;; *) manca="$$manca $$n";; esac; \
	done; \
	if [ -n "$$manca" ]; then \
	    echo "[ERRORE] finisce sul floppy ma non e' fra le sue dipendenze:$$manca"; \
	    echo "         l'immagine non si rifa' quando cambia: resta VECCHIA,"; \
	    echo "         senza nessun errore. Aggiungilo a PROGRAMMI_FLOPPY_OUT"; \
	    echo "         nel Makefile, accanto al suo nome in PROGRAMMI_FLOPPY."; \
	    exit 1; \
	fi; \
	echo "[OK] ogni file del floppy e' fra le dipendenze dell'immagine"

# ! verifica-dipendenze-floppy E' UNA PREREQUISITA D'ORDINE (dopo la barra),
# per la stessa ragione dell'ISO: e' un bersaglio finto, non ha una data, e
# fra le prerequisite normali renderebbe l'immagine perennemente scaduta —
# cioe' rimetterebbe esattamente il difetto che questa regola chiude.
# ! LE IMMAGINI DIPENDONO ANCHE DAL Makefile, ED E' LA QUARTA VOLTA CHE
# QUESTA FAMIGLIA DI DIFETTI SI PRESENTA. Le prime tre erano il floppy che
# dipendeva da bersagli finti, l'ISO che non elencava un driver, e la
# modalita' SVGA che non era fra le prerequisite di Stage 2. Questa e' la
# stessa cosa un piano piu' su: la RICETTA e' descritta qui dentro, quindi
# cambiare qui dentro puo' cambiare il contenuto dell'immagine — e senza
# questa riga make non ha modo di saperlo.
#
# ! ED E' SUCCESSO: aggiunta la copia di /exwin/lib nella ricetta del CD,
# `make iso-exos` ha detto che era tutto aggiornato e il CD e' rimasto senza
# l'elenco delle applicazioni. Il sintomo era un menu vuoto.
#
# Costa una ricostruzione delle immagini a ogni modifica del Makefile. E' il
# prezzo giusto: sono minuti, contro un'immagine che mente.
# =============================================================================
# IL DISCHETTO DI SOCCORSO — dist/fixsys.img
#
# ! ESISTE PERCHE' UN AGGIORNAMENTO INTERROTTO PUO' LASCIARE UNA MACCHINA SENZA
# UN SOLO COMANDO CHE PARTA. I programmi chiamano la libc per nome: binari nuovi
# con la libc vecchia non partono, e fra quelli che non partono ci sono proprio
# `scarica`, `dhcp` e `netupdate`, cioe' tutto cio' che servirebbe a rimediare.
# Da questo dischetto invece programmi e libc sono coerenti per costruzione.
#
# Dentro c'e' il minimo: sh, install, mount/umount, disk, ls, la libc. Il
# riparatore vero e' `install -a`, che confronta, elenca e copia solo il
# cambiato: nessun programma nuovo scritto per l'occasione.
# =============================================================================
FIXSYS_IMG := $(DIST_DIR)/fixsys.img

# ! QUESTI SONO I FILE CHE CI VANNO DENTRO, ED E' ANCHE LA LISTA CHE IL
# SUB-MAKE RICOSTRUISCE. Vedi la stessa trappola documentata per la sonda: un
# bersaglio che chiama un sub-make ricostruisce SOLO cio' che gli si nomina, e
# il 14 settembre 2026 un dischetto e' uscito con lo stage2 sbagliato proprio
# perche' non era in lista.
FIXSYS_CONTENUTO := $(STAGE1_BIN) $(STAGE2_BIN) $(KERNEL_BIN) $(LD_EXOS_SO) \
                    $(SHELL_BIN) $(INSTALL_BIN) $(MOUNT_BIN) $(DISK_BIN) $(LS_BIN) \
                    $(KBD_DRV_OUT) $(PCI_DRV_OUT) $(UHCI_OUT) $(CP_BIN) \
                    $(CHKDSK_BIN) $(BLKPROVA_BIN)

# =============================================================================
# ! IL DISCHETTO DI SOCCORSO SI COSTRUISCE CON RAMDISCO=1, E NON E' UN DI PIU'.
#
# Parte da un LETTORE USB — sulle macchine che hanno bisogno di essere riparate
# il floppy vero spesso non c'e' nemmeno — e li' vale la regola scoperta il 14
# settembre 2026: il BIOS sa leggere quel lettore, il kernel no. Stage 1 e
# Stage 2 lavorano con INT 13h e si caricano benissimo; poi il kernel passa in
# modo protetto, va a cercare il supporto sul controller dell'FDC e non trova
# niente. Con RAMDISCO=1 Stage 2 copia TUTTO IL VOLUME in RAM finche' il BIOS
# c'e' ancora, e la radice si monta li' sopra: da quel momento com'e' fatto il
# lettore non interessa piu' a nessuno.
#
# ! E STAGE2 E' PROPRIO CIO' CHE RAMDISCO CAMBIA, quindi il sub-make e'
# obbligatorio: senza, il dischetto esce con lo stage2 dell'ultima make
# qualunque, il volume in RAM non si crea, e il sintomo non somiglia per niente
# alla causa.
# =============================================================================
.PHONY: fixsys
fixsys:
	@$(MAKE) --no-print-directory RAMDISCO=1 kernel $(FIXSYS_CONTENUTO)
	@chmod +x $(TOOLS_DIR)/mkfixsys.sh
	@$(TOOLS_DIR)/mkfixsys.sh
	@echo "     stage2 dentro l'immagine: $$(mtype -i $(FIXSYS_IMG) \
	    ::/LOADER.BIN 2>/dev/null | md5sum | cut -c1-32)"
	@echo "     stage2 appena costruito:  $$(md5sum $(STAGE2_BIN) | cut -c1-32)"
	@echo "     (se i due numeri non combaciano, il volume in RAM non c'e')"

# =============================================================================
# IL SISTEMA DI BASE, rdboot (@RDBOOT, 22 ottobre 2026)
#
# Un volume ext2 da 4 MB con dentro solo /rdboot: i programmi che stavano sul
# dischetto, i driver per partire, libc.so e ext4.mod. tools/mkrdboot.sh lo
# costruisce e lo comprime (rdboot.lz4, tools/lz4exos.py) e scrive accanto
# l'elenco dei file (rdboot.lista, il manifesto del minimale del CD).
#
# ! DIPENDE DA CIO' DA CUI DIPENDEVA IL DISCHETTO: e' quello che il dischetto
# portava. Il dischetto adesso dipende da questo.
# =============================================================================
RDBOOT_IMG   := $(BUILD_DIR)/rdboot.img
RDBOOT_LZ4   := $(BUILD_DIR)/rdboot.lz4
RDBOOT_LISTA := $(BUILD_DIR)/rdboot.lista

$(RDBOOT_LZ4): Makefile $(PROGRAMMI_FLOPPY_OUT) $(MOD_EXT4_OUT) $(EHCI_OUT) $(OHCI_OUT) \
               $(TOOLS_DIR)/mkrdboot.sh $(TOOLS_DIR)/lz4exos.py \
               | dirs verifica-dipendenze-floppy
	@echo "=== Il sistema di base: $(RDBOOT_LZ4) ==="
	@chmod +x $(TOOLS_DIR)/mkrdboot.sh
	@$(TOOLS_DIR)/mkrdboot.sh i386 $(RDBOOT_IMG)

.PHONY: rdboot
rdboot: $(RDBOOT_LZ4)

# --- /boot/logo.exl: the boot logo (voce 150) -------------------------------
# From the PNG WITH the writing EX-OS (the user's choice), in the form the
# kernel reads by itself: palette + EXLZ block (tools/logo-exl.py).
LOGO_EXL := $(BUILD_DIR)/logo.exl
$(LOGO_EXL): ex_os_logo/exos_logo_trasparente.png tools/logo-exl.py tools/lz4exos.py | dirs
	@python3 tools/logo-exl.py ex_os_logo/exos_logo_trasparente.png $@
# (The floppy's lighter copy, 200 rows and 24 colours, went on 10 December
# 2026: the floppy is 2,88 MB and the set's last disk has room - D46.)

# ! 2,88 MB SINCE 10 DECEMBER 2026 (domande D46, the user: the boot disk
# "deve diventare da 2.88MB se parte da USB, CDROM, HDD mentre viene
# ridistribuito in 3 Floppy da 1.44"): dist/floppy.img is what QEMU, the
# tests and the diagnostic images boot, with the whole logo, its loaders
# assembled for 36 sectors per track (DISCHETTO=288) and without the volume
# in RAM, as the CD's; real drives get the set below (FLOPPY_SERIE). The
# 1,44 image had overflowed four times in one day (D46).
$(FLOPPY_IMG): Makefile $(STAGE1_BIN) $(STAGE2_ASM_SRC) $(KERNEL_BIN) $(RDBOOT_LZ4) $(LOGO_EXL) \
               boot/kernel.cfg boot/kernel.txt \
               $(TOOLS_DIR)/mkfloppy.sh \
               | dirs
	@echo "=== Creazione Immagine Floppy FAT12 2.88MB ==="
	@mkdir -p $(BUILD_DIR)/avvio
	$(AS) -f bin -DDISCHETTO=288 bootloader/stage1/boot.asm -o $(BUILD_DIR)/avvio/stage1-288.bin
	$(AS) -f bin -DSVGAMODO=$(SVGA_MODO) -DRAMDISCO=0 -DDISCHETTO=288 $(STAGE2_ASM_SRC) -o $(BUILD_DIR)/avvio/stage2-288.bin
	@chmod +x $(TOOLS_DIR)/mkfloppy.sh
	@FLOPPY_KB=2880 FLOPPY_LOGO=$(LOGO_EXL) \
	    FLOPPY_STAGE1=$(BUILD_DIR)/avvio/stage1-288.bin FLOPPY_STAGE2=$(BUILD_DIR)/avvio/stage2-288.bin \
	    $(TOOLS_DIR)/mkfloppy.sh
	@mdir -i $(FLOPPY_IMG) ::/boot 2>/dev/null | grep -qi 'LOGO *EXL' || { echo "[ERRORE] il logo non e' in $(FLOPPY_IMG)"; exit 1; }
	@# ! SI DICE QUANTO SPAZIO RESTA. E' il numero che avvisa PRIMA che
	@# l'immagine smetta di contenere tutto, invece di scoprirlo da un
	@# sistema che si avvia e non trova un file.
	@# ! SI CERCA LA RIGA 'free', NON L'ULTIMA. mdir chiude l'elenco con
	@# una riga VUOTA: `tail -1` prendeva quella e il numero usciva vuoto —
	@# cioe' l'avviso che deve precedere un floppy pieno non diceva niente,
	@# e sembrava una riga di contorno invece di un controllo rotto.
	@echo "     spazio libero sul floppy: $$(mdir -i $(FLOPPY_IMG) :: 2>/dev/null | \
	    grep -i 'free' | tail -1 | tr -dc '0-9') byte"

# ! I PROGRAMMI RESTANO PREREQUISITE DEL NOME COMODO, non del file. Chi
# digita `make floppy` vuole che quello che manca si costruisca; il file, di
# suo, deve solo sapere quando e' scaduto. Sono due domande diverse, e prima
# avevano una risposta sola.
.PHONY: floppy floppy-serie
floppy: $(PROGRAMMI_FLOPPY) $(FLOPPY_IMG) $(FLOPPY_SERIE)
floppy-serie: $(FLOPPY_SERIE)

# --- The set of 1,44 MB floppies (D46): tools/mkfloppy-serie.sh ---------------
# dist/floppy-1.img, -2...: as many as the files need. Its own loaders, at
# 1,44 and without the volume in RAM: build/stage2.bin is whatever was built
# last (`make installa` leaves it with RAMDISCO=1).
$(FLOPPY_SERIE): Makefile $(STAGE1_BIN) $(STAGE2_ASM_SRC) $(KERNEL_BIN) $(RDBOOT_LZ4) $(LOGO_EXL) \
                 boot/kernel.cfg boot/kernel.txt $(TOOLS_DIR)/mkfloppy-serie.sh | dirs
	@echo "=== I dischetti da 1,44 MB (la serie) ==="
	@mkdir -p $(BUILD_DIR)/avvio
	$(AS) -f bin -DSVGAMODO=$(SVGA_MODO) -DRAMDISCO=0 -DDISCHETTO=144 $(STAGE2_ASM_SRC) -o $(BUILD_DIR)/avvio/stage2-serie.bin
	@chmod +x $(TOOLS_DIR)/mkfloppy-serie.sh
	@SERIE_STAGE2=$(BUILD_DIR)/avvio/stage2-serie.bin $(TOOLS_DIR)/mkfloppy-serie.sh $(DIST_DIR)/floppy

# --- Il dischetto della sonda ------------------------------------------------
#
# Serve a scrivere driver per una macchina che non si ha sotto mano: si avvia
# la', guarda dentro se stessa e lascia il referto su un file del dischetto.
# Non dipende da $(FLOPPY_IMG): e' un'immagine sua, con dentro il minimo.
# ! LE DIPENDENZE SONO TUTTE QUELLE CHE mksonda.sh COPIA DENTRO, e non solo
# quelle di cui il dischetto non puo' fare a meno per avviarsi. Con l'elenco
# corto l'immagine risultava «aggiornata» dopo aver ricompilato automount, e ci
# finiva dentro la versione di prima — lo stesso modo di sbagliare dell'ISO che
# non si rifaceva.
# ! TUTTO QUEL CHE mksonda.sh COPIA, IN UNA LISTA SOLA. Le due regole che
# chiamano quel copione — dist/sonda.img e test-aa3k — avevano ognuna la
# propria lista, e tutte e due si erano fermate a prima che la rete entrasse
# nel dischetto. Il risultato e' la quinta puntata della famiglia di difetti
# descritta sopra $(FLOPPY_IMG), e stavolta e' costata di piu' delle altre:
#
# ! E' SUCCESSO, IL 14 SETTEMBRE 2026. Corretto il difetto di sis900.drv che
# teneva ferma la ricezione, `make test-aa3k` ha detto che era tutto
# aggiornato e ha rifatto l'immagine con IL DRIVER VECCHIO — perche'
# sis900.drv non era fra le sue prerequisite. E il driver nuovo pesa quanto
# quello vecchio, 31580 byte tutti e due: guardando l'elenco del dischetto
# non si vedeva niente di strano. Ci voleva un md5.
#
# ! E mksonda.sh UN FILE CHE MANCA LO SALTA CON UN AVVISO, non si ferma. E'
# giusto che sia cosi' — quel dischetto si fa anche a meta' albero — ma vuol
# dire che l'unica difesa e' questa lista, piu' il controllo che la confronta
# con gli elenchi dentro il copione.
# ! STAGE1 E STAGE2 STANNO DENTRO LA LISTA, e non e' pignoleria: e' il difetto
# trovato il 14 settembre 2026. I bersagli test-aa3k* sono finti e chiamano un
# sub-make con `RAMDISCO=1 kernel $(SONDA_CONTENUTO)`: quel che non e' in
# questa lista NON SI RICOSTRUISCE, e stage2 non c'era.
#
# ! E STAGE2 E' PROPRIO QUELLO CHE RAMDISCO CAMBIA. Il dischetto usciva con lo
# stage2 dell'ultima make qualunque — se era una `make floppy`, cioe'
# RAMDISCO=0, il volume in RAM non veniva creato e la radice finiva su
# fat12.c invece che su fat.c.
#
# ! IL SINTOMO ERA IRRICONOSCIBILE: «comando non trovato: netdetect». fat12.c
# i nomi lunghi non li legge affatto, e netdetect e automount sono gli unici
# due programmi del dischetto con NOVE lettere: su FAT diventano NETDET~1 e
# AUTOMO~1 e la shell non li trova. Tutto il resto sta in 8.3 e funzionava,
# quindi sembrava un guasto dei due programmi invece che dell'avvio.
SONDA_CONTENUTO := $(STAGE1_BIN) $(STAGE2_BIN) $(SONDA_OUT) \
    $(SHELL_BIN) $(LS_BIN) $(CP_BIN) $(KEYMAP_BIN) $(SHUTDOWN_BIN) \
    $(HWINFO_BIN) $(MOUNT_BIN) $(DISK_BIN) \
    $(FDISK_BIN) $(MKFS_BIN) $(INSTALL_BIN) $(MKDIR_BIN) $(SCARICA_BIN) \
    $(NETUPDATE_BIN) $(EXHTTP_SO) \
    $(BLKSCAN_BIN) $(AUTOMOUNT_BIN) $(NETDETECT_BIN) $(IPCFG_BIN) \
    $(PING_BIN) $(DHCP_BIN) $(HOST_BIN) $(AUDIO_BIN) $(TELNETD_BIN) \
    $(KBD_DRV_OUT) $(SVGA_DRV_OUT) $(PCI_DRV_OUT) $(UHCI_OUT) $(XHCI_OUT) \
    $(EHCI_OUT) $(OHCI_OUT) $(SIS_OUT) $(MAPPA_OUT) $(FETTA_OUT) \
    $(SIS900_DRV_OUT) $(NE2K_DRV_OUT) $(PCNET_DRV_OUT) $(E1000_DRV_OUT) \
    $(NFORCE_DRV_OUT) \
    $(IP_DRV_OUT) $(AC97_DRV_OUT) $(CARDBUS_DRV_OUT)

# ! IL CONTROLLO LEGGE GLI ELENCHI DAL COPIONE, non da una copia scritta qui.
# La verita' su cosa finisce sul dischetto sta in tools/mksonda.sh, nelle
# quattro righe PROGRAMMI, PROGRAMMI_CD, DRIVER e DRIVER_CD: chi ne aggiunge
# una voce non deve ricordarsi anche del Makefile, deve solo scoprire che
# `make` si ferma e gli dice dove aggiungerla.
#
# ! E' UNA PREREQUISITA D'ORDINE, dopo la barra, per la stessa ragione di
# verifica-dipendenze-floppy: e' un bersaglio finto e fra le prerequisite
# normali terrebbe l'immagine perennemente scaduta.
.PHONY: verifica-dipendenze-sonda
verifica-dipendenze-sonda:
	@dichiarati=""; \
	for f in $(SONDA_CONTENUTO); do \
	    dichiarati="$$dichiarati $$(basename $$f)"; \
	done; \
	manca=""; \
	for var in PROGRAMMI PROGRAMMI_IN_PIU PROGRAMMI_CD PROGRAMMI_CD_IN_PIU PROGRAMMI_CD_INSTALLA DRIVER DRIVER_CD DRIVER_CD_IN_PIU DRIVER_CD_INSTALLA; do \
	    voci=$$(sed -n "s/^$$var=\"\(.*\)\"$$/\1/p" $(TOOLS_DIR)/mksonda.sh); \
	    for n in $$voci; do \
	        case " $$dichiarati " in \
	            *" $$n "*) ;; \
	            *) manca="$$manca $$n";; \
	        esac; \
	    done; \
	done; \
	if [ -n "$$manca" ]; then \
	    echo "[ERRORE] mksonda.sh lo copia ma non e' fra le dipendenze:$$manca"; \
	    echo "         l'immagine non si rifa' quando cambia: resta VECCHIA,"; \
	    echo "         senza nessun errore, e se la dimensione non cambia non"; \
	    echo "         se ne accorge nessuno. Aggiungilo a SONDA_CONTENUTO."; \
	    exit 1; \
	fi; \
	echo "[OK] ogni file di mksonda.sh e' fra le dipendenze del dischetto"

$(SONDA_IMG): Makefile $(STAGE1_BIN) $(STAGE2_BIN) $(KERNEL_BIN) \
              $(SONDA_CONTENUTO) $(TOOLS_DIR)/mksonda.sh \
              | dirs verifica-dipendenze-sonda
	@echo "=== Creazione del dischetto della sonda ==="
	@chmod +x $(TOOLS_DIR)/mksonda.sh
	@$(TOOLS_DIR)/mksonda.sh

# ! `make sonda` FORZA RAMDISCO=1, e non e' una comodita'. Questo dischetto
# esiste per le macchine il cui lettore il kernel non sa usare — e' nato per un
# portatile che ha il floppy sull'USB — quindi senza il volume in RAM si
# avvierebbe fino al kernel e poi si fermerebbe senza radice, che e' esattamente
# il guasto che deve aggirare. Chi lo vuole senza sa gia' cosa scrivere:
#     make RAMDISCO=0 dist/sonda.img
.PHONY: sonda
sonda:
	@$(MAKE) --no-print-directory RAMDISCO=1 kernel $(SONDA_IMG)

# --- Il dischetto di prova dell'Acer Aspire 3000 -----------------------------
#
# Stessa immagine della sonda, altro nome: serve a tenere separato il dischetto
# con cui si prova QUELLA macchina da quello di sempre. Anche questo con la
# radice in RAM, perche' li' il lettore sta sull'USB e senza non si arriva a
# una shell.
TEST_AA3K_IMG := $(DIST_DIR)/test_aa3k.img

.PHONY: test-aa3k
test-aa3k: verifica-dipendenze-sonda
	@$(MAKE) --no-print-directory RAMDISCO=1 kernel $(SONDA_CONTENUTO)
	@COMPLETO=1 MODO_VIDEO=0 $(TOOLS_DIR)/mksonda.sh $(TEST_AA3K_IMG)
	@# ! SI DICE QUAL E' IL sis900.drv CHE STA DENTRO. E' il motivo per cui
	@# questo dischetto esiste, e il 14 settembre 2026 e' stato rifatto con
	@# quello vecchio senza che si vedesse: stessa dimensione al byte. Il
	@# numero qui sotto e' l'unica cosa che lo distingue, e si confronta con
	@#     md5sum build/drivers-cd/sis900.drv
	@echo "     sis900.drv sul dischetto: $$(mtype -i $(TEST_AA3K_IMG) \
	    ::/dev/sis900.drv 2>/dev/null | md5sum | cut -c1-32)"
	@echo "     sis900.drv appena costruito: $$(md5sum $(SIS900_DRV_OUT) | cut -c1-32)" 

# --- Lo stesso dischetto, ma che parte in 800x600 ----------------------------
#
# ! SERVE PERCHE' `svga.drv` NON PUO' PIU' FARLO. Quel comando scrive il byte
# dentro /LOADER.BIN della RADICE, e con la radice in RAM quella e' una copia
# che sparisce allo spegnimento: il 10 settembre 2026 due referti presi «in due
# modalita'» sono usciti identici, tutti e due in testo, perche' la scrittura
# era riuscita su un disco che non esisteva piu'.
#
# La sottrazione fra i due referti e' la ricetta del modeset nativo (@SIS), e
# per averli servono due DISCHETTI diversi, non due comandi.
TEST_AA3K_800 := $(DIST_DIR)/test_aa3k_800.img

.PHONY: test-aa3k-800
test-aa3k-800: test-aa3k
	@COMPLETO=1 MODO_VIDEO=2 $(TOOLS_DIR)/mksonda.sh $(TEST_AA3K_800)
	@echo "     ! questo parte in 800x600: il referto che ne esce e' quello"
	@echo "       della modalita' grafica, da sottrarre a quello in testo."

# --- Il dischetto che si fa guidare dalla rete -------------------------------
#
# ! SERVE PERCHE' LA MACCHINA STA IN UN'ALTRA STANZA. L'Acer non si porta qui,
# non ha un modo di copiare uno schermo, e ogni domanda fatta a mano costa un
# viaggio: e' lo stesso motivo per cui esiste `sis900.drv -debug`, portato alle
# sue conseguenze. Adesso che la rete va, la macchina si puo' guidare da qui.
#
# Avvia tutto come test-aa3k, poi chiede l'indirizzo col DHCP e apre una shell
# telnet. L'indirizzo lo stampa `ipcfg` sullo schermo dell'Acer, ed e' l'unica
# cosa che bisogna leggere di la'.
#
# ! LA SHELL E' SENZA PASSWORD, E VA DETTO OGNI VOLTA. Chi arriva sulla porta
# 23 si trova un /bin/sh da amministratore. Su una rete di casa, per provare i
# driver di una macchina che sta in un'altra stanza, e' esattamente quel che
# serve; su qualunque altra rete e' una porta aperta. Per questo e' un
# BERSAGLIO A PARTE e non un'aggiunta a dist/sonda.img: il dischetto della
# sonda telnetd ce l'ha a bordo e non lo avvia nessuno.
TEST_AA3K_REMOTO := $(DIST_DIR)/test_aa3k_remoto.img

.PHONY: test-aa3k-remoto
test-aa3k-remoto: verifica-dipendenze-sonda
	@$(MAKE) --no-print-directory RAMDISCO=1 kernel $(SONDA_CONTENUTO)
	@COMPLETO=1 REMOTO=1 MODO_VIDEO=0 $(TOOLS_DIR)/mksonda.sh $(TEST_AA3K_REMOTO)
	@echo ""
	@echo "  Questo dischetto apre una shell TELNET SENZA PASSWORD sulla"
	@echo "  porta 23. Leggi l'indirizzo che stampa ipcfg all'avvio e da qui:"
	@echo "      telnet QUELL-INDIRIZZO"
	@echo ""

# --- Le tre risoluzioni insieme ----------------------------------------------
#
# ! SERVONO TUTTE E TRE PERCHE' NON SI SA QUALE OFFRA QUELLA SCHEDA. Una VGA
# integrata elenca i modi che il suo BIOS ha deciso di elencare, e non e' detto
# che ci sia quello che chiediamo — ne' che sia lineare. Stage 2 adesso dice
# perche' ha rinunciato («nessuno alla risoluzione chiesta», «solo a banchi»,
# «non a 16, 24 o 32 bit»), ma la risposta la da' la macchina: tanto vale avere
# i tre dischetti pronti e provarli in fila.
.PHONY: test-aa3k-video
test-aa3k-video: test-aa3k
	@COMPLETO=1 MODO_VIDEO=1 $(TOOLS_DIR)/mksonda.sh $(DIST_DIR)/test_aa3k_640.img
	@COMPLETO=1 MODO_VIDEO=2 $(TOOLS_DIR)/mksonda.sh $(TEST_AA3K_800)
	@COMPLETO=1 MODO_VIDEO=3 $(TOOLS_DIR)/mksonda.sh $(DIST_DIR)/test_aa3k_1024.img
	@echo ""
	@echo "  Tre dischetti, una risoluzione l'uno:"
	@echo "    dist/test_aa3k_640.img    640x480"
	@echo "    dist/test_aa3k_800.img    800x600"
	@echo "    dist/test_aa3k_1024.img   1024x768"
	@echo "  Se lo schermo resta in testo, Stage 2 dice perche' in una riga"
	@echo "  che comincia con 'VESA:'. E' quella la cosa da riportare."

# --- Il CD della sonda: per le macchine il cui lettore sta sull'USB ----------
#
# ! E' UN CD LA CUI IMMAGINE D'AVVIO E' UN SISTEMA INTERO. Il CD di EX-OS
# normale usa dist/floppy.img come immagine El Torito e poi PASSA al CD: il
# sistema che gira e' quello sul disco ottico. Qui no — su quella macchina il
# CD, dopo il modo protetto, non si legge piu'. Percio' l'immagine d'avvio e'
# dist/sonda.img, che si porta dentro tutto quel che serve, e il volume finisce
# in RAM (RAMDISCO=1): da li' in poi il lettore puo' anche sparire.
#
# Si costruisce sempre con RAMDISCO=1, perche' senza non avrebbe senso:
#     make sonda-cd
# =============================================================================
# installa — IL DISCHETTO CHE INSTALLA DALLA RETE (7 ottobre 2026)
#
#     make installa      -> dist/installa.img
#
# ! 2,88 MB DAL 4 DICEMBRE 2026 (kernel 0.382, scelta dell'utente): il kernel
# da solo fa 504 KB e con driver, exhttp.so e /lib/ld-exos.so l'1,44 non
# bastava nemmeno compresso. Stessa forma della chiavetta (tools/mksonda.sh).
# Per una macchina senza lettore CD: 2,88 MB che si caricano tutti in RAM
# (quindi partono anche da una chiavetta o da un lettore USB), con gli attrezzi
# del disco, la rete e netupdate. Si installa sul disco il sistema piccolo che
# sta girando, e da li' netupdate scarica il resto. Cosa c'e' dentro e perche'
# sta in tools/mksonda.sh, accanto a INSTALLA.
# =============================================================================
INSTALLA_IMG := $(DIST_DIR)/installa.img

.PHONY: installa
installa: verifica-dipendenze-sonda
	@$(MAKE) --no-print-directory RAMDISCO=1 kernel $(SONDA_CONTENUTO)
	@INSTALLA=1 $(TOOLS_DIR)/mksonda.sh $(INSTALLA_IMG)
	@echo ""
	@echo "  Su una chiavetta (LA CANCELLA):  dd if=$(INSTALLA_IMG) of=/dev/sdX bs=512"
	@echo "  Poi si avvia il PC da li': le istruzioni compaiono a schermo."

# =============================================================================
# make support — dist/support: driver e programmi da AGGIUNGERE a un sistema
# gia' installato (8 ottobre 2026)
#
# Il dischetto che installa non ha posto per tutti i driver, e non deve: sul
# disco finisce un sistema piccolo, e quel che manca arriva da qui. Il
# contenuto di dist/support si copia su una chiavetta FAT32, oppure si
# masterizza dist/support.iso; sul PC, da EX-OS:
#
#     /USB/HDD0p1/aggiungi        (chiavetta; `ls /USB` dice il nome)
#     /cdrom/aggiungi             (CD)
#
# `aggiungi` copia dev/ in /dev e bin/ in /bin senza chiedere, e accende la
# rete in /boot/autoexec.sh se non c'e': al riavvio funziona.
# =============================================================================
SUPPORT_DIR := $(DIST_DIR)/support
SUPPORT_ISO := $(DIST_DIR)/support.iso
# ! `=` e non `:=`: DRIVER_SOLO_CD_OUT e' definita piu' in basso.
SUPPORT_DRIVER     = $(DRIVER_SOLO_CD_OUT) $(UHCI_OUT) $(XHCI_OUT)
SUPPORT_PROGRAMMI  = $(SHELL_BIN) $(DMESG_BIN) $(SMPPROVA_BIN) $(CPU_BIN) $(AHCI_CMD_BIN) $(AUTOMOUNT_BIN) $(BLKSCAN_BIN) $(NETDETECT_BIN) $(IPCFG_BIN) $(PING_BIN) $(DHCP_BIN) \
                     $(HOST_BIN) $(SCARICA_BIN) $(NETUPDATE_BIN) $(HWINFO_BIN)

.PHONY: support
support: dirs
	@$(MAKE) --no-print-directory $(AGGIUNGI_BIN) $(SUPPORT_DRIVER) $(SUPPORT_PROGRAMMI)
	@mkdir -p $(SUPPORT_DIR)/dev $(SUPPORT_DIR)/bin
	@cp -f $(AGGIUNGI_BIN) $(SUPPORT_DIR)/aggiungi
	@cp -f $(SUPPORT_DRIVER) $(SUPPORT_DIR)/dev/
	@cp -f $(SUPPORT_PROGRAMMI) $(SUPPORT_DIR)/bin/
	@cp -f SUPPORT.txt $(SUPPORT_DIR)/LEGGIMI.txt
	@python3 $(TOOLS_DIR)/mkiso.py $(SUPPORT_ISO) --da $(SUPPORT_DIR) --etichetta "EXOS SUPPORT" >/dev/null
	@echo "[OK] $(SUPPORT_DIR): $$(ls $(SUPPORT_DIR)/dev | wc -l) driver, $$(ls $(SUPPORT_DIR)/bin | wc -l) programmi"
	@echo ""
	@echo "  Chiavetta: copia il CONTENUTO di $(SUPPORT_DIR) su una chiavetta FAT32"
	@echo "  CD:        masterizza $(SUPPORT_ISO)"
	@echo "  Sul PC:    /USB/HDD0p1/aggiungi   oppure   /cdrom/aggiungi"

SONDA_ISO := $(DIST_DIR)/sonda.iso

.PHONY: sonda-cd
sonda-cd:
	@$(MAKE) --no-print-directory RAMDISCO=1 kernel sonda
	@echo "=== CD della sonda (radice in RAM) ==="
	@python3 $(ISO_MKISO) $(SONDA_ISO) --da $(ISOX_ROOT) \
	    --avvio $(SONDA_IMG) --etichetta "EXOS SONDA"
	@echo "[OK] CD della sonda: $(SONDA_ISO)"
	@echo "     ! il sistema che gira e' quello DENTRO l'immagine d'avvio,"
	@echo "       copiato in RAM: il lettore serve solo fino al kernel."

.PHONY: img
img: floppy

# =============================================================================
# CD DEGLI STRUMENTI
#
# Un secondo supporto, separato dal floppy e volutamente NON avviabile:
# ci va cio' che in 1.44 MB non entra e che non serve a tutti. Il primo
# inquilino previsto e' TCC, in /bin.
#
# PERCHE' UN CD E NON UN FLOPPY PIU' GRANDE. Il floppy e' il supporto di
# avvio e deve restare quello collaudato; gli strumenti cambiano spesso,
# pesano e non devono poter rompere l'avvio. Il CD e' anche in sola
# lettura per costruzione, il che e' esattamente cio' che si vuole da un
# disco di strumenti: nessuno puo' modificarli per sbaglio.
#
# L'immagine si costruisce con tools/mkiso.py (niente genisoimage in
# questo ambiente) e porta sia i nomi ISO 9660 sia quelli Joliet, cosi'
# `ls /cdrom` mostra i nomi veri.
#
# NON fa parte di `make all`: il floppy e' l'artefatto principale, e chi
# compila il sistema non deve aspettare un CD che magari non usera'.
# =============================================================================
ISO_ROOT    := $(BUILD_DIR)/iso
ISO_IMG     := $(DIST_DIR)/exos-tools.iso
# Dove la build dei binutils nativi ha lasciato as-new e ld-new. Fuori dal
# repository di proposito: sono binari di 7 MB costruiti da sorgenti di
# terzi. Si sovrascrive dalla riga di comando se sta altrove:
#     make iso BINUTILS_NATIVI=~/altro/build
BINUTILS_NATIVI ?= $(call dentro,exos-native)/build-nativi
# Il sysroot del bersaglio, dove tools/gcclibs-exos/prepara-gcclibs.sh
# installa GMP, MPFR e MPC. Se ci sono, il CD porta anche /bin/provamp.
CROSS_SYSROOT   ?= $(call dentro,exos-cross)/i386-exos

# Dove il canadian cross ha lasciato cc1, xgcc e cpp. Si preferisce
# l'albero costruito con --enable-checking=release; se non c'e' si ripiega
# su quello con i controlli di sviluppo, DICENDOLO — un cc1 di 40 MB e uno
# di 25 si comportano allo stesso modo e si distinguono solo dal peso, che
# e' esattamente cio' che conta su una macchina piccola.
# Dove sta la cross toolchain i386-exos. Si puo' sovrascrivere da riga
# di comando: make iso EXOS_CROSS=/altro/percorso
EXOS_CROSS ?= $(call dentro,exos-cross)

# ! IL CROSS SE LO METTE NEL PATH IL MAKEFILE, non chi lancia make.
#
# Le ricette qui sotto chiamano i386-exos-gcc, -g++ e -strip per nome. Se
# non sono nel PATH la costruzione del CD muore a meta' con «i386-exos-gcc:
# not found» — dopo aver gia' copiato binutils, GCC e 129 MB di albero,
# cioe' al punto piu' tardo e piu' caro. E la cosa che manca non manca
# affatto: sta in $(EXOS_CROSS)/bin, che questo Makefile conosce gia'
# perche' e' da li' che prende libgcc.a e gli header del bersaglio.
#
# Non puo' oscurare niente: i binari del cross hanno tutti il prefisso
# i386-exos-, che nessun programma di sistema usa.
export PATH := $(EXOS_CROSS)/bin:$(PATH)

# Where tools/openssl-exos/costruisci.sh leaves libcrypto.a, libssl.a and
# include/ (OpenSSL 4.1.0, all its headers: the generated ones included).
OPENSSL_BUILD ?= $(call dentro,openssl-build-exos)
# GNU make per EX-OS: lo costruisce tools/make-exos/prepara-make.sh
MAKE_NATIVO   ?= $(call dentro,exos-native)/build-make
# NASM per EX-OS: lo costruisce tools/nasm-exos/prepara-nasm.sh
NASM_NATIVO   ?= $(call dentro,exos-native)/build-nasm

# =============================================================================
# FreeBASIC — UNA VERSIONE SOLA, DICHIARATA IN UN POSTO SOLO
#
# Dal 12 agosto 2026 il compilatore installato e' la 1.10.1, che dentro EX-OS
# ha chiuso il PUNTO FISSO: gen2 e gen3 identiche byte per byte, verificato
# con /bin/cmp. Prima era la 1.07.3.
#
# ! TRE COSE DEVONO MUOVERSI INSIEME, E STANNO IN DUE POSTI DIVERSI:
#
#     $(FB_NATIVO)/fbc                     il compilatore
#     $(FB_NATIVO)/libfb.a, fbrt0.o        la sua runtime
#     $(FB_SORGENTI)/inc/*.bi              i suoi header
#
# Un fbc 1.10.1 con gli header della 1.07 non e' «quasi giusto»: e' un
# compilatore che accetta dichiarazioni che la sua runtime non ha, e il
# guasto si vede al link su simboli mai visti — o non si vede affatto.
#
# ! PER QUESTO NON BASTA IL COMMENTO: C'E' UN CONTROLLO. La versione si
# LEGGE dal binario e dall'albero e si confrontano (vedi verifica-fb piu'
# sotto). Cambiare una variabile e dimenticare l'altra e' esattamente il
# genere di errore che un commento non ferma.
#
# PER PASSARE A UNA VERSIONE PIU' NUOVA si cambia SOLO questa riga, dopo
# aver costruito il compilatore con tools/freebasic-exos/prepara-fb110.sh 32:
FB_VERSIONE   ?= 1.10.1

# (the sources are fetched, asking, at the top of this Makefile: FREEBASIC
# next to QuickJS's question, before tools/ambiente.sh looks for them)

# L'albero si cerca dove si scompattano i pacchetti e, per compatibilita',
# anche nella radice — la 1.07.3 stava li'. Nessuno dei due e' tracciato in
# git: sono sorgenti di terzi, come quelli di GCC.
FB_SORGENTI   ?= $(patsubst %/.,%,$(firstword \
                   $(wildcard freebasic/FreeBASIC-$(FB_VERSIONE)-source-bootstrap/.) \
                   $(wildcard FreeBASIC-$(FB_VERSIONE)-source-bootstrap/.)))

# La costruzione incrociata da cui vengono fbc, libfb.a e fbrt0.o.
# La produce tools/freebasic-exos/prepara-fb110.sh 32 (voce 173; la 1.07.3 era prepara-fb.sh).
FB_NATIVO     ?= $(call dentro,fb-build-110)

# Le due versioni LETTE, non dichiarate: una dal binario, una dall'albero.
# Se non combaciano la costruzione si ferma.
FB_VER_BIN     = $(shell grep -ao 'Version [0-9][0-9.]*' $(FB_NATIVO)/fbc \
                          2>/dev/null | head -1 | sed 's/^Version //')
FB_VER_SRC     = $(shell sed -n 's/^FBVERSION *:*= *//p' \
                          $(FB_SORGENTI)/version.mk 2>/dev/null | head -1)

# =============================================================================
# I sorgenti che il CD porta in /freebasic, per RICOSTRUIRE FreeBASIC dentro
# EX-OS.
#
# ! E' UNA VARIABILE A PARTE E NON $(FB_SORGENTI), e la separazione serve.
# FB_SORGENTI e' l'albero da cui e' stato costruito il `fbc` che va sul CD:
# da li' si prendono anche i suoi .bi, e i due DEVONO combaciare — un fbc
# 1.07 con gli header di un'altra versione e' un compilatore che accetta
# dichiarazioni che la sua runtime non ha.
#
# Questa invece dice solo «quale albero mettere sul CD perche' qualcuno provi
# a costruirlo». Puntarla a una versione NUOVA e' esattamente il modo di
# provare se EX-OS riesce a compilarla, senza toccare il compilatore che gia'
# funziona:
#
#     make iso FB_SORGENTI_CD=freebasic/FreeBASIC-1.10.1-source-bootstrap
#
# ! SI VUOLE IL PACCHETTO «source-bootstrap», non «linux-x86_64». Quello con
# il nome di una piattaforma e' la distribuzione BINARIA: porta bin/, lib/ e
# include/ gia' compilati per QUELLA macchina, e non ha nessun src/. Non c'e'
# niente da compilare e i binari non servono a EX-OS. La regola qui sotto lo
# controlla e lo dice, invece di mettere sul CD 47 MB inservibili.
FB_SORGENTI_CD ?= $(FB_SORGENTI)

# Un SECONDO albero, per provare a portare una versione piu' nuova senza
# perdere quella che si costruisce.
#
# ! NE SERVONO DUE SUL CD, e la ragione e' che fanno due mestieri diversi:
# /freebasic e' l'albero della versione INSTALLATA — quella con cui il punto
# fisso e' chiuso — e /freebasic-nuovo e' il bersaglio di lavoro. Sostituire
# il primo col secondo toglierebbe l'unico riferimento contro cui
# confrontarsi proprio mentre si porta il nuovo.
#
# ! QUALE SIA «L'INSTALLATA» CAMBIA NEL TEMPO, e il 12 agosto 2026 e'
# cambiata: era la 1.07.3, ora e' la 1.10.1, che qui dentro ha chiuso il
# punto fisso a tre generazioni. Questo commento parla di RUOLI, non di
# numeri di versione: il numero sta in FB_VERSIONE, in un posto solo.
#
# Prende da se' quello che c'e' sotto freebasic/: e' la directory in cui si
# scompattano i pacchetti (vedi .gitignore). Vuota = niente secondo albero.
#
# ! SI ESCLUDE L'ALBERO GIA' USATO COME RIFERIMENTO. Da quando FB_SORGENTI
# punta anch'esso sotto freebasic/, senza questo filtro lo stesso albero
# finirebbe sul CD DUE VOLTE — 9 MB in doppio e due copie che chi legge
# crede diverse.
FB_SORGENTI_NUOVI ?= $(firstword $(filter-out $(FB_SORGENTI)/., \
                                    $(wildcard freebasic/*/.)))

# ! DUE CANDIDATI, IN ORDINE: prima la build con C++ (cc1 E cc1plus), poi
# quella con il solo C. Serve mentre la prima si costruisce — sono ore a
# -j1 — cosi' il CD continua a portare un compilatore funzionante invece
# di restare senza.
GCC_NATIVO_REL  ?= $(call dentro,gcc-build-cpp)/gcc
GCC_NATIVO_CHK  ?= $(call dentro,gcc-build-rel)/gcc
ISO_LEGGIMI := $(TOOLS_DIR)/iso/leggimi.txt
ISO_MKISO   := $(TOOLS_DIR)/mkiso.py

# ! IL CD DIPENDE ANCHE DAI BINARI CHE IMPACCHETTA, e all'inizio no.
# binutils e GCC nativi stanno FUORI da questo albero (in $(HOME)), quindi
# make non poteva accorgersi che erano cambiati: dopo aver rilinkato cc1,
# `make iso` diceva che era tutto aggiornato e il CD continuava a portare
# la versione di ore prima. Ci sono cascato due volte in un giorno — la
# prima col floppy, vedi PROGRAMMI_FLOPPY.
#
# $(wildcard ...) e non il percorso nudo: se quei binari non ci sono, la
# lista e' vuota e il CD si fa lo stesso (dicendo che mancano), invece di
# fallire con "nessuna regola per costruire".
BINARI_ESTERNI := $(wildcard $(GCC_NATIVO_REL)/cc1) $(wildcard $(GCC_NATIVO_CHK)/cc1) \
                  $(wildcard $(BINUTILS_NATIVI)/gas/as-new) \
                  $(wildcard $(BINUTILS_NATIVI)/ld/ld-new) \
                  $(wildcard $(BINUTILS_NATIVI)/binutils/ar) \
                  $(wildcard $(OPENSSL_BUILD)/libcrypto.a) \
                  $(wildcard $(EXOS_CROSS)/i386-exos/lib/libc.a) \
                  $(wildcard $(FB_NATIVO)/fbc) \
                  $(wildcard $(MAKE_NATIVO)/make) \
                  $(wildcard $(NASM_NATIVO)/nasm)

# ! TUTTO tools/iso/, NON UN ELENCO SCRITTO A MANO — 13 agosto 2026.
#
# Qui c'era la lista dei sorgenti di prova, battuta a mano, e ne mancavano
# CINQUE: prova-fb.bas, prova-fb2.bas, prova-gcc.c, prova-ssl.c e
# strumenti.txt finivano sul CD senza esserne dipendenze. Cambiarli non
# rifaceva l'immagine, cioe' esattamente il difetto che il 13 agosto e'
# costato tre corse con uhci.drv — qui trovato guardando invece che
# sbattendoci contro.
#
# ! LA CURA NON E' AGGIUNGERE I CINQUE CHE MANCANO. Quella lista si e'
# staccata dalla realta' una volta e si stacchera' ancora: ogni prova nuova
# e' un'occasione di dimenticarsene, e il sintomo non somiglia a un errore.
# `tools/iso/` esiste SOLO per riempire questo CD, quindi la lista giusta e'
# la directory: una sola, e non puo' divergere da se stessa.
#
# La sottodirectory si toglie e si riprende file per file: come prerequisita
# una directory porta la propria data, che cambia anche quando dentro non
# cambia niente di rilevante.
ISO_PROVE := $(filter-out %/prova-make,$(wildcard $(TOOLS_DIR)/iso/*)) \
             $(wildcard $(TOOLS_DIR)/iso/prova-make/*)

# ! UNA LISTA SOLA ANCHE PER I DOCUMENTI, usata sia qui che nella ricetta
# che li copia. KERNEL_CORE_NOTES.md finiva in doc/ senza essere una
# dipendenza, ed e' lo stesso modo di sbagliare in piccolo.
ISO_DOC := README.md README.it.md KERNEL_CORE_NOTES.md gpl-2.0.txt \
           INSTALLA-USB.txt INSTALLA-USB.en.txt

# ! I MANUALI VIAGGIANO COL CD, E IL MOTIVO E' CHE SERVONO PROPRIO LI'. La
# procedura di installazione la legge chi sta davanti a una macchina da
# installare: e' il momento in cui il README sul sito e' la cosa piu' lontana
# che ci sia. Sul CD invece c'e' gia', e `ls /cdrom/doc` la trova.
#
# ! E' UNA DIRECTORY, NON UN ELENCO DI FILE, apposta: un capitolo aggiunto
# domani ci finisce dentro senza che nessuno debba ricordarsi di questa riga.
# L'elenco che invecchia in silenzio e' lo stesso difetto che questo Makefile
# ha gia' pagato quattro volte altrove.
ISO_MANUALI := manuali

# ! IL CD PORTA I SORGENTI DI FreeBASIC, QUINDI NE DIPENDE — e non ne
# dipendeva. Trovato in diretta il 13 agosto 2026: ripulito il porting
# EX-OS della runtime (src/rtlib/exos/, che e' roba nostra), `make iso`
# ha risposto «nessuna operazione da eseguire». Il CD avrebbe continuato a
# portare i sorgenti di prima senza dirlo — lo stesso difetto di uhci.drv,
# in un posto dove nessuno lo cercava.
#
# ! SI USA find E NON UN ELENCO. Sono 1100 file e la ricetta li imbarca con
# tar: qualunque elenco scritto a mano sarebbe sbagliato il giorno dopo.
# Costa 40 ms a invocazione di make, ed e' il prezzo di un'immagine che sa
# dire quando e' scaduta.
#
# ! E SI FILTRA obj/ COME FA IL tar DELLA RICETTA. Sono i prodotti di una
# costruzione: dipenderne vorrebbe dire rifare il CD dopo ogni compilazione
# fatta dentro quell'albero, senza che il contenuto del CD cambi.
FB_CD_FILE := $(if $(wildcard $(FB_SORGENTI_CD)/makefile), \
                $(shell find $(FB_SORGENTI_CD)/src -type f -not -path '*/obj/*' 2>/dev/null) \
                $(wildcard $(FB_SORGENTI_CD)/makefile) \
                $(wildcard $(FB_SORGENTI_CD)/version.mk) \
                $(wildcard $(FB_SORGENTI_CD)/lib/fbextra.x))

# I documenti del porting, copiati in /freebasic sul CD. Anche questi in una
# variabile sola, usata qui e nella ricetta: vedi ISO_DOC.
FB_CD_DOC := $(wildcard $(TOOLS_DIR)/freebasic-exos/MODIFICHE-FBC.md) \
             $(wildcard $(TOOLS_DIR)/freebasic-exos/MODIFICHE-FBC.en.md) \
             $(wildcard $(TOOLS_DIR)/freebasic-exos/PORTING-$(FB_VERSIONE).it.txt) \
             $(wildcard $(TOOLS_DIR)/freebasic-exos/PORTING-$(FB_VERSIONE).en.txt)

# =============================================================================
# GLI STUB E GLI HEADER CHE VANNO SUL CD DEGLI STRUMENTI
#
# ! GLI HEADER PUBBLICI, e gli stub delle librerie FACOLTATIVE: sono quel che
# serve a chi compila DENTRO EX-OS per collegarsi alle librerie gia'
# installate in /exwin/lib invece di ricompilarsele dentro. Dal 19 novembre
# 2026 (voce 105) exwin.so, exdlg.so, exhttp.so, exhtml.so ed exdom.so si
# collegano come .so (exide lo fa), e i loro stub non ci sono piu'; restano
# quelli di excss ed exjs, che aprono la libreria con dlopen e sanno farne a
# meno. eximg si apre a mano con exlib, ma il suo header serve lo stesso.
# =============================================================================
# ! appmenu.h (voce 174, 14 December 2026): exwin.h includes it since the Start
# menu's tree (voce 140); it was not in this list, so every program built
# inside EX-OS with exwin.h stopped on "appmenu.h: no such file" (ExIDE on
# the .253). Every quoted #include of these headers must be in the list.
ESOS_STUB := lib/exwin/exwin.h      lib/exwin/appmenu.h      lib/include/exlib.h \
             lib/exdlg/exdlg.h \
             lib/excodice/excodice.h \
             lib/exhttp/exhttp.h      lib/exhttp/http.h \
             lib/exhtml/html.h \
             lib/excss/excss_stub.c   lib/excss/css.h \
             lib/exjs/exjs_stub.c     lib/exjs/exjs.h \
             lib/exdom/exdom.h \
             lib/eximg/eximg.h

$(ISO_IMG): Makefile $(BINARI_ESTERNI) $(ISO_MKISO) $(ISO_PROVE) $(ESOS_STUB) $(VLCAPRI_BIN) \
            lib/programma.ld \
            $(LIBC_SRC) $(LIBC_HDR) $(LIBC_START) \
            $(EXWIN_HDR) $(EXWIN_SRC) $(EXWIN_PEZZI) $(EXDB_HDR) $(EXTEMA_HDR) $(EXTEMA_SRC) $(WIN_PROTO) \
            $(ISO_DOC) $(FB_CD_FILE) $(FB_CD_DOC) $(LIBC_HDR) $(LIBC_DIN)
	@echo "=== Creazione CD degli strumenti ==="
	@# ! IL CONTROLLO CHE SAREBBE SERVITO. Qui dentro finiscono binari
	@# per i386-exos costruiti FUORI da questo Makefile (cc1, as, ld,
	@# libcrypto): se la libc ha cambiato un tipo dopo che sono stati
	@# costruiti, si collegano lo stesso e si rompono a caso — vedi
	@# tools/ricostruisci-bersaglio.sh per il caso vero. E' un AVVISO e
	@# non un errore: un CD con dentro roba vecchia si fa comunque, purche'
	@# chi lo fa lo sappia.
	@tools/ricostruisci-bersaglio.sh --verifica || \
	    echo "     !  vedi sopra: il CD conterra' binari con l'ABI vecchia"
	@mkdir -p $(DIST_DIR)
	@rm -rf $(ISO_ROOT)
	@mkdir -p $(ISO_ROOT)/exos/include $(ISO_ROOT)/exos/lib $(ISO_ROOT)/doc $(ISO_ROOT)/bin
	@cp $(ISO_LEGGIMI) $(ISO_ROOT)/leggimi.txt
	@cp $(TOOLS_DIR)/iso/prova.s $(ISO_ROOT)/prova.s
	@cp $(TOOLS_DIR)/iso/prova-mp.c $(ISO_ROOT)/prova-mp.c
	@cp $(TOOLS_DIR)/iso/prova-mat.c $(ISO_ROOT)/prova-mat.c
	@cp $(TOOLS_DIR)/iso/prova-cpp.cpp $(ISO_ROOT)/prova-cpp.cpp
	@cp -r lib/include/. $(ISO_ROOT)/exos/include/
	@# ! IL TOOLKIT VA SUL CD DEGLI STRUMENTI, o chi compila DENTRO EX-OS non
	@# lo trova. Ci vanno i tre header — C, C++ e FreeBASIC — e il sorgente
	@# della libreria: non c'e' un .a perche' ogni programma di EX-OS e' un
	@# eseguibile statico che si tira dietro cio' che usa, esattamente come
	@# fa gia' con libc.c.
	@cp $(EXWIN_HDR) $(EXWIN_SRC) $(EXWIN_PEZZI) $(EXDB_HDR) $(ISO_ROOT)/exos/include/ 2>/dev/null || true
	@# exwin.c draws with the themes: the engine and the ten themes beside it
	@cp $(EXTEMA_HDR) $(EXTEMA_SRC) $(ISO_ROOT)/exos/include/ 2>/dev/null || true
	@cp $(WIN_PROTO) $(ISO_ROOT)/exos/include/ 2>/dev/null || true
	@# ! E GLI STUB DELLE LIBRERIE CONDIVISE, dal 3 settembre 2026. Senza,
	@# chi compila dentro EX-OS poteva solo tirarsi dentro exwin.c INTERO —
	@# diciassette kilobyte di toolkit in ogni programma — mentre la
	@# libreria condivisa e' gia' installata in /exwin/lib. Lo stub e' il
	@# pezzo che manca perche' un programma compilato QUI si colleghi a
	@# QUELLA: sono poche righe per libreria, e senza di loro il CD degli
	@# strumenti non basta a costruire un programma grafico.
	@#
	@# ! E il .h accanto allo stub, per ognuna: uno stub senza il suo header
	@# non compila, e l'errore parla di tipi che non esistono.
	@for f in $(ESOS_STUB); do cp $$f $(ISO_ROOT)/exos/include/; done
	@# ! IL LINKER SCRIPT E' L'ALTRO PEZZO CHE MANCAVA. Senza -T il
	@# collegatore mette il programma dove gli pare, e il caricatore ELF di
	@# EX-OS lo cerca a 0x08000000: si ottiene un binario che non parte, con
	@# un messaggio che parla di ELF e non di indirizzi.
	@cp lib/programma.ld $(ISO_ROOT)/exos/programma.ld
	@# libexos_avvio.a e start.S: l'avvio di un programma collegato a
	@# /lib/ld-exos.so (voce 105), quello che fa la riga di exide
	@cp $(LIBC_DIN) $(LIBC_START) $(ISO_ROOT)/exos/
	@# Il catalogo degli strumenti: lo legge `toolinst` (cioe' anche
	@# `install -tools`) per sapere cosa c'e' sul CD e cosa si puo'
	@# scegliere. Sta DENTRO l'albero perche' descrive l'albero: un CD
	@# senza non e' rotto, si installa con il catalogo di scorta.
	@cp $(TOOLS_DIR)/iso/strumenti.txt $(ISO_ROOT)/exos/strumenti.txt
	@# --- Runtime del BERSAGLIO: quello che serve a COLLEGARE, non a compilare
	@#
	@# ! SONO OGGETTI i386-exos, NON DELLA MACCHINA CHE COSTRUISCE. Vengono
	@# dalla cross toolchain, ma sono gia' codice di EX-OS: `ld` nativo li
	@# legge qui dentro esattamente come li legge il cross su Linux.
	@#
	@# ! SENZA QUESTI IL DRIVER ARRIVA A META'. `gcc -c` ha bisogno solo di
	@# cpp, cc1 e as; `gcc -o programma` ha bisogno anche di crt0, di
	@# libgcc.a e di libc.a — e senza si ottiene un errore di `ld` su simboli
	@# che non c'entrano niente con il sorgente che si stava compilando.
	@set -e; \
	R=""; \
	for d in $(EXOS_CROSS) $(TOOLCHAIN_DIR)/exos-cross $(HOME)/exos-cross; do \
	    [ -f "$$d/i386-exos/lib/crt0.o" ] && R="$$d" && break; \
	done; \
	if [ -n "$$R" ]; then \
	    cp "$$R"/i386-exos/lib/crt0.o "$$R"/i386-exos/lib/libc.a $(ISO_ROOT)/exos/lib/ 2>/dev/null || true; \
	    for f in libm.a libpthread.a libdl.a librt.a; do \
	        [ -f "$$R/i386-exos/lib/$$f" ] && cp "$$R/i386-exos/lib/$$f" $(ISO_ROOT)/exos/lib/; \
	    done; \
	    for f in libgcc.a crti.o crtn.o crtbegin.o crtend.o; do \
	        [ -f "$$R"/lib/gcc/i386-exos/*/$$f ] && cp "$$R"/lib/gcc/i386-exos/*/$$f $(ISO_ROOT)/exos/lib/ || true; \
	    done; \
	    echo "     runtime del bersaglio da $$R: $$(ls $(ISO_ROOT)/exos/lib | tr '\n' ' ')"; \
	else \
	    echo "     runtime del bersaglio assente: /exos/lib vuota, gcc potra' solo compilare (-c)"; \
	    echo "     rimedio: tools/ricostruisci-bersaglio.sh libgcc e tools/ricostruisci-bersaglio.sh libm"; \
	fi
	@# ! LA STESSA VARIABILE CHE STA FRA LE PREREQUISITE. Scritti due volte,
	@# i due elenchi divergono: e' cosi' che KERNEL_CORE_NOTES.md e' finito
	@# sul CD senza che il CD dipendesse da lui.
	@cp $(ISO_DOC) $(ISO_ROOT)/doc/
	@# ! THE MANUALS TOO: since 21/11/2026 the README is a short page and
	@# what it used to hold (the news, the reference chapters) is in
	@# manuali/. A README here without them points at nothing.
	@cp -r $(ISO_MANUALI) $(ISO_ROOT)/doc/
	@# provacpp si costruisce con UNA RIGA e con g++, come su qualunque
	@# altro bersaglio: libstdc++ per i386-exos c'e' (dal 3 agosto 2026,
	@# vedi HANDOFF). Prima serviva compilare con g++ e collegare con gcc,
	@# perche' -lstdc++ non esisteva.
	@#
	@# I binutils NATIVI, se ci sono. Non stanno nel repository — sono
	@# 7 MB l'uno e si costruiscono da sorgenti di terzi (vedi
	@# tools/binutils-exos/leggimi.md) — quindi si copiano da dove li ha
	@# messi la build, e se non ci sono il CD si fa lo stesso.
	@#
	@# ! NON e' un ripiego silenzioso: il messaggio dice quale delle due
	@# cose e' successa, perche' un CD senza `as` e uno con `as` si
	@# distinguono solo provandoli, e la differenza va detta qui.
	@# Si TOLGONO i simboli di debug: sono i cinque sesti del file (7,3 MB
	@# contro 1,4) e non li legge nessuno — il caricatore di EX-OS mappa
	@# solo i segmenti PT_LOAD, e un debugger che li usi qui non c'e'.
	@# ! NON SOLO as E ld. Fino ad agosto 2026 di tutti i binutils nativi —
	@# che la build produce INSIEME, in una volta sola — se ne copiavano due,
	@# e gli altri sei restavano nella directory di build. Bastava a
	@# compilare e collegare a mano; non bastava piu' dal giorno che dentro
	@# EX-OS gira `make`, perche' la prima ricetta della runtime di FreeBASIC
	@# e' `ar rcs libfb.a <200 oggetti>` — e `ar` era li', gia' compilato per
	@# i386-exos, e non lo prendeva nessuno.
	@#
	@# ! ranlib E' UN FILE A PARTE, non un collegamento ad ar. Sui sistemi
	@# veri e' lo stesso binario sotto due nomi; qui EX-OS non ha i
	@# collegamenti, quindi la build ne produce due e se ne copiano due. Sono
	@# 1,3 MB in piu' a testa dopo lo strip.
	@#
	@# I nomi di destinazione sono quelli SENZA suffisso: la build li chiama
	@# `as-new`, `ld-new`, `nm-new`, `strip-new` perche' li costruisce accanto
	@# a quelli gia' installati sulla macchina, e `-new` non e' parte del nome
	@# del programma.
	@if [ -x "$(BINUTILS_NATIVI)/gas/as-new" ]; then \
	    set -e; \
	    for coppia in gas/as-new:as ld/ld-new:ld \
	                  binutils/ar:ar binutils/ranlib:ranlib \
	                  binutils/nm-new:nm binutils/strip-new:strip \
	                  binutils/objcopy:objcopy binutils/objdump:objdump; do \
	        da=$(BINUTILS_NATIVI)/$${coppia%%:*}; a=$(ISO_ROOT)/bin/$${coppia##*:}; \
	        [ -x "$$da" ] || continue; \
	        if command -v i386-exos-strip >/dev/null 2>&1; then \
	            i386-exos-strip -o $$a $$da; \
	        else \
	            cp $$da $$a; \
	        fi; \
	    done; \
	    printf 'binutils nativi per EX-OS (2.44): as ld ar ranlib nm strip objcopy objdump\n' \
	        > $(ISO_ROOT)/bin/leggimi.txt; \
	    echo "     binutils nativi da $(BINUTILS_NATIVI):"; \
	    echo "       $$(cd $(ISO_ROOT)/bin && ls as ld ar ranlib nm strip objcopy objdump 2>/dev/null | tr '\n' ' ')"; \
	    if [ -f $(CROSS_SYSROOT)/lib/libmpc.a ] && command -v i386-exos-gcc >/dev/null 2>&1; then \
	        i386-exos-gcc -O2 -o $(ISO_ROOT)/bin/provamp.tmp \
	            $(TOOLS_DIR)/iso/prova-mp.c -lmpc -lmpfr -lgmp && \
	        i386-exos-strip -o $(ISO_ROOT)/bin/provamp $(ISO_ROOT)/bin/provamp.tmp && \
	        rm -f $(ISO_ROOT)/bin/provamp.tmp && \
	        echo "     provamp: GMP + MPFR + MPC"; \
	    else \
	        echo "     GMP/MPFR/MPC assenti dal sysroot: niente provamp (rimedio: tools/ricostruisci-bersaglio.sh gcclibs)"; \
	    fi; \
	    if [ -f $(CROSS_SYSROOT)/lib/libm.a ] && command -v i386-exos-gcc >/dev/null 2>&1; then \
	        i386-exos-gcc -O2 -o $(ISO_ROOT)/bin/provamat.tmp \
	            $(TOOLS_DIR)/iso/prova-mat.c -lm && \
	        i386-exos-strip -o $(ISO_ROOT)/bin/provamat $(ISO_ROOT)/bin/provamat.tmp && \
	        rm -f $(ISO_ROOT)/bin/provamat.tmp && \
	        echo "     provamat: openlibm"; \
	    else \
	        echo "     libm assente dal sysroot: niente provamat (rimedio: tools/ricostruisci-bersaglio.sh libm)"; \
	    fi; \
	    if [ -f $(CROSS_SYSROOT)/lib/libstdc++.a ] && command -v i386-exos-g++ >/dev/null 2>&1; then \
	        i386-exos-g++ -O2 -o $(ISO_ROOT)/bin/provacpp.tmp \
	            $(TOOLS_DIR)/iso/prova-cpp.cpp -lm && \
	        i386-exos-strip -o $(ISO_ROOT)/bin/provacpp $(ISO_ROOT)/bin/provacpp.tmp && \
	        rm -f $(ISO_ROOT)/bin/provacpp.tmp && \
	        echo "     provacpp: libstdc++ (contenitori, string, eccezioni)"; \
	    else \
	        echo "     libstdc++ assente dal sysroot: niente provacpp (rimedio: tools/ricostruisci-bersaglio.sh libgcc)"; \
	    fi; \
	else \
	    printf 'Qui arrivera il compilatore: vedi /leggimi.txt\n' \
	        > $(ISO_ROOT)/bin/leggimi.txt; \
	    echo "     binutils nativi assenti ($(BINUTILS_NATIVI)): CD senza /bin"; \
	    echo "     rimedio: tools/ricostruisci-bersaglio.sh binutils"; \
	fi
	@# --- GCC nativo: cc1, il driver e il preprocessore ---------------------
	@# Stessa regola dei binutils: non stanno nel repository, si copiano da
	@# dove li ha lasciati il canadian cross, e se non ci sono il CD si fa
	@# lo stesso dicendo che mancano.
	@#
	@# ! SI DICE QUANTO PESANO. cc1 e' il file piu' grande che EX-OS abbia
	@# mai dovuto caricare, e la differenza fra l'albero `release` e quello
	@# con i controlli di sviluppo si vede solo in megabyte. Stamparlo qui
	@# evita di dover andare a misurare il CD per sapere quale dei due c'e'.
	@# ! IL NOME DEL DRIVER NON E' UN'ETICHETTA: xg++ diventa `g++` e non
	@# `gcc` perche' il driver decide DA COME E' STATO CHIAMATO se compilare
	@# in C o in C++, quale cc1 lanciare e se collegare libstdc++. Lo stesso
	@# binario sotto due nomi fa due mestieri; copiarne uno solo vorrebbe
	@# dire avere cc1plus sul CD e nessun modo di arrivarci.
	@set -e; \
	G=""; \
	if [ -x "$(GCC_NATIVO_REL)/cc1" ]; then G="$(GCC_NATIVO_REL)"; M="release"; \
	elif [ -x "$(GCC_NATIVO_CHK)/cc1" ]; then G="$(GCC_NATIVO_CHK)"; M="controlli di sviluppo"; \
	fi; \
	if [ -n "$$G" ]; then \
	    for b in cpp xgcc xg++; do \
	        [ -x "$$G/$$b" ] || continue; \
	        i386-exos-strip -o $(ISO_ROOT)/bin/$$b "$$G/$$b"; \
	    done; \
	    if [ -f $(ISO_ROOT)/bin/xgcc ]; then \
	        mv $(ISO_ROOT)/bin/xgcc $(ISO_ROOT)/bin/gcc; \
	    fi; \
	    if [ -f $(ISO_ROOT)/bin/xg++ ]; then \
	        mv $(ISO_ROOT)/bin/xg++ $(ISO_ROOT)/bin/g++; \
	    fi; \
	    echo "     GCC nativo incluso da $$G ($$M):"; \
	    for b in cpp gcc g++; do \
	        [ -f $(ISO_ROOT)/bin/$$b ] || continue; \
	        echo "       $$b  $$(du -h $(ISO_ROOT)/bin/$$b | cut -f1)"; \
	    done; \
	else \
	    echo "     GCC nativo assente: si costruisce con tools/gcc-exos/prepara-cc1.sh"; \
	fi
	@# --- L'ALBERO /exos: i percorsi che il driver ha COMPILATI DENTRO ----
	@#
	@# ! QUESTA DISPOSIZIONE NON E' UNA SCELTA NOSTRA, e' quella che xgcc
	@# cerca a runtime perche' e' stato configurato con --prefix=/exos.
	@#
	@# ! E ALLA FINE gcc, g++ E cpp VENGONO TOLTI DA /bin. Ci arrivano
	@# perche' e' da li' che si copiano dentro /exos/bin, ma da /cdrom/bin
	@# NON POSSONO FUNZIONARE: il driver calcola il proprio prefisso come
	@# <dir del binario>/.., cioe' /cdrom, e li' non ci sono ne' libexec/
	@# ne' lib/gcc/. Lasciandoli, `gcc` trovato nel PATH era sempre quello
	@# rotto — /cdrom/bin viene prima di /exos/bin — e rispondeva
	@#
	@#     gcc: fatal error: cannot execute 'cc1': file o directory inesistente
	@#
	@# anche su un sistema dove gli strumenti erano installati e
	@# funzionanti. Un binario che non puo' che fallire, messo dove viene
	@# trovato per primo, e' peggio di un binario assente. as e ld restano:
	@# quelli funzionano da qualunque directory, non avendo un prefisso da
	@# ricostruire.
	@# Si legge dal binario stesso (`strings gcc/cc1 | grep /exos`):
	@#
	@#   /exos/libexec/gcc/i386-exos/17.0.0/     cc1, cc1plus, collect2
	@#   /exos/lib/gcc/i386-exos/17.0.0/         libgcc.a, crt*.o, specs
	@#   /exos/lib/gcc/i386-exos/17.0.0/include  gli header DEL COMPILATORE
	@#                                           (stddef.h, stdarg.h: senza
	@#                                           questi non compila niente)
	@#   /exos/i386-exos/include                 header di sistema del bersaglio
	@#                                           (LA LIBC, vedi sotto: e' QUI
	@#                                           che cc1 la cerca da solo)
	@#   /exos/include                           la nostra libc
	@#   /exos/include/c++/17.0.0[/i386-exos]    libstdc++
	@#   /exos/i386-exos/bin/                    as, ld
	@#   /exos/bin/                              il driver STESSO
	@#
	@# ! IL DRIVER VA DENTRO L'ALBERO, ed e' la chiave di tutto: GCC si
	@# calcola il prefisso da DOVE STA LUI. Lanciato come /cdrom/bin/gcc
	@# cerca gli header in /cdrom/bin/../lib/gcc/... = /cdrom/lib/gcc/, che
	@# non esiste, e risponde «no include path in which to search for
	@# stdio.h». Lanciato come /cdrom/exos/bin/gcc il prefisso diventa
	@# /cdrom/exos e TUTTO l'albero torna al suo posto — senza nessun -B.
	@#
	@# ! as e ld FINISCONO IN DUE POSTI, perche' i due compilatori li
	@# cercano in due posti diversi e finora uno dei due funzionava per
	@# ripiego. GCC li vuole in <prefisso>/i386-exos/bin/ — e' il
	@# gcc_tooldir del suo configure; FreeBASIC in <prefisso>/bin/, perche'
	@# calcola il prefisso come «directory dell'eseguibile meno bin».
	@# Con la sola copia sotto i386-exos, fbc non trovava `as`, ripiegava
	@# sul nome nudo e lo faceva cercare al PATH: funzionava, ma per
	@# coincidenza — e una coincidenza smette di funzionare il giorno che
	@# il PATH cambia, senza che nessuno colleghi le due cose.
	@#
	@# ! GLI ALTRI SEI (ar, ranlib, nm, strip, objcopy, objdump) VANNO SOLO
	@# IN /exos/bin, e la differenza e' la stessa vista dall'altro lato:
	@# i386-exos/bin/ e' il posto dove il DRIVER di GCC cerca gli strumenti
	@# del bersaglio, e ne cerca due — as e ld. Chi chiama `ar` non e' un
	@# compilatore, e' un makefile, e i makefile lo cercano nel PATH.
	@# Copiarli anche la' sarebbero 2,6 MB in piu' sul CD sotto un percorso
	@# che nessuno guarda.
	@#
	@# ! E libstdc++.a VA ACCANTO A libc.a in /exos/lib, non fra gli header.
	@# Gli header C++ da soli fanno arrivare `g++` fino in fondo — cc1plus
	@# compila, as assembla, collect2 chiama ld — e li' cade con
	@#
	@#     ld: cannot find -lstdc++
	@#     ld: have you installed the static version of the stdc++ library ?
	@#
	@# cioe' un errore di LINK dopo una compilazione riuscita, che e' il
	@# momento piu' tardi in cui potesse uscire. Sono 24 MB e vanno messi
	@# dove ld guarda gia' per libc.a e libgcc.a.
	@#
	@# ! LA LIBC STA IN DUE POSTI, E NON E' UNO SPRECO. In /exos/include
	@# perche' e' li' che la mette il prefisso e che il leggimi dice di
	@# cercarla con -I; e in /exos/i386-exos/include perche' e' li' che cc1
	@# la cerca DA SOLO, senza che nessuno glielo dica. Quel percorso e'
	@# TOOL_INCLUDE_DIR, «un altro posto dove potrebbero stare gli header
	@# del sistema bersaglio» (gcc/cppdefault.cc), ed e' l'unico dei due
	@# che la rilocazione con -iprefix sa raggiungere. Finche' e' rimasto
	@# una directory vuota, `gcc -c` dentro EX-OS rispondeva «no include
	@# path in which to search for stdio.h» con gli header a due passi di
	@# distanza. Sono quaranta file di testo: pesano meno del messaggio
	@# d'errore che facevano stampare.
	@#
	@# ! SONO PERCORSI ASSOLUTI: valgono quando il CD e' la radice, oppure
	@# quando questo albero viene INSTALLATO su /exos del disco rigido.
	@# Montando il CD su /cdrom non combaciano, e al driver va detto con
	@# -B/cdrom/exos/lib/gcc/i386-exos/17.0.0/ — vedi /leggimi.txt.
	@set -e; \
	G=""; \
	if [ -x "$(GCC_NATIVO_REL)/cc1" ]; then G="$(GCC_NATIVO_REL)"; \
	elif [ -x "$(GCC_NATIVO_CHK)/cc1" ]; then G="$(GCC_NATIVO_CHK)"; fi; \
	if [ -n "$$G" ]; then \
	    V=$$(basename $$(ls -d $(EXOS_CROSS)/lib/gcc/i386-exos/*/ | head -1)); \
	    LG=$(ISO_ROOT)/exos/lib/gcc/i386-exos/$$V; \
	    mkdir -p $(ISO_ROOT)/exos/libexec/gcc/i386-exos/$$V $$LG \
	             $(ISO_ROOT)/exos/i386-exos/include $(ISO_ROOT)/exos/i386-exos/bin; \
	    for b in cc1 cc1plus collect2; do \
	        [ -x "$$G/$$b" ] && i386-exos-strip -o \
	            $(ISO_ROOT)/exos/libexec/gcc/i386-exos/$$V/$$b "$$G/$$b"; \
	    done; \
	    cp $(EXOS_CROSS)/lib/gcc/i386-exos/$$V/libgcc.a $$LG/ 2>/dev/null || true; \
	    for o in crtbegin.o crtend.o crti.o crtn.o; do \
	        cp $(EXOS_CROSS)/lib/gcc/i386-exos/$$V/$$o $$LG/ 2>/dev/null || true; \
	    done; \
	    cp -r $(EXOS_CROSS)/lib/gcc/i386-exos/$$V/include $$LG/ 2>/dev/null || true; \
	    \
	    : "! THE SPECS, AND THE RUNTIME THEY LINK (20 November 2026): the LINK_SPEC"; \
	    : "built into gcc says -static (tools/gcc-exos/exos.h), and without the specs"; \
	    : "of tools/gcc-exos/specs-condivise.sh exide died with ld: attempted static"; \
	    : "link of dynamic object exwin.so. As tools/mktools64.sh: cross_compile 0."; \
	    awk 'f{print "0"; f=0; next} /^\*cross_compile:$$/{f=1} {print}' \
	        $(EXOS_CROSS)/lib/gcc/i386-exos/$$V/specs > $$LG/specs; \
	    grep -q ld-exos.so $$LG/specs || { echo "     ! le specs di $(EXOS_CROSS) non sanno di ld-exos.so: tools/gcc-exos/specs-condivise.sh"; exit 1; }; \
	    for o in crtbeginS.o crtendS.o; do \
	        cp $(EXOS_CROSS)/lib/gcc/i386-exos/$$V/$$o $$LG/ 2>/dev/null || true; \
	    done; \
	    for f in ld-exos.so libc.so libexos_avvio.a libm.so libm.so.4; do \
	        cp -pL $(CROSS_SYSROOT)/lib/$$f $(ISO_ROOT)/exos/lib/ || exit 1; \
	    done; \
	    : "! THE SHARED C++ RUNTIME IS NOT IN THE PLAIN SYSROOT (3 December 2026,"; \
	    : "as tools/mktools64.sh): tools/librerie-exos/cxx-condivise.sh builds it"; \
	    : "in cross_build/cxx-exos32, and the cp above stopped make iso."; \
	    for f in libgcc_s.so libgcc_s.so.1 libstdc++.so libstdc++.so.6; do \
	        cp -pL $(EXOS_FUORI)/cross_build/cxx-exos32/exos/lib/$$f $(ISO_ROOT)/exos/lib/ || \
	            { echo "     ! manca cross_build/cxx-exos32/exos/lib/$$f: tools/librerie-exos/cxx-condivise.sh 32"; exit 1; }; \
	    done; \
	    cp -r $(EXOS_CROSS)/i386-exos/include/c++ $(ISO_ROOT)/exos/include/ 2>/dev/null || true; \
	    cp $(CROSS_SYSROOT)/lib/libstdc++.a $(ISO_ROOT)/exos/lib/ 2>/dev/null || true; \
	    mkdir -p $(ISO_ROOT)/exos/bin; \
	    for b in gcc g++ cpp; do \
	        [ -f $(ISO_ROOT)/bin/$$b ] && cp $(ISO_ROOT)/bin/$$b $(ISO_ROOT)/exos/bin/; \
	    done; \
	    for b in as ld; do \
	        [ -f $(ISO_ROOT)/bin/$$b ] || continue; \
	        cp $(ISO_ROOT)/bin/$$b $(ISO_ROOT)/exos/i386-exos/bin/; \
	        cp $(ISO_ROOT)/bin/$$b $(ISO_ROOT)/exos/bin/; \
	    done; \
	    for b in ar ranlib nm strip objcopy objdump; do \
	        [ -f $(ISO_ROOT)/bin/$$b ] || continue; \
	        cp $(ISO_ROOT)/bin/$$b $(ISO_ROOT)/exos/bin/; \
	    done; \
	    cp -r lib/include/. $(ISO_ROOT)/exos/i386-exos/include/; \
	    echo "     albero /exos: libexec+lib/gcc+include/c++ ($$(du -sh $(ISO_ROOT)/exos | cut -f1))"; \
	    \
	    for b in gcc g++ cpp; do rm -f $(ISO_ROOT)/bin/$$b; done; \
	    echo "     gcc/g++/cpp TOLTI da /bin: da li' non potrebbero funzionare"; \
	fi
	@cp $(TOOLS_DIR)/iso/prova-cc1.c $(ISO_ROOT)/prova-cc1.c
	@# Il gemello C++ di prova-cc1.c: senza #include, per la stessa ragione
	@# scritta in testa a quel file. Serve a provare cc1plus DENTRO EX-OS —
	@# provacpp qui accanto e' compilato su Linux e dimostra un'altra cosa.
	@cp $(TOOLS_DIR)/iso/prova-cpp1.cpp $(ISO_ROOT)/prova-cpp1.cpp
	@cp $(TOOLS_DIR)/iso/prova-gcc.c $(ISO_ROOT)/prova-gcc.c
	@cp $(TOOLS_DIR)/iso/prova-ssl.c $(ISO_ROOT)/prova-ssl.c
	@# --- OpenSSL: la libreria e il programma che la prova -----------------
	@# Come per GCC e binutils: i sorgenti non stanno nel repository e la
	@# libreria si costruisce a parte (tools/openssl-exos/). Se c'e', il CD
	@# porta libcrypto.a in /exos/lib e il programma di prova in /bin.
	@if [ -f "$(OPENSSL_BUILD)/libcrypto.a" ]; then \
	    cp "$(OPENSSL_BUILD)/libcrypto.a" $(ISO_ROOT)/exos/lib/; \
	    [ -f "$(OPENSSL_BUILD)/libssl.a" ] && \
	        cp "$(OPENSSL_BUILD)/libssl.a" $(ISO_ROOT)/exos/lib/; \
	    mkdir -p $(ISO_ROOT)/exos/include/openssl; \
	    cp -r "$(OPENSSL_BUILD)/include/openssl/." $(ISO_ROOT)/exos/include/openssl/ 2>/dev/null || true; \
	    if command -v i386-exos-gcc >/dev/null 2>&1; then \
	        i386-exos-gcc -O2 -I "$(OPENSSL_BUILD)/include" \
	            -o $(ISO_ROOT)/bin/provassl $(TOOLS_DIR)/iso/prova-ssl.c \
	            "$(OPENSSL_BUILD)/libcrypto.a" 2>/dev/null && \
	        i386-exos-strip $(ISO_ROOT)/bin/provassl && \
	        echo "     OpenSSL: libcrypto.a e /bin/provassl ($$(du -h $(ISO_ROOT)/bin/provassl | cut -f1))"; \
	    fi; \
	else \
	    echo "     OpenSSL assente: si costruisce con tools/openssl-exos/costruisci.sh 32"; \
	fi
	@# --- provatls: un handshake TLS vero, dentro EX-OS -------------------
	@#
	@# ! E' LA PROVA CHE libssl SERVE A QUALCOSA, non che si compila. Fa un
	@# handshake completo sopra lo stack IPC di EX-OS, con due BIO di memoria
	@# al posto dei socket che non abbiamo, e stampa protocollo, cifrario,
	@# certificato e VERDETTO DELLA VERIFICA.
	@#
	@# ! E IL MAGAZZINO DELLE CA VA SUL CD INSIEME. Senza, il programma dice
	@# che non verifica — e lo dice, che e' meglio di tacere — ma non serve a
	@# niente: cifrare con chiunque risponda e' peggio del testo in chiaro.
	@if [ -f "$(OPENSSL_BUILD)/libssl.a" ] && command -v i386-exos-gcc >/dev/null 2>&1; then \
	    mkdir -p $(ISO_ROOT)/exos/ssl; \
	    for f in /etc/ssl/certs/ca-certificates.crt; do \
	        [ -f "$$f" ] && cp "$$f" $(ISO_ROOT)/exos/ssl/certi.pem && break; \
	    done; \
	    i386-exos-gcc -O2 -I drivers/net -I drivers/pci \
	        -I "$(OPENSSL_BUILD)/include" \
	        -o $(ISO_ROOT)/bin/provatls $(TOOLS_DIR)/iso/prova-tls.c \
	        lib/rete.c lib/dns.c \
	        "$(OPENSSL_BUILD)/libssl.a" "$(OPENSSL_BUILD)/libcrypto.a" \
	        2>/dev/null && \
	    i386-exos-strip $(ISO_ROOT)/bin/provatls && \
	    echo "     TLS: libssl.a e /bin/provatls ($$(du -h $(ISO_ROOT)/bin/provatls | cut -f1))$$([ -f $(ISO_ROOT)/exos/ssl/certi.pem ] && echo ', magazzino CA')"; \
	fi
	@# --- ncurses: la libreria curses, la terminfo, tic/tput, i sorgenti --
	@# Gruppo [curses] del catalogo. Lo stesso script del CD a 64 bit
	@# (tools/mktools64.sh); se tools/ncurses-exos/costruisci.sh non e'
	@# stato lanciato, il CD si fa lo stesso e lo dice.
	@sh $(TOOLS_DIR)/ncurses-exos/su-cd.sh $(ISO_ROOT) 32
	@# E le librerie di tools/<nome>-exos (zlib, bzip2, xz, lz4, zstd, PCRE2,
	@# {fmt}, e di OpenSSL il programma openssl e i sorgenti), un gruppo del
	@# catalogo ciascuna, con i sorgenti.
	@sh $(TOOLS_DIR)/librerie-exos/su-cd.sh $(ISO_ROOT) 32
	@# --- FreeBASIC: il compilatore e la sua runtime ----------------------
	@# Stessa regola di GCC, binutils e OpenSSL: non sta nel repository, si
	@# copia da dove l'ha lasciato tools/freebasic-exos/prepara-fb110.sh 32, e se
	@# non c'e' il CD si fa lo stesso dicendo che manca.
	@#
	@# ! libfb.a VA SUL CD INSIEME A fbc, non e' un di piu': fbc traduce il
	@# .bas in assembly e poi CHIAMA as e ld, e il link di un programma
	@# FreeBASIC vuole quella libreria. Senza, si ottiene un compilatore che
	@# compila e non riesce a produrre un eseguibile — e il messaggio parla
	@# di simboli che non c'entrano con il sorgente.
	@#
	@# ! FreeBASIC VUOLE LA STESSA STRUTTURA DEL C, e la vuole per conto
	@# proprio: non e' una scelta di stile. Il suo makefile prevede due
	@# disposizioni e la nostra fbc usa quella «non-standalone»:
	@#
	@#     <prefisso>/bin/fbc
	@#     <prefisso>/include/freebasic/       i .bi
	@#     <prefisso>/lib/freebasic/<target>/  libfb.a, fbrt0.o
	@#
	@# Si legge dal comportamento, non dai sorgenti: con fbc in /bin, `fbc -v`
	@# stampa «assembling: /cdrom/bin/../bin/as». Il prefisso e' la directory
	@# dell'eseguibile MENO bin — esattamente come GCC, ma calcolato ogni
	@# volta invece che compilato dentro.
	@#
	@# ! E' PER QUESTO CHE fbc STA IN /exos/bin E NON PIU' IN /bin. Da /bin
	@# il prefisso sarebbe `/` e cerchierebbe /include/freebasic e
	@# /lib/freebasic: non li troverebbe e non lo direbbe chiaramente. Da
	@# /exos/bin trova tutto da solo, ovunque sia montato il CD — che e' la
	@# cosa che a GCC riesce solo con GCC_EXEC_PREFIX o con -B.
	@#
	@# ! DEI 31 MB DI inc/ SE NE COPIANO 460 KB, e la scelta e' voluta: il
	@# resto sono binding ad allegro, GTK, SDL, X11, zlib — librerie che su
	@# EX-OS non ci sono. Portarli darebbe header che compilano e link che
	@# falliscono con simboli mai visti; peggio di un file assente e' un
	@# file che promette. Si copia cio' che corrisponde a cio' che c'e':
	@# crt.bi e crt/ (che mappano sulla nostra libc), fb*.bi e fbc-int/
	@# (la runtime di FreeBASIC).
	@#
	@# ! E SEI NE MANCAVANO, per una lettura sbagliata di quella stessa
	@# regola. `file.bi`, `datetime.bi`, `string.bi`, `dir.bi`, `vbcompat.bi`
	@# e `utf_conv.bi` NON sono binding a librerie di terzi: dichiarano
	@# funzioni che stanno dentro libfb.a, cioe' dentro una libreria che il
	@# CD porta gia'. Per la regola scritta qui sopra dovevano esserci dal
	@# primo giorno.
	@#
	@# L'ha trovato la costruzione di fbc dentro EX-OS, dopo venti file:
	@#
	@#     src/compiler/fbc.bas(13) error 23: File not found, "file.bi"
	@#
	@# perche' i sorgenti del compilatore non hanno TUTTI i propri .bi
	@# accanto: tre li prendono da qui, cioe' dagli header installati. Sono
	@# 7,7 KB in tutto, e senza di loro mancavano anche a chi scrive un
	@# programma proprio — `#include "file.bi"` e' la riga piu' comune di
	@# FreeBASIC dopo `print`.
	@# ! IL NOME DELLA DIRECTORY E' QUELLO DEL BERSAGLIO, e dal 10 agosto
	@# 2026 il bersaglio e' `exos`: fbc compone <prefisso>/lib/freebasic/
	@# <target>/ da solo, e con `exos-x86` cerca li'. Era `linux-x86`
	@# finche' l'fbc credeva di produrre per Linux — vedi
	@# tools/freebasic-exos/bootstrap-exos.md. Sbagliare questo nome da'
	@# un fbc che compila e poi non trova fbrt0.o, cioe' un errore di link
	@# su un file che sul CD c'e', un livello piu' in la'.
	@# --- ! IL COMPILATORE E I SUOI HEADER DEVONO ESSERE LA STESSA VERSIONE
	@#
	@# fbc, la sua runtime e i suoi .bi vengono da DUE variabili diverse
	@# ($(FB_NATIVO) e $(FB_SORGENTI)), e cambiarne una sola non da' nessun
	@# errore: da' un compilatore che accetta dichiarazioni che la sua
	@# runtime non ha. Il guasto arriva al link, su simboli mai visti, e
	@# accusa il programma di chi compila invece di questa riga.
	@#
	@# Percio' le versioni si LEGGONO — una dal binario, una da version.mk —
	@# e si confrontano. Un commento non avrebbe fermato nessuno.
	@set -e; \
	if [ -x "$(FB_NATIVO)/fbc" ]; then \
	    if [ -z "$(FB_SORGENTI)" ]; then \
	        echo "  ! FB_VERSIONE=$(FB_VERSIONE) ma non trovo l'albero dei sorgenti." >&2; \
	        echo "    Cercato in freebasic/ e nella radice. Scompattalo, o correggi" >&2; \
	        echo "    FB_VERSIONE nel Makefile." >&2; \
	        exit 1; \
	    fi; \
	    if [ "$(FB_VER_BIN)" != "$(FB_VER_SRC)" ]; then \
	        echo "  ! FreeBASIC INCOERENTE: il compilatore e i suoi header non" >&2; \
	        echo "    sono della stessa versione." >&2; \
	        echo "      $(FB_NATIVO)/fbc      dice $(FB_VER_BIN)" >&2; \
	        echo "      $(FB_SORGENTI)/version.mk  dice $(FB_VER_SRC)" >&2; \
	        echo "" >&2; \
	        echo "    Muovi FB_VERSIONE e FB_NATIVO INSIEME: un fbc con gli header" >&2; \
	        echo "    di un'altra versione compila e poi non collega." >&2; \
	        exit 1; \
	    fi; \
	    echo "     FreeBASIC $(FB_VER_BIN): compilatore e header combaciano"; \
	fi
	@if [ -x "$(FB_NATIVO)/fbc" ]; then \
	    FBT=exos-x86; \
	    FBL=$(ISO_ROOT)/exos/lib/freebasic/$$FBT; \
	    FBI=$(ISO_ROOT)/exos/include/freebasic; \
	    mkdir -p $(ISO_ROOT)/exos/bin $$FBL $$FBI; \
	    cp "$(FB_NATIVO)/fbc" $(ISO_ROOT)/exos/bin/fbc; \
	    [ -f "$(FB_NATIVO)/libfb.a" ] && cp "$(FB_NATIVO)/libfb.a" $$FBL/; \
	    [ -f "$(FB_NATIVO)/fbrt0.o" ] && cp "$(FB_NATIVO)/fbrt0.o" $$FBL/; \
	    [ -f "$(FB_NATIVO)/libfbmt.a" ] && cp "$(FB_NATIVO)/libfbmt.a" $$FBL/; \
	    [ -f "$(FB_NATIVO)/fbextra.x" ] && cp "$(FB_NATIVO)/fbextra.x" $$FBL/; \
	    for i in crt.bi fbgfx.bi fbio.bi fbthread.bi \
	             file.bi datetime.bi string.bi dir.bi vbcompat.bi utf_conv.bi; do \
	        cp $(FB_SORGENTI)/inc/$$i $$FBI/ 2>/dev/null || true; \
	    done; \
	    for d in crt fbc-int; do \
	        cp -r $(FB_SORGENTI)/inc/$$d $$FBI/ 2>/dev/null || true; \
	    done; \
	    cp $(TOOLS_DIR)/iso/prova-fb.bas $(ISO_ROOT)/prova-fb.bas; \
	    cp $(TOOLS_DIR)/iso/prova-fb2.bas $(ISO_ROOT)/prova-fb2.bas; \
	    echo "     FreeBASIC: /exos/bin/fbc ($$(du -h $(ISO_ROOT)/exos/bin/fbc | cut -f1)),"; \
	    echo "                lib/freebasic/$$FBT e include/freebasic ($$(du -sh $$FBI | cut -f1))"; \
	else \
	    echo "     FreeBASIC assente: si costruisce con tools/freebasic-exos/prepara-fb110.sh 32"; \
	fi
	@# --- I SORGENTI di FreeBASIC, per ricostruirlo DENTRO EX-OS ------------
	@#
	@# ! E' L'UNICA COSA SUL CD CHE NON SIA UNO STRUMENTO, ed e' il motivo
	@# per cui gli strumenti ci sono. Con make, gcc, as, ld, ar, ranlib e fbc
	@# dentro EX-OS si puo' costruire un programma vero; questo e' il
	@# programma vero, ed e' un compilatore che ricostruisce se stesso.
	@#
	@# ! SI ESCLUDE `obj/`, e sono i due terzi. Le directory degli oggetti
	@# dell'albero di sviluppo contengono i .o della build su Linux: 12 MB di
	@# roba per un'altra macchina, che sul CD sarebbe peggio che inutile —
	@# `make` li troverebbe piu' nuovi dei sorgenti e NON RICOMPILEREBBE
	@# NIENTE, collegando oggetti x86-64 in un eseguibile per EX-OS.
	@#
	@# ! NON C'E' `bootstrap/`, e la mancanza e' voluta: quei 6,6 MB di .asm
	@# servono a costruire un fbc SENZA avere un fbc, e qui un fbc c'e' gia'
	@# — sta in /exos/bin. Il bersaglio `compiler` compila i .bas veri, che e'
	@# la cosa che si vuole provare.
	@#
	@# ! `lib/fbextra.x` SI E LE ALTRE NO. In quella directory, nell'albero
	@# di sviluppo, ci sono anche crt0.o, libc.a, libgcc.a e libm.a: ce li ha
	@# messi a mano chi fa il cross su Linux (vedi bootstrap-exos.md). Sul CD
	@# sarebbero copie vecchie di file che stanno gia' in /exos/lib, e il
	@# link ne prenderebbe una a caso. `fbextra.x` invece e' di FreeBASIC ed
	@# e' l'unico che serva davvero a ogni collegamento.
	@# ! SI CONTROLLA CHE SIANO SORGENTI, e il controllo e' nato da un caso
	@# vero: al posto del pacchetto «source-bootstrap» era stato scompattato
	@# quello «linux-x86_64», cioe' la distribuzione BINARIA — bin/, lib/ e
	@# include/ gia' compilati per un'altra architettura, e nessun src/.
	@# Senza guardare, il CD si sarebbe portato dietro 47 MB di roba
	@# inservibile e chi avesse provato a costruirla si sarebbe sentito dire
	@# «No rule to make target» — un messaggio che parla del makefile mentre
	@# il problema e' il pacchetto scaricato.
	@#
	@# Le tre cose che servono davvero sono il makefile, i .bas del
	@# compilatore e i .c della runtime: se manca una di quelle, non e' un
	@# albero da cui si costruisce.
	@#
	@# ! LA DOCUMENTAZIONE VIAGGIA COL CODICE. I due MODIFICHE-FBC e le
	@# due procedure PORTING stavano solo nel repository, e
	@# BERSAGLIO-EXOS.txt li citava: da dentro EX-OS erano
	@# irraggiungibili. Un rimando a un file che il supporto non porta
	@# e' peggio di nessun rimando.
	@#
	@# ! IL NOME DELLE PROCEDURE PORTA LA VERSIONE e si compone da
	@# FB_VERSIONE: passando alla prossima o si copiano i file giusti,
	@# oppure non si copia niente e si vede — invece di spedire in
	@# silenzio la procedura di quella vecchia.
	@set -e; \
	F="$(FB_SORGENTI_CD)"; \
	if [ ! -d "$$F" ]; then \
	    echo "     sorgenti FreeBASIC assenti ($$F): niente /freebasic"; \
	    echo "     rimedio: bash tools/freebasic-exos/prendi.sh $(FB_VERSIONE)   (scarica il pacchetto ufficiale, chiedendo)"; \
	elif [ ! -f "$$F/makefile" ] || [ ! -d "$$F/src/compiler" ] || \
	     [ ! -d "$$F/src/rtlib" ]; then \
	    echo "     !  $$F NON e' un albero di sorgenti:"; \
	    echo "         manca makefile, src/compiler o src/rtlib."; \
	    if [ -d "$$F/bin" ] && [ -d "$$F/include" ]; then \
	        echo "         Sembra la distribuzione BINARIA (bin/ lib/ include/):"; \
	        echo "         serve il pacchetto «source-bootstrap» di freebasic.net."; \
	    fi; \
	    echo "         niente /freebasic sul CD."; \
	else \
	    mkdir -p $(ISO_ROOT)/freebasic/lib; \
	    tar -C "$$F" --exclude=obj -cf - src \
	        | tar -C $(ISO_ROOT)/freebasic -xf -; \
	    cp "$$F/makefile"   $(ISO_ROOT)/freebasic/makefile; \
	    cp "$$F/version.mk" $(ISO_ROOT)/freebasic/version.mk 2>/dev/null || true; \
	    cp "$$F/lib/fbextra.x" $(ISO_ROOT)/freebasic/lib/fbextra.x 2>/dev/null || true; \
	    cp $(TOOLS_DIR)/iso/leggimi-freebasic.txt \
	       $(ISO_ROOT)/freebasic/leggimi.txt; \
	    cp $(FB_CD_DOC) $(ISO_ROOT)/freebasic/ 2>/dev/null || true; \
	    echo "     sorgenti FreeBASIC da $$F:"; \
	    echo "       /freebasic ($$(du -sh $(ISO_ROOT)/freebasic | cut -f1), $$(find $(ISO_ROOT)/freebasic -type f | wc -l) file)"; \
	    if grep -q HOST_EXOS "$(ISO_ROOT)/freebasic/src/rtlib/fb_config.h" 2>/dev/null && \
	       grep -q FB_COMPTARGET_EXOS "$(ISO_ROOT)/freebasic/src/compiler/fbc.bas" 2>/dev/null; then \
	        echo "       bersaglio exos: PRESENTE, si costruisce dentro EX-OS"; \
	        sed 's/@VERSIONE@/$(FB_VERSIONE)/g' \
	            $(TOOLS_DIR)/iso/bersaglio-exos.txt \
	            > $(ISO_ROOT)/freebasic/BERSAGLIO-EXOS.txt; \
	    else \
	        echo "       !  bersaglio exos ASSENTE: l'albero non ha il porting (HOST_EXOS, FB_COMPTARGET_EXOS),"; \
	        echo "           rimedio: bash tools/freebasic-exos/prendi.sh $(FB_VERSIONE)"; \
	        echo "           questo albero NON si costruisce con TARGET_OS=exos."; \
	        echo "           Va portato: vedi tools/freebasic-exos/."; \
	        { echo "QUESTO ALBERO NON SI COSTRUISCE PER EX-OS."; \
	          echo ""; \
	          echo "Manca src/rtlib/exos/, cioe' lo strato di sistema, e i"; \
	          echo "sorgenti del compilatore non conoscono -target exos."; \
	          echo "Con TARGET_OS=exos il link fallira' su funzioni che non"; \
	          echo "c'entrano con il file che stava compilando."; \
	          echo ""; \
	          echo "Il porting sta in tools/freebasic-exos/ del repository:"; \
	          echo "  applica.py         lo strato di runtime  (src/rtlib/exos/)"; \
	          echo "  bersaglio-exos.py  il bersaglio nel compilatore"; \
	          echo ""; \
	          echo "Erano scritti per la 1.07.3. Su un albero piu' nuovo le"; \
	          echo "righe di riferimento cambiano e vanno rifatte a mano."; \
	        } > $(ISO_ROOT)/freebasic/NON-COSTRUIBILE.txt; \
	    fi; \
	fi
	@# --- GNU make: chi decide cosa ricompilare ----------------------------
	@#
	@# Stessa regola di tutto il resto: non sta nel repository come binario,
	@# si costruisce con tools/make-exos/prepara-make.sh e se non c'e' il CD
	@# si fa lo stesso dicendo che manca.
	@#
	@# ! E' L'ULTIMO PEZZO DEL KIT, e va detto perche' sembra il meno
	@# importante. Con gcc, as, ld e ar dentro EX-OS si compila e si collega;
	@# quello che ancora non si puo' fare e' COSTRUIRE UN PROGRAMMA, perche'
	@# nessuno sa in che ordine e cosa e' gia' aggiornato. Senza make, l'unico
	@# modo di costruire FreeBASIC dentro EX-OS e' battere trecento comandi a
	@# mano nell'ordine giusto.
	@#
	@# ! VA IN /exos/bin E ANCHE IN /bin, a differenza di gcc. Il driver di
	@# GCC da /bin non puo' funzionare — si calcola il prefisso da dove sta e
	@# li' non trova ne' libexec ne' lib/gcc — mentre make non ha niente da
	@# ritrovare: e' un programma solo, senza un albero attorno. In /bin ci va
	@# perche' e' il primo posto del PATH, e `make` deve rispondere subito
	@# anche quando il CD e' montato su /cdrom e /exos/bin non e' nel PATH.
	@if [ -x "$(MAKE_NATIVO)/make" ]; then \
	    mkdir -p $(ISO_ROOT)/exos/bin; \
	    if command -v i386-exos-strip >/dev/null 2>&1; then \
	        i386-exos-strip -o $(ISO_ROOT)/exos/bin/make $(MAKE_NATIVO)/make; \
	    else \
	        cp $(MAKE_NATIVO)/make $(ISO_ROOT)/exos/bin/make; \
	    fi; \
	    cp $(ISO_ROOT)/exos/bin/make $(ISO_ROOT)/bin/make; \
	    mkdir -p $(ISO_ROOT)/prova-make; \
	    cp $(TOOLS_DIR)/iso/prova-make/. $(ISO_ROOT)/prova-make/ -r; \
	    echo "     GNU make: /exos/bin/make e /bin/make ($$(du -h $(ISO_ROOT)/exos/bin/make | cut -f1)),"; \
	    echo "               /prova-make/ (make + gcc + as + ld + ar + ranlib insieme)"; \
	else \
	    echo "     GNU make assente: si costruisce con tools/make-exos/prepara-make.sh"; \
	fi
	@# --- NASM, l'altro assemblatore -------------------------------------
	@#
	@# ! NON E' UN DOPPIONE DI `as`, SONO DUE LINGUE. `as` parla AT&T ed e'
	@# fatto per ricevere quel che sputa il compilatore; NASM parla INTEL,
	@# che e' la sintassi dei manuali Intel e AMD, dei settori di avvio e di
	@# quasi tutto l'assembly scritto da una persona. Un sistema che sa
	@# compilarsi il C ma non sa assemblare un `org 0x7c00` e' monco proprio
	@# nel punto in cui dovrebbe essere piu' forte — e questo e' un sistema
	@# operativo, cioe' la cosa che si impara a scrivere partendo da li'.
	@#
	@# ! VA IN /exos/bin E ANCHE IN /bin, per la stessa ragione di make e
	@# non per quella di gcc: e' un programma solo, senza un albero attorno
	@# da ritrovare, e /bin e' il primo posto del PATH — `nasm` deve
	@# rispondere subito anche quando /exos/bin non ci sta.
	@#
	@# ndisasm viene con lui: e' il verso opposto — da byte a istruzioni —
	@# e dentro un sistema operativo serve la prima volta che si guarda un
	@# settore di avvio o il dump di un fault senza avere il sorgente.
	@if [ -x "$(NASM_NATIVO)/nasm" ]; then \
	    mkdir -p $(ISO_ROOT)/exos/bin; \
	    cp $(TOOLS_DIR)/iso/prova-nasm.asm $(ISO_ROOT)/prova-nasm.asm; \
	    cp $(TOOLS_DIR)/iso/prova-nasm16.asm $(ISO_ROOT)/prova-nasm16.asm; \
	    for b in nasm ndisasm; do \
	        if command -v i386-exos-strip >/dev/null 2>&1; then \
	            i386-exos-strip -o $(ISO_ROOT)/exos/bin/$$b $(NASM_NATIVO)/$$b; \
	        else \
	            cp $(NASM_NATIVO)/$$b $(ISO_ROOT)/exos/bin/$$b; \
	        fi; \
	        cp $(ISO_ROOT)/exos/bin/$$b $(ISO_ROOT)/bin/$$b; \
	    done; \
	    echo "     NASM: /exos/bin/nasm e /bin/nasm ($$(du -h $(ISO_ROOT)/exos/bin/nasm | cut -f1)),"; \
	    echo "           ndisasm ($$(du -h $(ISO_ROOT)/exos/bin/ndisasm | cut -f1)), prova-nasm.asm e prova-nasm16.asm"; \
	else \
	    echo "     NASM assente: si costruisce con tools/nasm-exos/prepara-nasm.sh"; \
	fi
	@# --- Il SECONDO albero di FreeBASIC, se c'e' -------------------------
	@#
	@# ! VA IN /freebasic-nuovo E NON SOSTITUISCE /freebasic. Sono due
	@# mestieri diversi: il primo e' l'albero che si costruisce davvero — con
	@# cui si e' chiuso il punto fisso a tre generazioni — il secondo e' il
	@# bersaglio di lavoro. Sostituire il primo col secondo toglierebbe
	@# l'unico riferimento contro cui confrontarsi proprio mentre si porta il
	@# nuovo, e lascerebbe il CD senza NESSUN albero costruibile.
	@#
	@# ! E SI DICE SE E' COSTRUIBILE. Un albero senza src/rtlib/exos non
	@# conosce il bersaglio: il link fallirebbe su funzioni che non c'entrano
	@# con il file in compilazione. Meglio un file che lo dichiara di un
	@# leggimi che promette comandi destinati a fallire.
	@set -e; \
	F=$(patsubst %/.,%,$(FB_SORGENTI_NUOVI)); \
	if [ -z "$$F" ] || [ ! -d "$$F" ]; then \
	    echo "     secondo albero FreeBASIC: nessuno sotto freebasic/"; \
	elif [ ! -f "$$F/makefile" ] || [ ! -d "$$F/src/compiler" ]; then \
	    echo "     !  $$F non e' un albero di sorgenti: saltato"; \
	else \
	    mkdir -p $(ISO_ROOT)/freebasic-nuovo/lib; \
	    tar -C "$$F" --exclude=obj -cf - src \
	        | tar -C $(ISO_ROOT)/freebasic-nuovo -xf -; \
	    cp "$$F/makefile" $(ISO_ROOT)/freebasic-nuovo/makefile; \
	    cp "$$F/version.mk" $(ISO_ROOT)/freebasic-nuovo/version.mk 2>/dev/null || true; \
	    cp "$$F/lib/fbextra.x" $(ISO_ROOT)/freebasic-nuovo/lib/ 2>/dev/null || true; \
	    mkdir -p $(ISO_ROOT)/freebasic-nuovo/inc; \
	    for i in crt.bi fbgfx.bi fbio.bi fbthread.bi \
	             file.bi datetime.bi string.bi dir.bi vbcompat.bi utf_conv.bi; do \
	        cp "$$F/inc/$$i" $(ISO_ROOT)/freebasic-nuovo/inc/ 2>/dev/null || true; \
	    done; \
	    for d in crt fbc-int; do \
	        cp -r "$$F/inc/$$d" $(ISO_ROOT)/freebasic-nuovo/inc/ 2>/dev/null || true; \
	    done; \
	    V=$$(sed -n 's/.*FBVERSION *:*= *//p' "$$F/version.mk" 2>/dev/null | head -1); \
	    echo "     secondo albero FreeBASIC: /freebasic-nuovo (versione $$V,"; \
	    echo "       $$(du -sh $(ISO_ROOT)/freebasic-nuovo | cut -f1))"; \
	    if [ -d "$(ISO_ROOT)/freebasic-nuovo/src/rtlib/exos" ]; then \
	        echo "       bersaglio exos: PRESENTE, si costruisce dentro EX-OS"; \
	        { echo "QUESTO ALBERO CONOSCE EX-OS."; \
	          echo ""; \
	          echo "Versione: $$V"; \
	          echo ""; \
	          echo "Le modifiche le ha messe tools/freebasic-exos/, e sono"; \
	          echo "raccontate una per una in MODIFICHE-FBC.md (italiano) e"; \
	          echo "MODIFICHE-FBC.en.md (inglese), QUI ACCANTO."; \
	          echo ""; \
	          echo "La PROCEDURA passo per passo - come si porta e come si"; \
	          echo "costruisce, con le trappole - sta in:"; \
	          echo "  PORTING-1.10.1.it.txt   italiano"; \
	          echo "  PORTING-1.10.1.en.txt   inglese"; \
	          echo ""; \
	          echo "PER COSTRUIRLO QUI DENTRO, con l'fbc gia' installato."; \
	          echo "Prima si copia su ext2: su FAT i nomi tornano in"; \
	          echo "MAIUSCOLO e i modelli del makefile non li riconoscono."; \
	          echo ""; \
	          echo "  make TARGET_OS=exos TARGET_ARCH=x86 DISABLE_MT=1 \\"; \
	          echo "       CFLAGS=\"-O2 -DDISABLE_FFI\" rtlib"; \
	          echo "  make TARGET_OS=exos TARGET_ARCH=x86 DISABLE_MT=1 compiler"; \
	          echo ""; \
	          echo "! LA VARIABILE E' TARGET_OS, NON TARGET. TARGET esiste, ma"; \
	          echo "il makefile lo legge come triplet GNU e lo cerca in una"; \
	          echo "tabella dove exos non c'e': lascia TARGET_OS VUOTO e mette"; \
	          echo "BUILD_PREFIX=exos-, cioe' exos-gcc ed exos-ar che non"; \
	          echo "esistono. Con TARGET_OS vuoto la runtime si cerca nella sola"; \
	          echo "src/rtlib/, si salta src/rtlib/exos/, e il link fallisce su"; \
	          echo "funzioni che non c'entrano col file in compilazione."; \
	          echo ""; \
	          echo "! DISABLE_MT=1 non e' un'ottimizzazione: senza, si"; \
	          echo "costruisce anche libfbmt.a — altri 427 file, quasi tre ore,"; \
	          echo "per una runtime con i thread che EX-OS non ha."; \
	          echo ""; \
	          echo "! L'albero /freebasic (1.07.3) NON va sostituito con"; \
	          echo "questo: e' quello con cui si e' chiuso il punto fisso a tre"; \
	          echo "generazioni, ed e' l'unico riferimento contro cui"; \
	          echo "confrontarsi se questo si comporta in modo strano."; \
	        } > $(ISO_ROOT)/freebasic-nuovo/BERSAGLIO-EXOS.txt; \
	    else \
	        echo "       !  bersaglio exos ASSENTE: da portare prima di costruirlo"; \
	        { echo "QUESTO ALBERO NON SI COSTRUISCE ANCORA PER EX-OS."; \
	          echo ""; \
	          echo "Versione: $$V"; \
	          echo ""; \
	          echo "Manca src/rtlib/exos/ — lo strato di sistema — e i sorgenti"; \
	          echo "del compilatore non conoscono -target exos. Con TARGET=exos"; \
	          echo "il link fallisce su funzioni che non c'entrano con il file in"; \
	          echo "compilazione."; \
	          echo ""; \
	          echo "L'albero che SI COSTRUISCE e' /freebasic: usa quello come"; \
	          echo "riferimento mentre porti questo."; \
	          echo ""; \
	          echo "Il porting sta in tools/freebasic-exos/ del repository:"; \
	          echo "  applica.py             lo strato di runtime (src/rtlib/exos/)"; \
	          echo "  bersaglio-exos.py      il bersaglio nel compilatore, per la 1.07.3"; \
	          echo "  bersaglio-exos-110.py  lo stesso, per la 1.10.1"; \
	          echo ""; \
	          echo "Su un albero ANCORA piu' nuovo servira' un terzo script."; \
	          echo "Dalla 1.07.3 alla 1.10.1 delle 26 ancore ne reggevano 14:"; \
	          echo "le altre vanno ritrovate a mano in fb.bi, fb.bas, fbc.bas"; \
	          echo "ed emit_x86.bas. Il perche' di ognuna sta in MODIFICHE-FBC.md."; \
	        } > $(ISO_ROOT)/freebasic-nuovo/NON-COSTRUIBILE.txt; \
	    fi; \
	fi
	@# L'assembly di prova-gcc.c lo produce il CROSS, e ci va per due motivi:
	@# permette di provare la meta' "assembla e collega" senza aspettare cc1,
	@# e da' il termine di paragone — il .s che cc1 dovra' produrre uguale.
	@# Si rigenera a ogni `make iso`, cosi' non puo' divergere dal .c.
	@if command -v i386-exos-gcc >/dev/null 2>&1; then \
	    i386-exos-gcc -O2 -S -I lib/include -o $(ISO_ROOT)/prova-gcc.s \
	        $(TOOLS_DIR)/iso/prova-gcc.c 2>/dev/null && \
	    echo "     prova-gcc.s generato dal cross (termine di paragone per cc1)"; \
	fi
	@python3 $(ISO_MKISO) $(ISO_IMG) --da $(ISO_ROOT) --etichetta "EXOS TOOLS"
	@echo "[OK] CD degli strumenti: $(ISO_IMG)"

# =============================================================================
# verifica-programmi — nessun sorgente resta fuori dalle immagini
#
# Confronta il contenuto di bin/ e drivers/ con quello che la build ha
# davvero prodotto. Un sorgente senza regola, o con una regola che nessuno
# ha collegato a una lista, non e' un errore che si vede: e' un comando che
# manca sulla macchina mesi dopo, e allora si cerca il difetto nel comando
# invece che nel Makefile.
#
# ! SI GUARDA IL RISULTATO, NON SI LEGGE IL MAKEFILE. Un controllo che
# analizza le variabili direbbe che tutto e' a posto anche quando la regola
# c'e' ma non produce niente. Qui si chiede al filesystem: per ogni
# bin/<nome>/ ci dev'essere build/bin/<nome> oppure build/bin-cd/<nome>.
#
# ! E' UN ERRORE, NON UN AVVISO. Un CD a cui manca un comando e uno
# completo si distinguono solo provandoli, e chi lo prova e' l'utente.
# =============================================================================
# =============================================================================
# verifica-cpu — i binari non devono contenere istruzioni oltre la CPU di base
#
# ! UN REQUISITO CHE NESSUNO VERIFICA NON E' UN REQUISITO. La CPU di base era
# dichiarata Pentium 133 MMX e il compilatore produceva per i686: 591 `cmov`
# nei binari, istruzioni che su quella CPU non esistono. La costruzione
# passava senza un avviso, e il sistema si sarebbe fermato con un'eccezione di
# istruzione non valida al primo programma — su hardware vero, non in QEMU,
# che di CPU ne emula una moderna.
#
# ! SI GUARDANO I BINARI, NON I FLAG. Controllare che -march sia giusto direbbe
# solo che l'abbiamo scritto; qui si rilegge cio' che e' stato PRODOTTO, che e'
# l'unica cosa che gira davvero.
# =============================================================================
.PHONY: verifica-cpu
verifica-cpu:
	@python3 -c "import subprocess,glob,re,sys; \
	f=sorted(glob.glob('$(BUILD_DIR)/bin/*')+glob.glob('$(BUILD_DIR)/bin-cd/*')+ \
	         glob.glob('$(BUILD_DIR)/exwin/bin/*')+glob.glob('$(BUILD_DIR)/lib/*.so')+ \
	         glob.glob('$(BUILD_DIR)/exwin/lib/*.so')+glob.glob('$(BUILD_DIR)/drivers/*.drv')+ \
	         ['$(BUILD_DIR)/kernel.elf']); \
	bad=[]; \
	[bad.append((x,n)) for x in f for n in [len(re.findall(r'\bcmov\w+', \
	   subprocess.run(['objdump','-d',x],capture_output=True,text=True).stdout))] if n]; \
	print('[OK] nessuna istruzione oltre il Pentium MMX in %d file' % len(f)) if not bad \
	else (print('[ERRORE] cmov (Pentium PRO) trovate:'), \
	      [print('   %s: %d' % b) for b in bad], \
	      print('   La CPU di base e\' il Pentium 133 MMX: vedi CPU_BASE nel Makefile.'), \
	      sys.exit(1))"


# =============================================================================
# CHI DEVE ESSERE STATICO LO E' — verificato, non promesso
#
# ! CI SONO PROGRAMMI CHE NON POSSONO DIPENDERE DA /lib/libc.so, e la ragione
# non e' la misura: sono quelli con cui si ENTRA e con cui si RIPARA. Un
# `login` che si apre solo se la libc condivisa e' a posto lascia fuori
# chiunque proprio il giorno in cui quel file e' rotto — e quel giorno arriva
# per un aggiornamento andato a meta', che e' esattamente quando serve entrare.
# Stessa cosa per `install`, che quel file lo deve poter riscrivere, e per i
# driver, che partono PRIMA che ci sia un filesystem da cui leggere una
# libreria.
#
# ! ED ERA VERO SOLO PERCHE' LE REGOLE ERANO SCRITTE COSI'. Niente lo
# verificava: bastava che qualcuno, aggiungendo un programma o copiando una
# regola vicina, mettesse $(LIBC_DIN) al posto di <prog>_libc.o, e il
# sistema si sarebbe avviato benissimo fino al giorno sbagliato. Una regola che
# vive nella testa di chi scrive il Makefile non e' una regola: e' un ricordo.
#
# COME SI GUARDA: un programma collegato alla libc condivisa ha PT_INTERP
# (/lib/ld-exos.so, dal 19 novembre 2026; prima il simbolo
# `__libc_ponti_tabella` dei ponti), uno statico no. Si guarda il file, non
# il nome della regola: il nome dice cosa volevamo, il file cosa e' venuto
# fuori.
# =============================================================================
# ! telnetd, sshd e netupdate DAL 20 NOVEMBRE 2026: entrare da fuori e
# aggiornare devono riuscire anche a meta' salto, kernel vecchio e
# ld-exos.so nuovo (sul PC di prova i dinamici cadevano a EIP 0).
STATICI_OBBLIGATI := $(BUILD_BIN)/login $(BUILD_BIN)/install $(BUILD_BIN)/sh \
                     $(BUILD_BIN_CD)/telnetd $(BUILD_BIN_CD)/sshd $(BUILD_BIN_CD)/netupdate \
                     $(wildcard $(BUILD_DRIVERS)/*.drv) \
                     $(wildcard $(BUILD_DRIVERS_CD)/*.drv)

# =============================================================================
# OGNI STRUMENTO DICHIARA LA PROPRIA VERSIONE
#
# ! LA REGOLA E' QUELLA DEL KERNEL — +0.001 A OGNI MODIFICA — E QUELLA DEL
# KERNEL E' STATA IGNORATA PER TREDICI COMMIT. Non perche' qualcuno l'avesse
# in mente e l'abbia disattesa: perche' nessuno la verificava, e una regola che
# vive nella testa di chi scrive non e' una regola, e' un ricordo. Qui si
# controlla almeno che la versione CI SIA: un programma nuovo senza versione lo
# ferma la build, non il primo che se ne accorge sei mesi dopo.
#
# Non si controlla che sia stata INCREMENTATA: quello vuole sapere cosa e'
# cambiato, e lo sa solo chi ha scritto la modifica.
#
# Fuori apposta, e ognuno per una ragione sua:
#   hello   e' l'esempio del programma SENZA libc — tre istruzioni dentro
#           _start, e la macro EX_VERSIONE sta nella libc;
#   floppy  e' un driver dinamico: non ha un main, l'ingresso e' un altro;
#   net, tty, usb   non sono programmi, sono codice condiviso fra driver;
#   drivers/audio   idem — anello, protocollo e main() dei driver audio. La
#           versione la dichiara la scheda: sb.drv, es1371.drv, ...
#   drivers/accel   e' SOLO accel_proto.h, il contratto fra chi ha i privilegi
#           da driver e chi disegna senza. Non c'e' un .c, quindi non c'e'
#           niente che possa stampare una versione: quella la dichiarano i due
#           che il protocollo lo parlano, sis.drv e wserver.
#
# ! LE VOCI SI POSSONO SCRIVERE COL PERCORSO, e a volte si DEVE. `audio` da
# solo escluderebbe anche bin/audio, che una versione ce l'ha e deve
# continuare a doverla avere: due directory diverse con lo stesso nome sono
# due programmi diversi, e un'esenzione scritta per una non vale per l'altra.
# =============================================================================
SENZA_VERSIONE := hello floppy net tty usb drivers/audio drivers/accel

# =============================================================================
# lib/exbig — interi lunghi, il primo dei tre pezzi che mancano all'https
#
# ! NON E' ANCORA UNA .so, E NON PER PIGRIZIA. La regola di questo sistema e'
# che una libreria condivisa conviene quando due programmi la usano; exbig oggi
# ne ha ZERO — exasn1 ed extls non esistono ancora. Una .so senza utenti sarebbe
# peso morto sul CD e, peggio, un artefatto che nessuno esercita: si scoprirebbe
# rotta il giorno in cui serve. Sta in lib/ come lib/excrypt, che e' compilata
# dentro chi la usa, e diventera' condivisa quando gli utenti ci saranno.
#
# ! MA SI COMPILA A OGNI BUILD, e questo si': una libreria che non entra in
# nessun eseguibile smette di compilare senza che nessuno se ne accorga. Qui si
# compila per i386 con i flag veri, e l'oggetto si butta — serve il compilatore,
# non il file.
#
# ! E LA PROVA STA SULL'HOST, dove c'e' un'aritmetica di cui fidarsi:
# `make prova-exbig` confronta migliaia di elevamenti a potenza con quelli di
# Python e poi verifica FIRME VERE dei certificati radice di questa macchina.
# Dentro EX-OS non si prova niente di tutto cio': exbig non sa cos'e' EX-OS.
# =============================================================================
EXBIG_SRC := lib/exbig/exbig.c
EXBIG_HDR := lib/exbig/exbig.h

.PHONY: verifica-exbig
verifica-exbig: $(EXBIG_SRC) $(EXBIG_HDR)
	@$(CC) $(CFLAGS_USER) -I lib/exbig -c $(EXBIG_SRC) -o $(BUILD_OBJ)/exbig_prova.o
	@echo "[OK] lib/exbig compila per i386 (nessun simbolo esterno)"

.PHONY: prova-exbig
prova-exbig:
	@python3 tools/prove/bigprova.py $(N)

# =============================================================================
# lib/exasn1 — DER e X.509, il secondo dei tre pezzi che mancano all'https
#
# Stessa scelta di exbig e per le stesse ragioni: non e' ancora una .so perche'
# non ha utenti, ma si compila a ogni build perche' una libreria che non entra
# in nessun eseguibile smette di compilare in silenzio.
#
# ! E QUI LA PROVA CONTA DOPPIO, perche' questi byte arrivano DALLA RETE.
# `make prova-exasn1` fa tre cose: confronta i campi letti con quelli che dice
# `openssl` su tutti i certificati radice di questa macchina, verifica le firme
# usando SOLO i nostri campi e il nostro exbig, e poi rovina un certificato in
# millecinquecento modi per vedere se il lettore esce dal proprio buffer.
# =============================================================================
EXASN1_SRC := lib/exasn1/exasn1.c
EXASN1_HDR := lib/exasn1/exasn1.h

.PHONY: verifica-exasn1
verifica-exasn1: $(EXASN1_SRC) $(EXASN1_HDR)
	@$(CC) $(CFLAGS_USER) -I lib/exasn1 -c $(EXASN1_SRC) -o $(BUILD_OBJ)/exasn1_prova.o
	@echo "[OK] lib/exasn1 compila per i386 (nessun simbolo esterno)"

.PHONY: prova-exasn1
prova-exasn1:
	@python3 tools/prove/asn1prova.py

# =============================================================================
# lib/excert — la catena: da un certificato a una radice di cui ci si fida
#
# ! E' LA PARTE CHE, SE MANCA, RENDE IL TLS PEGGIO DEL TESTO IN CHIARO. Una
# connessione cifrata con chiunque risponda e' cifrata con chi sta in mezzo, e
# la barra scrive `https://` — cioe' dice a chi legge che e' al sicuro.
#
# ! LA SUA PROVA COSTRUISCE UNA PKI VERA con openssl — radice, intermedia,
# sito — e poi la rovina: una CA che non e' una CA, una radice fuori dal
# magazzino, un byte cambiato, le date spostate. Un verificatore che risponde
# sempre «si'» passa il caso buono: sono i casi cattivi a smascherarlo, e il
# MOTIVO del rifiuto conta quanto il rifiuto.
# =============================================================================
EXCERT_SRC := lib/excert/excert.c
EXCERT_HDR := lib/excert/excert.h

.PHONY: verifica-excert
verifica-excert: $(EXCERT_SRC) $(EXCERT_HDR)
	@$(CC) $(CFLAGS_USER) $(EXTLS_INC) \
	    -c $(EXCERT_SRC) -o $(BUILD_OBJ)/excert_prova.o
	@echo "[OK] lib/excert compila per i386"

# ! LE FETTE DELLE LIBRERIE (tools/fette.py, il controllo degli indirizzi fissi
# fra 0x04000000 e 0x08000000) non ci sono piu' dal 19 novembre 2026: le
# librerie di EX-OS sono ET_DYN e il kernel le mette dove c'e' posto (voce 105).

.PHONY: prova-excert
prova-excert:
	@python3 tools/prove/certprova.py

# =============================================================================
# lib/extls — i pezzi che TLS 1.3 chiede e che non stanno altrove
#
# Per adesso tre: HMAC-SHA256, HKDF (con l'etichetta di TLS 1.3) e RSA-PSS.
#
# ! PSS NON E' UN DOPPIONE DI PKCS#1 v1.5: TLS 1.3 ha TOLTO v1.5 dalla
# CertificateVerify. I certificati restano firmati in v1.5 — e quello sta in
# lib/excert — mentre la firma che il server fa sul dialogo in corso e' PSS. Un
# TLS che sa fare solo v1.5 non completa nessun handshake 1.3.
# =============================================================================
EXTLS_SRC := lib/extls/extls_kdf.c lib/extls/extls_pss.c \
             lib/extls/extls_client.c lib/extls/extls_pem.c
EXTLS_HDR := lib/extls/extls.h

.PHONY: verifica-extls
verifica-extls: $(EXTLS_SRC) $(EXTLS_HDR)
	@for f in $(EXTLS_SRC); do \
	    n=$$(basename $$f .c); \
	    $(CC) $(CFLAGS_USER) $(EXTLS_INC) -c $$f \
	        -o $(BUILD_OBJ)/$${n}_prova.o || exit 1; \
	done
	@echo "[OK] lib/extls compila per i386"

.PHONY: prova-extls
prova-extls:
	@python3 tools/prove/tlsprova.py

# ! LA PROVA DEL CLIENTE E' L'UNICA CHE DICE SE L'https FUNZIONA. Le altre
# provano i mattoni contro dei numeri; questa mette lo stesso codice che gira
# dentro EX-OS a parlare con un server OpenSSL vero, e poi gli mette davanti
# un certificato di un altro sito, una radice sconosciuta e uno scaduto.
.PHONY: prova-cliente-tls
prova-cliente-tls:
	@python3 tools/prove/clientprova.py

# =============================================================================
# lib/excurva — ECDSA su P-256 e P-384: solo la verifica
#
# ! ESISTE PERCHE' MEZZO WEB NON SI APRIVA. Con le sole firme RSA,
# wikipedia.org e news.ycombinator.com rispondevano «nessun cifrario in
# comune»: hanno solo certificati ECDSA. E una curva sola non bastava — la
# chiave del sito e' quasi sempre P-256, ma l'intermedia che la firma sta su
# P-384 e firma con SHA-384.
#
# ! SI VERIFICA E BASTA, NON SI FIRMA. Firmare vuol dire generare un numero
# segreto per ogni firma, e un generatore appena debole rivela la chiave
# privata. Un browser non ha niente da firmare.
# =============================================================================
EXCURVA_SRC := lib/excurva/excurva.c
EXCURVA_HDR := lib/excurva/excurva.h

.PHONY: verifica-excurva
verifica-excurva: $(EXCURVA_SRC) $(EXCURVA_HDR)
	@$(CC) $(CFLAGS_USER) -I lib/excurva -I lib/exbig \
	    -c $(EXCURVA_SRC) -o $(BUILD_OBJ)/excurva_prova.o
	@echo "[OK] lib/excurva compila per i386"

# =============================================================================
# prova-wpa — i pezzi di crittografia che vuole il Wi-Fi, contro i loro vettori
#
# ! UN AES SBAGLIATO NON DA' UN ERRORE: da' un pacchetto che l'access point
# scarta, e da fuori sembra un problema di antenna. I vettori sono l'unico
# modo di sapere che questi numeri sono gli stessi del resto del mondo.
#
# ! E UN VETTORE TRASCRITTO MALE COSTA QUANTO UN DIFETTO DEL CODICE: la prima
# volta questa prova ha accusato PBKDF2 mentre le due attese di RFC 6070 erano
# scambiate. Ad accorgersene e' stato il vettore della PSK di WPA, che fa gli
# stessi 4096 giri e passava.
# =============================================================================
.PHONY: prova-wpa
prova-wpa:
	@mkdir -p $(PROVE_HOST_DIR)
	@cc -Wall -Wextra -O1 -o $(PROVE_HOST_DIR)/wpaprova \
	    tools/prove/wpaprova.c lib/excrypt/aes.c lib/excrypt/sha1.c \
	    -I lib/excrypt
	@$(PROVE_HOST_DIR)/wpaprova

.PHONY: prova-excurva
prova-excurva:
	@python3 tools/prove/curvaprova.py

# Le prove dei pezzi dell'https, in fila.
.PHONY: prova-tls
prova-tls: prova-exbig prova-exasn1 prova-excert prova-extls prova-excurva \
           prova-cliente-tls

# =============================================================================
# I banchi che girano SULL'HOST: HTML, CSS, HTTP e il lettore TrueType
#
# ! STAVANO FUORI DAL Makefile, E SI VEDE COSA COSTA. Erano quattro sorgenti in
# tools/prove/ che si compilavano a mano, con la riga di comando scritta nel
# commento in cima al file — e quella di ttfprova era rimasta indietro di uno
# split: raster.c era uscito da ttf.c e nessuno l'aveva aggiunta, quindi il
# banco non si collegava piu'. Nessuno se n'e' accorto perche' NIENTE LO
# CHIAMAVA.
#
# ! E' LO STESSO MODO IN CUI SI ERA SPENTA LA PROVA DELLA CATENA DEI
# CERTIFICATI: `make prova-tls` esisteva, ma certprova non compilava piu' da
# quando excert aveva imparato ECDSA. Una prova che non parte non fallisce —
# tace, ed e' molto peggio. Da qui in avanti stanno tutte dentro un bersaglio.
# =============================================================================
# ! I BANCHI NON VANNO IN build/, ma dove vanno gia' gli altri: certprova e
# tlsprova si costruiscono in /tmp da sempre. build/obj/ e' tracciato dal
# repository, e metterci dentro degli eseguibili dell'HOST — non del bersaglio
# — vorrebbe dire committarli.
PROVE_HOST_DIR := /tmp/exos-prove

.PHONY: prova-exhtml
prova-exhtml:
	@mkdir -p $(PROVE_HOST_DIR)
	@cc -Wall -O2 -o $(PROVE_HOST_DIR)/htmlprova \
	    tools/prove/htmlprova.c lib/exhtml/html.c -I lib/exhtml
	@$(PROVE_HOST_DIR)/htmlprova

# =============================================================================
# ExJs — il motore JavaScript, provato a pezzi (gettoni, albero, ...)
#
# ! IL PRIMO PEZZO E' L'ANALIZZATORE LESSICALE, e si prova da solo perche' un
# suo difetto non si presenta mai come un difetto suo: si presenta come un
# programma che fa un'altra cosa. `a >>>= b` letto male diventa un confronto
# seguito da spazzatura, e l'errore parla di un punto lontano da dove sta lo
# sbaglio. Contare i gettoni e' l'unico modo di sapere che la base regge prima
# di costruirci sopra il costruttore dell'albero.
# =============================================================================
.PHONY: prova-exjs
prova-exjs:
	@mkdir -p $(PROVE_HOST_DIR)
	@cc -Wall -Wextra -O2 -o $(PROVE_HOST_DIR)/jsprova \
	    tools/prove/jsprova.c lib/exjs/lex.c lib/exjs/parse.c \
	    lib/exjs/val.c lib/exjs/run.c lib/exjs/base.c lib/exjs/libreria.c lib/exjs/regexp.c -I lib/exjs
	@$(PROVE_HOST_DIR)/jsprova

# ! E COMPILA ANCHE PER IL BERSAGLIO, non solo per l'host. Il banco gira a 64
# bit; il motore girera' a 32, e le due cose non si accorgono da sole di essere
# diverse. Lo stesso controllo c'e' per extls e per excert.
.PHONY: verifica-exjs
verifica-exjs: lib/exjs/lex.c lib/exjs/parse.c lib/exjs/val.c lib/exjs/run.c \
               lib/exjs/base.c lib/exjs/libreria.c lib/exjs/regexp.c lib/exjs/exjs.h lib/exjs/exjs_int.h
	@for f in lib/exjs/lex.c lib/exjs/parse.c lib/exjs/val.c lib/exjs/run.c \
	          lib/exjs/base.c lib/exjs/libreria.c lib/exjs/regexp.c; do \
	    n=$$(basename $$f .c); \
	    $(CC) $(CFLAGS_USER) -I lib/exjs -I lib/include -c $$f \
	        -o $(BUILD_OBJ)/exjs_$${n}_prova.o || exit 1; \
	done
	@echo "[OK] lib/exjs compila per i386"

# =============================================================================
# IL BANCO DEL PONTE FRA L'ALBERO E IL MOTORE
#
# ! QUI SI COMPILANO INSIEME TRE LIBRERIE CHE NEL SISTEMA SONO SEPARATE, ed e'
# il senso della prova: exdom e' l'unico posto in cui exhtml ed exjs si
# guardano, e finche' non li si mette insieme non c'e' niente da provare. Il
# banco guarda il DOCUMENTO dopo lo script, non il valore che lo script rende:
# un ponte rotto rende valori benissimo — scrive `innerHTML` in una proprieta'
# JavaScript e lascia la pagina com'era — ed e' esattamente il difetto che gli
# oggetti esotici sono nati per rendere impossibile.
# =============================================================================
.PHONY: prova-exdom
prova-exdom:
	@mkdir -p $(PROVE_HOST_DIR)
	@cc -Wall -Wextra -O2 -o $(PROVE_HOST_DIR)/domprova \
	    tools/prove/domprova.c lib/exdom/exdom.c lib/exhtml/html.c \
	    lib/exjs/lex.c lib/exjs/parse.c lib/exjs/val.c lib/exjs/run.c \
	    lib/exjs/base.c lib/exjs/libreria.c lib/exjs/regexp.c -I lib/exdom -I lib/exjs -I lib/exhtml
	@$(PROVE_HOST_DIR)/domprova

.PHONY: verifica-exdom
verifica-exdom: lib/exdom/exdom.c lib/exdom/exdom.h
	@$(CC) $(CFLAGS_USER) -I lib/exdom -I lib/exjs -I lib/exhtml \
	    -I lib/include -c lib/exdom/exdom.c -o $(BUILD_OBJ)/exdom_prova.o
	@echo "[OK] lib/exdom compila per i386"

.PHONY: prova-excss
# =============================================================================
# ! LO STESSO BANCO, CON L'ALTRO MOTORE SOTTO — ed e' la prova che la
# divisione in tre librerie serviva a qualcosa.
#
# domprova.c non cambia di una riga, exdom.c nemmeno: si cambia solo CHI
# implementa exjs.h — lib/exjs (il nostro ES3) oppure lib/exqjs (QuickJS).
# Se le novantadue prove passano da tutt'e due, il ponte e' davvero
# indipendente dal motore; se ne passano meno, la differenza dice esattamente
# dove l'interfaccia perde qualcosa.
#
# ! VUOLE I SORGENTI DI QUICKJS ADATTATI, che non stanno nel repository:
#     python3 tools/quickjs-exos/applica.py quickjs
# Senza, il bersaglio lo dice invece di fallire in mezzo alla compilazione.
# =============================================================================
QUICKJS_DIR ?= quickjs

prova-exqjs:
	@bash tools/quickjs-exos/prendi.sh $(QUICKJS_DIR)
	@mkdir -p $(PROVE_HOST_DIR)
	@cc -w -O1 -o $(PROVE_HOST_DIR)/domqjs \
	    tools/prove/domprova.c lib/exdom/exdom.c lib/exhtml/html.c \
	    lib/exqjs/exqjs.c \
	    $(QUICKJS_DIR)/quickjs.c $(QUICKJS_DIR)/libregexp.c \
	    $(QUICKJS_DIR)/libunicode.c $(QUICKJS_DIR)/dtoa.c \
	    -I lib/exdom -I lib/exjs -I lib/exhtml -I $(QUICKJS_DIR) -lm -lpthread
	@$(PROVE_HOST_DIR)/domqjs
	@echo ""
	@echo "=== e la pagina vera, con QuickJS sotto ==="
	@$(PROVE_HOST_DIR)/domqjs tools/prove/sito/script.html | head -6

.PHONY: prova-exqjs

prova-excss:
	@mkdir -p $(PROVE_HOST_DIR)
	@# ! IL CSS TIRA DENTRO html.c, e non e' un di piu': un selettore si
	@# decide sul NOME e sugli ATTRIBUTI del nodo, cioe' chiamando
	@# html_nome e html_attr. Un foglio di stile senza albero non si prova.
	@cc -Wall -O2 -o $(PROVE_HOST_DIR)/cssprova \
	    tools/prove/cssprova.c lib/excss/css.c lib/exhtml/html.c \
	    -I lib/excss -I lib/exhtml
	@$(PROVE_HOST_DIR)/cssprova

# =============================================================================
# ! LA DISPENSA DEI BISCOTTI SI PROVA DA SOLA, e per questo sta in un file suo
# invece che dentro browser.c. Le sue regole — quali biscotti valgono per
# quale dominio e per quale percorso — si sbagliano in silenzio e in modi che
# non si vedono navigando: un suffisso confrontato a lettere manda i biscotti
# di `ex.os` a `notex.os`. Nessuna di quelle regole ha bisogno di uno schermo,
# di una rete o di un disco, e l'ora si passa come numero.
# =============================================================================
.PHONY: prova-biscotti
prova-biscotti: $(PSL_H)
	@mkdir -p $(PROVE_HOST_DIR)
	@cc -Wall -Wextra -O2 -o $(PROVE_HOST_DIR)/bisprova \
	    tools/prove/bisprova.c exwin/bin/exbrowser/biscotti.c \
	    -I exwin/bin/exbrowser -I $(PSL_DIR)
	@$(PROVE_HOST_DIR)/bisprova

.PHONY: prova-exhttp
prova-exhttp:
	@mkdir -p $(PROVE_HOST_DIR)
	@cc -Wall -O2 -o $(PROVE_HOST_DIR)/httpprova \
	    tools/prove/httpprova.c lib/exhttp/http.c -I lib/exhttp
	@$(PROVE_HOST_DIR)/httpprova

# ! ttfprova NON DICE «passa» O «fallisce»: legge un font vero e stampa quello
# che ci ha trovato — unita' per em, glifi, metriche, un contorno composto. Qui
# si guarda che il lettore REGGA sui font che il sistema si porta dietro, che
# e' gia' la meta' del lavoro: quando ttf.c si rompe, si rompe qui e subito.
.PHONY: prova-exfont
prova-exfont:
	@mkdir -p $(PROVE_HOST_DIR)
	@cc -Wall -O2 -o $(PROVE_HOST_DIR)/ttfprova \
	    tools/prove/ttfprova.c lib/exfont/ttf.c lib/exfont/raster.c \
	    -I lib/exfont -I tools/prove
	@for f in exwin/font/*.ttf; do $(PROVE_HOST_DIR)/ttfprova "$$f" || exit 1; done

# Tutti i banchi dell'host, in fila.
.PHONY: prove-host
prove-host: prova-exhtml prova-excss prova-exhttp prova-exfont prova-exdom \
            prova-biscotti

.PHONY: verifica-versioni
verifica-versioni:
	@mancanti=""; \
	for d in $(BIN_DIR)/*/ exwin/bin/*/ $(DRIVER_DIR)/*/; do \
	    n=$$(basename "$$d"); \
	    p=$$(echo "$$d" | sed 's:/*$$::'); \
	    salta=0; \
	    for e in $(SENZA_VERSIONE); do \
	        [ "$$n" = "$$e" ] && salta=1; \
	        [ "$$p" = "$$e" ] && salta=1; \
	    done; \
	    [ $$salta -eq 1 ] && continue; \
	    grep -qE "EX_VERSIONE\(|SH_VERSIONE" "$$d"*.c 2>/dev/null && continue; \
	    mancanti="$$mancanti $$n"; \
	done; \
	if [ -n "$$mancanti" ]; then \
	    echo ""; \
	    echo "  ! Questi strumenti non dichiarano la propria versione:$$mancanti"; \
	    echo ""; \
	    echo "    In cima al file, dopo gli #include:"; \
	    echo "        EX_VERSIONE(\"<nome>\", \"0.001\");"; \
	    echo ""; \
	    echo "    Da li' in poi \`<nome> -version\` stampa la versione, e la"; \
	    echo "    regola e' quella del kernel: +0.001 a ogni modifica."; \
	    echo ""; \
	    exit 1; \
	fi; \
	echo "[OK] ogni strumento dichiara la propria versione"

.PHONY: verifica-statici
verifica-statici: $(PROGRAMMI_FLOPPY) $(PROGRAMMI_CD) $(DRIVER_CD)
	@sbagliati=""; \
	for f in $(STATICI_OBBLIGATI); do \
	    [ -f "$$f" ] || continue; \
	    if LC_ALL=C readelf -lW "$$f" 2>/dev/null | grep -q "INTERP"; then \
	        sbagliati="$$sbagliati $$(basename $$f)"; \
	    fi; \
	done; \
	if [ -n "$$sbagliati" ]; then \
	    echo ""; \
	    echo "  ! Questi DEVONO essere statici e non lo sono:$$sbagliati"; \
	    echo ""; \
	    echo "    Sono i programmi con cui si entra, si ripara e si avvia la"; \
	    echo "    macchina: se dipendono da /lib/ld-exos.so, il giorno che quel"; \
	    echo "    file e' rotto non c'e' piu' modo di aggiustarlo."; \
	    echo ""; \
	    echo "    Nella loro regola ci vuole  \$$(BUILD_OBJ)/<nome>_libc.o"; \
	    echo "    (cioe' lib/libc.c compilato dentro), NON \$$(LIBC_DIN)."; \
	    echo ""; \
	    exit 1; \
	fi; \
	echo "[OK] login, install, sh, telnetd, sshd, netupdate e i driver sono statici"

# =============================================================================
# verifica-ascii — le stringhe a schermo si scrivono in ASCII puro
#
# ! NON E' UNA QUESTIONE DI STILE, E' UN DIFETTO VISIBILE. La console di EX-OS
# e' code page 437. Un trattino lungo UTF-8 sono tre byte — E2 80 94 — e li'
# valgono tre glifi: Gamma, C con cediglia, o con dieresi. Il 16 settembre 2026
# `netupdate -check` stampava «Registro da /tmp/netupdate GCo sistema 0.218», e
# per un momento e' sembrato un registro corrotto invece di un trattino.
#
# ! E GUARDA SOLO DENTRO LE VIRGOLETTE. Negli accenti dei COMMENTI non c'e'
# niente di male — la regola del progetto dice proprio che stanno li', perche'
# quel testo non passa da nessuno schermo. Per distinguere le due cose bisogna
# saltare commenti e caratteri come farebbe un compilatore, e infatti non e' un
# grep: e' tools/solo_ascii.py.
#
# Ottantotto stringhe sono state corrette in un colpo solo il giorno che il
# difetto e' saltato fuori. Questo bersaglio esiste per l'ottantanovesima.
# =============================================================================
.PHONY: verifica-ascii
verifica-ascii:
	@python3 tools/solo_ascii.py .

.PHONY: verifica-programmi
verifica-programmi: $(PROGRAMMI_FLOPPY) $(PROGRAMMI_CD) $(DRIVER_CD)
	@mancanti=""; \
	for d in $(BIN_DIR)/*/; do \
	    n=$$(basename "$$d"); \
	    [ -f "$(BUILD_BIN)/$$n" ]    && continue; \
	    [ -f "$(BUILD_BIN_CD)/$$n" ] && continue; \
	    mancanti="$$mancanti $$n"; \
	done; \
	for d in $(DRIVER_DIR)/*/; do \
	    n=$$(basename "$$d"); \
	    salta=0; \
	    for e in $(NON_DRIVER); do [ "$$n" = "$$e" ] && salta=1; done; \
	    [ $$salta -eq 1 ] && continue; \
	    [ -f "$(BUILD_DRIVERS)/$$n.drv" ]    && continue; \
	    [ -f "$(BUILD_DRIVERS_CD)/$$n.drv" ] && continue; \
	    mancanti="$$mancanti $$n.drv"; \
	done; \
	if [ -n "$$mancanti" ]; then \
	    echo ""; \
	    echo "  ! Questi sorgenti non producono niente:$$mancanti"; \
	    echo ""; \
	    echo "    Ognuno ha bisogno di due cose nel Makefile:"; \
	    echo "      1. una regola che lo compili in $(EXOS_FUORI)/build/bin (sistema di"; \
	    echo "         base, va anche sul floppy) oppure in $(EXOS_FUORI)/build/bin-cd"; \
	    echo "         (solo CD di EX-OS);"; \
	    echo "      2. il suo nome in PROGRAMMI_FLOPPY o in PROGRAMMI_CD,"; \
	    echo "         che e' cio' che lo fa costruire."; \
	    echo ""; \
	    echo "    Vedi il blocco 'DOVE VA OGNI PROGRAMMA' in testa a questo"; \
	    echo "    Makefile. I linguaggi (gcc, fbc, as, ld) non vanno li':"; \
	    echo "    stanno sul CD degli strumenti, che li prende gia' fatti."; \
	    echo ""; \
	    exit 1; \
	fi; \
	echo "[OK] ogni sorgente di bin/ e drivers/ finisce su un'immagine"

# =============================================================================
# LE DUE IMMAGINI COMPLETE
#
#   dist/exos.iso         il SISTEMA: kernel, comandi di base, rete, driver
#   dist/exos-tools.iso   i LINGUAGGI: gcc, g++, cpp, cc1, fbc, as, ld,
#                         libstdc++, OpenSSL — tutto cio' che si installa
#                         a parte con `toolinst`
#
# Sono due dischi e non uno perche' il secondo pesa 150 MB e serve a chi
# sviluppa; il primo basta a installare e usare il sistema.
# =============================================================================
.PHONY: iso-tutte
iso-tutte: iso-exos iso
	@echo ""
	@echo "============================================"
	@echo " Le due immagini sono pronte"
	@echo "============================================"
	@ls -la $(ISOX_IMG) $(ISO_IMG) 2>/dev/null || true
	@echo ""
	@echo "  $(ISOX_IMG)"
	@echo "      il sistema: comandi, rete, driver. Avviabile."
	@echo "  $(ISO_IMG)"
	@echo "      i linguaggi. Si installa con  toolinst /disco"
	@echo ""

.PHONY: iso
iso: $(ISO_IMG)

# =============================================================================
# IL CD DI EX-OS — avviabile, con il sistema sopra
#
# ! E' UN DISCO DIVERSO da exos-tools.iso. Quello e' il CD di SVILUPPO:
# GCC, as, ld, le librerie di calcolo, i sorgenti — roba di terzi portata
# qui. Questo porta solo cio' che e' nato in questo progetto: il sistema,
# i driver, gli strumenti.
#
# ! AVVIABILE PER EMULAZIONE FLOPPY. Dentro c'e' dist/floppy.img come
# immagine di avvio El Torito: il BIOS la presenta come A:, stage1 e
# stage2 la leggono con l'INT 13h — che e' proprio cio' che il BIOS emula —
# e caricano il kernel. Il percorso di avvio collaudato non cambia.
#
# ! POI IL KERNEL PASSA AL CD, e deve. In modo protetto l'INT 13h non si
# puo' chiamare, e dietro l'emulazione non c'e' nessun controller floppy:
# fat12_init fallisce, e quel fallimento e' il segnale che vfs_init usa
# per montare come root il lettore ATAPI. Da qui la conseguenza che decide
# il contenuto di questo disco: il sistema che gira e' QUELLO SUL CD, non
# quello dentro boot.img. I due devono contenere le stesse cose, o si
# avvia una versione e se ne esegue un'altra.
# =============================================================================
ISOX_ROOT := $(BUILD_DIR)/iso-exos
ISOX_IMG  := $(DIST_DIR)/exos.iso

# I binari che esistono SOLO su questo CD, raccolti in una variabile invece
# che ripetuti nella riga della regola: erano quattordici nomi, e xcp non
# c'era perche' un elenco lungo scritto a mano e' il posto dove le cose si
# dimenticano. Le variabili sono definite piu' sopra, accanto alle rispettive
# regole, e qui sono tutte gia' note perche' questa riga make la legge dopo.
BINARI_SOLO_CD := $(SYNC_BIN) $(GUARDIA_BIN) $(WIFID_BIN) $(EXTASKBAR_BIN) $(PROVA64_BIN) $(SHA256SUM_BIN) $(CATTURA_BIN) $(GREP_BIN) $(READLINK_BIN) $(CRYPTTEST_BIN) $(FILIPROVA_BIN) $(NETDETECT_BIN) $(NETTEST_BIN) $(PING_BIN) $(IPCFG_BIN) \
                  $(TCPSERV_BIN) $(TELNETD_BIN) $(CRYPTTEST_BIN) $(SSHD_BIN) \
                  $(DHCP_BIN) $(HOST_BIN) $(TCPTEST_BIN) $(FTP_BIN) \
                  $(TELNET_BIN) $(XCP_BIN) $(AGGIUNGI_BIN) $(DMESG_BIN) $(SMPPROVA_BIN) $(CPU_BIN) $(AHCI_CMD_BIN) $(WINPROVA_BIN) $(EXWINCMD_BIN) \
                  $(SCARICA_BIN) $(SENDERROR_BIN) $(NETSPEED_BIN) $(POLLTEST_BIN) $(MODULO_BIN) \
                  $(CDINSTALL_BIN) $(SWAPTEST_BIN) $(LIBCTEST_BIN) $(HELLO_BIN) \
                  $(AUDIO_BIN) $(NETUPDATE_BIN) $(WIFI_BIN) $(BLKSCAN_BIN) $(BLKPROVA_BIN) $(AUTOMOUNT_BIN) \
                  $(EJECT_BIN) $(GPM_BIN) $(FTPSWAP_BIN) $(SOCCORSO_BIN) $(SHMTEST_BIN) \
                  $(FBPROVA_BIN) $(MEMPROVA_BIN) $(GFEDIT_BIN) $(ZIP_BIN) $(TAR_BIN) $(GZIP_BIN) $(GUNZIP_BIN) $(RUNBAS_BIN) \
                  $(HELP_BIN) $(KBPROVA_BIN) $(NICE_BIN) $(RENICE_BIN) $(TRACCIA_BIN) $(LN_BIN)
# ! QUESTA LISTA E' LA DIPENDENZA DELL'ISO, E VA TENUTA ALLINEATA A
# DRIVER_CD. Sono due elenchi della stessa cosa: DRIVER_CD dice COSA
# COSTRUIRE (nomi di bersagli .PHONY), questo dice DA COSA DIPENDE L'IMMAGINE
# (nomi di file). Un driver aggiunto solo al primo si costruisce e non entra
# mai in un'ISO nuova.
#
# ! ED E' SUCCESSO, il 13 agosto 2026, con uhci.drv. Il codice degli hub USB
# era giusto al primo colpo e per TRE PROVE DI FILA ha detto «non e' un HID»:
#
#     build/drivers-cd/uhci.drv   13:12:25
#     dist/exos.iso               12:53:59
#
# L'ISO non si rifaceva, quindi ogni prova girava sul driver di venti minuti
# prima. Tre corse «fallite» erano tre corse dello stesso binario superato.
#
# ! E verifica-programmi NON lo prende: quella controlla che ogni sorgente
# finisca su un'immagine, cioe' la PRESENZA. Qui mancava la DIPENDENZA, e le
# due cose si somigliano abbastanza da far credere di essere coperti.
# Il controllo che manca lo fa `verifica-dipendenze-cd` qui sotto.
DRIVER_SOLO_CD_OUT := $(AR5K_DRV_OUT) $(WIFISIM_OUT) $(FETTA_OUT) $(NE2K_DRV_OUT) $(PCNET_DRV_OUT) \
                      $(SIS900_DRV_OUT) $(CARDBUS_DRV_OUT) \
                      $(E1000_DRV_OUT) $(NFORCE_DRV_OUT) $(NV50_DRV_OUT) $(NV40_DRV_OUT) $(BGA_DRV_OUT) $(VMSVGA_DRV_OUT) $(CPUFREQ_DRV_OUT) $(DPMS_DRV_OUT) $(LPT_DRV_OUT) $(RTL8169_DRV_OUT) \
                      $(IP_DRV_OUT) \
                      $(SB_DRV_OUT) $(ES1371_DRV_OUT) \
                      $(AC97_DRV_OUT) $(HDAUDIO_DRV_OUT) \
                      $(SONDA_OUT) $(RAMDISK_OUT) $(EHCI_OUT) $(OHCI_OUT) \
                      $(FLOPPY_DRV_OUT) $(SIS_OUT) $(MAPPA_OUT)

# ! verifica-programmi E' UNA PREREQUISITA D'ORDINE (dopo la barra).
# Cosi' viene eseguita prima di costruire il CD — e ferma tutto se un
# sorgente e' rimasto fuori dalle liste — senza per questo far risultare il
# CD da rifare a ogni invocazione: e' un bersaglio finto, non ha una data, e
# fra le prerequisite normali renderebbe l'immagine perennemente scaduta.
# ! LA GUARDIA CHE MANCAVA. Confronta i .drv che il Makefile sa costruire per
# il CD con quelli da cui l'ISO dichiara di dipendere, e si ferma se i due
# elenchi divergono. Senza, l'unico sintomo e' un'immagine vecchia — che non
# assomiglia per niente a un errore di compilazione.
.PHONY: verifica-dipendenze-cd
verifica-dipendenze-cd:
	@fatti=""; \
	for d in $(DRIVER_SOLO_CD_OUT); do fatti="$$fatti $$(basename $$d)"; done; \
	manca=""; \
	for s in drivers/*/; do \
	    n=$$(basename $$s); \
	    if [ -f "$$s/$$n.c" ] && [ -f "$(BUILD_DRIVERS_CD)/$$n.drv" ]; then \
	        case " $$fatti " in *" $$n.drv "*) ;; *) manca="$$manca $$n.drv";; esac; \
	    fi; \
	done; \
	if [ -n "$$manca" ]; then \
	    echo "[ERRORE] driver del CD fuori da DRIVER_SOLO_CD_OUT:$$manca"; \
	    echo "         l'ISO non dipende da loro: si costruiscono e l'immagine"; \
	    echo "         resta VECCHIA, senza nessun errore. Vedi il commento"; \
	    echo "         accanto a DRIVER_SOLO_CD_OUT nel Makefile."; \
	    exit 1; \
	fi; \
	echo "[OK] ogni driver del CD e' fra le dipendenze dell'ISO"
	@# ! E LO STESSO CONTROLLO SUI PROGRAMMI, che prima non c'era. Il
	@# commento accanto a BINARI_SOLO_CD avvertiva della trappola e la
	@# guardia copriva solo i driver: il 1 settembre 2026 ci e' cascato
	@# `audio`, compilato, corretto, e assente da un'ISO che si ricostruiva
	@# senza toccarlo. Tre prove di fila hanno girato sul binario vecchio,
	@# esattamente come con uhci.drv ad agosto.
	@fatti=""; \
	for b in $(BINARI_SOLO_CD); do fatti="$$fatti $$(basename $$b)"; done; \
	manca=""; \
	for f in $(BUILD_BIN_CD)/*; do \
	    [ -f "$$f" ] || continue; \
	    n=$$(basename $$f); \
	    case " $$fatti " in *" $$n "*) ;; *) manca="$$manca $$n";; esac; \
	done; \
	if [ -n "$$manca" ]; then \
	    echo "[ERRORE] programmi del CD fuori da BINARI_SOLO_CD:$$manca"; \
	    echo "         l'ISO non dipende da loro: si ricompilano e l'immagine"; \
	    echo "         resta VECCHIA, senza nessun errore."; \
	    exit 1; \
	fi; \
	echo "[OK] ogni programma del CD e' fra le dipendenze dell'ISO"

$(ISOX_IMG): Makefile $(FLOPPY_IMG) $(FLOPPY_SERIE) $(RDBOOT_LZ4) $(MOD_EXT4_OUT) $(MOD_ACPI_OUT) boot/autoexec.sh boot/avvio.sh $(DRIVER_SOLO_CD_OUT) \
             $(FONT_TTF) $(FONT_TTF_DIR)/LICENSE $(FONT_TTF_DIR)/LICENSE.DejaVu \
             $(EXWIN_DOC) \
             $(EXWIN_OUT) $(EXWIN_APPLIST) $(EXWIN_TIPI) $(EXWIN_ICONE) $(EXWIN_SUONI) \
             $(PROVA_PNG) $(PROVA_ICO) $(PROVA_JPG) \
             $(PROVA_WAV) $(PROVA_MID) \
             $(WSERVER_OUT) \
             $(BINARI_SOLO_CD) $(ISO_MKISO) README.md README.it.md \
             gpl-2.0.txt boot/kernel.cfg boot/kernel.txt boot/help.txt $(LOGO_EXL) \
             boot/telnetd.cfg \
             | verifica-programmi verifica-dipendenze-cd
	@echo "=== Creazione CD di EX-OS (avviabile) ==="
	@mkdir -p $(DIST_DIR)
	@rm -rf $(ISOX_ROOT)
	@mkdir -p $(ISOX_ROOT)/bin $(ISOX_ROOT)/lib $(ISOX_ROOT)/dev \
	          $(ISOX_ROOT)/boot $(ISOX_ROOT)/doc $(ISOX_ROOT)/USB
	@# ! /USB VUOTA, E DEVE ESSERCI. Il VFS monta su un nome che NON esiste,
	@# ma la directory che lo conterra' si': senza, `mount usb0 /USB/DRIVE0`
	@# risponde ENOENT. Avviando dal CD la radice e' di sola lettura e
	@# `automount` non la puo' creare - proprio la macchina dove serve di
	@# piu', perche' e' quella senza disco su cui scrivere.
	@# =====================================================================
	@# ! IL MANIFESTO DEL MINIMALE, e non e' un elenco scritto a mano.
	@#
	@# `install` deve poter installare «il sistema minimale» — cioe' cio' che
	@# sta sul floppy — anche quando lo si lancia dal CD, che di roba ne ha
	@# molta di piu'. Sapere COSA sta sul floppy e' una domanda a cui puo'
	@# rispondere solo il floppy: qui si legge l'immagine appena costruita e
	@# se ne scrive l'elenco.
	@#
	@# ! UN ELENCO SCRITTO NEL SORGENTE DELL'INSTALLATORE SAREBBE UNA SECONDA
	@# VERITA', e divergerebbe dal floppy al primo programma aggiunto o tolto.
	@# Questo invece e' il floppy stesso, letto.
	@# =====================================================================
	@# ! E DAL 22 OTTOBRE 2026 IL FLOPPY PORTA SOLO L'AVVIO (@RDBOOT): i
	@# programmi e i driver del minimale stanno in rdboot, e il suo elenco
	@# (rdboot.lista, scritto da tools/mkrdboot.sh) si aggiunge qui.
	@{ mdir -i $(FLOPPY_IMG) -b -/ :: 2>/dev/null | grep -v '/$$' | \
	    sed 's|^::/||' | tr 'A-Z' 'a-z'; cat $(RDBOOT_LISTA); } | sort -u \
	    > $(ISOX_ROOT)/boot/minimale.txt || true
	@cp $(RDBOOT_LZ4) $(ISOX_ROOT)/boot/rdboot.lz4
	@echo "     manifesto del minimale: $$(grep -c '' $(ISOX_ROOT)/boot/minimale.txt) file"
	@cp $(BUILD_BIN)/* $(ISOX_ROOT)/bin/ 2>/dev/null || true
	@cp $(BUILD_BIN)/mount $(ISOX_ROOT)/bin/umount 2>/dev/null || true
	@# Programmi che esistono solo sul CD, vedi BUILD_BIN_CD in testa.
	@cp $(BUILD_BIN_CD)/* $(ISOX_ROOT)/bin/ 2>/dev/null || true
	@cp $(BUILD_LIB)/* $(ISOX_ROOT)/lib/ 2>/dev/null || true
	@# /lib/ld-exos.so (voce 105): the shared libc and the interpreter the
	@# kernel (0.350) starts for every program linked without -static
	@bash tools/costruisci-ld.sh 32 $(EXOS_FUORI)/build/ld > /dev/null
	@cp $(EXOS_FUORI)/build/ld/ld-exos.so $(ISOX_ROOT)/lib/
	@# /lib/libresolv.so.2: names the libc, where res_query is (Thunderbird, Qt)
	@cp $(EXOS_FUORI)/build/ld/libresolv.so.2 $(ISOX_ROOT)/lib/
	@# /lib/libgpm.so.2: gpm's client side (voce 173, FreeBASIC's GETMOUSE)
	@cp $(EXOS_FUORI)/build/ld/libgpm.so.2 $(ISOX_ROOT)/lib/
	@# libm.so.4 (openlibm, 3 November 2026): programs linked to shared objects
	@# and the libraries they load take their math from it (lib/libc_dl.c,
	@# tools/librerie-exos/comune.sh). Only the file named by DT_NEEDED: EX-OS
	@# has no symbolic links, libm.so is for the linker in the sysroot.
	@cp $(EXOS_FUORI)/cross_build/libm-exos32/exos/lib/libm.so.4 $(ISOX_ROOT)/lib/ 2>/dev/null || true
	@# libstdc++.so.6, libgcc_s.so.1: the C++ runtime of what is not -static
	@# (voce 85, tools/librerie-exos/cxx-condivise.sh), in /lib like libm.
	@cp $(EXOS_FUORI)/cross_build/cxx-exos32/exos/lib/libstdc++.so.6 $(EXOS_FUORI)/cross_build/cxx-exos32/exos/lib/libgcc_s.so.1 $(ISOX_ROOT)/lib/ 2>/dev/null || true
	@cp $(BUILD_DRIVERS)/*.drv $(ISOX_ROOT)/dev/ 2>/dev/null || true
	@# il modulo che scrive ext2/3/4: senza, la radice di un disco installato
	@# da qui partirebbe in sola lettura (kernel 0.263)
	@cp $(MOD_EXT4_OUT) $(ISOX_ROOT)/dev/
	@# ACPICA (voce 149): power off through _PTS and _S5
	@cp $(MOD_ACPI_OUT) $(ISOX_ROOT)/dev/
	@# I driver che sul floppy non ci stanno (o non ci servono): il CD è
	@# la loro unica destinazione, vedi BUILD_DRIVERS_CD in testa.
	@cp $(BUILD_DRIVERS_CD)/*.drv $(ISOX_ROOT)/dev/ 2>/dev/null || true
	@# /exwin: le applicazioni grafiche, con il loro elenco. Separate da
	@# /bin perche' vogliono il server a finestre — vedi il blocco /exwin.
	@mkdir -p $(ISOX_ROOT)/exwin/bin $(ISOX_ROOT)/exwin/lib $(ISOX_ROOT)/exwin/dev
	@cp $(BUILD_EXWIN_BIN)/* $(ISOX_ROOT)/exwin/bin/ 2>/dev/null || true
	@cp $(EXWIN_APPLIST) $(ISOX_ROOT)/exwin/lib/ 2>/dev/null || true
	@cp $(EXWIN_TIPI) $(ISOX_ROOT)/exwin/lib/ 2>/dev/null || true
	@# ! LE ICONE, E CON IL PERCORSO CHE HANNO QUI. applicazioni.txt le
	@# nomina per percorso assoluto — /exwin/icon/baseapp/edit_64.ico — e un
	@# elenco che punta a file che sul CD non ci sono e' un menu senza
	@# icone che non dice perche'. Si copia l'albero intero: chi ne aggiunge
	@# una non deve toccare anche questa riga.
	@# ! SI SVUOTA PRIMA DI COPIARE, e vale solo per le icone. `cp -r`
	@# aggiunge e non toglie: un'icona cancellata dai sorgenti resterebbe
	@# sull'immagine per sempre, e si continuerebbe a vederla nel menu
	@# chiedendosi da dove salti fuori. Costa niente — sono pochi file — e
	@# rende la directory sull'immagine uguale a quella dei sorgenti.
	@#
	@# ! MA CANCELLARE UN'ICONA NON FA RIPARTIRE make DA SOLO: EXWIN_ICONE
	@# e' un wildcard, e un file che non c'e' piu' non e' fra le dipendenze.
	@# Chi toglie un'icona e vuole l'immagine aggiornata tocca un altro
	@# file, o cancella $(ISOX_IMG). E' il limite del wildcard, ed e' il
	@# prezzo per non dover elencare a mano ogni icona nuova.
	@rm -rf $(ISOX_ROOT)/exwin/icon
	@mkdir -p $(ISOX_ROOT)/exwin/icon
	@cp -r exwin/icon/* $(ISOX_ROOT)/exwin/icon/ 2>/dev/null || true
	@mkdir -p $(ISOX_ROOT)/exwin/sound
	@cp -f exwin/sound/* $(ISOX_ROOT)/exwin/sound/ 2>/dev/null || true
	@# ! E LA LIBRERIA CONDIVISA, che senza di lei le applicazioni grafiche
	@# non partono affatto. E' un file di /exwin/lib come l'elenco, ma non
	@# viene dai sorgenti: viene da build/, quindi ha una riga sua.
	@cp $(BUILD_EXWIN_LIB)/*.so $(ISOX_ROOT)/exwin/lib/ 2>/dev/null || true
	@# ! I FONT, COL LORO LICENSE ACCANTO. La OFL obbliga a spedire il testo
	@# della licenza insieme ai file: tenerlo nella stessa directory invece
	@# che in un elenco altrove e' cio' che rende impossibile dimenticarlo
	@# copiando. Vedi exwin/font/leggimi.md.
	@mkdir -p $(ISOX_ROOT)/exwin/font
	@cp $(FONT_TTF) $(ISOX_ROOT)/exwin/font/ 2>/dev/null || true
	@# ! E LA LICENZA DI DEJAVU E' UN FILE A PARTE, perche' e' un'ALTRA
	@# licenza: Liberation sta sotto la OFL, DejaVu sotto la Bitstream Vera.
	@# Metterle nello stesso LICENSE avrebbe fatto sembrare che valgano per
	@# tutti e due i font, che e' proprio quel che una licenza non deve
	@# lasciar credere.
	@cp $(FONT_TTF_DIR)/LICENSE $(FONT_TTF_DIR)/AUTHORS \
	    $(FONT_TTF_DIR)/LICENSE.DejaVu $(ISOX_ROOT)/exwin/font/
	@# La guida delle applicazioni grafiche: vedi EXWIN_DOC in testa.
	@mkdir -p $(ISOX_ROOT)/exwin/doc
	@cp $(EXWIN_DOC) $(ISOX_ROOT)/exwin/doc/ 2>/dev/null || true
	@# The shell's customisations in an ExWin window (sh 0.007).
	@mkdir -p $(ISOX_ROOT)/exwin/shell
	@cp exwin/shell/autoexec.sh $(ISOX_ROOT)/exwin/shell/autoexec.sh
	@# Le immagini di prova dei lettori: vedi PROVE_IMG_DIR.
	@# I due file con cui si prova il suono. Stanno in /suono e non in
	@# /exwin perche' non c'entrano con la grafica: li suona un comando di
	@# /bin, e la strada che percorrono e' quella di un gioco.
	@mkdir -p $(ISOX_ROOT)/suono
	@cp $(PROVA_WAV) $(ISOX_ROOT)/suono/prova.wav
	@cp $(PROVA_MID) $(ISOX_ROOT)/suono/prova.mid
	@cp $(PROVA_PNG) $(ISOX_ROOT)/exwin/prova.png
	@cp $(PROVA_ICO) $(ISOX_ROOT)/exwin/prova.ico
	@cp $(PROVA_JPG) $(ISOX_ROOT)/exwin/prova.jpg
	@# La RISERVA dei driver, da cui si installa.
	@#
	@# ! È UNA COPIA DI dev/, NON UN'ALTERNATIVA, e le due hanno compiti
	@# diversi: dev/ è ciò che serve al CD per avviarsi e funzionare
	@# mentre lo si usa, drivers/ è il catalogo che `hwconfig -d` sonda
	@# uno per uno con `-i` per decidere cosa copiare sul disco rigido.
	@# Tenerle separate è ciò che permette al catalogo di contenere anche
	@# driver che su QUESTA macchina non servono — è esattamente il suo
	@# scopo — senza che il CD provi a caricarli all'avvio.
	@mkdir -p $(ISOX_ROOT)/drivers
	@cp $(BUILD_DRIVERS)/*.drv $(ISOX_ROOT)/drivers/ 2>/dev/null || true
	@cp $(BUILD_DRIVERS_CD)/*.drv $(ISOX_ROOT)/drivers/ 2>/dev/null || true
	@cp boot/kernel.cfg $(ISOX_ROOT)/boot/kernel.cfg
	@# La spiegazione delle voci del .cfg. Il kernel non la legge: sta
	@# accanto al file che descrive perche' e' li' che serve.
	@cp boot/kernel.txt $(ISOX_ROOT)/boot/kernel.txt
	@# The boot logo (voce 150): the kernel reads it from /boot of the CD.
	@cp $(LOGO_EXL) $(ISOX_ROOT)/boot/logo.exl
	@# Il testo che /bin/help sfoglia: senza, `help` non ha niente da dire.
	@cp boot/help.txt $(ISOX_ROOT)/boot/help.txt
	@# La configurazione del servitore telnet: porta, shell, chi entra e da
	@# dove. Va sul CD perche' il servizio si accende da li'.
	@cp boot/telnetd.cfg $(ISOX_ROOT)/boot/telnetd.cfg
	@# ! I DUE FILE DI AVVIO SONO DUE PERCHE' CHI LI ESEGUE E' DIVERSO.
	@# avvio.sh lo esegue `login` da root prima dell'accesso, e ci sta la
	@# rete; autoexec.sh lo esegue la shell di chi entra, e ci stanno le
	@# sue cose. Vedi i due file per la via d'uscita se una riga si blocca.
	@# ! IL MAGAZZINO DELLE CA VA SUL CD DI EX-OS, non solo su quello degli
	@# strumenti: senza, `https` non si apre. E non e' una limitazione da
	@# aggirare — un TLS che cifra con chiunque risponda cifra con chi sta
	@# in mezzo, e la barra scrive `https://` lo stesso.
	@#
	@# ! SI COPIA DA QUESTA MACCHINA, e non si tiene nel repository: un
	@# elenco di CA e' una cosa VIVA — ne entrano, ne escono, ne scadono — e
	@# un file fermo dentro un git diventa sbagliato senza che nessuno se ne
	@# accorga. Se qui non c'e', il CD si fa lo stesso e lo dice.
	@mkdir -p $(ISOX_ROOT)/exos/ssl
	@for f in /etc/ssl/certs/ca-certificates.crt /etc/pki/tls/certs/ca-bundle.crt; do \
	    [ -f "$$f" ] && cp "$$f" $(ISOX_ROOT)/exos/ssl/certi.pem && break; \
	done; \
	if [ -f $(ISOX_ROOT)/exos/ssl/certi.pem ]; then \
	    echo "     CA: $$(grep -c 'BEGIN CERTIFICATE' $(ISOX_ROOT)/exos/ssl/certi.pem) certificati per https"; \
	else \
	    echo "     !  nessun magazzino di CA su questa macchina: https non si aprira'"; \
	fi
	@cp boot/avvio.sh $(ISOX_ROOT)/boot/avvio.sh
	@cp boot/autoexec.sh $(ISOX_ROOT)/boot/autoexec.sh
	@cp README.md README.it.md HANDOFF.md KERNEL_CORE_NOTES.md gpl-2.0.txt $(ISOX_ROOT)/doc/
	@cp INSTALLA-USB.txt INSTALLA-USB.en.txt $(ISOX_ROOT)/doc/
	@cp -r $(ISO_MANUALI) $(ISOX_ROOT)/doc/
	@echo "     manuali: $$(find $(ISO_MANUALI) -name '*.md' | wc -l) capitoli in /doc/manuali"
	@# ! Anche il kernel e stage2 sulla radice: non servono ad avviare —
	@# quelli usati stanno dentro boot.img — ma servono a `install`, che
	@# li cerca li' per copiarli su un disco rigido.
	@cp $(STAGE2_BIN) $(ISOX_ROOT)/LOADER.BIN
	@cp $(KERNEL_BIN) $(ISOX_ROOT)/KERNEL.BIN
	@# ! THE BOOT IMAGE IS 2,88 MB SINCE 9 DECEMBER 2026 (voce 164, the
	@# user: "il 2.88 e' idoneo per la partenza da cdrom con emulazione
	@# floppy"), as the 64-bit CD since the 7th: the same files as the floppy
	@# (tools/mkfloppy.sh FLOPPY_KB=2880), the full logo, the loaders
	@# assembled for 36 sectors per track (DISCHETTO=288) and without the
	@# volume in RAM. The 1,44 floppy had no room left for the logo; the CD
	@# took it with it. El Torito media type 3 (tools/mkiso.py).
	@mkdir -p $(BUILD_DIR)/avvio
	$(AS) -f bin -DDISCHETTO=288 bootloader/stage1/boot.asm -o $(BUILD_DIR)/avvio/stage1-cd.bin
	$(AS) -f bin -DSVGAMODO=$(SVGA_MODO) -DRAMDISCO=0 -DDISCHETTO=288 $(STAGE2_ASM_SRC) -o $(BUILD_DIR)/avvio/stage2-cd.bin
	@FLOPPY_KB=2880 FLOPPY_OUT=$(BUILD_DIR)/avvio/avvio-cd.img FLOPPY_LOGO=$(LOGO_EXL) \
	    FLOPPY_STAGE1=$(BUILD_DIR)/avvio/stage1-cd.bin FLOPPY_STAGE2=$(BUILD_DIR)/avvio/stage2-cd.bin \
	    $(TOOLS_DIR)/mkfloppy.sh > $(BUILD_DIR)/avvio/avvio-cd.log 2>&1 || { tail -5 $(BUILD_DIR)/avvio/avvio-cd.log; exit 1; }
	@grep -q 'LOGO.EXL copiato' $(BUILD_DIR)/avvio/avvio-cd.log || { echo "[ERRORE] il logo non e' nell'immagine di avvio del CD"; exit 1; }
	@echo "     immagine di avvio del CD: 2,88 MB, liberi $$(mdir -i $(BUILD_DIR)/avvio/avvio-cd.img :: 2>/dev/null | grep -i 'free' | tail -1 | tr -dc '0-9') byte"
	@python3 $(ISO_MKISO) $(ISOX_IMG) --da $(ISOX_ROOT) \
	    --avvio $(BUILD_DIR)/avvio/avvio-cd.img --etichetta "EXOS"
	@echo "[OK] CD di EX-OS: $(ISOX_IMG)"
	@echo "     Provalo senza floppy:  qemu-system-i386 -cdrom $(ISOX_IMG) -boot d -m 32M"

# =============================================================================
# IL CD IN PEZZI — perche' un file solo non ci sta piu'
#
# dist/exos-tools.iso e' cresciuto oltre i 50 MB, e sopra quella soglia le
# piattaforme di hosting cominciano ad avvisare (sopra i 100 MB rifiutano).
# Continuera' a crescere: cc1plus da solo vale una trentina di megabyte.
#
# ! NON SERVE A METTERLO IN GIT — DA GIT E' USCITO. Spezzare toglieva
# l'avviso dei 50 MB e lasciava intatto il guasto vero: un artefatto che
# cambia a ogni ricostruzione lascia una copia nuova e INTERA in ogni
# commit, per sempre. Le due ISO sono in .gitignore, e li' c'e' scritto
# perche'.
#
# Questi pezzi servono a PUBBLICARE il CD fuori dalla cronologia: allegato
# a un rilascio, messo su un disco, mandato a qualcuno. E' la stessa cosa
# che si fa con $(HD_IMG), solo che il CD non ci sta in un pezzo solo.
#
#     make iso-parti     -> dist/parti/exos-tools.zip + .z01, .z02, ...
#     make iso-unisci    -> ricompone dist/exos-tools.iso e ne verifica la
#                           sha256, cosi' un pezzo mancante si vede subito
#
# La dimensione dei pezzi si cambia:  make iso-parti ISO_PARTE=45m
# =============================================================================
ISO_PARTI  := $(DIST_DIR)/parti
ISO_PARTE  ?= 20m

.PHONY: iso-parti
iso-parti: $(ISO_IMG)
	@echo "=== CD degli strumenti in pezzi da $(ISO_PARTE) ==="
	@rm -rf $(ISO_PARTI)
	@mkdir -p $(ISO_PARTI)
	@# ! -j (junk paths): senza, dentro lo zip finirebbe "dist/exos-tools.iso"
	@# e chi lo apre si ritrova una directory che non si aspetta.
	@zip -q -s $(ISO_PARTE) -j $(ISO_PARTI)/exos-tools.zip $(ISO_IMG)
	@# ! sha256sum DA DENTRO dist/, cosi' il percorso nel file e' relativo
	@# e `sha256sum -c` lo ritrova. Con il percorso completo la verifica
	@# fallirebbe su qualunque macchina che non sia questa.
	@cd $(DIST_DIR) && sha256sum exos-tools.iso > parti/exos-tools.sha256
	@printf '%s\n' \
	  'Il CD degli strumenti di EX-OS, spezzato per stare sotto i 50 MB.' \
	  '' \
	  'Per rimetterlo insieme servono TUTTI i pezzi nella stessa directory:' \
	  'i .z01, .z02, ... e il .zip, che e'"'"' l'"'"'ULTIMO, non il primo.' \
	  '' \
	  'Linux/macOS:' \
	  '    zip -s 0 exos-tools.zip --out intero.zip' \
	  '    unzip intero.zip' \
	  '    sha256sum -c exos-tools.sha256' \
	  '' \
	  'Windows: 7-Zip e WinRAR aprono direttamente exos-tools.zip' \
	  'trovando i pezzi accanto.' \
	  '' \
	  'Oppure, dal repository:  make iso-unisci' \
	  > $(ISO_PARTI)/LEGGIMI.txt
	@echo "     $$(ls $(ISO_PARTI) | wc -l) file:"
	@ls -la $(ISO_PARTI) | awk 'NR>3 {printf "       %-24s %8.1f MB\n", $$9, $$5/1048576}'
	@echo "[OK] pezzi in $(ISO_PARTI)"

.PHONY: iso-unisci
iso-unisci:
	@echo "=== Ricomposizione del CD degli strumenti ==="
	@if [ ! -f $(ISO_PARTI)/exos-tools.zip ]; then \
	    echo "  ! manca $(ISO_PARTI)/exos-tools.zip" >&2; exit 1; \
	fi
	@cd $(ISO_PARTI) && zip -q -s 0 exos-tools.zip --out intero.zip
	@cd $(ISO_PARTI) && unzip -o -q intero.zip -d ..
	@rm -f $(ISO_PARTI)/intero.zip
	@# ! LA VERIFICA NON E' UNA FORMALITA': uno zip spezzato a cui manca un
	@# pezzo di mezzo si ricompone SENZA errore e da' un ISO troncato, che
	@# si monta e poi non trova i file.
	@cd $(DIST_DIR) && sha256sum -c parti/exos-tools.sha256
	@echo "[OK] $(ISO_IMG) ricomposto e verificato"

.PHONY: iso-exos
iso-exos: $(ISOX_IMG)

# Prova il CD degli strumenti dentro QEMU, montato su /cdrom.
.PHONY: run-iso
run-iso: $(FLOPPY_IMG) $(ISO_IMG)
	@echo "=== Avvio QEMU con il CD degli strumenti ==="
	$(QEMU) $(QEMU_FLAGS) -cdrom $(ISO_IMG)

# =============================================================================
# DISCO AVVIABILE
#
# Il terzo supporto, e il primo su cui EX-OS ha spazio per crescere: 511 MB
# contro gli 897 KB liberi del floppy. Serve per gli strumenti che sul
# floppy non entrano, e per la ragione che il CD non puo' coprire — su un
# CD si legge e basta, mentre l'OUTPUT di una compilazione deve poter
# essere scritto da qualche parte.
#
# NON fa parte di `make all`, per la stessa ragione del CD: costruirlo
# richiede un giro completo in QEMU (formattazione e installazione le fa
# EX-OS stesso, vedi tools/mkhd.sh) e chi compila il sistema non deve
# aspettarlo.
# =============================================================================
# ! IL DISCO NON STA IN dist/, ED E' UNA CORREZIONE. dist/ e' cio' che si
# DISTRIBUISCE — il floppy e i due CD — e `make distclean` lo cancella tutto.
# Un disco rigido non e' un prodotto da distribuire: e' uno STATO. Ci sta
# dentro un sistema installato, con i file che ci ha messo chi lo usa, e
# ricostruirlo costa un giro completo in QEMU perche' formattazione e
# installazione le fa EX-OS stesso. Tenerlo in dist/ voleva dire che un
# `make distclean` — che uno lancia per liberare spazio dalle ISO — portava
# via anche quello, senza chiedere niente.
DISCHI_DIR := $(EXOS_FUORI)/dischi
HD_IMG := $(DISCHI_DIR)/hd.img

.PHONY: hd
hd: $(FLOPPY_IMG)
	@chmod +x $(TOOLS_DIR)/mkhd.sh
	@$(TOOLS_DIR)/mkhd.sh

# -boot c e nessun floppy: e' il punto della prova. Lasciare il floppy
# attaccato proverebbe una cosa diversa da quella voluta — un sistema che
# parte davvero da disco, non uno che ci ripiega sopra.
.PHONY: run-hd
run-hd: $(HD_IMG)
	@echo "=== Avvio QEMU dal disco (senza floppy) ==="
	$(QEMU) -drive file=$(HD_IMG),format=raw,if=ide \
		-m 32M -boot c -no-reboot -no-shutdown

$(HD_IMG):
	@echo "$(HD_IMG) non esiste: lancia 'make hd'." >&2
	@false

# =============================================================================
# usb — LA CHIAVETTA: L'AMBIENTE INTERO, SU UN SUPPORTO CHE SI SCRIVE
#
#     make usb DISPOSITIVO=/dev/sdX [MB=1024]
#
# Il quarto supporto, e l'unico che mette insieme le due cose che finora
# stavano su dischi diversi: gli strumenti (che sono sul CD, in sola lettura) e
# un posto dove scrivere (che il CD non puo' essere). Su una chiavetta il
# compilatore e la directory di lavoro stanno sullo stesso volume.
#
# ! LA CHIAVETTA VIENE FORMATTATA, e per questo la voce non parte da sola: il
# dispositivo va NOMINATO, e prima di toccare un settore lo script dice cosa
# sta per cancellare e aspetta che si BATTA la parola «confirm». Non un tasto:
# un [s/n] si risponde col dito prima che con la testa, e qui il costo di
# sbagliare non e' una costruzione da rifare, e' il disco di qualcuno.
#
# NON fa parte di `make all`, per la stessa ragione del CD e del disco: dentro
# c'e' un giro completo in QEMU, anzi due.
# =============================================================================
# ! DAL 10 OTTOBRE 2026 `make usb` NON FA PIU' IL DISCO INSTALLATO descritto
# qui sopra, ma il dischetto da 2,88 MB in RAM (vedi in cima al file, accanto
# a usb64): quella chiavetta-disco su una macchina vera non trova la radice.
# Il contenuto e' quello di dist/installa.img.
# ! DAL 14 OTTOBRE 2026 (l'utente: «ne crea una nuova che carica in
# ramdrive») `make usb` RIFA' dist/installa.img da se', ogni volta, invece di
# prendere quella che c'era. `make installa` riassembla Stage 2 e il kernel in
# build/ con RAMDISCO=1, e lo si dice: la costruzione successiva lo nota dal
# segno .ramdisco-N (STAGE2_RD_SEGNO) e li riassembla da sola.
.PHONY: usb
usb:
	@echo "=== make usb: rifaccio dist/installa.img (Stage 2 e kernel con RAMDISCO=1) ==="
	@$(COME_UTENTE) $(MAKE) --no-print-directory installa
	@$(COME_UTENTE) $(MAKE) --no-print-directory usb-caricatori
	@$(COME_UTENTE) env EXOS_ARCH=i386 $(TOOLS_DIR)/mkchiave.sh
	@if [ -n "$(DISPOSITIVO)" ]; then \
	    EXOS_USB_IMMAGINE=dist/exos-usb.img $(TOOLS_DIR)/mkusb.sh "$(DISPOSITIVO)"; \
	else \
	    echo "Per scriverla:  sudo make usb DISPOSITIVO=/dev/sdX"; \
	fi

# =============================================================================
# netinst — IL SISTEMA DA PUBBLICARE SU UN SERVER
#
#     make netinst      -> dist/netinst/
#
# Il quinto supporto, e l'unico che non e' un supporto: una directory da
# appoggiare su un server FTP o HTTP, che `netupdate` legge da dentro EX-OS per
# aggiornare il sistema e installare le applicazioni.
#
# ! DIPENDE DA iso-exos E NON RIFA' L'ELENCO. build/iso-exos E' il sistema
# intero, e sa gia' quali programmi, driver, librerie e font ci vanno. Un
# secondo elenco qui vorrebbe dire che il giorno in cui un programma nuovo
# entra nel primo e non nel secondo il CD ce l'ha e la rete no — e il difetto
# si vede sei mesi dopo, come «quel comando, sul disco installato dalla rete,
# non c'e'».
#
# ! dist/netinst/ E' IGNORATA DA GIT (vedi .gitignore): dentro c'e' il sistema
# intero, cioe' roba costruita, piu' gli strumenti se ci sono. E' un prodotto,
# non una sorgente.
#
# NON fa parte di `make all`: e' una pubblicazione, non una compilazione.
# =============================================================================
# ! GLI HEADER E GLI STUB DEGLI STRUMENTI SI RINFRESCANO A OGNI netinst
# (4 ottobre 2026). mknetinst.sh pubblica build/iso/exos com'e', e quello lo
# compone `make iso`: se nel frattempo e' cambiato exwin.h — il 3 ottobre e'
# cambiata TUTTA l'API — sul server finivano l'exide nuovo e gli header di
# prima, e `netupdate -check` portava su una macchina un exide che genera
# codice che il suo stesso compilatore non conosce («tipi mancanti»). I
# compilatori sono binari grossi e cambiano di rado: quelli restano di
# `make iso`. Questi sono sorgenti, e devono essere quelli del sistema che si
# pubblica. E' la stessa lista della regola del CD, qui sopra: chi ne cambia
# una cambi l'altra.
.PHONY: sdk-fresco
sdk-fresco: $(LIBC_DIN)
	@if [ -d $(ISO_ROOT)/exos/include ]; then \
	    cp -r lib/include/. $(ISO_ROOT)/exos/include/; \
	    cp $(EXWIN_HDR) $(EXWIN_SRC) $(EXWIN_PEZZI) $(EXDB_HDR) $(WIN_PROTO) $(ISO_ROOT)/exos/include/; \
	    cp $(EXTEMA_HDR) $(EXTEMA_SRC) $(ISO_ROOT)/exos/include/; \
	    for f in $(ESOS_STUB); do cp $$f $(ISO_ROOT)/exos/include/; done; \
	    cp lib/programma.ld $(ISO_ROOT)/exos/programma.ld; \
	    cp $(LIBC_DIN) $(LIBC_START) $(ISO_ROOT)/exos/; \
	    if [ -d $(ISO_ROOT)/exos/i386-exos/include ]; then \
	        cp -r lib/include/. $(ISO_ROOT)/exos/i386-exos/include/; \
	    fi; \
	    echo "[OK] header, stub e ponti degli strumenti rinfrescati in $(ISO_ROOT)/exos"; \
	else \
	    echo "     (nessun albero degli strumenti in $(ISO_ROOT): si pubblica il solo sistema)"; \
	fi

.PHONY: netinst
netinst: iso-exos sdk-fresco $(EXILLA_BIN) $(EXOFFICE_BIN)
	@chmod +x $(TOOLS_DIR)/mknetinst.sh
	@ARCH=$(ARCH) $(TOOLS_DIR)/mknetinst.sh

# netinst-src — I SORGENTI, ACCANTO AI DUE REPOSITORY DEI BINARI
#
#     make netinst-src  -> dist/netinst_src/   (netupdate -install:sourcecode)
#
# Un archivio solo per 32 e 64 bit, git archive dei file tracciati: quello che
# va su GitHub. Non compila niente e non dipende da niente. Vedi
# tools/mknetinstsrc.sh.
.PHONY: netinst-src
netinst-src:
	@chmod +x $(TOOLS_DIR)/mknetinstsrc.sh
	@$(TOOLS_DIR)/mknetinstsrc.sh

# =============================================================================
# netinst-img — IL FLOPPY DELLA RETE
#
#     make netinst-img      -> dist/netinst.img
#
# ! NON E' AVVIABILE, ED E' VOLUTO. Il floppy di avvio resta quello minimale,
# che e' pieno: su 1406 KB utili ne restano ventisei liberi, e i driver di rete
# piu' netupdate ne vogliono trecentosessanta. Farceli stare vorrebbe dire
# togliere qualcosa dal supporto che serve a INSTALLARE il sistema, per
# aggiungere roba che serve DOPO averlo installato.
#
# La strada e': si installa il sistema, si avvia, si monta questo floppy e si
# lancia /mnt/netinst.sh — che copia driver e programmi al loro posto e accende
# la rete. Da li' netupdate ha tutto quel che gli serve.
#
# ! QUESTA IMMAGINE SI COMMITTA, a differenza di dist/exos.iso: e' 1.4 MB, si
# distribuisce accanto al floppy di avvio, e chi la scarica da GitHub deve
# trovarci dentro esattamente i binari di quella versione.
# =============================================================================
NETINST_IMG := $(DIST_DIR)/netinst.img

.PHONY: netinst-img
netinst-img: iso-exos
	@chmod +x $(TOOLS_DIR)/mknetinstimg.sh
	@$(TOOLS_DIR)/mknetinstimg.sh

# =============================================================================
# ESECUZIONE E DEBUG
# =============================================================================

QEMU        := qemu-system-i386
QEMU_FLAGS  := -fda $(FLOPPY_IMG) \
               -m 32M \
               -boot a \
               -no-reboot \
               -no-shutdown \
               -rtc base=localtime

.PHONY: run
run: $(FLOPPY_IMG)
	@echo "=== Avvio QEMU ==="
	$(QEMU) $(QEMU_FLAGS)

.PHONY: run-serial
run-serial: $(FLOPPY_IMG)
	@echo "=== Avvio QEMU con output seriale ==="
	$(QEMU) $(QEMU_FLAGS) \
		-serial stdio \
		-display none

# Debug: GDB usa kernel.elf (con simboli), non kernel.bin
.PHONY: debug
debug: $(FLOPPY_IMG)
	@echo "=== Avvio QEMU in modalità DEBUG (GDB porta 1234) ==="
	@echo "In un altro terminale esegui:"
	@echo "  gdb $(KERNEL_ELF)"
	@echo "  (gdb) target remote :1234"
	@echo "  (gdb) break kernel_main"
	@echo "  (gdb) continue"
	@echo ""
	$(QEMU) $(QEMU_FLAGS) \
		-s \
		-S \
		-d int,cpu_reset \
		-D $(BUILD_DIR)/qemu.log

.PHONY: debug-vga
debug-vga: $(FLOPPY_IMG)
	$(QEMU) $(QEMU_FLAGS) \
		-s \
		-S \
		-monitor stdio

# =============================================================================
# VERIFICA E ANALISI
# =============================================================================

.PHONY: verify
verify: $(FLOPPY_IMG)
	@echo "=== Verifica Immagine Floppy ==="
	@# ! SI CONTROLLA CHE I DRIVER AGGIUNTIVI NON CI SIANO FINITI.
	@# La regola — sul floppy solo il sistema, i driver in piu' sul CD —
	@# fin qui era una convenzione, cioe' una cosa che si rispetta finche'
	@# ci si ricorda. Il modo di violarla e' aggiungere una voce a
	@# PROGRAMMI_FLOPPY per comodita' durante una prova e lasciarcela.
	@set -e; \
	trovati=""; \
	for d in $(DRIVER_SOLO_CD); do \
	    if mdir -i $(FLOPPY_IMG) ::/dev 2>/dev/null | \
	       grep -qi "^$$(echo $$d | cut -d. -f1) *drv"; then \
	        trovati="$$trovati $$d"; \
	    fi; \
	done; \
	if [ -n "$$trovati" ]; then \
	    echo "!! sul floppy ci sono driver che vanno solo sul CD:$$trovati"; \
	    echo "   vedi il commento su PROGRAMMI_FLOPPY nel Makefile"; \
	    exit 1; \
	fi; \
	echo "[OK] nessun driver da CD sul floppy"
	@# La versione dichiarata nei leggimi deve essere quella di version.h.
	@set -e; \
	for f in README.md README.it.md; do \
	    d=$$(sed -n 's/^\*\*Versione\?:\*\* //p' $$f | head -1); \
	    if [ "$$d" != "$(VERSIONE)" ]; then \
	        echo "!! $$f dichiara la versione '$$d', version.h dice '$(VERSIONE)'"; \
	        echo "   si sistema con:  make leggimi-versione"; \
	        exit 1; \
	    fi; \
	done; \
	echo "[OK] leggimi allineati alla versione $(VERSIONE)"
	@echo "Contenuto floppy:"
	@mdir -i $(FLOPPY_IMG) -/ ::
	@echo ""
	@echo "Boot sector (primi 16 byte):"
	@dd if=$(FLOPPY_IMG) bs=512 count=1 status=none | od -A x -t x1z | head -8
	@echo ""
	@echo "Firma boot sector (byte 510-511):"
	@dd if=$(FLOPPY_IMG) bs=1 skip=510 count=2 status=none | od -A n -t x1

# =============================================================================
# La versione nei due leggimi
#
# ! E' UN NUMERO COPIATO, e i numeri copiati invecchiano. EXOS_VERSION si
# incrementa a ogni modifica del kernel, e i leggimi non vengono
# ricompilati da niente: senza questa regola la riga "Versione:" resta
# quella del giorno in cui e' stata scritta, e un leggimi che dichiara una
# versione sbagliata e' peggio di uno che non la dichiara.
#
# `verify` lo CONTROLLA e fallisce dicendo cosa lanciare; `leggimi-versione`
# lo sistema. La stessa forma del controllo sui driver del floppy: la
# regola non si affida alla memoria di chi la deve rispettare.
# =============================================================================
VERSIONE := $(shell sed -n 's/^#define EXOS_VERSION *"\(.*\)".*/\1/p' kernel/include/version.h)

.PHONY: leggimi-versione
leggimi-versione:
	@# (dal 10 ottobre 2026 il leggimi principale, README.md, e' quello inglese;
	@# l'italiano e' README.it.md)
	@sed -i 's/^\*\*Version:\*\* .*/**Version:** $(VERSIONE)/'   README.md
	@sed -i 's/^\*\*Versione:\*\* .*/**Versione:** $(VERSIONE)/' README.it.md
	@echo "[OK] leggimi allineati alla versione $(VERSIONE)"

# =============================================================================
# ABI — il bersaglio e' allineato alla libc di adesso?
#
# I binari per i386-exos costruiti fuori da qui (cc1, as, ld, gmp, mpfr,
# mpc, libm, libstdc++, libcrypto) non hanno modo di accorgersi che un
# tipo della libc e' cambiato: si collegano lo stesso. Il come e il
# perche' — con il caso vero che e' costato due giorni — stanno in testa a
# tools/ricostruisci-bersaglio.sh.
# =============================================================================
.PHONY: abi
abi:
	@tools/ricostruisci-bersaglio.sh --verifica

.PHONY: disasm-stage1
disasm-stage1: $(STAGE1_BIN)
	@echo "=== Disassembly Stage 1 ==="
	ndisasm -b 16 -o 0x7C00 $(STAGE1_BIN)

.PHONY: disasm-kernel
disasm-kernel: $(KERNEL_ELF)
	@echo "=== Disassembly Kernel ==="
	$(OBJDUMP) -d -M intel $(KERNEL_ELF) | less

.PHONY: symbols
symbols: $(KERNEL_ELF)
	nm $(KERNEL_ELF) | sort

.PHONY: size
size: $(KERNEL_ELF) $(KERNEL_BIN) $(STAGE2_BIN)
	@echo "Dimensioni Stage 2:"
	@size $(STAGE2_BIN) || stat -c%s $(STAGE2_BIN)
	@echo "Dimensioni Kernel ELF:"
	@size $(KERNEL_ELF)
	@echo "Dimensioni Kernel flat binary:"
	@stat -c%s $(KERNEL_BIN)

# =============================================================================
# DIRECTORY E PULIZIA
# =============================================================================

.PHONY: dirs
dirs:
	@mkdir -p $(BUILD_DIR) \
	           $(BUILD_STAGE1) \
	           $(BUILD_STAGE2) \
	           $(BUILD_KERNEL)/arch/x86 \
	           $(BUILD_KERNEL)/mm \
	           $(BUILD_KERNEL)/sched \
	           $(BUILD_KERNEL)/fs \
	           $(BUILD_KERNEL)/loader \
	           $(BUILD_KERNEL)/syscall \
	           $(BUILD_DRIVERS) \
	           $(BUILD_DRIVERS_CD) \
	           $(BUILD_BIN) \
	           $(BUILD_BIN_CD) \
	           $(BUILD_OBJ) \
	           $(BUILD_LIB) \
	           $(DIST_DIR)

.PHONY: clean
clean:
	@echo "[..] Pulizia file compilati..."
	@rm -rf $(BUILD_DIR)
	@echo "[OK] Build directory rimossa"

.PHONY: distclean
distclean: clean
	@echo "[..] Pulizia completa..."
	@rm -rf $(DIST_DIR)
	@echo "[OK] Dist directory rimossa"
	@# ! $(DISCHI_DIR) NON SI TOCCA, ED E' IL PUNTO DI QUESTA SEPARAZIONE.
	@# In dist/ ci sono solo cose che si rifanno da sole: il floppy e i due
	@# CD. Un disco rigido e' uno stato che si e' costruito una volta e che
	@# nessuno si aspetta di perdere lanciando una pulizia.
	@if [ -d $(DISCHI_DIR) ]; then \
	    echo "     $(DISCHI_DIR)/ resta: i dischi non si distribuiscono"; \
	fi

# =============================================================================
# CONFIGURAZIONE KERNEL
# =============================================================================

$(KERNEL_DIR)/../boot/kernel.cfg:
	@echo "[..] Creo kernel.cfg di default..."
	@mkdir -p boot
	@printf "# EX-OS Kernel Configuration\n" > boot/kernel.cfg
	@printf "# Copyright (C) 2025 Graziano Falcone\n\n" >> boot/kernel.cfg
	@printf "[kernel]\nloglevel=3\ntimer_hz=100\nverboseboot=0\n\n" >> boot/kernel.cfg
	@printf "[env]\nPATH=/bin:/dev\nHOME=/\nTERM=vga\n\n" >> boot/kernel.cfg
	@printf "[boot]\nshell=/bin/sh\nmodules=kbd\n\n" >> boot/kernel.cfg
	@printf "[modules]\nkbd=/dev/kbd.drv\n" >> boot/kernel.cfg

.PHONY: config
config: boot/kernel.cfg
	@echo "[OK] kernel.cfg creato in boot/"

# =============================================================================
# HELP
# =============================================================================

.PHONY: help
.PHONY: ambiente-stato
ambiente-stato:
	@bash tools/ambiente.sh

help:
	@echo ""
	@echo "EX-OS — Sistema Operativo x86 32-bit"
	@echo "====================================="
	@echo ""
	@echo "Target di build:"
	@echo "  make all          — Compila tutto e crea immagine floppy"
	@echo "  make stage1       — Solo Stage 1 (boot sector 512b)"
	@echo "  make stage2       — Solo Stage 2 (loader FAT12)"
	@echo "  make kernel       — Kernel ELF + flat binary"
	@echo "  make floppy       — Solo immagine floppy"
	@echo "  make ambiente-stato — Cosa serve per costruire, cosa manca e il comando che lo fa"
	@echo ""
	@echo "Supporti:"
	@echo "  make iso-tutte    — LE DUE ISO COMPLETE (exos.iso + exos-tools.iso)"
	@echo "  make floppy       — Immagine di avvio dist/floppy.img"
	@echo "                      (solo il sistema di base, vedi PROGRAMMI_FLOPPY)"
	@echo "  make iso-exos     — CD del sistema dist/exos.iso"
	@echo "                      (base + rete + driver: tutto bin/ e drivers/)"
	@echo "  make iso          — CD degli strumenti dist/exos-tools.iso"
	@echo "                      (gcc, g++, cpp, cc1, fbc, as, ld, OpenSSL)"
	@echo "  make 3papp        — Solo i binari delle app di terze parti"
	@echo "                      ($(EXOS_FUORI)/build/3papp/bin/, senza creare l'ISO)"
	@echo "  make iso-3papp    — CD autonomo dist/3papp.iso (app di terze parti)"
	@echo "                      (separato da exos.iso: rigenera solo questo"
	@echo "                      quando aggiorni 3p_app_source/)"
	@echo "  make verifica-programmi"
	@echo "                      — controlla che nessun sorgente resti fuori"
	@echo "  make hd           — Disco avviabile $(HD_IMG) (512 MB, ext2)"
	@echo "  make run-hd       — Avvia dal disco, SENZA floppy"
	@echo ""
	@echo "Supporti che si caricano TUTTI IN RAM (lettore su USB, o da togliere):"
	@echo "  make RAMDISCO=1 floppy"
	@echo "                    — Il floppy di avvio dist/floppy.img, ma con la radice"
	@echo "                      IN RAM: Stage 2 copia l'intero dischetto in memoria"
	@echo "                      e il kernel lavora da li'. Serve dove il lettore"
	@echo "                      e' USB (il BIOS lo legge, il kernel no). Vale per"
	@echo "                      ogni voce: 'make RAMDISCO=1 all', ecc."
	@echo "                      ! Sovrascrive dist/floppy.img: per tornare a quello"
	@echo "                      normale, 'make floppy' (RAMDISCO=0 e' il predefinito)"
	@echo "  make fixsys       — Dischetto di soccorso dist/fixsys.img (sempre in RAM)"
	@echo "  make sonda        — Dischetto che fa il referto dell'hardware,"
	@echo "                      dist/sonda.img (sempre in RAM)"
	@echo "  make sonda-cd     — Lo stesso su CD, dist/sonda.iso"
	@echo "  make support      — dist/support (+ support.iso): driver e programmi da"
	@echo "                      AGGIUNGERE a un sistema installato, da chiavetta o CD:"
	@echo "                      sul PC si lancia <supporto>/aggiungi"
	@echo "  make installa     — Dischetto che INSTALLA DALLA RETE, dist/installa.img:"
	@echo "                      attrezzi del disco, rete e netupdate, tutto in RAM."
	@echo "                      Per un PC senza lettore CD (va anche su chiavetta)"
	@echo ""
	@echo "Altri supporti e pubblicazione:"
	@echo "  make usb          — Chiavetta USB avviabile a 32 bit, dist/exos-usb.img:"
	@echo "                      un dischetto da 2,88 MB caricato tutto in RAM"
	@echo "                      (installazione minimale, rete, USB). Rifa' da se' make installa"
	@echo "  make usb64        — La stessa a 64 bit, dist/exos64-usb.img. Rifa' da se' make iso64"
	@echo "  sudo make usb DISPOSITIVO=/dev/sdX      (oppure usb64)"
	@echo "                    — La scrive sulla chiavetta (LA CANCELLA: chiede conferma)"
	@echo "  make iso64        — Il CD del sistema a 64 bit, dist/exos64.iso"
	@echo "  make netinst64    — Il repository a 64 bit per netupdate, dist/netinst_64"
	@echo "  make tools64      — Il CD degli strumenti a 64 bit, dist/exos64-tools.iso"
	@echo "                      (gcc, g++, binutils, make, nasm). Vuole il compilatore"
	@echo "                      incrociato: tools/gcc-exos/cross64.sh"
	@echo "  make floppy-verboso"
	@echo "                    — Floppy che mostra il log di avvio, dist/floppy-verboso.img"
	@echo "  make diagnostic   — Floppy di diagnosi dist/diagnostic.img"
	@echo "  make netinst      — L'albero per netupdate, dist/netinst (header freschi)"
	@echo "  make netinst-src  — I sorgenti per netupdate -install:sourcecode, dist/netinst_src"
	@echo "  make netinst-img  — Il floppy della rete dist/netinst.img (non avviabile)"
	@echo "  ./exagonx/repo-update.sh"
	@echo "                    — Costruisce, compone netinst, pubblica e verifica"
	@echo ""
	@echo "In che ordine (non esiste 'make installa64': a 64 bit basta iso64):"
	@echo "  chiavette:            make usb   /   make usb64"
	@echo "                        (ognuna RIFA' da se' tutto quello che serve - make"
	@echo "                        installa, make iso64 - e crea un'immagine nuova)"
	@echo "  LE DUE CHIAVETTE (usb, usb64) SONO UN DISCHETTO DA 2,88 MB CARICATO"
	@echo "  TUTTO IN RAM: dopo l'avvio non si legge piu' niente dall'USB."
	@echo "  64 bit, repository:   make iso-exos  ->  make tools64  ->  make netinst64"
	@echo "                        (netinst64 rifa' da se' iso64)"
	@echo "                        ->  ./exagonx/repo-update.sh -64"
	@echo "  poi, per scriverla:   sudo make usb64 DISPOSITIVO=/dev/sdX"
	@echo ""
	@echo "Test e debug:"
	@echo "  make run          — Avvia con QEMU"
	@echo "  make run-serial   — Avvia con output seriale su terminale"
	@echo "  make run-iso      — Avvia con il CD degli strumenti inserito"
	@echo "  make debug        — Avvia QEMU + GDB stub (porta 1234)"
	@echo "  make debug-vga    — Avvia QEMU + monitor interattivo"
	@echo ""
	@echo "Analisi:"
	@echo "  make iso-parti    — CD degli strumenti spezzato in pezzi da 20 MB"
	@echo "  make iso-unisci   — Ricompone il CD dai pezzi e ne verifica la sha256"
	@echo "  make verify       — Verifica struttura floppy"
	@echo "  make abi          — Il bersaglio e' allineato alla libc di adesso?"
	@echo "  make disasm-stage1— Disassembla boot sector"
	@echo "  make disasm-kernel— Disassembla kernel (usa kernel.elf)"
	@echo "  make symbols      — Mostra simboli kernel"
	@echo "  make size         — Mostra dimensioni sezioni"
	@echo ""
	@echo "Pulizia:"
	@echo "  make clean        — Rimuove file compilati"
	@echo "  make distclean    — Rimuove tutto incluso floppy.img"
	@echo ""
	@echo "Toolchain:"
	@echo "  CC  = $(CC)"
	@echo "  LD  = $(LD)"
	@echo "  AS  = $(AS)"
	@echo ""
	@echo "Bug corretti rispetto alla versione originale:"
	@echo "  #1 kernel.bin ora è flat binary (objcopy da kernel.elf)"
	@echo "  #2 FAT a 0xA000, root dir a 0x7E00 (no overlap)"
	@echo "  #3 BOOTINFO_ADDR=0xC000 (non coincide con DISK_BUFFER=0xB000)"
	@echo "  #4 Unreal Mode abilitato prima del caricamento kernel"
	@echo "  #5 jump_to_kernel in ASM puro (no .code32 in binario 16-bit)"
	@echo "  #6 lib/libc.ld aggiunto"
	@echo ""


# =============================================================================
# I PROGRAMMI DI TERZI — 3p_app_source/ e il CD "3PAPP"
#
# ! I SORGENTI NON SONO NEL REPOSITORY, E LE REGOLE SI'. Sotto 3p_app_source/
# stanno sorgenti di terzi con le LORO licenze, esclusi da .gitignore: il primo
# e' Wolfenstein 3D, la cui licenza (id Software, "Limited Use", 1995) permette
# di USARE le sue routine per scriverci software proprio ma NON di duplicarne
# il sorgente. Anche lo strato di porting, che da quelle routine deriva, sta
# fuori dal repository — in 3p_app_source/<app>/exos/ — e qui dentro c'e' solo
# l'IMPALCATURA, che quei file li nomina senza contenerli.
#
# ! CHI CLONA IL REPOSITORY NON HA NIENTE DI TUTTO QUESTO, ed e' il caso
# normale, non l'errore. Per questo l'elenco delle applicazioni si scopre con
# un wildcard invece di essere scritto qui: dove la directory non c'e',
# l'elenco e' vuoto e nessuna regola nomina file inesistenti.
#
# ! IL CD E' SEPARATO DA dist/exos.iso APPOSTA. Roba di altri e roba nostra su
# due dischi diversi: quello di EX-OS si pubblica, questo no.
#
# --- COME SI AGGIUNGE UNA SECONDA APPLICAZIONE -------------------------------
#
# Non si tocca questo file. Si mette 3p_app_source/<nome>/exos/regole.mk, che
# dichiara i propri sorgenti e chiama il modello qui sotto:
#
#     SORGENTI_<nome> := uno.c due.c tre.c      # dentro exos/, solo i nomi
#     CFLAGS_<nome>   := -I drivers/kbd         # facoltativo
#     DATI_<nome>     := ../DATI                # facoltativo: copiati sul CD
#     $(eval $(call REGOLE_APP_TERZI,<nome>))
#
# Serve anche exos/<nome>.ld — lo script di collegamento — e, se
# l'applicazione ha file generati (tabelle, palette), le sue regole se li
# scrive da se' dentro regole.mk: e' roba sua, e qui non se ne sa niente.
# =============================================================================
TERZI_DIR := 3p_app_source
P3_ROOT   := $(BUILD_DIR)/3papp
P3_IMG    := $(DIST_DIR)/3papp.iso

# Chi c'e'. Vuoto se la directory non esiste, ed e' il caso di chi clona.
TERZI_REGOLE := $(wildcard $(TERZI_DIR)/*/exos/regole.mk)
TERZI_APP    := $(patsubst $(TERZI_DIR)/%/exos/regole.mk,%,$(TERZI_REGOLE))

# Riempiti dal modello, una voce per applicazione.
TERZI_BINARI :=

# -----------------------------------------------------------------------------
# Il modello: da un nome, le regole per compilare e collegare
#
# ! I $$ SONO OBBLIGATORI E NON SONO RUMORE. Questo testo viene espanso DUE
# volte — una da $(call), una da $(eval) — e cio' che deve sopravvivere alla
# prima passata va protetto. Un $ solo dove ne servono due da' una regola che
# si costruisce con le variabili dell'ULTIMA applicazione dichiarata invece
# che con le proprie: con una sola applicazione funziona benissimo, e comincia
# a sbagliare il giorno che se ne aggiunge la seconda.
# -----------------------------------------------------------------------------
define REGOLE_APP_TERZI

DIR_$(1) := $$(TERZI_DIR)/$(1)/exos
BIN_$(1) := $$(P3_ROOT)/bin/$(1)
OBJ_$(1) := $$(patsubst %.c,$$(BUILD_OBJ)/$(1)_%.o,$$(SORGENTI_$(1)))

$$(BUILD_OBJ)/$(1)_%.o: $$(DIR_$(1))/%.c $$(GENERATI_$(1))
	@mkdir -p $$(BUILD_OBJ)
	$$(CC) $$(CFLAGS_USER) -DEXOS -I lib/include $$(CFLAGS_$(1)) \
	    -I $$(DIR_$(1)) -c $$< -o $$@

$$(BIN_$(1)): $$(OBJ_$(1)) $$(DIR_$(1))/$(1).ld $$(LIBC_HDR) $(LIBC_DIN) \
 $$(LIBC_START) $$(SEGNO_FLAG)
	@echo "=== Compilazione $(1) (da $$(TERZI_DIR)) ==="
	@mkdir -p $$(dir $$@) $$(BUILD_OBJ)
	$$(CC) -m32 -c $$(LIBC_START) -o $$(BUILD_OBJ)/$(1)_start.o
	$$(LD) -m $$(CROSS_LD_EMU) -nostdlib --gc-sections $$(LD_DIN) \
	    $$(BUILD_OBJ)/$(1)_start.o $$(OBJ_$(1)) $$(LIBC_DIN) -o $$@
	@echo "[OK] $(1) compilato: $$@"

.PHONY: $(1)
$(1): dirs $$(BIN_$(1))

TERZI_BINARI += $$(BIN_$(1))

endef

# ! L'INCLUSIONE STA DOPO IL MODELLO, e non e' questione di stile: i frammenti
# chiamano $(call REGOLE_APP_TERZI,...) mentre vengono letti, e make espande
# una `define` solo se l'ha gia' incontrata. Messa sotto, ogni frammento
# chiamerebbe una macro vuota e non nascerebbe nessuna regola — senza un
# errore, perche' per make chiamare una macro vuota e' legittimo.
#
# ! -include E NON include: senza la directory dei terzi la lista e' vuota, e
# `include` di una lista vuota va bene, ma il trattino tiene buono anche il
# caso di un frammento illeggibile.
-include $(TERZI_REGOLE)

# ! DOPO L'INCLUSIONE, perche' prima DATI_<app> non esiste ancora. Ogni voce e'
# "<app>:<percorso>", cosi' la ricetta sa a quale directory del CD destinare
# ogni file senza doverlo indovinare dal nome.
TERZI_DATI := $(foreach a,$(TERZI_APP),\
                $(foreach f,$(DATI_$(a)),$(a):$(TERZI_DIR)/$(a)/exos/$(f)))

# =============================================================================
# Il CD "3PAPP"
#
# ! CI VANNO ANCHE I DATI DELLE APPLICAZIONI, e va detto invece di lasciarlo
# scoprire a chi masterizza. Un CD col solo eseguibile non sarebbe un CD:
# wolf3d senza VSWAP.WL6 si ferma alla prima riga. Quei file sono della
# versione REGISTRATA, che non e' ridistribuibile: questo disco e' una copia
# personale di chi possiede il gioco, e non si pubblica.
#
# ! IL leggimi.txt SI COMPONE DAI PEZZI DELLE APPLICAZIONI, non e' scritto
# qui: ognuna lascia il proprio exos/leggimi-cd.txt e questa regola li mette
# in fila. Un elenco scritto a mano qui invecchierebbe alla prima
# applicazione aggiunta, e il modo in cui invecchia e' silenzioso — il CD
# resta giusto e il foglio che lo descrive no.
# =============================================================================
.PHONY: iso-3papp 3papp
3papp: $(TERZI_BINARI)

iso-3papp:
	@if [ -z "$(strip $(TERZI_APP))" ]; then \
	    echo "[ERRORE] nessuna applicazione in $(TERZI_DIR)/."; \
	    echo "         Ne serve almeno una, con il suo exos/regole.mk:"; \
	    echo "         sono sorgenti di terzi, esclusi dal repository apposta,"; \
	    echo "         e chi clona EX-OS non li ha."; \
	    exit 1; \
	fi
	@echo "=== CD 3PAPP: $(words $(TERZI_APP)) applicazioni ($(TERZI_APP)) ==="
	@$(MAKE) --no-print-directory 3papp
	@# ! LE DIRECTORY DEI DATI SI SVUOTANO PRIMA, e non e' pulizia per
	@# ordine. cp aggiunge e sovrascrive, non toglie: un file che l'elenco
	@# DATI_<app> non nomina piu' resterebbe sul CD per sempre, e il disco
	@# continuerebbe a portarsi dietro roba che nessuno gli ha piu' chiesto
	@# senza che niente lo dica. E' lo stesso guasto silenzioso per cui il CD
	@# degli strumenti si ricostruisce dall'albero intero e non da una lista.
	@#
	@# ! SOLO I DATI, NON bin/. Gli eseguibili si COLLEGANO li' dentro:
	@# cancellarli qui vorrebbe dire un CD senza programmi, perche' make li ha
	@# gia' considerati aggiornati e non li rifarebbe.
	@#
	@# ! SI TOLGONO TUTTE LE DIRECTORY TRANNE bin/, non solo quelle delle
	@# applicazioni che ci sono ADESSO. La differenza si vede solo quando
	@# un'applicazione viene TOLTA da 3p_app_source: cancellare per nome
	@# lascerebbe a bordo i dati di quella sparita, perche' il suo nome non e'
	@# piu' in nessun elenco da cui dedurlo. Si cancella per ESCLUSIONE, che
	@# e' l'unica forma che copre anche cio' di cui non si sa piu' niente.
	@for d in $(P3_ROOT)/*/; do \
	    [ -d "$$d" ] || continue; \
	    [ "`basename $$d`" = bin ] || rm -rf "$$d"; \
	done
	@mkdir -p $(P3_ROOT)/bin $(DIST_DIR)
	@# ! E GLI ESEGUIBILI ORFANI SI TOLGONO, uno per uno. bin/ non si puo'
	@# svuotare — i binari si collegano li' dentro e make non li rifarebbe —
	@# ma un'applicazione TOLTA da 3p_app_source lascerebbe il suo eseguibile
	@# a bordo per sempre. Toglierla e ritrovarsela ancora sul disco e' un
	@# guasto che non somiglia a un guasto: il CD funziona, porta solo una
	@# cosa in piu' di quel che si e' chiesto.
	@set -e; attesi=" $(notdir $(TERZI_BINARI)) "; \
	for f in $(P3_ROOT)/bin/*; do \
	    [ -e "$$f" ] || continue; \
	    case "$$attesi" in \
	        *" `basename $$f` "*) ;; \
	        *) echo "     tolgo bin/`basename $$f`: nessuna applicazione lo dichiara piu'"; \
	           rm -f "$$f";; \
	    esac; \
	done
	@# I dati di ciascuna applicazione, sotto una directory col suo nome.
	@#
	@# ! L'ELENCO LO DA' make, NON UN sed SUL FRAMMENTO. I regole.mk sono
	@# INCLUSI, quindi DATI_<app> e' gia' una variabile qui dentro: rileggere
	@# il file con sed vorrebbe dire una seconda grammatica, piu' povera di
	@# quella di make, che sbaglia in silenzio alla prima riga spezzata con la
	@# barra o alla prima variabile usata dentro il valore.
	@set -e; for v in $(TERZI_DATI); do \
	    a=$${v%%:*}; f=$${v#*:}; \
	    mkdir -p $(P3_ROOT)/$$a; \
	    if [ -f "$$f" ]; then cp "$$f" $(P3_ROOT)/$$a/; \
	    else \
	        echo "[AVVISO] $$a: manca $$f"; \
	        echo "         il CD avra' il programma senza quel dato, e il"; \
	        echo "         programma si fermera' dicendo che non lo trova."; \
	    fi; \
	done
	@for a in $(TERZI_APP); do \
	    n=$$(ls $(P3_ROOT)/$$a 2>/dev/null | wc -l); \
	    [ "$$n" -gt 0 ] && echo "     $$a: $$n file di dati"; \
	done; true
	@# Il foglio del disco: intestazione piu' il pezzo di ogni applicazione.
	@printf '%s\n\n' 'CD 3PAPP — programmi costruiti dai sorgenti di terzi.' \
	    > $(P3_ROOT)/leggimi.txt
	@set -e; for a in $(TERZI_APP); do \
	    f="$(TERZI_DIR)/$$a/exos/leggimi-cd.txt"; \
	    if [ -f "$$f" ]; then cat "$$f" >> $(P3_ROOT)/leggimi.txt; \
	    else echo "$$a — bin/$$a" >> $(P3_ROOT)/leggimi.txt; fi; \
	    echo "" >> $(P3_ROOT)/leggimi.txt; \
	done
	@printf '%s\n' \
	    'I dati sono di chi possiede i programmi originali: questo disco' \
	    'non si ridistribuisce.' >> $(P3_ROOT)/leggimi.txt
	@python3 $(ISO_MKISO) $(P3_IMG) --da $(P3_ROOT) --etichetta "3PAPP"
	@echo "[OK] CD dei programmi di terzi: $(P3_IMG)"
