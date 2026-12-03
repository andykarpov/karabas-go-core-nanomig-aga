# Бэклог nanomig-aga

Отложено 2026-12-03 (решение пользователя: сначала перенос на Go и Mini + релиз).

- Влить ветку `aga-tests` (тесты `src/hwtest`: bpl8test, mkpics, copdump) в master через PR.
- Проверить на плате сброс Amiga при смене HDF0 (пункт 6 проверки H3).
- `wb31.hdf` (SD, не в git): Extras/Prefs скопированы в DH0:Extras, а не в SYS:Prefs (ScreenMode, Palette там).
- Summer Libation Camp 5 (Aminet demo/aga/7UP-SLC5) падает: Software Failure 0000 0004 (недопустимая
  инструкция). Скорее всего bitfield (вырезан ради места): распаковать и проверить; варианты — оставить,
  эмуляция через исключение (патч в ОС, как для EC020).
- Чёрные экраны, один раз, при переборе 7 экранов MultiView через Left-Amiga+M; повторно не воспроизведено.
- AGA Inside (Aminet demo/aga/AGAInside): надпись распаковщика остаётся сверху — проверить, так ли на A1200.
- (только при `PHYS_FLOPPY = True` в mktops.py) `src/sim/tb_go_floppy.v` ещё на link v1 (кадры по 3 байта): с 35f5e3c (Go на link v2) тест падает
  (`floppy_ext: 0000, expected 0008`). Переписать на кадры v2.
