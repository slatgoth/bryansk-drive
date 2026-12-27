# DriveLab RC4 — exterior material textures

## Downloaded source maps (ambientCG, CC0)

All external image maps are 1024×1024 (1K JPG) downloaded from the author’s primary site via `https://ambientcg.com/get?file=<asset>_1K-JPG.zip` on 2026-12-25. The source provider publishes the assets under Creative Commons CC0 1.0; see https://ambientcg.com/ and https://docs.ambientcg.com/license/ . Only actual color/normal/roughness maps were extracted, no copied catalogue previews, photographs of vehicles, external model geometry or third-party brands. Maps use **NormalGL** (OpenGL Y+); DX normal maps were deliberately not included. Material tinting/scale is an artistic training approximation, not measurements of the particular Granta.

| Asset | Primary source | Usage / mapping |
|---|---|---|
| Plastic012A | https://ambientcg.com/view?id=Plastic012A | Clean dark plastic on grille, external trim and door/window surrounds. Local triplanar ×5 m⁻¹ (20 cm tile), normal strength 0.12. |
| Plastic006 | https://ambientcg.com/view?id=Plastic006 | Smooth black plastic on mirror mount/housings. Local triplanar ×6 m⁻¹, normal strength 0.10. |
| Metal050A | https://ambientcg.com/view?id=Metal050A | Neutral clean aluminum maps toned down for silver wheel covers and chrome-like trim/reflector patches; these are cosmetic approximations, not a claim that the factory hubcaps are solid aluminum. Triplanar ×3 m⁻¹, normal strength 0.065. |
| Rubber001 | https://ambientcg.com/view?id=Rubber001 | Fine dark rubber grain for generic seals/NPC tires/wheelhouse lining, triplanar ×7 m⁻¹, normal strength .10. Also a subtle desaturated detail layer within original player-tire texture. It is not a photographed car tire. |
| Rubber002 | https://ambientcg.com/view?id=Rubber002 | Downloaded for evaluation; not used by vehicle materials because its bright flooring flecks are unsuitable. |

## Original generated maps (DriveLab)

`tools/generate_exterior_textures.py` reproduces 9 1024×1024 PNGs using fixed-seed NumPy/Pillow; originals in `assets/textures/vehicle_exterior`. These are generated PBR maps, not copied catalog images. All are small-scale texture details and do not alter collision/physics or outside dimensions.

- **PaintFlake_Color/NormalGL/Roughness**: neutral fine pigment, subtle orange-peel roughness and tiny flakes under clearcoat. Original neutral map is tinted by vehicle color; local triplanar mapping at 20 repeats/metre (~50 mm per tile), normal strength .075, metallic .32, clearcoat .72. No fake scratches/rust. Godot compatibility renderer may approximate the clearcoat.
- **TireRoad_Color/NormalGL/Roughness**: original 4 circumferential grooves, staggered blocks and sipes on shoulder/tread, molded sidewall rings and generic `175/65 R14 82H` / `RADIAL TUBELESS` lettering. Rubber001 desaturated microdetail is incorporated at low amplitude; tread geometry is original. Player tire's existing mesh vertices unchanged; U is one full wheel circumference (~1.82 m), V interpolates profile cross-section from inner sidewall across tread to outer sidewall; UV seam repeats, normal strength .67, no displacement/collision changes. NPC primitive tires use only generic rubber, not this UV-specific tread.
- **Optic_Color/NormalGL/Roughness**: shallow original fluting for lens patches (headlamp/tail/amber); neutral map ×4 m⁻¹. Existing emissive zones, light states, beam placement untouched. Window material uses smooth transparent glass, no opaque grime obstructing the road. Rear-view mirror remains its own live viewport texture.

`res://scripts/exterior_materials.gd`: reusable `paint(color)`, `trim`, `gloss_trim`, `metal`, `rubber`, `tire`, `lens`, `window` StandardMaterial3D factory. Uses `load("res://assets/.../")` returning imported Texture2D, cached by filename; no runtime raw JPG file access. Mipmap filtering anisotropic. Geometry, controls, vehicle mass, engine, suspension, tire forces and braking are unchanged; texture-only effect. The generated Granta exterior is still an original procedural approximation, not an exact manufacturer 3D scan.

## Rendered verification (25 Dec 2026)

Camera-matched 1920×1080 scenes before/after: `tests/textures/before/01-exterior.png` … `05-rear-lamp-trim.png` and corresponding `tests/textures/after/`. Exterior contact sheet `tests/audit/exterior_rc4_baseline.jpg` / `exterior_rc4_after.jpg`. Actual after images show visible tread grooves in the angled front-wheel close-up, subtle sidewall grain and rings, fine highlight on the paint and transparent glazing; separate lamp colors remain visible. Existing jagged lip at the wheel arch and stylized headlight polygons pre-date texture changes and remain geometry limitations, not new texture defects. No geometry change was undertaken in this texture-only phase.

# RC5 — калибровка PBR-шейдинга (26.12.2026)

Проверены первичные документы Godot: [BaseMaterial3D](https://docs.godotengine.org/en/stable/classes/class_basematerial3d.html) — текстуры roughness и metallic умножаются на соответствующие скаляры; [Standard Material 3D](https://docs.godotengine.org/en/stable/tutorials/3d/standard_material_3d.html) — Burley/SchlickGGX, specular 0.5, нормали OpenGL Y+, clearcoat как отдельный блик; [GLES3 scene shader](https://github.com/godotengine/godot/blob/master/drivers/gles3/shaders/scene.glsl) — реализация Schlick/GGX и clearcoat в Compatibility. Нового самописного BRDF или имитации шейдера «для галочки» не добавлено; используется встроенный per-pixel PBR. Существующий рендерер и освещение проекта принадлежат отдельной подсистеме.

## Причина корректировки

В RC4 исходный Metal050A roughness имел среднее 0.055; скаляр 0.72 дополнительно уменьшал его до ~0.040 (чрезмерно зеркальный для окрашенных колпаков). Исходный Plastic012A 0.395×0.88≈0.348, Rubber001 0.59×0.94≈0.555; матовые материалы получались слишком гладкими. PaintFlake 0.282×0.92≈0.260 с сильным clearcoat тоже мог выглядеть чрезмерно глянцевым. Карта Metalness была скачана, но не использовалась для металлических деталей.

`tools/calibrate_exterior_pbr.py` воспроизводит пять производных линейных карт roughness (1K, R-канал, RGB PNG): сохраняет мелкую вариацию исходной карты, переносит среднее значение к оценочной цели. Исходные CC0-карты остаются рядом, производные не претендуют на стендовый замер конкретного покрытия. Новые цели и диапазоны до 8-битного квантования:

| Карта RC5 (суффикс `_RC5.png`) | Среднее | Диапазон |
|---|---:|---:|
| PaintFlake_Roughness | .340 | .273–.368 |
| Plastic012A_MatteRoughness | .590 | .531–.783 |
| Rubber001_MatteRoughness | .780 | .656–.924 |
| Metal050A_SatinRoughness | .230 | .209–.258 |
| Metal050A_CoatedWheelRoughness | .410 | .394–.432 |

Скаляр roughness = 1.0 для этих карт (и оригинального протектора ~.823). Для оптического полимера отдельно выбран целевой средний roughness .24–.27: скаляр рассчитывается из измеренного среднего карты Optic_Roughness .358. Для металлического рефлектора намеренно коэффициент .78 от сатинированного металла (~.18). Albedo/Emission — цветовые текстуры, roughness/metallic/normal — данные; GL Y+ normal maps, без программной инверсии. Металлические поверхности имеют карту Metal050A_Metalness (среднее ~1.0) и metallic=1, а серебристые окрашенные колпаки выделены в `wheel_finish`: metallic=.16 как эффективная смесь мелких частиц пигмента и диэлектрического связующего, roughness ~.41, слабый clearcoat. На кузове metallic снижен .32→.18, clearcoat .72→.42, clearcoat roughness .15→.24; это приближение окрашенного металлика, а не голого листа. Все диэлектрики сохраняют specular .5. Стекло metallic=0, roughness .11, clearcoat отключён (одна гладкая поверхность): встроенный Fresnel-блик при скользящем угле, упрощённый прозрачный цвет (лобовое alpha .085, боковые .23) для читаемости дороги. Это не физический рейтрейсинг ломберов/двойного ламинированного стекла и не моделирование преломления. Live mirror viewport не менялся.

Оптика разделена на диэлектрические линзы, металлические рефлекторы и переключаемые emissive-зоны. `emitter` использует почти нейтральную цветовую карту оптики как слабую модуляцию излучения (multiply), исходные энергии/цвета поворотников, стоп-сигнала, ближнего/дальнего/заднего света сохранены; изменение материалов не создаёт физического освещения окружающих объектов само по себе, существующие реальные SpotLight остаются. Геометрия, колесные центры, коллизии, управление и физика не изменены.
