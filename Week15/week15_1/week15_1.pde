// week15_1_typing_game
// 模仿 keyboard ninja 鍵盤忍者
void setup() {
  size(600, 500);
}

float fruitX = 100, fruitY = 400, vx = 1, vy = -1;
void draw() {
  background(0);
  fill(#FC1414);
  fruitX += vx;
  fruitY += vy;
  ellipse(fruitX, fruitY, 60, 60); // 會飛的水果
}
