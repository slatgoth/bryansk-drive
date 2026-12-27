from pathlib import Path
for name in ["README.md","PROJECT_STATUS.md","TASKS.md"]:
 p=Path(name)
 s=p.read_text(encoding="utf-8-sig")
 header,sep,rest=s.partition("\n")
 new_header="# DriveLab — учебная версия 1.1 MECHANICS" if name=="README.md" else "# DriveLab 1.1 — состояние проекта"
 note="""\n\n## 1.1 MECHANICS (27.12.2026)

- Локальное смятие кузова от реальных ударов, повреждаемая оптика, восстановление при Backspace. Новые открываемые капот, багажник и четыре двери, моторный отсек, движущиеся опоры и вентилятор; подвеска с тягами, пружинами, амортизаторами и балкой реагирует на реальное движение колёс.
- Shift+1…6 — панели (на стоянке с ручником); Shift+0 — закрыть всё; Shift+7 — близкие ракурсы; Shift+8 — сервисный показ подвески (кузов скрыт без изменения коллизий).
- [Описание и ограничения 1.1](RELEASE_1.1_MECHANICS.md). [Ход проверки и передача контекста](HANDOFF_1.1.md). Предыдущая 1.0 FINAL остается на диске и теге v1.0-final.
"""
 p.write_text(new_header+note+"\n"+rest,encoding="utf-8")
p=Path("data/SOURCES.md")
s=p.read_text(encoding="utf-8")
s+="\n\n## DriveLab 1.1\n- [Видимая подвеска и технические источники](SUSPENSION_VISUAL.md).\n- [Открываемые панели и подкапотный отсек](OPENABLE_PANELS.md): оригинальный учебный процедурный меш, без сторонних моделей.\n- Модель смятия визуальная, на основе контактного импульса Godot и ограниченной локальной деформации; параметры не являются результатом реальных краш-тестов.\n"
p.write_text(s,encoding="utf-8")
for src,dst in [("Run.cmd","Run-1.0-final.cmd"),("Run-Compatibility.cmd","Run-1.0-final-Compatibility.cmd")]:
 p=Path(dst)
 if not p.exists():p.write_bytes(Path(src).read_bytes())
 print(dst)
p=Path("Run-1.1-mechanics.cmd")
p.write_text('@echo off\ncd /d "%~dp0"\nstart "" "%~dp0build\\DriveLab-1.1-mechanics.exe"\n',encoding="ascii")
p=Path("HANDOFF_1.1.md")
p.write_text("""# DriveLab 1.1 MECHANICS — передача проекта

Проект: <project-root>. Godot 4.8 portable: <godot-executable>. Базовая версия 1.0 FINAL, тег v1.0-final, commit 50d0484ed716c8d1a50a4e00760fb9b8107c5d40; старый EXE build/DriveLab-1.0-final.exe и архив исходников не тронуты. История предыдущего проекта: FINAL_HANDOFF.md.

Текущая ветка feature/vehicle-mechanics-1.1. Новая сборка build/DriveLab-1.1-mechanics.exe. Сборка экспортирована без ошибок; запуск старой версии Run-1.0-final.cmd и Run-1.0-final-Compatibility.cmd.

Новые модули:
- scripts/vehicle_damage.gd: контакты _integrate_forces, отложенная перестройка массива вершин и нормалей, накопление пяти зон, совместная деформация обшивки и панелей, оптика, reset. Не изменяется rigid hull.
- scripts/vehicle_openable_panels.gd: отделённые шесть поверхностей исходного кузова и внутренние компоненты, геометрия проемов, петли, крышки, опоры, радиатор и вентилятор. set_open/toggle/update/close_all/status. Активны на стоянке с ручником; при движении автоматически закрываются.
- scripts/vehicle_suspension_visual.gd: четыре кинематические стойки, тяги, ШРУСы, поперечная балка; update_visuals читает wheel_visuals и wheel_mounts, не меняет силы.
- scripts/vehicle_inspection_camera.gd: 6 стационарных крупно-плановых ракурсов, cutaway по Shift+8, защита от препятствий и возврат нормального кузова.
- scripts/mechanics_regression.gd: --mechanics-test, 65 проверок; tools/run_mechanics_regression.ps1, scripts/mechanics_visual_audit.gd. Старые 20 тестов сохранены.
- tools/v11_*_patch.py — одноразовые скрипты, УЖЕ применены; НЕ запускать повторно.

Управление и ограничения: RELEASE_1.1_MECHANICS.md. Визуальный аудит: tests/mechanics_visual/final (16 кадров, RTX 3060 Laptop, кадры 1920x1080), metrics.json. Сводка 20 старых + 65 новых source-проверок: tests/mechanics/source-regression/FINAL_SOURCE_SUMMARY.md. Тест аксессуаров был усилен под подвижные зеркала, сохраняет старые координаты и добавляет движение вместе с дверями. Повторный запуск PASS.

Новая версия визуально приблизительна; не заводская геометрия, не soft-body, не изменение силовой структуры. Существующий учебный симулятор, физика двигателя и ПДД остаются прежними. Не обещать безграничную точность симуляции или гарантии сдачи экзамена.

""",encoding="utf-8")
print("updated docs and preserved launchers")
