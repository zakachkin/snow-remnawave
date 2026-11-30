# ❄️ Snow Remnawave

Скрипт добавляет эффект падающего снега в форк **zakachkin/subscription-page**.

Совместимость обновлена под текущую архитектуру Subscription Page v8+: установщик больше не подменяет страницу устаревшим HTML-шаблоном и не пытается угадывать имена `index-*.js` / `index-*.css`.

## Что делает скрипт

`snow.sh` берёт актуальный `/opt/app/frontend/index.html` прямо из запущенного контейнера `remnawave-subscription-page`, добавляет только CSS/JS эффекта снега и сохраняет резервную копию исходного файла.

Это сохраняет все изменения текущего форка, включая его актуальный frontend, EJS-переменные страницы, Happ/QR-функции и дальнейшие изменения сборки.

Целевой образ:

```text
zakachkin/subscription-page:main
```

Контейнер по умолчанию:

```text
remnawave-subscription-page
```

## Установка

```bash
git clone https://github.com/zakachkin/snow-remnawave.git
cd snow-remnawave
chmod +x snow.sh
./snow.sh install
```

Без аргументов `./snow.sh` также выполняет установку.

После изменения `index.html` контейнер автоматически перезапускается, потому что Subscription Page компилирует EJS-шаблон страницы при старте приложения.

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

Если контейнер был пересоздан через Docker Compose, патч также исчезает вместе со старым контейнером. После обновления образа просто запусти `./snow.sh install` ещё раз — патч будет применён поверх новой версии страницы.

## Другое имя контейнера

Если контейнер называется иначе:

```bash
SNOW_REMNAWAVE_CONTAINER=my-subscription-page ./snow.sh install
```

## Пример

<p align="left">
  <img src="https://raw.githubusercontent.com/zakachkin/snow-remnawave/main/demo.gif" alt="Demo" width="300">
</p>

## Важно

- Скрипт рассчитан на **zakachkin/subscription-page**.
- Он не изменяет исходники Subscription Page и не трогает Docker-образ.
- Патч применяется только к текущему контейнеру.
- После обновления/пересоздания контейнера установку нужно выполнить снова.

## Автор

**Zakachkin**
