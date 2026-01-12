// VideoCompressor.h
#import <Foundation/Foundation.h>
#import <AVFoundation/AVFoundation.h>
#import <Photos/Photos.h>
NS_ASSUME_NONNULL_BEGIN

// 进度回调block定义
typedef void (^VideoCompressionProgressBlock)(float progress);
// 完成回调block定义
typedef void (^VideoCompressionCompletionBlock)(NSURL * _Nullable outputURL, NSError * _Nullable error);

// 视频压缩工具类
@interface LTVideoCompressor : NSObject

/**
 压缩视频方法
 
 @param videoURL 原始视频文件URL
 @param maxVideoLength 允许的最大文件大小（字节）
 @param progressBlock 进度回调block
 @param completionBlock 完成回调block
 */
+ (void)compressVideoWithURL:(NSURL *)videoURL
             maxVideoLength:(long long)maxVideoLength
              progressBlock:(VideoCompressionProgressBlock)progressBlock
            completionBlock:(VideoCompressionCompletionBlock)completionBlock;

@end

NS_ASSUME_NONNULL_END
