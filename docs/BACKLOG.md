# Бэклог nanomig-aga

Отложено 2026-12-03 (решение пользователя: сначала перенос на Go и Mini + релиз).

- Влить ветку `aga-tests` (тесты `src/hwtest`: bpl8test, mkpics, copdump) в master через PR.
- `wb31.hdf` (SD, не в git): Extras/Prefs скопированы в DH0:Extras, а не в SYS:Prefs (ScreenMode, Palette там).
- Чёрные экраны, один раз, при переборе 7 экранов MultiView через Left-Amiga+M; повторно не воспроизведено.
- AGA Inside (Aminet demo/aga/AGAInside): надпись распаковщика остаётся сверху — проверить, так ли на A1200.
- Тесты дисковода (`run_floppy*_sim.sh`, `run_phys_floppy_sim.sh`, `tb_go_floppy.v`, `PHYS_FLOPPY` в
  mktops.py) остались от nanomig: с 26120303 в ядре нет `paula_floppy` (заглушка в paula.v). Убрать
  или оставить как справку.

Сделано 2026-12-04: сборка 26120303 без дисководов, с bitfield и 64-битными спрайтами (проверено на
Mini G: bftest, spr64test, SLC5 идёт, Workbench с HDF, смена HDF0 сбрасывает Amiga).
