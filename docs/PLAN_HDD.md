# HDD по схеме MiST (nanomig-aga)

Решение пользователя 2026-12-02: IDE-диск делаем как в MiST, CF-карту убираем.

Зачем: `gayle_cf` (189 LUT) + `hdf_ata` (1045) занимают ~1234 LUT до упаковки. В схеме MiST
FPGA держит только регистры task file, статус и FIFO секторов (`gayle.v` + `ide.v` +
`ide_fifo.v`: 284 LUT + 4 RAMB16, замер XST 14.7), а команды ATA (IDENTIFY, READ / WRITE,
MULTIPLE, CHS / LBA, геометрия, RDB) выполняет прошивка контроллера. Экономия ~800 LUT идёт
на bitfield-инструкции 68020 и 64-битные спрайты AGA.

## Опорные исходники (свежие, не копии из ~/Downloads)

| Что | Репозиторий | Коммит |
|---|---|---|
| RTL: `rtl/minimig/gayle.v`, `ide.v`, `ide_fifo.v`; SPI-команды HDD в `paula_floppy.v` | github.com/minimig-dev/MinimigAGA-MiST-TC64 (master) | 9e8e308 (2025-05-03) |
| Прошивка: `hdd.c` / `hdd.h` / `hdd_internal.h`, `scsi.h`, `cue_parser.c` / `.h` (+ `cue_test.c`) | github.com/mist-devel/mist-firmware (master) | e04a35d (2026-11-25) |

Обе под GPL-3. Ядро уже GPL. Прошивка karabas-go-firmware под MIT, см. «Открытые решения».

## Как это устроено в MiST

- `ide.v`: регистры task file, статус (BSY / DRQ / ERR), FIFO сектора, прерывание Gayle.
  Запись в регистр команды поднимает `hdd_cmd_req`, Amiga видит BSY. Конец блока данных
  поднимает `hdd_dat_req`.
- ARM опрашивает эти биты по SPI (`paula_floppy.v`, команды `0x8xxx`–`0xBxxx`): читает
  task file (`hdd_addr` / `hdd_data_in`), пишет статус (`hdd_status_wr`), task file
  (`hdd_wr`) и данные сектора в FIFO (`hdd_data_wr`) или читает их из FIFO (`hdd_data_rd`).
- `hdd.c` (`HandleHDD`): разбирает команду, читает / пишет файл HDF и выставляет статус и
  прерывание.

## Наш вариант

Канал MCU v2 вместо SPI-команд `paula_floppy`: новая цель `09 HDD` в karabas-go-modules
(`kg_l2_hdd.v`, только при `ENABLE_HDD` в `kg_mcu2`) с битом IRQ, пока поднят `hdd_cmd_req`
или `hdd_dat_req`:

| Команда | Что делает | Аналог в MiST |
|---|---|---|
| `01 HELLO` | версия прошивки, Z, версия цели; включает IRQ цели | — (как HELLO у RPC) |
| `02 STATUS` | Z, биты: 0 `cmd_req`, 1 `dat_req`, 2 `cdda_req`, 7 включено | `CMD_IDECMD` / `CMD_IDEDAT` |
| `03 TF_RD` | Z, 8 слов (старший байт: бит вторичного канала) | `CMD_IDE_REGS_RD` |
| `04 TF_WR` | адрес, байты регистров | `CMD_IDE_REGS_WR` |
| `05 ST_WR` | байт статуса | `CMD_IDE_STATUS_WR` |
| `06 DATA_WR` | слова, старший байт первым (= порядок байтов SPI у MiST) | `CMD_IDE_DATA_WR` |
| `07 DATA_RD` | число слов (2), Z, слова (канал запрашивает 2 позиции за концом пакета, поэтому без числа лишнее слово ушло бы из FIFO) | `CMD_IDE_DATA_RD` |
| `08 CDDA_WR` | n слов звука CD в FIFO | `0xD000` (`hdd_cdda_wr`) |

IRQ цели 09 = `cmd_req | dat_req` после HELLO (`cdda_req` прошивка опрашивает сама, пока играет
звук CD, как MiST). `ide.v` у MiST работает с `clk_en = 1`, мост выдаёт строб на один такт. HDF-слот 4 в `img_sdc` больше не нужен: файл HDF открывает и читает сама прошивка.
Пункт OSD HDF0 (`F`, слот 4) остаётся, но вместо монтирования через file mounter прошивка
открывает файл для HDD.

## Этапы (одна ветка и один PR на этап, в каждом репозитории свой)

- **H0. Разбор** (только чтение), сделан 2026-12-02 (прошивка master b441173):
  - канал: `link2_xfer()` (`src/fpga/link.c`), SPI 12 МГц, длина пакета не ограничена, сектор
    = один пакет; ~1.5 МБ/с, звук CD (176 КБ/с) ~12 % канала;
  - цель 09: бит `pending_hi & 0x02` в `link_v2_service()` (`src/fpga/link_api.c`), рядом с
    RPC (`rpc_cb`); свободный бит caps 11 (`LINK_CAP_HDD`); ядро поднимает IRQ цели 09 только
    после команды HELLO / ENABLE от прошивки (как RPC), иначе старая прошивка крутит
    `SYS IRQ` вечно;
  - точка встраивания: начало `img_mount(slot)` (`src/storage/img_mount.c`), через неё идут
    все пути монтирования (OSD, autoload, eject, AT); образец — `uknc_sav_slot()`; FIL в
    `file_slots[slot].file`, чтобы его закрывал `img_close_all()`; `f_sync` по простою;
  - задача APP (FreeRTOS, ядро 0) крутит и SD, и канал; блокирующий ввод-вывод в
    обработчике — норма (RPC так делает), но SPI-замок держать только на пакет (иначе
    тормозит ввод), `hang_step()` на длинных операциях (watchdog 8 с);
  - тесты на хосте: только `lib/common` (Unity), `test/test_<name>/`; `cue_parser` (у MiST
    есть `cue_test.c`) и чистая логика туда; GPL-файлы уже есть (`lib/osd`, `lib/rtc` —
    GPL-2), сторонний код — в `third_party/` с пометками `karabas`;
  - формат пакетов `ide.v` ↔ `hdd.c`: см. таблицу выше, все строб-сигналы `ide.v` работают
    под `clk_en` (= `clk7_en`), мост держит строб до него;
  - второй канал IDE (у MiST их два: `hdd1_ena`) — пока выключен (`hdd1_ena = 0`).
- **H1 ход (2026-12-02):** `kg_l2_hdd` + `kg_mcu2` (modules, ветка `feature/l2-hdd`,
  `run_kg_l2_hdd_sim.sh`, вся регрессия `run_kg_mcu2_sim.sh` 0 errors); в ядре (ветка `hdd-mist`)
  `gayle` / `ide` / `ide_fifo` / `cdda_fifo` MinimigAGA, CF и `hdf_ata` убраны, звук CD в
  топе (−6 дБ, с насыщением), OSD: пункта HDD0 нет, HDF0 = индекс 4;
  `src/sim/run_hdd_mist_sim.sh` (модель `hdd.c` на канале + модель scsi.device:
  IDENTIFY, READ 2, WRITE 1, ошибка) 0 errors.
- **H1. RTL** (ядро + modules):
  - `gayle.v` / `ide.v` / `ide_fifo.v` из MinimigAGA-MiST-TC64 вместо `gayle_cf` +
    `hdf_ata`, `cdda_fifo.v` и подмешивание звука CD в Paula, как в MiST (ATAPI
    и CD-ROM остаются: решение пользователя); правки в них помечены `// karabas:`;
  - CF-слот: выводы в неактивное состояние;
  - `kg_l2_hdd.v` в karabas-go-modules (worktree, своя ветка, PR);
  - симуляция: testbench, где модель прошивки по каналу v2 выполняет IDENTIFY и
    READ / WRITE, а программа 68000 читает и пишет сектора (по образцу `run_hdd_sim.sh`).
- **H4 ход (2026-12-02), до H2:** ядро hdd-mist не разводилось вообще (Route:463 или бесконечная фаза 4
  на `-t 1..6`, PAR 60 мин), bitfield + 64-битные спрайты тем более. Решения пользователя: без ATAPI /
  CD-ROM (`ide.v` без пакетных команд, `cdda_fifo` убран), HDMI без звука (DVI, звук на PCM5102).
  Сборка 26120203 (029c7c8): `-t 2`, все ограничения выполнены, clk_sys +6.05 нс, 11 457 LUT (76 %),
  95 % slice. H4 не помещается и снят. Значит, в H2 прошивка отдаёт только жёсткий диск: ATAPI,
  CD-ROM, CUE и звук CD не нужны.
- **H2. Прошивка** (karabas-go-firmware, worktree `karabas-go-firmware-hdd`, ветка `feature/amiga-hdd`):
  `hdd.c` (ATAPI / CD-ROM и `cue_parser.c` под выключенным `#if`; заменяется только слой `EnableFpga()` / `SPI()` на цель HDD), только для ядер с целью HDD (`caps` / `core.json`), открытие HDF из OSD;
  юнит-тесты на хосте (разбор команд, CHS/LBA, RDB) и проверка на железе. Слияние в master
  прошивки сразу выпускает релиз, поэтому только после проверки на железе.
- **H2 ход (2026-12-02):** прошивка, ветка `feature/amiga-hdd` (84571f2, запушена, без PR): цель 09 в
  `link_api`, `third_party/mist_hdd` (hdd.c e04a35d + правки `karabas`, CD-ROM под `HDD_CDROM 0`),
  `src/storage/ide_hdd.c` (HDF слота 4 = unit 0), хост-тест `test_mist_hdd` (20 тестов), все три платы
  собираются. Поправка к H0: длина пакета цели 09 ограничена (`kg_l2_link` pos до 2047, ответ DATA_RD
  10-битный счётчик), поэтому один сектор на пакет. `kg_l2_hdd` сбрасывается только `N_RESET` (PLL),
  не сбросом Amiga. На RTL и железе не проверено.
- **H3. Железо:** Kickstart 3.1, HDF с Workbench, установка с дискет на HDF, скорость
  (сравнить с текущим `hdf_ata`).
- **H4. Освободившееся место:** вернуть bitfield (если ещё не вернулся) и 64-битные спрайты,
  замер LUT и тайминга.

## Цена

- Новое ядро требует новую прошивку (цель HDD). Со старой HDD не работает (дискеты работают).
- Код Amiga в общей прошивке, за флагом ядра.
- CF-карты нет (в MiST её тоже нет).

## Решения

- 2026-12-02, лицензия: `hdd.c` переносится в karabas-go-firmware как есть, отдельным файлом
  под GPL-3 с исходным заголовком (бинарник прошивки становится GPL; остальной код
  репозитория остаётся MIT). Правки в нём помечаются как наши.
- 2026-12-02: ATAPI / CD-ROM и CUE остаются (пригодятся). Отменено в тот же день: ядро без ATAPI
  (26120203, см. H4). `hdd.c` переносится целиком, часть CD-ROM / CUE / CDDA выключена одним `#if`
  (дифф с MiST остаётся маленьким, включить можно, если ATAPI вернётся в ядро).
