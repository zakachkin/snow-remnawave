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

            /* Fluffy garland with soft, irregular needles rather than a hard pixel border. */
            #snow-remnawave .snow-remnawave-tinsel {
                position: absolute;
                z-index: 4;
                opacity: 0.96;
                filter:
                    drop-shadow(0 2px 3px rgba(0, 0, 0, 0.28))
                    drop-shadow(0 0 7px rgba(12, 104, 43, 0.22));
            }

            #snow-remnawave .snow-remnawave-tinsel::before,
            #snow-remnawave .snow-remnawave-tinsel::after {
                content: "";
                position: absolute;
                border-radius: 999px;
                opacity: 0.88;
            }

            #snow-remnawave .snow-remnawave-tinsel.top {
                top: -5px;
                left: -18px;
                right: -18px;
                height: 30px;
                border-radius: 0 0 24px 24px;
                background:
                    radial-gradient(ellipse at 4% 72%, rgba(52, 153, 77, 0.95) 0 9px, transparent 10px),
                    radial-gradient(ellipse at 12% 35%, rgba(23, 112, 52, 0.98) 0 11px, transparent 12px),
                    radial-gradient(ellipse at 20% 75%, rgba(43, 143, 70, 0.96) 0 10px, transparent 11px),
                    radial-gradient(ellipse at 31% 32%, rgba(14, 88, 42, 0.98) 0 12px, transparent 13px),
                    radial-gradient(ellipse at 43% 72%, rgba(55, 159, 80, 0.94) 0 10px, transparent 11px),
                    radial-gradient(ellipse at 55% 36%, rgba(19, 105, 49, 0.98) 0 12px, transparent 13px),
                    radial-gradient(ellipse at 68% 74%, rgba(49, 150, 75, 0.95) 0 10px, transparent 11px),
                    radial-gradient(ellipse at 80% 34%, rgba(13, 86, 40, 0.98) 0 12px, transparent 13px),
                    radial-gradient(ellipse at 92% 70%, rgba(48, 147, 73, 0.95) 0 10px, transparent 11px),
                    linear-gradient(180deg, #123f25 0%, #0c5d2f 45%, #0a4926 100%);
            }

            #snow-remnawave .snow-remnawave-tinsel.top::before {
                inset: -9px -2px 8px;
                background:
                    repeating-linear-gradient(
                        72deg,
                        transparent 0 8px,
                        rgba(76, 182, 101, 0.72) 8px 10px,
                        transparent 10px 17px
                    ),
                    repeating-linear-gradient(
                        108deg,
                        transparent 0 10px,
                        rgba(28, 121, 57, 0.8) 10px 12px,
                        transparent 12px 19px
                    );
                filter: blur(0.35px);
            }

            #snow-remnawave .snow-remnawave-tinsel.top::after {
                left: 0;
                right: 0;
                bottom: -7px;
                height: 16px;
                background:
                    radial-gradient(ellipse at 7% 20%, rgba(41, 136, 68, 0.82) 0 7px, transparent 8px),
                    radial-gradient(ellipse at 19% 65%, rgba(17, 100, 47, 0.9) 0 8px, transparent 9px),
                    radial-gradient(ellipse at 34% 18%, rgba(51, 154, 77, 0.82) 0 7px, transparent 8px),
                    radial-gradient(ellipse at 50% 68%, rgba(19, 103, 49, 0.9) 0 8px, transparent 9px),
                    radial-gradient(ellipse at 66% 20%, rgba(47, 149, 74, 0.82) 0 7px, transparent 8px),
                    radial-gradient(ellipse at 82% 65%, rgba(16, 96, 45, 0.9) 0 8px, transparent 9px),
                    radial-gradient(ellipse at 95% 22%, rgba(49, 151, 75, 0.82) 0 7px, transparent 8px);
            }

            #snow-remnawave .snow-remnawave-tinsel.left,
            #snow-remnawave .snow-remnawave-tinsel.right {
                top: -14px;
                bottom: 34px;
                width: 29px;
                border-radius: 0 22px 22px 0;
                background:
                    radial-gradient(ellipse at 72% 5%, rgba(52, 153, 77, 0.95) 0 9px, transparent 10px),
                    radial-gradient(ellipse at 35% 13%, rgba(23, 112, 52, 0.98) 0 11px, transparent 12px),
                    radial-gradient(ellipse at 74% 22%, rgba(43, 143, 70, 0.96) 0 10px, transparent 11px),
                    radial-gradient(ellipse at 32% 34%, rgba(14, 88, 42, 0.98) 0 12px, transparent 13px),
                    radial-gradient(ellipse at 72% 46%, rgba(55, 159, 80, 0.94) 0 10px, transparent 11px),
                    radial-gradient(ellipse at 36% 58%, rgba(19, 105, 49, 0.98) 0 12px, transparent 13px),
                    radial-gradient(ellipse at 74% 71%, rgba(49, 150, 75, 0.95) 0 10px, transparent 11px),
                    radial-gradient(ellipse at 34% 84%, rgba(13, 86, 40, 0.98) 0 12px, transparent 13px),
                    radial-gradient(ellipse at 70% 96%, rgba(48, 147, 73, 0.95) 0 10px, transparent 11px),
                    linear-gradient(90deg, #123f25 0%, #0c5d2f 48%, #0a4926 100%);
            }

            #snow-remnawave .snow-remnawave-tinsel.left {
                left: -5px;
            }

            #snow-remnawave .snow-remnawave-tinsel.right {
                right: -5px;
                transform: scaleX(-1);
            }

            #snow-remnawave .snow-remnawave-tinsel.left::before,
            #snow-remnawave .snow-remnawave-tinsel.right::before {
                inset: -2px 8px -2px -9px;
                background:
                    repeating-linear-gradient(
                        14deg,
                        transparent 0 8px,
                        rgba(76, 182, 101, 0.7) 8px 10px,
                        transparent 10px 17px
                    ),
                    repeating-linear-gradient(
                        -14deg,
                        transparent 0 10px,
                        rgba(28, 121, 57, 0.8) 10px 12px,
                        transparent 12px 19px
                    );
                filter: blur(0.35px);
            }

            #snow-remnawave .snow-remnawave-tinsel.left::after,
            #snow-remnawave .snow-remnawave-tinsel.right::after {
                top: 0;
                bottom: 0;
                right: -7px;
                width: 16px;
                background:
                    radial-gradient(ellipse at 20% 7%, rgba(41, 136, 68, 0.82) 0 7px, transparent 8px),
                    radial-gradient(ellipse at 65% 19%, rgba(17, 100, 47, 0.9) 0 8px, transparent 9px),
                    radial-gradient(ellipse at 18% 34%, rgba(51, 154, 77, 0.82) 0 7px, transparent 8px),
                    radial-gradient(ellipse at 68% 50%, rgba(19, 103, 49, 0.9) 0 8px, transparent 9px),
                    radial-gradient(ellipse at 20% 66%, rgba(47, 149, 74, 0.82) 0 7px, transparent 8px),
                    radial-gradient(ellipse at 65% 82%, rgba(16, 96, 45, 0.9) 0 8px, transparent 9px),
                    radial-gradient(ellipse at 22% 95%, rgba(49, 151, 75, 0.82) 0 7px, transparent 8px);
            }

            #snow-remnawave .snow-remnawave-snowbank {
                position: absolute;
                left: -4%;
                right: -4%;
                bottom: -10px;
                z-index: 5;
                height: 54px;
                background:
                    radial-gradient(ellipse at 5% 100%, #ffffff 0 50%, transparent 51%),
                    radial-gradient(ellipse at 20% 100%, #f8fbff 0 56%, transparent 57%),
                    radial-gradient(ellipse at 37% 100%, #ffffff 0 52%, transparent 53%),
                    radial-gradient(ellipse at 55% 100%, #f5f9ff 0 58%, transparent 59%),
                    radial-gradient(ellipse at 73% 100%, #ffffff 0 51%, transparent 52%),
                    radial-gradient(ellipse at 90% 100%, #f7fbff 0 57%, transparent 58%);
                background-size:
                    23% 46px,
                    28% 52px,
                    25% 45px,
                    30% 54px,
                    25% 46px,
                    28% 52px;
                background-position:
                    0 9px,
                    14% 3px,
                    33% 10px,
                    50% 0,
                    69% 9px,
                    86% 3px;
                background-repeat: no-repeat;
                filter: drop-shadow(0 -3px 4px rgba(173, 211, 238, 0.22));
            }

            #snow-remnawave .snow-remnawave-snowbank::before {
                content: "";
                position: absolute;
                left: 3%;
                right: 3%;
                bottom: 2px;
                height: 21px;
                border-radius: 50%;
                background:
                    radial-gradient(ellipse at 18% 100%, rgba(207, 228, 244, 0.55) 0 27%, transparent 28%),
                    radial-gradient(ellipse at 54% 100%, rgba(216, 235, 248, 0.55) 0 30%, transparent 31%),
                    radial-gradient(ellipse at 84% 100%, rgba(204, 226, 242, 0.46) 0 25%, transparent 26%);
                opacity: 0.72;
            }

            #snow-remnawave .snow-remnawave-snowbank::after {
                content: "";
                position: absolute;
                left: 0;
                right: 0;
                bottom: -12px;
                height: 30px;
                background: linear-gradient(to bottom, #f8fbff, #edf5fb);
            }

            #snow-remnawave .snow-remnawave-chimes {
                position: absolute;
                top: 18px;
                right: 20px;
                z-index: 7;
                width: 176px;
                height: 186px;
                filter: drop-shadow(0 8px 8px rgba(0, 0, 0, 0.38));
            }

            #snow-remnawave .snow-remnawave-chimes-roof {
                position: absolute;
                top: 0;
                left: 42px;
                width: 92px;
                height: 32px;
                clip-path: polygon(50% 0, 100% 100%, 0 100%);
                background: linear-gradient(135deg, #75131d, #ab1e2a 52%, #5e0d15);
                border-bottom: 2px solid rgba(236, 195, 91, 0.72);
            }

            #snow-remnawave .snow-remnawave-chimes-body {
                position: absolute;
                top: 27px;
                left: 16px;
                width: 144px;
                height: 150px;
                border: 2px solid rgba(224, 188, 88, 0.72);
                border-radius: 10px 10px 14px 14px;
                background:
                    linear-gradient(90deg, rgba(255, 255, 255, 0.05), transparent 35%),
                    linear-gradient(160deg, #173927 0, #10271c 52%, #0a1b13 100%);
                box-shadow:
                    inset 0 0 0 2px rgba(37, 92, 60, 0.45),
                    inset 0 -12px 22px rgba(0, 0, 0, 0.26);
            }

            #snow-remnawave .snow-remnawave-clock {
                position: absolute;
                top: 10px;
                left: 34px;
                width: 76px;
                height: 76px;
                border: 4px solid #d8b75b;
                border-radius: 50%;
                background:
                    repeating-conic-gradient(
                        from -1deg,
                        rgba(79, 55, 10, 0.95) 0 2deg,
                        transparent 2deg 30deg
                    ),
                    radial-gradient(circle at 42% 34%, #fffef6 0, #f5ecc8 72%, #d5c07d 100%);
                box-shadow:
                    0 0 0 2px #70581c,
                    inset 0 0 10px rgba(70, 50, 5, 0.22);
            }

            #snow-remnawave .snow-remnawave-clock::after {
                content: "";
                position: absolute;
                left: 50%;
                top: 50%;
                width: 7px;
                height: 7px;
                margin: -3.5px;
                border-radius: 50%;
                background: #6b151b;
                z-index: 5;
            }

            #snow-remnawave .snow-remnawave-hand {
                position: absolute;
                left: 50%;
                bottom: 50%;
                transform-origin: 50% 100%;
                border-radius: 999px;
                z-index: 4;
            }

            #snow-remnawave .snow-remnawave-hand.hour {
                width: 4px;
                height: 21px;
                margin-left: -2px;
                background: #202020;
            }

            #snow-remnawave .snow-remnawave-hand.minute {
                width: 3px;
                height: 29px;
                margin-left: -1.5px;
                background: #202020;
            }

            #snow-remnawave .snow-remnawave-hand.second {
                width: 1px;
                height: 31px;
                margin-left: -0.5px;
                background: #b11f2a;
            }

            #snow-remnawave .snow-remnawave-countdown {
                position: absolute;
                left: 8px;
                right: 8px;
                bottom: 10px;
                padding: 8px 8px 9px;
                border: 1px solid rgba(221, 186, 86, 0.5);
                border-radius: 8px;
                background: rgba(4, 15, 10, 0.76);
                color: #f8f1d7;
                font-family: Arial, sans-serif;
                font-size: 11px;
                font-weight: 700;
                line-height: 1.24;
                text-align: center;
                text-shadow: 0 1px 2px rgba(0, 0, 0, 0.72);
            }

            #snow-remnawave .snow-remnawave-countdown strong {
                display: block;
                margin-top: 3px;
                color: #f4d16d;
                font-size: 16px;
                line-height: 1.1;
            }

            #snow-remnawave .snow-remnawave-timezone {
                display: block;
                margin-top: 3px;
                color: rgba(234, 239, 222, 0.74);
                font-size: 8px;
                font-weight: 500;
                line-height: 1.1;
            }

            html.snow-remnawave-modal-open #snow-remnawave .snow-remnawave-chimes,
            html.snow-remnawave-modal-open #snow-remnawave .snow-remnawave-tinsel,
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
                #snow-remnawave .snow-remnawave-tinsel.top {
                    height: 25px;
                }

                #snow-remnawave .snow-remnawave-tinsel.left,
                #snow-remnawave .snow-remnawave-tinsel.right {
                    width: 23px;
                }

                #snow-remnawave .snow-remnawave-snowbank {
                    height: 36px;
                    bottom: -8px;
                    background-size:
                        23% 31px,
                        28% 35px,
                        25% 30px,
                        30% 37px,
                        25% 31px,
                        28% 35px;
                }

                #snow-remnawave .snow-remnawave-chimes {
                    top: 9px;
                    right: 6px;
                    transform: scale(0.78);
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
            <div class="snow-remnawave-tinsel top"></div>
            <div class="snow-remnawave-tinsel left"></div>
            <div class="snow-remnawave-tinsel right"></div>

            <div class="snow-remnawave-snowbank"></div>

            <div class="snow-remnawave-chimes">
                <div class="snow-remnawave-chimes-roof"></div>
                <div class="snow-remnawave-chimes-body">
                    <div class="snow-remnawave-clock">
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
