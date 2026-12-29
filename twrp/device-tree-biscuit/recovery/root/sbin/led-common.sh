#!/sbin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Echo Toolbox recovery LED renderer (independent implementation).
# Board backend provides LED_COUNT and led_show() before this file is sourced.

[ -r /sbin/led.sh ] && . /sbin/led.sh

LED_COUNT=${LED_COUNT:-1}

_et_blue="0 128 255"
_et_purple="136 102 255"
_et_red="255 0 0"
_et_green="0 255 0"
_et_white="255 255 255"
_et_dim="32 32 32"
_et_last_frame=""
_et_pulse_span=16
# Result states blink brightly for 10 s at 0.1 s/tick, then hold a dim colour.
_et_result_bright_ticks=100
_et_result_dim_percent=25
# Six-pixel spinner tail brightness (head -> tail).
_et_tail_1=75
_et_tail_2=50
_et_tail_3=35
_et_tail_4=20
_et_tail_5=10

# Send one RGB-triplet frame unless identical to the previous frame.
_et_commit() {
    [ "$1" = "$_et_last_frame" ] && return 0
    _et_last_frame=$1
    led_show $1
}

# Fill every logical LED with one colour.
_et_fill() {
    _et_frame=""
    _et_index=0
    while [ "$_et_index" -lt "$LED_COUNT" ]; do
        _et_frame="$_et_frame $1 $2 $3"
        _et_index=$((_et_index + 1))
    done
    _et_commit "$_et_frame"
}

# Scale a colour by a percentage into _et_r/_et_g/_et_b.
_et_scale() {
    _et_r=$(( $1 * $4 / 100 ))
    _et_g=$(( $2 * $4 / 100 ))
    _et_b=$(( $3 * $4 / 100 ))
}

# Triangle-wave brightness: ticks, base, range, divisor -> _et_level.
_et_wave() {
    _et_phase=$(( $1 % _et_pulse_span ))
    _et_half=$(( _et_pulse_span / 2 ))
    [ "$_et_phase" -ge "$_et_half" ] && _et_phase=$(( _et_pulse_span - _et_phase ))
    _et_level=$(( $2 + ($3 * _et_phase) / $4 ))
}

# Return brightness percentage for a spinner pixel at distance $1 from the head.
_et_tail_level() {
    case "$1" in
        0) _et_level=100 ;;
        1) _et_level=$_et_tail_1 ;;
        2) _et_level=$_et_tail_2 ;;
        3) _et_level=$_et_tail_3 ;;
        4) _et_level=$_et_tail_4 ;;
        5) _et_level=$_et_tail_5 ;;
        *) _et_level=0 ;;
    esac
}

# Six lit pixels with a soft tail rotating clockwise (busy/sideload ring).
_et_ring_spinner() {
    _et_ticks=$1
    shift
    _et_head=$(( _et_ticks % LED_COUNT ))
    _et_frame=""
    _et_index=0
    while [ "$_et_index" -lt "$LED_COUNT" ]; do
        _et_back=$(( (_et_head - _et_index + LED_COUNT) % LED_COUNT ))
        _et_tail_level "$_et_back"
        if [ "$_et_level" -gt 0 ]; then
            _et_scale "$1" "$2" "$3" "$_et_level"
            _et_frame="$_et_frame $_et_r $_et_g $_et_b"
        else
            _et_frame="$_et_frame 0 0 0"
        fi
        _et_index=$((_et_index + 1))
    done
    _et_commit "$_et_frame"
}

# Solid green progress bar; unlit positions are dark.
_et_ring_progress() {
    _et_percent=$1
    [ "$_et_percent" -lt 0 ] 2>/dev/null && _et_percent=0
    [ "$_et_percent" -gt 100 ] 2>/dev/null && _et_percent=100
    _et_lit=$(( (_et_percent * LED_COUNT + 99) / 100 ))
    _et_frame=""
    _et_index=0
    while [ "$_et_index" -lt "$LED_COUNT" ]; do
        if [ "$_et_index" -lt "$_et_lit" ]; then
            _et_frame="$_et_frame $_et_green"
        else
            _et_frame="$_et_frame 0 0 0"
        fi
        _et_index=$((_et_index + 1))
    done
    _et_commit "$_et_frame"
}

# Boot animation: two bright-blue heads start together at the top and travel in
# opposite directions over a white ring, each leaving a 100/50/20 trail.
_et_ring_boot() {
    _et_ticks=$1
    _et_left=$(( (LED_COUNT - 1 - _et_ticks) % LED_COUNT ))
    [ "$_et_left" -lt 0 ] && _et_left=$((_et_left + LED_COUNT))
    _et_right=$(( _et_ticks % LED_COUNT ))
    _et_frame=""
    _et_index=0
    while [ "$_et_index" -lt "$LED_COUNT" ]; do
        # Left head moves toward lower indices; its trail is behind it at +1/+2.
        _et_delta=$(( (_et_index - _et_left + LED_COUNT) % LED_COUNT ))
        case "$_et_delta" in
            0) _et_left_level=100 ;;
            1) _et_left_level=50 ;;
            2) _et_left_level=20 ;;
            *) _et_left_level=0 ;;
        esac
        # Right head moves toward higher indices; its trail is behind it at -1/-2.
        _et_delta=$(( (_et_right - _et_index + LED_COUNT) % LED_COUNT ))
        case "$_et_delta" in
            0) _et_right_level=100 ;;
            1) _et_right_level=50 ;;
            2) _et_right_level=20 ;;
            *) _et_right_level=0 ;;
        esac
        if [ "$_et_left_level" -ge "$_et_right_level" ]; then
            _et_level=$_et_left_level
        else
            _et_level=$_et_right_level
        fi
        if [ "$_et_level" -gt 0 ]; then
            _et_scale $_et_blue "$_et_level"
            _et_frame="$_et_frame $_et_r $_et_g $_et_b"
        else
            _et_frame="$_et_frame $_et_white"
        fi
        _et_index=$((_et_index + 1))
    done
    _et_commit "$_et_frame"
}

# Idle: white background with every second LED pulsing dark blue (2.4 s cycle).
_et_idle_pulse_span=24
_et_idle_pulse() {
    _et_ticks=$1
    _et_phase=$(( _et_ticks % _et_idle_pulse_span ))
    _et_half=$(( _et_idle_pulse_span / 2 ))
    [ "$_et_phase" -ge "$_et_half" ] && _et_phase=$(( _et_idle_pulse_span - _et_phase ))
    _et_level=$(( 20 + (80 * _et_phase) / _et_half ))
    _et_frame=""
    _et_index=0
    while [ "$_et_index" -lt "$LED_COUNT" ]; do
        if [ $((_et_index % 2)) -eq 0 ]; then
            _et_r=0
            _et_g=0
            _et_b=$(( 139 * _et_level / 100 ))
            _et_frame="$_et_frame $_et_r $_et_g $_et_b"
        else
            _et_frame="$_et_frame $_et_white"
        fi
        _et_index=$((_et_index + 1))
    done
    _et_commit "$_et_frame"
}

# Whole-ring or single-LED breathing.
_et_breathe() {
    _et_ticks=$1
    shift
    _et_wave "$_et_ticks" 25 150 "$_et_pulse_span"
    _et_scale "$1" "$2" "$3" "$_et_level"
    _et_fill "$_et_r" "$_et_g" "$_et_b"
}

# Single-LED progress: green brightness rises with percentage (10-100%).
_et_single_progress() {
    _et_percent=$1
    [ "$_et_percent" -lt 0 ] 2>/dev/null && _et_percent=0
    [ "$_et_percent" -gt 100 ] 2>/dev/null && _et_percent=100
    _et_level=$(( 10 + (90 * _et_percent) / 100 ))
    _et_scale $_et_green "$_et_level"
    _et_fill "$_et_r" "$_et_g" "$_et_b"
}

# Blink bright for 10 s (3 ticks on / 3 ticks off), then hold a dim result colour.
_et_result() {
    _et_ticks=$1
    shift
    if [ "$_et_ticks" -lt "$_et_result_bright_ticks" ]; then
        if [ $(( (_et_ticks / 3) % 2 )) -eq 1 ]; then
            _et_fill 0 0 0
        else
            _et_fill "$@"
        fi
        return
    fi
    _et_scale "$1" "$2" "$3" "$_et_result_dim_percent"
    _et_fill "$_et_r" "$_et_g" "$_et_b"
}

led_render() {
    _et_state=$1
    _et_progress=${2:-0}
    _et_ticks=${3:-0}

    case "$_et_state" in
        boot)
            if [ "$LED_COUNT" -eq 1 ]; then
                _et_breathe "$_et_ticks" $_et_blue
            else
                _et_ring_boot "$_et_ticks"
            fi
            ;;
        idle)
            _et_idle_pulse "$_et_ticks"
            ;;
        fsck)
            _et_fill $_et_white
            ;;
        busy)
            if [ "$_et_progress" -gt 0 ] 2>/dev/null; then
                if [ "$LED_COUNT" -eq 1 ]; then
                    _et_single_progress "$_et_progress"
                else
                    _et_ring_progress "$_et_progress"
                fi
            elif [ "$LED_COUNT" -eq 1 ]; then
                _et_breathe "$_et_ticks" $_et_green
            else
                _et_ring_spinner "$_et_ticks" $_et_green
            fi
            ;;
        sideload)
            if [ "$LED_COUNT" -eq 1 ]; then
                _et_breathe "$_et_ticks" $_et_purple
            else
                _et_ring_spinner "$_et_ticks" $_et_purple
            fi
            ;;
        success)
            _et_result "$_et_ticks" $_et_green
            ;;
        error)
            _et_result "$_et_ticks" $_et_red
            ;;
        *)
            _et_fill 0 0 0
            ;;
    esac
}
