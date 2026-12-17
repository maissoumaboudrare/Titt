#ifndef TITT_METER_H
#define TITT_METER_H
#include <CoreAudio/CoreAudio.h>

OSStatus titt_meter_callback(AudioObjectID device, const AudioTimeStamp *now,
  const AudioBufferList *input, const AudioTimeStamp *readTime,
  AudioBufferList *output, const AudioTimeStamp *writeTime, void *client);
AudioDeviceIOProc titt_meter_proc(void);
float titt_meter_read(void);
#endif
