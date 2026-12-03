# Ядро Nanomig AGA (Amiga 1200) для Karabas Go / Mini / Mini G

[English version](README.md)

Amiga с чипсетом AGA и процессором 68020 (A1200 — насколько позволяет ПЛИС) для плат семейства
Karabas Go. Основа — порт [NanoMig](https://github.com/harbaum/NanoMig) для плат Karabas
([karabas-go-core-nanomig](https://github.com/andykarpov/karabas-go-core-nanomig), A500), то есть
[Minimig](https://ru.wikipedia.org/wiki/Minimig) из проекта MiSTer (Minimig-AGA) с процессором
TG68K. Это ядро добавляет чипсет AGA, режим 68020 у TG68K и IDE-диск из MiST Minimig-AGA — на
Xilinx Spartan-6 XC6SLX25 плат Karabas.

| Плата | Файл ядра | Видео | Звук |
|---|---|---|---|
| Karabas Go | `nanomig_aga.kg` | VGA, 720x576 50 Гц (31 кГц), 24-битный цвет | I2S ЦАП (PCM5102) |
| Karabas Mini | `nanomig_aga.kg` | HDMI (DVI), 720x576 50 Гц | аналоговый выход (сигма-дельта) |
| Karabas Mini G | `nanomig_aga.kg` | HDMI (DVI), 720x576 50 Гц | I2S ЦАП (PCM5102) |

Файл ядра лежит в `src/`. В нём нет ни Kickstart, ни других защищённых авторским правом данных.
Ядро живёт рядом с ядром A500 (`nanomig.kg`): на SD-карте могут быть оба.

**Состояние:** проверено на Mini G (Workbench 3.1 с HDF, AGA-экраны ОС, AGA-демо со звуком).
Сборки для Go и Mini на плате ещё не запускались.

## Что умеет

- **Процессор:** 68020 (TG68K как 68EC020: 24-битный адрес) примерно со скоростью A1200 (SysInfo:
  1,4 MIPS). Нет FPU, MMU и битовых полей (вырезаны ради места, см. ниже).
- **Чипсет:** AGA (Alice / Lisa: 8 битовых плоскостей, 256 цветов из 24-битной палитры, HAM8,
  64-битная выборка плоскостей FMODE 3) либо ECS, OCS-A500, OCS-A1000 (пункт OSD Chipset).
- **Память:** Chip RAM от 512 КБ до 2 МБ, Slow RAM (память «trapdoor» по адресу $C00000) от нуля
  до 1,5 МБ, Fast RAM (Zorro II, autoconfig) нет, 2, 4 или 8 МБ. Chip и Slow RAM — в SRAM платы,
  Fast RAM — в её SDRAM.
- **Kickstart:** любой файл ПЗУ Kickstart размером 256 или 512 КБ с SD-карты, по умолчанию
  `/amiga/kick1200.rom`.
- **Дисководы:** DF0–DF3, образы ADF на SD-карте, чтение и запись.
- **Жёсткий диск:** IDE как в A600 / A1200 (Gayle), одно устройство: образ HDF на SD-карте.
- **Часы:** часы с батарейкой, как у A500 с расширением памяти (MSM6242B); их ведут часы платы.
- **Ввод:** USB-клавиатура и мышь, два джойстика (джойстики платы или USB-геймпады).
- **Видео:** PAL или NTSC, через удвоитель строк Minimig (Amber) в 31 кГц, 8 бит на цвет.
- **Звук:** стерео Paula с фильтром нижних частот 4,5 кГц, как у Amiga.

Вырезано, чтобы влезть в ПЛИС: битовые поля 68020 (BFxxx), спрайты шире 16 точек (AGA-спрайты в
32 / 64 точки показываются шириной 16), второе IDE-устройство, слот CF-карты, CD-ROM (ATAPI),
последовательный порт, звук по HDMI (выход HDMI — DVI, звук идёт с ЦАП / аналогового выхода платы)
и на Go — физический дисковод. Нет также FPU, MMU, турбо-дисковода, расширенных ADF / IPF / SCP,
дискет HD, параллельного порта, RTG.

## Как начать

1. Скопируйте `nanomig_aga.kg` (один файл для Go, Mini и Mini G) в корень SD-карты платы. Для
   жёсткого диска нужна прошивка платы
   [v26120223](https://github.com/andykarpov/karabas-go-firmware/releases/tag/v26120223) или новее.
2. Положите ПЗУ Kickstart на SD-карту как `/amiga/kick1200.rom` (см. [Kickstart](#kickstart)).
3. Положите образы ADF и HDF на SD-карту, например в `/amiga`.
4. Выберите Nanomig AGA в меню ядер. Amiga стартует с Kickstart и ждёт диск: откройте OSD
   (**Menu+Esc**) и выберите образ для DF0 (или нажмите **Menu+F1**) либо образ HDF для HDF0
   (**Menu+F5**).

«Menu» — клавиша Windows на клавиатуре.

## Меню OSD

**Menu+Esc** открывает и закрывает меню (на джойстике: Start+C). На главной странице — DF0 и DF1 и подменю **Drives ►** и **System ►**: Enter или «вправо» открывает подменю, Esc возвращает назад. Горячие клавиши работают с любой страницы. Пункты:

| Пункт | Страница | Значения | Клавиша |
|---|---|---|---|
| DF0, DF1 | главная | образ ADF дисковода | Menu+F1, Menu+F2 |
| DF2, DF3 | Drives | образ ADF дисковода | Menu+F3, Menu+F4 |
| HDF0 | Drives | образ HDF IDE-диска | Menu+F5 |
| Kickstart | System | файл ПЗУ Kickstart | |
| Chipset | System | OCS-A500 / OCS-A1000 / ECS / AGA | |
| Chip RAM | System | 512K / 1M / 1.5M / 2M | |
| Slow RAM | System | None / 512K / 1M / 1.5M | |
| Fast RAM | System | None / 2M / 4M / 8M | |
| Video | System | PAL / NTSC | |
| Reset | System | сброс Amiga | Ctrl+Alt+Del |

- По умолчанию — как у A1200: AGA, 2 МБ Chip RAM, без Slow RAM и Fast RAM, PAL.
- Настройки и выбранные образы сохраняются в файле ядра и возвращаются при следующем запуске.
- Чипсет и память применяются при следующем сбросе (пункт Reset, Ctrl+Alt+Del или F12).
- В обзоре файлов пункта-образа Enter выбирает файл, Esc возвращает назад. **Del** или
  **Backspace** на пункте либо `[ Eject ]` вверху обзора убирает образ. Обзор пустого дисковода
  открывается там, где был выбран последний образ, на следующем файле (диск 2 после диска 1).
- **Ctrl+Alt+Backspace** (джойстик: Start+X) перезапускает плату и возвращает в меню ядер.

## Kickstart

Kickstart не входит в ядро: он защищён авторским правом (продаётся, например, в Amiga Forever от
Cloanto). Ядро загружает файл пункта OSD Kickstart, по умолчанию `/amiga/kick1200.rom`, при старте
и при выборе другого файла; пока он грузится, Amiga держится в сбросе.

- Файл должен быть простым образом ПЗУ, как в микросхемах (big endian, две 16-битные половины A1200
  уже сведены вместе), а не зашифрованным ПЗУ Amiga Forever (ему нужен `rom.key`) и не с
  переставленными байтами.
- Какой выбрать:
  - **3.1 (40.068) от A1200** — для AGA и Workbench 3. В нём есть `scsi.device` для IDE-диска.
    3.1 от A600 (40.063) тоже подходит. ПЗУ 3.1 от A500 / A2000 / A4000 не имеют драйвера этого
    IDE и жёсткого диска не видят.
  - Новые Kickstart (3.1.4, 3.2) от A1200 тоже должны работать; не проверялось.
  - **1.3** (34.5, A500) для старых игр тоже должен работать (с Chipset OCS или ECS; не
    проверялось), но драйвера IDE в нём нет; для них лучше ядро A500 `nanomig.kg`.
- Подходят файлы 256 КБ (1.2, 1.3) и 512 КБ (2.0 и новее). Kickstart 256 КБ зеркалируется в верхние
  256 КБ, как на A500.

## AGA и 68020

- Программы для A1200 работают как на A1200 с 68EC020 без Fast RAM (или с Fast RAM в области
  Zorro II, если она выбрана). Некоторым программам нужны битовые поля 68020 (BFEXTU, BFINS ...);
  такие останавливаются с «Software Failure» (недопустимая инструкция, например 0000 0004).
- AGA-спрайты здесь шириной 16 точек (как спрайты OCS): у игр и демо с широкими спрайтами они
  обрезаны.
- Проверенные режимы экрана: PAL Lores / Hires от 2 до 256 цветов, HAM6 и HAM8 (MultiView, демо).
  На выходе всегда картинка 15 кГц, удвоенная до 31 кГц; режимы мониторов 31 кГц у A1200
  (Multiscan, DblPAL, Productivity) не пробовались.
- С Chipset ECS / OCS ядро — это A500 / A600 с 68020.

## Дискеты

- Образы — файлы ADF по 880 КБ (DD). До четырёх дисководов.
- Образ, выбранный в OSD, — это дискета, вставленная в дисковод; Amiga замечает смену, как с
  настоящим дисководом. Запись идёт в ADF на SD-карте.
- **Число дисководов:** DF0 есть всегда. DF1–DF3 существуют до самого старшего дисковода с образом
  на момент сброса Amiga (Kickstart ищет дисководы только при старте). Чтобы был DF1, выберите для
  него образ и сделайте сброс. Пустой дисковод отнимает Chip RAM, а некоторые игры с внешними
  дисководами вообще не идут — для них оставьте DF1–DF3 пустыми.
- Скорость дисковода — как у настоящего. Секторы идут с SD-карты через микроконтроллер платы.
- Смена дискеты: Menu+F1 ... Menu+F4 сразу открывает обзор файлов дисковода.

## Жёсткий диск

IDE-интерфейс — Gayle от A600 / A1200 с IDE-диском из MiST Minimig-AGA: прошивка платы отдаёт ему
секторы образа HDF из пункта OSD HDF0 (прошивка v26120223 или новее). Нужен Kickstart со
`scsi.device` (3.1 от A1200 или A600, 2.05 от A600).

- В образе HDF с RDB («full drive» / «RDB» hardfile) свои разделы и геометрия. Для простого
  образа раздела («partition» hardfile) без RDB прошивка, как MiST, сама строит RDB из одного
  раздела (здесь не проверялось).
- Выбор другого образа HDF0 сбрасывает Amiga (на плате ещё не проверено).
- Разделы держите в первых 4 ГБ: `scsi.device` Kickstart 3.1 не может обратиться дальше 4 ГБ.

### Подготовка образа HDF

- **Пустой образ HDF**, например на 512 МБ, размечается и форматируется на самой Amiga в
  HDToolBox (см. ниже):
  - Linux / macOS: `truncate -s 512M wb31.hdf` (или `dd if=/dev/zero of=wb31.hdf bs=1M count=512`).
  - Windows: `fsutil file createnew wb31.hdf 536870912` или «Create hardfile» в WinUAE.
- **Подготовленный на ПК:** HDF, созданный и установленный в WinUAE или FS-UAE (конфигурация A1200:
  68020, Kickstart 3.1, IDE-диск A600 / A1200 / Gayle, hardfile в режиме «full drive / RDB»), можно
  скопировать на SD-карту и использовать как HDF0.
- Большие образы копируйте на SD-карту картридером, а не через USB-накопитель платы.

### Установка Workbench 3.1 на жёсткий диск

Нужны Kickstart 3.1 и ADF Workbench 3.1 (Install, Workbench, Locale, Extras, Fonts, Storage).

1. OSD: Kickstart = ПЗУ 3.1; HDF0 = пустой HDF. Fast RAM 2M или больше полезна. DF0 =
   Install3.1.adf. Reset.
2. Amiga грузится с диска Install. Откройте диск, папку HDTools, запустите HDToolBox.
3. Диск виден как «Unknown». Change Drive Type, Define New, Read Configuration, OK, OK.
4. Partition Drive: например DH0 на 200 МБ под систему и DH1 на остальное. Файловая система — Fast
   File System; MaxTransfer 0x1FE00 — безопасное значение для IDE (Advanced Options, Change File
   System). OK, затем Save Changes to Drive, выйдите из HDToolBox.
5. Reset (OSD). На Workbench диска Install: выделите значок DH0:NDOS, меню Icons, Format Disk, имя
   «Workbench», Quick Format, Format. То же для DH1.
6. Откройте папку Install3.1, значок своего языка, Install, следуйте указаниям, ставьте на DH0:.
   Дискеты, которые он попросит, вставляйте через Menu+F1 (Workbench3.1, Locale, Extras, Fonts,
   Storage).
7. Извлеките DF0 (Menu+F1, `[ Eject ]`) и сделайте сброс: Amiga стартует с жёсткого диска.

## Клавиатура

USB-клавиатура работает как клавиатура Amiga. Клавиши, которые отличаются:

| Клавиша PC | Amiga |
|---|---|
| Left Win / Right Win | Left Amiga / Right Amiga |
| Left Alt / Right Alt | Left Alt / Right Alt |
| Left Ctrl | Ctrl (Right Ctrl не используется) |
| End, Insert | Help |
| Page Down | Right Amiga |
| Home / Page Up | цифровой блок ( / ) |
| Delete | Del |
| ` (левее 1) | ` |
| Caps Lock | Caps Lock (с фиксацией, как клавиша Amiga) |
| F1 ... F10 | F1 ... F10 |
| F12 | сброс Amiga, пока клавиша нажата |
| Цифровой блок | цифровой блок |

Клавиши Windows — это ещё и клавиша Menu платы: Menu+Esc, Menu+F1 ... F6 уходят в OSD, а не в
Amiga. Автоповтор — от AmigaOS (сама клавиатура клавиши не повторяет).

Сброс: **F12** (удерживать), **Ctrl+Alt+Del** или пункт OSD Reset.

## Мышь и джойстики

- USB-мышь — в порту 1 Amiga (порт мыши).
- Левый джойстик платы (или первый USB-геймпад) — порт 2 Amiga, джойстиковый порт, который
  используют игры.
- Правый джойстик — порт 1 Amiga, вместе с мышью: порт 1 становится джойстиком при нажатии его
  кнопки огня и снова мышью при нажатии левой кнопки мыши.
- Кнопки: A — огонь, B — вторая кнопка огня, C и Start — кнопки 3 и 4.
- USB-геймпады раскладывает прошивка (`drivers/*.ini` на SD-карте).

## Часы

Amiga видит часы расширения памяти A500 (MSM6242B по адресу $DC0000). Они идут от часов платы с
батарейкой.

- Kickstart 2.0 и новее читает их при загрузке. Установка времени в Prefs / Time (или
  `SetClock SAVE`) устанавливает часы платы.
- В Workbench 1.3 добавьте `SetClock LOAD` в `S:Startup-Sequence`.

## Сборка

Ядро собирается Xilinx ISE 14.7 под Linux: `src/build_go.sh`, `src/build_mini.sh`,
`src/build_minig.sh` (по одному: у них общие рабочие каталоги). Топы Go и Mini делаются из топа
Mini G скриптом `src/tools/mktops.py`. Модули платы — submodule `modules/`
([karabas-go-modules](https://github.com/andykarpov/karabas-go-modules)): клонируйте с
`git clone --recursive` или выполните `git submodule update --init`. Для `make_core.py` рядом с этим
репозиторием должен лежать репозиторий
[karabas-go-tools](https://github.com/andykarpov/karabas-go-tools). Симуляции (ISim) — в
`src/sim`. Подробности устройства ядра и тестов — в `CLAUDE.md`.

Прошивка платы — [karabas-go-firmware](https://github.com/andykarpov/karabas-go-firmware)
(v26120223 или новее для жёсткого диска). Тестовые программы в бут-блоке для AGA и 68020 — в
`src/hwtest`.

## Авторы и лицензия

- [NanoMig](https://github.com/harbaum/NanoMig): Till Harbaum.
- Minimig: Dennis van Weeren, Jakub Bednarski и многие другие; MiSTer Minimig-AGA: Sorgelig и
  участники.
- TG68K: Tobias Gubener.
- Gayle / IDE из [MinimigAGA-MiST](https://github.com/minimig-dev/MinimigAGA-MiST-TC64) и `hdd.c`
  из [mist-firmware](https://github.com/mist-devel/mist-firmware) (в прошивке платы): разработчики
  MiST / minimig-dev.
- Удвоитель строк Amber из Minimig.
- Платы Karabas Go и порт: Andy Karpov.

Исходники Minimig, NanoMig, MiST и Amber распространяются под GNU GPL v3, TG68K — под GNU LGPL
v3 (см. заголовки файлов); остальное — см. `LICENSE`.
