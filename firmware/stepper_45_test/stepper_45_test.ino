#include <U8g2lib.h>
#include <Stepper.h>

// Same wiring and step calibration as the pillbox firmware.
constexpr uint8_t motorIn1 = 26;
constexpr uint8_t motorIn2 = 27;
constexpr uint8_t motorIn3 = 32;
constexpr uint8_t motorIn4 = 33;
constexpr uint8_t hallPin = 23;
constexpr int stepsPerRev = 2048;
constexpr int stepsPerSection = stepsPerRev / 8; // 256 steps = 45 degrees
constexpr int motorRpm = 10;

Stepper motor(stepsPerRev, motorIn1, motorIn3, motorIn2, motorIn4);
U8G2_SSD1306_128X64_NONAME_F_SW_I2C oled(U8G2_R0, 19, 18, U8X8_PIN_NONE);

void showCentered(const char* line1, const char* line2) {
  oled.clearBuffer();
  oled.setFont(u8g2_font_6x12_tf);
  int x1 = (128 - oled.getStrWidth(line1)) / 2;
  int x2 = (128 - oled.getStrWidth(line2)) / 2;
  oled.drawStr(x1 < 0 ? 0 : x1, 25, line1);
  oled.drawStr(x2 < 0 ? 0 : x2, 45, line2);
  oled.sendBuffer();
}

bool hallActive() {
  return digitalRead(hallPin) == LOW;
}

void setup() {
  Serial.begin(115200);
  pinMode(hallPin, INPUT_PULLUP);
  motor.setSpeed(motorRpm);
  oled.setBusClock(400000);
  oled.begin();

  showCentered("Buscando Hall", "Giro continuo...");
  Serial.println("Buscando Hall en sentido de homing (-)");

  while (!hallActive()) {
    motor.step(-1);
  }

  delay(250); // settle on the Hall mark
  showCentered("Hall encontrado", "Punto cero");
  Serial.println("Hall encontrado: punto cero");
  delay(1500);

  for (uint8_t section = 1; section <= 8; ++section) {
    char first[24];
    char second[24];
    snprintf(first, sizeof(first), "Tramo %u de 8", section);
    snprintf(second, sizeof(second), "%u grados", section * 45);
    showCentered(first, second);
    Serial.printf("Tramo %u/8: avanzando 256 pasos (45 grados)\n", section);
    motor.step(stepsPerSection);
    delay(3000); // pause so the user can observe each stop
  }

  showCentered("Vuelta completa", "Detenido en cero");
  Serial.println("Vuelta completa: detenido en el punto final.");
  // Keep the stepper coils energized to hold this final position.
}

void loop() {
  // Intentionally idle after one complete revolution.
  delay(1000);
}
