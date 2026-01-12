//
//  LTCompressionVideoInfo.h
//  VideoCompress
//
//  Created by 龙 on 10/26/24.
//

#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <CoreFoundation/CoreFoundation.h>
#import <AVFoundation/AVFoundation.h>
#import "LTAudioInfo.h"
NS_ASSUME_NONNULL_BEGIN

@interface LTCompressionVideoInfo : NSObject

@property (nonatomic, assign) CGSize videoSize;
@property (nonatomic, assign) Float64 videoBitrate;
@property (nonatomic, assign) Float64 maxFrameRate;
@property (nonatomic, assign) NSUInteger maxVideoLength;

@property (nonatomic, assign, readonly) NSDictionary *videoSettings;
@property (nonatomic, assign, readonly) NSDictionary *pixelBufferAttributes;

@property (nonatomic, strong) LTAudioInfo *audioInfo;

@end

NS_ASSUME_NONNULL_END
