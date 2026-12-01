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
                top: -10vh;
                z-index: 1;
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

            #snow-remnawave .snow-remnawave-tinsel {
                position: absolute;
                z-index: 4;
                opacity: 0.96;
                filter:
                    drop-shadow(0 0 3px rgba(44, 255, 102, 0.75))
                    drop-shadow(0 0 7px rgba(9, 97, 39, 0.55));
            }

            #snow-remnawave .snow-remnawave-tinsel.horizontal {
                left: 0;
                right: 0;
                height: 12px;
                background:
                    radial-gradient(circle at 20% 20%, #d9ffe0 0 1px, transparent 1.8px)
                        0 0 / 13px 8px,
                    radial-gradient(circle at 70% 80%, #7dff9e 0 1px, transparent 2px)
                        4px 2px / 17px 9px,
                    repeating-linear-gradient(
                        90deg,
                        #063f1d 0 3px,
                        #0c6b2b 3px 6px,
                        #22b84e 6px 9px,
                        #74e88d 9px 11px,
                        #0b5927 11px 15px
                    );
                box-shadow:
                    0 2px 6px rgba(0, 0, 0, 0.35),
                    0 0 8px rgba(28, 207, 78, 0.45);
            }

            #snow-remnawave .snow-remnawave-tinsel.vertical {
                top: 0;
                bottom: 0;
                width: 12px;
                background:
                    radial-gradient(circle at 25% 35%, #d9ffe0 0 1px, transparent 1.8px)
                        0 0 / 8px 13px,
                    radial-gradient(circle at 70% 75%, #7dff9e 0 1px, transparent 2px)
                        2px 4px / 9px 17px,
                    repeating-linear-gradient(
                        0deg,
                        #063f1d 0 3px,
                        #0c6b2b 3px 6px,
                        #22b84e 6px 9px,
                        #74e88d 9px 11px,
                        #0b5927 11px 15px
                    );
                box-shadow:
                    2px 0 6px rgba(0, 0, 0, 0.35),
                    0 0 8px rgba(28, 207, 78, 0.45);
            }

            #snow-remnawave .snow-remnawave-tinsel.top {
                top: 0;
            }

            #snow-remnawave .snow-remnawave-tinsel.bottom {
                bottom: 0;
            }

            #snow-remnawave .snow-remnawave-tinsel.left {
                left: 0;
            }

            #snow-remnawave .snow-remnawave-tinsel.right {
                right: 0;
            }

            #snow-remnawave .snow-remnawave-ornament {
                position: absolute;
                top: 7px;
                right: 26px;
                z-index: 6;
                width: 76px;
                height: 96px;
                transform-origin: 50% 0;
                animation: snow-remnawave-ornament-sway 4.8s ease-in-out infinite;
                filter: drop-shadow(0 5px 5px rgba(0, 0, 0, 0.35));
            }

            #snow-remnawave .snow-remnawave-string {
                position: absolute;
                top: 0;
                left: 37px;
                width: 2px;
                height: 16px;
                background: linear-gradient(#f7e6a1, #9b741b);
            }

            #snow-remnawave .snow-remnawave-cap {
                position: absolute;
                top: 13px;
                left: 29px;
                width: 18px;
                height: 9px;
                border-radius: 4px 4px 2px 2px;
                background: linear-gradient(90deg, #8b6817, #ffe58a 45%, #9f761c);
                box-shadow: inset 0 -2px 2px rgba(90, 53, 0, 0.35);
            }

            #snow-remnawave .snow-remnawave-ball {
                position: absolute;
                top: 20px;
                left: 18px;
                width: 40px;
                height: 40px;
                border-radius: 50%;
                background:
                    radial-gradient(circle at 31% 25%, rgba(255, 255, 255, 0.85) 0 3px, transparent 4px),
                    radial-gradient(circle at 35% 30%, #ff7b82 0, #dc2331 37%, #9d0713 72%, #5d0007 100%);
                border: 1px solid rgba(255, 205, 205, 0.45);
                box-shadow:
                    inset -5px -7px 10px rgba(67, 0, 5, 0.35),
                    0 0 9px rgba(255, 58, 68, 0.45);
            }

            #snow-remnawave .snow-remnawave-bell {
                position: absolute;
                top: 61px;
                width: 20px;
                height: 18px;
                border-radius: 10px 10px 7px 7px;
                background: linear-gradient(105deg, #9e6d07 0, #ffd85b 34%, #fff1a7 49%, #c98d0d 75%, #745004 100%);
                box-shadow: inset 0 -3px 3px rgba(89, 49, 0, 0.35);
                transform-origin: 50% 0;
            }

            #snow-remnawave .snow-remnawave-bell::before {
                content: "";
                position: absolute;
                left: 2px;
                right: 2px;
                bottom: -3px;
                height: 5px;
                border-radius: 50%;
                background: #d29a1d;
                box-shadow: 0 1px 2px rgba(70, 38, 0, 0.4);
            }

            #snow-remnawave .snow-remnawave-bell::after {
                content: "";
                position: absolute;
                left: 8px;
                bottom: -7px;
                width: 5px;
                height: 5px;
                border-radius: 50%;
                background: #ffdc65;
                box-shadow: 0 1px 2px rgba(70, 38, 0, 0.45);
            }

            #snow-remnawave .snow-remnawave-bell.left {
                left: 18px;
                transform: rotate(12deg);
            }

            #snow-remnawave .snow-remnawave-bell.right {
                right: 17px;
                transform: rotate(-12deg);
            }

            #snow-remnawave .snow-remnawave-bow {
                position: absolute;
                top: 52px;
                left: 32px;
                width: 12px;
                height: 9px;
                border-radius: 50%;
                background: #b10f1d;
                box-shadow:
                    -9px -1px 0 1px #d4212e,
                    9px -1px 0 1px #d4212e;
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

            @keyframes snow-remnawave-ornament-sway {
                0%,
                100% {
                    transform: rotate(-2.2deg);
                }

                50% {
                    transform: rotate(2.2deg);
                }
            }

            @media (max-width: 600px) {
                #snow-remnawave .snow-remnawave-tinsel.horizontal {
                    height: 9px;
                }

                #snow-remnawave .snow-remnawave-tinsel.vertical {
                    width: 9px;
                }

                #snow-remnawave .snow-remnawave-ornament {
                    top: 4px;
                    right: 12px;
                    transform: scale(0.82);
                    transform-origin: 100% 0;
                    animation: none;
                }
            }

            @media (prefers-reduced-motion: reduce) {
                #snow-remnawave .snow-remnawave-flake {
                    animation: none;
                    display: none;
                }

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
            <div class="snow-remnawave-tinsel horizontal top"></div>
            <div class="snow-remnawave-tinsel horizontal bottom"></div>
            <div class="snow-remnawave-tinsel vertical left"></div>
            <div class="snow-remnawave-tinsel vertical right"></div>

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

                const count = Math.min(80, Math.max(30, Math.floor(window.innerWidth / 20)));
                const shapes = ['❄', '❅', '✻', '✼'];

                for (let i = 0; i < count; i += 1) {
                    const flake = document.createElement('span');
                    const isDot = Math.random() < 0.45;
                    const size = (
                        Math.random() * (isDot ? 6 : 14) + (isDot ? 3 : 8)
                    ).toFixed(2);

                    flake.className = \`snow-remnawave-flake \${isDot ? 'dot' : 'shape'}\`;
                    flake.textContent = isDot
                        ? ''
                        : shapes[Math.floor(Math.random() * shapes.length)];

                    flake.style.setProperty('--snow-size', \`\${size}px\`);
                    flake.style.setProperty(
                        '--snow-fall',
                        \`\${(Math.random() * 10 + 8).toFixed(2)}s\`
                    );
                    flake.style.setProperty(
                        '--snow-sway',
                        \`\${(Math.random() * 6 + 3).toFixed(2)}s\`
                    );
                    flake.style.setProperty(
                        '--snow-opacity',
                        (Math.random() * 0.5 + 0.3).toFixed(2)
                    );
                    flake.style.setProperty(
                        '--snow-drift',
                        \`\${(Math.random() * 60 - 30).toFixed(2)}px\`
                    );
                    flake.style.left = \`\${Math.random() * 100}vw\`;
                    flake.style.animationDelay = \`\${(Math.random() * -20).toFixed(2)}s\`;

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
