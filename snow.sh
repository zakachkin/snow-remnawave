#!/usr/bin/env bash
set -euo pipefail

container="${SNOW_REMNAWAVE_CONTAINER:-remnawave-subscription-page}"
index_path="${SNOW_REMNAWAVE_INDEX_PATH:-/opt/app/frontend/index.html}"
backup_path="${index_path}.snow-remnawave.bak"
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

            /* Blocking Ded Moroz scene */
            #snow-remnawave .snow-remnawave-intro {
                position:absolute;
                inset:0;
                z-index:50;
                pointer-events:none;
                overflow:hidden;
                background:rgba(4,8,12,.12);
                backdrop-filter:blur(.6px);
                -webkit-backdrop-filter:blur(.6px);
                opacity:1;
                visibility:visible;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing {
                pointer-events:auto;
                animation:snow-remnawave-intro-out .5s ease 10.2s forwards;
            }

            #snow-remnawave .dm-santa {
                position:absolute;
                left:-290px;
                bottom:22px;
                z-index:53;
                width:260px;
                height:360px;
                filter:drop-shadow(0 10px 12px rgba(0,0,0,.36));
                transform-origin:50% 100%;
            }

            #snow-remnawave .dm-santa-front {
                opacity:1;
            }

            #snow-remnawave .dm-santa-profile {
                left:calc(50% - 130px);
                opacity:0;
                transform:scaleX(.12);
                transform-origin:50% 92%;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-santa-front {
                animation:
                    dm-walk-in 3.5s linear forwards,
                    dm-front-turn .5s ease-in-out 4.45s forwards;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-santa-profile {
                animation:
                    dm-profile-turn .55s ease-in-out 4.55s forwards,
                    dm-profile-sway 1.65s ease-in-out 5.05s 1 both;
            }

            #snow-remnawave .dm-art {
                width:100%;
                height:100%;
                display:block;
                overflow:visible;
                transform-box:fill-box;
                transform-origin:50% 88%;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-art-front {
                animation:
                    dm-body-walk .7s cubic-bezier(.42,0,.58,1) 0s 5 both,
                    dm-tipsy-sway .9s ease-in-out 3.5s 1 alternate;
            }

            #snow-remnawave .dm-santa-front .dm-glass {
                display:none;
            }

            #snow-remnawave .dm-santa-front .dm-bottle {
                opacity:0;
                transform-box:fill-box;
                transform-origin:50% 50%;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-santa-front .dm-bottle {
                animation:dm-bottle-from-pocket .85s cubic-bezier(.2,.8,.25,1) 3.6s both;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-art-profile {
                animation:dm-profile-drink-body 1.75s ease-in-out 5.05s both;
            }

            #snow-remnawave .dm-profile-drink-arm,
            #snow-remnawave .dm-profile-bottle,
            #snow-remnawave .dm-profile-head {
                transform-box:fill-box;
            }

            #snow-remnawave .dm-profile-drink-arm {
                transform-origin:12% 10%;
            }

            #snow-remnawave .dm-profile-bottle {
                transform-origin:50% 8%;
            }

            #snow-remnawave .dm-profile-head {
                transform-origin:45% 78%;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-profile-drink-arm {
                animation:dm-profile-drink-arm 1.75s ease-in-out 5.05s both;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-profile-bottle {
                animation:dm-profile-bottle-tip 1.75s ease-in-out 5.05s both;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-profile-head {
                animation:dm-profile-head-drink 1.75s ease-in-out 5.05s both;
            }

            #snow-remnawave .dm-leg-left,
            #snow-remnawave .dm-leg-right,
            #snow-remnawave .dm-arm-left,
            #snow-remnawave .dm-arm-right,
            #snow-remnawave .dm-forearm-right,
            #snow-remnawave .dm-head,
            #snow-remnawave .dm-eye {
                transform-box:fill-box;
            }

            #snow-remnawave .dm-leg-left,
            #snow-remnawave .dm-leg-right {
                transform-origin:50% 0%;
            }

            #snow-remnawave .dm-arm-left {
                transform-origin:86% 12%;
            }

            #snow-remnawave .dm-arm-right {
                transform-origin:10% 10%;
            }

            #snow-remnawave .dm-forearm-right {
                transform-origin:10% 12%;
            }

            #snow-remnawave .dm-head {
                transform-origin:50% 80%;
            }

            #snow-remnawave .dm-eye {
                transform-origin:50% 50%;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-leg-left {
                animation:dm-step-left .7s cubic-bezier(.45,.05,.55,.95) 0s 5 both;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-leg-right {
                animation:dm-step-right .7s cubic-bezier(.45,.05,.55,.95) 0s 5 both;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-arm-left {
                animation:
                    dm-arm-left-walk .7s ease-in-out 0s 5 both,
                    dm-pocket-reach .85s ease-in-out 3.55s both;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-arm-right {
                animation:dm-arm-right-walk .7s ease-in-out 0s 5 both;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-forearm-right {
                animation:none;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-head {
                animation:dm-head-walk .7s ease-in-out 0s 5 both;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-eye {
                animation:dm-blink 1.35s ease-in-out .75s 4;
            }

            #snow-remnawave .dm-glass {
                opacity:1;
                transform-box:fill-box;
                transform-origin:50% 88%;
            }

            #snow-remnawave .dm-glass-liquid {
                transform-box:fill-box;
                transform-origin:50% 100%;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-glass {
                animation:dm-glass-tip 2.3s ease-in-out 4.15s both;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-glass-liquid {
                animation:dm-glass-drain 2.3s ease-in-out 4.15s both;
            }

            #snow-remnawave .dm-snow-puff {
                opacity:0;
                transform-box:fill-box;
                transform-origin:50% 50%;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-snow-puff-left {
                animation:dm-snow-puff .5s ease-out .22s 7;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-snow-puff-right {
                animation:dm-snow-puff .5s ease-out .47s 7;
            }

            #snow-remnawave .dm-rocket {
                position:absolute;
                left:calc(50% + 34px);
                bottom:118px;
                z-index:55;
                width:13px;
                height:30px;
                border-radius:8px 8px 4px 4px;
                background:linear-gradient(to bottom,#f5f5f5 0 42%,#c92b35 43% 100%);
                box-shadow:0 0 5px rgba(255,255,255,.55);
                opacity:0;
                transform:rotate(8deg);
            }

            #snow-remnawave .dm-rocket::before {
                content:"";
                position:absolute;
                left:-5px;
                bottom:3px;
                width:23px;
                height:9px;
                background:#c92b35;
                clip-path:polygon(0 100%,28% 0,72% 0,100% 100%);
            }

            #snow-remnawave .dm-rocket::after {
                content:"";
                position:absolute;
                left:3px;
                bottom:-18px;
                width:7px;
                height:20px;
                border-radius:50%;
                background:linear-gradient(to bottom,#fff3a1,#ff9a2f 48%,rgba(255,65,20,0));
                filter:drop-shadow(0 0 5px rgba(255,166,45,.8));
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-rocket {
                animation:dm-rocket-launch .95s cubic-bezier(.35,.05,.75,.45) 7.35s forwards;
            }

            #snow-remnawave .snow-remnawave-firework {
                position:absolute;
                z-index:56;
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
                box-shadow:0 0 9px var(--firework-color);
                opacity:0;
                animation:none;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .snow-remnawave-firework-particle {
                animation:snow-remnawave-firework 1.15s ease-out var(--firework-delay) forwards;
            }

            @keyframes dm-walk-in {
                /* Five visible human-like steps instead of one continuous slide. */
                0%   { left:-290px;                    transform:translateY(2px) rotate(-2deg); }
                6%   { left:calc(1.25% - 286px);       transform:translateY(0) rotate(-3.2deg); }
                13%  { left:calc(7% - 267.6px);        transform:translateY(-7px) rotate(-1deg); }
                20%  { left:calc(10% - 258px);         transform:translateY(1px) rotate(2.2deg); }

                26%  { left:calc(11.25% - 254px);      transform:translateY(0) rotate(3.2deg); }
                33%  { left:calc(17% - 235.6px);       transform:translateY(-7px) rotate(1deg); }
                40%  { left:calc(20% - 226px);         transform:translateY(1px) rotate(-2.2deg); }

                46%  { left:calc(21.25% - 222px);      transform:translateY(0) rotate(-3.2deg); }
                53%  { left:calc(27% - 203.6px);       transform:translateY(-7px) rotate(-1deg); }
                60%  { left:calc(30% - 194px);         transform:translateY(1px) rotate(2.2deg); }

                66%  { left:calc(31.25% - 190px);      transform:translateY(0) rotate(3.2deg); }
                73%  { left:calc(37% - 171.6px);       transform:translateY(-7px) rotate(1deg); }
                80%  { left:calc(40% - 162px);         transform:translateY(1px) rotate(-2.2deg); }

                86%  { left:calc(41.25% - 158px);      transform:translateY(0) rotate(-3.2deg); }
                93%  { left:calc(47% - 139.6px);       transform:translateY(-7px) rotate(-1deg); }
                100% { left:calc(50% - 130px);         transform:translateY(0) rotate(0deg); }
            }

            @keyframes dm-body-walk {
                0%   { transform:translate(-2px,1px) rotate(-1.4deg); }
                12%  { transform:translate(-4px,-1px) rotate(-2.2deg); }
                25%  { transform:translate(-2px,-5px) rotate(-1.2deg); }
                38%  { transform:translate(1px,-2px) rotate(.3deg); }
                50%  { transform:translate(3px,1px) rotate(1.5deg); }
                62%  { transform:translate(4px,-1px) rotate(2.2deg); }
                75%  { transform:translate(2px,-5px) rotate(1.1deg); }
                88%  { transform:translate(-1px,-2px) rotate(-.3deg); }
                100% { transform:translate(-2px,1px) rotate(-1.4deg); }
            }

            @keyframes dm-step-left {
                0%   { transform:translate(0,0) rotate(-8deg); }
                14%  { transform:translate(0,0) rotate(-6deg); }
                28%  { transform:translate(1px,-2px) rotate(2deg); }
                40%  { transform:translate(2px,-5px) rotate(10deg); }
                50%  { transform:translate(1px,-2px) rotate(6deg); }
                64%  { transform:translate(0,0) rotate(0deg); }
                78%  { transform:translate(-1px,0) rotate(-7deg); }
                100% { transform:translate(0,0) rotate(-8deg); }
            }

            @keyframes dm-step-right {
                0%   { transform:translate(1px,-2px) rotate(7deg); }
                14%  { transform:translate(0,0) rotate(1deg); }
                28%  { transform:translate(-1px,0) rotate(-7deg); }
                50%  { transform:translate(0,0) rotate(-8deg); }
                64%  { transform:translate(0,0) rotate(-5deg); }
                78%  { transform:translate(1px,-2px) rotate(3deg); }
                90%  { transform:translate(2px,-5px) rotate(10deg); }
                100% { transform:translate(1px,-2px) rotate(7deg); }
            }

            @keyframes dm-arm-left-walk {
                0%   { transform:rotate(-7deg); }
                25%  { transform:rotate(1deg); }
                50%  { transform:rotate(8deg); }
                75%  { transform:rotate(0deg); }
                100% { transform:rotate(-7deg); }
            }

            @keyframes dm-arm-right-walk {
                0%   { transform:rotate(7deg); }
                25%  { transform:rotate(0deg); }
                50%  { transform:rotate(-8deg); }
                75%  { transform:rotate(0deg); }
                100% { transform:rotate(7deg); }
            }

            @keyframes dm-head-walk {
                0%   { transform:translate(1px,0) rotate(1.2deg); }
                25%  { transform:translate(0,-1px) rotate(.2deg); }
                50%  { transform:translate(-1px,0) rotate(-1.3deg); }
                75%  { transform:translate(0,-1px) rotate(-.2deg); }
                100% { transform:translate(1px,0) rotate(1.2deg); }
            }

            @keyframes dm-pocket-reach {
                0%   { transform:rotate(-7deg); }
                35%  { transform:translate(24px,18px) rotate(18deg); }
                68%  { transform:translate(20px,12px) rotate(12deg); }
                100% { transform:translate(4px,-2px) rotate(-3deg); }
            }

            @keyframes dm-bottle-from-pocket {
                0%, 24% { opacity:0; transform:translate(72px,38px) rotate(28deg) scale(.72); }
                38%     { opacity:1; }
                72%     { opacity:1; transform:translate(18px,8px) rotate(5deg) scale(.94); }
                100%    { opacity:1; transform:translate(0,0) rotate(0deg) scale(1); }
            }

            @keyframes dm-front-turn {
                0%   { opacity:1; transform:translateY(0) scaleX(1); }
                55%  { opacity:1; transform:translateY(0) scaleX(.28); }
                100% { opacity:0; transform:translateY(0) scaleX(.08); }
            }

            @keyframes dm-profile-turn {
                0%   { opacity:0; transform:scaleX(.08); }
                35%  { opacity:1; transform:scaleX(.22); }
                100% { opacity:1; transform:scaleX(1); }
            }

            @keyframes dm-profile-sway {
                0%   { transform:translateY(0) rotate(-1.5deg); }
                30%  { transform:translateY(-2px) rotate(1deg); }
                62%  { transform:translateY(1px) rotate(-.8deg); }
                100% { transform:translateY(0) rotate(.6deg); }
            }

            @keyframes dm-profile-drink-body {
                0%   { transform:translateY(0) rotate(0deg); }
                25%  { transform:translateY(1px) rotate(1deg); }
                48%  { transform:translateY(2px) rotate(3deg); }
                72%  { transform:translateY(2px) rotate(3.5deg); }
                100% { transform:translateY(0) rotate(.5deg); }
            }

            @keyframes dm-profile-drink-arm {
                0%   { transform:translate(0,0) rotate(0deg); }
                24%  { transform:translate(-5px,-12px) rotate(-4deg); }
                48%  { transform:translate(-13px,-48px) rotate(-13deg); }
                72%  { transform:translate(-15px,-58px) rotate(-16deg); }
                84%  { transform:translate(-14px,-56px) rotate(-15deg); }
                100% { transform:translate(0,0) rotate(0deg); }
            }

            @keyframes dm-profile-bottle-tip {
                0%, 24% { transform:rotate(0deg); }
                48%     { transform:rotate(-22deg); }
                72%     { transform:rotate(-38deg); }
                84%     { transform:rotate(-32deg); }
                100%    { transform:rotate(0deg); }
            }

            @keyframes dm-profile-head-drink {
                0%   { transform:rotate(0deg) translateY(0); }
                35%  { transform:rotate(-2deg) translateY(0); }
                55%  { transform:rotate(-7deg) translateY(2px); }
                78%  { transform:rotate(-9deg) translateY(3px); }
                100% { transform:rotate(0deg) translateY(0); }
            }

            @keyframes dm-tipsy-sway {
                from { transform:translateY(0) rotate(-3.5deg); }
                to { transform:translateY(-2px) rotate(4deg); }
            }

            @keyframes dm-drink-body {
                0% { transform:translateY(0) rotate(-1deg); }
                35% { transform:translateY(0) rotate(1deg); }
                60% { transform:translateY(1px) rotate(2deg); }
                82% { transform:translateY(1px) rotate(2deg); }
                100% { transform:translateY(0) rotate(-1deg); }
            }

            @keyframes dm-drink-arm {
                0% { transform:translate(0,0) rotate(0deg); }
                24% { transform:translate(-3px,-5px) rotate(5deg); }
                46% { transform:translate(-7px,-11px) rotate(9deg); }
                62% { transform:translate(-10px,-15px) rotate(11deg); }
                80% { transform:translate(-10px,-15px) rotate(11deg); }
                92% { transform:translate(-3px,-5px) rotate(5deg); }
                100% { transform:translate(0,0) rotate(0deg); }
            }

            @keyframes dm-forearm-drink {
                0% { transform:translate(0,0) rotate(0deg); }
                24% { transform:translate(-16px,-22px) rotate(5deg); }
                46% { transform:translate(-45px,-48px) rotate(10deg); }
                60% { transform:translate(-66px,-61px) rotate(14deg); }
                72% { transform:translate(-74px,-66px) rotate(16deg); }
                82% { transform:translate(-74px,-66px) rotate(16deg); }
                92% { transform:translate(-20px,-25px) rotate(6deg); }
                100% { transform:translate(0,0) rotate(0deg); }
            }

            @keyframes dm-head-drink {
                0% { transform:translate(0,0) rotate(0deg); }
                44% { transform:translate(-1px,-1px) rotate(-1deg); }
                58% { transform:translate(-2px,-3px) rotate(-5deg); }
                68% { transform:translate(-2px,-5px) rotate(-8deg); }
                76% { transform:translate(-2px,-4px) rotate(-6deg); }
                82% { transform:translate(-2px,-5px) rotate(-8deg); }
                90% { transform:translate(-1px,-2px) rotate(-3deg); }
                100% { transform:translate(0,0) rotate(0deg); }
            }

            @keyframes dm-launch-arm {
                0% { transform:rotate(0deg); }
                55% { transform:rotate(42deg); }
                100% { transform:rotate(25deg); }
            }

            @keyframes dm-cheer {
                0% { transform:rotate(-1deg) scale(1); }
                45% { transform:translateY(-8px) rotate(-4deg) scale(1.035); }
                100% { transform:translateY(0) rotate(2deg) scale(1); }
            }

            @keyframes dm-blink {
                0%,42%,48%,100% { transform:scaleY(1); }
                45% { transform:scaleY(.08); }
            }

            @keyframes dm-glass-tip {
                0%,38% { transform:rotate(0deg); }
                56% { transform:rotate(-18deg); }
                68% { transform:rotate(-28deg); }
                82% { transform:rotate(-28deg); }
                90% { transform:rotate(-12deg); }
                100% { transform:rotate(0deg); }
            }

            @keyframes dm-glass-drain {
                0%,54% {
                    opacity:1;
                    transform:scaleY(1);
                }
                68% {
                    opacity:.82;
                    transform:scaleY(.62);
                }
                82% {
                    opacity:.25;
                    transform:scaleY(.18);
                }
                100% {
                    opacity:.18;
                    transform:scaleY(.18);
                }
            }

            @keyframes dm-snow-puff {
                0% {
                    opacity:0;
                    transform:scale(.45) translateY(0);
                }
                25% {
                    opacity:.95;
                }
                100% {
                    opacity:0;
                    transform:scale(1.55) translateY(-10px);
                }
            }

            @keyframes dm-rocket-launch {
                0% {
                    opacity:0;
                    transform:translate(0,0) rotate(8deg);
                }
                10% { opacity:1; }
                100% {
                    opacity:1;
                    transform:translate(24px,-58vh) rotate(2deg);
                }
            }

            @keyframes snow-remnawave-firework {
                0% { opacity:0; transform:translate(0,0) scale(.35); }
                12% { opacity:1; }
                72% { opacity:1; }
                100% {
                    opacity:0;
                    transform:translate(var(--firework-x),var(--firework-y)) scale(.78);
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
                <div class="dm-santa dm-santa-front">
                    <svg class="dm-art dm-art-front" viewBox="0 0 260 360" xmlns="http://www.w3.org/2000/svg" aria-hidden="true">
                        <defs>
                            <linearGradient id="dm-coat" x1="0" y1="0" x2="1" y2="1">
                                <stop offset="0" stop-color="#b61322"/>
                                <stop offset=".55" stop-color="#d22935"/>
                                <stop offset="1" stop-color="#8f0d19"/>
                            </linearGradient>
                            <linearGradient id="dm-fur" x1="0" y1="0" x2="0" y2="1">
                                <stop offset="0" stop-color="#ffffff"/>
                                <stop offset="1" stop-color="#dfeaf2"/>
                            </linearGradient>
                        </defs>

                        <ellipse cx="130" cy="340" rx="72" ry="12" fill="rgba(0,0,0,.22)"/>

                        <g class="dm-leg-left">
                            <rect x="91" y="268" width="27" height="58" rx="10" fill="#6f1119"/>
                            <path d="M80 316 H121 Q128 334 105 341 H77 Q67 331 80 316 Z" fill="#24252a"/>
                        </g>
                        <g class="dm-leg-right">
                            <rect x="143" y="268" width="27" height="58" rx="10" fill="#6f1119"/>
                            <path d="M139 316 H182 Q193 331 176 341 H145 Q132 332 139 316 Z" fill="#24252a"/>
                        </g>
                        <ellipse class="dm-snow-puff dm-snow-puff-left" cx="98" cy="339" rx="20" ry="7" fill="rgba(255,255,255,.92)"/>
                        <ellipse class="dm-snow-puff dm-snow-puff-right" cx="160" cy="339" rx="20" ry="7" fill="rgba(255,255,255,.92)"/>

                        <path d="M82 139 Q130 116 180 139 L197 271 Q164 286 130 286 Q96 286 63 271 Z" fill="url(#dm-coat)"/>
                        <path d="M119 137 H141 V278 H119 Z" fill="url(#dm-fur)"/>
                        <path d="M65 263 Q130 279 195 263 L198 286 Q130 305 62 286 Z" fill="url(#dm-fur)"/>
                        <path d="M74 194 Q130 211 187 194" fill="none" stroke="#741019" stroke-width="15" stroke-linecap="round"/>
                        <rect x="122" y="184" width="17" height="24" rx="3" fill="#d9b84b"/>
                        <path d="M83 171 Q94 160 105 170" fill="none" stroke="#f3d87a" stroke-width="4" stroke-linecap="round"/>
                        <path d="M156 171 Q167 160 178 170" fill="none" stroke="#f3d87a" stroke-width="4" stroke-linecap="round"/>

                        <g class="dm-arm-left">
                            <path d="M80 151 Q48 160 35 205 Q31 221 47 225 Q60 227 66 212 L92 170 Z" fill="url(#dm-coat)"/>
                            <path d="M35 205 Q25 216 36 228 Q46 236 56 226 L58 215 Z" fill="url(#dm-fur)"/>
                            <g class="dm-bottle" transform="rotate(-16 43 232)">
                                <path d="M37 193
                                         Q43 190 49 193
                                         L49 210
                                         Q50 216 55 223
                                         Q61 232 61 249
                                         Q61 267 54 275
                                         Q43 282 32 275
                                         Q25 267 25 249
                                         Q25 232 31 223
                                         Q36 216 37 210 Z"
                                      fill="#1f6b46"
                                      stroke="#174d35"
                                      stroke-width="2"/>
                                <path d="M37 193 H49 V209 H37 Z" fill="#d2af56"/>
                                <path d="M36 197 H50" stroke="#f4e3a8" stroke-width="2" stroke-linecap="round"/>
                                <path d="M31 227
                                         Q43 221 55 227
                                         L55 247
                                         Q43 253 31 247 Z"
                                      fill="#efe3b5"
                                      stroke="#d7c58c"
                                      stroke-width="1.5"/>
                                <path d="M33 251
                                         Q43 256 53 251"
                                      fill="none"
                                      stroke="rgba(255,255,255,.25)"
                                      stroke-width="2"
                                      stroke-linecap="round"/>
                                <ellipse cx="43" cy="274" rx="11" ry="3" fill="#174d35" opacity=".7"/>
                            </g>
                        </g>

                        <g class="dm-head">
                            <!-- Proper tilted Ded Moroz hat. The face starts below the brim, so no scalp can show above it. -->
                            <path d="M82 81
                                     C91 40 119 22 147 24
                                     C169 26 190 39 205 58
                                     C191 55 179 60 171 70
                                     L181 78
                                     C148 70 113 70 82 81
                                     Z"
                                  fill="url(#dm-coat)"/>
                            <path d="M188 38 Q201 41 210 55" fill="none" stroke="#9f1822" stroke-width="5" stroke-linecap="round"/>
                            <circle cx="210" cy="59" r="16" fill="url(#dm-fur)"/>

                            <!-- Face has no upper scalp dome; it begins underneath the fur band. -->
                            <path d="M91 91
                                     Q98 80 130 80
                                     Q162 80 169 91
                                     L174 113
                                     Q176 145 158 158
                                     Q145 168 130 169
                                     Q115 168 101 158
                                     Q84 145 86 113
                                     Z"
                                  fill="#f0c19e"/>

                            <!-- Thick fur band sits over both hat and face and fully hides their seam. -->
                            <path d="M82 78
                                     Q130 67 181 77
                                     Q185 84 180 98
                                     Q132 88 87 101
                                     Q81 91 82 78 Z"
                                  fill="url(#dm-fur)"/>

                            <circle cx="102" cy="119" r="9" fill="#e9837e" opacity=".58"/>
                            <circle cx="158" cy="119" r="9" fill="#e9837e" opacity=".58"/>
                            <ellipse cx="130" cy="119" rx="7" ry="9" fill="#d9786f"/>
                            <path d="M111 111 Q118 106 124 111" fill="none" stroke="#5b443b" stroke-width="3" stroke-linecap="round"/>
                            <path d="M137 111 Q144 106 150 111" fill="none" stroke="#5b443b" stroke-width="3" stroke-linecap="round"/>
                            <path class="dm-eye" d="M111 116 Q118 119 124 116" fill="none" stroke="#2d2826" stroke-width="3" stroke-linecap="round"/>
                            <path class="dm-eye" d="M137 116 Q144 119 150 116" fill="none" stroke="#2d2826" stroke-width="3" stroke-linecap="round"/>
                            <path d="M122 132 Q130 138 139 131" fill="none" stroke="#9e4e48" stroke-width="3" stroke-linecap="round"/>

                            <path d="M86 133 Q92 190 130 196 Q171 187 176 132 Q158 147 130 147 Q102 147 86 133 Z" fill="url(#dm-fur)"/>
                            <path d="M102 135 Q108 119 130 133 Q152 118 159 136 Q145 136 130 145 Q115 136 102 135 Z" fill="#fff"/>
                        </g>

                        <g class="dm-arm-right">
                            <path d="M179 151 Q199 158 207 181 Q211 192 202 198 Q192 202 186 190 L168 169 Z" fill="url(#dm-coat)"/>
                            <g class="dm-forearm-right">
                                <path d="M198 185 Q218 192 223 211 Q227 224 215 230 Q202 233 197 219 L188 194 Z" fill="url(#dm-coat)"/>
                                <path d="M211 211 Q225 215 221 228 Q217 239 203 232 L199 221 Z" fill="url(#dm-fur)"/>
                                <g class="dm-glass">
                                    <path d="M210 180 H234 L230 202 Q222 215 214 202 Z" fill="rgba(255,255,255,.25)" stroke="#fff" stroke-width="2"/>
                                    <path class="dm-glass-liquid" d="M215 192 H229 L227 201 Q222 207 217 201 Z" fill="#f3cf55"/>
                                    <path d="M222 208 V224" stroke="#fff" stroke-width="2"/>
                                    <path d="M214 226 H230" stroke="#fff" stroke-width="2" stroke-linecap="round"/>
                                </g>
                            </g>
                        </g>
                    </svg>
                </div>

                <div class="dm-santa dm-santa-profile">
                    <svg class="dm-art dm-art-profile" viewBox="0 0 260 360" xmlns="http://www.w3.org/2000/svg" aria-hidden="true">
                        <defs>
                            <linearGradient id="dm-profile-coat" x1="0" y1="0" x2="1" y2="1">
                                <stop offset="0" stop-color="#b61322"/>
                                <stop offset=".55" stop-color="#d22935"/>
                                <stop offset="1" stop-color="#8f0d19"/>
                            </linearGradient>
                            <linearGradient id="dm-profile-fur" x1="0" y1="0" x2="0" y2="1">
                                <stop offset="0" stop-color="#ffffff"/>
                                <stop offset="1" stop-color="#dfeaf2"/>
                            </linearGradient>
                        </defs>

                        <ellipse cx="136" cy="340" rx="70" ry="12" fill="rgba(0,0,0,.22)"/>

                        <g class="dm-profile-leg-back">
                            <rect x="107" y="270" width="27" height="57" rx="10" fill="#6f1119"/>
                            <path d="M96 317 H136 Q143 333 122 341 H94 Q84 331 96 317 Z" fill="#24252a"/>
                        </g>
                        <g class="dm-profile-leg-front">
                            <rect x="145" y="267" width="27" height="60" rx="10" fill="#771019"/>
                            <path d="M140 317 H184 Q194 331 177 341 H146 Q134 332 140 317 Z" fill="#24252a"/>
                        </g>

                        <path d="M91 145 Q132 125 171 143 L193 270 Q164 286 132 286 Q99 286 72 271 Z" fill="url(#dm-profile-coat)"/>
                        <path d="M78 262 Q132 279 191 262 L195 286 Q132 304 69 286 Z" fill="url(#dm-profile-fur)"/>
                        <path d="M89 196 Q132 207 181 194" fill="none" stroke="#741019" stroke-width="15" stroke-linecap="round"/>
                        <rect x="127" y="187" width="17" height="24" rx="3" fill="#d9b84b"/>

                        <!-- Side-profile head: nose and beard clearly point to the right. -->
                        <g class="dm-profile-head">
                            <path d="M112 87 Q122 45 158 34 Q184 31 204 55 Q183 53 164 64 Q150 72 143 87 Z" fill="url(#dm-profile-coat)"/>
                            <path d="M109 81 Q151 69 196 78 L190 97 Q151 87 113 101 Z" fill="url(#dm-profile-fur)"/>
                            <circle cx="205" cy="57" r="15" fill="url(#dm-profile-fur)"/>

                            <path d="M122 91 Q137 78 158 81 Q176 83 181 99
                                     Q184 106 181 112
                                     Q196 113 198 120
                                     Q195 128 181 128
                                     Q177 145 161 153
                                     Q143 160 127 149
                                     Q116 139 116 120 Z"
                                  fill="#f0c19e"/>
                            <circle cx="164" cy="116" r="8" fill="#e9837e" opacity=".58"/>
                            <ellipse cx="185" cy="119" rx="10" ry="7" fill="#d9786f"/>
                            <path d="M151 108 Q158 104 165 108" fill="none" stroke="#5b443b" stroke-width="3" stroke-linecap="round"/>
                            <path d="M153 114 Q159 117 165 114" fill="none" stroke="#2d2826" stroke-width="3" stroke-linecap="round"/>

                            <path d="M135 131
                                     Q150 128 162 133
                                     Q176 128 188 134
                                     Q184 161 168 177
                                     Q151 191 132 182
                                     Q116 169 118 143
                                     Q125 139 135 131 Z"
                                  fill="url(#dm-profile-fur)"/>
                            <path d="M162 132 Q175 127 188 135 Q180 143 169 143 Z" fill="#fff"/>
                        </g>

                        <!-- Drinking arm and champagne bottle. -->
                        <g class="dm-profile-drink-arm">
                            <path d="M168 151 Q192 158 202 184 Q207 197 196 203 Q184 207 178 194 L157 168 Z" fill="url(#dm-profile-coat)"/>
                            <path d="M193 184 Q209 192 211 205 Q213 216 202 221 Q190 224 187 211 L181 193 Z" fill="url(#dm-profile-fur)"/>
                            <g class="dm-profile-bottle">
                                <path d="M194 185
                                         Q200 182 206 185
                                         L206 201
                                         Q207 207 212 214
                                         Q218 223 218 240
                                         Q218 258 211 266
                                         Q200 273 189 266
                                         Q182 258 182 240
                                         Q182 223 188 214
                                         Q193 207 194 201 Z"
                                      fill="#1f6b46" stroke="#174d35" stroke-width="2"/>
                                <path d="M194 185 H206 V201 H194 Z" fill="#d2af56"/>
                                <path d="M193 189 H207" stroke="#f4e3a8" stroke-width="2" stroke-linecap="round"/>
                                <path d="M188 218 Q200 212 212 218 L212 238 Q200 244 188 238 Z"
                                      fill="#efe3b5" stroke="#d7c58c" stroke-width="1.5"/>
                            </g>
                        </g>

                        <g class="dm-profile-free-arm">
                            <path d="M92 152 Q68 165 62 197 Q59 212 72 216 Q84 219 89 205 L106 168 Z" fill="url(#dm-profile-coat)"/>
                            <path d="M61 197 Q53 208 63 219 Q73 227 82 218 L83 207 Z" fill="url(#dm-profile-fur)"/>
                        </g>
                    </svg>
                </div>

                <div class="dm-rocket"></div>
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

                    const particles = 28;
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

                    makeFirework('55%','26%',7.95,['#ffd75a','#ff6b6b','#fff1a8']);
                    makeFirework('30%','23%',8.12,['#69d2ff','#ffffff','#9d8cff']);
                    makeFirework('78%','20%',8.28,['#ff89c7','#ffe56b','#ffffff']);
                    makeFirework('44%','18%',8.45,['#ffffff','#7ad7ff','#9d8cff']);
                    makeFirework('66%','16%',8.62,['#ffe56b','#ff8f6b','#ffffff']);
                    makeFirework('22%','28%',8.80,['#ffd75a','#ff6b6b','#ffffff']);
                    makeFirework('84%','29%',8.98,['#69d2ff','#ffffff','#ff89c7']);
                    makeFirework('50%','14%',9.16,['#ffffff','#ffe56b','#ff89c7']);
                    makeFirework('38%','32%',9.34,['#9d8cff','#69d2ff','#ffffff']);
                    makeFirework('72%','31%',9.52,['#ffd75a','#ff6b6b','#ffffff']);

                    container.classList.add('snow-remnawave-intro-active');

                    window.requestAnimationFrame(() => {
                        window.requestAnimationFrame(() => {
                            intro.classList.add('is-playing');
                        });
                    });

                    window.setTimeout(() => {
                        if (intro) intro.remove();
                        container.classList.remove('snow-remnawave-intro-active');
                    }, 10800);
                };

                if (document.readyState === 'complete') {
                    window.setTimeout(startIntro, 700);
                } else {
                    window.addEventListener('load', () => {
                        window.setTimeout(startIntro, 700);
                    }, { once:true });
                }

                window.addEventListener('pageshow', () => {
                    window.setTimeout(startIntro, 700);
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
    echo "OK: праздничное оформление установлено в контейнер '$container'"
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
