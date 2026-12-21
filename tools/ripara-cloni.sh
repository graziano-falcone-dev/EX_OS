#!/bin/bash
# =============================================================================
# tools/ripara-cloni.sh — puts back in the git clones at the project root what
# a copy through MEGA takes away
#
#     tools/ripara-cloni.sh               every clone of tools/sorgenti-terzi.txt
#     tools/ripara-cloni.sh NOME...       only those (name in the list, or folder)
#     tools/ripara-cloni.sh -n [NOME...]  only says what it would do (exit 1 if
#                                         anything; no network)
#     tools/ripara-cloni.sh -chiedi       says what it would do and ASKS first
#                                         (make iso and make iso64 call this)
#
# ! -chiedi, MAKE ISO AND ISO64 ASK BEFORE CLONING (19 December 2026, the
# user: «make iso e make iso64 dovrebbero chiedere se procedere al clone dei
# sorgenti di terzi mesa, php ecc»). Third-party code coming into the project
# folder from the network is the decision of who builds, as QuickJS's
# (tools/quickjs-exos/prendi.sh). s: everything, u: one by one, N: nothing.
# The clones are optional for the CDs (the builds start from the signed
# archives, the clones are where the patches are made): a "no", or no
# terminal, is a warning and make goes on - exit 0 always. CLONI_SI=1 in the
# environment answers yes in advance, CLONI_NO=1 skips without asking.
#
# The clones are column 6 of tools/sorgenti-terzi.txt AND the folders at the
# root that tools/cloni.txt names without a line there (gimp, gtk3, gtk4,
# glade, openjdk: their ports read archives, their clones were registered).
#
# AFTER A FRESH CLONE the EX-OS changes go back in its files, uncommitted, as
# in the clone they were made in: tools/NAME-exos/exos-VER.patch (VER from
# the branch exos-VER) or tools/NAME-exos/patch/*.diff, with patch -p1 as the
# costruisci.sh scripts apply them. Otherwise the first `git diff > patch`
# on the fresh clone would write an EMPTY patch over the real one. A patch
# that does not apply is reported and nothing of that clone is patched.
#
# The clones (mesa/, mariadb-server/, httpd/, php-src/...) stay in MEGA with
# the project (the user, 22/11). But MEGA syncs files, not git: symbolic links
# never arrive (mesa has 10, the duckdb of mariadb-server 2), the modes come
# out 600 or 777, and with the old .megaignore (-:.*) .git stayed home. Then
# `git diff > patch` carries deleted links and mode changes, and
# aggiorna-sorgenti.sh -clone refuses the clone as "modifiche non salvate".
#
# Per clone, and per submodule that is checked out:
#   - out of EX-OS's git index and into .gitignore (/NAME/) if it is not;
#   - folder missing: cloned again, at the commit written in tools/cloni.txt;
#   - .git missing: made again from that commit WITHOUT touching the files
#     (git reset, not checkout): the EX-OS work shows up as changes;
#   - core.fileMode false, like the project: modes are MEGA's business;
#   - +x on the files git says are executable;
#   - the symbolic links that are missing, or arrived as a copy of the target.
# ! IT NEVER THROWS AWAY WORK: a file sitting where a link should be, and
# that is not what the link points to, is only reported.
#
# tools/cloni.txt is in git, so it travels with MEGA: folder|url|branch|commit,
# rewritten at each run for the clones that have .git. A submodule is
# "folder/path" with no branch.
# =============================================================================
set -u
cd "$(dirname "$0")/.." || exit 1
R=$(pwd -P)
LISTA=tools/sorgenti-terzi.txt
REG=tools/cloni.txt
SECCO=no
[ "${1:-}" = -n ] && { SECCO=si; shift; }

# --- -chiedi: the dry run, the question, then the real run --------------------
risposta() {    # $1 question; prints s, u or n
    local r
    if ! { : < /dev/tty; } 2>/dev/null; then echo n; return; fi
    printf '%s ' "$1" > /dev/tty
    read -r r < /dev/tty
    case "$r" in s|S|si|SI|Si|y|Y) echo s ;; u|U|uno|UNO) echo u ;; *) echo n ;; esac
}
if [ "${1:-}" = -chiedi ]; then
    shift
    [ "${CLONI_NO:-}" = 1 ] && exit 0
    QUESTO="$0"
    prova=$(bash "$QUESTO" -n "$@" 2>&1)
    echo "$prova" | grep -q '^da fare:' || {
        # nothing to do; only what needs a person's eyes is worth a line
        echo "$prova" | grep '^!' >&2
        exit 0
    }
    {
        echo "Sorgenti di terzi (cloni git alla radice: mesa, php-src, httpd...):"
        echo "$prova" | grep -v '^da fare:\|^cloni a posto' | sed 's/^/  /'
        echo "  (facoltativi per i CD: senza, 'make' prosegue e le parti si fanno dagli archivi"
        echo "   firmati se ci sono; tools/ripara-cloni.sh li prende quando vuoi)"
    } >&2
    if [ "${CLONI_SI:-}" = 1 ]; then r=s
    else
        if ! { : < /dev/tty; } 2>/dev/null; then
            echo "  nessun terminale per chiedere: non li prendo (CLONI_SI=1 conferma in anticipo)." >&2
            exit 0
        fi
        r=$(risposta "Clono e sistemo questi sorgenti di terzi dalla rete? [s=tutti / u=uno per uno / N=nessuno]")
    fi
    case $r in
    s) bash "$QUESTO" "$@" >&2 || echo "! qualche clone non e' andato: vedi qui sopra (make prosegue)" >&2 ;;
    u)
        for d in $(echo "$prova" | sed -n 's/^\([^ ]*\) (\(.*\))$/\2/p'); do
            bash "$QUESTO" -n "$d" > /dev/null 2>&1 && continue
            [ "$(risposta "  $d: lo clono/sistemo? [s/N]")" = s ] || continue
            bash "$QUESTO" "$d" >&2 || echo "! $d: non e' andato (make prosegue)" >&2
        done ;;
    *) echo "  non li prendo: 'make' prosegue senza (tools/ripara-cloni.sh quando vorrai)." >&2 ;;
    esac
    exit 0
fi
GUAI=0
DAFARE=0
NUOVO=$(mktemp)
trap 'rm -f "$NUOVO"' EXIT

fai() { if [ $SECCO = si ]; then echo "    (farei) $*"; DAFARE=$((DAFARE + 1)); else "$@"; fi; }

reg_di() { [ -f "$REG" ] && grep -v '^#' "$REG" | awk -F'|' -v d="$1" '$1 == d' | head -1; }

# true only if $1 is the top of its OWN repository: without mesa/.git,
# git -C mesa happily answers for the EX-OS repository around it
git_suo() {
    [ -e "$1/.git" ] || return 1
    [ "$(git -C "$1" rev-parse --show-toplevel 2>/dev/null)" = "$(cd "$1" && pwd -P)" ] &&
        git -C "$1" rev-parse -q --verify HEAD > /dev/null
}

# $1 folder $2 url $3 branch $4 commit: a .git for files that are already there
rifai_git() {
    local d=$1 url=$2 ramo=$3 c=$4
    echo "  $d: manca .git, lo rifaccio da $url (${c:-${ramo:-HEAD}}), i file restano"
    [ $SECCO = si ] && { DAFARE=$((DAFARE + 1)); return 0; }
    # a submodule's .git is a file pointing into the parent's .git, gone with
    # it; a .git without a commit is a repair that stopped halfway: aside
    if [ -e "$d/.git" ]; then
        mv "$d/.git" "$d/.git.rotto.$$" && echo "  $d: il .git che non funzionava e' in $d/.git.rotto.$$"
    fi
    git init -q "$d" && git -C "$d" remote add origin "$url" || return 1
    if [ -n "$c" ] && git -C "$d" fetch -q --filter=blob:none origin "$c" 2>/dev/null; then :
    elif git -C "$d" fetch -q --filter=blob:none origin "${ramo:-HEAD}"; then c=FETCH_HEAD
    else echo "! $d: non riesco a prendere ${c:-${ramo:-HEAD}} da $url"; return 1; fi
    c=$(git -C "$d" rev-parse "$c^{commit}") || return 1
    # ! THE BLOBS IN ONE GO, BEFORE THE RESET: with blob:none the reset looks
    # at every file's original (.gitattributes, end of line) and fetches them
    # ONE BY ONE - libexpat: 42 round trips, 10 minutes, then GitHub dropped
    # the line ("Error in the HTTP2 framing layer"). One batch: 14 seconds.
    git -C "$d" ls-tree -r --format='%(objecttype) %(objectname)' "$c" | awk '$1 == "blob" {print $2}' |
        git -C "$d" -c fetch.negotiationAlgorithm=noop fetch -q --no-tags --filter=blob:none --stdin origin || return 1
    git -C "$d" reset -q "$c" || return 1
    [ -n "$ramo" ] && git -C "$d" checkout -q -B "$ramo"
    # the tags: aggiorna-sorgenti -clone and php's git archive look for them
    git -C "$d" fetch -q --filter=blob:none --tags origin || true
}

# the folder is not there at all: a fresh clone at the same point
riclona() {
    local d=$1 url=$2 ramo=$3 c=$4
    echo "  $d: non c'e', lo clono da $url (${c:-${ramo:-HEAD}})"
    [ $SECCO = si ] && { DAFARE=$((DAFARE + 1)); return 0; }
    git clone -q --filter=blob:none --no-checkout "$url" "$d" || return 1
    if [ -n "$c" ] && ! git -C "$d" cat-file -e "$c^{commit}" 2>/dev/null; then
        git -C "$d" fetch -q --filter=blob:none origin "$c" 2>/dev/null || c=
    fi
    if [ -n "$ramo" ]; then git -C "$d" checkout -q -B "$ramo" ${c:+"$c"}
    else git -C "$d" checkout -q ${c:-HEAD}; fi
}

# modes and links of a tree that has its own .git
ripara_albero() {
    local d=$1 modo sha p meta x=0 l=0 t
    [ "$(git -C "$d" config core.fileMode)" = false ] || fai git -C "$d" config core.fileMode false
    while IFS=$'\t' read -r meta p; do
        read -r modo sha _ <<< "$meta"
        case $modo in
        100755)
            if [ -f "$d/$p" ] && [ ! -L "$d/$p" ] && [ ! -x "$d/$p" ]; then
                fai chmod +x "$d/$p"; x=$((x + 1))
            fi ;;
        120000)
            [ -L "$d/$p" ] && continue
            if [ ! -e "$d/$p" ]; then
                fai git -C "$d" checkout -q -- "$p"; l=$((l + 1)); continue
            fi
            # MEGA on the other PC may write the target's content in its place
            t=$(git -C "$d" cat-file -p "$sha")
            if [ "$(cat "$d/$p" 2>/dev/null)" = "$t" ] ||
               { [ -f "$(dirname "$d/$p")/$t" ] && cmp -s "$d/$p" "$(dirname "$d/$p")/$t"; }; then
                fai rm -f "$d/$p"; fai git -C "$d" checkout -q -- "$p"; l=$((l + 1))
            else
                echo "! $d/$p: dovrebbe essere un collegamento a $t, c'e' un file diverso: non lo tocco"
                GUAI=$((GUAI + 1))
            fi ;;
        esac
    done < <(git -C "$d" -c core.quotePath=false ls-files -s | awk '$1 == "100755" || $1 == "120000"')
    [ $x -gt 0 ] && echo "  $d: +x a $x file"
    [ $l -gt 0 ] && echo "  $d: $l collegamenti rimessi"
    return 0
}

# $1 folder $2 url $3 branch [$4 commit when tools/cloni.txt has none]: the
# whole job for one clone, then its submodules
ripara() {
    local d=$1 url=$2 ramo=$3 c r p sha nome surl meta
    r=$(reg_di "$d")
    c=$(echo "$r" | cut -d'|' -f4)
    [ -z "$c" ] && c=${4:-}
    [ -z "$ramo" ] && ramo=$(echo "$r" | cut -d'|' -f3)
    [ -z "$url" ] && url=$(echo "$r" | cut -d'|' -f2)
    # ! AN EMPTY FOLDER IS A MISSING CLONE (php-src and librsvg after their
    # gitlinks: git leaves the folder, empty): "no .git" would rebuild one
    # with git reset, which writes no file, and every file would be deleted
    if [ -d "$d" ] && [ -z "$(ls -A "$d" 2>/dev/null)" ]; then
        [ $SECCO = si ] || rmdir "$d"
    fi
    if [ ! -e "$d" ] || { [ $SECCO = si ] && [ -z "$(ls -A "$d" 2>/dev/null)" ]; }; then
        [ -n "$url" ] || { echo "! $d: manca e non so da dove clonarlo"; GUAI=$((GUAI + 1)); return; }
        riclona "$d" "$url" "$ramo" "$c" || { GUAI=$((GUAI + 1)); return; }
    elif ! git_suo "$d"; then
        [ -n "$url" ] || { echo "! $d: senza .git e non so da dove rifarlo"; GUAI=$((GUAI + 1)); return; }
        rifai_git "$d" "$url" "$ramo" "$c" || { GUAI=$((GUAI + 1)); return; }
    fi
    [ $SECCO = si ] && ! git_suo "$d" && return
    ripara_albero "$d"
    echo "$d|$(git -C "$d" remote get-url origin 2>/dev/null)|$(git -C "$d" branch --show-current)|$(git -C "$d" rev-parse HEAD)" >> "$NUOVO"
    # submodules: only the ones checked out (an empty folder was never asked for)
    while IFS=$'\t' read -r meta p; do
        sha=$(echo "$meta" | cut -d' ' -f2)
        if [ -z "$(ls -A "$d/$p" 2>/dev/null)" ]; then
            # empty: it was never asked for, unless tools/cloni.txt has it (a
            # fresh clone of mariadb-server wants libmariadb and duckdb)
            r=$(reg_di "$d/$p"); [ -n "$r" ] || continue
            echo "  $d/$p: submodule vuota, la prendo"
            fai git -C "$d" submodule -q update --init --filter=blob:none -- "$p" || { GUAI=$((GUAI + 1)); continue; }
            c=$(echo "$r" | cut -d'|' -f4)
            if [ $SECCO = no ] && [ -n "$c" ] && [ "$(git -C "$d/$p" rev-parse HEAD)" != "$c" ]; then
                git -C "$d/$p" fetch -q --filter=blob:none origin "$c" 2>/dev/null
                git -C "$d/$p" checkout -q "$c" || { echo "! $d/$p: non riesco a portarla a $c"; GUAI=$((GUAI + 1)); }
            fi
        fi
        [ -n "$(ls -A "$d/$p" 2>/dev/null)" ] || continue
        nome=$(git config -f "$d/.gitmodules" --get-regexp '^submodule\..*\.path$' |
               awk -v p="$p" '$2 == p {sub(/^submodule\./, "", $1); sub(/\.path$/, "", $1); print $1}')
        surl=$(git config -f "$d/.gitmodules" "submodule.$nome.url")
        case $surl in ../*|./*) surl=$(echo "$url" | sed 's#/[^/]*$##')/${surl#./} ;; esac
        # the commit of tools/cloni.txt wins over the parent's index: a
        # submodule moved by hand (libmariadb) is somewhere else
        ripara "$d/$p" "$surl" "" "$sha"
    done < <(git -C "$d" ls-files -s | awk '$1 == "160000"')
}

# the clones: column 6 of the list, then the folders at the root that only
# tools/cloni.txt names (no "/" in them: a submodule comes with its parent)
cloni() {
    grep -v '^#' "$LISTA" | awk -F'|' 'NF >= 6 && $6 != "" {print $1 "|" $2 "|" $6}'
    [ -f "$REG" ] && grep -v '^#' "$REG" | awk -F'|' -v lista="$LISTA" '
        BEGIN { while ((getline r < lista) > 0) { if (r ~ /^#/) continue; split(r, c, "|"); if (c[6] != "") noti[c[6]] = 1 } }
        $1 !~ /\// && !($1 in noti) { print $1 "|" $2 "|" $1 }'
}

# ! THIRD-PARTY CODE NEVER GOES INTO EX-OS'S HISTORY (19 December 2026, the
# user: «ovviamente tutti questi cloni devono essere messi in git ignore ...
# lo deve fare in automatico quando li clona»). Before a clone is made or
# repaired its folder is made ignored: out of the project's index if it is
# there (php-src and librsvg were gitlinks: a tracked folder is not ignored,
# whatever .gitignore says) and /NAME/ appended to .gitignore, under the
# heading below, if no line ignores it yet. Only the index changes: the
# files stay where they are, the change goes in with the next commit.
IGN_TITOLO="# third-party clones at the root, added by tools/ripara-cloni.sh"
ignora() {
    local d=$1
    command -v git > /dev/null 2>&1 && [ -e .git ] || return 0
    if [ -n "$(git ls-files -- "$d" 2>/dev/null | head -1)" ]; then
        echo "  $d: e' nell'indice di EX-OS, la tolgo (git rm --cached; i file restano)"
        fai git rm -r -q --cached -- "$d"
    fi
    git check-ignore -q "$d/x" 2>/dev/null && return 0
    echo "  $d: non e' in .gitignore, aggiungo /$d/"
    [ $SECCO = si ] && { DAFARE=$((DAFARE + 1)); return 0; }
    grep -qxF "$IGN_TITOLO" .gitignore 2>/dev/null || printf '\n%s\n' "$IGN_TITOLO" >> .gitignore
    echo "/$d/" >> .gitignore
    git check-ignore -q "$d/x" 2>/dev/null ||
        { echo "! $d: anche con /$d/ git non la ignora (una regola con ! in .gitignore?)"; GUAI=$((GUAI + 1)); }
}

# $1 name $2 folder: the EX-OS changes into a clone just made (see the top)
modifiche_exos() {
    local nome=$1 d=$2 ver f lista=() no=0
    ver=$(git -C "$d" branch --show-current 2>/dev/null); ver=${ver#exos-}
    if [ -n "$ver" ] && [ -f "tools/$nome-exos/exos-$ver.patch" ]; then
        lista=("tools/$nome-exos/exos-$ver.patch")
    else
        for f in tools/"$nome"-exos/patch/*.diff; do [ -f "$f" ] && lista+=("$f"); done
    fi
    [ ${#lista[@]} -gt 0 ] || { echo "  $d: nessuna modifica di EX-OS da rimettere (tools/$nome-exos)"; return 0; }
    for f in "${lista[@]}"; do
        patch -p1 -d "$d" --dry-run --quiet < "$f" > /dev/null 2>&1 ||
            { echo "! $d: $f non entra nel clone appena fatto"; no=1; }
    done
    # ! SAID AS A VERSION (21 December 2026, the user: «se manca deve
    # dichiarare che la patch e' per una versione precedente»)
    [ $no -eq 0 ] || { echo "! $d: la patch di EX-OS e' per una versione precedente di $nome: il clone e'" \
                            "${ver:-senza ramo exos-} al commit $(git -C "$d" rev-parse --short HEAD 2>/dev/null)," \
                            "cambiato dopo. Non applico niente a meta': va rifatta per questa versione."
                       GUAI=$((GUAI + 1)); return 1; }
    for f in "${lista[@]}"; do
        patch -p1 -d "$d" --quiet --no-backup-if-mismatch < "$f" > /dev/null ||
            { echo "! $d: $f a meta': guardare con git -C $d status"; GUAI=$((GUAI + 1)); return 1; }
    done
    echo "  $d: rimesse le modifiche di EX-OS (${lista[*]})"
}

scelti=$(cloni)
if [ $# -gt 0 ]; then
    scelti=$(for n in "$@"; do n=${n%/}; echo "$scelti" | awk -F'|' -v n="$n" '$1 == n || $3 == n'; done)
    [ -n "$scelti" ] || { echo "! $*: non e' fra i cloni di $LISTA"; exit 2; }
fi
while IFS='|' read -r nome url d; do
    [ -n "$d" ] || continue
    echo "$nome ($d)"
    cera=si; [ -n "$(ls -A "$d" 2>/dev/null)" ] || cera=no
    case $d in */*) ;; *) ignora "$d" ;; esac
    ripara "$d" "$url" ""
    [ $SECCO = no ] && [ $cera = no ] && git_suo "$d" && modifiche_exos "$nome" "$d"
    if git_suo "$d"; then
        p=$(git -C "$d" status --porcelain --untracked-files=no | grep -c '^.[DT]')
        # a fresh clone with the EX-OS patches applied may delete files on purpose
        [ $cera = no ] && p=0
        [ "$p" -gt 0 ] && { echo "! $d: ancora $p file cancellati o cambiati di tipo (git -C $d status)"; GUAI=$((GUAI + 1)); }
    fi
done <<< "$scelti"

# the register: the old lines of the clones not looked at this time stay
if [ $SECCO = no ] && [ -s "$NUOVO" ]; then
    {
        echo "# tools/cloni.txt - written by tools/ripara-cloni.sh: where each clone at the"
        echo "# root stands, so that a copy without .git can be put back. folder|url|branch|commit"
        [ -f "$REG" ] && grep -v '^#' "$REG" | while IFS= read -r r; do
            grep -q "^${r%%|*}|" "$NUOVO" || echo "$r"; done
        cat "$NUOVO"
    } > "$REG.nuovo"
    if cmp -s "$REG.nuovo" "$REG"; then rm -f "$REG.nuovo"; else mv "$REG.nuovo" "$REG"; fi
fi
# -n: exit 1 when there is something to do (tools/ambiente.sh asks this way).
# ! "da fare" BEFORE the things to look at by hand: -chiedi asks only when it
# reads it, and one broken clone (php-src with a .git and no file) hid the
# question for all the others
[ $DAFARE -eq 0 ] || echo "da fare: $DAFARE (tools/ripara-cloni.sh $*)"
[ $GUAI -eq 0 ] || { echo "! $GUAI cose da guardare a mano"; exit 1; }
[ $DAFARE -eq 0 ] || exit 1
echo "cloni a posto"
