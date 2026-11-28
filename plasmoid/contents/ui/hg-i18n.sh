#!/bin/sh
# hermes-gaming-tray — i18n helper, SOURCED by the state scripts (hg-state.sh,
# hg-current-offhour.sh) and the set helpers.
#
# One JSON catalog per language, auto-discovered in the translations/ dir
# next to the caller (override with HERMES_GAMING_TRANSLATIONS=/path):
#   {"_name": "English", "key": "text with {placeholder}", ...}
# Add a language = drop a new <code>.json in that directory. Nothing else
# to change (shell, QML and Python pick it up by discovery).
#
# Active language: "language" key of the defaults file (set with
# `hermes-gaming set-language <code>`); missing/unknown value or missing
# catalog -> falls back to "en".
#
# Values must not contain double quotes, backslashes or newlines (they are
# extracted with sed). Catalogs are pretty-printed (one key per line); the
# {I18nStart}/{I18nEnd} marker emits them as a single line (tr -d '\n').

I18N_DIR="${HERMES_GAMING_TRANSLATIONS:-$BASE/translations}"
I18N_DEFAULTS="${HERMES_GAMING_DEFAULTS:-${DEFAULTS_FILE:-$HOME/.hermes/state/gaming-defaults.json}}"

# code of the active language (cached in $I18N_LANG)
i18n_lang() {
    if [ -z "${I18N_LANG:-}" ]; then
        _il=$(sed -n 's/.*"language": *"\([^"]*\)".*/\1/p' "$I18N_DEFAULTS" 2>/dev/null | head -n1)
        if [ -n "$_il" ] && [ -f "$I18N_DIR/$_il.json" ]; then
            I18N_LANG="$_il"
        else
            I18N_LANG="en"
        fi
    fi
    printf '%s' "$I18N_LANG"
}

# $1 = key -> translated value ("" if key or file missing)
i18n_tr() {
    sed -n 's/.*"'"$1"'": *"\([^"]*\)".*/\1/p' "$I18N_DIR/$(i18n_lang).json" 2>/dev/null | head -n1
}

# $1 = key, then pairs of name value: replaces the {name} placeholders
i18n_fmt() {
    __it=$(i18n_tr "$1")
    shift
    while [ $# -gt 0 ]; do
        __ik="$1"
        __iv="$2"
        shift 2
        __it=$(printf '%s' "$__it" | sed "s|{${__ik}}|${__iv}|g")
    done
    printf '%s' "$__it"
}

# JSON array of the available languages, from the directory listing:
# [{"code":"en","name":"English"},{"code":"it","name":"Italiano"}]
i18n_langs_json() {
    __iol="["
    __iof=1
    for __iofile in "$I18N_DIR"/*.json; do
        [ -f "$__iofile" ] || continue
        __ioc=$(basename "$__iofile" .json)
        __ion=$(sed -n 's/.*"_name": *"\([^"]*\)".*/\1/p' "$__iofile" 2>/dev/null | head -n1)
        [ "$__iof" -eq 1 ] || __iol="$__iol,"
        __iol="$__iol{\"code\":\"$__ioc\",\"name\":\"$__ion\"}"
        __iof=0
    done
    printf '%s' "$__iol]"
}

# full catalog of the active language, single line (for the QML side)
i18n_catalog_json() {
    tr -d '\n' < "$I18N_DIR/$(i18n_lang).json" 2>/dev/null
}
