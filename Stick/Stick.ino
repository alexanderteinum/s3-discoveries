#include <M5Unified.h>
#include <BLEDevice.h>
#include <BLE2902.h>
#include <atomic>

constexpr char serviceID[] = "cbd53170-b161-4b75-9fac-bc832fc197e4";
constexpr char channelID[] = "cbd53171-b161-4b75-9fac-bc832fc197e4";
BLECharacteristic *channel;
std::atomic<bool> restart{false};
struct Track { char text[513]; };
QueueHandle_t tracks;
std::atomic<char> incoming{0};

class ServerEvents : public BLEServerCallbacks {
  void onDisconnect(BLEServer *) override { restart = true; }
};
class Replies : public BLECharacteristicCallbacks {
  void onWrite(BLECharacteristic *c) override {
    String s = c->getValue();
    static String buffer;
    if (s.length() == 1) {
      incoming = s[0];
      return;
    }
    if (s[0] == '+') buffer = "";
    if (s[0] != '+' && s[0] != '.') return;
    buffer += s.substring(1);
    if (buffer.length() > 512) buffer = "";
    if (buffer.endsWith("\n")) {
      Track track{};
      buffer.toCharArray(track.text, sizeof(track.text));
      xQueueOverwrite(tracks, &track);
      buffer = "";
    }
  }
};

M5Canvas screen(&M5.Display);
String title, artist, message;
int battery = -1;
bool ready = false, pending = false, dirty = true;
uint32_t since = 0;
uint16_t tint;

void show(const char *text, uint16_t color = TFT_CYAN) {
  message = text;
  tint = color;
  since = millis();
  dirty = true;
}

void line(String text, int y, float size, uint16_t color) {
  screen.setTextSize(size);
  if (screen.textWidth(text) > 226) screen.setTextSize(1);
  if (screen.textWidth(text) > 226) {
    while (text.length() && screen.textWidth(text + "...") > 226) {
      int i = text.length() - 1;
      while (i && (text[i] & 0xc0) == 0x80) --i;
      text.remove(i);
    }
    text += "...";
  }
  screen.setTextColor(color);
  screen.drawString(text, 120, y);
}

void draw() {
  screen.fillScreen(TFT_BLACK);
  screen.setTextSize(1);
  screen.setTextDatum(middle_left);
  screen.setTextColor(ready ? TFT_CYAN : TFT_DARKGREY);
  screen.drawString("DISCOVERIES", 8, 13);
  screen.setTextDatum(middle_right);
  screen.setTextColor(battery >= 0 && battery <= 15 ? TFT_ORANGE : TFT_LIGHTGREY);
  screen.drawString(battery < 0 ? String("--%") : String(battery) + "%", 232, 13);
  screen.drawFastHLine(8, 26, 224, 0x2104);
  screen.setTextDatum(middle_center);
  line(ready ? title : String("Waiting for Mac"), 51, 1.45, TFT_WHITE);
  line(ready ? artist : String(""), 80, 1.1, TFT_LIGHTGREY);
  line(message, 114, 1, tint);
  screen.pushSprite(0, 0);
  dirty = false;
}

void setup() {
  M5.begin(M5.config());
  M5.Display.setRotation(1);
  M5.Display.setBrightness(1);
  M5.BtnA.setHoldThresh(650);
  tracks = xQueueCreate(1, sizeof(Track));
  screen.createSprite(240, 135);
  screen.setFont(&fonts::efontJA_16);
  battery = M5.Power.getBatteryLevel();
  draw();
  BLEDevice::init("Discoveries");
  auto server = BLEDevice::createServer();
  server->setCallbacks(new ServerEvents());
  auto service = server->createService(serviceID);
  channel = service->createCharacteristic(channelID,
    BLECharacteristic::PROPERTY_NOTIFY | BLECharacteristic::PROPERTY_WRITE);
  channel->addDescriptor(new BLE2902());
  channel->setCallbacks(new Replies());
  service->start();
  auto adv = BLEDevice::getAdvertising();
  adv->addServiceUUID(serviceID);
  adv->setScanResponse(true);
  adv->start();
}

void sendCommand(const char *command) {
  channel->setValue(command);
  channel->notify();
}

void loop() {
  static uint32_t checked = 0;
  M5.update();
  if (restart.exchange(false)) {
    incoming = 0;
    ready = pending = false;
    xQueueReset(tracks);
    show("");
    BLEDevice::startAdvertising();
  }
  char reply = incoming.exchange(0);
  if (reply == 'R') {
    ready = true;
    pending = false;
    title = "Connected";
    artist = "";
    show("");
  } else if (reply == 'E' || (pending && reply)) {
    pending = false;
    switch (reply) {
      case 'S': show("Saved!", TFT_GREEN); break;
      case 'D': show("Already saved"); break;
      case 'N': show("Nothing playing"); break;
      default: show("Check Mac", TFT_ORANGE);
    }
  }
  Track track;
  if (ready && xQueueReceive(tracks, &track, 0)) {
    String data(track.text);
    int split = data.indexOf('\t');
    if (split >= 0) {
      title = data.substring(0, split);
      artist = data.substring(split + 1, data.length() - 1);
      dirty = true;
    }
  }
  if (pending && millis() - since > 15000) {
    pending = false;
    show("Check Mac", TFT_ORANGE);
  }
  if (!pending && message.length() && millis() - since > 2200) show("");
  if (ready && !pending) {
    if (M5.BtnA.wasClicked()) {
      sendCommand("X");
      show("Next song");
    } else if (M5.BtnA.wasHold()) {
      pending = true;
      show("Saving...");
      sendCommand("A");
    } else if (M5.BtnB.wasClicked()) {
      sendCommand("B");
      show("Play / pause");
    }
  }
  if (millis() - checked >= 15000) {
    checked = millis();
    int level = M5.Power.getBatteryLevel();
    if (level != battery) { battery = level; dirty = true; }
  }
  if (dirty) draw();
  delay(10);
}
