const int VRX_PIN    = A0; // 搖桿左右軸 (VRx)
const int SW_PIN     = 2;  // 搖桿中間按鈕 (SW)
const int BUZZER_PIN = 8;  // 蜂鳴器正極 (+)

void setup() {
  Serial.begin(9600);
  pinMode(SW_PIN, INPUT_PULLUP);
  pinMode(BUZZER_PIN, OUTPUT);
}

void loop() {
  // 1. 讀取搖桿左右方向與中間按鈕
  int xVal = analogRead(VRX_PIN);
  int swVal = digitalRead(SW_PIN);

  int dir = 0;
  if (xVal < 420) {
    dir = -1; // 左
  } else if (xVal > 600) {
    dir = 1;  // 右
  }

  Serial.print(dir);
  Serial.print(",");
  Serial.println(swVal == LOW ? 1 : 0);

  // 2. 接收來自 Processing 的音效指令
  while (Serial.available() > 0) {
    char cmd = Serial.read();
    if (cmd == 'M') {
      play100MSound();
    } else if (cmd == 'F') {
      playFallSound();
    } else if (cmd == 'B') {
      playBossSound();
    } else if (cmd == 'S') {
      playBossShootSound();
    }
  }

  delay(20);
}

// 100M 里程碑提示音效
void play100MSound() {
  tone(BUZZER_PIN, 587, 110);
  delay(120);
  tone(BUZZER_PIN, 784, 110);
  delay(120);
  tone(BUZZER_PIN, 1047, 220);
  delay(230);
  noTone(BUZZER_PIN);
}

// 掉下去 / 死亡掉落音效
void playFallSound() {
  for (int freq = 520; freq >= 150; freq -= 25) {
    tone(BUZZER_PIN, freq, 22);
    delay(20);
  }
  noTone(BUZZER_PIN);
}

// 魔王登場 / 魔王音效（低沉威嚇雙音）
void playBossSound() {
  tone(BUZZER_PIN, 196, 140); // G3
  delay(150);
  tone(BUZZER_PIN, 147, 220); // D3
  delay(230);
  noTone(BUZZER_PIN);
}

// 魔王發射子彈音效（短促向下掃頻）
void playBossShootSound() {
  for (int freq = 760; freq >= 340; freq -= 70) {
    tone(BUZZER_PIN, freq, 14);
    delay(12);
  }
  noTone(BUZZER_PIN);
}
