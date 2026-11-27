#!/usr/bin/env bash
# Полный прогон проверок: синтаксис, глобалы, движок, карьера, сериализация, смоук-тест UI
set -e
cd "$(dirname "$0")/.."
python3 -I tests/syntax_check.py
python3 -I tests/globals_check.py | tail -1
python3 -I tests/harness.py tests/test_engine.lua | tail -3
python3 -I tests/harness.py tests/test_career.lua | grep -E "^day"
python3 -I tests/harness.py tests/test_serialize.lua | tail -2
python3 -I tests/harness.py tests/test_client.lua | tail -1
