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

            #snow-remnawave .dm-santa-front,
            #snow-remnawave .dm-santa-turn {
                left:calc(50% - 130px);
                opacity:0;
                transform-origin:50% 92%;
            }

            #snow-remnawave .dm-santa-profile {
                opacity:1;
                transform-origin:50% 92%;
            }

            /* Walk in from the left in side view. */
            #snow-remnawave .snow-remnawave-intro.is-playing .dm-santa-profile {
                animation:
                    dm-walk-in 3.05s ease-out forwards,
                    dm-profile-out .34s ease 3.28s forwards;
            }

            /* Real visible turn: profile -> three-quarter -> full front. */
            #snow-remnawave .snow-remnawave-intro.is-playing .dm-santa-turn {
                animation:
                    dm-turn-in .24s ease-out 3.40s forwards,
                    dm-turn-out .26s ease-in 3.78s forwards;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-santa-front {
                animation:dm-front-in .28s ease-out 3.90s forwards;
            }

            #snow-remnawave .dm-art {
                width:100%;
                height:100%;
                display:block;
                overflow:visible;
                transform-box:fill-box;
                transform-origin:50% 88%;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-art-profile {
                animation:dm-profile-walk-body .61s ease-in-out 0s 5;
            }

            #snow-remnawave .dm-turn-head {
                transform-box:fill-box;
                transform-origin:48% 78%;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-art-turn {
                animation:dm-turn-body-motion .64s ease-in-out 3.40s both;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-turn-head {
                animation:dm-turn-head-motion .64s ease-in-out 3.40s both;
            }

            #snow-remnawave .dm-profile-leg-front,
            #snow-remnawave .dm-profile-leg-back,
            #snow-remnawave .dm-profile-arm-front,
            #snow-remnawave .dm-profile-arm-back {
                transform-box:fill-box;
            }

            #snow-remnawave .dm-profile-leg-front,
            #snow-remnawave .dm-profile-leg-back {
                transform-origin:50% 0%;
            }

            #snow-remnawave .dm-profile-arm-front {
                transform-origin:12% 8%;
            }

            #snow-remnawave .dm-profile-arm-back {
                transform-origin:86% 8%;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-profile-leg-front {
                animation:dm-profile-step-front .61s ease-in-out 0s 5;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-profile-leg-back {
                animation:dm-profile-step-back .61s ease-in-out 0s 5;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-profile-arm-front {
                animation:dm-profile-arm-front-walk .61s ease-in-out 0s 5;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-profile-arm-back {
                animation:dm-profile-arm-back-walk .61s ease-in-out 0s 5;
            }

            #snow-remnawave .dm-front-bottle,
            #snow-remnawave .dm-glass,
            #snow-remnawave .dm-glass-liquid,
            #snow-remnawave .dm-pour-stream,
            #snow-remnawave .dm-arm-left,
            #snow-remnawave .dm-forearm-left,
            #snow-remnawave .dm-arm-right,
            #snow-remnawave .dm-forearm-right,
            #snow-remnawave .dm-head {
                transform-box:fill-box;
            }

            #snow-remnawave .dm-front-bottle {
                opacity:0;
                transform-origin:50% 12%;
            }

            #snow-remnawave .dm-glass {
                opacity:1;
                transform-origin:50% 88%;
            }

            #snow-remnawave .dm-glass-liquid {
                opacity:.12;
                transform-origin:50% 100%;
                transform:scaleY(.10);
            }

            #snow-remnawave .dm-pour-stream {
                opacity:0;
                stroke-dasharray:4 4;
            }

            #snow-remnawave .dm-arm-left {
                transform-origin:86% 12%;
            }

            #snow-remnawave .dm-forearm-left {
                transform-origin:18% 18%;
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

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-art-front {
                animation:
                    dm-front-settle .32s ease-out 3.90s forwards,
                    dm-front-action-body 3.05s ease-in-out 4.22s forwards;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-arm-left {
                animation:dm-front-pour-arm 3.05s ease-in-out 4.22s forwards;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-forearm-left {
                animation:dm-front-pour-forearm 3.05s ease-in-out 4.22s forwards;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-front-bottle {
                animation:dm-front-pour-bottle 3.05s ease-in-out 4.22s forwards;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-arm-right {
                animation:dm-front-glass-arm 3.05s ease-in-out 4.22s forwards;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-forearm-right {
                animation:dm-front-glass-forearm 3.05s ease-in-out 4.22s forwards;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-glass {
                animation:dm-front-glass-tip 3.05s ease-in-out 4.22s forwards;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-glass-liquid {
                animation:dm-front-glass-liquid 3.05s ease-in-out 4.22s forwards;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-pour-stream {
                animation:dm-front-pour-stream 3.05s linear 4.22s forwards;
            }

            #snow-remnawave .snow-remnawave-intro.is-playing .dm-head {
                animation:dm-front-drink-head 3.05s ease-in-out 4.22s forwards;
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
                0% { left:-290px; }
                100% { left:calc(50% - 130px); }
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

            @keyframes dm-profile-walk-body {
                0%   { transform:translateY(1px) rotate(-1deg); }
                25%  { transform:translateY(-3px) rotate(-.2deg); }
                50%  { transform:translateY(1px) rotate(1deg); }
                75%  { transform:translateY(-3px) rotate(.2deg); }
                100% { transform:translateY(1px) rotate(-1deg); }
            }

            @keyframes dm-profile-step-front {
                0%   { transform:rotate(-9deg) translateY(0); }
                25%  { transform:rotate(11deg) translateY(-4px); }
                50%  { transform:rotate(5deg) translateY(0); }
                75%  { transform:rotate(-7deg) translateY(0); }
                100% { transform:rotate(-9deg) translateY(0); }
            }

            @keyframes dm-profile-step-back {
                0%   { transform:rotate(7deg) translateY(-2px); }
                25%  { transform:rotate(-6deg) translateY(0); }
                50%  { transform:rotate(-9deg) translateY(0); }
                75%  { transform:rotate(10deg) translateY(-4px); }
                100% { transform:rotate(7deg) translateY(-2px); }
            }

            @keyframes dm-profile-arm-front-walk {
                0%   { transform:rotate(4deg); }
                25%  { transform:rotate(-3deg); }
                50%  { transform:rotate(-5deg); }
                75%  { transform:rotate(3deg); }
                100% { transform:rotate(4deg); }
            }

            @keyframes dm-profile-arm-back-walk {
                0%   { transform:rotate(-4deg); }
                25%  { transform:rotate(3deg); }
                50%  { transform:rotate(5deg); }
                75%  { transform:rotate(-3deg); }
                100% { transform:rotate(-4deg); }
            }

            @keyframes dm-profile-out {
                0%   { opacity:1; transform:translateX(0) scaleX(1); }
                55%  { opacity:.72; transform:translateX(4px) scaleX(.92); }
                100% { opacity:0; transform:translateX(7px) scaleX(.82); }
            }

            @keyframes dm-turn-in {
                0%   { opacity:0; transform:translateX(-7px) scaleX(.82) rotate(-2deg); }
                100% { opacity:1; transform:translateX(0) scaleX(1) rotate(0deg); }
            }

            @keyframes dm-turn-out {
                0%   { opacity:1; transform:translateX(0) scaleX(1) rotate(0deg); }
                100% { opacity:0; transform:translateX(5px) scaleX(1.05) rotate(1.5deg); }
            }

            @keyframes dm-turn-body-motion {
                0%   { transform:translateX(-3px) rotate(-2deg); }
                45%  { transform:translateX(1px) rotate(1.2deg); }
                100% { transform:translateX(3px) rotate(0deg); }
            }

            @keyframes dm-turn-head-motion {
                0%   { transform:translateX(2px) rotate(4deg); }
                50%  { transform:translateX(0) rotate(1deg); }
                100% { transform:translateX(-2px) rotate(-1deg); }
            }

            @keyframes dm-front-in {
                0%   { opacity:0; transform:translateX(4px) scaleX(1.05); }
                55%  { opacity:.82; transform:translateX(1px) scaleX(1.02); }
                100% { opacity:1; transform:translateX(0) scaleX(1); }
            }

            @keyframes dm-front-settle {
                0%   { transform:translateY(-2px) rotate(1.5deg); }
                100% { transform:translateY(0) rotate(0deg); }
            }

            @keyframes dm-front-action-body {
                0%,32% { transform:translateY(0) rotate(0deg); }
                48%    { transform:translateY(1px) rotate(-.7deg); }
                68%,82%{ transform:translateY(2px) rotate(1.4deg); }
                100%   { transform:translateY(0) rotate(0deg); }
            }

            @keyframes dm-front-pour-arm {
                0%,10% { transform:translate(0,0) rotate(0deg); }
                26%    { transform:translate(10px,-2px) rotate(9deg); }
                38%,50%{ transform:translate(15px,-5px) rotate(13deg); }
                60%    { transform:translate(4px,4px) rotate(3deg); }
                100%   { transform:translate(0,0) rotate(0deg); }
            }

            @keyframes dm-front-pour-forearm {
                0%,10% { transform:translate(0,0) rotate(0deg); }
                26%    { transform:translate(7px,-5px) rotate(10deg); }
                38%,50%{ transform:translate(12px,-8px) rotate(16deg); }
                60%    { transform:translate(3px,3px) rotate(4deg); }
                100%   { transform:translate(0,0) rotate(0deg); }
            }

            @keyframes dm-front-pour-bottle {
                0%,8%  { opacity:0; transform:rotate(0deg) scale(.82); }
                15%    { opacity:1; }
                26%    { opacity:1; transform:rotate(8deg) scale(.95); }
                38%,50%{ opacity:1; transform:rotate(58deg) scale(.95); }
                60%    { opacity:1; transform:rotate(5deg) scale(.92); }
                100%   { opacity:1; transform:rotate(0deg) scale(.92); }
            }

            @keyframes dm-front-glass-arm {
                0%,14% { transform:translate(0,0) rotate(0deg); }
                28%,58%{ transform:translate(-7px,4px) rotate(-5deg); }
                68%    { transform:translate(-10px,-5px) rotate(-10deg); }
                82%    { transform:translate(-13px,-10px) rotate(-14deg); }
                100%   { transform:translate(0,0) rotate(0deg); }
            }

            @keyframes dm-front-glass-forearm {
                0%,14% { transform:translate(0,0) rotate(0deg); }
                28%,58%{ transform:translate(-30px,2px) rotate(-6deg); }
                68%    { transform:translate(-43px,-20px) rotate(-11deg); }
                82%    { transform:translate(-61px,-47px) rotate(-16deg); }
                100%   { transform:translate(0,0) rotate(0deg); }
            }

            @keyframes dm-front-glass-tip {
                0%,58% { transform:rotate(0deg); }
                70%    { transform:rotate(-9deg); }
                82%    { transform:rotate(-20deg); }
                90%    { transform:rotate(-10deg); }
                100%   { transform:rotate(0deg); }
            }

            @keyframes dm-front-glass-liquid {
                0%,28% { opacity:.12; transform:scaleY(.10); }
                38%    { opacity:.45; transform:scaleY(.35); }
                50%,68%{ opacity:1; transform:scaleY(1); }
                82%    { opacity:.35; transform:scaleY(.28); }
                100%   { opacity:.18; transform:scaleY(.15); }
            }

            @keyframes dm-front-pour-stream {
                0%,31%,53%,100% { opacity:0; }
                36%,48% { opacity:.95; }
            }

            @keyframes dm-front-drink-head {
                0%,60% { transform:translateY(0) rotate(0deg); }
                72%    { transform:translateY(1px) rotate(-2deg); }
                82%    { transform:translateY(3px) rotate(-5deg); }
                100%   { transform:translateY(0) rotate(0deg); }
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

                        <path d="M82 139 Q130 116 180 139 L197 271 Q164 286 130 286 Q96 286 63 271 Z" fill="url(#dm-coat)"/>
                        <path d="M119 137 H141 V278 H119 Z" fill="url(#dm-fur)"/>
                        <path d="M65 263 Q130 279 195 263 L198 286 Q130 305 62 286 Z" fill="url(#dm-fur)"/>
                        <path d="M74 194 Q130 211 187 194" fill="none" stroke="#741019" stroke-width="15" stroke-linecap="round"/>
                        <rect x="122" y="184" width="17" height="24" rx="3" fill="#d9b84b"/>

                        <!-- Head/face base. Hands and drink props are painted later, in front of the beard. -->
                        <g class="dm-head">
                            <path d="M82 81
                                     C91 40 119 22 147 24
                                     C169 26 190 39 205 58
                                     C191 55 179 60 171 70
                                     L181 78
                                     C148 70 113 70 82 81 Z"
                                  fill="url(#dm-coat)"/>
                            <path d="M188 38 Q201 41 210 55" fill="none" stroke="#9f1822" stroke-width="5" stroke-linecap="round"/>
                            <circle cx="210" cy="59" r="16" fill="url(#dm-fur)"/>

                            <path d="M91 91
                                     Q98 80 130 80
                                     Q162 80 169 91
                                     L174 113
                                     Q176 145 158 158
                                     Q145 168 130 169
                                     Q115 168 101 158
                                     Q84 145 86 113 Z"
                                  fill="#f0c19e"/>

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
                        </g>

                        <!-- Beard volume is a back layer. Arms, bottle and glass are intentionally above it. -->
                        <path class="dm-beard-back"
                              d="M86 133 Q92 190 130 196 Q171 187 176 132
                                 Q158 147 130 147 Q102 147 86 133 Z"
                              fill="url(#dm-fur)"/>

                        <!-- Bottle arm: sleeve -> forearm -> white cuff -> hand -> bottle. -->
                        <g class="dm-arm-left">
                            <path d="M72 166 Q55 171 46 188 Q39 201 43 213
                                     Q47 221 56 218 Q62 216 66 207 L84 181 Z"
                                  fill="url(#dm-coat)"/>
                            <g class="dm-forearm-left">
                                <path d="M55 204 Q64 197 73 202 L94 218
                                         Q101 225 96 233 Q90 240 82 235 L60 218 Z"
                                      fill="url(#dm-coat)"/>
                                <path d="M84 216 Q94 216 101 224 Q104 231 98 237
                                         Q92 243 84 237 L78 228 Z"
                                      fill="url(#dm-fur)"/>
                                <ellipse cx="99" cy="237" rx="8" ry="7" fill="#f0c19e"/>
                                <g class="dm-front-bottle">
                                    <path d="M93 190
                                             Q99 187 105 190
                                             L105 206
                                             Q106 212 111 219
                                             Q117 228 117 245
                                             Q117 261 110 269
                                             Q99 276 88 269
                                             Q81 261 81 245
                                             Q81 228 87 219
                                             Q92 212 93 206 Z"
                                          fill="#1f6b46" stroke="#174d35" stroke-width="2"/>
                                    <path d="M93 190 H105 V206 H93 Z" fill="#d2af56"/>
                                    <path d="M92 194 H106" stroke="#f4e3a8" stroke-width="2" stroke-linecap="round"/>
                                    <path d="M87 224 Q99 218 111 224 L111 242
                                             Q99 248 87 242 Z"
                                          fill="#efe3b5" stroke="#d7c58c" stroke-width="1.5"/>
                                </g>
                            </g>
                        </g>

                        <!-- Glass arm uses the same anatomy: sleeve -> forearm -> cuff -> hand -> glass. -->
                        <g class="dm-arm-right">
                            <path d="M187 166 Q204 171 210 188 Q214 199 208 207
                                     Q201 215 192 208 L171 181 Z"
                                  fill="url(#dm-coat)"/>
                            <g class="dm-forearm-right">
                                <path d="M201 198 Q214 200 220 211 Q226 220 222 229
                                         Q217 238 208 233 L193 212 Z"
                                      fill="url(#dm-coat)"/>
                                <path d="M211 217 Q223 220 225 230 Q226 236 220 241
                                         Q213 244 206 238 L202 228 Z"
                                      fill="url(#dm-fur)"/>
                                <ellipse cx="220" cy="239" rx="7" ry="6" fill="#f0c19e"/>
                                <g class="dm-glass">
                                    <path d="M210 188 H234 L230 210 Q222 223 214 210 Z"
                                          fill="rgba(255,255,255,.25)" stroke="#fff" stroke-width="2"/>
                                    <path class="dm-glass-liquid" d="M215 200 H229 L227 209 Q222 215 217 209 Z"
                                          fill="#f3cf55"/>
                                    <path d="M222 216 V232" stroke="#fff" stroke-width="2"/>
                                    <path d="M214 234 H230" stroke="#fff" stroke-width="2" stroke-linecap="round"/>
                                </g>
                            </g>
                        </g>

                        <!-- Pour happens on the chest, not inside the beard. -->
                        <path class="dm-pour-stream"
                              d="M148 188 Q159 194 176 198"
                              fill="none"
                              stroke="#f3cf55"
                              stroke-width="3"
                              stroke-linecap="round"/>

                        <!-- Only the moustache stays in the foreground. -->
                        <path class="dm-mustache-front"
                              d="M102 135 Q108 119 130 133 Q152 118 159 136
                                 Q145 136 130 145 Q115 136 102 135 Z"
                              fill="#fff"/>

                        <ellipse class="dm-snow-puff dm-snow-puff-left" cx="98" cy="339" rx="20" ry="7" fill="rgba(255,255,255,.92)"/>
                        <ellipse class="dm-snow-puff dm-snow-puff-right" cx="160" cy="339" rx="20" ry="7" fill="rgba(255,255,255,.92)"/>
                    </svg>
                </div>

                <div class="dm-santa dm-santa-turn">
                    <svg class="dm-art dm-art-turn" viewBox="0 0 260 360" xmlns="http://www.w3.org/2000/svg" aria-hidden="true">
                        <defs>
                            <linearGradient id="dm-turn-coat" x1="0" y1="0" x2="1" y2="1">
                                <stop offset="0" stop-color="#b61322"/>
                                <stop offset=".55" stop-color="#d22935"/>
                                <stop offset="1" stop-color="#8f0d19"/>
                            </linearGradient>
                            <linearGradient id="dm-turn-fur" x1="0" y1="0" x2="0" y2="1">
                                <stop offset="0" stop-color="#ffffff"/>
                                <stop offset="1" stop-color="#dfeaf2"/>
                            </linearGradient>
                        </defs>

                        <ellipse cx="136" cy="340" rx="60" ry="11" fill="rgba(0,0,0,.23)"/>

                        <g opacity=".9">
                            <rect x="108" y="270" width="25" height="57" rx="9" fill="#681019"/>
                            <path d="M98 317 H137 Q144 333 124 341 H96 Q86 331 98 317 Z" fill="#24252a"/>
                        </g>
                        <g>
                            <rect x="145" y="267" width="27" height="60" rx="9" fill="#78111b"/>
                            <path d="M140 317 H183 Q193 331 176 341 H145 Q133 332 140 317 Z" fill="#24252a"/>
                        </g>

                        <!-- Three-quarter coat: both shoulders are visible, but the right side is closer. -->
                        <path d="M88 145 Q118 126 158 136 Q181 143 190 164
                                 L196 270 Q164 287 132 286 Q99 284 72 271
                                 L78 173 Q79 155 88 145 Z"
                              fill="url(#dm-turn-coat)"/>
                        <path d="M119 139 Q135 136 151 141 L159 276
                                 Q142 282 124 279 Z"
                              fill="url(#dm-turn-fur)" opacity=".9"/>
                        <path d="M75 262 Q132 279 194 262 L197 286
                                 Q132 304 69 286 Z"
                              fill="url(#dm-turn-fur)"/>
                        <path d="M85 196 Q132 208 186 195"
                              fill="none" stroke="#741019" stroke-width="15" stroke-linecap="round"/>

                        <!-- Far arm visible, shortened by perspective. -->
                        <g opacity=".72">
                            <path d="M91 159 Q72 169 66 192 Q62 205 71 212
                                     Q80 218 87 209 L102 174 Z"
                                  fill="#aa1925"/>
                            <path d="M66 197 Q59 207 67 216 Q75 223 84 216 L86 207 Z"
                                  fill="url(#dm-turn-fur)"/>
                        </g>

                        <!-- Near arm. -->
                        <g>
                            <path d="M174 154 Q197 162 205 184 Q210 197 202 205
                                     Q193 213 184 202 L163 172 Z"
                                  fill="url(#dm-turn-coat)"/>
                            <path d="M196 189 Q209 194 214 207 Q218 218 210 225
                                     Q201 230 193 220 L186 200 Z"
                                  fill="url(#dm-turn-fur)"/>
                        </g>

                        <g class="dm-turn-head">
                            <!-- Hat already rotating toward the viewer. -->
                            <path d="M101 87 Q111 47 145 32 Q172 23 200 44
                                     Q211 52 216 63 Q195 57 175 64
                                     Q154 72 145 87 Z"
                                  fill="url(#dm-turn-coat)"/>
                            <path d="M98 80 Q147 68 204 78 L198 98
                                     Q149 88 103 101 Z"
                                  fill="url(#dm-turn-fur)"/>
                            <circle cx="214" cy="60" r="15" fill="url(#dm-turn-fur)"/>

                            <!-- Three-quarter face: two eyes visible, nose shifted toward the near side. -->
                            <path d="M112 93 Q128 80 153 81 Q176 82 184 99
                                     L187 112 Q196 115 199 122
                                     Q198 130 187 133 Q182 150 166 158
                                     Q147 168 128 159 Q113 151 108 134
                                     Q104 113 112 93 Z"
                                  fill="#f0c19e"/>
                            <circle cx="128" cy="116" r="7" fill="#e9837e" opacity=".45"/>
                            <circle cx="168" cy="117" r="8" fill="#e9837e" opacity=".55"/>
                            <path d="M124 108 Q130 104 136 108" fill="none" stroke="#5b443b" stroke-width="3" stroke-linecap="round"/>
                            <path d="M155 108 Q162 104 169 108" fill="none" stroke="#5b443b" stroke-width="3" stroke-linecap="round"/>
                            <path d="M126 115 Q131 118 136 115" fill="none" stroke="#2d2826" stroke-width="3" stroke-linecap="round"/>
                            <path d="M157 115 Q163 118 169 115" fill="none" stroke="#2d2826" stroke-width="3" stroke-linecap="round"/>
                            <ellipse cx="180" cy="120" rx="9" ry="7" fill="#d9786f"/>
                            <path d="M154 135 Q169 129 186 137 Q181 158 166 177
                                     Q150 191 132 184 Q116 176 113 151
                                     Q121 140 132 134 Q143 130 154 135 Z"
                                  fill="url(#dm-turn-fur)"/>
                            <path d="M143 134 Q155 124 168 135 Q176 130 185 137
                                     Q174 146 159 144 Q149 144 143 134 Z"
                                  fill="#fff"/>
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

                        <ellipse cx="140" cy="340" rx="48" ry="10" fill="rgba(0,0,0,.25)"/>

                        <g class="dm-profile-leg-back" opacity=".86">
                            <rect x="124" y="268" width="23" height="59" rx="9" fill="#651019"/>
                            <path d="M114 317 H149 Q157 332 139 340 H113 Q104 331 114 317 Z" fill="#24252a"/>
                        </g>
                        <g class="dm-profile-leg-front">
                            <rect x="147" y="265" width="25" height="62" rx="9" fill="#7a111b"/>
                            <path d="M142 317 H180 Q190 331 174 340 H145 Q134 331 142 317 Z" fill="#24252a"/>
                        </g>

                        <!-- Far arm is truly behind the coat. It still protrudes enough to remain visible. -->
                        <g class="dm-profile-arm-back" opacity=".72">
                            <path d="M112 160
                                     C100 168 94 181 95 194
                                     C96 206 102 214 110 217
                                     C117 219 122 213 122 203
                                     L126 173
                                     C123 166 118 161 112 160 Z"
                                  fill="#a91925"/>
                            <path d="M99 208
                                     C106 205 114 208 119 213
                                     L118 223
                                     C111 227 103 225 99 219 Z"
                                  fill="url(#dm-profile-fur)"/>
                            <ellipse cx="108" cy="226" rx="7" ry="6" fill="#f0c19e"/>
                        </g>

                        <!-- Coat covers the shoulder joint of the far arm. -->
                        <path d="M110 145 Q130 132 152 136 Q171 141 180 159
                                 Q184 171 184 194 L190 270
                                 Q163 286 138 284 Q117 283 102 271
                                 L105 177 Q105 157 110 145 Z"
                              fill="url(#dm-profile-coat)"/>
                        <path d="M101 262 Q142 276 189 262 L192 284
                                 Q146 299 101 286 Z"
                              fill="url(#dm-profile-fur)"/>
                        <path d="M162 145 Q167 196 168 270"
                              fill="none" stroke="url(#dm-profile-fur)" stroke-width="14"/>
                        <path d="M107 197 Q144 207 181 197"
                              fill="none" stroke="#741019" stroke-width="14" stroke-linecap="round"/>

                        <!-- Near arm is in front of the coat, but behind the head/beard. -->
                        <g class="dm-profile-arm-front">
                            <path d="M169 165
                                     C180 169 187 179 190 191
                                     C193 202 191 212 185 216
                                     C178 220 173 214 172 204
                                     L165 176
                                     C164 170 166 166 169 165 Z"
                                  fill="url(#dm-profile-coat)"/>
                            <path d="M177 207
                                     C184 205 191 208 195 214
                                     L194 224
                                     C188 228 181 226 177 220 Z"
                                  fill="url(#dm-profile-fur)"/>
                            <ellipse cx="188" cy="228" rx="7" ry="6" fill="#f0c19e"/>
                        </g>

                        <!-- Head and beard are the foreground, so no arm can cut through the beard. -->
                        <g class="dm-profile-head">
                            <path d="M118 87 Q129 50 158 35 Q182 24 204 43
                                     Q214 51 217 63 Q198 58 180 65
                                     Q161 72 152 87 Z"
                                  fill="url(#dm-profile-coat)"/>
                            <path d="M115 80 Q160 69 207 78 L201 97
                                     Q160 88 119 101 Z"
                                  fill="url(#dm-profile-fur)"/>
                            <circle cx="215" cy="60" r="14" fill="url(#dm-profile-fur)"/>

                            <path d="M130 94 Q145 83 162 84 Q178 85 186 99
                                     L187 109 Q198 111 202 118
                                     Q205 124 200 129 Q195 133 187 132
                                     Q184 147 173 154 Q159 162 145 156
                                     Q132 150 128 136 Q125 119 130 94 Z"
                                  fill="#f0c19e"/>
                            <circle cx="174" cy="116" r="8" fill="#e9837e" opacity=".5"/>
                            <path d="M165 108 Q172 104 178 108"
                                  fill="none" stroke="#5b443b" stroke-width="3" stroke-linecap="round"/>
                            <path d="M167 114 Q172 117 178 114"
                                  fill="none" stroke="#2d2826" stroke-width="3" stroke-linecap="round"/>
                            <path d="M185 116 Q196 114 202 120
                                     Q205 126 200 129 Q194 132 186 130 Z"
                                  fill="#d9786f"/>

                            <!-- Smoother beard contour; it naturally overlaps the upper arm. -->
                            <path d="M142 132
                                     C151 129 160 131 168 136
                                     C176 132 184 135 188 140
                                     C185 154 180 167 171 179
                                     C163 190 153 197 143 193
                                     C132 189 124 180 121 168
                                     C118 157 121 147 128 140
                                     C132 136 137 134 142 132 Z"
                                  fill="url(#dm-profile-fur)"/>
                            <path d="M169 134 Q180 132 188 138 Q183 145 174 144 Z" fill="#fff"/>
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
