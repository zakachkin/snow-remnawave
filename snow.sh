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

            #snow-remnawave .snow-remnawave-frame {
                position: absolute;
                inset: 0;
                z-index: 4;
                border: 5px solid transparent;
                border-image:
                    repeating-linear-gradient(
                        45deg,
                        #07391a 0 4px,
                        #0c5a27 4px 8px,
                        #15803d 8px 11px,
                        #2ca653 11px 13px,
                        #0a4a21 13px 17px
                    ) 5;
                opacity: 0.92;
                filter:
                    drop-shadow(0 0 3px rgba(24, 150, 65, 0.45))
                    drop-shadow(0 0 6px rgba(3, 35, 14, 0.5));
            }

            #snow-remnawave .snow-remnawave-frame::before {
                content: "";
                position: absolute;
                top: -5px;
                left: 3%;
                right: 3%;
                height: 7px;
                border-radius: 0 0 50% 50%;
                background:
                    radial-gradient(circle, rgba(174, 255, 190, 0.9) 0 1px, transparent 1.8px)
                        0 1px / 23px 7px repeat-x;
                opacity: 0.7;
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

            #snow-remnawave .snow-remnawave-ornament {
                position: absolute;
                top: 3px;
                right: 20px;
                z-index: 6;
                width: 58px;
                height: 76px;
                transform-origin: 50% 0;
                animation: snow-remnawave-ornament-sway 5.2s ease-in-out infinite;
                filter: drop-shadow(0 4px 4px rgba(0, 0, 0, 0.32));
            }

            #snow-remnawave .snow-remnawave-string {
                position: absolute;
                top: 0;
                left: 28px;
                width: 1px;
                height: 13px;
                background: rgba(224, 191, 92, 0.9);
            }

            #snow-remnawave .snow-remnawave-cap {
                position: absolute;
                top: 10px;
                left: 22px;
                width: 13px;
                height: 7px;
                border-radius: 3px 3px 1px 1px;
                background: linear-gradient(90deg, #9f771c, #f3d16b 48%, #8b6515);
            }

            #snow-remnawave .snow-remnawave-ball {
                position: absolute;
                top: 15px;
                left: 14px;
                width: 30px;
                height: 30px;
                border-radius: 50%;
                background:
                    radial-gradient(
                        circle at 31% 25%,
                        rgba(255, 255, 255, 0.86) 0 2px,
                        transparent 3px
                    ),
                    radial-gradient(circle at 35% 30%, #ef5c65 0, #c91d29 48%, #790812 100%);
                box-shadow:
                    inset -4px -5px 7px rgba(72, 0, 5, 0.32),
                    0 0 5px rgba(217, 37, 48, 0.35);
            }

            #snow-remnawave .snow-remnawave-bow {
                position: absolute;
                top: 40px;
                left: 25px;
                width: 8px;
                height: 6px;
                border-radius: 50%;
                background: #a90f1a;
                box-shadow:
                    -7px -1px 0 #c51c28,
                    7px -1px 0 #c51c28;
            }

            #snow-remnawave .snow-remnawave-bell {
                position: absolute;
                top: 47px;
                width: 15px;
                height: 14px;
                border-radius: 8px 8px 5px 5px;
                background: linear-gradient(105deg, #9b6b08, #f0c84a 38%, #ffe994 52%, #a87508 100%);
                box-shadow: inset 0 -2px 2px rgba(84, 48, 0, 0.3);
            }

            #snow-remnawave .snow-remnawave-bell::after {
                content: "";
                position: absolute;
                left: 6px;
                bottom: -5px;
                width: 4px;
                height: 4px;
                border-radius: 50%;
                background: #e8bd3e;
            }

            #snow-remnawave .snow-remnawave-bell.left {
                left: 13px;
                transform: rotate(12deg);
            }

            #snow-remnawave .snow-remnawave-bell.right {
                right: 12px;
                transform: rotate(-12deg);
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

            @keyframes snow-remnawave-ornament-sway {
                0%,
                100% {
                    transform: rotate(-1.6deg);
                }

                50% {
                    transform: rotate(1.6deg);
                }
            }

            @media (max-width: 600px) {
                #snow-remnawave .snow-remnawave-frame {
                    border-width: 4px;
                    border-image-width: 4;
                }

                #snow-remnawave .snow-remnawave-ornament {
                    top: 2px;
                    right: 10px;
                    transform: scale(0.82);
                    transform-origin: 100% 0;
                    animation: none;
                }
            }

            @media (prefers-reduced-motion: reduce) {
                #snow-remnawave .snow-remnawave-flake,
                #snow-remnawave .snow-remnawave-ornament {
                    animation: none;
                }
            }
        </style>
        <!-- snow-remnawave:style:end -->
HTML

    cat > "$script_file" <<'HTML'
        <!-- snow-remnawave:script:start -->
        <div id="snow-remnawave" aria-hidden="true">
            <div class="snow-remnawave-frame"></div>
            <div class="snow-remnawave-ornament">
                <span class="snow-remnawave-string"></span>
                <span class="snow-remnawave-cap"></span>
                <span class="snow-remnawave-ball"></span>
                <span class="snow-remnawave-bow"></span>
                <span class="snow-remnawave-bell left"></span>
                <span class="snow-remnawave-bell right"></span>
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
