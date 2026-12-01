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
                z-index: 9999;
            }

            #snow-remnawave .snow-remnawave-flake {
                position: absolute;
                top: -8vh;
                z-index: 2;
                color: rgba(255, 255, 255, 0.94);
                font-size: var(--snow-size);
                line-height: 1;
                opacity: var(--snow-opacity);
                text-shadow: 0 0 4px rgba(255, 255, 255, 0.28);
                will-change: transform, margin-left;
                animation:
                    snow-remnawave-fall var(--snow-fall) linear infinite,
                    snow-remnawave-sway var(--snow-sway) ease-in-out infinite;
            }

            #snow-remnawave .snow-remnawave-flake.dot {
                width: var(--snow-size);
                height: var(--snow-size);
                color: transparent;
                background: rgba(255, 255, 255, 0.9);
                border-radius: 50%;
                box-shadow: 0 0 4px rgba(255, 255, 255, 0.22);
            }

            #snow-remnawave .snow-remnawave-tinsel {
                position: absolute;
                z-index: 4;
                opacity: 0.96;
                filter:
                    drop-shadow(0 2px 3px rgba(0, 0, 0, 0.34))
                    drop-shadow(0 0 5px rgba(18, 122, 49, 0.38));
            }

            #snow-remnawave .snow-remnawave-tinsel.horizontal {
                left: -10px;
                right: -10px;
                height: 18px;
                background:
                    radial-gradient(ellipse at 10% 55%, #2f9f52 0 3px, transparent 4px)
                        0 0 / 19px 13px,
                    radial-gradient(ellipse at 70% 40%, #18783a 0 4px, transparent 5px)
                        5px 2px / 23px 15px,
                    radial-gradient(ellipse at 45% 70%, #0c5729 0 5px, transparent 6px)
                        2px 3px / 27px 16px,
                    repeating-linear-gradient(
                        100deg,
                        #073b1d 0 3px,
                        #0c5d2b 3px 6px,
                        #16813b 6px 9px,
                        #239b48 9px 11px,
                        #0a4b24 11px 15px
                    );
                border-radius: 50%;
            }

            #snow-remnawave .snow-remnawave-tinsel.horizontal::before,
            #snow-remnawave .snow-remnawave-tinsel.horizontal::after {
                content: "";
                position: absolute;
                left: 0;
                right: 0;
                height: 11px;
                background:
                    repeating-linear-gradient(
                        108deg,
                        transparent 0 5px,
                        rgba(60, 170, 88, 0.75) 5px 7px,
                        transparent 7px 12px
                    );
                opacity: 0.8;
            }

            #snow-remnawave .snow-remnawave-tinsel.horizontal::before {
                top: -6px;
                transform: skewX(-10deg);
            }

            #snow-remnawave .snow-remnawave-tinsel.horizontal::after {
                bottom: -6px;
                transform: skewX(10deg);
            }

            #snow-remnawave .snow-remnawave-tinsel.vertical {
                top: -10px;
                bottom: -10px;
                width: 18px;
                background:
                    radial-gradient(ellipse at 52% 12%, #2f9f52 0 3px, transparent 4px)
                        0 0 / 13px 19px,
                    radial-gradient(ellipse at 40% 72%, #18783a 0 4px, transparent 5px)
                        2px 5px / 15px 23px,
                    radial-gradient(ellipse at 72% 45%, #0c5729 0 5px, transparent 6px)
                        3px 2px / 16px 27px,
                    repeating-linear-gradient(
                        10deg,
                        #073b1d 0 3px,
                        #0c5d2b 3px 6px,
                        #16813b 6px 9px,
                        #239b48 9px 11px,
                        #0a4b24 11px 15px
                    );
                border-radius: 50%;
            }

            #snow-remnawave .snow-remnawave-tinsel.vertical::before,
            #snow-remnawave .snow-remnawave-tinsel.vertical::after {
                content: "";
                position: absolute;
                top: 0;
                bottom: 0;
                width: 11px;
                background:
                    repeating-linear-gradient(
                        18deg,
                        transparent 0 5px,
                        rgba(60, 170, 88, 0.75) 5px 7px,
                        transparent 7px 12px
                    );
                opacity: 0.8;
            }

            #snow-remnawave .snow-remnawave-tinsel.vertical::before {
                left: -6px;
                transform: skewY(-10deg);
            }

            #snow-remnawave .snow-remnawave-tinsel.vertical::after {
                right: -6px;
                transform: skewY(10deg);
            }

            #snow-remnawave .snow-remnawave-tinsel.top {
                top: -3px;
            }

            #snow-remnawave .snow-remnawave-tinsel.bottom {
                bottom: -3px;
            }

            #snow-remnawave .snow-remnawave-tinsel.left {
                left: -3px;
            }

            #snow-remnawave .snow-remnawave-tinsel.right {
                right: -3px;
            }

            #snow-remnawave .snow-remnawave-snowbank {
                position: absolute;
                left: -3%;
                right: -3%;
                bottom: -8px;
                z-index: 5;
                height: 42px;
                background:
                    radial-gradient(ellipse at 7% 95%, #ffffff 0 42%, transparent 43%),
                    radial-gradient(ellipse at 22% 100%, #f8fbff 0 48%, transparent 49%),
                    radial-gradient(ellipse at 39% 94%, #ffffff 0 44%, transparent 45%),
                    radial-gradient(ellipse at 57% 100%, #f5f9ff 0 49%, transparent 50%),
                    radial-gradient(ellipse at 76% 93%, #ffffff 0 43%, transparent 44%),
                    radial-gradient(ellipse at 92% 100%, #f7fbff 0 48%, transparent 49%);
                background-size:
                    22% 40px,
                    27% 44px,
                    24% 38px,
                    29% 46px,
                    24% 39px,
                    25% 44px;
                background-position:
                    0 6px,
                    15% 2px,
                    34% 7px,
                    51% 0,
                    70% 8px,
                    87% 2px;
                background-repeat: no-repeat;
                filter: drop-shadow(0 -2px 3px rgba(180, 214, 240, 0.18));
            }

            #snow-remnawave .snow-remnawave-snowbank::before {
                content: "";
                position: absolute;
                left: 3%;
                right: 3%;
                bottom: 1px;
                height: 18px;
                border-radius: 50%;
                background:
                    radial-gradient(ellipse at 20% 100%, rgba(218, 235, 248, 0.55) 0 28%, transparent 29%),
                    radial-gradient(ellipse at 58% 100%, rgba(207, 228, 244, 0.45) 0 30%, transparent 31%),
                    radial-gradient(ellipse at 82% 100%, rgba(222, 238, 250, 0.45) 0 24%, transparent 25%);
                opacity: 0.7;
            }

            #snow-remnawave .snow-remnawave-snowbank::after {
                content: "";
                position: absolute;
                left: 0;
                right: 0;
                bottom: -10px;
                height: 24px;
                background: linear-gradient(to bottom, #f8fbff, #eef6fc);
            }

            #snow-remnawave .snow-remnawave-tree {
                position: absolute;
                top: 10px;
                right: 24px;
                z-index: 6;
                width: 58px;
                height: 78px;
                filter: drop-shadow(0 5px 5px rgba(0, 0, 0, 0.34));
            }

            #snow-remnawave .snow-remnawave-tree-star {
                position: absolute;
                top: 0;
                left: 21px;
                width: 17px;
                height: 17px;
                background: linear-gradient(135deg, #fff4ad, #f3c746 50%, #b98110);
                clip-path: polygon(
                    50% 0%,
                    61% 35%,
                    98% 35%,
                    68% 57%,
                    79% 93%,
                    50% 72%,
                    21% 93%,
                    32% 57%,
                    2% 35%,
                    39% 35%
                );
                filter: drop-shadow(0 0 4px rgba(255, 220, 92, 0.55));
            }

            #snow-remnawave .snow-remnawave-tree-body {
                position: absolute;
                top: 13px;
                left: 5px;
                width: 49px;
                height: 54px;
                clip-path: polygon(
                    50% 0,
                    68% 24%,
                    60% 24%,
                    79% 48%,
                    68% 48%,
                    93% 78%,
                    66% 78%,
                    78% 100%,
                    22% 100%,
                    34% 78%,
                    7% 78%,
                    32% 48%,
                    21% 48%,
                    40% 24%,
                    32% 24%
                );
                background:
                    radial-gradient(circle at 34% 43%, #d93d42 0 2px, transparent 2.8px),
                    radial-gradient(circle at 68% 56%, #f5ca45 0 2px, transparent 2.8px),
                    radial-gradient(circle at 46% 71%, #cf3140 0 2px, transparent 2.8px),
                    radial-gradient(circle at 58% 31%, #f4d45c 0 1.8px, transparent 2.6px),
                    linear-gradient(135deg, #0d6a32 0, #178342 48%, #084923 100%);
                box-shadow: inset -7px -5px 10px rgba(0, 42, 18, 0.25);
            }

            #snow-remnawave .snow-remnawave-tree-trunk {
                position: absolute;
                bottom: 0;
                left: 25px;
                width: 9px;
                height: 14px;
                border-radius: 1px;
                background: linear-gradient(90deg, #633f1e, #936336 48%, #583719);
            }

            #snow-remnawave .snow-remnawave-tree-snow {
                position: absolute;
                top: 25px;
                left: 11px;
                width: 36px;
                height: 28px;
                border-top: 2px solid rgba(245, 250, 255, 0.9);
                border-radius: 50%;
                transform: rotate(4deg);
                opacity: 0.86;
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
                #snow-remnawave .snow-remnawave-tinsel.horizontal {
                    height: 14px;
                }

                #snow-remnawave .snow-remnawave-tinsel.vertical {
                    width: 14px;
                }

                #snow-remnawave .snow-remnawave-snowbank {
                    height: 30px;
                    bottom: -7px;
                    background-size:
                        22% 29px,
                        27% 32px,
                        24% 28px,
                        29% 33px,
                        24% 28px,
                        25% 32px;
                }

                #snow-remnawave .snow-remnawave-tree {
                    top: 7px;
                    right: 12px;
                    transform: scale(0.82);
                    transform-origin: 100% 0;
                }
            }

            @media (prefers-reduced-motion: reduce) {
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
            <div class="snow-remnawave-tinsel horizontal top"></div>
            <div class="snow-remnawave-tinsel horizontal bottom"></div>
            <div class="snow-remnawave-tinsel vertical left"></div>
            <div class="snow-remnawave-tinsel vertical right"></div>

            <div class="snow-remnawave-snowbank"></div>

            <div class="snow-remnawave-tree">
                <span class="snow-remnawave-tree-star"></span>
                <span class="snow-remnawave-tree-body"></span>
                <span class="snow-remnawave-tree-snow"></span>
                <span class="snow-remnawave-tree-trunk"></span>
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
