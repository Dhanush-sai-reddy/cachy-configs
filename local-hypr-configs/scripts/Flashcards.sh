#!/usr/bin/env bash
# Pinned, translucent flashcard overlay for Hyprland.
# The kitty window is matched by hyprland.lua (title: Flashcards) and pinned to
# every workspace with a wallpaper-showing transparency. Flip with SUPER + F.
set -uo pipefail

# Override FLASHCARDS_DECK to use another JSON deck; progress stays in cache.
hypr_dir="$HOME/.config/hypr"
deck="${FLASHCARDS_DECK:-$hypr_dir/flashcards.json}"
state="$HOME/.cache/hypr/flashcards"
fifo="$state/control.fifo"
idx_file="$state/index"
flip_file="$state/flipped"
title="Flashcards"

mkdir -p "$state"

# The loop runs inside the kitty window that displays the card.
running() { pgrep -f "Flashcards.sh loop" >/dev/null 2>&1; }

wrap() {
    # Word-wrap a card face and indent it inside the card.
    printf '%s' "$1" | fold -s -w 44 | sed 's/^/   /'
}

render() {
    # Read the current card and face from JSON, then redraw the terminal view.
    local n idx flip subject face label color
    n=$(jq 'length' "$deck" 2>/dev/null || echo 0)
    if [[ ! "$n" =~ ^[0-9]+$ ]] || (( n == 0 )); then
        printf '\033[2J\033[H\033[38;5;203m   No cards in deck:\033[0m %s\n' "$deck"
        return
    fi
    idx=$(cat "$idx_file" 2>/dev/null || echo 0)
    flip=$(cat "$flip_file" 2>/dev/null || echo 0)
    [[ "$idx" =~ ^[0-9]+$ ]] || idx=0
    (( idx < 0 )) && idx=0
    (( idx >= n )) && idx=$((n - 1))
    echo "$idx" > "$idx_file"

    subject=$(jq -r ".[$idx].subject // \"Deck\"" "$deck")
    if [[ "$flip" == "1" ]]; then
        face=$(jq -r ".[$idx].answer // \"(no answer)\"" "$deck")
        label="ANSWER"; color="120"
    else
        face=$(jq -r ".[$idx].question // \"(no question)\"" "$deck")
        label="QUESTION"; color="255"
    fi

    printf '\033[2J\033[H'
    printf '\033[38;5;214m   FLASH CARDS\033[0m  \033[38;5;244m%s\033[0m\n\n' "$subject"
    printf '\033[38;5;245m   %s  %d/%d\033[0m\n' "$label" "$((idx + 1))" "$n"
    printf '\033[38;5;240m   ────────────────────────────────────────\033[0m\n\n'
    printf '\033[38;5;%sm' "$color"
    wrap "$face"
    printf '\033[0m\n\n'
    printf '\033[38;5;244m   [SUPER+F] flip  [ALT+←/→] move  [SUPER+X] close\033[0m\n'
}

loop() {
    # Keep the card open and apply flip/next/prev commands sent through the FIFO.
    render
    [[ -p "$fifo" ]] || { rm -f "$fifo"; mkfifo "$fifo"; }
    exec 3< "$fifo"
    # A writer opens the FIFO for one command and closes it. On EOF, reopen
    # (blocking) so the card stays alive between commands.
    while :; do
        local cmd="" idx flip
        IFS= read -r cmd <&3
        if (( $? != 0 )); then
            exec 3<&-
            exec 3< "$fifo"
            continue
        fi
        idx=$(cat "$idx_file" 2>/dev/null || echo 0)
        flip=$(cat "$flip_file" 2>/dev/null || echo 0)
        case "$cmd" in
            flip)
                if [[ "$flip" == "1" ]]; then echo 0 > "$flip_file"; else echo 1 > "$flip_file"; fi ;;
            next)
                idx=$((idx + 1)); echo 0 > "$flip_file"; echo "$idx" > "$idx_file" ;;
            prev)
                idx=$((idx - 1)); (( idx < 0 )) && idx=0
                echo 0 > "$flip_file"; echo "$idx" > "$idx_file" ;;
            quit)
                exit 0 ;;
        esac
        render
    done
}

start() {
    # Create the control FIFO and open a decorated-free, translucent kitty window.
    running && return 0
    [[ -f "$deck" ]] || { hyprctl notify 1 2500 "rgb(203,91,91)" "Flashcards: deck not found: $deck"; return 1; }
    rm -f "$fifo"; mkfifo "$fifo"
    [[ -f "$idx_file" ]] || echo 0 > "$idx_file"
    [[ -f "$flip_file" ]] || echo 0 > "$flip_file"
    kitty --class flashcards --title "$title" \
        -o 'background_opacity=0.55' \
        -o 'hide_window_decorations=yes' \
        -o 'font_size=15' \
        -o 'window_padding_width=16' \
        -o 'cursor_shape=block' \
        bash -c 'exec "$HOME/.config/hypr/scripts/Flashcards.sh" loop' >/dev/null 2>&1 &
    disown
    hyprctl notify 1 1600 "rgb(e6,178,108)" "Flashcards: card pinned" >/dev/null 2>&1 || true
}

close() {
    # Close both the kitty window and its reader loop, then remove its FIFO.
    hyprctl dispatch closewindow "title:$title" >/dev/null 2>&1 || true
    pkill -f "Flashcards.sh loop" >/dev/null 2>&1 || true
    rm -f "$fifo"
    hyprctl notify 1 1200 "rgb(e6,178,108)" "Flashcards: hidden" >/dev/null 2>&1 || true
}

send() {
    # Start the overlay if needed, then pass one command to its FIFO reader.
    if ! running; then
        start
        sleep 0.7
    fi
    [[ -p "$fifo" ]] || return 1
    printf '%s\n' "$1" > "$fifo"
}

# Commands are also bound in keybinds.lua: toggle, flip, next, prev and close.
case "${1:-toggle}" in
    start|loop|close) "$1" ;;
    toggle)   if running; then close; else start; fi ;;
    flip)     send flip ;;
    next)     send next ;;
    prev)     send prev ;;
    *)        printf 'usage: %s {start|toggle|flip|next|prev|close|loop}\n' "$0" ;;
esac
