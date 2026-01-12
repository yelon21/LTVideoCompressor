//
//  LTCompressionVideoInfo.m
//  VideoCompress
//
//  Created by 龙 on 10/26/24.
//

#import "LTCompressionVideoInfo.h"

@implementation LTCompressionVideoInfo

- (instancetype)init {
    self = [super init];
    if (self) {
        _videoSize = CGSizeZero;
        _videoBitrate = 0;
        _maxFrameRate = 30;
        _maxVideoLength = 0;
    }
    return self;
}

-(NSDictionary *)videoSettings{
    
    return @{
        AVVideoCodecKey: AVVideoCodecTypeH264,
        AVVideoWidthKey: @(self.videoSize.width),
        AVVideoHeightKey: @(self.videoSize.height),
        AVVideoScalingModeKey: AVVideoScalingModeResizeAspectFill,
        AVVideoCompressionPropertiesKey: @{
            AVVideoAverageBitRateKey: @(self.videoBitrate),
            AVVideoMaxKeyFrameIntervalKey: @(self.maxFrameRate * 2), // 关键帧间隔2秒
            AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
            AVVideoAllowFrameReorderingKey: @NO
        }
    };
}

-(NSDictionary *)pixelBufferAttributes{
    
    return @{
        (id)kCVPixelBufferPixelFormatTypeKey: @(kCVPixelFormatType_32ARGB),
        (id)kCVPixelBufferWidthKey: @(self.videoSize.width),
        (id)kCVPixelBufferHeightKey: @(self.videoSize.height),
        (id)kCVPixelBufferCGImageCompatibilityKey: @YES,
        (id)kCVPixelBufferCGBitmapContextCompatibilityKey: @YES
    };
}

- (NSString *)description {
    return [NSString stringWithFormat:@"压缩>分辨率:%.1fx%.1f, 视频比特率=%.1fkbps, 最大帧率=%.1f, maxSize=%.3f\n%@",
            _videoSize.width, _videoSize.height,
            _videoBitrate / 1000.0,
            self.maxFrameRate,
            self.maxVideoLength/1024.0/1024, _audioInfo.description];
}

@end
