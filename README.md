# ❄️ Snow Remnawave

Праздничное оформление для **Remnawave Subscription Page**: падающий снег, сугробы, куранты, анимированный Дед Мороз и фейерверк.

Скрипт не привязан к конкретному форку или Docker-образу. Он берёт текущий `index.html` прямо из запущенного контейнера, аккуратно добавляет CSS/JS праздничной сцены и сохраняет резервную копию исходного файла.

## Совместимость

По умолчанию скрипт рассчитан на стандартную структуру Remnawave Subscription Page:

```text
container: remnawave-subscription-page
index:     /opt/app/frontend/index.html
```

Если у тебя другое имя контейнера или другой путь к `index.html`, их можно переопределить через переменные окружения.

То есть скрипт подходит не только для `zakachkin/subscription-page`, а для обычных и кастомных установок Remnawave Subscription Page, если в контейнере доступен HTML-файл страницы.

## Что делает скрипт

`snow.sh`:

- берёт актуальный `index.html` из запущенного контейнера;
- не подменяет frontend своей копией;
- добавляет только праздничные CSS/JS-вставки;
- сохраняет исходный `index.html` в резервную копию;
- перезапускает контейнер после установки;
- умеет проверять состояние и полностью удалить патч.

Текущая праздничная сцена включает:

- падающий снег;
- нижний сугроб;
- куранты и отсчёт до Нового года;
- Деда Мороза, который выходит по снегу;
- сцену с шампанским;
- запуск ракеты и серию фейерверков;
- блокировку страницы на время интро и автоматическое возвращение кликов после его завершения.

## Установка

```bash
git clone https://github.com/zakachkin/snow-remnawave.git
cd snow-remnawave
chmod +x snow.sh
./snow.sh install
```

Без аргументов `./snow.sh` также выполняет установку.

После изменения `index.html` контейнер автоматически перезапускается.

## Проверка

```bash
./snow.sh status
```

Результат:

```text
installed
```

или:

```text
not installed
```

## Удаление

```bash
./snow.sh remove
```

Скрипт восстановит сохранённый исходный `index.html` и перезапустит контейнер.

Если контейнер был пересоздан или обновлён через Docker Compose, патч исчезнет вместе со старым контейнером. После обновления просто снова запусти:

```bash
./snow.sh install
```

## Другое имя контейнера

```bash
SNOW_REMNAWAVE_CONTAINER=my-subscription-page ./snow.sh install
```

## Другой путь к index.html

```bash
SNOW_REMNAWAVE_INDEX_PATH=/app/frontend/index.html ./snow.sh install
```

Обе настройки можно использовать одновременно:

```bash
SNOW_REMNAWAVE_CONTAINER=my-subscription-page \
SNOW_REMNAWAVE_INDEX_PATH=/app/frontend/index.html \
./snow.sh install
```

## Пример

<p align="left">
  <img src="https://raw.githubusercontent.com/zakachkin/snow-remnawave/main/demo.gif" alt="Snow Remnawave demo" width="300">
</p>

## Важно

- Скрипт не изменяет исходники Remnawave Subscription Page и не пересобирает Docker-образ.
- Патч применяется только к текущему контейнеру.
- После пересоздания контейнера установку нужно выполнить снова.
- Для нестандартной сборки должен быть доступен HTML-файл страницы, в который можно вставить CSS перед `</head>` и JS перед `</body>`.

## Автор

**Zakachkin**
