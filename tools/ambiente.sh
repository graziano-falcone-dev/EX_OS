#!/bin/bash
# the build's trees are in <home of the user>/ex_os (tools/fuori.sh)
[ -n "${EXOS_FUORI:-}" ] || { EXOS_FUORI=$(getent passwd "${SUDO_USER:-$(id -un)}" | cut -d: -f6); EXOS_FUORI="${EXOS_FUORI:-$HOME}/ex_os"; }; export EXOS_FUORI
# =============================================================================
# tools/ambiente.sh — what the build needs, what is missing, and how to get it
#
#     tools/ambiente.sh                  every part, in the order it is built
#     tools/ambiente.sh -per BERSAGLIO   only the parts BERSAGLIO uses (the
#                                        Makefile calls it at the start of
#                                        the big targets)
#
# BERSAGLIO: all iso iso-exos iso64 utente64 kernel64 tools64 netinst
#            netinst64 usb usb64 (the Makefile targets), prove (the
#            tools/prova_*.sh scripts in QEMU), toolchain (rebuilding the
#            compilers from the sources, tools/ricostruisci-bersaglio.sh)
#
# ! ONE LIST, IN ONE PLACE (25 October 2026, the user: «make sure the Makefile
# warns about every missing part, suggesting which command or script to run
# to fix it»). Every part has: what it is, how to tell it is there, which
# targets use it, whether they CANNOT do without it (obbl) or build a smaller
# result without it (fac), and the command that makes it. A missing obbl part
# stops the target before it starts (exit 1); a missing fac part is a warning
# and the target goes on, as the Makefile always did — but now it says what
# is left out and how to get it, instead of skipping in silence.
#
# ! THE COMMAND IS THE ONE TO RUN, not a hint: copy it and it works from the
# project root. Where no script exists yet (the base i386-exos compiler is
# configured by hand), the remedy names the file with the steps.
#
# ! A NEW PART GOES HERE, not in the recipe that uses it: one `voce` line.
# =============================================================================
cd "$(dirname "$0")/.." || exit 1

# Where the toolchains live: cross_build/ if it is there, else the old place
# in the home (the same choice as `dentro` in the Makefile).
# Neither there (a new machine): cross_build/, where tools/gcc-exos/cross32.sh
# builds it when -chiedi runs it - so the test after the build looks there.
dentro() { if [ -d "${EXOS_FUORI}/cross_build/$1" ] || [ ! -d "$HOME/$1" ]; then echo "${EXOS_FUORI}/cross_build/$1"; else echo "$HOME/$1"; fi; }
C32=$(dentro exos-cross)
C64=${EXOS_FUORI}/cross_build/exos-cross64
N32=$(dentro exos-native)
N64=${EXOS_FUORI}/cross_build/exos-native64

PER=""; CHIEDI=""
case "${1:-}" in
    "") ;;
    -per) PER="${2:-}"; [ -n "$PER" ] || { echo "uso: $0 [-per BERSAGLIO | -chiedi BERSAGLIO]" >&2; exit 2; } ;;
    -chiedi) PER="${2:-}"; CHIEDI=1; [ -n "$PER" ] || { echo "uso: $0 -chiedi BERSAGLIO" >&2; exit 2; } ;;
    -h|--help|-aiuto) sed -n '3,22p' "$0" | sed 's/^# \?//'; exit 0 ;;
    *) echo "uso: $0 [-per BERSAGLIO | -chiedi BERSAGLIO]" >&2; exit 2 ;;
esac

# ! -chiedi: MAKE DOES WHAT IT CAN BY ITSELF (21 December 2026, the user: «a
# me serve che quando viene eseguito make questo se non trova un componente
# lo dichiara se e' installabile o lo clona se e' un sorgente cosi che possa
# costruire tutti gli strumenti per la creazione definitiva»; then «make deve
# fare tutto in autonomia e dire all'utente come risolvere delle mancanze
# tipo software mancanti»; answers: every target, build too, asking first,
# the toolchain's sources from the network). Before -per, the Makefile calls
# -chiedi for each target on its command line (make alone is make all):
#   1. the toolchain's sources, tools/prendi-sorgenti.sh -chiedi (GCC,
#      binutils, GMP, MPFR, MPC, openlibm, GNU make, NASM, at the versions
#      EX-OS's changes are for)
#   2. what is missing for the target and is made by one of our scripts: the
#      list, one question (s all, u one by one, N none), then each in the
#      order of this file, tested again before it runs (one build often
#      brings the next part with it: cross32.sh makes libgcc and libm too)
#   3. the host's programs: make cannot install them (they want sudo): one
#      line with the packages to install
# COSTRUISCI_SI=1 answers yes in advance, COSTRUISCI_NO=1 does not ask;
# without a terminal nothing is built. It always ends with 0: then -per says
# what is still missing, and stops the target if it cannot do without it.

# --- the tests -----------------------------------------------------------------
c()      { command -v "$1" > /dev/null 2>&1; }
gcc_m()  { echo 'int x;' | gcc "$1" -x c -c -o /dev/null - > /dev/null 2>&1; }
libgcc() { ls "$1"/lib/gcc/"$2"/*/libgcc.a > /dev/null 2>&1; }

MANCA_OBBL=0; MANCA_FAC=0; GRUPPO=""
AUTO_COSA=(); AUTO_CMD=(); AUTO_PROVA=(); APT=""

# the remedy, if it is a command of ours make can run by itself: what comes
# before the "   (" of the explanation, starting with tools/ (bash, sh,
# python3 or VAR=value in front); never sudo, never two commands
automatico() {
    local r="${1%%   (*}"
    case "$r" in *sudo*|*"&&"*|*", "*|*" poi "*|*";"*) return 1 ;; esac
    # the sources and the clones ask their own question (step 1, Makefile)
    case "$r" in *prendi-sorgenti.sh*|*ripara-cloni.sh*) return 1 ;; esac
    [[ "$r" =~ ^(((bash|sh|python3)\ |[A-Za-z0-9_]+=[^\ ]+\ )*)(tools/[^\ ]+)(.*)$ ]] || return 1
    local prima="${BASH_REMATCH[1]}" script="${BASH_REMATCH[4]}" dopo="${BASH_REMATCH[5]}"
    # a script without its x bit in git (mode 644) runs through its #! line
    if [[ ! "$prima" =~ (bash|sh|python3)\ $ ]] && [ ! -x "$script" ]; then
        case "$(head -1 "$script" 2>/dev/null)" in
            *python3*) prima="${prima}python3 " ;;
            "#!/bin/sh"*) prima="${prima}sh " ;;
            *) prima="${prima}bash " ;;
        esac
    fi
    printf '%s%s%s\n' "$prima" "$script" "$dopo"
}

# voce GRUPPO TIPO "BERSAGLI" "WHAT" "TEST" "REMEDY"
voce() {
    local gruppo="$1" tipo="$2" bers="$3" cosa="$4" prova="$5" rimedio="$6"
    if [ -n "$PER" ]; then
        case " $bers " in *" $PER "*) ;; *) return ;; esac
        eval "$prova" && return
        if [ -n "$CHIEDI" ]; then
            local a
            if a=$(automatico "$rimedio"); then
                AUTO_COSA+=("$cosa"); AUTO_CMD+=("$a"); AUTO_PROVA+=("$prova")
            elif [[ "$rimedio" =~ sudo\ apt\ install\ ([^\)]*) ]]; then
                # only the words that are package names, not the explanation
                for a in ${BASH_REMATCH[1]}; do
                    [[ "$a" =~ ^[a-z0-9][a-z0-9.+-]+$ ]] && APT="$APT $a"
                done
            fi
            return
        fi
        if [ "$tipo" = obbl ]; then
            MANCA_OBBL=$((MANCA_OBBL + 1))
            echo "! MANCA (serve a 'make $PER'): $cosa"
        else
            MANCA_FAC=$((MANCA_FAC + 1))
            echo "! manca (senza, 'make $PER' fa di meno): $cosa"
        fi
        echo "    rimedio: $rimedio"
        return
    fi
    [ "$gruppo" != "$GRUPPO" ] && { GRUPPO="$gruppo"; echo; echo "== $gruppo"; }
    if eval "$prova"; then
        printf '  ok     %s\n' "$cosa"
    else
        [ "$tipo" = obbl ] && MANCA_OBBL=$((MANCA_OBBL + 1)) || MANCA_FAC=$((MANCA_FAC + 1))
        printf '  MANCA  %s   [%s: %s]\n' "$cosa" "$tipo" "$bers"
        printf '         rimedio: %s\n' "$rimedio"
    fi
}

# step 1 of -chiedi: the sources first, the tests below see what came
if [ -n "$CHIEDI" ]; then
    bash tools/prendi-sorgenti.sh -chiedi >&2
fi

# --- 1. the host -----------------------------------------------------------------
H="strumenti della macchina (Linux)"
voce "$H" obbl "all iso iso-exos usb netinst prove" "gcc che compila a 32 bit (-m32)" \
    "gcc_m -m32" "sudo apt install gcc gcc-multilib"
voce "$H" obbl "utente64 kernel64 iso64 usb64 netinst64 tools64" "gcc che compila a 64 bit (-m64)" \
    "gcc_m -m64" "sudo apt install gcc"
voce "$H" obbl "all iso iso-exos iso64 kernel64 usb usb64 netinst netinst64" "nasm" \
    "c nasm" "sudo apt install nasm"
voce "$H" obbl "all iso iso-exos iso64 utente64 kernel64 tools64 usb usb64 netinst netinst64 prove toolchain" "python3" \
    "c python3" "sudo apt install python3"
voce "$H" obbl "all iso iso-exos iso64 utente64 kernel64 usb usb64 netinst netinst64" "binutils (ld, objcopy)" \
    "c ld && c objcopy" "sudo apt install binutils"
voce "$H" obbl "all iso iso-exos iso64 usb usb64 netinst netinst64" "mtools (mcopy, mformat: dischetti e chiavette)" \
    "c mcopy && c mformat" "sudo apt install mtools"
voce "$H" fac "prove" "qemu a 32 bit (le prove)" \
    "c qemu-system-i386" "sudo apt install qemu-system-x86"
voce "$H" fac "prove" "qemu a 64 bit (le prove)" \
    "c qemu-system-x86_64" "sudo apt install qemu-system-x86"
voce "$H" obbl "toolchain" "flex, bison, gperf, makeinfo, m4 (per costruire GCC e binutils)" \
    "c flex && c bison && c gperf && c makeinfo && c m4" \
    "./shell.sh   (o a mano: sudo apt install flex bison gperf texinfo m4)"
voce "$H" obbl "toolchain" "GMP, MPFR e MPC della macchina (per costruire GCC)" \
    "[ -f /usr/include/gmp.h ] || ls /usr/include/*/gmp.h > /dev/null 2>&1" \
    "./shell.sh   (o a mano: sudo apt install libgmp-dev libmpfr-dev libmpc-dev)"
voce "$H" fac "toolchain" "cmake (libgit2, MariaDB)" \
    "c cmake" "sudo apt install cmake"
# what tools/prendi-sorgenti.sh and tools/ripara-cloni.sh fetch the sources with
TUTTI="all iso iso-exos iso64 utente64 kernel64 tools64 netinst netinst64 usb usb64 toolchain"
voce "$H" fac "$TUTTI" "git (i sorgenti di terzi e di GCC si clonano)" \
    "c git" "sudo apt install git"
voce "$H" fac "$TUTTI" "curl (gli archivi dei sorgenti si scaricano)" \
    "c curl" "sudo apt install curl"
voce "$H" fac "$TUTTI" "xz (gli archivi .tar.xz di binutils, GMP, MPFR)" \
    "c xz" "sudo apt install xz-utils"
voce "$H" fac "iso tools64 toolchain" "autoconf e automake (il configure di NASM preso da git: autogen.sh)" \
    "c autoconf && c automake" "sudo apt install autoconf automake"

# --- 2. third-party sources (in the project and in cross_build) -------------------
S="sorgenti di terzi (make li prende dalla rete: tools/prendi-sorgenti.sh, tools/ripara-cloni.sh)"
voce "$S" obbl "toolchain" "albero di GCC (gcc/)" \
    "[ -f gcc/gcc/config.gcc ]" \
    "bash tools/prendi-sorgenti.sh gcc   (make lo chiede da solo: GCC al commit per cui sono scritte le modifiche di EX-OS, tools/sorgenti-base.txt)"
voce "$S" obbl "toolchain" "bersaglio exos dentro l'albero di GCC" \
    "grep -q 'i\[34567\]86-\*-exos\*' gcc/gcc/config.gcc 2>/dev/null" \
    "bash tools/prendi-sorgenti.sh gcc   (rimette le modifiche di EX-OS; a mano: python3 tools/gcc-exos/applica.py gcc)"
voce "$S" obbl "toolchain" "sorgenti di binutils 2.44 ($N32/binutils-2.44)" \
    "[ -f $N32/binutils-2.44/configure ]" \
    "bash tools/prendi-sorgenti.sh binutils   (make lo chiede da solo: l'archivio ufficiale, SHA-256 controllato, con le modifiche di EX-OS)"
voce "$S" fac "toolchain" "sorgenti di GMP, MPFR, MPC ($N32)" \
    "ls -d $N32/gmp-* $N32/mpfr-* $N32/mpc-* > /dev/null 2>&1" \
    "bash tools/prendi-sorgenti.sh gmp mpfr mpc   (make lo chiede da solo)"
voce "$S" fac "toolchain" "sorgenti di openlibm ($N32/openlibm-*)" \
    "ls -d $N32/openlibm-*/ > /dev/null 2>&1" \
    "bash tools/prendi-sorgenti.sh openlibm   (make lo chiede da solo)"
voce "$S" fac "iso tools64 toolchain" "sorgenti di GNU make 4.2 (make/: il make che gira in EX-OS)" \
    "[ -f make/job.c ]" \
    "bash tools/prendi-sorgenti.sh make   (make lo chiede da solo)"
voce "$S" fac "iso tools64 toolchain" "sorgenti di NASM (nasm/: il nasm che gira in EX-OS)" \
    "[ -f nasm/asm/nasm.c ]" \
    "bash tools/prendi-sorgenti.sh nasm   (make lo chiede da solo)"
voce "$S" obbl "all iso iso-exos iso64 utente64 netinst netinst64" "albero di QuickJS (quickjs/)" \
    "[ -f quickjs/quickjs.c ]" \
    "make quickjs-prendi   (scarica quickjs-ng dal repository ufficiale, chiedendo conferma)"
voce "$S" obbl "all iso iso-exos iso64 utente64 netinst netinst64" "QuickJS adattato a EX-OS" \
    "grep -q __EXOS__ quickjs/cutils.h 2>/dev/null" \
    "make quickjs-prendi   (oppure: python3 tools/quickjs-exos/applica.py quickjs)"
# the git clones at the root (tools/cloni.txt): from a bare clone of EX-OS
# they are fetched again, after MEGA their links, modes and .git come back
voce "$S" fac "all iso iso-exos iso64 utente64 kernel64 tools64 netinst netinst64 usb usb64" "cloni git dei sorgenti di terzi (mesa, php-src, httpd... in tools/cloni.txt)" \
    "bash tools/ripara-cloni.sh -n > /dev/null 2>&1" \
    "bash tools/ripara-cloni.sh   (make lo chiede da solo)"
voce "$S" fac "iso iso64 toolchain" "clone di OpenSSL (openssl/)" \
    "[ -f openssl/Configure ]" "bash tools/ripara-cloni.sh openssl   (make iso e make iso64 lo chiedono; poi lo costruiscono se mancano le librerie)"
voce "$S" fac "iso toolchain" "albero di FreeBASIC 1.10.1" \
    "grep -qs FB_COMPTARGET_EXOS freebasic/FreeBASIC-1.10.1-source-bootstrap/src/compiler/fbc.bas FreeBASIC-1.10.1-source-bootstrap/src/compiler/fbc.bas" \
    "bash tools/freebasic-exos/prendi.sh   (make iso lo chiede da solo: scarica il pacchetto ufficiale e ne controlla lo SHA-256)"

# --- 3. the 32-bit toolchain and what is built with it ----------------------------
T="toolchain i386-exos (32 bit)"
voce "$T" obbl "all iso iso-exos netinst" "compilatore incrociato i386-exos ($C32)" \
    "[ -x $C32/bin/i386-exos-gcc ]" \
    "TC32=${EXOS_FUORI}/cross_build/exos-cross tools/gcc-exos/cross32.sh   (circa 40 minuti: binutils, GCC, libgcc, libm, libstdc++; dai sorgenti di tools/sorgenti-base.txt)"
voce "$T" obbl "all iso iso-exos netinst" "libgcc di i386-exos" \
    "libgcc $C32 i386-exos" "tools/ricostruisci-bersaglio.sh libgcc"
voce "$T" obbl "all iso iso-exos netinst" "openlibm per i386-exos (libm.a)" \
    "[ -f $C32/i386-exos/lib/libm.a ]" "tools/ricostruisci-bersaglio.sh libm"
voce "$T" fac "iso" "libstdc++ per i386-exos" \
    "[ -f $C32/i386-exos/lib/libstdc++.a ]" "tools/ricostruisci-bersaglio.sh libgcc"
voce "$T" fac "iso" "GMP, MPFR, MPC per i386-exos (nel sysroot)" \
    "[ -f $C32/i386-exos/lib/libmpc.a ]" "tools/ricostruisci-bersaglio.sh gcclibs"
voce "$T" fac "iso" "binutils nativi per EX-OS ($N32/build-nativi)" \
    "[ -x $N32/build-nativi/gas/as-new ]" "tools/ricostruisci-bersaglio.sh binutils"
voce "$T" fac "iso" "GCC nativo per EX-OS (cc1, canadian cross)" \
    "[ -x $(dentro gcc-build-cpp)/gcc/cc1 ] || [ -x $(dentro gcc-build-rel)/gcc/cc1 ]" \
    "tools/ricostruisci-bersaglio.sh cc1"
voce "$T" fac "iso" "OpenSSL per i386-exos" \
    "[ -f $(dentro openssl-build-exos)/libcrypto.a ]" "tools/openssl-exos/costruisci.sh 32"
voce "$T" fac "iso" "GNU make per EX-OS" \
    "[ -x $N32/build-make/make ]" "tools/make-exos/prepara-make.sh"
voce "$T" fac "iso" "NASM per EX-OS" \
    "[ -x $N32/build-nasm/nasm ]" "tools/nasm-exos/prepara-nasm.sh"
voce "$T" fac "iso" "FreeBASIC per EX-OS (fbc)" \
    "[ -x $(dentro fb-build-110)/fbc ]" "tools/freebasic-exos/prepara-fb110.sh 32"
voce "$T" fac "iso" "ncurses per i386-exos (libncurses.a, terminfo, tic)" \
    "[ -f ${EXOS_FUORI}/cross_build/ncurses-exos32/exos/lib/libncurses.a ]" "tools/ncurses-exos/costruisci.sh 32"
for l in zlib:libz bzip2:libbz2 xz:liblzma lz4:liblz4 zstd:libzstd pcre2:libpcre2-8 fmt:libfmt ogg:libogg vorbis:libvorbis opus:libopus flac:libFLAC libvpx:libvpx dav1d:libdav1d ffmpeg:libavcodec; do
    voce "$T" fac "iso" "${l%%:*} per i386-exos" \
        "[ -f ${EXOS_FUORI}/cross_build/${l%%:*}-exos32/exos/lib/${l#*:}.a ]" "tools/${l%%:*}-exos/costruisci.sh 32"
done
voce "$T" fac "iso" "VLC per i386-exos (bin/vlc)" \
    "[ -x ${EXOS_FUORI}/cross_build/vlc-exos32/exos/bin/vlc ]" "tools/vlc-exos/costruisci.sh 32"

# --- 4. the 64-bit toolchain ------------------------------------------------------
Q="toolchain x86_64-exos (64 bit)"
voce "$Q" obbl "tools64" "compilatore incrociato x86_64-exos ($C64)" \
    "[ -x $C64/bin/x86_64-exos-gcc ]" "tools/gcc-exos/cross64.sh   (piu' di un'ora)"
voce "$Q" fac "utente64 iso64 netinst64" "libgcc e libm di x86_64-exos (per quickjs.so)" \
    "libgcc $C64 x86_64-exos && [ -f $C64/x86_64-exos/lib/libm.a ]" "tools/gcc-exos/cross64.sh gcc libm"
voce "$Q" fac "tools64" "GCC, binutils, make e nasm nativi a 64 bit ($N64)" \
    "[ -d $N64/build-gcc ] && [ -x $N64/build-make/make ]" "tools/gcc-exos/cross64.sh gcclibs nbinutils ngcc nmake nnasm"
voce "$Q" fac "tools64" "OpenSSL per x86_64-exos" \
    "[ -f ${EXOS_FUORI}/cross_build/openssl-build-exos64/libssl.a ]" "tools/openssl-exos/costruisci.sh 64"
voce "$Q" fac "tools64" "libgit2 per x86_64-exos" \
    "[ -f ${EXOS_FUORI}/cross_build/libgit2-exos64/lib/libgit2.a ]" "tools/libgit2-exos/costruisci.sh"
voce "$Q" fac "tools64" "ncurses per x86_64-exos (libncurses.a, terminfo, tic)" \
    "[ -f ${EXOS_FUORI}/cross_build/ncurses-exos64/exos/lib/libncurses.a ]" "tools/ncurses-exos/costruisci.sh 64"
for l in zlib:libz bzip2:libbz2 xz:liblzma lz4:liblz4 zstd:libzstd pcre2:libpcre2-8 fmt:libfmt ogg:libogg vorbis:libvorbis opus:libopus flac:libFLAC libvpx:libvpx dav1d:libdav1d ffmpeg:libavcodec; do
    voce "$Q" fac "tools64" "${l%%:*} per x86_64-exos" \
        "[ -f ${EXOS_FUORI}/cross_build/${l%%:*}-exos64/exos/lib/${l#*:}.a ]" "tools/${l%%:*}-exos/costruisci.sh 64"
done
voce "$Q" fac "tools64" "VLC per x86_64-exos (bin/vlc)" \
    "[ -x ${EXOS_FUORI}/cross_build/vlc-exos64/exos/bin/vlc ]" "tools/vlc-exos/costruisci.sh 64"
voce "$Q" fac "tools64" "FreeBASIC per EX-OS a 64 bit" \
    "[ -x ${EXOS_FUORI}/cross_build/fb64/fb-build-exos64/fbc ]" "tools/freebasic-exos/prepara-fb64.sh"

# --- 4b. files git deleted that came back -------------------------------------------
# ! MEGA PUT BACK 33 FILES THE VOCE 105 HAD DELETED (22/11/2026): the lib/*_stub.c
# and *_esporta.c went into libexos.a next to the real ones, every symbol twice,
# and netupdate at 64 bit no longer linked (so netinst64 had none). Only the
# untracked files of the code folders are asked about: git log on all the
# history is 7 seconds, too much at every make.
risorti() {
    local f c t=0
    command -v git > /dev/null 2>&1 && [ -d .git ] || return 0
    for f in $(git ls-files --others --exclude-standard -- lib kernel bin exwin drivers 2>/dev/null); do
        c=$(git log --format=%h --diff-filter=D -1 -- "$f" 2>/dev/null)
        [ -n "$c" ] && { echo "    $f (cancellato da git in $c)" >&2; t=1; }
    done
    return $t
}
R4="file cancellati da git e ricomparsi"
voce "$R4" obbl "all iso iso-exos iso64 utente64 kernel64 netinst netinst64" "nessun file che git ha cancellato e' tornato nel codice (MEGA)" \
    "risorti" \
    "spostarli fuori dal progetto (mkdir -p ~/ex_os/risorti; mv <file> ~/ex_os/risorti/): git li ha tolti, MEGA li ha rimessi"

# --- 5. what one target needs from another -----------------------------------------
B="pezzi fatti da altri bersagli"
voce "$B" obbl "iso64 kernel64" "settori d'avvio fatti dal 32 bit (${EXOS_FUORI}/build/boot/mbr_bin.c, boothd_bin.c)" \
    "[ -f ${EXOS_FUORI}/build/boot/mbr_bin.c ] && [ -f ${EXOS_FUORI}/build/boot/boothd_bin.c ]" "make"
voce "$B" fac "iso64" "albero del CD a 32 bit (${EXOS_FUORI}/build/iso-exos: kernel.cfg, manuali, caratteri)" \
    "[ -d ${EXOS_FUORI}/build/iso-exos ]" "make iso-exos"

# --- the verdict -------------------------------------------------------------------
if [ -n "$CHIEDI" ]; then
    risposta() {   # risposta DOMANDA -> s, u, n or nessuno
        local r=""
        if [ "${COSTRUISCI_SI:-}" = 1 ]; then echo s; return; fi
        if ! { exec 3<>/dev/tty; } 2>/dev/null; then echo nessuno; return; fi
        printf '%s ' "$1" >&3
        read -r r <&3 || r=""
        exec 3>&-
        case "$r" in s|S|si|SI|y|Y) echo s ;; u|U) echo u ;; *) echo n ;; esac
    }
    if [ -n "$APT" ]; then
        # one line, every package once, in the order met
        APT=$(printf '%s\n' $APT | awk '!visto[$0]++' | tr '\n' ' ')
        echo "! Programmi della macchina che mancano a 'make $PER': make non li installa (vogliono sudo)." >&2
        echo "    sudo apt install $APT" >&2
    fi
    n=${#AUTO_CMD[@]}
    [ "$n" -gt 0 ] && [ "${COSTRUISCI_NO:-}" != 1 ] || exit 0
    echo "Strumenti che mancano a 'make $PER' e che so costruire:" >&2
    for ((i = 0; i < n; i++)); do echo "  ${AUTO_COSA[$i]}   <- ${AUTO_CMD[$i]}" >&2; done
    r=$(risposta "Li costruisco adesso? (puo' volerci molto) [s=tutti / u=uno per uno / N=nessuno]")
    case $r in
        nessuno) echo "nessun terminale per chiedere: non li costruisco (COSTRUISCI_SI=1 conferma in anticipo)." >&2; exit 0 ;;
        n) echo "Non li costruisco: i comandi sono qui sopra." >&2; exit 0 ;;
    esac
    for ((i = 0; i < n; i++)); do
        # an earlier build may have made this one too
        eval "${AUTO_PROVA[$i]}" && { echo "  ${AUTO_COSA[$i]}: c'e' gia'" >&2; continue; }
        if [ "$r" = u ] && [ "$(risposta "  ${AUTO_COSA[$i]}: lo costruisco (${AUTO_CMD[$i]})? [s/N]")" != s ]; then
            continue
        fi
        echo "=== ${AUTO_COSA[$i]}: ${AUTO_CMD[$i]}" >&2
        # without the outer make's variables (its -n, its jobserver), and the
        # question already answered for the scripts that ask their own
        if env -u MAKEFLAGS -u MFLAGS -u MAKELEVEL -u MAKEOVERRIDES FREEBASIC_SI=1 \
               bash -c "${AUTO_CMD[$i]}" >&2 && eval "${AUTO_PROVA[$i]}"; then
            echo "=== ${AUTO_COSA[$i]}: fatto" >&2
        else
            echo "! ${AUTO_COSA[$i]}: non riuscito (${AUTO_CMD[$i]}): vedi i messaggi qui sopra" >&2
        fi
    done
    exit 0
fi
if [ -n "$PER" ]; then
    [ $MANCA_OBBL -gt 0 ] && { echo "! 'make $PER' non puo' partire: prima i rimedi qui sopra."; exit 1; }
    exit 0
fi
echo
if [ $MANCA_OBBL -eq 0 ] && [ $MANCA_FAC -eq 0 ]; then
    echo "Tutto presente."
else
    echo "Mancano $MANCA_OBBL parti indispensabili e $MANCA_FAC facoltative."
    echo "(obbl: il bersaglio non parte senza; fac: il bersaglio si fa, piu' piccolo)"
fi
exit 0
