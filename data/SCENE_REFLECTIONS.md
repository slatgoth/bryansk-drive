# RC6 — отражения в учебном автосимуляторе

## Реализовано

`SceneReflections` (`scripts/scene_reflections.gd`) настраивает **встроенный Screen Space Reflections (SSR)** Godot 4.8 в Forward+. Это отражения по данным текущего кадра, а не аппаратные RT-отражения и не запуск трассировки лучей RTX. Поддержка проверяется через фактически запущенный `RenderingServer.get_current_rendering_method()`. Если драйвер переключился на Compatibility/Mobile, SSR отключён, остаётся реальное HDR/процедурное небо как источник глобальных отражений. Базовый PBR-шейдинг, физика и геометрия не изменены.

| Профиль | SSR | Локальные пробы |
|---|---:|---|
| fast | 24 шага | нет |
| balanced | 48 шагов | до 2 статических проб днём |
| high | 64 шага | до 2 статических проб днём |
| off (служебный для теста) | нет | нет |

- SSR: depth tolerance .22/.20/.18 соответственно, fade-in .15, fade-out 2.0. Это оценочные настройки, уменьшающие просвечивание тонких поверхностей и сохраняющие плавный переход к глобальному отражению. Godot по умолчанию использует half-size SSR (проверяется в ProjectSettings, не изменяется этим модулем) ради производительности; возможны мерцание/ограничение деталей.
- Локальные пробы `ReflectionProbe.UPDATE_ONCE`, максимум 2 на активную зону. Площадка: район эстакады и парковок; Брянск: блок начала движения и один регулируемый перекрёсток проспекта. Размеры 38–64 м по горизонтальным сторонам, 10–14 м высота, `max_distance=74…98 м`; не одна гигантская карта на целый город. 5 м плавное смешивание, без дополнительного захвата теней; outdoor-вариант, без box projection. Не движутся вместе с автомобилем и не перерисовываются каждый кадр. Создаются после активации карты; переключение профиля/зоны обновляет их один раз, повторный вызов с неизменными параметрами не создаёт дубликатов. В ночном режиме дневные cubemap-пробы сразу удаляются, остаются тёмное небо + SSR, чтобы дневной свет не просачивался в ночное отражение.
- Захват: cull mask=1, только статическая геометрия (автомобиль слоя 2/4 и NPC слоя 8 не попадают в статическую кубическую карту); получатели mask=1|4|8 — мировые поверхности/мокрый асфальт, внешний кузов/стекло при теге 4 и динамические участники. Пробы — локальная аппроксимация; вне ограниченного бокса небо служит fallback. Живые динамические отражения ограничены SSR и фактическим кадром.
- Мокрая дорога использует существующую диэлектрическую PBR-модель с пониженной roughness; это позволяет принимать отражения без зеркальной металлической дороги. Материал сухой/мокрой поверхности изменяется в `WorldMaterials`, физика воды/гидропланирование не моделируется. На карте нет существенной водной геометрии, поэтому искусственные лужи/водоёмы ради галочки не были добавлены.
- Лобовое/боковое стекло остаётся прозрачным и читаемым, с Fresnel/PBR и глобальным/локальным отражением. Полноценный SSR прозрачных поверхностей не обещается: экранные эффекты ограничены opaque depth/normal буфером. Зеркала заднего/бокового вида — существующие **реальные SubViewport-камеры**, а не SSR, поэтому показывают машины позади, даже если их нет в основном кадре. Их отдельную среду синхронизирует подсистема зеркал; SSR в зеркалах выключается для производительности.

## API

`configure(env, profile)` применяет профиль и текущее небо; `set_zone(in_city, city_origin)` после активации зоны; `set_night(on)` после конфигурации дня/ночи; `set_quality(profile)` — служебный переключатель; `status()` — профиль, фактический рендерер, SSR, число шагов, sky fallback, зона, night, число проб, `probe_builds`, маски. Смена качества не меняет положение машины, управление, сцепление или экзаменационные проверки.

## Источники и пределы

- [Godot 4.8 Environment](https://docs.godotengine.org/en/4.8/classes/class_environment.html#class-environment-property-ssr-enabled) — доступность SSR в Forward+, параметры шагов, глубины и затухания.
- [Godot environment and post-processing](https://docs.godotengine.org/en/stable/tutorials/3d/environment_and_post_processing.html) — SSR и другие screen-space эффекты видят только доступные данные кадра, могут сочетаться с cubemap/sky fallback.
- [Godot 4.8 ReflectionProbe](https://docs.godotengine.org/en/4.8/classes/class_reflectionprobe.html) — UPDATE_ONCE (кубическая карта генерируется за шесть кадров), маски захвата и получателей, размеры и blending, ограничения.
- [Godot 4.8 ProjectSettings](https://docs.godotengine.org/en/4.8/classes/class_projectsettings.html#class-projectsettings-property-rendering-environment-screen-space-reflection-half-size) — SSR half-size tradeoff.
- [Godot 3D rendering limitations](https://docs.godotengine.org/en/stable/tutorials/3d/3d_rendering_limitations.html) — прозрачные материалы рендерятся после непрозрачных и не участвуют во всех screen-space эффектах. Не выдавать визуальное приближение за физическую оптику или отражение всех объектов мира.

## Воспроизводимая проверка

`Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/audit/reflection_check.gd` PASS в Forward+: SSR balanced 48, две дневные пробы, повторный вызов не перестраивает, городские пробы смещены на +5000 м, ночь удаляет пробы, fast24/0, high64/2, off0/0. С `--rendering-method gl_compatibility` PASS: SSR выключен, проб нет, fallback включён. Тест использует фактическую проверку выбранного backend.

`Godot_v4.8-stable_win64_console.exe --path . --windowed --resolution 1280x720 --script res://scripts/reflections_audit.gd` — реальные рендеры текущей игры на том же мокром асфальте с SSR выключенным/включенным, город и площадка, ночное освещение и зеркала. Снимки сохраняются в `tests/audit/rc6_reflection_*.png`.

Visual audit (RTX 3060 Laptop, Vulkan Forward+, 1280x720, 9 matched shots, no runtime errors): city wet SSR48 + two bounded probes gives visible, soft building/tree reflections on the near road; the identical wet road with SSR disabled remains darker/matte (wetness PBR remains operative without SSR). The pad effect is subtler due to sparser scenery and rougher materials. Night shows lighting and the real mirror viewport; it is intentionally dark and removes static daytime cubemaps. Collage: `tests/audit/rc6_reflection_collage.jpg`. Spot FPS in these scenes: 72-144 (not a sustained benchmark or the 1080p integrated benchmark). No transparent-surface SSR, hardware ray tracing or offscreen dynamic-object guarantee is claimed.
