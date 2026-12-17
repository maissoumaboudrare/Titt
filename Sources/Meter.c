#include "Meter.h"
#include <math.h>
#include <stdatomic.h>

// No lock, allocation, or Swift call in the audio callback. Only one peak survives.
static _Atomic(float) peak = 0;
OSStatus titt_meter_callback(AudioObjectID device, const AudioTimeStamp *now,
    const AudioBufferList *input, const AudioTimeStamp *readTime,
    AudioBufferList *output, const AudioTimeStamp *writeTime, void *client) {
    if (!input) return noErr;
    float maximum = 0;
    for (UInt32 b = 0; b < input->mNumberBuffers; ++b) {
        const AudioBuffer *buffer = &input->mBuffers[b];
        if (!buffer->mData) continue;
        const float *samples = buffer->mData;
        for (UInt32 i = 0; i < buffer->mDataByteSize / sizeof(float); ++i) {
            float value = fabsf(samples[i]);
            if (isfinite(value) && value > maximum) maximum = value;
        }
    }
    float previous = atomic_load_explicit(&peak, memory_order_relaxed);
    while (maximum > previous && !atomic_compare_exchange_weak_explicit(
        &peak, &previous, maximum, memory_order_relaxed, memory_order_relaxed)) {}
    return noErr;
}
float titt_meter_read(void) { return atomic_exchange_explicit(&peak, 0, memory_order_relaxed); }
AudioDeviceIOProc titt_meter_proc(void) { return titt_meter_callback; }
