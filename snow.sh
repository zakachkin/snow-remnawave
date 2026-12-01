#!/usr/bin/env bash
set -euo pipefail

container="${SNOW_REMNAWAVE_CONTAINER:-remnawave-subscription-page}"
index_path="/opt/app/frontend/index.html"
backup_path="/opt/app/frontend/index.html.snow-remnawave.bak"
expected_image="zakachkin/subscription-page"
action="${1:-install}"

die() {
    echo "ERROR: $*" >&2
    exit 1
}

require_container() {
    command -v docker >/dev/null 2>&1 || die "docker не найден"

    if ! docker inspect "$container" >/dev/null 2>&1; then
        die "Контейнер '$container' не найден"
    fi

    if [[ "$(docker inspect -f '{{.State.Running}}' "$container" 2>/dev/null)" != "true" ]]; then
        die "Контейнер '$container' не запущен"
    fi

    if ! docker exec "$container" sh -lc "test -f '$index_path'"; then
        die "В контейнере нет $index_path"
    fi

    local image
    image="$(docker inspect -f '{{.Config.Image}}' "$container" 2>/dev/null || true)"
    if [[ -n "$image" && "$image" != "$expected_image"* ]]; then
        echo "WARN: контейнер использует образ '$image', ожидался '$expected_image:*'" >&2
    fi
}

restart_container() {
    docker restart "$container" >/dev/null
    echo "OK: контейнер '$container' перезапущен"
}

install_snow() {
    require_container

    if docker exec "$container" sh -lc "grep -q 'snow-remnawave:style:start' '$index_path'"; then
        if docker exec "$container" sh -lc "test -f '$backup_path'"; then
            echo "INFO: найдена установленная версия, обновляю праздничное оформление"
            docker exec "$container" sh -lc "cp '$backup_path' '$index_path'"
        else
            die "Снег уже установлен, но резервная копия отсутствует. Пересоздай контейнер из образа и запусти установку заново."
        fi
    fi

    local work_dir original_file patched_file style_file script_file
    work_dir="$(mktemp -d)"
    trap "rm -rf -- '$work_dir'" EXIT

    original_file="$work_dir/index.html"
    patched_file="$work_dir/index.patched.html"
    style_file="$work_dir/snow-style.html"
    script_file="$work_dir/snow-script.html"

    docker cp "$container:$index_path" "$original_file"

    cat > "$style_file" <<'HTML'
        <!-- snow-remnawave:style:start -->
        <style id="snow-remnawave-style">
            #snow-remnawave {
                position: fixed;
                inset: 0;
                pointer-events: none;
                overflow: hidden;
                z-index: 100;
            }

            #snow-remnawave.snow-remnawave-intro-active {
                pointer-events: auto;
            }

            #snow-remnawave .snow-remnawave-flake {
                position: absolute;
                top: -8vh;
                z-index: 2;
                color: rgba(255,255,255,.96);
                font-size: var(--snow-size);
                line-height: 1;
                opacity: var(--snow-opacity);
                text-shadow: 0 0 5px rgba(255,255,255,.32);
                will-change: transform, margin-left;
                animation:
                    snow-remnawave-fall var(--snow-fall) linear infinite,
                    snow-remnawave-sway var(--snow-sway) ease-in-out infinite;
            }

            #snow-remnawave .snow-remnawave-flake.dot {
                width: var(--snow-size);
                height: var(--snow-size);
                color: transparent;
                background: rgba(255,255,255,.92);
                border-radius: 50%;
                box-shadow: 0 0 4px rgba(255,255,255,.25);
            }

            #snow-remnawave .snow-remnawave-snowbank {
                position: absolute;
                left: -5%;
                right: -5%;
                bottom: -13px;
                z-index: 5;
                height: 64px;
                overflow: hidden;
                filter: drop-shadow(0 -2px 4px rgba(159,198,226,.18));
            }

            #snow-remnawave .snow-remnawave-snowbank::after {
                content: "";
                position: absolute;
                left: 0;
                right: 0;
                bottom: -1px;
                height: 32px;
                background: linear-gradient(to bottom, rgba(250,253,255,.98), rgba(235,245,252,.98));
                box-shadow: inset 0 5px 10px rgba(207,228,242,.2);
            }

            #snow-remnawave .snow-remnawave-drift {
                position: absolute;
                bottom: 18px;
                border-radius: 50% 50% 44% 46% / 78% 78% 28% 30%;
                background: radial-gradient(
                    ellipse at 34% 26%,
                    rgba(255,255,255,1) 0 34%,
                    rgba(247,251,255,.99) 62%,
                    rgba(226,239,248,.96) 100%
                );
                box-shadow:
                    inset 0 -7px 12px rgba(194,219,237,.2),
                    0 -1px 2px rgba(255,255,255,.7);
            }

            #snow-remnawave .snow-remnawave-drift.d1 { left:-3%; width:30%; height:34px; transform:rotate(-1.5deg); }
            #snow-remnawave .snow-remnawave-drift.d2 { left:18%; width:31%; height:42px; bottom:15px; transform:rotate(1deg); }
            #snow-remnawave .snow-remnawave-drift.d3 { left:42%; width:27%; height:31px; bottom:20px; transform:rotate(-1deg); }
            #snow-remnawave .snow-remnawave-drift.d4 { left:61%; width:28%; height:45px; bottom:14px; transform:rotate(1.6deg); }
            #snow-remnawave .snow-remnawave-drift.d5 { left:82%; width:24%; height:35px; bottom:18px; transform:rotate(-1.2deg); }

            /* Permanent Kremlin-style chimes */
            #snow-remnawave .snow-remnawave-chimes {
                position: absolute;
                top: 8px;
                right: -10px;
                z-index: 7;
                width: 164px;
                text-align: center;
                filter: drop-shadow(0 7px 8px rgba(0,0,0,.4));
                transition: opacity .16s ease;
            }

            #snow-remnawave .snow-remnawave-clock {
                position: relative;
                width: 112px;
                height: 112px;
                margin: 0 auto;
                border: 5px solid #d5b04a;
                border-radius: 50%;
                background:
                    radial-gradient(circle at 50% 50%, rgba(18,19,16,.1) 0 55%, rgba(0,0,0,.28) 100%),
                    linear-gradient(150deg,#20231d 0%,#11140f 58%,#080a07 100%);
                box-shadow:
                    0 0 0 2px #6f5519,
                    0 0 0 4px rgba(198,155,48,.22),
                    inset 0 0 18px rgba(0,0,0,.7),
                    inset 0 0 0 2px rgba(255,224,124,.08);
            }

            #snow-remnawave .snow-remnawave-clock::before {
                content:"";
                position:absolute;
                inset:8px;
                border:1px solid rgba(220,183,77,.58);
                border-radius:50%;
            }

            #snow-remnawave .snow-remnawave-clock::after {
                content:"";
                position:absolute;
                left:50%;
                top:50%;
                width:8px;
                height:8px;
                margin:-4px;
                border-radius:50%;
                background:#d3aa43;
                box-shadow:0 0 0 2px #5f4817;
                z-index:6;
            }

            #snow-remnawave .snow-remnawave-numeral {
                position:absolute;
                z-index:3;
                color:#e4c15b;
                font-family:"Times New Roman",Georgia,serif;
                font-size:11px;
                font-weight:700;
                line-height:1;
                text-shadow:0 1px 2px rgba(0,0,0,.95);
                transform:translate(-50%,-50%);
            }

            #snow-remnawave .n12 { left:50%; top:11%; }
            #snow-remnawave .n1  { left:70%; top:16%; }
            #snow-remnawave .n2  { left:84%; top:30%; }
            #snow-remnawave .n3  { left:90%; top:50%; }
            #snow-remnawave .n4  { left:84%; top:70%; }
            #snow-remnawave .n5  { left:70%; top:84%; }
            #snow-remnawave .n6  { left:50%; top:89%; }
            #snow-remnawave .n7  { left:30%; top:84%; }
            #snow-remnawave .n8  { left:16%; top:70%; }
            #snow-remnawave .n9  { left:10%; top:50%; }
            #snow-remnawave .n10 { left:16%; top:30%; }
            #snow-remnawave .n11 { left:30%; top:16%; }

            #snow-remnawave .snow-remnawave-hand {
                position:absolute;
                left:50%;
                bottom:50%;
                transform-origin:50% 100%;
                border-radius:999px;
                z-index:5;
            }

            #snow-remnawave .snow-remnawave-hand.hour {
                width:4px;
                height:27px;
                margin-left:-2px;
                background:linear-gradient(to top,#9f7a20,#e4c15b);
            }

            #snow-remnawave .snow-remnawave-hand.minute {
                width:3px;
                height:38px;
                margin-left:-1.5px;
                background:linear-gradient(to top,#9f7a20,#e4c15b);
            }

            #snow-remnawave .snow-remnawave-hand.second {
                width:1px;
                height:41px;
                margin-left:-.5px;
                background:#d42d36;
            }

            #snow-remnawave .snow-remnawave-countdown {
                width:132px;
                box-sizing:border-box;
                margin:8px auto 0;
                padding:8px 7px 9px;
                border:1px solid rgba(220,183,77,.42);
                border-radius:8px;
                background:rgba(7,11,8,.78);
                color:#f3ead0;
                font-family:Arial,sans-serif;
                font-size:11px;
                font-weight:700;
                line-height:1.24;
                text-align:center;
                text-shadow:0 1px 2px rgba(0,0,0,.8);
                box-shadow:0 3px 7px rgba(0,0,0,.26);
            }

            #snow-remnawave .snow-remnawave-countdown strong {
                display:block;
                margin-top:3px;
                color:#e7c55e;
                font-size:16px;
                line-height:1.1;
            }

            html.snow-remnawave-modal-open #snow-remnawave .snow-remnawave-chimes,
            html.snow-remnawave-modal-open #snow-remnawave .snow-remnawave-snowbank {
                opacity:0;
            }

            /* Blocking five-second intro */
            #snow-remnawave .snow-remnawave-intro {
                position:absolute;
                inset:0;
                z-index:50;
                pointer-events:none;
                overflow:hidden;
                background:rgba(4,8,12,.16);
                backdrop-filter:blur(1px);
                -webkit-backdrop-filter:blur(1px);
                opacity:1;
                visibility:visible;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing {
                pointer-events:auto;
                animation:snow-remnawave-intro-out .45s ease 5.05s forwards;
            }

            #snow-remnawave .snow-remnawave-santa {
                position:absolute;
                left:50%;
                top:50%;
                z-index:52;
                width:190px;
                height:220px;
                transform:translate(-50%,-50%);
                transform-origin:50% 85%;
                filter:drop-shadow(0 9px 10px rgba(0,0,0,.35));
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .snow-remnawave-santa {
                animation:
                    snow-remnawave-santa-enter 1.45s cubic-bezier(.2,.8,.2,1) forwards,
                    snow-remnawave-santa-bob .5s ease-in-out 1.45s 2 alternate;
            }

            #snow-remnawave .snow-remnawave-santa-art {
                width:100%;
                height:100%;
                display:block;
                overflow:visible;
                transform-box:fill-box;
                transform-origin:50% 78%;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .snow-remnawave-santa-art {
                animation:snow-remnawave-santa-life 3.9s ease-in-out 1.35s both;
            }

            #snow-remnawave .snow-remnawave-arm-left,
            #snow-remnawave .snow-remnawave-arm-right,
            #snow-remnawave .snow-remnawave-boot-left,
            #snow-remnawave .snow-remnawave-boot-right,
            #snow-remnawave .snow-remnawave-eye {
                transform-box:fill-box;
            }

            #snow-remnawave .snow-remnawave-arm-left {
                transform-origin:88% 12%;
            }

            #snow-remnawave .snow-remnawave-arm-right {
                transform-origin:12% 12%;
            }

            #snow-remnawave .snow-remnawave-boot-left,
            #snow-remnawave .snow-remnawave-boot-right,
            #snow-remnawave .snow-remnawave-eye {
                transform-origin:50% 50%;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .snow-remnawave-arm-left {
                animation:snow-remnawave-arm-left .36s ease-in-out 0s 4 alternate;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .snow-remnawave-arm-right {
                animation:snow-remnawave-arm-right .36s ease-in-out 0s 4 alternate;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .snow-remnawave-boot-left {
                animation:snow-remnawave-step-left .36s ease-in-out 0s 4 alternate;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .snow-remnawave-boot-right {
                animation:snow-remnawave-step-right .36s ease-in-out 0s 4 alternate;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .snow-remnawave-eye {
                animation:snow-remnawave-blink 1.65s ease-in-out 1.25s 3;
            }

            #snow-remnawave .snow-remnawave-santa-glass {
                transform-box:fill-box;
                transform-origin:50% 100%;
                animation:snow-remnawave-drink 1.55s ease-in-out 1.75s forwards;
            }

            #snow-remnawave .snow-remnawave-santa-bottle,
            #snow-remnawave .snow-remnawave-santa-glass {
                opacity:1;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .snow-remnawave-santa-bottle {
                opacity:0;
                animation:snow-remnawave-prop-in .15s linear 1.45s forwards;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .snow-remnawave-santa-glass {
                opacity:0;
                animation:
                    snow-remnawave-prop-in .15s linear 1.45s forwards,
                    snow-remnawave-drink 1.55s ease-in-out 1.75s forwards;
            }

            #snow-remnawave .snow-remnawave-pop {
                position:absolute;
                left:calc(50% + 50px);
                top:calc(50% - 86px);
                z-index:54;
                font-size:36px;
                opacity:0;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .snow-remnawave-pop {
                animation:snow-remnawave-pop .5s ease-out 3.15s forwards;
            }

            #snow-remnawave .snow-remnawave-firework {
                position:absolute;
                z-index:55;
                width:6px;
                height:6px;
            }

            #snow-remnawave .snow-remnawave-firework-particle {
                position:absolute;
                left:0;
                top:0;
                width:5px;
                height:5px;
                border-radius:50%;
                background:var(--firework-color);
                box-shadow:0 0 8px var(--firework-color);
                opacity:0;
                animation:none;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .snow-remnawave-firework-particle {
                animation:snow-remnawave-firework 1.15s ease-out var(--firework-delay) forwards;
            }

            @keyframes snow-remnawave-santa-enter {
                0% {
                    left:0;
                    transform:translate(-125%,-50%) rotate(-7deg);
                }
                72% {
                    left:50%;
                    transform:translate(-55%,-50%) rotate(2deg);
                }
                100% {
                    left:50%;
                    transform:translate(-50%,-50%) rotate(0deg);
                }
            }

            @keyframes snow-remnawave-santa-bob {
                from { margin-top:0; }
                to { margin-top:-8px; }
            }

            @keyframes snow-remnawave-arm-left {
                from { transform:rotate(18deg); }
                to { transform:rotate(-18deg); }
            }

            @keyframes snow-remnawave-arm-right {
                from { transform:rotate(-18deg); }
                to { transform:rotate(18deg); }
            }

            @keyframes snow-remnawave-step-left {
                from { transform:translateY(0) rotate(0deg); }
                to { transform:translateY(-8px) rotate(-7deg); }
            }

            @keyframes snow-remnawave-step-right {
                from { transform:translateY(-8px) rotate(7deg); }
                to { transform:translateY(0) rotate(0deg); }
            }

            @keyframes snow-remnawave-blink {
                0%,42%,48%,100% { transform:scaleY(1); }
                45% { transform:scaleY(.08); }
            }

            @keyframes snow-remnawave-santa-life {
                0% { transform:translateY(0) rotate(0deg) scale(1); }
                12% { transform:translateY(-3px) rotate(-1.5deg) scale(1.01); }
                24% { transform:translateY(1px) rotate(.8deg) scale(1); }
                38% { transform:translateY(-2px) rotate(-.8deg) scale(1.01); }
                53% { transform:translateY(2px) rotate(1deg) scale(.995); }
                68% { transform:translateY(0) rotate(0deg) scale(1); }
                82% { transform:translateY(-7px) rotate(-3deg) scale(1.045); }
                89% { transform:translateY(2px) rotate(2.5deg) scale(.985); }
                95% { transform:translateY(-2px) rotate(-1deg) scale(1.015); }
                100% { transform:translateY(0) rotate(0deg) scale(1); }
            }

            @keyframes snow-remnawave-prop-in {
                to { opacity:1; }
            }

            @keyframes snow-remnawave-drink {
                0% { transform:translate(0,0) rotate(0deg); }
                24% { transform:translate(-18px,-25px) rotate(-18deg); }
                46% { transform:translate(-31px,-44px) rotate(-38deg); }
                64% { transform:translate(-34px,-47px) rotate(-48deg); }
                78% { transform:translate(-25px,-34px) rotate(-28deg); }
                100% { transform:translate(0,0) rotate(0deg); }
            }

            @keyframes snow-remnawave-pop {
                0% { opacity:0; transform:scale(.4) rotate(-12deg); }
                35% { opacity:1; transform:scale(1.2) rotate(7deg); }
                100% { opacity:0; transform:translate(22px,-18px) scale(.85) rotate(18deg); }
            }

            @keyframes snow-remnawave-firework {
                0% { opacity:0; transform:translate(0,0) scale(.4); }
                12% { opacity:1; }
                75% { opacity:1; }
                100% {
                    opacity:0;
                    transform:translate(var(--firework-x),var(--firework-y)) scale(.8);
                }
            }

            @keyframes snow-remnawave-intro-out {
                to { opacity:0; visibility:hidden; }
            }

            @keyframes snow-remnawave-fall {
                to { transform:translate3d(0,118vh,0); }
            }

            @keyframes snow-remnawave-sway {
                0%,100% { margin-left:0; }
                50% { margin-left:var(--snow-drift); }
            }

            @media (max-width:600px) {
                #snow-remnawave .snow-remnawave-snowbank {
                    height:46px;
                    bottom:-11px;
                }
                #snow-remnawave .snow-remnawave-drift.d1 { height:24px; }
                #snow-remnawave .snow-remnawave-drift.d2 { height:30px; bottom:14px; }
                #snow-remnawave .snow-remnawave-drift.d3 { height:22px; bottom:18px; }
                #snow-remnawave .snow-remnawave-drift.d4 { height:32px; bottom:13px; }
                #snow-remnawave .snow-remnawave-drift.d5 { height:25px; }

                #snow-remnawave .snow-remnawave-chimes {
                    top:4px;
                    right:-12px;
                    transform:scale(.82);
                    transform-origin:100% 0;
                }

                #snow-remnawave .snow-remnawave-santa {
                    width:160px;
                    height:190px;
                }

                @keyframes snow-remnawave-santa-enter {
                    0% {
                        left:0;
                        transform:translate(-125%,-50%) rotate(-7deg);
                    }
                    72% {
                        left:50%;
                        transform:translate(-55%,-50%) rotate(2deg);
                    }
                    100% {
                        left:50%;
                        transform:translate(-50%,-50%) rotate(0deg);
                    }
                }
            }

            @media (prefers-reduced-motion:reduce) {
                #snow-remnawave .snow-remnawave-flake {
                    animation:none;
                }
            }
        </style>
        <!-- snow-remnawave:style:end -->
HTML

    cat > "$script_file" <<'HTML'
        <!-- snow-remnawave:script:start -->
        <div id="snow-remnawave" aria-hidden="true">
            <div class="snow-remnawave-snowbank">
                <span class="snow-remnawave-drift d1"></span>
                <span class="snow-remnawave-drift d2"></span>
                <span class="snow-remnawave-drift d3"></span>
                <span class="snow-remnawave-drift d4"></span>
                <span class="snow-remnawave-drift d5"></span>
            </div>

            <div class="snow-remnawave-chimes">
                <div class="snow-remnawave-clock">
                    <span class="snow-remnawave-numeral n12">XII</span>
                    <span class="snow-remnawave-numeral n1">I</span>
                    <span class="snow-remnawave-numeral n2">II</span>
                    <span class="snow-remnawave-numeral n3">III</span>
                    <span class="snow-remnawave-numeral n4">IV</span>
                    <span class="snow-remnawave-numeral n5">V</span>
                    <span class="snow-remnawave-numeral n6">VI</span>
                    <span class="snow-remnawave-numeral n7">VII</span>
                    <span class="snow-remnawave-numeral n8">VIII</span>
                    <span class="snow-remnawave-numeral n9">IX</span>
                    <span class="snow-remnawave-numeral n10">X</span>
                    <span class="snow-remnawave-numeral n11">XI</span>
                    <span class="snow-remnawave-hand hour"></span>
                    <span class="snow-remnawave-hand minute"></span>
                    <span class="snow-remnawave-hand second"></span>
                </div>
                <div class="snow-remnawave-countdown">
                    <span id="snow-remnawave-label">До Нового года осталось</span>
                    <strong id="snow-remnawave-days">—</strong>
                </div>
            </div>

            <div class="snow-remnawave-intro" id="snow-remnawave-intro">
                <div class="snow-remnawave-santa">
                    <svg class="snow-remnawave-santa-art" viewBox="0 0 190 220" xmlns="http://www.w3.org/2000/svg" aria-hidden="true">
                        <ellipse cx="92" cy="204" rx="58" ry="10" fill="rgba(0,0,0,.18)"/>
                        <path d="M56 96 C55 72 69 55 94 55 C119 55 135 73 133 98 L144 170 C145 191 127 203 94 203 C61 203 43 191 45 170 Z" fill="#c91f2d"/>
                        <path d="M54 102 C70 91 118 91 136 102 L132 116 C111 107 78 107 58 116 Z" fill="#fffaf0"/>
                        <circle cx="94" cy="70" r="32" fill="#f3c9a7"/>
                        <path d="M56 64 C63 30 88 20 119 35 L137 62 C122 55 107 52 91 53 C77 54 67 58 56 64 Z" fill="#c91f2d"/>
                        <path d="M58 62 C77 52 111 49 136 61 L132 72 C108 64 79 65 61 74 Z" fill="#fffaf0"/>
                        <circle cx="136" cy="44" r="11" fill="#fffaf0"/>
                        <circle class="snow-remnawave-eye" cx="82" cy="68" r="3" fill="#26221f"/>
                        <circle class="snow-remnawave-eye" cx="105" cy="68" r="3" fill="#26221f"/>
                        <path d="M88 79 Q94 84 100 79" fill="none" stroke="#9e4f43" stroke-width="2.5" stroke-linecap="round"/>
                        <path d="M63 84 C68 123 119 127 128 86 C119 95 108 99 95 99 C81 99 70 94 63 84 Z" fill="#fffdf8"/>
                        <path d="M70 87 C72 73 83 80 94 87 C105 79 117 74 120 88 C110 86 103 91 94 93 C85 91 79 86 70 87 Z" fill="#fffdf8"/>
                        <g class="snow-remnawave-arm-left">
                            <path d="M51 114 C30 120 25 144 37 157 C42 162 48 158 51 152 L62 127 Z" fill="#c91f2d"/>
                            <circle cx="35" cy="157" r="10" fill="#fffaf0"/>
                        </g>
                        <g class="snow-remnawave-arm-right">
                            <path d="M133 114 C154 119 164 138 155 154 C151 161 143 159 139 153 L126 128 Z" fill="#c91f2d"/>
                            <circle cx="157" cy="156" r="10" fill="#fffaf0"/>
                        </g>
                        <g class="snow-remnawave-boot-left">
                            <rect x="61" y="184" width="25" height="17" rx="6" fill="#1e1e22"/>
                        </g>
                        <g class="snow-remnawave-boot-right">
                            <rect x="104" y="184" width="25" height="17" rx="6" fill="#1e1e22"/>
                        </g>
                        <rect x="55" y="163" width="78" height="12" rx="6" fill="#26262b"/>
                        <rect x="89" y="161" width="14" height="16" rx="2" fill="#e0b84c"/>

                        <g class="snow-remnawave-santa-bottle">
                            <rect x="22" y="112" width="18" height="52" rx="7" fill="#1f7c45" transform="rotate(-18 31 138)"/>
                            <rect x="27" y="101" width="9" height="18" rx="3" fill="#d8b45a" transform="rotate(-18 31 110)"/>
                            <rect x="23" y="131" width="16" height="13" rx="2" fill="#efe0a5" transform="rotate(-18 31 138)"/>
                        </g>

                        <g class="snow-remnawave-santa-glass">
                            <path d="M145 108 L171 108 L166 130 Q158 142 150 130 Z" fill="rgba(255,255,255,.35)" stroke="#fff" stroke-width="2"/>
                            <path d="M151 119 L165 119 L163 129 Q158 135 153 129 Z" fill="#f4d45f"/>
                            <path d="M158 136 L158 151" stroke="#fff" stroke-width="2"/>
                            <path d="M151 153 L165 153" stroke="#fff" stroke-width="2" stroke-linecap="round"/>
                        </g>
                    </svg>
                </div>
                <span class="snow-remnawave-pop">✨</span>
            </div>
        </div>

        <script id="snow-remnawave-script">
            (() => {
                const container = document.getElementById('snow-remnawave');
                if (!container || container.dataset.ready === '1') return;
                container.dataset.ready = '1';

                const count = Math.min(90, Math.max(38, Math.floor(window.innerWidth / 18)));
                const shapes = ['❄','❅','✻','✼'];

                for (let i = 0; i < count; i += 1) {
                    const flake = document.createElement('span');
                    const isDot = Math.random() < 0.42;
                    const size = (Math.random() * (isDot ? 5 : 12) + (isDot ? 2 : 7)).toFixed(2);
                    flake.className = 'snow-remnawave-flake ' + (isDot ? 'dot' : 'shape');
                    flake.textContent = isDot ? '' : shapes[Math.floor(Math.random() * shapes.length)];
                    flake.style.setProperty('--snow-size', size + 'px');
                    flake.style.setProperty('--snow-fall', (Math.random()*10+8).toFixed(2) + 's');
                    flake.style.setProperty('--snow-sway', (Math.random()*6+3).toFixed(2) + 's');
                    flake.style.setProperty('--snow-opacity', (Math.random()*.48+.38).toFixed(2));
                    flake.style.setProperty('--snow-drift', (Math.random()*54-27).toFixed(2) + 'px');
                    flake.style.left = (Math.random()*100).toFixed(2) + 'vw';
                    flake.style.animationDelay = (Math.random()*-20).toFixed(2) + 's';
                    container.appendChild(flake);
                }

                const hourHand = container.querySelector('.snow-remnawave-hand.hour');
                const minuteHand = container.querySelector('.snow-remnawave-hand.minute');
                const secondHand = container.querySelector('.snow-remnawave-hand.second');
                const daysLabel = document.getElementById('snow-remnawave-days');
                const textLabel = document.getElementById('snow-remnawave-label');
                const userTimeZone = Intl.DateTimeFormat().resolvedOptions().timeZone || 'UTC';

                const timeFormatter = new Intl.DateTimeFormat('ru-RU', {
                    timeZone:userTimeZone,
                    hour:'2-digit',
                    minute:'2-digit',
                    second:'2-digit',
                    hourCycle:'h23'
                });

                const dateFormatter = new Intl.DateTimeFormat('en-CA', {
                    timeZone:userTimeZone,
                    year:'numeric',
                    month:'2-digit',
                    day:'2-digit'
                });

                const partsToObject = (parts) => {
                    const result = {};
                    for (const part of parts) {
                        if (part.type !== 'literal') result[part.type] = part.value;
                    }
                    return result;
                };

                const pluralDays = (days) => {
                    const mod10 = days % 10;
                    const mod100 = days % 100;
                    if (mod10 === 1 && mod100 !== 11) return 'день';
                    if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) return 'дня';
                    return 'дней';
                };

                const updateClock = () => {
                    const now = new Date();
                    const p = partsToObject(timeFormatter.formatToParts(now));
                    const h = Number(p.hour || 0) % 12;
                    const m = Number(p.minute || 0);
                    const s = Number(p.second || 0);
                    if (hourHand) hourHand.style.transform = 'rotate(' + (h*30 + m*.5) + 'deg)';
                    if (minuteHand) minuteHand.style.transform = 'rotate(' + (m*6 + s*.1) + 'deg)';
                    if (secondHand) secondHand.style.transform = 'rotate(' + (s*6) + 'deg)';
                };

                const updateCountdown = () => {
                    const now = new Date();
                    const p = partsToObject(dateFormatter.formatToParts(now));
                    const year = Number(p.year);
                    const month = Number(p.month);
                    const day = Number(p.day);

                    if (month === 1 && day === 1) {
                        if (textLabel) textLabel.textContent = 'С Новым годом!';
                        if (daysLabel) daysLabel.textContent = '';
                        return;
                    }

                    const todayUtc = Date.UTC(year, month - 1, day);
                    const targetUtc = Date.UTC(year + 1, 0, 1);
                    const days = Math.ceil((targetUtc - todayUtc) / 86400000);
                    if (textLabel) textLabel.textContent = 'До Нового года осталось';
                    if (daysLabel) daysLabel.textContent = days + ' ' + pluralDays(days);
                };

                updateClock();
                updateCountdown();
                window.setInterval(updateClock, 1000);
                window.setInterval(updateCountdown, 60000);

                const intro = document.getElementById('snow-remnawave-intro');
                let introStarted = false;

                const makeFirework = (left, top, delay, colors) => {
                    if (!intro) return;
                    const burst = document.createElement('div');
                    burst.className = 'snow-remnawave-firework';
                    burst.style.left = left;
                    burst.style.top = top;

                    const particles = 20;
                    for (let i = 0; i < particles; i += 1) {
                        const particle = document.createElement('span');
                        const angle = (Math.PI * 2 * i) / particles;
                        const distance = 48 + Math.random() * 48;
                        const x = Math.cos(angle) * distance;
                        const y = Math.sin(angle) * distance;
                        particle.className = 'snow-remnawave-firework-particle';
                        particle.style.setProperty('--firework-x', x.toFixed(1) + 'px');
                        particle.style.setProperty('--firework-y', y.toFixed(1) + 'px');
                        particle.style.setProperty('--firework-delay', delay + 's');
                        particle.style.setProperty('--firework-color', colors[i % colors.length]);
                        burst.appendChild(particle);
                    }
                    intro.appendChild(burst);
                };

                const startIntro = () => {
                    if (introStarted || !intro) return;
                    introStarted = true;

                    makeFirework('24%','26%',3.35,['#ffd75a','#ff6b6b','#fff1a8']);
                    makeFirework('76%','24%',3.55,['#69d2ff','#ffffff','#9d8cff']);
                    makeFirework('52%','17%',3.75,['#ff89c7','#ffe56b','#ffffff']);

                    container.classList.add('snow-remnawave-intro-active');

                    window.requestAnimationFrame(() => {
                        window.requestAnimationFrame(() => {
                            intro.classList.add('is-playing');
                        });
                    });

                    window.setTimeout(() => {
                        const santa = intro.querySelector('.snow-remnawave-santa');
                        if (santa) santa.style.filter =
                            'drop-shadow(0 10px 12px rgba(0,0,0,.4)) brightness(1.08)';
                    }, 3300);

                    window.setTimeout(() => {
                        if (intro) intro.remove();
                        container.classList.remove('snow-remnawave-intro-active');
                    }, 5550);
                };

                if (document.readyState === 'complete') {
                    window.setTimeout(startIntro, 250);
                } else {
                    window.addEventListener('load', () => {
                        window.setTimeout(startIntro, 250);
                    }, { once:true });
                }

                window.addEventListener('pageshow', () => {
                    window.setTimeout(startIntro, 250);
                }, { once:true });

                const syncModalState = () => {
                    const modalOpen = Boolean(
                        document.querySelector('[role="dialog"], .mantine-Modal-content, .mantine-Drawer-content')
                    );
                    document.documentElement.classList.toggle('snow-remnawave-modal-open', modalOpen);
                };

                const observer = new MutationObserver(syncModalState);
                observer.observe(document.body, { childList:true, subtree:true });
                syncModalState();
            })();
        </script>
        <!-- snow-remnawave:script:end -->
HTML

    if ! awk -v style_file="$style_file" -v script_file="$script_file" '
        function emit(file, line) {
            while ((getline line < file) > 0) print line
            close(file)
        }

        /<\/head>/ && !style_done {
            emit(style_file)
            style_done = 1
        }

        /<\/body>/ && !script_done {
            emit(script_file)
            script_done = 1
        }

        { print }

        END {
            if (!style_done || !script_done) exit 42
        }
    ' "$original_file" > "$patched_file"; then
        die "Не удалось найти </head> или </body> в текущем index.html"
    fi

    docker exec "$container" sh -lc "cp '$index_path' '$backup_path'"
    docker cp "$patched_file" "$container:$index_path"

    if ! docker exec "$container" sh -lc "grep -q 'snow-remnawave:style:start' '$index_path' && grep -q 'snow-remnawave:script:start' '$index_path'"; then
        docker exec "$container" sh -lc "cp '$backup_path' '$index_path'"
        die "Проверка установленного патча не прошла; исходный index.html восстановлен"
    fi

    restart_container
    echo "OK: снег установлен поверх текущего шаблона $expected_image"
}

remove_snow() {
    require_container

    if docker exec "$container" sh -lc "test -f '$backup_path'"; then
        docker exec "$container" sh -lc "cp '$backup_path' '$index_path' && rm -f '$backup_path'"
        restart_container
        echo "OK: исходный index.html восстановлен"
        exit 0
    fi

    if ! docker exec "$container" sh -lc "grep -q 'snow-remnawave:' '$index_path'"; then
        echo "OK: снег не установлен"
        exit 0
    fi

    die "Найдены маркеры snow-remnawave, но резервная копия отсутствует. Пересоздай контейнер из образа и запусти установку заново."
}

show_status() {
    require_container

    if docker exec "$container" sh -lc "grep -q 'snow-remnawave:style:start' '$index_path' && grep -q 'snow-remnawave:script:start' '$index_path'"; then
        echo "installed"
    else
        echo "not installed"
    fi
}

case "$action" in
    install)
        install_snow
        ;;
    remove|uninstall)
        remove_snow
        ;;
    status)
        show_status
        ;;
    *)
        echo "Использование: $0 [install|remove|status]" >&2
        exit 2
        ;;
esac
