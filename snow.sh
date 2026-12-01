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

            /* Kremlin-inspired chimes: clock face only, no tower/house. */
            #snow-remnawave .snow-remnawave-chimes {
                position: absolute;
                top: 8px;
                right: -10px;
                z-index: 7;
                width: 164px;
                text-align: center;
                filter: drop-shadow(0 7px 8px rgba(0, 0, 0, 0.4));
            }

            #snow-remnawave .snow-remnawave-clock {
                position: relative;
                width: 112px;
                height: 112px;
                margin: 0 auto;
                border: 5px solid #d5b04a;
                border-radius: 50%;
                background:
                    radial-gradient(circle at 50% 50%, rgba(18, 19, 16, 0.1) 0 55%, rgba(0, 0, 0, 0.28) 100%),
                    linear-gradient(150deg, #20231d 0%, #11140f 58%, #080a07 100%);
                box-shadow:
                    0 0 0 2px #6f5519,
                    0 0 0 4px rgba(198, 155, 48, 0.22),
                    inset 0 0 18px rgba(0, 0, 0, 0.7),
                    inset 0 0 0 2px rgba(255, 224, 124, 0.08);
            }

            #snow-remnawave .snow-remnawave-clock::before {
                content: "";
                position: absolute;
                inset: 8px;
                border: 1px solid rgba(220, 183, 77, 0.58);
                border-radius: 50%;
                box-shadow: inset 0 0 9px rgba(216, 173, 64, 0.1);
            }

            #snow-remnawave .snow-remnawave-clock::after {
                content: "";
                position: absolute;
                left: 50%;
                top: 50%;
                width: 8px;
                height: 8px;
                margin: -4px;
                border-radius: 50%;
                background: #d3aa43;
                box-shadow:
                    0 0 0 2px #5f4817,
                    0 0 5px rgba(235, 194, 78, 0.35);
                z-index: 6;
            }

            #snow-remnawave .snow-remnawave-numeral {
                position: absolute;
                z-index: 3;
                color: #e4c15b;
                font-family: "Times New Roman", Georgia, serif;
                font-size: 11px;
                font-weight: 700;
                line-height: 1;
                text-shadow: 0 1px 2px rgba(0, 0, 0, 0.95);
                transform: translate(-50%, -50%);
            }

            #snow-remnawave .n12 { left: 50%; top: 11%; }
            #snow-remnawave .n1  { left: 70%; top: 16%; }
            #snow-remnawave .n2  { left: 84%; top: 30%; }
            #snow-remnawave .n3  { left: 90%; top: 50%; }
            #snow-remnawave .n4  { left: 84%; top: 70%; }
            #snow-remnawave .n5  { left: 70%; top: 84%; }
            #snow-remnawave .n6  { left: 50%; top: 89%; }
            #snow-remnawave .n7  { left: 30%; top: 84%; }
            #snow-remnawave .n8  { left: 16%; top: 70%; }
            #snow-remnawave .n9  { left: 10%; top: 50%; }
            #snow-remnawave .n10 { left: 16%; top: 30%; }
            #snow-remnawave .n11 { left: 30%; top: 16%; }

            #snow-remnawave .snow-remnawave-hand {
                position: absolute;
                left: 50%;
                bottom: 50%;
                transform-origin: 50% 100%;
                border-radius: 999px;
                z-index: 5;
            }

            #snow-remnawave .snow-remnawave-hand.hour {
                width: 4px;
                height: 27px;
                margin-left: -2px;
                background: linear-gradient(to top, #9f7a20, #e4c15b);
                box-shadow: 0 0 2px rgba(228, 193, 91, 0.35);
            }

            #snow-remnawave .snow-remnawave-hand.minute {
                width: 3px;
                height: 38px;
                margin-left: -1.5px;
                background: linear-gradient(to top, #9f7a20, #e4c15b);
                box-shadow: 0 0 2px rgba(228, 193, 91, 0.35);
            }

            #snow-remnawave .snow-remnawave-hand.second {
                width: 1px;
                height: 41px;
                margin-left: -0.5px;
                background: #d42d36;
            }

            #snow-remnawave .snow-remnawave-countdown {
                margin-top: 8px;
                padding: 8px 9px 9px;
                border: 1px solid rgba(220, 183, 77, 0.42);
                border-radius: 8px;
                background: rgba(7, 11, 8, 0.78);
                color: #f3ead0;
                font-family: Arial, sans-serif;
                font-size: 11px;
                font-weight: 700;
                line-height: 1.24;
                text-align: center;
                text-shadow: 0 1px 2px rgba(0, 0, 0, 0.8);
                box-shadow:
                    inset 0 0 0 1px rgba(255, 255, 255, 0.025),
                    0 3px 7px rgba(0, 0, 0, 0.26);
            }

            #snow-remnawave .snow-remnawave-countdown strong {
                display: block;
                margin-top: 3px;
                color: #e7c55e;
                font-size: 16px;
                line-height: 1.1;
            }

            #snow-remnawave .snow-remnawave-timezone {
                display: block;
                margin-top: 3px;
                color: rgba(226, 229, 216, 0.62);
                font-size: 8px;
                font-weight: 500;
                line-height: 1.1;
            }

            html.snow-remnawave-modal-open #snow-remnawave .snow-remnawave-chimes,
            html.snow-remnawave-modal-open #snow-remnawave .snow-remnawave-snowbank {
                opacity: 0;
                transition: opacity 0.16s ease;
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

                #snow-remnawave .snow-remnawave-drift.d1 {
                    height: 24px;
                }

                #snow-remnawave .snow-remnawave-drift.d2 {
                    height: 30px;
                    bottom: 14px;
                }

                #snow-remnawave .snow-remnawave-drift.d3 {
                    height: 22px;
                    bottom: 18px;
                }

                #snow-remnawave .snow-remnawave-drift.d4 {
                    height: 32px;
                    bottom: 13px;
                }

                #snow-remnawave .snow-remnawave-drift.d5 {
                    height: 25px;
                }

                #snow-remnawave .snow-remnawave-chimes {
                    top: 4px;
                    right: -12px;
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
                    <span class="snow-remnawave-timezone" id="snow-remnawave-timezone"></span>
                </div>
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

                const hourHand = container.querySelector('.snow-remnawave-hand.hour');
                const minuteHand = container.querySelector('.snow-remnawave-hand.minute');
                const secondHand = container.querySelector('.snow-remnawave-hand.second');
                const daysLabel = document.getElementById('snow-remnawave-days');
                const textLabel = document.getElementById('snow-remnawave-label');
                const timezoneLabel = document.getElementById('snow-remnawave-timezone');
                const userTimeZone =
                    Intl.DateTimeFormat().resolvedOptions().timeZone || 'UTC';

                const timeFormatter = new Intl.DateTimeFormat('ru-RU', {
                    timeZone: userTimeZone,
                    hour: '2-digit',
                    minute: '2-digit',
                    second: '2-digit',
                    hourCycle: 'h23'
                });

                const dateFormatter = new Intl.DateTimeFormat('en-CA', {
                    timeZone: userTimeZone,
                    year: 'numeric',
                    month: '2-digit',
                    day: '2-digit'
                });

                const timeZoneNameFormatter = new Intl.DateTimeFormat('ru-RU', {
                    timeZone: userTimeZone,
                    timeZoneName: 'short'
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
                    const timeParts = partsToObject(timeFormatter.formatToParts(now));
                    const hours = Number(timeParts.hour || 0) % 12;
                    const minutes = Number(timeParts.minute || 0);
                    const seconds = Number(timeParts.second || 0);

                    if (hourHand) {
                        hourHand.style.transform =
                            'rotate(' + (hours * 30 + minutes * 0.5) + 'deg)';
                    }

                    if (minuteHand) {
                        minuteHand.style.transform =
                            'rotate(' + (minutes * 6 + seconds * 0.1) + 'deg)';
                    }

                    if (secondHand) {
                        secondHand.style.transform = 'rotate(' + (seconds * 6) + 'deg)';
                    }
                };

                const updateCountdown = () => {
                    const now = new Date();
                    const dateParts = partsToObject(dateFormatter.formatToParts(now));
                    const year = Number(dateParts.year);
                    const month = Number(dateParts.month);
                    const day = Number(dateParts.day);

                    if (month === 1 && day === 1) {
                        if (textLabel) textLabel.textContent = 'С Новым годом!';
                        if (daysLabel) daysLabel.textContent = '';
                    } else {
                        const todayUtc = Date.UTC(year, month - 1, day);
                        const targetUtc = Date.UTC(year + 1, 0, 1);
                        const days = Math.ceil((targetUtc - todayUtc) / 86400000);

                        if (textLabel) textLabel.textContent = 'До Нового года осталось';
                        if (daysLabel) {
                            daysLabel.textContent = days + ' ' + pluralDays(days);
                        }
                    }

                    if (timezoneLabel) {
                        const zoneParts = timeZoneNameFormatter.formatToParts(now);
                        const shortZone = zoneParts.find(
                            (part) => part.type === 'timeZoneName'
                        );
                        timezoneLabel.textContent =
                            (shortZone ? shortZone.value + ' · ' : '') + userTimeZone;
                    }
                };

                const syncModalState = () => {
                    const modalOpen = Boolean(
                        document.querySelector(
                            '[role="dialog"], .mantine-Modal-content, .mantine-Drawer-content'
                        )
                    );

                    document.documentElement.classList.toggle(
                        'snow-remnawave-modal-open',
                        modalOpen
                    );
                };

                const observer = new MutationObserver(syncModalState);
                observer.observe(document.body, {
                    childList: true,
                    subtree: true
                });

                updateClock();
                updateCountdown();
                syncModalState();

                window.setInterval(updateClock, 1000);
                window.setInterval(updateCountdown, 60000);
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
