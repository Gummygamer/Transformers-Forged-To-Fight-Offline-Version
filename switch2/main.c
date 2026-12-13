#include <stdint.h>
#include <stdio.h>
#include <assert.h>
typedef struct { const char *label, *name; int level; } Stage;
#include "out/data.h"
enum { COUNT = sizeof stages / sizeof stages[0] };
enum { READY, DUEL, LOST, CLEAR };
static int phase, stage, hp, foe, energy, cooldown, timer, cycle, strike, guard;

static int maxhp(void) { return stages[stage].level * 2 + 3 * stage; }

static void tick(int light, int heavy, int special, int block) {
    if (phase != DUEL) {
        if (!light) return;
        if (phase == CLEAR) stage = 0;
        hp = 100;
        foe = maxhp();
        energy = cooldown = cycle = strike = guard = 0;
        timer = 80;
        phase = DUEL;
        return;
    }
    if (cooldown) cooldown--;
    if (strike) strike--;
    guard = block && !cooldown;
    if (!cooldown && !guard) {
        if (special && energy >= 3) {
            foe -= 44;
            energy = 0;
            cooldown = 24;
        } else if (light || heavy) {
            foe -= heavy ? 24 : 10;
            cooldown = heavy ? 40 : 16;
            if (energy < 3) energy++;
        }
    }
    if (foe <= 0) {
        if (stage + 1 == COUNT) phase = CLEAR;
        else { stage++; phase = READY; }
        return;
    }
    if (--timer == 0) {
        if (!guard) hp -= 25 + stage;
        else if (energy < 3) energy++;
        strike = 10;
        timer = 68 - stage * 3 + (cycle++ % 3) * 12;
        if (hp <= 0) phase = LOST;
    }
}

enum { W=1280, H=720 }; enum { WHITE=0xfff5f1eb, BLUE=0xffefd342, RED=0xff586bff,
       DARK=0xff201509, STEEL=0xff53402b };
static uint32_t *pixels;
static int pitch;
static void box(int x,int y,int w,int h,uint32_t color) {
    assert(x>=0 && y>=0 && x+w<=W && y+h<=H);
    for(int j=y;j<y+h;j++)
        for(int i=x;i<x+w;i++) pixels[j*pitch+i]=color;
}
static void label(int x,int y,int scale,unsigned color,const char *s) {
    for(;*s;s++,x+=12*scale) {
        unsigned c=(unsigned char)*s;
        if(c<32 || c>126) continue;
        for(int j=0;j<22;j++) for(int i=0;i<12;i++)
            if(glyph[c-32][j] & (1<<i)) box(x+i*scale,y+j*scale,scale,scale,color);
    }
}
static void mech(int x,int dir,unsigned color,int punch) {
    box(x-80,501,160,8,STEEL);
    for(int side=-1;side<=1;side+=2) {
        int leg=x+side*36;
        box(leg-17,400,34,84,STEEL);
        box(leg-21,453,42,42,color);
        box(leg-24+dir*6,484,48,16,WHITE);
    }
    box(x-44,322,88,94,color);
    box(x-34,369,68,32,DARK);
    box(x-26,266,52,50,WHITE);
    box(x-22+dir*6,282,44,16,DARK);
    box(x-15+dir*10,285,30,7,color);
    box(x-dir*55-24,314,48,56,WHITE);
    box(x-dir*55-17,370,34,58,STEEL);
    int reach=punch?194:62;
    box(dir>0?x:x-reach,336,reach,34,STEEL);
    box(x+dir*reach-26,321,52,60,color);
    box(x+dir*reach-19,332,38,12,WHITE);
}
static void draw(void) {
    char buf[96];
    box(0,0,W,H,DARK);
    label(64,38,2,WHITE,"TFTF  /  ACT 01");
    for(int i=0;i<COUNT;i++) box(690+i*53,54,46,10,i<stage||phase==CLEAR?BLUE:i==stage?WHITE:STEEL);
    snprintf(buf,sizeof buf,"%02d   %s",stage+1,stages[stage].label);
    label(64,106,2,BLUE,buf);
    snprintf(buf,sizeof buf,"%s  LV %d",stages[stage].name,stages[stage].level);
    label(746,117,1,RED,buf);
    for(int i=0;i<16;i++) box(64+i*76,523,68,3,STEEL);
    int fighting=phase==DUEL;
    int attacking=fighting && cooldown>8;
    mech(attacking?598:406,1,BLUE,attacking);
    mech(fighting && strike && !attacking?682:874,-1,RED,fighting && strike);
    if(fighting) {
        box(64,174,500,16,STEEL);
        box(716,174,500,16,STEEL);
        box(64,174,5*hp,16,BLUE);
        box(716,174,500*foe/maxhp(),16,RED);
        for(int i=0;i<3;i++) box(64+i*58,201,52,9,i<energy?BLUE:STEEL);
        if(guard) box(520,280,9,200,BLUE);
        if(timer<=24) {
            label(570,233,2,RED,"GUARD!");
            box(568,284,timer*6,6,RED);
        }
        if(strike) box(460,350,56,8,guard?BLUE:RED);
        label(125,582,2,WHITE,"A LIGHT   X HEAVY   B GUARD   Y SPECIAL");
    } else {
        label(64,570,2,WHITE,phase==CLEAR?"ACT COMPLETE    A  REPLAY":phase==LOST?"K.O.    A  RETRY":"A  START DUEL");
    }
    label(64,658,1,BLUE,"HOLD B BEFORE IMPACT   /   FILL ALL THREE SEGMENTS FOR SPECIAL");
    label(1112,658,1,WHITE,"+  EXIT");
}
#ifdef TEST
static uint32_t screen[H*W];
int main(void) {
    pixels=screen; pitch=W;
    draw();
    tick(1,0,0,0);
    for(int i=0;i<600;i++) tick(0,0,0,0);
    assert(phase==LOST);
    draw();
    for(int n=0;n<COUNT;n++) {
        assert(stage==n);
        tick(1,0,0,0);
        for(int i=0;i<1000 && phase==DUEL;i++) {
            if(i%10==0) draw();
            tick(1,0,energy==3,timer<=16);
        }
        assert(hp==100 && phase==(n==COUNT-1?CLEAR:READY));
    }
    draw();
    tick(1,0,0,0);
    assert(stage==0 && phase==DUEL);
}
#else
#include <switch.h>
int main(void) {
    PadState pad;
    padConfigureInput(1,HidNpadStyleSet_NpadStandard);
    padInitializeDefault(&pad);
    Framebuffer fb;
    if(R_FAILED(framebufferCreate(&fb,nwindowGetDefault(),W,H,PIXEL_FORMAT_RGBA_8888,2))) return 1;
    if(R_FAILED(framebufferMakeLinear(&fb))) { framebufferClose(&fb); return 1; }
    while(appletMainLoop()) {
        padUpdate(&pad);
        u64 down=padGetButtonsDown(&pad);
        if(down&HidNpadButton_Plus) break;
        tick(down&HidNpadButton_A,down&HidNpadButton_X,down&HidNpadButton_Y,padGetButtons(&pad)&HidNpadButton_B);
        u32 stride;
        pixels=framebufferBegin(&fb,&stride);
        pitch=stride/4;
        draw();
        framebufferEnd(&fb);
    }
    framebufferClose(&fb);
    return 0;
}
#endif
