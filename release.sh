#!/bin/bash

# Цвета для терминала
GREEN='\033[0;32m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${BLUE}=== DeepNight Launcher Release Tool (Multi-ABI) ===${NC}"

# 1. Проверка gh CLI
if ! command -v gh &> /dev/null; then
    echo -e "${RED}Ошибка: GitHub CLI (gh) не установлен.${NC}"
    echo "Установите его: sudo apt install gh && gh auth login"
    exit 1
fi

# 2. Читаем версию из build.gradle.kts
VERSION_NAME=$(grep "val appVersionName =" app/build.gradle.kts | cut -d '"' -f 2)
VERSION_CODE=$(grep "val appVersionCode =" app/build.gradle.kts | awk '{print $4}')

if [ -z "$VERSION_NAME" ]; then
    echo -e "${RED}Ошибка: Не удалось прочитать версию из build.gradle.kts${NC}"
    exit 1
fi

echo -e "Готовим мульти-релиз: ${GREEN}v$VERSION_NAME ($VERSION_CODE)${NC}"

# 3. Принудительное использование свежесобранного APK
APK_UNIVERSAL="app/build/outputs/apk/release/app-release.apk"
if [ ! -f "$APK_UNIVERSAL" ]; then
    APK_UNIVERSAL=$(find app/build/outputs/apk/release -name "*.apk" | head -n 1)
fi

CHANGELOG_TEXT="Список изменений v${VERSION_NAME} (Build ${VERSION_CODE}):

🧊 Настоящие 3D-иконки «Живое стекло»
* Переработан рендер иконок рабочего стола в OpenGL ES 3.0: настоящий 3D-меш с 45° фаской, боковыми гранями, естественным переливом студийного света, симметричным покачиванием (±30°) и физическим 3D-кликом при нажатии OK.
* Убрано искажение по краям экрана — сетка, тени и 3D-подписи идеально выровнены под каждой иконкой.
* Улучшен режим перестановки иконок: выбранная иконка приподнимается по Z с плавным «дыханием», остальные мягко приглушаются.

✨ Единый стиль статус-бара, сайдбара и папок
* Правые кнопки статус-бара выполнены в виде объёмных 3D-стеклянных сфер, добавлены умная индикация RAM и мини-шкала громкости, убран лишний неон при фокусе.
* Боковое меню, раскрытые папки и модальные окна переведены на единое матовое стекло с кристально-белым фокусом и мягким эффектом 3D-глубины сцены при открытии.

🧠 Умный и быстрый локальный ИИ
* Оптимизированы сэмплинг, стоп-токены и системные промпты для более точных ответов на русском языке.
* Исправлены ложные срабатывания голосовых команд (в том числе «продолжи», «пока», «алиса», «радио» и правила обучения), добавлен LLM-классификатор живой речи для устройств с ≥3 ГБ ОЗУ.
* Подобраны оптимальные профили офлайн-моделей (включая ультрабыстрый компактный профиль для 32-битных ТВ) и понятное уведомление, если офлайн-модель ещё не загружена.

⚡ Быстрый старт
* Оптимизирован холодный старт лаунчера: чтение настроек и регистрация системных ресиверов вынесены с главного потока."

# 4. Поиск APK для разных архитектур (armeabi-v7a, arm64-v8a, universal)
APK_ARM=$(find app/build/outputs/apk/release -maxdepth 1 -name "*armeabi-v7a-release.apk" | head -n 1)
APK_ARM64=$(find app/build/outputs/apk/release -maxdepth 1 -name "*arm64-v8a-release.apk" | head -n 1)
APK_UNIVERSAL=$(find app/build/outputs/apk/release -maxdepth 1 -name "*universal-release.apk" | head -n 1)

if [ -z "$APK_UNIVERSAL" ]; then
    APK_UNIVERSAL=$(find app/build/outputs/apk/release -maxdepth 1 -name "app-release.apk" | head -n 1)
fi

if [ -z "$APK_ARM" ] && [ -z "$APK_ARM64" ] && [ -z "$APK_UNIVERSAL" ]; then
    echo -e "${RED}Ошибка: APK не найдены! Сначала выполните: ./gradlew :app:assembleRelease${NC}"
    exit 1
fi

echo -e "Найдены файлы:"
[ -f "$APK_ARM" ] && echo -e "- ARM (32bit / armeabi-v7a): ${GREEN}$(basename "$APK_ARM") ($(du -h "$APK_ARM" | cut -f1))${NC}"
[ -f "$APK_ARM64" ] && echo -e "- ARM64 (64bit / arm64-v8a): ${GREEN}$(basename "$APK_ARM64") ($(du -h "$APK_ARM64" | cut -f1))${NC}"
[ -f "$APK_UNIVERSAL" ] && echo -e "- Universal: ${GREEN}$(basename "$APK_UNIVERSAL") ($(du -h "$APK_UNIVERSAL" | cut -f1))${NC}"

# 5. Обновление update.json (universal в link/url + раздельные ABI ссылки в links)
UPDATE_JSON="update.json"
if [ ! -f "$UPDATE_JSON" ]; then
    echo '{"versionCode": 0, "versionName": "0", "link": "", "changelog": ""}' > "$UPDATE_JSON"
fi

BASE_URL="https://github.com/Igor1974/Custom-Launcher-ROOT-/releases/download/v$VERSION_NAME"
DOWNLOAD_URL=""
ARM_URL=""
ARM64_URL=""
UNIVERSAL_URL=""

if [ -n "$APK_UNIVERSAL" ]; then
    UNIVERSAL_URL="$BASE_URL/$(basename "$APK_UNIVERSAL")"
    DOWNLOAD_URL="$UNIVERSAL_URL"
fi
if [ -n "$APK_ARM" ]; then
    ARM_URL="$BASE_URL/$(basename "$APK_ARM")"
    [ -z "$DOWNLOAD_URL" ] && DOWNLOAD_URL="$ARM_URL"
fi
if [ -n "$APK_ARM64" ]; then
    ARM64_URL="$BASE_URL/$(basename "$APK_ARM64")"
    [ -z "$DOWNLOAD_URL" ] && DOWNLOAD_URL="$ARM64_URL"
fi

echo -e "${BLUE}Обновляю $UPDATE_JSON (universal + per-ABI links)...${NC}"
export CHANGELOG_ENV="$CHANGELOG_TEXT"
export DOWNLOAD_URL_ENV="$DOWNLOAD_URL"
export ARM_URL_ENV="$ARM_URL"
export ARM64_URL_ENV="$ARM64_URL"
export UNIVERSAL_URL_ENV="$UNIVERSAL_URL"
python3 -c "
import json, os
with open('$UPDATE_JSON', 'r') as f:
    data = json.load(f)
data['versionCode'] = $VERSION_CODE
data['versionName'] = '$VERSION_NAME'
data['url'] = os.environ.get('DOWNLOAD_URL_ENV', '')
data['link'] = os.environ.get('DOWNLOAD_URL_ENV', '')
links = {}
if os.environ.get('ARM64_URL_ENV'):
    links['arm64-v8a'] = os.environ['ARM64_URL_ENV']
if os.environ.get('ARM_URL_ENV'):
    links['armeabi-v7a'] = os.environ['ARM_URL_ENV']
if os.environ.get('UNIVERSAL_URL_ENV'):
    links['universal'] = os.environ['UNIVERSAL_URL_ENV']
data['links'] = links
data['changelog'] = os.environ.get('CHANGELOG_ENV', '')
with open('$UPDATE_JSON', 'w') as f:
    json.dump(data, f, indent=4, ensure_ascii=False)
"

# 6. Git commit & push (только релизные файлы)
echo -e "${BLUE}Синхронизация релизных файлов с Git...${NC}"
git commit --only -m "Prepare release v$VERSION_NAME ($VERSION_CODE) - Liquid Glass UI, Fast Boot & RAM Optimization" -- update.json release.sh
git pull origin main --rebase --autostash
git push origin main

# 7. Создание релиза на GitHub
TAG="v$VERSION_NAME"
echo -e "${BLUE}Публикация релиза $TAG в GitHub...${NC}"

if gh release view "$TAG" &>/dev/null; then
    echo "Релиз $TAG уже существует. Перезаписываю..."
    gh release delete "$TAG" --yes
    git push --delete origin "$TAG" 2>/dev/null
    sleep 3
fi

files=()
[ -f "$APK_ARM" ] && files+=("$APK_ARM")
[ -f "$APK_ARM64" ] && files+=("$APK_ARM64")
[ -f "$APK_UNIVERSAL" ] && files+=("$APK_UNIVERSAL")

echo "Загружаю файлы: ${files[*]}"

gh release create "$TAG" "${files[@]}" \
    --title "DeepNight Launcher v$VERSION_NAME - Liquid Glass UI, Fast Boot & RAM Optimization" \
    --notes "$CHANGELOG_TEXT" \
    --target main

if [ $? -eq 0 ]; then
    echo -e "\n${GREEN}======================================"
    echo -e "    РЕЛИЗ v$VERSION_NAME УСПЕШНО ЗАВЕРШЕН!"
    echo -e "======================================${NC}"
else
    echo -e "${RED}Произошла ошибка при создании релиза.${NC}"
fi
