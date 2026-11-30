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
        echo "OK: снег уже установлен"
        exit 0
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
                top: -10vh;
                color: rgba(255, 255, 255, 0.9);
                font-size: var(--snow-size);
                line-height: 1;
                opacity: var(--snow-opacity);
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
            }

            @keyframes snow-remnawave-fall {
                to {
                    transform: translateY(120vh);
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

            @media (prefers-reduced-motion: reduce) {
                #snow-remnawave .snow-remnawave-flake {
                    animation: none;
                    display: none;
                }
            }
        </style>
        <!-- snow-remnawave:style:end -->
HTML

    cat > "$script_file" <<'HTML'
        <!-- snow-remnawave:script:start -->
        <div id="snow-remnawave" aria-hidden="true"></div>
        <script id="snow-remnawave-script">
            (() => {
                const container = document.getElementById('snow-remnawave');
                if (!container || container.dataset.ready === '1') return;

                container.dataset.ready = '1';

                const count = Math.min(80, Math.max(30, Math.floor(window.innerWidth / 20)));
                const shapes = ['❄', '❅', '✻', '✼'];

                for (let i = 0; i < count; i += 1) {
                    const flake = document.createElement('span');
                    const isDot = Math.random() < 0.45;
                    const size = (
                        Math.random() * (isDot ? 6 : 14) + (isDot ? 3 : 8)
                    ).toFixed(2);

                    flake.className = `snow-remnawave-flake ${isDot ? 'dot' : 'shape'}`;
                    flake.textContent = isDot
                        ? ''
                        : shapes[Math.floor(Math.random() * shapes.length)];

                    flake.style.setProperty('--snow-size', `${size}px`);
                    flake.style.setProperty(
                        '--snow-fall',
                        `${(Math.random() * 10 + 8).toFixed(2)}s`
                    );
                    flake.style.setProperty(
                        '--snow-sway',
                        `${(Math.random() * 6 + 3).toFixed(2)}s`
                    );
                    flake.style.setProperty(
                        '--snow-opacity',
                        (Math.random() * 0.5 + 0.3).toFixed(2)
                    );
                    flake.style.setProperty(
                        '--snow-drift',
                        `${(Math.random() * 60 - 30).toFixed(2)}px`
                    );
                    flake.style.left = `${Math.random() * 100}vw`;
                    flake.style.animationDelay = `${(Math.random() * -20).toFixed(2)}s`;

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
