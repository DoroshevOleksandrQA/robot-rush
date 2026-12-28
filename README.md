# ROBOT RUSH 0.1.1 — PORT ESCAPE

Godot 4.3, рендерер Compatibility (`gl_compatibility`, в том числе на mobile). Первые 300 м трассы собираются скриптом [scripts/level_builder.gd](scripts/level_builder.gd): меш и коллизия одного размера.

## Запуск

Открыть папку в Godot 4.3. Главная сцена: `res://scenes/main.tscn`.

ПК: WASD относительно камеры, мышь — обзор, Space — прыжок, Shift — бег, Esc — пауза.
Android: левый стик, свайп справа — камера, Jump и Boost. Пальцы независимы.

## Сборка APK

Workflow: [.github/workflows/android-build.yml](.github/workflows/android-build.yml).

На `ubuntu-latest` он ставит Godot **4.3-stable**, экспортные шаблоны, Android SDK 34, JDK 17, debug keystore (`androiddebugkey` / `android`) и пишет `editor_settings-4.3.tres`. Debug APK уходит в artifact `robot-rush-0.1.1-debug-apk`. Gradle-сборка выключена: используется готовый `android_debug.apk` из шаблонов. В этом окружении APK не собирался — SDK здесь нет.

## Проверки, которые реально запускались

Godot 4.3.stable (`77dcf97d8`), headless:

- Импорт проекта и GLB прошёл, сцена и текстуры появились в `.godot/imported`.
- `scripts/self_check.gd`: coyote-таймер в воздухе только убывает; WASD, диагональ и повёрнутая камера дают единичный горизонтальный вектор. Результат: `SELF_CHECK OK`.
- Главная сцена: без GDScript-ошибок. Робот стоит на полу (`floor=true`), AnimationTree включён, клип `idle`. В GLB найдены `idle`, `walk`, `run`, `fall`, `jump`, `defeat_03` и длинный realistic-jump; прыжок берёт realistic. Горизонтальный сдвиг Hips снят у 7 клипов.
- Телепорт в сферу: счёт `0 → 10`, орбы `0 → 1`, сфера удалена. Финиш — `BoxShape3D (10, 5, 4)` в `z = -300`. У 61 твёрдого тела размер коллизии совпал с мешем (`bad=0`).
- Уровень: `solids=73`, `pickups=17`.

Headless dummy-рендер пишет `mesh_get_surface_count: Parameter "m" is null`. Это пустой рендерер без GPU, не ошибка скриптов.

Не проверялось: экспорт APK, устройство Android, полный прогон до арки руками, ощущение анимаций на экране.
