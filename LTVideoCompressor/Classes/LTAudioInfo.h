//
//  LTAudioInfo.h
//  VideoCompress
//
//  Created by 龙 on 10/26/24.
//

#import <Foundation/Foundation.h>
#import <AVFoundation/AVFoundation.h>
#import <CoreFoundation/CoreFoundation.h>
NS_ASSUME_NONNULL_BEGIN

@interface LTAudioInfo : NSObject

@property (nonatomic, assign) Float64 audioBitrate;
@property (nonatomic, assign) AudioChannelLayoutTag channelLayoutTag;
@property (nonatomic, assign) Float64   mSampleRate;
@property (nonatomic, assign) UInt32    mChannelsPerFrame;

@property (nonatomic, assign, readonly) NSDictionary *audioReaderSettings;
@property (nonatomic, assign, readonly) NSDictionary *audioCompressionSettings;

+ (instancetype)InstanceWithURL:(NSURL *)audioUrl;

+ (instancetype)InstanceWithTrack:(AVAssetTrack *)audioTrack;

@end

NS_ASSUME_NONNULL_END

#ifndef LTLog
#ifdef DEBUG
#define LTLog(fmt, ...) NSLog((@"%s [Line %d] " fmt), __PRETTY_FUNCTION__, __LINE__, ##__VA_ARGS__)
#else
#define LTLog(...)
#endif
#endif
