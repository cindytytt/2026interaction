import processing.serial.*;

Serial myPort;
final String TARGET_PORT = "COM6"; // 直接指定接在 COM5

PFont uiFont; // 中文字型

int joyDir = 0;      // -1: 左, 0: 中, 1: 右
int joyBtn = 0;      // 1: 搖桿中間按鈕按下, 0: 未按下

// 遊戲畫面狀態：
// 0 = 執行程式後的首頁（上下排列：無盡模式 / 挑戰模式）
// 1 = 遊戲進行中
// 2 = 死亡結算畫面
int gameState = 0;

// 模式：0 = 無盡模式, 1 = 挑戰模式
int gameMode = 0;
int menuIndex = 0; // 首頁選單游標（0: 無盡模式, 1: 挑戰模式）

// 音效觸發旗標
boolean send100mCmdRequested = false;
boolean sendFallCmdRequested = false;
boolean sendBossCmdRequested = false;
boolean sendBossShootCmdRequested = false;
int lastMilestone100M = 0;

// 小鳥狀態
float birdX, birdY;
float birdVX = 0, birdVY = 0;
float birdSize = 32;
boolean facingLeft = false;

// 挑戰模式：小鳥 3 點血量、短暫無敵、自動往上射擊冷卻
int birdHP = 3;
final int birdMaxHP = 3;
int invulnFrames = 0;
int shootCooldown = 0;

// 挑戰模式：最前方的 BOSS 魔王
float bossX, bossY, bossW = 136, bossH = 52, bossVX = 2.5;
int bossHP = 50;
final int bossMaxHP = 50;
int bossAttackTimer = 0;
int bossHitFlash = 0;
int bossWaveCount = 0;
boolean bossDefeated = false;

// 物理與高度參數
float gravity = 0.42;
float normalJumpVY = -12.5;
float superJumpVY = -22.0;
float cameraScrollThreshold = 255;

int currentHeightPx = 0;
int maxHeightPx = 0;
float pixelsPerMeter = 25.0;

// 首頁上下兩個模式按鈕與結算畫面重玩按鈕
float endlessBtnX, endlessBtnY, menuBtnW = 310, menuBtnH = 88;
float challengeBtnX, challengeBtnY;
float restartBtnX, restartBtnY, restartBtnW = 220, restartBtnH = 50;

ArrayList<Platform> platforms;
ArrayList<BoostItem> boosts;
ArrayList<Particle> particles;
ArrayList<Bullet> playerBullets;
ArrayList<EnemyBullet> bossBullets;

void setup() {
  size(450, 750);
  textAlign(CENTER, CENTER);

  // 載入微軟正黑體以支援繁體中文
  uiFont = createFont("Microsoft JhengHei", 24, true);
  textFont(uiFont);

  endlessBtnX = width / 2.0 - menuBtnW / 2.0;
  endlessBtnY = 235;

  challengeBtnX = width / 2.0 - menuBtnW / 2.0;
  challengeBtnY = 355;

  restartBtnX = width / 2.0 - restartBtnW / 2.0;
  restartBtnY = 470;

  connectCOM5();
  gameState = 0;
}

void connectCOM5() {
  try {
    myPort = new Serial(this, TARGET_PORT, 9600);
    myPort.bufferUntil('\n');
    println("成功連接至 " + TARGET_PORT);
  } catch (Exception e) {
    println("無法連接 " + TARGET_PORT + "，請確認是否被其他程式佔用或埠號是否正確。");
    println("目前偵測到的序列埠：");
    printArray(Serial.list());
  }
}

void startMode(int selectedMode) {
  gameMode = selectedMode;
  gameState = 1;

  birdX = width / 2.0;
  birdY = height - 140;
  birdVX = 0;
  birdVY = normalJumpVY;
  facingLeft = false;

  birdHP = birdMaxHP;
  invulnFrames = 0;
  shootCooldown = 0;

  currentHeightPx = 0;
  maxHeightPx = 0;
  lastMilestone100M = 0;
  send100mCmdRequested = false;
  sendFallCmdRequested = false;
  sendBossCmdRequested = false;
  sendBossShootCmdRequested = false;

  // 挑戰模式：最前方 BOSS 初始化並觸發魔王登場音效
  bossX = width / 2.0;
  bossY = 128;
  bossVX = 2.5;
  bossHP = bossMaxHP;
  bossAttackTimer = 45;
  bossHitFlash = 0;
  bossWaveCount = 0;
  bossDefeated = false;

  if (gameMode == 1) {
    sendBossCmdRequested = true;
  }

  platforms = new ArrayList<Platform>();
  boosts = new ArrayList<BoostItem>();
  particles = new ArrayList<Particle>();
  playerBullets = new ArrayList<Bullet>();
  bossBullets = new ArrayList<EnemyBullet>();

  platforms.add(new Platform(width / 2.0 - 45, height - 90, 90, 16, 0));

  float y = height - 165;
  while (y > -100) {
    spawnPlatformRow(y);
    y -= random(65, 95);
  }
}

void spawnPlatformRow(float y) {
  int type = pickPlatformType();
  float pw = (type == 2) ? 80 : 88;
  float px = random(20, width - pw - 20);
  platforms.add(new Platform(px, y, pw, 16, type));

  if (type != 2 && random(1) < 0.16) {
    boosts.add(new BoostItem(px + pw / 2.0, y - 14));
  }
}

int pickPlatformType() {
  float progress = constrain(maxHeightPx / 4000.0, 0, 1);
  float r = random(1);
  if (r < lerp(0.68, 0.40, progress)) {
    return 0; // 一般木板
  } else if (r < lerp(0.88, 0.72, progress)) {
    return 1; // 會動的木板
  } else {
    return 2; // 跳一次才會碎掉的木板
  }
}

void draw() {
  drawBackgroundGrid();

  if (gameState == 0) {
    drawTitleAndModeMenu();
  } else if (gameState == 1) {
    updatePlaying();
    drawWorld();
    drawTopHUD();
  } else if (gameState == 2) {
    drawWorld();
    drawTopHUD();
    drawGameOverOverlay();
  }

  sendArduinoSoundCommands();
}

void drawTitleAndModeMenu() {
  noStroke();
  fill(38, 42, 52);
  rect(0, 0, width, 78);

  fill(255, 215, 65);
  textSize(26);
  text("小鳥跳跳大冒險", width / 2.0, 30);

  fill(210);
  textSize(13);
  text("COM5 搖桿控制・跳板往上衝刺", width / 2.0, 56);

  drawBird(width / 2.0, 148 + sin(frameCount * 0.08) * 6, 38, false);

  fill(65, 50, 35);
  textSize(16);
  text("▼ 選擇模式開始遊戲 ▼", width / 2.0, 204);

  // 【上方】1. 無盡模式
  boolean hoverEndless = isMouseOverRect(endlessBtnX, endlessBtnY, menuBtnW, menuBtnH);
  boolean selEndless = (menuIndex == 0) || hoverEndless;

  fill(selEndless ? color(62, 165, 112) : color(245, 240, 228));
  stroke(selEndless ? color(28, 95, 60) : color(130, 115, 95));
  strokeWeight(selEndless ? 3.5 : 2);
  rect(endlessBtnX, endlessBtnY, menuBtnW, menuBtnH, 14);

  fill(selEndless ? color(255) : color(45, 38, 30));
  textSize(22);
  text("無盡模式", width / 2.0, endlessBtnY + 30);
  textSize(13);
  fill(selEndless ? color(235, 255, 245) : color(110, 95, 80));
  text("一般跳高玩法・挑戰最高 M 數與 100M 里程碑", width / 2.0, endlessBtnY + 60);

  // 【下方】2. 挑戰模式
  boolean hoverChallenge = isMouseOverRect(challengeBtnX, challengeBtnY, menuBtnW, menuBtnH);
  boolean selChallenge = (menuIndex == 1) || hoverChallenge;

  fill(selChallenge ? color(214, 72, 56) : color(245, 240, 228));
  stroke(selChallenge ? color(120, 25, 18) : color(130, 115, 95));
  strokeWeight(selChallenge ? 3.5 : 2);
  rect(challengeBtnX, challengeBtnY, menuBtnW, menuBtnH, 14);

  fill(selChallenge ? color(255) : color(45, 38, 30));
  textSize(22);
  text("挑戰模式（BOSS 戰）", width / 2.0, challengeBtnY + 30);
  textSize(13);
  fill(selChallenge ? color(255, 235, 232) : color(110, 95, 80));
  text("最前方魔王發射彈幕・小鳥自動射擊・受傷3次死亡", width / 2.0, challengeBtnY + 60);

  fill(105, 95, 85);
  textSize(13);
  text("搖桿左右切換・按搖桿中間按鈕或直接點擊模式開始", width / 2.0, 505);
}

void sendArduinoSoundCommands() {
  if (myPort == null) return;

  if (send100mCmdRequested) {
    send100mCmdRequested = false;
    myPort.write('M');
    println("送出音效指令：M (100M 提示)");
  }

  if (sendFallCmdRequested) {
    sendFallCmdRequested = false;
    myPort.write('F');
    println("送出音效指令：F (掉落/死亡音效)");
  }

  if (sendBossCmdRequested) {
    sendBossCmdRequested = false;
    myPort.write('B');
    println("送出音效指令：B (魔王音效)");
  }

  if (sendBossShootCmdRequested) {
    sendBossShootCmdRequested = false;
    myPort.write('S');
    println("送出音效指令：S (魔王發射子彈音效)");
  }
}

void drawBackgroundGrid() {
  background(252, 248, 238);
  stroke(235, 228, 212);
  strokeWeight(1);
  int step = 25;
  for (int x = 0; x < width; x += step) {
    line(x, 0, x, height);
  }
  for (int y = 0; y < height; y += step) {
    line(0, y, width, y);
  }
}

void updatePlaying() {
  if (invulnFrames > 0) invulnFrames--;
  if (bossHitFlash > 0) bossHitFlash--;

  int moveDir = joyDir;
  if (keyPressed) {
    if (keyCode == LEFT || key == 'a' || key == 'A') moveDir = -1;
    if (keyCode == RIGHT || key == 'd' || key == 'D') moveDir = 1;
  }

  if (moveDir != 0) {
    facingLeft = (moveDir < 0);
    birdVX = lerp(birdVX, moveDir * 6.5, 0.28);
  } else {
    birdVX = lerp(birdVX, 0, 0.18);
  }

  birdX += birdVX;

  if (birdX < -birdSize / 2) {
    birdX = width + birdSize / 2;
  } else if (birdX > width + birdSize / 2) {
    birdX = -birdSize / 2;
  }

  birdVY += gravity;
  birdY += birdVY;

  if (gameMode == 1) {
    shootCooldown--;
    if (shootCooldown <= 0) {
      shootCooldown = 10;
      playerBullets.add(new Bullet(birdX, birdY - birdSize * 0.55, 0, -11.5));
    }
    updateBossAndBullets();
  }

  if (birdY < cameraScrollThreshold) {
    float deltaY = cameraScrollThreshold - birdY;
    birdY = cameraScrollThreshold;

    currentHeightPx += deltaY;
    if (currentHeightPx > maxHeightPx) {
      maxHeightPx = currentHeightPx;
    }

    int meters = max(0, round(maxHeightPx / pixelsPerMeter));
    int milestone = (meters / 100) * 100;
    if (milestone >= 100 && milestone > lastMilestone100M) {
      lastMilestone100M = milestone;
      send100mCmdRequested = true;
    }

    for (Platform p : platforms) p.y += deltaY;
    for (BoostItem b : boosts) b.y += deltaY;
    for (Particle pt : particles) pt.y += deltaY;
    for (EnemyBullet eb : bossBullets) eb.y += deltaY;
  }

  for (int i = platforms.size() - 1; i >= 0; i--) {
    Platform p = platforms.get(i);
    p.update();

    if (!p.broken && birdVY > 0) {
      float birdBottomPrev = (birdY - birdVY) + birdSize / 2;
      float birdBottomCurr = birdY + birdSize / 2;
      boolean withinX = (birdX + birdSize * 0.35 > p.x) && (birdX - birdSize * 0.35 < p.x + p.w);
      boolean crossedTop = (birdBottomPrev <= p.y + 6) && (birdBottomCurr >= p.y);

      if (withinX && crossedTop) {
        if (p.type == 2) {
          if (!p.cracked) {
            p.cracked = true;
            birdY = p.y - birdSize / 2;
            birdVY = normalJumpVY;
            spawnWoodParticles(p.x + p.w / 2, p.y + p.h / 2, color(185, 145, 95));
          } else {
            p.broken = true;
            spawnWoodParticles(p.x + p.w / 2, p.y + p.h / 2, color(155, 100, 55));
          }
        } else {
          birdY = p.y - birdSize / 2;
          birdVY = normalJumpVY;
        }
      }
    }

    if (p.y > height + 40) {
      platforms.remove(i);
      float highestY = getHighestPlatformY();
      spawnPlatformRow(highestY - random(68, 96));
    }
  }

  for (int i = boosts.size() - 1; i >= 0; i--) {
    BoostItem b = boosts.get(i);
    b.update();

    if (dist(birdX, birdY, b.x, b.y) < birdSize * 0.65 + b.r) {
      birdVY = superJumpVY;
      spawnWoodParticles(b.x, b.y, color(255, 195, 0));
      boosts.remove(i);
      continue;
    }

    if (b.y > height + 40) {
      boosts.remove(i);
    }
  }

  for (int i = particles.size() - 1; i >= 0; i--) {
    Particle pt = particles.get(i);
    pt.update();
    if (pt.life <= 0) {
      particles.remove(i);
    }
  }

  if (birdY - birdSize / 2 > height || birdHP <= 0) {
    gameState = 2;
    sendFallCmdRequested = true;
  }
}

void updateBossAndBullets() {
  if (!bossDefeated) {
    bossX += bossVX;
    if (bossX - bossW / 2 <= 18) {
      bossX = 18 + bossW / 2;
      bossVX = abs(bossVX);
    } else if (bossX + bossW / 2 >= width - 18) {
      bossX = width - 18 - bossW / 2;
      bossVX = -abs(bossVX);
    }

    // 魔王時不時發射彈幕 + 播放魔王射彈音效
    bossAttackTimer--;
    if (bossAttackTimer <= 0) {
      bossWaveCount++;
      bossAttackTimer = 68;
      sendBossShootCmdRequested = true;

      if (bossWaveCount % 2 == 1) {
        float aimAngle = atan2(birdY - bossY, birdX - bossX);
        float[] spread = { -0.28, 0, 0.28 };
        for (float dAng : spread) {
          bossBullets.add(new EnemyBullet(
            bossX,
            bossY + bossH * 0.5,
            cos(aimAngle + dAng) * 4.3,
            sin(aimAngle + dAng) * 4.3
          ));
        }
      } else {
        float[] downAngles = { HALF_PI - 0.42, HALF_PI - 0.14, HALF_PI + 0.14, HALF_PI + 0.42 };
        for (float ang : downAngles) {
          bossBullets.add(new EnemyBullet(
            bossX,
            bossY + bossH * 0.5,
            cos(ang) * 3.9,
            sin(ang) * 3.9
          ));
        }
      }
    }
  } else {
    bossAttackTimer--;
    if (bossAttackTimer <= 0) {
      bossHP = bossMaxHP;
      bossDefeated = false;
      bossX = width / 2.0;
      bossAttackTimer = 55;
      sendBossCmdRequested = true; // 新魔王出現音效
    }
  }

  for (int i = playerBullets.size() - 1; i >= 0; i--) {
    Bullet b = playerBullets.get(i);
    b.update();

    if (!bossDefeated) {
      boolean hitBoss = abs(b.x - bossX) < (bossW * 0.5 + b.r) &&
                        abs(b.y - bossY) < (bossH * 0.5 + b.r);
      if (hitBoss) {
        bossHP -= 1;
        bossHitFlash = 5;
        spawnWoodParticles(b.x, b.y, color(255, 215, 70));
        playerBullets.remove(i);

        if (bossHP <= 0 && !bossDefeated) {
          bossHP = 0;
          bossDefeated = true;
          bossAttackTimer = 135;
          maxHeightPx += 500;
          sendBossCmdRequested = true; // 擊敗魔王音效
          spawnWoodParticles(bossX, bossY, color(255, 190, 40));
          spawnWoodParticles(bossX, bossY, color(230, 60, 60));
        }
        continue;
      }
    }

    if (b.y < 58) {
      playerBullets.remove(i);
    }
  }

  for (int i = bossBullets.size() - 1; i >= 0; i--) {
    EnemyBullet eb = bossBullets.get(i);
    eb.update();

    float hitDist = birdSize * 0.45 + eb.r;
    if (invulnFrames <= 0 && dist(birdX, birdY, eb.x, eb.y) < hitDist) {
      birdHP -= 1;
      invulnFrames = 65;
      spawnWoodParticles(birdX, birdY, color(235, 55, 55));
      bossBullets.remove(i);
      continue;
    }

    if (eb.y > height + 30 || eb.x < -30 || eb.x > width + 30) {
      bossBullets.remove(i);
    }
  }
}

float getHighestPlatformY() {
  float minY = height;
  for (Platform p : platforms) {
    if (p.y < minY) minY = p.y;
  }
  return minY;
}

void spawnWoodParticles(float cx, float cy, color c) {
  for (int i = 0; i < 12; i++) {
    particles.add(new Particle(cx + random(-15, 15), cy, random(-3.5, 3.5), random(-5, -1), c));
  }
}

void drawWorld() {
  for (Platform p : platforms) p.display();
  for (BoostItem b : boosts) b.display();

  if (gameMode == 1) {
    for (Bullet b : playerBullets) b.display();
    for (EnemyBullet eb : bossBullets) eb.display();
    if (!bossDefeated) {
      drawBoss();
    }
  }

  for (Particle pt : particles) pt.display();

  if (invulnFrames <= 0 || (invulnFrames / 5) % 2 == 0) {
    drawBird(birdX, birdY, birdSize, facingLeft);
  }
}

void drawBoss() {
  pushMatrix();
  translate(bossX, bossY);

  fill(bossHitFlash > 0 ? color(255, 155, 155) : color(132, 42, 96));
  stroke(50, 12, 36);
  strokeWeight(3);
  rect(-bossW / 2, -bossH / 2, bossW, bossH, 14);

  fill(240, 75, 55);
  triangle(-bossW * 0.35, -bossH / 2, -bossW * 0.22, -bossH / 2 - 16, -bossW * 0.1, -bossH / 2);
  triangle(bossW * 0.35, -bossH / 2, bossW * 0.22, -bossH / 2 - 16, bossW * 0.1, -bossH / 2);

  fill(255, 235, 85);
  noStroke();
  ellipse(-24, -2, 22, 14);
  ellipse(24, -2, 22, 14);
  fill(210, 20, 25);
  ellipse(-22, -2, 8, 8);
  ellipse(22, -2, 8, 8);

  stroke(45, 10, 30);
  strokeWeight(2.5);
  line(-34, -12, -14, -7);
  line(34, -12, 14, -7);

  float barW = bossW;
  float barH = 8;
  float ratio = constrain(bossHP / (float)bossMaxHP, 0, 1);
  noStroke();
  fill(45);
  rect(-barW / 2, -bossH / 2 - 28, barW, barH, 4);
  fill(235, 55, 55);
  rect(-barW / 2, -bossH / 2 - 28, barW * ratio, barH, 4);

  popMatrix();
}

void drawBird(float x, float y, float s, boolean flipLeft) {
  pushMatrix();
  translate(x, y);
  if (flipLeft) scale(-1, 1);

  fill(255, 210, 50);
  stroke(60, 45, 20);
  strokeWeight(2);
  ellipse(0, 0, s, s * 0.9);

  fill(245, 175, 30);
  float wingAngle = (birdVY < 0) ? -0.45 : 0.25;
  pushMatrix();
  translate(-s * 0.12, 2);
  rotate(wingAngle);
  ellipse(0, 0, s * 0.45, s * 0.26);
  popMatrix();

  fill(255);
  noStroke();
  ellipse(s * 0.18, -s * 0.1, s * 0.26, s * 0.26);
  fill(20);
  ellipse(s * 0.22, -s * 0.1, s * 0.12, s * 0.12);

  fill(255, 115, 25);
  stroke(60, 45, 20);
  strokeWeight(1.5);
  triangle(s * 0.35, -2, s * 0.62, 3, s * 0.35, 8);

  popMatrix();
}

void drawTopHUD() {
  int meters = max(0, round(maxHeightPx / pixelsPerMeter));

  noStroke();
  fill(42, 45, 52, 205);
  rect(0, 0, width, 56);

  fill(255);
  textSize(24);
  text(meters + " M", width / 2.0, 29);

  fill(215);
  textSize(13);
  text(gameMode == 1 ? "挑戰模式" : "無盡模式", 62, 29);

  if (gameMode == 1) {
    for (int i = 0; i < birdMaxHP; i++) {
      float hx = width - 86 + i * 26;
      float hy = 29;
      fill(i < birdHP ? color(240, 65, 65) : color(95, 95, 95));
      stroke(255);
      strokeWeight(1.5);
      ellipse(hx, hy, 18, 18);
    }
  }
}

void drawGameOverOverlay() {
  int finalMeters = max(0, round(maxHeightPx / pixelsPerMeter));

  fill(0, 0, 0, 155);
  noStroke();
  rect(0, 0, width, height);

  float boxW = 330;
  float boxH = 285;
  float boxX = (width - boxW) / 2.0;
  float boxY = (height - boxH) / 2.0;

  fill(255, 250, 240);
  stroke(70, 50, 30);
  strokeWeight(3);
  rect(boxX, boxY, boxW, boxH, 16);

  fill(50, 40, 30);
  textSize(27);
  String reasonTitle = (gameMode == 1 && birdHP <= 0) ? "小鳥受傷 3 次陣亡" : "遊戲結束";
  text(reasonTitle, width / 2.0, boxY + 46);

  fill(215, 95, 25);
  textSize(42);
  text(finalMeters + " M", width / 2.0, boxY + 104);

  restartBtnX = width / 2.0 - restartBtnW / 2.0;
  restartBtnY = boxY + 152;

  boolean hover = isMouseOverRect(restartBtnX, restartBtnY, restartBtnW, restartBtnH);
  fill(hover ? color(235, 115, 35) : color(215, 95, 25));
  stroke(70, 45, 20);
  strokeWeight(2);
  rect(restartBtnX, restartBtnY, restartBtnW, restartBtnH, 10);

  fill(255);
  textSize(18);
  text("再玩一次", width / 2.0, restartBtnY + restartBtnH / 2.0);

  fill(100);
  textSize(13);
  text("按搖桿中間按鈕重來・按 M 鍵回模式選單", width / 2.0, boxY + 240);
}

boolean isMouseOverRect(float rx, float ry, float rw, float rh) {
  return mouseX >= rx && mouseX <= rx + rw &&
         mouseY >= ry && mouseY <= ry + rh;
}

void serialEvent(Serial p) {
  String line = p.readStringUntil('\n');
  if (line != null) {
    line = trim(line);
    String[] parts = split(line, ',');
    if (parts.length >= 2) {
      int prevDir = joyDir;
      joyDir = int(parts[0]);

      if (gameState == 0 && joyDir != 0 && joyDir != prevDir) {
        menuIndex = (menuIndex == 0) ? 1 : 0;
      }

      int prevBtn = joyBtn;
      joyBtn = int(parts[1]);

      if (joyBtn == 1 && prevBtn == 0) {
        if (gameState == 0) {
          startMode(menuIndex);
        } else if (gameState == 2) {
          startMode(gameMode);
        }
      }
    }
  }
}

void mousePressed() {
  if (gameState == 0) {
    if (isMouseOverRect(endlessBtnX, endlessBtnY, menuBtnW, menuBtnH)) {
      startMode(0);
    } else if (isMouseOverRect(challengeBtnX, challengeBtnY, menuBtnW, menuBtnH)) {
      startMode(1);
    }
  } else if (gameState == 2) {
    if (isMouseOverRect(restartBtnX, restartBtnY, restartBtnW, restartBtnH)) {
      startMode(gameMode);
    }
  }
}

void keyPressed() {
  if (gameState == 0) {
    if (keyCode == UP || keyCode == DOWN || key == 'w' || key == 'W' || key == 's' || key == 'S') {
      menuIndex = (menuIndex == 0) ? 1 : 0;
    } else if (key == '\n' || key == '\r' || key == ' ') {
      startMode(menuIndex);
    }
  } else if (gameState == 2) {
    if (key == 'r' || key == 'R' || key == ' ') {
      startMode(gameMode);
    } else if (key == 'm' || key == 'M') {
      gameState = 0;
    }
  }
}

class Bullet {
  float x, y, vx, vy, r = 5;

  Bullet(float x, float y, float vx, float vy) {
    this.x = x;
    this.y = y;
    this.vx = vx;
    this.vy = vy;
  }

  void update() {
    x += vx;
    y += vy;
  }

  void display() {
    fill(255, 225, 45);
    stroke(180, 110, 0);
    strokeWeight(1.5);
    ellipse(x, y, r * 2, r * 2.4);
  }
}

class EnemyBullet {
  float x, y, vx, vy, r = 7.5;

  EnemyBullet(float x, float y, float vx, float vy) {
    this.x = x;
    this.y = y;
    this.vx = vx;
    this.vy = vy;
  }

  void update() {
    x += vx;
    y += vy;
  }

  void display() {
    fill(225, 45, 75);
    stroke(90, 10, 25);
    strokeWeight(2);
    ellipse(x, y, r * 2, r * 2);
  }
}

class Platform {
  float x, y, w, h;
  int type;
  float vx = 0;
  boolean cracked = false;
  boolean broken = false;

  Platform(float x, float y, float w, float h, int type) {
    this.x = x;
    this.y = y;
    this.w = w;
    this.h = h;
    this.type = type;
    if (type == 1) {
      vx = random(1) < 0.5 ? -2.2 : 2.2;
    }
  }

  void update() {
    if (type == 1 && !broken) {
      x += vx;
      if (x <= 8) {
        x = 8;
        vx = abs(vx);
      } else if (x + w >= width - 8) {
        x = width - 8 - w;
        vx = -abs(vx);
      }
    }
  }

  void display() {
    if (broken) return;

    pushMatrix();
    translate(x, y);
    strokeWeight(2);

    if (type == 0) {
      fill(175, 115, 62);
      stroke(95, 58, 28);
      rect(0, 0, w, h, 5);
    } else if (type == 1) {
      fill(75, 165, 155);
      stroke(35, 95, 88);
      rect(0, 0, w, h, 5);
      fill(255);
      noStroke();
      triangle(10, h / 2, 16, h / 2 - 4, 16, h / 2 + 4);
      triangle(w - 10, h / 2, w - 16, h / 2 - 4, w - 16, h / 2 + 4);
    } else if (type == 2) {
      float sag = cracked ? 3 : 0;
      fill(cracked ? color(175, 130, 88) : color(205, 172, 132));
      stroke(125, 90, 55);
      rect(0, sag, w, h, 4);

      stroke(110, 70, 35);
      strokeWeight(cracked ? 2.2 : 1.3);
      line(w * 0.35, sag, w * 0.40, sag + h * 0.65);
      line(w * 0.40, sag + h * 0.65, w * 0.32, sag + h);
      if (cracked) {
        line(w * 0.68, sag, w * 0.62, sag + h * 0.6);
        line(w * 0.62, sag + h * 0.6, w * 0.72, sag + h);
      }
    }

    popMatrix();
  }
}

class BoostItem {
  float x, y, r = 11;
  float phase = random(TWO_PI);

  BoostItem(float x, float y) {
    this.x = x;
    this.y = y;
  }

  void update() {
    phase += 0.1;
  }

  void display() {
    float bob = sin(phase) * 3;
    pushMatrix();
    translate(x, y + bob);

    fill(255, 200, 20);
    stroke(160, 105, 0);
    strokeWeight(2);
    ellipse(0, 0, r * 2, r * 2);

    fill(140, 70, 0);
    noStroke();
    triangle(0, -6, -5, 1, 5, 1);
    rect(-2, 1, 4, 5);

    popMatrix();
  }
}

class Particle {
  float x, y, vx, vy, life = 30;
  color c;

  Particle(float x, float y, float vx, float vy, color c) {
    this.x = x;
    this.y = y;
    this.vx = vx;
    this.vy = vy;
    this.c = c;
  }

  void update() {
    x += vx;
    y += vy;
    vy += 0.25;
    life -= 1.5;
  }

  void display() {
    noStroke();
    fill(red(c), green(c), blue(c), map(life, 0, 30, 0, 255));
    rect(x, y, 7, 7);
  }
}
