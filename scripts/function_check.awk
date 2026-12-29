# Rough function length and complexity scan for Swift sources. It is not a parser: it counts brace depth and
# keyword tokens, so treat a report as a prompt to look, not as an exact measurement.
#
#   length:     lines from a `func` line to the line where its body's braces close
#   complexity: 1 + count of if, guard, for, while, case, catch, && , || and ??  inside the body
#
# Limits are passed as -v max_lines=N -v max_cc=N. Exit status is 1 when a limit is exceeded.
#
# Not measured: the ternary `?:`; `init`, subscripts, computed properties and closures (only `func` lines are
# measured). Keyword matches inside strings and comments are counted.

function count_open(s,  t) {
    t = s
    return gsub(/\{/, "{", t)
}

function count_close(s,  t) {
    t = s
    return gsub(/\}/, "}", t)
}

function decisions(s,  t, n) {
    t = s
    n = gsub(/(^|[^A-Za-z0-9_])(if|guard|for|while|case|catch)[^A-Za-z0-9_]/, "&", t)
    t = s
    n += gsub(/&&|\|\|/, "&", t)
    t = s
    n += gsub(/\?\?/, "&", t)
    return n
}

FNR == 1 {
    active = 0
    started = 0
}

/^[ \t]*((public|private|fileprivate|internal|static|final|override|mutating|nonmutating)[ \t]+)*func[ \t]/ {
    if (!active || !started) {
        active = 1
        started = 0
        depth = 0
        cc = 1
        start = FNR
        file_name = FILENAME
        functions++
    }
}

active && !started && /^[ \t]*\}/ {
    active = 0
    next
}

active {
    if (!started) {
        if (count_open($0) == 0) next
        started = 1
    }
    cc += decisions($0)
    depth += count_open($0) - count_close($0)
    if (depth <= 0) {
        len = FNR - start + 1
        if (len > max_len_seen) max_len_seen = len
        if (cc > max_cc_seen) max_cc_seen = cc
        if (len > max_lines) {
            printf "%s:%d: function is %d lines (limit %d)\n", file_name, start, len, max_lines
            bad = 1
        }
        if (cc > max_cc) {
            printf "%s:%d: complexity %d (limit %d)\n", file_name, start, cc, max_cc
            bad = 1
        }
        active = 0
    }
}

END {
    printf "function check: %d functions, longest %d lines, highest complexity %d\n", functions, max_len_seen, max_cc_seen
    if (bad) exit 1
}
