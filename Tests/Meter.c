#include "../Sources/Meter.h"
#include <assert.h>
#include <math.h>
int main(void) {
    float samples[] = { NAN, -0.75f, 0.4f, INFINITY };
    AudioBufferList list = {1, {{2, sizeof(samples), samples}}};
    assert(titt_meter_read() == 0);
    titt_meter_callback(0,0,&list,0,0,0,0);
    samples[1] = 0;
    titt_meter_callback(0,0,&list,0,0,0,0);
    assert(titt_meter_read() == 0.75f);
    assert(titt_meter_read() == 0);
    list.mBuffers[0].mData = 0;
    titt_meter_callback(0,0,&list,0,0,0,0);
    assert(titt_meter_read() == 0);
}
