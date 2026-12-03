#include <Wire.h>
#include <Adafruit_PWMServoDriver.h>
#include <U8g2lib.h>
#include <Stepper.h>
#include <BLEDevice.h>
#include <BLEServer.h>
#include <Preferences.h>
#include <sys/time.h>

Adafruit_PWMServoDriver pca;
U8G2_SSD1306_128X64_NONAME_F_SW_I2C oled(U8G2_R0, 19, 18, U8X8_PIN_NONE);
const uint8_t ledChannel[6] = {0, 1, 2, 3, 5, 4};
const uint8_t buzzerPin=25, motorIn1=26, motorIn2=27, motorIn3=32, motorIn4=33, hallPin=23;
const int stepsPerRev=2048, steps45=256, motorRpm=10;
Stepper motor(stepsPerRev,motorIn1,motorIn3,motorIn2,motorIn4);
const char* SERVICE_UUID="6f8b0001-6a2d-4c93-a6f2-3c0e8f11a001";
const char* COMMAND_UUID="6f8b0002-6a2d-4c93-a6f2-3c0e8f11a001";
const char* STATUS_UUID="6f8b0003-6a2d-4c93-a6f2-3c0e8f11a001";
Preferences prefs;
BLECharacteristic* statusChar=nullptr;
char queuedCommand[180];
volatile bool commandPending=false;
portMUX_TYPE commandMux=portMUX_INITIALIZER_UNLOCKED;

struct MedSlot { bool active=false; char name[28]=""; uint8_t dose=1; uint16_t intervalH=8, pills=0, events=0, pickupMinutes=15; uint32_t nextEpoch=0; } meds[8];
bool pcaOk=false, clockSynced=false, english=false, homed=false, hallFault=false, syncInProgress=false;
uint16_t pickupMinutes=15; int16_t tzOffset=0; uint8_t openSlot=0; bool scheduledOpen=false;
uint32_t closeAt=0, syncTimeoutAt=0, scheduleHoldUntil=0;
uint32_t lastScreen=0;
uint32_t lastClockCheckpoint=0;
uint32_t openSince=0, idleSince=0;
int currentPositionSteps=0;
bool hallBlinkState=false;
uint32_t lastHallBlink=0;

class CmdCallback: public BLECharacteristicCallbacks {
  void onWrite(BLECharacteristic* c) override {
    String value=c->getValue(); if(value.length()==0 || value.length()>=sizeof(queuedCommand)) return;
    portENTER_CRITICAL(&commandMux); value.toCharArray(queuedCommand,sizeof(queuedCommand)); commandPending=true; portEXIT_CRITICAL(&commandMux);
  }
};

void reportStatus(const String& s){Serial.println(s);if(statusChar){statusChar->setValue(s.c_str());statusChar->notify();}}
void drawCentered(const char* text,uint8_t y){int x=(128-(int)oled.getStrWidth(text))/2;if(x<0)x=0;oled.drawStr(x,y,text);}
void showLine(const char* a,const char* b="",const char* c=""){oled.clearBuffer();oled.setFont(u8g2_font_6x12_tf);drawCentered(a,12);drawCentered(b,31);drawCentered(c,51);oled.sendBuffer();}
void showOpenDetails(){if(!openSlot)return;uint32_t left=(int32_t)(closeAt-millis())>0?closeAt-millis():0;char name[20],dose[24],timer[24];snprintf(name,sizeof(name),"%.19s",meds[openSlot].active?meds[openSlot].name:(english?"Compartment":"Seccion"));snprintf(dose,sizeof(dose),english?"Dose: %u pill(s)":"Dosis: %u pastilla(s)",meds[openSlot].dose);snprintf(timer,sizeof(timer),"%s%02lu:%02lu",english?"Left ":"Queda ",(unsigned long)(left/60000),(unsigned long)((left/1000)%60));oled.clearBuffer();oled.setFont(u8g2_font_6x12_tf);drawCentered(name,14);drawCentered(dose,34);drawCentered(timer,55);oled.sendBuffer();}
void drawFaceTimer(){char value[16];uint32_t seconds=0;if(openSlot){uint32_t left=(int32_t)(closeAt-millis())>0?closeAt-millis():0;seconds=left/1000;}else{time_t now=time(nullptr);uint8_t slot=0;uint32_t next=UINT32_MAX;for(uint8_t i=1;i<=7;i++)if(meds[i].active&&meds[i].events&&meds[i].nextEpoch<next){slot=i;next=meds[i].nextEpoch;}if(!slot)return;if(!clockSynced){strcpy(value,"--:--:--");}else seconds=next>now?(uint32_t)(next-now):0;}if(openSlot||clockSynced)snprintf(value,sizeof(value),"%02lu:%02lu:%02lu",(unsigned long)(seconds/3600),(unsigned long)((seconds/60)%60),(unsigned long)(seconds%60));oled.setFont(u8g2_font_5x7_tf);int x=128-(int)oled.getStrWidth(value)-2;if(x<0)x=0;oled.drawStr(x,7,value);}
int easedGaze(uint32_t elapsed,int from,int to){if(elapsed>2000)elapsed=2000;int32_t p=elapsed/2;int32_t eased=(p*p*(3000-2*p))/1000000;int32_t delta=(to-from)*eased;delta+=delta>=0?500:-500;return from+delta/1000;}
void showWaitingFace(){uint32_t phase=millis()%24000UL;int gaze=0;if(phase>=5000&&phase<7000)gaze=easedGaze(phase-5000,0,-8);else if(phase>=7000&&phase<9000)gaze=-8;else if(phase>=9000&&phase<11000)gaze=easedGaze(phase-9000,-8,0);else if(phase>=15000&&phase<17000)gaze=easedGaze(phase-15000,0,8);else if(phase>=17000&&phase<19000)gaze=8;else if(phase>=19000&&phase<21000)gaze=easedGaze(phase-19000,8,0);oled.clearBuffer();oled.drawRBox(26+gaze,14,30,28,6);oled.drawRBox(72+gaze,14,30,28,6);if(phase>=22000) {oled.drawLine(51,52,64,56);oled.drawLine(64,56,77,52);}else oled.drawHLine(55,55,18);drawFaceTimer();oled.sendBuffer();}
void clearLeds(){if(!pcaOk)return;for(uint8_t i=0;i<6;i++)pca.setPin(i,0);}
void setHallSearchLeds(bool on){if(!pcaOk)return;for(uint8_t i=0;i<6;i++)pca.setPin(ledChannel[i],on?4095:0);}
void updateHallBlink(){if(millis()-lastHallBlink>=1000UL){lastHallBlink=millis();hallBlinkState=!hallBlinkState;setHallSearchLeds(hallBlinkState);}}
void releaseMotor(){digitalWrite(motorIn1,LOW);digitalWrite(motorIn2,LOW);digitalWrite(motorIn3,LOW);digitalWrite(motorIn4,LOW);}
bool hallActive(){return digitalRead(hallPin)==LOW;}
bool findHome(){
  reportStatus("HOMING");
  motor.setSpeed(motorRpm);hallBlinkState=false;lastHallBlink=millis();setHallSearchLeds(false);
  if(hallActive()){clearLeds();homed=true;hallFault=false;currentPositionSteps=0;releaseMotor();reportStatus("HOME_DONE");return true;}
  while(true){
    for(int i=0;i<stepsPerRev*2;i++){
      motor.step(-1);updateHallBlink();
      if(hallActive()){delay(250);clearLeds();homed=true;hallFault=false;currentPositionSteps=0;openSlot=0;scheduledOpen=false;releaseMotor();reportStatus("HOME_DONE");return true;}
    }
    releaseMotor();
    showLine(english?"SEARCHING HALL":"BUSCANDO HALL",english?"Retrying":"Reintentando",english?"Check magnet":"Revise iman");
    reportStatus("HOMING_RETRY");
    uint32_t retryAt=millis();while(millis()-retryAt<900UL){updateHallBlink();delay(5);}
    motor.setSpeed(motorRpm);
  }
}
void showClosed(){clearLeds();openSlot=0;scheduledOpen=false;homed=true;idleSince=millis();if(english)showLine("Compartment 8","Closed / home");else showLine("Seccion 8","Cerrado / cero");}
bool moveToSlot(uint8_t slot){
  if(!homed||hallFault||slot<1||slot>7)return false;
  reportStatus("MOVING");motor.setSpeed(motorRpm);motor.step(slot*steps45);currentPositionSteps=slot*steps45;homed=false;
  clearLeds();
  if(pcaOk){if(slot<=3)pca.setPin(ledChannel[slot-1],4095);else if(slot>=5&&slot<=7)pca.setPin(ledChannel[slot-2],4095);}
  openSlot=slot;homed=false;scheduledOpen=false;openSince=millis();closeAt=millis()+meds[slot].pickupMinutes*60000UL;
  digitalWrite(buzzerPin,HIGH);delay(120);digitalWrite(buzzerPin,LOW);
  showOpenDetails();
  reportStatus(String("OPEN|")+slot);return true;
}
void returnHomeBySteps(){if(currentPositionSteps>0){motor.setSpeed(motorRpm);motor.step(-currentPositionSteps);releaseMotor();currentPositionSteps=0;}openSlot=0;scheduledOpen=false;homed=true;showClosed();reportStatus("CLOSED");}
void saveMed(uint8_t slot){if(slot<1||slot>7)return;char key[5];snprintf(key,sizeof(key),"m%u",slot);if(!meds[slot].active){prefs.remove(key);return;}char row[100];snprintf(row,sizeof(row),"%u,%u,%u,%u,%lu,%u,%s",meds[slot].dose,meds[slot].intervalH,meds[slot].pills,meds[slot].events,(unsigned long)meds[slot].nextEpoch,meds[slot].pickupMinutes,meds[slot].name);prefs.putString(key,row);}
void loadMed(uint8_t slot){char key[5];snprintf(key,sizeof(key),"m%u",slot);String row=prefs.getString(key,"");if(!row.length())return;int p[6],start=0;for(int i=0;i<6;i++){p[i]=row.indexOf(',',start);if(p[i]<0)break;start=p[i]+1;}if(p[4]<0)return;meds[slot].active=true;meds[slot].dose=row.substring(0,p[0]).toInt();meds[slot].intervalH=row.substring(p[0]+1,p[1]).toInt();meds[slot].pills=row.substring(p[1]+1,p[2]).toInt();meds[slot].events=row.substring(p[2]+1,p[3]).toInt();meds[slot].nextEpoch=row.substring(p[3]+1,p[4]).toInt();if(p[5]>=0){meds[slot].pickupMinutes=constrain(row.substring(p[4]+1,p[5]).toInt(),1,180);row.substring(p[5]+1).toCharArray(meds[slot].name,sizeof(meds[slot].name));}else{meds[slot].pickupMinutes=15;row.substring(p[4]+1).toCharArray(meds[slot].name,sizeof(meds[slot].name));}}
void setSystemTime(uint32_t epoch){timeval tv{(time_t)epoch,0};settimeofday(&tv,nullptr);clockSynced=true;}
void checkpointClock(){if(!clockSynced||millis()-lastClockCheckpoint<60000UL)return;time_t now=time(nullptr);if(now>1700000000){prefs.putUInt("syncEpoch",(uint32_t)now);lastClockCheckpoint=millis();}}
void handleCommand(String s){
  if(s.startsWith("SYNC|")){int a=s.indexOf('|',5);int b=s.indexOf('|',a+1);int c=s.indexOf('|',b+1);if(a<0||b<0||c<0)return;uint32_t ep=strtoul(s.substring(5,a).c_str(),nullptr,10);tzOffset=s.substring(a+1,b).toInt();pickupMinutes=constrain(s.substring(b+1,c).toInt(),1,180);english=s.substring(c+1)=="en";prefs.putInt("tz",tzOffset);prefs.putUShort("window",pickupMinutes);prefs.putBool("en",english);setSystemTime(ep);prefs.putUInt("syncEpoch",ep);lastClockCheckpoint=millis();syncInProgress=true;syncTimeoutAt=millis()+30000UL;reportStatus("TIME_SET");return;}
  if(s=="ARM"){if(clockSynced){syncInProgress=false;scheduleHoldUntil=millis()+2000UL;idleSince=millis();reportStatus("SYNCED");}return;}
  if(s.startsWith("MED|")){int cuts[7],start=4;for(int i=0;i<7;i++){cuts[i]=s.indexOf('|',start);if(cuts[i]<0)return;start=cuts[i]+1;}int slot=s.substring(4,cuts[0]).toInt();if(slot<1||slot>7)return;MedSlot &m=meds[slot];m.active=true;m.dose=(uint8_t)max(1L,s.substring(cuts[0]+1,cuts[1]).toInt());m.intervalH=(uint16_t)max(1L,s.substring(cuts[1]+1,cuts[2]).toInt());m.pills=(uint16_t)max(0L,s.substring(cuts[2]+1,cuts[3]).toInt());m.events=(uint16_t)max(0L,s.substring(cuts[3]+1,cuts[4]).toInt());m.nextEpoch=strtoul(s.substring(cuts[4]+1,cuts[5]).c_str(),nullptr,10);m.pickupMinutes=constrain(s.substring(cuts[5]+1,cuts[6]).toInt(),1,180);s.substring(cuts[6]+1).toCharArray(m.name,sizeof(m.name));saveMed(slot);idleSince=millis();reportStatus(String("SAVED|")+slot);return;}
  if(s.startsWith("DEL|")){int slot=s.substring(4).toInt();if(slot>0&&slot<8){meds[slot].active=false;saveMed(slot);reportStatus(String("DELETED|")+slot);}return;}
  if(s.startsWith("GET|")){int slot=s.substring(4).toInt();if(slot<1||slot>7)return;MedSlot&m=meds[slot];if(!m.active){reportStatus(String("EMPTY|")+slot);return;}reportStatus(String("STATE|")+slot+"|"+m.pills+"|"+m.events+"|"+m.nextEpoch+"|"+m.pickupMinutes);return;}
  if(s.startsWith("OPEN|")){int slot=s.substring(5).toInt();if(slot<1||slot>7)return;if(!homed){if(!findHome())return;}if(moveToSlot((uint8_t)slot)){scheduledOpen=true;}return;}
  if(s=="HOME"){hallFault=false;openSlot=0;clearLeds();if(findHome()){showClosed();reportStatus("HOME_DONE");}return;}
}
void processPending(){char local[180];bool have=false;portENTER_CRITICAL(&commandMux);if(commandPending){strncpy(local,queuedCommand,sizeof(local));local[sizeof(local)-1]=0;commandPending=false;have=true;}portEXIT_CRITICAL(&commandMux);if(have)handleCommand(String(local));}
void updateSchedule(){if(syncInProgress){if((int32_t)(millis()-syncTimeoutAt)<0)return;syncInProgress=false;}if((int32_t)(millis()-scheduleHoldUntil)<0)return;if(hallFault||!clockSynced)return;time_t now=time(nullptr);if(openSlot){if((int32_t)(millis()-closeAt)>=0)returnHomeBySteps();return;}
  uint8_t due=0;uint32_t earliest=UINT32_MAX;for(uint8_t i=1;i<=7;i++)if(meds[i].active&&meds[i].events>0&&meds[i].nextEpoch<=now&&meds[i].nextEpoch<earliest){due=i;earliest=meds[i].nextEpoch;}
  if(due){if(moveToSlot(due)){scheduledOpen=true;MedSlot&m=meds[due];if(m.pills>=m.dose)m.pills-=m.dose;if(m.events>0)m.events--;m.nextEpoch+=m.intervalH*3600UL;saveMed(due);closeAt=millis()+m.pickupMinutes*60000UL;}}
}
bool hasPendingDose(){for(uint8_t i=1;i<=7;i++)if(meds[i].active&&meds[i].events)return true;return false;}
void showNext(){if(openSlot)return;time_t now=time(nullptr);uint8_t n=0;uint32_t next=UINT32_MAX;for(uint8_t i=1;i<=7;i++)if(meds[i].active&&meds[i].events&&meds[i].nextEpoch<next){n=i;next=meds[i].nextEpoch;}if(!n){showLine(english?"NO SCHEDULED DOSE":"SIN TOMAS PENDIENTES");return;}if((millis()-idleSince)%70000UL>=10000UL){showWaitingFace();return;}char name[20],dose[28],timer[28];snprintf(name,sizeof(name),"%.19s",meds[n].name);snprintf(dose,sizeof(dose),english?"Dose: %u pill(s)":"Dosis: %u pastilla(s)",meds[n].dose);if(!clockSynced)snprintf(timer,sizeof(timer),english?"Sync app for timer":"Conecta app p/ hora");else{uint32_t left=next>now?(uint32_t)(next-now):0;snprintf(timer,sizeof(timer),"%s%02lu:%02lu:%02lu",english?"In ":"En ",(unsigned long)(left/3600),(unsigned long)((left/60)%60),(unsigned long)(left%60));}oled.clearBuffer();oled.setFont(u8g2_font_6x12_tf);drawCentered(name,14);drawCentered(dose,34);drawCentered(timer,55);oled.sendBuffer();}
void showOpenCountdown(){if(!openSlot)return;uint32_t phase=(millis()-openSince)%70000UL;if(phase<10000UL)showOpenDetails();else showWaitingFace();}
bool waitingForFace(){if(openSlot)return (millis()-openSince)%70000UL>=10000UL;if(hasPendingDose())return (millis()-idleSince)%70000UL>=10000UL;return false;}

void setup(){Serial.begin(115200);Wire.begin(13,14);oled.setBusClock(400000);pinMode(buzzerPin,OUTPUT);pinMode(hallPin,INPUT_PULLUP);motor.setSpeed(motorRpm);oled.begin();oled.setContrast(255);prefs.begin("pillbox",false);pickupMinutes=prefs.getUShort("window",15);tzOffset=prefs.getInt("tz",0);english=prefs.getBool("en",false);for(uint8_t i=1;i<=7;i++)loadMed(i);uint32_t savedEpoch=prefs.getUInt("syncEpoch",0);if(savedEpoch>1700000000UL){setSystemTime(savedEpoch);lastClockCheckpoint=millis();}
  for(uint8_t i=0;i<10&&!pcaOk;i++){pcaOk=pca.begin();if(!pcaOk)delay(100);}if(pcaOk){pca.setOutputMode(true);pca.setPWMFreq(1000);clearLeds();}else reportStatus("ERROR|PCA");
  showLine(english?"HOMING":"BUSCANDO CERO");bool homeOk=findHome();if(homeOk)showClosed();
  BLEDevice::init("PastilleroESP32");BLEServer*server=BLEDevice::createServer();server->advertiseOnDisconnect(true);BLEService*svc=server->createService(SERVICE_UUID);BLECharacteristic*cmd=svc->createCharacteristic(COMMAND_UUID,BLECharacteristic::PROPERTY_WRITE);cmd->setCallbacks(new CmdCallback());statusChar=svc->createCharacteristic(STATUS_UUID,BLECharacteristic::PROPERTY_READ|BLECharacteristic::PROPERTY_NOTIFY);statusChar->setValue("BOOT");svc->start();BLEAdvertising*adv=BLEDevice::getAdvertising();adv->addServiceUUID(SERVICE_UUID);adv->start();reportStatus(homeOk&&pcaOk?"READY":(homeOk?"ERROR|PCA":"ERROR|HALL")); }
void loop(){processPending();checkpointClock();updateSchedule();uint32_t interval=waitingForFace()?50UL:1000UL;if(millis()-lastScreen>=interval){lastScreen=millis();if(hallFault){}else if(openSlot)showOpenCountdown();else showNext();}delay(5);}
