# Smart Pillbox (IoT Medication Dispenser & Mobile App)

Unified repository containing the **Flutter mobile application** (`app/`) and the **ESP32 Arduino firmware** (`firmware/`).

## Structure

- `app/` — Flutter mobile app with BLE synchronization, live dose countdown, 5-minute single-dose automatic postponement & history, Cupertino UI, Lía AI assistant (with OTC Peruvian pharmacy product links), and offline neural Spanish TTS (`sherpa_onnx`).
- `firmware/esp32_leds_progresivos/` — ESP32 firmware controlling the 28BYJ-48 stepper motor, Hall homing sensor, PCA9685 LED driver, SSD1306 OLED display, buzzer, NVS `Preferences`, and BLE GATT service.
- `firmware/stepper_45_test/` — Stepper 45° calibration test sketch.

## Setup

1. **Firmware:** Open `firmware/esp32_leds_progresivos/esp32_leds_progresivos.ino` in Arduino IDE / `arduino-cli` targeting ESP32.
2. **App:** Copy `app/assistant_server/.env.example` to `app/assistant_server/.env`, set `OPENAI_API_KEY`, and run `app/build-mobile-with-key.ps1`.
