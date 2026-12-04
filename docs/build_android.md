# Сборка APK для Android

Проект уже подготовлен: портретная ориентация, рендер GL Compatibility, растягивание под экран,
иконки для Android лежат в `assets/icons/android/` (192×192 и адаптивная 432×432).

## Что нужно один раз

1. **JDK 17** (например, Temurin 17). Другие версии Java Godot не принимает.
2. **Android SDK**: `cmdline-tools;latest`, `platform-tools`, `build-tools;35.0.0`
   (через Android Studio → SDK Manager или `sdkmanager` из command-line tools).
3. **Шаблоны экспорта Godot** той же версии, что редактор:
   «Редактор → Управление шаблонами экспорта → Скачать и установить».
4. «Редактор → Настройки редактора → Экспорт → Android»: путь к JDK 17 и к Android SDK.

## Пресет экспорта

«Проект → Экспорт → Добавить… → Android»:

| Поле | Значение |
|---|---|
| Package → Unique Name | `ru.coffeeshop.game` |
| Package → Name | Кофейня |
| Version → Code / Name | `2` / `1.1` (Code увеличивать с каждой новой версией) |
| Launcher Icons → Main 192×192 | `res://assets/icons/android/icon_192.png` |
| Launcher Icons → Adaptive Foreground | `res://assets/icons/android/adaptive_foreground_432.png` |
| Launcher Icons → Adaptive Background | `res://assets/icons/android/adaptive_background_432.png` |
| Permissions → Vibrate | включить (игра вибрирует при ошибках) |
| Screen → Immersive Mode | включить |
| Architectures | armeabi-v7a и arm64-v8a |

## Подпись

Для установки на свой телефон хватает отладочного ключа (`androiddebugkey` / пароль `android`).
Создать его можно так (keytool лежит в `bin` JDK 17):

```
keytool -genkeypair -v -keystore debug.keystore -storepass android -alias androiddebugkey -keypass android -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Android Debug,O=Android,C=US"
```

Его путь указывается в пресете (Keystore → Debug и Release). Обновление поверх установленной игры
ставится только если APK подписан **тем же** ключом — храните файл ключа.
Для публикации в магазине нужен собственный релизный ключ с вашим паролем.

## Экспорт

«Проект → Экспорт → Android → Экспорт проекта…» → `Кофейня.apk`, без галочки «В режиме отладки».
Или из командной строки:

```
godot --headless --path <проект> --export-release "Android" Кофейня.apk
```

## Установка на телефон

- Скопировать APK на телефон и открыть (разрешить установку из неизвестных источников), или
- включить «Отладку по USB» и выполнить `adb install -r Кофейня.apk` (adb лежит в `platform-tools`).
