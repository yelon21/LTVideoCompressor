#ifdef __OBJC__
#import <UIKit/UIKit.h>
#else
#ifndef FOUNDATION_EXPORT
#if defined(__cplusplus)
#define FOUNDATION_EXPORT extern "C"
#else
#define FOUNDATION_EXPORT extern
#endif
#endif
#endif

#import "LTAudioInfo.h"
#import "LTCompressionVideoInfo.h"
#import "LTVideoCompressor.h"
#import "LTVideoInfo.h"

FOUNDATION_EXPORT double LTVideoCompressorVersionNumber;
FOUNDATION_EXPORT const unsigned char LTVideoCompressorVersionString[];

