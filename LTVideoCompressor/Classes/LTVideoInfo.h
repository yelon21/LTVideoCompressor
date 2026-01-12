//
//  LTVideoInfo.h
//  VideoCompress
//
//  Created by 龙 on 10/26/24.
//

#import <Foundation/Foundation.h>
#import "LTAudioInfo.h"
#import "LTCompressionVideoInfo.h"
NS_ASSUME_NONNULL_BEGIN

@interface LTVideoInfo : NSObject

@property (nonatomic, strong) AVAsset *asset;

@property (nonatomic, assign) CGSize videoSize;
@property (nonatomic, assign) Float64 duration;
@property (nonatomic, assign) Float64 frameRate;
@property (nonatomic, assign) Float64 videoBitrate;

@property (nonatomic, strong) LTAudioInfo *audioInfo;

@property (nonatomic, assign) NSUInteger estimatedFileSize;
@property (nonatomic, assign) NSUInteger fileSize;
//@property (nonatomic, assign) CGSize preferredTransformSize;

@property (nonatomic, strong) NSDictionary *videoReaderSettings;

//@property (nonatomic, assign) NSUInteger targetFileSize;

+ (instancetype)InstanceWithURL:(NSURL *)videoUrl error:(NSError **)error;

- (LTCompressionVideoInfo *)calculateCompressionParameters:(long long)targetFileSize;
@end

NS_ASSUME_NONNULL_END
