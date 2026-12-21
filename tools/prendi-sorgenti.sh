#!/bin/bash
# the build's trees are in <home of the user>/ex_os (tools/fuori.sh)
[ -n "${EXOS_FUORI:-}" ] || { EXOS_FUORI=$(getent passwd "${SUDO_USER:-$(id -un)}" | cut -d: -f6); EXOS_FUORI="${EXOS_FUORI:-$HOME}/ex_os"; }; export EXOS_FUORI
# =============================================================================
# tools/prendi-sorgenti.sh — the toolchain's sources, from the network
#
#     bash tools/prendi-sorgenti.sh [nome...]     fetches what is missing
#     bash tools/prendi-sorgenti.sh -n [nome...]  only says what it would do
#     bash tools/prendi-sorgenti.sh -chiedi [nome...]
#                                     says it and asks (s all, u one by one,
#                                     N none); what make calls
#
# The list is tools/sorgenti-base.txt: GCC, binutils, GMP, MPFR, MPC,
# openlibm, GNU make, NASM - what tools/gcc-exos/cross32.sh and cross64.sh
# build the compilers from. Until 21 December 2026 they came only from the
# archive of backup.sh.
#
# ! THE USER, 21 December 2026: «make deve fare tutto in autonomia e dire
# all'utente come risolvere delle mancanze». A git source is taken at its
# fixed commit (--depth 1), an archive is checked against its SHA-256, then
# EX-OS's changes are applied (applica.py). The archives are kept in
# $EXOS_FUORI/cross_build/terze-parti/<nome>: a second time nothing is
# downloaded.
#
# ! A TREE OF ANOTHER VERSION IS SAID, NEVER FORCED (the user, the same day:
# «se manca deve dichiarare che la patch e' per una versione precedente»):
# a clone already there at another commit, or EX-OS's changes that do not
# apply, are reported with the version they were written for, and left as
# they are.
#
# SORGENTI_SI=1 answers yes in advance, SORGENTI_NO=1 does not ask; without
# a terminal nothing is fetched. With -chiedi it always ends with 0: make
# goes on and tools/ambiente.sh says what is still missing.
# =============================================================================
cd "$(dirname "$0")/.." || exit 1
QUESTO=tools/prendi-sorgenti.sh
ELENCO=tools/sorgenti-base.txt
NATIVI="${EXOS_FUORI}/cross_build/exos-native"
CACHE="${EXOS_FUORI}/cross_build/terze-parti"

MODO=fai
case "${1:-}" in
    -n) MODO=secco; shift ;;
    -chiedi) MODO=chiedi; shift ;;
    -h|--help) sed -n '5,12p' "$0" | sed 's/^# \?//'; exit 0 ;;
esac

# --- -chiedi: what would be done, and the question ---------------------------
risposta() {   # risposta DOMANDA -> s, u or n on stdout
    local r=""
    if [ "${SORGENTI_SI:-}" = 1 ]; then echo s; return; fi
    if ! { exec 3<>/dev/tty; } 2>/dev/null; then echo nessuno; return; fi
    printf '%s ' "$1" >&3
    read -r r <&3 || r=""
    exec 3>&-
    case "$r" in s|S|si|SI|y|Y) echo s ;; u|U) echo u ;; *) echo n ;; esac
}
if [ $MODO = chiedi ]; then
    [ "${SORGENTI_NO:-}" = 1 ] && exit 0
    PIANO=$(bash "$QUESTO" -n "$@" 2>&1)
    printf '%s\n' "$PIANO" | grep '^!' >&2
    printf '%s\n' "$PIANO" | grep -q '^da prendere:' || exit 0
    echo "Sorgenti degli strumenti che mancano:" >&2
    printf '%s\n' "$PIANO" | grep '^  ' >&2
    r=$(risposta "Li prendo dalla rete? [s=tutti / u=uno per uno / N=nessuno]")
    case $r in
        s) bash "$QUESTO" "$@" >&2 ;;
        u) for n in $(printf '%s\n' "$PIANO" | sed -n 's/^  \([^ ]*\) .*/\1/p'); do
               [ "$(risposta "  $n: lo prendo? [s/N]")" = s ] && bash "$QUESTO" "$n" >&2
           done ;;
        nessuno) echo "nessun terminale per chiedere: non li prendo (SORGENTI_SI=1 conferma in anticipo)." >&2 ;;
        *) echo "Non li prendo. Quando vuoi: bash $QUESTO" >&2 ;;
    esac
    exit 0
fi

# --- one source -----------------------------------------------------------------
DAFARE=0; GUAI=0
guaio() { echo "! $*"; GUAI=$((GUAI + 1)); }

ignora() {   # a folder inside the project must be ignored by git
    case "$1" in /*) return ;; esac
    git check-ignore -q "$1/x" 2>/dev/null && return
    [ $MODO = secco ] && return
    printf '/%s/\n' "$1" >> .gitignore
    echo "  /$1/ aggiunto a .gitignore"
}

sha_di() { sha256sum "$1" | cut -d' ' -f1; }

# EX-OS's changes went in: $CACHE/NOME/adattato says where and for what
# version, outside the tree (the tree stays the project's own)
adattato() { [ "$(cat "$CACHE/$1/adattato" 2>/dev/null)" = "$2 $3" ]; }

applica_exos() {   # applica_exos NOME DOVE CMD FISSO
    local cmd
    [ "$3" = - ] && return 0
    mkdir -p "$CACHE/$1"
    cmd=${3//\{\}/$2}
    if ! bash -c "$cmd" > "$CACHE/$1/applica.log" 2>&1; then
        rm -f "$CACHE/$1/adattato"
        guaio "$1: le modifiche di EX-OS non entrano in $2: la patch e' per una versione precedente" \
              "di $1, questo sorgente e' cambiato dopo (tools/sorgenti-base.txt dice $1 $4)." \
              "Lo lascio com'e'; cosa non trova: $CACHE/$1/applica.log"
        return 1
    fi
    echo "$2 $4" > "$CACHE/$1/adattato"
    echo "  $1: modifiche di EX-OS applicate"
}

prendi_git() {   # NOME ORIGINE COMMIT DOVE
    local tmp
    tmp="$(dirname "$4")/.$(basename "$4").prendi.$$"
    rm -rf "$tmp"
    git init -q "$tmp" &&
    git -C "$tmp" remote add origin "$2" &&
    echo "  $1: scarico il commit ${3:0:12} da $2" &&
    git -C "$tmp" fetch -q --depth 1 origin "$3" &&
    git -C "$tmp" checkout -q -b "exos-${3:0:12}" FETCH_HEAD &&
    mv "$tmp" "$4" || { rm -rf "$tmp"; guaio "$1: clone di $2 al commit $3 non riuscito"; return 1; }
}

prendi_tar() {   # NOME ORIGINE VERSIONE SHA DOVE
    local a="$CACHE/$1/$(basename "$2")" tmp top
    mkdir -p "$CACHE/$1" "$(dirname "$5")"
    if [ -f "$a" ] && [ "$(sha_di "$a")" != "$4" ]; then rm -f "$a"; fi
    if [ ! -f "$a" ]; then
        echo "  $1: scarico $2"
        curl -fsSL --retry 3 -o "$a.parz" "$2" || { rm -f "$a.parz"; guaio "$1: download di $2 non riuscito"; return 1; }
        mv "$a.parz" "$a"
    fi
    if [ "$(sha_di "$a")" != "$4" ]; then
        guaio "$1: $a non e' l'archivio di $1 $3 (SHA-256 diverso): non lo uso"
        rm -f "$a"; return 1
    fi
    tmp="$(dirname "$5")/.$(basename "$5").prendi.$$"
    rm -rf "$tmp"; mkdir -p "$tmp"
    tar -xf "$a" -C "$tmp" || { rm -rf "$tmp"; guaio "$1: $a non si scompatta"; return 1; }
    top=$(ls -A "$tmp")
    [ "$(printf '%s\n' "$top" | wc -l)" = 1 ] && [ -d "$tmp/$top" ] ||
        { rm -rf "$tmp"; guaio "$1: $a non ha una cartella sola in cima"; return 1; }
    mv "$tmp/$top" "$5" && rmdir "$tmp"
}

uno() {   # the fields of one line of the list
    local nome=$1 tipo=$2 orig=$3 fisso=$4 sha=$5 dove=$6 segno=$7 appl=$8 c
    dove=${dove//@NATIVI@/$NATIVI}
    case "$dove" in /*) ;; *) ignora "$dove" ;; esac
    if [ -e "$dove/$segno" ]; then
        # there: is it the version EX-OS's changes are for?
        if [ "$tipo" = git ] && [ -d "$dove/.git" ]; then
            c=$(git -C "$dove" rev-parse -q --verify HEAD 2>/dev/null)
            if [ -n "$c" ] && [ "$c" != "$fisso" ]; then
                guaio "$nome: $dove e' al commit ${c:0:12}, le modifiche di EX-OS sono per ${fisso:0:12}" \
                      "(tools/sorgenti-base.txt): la patch e' per un'altra versione, lo lascio com'e'."
                return 0
            fi
        fi
        [ "$appl" = - ] && return 0
        adattato "$nome" "$dove" "$fisso" && return 0
        # a tree from before (the backup, a hand-made clone): adapted now
        DAFARE=$((DAFARE + 1))
        if [ $MODO = secco ]; then echo "  $nome ($dove: ci rimetto le modifiche di EX-OS)"; return 0; fi
        applica_exos "$nome" "$dove" "$appl" "$fisso" && DAFARE=$((DAFARE - 1))
        return 0
    fi
    if [ -e "$dove" ] && [ -n "$(ls -A "$dove" 2>/dev/null)" ]; then
        guaio "$nome: $dove c'e' ma non ha $segno: non e' $nome $fisso (un'altra versione?)," \
              "le modifiche di EX-OS sono per $nome $fisso. Non lo tocco."
        return 0
    fi
    DAFARE=$((DAFARE + 1))
    if [ $MODO = secco ]; then
        if [ "$tipo" = git ]; then echo "  $nome ($dove: clone di $orig al commit ${fisso:0:12})"
        else echo "  $nome ($dove: $nome $fisso da $orig)"; fi
        return 0
    fi
    [ -e "$dove" ] && rmdir "$dove" 2>/dev/null
    mkdir -p "$CACHE/$nome"
    if [ "$tipo" = git ]; then prendi_git "$nome" "$orig" "$fisso" "$dove" || return 0
    else prendi_tar "$nome" "$orig" "$fisso" "$sha" "$dove" || return 0; fi
    applica_exos "$nome" "$dove" "$appl" "$fisso" || return 0
    DAFARE=$((DAFARE - 1))
    echo "  $nome: pronto in $dove"
}

while IFS='|' read -r nome tipo orig fisso sha dove segno appl; do
    case "$nome" in ""|\#*) continue ;; esac
    if [ $# -gt 0 ]; then
        case " $* " in *" $nome "*) ;; *) continue ;; esac
    fi
    uno "$nome" "$tipo" "$orig" "$fisso" "$sha" "$dove" "$segno" "$appl"
done < "$ELENCO"

[ $DAFARE -eq 0 ] || echo "da prendere: $DAFARE (bash $QUESTO $*)"
[ $GUAI -eq 0 ] || { echo "! $GUAI cose da guardare a mano"; exit 1; }
[ $DAFARE -eq 0 ] || exit 1
exit 0
