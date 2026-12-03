<p align="center">
  <img src="docs/banner.png" alt="MacFan Pro — управление кулером для Apple Silicon" width="100%">
</p>

<p align="center">
  <a href="https://github.com/4eu3/macfan-pro/releases/latest"><img src="https://img.shields.io/github/v/release/4eu3/macfan-pro?style=flat-square&color=34c759&label=release" alt="Последний релиз"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-000000?style=flat-square&logo=apple&logoColor=white" alt="macOS 14+">
  <img src="https://img.shields.io/badge/Apple%20Silicon-arm64-0a84ff?style=flat-square" alt="Apple Silicon">
  <img src="https://img.shields.io/badge/Swift-5.10%2B-f05138?style=flat-square&logo=swift&logoColor=white" alt="Swift">
  <a href="https://github.com/4eu3/macfan-pro/actions/workflows/build.yml"><img src="https://github.com/4eu3/macfan-pro/actions/workflows/build.yml/badge.svg" alt="Сборка"></a>
    <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-34c759?style=flat-square" alt="Лицензия MIT"></a>
</p>

<h3 align="center">Тихо, когда можно. Холодно, когда нужно.</h3>

<p align="center">
  Нативное приложение для строки меню macOS: реальные датчики AppleSMC и управление кулером на Apple Silicon.
</p>

<p align="center">
  <a href="https://github.com/4eu3/macfan-pro/releases/latest"><b>Скачать</b></a> ·
  <a href="#-возможности">Возможности</a> ·
  <a href="#-установка">Установка</a> ·
  <a href="#-сборка-из-исходников">Сборка</a> ·
  <a href="README.md">English</a>
</p>

---

## Зачем MacFan Pro?

<table>
<tr>
<td width="33%" valign="top">
<h3>🌡️ Настоящие данные SMC</h3>
Температуры ядер CPU, кластеров GPU, памяти, SSD, блока питания и беспроводного модуля читаются напрямую из AppleSMC. Никакой «приблизительной температуры процессора».
</td>
<td width="33%" valign="top">
<h3>🎛️ Реальное управление кулером</h3>
Режимы System, Max и Auto Max через компактный привилегированный helper. Правила по любому датчику, плавный разгон и watchdog, возвращающий автоматику через 15 секунд.
</td>
<td width="33%" valign="top">
<h3>🪶 Нативно и легко</h3>
SwiftUI + AppKit, небольшой C-мост к SMC и никакого Electron. Живёт в строке меню, запускается мгновенно и не мешает.
</td>
</tr>
</table>

<p align="center">
  <img src="docs/main.png" alt="Главное окно MacFan Pro" width="92%">
</p>

## ✨ Возможности

| | |
|---|---|
| **Строка меню** | Температура CPU, GPU и текущие обороты кулера. Вертикальная/горизонтальная раскладка, короткие подписи, цветовая индикация. |
| **Подробные датчики** | Все найденные датчики SMC по категориям CPU, GPU, корпус, диски, плата, память, питание и wireless. С отметками исторического максимума. |
| **Режимы кулера** | `System` — управление macOS, `Max` — максимум, `Auto Max` — правила по датчикам, плюс ручной процент. |
| **Правила Auto Max** | Например: «Main Fan на 100%, если Highest CPU выше 80 °C». Можно добавлять несколько правил, выбирать любой датчик и включать плавный разгон. |
| **Безопасность** | Возврат к системному управлению при выходе, при сне (опционально) и через 15 секунд без heartbeat от приложения. |
| **Полные настройки** | Автозапуск, режим Normal/Background, частота обновления, глобальные горячие клавиши, °C/°F, строка меню, уведомления, SMTP-почта, CSV-логи и helper. |
| **Диагностика** | Состояние кулера, датчиков и батареи, статус последнего выключения. |
| **Приватность** | Без аналитики, трекинга и облачных аккаунтов. Всё остаётся на вашем Mac. |

<table>
<tr>
<td width="40%" valign="top">
<img src="docs/popover.png" alt="Шторка MacFan Pro" width="100%">
</td>
<td width="60%" valign="top">
<img src="docs/settings-fan.png" alt="Настройки кулера MacFan Pro" width="100%">
</td>
</tr>
<tr>
<td align="center"><sub>Шторка: CPU, GPU, обороты и режим кулера.</sub></td>
<td align="center"><sub>Правила Auto Max и статус helper.</sub></td>
</tr>
</table>

## 🚀 Установка

1. Скачайте **`MacFanPro-1.0.0.zip`** из [Releases](https://github.com/4eu3/macfan-pro/releases/latest).
2. Переместите `MacFanPro.app` в `/Applications`.
3. Запустите. Сборка подписана ad-hoc и не нотаризована Apple, поэтому при первом запуске может потребоваться **ПКМ → Открыть**.
4. Нажмите на элемент MacFan Pro в строке меню.

> **Для управления кулером нужен helper.** Откройте **Settings → Fan → Install Fan Helper…** и введите пароль администратора. Без helper приложение показывает температуры и обороты, но остаётся в режиме только чтения.

### Что устанавливается

| Путь | Назначение |
|---|---|
| `/Library/PrivilegedHelperTools/com.macfanpro.helper` | Небольшой root-демон, который пишет два SMC-ключа кулера. |
| `/Library/LaunchDaemons/com.macfanpro.helper.plist` | Описание launchd-сервиса. |
| `/var/run/com.macfanpro.helper.sock` | Локальный Unix-сокет, доступен только консольному пользователю. |

Удалить helper можно через **Settings → Fan → Remove Helper…** или командой:

```bash
sudo /Applications/MacFanPro.app/Contents/Resources/uninstall-helper.sh
```

### Безопасность

Управление кулером меняет реальное поведение оборудования. MacFan Pro возвращает автоматический режим при выходе, а watchdog возвращает управление через 15 секунд, если приложение пропало. Тем не менее ручные обороты и агрессивные правила — на ваш риск. ПО распространяется по MIT без гарантий.

## 🖥️ Совместимость

| | |
|---|---|
| **Проверено на** | Mac mini (2024), Apple M4, 10 ядер CPU, 10 ядер GPU, 16 ГБ, macOS 27.0.1 |
| **Минимальная ОС** | macOS 14 Sonoma |
| **Архитектура** | Apple Silicon (arm64) |
| **Управление кулером** | Путь Mac mini с одним вентилятором (`F0Md` / `F0Tg`). Helper написан с поддержкой нескольких вентиляторов, но интерфейс пока показывает основной. |
| **Датчики** | Курируемые карты для M1–M4 и автоматический fallback. Generic Sensor Mode показывает все температурные ключи SMC. |

> **Intel Macs:** приложение рассчитано на Apple Silicon. Настройка CPU Throttle Fix присутствует для совместимости с интерфейсом, но на Apple Silicon отключена.

## 🔨 Сборка из исходников

**Требования:** macOS 14+, Apple Silicon, Command Line Tools (`xcode-select --install`). Полный Xcode не обязателен.

```bash
git clone https://github.com/4eu3/macfan-pro.git
cd macfan-pro
./build.sh
open Build/MacFanPro.app
```

`build.sh`:

- компилирует C-мост к AppleSMC через `clang`;
- собирает SwiftUI-приложение и привилегированный helper;
- собирает и подписывает `Build/MacFanPro.app` ad-hoc подписью;
- при несовпадении версий Swift и SDK автоматически использует исправленную копию SDK.

Пересобрать релизный архив и контрольную сумму:

```bash
./scripts/package-release.sh
```

## 🧱 Архитектура

```text
┌─────────────────────────────┐        Unix socket        ┌────────────────────────────┐
│ MacFan Pro.app              │  JSON команды / ответы    │ com.macfanpro.helper       │
│ SwiftUI UI · AppModel       │ ◀───────────────────────▶ │ root launch daemon          │
│ опрос датчиков · правила    │                           │ пишет F0Md / F0Tg          │
└──────────────┬──────────────┘                           └──────────────┬─────────────┘
               │                                                         │
               ▼                                                         ▼
      ┌─────────────────┐                                       ┌──────────────────┐
      │ CSMC C library  │                                       │ AppleSMC (IOKit) │
      │ чтение / запись │                                       │ температурные    │
      └─────────────────┘                                       │ ключи            │
                                                                └──────────────────┘
```

```text
Sources/
  CSMC/                 C-клиент AppleSMC
  MacFanPro/
    Models/             датчики, настройки, правила, helper-клиент, логи, уведомления
    Views/              главное окно, popover, семь вкладок настроек
    AppDelegate.swift   жизненный цикл, окна, меню
    StatusItemController.swift
    HotKeyManager.swift
  MacFanProHelper/      привилегированный демон
Resources/              Info.plist, иконка, скрипты helper
scripts/                генерация иконки/баннера, упаковка релиза
docs/                   скриншоты
```

Карта SMC-ключей находится в `SensorCatalog.swift`. Запись оборотов специально опрашивает SMC до подтверждения: на Mac mini M4 новые значения применяются асинхронно.

## 🗺️ Планы

- [ ] Developer ID подпись и нотаризация для запуска без предупреждений
- [ ] Интерфейс для нескольких вентиляторов и отдельные кривые
- [ ] SMART-температуры дисков
- [ ] Русская и немецкая локализация интерфейса
- [ ] Обновления через Sparkle
- [ ] Больше поколений Apple Silicon в курируемой карте датчиков

## 🩺 Решение проблем

<details>
<summary><b>Температура на мгновение показывает 1 °C</b></summary>

Некоторые датчики Apple Silicon могут кратковременно отдавать `1.0`. MacFan Pro отбрасывает значения ниже 5 °C и выше 120 °C, сохраняет последнее корректное показание и не учитывает невозможные значения CPU/GPU в сводных метриках.
</details>

<details>
<summary><b>В шторке написано «Fan control is read-only»</b></summary>

Helper не установлен или не запущен. Попробуйте **Settings → Fan → Install Fan Helper…**, затем проверьте:

```bash
ls -l /var/run/com.macfanpro.helper.sock
sudo launchctl print system/com.macfanpro.helper
tail -50 /var/log/macfanpro-helper.log
```
</details>

<details>
<summary><b>«Запускать при входе» не сохраняется</b></summary>

Переместите приложение в `/Applications` и переключите опцию заново: `SMAppService` привязывает login item к пути приложения.
</details>

Дополнительно: [README.md](README.md) · [создать issue](https://github.com/4eu3/macfan-pro/issues).

## 🤝 Участие

Issues и pull requests приветствуются. Для новых карт датчиков укажите `hw.model`, название чипа и проверенные SMC-ключи. Изменения, затрагивающие запись в SMC, проверяйте особенно внимательно.

## 📜 Лицензия и благодарности

MIT — см. [LICENSE](LICENSE).

MacFan Pro — независимый проект, **не связанный с Tunabelly Software или TG Pro**. TG Pro вдохновил набор функций и общую компоновку; код и ресурсы TG Pro не используются. Спасибо open-source-сообществу macOS за документацию AppleSMC, включая [полевые заметки smctl для Mac mini M4](https://github.com/leaperone/smctl/blob/main/docs/field-notes-m4-mini.md), которые помогли учесть асинхронную запись SMC.

<p align="center">
  <sub>Сделано на SwiftUI, AppKit, IOKit и с уважением к шуму кулера.</sub><br>
  <sub>Если MacFan Pro спас ваши уши — поставьте репозиторию ⭐.</sub>
</p>
