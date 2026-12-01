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

            #snow-remnawave .snow-remnawave-flake {
                position: absolute;
                top: -8vh;
                z-index: 2;
                color: rgba(255, 255, 255, 0.96);
                font-size: var(--snow-size);
                line-height: 1;
                opacity: var(--snow-opacity);
                text-shadow: 0 0 5px rgba(255, 255, 255, 0.32);
                will-change: transform, margin-left;
                animation:
                    snow-remnawave-fall var(--snow-fall) linear infinite,
                    snow-remnawave-sway var(--snow-sway) ease-in-out infinite;
            }

            #snow-remnawave .snow-remnawave-flake.dot {
                width: var(--snow-size);
                height: var(--snow-size);
                color: transparent;
                background: rgba(255, 255, 255, 0.92);
                border-radius: 50%;
                box-shadow: 0 0 4px rgba(255, 255, 255, 0.25);
            }

            /* Persistent snowbank */
            #snow-remnawave .snow-remnawave-snowbank {
                position: absolute;
                left: -5%;
                right: -5%;
                bottom: -13px;
                z-index: 5;
                height: 64px;
                overflow: hidden;
                filter: drop-shadow(0 -2px 4px rgba(159, 198, 226, 0.18));
            }

            #snow-remnawave .snow-remnawave-snowbank::after {
                content: "";
                position: absolute;
                left: 0;
                right: 0;
                bottom: -1px;
                height: 32px;
                background: linear-gradient(
                    to bottom,
                    rgba(250, 253, 255, 0.98),
                    rgba(235, 245, 252, 0.98)
                );
                box-shadow: inset 0 5px 10px rgba(207, 228, 242, 0.2);
            }

            #snow-remnawave .snow-remnawave-drift {
                position: absolute;
                bottom: 18px;
                border-radius: 50% 50% 44% 46% / 78% 78% 28% 30%;
                background:
                    radial-gradient(
                        ellipse at 34% 26%,
                        rgba(255, 255, 255, 1) 0 34%,
                        rgba(247, 251, 255, 0.99) 62%,
                        rgba(226, 239, 248, 0.96) 100%
                    );
                box-shadow:
                    inset 0 -7px 12px rgba(194, 219, 237, 0.2),
                    0 -1px 2px rgba(255, 255, 255, 0.7);
            }

            #snow-remnawave .snow-remnawave-drift.d1 {
                left: -3%;
                width: 30%;
                height: 34px;
                transform: rotate(-1.5deg);
            }

            #snow-remnawave .snow-remnawave-drift.d2 {
                left: 18%;
                width: 31%;
                height: 42px;
                bottom: 15px;
                transform: rotate(1deg);
            }

            #snow-remnawave .snow-remnawave-drift.d3 {
                left: 42%;
                width: 27%;
                height: 31px;
                bottom: 20px;
                transform: rotate(-1deg);
            }

            #snow-remnawave .snow-remnawave-drift.d4 {
                left: 61%;
                width: 28%;
                height: 45px;
                bottom: 14px;
                transform: rotate(1.6deg);
            }

            #snow-remnawave .snow-remnawave-drift.d5 {
                left: 82%;
                width: 24%;
                height: 35px;
                bottom: 18px;
                transform: rotate(-1.2deg);
            }

            /* Five-second intro scene */
            #snow-remnawave .snow-remnawave-intro {
                position: absolute;
                inset: 0;
                z-index: 20;
                overflow: hidden;
                opacity: 1;
                animation: snow-remnawave-intro-out 0.45s ease 4.55s forwards;
            }

            #snow-remnawave .snow-remnawave-santa {
                position: absolute;
                left: 0;
                top: 50%;
                width: 150px;
                height: 150px;
                transform: translate(-135%, -50%);
                transform-origin: 50% 80%;
                animation:
                    snow-remnawave-santa-enter 1.45s cubic-bezier(0.2, 0.8, 0.2, 1) forwards,
                    snow-remnawave-santa-bob 0.55s ease-in-out 1.45s 2 alternate;
            }

            #snow-remnawave .snow-remnawave-santa-face {
                position: absolute;
                left: 50%;
                top: 50%;
                transform: translate(-50%, -50%);
                font-size: 112px;
                line-height: 1;
                filter: drop-shadow(0 7px 8px rgba(0, 0, 0, 0.35));
            }

            #snow-remnawave .snow-remnawave-bottle {
                position: absolute;
                left: 10px;
                top: 82px;
                font-size: 38px;
                line-height: 1;
                opacity: 0;
                transform: rotate(-18deg);
                animation: snow-remnawave-show-prop 0.15s linear 1.45s forwards;
            }

            #snow-remnawave .snow-remnawave-glass {
                position: absolute;
                left: 94px;
                top: 62px;
                font-size: 42px;
                line-height: 1;
                opacity: 0;
                transform-origin: 18% 82%;
                animation:
                    snow-remnawave-show-prop 0.15s linear 1.45s forwards,
                    snow-remnawave-drink 1.45s ease-in-out 1.65s forwards;
            }

            #snow-remnawave .snow-remnawave-pop {
                position: absolute;
                left: calc(50% + 45px);
                top: calc(50% - 72px);
                z-index: 24;
                font-size: 34px;
                opacity: 0;
                transform: scale(0.4) rotate(-12deg);
                animation: snow-remnawave-pop 0.5s ease-out 3.0s forwards;
            }

            #snow-remnawave .snow-remnawave-firework {
                position: absolute;
                z-index: 25;
                width: 6px;
                height: 6px;
            }

            #snow-remnawave .snow-remnawave-firework-particle {
                position: absolute;
                left: 0;
                top: 0;
                width: 5px;
                height: 5px;
                border-radius: 50%;
                background: var(--firework-color);
                box-shadow: 0 0 7px var(--firework-color);
                opacity: 0;
                animation: snow-remnawave-firework 1.05s ease-out var(--firework-delay) forwards;
            }

            @keyframes snow-remnawave-santa-enter {
                0% {
                    transform: translate(-135%, -50%) rotate(-7deg);
                }

                70% {
                    transform: translate(calc(50vw - 85px), -50%) rotate(2deg);
                }

                100% {
                    transform: translate(calc(50vw - 75px), -50%) rotate(0deg);
                }
            }

            @keyframes snow-remnawave-santa-bob {
                from { margin-top: 0; }
                to { margin-top: -6px; }
            }

            @keyframes snow-remnawave-show-prop {
                to { opacity: 1; }
            }

            @keyframes snow-remnawave-drink {
                0% {
                    transform: translate(0, 0) rotate(0deg);
                }

                35% {
                    transform: translate(-28px, -38px) rotate(-28deg);
                }

                62% {
                    transform: translate(-31px, -42px) rotate(-38deg);
                }

                100% {
                    transform: translate(0, 0) rotate(0deg);
                }
            }

            @keyframes snow-remnawave-pop {
                0% {
                    opacity: 0;
                    transform: scale(0.4) rotate(-12deg);
                }

                35% {
                    opacity: 1;
                    transform: scale(1.15) rotate(7deg);
                }

                100% {
                    opacity: 0;
                    transform: translate(20px, -18px) scale(0.85) rotate(18deg);
                }
            }

            @keyframes snow-remnawave-firework {
                0% {
                    opacity: 0;
                    transform: translate(0, 0) scale(0.4);
                }

                12% { opacity: 1; }
                75% { opacity: 1; }

                100% {
                    opacity: 0;
                    transform: translate(var(--firework-x), var(--firework-y)) scale(0.8);
                }
            }

            @keyframes snow-remnawave-intro-out {
                to {
                    opacity: 0;
                    visibility: hidden;
                }
            }

            @keyframes snow-remnawave-fall {
                to {
                    transform: translate3d(0, 118vh, 0);
                }
            }

            @keyframes snow-remnawave-sway {
                0%,
                100% {
                    margin-left: 0;
                }

                50% {
                    margin-left: var(--snow-drift);
                }
            }

            @media (max-width: 600px) {
                #snow-remnawave .snow-remnawave-snowbank {
                    height: 46px;
                    bottom: -11px;
                }

                #snow-remnawave .snow-remnawave-drift.d1 { height: 24px; }
                #snow-remnawave .snow-remnawave-drift.d2 { height: 30px; bottom: 14px; }
                #snow-remnawave .snow-remnawave-drift.d3 { height: 22px; bottom: 18px; }
                #snow-remnawave .snow-remnawave-drift.d4 { height: 32px; bottom: 13px; }
                #snow-remnawave .snow-remnawave-drift.d5 { height: 25px; }

                #snow-remnawave .snow-remnawave-santa {
                    width: 126px;
                    height: 126px;
                }

                #snow-remnawave .snow-remnawave-santa-face {
                    font-size: 92px;
                }

                #snow-remnawave .snow-remnawave-glass {
                    left: 79px;
                    top: 56px;
                    font-size: 34px;
                }

                #snow-remnawave .snow-remnawave-bottle {
                    left: 8px;
                    top: 73px;
                    font-size: 32px;
                }

                @keyframes snow-remnawave-santa-enter {
                    0% {
                        transform: translate(-135%, -50%) rotate(-7deg);
                    }

                    70% {
                        transform: translate(calc(50vw - 70px), -50%) rotate(2deg);
                    }

                    100% {
                        transform: translate(calc(50vw - 63px), -50%) rotate(0deg);
                    }
                }
            }

            @media (prefers-reduced-motion: reduce) {
                #snow-remnawave .snow-remnawave-intro {
                    display: none;
                }

                #snow-remnawave .snow-remnawave-flake {
                    animation: none;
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

            <div class="snow-remnawave-intro" id="snow-remnawave-intro">
                <div class="snow-remnawave-santa">
                    <span class="snow-remnawave-santa-face">🎅</span>
                    <span class="snow-remnawave-bottle">🍾</span>
                    <span class="snow-remnawave-glass">🥂</span>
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
                const shapes = ['❄', '❅', '✻', '✼'];

                for (let i = 0; i < count; i += 1) {
                    const flake = document.createElement('span');
                    const isDot = Math.random() < 0.42;
                    const size = (
                        Math.random() * (isDot ? 5 : 12) + (isDot ? 2 : 7)
                    ).toFixed(2);

                    flake.className = 'snow-remnawave-flake ' + (isDot ? 'dot' : 'shape');
                    flake.textContent = isDot
                        ? ''
                        : shapes[Math.floor(Math.random() * shapes.length)];

                    flake.style.setProperty('--snow-size', size + 'px');
                    flake.style.setProperty(
                        '--snow-fall',
                        (Math.random() * 10 + 8).toFixed(2) + 's'
                    );
                    flake.style.setProperty(
                        '--snow-sway',
                        (Math.random() * 6 + 3).toFixed(2) + 's'
                    );
                    flake.style.setProperty(
                        '--snow-opacity',
                        (Math.random() * 0.48 + 0.38).toFixed(2)
                    );
                    flake.style.setProperty(
                        '--snow-drift',
                        (Math.random() * 54 - 27).toFixed(2) + 'px'
                    );
                    flake.style.left = (Math.random() * 100).toFixed(2) + 'vw';
                    flake.style.animationDelay = (Math.random() * -20).toFixed(2) + 's';

                    container.appendChild(flake);
                }

                const intro = document.getElementById('snow-remnawave-intro');

                const makeFirework = (left, top, delay, colors) => {
                    if (!intro) return;

                    const burst = document.createElement('div');
                    burst.className = 'snow-remnawave-firework';
                    burst.style.left = left;
                    burst.style.top = top;

                    const particles = 18;

                    for (let i = 0; i < particles; i += 1) {
                        const particle = document.createElement('span');
                        const angle = (Math.PI * 2 * i) / particles;
                        const distance = 42 + Math.random() * 44;
                        const x = Math.cos(angle) * distance;
                        const y = Math.sin(angle) * distance;
                        const color = colors[i % colors.length];

                        particle.className = 'snow-remnawave-firework-particle';
                        particle.style.setProperty('--firework-x', x.toFixed(1) + 'px');
                        particle.style.setProperty('--firework-y', y.toFixed(1) + 'px');
                        particle.style.setProperty('--firework-delay', delay + 's');
                        particle.style.setProperty('--firework-color', color);

                        burst.appendChild(particle);
                    }

                    intro.appendChild(burst);
                };

                makeFirework('24%', '27%', 3.2, ['#ffd75a', '#ff6b6b', '#fff1a8']);
                makeFirework('76%', '24%', 3.4, ['#69d2ff', '#ffffff', '#9d8cff']);
                makeFirework('53%', '18%', 3.6, ['#ff89c7', '#ffe56b', '#ffffff']);

                window.setTimeout(() => {
                    if (intro) intro.remove();
                }, 5050);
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
